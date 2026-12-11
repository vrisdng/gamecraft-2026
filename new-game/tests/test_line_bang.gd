extends SceneTree
## Straight-line BANG (user 12-09, replaces the fan) and the short pickup lock on knocked-off parts.
## The strip runs from where the lunge started to one body radius past its planned end, bang_width wide; Heavy
## charges slower, lunges shorter and hits wider, Agile the other way round. Knocked-off parts can't be picked up
## at once: the one who lost them waits longest, the attacker shortest.

var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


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


func clear_loot(m) -> void:
	for c in m.resources.get_children():
		m.resources.remove_child(c)
		c.free()


func shot(p, power: float) -> Dictionary:
	return {"player": p, "point": p.position, "power": power, "perfect": false, "facing": p.facing, "left": 0.0}


func _initialize() -> void:
	var K := LobangCharacters.Kind
	var m = load("res://main.tscn").instantiate()
	m.cargo_drops = false  # v3.5: tests the level as built (fixed crates, no lava bursts)
	m.lava_eruptions = false
	root.add_child(m)
	await process_frame
	m.arena.level_path = "res://levels/level_1.gd"
	m.arena.build()
	m._on_level_built()
	m.start_match()
	clear_loot(m)
	var p1 = m.players[0]
	var p2 = m.players[1]
	p1.is_bot = true
	p2.is_bot = true
	# These checks are about the strip itself; the edge band and its struggle (12-10) have tests/test_struggle.gd.
	m.edge_struggles = false

	# 1. Per-character numbers, all charge tiers stretched with the full-charge time.
	var expect := {K.AGILE: [1.2, 350.0, 40.0], K.BALANCED: [1.5, 280.0, 56.0], K.HEAVY: [1.9, 230.0, 80.0]}
	for kind in expect:
		p1.apply_kind(kind)
		var e: Array = expect[kind]
		var stretch: float = e[0] / 1.5
		check(is_equal_approx(p1.full_charge_time, e[0]) and is_equal_approx(p1.perfect_start, p1.full_charge_time - 0.3) and is_equal_approx(p1.perfect_window, 0.3) and is_equal_approx(p1.overcharge_time, 2.0 * stretch),
			"%s: full charge %.2f s, PERFECT %.2f-%.2f s (the last 0.3 s before full), misfire at %.2f s" % [LobangCharacters.DATA[kind].name, p1.full_charge_time, p1.perfect_start, p1.perfect_start + p1.perfect_window, p1.overcharge_time])
		check(absf(p1.lunge_distance(p1.full_charge_time) - e[1]) < 0.01 and is_equal_approx(p1.bang_width, e[2]),
			"%s: full lunge %.0f px, strip %.0f px wide" % [LobangCharacters.DATA[kind].name, p1.lunge_distance(p1.full_charge_time), p1.bang_width])
	check(absf(p1.lunge_distance(0.0) - 80.0) < 0.01, "a tap lunges 30 + 50 = 80 px")

	# 2. The lunge goes exactly as far as planned (it used to overshoot ~7%).
	p1.apply_kind(K.BALANCED)
	p1.reset_at(Vector2(300, 760))
	p2.reset_at(Vector2(1300, 200))
	p1.facing = Vector2.RIGHT
	p1.bot_press(&"charge")
	for i in 95:
		await physics_frame
	var x0: float = p1.position.x
	p1.bot_press(&"release")
	for i in 20:
		await physics_frame
	check(absf(p1.position.x - x0 - 280.0) < 4.0, "Balanced full charge lunges %.0f px (planned 280)" % (p1.position.x - x0))

	# 3. The strip: straight ahead hits, off to the side misses, behind the start misses.
	for case in [["straight ahead, far end", Vector2(270, 0), true], ["beside the strip", Vector2(120, -50), false],
			["behind", Vector2(-40, 0), false], ["just past the end", Vector2(320, 0), false]]:
		clear_loot(m)
		p1.apply_kind(K.BALANCED)
		p2.apply_kind(K.BALANCED)
		p1.reset_at(Vector2(300, 760))
		p1.facing = Vector2.RIGHT
		p2.reset_at(Vector2(300, 760) + case[1])
		give_gold(m, p2, 1)
		m._fire(shot(p1, 1.0))
		check(p2.inventory.is_empty() == case[2], "full Balanced BANG, target %s: %s" % [case[0], "hit" if case[2] else "missed"])
	# 4. Heavy hits wider than Agile: a target 36 px off the middle line.
	for kind in [K.HEAVY, K.AGILE]:
		clear_loot(m)
		p1.apply_kind(kind)
		p2.apply_kind(K.BALANCED)
		p1.reset_at(Vector2(300, 760))
		p1.facing = Vector2.RIGHT
		p2.reset_at(Vector2(400, 724))
		give_gold(m, p2, 1)
		m._fire(shot(p1, 0.5))
		var should: bool = kind == K.HEAVY
		check(p2.inventory.is_empty() == should, "%s BANG, target 36 px off the line: %s" % [LobangCharacters.DATA[kind].name, "hit" if should else "missed"])
	# 5. A full hit throws the target along the strip, pushed a little away from the middle line.
	clear_loot(m)
	p1.apply_kind(K.BALANCED)
	p1.reset_at(Vector2(300, 760))
	p1.facing = Vector2.RIGHT
	p2.reset_at(Vector2(400, 740))
	m._fire(shot(p1, 1.0))
	var dir: Vector2 = p2.knockback.normalized()
	check(dir.x > 0.9 and dir.y < -0.05, "knocked along the strip and a little to the side (%.2f, %.2f)" % [dir.x, dir.y])

	# 5b. A full lunge doesn't jump through the one in front (12-10: Agile went straight through Heavy); it stops
	# where they touch and the BANG throws them forward.
	for pair in [[K.AGILE, K.HEAVY], [K.BALANCED, K.AGILE], [K.HEAVY, K.BALANCED]]:
		clear_loot(m)
		p1.apply_kind(pair[0])
		p2.apply_kind(pair[1])
		p1.reset_at(Vector2(300, 760))
		p2.reset_at(Vector2(420, 760))
		p1.facing = Vector2.RIGHT
		p1.charging = true
		p1.charge_time = p1.full_charge_time
		p1.bot_press(&"release")
		var passed := false
		for i in 30:
			await physics_frame
			if p1.position.x > p2.position.x:
				passed = true
		check(not passed and p2.position.x > 440.0, "%s full lunge into %s: stops at them and throws them forward (attacker x %.0f, target x %.0f)" % [LobangCharacters.DATA[pair[0]].name, LobangCharacters.DATA[pair[1]].name, p1.position.x, p2.position.x])
		p2.knockback = Vector2.ZERO
		p1.cooldown_left = 0.0
		p2.stun_left = 0.0

	# 5c. User 12-11: off-centre but inside the strip, the lunge stops when it comes level with them (it used to carry
	# on past to the end of the strip and the BANG went off from there); they're thrown, the attacker stays put. The hit
	# strip (and its drawn frame) stops there too: it reaches just past the attacker, not on along the planned path.
	var tips: Array[float] = []
	var on_blast := func(_point: Vector2, _radius: float, _color: Color, _caption: String, _facing: Vector2, beam: Vector3) -> void:
		tips.append(beam.y)
	m.blast_shown.connect(on_blast)
	for kind in [K.AGILE, K.BALANCED, K.HEAVY]:
		tips.clear()
		clear_loot(m)
		p1.apply_kind(K.BALANCED)
		p2.apply_kind(kind)
		var side: float = p1.bang_width * 0.5 - 2.0   # just inside the strip, the bodies don't touch
		p1.reset_at(Vector2(300, 760))
		p2.reset_at(Vector2(420, 760 - side))
		p1.facing = Vector2.RIGHT
		p1.charging = true
		p1.charge_time = p1.full_charge_time
		give_gold(m, p2, 1)
		p1.bot_press(&"release")
		var stop_x := 0.0
		for i in 30:
			await physics_frame
			if p1.lunge_left == 0.0 and stop_x == 0.0:
				stop_x = p1.position.x
		var touch: float = p1.body_radius + p2.body_radius
		check(stop_x > 0.0 and stop_x < 420.0 - touch + 8.0 and p2.inventory.is_empty() and p2.position.x > 440.0,
			"off-centre %s, %.0f px off the line: the lunge stops at x %.0f (planned 580) and throws them to x %.0f" % [LobangCharacters.DATA[kind].name, side, stop_x, p2.position.x])
		check(tips.size() == 1 and tips[0] <= p1.strip_reach(1.0) + 1.0,
			"and the hit strip ends %.0f px past the attacker (was the rest of the planned path)" % (tips[0] if not tips.is_empty() else -1.0))
		p2.knockback = Vector2.ZERO
		p1.cooldown_left = 0.0
		p2.stun_left = 0.0
	# Out of the strip (beside it), the lunge goes all the way.
	clear_loot(m)
	p1.apply_kind(K.BALANCED)
	p2.apply_kind(K.BALANCED)
	p1.reset_at(Vector2(300, 760))
	p2.reset_at(Vector2(420, 700))
	p1.facing = Vector2.RIGHT
	p1.charging = true
	p1.charge_time = p1.full_charge_time
	p1.bot_press(&"release")
	for i in 30:
		await physics_frame
	check(absf(p1.position.x - 580.0) < 4.0, "someone beside the strip doesn't stop it (lunged to x %.0f)" % p1.position.x)
	m.blast_shown.disconnect(on_blast)
	p1.cooldown_left = 0.0

	# 5d. User 12-11: a tap that lands gives a little shove (about half a body), no stun, and still cancels a charge.
	clear_loot(m)
	p1.apply_kind(K.BALANCED)
	p2.apply_kind(K.BALANCED)
	p1.reset_at(Vector2(300, 760))
	p2.reset_at(Vector2(380, 760))
	p1.facing = Vector2.RIGHT
	p2.charging = true
	p2.charge_time = 0.5
	m._fire(shot(p1, 0.1))
	var tap_from: float = p2.position.x
	var tap_cancelled: bool = not p2.charging
	for i in 40:
		await physics_frame
	var shove: float = p2.position.x - tap_from
	check(tap_cancelled and p2.stun_left == 0.0 and shove > p2.body_radius * 0.8 and shove < p2.body_radius * 2.5,
		"a tap on Balanced: shoved %.0f px (body %.0f), not stunned, charge cancelled" % [shove, p2.body_radius * 2.0])
	p2.knockback = Vector2.ZERO

	# 6. Pickup lock: the victim waits drop_lockout, the attacker drop_lock_attacker.
	clear_loot(m)
	p1.apply_kind(K.BALANCED)
	p2.apply_kind(K.BALANCED)
	p1.reset_at(Vector2(300, 760))
	p1.facing = Vector2.RIGHT
	p2.reset_at(Vector2(400, 760))
	give_gold(m, p2, 1)
	m._fire(shot(p1, 0.1))
	var part = m.resources.get_child(0)
	check(is_equal_approx(part.lock_for(p2), m.drop_lockout) and is_equal_approx(part.lock_for(p1), m.drop_lock_attacker) and m.drop_lock_attacker < m.drop_lockout,
		"knocked-off part: victim locked %.2f s, attacker %.2f s" % [part.lock_for(p2), part.lock_for(p1)])
	part.velocity = Vector2.ZERO
	p1.position = part.position + Vector2(5, 0)
	p2.position = part.position - Vector2(5, 0)
	m._step_loot(0.1)
	check(part.carrier == null, "nobody can take it in the first 0.1 s, even standing on it")
	m._step_loot(0.2)
	check(part.carrier == p1, "the attacker can take it after %.2f s" % m.drop_lock_attacker)
	# Nobody knocked it off (a misfire): the other player waits drop_lock_others.
	clear_loot(m)
	p1.reset_at(Vector2(300, 760))
	p2.reset_at(Vector2(330, 760))
	give_gold(m, p1, 1)
	m._drop_inventory(p1, Vector2.ZERO)
	part = m.resources.get_child(0)
	check(is_equal_approx(part.lock_for(p1), m.drop_lockout) and is_equal_approx(part.lock_for(p2), m.drop_lock_others), "misfire drop: own lock %.2f s, the other player %.2f s" % [part.lock_for(p1), part.lock_for(p2)])

	# 12-11 (user): BANG pressed during the cooldown and held starts charging the moment the cooldown ends; pressed and
	# let go again during the cooldown, nothing.
	m.edge_struggles = false
	p1.apply_kind(K.BALANCED)
	p1.interrupt_charge()
	p1.stun_left = 0.0
	p1.lunge_left = 0.0
	p1.cooldown_left = 0.5
	p1.bot_press(&"charge")
	await physics_frame
	var waited: bool = not p1.charging
	for i in 40:
		await physics_frame
	check(waited and p1.cooldown_left == 0.0 and p1.charging and p1.charge_time > 0.0 and p1.charge_time < 0.25,
		"BANG held through the cooldown: charging starts when it ends (%.2f s in)" % p1.charge_time)
	p1.bot_press(&"release")
	await physics_frame
	for i in 30:
		await physics_frame
	p1.cooldown_left = 0.5
	p1.bot_press(&"charge")
	await physics_frame
	p1.bot_press(&"release")
	for i in 40:
		await physics_frame
	check(not p1.charging, "pressed and let go during the cooldown: no charge after it")
	p1.cooldown_left = 0.0
	p1.stun_left = 0.4
	p1.bot_press(&"charge")
	for i in 30:
		await physics_frame
	check(p1.stun_left == 0.0 and p1.charging, "held through a stun, too")
	p1.bot_press(&"cancel")
	await physics_frame
	p1.cooldown_left = 0.0
	print("FAILURES: %d" % failures)
	quit(failures)
