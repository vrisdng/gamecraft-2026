class_name LobangPlayer
extends CharacterBody2D

signal detonated(player: LobangPlayer, power: float, overcharged: bool)
signal loot_dropped(player: LobangPlayer)

@export_range(1, 2) var player_number := 1
@export var team_color := Color("#61bfff")

@export_group("Movement")
@export var move_speed := 215.0
@export var carry_speed := 142.0
@export var knockback_deceleration := 1050.0

@export_group("BANG")
@export var min_radius := 65.0
@export var max_radius := 180.0
@export var full_charge_time := 1.5
@export var overcharge_time := 2.0
@export var min_knockback := 250.0
@export var max_knockback := 650.0
@export var full_charge_speed_scale := 0.35
@export var cooldown_duration := 1.2
@export var hit_stun_duration := 0.35
@export var self_stun_duration := 0.75

var carrying := false
var charging := false
var charge_time := 0.0
var cooldown_left := 0.0
var stun_left := 0.0
var knockback := Vector2.ZERO

var _bang_action: StringName
var _move_actions: Array[StringName] = []
var _bang_edges: Array[bool] = []


func _ready() -> void:
	var prefix := "p%d_" % player_number
	_bang_action = StringName(prefix + "bang")
	for suffix in ["left", "right", "up", "down"]:
		_move_actions.append(StringName(prefix + suffix))


func record_input(event: InputEvent) -> void:
	if event.is_action_pressed(_bang_action):
		_bang_edges.append(true)
	elif event.is_action_released(_bang_action):
		_bang_edges.append(false)


func reset_at(spawn_position: Vector2) -> void:
	position = spawn_position
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	carrying = false
	charging = false
	charge_time = 0.0
	cooldown_left = 0.0
	stun_left = 0.0
	_bang_edges.clear()
	queue_redraw()


func charge_fraction() -> float:
	return clampf(charge_time / maxf(full_charge_time, 0.01), 0.0, 1.0)


func radius_at(power: float) -> float:
	return lerpf(min_radius, max_radius, power)


func step(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)
	stun_left = maxf(0.0, stun_left - delta)

	for pressed in _bang_edges:
		if pressed and cooldown_left == 0.0 and stun_left == 0.0:
			charging = true
			charge_time = 0.0
		elif not pressed and charging:
			_detonate(false)
	_bang_edges.clear()

	if charging:
		charge_time += delta
		if charge_time >= overcharge_time:
			_detonate(true)

	var movement := Vector2.ZERO
	if stun_left == 0.0:
		movement = Input.get_vector(
			_move_actions[0], _move_actions[1], _move_actions[2], _move_actions[3]
		)
	var speed := carry_speed if carrying else move_speed
	if charging:
		speed *= lerpf(1.0, full_charge_speed_scale, charge_fraction())
	velocity = movement * speed + knockback
	move_and_slide()
	knockback = knockback.move_toward(Vector2.ZERO, knockback_deceleration * delta)
	queue_redraw()


func receive_bang(impulse: Vector2) -> void:
	charging = false
	charge_time = 0.0
	_bang_edges.clear()
	stun_left = hit_stun_duration
	knockback = impulse
	_drop_loot()


func _detonate(overcharged: bool) -> void:
	var power := charge_fraction()
	charging = false
	charge_time = 0.0
	cooldown_left = cooldown_duration
	if overcharged:
		stun_left = self_stun_duration
		_drop_loot()
	detonated.emit(self, power, overcharged)


func _drop_loot() -> void:
	if carrying:
		carrying = false
		loot_dropped.emit(self)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var warning := charging and charge_time >= overcharge_time * 0.8
	var charge_color := Color("#ff635e") if warning else Color("#ffd45d")
	var offset := Vector2(sin(charge_time * 95.0) * 3.0, 0) if warning else Vector2.ZERO

	if charging:
		var radius := radius_at(charge_fraction())
		draw_circle(Vector2.ZERO, radius, Color(charge_color, 0.10))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 80, charge_color, 2, true)
		draw_rect(Rect2(-21, -33, 42, 5), Color("#101722"))
		draw_rect(Rect2(-21, -33, 42 * charge_fraction(), 5), charge_color)

	var box := Rect2(offset - Vector2(17, 17), Vector2(34, 34))
	draw_rect(Rect2(box.position + Vector2(0, 4), box.size), Color("#0b111a"))
	draw_rect(box, team_color.lightened(0.45) if stun_left > 0 else team_color)
	draw_rect(box.grow(-3), team_color.darkened(0.4), false, 2)
	draw_string(font, offset + Vector2(-10, 6), "P%d" % player_number, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#101722"))
	if carrying:
		draw_rect(Rect2(-7, -53, 14, 14), Color("#ffcf59"))
		draw_rect(Rect2(-7, -53, 14, 14), Color("#fff0a6"), false, 2)
	if stun_left > 0:
		draw_string(font, Vector2(-6, -23), "✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#fff0a6"))
