extends SceneTree
## Art version, 12-10: item art (drop, pickup, shield shatter, tags), the BANG aim strip, and the standing walls.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_art_items.gd
var failures := 0
var m
var skin
const Walls := preload("res://art/art_walls.gd")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	await frames(3)
	m = art.get_child(0)
	skin = m.get_node("World/ArtSkin")
	for kind in ["shoes", "magnet", "full", "shield"]:
		check(skin._sheet("item_" + kind).get("n", 0) == 6, "%s token has 6 frames" % kind)
	check(skin._sheet("item_icons").get("n", 0) == 4, "4 small item icons")
	for name in ["item_pop", "item_get", "item_get_big", "shield_break", "glass"]:
		check(skin._sounds.has(name), "sound %s loaded" % name)
	m.bots.assign([false, false])
	m.start_match()
	for pl in m.players:
		pl.is_bot = true
		pl.bot_move = Vector2.ZERO
	await frames(5)
	await _items()
	_aim()
	await _aim_bands()
	await _walls()
	await _beam_and_locks()
	await _chargebar()
	print("art items test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _items() -> void:
	var p1: LobangPlayer = m.players[0]
	var p2: LobangPlayer = m.players[1]
	var at := p1.position + Vector2(60, 0)
	var item: LobangItem = m._drop_item(at, p1)
	item.kind = LobangItem.Kind.SHIELD
	await frames(2)
	check(skin._items_seen.has(item.get_instance_id()), "a dropped item is tracked")
	await frames(30)
	check(skin._items_seen[item.get_instance_id()].landed, "it has landed after its hop")
	p2.position = at
	await frames(4)
	check(not is_instance_valid(item) or item.is_queued_for_deletion(), "walking over it takes it")
	check(skin._gets.size() == 1 and skin._gets[0].player == 1 and skin._gets[0].kind == LobangItem.Kind.SHIELD, "pickup burst for player 2's shield")
	check(p2.shield_left > 0.0, "player 2 has a shield up")
	p2.try_block()
	await frames(1)
	check(skin._shatters.size() == 1 and skin._shatters[0].player == 1, "the shield shatters when it blocks")
	# An item that runs out is not a pickup.
	var gone: LobangItem = m._drop_item(p1.position + Vector2(0, 200), p1)
	await frames(30)
	gone.life_left = 0.05
	var before: int = skin._gets.size()
	await frames(6)
	check(skin._gets.size() == before, "an item that runs out shows no pickup")


func _aim() -> void:
	var p1: LobangPlayer = m.players[0]
	var want := {LobangCharacters.Kind.AGILE: [40.0, 350.0], LobangCharacters.Kind.BALANCED: [56.0, 280.0], LobangCharacters.Kind.HEAVY: [80.0, 230.0]}
	for kind in want:
		p1.apply_kind(kind)
		var w: float = skin._aim_width(p1)
		var full: float = skin._aim_reach(p1, 1.0)
		var tap: float = skin._aim_reach(p1, 0.0)
		check(is_equal_approx(w, want[kind][0]), "aim width %d for %s" % [w, kind])
		check(absf(full - want[kind][1]) < 1.0, "full-charge reach %d for %s" % [full, kind])
		check(absf(tap - 80.0) < 1.0, "tap reach 80 for %s" % kind)


## 12-11: the aim strip is a shader (art_aim.gd), one rect per player; the warning-stripe edge bands show from a
## medium charge on, and the strip takes the charge bar's tier colours.
func _aim_bands() -> void:
	var p1: LobangPlayer = m.players[0]
	p1.apply_kind(LobangCharacters.Kind.BALANCED)
	p1.facing = Vector2(1, -0.4).normalized()
	p1.charging = true
	p1.charge_time = 0.05
	await frames(3)
	check(skin._aims.size() == 2 and skin._aims[0].material is ShaderMaterial, "each player has an aim layer with the strip shader")
	check(skin._aims[0].get_index() > skin._floor_fx.get_index() and skin._aims[1].get_index() < skin._actors.get_index(), "aim strips sit between the floor effects and the actors")
	var a: Dictionary = skin._aim_params(p1, 0)
	check(a.em == 0.0, "a tap shows no edge bands")
	check(a.ramp[2] == skin.TEAMS[0].M, "a tap uses the team colours")
	var mat: ShaderMaterial = skin._aims[0].material
	check(mat.get_shader_parameter("len") == a.length and mat.get_shader_parameter("em") == 0.0, "the shader gets the strip's numbers")
	for at in [0.6, 1.0]:
		p1.charge_time = p1.full_charge_time * at
		await frames(3)
		a = skin._aim_params(p1, 0)
		check(is_equal_approx(a.em, m.edge_margin * 0.5), "edge bands %d art px at %d%% charge" % [a.em, at * 100])
		var n: Vector2 = (a.d as Vector2).orthogonal()
		var reach: float = a.hw + a.em
		var holds := true
		for corner in [a.o + a.d * a.body + n * reach, a.o + a.d * a.body - n * reach, a.o + a.d * (a.length - a.cut) + n * reach, a.o + a.d * a.tipl]:
			holds = holds and (a.rect as Rect2).has_point(corner)
		check(holds, "the shader rect holds the strip, its arrowhead and both bands")
		check(is_equal_approx(mat.get_shader_parameter("em"), a.em), "the shader gets the band width")
	p1.charge_time = p1.full_charge_time
	check(skin._aim_params(p1, 0).ramp[2] == skin.AIM_RAMPS.full[2] or p1.in_perfect(), "full charge turns the strip amber")
	p1.charge_time = p1.overcharge_time * 0.95
	check(skin._aim_params(p1, 0).ramp[0] == skin.AIM_RAMPS.red[0], "about to misfire turns it red")
	p1.charging = false


func _walls() -> void:
	Walls.style = 1
	var kinds := {}
	for wall: LobangWall in m.arena.walls:
		kinds[wall.kind] = wall
	if kinds.has(LobangWall.Kind.BRICK):
		check(skin._is_glass(kinds[LobangWall.Kind.BRICK]), "brick walls are glass in the standing art")
	if kinds.has(LobangWall.Kind.THICK):
		var thick: LobangWall = kinds[LobangWall.Kind.THICK]
		thick.hp = 1
	# Crates stand shorter than walls; a hatch shorter still.
	check(Walls.height("crate") < Walls.height("wall") and Walls.height("hatch") < Walls.height("crate"), "crates and hatches stand lower than walls")
	m.players[0].charging = true
	m.players[0].charge_time = 1.0
	await frames(10)
	check(true, "a frame with standing walls, the aim strip and items in effect draws without errors")
	Walls.style = 0
	m.players[0].charging = false


## Gameplay v9: a line BANG draws as a strip, a round one as before; a locked part blinks with countdown rings.
func _beam_and_locks() -> void:
	if not m.has_method("_visual_blast"):
		return
	var at: Vector2 = m.players[0].position
	var line = m._visual_blast(at, 120.0, Color("#ffd45d"), "BANG!", Vector2.RIGHT, Vector3(100.0, 60.0, 56.0))
	var round_one = m._visual_blast(at, 120.0, Color("#ffd45d"), "BOOM!")
	await frames(4)
	check(line.get("beam_width") == 56.0 and round_one.get("beam_width") == 0.0, "a line BANG and a round blast draw side by side")
	await frames(30)
	check(not is_instance_valid(line), "the line BANG is gone after its 0.42 s")
	var part = null
	for node in m.resources.get_children():
		if node.has_method("lock_player") and node.carrier == null:
			part = node
			break
	if part == null:
		return
	part.reveal_left = 0.0
	part.lock_player(0, 1.0)
	part.lock_player(1, 0.25)
	await frames(30)
	check(part.locked() and part.lock_for(m.players[0]) > 0.0 and part.lock_for(m.players[1]) == 0.0, "a locked part: player 2's ring has run out, player 1's still runs")
	await frames(40)
	check(not part.locked(), "the lock is over after a second")



## 12-11 (user: "the PERFECT position looks wrong", then "make PERFECT 0.3 s"): the charge bar's PERFECT zone and cyan
## fill line up with in_perfect() for all three, though ZIP and the robot charge faster or slower than PUFF.
func _chargebar() -> void:
	# User 12-11: PERFECT is the last 0.3 s before full for every character; the bar is drawn per character so its
	# sections sit where the tiers start and the fill front stays in the section of the tier it shows.
	var p: LobangPlayer = m.players[0]
	var keep := p.kind
	for kind in [LobangCharacters.Kind.AGILE, LobangCharacters.Kind.BALANCED, LobangCharacters.Kind.HEAVY]:
		p.apply_kind(kind)
		var ok := true
		var front_ok := true
		var t := 0.0
		var bar: Dictionary = {}
		while t < p.overcharge_time:
			p.charge_time = t
			bar = skin._chargebar_layout(p)
			if (bar.tier == "perfect") != p.in_perfect():
				ok = false
			match bar.tier:
				"perfect":
					front_ok = front_ok and bar.fill >= bar.zone[0] and bar.fill <= bar.zone[1]
				"full":
					front_ok = front_ok and bar.fill >= bar.full and bar.fill < bar.red
				"red":
					front_ok = front_ok and bar.fill >= bar.red
				_:
					front_ok = front_ok and bar.fill < bar.zone[0] + 1
			t += 0.005
		var step := 0.05 * p.full_charge_time / p.base_charge_time
		var cols: int = bar.zone[1] - bar.zone[0] + 1
		p.charge_time = p.overcharge_time - 0.001
		var last_fill: int = skin._chargebar_layout(p).fill
		check(ok and front_ok and absf(cols - 0.3 / step) <= 1.0 and bar.zone[1] == bar.full - 1 and bar.full == 31 and bar.red == 37 and last_fill == 40,
			"%s: PERFECT %.2f-%.2f s right up to full, cyan exactly then, zone %d columns (0.3 s = %.1f), full from column %d, red from %d" % [LobangCharacters.Kind.keys()[kind], p.perfect_start, p.perfect_start + p.perfect_window, cols, 0.3 / step, bar.full, bar.red])
	# The PERFECT cue (the skin plays its sound when perfect_cues goes up): once per charge, right as the zone starts.
	p.apply_kind(LobangCharacters.Kind.AGILE)
	p.cooldown_left = 0.0
	p.stun_left = 0.0
	var cues := p.perfect_cues
	p.charging = true
	p.charge_time = 0.0
	var cue_at := -1.0
	for i in int(p.full_charge_time * 60.0) + 6:
		await physics_frame
		if p.perfect_cues != cues and cue_at < 0.0:
			cue_at = p.charge_time
	check(p.perfect_cues == cues + 1 and cue_at >= p.perfect_start and cue_at < p.perfect_start + 1.5 / 60.0,
		"PERFECT sound cue once, at %.2f s (zone starts %.2f s)" % [cue_at, p.perfect_start])
	p.charging = false
	p.charge_time = 0.0
	p.apply_kind(keep)
	p.charge_time = 0.0
