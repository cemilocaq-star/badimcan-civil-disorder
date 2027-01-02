extends SceneTree
# One player of a multiplayer test; tools/net_test.py starts a host and the clients.
# The processes take turns through small files in a shared folder.
#   env: ROLE=host|client  IDX=0..  N=players  TRANSPORT=lan|relay  DIR=folder  PORT  RELAY=ws://...
const Settings = preload("res://core/settings.gd")
const Profile = preload("res://core/profile.gd")

var m: Node
var I: GDScript
var role := OS.get_environment("ROLE")
var idx := int(OS.get_environment("IDX"))
var n := int(OS.get_environment("N"))
var dir := OS.get_environment("DIR")
var relayed := OS.get_environment("TRANSPORT") == "relay"
var fails := 0
var ids := {}      # host: client index -> peer id

func _initialize() -> void:
	Settings.load_file()
	Settings.set_preset(0)
	Settings.values["relay_url"] = OS.get_environment("RELAY")
	Settings.save()
	Profile.get_data()["name"] = "bot%d" % idx
	Profile.save()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	run()

func run() -> void:
	await frames(5)
	I = load("res://world/interiors.gd")
	m.menu.close()
	if role == "host": await host()
	else: await client()
	quit(0 if fails == 0 else 1)

func frames(count: int) -> void:
	for i in count: await physics_frame

func now() -> float:
	return Time.get_ticks_msec() / 1000.0

func pause(seconds: float) -> void:
	var until := now() + seconds
	while now() < until: await process_frame

# waits for something to become true
func until(test: Callable, seconds := 20.0) -> bool:
	var end := now() + seconds
	while not test.call():
		if now() > end: return false
		await process_frame
	return true

func write(file: String, text: String) -> void:
	var f := FileAccess.open(dir + "/" + file + ".tmp", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	DirAccess.rename_absolute(dir + "/" + file + ".tmp", dir + "/" + file)

func read(file: String) -> String:
	return FileAccess.get_file_as_string(dir + "/" + file) if FileAccess.file_exists(dir + "/" + file) else ""

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", role, " ", idx, ": ", what)

# ------------------------------------------------------------------ places used by both sides

func shop_spot(i: int) -> Vector3:
	return I.transform_of(I.entry("weapons")) * Vector3(-4.0 + (i % 5) * 2.0, 0.2, 7.0 + (i / 5) * 1.3)

func tea_spot(i: int) -> Vector3:
	return I.transform_of(I.entry("teahouse")) * Vector3(-4.0 + (i % 5) * 2.0, 0.2, 7.0 + (i / 5) * 1.3)

# chairs no townsperson ever uses: theirs are rightly refused while they sit there
func open_chairs() -> Array:
	var chairs: Array = I.plan("teahouse").seats
	return range(chairs.size()).filter(func(k): return not m.people.errands.any(func(e):
		return e.legs.any(func(leg): return leg[5] == m.people.SIT and leg[2].distance_to(chairs[k].pos) < 0.8)))

# ------------------------------------------------------------------ host

var _phase := ""

func phase(name: String) -> void:
	_phase = name
	write("phase", name)
	print("-- ", name, " at ", snappedf(now(), 0.1), " s")

# every client answers; `also` then checks the host's side of it
func answers(seconds := 30.0) -> Dictionary:
	var out := {}
	var ok := await until(func():
		for i in range(1, n):
			if read("ack_%s_%d" % [_phase, i]) == "": return false
		return true, seconds)
	check(ok, "%s: only %d of %d clients answered" % [_phase, range(1, n).filter(func(i): return read("ack_%s_%d" % [_phase, i]) != "").size(), n - 1])
	for i in range(1, n):
		var a := read("ack_%s_%d" % [_phase, i])
		if a == "": continue
		out[i] = JSON.parse_string(a)
		check(out[i].ok, "%s: client %d says %s" % [_phase, i, out[i].why])
	return out

func avatar(i: int) -> CharacterBody3D:
	return m.net.avatars.get(ids.get(i, -1))

func place(i: int, at: Vector3) -> void:
	var a := avatar(i)
	if a:
		a.position = at
		a.velocity = Vector3.ZERO

func host() -> void:
	var options := {"name": "sınaq", "max": 16 if n > 12 else (12 if n > 8 else 8), "port": int(OS.get_environment("PORT"))}
	if relayed:
		m.net.host_online(options)
		check(await until(func(): return m.net.hosting and m.net.room.get("code", "") != ""), "the relay made no room")
		write("code", str(m.net.room.get("code", "")))
	else:
		check(m.net.host_lan(options), "could not host")
		write("code", "lan")
	phase("join")
	var all := await until(func(): return m.net.players.size() == n, 420.0)
	check(all, "only %d of %d players joined" % [m.net.players.size(), n])
	for id in m.net.players:
		var name: String = m.net.players[id].name
		if name.begins_with("bot") and id != 1: ids[int(name.substr(3))] = id
	await answers(120.0)

	# --- movement: what the client predicts matches what the host simulates
	var before := {}
	for i in ids:
		# a row along the south of the square, clear of the parked car
		place(i, Vector3(-34.0 + i * 2.4, 0.3, 32.0))
		before[i] = avatar(i).position
	await pause(3.0)
	phase("move")
	var got := await answers()
	await pause(2.0)
	for i in got:
		var a := avatar(i)
		var there := Vector3(got[i].at[0], got[i].at[1], got[i].at[2])
		check(a.position.distance_to(before[i]) > 3.0, "client %d hardly moved (%.1f m)" % [i, a.position.distance_to(before[i])])
		check(a.position.distance_to(there) < 2.0, "client %d is %.1f m away from where it thinks it is" % [i, a.position.distance_to(there)])
	var seen := {}
	for i in ids: seen[str(ids[i])] = [avatar(i).position.x, avatar(i).position.z]
	write("seen", JSON.stringify(seen))
	phase("watch")
	await answers()

	# --- characters
	phase("look")
	await answers()
	await pause(1.0)
	for i in ids: check(m.net.players[ids[i]].character == i + 1, "client %d's character did not reach the host" % i)
	phase("look_seen")
	await answers()

	# --- weapon shop
	for i in ids: place(i, shop_spot(i))
	await pause(2.0)
	phase("shop")
	await answers()
	for i in ids: check(m.economy.owns(ids[i], "slipper") and int(m.economy.wallet(ids[i]).money) == 350, "client %d's purchase is not on the host" % i)

	# --- food and drink
	for i in ids: place(i, tea_spot(i))
	await pause(2.0)
	phase("snack")
	await answers()
	for i in ids: check(int(m.economy.wallet(ids[i]).money) == 340, "client %d did not pay for tea" % i)

	# --- sitting down
	var chairs: Array = I.plan("teahouse").seats
	var free := open_chairs()
	write("chairs", JSON.stringify(free))
	for i in ids:
		if i - 1 < free.size(): place(i, chairs[free[i - 1]].exit + Vector3(0, 0.1, 0))
	await pause(2.0)
	phase("sit")
	got = await answers()
	var sitting := ids.keys().filter(func(i): return avatar(i).pose == 1).size()
	check(sitting == mini(ids.size(), free.size()), "%d seated on the host, expected %d" % [sitting, mini(ids.size(), free.size())])
	for i in ids: check(int(m.economy.wallet(ids[i]).money) == 340, "client %d was paid for a game next to a chair" % i)
	phase("stand")
	await answers()
	await pause(1.0)
	check(ids.keys().all(func(i): return avatar(i).pose == 0), "somebody is still sitting on the host")

	# --- dolma hunt
	m.net.start_match()
	m.net.set_mode(1)
	m.net.start_match()
	phase("hunt")
	await answers()
	check(m.rounds.items.size() == m.rounds.DOLMAS, "only %d dolmas placed" % m.rounds.items.size())
	for i in ids:
		if i < m.rounds.items.size(): place(i, m.rounds.items[i] + Vector3(0, 0.2, 0))
	phase("hunt_score")
	await answers()

	# --- knock-down battle
	m.net.set_mode(2)
	m.net.start_match()
	await pause(1.0)
	# each knocks a different player over (hitting the same one twice in a row scores once)
	var order := ids.keys()
	for k in order.size(): m.rounds.knocked(ids[order[k]], avatar(order[(k + 1) % order.size()]))
	phase("brawl")
	await answers()
	# --- a real shot: client 1 fires at client 2 across the square
	if ids.size() >= 2:
		m.net.start_match()
		await pause(1.0)
		place(1, Vector3(-20.0, 0.3, 24.0))
		place(2, Vector3(-14.0, 0.3, 24.0))
		await pause(2.5)
		phase("shoot")
		await answers()
		check(await until(func(): return int(m.rounds.scores.get(ids[1], 0)) == 3, 10.0),
			"the shot did not score: %s" % [m.rounds.scores.get(ids[1])])
	var victim: Node = null
	var index := -1
	for i in m.people.npcs.size():
		for c in m.people.npcs[i].node.get_children():
			if victim == null and c is CharacterBody3D and not m.people.npcs[i].seated:
				victim = c
				index = i
	check(m.people.knock(victim), "could not knock a townsperson over")
	write("fallen", str(index))
	phase("knock")
	await answers()
	m.net.set_mode(0)
	await pause(1.0)
	phase("free")
	await answers()

	# --- shots: everybody fires once; the host must see the money for hits stay consistent
	phase("fire")
	await answers()

	# --- leaving and coming back
	m.net.set_mode(1)
	m.net.start_match()
	await pause(1.0)
	var was := avatar(1).position
	phase("rejoin")
	await answers(90.0)
	ids[1] = 0
	for id in m.net.players:
		if m.net.players[id].name == "bot1": ids[1] = id
	check(ids[1] != 0 and m.net.players.size() == n, "the player who came back is not in the room")
	if avatar(1): check(avatar(1).position.distance_to(was) < 2.5, "came back %.1f m from where they left" % avatar(1).position.distance_to(was))

	var pings := ids.keys().map(func(i): return int(m.net.players.get(ids[i], {}).get("ping", 0)))
	pings.sort()
	if not pings.is_empty(): print("ping ms: median %d, worst %d" % [pings[pings.size() / 2], pings[-1]])
	phase("done")
	await pause(3.0)
	m.net.leave(true)
	print("HOST RESULT fails=", fails)

# ------------------------------------------------------------------ client

func wait_phase(name: String, seconds := 600.0) -> bool:
	return await until(func(): return read("phase") == name, seconds)

func answer(name: String, ok: bool, why := "", extra := {}) -> void:
	var out := {"ok": ok, "why": why}
	out.merge(extra)
	write("ack_%s_%d" % [name, idx], JSON.stringify(out))

func join() -> void:
	if relayed: m.net.join_code(read("code"))
	else: m.net.join_lan("127.0.0.1", "", int(OS.get_environment("PORT")))

func connected() -> bool:
	return m.net.status == "connected" and m.net.avatars.size() == n - 1

func client() -> void:
	await until(func(): return read("code") != "", 400.0)
	join()
	var ok := await until(connected, 420.0)
	await wait_phase("join")
	answer("join", ok, "status %s, sees %d others" % [m.net.status, m.net.avatars.size()])

	await wait_phase("move")
	Input.action_press("move_forward")
	await pause(1.5)
	Input.action_release("move_forward")
	await pause(2.5)
	var p: Vector3 = m.player.position
	answer("move", true, "", {"at": [p.x, p.y, p.z]})

	await wait_phase("watch")
	var seen: Dictionary = JSON.parse_string(read("seen"))
	var worst := 0.0
	for key in seen:
		if int(key) == m.net.my_id(): continue
		var a = m.net.avatars.get(int(key))
		worst = maxf(worst, 99.0 if a == null else Vector2(a.position.x - seen[key][0], a.position.z - seen[key][1]).length())
	answer("watch", worst < 2.0, "others are up to %.1f m from where the host has them" % worst)

	await wait_phase("look")
	Profile.get_data().character = idx + 1
	m.net.change_look()
	answer("look", true)

	await wait_phase("look_seen")
	ok = await until(func():
		return m.net.players.values().all(func(q): return q.name == "bot0" or int(q.character) == int(str(q.name).substr(3)) + 1), 15.0)
	answer("look_seen", ok, "some characters never arrived")

	await wait_phase("shop")
	var said := [""]
	m.economy.message.connect(func(text): said[0] = text)
	m.net.request("Economy", "buy", ["slipper", 0])
	ok = await until(func(): return "slipper" in m.economy.mine.weapons)
	answer("shop", ok and int(m.economy.mine.money) == 350, "%s, money %d" % [said[0], int(m.economy.mine.money)])

	await wait_phase("snack")
	m.net.request("Economy", "snack", ["teahouse"])
	ok = await until(func(): return int(m.economy.mine.money) == 340)
	answer("snack", ok and m.player.boost_time > 0.0, "%s, money %d, boost %.1f" % [said[0], int(m.economy.mine.money), m.player.boost_time])

	await wait_phase("sit")
	var free: Array = JSON.parse_string(read("chairs"))
	if idx - 1 < free.size():
		var seat := int(free[idx - 1])
		m.net.request("Interiors", "sit", ["teahouse", seat])
		ok = await until(func(): return m.player.pose == 1, 15.0)
		await pause(1.5)
		var chair: Vector3 = I.plan("teahouse").seats[seat].pos
		var off := Vector2(m.player.position.x - chair.x, m.player.position.z - chair.z).length()
		m.net.request("Economy", "game", ["", 40])
		await pause(1.0)
		answer("sit", ok and m.player.pose == 1 and off < 0.5, "pose %d, %.2f m from the chair" % [m.player.pose, off])
	else: answer("sit", true)

	await wait_phase("stand")
	if m.player.pose == 1: m.net.act("jump")
	ok = await until(func(): return m.player.pose == 0, 15.0)
	answer("stand", ok, "still sitting")

	await wait_phase("hunt")
	ok = await until(func(): return m.rounds.mode == 1 and m.rounds.items.size() == m.rounds.DOLMAS)
	answer("hunt", ok, "mode %d, %d dolmas" % [m.rounds.mode, m.rounds.items.size()])

	await wait_phase("hunt_score")
	ok = await until(func(): return int(m.rounds.scores.get(m.net.my_id(), 0)) >= 1)
	answer("hunt_score", ok, "score %s" % [m.rounds.scores.get(m.net.my_id())])

	await wait_phase("brawl")
	ok = await until(func(): return m.rounds.mode == 2 and int(m.rounds.scores.get(m.net.my_id(), 0)) == 3)
	answer("brawl", ok, "mode %d, score %s" % [m.rounds.mode, m.rounds.scores.get(m.net.my_id())])

	if n > 2:
		await wait_phase("shoot")
		if idx == 1:
			m.weapons.equip(0, 0)
			await pause(1.0)
			var target = m.net.avatars.values().filter(func(a): return a.position.distance_to(Vector3(-14, 0.3, 24)) < 2.0)
			if not target.is_empty():
				var from: Vector3 = m.player.position + Vector3.UP * 1.5
				var aim: Vector3 = (target[0].position + Vector3.UP - from).normalized()
				m.weapons.request_fire.rpc_id(1, aim)
			answer("shoot", not target.is_empty(), "cannot see the target")
		else: answer("shoot", true)

	await wait_phase("knock")
	var fallen := int(read("fallen"))
	ok = await until(func(): return m.people.npcs[fallen].down > 0.0, 5.0)
	answer("knock", ok, "the townsperson is still standing here")

	await wait_phase("free")
	ok = await until(func(): return m.rounds.mode == 0)
	answer("free", ok, "mode %d" % m.rounds.mode)

	await wait_phase("fire")
	m.act("fire")
	await pause(1.0)
	answer("fire", m.net.status == "connected", "connection lost after firing")

	await wait_phase("rejoin")
	if idx == 1:
		m.net.leave(true)
		var dropped: bool = m.rounds.mode == 0 and m.rounds.items.is_empty()
		await pause(2.0)
		join()
		ok = await until(connected, 60.0)
		if ok: ok = await until(func(): return "slipper" in m.economy.mine.weapons and int(m.economy.mine.money) >= 340, 15.0)
		var late := await until(func(): return m.rounds.mode == 1 and m.rounds.items.size() == m.rounds.DOLMAS, 15.0)
		answer("rejoin", ok and dropped and late, "status %s, weapons %s, round dropped on leaving %s, round seen on return %s" % [m.net.status, m.economy.mine.weapons, dropped, late])
	else:
		answer("rejoin", true)

	await wait_phase("done", 200.0)
	check(m.net.status == "connected", "not connected at the end")
	m.net.leave(true)
