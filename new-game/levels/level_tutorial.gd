extends RefCounted
## Tutorial training ground (art/art_tutorial.gd, 12-11). Each player has a lane; blue on top, orange is the turned twin at the bottom.
## Left to right in blue's lane: home, the walk-to ring, a glass wall, a thick wall, the parts spot, a steel post, one lava pit.
const DATA := {
	"name": "Training ground",
	"floor": Rect2(152, 208, 1232, 480),
	"homes": [Rect2(168, 232, 104, 160), Rect2(1264, 504, 104, 160)],
	"symmetry": "turn",
	"center": Vector2(768, 448),
	"half": {
		"edges": [],
		"walls": [
			# Glass and thick walls in 24-high blocks: a BANG only breaks the blocks its strip reaches (user 12-11).
			{"kind": "brick", "rects": [Rect2(456, 216, 16, 24)]},
			{"kind": "brick", "rects": [Rect2(456, 240, 16, 24)]},
			{"kind": "brick", "rects": [Rect2(456, 264, 16, 24)]},
			{"kind": "brick", "rects": [Rect2(456, 288, 16, 24)]},
			{"kind": "brick", "rects": [Rect2(456, 312, 16, 24)]},
			{"kind": "brick", "rects": [Rect2(456, 336, 16, 24)]},
			{"kind": "brick", "rects": [Rect2(456, 360, 16, 24)]},
			{"kind": "brick", "rects": [Rect2(456, 384, 16, 24)]},
			{"kind": "brick", "rects": [Rect2(456, 408, 16, 24)]},
			{"kind": "thick", "rects": [Rect2(632, 216, 24, 24)]},
			{"kind": "thick", "rects": [Rect2(632, 240, 24, 24)]},
			{"kind": "thick", "rects": [Rect2(632, 264, 24, 24)]},
			{"kind": "thick", "rects": [Rect2(632, 288, 24, 24)]},
			{"kind": "thick", "rects": [Rect2(632, 312, 24, 24)]},
			{"kind": "thick", "rects": [Rect2(632, 336, 24, 24)]},
			{"kind": "thick", "rects": [Rect2(632, 360, 24, 24)]},
			{"kind": "thick", "rects": [Rect2(632, 384, 24, 24)]},
			{"kind": "thick", "rects": [Rect2(632, 408, 24, 24)]},
			{"kind": "steel", "rects": [Rect2(1064, 208, 24, 100)]},
		],
		"pits": [Rect2(1160, 340, 96, 56)],
		"low_walls": [Rect2(152, 440, 616, 8)],
	},
	"fixed": {"edges": [], "walls": []},
}
