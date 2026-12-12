class_name LobangLoot
extends Area2D

## Who lost it last (knocked off, misfire, barrel).
var blocked_player: LobangPlayer
## Seconds before each player (index player_number - 1) may pick it up, and the full times for the countdown rings
## (user 12-09: knocked-off parts sometimes landed at someone's feet and were gone at once). The match sets them.
var locks := PackedFloat32Array([0.0, 0.0])
var lock_totals := PackedFloat32Array([0.0, 0.0])
## The lock of the one who lost it (older code reads and sets this).
var lock_left: float:
	get:
		return lock_for(blocked_player) if blocked_player != null else 0.0
	set(value):
		if blocked_player != null:
			locks[blocked_player.player_number - 1] = value
var carrier: LobangPlayer
var velocity := Vector2.ZERO
## A magnet is pulling it (MAG item or the robot's MAGNET, user 12-12): it flies, so lava doesn't take it, and if
## the pull stops over lava it keeps coming to fly_to until it is over floor (fly_over: seconds over lava so far).
var fly_to: LobangPlayer
var fly_left := 0.0
var fly_over := 0.0
var final_gold := false
var reveal_left := 1.0
var origin := Vector2.ZERO
## Which of arena.spawn_zones it appeared in (the refill it triggers goes to a random other zone).
var zone := 0
var refill_triggered := false
## Stuck parts (user 12-11): stuck nose-first in the ground or under a heap of wreckage. A stuck part can't be picked
## up and doesn't move; tapping BANG next to it pulls at it (LobangMatch: mash_target, _on_mashed).
enum Stuck { NONE, GROUND, RUBBLE }
var stuck := Stuck.NONE
## How far out it is, 0..1: each tap adds 1 / (the tapper's mash_needed, times rubble_mash under rubble). It belongs
## to the part, not to whoever taps, so anyone can finish it off; unpressed it slips back a step at a time.
var mash := 0.0
## The last one who tapped it, seconds since then, and taps so far (the art counts chunks and flashes by it).
var mash_by: LobangPlayer
var mash_idle := 0.0
var mash_taps := 0


## How close a player's centre has to be to pick it up.
const REACH := 28.0
## Graybox placeholder for a piece of spaceship wreckage (12-09: it replaces the gold): a torn hull panel with a
## stripe and rivets, so it reads as a machine part and not a rock. Also used, scaled down, over a carrier's head.
## Ring colours for the lock countdown: blue player, orange player (graybox team colours).
const LOCK_COLORS := [Color("#61bfff"), Color(1, 0.592, 0.349)]
const WRECK := [Vector2(-11, -4), Vector2(-4, -11), Vector2(3, -8), Vector2(8, -10), Vector2(11, -1), Vector2(6, 9), Vector2(-3, 11), Vector2(-10, 5)]


func can_pick_up(player: LobangPlayer) -> bool:
	return stuck == Stuck.NONE and reveal_left <= 0.0 and lock_for(player) <= 0.0 and player.position.distance_squared_to(position) <= REACH * REACH


func lock_for(player: LobangPlayer) -> float:
	var index := player.player_number - 1
	return locks[index] if index >= 0 and index < locks.size() else 0.0


func lock_player(index: int, seconds: float) -> void:
	locks[index] = seconds
	lock_totals[index] = seconds


func tick_locks(delta: float) -> void:
	for index in range(locks.size()):
		locks[index] = maxf(0.0, locks[index] - delta)


func locked() -> bool:
	for left in locks:
		if left > 0.0:
			return true
	return false


func _draw() -> void:
	if reveal_left > 0.0:
		var color := Color("#fff5ad") if final_gold else Color("#d7e0ea")
		draw_arc(Vector2.ZERO, 14 + 10 * reveal_left, 0, TAU, 32, Color(color, 0.5 + 0.5 * absf(sin(reveal_left * 22))), 3, true)
		return
	if final_gold:
		draw_circle(Vector2.ZERO, 17, Color("#fff5ad"), false, 2, true)
	# Locked: the part blinks, and a ring per player who can't take it yet runs down in their colour.
	self_modulate.a = 1.0
	if locked():
		var slowest := 0.0
		for left in locks:
			slowest = maxf(slowest, left)
		self_modulate.a = 0.45 + 0.55 * absf(cos(slowest * 11.0))
		for index in range(locks.size()):
			if locks[index] <= 0.0:
				continue
			var share := locks[index] / maxf(lock_totals[index], 0.01)
			draw_arc(Vector2.ZERO, 17.0 + 5.0 * index, -PI / 2.0, -PI / 2.0 + TAU * share, 24, LOCK_COLORS[index % LOCK_COLORS.size()], 3.0, true)
	draw_wreck(self, Vector2.ZERO, 1.0)


static func draw_wreck(canvas: CanvasItem, at: Vector2, size: float) -> void:
	var points := PackedVector2Array()
	for point: Vector2 in WRECK:
		points.append(at + point * size)
	var closed := points.duplicate()
	closed.append(points[0])
	canvas.draw_colored_polygon(points, Color("#d7e0ea"))
	canvas.draw_line(at + Vector2(-9, 2) * size, at + Vector2(4, -9) * size, Color("#ff9f43"), 3.0 * size)
	canvas.draw_polyline(closed, Color("#4f5e70"), maxf(1.0, 2.0 * size), true)
	for rivet in [Vector2(-5, 6), Vector2(5, 4)]:
		canvas.draw_circle(at + rivet * size, maxf(1.0, 1.6 * size), Color("#4f5e70"))
