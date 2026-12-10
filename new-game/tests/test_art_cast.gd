extends SceneTree
## Space cast (12-10): every animation the skin asks for has a sheet for ZIP, PUFF and the robot, both teams,
## and landing a hit shows ZIP's and PUFF's cheer (the robot has none and keeps the follow-through pose).
const SpaceCast := preload("res://art/art_cast.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	var art = load("res://art/art_main.tscn").instantiate()
	root.add_child(art)
	for i in 6:
		await process_frame
	var skin = art.find_child("ArtSkin", true, false)
	check(skin != null, "the art skin is there")
	check(SpaceCast.on, "the space cast is on")
	check(SpaceCast.sheet("agile") == "zip" and SpaceCast.sheet("mid") == "puff" and SpaceCast.sheet("heavyA") == "robot", "agile/mid/heavy draw as zip/puff/robot")
	var anims := ["idle", "idle_long", "walk", "charge", "hold", "ready", "burst", "perfect", "recoil", "push", "impact", "hurt", "dizzy", "fall"]
	for kind in ["zip", "puff", "robot"]:
		var missing := []
		for team in ["blue", "orange"]:
			for a in anims:
				var s: Dictionary = skin._sheet("%s_%s_%s" % [kind, team, a])
				if s.is_empty() or s.w != 32 or s.h != 32:
					missing.append("%s_%s" % [team, a])
		check(missing.is_empty(), "%s has all %d sheets, 32x32 (missing: %s)" % [kind, anims.size() * 2, missing])
	for kind in ["zip", "puff"]:
		check(not skin._sheet("%s_blue_cheer" % kind).is_empty() and not skin._sheet("%s_orange_cheer" % kind).is_empty(), "%s has a cheer" % kind)
	check(skin._sheet("robot_blue_cheer").is_empty(), "the robot has no cheer (falls back to recoil)")
	SpaceCast.on = false
	check(SpaceCast.sheet("agile") == "agile", "switching the cast off brings the old sprites back")
	SpaceCast.on = true
	print("art cast test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
