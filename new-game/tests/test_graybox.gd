extends SceneTree
# Headless checks for the Lobang! graybox (map, walls, BANG, characters).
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

func release_all() -> void:
	for a in ["p1_left", "p1_right", "p1_up", "p1_down", "p1_bang", "p2_left", "p2_right", "p2_up", "p2_down", "p2_bang"]:
		press(a, false)

func fresh(k1: int, k2: int) -> void:
	release_all()
	await frames(2)
	m.picks[0] = k1
	m.picks[1] = k2
	m.start_match()
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.free()
	m.issued = m.total_gold   # no refills during tests
	m.refill_requests = 0
	await frames(2)

func place(p, pos: Vector2, facing: Vector2) -> void:
	p.position = pos
	p.velocity = Vector2.ZERO
	p.knockback = Vector2.ZERO
	p.facing = facing
	p.cooldown_left = 0.0
	p.stun_left = 0.0

# Hold BANG for `hold` seconds, release, wait for the lunge and the blast.
func bang(prefix: String, hold: float) -> void:
	press(prefix + "_bang", true)
	await frames(maxi(1, roundi(hold * 60.0)))
	press(prefix + "_bang", false)
	await frames(20)

func wall_at(point: Vector2):
	for w in m.arena.walls:
		for r in w.pieces:
			if r.grow(1).has_point(point):
				return w
	return null

func walk(action: String, seconds: float) -> void:
	press(action, true)
	await frames(roundi(seconds * 60.0))
	press(action, false)
	await frames(1)

func _initialize() -> void:
	m = load("res://main.tscn").instantiate()
	m.cargo_drops = false  # v3.5: checks the level as built (its fixed crates, no lava bursts)
	m.lava_eruptions = false
	root.add_child.call_deferred(m)
	await process_frame
	await process_frame
	m.arena.level_path = "res://levels/level_1.gd"
	m.arena.build()
	m._on_level_built()
	var p1 = m.players[0]
	var p2 = m.players[1]
	var A = m.arena

	# --- map ---
	check(not InputMap.has_action("p1_dash") and not InputMap.has_action("p2_dash"), "no dash key any more")
	var mismatched := 0
	for w in A.walls:
		for r in w.pieces:
			var turned := Rect2(A.center * 2.0 - r.end, r.size)
			var found := false
			for w2 in A.walls:
				if w2.kind == w.kind:
					for r2 in w2.pieces:
						if r2.position.distance_to(turned.position) < 0.5 and r2.size.distance_to(turned.size) < 0.5:
							found = true
			if not found:
				mismatched += 1
	check(mismatched == 0, "map is the same after turning it half a circle (%d pieces off)" % mismatched)
	var counts := {}
	for w in A.walls:
		counts[w.kind] = counts.get(w.kind, 0) + 1
	print("  walls by kind: ", counts)
	check(counts.get(LobangWall.Kind.THICK, 0) == 4 and counts.get(LobangWall.Kind.BRICK, 0) == 8, "4 thick walls (2 per side) and 8 brick walls (4 per side)")

	await fresh(K.BALANCED, K.BALANCED)
	m._spawn_gold(); m._spawn_gold(); m._spawn_gold()
	var in_court := true
	for loot in m.resources.get_children():
		if not A.spawn_zone.grow(1).has_point(loot.position):
			in_court = false
	check(in_court and m.resources.get_child_count() == 3, "gold only appears in the gold court")

	# --- slits and doors ---
	for kind in [K.AGILE, K.BALANCED, K.HEAVY]:
		await fresh(kind, K.BALANCED)
		place(p1, Vector2(A.gx[2] - 53.0, A.center.y), Vector2.RIGHT)
		place(p2, m.spawns[1], Vector2.LEFT)
		await walk("p1_right", 1.0)
		var through: bool = p1.position.x > A.gx[2] + 17.0
		check(through == (kind == K.AGILE), "%s through the hall slit: %s (x=%.0f)" % [LobangCharacters.DATA[kind].name, through, p1.position.x])
	await fresh(K.HEAVY, K.BALANCED)
	place(p1, Vector2(120, (A.gy[0] + A.gy[1]) * 0.5), Vector2.RIGHT)
	await walk("p1_right", 1.0)
	check(p1.position.x > 210.0, "HEAVY fits through a 48 door (x=%.0f)" % p1.position.x)
	A.set_gates_open(false)
	await frames(2)
	place(p1, Vector2(120, A.center.y), Vector2.RIGHT)
	await walk("p1_right", 1.0)
	check(p1.position.x < 170.0, "closed middle gate blocks (x=%.0f)" % p1.position.x)
	A.set_gates_open(true)
	await frames(2)
	place(p1, Vector2(120, A.center.y), Vector2.RIGHT)
	await walk("p1_right", 0.6)
	check(p1.position.x > 190.0, "open middle gate lets you through (x=%.0f)" % p1.position.x)

	# --- charging slows you, the lunge gives it back ---
	await fresh(K.BALANCED, K.BALANCED)
	place(p1, Vector2(200, A.gy[3] - 24.0), Vector2.RIGHT)
	place(p2, m.spawns[1], Vector2.LEFT)
	press("p1_bang", true)
	await frames(90)
	var x_release: float = p1.position.x
	press("p1_bang", false)
	await frames(12)
	var lunge: float = p1.position.x - x_release
	var expect: float = p1.lunge_distance(1.5)
	check(absf(lunge - expect) < 12.0, "full-charge lunge %.0f px (expected about %.0f)" % [lunge, expect])
	await frames(30)
	place(p1, Vector2(200, A.gy[3] - 24.0), Vector2.RIGHT)
	p1.cooldown_left = 0.0
	press("p1_right", true)
	press("p1_bang", true)
	await frames(30)
	var x0: float = p1.position.x
	await frames(60)
	var slow: float = (p1.position.x - x0) / 1.0
	press("p1_right", false)
	press("p1_bang", false)
	await frames(20)
	check(slow < 215.0 * 0.75, "charging slows you down (%.0f px/s over 0.5-1.5 s, empty speed 215)" % slow)

	# --- speed strip ---
	await fresh(K.BALANCED, K.BALANCED)
	var strip: Rect2 = A.strips[0].rect
	place(p1, Vector2(strip.end.x - 10.0, strip.get_center().y), Vector2.LEFT)
	await walk("p1_left", 0.5)
	var with_arrow: float = strip.end.x - 10.0 - p1.position.x
	place(p1, Vector2(strip.position.x + 10.0, strip.get_center().y), Vector2.RIGHT)
	await walk("p1_right", 0.5)
	var against: float = p1.position.x - strip.position.x - 10.0
	check(with_arrow > against * 1.3, "speed strip: %.0f px along the arrow vs %.0f against in 0.5 s" % [with_arrow, against])

	# --- walls block BANG ---
	await fresh(K.BALANCED, K.BALANCED)
	var screen = wall_at(Vector2(290, A.center.y))
	check(screen != null and screen.kind == LobangWall.Kind.STEEL, "screen wall in front of the middle gate")
	var screen_rect := Rect2()
	for r in screen.pieces:
		if r.grow(1).has_point(Vector2(290, A.center.y)):
			screen_rect = r
	place(p1, Vector2(screen_rect.position.x - 33.0, A.center.y), Vector2.RIGHT)
	place(p2, Vector2(screen_rect.end.x + 28.0, A.center.y), Vector2.LEFT)
	await bang("p1", 0.8)
	check(p2.stun_left == 0.0, "screen wall shields you from a medium BANG")
	await fresh(K.BALANCED, K.BALANCED)
	place(p1, Vector2(470, 400), Vector2.RIGHT)
	place(p2, Vector2(545, 400), Vector2.LEFT)
	await bang("p1", 0.8)
	check(p2.stun_left > 0.0, "same BANG with nothing in between stuns")

	# --- brick wall: BALANCED breaks it with any hit, bricks stun the one behind and keep their gold ---
	await fresh(K.BALANCED, K.BALANCED)
	var by: float = A.gy[1]
	var brick = wall_at(Vector2(250, by))
	check(brick != null and brick.kind == LobangWall.Kind.BRICK, "brick wall between alley and forecourt")
	place(p1, Vector2(250, A.gy[1] + 32.0), Vector2.UP)
	place(p2, Vector2(250, by - 32.0), Vector2.DOWN)
	var gold = m.LOOT.instantiate()
	m.resources.add_child(gold)
	gold.reveal_left = 0.0
	gold.carrier = p2
	p2.inventory.append(gold)
	# The bricks fly out at random angles; a fixed seed keeps this check from failing now and then (12-11, it missed
	# p2 in about 1 run of 12).
	seed(1211)
	press("p1_bang", true)
	await frames(6)
	press("p1_bang", false)
	await frames(30)
	check(brick != null and not brick.alive, "a light BANG from BALANCED breaks a brick wall")
	check(p1.position.y > by + 17.0, "BALANCED's lunge stops at the brick wall, the blast breaks it (y=%.0f)" % p1.position.y)
	check(p2.stun_left > 0.0 and p2.stun_left <= 0.3, "flying bricks stun the opponent behind the wall (%.2f s left)" % p2.stun_left)
	check(p2.inventory.size() == 1, "flying bricks don't knock gold loose")

	# --- AGILE can't break brick walls, even with a full BANG ---
	await fresh(K.AGILE, K.BALANCED)
	var brick_a = wall_at(Vector2(250, A.gy[1]))
	place(p1, Vector2(250, A.gy[1] + 32.0), Vector2.UP)
	place(p2, m.spawns[1], Vector2.LEFT)
	await bang("p1", 1.55)
	check(brick_a.alive, "AGILE full BANG leaves a brick wall standing")
	place(p1, Vector2(250, A.gy[1] + 32.0), Vector2.UP)
	await bang("p1", 1.4)
	check(brick_a.alive, "AGILE PERFECT BANG leaves a brick wall standing")
	var crate = wall_at(Vector2(293.2, 215.4))
	place(p1, Vector2(293.2, 256.4), Vector2.UP)
	p1.cooldown_left = 0.0
	await bang("p1", 0.1)
	check(crate != null and crate.kind == LobangWall.Kind.CRATE and not crate.alive, "AGILE still breaks crates")

	# --- HEAVY's lunge smashes straight through a brick wall ---
	await fresh(K.HEAVY, K.BALANCED)
	var brick_h = wall_at(Vector2(250, A.gy[1]))
	place(p1, Vector2(250, A.gy[1] + 34.0), Vector2.UP)
	place(p2, m.spawns[1], Vector2.LEFT)
	await bang("p1", 0.1)
	check(not brick_h.alive and p1.position.y < A.gy[1] - 13.0, "HEAVY lunges through the brick wall and keeps going (y=%.0f, wall at %.0f, would stop at about %.0f without ramming)" % [p1.position.y, A.gy[1], A.gy[1] + 27.0])

	# --- HEAVY's lunge into the other player shoves them, stuns them and shakes their gold loose ---
	for kind in [K.HEAVY, K.BALANCED]:
		await fresh(kind, K.BALANCED)
		place(p1, Vector2(470, 400), Vector2.RIGHT)
		place(p2, Vector2(470 + p1.body_radius + 14.0 + 16.0, 400), Vector2.LEFT)
		var g = m.LOOT.instantiate()
		m.resources.add_child(g)
		g.reveal_left = 0.0
		g.carrier = p2
		p2.inventory.append(g)
		press("p1_bang", true)
		await frames(6)
		press("p1_bang", false)
		await frames(8)
		var rammed: bool = p2.stun_left > 0.0 and p2.inventory.is_empty()
		check(rammed == (kind == K.HEAVY), "%s lunge into the opponent: stunned and gold loose = %s (before the blast goes off)" % [LobangCharacters.DATA[kind].name, rammed])
		await frames(30)

	# --- HEAVY loses only one gold to a tap or medium BANG, everything to a full one ---
	for case in [[K.HEAVY, 0.1, 2], [K.HEAVY, 0.8, 2], [K.HEAVY, 1.55, 0], [K.BALANCED, 0.1, 0]]:
		await fresh(K.BALANCED, case[0])
		place(p1, Vector2(470, 400), Vector2.RIGHT)
		place(p2, Vector2(470 + p1.body_radius + p2.body_radius + 50.0, 400), Vector2.LEFT)
		for i in range(3):
			var gg = m.LOOT.instantiate()
			m.resources.add_child(gg)
			gg.reveal_left = 0.0
			gg.carrier = p2
			p2.inventory.append(gg)
		await bang("p1", case[1])
		check(p2.inventory.size() == case[2], "%s carrying 3, hit after holding %.2f s: keeps %d (expected %d)" % [LobangCharacters.DATA[case[0]].name, case[1], p2.inventory.size(), case[2]])

	# --- PERFECT zone: the last 0.3 s before full (user 12-11), then straight to full, with a sound cue ---
	await fresh(K.BALANCED, K.BALANCED)
	place(p1, Vector2(200, A.gy[3] - 24.0), Vector2.RIGHT)
	place(p2, m.spawns[1], Vector2.LEFT)
	var cues_before: int = p1.perfect_cues
	press("p1_bang", true)
	await frames(66)
	var t_mid: String = p1.tier_name()
	await frames(10)
	var t_perfect: String = p1.tier_name()
	await frames(11)
	var t_late: String = p1.tier_name()
	await frames(6)
	var t_full: String = p1.tier_name()
	press("p1_bang", false)
	await frames(20)
	check(t_mid == "MID" and t_perfect == "PERFECT" and t_late == "PERFECT" and t_full == "FULL", "tiers before PERFECT, early and late in it, then straight to Full: %s %s %s %s" % [t_mid, t_perfect, t_late, t_full])
	check(p1.perfect_cues - cues_before == 1, "PERFECT cue plays once per charge (%d)" % (p1.perfect_cues - cues_before))

	# --- thick wall layers per character ---
	var thick_point := Vector2(A.gx[2], A.gy[1] + 44.0)
	for case in [[K.AGILE, 1.5, 3], [K.BALANCED, 0.1, 2], [K.BALANCED, 1.4, 1], [K.BALANCED, 1.55, 1], [K.HEAVY, 0.1, 2], [K.HEAVY, 1.75, 0], [K.HEAVY, 1.95, 1]]:
		await fresh(case[0], K.BALANCED)
		var thick = wall_at(thick_point)
		place(p1, Vector2(A.gx[2] - 38.0, A.center.y), Vector2.RIGHT)
		place(p2, m.spawns[1], Vector2.LEFT)
		await bang("p1", case[1])
		check(thick.hp == case[2], "%s, hold %.1f s: thick wall has %d layers left (expected %d)" % [LobangCharacters.DATA[case[0]].name, case[1], thick.hp, case[2]])
	# BALANCED: tap + full = 3 layers = broken, and then everyone fits through.
	await fresh(K.BALANCED, K.BALANCED)
	var thick2 = wall_at(thick_point)
	place(p1, Vector2(A.gx[2] - 38.0, A.center.y), Vector2.RIGHT)
	place(p2, m.spawns[1], Vector2.LEFT)
	await bang("p1", 0.1)
	await frames(75)
	place(p1, Vector2(A.gx[2] - 38.0, A.center.y), Vector2.RIGHT)
	await bang("p1", 1.55)
	check(not thick2.alive, "BALANCED: one tap plus one full BANG breaks a thick wall")
	# HEAVY (user 12-12): a tap takes 1 layer, a full BANG 2, a PERFECT all 3.
	await fresh(K.HEAVY, K.BALANCED)
	var thick3 = wall_at(thick_point)
	place(p1, Vector2(A.gx[2] - 38.0, A.center.y), Vector2.RIGHT)
	place(p2, m.spawns[1], Vector2.LEFT)
	await bang("p1", 1.95)
	var left_after_one: int = thick3.hp
	await frames(75)
	place(p1, Vector2(A.gx[2] - 38.0, A.center.y), Vector2.RIGHT)
	await bang("p1", 0.1)
	check(left_after_one == 1 and not thick3.alive, "HEAVY: a full BANG leaves one layer, the next tap breaks it")
	await frames(5)
	place(p1, Vector2(A.gx[2] - 53.0, A.center.y), Vector2.RIGHT)
	await walk("p1_right", 1.0)
	check(p1.position.x > A.gx[2] + 17.0, "after it breaks the BALANCED character walks through (x=%.0f)" % p1.position.x)

	# --- barrel shatters walls ---
	await fresh(K.BALANCED, K.BALANCED)
	var barrel: Vector2 = A.barrels[0] if A.barrels[0].x < A.center.x else A.barrels[1]
	var near_thick = wall_at(Vector2(A.gx[2], barrel.y))
	var near_brick = wall_at(Vector2(barrel.x - 75.0, A.gy[1]))
	place(p1, barrel + Vector2(-60, -4), Vector2.RIGHT)
	place(p2, m.spawns[1], Vector2.LEFT)
	await bang("p1", 0.1)
	await frames(10)
	check(A.barrels.size() == 1, "barrel went off")
	check(near_thick != null and not near_thick.alive, "barrel shatters the thick wall next to it")
	check(near_brick != null and not near_brick.alive, "barrel shatters the brick wall next to it")

	# --- switch ---
	await fresh(K.BALANCED, K.BALANCED)
	place(p1, A.switch_point + Vector2(0, -46), Vector2.DOWN)
	place(p2, m.spawns[1], Vector2.LEFT)
	var before: bool = A.gates_open
	await bang("p1", 0.1)
	check(A.gates_open != before, "hitting the switch flips both middle gates")

	release_all()
	print("FAILURES: ", failures)
	quit(failures)
