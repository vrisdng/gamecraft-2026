extends Node2D

const LOOT := preload("res://gameplay/loot.tscn")
const BANG := preload("res://gameplay/bang.tscn")

@export_range(1, 20) var target_score := 5
@export_range(0, 20) var opening_loot := 3
@export var total_gold := 9
@export var carry_limit := 3
@export var clash_window := 0.13
@export var clash_tolerance := 0.15
@export var drop_lockout := 0.75

@onready var arena: LobangArena = $World/Arena
@onready var banks: Array[LobangBase] = [$World/Arena/BlueBase, $World/Arena/OrangeBase]
@onready var players: Array[LobangPlayer] = [$World/Players/Player1, $World/Players/Player2]
@onready var spawns: Array[Vector2] = [players[0].position, players[1].position]
@onready var resources: Node2D = $World/Resources
@onready var effects: Node2D = $World/Effects
@onready var ui: LobangUI = $UI/Interface
@onready var camera: Camera2D = $Camera2D
@onready var blast_sound: AudioStreamPlayer = $BlastSound

var scores: Array[int] = [0, 0]
var playing := false
var issued := 0
var refill_requests := 0
var pending: Array[Dictionary] = []
var barrels: Array[Vector2] = []
var shake := 0.0


func _ready() -> void:
	ui.players = players
	ui.scores = scores
	ui.target_score = target_score
	ui.start_requested.connect(start_match)
	ui.show_start()
	for player in players:
		player.detonated.connect(_on_detonated)


func _input(event: InputEvent) -> void:
	if playing:
		for player in players:
			player.record_input(event)


func _physics_process(delta: float) -> void:
	if not playing:
		return
	for player in players:
		player.step(delta)

	_resolve_pending(delta)
	for player in players:
		if LobangArena.PIT.has_point(player.position):
			_drop_inventory(player, Vector2.ZERO, true)
			player.reset_at(spawns[player.player_number - 1])
			player.stun_left = 0.45
	_step_loot(delta)
	for index in range(players.size()):
		var player := players[index]
		if banks[index].contains_player(player) and not player.inventory.is_empty():
			scores[index] += player.inventory.size()
			for gold in player.inventory:
				gold.queue_free()
			player.inventory.clear()
			if scores[index] >= target_score:
				playing = false
				ui.show_victory(player)
				return

	while refill_requests > 0 and issued < total_gold:
		if not _spawn_gold():
			break
		refill_requests -= 1


func _process(delta: float) -> void:
	shake = move_toward(shake, 0.0, 55.0 * delta)
	camera.offset = Vector2.from_angle(randf() * TAU) * shake


func start_match() -> void:
	for container in [resources, effects]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	for index in range(players.size()):
		players[index].reset_at(spawns[index])
		scores[index] = 0
	blast_sound.stop()
	shake = 0.0
	camera.offset = Vector2.ZERO
	issued = 0
	refill_requests = 0
	pending.clear()
	barrels.assign(LobangArena.BARREL_POINTS)
	arena.barrels = barrels
	arena.queue_redraw()
	ui.notice = ""
	for index in range(mini(opening_loot, total_gold)):
		_spawn_gold()
	ui.hide_overlay()
	playing = true


func _spawn_gold() -> bool:
	var final := issued == total_gold - 1
	var zone := arena.spawn_zone if final else Rect2(204, 155, 712, 380)
	for attempt in range(60):
		var point := Vector2(randf_range(zone.position.x, zone.end.x), randf_range(zone.position.y, zone.end.y))
		if not arena.can_spawn_at(point):
			continue
		var clear := true
		for loot: LobangLoot in resources.get_children():
			if not loot.is_queued_for_deletion() and loot.position.distance_to(point) < 45.0:
				clear = false
				break
		if not clear:
			continue
		var loot := LOOT.instantiate() as LobangLoot
		loot.position = point
		loot.origin = point
		loot.final_gold = final
		loot.surprise = issued == 3 or issued == 6
		resources.add_child(loot)
		issued += 1
		if final:
			ui.notice = "LAST GOLD • CENTER POOL"
		return true
	return false


func _step_loot(delta: float) -> void:
	for loot: LobangLoot in resources.get_children():
		if loot.is_queued_for_deletion():
			continue
		loot.reveal_left = maxf(0.0, loot.reveal_left - delta)
		loot.lock_left = maxf(0.0, loot.lock_left - delta)
		if loot.carrier != null:
			loot.position = loot.carrier.position
		else:
			_move_loot(loot, delta)
			if LobangArena.PIT.has_point(loot.position):
				_recover_loot(loot)
		if not loot.refill_triggered and loot.position.distance_to(loot.origin) > 22.0:
			_mark_moved(loot)
		if loot.fuse >= 0.0:
			loot.fuse -= delta
			if loot.fuse <= 0.0:
				_explode_loot(loot)
				continue
		if loot.carrier == null and loot.reveal_left <= 0.0:
			var closest: LobangPlayer
			for player in players:
				if player.inventory.size() < carry_limit and loot.can_pick_up(player):
					if closest == null or player.position.distance_to(loot.position) < closest.position.distance_to(loot.position):
						closest = player
			if closest != null:
				loot.arm()
				loot.carrier = closest
				closest.inventory.append(loot)
				loot.hide()
				_mark_moved(loot)
		loot.queue_redraw()


func _mark_moved(loot: LobangLoot) -> void:
	if not loot.refill_triggered:
		loot.refill_triggered = true
		refill_requests += 1


func _move_loot(loot: LobangLoot, delta: float) -> void:
	var bounds := LobangArena.FLOOR.grow(-11)
	var next := loot.position + loot.velocity * delta
	var limited := next.clamp(bounds.position, bounds.end)
	if limited.x != next.x:
		loot.velocity.x *= -0.78
	if limited.y != next.y:
		loot.velocity.y *= -0.78
	for wall: Rect2 in LobangArena.WALLS:
		var hitbox := wall.grow(10)
		if hitbox.has_point(limited):
			if hitbox.has_point(Vector2(limited.x, loot.position.y)):
				limited.x = loot.position.x
				loot.velocity.x *= -0.78
			else:
				limited.y = loot.position.y
				loot.velocity.y *= -0.78
	loot.position = limited
	loot.velocity = loot.velocity.move_toward(Vector2.ZERO, 390.0 * delta)


func _recover_loot(loot: LobangLoot) -> void:
	loot.position = Vector2(560, 353) if loot.final_gold else loot.origin
	loot.velocity = Vector2.ZERO
	loot.reveal_left = 1.0
	loot.fuse = -1.0


func _drop_inventory(player: LobangPlayer, toward: Vector2, recover := false) -> void:
	for index in range(player.inventory.size()):
		var loot := player.inventory[index] as LobangLoot
		loot.carrier = null
		loot.position = player.position
		loot.blocked_player = player
		loot.lock_left = drop_lockout
		loot.velocity = toward.rotated((index - 1) * 0.19)
		loot.show()
		if recover:
			_recover_loot(loot)
	player.inventory.clear()


func _explode_loot(loot: LobangLoot) -> void:
	var point := loot.position
	if loot.carrier != null:
		loot.carrier.inventory.erase(loot)
		loot.carrier = null
	loot.show()
	_recover_loot(loot)
	_environment_blast(point, 100.0)


func _on_detonated(player: LobangPlayer, power: float, overcharged: bool, perfect: bool, facing: Vector2) -> void:
	var shot := {"player": player, "point": player.position, "power": power, "perfect": perfect, "facing": facing, "left": clash_window}
	if overcharged:
		_drop_inventory(player, Vector2.ZERO)
		_visual_blast(player.position, player.radius_at(power), Color("#ff635e"), "MISFIRE!")
		return
	for rival in pending:
		var other: LobangPlayer = rival.player
		if other == player:
			continue
		if player.position.distance_to(rival.point) > player.radius_at(power) + other.radius_at(rival.power):
			continue
		pending.erase(rival)
		var difference: float = power - rival.power
		if absf(difference) <= clash_tolerance:
			_visual_blast(player.position.lerp(rival.point, 0.5), 72.0, Color("#bcefff"), "CLASH!")
		else:
			_fire(shot if difference > 0 else rival)
		return
	pending.append(shot)


func _resolve_pending(delta: float) -> void:
	for index in range(pending.size() - 1, -1, -1):
		var shot := pending[index]
		shot.left -= delta
		if shot.left <= 0.0:
			pending.remove_at(index)
			_fire(shot)


func _fire(shot: Dictionary) -> void:
	var player: LobangPlayer = shot.player
	var point: Vector2 = shot.point
	var power: float = shot.power
	var radius := player.radius_at(power)
	var facing: Vector2 = shot.facing if power >= 1.0 else Vector2.ZERO
	var perfect: bool = shot.perfect
	var force := lerpf(player.min_knockback, player.max_knockback, power)
	if perfect:
		force *= 1.26
	var blast := _visual_blast(point, radius, Color("#80edff") if perfect else Color("#ffd45d"), "PERFECT!" if perfect else "BANG!", facing)
	# Recoil gives players a way to surf their own blasts, even on a miss.
	player.knockback -= (shot.facing as Vector2) * lerpf(110.0, 310.0, power)
	_launch_loose(point, radius, force, facing)
	for hit in blast.hit_bodies(player):
		var opponent := hit.collider as LobangPlayer
		if opponent == null or banks[opponent.player_number - 1].contains_player(opponent):
			continue
		if not _in_blast(point, opponent.position, radius + 17, facing):
			continue
		var direction := point.direction_to(opponent.position)
		var stun := player.hit_stun_duration if perfect or (power >= 0.28 and power < 1.0) else 0.0
		var impulse := direction * force if perfect or power >= 1.0 else Vector2.ZERO
		opponent.receive_bang(impulse, stun, perfect or power < 0.28)
		_drop_inventory(opponent, opponent.position.direction_to(player.position) * maxf(380.0, force))
		player.boost_left = 0.7
	_trigger_barrels(point, radius, facing)


func _in_blast(point: Vector2, target: Vector2, radius: float, facing: Vector2) -> bool:
	return point.distance_squared_to(target) <= radius * radius and (facing == Vector2.ZERO or point.direction_to(target).dot(facing) >= 0.5)


func _launch_loose(point: Vector2, radius: float, force: float, facing: Vector2) -> void:
	for loot: LobangLoot in resources.get_children():
		if loot.carrier == null and loot.reveal_left <= 0.0 and not loot.is_queued_for_deletion() and _in_blast(point, loot.position, radius, facing):
			var direction := point.direction_to(loot.position)
			loot.velocity = direction * force
			loot.arm()


func _trigger_barrels(point: Vector2, radius: float, facing: Vector2) -> void:
	for barrel: Vector2 in barrels.duplicate():
		if _in_blast(point, barrel, radius, facing) and barrels.has(barrel):
			barrels.erase(barrel)
			arena.queue_redraw()
			_environment_blast(barrel, 136.0)


func _environment_blast(point: Vector2, radius: float) -> void:
	_visual_blast(point, radius, Color("#ff8157"), "BOOM!")
	_launch_loose(point, radius, 480.0, Vector2.ZERO)
	for player in players:
		if _in_blast(point, player.position, radius, Vector2.ZERO) and not banks[player.player_number - 1].contains_player(player):
			var impulse := point.direction_to(player.position) * 480.0
			player.receive_bang(impulse, 0.35, true)
			_drop_inventory(player, impulse)
	_trigger_barrels(point, radius, Vector2.ZERO)


func _visual_blast(point: Vector2, radius: float, color: Color, caption: String, facing := Vector2.ZERO) -> LobangBang:
	var blast := BANG.instantiate() as LobangBang
	blast.position = point
	blast.radius = radius
	blast.color = color
	blast.caption = caption
	blast.facing = facing
	effects.add_child(blast)
	shake = maxf(shake, clampf(radius / 20.0, 3.0, 10.0))
	blast_sound.pitch_scale = lerpf(1.18, 0.8, clampf(radius / 180.0, 0.0, 1.0))
	blast_sound.play()
	return blast
