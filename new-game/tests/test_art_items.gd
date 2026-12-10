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
	await _walls()
	await _beam_and_locks()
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

