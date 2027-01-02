extends Node
# Money, weapons, skins and collectibles. The host owns every wallet in its room and checks
# each purchase; a client only asks. Offline, this machine is the host.
# Clients' wallets are stored by the host (user://server_wallets.json), so a client cannot
# edit its own money. The host's wallet is its local profile.
signal wallet_changed
signal message(text: String)

const Profile = preload("res://core/profile.gd")
const D = preload("res://weapons/data.gd")
const Loc = preload("res://core/loc.gd")

const PRICES := {"pistol": 0, "banana": 0, "slipper": 150, "plunger": 200, "fish": 220, "chicken": 250,
	"confetti": 300, "meme": 400, "shotgun": 500, "rifle": 650}
const SKIN_PRICES := [0, 150, 400, 900]   # by skin index
const HIT_REWARD := 5
const COLLECT_REWARD := 60
const BOOST_SECONDS := 25.0
const Interiors = preload("res://world/interiors.gd")
const GAME_REWARD_MAX := 40
const GAME_COOLDOWN := 30.0
const IDENTITIES := 2000      # most players a host remembers

static var dir := "user://"

var main
var mine := {}           # what the local player sees
var _wallets := {}       # host: pid -> wallet
var _tokens := {}        # host: pid -> identity token
var _paid := {}          # host: player id -> last mini-game payout time (survives rejoining)
var _clock := 0.0
var _last_buy := {}      # host: peer -> time

static func blank() -> Dictionary:
	return {"money": 500, "weapons": ["pistol", "banana"], "skins": {}, "collectibles": []}

func _ready() -> void:
	name = "Economy"
	add_to_group("replicated")
	_wallets = _read(dir + "server_wallets.json")
	_tokens = _read(dir + "server_tokens.json")
	mine = _own()

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var v = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}

static func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)

# a returning player id must present the same token as the first time
func check_token(pid: String, token: String) -> bool:
	if token.length() != 64 or not token.is_valid_hex_number(): return false
	if _tokens.has(pid): return _tokens[pid] == token
	if _tokens.size() >= IDENTITIES: _forget_one()
	_tokens[pid] = token
	_write(dir + "server_tokens.json", _tokens)
	return true

# the list is full: drop the oldest player who never earned or bought anything, else the oldest
func _forget_one() -> void:
	var gone: String = _tokens.keys()[0]
	for pid in _tokens:
		if not _wallets.has(pid) or JSON.stringify(_wallets[pid]) == JSON.stringify(blank()):
			gone = pid
			break
	_tokens.erase(gone)
	_wallets.erase(gone)

func _own() -> Dictionary:
	var p := Profile.get_data()
	return {"money": p.money, "weapons": p.weapons, "skins": p.skins, "collectibles": p.collectibles}

# the authoritative wallet of a peer (1 is the host / offline player)
func wallet(peer: int) -> Dictionary:
	if peer == 1: return _own()
	var info: Dictionary = main.net.players.get(peer, {})
	if info.is_empty(): return blank()
	if not _wallets.has(info.pid): _wallets[info.pid] = blank()
	return _wallets[info.pid]

func _commit(peer: int, w: Dictionary) -> void:
	w.money = int(clampi(int(w.money), 0, 9999999))
	if peer == 1:
		var p := Profile.get_data()
		for key in ["money", "weapons", "skins", "collectibles"]:
			p[key] = w[key]
		Profile.save()
	else:
		_write(dir + "server_wallets.json", _wallets)
	main.net.event("Economy", "wallet", [w], peer)

func owns(peer: int, weapon: String, skin := 0) -> bool:
	var w := wallet(peer)
	if weapon not in w.weapons: return false
	if skin == 0: return true
	return w.skins.get(weapon, []).any(func(s): return int(s) == skin)

func _weapon_index(id: String) -> int:
	for i in D.WEAPONS.size():
		if D.WEAPONS[i].id == id: return i
	return -1

# host only: "" when the purchase went through, otherwise the reason
func purchase(peer: int, weapon: String, skin: int) -> String:
	if _weapon_index(weapon) < 0 or skin < 0 or skin >= D.SKINS.size(): return "Belə əşya yoxdur"
	if not main.can_shop(peer): return "Silah dükanına yaxınlaşın"
	if _clock - _last_buy.get(peer, -10.0) < 0.4: return "Bir az gözləyin"
	var w := wallet(peer)
	if owns(peer, weapon, skin): return "Artıq sizdədir"
	if skin > 0 and weapon not in w.weapons: return "Əvvəlcə silahı alın"
	var price: int = PRICES[weapon] if skin == 0 else SKIN_PRICES[skin]
	if int(w.money) < price: return "Pul çatmır"
	_last_buy[peer] = _clock
	w.money = int(w.money) - price
	if skin == 0:
		w.weapons.append(weapon)
	else:
		if not w.skins.has(weapon): w.skins[weapon] = []
		w.skins[weapon].append(skin)
	_commit(peer, w)
	return ""

# host only: food and drink make you quicker for a while
func order(peer: int, place: String) -> String:
	if not Interiors.SNACKS.has(place): return "Belə əşya yoxdur"
	if not main.can_order(peer, place): return "Piştaxtaya yaxınlaşın"
	var body = main.net.player_node(peer)
	if body.boost_time > BOOST_SECONDS - 3.0: return "Bir az gözləyin"
	var w := wallet(peer)
	var price: int = Interiors.SNACKS[place][0]
	if int(w.money) < price: return "Pul çatmır"
	w.money = int(w.money) - price
	body.boost_time = BOOST_SECONDS
	_commit(peer, w)
	return ""

func reward(peer: int, amount: int) -> void:
	if main.net.client: return
	var w := wallet(peer)
	w.money = int(w.money) + amount
	_commit(peer, w)

func net_request(peer: int, method: String, args: Array) -> void:
	if method == "buy" and args.size() == 2 and args[0] is String and args[1] is int:
		var why := purchase(peer, args[0], args[1])
		main.net.event("Economy", "bought", [args[0], args[1], why], peer)
	elif method == "collect" and args.size() == 1 and args[0] is String:
		var at = main.collectible_position(args[0])
		var w := wallet(peer)
		var body = main.net.player_node(peer)
		if at == null or body == null or body.position.distance_to(at) > 4.0 or args[0] in w.collectibles: return
		w.collectibles.append(args[0])
		w.money = int(w.money) + COLLECT_REWARD
		_commit(peer, w)
		main.net.event("Economy", "found", [args[0], w.collectibles.size()], peer)
	elif method == "snack" and args.size() == 1 and args[0] is String:
		var why := order(peer, args[0])
		main.net.event("Economy", "snacked", [why], peer)
	elif method == "game" and args.size() == 2 and args[0] is String and args[1] is int:
		# mini-game payout: capped and rate limited, the score itself is not trusted further
		if args[0] not in ["catch", "bowl"] or not main.near_game(peer, args[0]): return
		var who: String = "" if peer == 1 else str(main.net.players.get(peer, {}).get("pid", ""))
		if _clock - _paid.get(who, -GAME_COOLDOWN) < GAME_COOLDOWN: return
		_paid[who] = _clock
		var pay := clampi(args[1], 0, GAME_REWARD_MAX)
		reward(peer, pay)
		main.net.event("Economy", "paid", [pay], peer)

func net_event(method: String, args: Array) -> void:
	match method:
		"wallet":
			mine = args[0]
			wallet_changed.emit()
		"paid":
			message.emit(Loc.t("Oyun mükafatı") + " +%d₼" % int(args[0]))
			wallet_changed.emit()
		"bought":
			message.emit(Loc.t("Alındı") if args[2] == "" else Loc.t(args[2]))
			wallet_changed.emit()
		"snacked":
			if args[0] == "":
				main.player.boost_time = BOOST_SECONDS  # for the client's own prediction
				message.emit(Loc.t("Nuş olsun! Bir az sürətləndiniz"))
			else:
				message.emit(Loc.t(args[0]))
		"found":
			message.emit(Loc.t("Gizli əşya tapıldı") + " (%d) +%d₼" % [args[1], COLLECT_REWARD])
			main.collectible_taken(args[0])
			wallet_changed.emit()

func net_player_joined(peer: int) -> void:
	main.net.event("Economy", "wallet", [wallet(peer)], peer)

func set_client(on: bool) -> void:
	if not on:
		mine = _own()
		wallet_changed.emit()

func _process(dt: float) -> void:
	_clock += dt
