extends SceneTree
## Art version: the penalties for hitting a wall show (user 12-09 「角色撞墙后的penalty没做出来」).
## Knocked into a wall: impact frames, sparks and dust, then dizzy. The big one smashing a wall: staggers (sways, dust).
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_art_hits.gd
## Builds without those rules (no player.slammed / smash_slow_left) only check that nothing of it shows.
var failures := 0
var m
var skin


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func seconds(s: float) -> void:
	await frames(int(round(s * 60.0)))


func _initialize() -> void:
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	await frames(3)
	m = art.get_child(0)
	skin = m.get_node("World/ArtSkin")
	check(not skin._sheet("fx_dust").is_empty() and not skin._sheet("fx_spark").is_empty(), "dust and spark sheets are there")
	for kind in ["agile", "mid", "heavyA"]:
		check(not skin._sheet(kind + "_blue_impact").is_empty(), "%s has impact frames" % kind)
	var player: LobangPlayer = m.players[0]
	if not player.has_signal("slammed") or player.get("smash_slow_left") == null:
		check(not skin._staggering(player), "no wall-slam rules in this build: no stagger shown")
		print("art hits test: %d failure(s)" % failures)
		quit(1 if failures > 0 else 0)
		return
	await _slam()
	await _stagger()
	print("art hits test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _start(p1: int, p2: int) -> void:
	m.arena.level_path = "res://levels/level_3f_cement.gd"
	m.arena.build()
	m._on_level_built()
	m.picks[0] = p1
	m.picks[1] = p2
	m.bots.assign([false, false])
	m.start_match()
	for pl in m.players:
		pl.is_bot = true
		pl.bot_move = Vector2.ZERO
	await frames(3)


func _park(pl: LobangPlayer, at: Vector2) -> void:
	pl.position = at
	pl.velocity = Vector2.ZERO
	pl.bot_move = Vector2.ZERO


func _slam() -> void:
	await _start(LobangCharacters.Kind.BALANCED, LobangCharacters.Kind.AGILE)
	var victim: LobangPlayer = m.players[0]
	_park(m.players[1], Vector2(1300, 700))
	_park(victim, Vector2(768, 400))
	victim.knocked_by = m.players[1]
	var st: Dictionary = skin._state[0]
	var slams: int = m.slams
	victim.receive_bang(Vector2(0, -600), 0.0, true)
	var squashed := false
	var sparked := false
	for i in 20:
		await frames(1)
		if m.slams > slams:
			squashed = squashed or skin._anim(victim, st)[0] == "impact"
			sparked = sparked or not skin._sparks.is_empty()
	check(m.slams == slams + 1, "the victim slams into the steel wall")
	check(squashed, "flattened against it (impact frames) right after")
	check(sparked and not skin._puffs.is_empty(), "sparks and dust where they hit")
	await seconds(0.15)
	check(victim.stun_left > 0.0 and skin._anim(victim, st)[0] == "dizzy", "then dizzy while the slam stun lasts (%.2f s left)" % victim.stun_left)
	await seconds(0.6)
	check(victim.stun_left == 0.0 and skin._anim(victim, st)[0] != "dizzy", "back to normal when it ends")


func _stagger() -> void:
	await _start(LobangCharacters.Kind.HEAVY, LobangCharacters.Kind.AGILE)
	var big: LobangPlayer = m.players[0]
	_park(m.players[1], Vector2(1300, 700))
	var wall: LobangWall = null
	for w: LobangWall in m.arena.walls:
		if w.regrows() and absf(w.center().x - 424) < 5 and absf(w.center().y - 332) < 5:
			wall = w
	check(wall != null and wall.alive and not wall.is_wet(), "the NW barricade stands (dry)")
	_park(big, Vector2(452, 380))
	big.facing = Vector2(0, -1)
	big.bot_press(&"charge")
	await frames(1)
	big.bot_press(&"release")
	var swayed := false
	var dusty := false
	for i in 30:
		await frames(1)
		if skin._staggering(big) and big.lunge_left == 0.0:
			swayed = swayed or skin._anim(big, skin._state[0])[0] == "hurt"
			dusty = dusty or not skin._puffs.is_empty()
	check(not wall.alive, "the big one smashes it")
	check(swayed, "and staggers (squinting, swaying)")
	check(dusty, "kicking up dust")
	await seconds(1.0)
	check(not skin._staggering(big) and skin._anim(big, skin._state[0])[0] != "hurt", "the stagger ends")
	await seconds(0.4)
	check(skin._puffs.is_empty(), "and the dust settles")
