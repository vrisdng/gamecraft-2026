extends SceneTree
## 12-08: crates drop items (SHOES, MAGNET, FULL, SHIELD), and change slots can name the piece they grow.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func clear(m) -> void:
	for container in [m.resources, m.items]:
		for c in container.get_children():
			container.remove_child(c)
			c.free()

func give_gold(m, p, n: int) -> void:
	for i in n:
		var loot = load("res://gameplay/loot.tscn").instantiate()
		loot.position = p.position
		loot.origin = p.position
		loot.reveal_left = 0.0
		loot.refill_triggered = true
		loot.carrier = p
		loot.hide()
		m.resources.add_child(loot)
		p.inventory.append(loot)

func floor_gold(m, at: Vector2):
	var loot = load("res://gameplay/loot.tscn").instantiate()
	loot.position = at
	loot.origin = at
	loot.reveal_left = 0.0
	loot.refill_triggered = true
	m.resources.add_child(loot)
	return loot

func item_at(m, kind: int, at: Vector2):
	var item := LobangItem.new()
	item.kind = kind
	item.position = at
	item.reveal_left = 0.0
	m.items.add_child(item)
	return item

func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	m.cargo_drops = false  # v3.5: tests the level as built (fixed crates, no lava bursts)
	m.lava_eruptions = false
	root.add_child(m)
	await process_frame
	var A = m.arena

	# 1. Change slots can name their piece.
	A.level_path = "res://tests/level_test_items.gd"
	A.build()
	m._on_level_built()
	var onlys := []
	for pair in A.slot_pairs:
		onlys.append([pair.points.size(), pair.only])
	print("slot pairs: ", onlys)
	check(onlys.size() == 4, "four slot pairs (%d)" % onlys.size())
	check(onlys.has([2, "crate"]) and onlys.has([2, ""]), "a half slot naming crate keeps it, a plain point stays random")
	check(onlys.has([2, "barrel"]), "fixed twins: the piece named on either twin is kept")
	check(onlys.has([1, ""]), "an unknown piece name falls back to random")
	A.slot_clock = 0.0
	A._next_slot = 0.0
	var grown := {}
	var none: Array[Vector3] = []
	for round in 40:
		for pair in A.slot_pairs:
			pair.state = "empty"
			pair.walls = []
			pair.barrels = []
		A._next_slot = A.slot_clock
		A.step(0.01, none)
		for pair in A.slot_pairs:
			if pair.state == "warning":
				var key: String = "%s|%s" % [pair.only, pair.piece]
				grown[key] = grown.get(key, 0) + 1
	print("grown: ", grown)
	var bad := 0
	for key: String in grown:
		var parts := key.split("|")
		if parts[0] != "" and parts[0] != parts[1]:
			bad += 1
	check(bad == 0 and grown.has("crate|crate"), "a slot that names crate always grows a crate (%s)" % str(grown))

	# 1a. Belts carry loose gold along; plain speed strips don't; a wall stops it; off the end it stops.
	var bdt := 1.0 / 60.0
	var on_belt = floor_gold(m, Vector2(320, 400))
	var on_strip = floor_gold(m, Vector2(320, 460))
	var to_post = floor_gold(m, Vector2(320, 520))
	for i in 60:
		for g in [on_belt, on_strip, to_post]:
			m._move_loot(g, bdt)
	check(absf(on_belt.position.x - 470.0) < 3.0 and absf(on_belt.position.y - 400.0) < 0.5, "a belt carries gold 150 px in 1 s (at %s)" % on_belt.position)
	check(on_strip.position.distance_to(Vector2(320, 460)) < 0.5, "a plain speed strip doesn't move gold")
	for i in 240:
		for g in [on_belt, to_post]:
			m._move_loot(g, bdt)
	check(on_belt.position.x >= 700.0 and on_belt.position.x < 712.0, "off the end of the belt it stops right away (at %s)" % on_belt.position)
	check(to_post.position.x < 560.0 - 9.0 and to_post.position.x > 540.0, "a wall across the belt stops the gold in front of it (at %s)" % to_post.position)
	var spinning = floor_gold(m, Vector2(320, 400))
	spinning.velocity = Vector2(0, -300)
	for i in 6:
		m._move_loot(spinning, bdt)
	check(spinning.position.x > 330.0, "gold knocked across a belt still drifts while on it")
	var hidden = floor_gold(m, Vector2(340, 400))
	hidden.reveal_left = 1.0
	for i in 30:
		m._move_loot(hidden, bdt)
	check(hidden.position.distance_to(Vector2(340, 400)) < 0.5, "gold still appearing (not revealed) doesn't drift")
	clear(m)

	# 1b. Refills: a random zone other than the one the taken piece came from (user 12-08: not always the next corner).
	check(A.spawn_zones.size() == 4, "test level has four gold zones")
	var bad_zone := 0
	var went := {}
	for i in 2000:
		var z: int = m.other_zone(1)
		if z == 1 or z < 0 or z > 3:
			bad_zone += 1
		went[z] = went.get(z, 0) + 1
	print("refills from zone 1: ", went)
	check(bad_zone == 0 and went.size() == 3 and went.values().min() > 550, "from zone 1 the refill goes to 0, 2 or 3 about evenly, never back to 1 (%s)" % str(went))

	# 1c. Heavy slowed (user 12-08): a little slower than Balanced with any load.
	var H: Dictionary = LobangCharacters.DATA[LobangCharacters.Kind.HEAVY]
	var B: Dictionary = LobangCharacters.DATA[LobangCharacters.Kind.BALANCED]
	var slower: bool = H.move_speed < B.move_speed
	for n in [1, 2, 3]:
		slower = slower and H.carry_speed * pow(H.carry_factor, n - 1) < B.carry_speed * pow(B.carry_factor, n - 1)
	check(slower and H.move_speed == 150.0 and H.carry_speed == 100.0, "Heavy 150 empty, 100 carrying (user 12-11: slower): slower than Balanced empty and with 1, 2 or 3 gold")

	# 1d. Gold never comes to rest on a low wall (a match stalled at 4:4 with the last gold on a hatch a Heavy couldn't reach).
	var dt := 1.0 / 60.0
	for path in ["res://levels/level_1_wide.gd", "res://levels/level_2_back_to_back.gd", "res://levels/level_3_four_corners.gd"]:
		A.level_path = path
		A.build()
		m._on_level_built()
		clear(m)
		var stuck_on := 0
		var far_off := 0
		for wall: Rect2 in A.low_rects():
			for t in [0.2, 0.5, 0.8]:
				var start := wall.position + wall.size * Vector2(t if wall.size.x > wall.size.y else 0.5, t if wall.size.y >= wall.size.x else 0.5)
				var loot = floor_gold(m, start)
				for i in 90:
					m._move_loot(loot, dt)
				var thick := minf(wall.size.x, wall.size.y) * 0.5 + 19.0 > LobangLoot.REACH
				var inside := false
				for w: Rect2 in A.low_rects():
					if w.has_point(loot.position):
						inside = true
				if thick and inside:
					stuck_on += 1
				elif not thick and loot.position.distance_to(start) > 0.5:
					stuck_on += 1
				elif not wall.grow(12).has_point(loot.position):
					far_off += 1
				clear(m)
		check(A.low_rects().size() > 0 and stuck_on == 0 and far_off == 0, "%s: gold left on a thick low wall slides just off it, on a thin one it stays (%d walls, %d wrong, %d slid too far)" % [path.get_file(), A.low_rects().size(), stuck_on, far_off])
	# A Heavy beside a 24-thick hatch picks up gold that stopped on it.
	A.level_path = "res://levels/level_1_wide.gd"
	A.build()
	m._on_level_built()
	m.start_match()
	clear(m)
	m.picks[1] = LobangCharacters.Kind.HEAVY
	m._apply_picks()
	var hatch: Rect2 = A.low_rects()[0]
	var hv = m.players[1]
	hv.is_bot = true
	m.players[0].is_bot = true
	m.players[0].reset_at(Vector2(1300, 200))
	hv.reset_at(Vector2(hatch.end.x + hv.body_radius + 1.0, hatch.get_center().y))
	var on_hatch = floor_gold(m, hatch.get_center())
	for i in 60:
		await physics_frame
	check(m.players[1].inventory.has(on_hatch) or m.players[0].inventory.has(on_hatch) or (hv.position.distance_to(on_hatch.position) > 28.0 and not hatch.has_point(on_hatch.position)), "gold on a 24-thick hatch ends up where it can be picked up")
	if not hv.inventory.has(on_hatch):
		hv.bot_move = hv.position.direction_to(on_hatch.position)
		for i in 60:
			await physics_frame
		hv.bot_move = Vector2.ZERO
	check(hv.inventory.has(on_hatch), "the Heavy gets it")
	m.picks[1] = LobangCharacters.Kind.BALANCED
	m._apply_picks()

	# 2. A crate broken by a BANG drops an item where it stood.
	A.level_path = "res://levels/level_1.gd"
	A.build()
	m._on_level_built()
	m.start_match()
	clear(m)
	var p1 = m.players[0]
	var p2 = m.players[1]
	p1.is_bot = true
	p2.is_bot = true
	var crate: LobangWall
	for wall in A.walls:
		if wall.kind == LobangWall.Kind.CRATE and wall.alive:
			crate = wall
			break
	var at: Vector2 = crate.center()
	p1.reset_at(at + Vector2(-50, 0))
	p2.reset_at(Vector2(1300, 700))
	var alive_before := []
	for wall in A.walls:
		if wall.kind == LobangWall.Kind.CRATE and wall.alive:
			alive_before.append(wall)
	m._fire({"player": p1, "point": p1.position, "power": 1.0, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0})
	var broke := 0
	for wall in alive_before:
		if not wall.alive:
			broke += 1
	var dropped: Array = m.items.get_children()
	var under := 0
	for item in dropped:
		if (item as Node2D).position.distance_to(at) < 1.0:
			under += 1
	check(not crate.alive and dropped.size() == broke and under == 1, "each broken crate drops one item where it stood (%d broken, %d items)" % [broke, dropped.size()])

	# 3. Odds: strong items likelier the further behind the breaker is.
	m.scores[0] = 0
	m.scores[1] = 0
	check(is_equal_approx(m.strong_chance(p1), 0.25) and is_equal_approx(m.strong_chance(null), 0.25), "level scores: 25% strong")
	m.scores[1] = 2
	check(is_equal_approx(m.strong_chance(p1), 0.55), "two behind: 55%% strong (%.2f)" % m.strong_chance(p1))
	check(is_equal_approx(m.strong_chance(p2), 0.1), "ahead: 10%% strong (%.2f)" % m.strong_chance(p2))
	m.scores[1] = 4
	check(is_equal_approx(m.strong_chance(p1), 0.7), "far behind: capped at 70%% (%.2f)" % m.strong_chance(p1))
	m.scores[1] = 0
	var strong := 0
	var seen := {}
	for i in 4000:
		var k: int = m.roll_item(p1)
		seen[k] = true
		if LobangItem.is_strong(k):
			strong += 1
	check(seen.size() == 4 and absf(strong / 4000.0 - 0.25) < 0.03, "4000 rolls at level scores: all four items, %.1f%% strong" % (strong / 40.0))

	# 4. Walking onto an item takes it; it works at once.
	clear(m)
	var picked := []
	m.item_picked.connect(func(who, kind): picked.append([who, kind]))
	p1.reset_at(Vector2(300, 760))
	item_at(m, LobangItem.Kind.SHOES, Vector2(360, 760))
	p1.bot_move = Vector2.RIGHT
	for i in 30:
		await physics_frame
	check(picked.size() == 1 and picked[0][0] == p1 and p1.shoes_left > 5.0 and m.items.get_child_count() == 0, "walking over an item takes it (%s)" % str(picked))
	# SHOES: faster.
	p1.reset_at(Vector2(300, 760))
	p1.bot_move = Vector2.RIGHT
	for i in 30:
		await physics_frame
	var plain: float = p1.position.x - 300.0
	p1.reset_at(Vector2(300, 760))
	p1.take_item(LobangItem.Kind.SHOES)
	for i in 30:
		await physics_frame
	var fast: float = p1.position.x - 300.0
	check(absf(fast / plain - 1.35) < 0.03, "SHOES: 1.35 times as fast (%.1f vs %.1f px)" % [fast, plain])
	p1.bot_move = Vector2.ZERO
	for i in 400:
		await physics_frame
	check(p1.shoes_left == 0.0, "SHOES run out after 6 s")

	# 5. MAGNET pulls nearby loose gold in; gold further away stays.
	clear(m)
	p1.reset_at(Vector2(500, 700))
	p1.take_item(LobangItem.Kind.MAGNET)
	var near = floor_gold(m, Vector2(620, 700))
	var far = floor_gold(m, Vector2(500 + 260, 560))
	var far_start: Vector2 = far.position
	for i in 120:
		await physics_frame
	check(p1.inventory.has(near), "MAGNET: gold 120 px away is pulled in and picked up")
	check(far.carrier == null and far.position.distance_to(far_start) < 1.0, "MAGNET: gold out of reach doesn't move")
	p1.magnet_left = 0.0

	# 6. FULL: pressing BANG fires a full BANG at once.
	clear(m)
	p1.reset_at(Vector2(500, 760))
	p2.reset_at(Vector2(560, 760))
	p1.facing = Vector2.RIGHT
	p1.take_item(LobangItem.Kind.FULL)
	give_gold(m, p2, 2)
	var shots := []
	var cb := func(who, power, over, perfect, facing): shots.append(power)
	p1.detonated.connect(cb)
	p1.bot_press(&"charge")
	for i in 12:
		await physics_frame
	p1.bot_press(&"release")
	for i in 4:
		await physics_frame
	p1.detonated.disconnect(cb)
	check(shots == [1.0] and not p1.full_ready and not p1.charging, "FULL: one press fires a full BANG right away (%s)" % str(shots))
	check(p2.inventory.is_empty(), "FULL: it knocks all the gold loose")
	for i in 90:
		await physics_frame

	# 7. SHIELD blocks the next hit, then it's gone.
	clear(m)
	p1.reset_at(Vector2(500, 760))
	p2.reset_at(Vector2(560, 760))
	p2.take_item(LobangItem.Kind.SHIELD)
	give_gold(m, p2, 2)
	m._fire({"player": p1, "point": p1.position, "power": 1.0, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0})
	check(p2.inventory.size() == 2 and p2.stun_left == 0.0 and p2.knockback == Vector2.ZERO and p2.shield_left == 0.0, "SHIELD: a full BANG does nothing and uses the shield up")
	m._fire({"player": p1, "point": p1.position, "power": 1.0, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0})
	check(p2.inventory.is_empty(), "the next BANG lands")
	# Ram and debris and barrels are blocked too.
	p2.reset_at(Vector2(560, 760))
	p2.take_item(LobangItem.Kind.SHIELD)
	give_gold(m, p2, 1)
	m._on_rammed_player(p1, p2)
	check(p2.inventory.size() == 1 and p2.stun_left == 0.0 and p2.shield_left == 0.0, "SHIELD blocks a ram")
	p2.reset_at(Vector2(560, 760))
	p2.take_item(LobangItem.Kind.SHIELD)
	give_gold(m, p2, 1)
	m._environment_blast(Vector2(600, 760), 136.0)
	check(p2.inventory.size() == 1 and p2.shield_left == 0.0, "SHIELD blocks a barrel blast")
	p2.reset_at(Vector2(560, 760))
	p2.take_item(LobangItem.Kind.SHIELD)
	m.debris.fragments.append({"pos": Vector2(520, 760), "vel": Vector2(600, 0), "left": 1.0, "owner": p1})
	m.debris.step(1.0 / 60.0, m.players, m.banks)
	m.debris.step(1.0 / 60.0, m.players, m.banks)
	m.debris.step(1.0 / 60.0, m.players, m.banks)
	check(p2.stun_left == 0.0 and p2.shield_left == 0.0, "SHIELD blocks a flying brick")
	p2.reset_at(Vector2(560, 760))
	p2.take_item(LobangItem.Kind.SHIELD)
	for i in 620:
		await physics_frame
	check(p2.shield_left == 0.0, "SHIELD runs out after 10 s")

	# 8. Items on the floor go away after a while; a new match clears them and everyone's items.
	clear(m)
	item_at(m, LobangItem.Kind.MAGNET, Vector2(1000, 200)).life_left = 0.5
	for i in 40:
		await physics_frame
	check(m.items.get_child_count() == 0, "an item nobody takes disappears")
	item_at(m, LobangItem.Kind.MAGNET, Vector2(1000, 200))
	p1.take_item(LobangItem.Kind.SHIELD)
	p1.take_item(LobangItem.Kind.FULL)
	m.start_match()
	await process_frame
	check(m.items.get_child_count() == 0 and p1.shield_left == 0.0 and not p1.full_ready, "a new match clears items")
	print("FAILURES: %d" % failures)
	quit(failures)
