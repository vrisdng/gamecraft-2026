extends Node
## Tutorial (user 12-11: "make a tutorial that teaches people how to play"; picked both an interactive training ground
## and a cheat sheet). Two players on one keyboard go through eight steps on levels/level_tutorial.gd. Each step
## names one thing to do; a player's chip ticks when they've done it, and when both have, the next step starts.
## TAB skips a step (for one person trying it alone). The last step is a short real match (3 rocket parts).
## Both play the balanced character (the agile one can't break glass). Step 5 has a training robot in each lane
## that carries a part around (user 12-11: "make a training robot").
## Lives under art_ui (ArtUI owns the screens); this node only runs while `active`.

const LEVEL := "res://levels/level_tutorial.gd"
const LEVEL_OPEN := "res://levels/level_tutorial_open.gd"
const CENTER := Vector2(768, 448)
const STEPS := [
	{"name": "WALK", "title": "WALK TO YOUR GLOWING SPOT", "task": "ON THE SPOT",
		"keys": [[["W", "A", "S", "D"], "BLUE"], [["↑", "←", "↓", "→"], "ORANGE"]]},
	{"name": "TAP BANG", "title": "TAP BANG TO SMASH THE GLASS", "task": "GLASS",
		"keys": [[["E"], "BLUE"], [["ENTER"], "ORANGE"]], "note": "A QUICK TAP = A SHORT LUNGE"},
	{"name": "PERFECT", "title": "HOLD BANG. LET GO IN THE CYAN FLASH = PERFECT", "task": "PERFECT",
		"keys": [[["HOLD", "E"], "BLUE"], [["HOLD", "ENTER"], "ORANGE"], [["R", "/", "BKSP"], "CANCEL"]], "note": "HOLD TOO LONG = IT BLOWS UP ON YOU"},
	{"name": "PARTS HOME", "title": "GRAB A PART AND CARRY IT HOME", "task": "HOME",
		"sub": "EVERY PART YOU BRING HOME BUILDS ONE PIECE OF YOUR ROCKET. CARRYING SLOWS YOU DOWN."},
	{"name": "STEAL", "title": "HIT THE BOT, GRAB THE PART IT DROPS, CARRY IT HOME", "task": "STOLEN",
		"sub": "A BANG KNOCKS ITS PART ONTO THE FLOOR. WALK OVER THE PART TO PICK IT UP. IN A MATCH, THIS IS HOW YOU STEAL."},
	{"name": "MASH", "title": "MASH YOUR BANG KEY! PULL THE BAR YOUR WAY", "task": "WIN THE MASH",
		"keys": [[["E"], "BLUE"], [["ENTER"], "ORANGE"]], "note": "HAPPENS WHEN CHARGED BANGS MEET HEAD-ON, OR ON THE EDGE"},
	{"name": "HAZARDS", "title": "DODGE THE SHADOWS. SMASH A POD FOR AN ITEM", "task": "ITEM",
		"sub": "RED RING = LAVA LANDS THERE. HOT LAVA SLOWS YOU. STEEL WALLS NEVER BREAK."},
	{"name": "MATCH", "title": "REAL MATCH! FIRST ROCKET UP WINS", "task": "",
		"sub": "3 PARTS BUILD A ROCKET. STEAL, DODGE, GET HOME."},
]
const CLEAR_TIME := 1.8
const FINISH_HOLD := 1.0

var ui: CanvasLayer
var m: Node2D
var active := false
var step := 0
var done := [false, false]
var progress := [0, 0]            ## per-step counters shown on the chips (thick wall layers, parts home)
var perfect := [false, false]
var clear_t := -1.0               ## > = 0: the STEP CLEAR! band is up, next step when it runs out
var finished := false             ## the final match is over: the TRAINING COMPLETE screen
var finish_t := 0.0
var step_t := 0.0
var pads: Array = []              ## [world position, team]
var arrows: Array = []            ## [world position, team or -1]
var labels: Array = []            ## [world position, text]
var bots: Array[Dictionary] = []  ## training robots (step 5)
var walls0 := [0, 0]              ## glass / thick blocks in each lane when the step began
var mash_wait := -1.0             ## step 6: >= 0 counts down to the scripted head-on clash
var erupt_wait := -1.0            ## step 7: >= 0 counts down to both pits erupting together
var _saved := {}
var _world: Node2D                ## draws pads and robots between the floor and the actors (art pixels)
var _robot := {}                  ## anim -> grey texture
var _part_icon: Texture2D


func setup(art_ui: CanvasLayer) -> void:
	ui = art_ui
	m = ui.m
	process_mode = Node.PROCESS_MODE_PAUSABLE
	m.gold_banked.connect(_on_banked)
	m.item_picked.connect(_on_item)
	if m.has_signal("struggle_ended"):
		m.struggle_ended.connect(_on_struggle_ended)
	for player in m.players:
		player.detonated.connect(_on_detonated)
	for anim in ["idle", "walk", "dizzy"]:
		var n := 2 if anim == "idle" else 4
		var path := "res://art/img/robot_blue_%s_32x32_%df.png" % [anim, n]
		if ResourceLoader.exists(path):
			_robot[anim] = [_grey(load(path)), n]
	if ResourceLoader.exists("res://art/ui/icon_part.png"):
		_part_icon = load("res://art/ui/icon_part.png")


## The blue robot sheet in training-dummy colours: steel greys, a hazard-yellow trim where it was blue.
static func _grey(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var l := c.r * 0.3 + c.g * 0.55 + c.b * 0.15
			var blue := c.b - maxf(c.r, c.g)
			if blue > 0.18 and c.b > 0.45:
				img.set_pixel(x, y, Color(0.98, 0.78, 0.22, c.a).darkened(clampf(0.6 - l, 0.0, 0.5)))
			else:
				img.set_pixel(x, y, Color(l * 0.95, l * 0.97, l * 1.02, c.a))
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- start / stop

func start() -> void:
	if not active:
		_saved = {"level": m.arena.level_path, "picks": m.picks.duplicate(), "target": m.target_score,
			"cargo": m.get("cargo_drops"), "lava": m.get("lava_eruptions"), "bots": ui._bot.duplicate()}
	active = true
	finished = false
	ui._bot.assign([false, false])
	m.picks[0] = LobangCharacters.Kind.BALANCED
	m.picks[1] = LobangCharacters.Kind.BALANCED
	_set_hazards(false)
	m.set_rocket_parts(5)
	m.select_level(LEVEL)
	ui._start_local()
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.queue_free()
	_attach_world()
	_begin(0)


## Back to how things were before the tutorial (the menu's map, fighters, rocket size, hazards).
func stop() -> void:
	if not active:
		return
	active = false
	bots.clear()
	pads.clear()
	arrows.clear()
	labels.clear()
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	_world = null
	m.picks.assign(_saved.picks)
	m._apply_picks()
	_set_hazards(true if _saved.cargo == null else _saved.cargo, true if _saved.lava == null else _saved.lava)
	m.set_rocket_parts(_saved.target)
	m.select_level(_saved.level)
	ui._bot.assign(_saved.bots)


func _set_hazards(cargo: bool, lava = null) -> void:
	if m.get("cargo_drops") != null:
		m.cargo_drops = cargo
		m.lava_eruptions = cargo if lava == null else lava


func _attach_world() -> void:
	var skin: Node2D = ui.skin
	if skin == null:
		return
	if _world == null or not is_instance_valid(_world):
		_world = Node2D.new()
		_world.name = "TutorialFloor"
		_world.scale = Vector2(2, 2)
		_world.draw.connect(_draw_world)
		skin.add_child(_world)
	var lava = skin.get("_lava_sprite")
	skin.move_child(_world, lava.get_index() + 1 if lava != null else 0)


static func turned(p: Vector2) -> Vector2:
	return CENTER * 2.0 - p


# ---------------------------------------------------------------- steps

func _begin(n: int) -> void:
	step = n
	step_t = 0.0
	clear_t = -1.0
	done = [false, false]
	progress = [0, 0]
	perfect = [false, false]
	pads.clear()
	arrows.clear()
	labels.clear()
	bots.clear()
	# No parts appear by themselves during practice (each step lays out its own).
	m.issued = m.total_gold
	match step:
		0:
			pads = [[Vector2(384, 300), 0], [turned(Vector2(384, 300)), 1]]
		1, 2:
			var kind := LobangWall.Kind.BRICK if step == 1 else LobangWall.Kind.THICK
			for i in 2:
				var blocks := _lane_walls(i, kind)
				walls0[i] = blocks.size()
				if not blocks.is_empty():
					var mid: LobangWall = blocks[blocks.size() / 2]
					arrows.append([Vector2(mid.center().x, players_y(i)), i])
		3:
			for i in 2:
				var at := Vector2(840, 300) if i == 0 else turned(Vector2(840, 300))
				_drop_part(at, Vector2.ZERO)
				arrows.append([at, i])
				labels.append([m.arena.homes[i].get_center(), "HOME"])
		4:
			for i in 2:
				var at := Vector2(820, 300) if i == 0 else turned(Vector2(820, 300))
				bots.append({"team": i, "pos": at, "home": at, "dir": 1.0 if i == 0 else -1.0, "vel": Vector2.ZERO,
					"stun": 0.0, "part": true, "regrow": 0.0, "hit_t": -9.0})
		5:
			_open_ground()
			_set_up_mash()
		6:
			_set_hazards(true)
			m.hazards.reset()
			m.hazards._next_cargo = 0.8
			m.hazards._next_erupt = 99.0
			erupt_wait = 4.0
		7:
			m.set_rocket_parts(3)
			ui._start_local()
			_attach_world()


func _open_ground() -> void:
	m.select_level(LEVEL_OPEN)
	for wall in m.arena.walls:
		if not wall.broken.is_connected(m._on_wall_broken):
			wall.broken.connect(m._on_wall_broken)
		ui._watch_wall(wall)
	for i in 2:
		var p: LobangPlayer = m.players[i]
		for loot in p.inventory:
			loot.queue_free()
		p.inventory.clear()
		p.reset_at(m.spawns[i])
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.queue_free()
	_attach_world()


func _lane_wall(team: int, kind: int) -> LobangWall:
	var all := _lane_walls(team, kind)
	return null if all.is_empty() else all[0]


## The blocks of one kind still standing in a lane, top to bottom.
func _lane_walls(team: int, kind: int) -> Array:
	var out := []
	for w: LobangWall in m.arena.walls:
		if w.kind == kind and w.alive and (w.center().y < CENTER.y) == (team == 0):
			out.append(w)
	out.sort_custom(func(a, b): return a.center().y < b.center().y)
	return out


## Where the player of `team` stands across their lane (the arrow over a wall sits on their line).
func players_y(team: int) -> float:
	var p: LobangPlayer = m.players[team]
	return clampf(p.position.y, 232.0, 416.0) if team == 0 else clampf(p.position.y, 480.0, 664.0)


## Step 6 (user 12-11): no need to set up a head-on clash themselves. Both stand face to face, a moment later their
## charged BANGs meet and the mash starts; it waits for the first key press, then runs its normal time. A win (either
## side) passes the step; a draw starts another mash.
func _set_up_mash() -> void:
	m.players[0].reset_at(Vector2(708, 448))
	m.players[1].reset_at(Vector2(828, 448))
	m.players[0].facing = Vector2.RIGHT
	m.players[1].facing = Vector2.LEFT
	for p: LobangPlayer in m.players:
		p.stun_left = 1.3
	mash_wait = 1.2


func _start_mash() -> void:
	mash_wait = -1.0
	var a: LobangPlayer = m.players[0]
	var b: LobangPlayer = m.players[1]
	if not m.struggle.is_empty():
		return
	var shot_a := {"player": a, "point": a.position, "power": 1.0, "perfect": false, "facing": Vector2.RIGHT, "left": 0.0, "back": 0.0, "planned": 0.0}
	var shot_b := {"player": b, "point": b.position, "power": 1.0, "perfect": false, "facing": Vector2.LEFT, "left": 0.0, "back": 0.0, "planned": 0.0}
	m._start_clash(shot_a, shot_b)


func _drop_part(at: Vector2, vel: Vector2) -> LobangLoot:
	var loot := m.LOOT.instantiate() as LobangLoot
	loot.position = at
	loot.origin = at
	loot.reveal_left = 0.0
	loot.refill_triggered = true
	loot.velocity = vel
	m.resources.add_child(loot)
	return loot


func skip() -> void:
	if not active or finished:
		return
	if step >= STEPS.size() - 1:
		_finish()
		return
	if clear_t < 0.0:
		done = [true, true]
		clear_t = 0.0


## Called by ArtUI every frame while the tutorial is on screen. True: ArtUI skips its own end-of-match handling.
func frame(delta: float) -> bool:
	if not active:
		return false
	if _world == null or not is_instance_valid(_world):
		_attach_world()
	if _world != null:
		_world.queue_redraw()
	if finished:
		finish_t += delta
		return true
	if step == STEPS.size() - 1:
		# The last step is a normal match: when it's won, hold on the liftoff, then the TRAINING COMPLETE screen.
		if not m.playing and m.ui.victory:
			if ui._hold_for_liftoff(delta):
				return true
			_finish()
			return true
		return false
	return false


func _finish() -> void:
	finished = true
	finish_t = 0.0
	m.playing = false


func _physics_process(delta: float) -> void:
	if not active or finished or ui.screen != ui.Screen.PLAY or not m.playing:
		return
	step_t += delta
	if clear_t >= 0.0:
		clear_t += delta
		if clear_t >= CLEAR_TIME:
			_begin(step + 1)
		return
	_step_bots(delta)
	if mash_wait >= 0.0:
		mash_wait -= delta
		if mash_wait < 0.0:
			_start_mash()
	if step == 5 and not m.struggle.is_empty() and m.struggle.presses[0] + m.struggle.presses[1] == 0:
		# The mash clock only starts with the first press.
		m.struggle.t = minf(m.struggle.t, 0.0)
	if erupt_wait >= 0.0:
		erupt_wait -= delta
		if erupt_wait < 0.0:
			_erupt_all()
	for i in 2:
		if done[i]:
			continue
		var p: LobangPlayer = m.players[i]
		match step:
			0:
				done[i] = p.position.distance_to(pads[i][0]) < 18.0
			1:
				done[i] = _lane_walls(i, LobangWall.Kind.BRICK).size() < walls0[i]
			2:
				var blocks := _lane_walls(i, LobangWall.Kind.THICK)
				var dent := 3 if blocks.size() < walls0[i] else 0
				for w: LobangWall in blocks:
					dent = maxi(dent, 3 - w.hp)
				progress[i] = dent
				done[i] = dent >= 3 and perfect[i]
	# Practice never wins the match: keep each rocket one short of the 5-part target.
	for i in 2:
		if m.scores[i] >= m.target_score - 1:
			m.scores[i] = m.target_score - 2
	if done[0] and done[1] and step < STEPS.size() - 1:
		clear_t = 0.0
		ui._play("gold", 1.2, -6.0)


func _on_banked(player: LobangPlayer, count: int) -> void:
	if not active or finished:
		return
	var i := player.player_number - 1
	if step == 3 or step == 4:
		progress[i] += count
		done[i] = true


func _on_item(player: LobangPlayer, _kind: int) -> void:
	if active and step == 6:
		done[player.player_number - 1] = true


func _on_struggle_ended(a: LobangPlayer, b: LobangPlayer, won: bool) -> void:
	if not active or step != 5:
		return
	if won:
		done[a.player_number - 1] = true
		done[b.player_number - 1] = true
	else:
		# A draw: line up and go again.
		_set_up_mash()
		mash_wait = 1.6


## Step 7 (user 12-11): every pit erupts, not just one, so the lava comes down on both sides.
func _erupt_all() -> void:
	erupt_wait = -1.0
	var seen := {}
	for pit: Rect2 in m.arena.pits:
		var key := pit.position.y < CENTER.y
		if seen.has(key):
			continue
		seen[key] = true
		m.hazards._erupt(pit)
	m.hazards._next_erupt = m.hazards.clock + 12.0


func _on_detonated(player: LobangPlayer, power: float, overcharged: bool, was_perfect: bool, facing: Vector2) -> void:
	if not active or overcharged:
		return
	var i := player.player_number - 1
	if was_perfect:
		perfect[i] = true
	if bots.is_empty():
		return
	# Same strip the match uses for a BANG at this moment.
	var travelled := clampf((player.position - player.lunge_from).dot(facing), 0.0, player.lunge_distance(player.full_charge_time) + player.ram_push * 2.0)
	var shot := {"player": player, "point": player.position, "power": power, "perfect": was_perfect, "facing": facing, "back": travelled,
		"planned": player.lunge_planned}
	var area: Dictionary = m._strip(shot)
	for bot in bots:
		if m._reaches(area, bot.pos, 14.0):
			_hit_bot(bot, facing, power, was_perfect)


func _hit_bot(bot: Dictionary, facing: Vector2, power: float, was_perfect: bool) -> void:
	bot.vel = facing * lerpf(260.0, 560.0, power) * (1.25 if was_perfect else 1.0)
	bot.stun = 1.4
	bot.hit_t = ui._clock
	if bot.part:
		bot.part = false
		bot.regrow = 3.0
		# The part flies out and lands first, so it reads as dropped, not handed over (user 12-11): the attacker can
		# only pick it up a moment later.
		var loot := _drop_part(bot.pos, facing.rotated(randf_range(-0.5, 0.5)) * 300.0)
		loot.lock_player(bot.team, 0.7)
		loot.lock_totals[bot.team] = 0.7
	m.shake = maxf(m.shake, 4.0)


## Training robots: walk back and forth across the parts spot carrying one part; a BANG knocks them back and the part
## loose; they stand dizzy for a moment and get a new part a few seconds later (until their player has scored one).
func _step_bots(delta: float) -> void:
	var floor_rect: Rect2 = m.arena.floor_rect
	for bot in bots:
		var lane_top := floor_rect.position.y + 16.0 if bot.team == 0 else CENTER.y + 24.0
		var lane_bottom := CENTER.y - 24.0 if bot.team == 0 else floor_rect.end.y - 16.0
		if bot.vel.length() > 1.0:
			bot.pos += bot.vel * delta
			bot.vel = bot.vel.move_toward(Vector2.ZERO, 1100.0 * delta)
		bot.stun = maxf(0.0, bot.stun - delta)
		if bot.stun <= 0.0 and bot.vel.length() <= 1.0:
			var home: Vector2 = bot.home
			bot.pos.y = move_toward(bot.pos.y, home.y, 40.0 * delta)
			bot.pos.x += bot.dir * 38.0 * delta
			if absf(bot.pos.x - home.x) > 110.0:
				bot.dir = -signf(bot.pos.x - home.x)
		bot.pos.x = clampf(bot.pos.x, floor_rect.position.x + 16.0, floor_rect.end.x - 16.0)
		bot.pos.y = clampf(bot.pos.y, lane_top, lane_bottom)
		if not bot.part and not done[bot.team]:
			bot.regrow -= delta
			if bot.regrow <= 0.0 and bot.stun <= 0.0:
				bot.part = true
		# Players walk round a robot, not through it.
		for p: LobangPlayer in m.players:
			var gap: float = p.body_radius + 13.0
			var d: Vector2 = p.position - bot.pos
			if d.length() < gap:
				var push := d.normalized() if d.length() > 0.1 else Vector2.UP
				p.move_and_collide(push * (gap - d.length()))


# ---------------------------------------------------------------- drawing: floor layer (art pixels)

func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	_world.draw_rect(Rect2(roundf(x), roundf(y), w, h), c)


static func _in_ell(dx: float, dy: float, rx: float, ry: float) -> bool:
	return (dx * dx) / (rx * rx) + (dy * dy) / (ry * ry) <= 1.0


const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


func _draw_world() -> void:
	if not active or finished:
		return
	var t: float = ui._clock
	for i in pads.size():
		_draw_pad((pads[i][0] / 2.0).round(), pads[i][1], done[pads[i][1]], t)
	for bot in bots:
		_draw_bot(bot, t)


## The spot to walk to: team colour (green once you stand on it), a dithered light column, a pulsing inner ring and
## four corner brackets breathing in and out.
func _draw_pad(c: Vector2, team: int, ok: bool, t: float) -> void:
	var tm: Dictionary = ui.TEAM[team]
	var M: Color = Color("#7ee0a0") if ok else tm.M
	var L: Color = Color("#d9ffe6") if ok else tm.L
	var D: Color = Color("#2f8a55") if ok else tm.D
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	var rx := 14.0
	var ry := 8.0
	for yy in range(1, 22):
		var fade := 1.0 - yy / 22.0
		for xx in range(-int(rx) + 3, int(rx) - 2):
			var edge := 1.0 - absf(xx) / (rx - 2.0)
			var bay: int = BAYER[posmod(yy, 4) * 4 + posmod(xx, 4)]
			if bay < int(16.0 * fade * (0.35 + 0.65 * edge) * (0.8 + 0.2 * pulse)):
				_px(c.x + xx, c.y - yy, 1, 1, Color(L, 0.25 + 0.3 * fade))
	for yy in range(-int(ry) - 1, int(ry) + 2):
		for xx in range(-int(rx) - 1, int(rx) + 2):
			if not _in_ell(xx, yy, rx + 1, ry + 1):
				continue
			var col: Color
			if not _in_ell(xx, yy, rx, ry):
				col = Color("#0b111a")
			elif not _in_ell(xx, yy, rx - 1, ry - 1):
				col = M if yy >= 0 else L
			elif _in_ell(xx, yy, rx - 4, ry - 2.5) and not _in_ell(xx, yy, rx - 5, ry - 3.5):
				col = Color(L, 0.4 + 0.5 * pulse)
			elif (xx + yy) % 2 == 0:
				col = Color(D, 0.75)
			else:
				col = Color(M, 0.35)
			_px(c.x + xx, c.y + yy, 1, 1, col)
	var o := 3.0 + roundf(pulse * 2.0)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var bx: float = c.x + sx * (rx + o)
			var by: float = c.y + sy * (ry + o - 1)
			_px(bx - (3 if sx > 0 else 0), by, 4, 1, L)
			_px(bx, by - (2 if sy > 0 else 0), 1, 3, L)
	if ok:
		for k in 4:
			var ang := t * 2.0 + k * TAU / 4.0
			_px(c.x + cos(ang) * (rx + 4), c.y - 6 + sin(ang) * 5, 1, 1, Color.WHITE)


func _draw_bot(bot: Dictionary, t: float) -> void:
	var p: Vector2 = (bot.pos / 2.0).round()
	var tm: Dictionary = ui.TEAM[bot.team]
	# Shadow and a dashed team-colour target ring on the floor.
	for yy in range(-3, 4):
		for xx in range(-9, 10):
			if _in_ell(xx, yy, 9, 3.5):
				_px(p.x + xx, p.y + 6 + yy, 1, 1, Color(0, 0, 0, 0.35))
	for k in 20:
		if k % 2 == 0:
			var ang := k * TAU / 20.0 + t * 0.8
			_px(p.x + cos(ang) * 11, p.y + 6 + sin(ang) * 4.5, 1, 1, Color(tm.M, 0.85))
	var anim := "dizzy" if bot.stun > 0.0 else ("walk" if bot.vel.length() <= 1.0 else "idle")
	if not _robot.has(anim):
		anim = "idle"
	if _robot.has(anim):
		var sheet: Array = _robot[anim]
		var n: int = sheet[1]
		var f := int(t * (8.0 if anim != "idle" else 2.0)) % n
		var flip: bool = bot.dir < 0.0 and anim == "walk"
		var top := Vector2(p.x - 16, p.y - 22)
		var src := Rect2(f * 32, 0, 32, 32)
		var flash: bool = ui._clock - bot.hit_t < 0.12
		var mod := Color(3, 3, 3) if flash else Color.WHITE
		if flip:
			_world.draw_set_transform(Vector2(top.x + 32, top.y), 0.0, Vector2(-1, 1))
			_world.draw_texture_rect_region(sheet[0], Rect2(0, 0, 32, 32), src, mod)
			_world.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			_world.draw_texture_rect_region(sheet[0], Rect2(top, Vector2(32, 32)), src, mod)
	# The part it carries, bobbing over its head.
	if bot.part and _part_icon != null:
		var bob := roundf(sin(t * 3.0))
		_world.draw_texture(_part_icon, Vector2(p.x - _part_icon.get_width() / 2.0, p.y - 30 + bob))


# ---------------------------------------------------------------- drawing: UI layer (640 x 360)

func draw_ui() -> void:
	if not active:
		return
	var C: Dictionary = ui.C
	var t: float = ui._clock
	if finished:
		_draw_finish(C, t)
		return
	# A hit close-up or a mash owns the screen: no prompt over its title and tug bar.
	if not m.struggle.is_empty() or String(ui._cine.get("mode", "")) != "":
		return
	# Centre of the top bar: TRAINING and one box per step.
	ui._r(250, 0, 140, 22, C.bar)
	ui._tc("TRAINING", 320, 3, C.G)
	var n := STEPS.size()
	var x0 := 320 - (n * 9 - 3) / 2.0
	for i in n:
		var dx := x0 + i * 9
		if i < step or (i == step and clear_t >= 0.0):
			ui._r(dx, 14, 6, 4, C.G)
		elif i == step:
			ui._r(dx - 1, 13, 8, 6, ui.K)
			ui._r(dx, 14, 6, 4, C.w if int(t * 3) % 2 == 0 else C.u)
		else:
			ui._r(dx, 14, 6, 4, C.seg)
	var s: Dictionary = STEPS[step]
	_draw_prompt(C, s)
	if s.task != "":
		for i in 2:
			_draw_chip(C, i, s)
	_draw_markers(C, t)
	if clear_t >= 0.0:
		var a := clampf(clear_t / 0.12, 0.0, 1.0) * clampf((CLEAR_TIME - clear_t) / 0.3, 0.0, 1.0)
		ui._r(0, 150, 640, 46, Color("#05080c", 0.82 * a))
		ui._r(0, 150, 640, 1, Color(C.ok, 0.6 * a))
		ui._r(0, 195, 640, 1, Color(C.ok, 0.6 * a))
		ui._tc("STEP CLEAR!", 320, 160, Color(C.ok, a), true, true, 2)
		var nxt: String = "NEXT: " + STEPS[step + 1].title if step + 1 < n else ""
		ui._tc(nxt, 320, 182, Color(C.mut, a), false, false)


func _draw_prompt(C: Dictionary, s: Dictionary) -> void:
	var tag := "STEP %d/%d" % [step + 1, STEPS.size()]
	var line: String = s.title
	var sub: String = s.get("sub", "")
	var note: String = s.get("note", "")
	var keys: Array = s.get("keys", [])
	var tw1: float = ui._tw(tag, false) + 8 + ui._tw(line)
	var kw: float = 0.0 if keys.is_empty() else float(ui._hints(0, 0, keys, false, C.mut, 10, true))
	var row2: float = float(ui._tw(sub, false)) if sub != "" else kw + (ui._tw(note, false) + 12 if note != "" else 0)
	var w: float = maxf(tw1, row2) + 24
	var px := roundf(320 - w / 2.0)
	ui._panel(px, 25, w, 27, Color("#0e1624", 0.94), C.line, C.line2, Color(0, 0, 0, 0), -1, true)
	ui._r(px, 25, w, 1, C.G)
	var lx := roundf(320 - tw1 / 2.0)
	ui._r(lx - 3, 28, ui._tw(tag, false) + 6, 11, C.gd)
	ui._t(tag, lx, 31, C.G, false, false)
	ui._t(line, lx + ui._tw(tag, false) + 8, 30, C.ink)
	var rx := roundf(320 - row2 / 2.0)
	if sub != "":
		ui._t(sub, rx, 42, C.mut, false, false)
	else:
		if kw > 0:
			ui._hints(rx, 41, keys, false, C.mut, 10)
		if note != "":
			ui._t(note, rx + kw + 12, 42, C.R, false, false)


func _chip_text(i: int, s: Dictionary) -> String:
	match step:
		2:
			return "PERFECT %s · WALL %d/3" % ["YES" if perfect[i] else "NOT YET", progress[i]]
		4:
			if done[i]:
				return "STOLEN 1/1"
			return ["1 HIT THE BOT", "2 PICK UP THE PART", "3 CARRY IT HOME"][_steal_stage(i)]
		3, 6:
			return "%s %d/1" % [s.task, 1 if done[i] else 0]
	return s.task


## Step 5, where a player is: 0 = the bot still has the part, 1 = it's on the floor, 2 = they carry it.
func _steal_stage(i: int) -> int:
	var p: LobangPlayer = m.players[i]
	if not p.inventory.is_empty():
		return 2
	return 1 if _loose_part(i) != null else 0


func _loose_part(i: int) -> LobangLoot:
	for loot: LobangLoot in m.resources.get_children():
		if loot.carrier == null and not loot.is_queued_for_deletion() and (loot.position.y < CENTER.y) == (i == 0):
			return loot
	return null


func _draw_chip(C: Dictionary, i: int, s: Dictionary) -> void:
	var tm: Dictionary = ui.TEAM[i]
	var ok: bool = done[i]
	var label := _chip_text(i, s)
	var cw: float = ui._tw(label, false) + 26
	var cx: float = 10.0 if i == 0 else 630.0 - cw
	ui._r(cx, 26, cw, 13, ui.K)
	ui._r(cx + 1, 27, cw - 2, 11, Color("#173a26") if ok else Color("#151f2e"))
	ui._r(cx + 1, 27, 2, 11, tm.M)
	ui._r(cx + 6, 29, 9, 7, ui.K)
	ui._r(cx + 7, 30, 7, 5, C.ok if ok else Color("#22304a"))
	if ok:
		for p in [[0, 3], [1, 4], [2, 5], [3, 4], [4, 3], [5, 2], [6, 1], [7, 0]]:
			ui._r(cx + 6 + p[0], 29 + p[1], 1, 2, ui.K)
	ui._t(label, cx + 19, 30, C.ok if ok else tm.L, false, false)


func _arrow(a: Vector2, ac: Color, t: float, lift := 24.0) -> void:
	var bob := roundf(absf(sin(t * 4.0)) * 3.0)
	var ay := a.y - lift - bob
	ui._r(a.x - 2, ay - 6, 5, 6, ui.K)
	ui._r(a.x - 1, ay - 5, 3, 5, ac)
	for k in 5:
		ui._r(a.x - 4 + k, ay + k, 9 - 2 * k, 1, ac)
		ui._r(a.x - 5 + k, ay + k, 1, 1, ui.K)
		ui._r(a.x + 4 - k, ay + k, 1, 1, ui.K)


func _tag(a: Vector2, text: String, fg: Color, bg: Color) -> void:
	var tw: int = ui._tw(text, false)
	ui._r(a.x - tw / 2.0 - 4, a.y - 1, tw + 8, 10, ui.K)
	ui._r(a.x - tw / 2.0 - 3, a.y, tw + 6, 8, bg)
	ui._t(text, a.x - tw / 2.0, a.y + 1, fg, false, false)


func _draw_markers(C: Dictionary, t: float) -> void:
	var marks: Array = arrows.duplicate()
	for i in pads.size():
		if not done[pads[i][1]]:
			marks.append(pads[i])
	if step == 4:
		for bot in bots:
			var i: int = bot.team
			if done[i]:
				continue
			match _steal_stage(i):
				0:
					if bot.part:
						marks.append([bot.pos + Vector2(0, -36), i])
				1:
					var loot := _loose_part(i)
					var a: Vector2 = ui._to_art(loot.position)
					marks.append([loot.position, i])
					_tag(a + Vector2(0, -46), "PICK UP", ui.TEAM[i].L, Color("#05080c", 0.9))
	for mk in marks:
		var team: int = mk[1]
		if team >= 0 and done[team]:
			continue
		if step == 3 and team >= 0 and not m.players[team].inventory.is_empty():
			continue
		_arrow(ui._to_art(mk[0]), ui.TEAM[team].M if team >= 0 else C.G, t)
	# PERFECT step (user 12-11): over each head, whether they've landed a PERFECT yet.
	if step == 2:
		for i in 2:
			var p: LobangPlayer = m.players[i]
			var a: Vector2 = ui._to_art(p.position) + Vector2(0, -34)
			if perfect[i]:
				_tag(a, "PERFECT!", ui.K, C.u)
			else:
				_tag(a, "NO PERFECT YET", ui.TEAM[i].L, Color("#151f2e"))
	# Homes (user 12-11: home wasn't clear): a pulsing team frame, an arrow and HOME while a part has to go there;
	# while carrying, a dotted trail from the player to it.
	if step == 3 or step == 4:
		for i in 2:
			if done[i]:
				continue
			var p: LobangPlayer = m.players[i]
			var carrying := not p.inventory.is_empty()
			if step == 4 and not carrying:
				continue
			_draw_home_marker(i, carrying, t)
			if carrying:
				var from: Vector2 = ui._to_art(p.position)
				var to: Vector2 = ui._to_art(m.arena.homes[i].get_center())
				var n := int(from.distance_to(to) / 6.0)
				var run := fmod(t * 3.0, 1.0)
				for k in range(1, n):
					var q := from.lerp(to, (k + run) / n).round()
					ui._r(q.x, q.y, 2, 2, Color(ui.TEAM[i].L, 0.75))


func _draw_home_marker(i: int, hot: bool, t: float) -> void:
	var r: Rect2 = m.arena.homes[i]
	var a: Vector2 = ui._to_art(r.position)
	var b: Vector2 = ui._to_art(r.end)
	var tm: Dictionary = ui.TEAM[i]
	var pulse := 0.5 + 0.5 * sin(t * (8.0 if hot else 4.0))
	var grow := roundf(pulse * 2.0)
	var col := Color(tm.L, 0.55 + 0.45 * pulse)
	var x0 := a.x - 3 - grow
	var y0 := a.y - 3 - grow
	var x1 := b.x + 2 + grow
	var y1 := b.y + 2 + grow
	for k in range(int(x0), int(x1) + 1, 2):
		ui._r(k, y0, 1, 1, col)
		ui._r(k, y1, 1, 1, col)
	for k in range(int(y0), int(y1) + 1, 2):
		ui._r(x0, k, 1, 1, col)
		ui._r(x1, k, 1, 1, col)
	for c in [Vector2(x0, y0), Vector2(x1 - 5, y0), Vector2(x0, y1), Vector2(x1 - 5, y1)]:
		ui._r(c.x, c.y, 6, 1, tm.L)
	for c in [Vector2(x0, y0), Vector2(x1, y0), Vector2(x0, y1 - 5), Vector2(x1, y1 - 5)]:
		ui._r(c.x, c.y, 1, 6, tm.L)
	var top := Vector2((a.x + b.x) / 2.0, y0)
	_arrow(top, tm.M, t, 6.0)
	_tag(top + Vector2(0, -24), "HOME", ui.K, tm.L)


func _draw_finish(C: Dictionary, t: float) -> void:
	var a := clampf(finish_t / 0.25, 0.0, 1.0)
	ui._dim(0.78 * a)
	ui._panel(170, 92, 300, 150, C.panel, C.line, C.line2, C.G)
	ui._tc("TRAINING COMPLETE!", 320, 110, C.G, true, true, 2)
	var lines := ["YOU KNOW IT ALL: WALK, BANG, PERFECT,", "CARRY PARTS HOME, STEAL, MASH, DODGE.", "", "THREE FIGHTERS PLAY DIFFERENTLY.", "SEE HOW TO PLAY FOR THE CHEAT SHEET."]
	for i in lines.size():
		ui._tc(lines[i], 320, 138 + i * 10, C.txt if i < 2 else C.mut, false, false)
	if finish_t > FINISH_HOLD and int(t * 2.0) % 2 == 0:
		ui._tc("PRESS E / ENTER", 320, 222, C.ink, false, false)
