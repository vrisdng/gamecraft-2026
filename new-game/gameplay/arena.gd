class_name LobangArena
extends Node2D

const FLOOR := Rect2(32, 112, 1056, 468)

var barrels: Array[Vector2] = []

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

	draw_rect(PIT, Color("#070b12"))
	draw_rect(PIT, Color("#9b6540"), false, 2)
	draw_string(font, PIT.position + Vector2(0, 37), "PIT", HORIZONTAL_ALIGNMENT_CENTER, PIT.size.x, 15, Color("#d7a17f"))
	for wall: Rect2 in WALLS:
		draw_rect(wall, Color("#54697e"))
		draw_rect(wall.grow(-3), Color("#35465b"), false, 2)

	for barrel in barrels:
		draw_rect(Rect2(barrel - Vector2(12, 15), Vector2(24, 30)), Color("#a44736"))
		draw_rect(Rect2(barrel - Vector2(12, 4), Vector2(24, 8)), Color("#ffc577"))
		draw_rect(Rect2(barrel - Vector2(12, 15), Vector2(24, 30)), Color("#ff9371"), false, 2)


const PIT := Rect2(505, 424, 110, 62)
const WALLS := [Rect2(389, 216, 24, 91), Rect2(707, 385, 24, 91)]
const BARREL_POINTS := [Vector2(427, 444), Vector2(693, 248)]


func _ready() -> void:
	for rect: Rect2 in WALLS:
		var wall := StaticBody2D.new()
		wall.position = rect.get_center()
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collider.shape = shape
		wall.add_child(collider)
		add_child(wall)


func can_spawn_at(point: Vector2) -> bool:
	if PIT.grow(22).has_point(point):
		return false
	for wall: Rect2 in WALLS:
		if wall.grow(25).has_point(point):
			return false
	for barrel: Vector2 in BARREL_POINTS:
		if barrel.distance_to(point) < 30.0:
			return false
	return true
