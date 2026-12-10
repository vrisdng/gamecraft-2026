extends SceneTree
## Edge hits and the struggle (user 12-10): the BANG strip has an edge band edge_margin wider on each side. A medium or
## stronger BANG that only catches the other player in the band starts a struggle: the match stops, both mash BANG,
## the attacker winning throws them further and stuns them longer, the one hit winning dodges.

var failures := 0
var ended := []
var hits := []
var last_end := [0.0, 0.0, 0]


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


func shot(p, power: float, perfect := false) -> Dictionary:
	return {"player": p, "point": p.position, "power": power, "perfect": perfect, "facing": p.facing, "left": 0.0}


## p1 at (300, 760) facing right, p2 `off` px off the middle line, 120 px ahead.
func line_up(m, p1, p2, off: float) -> void:
	clear_loot(m)
	m.struggle = {}
	for p in [p1, p2]:
		p.knockback = Vector2.ZERO
		p.stun_left = 0.0
		p.cooldown_left = 0.0
	p1.reset_at(Vector2(300, 760))
	p1.facing = Vector2.RIGHT
	p2.reset_at(Vector2(420, 760 - off))
	give_gold(m, p2, 2)


## p1's BANG (power a) goes off while p2 is dashing out its own (power b).
func head_on(m, p1, p2, a: float, b: float) -> void:
	p2.charge_time = p2.full_charge_time * b
	p2._release()
	p1.lunge_from = p1.position
	p1.lunge_planned = p1.lunge_distance(p1.full_charge_time * a)
	m._on_detonated(p1, a, false, false, Vector2.RIGHT)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	var K := LobangCharacters.Kind
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.arena.level_path = "res://levels/level_1.gd"
	m.arena.build()
	m._on_level_built()
	m.start_match()
	clear_loot(m)
	var p1 = m.players[0]
	var p2 = m.players[1]
	p1.apply_kind(K.BALANCED)
	p2.apply_kind(K.BALANCED)
	p1.is_bot = true
	p2.is_bot = true
	m.bot_mash = Vector2.ZERO   # bots stay still unless a check turns them on
	m.struggle_ended.connect(func(a, v, won) -> void:
		ended.append(won)
		last_end = [v.knockback.length(), v.stun_left, v.inventory.size()])
	m.player_hit.connect(func(a, v, power, perfect, strong) -> void: hits.append(strong))
	var half: float = p1.bang_width * 0.5
	var r: float = p2.body_radius
	var core_edge := half + r - 1.0           # still touches the strip
	var band: float = half + r + m.edge_margin - 2.0  # only touches the edge band
	var outside: float = half + r + m.edge_margin + 3.0

	# 1. Where the target stands decides it: strip = hit, band = struggle, past the band = miss. Taps never struggle.
	line_up(m, p1, p2, core_edge)
	hits.clear()
	m._fire(shot(p1, 1.0))
	check(p2.inventory.is_empty() and m.struggle.is_empty() and hits == [true], "inside the strip: a normal hit, no struggle, player_hit(strong)")
	line_up(m, p1, p2, band)
	hits.clear()
	m._fire(shot(p1, 1.0))
	check(not m.struggle.is_empty() and m.struggle.attacker == p1 and m.struggle.victim == p2 and p2.inventory.size() == 2 and hits.is_empty(),
		"in the edge band (%.0f px off the line): a struggle starts, nothing lands yet" % band)
	line_up(m, p1, p2, outside)
	m._fire(shot(p1, 1.0))
	check(m.struggle.is_empty() and p2.inventory.size() == 2, "past the band: a miss")
	line_up(m, p1, p2, band)
	m._fire(shot(p1, 0.1))
	check(m.struggle.is_empty() and p2.inventory.size() == 2, "a tap in the band: a miss, no struggle")
	line_up(m, p1, p2, band)
	m._fire(shot(p1, 0.5))
	check(not m.struggle.is_empty(), "a medium BANG in the band: a struggle too")
	m.edge_struggles = false
	line_up(m, p1, p2, band)
	m._fire(shot(p1, 1.0))
	check(m.struggle.is_empty(), "edge_struggles off: the band is a miss again")
	m.edge_struggles = true

	# 2. The world waits during the struggle.
	line_up(m, p1, p2, band)
	p2.knockback = Vector2(300, 0)
	m._fire(shot(p1, 1.0))
	var at := [p1.position, p2.position]
	m.struggle_time = 99.0
	await frames(30)
	check(p1.position == at[0] and p2.position == at[1] and not m.struggle.is_empty(), "nobody moves while they struggle")
	m.struggle_time = 1.6

	# 3. Presses in the intro don't count; then the attacker out-mashes: thrown further, stunned longer, parts drop.
	line_up(m, p1, p2, band)
	m._fire(shot(p1, 1.0))
	m.struggle_press(0)
	check(m.struggle.presses[0] == 0, "presses before GO don't count")
	await frames(int(m.struggle_intro * 60.0) + 2)
	ended.clear()
	for i in 30:
		m.struggle_press(0)
		if m.struggle.is_empty():
			break
		await frames(1)
	var won_push: float = last_end[0]
	check(ended == [true] and p2.inventory.is_empty() and last_end[1] >= m.struggle_stun - 0.01, "attacker wins: parts drop, stunned %.2f s" % last_end[1])
	line_up(m, p1, p2, core_edge)
	m._fire(shot(p1, 1.0))
	var normal_push: float = p2.knockback.length()
	check(won_push > normal_push * 1.4, "thrown harder than a normal full hit (%.0f vs %.0f)" % [won_push, normal_push])

	# 4. The one hit out-mashes: a lucky dodge, nothing lands, they hop out sideways.
	line_up(m, p1, p2, band)
	m._fire(shot(p1, 1.0))
	await frames(int(m.struggle_intro * 60.0) + 2)
	ended.clear()
	for i in 30:
		m.struggle_press(1)
		if m.struggle.is_empty():
			break
		await frames(1)
	check(ended == [false] and p2.inventory.size() == 2 and p2.stun_left == 0.0, "the one hit wins: a lucky dodge, keeps the parts")
	# Out of the strip would be up, but on this map that is the lava pit right behind them (since 12-11 the hop never
	# ends in a pit), so it goes the other way, still sideways.
	check(m.arena.pit_at(p2.position + Vector2(0, -6)) and p2.knockback.y > 100.0 and absf(p2.knockback.x) < 1.0, "and hops sideways, away from the pit behind them (%.0f, %.0f)" % [p2.knockback.x, p2.knockback.y])

	# 5. Nobody presses: time runs out and a draw goes to the one hit.
	line_up(m, p1, p2, band)
	m._fire(shot(p1, 1.0))
	ended.clear()
	await frames(int((m.struggle_intro + m.struggle_time) * 60.0) + 4)
	check(ended == [false] and last_end[2] == 2, "a draw (no presses) is a dodge, after %.1f s" % (m.struggle_intro + m.struggle_time))

	# 6. Keys: a human's BANG key counts for their side.
	p1.is_bot = false
	line_up(m, p1, p2, band)
	m._fire(shot(p1, 1.0))
	await frames(int(m.struggle_intro * 60.0) + 2)
	for i in 3:
		var ev := InputEventAction.new()
		ev.action = p1.bang_action()
		ev.pressed = true
		Input.parse_input_event(ev)
		await process_frame
		var up := ev.duplicate()
		up.pressed = false
		Input.parse_input_event(up)
		await process_frame
	check(m.struggle.presses[0] == 3, "P1's BANG key counts as P1's presses (%d)" % m.struggle.presses[0])
	p1.is_bot = true
	m.struggle = {}

	# 7. Bots mash on their own: a fast bot beats a slow one.
	m.bot_mash = Vector2(9.0, 9.0)
	line_up(m, p1, p2, band)
	m._fire(shot(p1, 1.0))
	m.struggle.bot_rate = [12.0, 4.0]
	ended.clear()
	await frames(int((m.struggle_intro + m.struggle_time) * 60.0) + 4)
	check(ended == [true], "a bot mashing 12/s beats one mashing 4/s")
	m.bot_mash = Vector2.ZERO
	m.struggle = {}

	# 8. Head-on (user 12-10): p1's BANG goes off while p2 is still dashing out a BANG at p1. Both mash; the winner
	# lands their own BANG, a draw is the old CLASH (both thrown apart). Taps keep the old CLASH; a wall in between
	# stops it.
	line_up(m, p1, p2, 0.0)
	p2.facing = Vector2.LEFT
	ended.clear()
	head_on(m, p1, p2, 0.6, 0.6)
	check(not m.struggle.is_empty() and m.struggle.clash and m.struggle.attacker == p1 and m.struggle.victim == p2
		and p2.dashing_shot().is_empty() and p2.inventory.size() == 2, "head-on: a clash struggle starts, p2's dash stops, nothing lands yet")
	await frames(int(m.struggle_intro * 60.0) + 2)
	for i in 30:
		m.struggle_press(1)
		if m.struggle.is_empty():
			break
		await frames(1)
	check(ended == [true] and m.struggle_last.winner == p2 and p1.stun_left >= m.struggle_stun - 0.01 and p1.knockback.length() > 300.0,
		"p2 out-mashes: p2's BANG lands on p1 (stun %.2f, push %.0f)" % [p1.stun_left, p1.knockback.length()])
	line_up(m, p1, p2, 0.0)
	p2.facing = Vector2.LEFT
	ended.clear()
	head_on(m, p1, p2, 0.6, 0.6)
	await frames(int((m.struggle_intro + m.struggle_time) * 60.0) + 4)
	check(ended == [false] and p1.knockback.x < -100.0 and p2.knockback.x > 100.0 and p2.inventory.size() == 2,
		"a head-on draw is the old CLASH: both thrown apart, nobody loses parts")
	line_up(m, p1, p2, 0.0)
	p2.facing = Vector2.LEFT
	head_on(m, p1, p2, 0.1, 0.6)
	check(m.struggle.is_empty(), "a tap into the other's dash: no clash struggle")
	m.struggle = {}
	m.clash_struggles = false
	line_up(m, p1, p2, 0.0)
	p2.facing = Vector2.LEFT
	head_on(m, p1, p2, 0.6, 0.6)
	check(m.struggle.is_empty(), "clash_struggles off: no head-on struggle")
	m.clash_struggles = true
	m.struggle = {}
	# Ram: a Heavy dashing into the other's dash.
	p1.apply_kind(K.HEAVY)
	line_up(m, p1, p2, 0.0)
	p2.facing = Vector2.LEFT
	p1.charge_time = p1.full_charge_time * 0.6
	p1._release()
	p2.charge_time = p2.full_charge_time * 0.6
	p2._release()
	m._on_rammed_player(p1, p2)
	check(not m.struggle.is_empty() and m.struggle.clash and p1.dashing_shot().is_empty(), "a Heavy's ram into the other's dash: a clash struggle, not a ram")
	m.struggle = {}
	p1.apply_kind(K.BALANCED)
	# 12-11 hit check: a lucky dodge never hops into a pit. A pit on the side it would hop to: it hops the other way.
	var pit: Rect2 = m.arena.pits[0]
	var pit_tests := [false, false]
	for flip in 2:
		clear_loot(m)
		var edge_x: float = pit.position.x - p2.body_radius - 20.0 if flip == 0 else pit.end.x + p2.body_radius + 20.0
		p2.reset_at(Vector2(edge_x, pit.get_center().y))
		p2.knockback = Vector2.ZERO
		var toward := 1.0 if flip == 0 else -1.0
		var hop: Vector2 = m._dodge_hop(p2, Vector2(toward, 0))
		await frames(1)
		pit_tests[flip] = hop.x * toward < 0.0 and absf(hop.x) > m.dodge_hop * 0.99
	check(pit_tests == [true, true], "a lucky dodge next to a pit hops the other way, at full strength")
	# Squeezed between two pits (made up): the hop only goes as far as is safe.
	var saved: Array = m.arena.pits.duplicate()
	var mid := Vector2(600, 400)
	m.arena.pits.assign([Rect2(mid.x + 30, mid.y - 60, 40, 120), Rect2(mid.x - 70, mid.y - 60, 40, 120)])
	p2.reset_at(mid)
	var short: Vector2 = m._dodge_hop(p2, Vector2.RIGHT)
	var travel: float = short.length_squared() / (2.0 * p2.knockback_deceleration)
	check(travel < 30.0 and not m.arena.pit_at(mid + short.normalized() * travel), "between two pits the dodge hop stops short of the edge (%.0f px)" % travel)
	m.arena.pits.assign(saved)
	print("struggle test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
