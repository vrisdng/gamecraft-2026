extends RefCounted
## Test-only level: both homes stacked in the middle, gold at the two ends, slanted walls of small squares.
const DATA := {
	"name": "Test: homes in the middle",
	"symmetry": "none",
	"floor": Rect2(32, 112, 1472, 672),
	"center": Vector2(768, 448),
	"homes": [Rect2(624, 360, 288, 76), Rect2(624, 460, 288, 76)],
	"grid": {"x": [], "y": [], "pillar": 0, "pillar_rows": []},
	"half": {},
	"fixed": {
		"walls": [
			{"kind": "brick", "rects": [Rect2(300, 200, 22, 22), Rect2(308, 208, 22, 22), Rect2(316, 216, 22, 22), Rect2(324, 224, 22, 22), Rect2(332, 232, 22, 22), Rect2(340, 240, 22, 22), Rect2(348, 248, 22, 22), Rect2(356, 256, 22, 22), Rect2(364, 264, 22, 22), Rect2(372, 272, 22, 22), Rect2(380, 280, 22, 22), Rect2(388, 288, 22, 22), Rect2(396, 296, 22, 22), Rect2(404, 304, 22, 22), Rect2(412, 312, 22, 22), Rect2(420, 320, 22, 22), Rect2(428, 328, 22, 22), Rect2(436, 336, 22, 22), Rect2(444, 344, 22, 22), Rect2(452, 352, 22, 22)]},
		],
		"spawn_zones": [Rect2(100, 400, 100, 100), Rect2(1336, 400, 100, 100)],
		"courts": [Rect2(80, 380, 140, 140), Rect2(1316, 380, 140, 140)],
		"slots": [Vector2(700, 400), Vector2(768, 700)],
	},
}
