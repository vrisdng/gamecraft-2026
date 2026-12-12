extends RefCounted
## Mockup floor for aim art (prototype branch only): open alien ground, one lava pit, one steel wall.
const DATA := {
	"name": "Cheat mockup",
	"floor": Rect2(32, 112, 1472, 672),
	"homes": [Rect2(32, 112, 120, 160), Rect2(1384, 624, 120, 160)],
	"symmetry": "turn",
	"center": Vector2(768, 448),
	"half": {
		"edges": [],
		"walls": [],
		"pits": [],
	},
	"fixed": {"edges": [], "walls": []},
}
