class_name LobangLevels
extends RefCounted

## Every playable map, in the order the title screen cycles through them (press M on the start screen).
## Add a new map by writing another level file in this folder and listing it here. See levels/README.md.
const LIST: Array[String] = [
	# Map thread's third map, "four corners" (12-08): grown out of back to back, vaults in the four corners, item crates.
	"res://levels/level_3_four_corners.gd",
	# Map thread's second map, "back to back" (12-08, the person asked for homes in the middle and gold at both ends).
	"res://levels/level_2_back_to_back.gd",
	# Map thread's wide redesign, version 3 (the person asked for it to be built, 12-08): corner doors, serving hatches, change slots.
	"res://levels/level_1_wide.gd",
	# The old 5 x 3 house stretched onto the bigger field (stopgap).
	"res://levels/level_1.gd",
]
