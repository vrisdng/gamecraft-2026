extends SceneTree
## The opening film (art/art_intro.gd; user 12-12: "it plays as soon as the game opens, with a replay option in the
## menu", "the tutorial follows the opening film"): it starts when the art scene is the game's running scene and not
## when a test loads it, it runs on its own clock through both sheets, any key or click skips it (not in the first
## moments), REPLAY INTRO on the main menu plays it again and comes back to the menu, the first launch goes on into
## the tutorial and later launches to the menu, and its sounds and frame data are all there.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_intro.gd
var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func wait(frames: int) -> void:
	for i in frames:
		await process_frame


func key(code: Key, frames := 2) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)
	await wait(frames)


func click(at: Vector2, frames := 2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = at
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)
	await wait(frames)


func _initialize() -> void:
	# 1. Loaded by a test (not the running scene): no film, straight to the menu.
	var a = load("res://art/art_main.tscn").instantiate()
	root.add_child(a)
	await wait(4)
	var ui = a.get_node("ArtUI")
	var m = a.get_child(0)
	var film = ui.film
	check(film != null and not film.active and ui.screen == ui.Screen.MAIN, "a test that loads the art scene gets the main menu, no film")
	var data = film.DATA
	check(data.MS.size() == 616 and absf(film.total - 55.18) < 0.01, "616 frames, 55.18 s (%d, %.2f)" % [data.MS.size(), film.total])
	check(data.MS.size() <= data.PAGES * data.PER_PAGE and data.SCENES.size() == 27, "the frames fit the sheets; 27 shots")
	var sheets_ok := true
	for i in data.PAGES:
		var tex: Texture2D = load(film.SHEET % i)
		sheets_ok = sheets_ok and tex != null and tex.get_width() == data.COLS * data.W and tex.get_height() % data.H == 0 \
			and tex.get_width() <= 4096 and tex.get_height() <= 4096
	check(sheets_ok, "both sheets load, are whole cells and stay under 4096 px")
	var cues_ok := true
	var last := -1
	for cue in film._cues:
		cues_ok = cues_ok and film._sounds.has(cue[1]) and int(cue[0]) < data.MS.size() and int(cue[0]) >= last
		last = int(cue[0])
	check(cues_ok and film._cues.size() > 30, "every sound cue has its sound, sits inside the film, and they are in order (%d cues)" % film._cues.size())

	# 2. REPLAY INTRO on the main menu.
	await wait(2)
	check(ui._order.has("intro") and ui._order.has("tutorial"), "the main menu has REPLAY INTRO")
	var music_db: float = ui.music.volume_db if ui.music != null else 0.0
	ui._click("intro")
	await wait(2)
	check(ui.screen == ui.Screen.INTRO and film.active and film._sheet != null, "REPLAY INTRO starts the film")
	check(ui.music == null or ui.music.stream_paused, "the theme is paused under the film (user 12-12: no BGM in the intro)")
	var missing := []
	for cue in film._cues:
		if not film._sounds.has(cue[1]):
			missing.append(cue[1])
	check(missing.is_empty(), "every sound cue has its file %s" % str(missing))
	check(film._cues.size() > 100 and film._voices.size() == film.VOICES, "the film has its own sounds for every shot (%d cues)" % film._cues.size())
	await key(KEY_E)
	check(film.active and ui.screen == ui.Screen.INTRO, "a key in the first moments does not skip it")
	await wait(60)
	check(film.t > 0.9 and film.at >= 10 and film.at <= 14, "it plays on its own clock (%.2f s, frame %d)" % [film.t, film.at])
	check(not m.playing, "no match runs behind the film")
	await key(KEY_E)
	check(not film.active and ui.screen == ui.Screen.MAIN and film._sheet == null, "any key skips it: back on the menu, the sheet is let go")
	check(film.veil > 0.5, "the menu fades in from black")
	check(ui.music == null or (is_equal_approx(ui.music.volume_db, music_db) and not ui.music.stream_paused), "the theme is back, at its volume")
	await wait(40)
	check(film.veil == 0.0, "the fade is over")
	check(ui._focus.get(ui.Screen.MAIN, "") == "intro", "the menu's focus is where it was")
	await key(KEY_W)
	check(ui.screen == ui.Screen.MAIN and ui._focus[ui.Screen.MAIN] != "intro", "the menu takes keys again")

	# 3. A click skips too; and the film runs through its second sheet to the end.
	ui._click("intro")
	await wait(40)
	await click(Vector2(640, 360))
	check(not film.active and ui.screen == ui.Screen.MAIN, "a click skips it")
	ui._click("intro")
	await wait(3)
	film.t = film._starts[data.PER_PAGE - 2]
	await wait(12)
	check(film.at >= data.PER_PAGE and film._sheet_no == 1 and film._sheet != null, "it goes on to the second sheet (frame %d)" % film.at)
	film.t = film._starts[film.TITLE_FRAME] + 0.01
	await wait(3)
	check(ui.music == null or ui.music.stream_paused, "no theme during the film, not even at the title (user 12-12)")
	film.t = film.total - 0.1
	await wait(4)
	check(film.active and film.at == data.MS.size() - 1, "the last frame holds to the end")
	await wait(40)
	check(not film.active and ui.screen == ui.Screen.MAIN, "when it ends the menu comes back by itself")
	check(not ui.tut.active, "a replay from the menu never goes into the tutorial")

	# 4. Opened as the game (the running scene): the film plays first; the first time the tutorial follows it.
	a.queue_free()
	await wait(3)
	change_scene_to_packed(load("res://art/art_main.tscn"))
	await wait(4)
	var b = current_scene
	ui = b.get_node("ArtUI")
	m = b.get_child(0)
	film = ui.film
	check(ui.screen == ui.Screen.INTRO and film.active, "opening the game starts with the film")
	var seen: bool = ui._cfg.tut_seen
	ui._cfg.tut_seen = false
	await wait(40)
	await key(KEY_SPACE)
	await wait(3)
	check(ui.INTRO_THEN_TUTORIAL != "first" or (ui.tut.active and ui.screen == ui.Screen.PLAY), "first launch: the tutorial follows the film")
	check(ui.INTRO_THEN_TUTORIAL != "first" or ui.tut.intro, "and it starts with its own goal intro")
	if ui.tut.active:
		ui._leave_match(ui.Screen.MAIN)
		await wait(3)
	ui._cfg.tut_seen = true
	ui.play_intro(true)
	await wait(40)
	await key(KEY_SPACE)
	await wait(3)
	check(ui.INTRO_THEN_TUTORIAL == "always" or (not ui.tut.active and ui.screen == ui.Screen.MAIN), "later launches: the film ends on the main menu")
	ui._cfg.tut_seen = seen
	print("intro test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
