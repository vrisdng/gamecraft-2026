extends RefCounted
## Tutorial wall tour (art/art_tutorial.gd step WALLS, user 12-11: "the training ground doesn't show what every wall
## does"). Glass and thick walls have their own steps; this lane has the rest, one station each, left to right in
## blue's lane (orange gets the turned twin): a steel post, a corner door, glass inside a low-wall pen, a barrel with
## glass beside it, and a change slot that grows a crate.
const DATA := {
	"name": "Training ground: walls",
	"floor": Rect2(152, 208, 1232, 480),
	"homes": [Rect2(168, 232, 104, 160), Rect2(1264, 504, 104, 160)],
	"symmetry": "turn",
	"center": Vector2(768, 448),
	"slot_first": 3.0,
	"slot_every": 5.0,
	"half": {
		"edges": [],
		"walls": [
			{"kind": "steel", "rects": [Rect2(352, 236, 24, 64)]},
			# Inside the pen: only a BANG gets there, over the low walls.
			{"kind": "brick", "rects": [Rect2(696, 240, 48, 24)]},
			# Beside the barrel: its BOOM shatters them.
			{"kind": "brick", "rects": [Rect2(944, 232, 16, 24)]},
			{"kind": "brick", "rects": [Rect2(944, 256, 16, 24)]},
		],
		"corner_doors": [{"hinge": Vector2(520, 290), "frames": [Rect2(512, 230, 16, 48), Rect2(532, 282, 48, 16)], "start": 0}],
		"barrels": [Vector2(890, 262)],
		"slots": [{"at": Vector2(1100, 266), "piece": "crate"}],
		"low_walls": [Rect2(152, 440, 616, 8), Rect2(652, 216, 8, 96), Rect2(780, 216, 8, 96), Rect2(652, 304, 136, 8)],
	},
	"fixed": {"edges": [], "walls": []},
}
