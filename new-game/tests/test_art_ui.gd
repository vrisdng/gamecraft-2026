extends SceneTree
## The pixel menus and HUD of the art version (art/art_ui.gd): every screen opens, the keys move through them, a local
## match starts from the fighter screen, Esc pauses (and the match really stops), either player's key on the
## results screen starts a rematch, bot-vs-bot runs on its own, and the online room never leaves the session grabbing input.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_art_ui.gd
var failures := 0
var ui
var m


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func key(code: Key, frames := 2) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	if code >= KEY_A and code <= KEY_Z:
		ev.unicode = code
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)
	await wait(frames)


func hold(code: Key, frames: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait(frames)
	var up := ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await wait(2)


func wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _initialize() -> void:
	var a = load("res://art/art_main.tscn").instantiate()
	root.add_child(a)
	await wait(3)
	m = a.get_child(0)
	ui = a.get_node("ArtUI")
	check(ui != null and ui.screen == ui.Screen.MAIN, "the art version opens on the pixel main menu")
	check(not m.ui.visible, "the graybox menu and HUD are hidden")
	# Main menu -> fighter select (local 2P).
	await key(KEY_ENTER)
	check(ui.screen == ui.Screen.LOBBY and ui._bot == [false, false], "Enter on LOCAL 2P opens the fighter screen with two players")
	var before: int = m.picks[0]
	await key(KEY_D)
	check(m.picks[0] != before, "P1 D changes P1's fighter")
	await key(KEY_M)
	check(m.arena.level_path == LobangLevels.LIST[0], "M doesn't change the map from the art menus (no map pick)")
	await key(KEY_MINUS)
	check(m.target_score == 3 and m.total_gold == 5, "minus skips to first-to-3 with a 5-part supply")
	ui._click_lobby("first_inc")
	ui._click_lobby("first_inc")
	check(m.target_score == 7 and m.total_gold == 13, "the increase button skips even targets up to first-to-7")
	await key(KEY_E)
	check(ui._ready[0] and not ui._ready[1] and ui._count < 0.0, "P1 E = ready; no countdown while P2 isn't ready")
	await key(KEY_1)
	check(ui._ready[1] and ui._count > 0.0, "P2 1 = ready, the countdown starts")
	await key(KEY_2)
	check(not ui._ready[1] and ui._count < 0.0, "P2 2 un-readies and stops the countdown")
	await key(KEY_1)
	await wait(200)
	check(ui.screen == ui.Screen.PLAY and m.playing, "after 3 - 2 - 1 the match starts")
	check(m.target_score == 7 and m.total_gold == 13, "the match uses the lobby's 7-part target and 13-part supply")
	check(not m.players[0].mouse_controls and not m.bots[0] and not m.bots[1], "local 2P: both on the keyboard, no bots")
	var x0: float = m.players[0].position.x
	var y0: float = m.players[0].position.y
	await hold(KEY_W, 20)
	check(m.players[0].position.distance_to(Vector2(x0, y0)) > 5.0, "the keys still reach the players during the match")
	# Pause.
	await key(KEY_ESCAPE)
	check(ui.screen == ui.Screen.PAUSE and paused and m.playing, "Esc opens the pause menu and freezes the match (it doesn't end it)")
	var t0: float = m.players[0].position.x
	await wait(10)
	check(m.players[0].position.x == t0, "nothing moves while paused")
	await key(KEY_ENTER)
	check(ui.screen == ui.Screen.PLAY and not paused, "Enter on RESUME goes back to the match")
	if InputMap.has_action(&"pause_match"):
		await key(KEY_P)
		check(ui.screen == ui.Screen.PAUSE and paused and not m.ui.get("pause_open"), "P opens the pixel pause too (not the hidden graybox one)")
		await key(KEY_P)
		check(ui.screen == ui.Screen.PLAY and not paused, "P again resumes")
	# Results.
	m.scores[0] = 3
	m.scores[1] = m.target_score - 1
	await wait(2)
	check(ui._banner.name == "match_point", "a banner shows when Orange reaches match point")
	m.playing = false
	m.ui.show_victory(m.players[1])
	await wait(2)
	# Space cast (12-10): the finished rocket fires for LIFTOFF_HOLD seconds before the results.
	if ui.SpaceCast.on:
		check(ui.screen == ui.Screen.PLAY, "the finished rocket gets a moment on screen before the results")
		# 12-10 bug: A/D and the arrows during the liftoff went to the graybox character select and swapped a player's look.
		var picks_before: Array = m.picks.duplicate()
		var kinds_before := [m.players[0].kind, m.players[1].kind]
		await key(KEY_D)
		await key(KEY_RIGHT)
		await key(KEY_A)
		await key(KEY_M)
		check(m.picks == picks_before and [m.players[0].kind, m.players[1].kind] == kinds_before, "keys during the liftoff don't swap anyone's character")
		await wait(ceili(ui.LIFTOFF_HOLD * 60.0) - 6)
	check(ui.screen == ui.Screen.RESULTS and ui._winner == 1, "the results screen opens when someone wins")
	await key(KEY_E)
	check(ui.screen == ui.Screen.RESULTS, "keys in the first moment after the win do nothing (no mashing past it)")
	await wait(60)
	await key(KEY_1)
	check(ui.screen == ui.Screen.PLAY and m.playing and m.scores[0] == 0, "P2's 1 alone starts the rematch (user 12-12: either player's key)")
	# Back to the menu through pause.
	await key(KEY_ESCAPE)
	await key(KEY_UP)
	check(ui._focus[ui.Screen.PAUSE] == "quit", "Up from RESUME wraps to QUIT TO MAIN MENU")
	await key(KEY_ENTER)
	check(ui.screen == ui.Screen.MAIN and not m.playing and not paused, "QUIT TO MAIN MENU ends the match")
	# Bot vs bot.
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	check(ui._focus[ui.Screen.MAIN] == "botbot", "Down twice reaches BOT VS BOT")
	await key(KEY_ENTER)
	check(ui.screen == ui.Screen.LOBBY and ui._ready == [true, true], "bot vs bot: both bots ready at once")
	await wait(200)
	check(ui.screen == ui.Screen.PLAY and ui._spectate and m.bots[0] and m.bots[1], "the bot match starts by itself")
	check(m._brains.size() == 2 and not m._brains[0].draw_debug, "bot debug paths are off (the watch bar draws its own line)")
	await key(KEY_SPACE)
	check(Engine.time_scale == 2.0, "Space speeds the bot match up (2x)")
	await wait(120)
	m.playing = false
	m.ui.show_victory(m.players[0])
	await wait(3 + (ceili(ui.LIFTOFF_HOLD * 60.0) + 2 if ui.SpaceCast.on else 0))
	check(ui.screen == ui.Screen.RESULTS and ui._series[0] == 1, "a bot game ends: results, series 1 - 0")
	await wait(200)
	check(ui.screen == ui.Screen.PLAY and ui._game_no == 2 and m.playing, "the next bot game starts on its own")
	await key(KEY_ESCAPE)
	await key(KEY_UP)
	await key(KEY_ENTER)
	check(ui.screen == ui.Screen.MAIN and Engine.time_scale == 1.0, "leaving the bot match puts the speed back to 1x")
	# Settings and how to play.
	ui._focus[ui.Screen.MAIN] = "settings"
	await key(KEY_ENTER)
	check(ui.screen == ui.Screen.SETTINGS, "SETTINGS opens")
	var music: float = ui._cfg.music
	await key(KEY_LEFT)
	check(is_equal_approx(ui._cfg.music, music - 0.1), "Left turns the music down")
	await key(KEY_RIGHT)
	await key(KEY_ESCAPE)
	check(ui.screen == ui.Screen.MAIN, "Esc goes back")
	ui._focus[ui.Screen.MAIN] = "howto"
	await key(KEY_ENTER)
	await key(KEY_RIGHT)
	check(ui.screen == ui.Screen.HOWTO and ui._page == 1, "HOW TO PLAY opens and turns to page 2")
	await key(KEY_ESCAPE)
	# Online room: type a code, back out, and local play still gets the keys.
	ui._focus[ui.Screen.MAIN] = "online"
	await key(KEY_ENTER)
	check(ui.screen == ui.Screen.ONLINE, "ONLINE 1V1 opens the room screen")
	for code in [KEY_K, KEY_7, KEY_Q]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.unicode = code
		ev.pressed = true
		root.push_input(ev)
		await wait(1)
	check(ui._code == "K7Q", "typing fills the join code")
	m.online.connect_room("ws://127.0.0.1:1", "", true)
	await wait(5)
	m.online.leave_room("Can't reach server")
	await wait(3)
	check(not m.online.captures_input(), "after a failed connection the session doesn't keep the keys")
	await key(KEY_ESCAPE)
	check(ui.screen == ui.Screen.MAIN, "Esc leaves the room screen")
	ui._focus[ui.Screen.MAIN] = "bot"
	await key(KEY_ENTER)
	await key(KEY_E)
	await wait(200)
	check(ui.screen == ui.Screen.PLAY and m.players[0].mouse_controls and m.bots[1] and not m.online.captures_input(), "VS BOT after visiting online: mouse player vs bot, keys go to the match")
	print("art ui test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
