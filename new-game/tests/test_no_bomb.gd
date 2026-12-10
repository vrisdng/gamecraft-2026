extends SceneTree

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
	m.arena.level_path = "res://levels/level_1.gd"
	m.arena.build()
	m._on_level_built()
	m.start_match()
	var dt := 1.0 / 60.0
	# Spawn every piece of the match and check none can become a bomb.
	var spawned := 0
	while m.issued < m.total_gold and spawned < 20:
		m._spawn_gold()
		spawned += 1
		for loot in m.resources.get_children():
			if loot.position.y < 1000.0:
				loot.origin = loot.position
				loot.position = Vector2(0, 2000)
	var all_loot: Array = m.resources.get_children()
	check(m.issued == m.total_gold, "all %d gold pieces spawned" % m.total_gold)
	var has_fuse := false
	for loot in all_loot:
		if loot.get("fuse") != null or loot.get("surprise") != null:
			has_fuse = true
	check(not has_fuse, "no gold piece carries a fuse or bomb flag")
	# Carry the 4th and 7th pieces (the old bomb slots) for 5 s: nothing explodes, gold stays carried.
	var p = m.players[0]
	for idx in [3, 6]:
		var loot = all_loot[idx]
		loot.position = loot.origin
		loot.reveal_left = 0.0
		p.position = loot.position
		p.inventory.clear()
		var booms_before: int = m.effects.get_child_count()
		for i in range(2):
			m._physics_process(dt)
		var picked: bool = p.inventory.has(loot)
		for i in range(300):
			m._physics_process(dt)
			p.position = Vector2(768, 448)
		var booms := 0
		for e in m.effects.get_children():
			if e.get("caption") == "BOOM!":
				booms += 1
		check(picked and p.inventory.has(loot), "piece %d picked up and still carried after 5 s" % (idx + 1))
		check(booms == 0, "piece %d never explodes (BOOM effects: %d)" % [idx + 1, booms])
	print("FAILURES: ", failures)
	quit(failures)
