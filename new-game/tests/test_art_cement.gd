extends SceneTree
## Art version, cement walls (user 12-09: "cement dries"): headless checks of art/art_cement.gd wired into the skin.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_art_cement.gd
## With the cement rules in the build (a level with "cure" walls) it checks every stage; without them it checks that
## brick and thick walls are drawn as dry and hard cement and leave cement rubble. (Drawing itself needs a display:
## the art thread's screenshot run covers it.)
var failures := 0
var m
var skin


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
	await wait(3)
	m = art.get_child(0)
	skin = m.get_node("World/ArtSkin")
	check(skin._sounds.has("splat"), "the splat sound is loaded")
	for name in ["rubble_cement", "rubble_hard", "chunk_rest_cement", "chunk_rest_hard", "cement_chunk", "hard_chunk"]:
		check(not skin._sheet(name).is_empty(), "sprite sheet %s is there" % name)
	var cement_level := ""
	for path in LobangLevels.LIST:
		if FileAccess.get_file_as_string(path).contains("\"cure\""):
			cement_level = path
			break
	if cement_level == "":
		await _fallback()
	else:
		await _cement(cement_level)
	print("art cement test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _start(level: String) -> void:
	m.arena.level_path = level
	m.arena.build()
	m._on_level_built()
	m.bots.assign([true, true])
	m.start_match()
	for pl in m.players:
		pl.is_bot = true
		pl.bot_move = Vector2.ZERO
	await wait(3)


func _find(kind: int, cement: bool) -> LobangWall:
	for wall: LobangWall in m.arena.walls:
		if wall.alive and wall.kind == kind and (not cement or (wall.has_method("cement") and wall.cement())):
			return wall
	return null


func _rubble_of(wall: LobangWall) -> Array:
	return skin._rubble.filter(func(r: Dictionary) -> bool: return r.get("wall", 0) == wall.get_instance_id())


func _fallback() -> void:
	print("(no cement level in this build: checking how brick and thick walls are drawn)")
	await _start(LobangLevels.LIST[0])
	var brick := _find(LobangWall.Kind.BRICK, false)
	check(brick != null, "the map has a brick wall")
	if brick != null:
		brick.shatter(brick.center() + Vector2(0, -40))
		await wait(3)
		var heaps := _rubble_of(brick)
		# With the standing walls (Walls.style 1, on from art build v3) a brick wall is glass and leaves glass.
		var want := "glass" if load("res://art/art_walls.gd").style >= 1 else "cement"
		check(not heaps.is_empty() and heaps.all(func(r: Dictionary) -> bool: return r.kind == want), "a brick wall leaves %s rubble" % want)
	var thick := _find(LobangWall.Kind.THICK, false)
	if thick != null:
		thick.shatter(thick.center() + Vector2(0, -40))
		await wait(3)
		var heaps := _rubble_of(thick)
		check(not heaps.is_empty() and heaps.all(func(r: Dictionary) -> bool: return r.kind == "hard"), "a thick wall leaves hard-cement rubble")


func _cement(level: String) -> void:
	await _start(level)
	var dry := _find(LobangWall.Kind.BRICK, true)
	var hard := _find(LobangWall.Kind.THICK, true)
	check(dry != null and dry.cure_stage() == 1, "the cement level has a dry wall at the start")
	check(hard != null and hard.cure_stage() == 2 and hard.hp == 3, "and a hard one (3 hoops)")
	if dry == null or hard == null:
		return
	# Dry and hard walls break into rubble of their own colour, tagged with the wall.
	dry.shatter(dry.center() + Vector2(0, -40))
	hard.shatter(hard.center() + Vector2(0, -40))
	await wait(3)
	check(not _rubble_of(dry).is_empty() and _rubble_of(dry).all(func(r: Dictionary) -> bool: return r.kind == "cement"), "a dry wall leaves dry rubble")
	check(not _rubble_of(hard).is_empty() and _rubble_of(hard).all(func(r: Dictionary) -> bool: return r.kind == "hard"), "a hard wall leaves hard rubble (with a rod)")
	# Growing back: cement pours in during the warning, the rubble under it goes when it stands again.
	if dry.regrows():
		dry.regrow_left = 1.0
		check(skin._pouring(dry), "a wall about to grow back pours (outline + rising cement)")
		dry.regrow_left = 0.0
		check(skin._pouring(dry), "and keeps showing while it waits for the spot to clear")
	dry.revive()
	await wait(2)
	check(dry.alive and dry.cure_stage() == 0, "it grows back wet")
	check(_rubble_of(dry).is_empty(), "its rubble is gone once it stands again")
	check(not skin._pouring(dry), "no pour once it stands")
	# Hit while wet: a mud splash, no rubble, no flying chunks.
	var frags_before: int = m.debris.fragments.size()
	dry.shatter(dry.center() + Vector2(0, -40))
	await wait(2)
	var splashes: Array = skin._splashes.filter(func(s: Dictionary) -> bool: return s.wall == dry.get_instance_id())
	check(dry.broke_wet and splashes.size() == dry.pieces.size(), "a wet wall that is hit leaves a mud splash (%d)" % splashes.size())
	check(_rubble_of(dry).is_empty() and m.debris.fragments.size() <= frags_before, "and no rubble or flying chunks (%d rubble, %d -> %d chunks)" % [_rubble_of(dry).size(), frags_before, m.debris.fragments.size()])
	dry.revive()
	await wait(2)
	check(skin._splashes.filter(func(s: Dictionary) -> bool: return s.wall == dry.get_instance_id()).is_empty(), "growing back covers the splash")
	# Drying and hardening are read from the wall.
	dry.cure_age = dry.cure.x * 0.5
	check(dry.cure_stage() == 0 and absf(dry.cure_progress() - 0.5) < 0.01, "half-way through drying the wall says 0.5")
	dry.cure_age = dry.cure.y - 1.0
	check(dry.hardening_soon(), "the last seconds before it hardens are flagged (ghost hoops blink)")
	dry.tick_cure(1.1)
	await wait(2)
	check(dry.kind == LobangWall.Kind.THICK and dry.cure_stage() == 2 and dry.hp == 3, "then it is hard with 3 hoops")
	# A new match clears splashes too.
	m.start_match()
	await wait(3)
	check(skin._splashes.is_empty() and skin._rubble.is_empty(), "a new match clears rubble and splashes")
