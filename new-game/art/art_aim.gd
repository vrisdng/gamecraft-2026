## The BANG aim strip's pixels for the art build (12-11, the user picked the dither strip with warning-stripe edge bands
## from the pixel mockups, and asked for the edge bands to read clearly). Solid pixels only, no see-through colour:
## each charge tier has a four-tone ramp (E dark, D, M, L light). The strip is an ordered dither that thickens and
## brightens towards the front, with a checker halo outside, a mid rim inside, a solid arrowhead and a light running up
## it. The edge bands (gameplay edge_margin each side, once an edge hit would start a struggle) are warning stripes
## rolling forward with a light outer edge, an ink line between band and strip and an ink outline on the floor side.
## A canvas shader does it per art pixel, so the strip costs one rect per player instead of thousands of 1-px rects;
## every pixel test is at the pixel's centre, in the strip's own frame (u along the aim, v across it).
## (preloaded as Aim by art_skin.gd; no class_name, like art_lava.gd.)

const SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform vec2 o;
uniform vec2 d = vec2(1.0, 0.0);
uniform float body;
uniform float len;
uniform float hw;
uniform float cut;
uniform float tipl;
uniform float head;
uniform float start;
uniform float run;
uniform float em;
uniform float roll;
uniform float stripe = 6.0;
uniform float stripe_on = 3.0;
uniform vec4 c_e;
uniform vec4 c_d;
uniform vec4 c_m;
uniform vec4 c_l;
uniform vec4 ink;
const float BAYER[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};
varying vec2 art;

void vertex() {
	art = VERTEX;
}

vec2 frame_of(vec2 p) {
	vec2 r = p - o;
	return vec2(dot(r, d), dot(r, vec2(d.y, -d.x)));
}

bool in_strip(vec2 p) {
	vec2 w = frame_of(p);
	float v = abs(w.y);
	return w.x >= 0.0 && w.x <= len && v <= hw && w.x + v <= len + hw - cut;
}

bool in_arrow(vec2 p) {
	vec2 w = frame_of(p);
	return w.x >= len - 1.0 && w.x <= tipl && abs(w.y) <= head * (tipl - w.x) / max(tipl - len + 1.0, 0.001);
}

bool in_both(vec2 p) {
	return in_strip(p) || in_arrow(p);
}

bool in_band(vec2 p) {
	vec2 w = frame_of(p);
	float v = abs(w.y);
	return em > 0.0 && w.x >= body && w.x <= len - cut && v > hw && v <= hw + em;
}

void fragment() {
	vec2 q = floor(art);
	vec2 p = q + 0.5;
	vec2 w = frame_of(p);
	float u = w.x;
	float av = abs(w.y);
	vec2 ex = vec2(1.0, 0.0);
	vec2 ey = vec2(0.0, 1.0);
	bool strip = in_strip(p);
	vec4 c = vec4(0.0);
	if (in_band(p)) {
		float s = av - hw;
		if (s >= em - 1.0) {
			c = c_l;
		} else if (s >= 1.0) {
			c = mod(floor(u - s - roll), stripe) < stripe_on ? c_m : c_e;
		} else {
			c = ink;
		}
	} else if (em > 0.0 && !strip && av > hw + 1.0 && (in_band(p + ex) || in_band(p - ex) || in_band(p + ey) || in_band(p - ey))) {
		c = ink;
	} else if (strip && u > start && !(in_strip(p + ex) && in_strip(p - ex) && in_strip(p + ey) && in_strip(p - ey))) {
		c = c_m;
	} else if (!strip && !in_arrow(p)) {
		if (u > start && mod(q.x + q.y, 2.0) < 0.5 && (in_both(p + ex) || in_both(p - ex) || in_both(p + ey) || in_both(p - ey))) {
			c = c_d;
		}
	} else if (u >= start) {
		float t = clamp(u / max(len, 1.0), 0.0, 1.0);
		float b = BAYER[int(mod(q.y, 4.0)) * 4 + int(mod(q.x, 4.0))] / 16.0;
		if (in_arrow(p)) {
			c = b < 0.75 ? c_l : c_m;
		} else if (b < max(0.0, t - 0.7) * 0.4 + (abs(u - run) < 3.0 ? 0.4 : 0.0)) {
			c = c_l;
		} else if (b < 0.06 + 0.25 * t) {
			c = t > 0.6 ? c_m : c_d;
		}
	}
	if (c.a < 0.5) {
		discard;
	}
	COLOR = c;
}
"""

const INK := Color("#120c1c")
## The edge bands' warning stripes: period and lit part (art px), and how fast they roll forward (art px/s).
const STRIPE := 6.0
const STRIPE_ON := 3.0
const STRIPE_SPEED := 18.0


static func make_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("ink", INK)
	mat.set_shader_parameter("stripe", STRIPE)
	mat.set_shader_parameter("stripe_on", STRIPE_ON)
	return mat


## Hands one player's strip (art_skin._aim_params) to its material.
static func apply(mat: ShaderMaterial, a: Dictionary) -> void:
	for key in ["o", "d", "body", "hw", "cut", "tipl", "head", "start", "run", "em", "roll"]:
		mat.set_shader_parameter(key, a[key])
	mat.set_shader_parameter("len", a.length)
	var names := ["c_e", "c_d", "c_m", "c_l"]
	for k in 4:
		mat.set_shader_parameter(names[k], a.ramp[k])
