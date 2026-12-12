extends SceneTree
## Art version: the penalties for hitting a wall show (user 12-09: "the penalty after hitting a wall doesn't show").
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
	await _tap()
	await _big_hit()
	await _carry()
	await _home_props()
	await _stuck()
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


## User 12-11: a tap that lands shows on the one hit (it used to show nothing: the art only noticed a hit when the
## knockback jumped): a flinch with the white flash and the impact star, a little shove; the attacker gets the glow.
func _tap() -> void:
	m.arena.level_path = "res://levels/level_3_four_corners.gd"
	m.arena.build()
	m._on_level_built()
	m.picks[0] = LobangCharacters.Kind.BALANCED
	m.picks[1] = LobangCharacters.Kind.BALANCED
	m.bots.assign([false, false])
	m.cargo_drops = false
	m.lava_eruptions = false
	m.start_match()
	for pl in m.players:
		pl.is_bot = true
		pl.bot_move = Vector2.ZERO
	await frames(3)
	var a: LobangPlayer = m.players[0]
	var v: LobangPlayer = m.players[1]
	var c: Vector2 = m.arena.floor_rect.get_center()
	_park(a, c + Vector2(-40, 0))
	_park(v, c + Vector2(40, 0))
	a.facing = Vector2.RIGHT
	await frames(2)
	var from := v.position.x
	m._fire({"player": a, "point": a.position, "power": 0.1, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0})
	await frames(1)
	var st: Dictionary = skin._state[1]
	check(skin._anim(v, st)[0] == "hurt" and skin._clock - st.hit_t < 0.1 and (st.hit_dir as Vector2).x > 0.9,
		"a tap: the one hit flinches, flashes and gets the star on the side it came from")
	check(skin._clock - skin._state[0].get("confirm_t", -9.0) < 0.1, "the attacker gets the hit-confirm glow")
	await seconds(0.4)
	check(skin._anim(v, st)[0] != "hurt" and v.position.x - from > 10.0 and v.stun_left == 0.0,
		"the flinch is short, shoved %.0f px, no stun" % (v.position.x - from))


## v3.8 (user 12-11, PUFF first): a full BANG that throws a PUFF plays the 48 px hit sheet (eyes pop, tumble, land,
## sit up) facing the hitter, and the attacker the smash sheet; ZIP and the robot keep the 32 px hurt / cheer.
func _big_hit() -> void:
	var a: LobangPlayer = m.players[0]
	var v: LobangPlayer = m.players[1]
	var c: Vector2 = m.arena.floor_rect.get_center()
	await frames(30)
	_park(a, c + Vector2(-40, 0))
	_park(v, c + Vector2(40, 0))
	a.facing = Vector2.RIGHT
	a.cooldown_left = 0.0
	v.stun_left = 0.0
	await frames(2)
	m._fire({"player": a, "point": a.position, "power": 1.0, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0})
	await frames(1)
	var st: Dictionary = skin._state[1]
	var anim: Array = skin._anim(v, st)
	check(skin._sheet("puff_orange_hit").get("w", 0) == 48 and anim[0] == "hit" and anim[1] == 0,
		"a full BANG on PUFF: the big hit sheet, eyes pop first (%s %d)" % [anim[0], anim[1]])
	var seen := {}
	for i in 90:
		await frames(1)
		var an: Array = skin._anim(v, st)
		if an[0] == "hit":
			seen[an[1]] = true
	check(seen.size() >= 5 and seen.has(4) and seen.has(5) and seen.has(6), "it tumbles, lands and sits up (frames %s)" % str(seen.keys()))
	var sa: Array = skin._anim(a, skin._state[0])
	check(sa[0] != "smash", "the attacker's smash is over by then")


## v3.8: carrying 1 to 3 parts picks the tired carry sheets for all three characters, walking and standing.
func _carry() -> void:
	var ok := true
	for kind: String in ["zip", "puff", "robot"]:
		for team: String in ["blue", "orange"]:
			for n in [1, 2, 3]:
				for a: String in ["carry%d" % n, "carry%d_idle" % n]:
					ok = ok and not skin._sheet("%s_%s_%s" % [kind, team, a]).is_empty()
	check(ok, "carry1-3 walk and idle sheets for ZIP, PUFF and the robot, both teams")
	var p: LobangPlayer = m.players[0]
	var st: Dictionary = skin._state[0]
	st.confirm_t = -9.0
	p.stun_left = 0.0
	p.knockback = Vector2.ZERO
	p.cooldown_left = 0.0
	st.hit_big = false
	st.idle = 1.0
	var keep: Array = p.inventory.duplicate()
	for n in [1, 2, 3]:
		p.inventory.clear()
		for k in n:
			p.inventory.append(null)
		check(skin._anim(p, st)[0] == "carry%d_idle" % n, "carrying %d, standing: carry%d_idle" % [n, n])
	st.idle = 0.0
	check(skin._anim(p, st)[0] == "carry3", "walking with 3: carry3")
	p.inventory.clear()
	p.inventory.append_array(keep)


## User 12-11: stuck parts. The sheets are there; a tap shows the pulling pose and fills the cells; the last one
## shows the word, leaves a hole and flies the part up onto the head.
func _stuck() -> void:
	var ok := true
	for kind: String in ["zip", "puff", "robot"]:
		for team: String in ["blue", "orange"]:
			ok = ok and int(skin._sheet("%s_%s_mash" % [kind, team]).get("n", 0)) == 2
	for part: String in skin.PARTS:
		ok = ok and not skin._sheet("stucktilt_" + part).is_empty()
	ok = ok and int(skin._sheet("rubble_pile").get("n", 0)) == 7 and int(skin._sheet("drill_bit").get("n", 0)) == 3
	ok = ok and not skin._sheet("stuck_back").is_empty() and not skin._sheet("stuck_front").is_empty() and not skin._sheet("stuck_hole").is_empty()
	check(ok, "stuck-part sheets: mash poses for all three, both teams; tilted parts, rubble 7 frames, drill 3, ground layers")
	if not m.has_signal("part_mashed"):
		return
	m.arena.level_path = "res://levels/level_3_four_corners.gd"
	m.arena.build()
	m._on_level_built()
	m.picks[0] = LobangCharacters.Kind.HEAVY
	m.picks[1] = LobangCharacters.Kind.AGILE
	m.bots.assign([false, false])
	m.start_match()
	for pl in m.players:
		pl.is_bot = true
		pl.bot_move = Vector2.ZERO
	await frames(3)
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.free()
	m.stuck_chance = 1.0
	m.rubble_share = 0.0
	m._spawn_gold(0, true)
	var loot: LobangLoot = m.resources.get_child(0)
	loot.reveal_left = 0.0
	loot.position = m.arena.spawn_zones[0].get_center()
	var p: LobangPlayer = m.players[0]
	p.reset_at(loot.position - Vector2(p.body_radius + 16.0, 0))
	p.facing = Vector2.RIGHT
	_park(m.players[1], Vector2(1300, 700))
	var st: Dictionary = skin._state[0]
	p.bot_press(&"charge")
	await frames(2)
	check(skin._mash_tapping(p), "while the tap is down next to it, no charge bar or aim strip")
	p.bot_press(&"release")
	await frames(1)
	check(skin._anim(p, st)[0] == "mash" and st.get("mash_loot") == loot and loot.mash > 0.0, "a tap: the robot's drilling pose, aimed at that part")
	for i in 5:
		await frames(6)
		p.bot_press(&"charge")
		await frames(2)
		p.bot_press(&"release")
	await frames(2)
	var word := false
	for w: Dictionary in skin._stuck_words:
		word = word or w.word == "CRACK!"
	check(word and skin._stuck_holes.size() == 1 and p.inventory.has(loot) and _clock_since(st, "pull_t") < 0.2,
		"6 taps: CRACK!, a hole in the ground, and the part flies up onto the robot's head")
	# v3.10 (user 12-11: "the key prompt isn't obvious enough, make the rubble more obvious"): the bigger heap, and
	# the big key prompt for a human player next to a buried part.
	check(int(skin._sheet("rubble_heap").get("n", 0)) == 7 and int(skin._sheet("rubble_heap").get("w", 0)) == 48, "the wreckage heap: 48 px wide, 7 frames")
	m.rubble_share = 1.0
	m._spawn_gold(3, true)
	var heap: LobangLoot = null
	for l: LobangLoot in m.resources.get_children():
		if l.stuck == LobangLoot.Stuck.RUBBLE:
			heap = l
	heap.reveal_left = 0.0
	heap.position = m.arena.spawn_zones[3].get_center()
	var q: LobangPlayer = m.players[1]
	q.is_bot = false
	q.reset_at(heap.position - Vector2(q.body_radius + 12.0, 0))
	q.facing = Vector2.RIGHT
	await frames(3)
	check(m.mash_target(q) == heap and skin._text57_w("ENTER", 2) == 2 * skin._text57_w("ENTER"),
		"a human player next to the heap can dig it; the key is written twice as big")
	var top_y: float = m.arena.spawn_zones[0].get_center().y * 0.5 - 30.0
	var low_y: float = heap.position.y * 0.5 - 30.0
	check(skin._mash_prompt_below(top_y) and not skin._mash_prompt_below(low_y), "near the top edge the prompt hangs under the part, lower down it sits over it")
	q.is_bot = true
	m.stuck_chance = 0.33
	m.rubble_share = 0.5


func _clock_since(st: Dictionary, key: String) -> float:
	return skin._clock - float(st.get(key, -9.0))


## v3.8 (user 12-11): props on each home deck that nobody bumps into, knocked over by a BANG, back next match;
## the HOME sign lights up while that team carries parts.
func _home_props() -> void:
	m.start_match()
	await frames(3)
	skin._ensure_home_props()
	var per := [0, 0]
	for prop: Dictionary in skin._home_props:
		per[prop.team] += 1
	check(per[0] == 7 and per[1] == 7 and skin._home_extras.size() == 2, "four corners: 7 props and a sign on each home (%s)" % str(per))
	var a: LobangPlayer = m.players[0]
	var h: Rect2 = m.arena.homes[0]
	_park(a, h.position + Vector2(20, 24))
	await frames(2)
	m._fire({"player": a, "point": a.position, "power": 1.0, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0})
	await frames(2)
	var broken := 0
	var other := 0
	for prop: Dictionary in skin._home_props:
		if prop.broken:
			if prop.team == 0:
				broken += 1
			else:
				other += 1
	check(broken >= 3 and other == 0, "a BANG across the blue deck knocks over what it reaches (%d), nothing on the other deck" % broken)
	# Walking through them: from the console's spot across the deck past the canisters, nothing stops you.
	await seconds(0.5)
	a.is_bot = true
	a.stun_left = 0.0
	a.knockback = Vector2.ZERO
	_park(a, h.position + Vector2(10, 22))
	a.bot_move = Vector2.RIGHT
	await seconds(0.35)
	a.bot_move = Vector2.ZERO
	check(a.position.x - (h.position.x + 10.0) > 40.0, "and the props stop nobody (walked %.0f px across them)" % (a.position.x - h.position.x - 10.0))
	m.start_match()
	await frames(3)
	skin._ensure_home_props()
	var still := 0
	for prop: Dictionary in skin._home_props:
		if prop.broken:
			still += 1
	check(still == 0 and skin._home_props.size() == 14, "a new match puts them all back")
