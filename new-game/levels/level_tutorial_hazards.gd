extends RefCounted
## Tutorial lesson on the planet's hazards (art/art_tutorial.gd step HAZARDS, user 12-12: "the tutorial doesn't
## explain lava, eruptions or conveyor belts"). Blue's lane on top, orange's the turned twin, a low wall between.
## Left to right in blue's lane: home, a lava pit, a conveyor belt running toward home, the spot where the part lies.
const DATA := {
	"name": "Training ground: hazards",
	"floor": Rect2(152, 208, 1232, 480),
	"homes": [Rect2(168, 232, 104, 160), Rect2(1264, 504, 104, 160)],
	"symmetry": "turn",
	"center": Vector2(768, 448),
	"half": {
		"edges": [],
		"walls": [],
		"pits": [Rect2(560, 296, 96, 56)],
		"strips": [[Rect2(820, 372, 360, 40), Vector2(-1, 0), "belt"]],
		"low_walls": [Rect2(152, 444, 616, 8)],
	},
	"fixed": {"edges": [], "walls": []},
}
