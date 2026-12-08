class_name LobangLoot
extends Area2D

var blocked_player: LobangPlayer
var lock_left := 0.0
var carrier: LobangPlayer
var velocity := Vector2.ZERO
var final_gold := false
var reveal_left := 1.0
var origin := Vector2.ZERO
## Which of arena.spawn_zones it appeared in (the refill it triggers goes to a random other zone).
var zone := 0
var refill_triggered := false


## How close a player's centre has to be to pick it up.
const REACH := 28.0


func can_pick_up(player: LobangPlayer) -> bool:
	return reveal_left <= 0.0 and (player != blocked_player or lock_left <= 0.0) and player.position.distance_squared_to(position) <= REACH * REACH


func _draw() -> void:
	if reveal_left > 0.0:
		var color := Color("#fff5ad") if final_gold else Color("#ffcd53")
		draw_arc(Vector2.ZERO, 14 + 10 * reveal_left, 0, TAU, 32, Color(color, 0.5 + 0.5 * absf(sin(reveal_left * 22))), 3, true)
		return
	if final_gold:
		draw_circle(Vector2.ZERO, 16, Color("#fff5ad"), false, 2, true)
	draw_rect(Rect2(-9, -10, 18, 18), Color("#ffcd53"))
	draw_rect(Rect2(-5, -6, 10, 10), Color("#fff0a6"), false, 2)
