class_name LobangBang
extends Area2D

const DURATION := 0.42

var radius := 65.0
var color := Color("#ffd45d")
var caption := "BANG!"
var facing := Vector2.ZERO
var age := 0.0
var _sparks: PackedVector2Array


func _ready() -> void:
	var blast_shape := CircleShape2D.new()
	blast_shape.radius = radius
	$CollisionShape2D.shape = blast_shape
	for index in range(22):
		var angle := TAU * index / 22.0 + randf_range(-0.12, 0.12)
		_sparks.append(Vector2.from_angle(angle) * randf_range(0.35, 1.05))


func hit_bodies(source: LobangPlayer) -> Array[Dictionary]:
	# Query the Area2D's shape immediately. Cached overlaps arrive on the next step.
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = $CollisionShape2D.shape
	query.transform = global_transform
	query.collision_mask = collision_mask
	query.exclude = [source.get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(query)


func _process(delta: float) -> void:
	age += delta
	if age >= DURATION:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var progress := clampf(age / DURATION, 0.0, 1.0)
	var fade := 1.0 - progress
	var wave := lerpf(6.0, radius, 1.0 - fade * fade)
	var start := 0.0 if facing == Vector2.ZERO else facing.angle() - PI / 3
	var sweep := TAU if facing == Vector2.ZERO else TAU / 3
	if facing == Vector2.ZERO:
		draw_circle(Vector2.ZERO, wave, Color(color, fade * 0.16))
	draw_arc(Vector2.ZERO, wave, start, start + sweep, 70, Color(color, fade), 4 * fade + 1, true)
	for spark in _sparks:
		if facing != Vector2.ZERO and spark.normalized().dot(facing) < 0.5:
			continue
		var point := spark * wave
		draw_rect(Rect2(point - Vector2(3, 3), Vector2(6, 6) * fade), Color(color, fade))
	var origin := Vector2(-47, -24 - 30 * progress)
	var font := ThemeDB.fallback_font
	draw_string_outline(font, origin, caption, HORIZONTAL_ALIGNMENT_CENTER, 94, 26, 8, Color("#111827", fade))
	draw_string(font, origin, caption, HORIZONTAL_ALIGNMENT_CENTER, 94, 26, Color(color, fade))
