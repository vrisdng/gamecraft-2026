extends SceneTree
## Stuck parts (user 12-11): some parts appear stuck in the ground or under wreckage; tapping BANG next to one pulls
## at it. ZIP needs 10 taps, PUFF 8, the robot 6 (rubble 1.5x); progress stays with the part and slips back unpressed.

var failures := 0
var m


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func clear_parts() -> void:
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.free()


## A part stuck `how` (1 ground, 2 rubble) in zone 0.
func stuck_part(how: int) -> LobangLoot:
	clear_parts()
	m.stuck_chance = 1.0
	m.rubble_share = 1.0 if how == 2 else 0.0
	m._spawn_gold(0, true)
	var loot: LobangLoot = m.resources.get_child(0)
	loot.reveal_left = 0.0
	# The middle of the zone: open floor all round, so nobody stood beside it gets pushed out of a wall.
	loot.position = m.arena.spawn_zones[0].get_center()
	loot.origin = loot.position
	return loot


## `p` (as `kind`) right next to `loot`, facing it, nothing in hand, the other player out of the way.
func beside(p: LobangPlayer, kind: int, loot: LobangLoot, side := -1.0) -> void:
	p.apply_kind(kind)
	p.reset_at(loot.position + Vector2(side * (p.body_radius + 12.0), 0))
	p.facing = Vector2(-side, 0)
	p.is_bot = true
	p.bot_move = Vector2.ZERO


func tap(p: LobangPlayer) -> void:
	p.bot_press(&"charge")
	await frames(2)
	p.bot_press(&"release")
	await frames(2)


func _initialize() -> void:
	m = load("res://main.tscn").instantiate()
	m.cargo_drops = false
	m.lava_eruptions = false
	root.add_child.call_deferred(m)
	await process_frame
	await process_frame
	m.arena.level_path = "res://levels/level_3_four_corners.gd"
	m.arena.build()
	m._on_level_built()
	m.start_match()
	var p1: LobangPlayer = m.players[0]
	var p2: LobangPlayer = m.players[1]
	for p in m.players:
		p.is_bot = true
		p.bot_move = Vector2.ZERO
		p.reset_at(m.arena.homes[p.player_number - 1].get_center())
	var events: Array = []
	m.part_mashed.connect(func(p: LobangPlayer, loot: LobangLoot, freed: bool) -> void: events.append([p, loot, freed]))
	var blew := [0]
	for p in m.players:
		p.detonated.connect(func(_a, _b, _c, _d, _e) -> void: blew[0] += 1)

	# 1. The opening drop is never stuck; later parts can be.
	var opening_stuck := 0
	for loot: LobangLoot in m.resources.get_children():
		if loot.stuck != LobangLoot.Stuck.NONE:
			opening_stuck += 1
	check(m.resources.get_child_count() == m.opening_loot and opening_stuck == 0, "the opening drop is never stuck")
	clear_parts()
	m.stuck_chance = 1.0
	m.rubble_share = 0.5
	var kinds := {}
	for i in 30:
		m._spawn_gold(i % 4, true)
	for loot: LobangLoot in m.resources.get_children():
		kinds[loot.stuck] = true
	check(kinds.has(LobangLoot.Stuck.GROUND) and kinds.has(LobangLoot.Stuck.RUBBLE) and not kinds.has(LobangLoot.Stuck.NONE),
		"with stuck_chance 1 every later part is stuck, in the ground or under rubble")
	m.stuck_chance = 0.0
	clear_parts()
	m._spawn_gold(0, true)
	check((m.resources.get_child(0) as LobangLoot).stuck == LobangLoot.Stuck.NONE, "with stuck_chance 0 none are")

	# 2. Standing on one doesn't pick it up.
	var loot := stuck_part(1)
	p1.apply_kind(LobangCharacters.Kind.BALANCED)
	p1.reset_at(loot.position)
	await frames(20)
	check(loot.carrier == null and p1.inventory.is_empty() and loot.stuck == LobangLoot.Stuck.GROUND, "a stuck part can't just be picked up")

	# 3. A tap next to it pulls once: no BANG, no lunge, no cooldown.
	beside(p1, LobangCharacters.Kind.BALANCED, loot)
	var at := p1.position
	blew[0] = 0
	events.clear()
	await tap(p1)
	check(events.size() == 1 and is_equal_approx(loot.mash, 1.0 / 8.0) and blew[0] == 0 and p1.position.distance_to(at) < 1.0 and p1.cooldown_left == 0.0,
		"a tap beside it pulls once (1/8 for PUFF): no BANG, no lunge, no cooldown (%d %.3f %d %.1f %.2f)" % [events.size(), loot.mash, blew[0], p1.position.distance_to(at), p1.cooldown_left])
	# Holding charges a BANG as usual and doesn't pull.
	p1.bot_press(&"charge")
	await frames(20)
	p1.bot_press(&"release")
	await frames(30)
	check(blew[0] == 1 and events.size() == 1, "holding BANG there still charges and fires a BANG")
	# Facing away: a tap is an ordinary tap BANG.
	p1.cooldown_left = 0.0
	beside(p1, LobangCharacters.Kind.BALANCED, loot)
	p1.facing = Vector2.LEFT
	blew[0] = 0
	await tap(p1)
	await frames(20)
	check(blew[0] == 1 and events.size() == 1, "facing away, a tap is an ordinary BANG")

	# 4. Taps needed per character; the last one puts it straight into your hands.
	for row in [[LobangCharacters.Kind.AGILE, 10], [LobangCharacters.Kind.BALANCED, 8], [LobangCharacters.Kind.HEAVY, 6]]:
		loot = stuck_part(1)
		beside(p1, row[0], loot)
		p1.cooldown_left = 0.0
		for i in row[1] - 1:
			await tap(p1)
		var still: bool = loot.stuck == LobangLoot.Stuck.GROUND and loot.carrier == null
		await tap(p1)
		check(still and loot.stuck == LobangLoot.Stuck.NONE and loot.carrier == p1 and p1.inventory.has(loot),
			"%s pulls it out of the ground in %d taps, straight into their hands" % [LobangCharacters.DATA[row[0]].name, row[1]])
		p1.inventory.clear()

	# 5. Rubble takes 1.5x; then it is an ordinary loose part.
	loot = stuck_part(2)
	beside(p1, LobangCharacters.Kind.HEAVY, loot)
	for i in 8:
		await tap(p1)
	var still_rubble := loot.stuck == LobangLoot.Stuck.RUBBLE
	await tap(p1)
	check(still_rubble and loot.stuck == LobangLoot.Stuck.NONE and events.back()[2], "the robot clears rubble in 9 taps (6 x 1.5)")
	await frames(30)
	check(loot.carrier == p1, "then it is loose and slides out to the robot's feet, who picks it up")
	p1.inventory.clear()

	# 6. Unpressed it slips back a step after 1 s, then every 0.5 s.
	loot = stuck_part(1)
	beside(p1, LobangCharacters.Kind.BALANCED, loot)
	for i in 4:
		await tap(p1)
	var four := loot.mash
	await frames(54)
	var held := loot.mash
	await frames(10)
	var one_back := loot.mash
	await frames(30)
	check(is_equal_approx(four, 0.5) and is_equal_approx(held, 0.5) and is_equal_approx(one_back, 0.375) and is_equal_approx(loot.mash, 0.25),
		"left alone: holds 1 s, then slips back a step every 0.5 s (%.3f %.3f %.3f %.3f)" % [four, held, one_back, loot.mash])

	# 7. Progress belongs to the part: the one who lands the last tap gets it.
	loot = stuck_part(1)
	beside(p1, LobangCharacters.Kind.BALANCED, loot)
	for i in 7:
		await tap(p1)
	beside(p2, LobangCharacters.Kind.BALANCED, loot, 1.0)
	p1.reset_at(m.arena.homes[0].get_center())
	await tap(p2)
	check(loot.carrier == p2 and p2.inventory.has(loot), "P1 taps 7 of 8, P2 lands the last tap and gets it")
	p2.inventory.clear()
	p2.reset_at(m.arena.homes[1].get_center())

	# 8. A part a wall grows over comes unstuck (it would be out of reach for good).
	loot = stuck_part(1)
	for w: LobangWall in m.arena.walls:
		if w.blocks():
			w.pieces[0] = Rect2(loot.position - Vector2(30, 30), Vector2(60, 60))
			break
	await frames(2)
	check(loot.stuck == LobangLoot.Stuck.NONE, "a stuck part under a new wall comes unstuck")

	print("FAILURES: %d" % failures)
	quit(failures)
