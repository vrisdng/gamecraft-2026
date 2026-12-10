extends RefCounted
## Walls redrawn standing up (12-10, user: the walls are hard to read, "redo all of it").
## The user's calls: a wall shows what it can still take by how broken it looks (no lamps); a thick wall cracks, chips and
## breaks open hit by hit but stays full height; a brick wall becomes glass (one hit shatters it); the serving hatches
## (low walls: people can't pass, gold and blasts can) must say what they are for; pits become lava (drawn with the floor).
## 3/4 view: every wall piece has a top (its footprint lifted by its height) and a front face down to the footprint's
## south edge, plus a shadow on the floor, so walls stand up and lava pits sink. All in art pixels (1 art px = 2 world px).
## style 0 keeps the old flat art (for comparison shots); style 1 is this.

const K := Color("#0b111a")
static var style := 0
const H_WALL := 10.0
const H_CRATE := 7.0
const H_HATCH := 6.0
const SHADOW := Color(0.0, 0.0, 0.02, 0.5)

const STEEL := {
	"top": Color("#4f5a68"), "top_dark": Color("#434d5a"), "edge": Color("#a3afbd"), "seam": Color("#3a4350"),
	"lip": Color("#7c8898"), "face": Color("#2a3039"), "rib": Color("#363e49"), "rib_lit": Color("#4c5664"),
	"foot": Color("#1a1f27"), "rivet": Color("#dfe6ee"), "rivet_dark": Color("#6f7a88"),
}
const THICK := {
	"top": Color("#bdb3a1"), "edge": Color("#e6dece"), "seam": Color("#a59b88"), "face": Color("#8c8273"),
	"face_lit": Color("#9a9080"), "line": Color("#776e60"), "foot": Color("#6a6255"), "pore": Color("#a1978a"),
	"crack": Color("#2c2723"), "crack_lit": Color("#d2c9b8"), "inner": Color("#615a4f"), "inner_dark": Color("#3c3630"),
	"rebar": Color("#c8642c"), "rebar_lit": Color("#f4a868"),
}
const GLASS := {
	"frame": Color("#8fe8ef"), "frame_dark": Color("#3f9aa8"), "top": Color(0.55, 0.95, 1.0, 0.30),
	"face": Color(0.35, 0.85, 0.95, 0.22), "deep": Color(0.25, 0.70, 0.85, 0.30), "edge": Color("#e8feff"),
	"shine": Color(1, 1, 1, 0.9), "shine_soft": Color(1, 1, 1, 0.45),
}
const WOOD := {
	"top": Color("#d39a5a"), "top_line": Color("#a8692f"), "edge": Color("#f0c48c"), "face": Color("#a7642c"),
	"plank": Color("#7c4520"), "brace": Color("#c4813f"), "nail": Color("#3a1f0c"), "band": Color("#5b6f86"),
}
const HATCH := {
	"bed": Color("#1e2731"), "roller": Color("#eef3f8"), "roller_dark": Color("#8d9cad"), "rail": Color("#c2ccd8"),
	"rail_dark": Color("#5f6b79"), "apron": Color("#3b4552"), "leg": Color("#6d7987"),
}
const GRATE := {"frame": Color("#56708c"), "edge": Color("#b4d2ee"), "face": Color("#2d3d52"), "hole": Color("#05080d"),
	"bar": Color("#b8cde0"), "bar_top": Color("#eef6fd")}
const HAZARD := Color("#ffd45d")


static func _r(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	if w <= 0 or h <= 0:
		return
	ci.draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), c)


## Repeatable noise in 0..1.
static func _h(i: int, s: int) -> float:
	return fposmod(sin(i * 12.9898 + s * 78.233) * 43758.5453, 1.0)


## How far a piece's drawing reaches above its footprint.
static func height(kind: String) -> float:
	match kind:
		"crate":
			return H_CRATE
		"hatch":
			return H_HATCH
	return H_WALL


## Top surface and front face of a piece standing `hgt` tall on footprint r.
static func top_rect(r: Rect2, hgt: float) -> Rect2:
	return Rect2(r.position.x, r.position.y - hgt, r.size.x, r.size.y)


static func face_rect(r: Rect2, hgt: float) -> Rect2:
	return Rect2(r.position.x, r.end.y - hgt, r.size.x, hgt)


## The whole drawn box (outline included), for x-ray checks.
static func box(r: Rect2, hgt: float) -> Rect2:
	return Rect2(r.position.x, r.position.y - hgt, r.size.x, r.size.y + hgt)


## Shadow on the floor, south and east of the footprint (light from the top left). Drawn before anything stands up.
static func shadow(ci: CanvasItem, r: Rect2, depth := 3.0) -> void:
	_r(ci, r.position.x + 2, r.end.y, r.size.x, depth, SHADOW)
	_r(ci, r.end.x, r.position.y + 1, 3, r.size.y - 1, SHADOW)
	_r(ci, r.position.x, r.end.y, r.size.x, 1, Color(SHADOW, 0.85))


# ---------------------------------------------------------------- steel: never breaks

static func steel(ci: CanvasItem, r: Rect2) -> void:
	var x := r.position.x
	var w := r.size.x
	var t := top_rect(r, H_WALL)
	var f := face_rect(r, H_WALL)
	_r(ci, x, t.position.y, w, r.size.y + H_WALL, K)
	# Top: a heavy plate, lit along its north and west edges, seams every 16 px, a rivet in each corner.
	_r(ci, x + 1, t.position.y + 1, w - 2, t.size.y - 1, STEEL.top)
	_r(ci, x + 1, t.position.y + 1, w - 2, 1, STEEL.edge)
	_r(ci, x + 1, t.position.y + 1, 1, t.size.y - 1, STEEL.edge)
	_r(ci, x + w - 2, t.position.y + 2, 1, t.size.y - 2, STEEL.top_dark)
	if w >= t.size.y:
		for i in range(16, int(w) - 2, 16):
			_r(ci, x + i, t.position.y + 2, 1, t.size.y - 2, STEEL.seam)
	else:
		for j in range(16, int(t.size.y) - 2, 16):
			_r(ci, x + 2, t.position.y + j, w - 3, 1, STEEL.seam)
	if w >= 6 and t.size.y >= 6:
		for c in [Vector2(2, 2), Vector2(w - 3, 2), Vector2(2, t.size.y - 2), Vector2(w - 3, t.size.y - 2)]:
			_r(ci, x + c.x, t.position.y + c.y, 1, 1, STEEL.rivet)
	# Face: a lit lip, upright ribs, a dark kick plate with rivets.
	var fy := f.position.y
	_r(ci, x + 1, fy, w - 2, H_WALL - 1, STEEL.face)
	_r(ci, x + 1, fy, w - 2, 1, STEEL.lip)
	for i in range(3, int(w) - 2, 4):
		_r(ci, x + i, fy + 2, 1, H_WALL - 6, STEEL.rib)
		_r(ci, x + i, fy + 2, 1, 1, STEEL.rib_lit)
	_r(ci, x + 1, fy + H_WALL - 4, w - 2, 3, STEEL.foot)
	for i in range(3, int(w) - 2, 8):
		_r(ci, x + i, fy + H_WALL - 3, 1, 1, STEEL.rivet_dark)


# ---------------------------------------------------------------- thick: cracks, chips and opens up hit by hit

## hp: hits it can still take (3 whole, 2 cracked and chipped, 1 broken open with bent rebar). Same height throughout.
static func thick(ci: CanvasItem, r: Rect2, hp: int, seed: int) -> void:
	var damage := clampi(3 - hp, 0, 2)
	var x := r.position.x
	var w := r.size.x
	var t := top_rect(r, H_WALL)
	var f := face_rect(r, H_WALL)
	var horiz := w >= r.size.y
	_r(ci, x, t.position.y, w, r.size.y + H_WALL, K)
	_r(ci, x + 1, t.position.y + 1, w - 2, t.size.y - 1, THICK.top)
	_r(ci, x + 1, t.position.y + 1, w - 2, 1, THICK.edge)
	_r(ci, x + 1, t.position.y + 1, 1, t.size.y - 1, THICK.edge)
	var fy := f.position.y
	_r(ci, x + 1, fy, w - 2, H_WALL - 1, THICK.face)
	_r(ci, x + 1, fy, w - 2, 1, THICK.face_lit)
	_r(ci, x + 1, fy + 4, w - 2, 1, THICK.line)
	_r(ci, x + 1, fy + H_WALL - 3, w - 2, 2, THICK.foot)
	# Pour joints and pores: poured concrete blocks.
	if horiz:
		for i in range(12, int(w) - 3, 24):
			_r(ci, x + i, t.position.y + 2, 1, t.size.y - 2, THICK.seam)
			_r(ci, x + i, fy + 1, 1, H_WALL - 2, THICK.line)
	else:
		for j in range(12, int(t.size.y) - 3, 24):
			_r(ci, x + 2, t.position.y + j, w - 4, 1, THICK.seam)
	for n in int(w * t.size.y / 18.0):
		var px := 2 + int(_h(n * 7 + 1, seed) * maxf(1.0, w - 4))
		var py := 2 + int(_h(n * 7 + 2, seed) * maxf(1.0, t.size.y - 3))
		_r(ci, x + px, t.position.y + py, 1, 1, THICK.pore)
	if damage >= 1:
		_cracks(ci, r, damage, seed)
		_chips(ci, r, damage, seed)
	if damage >= 2:
		_holes(ci, r, seed)


## Cracks run from the top's north edge across the top and down the face, more of them and branching when worse.
static func _cracks(ci: CanvasItem, r: Rect2, damage: int, seed: int) -> void:
	var t := top_rect(r, H_WALL)
	var horiz := r.size.x >= r.size.y
	var length := r.size.x if horiz else t.size.y
	var count := maxi(2, int(length / (14.0 if damage == 1 else 9.0)))
	for c in count:
		var along := (c + 0.3 + 0.4 * _h(c * 13 + 5, seed)) / count
		var p: Vector2
		var dir: Vector2
		if horiz:
			p = Vector2(r.position.x + roundf(along * (r.size.x - 4)) + 2, t.position.y + 1)
			dir = Vector2(0, 1)
		else:
			p = Vector2(r.position.x + 1 + (0 if _h(c, seed) < 0.5 else r.size.x - 3), t.position.y + roundf(along * (t.size.y - 4)) + 2)
			dir = Vector2(1 if p.x < r.position.x + r.size.x / 2.0 else -1, 0)
		var steps := int((r.size.y + H_WALL - 2) if horiz else r.size.x - 2)
		_crack_line(ci, p, dir, steps, seed + c * 31, r)
		if horiz and (damage >= 2 or c % 2 == 0):
			# A branch going sideways from part way down.
			var side := Vector2(1 if _h(c * 3, seed) < 0.5 else -1, 1)
			_crack_line(ci, p + Vector2(0, 3), side, 6, seed + c * 57, r)


static func _crack_line(ci: CanvasItem, from: Vector2, dir: Vector2, steps: int, seed: int, r: Rect2) -> void:
	var p := from
	var bounds := Rect2(r.position.x + 1, r.position.y - H_WALL + 1, r.size.x - 2, r.size.y + H_WALL - 2)
	for s in steps:
		if not bounds.has_point(p):
			return
		_r(ci, p.x, p.y, 1, 1, THICK.crack)
		if bounds.has_point(p + Vector2(1, 0)) and dir.y != 0:
			_r(ci, p.x + 1, p.y, 1, 1, THICK.crack_lit)
		var wobble := _h(s * 17 + 3, seed)
		if dir.x == 0:
			p += Vector2(-1 if wobble < 0.3 else (1 if wobble > 0.7 else 0), 1)
		elif dir.y == 0:
			p += Vector2(dir.x, -1 if wobble < 0.3 else (1 if wobble > 0.7 else 0))
		else:
			p += dir if wobble < 0.6 else Vector2(dir.x, 0)


## Chunks knocked off the top's north edge and corners: what's left shows the rough inside of the concrete.
static func _chips(ci: CanvasItem, r: Rect2, damage: int, seed: int) -> void:
	var t := top_rect(r, H_WALL)
	var horiz := r.size.x >= r.size.y
	var n := (2 if damage == 1 else 4) * maxi(1, int((r.size.x if horiz else t.size.y) / 40.0))
	for i in n:
		var cw := 3 + int(_h(i * 5 + 9, seed) * (3.0 if damage == 1 else 6.0))
		var cd := 2 + (2 if damage >= 2 else 0) + int(_h(i * 5 + 11, seed) * 2.0)
		if horiz:
			var cx := r.position.x + 1 + roundf(_h(i * 5 + 7, seed) * maxf(0.0, r.size.x - cw - 2))
			if i == 0:
				cx = r.position.x + 1 if _h(seed, 3) < 0.5 else r.end.x - 1 - cw
			_bite(ci, cx, t.position.y, cw, cd)
		else:
			var cy := t.position.y + 1 + roundf(_h(i * 5 + 7, seed) * maxf(0.0, t.size.y - cw - 2))
			var left := _h(i * 5 + 13, seed) < 0.5
			_bite_side(ci, r.position.x if left else r.end.x - cd, cy, cd, cw, left)
	# The face's bottom corners crumble too once it is hit.
	if damage >= 1:
		var f := face_rect(r, H_WALL)
		var corner := _h(seed, 21) < 0.5
		var bx := r.position.x if corner else r.end.x - 4
		_r(ci, bx, f.end.y - 4, 4, 4, K)
		_r(ci, bx + (1 if corner else 0), f.end.y - 4, 3, 3, THICK.inner)
		_r(ci, bx + (1 if corner else 0), f.end.y - 4, 3, 1, THICK.inner_dark)


## What shows where a chunk is gone (the floor behind the wall). The skin sets it to its floor colour.
static var floor_col := Color("#151e2b")


## A notch out of the north edge, stepped like broken concrete: the floor shows where the chunk was, an outline, then
## the rough inside of the concrete.
static func _bite(ci: CanvasItem, x: float, y: float, w: float, d: float) -> void:
	_r(ci, x, y, w, d, floor_col)
	_r(ci, x, y + d - 1, w, 1, K)
	_r(ci, x, y, 1, d, K)
	_r(ci, x + w - 1, y, 1, d, K)
	_r(ci, x + 1, y + d, w - 2, 1, THICK.inner)
	_r(ci, x + 1, y + d + 1, w - 2, 1, THICK.inner_dark)


static func _bite_side(ci: CanvasItem, x: float, y: float, d: float, h: float, left: bool) -> void:
	_r(ci, x, y, d, h, floor_col)
	_r(ci, x + (d - 1 if left else 0), y, 1, h, K)
	_r(ci, x, y, d, 1, K)
	_r(ci, x, y + h - 1, d, 1, K)
	_r(ci, x + (d - 2 if left else 1), y + 1, 1, h - 2, THICK.inner)


## Broken open: a hole through the face with bent, rusty rebar across it, and grit on the floor at its foot.
static func _holes(ci: CanvasItem, r: Rect2, seed: int) -> void:
	var f := face_rect(r, H_WALL)
	var t := top_rect(r, H_WALL)
	var horiz := r.size.x >= r.size.y
	var n := maxi(1, int(r.size.x / 36.0)) if horiz else 1
	for i in n:
		var hw := 5 + int(_h(i * 3 + 41, seed) * 3.0)
		var hx := r.position.x + 2 + roundf((i + 0.5) / n * (r.size.x - 4) - hw / 2.0)
		hx = clampf(hx, r.position.x + 2, r.end.x - 2 - hw)
		var hy := f.position.y + 2
		var hh := H_WALL - 5
		if not horiz:
			hw = mini(hw, int(r.size.x) - 4)
			hx = r.position.x + 2
		# A ragged hole: each column starts and ends a little differently.
		for c in int(hw):
			var a := int(_h(i * 37 + c, seed) * 2.5)
			var b := int(_h(i * 41 + c, seed + 7) * 2.5)
			var top := hy + a - (1 if c > 0 and c < hw - 1 else 0)
			var bottom := hy + hh - b
			_r(ci, hx + c, top - 1, 1, bottom - top + 2, K)
			_r(ci, hx + c, top, 1, bottom - top, THICK.inner_dark)
			_r(ci, hx + c, top, 1, 1, THICK.inner)
		# Rebar: a rusty rod across the hole, lit at one end and bent down at the other.
		var ry := hy + 1 + int(_h(i * 3 + 43, seed) * 2.0)
		for c in range(-1, int(hw) + 1):
			_r(ci, hx + c, ry + (1 if c > hw * 0.6 else 0), 1, 1, THICK.rebar)
		_r(ci, hx, ry, 2, 1, THICK.rebar_lit)
		_r(ci, hx + hw, ry + 2, 1, 2, THICK.rebar)
	# A rod sticking up out of the top too.
	var rx := r.position.x + 2 + roundf(_h(seed, 51) * maxf(0.0, r.size.x - 5))
	var ry2 := t.position.y + 2 + roundf(_h(seed, 52) * maxf(0.0, t.size.y - 5))
	_r(ci, rx, ry2 - 2, 1, 3, THICK.rebar)
	_r(ci, rx, ry2 - 2, 1, 1, THICK.rebar_lit)
	_r(ci, rx + 1, ry2 - 3, 1, 1, THICK.rebar)
	# Grit at the foot.
	for k in 4:
		var gx := r.position.x + 1 + roundf(_h(seed, 60 + k) * maxf(0.0, r.size.x - 2))
		_r(ci, gx, r.end.y + 1 + (k % 2), 1 + (k % 2), 1, THICK.face if k % 2 else THICK.foot)


# ---------------------------------------------------------------- glass: one hit and it shatters

## A glass wall: thin steel frame, see-through panes with streaks of light. You can see people through it.
static func glass(ci: CanvasItem, r: Rect2, t_clock: float, seed: int) -> void:
	var x := r.position.x
	var w := r.size.x
	var t := top_rect(r, H_WALL)
	var f := face_rect(r, H_WALL)
	var horiz := w >= r.size.y
	# Outline (thin, so the glass reads light), then the panes.
	_r(ci, x, t.position.y, w, 1, K)
	_r(ci, x, f.end.y - 1, w, 1, K)
	_r(ci, x, t.position.y, 1, r.size.y + H_WALL, K)
	_r(ci, x + w - 1, t.position.y, 1, r.size.y + H_WALL, K)
	_r(ci, x + 1, t.position.y + 1, w - 2, t.size.y - 1, GLASS.top)
	_r(ci, x + 1, f.position.y, w - 2, H_WALL - 1, GLASS.face)
	_r(ci, x + 1, f.position.y + H_WALL - 3, w - 2, 2, GLASS.deep)
	# Frame: the rim of the top, the lip where top meets face, mullions every 24 px, a sill at the foot.
	_r(ci, x + 1, t.position.y + 1, w - 2, 1, GLASS.edge)
	_r(ci, x + 1, t.position.y + 1, 1, t.size.y - 1, GLASS.frame)
	_r(ci, x + w - 2, t.position.y + 1, 1, t.size.y - 1, GLASS.frame_dark)
	_r(ci, x + 1, f.position.y, w - 2, 1, GLASS.frame)
	_r(ci, x + 1, f.end.y - 2, w - 2, 1, GLASS.frame_dark)
	if horiz:
		for i in range(24, int(w) - 4, 24):
			_r(ci, x + i, t.position.y + 1, 1, r.size.y + H_WALL - 2, GLASS.frame)
	else:
		for j in range(24, int(t.size.y) - 4, 24):
			_r(ci, x + 1, t.position.y + j, w - 2, 1, GLASS.frame)
	# Streaks of light across the face and the top, one pair per pane; a slow glint runs along the wall.
	if horiz:
		for i in range(4, int(w) - 6, 24):
			for k in 4:
				_r(ci, x + i + k + 1, f.position.y + H_WALL - 3 - k, 1, 1, GLASS.shine)
				_r(ci, x + i + k + 4, f.position.y + H_WALL - 3 - k, 1, 1, GLASS.shine_soft)
			_r(ci, x + i + 2, t.position.y + 3, 3, 1, GLASS.shine_soft)
		var g := fposmod(t_clock * 30.0 + _h(seed, 1) * 200.0, w + 60.0) - 30.0
		if g > 1 and g < w - 2:
			_r(ci, x + g, t.position.y + 1, 1, t.size.y + H_WALL - 2, Color(1, 1, 1, 0.25))
	else:
		for j in range(4, int(t.size.y) - 6, 24):
			for k in 3:
				_r(ci, x + 2 + k, t.position.y + j + 3 - k, 1, 1, GLASS.shine)
		for k in 3:
			_r(ci, x + 2 + k, f.position.y + H_WALL - 3 - k, 1, 1, GLASS.shine)


# ---------------------------------------------------------------- crates, hatches, grates, doors

static func crate(ci: CanvasItem, r: Rect2) -> void:
	var x := r.position.x
	var w := r.size.x
	var t := top_rect(r, H_CRATE)
	var f := face_rect(r, H_CRATE)
	_r(ci, x, t.position.y, w, r.size.y + H_CRATE, K)
	# Lid: boards running across, lit edge, two steel bands.
	_r(ci, x + 1, t.position.y + 1, w - 2, t.size.y - 1, WOOD.top)
	for j in range(4, int(t.size.y) - 1, 4):
		_r(ci, x + 1, t.position.y + j, w - 2, 1, WOOD.top_line)
	_r(ci, x + 1, t.position.y + 1, w - 2, 1, WOOD.edge)
	for bx in [3.0, w - 4.0]:
		_r(ci, x + bx, t.position.y + 1, 1, t.size.y - 1, WOOD.band)
	# Front: planks, a cross brace, nails.
	var fy := f.position.y
	_r(ci, x + 1, fy, w - 2, H_CRATE - 1, WOOD.face)
	for i in range(4, int(w) - 2, 4):
		_r(ci, x + i, fy + 1, 1, H_CRATE - 2, WOOD.plank)
	for i in int(w) - 4:
		var yy := roundf(i / maxf(1.0, w - 5) * (H_CRATE - 3))
		_r(ci, x + 2 + i, fy + 1 + yy, 1, 1, WOOD.brace)
	_r(ci, x + 1, fy, w - 2, 1, WOOD.edge)
	for bx in [3.0, w - 4.0]:
		_r(ci, x + bx, fy, 1, H_CRATE - 1, WOOD.band)
		_r(ci, x + bx, fy + H_CRATE - 3, 1, 1, WOOD.nail)


## Serving hatch (low wall): a knee-high roller table. You can't walk through a table, but gold and blasts go over it,
## and the rollers on top say so: the table is wider than its footprint so the rollers read, and it stands on legs with
## floor showing between them. The rollers turn slowly.
static func hatch(ci: CanvasItem, r: Rect2, t_clock: float) -> void:
	var horiz := r.size.x >= r.size.y
	var roll := int(t_clock * 8.0) % 3
	if horiz:
		var x := r.position.x
		var w := r.size.x
		var bed_y := r.end.y - H_HATCH - 4
		var bed_h := 6.0
		var legs_y := bed_y + bed_h
		var legs_h := r.end.y - legs_y
		# Legs every 16 px (and at both ends), floor between them.
		var lx := x + 1
		while lx < x + w:
			_r(ci, lx - 1, legs_y, 4, legs_h, K)
			_r(ci, lx, legs_y, 2, legs_h - 1, HATCH.leg)
			lx += 16
		_r(ci, x + w - 4, legs_y, 4, legs_h, K)
		_r(ci, x + w - 3, legs_y, 2, legs_h - 1, HATCH.leg)
		# The bed: side rails and rollers across it.
		_r(ci, x, bed_y - 1, w, bed_h + 2, K)
		_r(ci, x + 1, bed_y, w - 2, bed_h, HATCH.bed)
		for i in range(2, int(w) - 2, 3):
			_r(ci, x + i, bed_y + 1, 2, bed_h - 2, HATCH.roller_dark)
			_r(ci, x + i, bed_y + 1 + roll, 2, 1, HATCH.roller)
		_r(ci, x + 1, bed_y, w - 2, 1, HATCH.rail)
		_r(ci, x + 1, bed_y + bed_h - 1, w - 2, 1, HATCH.rail_dark)
		_r(ci, x + 1, bed_y + bed_h, w - 2, 1, HATCH.apron)
	else:
		var x := r.position.x + roundf(r.size.x / 2.0) - 3
		var y := r.position.y
		var h := r.size.y
		var bed_w := 6.0
		var lift := H_HATCH
		# Legs at the ends and every 16 px, seen as short posts under the bed's south side.
		var ly := y + 6
		while ly < y + h:
			_r(ci, x + 1, ly - lift + 2, 4, lift - 1, K)
			_r(ci, x + 2, ly - lift + 2, 2, lift - 2, HATCH.leg)
			ly += 16
		_r(ci, x - 1, y - lift - 1, bed_w + 2, h + 2, K)
		_r(ci, x, y - lift, bed_w, h, HATCH.bed)
		for j in range(1, int(h) - 2, 3):
			_r(ci, x + 1, y - lift + j, bed_w - 2, 2, HATCH.roller_dark)
			_r(ci, x + 1 + roll, y - lift + j, 1, 2, HATCH.roller)
		_r(ci, x, y - lift, 1, h, HATCH.rail)
		_r(ci, x + bed_w - 1, y - lift, 1, h, HATCH.rail_dark)
		# The south end of the bed shows its front edge.
		_r(ci, x - 1, y + h - lift, bed_w + 2, 3, K)
		_r(ci, x, y + h - lift, bed_w, 2, HATCH.apron)
		_r(ci, x + 1, y + h - lift + 2, 2, lift - 2, HATCH.leg)
		_r(ci, x + 3, y + h - lift + 2, 2, lift - 2, HATCH.leg)


## A grate in a wall (the small one squeezes through): a steel frame as tall as a wall, open in the middle, two bars
## from top to bottom. The bars bow apart while the small one is inside.
static func grate(ci: CanvasItem, r: Rect2, spread: float) -> void:
	var x := r.position.x
	var w := r.size.x
	var t := top_rect(r, H_WALL)
	var f := face_rect(r, H_WALL)
	_r(ci, x, t.position.y, w, r.size.y + H_WALL, K)
	_r(ci, x + 1, t.position.y + 1, w - 2, t.size.y - 1, GRATE.frame)
	_r(ci, x + 1, t.position.y + 1, w - 2, 1, GRATE.edge)
	# The opening, seen from above and through the front.
	_r(ci, x + 3, t.position.y + 3, w - 6, r.size.y + H_WALL - 5, GRATE.hole)
	_r(ci, x + 1, f.position.y, w - 2, 1, GRATE.frame)
	_r(ci, x + 1, f.end.y - 2, w - 2, 1, GRATE.face)
	var hx := x + 3
	var hw := w - 6
	var bars := [roundf(hw / 3.0 - 0.5), roundf(2.0 * hw / 3.0 - 0.5)]
	var top := t.position.y + 3
	var hh := r.size.y + H_WALL - 5
	for k in 2:
		for j in int(hh):
			var mid := absf(j + 0.5 - hh / 2.0) < hh / 3.0
			var off := (-spread if k == 0 else spread) if mid else 0.0
			_r(ci, hx + bars[k] + off, top + j, 1, 1, GRATE.bar_top if j == 0 else GRATE.bar)


## Corner door panel: steel with yellow-black ends, standing like a wall.
static func door(ci: CanvasItem, r: Rect2) -> void:
	steel(ci, r)
	var t := top_rect(r, H_WALL)
	var horiz := r.size.x >= r.size.y
	for i in 6:
		var c: Color = HAZARD if (i >> 1) % 2 == 0 else K
		if horiz:
			_r(ci, r.position.x + 1 + i, t.position.y + 1, 1, r.size.y + H_WALL - 2, c)
			_r(ci, r.end.x - 2 - i, t.position.y + 1, 1, r.size.y + H_WALL - 2, c)
		else:
			_r(ci, r.position.x + 1, t.position.y + 1 + i, r.size.x - 2, 1, c)
			_r(ci, r.position.x + 1, t.end.y - 2 - i, r.size.x - 2, 1, c)
