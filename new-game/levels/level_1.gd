extends RefCounted

## Scene 1: "a house that gets blasted open". Built from the flow diagram in the design doc (12-08).
## Pure data, no code. The format is described in levels/README.md.
## 12-08: stretched onto the bigger field (rooms about 237 x 224 instead of 154 x 156). Openings and wall sizes unchanged.
## The map thread is redesigning this level; this is a stopgap so the bigger field can be played now.

const DATA := {
	"name": "Scene 1: the house",
	# Field and homes (banks). Optional: these are the defaults in gameplay/arena.gd.
	"floor": Rect2(32, 112, 1472, 672),
	"homes": [Rect2(32, 112, 144, 672), Rect2(1360, 112, 144, 672)],
	# Everything under "half" is placed twice: as written (blue side) and turned 180 degrees around "center".
	"symmetry": "turn",
	"center": Vector2(768, 448),
	# 5 x 3 bays between the homes. Pillars stand on every x node at the listed y node indexes.
	"grid": {
		"x": [176.0, 412.8, 649.6, 886.4, 1123.2, 1360.0],
		"y": [112.0, 336.0, 560.0, 784.0],
		"pillar": 24.0,
		"pillar_rows": [1, 2],
	},
	"half": {
		# [axis, line index, bay index (from 1), type]. "v" = wall on grid.x[line] in row bay; "h" = wall on grid.y[line] in column bay.
		# Types: brick, slit (thick wall with a slit), thick, door (steel with a 48 gap), gate (door that the switch opens and shuts), wide / none (no wall).
		"edges": [
			["v", 0, 1, "door"], ["v", 0, 2, "gate"], ["v", 0, 3, "wide"],
			["v", 1, 1, "door"], ["v", 1, 2, "wide"], ["v", 1, 3, "none"],
			["v", 2, 1, "slit"], ["v", 2, 2, "slit"], ["v", 2, 3, "wide"],
			["h", 1, 1, "brick"], ["h", 1, 2, "brick"], ["h", 1, 3, "wide"],
			["h", 2, 1, "brick"], ["h", 2, 2, "brick"],
		],
		# Free-standing pieces: {kind: steel | thick | brick | crate | gate, rects: [...]}. One entry = one wall (shares its hits).
		"walls": [
			{"kind": "steel", "rects": [Rect2(278.1, 424.0, 24, 48)]},  # screen wall in front of the middle gate
			{"kind": "crate", "rects": [Rect2(279.2, 201.4, 28, 28)]},
			{"kind": "crate", "rects": [Rect2(331.6, 264.6, 28, 28)]},
		],
		"barrels": [Vector2(606.1, 295.8)],
		"pits": [Rect2(356.8, 645.7, 112, 64)],
		# [area, direction]: walking along the direction is faster.
		"strips": [[Rect2(243.8, 594.8, 339.2, 28), Vector2(-1, 0)]],
		"labels": [
			[Vector2(294.4, 128), "ALLEY"], [Vector2(531.2, 128), "ALLEY"], [Vector2(351.8, 354.0), "FORECOURT"],
			[Vector2(531.2, 354.0), "HALL"], [Vector2(258.9, 772.0), "PLAZA"],
		],
	},
	# Placed once, not turned.
	"fixed": {
		"edges": [],
		"walls": [],
		"switch": Vector2(768, 448),
		"court": Rect2(661.6, 348.0, 212.8, 200.0),
		"spawn_zone": Rect2(674.6, 360.0, 186.8, 176.0),
		"labels": [[Vector2(768, 128), "NORTH HALL"], [Vector2(768, 772.0), "SOUTH HALL"]],
	},
}
