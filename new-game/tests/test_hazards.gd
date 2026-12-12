extends SceneTree
## The restless planet (user 12-10): lava pits erupt and throw lava blobs onto the floor; cargo pods fall from orbit
## instead of the fixed item crates and break for an item.

var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func give(m, p, n: int) -> void:
	for i in n:
		var loot = load("res://gameplay/loot.tscn").instantiate()
		loot.position = p.position
		loot.origin = p.position
		loot.reveal_left = 0.0
		loot.refill_triggered = true
		loot.carrier = p
		loot.hide()
		m.resources.add_child(loot)
		p.inventory.append(loot)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func crates(m) -> Array:
	return m.arena.walls.filter(func(w) -> bool: return w.kind == LobangWall.Kind.CRATE and w.alive)


func park(m) -> void:
	# Players out of the way, in their homes (homes are safe from both).
	for i in 2:
		m.players[i].reset_at(m.arena.homes[i].get_center())
		m.players[i].knockback = Vector2.ZERO
		m.players[i].stun_left = 0.0


func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.arena.level_path = "res://levels/level_3_four_corners.gd"
	m.arena.build()
	m._on_level_built()
	var fixed_crates: int = crates(m).size()
	m.start_match()
	var hz: LobangHazards = m.hazards
	for p in m.players:
		p.is_bot = true
		p.bot_move = Vector2.ZERO
	park(m)

	# 1. Cargo pods replace the fixed crates.
	check(fixed_crates > 0 and crates(m).is_empty(), "the level's %d fixed crates are gone" % fixed_crates)
	var crate_slots: int = m.arena.slot_pairs.filter(func(p) -> bool: return p.get("only", "") == "crate").size()
	check(crate_slots == 0, "and slots that only grow crates are off")
	await frames(int(hz.cargo_first * 60.0) + 2)
	check(hz.falling.size() == hz.cargo_opening, "the opening drop: %d pods on their way" % hz.falling.size())
	var spots_ok := true
	for f in hz.falling:
		var c: Vector2 = (f.rect as Rect2).get_center()
		if m.arena.pit_at(c) or not m.arena.floor_rect.has_point(c) or m.arena.homes[0].has_point(c) or m.arena.homes[1].has_point(c):
			spots_ok = false
	check(spots_ok, "they fall on open floor (not homes, pits or walls)")
	await frames(int(hz.cargo_fall * 60.0) + 2)
	check(hz.falling.is_empty() and crates(m).size() == hz.cargo_opening and hz.pods.size() == hz.cargo_opening,
		"%d s later they're on the floor as crates" % hz.cargo_fall)
	# Clear them away and drop no more: they land at random and can sit right where the checks below stand someone.
	for w: LobangWall in hz.pods:
		m.arena.walls.erase(w)
		m.arena.remove_child(w)
		w.queue_free()
	hz.pods.clear()
	hz._next_cargo = 1e9

	# 2. A pod landing on someone throws them clear, stuns them and knocks their parts loose.
	var p1: LobangPlayer = m.players[0]
	var spot := Rect2(m.arena.floor_rect.get_center() + Vector2(-330, 30) - hz.cargo_size * 0.5, hz.cargo_size)
	p1.reset_at(spot.get_center() + Vector2(4, 0))
	give(m, p1, 2)
	hz._land_cargo(spot)
	check(not spot.grow(p1.body_radius).has_point(p1.position) and p1.stun_left >= hz.cargo_stun - 0.01 and p1.inventory.is_empty()
		and p1.knockback.length() > 100.0, "a pod on someone: thrown clear, stunned, parts loose")
	# Smash it: an item comes out.
	for c in m.items.get_children():
		m.items.remove_child(c)
		c.free()
	p1.stun_left = 0.0
	p1.knockback = Vector2.ZERO
	p1.reset_at(spot.get_center() - Vector2(60, 0))
	p1.facing = Vector2.RIGHT
	m._fire({"player": p1, "point": p1.position, "power": 1.0, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0})
	check(m.items.get_child_count() == 1, "a smashed pod drops an item")
	park(m)

	# 3. Pits rumble, then erupt: lava blobs fly out to open floor and splash. User 12-11: not just one vent; two pits
	# go, one in each half of the map, the second a moment after the first.
	var thrown := [0]
	hz.lava_thrown.connect(func(_from: Vector2) -> void: thrown[0] += 1)
	var landed := [0]
	hz.lava_landed.connect(func(_at: Vector2) -> void: landed[0] += 1)
	# Where every throw comes from, from the very first one, to tell which pit threw it.
	var froms: Array[Vector2] = []
	hz.lava_thrown.connect(func(from: Vector2) -> void: froms.append(from))
	hz.clock = 0.0
	hz._next_erupt = 0.0
	hz.blob_count = Vector2i(6, 6)
	await frames(2)
	var vents: Array = hz.rumbles.map(func(r: Dictionary) -> Rect2: return r.pit)
	var halves_ok: bool = vents.size() == 2 and ((vents[0] as Rect2).get_center().x < m.arena.center.x) != ((vents[1] as Rect2).get_center().x < m.arena.center.x)
	check(hz.rumbles.size() == 2 and halves_ok and hz.rumbles[1].left > hz.rumbles[0].left + hz.vent_delay.x - 0.05,
		"two pits start to rumble, one in each half of the map, the second %.1f s later" % (hz.rumbles[1].left - hz.rumbles[0].left))
	var thrown_from := func(k: int) -> int:
		return froms.filter(func(f: Vector2) -> bool: return (vents[k] as Rect2).grow(1.0).has_point(f)).size()
	await frames(int((hz.rumble_time + hz.vent_delay.y) * 60.0) + 2)
	# Each pit throws its first blob the moment it erupts (blobs from the first may already have landed, so count
	# throws, not blobs in the air).
	check(hz.rumbles.is_empty() and hz.eruptions.size() == 2 and thrown_from.call(0) >= 1 and thrown_from.call(1) >= 1,
		"then both erupt: lava flies out of each")
	# It keeps erupting for erupt_time, throwing the rest one after another.
	var targets_ok := true
	var most := 0
	for i in int(hz.erupt_time * 60.0) + 4:
		await physics_frame
		for b in hz.blobs:
			if m.arena.pit_at(b.to) or not m.arena.floor_rect.has_point(b.to):
				targets_ok = false
		most = maxi(most, hz.blobs.size())
	var erupted_ok: bool = hz.eruptions.is_empty() and thrown[0] >= 8
	check(thrown_from.call(0) >= 3 and thrown_from.call(1) >= 3, "lava comes out of both pits, again and again (%d and %d throws)" % [thrown_from.call(0), thrown_from.call(1)])
	check(targets_ok, "every blob lands on the floor, not in a pit")
	await frames(int(hz.blob_flight * 1.2 * 60.0) + 4)
	# A throw can be a cluster of 2-3 (12-11), so compare with the blobs, not the throws.
	check(erupted_ok and most < landed[0], "it erupts for %.0f s, %d throws one after another (at most %d of %d blobs in the air at once)" % [hz.erupt_time, thrown[0], most, landed[0]])
	# A throw is one blob or (12-11) a cluster of 2-3 small ones, so at least one splash each.
	check(hz.blobs.is_empty() and hz.splats.size() == landed[0] and landed[0] >= thrown[0],
		"they land and leave %d splashes from %d throws" % [hz.splats.size(), thrown[0]])
	await frames(int(hz.splat_life * 60.0) + 4)
	check(hz.splats.is_empty(), "the splashes cool off after %.1f s" % hz.splat_life)
	# No more eruptions from here on: the next one (erupt_every after the first) would rain on the checks below.
	hz._next_erupt = 1e9
	hz.rumbles.clear()
	hz.eruptions.clear()
	hz.blobs.clear()

	# 3b. User 12-11 ("the lava is not spread out, too even"): landings near, mid and deep into the map, in sizes,
	# some in clusters, each stretched along its flight. 300 throws from one pit group, seeded.
	seed(1211)
	var group: Rect2 = m.arena._pit_groups[0]
	var past: Array[float] = []
	var radii: Array[float] = []
	var clusters := 0
	var open_ok := true
	for i in 300:
		hz.blobs.clear()
		hz._throw_blob(group)
		if hz.blobs.size() > 1:
			clusters += 1
		for b in hz.blobs:
			var from: Vector2 = b.from
			var to: Vector2 = b.to
			past.append(from.distance_to(to) - hz._edge_distance(group, from, from.direction_to(to)))
			radii.append(float(b.r))
			if not hz._open_for_lava(to):
				open_ok = false
	hz.blobs.clear()
	var near := past.filter(func(d: float) -> bool: return d < 90.0).size()
	var deep := past.filter(func(d: float) -> bool: return d > 220.0).size()
	check(near > past.size() / 8 and deep > past.size() / 10 and past.max() > 300.0,
		"landings spread: %d near (< 90 px past the edge), %d deep (> 220), furthest %.0f" % [near, deep, past.max()])
	check(open_ok, "and all on open floor")
	var small := radii.filter(func(r: float) -> bool: return r < hz.blob_radius * 0.9).size()
	var big := radii.filter(func(r: float) -> bool: return r > hz.blob_radius * 1.15).size()
	check(radii.min() >= hz.blob_radius * 0.5 - 0.01 and radii.max() <= hz.blob_radius * hz.blob_size.y + 0.01 and small > big and big > 0,
		"sizes %.0f-%.0f px, small ones (%d) more than big (%d)" % [radii.min(), radii.max(), small, big])
	check(clusters > 50 and clusters < 130, "%d of 300 throws spray a cluster of small blobs" % clusters)
	hz.splats.clear()
	var lc: Vector2 = m.arena.floor_rect.get_center() + Vector2(-330, 120)
	hz._land_lava(lc, 20.0, lc + Vector2(-100, 0))
	var sp: Dictionary = hz.splats[0]
	check(is_equal_approx(sp.r, 20.0) and absf(sp.angle) < 0.01 and sp.stretch >= hz.splat_stretch.x and sp.stretch <= hz.splat_stretch.y,
		"a splash keeps its size and is stretched (x%.2f) along its flight" % sp.stretch)
	sp.stretch = 1.4
	check(hz.in_splat(sp, lc + Vector2(26, 0)) and not hz.in_splat(sp, lc + Vector2(0, 14)) and hz.in_splat(sp, lc + Vector2(0, 11)),
		"its hot area is that stretched ellipse")
	hz.lava_scatter = false
	radii.clear()
	for i in 40:
		hz.blobs.clear()
		hz._throw_blob(group)
		for b in hz.blobs:
			radii.append(float(b.r))
	check(radii.size() == 40 and radii.min() == hz.blob_radius and radii.max() == hz.blob_radius, "lava_scatter = false: the old one-size ring")
	hz.lava_scatter = true
	hz.blobs.clear()
	hz.splats.clear()
	park(m)

	# 4. A blob on someone: knocked away, stunned a moment, one part burnt off.
	var at: Vector2 = m.arena.floor_rect.get_center() + Vector2(-330, 120)
	p1.reset_at(at + Vector2(10, 0))
	give(m, p1, 3)
	hz._land_lava(at)
	check(p1.stun_left >= hz.blob_stun - 0.01 and p1.inventory.size() == 2 and p1.knockback.x > 100.0, "lava on someone: knocked away, stunned, one part off")
	park(m)

	# 4b. Hot lava on the floor slows you down (user 12-11); once it has cooled it doesn't. (No pod may land on them.)
	hz.splats.clear()
	hz.falling.clear()
	hz._next_cargo = 1e9
	var lp: Vector2 = m.arena.floor_rect.get_center() + Vector2(-330, 120)
	p1.reset_at(lp)
	hz.splats.append({"at": lp, "age": 0.0, "life": hz.splat_life, "seed": 1})
	await frames(2)
	check(is_equal_approx(p1.floor_slow, hz.lava_slow), "standing in hot lava slows you (speed x%.2f)" % p1.floor_slow)
	hz.splats[0].age = hz.lava_hot + 0.1
	await frames(2)
	check(is_equal_approx(p1.floor_slow, 1.0), "after %.0f s it has cooled and doesn't" % hz.lava_hot)
	hz.splats.clear()
	park(m)

	# 5. The struggle holds the world: blobs hang in the air.
	hz.blobs.clear()
	hz.blobs.append({"from": at, "to": at + Vector2(100, 0), "t": 0.0, "total": 1.0, "height": 80.0})
	m.struggle = {"attacker": m.players[0], "victim": m.players[1], "t": -99.0, "tug": 0.0, "presses": [0, 0], "bot_rate": [0.0, 0.0], "bot_acc": [0.0, 0.0], "clash": false}
	await frames(30)
	check(is_zero_approx(hz.blobs[0].t), "nothing falls during a struggle")
	m.struggle = {}

	# 6. Both off: the fixed crates stay and nothing falls.
	m.lava_eruptions = false
	m.cargo_drops = false
	m.start_match()
	park(m)
	await frames(int(maxf(hz.cargo_first, hz.erupt_first) * 60.0) + 10)
	check(crates(m).size() == fixed_crates and hz.falling.is_empty() and hz.rumbles.is_empty() and hz.blobs.is_empty(),
		"switched off: fixed crates back, no pods, no eruptions")
	print("hazards test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
