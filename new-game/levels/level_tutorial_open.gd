extends RefCounted
## Tutorial training ground, open version (steps 6-8: the divider and the glass and thick walls are gone).
## Left to right in blue's lane: home, the steel post, one lava pit. Orange's lane is the turned twin.
const DATA := {
	"name": "Training ground open",
	"floor": Rect2(152, 208, 1232, 480),
	"homes": [Rect2(168, 232, 104, 160), Rect2(1264, 504, 104, 160)],
	"symmetry": "turn",
	"center": Vector2(768, 448),
	"half": {
		"edges": [],
		"walls": [
			{"kind": "steel", "rects": [Rect2(1064, 208, 24, 100)]},
		],
		"pits": [Rect2(1160, 340, 96, 56)],
	},
	"fixed": {"edges": [], "walls": []},
}
