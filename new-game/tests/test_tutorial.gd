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
	create_timer(400.0).timeout.connect(func(): print("TIMEOUT"); quit(2))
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
	check(m.arena.level_path == tut.LEVEL_LESSON, "it plays in the open lessons room")
	check(P[0].kind == LobangCharacters.Kind.BALANCED and P[1].kind == LobangCharacters.Kind.BALANCED, "both play the balanced character")
	check(not m.cargo_drops and not m.lava_eruptions, "no pods or lava while learning the basics")

	# ---- lesson 1 (parts and how to win): watch, then do
	check(tut.demo_on and tut.demo_name == "parts", "lesson 1 opens with its demo")
	check(P[0].is_bot and P[1].is_bot, "nobody can move during a demo")
	await frames(90)
	check(m.camera.zoom.x > m.camera_fit()[0].x * 1.3, "the camera pushes in for the demo")
	await shot("1_parts_demo")
	var score0: int = m.scores[0]
	for k in 2400:
		if not tut.demo_on:
			break
		await physics_frame
	check(not tut.demo_on, "the demo ends by itself")
	check(m.scores[0] == score0 + 1, "in the demo blue carries the part home and the rocket grows")
	check(not P[0].is_bot and not P[1].is_bot, "the players get control back")
	check(tut.split != null and tut.views.size() == 2, "practice is split screen, a camera each")
	check(m.arena.level_path == tut.LEVEL_SPLIT, "practice room has a wall down the middle")
	var loose: Array = m.resources.get_children()
	check(loose.size() == 2, "a part in each player's half")
	check(tut._chip_text(0, tut.STEPS[0]) == "1 PICK IT UP", "the chip says to pick it up")
	for p in P:
		p.is_bot = true
		p.bot_move = Vector2.ZERO
	await frames(20)
	await shot("1_parts_practice")
	for k in 2:
		P[k].position = loose[k].position
	await frames(10)
	check(P[0].inventory.size() == 1 and P[1].inventory.size() == 1, "both pick their part up")
	check(tut._chip_text(0, tut.STEPS[0]) == "2 CARRY IT HOME", "then the chip says carry it home")
	for k in 2:
		P[k].position = m.arena.homes[k].get_center()
	await frames(5)
	check(tut.done == [true, true] or tut.step == 1, "a part home each passes the lesson")
	check(await wait_step(1), "lesson 2 (dig) starts")

	# ---- lesson 2 (parts stuck in the wreckage)
	check(tut.demo_on and tut.demo_name == "dig" and tut.split == null, "lesson 2 opens with its demo, one screen again")
	check(m.arena.level_path == tut.LEVEL_LESSON, "demos play in the open room")
	score0 = m.scores[0]
	var dug := false
	for k in 2400:
		if not tut.demo_on:
			break
		if tut.demo_part != null and is_instance_valid(tut.demo_part) and tut.demo_part.stuck == LobangLoot.Stuck.NONE:
			dug = true
		await physics_frame
	check(dug, "in the demo blue taps the part out of the heap")
	check(m.scores[0] == score0 + 1, "and carries it home")
	var parts: Array = m.resources.get_children()
	check(parts.size() == 2 and parts[0].stuck == LobangLoot.Stuck.RUBBLE and parts[1].stuck == LobangLoot.Stuck.RUBBLE, "practice: a buried part in each half")
	check(tut._chip_text(0, tut.STEPS[1]) == "1 TAP BANG TO DIG IT OUT", "the chip says to dig it out")
	for p in P:
		p.is_bot = true
		p.bot_move = Vector2.ZERO
	place(P[0], parts[0].position + Vector2(30, 0), Vector2.LEFT)
	place(P[1], parts[1].position + Vector2(-30, 0), Vector2.RIGHT)
	await frames(10)
	await shot("2_dig")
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
	for k in 2:
		P[k].position = parts[k].position
	await frames(10)
	check(P[0].inventory.size() == 1 and P[1].inventory.size() == 1, "both pick their part up")
	for k in 2:
		P[k].position = m.arena.homes[k].get_center()
	await frames(5)
	check(await wait_step(2), "carrying it home passes; lesson 3 (BANG) starts")

	# ---- lesson 3 (BANG): the demo, TAB skips it, then each hits their dummy
	check(tut.demo_on and tut.demo_name == "bang", "lesson 3 opens with its demo")
	await frames(240)
	await shot("3_bang_demo")
	tut.skip()
	await frames(2)
	check(not tut.demo_on and tut.step == 2, "skipping the demo goes straight to the practice")
	check(tut.bots.size() == 2 and tut.bots[0].get("dummy", false), "a training dummy in each half")
	for p in P:
		p.is_bot = true
	var spots := [P[0].position, P[1].position]
	for mode in ["tap", "full", "perfect"]:
		for k in 2:
			place(P[k], spots[k], Vector2.RIGHT if k == 0 else Vector2.LEFT)
		await frames(60)
		await bang_both(mode)
		check(tut.tiers[0].has(mode.to_upper()) and tut.tiers[1].has(mode.to_upper()), "a %s on the dummy counts for both" % mode.to_upper())
	await shot("3_bang_practice")
	check(await wait_step(3), "tap, full and PERFECT done: the wall tour starts")

	# ---- lesson 4 (walls): the demo (each character on glass and the thick wall), then one BANG at each station
	check(tut.demo_on and tut.demo_name == "walls" and m.arena.level_path == tut.LEVEL_WALLS, "lesson 4 opens with its demo on the walls ground")
	var kinds := {}
	var barrel_went := false
	for k in 6000:
		if not tut.demo_on:
			break
		kinds[P[0].kind] = true
		if m.arena.barrels.size() < 2:
			barrel_went = true
		if k == 300:
			await shot("4_walls_demo")
		await physics_frame
	check(not tut.demo_on, "the walls demo ends by itself")
	check(kinds.has(LobangCharacters.Kind.AGILE) and kinds.has(LobangCharacters.Kind.HEAVY), "the demo shows ZIP and the robot on the walls too")
	check(barrel_went, "the demo sets the barrel off")
	check(P[0].kind == LobangCharacters.Kind.BALANCED and P[1].kind == LobangCharacters.Kind.BALANCED, "back to the balanced character for practice")
	check(tut.split != null, "wall practice is split screen")
	check(tut._chip_text(0, tut.STEPS[3]) == "WALLS 0/7", "the chip counts the stations (0/7)")
	check(m.arena.corner_doors.size() == 2 and m.arena.barrels.size() == 2, "a door and a barrel in each lane")
	for p in P:
		p.is_bot = true
		p.bot_move = Vector2.ZERO
	await shot("4_walls")
	var stations := [["glass", ["tap"]], ["thick", ["full", "tap"]], ["steel", ["half"]], ["door", ["half"]],
		["low", ["full"]], ["barrel", ["half"]]]
	for st in stations:
		var stand: Array = tut.TOUR_STAND[st[0]]
		for mode in st[1]:
			place(P[0], stand[0], stand[1])
			place(P[1], turned(stand[0]), -stand[1])
			await frames(70)
			await bang_both(mode, 1.0 if mode == "full" else 0.5)
		await frames(20)
		check(tut.tour[0].has(st[0]) and tut.tour[1].has(st[0]), "a BANG at the %s station ticks it for both" % st[0])
	var dropped := false
	for k in 600:
		var c0 = tut.tour_crate[0]
		var c1 = tut.tour_crate[1]
		if c0 != null and is_instance_valid(c0) and c0.alive and c1 != null and is_instance_valid(c1) and c1.alive:
			dropped = true
			break
		await physics_frame
	check(dropped, "an airdrop crate comes down in each lane")
	var cstand: Array = tut.TOUR_STAND["crate"]
	place(P[0], cstand[0], cstand[1])
	place(P[1], turned(cstand[0]), -cstand[1])
	await frames(70)
	await shot("4_walls_crate")
	await bang_both("half", 0.5)
	await frames(20)
	check(tut.tour[0].has("crate") and tut.tour[1].has("crate"), "smashing the airdrop crate ticks the last station")
	check(await wait_step(4), "all seven stations done: lesson 5 (the crews) starts")

	# ---- lesson 5 (the three crews): the demo, then BANG once as each on the pads
	check(tut.demo_on and tut.demo_name == "crews", "lesson 5 opens with its demo")
	var seen := {}
	var robot_drops_one := false
	for k in 6000:
		if not tut.demo_on:
			break
		seen[P[0].kind] = true
		if tut.demo_i == tut.demo_beats.size() - 1 and P[0].inventory.size() == 1:
			robot_drops_one = true
		if k == 200:
			await shot("5_crews_demo")
		await physics_frame
	check(seen.size() == 3, "the demo shows all three crews")
	check(robot_drops_one, "a tap knocks only one of the robot's two parts off")
	check(tut.split != null and tut.pads.size() == 6, "practice: split screen, three pads each")
	check(P[0].kind == LobangCharacters.Kind.BALANCED, "practice starts as PUFF")
	for p in P:
		p.is_bot = true
		p.bot_move = Vector2.ZERO
	for c in 3:
		for k in 2:
			var pad: Vector2 = tut.pads[k * 3 + c][0]
			place(P[k], pad, Vector2.RIGHT if k == 0 else Vector2.LEFT)
		await frames(6)
		check(P[0].kind == tut.CREW_PADS[c][0] and P[1].kind == tut.CREW_PADS[c][0], "standing on the %s pad makes you %s" % [tut.CREW_PADS[c][1], tut.CREW_PADS[c][1]])
		await bang_both("tap")
	await shot("5_crews_practice")
	check(await wait_step(5), "a BANG as each crew: the training robot step starts")
	check(P[0].kind == LobangCharacters.Kind.BALANCED and P[1].kind == LobangCharacters.Kind.BALANCED, "everyone is PUFF again after the lesson")

	# ---- 5 knock the training robot's part loose, take it home
	check(tut.bots.size() == 2 and tut.bots[0].part and tut.bots[1].part, "a training robot with a part in each lane")
	m.scores.assign([0, 0])   # practice keeps every rocket short of the target; start this check from zero
	var banked0: Array = m.scores.duplicate()
	await frames(20)
	await shot("5_bot")
	for k in 2:
		var b: Dictionary = tut.bots[k]
		var face := Vector2.RIGHT if k == 0 else Vector2.LEFT
		place(P[k], b.pos - face * 90.0, face)
	await bang_both("full")
	check(not tut.bots[0].part and not tut.bots[1].part, "a full BANG knocks the part off both robots")
	check(P[0].inventory.is_empty() and P[1].inventory.is_empty(), "the part lands on the floor first, not straight in the attacker's hands")
	check(tut._steal_stage(0) == 1 and tut._chip_text(0, tut.STEPS[6]) == "2 PICK UP THE PART", "the chip moves on to PICK UP THE PART")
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
	check(m.scores[0] == banked0[0] + 1 and m.scores[1] == banked0[1] + 1, "and bank it")
	check(m.scores[0] < m.target_score, "practice never finishes a rocket")
	check(await wait_step(6), "the mash step starts")

	# ---- 6 the showdown demo (user 12-11: a western standoff): a head-on clash blue wins, then an edge graze orange dodges
	check(tut.demo_on and tut.demo_name == "showdown", "lesson 7 opens with the showdown demo")
	var mashes: Array = []
	var saw_close := false
	var on_end := func(a: LobangPlayer, _b: LobangPlayer, won: bool): mashes.append([m.struggle_last.get("clash", false), a.player_number, won])
	m.struggle_ended.connect(on_end)
	for i in 60 * 30:
		await physics_frame
		if tut.demo_on and tut._cam_zoom > 4.0:
			saw_close = true
		if not tut.demo_on:
			break
	m.struggle_ended.disconnect(on_end)
	check(saw_close, "the standoff cuts to close-ups")
	check(mashes.size() == 2, "the demo shows two mashes (%d)" % mashes.size())
	if mashes.size() == 2:
		check(mashes[0][0] and ((mashes[0][1] == 1) == mashes[0][2]), "first: a head-on clash, and blue wins it")
		check(not mashes[1][0] and mashes[1][1] == 1 and not mashes[1][2], "then: blue grazes orange with the edge, orange mashes free")
	check(not tut.demo_on and tut.step == 6 and tut.done == [false, false], "the demo ends by itself and ticks nothing")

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
	check(await wait_step(7, 600), "the hazards step starts")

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
			# Come at the pod from a side with open floor: a pod can land against a wall (it did on the left, 12-12),
			# and a player placed inside that wall is pushed out away from the pod.
			for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				place(P[k], c + side * 60.0, -side)
				await frames(3)
				if P[k].position.distance_to(c + side * 60.0) < 4.0:
					break
			P[k].bot_press(&"charge")
			await frames(int(P[k].full_charge_time * 60) + 4)
			P[k].bot_press(&"release")
			await frames(30)
			for it in m.items.get_children():
				P[k].reset_at(it.position)
				await frames(4)
				break
	check(tut.done == [true, true], "smashing a pod and taking its item ticks each chip")
	check(await wait_step(8, 300), "the real match starts")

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
	await frames(2)
	check(not tut.demo_on and tut.step == 0, "TAB skips the demo")
	ui._input(tab)
	check(await wait_step(1), "TAB again skips the step")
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
