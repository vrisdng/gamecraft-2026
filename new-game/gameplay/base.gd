class_name LobangBase
extends Area2D

@export var team_color := Color("#61bfff")
@export var bank_label := "BLUE BASE"

## The rocket in this base (12-09: wreckage replaces gold). Every part banked adds one piece, engine first and nose
## last; the first full rocket wins. The match keeps these in step with the score.
var parts_built := 0
var parts_total := 5

@onready var collision: CollisionShape2D = $CollisionShape2D


func contains_player(player: LobangPlayer) -> bool:
	# Use the player's center so the visible bank line matches immunity and scoring.
	return _bounds().has_point(collision.to_local(player.global_position))


# The bank in the parent's coordinates (World/Arena shares its origin with World/Resources).
func area_rect() -> Rect2:
	var bounds := _bounds()
	return Rect2(position + collision.position + bounds.position, bounds.size)


func _bounds() -> Rect2:
	var size := (collision.shape as RectangleShape2D).size
	return Rect2(-size * 0.5, size)


func set_rocket(built: int, total: int) -> void:
	if built == parts_built and total == parts_total:
		return
	parts_built = built
	parts_total = total
	queue_redraw()


func _draw() -> void:
	var bounds := _bounds()
	var font := ThemeDB.fallback_font
	draw_rect(bounds, Color(team_color, 0.11))
	draw_rect(bounds.grow(-1), Color(team_color, 0.6), false, 2)
	var heading := "%s  •  SAFE ZONE" % bank_label
	if font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > bounds.size.x - 8:
		heading = bank_label
	draw_string(font, Vector2(bounds.position.x, bounds.position.y + 15), heading, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, 12, team_color)
	_draw_rocket(Rect2(bounds.position + Vector2(8, 20), bounds.size - Vector2(16, 26)))


## Graybox placeholder: a rocket lying along the base's long side (nose up in a tall base, nose right in a wide one),
## cut into parts_total pieces. Built pieces are filled; the rest are faint outlines. A full rocket gets a flame.
func _draw_rocket(area: Rect2) -> void:
	var upright := area.size.y >= area.size.x
	var length := area.size.y if upright else area.size.x
	var room := area.size.x if upright else area.size.y
	var thick := minf(room, minf(48.0, length / 4.0))
	length = minf(length, thick * 6.5)
	var total := maxi(parts_total, 1)
	draw_set_transform(area.get_center(), 0.0 if upright else PI / 2.0)
	var width := thick * 0.56
	var nozzle := thick * 0.22
	var part := (length - nozzle) / total
	var bottom := length / 2.0 - nozzle
	var fill := team_color.darkened(0.12)
	var edge := team_color.lightened(0.55)
	var ghost := Color(team_color, 0.32)
	for index in range(total):
		var built := index < parts_built
		var low := bottom - index * part
		var high := low - part
		var outline := PackedVector2Array()
		if index == total - 1:
			# Nose cone: straight sides for the first quarter, then curving in to the tip.
			for step in range(9):
				var s := step / 8.0
				outline.append(Vector2(-width / 2.0 * (1.0 - pow(s, 1.8)), low - s * part))
			for step in range(7, -1, -1):
				var s := step / 8.0
				outline.append(Vector2(width / 2.0 * (1.0 - pow(s, 1.8)), low - s * part))
		else:
			outline = PackedVector2Array([Vector2(-width / 2.0, low), Vector2(-width / 2.0, high), Vector2(width / 2.0, high), Vector2(width / 2.0, low)])
		var pieces: Array[PackedVector2Array] = [outline]
		if index == 0:
			# Engine: fins on both sides and the nozzle under it.
			var fin_top := low - part * 0.6
			pieces.append(PackedVector2Array([Vector2(-width / 2.0, fin_top), Vector2(-thick / 2.0, low + nozzle * 0.7), Vector2(-width / 2.0, low)]))
			pieces.append(PackedVector2Array([Vector2(width / 2.0, fin_top), Vector2(width / 2.0, low), Vector2(thick / 2.0, low + nozzle * 0.7)]))
			pieces.append(PackedVector2Array([Vector2(-width * 0.3, low), Vector2(width * 0.3, low), Vector2(width * 0.4, low + nozzle), Vector2(-width * 0.4, low + nozzle)]))
		for shape in pieces:
			var closed := shape.duplicate()
			closed.append(shape[0])
			if built:
				draw_colored_polygon(shape, fill)
				draw_polyline(closed, edge, 2.0, true)
			else:
				draw_polyline(closed, ghost, 1.5, true)
		if total >= 3 and index == total / 2:
			draw_circle(Vector2(0, (low + high) / 2.0), width * 0.22, Color("#cfe9ff") if built else ghost, built)
	if parts_built >= total:
		var flame := bottom + nozzle
		draw_colored_polygon(PackedVector2Array([Vector2(-width * 0.38, flame), Vector2(width * 0.38, flame), Vector2(0, flame + thick * 0.6)]), Color("#ffb347"))
		draw_colored_polygon(PackedVector2Array([Vector2(-width * 0.2, flame), Vector2(width * 0.2, flame), Vector2(0, flame + thick * 0.35)]), Color("#fff0a6"))
	draw_set_transform(Vector2.ZERO)
