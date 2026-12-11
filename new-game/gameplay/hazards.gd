class_name LobangHazards
extends Node2D
## The restless planet (user 12-10): the planet is alive and unstable. Now and then a lava pit rumbles and erupts,
## throwing lava blobs onto the floor; a blob that lands on someone knocks them away, stuns them a moment and burns a
## part off their back. And cargo pods fall from orbit at random spots (they replace the level's fixed item crates):
## a shadow and a target mark first, then it slams down, throwing anyone under it clear, and it stays as a crate that
## breaks on any hit and drops an item.
## The match steps this (not while a struggle holds the world, not online). This node draws plain shapes for the
## graybox; the art build hides it and draws its own from the same state.

signal rumbled(pit: Rect2)
signal erupted(pit: Rect2)
signal lava_thrown(from: Vector2)   ## one throw leaves the pit (a blob or, 12-11, a cluster of small ones)
signal lava_landed(at: Vector2)
signal cargo_falling(rect: Rect2)
signal cargo_landed(wall: LobangWall)

# --- Lava eruptions
var erupt_first := 8.0                  ## first eruption after the start (s)
var erupt_every := Vector2(14.0, 20.0)  ## then one every this many seconds (random between)
var rumble_time := 1.3                  ## the pit glows and bubbles before it goes
var erupt_time := 5.0                   ## user 12-11: a pit keeps erupting this long, throwing blobs one after another
var blob_count := Vector2i(4, 6)        ## throws from each erupting pit over the whole eruption (6-8 when only one went)
## User 12-11 ("not just one lava vent"): each eruption sets off this many pit groups at once, one in each half of
## the map when it can (bigger pits go more often), the later ones a moment after the first.
var erupt_vents := 2
var vent_delay := Vector2(0.4, 1.0)
var blob_flight := 1.1                  ## seconds in the air (its landing spot is marked the whole time)
var blob_reach := Vector2(50.0, 190.0)  ## how far past the pit's edge they land
var blob_radius := 26.0                 ## splash size (world px)
## User 12-11 ("the lava is not spread out, too even"): it was a tidy ring of same-size splashes 50-190 px round
## the pit. With lava_scatter the blobs spread much further and less evenly: blob_bands = [chance, from, to] past the
## pit's edge (near, mid, deep into the map), the splashes come in sizes (blob_size times blob_radius, small ones more
## often), some throws spray a cluster of 2-3 small blobs, the throws come in bursts and pauses, and each splash is
## stretched along its flight.
var lava_scatter := true
var blob_bands := [[0.3, 20.0, 90.0], [0.4, 90.0, 220.0], [0.3, 220.0, 420.0]]
var blob_size := Vector2(0.65, 1.45)
var blob_cluster := 0.3
var splat_stretch := Vector2(1.0, 1.5)
var blob_knock := 380.0
var blob_stun := 0.45
var blob_drop := 1                      ## parts burnt off the one hit (0 = all)
var splat_life := 7.0                   ## the splash stays red-hot about 5 s, then crusts over and fades
var lava_hot := 5.0                     ## user 12-11: while a splash is this young, walking on it slows you
var lava_slow := 0.55                   ## speed while on hot lava

# --- Cargo pods
var cargo_first := 2.5
var cargo_opening := 2                  ## pods in the first drop
var cargo_every := Vector2(8.0, 13.0)
var cargo_max := 4                      ## pods on the floor + falling, at most
var cargo_fall := 1.5                   ## warning to impact (s)
var cargo_size := Vector2(56, 24)          ## a container: about twice as long as it is deep
var cargo_knock := 460.0
var cargo_stun := 0.6

var m: Node2D
var clock := 0.0
## Pits about to go: {pit: Rect2, left, total}.
var rumbles: Array[Dictionary] = []
## Pits erupting now: {pit: Rect2, left, total, count, thrown, next}.
var eruptions: Array[Dictionary] = []
## Lava blobs in the air: {from: Vector2, to: Vector2, t, total, height, r}.
var blobs: Array[Dictionary] = []
## Cooling splashes: {at: Vector2, age, life, seed, r, angle, stretch}.
var splats: Array[Dictionary] = []
## Pods on their way down: {rect: Rect2, t, total}.
var falling: Array[Dictionary] = []
## Pods on the floor (crates).
var pods: Array[LobangWall] = []
var _next_erupt := 0.0
var _next_cargo := 0.0


func setup(game: Node2D) -> void:
	m = game


func enabled_lava() -> bool:
	return m.lava_eruptions and not m.arena.pits.is_empty() and not m.online.captures_input()


func enabled_cargo() -> bool:
	return m.cargo_drops and not m.online.captures_input()


## A new match: nothing in the air, the level's fixed crates go (pods replace them), timers start over.
func reset() -> void:
	clock = 0.0
	rumbles.clear()
	eruptions.clear()
	blobs.clear()
	splats.clear()
	falling.clear()
	pods.clear()
	_next_erupt = erupt_first
	_next_cargo = cargo_first
	if enabled_cargo():
		var arena = m.arena
		for wall: LobangWall in arena.walls.duplicate():
			if wall.kind == LobangWall.Kind.CRATE:
				arena.walls.erase(wall)
				arena.remove_child(wall)
				wall.queue_free()
		for pair: Dictionary in arena.slot_pairs.duplicate():
			if pair.get("only", "") == "crate":
				arena.slot_pairs.erase(pair)
	queue_redraw()


func step(delta: float) -> void:
	clock += delta
	if enabled_lava():
		if clock >= _next_erupt:
			_next_erupt = clock + randf_range(erupt_every.x, erupt_every.y)
			var wait := 0.0
			for pit in _pick_vents():
				rumbles.append({"pit": pit, "left": rumble_time + wait, "total": rumble_time + wait})
				rumbled.emit(pit)
				wait += randf_range(vent_delay.x, vent_delay.y)
		for r in rumbles.duplicate():
			r.left -= delta
			if r.left <= 0.0:
				rumbles.erase(r)
				_erupt(r.pit)
	for e in eruptions.duplicate():
		e.left -= delta
		e.next -= delta
		if e.next <= 0.0 and e.thrown < e.count:
			_throw_blob(e.pit, e)
			e.thrown += 1
			var gap: float = e.total / e.count
			if lava_scatter:
				# Bursts and pauses: a quick one now and then, otherwise a longer wait.
				e.next = gap * (randf_range(0.12, 0.3) if randf() < 0.35 else randf_range(0.8, 1.7))
			else:
				e.next = gap * randf_range(0.6, 1.3)
		if e.left <= 0.0:
			eruptions.erase(e)
	for b in blobs.duplicate():
		b.t += delta
		if b.t >= b.total:
			blobs.erase(b)
			_land_lava(b.to, b.get("r", blob_radius), b.from)
	for s in splats.duplicate():
		s.age += delta
		if s.age >= s.life:
			splats.erase(s)
	for player: LobangPlayer in m.players:
		player.floor_slow = lava_slow if on_hot_lava(player.position) else 1.0
	if enabled_cargo():
		pods.assign(pods.filter(func(w: LobangWall) -> bool: return is_instance_valid(w) and w.alive))
		if clock >= _next_cargo:
			_next_cargo = clock + randf_range(cargo_every.x, cargo_every.y)
			var count := cargo_opening if clock < cargo_first + 0.5 else 1
			for i in count:
				if pods.size() + falling.size() < cargo_max:
					_drop_cargo()
	for f in falling.duplicate():
		f.t += delta
		if f.t >= f.total:
			falling.erase(f)
			_land_cargo(f.rect)
	queue_redraw()


# ---------------------------------------------------------------- lava

## Pieces of the pit group `group` (the pit rects inside it).
func _pit_pieces(group: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for pit: Rect2 in m.arena.pits:
		if group.grow(1.0).encloses(pit):
			out.append(pit)
	return out


## The pit groups that go this time: up to erupt_vents of them, different ones, taking turns between the left and
## the right half of the map so both sides get lava; within a half, a bigger group is likelier.
func _pick_vents() -> Array[Rect2]:
	var halves: Array = [[], []]
	for g: Rect2 in m.arena._pit_groups:
		halves[0 if g.get_center().x < m.arena.center.x else 1].append(g)
	var out: Array[Rect2] = []
	var side := randi() % 2
	for i in erupt_vents:
		var pool: Array = halves[side] if not halves[side].is_empty() else halves[1 - side]
		if pool.is_empty():
			break
		var total := 0.0
		for g: Rect2 in pool:
			total += g.get_area()
		var roll := randf() * total
		var pick: Rect2 = pool[pool.size() - 1]
		for g: Rect2 in pool:
			roll -= g.get_area()
			if roll <= 0.0:
				pick = g
				break
		pool.erase(pick)
		out.append(pick)
		side = 1 - side
	return out


func _erupt(group: Rect2) -> void:
	var n := randi_range(blob_count.x, blob_count.y)
	eruptions.append({"pit": group, "left": erupt_time, "total": erupt_time, "count": n, "thrown": 0, "next": 0.0})
	erupted.emit(group)
	m.shake = maxf(m.shake, 5.0)


## One throw out of an erupting pit group, to open floor past its edge: one blob, or with lava_scatter sometimes a
## cluster of 2-3 smaller ones landing close together.
func _throw_blob(group: Rect2, e := {}) -> void:
	var pieces := _pit_pieces(group)
	if pieces.is_empty():
		pieces = [group]
	var piece: Rect2 = pieces[randi() % pieces.size()]
	var from := Vector2(randf_range(piece.position.x + 6, piece.end.x - 6), randf_range(piece.position.y + 6, piece.end.y - 6))
	var to := _lava_target(group, from)
	if to == Vector2.INF:
		return
	var sizes: Array[float] = [blob_radius]
	if lava_scatter:
		# Bigger ones are rarer: the square of a uniform number leans small.
		sizes = [blob_radius * lerpf(blob_size.x, blob_size.y, pow(randf(), 1.6))]
		if randf() < blob_cluster:
			sizes = []
			for k in randi_range(2, 3):
				sizes.append(blob_radius * randf_range(0.5, 0.75))
	var flight := blob_flight * randf_range(0.85, 1.15)
	for k in sizes.size():
		var at := to
		if k > 0:
			at = _near_open(to + Vector2.from_angle(randf() * TAU) * randf_range(18.0, 38.0), to)
		blobs.append({"from": from, "to": at, "t": 0.0, "total": flight * randf_range(0.95, 1.1), "height": 70.0 + from.distance_to(at) * 0.45, "r": sizes[k]})
	lava_thrown.emit(from)
	m.shake = maxf(m.shake, 2.0)


## `at` if it is open floor a blob may land on, else `fallback`.
func _near_open(at: Vector2, fallback: Vector2) -> Vector2:
	return at if _open_for_lava(at) else fallback


## Is `at` on a splash that is still hot? The splash is an ellipse about blob_radius wide and 0.6 as deep.
func on_hot_lava(at: Vector2) -> bool:
	for s in splats:
		if s.age >= lava_hot:
			continue
		if in_splat(s, at):
			return true
	return false


## Is `at` inside splash `s`: an ellipse of radius r on the ground, stretched along its flight, seen at 0.6 height.
func in_splat(s: Dictionary, at: Vector2) -> bool:
	var d: Vector2 = at - (s.at as Vector2)
	d.y /= 0.6
	d = d.rotated(-float(s.get("angle", 0.0)))
	d.x /= float(s.get("stretch", 1.0))
	return d.length() <= float(s.get("r", blob_radius))


## A landing spot on open floor out from the pit, or INF when none turns up. With lava_scatter the distance comes
## from blob_bands (after a dozen misses on walls or the map's edge, from the old near range).
func _lava_target(group: Rect2, from: Vector2) -> Vector2:
	for attempt in 24:
		var dir := Vector2.from_angle(randf() * TAU)
		var reach := randf_range(blob_reach.x, blob_reach.y)
		if lava_scatter and attempt < 12:
			var roll := randf()
			for band: Array in blob_bands:
				if roll < float(band[0]):
					reach = randf_range(band[1], band[2])
					break
				roll -= float(band[0])
		# From the pit's edge outwards: start at the group's edge along dir.
		var edge := _edge_distance(group, from, dir)
		var at: Vector2 = from + dir * (edge + reach)
		if _open_for_lava(at):
			return at
	return Vector2.INF


## Open floor a blob may land on: inside the floor, not in a pit, a home or a wall.
func _open_for_lava(at: Vector2) -> bool:
	var arena = m.arena
	if not arena.floor_rect.grow(-20.0).has_point(at) or arena.pit_at(at):
		return false
	for home: Rect2 in arena.homes:
		if home.grow(8).has_point(at):
			return false
	for rect: Rect2 in arena.solid_rects():
		if rect.grow(8).has_point(at):
			return false
	return true


static func _edge_distance(box: Rect2, from: Vector2, dir: Vector2) -> float:
	var d := 0.0
	while box.has_point(from + dir * d) and d < 400.0:
		d += 4.0
	return d


func _land_lava(at: Vector2, r := -1.0, from := Vector2.INF) -> void:
	if r <= 0.0:
		r = blob_radius
	var angle := 0.0
	var stretch := 1.0
	if lava_scatter and from != Vector2.INF and from != at:
		# Stretched along the flight, a little, measured on the ground (undo the 0.6 height squash).
		var d := at - from
		angle = Vector2(d.x, d.y / 0.6).angle()
		stretch = randf_range(splat_stretch.x, splat_stretch.y)
	splats.append({"at": at, "age": 0.0, "life": splat_life, "seed": randi(), "r": r, "angle": angle, "stretch": stretch})
	lava_landed.emit(at)
	for player: LobangPlayer in m.players:
		if m.banks[player.player_number - 1].contains_player(player):
			continue
		if player.position.distance_to(at) > r + player.body_radius:
			continue
		if player.try_block():
			continue
		var dir := at.direction_to(player.position)
		if dir == Vector2.ZERO:
			dir = Vector2.from_angle(randf() * TAU)
		player.receive_bang(dir * blob_knock, blob_stun, true)
		m._drop_inventory(player, Vector2.ZERO, false, blob_drop, true, null)
		m.player_hurt.emit(player, "lava")
	_shove_loot(at, r + 10.0, 260.0)
	m.shake = maxf(m.shake, 4.0)


# ---------------------------------------------------------------- cargo pods

func _drop_cargo() -> void:
	var rect := _cargo_spot()
	if rect.size == Vector2.ZERO:
		return
	falling.append({"rect": rect, "t": 0.0, "total": cargo_fall})
	cargo_falling.emit(rect)


## A free spot for a pod, or an empty rect.
func _cargo_spot() -> Rect2:
	var arena = m.arena
	var fl: Rect2 = arena.floor_rect.grow(-40.0)
	for attempt in 40:
		var at := Vector2(randf_range(fl.position.x, fl.end.x), randf_range(fl.position.y, fl.end.y))
		var rect := Rect2(at - cargo_size * 0.5, cargo_size)
		if not arena.can_spawn_at(at):
			continue
		var ok := true
		for strip: Dictionary in arena.strips:
			if (strip.rect as Rect2).grow(14.0).intersects(rect):
				ok = false
		for barrel: Vector2 in arena.barrels:
			if rect.grow(20.0).has_point(barrel):
				ok = false
		for pair: Dictionary in arena.slot_pairs:
			for point: Vector2 in pair.points:
				if rect.grow(36.0).has_point(point):
					ok = false
		for f in falling:
			if (f.rect as Rect2).grow(30.0).intersects(rect):
				ok = false
		for pod in pods:
			if is_instance_valid(pod) and pod.pieces[0].grow(30.0).intersects(rect):
				ok = false
		for zone: Rect2 in arena.spawn_zones:
			if zone.grow(10.0).intersects(rect):
				ok = false
		if ok:
			return rect
	return Rect2()


func _land_cargo(rect: Rect2) -> void:
	# Anyone under it is thrown clear first (set outside the pod, then knocked away), loose parts slide out.
	for player: LobangPlayer in m.players:
		var r := player.body_radius
		if not rect.grow(r).has_point(player.position):
			continue
		var dir := rect.get_center().direction_to(player.position)
		if dir == Vector2.ZERO:
			dir = Vector2.from_angle(randf() * TAU)
		player.position = _outside(rect, player.position, dir, r + 2.0)
		if m.banks[player.player_number - 1].contains_player(player) or player.try_block():
			continue
		player.receive_bang(dir * cargo_knock, cargo_stun, true)
		m._drop_inventory(player, Vector2.ZERO, false, 0, true, null)
		m.player_hurt.emit(player, "cargo")
	for loot: LobangLoot in m.resources.get_children():
		if loot.carrier == null and rect.grow(m.loot_radius).has_point(loot.position):
			var dir := rect.get_center().direction_to(loot.position)
			if dir == Vector2.ZERO:
				dir = Vector2.RIGHT
			loot.position = _outside(rect, loot.position, dir, m.loot_radius + 2.0)
			loot.velocity = dir * 240.0
	_shove_loot(rect.get_center(), cargo_size.x, 200.0)
	var wall: LobangWall = m.arena._add_wall(LobangWall.Kind.CRATE, [rect])
	pods.append(wall)
	m.arena.wall_added.emit(wall)
	cargo_landed.emit(wall)
	m.shake = maxf(m.shake, 7.0)


## Where `point` leaves `rect` going along `dir`, plus `margin`.
static func _outside(rect: Rect2, point: Vector2, dir: Vector2, margin: float) -> Vector2:
	var p := point
	var grown := rect.grow(margin)
	var guard := 0
	while grown.has_point(p) and guard < 200:
		p += dir * 2.0
		guard += 1
	return p


func _shove_loot(at: Vector2, radius: float, speed: float) -> void:
	for loot: LobangLoot in m.resources.get_children():
		if loot.carrier == null and loot.reveal_left <= 0.0 and loot.position.distance_to(at) <= radius:
			var dir := at.direction_to(loot.position)
			loot.velocity = (dir if dir != Vector2.ZERO else Vector2.RIGHT) * speed


## Where a lava blob is right now (ground point) and how high (world px, for drawing).
static func blob_at(b: Dictionary) -> Array:
	var k: float = clampf(b.t / b.total, 0.0, 1.0)
	var ground: Vector2 = (b.from as Vector2).lerp(b.to, k)
	return [ground, sin(k * PI) * float(b.height)]


# ---------------------------------------------------------------- graybox drawing

func _draw() -> void:
	for r in rumbles:
		var k: float = 1.0 - r.left / r.total
		draw_rect((r.pit as Rect2).grow(2.0 + 4.0 * k), Color(1.0, 0.5, 0.1, 0.3 + 0.5 * k), false, 3.0)
	for e in eruptions:
		draw_rect((e.pit as Rect2).grow(4.0), Color(1.0, 0.35, 0.05, 0.6 + 0.3 * sin(clock * 12.0)), false, 4.0)
	for s in splats:
		var k: float = s.age / s.life
		draw_circle(s.at, float(s.get("r", blob_radius)) * 0.8, Color(1.0, 0.35 - 0.2 * k, 0.1, 0.7 * (1.0 - k)))
	for b in blobs:
		draw_arc(b.to, float(b.get("r", blob_radius)), 0.0, TAU, 24, Color(1.0, 0.4, 0.1, 0.8), 2.0)
		var at := blob_at(b)
		draw_circle((at[0] as Vector2) - Vector2(0, at[1]), 7.0, Color(1.0, 0.55, 0.15))
	for f in falling:
		var k: float = f.t / f.total
		var rect: Rect2 = f.rect
		draw_rect(rect, Color(0, 0, 0, 0.2 + 0.4 * k))
		draw_rect(rect.grow(8.0 * (1.0 - k)), Color(1.0, 0.25, 0.2, 0.9), false, 2.0)
