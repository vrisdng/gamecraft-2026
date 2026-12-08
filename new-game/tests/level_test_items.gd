extends RefCounted
## Test-only level: open floor, two crates, change slots that name their piece (and one that doesn't).
const DATA := {
	"name": "Test: items",
	"symmetry": "turn",
	"floor": Rect2(32, 112, 1472, 672),
	"center": Vector2(768, 448),
	"grid": {"x": [], "y": [], "pillar": 0, "pillar_rows": []},
	"half": {
		"walls": [{"kind": "crate", "rects": [Rect2(400, 300, 28, 28)]}],
		"slots": [{"at": Vector2(500, 600), "piece": "crate"}, Vector2(600, 250)],
	},
	"fixed": {
		# Belt (carries loose gold), a plain speed strip, and a belt with a steel post across it.
		"strips": [[Rect2(300, 380, 400, 40), Vector2(1, 0), "belt"], [Rect2(300, 440, 400, 40), Vector2(1, 0)], [Rect2(300, 500, 400, 40), Vector2(1, 0), "belt"]],
		"walls": [{"kind": "steel", "rects": [Rect2(560, 500, 24, 40)]}],
		"spawn_zones": [Rect2(250, 150, 80, 80), Rect2(1206, 150, 80, 80), Rect2(1206, 666, 80, 80), Rect2(250, 666, 80, 80)],
		"slots": [Vector2(700, 160), {"at": Vector2(836, 736), "piece": "barrel"}, {"at": Vector2(768, 300), "piece": "nonsense"}],
	},
}
