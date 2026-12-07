extends Node2D

const LOOT := preload("res://gameplay/loot.tscn")
const BANG := preload("res://gameplay/bang.tscn")

@export_range(1, 20) var target_score := 5
@export_range(0, 20) var opening_loot := 3
@export_range(1, 20) var loot_limit := 4
@export_range(0.1, 30.0) var spawn_interval := 2.8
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
var spawn_left := 0.0
var shake := 0.0


func _ready() -> void:
	ui.players = players
	ui.scores = scores
	ui.target_score = target_score
	ui.start_requested.connect(start_match)
	ui.show_start()
	for player in players:
		player.detonated.connect(_on_detonated)
		player.loot_dropped.connect(_on_loot_dropped)


func _input(event: InputEvent) -> void:
	if playing:
		for player in players:
			player.record_input(event)


func _physics_process(delta: float) -> void:
	if not playing:
		return
	for player in players:
		player.step(delta)

	for loot: LobangLoot in resources.get_children():
		loot.lock_left = maxf(0.0, loot.lock_left - delta)
		var collector: LobangPlayer
		for player in players:
			if not player.carrying and loot.can_pick_up(player):
				if collector == null or player.position.distance_squared_to(loot.position) < collector.position.distance_squared_to(loot.position):
					collector = player
		if collector != null:
			collector.carrying = true
			resources.remove_child(loot)
			loot.queue_free()

	for index in range(players.size()):
		var player := players[index]
		if player.carrying and banks[index].contains_player(player):
			player.carrying = false
			scores[index] += 1
			if scores[index] >= target_score:
				playing = false
				ui.show_victory(player)
				return

	spawn_left -= delta
	if spawn_left <= 0.0:
		spawn_left += spawn_interval
		_spawn_central_loot()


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
	spawn_left = spawn_interval
	for index in range(opening_loot):
		_spawn_central_loot()
	ui.hide_overlay()
	playing = true


func _spawn_central_loot() -> void:
	var unbanked := resources.get_child_count()
	for player in players:
		unbanked += int(player.carrying)
	if unbanked >= loot_limit:
		return

	var zone := arena.spawn_zone.grow(-19)
	for attempt in range(32):
		var point := Vector2(
			randf_range(zone.position.x, zone.end.x),
			randf_range(zone.position.y, zone.end.y)
		)
		var clear := true
		for loot: LobangLoot in resources.get_children():
			if loot.position.distance_squared_to(point) < 36.0 * 36.0:
				clear = false
				break
		if clear:
			_add_loot(point)
			return


func _add_loot(point: Vector2) -> LobangLoot:
	var loot := LOOT.instantiate() as LobangLoot
	loot.position = point
	resources.add_child(loot)
	return loot


func _on_loot_dropped(player: LobangPlayer) -> void:
	var bounds := LobangArena.FLOOR.grow(-13)
	var point := player.position.clamp(bounds.position, bounds.end)
	var loot := _add_loot(point)
	loot.blocked_player = player
	loot.lock_left = drop_lockout


func _on_detonated(player: LobangPlayer, power: float, overcharged: bool) -> void:
	var blast := BANG.instantiate() as LobangBang
	blast.position = player.position
	blast.radius = player.radius_at(power)
	if overcharged:
		blast.color = Color("#ff635e")
	effects.add_child(blast)
	shake = maxf(shake, lerpf(3.0, 10.0, power))
	blast_sound.pitch_scale = lerpf(1.18, 0.8, power)
	blast_sound.play()

	# Overcharging misfires on the user; releasing deliberately attacks the opponent.
	if overcharged:
		return
	for hit in blast.hit_bodies(player):
		var opponent := hit.collider as LobangPlayer
		if opponent == null or banks[opponent.player_number - 1].contains_player(opponent):
			continue
		var direction := player.position.direction_to(opponent.position)
		if direction.is_zero_approx():
			direction = Vector2.RIGHT if player.player_number == 1 else Vector2.LEFT
		opponent.receive_bang(direction * lerpf(player.min_knockback, player.max_knockback, power))
