extends SceneTree
## New keys (user 12-11): left player E = BANG, R = item / shop; right player 1 = BANG, 2 = item / shop
## (top row or numpad); against the bot the right mouse button is the item / shop key. A BANG can't be cancelled
## any more: the item key leaves a charge alone, and bots let their charge go instead of dropping it.

var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func key_event(code: Key, down := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	return ev


func mouse_event(button: MouseButton, down := true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = down
	return ev


func _initialize() -> void:
	check(not InputMap.has_action(&"p1_cancel") and not InputMap.has_action(&"p2_cancel"), "no cancel actions left")
	check(key_event(KEY_E).is_action_pressed(&"p1_bang") and key_event(KEY_R).is_action_pressed(&"p1_item"), "P1: E = BANG, R = item")
	check(key_event(KEY_1).is_action_pressed(&"p2_bang") and key_event(KEY_KP_1).is_action_pressed(&"p2_bang"), "P2: 1 and numpad 1 = BANG")
	check(key_event(KEY_2).is_action_pressed(&"p2_item") and key_event(KEY_KP_2).is_action_pressed(&"p2_item"), "P2: 2 and numpad 2 = item")
	check(not key_event(KEY_ENTER).is_action_pressed(&"p2_bang") and not key_event(KEY_BACKSPACE).is_action_pressed(&"p2_item"), "Enter and Backspace are no longer P2's play keys")
	check(mouse_event(MOUSE_BUTTON_RIGHT).is_action_pressed(&"mouse_item") and mouse_event(MOUSE_BUTTON_LEFT).is_action_pressed(&"mouse_bang"), "mouse: left = BANG, right = item")

	var m = load("res://main.tscn").instantiate()
	m.cargo_drops = false
	m.lava_eruptions = false
	root.add_child(m)
	await process_frame
	m.arena.level_path = "res://levels/level_1.gd"
	m.arena.build()
	m._on_level_built()
	m.start_match()
	var p1 = m.players[0]
	var p2 = m.players[1]
	var items := []
	p1.item_key.connect(func(p): items.append(p.player_number))
	p2.item_key.connect(func(p): items.append(p.player_number))

	# P2 charges with 1; 2 doesn't stop it.
	p2.record_input(key_event(KEY_1))
	for i in 20:
		await physics_frame
	check(p2.charging, "P2 holds 1: charging")
	p2.record_input(key_event(KEY_2))
	for i in 5:
		await physics_frame
	check(p2.charging and items == [2], "P2 presses 2 while charging: still charging, the item key is reported")
	p2.record_input(key_event(KEY_1, false))
	for i in 3:
		await physics_frame
	check(not p2.charging and p2.lunge_left > 0.0, "P2 lets go of 1: the BANG goes off")

	# P1 with R.
	for i in 60:
		await physics_frame
	p1.record_input(key_event(KEY_E))
	for i in 20:
		await physics_frame
	p1.record_input(key_event(KEY_R))
	for i in 5:
		await physics_frame
	check(p1.charging and items == [2, 1], "P1 presses R while charging: still charging")
	p1.record_input(key_event(KEY_E, false))
	for i in 3:
		await physics_frame
	check(not p1.charging, "P1 lets go of E: released")

	# Against the bot: right click is the item key, R isn't.
	for i in 60:
		await physics_frame
	p1.mouse_controls = true
	p1.record_input(key_event(KEY_R))
	check(items == [2, 1], "with the mouse, R does nothing")
	p1.record_input(mouse_event(MOUSE_BUTTON_RIGHT))
	check(items == [2, 1, 1], "with the mouse, right click is the item key")
	p1.mouse_controls = false

	# An old 'cancel' command is ignored.
	p1.bot_press(&"cancel")
	check(p1._actions.is_empty(), "a cancel command isn't queued any more")
	print("FAILURES: %d" % failures)
	quit(failures)
