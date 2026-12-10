extends RefCounted
## Cement walls (user 12-09: no more brick and thick walls, every wall you can break is cement that dries).
## Three stages, read from the wall:
##   wet  - just grew back: dark, glossy, sagging and dripping, drying in patches. Anyone breaks it, and it
##          collapses as a mud splash (no flying chunks).
##   dry  - plain poured concrete: one hit from a balanced or heavy fighter.
##   hard - left alone long enough: darker, with iron hoops, one hoop per hit it can still take (a lost hoop
##          stays as a snapped stub, so you can count 3 / 2 / 1). Just before it hardens, ghost hoops blink.
## Without the cement rules in the game (no wall.cure), a brick wall is drawn dry and a thick wall hard, which is
## how they start a map. All drawing is in art pixels (1 art pixel = 2 world pixels); stage and progress (0..1)
## drive the look, never seconds, so the timing can change in the game without touching this file.

const K := Color("#0b111a")
const WET := {"top": Color("#7b8a90"), "main": Color("#4c4843"), "front": Color("#34312d"), "seam": Color("#403c37")}
const DRY := {"top": Color("#d2cfc6"), "main": Color("#aaa79e"), "front": Color("#716e67"), "seam": Color("#8e8b83")}
const HARD := {"top": Color("#a39f94"), "main": Color("#7e7a71"), "front": Color("#504d47"), "seam": Color("#67635b")}
const IRON := {"main": Color("#54697e"), "top": Color("#8aa0b8"), "front": Color("#33445a"), "rivet": Color("#c9d6e4"), "snap": Color("#8a5a3c")}
## Readability redo (12-09 feedback: "walls are hard to read"). look 0 = the first cement art; 1 = A, colour code
## (breakable walls warm, steel cold, hard cement with rust-orange hoops you can count); 2 = B, A plus height (a
## taller front face and a shadow on the floor); 3 = C, B plus hit lamps (one lamp per hit a wall can still take).
static var look := 0
const DRY_A := {"top": Color("#ece4d2"), "main": Color("#c3b8a2"), "front": Color("#7f7464"), "seam": Color("#a39883")}
const HARD_A := {"top": Color("#bfb19a"), "main": Color("#8c7f6b"), "front": Color("#544a3d"), "seam": Color("#73685a")}
const IRON_A := {"main": Color("#c8642c"), "top": Color("#f4a868"), "front": Color("#7a3414"), "rivet": Color("#ffe0b0"), "snap": Color("#4a2818")}
const LAMP := {"on": Color("#fff4cf"), "glow": Color("#ffb347"), "off": Color("#2a2620")}
const SHADOW := Color(0.01, 0.02, 0.04, 0.6)
const GLOSS := Color("#d8eef7")
const SHEEN := Color("#86a7b8")
const MUD := Color("#38342f")
const STAIN := Color("#8f8b82")
## Hoop positions along a wall piece, in the order they are kept: the first one is the last to go.
const HOOP_SLOTS := [0.5, 0.25, 0.75]
const JOINT := 24
const SPLASH_FLY := 0.4
const SPLASH_DRY := 3.0

static var _pores := {}


static func _r(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	if w <= 0 or h <= 0:
		return
	ci.draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), c)


## Repeatable noise in 0..1.
static func _h(i: int, s: int) -> float:
	return fposmod(sin(i * 12.9898 + s * 78.233) * 43758.5453, 1.0)


static func front_height(r: Rect2) -> float:
	if look >= 2:
		return clampf(floorf(r.size.y / 2.4), 3.0, 6.0)
	return clampf(floorf(r.size.y / 3.0), 2.0, 4.0)


static func dry() -> Dictionary:
	return DRY_A if look >= 1 else DRY


static func hard() -> Dictionary:
	return HARD_A if look >= 1 else HARD


static func iron() -> Dictionary:
	return IRON_A if look >= 1 else IRON


## B and C: a wall stands up off the floor. Light comes from the top left, so the shadow falls to the south and east.
static func shadow(ci: CanvasItem, r: Rect2, depth := 4.0) -> void:
	if look < 2:
		return
	_r(ci, r.position.x + 3, r.end.y, r.size.x, depth, SHADOW)
	_r(ci, r.end.x, r.position.y + 3, 3, r.size.y - 3, SHADOW)
	# A darker contact line right at the foot of the wall.
	_r(ci, r.position.x + 1, r.end.y, r.size.x, 1, Color(SHADOW, 0.8))


## C: one lamp per hit the wall can still take, on its front face (a long wall repeats them every 48 pixels).
static func lamps(ci: CanvasItem, r: Rect2, hits: int, total: int) -> void:
	if look < 3 or total <= 0:
		return
	var fh := front_height(r)
	var y := r.end.y - 1 - fh + floorf((fh - 2.0) / 2.0) + 1
	var span := total * 3 - 1
	var horiz := r.size.x >= r.size.y
	var groups: Array[float] = []
	if horiz:
		var n := maxi(1, int(r.size.x / 48.0))
		for g in n:
			groups.append(r.position.x + roundf(r.size.x * (g + 0.5) / n - span / 2.0))
	else:
		groups.append(r.position.x + roundf((r.size.x - span) / 2.0))
	for gx: float in groups:
		_r(ci, gx - 1, y - 1, span + 2, 4, K)
		for k in total:
			var on := k < hits
			_r(ci, gx + k * 3, y, 2, 2, LAMP.on if on else LAMP.off)
			if on:
				_r(ci, gx + k * 3, y + 1, 2, 1, LAMP.glow)


## How dry one slice of a wet wall is (0 wet .. 1 dry): it dries in patches, not all at once.
static func _dryness(i: int, progress: float, seed: int) -> float:
	var n := 0.5 + 0.3 * sin(i * 0.16 + seed) + 0.2 * sin(i * 0.41 + seed * 2.1)
	var th := 0.12 + 0.76 * n
	return clampf((progress - th) / 0.3 + 0.5, 0.0, 1.0)


static func _mix(a: Dictionary, b: Dictionary, key: String, k: float) -> Color:
	return (a[key] as Color).lerp(b[key], k)


# ---------------------------------------------------------------- a standing wall

## stage 0 wet / 1 dry / 2 hard; progress 0..1 within the stage (only the wet stage uses it); hp = hits left
## (hard); soon = about to harden; t = a clock in seconds for the wobble and blinking; seed keeps each wall's
## pattern its own.
static func draw(ci: CanvasItem, r: Rect2, stage: int, progress: float, hp: int, soon: bool, t: float, seed: int) -> void:
	match stage:
		0:
			_wet(ci, r, clampf(progress, 0.0, 1.0), t, seed)
			lamps(ci, r, 1, 1)
		1:
			_solid(ci, r, dry(), seed)
			if soon:
				_ghost_hoops(ci, r, t)
			lamps(ci, r, 1, 1)
		_:
			_solid(ci, r, hard(), seed)
			_hoops(ci, r, hp)
			lamps(ci, r, hp, _slots(r).size())


static func _solid(ci: CanvasItem, r: Rect2, p: Dictionary, seed: int) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	var fh := front_height(r)
	_r(ci, x, y, w, h, K)
	_r(ci, x + 1, y + 1, w - 2, h - 2 - fh, p.main)
	_r(ci, x + 1, y + 1, w - 2, 1, p.top)
	_r(ci, x + 1, y + h - 1 - fh, w - 2, fh, p.front)
	_r(ci, x + 1, y + h - 1 - fh, w - 2, 1, p.seam)
	# Pour joints every 24 pixels, and a few pores: poured concrete, not bricks.
	if w >= h:
		for i in range(JOINT / 2, int(w) - 3, JOINT):
			_r(ci, x + i, y + 2, 1, h - 3 - fh, p.seam)
			_r(ci, x + i, y + h - fh, 1, fh - 1, K)
	else:
		for i in range(JOINT / 2, int(h - fh) - 3, JOINT):
			_r(ci, x + 2, y + i, w - 4, 1, p.seam)
	for at: Vector2 in _pore_list(r, fh, seed):
		_r(ci, x + at.x, y + at.y, 1, 1, p.seam)


static func _pore_list(r: Rect2, fh: float, seed: int) -> PackedVector2Array:
	var key := "%d,%d,%d,%d,%d" % [r.position.x, r.position.y, r.size.x, r.size.y, seed]
	if _pores.has(key):
		return _pores[key]
	var list := PackedVector2Array()
	for j in range(3, int(r.size.y - fh) - 1, 3):
		for i in range(2, int(r.size.x) - 2, 5):
			var n := _h(i * 31 + j, seed)
			if n < 0.22:
				list.append(Vector2(i + int(n * 9.0) % 3, j))
	_pores[key] = list
	return list


static func _slots(r: Rect2) -> Array:
	var length := r.size.x if r.size.x >= r.size.y else r.size.y
	return [0.5] if length < 14.0 else HOOP_SLOTS


static func _hoop(ci: CanvasItem, r: Rect2, slot: float, intact: bool) -> void:
	var fh := front_height(r)
	var ir := iron()
	if r.size.x >= r.size.y:
		var x := r.position.x + roundf(r.size.x * slot) - 1
		var y := r.position.y
		var h := r.size.y
		if intact:
			_r(ci, x, y + 1, 2, h - 2 - fh, ir.main)
			_r(ci, x, y + 1, 2, 1, ir.top)
			_r(ci, x, y + h - 1 - fh, 2, fh, ir.front)
			_r(ci, x, y + 2, 1, 1, ir.rivet)
		else:
			# Snapped: two rusty stubs and a gap.
			_r(ci, x, y + 1, 2, 2, ir.snap)
			_r(ci, x, y + h - 1 - fh, 2, fh, ir.snap.darkened(0.35))
			_r(ci, x + 1, y + 3, 1, 1, K)
	else:
		var x := r.position.x
		var y := r.position.y + roundf((r.size.y - fh) * slot) - 1
		var w := r.size.x
		if intact:
			_r(ci, x + 1, y, w - 2, 2, ir.main)
			_r(ci, x + 1, y, w - 2, 1, ir.top)
			_r(ci, x + 2, y, 1, 1, ir.rivet)
		else:
			_r(ci, x + 1, y, 2, 2, ir.snap)
			_r(ci, x + w - 3, y, 2, 2, ir.snap)


static func _hoops(ci: CanvasItem, r: Rect2, hp: int) -> void:
	var slots := _slots(r)
	for index in slots.size():
		_hoop(ci, r, slots[index], index < hp)


## About to harden: the wall darkens and ghost hoops blink.
static func _ghost_hoops(ci: CanvasItem, r: Rect2, t: float) -> void:
	var on := int(t * 6.0) % 2 == 0
	var fh := front_height(r)
	if on:
		_r(ci, r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, Color(hard().main, 0.35))
	var c := Color(1, 1, 1, 0.9) if on else Color(iron().top, 0.35)
	for slot: float in _slots(r):
		if r.size.x >= r.size.y:
			_r(ci, r.position.x + roundf(r.size.x * slot) - 1, r.position.y + 1, 2, r.size.y - 2, c)
		else:
			_r(ci, r.position.x + 1, r.position.y + roundf((r.size.y - fh) * slot) - 1, r.size.x - 2, 2, c)


## Wet: drawn one slice at a time so it can sag, drip and dry in patches.
static func _wet(ci: CanvasItem, r: Rect2, progress: float, t: float, seed: int) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	var fh := front_height(r)
	var horiz := w >= h
	var amp := 1.0 if (h if horiz else w) < 10.0 else 2.0
	if horiz:
		var length := int(w)
		for i in length:
			var k := _dryness(i, progress, seed)
			var wet := 1.0 - k
			var end := i == 0 or i == length - 1
			var sag := 0.0 if end else roundf(amp * wet * (0.5 + 0.5 * sin(t * 2.0 + i * 0.3 + seed)))
			# A puddle under the base, then the slice itself.
			_r(ci, x + i, y + h, 1, 1, Color(MUD, 0.8 * wet))
			_r(ci, x + i, y + sag, 1, h - sag, K)
			if end:
				continue
			_r(ci, x + i, y + 1 + sag, 1, h - 2 - fh - sag, _mix(WET, dry(), "main", k))
			_r(ci, x + i, y + 1 + sag, 1, 1, _mix(WET, dry(), "top", k))
			_r(ci, x + i, y + h - 1 - fh, 1, fh, _mix(WET, dry(), "front", k))
			_r(ci, x + i, y + h - 1 - fh, 1, 1, _mix(WET, dry(), "seam", k))
			if k > 0.7 and i % JOINT == JOINT / 2:
				_r(ci, x + i, y + 2 + sag, 1, h - 3 - fh - sag, Color(dry().seam, k))
			# Gloss that glints, and drips that run down the front and onto the floor.
			if _h(i, seed) < 0.18 * wet and h - fh - 3 - sag > 1:
				var row := y + 2 + sag + floorf(_h(i, seed + 1) * (h - fh - 4 - sag))
				_r(ci, x + i, row, 1, 1, Color(GLOSS if sin(t * 3.1 + i * 1.7) > 0.3 else SHEEN, wet))
			if wet > 0.25 and _h(i, seed + 2) < 0.14 and _h(i - 1, seed + 2) >= 0.14:
				var d := roundf(wet * (1.0 + 2.0 * fposmod(t * 0.4 + _h(i, seed + 3), 1.0)))
				_r(ci, x + i, y + h - fh, 1, fh - 1, WET.seam)
				_r(ci, x + i, y + h, 1, d, WET.front)
				_r(ci, x + i, y + h + d - 1, 1, 1, Color(GLOSS, wet))
		_r(ci, x - 1, y + h, 1, 1, Color(MUD, 0.6 * (1.0 - _dryness(0, progress, seed))))
		_r(ci, x + w, y + h, 1, 1, Color(MUD, 0.6 * (1.0 - _dryness(length - 1, progress, seed))))
	else:
		var body := int(h - fh)
		for j in body:
			var k := _dryness(j, progress, seed)
			var wet := 1.0 - k
			var end := j == 0
			var a := 0.0 if end else roundf(amp * wet * (0.5 + 0.5 * sin(t * 2.0 + j * 0.3 + seed)))
			var b := 0.0 if end else roundf(amp * wet * (0.5 + 0.5 * sin(t * 1.7 + j * 0.35 + seed + 2.0)))
			_r(ci, x + a, y + j, w - a - b, 1, K)
			if end:
				continue
			_r(ci, x + a + 1, y + j, w - a - b - 2, 1, _mix(WET, dry(), "main", k))
			if j == 1:
				_r(ci, x + a + 1, y + j, w - a - b - 2, 1, _mix(WET, dry(), "top", k))
			if k > 0.7 and j % JOINT == JOINT / 2:
				_r(ci, x + 2, y + j, w - 4, 1, Color(dry().seam, k))
			if _h(j, seed) < 0.25 * wet:
				var col := x + a + 1 + floorf(_h(j, seed + 1) * maxf(1.0, w - a - b - 2))
				_r(ci, col, y + j, 1, 1, Color(GLOSS if sin(t * 3.1 + j * 1.7) > 0.3 else SHEEN, wet))
		# The front face at the bottom end, with its drips.
		var kf := _dryness(body, progress, seed)
		var wf := 1.0 - kf
		_r(ci, x, y + body, w, fh + 1, K)
		_r(ci, x + 1, y + body, w - 2, fh, _mix(WET, dry(), "front", kf))
		_r(ci, x + 1, y + body, w - 2, 1, _mix(WET, dry(), "seam", kf))
		_r(ci, x, y + h, w, 1, Color(MUD, 0.8 * wf))
		if wf > 0.25:
			for i in range(2, int(w) - 2, 4):
				var d := roundf(wf * (1.0 + 2.0 * fposmod(t * 0.4 + _h(i, seed + 3), 1.0)))
				_r(ci, x + i, y + h, 1, d, WET.front)
				_r(ci, x + i, y + h + d - 1, 1, 1, Color(GLOSS, wf))


# ---------------------------------------------------------------- growing back, and a wet wall collapsing

## Before a wall grows back: its outline blinks and wet cement rises inside it (fill 0..1).
static func draw_pour(ci: CanvasItem, r: Rect2, fill: float, t: float, seed: int) -> void:
	var on := int(t * 5.0) % 2 == 0
	var c := Color(SHEEN, 0.9 if on else 0.45)
	for i in range(0, int(r.size.x), 2):
		_r(ci, r.position.x + i, r.position.y, 1, 1, c)
		_r(ci, r.position.x + i, r.end.y - 1, 1, 1, c)
	for i in range(0, int(r.size.y), 2):
		_r(ci, r.position.x, r.position.y + i, 1, 1, c)
		_r(ci, r.end.x - 1, r.position.y + i, 1, 1, c)
	var level := roundf((r.size.y - 2.0) * clampf(fill, 0.0, 1.0))
	if level < 1.0:
		return
	var top := r.end.y - 1.0 - level
	for i in range(1, int(r.size.x) - 1):
		var wob := 0.0 if level < 3.0 else roundf(0.5 + 0.5 * sin(t * 4.0 + i * 0.7 + seed))
		_r(ci, r.position.x + i, top + wob, 1, level - wob, WET.main)
		_r(ci, r.position.x + i, top + wob, 1, 1, WET.top)
		if _h(i, seed + 5) < 0.12:
			_r(ci, r.position.x + i, top + wob + 1, 1, 1, Color(GLOSS, 0.8))


## A wet wall that was hit: a mud puddle on the floor that dries to a pale stain (age in seconds since it broke;
## the splash look is fixed, it is not game timing).
static func draw_splash_floor(ci: CanvasItem, r: Rect2, age: float, seed: int) -> void:
	var dry := smoothstep(SPLASH_FLY, SPLASH_DRY, age)
	var spread := smoothstep(0.0, SPLASH_FLY, age)
	var c := MUD.lerp(STAIN, dry)
	c.a = lerpf(0.95, 0.28, dry)
	var horiz := r.size.x >= r.size.y
	var length := int(r.size.x if horiz else r.size.y)
	var thick := r.size.y if horiz else r.size.x
	var mid := r.get_center()
	# A flat puddle with rounded ends and a wavy edge, a little wider than the wall was; it slumps forward (down).
	for i in range(-3, length + 3):
		var u := (i + 3.5) / (length + 6.0)
		var round_end := sqrt(maxf(0.0, 1.0 - pow(2.0 * u - 1.0, 8.0)))
		var wave := 0.5 + 0.3 * sin(i * 0.35 + seed) + 0.2 * sin(i * 0.9 + seed * 1.7)
		var e := roundf((thick * 0.35 + 1.0 + 3.0 * wave) * round_end * lerpf(0.5, 1.0, spread))
		if e < 1.0:
			continue
		if horiz:
			_r(ci, r.position.x + i, mid.y - floorf(e * 0.5), 1, e + floorf(e * 0.5), c)
		else:
			_r(ci, mid.x - e, r.position.y + i, e * 2.0, 1, c)
		if dry < 0.7 and _h(i, seed + 7) < 0.12:
			var p := Vector2(r.position.x + i, mid.y - 1.0) if horiz else Vector2(mid.x - 1.0, r.position.y + i)
			_r(ci, p.x, p.y, 1, 1, Color(GLOSS, 0.8 * (1.0 - dry)))
	# Where the flying blobs landed.
	if age >= SPLASH_FLY:
		for b in _blobs(r, seed):
			_r(ci, b.end.x - 1, b.end.y, 3, 1, c)
			_r(ci, b.end.x, b.end.y + 1, 1, 1, c)


## The blobs of mud flying out, for the first moment after it breaks.
static func draw_splash_blobs(ci: CanvasItem, r: Rect2, age: float, seed: int) -> void:
	if age >= SPLASH_FLY:
		return
	var a := age / SPLASH_FLY
	for b in _blobs(r, seed):
		var p: Vector2 = (b.start as Vector2).lerp(b.end, a) - Vector2(0, sin(PI * a) * b.up)
		_r(ci, p.x, p.y, 2, 2, MUD)
		_r(ci, p.x, p.y, 1, 1, SHEEN)


static func _blobs(r: Rect2, seed: int) -> Array:
	var horiz := r.size.x >= r.size.y
	var length := r.size.x if horiz else r.size.y
	var n := maxi(4, int(length / 5.0))
	var out := []
	var mid := r.get_center()
	for j in n:
		var along := (j + 0.5) / n * length
		var side := 1.0 if j % 2 == 0 else -1.0
		var dist := r.size.y * 0.5 + 3.0 + 7.0 * _h(j + 50, seed) if horiz else r.size.x * 0.5 + 3.0 + 7.0 * _h(j + 50, seed)
		var start := Vector2(r.position.x + along, mid.y) if horiz else Vector2(mid.x, r.position.y + along)
		var end := start + (Vector2(0, side * dist) if horiz else Vector2(side * dist, 0)) + Vector2(2.0 * _h(j + 9, seed) - 1.0, 0)
		out.append({"start": start.round(), "end": end.round(), "up": 3.0 + 4.0 * _h(j + 70, seed)})
	return out
