extends SceneTree
## Records a tutorial lesson's demo and then a bit of its practice (scripted presses) as numbered PNGs, for the
## mockup GIF. Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tools/cap_lesson.gd -- <dir> [step]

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
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var want := int(args[1]) if args.size() > 1 else 1
	create_timer(200.0).timeout.connect(func(): print("TIMEOUT"); quit(2))
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	for i in 6:
		await process_frame
	var ui = art.get_node("ArtUI")
	var tut = ui.tut
	var m = art.get_child(0)
	ui._mouse = Vector2(-50, -50)
	ui._click("tutorial")
	for i in 3:
		await process_frame
	tut.end_intro()
	while tut.step < want:
		tut.skip()
		for i in 120:
			await physics_frame
			if tut.step >= want:
				break
	while tut.demo_on and n < 900:
		await snap(1)
	print("demo frames ", n)
	await snap(12)
	if tut.step == tut.S_DIG:
		await snap(20)
		var parts: Array = m.resources.get_children()
		for p in m.players:
			p.is_bot = true
		for k in 2:
			m.players[k].bot_move = (parts[k].position + Vector2(22 if k == 0 else -22, 0) - m.players[k].position).normalized()
		for j in 40:
			await snap(1)
			for k in 2:
				var to: Vector2 = parts[k].position + Vector2(22 if k == 0 else -22, 0) - m.players[k].position
				m.players[k].bot_move = to.normalized() if to.length() > 4.0 else Vector2.ZERO
				if to.length() <= 4.0:
					m.players[k].facing = Vector2.LEFT if k == 0 else Vector2.RIGHT
		for k in 2:
			m.players[k].bot_move = Vector2.ZERO
			m.players[k].position = parts[k].position + Vector2(24 if k == 0 else -24, 0)
		ui.skin.prompt_bots = true   # the bots stand in for players here: show the key prompt they would see
		for j in 8:
			for k in 2:
				m.players[k].facing = (parts[k].position - m.players[k].position).normalized()
			for p in m.players:
				p.bot_press(&"charge")
			await snap(1)
			for p in m.players:
				p.bot_press(&"release")
			await snap(1)
		await snap(20)
	if tut.step != tut.S_BANG:
		await snap(40)
		print("frames ", n)
		quit(0)
		return
	# Practice: both players hit their dummy with a tap, a full and a PERFECT.
	for p in m.players:
		p.is_bot = true
	var spots := [m.players[0].position, m.players[1].position]
	for mode in ["tap", "full", "perfect"]:
		for i in 2:
			m.players[i].position = spots[i]
			m.players[i].facing = Vector2.RIGHT if i == 0 else Vector2.LEFT
		for p in m.players:
			p.bot_press(&"charge")
		var p: LobangPlayer = m.players[0]
		var goal: float = 0.05 if mode == "tap" else (1.6 if mode == "full" else p.perfect_start + p.perfect_window * 0.5)
		while m.players[0].charge_time < goal:
			if mode == "tap":
				await physics_frame
				await physics_frame
				break
			await physics_frame
			if m.players[0].charge_time >= goal - 0.25 or int(m.players[0].charge_time * 60) % 4 == 0:
				await snap(1)
		for p in m.players:
			p.bot_press(&"release")
		await snap(45)
	print("frames ", n, " tiers ", tut.tiers, " done ", tut.done)
	quit(0)
