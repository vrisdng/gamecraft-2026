extends SceneTree
# Headless checks for the version-3 pieces on the wide map: corner door, serving hatch (low wall), change slots.
var failures := 0
var m
const K := LobangCharacters.Kind

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func press(action: String, on: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	Input.parse_input_event(ev)

func frames(n: int) -> void:
	for i in range(n):
		await physics_frame

func fresh() -> void:
	for a in ["p1_left", "p1_right", "p1_up", "p1_down", "p1_bang", "p2_left", "p2_right", "p2_up", "p2_down", "p2_bang"]:
		press(a, false)
	await frames(2)
	m.picks[0] = K.BALANCED
	m.picks[1] = K.BALANCED
	m.start_match()
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.free()
	m.issued = m.total_gold
	m.refill_requests = 0
	await frames(2)

func place(p, pos: Vector2, facing: Vector2) -> void:
	p.position = pos
	p.velocity = Vector2.ZERO
	p.knockback = Vector2.ZERO
	p.facing = facing
	p.cooldown_left = 0.0
	p.stun_left = 0.0

func bang(prefix: String, hold: float) -> void:
	press(prefix + "_bang", true)
	await frames(maxi(1, roundi(hold * 60.0)))
	press(prefix + "_bang", false)
	await frames(24)

func walk(action: String, seconds: float) -> void:
	press(action, true)
	await frames(roundi(seconds * 60.0))
	press(action, false)
	await frames(1)

func _initialize() -> void:
	m = load("res://main.tscn").instantiate()
	m.cargo_drops = false  # v3.5: tests the level as built (fixed crates, no lava bursts)
	m.lava_eruptions = false
	root.add_child.call_deferred(m)
	await process_frame
	await process_frame
	var A = m.arena
	var p1 = m.players[0]
	var p2 = m.players[1]
	check(LobangLevels.LIST.has("res://levels/level_1_wide.gd"), "the wide version-3 map is in the map list")
	A.level_path = "res://levels/level_1_wide.gd"
	A.build()
	m._on_level_built()
	check(A.corner_doors.size() == 2 and A.low_walls.size() == 2 and A.slot_pairs.size() == 4, "2 corner doors, 2 hatches, 4 slot pairs (%d, %d, %d)" % [A.corner_doors.size(), A.low_walls.size(), A.slot_pairs.size()])
	var stopgap := false
	for r in A.solid_rects():
		if r == Rect2(644, 332, 24, 72):
			stopgap = true
	check(not stopgap and A.low_rects().has(Rect2(644, 332, 24, 72)), "the hatch is a low wall, not steel")

	# --- corner door: a BANG swings it to its other frame; whoever stands there is shoved out ---
	await fresh()
	var door: Dictionary = A.corner_doors[0] if A.corner_doors[0].wall.hinge.x < A.center.x else A.corner_doors[1]
	var wall = door.wall
	var frames_list: Array = door.frames
	check(wall.pieces[0] == frames_list[0], "blue corner door starts in its first frame")
	place(p1, Vector2(620, 540), Vector2.RIGHT)
	var landing: Rect2 = frames_list[1]
	place(p2, landing.get_center(), Vector2.LEFT)
	await bang("p1", 0.1)
	check(wall.pieces[0] == frames_list[1], "a BANG swings the corner door to its other frame")
	check(not landing.grow(p2.body_radius - 1.0).has_point(p2.position) and p2.stun_left > 0.0, "someone standing where it lands is shoved out (%s) and stunned" % p2.position)
	await frames(80)
	place(p1, Vector2(620, 540), Vector2.RIGHT)
	await walk("p1_right", 0.6)
	check(p1.position.x > 672.0, "with the door swung away you walk from the vestibule into the court (x=%.0f)" % p1.position.x)

	# --- serving hatch: people can't pass, blasts and gold can ---
	await fresh()
	place(p1, Vector2(610, 368), Vector2.RIGHT)
	place(p2, m.spawns[1], Vector2.LEFT)
	await walk("p1_right", 1.0)
	check(p1.position.x < 644.0 - p1.body_radius + 1.0, "you can't walk through the hatch (x=%.0f)" % p1.position.x)
	place(p1, Vector2(618, 368), Vector2.RIGHT)
	place(p2, Vector2(700, 368), Vector2.LEFT)
	await bang("p1", 0.8)
	check(p2.stun_left > 0.0, "a medium BANG goes through the hatch and stuns the one behind it")
	var loot = m.LOOT.instantiate()
	m.resources.add_child(loot)
	loot.reveal_left = 0.0
	loot.refill_triggered = true
	loot.position = Vector2(615, 368)
	loot.velocity = Vector2(520, 0)
	for i in range(60):
		m._move_loot(loot, 1.0 / 60.0)
	check(loot.position.x > 668.0, "loose gold slides through the hatch (x=%.0f)" % loot.position.x)

	# --- change slots ---
	await fresh()
	m.playing = false
	A.slot_clock = 24.95
	A.step(0.1, [] as Array[Vector3])
	var warned: Array = []
	for pair in A.slot_pairs:
		if pair.state == "warning":
			warned.append(pair)
	check(warned.size() == 1, "25 s in, one slot pair starts flashing")
	var pair: Dictionary = warned[0]
	var p0: Vector2 = pair.points[0]
	var blocker: Array[Vector3] = [Vector3(p0.x, p0.y, 14.0)]
	A.step(3.1, blocker)
	check(pair.state == "warning", "it waits while someone stands on the spot")
	var walls_before: int = A.walls.size()
	var barrels_before: int = A.barrels.size()
	A.step(0.1, [] as Array[Vector3])
	var added: int = A.walls.size() - walls_before + A.barrels.size() - barrels_before
	check(pair.state == "filled" and added == pair.points.size() and pair.points.size() == 2, "then the same %s appears on the slot and its twin" % pair.piece)
	for w in pair.walls:
		w.shatter(w.center())
	for b in pair.barrels:
		A.barrels.erase(b)
	A.step(0.1, [] as Array[Vector3])
	check(pair.state == "empty", "once both pieces are gone the slot pair is free again")
	A.slot_clock = 39.95
	A.step(0.1, [] as Array[Vector3])
	var warned2 := 0
	for pp in A.slot_pairs:
		if pp.state == "warning":
			warned2 += 1
	check(warned2 == 1, "15 s later the next slot pair flashes")

	print("FAILURES: ", failures)
	quit(failures)
