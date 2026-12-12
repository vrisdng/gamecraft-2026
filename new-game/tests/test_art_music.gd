extends SceneTree
## Theme music in the art build (user 12-10: "the background music isn't in"): it plays from the menu, loops,
## sits on the Music bus so the MUSIC setting changes it, and keeps going through a match and the pause screen.
var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _initialize() -> void:
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	await wait(6)
	var ui = art.get_node("ArtUI")
	var music: AudioStreamPlayer = ui.music
	check(music != null, "the art build has a theme music player")
	if music == null:
		quit(1)
		return
	var s: AudioStream = music.stream
	check(s is AudioStreamOggVorbis and s.loop, "the music is the ogg and loops")
	check(ui._track == "menu" and absf(s.get_length() - 28.16) < 0.3,
		"the main menu plays the Mykola Sosin menu track (user 12-12, %.2f s)" % s.get_length())
	check(music.playing and ui.screen == ui.Screen.MAIN, "it plays on the main menu")
	check(music.bus == "Music", "it is on the Music bus")
	var bus := AudioServer.get_bus_index("Music")
	ui._cfg.music = 0.25
	ui._apply_settings()
	check(absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.25)) < 0.01, "the MUSIC setting sets its volume")
	ui._cfg.music = 0.6
	ui._apply_settings()
	ui._enter_lobby([false, true], "local")
	ui._start_local()
	await wait(30)
	check(music.playing and ui.screen == ui.Screen.PLAY, "music plays in a match")
	var b: AudioStream = music.stream
	check(ui._track == "battle" and b is AudioStreamOggVorbis and b.loop and absf(b.get_length() - 73.07) < 0.3,
		"a match plays the Tatamusic battle track, looping (%.2f s)" % b.get_length())
	ui._open_pause()
	await wait(10)
	check(music.playing and not music.stream_paused and ui._track == "battle",
		"the battle track keeps going on the pause screen (the tree is paused, the music isn't)")
	print("art music test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
