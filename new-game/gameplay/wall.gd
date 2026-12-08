class_name LobangWall
extends StaticBody2D

## One wall in the graybox map. Steel never breaks, a thick wall has 3 layers, a brick wall and a crate break on any hit.
## A thick wall may have a slit (two pieces with a gap) that only the small character fits through.
## A gate is steel that the switch in the gold court opens and closes.
## A swing door (corner door) is one unbreakable panel on a hinge pillar; a blast swings it to its other frame.

signal broken(wall: LobangWall, from: Vector2)

enum Kind { STEEL, THICK, BRICK, CRATE, GATE, SWING }

const THICK_LAYERS := 3

var kind := Kind.STEEL
var pieces: Array[Rect2] = []
var hp := 1
var alive := true
var open := false
var flash := 0.0
## Swing door only: the hinge pillar it turns around.
var hinge := Vector2.ZERO
var _shapes: Array[CollisionShape2D] = []


func setup(wall_kind: int, wall_pieces: Array[Rect2]) -> LobangWall:
	kind = wall_kind
	pieces = wall_pieces
	hp = THICK_LAYERS if kind == Kind.THICK else 1
	collision_layer = 1
	collision_mask = 0
	for rect in pieces:
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collider.shape = shape
		collider.position = rect.get_center()
		add_child(collider)
		_shapes.append(collider)
	return self


func breakable() -> bool:
	return kind == Kind.THICK or kind == Kind.BRICK or kind == Kind.CRATE


func blocks() -> bool:
	return alive and not (kind == Kind.GATE and open)


## Swing door: move the panel to a new frame.
func set_pieces(new_pieces: Array[Rect2]) -> void:
	pieces = new_pieces
	for index in range(mini(pieces.size(), _shapes.size())):
		var shape := RectangleShape2D.new()
		shape.size = pieces[index].size
		_shapes[index].set_deferred("shape", shape)
		_shapes[index].set_deferred("position", pieces[index].get_center())
	flash = 0.18
	queue_redraw()


func center() -> Vector2:
	var box := pieces[0]
	for rect in pieces:
		box = box.merge(rect)
	return box.get_center()


## counts: 1 for a light/medium BANG, 2 for a full or PERFECT BANG. layers: how many layers of a thick wall one count removes.
## Returns true if the wall broke.
func take_hit(counts: int, layers: int, from: Vector2) -> bool:
	if not alive or not breakable():
		return false
	flash = 0.18
	if kind == Kind.BRICK and layers <= 0:
		# The agile character can't break brick walls either (user, 12-08).
		queue_redraw()
		return false
	if kind == Kind.THICK:
		var damage := counts * layers
		if damage <= 0:
			queue_redraw()
			return false
		hp -= damage
		if hp > 0:
			queue_redraw()
			return false
	_break(from)
	return true


## Barrels shatter any breakable wall outright.
func shatter(from: Vector2) -> bool:
	if not alive or not breakable():
		return false
	_break(from)
	return true


func set_open(value: bool) -> void:
	open = value
	for collider in _shapes:
		collider.set_deferred("disabled", open)
	queue_redraw()


func _break(from: Vector2) -> void:
	alive = false
	hp = 0
	for collider in _shapes:
		collider.set_deferred("disabled", true)
	broken.emit(self, from)
	queue_redraw()


func _process(delta: float) -> void:
	if flash > 0.0:
		flash = maxf(0.0, flash - delta)
		queue_redraw()


func _draw() -> void:
	if not alive:
		return
	var lit := flash > 0.0
	for rect in pieces:
		match kind:
			Kind.STEEL:
				draw_rect(rect, Color("#5d6b7b"))
				draw_rect(rect.grow(-2), Color("#7d8c9c"), false, 2)
			Kind.THICK:
				draw_rect(rect, Color("#8f7b5f") if lit else Color("#6f5f4a"))
				draw_rect(rect, Color("#b39a74"), false, 2)
				_draw_layers(rect)
			Kind.BRICK:
				draw_rect(rect, Color("#c79a74") if lit else Color("#a5795a"))
				_draw_brick_joints(rect)
			Kind.CRATE:
				draw_rect(rect, Color("#b08a4e") if lit else Color("#8c6a39"))
				draw_rect(rect.grow(-2), Color("#d1ab6c"), false, 2)
				draw_line(rect.position + Vector2(4, 4), rect.end - Vector2(4, 4), Color("#d1ab6c"), 2)
				draw_line(Vector2(rect.position.x + 4, rect.end.y - 4), Vector2(rect.end.x - 4, rect.position.y + 4), Color("#d1ab6c"), 2)
			Kind.SWING:
				draw_rect(rect, Color("#8fa8c2") if lit else Color("#6d86a0"))
				draw_rect(rect.grow(-2), Color("#c4d6ea"), false, 2)
				draw_circle(hinge, 6, Color("#c4d6ea"))
			Kind.GATE:
				if open:
					draw_rect(rect, Color("#e8c15a", 0.25), false, 1)
				else:
					var horizontal := rect.size.x > rect.size.y
					var length := rect.size.x if horizontal else rect.size.y
					var dash := 8.0
					var at := 0.0
					while at < length:
						var seg := Rect2(rect.position + (Vector2(at, 0) if horizontal else Vector2(0, at)), Vector2(minf(dash, length - at), rect.size.y) if horizontal else Vector2(rect.size.x, minf(dash, length - at)))
						draw_rect(seg, Color("#e8c15a"))
						at += dash * 2.0
					draw_rect(rect, Color("#e8c15a"), false, 1)


# One bar per remaining layer, so a thick wall shows at a glance how many hits it has left.
func _draw_layers(rect: Rect2) -> void:
	var horizontal := rect.size.x >= rect.size.y
	for index in range(hp):
		var t := (index + 1.0) / (THICK_LAYERS + 1.0)
		if horizontal:
			var y := rect.position.y + rect.size.y * t
			draw_line(Vector2(rect.position.x + 4, y), Vector2(rect.end.x - 4, y), Color("#f1dcb4"), 2)
		else:
			var x := rect.position.x + rect.size.x * t
			draw_line(Vector2(x, rect.position.y + 4), Vector2(x, rect.end.y - 4), Color("#f1dcb4"), 2)


func _draw_brick_joints(rect: Rect2) -> void:
	var joint := Color("#7a5640")
	var horizontal := rect.size.x >= rect.size.y
	var length := rect.size.x if horizontal else rect.size.y
	var at := 16.0
	while at < length:
		if horizontal:
			draw_line(Vector2(rect.position.x + at, rect.position.y), Vector2(rect.position.x + at, rect.end.y), joint, 1)
		else:
			draw_line(Vector2(rect.position.x, rect.position.y + at), Vector2(rect.end.x, rect.position.y + at), joint, 1)
		at += 16.0
	if horizontal:
		draw_line(Vector2(rect.position.x, rect.get_center().y), Vector2(rect.end.x, rect.get_center().y), joint, 1)
	else:
		draw_line(Vector2(rect.get_center().x, rect.position.y), Vector2(rect.get_center().x, rect.end.y), joint, 1)
