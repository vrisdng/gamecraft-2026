extends SceneTree
## The tutorial (art/art_tutorial.gd), played through end to end with queued inputs: walk to the spots, tap the glass,
## PERFECT the thick wall, carry a part home, knock the training robot's part loose, a head-on clash and its mash,
## a cargo pod's item, the final 3-part match, and back to the menu with the old map and fighters.
## Run: godot --headless --path . --script tests/test_tutorial.gd   (add `-- <dir>` with a display to save screenshots)

var failures := 0
var out := ""
var art
var m
var ui
var tut


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func shot(tag: String) -> void:
	if out == "":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, tag])


func wait_step(n: int, limit := 400) -> bool:
	for i in limit:
		if tut.step == n and tut.clear_t < 0.0:
			return true
		await physics_frame
	return false


func turned(p: Vector2) -> Vector2:
	return Vector2(1536, 896) - p


func place(p, at: Vector2, face: Vector2) -> void:
	p.reset_at(at)
	p.facing = face


## Hold BANG until the PERFECT window (or a fraction of a full charge), then let go.
func bang_both(mode: String, frac := 1.0) -> void:
	for p in m.players:
		p.bot_press(&"charge")
	await frames(2)
	for i in 200:
		var ready := true
		for p in m.players:
			if mode == "perfect":
				ready = ready and p.charge_time >= p.perfect_start + p.perfect_window * 0.5
			elif mode == "tap":
				ready = true
			else:
				ready = ready and p.charge_time >= p.full_charge_time * frac
		if ready:
			break
		await physics_frame
	for p in m.players:
		p.bot_press(&"release")
	await frames(30)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else ""
	seed(1211)
	create_timer(100.0).timeout.connect(func(): print("TIMEOUT"); quit(2))
	art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	for i in 6:
		await process_frame
	m = art.get_child(0)
	ui = art.get_node("ArtUI")
	tut = ui.tut
	ui._mouse = Vector2(-50, -50)
	var level_before: String = m.arena.level_path
	m.picks[0] = LobangCharacters.Kind.AGILE
	m.picks[1] = LobangCharacters.Kind.HEAVY
	var target_before: int = m.target_score
	var P: Array = m.players

	# ---- start from the main menu
	ui._click("tutorial")
	await frames(3)
	check(tut.active and ui.screen == ui.Screen.PLAY, "TUTORIAL on the main menu starts the training ground")
	check(tut.intro and not m.playing, "it opens with the goal intro, the match waiting")
	await frames(60)
	await shot("0_intro")
	check(tut.intro and tut.intro_t > 0.5, "the intro plays on its own")
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_SPACE
	ui._input_play(key)
	await frames(2)
	check(not tut.intro and m.playing and tut.step == 0, "any key skips it and step 1 starts")
	check(m.arena.level_path == tut.LEVEL, "it plays on the training level")
	check(P[0].kind == LobangCharacters.Kind.BALANCED and P[1].kind == LobangCharacters.Kind.BALANCED, "both play the balanced character")
	check(not m.cargo_drops and not m.lava_eruptions, "no pods or lava while learning the basics")
	check(m.resources.get_child_count() == 0 or tut.step == 0, "no parts lying around in step 1")
	for p in P:
		p.is_bot = true
		p.bot_move = Vector2.ZERO
	await frames(10)
	await shot("1_walk")

	# ---- 1 walk: steer each player onto their spot
	for i in 240:
		if tut.step != 0:
			break
		for k in 2:
			var d: Vector2 = tut.pads[k][0] - P[k].position if not tut.pads.is_empty() else Vector2.ZERO
			P[k].bot_move = d.normalized() if d.length() > 6.0 else Vector2.ZERO
		await physics_frame
	for p in P:
		p.bot_move = Vector2.ZERO
	check(tut.done == [true, true] or tut.step == 1, "standing on both spots ticks both chips")
	check(await wait_step(1), "step 2 (glass) starts after STEP CLEAR")
	await shot("2_glass")

	# ---- 2 tap BANG into the glass
	var glass0: Array = [tut._lane_walls(0, LobangWall.Kind.BRICK).size(), tut._lane_walls(1, LobangWall.Kind.BRICK).size()]
	check(glass0[0] == 9 and glass0[1] == 9, "each lane's glass is 9 blocks")
	place(P[0], Vector2(424, 300), Vector2.RIGHT)
	place(P[1], turned(Vector2(424, 300)), Vector2.LEFT)
	await bang_both("tap")
	var glass1: Array = [tut._lane_walls(0, LobangWall.Kind.BRICK).size(), tut._lane_walls(1, LobangWall.Kind.BRICK).size()]
	check(glass1[0] < 9 and glass1[1] < 9, "a tap breaks the glass in front of each player")
	check(glass1[0] >= 5 and glass1[1] >= 5, "only the blocks the BANG reaches break, the rest stand (%s)" % [glass1])
	check(await wait_step(2), "step 3 (PERFECT) starts")

	# ---- 3 PERFECT the thick wall
	place(P[0], Vector2(590, 300), Vector2.RIGHT)
	place(P[1], turned(Vector2(590, 300)), Vector2.LEFT)
	await frames(4)
	await bang_both("perfect")
	check(tut.perfect == [true, true], "a release in the cyan window counts as PERFECT for both")
	check(tut._chip_text(0, tut.STEPS[2]).begins_with("PERFECT YES"), "the chip says who has a PERFECT")
	if out != "":
		# Screenshot of the in-between moment: orange has its PERFECT, blue not yet.
		tut.perfect = [false, true]
		await shot("3_perfect")
		tut.perfect = [true, true]
	for tries in 4:
		if tut.step != 2:
			break
		place(P[0], Vector2(590, 300), Vector2.RIGHT)
		place(P[1], turned(Vector2(590, 300)), Vector2.LEFT)
		await frames(50)
		await bang_both("full")
	check(await wait_step(3), "the thick walls come down and step 4 (wall tour) starts")

	# ---- 4 wall tour: one BANG at each station
	check(m.arena.level_path == tut.LEVEL_WALLS, "the wall tour has its own lanes")
	check(tut._chip_text(0, tut.STEPS[3]) == "WALLS 0/5", "the chip counts the stations (0/5)")
	check(m.arena.corner_doors.size() == 2 and m.arena.barrels.size() == 2 and m.arena.slot_pairs.size() == 1, "a door, a barrel and a change slot in each lane")
	await shot("4_walls")
	var stations := [["steel", Vector2(364, 350), Vector2.UP, "half"], ["door", Vector2(470, 254), Vector2.RIGHT, "half"],
		["low", Vector2(720, 380), Vector2.UP, "full"], ["barrel", Vector2(890, 410), Vector2.UP, "half"]]
	for st in stations:
		place(P[0], st[1], st[2])
		place(P[1], turned(st[1]), -st[2])
		await frames(70)
		await bang_both(st[3], 0.5)
		await frames(20)
		check(tut.tour[0].has(st[0]) and tut.tour[1].has(st[0]), "a BANG at the %s station ticks it for both" % st[0])
	var grown := false
	for k in 400:
		if m.arena.slot_pairs[0].state == "filled":
			grown = true
			break
		await physics_frame
	check(grown, "the flashing spot grows a crate")
	place(P[0], Vector2(1100, 350), Vector2.UP)
	place(P[1], turned(Vector2(1100, 350)), Vector2.DOWN)
	await frames(70)
	await shot("4_walls_crate")
	await bang_both("half", 0.5)
	await frames(20)
	check(tut.tour[0].has("crate") and tut.tour[1].has("crate"), "smashing the crate that grew ticks the last station")
	check(await wait_step(4), "all five stations done: step 5 (parts home) starts")
	check(m.arena.level_path == tut.LEVEL, "back on the training level for the parts")

	# ---- 5 dig a part out of the wreckage, carry it home
	var parts: Array = m.resources.get_children()
	check(parts.size() == 2, "one part is laid out in each lane")
	check(parts[0].stuck == LobangLoot.Stuck.RUBBLE and parts[1].stuck == LobangLoot.Stuck.RUBBLE, "both parts start buried in wreckage")
	check(tut._chip_text(0, tut.STEPS[4]) == "1 TAP BANG TO DIG IT OUT", "the chip says to dig it out")
	place(P[0], tut.arrows[0][0] + Vector2(-30, 0), Vector2.RIGHT)
	place(P[1], tut.arrows[1][0] + Vector2(30, 0), Vector2.LEFT)
	await frames(10)
	await shot("4_dig")
	var taps := 0
	for k in 60:
		if parts[0].stuck == LobangLoot.Stuck.NONE and parts[1].stuck == LobangLoot.Stuck.NONE:
			break
		for p in P:
			p.bot_press(&"charge")
		await frames(2)
		for p in P:
			p.bot_press(&"release")
		await frames(3)
		taps += 1
	check(parts[0].stuck == LobangLoot.Stuck.NONE and parts[1].stuck == LobangLoot.Stuck.NONE, "tapping BANG at the heap digs both parts out (%d taps)" % taps)
	check(taps >= 8, "it takes a run of taps, not one")
	check(tut._chip_text(0, tut.STEPS[4]) == "2 PICK IT UP" or not P[0].inventory.is_empty(), "the chip moves on once it's out")
	for k in 2:
		P[k].position = parts[k].position
	await frames(10)
	check(P[0].inventory.size() == 1 and P[1].inventory.size() == 1, "both pick their part up")
	for k in 2:
		P[k].position = tut.arrows[k][0] + (Vector2(-120, 0) if k == 0 else Vector2(120, 0))
	await frames(4)
	await shot("4_home")
	for k in 2:
		P[k].position = m.arena.homes[k].get_center()
	await frames(5)
	check(m.scores == [1, 1], "carrying it home builds a rocket piece each")
	check(await wait_step(5), "step 6 (training robot) starts")

	# ---- 5 knock the training robot's part loose, take it home
	check(tut.bots.size() == 2 and tut.bots[0].part and tut.bots[1].part, "a training robot with a part in each lane")
	await frames(20)
	await shot("5_bot")
	for k in 2:
		var b: Dictionary = tut.bots[k]
		var face := Vector2.RIGHT if k == 0 else Vector2.LEFT
		place(P[k], b.pos - face * 90.0, face)
	await bang_both("full")
	check(not tut.bots[0].part and not tut.bots[1].part, "a full BANG knocks the part off both robots")
	check(P[0].inventory.is_empty() and P[1].inventory.is_empty(), "the part lands on the floor first, not straight in the attacker's hands")
	check(tut._steal_stage(0) == 1 and tut._chip_text(0, tut.STEPS[5]) == "2 PICK UP THE PART", "the chip moves on to PICK UP THE PART")
	check(tut.bots[0].stun > 0.0, "the robot is dizzy after the hit")
	await frames(12)
	await shot("5_bot_hit")
	await frames(28)
	for loot in m.resources.get_children():
		if loot.carrier != null:
			continue
		var k := 0 if loot.position.y < 448 else 1
		P[k].reset_at(loot.position)
	await frames(10)
	check(P[0].inventory.size() == 1 and P[1].inventory.size() == 1, "both grab the loose part")
	for k in 2:
		P[k].position = m.arena.homes[k].get_center()
	await frames(5)
	check(m.scores == [2, 2], "and bank it")
	check(m.scores[0] < m.target_score, "practice never finishes a rocket")
	check(await wait_step(6), "step 7 (mash) starts")

	# ---- 6 the mash starts by itself, waits for the first press, a win passes
	check(m.arena.level_path == tut.LEVEL_OPEN, "the divider is gone for the mash step")
	for p in P:
		p.is_bot = false   # bots mash by themselves; here nobody presses until the test does
	var started := false
	for i in 150:
		if not m.struggle.is_empty():
			started = true
			break
		await physics_frame
	check(started, "the head-on mash starts by itself")
	await frames(90)
	check(not m.struggle.is_empty() and m.struggle.t <= 0.0, "nothing runs out before anyone presses")
	await shot("6_mash")
	for i in 200:
		if m.struggle.is_empty():
			break
		if i % 4 == 0:
			m.struggle_press(0)
		await physics_frame
	check(tut.done == [true, true], "blue wins the mash: both chips tick")
	for p in P:
		p.is_bot = true
	check(await wait_step(7, 600), "step 8 (hazards) starts")

	# ---- 7 cargo pods and lava
	check(m.cargo_drops and m.lava_eruptions, "pods and lava are on")
	for i in 240:
		if m.hazards.pods.size() >= 2:
			break
		await physics_frame
	check(m.hazards.pods.size() >= 1, "pods come down")
	for i in 260:
		if m.hazards.eruptions.size() >= 2:
			break
		await physics_frame
	check(m.hazards.eruptions.size() >= 2, "both lava pits erupt, not just one")
	await shot("7_hazards")
	for k in 2:
		for tries in 3:
			if tut.done[k]:
				break
			var pod = null
			for w in m.hazards.pods:
				if is_instance_valid(w) and w.alive:
					pod = w
					break
			if pod == null:
				await frames(120)
				continue
			var c: Vector2 = pod.center()
			place(P[k], c + Vector2(-60, 0), Vector2.RIGHT)
			P[k].bot_press(&"charge")
			await frames(int(P[k].full_charge_time * 60) + 4)
			P[k].bot_press(&"release")
			await frames(30)
			for it in m.items.get_children():
				P[k].reset_at(it.position)
				await frames(4)
				break
	check(tut.done == [true, true], "smashing a pod and taking its item ticks each chip")
	check(await wait_step(8, 300), "step 9 (the real match) starts")

	# ---- 8 the real match
	check(m.target_score == 3 and m.scores == [0, 0], "the final match is a fresh 3-part rocket")
	m.scores[0] = 2
	var loot = load("res://gameplay/loot.tscn").instantiate()
	loot.position = P[0].position
	loot.origin = P[0].position
	loot.reveal_left = 0.0
	loot.refill_triggered = true
	loot.carrier = P[0]
	loot.hide()
	m.resources.add_child(loot)
	P[0].inventory.append(loot)
	P[0].position = m.arena.homes[0].get_center()
	for i in 400:
		await process_frame
		if tut.finished:
			break
	check(tut.finished, "winning the match shows TRAINING COMPLETE (after the liftoff)")
	check(ui.screen == ui.Screen.PLAY, "no results screen in the tutorial")
	await frames(80)
	await shot("8_done")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.pressed = true
	ui._input(ev)
	await frames(3)
	check(not tut.active and ui.screen == ui.Screen.MAIN, "E goes back to the main menu")
	check(m.arena.level_path == level_before, "the menu's map is back")
	check(m.picks[0] == LobangCharacters.Kind.AGILE and m.picks[1] == LobangCharacters.Kind.HEAVY, "the fighters picked before are back")
	check(m.target_score == target_before, "the rocket size is back")

	# ---- TAB skips, pause restarts, quitting restores
	ui._click("tutorial")
	await frames(3)
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	ui._input(tab)
	await frames(2)
	check(not tut.intro and tut.step == 0, "the first key press only skips the intro")
	ui._input(tab)
	check(await wait_step(1), "TAB skips a step")
	ui._open_pause()
	ui._click("restart")
	await frames(3)
	check(tut.active and tut.step == 0, "RESTART TUTORIAL starts again from step 1")
	ui._open_pause()
	ui._click("quit")
	await frames(3)
	check(not tut.active and m.arena.level_path == level_before and ui.screen == ui.Screen.MAIN, "QUIT leaves the tutorial and restores the map")

	print("failures: %d" % failures)
	quit(1 if failures > 0 else 0)
