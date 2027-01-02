extends SceneTree
# Rules that broke once: money, identities, chairs, knock-downs, townsfolk paths, hidden items.
#   godot --headless --fixed-fps 60 -s tests/test_rules.gd
const Profile = preload("res://core/profile.gd")

var m: Node
var I: GDScript
var fails := 0

func _initialize() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	run()

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await physics_frame

func solid(hit: Dictionary) -> bool:
	return hit.collider is StaticBody3D or hit.collider is AnimatableBody3D

func run() -> void:
	await frames(20)
	I = load("res://world/interiors.gd")
	m.menu.close()

	# --- what a client says about itself
	check(Profile.clean_colors({"skin": "7b2ff7"}) == {"skin": "7b2ff7"}, "an offered colour is kept")
	check(Profile.clean_colors({"skin": "123456"}).is_empty() and Profile.clean_colors([1]).is_empty()
		and Profile.clean_colors({"skin": []}).is_empty(), "any other colour is dropped")
	check(not m.economy.check_token("aaaaaaaaaaaaaaaa", "a".repeat(100000)), "an oversized identity token is refused")
	check(m.economy.check_token("aaaaaaaaaaaaaaaa", "ab".repeat(32)), "a proper token is accepted")
	check(not m.economy.check_token("aaaaaaaaaaaaaaaa", "cd".repeat(32)), "another token for the same player is refused")

	# --- the mini-game reward needs a machine and a real game
	var chair: Dictionary = I.plan("teahouse").seats[0]
	m.player.position = chair.exit + Vector3(0, 0.1, 0)
	await frames(5)
	var money := int(m.economy.mine.money)
	m.net.request("Economy", "game", ["", 40])
	check(int(m.economy.mine.money) == money, "no reward for standing next to a chair")

	# --- somebody sitting cannot be carried off
	var other: CharacterBody3D = m.make_player(chair.exit, {})
	other.sit(chair.pos + Vector3(0, 0.3, 0), chair.yaw, chair.exit)
	await frames(2)
	m.player.position = chair.exit + Vector3(1.0, 0.1, 0)
	m.player.grab()
	check(m.player.friend == null and other.pose == 1, "a seated player is not picked up")
	other.leave()
	other.queue_free()

	# --- townsfolk: one hit knocks down, more hits earn nothing until they are up
	var people: Node = m.people
	var victim: Node = null
	var index := -1
	for i in people.npcs.size():
		for c in people.npcs[i].node.get_children():
			if victim == null and c is CharacterBody3D and not people.npcs[i].seated:
				victim = c
				index = i
	m.rounds.start_match(2)
	money = int(m.economy.mine.money)
	for k in 10:
		m.weapons.impact(victim, {"v": Vector3(0, 0, 30), "d": {"power": 9.0, "lift": 4.0}, "owner": 1})
	check(people.npcs[index].down > 0.0, "a hit townsperson falls over")
	check(int(m.economy.mine.money) - money == m.economy.HIT_REWARD and m.rounds.scores[1] == 1, "ten hits pay and score once")
	m.rounds.stop_match()

	# --- nobody is paid for a round they left
	m.rounds.start_match(1)
	m.rounds.abandon()
	check(m.rounds.mode == 0 and m.rounds.items.is_empty() and m.rounds.scores.is_empty(), "leaving drops the round")

	# --- townsfolk keep out of walls
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	m.player.position = Vector3(0, 60, 900)
	var samples := 0
	var inside := 0
	var errand_samples := 0
	var errand_inside := {}
	var errand_count := 0
	for frame in 7200:
		await physics_frame
		if frame % 10: continue
		for n in people.npcs:
			if n.loop.is_empty() or n.down > 0.0: continue
			samples += 1
			q.transform = Transform3D(Basis(), Vector3(n.node.position.x, 1.15, n.node.position.z))
			if space.intersect_shape(q, 4).any(solid): inside += 1
		# people on errands, while walking; chairs and counters are where they are meant to be
		for errand in people.errands:
			var n = errand.npc
			if not n.walking: continue
			errand_samples += 1
			q.transform = Transform3D(Basis(), Vector3(n.node.position.x, 1.15, n.node.position.z))
			if space.intersect_shape(q, 4).any(solid):
				errand_count += 1
				errand_inside[Vector2i(roundi(n.node.position.x), roundi(n.node.position.z))] = true
	check(inside < samples / 100, "walkers inside something solid: %d of %d" % [inside, samples])
	print("     errands inside something solid: %d of %d at %s" % [errand_count, errand_samples, errand_inside.keys().slice(0, 12)])
	check(errand_count < errand_samples / 25, "people on errands mostly walk clear")

	# --- every golden dolma can be reached from its door
	var big := CapsuleShape3D.new()
	big.radius = 0.7
	big.height = 2.2
	q.shape = big
	var all: Dictionary = I.collectibles()
	for id in all:
		var e: Dictionary = I.entry(id.trim_prefix("d_"))
		var xf: Transform3D = I.transform_of(e)
		var start := Vector2i(0, roundi((e.d / 2.0 + 1.6) / 0.3))
		var seen := {start: true}
		var todo := [start]
		var nearest := INF
		while not todo.is_empty() and nearest > 1.5:
			var c: Vector2i = todo.pop_back()
			var here: Vector3 = xf * Vector3(c.x * 0.3, 0, c.y * 0.3)
			nearest = minf(nearest, Vector2(here.x - all[id].x, here.z - all[id].z).length())
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next: Vector2i = c + d
				if seen.has(next) or absf(next.x * 0.3) > e.w / 2.0 + 2.0 or absf(next.y * 0.3) > e.d / 2.0 + 2.5: continue
				seen[next] = true
				q.transform = Transform3D(Basis(), xf * Vector3(next.x * 0.3, 0, next.y * 0.3) + Vector3.UP * 1.3)
				if not space.intersect_shape(q, 8).any(solid): todo.append(next)
		check(nearest <= 1.5, "%s can be reached (nearest %.2f m)" % [id, nearest])

	print("RULES RESULT fails=%d" % fails)
	quit(0 if fails == 0 else 1)
