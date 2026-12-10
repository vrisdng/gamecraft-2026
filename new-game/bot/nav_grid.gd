class_name LobangNavGrid
extends RefCounted

## Walking grid for one bot, rebuilt from the arena whenever a wall breaks or a door moves.
## Cells are 8 px. A cell is blocked when the bot's body (shrunk by 2 px so it can slide along walls) would touch
## an unbreakable wall, a low wall (serving hatch) or the edge, or when its centre is near a pit.
## Walls this bot CAN break stay walkable but cost extra (time to smash through), so paths go through them only when it pays.

const CELL := 8.0

var astar := AStarGrid2D.new()
var origin := Vector2.ZERO
var size := Vector2i.ZERO
var radius := 14.0
## Cell -> the LobangWall that sits there (only breakable walls this bot can break).
var wall_at: Dictionary = {}
var signature := ""


## Cells that never change during a match (floor edges, speed strips, pits), per map and body radius. They used to be
## worked out again on every wall change, about 60 ms per grid with up to four grids at once: a visible hitch right
## after a BANG broke or chipped a wall (user 12-09). The result is the same.
static var _static_cells := {}


func setup(arena: LobangArena, body_radius: float) -> void:
	radius = body_radius
	origin = arena.floor_rect.position
	size = Vector2i(ceili(arena.floor_rect.size.x / CELL), ceili(arena.floor_rect.size.y / CELL))
	astar.region = Rect2i(Vector2i.ZERO, size)
	astar.cell_size = Vector2(CELL, CELL)
	astar.offset = origin + Vector2(CELL, CELL) * 0.5
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	astar.update()
	signature = ""


## Cheap fingerprint of everything that changes the walkable map during a match.
static func arena_signature(arena: LobangArena) -> String:
	var parts := PackedStringArray()
	for wall in arena.walls:
		parts.append("%d%d" % [int(wall.blocks()), wall.hp])
	if arena.has_method("low_rects"):
		parts.append(str(arena.low_rects().size()))
	if "corner_doors" in arena:
		for door in arena.corner_doors:
			parts.append(str(door.get("index", 0)))
	return "".join(parts)


## Rebuild if the arena changed. wall_layers / can_break follow the character rules (agile breaks only crates).
func refresh(arena: LobangArena, player: LobangPlayer) -> bool:
	var now := arena_signature(arena)
	if now == signature:
		return false
	signature = now
	astar.fill_solid_region(astar.region, false)
	astar.fill_weight_scale_region(astar.region, 1.0)
	wall_at.clear()
	var shrink := radius - 2.0
	var fixed := _fixed_cells(arena)
	for cell: Vector2i in fixed.solid:
		astar.set_point_solid(cell, true)
	for cell: Vector2i in fixed.strip:
		astar.set_point_weight_scale(cell, 0.8)
	for wall in arena.walls:
		if not wall.blocks():
			continue
		var cost := break_cost(wall, player)
		for rect in wall.pieces:
			var grown := (rect as Rect2).grow(shrink)
			if cost < 0.0:
				_fill(grown, func(cell: Vector2i) -> void: astar.set_point_solid(cell, true))
			else:
				# Spread the smash time over the cells a bot crosses (about grown thickness / CELL).
				var across := maxf(1.0, minf(grown.size.x, grown.size.y) / CELL)
				var weight := 1.0 + cost * player.move_speed / CELL / across
				_fill(grown, func(cell: Vector2i) -> void:
					if not astar.is_point_solid(cell):
						astar.set_point_weight_scale(cell, maxf(astar.get_point_weight_scale(cell), weight))
						wall_at[cell] = wall)
	if arena.has_method("low_rects"):
		for rect in arena.low_rects():
			_fill((rect as Rect2).grow(shrink), func(cell: Vector2i) -> void: astar.set_point_solid(cell, true))
	return true


## Floor edges and pits (solid) and speed strips (cheaper) for this map and radius, worked out once.
func _fixed_cells(arena: LobangArena) -> Dictionary:
	var key := "%s|%s|%s|%d|%d|%.1f" % [arena.level_path, arena.floor_rect, size, arena.pits.size(), arena.strips.size(), radius]
	if _static_cells.has(key):
		return _static_cells[key]
	var solid: Array[Vector2i] = []
	var strip: Array[Vector2i] = []
	var f := arena.floor_rect
	var shrink := radius - 2.0
	for x in range(size.x):
		for y in range(size.y):
			var c := cell_center(Vector2i(x, y))
			if c.x - f.position.x < shrink or f.end.x - c.x < shrink or c.y - f.position.y < shrink or f.end.y - c.y < shrink:
				solid.append(Vector2i(x, y))
	for s in arena.strips:
		_fill(s.rect, func(cell: Vector2i) -> void: strip.append(cell))
	# Pits: ask the arena itself (works for any pit shape), at the cell centre and a ring around it.
	var margin := maxf(10.0, radius * 0.8)
	var ring: Array[Vector2] = [Vector2.ZERO]
	for k in range(8):
		ring.append(Vector2.from_angle(TAU * k / 8.0) * margin)
	var pit_box := Rect2()
	for pit in arena.pits:
		pit_box = (pit as Rect2) if pit_box.size == Vector2.ZERO else pit_box.merge(pit)
	if pit_box.size != Vector2.ZERO:
		var a := to_cell(pit_box.grow(margin).position)
		var b := to_cell(pit_box.grow(margin).end)
		for x in range(maxi(a.x, 0), mini(b.x, size.x - 1) + 1):
			for y in range(maxi(a.y, 0), mini(b.y, size.y - 1) + 1):
				var c := cell_center(Vector2i(x, y))
				for offset in ring:
					if arena.pit_at(c + offset):
						solid.append(Vector2i(x, y))
						break
	var result := {"solid": solid, "strip": strip}
	_static_cells[key] = result
	return result


## Seconds this player needs to get through the wall, or -1 if it can't.
static func break_cost(wall: LobangWall, player: LobangPlayer) -> float:
	if not wall.breakable():
		return -1.0
	match wall.kind:
		LobangWall.Kind.CRATE:
			return 0.4
		LobangWall.Kind.BRICK:
			if player.wall_layers <= 0:
				return -1.0
			return 0.25 if player.rams else 0.6
		LobangWall.Kind.THICK:
			if player.wall_layers <= 0:
				return -1.0
			var hits := ceili(float(wall.hp) / float(player.wall_layers))
			return 0.6 + (hits - 1) * player.cooldown_duration
	return -1.0


func _fill(rect: Rect2, action: Callable) -> void:
	var a := to_cell(rect.position)
	var b := to_cell(rect.end)
	for x in range(maxi(a.x, 0), mini(b.x, size.x - 1) + 1):
		for y in range(maxi(a.y, 0), mini(b.y, size.y - 1) + 1):
			var cell := Vector2i(x, y)
			if rect.has_point(cell_center(cell)):
				action.call(cell)


func to_cell(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x - origin.x) / CELL), floori((point.y - origin.y) / CELL))


func cell_center(cell: Vector2i) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


func walkable(cell: Vector2i) -> bool:
	return astar.is_in_boundsv(cell) and not astar.is_point_solid(cell)


## Nearest walkable cell to a point (search a small ring), so targets inside a wall's margin still work.
func nearest_open(point: Vector2) -> Vector2i:
	var cell := to_cell(point)
	if walkable(cell):
		return cell
	for r in range(1, 8):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var c := cell + Vector2i(dx, dy)
				if walkable(c):
					var d := cell_center(c).distance_squared_to(point)
					if d < best_d:
						best_d = d
						best = c
		if best.x >= 0:
			return best
	return cell


## True when every 4 px along the straight line from a to b is on a walkable cell (and no costly wall cell).
func line_clear(a: Vector2, b: Vector2) -> bool:
	var steps := ceili(a.distance_to(b) / 4.0)
	for i in range(1, steps + 1):
		var cell := to_cell(a.lerp(b, float(i) / float(steps)))
		if not walkable(cell) or astar.get_point_weight_scale(cell) > 1.0:
			return false
	return true


## Path as world points plus its cost in pixels (weights included). Empty path = unreachable.
func find(from: Vector2, to: Vector2) -> Dictionary:
	var a := nearest_open(from)
	var b := nearest_open(to)
	if not walkable(a) or not walkable(b):
		return {"points": PackedVector2Array(), "cost": INF, "cells": []}
	var cells := astar.get_id_path(a, b)
	if cells.is_empty():
		return {"points": PackedVector2Array(), "cost": INF, "cells": []}
	var points := PackedVector2Array()
	var cost := 0.0
	for index in range(cells.size()):
		var cell: Vector2i = cells[index]
		points.append(cell_center(cell))
		if index > 0:
			cost += CELL * Vector2(cell - cells[index - 1]).length() * astar.get_point_weight_scale(cell)
	return {"points": points, "cost": cost, "cells": cells}
