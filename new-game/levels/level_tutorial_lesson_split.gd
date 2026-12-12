extends RefCounted
## Tutorial lessons, practice half (user 12-11: after the demo each player practises alone, "split screen" with a
## training dummy each). The lessons room with a low wall across the middle: blue's lane on top, orange's below.
const DATA := {
	"name": "Training ground practice",
	"floor": Rect2(152, 208, 1232, 480),
	"homes": [Rect2(168, 232, 104, 160), Rect2(1264, 504, 104, 160)],
	"symmetry": "turn",
	"center": Vector2(768, 448),
	"half": {
		"edges": [],
		"walls": [],
		"pits": [],
		"low_walls": [Rect2(152, 444, 616, 8)],
	},
	"fixed": {"edges": [], "walls": []},
}
