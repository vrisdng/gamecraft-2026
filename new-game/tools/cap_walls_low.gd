extends SceneTree
## Records the walls lesson's low-wall close-ups (demo beats from "LOW WALL") as PNGs for a mockup GIF.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tools/cap_walls_low.gd -- <dir>
var out := ""
var n := 0

func snap(k: int) -> void:
	for j in k:
		for f in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/f%04d.png" % [out, n])
		n += 1

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	create_timer(300.0).timeout.connect(func(): print("TIMEOUT"); quit(2))
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	for i in 6:
		await process_frame
	var ui = art.get_node("ArtUI")
	var tut = ui.tut
	ui._mouse = Vector2(-50, -50)
	ui._click("tutorial")
	for i in 3:
		await process_frame
	tut.end_intro()
	while tut.step < tut.S_WALLS:
		tut.skip()
		for i in 120:
			await physics_frame
			if tut.step >= tut.S_WALLS:
				break
	# fast-forward to the beat before the low wall, then record through the barrel
	var start := -1
	for k in tut.demo_beats.size():
		if String(tut.demo_beats[k].cap).begins_with("A DOOR"):
			start = k
	while tut.demo_on and tut.demo_i < start:
		tut._next_beat()
		for i in 2:
			await physics_frame
	var stop := start + 5
	while tut.demo_on and tut.demo_i <= stop and n < 600:
		await snap(1)
	print("frames ", n)
	quit(0)
