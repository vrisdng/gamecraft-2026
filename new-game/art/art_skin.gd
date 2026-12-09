class_name LobangArtSkin
extends Node2D

## Art version (user 12-08: "make a version from the art"). The graybox still runs the whole game underneath; this
## node hides the graybox drawing and paints the art thread's pixel art in its place. No gameplay code is changed.
## One art pixel = 2 world pixels (the art thread's sheets and map concept are drawn at half the game's coordinates).
## Pieces the art thread has not drawn yet (items, the old map's gate and switch) get simple pixel stand-ins.

const Cement := preload("res://art/art_cement.gd")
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
const REST_MAX := 500
# Cement walls (user 12-09): a wet one that gets hit leaves a mud splash instead of rubble.
var _splashes: Array[Dictionary] = []
## Penalties made visible (user 12-09 「角色撞墙后的penalty没做出来」: the rules were in, the art showed nothing).
## Knocked into a wall (player.slammed): flattened against it for SLAM_SQUASH (the impact frames), sparks and dust where
## they hit, then dizzy with stars circling the head while the slam stun lasts.
## The big one smashing a wall (player.smash_slow_left): sways, squints, kicks up dust at every step, grey swirl overhead.
const SLAM_SQUASH := 0.18
const PUFF_LIFE := 0.32
const SPARK_LIFE := 0.14
var _puffs: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []


func setup(game: Node2D) -> void:
	m = game
	arena = m.arena
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for node in [arena, m.resources, m.items, m.effects, m.get_node("World/Players"), m.debris]:
		node.visible = false
	m.blast_sound.volume_db = -80.0
	for player in m.players:
		player._perfect_sound.volume_db = -80.0
	_floor_sprite = Sprite2D.new()
	_floor_sprite.centered = false
	_floor_sprite.scale = Vector2(2, 2)
	add_child(_floor_sprite)
	_actors = Node2D.new()
	_actors.scale = Vector2(2, 2)
	_actors.draw.connect(_draw_actors)
	add_child(_actors)
	_top = Node2D.new()
	_top.scale = Vector2(2, 2)
	_top.draw.connect(_draw_top)
	add_child(_top)
	for name in ["bang_s", "bang_m", "bang_l", "bonk", "clash", "crumble", "fall", "gold", "hit", "perfect_go", "perfect_in", "respawn", "splat"]:
		if ResourceLoader.exists(SND + name + ".wav"):
			_sounds[name] = load(SND + name + ".wav")
	for i in 8:
		var speaker := AudioStreamPlayer.new()
		speaker.volume_db = -6.0
		add_child(speaker)
		_speakers.append(speaker)
	m.gold_picked.connect(func(_p, _l) -> void: _play("gold"))
	m.gold_knocked_loose.connect(func(_p, _n) -> void: _play("hit"))
	for i in 2:
		_state[i] = {"phase": 0.0, "idle": 0.0, "last": m.players[i].position, "cues": m.players[i].perfect_cues, "anim": "", "anim_t": 0.0,
				"slam_t": -9.0, "slam_n": Vector2.ZERO, "puff_t": 0.0, "puff_side": 1.0, "ram_t": -9.0, "over": Vector2.ZERO, "dazed": ""}
		var player: LobangPlayer = m.players[i]
		if player.has_signal("slammed"):
			player.slammed.connect(_on_slammed.bind(i))
		if player.has_signal("rammed"):
			player.rammed.connect(_on_rammed.bind(i))


func _process(delta: float) -> void:
	if m == null:
		return
	_clock += delta
	var key := "%s|%s" % [arena.level_path, arena.floor_rect]
	if key != _floor_key:
		_floor_key = key
		_build_floor()
	_watch_events(delta)
	_actors.queue_redraw()
	_top.queue_redraw()


# ---------------------------------------------------------------- sounds and events

func _play(name: String, pitch := 1.0) -> void:
	if not _sounds.has(name):
		return
	for speaker in _speakers:
		if not speaker.playing:
			speaker.stream = _sounds[name]
			speaker.pitch_scale = pitch
			speaker.play()
			return


func _watch_events(delta: float) -> void:
	for blast in m.effects.get_children():
		var id: int = blast.get_instance_id()
		if _seen_blasts.has(id):
			continue
		_seen_blasts[id] = true
		match blast.caption:
			"PERFECT!":
				_play("perfect_go")
			"CLASH!":
				_play("clash")
			"BOOM!":
				_play("bang_l", 0.8)
			"RAM!":
				_play("hit")
			"MISFIRE!", "BLOCK!":
				_play("bonk")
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
				_play("crumble")
				_leave_rubble(wall)
	_alive_walls = alive
	_track_fragments()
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
		# Staggering after a smash: a puff of dust from alternate feet.
		if _staggering(player) and player.lunge_left == 0.0:
			st.puff_t -= delta
			if st.puff_t <= 0.0:
				st.puff_t = 0.14
				st.puff_side = -st.puff_side
				var kind: String = SPRITE[player.kind]
				var p := (player.position * 0.5).round()
				_puffs.append({"at": Vector2(p.x + st.puff_side * (SHADOW[kind] - 2), p.y + 26 - CENTER_ROW[kind]), "t": _clock, "flip": st.puff_side < 0.0})
		else:
			st.puff_t = 0.0
	_puffs = _puffs.filter(func(f: Dictionary) -> bool: return _clock - f.t < PUFF_LIFE)
	_sparks = _sparks.filter(func(f: Dictionary) -> bool: return _clock - f.t < SPARK_LIFE)
	for fall in _falls:
		fall.t += delta
	_falls = _falls.filter(func(f: Dictionary) -> bool: return f.t < 0.6)


## Over the head: three stars circling after a slam into a wall; a turning grey swirl while the big one staggers.
func _draw_daze(ci: CanvasItem, i: int) -> void:
	var st: Dictionary = _state[i]
	var mode: String = st.get("dazed", "")
	if mode == "":
		return
	var at: Vector2 = st.over
	if mode == "slam":
		var rx: float = SHADOW[SPRITE[m.players[i].kind]] + 2.0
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
			kind = "cement"
		LobangWall.Kind.THICK:
			kind = "hard"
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


# ---------------------------------------------------------------- small pixel helpers (art pixels)

func _r(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	if w <= 0 or h <= 0:
		return
	ci.draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), c)


func _rows(ci: CanvasItem, rows: Array, x: float, y: float) -> void:
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			var ch := row[i]
			if ch != ".":
				ci.draw_rect(Rect2(roundf(x) + i, roundf(y) + j, 1, 1), COL[ch])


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
	var w := int(fl.size.x) + 2 * M
	var h := int(fl.size.y) + 2 * M
	var ox := int(fl.position.x) - M
	var oy := int(fl.position.y) - M
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(COL.bg)
	# Floor: 16-pixel tiles in two shades, a faint dot at each corner.
	for ty in range(0, int(fl.size.y), 16):
		for tx in range(0, int(fl.size.x), 16):
			var c: Color = COL.floor if ((tx + ty) / 16) % 2 else COL.floor2
			img.fill_rect(Rect2i(M + tx, M + ty, mini(16, int(fl.size.x) - tx), mini(16, int(fl.size.y) - ty)), c)
			img.set_pixel(M + tx, M + ty, COL.dot)
	var to_img := func(r: Rect2) -> Rect2i:
		var a := _a(r)
		return Rect2i(int(a.position.x) - ox, int(a.position.y) - oy, int(a.size.x), int(a.size.y))
	# Gold vaults: dark gold tiles, dotted inner edge, gold corner brackets, VAULT n.
	var k := 0
	for court: Rect2 in arena.courts:
		var r: Rect2i = to_img.call(court)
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
		var label := "VAULT %d" % (k + 1) if arena.courts.size() > 1 else "GOLD"
		_img_text(img, label, r.position.x + (r.size.x - _text_w(label)) / 2, r.position.y + 5 if court.get_center().y < arena.center.y else r.end.y - 10, Color(COL.O, 0.75))
		k += 1
	# Homes: team colour, dashed edge, name.
	for t in arena.homes.size():
		var r: Rect2i = to_img.call(arena.homes[t])
		var tm: Dictionary = TEAMS[t]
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
	# Pits: a moat with a visible stone back wall at the top, fading to black.
	var pit_mask := {}
	for pit: Rect2 in arena.pits:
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
	# Outer steel frame.
	_img_steel(img, M - 8, M - 8, w - 2 * M + 16, 8)
	_img_steel(img, M - 8, h - M, w - 2 * M + 16, 8)
	_img_steel(img, M - 8, M - 8, 8, h - 2 * M + 16)
	_img_steel(img, w - M, M - 8, 8, h - 2 * M + 16)
	_floor_sprite.texture = ImageTexture.create_from_image(img)
	_floor_sprite.position = Vector2(ox, oy) * 2.0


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


func _img_steel(img: Image, x: int, y: int, w: int, h: int) -> void:
	img.fill_rect(Rect2i(x, y, w, h), K)
	img.fill_rect(Rect2i(x + 1, y + 1, w - 2, h - 2), COL.sMain)
	if w >= h:
		img.fill_rect(Rect2i(x + 1, y + 1, w - 2, 1), COL.sTop)
		for i in range(16, w - 2, 16):
			img.fill_rect(Rect2i(x + i, y + 2, 1, h - 3), COL.sSeam)
	else:
		img.fill_rect(Rect2i(x + 1, y + 1, 1, h - 2), COL.sTop)
		for i in range(16, h - 2, 16):
			img.fill_rect(Rect2i(x + 2, y + i, w - 3, 1), COL.sSeam)


# ---------------------------------------------------------------- walls and pieces (art pixels, drawn every frame)

func _steel(ci: CanvasItem, x: float, y: float, w: float, h: float) -> void:
	_r(ci, x, y, w, h, K)
	var fh := clampf(floorf(h / 3.0), 2.0, 5.0)
	_r(ci, x + 1, y + 1, w - 2, h - 2 - fh, COL.sMain)
	_r(ci, x + 1, y + 1, w - 2, 1, COL.sTop)
	_r(ci, x + 1, y + h - 1 - fh, w - 2, fh, COL.sFront)
	_r(ci, x + 1, y + h - 1 - fh, w - 2, 1, COL.sSeam)
	if w >= h:
		for i in range(16, int(w) - 2, 16):
			_r(ci, x + i, y + 2, 1, maxf(1.0, h - 3 - fh), COL.sSeam)
	else:
		for i in range(16, int(h - fh) - 2, 16):
			_r(ci, x + 2, y + i, w - 4, 1, COL.sSeam)
	if w >= 6 and h >= 6:
		_r(ci, x + 2, y + 2, 1, 1, COL.rivet)
		_r(ci, x + w - 3, y + 2, 1, 1, COL.rivet)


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
	_r(ci, x, y, w, h, K)
	_r(ci, x + 1, y + 1, w - 2, h - 2, COL.c)
	_r(ci, x + 1, y + h - 4, w - 2, 3, COL.Cc)
	_r(ci, x + 1, y + 1, w - 2, 1, Color("#d6c3a6"))
	_r(ci, x + 1, y + floorf((h - 3) / 2.0), w - 2, 1, COL.n)
	for i in int(w) - 4:
		var yy := roundf(i / maxf(1.0, w - 5) * (h - 7))
		_r(ci, x + 2 + i, y + 2 + yy, 1, 1, COL.Cc)
		_r(ci, x + w - 3 - i, y + 2 + yy, 1, 1, COL.Cc)
	for c in [[2, 2], [w - 3, 2], [2, h - 5], [w - 3, h - 5]]:
		_r(ci, x + c[0], y + c[1], 1, 1, COL.n)


## Low wall (serving hatch): posts and a rail, so you can see the floor behind it.
func _low(ci: CanvasItem, x: float, y: float, w: float, h: float) -> void:
	_r(ci, x + 1, y + h, w, 1, Color(0, 0, 0, 0.35))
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
	_r(ci, r.position.x, r.position.y, r.size.x, r.size.y, K)
	_r(ci, r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, Color("#5f7590"))
	_r(ci, r.position.x + 1, r.position.y + 1, r.size.x - 2, 1, COL.sTop)
	var horiz := r.size.x >= r.size.y
	for i in 6:
		var c: Color = COL.h if (i >> 1) % 2 == 0 else K
		if horiz:
			_r(ci, r.position.x + 1 + i, r.position.y + 1, 1, r.size.y - 2, c)
			_r(ci, r.end.x - 2 - i, r.position.y + 1, 1, r.size.y - 2, c)
		else:
			_r(ci, r.position.x + 1, r.position.y + 1 + i, r.size.x - 2, 1, c)
			_r(ci, r.position.x + 1, r.end.y - 2 - i, r.size.x - 2, 1, c)
	if horiz:
		_r(ci, r.position.x + 8, r.position.y + floorf(r.size.y / 2.0), r.size.x - 16, 1, COL.sFront)
	else:
		_r(ci, r.position.x + floorf(r.size.x / 2.0), r.position.y + 8, 1, r.size.y - 16, COL.sFront)


func _dashed(ci: CanvasItem, r: Rect2, c: Color) -> void:
	for i in range(0, int(r.size.x), 2):
		_r(ci, r.position.x + i, r.position.y, 1, 1, c)
		_r(ci, r.position.x + i, r.end.y - 1, 1, 1, c)
	for i in range(0, int(r.size.y), 2):
		_r(ci, r.position.x, r.position.y + i, 1, 1, c)
		_r(ci, r.end.x - 1, r.position.y + i, 1, 1, c)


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
	var since_slam: float = t - st.get("slam_t", -9.0)
	if since_slam < SLAM_SQUASH and player.stun_left > 0.0:
		return ["impact", mini(int(since_slam / SLAM_SQUASH * 3.0), 2)]
	if player.stun_left > 0.0:
		return ["dizzy", int(t * 8.0) % 4]
	if player.knockback.length() > 140.0:
		return ["hurt", int(t * 10.0) % 4]
	if player.lunge_left > 0.0:
		return ["burst", int((1.0 - player.lunge_left / maxf(player.lunge_duration, 0.01)) * 3.99)]
	if _staggering(player):
		return ["hurt", int(t * 7.0) % 4]
	if player.charging:
		if player.in_perfect():
			return ["ready", int(t * 10.0) % 2]
		if player.charge_time >= player.full_charge_time:
			return ["hold", int(t * 12.0) % 2]
		var s := _sheet("%s_%s_charge" % [SPRITE[player.kind], "blue" if player.player_number == 1 else "orange"])
		var n: int = s.get("n", 3)
		return ["charge", int(player.charge_fraction() * (n - 0.01))]
	if player.cooldown_left > player.cooldown_duration - 0.18 and player.cooldown_left > 0.0:
		return ["recoil", 1]
	if st.idle < 0.08:
		return ["walk", int(st.phase / 9.0) % 4]
	if st.idle > 6.0:
		return ["idle_long", int(st.idle * 6.0) % 8]
	return ["idle", int(t * 2.0) % 2]


func _draw_player(ci: CanvasItem, i: int) -> void:
	var player: LobangPlayer = m.players[i]
	var st: Dictionary = _state[i]
	var kind: String = SPRITE[player.kind]
	var team := "blue" if player.player_number == 1 else "orange"
	var p := (player.position * 0.5).round()
	var foot: float = p.y + (26 - CENTER_ROW[kind])
	_ellipse(ci, p.x + 0.5, foot + 0.5, SHADOW[kind], 1.6, Color(0, 0, 0, 0.35))
	var anim: Array = _anim(player, st)
	var name := "%s_%s_%s" % [kind, team, anim[0]]
	var flip := player.facing.x < -0.1
	var top := Vector2(p.x - 16, p.y - CENTER_ROW[kind])
	if anim[0] == "impact" and absf(st.slam_n.x) > 0.3:
		# The impact frames are drawn against a wall on the right.
		flip = st.slam_n.x > 0.0
	var staggering: bool = anim[0] == "hurt" and _staggering(player)
	if staggering:
		top.x += roundf(sin(_clock * TAU * 3.0) * 1.5)
	var tint := Color(1.6, 1.6, 1.6) if player.stun_left > 0.0 and int(_clock * 20.0) % 2 == 0 else Color.WHITE
	_frame(ci, name, anim[1], top, flip, tint)
	# Shield: a gold ring; magnet: a faint dashed ring showing its reach.
	if player.shield_left > 0.0:
		_ring(ci, p, player.body_radius * 0.5 + 4.0, Color(COL.G, 0.6 + 0.4 * sin(_clock * 8.0)))
	if player.magnet_left > 0.0:
		_ring(ci, p, player.magnet_radius * 0.5, Color(COL.s, 0.35), 0.0, TAU, 3)
	# Carried gold above the head.
	var head: float = p.y - CENTER_ROW[kind] + _top_row(name, anim[1])
	var gold_count := player.inventory.size() if player.replica_gold < 0 else player.replica_gold
	for g in gold_count:
		_rows(ci, GOLD_SMALL, p.x - 3 + (1 if g % 2 else -1), head - 6 - g * 4)
	# What the top layer puts over the head (stars after a slam, a swirl while staggering).
	st.over = Vector2(top.x + 16, head - 4.0 - gold_count * 4.0)
	st.dazed = "slam" if player.stun_left > 0.0 and _clock - st.slam_t < 1.0 and anim[0] == "dizzy" else ("stagger" if staggering else "")


var _top_rows := {}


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


func _draw_gold(ci: CanvasItem, loot: LobangLoot) -> void:
	var p := (loot.position * 0.5).round()
	if loot.reveal_left > 0.0:
		# Appearing: a shrinking ring of gold pixels.
		_ring(ci, p, 4.0 + 5.0 * loot.reveal_left, Color(COL.G, 0.5 + 0.5 * absf(sin(loot.reveal_left * 22.0))), 0.0, TAU, 2)
		return
	_ellipse(ci, p.x + 0.5, p.y + 4.5, 4, 1.2, Color(0, 0, 0, 0.3))
	_rows(ci, GOLD, p.x - 4, p.y - 4)
	if loot.final_gold:
		var spark := int(_clock * 6.0) % 4
		_r(ci, p.x - 6 + spark * 3, p.y - 7, 1, 1, COL.W)
		_ring(ci, p, 8.0, Color(COL.W, 0.5), _clock * 2.0, PI, 2)


## Items: no art yet. A dark disc with a grey (weak) or gold (strong) pixel ring and the short label.
func _draw_item(ci: CanvasItem, item: LobangItem) -> void:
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

func _draw_actors() -> void:
	var ci := _actors
	# Floor level: moving belts, then rubble and fallen bricks.
	for strip in arena.strips:
		if strip.get("belt", false):
			_draw_belt(ci, strip)
	for r in _rubble:
		_frame(ci, "rubble_" + r.kind, r.v, r.at)
	for c in _rest:
		_frame(ci, "chunk_rest_" + c.kind, c.v, c.at - Vector2(4, 3))
	for sp in _splashes:
		Cement.draw_splash_floor(ci, sp.rect, _clock - sp.t, sp.seed)
	for puff in _puffs:
		_frame(ci, "fx_dust", int((_clock - puff.t) / PUFF_LIFE * 3.99), puff.at - Vector2(5, 8), puff.flip)
	if not m.ui.overlay.visible:
		for player: LobangPlayer in m.players:
			if player.charging:
				player.draw_bang_preview(ci, player.position * 0.5, 0.5)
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
	# Everything that stands up, back to front by its bottom edge.
	var list: Array = []
	var snapshot = m.online.snapshot
	var walls: Array = snapshot.wall_view.get_children() if snapshot.active else arena.walls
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
	for fall in _falls:
		list.append([fall.at.y, _draw_fall.bind(ci, fall)])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry in list:
		(entry[1] as Callable).call()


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
	_frame(ci, "%s_%s_fall" % [kind, team], int(fall.t / 0.6 * 6.0), Vector2(p.x - 16, p.y - CENTER_ROW[kind]), fall.flip)


func _draw_top() -> void:
	var ci := _top
	# Mud flying out of a wet wall, then flying bricks.
	for sp in _splashes:
		Cement.draw_splash_blobs(ci, sp.rect, _clock - sp.t, sp.seed)
	for frag in m.debris.fragments:
		var p: Vector2 = (frag.pos as Vector2) * 0.5
		var age := 1.0 - clampf(frag.left / maxf(m.debris.life, 0.01), 0.0, 1.0)
		_frame(ci, "hard_chunk" if frag.get("art_kind", "cement") == "hard" else "cement_chunk", int(age * 3.99), p - Vector2(3, 3))
	for spark in _sparks:
		_frame(ci, "fx_spark", int((_clock - spark.t) / SPARK_LIFE * 1.99), spark.at - Vector2(5, 5))
	# Blasts: a pixel ring (fan or full circle) and the pixel word.
	for blast in m.effects.get_children():
		var progress := clampf(blast.age / LobangBang.DURATION, 0.0, 1.0)
		var fade := 1.0 - progress
		var p: Vector2 = (blast.position * 0.5).round()
		var radius: float = lerpf(3.0, blast.radius * 0.5, 1.0 - fade * fade)
		var facing: Vector2 = blast.facing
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
		if not m.ui.overlay.visible:
			player.draw_facing_arrow(ci, player.position * 0.5, 0.5)
		if player.charging:
			_frame(ci, "chargebar", int(player.charge_time / 0.05), Vector2(p.x - 22, p.y - CENTER_ROW[kind] - 6))
		var tags: Array[String] = []
		if player.shoes_left > 0.0:
			tags.append("SPD %d" % ceili(player.shoes_left))
		if player.magnet_left > 0.0:
			tags.append("MAG %d" % ceili(player.magnet_left))
		if player.full_ready:
			tags.append("FULL")
		if player.shield_left > 0.0:
			tags.append("SHLD %d" % ceili(player.shield_left))
		if not tags.is_empty():
			var line := "  ".join(tags)
			_r(ci, p.x - _text_w(line) / 2.0 - 2, p.y + 10, _text_w(line) + 4, 9, Color(K, 0.7))
			_text(ci, line, p.x - _text_w(line) / 2.0, p.y + 12, COL.w)
	for i in 2:
		_draw_daze(ci, i)
