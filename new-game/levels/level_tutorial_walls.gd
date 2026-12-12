extends RefCounted
## Tutorial lesson 4, walls (art/art_tutorial.gd step WALLS, user 12-11: show what every wall does, and how each
## character takes them on). One station each, left to right along the top of blue's lane (orange gets the turned
## twin), all hit from the walkway below: glass, a thick wall, a steel post, a corner door, glass inside a low-wall pen,
## a barrel with glass beside it, and an airdrop spot (user 12-11: a crate doesn't appear from nothing, it's dropped
## from orbit; the tutorial drops one there, art/art_tutorial.gd).
const DATA := {
	"name": "Training ground: walls",
	"floor": Rect2(152, 208, 1232, 480),
	"homes": [Rect2(168, 232, 104, 160), Rect2(1264, 504, 104, 160)],
	"symmetry": "turn",
	"center": Vector2(768, 448),
	"half": {
		"edges": [],
		"walls": [
			# Glass in 24 blocks: a BANG breaks the blocks its strip reaches.
			{"kind": "brick", "rects": [Rect2(300, 240, 24, 24)]},
			{"kind": "brick", "rects": [Rect2(324, 240, 24, 24)]},
			{"kind": "brick", "rects": [Rect2(348, 240, 24, 24)]},
			{"kind": "thick", "rects": [Rect2(452, 240, 24, 24)]},
			{"kind": "thick", "rects": [Rect2(476, 240, 24, 24)]},
			{"kind": "steel", "rects": [Rect2(588, 228, 24, 56)]},
			# Inside the pen: only a BANG gets there, over the low walls.
			{"kind": "brick", "rects": [Rect2(896, 240, 48, 24)]},
			# Beside the barrel: its BOOM shatters them.
			{"kind": "brick", "rects": [Rect2(1150, 232, 16, 24)]},
			{"kind": "brick", "rects": [Rect2(1150, 256, 16, 24)]},
		],
		"corner_doors": [{"hinge": Vector2(720, 290), "frames": [Rect2(712, 230, 16, 48), Rect2(732, 282, 48, 16)], "start": 0}],
		"barrels": [Vector2(1096, 262)],
		"low_walls": [Rect2(152, 440, 616, 8), Rect2(852, 216, 8, 96), Rect2(980, 216, 8, 96), Rect2(852, 304, 136, 8)],
	},
	"fixed": {"edges": [], "walls": []},
}
