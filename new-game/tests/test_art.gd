extends SceneTree
## The art version (art/art_main.tscn) runs a full bot match on every map without script errors, the graybox drawing is
## hidden, and a pit fall leaves a falling ghost (a teleport home after a map change or a new match doesn't).
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize() -> void:
	var a = load("res://art/art_main.tscn").instantiate()
	root.add_child(a)
	await process_frame
	var m = a.get_child(0)
	var skin = m.get_node("World/ArtSkin")
	check(skin != null and not m.arena.visible and not m.get_node("World/Players").visible and not m.resources.visible, "the art skin is on and the graybox drawing is hidden")
	check(m.blast_sound.volume_db < -60.0, "the graybox blast sound is muted (the art sounds play instead)")
	for path in LobangLevels.LIST:
		m.arena.level_path = path
		m.arena.build()
		m._on_level_built()
		m.bots.assign([true, true])
		skin._falls.clear()
		m.start_match()
		for i in 20:
			await physics_frame
		check(skin._falls.is_empty(), "%s: starting a match doesn't leave a fall ghost" % path.get_file())
		for i in 900:
			await physics_frame
		check(skin._floor_sprite.texture != null and skin._floor_sprite.texture.get_width() == int(m.arena.floor_rect.size.x / 2) + 2 * (skin.Planet.MARGIN if skin._planet() else skin.M), "%s: floor art built (%d px wide)" % [path.get_file(), skin._floor_sprite.texture.get_width()])
	# A pit fall.
	m.arena.level_path = LobangLevels.LIST[0]
	m.arena.build()
	m._on_level_built()
	m.bots.assign([false, false])
	m.start_match()
	for brain in m._brains:
		brain.queue_free()
	m._brains.clear()
	var p1 = m.players[0]
	p1.is_bot = true
	await physics_frame
	skin._falls.clear()
	var pit: Rect2 = m.arena.pits[0]
	p1.position = pit.get_center() + Vector2(0, -pit.size.y * 0.5 - 2.0)
	await physics_frame
	skin._process(0.016)
	p1.position = pit.get_center()
	for i in 3:
		await physics_frame
	check(skin._falls.size() == 1, "a pit fall leaves a falling ghost (%d)" % skin._falls.size())
	# Rubble (12-09): a broken brick wall leaves a heap that stays, its bricks stay where they stop, a new match clears it.
	var brick: LobangWall = null
	for wall in m.arena.walls:
		if wall.alive and wall.kind == LobangWall.Kind.BRICK:
			brick = wall
			break
	check(brick != null, "the map has a brick wall to break")
	if brick != null:
		var before: int = skin._rubble.size()
		brick.shatter(brick.center() + Vector2(0, -40))
		for i in 60:
			await physics_frame
			await process_frame
		check(skin._rubble.size() > before, "a broken brick wall leaves rubble (%d heaps)" % skin._rubble.size())
		check(skin._rest.size() > 0 and m.debris.fragments.is_empty(), "flying bricks stay on the floor after they stop (%d)" % skin._rest.size())
		m.start_match()
		await physics_frame
		await process_frame
		check(skin._rubble.is_empty() and skin._rest.is_empty(), "a new match clears the rubble")
	var belts: Array = m.arena.strips.filter(func(st: Dictionary) -> bool: return st.get("belt", false))
	check(belts.size() > 0 and not skin._sheet("belt_mid").is_empty() and not skin._sheet("belt_end_left").is_empty(), "the belt art is loaded (%d belts)" % belts.size())
	print("FAILURES: %d" % failures)
	quit(failures)
