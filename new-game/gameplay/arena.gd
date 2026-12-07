class_name LobangArena
extends Node2D

const FLOOR := Rect2(32, 112, 1056, 468)

@export var spawn_zone := Rect2(460, 182, 200, 344)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(FLOOR.grow(4), Color("#344457"), false, 2)
	draw_rect(FLOOR, Color("#151e2b"))
	for x in range(56, 1088, 32):
		for y in range(134, 580, 32):
			draw_circle(Vector2(x, y), 1, Color("#334154"))
	draw_rect(spawn_zone, Color("#4a3b26"), false, 2)
	draw_rect(spawn_zone.grow(-2), Color("#28261f"))
	draw_string(font, Vector2(460, 163), "GOLD POOL", HORIZONTAL_ALIGNMENT_CENTER, 200, 15, Color("#e8be69"))
