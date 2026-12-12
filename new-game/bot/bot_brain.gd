class_name LobangBot
extends Node2D

## A bot that plays one side of Lobang! by "pressing keys": each frame it sets a stick direction (player.bot_move) and
## presses / releases BANG (player.bot_press), so it follows exactly the same rules as a person on the keyboard.
## The match creates one per bot player at the start of every match (B on the start screen), calls setup(match, player),
## then think(delta) every physics frame before the players move. It also draws its planned path and what it is doing.

## Play styles. greed: carry this many before heading home. extra: will detour this many seconds for one more gold.
## aggression: 0..1, how keen it is to chase a carrier instead of fetching gold. charge_pref: 0..1, how often it charges
## up a bigger BANG instead of a tap. perfect_rate: 0..1, chance a charged BANG lands in the PERFECT window.
## reaction: seconds an opponent must be in reach before it swings.
const STYLES := {
	"STEADY": {"greed": 1, "extra": 1.2, "aggression": 0.5, "charge_pref": 0.3, "perfect_rate": 0.4, "reaction": 0.12},
	"MIXED": {"greed": 2, "extra": 2.0, "aggression": 0.5, "charge_pref": 0.4, "perfect_rate": 0.4, "reaction": 0.12},
	"GREEDY": {"greed": 3, "extra": 3.0, "aggression": 0.3, "charge_pref": 0.5, "perfect_rate": 0.4, "reaction": 0.12},
	"HUNTER": {"greed": 1, "extra": 1.0, "aggression": 1.0, "charge_pref": 0.4, "perfect_rate": 0.4, "reaction": 0.12},
}
const STYLE_ORDER := ["AUTO", "STEADY", "MIXED", "GREEDY", "HUNTER"]
## AUTO picks a style from the character (design doc roles: small grabs one and runs, heavy carries a load).
const AUTO_STYLE := {
	LobangCharacters.Kind.AGILE: "STEADY",
	LobangCharacters.Kind.BALANCED: "MIXED",
	LobangCharacters.Kind.HEAVY: "GREEDY",
}

## Shared settings (the match makes fresh brains every match, so these live on the class).
## Style per side ("AUTO" or a STYLES key), and whether bots draw their path and intent.
static var side_styles := ["AUTO", "AUTO"]
static var show_paths := true
## Seed for the bots' own dice (0 = random). The batch runner sets it so runs repeat.
static var seed_base := 0

var m: Node
var index := 0
var player: LobangPlayer
var opponent: LobangPlayer
var style_name := "AUTO"
var style: Dictionary = {}

var nav := LobangNavGrid.new()
var opp_nav := LobangNavGrid.new()
var _opp_built_for := -1
var intent := "IDLE"
var path := PackedVector2Array()
var path_at := 0
var draw_debug := true
var goal := Vector2.ZERO
var target_loot: Node = null
var crate_target: LobangWall = null

var _think_left := 0.0
var _refresh_left := 0.0
var _in_reach := 0.0
var _hold_target := -1.0
var _charging_for := ""
var _stuck_time := 0.0
var _mash_left := 0.0
var _last_pos := Vector2.ZERO
var _sidestep_left := 0.0
var _sidestep := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _built_for := -1


func setup(match_node: Node, who: LobangPlayer) -> LobangBot:
	m = match_node
	player = who
	index = m.players.find(who)
	opponent = m.players[1 - index]
	style_name = side_styles[index]
	_rng.seed = seed_base * 2 + index + 1 if seed_base != 0 else randi()
	z_index = 20
	return self


func resolved_style() -> String:
	return AUTO_STYLE.get(player.kind, "MIXED") if style_name == "AUTO" else style_name


func think(delta: float) -> void:
	if m == null or not is_instance_valid(player):
		return
	if not m.playing:
		_release_all()
		intent = "IDLE"
		path = PackedVector2Array()
		queue_redraw()
		return
	style = STYLES[resolved_style()]
	if _built_for != player.kind or nav.size == Vector2i.ZERO:
		nav.setup(m.arena, player.body_radius)
		_built_for = player.kind
		_think_left = 0.0
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = 0.1
		if nav.refresh(m.arena, player):
			_think_left = 0.0
	_think_left -= delta
	if _think_left <= 0.0:
		# A little jitter so two identical bots on a mirrored map don't stay in lockstep forever.
		_think_left = 0.15 + _rng.randf() * 0.06
		_think()
	var move := _steer(delta)
	move = _fight(delta, move)
	move = _mash(delta, move)
	_press_move(move)
	queue_redraw()


# ---------------------------------------------------------------- deciding

func _think() -> void:
	var n := player.inventory.size()
	var limit: int = m.carry_limit
	var greed: int = mini(style.greed, limit)
	var opp_n := opponent.inventory.size()
	var my_speed := player.current_speed()
	var golds := _available_gold()
	var best_gold: Dictionary = {}
	for loot in golds:
		var aim := _gold_aim(loot)
		var route := nav.find(player.position, aim)
		if route.points.is_empty():
			continue
		# Gold stuck in a wall or out of reach (the path ends too far from it to pick it up): skip it.
		var reach: float = (LobangLoot.REACH - 2.0) if "REACH" in LobangLoot else 26.0
		if (route.points[route.points.size() - 1] as Vector2).distance_to(aim) > reach:
			continue
		var t: float = route.cost / my_speed + maxf(0.0, loot.reveal_left - route.cost / my_speed) + _mash_time(loot)
		var t_opp: float = opponent.position.distance_to(loot.position) * 1.2 / maxf(opponent.current_speed(), 1.0)
		# Prefer gold we reach first; gold the opponent will clearly grab first costs extra.
		var score := t + (1.5 if t_opp + 0.3 < t and opponent.inventory.size() < limit else 0.0)
		if best_gold.is_empty() or score < best_gold.score:
			best_gold = {"loot": loot, "route": route, "time": t, "score": score}

	var home := _home_goal()
	if n > 0:
		var danger := _opponent_threat()
		var want_more: bool = n < greed and not best_gold.is_empty() and best_gold.time <= style.extra and not danger
		if want_more:
			_go("MORE GOLD", best_gold.route, best_gold.loot)
		else:
			_go("HOME" if not danger else "RUN HOME", nav.find(player.position, home), null)
		return

	# Empty-handed: chase a carrier if we can cut them off before they get home, when it beats fetching gold.
	if opp_n > 0 and not _opponent_safe():
		var cut := _intercept_point()
		if not cut.is_empty():
			var gold_time: float = best_gold.time if not best_gold.is_empty() else INF
			var chase_value: float = opp_n * (0.4 + style.aggression) / (cut.time + 1.0)
			var gold_value := 1.0 / (gold_time + 1.0)
			if chase_value > gold_value:
				var near := player.position.distance_to(opponent.position) < 160.0
				_go("CHASE x%d" % opp_n, nav.find(player.position, opponent.position if near else cut.point), null)
				return
	# Items from broken crates: grab one if it is close (a short detour compared with the next gold).
	var item := _best_item(best_gold.time if not best_gold.is_empty() else INF)
	if not item.is_empty():
		_go("GET ITEM", item.route, null)
		return
	# Crates drop an item when broken: smash a nearby one when the next gold is far or contested.
	var crate := _best_crate(best_gold.time if not best_gold.is_empty() else INF)
	if not crate.is_empty():
		_go("BREAK CRATE", crate.route, null)
		crate_target = crate.wall
		return
	if not best_gold.is_empty():
		_go("GET GOLD", best_gold.route, best_gold.loot)
		return
	# Nothing to fetch: wait by the gold court, or shadow the opponent if aggressive.
	var wait_point: Vector2 = m.arena.spawn_zone.get_center()
	if "spawn_zones" in m.arena and not m.arena.spawn_zones.is_empty():
		var best := INF
		for zone: Rect2 in m.arena.spawn_zones:
			var d := player.position.distance_to(zone.get_center())
			if d < best:
				best = d
				wait_point = zone.get_center()
	_go("WAIT", nav.find(player.position, wait_point), null)


# Where to run for a piece of gold. Gold on a belt drifts (v7.2), so aim where it will be
# when we get there: walk the predicted drift along the belt, stopping where the belt ends.
func _gold_aim(loot: Node) -> Vector2:
	var pos: Vector2 = loot.position
	if not m.arena.has_method("belt_dir_at") or loot.reveal_left > 0.0:
		return pos
	var dir: Vector2 = m.arena.belt_dir_at(pos)
	if dir == Vector2.ZERO:
		return pos
	var speed: float = m.belt_speed if "belt_speed" in m else 150.0
	var t: float = player.position.distance_to(pos) / maxf(player.current_speed(), 1.0)
	var drift: float = speed * t
	var step := 8.0
	var aim := pos
	var solids: Array = m.arena.solid_rects()
	while drift > 0.0:
		var nxt: Vector2 = aim + dir * minf(step, drift)
		if m.arena.belt_dir_at(nxt) == Vector2.ZERO:
			break
		var hit := false
		for r: Rect2 in solids:
			if r.grow(10.0).has_point(nxt):
				hit = true
				break
		if hit:
			break
		aim = nxt
		drift -= step
	return aim


func _go(what: String, route: Dictionary, loot: Node) -> void:
	intent = what
	crate_target = null
	target_loot = loot
	var points: PackedVector2Array = route.points
	if points.is_empty():
		path = PackedVector2Array()
		return
	path = points
	path_at = 0
	goal = points[points.size() - 1]


## A crate worth breaking for its item: reachable in under 1.2 s, and the next gold is at least 1.5 s further off.
## Only in builds with items.
func _best_crate(gold_time: float) -> Dictionary:
	if not ("items" in m):
		return {}
	var best := {}
	for wall in m.arena.walls:
		if wall.kind != LobangWall.Kind.CRATE or not wall.blocks():
			continue
		var route := nav.find(player.position, wall.center())
		if route.points.is_empty():
			continue
		var t: float = route.cost / player.current_speed()
		if t < 1.2 and gold_time > t + 1.5 and (best.is_empty() or t < best.time):
			best = {"route": route, "time": t, "wall": wall}
	return best


## The nearest item we can reach within 1.5 s and before the next gold would take. Empty if none (or the build has no items).
func _best_item(gold_time: float) -> Dictionary:
	if not ("items" in m) or m.items == null:
		return {}
	var best := {}
	for item in m.items.get_children():
		if item.is_queued_for_deletion():
			continue
		var route := nav.find(player.position, item.position)
		if route.points.is_empty():
			continue
		var t: float = route.cost / player.current_speed()
		if t < 1.5 and t < gold_time + 0.5 and (best.is_empty() or t < best.time):
			best = {"route": route, "time": t}
	return best


func _available_gold() -> Array:
	var result := []
	for loot in m.resources.get_children():
		if loot.is_queued_for_deletion() or loot.carrier != null:
			continue
		if loot.lock_for(player) > 0.3:
			continue
		if loot.reveal_left > 1.5:
			continue
		result.append(loot)
	return result


## A point well inside our own bank, picked on the side nearest our current height.
func _home_goal() -> Vector2:
	return _inside(m.banks[index].area_rect(), player.position)


## The point of a home nearest to `from`, pulled well inside (works wherever the map puts the homes).
static func _inside(home: Rect2, from: Vector2) -> Vector2:
	var inner := home.grow(-minf(30.0, minf(home.size.x, home.size.y) * 0.3))
	return from.clamp(inner.position, inner.end)


func _opponent_safe() -> bool:
	return m.banks[1 - index].contains_player(opponent)


## True when the opponent is close, empty-handed and able to swing: time to stop being greedy.
func _opponent_threat() -> bool:
	if opponent.inventory.size() > 0 or _opponent_safe():
		return false
	var d := player.position.distance_to(opponent.position)
	return d < 170.0 and opponent.stun_left == 0.0


## Walk the opponent's likely way home; the first point we can reach before them (with a little margin) is where to cut them off.
func _intercept_point() -> Dictionary:
	if opp_nav.size == Vector2i.ZERO or _opp_built_for != opponent.kind:
		opp_nav.setup(m.arena, opponent.body_radius)
		_opp_built_for = opponent.kind
	opp_nav.refresh(m.arena, opponent)
	var opp_home: Rect2 = m.banks[1 - index].area_rect()
	var route := opp_nav.find(opponent.position, _inside(opp_home, opponent.position))
	var points: PackedVector2Array = route.points
	if points.is_empty():
		return {}
	var opp_speed := maxf(opponent.current_speed(), 1.0)
	var my_speed := player.move_speed if player.inventory.is_empty() else player.current_speed()
	var walked := 0.0
	var reach := player.radius_at(0.0) + opponent.body_radius
	for k in range(0, points.size(), 3):
		if k > 0:
			walked += points[k].distance_to(points[k - 3])
		if opp_home.has_point(points[k]):
			break
		var t_opp := walked / opp_speed
		var t_me := maxf(0.0, player.position.distance_to(points[k]) * 1.25 - reach) / my_speed
		if t_me + 0.2 <= t_opp:
			return {"point": points[k], "time": t_me}
	return {}


func _predict_opponent(seconds: float) -> Vector2:
	return opponent.position + opponent.velocity * seconds


# ---------------------------------------------------------------- moving

func _steer(delta: float) -> Vector2:
	if player.stun_left > 0.0 or player.lunge_left > 0.0:
		return Vector2.ZERO
	if _sidestep_left > 0.0:
		_sidestep_left -= delta
		return _sidestep
	if path.is_empty():
		return Vector2.ZERO
	# Skip points we've passed.
	while path_at < path.size() - 1 and player.position.distance_to(path[path_at]) < 12.0:
		path_at += 1
	# Aim at the furthest of the next few path points we can walk to in a straight line (no cutting corners into pits).
	var look := path_at
	for j in range(mini(path_at + 6, path.size() - 1), path_at, -1):
		if nav.line_clear(player.position, path[j]):
			look = j
			break
	var aim := path[look]
	var to_aim := aim - player.position
	if path_at >= path.size() - 1 and to_aim.length() < 4.0:
		return Vector2.ZERO
	var move := to_aim.normalized()
	# Breakable wall right ahead on the path: smash it.
	_smash_ahead()
	# Walking to a crate to break it: face it and tap once close.
	if crate_target != null and is_instance_valid(crate_target):
		if not crate_target.blocks():
			crate_target = null
			_think_left = 0.0
		else:
			var to_crate := crate_target.center() - player.position
			if to_crate.length() < 50.0:
				if player.facing.dot(to_crate.normalized()) > 0.8:
					_tap()
				return to_crate.normalized()
	# Stuck check: wanted to move but barely did.
	var moved := player.position.distance_to(_last_pos)
	_last_pos = player.position
	if moved < 0.6 and not player.charging and player.cooldown_left == 0.0:
		_stuck_time += delta
	else:
		_stuck_time = maxf(0.0, _stuck_time - delta)
	if _stuck_time > 0.5:
		_stuck_time = 0.0
		_sidestep = move.rotated(PI * 0.5 * (1.0 if _rng.randf() < 0.5 else -1.0))
		_sidestep_left = 0.25
		_think_left = 0.0
	return move


func _smash_ahead() -> void:
	if player.charging or player.cooldown_left > 0.0 or player.stun_left > 0.0:
		return
	for step in range(path_at, mini(path_at + 6, path.size())):
		var cell := nav.to_cell(path[step])
		if not nav.wall_at.has(cell):
			continue
		var wall: LobangWall = nav.wall_at[cell]
		if not wall.blocks():
			continue
		var near := INF
		for rect in wall.pieces:
			near = minf(near, _rect_distance(rect, player.position))
		if near < 40.0 and player.facing.dot(player.position.direction_to(wall.center()) ) > -0.2:
			_tap()
		return


static func _rect_distance(rect: Rect2, point: Vector2) -> float:
	var clamped := point.clamp(rect.position, rect.end)
	return clamped.distance_to(point)


# ---------------------------------------------------------------- fighting

func _fight(delta: float, move: Vector2) -> Vector2:
	if _opponent_safe() or player.stun_left > 0.0:
		_in_reach = 0.0
		if player.charging and _charging_for == "fight":
			_press(&"release")  # user 12-11: no cancel any more, so let it go
		return move
	var to_opp := opponent.position - player.position
	var dist := to_opp.length()
	var opp_n := opponent.inventory.size()
	var my_n := player.inventory.size()
	# Swing at a carrier, or at someone charging up next to us. Empty-handed brawls only for the HUNTER style,
	# and next to a pit only when there is gold to win (since v6.2 both BANGs land, so a brawl by a pit drops both of us in).
	var wants: bool = opp_n > 0 or (opponent.charging and dist < 150.0) or (my_n == 0 and dist < 110.0 and style.aggression > 0.7)
	if wants and opp_n == 0 and (_near_pit(player.position) or _near_pit(opponent.position)):
		wants = false
	if not wants:
		_in_reach = 0.0
		if player.charging and _charging_for == "fight":
			_press(&"release")  # user 12-11: no cancel any more, so let it go
		return move
	var clear := _clear_line(player.position, opponent.position)

	# Already charging a bigger BANG: keep closing in and let go when it reaches.
	if player.charging and _charging_for == "fight":
		var reach := player.radius_at(player.charge_fraction()) + opponent.body_radius + player.lunge_distance(player.charge_time) * 0.6
		var ready := player.charge_time >= _hold_target or player.charge_time >= player.full_charge_time
		if ready and dist < reach and clear:
			_press(&"release")
			_charging_for = ""
		elif player.charge_time > 1.85 or dist > 320.0:
			_press(&"release")  # user 12-11: no cancel any more, so let it go
			_charging_for = ""
		return to_opp.normalized() if clear else move

	if player.cooldown_left > 0.0 or player.lunge_left > 0.0 or player.charging:
		return move
	# A FULL item is waiting: one press is a full BANG at once, so save it for a carrier inside full range.
	if "full_ready" in player and player.full_ready:
		if clear and opp_n > 0 and dist < player.radius_at(1.0) * 0.85 + opponent.body_radius and player.lined_up(opponent.position, opponent.body_radius):
			_press(&"charge")
			return to_opp.normalized()
		if opp_n > 0 and dist < 260.0:
			return to_opp.normalized() if clear else move
	# Start a charged swing from a distance sometimes (and against a heavy carrier, whom a tap only robs of one piece).
	var heavy_target := opponent.light_hit_drop > 0 and opp_n >= 2
	if clear and dist < 240.0 and dist > 90.0 and (heavy_target or _rng.randf() < style.charge_pref * delta * 4.0):
		_charging_for = "fight"
		if _rng.randf() < style.perfect_rate:
			_hold_target = player.perfect_start + player.perfect_window * 0.5
		else:
			_hold_target = player.full_charge_time if heavy_target else player.full_charge_time * 0.5
		_press(&"charge")
		return to_opp.normalized()
	# Close enough for a tap: turn to face, wait the reaction time, tap.
	var tap_reach := player.radius_at(0.0) + player.lunge_base * 0.7 + opponent.body_radius
	if clear and dist < tap_reach + 30.0:
		var face := to_opp.normalized()
		if dist < tap_reach:
			_in_reach += delta
			# The BANG is a straight strip now (12-09): it has to be lined up, not just roughly facing.
			if _in_reach >= style.reaction and player.lined_up(opponent.position, opponent.body_radius):
				_tap()
				_in_reach = 0.0
		return face
	_in_reach = 0.0
	return move


func _near_pit(point: Vector2) -> bool:
	for k in range(8):
		if m.arena.pit_at(point + Vector2.from_angle(TAU * k / 8.0) * 70.0):
			return true
	return m.arena.pit_at(point)


func _clear_line(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


# ---------------------------------------------------------------- keys

var _tap_release_next := false

## Stuck parts (user 12-11): the time it takes to tap one out (what is left of it, at a bot's tapping rate).
func _mash_time(loot: Node) -> float:
	if int(loot.get("stuck") if loot.get("stuck") != null else 0) == 0:
		return 0.0
	var need: float = float(player.mash_needed) * (m.rubble_mash if int(loot.stuck) == 2 else 1.0)
	return need * (1.0 - float(loot.mash)) / 7.5


## At a stuck part it is after: stand still and tap BANG at a person's rate (match.bot_mash presses a second).
func _mash(delta: float, move: Vector2) -> Vector2:
	_mash_left -= delta
	if target_loot == null or not is_instance_valid(target_loot) or not m.has_method("mash_target"):
		return move
	if int(target_loot.get("stuck") if target_loot.get("stuck") != null else 0) == 0 or m.mash_target(player) != target_loot:
		return move
	if _mash_left <= 0.0 and not player.charging and player.cooldown_left == 0.0:
		_tap()
		var rate: Vector2 = m.bot_mash if "bot_mash" in m else Vector2(6.0, 9.5)
		_mash_left = 1.0 / _rng.randf_range(rate.x, rate.y)
	return Vector2.ZERO


func _tap() -> void:
	if player.charging or player.cooldown_left > 0.0:
		return
	_charging_for = "tap"
	_press(&"charge")
	_tap_release_next = true


func _press_move(move: Vector2) -> void:
	if _tap_release_next and player.charging:
		_press(&"release")
		_tap_release_next = false
		_charging_for = ""
	elif _tap_release_next and not player.charging and player.cooldown_left == 0.0 and player.stun_left == 0.0:
		pass
	else:
		_tap_release_next = false
	player.bot_move = move.normalized() if move.length() > 0.01 else Vector2.ZERO


func _press(what: StringName) -> void:
	player.bot_press(what)


func _release_all() -> void:
	if is_instance_valid(player):
		player.bot_move = Vector2.ZERO
	_tap_release_next = false
	_charging_for = ""


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if not draw_debug or not show_paths or m == null or not m.playing:
		return
	var color: Color = player.team_color
	if path.size() > 1:
		var rest := path.slice(path_at)
		rest.insert(0, player.position)
		if rest.size() > 1:
			draw_polyline(rest, Color(color, 0.55), 2.0)
		draw_circle(goal, 5.0, Color(color, 0.8))
	var font := ThemeDB.fallback_font
	var label := "%s · %s" % [resolved_style(), intent]
	draw_string(font, player.position + Vector2(-80, -player.body_radius - 26), label, HORIZONTAL_ALIGNMENT_CENTER, 160, 13, color)
