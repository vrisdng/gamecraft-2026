class_name LobangBase
extends Area2D

@export var team_color := Color("#61bfff")
@export var bank_label := "BLUE BANK"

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


func _draw() -> void:
	var bounds := _bounds()
	var font := ThemeDB.fallback_font
	draw_rect(bounds, Color(team_color, 0.11))
	draw_rect(bounds.grow(-1), Color(team_color, 0.6), false, 2)
	draw_string(font, Vector2(bounds.position.x, bounds.position.y + 29), bank_label, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, 17, team_color)
	draw_string(font, Vector2(bounds.position.x, bounds.end.y - 19), "SAFE ZONE", HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, 13, team_color)
