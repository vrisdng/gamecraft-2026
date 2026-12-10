extends SceneTree
## Art build: lava pits (12-10, user: "put the lava in the art build too"), the space comic thread's lava from scene.py pits().
const Lava := preload("res://art/art_lava.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	for i in 6:
		await process_frame
	var m = art.get_child(0)
	var skin = m.get_node("World/ArtSkin")
	check(Lava.on, "lava is on")
	check(not m.arena.pits.is_empty(), "the default map has pits (%d)" % m.arena.pits.size())
	check(skin._lava_sprite.visible and skin._lava_sprite.texture != null, "the molten surface layer is shown")
	check(skin._lava_bubbles.size() == Lava.BUBBLES, "%d bubbles" % skin._lava_bubbles.size())
	var mask: Image = skin._lava_sprite.texture.get_image()
	var lit := 0
	for y in range(0, mask.get_height()):
		for x in range(0, mask.get_width()):
			if mask.get_pixel(x, y).r > 0.5:
				lit += 1
	var area := 0
	for pit: Rect2 in m.arena.pits:
		area += int(pit.size.x * pit.size.y / 4.0)
	check(lit > area * 0.6 and lit < area, "the surface covers most of the pits but not the rock lip (%d of %d px)" % [lit, area])
	# The surface steps round a 24-step loop at 130 ms a step.
	check(Lava.phase(0.0) == 0.0 and is_equal_approx(Lava.phase(0.13), TAU / 24.0) and Lava.phase(24 * 0.13 + 0.01) == 0.0, "24 steps of 130 ms, then round again")
	var mat: ShaderMaterial = skin._lava_sprite.material
	check(mat != null and mat.shader != null and mat.shader.code.contains("CORE"), "the lava shader is set")
	# Inside a pit, the top row is the rock lip, baked into the floor.
	var floor_img: Image = skin._floor_sprite.texture.get_image()
	var pit: Rect2 = m.arena.pits[0]
	var o: Vector2 = skin._floor_sprite.position / 2.0
	var lip := Vector2i(((pit.position + Vector2(pit.size.x * 0.5, 2)) / 2.0 - o).floor())
	var c := floor_img.get_pixelv(lip)
	check(c.is_equal_approx(Lava.LV.rock2) or c.is_equal_approx(Lava.LV.rock) or mask.get_pixelv(lip).r < 0.5, "the top edge of a pit is dark rock, not lava")
	# Switching it off brings back the old black pits.
	Lava.on = false
	skin._floor_key = ""
	await process_frame
	await process_frame
	check(not skin._lava_sprite.visible and skin._lava_bubbles.is_empty(), "Lava.on = false: the old black pits")
	Lava.on = true
	skin._floor_key = ""
	await process_frame
	await process_frame
	check(skin._lava_sprite.visible, "and back on")
	print("art lava test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
