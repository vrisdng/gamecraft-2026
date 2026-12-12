extends SceneTree
## Records the cheat sheet's three moving pictures from the real game: a BANG that knocks parts off, an edge mash,
## a head-on mash. Run with xvfb at 1280x720: godot --path . --script tools/cap_cheat.gd -- <out dir> [full]
## Writes cheat_<name>.png sheets (COLS frames a row, each W x H) and cheat_frames.gd into <out dir> (copy them to
## art/ui/);
## with "full" it also saves every whole frame for checking.
const W := 372
const H := 224
const COLS := 8
const STEP := 4          # physics frames between recorded frames (60 / 4 = 15 fps)
var out := ""
var full := false
var m
var ui
var frames: Array[Image] = []
var tag := ""
var center := Vector2(800, 448)
var meta := {}
var lines: Array = []
var result := ""


func snap() -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	if full:
		img.save_png("%s/%s_%03d.png" % [out, tag, frames.size()])
	var c := Vector2i(m.get_canvas_transform() * center)
	frames.append(img.get_region(Rect2i(c.x - W / 2, c.y - H / 2, W, H)))
	# What the cheat sheet draws on top of this frame: the tug bar (blue's share, 0..1) and the big word.
	var bar := -1.0
	var word := result
	if not m.struggle.is_empty():
		var tug: float = m.struggle.get("tug", 0.0)
		var blue_attacks: bool = m.struggle.attacker.player_number == 1
		bar = 0.5 + 0.5 * (tug if blue_attacks else -tug)
		var t: float = m.struggle.get("t", 0.0)
		word = ("CLASH!" if m.struggle.get("clash", false) else "EDGE!") if t < 0.35 else "MASH BANG!"
	lines.append([snappedf(bar, 0.01), word])


func run(n: int) -> void:
	for k in n:
		for i in STEP:
			await physics_frame
		await snap()


func run_until(cond: Callable, most := 200) -> void:
	for k in most:
		if cond.call():
			return
		for i in STEP:
			await physics_frame
		await snap()


func save_sheet() -> void:
	var rows := ceili(frames.size() / float(COLS))
	var sheet := Image.create(W * COLS, H * rows, false, Image.FORMAT_RGB8)
	for k in frames.size():
		var f := frames[k]
		f.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(f, Rect2i(0, 0, W, H), Vector2i((k % COLS) * W, (k / COLS) * H))
	sheet.save_png("%s/cheat_%s.png" % [out, tag])
	print("SHEET ", tag, " ", frames.size())
	meta[tag] = lines.duplicate()
	frames.clear()
	lines.clear()
	lines.clear()
	result = ""


func give(p, n: int) -> void:
	for i in n:
		var loot = m.LOOT.instantiate()
		loot.position = p.position
		loot.origin = p.position
		loot.reveal_left = 0.0
		loot.refill_triggered = true
		loot.carrier = p
		loot.hide()
		m.resources.add_child(loot)
		p.inventory.append(loot)


func clear() -> void:
	for c in m.resources.get_children():
		m.resources.remove_child(c)
		c.free()
	for p in m.players:
		p.inventory.clear()


func pose(a_at: Vector2, b_at: Vector2) -> void:
	var A = m.players[0]
	var B = m.players[1]
	A.reset_at(a_at)
	A.facing = Vector2.RIGHT
	B.reset_at(b_at)
	B.facing = Vector2.LEFT
	for i in 6:
		await physics_frame


func charge(p) -> void:
	for k in 30:
		p.bot_press(&"charge")
		await physics_frame
		if p.charging:
			return


func on_started(attacker, _victim) -> void:
	# Blue mashes faster, so the pictures end with blue's BANG landing (the outcome the cards describe).
	m.struggle.bot_rate = [15.0, 5.0] if attacker.player_number == 1 else [5.0, 15.0]


func on_ended(attacker, victim, won: bool) -> void:
	if won:
		result = "CRUSHED!"
	elif m.struggle_last.get("clash", false):
		result = "CLASH!"
	else:
		result = "LUCKY DODGE!"


func team_colour(p, f: float) -> bool:
	# Let go while the strip is still in the team's own colours: before the PERFECT window and before full.
	return p.charge_fraction() >= f or p.charge_time >= p.perfect_start - 0.05


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	full = args.size() > 1 and args[1] == "full"
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	for i in 6:
		await process_frame
	m = art.get_child(0)
	ui = art.get_node("ArtUI")
	m.arena.level_path = "res://levels/level_mock_cheat.gd"
	m.arena.build()
	m._on_level_built()
	ui._enter_lobby([false, false], "local")
	ui._start_local()
	for i in 4:
		await process_frame
	ui._banner.name = ""
	m.cargo_drops = false
	m.lava_eruptions = false
	m.hazards.reset()
	m.player_hit.disconnect(ui._on_player_hit)
	m.struggle_started.disconnect(ui._on_struggle_started)
	m.struggle_ended.disconnect(ui._on_struggle_ended)
	m.struggle_ended.connect(on_ended)
	m.struggle_started.connect(on_started)
	ui.visible = false
	m.camera.zoom = Vector2(1, 1)
	m.camera.position = Vector2(800, 448)
	seed(1211)
	clear()
	var A = m.players[0]
	var B = m.players[1]
	for p in m.players:
		p.is_bot = true
		p.bot_move = Vector2.ZERO
	# 1. BANG: blue charges a full BANG and knocks orange's three parts off; the lock rings run down.
	tag = "bang"
	center = Vector2(870, 448)
	await pose(Vector2(716, 448), Vector2(900, 448))
	give(B, 3)
	await run(3)
	await charge(A)
	await run_until(func() -> bool: return A.charge_time >= A.full_charge_time)
	A.bot_press(&"release")
	await run(26)
	save_sheet()
	clear()
	await run(30)
	frames.clear()
	lines.clear()
	# 2. EDGE: only blue attacks; orange stands in the striped edge band, both mash, the struggle plays out.
	tag = "edge"
	center = Vector2(790, 456)
	# Across the strip: past the strip and the body (no direct hit), inside the edge band.
	var off: float = A.bang_width * 0.5 + B.body_radius + 3.0
	await pose(Vector2(660, 448 - off * 0.5), Vector2(860, 448 + off * 0.5))
	await run(3)
	await charge(A)
	await run_until(func() -> bool: return team_colour(A, 0.8))
	A.bot_press(&"release")
	await run_until(func() -> bool: return not m.struggle.is_empty(), 20)
	await run_until(func() -> bool: return m.struggle.is_empty(), 150)
	await run(14)
	save_sheet()
	await run(40)
	frames.clear()
	lines.clear()
	# 3. HEAD-ON: both charge in their own colours and let go together: the two strips meet, both mash.
	tag = "clash"
	center = Vector2(800, 448)
	await pose(Vector2(690, 448), Vector2(910, 448))
	await run(3)
	await charge(A)
	await charge(B)
	await run_until(func() -> bool: return team_colour(A, 0.6) and team_colour(B, 0.6))
	A.bot_press(&"release")
	B.bot_press(&"release")
	await run_until(func() -> bool: return not m.struggle.is_empty(), 20)
	await run_until(func() -> bool: return m.struggle.is_empty(), 150)
	await run(14)
	save_sheet()
	# The overlay data as a script, so it ships in an export like any other code.
	var f := FileAccess.open(out + "/cheat_frames.gd", FileAccess.WRITE)
	f.store_string("## Made by tools/cap_cheat.gd: per frame of each cheat-sheet picture, [blue's share of the tug bar or -1, word].\n")
	f.store_string("const W := %d\nconst H := %d\nconst COLS := %d\nconst FPS := %d\nconst DATA := %s\n" % [W, H, COLS, 60 / STEP, JSON.stringify(meta)])
	f.close()
	quit()
