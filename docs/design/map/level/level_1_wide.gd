extends RefCounted

## Scene 1, wide-screen redesign, version 3: "a house that gets blasted open", 7 x 3 bays.
## Steel is only the skeleton (pillars, screen wall, stubs at the crossings, court north and south walls).
## About 64% of the wall length breaks: room partitions are brick again. Pure data, no code, no art. Format: levels/README.md.
## Generated from docs/design/map/tools/map2_layout.py; change the layout there, not here.

const DATA := {
	"name": "Scene 1: the house (wide)",
	"floor": Rect2(32, 112, 1472, 672),
	"homes": [Rect2(32, 112, 144, 672), Rect2(1360, 112, 144, 672)],
	"symmetry": "turn",
	"center": Vector2(768, 448),
	"grid": {
		"x": [176.0, 336.0, 496.0, 656.0, 880.0, 1040.0, 1200.0, 1360.0],
		"y": [112.0, 320.0, 576.0, 784.0],
		"pillar": 24.0,
		"pillar_rows": [1, 2],
	},
	"half": {
		"edges": [],
		"walls": [
			# Skeleton: home wall (doors 64), screen wall, stubs and fins, court south wall.
			{"kind": "steel", "rects": [
				Rect2(164, 112, 24, 66),
				Rect2(164, 242, 24, 66),
				Rect2(164, 332, 24, 84),
				Rect2(164, 480, 24, 84),
				Rect2(244, 408, 24, 80),
				Rect2(324, 332, 24, 58),
				Rect2(484, 506, 24, 58),
				Rect2(324, 588, 24, 56),
				Rect2(484, 588, 24, 56),
				Rect2(508, 308, 48, 24),
				Rect2(412, 564, 72, 24),
				Rect2(572, 564, 72, 24),
				Rect2(716, 564, 152, 24),
			]},
			{"kind": "thick", "rects": [Rect2(644, 112, 24, 86), Rect2(644, 222, 24, 86)]},  # barrel room | north hall, slit 24
			{"kind": "thick", "rects": [Rect2(348, 308, 56, 24), Rect2(428, 308, 56, 24)]},  # small room | hall, slit 24
			{"kind": "thick", "rects": [Rect2(644, 404, 24, 44), Rect2(644, 472, 24, 44)]},  # court west wall, slit 24
			{"kind": "brick", "rects": [Rect2(328, 176, 16, 132)]},  # crate room | small room, doorway 64 at the north end
			{"kind": "brick", "rects": [Rect2(488, 112, 16, 132)]},  # small room | barrel room, doorway 64 at the south end
			{"kind": "brick", "rects": [Rect2(328, 390, 16, 103)]},  # middle lane: brick tip of the north fin
			{"kind": "brick", "rects": [Rect2(488, 403, 16, 103)]},  # middle lane: brick tip of the south fin
			{"kind": "brick", "rects": [Rect2(188, 312, 136, 16)]},  # crate room | forecourt
			{"kind": "brick", "rects": [Rect2(556, 312, 88, 16)]},  # barrel room | vestibule
			{"kind": "brick", "rects": [Rect2(188, 568, 136, 16)]},  # forecourt | plaza
			{"kind": "brick", "rects": [Rect2(508, 568, 64, 16)]},  # vestibule | plaza
			{"kind": "crate", "rects": [Rect2(232, 232, 28, 28)]},
			{"kind": "crate", "rects": [Rect2(268, 248, 28, 28)]},
		],
		"barrels": [Vector2(600, 262)],
		"pits": [Rect2(380, 724, 420, 60)],
		"strips": [[Rect2(360, 696, 440, 28), Vector2(-1, 0)]],
		# New pieces for version 3 (arena must know these keys; without the low wall the hatch is an open gap):
		# corner door: one 48 x 16 panel on a hinge pillar, always shuts exactly one of its two frames; a BANG swings it.
		"corner_doors": [{"hinge": Vector2(656, 576), "frames": [Rect2(648, 516, 16, 48), Rect2(668, 568, 48, 16)], "start": 0}],
		# serving hatch (low wall): people cannot pass, gold and shockwaves can.
		"low_walls": [Rect2(644, 332, 24, 72)],
		# change slots: mid-match, one slot and its turned twin get a random piece after a warning.
		"slots": [Vector2(416, 204), Vector2(416, 474), Vector2(432, 646)],
		"labels": [[Vector2(256, 136), "CRATE ROOM"], [Vector2(416, 290), "SMALL ROOM"], [Vector2(566, 136), "BARREL ROOM"], [Vector2(300, 548), "FORECOURT"], [Vector2(416, 540), "HALL"], [Vector2(592, 392), "VESTIBULE"], [Vector2(256, 668), "PLAZA"]],
	},
	"fixed": {
		"edges": [],
		"walls": [{"kind": "steel", "rects": [Rect2(744, 424, 48, 48)]}],  # block in the middle of the gold court
		"court": Rect2(668, 332, 200, 232),
		"spawn_zone": Rect2(692, 356, 152, 184),
		"slots": [Vector2(768, 236), Vector2(768, 660)],
		"labels": [[Vector2(832, 292), "NORTH HALL"], [Vector2(836, 748), "SOUTH HALL"]],
	},
}
