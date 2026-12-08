class_name LobangCharacters
extends RefCounted

## Graybox numbers for the three characters (design doc, 12-08). All of them are starting points for playtests.
## knock_distance scales how far a full BANG throws you; wall_layers is how many layers of a thick wall one hit removes.
## wall_layers 0 also means brick walls do not break (crates still do). rams: the lunge smashes through brick walls and crates
## and shoves the other player. hit_force scales how hard your BANG throws the opponent; hit_reward scales how long your
## speed boost lasts after a hit (user 12-08: the big one gets more out of a hit; knocked-off gold now scatters, it no
## longer flies to the attacker).
## light_hit_drop: how many gold pieces a tap or medium BANG knocks loose (0 = all). Full and PERFECT always knock all loose.
## Heavy slowed 12-08 (user: still too fast): empty 185 -> 170, carrying 124 -> 110, so with 1, 2 or 3 pieces it is now
## a little slower than Balanced (110 / 99 / 89 against 142 / 114 / 91).

enum Kind { AGILE, BALANCED, HEAVY }

const ORDER: Array[int] = [Kind.AGILE, Kind.BALANCED, Kind.HEAVY]

const DATA := {
	Kind.AGILE: {
		"name": "AGILE", "radius": 9.0, "move_speed": 235.0, "carry_speed": 142.0, "carry_factor": 0.7,
		"knock_distance": 1.3, "wall_layers": 0, "rams": false, "hit_force": 1.0, "hit_reward": 1.0,
		"blurb": "Fits through slits. Fast, fragile, can't break any wall.",
	},
	Kind.BALANCED: {
		"name": "BALANCED", "radius": 14.0, "move_speed": 215.0, "carry_speed": 142.0, "carry_factor": 0.8,
		"knock_distance": 1.0, "wall_layers": 1, "rams": false, "hit_force": 1.0, "hit_reward": 1.0,
		"blurb": "No slits. Breaks brick, one layer of a thick wall per hit.",
	},
	Kind.HEAVY: {
		"name": "HEAVY", "radius": 19.0, "move_speed": 170.0, "carry_speed": 110.0, "carry_factor": 0.9,
		"knock_distance": 0.7, "wall_layers": 3, "rams": true, "hit_force": 1.4, "hit_reward": 1.5, "light_hit_drop": 1,
		"blurb": "Slow, carries well, hits hardest. Breaks a thick wall in one hit, lunges through brick and people.",
	},
}


static func next_kind(kind: int, step: int) -> int:
	var index := ORDER.find(kind)
	return ORDER[posmod(index + step, ORDER.size())]
