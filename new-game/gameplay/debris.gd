class_name LobangDebris
extends Node2D

## Bricks that fly out of a wall when it breaks. They fly away from the blast that broke the wall,
## stop at the next wall, and stun the opponent of whoever broke it. They never knock gold loose.

@export var brick_stun := 0.3
@export var life := 0.45

var fragments: Array[Dictionary] = []


func clear() -> void:
	fragments.clear()
	queue_redraw()


func spawn(wall: LobangWall, from: Vector2, owner_player: LobangPlayer) -> void:
	var count := 4
	match wall.kind:
		LobangWall.Kind.BRICK:
			count = 6
		LobangWall.Kind.THICK:
			count = 8
	# Long walls built from many small pieces (slanted walls): use the pieces nearest the blast.
	var nearest: Array[Rect2] = wall.pieces.duplicate()
	nearest.sort_custom(func(a: Rect2, b: Rect2) -> bool: return from.distance_squared_to(from.clamp(a.position, a.end)) < from.distance_squared_to(from.clamp(b.position, b.end)))
	nearest.resize(mini(nearest.size(), 4))
	for index in range(count):
		# Bricks come out of the part of the wall nearest the blast and fly straight away from it
		# (12-08: walls got longer on the bigger field, so the whole wall no longer sprays).
		var piece: Rect2 = nearest[index % nearest.size()]
		var near := from.clamp(piece.position, piece.end)
		var along := Vector2.RIGHT if piece.size.x >= piece.size.y else Vector2.DOWN
		var start := (near + along * randf_range(-36.0, 36.0)).clamp(piece.position, piece.end)
		# Start inside the wall's thickness (a ray that starts inside a shape ignores it).
		if along == Vector2.RIGHT:
			start.y = randf_range(piece.position.y + 1.0, piece.end.y - 1.0)
		else:
			start.x = randf_range(piece.position.x + 1.0, piece.end.x - 1.0)
		var away := from.direction_to(near)
		if from.distance_to(near) < 1.0:
			away = from.direction_to(wall.center())
		if away == Vector2.ZERO:
			away = Vector2.RIGHT
		fragments.append({
			"pos": start,
			"vel": away.rotated(randf_range(-0.55, 0.55)) * randf_range(260.0, 360.0),
			"left": life,
			"owner": owner_player,
		})


func step(delta: float, players: Array[LobangPlayer], banks: Array[LobangBase]) -> void:
	if fragments.is_empty():
		return
	var space := get_world_2d().direct_space_state
	for index in range(fragments.size() - 1, -1, -1):
		var frag := fragments[index]
		frag.left -= delta
		var next: Vector2 = frag.pos + frag.vel * delta
		var query := PhysicsRayQueryParameters2D.create(frag.pos, next, 1)
		var hit_wall := not space.intersect_ray(query).is_empty()
		var hit_player := false
		for player in players:
			if player == frag.owner or banks[player.player_number - 1].contains_player(player):
				continue
			if Geometry2D.get_closest_point_to_segment(player.position, frag.pos, next).distance_to(player.position) <= player.body_radius + 4.0:
				if not player.try_block():
					player.receive_bang(Vector2.ZERO, brick_stun, false)
				hit_player = true
				break
		frag.pos = next
		frag.vel = (frag.vel as Vector2).move_toward(Vector2.ZERO, 500.0 * delta)
		if hit_wall or hit_player or frag.left <= 0.0:
			fragments.remove_at(index)
	queue_redraw()


func _draw() -> void:
	for frag in fragments:
		var fade := clampf(frag.left / life, 0.0, 1.0)
		draw_rect(Rect2(frag.pos - Vector2(4, 3), Vector2(8, 6)), Color("#c08a62", 0.4 + 0.6 * fade))
