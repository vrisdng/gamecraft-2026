class_name LobangBotStats
extends Node

## Watches a match frame by frame (no gameplay signals needed) and writes down what happened:
## every trip (pick up -> bank or lose it), which lane a banked trip came home by, who got the first gold, who won.

var m: Node
var time := 0.0
var trips: Array[Dictionary] = []
var first_gold := -1
var first_gold_time := -1.0
var hits_landed := [0, 0]
var walls_broken := [0, 0]
var done := false
var winner := -1

var _prev_inv := [0, 0]
var _prev_score := [0, 0]
var _trip := [{}, {}]
var _prev_alive := 0


var _knocked := [0, 0]
## Items picked up (builds with crate items): who, which kind, when.
var items_picked: Array[Dictionary] = []
## Gold changing hands: knocked loose from one player, then picked up by the other. Where it was knocked loose.
var steals: Array[Dictionary] = []
## The opening gold pieces (on the floor at kick-off): how many each side banked.
var opening_banked := [0, 0]
## Pit falls, carrying or empty-handed, per player.
var pit_falls := [[0, 0], [0, 0]]
var _loot_carrier := {}
var _loot_dropper := {}
var _loot_drop_at := {}
var _opening := {}
var _prev_pos := [Vector2.ZERO, Vector2.ZERO]


func setup(match_node: Node) -> LobangBotStats:
	m = match_node
	if m.has_signal("item_picked"):
		m.item_picked.connect(func(who: LobangPlayer, kind: int) -> void: items_picked.append({"by": m.players.find(who), "kind": kind, "time": snappedf(time, 0.1)}))
	m.gold_knocked_loose.connect(func(who: LobangPlayer, count: int) -> void: _knocked[m.players.find(who)] += count)
	process_physics_priority = 10
	return self


func reset() -> void:
	time = 0.0
	trips.clear()
	first_gold = -1
	first_gold_time = -1.0
	hits_landed = [0, 0]
	walls_broken = [0, 0]
	done = false
	winner = -1
	_prev_inv = [0, 0]
	_prev_score = [0, 0]
	_trip = [{}, {}]
	_prev_alive = _alive_walls()
	steals.clear()
	items_picked.clear()
	opening_banked = [0, 0]
	pit_falls = [[0, 0], [0, 0]]
	_loot_carrier.clear()
	_loot_dropper.clear()
	_loot_drop_at.clear()
	_opening.clear()
	for loot in m.resources.get_children():
		_opening[loot.get_instance_id()] = true
	for i in range(2):
		_prev_pos[i] = m.players[i].position


## Where on the map a point is: VAULT (gold court), BRIDGE (speed strip), HOME YARD (near either home) or SIDE (anywhere else).
func zone(point: Vector2) -> String:
	for court: Rect2 in m.arena.courts:
		if court.grow(16).has_point(point):
			return "VAULT"
	if "spawn_zones" in m.arena:
		for z: Rect2 in m.arena.spawn_zones:
			if z.grow(40).has_point(point):
				return "VAULT"
	if m.arena.strip_dir_at(point) != Vector2.ZERO:
		return "BRIDGE"
	for bank in m.banks:
		if bank.area_rect().grow(150).has_point(point):
			return "HOME YARD"
	return "SIDE"


func _track_loot() -> void:
	var seen := {}
	for loot in m.resources.get_children():
		var id: int = loot.get_instance_id()
		seen[id] = true
		var now: int = -1 if loot.carrier == null else m.players.find(loot.carrier)
		var before: int = _loot_carrier.get(id, -1)
		if before >= 0 and now < 0:
			_loot_dropper[id] = before
			_loot_drop_at[id] = loot.position
		elif before < 0 and now >= 0:
			var dropper: int = _loot_dropper.get(id, -1)
			if dropper >= 0 and dropper != now:
				steals.append({"by": now, "from": dropper, "zone": zone(_loot_drop_at[id]), "time": snappedf(time, 0.1)})
			_loot_dropper.erase(id)
		_loot_carrier[id] = now
	# Gold that vanished while carried was banked by its carrier.
	for id in _loot_carrier.keys():
		if not seen.has(id) or not is_instance_id_valid(id) or (instance_from_id(id) as Node).is_queued_for_deletion():
			var who: int = _loot_carrier[id]
			if who >= 0 and _opening.has(id):
				opening_banked[who] += 1
			_loot_carrier.erase(id)


func _alive_walls() -> int:
	var count := 0
	for wall in m.arena.walls:
		if wall.alive:
			count += 1
	return count


## Lane a carrier is in, by height relative to the map centre, mirrored for player 2 (maps are turned 180 degrees):
## NORTH / MIDDLE (within 70 px of the centre line) / SOUTH.
func _lane(player_index: int, point: Vector2) -> String:
	var y := point.y
	if player_index == 1:
		y = m.arena.center.y * 2.0 - y
	if y < m.arena.center.y - 70.0:
		return "NORTH"
	if y > m.arena.center.y + 70.0:
		return "SOUTH"
	return "MIDDLE"


func _physics_process(delta: float) -> void:
	if m == null or done:
		return
	if not m.playing and time == 0.0:
		return
	if m.playing:
		time += delta
	_track_loot()
	for i in range(2):
		var p: LobangPlayer = m.players[i]
		var inv := p.inventory.size()
		var score: int = m.scores[i]
		if inv > _prev_inv[i]:
			if first_gold < 0:
				first_gold = i
				first_gold_time = time
			if _trip[i].is_empty():
				_trip[i] = {"player": i, "kind": p.kind, "start": time, "peak": 0, "lost": 0, "from_x": p.position.x}
		if not _trip[i].is_empty():
			var trip: Dictionary = _trip[i]
			trip.peak = maxi(trip.peak, inv)
			# Lane: where the carrier crosses the line halfway between where the trip began and home.
			var home: Rect2 = m.banks[i].area_rect()
			var mid_x: float = (home.get_center().x + float(trip.from_x)) * 0.5
			if absf(p.position.x - mid_x) < 12.0 and inv > 0:
				trip.lane = _lane(i, p.position)
		if score > _prev_score[i]:
			_close_trip(i, "banked", score - _prev_score[i])
		elif inv < _prev_inv[i]:
			# Gold left without scoring: knocked loose (or lost to a pit / misfire).
			var cause := "hit" if _knocked[i] > 0 and _opponent_struck(i) else ("knocked" if _knocked[i] > 0 else "pit")
			if cause == "hit":
				hits_landed[1 - i] += 1
			if not _trip[i].is_empty():
				_trip[i].lost += _prev_inv[i] - inv
				_trip[i].lost_cause = cause
				_trip[i].carried_when_lost = _prev_inv[i]
			if inv == 0:
				_close_trip(i, "lost", 0)
		# A jump of more than 80 px in one frame is a pit fall (the player is put back at home).
		if p.position.distance_to(_prev_pos[i]) > 80.0:
			pit_falls[i][1 if _prev_inv[i] > 0 else 0] += 1
		_prev_pos[i] = p.position
		_prev_inv[i] = inv
		_knocked[i] = 0
		_prev_score[i] = score
	var alive := _alive_walls()
	if alive < _prev_alive:
		# Credit the break to whoever just swung or rammed.
		for i in range(2):
			var p: LobangPlayer = m.players[i]
			if p.lunge_left > 0.0 or p.cooldown_left > p.cooldown_duration * 0.55:
				walls_broken[i] += _prev_alive - alive
				break
	_prev_alive = alive
	if not m.playing:
		_finish()


func _opponent_struck(i: int) -> bool:
	var other: LobangPlayer = m.players[1 - i]
	return other.cooldown_left > other.cooldown_duration * 0.5 or other.lunge_left > 0.0


func _close_trip(i: int, outcome: String, banked: int) -> void:
	if _trip[i].is_empty():
		return
	var trip: Dictionary = _trip[i]
	trip.outcome = outcome
	trip.banked = banked
	trip.end = time
	trip.duration = time - trip.start
	trips.append(trip)
	_trip[i] = {}


func _finish() -> void:
	done = true
	for i in range(2):
		if not _trip[i].is_empty():
			_close_trip(i, "unfinished", 0)
	var target: int = m.target_score
	winner = 0 if m.scores[0] >= target else (1 if m.scores[1] >= target else -1)


func summary() -> Dictionary:
	return {
		"time": snappedf(time, 0.01), "winner": winner, "scores": [m.scores[0], m.scores[1]],
		"first_gold": first_gold, "first_gold_time": snappedf(first_gold_time, 0.01),
		"hits": hits_landed, "walls": walls_broken, "trips": trips,
		"steals": steals, "items": items_picked, "opening_banked": opening_banked, "pit_falls": pit_falls,
	}
