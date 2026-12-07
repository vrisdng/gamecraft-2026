class_name LobangLoot
extends Area2D

var blocked_player: LobangPlayer
var lock_left := 0.0


func can_pick_up(player: LobangPlayer) -> bool:
	return (player != blocked_player or lock_left <= 0.0) and overlaps_body(player)


func _draw() -> void:
	draw_rect(Rect2(-9, -7, 18, 18), Color("#8e6127"))
	draw_rect(Rect2(-9, -10, 18, 18), Color("#ffcd53"))
	draw_rect(Rect2(-5, -6, 10, 10), Color("#fff0a6"), false, 2)
