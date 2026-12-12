extends SceneTree
# Scene 3 "four corners" (grown out of scene 2, "back to back"), in the real game: layout, gold corners, moats and bridges, swing doors, yard fence,
# back alley and its gold belts, back wall, axis wall stubs, item crates and the crate slot, barrels, timed walks. Picks its own map (LEVEL below). Needs paths7.json at res://tests/paths7.json.
var m
const K := LobangCharacters.Kind
var fails := 0
func check(ok: bool, text: String) -> void:
	print(("ok   " if ok else "FAIL ") + text)
	if not ok:
		fails += 1
func press(action: String, on: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	Input.parse_input_event(ev)
func frames(n: int) -> void:
	for i in range(n):
		await physics_frame
func release_all() -> void:
	for a in ["p1_left", "p1_right", "p1_up", "p1_down", "p1_bang", "p2_left", "p2_right", "p2_up", "p2_down", "p2_bang"]:
		press(a, false)
func fresh(kind: int, other := K.BALANCED) -> void:
	release_all()
	await frames(2)
	m.picks[0] = kind
	m.picks[1] = other
	m.start_match()
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.free()
	m.issued = m.total_gold
	m.refill_requests = 0
	await frames(2)
	m.players[1].position = Vector2(1350, 670)
func wall_with(rect: Rect2):
	for w in m.arena.walls:
		for p in w.pieces:
			if p.is_equal_approx(rect):
				return w
	return null
func put(p, at: Vector2) -> void:
	p.position = at
	p.velocity = Vector2.ZERO
func tap(dir_key: String) -> void:
	press(dir_key, true)
	await frames(3)
	press("p1_bang", true)
	await frames(2)
	press("p1_bang", false)
	press(dir_key, false)
	await frames(26)      # the blast lands about 17 frames after the key is let go
func hold_bang(dir_key: String, seconds: float) -> void:
	press(dir_key, true)
	await frames(3)
	press(dir_key, false)
	press("p1_bang", true)
	await frames(int(seconds * 60.0))
	press("p1_bang", false)
	await frames(14)
func keys_toward(d: Vector2) -> void:
	press("p1_left", d.x < -2.5)
	press("p1_right", d.x > 2.5)
	press("p1_up", d.y < -2.5)
	press("p1_down", d.y > 2.5)
## Walk player 1 along the points with the keyboard. Returns frames used, whether it arrived, and whether it fell in a pit.
func follow(pts: Array, limit := 900) -> Dictionary:
	var p = m.players[0]
	var i := 0
	var n := 0
	var fell := false
	var far: bool = p.position.distance_to(m.spawns[0]) > 120.0
	while i < pts.size() and n < limit:
		var d: Vector2 = pts[i] - p.position
		if d.length() < 6.0:
			i += 1
			continue
		keys_toward(d)
		await physics_frame
		n += 1
		if p.position.distance_to(m.spawns[0]) > 120.0:
			far = true
		elif far and p.position.distance_to(m.spawns[0]) < 4.0:
			fell = true
			break
	release_all()
	return {"frames": n, "done": i >= pts.size(), "fell": fell}
func route(key: String, step := 3) -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/paths7.json"))
	var out: Array = []
	var raw: Array = data[key][1]
	for i in range(0, raw.size(), step):
		out.append(Vector2(raw[i][0], raw[i][1]))
	out.append(Vector2(raw[-1][0], raw[-1][1]))
	return out
func straight(label: String, kind: int, start: Vector2, key: String, goal: float, vertical := false) -> Dictionary:
	await fresh(kind)
	var p = m.players[0]
	put(p, start)
	press(key, true)
	var n := 0
	var fell := false
	var sign := -1.0 if key in ["p1_left", "p1_up"] else 1.0
	while n < 300:
		var c: float = p.position.y if vertical else p.position.x
		if (c - goal) * sign >= 0.0:
			break
		await physics_frame
		n += 1
		if p.position.distance_to(m.spawns[0]) < 4.0 and start.distance_to(m.spawns[0]) > 60.0:
			fell = true
			break
	release_all()
	var d: float = absf((start.y if vertical else start.x) - goal)
	print("     ", label, ": ", n, " frames for ", d, " px = ", snappedf(d / maxf(n / 60.0, 0.01), 1), " px/s, fell: ", fell, ", ended at ", p.position.round())
	return {"frames": n, "fell": fell, "at": p.position}
const LEVEL := "res://levels/level_3_four_corners.gd"
func walk(kind: int, start: Vector2, key: String, n: int) -> Dictionary:
	await fresh(kind)
	var p = m.players[0]
	put(p, start)
	press(key, true)
	await frames(n)
	release_all()
	var home: bool = p.position.distance_to(m.spawns[0]) < 4.0 and start.distance_to(m.spawns[0]) > 60.0
	return {"at": p.position, "fell": home}
func _initialize() -> void:
	m = load("res://main.tscn").instantiate()
	m.cargo_drops = false  # v3.5: this test checks the level as built (its fixed crates, no lava bursts)
	m.lava_eruptions = false
	root.add_child(m)
	await frames(3)
	m.arena.level_path = LEVEL
	m.arena.build()
	m._on_level_built()
	await frames(2)
	var a = m.arena
	print("level: ", a.level_name, "  floor ", a.floor_rect, "  walls ", a.walls.size(), "  pits ", a.pits.size(), "  barrels ", a.barrels.size())
	# ---------- layout ----------
	check(a.floor_rect.is_equal_approx(Rect2(152, 168, 1232, 560)), "floor is 1232 x 560, so the camera shows it at 1:1")
	check(m.spawns[0].is_equal_approx(Vector2(768, 398)) and m.spawns[1].is_equal_approx(Vector2(768, 498)), "both players start in the middle: %s %s" % [m.spawns[0], m.spawns[1]])
	print("     pits ", a.pits.size(), " strips ", a.strips.size(), " barrels ", a.barrels.size(), " doors ", a.corner_doors.size(), " low walls ", a.low_rects().size(), " zones ", a.spawn_zones.size())
	check(a.pits.size() == 20 and a.strips.size() == 2 and a.barrels.size() == 4 and a.corner_doors.size() == 6 and a.low_rects().size() == 12 and a.spawn_zones.size() == 4, "20 pit rects, 2 strips, 4 barrels, 6 swing doors, 12 low walls, 4 gold zones")
	check(a.spawn_zones[0].is_equal_approx(Rect2(172, 188, 128, 112)) and a.spawn_zones[1].is_equal_approx(Rect2(1236, 188, 128, 112)) and a.spawn_zones[2].is_equal_approx(Rect2(1236, 596, 128, 112)) and a.spawn_zones[3].is_equal_approx(Rect2(172, 596, 128, 112)), "gold zones are the four corners: NW, NE, SE, SW")
	check(a.strip_dir_at(Vector2(700, 204)) == Vector2(1, 0) and a.strip_dir_at(Vector2(836, 692)) == Vector2(-1, 0), "north express lane pushes east, south express lane pushes west")
	check(a.pit_at(Vector2(344, 300)) and a.pit_at(Vector2(280, 344)) and a.pit_at(Vector2(168, 344)) and a.pit_at(Vector2(344, 596)) and a.pit_at(Vector2(280, 552)), "NW and SW moats are pits")
	check(not a.pit_at(Vector2(344, 200)) and not a.pit_at(Vector2(216, 344)) and not a.pit_at(Vector2(344, 696)) and not a.pit_at(Vector2(216, 552)), "their four bridges are floor")
	check(a.pit_at(Vector2(1192, 596)) and not a.pit_at(Vector2(1192, 696)) and a.pit_at(Vector2(1256, 552)), "east vaults are the west ones turned half a circle")
	check(not a.pit_at(Vector2(364, 364)) and not a.pit_at(Vector2(236, 244)) and not a.pit_at(Vector2(260, 448)), "moat corner is cut; island and depot are floor")
	# ---------- gold order ----------
	var seen := {0: 0, 1: 0, 2: 0, 3: 0}
	var all_in := 0
	for round_index in range(24):
		m.picks[0] = K.BALANCED
		m.picks[1] = K.BALANCED
		m.start_match()
		await frames(2)
		var inside := 0
		var split := 0
		for loot in m.resources.get_children():
			if a.spawn_zones[m.opening_zone].grow(1).has_point(loot.position):
				inside += 1
			elif a.spawn_zones[m.opening_zone_2].grow(1).has_point(loot.position):
				split += 1
		if inside == 2 and split == 1 and m.opening_zone_2 != m.opening_zone:
			all_in += 1
		seen[m.opening_zone] += 1
	check(all_in == 24 and seen[0] > 0 and seen[1] > 0 and seen[2] > 0 and seen[3] > 0, "opening gold: 2 pieces in one corner and 1 in another, and every corner comes up (%s of 24)" % [seen])
	# The refill corner is not fixed (the person, 12-08): never the corner the piece came from, and not always the same one.
	var offsets := {1: 0, 2: 0, 3: 0}
	var wrong := 0
	for trial in range(16):
		m.picks[0] = K.BALANCED
		m.picks[1] = K.BALANCED
		m.start_match()
		await frames(2)
		var from_zone: int = m.opening_zone
		var first = m.resources.get_child(0)
		var old_gold: Array = m.resources.get_children()
		first.position = Vector2(430, 300)
		await frames(90)
		var found := -1
		var count := 0
		for z in range(4):
			if z == from_zone:
				continue
			for loot in m.resources.get_children():
				if loot not in old_gold and a.spawn_zones[z].grow(1).has_point(loot.position):
					found = z
					count += 1
		if count != 1:
			wrong += 1
		else:
			offsets[(found - from_zone + 4) % 4] += 1
	check(wrong == 0, "taking a piece away makes one refill appear in another corner (16 tries, %d wrong)" % wrong)
	check([offsets[1], offsets[2], offsets[3]].count(0) <= 1, "and which corner is not fixed: next clockwise %d, opposite %d, next anticlockwise %d" % [offsets[1], offsets[2], offsets[3]])
	# ---------- moat, bridges, vault door ----------
	var w1 = await walk(K.HEAVY, Vector2(240, 200), "p1_right", 70)
	check(not w1.fell and w1.at.x > 400.0, "big leaves the NW vault by the east bridge (open at the start), at %s" % w1.at.round())
	var w2 = await walk(K.BALANCED, Vector2(240, 290), "p1_right", 50)
	check(w2.fell, "walking off the island anywhere else drops you in the moat")
	var w3 = await walk(K.BALANCED, Vector2(216, 250), "p1_down", 60)
	check(not w3.fell and w3.at.y < 336.0, "the south bridge is shut at the start (stopped at %s)" % w3.at.round())
	await fresh(K.AGILE)
	var door = a.corner_doors[0]
	check(int(door.index) == 1, "NW vault door starts on the south bridge")
	put(m.players[0], Vector2(216, 286))
	await tap("p1_down")
	check(int(door.index) == 0, "a tap (even from the small one) swings it to the east bridge")
	put(m.players[0], Vector2(216, 250))
	press("p1_down", true)
	await frames(60)
	release_all()
	check(m.players[0].position.y > 400.0, "now the south bridge is open, into the depot (at %s)" % m.players[0].position.round())
	put(m.players[0], Vector2(240, 200))
	press("p1_right", true)
	await frames(50)
	release_all()
	check(m.players[0].position.x < 336.0, "and the east bridge is shut (stopped at %s)" % m.players[0].position.round())
	# ---------- front yard ----------
	var y1 = await walk(K.BALANCED, Vector2(560, 400), "p1_up", 40)
	check(y1.at.y > 344.0, "the yard fence stops people going north (stopped at %s)" % y1.at.round())
	var y2 = await walk(K.HEAVY, Vector2(600, 420), "p1_left", 70)
	check(y2.at.x < 440.0 and not y2.fell, "big walks out of the yard gate (at %s)" % y2.at.round())
	var y3 = await walk(K.AGILE, Vector2(560, 380), "p1_left", 40)
	check(y3.at.x > 488.0, "the fence beside the gate stops the small one too (stopped at %s)" % y3.at.round())
	# ---------- back alley ----------
	var r1 = await straight("middle, north express lane east", K.BALANCED, Vector2(420, 204), "p1_right", 720.0)
	var r2 = await straight("middle, north express lane west", K.BALANCED, Vector2(720, 204), "p1_left", 420.0)
	check(not r1.fell and r1.frames < r2.frames - 15, "the north express lane pushes east (%d frames east, %d west)" % [r1.frames, r2.frames])
	var l1 = await walk(K.BALANCED, Vector2(660, 300), "p1_right", 60)
	check(l1.at.x < 760.0, "alley door starts across the inner lane (stopped at %s)" % l1.at.round())
	var l2 = await walk(K.HEAVY, Vector2(660, 204), "p1_right", 80)
	check(l2.at.x > 800.0, "the express lane is open at the start (at %s)" % l2.at.round())
	var l3 = await walk(K.AGILE, Vector2(700, 300), "p1_up", 40)
	check(l3.at.y > 260.0, "the low divider keeps the two lanes apart (stopped at %s)" % l3.at.round())
	await fresh(K.AGILE)
	var adoor = a.corner_doors[2]
	put(m.players[0], Vector2(700, 204))
	press("p1_right", true)
	# 12-09 straight-line BANG: from straight above, the door's own hinge post hides it, so the runner has to be a
	# little past the hinge (x about 786-796 for Agile, the belt adds ~6 px before the tap lands) to reach the door's
	# open side with a tap down. Run until x 779 instead of a fixed 16 frames (running speed varies between runs).
	for i in range(40):
		if m.players[0].position.x >= 779.0:
			break
		await frames(1)
	release_all()
	var from_at: Vector2 = m.players[0].position
	await tap("p1_down")
	print("     small ran past the alley door and tapped toward the inner lane from ", from_at.round(), ": door index ", int(adoor.index), ", stun ", m.players[0].stun_left, ", now at ", m.players[0].position.round())
	check(int(adoor.index) == 0 and m.players[0].position.x > 785.0, "running past and tapping toward the inner lane swings the alley door across the express lane, behind the runner")
	put(m.players[0], Vector2(660, 204))
	press("p1_right", true)
	await frames(50)
	release_all()
	check(m.players[0].position.x < 760.0, "now the express lane is shut for the one behind (stopped at %s)" % m.players[0].position.round())
	# ---------- the express lanes are belts: they carry loose gold (the person chose this on the card, 12-08) ----------
	check(a.belt_dir_at(Vector2(700, 204)) == Vector2(1, 0) and a.belt_dir_at(Vector2(836, 692)) == Vector2(-1, 0) and a.belt_dir_at(Vector2(700, 300)) == Vector2.ZERO, "both express lanes are belts, the inner lane is not")
	release_all()
	await frames(2)
	m.picks[0] = K.BALANCED
	m.picks[1] = K.BALANCED
	m.start_match()
	await frames(100)
	var gold = m.resources.get_child(0)
	gold.position = Vector2(420, 204)
	gold.velocity = Vector2.ZERO
	await frames(60)
	var drift: float = gold.position.x - 420.0
	check(absf(drift - m.belt_speed) < 12.0, "a piece dropped on the north belt drifts east at belt speed (%d px in 1 s)" % int(drift))
	await frames(330)
	check(gold.carrier == null and gold.position.x >= 1150.0 and gold.position.x < 1168.0 and absf(gold.position.y - 204.0) < 2.0, "and comes to rest at the far end, at the foot of the NE vault's bridge (at %s)" % gold.position.round())
	var gold2 = m.resources.get_child(1)
	gold2.position = Vector2(1116, 692)
	gold2.velocity = Vector2.ZERO
	await frames(60)
	check(absf(1116.0 - gold2.position.x - m.belt_speed) < 12.0, "the south belt carries a piece west (%d px in 1 s)" % int(1116.0 - gold2.position.x))
	# the alley door, swung across the express lane, holds the gold back
	await fresh(K.AGILE)
	put(m.players[0], Vector2(700, 204))
	press("p1_right", true)
	# 12-09 straight-line BANG: from straight above, the door's own hinge post hides it, so the runner has to be a
	# little past the hinge (x about 786-796 for Agile, the belt adds ~6 px before the tap lands) to reach the door's
	# open side with a tap down. Run until x 779 instead of a fixed 16 frames (running speed varies between runs).
	for i in range(40):
		if m.players[0].position.x >= 779.0:
			break
		await frames(1)
	release_all()
	await tap("p1_down")
	check(int(a.corner_doors[2].index) == 0, "the alley door is swung across the express lane")
	release_all()
	await frames(2)
	var keep_door: int = int(a.corner_doors[2].index)
	var caught := false
	m.issued = 0
	m.refill_requests = 0
	if m._spawn_gold(0):
		var gold3 = m.resources.get_child(m.resources.get_child_count() - 1)
		await frames(70)
		gold3.position = Vector2(600, 204)
		gold3.velocity = Vector2.ZERO
		put(m.players[0], Vector2(700, 300))
		await frames(200)
		caught = int(a.corner_doors[2].index) == keep_door and gold3.carrier == null and gold3.position.x > 700.0 and gold3.position.x <= 751.0
		print("     piece behind the alley door at ", gold3.position.round())
	check(caught, "and a piece riding the belt stops in front of it")
	# the big one, empty-handed, runs a piece down on the belt
	release_all()
	await frames(2)
	m.picks[0] = K.HEAVY
	m.picks[1] = K.BALANCED
	m.start_match()
	await frames(100)
	var gold4 = m.resources.get_child(0)
	gold4.position = Vector2(540, 204)
	gold4.velocity = Vector2.ZERO
	put(m.players[0], Vector2(420, 204))
	press("p1_right", true)
	var chase := 0
	while m.players[0].inventory.is_empty() and chase < 240:
		await physics_frame
		chase += 1
	release_all()
	check(not m.players[0].inventory.is_empty() and chase < 120, "big, empty-handed, catches a piece that rides the belt 120 px ahead of it (%.2f s, at x %d)" % [chase / 60.0, int(m.players[0].position.x)])
	# ---------- back wall ----------
	for kind in [K.AGILE, K.BALANCED, K.HEAVY]:
		await fresh(kind)
		var hw = wall_with(Rect2(648, 336, 72, 24))
		var p = m.players[0]
		var taps := 0
		while hw.alive and taps < 4:
			put(p, Vector2(684, 388))
			await tap("p1_up")
			taps += 1
			await frames(60)
		if kind == K.AGILE:
			check(hw.alive, "small cannot open the back wall")
		elif kind == K.BALANCED:
			check(not hw.alive and taps == 3, "middle opens the back wall in 3 taps (%d)" % taps)
		else:
			check(not hw.alive and taps == 3, "big opens the back wall in 3 taps, one layer a tap (user 12-12) (%d)" % taps)
			put(p, Vector2(684, 388))
			press("p1_up", true)
			await frames(40)
			release_all()
			check(p.position.y < 330.0, "and walks out into the alley's inner lane (at %s)" % p.position.round())
	# ---------- side doors ----------
	var s1 = await straight("small walks west out of its home through the slit", K.AGILE, Vector2(768, 388), "p1_left", 600.0)
	check(not s1.fell and s1.at.x <= 601.0, "small fits through the slit in the side wall")
	await fresh(K.BALANCED)
	var kw = wall_with(Rect2(624, 400, 24, 48))
	put(m.players[0], Vector2(676, 418))
	await tap("p1_left")
	check(not kw.alive, "middle breaks the brick side wall with one tap")
	# ---------- axis wall stubs (the person, 12-08: not unbreakable) ----------
	var spine = wall_with(Rect2(648, 436, 120, 24))
	check(spine != null and not spine.breakable() and wall_with(Rect2(768, 436, 120, 24)) != null, "the axis wall between the two homes is still steel")
	check(wall_with(Rect2(592, 436, 32, 24)) != null and wall_with(Rect2(912, 436, 32, 24)) != null and wall_with(Rect2(592, 436, 32, 24)).breakable(), "its two stubs out in the yards are breakable walls")
	var side = wall_with(Rect2(624, 400, 24, 48))
	check(side != null and side.breakable() and wall_with(Rect2(624, 448, 24, 48)) != null, "and the squares where the side walls meet it are part of the brick side walls")
	var st0 = await walk(K.BALANCED, Vector2(600, 408), "p1_down", 40)
	check(st0.at.y < 436.0, "a stub still parts the two halves of the yard (stopped at %s)" % st0.at.round())
	for kind in [K.AGILE, K.BALANCED, K.HEAVY]:
		await fresh(kind)
		var stub = wall_with(Rect2(592, 436, 32, 24))
		var p = m.players[0]
		var taps := 0
		while stub.alive and taps < 4:
			put(p, Vector2(600, 408))
			await tap("p1_down")
			taps += 1
			await frames(60)
		if kind == K.AGILE:
			check(stub.alive, "small cannot break a stub")
		elif kind == K.BALANCED:
			check(not stub.alive and taps == 3, "middle breaks a stub in 3 taps (%d)" % taps)
		else:
			check(not stub.alive and taps == 3, "big breaks a stub in 3 taps (%d)" % taps)
			put(p, Vector2(600, 408))
			press("p1_down", true)
			await frames(50)
			release_all()
			check(p.position.y > 470.0, "and walks straight across to the other home's side of the yard (at %s)" % p.position.round())
	# ---------- gold resting on a low wall is within reach, even for the big one ----------
	var low_ok := true
	for rect in a.low_rects():
		if minf(rect.size.x, rect.size.y) > 8.0:
			low_ok = false
	check(low_ok, "every low wall is 8 thick or less")
	for spot in [[Vector2(560, 340), Vector2(560, 290), "p1_down", "the yard fence, from outside"], [Vector2(560, 340), Vector2(560, 400), "p1_up", "the yard fence, from the yard"], [Vector2(700, 256), Vector2(700, 300), "p1_up", "the alley divider"], [Vector2(484, 340), Vector2(440, 300), "p1_right", "the corner of the yard fence"]]:
		release_all()
		await frames(2)
		m.picks[0] = K.HEAVY
		m.picks[1] = K.BALANCED
		m.start_match()
		await frames(100)
		var piece = m.resources.get_child(0)
		piece.position = spot[0]
		piece.velocity = Vector2.ZERO
		put(m.players[0], spot[1])
		press(spot[2], true)
		if spot[3].begins_with("the corner"):
			press("p1_down", true)
		await frames(40)
		release_all()
		check(m.players[0].inventory.size() == 1, "big picks up a piece lying on %s (%d carried, big at %s)" % [spot[3], m.players[0].inventory.size(), m.players[0].position.round()])
	# ---------- item crates ----------
	await fresh(K.AGILE)
	var crate = wall_with(Rect2(304, 434, 28, 28))
	check(crate != null and wall_with(Rect2(276, 392, 28, 28)) != null and wall_with(Rect2(1204, 434, 28, 28)) != null, "three crates at each depot")
	put(m.players[0], Vector2(380, 448))
	await tap("p1_left")
	check(not crate.alive, "the small one can break a depot crate")
	await frames(4)
	check(m.items.get_child_count() == 1, "and the broken crate drops one item (%d on the floor)" % m.items.get_child_count())
	# The depot change slot always grows a crate; the plaza one grows anything.
	var depot_pair = null
	var free_pairs := 0
	for pair in a.slot_pairs:
		if pair.only == "crate" and pair.points.has(Vector2(208, 448)) and pair.points.has(Vector2(1328, 448)):
			depot_pair = pair
		elif pair.only == "":
			free_pairs += 1
	check(a.slot_pairs.size() == 2 and depot_pair != null and free_pairs == 1, "two change-slot pairs: the depot pair is crate-only, the plaza pair is free")
	await fresh(K.BALANCED)
	depot_pair = null
	for pair in a.slot_pairs:
		if pair.only == "crate":
			depot_pair = pair
	var waited := 0
	while depot_pair.state != "filled" and waited < 1800:
		await frames(30)
		waited += 30
	var grown = wall_with(a.slot_rect(Vector2(208, 448), "crate"))
	var grown_twin = wall_with(a.slot_rect(Vector2(1328, 448), "crate"))
	check(depot_pair.state == "filled" and grown != null and grown_twin != null and grown.kind == LobangWall.Kind.CRATE, "the depot slot grows a crate at both depots (after %.1f s)" % (waited / 60.0))
	# ---------- barrels ----------
	await fresh(K.BALANCED)
	var hw2 = wall_with(Rect2(648, 336, 72, 24))
	kw = wall_with(Rect2(624, 400, 24, 48))
	door = a.corner_doors[0]
	var before: int = int(door.index)
	put(m.players[0], Vector2(344, 200))
	put(m.players[1], Vector2(236, 260))
	m._trigger_barrels(m._round(Vector2(404, 292), 10.0))
	await frames(1)
	check(not a.barrels.has(Vector2(404, 292)) and hw2.alive and kw.alive, "the NW barrel goes off and breaks no home wall")
	check(m.players[0].stun_left > 0.0 and m.players[1].stun_left == 0.0, "it catches someone on the east bridge, not someone inside the vault")
	print("     NW barrel and the vault door: index before ", before, ", after ", int(door.index))
	# ---------- timed walks, keyboard only ----------
	var res := {}
	for item in [["small blue NW", K.AGILE, 0, 0], ["small orange NW", K.AGILE, 0, 1], ["small blue SW", K.AGILE, 0, 0], ["middle blue NW", K.BALANCED, 1, 0], ["big blue NW", K.HEAVY, 1, 0], ["big blue SE", K.HEAVY, 2, 0]]:
		await fresh(item[1])
		var pts := route(item[0])
		var extra := 0
		if item[3] == 1:
			# walk orange's route with player 1's body: start from orange's spawn
			put(m.players[0], m.spawns[1])
		if item[2] > 0:
			var key: String = "p1_left" if item[2] == 1 else "p1_right"
			press(key, true)
			await frames(10)
			press("p1_bang", true)
			await frames(2)
			press("p1_bang", false)
			extra = 12
			pts = pts.filter(func(q): return q.x < 690.0) if item[2] == 1 else pts.filter(func(q): return q.x > 846.0)
		var r = await follow(pts)
		var secs: float = (r.frames + extra) / 60.0
		res[item[0]] = secs
		check(r.done and not r.fell, "%s: arrives in %.2f s" % [item[0], secs])
	check(absf(res["small blue NW"] - res["small orange NW"]) < 0.2, "both homes are about equally far from the NW vault (%.2f and %.2f s)" % [res["small blue NW"], res["small orange NW"]])
	check(absf(res["small blue NW"] - res["small blue SW"]) < 0.2, "and one home is about equally far from the NW and SW vaults (%.2f and %.2f s)" % [res["small blue NW"], res["small blue SW"]])
	check(res["small blue NW"] < res["middle blue NW"] and res["middle blue NW"] < res["big blue NW"], "small is first to a vault, then middle, then big")
	for item in [["middle NW to NE by the alley", K.BALANCED], ["big NW to NE by the alley", K.HEAVY]]:
		await fresh(item[1])
		put(m.players[0], Vector2(236, 244))
		var ring = await follow(route(item[0]))
		check(ring.done and not ring.fell, "%s (%.2f s empty-handed)" % [item[0], ring.frames / 60.0])
	await fresh(K.BALANCED)
	kw = wall_with(Rect2(624, 400, 24, 48))
	put(m.players[0], Vector2(676, 418))
	await tap("p1_left")
	await frames(30)
	put(m.players[0], Vector2(236, 244))
	var back = await follow(route("middle blue home from NW"))
	check(back.done and not back.fell, "middle walks home from the NW vault (%.2f s empty-handed)" % (back.frames / 60.0))
	print("fails: ", fails)
	quit(1 if fails > 0 else 0)
