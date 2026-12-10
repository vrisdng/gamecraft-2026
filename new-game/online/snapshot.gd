extends RefCounted

const LOOT := preload("res://gameplay/loot.tscn")

var game: Node2D
var wall_view: Node2D
var last_walls: Array = []
var active := false
var local_map := ""


func _init(match_node: Node2D) -> void:
	game = match_node


func capture() -> Dictionary:
	var players: Array = []
	for p: LobangPlayer in game.players:
		players.append([p.position, p.facing, p.kind, p.charging, p.charge_time, p.cooldown_left,
			p.stun_left, p.inventory.size(), p.shoes_left, p.magnet_left, p.shield_left, p.full_ready])
	var loot: Array = []
	for gold: LobangLoot in game.resources.get_children():
		if gold.carrier == null and not gold.is_queued_for_deletion():
			loot.append([gold.position, gold.reveal_left, gold.final_gold, gold.locks, gold.lock_totals])
	var items: Array = []
	for item: LobangItem in game.items.get_children():
		if not item.is_queued_for_deletion():
			items.append([item.position, item.kind, item.reveal_left, item.life_left])
	var walls: Array = []
	for wall: LobangWall in game.arena.walls:
		if wall.alive:
			walls.append([wall.kind, wall.pieces.duplicate(), wall.hp, wall.open])
	var winner := -1
	for index in range(game.scores.size()):
		if game.scores[index] >= game.target_score:
			winner = index
	return {"players": players, "loot": loot, "items": items, "walls": walls,
		"scores": game.scores, "winner": winner, "notice": game.ui.notice,
		"barrels": game.arena.barrels, "gates": game.arena.gates_open}


func begin(level: String) -> void:
	game.playing = false
	if not active:
		var arena: LobangArena = game.arena
		local_map = arena.level_path
		game.select_level(level)
		for wall: LobangWall in arena.walls:
			wall.hide()
		wall_view = Node2D.new()
		arena.add_child(wall_view)
		active = true
	_clear(game.effects)


func apply(state: Dictionary) -> void:
	for index in range(2):
		var p: LobangPlayer = game.players[index]
		var values: Array = state.players[index]
		if p.kind != values[2]:
			p.apply_kind(values[2])
		p.position = values[0]
		p.facing = values[1]
		p.charging = values[3]
		p.charge_time = values[4]
		p.cooldown_left = values[5]
		p.stun_left = values[6]
		p.replica_gold = values[7]
		p.shoes_left = values[8]
		p.magnet_left = values[9]
		p.shield_left = values[10]
		p.full_ready = values[11]
		p.queue_redraw()
		game.scores[index] = state.scores[index]
	for index in range(state.loot.size()):
		var gold: LobangLoot
		if index >= game.resources.get_child_count():
			gold = LOOT.instantiate()
			game.resources.add_child(gold)
		else:
			gold = game.resources.get_child(index)
		var values: Array = state.loot[index]
		gold.position = values[0]
		gold.reveal_left = values[1]
		gold.final_gold = values[2]
		if values.size() > 4:
			gold.locks = values[3]
			gold.lock_totals = values[4]
		gold.queue_redraw()
	_trim(game.resources, state.loot.size())
	for index in range(state.items.size()):
		var item: LobangItem
		if index >= game.items.get_child_count():
			item = LobangItem.new()
			game.items.add_child(item)
		else:
			item = game.items.get_child(index)
		var values: Array = state.items[index]
		item.position = values[0]
		item.kind = values[1]
		item.reveal_left = values[2]
		item.life_left = values[3]
		item.queue_redraw()
	_trim(game.items, state.items.size())
	if last_walls != state.walls:
		_clear(wall_view)
		for values: Array in state.walls:
			var pieces: Array[Rect2] = []
			pieces.assign(values[1])
			var wall := LobangWall.new().setup(values[0], pieces)
			wall.hp = values[2]
			wall.open = values[3]
			wall_view.add_child(wall)
		last_walls = state.walls
	game.arena.barrels.assign(state.barrels)
	game.arena.gates_open = state.gates
	game.arena.queue_redraw()
	game.ui.notice = state.notice


func end() -> void:
	if not active:
		return
	active = false
	wall_view.queue_free()
	last_walls = []
	_clear(game.resources)
	_clear(game.items)
	_clear(game.effects)
	game.arena.level_path = local_map
	game.arena.reset()
	game._on_level_built()
	game.ui.level_name = game.arena.level_name
	for index in range(2):
		var player: LobangPlayer = game.players[index]
		player.replica_gold = -1
		player.reset_at(game.spawns[index])
		game.scores[index] = 0
	game._apply_picks()
	game.ui.notice = ""


func _clear(container: Node) -> void:
	_trim(container, 0)


func _trim(container: Node, limit: int) -> void:
	while container.get_child_count() > limit:
		var child := container.get_child(-1)
		container.remove_child(child)
		child.queue_free()
