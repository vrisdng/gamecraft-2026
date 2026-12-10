extends SceneTree
## Space cast (12-10): every animation the skin asks for has a sheet for ZIP, PUFF and the robot, both teams,
## and each has a cheer for landing a hit.
const SpaceCast := preload("res://art/art_cast.gd")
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
	var skin = art.find_child("ArtSkin", true, false)
	check(skin != null, "the art skin is there")
	check(SpaceCast.on, "the space cast is on")
	check(SpaceCast.sheet("agile") == "zip" and SpaceCast.sheet("mid") == "puff" and SpaceCast.sheet("heavyA") == "robot", "agile/mid/heavy draw as zip/puff/robot")
	var anims := ["idle", "idle_long", "walk", "charge", "hold", "ready", "burst", "perfect", "recoil", "push", "impact", "hurt", "dizzy", "fall"]
	for kind in ["zip", "puff", "robot"]:
		var missing := []
		for team in ["blue", "orange"]:
			for a in anims:
				var s: Dictionary = skin._sheet("%s_%s_%s" % [kind, team, a])
				if s.is_empty() or s.w != 32 or s.h != 32:
					missing.append("%s_%s" % [team, a])
		check(missing.is_empty(), "%s has all %d sheets, 32x32 (missing: %s)" % [kind, anims.size() * 2, missing])
	for kind in ["zip", "puff", "robot"]:
		check(not skin._sheet("%s_blue_cheer" % kind).is_empty() and not skin._sheet("%s_orange_cheer" % kind).is_empty(), "%s has a cheer" % kind)
	# v3.3 (user 12-10): the robot looked straight at the camera while ZIP and PUFF face the side; it is turned slightly
	# right now: not mirror-symmetric, and the cyan eyes and chest light sit right of the middle (the front view's were at 15.5).
	for team in ["blue", "orange"]:
		for a in ["idle", "walk", "charge", "burst"]:
			var img := _frame_image(skin, "robot_%s_%s" % [team, a], 0)
			var eyes := _pixels(img, func(c: Color) -> bool: return c.is_equal_approx(Color8(0x80, 0xed, 0xff)) and c.a > 0.99)
			check(not _symmetric(img) and not eyes.is_empty() and _mean_x(eyes) > 16.5, "robot %s %s turned to the right (eyes at x %.1f)" % [team, a, _mean_x(eyes) if not eyes.is_empty() else -1.0])
	# v3.2 (user 12-10: "the character sometimes turns into another one"; same type looked different left and right in
	# the lobby): charging, holding and ready only swell ZIP and PUFF by a few px, they don't turn into a taller box.
	for kind in ["zip", "puff"]:
		var team_cols := [Color8(0x61, 0xbf, 0xff), Color8(0xbf, 0xe6, 0xff), Color8(0x2f, 0x7b, 0xc0), Color8(0x1b, 0x4a, 0x7a)]
		var is_team := func(c: Color) -> bool: return c.a > 0.99 and team_cols.any(func(t: Color) -> bool: return t.is_equal_approx(c))
		var idle_h := _height(_pixels(_frame_image(skin, "%s_blue_idle" % kind, 0), is_team))
		var worst := 0
		for a in ["charge", "hold", "ready"]:
			var s: Dictionary = skin._sheet("%s_blue_%s" % [kind, a])
			for i in s.n:
				worst = maxi(worst, _height(_pixels(_frame_image(skin, "%s_blue_%s" % [kind, a], i), is_team)))
		check(worst <= idle_h + 3, "%s charge/hold/ready stay on model (body %d px tall vs idle %d)" % [kind, worst, idle_h])
	# v3.6 (user 12-11: "make the characters' lava-crossing animation"): a 4-frame hot-foot hop for each, played on hot lava instead of walk/idle.
	for kind in ["zip", "puff", "robot"]:
		var ok := true
		for team in ["blue", "orange"]:
			var s: Dictionary = skin._sheet("%s_%s_hot" % [kind, team])
			ok = ok and not s.is_empty() and s.w == 32 and s.h == 32 and s.n == 4
		check(ok, "%s has a hot-foot hop (4 frames, both teams)" % kind)
	var m = art.get_child(0)
	var pl = m.players[0]
	var st: Dictionary = {"phase": 0.0, "idle": 0.0}
	check(skin._anim(pl, st)[0] == "walk", "walking normally: the walk")
	pl.floor_slow = 0.55
	check(skin._anim(pl, st)[0] == "hot", "on hot lava: the hot-foot hop")
	st.idle = 3.0
	check(skin._anim(pl, st)[0] == "hot", "standing on hot lava: still hopping")
	pl.floor_slow = 1.0
	SpaceCast.on = false
	check(SpaceCast.sheet("agile") == "agile", "switching the cast off brings the old sprites back")
	SpaceCast.on = true
	print("art cast test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _frame_image(skin, name: String, index: int) -> Image:
	var s: Dictionary = skin._sheet(name)
	var img: Image = (s.tex as Texture2D).get_image().duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img.get_region(Rect2i(index * s.w, 0, s.w, s.h))


func _pixels(img: Image, keep: Callable) -> Array:
	var out := []
	for y in img.get_height():
		for x in img.get_width():
			if keep.call(img.get_pixel(x, y)):
				out.append(Vector2i(x, y))
	return out


func _mean_x(points: Array) -> float:
	var t := 0.0
	for p in points:
		t += p.x
	return t / maxf(1.0, points.size())


func _height(points: Array) -> int:
	if points.is_empty():
		return 0
	var lo := 999
	var hi := -1
	for p in points:
		lo = mini(lo, p.y)
		hi = maxi(hi, p.y)
	return hi - lo + 1


func _symmetric(img: Image) -> bool:
	var w := img.get_width()
	for y in img.get_height():
		for x in w / 2:
			if not img.get_pixel(x, y).is_equal_approx(img.get_pixel(w - 1 - x, y)):
				return false
	return true
