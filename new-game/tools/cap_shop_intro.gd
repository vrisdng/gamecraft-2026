extends SceneTree
## Records the shop intro (art/art_shop_intro.gd) as PNGs: every `step` seconds of the film, one picture.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tools/cap_shop_intro.gd -- <dir> [step]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var step := float(args[1]) if args.size() > 1 else 2.0
	create_timer(500.0).timeout.connect(func(): print("TIMEOUT"); quit(2))
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	for i in 6:
		await process_frame
	var ui = art.get_node("ArtUI")
	if ui.film.active:
		ui.film.skip()
	for i in 30:
		await process_frame
	var reel = ui.shop_intro
	if reel == null:
		print("no shop intro")
		quit(1)
		return
	ui._reel = reel
	ui._go(ui.Screen.INTRO)
	reel.play()
	var n := 0
	var tt := 0.5
	while tt < reel.total:
		reel.t = tt
		reel.at = 0
		reel.frame(0.0)
		for f in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/s%04d.png" % [out, n])
		n += 1
		tt += step
	print("pictures ", n, " total ", reel.total)
	quit(0)
