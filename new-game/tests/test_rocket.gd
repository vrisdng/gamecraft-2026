extends SceneTree
## Rocket parts (12-09): wreckage replaces gold; every banked part builds the rocket in that base, a full rocket wins,
## and the number of parts (the win target) can be picked in the setup menu.

var failures := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	m.cargo_drops = false  # v3.5: tests the level as built (fixed crates, no lava bursts)
	m.lava_eruptions = false
	root.add_child.call_deferred(m)
	await process_frame
	await process_frame

	check(m.target_score == 5 and m.total_gold == 9, "default: 5 parts, 9 pieces per match")
	m.set_rocket_parts(3)
	check(m.target_score == 3 and m.total_gold == 5, "3 parts: 5 pieces per match")
	check(m.ui.target_score == 3 and m.ui.play_menu.target_score == 3, "the HUD and the menu follow the part count")

	m.start_match()
	await process_frame
	check(m.banks[0].parts_total == 3 and m.banks[0].parts_built == 0, "a new match starts with empty 3-part rockets")

	# Bank two parts for Blue: the rocket shows two built pieces, the match goes on.
	var blue = m.players[0]
	var won := [-1]
	m.match_over.connect(func(index: int) -> void: won[0] = index)
	for n in range(2):
		var loot = load("res://gameplay/loot.tscn").instantiate()
		m.resources.add_child(loot)
		blue.inventory.append(loot)
	blue.position = m.banks[0].area_rect().get_center()
	await physics_frame
	await process_frame
	check(m.scores[0] == 2 and m.playing, "two parts banked: score 2, still playing")
	check(m.banks[0].parts_built == 2, "the blue rocket shows 2 of 3 pieces")
	check(m.banks[1].parts_built == 0, "the orange rocket is untouched")

	# The third part finishes the rocket and wins.
	var last = load("res://gameplay/loot.tscn").instantiate()
	m.resources.add_child(last)
	blue.inventory.append(last)
	await physics_frame
	await process_frame
	check(won[0] == 0 and not m.playing, "the third part completes the rocket and Blue wins")
	check(m.banks[0].parts_built == 3, "the finished rocket shows all 3 pieces")
	check(m.ui.title.text.contains("rocket"), "the result says the rocket lifts off (\"%s\")" % m.ui.title.text)

	# Picking 5 in the menu and starting from setup gives a 5-part match.
	m.ui.play_menu.target_score = 5
	m._start_from_setup(false, m.arena.level_path, [1, 1], [false, false])
	await process_frame
	check(m.target_score == 5 and m.total_gold == 9 and m.banks[1].parts_total == 5, "starting from the menu with 5 parts")

	m.set_rocket_parts(7)
	m.start_match()
	for wave in range(6):
		for loot in m.resources.get_children():
			m._mark_moved(loot)
			m.resources.remove_child(loot)
			loot.queue_free()
		m._physics_process(1.0 / 60.0)
	check(m.issued == 13, "first-to-7 spawns exactly 13 parts across the opening and refills")

	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
