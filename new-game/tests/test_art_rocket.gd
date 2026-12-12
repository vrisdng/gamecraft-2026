extends SceneTree
## Art build: the rocket in each home (12-10, user: "the rocket doesn't get built"). Banking parts builds the comic thread's rocket on the
## launch deck piece by piece (engine, tank, window, fins, nose); a new piece flashes and plays a sound; the full rocket fires.
const SpaceCast := preload("res://art/art_cast.gd")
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
	await process_frame


func _bank(team: int, count: int) -> void:
	var pl = m.players[team]
	for n in count:
		var loot = load("res://gameplay/loot.tscn").instantiate()
		m.resources.add_child(loot)
		pl.inventory.append(loot)
	pl.position = m.banks[team].area_rect().get_center()
	pl.velocity = Vector2.ZERO
	await frames(2)


func _initialize() -> void:
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	await frames(3)
	m = art.get_child(0)
	skin = m.get_node("World/ArtSkin")
	check(SpaceCast.on, "the space cast is on (it brings the launch deck and the rocket)")
	for team in ["blue", "orange"]:
		var lying: Dictionary = skin._sheet("rocket_lying_" + team)
		var up: Dictionary = skin._sheet("rocket_up_" + team)
		check(not lying.is_empty() and lying.w == 90 and lying.h == 30 and lying.n == 6, "%s lying rocket: 90x30, stages 0-5" % team)
		check(not up.is_empty() and up.w == 30 and up.h == 90 and up.n == 6, "%s standing rocket: 30x90, stages 0-5" % team)
		var stand: Dictionary = skin._sheet("rocket_stand_" + team)
		check(not stand.is_empty() and stand.w == 30 and stand.h == 44 and stand.n == 6 and not skin._sheet("rocket_pad_" + team).is_empty(), "%s upright rocket (v3.5): 30x44, stages 0-5, and its pad" % team)
	check(skin._sheet("rocket_lying_seg").get("n", 0) == 5 and skin._sheet("rocket_up_seg").get("n", 0) == 5 and skin._sheet("rocket_stand_seg").get("n", 0) == 5, "a flash silhouette for each of the 5 pieces")
	check(skin._sounds.has("rocket_part") and skin._sounds.has("rocket_full"), "piece and lift-off sounds load")
	# v3.9: each race builds its own ship (ZIP saucer, PUFF moon rocket, robot block rocket).
	for kind in ["zip", "puff", "robot"]:
		for team in ["blue", "orange"]:
			var sh: Dictionary = skin._sheet("ship_%s_%s" % [kind, team])
			check(not sh.is_empty() and sh.w == 30 and sh.h == 44 and sh.n == 6, "%s %s ship: 30x44, stages 0-5" % [team, kind])
		check(skin._sheet("ship_%s_seg" % kind).get("n", 0) == 5 and skin.SHIP_PIECE_AT[kind].size() == 5, "%s ship: a flash silhouette and a spark spot for each piece" % kind)
	var was: int = m.players[0].kind
	var kinds := []
	for k in [LobangCharacters.Kind.AGILE, LobangCharacters.Kind.BALANCED, LobangCharacters.Kind.HEAVY]:
		m.players[0].kind = k
		kinds.append(skin._ship_kind(0))
	m.players[0].kind = was
	check(kinds == ["zip", "puff", "robot"], "the ship follows the team's character: %s" % [kinds])
	check(skin._ship_sheet(1).begins_with("ship_") and skin._ship_sheet(1).ends_with("_orange") and skin._ship_sheet(1, true).ends_with("_seg"), "orange's ship sheet: %s" % skin._ship_sheet(1))
	var stages := []
	for pair in [[0, 5], [1, 5], [2, 5], [4, 5], [5, 5], [1, 3], [2, 3], [3, 3], [6, 7], [7, 7], [1, 1], [9, 5]]:
		stages.append(skin.rocket_stage(pair[0], pair[1]))
	check(stages == [0, 1, 2, 4, 5, 2, 4, 5, 4, 5, 5, 5], "pieces shown for built/total (5 only when complete): %s" % [stages])

	# A match on the default map (wide homes): 3 parts, so a bank adds about two pieces.
	m.set_rocket_parts(3)
	m.start_match()
	for pl in m.players:
		pl.is_bot = true
		pl.bot_move = Vector2.ZERO
	await frames(3)
	check(skin._rocket_seen == [0, 0], "a new match starts with two empty rockets")
	# 12-11: the deck is a muted team tint (the user's pick "B"), with a dotted team line inside the hazard edge.
	for team in 2:
		var img := Image.create(60, 40, false, Image.FORMAT_RGBA8)
		skin._deck(img, Rect2i(0, 0, 60, 40), skin.TEAMS[team])
		var pal: Dictionary = skin.DECK[team]
		check(img.get_pixel(13, 13).is_equal_approx(pal.base) and img.get_pixel(12, 13).is_equal_approx(pal.seam) and img.get_pixel(16, 14).is_equal_approx(pal.dot),
				"team %d deck: muted plates, seams and dots" % team)
		check(img.get_pixel(5, 3).is_equal_approx(skin.TEAMS[team].D) and not img.get_pixel(6, 3).is_equal_approx(skin.TEAMS[team].D), "team %d deck: a dotted team line inside the edge" % team)
		check(pal.base.s < skin.TEAMS[team].E.s, "team %d deck is greyer than the old full team colour" % team)
	var home: Rect2 = skin._a(m.arena.homes[0])
	check(home.size.x > home.size.y and home.size.x >= 90 and home.size.y >= 30, "the default map's homes are wide enough for the lying rocket (%s)" % home.size)
	await _bank(0, 1)
	check(m.scores[0] == 1 and skin._rocket_seen[0] == 2 and skin._rocket_seen[1] == 0, "Blue banks a part: engine and tank go on (orange untouched)")
	check(skin._clock - skin._rocket_t[0] < 0.2 and skin._rocket_from[0] == 0, "the new pieces flash")
	await _bank(0, 1)
	check(skin._rocket_seen[0] == 4 and skin._rocket_from[0] == 2, "a second part: window and fins go on")
	await _bank(1, 1)
	check(skin._rocket_seen[1] == 2, "Orange banks a part: its rocket starts too")
	m.players[0].kind = LobangCharacters.Kind.AGILE   # the saucer: it lifts off on its beam
	m.players[1].kind = LobangCharacters.Kind.HEAVY
	await _bank(0, 1)
	check(not m.playing and skin._rocket_seen[0] == 5, "the third part finishes Blue's rocket (and wins)")
	# The full rocket fires: a few frames draw without errors and the flame flickers.
	await frames(10)
	check(skin._ship_kind(0) == "zip" and skin._ship_kind(1) == "robot", "Blue's saucer lifts off on its beam, Orange has the block rocket")
	await frames(40)
	m.players[0].kind = was
	m.players[1].kind = was
	check(skin._rocket_seen[0] == 5, "the finished rocket stays finished")
	# v3.5: it stands on the deck and lifts off in a smoke cloud; the results wait for it.
	var base: Vector2 = skin._stand_base(0)
	check(skin.ROCKET_STANDS and base == skin._a(m.arena.homes[0]).get_center().round(), "the rocket stands in the middle of the deck")
	check(skin.liftoff_rise(0.3) == 0.0 and skin.liftoff_rise(1.5) > 60.0 and skin.liftoff_rise(2.6) > 250.0, "it shakes in place, then speeds up and away (%.0f px at 1.5 s)" % skin.liftoff_rise(1.5))
	var cloud: Array = skin._liftoff_puffs(1.0, base)
	var left := 0
	var right := 0
	for pf in cloud:
		if pf[0] < base.x - 8.0:
			left += 1
		elif pf[0] > base.x + 8.0:
			right += 1
	check(left >= 5 and right >= 5 and cloud.size() > 20, "a second in: smoke rolls out both ways along the deck and trails behind (%d puffs)" % cloud.size())
	check(skin._liftoff_puffs(5.0, base).is_empty(), "and it's all gone after a few seconds")
	check(art.get_node("ArtUI").LIFTOFF_HOLD >= 2.5, "the results wait %.1f s for the lift-off" % art.get_node("ArtUI").LIFTOFF_HOLD)
	# 12-11 hit check: the hold runs on game time, like the rocket, so a hit camera's slow motion can't cut it short.
	var ui = art.get_node("ArtUI")
	ui._liftoff_wait = 0.0
	var held := 0
	for i in 180:   # 3 s of real frames at quarter speed = 0.75 s of game time
		if ui._hold_for_liftoff(0.25 / 60.0):
			held += 1
	ui._liftoff_wait = 0.0
	check(held == 180, "in slow motion the results still wait for the rocket (held %d of 180 frames)" % held)
	# A new match empties both rockets again.
	m.start_match()
	await frames(3)
	check(skin._rocket_seen == [0, 0], "the next match starts with empty rockets again")
	# Tall homes (the old wide map) stand the rocket up.
	check(skin._rocket_point(Vector2(4, 15), Vector2.ZERO, true, false) == Vector2(15, 85), "standing up, the engine is at the bottom")
	check(skin._rocket_point(Vector2(84, 15), Vector2.ZERO, false, true) == Vector2(5, 15), "orange's lying rocket points the other way")
	print("art rocket test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
