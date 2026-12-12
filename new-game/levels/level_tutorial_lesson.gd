extends RefCounted
## Tutorial lessons ground (user 12-11: "put the two players together, no wall in the middle"). One open room: the
## two homes in opposite corners and nothing else, so a demo has room to play out and both practise side by side.
const DATA := {
	"name": "Training ground lessons",
	"floor": Rect2(152, 208, 1232, 480),
	"homes": [Rect2(168, 232, 104, 160), Rect2(1264, 504, 104, 160)],
	"symmetry": "turn",
	"center": Vector2(768, 448),
	"half": {
		"edges": [],
		"walls": [],
		"pits": [],
	},
	"fixed": {"edges": [], "walls": []},
}
