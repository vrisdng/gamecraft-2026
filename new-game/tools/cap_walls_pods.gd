extends SceneTree
## Records the walls lesson's items part for a mockup GIF: the demo's airdrop beats, then the practice with the four
## pods (blue opens them and picks the items up).
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tools/cap_walls_pods.gd -- <dir>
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
	create_timer(400.0).timeout.connect(func(): print("TIMEOUT"); quit(2))
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	for i in 6:
		await process_frame
	var ui = art.get_node("ArtUI")
	var tut = ui.tut
	var m = ui.m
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
	var start := -1
	for k in tut.demo_beats.size():
		if String(tut.demo_beats[k].cap).begins_with("AIRDROPS"):
			start = k
	while tut.demo_on and tut.demo_i < start:
		tut._next_beat()
		for i in 2:
			await physics_frame
	while tut.demo_on and n < 260:
		await snap(1)
	print("demo frames ", n)
	# practice: every wall counted as tried, blue stands on the walkway
	for i in 60:
		await physics_frame
	var P: Array = m.players
	for p in P:
		p.is_bot = true
		p.bot_move = Vector2.ZERO
	for i in 2:
		for key in tut.TOUR:
			tut.tour[i][key] = true
	P[0].reset_at(Vector2(700, 380))
	P[1].reset_at(tut.turned(Vector2(700, 380)))
	await snap(8)
	while tut.pods.size() < 8 and n < 400:
		await snap(1)
	await snap(10)
	for d in tut.pods.duplicate():
		if d.team != 0:
			continue
		var c: Vector2 = d.at
		var centre: Vector2 = c - tut.POD_SPOTS[tut.POD_KINDS.find(d.kind)]
		P[0].reset_at(centre)
		P[0].facing = (c - centre).normalized()
		await snap(4)
		P[0].bot_press(&"charge")
		await snap(5)
		P[0].bot_press(&"release")
		await snap(8)
		P[0].bot_move = (c - P[0].position).normalized()
		for k in 30:
			await snap(1)
			if tut.got[0].has(d.kind):
				break
		P[0].bot_move = Vector2.ZERO
		await snap(22)
	await snap(10)
	print("frames ", n)
	quit(0)
