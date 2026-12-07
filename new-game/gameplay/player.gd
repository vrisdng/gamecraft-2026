class_name LobangPlayer
extends CharacterBody2D

signal detonated(player: LobangPlayer, power: float, overcharged: bool, perfect: bool, facing: Vector2)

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

@export var dash_speed := 600.0
@export var dash_duration := 0.13
@export var dash_cooldown := 1.0
@export var perfect_window := 0.12
@export var cancel_cooldown := 0.45

var inventory: Array[Area2D] = []
var facing := Vector2.RIGHT
var dash_left := 0.0
var dash_ready_in := 0.0
var boost_left := 0.0
var charging := false
var charge_time := 0.0
var cooldown_left := 0.0
var stun_left := 0.0
var knockback := Vector2.ZERO

var _bang_action: StringName
var _move_actions: Array[StringName] = []
var _actions: Array[StringName] = []
var _dash_action: StringName
var _cancel_action: StringName


func _ready() -> void:
	var prefix := "p%d_" % player_number
	_bang_action = StringName(prefix + "bang")
	_dash_action = StringName(prefix + "dash")
	_cancel_action = StringName(prefix + "cancel")
	for suffix in ["left", "right", "up", "down"]:
		_move_actions.append(StringName(prefix + suffix))


func record_input(event: InputEvent) -> void:
	if event.is_action_pressed(_bang_action):
		_actions.append(&"charge")
	elif event.is_action_released(_bang_action):
		_actions.append(&"release")
	elif event.is_action_pressed(_dash_action):
		_actions.append(&"dash")
	elif event.is_action_pressed(_cancel_action):
		_actions.append(&"cancel")


func reset_at(spawn_position: Vector2) -> void:
	position = spawn_position
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	inventory.clear()
	facing = Vector2.RIGHT if player_number == 1 else Vector2.LEFT
	dash_left = 0.0
	dash_ready_in = 0.0
	boost_left = 0.0
	charging = false
	charge_time = 0.0
	cooldown_left = 0.0
	stun_left = 0.0
	_actions.clear()
	queue_redraw()


func charge_fraction() -> float:
	return clampf(charge_time / maxf(full_charge_time, 0.01), 0.0, 1.0)


func radius_at(power: float) -> float:
	return lerpf(min_radius, max_radius, power)


func step(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)
	stun_left = maxf(0.0, stun_left - delta)

	dash_ready_in = maxf(0.0, dash_ready_in - delta)
	boost_left = maxf(0.0, boost_left - delta)
	var movement := Input.get_vector(
		_move_actions[0], _move_actions[1], _move_actions[2], _move_actions[3]
	)
	if movement != Vector2.ZERO and stun_left == 0.0 and dash_left == 0.0:
		facing = movement.normalized()

	for action in _actions:
		match action:
			&"charge":
				if cooldown_left == 0.0 and stun_left == 0.0:
					charging = true
					charge_time = 0.0
			&"release":
				if charging:
					if stun_left == 0.0:
						_detonate(false)
					else:
						interrupt_charge()
			&"cancel":
				if charging:
					interrupt_charge()
					cooldown_left = cancel_cooldown
			&"dash":
				if dash_ready_in == 0.0 and stun_left == 0.0:
					dash_left = dash_duration
					dash_ready_in = dash_cooldown
	_actions.clear()

	if charging:
		charge_time += delta
		if charge_time >= overcharge_time:
			_detonate(true)

	var speed := move_speed if inventory.is_empty() else carry_speed * pow(0.8, inventory.size() - 1)
	if charging:
		speed *= lerpf(1.0, full_charge_speed_scale, charge_fraction())
	if boost_left > 0.0:
		speed *= 1.35
	velocity = knockback
	if stun_left == 0.0:
		velocity += facing * dash_speed if dash_left > 0.0 else movement * speed
	dash_left = maxf(0.0, dash_left - delta)
	move_and_slide()
	knockback = knockback.move_toward(Vector2.ZERO, knockback_deceleration * delta)
	queue_redraw()


func interrupt_charge() -> void:
	charging = false
	charge_time = 0.0


func receive_bang(impulse: Vector2, stun: float, interrupt: bool) -> void:
	if interrupt:
		interrupt_charge()
		_actions.clear()
	if stun > 0.0:
		dash_left = 0.0
		stun_left = maxf(stun_left, stun)
	knockback += impulse


func _detonate(overcharged: bool) -> void:
	var power := charge_fraction()
	var perfect := not overcharged and charge_time >= full_charge_time - perfect_window and charge_time < full_charge_time
	interrupt_charge()
	cooldown_left = cooldown_duration * (0.65 if perfect else 1.0)
	if overcharged:
		stun_left = self_stun_duration
	detonated.emit(self, power, overcharged, perfect, facing)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var warning := charging and charge_time >= overcharge_time * 0.8
	var perfect := charging and charge_time >= full_charge_time - perfect_window and charge_time < full_charge_time
	var charge_color := Color("#ff635e") if warning else Color("#ffd45d")
	if perfect:
		charge_color = Color("#80edff")
	var offset := Vector2(sin(charge_time * 95.0) * 3.0, 0) if warning else Vector2.ZERO

	if charging:
		var radius := radius_at(charge_fraction())
		var angle := facing.angle()
		if charge_fraction() >= 1.0:
			draw_arc(Vector2.ZERO, radius, angle - PI / 3, angle + PI / 3, 40, charge_color, 3, true)
			for edge in [-PI / 3, PI / 3]:
				draw_line(Vector2.ZERO, Vector2.from_angle(angle + edge) * radius, charge_color, 2)
		else:
			draw_arc(Vector2.ZERO, radius, 0, TAU, 80, charge_color, 2, true)
		draw_rect(Rect2(-21, -33, 42, 5), Color("#101722"))
		draw_rect(Rect2(-21, -33, 42 * charge_fraction(), 5), charge_color)

	var box := Rect2(offset - Vector2(17, 17), Vector2(34, 34))
	draw_rect(Rect2(box.position + Vector2(0, 4), box.size), Color("#0b111a"))
	draw_rect(box, team_color.lightened(0.45) if stun_left > 0 else team_color)
	draw_rect(box.grow(-3), team_color.darkened(0.4), false, 2)
	draw_string(font, offset + Vector2(-10, 6), "P%d" % player_number, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#101722"))
	draw_line(facing * 18.0, facing * 23.0, team_color, 3)
	for index in range(inventory.size()):
		var gold := Rect2(-8 * inventory.size() + index * 16, -53, 13, 13)
		var item := inventory[index]
		var fuse: float = item.get("fuse")
		draw_rect(gold, Color("#ff635e") if fuse >= 0.0 else Color("#ffcf59"))
		if fuse >= 0.0:
			draw_string(font, gold.position + Vector2(-5, -4), "%.1f" % fuse, HORIZONTAL_ALIGNMENT_CENTER, 23, 11, Color("#ff958b"))
		draw_rect(gold, Color("#fff0a6"), false, 1)
	if stun_left > 0:
		draw_string(font, Vector2(-6, -23), "✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#fff0a6"))
