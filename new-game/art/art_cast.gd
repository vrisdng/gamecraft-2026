## (preloaded as SpaceCast by art_skin.gd and art_ui.gd; no class_name, so a stale class cache can't break it)
## Which sprite sheets draw the three body types.
## 12-10 (user: "in-game animations for the space characters"): the space cast. Agile = small alien ZIP and mid = astronaut PUFF
## (art/pixel/space_cast.py), heavy = robot BOLT (space comic thread's robot2 design).
## v3.3 (user 12-10: "heavy character now is facing the screen while other characters are facing the side", then, after
## a full side view: "I still prefer the earlier robot, turn it slightly"): the robot is the comic thread's front view
## turned a little to the right (art/pixel/robot_turn.py over robot_anim.py), so the game can mirror it like ZIP and PUFF.
## Turn `on` off to get the old round characters back.

static var on := true
const NAMES := {"agile": "zip", "mid": "puff", "heavyA": "robot"}
## Shadow half-width (art px) under each sheet's sprite.
const SHADOWS := {"agile": 5.0, "mid": 7.0, "heavyA": 10.0, "zip": 5.0, "puff": 7.0, "robot": 13.0}


## The sheet prefix for a body type ("agile", "mid", "heavyA").
static func sheet(kind: String) -> String:
	return NAMES.get(kind, kind) if on else kind


static func shadow(kind: String) -> float:
	return SHADOWS.get(sheet(kind), 7.0)
