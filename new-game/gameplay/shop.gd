class_name LobangShop
extends Node2D
## The shop (SHOP mode, user 12-11 / 12-12). Carry parts, press the item key (P1 R, P2 2, vs bot right click) with
## no gear on: a menu opens next to you and you stand still. Up / down (W S, arrow keys, mouse wheel) picks one of your
## crew's three items, the item key buys it, BANG or CANCEL closes the menu. An item costs 1, 2 or 3 of the parts you
## carry; buying takes a cast of CAST[n - 1] seconds (1.5 / 2.4 / 3.6) standing still, and a hit breaks it (the parts
## drop as usual; the robot shrugs off taps). When the bar is full the parts are gone and the item lands on you at once.
## Spent parts come back on the map PART_RETURN seconds later (the match's total grows by the same number).
## One item at a time. With an item on, the item key uses it.
##
## PUFF (BALANCED): HOMING MISSILE (1): two shots, MISSILE_GAP apart; flies at the other player, who can knock it out
##   of the air with a BANG while it is inside the ring round them; a hit throws them, every part drops and they limp
##   for HURT_TIME. JETPACK (2): the item key hops you JET_HOP px the way you are going (or facing), over lava;
##   JET_USES hops, a hop that would end over lava carries on to the far side; lost if you fall.
##   EXO MECH (3): you ride a slow mech; BANG throws the claw (a wide strip, about the robot's BANG): it grabs the other
##   player, the close-up plays, they go round the planet and land face down next to you, stunned MECH_DAZE. Hits in
##   front dent the armour (MECH_HP; full BANG 2, PERFECT 3, medium 1), a hit in the back or an orbital strike wrecks
##   it; the item key climbs out (it is gone for good).
## ZIP (AGILE): ENERGY DOME (1): the other base is shut for DOME_TIME seconds; nothing can be delivered there and its
##   owner bounces off. POWER CORE (2, user 12-12): ZIP hits as hard as the robot (walls: tap 1 layer, full 2, PERFECT
##   3; the robot's knock-back) until ZIP falls in the lava; no time limit.
##   REMOTE (3): a signal flies at the other player; when it
##   lands the close-up plays, then every part they carry drops and their controls are reversed for REVERSE_TIME.
## ROBOT (HEAVY): BOMB (1): thrown ahead, goes off BOMB_FUSE after it lands, like a barrel; it can't be hit or knocked
##   away (a BANG clanks off it), the only way out is to run out of its ring. MAGNET (2, one go): pulls
##   every loose part in MAGNET_REACH to you and one off the other player's back if they are close; pulled parts fly
##   over lava. ORBITAL STRIKE (3): the close-up plays, then STRIKES beams come down one after another, each on the
##   other player: its red ring follows them and locks STRIKE_LOCK before the beam, so someone who keeps running can
##   just get out from under it; the last one follows them to the end and always lands (bigger, everything drops,
##   STRIKE_FINAL_STUN). Anyone under a beam is thrown and drops everything, the robot too.
##
## The match calls setup(), reset(), step() (not during a struggle or a close-up), on_item_key(), takes_input(),
## on_bang() (every BANG that goes off), on_fell(), domed(); while cg_on() it calls step_cg() instead of playing.
## This node draws plain shapes for the graybox; the art build hides it and draws from the same state
## (art/art_shop.gd, art/art_shop_cg.gd).

signal menu_opened(player: LobangPlayer)
signal cast_started(player: LobangPlayer, tier: int)
signal cast_broken(player: LobangPlayer)
signal gear_arrived(player: LobangPlayer, gear: String)
signal gear_used(player: LobangPlayer, gear: String)
signal gear_denied(player: LobangPlayer)
signal gear_lost(player: LobangPlayer, gear: String)
signal missile_launched(missile: Dictionary)
signal missile_hit(missile: Dictionary, victim: LobangPlayer)
signal missile_knocked(missile: Dictionary)
signal claw_thrown(player: LobangPlayer, caught: bool)
signal mech_dented(player: LobangPlayer, damage: int)
signal mech_wrecked(player: LobangPlayer)
signal bomb_thrown(bomb: Dictionary)
signal bomb_blew(point: Vector2)
## After a bomb went off: who it caught (they fly, go dizzy, lose their parts).
signal bomb_done(bomb: Dictionary, caught: Array)
## A BANG at a bomb on the floor: it doesn't move, the attacker bounces off (user 12-12: you can only run).
signal bomb_clanked(player: LobangPlayer, bomb: Dictionary)
signal magnet_pulled(player: LobangPlayer)
signal strike_landed(point: Vector2)
signal dome_bounced(player: LobangPlayer)
signal cg_started(cg: Dictionary)
signal cg_ended(cg: Dictionary)

const GEAR := {
	LobangCharacters.Kind.BALANCED: ["missile", "jetpack", "mech"],
	LobangCharacters.Kind.AGILE: ["dome", "core", "remote"],
	LobangCharacters.Kind.HEAVY: ["bomb", "magnet", "orbital"],
}
const NAMES := {"missile": "HOMING MISSILE", "jetpack": "JETPACK", "mech": "EXO MECH", "core": "POWER CORE",
	"dome": "ENERGY DOME", "remote": "REMOTE", "bomb": "BOMB", "magnet": "MAGNET", "orbital": "ORBITAL STRIKE"}
## Gear that the item key fires off (the rest works by itself while it lasts).
const ACTIVE := ["missile", "jetpack", "mech", "dome", "remote", "bomb", "magnet", "orbital"]
const CAST := [1.5, 2.4, 3.6]
const PART_RETURN := 5.0
## Close-ups (baked from the opening-film thread's storyboards, art/shop/cg_*.gd): their length in seconds, plus
## CG_BARS at each end where the black bars slide over the game.
const CG_LEN := {"mech": 7.55, "remote": 4.38, "orbital": 4.18}
const CG_BARS := 0.3

const MISSILE_SHOTS := 2
const MISSILE_GAP := 5.0
const MISSILE_SPEED := 300.0
const MISSILE_TURN := 3.0
const MISSILE_LIFE := 6.0
const MISSILE_RING := 44.0
const MISSILE_KNOCK := 520.0
const MISSILE_STUN := 0.6
const HURT_TIME := 10.0
const JET_USES := 3
const JET_HOP := 170.0
const JET_HOP_TIME := 0.5
## A hop that would come down over lava goes on (at the same speed) for up to this long to reach the far side.
const JET_HOP_EXTRA := 0.5
const MECH_HP := 6
const MECH_SPEED := 0.7
const CLAW_REACH := 170.0
const CLAW_WIDTH := 80.0
const CLAW_LAG := 0.9
const CLAW_SHOW := 0.35
const MECH_THROW := 70.0
const MECH_DAZE := 5.0
const WRECK_STUN := 1.2
## The POWER CORE gives ZIP these of the robot's numbers.
const CORE_STATS := ["wall_layers", "wall_full_layers", "wall_perfect_layers", "hit_force", "hit_reward"]
const DOME_TIME := 10.0
const DOME_PUSH := 380.0
const REMOTE_SPEED := 420.0
const REMOTE_LIFE := 3.0
const REVERSE_TIME := 2.0
## Further than the blast reaches, so a robot that stands still after the throw is safe.
const BOMB_THROW := 190.0
const BOMB_FLIGHT := 0.45
const BOMB_FUSE := 1.0
const BOMB_RADIUS := 136.0
## Whoever it catches is dizzy at least this long (the approved bomb-hit mockup: lands sooty and dizzy).
const BOMB_STUN := 1.0
## How hard a BANG at the bomb throws the attacker back.
const BOMB_RECOIL := 260.0
const MAGNET_REACH := 230.0
const MAGNET_STEAL := 200.0
const MAGNET_TIME := 1.6
const MAGNET_PULL := 460.0
const STRIKES := 12
const STRIKE_GAP := 0.85
const STRIKE_WARN := 1.0
## The ring stops following the other player this long before the beam lands (they can run out from under it).
const STRIKE_LOCK := 0.6
const STRIKE_RADIUS := 70.0
const STRIKE_KNOCK := 480.0
const STRIKE_STUN := 0.6
const STRIKE_FINAL_RADIUS := 90.0
const STRIKE_FINAL_STUN := 2.0

var m: Node2D
var active := false
var clock := 0.0
## Per player: menu, sel, cast {tier, t}, gear, ammo, cool, left, uses, over, hp, claw_t, claw_dir, claw_hit, got_t,
## deny_t, face_down (s left), wreck_t, bot_t, bot_release.
var ps: Array[Dictionary] = [{}, {}]
var missiles: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var bombs: Array[Dictionary] = []
var strikes: Array[Dictionary] = []
var domes := PackedFloat32Array([0.0, 0.0])
var returns: Array[float] = []
var cg := {}
var cg_seen := 0
## The close-ups' lengths: CG_LEN, or the baked frames' own times when the art is there.
var cg_len := CG_LEN.duplicate()


func setup(game: Node2D) -> void:
	m = game
	for cg_name in cg_len:
		var path := "res://art/shop/cg_%s.gd" % cg_name
		if ResourceLoader.exists(path):
			var total := 0.0
			for ms in load(path).MS:
				total += float(ms) / 1000.0
			cg_len[cg_name] = total
	m.player_hit.connect(func(_a: LobangPlayer, victim: LobangPlayer, _p: float, _pf: bool, strong: bool) -> void: _shaken(victim, strong))
	m.player_hurt.connect(func(victim: LobangPlayer, _cause: String) -> void: _shaken(victim, true))
	m.struggle_started.connect(func(a: LobangPlayer, b: LobangPlayer) -> void:
		_shaken(a, true)
		_shaken(b, true))
	reset(false)


func reset(on: bool) -> void:
	active = on
	clock = 0.0
	for i in 2:
		ps[i] = _fresh()
		if m != null:
			_restore(m.players[i])
	missiles.clear()
	bolts.clear()
	bombs.clear()
	strikes.clear()
	domes = PackedFloat32Array([0.0, 0.0])
	returns.clear()
	cg = {}
	queue_redraw()


static func _fresh() -> Dictionary:
	return {"menu": false, "sel": 0, "cast": {}, "gear": "", "ammo": 0, "cool": 0.0, "left": 0.0, "uses": 0, "over": false,
		"hp": 0, "claw_t": -9.0, "claw_dir": Vector2.RIGHT, "claw_hit": false, "got_t": -9.0, "deny_t": -9.0, "face_down": 0.0,
		"wreck_t": -9.0, "bot_t": 0.0, "bot_release": false, "magnet": 0.0, "gear_t": 0.0, "crossing": false}


func _i(player: LobangPlayer) -> int:
	return player.player_number - 1


func gear_list(player: LobangPlayer) -> Array:
	return GEAR.get(player.kind, GEAR[LobangCharacters.Kind.BALANCED])


func gear_of(player: LobangPlayer) -> String:
	return ps[_i(player)].gear


func casting(player: LobangPlayer) -> bool:
	return not (ps[_i(player)].cast as Dictionary).is_empty()


func menu_open(player: LobangPlayer) -> bool:
	return ps[_i(player)].menu


## Can the item key open the shop for this player right now (the HUD's "R SHOP" hint)?
func can_shop(player: LobangPlayer) -> bool:
	var st: Dictionary = ps[_i(player)]
	return active and st.gear == "" and not st.menu and (st.cast as Dictionary).is_empty() and not player.inventory.is_empty()


func domed(base_index: int) -> bool:
	return active and domes[base_index] > 0.0


func in_mech(player: LobangPlayer) -> bool:
	return active and ps[_i(player)].gear == "mech"


func cg_on() -> bool:
	return not cg.is_empty()


# ---------------------------------------------------------------- input

func on_item_key(player: LobangPlayer) -> void:
	if not active or cg_on() or not m.playing:
		return
	var i := _i(player)
	var st: Dictionary = ps[i]
	if st.menu:
		_confirm(player)
		return
	if not (st.cast as Dictionary).is_empty():
		return
	if st.gear != "":
		use_gear(player)
		return
	if player.inventory.is_empty() or player.stun_left > 0.0:
		st.deny_t = clock
		gear_denied.emit(player)
		return
	st.menu = true
	st.sel = 0
	player.hold = true
	player.cancel_inputs()
	menu_opened.emit(player)


## While this player's menu is open their own keys drive it (up / down, the item key buys, BANG closes). Returns true
## when the event was theirs.
func takes_input(player: LobangPlayer, event: InputEvent) -> bool:
	if not active or not ps[_i(player)].menu or player.is_bot:
		return false
	var p := "p%d_" % player.player_number
	var st: Dictionary = ps[_i(player)]
	var up := event.is_action_pressed(p + "up", false)
	var down := event.is_action_pressed(p + "down", false)
	if player.mouse_controls and event is InputEventMouseButton and event.pressed:
		up = up or event.button_index == MOUSE_BUTTON_WHEEL_UP
		down = down or event.button_index == MOUSE_BUTTON_WHEEL_DOWN
	if up or down:
		st.sel = posmod(int(st.sel) + (-1 if up else 1), 4)
		return true
	var item := &"mouse_item" if player.mouse_controls else StringName(p + "item")
	var bang := &"mouse_bang" if player.mouse_controls else StringName(p + "bang")
	if event.is_action_pressed(item):
		_confirm(player)
		return true
	if event.is_action_pressed(bang):
		close_menu(player)
		return true
	return event.is_action(item) or event.is_action(bang) or event.is_action(p + "up") or event.is_action(p + "down")


func close_menu(player: LobangPlayer) -> void:
	var st: Dictionary = ps[_i(player)]
	if st.menu:
		st.menu = false
		if (st.cast as Dictionary).is_empty():
			player.hold = false


func _confirm(player: LobangPlayer) -> void:
	var st: Dictionary = ps[_i(player)]
	var sel: int = st.sel
	if sel >= 3:
		close_menu(player)
		return
	if player.inventory.size() < sel + 1:
		st.deny_t = clock
		gear_denied.emit(player)
		return
	st.menu = false
	start_cast(player, sel + 1)


## Buy the tier-n item (n parts). Bots call this directly.
func start_cast(player: LobangPlayer, tier: int) -> bool:
	var st: Dictionary = ps[_i(player)]
	if not active or st.gear != "" or player.inventory.size() < tier or tier < 1 or tier > 3:
		return false
	st.menu = false
	st.cast = {"tier": tier, "t": 0.0, "total": CAST[tier - 1]}
	player.hold = true
	player.cancel_inputs()
	cast_started.emit(player, tier)
	return true


## A hit (or a hazard, or a struggle) on this player: the menu closes and a trade breaks off. The robot keeps forging
## through a light hit (strong false).
func _shaken(player: LobangPlayer, strong: bool) -> void:
	if not active:
		return
	var st: Dictionary = ps[_i(player)]
	if st.menu:
		close_menu(player)
	if not (st.cast as Dictionary).is_empty() and (strong or player.kind != LobangCharacters.Kind.HEAVY):
		_break_cast(player)


func _break_cast(player: LobangPlayer) -> void:
	var st: Dictionary = ps[_i(player)]
	st.cast = {}
	player.hold = false
	cast_broken.emit(player)


# ---------------------------------------------------------------- the match loop

func step(delta: float) -> void:
	if not active:
		return
	clock += delta
	for k in range(returns.size() - 1, -1, -1):
		returns[k] -= delta
		if returns[k] <= 0.0:
			returns.remove_at(k)
			m.total_gold += 1
			m.refill_requests += 1
			m._refill_zones.append(randi() % maxi(1, m.arena.spawn_zones.size()))
	for b in 2:
		domes[b] = maxf(0.0, domes[b] - delta)
	for i in 2:
		_step_player(i, delta)
	_step_missiles(delta)
	_step_bolts(delta)
	_step_bombs(delta)
	_step_strikes(delta)
	_step_domes()
	queue_redraw()


func _step_player(i: int, delta: float) -> void:
	var player: LobangPlayer = m.players[i]
	var st: Dictionary = ps[i]
	st.face_down = maxf(0.0, st.face_down - delta)
	# Anything that stuns or throws you (a barrel, a bomb, a beam) shuts the menu and breaks a trade; the robot shrugs
	# off a shove that doesn't stun.
	var shaken := player.stun_left > 0.0 or (player.knockback.length() > 150.0 and player.kind != LobangCharacters.Kind.HEAVY)
	if st.menu:
		player.hold = true
		if player.inventory.is_empty() or shaken:
			close_menu(player)
	var cast: Dictionary = st.cast
	if not cast.is_empty():
		player.hold = true
		if player.inventory.size() < int(cast.tier) or shaken:
			_break_cast(player)
		else:
			cast.t += delta
			if cast.t >= cast.total:
				_finish_cast(player, cast.tier)
	if player.is_bot:
		_bot_think(i, delta)
	match st.gear:
		"missile":
			st.cool = maxf(0.0, st.cool - delta)
		"jetpack":
			# A hop that would come down over lava carries on (up to JET_HOP_EXTRA more) until it is over floor. The
			# player steps before the shop, so look one frame ahead.
			if player.hop_left > 0.0 and player.hop_left <= delta * 1.5 and st.left < JET_HOP_EXTRA:
				if m.arena.pit_at(player.position + player.hop_velocity * player.hop_left):
					var more := minf(delta, JET_HOP_EXTRA - float(st.left))
					player.hop_left += more
					st.left += more
			player.flying = player.hop_left > 0.0
			if player.hop_left <= 0.0:
				st.left = 0.0
				if st.uses <= 0:
					_lose_gear(player)
		"mech":
			pass
	if st.magnet > 0.0:
		st.magnet = maxf(0.0, st.magnet - delta)
		_magnet_step(player, delta)


func _finish_cast(player: LobangPlayer, tier: int) -> void:
	var st: Dictionary = ps[_i(player)]
	st.cast = {}
	player.hold = false
	# The parts go: the last ones picked up first.
	for k in tier:
		var loot: LobangLoot = player.inventory.pop_back()
		if loot != null:
			loot.carrier = null
			loot.queue_free()
		returns.append(PART_RETURN)
	var gear: String = gear_list(player)[tier - 1]
	st.gear = gear
	st.got_t = clock
	st.gear_t = 0.0
	match gear:
		"missile":
			st.ammo = MISSILE_SHOTS
			st.cool = 0.0
		"jetpack":
			st.uses = JET_USES
			st.left = 0.0
		"mech":
			st.hp = MECH_HP
			player.speed_scale = MECH_SPEED
			player.bang_override = _claw
			player.absorb = _armour
		"core":
			var robot: Dictionary = LobangCharacters.DATA[LobangCharacters.Kind.HEAVY]
			for stat in CORE_STATS:
				player.set(stat, robot[stat])
	gear_arrived.emit(player, gear)


## The player's own stats back as their character has them (gear ran out, was used up, lost or left).
func _restore(player: LobangPlayer) -> void:
	player.apply_kind(player.kind)
	player.speed_scale = 1.0
	player.bang_override = Callable()
	player.absorb = Callable()
	player.flying = false
	player.hold = false
	player.hop_left = 0.0


func _lose_gear(player: LobangPlayer) -> void:
	var st: Dictionary = ps[_i(player)]
	var gear: String = st.gear
	if gear == "":
		return
	st.gear = ""
	_restore(player)
	gear_lost.emit(player, gear)


## Fell into a pit: whatever they had is gone (user: the jetpack is not dropped, it is just gone).
func on_fell(player: LobangPlayer) -> void:
	if not active:
		return
	var st: Dictionary = ps[_i(player)]
	close_menu(player)
	if not (st.cast as Dictionary).is_empty():
		_break_cast(player)
	_lose_gear(player)


# ---------------------------------------------------------------- using gear

func use_gear(player: LobangPlayer) -> void:
	var i := _i(player)
	var st: Dictionary = ps[i]
	var gear: String = st.gear
	var rival: LobangPlayer = m.players[1 - i]
	if player.stun_left > 0.0 or not ACTIVE.has(gear):
		st.deny_t = clock
		gear_denied.emit(player)
		return
	match gear:
		"jetpack":
			if player.hop_left > 0.0 or st.uses <= 0:
				st.deny_t = clock
				gear_denied.emit(player)
				return
			var dir: Vector2 = player.bot_move if player.is_bot else player.keyboard_move()
			if player.reverse_left > 0.0:
				dir = -dir
			if dir.length() < 0.2:
				dir = player.facing if player.facing != Vector2.ZERO else Vector2.RIGHT
			dir = dir.normalized()
			player.facing = dir
			player.hop_time = JET_HOP_TIME
			player.hop_left = JET_HOP_TIME
			player.hop_velocity = dir * JET_HOP / JET_HOP_TIME
			player.flying = true
			st.uses -= 1
			st.left = 0.0  # the extra time used to reach the far side of a pit
		"missile":
			if st.cool > 0.0:
				st.deny_t = clock
				gear_denied.emit(player)
				return
			var dir: Vector2 = player.facing if player.facing != Vector2.ZERO else Vector2.RIGHT
			var missile := {"pos": player.position + dir * (player.body_radius + 6.0), "vel": dir * MISSILE_SPEED, "owner": player,
				"target": rival, "t": 0.0, "state": "fly", "trail": []}
			missiles.append(missile)
			st.ammo -= 1
			st.cool = MISSILE_GAP
			missile_launched.emit(missile)
			if st.ammo <= 0:
				st.gear = ""
		"mech":
			# Climbing out: the mech folds away for good.
			st.gear = ""
			_restore(player)
			gear_lost.emit(player, "mech")
		"dome":
			domes[1 - i] = DOME_TIME
			st.gear = ""
		"remote":
			bolts.append({"pos": player.position, "owner": player, "target": rival, "t": 0.0})
			st.gear = ""
		"bomb":
			var dir: Vector2 = player.facing if player.facing != Vector2.ZERO else Vector2.RIGHT
			var to: Vector2 = player.position + dir * BOMB_THROW
			var floor_rect: Rect2 = m.arena.floor_rect.grow(-16.0)
			to = Vector2(clampf(to.x, floor_rect.position.x, floor_rect.end.x), clampf(to.y, floor_rect.position.y, floor_rect.end.y))
			var bomb := {"from": player.position, "to": to, "t": 0.0, "owner": player, "landed": false}
			bombs.append(bomb)
			st.gear = ""
			bomb_thrown.emit(bomb)
		"magnet":
			st.magnet = MAGNET_TIME
			st.gear = ""
			_steal(player, rival)
			magnet_pulled.emit(player)
		"orbital":
			st.gear = ""
			start_cg("orbital", {"owner": player})
	gear_used.emit(player, gear)


# ---- missile

func _step_missiles(delta: float) -> void:
	for missile in missiles.duplicate():
		missile.t += delta
		var trail: Array = missile.trail
		trail.push_front(missile.pos)
		if trail.size() > 8:
			trail.pop_back()
		if missile.state != "fly":
			missile.vel = (missile.vel as Vector2).move_toward(Vector2.ZERO, 260.0 * delta)
			missile.pos += missile.vel * delta
			if missile.t >= 1.2:
				missiles.erase(missile)
			continue
		var target: LobangPlayer = missile.target
		var want: Vector2 = (target.position - missile.pos).normalized()
		var vel: Vector2 = missile.vel
		var turn := clampf(vel.angle_to(want), -MISSILE_TURN * delta, MISSILE_TURN * delta)
		missile.vel = vel.rotated(turn).normalized() * MISSILE_SPEED
		missile.pos += missile.vel * delta
		if (missile.pos as Vector2).distance_to(target.position) <= target.body_radius + 6.0:
			_missile_lands(missile, target)
		elif missile.t >= MISSILE_LIFE:
			_dud(missile)


func _dud(missile: Dictionary) -> void:
	missile.state = "dud"
	missile.t = 0.0
	missile.vel = (missile.vel as Vector2) * 0.4


func _missile_lands(missile: Dictionary, target: LobangPlayer) -> void:
	var owner: LobangPlayer = missile.owner
	missiles.erase(missile)
	if m.banks[_i(target)].contains_player(target):
		m._visual_blast(missile.pos, 22.0, Color("#ffcd53"), "")
		return
	if target.try_block({"power": 1.0, "perfect": false, "from": missile.pos}):
		m._visual_blast(missile.pos, 26.0, Color("#ffcd53"), "BOOM!")
		return
	var dir: Vector2 = (missile.vel as Vector2).normalized()
	target.knocked_by = owner
	target.receive_bang(dir * MISSILE_KNOCK, MISSILE_STUN, true)
	m._drop_inventory(target, Vector2.ZERO, false, 0, true, owner)
	target.hurt_left = HURT_TIME
	missile_hit.emit(missile, target)
	# The art build plays it like a PERFECT landing (user 12-12: "like a PERFECT hit, plus an explosion").
	m.player_hit.emit(owner, target, 1.0, true, true)
	m._visual_blast(target.position, 40.0, Color("#ff8157"), "BOOM!")


## Every BANG that goes off: a missile inside the ring round the one who let it go, or caught in the strip, is
## knocked out of the air.
func on_bang(player: LobangPlayer, area: Dictionary) -> void:
	if not active:
		return
	for missile in missiles:
		if missile.state != "fly" or missile.owner == player:
			continue
		var near: bool = (missile.pos as Vector2).distance_to(player.position) <= MISSILE_RING + player.body_radius
		if near or m._reaches(area, missile.pos, 6.0):
			missile.state = "knocked"
			missile.t = 0.0
			missile.vel = (player.position.direction_to(missile.pos) if near else area.facing as Vector2) * 220.0
			missile_knocked.emit(missile)
	# The bomb can't be hit or knocked away (user 12-12): the BANG clanks off it and throws the attacker back.
	for bomb in bombs:
		if bomb.landed and m._reaches(area, bomb.to, 8.0):
			player.cancel_lunge()
			player.knockback = -(area.facing as Vector2) * BOMB_RECOIL
			bomb_clanked.emit(player, bomb)
			break


# ---- remote

func _step_bolts(delta: float) -> void:
	for bolt in bolts.duplicate():
		bolt.t += delta
		var target: LobangPlayer = bolt.target
		bolt.pos = (bolt.pos as Vector2).move_toward(target.position, REMOTE_SPEED * delta)
		if (bolt.pos as Vector2).distance_to(target.position) <= target.body_radius + 4.0:
			bolts.erase(bolt)
			start_cg("remote", {"owner": bolt.owner, "victim": target})
			return
		if bolt.t >= REMOTE_LIFE:
			bolts.erase(bolt)


# ---- bomb

func _step_bombs(delta: float) -> void:
	for bomb in bombs.duplicate():
		bomb.t += delta
		if not bomb.landed and bomb.t >= BOMB_FLIGHT:
			bomb.landed = true
		if bomb.t >= BOMB_FLIGHT + BOMB_FUSE:
			bombs.erase(bomb)
			var before: Array[float] = []
			for player: LobangPlayer in m.players:
				before.append(player.stun_left)
			m._breaker = bomb.owner
			m._environment_blast(bomb.to, BOMB_RADIUS)
			m._breaker = null
			bomb_blew.emit(bomb.to)
			# Whoever it threw gets the PERFECT-style hit camera (user 12-12: "zoom in, the impact").
			var owner_i := _i(bomb.owner)
			var caught: Array = []
			for k in [1 - owner_i, owner_i]:
				var victim: LobangPlayer = m.players[k]
				if victim.stun_left > before[k] + 0.01:
					victim.stun_left = maxf(victim.stun_left, BOMB_STUN)
					if caught.is_empty():
						m.player_hit.emit(bomb.owner, victim, 1.0, true, true)
					caught.append(victim)
			bomb_done.emit(bomb, caught)


func bomb_pos(bomb: Dictionary) -> Vector2:
	var u := clampf(bomb.t / BOMB_FLIGHT, 0.0, 1.0)
	return (bomb.from as Vector2).lerp(bomb.to, u)


# ---- magnet

func _magnet_step(player: LobangPlayer, delta: float) -> void:
	if player.inventory.size() >= m.carry_limit:
		return
	for loot: LobangLoot in m.resources.get_children():
		if loot.carrier != null or loot.is_queued_for_deletion() or loot.stuck != LobangLoot.Stuck.NONE or loot.reveal_left > 0.0:
			continue
		if loot.position.distance_to(player.position) > MAGNET_REACH or not m._clear_line(loot.position, player.position):
			continue
		loot.lock_player(_i(player), 0.0)
		loot.velocity = loot.velocity.move_toward(loot.position.direction_to(player.position) * MAGNET_PULL, 2400.0 * delta)
		loot.fly_to = player
		loot.fly_left = 0.2


func _steal(player: LobangPlayer, rival: LobangPlayer) -> void:
	if rival.inventory.is_empty() or rival.position.distance_to(player.position) > MAGNET_STEAL:
		return
	if m.banks[_i(rival)].contains_player(rival) or in_mech(rival):
		return
	m._drop_inventory(rival, rival.position.direction_to(player.position) * 300.0, false, 1, false, player)


# ---- mech

## BANG in the mech throws the claw: a wide strip ahead. A catch starts the close-up.
func _claw(player: LobangPlayer) -> void:
	var i := _i(player)
	var st: Dictionary = ps[i]
	var rival: LobangPlayer = m.players[1 - i]
	player.cooldown_left = CLAW_LAG
	st.claw_t = clock
	st.claw_dir = player.facing
	var local := rival.position - player.position
	var along := local.dot(player.facing)
	var across := absf(local.dot(player.facing.orthogonal()))
	var caught: bool = along > 0.0 and along <= CLAW_REACH + rival.body_radius and across <= CLAW_WIDTH * 0.5 + rival.body_radius * 0.7 \
		and m._clear_line(player.position, rival.position) and not m.banks[1 - i].contains_player(rival)
	st.claw_hit = caught
	claw_thrown.emit(player, caught)
	if not caught:
		return
	if in_mech(rival):
		_armour(rival, {"power": 1.0, "perfect": true, "from": player.position})
		return
	if rival.shield_left > 0.0:
		rival.try_block()
		return
	start_cg("mech", {"owner": player, "victim": rival})


## The mech takes the hit on its armour (player.absorb): a front hit dents it, a back hit wrecks it. Always true: the
## pilot is never thrown and keeps their parts while the mech stands.
func _armour(player: LobangPlayer, hit: Dictionary) -> bool:
	var st: Dictionary = ps[_i(player)]
	if st.gear != "mech":
		return false
	if hit.get("edge", false):
		return true
	var damage := 2
	if hit.has("power"):
		var power: float = hit.power
		damage = 3 if hit.get("perfect", false) else (2 if power >= 1.0 else (1 if power >= player.medium_power else 0))
	if hit.has("from"):
		var from: Vector2 = hit.from
		if player.facing.dot(player.position.direction_to(from)) < -0.35:
			wreck(player)
			return true
	st.hp = int(st.hp) - damage
	mech_dented.emit(player, damage)
	if st.hp <= 0:
		wreck(player)
	return true


func wreck(player: LobangPlayer) -> void:
	var st: Dictionary = ps[_i(player)]
	if st.gear != "mech":
		return
	st.gear = ""
	st.wreck_t = clock
	_restore(player)
	player.stun_left = maxf(player.stun_left, WRECK_STUN)
	player.cancel_inputs()
	m._drop_inventory(player, Vector2.ZERO, false, 0, true, null)
	mech_wrecked.emit(player)
	m.shake = maxf(m.shake, 10.0)


# ---- dome

func _step_domes() -> void:
	for b in 2:
		if domes[b] <= 0.0:
			continue
		var owner: LobangPlayer = m.players[b]
		var rect: Rect2 = m.banks[b].area_rect().grow(owner.body_radius)
		if not rect.has_point(owner.position):
			continue
		var out := rect.get_center().direction_to(owner.position)
		if out == Vector2.ZERO:
			out = Vector2.DOWN
		if owner.knockback.dot(out) < DOME_PUSH * 0.5:
			owner.knockback = out * DOME_PUSH
			dome_bounced.emit(owner)


# ---- orbital strike

## t counts up to the moment the beam lands (0); its spot is picked STRIKE_WARN before, when the red ring appears.
## The close-up already showed the first beam coming down: it lands the moment the game is back.
## The first ring shows up as the game comes back and its beam lands STRIKE_WARN later.
func _start_strikes(owner: LobangPlayer) -> void:
	for k in STRIKES:
		var final := k == STRIKES - 1
		var strike := {"at": Vector2.INF, "t": -STRIKE_WARN - STRIKE_GAP * k, "owner": owner, "final": final,
			"radius": STRIKE_FINAL_RADIUS if final else STRIKE_RADIUS, "locked": false}
		if strike.t >= -STRIKE_WARN:
			strike.at = _strike_spot(owner)
		strikes.append(strike)


## Every ring goes on the other player (user 12-12: "the beams follow the opponent").
func _strike_spot(owner: LobangPlayer) -> Vector2:
	return m.players[1 - _i(owner)].position


func _step_strikes(delta: float) -> void:
	for strike in strikes.duplicate():
		strike.t += delta
		if (strike.at as Vector2) == Vector2.INF and strike.t >= -STRIKE_WARN:
			strike.at = _strike_spot(strike.owner)
		if (strike.at as Vector2) != Vector2.INF and strike.t < 0.0:
			# The ring follows the other player (a little behind), then locks STRIKE_LOCK before the beam; the last
			# one never locks.
			if strike.final or strike.t < -STRIKE_LOCK:
				var target: Vector2 = _strike_spot(strike.owner)
				strike.at = target if strike.final and strike.t > -0.15 else (strike.at as Vector2).lerp(target, 1.0 - exp(-10.0 * delta))
			else:
				strike.locked = true
		if not strike.has("done") and strike.t >= 0.0:
			strike.done = true
			if strike.final:
				strike.at = _strike_spot(strike.owner)
			_strike(strike.at, strike.owner, strike.final)
		if strike.t >= 0.6:
			strikes.erase(strike)


## A beam lands. The last one (final) is bigger, ignores the shield and the home base, and stuns for longer.
func _strike(point: Vector2, owner: LobangPlayer, final := false) -> void:
	var radius := STRIKE_FINAL_RADIUS if final else STRIKE_RADIUS
	var area: Dictionary = m._round(point, radius)
	m._visual_blast(point, radius, Color("#ffcd53") if final else Color("#ff5a4f"), "")
	m._launch_loose(area, 380.0)
	for player: LobangPlayer in m.players:
		if player.position.distance_to(point) > radius + player.body_radius * 0.5:
			continue
		if not final and m.banks[_i(player)].contains_player(player):
			continue
		if in_mech(player):
			wreck(player)
			continue
		if not final and player.try_block():
			continue
		var dir := point.direction_to(player.position)
		if dir == Vector2.ZERO:
			dir = Vector2.from_angle(randf() * TAU)
		player.knocked_by = owner if player != owner else null
		player.receive_bang(dir * STRIKE_KNOCK, STRIKE_FINAL_STUN if final else STRIKE_STUN, true)
		m._drop_inventory(player, Vector2.ZERO, false, 0, true, owner if player != owner else null)
		m.player_hurt.emit(player, "strike")
		if final and player != owner:
			m.player_hit.emit(owner, player, 1.0, true, true)
	for wall: LobangWall in m._walls_in_blast(area):
		if wall.kind != LobangWall.Kind.SWING:
			wall.shatter(point)
	m._trigger_barrels(area)
	strike_landed.emit(point)


# ---------------------------------------------------------------- close-ups

func start_cg(cg_name: String, payload: Dictionary) -> void:
	for player: LobangPlayer in m.players:
		player.cancel_inputs()
		close_menu(player)
	cg = {"name": cg_name, "t": 0.0, "total": float(cg_len[cg_name]) + CG_BARS * 2.0}
	cg.merge(payload)
	cg_seen += 1
	cg_started.emit(cg)


func step_cg(delta: float) -> void:
	if cg.is_empty():
		return
	cg.t += delta
	if cg.t >= cg.total:
		_end_cg()


## The close-up is over: what it showed happens in the game.
func _end_cg() -> void:
	var done := cg
	cg = {}
	var owner: LobangPlayer = done.get("owner")
	match done.name:
		"mech":
			var victim: LobangPlayer = done.victim
			m._drop_inventory(victim, Vector2.ZERO, false, 0, true, owner)
			victim.knockback = Vector2.ZERO
			victim.position = _landing(owner, victim)
			victim.receive_bang(Vector2.ZERO, MECH_DAZE, true)
			ps[_i(victim)].face_down = MECH_DAZE
			owner.cooldown_left = CLAW_LAG
			m.shake = maxf(m.shake, 12.0)
		"remote":
			var victim: LobangPlayer = done.victim
			m._drop_inventory(victim, Vector2.ZERO, false, 0, true, owner)
			victim.reverse_left = REVERSE_TIME
			victim.cancel_inputs()
		"orbital":
			_start_strikes(owner)
	for player: LobangPlayer in m.players:
		player.sync_charge_after_pause()
	cg_ended.emit(done)


## Where the mech's victim comes down: MECH_THROW past the mech the way it faces, on open floor (not in a wall or a
## pit), else the nearest open spot round it.
func _landing(owner: LobangPlayer, victim: LobangPlayer) -> Vector2:
	var arena: LobangArena = m.arena
	var base: Vector2 = owner.position + owner.facing * MECH_THROW
	for ring in range(0, 8):
		for k in 8:
			var spot := base + Vector2.from_angle(k * TAU / 8.0) * ring * 20.0
			if arena.floor_rect.grow(-victim.body_radius - 4.0).has_point(spot) and not arena.pit_at(spot) and _open(spot, victim.body_radius):
				return spot
	return victim.position


func _open(spot: Vector2, radius: float) -> bool:
	for wall: Rect2 in m.arena.solid_rects():
		if wall.grow(radius + 2.0).has_point(spot):
			return false
	return true


# ---------------------------------------------------------------- bots

## Bots trade and use gear with simple rules: knock missiles out of the air, buy when behind or when the other one is
## loaded up, and fire gear when it would land.
func _bot_think(i: int, delta: float) -> void:
	var player: LobangPlayer = m.players[i]
	var st: Dictionary = ps[i]
	var rival: LobangPlayer = m.players[1 - i]
	if st.bot_release:
		st.bot_release = false
		player.bot_press(&"release")
	for missile in missiles:
		if missile.state == "fly" and missile.target == player and (missile.pos as Vector2).distance_to(player.position) <= MISSILE_RING + player.body_radius - 6.0:
			if not player.charging and player.cooldown_left == 0.0 and player.stun_left == 0.0 and not player.hold:
				player.bot_press(&"charge")
				st.bot_release = true
			break
	st.bot_t -= delta
	if st.bot_t > 0.0 or player.stun_left > 0.0 or not (st.cast as Dictionary).is_empty():
		return
	st.bot_t = 0.4
	var n := player.inventory.size()
	var me: int = m.scores[i]
	var them: int = m.scores[1 - i]
	var dist := player.position.distance_to(rival.position)
	if st.gear == "":
		if n == 0 or m.banks[i].contains_player(player):
			return
		var home_dist: float = player.position.distance_to(m.banks[i].area_rect().get_center())
		var behind := them > me
		var threat: bool = rival.inventory.size() >= 2 or them >= m.target_score - 1
		var chance := 0.0
		if behind or threat:
			chance = 0.35
		elif home_dist > 500.0:
			chance = 0.06
		if n >= 3:
			chance = maxf(chance, 0.2)  # a full load away from home: sometimes cash it in for the big item
		if randf() < chance:
			var tier := n if (n >= 3 or (threat and n >= 2)) else randi_range(1, n)
			start_cast(player, tier)
		return
	match st.gear:
		"jetpack":
			var mv: Vector2 = player.bot_move
			if mv.length() > 0.3:
				var ahead: Vector2 = player.position + mv.normalized() * 60.0
				if m.arena.pit_at(ahead) and not m.arena.pit_at(player.position):
					use_gear(player)
				elif not player.inventory.is_empty() and randf() < 0.08:
					use_gear(player)
		"missile":
			if st.cool <= 0.0 and m._clear_line(player.position, rival.position) or (st.cool <= 0.0 and randf() < 0.2):
				use_gear(player)
		"dome":
			if not rival.inventory.is_empty() and rival.position.distance_to(m.banks[1 - i].area_rect().get_center()) < 420.0:
				use_gear(player)
		"remote":
			if rival.inventory.size() >= 2 or (not rival.inventory.is_empty() and randf() < 0.1):
				use_gear(player)
		"bomb":
			var ahead := (rival.position - player.position).dot(player.facing)
			if dist < 190.0 and ahead > 40.0:
				use_gear(player)
		"magnet":
			var near := 0
			for loot: LobangLoot in m.resources.get_children():
				if loot.carrier == null and loot.stuck == LobangLoot.Stuck.NONE and loot.position.distance_to(player.position) < MAGNET_REACH:
					near += 1
			if near >= 1 or (not rival.inventory.is_empty() and dist < MAGNET_STEAL):
				use_gear(player)
		"orbital":
			use_gear(player)


# ---------------------------------------------------------------- graybox drawing

func _draw() -> void:
	if not active:
		return
	var font := ThemeDB.fallback_font
	for i in 2:
		var player: LobangPlayer = m.players[i]
		var st: Dictionary = ps[i]
		var at := player.position + Vector2(24, -40)
		if st.menu:
			var list: Array = gear_list(player)
			for k in 4:
				var label: String = "CANCEL" if k == 3 else "%s (%d)" % [NAMES[list[k]], k + 1]
				var col := Color("#ffcd53") if k == st.sel else (Color("#5b6678") if k < 3 and player.inventory.size() < k + 1 else Color("#f5f8ff"))
				draw_string(font, at + Vector2(0, k * 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
		var cast: Dictionary = st.cast
		if not cast.is_empty():
			draw_rect(Rect2(player.position + Vector2(-30, -52), Vector2(60, 6)), Color("#0b111a"))
			draw_rect(Rect2(player.position + Vector2(-30, -52), Vector2(60.0 * cast.t / cast.total, 6)), Color("#80edff"))
		if st.gear != "":
			draw_string(font, player.position + Vector2(-50, player.body_radius + 28), NAMES[st.gear], HORIZONTAL_ALIGNMENT_CENTER, 100, 10, Color("#ffcd53"))
	for missile in missiles:
		draw_circle(missile.pos, 5.0, Color("#f5f8ff") if missile.state == "fly" else Color("#5b6678"))
	for bolt in bolts:
		draw_circle(bolt.pos, 4.0, Color("#b07bff"))
	for bomb in bombs:
		draw_circle(bomb_pos(bomb), 7.0, Color("#ff635e"))
	for strike in strikes:
		if (strike.at as Vector2) != Vector2.INF:
			draw_circle(strike.at, STRIKE_RADIUS, Color("#ff5a4f", 0.25 if strike.t < 0.0 else 0.6))
	for b in 2:
		if domes[b] > 0.0:
			draw_rect(m.banks[b].area_rect(), Color("#80edff", 0.3))
