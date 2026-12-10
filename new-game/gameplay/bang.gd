class_name LobangBang
extends Area2D

const DURATION := 0.42

var radius := 65.0
var color := Color("#ffd45d")
var caption := "BANG!"
var facing := Vector2.ZERO
## A straight-line BANG (user 12-09): a strip along facing, from beam_back behind position (where the lunge
## started) to beam_tip past it, beam_width wide. beam_width 0 means a round blast (barrels, misfires, captions).
var beam_back := 0.0
var beam_tip := 0.0
var beam_width := 0.0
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
	if beam_width > 0.0 and facing != Vector2.ZERO:
		_draw_beam(progress, fade)
		return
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


## The strip flashes at full width, then thins out and fades; sparks fly off its far end.
func _draw_beam(progress: float, fade: float) -> void:
	draw_set_transform(Vector2.ZERO, facing.angle())
	var length := beam_back + beam_tip
	var half := beam_width * 0.5
	var body := Rect2(-beam_back, -half, length, beam_width)
	draw_rect(body, Color(color, fade * 0.22))
	var core := half * lerpf(1.0, 0.25, progress)
	draw_rect(Rect2(-beam_back, -core, length, core * 2.0), Color(color, fade * 0.55))
	draw_rect(body, Color(color, fade), false, 4 * fade + 1)
	# The leading edge pushes on a little as it fades.
	var front := beam_tip + 14.0 * progress
	draw_line(Vector2(front, -half), Vector2(front, half), Color(color, fade), 5 * fade + 1, true)
	for spark in _sparks:
		if spark.x < 0.2:
			continue
		var point := Vector2(beam_tip + spark.x * 36.0 * progress, spark.y * half * 1.3)
		draw_rect(Rect2(point - Vector2(3, 3), Vector2(6, 6) * fade), Color(color, fade))
	draw_set_transform(Vector2.ZERO)
	var origin := Vector2(-47, -24 - 30 * progress)
	var font := ThemeDB.fallback_font
	draw_string_outline(font, origin, caption, HORIZONTAL_ALIGNMENT_CENTER, 94, 26, 8, Color("#111827", fade))
	draw_string(font, origin, caption, HORIZONTAL_ALIGNMENT_CENTER, 94, 26, Color(color, fade))
