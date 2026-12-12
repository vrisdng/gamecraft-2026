## Lava pits for the art build (12-10, user: "put the lava in the art build too"). The space comic thread's lava, ported from
## art/comic/scene.py pits(style 'lava'): ground baked red in two rings of halftone and glow, a black cooled crust
## round the edge, short red cracks in the ground, a dark rock lip along the top (you look down into it), and the molten
## surface: four sine waves stepped round a 24-step loop at 130 ms a step, mostly dark red with the bright colours
## only in thin seams (the user found the first lava too bright and too fast, 12-09). Ten bubbles swell and pop.
## Everything but the surface and the bubbles is baked into the floor image; the surface is a small shader.
## (preloaded as Lava by art_skin.gd; no class_name, like art_cast.gd.)
## Switch: Lava.on = false brings back the old black pits.

static var on := true
## v3.8 (user 12-11: more layers in the lava, approved): the molten surface in layers (see SHADER, `layered`).
static var layers := true
const STEP := 0.13
const STEPS := 24
const BUBBLES := 10
const LV := {
	"crust": Color("#1e0d10"), "crust2": Color("#3a1614"), "dk": Color("#6e1414"), "md": Color("#b8241c"),
	"hi": Color("#d9441c"), "hot": Color("#ffa22a"), "core": Color("#ffe48a"),
	"rock": Color("#2a1418"), "rock2": Color("#45201c"), "glow1": Color("#3a1c24"), "glow2": Color("#4f2024"),
}

const SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform float t = 0.0;
uniform float layered = 0.0;
const vec3 CRUST = vec3(30.0, 13.0, 16.0) / 255.0;
const vec3 CRUST2 = vec3(58.0, 22.0, 20.0) / 255.0;
const vec3 DK = vec3(110.0, 20.0, 20.0) / 255.0;
const vec3 MD = vec3(184.0, 36.0, 28.0) / 255.0;
const vec3 HI = vec3(217.0, 68.0, 28.0) / 255.0;
const vec3 HOT = vec3(255.0, 162.0, 42.0) / 255.0;
const vec3 CORE = vec3(255.0, 228.0, 138.0) / 255.0;
// Crust plates: long flat shapes, a fixed pattern that drifts.
float plate(vec2 q) {
	return sin(q.x * 0.17 + 1.7 * sin(q.y * 0.13)) + sin(q.y * 0.45 + 1.3) + 0.8 * sin((q.x - q.y) * 0.21 + 0.7);
}

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	if (m.r < 0.5) {
		discard;
	}
	vec2 p = floor(UV * vec2(textureSize(TEXTURE, 0)));
	float x = p.x;
	float y = p.y;
	float v = sin(x * 0.21 + t) + sin(y * 0.33 - t) + sin((x + y) * 0.11 + t) + 0.6 * sin((x - 2.0 * y) * 0.19 - 2.0 * t);
	vec3 c = CORE;
	bool done = false;
	if (layered > 0.5) {
		float d = floor(m.g * 15.0 + 0.5);     // px in from the edge of the molten surface
		float s = floor(m.b * 15.0 + 0.5);     // px down from the rock lip
		// Layers: a crust ring, a dark red band, then hotter towards the middle; in shadow under the lip.
		v += mix(-1.4, 0.2, smoothstep(2.0, 10.0, d));
		if (s < 4.0) {
			v -= 0.9;
		}
		// Crust plates floating in the outer band, drifting slowly round a small loop; their cracks glow.
		vec2 q = p + vec2(3.0 * cos(t), 2.0 * sin(t));
		float pl = plate(q);
		float pu = plate(q - vec2(0.0, 1.0));
		float th = mix(2.4, 1.15, 1.0 - smoothstep(4.0, 11.0, d));
		done = true;
		if (d < 1.5) {
			c = CRUST2;
		} else if (d < 2.5) {
			c = v > 0.8 ? MD : DK;
		} else if (pl > th) {
			c = pu > th ? CRUST2 : DK;           // a plate, its top edge catching the light
		} else if (pu > th) {
			c = HI;                              // the glowing seam under a plate
		} else {
			done = false;
		}
	}
	if (done) {
		// set by the layers above
	} else if (v < -1.9) {
		c = v > -2.3 ? CRUST2 : CRUST;
	} else if (v < -0.4) {
		c = DK;
	} else if (v < 1.5) {
		c = MD;
	} else if (v < 2.4) {
		c = HI;
	} else if (v < 3.0) {
		c = HOT;
	}
	COLOR = vec4(c, 1.0);
}
"""


## The loop phase now (0 to TAU in 24 steps).
static func phase(clock: float) -> float:
	return float(int(clock / STEP) % STEPS) * TAU / STEPS


static func make_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


## Paints the static part of the lava pits into `img` (the floor image) for pit rects in image pixels.
## Returns {"mask": Image (white where the molten surface shows), "bubbles": [[Vector2i image pixel, phase offset], ...]}.
static func bake(img: Image, rects: Array, seed := 5) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var inside := {}
	for r: Rect2i in rects:
		for y in range(maxi(r.position.y, 0), mini(r.end.y, h)):
			for x in range(maxi(r.position.x, 0), mini(r.end.x, w)):
				inside[Vector2i(x, y)] = true
	# Ragged edge: bite away about a third of the edge pixels, so it isn't square like a wall.
	var edge: Array[Vector2i] = []
	for p: Vector2i in inside:
		for n in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not inside.has(p + n):
				edge.append(p)
				break
	edge.sort()
	for p in edge:
		if rng.randf() < 0.3:
			inside.erase(p)
	# Distance out from the pit, counting diagonals (1 = crust, 2 = glow, 3-4 = halftone glow).
	# Only the pixels within 2 px of a rect's edge can touch the outside, so the search starts from those (12-12: the
	# whole bake ran at every map change and showed as a hitch; the result is the same pixel for pixel).
	var flat := PackedByteArray()
	flat.resize(w * h)
	for p: Vector2i in inside:
		flat[p.y * w + p.x] = 1
	var dist := {}
	var front: Array = []
	for r: Rect2i in rects:
		for y in range(maxi(r.position.y, 0), mini(r.end.y, h)):
			for x in range(maxi(r.position.x, 0), mini(r.end.x, w)):
				if x - r.position.x < 2 or r.end.x - 1 - x < 2 or y - r.position.y < 2 or r.end.y - 1 - y < 2:
					if flat[y * w + x] == 1:
						front.append(Vector2i(x, y))
	for d in range(1, 5):
		var next: Array = []
		for p: Vector2i in front:
			for dy in range(-1, 2):
				var qy := p.y + dy
				if qy < 0 or qy >= h:
					continue
				for dx in range(-1, 2):
					var qx := p.x + dx
					if qx < 0 or qx >= w:
						continue
					var qi := qy * w + qx
					if flat[qi] != 0:
						continue
					flat[qi] = 2
					var q := Vector2i(qx, qy)
					dist[q] = d
					next.append(q)
		front = next
	for q: Vector2i in dist:
		var d: int = dist[q]
		if d == 1:
			img.set_pixelv(q, LV.crust)
		elif d == 2:
			img.set_pixelv(q, LV.glow2)
		elif _dot(q, 3, 2):
			img.set_pixelv(q, LV.glow1)
	# Cracks in the baked ground: short red zigzags from the crust outwards.
	var starts: Array[Vector2i] = []
	for q: Vector2i in dist:
		if dist[q] == 1 and q.x % 2 == 0 and q.y % 2 == 0:
			starts.append(q)
	starts.sort()
	for i in mini(50, starts.size()):
		var at := Vector2(starts[rng.randi_range(0, starts.size() - 1)])
		var a := rng.randf() * TAU
		for k in rng.randi_range(2, 4):
			a += rng.randf_range(-0.7, 0.7)
			var to := at + Vector2.from_angle(a) * 2.0
			var cell := Vector2i(clampi(int(to.x), 0, w - 1), clampi(int(to.y), 0, h - 1))
			if inside.has(cell):
				break
			for s in 3:
				var p := Vector2i((at + (to - at) * s / 2.0).round())
				if p.x >= 0 and p.y >= 0 and p.x < w and p.y < h and not inside.has(p):
					img.set_pixelv(p, LV.dk)
			at = to
	# Inside: a dark rock lip along the top (3 rows, the top one lighter), then halftone into the lava.
	var mask := Image.create(w, h, false, Image.FORMAT_RGB8 if layers else Image.FORMAT_L8)
	var inner: Array[Vector2i] = []
	for p: Vector2i in inside:
		var shown := true
		if not inside.has(p - Vector2i(0, 1)):
			img.set_pixelv(p, LV.rock2)
			shown = false
		elif not inside.has(p - Vector2i(0, 3)):
			img.set_pixelv(p, LV.rock)
			shown = false
		elif not inside.has(p - Vector2i(0, 5)) and _dot(p, 3, 3):
			img.set_pixelv(p, LV.dk)
			shown = false
		if shown:
			mask.set_pixelv(p, Color.WHITE)
			if inside.has(p - Vector2i(0, 6)) and p.x % 3 == 0 and p.y % 3 == 0:
				inner.append(p)
	inner.sort()
	if layers:
		_bake_depth(mask, rects)
	var bubbles: Array = []
	for i in mini(BUBBLES, inner.size()):
		bubbles.append([inner[rng.randi_range(0, inner.size() - 1)], rng.randf()])
	return {"mask": mask, "bubbles": bubbles}


## ck.py dots(): a dot every `step` px (every other row shifted by half a step); level 2 is a plus, level 3 a 3x3 square.
static func _dot(p: Vector2i, step: int, level: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if level < 3 and dx != 0 and dy != 0:
				continue
			var cy := p.y - dy
			var cx := p.x - dx
			if cy % step == 0 and (cx - (cy / step % 2) * (step / 2)) % step == 0:
				return true
	return false


## Layers: green = px in from the edge of the molten surface, blue = px down from the rock lip (both /15).
## Flat byte arrays over the pit rects only: scanning the whole floor with get_pixel took about a quarter of a second
## at every map change (a visible hitch in the tutorial, 12-12). Same result as before, pixel for pixel.
static func _bake_depth(mask: Image, rects: Array) -> void:
	var w := mask.get_width()
	var h := mask.get_height()
	var data := mask.get_data()
	var bpp := 3 if mask.get_format() == Image.FORMAT_RGB8 else 1
	var lit := PackedByteArray()
	lit.resize(w * h)
	var cells := PackedInt32Array()
	for r: Rect2i in rects:
		for y in range(maxi(r.position.y, 0), mini(r.end.y, h)):
			for x in range(maxi(r.position.x, 0), mini(r.end.x, w)):
				var i := y * w + x
				if lit[i] == 0 and data[i * bpp] > 127:
					lit[i] = 1
					cells.append(i)
	var depth := PackedByteArray()
	depth.resize(w * h)
	var front := PackedInt32Array()
	for i in cells:
		var x := i % w
		var y := i / w
		if x == 0 or y == 0 or x == w - 1 or y == h - 1 or lit[i - 1] == 0 or lit[i + 1] == 0 or lit[i - w] == 0 or lit[i + w] == 0:
			depth[i] = 1
			front.append(i)
	for d in range(2, 16):
		var next := PackedInt32Array()
		for i in front:
			var x := i % w
			var y := i / w
			for q in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w if y > 0 else -1, i + w if y < h - 1 else -1]:
				if q < 0 or depth[q] != 0 or lit[q] == 0:
					continue
				depth[q] = d
				next.append(q)
		front = next
	for i in cells:
		var x := i % w
		var y := i / w
		var s := 0
		while s < 15 and y - s - 1 >= 0 and lit[i - (s + 1) * w] == 1:
			s += 1
		mask.set_pixel(x, y, Color(1.0, float(depth[i] if depth[i] > 0 else 15) / 15.0, float(s) / 15.0))
