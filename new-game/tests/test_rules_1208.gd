extends SceneTree
## 12-08 playtest changes: players don't jitter when they bump, no CLASH cancelling (both land, both knocked apart),
## knocked-off gold scatters around the one hit instead of flying to the attacker.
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

func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	m.cargo_drops = false  # v3.5: tests the level as built (fixed crates, no lava bursts)
	m.lava_eruptions = false
	root.add_child(m)
	await process_frame
	m.arena.level_path = "res://levels/level_1.gd"
	m.arena.build()
	m._on_level_built()
	m.start_match()
	for c in m.resources.get_children():
		m.resources.remove_child(c)
		c.free()
	var p1 = m.players[0]
	var p2 = m.players[1]
	p1.is_bot = true
	p2.is_bot = true

	# 1. Walking past each other off-centre: smooth, no back-and-forth.
	for case in [["glancing", Vector2(0, 10)], ["off-centre", Vector2(0, 20)]]:
		p1.reset_at(Vector2(500, 700))
		p2.reset_at(Vector2(600, 700) + case[1])
		p1.bot_move = Vector2.RIGHT
		p2.bot_move = Vector2.LEFT
		var prev: Vector2 = p1.position
		var last_step := Vector2.ZERO
		var reversals := 0
		var closest := 999.0
		for i in 50:
			await physics_frame
			var step: Vector2 = p1.position - prev
			if step.dot(last_step) < -0.01:
				reversals += 1
			last_step = step
			prev = p1.position
			closest = minf(closest, p1.position.distance_to(p2.position))
		check(reversals == 0 and closest >= p1.body_radius + p2.body_radius - 0.5 and p1.position.x > 640.0, "%s bump: slides past with no back-and-forth, never overlaps (reversals %d, closest %.1f)" % [case[0], reversals, closest])
	# Head-on: both stop, no shaking back and forth (the old build reversed direction every frame here).
	p1.reset_at(Vector2(500, 700))
	p2.reset_at(Vector2(600, 700))
	p1.bot_move = Vector2.RIGHT
	p2.bot_move = Vector2.LEFT
	var last: Vector2 = p1.position
	var flips := 0
	var last_dx := 0.0
	for i in 50:
		await physics_frame
		var dx: float = p1.position.x - last.x
		if dx * last_dx < -0.0001:
			flips += 1
		last_dx = dx if absf(dx) > 0.0001 else last_dx
		last = p1.position
	check(flips == 0 and p1.position.distance_to(p2.position) >= p1.body_radius + p2.body_radius - 0.5, "head-on: both stop, no shaking (direction flips %d)" % flips)
	# Pushing someone who stands still: you stop, they don't move.
	p1.reset_at(Vector2(500, 760))
	p2.reset_at(Vector2(560, 760))
	p1.bot_move = Vector2.RIGHT
	p2.bot_move = Vector2.ZERO
	for i in 40:
		await physics_frame
	check(absf(p2.position.x - 560.0) < 0.5 and p1.position.distance_to(p2.position) > p1.body_radius + p2.body_radius - 0.5, "walking into someone standing still doesn't shove them (%s)" % p2.position)
	p1.bot_move = Vector2.ZERO

	# 2. Heavy still rams people.
	m.picks[0] = LobangCharacters.Kind.HEAVY
	m._apply_picks()
	p1.reset_at(Vector2(500, 760))
	p2.reset_at(Vector2(600, 760))
	var rams := [0]
	var cb := func(a, b): rams[0] += 1
	p1.rammed_player.connect(cb)
	p1.facing = Vector2.RIGHT
	p1.bot_press(&"charge")
	for i in 70:
		await physics_frame
	p1.bot_press(&"release")
	for i in 20:
		await physics_frame
	p1.rammed_player.disconnect(cb)
	check(rams[0] == 1 and p2.position.x > 620.0, "a heavy lunge still rams the other player (rams %d, p2 at %s)" % [rams[0], p2.position])
	m.picks[0] = LobangCharacters.Kind.BALANCED
	m._apply_picks()
	for i in 90:
		await physics_frame

	# 3. Gold scatters around the one hit.
	for c in m.resources.get_children():
		m.resources.remove_child(c)
		c.free()
	p1.reset_at(Vector2(500, 760))
	p2.reset_at(Vector2(560, 760))
	give_gold(m, p2, 3)
	m._fire({"player": p1, "point": p1.position, "power": 1.0, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0})
	var dirs := []
	var toward_attacker := 0
	for loot in m.resources.get_children():
		var v: Vector2 = loot.velocity
		dirs.append(v.angle())
		if v.normalized().dot(p2.position.direction_to(p1.position)) > 0.9:
			toward_attacker += 1
	var spread := 0.0
	for i in dirs.size():
		for j in dirs.size():
			spread = maxf(spread, absf(angle_difference(dirs[i], dirs[j])))
	check(p2.inventory.is_empty() and dirs.size() == 3 and spread > 1.5 and toward_attacker <= 1, "a full BANG scatters all 3 pieces in different directions, not at the attacker (spread %.2f rad)" % spread)

	# 4. Two BANGs that meet: both land, both knocked apart, nobody cancelled.
	for c in m.resources.get_children():
		m.resources.remove_child(c)
		c.free()
	for i in 90:
		await physics_frame
	p1.reset_at(Vector2(500, 760))
	p2.reset_at(Vector2(570, 760))
	p1.facing = Vector2.RIGHT
	p2.facing = Vector2.LEFT
	give_gold(m, p1, 2)
	give_gold(m, p2, 2)
	var fired := [0]
	var shots := func(a, b, c, d, f): fired[0] += 1
	p1.detonated.connect(shots)
	p2.detonated.connect(shots)
	var start_gap: float = p1.position.distance_to(p2.position)
	# Straight-line BANG (12-09): the strip covers the planned lunge, released from where they stand.
	p1.lunge_planned = p1.lunge_distance(p1.full_charge_time)
	p2.lunge_planned = p2.lunge_distance(p2.full_charge_time)
	m._on_detonated(p1, 1.0, false, false, Vector2.RIGHT)
	m._on_detonated(p2, 1.0, false, false, Vector2.LEFT)
	for i in 30:
		await physics_frame
	check(p1.inventory.is_empty() and p2.inventory.is_empty(), "both full BANGs land: both lose their gold")
	check(p1.position.distance_to(p2.position) > start_gap + 60.0 and p1.position.x < 500.0 and p2.position.x > 570.0, "and both are knocked apart (%s, %s)" % [p1.position, p2.position])
	# Even two taps knock each other apart.
	for c in m.resources.get_children():
		m.resources.remove_child(c)
		c.free()
	p1.reset_at(Vector2(500, 760))
	p2.reset_at(Vector2(560, 760))
	m.pending.clear()
	p1.lunge_planned = p1.lunge_distance(0.1 * p1.full_charge_time)
	p2.lunge_planned = p2.lunge_distance(0.1 * p2.full_charge_time)
	m._on_detonated(p1, 0.1, false, false, Vector2.RIGHT)
	m._on_detonated(p2, 0.1, false, false, Vector2.LEFT)
	for i in 30:
		await physics_frame
	check(p1.position.x < 495.0 and p2.position.x > 565.0, "two taps that meet push both apart too (%s, %s)" % [p1.position, p2.position])
	print("FAILURES: %d" % failures)
	quit(failures)
