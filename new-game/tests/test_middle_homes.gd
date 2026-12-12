extends SceneTree
## Code support for the "homes in the middle, gold at the ends" map (12-08):
## several gold zones, gold kept out of banks from any side, debris from slanted walls.
## Needs the test level res://tests/level_test_middle_homes.gd (in the tests/ folder of the package).

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func make_loot(m, pos: Vector2, vel: Vector2):
	var loot = load("res://gameplay/loot.tscn").instantiate()
	loot.position = pos
	loot.origin = pos
	loot.velocity = vel
	loot.reveal_left = 0.0
	loot.refill_triggered = true
	m.resources.add_child(loot)
	return loot

func clear_loot(m) -> void:
	for c in m.resources.get_children():
		m.resources.remove_child(c)
		c.free()

func gold(m) -> Array:
	var out := []
	for c in m.resources.get_children():
		if not c.is_queued_for_deletion():
			out.append(c)
	return out

func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	m.cargo_drops = false  # v3.5: tests the level as built (fixed crates, no lava bursts)
	m.lava_eruptions = false
	m.stuck_chance = 0.0  # 12-11: it moves refills by hand; a stuck one would stay put (stuck parts: test_stuck_parts)
	root.add_child.call_deferred(m)
	await process_frame
	await process_frame
	var A = m.arena
	A.level_path = "res://tests/level_test_middle_homes.gd"
	A.build()
	m._on_level_built()
	var dt := 1.0 / 60.0

	# Homes, spawns, zones.
	check(m.banks[0].area_rect().is_equal_approx(Rect2(624, 360, 288, 76)) and m.banks[1].area_rect().is_equal_approx(Rect2(624, 460, 288, 76)), "both banks sit in the middle (%s, %s)" % [m.banks[0].area_rect(), m.banks[1].area_rect()])
	check(m.spawns[0].is_equal_approx(Vector2(768, 398)) and m.spawns[1].is_equal_approx(Vector2(768, 498)), "players start in their homes (%s)" % [m.spawns])
	check(A.spawn_zones.size() == 2 and A.courts.size() == 2, "two gold zones, two courts")
	check(A.slot_pairs.size() == 1, "a change slot inside a home is skipped (%d left)" % A.slot_pairs.size())
	check(not A.can_spawn_at(Vector2(768, 398)) and not A.can_spawn_at(Vector2(615, 400)), "nothing can appear in or right next to a home")
	check(A.can_spawn_at(Vector2(150, 450)), "gold can appear in the west zone")

	# Opening gold: 2 in one zone and 1 at the other end, both zones get the 2 over several matches.
	var seen := {}
	var two_and_one := true
	for round in 16:
		m.start_match()
		seen[m.opening_zone] = true
		var counts := [0, 0]
		for g in gold(m):
			for z in 2:
				if A.spawn_zones[z].has_point(g.position):
					counts[z] += 1
		if counts[m.opening_zone] != 2 or counts[1 - m.opening_zone] != 1 or m.opening_zone_2 != 1 - m.opening_zone:
			two_and_one = false
	check(two_and_one, "the opening gold appears 2 in one zone and 1 at the other end")
	check(seen.size() == 2, "over 16 matches both ends get the opening gold (%s)" % [seen.keys()])

	# Refill goes to the other end.
	m.start_match()
	var first: int = m.opening_zone
	var g0 = gold(m)[0]
	g0.position += Vector2(0, 40)
	for i in 3:
		await physics_frame
	var other: Rect2 = A.spawn_zones[1 - first]
	var in_other := 0
	var refill = null
	for g in gold(m):
		if other.has_point(g.position):
			in_other += 1
			refill = g
	check(in_other == 2, "moving one opening gold makes a refill at the other end (%d there, 1 was there from the start)" % in_other)
	# A piece from the other end triggers a refill back at the first end.
	var before := 0
	for g in gold(m):
		if A.spawn_zones[first].has_point(g.position):
			before += 1
	refill.position += Vector2(0, 40)
	for i in 3:
		await physics_frame
	var back := 0
	for g in gold(m):
		if A.spawn_zones[first].has_point(g.position):
			back += 1
	check(back == before + 1, "and that refill's own refill goes back to the first end (%d -> %d there)" % [before, back])

	# Loose gold and the banks, from every side.
	m.playing = false
	clear_loot(m)
	var top: Rect2 = m.banks[0].area_rect().grow(m.loot_radius)
	var bottom: Rect2 = m.banks[1].area_rect().grow(m.loot_radius)
	var cases := [
		["from the east", Vector2(1000, 398), Vector2(-1400, 0)],
		["from the west", Vector2(540, 398), Vector2(1400, 0)],
		["from the north", Vector2(768, 250), Vector2(0, 1400)],
		["from the south", Vector2(768, 650), Vector2(0, -1400)],
		["diagonally", Vector2(560, 300), Vector2(1000, 900)],
	]
	for c in cases:
		var loot = make_loot(m, c[1], c[2])
		var entered := false
		var crossed := false
		var start_side: Vector2 = c[1]
		for i in 180:
			m._move_loot(loot, dt)
			if top.grow(-0.5).has_point(loot.position) or bottom.grow(-0.5).has_point(loot.position):
				entered = true
		# Never jumps to the far side: still on the side it came from.
		if c[0] == "from the east":
			crossed = loot.position.x < top.end.x - 1
		elif c[0] == "from the west":
			crossed = loot.position.x > top.position.x + 1
		elif c[0] == "from the north":
			crossed = loot.position.y > top.position.y + 1
		elif c[0] == "from the south":
			crossed = loot.position.y < bottom.end.y - 1
		check(not entered and not crossed, "gold blasted at the banks %s stays out and on its own side (ends at %s)" % [c[0], loot.position])
		clear_loot(m)
	# Gold dropped inside a bank leaves by the nearest side.
	var inside = make_loot(m, Vector2(640, 398), Vector2.ZERO)
	for i in 60:
		m._move_loot(inside, dt)
	check(not top.grow(-0.5).has_point(inside.position) and inside.position.x < top.position.x + 1, "gold dropped in the west end of the top bank leaves west (%s)" % inside.position)
	clear_loot(m)
	var under = make_loot(m, Vector2(768, 530), Vector2.ZERO)
	for i in 60:
		m._move_loot(under, dt)
	check(not bottom.grow(-0.5).has_point(under.position) and under.position.y > bottom.end.y - 1, "gold dropped at the south side of the bottom bank leaves south (%s)" % under.position)
	clear_loot(m)

	# Debris from a slanted wall of small squares comes out where it was hit.
	var stair: LobangWall
	for w in A.walls:
		if w.kind == LobangWall.Kind.BRICK and w.pieces.size() == 20:
			stair = w
	var blast := Vector2(480, 330)
	m.debris.clear()
	m.debris.spawn(stair, blast, m.players[0])
	var far := 0.0
	for f in m.debris.fragments:
		far = maxf(far, f.pos.distance_to(Vector2(463, 363)))
	check(m.debris.fragments.size() == 6 and far < 60.0, "bricks fly from the struck end of a slanted wall (farthest start %.0f px from it)" % far)

	# A level can set its own change-slot timing (back to back: 10 s, then every 10 s).
	A.level_path = "res://levels/level_2_back_to_back.gd"
	A.build()
	m._on_level_built()
	var no_one: Array[Vector3] = []
	A.slot_clock = 9.95
	A.step(0.1, no_one)
	var warned := 0
	for pair in A.slot_pairs:
		if pair.state == "warning":
			warned += 1
	check(A.slot_first == 10.0 and A.slot_every == 10.0 and warned == 1, "back to back: first change slot at 10 s (%d flashing)" % warned)
	A.level_path = "res://levels/level_1_wide.gd"
	A.build()
	check(A.slot_first == 25.0 and A.slot_every == 15.0, "maps without the keys keep 25 s and 15 s")
	# Back to back: gold dropped inside either bank (e.g. someone hit while standing in the other's bank)
	# comes out to a clear spot, never into the axis steel between the banks or a wall (bot thread, 12-08).
	A.level_path = "res://levels/level_2_back_to_back.gd"
	A.build()
	m._on_level_built()
	m.playing = false
	clear_loot(m)
	var stuck := []
	for bank in m.banks:
		var r: Rect2 = bank.area_rect()
		for fx in [0.05, 0.3, 0.5, 0.8, 0.97]:
			for fy in [0.1, 0.5, 0.9]:
				var start := r.position + r.size * Vector2(fx, fy)
				var loot = make_loot(m, start, Vector2.ZERO)
				for i in 90:
					m._move_loot(loot, dt)
				var bad: bool = not A.floor_rect.has_point(loot.position)
				for b in m.banks:
					if b.area_rect().grow(m.loot_radius - 0.5).has_point(loot.position):
						bad = true
				for wall: Rect2 in A.solid_rects():
					if wall.grow(9.5).has_point(loot.position):
						bad = true
				if bad:
					stuck.append([start, loot.position])
				clear_loot(m)
	check(stuck.is_empty(), "back to back: gold dropped anywhere in a bank comes out clear of walls (%d stuck: %s)" % [stuck.size(), str(stuck.slice(0, 3))])
	# Gold blasted along the axis wall toward the banks doesn't end up inside it.
	var shots := [[Vector2(1000, 420), Vector2(-900, 60)], [Vector2(1000, 476), Vector2(-900, -60)], [Vector2(530, 420), Vector2(900, 60)], [Vector2(530, 476), Vector2(900, -60)]]
	var bad_shots := 0
	for sh in shots:
		var loot = make_loot(m, sh[0], sh[1])
		for i in 120:
			m._move_loot(loot, dt)
		for wall: Rect2 in A.solid_rects():
			if wall.grow(9.5).has_point(loot.position):
				bad_shots += 1
		for b in m.banks:
			if b.area_rect().grow(m.loot_radius - 0.5).has_point(loot.position):
				bad_shots += 1
		clear_loot(m)
	check(bad_shots == 0, "gold blasted at the bank ends ends up outside banks and walls (%d bad)" % bad_shots)
	# The old maps are unchanged: one zone, gold in the middle.
	A.level_path = "res://levels/level_1.gd"
	A.build()
	m._on_level_built()
	m.start_match()
	check(A.spawn_zones.size() == 1 and A.courts.size() == 1 and m.opening_zone == 0, "the old map still has one gold zone and one court")
	print("FAILURES: %d" % failures)
	quit(failures)
