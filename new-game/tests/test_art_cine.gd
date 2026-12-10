extends SceneTree
## v3.4 camera moments (user 12-10): a strong hit punches the camera in with a short freeze and slow motion, then
## pulls back; an edge struggle zooms in closer with the tug bar, ending in CRUSHED! or LUCKY DODGE!. Afterwards the
## camera and the speed are exactly as before.

var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func wait(frames: int) -> void:
	for i in frames:
		await process_frame


func full(p) -> Dictionary:
	return {"player": p, "point": p.position, "power": 1.0, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0}


func _initialize() -> void:
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	await wait(6)
	var m = art.get_child(0)
	var ui = art.get_node("ArtUI")
	ui._mouse = Vector2(-50, -50)
	ui._enter_lobby([false, false], "local")
	ui._start_local()
	await wait(4)
	ui._banner.name = ""
	m.bot_mash = Vector2.ZERO
	var p1 = m.players[0]
	var p2 = m.players[1]
	for pl in m.players:
		pl.is_bot = true
		pl.bot_move = Vector2.ZERO
	var fit: Array = m.camera_fit()
	var c: Vector2 = m.arena.floor_rect.get_center() + Vector2(-330, 30)
	var band: float = p1.bang_width * 0.5 + p2.body_radius + m.edge_margin - 2.0

	# 1. A full hit: freeze, slow motion with the camera in, then back exactly.
	p1.reset_at(c)
	p1.facing = Vector2.RIGHT
	p2.reset_at(c + Vector2(110, 0))
	m._fire(full(p1))
	check(ui._cine.mode == "hit", "a full hit starts a camera moment")
	await wait(3)
	check(Engine.time_scale < 0.1, "a frozen instant at contact (time scale %.2f)" % Engine.time_scale)
	await wait(9)
	check(absf(Engine.time_scale - ui.CINE_SLOW_SCALE) < 0.01 and m.camera.zoom.x > (fit[0] as Vector2).x * 1.3,
		"then slow motion (%.2f) with the camera in (zoom x%.2f)" % [Engine.time_scale, m.camera.zoom.x / (fit[0] as Vector2).x])
	await wait(int((ui.CINE_IN + ui.CINE_SLOW + ui.CINE_OUT) * 60.0))
	check(ui._cine.mode == "" and Engine.time_scale == 1.0 and m.camera.zoom == fit[0] and m.camera.position == fit[1],
		"then back to normal speed and the normal camera")
	# A tap (no knock, no stun) doesn't zoom.
	p2.stun_left = 0.0
	p2.knockback = Vector2.ZERO
	p1.reset_at(c)
	p2.reset_at(c + Vector2(60, 0))
	m._fire({"player": p1, "point": p1.position, "power": 0.1, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0})
	check(ui._cine.mode == "", "a tap doesn't")

	# 2. An edge struggle the attacker wins: closer zoom, then CRUSHED!.
	await wait(30)
	p1.reset_at(c)
	p2.reset_at(c + Vector2(110, -band))
	p2.knockback = Vector2.ZERO
	m._fire(full(p1))
	check(ui._cine.mode == "struggle", "an edge hit: the struggle moment")
	await wait(int(m.struggle_intro * 60.0) + 2)
	check(m.camera.zoom.x > (fit[0] as Vector2).x * 1.8, "the camera is in close (x%.2f)" % (m.camera.zoom.x / (fit[0] as Vector2).x))
	for i in 20:
		m.struggle_press(0)
		await wait(1)
		if m.struggle.is_empty():
			break
	check(ui._cine.mode == "hit" and ui._cine.caption == "CRUSHED!", "attacker wins: CRUSHED! and the hit")
	await wait(int((ui.CINE_IN + ui.CINE_SLOW + ui.CINE_OUT) * 60.0) + 4)
	check(ui._cine.mode == "" and Engine.time_scale == 1.0 and m.camera.zoom == fit[0], "back to normal after it")

	# 3. The one hit wins: LUCKY DODGE!, the dodge pose.
	await wait(30)
	for pl in m.players:
		pl.stun_left = 0.0
		pl.knockback = Vector2.ZERO
	p1.reset_at(c)
	p2.reset_at(c + Vector2(110, -band))
	m._fire(full(p1))
	await wait(int(m.struggle_intro * 60.0) + 2)
	for i in 20:
		m.struggle_press(1)
		await wait(1)
		if m.struggle.is_empty():
			break
	var skin = m.get_node("World/ArtSkin")
	check(ui._cine.mode == "dodge" and ui._cine.caption == "LUCKY DODGE!" and skin._anim(p2, skin._state[1])[0] == "burst", "the one hit wins: LUCKY DODGE! and a dash pose")
	await wait(int((ui.CINE_IN + ui.CINE_SLOW + ui.CINE_OUT) * 60.0) + 4)
	check(ui._cine.mode == "" and Engine.time_scale == 1.0 and m.camera.zoom == fit[0], "back to normal after it")

	# 3b. Head-on (user 12-10): both dash BANGs at each other; nobody mashes, a draw: CLASH!, both thrown apart.
	await wait(30)
	for pl in m.players:
		pl.stun_left = 0.0
		pl.knockback = Vector2.ZERO
		pl.cooldown_left = 0.0
	p1.reset_at(c + Vector2(-150, 0))
	p1.facing = Vector2.RIGHT
	p2.reset_at(c + Vector2(100, 0))
	p2.facing = Vector2.LEFT
	p1.charge_time = p1.full_charge_time * 0.85
	p2.charge_time = p2.full_charge_time * 0.85
	p1._release()
	p2._release()
	await wait(12)
	check(ui._cine.mode == "struggle" and not m.struggle.is_empty() and m.struggle.clash, "a head-on: the struggle moment (clash)")
	await wait(int((m.struggle_intro + m.struggle_time) * 60.0) + 4)
	check(ui._cine.caption == "CLASH!" and skin._anim(p2, skin._state[1])[0] != "burst", "a head-on draw: CLASH!, no dodge pose")
	await wait(int((ui.CINE_IN + ui.CINE_SLOW + ui.CINE_OUT) * 60.0) + 4)
	check(ui._cine.mode == "" and Engine.time_scale == 1.0, "back to normal after it")
	p1.facing = Vector2.RIGHT

	# 4. Leaving the match in the middle of a moment puts everything back.
	await wait(30)
	for pl in m.players:
		pl.stun_left = 0.0
		pl.knockback = Vector2.ZERO
	p1.reset_at(c)
	p2.reset_at(c + Vector2(110, 0))
	m._fire(full(p1))
	await wait(10)
	ui._leave_match(ui.Screen.MAIN)
	await wait(2)
	check(ui._cine.mode == "" and Engine.time_scale == 1.0 and m.camera.zoom == fit[0], "leaving mid-moment: normal speed and camera")
	print("art cine test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
