class_name LobangPlayer
extends CharacterBody2D

## Hold BANG to charge, then release to lunge in the aimed direction. The BANG is a straight strip (user 12-09, it
## replaces the fan): from where the lunge started to radius_at(power) past where it stopped, bang_width wide.
## Charging slows you down; how far the lunge goes is lunge_distance().

signal detonated(player: LobangPlayer, power: float, overcharged: bool, perfect: bool, facing: Vector2)
## The heavy character's lunge ran into a brick wall or crate (match breaks it).
signal rammed(player: LobangPlayer, wall: LobangWall)
## The heavy character's lunge ran into the other player (match knocks them away and shakes their gold loose).
signal rammed_player(player: LobangPlayer, other: LobangPlayer)
## The shield item took a hit for this player (and is used up).
signal shield_blocked(player: LobangPlayer)
## A BANG tap next to a stuck part (user 12-11): released within mash_tap, so no BANG; the match pulls at `part`.
signal mashed(player: LobangPlayer, part: Node)
## The item key was pressed (user 12-11: R / 2 / right click = use an item or call the shop). The shop listens
## (gameplay/shop.gd, SHOP mode only).
signal item_key(player: LobangPlayer)
## Knocked into a wall (user 12-12): flying at slam_speed or more into something solid. The match breaks a breakable
## wall and stuns the one who hit it; the art squashes them against it.
signal slammed(player: LobangPlayer, collider: Object, point: Vector2, normal: Vector2, speed: float)

@export_range(1, 2) var player_number := 1
@export var team_color := Color("#61bfff")

@export_group("Movement")
@export var move_speed := 215.0
@export var carry_speed := 142.0
@export var carry_factor := 0.8
@export var knockback_deceleration := 1050.0
@export var strip_boost := 1.5

@export_group("BANG")
## The BANG's reach on top of the dash: tip_min for a tap, growing to tip_max at full (radius_at()).
## dash_to_end on (user 12-09, hit lab): the lunge carries you all the way, dash + reach, and the strip runs from
## where the lunge started to one body radius past where it stopped. Off: the lunge is only the dash and the strip
## reaches tip past where it stopped. The strip is as wide as the character's bang_width (characters.gd).
@export var dash_to_end := true
@export var tip_min := 50.0
@export var tip_max := 130.0
## Sideways part of the push: the target flies along the strip, plus this much away from its middle line.
@export var side_push := 0.3
## Charge timings for a 1.5 s full charge (Balanced). Each character stretches all of them by its charge_time / 1.5,
## like the hit lab does: base_overcharge_time below. The PERFECT window is not stretched (perfect_length).
@export var base_charge_time := 1.5
@export var base_overcharge_time := 2.0
@export var medium_power := 0.28
@export var min_knockback := 250.0
@export var max_knockback := 650.0
@export var full_charge_speed_scale := 0.35
@export var cooldown_duration := 1.2
@export var hit_stun_duration := 0.35
@export var self_stun_duration := 0.75
## PERFECT is the last stretch before full charge. User 12-11: 0.3 s long for every character (it was 0.1 s,
## stretched per character), not stretched, and it runs right up to full: the moment it ends the charge counts as
## full (no medium gap any more). ZIP 0.9-1.2 s, PUFF 1.2-1.5 s, robot 1.6-1.9 s.
@export var perfect_length := 0.3

@export_group("Lunge")
## Every BANG lunges at least this far. Charging adds the rest up to the character's dash_full, growing with the
## square of the charge (lunge_distance()).
@export var lunge_base := 30.0
@export var lunge_duration := 0.14
## Heavy only (user 12-08: the big one gets more out of ramming). Starting numbers.
## Smashing through a brick wall or crate adds this much to the lunge, then a short speed boost.
@export var ram_push := 56.0
@export var ram_boost := 0.6
## Lunging into the other player: they fly this hard along the lunge, are stunned this long and drop their gold.
@export var ram_knock := 520.0
@export var ram_stun := 0.4

@export_group("Items")
## Starting numbers (user 12-08: crates drop the four items). SHOES and MAGNET are weak, FULL and SHIELD strong.
@export var shoes_time := 6.0
## Same as the boost after a hit (1.35); the two don't stack.
@export var shoes_speed := 1.35
@export var magnet_time := 5.0
@export var magnet_radius := 150.0
@export var shield_time := 10.0

var kind: int = LobangCharacters.Kind.BALANCED
var body_radius := 14.0
var knock_distance := 1.0
var wall_layers := 1
## Thick-wall layers a full / PERFECT BANG removes (LobangCharacters).
var wall_full_layers := 2
var wall_perfect_layers := 2
var rams := false
var hit_force := 1.0
var hit_reward := 1.0
var light_hit_drop := 0
## Per character (characters.gd), stretched timings included. See the BANG group above.
var full_charge_time := 1.5
var overcharge_time := 2.0
var perfect_start := 1.2
var perfect_window := 0.3
var dash_full := 150.0
var bang_width := 56.0
## Where the current (or last) lunge started, and how far it was meant to go: the BANG strip runs from there to the
## planned end (plus strip_reach), even if a wall or hatch stopped the lunge short (walls still block the hit).
var lunge_from := Vector2.ZERO
var lunge_planned := 0.0
var strip_dir := Vector2.ZERO
## Set by the match (arena.pit_at). A lunge stops at a pit's edge instead of carrying you in.
var pit_check: Callable
## Set by the match: the stuck part this player would pull at with a tap right now, or null.
var mash_target: Callable
## A BANG released within this many seconds next to a stuck part pulls at it instead (no lunge, no cooldown).
@export var mash_tap := 0.15
## Taps it takes this character to pull a part out of the ground (characters.gd).
var mash_needed := 8
## Set by the match. Players don't collide through physics (the match keeps them apart), so a ram checks distance.
var other_player: LobangPlayer

var inventory: Array[Area2D] = []
var facing := Vector2.RIGHT
var boost_left := 0.0
var charging := false
var charge_time := 0.0
var cooldown_left := 0.0
var stun_left := 0.0
var knockback := Vector2.ZERO
## Who sent them flying last (for the walls they smash on the way), and a short lock so one slam counts once.
var knocked_by: LobangPlayer
var slam_lock := 0.0
@export var slam_speed := 330.0
var lunge_left := 0.0
var lunge_velocity := Vector2.ZERO
var _rammed_someone := false
## Items in effect. full_ready: the next BANG press fires a full BANG at once (kept until used).
var shoes_left := 0.0
## Hot lava underfoot slows you (set every frame by the hazards; 1 = normal).
var floor_slow := 1.0
var magnet_left := 0.0
var shield_left := 0.0
var full_ready := false

var _queued_shot := {}
## 12-11 (user: "you can't press to get the charge ready during the cooldown"): BANG pressed while it can't start yet
## (cooldown, stunned, mid-lunge) and still held: the charge starts the moment it can.
var _charge_held := false
var _bang_action: StringName
var _move_actions: Array[StringName] = []
var _actions: Array[Dictionary] = []
## User 12-11: no more cancelling a BANG; this key is for items and the shop now.
var _item_action: StringName
var mouse_controls := false
var _was_perfect := false
var _perfect_sound: AudioStreamPlayer
## How many times the PERFECT cue has played (for tests).
var perfect_cues := 0
## Bot control. While is_bot is on, the keyboard is ignored: bot_move is the stick
## (like Input.get_vector, length up to 1) and bot_press() stands in for the BANG key.
var is_bot := false
var bot_move := Vector2.ZERO

## Set by the shop (gameplay/shop.gd, SHOP mode). hold: the shop menu is open or a trade is under way, so the player
## stands still and BANG does nothing. flying: the jetpack carries them over lava pits (no fall, no lava slow, lunges
## cross pits). speed_scale: the mech is slow. reverse_left: the REMOTE turned their controls round. hurt_left: a
## homing missile hit them, they limp at hurt_speed. bang_override: while set, pressing BANG calls it instead of
## charging (the mech's claw). absorb: while set, try_block() asks it first (the mech takes hits on its armour).
## hop_left / hop_velocity / hop_time: a jetpack hop under way (the shop sets them; the player moves at hop_velocity
## instead of walking until hop_left runs out, flying over lava).
var hold := false
var flying := false
var hop_left := 0.0
var hop_time := 0.0
var hop_velocity := Vector2.ZERO
var speed_scale := 1.0
var reverse_left := 0.0
var hurt_left := 0.0
var hurt_speed := 0.5
var bang_override := Callable()
var absorb := Callable()


func _ready() -> void:
	var prefix := "p%d_" % player_number
	_bang_action = StringName(prefix + "bang")
	_item_action = StringName(prefix + "item")
	for suffix in ["left", "right", "up", "down"]:
		_move_actions.append(StringName(prefix + suffix))
	_perfect_sound = AudioStreamPlayer.new()
	_perfect_sound.stream = _make_ding()
	_perfect_sound.volume_db = -4.0
	add_child(_perfect_sound)
	apply_kind(kind)


## Placeholder cue for entering the PERFECT zone, generated in code (no sound files in the graybox).
static func _make_ding() -> AudioStreamWAV:
	var rate := 22050
	var length := int(rate * 0.14)
	var data := PackedByteArray()
	data.resize(length * 2)
	for i in range(length):
		var t := float(i) / rate
		var v := (sin(TAU * 1568.0 * t) * 0.55 + sin(TAU * 2349.0 * t) * 0.3) * exp(-t * 26.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func apply_kind(new_kind: int) -> void:
	kind = new_kind
	var data: Dictionary = LobangCharacters.DATA[kind]
	body_radius = data.radius
	move_speed = data.move_speed
	carry_speed = data.carry_speed
	carry_factor = data.carry_factor
	knock_distance = data.knock_distance
	wall_layers = data.wall_layers
	wall_full_layers = data.get("wall_full_layers", wall_layers * 2)
	wall_perfect_layers = data.get("wall_perfect_layers", wall_full_layers)
	rams = data.get("rams", false)
	hit_force = data.get("hit_force", 1.0)
	hit_reward = data.get("hit_reward", 1.0)
	light_hit_drop = data.get("light_hit_drop", 0)
	full_charge_time = data.get("charge_time", base_charge_time)
	var stretch := full_charge_time / base_charge_time
	overcharge_time = base_overcharge_time * stretch
	perfect_window = perfect_length
	perfect_start = full_charge_time - perfect_length
	dash_full = data.get("dash_full", 150.0)
	bang_width = data.get("bang_width", 56.0)
	mash_needed = data.get("mash_needed", 8)
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	$CollisionShape2D.shape = circle
	queue_redraw()


func record_input(event: InputEvent) -> void:
	if is_bot:
		return
	var bang_action := &"mouse_bang" if mouse_controls else _bang_action
	var aim := Vector2.INF
	if mouse_controls and event is InputEventMouseButton:
		aim = get_canvas_transform().affine_inverse() * event.position
	if event.is_action_pressed(bang_action):
		bot_press(&"charge", aim)
	elif event.is_action_released(bang_action):
		bot_press(&"release", aim)
	elif event.is_action_pressed(&"mouse_item" if mouse_controls else _item_action):
		item_key.emit(self)


## The action this player mashes in a struggle (user 12-10): their BANG key, or the left mouse button.
func bang_action() -> StringName:
	return &"mouse_bang" if mouse_controls else _bang_action


## Drops a charge and any queued presses (a struggle starts, or a pause).
func cancel_inputs() -> void:
	interrupt_charge()
	_actions.clear()
	_charge_held = false


## The BANG this player is dashing out right now ({power, perfect, facing}), or empty.
func dashing_shot() -> Dictionary:
	return {} if lunge_left <= 0.0 or _queued_shot.is_empty() else _queued_shot


## Stops a lunge where it is; its BANG never goes off (a struggle takes over).
func cancel_lunge() -> void:
	lunge_left = 0.0
	_queued_shot = {}


## A BANG released while paused should not fire or stay charged on resume.
func sync_charge_after_pause() -> void:
	var bang_action := &"mouse_bang" if mouse_controls else _bang_action
	if not is_bot and not Input.is_action_pressed(bang_action):
		_actions.clear()
		interrupt_charge()
		_charge_held = false


## Queue a BANG input. Mouse presses/releases can include their aim at the time of the click.
func bot_press(action: StringName, aim := Vector2.INF) -> void:
	if action in [&"charge", &"release"]:
		_actions.append({"action": action, "aim": aim})


func reset_at(spawn_position: Vector2) -> void:
	position = spawn_position
	lunge_from = spawn_position
	lunge_planned = 0.0
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	inventory.clear()
	facing = Vector2.RIGHT if player_number == 1 else Vector2.LEFT
	boost_left = 0.0
	charging = false
	charge_time = 0.0
	cooldown_left = 0.0
	stun_left = 0.0
	lunge_left = 0.0
	_queued_shot = {}
	_actions.clear()
	_charge_held = false
	_was_perfect = false
	hold = false
	hop_left = 0.0
	flying = false
	reverse_left = 0.0
	hurt_left = 0.0
	shoes_left = 0.0
	floor_slow = 1.0
	magnet_left = 0.0
	shield_left = 0.0
	full_ready = false
	queue_redraw()


## How many layers of a thick wall one BANG of this power removes: a tap or medium one wall_layers, a full one
## wall_full_layers, a PERFECT wall_perfect_layers.
func wall_damage(power: float, perfect: bool) -> int:
	if perfect:
		return wall_perfect_layers
	return wall_full_layers if power >= 1.0 else wall_layers


## Picking up an item (LobangItem.Kind). Taking one you already have starts its time again.
func take_item(item_kind: int) -> void:
	match item_kind:
		LobangItem.Kind.SHOES:
			shoes_left = shoes_time
		LobangItem.Kind.MAGNET:
			magnet_left = magnet_time
		LobangItem.Kind.SHIELD:
			shield_left = shield_time
		LobangItem.Kind.FULL:
			full_ready = true
	queue_redraw()


## A hit is coming. With a shield up, it is used up and the hit does nothing: returns true. hit (optional) says what
## is coming, for the mech's armour: {power, perfect, from (where it came from), edge (only the edge band)}.
func try_block(hit := {}) -> bool:
	if absorb.is_valid():
		return absorb.call(self, hit)
	if shield_left <= 0.0:
		return false
	shield_left = 0.0
	shield_blocked.emit(self)
	queue_redraw()
	return true


func charge_fraction() -> float:
	return clampf(charge_time / maxf(full_charge_time, 0.01), 0.0, 1.0)


func in_perfect(t: float = -1.0) -> bool:
	if t < 0.0:
		t = charge_time
	return t >= perfect_start and t < perfect_start + perfect_window


## How far the BANG strip reaches past the point where the lunge stops (the name is from the old round blast;
## bots and the art skin still call it).
func radius_at(power: float) -> float:
	return lerpf(tip_min, tip_max, clampf(power, 0.0, 1.0))


## lunge_base, plus the rest of dash_full growing with the square of the charge, plus the reach (dash_to_end).
## Capped at full charge, so holding a full charge longer does not grow the lunge.
func lunge_distance(held: float) -> float:
	var power := clampf(held / maxf(full_charge_time, 0.01), 0.0, 1.0)
	var dash := lunge_base + maxf(dash_full - lunge_base, 0.0) * power * power
	return dash + (radius_at(power) if dash_to_end else 0.0)


## How far the strip runs past the point where the lunge stops. With dash_to_end, one body radius (plus a pixel so
## someone you ran into always counts).
func strip_reach(power: float) -> float:
	return body_radius + 1.0 if dash_to_end else radius_at(power)


## True when a BANG released now, straight ahead, would reach a body at `target` sideways (bots use it to aim).
func lined_up(target: Vector2, target_radius: float) -> bool:
	var local := target - position
	return local.dot(facing) > 0.0 and absf(local.dot(facing.orthogonal())) <= bang_width * 0.5 + target_radius * 0.7


func current_speed() -> float:
	if inventory.is_empty():
		return move_speed
	return carry_speed * pow(carry_factor, inventory.size() - 1)


var remote_input := false
var remote_move := Vector2.ZERO
var remote_aim := Vector2.INF
var replica_gold := -1


func keyboard_move() -> Vector2:
	return Input.get_vector(_move_actions[0], _move_actions[1], _move_actions[2], _move_actions[3])


func _face_aim(target: Vector2) -> void:
	var direction := global_position.direction_to(target)
	if direction.is_finite() and direction != Vector2.ZERO:
		facing = direction


func _start_charge(aim: Vector2) -> void:
	_charge_held = false
	if aim.is_finite():
		_face_aim(aim)
	if full_ready:
		_release_full()
	else:
		charging = true
		charge_time = 0.0


func step(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)
	stun_left = maxf(0.0, stun_left - delta)
	boost_left = maxf(0.0, boost_left - delta)
	shoes_left = maxf(0.0, shoes_left - delta)
	magnet_left = maxf(0.0, magnet_left - delta)
	shield_left = maxf(0.0, shield_left - delta)
	reverse_left = maxf(0.0, reverse_left - delta)
	hurt_left = maxf(0.0, hurt_left - delta)
	var movement := bot_move.limit_length(1.0) if is_bot else keyboard_move()
	var aim := Vector2.INF
	if remote_input:
		movement = remote_move
		aim = remote_aim
	elif mouse_controls and not is_bot:
		aim = get_global_mouse_position()
	if reverse_left > 0.0:
		movement = -movement
	if hold:
		movement = Vector2.ZERO
		_actions.clear()
		_charge_held = false
		if charging:
			interrupt_charge()
	if stun_left == 0.0 and lunge_left == 0.0 and not hold:
		if aim.is_finite():
			_face_aim(aim)
		elif movement != Vector2.ZERO:
			facing = movement.normalized()

	for command in _actions:
		match command.action:
			&"charge":
				if bang_override.is_valid():
					if cooldown_left == 0.0 and stun_left == 0.0 and lunge_left == 0.0:
						if command.aim.is_finite():
							_face_aim(command.aim)
						bang_override.call(self)
				elif cooldown_left == 0.0 and stun_left == 0.0 and lunge_left == 0.0:
					_start_charge(command.aim)
				else:
					_charge_held = true
			&"release":
				_charge_held = false
				if charging:
					var part: Node = mash_target.call(self) if charge_time < mash_tap and stun_left == 0.0 and mash_target.is_valid() else null
					if part != null:
						interrupt_charge()
						mashed.emit(self, part)
					elif stun_left == 0.0:
						if command.aim.is_finite():
							_face_aim(command.aim)
						_release()
					else:
						interrupt_charge()
	_actions.clear()
	if _charge_held and not charging and cooldown_left == 0.0 and stun_left == 0.0 and lunge_left == 0.0 and not bang_override.is_valid():
		_start_charge(Vector2.INF)

	if charging:
		charge_time += delta
		if charge_time >= overcharge_time:
			_misfire()
	var now_perfect := charging and in_perfect()
	if now_perfect and not _was_perfect:
		perfect_cues += 1
		_perfect_sound.play()
	_was_perfect = now_perfect

	var speed := current_speed()
	if charging:
		speed *= lerpf(1.0, full_charge_speed_scale, charge_fraction())
	# The boost after a hit and the SHOES item don't stack: the bigger one counts.
	speed *= maxf(1.35 if boost_left > 0.0 else 1.0, shoes_speed if shoes_left > 0.0 else 1.0)
	if strip_dir != Vector2.ZERO and movement != Vector2.ZERO and movement.normalized().dot(strip_dir) > 0.5:
		speed *= strip_boost
	speed *= 1.0 if flying else floor_slow
	speed *= speed_scale * (hurt_speed if hurt_left > 0.0 else 1.0)
	velocity = knockback
	var lunging := lunge_left > 0.0
	if lunging:
		# The last frame only moves for the time left, so the lunge goes exactly lunge_distance (it used to go ~7%
		# further; fixed 12-09 together with the hit lab).
		var share := minf(lunge_left, delta) / maxf(delta, 0.0001)
		lunge_left = maxf(0.0, lunge_left - delta)
		# The lunge can't take you over or into a pit: it ends at the edge and the blast goes off there.
		if pit_check.is_valid() and not flying and not pit_check.call(position) and pit_check.call(position + (velocity + lunge_velocity * share) * delta):
			lunge_left = 0.0
		else:
			velocity += lunge_velocity * share
	elif hop_left > 0.0:
		hop_left = maxf(0.0, hop_left - delta)
		velocity += hop_velocity
	elif stun_left == 0.0:
		velocity += movement * speed
	move_and_slide()
	if lunging and rams:
		_ram()
	slam_lock = maxf(0.0, slam_lock - delta)
	if slam_lock == 0.0 and not lunging and knockback.length() >= slam_speed:
		for k in get_slide_collision_count():
			var hit := get_slide_collision(k)
			var into := -knockback.dot(hit.get_normal())
			if into >= slam_speed and not (hit.get_collider() is LobangPlayer):
				slam_lock = 0.3
				slammed.emit(self, hit.get_collider(), hit.get_position(), hit.get_normal(), into)
				break
	knockback = knockback.move_toward(Vector2.ZERO, knockback_deceleration * delta)
	if lunging and lunge_left == 0.0 and not _queued_shot.is_empty():
		var shot := _queued_shot
		_queued_shot = {}
		detonated.emit(self, shot.power, false, shot.perfect, shot.facing)
	queue_redraw()


## The lunge reached the other player (user 12-11): stop right here and let the BANG go off now.
func end_lunge() -> void:
	if lunge_left <= 0.0 or _queued_shot.is_empty():
		return
	lunge_left = 0.0
	var shot := _queued_shot
	_queued_shot = {}
	detonated.emit(self, shot.power, false, shot.perfect, shot.facing)


## Heavy: a lunge into a brick wall or crate smashes it and keeps going a little further, with a speed boost.
## A lunge into the other player knocks them away (once per lunge).
func _ram() -> void:
	if other_player != null and not _rammed_someone and position.distance_to(other_player.position) <= body_radius + other_player.body_radius + 1.0:
		_rammed_someone = true
		rammed_player.emit(self, other_player)
	for index in range(get_slide_collision_count()):
		var collider := get_slide_collision(index).get_collider()
		var wall := collider as LobangWall
		if wall == null or not wall.alive:
			continue
		if wall.kind != LobangWall.Kind.BRICK and wall.kind != LobangWall.Kind.CRATE:
			continue
		rammed.emit(self, wall)
		if not wall.alive:
			lunge_left += ram_push / maxf(lunge_velocity.length(), 1.0)
			boost_left = maxf(boost_left, ram_boost)


func interrupt_charge() -> void:
	charging = false
	charge_time = 0.0


func receive_bang(impulse: Vector2, stun: float, interrupt: bool) -> void:
	if interrupt:
		interrupt_charge()
		_actions.clear()
	if stun > 0.0:
		stun_left = maxf(stun_left, stun)
		if lunge_left > 0.0:
			# A stun cuts the lunge short and the blast never comes out.
			lunge_left = 0.0
			_queued_shot = {}
	# knock_distance scales the slide distance; distance grows with the square of the impulse.
	knockback += impulse * sqrt(knock_distance)


func tier_name() -> String:
	if charge_time >= overcharge_time * 0.9:
		return "!!"
	if charge_time >= full_charge_time:
		return "FULL"
	if in_perfect():
		return "PERFECT"
	if charge_fraction() >= medium_power:
		return "MID"
	return "TAP"


func _release() -> void:
	var power := charge_fraction()
	var perfect := in_perfect()
	var distance := lunge_distance(charge_time)
	_queued_shot = {"power": power, "perfect": perfect, "facing": facing}
	interrupt_charge()
	cooldown_left = cooldown_duration * (0.65 if perfect else 1.0)
	lunge_from = position
	lunge_planned = distance
	lunge_left = lunge_duration
	lunge_velocity = facing * distance / lunge_duration
	_rammed_someone = false


## FULL item: the press itself fires a full BANG (no charging, so the lunge skips the dash part: lunge_base plus
## the full reach with dash_to_end, otherwise lunge_base only).
func _release_full() -> void:
	full_ready = false
	_queued_shot = {"power": 1.0, "perfect": false, "facing": facing}
	cooldown_left = cooldown_duration
	lunge_from = position
	lunge_planned = lunge_base + (radius_at(1.0) if dash_to_end else 0.0)
	lunge_left = lunge_duration
	lunge_velocity = facing * lunge_planned / lunge_duration
	_rammed_someone = false


func _misfire() -> void:
	interrupt_charge()
	lunge_from = position
	lunge_planned = 0.0
	cooldown_left = cooldown_duration
	stun_left = self_stun_duration
	detonated.emit(self, 1.0, true, false, facing)


## Show the strip the BANG would hit if released now, drawn as an arrow (user 12-09, same as the hit lab): the
## shaft is bang_width wide, the head 1.6 x that, and its point is the far end of the strip. The hit itself is still
## the plain strip. The small chevron marks where the lunge stops.
func draw_bang_preview(canvas: CanvasItem, center: Vector2, draw_scale: float) -> void:
	var dash := lunge_distance(charge_time) * draw_scale
	var length := dash + strip_reach(charge_fraction()) * draw_scale
	var width := bang_width * draw_scale
	var head := minf(0.75 * width, length * 0.45)
	var side := facing.orthogonal()
	var neck := center + facing * (length - head)
	var tip := center + facing * length
	var arrow := PackedVector2Array([
		center + side * width * 0.5, neck + side * width * 0.5, neck + side * width * 0.8, tip,
		neck - side * width * 0.8, neck - side * width * 0.5, center - side * width * 0.5])
	var accent := team_color.lightened(0.25)
	canvas.draw_colored_polygon(arrow, Color(team_color, 0.26))
	var outline := arrow.duplicate()
	outline.append(arrow[0])
	canvas.draw_polyline(outline, Color("#101722", 0.85), 5.0 * draw_scale, true)
	for index in range(outline.size() - 1):
		canvas.draw_dashed_line(outline[index], outline[index + 1], accent, 2.5 * draw_scale, 9.0 * draw_scale, true, true)
	var stop := center + facing * dash
	var mark := 7.0 * draw_scale
	canvas.draw_polyline(PackedVector2Array([stop - facing * mark + side * mark, stop, stop - facing * mark - side * mark]), accent, 2.5 * draw_scale, true)


func draw_facing_arrow(canvas: CanvasItem, center: Vector2, draw_scale: float) -> void:
	var start := center + facing * (body_radius + 8.0) * draw_scale
	var tip := center + facing * (body_radius + 25.0) * draw_scale
	var neck := tip - facing * 10.0 * draw_scale
	var wing := facing.orthogonal() * 6.0 * draw_scale
	var head := PackedVector2Array([tip, neck + wing, neck - wing])
	var accent := team_color.lightened(0.25)
	var outline := Color("#101722")
	canvas.draw_line(start, neck, outline, 7.0 * draw_scale, true)
	canvas.draw_polyline(PackedVector2Array([tip, neck + wing, neck - wing, tip]), outline, 4.0 * draw_scale, true)
	canvas.draw_line(start, neck, accent, 4.0 * draw_scale, true)
	canvas.draw_colored_polygon(head, accent)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var r := body_radius
	if charging:
		draw_bang_preview(self, Vector2.ZERO, 1.0)

	draw_circle(Vector2(0, 4), r, Color("#0b111a"))
	draw_circle(Vector2.ZERO, r, team_color.lightened(0.45) if stun_left > 0 else team_color)
	draw_circle(Vector2.ZERO, r - 2, team_color.darkened(0.4), false, 2, true)
	var letter: String = (LobangCharacters.DATA[kind].name as String).left(1)
	var font_size := 11 if r < 12 else 14
	draw_string(font, Vector2(-r, font_size * 0.35), letter, HORIZONTAL_ALIGNMENT_CENTER, r * 2, font_size, Color("#101722"))
	draw_facing_arrow(self, Vector2.ZERO, 1.0)
	if charging:
		_draw_charge_bar(font, Vector2(0, -r - 18))
	var top := -r - (46 if charging else 18)
	var gold_count := inventory.size() if replica_gold < 0 else replica_gold
	for index in range(gold_count):
		LobangLoot.draw_wreck(self, Vector2(-8 * gold_count + index * 16 + 6.5, top - 6.5), 0.6)
	if stun_left > 0:
		draw_string(font, Vector2(-6, -r - 4), "✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#fff0a6"))
	_draw_items(font, r)


# Items in effect: a ring for the shield, and a short tag under the body for each (with seconds left).
func _draw_items(font: Font, r: float) -> void:
	if shield_left > 0.0:
		draw_circle(Vector2.ZERO, r + 6, Color("#ffcd53", 0.6 + 0.4 * sin(shield_left * 8.0)), false, 2, true)
	if magnet_left > 0.0:
		draw_circle(Vector2.ZERO, magnet_radius, Color("#b9c2cc", 0.18), false, 1, true)
	var tags: Array[String] = []
	if shoes_left > 0.0:
		tags.append("SPD %d" % ceili(shoes_left))
	if magnet_left > 0.0:
		tags.append("MAG %d" % ceili(magnet_left))
	if full_ready:
		tags.append("FULL")
	if shield_left > 0.0:
		tags.append("SHLD %d" % ceili(shield_left))
	if not tags.is_empty():
		draw_string(font, Vector2(-60, r + 16), "  ".join(tags), HORIZONTAL_ALIGNMENT_CENTER, 120, 10, Color("#f5f8ff"))


# Charge bar split by seconds into the BANG tiers: tap, medium (with the PERFECT zone inside it), full, overcharge warning.
# The PERFECT zone is always lit (cyan, taller than the bar, white edges), so you can see where to let go.
func _draw_charge_bar(font: Font, center: Vector2) -> void:
	var width := 104.0
	var height := 8.0
	var origin := center - Vector2(width * 0.5, height * 0.5)
	var px_per_s := width / overcharge_time
	var medium_start := medium_power * full_charge_time
	var warn_start := overcharge_time * 0.9
	var segments := [
		[0.0, medium_start, Color("#7d8ea3")],
		[medium_start, full_charge_time, Color("#c9d3df")],
		[full_charge_time, warn_start, Color("#ffd45d")],
		[warn_start, overcharge_time, Color("#ff635e")],
	]
	draw_rect(Rect2(origin - Vector2(1, 1), Vector2(width + 2, height + 2)), Color("#0b111a"))
	for seg in segments:
		var start: float = seg[0]
		var end: float = seg[1]
		var color: Color = seg[2]
		draw_rect(Rect2(origin + Vector2(start * px_per_s, 0), Vector2((end - start) * px_per_s, height)), Color(color, 0.25))
		var filled := clampf(charge_time, start, end) - start
		if filled > 0.0:
			draw_rect(Rect2(origin + Vector2(start * px_per_s, 0), Vector2(filled * px_per_s, height)), color)
	# PERFECT zone: always bright, sticks out above and below the bar.
	var perfect_rect := Rect2(origin + Vector2(perfect_start * px_per_s, -4), Vector2(perfect_window * px_per_s, height + 8))
	var inside := charging and in_perfect()
	if inside:
		draw_rect(perfect_rect.grow(3), Color("#80edff", 0.45))
	draw_rect(perfect_rect.grow(1), Color("#f5f8ff"))
	draw_rect(perfect_rect, Color("#80edff"))
	# Where you are now (dark inside the PERFECT zone so the cyan still shows).
	var now_x := clampf(charge_time, 0.0, overcharge_time) * px_per_s
	draw_line(origin + Vector2(now_x, -3), origin + Vector2(now_x, height + 3), Color("#0b111a") if inside else Color("#ffffff"), 2)
	for mark in [medium_start, full_charge_time]:
		draw_line(origin + Vector2(mark * px_per_s, 0), origin + Vector2(mark * px_per_s, height), Color("#0b111a"), 1)
	var tier := tier_name()
	var tier_color := Color("#80edff") if tier == "PERFECT" else (Color("#ff635e") if tier == "!!" else Color("#f5f8ff"))
	draw_string(font, origin + Vector2(0, -7), tier, HORIZONTAL_ALIGNMENT_CENTER, width, 12, tier_color)
