class_name LobangArtSkin
extends Node2D

## Art version (user 12-08: "make a version from the art"). The graybox still runs the whole game underneath; this
## node hides the graybox drawing and paints the art thread's pixel art in its place. No gameplay code is changed.
## One art pixel = 2 world pixels (the art thread's sheets and map concept are drawn at half the game's coordinates).
## Pieces the art thread has not drawn yet (items, the old map's gate and switch) get simple pixel stand-ins.

const Cement := preload("res://art/art_cement.gd")
const Walls := preload("res://art/art_walls.gd")
const SpaceCast := preload("res://art/art_cast.gd")
const Lava := preload("res://art/art_lava.gd")
const Aim := preload("res://art/art_aim.gd")
const Planet := preload("res://art/art_planet.gd")
const IMG := "res://art/img/"
const SND := "res://art/snd/"
const M := 12

const K := Color("#0b111a")
const COL := {
	"bg": Color("#0b1019"), "floor": Color("#151e2b"), "floor2": Color("#17202d"), "dot": Color("#1b2534"),
	"w": Color("#f5f8ff"), "s": Color("#8b9bb0"), "u": Color("#80edff"), "h": Color("#ffd45d"), "Y": Color("#ffe48a"),
	"G": Color("#ffcd53"), "O": Color("#c98a2b"), "Q": Color("#4a2e0c"), "W": Color("#fffbe0"),
	"r": Color("#e0483f"), "R": Color("#ff7a6e"), "x": Color("#8a2a22"), "c": Color("#b39a7c"), "Cc": Color("#8a7259"), "n": Color("#55463a"),
	"sTop": Color("#8aa0b8"), "sMain": Color("#54697e"), "sFront": Color("#33445a"), "sSeam": Color("#475b70"), "rivet": Color("#c9d6e4"),
	"pitIn": Color("#04060a"), "pitRim": Color("#3d4f66"),
}
## Readability redo (12-09): steel goes a clear cold blue and crates a saturated wood, so the walls you can break
## (warm) and the ones you can't (cold) part at a glance. Used when Cement.look >= 1.
const STEEL_A := {"sTop": Color("#9fd0f5"), "sMain": Color("#4a6e94"), "sFront": Color("#2a4262"), "sSeam": Color("#3b5c80"), "rivet": Color("#f0f8ff")}
const CRATE_A := {"c": Color("#b8763f"), "Cc": Color("#8a4f26"), "top": Color("#e8a868"), "n": Color("#4a2a14")}
const LOW_A := {"rail": Color("#d9e2ec"), "rail2": Color("#8d9eb2"), "post": Color("#7c8ea4")}
const TEAMS := [
	{"L": Color("#bfe6ff"), "M": Color("#61bfff"), "D": Color("#2f7bc0"), "E": Color("#1b4a7a")},
	{"L": Color("#ffd6b8"), "M": Color("#ff9759"), "D": Color("#c75a2a"), "E": Color("#7a3415")},
]
const GOLD := ["..QQQQ..", ".QWYYGQ.", "QWYYGGOQ", "QYYGGGOQ", "QYGGGGOQ", "QGGGGOOQ", ".QGOOOQ.", "..QQQQ.."]
const GOLD_SMALL := [".QQQQ.", "QWYGOQ", "QYGGOQ", "QGGOOQ", ".QQQQ."]
## 3x5 pixel font (the art thread's, plus the letters and digits it was missing).
const FONT := {
	"A": ".#. #.# ### #.# #.#", "B": "##. #.# ##. #.# ##.", "C": ".## #.. #.. #.. .##", "D": "##. #.# #.# #.# ##.",
	"E": "### #.. ##. #.. ###", "F": "### #.. ##. #.. #..", "G": ".## #.. #.# #.# .##", "H": "#.# #.# ### #.# #.#",
	"I": "### .#. .#. .#. ###", "J": "..# ..# ..# #.# .#.", "K": "#.# #.# ##. #.# #.#", "L": "#.. #.. #.. #.. ###",
	"M": "#.# ### ### #.# #.#", "N": "##. #.# #.# #.# #.#", "O": ".#. #.# #.# #.# .#.", "P": "##. #.# ##. #.. #..",
	"Q": ".#. #.# #.# ##. .##", "R": "##. #.# ##. #.# #.#", "S": ".## #.. .#. ..# ##.", "T": "### .#. .#. .#. .#.",
	"U": "#.# #.# #.# #.# ###", "V": "#.# #.# #.# #.# .#.", "W": "#.# #.# ### ### #.#", "X": "#.# #.# .#. #.# #.#",
	"Y": "#.# #.# .#. .#. .#.", "Z": "### ..# .#. #.. ###", " ": "... ... ... ... ...", "!": ".#. .#. .#. ... .#.",
	"0": "### #.# #.# #.# ###", "1": ".#. ##. .#. .#. ###", "2": "##. ..# .#. #.. ###", "3": "##. ..# .#. ..# ##.",
	"4": "#.# #.# ### ..# ..#", "5": "### #.. ##. ..# ##.", "6": ".## #.. ### #.# ###", "7": "### ..# .#. .#. .#.",
	"8": "### #.# ### #.# ###", "9": "### #.# ### ..# ##.",
}
const SPRITE := {LobangCharacters.Kind.AGILE: "agile", LobangCharacters.Kind.BALANCED: "mid", LobangCharacters.Kind.HEAVY: "heavyA"}
## Row of the sprite that sits on the player's centre, and the shadow half-width (art pixels).
const CENTER_ROW := {"agile": 22, "mid": 20, "heavyA": 19}
const SHADOW := {"agile": 5, "mid": 7, "heavyA": 10}

var m: Node2D
var arena: LobangArena
var _floor_sprite: Sprite2D
var _lava_sprite: Sprite2D
var _lava_bubbles: Array = []
## Floor-level effects (belts, rubble, puffs, aim rings...), then the two aim strips (shader, art_aim.gd), then actors.
var _floor_fx: Node2D
var _aims: Array[Node2D] = []
var _actors: Node2D
var _top: Node2D
var _floor_key := ""
var _sheets := {}
var _sounds := {}
var _speakers: Array[AudioStreamPlayer] = []
var _clock := 0.0
## Per player: walk phase, idle time, last position, last PERFECT cue count.
var _state: Array[Dictionary] = [{}, {}]
var _seen_blasts := {}
var _alive_walls := {}
var _falls: Array[Dictionary] = []
# Rubble that stays for the whole match (user 12-09): a stump and heap where a wall broke, and the bricks that flew out
# lying where they landed. Drawn on the floor layer; it does not block anything.
var _rubble: Array[Dictionary] = []
var _rest: Array[Dictionary] = []
var _frag_last := {}
var _frag_count := 0
var _just_broken: Array[Dictionary] = []
var _walls_sig := 0
## v3.8 home props (see HOME_LAYOUTS): [{name, team, at (feet, art px), flip, broken, broke_t, phase, seed}], built per map.
## The shop's art (SHOP mode): art/art_shop.gd.
var _shop_art: RefCounted
var _home_props: Array[Dictionary] = []
var _home_extras: Array[Dictionary] = []
var _home_key := ""
const REST_MAX := 500
# Cement walls (user 12-09): a wet one that gets hit leaves a mud splash instead of rubble.
var _splashes: Array[Dictionary] = []
## Penalties made visible (user 12-09: "the penalty after hitting a wall doesn't show"; the rules were in, the art showed nothing).
## Knocked into a wall (player.slammed): flattened against it for SLAM_SQUASH (the impact frames), sparks and dust where
## they hit, then dizzy with stars circling the head while the slam stun lasts.
## The big one smashing a wall (player.smash_slow_left): sways, squints, kicks up dust at every step, grey swirl overhead.
const SLAM_SQUASH := 0.18
const PUFF_LIFE := 0.32
const SPARK_LIFE := 0.14
var _puffs: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
## Items (user 12-09: "the items that drop out of crates need art too"). Each kind has its own colour, weak ones a silver
## rim, strong ones gold. On the floor: hops out of the crate, then bobs and glints; blinks faster and faster in its last
## 3 s. Taken: a ring bursts in its colour and its icon and name rise over the taker. In effect: shoes leave green
## streaks, the magnet sends red ripples in to its owner, the shield is a violet bubble that shatters on a block, a full
## BANG crackles amber. Tags under a player show the icon and the seconds left.
const ITEM_NAMES := ["shoes", "magnet", "full", "shield"]
const ITEM_COL := [Color("#7de36b"), Color("#ff5a4f"), Color("#ffb347"), Color("#a98bff")]
const ITEM_WORD := ["SPEED!", "MAGNET!", "FULL BANG!", "SHIELD!"]
const ITEM_HOP := 10.0
const GET_LIFE := 0.8
const SHATTER_LIFE := 0.45
const STREAK_LIFE := 0.25
var _items_seen := {}
var _gets: Array[Dictionary] = []
var _shatters: Array[Dictionary] = []
var _streaks: Array[Dictionary] = []


func setup(game: Node2D) -> void:
	m = game
	arena = m.arena
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for node in [arena, m.resources, m.items, m.effects, m.get_node("World/Players"), m.debris]:
		node.visible = false
	if m.get("hazards") != null:
		m.hazards.visible = false
	m.blast_sound.volume_db = -80.0
	for player in m.players:
		player._perfect_sound.volume_db = -80.0
	_floor_sprite = Sprite2D.new()
	_floor_sprite.centered = false
	_floor_sprite.scale = Vector2(2, 2)
	add_child(_floor_sprite)
	# The molten surface of the lava pits (art_lava.gd): a shader over a mask, between the floor and the actors.
	_lava_sprite = Sprite2D.new()
	_lava_sprite.centered = false
	_lava_sprite.scale = Vector2(2, 2)
	_lava_sprite.material = Lava.make_material()
	_lava_sprite.visible = false
	add_child(_lava_sprite)
	_floor_fx = Node2D.new()
	_floor_fx.scale = Vector2(2, 2)
	_floor_fx.draw.connect(_draw_floor_fx)
	add_child(_floor_fx)
	for i in 2:
		var aim := Node2D.new()
		aim.scale = Vector2(2, 2)
		aim.material = Aim.make_material()
		aim.draw.connect(_draw_aim_strip.bind(i))
		add_child(aim)
		_aims.append(aim)
	_actors = Node2D.new()
	_actors.scale = Vector2(2, 2)
	_actors.draw.connect(_draw_actors)
	add_child(_actors)
	_top = Node2D.new()
	_top.scale = Vector2(2, 2)
	_top.draw.connect(_draw_top)
	add_child(_top)
	Walls.floor_col = COL.floor
	if m.get("shop") != null:
		_shop_art = preload("res://art/art_shop.gd").new(self)
	for name in ["bang_s", "bang_m", "bang_l", "bonk", "clash", "crumble", "fall", "gold", "hit", "perfect_go", "perfect_in", "respawn", "splat", "glass", "item_pop", "item_get", "item_get_big", "shield_break", "rocket_part", "rocket_full",
			"rumble", "erupt", "lava_splat", "pod_fall", "pod_land", "pod_break"]:
		if ResourceLoader.exists(SND + name + ".wav"):
			_sounds[name] = load(SND + name + ".wav")
	for i in 8:
		var speaker := AudioStreamPlayer.new()
		speaker.volume_db = -6.0
		add_child(speaker)
		_speakers.append(speaker)
	m.gold_picked.connect(func(_p, _l) -> void: _play("gold"))
	m.gold_knocked_loose.connect(func(_p, _n) -> void: _play("hit"))
	if m.has_signal("struggle_ended"):
		m.struggle_ended.connect(_on_struggle_ended)
	if m.has_signal("player_hit"):
		m.player_hit.connect(_on_hit_landed)
	if m.has_signal("part_mashed"):
		m.part_mashed.connect(_on_part_mashed)
	if m.get("hazards") != null:
		var hz = m.hazards
		hz.rumbled.connect(func(_pit: Rect2) -> void: _play("rumble", 1.0, -4.0))
		hz.erupted.connect(_on_erupted)
		hz.lava_landed.connect(_on_lava_landed)
		hz.lava_thrown.connect(_on_lava_thrown)
		hz.cargo_falling.connect(func(_r: Rect2) -> void: _play("pod_fall", 1.0, -8.0))
		hz.cargo_landed.connect(_on_cargo_landed)
	for i in 2:
		_state[i] = {"phase": 0.0, "idle": 0.0, "last": m.players[i].position, "cues": m.players[i].perfect_cues, "anim": "", "anim_t": 0.0,
				"slam_t": -9.0, "slam_n": Vector2.ZERO, "puff_t": 0.0, "puff_side": 1.0, "ram_t": -9.0, "over": Vector2.ZERO, "dazed": ""}
		var player: LobangPlayer = m.players[i]
		if player.has_signal("slammed"):
			player.slammed.connect(_on_slammed.bind(i))
		if player.has_signal("rammed"):
			player.rammed.connect(_on_rammed.bind(i))
		if player.has_signal("shield_blocked"):
			player.shield_blocked.connect(_on_shield_blocked.bind(i))


func _process(delta: float) -> void:
	if m == null:
		return
	_clock += delta
	var key := "%s|%s" % [arena.level_path, arena.floor_rect]
	if key != _floor_key:
		_floor_key = key
		_build_floor()
	_watch_events(delta)
	if _lava_sprite.visible:
		(_lava_sprite.material as ShaderMaterial).set_shader_parameter("t", Lava.phase(_clock))
	_floor_fx.queue_redraw()
	for aim in _aims:
		aim.queue_redraw()
	_actors.queue_redraw()
	_top.queue_redraw()


# ---------------------------------------------------------------- sounds and events

func _play(name: String, pitch := 1.0, db := -6.0) -> void:
	if not _sounds.has(name):
		return
	for speaker in _speakers:
		if not speaker.playing:
			speaker.stream = _sounds[name]
			speaker.pitch_scale = pitch
			speaker.volume_db = db
			speaker.play()
			return


func _watch_events(delta: float) -> void:
	for blast in m.effects.get_children():
		var id: int = blast.get_instance_id()
		if _seen_blasts.has(id):
			continue
		_seen_blasts[id] = true
		_break_home_props(blast)
		match blast.caption:
			"PERFECT!":
				_play("perfect_go")
			"CLASH!":
				_play("clash")
			"BOOM!":
				_play("bang_l", 0.8)
			"RAM!":
				_play("hit")
			"MISFIRE!":
				_play("bonk")
			"BLOCK!":
				_play("shield_break" if _sounds.has("shield_break") else "bonk")
			"OPEN", "SHUT", "":
				# A caption-less blast is a wet wall going down: the splat sound comes with the splash.
				pass
			_:
				_play("bang_" + _bang_size(blast.caption, blast.radius).to_lower())
	# A new match or map builds new walls: the rubble of the old ones goes.
	var sig: int = arena.walls[0].get_instance_id() if not arena.walls.is_empty() else 0
	if sig != _walls_sig:
		_walls_sig = sig
		_rubble.clear()
		_rest.clear()
		_frag_last.clear()
		_splashes.clear()
		_puffs.clear()
		_sparks.clear()
		_home_key = ""
		_items_seen.clear()
		_part_kinds.clear()
		_gets.clear()
		_shatters.clear()
		_streaks.clear()
		_mash_fx.clear()
		_stuck_bits.clear()
		_stuck_words.clear()
		_stuck_holes.clear()
	_just_broken = _just_broken.filter(func(b: Dictionary) -> bool: return _clock - b.t < 0.3)
	var alive := {}
	for wall in arena.walls:
		var id: int = wall.get_instance_id()
		if wall.alive:
			alive[id] = true
			if not _alive_walls.has(id):
				# Grown back (or new): whatever lay where it stands is gone.
				_clear_debris(wall)
		elif _alive_walls.has(id):
			if wall.get("broke_wet") == true:
				_play("splat")
				for piece in wall.pieces:
					_splashes.append({"rect": _a(piece), "t": _clock, "wall": id, "seed": _seed(piece)})
			else:
				_play("glass" if _is_glass(wall) else ("pod_break" if wall.kind == LobangWall.Kind.CRATE and _planet() else "crumble"))
				_leave_rubble(wall)
	_alive_walls = alive
	_track_fragments()
	_track_items()
	for i in 2:
		var player: LobangPlayer = m.players[i]
		var st: Dictionary = _state[i]
		var moved: Vector2 = player.position - st.last
		if moved.length() > 80.0:
			# Teleported home. A pit fall sends them home stunned (a new match or map sends them home unstunned):
			# leave a falling ghost where they went in.
			if m.playing and player.stun_left > 0.3 and _near_pit(st.last):
				_falls.append({"at": st.last, "t": 0.0, "player": i, "kind": player.kind, "flip": player.facing.x < 0.0})
				_play("fall")
			moved = Vector2.ZERO
		st.phase += moved.length()
		st.idle = 0.0 if moved.length() > 0.3 or player.charging else st.idle + delta
		st.last = player.position
		if player.perfect_cues != st.cues:
			st.cues = player.perfect_cues
			_play("perfect_in")
		# A hit lands (12-10, user: both sides showed too little): the knockback jumps. The one hit flashes white, shakes and
		# gets an impact star on the side it was hit from; if the other one just struck, they get a hit-confirm glow.
		var kb := player.knockback.length()
		if kb > st.get("kb", 0.0) + HIT_KICK:
			st.hit_t = _clock
			st.hit_dir = player.knockback.normalized()
			var other: LobangPlayer = m.players[1 - i]
			if other.lunge_left > 0.0 or (other.cooldown_left > 0.0 and other.cooldown_left > other.cooldown_duration - 0.3):
				_state[1 - i].confirm_t = _clock
				_sparks.append({"at": (player.position * 0.5 - st.hit_dir * (player.body_radius * 0.5)).round(), "t": _clock})
		st.kb = kb
		# Flying back: dust off the feet.
		if kb > 140.0:
			st.trail_t = st.get("trail_t", 0.0) - delta
			if st.trail_t <= 0.0:
				st.trail_t = 0.05
				var tk: String = SPRITE[player.kind]
				var tp := (player.position * 0.5).round()
				_puffs.append({"at": Vector2(tp.x, tp.y + 26 - CENTER_ROW[tk]), "t": _clock, "flip": player.knockback.x > 0.0})
		# Shoes: green streaks off alternate sides while moving.
		if player.shoes_left > 0.0 and moved.length() > 0.5:
			st.streak_t = st.get("streak_t", 0.0) - delta
			if st.streak_t <= 0.0:
				st.streak_t = 0.035
				st.streak_side = -st.get("streak_side", 1.0)
				var sk: String = SPRITE[player.kind]
				var at := (player.position * 0.5).round() + Vector2(st.streak_side * (SpaceCast.shadow(sk) - 3), 26 - CENTER_ROW[sk] - 3 - (int(_clock * 40.0) % 3) * 2)
				_streaks.append({"at": at, "dir": -moved.normalized(), "t": _clock})
		# Staggering after a smash: a puff of dust from alternate feet.
		if _staggering(player) and player.lunge_left == 0.0:
			st.puff_t -= delta
			if st.puff_t <= 0.0:
				st.puff_t = 0.14
				st.puff_side = -st.puff_side
				var kind: String = SPRITE[player.kind]
				var p := (player.position * 0.5).round()
				_puffs.append({"at": Vector2(p.x + st.puff_side * (SpaceCast.shadow(kind) - 2), p.y + 26 - CENTER_ROW[kind]), "t": _clock, "flip": st.puff_side < 0.0})
		else:
			st.puff_t = 0.0
	_puffs = _puffs.filter(func(f: Dictionary) -> bool: return _clock - f.t < PUFF_LIFE)
	_gets = _gets.filter(func(g: Dictionary) -> bool: return _clock - g.t < GET_LIFE)
	_shatters = _shatters.filter(func(g: Dictionary) -> bool: return _clock - g.t < SHATTER_LIFE)
	_streaks = _streaks.filter(func(g: Dictionary) -> bool: return _clock - g.t < STREAK_LIFE)
	_sparks = _sparks.filter(func(f: Dictionary) -> bool: return _clock - f.t < SPARK_LIFE)
	_stuck_bits = _stuck_bits.filter(func(f: Dictionary) -> bool: return _clock - f.t < f.life)
	_stuck_words = _stuck_words.filter(func(f: Dictionary) -> bool: return _clock - f.t < WORD_LIFE)
	_stuck_holes = _stuck_holes.filter(func(f: Dictionary) -> bool: return _clock - f.t < HOLE_LIFE)
	for fall in _falls:
		fall.t += delta
	_falls = _falls.filter(func(f: Dictionary) -> bool: return f.t < 0.6)


## Standing walls hide whoever is behind them, so the hidden part of a player shows through as a flat silhouette in
## their team colour (glass is see-through and needs none).
func _xray(ci: CanvasItem, i: int) -> void:
	var sp: Dictionary = _state[i].get("sprite", {})
	if sp.is_empty():
		return
	var s := _sheet(sp.name)
	if s.is_empty():
		return
	var top: Vector2 = sp.top
	var body := Rect2(top, Vector2(s.w, s.h))
	var boxes: Array[Rect2] = []
	for wall: LobangWall in arena.walls:
		if not (wall.alive and wall.blocks()) or _is_glass(wall) or wall.kind == LobangWall.Kind.GATE:
			continue
		var hgt := Walls.height("crate" if wall.kind == LobangWall.Kind.CRATE else "wall")
		for piece in wall.pieces:
			if piece.end.y > sp.key:
				boxes.append(Walls.box(_a(piece), hgt))
		var grates = wall.get("grates")
		if grates != null:
			for grate: Rect2 in grates:
				if grate.end.y > sp.key:
					boxes.append(Walls.box(_a(grate), Walls.H_WALL))
	for rect: Rect2 in arena.low_walls:
		if rect.end.y > sp.key:
			boxes.append(Walls.box(_a(rect), Walls.H_HATCH))
	var tex := _white(sp.name)
	var c: Color = TEAMS[i].M
	c.a = 0.6
	var f := clampi(int(sp.index), 0, s.n - 1)
	for b in boxes:
		var clip := body.intersection(b)
		if clip.size.x <= 0.0 or clip.size.y <= 0.0:
			continue
		if sp.flip:
			ci.draw_set_transform(Vector2(top.x + s.w, top.y), 0.0, Vector2(-1, 1))
			var lx: float = top.x + s.w - clip.end.x
			ci.draw_texture_rect_region(tex, Rect2(lx, clip.position.y - top.y, clip.size.x, clip.size.y),
					Rect2(f * s.w + lx, clip.position.y - top.y, clip.size.x, clip.size.y), c)
			ci.draw_set_transform(Vector2.ZERO)
		else:
			ci.draw_texture_rect_region(tex, clip, Rect2(f * s.w + clip.position.x - top.x, clip.position.y - top.y, clip.size.x, clip.size.y), c)


var _whites := {}


## A sheet with every drawn pixel turned white (for silhouettes).
func _white(name: String) -> Texture2D:
	if _whites.has(name):
		return _whites[name]
	# A copy: get_image() can hand back the texture's own cached image, and whitening that in place made every later
	# read of the sheet (the cast test, _top_row) see a white blob.
	var img: Image = (_sheet(name).tex as Texture2D).get_image().duplicate()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				img.set_pixel(x, y, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_whites[name] = tex
	return tex


## BANG aim (user 12-10, after a reference picture: a glowing strip, not the old fan; the BANG is a straight line now).
## The aim strip, solid pixels only (12-11: the user picked the dither strip with warning-stripe edge bands from the
## pixel mockups). It is as wide as the fighter's line, from where the lunge starts to where it stops, with cut corners
## and an arrowhead at the farthest reach (lunge end + own radius); a dotted ring with a brighter arc shows the farthest a
## full charge reaches. Each tier has a four-tone ramp (E dark, D, M, L light), the same tiers as the charge bar: team
## colour, PERFECT cyan flashing white, full amber, red flashing before a misfire. The strip's pixels (dither, rim,
## arrowhead, warning-stripe edge bands) come from a shader, art_aim.gd; the ring is drawn here.
## Numbers are the hit lab's (12-10): width 40 / 56 / 80, full-charge reach 350 / 280 / 230, a tap 80. With the line
## BANG in the game (graybox v9: it has strip_reach), the player's own numbers are used: lunge_distance(f *
## full_charge_time), strip_reach(f), bang_width.
const AIM := {"agile": {"width": 40.0, "dash": 220.0}, "mid": {"width": 56.0, "dash": 150.0}, "heavyA": {"width": 80.0, "dash": 100.0}}
const AIM_BASE := 30.0
const AIM_TIP := Vector2(50.0, 130.0)
## The light running up the aim strip: seconds per run, and how far past the tip it runs on (art px).
const AIM_SWEEP_TIME := 0.7
const AIM_SWEEP_LEN := 12.0
## Four-tone ramps (E, D, M, L) for the tiers that are not the team colour (TEAMS has the team ramps).
const AIM_RAMPS := {
	"full": [Color("#4a2e0c"), Color("#c98a2b"), Color("#ffcd53"), Color("#ffe48a")],
	"perfect": [Color("#1b4f5e"), Color("#2fa3b8"), Color("#80edff"), Color("#e6fdff")],
	"red": [Color("#4a1210"), Color("#8a2a22"), Color("#e0483f"), Color("#ff7a6e")],
}
## Line BANG (gameplay v9): white flash for the first part of the blast, how far the front pushes on (art px), speed
## lines and sparks. The loot lock blink speed matches the graybox.
const BEAM_FLASH := 0.12
const BEAM_PUSH := 6.0
const BEAM_LINES := 4
const BEAM_SPARKS := 6
const LOCK_BLINK := 11.0
## Hit feel (12-10): a knockback jump this big (world px/s) counts as a hit; the one hit is solid white for HIT_FLASH,
## shakes for HIT_SHAKE and gets an impact star for STAR_LIFE; the attacker glows CONFIRM_GLOW and holds its pose.
const HIT_KICK := 150.0
## A hit that barely moves them (a tap's shove, a medium BANG's stun): a short flinch with the white flash and the
## impact star (user 12-11: a tap that lands should show).
const FLINCH := 0.22
const HIT_FLASH := 0.08
const HIT_SHAKE := 0.16
const STAR_LIFE := 0.2
const CONFIRM_GLOW := 0.3
const CONFIRM_HOLD := 0.22
## v3.8 big hit and smash sheets (48 x 48, the 32 px body at (8, 8)): the eyes-pop frame, then a tumble frame every
## HIT_TUMBLE while flung back; on landing a squash for HIT_LAND and sitting up for HIT_SIT. The attacker's smash
## frames change at SMASH_TIMES after the hit lands.
const HIT_BIG_KB := 300.0
const HIT_POP := 0.1
const HIT_TUMBLE := 0.07
const HIT_LAND := 0.14
const HIT_SIT := 0.16
const SMASH_TIMES := [0.08, 0.16, 0.3, 0.42, 0.54, 0.62]
const SMASH_FRAMES := [0, 1, 2, 3, 4, 3]
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


## How far the lunge goes (world px) at charge fraction f, from where it starts to where it stops.
func _aim_reach(player: LobangPlayer, f: float) -> float:
	if player.has_method("strip_reach"):
		return player.lunge_distance(f * player.full_charge_time)
	var k: Dictionary = AIM[SPRITE[player.kind]]
	return AIM_BASE + (k.dash - AIM_BASE) * f * f + AIM_TIP.x + (AIM_TIP.y - AIM_TIP.x) * f


## How far past the lunge's end the hit still reaches (the V point).
func _aim_tip(player: LobangPlayer, f: float) -> float:
	if player.has_method("strip_reach"):
		return player.strip_reach(f)
	return player.body_radius + 1.0


func _aim_width(player: LobangPlayer) -> float:
	var w = player.get("bang_width")
	return w if w != null else AIM[SPRITE[player.kind]].width


func _aim_shows(i: int) -> bool:
	return m.players[i].charging and not m.ui.overlay.visible and not _mash_tapping(m.players[i])


## Player i's aim strip this frame, in art px: where it starts (o, a pixel centre) and points (d), how far the body,
## the lunge (length) and the tip (tipl) reach, half its width (hw), the cut corners, the arrowhead's half width, where
## the dither starts, where the running light is, the edge band width (em, 0 while no edge struggle can start), how far
## the stripes have rolled, the tier's ramp [E, D, M, L], the farthest a full charge reaches (full) and a rect that
## holds it all.
func _aim_params(player: LobangPlayer, i: int) -> Dictionary:
	var o := (player.position * 0.5).round() + Vector2(0.5, 0.5)
	var d := player.facing.normalized() if player.facing.length() > 0.01 else Vector2.RIGHT
	var n := d.orthogonal()
	var f := player.charge_fraction()
	var body := _aim_tip(player, f) * 0.5
	var length := _aim_reach(player, f) * 0.5
	var hw := _aim_width(player) * 0.25
	var team: Dictionary = TEAMS[i]
	var ramp: Array = [team.E, team.D, team.M, team.L]
	var flash := false
	if player.charge_time >= player.overcharge_time * 0.9:
		ramp = AIM_RAMPS.red.duplicate()
		flash = int(_clock * 12.0) % 2 == 0
	elif player.in_perfect():
		ramp = AIM_RAMPS.perfect.duplicate()
		flash = int(_clock * 16.0) % 2 == 0
	elif player.charge_time >= player.full_charge_time:
		ramp = AIM_RAMPS.full.duplicate()
	if flash:
		ramp[3] = COL.W
	var em := 0.0
	var margin = m.get("edge_margin")
	if margin != null and m.get("edge_struggles") and (player.in_perfect() or f >= player.medium_power):
		em = float(margin) * 0.5
	var tipl := length + body
	var side := hw + em + 2.0
	var box := Rect2(o, Vector2.ZERO)
	for corner in [o - d * 2.0 - n * side, o - d * 2.0 + n * side, o + d * (tipl + 2.0) - n * side, o + d * (tipl + 2.0) + n * side]:
		box = box.expand(corner)
	return {"o": o, "d": d, "body": body, "length": length, "tipl": tipl, "hw": hw, "cut": minf(hw * 0.6, 5.0), "head": minf(hw - 1.0, 6.0),
			"start": body * 0.6, "run": fmod(_clock / AIM_SWEEP_TIME, 1.0) * (tipl + AIM_SWEEP_LEN) - AIM_SWEEP_LEN * 0.5,
			"em": em, "roll": _clock * Aim.STRIPE_SPEED, "ramp": ramp,
			"full": _aim_reach(player, 1.0) * 0.5 + _aim_tip(player, 1.0) * 0.5 - body,
			"rect": Rect2(box.position.floor() - Vector2.ONE, box.size.ceil() + Vector2(3, 3))}


## The farthest a full charge reaches: a dotted ring, a brighter arc where you aim.
func _draw_aim_ring(ci: CanvasItem, a: Dictionary) -> void:
	_ring(ci, a.o, a.full + a.body, a.ramp[1], 0.0, TAU, 2)
	_ring(ci, a.o, a.full + a.body, a.ramp[2], (a.d as Vector2).angle() - 0.22, 0.44)


## The strip itself: one rect over it, the shader (art_aim.gd) picks every pixel.
func _draw_aim_strip(i: int) -> void:
	if m == null or not _aim_shows(i):
		return
	var a := _aim_params(m.players[i], i)
	Aim.apply(_aims[i].material as ShaderMaterial, a)
	_aims[i].draw_rect(a.rect, Color.WHITE)


## Fills a convex polygon with a 4×4 ordered dither: `level` 0 draws nothing, 0.5 every other pixel, 1 all of them.
## With `length` > 0 it is thinner at `o` and full at `length` along `d` (like the aim strip, brighter at the front).
func _fill_dither(ci: CanvasItem, poly: PackedVector2Array, c: Color, level: float, o := Vector2.ZERO, d := Vector2.ZERO, length := 0.0) -> void:
	if level <= 0.0:
		return
	var ymin := INF
	var ymax := -INF
	for q in poly:
		ymin = minf(ymin, q.y)
		ymax = maxf(ymax, q.y)
	for y in range(floori(ymin), ceili(ymax)):
		var span := _row_span(poly, y + 0.5)
		for x in range(int(span.x), int(span.y)):
			var here := level
			if length > 0.0:
				here *= 0.35 + 0.65 * clampf(((x + 0.5 - o.x) * d.x + (y + 0.5 - o.y) * d.y) / length, 0.0, 1.0)
			if BAYER[(y & 3) * 4 + (x & 3)] < roundi(here * 16.0):
				ci.draw_rect(Rect2(x, y, 1, 1), c)


func _fill_poly(ci: CanvasItem, poly: PackedVector2Array, c: Color) -> void:
	var ymin := INF
	var ymax := -INF
	for q in poly:
		ymin = minf(ymin, q.y)
		ymax = maxf(ymax, q.y)
	for y in range(floori(ymin), ceili(ymax)):
		var span := _row_span(poly, y + 0.5)
		if span.x < span.y:
			ci.draw_rect(Rect2(span.x, y, span.y - span.x, 1), c)


## Where row `cy` crosses a convex polygon, rounded to whole pixels: Vector2(from, to).
static func _row_span(poly: PackedVector2Array, cy: float) -> Vector2:
	var lo := INF
	var hi := -INF
	for k in poly.size():
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		if (a.y <= cy and b.y > cy) or (b.y <= cy and a.y > cy):
			var x := a.x + (cy - a.y) / (b.y - a.y) * (b.x - a.x)
			lo = minf(lo, x)
			hi = maxf(hi, x)
	if lo == INF:
		return Vector2(0, 0)
	return Vector2(roundf(lo), roundf(hi))


## MAGNET: a dashed ring at its reach and red ripples running in to the player (blinks when about to run out).
func _draw_magnet_field(ci: CanvasItem, player: LobangPlayer) -> void:
	var p := (player.position * 0.5).round()
	var reach := player.magnet_radius * 0.5
	var c: Color = ITEM_COL[1]
	var fade := 1.0 if player.magnet_left > 1.5 or int(player.magnet_left * 8.0) % 2 == 0 else 0.3
	_ring(ci, p, reach, Color(c, 0.3 * fade), _clock * 0.5, TAU, 3)
	for k in 2:
		var u := fmod(_clock * 0.9 + k * 0.5, 1.0)
		_ring(ci, p, lerpf(reach, player.body_radius * 0.5 + 4.0, u), Color(c, 0.45 * u * fade), 0.0, TAU, 4)


## FULL ready: two little amber sparks jump around the body.
func _crackle(ci: CanvasItem, player: LobangPlayer) -> void:
	var p := (player.position * 0.5).round()
	var r := player.body_radius * 0.5 + 3.0
	var tick := int(_clock * 14.0)
	var c: Color = ITEM_COL[2]
	for k in 2:
		var a := fposmod(sin((tick * 2 + k) * 12.9898) * 43758.5453, 1.0) * TAU
		var d := Vector2.from_angle(a)
		var n := Vector2(-d.y, d.x)
		var q := p + d * r
		var pts := [q, q + d * 2.0 + n, q + d * 3.0 - n, q + d * 5.0]
		for j in 3:
			_line(ci, (pts[j] as Vector2).round(), (pts[j + 1] as Vector2).round(), COL.W if j == 1 else c)


## Taken: a ring bursts in the item's colour and its icon and name rise over the taker's head.
func _draw_gets(ci: CanvasItem) -> void:
	for g in _gets:
		var u: float = (_clock - g.t) / GET_LIFE
		var i: int = g.player
		var player: LobangPlayer = m.players[i]
		var p := (player.position * 0.5).round()
		var c: Color = ITEM_COL[g.kind]
		if u < 0.45:
			var ur := u / 0.45
			_ring(ci, p, 6.0 + ur * 14.0, Color(c, 1.0 - ur))
			_ring(ci, p, 4.0 + ur * 9.0, Color(COL.W, 0.8 * (1.0 - ur)), 0.0, TAU, 2)
		var fade := 1.0 if u < 0.7 else 1.0 - (u - 0.7) / 0.3
		var over: Vector2 = _state[i].get("over", p)
		var rise := roundf(minf(u * 2.0, 1.0) * 8.0)
		_frame(ci, "item_icons", g.kind, Vector2(p.x - 5, over.y - 10 - rise), false, Color(1, 1, 1, fade))
		var word: String = ITEM_WORD[g.kind]
		var wx := roundf(p.x - _text_w(word) / 2.0)
		var wy := over.y - 18 - rise
		_text(ci, word, wx + 1, wy + 1, Color(K, fade))
		_text(ci, word, wx, wy, Color(c, fade))


## The shield takes a hit: a white flash and the bubble flies apart in violet and white shards.
func _draw_shatters(ci: CanvasItem) -> void:
	for sh in _shatters:
		var u: float = (_clock - sh.t) / SHATTER_LIFE
		var player: LobangPlayer = m.players[sh.player]
		var p := (player.position * 0.5).round()
		var r0 := player.body_radius * 0.5 + 5.0
		if u < 0.3:
			_ring(ci, p, r0 + u * 10.0, Color(COL.W, 1.0 - u / 0.3))
		for k in 10:
			var a := k * TAU / 10.0 + 0.3
			var q := (p + Vector2.from_angle(a) * (r0 + u * 16.0) + Vector2(0, u * u * 10.0)).round()
			_r(ci, q.x, q.y, 2, 1, Color(ITEM_COL[3] if k % 2 else COL.W, 1.0 - u))


## A one-pixel line between two art-pixel points.
func _line(ci: CanvasItem, a: Vector2, b: Vector2, c: Color) -> void:
	var n := maxi(1, int(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for s in n + 1:
		var q := a.lerp(b, float(s) / n).round()
		ci.draw_rect(Rect2(q, Vector2.ONE), c)


## Over the head: three stars circling after a slam into a wall; a turning grey swirl while the big one staggers.
## A hit landing on player i: an impact star on the side the hit came from (white and pale gold rays, a ring), and
## speed lines trailing behind while they fly back.
func _draw_hit(ci: CanvasItem, i: int) -> void:
	var st: Dictionary = _state[i]
	var player: LobangPlayer = m.players[i]
	if not st.has("hit_dir"):
		return
	var hd: Vector2 = st.hit_dir
	var p := (player.position * 0.5).round() + Vector2(0, -3)
	var br := player.body_radius * 0.5
	if player.knockback.length() > 140.0:
		var nrm := hd.orthogonal()
		for k in 3:
			var side := (k - 1) * 4.0
			var from := p - hd * (br + 2.0 + absf(side) * 0.5) + nrm * side
			_line(ci, from.round(), (from - hd * (6.0 + 3.0 * (k % 2))).round(), Color(COL.W, 0.55))
	var u: float = (_clock - st.get("hit_t", -9.0)) / STAR_LIFE
	if u < 0.0 or u >= 1.0:
		return
	if st.get("hit_big", false) and _has_anim(player, "hit"):
		return   # the hit sheet draws its own burst
	var fade := 1.0 - u
	var c := (p - hd * (br + 1.0)).round()
	_ring(ci, c, 3.0 + 10.0 * u, Color(COL.W, 0.7 * fade))
	for k in 8:
		var a := k * TAU / 8.0 + 0.3
		var r0 := 2.0 + 5.0 * u
		var r1 := r0 + (9.0 if k % 2 == 0 else 5.0) * (1.0 - 0.4 * u)
		_line(ci, (c + Vector2.from_angle(a) * r0).round(), (c + Vector2.from_angle(a) * r1).round(), Color(COL.W if k % 2 == 0 else COL.Y, fade))
	if u < 0.45:
		_r(ci, c.x - 1, c.y - 2, 3, 5, COL.W)
		_r(ci, c.x - 2, c.y - 1, 5, 3, COL.W)


func _draw_daze(ci: CanvasItem, i: int) -> void:
	var st: Dictionary = _state[i]
	var mode: String = st.get("dazed", "")
	if mode == "":
		return
	var at: Vector2 = st.over
	if mode == "slam":
		var rx: float = SpaceCast.shadow(SPRITE[m.players[i].kind]) + 2.0
		for k in 3:
			var a := _clock * 9.0 + k * TAU / 3.0
			var c := Vector2(at.x + cos(a) * rx, at.y + sin(a) * 2.0).round()
			var col: Color = COL.G if sin(a) > -0.2 else Color(COL.O, 0.85)
			_r(ci, c.x - 1, c.y, 3, 1, col)
			_r(ci, c.x, c.y - 1, 1, 3, col)
			_r(ci, c.x, c.y, 1, 1, COL.W)
	else:
		var a0 := _clock * 11.0
		var c := Vector2(at.x + 0.5, at.y - 5.5)
		_ring(ci, c + Vector2(0, 1), 5.0, Color(K, 0.6), a0, PI * 1.4)
		_ring(ci, c, 5.0, Color("#d7dee8"), a0, PI * 1.4)
		_ring(ci, c, 2.5, Color("#b9c2cc"), a0 + PI, PI * 1.2)


func _on_slammed(_player: Object, _collider: Object, point: Vector2, normal: Vector2, _speed: float, i: int) -> void:
	var st: Dictionary = _state[i]
	st.slam_t = _clock
	st.slam_n = normal
	var at := point * 0.5 + normal * 2.0
	_sparks.append({"at": at.round(), "t": _clock})
	var along := Vector2(-normal.y, normal.x)
	for side in [-1.0, 1.0]:
		_puffs.append({"at": (at + along * 5.0 * side + Vector2(0, 4)).round(), "t": _clock, "flip": side < 0.0})


func _on_shield_blocked(_player: Object, i: int) -> void:
	_shatters.append({"player": i, "t": _clock})


## Items come and go: a new one pops (sound), lands with a puff; one that vanishes with time left next to a player was
## taken (burst, icon, word, sound), one that ran out goes with a puff.
func _track_items() -> void:
	var seen := {}
	for item: LobangItem in m.items.get_children():
		if item.is_queued_for_deletion():
			continue
		var id := item.get_instance_id()
		var old: Dictionary = _items_seen.get(id, {})
		if old.is_empty() and item.reveal_left > 0.0:
			_play("item_pop")
		var landed: bool = old.get("landed", item.reveal_left <= 0.0)
		var at := (item.position * 0.5).round()
		if not landed and item.reveal_left <= 0.0:
			landed = true
			for side in [-1.0, 1.0]:
				_puffs.append({"at": at + Vector2(side * 5.0, 9.0), "t": _clock, "flip": side < 0.0})
		seen[id] = {"at": at, "pos": item.position, "kind": item.kind, "life": item.life_left, "landed": landed}
	for id in _items_seen:
		if seen.has(id):
			continue
		var gone: Dictionary = _items_seen[id]
		var taker := -1
		var best := INF
		for i in 2:
			var player: LobangPlayer = m.players[i]
			var d := player.position.distance_to(gone.pos)
			if d < player.body_radius + LobangItem.REACH and d < best:
				best = d
				taker = i
		if gone.life > 0.15 and taker >= 0:
			_gets.append({"kind": gone.kind, "player": taker, "t": _clock})
			_play("item_get_big" if LobangItem.is_strong(gone.kind) else "item_get")
		elif gone.life <= 0.15:
			_puffs.append({"at": gone.at + Vector2(0, 7), "t": _clock, "flip": false})
	_items_seen = seen


## The big one's helmet sparks as it rams a wall (once per ram).
func _on_rammed(player: LobangPlayer, _wall: Object, i: int) -> void:
	var st: Dictionary = _state[i]
	if _clock - st.ram_t < 0.2:
		return
	st.ram_t = _clock
	var dir := player.lunge_velocity.normalized() if player.lunge_velocity != Vector2.ZERO else player.facing
	_sparks.append({"at": (player.position * 0.5 + dir * (player.body_radius * 0.5 + 1.0) + Vector2(0, -4)).round(), "t": _clock})


## Slowed down after smashing a wall (rules 12-09: 0.45 s for dry cement, 0.8 s for hard). Not in builds without it.
static func _staggering(player: Object) -> bool:
	var left = player.get("smash_slow_left")
	return left != null and float(left) > 0.0


## Stump and heap along a wall that just broke, one 16-pixel tile every 12 art pixels of wall.
func _leave_rubble(wall: LobangWall) -> void:
	var kind := ""
	match wall.kind:
		LobangWall.Kind.BRICK:
			kind = "glass" if _is_glass(wall) else "cement"
		LobangWall.Kind.THICK:
			kind = "hard"
		LobangWall.Kind.CRATE:
			kind = "pod" if _planet() else ""
	if kind == "":
		return
	for piece in wall.pieces:
		_just_broken.append({"kind": kind, "rect": piece, "t": _clock})
		var r := _a(piece)
		var horiz := r.size.x >= r.size.y
		var length := int(r.size.x if horiz else r.size.y)
		var n := maxi(1, ceili(maxf(length - 4.0, 1.0) / 12.0))
		for i in n:
			var along := 0.0 if n == 1 else (length - 16.0) * i / (n - 1.0) if length > 16 else (length - 16.0) / 2.0
			var at := Vector2(r.position.x + along, r.end.y - 14.0) if horiz else Vector2(r.get_center().x - 8.0, r.position.y + along)
			_rubble.append({"kind": kind, "at": at.round(), "v": (_rubble.size() * 7 + i) % 3, "wall": wall.get_instance_id()})


## Brick walls are glass in the standing-wall art (user 12-10). A wet cement wall (rules prototype) stays cement.
static func _is_glass(wall: LobangWall) -> bool:
	if Walls.style != 1 or wall.kind != LobangWall.Kind.BRICK:
		return false
	return not (wall.has_method("cement") and wall.cement() and wall.cure_stage() == 0)


## A wall that grows back covers its own rubble, splash and any bricks lying where it stands.
func _clear_debris(wall: LobangWall) -> void:
	var id := wall.get_instance_id()
	var areas: Array[Rect2] = []
	for piece in _footprint(wall):
		areas.append(_a(piece).grow(2.0))
	_rubble = _rubble.filter(func(r: Dictionary) -> bool: return r.get("wall", 0) != id)
	_splashes = _splashes.filter(func(s: Dictionary) -> bool: return s.wall != id)
	_rest = _rest.filter(func(c: Dictionary) -> bool: return not areas.any(func(a: Rect2) -> bool: return a.has_point(c.at)))


static func _footprint(wall: LobangWall) -> Array[Rect2]:
	if wall.has_method("footprint"):
		return wall.footprint()
	return wall.pieces


## Each wall piece keeps its own wobble and pore pattern.
static func _seed(piece: Rect2) -> int:
	return int(piece.position.x * 7.0 + piece.position.y * 13.0) % 97


## Flying bricks that stop (hit a wall, a player, or run out) stay on the floor where they stopped.
func _track_fragments() -> void:
	var now := {}
	for frag: Dictionary in m.debris.fragments:
		if not frag.has("art_id"):
			_frag_count += 1
			frag["art_id"] = _frag_count
			frag["art_kind"] = _broken_kind_near(frag.pos)
		now[frag.art_id] = true
		_frag_last[frag.art_id] = {"pos": frag.pos, "kind": frag.art_kind}
	for id in _frag_last.keys():
		if not now.has(id):
			var last: Dictionary = _frag_last[id]
			_rest.append({"kind": last.kind, "at": ((last.pos as Vector2) * 0.5).round(), "v": int(id) % 4})
			_frag_last.erase(id)
	if _rest.size() > REST_MAX:
		_rest = _rest.slice(_rest.size() - REST_MAX)


func _broken_kind_near(point: Vector2) -> String:
	var best := "cement"
	var best_d := INF
	for b in _just_broken:
		var r: Rect2 = b.rect
		var d := point.distance_to(point.clamp(r.position, r.end))
		if d < best_d:
			best_d = d
			best = b.kind
	return best


## Small / medium / large BANG by blast radius. A BANG! smaller than any fighter's own (under 60) is someone knocked
## into a wall (wall-rules prototype, 12-09): nobody charged it, so it gets the medium word and sound.
static func _bang_size(caption: String, radius: float) -> String:
	if caption == "BANG!" and radius < 60.0:
		return "M"
	return "S" if radius < 95.0 else ("M" if radius < 145.0 else "L")


func _near_pit(point: Vector2) -> bool:
	for pit: Rect2 in arena.pits:
		if pit.grow(30.0).has_point(point):
			return true
	return false


# ---------------------------------------------------------------- sheets

func _sheet(name: String) -> Dictionary:
	if _sheets.has(name):
		return _sheets[name]
	var found := {}
	var dir := DirAccess.open(IMG)
	if dir != null:
		for file in dir.get_files():
			var base := file.trim_suffix(".import")
			# name_WxH_Nf.png exactly (so "idle" doesn't pick up "idle_long").
			if base.begins_with(name + "_") and base.ends_with(".png") and base.substr(name.length() + 1).split("_").size() == 2:
				var parts := base.trim_suffix(".png").split("_")
				var frames := int(parts[parts.size() - 1].trim_suffix("f"))
				var size := parts[parts.size() - 2].split("x")
				found = {"tex": load(IMG + base), "w": int(size[0]), "h": int(size[1]), "n": frames}
				break
	_sheets[name] = found
	return found


## Draws frame `index` of a sheet with its top-left at `at` (art pixels), mirrored when `flip`.
func _frame(ci: CanvasItem, name: String, index: int, at: Vector2, flip := false, tint := Color.WHITE) -> void:
	var s := _sheet(name)
	if s.is_empty():
		return
	var i := clampi(index, 0, s.n - 1)
	var src := Rect2(i * s.w, 0, s.w, s.h)
	if flip:
		ci.draw_set_transform(Vector2(at.x + s.w, at.y), 0.0, Vector2(-1, 1))
		ci.draw_texture_rect_region(s.tex, Rect2(0, 0, s.w, s.h), src, tint)
		ci.draw_set_transform(Vector2.ZERO)
	else:
		ci.draw_texture_rect_region(s.tex, Rect2(at, Vector2(s.w, s.h)), src, tint)


## Draws frame `index` of sheet `name`'s layout from `tex` (e.g. its white silhouette).
func _frame_tex(ci: CanvasItem, tex: Texture2D, name: String, index: int, at: Vector2, flip: bool, tint: Color) -> void:
	var s := _sheet(name)
	if s.is_empty() or tex == null:
		return
	var src := Rect2(clampi(index, 0, s.n - 1) * s.w, 0, s.w, s.h)
	if flip:
		ci.draw_set_transform(Vector2(at.x + s.w, at.y), 0.0, Vector2(-1, 1))
		ci.draw_texture_rect_region(tex, Rect2(0, 0, s.w, s.h), src, tint)
		ci.draw_set_transform(Vector2.ZERO)
	else:
		ci.draw_texture_rect_region(tex, Rect2(at, Vector2(s.w, s.h)), src, tint)


# ---------------------------------------------------------------- small pixel helpers (art pixels)

func _r(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	if w <= 0 or h <= 0:
		return
	ci.draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), c)


func _rows(ci: CanvasItem, rows: Array, x: float, y: float, alpha := 1.0) -> void:
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			var ch := row[i]
			if ch != ".":
				ci.draw_rect(Rect2(roundf(x) + i, roundf(y) + j, 1, 1), Color(COL[ch], alpha))


func _text(ci: CanvasItem, text: String, x: float, y: float, c: Color) -> void:
	var cx := roundf(x)
	for ch in text.to_upper():
		var glyph: String = FONT.get(ch, FONT[" "])
		var rows := glyph.split(" ")
		for j in rows.size():
			for i in rows[j].length():
				if rows[j][i] == "#":
					ci.draw_rect(Rect2(cx + i, roundf(y) + j, 1, 1), c)
		cx += 4


static func _text_w(text: String) -> int:
	return text.length() * 4 - 1


func _ring(ci: CanvasItem, center: Vector2, radius: float, c: Color, start := 0.0, sweep := TAU, dash := 0) -> void:
	var n := maxi(24, int(radius * 8.0 * sweep / TAU))
	var seen := {}
	for s in n:
		if dash > 0 and (s / dash) % 2 == 1:
			continue
		var a := start + sweep * s / n
		var p := (center + Vector2.from_angle(a) * radius).round()
		if seen.has(p):
			continue
		seen[p] = true
		ci.draw_rect(Rect2(p, Vector2.ONE), c)


func _ellipse(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(floori(cy - ry), ceili(cy + ry) + 1):
		var t := (y + 0.5 - cy) / ry
		if absf(t) > 1.0:
			continue
		var half := rx * sqrt(1.0 - t * t)
		var x0 := roundf(cx - half)
		var x1 := roundf(cx + half)
		if x1 > x0:
			ci.draw_rect(Rect2(x0, y, x1 - x0, 1), c)


## World rect -> art pixel rect.
static func _a(r: Rect2) -> Rect2:
	return Rect2((r.position * 0.5).round(), (r.size * 0.5).round())


# ---------------------------------------------------------------- floor (built once per map into a texture)

func _build_floor() -> void:
	var fl := _a(arena.floor_rect)
	# The restless planet (v3.5): alien soil in a rock frame, wide enough to fill the screen round the map.
	var planet := _planet()
	var mg := Planet.MARGIN if planet else M
	var w := int(fl.size.x) + 2 * mg
	var h := int(fl.size.y) + 2 * mg
	var ox := int(fl.position.x) - mg
	var oy := int(fl.position.y) - mg
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(COL.bg)
	if planet:
		Planet.paint_ground(img, Rect2i(mg, mg, int(fl.size.x), int(fl.size.y)))
	else:
		# Floor: 16-pixel tiles in two shades, a faint dot at each corner.
		for ty in range(0, int(fl.size.y), 16):
			for tx in range(0, int(fl.size.x), 16):
				var c: Color = COL.floor if ((tx + ty) / 16) % 2 else COL.floor2
				img.fill_rect(Rect2i(mg + tx, mg + ty, mini(16, int(fl.size.x) - tx), mini(16, int(fl.size.y) - ty)), c)
				img.set_pixel(mg + tx, mg + ty, COL.dot)
	var to_img := func(r: Rect2) -> Rect2i:
		var a := _a(r)
		return Rect2i(int(a.position.x) - ox, int(a.position.y) - oy, int(a.size.x), int(a.size.y))
	# Gold vaults: dark gold tiles, dotted inner edge, gold corner brackets, VAULT n.
	var k := 0
	for court: Rect2 in arena.courts:
		var r: Rect2i = to_img.call(court)
		if planet:
			# A crash site (the space comic's scene): the wreck skidded in from the nearer side of the map.
			Planet.crash_site(img, r, 1 if court.get_center().x > arena.center.x else -1, k * 17 + 3)
			k += 1
			continue
		for yy in range(0, r.size.y, 8):
			for xx in range(0, r.size.x, 8):
				img.fill_rect(Rect2i(r.position.x + xx, r.position.y + yy, mini(8, r.size.x - xx), mini(8, r.size.y - yy)), Color("#211d14") if ((xx + yy) / 8) % 2 else Color("#1d1a12"))
		for i in range(2, r.size.x - 2, 2):
			_blend(img, r.position.x + i, r.position.y + 2, Color(COL.O, 0.6))
			_blend(img, r.position.x + i, r.end.y - 3, Color(COL.O, 0.6))
		for i in range(2, r.size.y - 2, 2):
			_blend(img, r.position.x + 2, r.position.y + i, Color(COL.O, 0.6))
			_blend(img, r.end.x - 3, r.position.y + i, Color(COL.O, 0.6))
		for corner in [[r.position.x + 1, r.position.y + 1, 1, 1], [r.end.x - 2, r.position.y + 1, -1, 1], [r.position.x + 1, r.end.y - 2, 1, -1], [r.end.x - 2, r.end.y - 2, -1, -1]]:
			for i in 6:
				_blend(img, corner[0] + corner[2] * i, corner[1], COL.G)
				_blend(img, corner[0], corner[1] + corner[3] * i, COL.G)
		var label := "VAULT %d" % (k + 1) if arena.courts.size() > 1 else "PARTS"
		_img_text(img, label, r.position.x + (r.size.x - _text_w(label)) / 2, r.position.y + 5 if court.get_center().y < arena.center.y else r.end.y - 10, Color(COL.O, 0.75))
		k += 1
	# Homes: team colour, dashed edge, name. With the space cast on (12-10) the home is the comic thread's launch deck
	# (scene.py home(), _deck): muted team-tinted steel plates, seams every 12, halftone dots, a yellow-black hazard edge,
	# a dotted team line and corner lights. The rocket on it is drawn every frame (_draw_rockets), since it grows as parts are banked.
	for t in arena.homes.size():
		var r: Rect2i = to_img.call(arena.homes[t])
		var tm: Dictionary = TEAMS[t]
		if SpaceCast.on:
			_deck(img, r, tm)
			# The name only where the rocket leaves room for it (tall homes); a wide home is all rocket.
			if r.size.y < ROCKET_SIZE.y + 16:
				continue
		else:
			for yy in r.size.y:
				for xx in r.size.x:
					_blend(img, r.position.x + xx, r.position.y + yy, Color(tm.E, 0.55))
			for i in range(0, r.size.x, 3):
				_blend(img, r.position.x + i, r.position.y, Color(tm.M, 0.8))
				_blend(img, r.position.x + i, r.end.y - 1, Color(tm.M, 0.8))
			for i in range(0, r.size.y, 3):
				_blend(img, r.position.x, r.position.y + i, Color(tm.M, 0.8))
				_blend(img, r.end.x - 1, r.position.y + i, Color(tm.M, 0.8))
		var label := "ORANGE" if t else "BLUE"
		# On the edge away from the middle, so the player standing at the spawn doesn't hide it.
		var label_y: int = r.end.y - 10 if r.get_center().y > to_img.call(Rect2(arena.center, Vector2.ZERO)).position.y else r.position.y + 5
		_img_text(img, label, r.position.x + (r.size.x - _text_w(label)) / 2, label_y, Color(tm.L, 0.8))
	# Speed strips: cyan chevrons; belts (they carry gold) get gold edges and gold squares between the chevrons.
	for strip in arena.strips:
		if strip.get("belt", false):
			continue  # belts are drawn every frame (they move), see _draw_belt
		var r: Rect2i = to_img.call(strip.rect)
		var d: Vector2 = strip.dir
		img.fill_rect(r, Color("#1a2f40"))
		img.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, 1), Color("#2c4f69"))
		img.fill_rect(Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), Color("#122230"))
		var horiz := d.x != 0.0
		var span := (r.size.y if horiz else r.size.x) - 6
		var length := r.size.x if horiz else r.size.y
		var half := span / 2
		for base in range(6, length - 4, 12):
			for j in span:
				var lean := int((half - absi(j - half)) * 0.6)
				for t in 2:
					var along := base + lean + t if (d.x > 0 or d.y > 0) else length - 1 - (base + lean + t)
					var c: Color = COL.w if absi(j - half) < 1 else COL.u
					if horiz:
						_blend(img, r.position.x + along, r.position.y + 3 + j, Color(c, 0.85))
					else:
						_blend(img, r.position.x + 3 + j, r.position.y + along, Color(c, 0.85))
			if strip.get("belt", false):
				var cx := r.position.x + (base + 9 if (d.x > 0 or d.y > 0) else length - 1 - base - 9) if horiz else r.position.x + r.size.x / 2
				var cy := r.position.y + r.size.y / 2 if horiz else r.position.y + (base + 9 if d.y > 0 else length - 1 - base - 9)
				img.fill_rect(Rect2i(cx - 1, cy - 1, 3, 3), COL.G)
		if strip.get("belt", false):
			for i in r.size.x:
				img.set_pixel(r.position.x + i, r.position.y, COL.O)
				img.set_pixel(r.position.x + i, r.end.y - 1, COL.O)
			for i in r.size.y:
				img.set_pixel(r.position.x, r.position.y + i, COL.O)
				img.set_pixel(r.end.x - 1, r.position.y + i, COL.O)
	# Change slots: a dark plate with corner notches.
	for pair in arena.slot_pairs:
		for point: Vector2 in pair.points:
			var x := int(roundf(point.x * 0.5)) - ox - 7
			var y := int(roundf(point.y * 0.5)) - oy - 7
			for yy in 14:
				for xx in 14:
					_blend(img, x + xx, y + yy, Color(K, 0.35))
			for c in [[0, 0], [11, 0], [0, 11], [11, 11]]:
				for i in 3:
					_blend(img, x + c[0] + i, y + c[1], Color(COL.s, 0.5))
					_blend(img, x + c[0] + (2 if c[0] else 0), y + c[1] + i, Color(COL.s, 0.5))
	# Pits: lava (12-10, art_lava.gd), or the old moat with a stone back wall at the top, fading to black.
	_lava_bubbles.clear()
	_lava_sprite.visible = false
	if Lava.on and not arena.pits.is_empty():
		var rects: Array = []
		for pit: Rect2 in arena.pits:
			rects.append(to_img.call(pit))
		var baked: Dictionary = Lava.bake(img, rects)
		_lava_sprite.texture = ImageTexture.create_from_image(baked.mask)
		(_lava_sprite.material as ShaderMaterial).set_shader_parameter("layered", 1.0 if Lava.layers else 0.0)
		_lava_sprite.position = Vector2(ox, oy) * 2.0
		_lava_sprite.visible = true
		for b: Array in baked.bubbles:
			_lava_bubbles.append([Vector2(b[0]) + Vector2(ox, oy), b[1]])
	var pit_mask := {}
	for pit: Rect2 in (arena.pits if not _lava_sprite.visible else []):
		var r: Rect2i = to_img.call(pit)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				pit_mask[Vector2i(x, y)] = true
	for p: Vector2i in pit_mask:
		var d := 0
		while d < 8 and pit_mask.has(p - Vector2i(0, d + 1)):
			d += 1
		var c: Color = Color("#1b2533") if d < 5 else (Color("#0c121b") if d < 7 else COL.pitIn)
		if d >= 1 and d < 5 and (d == 3 or (p.x + (0 if d < 3 else 4)) % 8 == 0):
			c = Color("#121a26")
		if d == 1:
			c = Color("#243041")
		if d >= 5 and (not pit_mask.has(p + Vector2i.LEFT) or not pit_mask.has(p + Vector2i.RIGHT)):
			c = Color("#0f1520")
		if not pit_mask.has(p + Vector2i.UP):
			c = K
		_put(img, p.x, p.y, c)
	for p: Vector2i in pit_mask:
		for n in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Vector2i = p + n
			if not pit_mask.has(q):
				_put(img, q.x, q.y, COL.pitRim)
	# Outer steel frame (the planet has a cliff instead, painted with the ground).
	if planet:
		_floor_sprite.texture = ImageTexture.create_from_image(img)
		_floor_sprite.position = Vector2(ox, oy) * 2.0
		return
	_img_steel(img, M - 8, M - 8, w - 2 * M + 16, 8)
	_img_steel(img, M - 8, h - M, w - 2 * M + 16, 8)
	_img_steel(img, M - 8, M - 8, 8, h - 2 * M + 16)
	_img_steel(img, w - M, M - 8, 8, h - 2 * M + 16)
	_floor_sprite.texture = ImageTexture.create_from_image(img)
	_floor_sprite.position = Vector2(ox, oy) * 2.0


# ---------------------------------------------------------------- the restless planet (v3.5)
## Lava eruptions and cargo pods (gameplay/hazards.gd) drawn with art_planet.gd.
const GEYSER_LIFE := 0.55
const ERUPT_SPURT := 0.3   ## a small spurt this often while a pit erupts
var _spurt_slot := {}
var _sizzling := {}
const LAVA_SPLASH_LIFE := 0.45
const IMPACT_LIFE := 0.6
const POD_HOT := 1.6
const POD_SCORCH := 8.0
var _geysers: Array[Dictionary] = []
var _lava_splashes: Array[Dictionary] = []
var _impacts: Array[Dictionary] = []
## Pods that came down this match: wall id -> {t, rect (art px)}.
var _pod_landed := {}


func _on_erupted(_group: Rect2) -> void:
	_play("erupt", 1.0, -3.0)


## Each blob leaves with a full lava column (the eruption goes on for hazards.erupt_time).
func _on_lava_thrown(from: Vector2) -> void:
	_geysers.append({"at": (from * 0.5).round(), "t": _clock, "seed": randi() % 997, "size": 1.0})
	_play("erupt", randf_range(1.05, 1.3), -10.0)


func _on_lava_landed(at: Vector2) -> void:
	_lava_splashes.append({"at": (at * 0.5).round(), "t": _clock, "seed": randi() % 997})
	_play("lava_splat", randf_range(0.9, 1.1), -6.0)


func _on_cargo_landed(wall: LobangWall) -> void:
	var r := _a(wall.pieces[0])
	_pod_landed[wall.get_instance_id()] = {"t": _clock, "rect": r}
	_impacts.append({"rect": r, "t": _clock, "seed": randi() % 997})
	_play("pod_land", 1.0, -3.0)


## Floor level (under walls and people): puddles, a rumbling pit, scorch round fresh pods, shadows and landing marks.
func _draw_planet_floor(ci: CanvasItem) -> void:
	var hz = m.get("hazards")
	if hz == null or not _planet():
		return
	if not m.playing and hz.clock == 0.0:
		_pod_landed.clear()
	for sp in hz.splats:
		Planet.puddle(ci, ((sp.at as Vector2) * 0.5).round(), float(sp.get("r", hz.blob_radius)) * 0.5, sp.age / sp.life, int(sp.seed) % 997,
				float(sp.get("angle", 0.0)), float(sp.get("stretch", 1.0)))
	for r in hz.rumbles:
		var pieces := []
		for pr: Rect2 in hz._pit_pieces(r.pit):
			pieces.append(_a(pr))
		if not pieces.is_empty():
			Planet.rumble(ci, pieces, 1.0 - r.left / r.total, _clock, int(r.pit.position.x))
	# An erupting pit keeps boiling hard (it eases off over its last second) and spits small spurts in between.
	for e in hz.eruptions:
		var pieces := []
		for pr: Rect2 in hz._pit_pieces(e.pit):
			pieces.append(_a(pr))
		if pieces.is_empty():
			continue
		Planet.rumble(ci, pieces, clampf(e.left, 0.0, 1.0), _clock, int(e.pit.position.x))
		var slot := int(_clock / ERUPT_SPURT)
		var key := int(e.pit.position.x) * 7919 + int(e.pit.position.y)
		if _spurt_slot.get(key, -1) != slot and e.left > 0.5:
			_spurt_slot[key] = slot
			var pr: Rect2 = pieces[randi() % pieces.size()]
			var at := Vector2(randf_range(pr.position.x + 3, pr.end.x - 3), randf_range(pr.position.y + 3, pr.end.y - 3)).round()
			_geysers.append({"at": at, "t": _clock, "seed": randi() % 997, "size": randf_range(0.3, 0.5)})
	for id in _pod_landed.keys():
		var landed: Dictionary = _pod_landed[id]
		var k := (_clock - float(landed.t)) / POD_SCORCH
		if k >= 1.0:
			continue
		Planet.scorch(ci, landed.rect, k)
	for pl: LobangPlayer in m.players:
		if pl.floor_slow < 1.0:
			Planet.sizzle_glow(ci, (pl.position * 0.5).round(), _clock)
	for f in hz.falling:
		Planet.pod_warning(ci, _a(f.rect), f.t / f.total, _clock)
	for b in hz.blobs:
		Planet.target(ci, ((b.to as Vector2) * 0.5).round(), float(b.get("r", hz.blob_radius)) * 0.5, b.t / b.total, _clock)
	_impacts = _impacts.filter(func(e: Dictionary) -> bool: return _clock - e.t < IMPACT_LIFE)
	for e in _impacts:
		Planet.pod_impact(ci, e.rect, (_clock - e.t) / IMPACT_LIFE, e.seed)


## Above everything: lava columns, blobs in the air, pods coming down, splashes.
func _draw_planet_top(ci: CanvasItem) -> void:
	var hz = m.get("hazards")
	if hz == null or not _planet():
		return
	_geysers = _geysers.filter(func(e: Dictionary) -> bool: return _clock - e.t < GEYSER_LIFE)
	for g in _geysers:
		Planet.geyser(ci, g.at, (_clock - g.t) / GEYSER_LIFE, g.seed, g.get("size", 1.0))
	for b in hz.blobs:
		var now: Array = LobangHazards.blob_at(b)
		var trail := []
		for i in range(1, 7):
			var past: Dictionary = b.duplicate()
			past.t = maxf(0.0, b.t - i * 0.03)
			var at: Array = LobangHazards.blob_at(past)
			trail.append(((at[0] as Vector2) * 0.5 - Vector2(0, float(at[1]) * 0.5)).round())
		Planet.blob(ci, ((now[0] as Vector2) * 0.5).round(), float(now[1]) * 0.5, trail, _clock, float(b.get("r", hz.blob_radius)) / hz.blob_radius)
	for f in hz.falling:
		var k: float = f.t / f.total
		Planet.pod_falling(ci, _a(f.rect), pow(1.0 - k, 2.0) * 230.0, _clock)
	_lava_splashes = _lava_splashes.filter(func(e: Dictionary) -> bool: return _clock - e.t < LAVA_SPLASH_LIFE)
	for sp in _lava_splashes:
		Planet.splash(ci, sp.at, (_clock - sp.t) / LAVA_SPLASH_LIFE, sp.seed)
	# Someone wading through hot lava (slowed): steam and embers off their feet, a sizzle as they step in.
	for i in m.players.size():
		var pl: LobangPlayer = m.players[i]
		var hot: bool = pl.floor_slow < 1.0
		if hot and not _sizzling.get(i, false):
			_play("lava_splat", 1.5, -12.0)
		_sizzling[i] = hot
		if hot:
			Planet.sizzle(ci, (pl.position * 0.5).round(), _clock, i * 31)


## The planet look (v3.5) comes with the space cast.
static func _planet() -> bool:
	return Planet.on and SpaceCast.on


func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


func _blend(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	img.set_pixel(x, y, img.get_pixel(x, y).blend(c))


func _img_text(img: Image, text: String, x: int, y: int, c: Color) -> void:
	var cx := x
	for ch in text.to_upper():
		var rows: PackedStringArray = (FONT.get(ch, FONT[" "]) as String).split(" ")
		for j in rows.size():
			for i in rows[j].length():
				if rows[j][i] == "#":
					_blend(img, cx + i, y + j, c)
		cx += 4


static func _sp() -> Dictionary:
	return STEEL_A if Cement.look >= 1 else COL


func _img_steel(img: Image, x: int, y: int, w: int, h: int) -> void:
	var P := _sp()
	img.fill_rect(Rect2i(x, y, w, h), K)
	img.fill_rect(Rect2i(x + 1, y + 1, w - 2, h - 2), P.sMain)
	if w >= h:
		img.fill_rect(Rect2i(x + 1, y + 1, w - 2, 1), P.sTop)
		for i in range(16, w - 2, 16):
			img.fill_rect(Rect2i(x + i, y + 2, 1, h - 3), P.sSeam)
	else:
		img.fill_rect(Rect2i(x + 1, y + 1, 1, h - 2), P.sTop)
		for i in range(16, h - 2, 16):
			img.fill_rect(Rect2i(x + 2, y + i, w - 3, 1), P.sSeam)


# ---------------------------------------------------------------- walls and pieces (art pixels, drawn every frame)

func _steel(ci: CanvasItem, x: float, y: float, w: float, h: float) -> void:
	var P := _sp()
	_r(ci, x, y, w, h, K)
	var fh := clampf(floorf(h / 3.0), 2.0, 5.0)
	if Cement.look >= 2:
		fh = Cement.front_height(Rect2(x, y, w, h))
	_r(ci, x + 1, y + 1, w - 2, h - 2 - fh, P.sMain)
	_r(ci, x + 1, y + 1, w - 2, 1, P.sTop)
	_r(ci, x + 1, y + h - 1 - fh, w - 2, fh, P.sFront)
	_r(ci, x + 1, y + h - 1 - fh, w - 2, 1, P.sSeam)
	if w >= h:
		for i in range(16, int(w) - 2, 16):
			_r(ci, x + i, y + 2, 1, maxf(1.0, h - 3 - fh), P.sSeam)
	else:
		for i in range(16, int(h - fh) - 2, 16):
			_r(ci, x + 2, y + i, w - 4, 1, P.sSeam)
	if w >= 6 and h >= 6:
		_r(ci, x + 2, y + 2, 1, 1, P.rivet)
		_r(ci, x + w - 3, y + 2, 1, 1, P.rivet)
		if Cement.look >= 1 and h - fh >= 7:
			_r(ci, x + 2, y + h - 3 - fh, 1, 1, P.rivet)
			_r(ci, x + w - 3, y + h - 3 - fh, 1, 1, P.rivet)


## Every breakable wall is cement (user 12-09). With the cement rules in the game the wall says its stage; without them
## a brick wall is drawn dry and a thick wall hard, the way they start a map. The drawing is in art/art_cement.gd.
func _draw_cement(ci: CanvasItem, wall: LobangWall, r: Rect2) -> void:
	var stage := 2 if wall.kind == LobangWall.Kind.THICK else 1
	var progress := 1.0
	var soon := false
	if wall.has_method("cement") and wall.cement():
		stage = wall.cure_stage()
		progress = wall.cure_progress()
		soon = wall.hardening_soon()
	Cement.draw(ci, r, stage, progress, wall.hp, soon, _clock, _seed(r))


## A grate in a wall (the small one squeezes through): an iron block as tall as the wall, a dark opening and two bars
## from top to bottom like a cell door (user 12-09). The bars bow apart while the small one is inside.
const GRATE := {
	"frame": Color("#3c4b5d"), "top": Color("#5f7389"), "front": Color("#2c3a4a"), "lip": Color("#475b70"),
	"hole": Color("#04070b"), "hole_top": Color("#0c141e"), "bar": Color("#a9bfd4"), "bar_top": Color("#e2ecf6"),
}


func _draw_grate(ci: CanvasItem, wall: LobangWall, r: Rect2) -> void:
	var box := wall.pieces[0]
	for piece in wall.pieces:
		box = box.merge(piece)
	var horiz := box.size.x >= box.size.y
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	var fh := Cement.front_height(r)
	var spread := 0.0
	for player: LobangPlayer in m.players:
		if player.get("squeezes") == true and r.grow(2.0).has_point(player.position * 0.5):
			spread = 1.0
	if Walls.style == 1:
		Walls.vent(ci, r, spread, horiz, _clock)
		return
	_r(ci, x, y, w, h, K)
	_r(ci, x + 1, y + 1, w - 2, h - 2 - fh, GRATE.frame)
	_r(ci, x + 1, y + 1, w - 2, 1, GRATE.top)
	var hx := x + 2
	var hy := y + 2
	var hw := w - 4
	var hh := h - 4 - fh
	_r(ci, hx, hy, hw, hh, GRATE.hole)
	_r(ci, hx, hy, hw, 1, GRATE.hole_top)
	var bars := [roundf(hw / 3.0 - 0.5), roundf(2.0 * hw / 3.0 - 0.5)]
	for k in 2:
		for j in int(hh):
			var mid := absf(j + 0.5 - hh / 2.0) < hh / 3.0
			var off := (-spread if k == 0 else spread) if mid else 0.0
			_r(ci, hx + bars[k] + off, hy + j, 1, 1, GRATE.bar_top if j == 0 else GRATE.bar)
	var fy := y + h - 1 - fh
	_r(ci, x + 1, fy, w - 2, fh, GRATE.front)
	_r(ci, x + 1, fy, w - 2, 1, GRATE.lip)
	if horiz:
		# In a wall you pass up and down, the front face is open too.
		_r(ci, x + 2, fy + 1, w - 4, fh - 2, GRATE.hole)
		for bx: float in bars:
			_r(ci, hx + bx, fy + 1, 1, fh - 2, GRATE.bar)


## A broken wall about to grow back: its outline blinks and wet cement rises in it.
func _draw_pour(ci: CanvasItem, wall: LobangWall) -> void:
	var warn: float = wall.get_script().get_script_constant_map().get("REGROW_WARNING", 2.0)
	var left: float = wall.get("regrow_left")
	var fill := 1.0 if left <= 0.0 else 1.0 - left / warn
	for piece in wall.pieces:
		Cement.draw_pour(ci, _a(piece), fill, _clock, _seed(piece))
	var grates = wall.get("grates")
	if grates != null:
		for grate: Rect2 in grates:
			_dashed(ci, _a(grate), Color(Cement.SHEEN, 0.7))


static func _pouring(wall: LobangWall) -> bool:
	if wall.alive:
		return false
	var left = wall.get("regrow_left")
	if left == null or left < 0.0:
		return false
	return left <= wall.get_script().get_script_constant_map().get("REGROW_WARNING", 2.0)


func _crate(ci: CanvasItem, x: float, y: float, w: float, h: float) -> void:
	var P: Dictionary = CRATE_A if Cement.look >= 1 else COL
	var fh := 3.0 if Cement.look < 2 else Cement.front_height(Rect2(x, y, w, h))
	_r(ci, x, y, w, h, K)
	_r(ci, x + 1, y + 1, w - 2, h - 2, P.c)
	_r(ci, x + 1, y + h - 1 - fh, w - 2, fh, P.Cc)
	_r(ci, x + 1, y + 1, w - 2, 1, P.get("top", Color("#d6c3a6")))
	_r(ci, x + 1, y + floorf((h - 3) / 2.0), w - 2, 1, P.n)
	for i in int(w) - 4:
		var yy := roundf(i / maxf(1.0, w - 5) * (h - 7))
		_r(ci, x + 2 + i, y + 2 + yy, 1, 1, P.Cc)
		_r(ci, x + w - 3 - i, y + 2 + yy, 1, 1, P.Cc)
	for c in [[2, 2], [w - 3, 2], [2, h - 5], [w - 3, h - 5]]:
		_r(ci, x + c[0], y + c[1], 1, 1, P.n)
	Cement.lamps(ci, Rect2(x, y, w, h), 1, 1)


## Low wall (serving hatch): posts and a rail, so you can see the floor behind it.
func _low(ci: CanvasItem, x: float, y: float, w: float, h: float) -> void:
	_r(ci, x + 1, y + h, w, 1, Color(0, 0, 0, 0.35))
	if Cement.look >= 1:
		_low_a(ci, x, y, w, h)
		return
	if w >= h:
		var ry := y + floorf(h / 2.0) - 2
		var xx := x
		while xx < x + w:
			_r(ci, xx, ry - 1, 3, 6, K)
			_r(ci, xx + 1, ry, 1, 4, Color("#7d8ea3"))
			xx += 6
		_r(ci, x, ry - 1, w, 3, K)
		_r(ci, x, ry, w, 1, Color("#c3cfdc"))
	else:
		var yy := y
		while yy < y + h:
			_r(ci, x + floorf(w / 2.0) - 2, yy, 4, 3, K)
			_r(ci, x + floorf(w / 2.0) - 1, yy + 1, 2, 1, Color("#7d8ea3"))
			yy += 6
		var rx := x + floorf(w / 2.0) - 1
		_r(ci, rx - 1, y, 3, h, K)
		_r(ci, rx, y, 1, h, Color("#c3cfdc"))


## A and later: a railing you see the floor through, with a thick bright top rail and stubby posts, so it doesn't read
## as a thin steel wall.
func _low_a(ci: CanvasItem, x: float, y: float, w: float, h: float) -> void:
	if w >= h:
		var ry := y + floorf(h / 2.0) - 3
		var xx := x + 1
		while xx < x + w - 2:
			_r(ci, xx, ry, 4, 7, K)
			_r(ci, xx + 1, ry + 1, 2, 5, LOW_A.post)
			_r(ci, xx + 1, ry + 5, 2, 1, Color(LOW_A.post).darkened(0.35))
			xx += 8
		_r(ci, x + 1, ry - 1, w - 2, 4, K)
		_r(ci, x + 2, ry, w - 4, 2, LOW_A.rail2)
		_r(ci, x + 2, ry, w - 4, 1, LOW_A.rail)
	else:
		var rx := x + floorf(w / 2.0) - 2
		var yy := y + 1
		while yy < y + h - 2:
			_r(ci, rx - 2, yy, 8, 4, K)
			_r(ci, rx - 1, yy + 1, 6, 2, LOW_A.post)
			yy += 8
		_r(ci, rx - 1, y + 1, 4, h - 2, K)
		_r(ci, rx, y + 2, 2, h - 4, LOW_A.rail2)
		_r(ci, rx, y + 2, 1, h - 4, LOW_A.rail)


func _barrel(ci: CanvasItem, cx: float, cy: float) -> void:
	var x := cx - 5
	var y := cy - 12
	_ellipse(ci, cx + 0.5, cy + 0.5, 6, 1.6, Color(0, 0, 0, 0.35))
	_r(ci, x, y + 1, 11, 12, K)
	_r(ci, x + 1, y, 9, 13, K)
	_r(ci, x + 1, y + 2, 9, 10, COL.r)
	_r(ci, x + 1, y + 2, 2, 10, COL.R)
	_r(ci, x + 8, y + 2, 2, 10, COL.x)
	_r(ci, x + 1, y + 4, 9, 1, COL.x)
	_r(ci, x + 1, y + 9, 9, 1, COL.x)
	_r(ci, x + 1, y + 5, 9, 3, COL.h)
	for j in 3:
		for i in 9:
			if (i + j) % 4 == 0:
				_r(ci, x + 1 + i, y + 5 + j, 1, 1, K)
	_r(ci, x + 2, y + 1, 7, 1, COL.R)
	_r(ci, x + 4, y, 1, 1, COL.s)


## Corner door panel: steel with yellow-black ends.
func _door(ci: CanvasItem, r: Rect2) -> void:
	var P := _merged_steel()
	_r(ci, r.position.x, r.position.y, r.size.x, r.size.y, K)
	_r(ci, r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, Color("#5f7590") if Cement.look < 1 else Color(P.sMain).lightened(0.12))
	_r(ci, r.position.x + 1, r.position.y + 1, r.size.x - 2, 1, P.sTop)
	var horiz := r.size.x >= r.size.y
	for i in 6:
		var c: Color = P.h if (i >> 1) % 2 == 0 else K
		if horiz:
			_r(ci, r.position.x + 1 + i, r.position.y + 1, 1, r.size.y - 2, c)
			_r(ci, r.end.x - 2 - i, r.position.y + 1, 1, r.size.y - 2, c)
		else:
			_r(ci, r.position.x + 1, r.position.y + 1 + i, r.size.x - 2, 1, c)
			_r(ci, r.position.x + 1, r.end.y - 2 - i, r.size.x - 2, 1, c)
	if horiz:
		_r(ci, r.position.x + 8, r.position.y + floorf(r.size.y / 2.0), r.size.x - 16, 1, P.sFront)
	else:
		_r(ci, r.position.x + floorf(r.size.x / 2.0), r.position.y + 8, 1, r.size.y - 16, P.sFront)


static func _merged_steel() -> Dictionary:
	var d := COL.duplicate()
	if Cement.look >= 1:
		d.merge(STEEL_A, true)
	return d


func _dashed(ci: CanvasItem, r: Rect2, c: Color) -> void:
	for i in range(0, int(r.size.x), 2):
		_r(ci, r.position.x + i, r.position.y, 1, 1, c)
		_r(ci, r.position.x + i, r.end.y - 1, 1, 1, c)
	for i in range(0, int(r.size.y), 2):
		_r(ci, r.position.x, r.position.y + i, 1, 1, c)
		_r(ci, r.end.x - 1, r.position.y + i, 1, 1, c)


## Standing-wall art (user 12-10). Returns false for what it leaves to the old art (a wet cement wall, the old gate).
func _draw_standing(ci: CanvasItem, wall: LobangWall, r: Rect2) -> bool:
	match wall.kind:
		LobangWall.Kind.STEEL:
			Walls.steel(ci, r)
		LobangWall.Kind.BRICK:
			if not _is_glass(wall):
				return false
			Walls.glass(ci, r, _clock, _seed(r))
		LobangWall.Kind.THICK:
			Walls.thick(ci, r, wall.hp, _seed(r))
		LobangWall.Kind.CRATE:
			if _planet():
				var landed: Dictionary = _pod_landed.get(wall.get_instance_id(), {})
				var heat := 0.0 if landed.is_empty() else clampf(1.0 - (_clock - float(landed.t)) / POD_HOT, 0.0, 1.0)
				Planet.pod(ci, r, heat, int(_clock * 2.0 + _seed(r) * 0.1) % 2 == 0)
			else:
				Walls.crate(ci, r)
		LobangWall.Kind.SWING:
			Walls.door(ci, r)
		_:
			return false
	return true


func _draw_wall(ci: CanvasItem, wall: LobangWall) -> void:
	var grates = wall.get("grates")
	if grates != null:
		for grate: Rect2 in grates:
			_draw_grate(ci, wall, _a(grate))
	for index in wall.pieces.size():
		_draw_piece(ci, wall, index)


## One piece of a wall. The actors pass sorts piece by piece, so a wall made of many pieces (the ring round a home)
## no longer covers the heads of people standing just south of its northern pieces (seen on a slam, 12-09).
func _draw_piece(ci: CanvasItem, wall: LobangWall, index: int) -> void:
	if index < wall.pieces.size() and Walls.style == 1 and _draw_standing(ci, wall, _a(wall.pieces[index])):
		return
	if index < wall.pieces.size():
		var r := _a(wall.pieces[index])
		match wall.kind:
			LobangWall.Kind.STEEL:
				_steel(ci, r.position.x, r.position.y, r.size.x, r.size.y)
			LobangWall.Kind.BRICK, LobangWall.Kind.THICK:
				_draw_cement(ci, wall, r)
			LobangWall.Kind.CRATE:
				_crate(ci, r.position.x, r.position.y, r.size.x, r.size.y)
			LobangWall.Kind.SWING:
				_door(ci, r)
			LobangWall.Kind.GATE:
				if wall.open:
					_dashed(ci, r, Color(COL.h, 0.4))
				else:
					_r(ci, r.position.x, r.position.y, r.size.x, r.size.y, K)
					var horiz := r.size.x >= r.size.y
					var length := int(r.size.x if horiz else r.size.y)
					for i in range(1, length - 1):
						var c: Color = COL.h if (i / 3) % 2 == 0 else Color("#3a3220")
						if horiz:
							_r(ci, r.position.x + i, r.position.y + 1, 1, r.size.y - 2, c)
						else:
							_r(ci, r.position.x + 1, r.position.y + i, r.size.x - 2, 1, c)
		if wall.flash > 0.0 and wall.kind != LobangWall.Kind.STEEL:
			# Hit: a white outline flash.
			_dashed(ci, r, Color(1, 1, 1, 0.9))
			_dashed(ci, r.grow(-1), Color(1, 1, 1, 0.5))


# ---------------------------------------------------------------- people, gold, items

func _anim(player: LobangPlayer, st: Dictionary) -> Array:
	# [animation, frame]
	var t := _clock
	# v3.4 struggle: both lean into each other, shoving; a lucky dodge is a quick dash pose.
	var fight = m.get("struggle")
	if fight != null and not fight.is_empty() and (fight.attacker == player or fight.victim == player):
		return ["push", int(t * (14.0 if fight.t >= 0.0 else 6.0)) % 4]
	if t - st.get("dodge_t", -9.0) < DODGE_LOOK:
		return ["burst", 1]
	var since_slam: float = t - st.get("slam_t", -9.0)
	if since_slam < SLAM_SQUASH and player.stun_left > 0.0:
		return ["impact", mini(int(since_slam / SLAM_SQUASH * 3.0), 2)]
	var big_hit: bool = st.get("hit_big", false) and _has_anim(player, "hit")
	if player.knockback.length() > 140.0:
		if big_hit:
			# v3.8 (user 12-11, PUFF first): the 48 px hit sheet: eyes pop under a comic burst, then flung back
			# tumbling head over heels; landing and sitting up follow below.
			st.flung = true
			var u: float = t - st.get("hit_t", t)
			return ["hit", 0 if u < HIT_POP else mini(1 + int((u - HIT_POP) / HIT_TUMBLE), 4)]
		return ["hurt", mini(int((t - st.get("hit_t", t)) * 14.0), 3)]
	if st.get("flung", false):
		st.flung = false
		st.land_t = t
	var since_land: float = t - st.get("land_t", -9.0)
	if big_hit and since_land < HIT_LAND + HIT_SIT:
		return ["hit", 5 if since_land < HIT_LAND else 6]
	if big_hit:
		st.hit_big = false
	var since_flinch: float = t - st.get("flinch_t", -9.0)
	if since_flinch < FLINCH:
		return ["hurt", mini(int(since_flinch * 14.0), 1)]
	if player.stun_left > 0.0:
		return ["dizzy", int(t * 8.0) % 4]
	if player.lunge_left > 0.0:
		return ["burst", int((1.0 - player.lunge_left / maxf(player.lunge_duration, 0.01)) * 3.99)]
	if _staggering(player):
		return ["hurt", int(t * 7.0) % 4]
	var since_mash: float = t - st.get("mash_t", -9.0)
	if since_mash < MASH_LOOK and _has_anim(player, "mash") and (not player.charging or player.charge_time < player.mash_tap):
		# Stuck parts (user 12-11): the pulling pose, the hit frame just after each tap.
		return ["mash", 1 if since_mash < MASH_HIT else 0]
	if player.charging:
		if player.in_perfect():
			return ["ready", int(t * 10.0) % 2]
		if player.charge_time >= player.full_charge_time:
			return ["hold", int(t * 12.0) % 2]
		var s := _sheet("%s_%s_charge" % [SpaceCast.sheet(SPRITE[player.kind]), "blue" if player.player_number == 1 else "orange"])
		var n: int = s.get("n", 3)
		return ["charge", int(player.charge_fraction() * (n - 0.01))]
	var since_confirm: float = t - st.get("confirm_t", -9.0)
	if _has_anim(player, "smash") and since_confirm < SMASH_TIMES[SMASH_TIMES.size() - 1] and (since_confirm < SMASH_TIMES[2] or st.idle >= 0.08):
		# v3.8 (user 12-11, PUFF first): the 48 px smash sheet: squashed into the hit with the jet blazing, kick off,
		# then a happy hop and landing (cut short once they walk off).
		var k := 0
		while k < SMASH_TIMES.size() - 1 and since_confirm >= SMASH_TIMES[k]:
			k += 1
		return ["smash", SMASH_FRAMES[k]]
	if since_confirm < CONFIRM_HOLD:
		# Landed a hit: a quick cheer where the sheet has one (space cast), else the follow-through pose.
		var cheer := "%s_%s_cheer" % [SpaceCast.sheet(SPRITE[player.kind]), "blue" if player.player_number == 1 else "orange"]
		if not _sheet(cheer).is_empty():
			return ["cheer", int(since_confirm * 10.0) % 2]
		return ["recoil", 1]
	if player.cooldown_left > player.cooldown_duration - 0.18 and player.cooldown_left > 0.0:
		return ["recoil", 1]
	# v3.6 (user 12-11): on hot lava, walking or standing, the hot-foot hop (where the sheet exists).
	if player.floor_slow < 1.0:
		var hot := "%s_%s_hot" % [SpaceCast.sheet(SPRITE[player.kind]), "blue" if player.player_number == 1 else "orange"]
		if not _sheet(hot).is_empty():
			return ["hot", int(t * 10.0) % 4]
	# v3.8 (user 12-11): carrying parts wears you out, one a bit, two more, three a lot (where the sheets exist).
	var load := _carry_load(player)
	if load > 0:
		var carry := "%s_%s_carry%d" % [SpaceCast.sheet(SPRITE[player.kind]), "blue" if player.player_number == 1 else "orange", load]
		var cs := _sheet(carry)
		var ci_ := _sheet(carry + "_idle")
		if not cs.is_empty() and not ci_.is_empty():
			if st.idle < 0.08:
				return ["carry%d" % load, int(st.phase / 9.0) % int(cs.n)]
			return ["carry%d_idle" % load, int(t * (6.0 if load >= 3 else 3.0)) % int(ci_.n)]
	if st.idle < 0.08:
		return ["walk", int(st.phase / 9.0) % 4]
	if st.idle > 6.0:
		return ["idle_long", int(st.idle * 6.0) % 8]
	return ["idle", int(t * 2.0) % 2]


## The charge bar over a charging player, 44 x 10 art px, drawn here instead of from the old 41-frame sprite strip.
## One column is 0.05 s of the 1.5 s charge, stretched per character like the tiers, and every section sits exactly
## where its tier starts (user 12-11): tap, the medium divider, the PERFECT zone (the last 0.3 s before full, the same
## time for everyone, so it is wider for quick ZIP and narrower for the slow robot), full from column 31, then red from
## the moment the bar turns red to the misfire at the end. The fill takes its colour from the player's own tier, so it
## is cyan exactly while in_perfect() (the PERFECT sound is cued from the same test).
const BAR_FILL := {
	"tap": [Color("#eff3fa"), Color("#e8edf3"), Color("#aeb2b6")],
	"medium": [Color("#fae8b6"), Color("#ffd45d"), Color("#bf9f46")],
	"perfect": [Color("#c0f3ff"), Color("#80edff"), Color("#60b2bf")],
	"full": [Color("#f5d39c"), Color("#f5a524"), Color("#b87c1b")],
	"red": [Color("#eca9a8"), Color("#e0483f"), Color("#a8362f")],
}
const BAR_EDGE := Color("#8a9bb0")
const BAR_TICK := Color("#9ef4ff")
const BAR_ZONE := Color("#2f9fb3")
const BAR_HOLD := Color("#3d3112")
const BAR_RED := Color("#3f1611")
const BAR_RED_TICK := Color("#ff635e")


static func _bar_col(t: float, step: float) -> int:
	return 1 + int(t / step + 0.0001)


## {fill: last filled column, zone: [first, last] PERFECT columns, mid: the medium divider, full and red: first columns
## of those sections, tier}.
static func _chargebar_layout(player: LobangPlayer) -> Dictionary:
	var step := 0.05 * player.full_charge_time / player.base_charge_time
	var tier := "tap"
	if player.charge_time >= player.overcharge_time * 0.9:
		tier = "red"
	elif player.in_perfect():
		tier = "perfect"
	elif player.charge_time >= player.full_charge_time:
		tier = "full"
	elif player.charge_fraction() >= player.medium_power:
		tier = "medium"
	var full := _bar_col(player.full_charge_time, step)
	var red := mini(_bar_col(player.overcharge_time * 0.9, step), 41)
	var zone := [_bar_col(player.perfect_start, step), full - 1]
	var fill := mini(_bar_col(player.charge_time, step), 41)
	# The front of the fill sits inside the section of the tier it shows (one column is a frame or three).
	match tier:
		"perfect":
			fill = clampi(fill, zone[0], zone[1])
		"full":
			fill = clampi(fill, full, red - 1)
		"red":
			fill = maxi(fill, red)
	return {"fill": fill, "zone": zone, "mid": _bar_col(player.medium_power * player.full_charge_time, step) + 1, "full": full, "red": red, "tier": tier}


func _draw_chargebar(ci: CanvasItem, player: LobangPlayer, o: Vector2) -> void:
	var bar := _chargebar_layout(player)
	var c: Array = BAR_FILL[bar.tier]
	var fill: int = bar.fill
	var zs: int = bar.zone[0]
	var ze: int = bar.zone[1]
	var mid: int = bar.mid
	var red: int = bar.red
	_r(ci, o.x + 1, o.y + 3, 42, 1, BAR_EDGE)
	_r(ci, o.x + 1, o.y + 8, 42, 1, BAR_EDGE)
	_r(ci, o.x, o.y + 4, 2, 4, BAR_EDGE)
	_r(ci, o.x + 42, o.y + 4, 2, 4, BAR_EDGE)
	for x in range(2, 42):
		if x == mid:
			_r(ci, o.x + x, o.y + 4, 1, 4, BAR_EDGE)
			continue
		var zone := x >= zs and x <= ze
		if x <= fill:
			_r(ci, o.x + x, o.y + 4, 1, 1, c[0])
			_r(ci, o.x + x, o.y + 5, 1, 2, c[1])
			_r(ci, o.x + x, o.y + 7, 1, 1, BAR_ZONE if zone and bar.tier != "perfect" else c[2])
		else:
			var empty := Color("#0b111a")
			if zone:
				empty = BAR_ZONE
			elif x >= red:
				empty = BAR_RED
			elif x > ze:
				empty = BAR_HOLD
			_r(ci, o.x + x, o.y + 4, 1, 4, empty)
	# Ticks above and below: the PERFECT zone's two ends (cyan), where red starts (red).
	for x: int in [zs - 1, ze + 1]:
		_r(ci, o.x + x, o.y + 2, 1, 2, BAR_TICK)
		_r(ci, o.x + x, o.y + 8, 1, 2, BAR_TICK)
	_r(ci, o.x + red, o.y + 2, 1, 2, BAR_RED_TICK)
	_r(ci, o.x + red, o.y + 8, 1, 2, BAR_RED_TICK)
	# Three pips on top: charging, medium reached, PERFECT or full.
	var lit := [fill >= 2, bar.tier != "tap", bar.tier in ["perfect", "full", "red"]]
	for k in 3:
		var pip := Color("#2a3850")
		if lit[k]:
			pip = Color("#ffd45d") if bar.tier == "tap" else c[1]
		_r(ci, o.x + 17 + 4 * k, o.y, 2, 2, pip)


func _draw_player(ci: CanvasItem, i: int) -> void:
	if _shop_art != null and _shop_art.draws_player(ci, i):
		return
	var player: LobangPlayer = m.players[i]
	var st: Dictionary = _state[i]
	var kind: String = SPRITE[player.kind]
	var team := "blue" if player.player_number == 1 else "orange"
	var p := (player.position * 0.5).round()
	var foot: float = p.y + (26 - CENTER_ROW[kind])
	_ellipse(ci, p.x + 0.5, foot + 0.5, SpaceCast.shadow(kind), 1.6, Color(0, 0, 0, 0.35))
	# A jetpack hop (SHOP mode): the body goes up off its shadow.
	if _shop_art != null:
		p.y -= _shop_art.lift(player)
	var anim: Array = _anim(player, st)
	var name := "%s_%s_%s" % [SpaceCast.sheet(kind), team, anim[0]]
	var flip := player.facing.x < -0.1
	var fight = m.get("struggle")
	if fight != null and not fight.is_empty() and (fight.attacker == player or fight.victim == player):
		var other: LobangPlayer = fight.victim if fight.attacker == player else fight.attacker
		flip = other.position.x < player.position.x
	var wide := float(_sheet(name).get("w", 32)) > 32.0
	var top := Vector2(p.x - 16, p.y - CENTER_ROW[kind]) - (Vector2(8, 8) if wide else Vector2.ZERO)
	if anim[0] == "hit" and st.has("hit_dir"):
		# The hit sheet is drawn facing the hitter on the right, flung to the left.
		flip = (st.hit_dir as Vector2).x > 0.0
	var since_dodge: float = _clock - st.get("dodge_t", -9.0)
	if since_dodge < DODGE_LOOK:
		# Lucky dodge: two fading afterimages back where they were.
		var back: Vector2 = -player.knockback.normalized() if player.knockback.length() > 1.0 else Vector2.ZERO
		var ghost := "%s_%s_%s" % [SpaceCast.sheet(kind), team, "burst"]
		for g in range(2, 0, -1):
			_frame_tex(ci, _white(ghost), ghost, 1, top + (back * 6.0 * g).round(), flip, Color(TEAMS[i].L, 0.35 * (1.0 - since_dodge / DODGE_LOOK) / g))
	if anim[0] == "impact" and absf(st.slam_n.x) > 0.3:
		# The impact frames are drawn against a wall on the right.
		flip = st.slam_n.x > 0.0
	var staggering: bool = anim[0] == "hurt" and _staggering(player)
	if staggering:
		top.x += roundf(sin(_clock * TAU * 3.0) * 1.5)
	var tint := Color(1.6, 1.6, 1.6) if player.stun_left > 0.0 and int(_clock * 20.0) % 2 == 0 else Color.WHITE
	var about_to_misfire := player.charging and player.charge_time >= player.overcharge_time * 0.9
	if about_to_misfire:
		# User 12-11: near the misfire only the bar and the strip warned, and the strip still pointed ahead as if a
		# BANG were coming. Now the body itself shakes and flashes red, and a red ring closes in on it: what's coming
		# is your own blast (stunned, parts dropped), it hits nobody else.
		top.x += 1.0 if int(_clock * 30.0) % 2 == 0 else -1.0
		if int(_clock * 12.0) % 2 == 0:
			tint = Color(1.7, 0.75, 0.7)
	var since_hit: float = _clock - st.get("hit_t", -9.0)
	if since_hit < HIT_SHAKE:
		var hd: Vector2 = st.hit_dir
		top += (hd * (2.0 if int(since_hit * 60.0) % 2 == 0 else -1.0)).round()
	var since_confirm: float = _clock - st.get("confirm_t", -9.0)
	if since_confirm < CONFIRM_GLOW:
		# Hit confirmed: a team-colour glow around the attacker, fading.
		var glow := Color(COL.W if since_confirm < 0.08 else TEAMS[i].L, 1.0 - since_confirm / CONFIRM_GLOW)
		for off in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(2, 0), Vector2(-2, 0)]:
			_frame_tex(ci, _white(name), name, anim[1], top + off, flip, glow)
	if since_hit < HIT_FLASH and anim[0] != "hit":
		_frame_tex(ci, _white(name), name, anim[1], top, flip, Color.WHITE)
	else:
		_frame(ci, name, anim[1], top, flip, tint)
	st.sprite = {"name": name, "index": anim[1], "top": top, "flip": flip, "key": player.position.y + player.body_radius}
	if anim[0] == "mash":
		_draw_mash_tool(ci, st, kind, top, flip, anim[1])
	if about_to_misfire:
		var left := clampf((player.overcharge_time - player.charge_time) / maxf(player.overcharge_time * 0.1, 0.01), 0.0, 1.0)
		var rr := player.body_radius * 0.5 + 3.0 + 9.0 * left
		_ring(ci, p, rr, Color(COL.r, 0.9))
		_ring(ci, p, rr + 1.0, Color(COL.R, 0.35))
	# Shield: a violet bubble (it blinks when about to run out). The magnet's field is drawn on the floor.
	if player.shield_left > 0.0 and (player.shield_left > 2.0 or int(player.shield_left * 8.0) % 2 == 0):
		var c: Color = ITEM_COL[3]
		var br := player.body_radius * 0.5 + 5.0
		_ring(ci, p, br, Color(c, 0.8))
		_ring(ci, p, br - 1.0, Color(c, 0.25))
		_ring(ci, p, br - 2.0, Color(COL.W, 0.8), PI * 1.1, PI * 0.35)
		var gl := (p + Vector2.from_angle(_clock * 3.0) * br).round()
		_r(ci, gl.x, gl.y, 1, 1, COL.W)
	# Carried gold above the head.
	var head: float = p.y - CENTER_ROW[kind] - (8.0 if wide else 0.0) + _top_row(name, anim[1])
	var gold_count := player.inventory.size() if player.replica_gold < 0 else player.replica_gold
	var stack_top := head
	# v3.8: with the tired carry sheets the stack sways from side to side, more with every part (CARRY_SWAY).
	var tired := (anim[0] as String).begins_with("carry")
	var load := mini(gold_count, 3)
	var sway_k: float = (CARRY_SWAY.get(kind, CARRY_SWAY["mid"]) as Array)[load] if tired else 0.0
	var wave := sin(st.phase / 36.0 * TAU if st.idle < 0.08 else _clock * 4.0)
	# ZIP holds the parts up by telekinesis (user 12-11): they float over the antennae, bobbing, and under three they
	# keep dipping and getting caught again.
	var psychic := tired and kind == "agile"
	var lift := 0.0
	if psychic:
		lift = -float(PSY_GAP[load]) + roundf(sin(_clock * TAU * float(PSY_HZ[load])))
		if load >= 3 and fmod(_clock, 0.9) < 0.18:
			lift += 2.0
	var held: Array = []
	for g in gold_count:
		var carried: Object = player.inventory[g] if g < player.inventory.size() else null
		var ps := _sheet(_part_name(carried, g))
		if ps.is_empty():
			_rows(ci, GOLD_SMALL, p.x - 3 + (1 if g % 2 else -1), head - 6 - g * 4)
			stack_top = head - 6 - g * 4
		else:
			# v3.4 (user 12-10: the parts over the head were too small): full size (16x20), each one CARRY_STEP higher
			# and a little to the side in turn, bobbing a pixel with the walk; the top one slowly turns.
			var bob := 1.0 if not tired and st.idle < 0.08 and int(st.phase / 9.0) % 2 == 1 else 0.0
			var sway := roundf(sway_k * (g + 1) * wave)
			if psychic and load >= 3:
				sway += roundf((_hash01(int(_clock * 12.0), g + 7) - 0.5) * 2.0)
			var at := Vector2(p.x - 8 + (2 if g % 2 else -1) + sway, head - 17 - g * CARRY_STEP + bob + lift)
			if g == gold_count - 1:
				at = _pull_flight(st, at)
			var f := int(fmod(_clock * 4.0 + g, 4.0)) if g == gold_count - 1 else 0
			held.append([_part_name(carried, g), f, at])
			stack_top = at.y + 3
	if psychic and not held.is_empty():
		_draw_psychic(ci, p.x, head, head + 2.0 + lift, load, held)
	for h in held:
		_frame(ci, h[0], h[1], h[2])
	# What the top layer puts over the head (stars after a slam, a swirl while staggering).
	st.over = Vector2(top.x + 16, (stack_top - 4.0) if gold_count > 0 else head - 4.0)
	st.dazed = "slam" if player.stun_left > 0.0 and _clock - st.slam_t < 1.0 and anim[0] == "dizzy" else ("stagger" if staggering else "")


var _top_rows := {}


## How long a lucky dodge (v3.4 struggle) shows its dash pose and afterimages.
const DODGE_LOOK := 0.45


## Every BANG that lands (match.player_hit), however weak: the one hit flinches, flashes and gets the impact star even
## when the knockback is too small to set them off by itself; the attacker gets the hit-confirm glow.
func _on_hit_landed(attacker: LobangPlayer, victim: LobangPlayer, _power: float, _perfect: bool, _strong: bool) -> void:
	var st: Dictionary = _state[victim.player_number - 1]
	st.flinch_t = _clock
	# A real throw (full or PERFECT) plays the big hit sheet where there is one; a tap's shove keeps the flinch.
	st.hit_big = victim.knockback.length() > HIT_BIG_KB
	if _clock - st.get("hit_t", -9.0) > 0.05:
		st.hit_t = _clock
		st.hit_dir = attacker.facing if victim.knockback.length() < 1.0 else victim.knockback.normalized()
		_sparks.append({"at": (victim.position * 0.5 - st.hit_dir * (victim.body_radius * 0.5)).round(), "t": _clock})
	_state[attacker.player_number - 1].confirm_t = _clock


func _on_struggle_ended(_attacker: LobangPlayer, victim: LobangPlayer, won: bool) -> void:
	var last = m.get("struggle_last")
	if not won and not (last is Dictionary and last.get("clash", false)):
		_state[victim.player_number - 1].dodge_t = _clock


## Parts carried over the head (v3.4): each one this many art px above the one under it.
const CARRY_STEP := 7.0
## How far the stack sways with the tired carry walk, art px per part up the stack, by how many are carried (v3.8).
const CARRY_SWAY := {"agile": [0.0, 0.3, 0.7, 1.2], "mid": [0.0, 0.3, 0.6, 1.2], "heavyA": [0.0, 0.15, 0.3, 0.6]}


## ZIP's telekinesis (v3.8): how high the stack floats over the antennae, how fast it bobs, by load.
const PSY_GAP := [0, 5, 4, 3]
const PSY_HZ := [0.0, 0.8, 1.2, 1.8]
const PSY_CYAN := Color("#80edff")


## The lift under ZIP's floating parts: a dithered cyan wedge from the antenna tips (head) up to the bottom of the stack,
## sparks rising through it, a cyan glow around each part; it flickers more the more parts there are, and under three
## it crackles at the stack's lower corners.
func _draw_psychic(ci: CanvasItem, x: float, head: float, bottom: float, load: int, held: Array) -> void:
	var fl: float = [0.0, 1.0, 0.8 if int(_clock * 6.0) % 2 == 1 else 1.0, 0.4 + 0.6 * _hash01(int(_clock * 14.0), 1)][load]
	var tick := int(_clock * 10.0)
	var span := maxf(head - bottom, 1.0)
	for y in range(int(bottom), int(head) + 1):
		var half := int(roundf(6.0 - 3.0 * (y - bottom) / span))
		for xx in range(int(x) - half, int(x) + half + 1):
			if (xx + y + tick) % 2 == 0:
				_r(ci, xx, y, 1, 1, Color(PSY_CYAN, 0.27 * fl))
	var n := load + 1
	for i in n:
		var u := fmod(_clock * (1.6 + 0.3 * load) + float(i) / n, 1.0)
		var sy := roundf(head - u * (head - bottom))
		var sx := x + roundf(sin(i * 2.4 + _clock * 3.0) * (3.0 - 2.0 * u))
		_r(ci, sx, sy, 1, 1, Color(COL.W if i % 2 == 0 else PSY_CYAN, 0.9 * fl))
	var ga: float = [0.0, 0.6, 0.6 if int(_clock * 6.0) % 2 == 1 else 0.35, 0.25 + 0.6 * _hash01(int(_clock * 12.0), 3)][load]
	for h in held:
		for off: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_frame_tex(ci, _white(h[0]), h[0], h[1], h[2] + off, false, Color(PSY_CYAN, ga))
	if load >= 3 and int(_clock * 12.0) % 5 == 0:
		for cx: float in [x - 6.0, x + 6.0]:
			_r(ci, cx - 1, bottom, 3, 1, PSY_CYAN)
			_r(ci, cx, bottom - 1, 1, 3, PSY_CYAN)
			_r(ci, cx, bottom, 1, 1, COL.W)


## Whether this player's character has a sheet for `anim` (the v3.8 hit / smash sheets are PUFF only for now).
func _has_anim(player: LobangPlayer, anim: String) -> bool:
	return not _sheet("%s_%s_%s" % [SpaceCast.sheet(SPRITE[player.kind]), "blue" if player.player_number == 1 else "orange", anim]).is_empty()


## How many parts the player has over the head (1 to 3 picks the carry sheet), 0 when empty-handed.
static func _carry_load(player: LobangPlayer) -> int:
	var n := player.inventory.size() if player.replica_gold < 0 else player.replica_gold
	return clampi(n, 0, 3)


## First non-empty row of a frame (to stack gold on the head).
func _top_row(name: String, index: int) -> int:
	var key := "%s#%d" % [name, index]
	if _top_rows.has(key):
		return _top_rows[key]
	var row := 8
	var s := _sheet(name)
	if not s.is_empty():
		var img: Image = (s.tex as Texture2D).get_image()
		if img != null:
			var i := clampi(index, 0, s.n - 1)
			var found := false
			for y in s.h:
				for x in s.w:
					if img.get_pixel(i * s.w + x, y).a > 0.0:
						row = y
						found = true
						break
				if found:
					break
	_top_rows[key] = row
	return row


static func _is_beam(blast: Node) -> bool:
	var bw = blast.get("beam_width")
	return bw != null and float(bw) > 0.0 and blast.get("facing") != Vector2.ZERO


## A straight BANG (gameplay v9: beam_back behind the lunge end, beam_tip past it, beam_width wide): the strip it hit
## flashes white at full width, then a bright core thins out and fades while speed lines run to the front, the V front
## pushes on a little and sparks fly off it. Same chamfered end as the aim strip, so the hit matches what was aimed.
## The strip goes on the floor layer (under players and standing walls, like the aim strip); the sparks go on top.
func _draw_beam(ci: CanvasItem, blast: Node, p: Vector2, progress: float, on_floor: bool) -> void:
	var fade := 1.0 - progress
	var c: Color = blast.color
	var lit := c.lightened(0.6)
	var d: Vector2 = (blast.facing as Vector2).normalized()
	var n := Vector2(-d.y, d.x)
	var hw := maxf(float(blast.beam_width) * 0.25, 2.0)
	var o := p - d * (float(blast.beam_back) * 0.5)
	var end := (float(blast.beam_back) + float(blast.beam_tip)) * 0.5 + BEAM_PUSH * progress
	var cut := minf(hw * 0.6, 5.0)
	var a := o - n * hw
	var b := o + n * hw
	var body := PackedVector2Array([a, b, b + d * (end - cut), o + d * end + n * (hw - cut), o + d * end - n * (hw - cut), a + d * (end - cut)])
	var rng := RandomNumberGenerator.new()
	rng.seed = blast.get_instance_id()
	var point := o + d * (end + minf(hw * 0.5, 6.0))
	if not on_floor:
		# Sparks off the front, spreading out and shrinking.
		for k in BEAM_SPARKS:
			var dir := d.rotated(rng.randf_range(-1.0, 1.0))
			var at := (point + dir * (2.0 + rng.randf_range(10.0, 22.0) * progress) + n * rng.randf_range(-hw, hw) * 0.5).round()
			var size := 2.0 if progress < 0.5 else 1.0
			ci.draw_rect(Rect2(at, Vector2(size, size)), Color(lit if k % 2 == 0 else COL.W, fade))
		return
	# The body: a light tint, and over it an ordered dither of the light colour that thins out as the blast fades
	# (crisp pixels rather than a muddy wash of yellow over the dark floor). White and denser for the first flash.
	_fill_poly(ci, body, Color(c, 0.14 * fade))
	if progress < BEAM_FLASH:
		_fill_dither(ci, body, COL.W, 0.5)
	else:
		_fill_dither(ci, body, lit, 0.5 * (1.0 - (progress - BEAM_FLASH) / (1.0 - BEAM_FLASH)), o, d, end)
	var core := hw * lerpf(0.5, 0.12, progress)
	_fill_poly(ci, PackedVector2Array([o - n * core, o + n * core, o + d * end + n * core, o + d * end - n * core]), Color(lit, 0.75 * fade))
	# Speed lines: each starts somewhere along the strip and runs to the front.
	for k in BEAM_LINES:
		var side := ((k + 0.5) / BEAM_LINES * 2.0 - 1.0) * hw * 0.7 + rng.randf_range(-1.0, 1.0)
		var head := clampf((progress * 1.5 - 0.1 + rng.randf_range(-0.15, 0.15)) * end, 0.0, end)
		var tail := clampf(head - end * 0.35, 0.0, end)
		if head - tail >= 1.0:
			_line(ci, (o + d * tail + n * side).floor(), (o + d * head + n * side).floor(), Color(COL.W, 0.8 * fade))
	# Edges and the V point.
	var vh := minf(3.0, hw - cut)
	var v1 := o + d * end + n * vh
	var v2 := o + d * end - n * vh
	var outline := [a, a + d * (end - cut), o + d * end - n * (hw - cut), v2, point, v1, o + d * end + n * (hw - cut), b + d * (end - cut), b]
	for k in outline.size() - 1:
		_line(ci, (outline[k] as Vector2).floor(), (outline[k + 1] as Vector2).floor(), Color(lit, fade))
	_line(ci, a.floor(), b.floor(), Color(c, 0.6 * fade))
	_fill_poly(ci, PackedVector2Array([v1, point, v2]), Color(COL.W, fade))


func _draw_gold(ci: CanvasItem, loot: LobangLoot) -> void:
	var p := (loot.position * 0.5).round()
	if loot.reveal_left > 0.0:
		# Appearing: a shrinking ring of gold pixels.
		_ring(ci, p, 4.0 + 5.0 * loot.reveal_left, Color(COL.G, 0.5 + 0.5 * absf(sin(loot.reveal_left * 22.0))), 0.0, TAU, 2)
		return
	if int(loot.get("stuck") if loot.get("stuck") != null else 0) != 0:
		_draw_stuck(ci, loot)
		return
	var part := _part_name(loot)
	var big := not _sheet(part).is_empty()
	_ellipse(ci, p.x + 0.5, p.y + (6.5 if big else 4.5), 6 if big else 4, 1.5 if big else 1.2, Color(0, 0, 0, 0.3))
	# Pulled by a magnet (SHOP mode, user 12-12): it flies a little off the floor, over lava too.
	if loot.get("fly_to") != null:
		p.y -= 6.0
	# Locked (gameplay v9: a knocked-off part waits a moment before some players may take it): it blinks, and a ring
	# per player who can't take it yet runs down in their team colour, from the top, clockwise.
	var locks = loot.get("locks")
	var totals = loot.get("lock_totals")
	var locked: bool = locks != null and totals != null and loot.has_method("locked") and bool(loot.call("locked"))
	var alpha := 1.0
	# v3.4 (user 12-10: parts knocked off someone were hard to see): no more fading blink while locked, and for
	# LOOSE_GLOW after it comes off a player a part gets a light column, a pulsing white outline, a ring on the
	# floor, a little arrow over it and, while it flies, a trail.
	var loose: float = _clock - float(_loose_since.get(loot.get_instance_id(), -99.0))
	if locked and loose >= LOOSE_GLOW:
		var slowest := 0.0
		for left in locks:
			slowest = maxf(slowest, left)
		alpha = 1.0 if absf(cos(slowest * LOCK_BLINK)) > 0.45 else 0.55
	# A piece of spaceship wreckage (space comic thread's sprites, 12-10: the user said parts still looked like gold
	# coins); the gold nugget stays as a fallback when the sprites are missing.
	var mid := p + Vector2(0, -2) if big else p
	if big:
		var phase := float(loot.get_instance_id() % 89) * 0.11
		var fi := int(fmod(_clock * 5.0 + phase, 4.0))
		if loose < LOOSE_GLOW:
			_draw_loose(ci, loot, part, fi, p, loose)
		_frame(ci, part, fi, p - Vector2(8, 13), false, Color(1, 1, 1, alpha))
	else:
		_rows(ci, GOLD, p.x - 4, p.y - 4, alpha)
	if loot.final_gold:
		var spark := int(_clock * 6.0) % 4
		var rr := 12.0 if big else 8.0
		_r(ci, p.x - rr + 2 + spark * 3, mid.y - rr + 1, 1, 1, COL.W)
		_ring(ci, mid, rr, Color(COL.W, 0.5), _clock * 2.0, PI, 2)
	if locked:
		var r0 := (14.0 if loot.final_gold else 12.0) if big else (10.0 if loot.final_gold else 7.0)
		for index in mini(locks.size(), TEAMS.size()):
			if locks[index] <= 0.0:
				continue
			var share := clampf(locks[index] / maxf(totals[index], 0.01), 0.0, 1.0)
			var tc: Color = TEAMS[index].M
			_ring(ci, mid, r0 + 3.0 * index, Color(tc, 0.22))
			_ring(ci, mid, r0 + 3.0 * index, tc, -PI / 2.0, TAU * share)


## v3.4: how long a part stays highlighted after it comes off a player, and when it came off (instance id -> _clock).
const LOOSE_GLOW := 2.4
var _loose_since := {}
var _carried_ids := {}


## Notes the parts that just left a player's hands (hit, misfire): carried last frame, on the floor now.
func _track_loose() -> void:
	var now := {}
	for player: LobangPlayer in m.players:
		for loot in player.inventory:
			if is_instance_valid(loot):
				now[loot.get_instance_id()] = true
	for loot: LobangLoot in m.resources.get_children():
		var id := loot.get_instance_id()
		if loot.carrier == null and _carried_ids.has(id) and not now.has(id):
			_loose_since[id] = _clock
	for id in _loose_since.keys():
		if _clock - float(_loose_since[id]) > LOOSE_GLOW:
			_loose_since.erase(id)
	_carried_ids = now


## The highlight under and around a part that was just knocked loose (drawn before the part itself).
func _draw_loose(ci: CanvasItem, loot: LobangLoot, part: String, fi: int, p: Vector2, t: float) -> void:
	var fade := 1.0 - t / LOOSE_GLOW
	var v: Vector2 = loot.velocity
	# Light column: a soft gold beam straight up, brightest in the middle.
	var h := 30.0
	for i in 3:
		var w: float = [7.0, 4.0, 2.0][i]
		var a: float = [0.10, 0.16, 0.30][i] * fade
		_r(ci, p.x - floorf(w / 2.0), p.y - h - 2, w, h, Color(COL.Y if i < 2 else COL.W, a))
	# Floor ring, pulsing outwards.
	var k := fmod(t, 0.6) / 0.6
	_ring(ci, p + Vector2(0.5, 4.5), 5.0 + 9.0 * k, Color(COL.Y, 0.7 * (1.0 - k) * fade))
	# Trail while it flies.
	if v.length() > 30.0:
		var back := -v.normalized() * 2.5
		for j in range(3, 0, -1):
			_frame_tex(ci, _white(part), part, fi, p - Vector2(8, 13) + (back * j).round(), false, Color(COL.Y, 0.18 * (4 - j) * fade))
	# White outline, pulsing.
	var glow := Color(COL.W, (0.55 + 0.45 * sin(t * 14.0)) * fade)
	for off in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		_frame_tex(ci, _white(part), part, fi, p - Vector2(8, 13) + off, false, glow)
	# A little arrow over it, bouncing.
	var ay := p.y - 22 - roundf(absf(sin(t * 7.0)) * 3.0)
	_r(ci, p.x - 2, ay, 5, 1, Color(COL.W, fade))
	_r(ci, p.x - 1, ay + 1, 3, 1, Color(COL.W, fade))
	_r(ci, p.x, ay + 2, 1, 1, Color(COL.W, fade))


## Which wreckage sprite a part shows: handed out in turn as parts first appear, so neighbours differ.
const PARTS := ["gear", "nozzle", "fin", "window", "battery"]
var _part_kinds := {}


func _part_name(loot: Object, index := 0) -> String:
	if loot == null:
		return "debris_" + PARTS[index % PARTS.size()]
	var id := loot.get_instance_id()
	if not _part_kinds.has(id):
		_part_kinds[id] = _part_kinds.size() % PARTS.size()
	return "debris_" + PARTS[_part_kinds[id]]


## An item on the floor: the token (icon on a silver or gold rimmed disc) hops out, then bobs and glints.
func _draw_item(ci: CanvasItem, item: LobangItem) -> void:
	var name: String = "item_" + ITEM_NAMES[item.kind]
	var s := _sheet(name)
	if s.is_empty():
		_draw_item_plain(ci, item)
		return
	var p := (item.position * 0.5).round()
	var phase := float(item.get_instance_id() % 97) * 0.13
	var k := clampf(1.0 - item.reveal_left / 0.35, 0.0, 1.0)
	var hop := roundf(sin(k * PI) * ITEM_HOP) if item.reveal_left > 0.0 else (1.0 if fmod(_clock + phase, 1.2) < 0.6 else 0.0)
	var tint := Color.WHITE
	if item.life_left < 3.0:
		# Running out: blinks, faster and faster.
		var period := lerpf(0.12, 0.45, clampf(item.life_left / 3.0, 0.0, 1.0))
		if fmod(item.life_left, period) < period * 0.45:
			tint = Color(1, 1, 1, 0.25)
	var strong := LobangItem.is_strong(item.kind)
	_ellipse(ci, p.x + 0.5, p.y + 8.5, 6.0 - minf(hop, 6.0) * 0.4, 1.4, Color(0, 0, 0, 0.35 * tint.a))
	if strong and item.reveal_left <= 0.0:
		_ring(ci, p + Vector2(0.5, 0.5 - hop), 9.0, Color(COL.G, (0.25 + 0.15 * sin((_clock + phase) * 5.0)) * tint.a))
	var g := int(fmod(_clock + phase, 1.8) / 0.07)
	_frame(ci, name, g if g < s.n else 0, Vector2(p.x - 8, p.y - 8 - hop), false, tint)
	if item.reveal_left > 0.0 and k < 0.4:
		# Out it pops, with a white flash.
		var r := 3.0 + k * 20.0
		for a in 4:
			var d := Vector2.from_angle(a * PI / 2.0 + PI / 4.0)
			_r(ci, p.x + d.x * r, p.y - 4 + d.y * r, 1, 1, Color(COL.W, 1.0 - k * 2.5))
	elif strong and int((_clock + phase) * 3.0) % 4 == 0:
		var a2 := floorf((_clock + phase) * 3.0) * 2.1
		var tw := (p + Vector2.from_angle(a2) * 7.0 - Vector2(0, hop)).round()
		_r(ci, tw.x - 1, tw.y, 3, 1, Color(COL.W, 0.9 * tint.a))
		_r(ci, tw.x, tw.y - 1, 1, 3, Color(COL.W, 0.9 * tint.a))


## Fallback when the item images are missing: a dark disc with a grey (weak) or gold (strong) ring and the short label.
func _draw_item_plain(ci: CanvasItem, item: LobangItem) -> void:
	if item.life_left < 3.0 and fmod(item.life_left, 0.4) < 0.2:
		return
	var p := (item.position * 0.5).round()
	var strong := LobangItem.is_strong(item.kind)
	var ring: Color = COL.G if strong else Color("#b9c2cc")
	var grow := clampf(1.0 - item.reveal_left / 0.35, 0.3, 1.0)
	_ellipse(ci, p.x + 0.5, p.y + 9.5, 7, 1.4, Color(0, 0, 0, 0.3))
	_ellipse(ci, p.x + 0.5, p.y + 0.5, 9 * grow, 9 * grow, K)
	_ring(ci, p + Vector2(0.5, 0.5), 9.0 * grow, ring)
	if strong:
		_ring(ci, p + Vector2(0.5, 0.5), 8.0 * grow, Color(ring, 0.6))
	if grow >= 1.0:
		var label: String = LobangItem.LABELS[item.kind]
		_text(ci, label, p.x - _text_w(label) / 2.0 + 0.5, p.y - 2, ring)


# ---------------------------------------------------------------- the two layers

## Floor level, under the aim strips: moving belts, then rubble and fallen bricks, dust, streaks, magnet fields and the
## aim rings. (Redrawn before the aims and _actors each frame, in that order.)
func _draw_floor_fx() -> void:
	var ci := _floor_fx
	_track_loose()
	for strip in arena.strips:
		if strip.get("belt", false):
			_draw_belt(ci, strip)
	_draw_bubbles(ci)
	_draw_planet_floor(ci)
	if SpaceCast.on:
		_draw_rockets(ci)
	for r in _rubble:
		_frame(ci, "rubble_" + r.kind, r.v, r.at)
	for c in _rest:
		_frame(ci, "chunk_rest_" + c.kind, c.v, c.at - Vector2(4, 3))
	for sp in _splashes:
		Cement.draw_splash_floor(ci, sp.rect, _clock - sp.t, sp.seed)
	for puff in _puffs:
		_frame(ci, "fx_dust", int((_clock - puff.t) / PUFF_LIFE * 3.99), puff.at - Vector2(5, 8), puff.flip)
	for sk in _streaks:
		var u: float = (_clock - sk.t) / STREAK_LIFE
		var tail: Vector2 = (sk.at + sk.dir * (6.0 + 6.0 * u)).round()
		_line(ci, sk.at, tail, Color(ITEM_COL[0], 0.9 * (1.0 - u)))
		_line(ci, sk.at + Vector2(0, 1), tail + Vector2(0, 1), Color(ITEM_COL[0].darkened(0.4), 0.6 * (1.0 - u)))
	for player: LobangPlayer in m.players:
		if player.magnet_left > 0.0:
			_draw_magnet_field(ci, player)
	for i in 2:
		if _aim_shows(i):
			_draw_aim_ring(ci, _aim_params(m.players[i], i))


func _draw_actors() -> void:
	var ci := _actors
	for blast in m.effects.get_children():
		if _is_beam(blast):
			_draw_beam(ci, blast, (blast.position * 0.5).round(), clampf(blast.age / LobangBang.DURATION, 0.0, 1.0), true)
	# Floor-level marks first: the other frame of each corner door, slot warnings.
	for door in arena.corner_doors:
		var other: Rect2 = door.frames[1 - int(door.index)]
		_dashed(ci, _a(other), Color(COL.u, 0.5))
	for pair in arena.slot_pairs:
		if pair.state == "warning" and int(pair.warn_left * 6.0) % 2 == 0:
			for point: Vector2 in pair.points:
				_dashed(ci, _a(LobangArena.slot_rect(point, pair.piece)), Color(COL.h, 0.8))
	for loot: LobangLoot in m.resources.get_children():
		if loot.carrier == null and not loot.is_queued_for_deletion() and loot.reveal_left > 0.0:
			_draw_gold(ci, loot)
	_draw_home_floor(ci)
	_draw_stuck_holes(ci)
	if _shop_art != null:
		_shop_art.draw_floor(ci)
	# Everything that stands up, back to front by its bottom edge.
	var list: Array = []
	if _shop_art != null:
		_shop_art.list_actors(ci, list)
	_list_home_props(ci, list)
	var snapshot = m.online.snapshot
	var walls: Array = snapshot.wall_view.get_children() if snapshot.active else arena.walls
	if Walls.style == 1:
		_draw_standing_shadows(ci, walls)
	elif Cement.look >= 2:
		_draw_shadows(ci, walls)
	for wall: LobangWall in walls:
		var standing := wall.alive and (wall.blocks() or wall.kind == LobangWall.Kind.GATE)
		if standing:
			var grates = wall.get("grates")
			if grates != null:
				for grate: Rect2 in grates:
					list.append([grate.end.y - 0.01, _draw_grate.bind(ci, wall, _a(grate))])
			for index in wall.pieces.size():
				list.append([wall.pieces[index].end.y, _draw_piece.bind(ci, wall, index)])
		elif _pouring(wall):
			var box := wall.pieces[0]
			for piece in _footprint(wall):
				box = box.merge(piece)
			list.append([box.end.y, _draw_pour.bind(ci, wall)])
	for rect: Rect2 in arena.low_walls:
		list.append([rect.end.y, _draw_low_wall.bind(ci, rect)])
	for barrel: Vector2 in arena.barrels:
		list.append([barrel.y + 2.0, _barrel.bind(ci, roundf(barrel.x * 0.5), roundf(barrel.y * 0.5))])
	for door in arena.corner_doors:
		list.append([door.wall.hinge.y + 6.0, _draw_hinge.bind(ci, door.wall.hinge)])
	if arena.has_switch:
		list.append([arena.switch_point.y + 8.0, _draw_switch.bind(ci, arena.switch_point)])
	for loot: LobangLoot in m.resources.get_children():
		if loot.carrier == null and not loot.is_queued_for_deletion() and loot.reveal_left <= 0.0:
			list.append([loot.position.y + 8.0, _draw_gold.bind(ci, loot)])
	for item: LobangItem in m.items.get_children():
		if not item.is_queued_for_deletion():
			list.append([item.position.y + 12.0, _draw_item.bind(ci, item)])
	for i in 2:
		var player: LobangPlayer = m.players[i]
		list.append([player.position.y + player.body_radius, _draw_player.bind(ci, i)])
	if SpaceCast.on and ROCKET_STANDS:
		for t in mini(arena.homes.size(), 2):
			list.append([arena.homes[t].get_center().y, _draw_rocket_stand.bind(ci, t)])
	for fall in _falls:
		list.append([fall.at.y, _draw_fall.bind(ci, fall)])
	# User 12-11: wall chunks used to fly over everyone's heads. They skid along the floor, so they sort by where they
	# are like everything else: behind someone they pass behind, in front only once they are past that one's feet.
	for frag: Dictionary in m.debris.fragments:
		list.append([(frag.pos as Vector2).y, _draw_fragment.bind(ci, frag)])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry in list:
		(entry[1] as Callable).call()


func _draw_fragment(ci: CanvasItem, frag: Dictionary) -> void:
	var p: Vector2 = (frag.pos as Vector2) * 0.5
	var age := 1.0 - clampf(frag.left / maxf(m.debris.life, 0.01), 0.0, 1.0)
	var chunk_kind: String = frag.get("art_kind", "cement")
	_frame(ci, chunk_kind + "_chunk" if chunk_kind in ["hard", "glass", "pod"] else "cement_chunk", int(age * 3.99), p - Vector2(3, 3))


## B and C: every standing wall casts a shadow on the floor, drawn before anything stands up so nothing sits under it.
func _draw_shadows(ci: CanvasItem, walls: Array) -> void:
	for wall: LobangWall in walls:
		if wall.alive and wall.blocks():
			for piece in wall.pieces:
				Cement.shadow(ci, _a(piece))
			var grates = wall.get("grates")
			if grates != null:
				for grate: Rect2 in grates:
					Cement.shadow(ci, _a(grate))
	for rect: Rect2 in arena.low_walls:
		var r := _a(rect)
		if r.size.x >= r.size.y:
			Cement.shadow(ci, Rect2(r.position.x, r.position.y + floorf(r.size.y / 2.0) - 4, r.size.x, 8), 2.0)
		else:
			Cement.shadow(ci, Rect2(r.position.x + floorf(r.size.x / 2.0) - 4, r.position.y, 8, r.size.y), 2.0)


func _draw_standing_shadows(ci: CanvasItem, walls: Array) -> void:
	for wall: LobangWall in walls:
		if wall.alive and wall.blocks():
			for piece in wall.pieces:
				Walls.shadow(ci, _a(piece))
			var grates = wall.get("grates")
			if grates != null:
				for grate: Rect2 in grates:
					Walls.shadow(ci, _a(grate))
	if Walls.low_look != "field":
		for rect: Rect2 in arena.low_walls:
			Walls.shadow(ci, _a(rect), 2.0)


## A conveyor belt: steel rails, a drum at each end, and a dark belt with gold arrows that runs at the belt's real speed.
## The tiles are drawn running right; the transform turns them to the belt's direction.
func _draw_belt(ci: CanvasItem, strip: Dictionary) -> void:
	var mid := _sheet("belt_mid")
	if mid.is_empty():
		return
	var r := _a(strip.rect)
	var d: Vector2 = strip.dir
	var horiz := d.x != 0.0
	var length := int(r.size.x if horiz else r.size.y)
	var thick := r.size.y if horiz else r.size.x
	var frame := int(_clock * m.belt_speed * 0.5 / 2.0) % int(mid.n)
	if horiz and d.x > 0.0:
		ci.draw_set_transform(r.position, 0.0, Vector2.ONE)
	elif horiz:
		ci.draw_set_transform(Vector2(r.end.x, r.position.y), 0.0, Vector2(-1, 1))
	elif d.y > 0.0:
		ci.draw_set_transform(Vector2(r.end.x, r.position.y), PI / 2.0, Vector2.ONE)
	else:
		ci.draw_set_transform(Vector2(r.position.x, r.end.y), -PI / 2.0, Vector2.ONE)
	var x := 0
	while x < length:
		var name := "belt_mid"
		var w := mini(16, length - x)
		if x == 0:
			name = "belt_end_left"
		elif length - x <= 16:
			name = "belt_end_right"
			x = length - 16
			w = 16
		var s := _sheet(name)
		if not s.is_empty():
			ci.draw_texture_rect_region(s.tex, Rect2(x, 0, w, thick), Rect2(frame * s.w, 0, w, s.h))
		x += w
	ci.draw_set_transform(Vector2.ZERO)


func _draw_low_wall(ci: CanvasItem, rect: Rect2) -> void:
	var r := _a(rect)
	if Walls.style == 1:
		# Where someone presses against it (the force field bulges there).
		var touch: Array = []
		for player: LobangPlayer in m.players:
			if rect.grow(player.body_radius + 3.0).has_point(player.position):
				var at := (player.position * 0.5).clamp(r.position, r.end)
				touch.append(at)
		Walls.low(ci, r, _clock, touch)
		return
	_low(ci, r.position.x, r.position.y, r.size.x, r.size.y)


## The old map's switch (no art yet): a steel post with a lamp, green when the gates are open.
func _draw_switch(ci: CanvasItem, at: Vector2) -> void:
	var p := (at * 0.5).round()
	_ellipse(ci, p.x + 0.5, p.y + 4.5, 6, 1.5, Color(0, 0, 0, 0.35))
	_r(ci, p.x - 5, p.y - 6, 10, 10, K)
	_r(ci, p.x - 4, p.y - 5, 8, 8, COL.sMain)
	_r(ci, p.x - 4, p.y - 5, 8, 1, COL.sTop)
	_r(ci, p.x - 2, p.y - 3, 4, 4, Color("#62e08a") if arena.gates_open else COL.r)
	_text(ci, "SWITCH", p.x - _text_w("SWITCH") / 2.0, p.y + 7, Color(COL.h, 0.7))


func _draw_hinge(ci: CanvasItem, hinge: Vector2) -> void:
	var h := (hinge * 0.5).round()
	_r(ci, h.x - 3, h.y - 3, 6, 6, K)
	_r(ci, h.x - 2, h.y - 2, 4, 4, COL.sMain)
	_r(ci, h.x - 1, h.y - 1, 1, 1, COL.rivet)


func _draw_fall(ci: CanvasItem, fall: Dictionary) -> void:
	var kind: String = SPRITE[fall.kind]
	var team := "blue" if fall.player == 0 else "orange"
	var p: Vector2 = (fall.at * 0.5).round()
	_frame(ci, "%s_%s_fall" % [SpaceCast.sheet(kind), team], int(fall.t / 0.6 * 6.0), Vector2(p.x - 16, p.y - CENTER_ROW[kind]), fall.flip)


func _draw_top() -> void:
	var ci := _top
	_draw_planet_top(ci)
	if SpaceCast.on and ROCKET_STANDS:
		_draw_liftoffs(ci)
	# Mud flying out of a wet wall. (Flying bricks stand in the actors' depth order, 12-11.)
	for sp in _splashes:
		Cement.draw_splash_blobs(ci, sp.rect, _clock - sp.t, sp.seed)
	for spark in _sparks:
		_frame(ci, "fx_spark", int((_clock - spark.t) / SPARK_LIFE * 1.99), spark.at - Vector2(5, 5))
	_draw_stuck_top(ci)
	# Blasts: a pixel ring (fan or full circle) and the pixel word.
	for blast in m.effects.get_children():
		var progress := clampf(blast.age / LobangBang.DURATION, 0.0, 1.0)
		var fade := 1.0 - progress
		var p: Vector2 = (blast.position * 0.5).round()
		var facing: Vector2 = blast.facing
		if _is_beam(blast):
			_draw_beam(ci, blast, p, progress, false)
		else:
			var radius: float = lerpf(3.0, blast.radius * 0.5, 1.0 - fade * fade)
			var start := 0.0 if facing == Vector2.ZERO else facing.angle() - PI / 3.0
			var sweep := TAU if facing == Vector2.ZERO else TAU / 3.0
			_ring(ci, p, radius, Color(blast.color, fade))
			_ring(ci, p, radius - 1.0, Color(blast.color, fade * 0.5), start, sweep)
			if facing != Vector2.ZERO:
				_ring(ci, p, radius, Color(blast.color, fade), start, sweep)
		var word := ""
		match blast.caption:
			"PERFECT!":
				word = "text_perfect"
			"CLASH!":
				word = "text_clash"
			"BANG!":
				word = "text_bang_" + _bang_size(blast.caption, blast.radius)
			"BOOM!":
				word = "text_bang_L"
			"RAM!":
				word = "text_bang_M"
			"MISFIRE!", "BLOCK!":
				word = "text_bonk"
		var s := _sheet(word) if word != "" else {}
		if not s.is_empty():
			_frame(ci, word, int(progress * (s.n - 0.01)), Vector2(p.x - s.w / 2.0, p.y - 22 - s.h * 0.5 - 6.0 * progress).round())
		else:
			var text: String = blast.caption
			_text(ci, text, p.x - _text_w(text) / 2.0, p.y - 20 - 6.0 * progress, Color(blast.color, fade))
	# Over each player: the charge bar and the items in effect, then stars or swirl (over the facing arrow).
	for player: LobangPlayer in m.players:
		var kind: String = SPRITE[player.kind]
		var p := (player.position * 0.5).round()
		var pulling: bool = _clock - float(_state[player.player_number - 1].get("mash_t", -9.0)) < MASH_LOOK
		if not m.ui.overlay.visible and not player.charging and not pulling:
			player.draw_facing_arrow(ci, player.position * 0.5, 0.5)
		if player.charging and not _mash_tapping(player):
			_draw_chargebar(ci, player, Vector2(p.x - 22, p.y - CENTER_ROW[kind] - 6))
		if player.full_ready:
			_crackle(ci, player)
		# Items in effect: icon and seconds left under the body.
		var tags: Array = []
		if player.shoes_left > 0.0:
			tags.append([0, str(ceili(player.shoes_left))])
		if player.magnet_left > 0.0:
			tags.append([1, str(ceili(player.magnet_left))])
		if player.full_ready:
			tags.append([2, ""])
		if player.shield_left > 0.0:
			tags.append([3, str(ceili(player.shield_left))])
		if not tags.is_empty():
			var tw := -2
			for tag in tags:
				tw += 10 + (_text_w(tag[1]) + 1 if tag[1] != "" else 0) + 2
			var tx := roundf(p.x - tw / 2.0)
			var ty := p.y + 10
			_r(ci, tx - 2, ty - 1, tw + 4, 12, Color(K, 0.7))
			for tag in tags:
				_frame(ci, "item_icons", tag[0], Vector2(tx, ty))
				tx += 10
				if tag[1] != "":
					_text(ci, tag[1], tx, ty + 3, COL.w)
					tx += _text_w(tag[1]) + 1
				tx += 2
	_draw_gets(ci)
	_draw_shatters(ci)
	if Walls.style == 1:
		for i in 2:
			_xray(ci, i)
	for i in 2:
		_draw_daze(ci, i)
		_draw_hit(ci, i)
	if _shop_art != null:
		_shop_art.draw_top(ci)


# ---------------------------------------------------------------- the rocket in each home (12-10)

## User 12-10: "the rocket doesn't get built". Each home shows the comic thread's rocket lying on its two cradles (scene.py rocket_lying), one
## piece per banked part: engine, tank, window, fins, nose. Unbuilt pieces are cyan blueprint dashes. Wide homes lay it
## along x (orange's points the other way, as in scene.py); tall homes stand it nose up. Read from the base's parts_built
## and parts_total, which gameplay keeps in step with the score; with 3 parts a bank adds about two pieces.
## Sheets: art/img/rocket_{lying,up}_{blue,orange}_*_6f.png (frame = pieces built) and rocket_{lying,up}_seg_*_5f.png
## (frame = one piece's white silhouette, for the flash). Made by art/pixel/rocket_home.py.
const ROCKET_SIZE := Vector2(90, 30)
const ROCKET_SNAP := 0.5
## Each piece's centre on the lying sheet (engine, tank, window, fins, nose), for the sparks.
const ROCKET_PIECE_AT := [Vector2(11, 15), Vector2(31, 15), Vector2(52, 15), Vector2(25, 15), Vector2(72, 15)]
const ROCKET_FIRE := 11
var _rocket_seen: Array[int] = [0, 0]
var _rocket_t: Array[float] = [-9.0, -9.0]
var _rocket_from: Array[int] = [0, 0]


## v3.6 (user 12-11: "can the rocket stand upright, not lie flat"; "make the liftoff smoke better"): the rocket stands up on the deck, about
## 40 art px tall (30x44 sheet, nozzle bottom on row 40), and lifts off in a comic smoke cloud. Off = the lying rocket.
const ROCKET_STANDS := true
const STAND_BASE := 40
## Each piece's centre on the standing sheet (engine, tank, window, fins, nose), for the sparks.
const STAND_PIECE_AT := [Vector2(15, 37), Vector2(15, 26), Vector2(15, 16), Vector2(6, 32), Vector2(15, 7)]
const LIFT_IGNITE := 0.45   ## engine lit, shaking, before it moves
const SMOKE := [Color("#f4f0f8"), Color("#d2ccdf"), Color("#a7a0b8"), Color("#7a738d")]
const SMOKE_LINE := Color("#261f33")
const FLAME := [Color("#fff6d0"), Color("#ffd84a"), Color("#ff8f2a"), Color("#d83a1c")]
## v3.9 (user 12-11: "each race's ship is different", "by race, not by looks; the aliens fly a UFO", "remember it's a
## spaceship"): each team builds the ship of its character's race, same 30x44 frame and five pieces as rocket_stand,
## baked by the art team's pixel/ships/rocket_kinds.py into ship_{zip,puff,robot}_{blue,orange} and ship_*_seg.
## ZIP = flying saucer (rides up on its tractor beam, no flame), PUFF = moon rocket, robot = factory-built block rocket
## with three thrusters. Off = everyone builds rocket_stand.
const PER_RACE_SHIPS := true
const SHIP_KIND := {"agile": "zip", "mid": "puff", "heavyA": "robot"}
## Each ship's piece centres (for the sparks when a piece goes on), like STAND_PIECE_AT.
const SHIP_PIECE_AT := {
	"zip": [Vector2(15, 36), Vector2(15, 30), Vector2(15, 25), Vector2(15, 22), Vector2(15, 16)],
	"puff": [Vector2(15, 37), Vector2(15, 26), Vector2(15, 16), Vector2(7, 32), Vector2(15, 9)],
	"robot": [Vector2(15, 37), Vector2(15, 26), Vector2(15, 17), Vector2(3, 19), Vector2(15, 8)]}
## Engine x offsets from the middle (art px). The saucer has none.
const SHIP_NOZZLES := {"zip": [], "puff": [0.0], "robot": [-5.0, 0.0, 5.0]}


## The rocket's foot on the deck (art px): the middle of the home.
func _stand_base(t: int) -> Vector2:
	return _a(arena.homes[t]).get_center().round()


## Which race's ship team `t` builds: "zip", "puff", "robot", or "" for the old rocket_stand.
func _ship_kind(t: int) -> String:
	if not PER_RACE_SHIPS:
		return ""
	var kind := "puff"
	for player: LobangPlayer in m.players:
		if player.player_number == t + 1:
			kind = SHIP_KIND.get(SPRITE.get(player.kind, "mid"), "puff")
			break
	return kind if not _sheet("ship_%s_blue" % kind).is_empty() else ""


## The sheet for team `t`'s ship (or the white piece silhouettes with `seg`).
func _ship_sheet(t: int, seg := false) -> String:
	var kind := _ship_kind(t)
	return ("rocket_stand" if kind == "" else "ship_" + kind) + "_" + ("seg" if seg else ("orange" if t else "blue"))


## The standing rocket with its pieces so far. It goes see-through while someone is behind it.
func _draw_rocket_stand(ci: CanvasItem, t: int) -> void:
	var stage: int = _rocket_seen[t]
	if stage >= 5 and _clock - _rocket_t[t] < 60.0:
		return   # lifting off: drawn on top (_draw_liftoffs)
	var base := _stand_base(t)
	var at := base - Vector2(15, STAND_BASE)
	var u := (_clock - _rocket_t[t]) / ROCKET_SNAP
	if u >= 0.0 and u < 0.12:
		at.y += 1.0
	var alpha := 1.0
	var foot_y := arena.homes[t].get_center().y
	for player: LobangPlayer in m.players:
		# Only someone drawn before it (further back) and under its outline.
		var p := player.position * 0.5
		if player.position.y + player.body_radius < foot_y and absf(p.x - base.x) < 13.0 and p.y > base.y - 50.0:
			alpha = 0.45
	_frame(ci, _ship_sheet(t), stage, at, false, Color(1, 1, 1, alpha))
	if u < 0.0 or u >= 1.0:
		return
	var centres: Array = SHIP_PIECE_AT.get(_ship_kind(t), STAND_PIECE_AT)
	for piece in range(_rocket_from[t], stage):
		_frame(ci, _ship_sheet(t, true), piece, at, false, Color(1, 1, 1, pow(1.0 - u, 1.5)))
		var c: Vector2 = at + centres[piece]
		for k in 6:
			var q := (c + Vector2.from_angle(k * TAU / 6.0 + piece) * (5.0 + 13.0 * u)).round()
			var col := Color(COL.w if k % 2 else COL.u, 1.0 - u)
			_r(ci, q.x, q.y, 1, 1, col)
			if u < 0.45:
				for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
					_r(ci, q.x + d.x, q.y + d.y, 1, 1, Color(col, col.a * 0.6))


## How far (art px) a rocket has risen `e` seconds after its last piece went on.
static func liftoff_rise(e: float) -> float:
	var a := maxf(0.0, e - LIFT_IGNITE)
	return 60.0 * a * a + 10.0 * a


## The finished rocket lifting off: ignition flash and shake, a smoke cloud rolling out both ways along the deck, the
## rocket speeding up with a flame and a trail of puffs that thicken, grey and break up.
func _draw_liftoffs(ci: CanvasItem) -> void:
	for t in mini(arena.homes.size(), 2):
		if _rocket_seen[t] < 5:
			continue
		var e: float = _clock - _rocket_t[t]
		if e < 0.0 or e > 6.0:
			continue
		var base := _stand_base(t)
		var rise := liftoff_rise(e)
		var shake := (1.0 if int(e * 30.0) % 2 else -1.0) if e < 0.6 else 0.0
		var kind := _ship_kind(t)
		var beam := kind == "zip"
		var nozzles: Array = SHIP_NOZZLES.get(kind, [0.0])
		var puffs := [] if beam else _liftoff_puffs(e, base)
		var back: Array = []
		var front: Array = []
		for pf in puffs:
			(back if pf[1] < base.y - 1.0 or rise > 4.0 else front).append(pf)
		_draw_smoke(ci, back)
		if e >= 0.1:
			if beam:
				_draw_tractor_beam(ci, base, rise, e)
			else:
				var length := 4.0 + minf(16.0, 26.0 * (e - 0.1))
				for nx: float in nozzles:
					_draw_flame(ci, Vector2(base.x + nx, base.y - rise + 1.0), e, length * (0.75 if nozzles.size() > 1 else 1.0))
		var at := Vector2(base.x - 15.0 + shake, roundf(base.y - rise) - STAND_BASE)
		_frame(ci, _ship_sheet(t), 5, at)
		_draw_smoke(ci, front)
		if e >= 0.1 and e < 0.2:
			for k in 12:
				for d in range(3, 9):
					var q := base + Vector2(cos(k * TAU / 12.0) * d, 2.0 + sin(k * TAU / 12.0) * d * 0.5)
					_r(ci, roundf(q.x), roundf(q.y), 1, 1, PSY_CYAN if beam else FLAME[0])


## Every puff alive `e` s into a lift-off from `base`: [x, y, radius, shade 0-3, fade 0-1].
func _liftoff_puffs(e: float, base: Vector2) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 34:
		var born := 0.12 + 0.75 * rng.randf()
		var life := 1.3 + 0.9 * rng.randf()
		var side := -1.0 if i % 2 else 1.0
		var sp := 18.0 + 46.0 * rng.randf()
		var up := 2.0 + 10.0 * rng.randf()
		var rmax := 4.0 + 6.0 * rng.randf()
		var jitter := rng.randf()
		var a := e - born
		if a < 0.0 or a > life:
			continue
		var k := a / life
		var dist := sp * (1.0 - exp(-a * 2.2))
		out.append([base.x + side * (3.0 + dist), base.y + 1.0 - up * k - 2.0 * jitter, 1.5 + (rmax - 1.5) * minf(1.0, a * 2.5),
			mini(3, int(k * 4.2)), maxf(0.0, (k - 0.7) / 0.3)])
	var tt := LIFT_IGNITE - 0.1
	var n := 0
	while tt < minf(e, 2.2):
		var a := e - tt
		if a <= 0.9:
			var k := a / 0.9
			out.append([base.x + (_hash01(n, 3) - 0.5) * 6.0 + (_hash01(n, 4) - 0.5) * 10.0 * k, base.y - liftoff_rise(tt) + 4.0 * k,
				1.5 + 4.5 * minf(1.0, a * 3.0), mini(3, int(k * 4.0)), maxf(0.0, (k - 0.55) / 0.45)])
		tt += 1.0 / 30.0
		n += 1
	return out


static func _hash01(i: int, s: int) -> float:
	return float(((i * 73856093) ^ (s * 19349663)) % 1000) / 1000.0


## Comic smoke: one dark outline round the whole cloud, each puff shaded at the lower right and lit at the upper
## left; fading puffs shrink and thin out.
func _draw_smoke(ci: CanvasItem, puffs: Array) -> void:
	for pf in puffs:
		if pf[4] <= 0.0:
			ci.draw_circle(Vector2(pf[0], pf[1]).round(), pf[2] + 1.0, SMOKE_LINE)
	for pf in puffs:
		var c := Vector2(pf[0], pf[1]).round()
		var r: float = pf[2] * (1.0 - 0.5 * pf[4])
		var alpha: float = 1.0 - pf[4]
		var sh: int = pf[3]
		ci.draw_circle(c, r, Color(SMOKE[mini(3, sh + 1)], alpha))
		ci.draw_circle(c - Vector2(r, r) * 0.2, r * 0.85, Color(SMOKE[sh], alpha))
		if sh > 0 and r > 3.0:
			ci.draw_circle(c - Vector2(r, r) * 0.35, r * 0.35, Color(SMOKE[sh - 1], alpha))


## The saucer's lift-off: a dithered cyan tractor beam from its lens down to the deck, light motes riding up it,
## fading out as the saucer leaves.
func _draw_tractor_beam(ci: CanvasItem, base: Vector2, rise: float, e: float) -> void:
	var top := roundf(base.y - rise) - 3.0
	var bottom := base.y + 2.0
	var h := int(bottom - top)
	var fade := clampf((e - 0.1) / 0.25, 0.0, 1.0) * clampf((3.5 - e) / 1.0, 0.0, 1.0)
	if h < 1 or fade <= 0.0:
		return
	var tick := int(e * 20.0)
	for yy in h:
		var f := float(yy) / float(h)
		var half := int(2.0 + 5.0 * minf(1.0, f * float(h) / 40.0))
		for dx in range(-half, half + 1):
			var edge := absi(dx) == half
			if not edge and (dx + yy + tick) % 2 == 0:
				continue
			_r(ci, roundf(base.x) + dx, top + yy, 1, 1, Color(COL.W if edge else PSY_CYAN, fade * (0.8 if edge else 0.45)))
	for k in 6:
		var y := bottom - fmod(e * 60.0 + k * 11.0, float(h))
		var x := roundf(base.x) + roundi((_hash01(k, 9) - 0.5) * 6.0)
		_r(ci, x, roundf(y), 1, 1, Color(COL.W, fade))
	for k in 16:
		var q := base + Vector2(cos(k * TAU / 16.0) * 8.0, 2.0 + sin(k * TAU / 16.0) * 3.0)
		if (k + tick) % 2 == 0:
			_r(ci, roundf(q.x), roundf(q.y), 1, 1, Color(PSY_CYAN, fade * 0.8))


func _draw_flame(ci: CanvasItem, nozzle: Vector2, e: float, length: float) -> void:
	var L := int(length) + (2 if int(e * 24.0) % 2 else 0)
	for dy in L:
		var f := float(dy) / maxf(L, 1)
		var half := 3.5 * (1.0 - f) + 0.5
		for dx in range(-int(half), int(half) + 1):
			var edge := absf(dx) / maxf(half, 1.0)
			_r(ci, roundf(nozzle.x) + dx, roundf(nozzle.y) + dy, 1, 1, FLAME[mini(3, int(f * 2.2 + edge * 1.6))])


## Pieces shown (0-5) for `built` of `total` parts: all five only when the rocket is complete.
static func rocket_stage(built: int, total: int) -> int:
	if total <= 0 or built <= 0:
		return 0
	if built >= total:
		return 5
	return mini(4, ceili(built * 5.0 / total))


## The launch deck under the rocket (scene.py home()), baked into the floor image. 12-11 (the user picked "B" of three
## mockups; the old full team colour was too loud and the fighters got lost on it): steel plates in a muted, greyed
## team tint, seams every 12, halftone dots, a yellow-black hazard edge, a dotted team line inside it and corner lights.
const DECK := [
	{"base": Color("#2a3f5c"), "seam": Color("#1c2c43"), "dot": Color("#38557a")},
	{"base": Color("#553a30"), "seam": Color("#3c2820"), "dot": Color("#6e4c3e")},
]


func _deck(img: Image, r: Rect2i, tm: Dictionary) -> void:
	var pal: Dictionary = DECK[maxi(TEAMS.find(tm), 0)]
	img.fill_rect(r, pal.base)
	for x in range(r.position.x, r.end.x, 12):
		for y in range(r.position.y, r.end.y):
			_put(img, x, y, pal.seam)
	for y in range(r.position.y, r.end.y, 12):
		for x in range(r.position.x, r.end.x):
			_put(img, x, y, pal.seam)
	for y in range(r.position.y + 2, r.end.y - 2, 4):
		for x in range(r.position.x + 2 + ((y - r.position.y) / 4 % 2) * 2, r.end.x - 2, 4):
			_put(img, x, y, pal.dot)
	# Hazard edge all round: 2 px blocks every 4 px, yellow and black by turns.
	for x in range(r.position.x, r.end.x, 4):
		var c: Color = COL.h if ((x - r.position.x) / 4) % 2 else K
		img.fill_rect(Rect2i(x, r.position.y, mini(2, r.end.x - x), 2), c)
		img.fill_rect(Rect2i(x, r.end.y - 2, mini(2, r.end.x - x), 2), c)
	for y in range(r.position.y + 4, r.end.y - 4, 4):
		var c: Color = COL.h if ((y - r.position.y) / 4) % 2 else K
		img.fill_rect(Rect2i(r.position.x, y, 2, mini(2, r.end.y - y)), c)
		img.fill_rect(Rect2i(r.end.x - 2, y, 2, mini(2, r.end.y - y)), c)
	# A dotted team line just inside the edge.
	var inner := r.grow(-3)
	for x in range(inner.position.x, inner.end.x, 2):
		_put(img, x, inner.position.y, tm.D)
		_put(img, x, inner.end.y - 1, tm.D)
	for y in range(inner.position.y, inner.end.y, 2):
		_put(img, inner.position.x, y, tm.D)
		_put(img, inner.end.x - 1, y, tm.D)
	# Corner lights in the team colour.
	for p: Vector2i in [Vector2i(r.position.x + 5, r.position.y + 5), Vector2i(r.end.x - 6, r.position.y + 5), Vector2i(r.position.x + 5, r.end.y - 6), Vector2i(r.end.x - 6, r.end.y - 6)]:
		_put(img, p.x, p.y, tm.L)
		_put(img, p.x - 1, p.y, tm.M)
		_put(img, p.x + 1, p.y, tm.M)


func _draw_rockets(ci: CanvasItem) -> void:
	for t in mini(arena.homes.size(), 2):
		var built := int(m.scores[t])
		var total := int(m.target_score)
		if t < m.banks.size() and "parts_built" in m.banks[t]:
			built = m.banks[t].parts_built
			total = m.banks[t].parts_total
		var stage := rocket_stage(built, total)
		if stage < _rocket_seen[t]:
			_rocket_seen[t] = stage  # a new match
			_rocket_t[t] = -9.0
		elif stage > _rocket_seen[t]:
			_rocket_from[t] = _rocket_seen[t]
			_rocket_seen[t] = stage
			_rocket_t[t] = _clock
			_play("rocket_full" if stage == 5 else "rocket_part")
		var home := _a(arena.homes[t])
		if ROCKET_STANDS:
			# v3.5: the rocket stands on its pad in the middle of the deck; the body is drawn with everything that
			# stands up (_draw_rocket_stand), the lift-off on top of everything (_draw_liftoffs).
			var base := _stand_base(t)
			_frame(ci, "rocket_pad_" + ("orange" if t else "blue"), 0, base - Vector2(15, 4))
			continue
		var up := home.size.y > home.size.x
		var flip := t == 1 and not up
		var size := Vector2(ROCKET_SIZE.y, ROCKET_SIZE.x) if up else ROCKET_SIZE
		var at := (home.get_center() - size * 0.5).round()
		var u := (_clock - _rocket_t[t]) / ROCKET_SNAP
		# A new piece lands with a 1 px drop.
		if u >= 0.0 and u < 0.12:
			at.y += 1.0
		if stage == 5:
			_rocket_fire(ci, at, up, flip)
		_frame(ci, ("rocket_up_" if up else "rocket_lying_") + ("orange" if t else "blue"), stage, at, flip)
		if u < 0.0 or u >= 1.0:
			continue
		for piece in range(_rocket_from[t], stage):
			_frame(ci, "rocket_up_seg" if up else "rocket_lying_seg", piece, at, flip, Color(1, 1, 1, pow(1.0 - u, 1.5)))
			var c := _rocket_point(ROCKET_PIECE_AT[piece], at, up, flip)
			for k in 6:
				var p := (c + Vector2.from_angle(k * TAU / 6.0 + piece) * (5.0 + 13.0 * u)).round()
				var col := Color(COL.w if k % 2 else COL.u, 1.0 - u)
				_r(ci, p.x, p.y, 1, 1, col)
				if u < 0.45:
					for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
						_r(ci, p.x + d.x, p.y + d.y, 1, 1, Color(col, col.a * 0.6))


## A point on the lying sheet moved to where the sheet is drawn (mirrored for orange; tall homes turn it nose up,
## like PIL's rotate(90): (x, y) -> (y, 89 - x)).
static func _rocket_point(p: Vector2, at: Vector2, up: bool, flip: bool) -> Vector2:
	if up:
		return at + Vector2(p.y, ROCKET_SIZE.x - 1.0 - p.x)
	if flip:
		return at + Vector2(ROCKET_SIZE.x - 1.0 - p.x, p.y)
	return at + p


## The complete rocket's engine fires (it has won): a short flickering flame out of the nozzle, darker at the edges.
func _rocket_fire(ci: CanvasItem, at: Vector2, up: bool, flip: bool) -> void:
	var flick := int(_clock * 12.0) % 2
	var length := ROCKET_FIRE + flick * 2
	for dx in range(1, length + 1):
		var f := float(dx) / length
		var half := lerpf(6.0, 1.0, f)
		for dy in range(-int(half), int(half) + 1):
			var edge := absf(dy) / maxf(half, 1.0)
			var c: Color = COL.w if edge < 0.35 and f < 0.4 else (COL.Y if edge < 0.6 and f < 0.75 else (COL.h if edge < 0.85 else COL.r))
			if f > 0.7 and (dx + dy + flick) % 2:
				continue
			var p := _rocket_point(Vector2(4 - dx, 15 + dy), at, up, flip)
			_r(ci, p.x, p.y, 1, 1, c)


## Lava bubbles (art_lava.gd): swell for half the loop, pop, splash two drops, rest. Never the brightest yellow.
func _draw_bubbles(ci: CanvasItem) -> void:
	var t := Lava.phase(_clock)
	for b: Array in _lava_bubbles:
		var p: Vector2 = b[0]
		var ph := fmod(t / TAU * 4.0 + float(b[1]) * 4.0, 4.0)
		if ph < 2.0:
			_ellipse(ci, p.x, p.y, 1.0 + ph * 0.6, 1.0 + ph * 0.4, Lava.LV.hi)
			_r(ci, p.x - 1, p.y - 1, 1, 1, Lava.LV.hot)
		elif ph < 2.4:
			_r(ci, p.x - 2, p.y - 1, 1, 1, Lava.LV.hot)
			_r(ci, p.x + 2, p.y - 2, 1, 1, Lava.LV.hot)



# ---------------------------------------------------------------- v3.8 home props

## User 12-11: "the base is too empty, put some base things there so it looks like a base; make them breakable, but
## they mustn't get in anyone's way". Props on each home deck, drawn like everything that stands (sorted by their feet)
## but with no body: players walk through them. A BANG strip (or a misfire) that reaches one knocks it over with
## sparks and dust, and they are all back for the next match. A HOME sign floats over each deck and lights up while
## that team carries parts. Sheets from art_home/tools/bake_home_props.py: 8 idle frames + 2 broken.
## Layouts by the shape of the home, [prop, feet (art px from the home's top-left, blue home), mirrored]; the orange
## home is the blue one mirrored left to right. "wide" = the four-corners / back-to-back homes (120 x 38; the bottom
## rows hide behind the wall's top face), "small" = the tutorial's 52 x 80 (scaled to other small homes), "tall" =
## level 1's 72 x 336 side homes.
const HOME_LAYOUTS := {
	"wide": {"size": Vector2(120, 38), "props": [["console", Vector2(9, 12), false], ["canisters", Vector2(23, 11), false],
		["toolbox", Vector2(8, 26), false], ["tanks", Vector2(100, 26), false], ["flood", Vector2(86, 12), true],
		["dish", Vector2(103, 13), false], ["flag", Vector2(116, 22), false]],
		"sign": Vector2(80, 26), "cable": [Vector2(15, 9), Vector2(24, 16), Vector2(42, 19), Vector2(48, 19)], "flood_to": Vector2(62, 12)},
	"small": {"size": Vector2(52, 80), "props": [["canisters", Vector2(8, 22), false], ["flag", Vector2(47, 18), false],
		["dish", Vector2(45, 36), false], ["console", Vector2(9, 78), false], ["toolbox", Vector2(8, 52), false],
		["tanks", Vector2(42, 78), false]],
		"sign": Vector2(44, 62), "cable": [Vector2(14, 74), Vector2(18, 62), Vector2(22, 50), Vector2(24, 46)]},
	"tall": {"size": Vector2(72, 336), "props": [["console", Vector2(12, 40), false], ["canisters", Vector2(58, 36), false],
		["flag", Vector2(64, 64), false], ["dish", Vector2(12, 74), false], ["flood", Vector2(58, 118), true],
		["toolbox", Vector2(12, 252), false], ["tanks", Vector2(54, 300), false]],
		"sign": Vector2(36, 128), "cable": [Vector2(17, 37), Vector2(22, 90), Vector2(30, 140), Vector2(34, 166)], "flood_to": Vector2(36, 160)},
}
const HOME_CABLE := Color("#2a4262")
const HOME_DEBRIS := [Color("#8b9bb0"), Color("#4a6e94"), Color("#2a4262")]
## How far past a BANG strip's edge (world px) a prop still gets knocked over.
const HOME_PROP_REACH := 8.0


func _home_layout(r: Rect2) -> Dictionary:
	if r.size.x >= 100.0 and r.size.y < 60.0:
		return HOME_LAYOUTS.wide
	if r.size.y >= 200.0:
		return HOME_LAYOUTS.tall
	return HOME_LAYOUTS.small


## Builds the props for the current map's homes (again when the map or the match changes).
func _ensure_home_props() -> void:
	var key := str(arena.homes)
	if key == _home_key:
		return
	_home_key = key
	_home_props.clear()
	_home_extras.clear()
	if not SpaceCast.on:
		return
	for t in mini(arena.homes.size(), 2):
		var r := _a(arena.homes[t])
		var lay: Dictionary = _home_layout(r)
		var k: Vector2 = r.size / (lay.size as Vector2)
		var place := func(v: Vector2) -> Vector2:
			var q := (v * k).round()
			return r.position + Vector2(r.size.x - q.x if t == 1 else q.x, q.y)
		var n := 0
		for entry: Array in lay.props:
			_home_props.append({"name": entry[0], "team": t, "at": place.call(entry[1]), "flip": (entry[2] as bool) != (t == 1),
				"broken": false, "broke_t": -9.0, "phase": n * 3, "seed": t * 31 + n * 7})
			n += 1
		var cable: Array = []
		for v: Vector2 in lay.cable:
			cable.append(place.call(v))
		var extra := {"team": t, "sign": place.call(lay.sign), "cable": cable, "flood_to": null}
		if lay.has("flood_to"):
			extra.flood_to = place.call(lay.flood_to)
		_home_extras.append(extra)


## A new BANG (or misfire) knocks over every home prop its strip (or ring) reaches.
func _break_home_props(blast: Node) -> void:
	_ensure_home_props()
	var beam := _is_beam(blast)
	var caption: String = blast.caption
	if not beam and caption != "MISFIRE!":
		return
	for prop in _home_props:
		if prop.broken:
			continue
		var w: Vector2 = (prop.at as Vector2) * 2.0 + Vector2(0, -8)
		var hit := false
		if beam:
			var d: Vector2 = (blast.facing as Vector2).normalized()
			var o: Vector2 = blast.position - d * float(blast.beam_back)
			var rel := w - o
			var along := rel.dot(d)
			var side := absf(rel.dot(Vector2(-d.y, d.x)))
			hit = along > -HOME_PROP_REACH and along < float(blast.beam_back) + float(blast.beam_tip) + HOME_PROP_REACH \
				and side < float(blast.beam_width) * 0.5 + HOME_PROP_REACH
		else:
			hit = w.distance_to(blast.position) < float(blast.radius) + HOME_PROP_REACH
		if hit:
			prop.broken = true
			prop.broke_t = _clock
			_sparks.append({"at": (prop.at as Vector2) + Vector2(0, -6), "t": _clock})
			_puffs.append({"at": prop.at, "t": _clock, "flip": false})
			_puffs.append({"at": (prop.at as Vector2) + Vector2(4, 0), "t": _clock, "flip": true})
			_play("bonk")


## Floor level: the cables from the console to the rocket pad, the floodlight's soft cone on the rocket, and the
## bits lying around each broken prop.
func _draw_home_floor(ci: CanvasItem) -> void:
	_ensure_home_props()
	for extra in _home_extras:
		var pts: Array = extra.cable
		for j in pts.size() - 1:
			var a: Vector2 = pts[j]
			var b: Vector2 = pts[j + 1]
			var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
			for k in n + 1:
				var q := a.lerp(b, float(k) / maxf(n, 1)).round()
				_r(ci, q.x, q.y, 1, 1, HOME_CABLE)
		if extra.flood_to == null:
			continue
		for prop in _home_props:
			if prop.name == "flood" and prop.team == extra.team and not prop.broken:
				var apex: Vector2 = (prop.at as Vector2) + Vector2(-2 if prop.flip else 2, -10)
				var to: Vector2 = extra.flood_to
				ci.draw_colored_polygon(PackedVector2Array([apex, to + Vector2(-10, 6), to + Vector2(4, -8)]), Color(1.0, 0.98, 0.88, 0.16))
	for prop in _home_props:
		if not prop.broken:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = prop.seed
		for k in 7:
			var q: Vector2 = (prop.at as Vector2) + Vector2(rng.randi_range(-8, 8), rng.randi_range(-3, 3))
			_r(ci, q.x, q.y, 1, 1, HOME_DEBRIS[rng.randi_range(0, 2)])


## The props and the signs join the list of things that stand, sorted by their feet (world y).
func _list_home_props(ci: CanvasItem, list: Array) -> void:
	for prop in _home_props:
		list.append([(prop.at as Vector2).y * 2.0, _draw_home_prop.bind(ci, prop)])
	for extra in _home_extras:
		list.append([(extra.sign as Vector2).y * 2.0, _draw_home_sign.bind(ci, extra)])


func _draw_home_prop(ci: CanvasItem, prop: Dictionary) -> void:
	var name := "home_%s_%s" % [prop.name, "orange" if prop.team == 1 else "blue"]
	var s := _sheet(name)
	if s.is_empty():
		return
	var f := 8 + int(_clock * 7.0) % 2 if prop.broken else (int(_clock * 8.0) + int(prop.phase)) % 8
	var at: Vector2 = (prop.at as Vector2) - Vector2(int(s.w) / 2, int(s.h) - 1)
	if prop.broken and _clock - float(prop.broke_t) < 0.12:
		at.y -= 1.0   # knocked over: a little jolt
	_frame(ci, name, f, at, prop.flip)


## Lit (brighter, bobbing harder, the arrow bouncing) while anyone on that team carries parts.
func _draw_home_sign(ci: CanvasItem, extra: Dictionary) -> void:
	var active := false
	for player: LobangPlayer in m.players:
		if player.player_number - 1 == extra.team and _carry_load(player) > 0:
			active = true
	var name := "home_%s_%s" % ["signon" if active else "sign", "orange" if extra.team == 1 else "blue"]
	var s := _sheet(name)
	if s.is_empty():
		return
	_frame(ci, name, int(_clock * 8.0) % 8, (extra.sign as Vector2) - Vector2(int(s.w) / 2, int(s.h) - 1))


# ---------------------------------------------------------------- stuck parts (user 12-11)

## Stuck parts (user 12-11; sprites and look from the stuck-parts thread: stuck_{back,front,hole}, rubble_pile,
## drill_bit (bake_drill.py), {zip,puff,robot}_*_mash, and stucktilt_* = each part upside down leaning 22 degrees, baked by the
## art team's pixel/stuck/bake_stuck_tilt.py). A part sits nose-first in the ground or under a heap of wreckage. Each tap: the
## tapper's pulling pose (ZIP lifts by telekinesis, PUFF butts it, the robot drills), the part wobbles (rows shifted,
## not rotated, so the pixels stay clean) and rises, dirt or a chunk flies, and a row of cells over it fills. Out: a
## word, a ring, it hangs a moment and flies up onto the head; a hole stays in the ground a while.
const MASH_LOOK := 0.35
const MASH_HIT := 0.09
const MASH_RISE := 6.0
const PULL_HOLD := 0.08
const PULL_FLY := 0.2
const WORD_LIFE := 0.7
const HOLE_LIFE := 4.0
## v3.10 (user 12-11: "the key to press over a buried part isn't obvious enough"): how near (world px past the reach)
## a player gets before the big key prompt shows over a stuck part.
const MASH_PROMPT_NEAR := 60.0
## The tutorial's demos drive the players as bots but still want the key prompt shown (user 12-11).
var prompt_bots := false
## The key prompt's height over the progress cells (words + keycap), art px.
const MASH_PROMPT_H := 36.0
var _font57: Texture2D
## The robot's drill (drill_bit_16x14_3f, baked by pixel/stuck/bake_drill.py): its chuck's left column, top row
## (sprite px 0,3) goes on the claw's front edge, which is at robot mash px (29,16) on frame 0 and (31,17) on the hit
## frame. DRILL_TIP is the bit's point in the drill sprite.
const DRILL_AT := [Vector2(29, 16), Vector2(31, 17)]
const DRILL_W := 16.0
const DRILL_TIP := Vector2(14, 11)
const STUCK_GOLD := Color("#ffd45d")
const STUCK_GREY := Color("#6b7280")
const STUCK_DIRT := [Color("#3a2d45"), Color("#4b3b58"), Color("#55456a")]
const STUCK_PLATE := [Color("#8d9cad"), Color("#5f6b79"), Color("#d5dde6"), Color("#3d3049")]
## Where the cracks run out from the hole (degrees, length), one more per quarter of the way out.
const STUCK_CRACKS := [[175.0, 14.0], [205.0, 17.0], [320.0, 16.0], [25.0, 18.0]]
var _mash_fx := {}
var _stuck_bits: Array[Dictionary] = []
var _stuck_words: Array[Dictionary] = []
var _stuck_holes: Array[Dictionary] = []


## A tap on BANG right now pulls at a stuck part (so no charge bar or aim strip for it).
func _mash_tapping(player: LobangPlayer) -> bool:
	return player.charging and player.charge_time < player.mash_tap and m.has_method("mash_target") and m.mash_target(player) != null


func _on_part_mashed(player: LobangPlayer, loot: LobangLoot, freed: bool) -> void:
	var i := player.player_number - 1
	var st: Dictionary = _state[i]
	st.mash_t = _clock
	st.mash_loot = loot
	var id := loot.get_instance_id()
	var fx: Dictionary = _mash_fx.get(id, {"chunks": 0, "sign": 1.0, "kind": 1})
	if int(loot.stuck) != 0:
		fx.kind = int(loot.stuck)
	fx.t = _clock
	fx.by = i
	fx.sign = -float(fx.sign)
	_mash_fx[id] = fx
	var kind: String = SPRITE[player.kind]
	var p := (loot.position * 0.5).round()
	var away: float = signf(loot.position.x - player.position.x) if absf(loot.position.x - player.position.x) > 1.0 else 1.0
	if int(fx.kind) == 1:
		for k in 3 + randi() % 3:
			_stuck_bits.append({"at": p + Vector2(randf_range(-4.0, 4.0), 3.0), "v": Vector2(randf_range(-28.0, 28.0) + away * 12.0, randf_range(-60.0, -30.0)),
					"t": _clock, "life": randf_range(0.3, 0.45), "c": STUCK_DIRT[randi() % STUCK_DIRT.size()], "s": 1.0})
		_play("bonk", randf_range(1.4, 1.7) if kind != "heavyA" else randf_range(1.9, 2.2), -13.0)
	else:
		var chunks := 6 if freed else clampi(int(loot.mash * 6.0 + 0.0001), 0, 6)
		for k in chunks - int(fx.chunks):
			var c: Color = STUCK_PLATE[randi() % 2] if randi() % 2 == 0 else STUCK_DIRT[1]
			_stuck_bits.append({"at": p + Vector2(randf_range(-6.0, 6.0), randf_range(-10.0, -4.0)), "v": Vector2(away * randf_range(30.0, 60.0), randf_range(-70.0, -40.0)),
					"t": _clock, "life": 0.5, "c": c, "s": 2.0})
			_puffs.append({"at": p + Vector2(away * 6.0, 4.0), "t": _clock, "flip": away < 0.0})
		if chunks > int(fx.chunks):
			_play("crumble", randf_range(1.2, 1.5), -9.0)
		else:
			_play("bonk", randf_range(1.2, 1.5), -14.0)
		fx.chunks = chunks
	if not freed:
		return
	var word := "FREE!"
	var wc: Color = COL.W
	if int(fx.kind) == 1:
		match kind:
			"agile":
				word = "WHOOP!"
				wc = PSY_CYAN
			"heavyA":
				word = "CRACK!"
				wc = STUCK_GOLD
			_:
				word = "POP!"
		_stuck_holes.append({"at": p, "t": _clock})
		for k in 6:
			_stuck_bits.append({"at": p + Vector2(randf_range(-6.0, 6.0), 3.0), "v": Vector2(randf_range(-45.0, 45.0), randf_range(-80.0, -40.0)),
					"t": _clock, "life": 0.5, "c": STUCK_DIRT[randi() % STUCK_DIRT.size()], "s": 1.0})
	_stuck_words.append({"at": p + Vector2(0, -18), "t": _clock, "word": word, "c": wc, "ring": p + Vector2(0, 4)})
	_play("item_pop", 1.0, -6.0)
	if loot.carrier == player:
		st.pull_t = _clock
		st.pull_from = p + Vector2(0, -6)


## Where the part just pulled out is on its way up to the head: it hangs a moment where it came out, then flies up.
func _pull_flight(st: Dictionary, at: Vector2) -> Vector2:
	var e: float = _clock - float(st.get("pull_t", -9.0))
	if e >= PULL_HOLD + PULL_FLY:
		return at
	var from: Vector2 = (st.pull_from as Vector2) - Vector2(8, 13)
	if e < PULL_HOLD:
		return from
	var u := (e - PULL_HOLD) / PULL_FLY
	return (from.lerp(at, u) + Vector2(0, -sin(u * PI) * 8.0)).round()


func _draw_stuck(ci: CanvasItem, loot: LobangLoot) -> void:
	var p := (loot.position * 0.5).round()
	var id := loot.get_instance_id()
	var fx: Dictionary = _mash_fx.get(id, {"chunks": 0, "sign": 1.0})
	fx.kind = int(loot.stuck)
	_mash_fx[id] = fx
	var since: float = _clock - float(fx.get("t", -9.0))
	var pressed := since < MASH_HIT + 0.03
	var by: int = int(fx.get("by", -1))
	var by_kind: String = SPRITE[m.players[by].kind] if by >= 0 else ""
	var part := _part_name(loot)
	var glint := int(_clock * 2.5 + float(id % 7)) % 5 == 0
	if int(loot.stuck) == 1:
		var gy := p.y + 4.0
		_frame(ci, "stuck_back", 0, Vector2(p.x - 20, gy - 8))
		for k in mini(int(loot.mash * 4.0), STUCK_CRACKS.size()):
			var a := deg_to_rad(float(STUCK_CRACKS[k][0]))
			var dir := Vector2(cos(a), sin(a) * 0.5)
			_line(ci, (Vector2(p.x, gy) + dir * 5.0).round(), (Vector2(p.x, gy) + dir * float(STUCK_CRACKS[k][1])).round(), K)
		var tilt := "stucktilt_" + part.trim_prefix("debris_")
		var s := _sheet(tilt)
		var sink := roundf(loot.mash * MASH_RISE)
		if not s.is_empty():
			var ground := 24 + int(sink)
			var lean := (3.0 + float(loot.mash_taps) * 0.5) * float(fx.sign) if pressed else 0.0
			var o := Vector2(p.x - 24, gy - 24 - sink)
			if by_kind == "agile" and since < MASH_LOOK:
				# ZIP's telekinesis has hold of it: a cyan outline, like the parts it carries.
				var white := _white(tilt)
				for off in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					for r in range(8, mini(ground + 1, 48)):
						var sh := roundf(-lean / 5.0 * float(ground - r) / 8.0)
						ci.draw_texture_rect_region(white, Rect2(o.x + sh + off.x, o.y + r + off.y, 48, 1), Rect2(0, r, 48, 1), Color(PSY_CYAN, 0.8 if pressed else 0.5))
			for r in range(8, mini(ground + 1, 48)):
				var sh := roundf(-lean / 5.0 * float(ground - r) / 8.0)
				ci.draw_texture_rect_region(s.tex, Rect2(o.x + sh, o.y + r, 48, 1), Rect2(0, r, 48, 1))
		_frame(ci, "stuck_front", 0, Vector2(p.x - 20, gy - 8))
		if glint:
			_r(ci, p.x + 5, gy - 17 - sink, 1, 3, COL.W)
			_r(ci, p.x + 4, gy - 16 - sink, 3, 1, COL.W)
	else:
		var chunks := clampi(int(loot.mash * 6.0 + 0.0001), 0, 6)
		var shake := float(fx.sign) if pressed else 0.0
		if _sheet("rubble_heap").is_empty():
			_ellipse(ci, p.x + 0.5, p.y + 6.5, 6, 1.5, Color(0, 0, 0, 0.3))
			_frame(ci, part, 0, p - Vector2(8, 13))
			_frame(ci, "rubble_pile", chunks, Vector2(p.x - 18 + shake, p.y - 16))
			if glint:
				_r(ci, p.x + 6, p.y - 12, 1, 1, COL.W)
		else:
			# v3.10 (user 12-11: "make the rubble more obvious"): a bigger heap of hull plates, a hazard beam and a
			# pipe on a scorched mound, the part's top peeking out, and a gold dashed ring on the ground round it.
			_draw_heap_ring(ci, p, chunks)
			_frame(ci, part, 0, p - Vector2(8, 13))
			_frame(ci, "rubble_heap", chunks, Vector2(p.x - 24 + shake, p.y - 24))
			if glint or pressed:
				_r(ci, p.x + 5, p.y - 16, 1, 3, COL.W)
				_r(ci, p.x + 4, p.y - 15, 3, 1, COL.W)
	if pressed and by_kind == "mid":
		# PUFF butts it: three white strike lines on the side it came from.
		var side := -1.0 if m.players[by].position.x < loot.position.x else 1.0
		for k in 3:
			var y0 := p.y - 9.0 + k * 4.0
			_r(ci, p.x + side * (7.0 + (k % 2)), y0, side * 3.0 if side > 0 else 3.0, 1, COL.W)
	if pressed and by_kind == "heavyA" and int(loot.stuck) == 1:
		for k in 3:
			var q := Vector2(p.x + randf_range(-4.0, 4.0), p.y + randf_range(-6.0, 2.0)).round()
			_r(ci, q.x, q.y, 1, 1, STUCK_GOLD if k % 2 == 0 else COL.W)


## The pulling pose's own effect, on top of the sprite: ZIP's telekinetic beam from the antenna to the part, the
## robot's drill bit on its claw.
func _draw_mash_tool(ci: CanvasItem, st: Dictionary, kind: String, top: Vector2, flip: bool, frame: int) -> void:
	var loot = st.get("mash_loot")
	if loot == null or not is_instance_valid(loot) or int(loot.stuck) == 0:
		return
	var hit := frame == 1
	var sink := roundf(float(loot.mash) * MASH_RISE)
	var target: Vector2 = ((loot.position as Vector2) * 0.5).round() + Vector2(0, -6.0 - sink)
	match kind:
		"agile":
			var tip := top + (Vector2(14, 9) if flip else Vector2(17, 9))
			var d := target - tip
			if d.length() < 2.0:
				return
			var n := d.orthogonal().normalized()
			var w := 2.5 if hit else 1.5
			_fill_dither(ci, PackedVector2Array([tip, target + n * w, target - n * w]), PSY_CYAN, 0.75 if hit else 0.4, tip, d.normalized(), d.length())
			var wob := Vector2(0, roundf(sin(_clock * 40.0)))
			_line(ci, tip.round(), (target + wob).round(), Color(COL.W, 0.85 if hit else 0.35))
			for k in 2:
				var q := (target + Vector2(_hash01(int(_clock * 10.0), k) * 10.0 - 5.0, -_hash01(int(_clock * 10.0), k + 5) * 8.0)).round()
				_r(ci, q.x, q.y, 1, 1, Color(PSY_CYAN if k == 0 else COL.W, 0.9))
		"heavyA":
			# The chuck sits on the claw's front edge and moves with the claw on the hit frame.
			var edge: Vector2 = DRILL_AT[1 if hit else 0]
			var at := top + Vector2((31.0 - edge.x) - (DRILL_W - 1.0) if flip else edge.x, edge.y - 3.0)
			var spin := 30.0 if _clock - float(st.get("mash_t", -9.0)) < 0.15 else 12.0
			_frame(ci, "drill_bit", int(_clock * spin) % 3, at, flip)
			if hit:
				var tip := at + Vector2(DRILL_W - 1.0 - DRILL_TIP.x if flip else DRILL_TIP.x, DRILL_TIP.y)
				for k in 3:
					_r(ci, roundf(tip.x + randf_range(-2.0, 2.0)), roundf(tip.y + randf_range(-2.0, 1.0)), 1, 1, STUCK_GOLD if k != 1 else COL.W)


## Whether the key prompt over progress cells at `cells_y` (art px) would run past the top of the floor (under the
## score bar), so it hangs under the part instead.
func _mash_prompt_below(cells_y: float) -> bool:
	return cells_y - MASH_PROMPT_H < _a(arena.floor_rect).position.y + 2.0


## A gold dashed ring on the ground round a wreckage heap, turning slowly and breathing, so a buried part stands out
## from across the map. It shrinks as the heap is cleared.
func _draw_heap_ring(ci: CanvasItem, p: Vector2, chunks: int) -> void:
	var rx := 26.0 - float(chunks)
	var ry := 9.0 - float(chunks) * 0.4
	var a := 0.4 + 0.25 * sin(_clock * 4.0)
	var n := 56
	var turn := int(_clock * 10.0)
	for k in n:
		if ((k + turn) / 4) % 2 == 1:
			continue
		var t := TAU * float(k) / float(n)
		_r(ci, roundf(p.x + cos(t) * rx), roundf(p.y + 6.0 + sin(t) * ry), 1, 1, Color(STUCK_GOLD, a))


## The UI's 5x7 font, `k` times its size, in art px. Returns the width.
func _text57(ci: CanvasItem, text: String, x: float, y: float, c: Color, k := 1) -> int:
	if _font57 == null:
		_font57 = load("res://art/ui/font57.png")
	var cx := roundf(x)
	for ch in text.to_upper():
		var g: Vector2i = LobangUIFont.F57.get(ch, LobangUIFont.F57[" "])
		ci.draw_texture_rect_region(_font57, Rect2(cx, roundf(y), g.y * k, 7 * k), Rect2(g.x, 0, g.y, 7), c)
		cx += (g.y + 1) * k
	return int(cx - roundf(x)) - k


static func _text57_w(text: String, k := 1) -> int:
	var w := -1
	for ch in text.to_upper():
		w += LobangUIFont.F57.get(ch, LobangUIFont.F57[" "]).y + 1
	return maxi(0, w) * k


## Over a stuck part, for the nearest (human) player: a big keycap with their BANG key that bobs while they can tap
## and goes down white on each tap, with what to do under it (TAP FAST! / FACE IT / GET CLOSER). `bottom` is the top
## of the progress cells, or with `below` (a part near the top edge) the bottom of the cells, and it all hangs under.
func _draw_mash_prompt(ci: CanvasItem, loot: LobangLoot, who: LobangPlayer, cx: float, bottom: float, since: float, below := false) -> void:
	var can: bool = m.mash_target(who) == loot
	var in_reach := who.position.distance_to(loot.position) <= who.body_radius + float(m.mash_reach)
	var tc: Dictionary = TEAMS[who.player_number - 1]
	var key := "CLICK" if who.mouse_controls else ("E" if who.player_number == 1 else "1")
	var hit: bool = since < 0.1 and loot.mash_by == who
	var say := "TAP FAST!" if can else ("FACE IT" if in_reach else "GET CLOSER")
	var sw := _text57_w(say)
	var ty := bottom + 2.0 if below else bottom - 9.0
	_text57(ci, say, cx - floorf(sw * 0.5) + 1, ty + 1, K)
	_text57(ci, say, cx - floorf(sw * 0.5), ty, STUCK_GOLD if can else Color(COL.W, 0.75))
	var kw := float(_text57_w(key, 2) + 8)
	var kh := 18.0
	var bob := roundf(sin(_clock * 9.0)) if can and not hit else 0.0
	var kx := cx - floorf(kw * 0.5)
	var ky := (ty + 12.0 if below else ty - 4.0 - kh - 2.0) + bob
	var down := 2.0 if hit else 0.0
	var fade := 1.0 if can else 0.6
	if can:
		_r(ci, kx - 3, ky - 3 + down, kw + 6, kh + 8 - down, Color(tc.L, 0.95 if hit else 0.45 + 0.2 * sin(_clock * 9.0)))
	_r(ci, kx - 1, ky - 1 + down, kw + 2, kh + 4 - down, Color(K, fade))
	_r(ci, kx, ky + kh - 1, kw, 2, Color("#18212e", fade))
	_r(ci, kx, ky + down, kw, kh - 1, Color(COL.W) if hit else Color("#33435a", fade))
	if not hit:
		_r(ci, kx, ky, kw, 1, Color("#4a5d78", fade))
		_r(ci, kx, ky + kh - 2, kw, 1, Color("#232f40", fade))
	_text57(ci, key, kx + 4, ky + down + 2, tc.D if hit else Color(COL.W, fade), 2)
	if hit:
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var c0 := Vector2(cx + sx * (kw * 0.5 + 4.0), ky + kh * 0.5 + sy * (kh * 0.5 + 3.0))
				_r(ci, roundf(c0.x), roundf(c0.y), 1, 1, tc.L)
				_r(ci, roundf(c0.x + sx), roundf(c0.y + sy), 1, 1, tc.L)


## The holes left where parts came out of the ground, fading away.
func _draw_stuck_holes(ci: CanvasItem) -> void:
	for hole in _stuck_holes:
		var e: float = _clock - float(hole.t)
		var fade := clampf((HOLE_LIFE - e) / 1.0, 0.0, 1.0)
		var at: Vector2 = hole.at
		_frame(ci, "stuck_hole", 0, Vector2(at.x - 20, at.y - 4), false, Color(1, 1, 1, fade))


## Over everything: the progress cells over each stuck part (when someone is near or it has been tapped), dirt and
## chunks in the air, the words and rings of a part coming out.
func _draw_stuck_top(ci: CanvasItem) -> void:
	for loot: LobangLoot in m.resources.get_children():
		if int(loot.get("stuck") if loot.get("stuck") != null else 0) == 0 or loot.carrier != null or loot.is_queued_for_deletion() or loot.reveal_left > 0.0:
			continue
		var nearest: LobangPlayer = null
		for player: LobangPlayer in m.players:
			if player.position.distance_to(loot.position) < player.body_radius + float(m.mash_reach) + MASH_PROMPT_NEAR:
				if nearest == null or player.position.distance_to(loot.position) < nearest.position.distance_to(loot.position):
					nearest = player
		if loot.mash <= 0.0 and nearest == null:
			continue
		var tapper: LobangPlayer = loot.mash_by if loot.mash_by != null else nearest
		var n := clampi(roundi(m._taps_needed(tapper, loot)), 1, 20)
		var filled := clampi(roundi(loot.mash * n), 0, n)
		var fx: Dictionary = _mash_fx.get(loot.get_instance_id(), {})
		var since: float = _clock - float(fx.get("t", -9.0))
		var decaying := loot.mash > 0.0 and loot.mash_idle >= float(m.mash_decay_wait) * 0.8
		var team: Color = TEAMS[tapper.player_number - 1].L if tapper != null else COL.W
		var p := (loot.position * 0.5).round()
		var lift := roundf(loot.mash * MASH_RISE) if int(loot.stuck) == 1 else 0.0
		var w := n * 4 - 1
		var x0 := p.x - floorf(w * 0.5)
		var y0 := p.y - (30.0 + lift if int(loot.stuck) == 1 else 30.0)
		# Too near the top edge for the key prompt over it: cells, words and key go under the part instead.
		var below := nearest != null and not nearest.is_bot and _mash_prompt_below(y0)
		if below:
			y0 = p.y + 12.0
		_r(ci, x0 - 1, y0 - 1, w + 2, 6, K)
		for k in n:
			var c := Color("#1c2433")
			if k < filled:
				c = STUCK_GREY if decaying else (STUCK_GOLD if k >= n - 2 else team)
				if k == filled - 1 and since < 0.08:
					c = COL.W
			_r(ci, x0 + k * 4, y0, 3, 4, c)
			if k < filled and c != COL.W:
				_r(ci, x0 + k * 4, y0, 3, 1, c.lightened(0.4))
		if nearest != null and (not nearest.is_bot or prompt_bots):
			_draw_mash_prompt(ci, loot, nearest, p.x, y0 + 6.0 if below else y0 - 2.0, since, below)
	for b in _stuck_bits:
		var e: float = _clock - float(b.t)
		var q: Vector2 = (b.at as Vector2) + (b.v as Vector2) * e + Vector2(0, 160.0 * e * e)
		var fade := 1.0 - clampf(e / float(b.life), 0.0, 1.0)
		_r(ci, q.x, q.y, float(b.s), maxf(1.0, float(b.s) - 1.0), Color(b.c, minf(1.0, fade * 2.0)))
	for wd in _stuck_words:
		var u: float = (_clock - float(wd.t)) / WORD_LIFE
		var at: Vector2 = wd.at
		var text: String = wd.word
		_text(ci, text, at.x - _text_w(text) / 2.0, at.y - 8.0 * u, Color(wd.c, 1.0 - u * u))
		if u < 0.5:
			_ring(ci, wd.ring, 3.0 + 16.0 * u, Color(COL.W, 1.0 - u * 2.0))
