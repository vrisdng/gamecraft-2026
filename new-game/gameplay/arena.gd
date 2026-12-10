class_name LobangArena
extends Node2D

## The map in play. Geometry comes from a level file (levels/*.gd, format in levels/README.md); this script only builds it.
## Steel never breaks, thick walls take 3 layers, brick and crates break on any hit. No art: plain shapes only.
## Version-3 pieces (12-08): corner doors (a blast swings them), low walls / serving hatches (people can't pass,
## gold and blasts can), and change slots (mid-match, a slot and its turned twin get the same random piece).

signal wall_added(wall: LobangWall)

## Change slots: first piece this long after the match starts, then one every SLOT_INTERVAL, each flashing SLOT_WARNING first.
## A level can set its own with "slot_first" and "slot_every" (seconds).
const SLOT_FIRST := 25.0
const SLOT_INTERVAL := 15.0
var slot_first := SLOT_FIRST
var slot_every := SLOT_INTERVAL
const SLOT_WARNING := 3.0
const SLOT_PIECES := ["brick", "crate", "barrel"]
const SWING_COOLDOWN := 0.3
## Low walls sit on their own physics layer: players collide with it, blast rays (layer 1) do not see it.
const LOW_WALL_LAYER := 4

## Default field and home width. A level file can set its own "floor" and "homes" (12-08: field enlarged from 1056 x 468).
const DEFAULT_FLOOR := Rect2(32, 112, 1472, 672)
const HOME_WIDTH := 144.0

const STEEL_THICKNESS := 24.0
const THICK_THICKNESS := 24.0
const BRICK_THICKNESS := 16.0
const DOOR_WIDTH := 48.0
const SLIT_WIDTH := 24.0
const GATE_THICKNESS := 16.0
const KINDS := {
	"steel": LobangWall.Kind.STEEL, "thick": LobangWall.Kind.THICK, "brick": LobangWall.Kind.BRICK,
	"crate": LobangWall.Kind.CRATE, "gate": LobangWall.Kind.GATE,
}

var level_path := LobangLevels.LIST[0]
var level_name := ""
var floor_rect := DEFAULT_FLOOR
var homes: Array[Rect2] = []
var center := DEFAULT_FLOOR.get_center()
var gx: Array = []
var gy: Array = []
var pillar := 24.0
var walls: Array[LobangWall] = []
var gates: Array[LobangWall] = []
var pits: Array[Rect2] = []
## Drawing only: outline pieces of the pits (edges not shared with another pit rect) and one box per touching group.
var _pit_edges: Array[PackedVector2Array] = []
var _pit_groups: Array[Rect2] = []
var strips: Array[Dictionary] = []
var labels: Array = []
var barrel_points: Array[Vector2] = []
var barrels: Array[Vector2] = []
var switch_point := DEFAULT_FLOOR.get_center()
## False when the level has no "switch" key: nothing is drawn and nothing can be hit there.
var has_switch := true
var court := Rect2()
var spawn_zone := Rect2(508, 290, 104, 112)
## Gold zones: the level's "spawn_zones", or just spawn_zone. Courts: "courts", or just court.
var spawn_zones: Array[Rect2] = []
var courts: Array[Rect2] = []
var gates_open := true
var corner_doors: Array[Dictionary] = []
var low_walls: Array[Rect2] = []
var slot_pairs: Array[Dictionary] = []
var slot_clock := 0.0
var _next_slot := SLOT_FIRST
var _low_body: StaticBody2D


func _ready() -> void:
	build()


func build() -> void:
	for wall in walls:
		remove_child(wall)
		wall.queue_free()
	walls.clear()
	gates.clear()
	corner_doors.clear()
	low_walls.clear()
	slot_pairs.clear()
	slot_clock = 0.0
	if _low_body != null:
		remove_child(_low_body)
		_low_body.queue_free()
		_low_body = null
	pits.clear()
	strips.clear()
	labels.clear()
	barrel_points.clear()

	var data: Dictionary = load(level_path).DATA
	slot_first = data.get("slot_first", SLOT_FIRST)
	slot_every = data.get("slot_every", SLOT_INTERVAL)
	_next_slot = slot_first
	level_name = data.get("name", level_path.get_file())
	floor_rect = data.get("floor", DEFAULT_FLOOR)
	homes.clear()
	for home in data.get("homes", [
			Rect2(floor_rect.position, Vector2(HOME_WIDTH, floor_rect.size.y)),
			Rect2(floor_rect.end.x - HOME_WIDTH, floor_rect.position.y, HOME_WIDTH, floor_rect.size.y)]):
		homes.append(home)
	center = data.get("center", floor_rect.get_center())
	_fit_outline()
	var grid: Dictionary = data.get("grid", {})
	gx = grid.get("x", [])
	gy = grid.get("y", [])
	pillar = grid.get("pillar", 24.0)
	var turn: bool = data.get("symmetry", "none") == "turn"

	var steel: Array[Rect2] = []
	for x in gx:
		for j in grid.get("pillar_rows", []):
			steel.append(Rect2(Vector2(x, gy[j]) - Vector2(pillar, pillar) * 0.5, Vector2(pillar, pillar)))

	var half: Dictionary = data.get("half", {})
	var fixed: Dictionary = data.get("fixed", {})
	for copy in ([false, true] if turn else [false]):
		_place(half, copy, steel)
	_place(fixed, false, steel)
	_add_wall(LobangWall.Kind.STEEL, steel)
	for entry in half.get("slots", []):
		var point := _slot_point(entry)
		if _in_home(point):
			push_warning("change slot %s is inside a home, skipped" % point)
			continue
		var pair: Array[Vector2] = [point]
		if turn:
			pair.append(_turn_point(point))
		slot_pairs.append(_new_slot_pair(pair, _slot_piece(entry)))
	_pair_fixed_slots(fixed.get("slots", []))
	_build_low_walls()
	_outline_pits()

	has_switch = fixed.has("switch")
	switch_point = fixed.get("switch", center)
	court = fixed.get("court", Rect2())
	spawn_zone = fixed.get("spawn_zone", Rect2(center - Vector2(52, 56), Vector2(104, 112)))
	spawn_zones.assign(fixed.get("spawn_zones", [spawn_zone]))
	spawn_zone = spawn_zones[0]
	courts.assign(fixed.get("courts", [court] if court.has_area() else []))
	barrels.assign(barrel_points)
	set_gates_open(true)
	queue_redraw()


func reset() -> void:
	build()


# Place one group of level data, turned 180 degrees around the centre when `turned` is true.
func _place(group: Dictionary, turned: bool, steel: Array[Rect2]) -> void:
	for edge in group.get("edges", []):
		var axis: String = edge[0]
		var line: int = edge[1]
		var bay: int = edge[2]
		if turned:
			if axis == "v":
				line = gx.size() - 1 - line
				bay = gy.size() - bay
			else:
				line = gy.size() - 1 - line
				bay = gx.size() - bay
		if axis == "v":
			_add_vertical(line, bay, edge[3], steel)
		else:
			_add_horizontal(line, bay, edge[3], steel)
	for entry in group.get("walls", []):
		var rects: Array[Rect2] = []
		for rect in entry.rects:
			rects.append(_turn(rect) if turned else rect)
		var kind: int = KINDS[entry.kind]
		if kind == LobangWall.Kind.STEEL:
			steel.append_array(rects)
		else:
			var wall := _add_wall(kind, rects)
			if kind == LobangWall.Kind.GATE:
				gates.append(wall)
	for point in group.get("barrels", []):
		barrel_points.append(_turn_point(point) if turned else point)
	for rect in group.get("pits", []):
		pits.append(_turn(rect) if turned else rect)
	for strip in group.get("strips", []):
		# [rect, direction] or [rect, direction, "belt"]: a belt also carries loose gold along (user 12-08).
		var belt: bool = strip.size() > 2 and strip[2] == "belt"
		strips.append({"rect": _turn(strip[0]) if turned else strip[0], "dir": -strip[1] if turned else strip[1], "belt": belt})
	for label in group.get("labels", []):
		labels.append([_turn_point(label[0]) if turned else label[0], label[1]])
	for door in group.get("corner_doors", []):
		var frames: Array[Rect2] = []
		for frame in door.frames:
			frames.append(_turn(frame) if turned else frame)
		var start: int = door.get("start", 0)
		var wall := _add_wall(LobangWall.Kind.SWING, [frames[start]])
		wall.hinge = _turn_point(door.hinge) if turned else door.hinge
		corner_doors.append({"wall": wall, "frames": frames, "index": start, "cooldown": 0.0})
	for rect in group.get("low_walls", []):
		low_walls.append(_turn(rect) if turned else rect)


## Fixed slots come as twins already listed (a point and its half-turn); pair them up.
func _outline_pits() -> void:
	_pit_edges.clear()
	_pit_groups.clear()
	for r in pits:
		# [edge start, edge end, axis the edge runs along (0 = x), which neighbours share it]
		for side in [
				[r.position, Vector2(r.end.x, r.position.y), 0, func(o: Rect2) -> bool: return absf(o.end.y - r.position.y) < 0.5],
				[Vector2(r.position.x, r.end.y), r.end, 0, func(o: Rect2) -> bool: return absf(o.position.y - r.end.y) < 0.5],
				[r.position, Vector2(r.position.x, r.end.y), 1, func(o: Rect2) -> bool: return absf(o.end.x - r.position.x) < 0.5],
				[Vector2(r.end.x, r.position.y), r.end, 1, func(o: Rect2) -> bool: return absf(o.position.x - r.end.x) < 0.5]]:
			var axis: int = side[2]
			var a: Vector2 = side[0]
			var b: Vector2 = side[1]
			var open: Array = [[a[axis], b[axis]]]
			for o in pits:
				if o == r or not side[3].call(o):
					continue
				var lo: float = o.position[axis]
				var hi: float = o.end[axis]
				var left: Array = []
				for span in open:
					if hi <= span[0] or lo >= span[1]:
						left.append(span)
						continue
					if lo > span[0]:
						left.append([span[0], lo])
					if hi < span[1]:
						left.append([hi, span[1]])
				open = left
			for span in open:
				var p0 := a
				var p1 := a
				p0[axis] = span[0]
				p1[axis] = span[1]
				_pit_edges.append(PackedVector2Array([p0, p1]))
	# Touching pit rects form one group (one label).
	var group_of: Array[int] = []
	for i in range(pits.size()):
		group_of.append(i)
	for i in range(pits.size()):
		for j in range(i + 1, pits.size()):
			if pits[i].grow(0.5).intersects(pits[j]):
				var gi := _group_root(group_of, i)
				var gj := _group_root(group_of, j)
				group_of[gj] = gi
	var boxes := {}
	for i in range(pits.size()):
		var root := _group_root(group_of, i)
		boxes[root] = boxes[root].merge(pits[i]) if boxes.has(root) else pits[i]
	for box in boxes.values():
		_pit_groups.append(box)


func _group_root(group_of: Array[int], i: int) -> int:
	while group_of[i] != i:
		i = group_of[i]
	return i


func _in_home(point: Vector2) -> bool:
	for home in homes:
		if home.grow(24).has_point(point):
			return true
	return false


func _pair_fixed_slots(entries: Array) -> void:
	var points: Array[Vector2] = []
	for entry in entries:
		points.append(_slot_point(entry))
	var used: Array[int] = []
	for i in range(points.size()):
		if used.has(i):
			continue
		if _in_home(points[i]):
			push_warning("change slot %s is inside a home, skipped" % points[i])
			continue
		var twin_at := -1
		for j in range(i + 1, points.size()):
			if not used.has(j) and points[j].distance_to(_turn_point(points[i])) < 1.0:
				twin_at = j
				break
		used.append(i)
		var pair: Array[Vector2] = [points[i]]
		var only := _slot_piece(entries[i])
		if twin_at >= 0:
			used.append(twin_at)
			pair.append(points[twin_at])
			if only == "":
				only = _slot_piece(entries[twin_at])
		slot_pairs.append(_new_slot_pair(pair, only))


## A slot entry is a Vector2 (grows a random piece) or {"at": Vector2, "piece": "brick" / "crate" / "barrel"} (always that piece).
static func _slot_point(entry) -> Vector2:
	return entry.get("at", Vector2.ZERO) if entry is Dictionary else entry


static func _slot_piece(entry) -> String:
	if not entry is Dictionary:
		return ""
	var piece: String = entry.get("piece", "")
	if piece != "" and not SLOT_PIECES.has(piece):
		push_warning("change slot piece %s is not one of %s, growing a random piece" % [piece, SLOT_PIECES])
		return ""
	return piece


## only: the piece this pair always grows ("" = random each time).
func _new_slot_pair(points: Array[Vector2], only := "") -> Dictionary:
	return {"points": points, "state": "empty", "warn_left": 0.0, "piece": "", "only": only, "walls": [], "barrels": []}


func _build_low_walls() -> void:
	if low_walls.is_empty():
		return
	_low_body = StaticBody2D.new()
	_low_body.collision_layer = LOW_WALL_LAYER
	_low_body.collision_mask = 0
	for rect in low_walls:
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collider.shape = shape
		collider.position = rect.get_center()
		_low_body.add_child(collider)
	add_child(_low_body)


## Low walls (serving hatches): they block people but not loose gold or blasts. Kept out of solid_rects().
func low_rects() -> Array[Rect2]:
	return low_walls


## Swing a corner door to its other frame. Returns the frame it lands in (empty Rect2 if it is still cooling down).
func swing(wall: LobangWall) -> Rect2:
	for door in corner_doors:
		if door.wall != wall:
			continue
		if door.cooldown > 0.0:
			return Rect2()
		door.index = 1 - int(door.index)
		door.cooldown = SWING_COOLDOWN
		var frame: Rect2 = door.frames[door.index]
		var landed: Array[Rect2] = [frame]
		wall.set_pieces(landed)
		return frame
	return Rect2()


## Per-frame upkeep during a match: door cooldowns and change slots.
## `blocked` holds the circles (centre + radius) of players and loose gold; a slot waits while one overlaps it.
func step(delta: float, blocked: Array[Vector3]) -> void:
	for door in corner_doors:
		door.cooldown = maxf(0.0, door.cooldown - delta)
	if slot_pairs.is_empty():
		return
	slot_clock += delta
	for pair in slot_pairs:
		if pair.state == "filled" and _pair_cleared(pair):
			pair.state = "empty"
			pair.walls = []
			pair.barrels = []
		elif pair.state == "warning":
			pair.warn_left -= delta
			if pair.warn_left <= 0.0 and _pair_clear_of(pair, blocked):
				_fill_pair(pair)
	if slot_clock >= _next_slot:
		_next_slot += slot_every
		var empty: Array[Dictionary] = []
		for pair in slot_pairs:
			if pair.state == "empty":
				empty.append(pair)
		if not empty.is_empty():
			var pair: Dictionary = empty[randi() % empty.size()]
			pair.state = "warning"
			pair.warn_left = SLOT_WARNING
			pair.piece = pair.only if pair.only != "" else SLOT_PIECES[randi() % SLOT_PIECES.size()]
	queue_redraw()


static func slot_rect(point: Vector2, piece: String) -> Rect2:
	var size := Vector2(48, 48) if piece == "brick" else (Vector2(28, 28) if piece == "crate" else Vector2(24, 30))
	return Rect2(point - size * 0.5, size)


func _pair_clear_of(pair: Dictionary, blocked: Array[Vector3]) -> bool:
	for point: Vector2 in pair.points:
		var rect := slot_rect(point, pair.piece)
		for circle in blocked:
			if rect.grow(circle.z).has_point(Vector2(circle.x, circle.y)):
				return false
	return true


func _fill_pair(pair: Dictionary) -> void:
	pair.state = "filled"
	for point: Vector2 in pair.points:
		match pair.piece:
			"barrel":
				barrels.append(point)
				pair.barrels.append(point)
			_:
				var kind := LobangWall.Kind.BRICK if pair.piece == "brick" else LobangWall.Kind.CRATE
				var wall := _add_wall(kind, [slot_rect(point, pair.piece)])
				pair.walls.append(wall)
				wall_added.emit(wall)


func _pair_cleared(pair: Dictionary) -> bool:
	for wall: LobangWall in pair.walls:
		if wall.alive:
			return false
	for point: Vector2 in pair.barrels:
		if barrels.has(point):
			return false
	return true


func _add_vertical(xi: int, row: int, type: String, steel: Array[Rect2]) -> void:
	var x: float = gx[xi]
	var a: float = gy[row - 1] + (pillar * 0.5 if row - 1 > 0 and row - 1 < gy.size() - 1 else 0.0)
	var b: float = gy[row] - (pillar * 0.5 if row > 0 and row < gy.size() - 1 else 0.0)
	_add_edge(Vector2(x, a), Vector2(x, b), type, steel)


func _add_horizontal(yi: int, column: int, type: String, steel: Array[Rect2]) -> void:
	var y: float = gy[yi]
	var a: float = gx[column - 1] + pillar * 0.5
	var b: float = gx[column] - pillar * 0.5
	_add_edge(Vector2(a, y), Vector2(b, y), type, steel)


func _add_edge(from: Vector2, to: Vector2, type: String, steel: Array[Rect2]) -> void:
	match type:
		"brick":
			_add_wall(LobangWall.Kind.BRICK, [_bar(from, to, BRICK_THICKNESS)])
		"slit":
			_add_wall(LobangWall.Kind.THICK, _with_gap(from, to, THICK_THICKNESS, SLIT_WIDTH))
		"thick":
			_add_wall(LobangWall.Kind.THICK, [_bar(from, to, THICK_THICKNESS)])
		"door":
			steel.append_array(_with_gap(from, to, STEEL_THICKNESS, DOOR_WIDTH))
		"gate":
			steel.append_array(_with_gap(from, to, STEEL_THICKNESS, DOOR_WIDTH))
			var mid := (from + to) * 0.5
			var along := (to - from).normalized()
			var gate := _bar(mid - along * DOOR_WIDTH * 0.5, mid + along * DOOR_WIDTH * 0.5, GATE_THICKNESS)
			gates.append(_add_wall(LobangWall.Kind.GATE, [gate]))


func _bar(from: Vector2, to: Vector2, thickness: float) -> Rect2:
	if is_equal_approx(from.x, to.x):
		return Rect2(from.x - thickness * 0.5, minf(from.y, to.y), thickness, absf(to.y - from.y))
	return Rect2(minf(from.x, to.x), from.y - thickness * 0.5, absf(to.x - from.x), thickness)


func _with_gap(from: Vector2, to: Vector2, thickness: float, gap: float) -> Array[Rect2]:
	var mid := (from + to) * 0.5
	var along := (to - from).normalized()
	return [_bar(from, mid - along * gap * 0.5, thickness), _bar(mid + along * gap * 0.5, to, thickness)]


func _add_wall(kind: int, pieces: Array) -> LobangWall:
	var typed: Array[Rect2] = []
	typed.assign(pieces)
	var wall := LobangWall.new().setup(kind, typed)
	add_child(wall)
	walls.append(wall)
	return wall


func _turn(rect: Rect2) -> Rect2:
	return Rect2(center * 2.0 - rect.end, rect.size)


func _turn_point(point: Vector2) -> Vector2:
	return center * 2.0 - point


func set_gates_open(value: bool) -> void:
	gates_open = value
	for gate in gates:
		gate.set_open(value)
	queue_redraw()


## Every rectangle that blocks loose gold right now.
func solid_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for wall in walls:
		if wall.blocks():
			result.append_array(wall.pieces)
	return result


func pit_at(point: Vector2) -> bool:
	for pit in pits:
		if pit.has_point(point):
			return true
	return false


func strip_dir_at(point: Vector2) -> Vector2:
	for strip in strips:
		if (strip.rect as Rect2).has_point(point):
			return strip.dir
	return Vector2.ZERO


## Direction a belt carries loose gold at this point (zero off belts and on plain speed strips).
func belt_dir_at(point: Vector2) -> Vector2:
	for strip in strips:
		if strip.belt and (strip.rect as Rect2).has_point(point):
			return strip.dir
	return Vector2.ZERO


func can_spawn_at(point: Vector2) -> bool:
	if has_switch and point.distance_to(switch_point) < 34.0:
		return false
	for home in homes:
		if home.grow(16).has_point(point):
			return false
	for rect in solid_rects() + low_rects():
		if rect.grow(25).has_point(point):
			return false
	for pit in pits:
		if pit.grow(22).has_point(point):
			return false
	return true


## Outer walls and the two homes follow the level's floor.
func _fit_outline() -> void:
	var f := floor_rect
	_set_box($Boundaries/Top, Vector2(f.get_center().x, f.position.y - 10), Vector2(f.size.x + 40, 20))
	_set_box($Boundaries/Bottom, Vector2(f.get_center().x, f.end.y + 10), Vector2(f.size.x + 40, 20))
	_set_box($Boundaries/Left, Vector2(f.position.x - 10, f.get_center().y), Vector2(20, f.size.y + 40))
	_set_box($Boundaries/Right, Vector2(f.end.x + 10, f.get_center().y), Vector2(20, f.size.y + 40))
	var bases := [$BlueBase, $OrangeBase]
	for index in range(2):
		var base: Node2D = bases[index]
		base.position = homes[index].get_center()
		var shape := RectangleShape2D.new()
		shape.size = homes[index].size
		(base.get_node("CollisionShape2D") as CollisionShape2D).shape = shape
		base.queue_redraw()


func _set_box(node: CollisionShape2D, at: Vector2, size: Vector2) -> void:
	node.position = at
	var shape := RectangleShape2D.new()
	shape.size = size
	node.shape = shape


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(floor_rect.grow(4), Color("#344457"), false, 2)
	draw_rect(floor_rect, Color("#151e2b"))
	for x in range(int(floor_rect.position.x) + 24, int(floor_rect.end.x), 32):
		for y in range(int(floor_rect.position.y) + 22, int(floor_rect.end.y), 32):
			draw_circle(Vector2(x, y), 1, Color("#334154"))
	# Gold courts.
	for gold_court in courts:
		draw_rect(gold_court, Color("#28261f"))
		draw_rect(gold_court, Color("#4a3b26"), false, 2)
		_label(font, Vector2(gold_court.get_center().x, gold_court.position.y + 6), "WRECK", Color("#6b5634"))
	# Room names, so playtesters can talk about places.
	for entry in labels:
		_label(font, entry[0], entry[1], Color("#3e4e63"))

	for strip in strips:
		var rect: Rect2 = strip.rect
		var dir: Vector2 = strip.dir
		draw_rect(rect, Color("#1d3a3a"))
		draw_rect(rect, Color("#3f8f86"), false, 1)
		if strip.belt:
			# Belts carry gold: gold edges and a small gold square between the arrows.
			draw_rect(rect.grow(-1), Color("#c9a64a"), false, 2)
			var dot := rect.position.x + 28.0
			while dot < rect.end.x - 8.0:
				draw_rect(Rect2(Vector2(dot, rect.get_center().y) - Vector2(2.5, 2.5), Vector2(5, 5)), Color("#c9a64a", 0.8))
				dot += 28.0
		var step := 28.0
		var at := rect.position.x + 14.0
		while at < rect.end.x - 8.0:
			var tip := Vector2(at, rect.get_center().y)
			draw_line(tip - dir * 7 + Vector2(0, -7), tip + dir * 3, Color("#5fc4b8"), 2)
			draw_line(tip - dir * 7 + Vector2(0, 7), tip + dir * 3, Color("#5fc4b8"), 2)
			at += step

	# Pits: a pit built from many thin rows (a six-sided pit) is drawn as one shape with one label.
	for pit in pits:
		draw_rect(pit, Color("#070b12"))
	for edge in _pit_edges:
		draw_line(edge[0], edge[1], Color("#9b6540"), 2)
	for group in _pit_groups:
		draw_string(font, group.position + Vector2(0, group.size.y * 0.5 + 5), "PIT", HORIZONTAL_ALIGNMENT_CENTER, group.size.x, 13, Color("#d7a17f"))

	# Low walls (serving hatches): lighter than steel, with slats, because gold and blasts go through.
	for rect in low_walls:
		draw_rect(rect, Color("#9fb3c8", 0.22))
		draw_rect(rect, Color("#b8c8d8"), false, 2)
		var horizontal := rect.size.x >= rect.size.y
		var length := rect.size.x if horizontal else rect.size.y
		var at := 8.0
		while at < length:
			if horizontal:
				draw_line(Vector2(rect.position.x + at, rect.position.y + 3), Vector2(rect.position.x + at, rect.end.y - 3), Color("#b8c8d8"), 1)
			else:
				draw_line(Vector2(rect.position.x + 3, rect.position.y + at), Vector2(rect.end.x - 3, rect.position.y + at), Color("#b8c8d8"), 1)
			at += 8.0
	# Change slots: faint corner marks when empty, a blinking outline during the warning.
	for pair in slot_pairs:
		for point: Vector2 in pair.points:
			if pair.state == "warning":
				if fmod(pair.warn_left, 0.4) > 0.2:
					var rect := slot_rect(point, pair.piece)
					draw_rect(rect.grow(3), Color("#ff9759"), false, 2)
					draw_string(font, rect.position + Vector2(-20, -6), pair.piece.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x + 40, 11, Color("#ff9759"))
			elif pair.state == "empty":
				var mark := Color("#3e4d61")
				for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var tip: Vector2 = point + corner * 24.0
					draw_line(tip, tip - Vector2(corner.x * 8.0, 0), mark, 2)
					draw_line(tip, tip - Vector2(0, corner.y * 8.0), mark, 2)

	# Switch in the gold court: hit it to open or close both middle doors.
	if has_switch:
		draw_circle(switch_point, 12, Color("#e8c15a") if gates_open else Color("#5b4a22"))
		draw_circle(switch_point, 12, Color("#fff0a6"), false, 2, true)
		draw_string(font, switch_point + Vector2(-30, 28), "SWITCH", HORIZONTAL_ALIGNMENT_CENTER, 60, 11, Color("#c9a95c"))

	for barrel in barrels:
		draw_rect(Rect2(barrel - Vector2(12, 15), Vector2(24, 30)), Color("#a44736"))
		draw_rect(Rect2(barrel - Vector2(12, 4), Vector2(24, 8)), Color("#ffc577"))
		draw_rect(Rect2(barrel - Vector2(12, 15), Vector2(24, 30)), Color("#ff9371"), false, 2)


func _label(font: Font, at: Vector2, text: String, color: Color) -> void:
	draw_string(font, at + Vector2(-60, 4), text, HORIZONTAL_ALIGNMENT_CENTER, 120, 11, color)
