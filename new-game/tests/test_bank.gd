extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func make_loot(match_node, pos: Vector2, vel: Vector2):
	var loot = load("res://gameplay/loot.tscn").instantiate()
	loot.position = pos
	loot.origin = Vector2(768, 455)
	loot.velocity = vel
	loot.reveal_left = 0.0
	loot.refill_triggered = true
	match_node.resources.add_child(loot)
	return loot

func clear_loot(m) -> void:
	for c in m.resources.get_children():
		m.resources.remove_child(c)
		c.free()

func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	root.add_child.call_deferred(m)
	await process_frame
	await process_frame
	m.arena.level_path = "res://levels/level_1.gd"
	m.arena.build()
	m._on_level_built()
	m.start_match()
	m.playing = false
	clear_loot(m)
	var dt := 1.0 / 60.0
	var blue_edge: float = m.banks[0].area_rect().end.x
	var orange_edge: float = m.banks[1].area_rect().position.x
	print("blue bank ends at x=", blue_edge, " orange bank starts at x=", orange_edge)

	# 1. Gold blasted hard toward the blue home stops at the line.
	var a = make_loot(m, Vector2(260, 760), Vector2(-1400, 10))
	var deepest := 9999.0
	for i in range(180):
		m._move_loot(a, dt)
		deepest = minf(deepest, a.position.x)
	check(deepest >= blue_edge, "blasted gold never enters blue home (min x=%.1f)" % deepest)

	# 2. Same toward orange home.
	var b = make_loot(m, Vector2(1230, 136), Vector2(1400, -10))
	var furthest := -9999.0
	for i in range(180):
		m._move_loot(b, dt)
		furthest = maxf(furthest, b.position.x)
	check(furthest <= orange_edge, "blasted gold never enters orange home (max x=%.1f)" % furthest)

	# 3. Gold dropped inside a home gets pushed back out.
	var c = make_loot(m, Vector2(1432, 136), Vector2.ZERO)
	for i in range(5):
		m._move_loot(c, dt)
	check(c.position.x <= orange_edge, "gold dropped inside orange home is pushed out (x=%.1f)" % c.position.x)

	# 4. A player standing inside their home cannot scoop gold lying at the line.
	clear_loot(m)
	var p1 = m.players[0]
	p1.position = Vector2(blue_edge - 4, 760)
	m.players[1].position = Vector2(1432, 600)
	var d = make_loot(m, Vector2(blue_edge + 12, 760), Vector2.ZERO)
	m._step_loot(dt)
	check(d.carrier == null, "player inside home can't pick up gold at the line")

	# 5. Normal pickup outside the home still works.
	p1.position = Vector2(470, 448)
	d.position = Vector2(480, 448)
	d.lock_left = 0.0
	m._step_loot(dt)
	check(d.carrier == p1, "normal pickup outside home still works")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
