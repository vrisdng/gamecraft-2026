extends SceneTree
## User 12-11: a part that falls into lava doesn't come back where it first appeared; it comes back in one of the
## other gold zones, picked at random.

var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func zone_of(m, at: Vector2) -> int:
	for k in m.arena.spawn_zones.size():
		if (m.arena.spawn_zones[k] as Rect2).has_point(at):
			return k
	return -1


func clear_parts(m) -> void:
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.free()


func one_part(m, zone: int) -> LobangLoot:
	clear_parts(m)
	m._spawn_gold(zone)
	var loot: LobangLoot = m.resources.get_child(0)
	loot.reveal_left = 0.0
	return loot


func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	m.cargo_drops = false
	m.lava_eruptions = false
	root.add_child.call_deferred(m)
	await process_frame
	await process_frame
	m.arena.level_path = "res://levels/level_3_four_corners.gd"
	m.arena.build()
	m._on_level_built()
	m.start_match()
	for p in m.players:
		p.is_bot = true
		p.bot_move = Vector2.ZERO
		p.reset_at(m.arena.homes[p.player_number - 1].get_center())
	var zones: int = m.arena.spawn_zones.size()
	var pit: Rect2 = m.arena.pits[0]
	var events: Array = []
	m.gold_respawned.connect(func(loot: LobangLoot, from: Vector2) -> void: events.append([loot, from]))

	# 1. A loose part slides into lava: it comes back in another zone, and that is its new starting spot.
	var loot := one_part(m, 0)
	var first: Vector2 = loot.position
	loot.position = pit.get_center()
	loot.velocity = Vector2.ZERO
	await physics_frame
	await physics_frame
	var now := zone_of(m, loot.position)
	check(zones == 4 and now != -1 and now != 0 and loot.position.distance_to(first) > 100.0,
		"a part in lava comes back in another gold zone (zone 0 -> %d of %d)" % [now, zones])
	check(loot.zone == now and loot.origin == loot.position and loot.reveal_left > 0.5 and not m.arena.pit_at(loot.position),
		"on open floor, popping in, and that spot is its new start")
	check(events.size() == 1 and events[0][0] == loot and m.arena.pits.any(func(r: Rect2) -> bool: return r.grow(30.0).has_point(events[0][1])),
		"gold_respawned says where it was lost")

	# 2. Again and again: never the zone it came from, and all the other zones come up.
	var seen := {}
	var same := 0
	for i in 60:
		var from_zone := i % zones
		loot = one_part(m, from_zone)
		loot.position = pit.get_center()
		await physics_frame
		await physics_frame
		var z := zone_of(m, loot.position)
		if z == from_zone or z == -1:
			same += 1
		seen[z] = true
	check(same == 0 and seen.size() == zones, "60 falls: never back in its own zone, and every other zone comes up (%d zones seen)" % seen.size())

	# 3. Someone carrying parts walks into lava: each part comes back in a zone other than its own.
	clear_parts(m)
	m._spawn_gold(1)
	m._spawn_gold(2)
	var p1: LobangPlayer = m.players[0]
	p1.reset_at(m.arena.homes[0].get_center())
	var carried: Array = m.resources.get_children()
	for c: LobangLoot in carried:
		c.reveal_left = 0.0
		c.refill_triggered = true
		c.carrier = p1
		c.hide()
		p1.inventory.append(c)
	var their_zones: Array = carried.map(func(c: LobangLoot) -> int: return c.zone)
	p1.position = pit.get_center()
	await physics_frame
	await physics_frame
	var ok := p1.inventory.is_empty()
	for k in carried.size():
		var c: LobangLoot = carried[k]
		var z := zone_of(m, c.position)
		ok = ok and c.carrier == null and c.visible and z != -1 and z != their_zones[k]
	check(ok, "a carrier falls in: each part comes back in another zone (from %s to %s)" % [their_zones, carried.map(func(c: LobangLoot) -> int: return zone_of(m, c.position))])

	# 4. Switched off: back where it started, as before.
	m.lava_respawn_elsewhere = false
	loot = one_part(m, 2)
	first = loot.position
	loot.position = pit.get_center()
	await physics_frame
	await physics_frame
	check(loot.position == first and loot.zone == 2, "lava_respawn_elsewhere = false: back at its starting spot")
	m.lava_respawn_elsewhere = true

	# 5. A part a script put down outside the gold zones (the tutorial does) goes back to its own spot.
	clear_parts(m)
	var placed := m.LOOT.instantiate() as LobangLoot
	var spot: Vector2 = m.arena.homes[0].get_center() + Vector2(0, -80)
	placed.position = spot
	placed.origin = spot
	placed.refill_triggered = true
	m.resources.add_child(placed)
	placed.position = pit.get_center()
	await physics_frame
	await physics_frame
	check(placed.position == spot, "a part put down outside the gold zones (tutorial) goes back to its spot")

	# 6. A map with one gold zone (level 1): somewhere else in that zone.
	m.arena.level_path = "res://levels/level_1.gd"
	m.arena.build()
	m._on_level_built()
	m.start_match()
	for p in m.players:
		p.reset_at(m.arena.homes[p.player_number - 1].get_center())
	var moved := 0
	var inside := 0
	for i in 10:
		loot = one_part(m, 0)
		first = loot.position
		loot.position = (m.arena.pits[0] as Rect2).get_center()
		await physics_frame
		await physics_frame
		if loot.position.distance_to(first) > 1.0:
			moved += 1
		if zone_of(m, loot.position) == 0:
			inside += 1
	check(m.arena.spawn_zones.size() == 1 and moved >= 9 and inside == 10, "one gold zone: back in it, at a new spot (%d of 10 moved)" % moved)

	print("FAILURES: %d" % failures)
	quit(failures)
