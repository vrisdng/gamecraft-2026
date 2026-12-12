extends SceneTree
## SHOP mode (user 12-12: two modes, the first without the shop, the second with it). Runs on the art build so the
## shop's drawing (art/art_shop.gd) and the close-ups (art/art_shop_cg.gd) run too. Checks the menu, buying, a hit
## breaking a trade, every crew's three items, the close-ups holding the match, spent parts coming back, and a bot
## match in SHOP mode.

var failures := 0
var m
var ui
var shop: LobangShop
var p1: LobangPlayer
var p2: LobangPlayer


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func key(code: Key, down := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	return ev


func press(code: Key) -> void:
	Input.parse_input_event(key(code))
	await physics_frame
	Input.parse_input_event(key(code, false))
	await physics_frame


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Buys tier n for `player` and waits until it is on (hit cameras slow the game down, so count game time, not frames).
func buy(player: LobangPlayer, n: int) -> void:
	give(player, n)
	shop.start_cast(player, n)
	for i in 600:
		await physics_frame
		if not shop.casting(player):
			break
	Engine.time_scale = 1.0
	await frames(2)


func give(player: LobangPlayer, n: int) -> void:
	for k in n:
		var loot := m.LOOT.instantiate() as LobangLoot
		loot.position = player.position
		loot.origin = player.position
		loot.reveal_left = 0.0
		loot.refill_triggered = true
		m.resources.add_child(loot)
		loot.carrier = player
		player.inventory.append(loot)
		loot.hide()


## A fresh SHOP match with no bots, no hazards, both players at fixed spots on open floor.
func fresh(k1: int, k2: int) -> void:
	m.shop_mode = true
	m.cargo_drops = false
	m.lava_eruptions = false
	m.picks[0] = k1
	m.picks[1] = k2
	m.bots.assign([false, false])
	m.start_match()
	for brain in m._brains:
		brain.queue_free()
	m._brains.clear()
	for player in m.players:
		player.is_bot = false
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.queue_free()
	m.stuck_chance = 0.0
	m.total_gold = 99
	m.issued = 99
	var c: Vector2 = open_spot()
	p1.position = c
	p2.position = c + Vector2(160, 0)
	p1.facing = Vector2.RIGHT
	p2.facing = Vector2.LEFT
	await frames(2)


## A spot in the middle of the floor with room round it (no walls, pits or homes within 200 px to the right).
func open_spot() -> Vector2:
	var r: Rect2 = m.arena.floor_rect
	for y in range(int(r.position.y) + 60, int(r.end.y) - 60, 20):
		for x in range(int(r.position.x) + 60, int(r.end.x) - 260, 20):
			var ok := true
			for dx in range(-30, 200, 10):
				for dy in [-30, 0, 30]:
					var q := Vector2(x + dx, y + dy)
					if m.arena.pit_at(q) or m.banks[0].area_rect().grow(20).has_point(q) or m.banks[1].area_rect().grow(20).has_point(q):
						ok = false
					for wall: Rect2 in m.arena.solid_rects():
						if wall.grow(20).has_point(q):
							ok = false
			if ok:
				return Vector2(x, y)
	return r.get_center()


func _initialize() -> void:
	var a = load("res://art/art_main.tscn").instantiate()
	root.add_child(a)
	await process_frame
	m = a.get_child(0)
	ui = a.get_node("ArtUI")
	shop = m.shop
	p1 = m.players[0]
	p2 = m.players[1]
	m.arena.level_path = "res://levels/level_1_wide.gd"
	m.arena.build()
	m._on_level_built()
	check(shop != null and a.get_node("ArtUI").shop_cg != null, "the match has a shop and the art UI a close-up player")

	# ---- CLASSIC: the item key does nothing.
	m.shop_mode = false
	m.bots.assign([false, false])
	m.start_match()
	ui._go(ui.Screen.PLAY)
	give(p1, 2)
	await press(KEY_R)
	check(not shop.active and not shop.menu_open(p1) and not p1.hold, "CLASSIC: R with parts opens nothing")

	# ---- The menu: R opens it, W/S moves, a tier you can't afford is refused, CANCEL closes, BANG closes.
	await fresh(LobangCharacters.Kind.BALANCED, LobangCharacters.Kind.AGILE)
	await press(KEY_R)
	check(not shop.menu_open(p1), "SHOP: R with no parts opens nothing")
	give(p1, 1)
	await press(KEY_R)
	check(shop.menu_open(p1) and p1.hold, "SHOP: R with a part opens the menu and the player stands still")
	var before := p1.position
	Input.action_press(&"p1_right")
	await frames(10)
	Input.action_release(&"p1_right")
	check(p1.position.distance_to(before) < 1.0, "the menu holds the player in place")
	await press(KEY_S)
	check(shop.ps[0].sel == 1, "S moves the selection down")
	await press(KEY_R)
	check(shop.menu_open(p1) and not shop.casting(p1), "JETPACK costs 2: with 1 part it is refused, the menu stays")
	await press(KEY_S)
	await press(KEY_S)
	check(shop.ps[0].sel == 3, "down to CANCEL")
	await press(KEY_R)
	check(not shop.menu_open(p1) and not p1.hold, "CANCEL closes the menu")
	await press(KEY_R)
	await press(KEY_E)
	check(not shop.menu_open(p1), "BANG closes the menu too")
	check(not p1.charging, "...and doesn't start a charge")
	await press(KEY_R)
	await press(KEY_W)
	check(shop.ps[0].sel == 3, "W from the top wraps to CANCEL")
	await press(KEY_S)

	# ---- Buying: 1.5 s standing still, the part is gone, the missile launcher is on.
	var gold_before: int = m.total_gold
	await press(KEY_R)
	check(shop.casting(p1) and p1.inventory.size() == 1, "R buys: the trade starts, the part is still carried")
	await frames(60)
	check(shop.casting(p1), "still trading after 1 s (1 part takes 1.5 s)")
	await frames(40)
	check(not shop.casting(p1) and p1.inventory.is_empty() and shop.gear_of(p1) == "missile" and not p1.hold, "after 1.5 s: part spent, HOMING MISSILE on, free to move")
	await frames(int(LobangShop.PART_RETURN * 60) + 5)
	check(m.total_gold == gold_before + 1, "the spent part comes back on the map %d s later (total %d -> %d)" % [LobangShop.PART_RETURN, gold_before, m.total_gold])

	# ---- Missile: flies at P2, a hit throws them, every part drops and they limp; the second shot waits 5 s.
	give(p2, 2)
	await press(KEY_R)
	check(shop.missiles.size() == 1 and shop.ps[0].ammo == 1, "R fires a missile (one left)")
	var hit := false
	for i in 120:
		await physics_frame
		if p2.hurt_left > 0.0:
			hit = true
			break
	check(hit and p2.inventory.is_empty() and p2.hurt_left > 9.0, "the missile hits: P2 drops every part and limps for 10 s")
	await frames(30)
	var hurt_speed := p2.velocity.length()
	await press(KEY_R)
	check(shop.missiles.is_empty(), "the second shot waits for the cooldown")
	await frames(int(LobangShop.MISSILE_GAP * 60))
	p2.stun_left = 0.0
	p2.cooldown_left = 0.0
	p2.position = p1.position + Vector2(260, 0)
	await press(KEY_R)
	check(shop.missiles.size() == 1 and shop.gear_of(p1) == "", "after 5 s the second shot goes; the launcher is used up")
	var knocked := false
	for i in 120:
		await physics_frame
		var mi: Dictionary = shop.missiles[0] if not shop.missiles.is_empty() else {}
		if not mi.is_empty() and mi.state == "fly" and (mi.pos as Vector2).distance_to(p2.position) < LobangShop.MISSILE_RING:
			p2.hurt_left = 0.0
			var area: Dictionary = m._strip({"player": p2, "point": p2.position, "power": 0.1, "perfect": false, "facing": p2.position.direction_to(mi.pos)})
			shop.on_bang(p2, area)
			knocked = mi.state == "knocked"
			break
	await frames(80)
	check(knocked and p2.hurt_left == 0.0 and shop.missiles.is_empty(), "a BANG while the missile is in the ring knocks it out of the air")

	# ---- A hit breaks a trade: the parts drop and nothing is bought.
	await fresh(LobangCharacters.Kind.BALANCED, LobangCharacters.Kind.BALANCED)
	give(p1, 2)
	check(shop.start_cast(p1, 2), "a 2-part trade starts")
	await frames(30)
	m._fire({"player": p2, "point": p1.position + Vector2(30, 0), "power": 1.0, "perfect": false, "facing": Vector2.LEFT})
	await frames(2)
	check(not shop.casting(p1) and shop.gear_of(p1) == "" and p1.inventory.is_empty(), "a full BANG breaks the trade: parts drop, nothing bought")

	# ---- Jetpack: over a pit without falling, three crossings.
	await fresh(LobangCharacters.Kind.BALANCED, LobangCharacters.Kind.AGILE)
	await buy(p1, 2)
	check(shop.gear_of(p1) == "jetpack" and p1.flying, "JETPACK on after 2.4 s (%s, cast %s, %d parts, stun %.2f)" % [shop.gear_of(p1), shop.ps[0].cast, p1.inventory.size(), p1.stun_left])
	var pit: Rect2 = m.arena.pits[0] if not m.arena.pits.is_empty() else Rect2()
	if pit.size != Vector2.ZERO:
		p1.position = pit.get_center()
		await frames(5)
		check(m.arena.pit_at(p1.position) and p1.position.distance_to(pit.get_center()) < 20.0 and shop.gear_of(p1) == "jetpack", "standing over lava with the jetpack: no fall")
		check(shop.ps[0].uses == LobangShop.JET_USES - 1, "going over a pit uses a crossing")
		p1.position = pit.position - Vector2(40, 40)
		await frames(3)
		shop.ps[0].left = 0.0
		await frames(3)
		check(shop.gear_of(p1) == "" and not p1.flying, "out of time off the lava: the jetpack is gone")

	# ---- Mech: dents in front, wrecked from behind; the claw starts the close-up.
	await fresh(LobangCharacters.Kind.BALANCED, LobangCharacters.Kind.HEAVY)
	await buy(p1, 3)
	check(shop.in_mech(p1) and p1.speed_scale < 1.0, "EXO MECH on after 3.6 s, slower")
	p1.facing = Vector2.RIGHT
	p2.position = p1.position + Vector2(60, 0)
	m._fire({"player": p2, "point": p2.position, "power": 1.0, "perfect": false, "facing": Vector2.LEFT})
	check(shop.ps[0].hp == LobangShop.MECH_HP - 2 and p1.knockback.length() < 1.0, "a full BANG in front dents the armour by 2, the pilot isn't thrown")
	m._fire({"player": p2, "point": p2.position, "power": 0.9, "perfect": true, "facing": Vector2.LEFT})
	check(shop.ps[0].hp == LobangShop.MECH_HP - 5, "a PERFECT in front: 3 more")
	p2.position = p1.position - Vector2(60, 0)
	m._fire({"player": p2, "point": p2.position, "power": 0.5, "perfect": false, "facing": Vector2.RIGHT})
	check(not shop.in_mech(p1) and p1.stun_left > 1.0, "a hit in the back wrecks it: the pilot is stunned")
	await frames(90)
	# Claw.
	p1.stun_left = 0.0
	await buy(p1, 3)
	p1.facing = Vector2.RIGHT
	p1.cooldown_left = 0.0
	p2.position = p1.position + Vector2(120, 10)
	p2.stun_left = 0.0
	give(p2, 2)
	p1.bot_press(&"charge")
	await frames(2)
	check(shop.cg_on() and shop.cg.name == "mech", "BANG in the mech throws the claw: it catches P2 and the close-up starts")
	var frozen_at := p2.position
	await frames(60)
	check(p2.position == frozen_at, "the match waits while the close-up plays")
	await frames(int((shop.cg.total) * 60))
	check(not shop.cg_on() and p2.inventory.is_empty() and p2.stun_left > 4.0 and p2.position.distance_to(p1.position) < 140.0, "after the close-up P2 lies next to the mech, stunned 5 s, parts dropped")
	await press(KEY_R)
	check(not shop.in_mech(p1) and shop.gear_of(p1) == "", "R climbs out of the mech for good")

	# ---- ZIP: POWER CORE, ENERGY DOME, REMOTE.
	await fresh(LobangCharacters.Kind.AGILE, LobangCharacters.Kind.BALANCED)
	await buy(p1, 1)
	check(shop.gear_of(p1) == "core" and p1.wall_layers == 1 and p1.hit_stun_bonus > 0.0 and p1.drop_all, "POWER CORE: ZIP breaks a wall layer, every hit stuns and knocks every part loose")
	give(p2, 2)
	p2.position = p1.position + Vector2(40, 0)
	m._fire({"player": p1, "point": p1.position, "power": 0.1, "perfect": false, "facing": Vector2.RIGHT})
	check(p2.inventory.is_empty() and p2.stun_left >= 0.4, "with the core even a tap stuns and knocks every part off")
	shop.ps[0].left = 0.01
	await frames(3)
	check(shop.gear_of(p1) == "" and p1.wall_layers == 0, "after 10 s ZIP is back to normal")
	await buy(p1, 2)
	await press(KEY_R)
	check(shop.domed(1), "ENERGY DOME: R shuts the other base (%s, cast %s)" % [shop.gear_of(p1), shop.ps[0].cast])
	p2.stun_left = 0.0
	p2.knockback = Vector2.ZERO
	give(p2, 1)
	var score: int = m.scores[1]
	p2.position = m.banks[1].area_rect().get_center()
	await frames(3)
	check(m.scores[1] == score and p2.inventory.size() == 1, "nothing can be delivered under the dome")
	check(p2.knockback.length() > 100.0, "...and its owner bounces off")
	await frames(int(LobangShop.DOME_TIME * 60))
	check(not shop.domed(1), "the dome lifts after 10 s")
	await fresh(LobangCharacters.Kind.AGILE, LobangCharacters.Kind.BALANCED)
	await buy(p1, 3)
	give(p2, 2)
	await press(KEY_R)
	var zapped := false
	for i in 90:
		await physics_frame
		if shop.cg_on():
			zapped = shop.cg.name == "remote"
			break
	check(zapped, "REMOTE: the signal reaches P2 and the close-up starts")
	await frames(int(shop.cg.total * 60) + 3)
	check(p2.inventory.is_empty() and p2.reverse_left > 1.5, "after it: every part dropped, controls reversed for 2 s")

	# ---- Robot: BOMB, MAGNET, ORBITAL STRIKE.
	await fresh(LobangCharacters.Kind.HEAVY, LobangCharacters.Kind.BALANCED)
	await buy(p1, 1)
	give(p2, 2)
	p2.position = p1.position + Vector2(LobangShop.BOMB_THROW + 20, 0)
	p1.facing = Vector2.RIGHT
	await press(KEY_R)
	check(shop.bombs.size() == 1 and shop.gear_of(p1) == "", "BOMB: R throws it")
	await frames(int((LobangShop.BOMB_FLIGHT + LobangShop.BOMB_FUSE) * 60) + 5)
	check(shop.bombs.is_empty() and p2.inventory.is_empty() and p2.stun_left > 0.0, "it goes off a second after landing: P2 thrown, parts dropped")
	await fresh(LobangCharacters.Kind.HEAVY, LobangCharacters.Kind.BALANCED)
	await buy(p1, 2)
	var loose := m.LOOT.instantiate() as LobangLoot
	loose.position = p1.position + Vector2(0, 150)
	loose.origin = loose.position
	loose.reveal_left = 0.0
	loose.refill_triggered = true
	m.resources.add_child(loose)
	give(p2, 2)
	p2.position = p1.position + Vector2(150, 0)
	await press(KEY_R)
	await frames(90)
	check(p1.inventory.size() >= 2, "MAGNET: pulls in the loose part and one off P2's back (%d carried)" % p1.inventory.size())
	check(p2.inventory.size() == 1, "P2 lost one part to the magnet")
	await fresh(LobangCharacters.Kind.HEAVY, LobangCharacters.Kind.BALANCED)
	await buy(p1, 3)
	await press(KEY_R)
	check(shop.cg_on() and shop.cg.name == "orbital", "ORBITAL STRIKE: R plays the close-up")
	await frames(int(shop.cg.total * 60) + 3)
	var landed := [0]
	shop.strike_landed.connect(func(_at: Vector2) -> void: landed[0] += 1)
	await frames(int((LobangShop.STRIKES * LobangShop.STRIKE_GAP + 1.0) * 60))
	check(landed[0] >= LobangShop.STRIKES - 1 and shop.strikes.is_empty(), "then %d beams come down one after another (%d counted after the first)" % [LobangShop.STRIKES, landed[0]])

	# ---- Falling in a pit loses the gear.
	await fresh(LobangCharacters.Kind.AGILE, LobangCharacters.Kind.BALANCED)
	await buy(p1, 1)
	if not m.arena.pits.is_empty():
		p1.position = (m.arena.pits[0] as Rect2).get_center()
		await frames(3)
		check(shop.gear_of(p1) == "", "a fall into lava loses the gear")

	# ---- Bots play SHOP mode: they buy and use things, nothing breaks.
	m.shop_mode = true
	m.cargo_drops = true
	m.lava_eruptions = true
	m.stuck_chance = 0.33
	m.bots.assign([true, true])
	m.picks[0] = LobangCharacters.Kind.BALANCED
	m.picks[1] = LobangCharacters.Kind.HEAVY
	var bought := [0]
	var used := [0]
	shop.gear_arrived.connect(func(_p: LobangPlayer, _g: String) -> void: bought[0] += 1)
	shop.gear_used.connect(func(_p: LobangPlayer, _g: String) -> void: used[0] += 1)
	ui._bot.assign([true, true])
	ui._start_local()
	for i in 60 * 90:
		await physics_frame
		if not m.playing:
			break
	check(bought[0] > 0, "bots buy gear in SHOP mode (%d bought, %d used)" % [bought[0], used[0]])
	print("score %d : %d" % [m.scores[0], m.scores[1]])
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
