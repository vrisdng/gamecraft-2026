extends SceneTree
## A lunge stops at a pit's edge (design rule: the lunge can't take you over a pit). Walking in still sends you home.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	m.cargo_drops = false  # v3.5: tests the level as built (fixed crates, no lava bursts)
	m.lava_eruptions = false
	root.add_child.call_deferred(m)
	await process_frame
	await process_frame
	m.arena.level_path = "res://levels/level_1.gd"
	m.arena.build()
	m._on_level_built()
	m.start_match()
	var pit: Rect2 = m.arena.pits[0]
	var p1 = m.players[0]
	var home: Vector2 = m.spawns[0]
	for hold in [0.1, 1.55]:
		p1.reset_at(Vector2(pit.get_center().x, pit.position.y - 20))
		p1.facing = Vector2.DOWN
		p1.is_bot = true
		p1.bot_move = Vector2.ZERO
		var blew := [false]
		var cb := func(a, b, c, d, f): blew[0] = true
		p1.detonated.connect(cb)
		p1.bot_press(&"charge")
		for i in roundi(hold * 60.0):
			await physics_frame
		p1.bot_press(&"release")
		for i in 30:
			await physics_frame
		p1.detonated.disconnect(cb)
		check(blew[0] and not m.arena.pit_at(p1.position) and p1.position.distance_to(home) > 50.0 and p1.position.y < pit.position.y, "a %.2f s BANG toward a pit stops at the edge and still blows (%s)" % [hold, p1.position])
		for i in 80:
			await physics_frame
	# Walking in still drops you.
	p1.reset_at(Vector2(pit.get_center().x, pit.position.y - 20))
	p1.bot_move = Vector2.DOWN
	for i in 30:
		await physics_frame
	check(p1.position.distance_to(home) < 30.0, "walking into the pit still sends you home (%s)" % p1.position)
	p1.is_bot = false
	print("FAILURES: %d" % failures)
	quit(failures)
