extends RefCounted
## The restless planet (art build v3.5, user 12-10: put the space comic art in, the planet is alive and unstable, lava
## erupts out of the pits and splashes onto the map, cargo pods fall from the sky instead of the wooden crates).
## (preloaded as Planet by art_skin.gd; no class_name, like art_cast.gd.)
## - The ground: the space comic thread's alien soil (scene.py ground(): purple-brown, low blotches, halftone grain,
##   pebbles, craters, cracks, a little moss and crystal), a rock frame round the map with a cliff edge, and the part
##   zones as crash sites (scorched halftone, two skid marks, embers, the gold corners) instead of "VAULT n".
## - Cargo pods: a light steel container with ribs, a hazard band and a cyan beacon; while one falls, its shadow grows
##   under red corner marks and it comes down with a re-entry flame; it lands hot.
## - Lava: a pit about to go glows and spits; it erupts in columns; blobs fly in arcs with ember trails over a marked
##   landing ring; they splash and leave a puddle that cools from red to black crust (dark, not too bright: the lava
##   rule from 12-09).
## All in art pixels (1 art px = 2 world px).

static var on := true

const K := Color("#0b111a")
const G := {
	"g0": Color("#1a1320"), "g1": Color("#211928"), "g2": Color("#261d2e"), "g3": Color("#2f2438"), "g4": Color("#3a2d45"),
	"g5": Color("#4b3b58"), "scorch": Color("#130d17"), "ember": Color("#ff7a3c"), "h": Color("#ffd45d"), "O": Color("#c98a2b"),
	"rk0": Color("#1c1524"), "rk1": Color("#2b2136"), "rk2": Color("#3d3049"), "rk3": Color("#55456a"),
}
const POD := {
	"hi": Color("#eef3f8"), "top": Color("#d5dde6"), "rib": Color("#aab7c6"), "face": Color("#8d9cad"), "dark": Color("#5f6b79"),
	"deep": Color("#3b4552"), "haz": Color("#ffd45d"), "haz2": Color("#3a3320"), "light": Color("#80edff"), "mark": Color("#e0483f"),
}
const LAVA := {
	"crust": Color("#1a0f12"), "dark": Color("#3a1418"), "deep": Color("#6e1414"), "body": Color("#b8241c"), "hot": Color("#d9441c"),
	"bright": Color("#f2551c"), "glow": Color("#ffa22a"), "core": Color("#ffe48a"), "smoke": Color("#4c3a48"),
}
const H_POD := 9.0
const GROUND := "res://art/img/ground_alien_640x384_1f.png"
const ROCK := "res://art/img/rock_alien_128x128_1f.png"
## Margin of rock round the floor in the floor image (art px): enough to fill the screen round the map.
const MARGIN := 48

static var _ground_img: Image
static var _rock_img: Image


static func _img(path: String) -> Image:
	var img: Image = (load(path) as Texture2D).get_image().duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _tile(dst: Image, src: Image, rect: Rect2i, ox: int, oy: int) -> void:
	var sw := src.get_width()
	var sh := src.get_height()
	var y := rect.position.y
	while y < rect.end.y:
		var sy := posmod(y - oy, sh)
		var hgt := mini(sh - sy, rect.end.y - y)
		var x := rect.position.x
		while x < rect.end.x:
			var sx := posmod(x - ox, sw)
			var wid := mini(sw - sx, rect.end.x - x)
			dst.blit_rect(src, Rect2i(sx, sy, wid, hgt), Vector2i(x, y))
			x += wid
		y += hgt


## Rock everywhere, then the soil inside the floor, then the cliff edge round it. floor: the floor in image pixels.
static func paint_ground(img: Image, floor_r: Rect2i) -> void:
	if _ground_img == null:
		_ground_img = _img(GROUND)
		_rock_img = _img(ROCK)
	_tile(img, _rock_img, Rect2i(0, 0, img.get_width(), img.get_height()), 0, 0)
	_tile(img, _ground_img, floor_r, floor_r.position.x, floor_r.position.y)
	# Cliff: a black lip all round, the top cliff throws a shadow onto the soil, a lit edge on the rock below.
	var x0 := floor_r.position.x
	var y0 := floor_r.position.y
	var x1 := floor_r.end.x
	var y1 := floor_r.end.y
	img.fill_rect(Rect2i(x0 - 2, y0 - 2, x1 - x0 + 4, 2), K)
	img.fill_rect(Rect2i(x0 - 2, y1, x1 - x0 + 4, 2), K)
	img.fill_rect(Rect2i(x0 - 2, y0, 2, y1 - y0), K)
	img.fill_rect(Rect2i(x1, y0, 2, y1 - y0), K)
	img.fill_rect(Rect2i(x0, y0, x1 - x0, 3), G.g0)
	img.fill_rect(Rect2i(x0 - 2, y1 + 2, x1 - x0 + 4, 1), G.rk3)
	for y in range(y0, y1):
		_blend(img, x0, y, Color(G.g0, 0.7))


## A part zone as a crash site (scene.py crash_site()): scorched halftone, two skid marks from the map's side, embers,
## gold corners. side: -1 skids come in from the left, 1 from the right.
static func crash_site(img: Image, r: Rect2i, side: int, seed: int) -> void:
	var c := Vector2(r.get_center())
	var half := Vector2(r.size) * 0.5
	for y in range(r.position.y, r.end.y, 3):
		for x in range(r.position.x + ((y - r.position.y) / 3 % 2) * 1, r.end.x, 3):
			var q := (Vector2(x, y) - c) / half
			var d := q.length_squared()
			if d < 0.72:
				_blend(img, x, y, Color(G.scorch, 0.95))
				if d < 0.25:
					_blend(img, x + 1, y, Color(G.scorch, 0.9))
					_blend(img, x, y + 1, Color(G.scorch, 0.9))
	# Skid marks: from the middle out to the side the wreck came in from.
	var sx: float = r.end.x if side > 0 else r.position.x
	for off in [-5.0, 5.0]:
		var a := c + Vector2(0, off)
		var b := Vector2(sx, c.y + off * 1.6)
		var n := int(a.distance_to(b))
		for i in n:
			var p := a.lerp(b, float(i) / maxf(n, 1)).round()
			for t in 3:
				_blend(img, int(p.x), int(p.y) + t - 1, Color(G.g0, 0.9))
	# Embers.
	for i in 6:
		var ex := int(c.x + (_h(i, seed) - 0.5) * half.x * 1.2)
		var ey := int(c.y + (_h(i + 9, seed) - 0.5) * half.y * 1.0)
		_blend(img, ex, ey, G.ember)
		_blend(img, ex, ey - 1, Color(G.h, 0.8))
	# Bits of hull lying about.
	for i in 3:
		var bx := int(c.x + (_h(i + 20, seed) - 0.5) * half.x * 1.4)
		var by := int(c.y + (_h(i + 30, seed) - 0.5) * half.y * 1.4)
		for k in 3:
			_blend(img, bx + k, by + (k % 2), Color("#8d9cad"))
		_blend(img, bx, by + 1, Color("#3b4552"))
	# Gold corners: parts turn up here.
	var corners := [[r.position.x + 2, r.position.y + 2, 1, 1], [r.end.x - 3, r.position.y + 2, -1, 1],
		[r.position.x + 2, r.end.y - 3, 1, -1], [r.end.x - 3, r.end.y - 3, -1, -1]]
	for cn in corners:
		for i in 6:
			_blend(img, cn[0] + cn[2] * i, cn[1], G.O)
			_blend(img, cn[0], cn[1] + cn[3] * i, G.O)


static func _blend(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	img.set_pixel(x, y, img.get_pixel(x, y).blend(c))


static func _h(i: int, s: int) -> float:
	return fposmod(sin(i * 12.9898 + s * 78.233) * 43758.5453, 1.0)


static func _r(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	if w <= 0 or h <= 0 or c.a <= 0.0:
		return
	ci.draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), c)


# ---------------------------------------------------------------- cargo pods

## A pod standing on footprint r: a shipping container (longer than it is deep). heat 0..1: just landed (glowing
## underside). blink: the beacon.
static func pod(ci: CanvasItem, r: Rect2, heat: float, blink: bool) -> void:
	var x := r.position.x
	var w := r.size.x
	var ty := r.position.y - H_POD
	var th := r.size.y
	var fy := r.end.y - H_POD
	_r(ci, x, ty, w, th + H_POD, K)
	# Roof: ribs running front to back, a lit edge, corner castings, hazard ends, the beacon.
	_r(ci, x + 1, ty + 1, w - 2, th - 1, POD.top)
	for i in range(3, int(w) - 3, 2):
		_r(ci, x + i, ty + 2, 1, th - 3, POD.rib)
	_r(ci, x + 1, ty + 1, w - 2, 1, POD.hi)
	for cx in [x + 1, x + w - 3]:
		for cy in [ty + 1, ty + th - 2]:
			_r(ci, cx, cy, 2, 2, POD.dark)
	for j in range(int(th) - 4):
		var yy := ty + 2 + j
		_r(ci, x + 1, yy, 2, 1, POD.haz if (j / 2) % 2 == 0 else POD.haz2)
		_r(ci, x + w - 3, yy, 2, 1, POD.haz if (j / 2) % 2 == 1 else POD.haz2)
	var bx := roundf(x + w * 0.5) - 1
	_r(ci, bx, ty + 3, 2, 2, POD.light if blink else Color(POD.light, 0.35))
	if blink:
		_r(ci, bx - 1, ty + 2, 4, 4, Color(POD.light, 0.25))
	# Front: corrugated side, a red stencil, the doors at the right end with bars and a latch, a dark foot.
	_r(ci, x + 1, fy, w - 2, H_POD - 1, POD.face)
	for i in range(2, int(w) - 2, 2):
		_r(ci, x + i, fy + 1, 1, H_POD - 2, POD.dark)
	_r(ci, x + 1, fy, w - 2, 1, POD.hi)
	_r(ci, x + 1, fy + H_POD - 2, w - 2, 1, POD.deep)
	_r(ci, x + 3, fy + 2, 4, 2, POD.mark)
	_r(ci, x + 4, fy + 2, 2, 1, POD.hi)
	var dx := x + w - 7
	_r(ci, dx, fy + 1, 1, H_POD - 2, POD.deep)
	for b in [dx + 2, dx + 4]:
		_r(ci, b, fy + 1, 1, H_POD - 2, POD.hi)
	_r(ci, dx + 3, fy + 3, 1, 2, POD.haz)
	if heat > 0.0:
		_r(ci, x + 1, fy + H_POD - 4, w - 2, 3, Color(LAVA.bright, 0.55 * heat))
		_r(ci, x + 1, fy + H_POD - 2, w - 2, 1, Color(LAVA.glow, 0.7 * heat))


## Under a falling pod: a growing shadow and blinking red corners (k 0..1 of the fall).
static func pod_warning(ci: CanvasItem, r: Rect2, k: float, clock: float) -> void:
	var c := r.get_center()
	var s := 0.35 + 0.65 * k
	_ellipse(ci, c + Vector2(0, 1), r.size.x * 0.6 * s, r.size.y * 0.4 * s, Color(0, 0, 0.02, 0.2 + 0.4 * k))
	var rate := lerpf(4.0, 14.0, k)
	if int(clock * rate) % 2 == 0 or k > 0.85:
		var g := r.grow(2.0 + 3.0 * (1.0 - k))
		var col := Color("#ff4a3c")
		for cn in [[g.position.x, g.position.y, 1, 1], [g.end.x - 1, g.position.y, -1, 1], [g.position.x, g.end.y - 1, 1, -1], [g.end.x - 1, g.end.y - 1, -1, -1]]:
			_r(ci, cn[0] + (0 if cn[2] > 0 else -3), cn[1], 4, 1, col)
			_r(ci, cn[0], cn[1] + (0 if cn[3] > 0 else -3), 1, 4, col)


## The pod in the air: `drop` art px above its footprint, with its re-entry flame above it.
static func pod_falling(ci: CanvasItem, r: Rect2, drop: float, clock: float) -> void:
	var up := r
	up.position.y -= drop
	var c := Vector2(up.get_center().x, up.position.y - H_POD)
	var flick := 0.8 + 0.2 * sin(clock * 40.0)
	var trail := 26.0 * flick
	for i in int(trail):
		var u := float(i) / trail
		var wid := lerpf(up.size.x * 0.7, 2.0, u)
		var col: Color = LAVA.core if u < 0.2 else (LAVA.glow if u < 0.45 else (LAVA.bright if u < 0.7 else LAVA.smoke))
		_r(ci, c.x - wid * 0.5, c.y - 1 - i, wid, 1, Color(col, 0.85 * (1.0 - u * 0.6)))
	pod(ci, up, 1.0, false)
	_r(ci, up.position.x, up.end.y - H_POD - 1, up.size.x, 1, Color(LAVA.core, 0.8))


static func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	for y in range(-int(ry), int(ry) + 1):
		var half := rx * sqrt(maxf(0.0, 1.0 - pow(y / maxf(ry, 0.5), 2.0)))
		_r(ci, roundf(c.x - half), roundf(c.y + y), roundf(half * 2.0), 1, col)


## Scorch ring round a pod that just landed (fades over its life).
static func scorch(ci: CanvasItem, r: Rect2, k: float) -> void:
	var g := r.grow(3.0)
	var a := 0.55 * (1.0 - k)
	for i in range(0, int(g.size.x), 2):
		_r(ci, g.position.x + i, g.end.y, 1, 1, Color(G.scorch, a))
		_r(ci, g.position.x + i + 1, g.end.y + 1, 1, 1, Color(G.scorch, a * 0.7))
	for i in range(0, int(g.size.y), 2):
		_r(ci, g.position.x - 1, g.position.y + i, 1, 1, Color(G.scorch, a))
		_r(ci, g.end.x, g.position.y + i, 1, 1, Color(G.scorch, a))


## Landing burst: a dust ring rolling out and sparks (u 0..1).
static func pod_impact(ci: CanvasItem, r: Rect2, u: float, seed: int) -> void:
	var c := r.get_center() + Vector2(0, r.size.y * 0.3)
	var rad := lerpf(r.size.x * 0.5, r.size.x * 1.4, 1.0 - pow(1.0 - u, 2.0))
	for i in 18:
		var a := i * TAU / 18.0 + _h(i, seed) * 0.3
		var p := c + Vector2(cos(a) * rad, sin(a) * rad * 0.55)
		var s := 3.0 * (1.0 - u) + 1.0
		_r(ci, p.x - s * 0.5, p.y - s * 0.5, s, s, Color(G.g5, 0.8 * (1.0 - u)))
	if u < 0.4:
		for i in 8:
			var a := _h(i + 40, seed) * TAU
			var p := c + Vector2.from_angle(a) * (4.0 + 20.0 * u / 0.4)
			_r(ci, p.x, p.y - 6.0 * sin(u / 0.4 * PI), 1, 1, LAVA.glow if i % 2 else POD.hi)


# ---------------------------------------------------------------- lava

## A pit about to erupt (k 0..1): the surface brightens and pulses, bits of lava spit up.
static func rumble(ci: CanvasItem, pieces: Array, k: float, clock: float, seed: int) -> void:
	var pulse := 0.5 + 0.5 * sin(clock * 16.0)
	for pr: Rect2 in pieces:
		_r(ci, pr.position.x, pr.position.y, pr.size.x, pr.size.y, Color(LAVA.bright, (0.08 + 0.14 * k) * (0.6 + 0.4 * pulse)))
	var n := int(4 + 10 * k)
	for i in n:
		var pr: Rect2 = pieces[i % pieces.size()]
		var life := 0.45
		var t0 := _h(i, seed) * life
		var u := fposmod(clock + t0, life) / life
		var p := Vector2(pr.position.x + 2 + _h(i + 3, seed + int(clock / life)) * (pr.size.x - 4), pr.position.y + 2 + _h(i + 7, seed + int(clock / life)) * (pr.size.y - 4))
		var hop := sin(u * PI) * (3.0 + 4.0 * k)
		_r(ci, p.x, p.y - hop, 1, 1, LAVA.glow if u < 0.5 else LAVA.bright)
		if u > 0.6:
			_r(ci, p.x + 1, p.y - hop - 2, 1, 1, Color(LAVA.smoke, 0.6))


## A lava column shooting out of the pit at p (u 0..1 of its life).
static func geyser(ci: CanvasItem, p: Vector2, u: float, seed: int, size := 1.0) -> void:
	var hgt := 46.0 * size * sin(minf(u * 1.3, 1.0) * PI)
	var wid := maxf(3.0, 9.0 * size * (1.0 - u * 0.4))
	# A boiling ring where it comes out.
	_ellipse(ci, p, 7.0 * (1.0 - u * 0.5), 3.0, Color(LAVA.bright, 0.8 * (1.0 - u)))
	_ellipse(ci, p, 4.0 * (1.0 - u * 0.5), 1.5, Color(LAVA.glow, 0.8 * (1.0 - u)))
	for i in int(hgt):
		var v := float(i) / maxf(hgt, 1.0)
		var w := wid * (1.0 - v * 0.5) + (1.0 if (i + int(u * 30.0)) % 3 == 0 else 0.0)
		_r(ci, p.x - w * 0.5, p.y - i, w, 1, LAVA.body)
		_r(ci, p.x - w * 0.5 + 1, p.y - i, maxf(w - 2.0, 1.0), 1, LAVA.bright)
		if v < 0.5 and u < 0.5:
			_r(ci, p.x, p.y - i, 1, 1, LAVA.glow)
	# Droplets thrown off the crown.
	for i in 10:
		var a := -PI * 0.5 + (_h(i, seed) - 0.5) * 2.4
		var d := (6.0 + 18.0 * u * (0.6 + 0.6 * _h(i + 11, seed))) * size
		var q := p + Vector2(0, -hgt) + Vector2.from_angle(a) * d + Vector2(0, 30.0 * size * u * u)
		_r(ci, q.x, q.y, 2, 2, LAVA.bright if u < 0.6 else LAVA.deep)


## Where a blob lands, while it flies (k 0..1): a ring tightening to the splash size, pulsing.
static func target(ci: CanvasItem, at: Vector2, radius: float, k: float, clock: float) -> void:
	var pulse := 0.5 + 0.5 * sin(clock * lerpf(8.0, 22.0, k))
	var r := lerpf(radius * 1.6, radius, k)
	var col := Color(LAVA.bright, 0.5 + 0.5 * pulse)
	_ellipse(ci, at, radius * k, radius * 0.6 * k, Color(LAVA.deep, 0.35 * k))
	for i in 36:
		if i % 3 == 2:
			continue
		var a := i * TAU / 36.0 + clock * 1.5
		var q := at + Vector2(cos(a) * r, sin(a) * r * 0.6)
		_r(ci, q.x, q.y, 1, 1, col)
		_r(ci, q.x, q.y + 1, 1, 1, Color(K, 0.6))
	_r(ci, at.x, at.y - 1, 1, 3, Color(LAVA.glow, 0.5 + 0.5 * pulse))


## The blob in the air: ground point g, height z (art px); its shadow on the floor and an ember trail.
static func blob(ci: CanvasItem, g: Vector2, z: float, trail: Array, clock: float) -> void:
	var s := clampf(1.0 - z / 120.0, 0.3, 1.0)
	_ellipse(ci, g, 3.0 * s + 1.0, 1.5 * s + 0.5, Color(0, 0, 0.02, 0.45 * s))
	for i in trail.size():
		var q: Vector2 = trail[i]
		var u := float(i) / maxf(trail.size(), 1)
		var sz := 2.0 if u < 0.5 else 1.0
		_r(ci, q.x, q.y, sz, sz, Color(LAVA.bright if u < 0.4 else (LAVA.deep if u < 0.75 else LAVA.smoke), 1.0 - u * 0.7))
	var p := (g - Vector2(0, z)).round()
	_r(ci, p.x - 4, p.y - 3, 8, 7, K)
	_r(ci, p.x - 3, p.y - 4, 6, 9, K)
	_r(ci, p.x - 3, p.y - 3, 6, 7, LAVA.body)
	_r(ci, p.x - 2, p.y - 4, 4, 1, LAVA.body)
	_r(ci, p.x - 3, p.y - 2, 6, 3, LAVA.bright)
	_r(ci, p.x - 1, p.y - 2, 3, 2, LAVA.glow)
	if int(clock * 20.0) % 2 == 0:
		_r(ci, p.x, p.y - 2, 1, 1, LAVA.core)
	_r(ci, p.x + 1, p.y + 2, 2, 1, LAVA.crust)
	_r(ci, p.x - 3, p.y + 1, 1, 1, LAVA.crust)


## A splash where a blob hit (u 0..1 over the first moment): droplets flying out and down.
static func splash(ci: CanvasItem, at: Vector2, u: float, seed: int) -> void:
	for i in 10:
		var a := _h(i, seed) * TAU
		var d := 4.0 + 12.0 * u * (0.6 + 0.6 * _h(i + 5, seed))
		var q := at + Vector2(cos(a) * d, sin(a) * d * 0.6 - 8.0 * sin(u * PI))
		_r(ci, q.x, q.y, 1, 1, LAVA.glow if u < 0.35 else LAVA.bright)
	if u < 0.25:
		var r := 3.0 + 10.0 * u / 0.25
		for i in 16:
			var a := i * TAU / 16.0
			_r(ci, at.x + cos(a) * r, at.y + sin(a) * r * 0.6, 1, 1, Color(LAVA.glow, 1.0 - u / 0.25))


## Feet in hot lava (at = the feet, art px). The glow goes on the floor under them (sizzle_glow); this draws, over
## them, wisps of steam curling up beside the legs (not across the body) and embers popping at the feet.
static func sizzle_glow(ci: CanvasItem, at: Vector2, clock: float) -> void:
	_ellipse(ci, at + Vector2(0, 1), 9.0, 3.5, Color(LAVA.glow, 0.45 + 0.2 * sin(clock * 18.0)))
	_ellipse(ci, at + Vector2(0, 1), 5.0, 2.0, Color(LAVA.core, 0.35))


static func sizzle(ci: CanvasItem, at: Vector2, clock: float, seed: int) -> void:
	for i in 4:
		var life := 0.7
		var u := fposmod(clock + _h(i, seed) * life, life) / life
		var side := -1.0 if i % 2 else 1.0
		var x := at.x + side * (7.0 + 2.0 * sin(u * 6.0 + i))
		var y := at.y - 1.0 - u * 12.0
		_r(ci, x, y, 2 if u < 0.5 else 1, 1, Color(LAVA.smoke.lightened(0.45), 0.6 * (1.0 - u)))
	for i in 3:
		var life := 0.4
		var u := fposmod(clock + _h(i + 9, seed) * life, life) / life
		var x := at.x + (_h(i + 4, seed + int((clock + _h(i + 9, seed) * life) / life)) - 0.5) * 14.0
		_r(ci, x, at.y + 1 - sin(u * PI) * 4.0, 1, 1, Color(LAVA.glow if u < 0.5 else LAVA.bright, 1.0 - u))


## The puddle a blob leaves (age k 0..1 of its life): hot and red, then darkening to a crust with fading cracks.
static func puddle(ci: CanvasItem, at: Vector2, radius: float, k: float, seed: int) -> void:
	# v3.5 (user 12-11, "lasts about five seconds"): red-hot for the first 60% of its life, cooling over the next 20%,
	# then a dark crust that fades out.
	var fade := clampf((1.0 - k) / 0.15, 0.0, 1.0)
	var heat := clampf(1.0 - (k - 0.6) / 0.2, 0.0, 1.0)
	var body: Color = LAVA.crust.lerp(LAVA.body, heat)
	var rim: Color = K
	var n := 14
	var pts := PackedVector2Array()
	for i in n:
		var a := i * TAU / n
		var rr := radius * (0.7 + 0.45 * _h(i, seed))
		pts.append((at + Vector2(cos(a) * rr, sin(a) * rr * 0.6)).round())
	var rim_pts := PackedVector2Array()
	for q in pts:
		rim_pts.append(at + (q - at) * 1.15 + Vector2(0, 1))
	ci.draw_colored_polygon(rim_pts, Color(rim, 0.8 * fade))
	ci.draw_colored_polygon(pts, Color(body, fade))
	# Cracks / hot veins.
	var vein: Color = LAVA.glow.lerp(LAVA.hot, 1.0 - heat)
	var va := (0.35 + 0.65 * heat) * fade * (1.0 if k < 0.85 else (1.0 - k) / 0.15)
	for i in 4:
		var a := _h(i + 20, seed) * TAU
		var len := radius * (0.4 + 0.4 * _h(i + 30, seed))
		for j in int(len):
			var q := at + Vector2(cos(a + j * 0.15) * j, sin(a + j * 0.15) * j * 0.6)
			_r(ci, q.x, q.y, 1, 1, Color(vein, va))
	if heat > 0.0:
		_ellipse(ci, at, radius * 0.35, radius * 0.2, Color(LAVA.bright, 0.8 * heat * fade))
	# Satellite drops.
	for i in 4:
		var a := _h(i + 50, seed) * TAU
		var q := at + Vector2(cos(a), sin(a) * 0.6) * radius * (1.25 + 0.3 * _h(i + 60, seed))
		_r(ci, q.x, q.y, 2, 1, Color(body, fade))
	# Steam over a hot puddle.
	if heat > 0.2:
		for i in 3:
			var u := fposmod(k * 6.0 + i / 3.0, 1.0)
			var q := at + Vector2((_h(i + 70, seed) - 0.5) * radius, -u * 10.0)
			_r(ci, q.x, q.y, 1, 1, Color(LAVA.smoke, 0.6 * (1.0 - u) * heat))
