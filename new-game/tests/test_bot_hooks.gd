extends SceneTree
## Bot hooks: is_bot ignores the keyboard, bot_move / bot_press drive the player, B cycles bots, event signals fire.
## Needs a bot/bot_brain.gd in the project (a stand-in is enough). Without one, only the no-bot checks run.

var failures := 0
var log := {"picked": 0, "banked": 0, "loose": 0, "over": -1}

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	# Positions below assume the old map (homes at the two ends).
	m.arena.level_path = "res://levels/level_1.gd"
	m.arena.build()
	m._on_level_built()
	var has_brain := ResourceLoader.exists("res://bot/bot_brain.gd")
	m.gold_picked.connect(func(p, l): log.picked += 1)
	m.gold_banked.connect(func(p, c): log.banked += c)
	m.gold_knocked_loose.connect(func(p, c): log.loose += c)
	m.match_over.connect(func(i): log.over = i)

	if has_brain:
		check(m.ui.bot_ready, "the start screen knows a bot file exists")
		var seen := []
		for i in 4:
			m._input(_key(KEY_B))
			seen.append(m.bots.duplicate())
		check(str(seen) == "[[false, true], [true, false], [true, true], [false, false]]", "B cycles P2 bot, P1 bot, both, none (%s)" % str(seen))
		m._input(_key(KEY_B))   # P2 is a bot
		check(m.ui.instructions.text.contains("P2  [BOT]"), "start screen marks P2 as a bot")
	m.ui.button.pressed.emit()
	var p1 = m.players[0]
	var p2 = m.players[1]
	if has_brain:
		check(not p1.is_bot and p2.is_bot, "after start, P2 is a bot and P1 is not")
		check(m._brains.size() == 1, "one bot brain was made for P2")
		# From here on drive P2 by hand, so the checks don't depend on what the real brain decides.
		for brain in m._brains:
			brain.queue_free()
		m._brains.clear()
		await physics_frame
		var start: Vector2 = p2.position
		# Keyboard presses for P2 are ignored while it is a bot.
		var e := InputEventAction.new()
		e.action = &"p2_bang"
		e.pressed = true
		m._input(e)
		check(p2._actions.is_empty(), "a bot ignores its keyboard BANG")
		var fired := [false]
		p2.detonated.connect(func(a, b, c, d, f): fired[0] = true)
		p2.bot_move = start.direction_to(m.arena.center)
		for i in 30:
			await physics_frame
		check(p2.position.distance_to(start) > 60, "bot_move walks the bot (%s -> %s)" % [start, p2.position])
		p2.bot_press(&"charge")
		for i in 20:
			await physics_frame
		p2.bot_press(&"release")
		for i in 20:
			await physics_frame
		check(fired[0], "bot_press charge then release fires a BANG")
		p2.bot_move = Vector2.ZERO
	# Direct hook checks, no brain needed.
	p1.is_bot = true
	p1.bot_move = Vector2(3, 0)
	var x0: float = p1.position.x
	for i in 20:
		await physics_frame
	var moved: float = p1.position.x - x0
	check(moved > 0.25 * p1.move_speed and moved < 0.4 * p1.move_speed, "bot_move is capped at full stick (moved %.1f in 1/3 s)" % moved)
	p1.bot_press(&"jump")
	check(p1._actions.is_empty(), "unknown bot actions are ignored")
	p1.is_bot = false
	p1.bot_move = Vector2.ZERO
	# Events: pick up, knock loose, bank, match over.
	var loot = m.resources.get_child(0)
	for i in 180:
		if loot.reveal_left <= 0.0:
			break
		await physics_frame
	p1.position = loot.position
	for i in 6:
		await physics_frame
	check(log.picked >= 1, "gold_picked fires (%d)" % log.picked)
	var before: int = p1.inventory.size()
	m._drop_inventory(p1, Vector2(300, 0))
	check(log.loose == before and before > 0, "gold_knocked_loose fires with the count (%d of %d)" % [log.loose, before])
	m.scores[0] = m.target_score - 1
	var gold = m.resources.get_child(1)
	gold.carrier = p1
	p1.inventory.append(gold)
	p1.position = m.arena.homes[0].get_center()
	for i in 4:
		await physics_frame
	check(log.banked >= 1, "gold_banked fires (%d)" % log.banked)
	check(log.over == 0, "match_over fires with the winner (%d)" % log.over)
	if has_brain:
		# Set both slots to bots and choose two different characters before the rematch.
		m._input(_key(KEY_B))
		m._input(_key(KEY_B))
		m._input(_key(KEY_A))
		m._input(_key(KEY_RIGHT))
		m.ui.button.pressed.emit()
		check(p1.is_bot and p2.is_bot and not p1.mouse_controls, "shared-screen rematch uses the selected bot slots and keyboard mode")
		check(p1.kind == LobangCharacters.Kind.AGILE and p2.kind == LobangCharacters.Kind.HEAVY, "shared-screen bots use their selected characters")
		check(m._brains[0].resolved_style() == "STEADY" and m._brains[1].resolved_style() == "GREEDY", "Agile and Heavy bots use their character-specific styles")
		m.return_to_menu()
		check(not p1.is_bot and not p2.is_bot and m._brains.is_empty(), "returning to the menu stops the bots")
		m._input(_key(KEY_LEFT))
		m.ui.secondary_button.pressed.emit()
		check(not p1.is_bot and p1.mouse_controls and p2.is_bot, "Player vs Bot keeps Blue on mouse controls and Orange as the only bot")
		check(m._brains[0].resolved_style() == "MIXED", "the Balanced bot uses its character-specific style")
		m.return_to_menu()
		m.ui.button.pressed.emit()
		check(p1.is_bot and p2.is_bot and not p1.mouse_controls, "shared-screen bot choices survive switching modes")
	print("FAILURES: %d" % failures)
	quit(failures)

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e
