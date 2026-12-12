extends SceneTree
## v3.12 (user 12-12): knock-back grows with the charge (tap < medium < full < PERFECT; the robot's tap pushes less
## than before), and anyone knocked into a wall is stunned; a breakable wall they hit breaks (glass and crates at
## once, a thick wall loses 1 layer, 2 at a full BANG's speed) and they fly on through it.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_wall_slam.gd
var failures := 0
var m


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func start(k1: int, k2: int) -> void:
	m.picks[0] = k1
	m.picks[1] = k2
	m.bots.assign([false, false])
	m.cargo_drops = false
	m.lava_eruptions = false
	m.start_match()
	for brain in m._brains:
		brain.queue_free()
	m._brains.clear()
	for pl in m.players:
		pl.is_bot = true
		pl.bot_move = Vector2.ZERO
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.queue_free()
	await frames(3)


## Open floor with `room` px clear to the right.
func open_spot(room: float) -> Vector2:
	var r: Rect2 = m.arena.floor_rect
	for y in range(int(r.position.y) + 60, int(r.end.y) - 60, 20):
		for x in range(int(r.position.x) + 60, int(r.end.x) - int(room) - 60, 20):
			var ok := true
			for dx in range(-40, int(room), 10):
				for dy in [-30, 0, 30]:
					var q := Vector2(x + dx, y + dy)
					if m.arena.pit_at(q) or m.banks[0].area_rect().grow(20).has_point(q) or m.banks[1].area_rect().grow(20).has_point(q):
						ok = false
					for wall: Rect2 in m.arena.solid_rects():
						if wall.grow(24).has_point(q):
							ok = false
			if ok:
				return Vector2(x, y)
	return r.get_center()


## How far a BANG of `power` from p1 throws p2 standing 30 px in front of it.
func throw_distance(power: float, perfect := false) -> float:
	var a: LobangPlayer = m.players[0]
	var b: LobangPlayer = m.players[1]
	var at := open_spot(520.0)
	a.position = at
	b.position = at + Vector2(a.body_radius + b.body_radius + 10.0, 0)
	a.knockback = Vector2.ZERO
	b.knockback = Vector2.ZERO
	b.stun_left = 0.0
	await frames(2)
	var from := b.position
	m._fire({"player": a, "point": a.position, "power": power, "perfect": perfect, "facing": Vector2.RIGHT})
	await frames(90)
	return b.position.distance_to(from)


## A wall of `kind` with open floor on one side of its first piece: [wall, direction into it, spot to stand on].
func find_wall(kind: int, gap := 6.0) -> Array:
	var r := 10.0  # ZIP, the one thrown here
	for wall in m.arena.walls:
		if not wall.alive or wall.kind != kind:
			continue
		var piece: Rect2 = wall.pieces[0]
		var across := Vector2.DOWN if piece.size.x >= piece.size.y else Vector2.RIGHT
		for side in [1.0, -1.0]:
			var dir: Vector2 = across * side
			var half := (piece.size.y if across == Vector2.DOWN else piece.size.x) * 0.5
			var spot := piece.get_center() - dir * (half + r + gap)
			var lane := Rect2(spot, Vector2.ZERO).expand(piece.get_center() - dir * (half + 3.0)).grow(r)
			var clear: bool = not m.arena.pit_at(spot)
			for solid: Rect2 in m.arena.solid_rects():
				if solid.intersects(lane) and not wall.pieces.has(solid):
					clear = false
			if clear:
				return [wall, dir, spot]
	return []


## Puts `who` beside the wall found by find_wall() and throws them into it at `speed`.
func throw_into(who: LobangPlayer, found: Array, speed: float) -> void:
	var dir: Vector2 = found[1]
	who.position = found[2]
	who.knockback = Vector2.ZERO
	who.stun_left = 0.0
	who.slam_lock = 0.0
	await frames(1)
	who.receive_bang(dir * speed, 0.0, true)


func _initialize() -> void:
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	await frames(3)
	m = art.get_child(0)
	var K := LobangCharacters.Kind
	# Knock-back by charge.
	await start(K.BALANCED, K.BALANCED)
	var p: LobangPlayer = m.players[0]
	var tap: float = await throw_distance(0.1)
	var mid: float = await throw_distance(0.6)
	var full: float = await throw_distance(1.0)
	var perfect: float = await throw_distance(0.8, true)
	check(tap > 5.0 and mid > tap * 1.8 and full > mid and perfect > full * 0.98, "PUFF: tap %.0f < medium %.0f < full %.0f, PERFECT %.0f px" % [tap, mid, full, perfect])
	await start(K.AGILE, K.BALANCED)
	var ztap: float = await throw_distance(0.1)
	var zmid: float = await throw_distance(0.6)
	check(zmid > ztap * 1.8, "ZIP: medium %.0f px pushes clearly further than a tap %.0f px" % [zmid, ztap])
	await start(K.HEAVY, K.BALANCED)
	var rtap: float = await throw_distance(0.1)
	var rmid: float = await throw_distance(0.6)
	var old_tap := pow(m.tap_push * 1.4, 2.0) / (2.0 * p.knockback_deceleration)
	check(rtap < old_tap * 0.8 and rmid > rtap, "the robot's tap pushes less than before (%.0f px, was about %.0f) and less than its medium (%.0f)" % [rtap, old_tap, rmid])
	# Into walls.
	await start(K.BALANCED, K.AGILE)
	var victim: LobangPlayer = m.players[1]
	var gf := find_wall(LobangWall.Kind.BRICK)
	check(not gf.is_empty(), "the map has a glass wall with room in front")
	if not gf.is_empty():
		var glass: LobangWall = gf[0]
		var slams: int = m.slams
		await throw_into(victim, gf, 600.0)
		await frames(20)
		check(m.slams > slams and not glass.alive, "thrown into glass: it breaks (%d slams, alive %s)" % [m.slams - slams, glass.alive])
		check(victim.stun_left > 0.0, "...and they are stunned (%.2f s left)" % victim.stun_left)
	var tf := find_wall(LobangWall.Kind.THICK)
	check(not tf.is_empty(), "the map has a thick wall with room in front")
	if not tf.is_empty():
		var thick: LobangWall = tf[0]
		var hp: int = thick.hp
		await throw_into(victim, tf, 700.0)
		await frames(20)
		check(thick.alive and thick.hp == hp - 2 and victim.stun_left > 0.0, "a full-speed throw into a thick wall takes 2 layers (%d -> %d) and stuns" % [hp, thick.hp])
		victim.stun_left = 0.0
		await throw_into(victim, tf, 420.0)
		await frames(20)
		check(not thick.alive or thick.hp <= hp - 3, "a slower one takes 1 more layer (%d left)" % thick.hp)
	var sf := find_wall(LobangWall.Kind.STEEL)
	check(not sf.is_empty(), "the map has a steel wall with room in front")
	if not sf.is_empty():
		var steel: LobangWall = sf[0]
		var slams2: int = m.slams
		await throw_into(victim, sf, 600.0)
		await frames(10)
		check(m.slams == slams2 + 1 and steel.alive and victim.stun_left > 0.0 and victim.knockback.length() < 200.0, "into steel: the wall holds, they stop and are stunned")
		await throw_into(victim, sf, 200.0)
		await frames(20)
		check(m.slams == slams2 + 1, "a tap's shove into a wall is no slam")
	# End to end: a full BANG from PUFF sends ZIP through a glass wall.
	await start(K.BALANCED, K.AGILE)
	var g2 := find_wall(LobangWall.Kind.BRICK, 30.0)
	if not g2.is_empty():
		var glass2: LobangWall = g2[0]
		var dir: Vector2 = g2[1]
		var a: LobangPlayer = m.players[0]
		victim = m.players[1]
		victim.position = g2[2]
		a.position = victim.position - dir * (a.body_radius + victim.body_radius + 8.0)
		await frames(2)
		m._fire({"player": a, "point": a.position, "power": 1.0, "perfect": false, "facing": dir})
		await frames(40)
		check(not glass2.alive and victim.stun_left > 0.0, "a full BANG throws ZIP through the glass, stunned")
	print("wall slam test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
