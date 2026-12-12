extends Node
## Tutorial (user 12-11: "make a tutorial that teaches people how to play"; picked both an interactive training ground
## and a cheat sheet). Two players on one keyboard go through nine steps on levels/level_tutorial.gd. Each step
## names one thing to do; a player's chip ticks when they've done it, and when both have, the next step starts.
## TAB skips a step (for one person trying it alone). The last step is a short real match (3 rocket parts).
## Both play the balanced character (the agile one can't break glass). The STEAL step has a training robot in each lane
## that carries a part around (user 12-11: "make a training robot").
## Lives under art_ui (ArtUI owns the screens); this node only runs while `active`.

const LEVEL := "res://levels/level_tutorial.gd"
const LEVEL_OPEN := "res://levels/level_tutorial_open.gd"
const LEVEL_WALLS := "res://levels/level_tutorial_walls.gd"
const LEVEL_LESSON := "res://levels/level_tutorial_lesson.gd"
const LEVEL_HAZ := "res://levels/level_tutorial_hazards.gd"
const LEVEL_SPLIT := "res://levels/level_tutorial_lesson_split.gd"
const CENTER := Vector2(768, 448)
const STEPS := [
	{"name": "PARTS", "title": "YOUR TURN: GRAB THE PART, CARRY IT HOME", "task": "HOME", "demo": "parts",
		"keys": [[["W", "A", "S", "D"], "BLUE"], [["↑", "←", "↓", "→"], "ORANGE"]], "note": "WALK OVER A PART TO PICK IT UP"},
	{"name": "DIG", "title": "YOUR TURN: DIG THE PART OUT, CARRY IT HOME", "task": "HOME", "demo": "dig",
		"keys": [[["TAP", "@p1_bang"], "BLUE"], [["TAP", "@p2_bang"], "ORANGE"]], "note": "FACE THE HEAP AND TAP FAST"},
	{"name": "BANG", "title": "YOUR TURN: HIT THE DUMMY WITH A TAP, A FULL AND A PERFECT", "task": "BANG", "demo": "bang",
		"keys": [[["@p1_bang"], "BLUE"], [["@p2_bang"], "ORANGE"]], "note": "HOLD TOO LONG = IT BLOWS UP ON YOU"},
	{"name": "WALLS", "title": "YOUR TURN: BANG EVERY WALL AND SEE WHAT IT DOES", "task": "WALLS", "demo": "walls",
		"sub": "FOLLOW THE ARROW: ONE BANG AT EACH SIGN. THEN FOUR AIRDROPS LAND AROUND YOU: SMASH THEM, GRAB WHAT IS INSIDE."},
	{"name": "CREWS", "title": "YOUR TURN: STEP ON A PAD TO SWITCH, BANG ONCE AS EACH", "task": "CREWS", "demo": "crews",
		"sub": "ZIP IS FAST WITH A LONG LUNGE. PUFF IS GOOD AT EVERYTHING. THE ROBOT IS SLOW BUT HITS HARDEST."},
	{"name": "STEAL", "title": "HIT THE BOT, GRAB THE PART IT DROPS, CARRY IT HOME", "task": "STOLEN",
		"sub": "A BANG KNOCKS ITS PART ONTO THE FLOOR. WALK OVER THE PART TO PICK IT UP. IN A MATCH, THIS IS HOW YOU STEAL."},
	{"name": "MASH", "title": "MASH YOUR BANG KEY! PULL THE BAR YOUR WAY", "task": "WIN THE MASH", "demo": "showdown",
		"keys": [[["@p1_bang"], "BLUE"], [["@p2_bang"], "ORANGE"]], "note": "HAPPENS WHEN CHARGED BANGS MEET HEAD-ON, OR ON THE EDGE"},
	{"name": "HAZARDS", "title": "YOUR TURN: RIDE THE BELT, DODGE THE LAVA, BRING THE PART HOME", "task": "HAZARDS", "demo": "hazards",
		"sub": "A GLOWING PIT IS ABOUT TO ERUPT: KEEP OUT OF THE RED RINGS. FALL IN THE PIT AND YOUR PARTS ARE GONE."},
	{"name": "MATCH", "title": "REAL MATCH! FIRST ROCKET UP WINS", "task": "",
		"sub": "5 PARTS BUILD A ROCKET. STEAL, DODGE, GET HOME."},
]
## User 12-11 order: parts and how to win, digging parts out of the wreckage, BANG, walls, (shop), then the rest.
const S_PARTS := 0
const S_DIG := 1
const S_BANG := 2
const S_WALLS := 3
const S_CREWS := 4               ## user 12-11: a lesson on the three characters
const S_STEAL := 5
const S_MASH := 6
## User 12-12: lava pits, eruptions and conveyor belts get their own lesson (items moved to the walls lesson).
const S_HAZARDS := 7
const S_MATCH := 8
## Wall tour (user 12-11: the training ground didn't show what every wall does). Stations in the order they stand
## along blue's lane, and the sign each one gets.
const TOUR := ["glass", "thick", "steel", "door", "low", "barrel"]
const TOUR_SIGN := {"glass": "GLASS: ONE HIT", "thick": "THICK: 3 LAYERS", "steel": "STEEL: NEVER BREAKS",
	"door": "DOOR: SWINGS", "low": "LOW WALL: BANG GOES OVER", "barrel": "BARREL: BOOM!", "crate": "AIRDROP: SMASH IT"}
## Where each station's sign sits in blue's lane, on the walkway under it, on two rows so neighbours don't overlap
## (orange's lane: turned).
const TOUR_AT := {"glass": Vector2(336, 300), "thick": Vector2(476, 330), "steel": Vector2(600, 300),
	"door": Vector2(730, 330), "low": Vector2(920, 330), "barrel": Vector2(1096, 300), "crate": Vector2(1290, 330)}
## Where a player stands to try each station (blue's lane), and which way they face.
const TOUR_STAND := {"glass": [Vector2(336, 320), Vector2.UP], "thick": [Vector2(476, 320), Vector2.UP],
	"steel": [Vector2(600, 330), Vector2.UP], "door": [Vector2(670, 256), Vector2.RIGHT], "low": [Vector2(920, 370), Vector2.UP],
	"barrel": [Vector2(1096, 400), Vector2.UP], "crate": [Vector2(1290, 360), Vector2.UP]}
## Goal intro before step 1 (user 12-11: the "learn from Dave the Diver" storyboard, reworked to show the goal: grab
## parts, bring them home, steal the other side's). Baked frames, any key skips.
const INTRO := preload("res://art/ui/intro_goal.gd")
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
var bots: Array[Dictionary] = []  ## training robots (STEAL step)
var walls0 := [0, 0]              ## glass / thick blocks in each lane when the step began
var mash_wait := -1.0             ## MASH step: >= 0 counts down to the scripted head-on clash
var erupt_wait := -1.0            ## hazards step: >= 0 counts down to both pits erupting together
var tour: Array = [{}, {}]        ## wall tour: per player, station -> true once they have tried it
var tour_crate: Array = [null, null]  ## wall tour: the crate each lane's slot grew last
var _saved := {}
var intro := false                ## the goal intro is playing (the match waits)
var intro_t := 0.0
var chip_y := 26.0
var tiers: Array = [{}, {}]       ## BANG lesson: which of TAP / FULL / PERFECT each player has done
var impacts: Array = []           ## hit bursts on screen: {pos (world), t0 (ui clock), tier, dir}
var hitstop := 0.0                ## real seconds left of a tiny freeze after a hit
var ticked := {}                  ## "player:label" -> ui clock when that checklist line got its tick
var _fx: Node2D                   ## draws the hit bursts above the players (world space, both split views see it)
var last_tier := ["", ""]         ## BANG lesson: what each player's last BANG was, shown over their head                ## where the players' task chips go (under the instruction panel)
var _world: Node2D                ## draws pads and robots between the floor and the actors (art pixels)
var _robot := {}                  ## anim -> grey texture
var _part_icon: Texture2D


func setup(art_ui: CanvasLayer) -> void:
	ui = art_ui
	m = ui.m
	process_mode = Node.PROCESS_MODE_PAUSABLE
	m.gold_banked.connect(_on_banked)
	m.item_picked.connect(_on_item)
	m.player_hurt.connect(_on_hurt)
	m.items.child_entered_tree.connect(_on_item_node)
	if m.hazards.has_signal("cargo_landed"):
		m.hazards.cargo_landed.connect(_on_cargo_landed)
	if m.has_signal("struggle_ended"):
		m.struggle_ended.connect(_on_struggle_ended)
	for player in m.players:
		player.detonated.connect(_on_detonated)
	if m.has_signal("player_hit"):
		m.player_hit.connect(_on_player_hit)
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
			"cargo": m.get("cargo_drops"), "lava": m.get("lava_eruptions"), "bots": ui._bot.duplicate(), "shop": m.get("shop_mode")}
	active = true
	# The tutorial plays without the shop (SHOP mode is the menu's choice for real matches).
	if m.get("shop_mode") != null:
		m.shop_mode = false
	finished = false
	ui._bot.assign([false, false])
	m.picks[0] = LobangCharacters.Kind.BALANCED
	m.picks[1] = LobangCharacters.Kind.BALANCED
	_set_hazards(false)
	m.set_rocket_parts(5)
	m.select_level(LEVEL_LESSON)
	ui._start_local()
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		loot.queue_free()
	_attach_world()
	_begin(0)
	intro = true
	intro_t = 0.0
	m.playing = false
	ui._banner.name = ""


## Back to how things were before the tutorial (the menu's map, fighters, rocket size, hazards).
func stop() -> void:
	if not active:
		return
	active = false
	intro = false
	_split_off()
	_set_slow(false)
	bots.clear()
	pads.clear()
	arrows.clear()
	labels.clear()
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	_world = null
	if _fx != null and is_instance_valid(_fx):
		_fx.queue_free()
	_fx = null
	impacts.clear()
	if hitstop > 0.0:
		hitstop = 0.0
		Engine.time_scale = 1.0
	m.picks.assign(_saved.picks)
	m._apply_picks()
	_set_hazards(true if _saved.cargo == null else _saved.cargo, true if _saved.lava == null else _saved.lava)
	m.set_rocket_parts(_saved.target)
	m.select_level(_saved.level)
	ui._bot.assign(_saved.bots)
	if _saved.get("shop") != null:
		m.shop_mode = _saved.shop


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
	if _fx == null or not is_instance_valid(_fx):
		_fx = Node2D.new()
		_fx.name = "TutorialHitFx"
		_fx.scale = Vector2(2, 2)
		_fx.z_index = 50
		_fx.draw.connect(_draw_fx)
		skin.add_child(_fx)
	skin.move_child(_fx, skin.get_child_count() - 1)


static func turned(p: Vector2) -> Vector2:
	return CENTER * 2.0 - p


# ---------------------------------------------------------------- steps

func _begin(n: int) -> void:
	_split_off()
	for i in 2:
		if m.players[i].kind != LobangCharacters.Kind.BALANCED:
			_kind(i, LobangCharacters.Kind.BALANCED)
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
		S_BANG:
			tiers = [{}, {}]
		S_WALLS:
			tour = [{}, {}]
			tour_crate = [null, null]
			_reset_pods()
		S_STEAL:
			_load_ground(LEVEL)
			for i in 2:
				var at := Vector2(820, 300) if i == 0 else turned(Vector2(820, 300))
				bots.append({"team": i, "pos": at, "home": at, "dir": 1.0 if i == 0 else -1.0, "vel": Vector2.ZERO,
					"stun": 0.0, "part": true, "regrow": 0.0, "hit_t": -9.0})
		S_MASH:
			mash_wait = -1.0
		S_MATCH:
			_set_hazards(true)
			m.hazards.reset()
			m.set_rocket_parts(5)   # user 12-12: the final match is a full 5-part rocket
			ui._start_local()
			_attach_world()
	last_tier = ["", ""]
	if STEPS[step].has("demo"):
		_start_demo(STEPS[step].demo)


## Swaps the training ground's map mid-tutorial: players back at their spawns, no parts lying around.
func _load_ground(path: String, fresh := false) -> void:
	if m.arena.level_path == path and not fresh:
		return
	if fresh:
		m.arena.level_path = ""
	m.select_level(path)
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


## MASH step (user 12-11): no need to set up a head-on clash themselves. Both stand face to face, a moment later their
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
	if demo_on:
		_end_demo()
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
	if _fx != null and is_instance_valid(_fx):
		_fx.queue_redraw()
	if hitstop > 0.0:
		hitstop -= delta / maxf(Engine.time_scale, 0.01)
		if hitstop <= 0.0:
			hitstop = 0.0
			Engine.time_scale = 0.45 if _slow else 1.0
	_cam_step(delta)
	_split_step(delta)
	if turn_t >= 0.0:
		turn_t += delta
	if intro:
		intro_t += delta
		if intro_t * 1000.0 >= _intro_length():
			end_intro()
		return true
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


static func _intro_length() -> float:
	var total := 0.0
	for ms in INTRO.MS:
		total += ms
	return total


## The intro is over (or skipped): the first step starts.
func end_intro() -> void:
	if not intro:
		return
	intro = false
	m.playing = true
	if not demo_on:
		ui._show_banner("bang")


func _draw_intro(C: Dictionary) -> void:
	var tex: Texture2D = ui._img("intro_goal")
	ui._r(0, 0, 640, 360, Color("#05080c"))
	if tex != null:
		var k := 0
		var acc := 0.0
		while k < INTRO.MS.size() - 1 and acc + INTRO.MS[k] <= intro_t * 1000.0:
			acc += INTRO.MS[k]
			k += 1
		var src := Rect2((k % INTRO.COLS) * INTRO.W, (k / INTRO.COLS) * INTRO.H, INTRO.W, INTRO.H)
		## Drawn 2x and centred: the 280x180 frames fill the screen height, their own black bars hold the texts.
		var dst := Rect2(320 - INTRO.W, maxf(0.0, 180 - INTRO.H), INTRO.W * 2, INTRO.H * 2)
		ui._c.draw_texture_rect_region(tex, dst, src)
	if int(ui._clock * 2.0) % 2 == 0:
		ui._tc("PRESS ANY KEY TO SKIP", 320, 8, C.mut, true, false)


func _finish() -> void:
	finished = true
	finish_t = 0.0
	m.playing = false


func _physics_process(delta: float) -> void:
	if not active or finished or ui.screen != ui.Screen.PLAY or not m.playing:
		return
	if demo_on:
		_step_demo(delta)
		return
	step_t += delta
	if clear_t >= 0.0:
		clear_t += delta
		if clear_t >= CLEAR_TIME:
			_begin(step + 1)
		return
	_step_bots(delta)
	if step == S_WALLS:
		_step_drops(delta)
	if mash_wait >= 0.0:
		mash_wait -= delta
		if mash_wait < 0.0:
			_start_mash()
	if step == S_MASH and not m.struggle.is_empty() and m.struggle.presses[0] + m.struggle.presses[1] == 0:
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
			S_BANG:
				done[i] = tiers[i].size() >= 3
			S_WALLS:
				_check_tour(i)
			S_HAZARDS:
				_step_hazards(i, delta)
			S_CREWS:
				if not demo_on:
					_step_crew_pads(i)
				done[i] = crews[i].size() >= 3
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
	if step in [S_PARTS, S_DIG, S_STEAL] and not demo_on:
		progress[i] += count
		done[i] = true
	if step == S_HAZARDS and not demo_on:
		haz[i]["home"] = true


func _on_item(player: LobangPlayer, kind: int) -> void:
	if active and step == S_WALLS:
		var i := player.player_number - 1
		if not demo_on:
			got[i][kind] = true
		card[i] = {"kind": kind, "t0": ui._clock}


func _on_struggle_ended(a: LobangPlayer, b: LobangPlayer, won: bool) -> void:
	if not active or step != S_MASH or demo_on:
		return
	if won:
		done[a.player_number - 1] = true
		done[b.player_number - 1] = true
	else:
		# A draw: line up and go again.
		_set_up_mash()
		mash_wait = 1.6


# ---------------------------------------------------------------- wall tour

static func _in_lane(p: Vector2, team: int) -> bool:
	return (p.y < CENTER.y) == (team == 0)


func _tick(i: int, station: String) -> void:
	if not tour[i].has(station):
		tour[i][station] = true
		ui._play("gold", 1.5, -10.0)


## The tour stations a player has tried: the door swung, the glass in the pen broke (only a BANG gets in), the barrel
## went off, the crate the flashing spot grew got smashed. Steel is checked when a BANG goes off (_on_detonated).
func _check_tour(i: int) -> void:
	var glass_left := 0
	var thick_left := 0
	for w: LobangWall in m.arena.walls:
		if not w.alive or not _in_lane(w.center(), i):
			continue
		var q := w.center() if i == 0 else turned(w.center())
		if w.kind == LobangWall.Kind.BRICK and q.x < 400.0:
			glass_left += 1
		elif w.kind == LobangWall.Kind.THICK:
			thick_left += 1
	if glass_left < 3:
		_tick(i, "glass")
	if thick_left == 0:
		_tick(i, "thick")
	for door: Dictionary in m.arena.corner_doors:
		if _in_lane(door.wall.center(), i) and int(door.index) != 0:
			_tick(i, "door")
	var pen_glass := false
	for w: LobangWall in m.arena.walls:
		if w.kind == LobangWall.Kind.BRICK and w.alive and _in_lane(w.center(), i) and _in_pen(w.center()):
			pen_glass = true
	if not pen_glass:
		_tick(i, "low")
	var barrel_left := false
	for b: Vector2 in m.arena.barrels:
		if _in_lane(b, i):
			barrel_left = true
	if not barrel_left:
		_tick(i, "barrel")
	progress[i] = tour[i].size()
	done[i] = tour[i].size() >= TOUR.size() and got[i].size() >= POD_KINDS.size()


## Whether a BANG strip covers any of `rect` (shape only: match._reaches also wants a clear line, which steel blocks).
static func _strip_touches(area: Dictionary, rect: Rect2) -> bool:
	var facing: Vector2 = area.facing
	var side := facing.orthogonal()
	for k in 25:
		var q := rect.position + rect.size * Vector2((k % 5) / 4.0, (k / 5) / 4.0)
		var local: Vector2 = q - area.point
		var along := local.dot(facing)
		if along >= -float(area.back) and along <= float(area.tip) and absf(local.dot(side)) <= float(area.width) * 0.5:
			return true
	return false


## Inside the low-wall pen (blue's lane, or its turned twin).
static func _in_pen(p: Vector2) -> bool:
	var q := p if p.y < CENTER.y else turned(p)
	return Rect2(860, 216, 120, 88).has_point(q)


func _sign_at(key: String, team: int) -> Vector2:
	return TOUR_AT[key] if team == 0 else turned(TOUR_AT[key])


func _draw_tour_signs(C: Dictionary, t: float) -> void:
	for i in 2:
		for key: String in TOUR:
			var a: Vector2 = ui._to_art(_sign_at(key, i))
			if tour[i].has(key):
				_tag(a, TOUR_SIGN[key], ui.K, C.ok)
			else:
				_tag(a, TOUR_SIGN[key], ui.TEAM[i].L, Color("#05080c", 0.9))
		# One arrow over the next station they haven't tried, so it's clear where to go.
		if not done[i]:
			for key: String in TOUR:
				if not tour[i].has(key):
					_arrow(ui._to_art(_sign_at(key, i)), ui.TEAM[i].M, t, 4.0)
					break


## Hazards step (user 12-11): every pit erupts, not just one, so the lava comes down on both sides.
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
	if not active:
		return
	if step == S_BANG and overcharged and not demo_on:
		last_tier[player.player_number - 1] = "BLEW UP"
	if overcharged:
		return
	var i := player.player_number - 1
	if was_perfect:
		perfect[i] = true
	if step == S_BANG and not demo_on:
		last_tier[i] = "MISSED"
	if step == S_CREWS and not demo_on:
		crews[i][player.kind] = true
	if bots.is_empty() and step != S_WALLS:
		return
	# Same strip the match uses for a BANG at this moment.
	var travelled := clampf((player.position - player.lunge_from).dot(facing), 0.0, player.lunge_distance(player.full_charge_time) + player.ram_push * 2.0)
	var shot := {"player": player, "point": player.position, "power": power, "perfect": was_perfect, "facing": facing, "back": travelled,
		"planned": player.lunge_planned}
	var area: Dictionary = m._strip(shot)
	if step == S_WALLS:
		# Steel: the BANG's strip reaches the post (it never breaks, and the blast stops there).
		# (All steel in a level is one wall made of many pieces, so look at the pieces.)
		for w: LobangWall in m.arena.walls:
			if w.kind != LobangWall.Kind.STEEL:
				continue
			for piece: Rect2 in w.pieces:
				if _in_lane(piece.get_center(), i) and _strip_touches(area, piece):
					_tick(i, "steel")
	for bot in bots:
		if m._reaches(area, bot.pos, 14.0):
			if bot.get("dummy", false):
				var tier := _tier(player, power, was_perfect)
				_hit_dummy(bot, facing, tier)
				if step == S_BANG and int(bot.team) == i:
					tiers[i][tier] = true
					last_tier[i] = ""
			else:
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
		if bot.get("dummy", false):
			if bot.stun <= 0.0 and bot.vel.length() <= 1.0:
				bot.pos = bot.pos.move_toward(bot.home, 90.0 * delta)
		elif bot.stun <= 0.0 and bot.vel.length() <= 1.0:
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
		var ok: bool = done[pads[i][1]]
		if step == S_CREWS:
			ok = crews[pads[i][1]].has(CREW_PADS[i % CREW_PADS.size()][0])
		_draw_pad((pads[i][0] / 2.0).round(), pads[i][1], ok, t)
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
		var age: float = ui._clock - bot.hit_t
		if bot.get("dummy", false) and age < 0.9:
			# Hit reaction: squashed flat for a beat, then it rocks back and forth on its feet and settles.
			var hd: Vector2 = bot.get("hit_dir", Vector2.RIGHT)
			var big := 1.0 if String(bot.get("hit_tier", "")) in ["FULL", "PERFECT"] else 0.55
			var sq := Vector2.ONE
			if age < 0.07:
				sq = Vector2(1.0 + 0.35 * big, 1.0 - 0.3 * big)
			elif age < 0.16:
				sq = Vector2(1.0 - 0.15 * big, 1.0 + 0.18 * big)
			var rot := signf(hd.x if absf(hd.x) > 0.1 else 1.0) * 0.55 * big * exp(-5.0 * age) * cos(age * 20.0)
			var pivot := Vector2(p.x, p.y + 9)
			_world.draw_set_transform(pivot, rot, sq * Vector2(-1 if flip else 1, 1))
			_world.draw_texture_rect_region(sheet[0], Rect2(top - pivot, Vector2(32, 32)), src, mod)
			_world.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif flip:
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
	if intro:
		_draw_intro(C)
		return
	if demo_on:
		_draw_demo(C, t)
		return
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
	# Markers first: the instruction panel sits on top of anything that runs under it.
	_draw_markers(C, t)
	if step == S_WALLS and tour[0].size() >= TOUR.size() and tour[1].size() >= TOUR.size():
		# both are on the items part: the heading follows
		s = s.duplicate()
		s["title"] = "YOUR TURN: BANG THE DROP PODS OPEN, PICK UP THE ITEMS"
		s["sub"] = "FOUR PODS, FOUR ITEMS. WALK OVER AN ITEM TO TAKE IT: A CARD SAYS WHAT IT DOES."
	_draw_prompt(C, s)
	if s.task != "":
		for i in 2:
			_draw_checklist(C, i, s, t)
	if step == S_WALLS:
		for i in 2:
			_draw_item_card(C, i)
	if turn_t >= 0.0 and turn_t < 1.6:
		var k := clampf(turn_t / 0.12, 0.0, 1.0) * clampf((1.6 - turn_t) / 0.3, 0.0, 1.0)
		ui._r(0, 160, 640, 40, Color("#05080c", 0.8 * k))
		ui._tc("YOUR TURN!", 320, 170, Color(C.G, k), true, true, 3)
	if clear_t >= 0.0:
		var a := clampf(clear_t / 0.12, 0.0, 1.0) * clampf((CLEAR_TIME - clear_t) / 0.3, 0.0, 1.0)
		ui._r(0, 150, 640, 46, Color("#05080c", 0.82 * a))
		ui._r(0, 150, 640, 1, Color(C.ok, 0.6 * a))
		ui._r(0, 195, 640, 1, Color(C.ok, 0.6 * a))
		ui._tc("STEP CLEAR!", 320, 160, Color(C.ok, a), true, true, 2)
		var nxt: String = "NEXT: " + STEPS[step + 1].title if step + 1 < n else ""
		ui._tc(nxt, 320, 182, Color(C.mut, a), false, false)


## The step's instruction (user 12-11: "INSTRUCTION is not big and clear enough"): the title in double-size letters
## (two lines if it doesn't fit), the explanation, keys and warning under it in the big font.
func _draw_prompt(C: Dictionary, s: Dictionary) -> void:
	var tag := "STEP %d/%d" % [step + 1, STEPS.size()]
	var sub: String = s.get("sub", "")
	var note: String = s.get("note", "")
	var keys: Array = _keys(s.get("keys", []))
	var max_w := 600.0
	var titles := _split_to_fit(String(s.title), max_w)
	var title_w := 0.0
	for line in titles:
		title_w = maxf(title_w, ui._tw(line, true, 2))
	var subs: PackedStringArray = ui._wrap(sub, int(max_w), true) if sub != "" else PackedStringArray()
	var kw: float = 0.0 if keys.is_empty() else float(ui._hints(0, 0, keys, true, C.ink, 12, true))
	var nw: float = float(ui._tw(note, true)) if note != "" else 0.0
	var row2 := 0.0
	for line in subs:
		row2 = maxf(row2, ui._tw(line, true))
	if sub == "":
		row2 = kw + (nw + 14 if note != "" else 0.0)
	var tag_w: float = ui._tw(tag, false) + 8
	var w: float = minf(maxf(title_w, row2) + 28, 628)
	var h: float = 8 + titles.size() * 16 + 4 + (subs.size() * 10 if sub != "" else 13) + 4
	var px := roundf(320 - w / 2.0)
	var py := 25.0
	ui._panel(px, py, w, h, Color("#0b1220", 0.96), C.G, C.line2, Color(0, 0, 0, 0), -1, true)
	ui._r(px, py, w, 2, C.G)
	# STEP n/9 sits on the panel's top edge, so the title gets the whole width.
	ui._r(px + 6, py - 5, tag_w, 10, C.gd)
	ui._t(tag, px + 10, py - 3, C.G, false, false)
	var y := py + 8
	for line in titles:
		ui._tc(line, 320, y, C.ink, true, true, 2)
		y += 16
	y += 4
	if sub != "":
		for line in subs:
			ui._tc(line, 320, y, C.txt, true, false)
			y += 10
	else:
		var rx := roundf(320 - row2 / 2.0)
		if kw > 0:
			ui._hints(rx, y - 1, keys, true, C.ink, 12)
		if note != "":
			ui._t(note, rx + kw + 14, y + 1, C.R, true, false)
		y += 13
	chip_y = y + 6


## One line if it fits in `w` at double size, otherwise two, split at the space nearest the middle.
func _split_to_fit(text: String, w: float) -> PackedStringArray:
	if ui._tw(text, true, 2) <= w:
		return PackedStringArray([text])
	var best := -1
	for k in text.length():
		if text[k] == " " and (best < 0 or absi(k - text.length() / 2) < absi(best - text.length() / 2)):
			best = k
	if best < 0:
		return PackedStringArray([text])
	return PackedStringArray([text.substr(0, best), text.substr(best + 1)])


func _chip_text(i: int, s: Dictionary) -> String:
	match step:
		S_WALLS:
			return "%s %d/%d" % [s.task, tour[i].size(), TOUR.size()]
		S_BANG:
			var parts := []
			for k in ["TAP", "FULL", "PERFECT"]:
				parts.append("%s %d/1" % [k, 1 if tiers[i].has(k) else 0])
			return "  ".join(parts)
		S_STEAL:
			if done[i]:
				return "STOLEN 1/1"
			return ["1 HIT THE BOT", "2 PICK UP THE PART", "3 CARRY IT HOME"][_steal_stage(i)]
		S_CREWS:
			var parts := []
			for k in CREW_PADS:
				parts.append("%s %d/1" % [k[1], 1 if crews[i].has(k[0]) else 0])
			return "  ".join(parts)
		S_PARTS:
			if done[i]:
				return "HOME 1/1"
			return "2 CARRY IT HOME" if not m.players[i].inventory.is_empty() else "1 PICK IT UP"
		S_DIG:
			if done[i]:
				return "HOME 1/1"
			return ["1 TAP BANG TO DIG IT OUT", "2 PICK IT UP", "3 CARRY IT HOME"][_dig_stage(i)]
		S_HAZARDS:
			return "%s %d/3" % [s.task, haz[i].size()]
	return s.task


## PARTS HOME step, where a player is: 0 = their part is still buried, 1 = it's loose, 2 = they carry it.
func _dig_stage(i: int) -> int:
	if not m.players[i].inventory.is_empty():
		return 2
	for loot: LobangLoot in m.resources.get_children():
		if not loot.is_queued_for_deletion() and _in_lane(loot.position, i) and loot.stuck != LobangLoot.Stuck.NONE:
			return 0
	return 1


## STEAL step, where a player is: 0 = the bot still has the part, 1 = it's on the floor, 2 = they carry it.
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
	var cy := chip_y
	ui._r(cx, cy, cw, 13, ui.K)
	ui._r(cx + 1, cy + 1, cw - 2, 11, Color("#173a26") if ok else Color("#151f2e"))
	ui._r(cx + 1, cy + 1, 2, 11, tm.M)
	ui._r(cx + 6, cy + 3, 9, 7, ui.K)
	ui._r(cx + 7, cy + 4, 7, 5, C.ok if ok else Color("#22304a"))
	if ok:
		for p in [[0, 3], [1, 4], [2, 5], [3, 4], [4, 3], [5, 2], [6, 1], [7, 0]]:
			ui._r(cx + 6 + p[0], cy + 3 + p[1], 1, 2, ui.K)
	ui._t(label, cx + 19, cy + 4, C.ok if ok else tm.L, false, false)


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
	if split != null:
		_draw_split_marks(C, t)
		return
	var marks: Array = arrows.duplicate()
	for i in pads.size():
		if not done[pads[i][1]]:
			marks.append(pads[i])
	if step == S_STEAL:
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
		if step == S_DIG and team >= 0 and not m.players[team].inventory.is_empty():
			continue
		_arrow(ui._to_art(mk[0]), ui.TEAM[team].M if team >= 0 else C.G, t)
	# BANG lesson: over each head, what their last BANG was (so a near miss on PERFECT reads as one).
	if step == S_BANG:
		for i in 2:
			var tier: String = last_tier[i]
			if tier == "":
				continue
			var a: Vector2 = ui._to_art(m.players[i].position) + Vector2(0, -34)
			var good := tier in ["TAP", "FULL", "PERFECT"]
			_tag(a, tier + "!" if good else tier, ui.K if tier == "PERFECT" else ui.TEAM[i].L, C.u if tier == "PERFECT" else Color("#151f2e"))
	# Homes (user 12-11: home wasn't clear): a pulsing team frame, an arrow and HOME while a part has to go there;
	# while carrying, a dotted trail from the player to it.
	if step == S_WALLS:
		_draw_tour_signs(C, t)
	if step == S_DIG or step == S_STEAL:
		for i in 2:
			if done[i]:
				continue
			var p: LobangPlayer = m.players[i]
			var carrying := not p.inventory.is_empty()
			if step == S_STEAL and not carrying:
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
		ui._tc("PRESS E / 1", 320, 222, C.ink, false, false)


# ---------------------------------------------------------------- demos (watch first, then do)
## User 12-11: every lesson first shows how it's done. The camera pushes in, nobody can move, the characters walk in
## from off screen and play it out (real game code: bot presses on the real players), with a caption for each beat.
## Then YOUR TURN: the step's prompt and chips, and the players try it themselves. TAB skips the demo.

const DEMO_ZOOM := 2.0            ## camera push-in during a demo, times the normal fit
const DEMO_FADE := 0.5            ## black at the start of a demo (the actors are put in place behind it)
const DEMO_Y := 448.0             ## the line the actors stand on

var demo_on := false
var demo_name := ""
var demo_beats: Array = []        ## {cap, sub, keys, dur, go: Callable, at: [[time, player, action]]}
var demo_i := 0
var demo_t := 0.0                 ## time in the current beat
var demo_total := 0.0             ## time since the demo started
var goals: Array = [null, null]   ## per actor: where they walk to (null: stand still)
var face: Array = [Vector2.RIGHT, Vector2.LEFT]
var _cam_on := false              ## the tutorial owns the camera (a demo, or easing back after one)
var _cam_k := 0.0                 ## 0 = normal view, 1 = fully pushed in
var _cam_focus := CENTER
var _cam_goal := CENTER
var _cam_zoom := DEMO_ZOOM        ## the demo's push-in now (a beat can ask for its own, "zoom"; "cut" jumps to it)
var _cam_zoom_goal := DEMO_ZOOM
var demo_part: LobangLoot         ## the part orange carries through a demo (kept, so it keeps its look)
var _slow := false
var split: CanvasLayer            ## practice split screen (user 12-11 picked "real split screen, two cameras")
var views: Array = []             ## per player: {"cam": Camera2D, "pos": Vector2}
var turn_t := -1.0                ## >= 0: YOUR TURN! is flashing (right after a demo)                ## a demo beat runs the game slower (Engine.time_scale)


func _tier(player: LobangPlayer, power: float, was_perfect: bool) -> String:
	if was_perfect:
		return "PERFECT"
	if power >= 1.0:
		return "FULL"
	if power < player.medium_power:
		return "TAP"
	return "HALF"


func _start_demo(which: String) -> void:
	demo_name = which
	# Demos play in the open room, the two together (practice may have split it); the walls demo on its own ground.
	_load_ground(LEVEL_WALLS if which == "walls" else (LEVEL_HAZ if which == "hazards" else LEVEL_LESSON), which in ["walls", "hazards"])
	demo_beats = _demo_script(which)
	demo_on = not demo_beats.is_empty()
	if not demo_on:
		return
	demo_i = -1
	demo_total = 0.0
	cg_t = 0.0 if which == "showdown" and ui._img("showdown_cg") != null else -1.0
	_cam_on = true
	if ui.skin != null and ui.skin.get("prompt_bots") != null:
		ui.skin.prompt_bots = true
	for p: LobangPlayer in m.players:
		p.cancel_inputs()
		p.is_bot = true
		p.bot_move = Vector2.ZERO
	_next_beat()


func _end_demo() -> void:
	if not demo_on:
		return
	demo_on = false
	cg_t = -1.0
	_set_slow(false)
	for i in 2:
		if m.players[i].kind != LobangCharacters.Kind.BALANCED:
			_kind(i, LobangCharacters.Kind.BALANCED)
	if ui.skin != null and ui.skin.get("prompt_bots") != null:
		ui.skin.prompt_bots = false
	goals = [null, null]
	for p: LobangPlayer in m.players:
		p.cancel_inputs()
		p.bot_move = Vector2.ZERO
		p.is_bot = false
		p.stun_left = 0.0
	_clear_parts()
	if demo_part != null and is_instance_valid(demo_part) and demo_part.get_parent() == null:
		demo_part.queue_free()
	demo_part = null
	step_t = 0.0
	turn_t = 0.0
	_practice(demo_name)


func _next_beat() -> void:
	demo_i += 1
	demo_t = 0.0
	if demo_i >= demo_beats.size():
		_end_demo()
		return
	var beat: Dictionary = demo_beats[demo_i]
	_set_slow(beat.get("slow", false))
	_cam_zoom_goal = float(beat.get("zoom", DEMO_ZOOM))
	if beat.has("go"):
		(beat.go as Callable).call()
	if beat.get("cut", false):
		_cam_zoom = _cam_zoom_goal
		_cam_focus = _cam_goal


## Lesson 7's standoff as CG shots (user 12-12: "I want CG storyboards like these, not only the game's own view":
## face and hand close-ups, depth of field, the clash with impact frames). Baked frames (art/ui/showdown_cg.gd and
## its sheet) play full screen first; the game-view standoff runs hidden under their last seconds, timed so the CG's
## last frame cuts to the game at the moment the two meet and the mash begins.
const CG := preload("res://art/ui/showdown_cg.gd")
const CG_LEAD := 5.9              ## the game-view standoff, from its first beat to the two BANGs meeting (s)
var cg_t := -1.0                  ## >= 0: the CG is on screen, this far in (real seconds)


func _cg_total() -> float:
	return float(CG.N) / float(CG.FPS)


func _draw_cg(C: Dictionary) -> void:
	var tex: Texture2D = ui._img("showdown_cg")
	ui._r(0, 0, 640, 360, Color("#05080c"))
	if tex != null:
		var k := clampi(int(cg_t * CG.FPS), 0, CG.N - 1)
		var src := Rect2((k % CG.COLS) * CG.W, (k / CG.COLS) * CG.H, CG.W, CG.H)
		ui._c.draw_texture_rect_region(tex, Rect2(0, 0, 640, 360), src)
	ui._t("WATCH", 10, 8, C.G, true, false)
	var hint := "TAB: SKIP"
	ui._t(hint, 630 - ui._tw(hint, false), 10, C.mut, false, false)


func _step_demo(delta: float) -> void:
	if cg_t >= 0.0:
		cg_t += delta / maxf(0.01, Engine.time_scale)
		if cg_t >= _cg_total():
			cg_t = -1.0
		elif cg_t < _cg_total() - CG_LEAD:
			return   # the game waits on its first beat until its standoff fits under the end of the CG
	var beat0: Dictionary = demo_beats[demo_i]
	if not m.struggle.is_empty() and not m.struggle.has("demo_rates"):
		# Script who wins the mash: "rates" (presses a second, [blue, orange]) from this beat or the next.
		var rb: Dictionary = beat0
		if not rb.has("rates") and demo_i + 1 < demo_beats.size():
			rb = demo_beats[demo_i + 1]
		if rb.has("rates"):
			var r: Array = rb.rates
			var att: int = m.players.find(m.struggle.attacker)
			m.struggle.bot_rate = [r[att], r[1 - att]]
		m.struggle["demo_rates"] = true
	if beat0.get("hold", false) and not m.struggle.is_empty():
		# The mash runs its own clock; the beat waits for it.
		demo_total += delta
		return
	var was := demo_t
	demo_t += delta
	demo_total += delta
	var beat: Dictionary = demo_beats[demo_i]
	for a in beat.get("at", []):
		# [time, player, action] or [time, Callable]: fires once, on the frame the beat's clock passes it.
		if a.size() == 2 and was <= a[0] and a[0] < demo_t:
			(a[1] as Callable).call()
			continue
		if a.size() == 3 and was <= a[0] and a[0] < demo_t:
			var p: LobangPlayer = m.players[a[1]]
			if beat.get("dig", false) and (demo_part == null or not is_instance_valid(demo_part) or demo_part.stuck == LobangLoot.Stuck.NONE):
				continue   # dug out: stop tapping (another tap would be a real BANG)
			if a[2] == &"charge":
				p.facing = face[a[1]]
			p.bot_press(a[2])
	for i in 2:
		var p: LobangPlayer = m.players[i]
		if goals[i] == null:
			p.bot_move = Vector2.ZERO
			continue
		var to: Vector2 = goals[i] - p.position
		if to.length() < 4.0:
			goals[i] = null
			p.bot_move = Vector2.ZERO
			p.facing = face[i]
		else:
			p.bot_move = to.normalized() * clampf(to.length() / 40.0, 0.35, 1.0)
	if beat.get("follow", false):
		_cam_goal = m.players[0].position.lerp(m.arena.homes[0].get_center(), 0.35)
	if demo_t >= float(beat.dur):
		_next_beat()


## Puts both actors back on their marks, the target with a fresh part: they walk there (`walk`), or are placed.
func _marks(blue_x: float, gap: float, walk := true, part := true) -> void:
	_clear_parts()
	var at := [Vector2(blue_x, DEMO_Y), Vector2(blue_x + gap, DEMO_Y)]
	face = [Vector2.RIGHT, Vector2.LEFT]
	for i in 2:
		var p: LobangPlayer = m.players[i]
		p.knockback = Vector2.ZERO
		if walk:
			goals[i] = at[i]
		else:
			p.position = at[i]
			p.lunge_from = at[i]
			p.facing = face[i]
			goals[i] = null
	_cam_goal = Vector2(blue_x + gap * 0.5, DEMO_Y)
	if part:
		# The target carries a part, so the hit shows it flying loose. The same part every beat (user 12-11: it
		# changed look when orange walked in), so it is kept, not made again.
		var loot: LobangLoot = demo_part if demo_part != null and is_instance_valid(demo_part) else null
		if loot == null:
			loot = _drop_part(m.players[1].position, Vector2.ZERO)
			demo_part = loot
		elif loot.get_parent() == null:
			m.resources.add_child(loot)
		loot.position = m.players[1].position
		loot.velocity = Vector2.ZERO
		loot.locks = PackedFloat32Array([0.0, 0.0])
		loot.carrier = m.players[1]
		m.players[1].inventory.append(loot)
		loot.hide()


func _clear_parts() -> void:
	for p: LobangPlayer in m.players:
		p.inventory.clear()
	for loot in m.resources.get_children():
		m.resources.remove_child(loot)
		if loot != demo_part or not demo_on:
			loot.queue_free()



## The beats of a demo. Times are seconds into the beat; a charge is pressed and released by the clock, so the
## same lengths the players will feel (Balanced: PERFECT at 1.0–1.1 s, full at 1.5 s, misfire at 2.0 s).
func _demo_script(which: String) -> Array:
	var b: LobangPlayer = m.players[0]
	var full := b.full_charge_time
	var perf := b.perfect_start + b.perfect_window * 0.5
	match which:
		"parts":
			var part_at := Vector2(470, 312)
			var home: Vector2 = m.arena.homes[0].get_center()
			return [
				{"cap": "LESSON 1: ROCKET PARTS", "sub": "BRING PARTS HOME TO BUILD YOUR ROCKET. FIRST ROCKET UP WINS!",
					"dur": 4.5, "slots": true, "go": func():
						_clear_parts()
						_put(0, Vector2(760, 312), Vector2.LEFT)
						_put(1, turned(home), Vector2.LEFT)
						face[0] = Vector2.LEFT
						demo_part = _drop_part(part_at, Vector2.ZERO)
						_cam_goal = Vector2(400, 312)
						_cam_focus = _cam_goal},
				{"cap": "WALK OVER A PART TO PICK IT UP", "keys": [[["W", "A", "S", "D"], "BLUE"], [["↑", "←", "↓", "→"], "ORANGE"]],
					"dur": 4.0, "go": func(): goals[0] = part_at + Vector2(2, 0)},
				{"cap": "CARRY IT HOME", "sub": "A PART IS HEAVY: YOU WALK SLOWER WITH IT", "dur": 5.5, "follow": true,
					"go": func(): goals[0] = home},
				{"cap": "EVERY PART HOME = ONE PIECE OF YOUR ROCKET", "sub": "FINISH THE ROCKET FIRST TO WIN. THE OTHER SIDE WILL TRY TO STOP YOU!",
					"dur": 5.0, "slots": true, "go": func():
						goals[0] = home + Vector2(80, 0)
						_cam_goal = home + Vector2(120, 0)},
			]
		"dig":
			var heap := Vector2(470, 312)
			var home: Vector2 = m.arena.homes[0].get_center()
			var taps := []
			var need := int(ceil(m.players[0].mash_needed * m.rubble_mash)) + 2
			for k in need:
				taps.append([0.6 + k * 0.2, 0, &"charge"])
				taps.append([0.6 + k * 0.2 + 0.05, 0, &"release"])
			return [
				{"cap": "LESSON 2: PARTS IN THE WRECKAGE", "sub": "SOME PARTS ARE STUCK UNDER A HEAP OF JUNK", "dur": 4.0, "go": func():
					_clear_parts()
					_put(0, Vector2(760, 312), Vector2.LEFT)
					_put(1, turned(home), Vector2.LEFT)
					face[0] = Vector2.LEFT
					demo_part = _drop_part(heap, Vector2.ZERO)
					demo_part.stuck = LobangLoot.Stuck.RUBBLE
					_cam_goal = Vector2(420, 312)
					_cam_focus = _cam_goal},
				{"cap": "STAND AT THE HEAP, FACING IT", "dur": 3.0, "go": func(): goals[0] = heap + Vector2(26, 0)},
				{"cap": "TAP BANG FAST TO DIG IT OUT", "sub": "EVERY TAP DIGS A BIT. STOP AND IT SINKS BACK",
					"keys": [[["TAP", "@p1_bang"], ""]], "dur": 0.6 + need * 0.2 + 2.5, "at": taps, "dig": true, "result": "DUG OUT!", "who": 0},
				{"cap": "PICK IT UP AND CARRY IT HOME", "dur": 7.0, "follow": true, "go": func():
					goals[0] = demo_part.position if is_instance_valid(demo_part) else heap,
					"at": [[1.6, func(): goals[0] = home]]},
			]
		"showdown":
			# User 12-11: the head-on clash told like a western standoff: wide shot, close-ups cut back and forth, both
			# draw (charge) in silence, then they go at once.
			var gap := 300.0
			var mid := CENTER
			var a := mid - Vector2(gap * 0.5, 0)
			var o := mid + Vector2(gap * 0.5, 0)
			var edge_off: float = b.bang_width * 0.5 + b.body_radius + 3.0
			return [
				{"cap": "HIGH NOON ON THE ROCK", "sub": "TWO CREWS. ONE PART. NOBODY BLINKS", "dur": 3.2, "western": true, "zoom": 1.25, "cut": true,
					"go": func():
						_clear_parts()
						_put(0, a - Vector2(160, 0), Vector2.RIGHT)
						_put(1, o + Vector2(160, 0), Vector2.LEFT)
						goals = [a, o]
						face = [Vector2.RIGHT, Vector2.LEFT]
						var loot := _drop_part(mid + Vector2(0, -60), Vector2.ZERO)
						loot.lock_player(0, 99.0)
						loot.lock_player(1, 99.0)
						_cam_goal = mid},
				{"cap": "", "dur": 1.0, "western": true, "zoom": 4.5, "cut": true, "go": func(): _cam_goal = a + Vector2(0, -10)},
				{"cap": "", "dur": 0.9, "western": true, "zoom": 4.5, "cut": true, "go": func(): _cam_goal = o + Vector2(0, -10),
					"at": [[0.1, 0, &"charge"], [0.1, 1, &"charge"]]},
				{"cap": "", "dur": 0.5, "western": true, "zoom": 5.0, "cut": true, "go": func(): _cam_goal = mid + Vector2(0, -60)},
				{"cap": "BOTH CHARGED. BOTH GO.", "sub": "TWO BANGS MEET HEAD-ON: A CLASH!", "dur": 0.8, "western": true, "zoom": 1.9,
					"cut": true, "go": func(): _cam_goal = mid,
					"at": [[0.25, 0, &"release"], [0.25, 1, &"release"]]},
				{"cap": "MASH YOUR BANG KEY!", "sub": "WHOEVER MASHES FASTER PULLS THE BAR AND LANDS THEIR BANG",
					"keys": [[["@p1_bang"], "BLUE"], [["@p2_bang"], "ORANGE"]], "dur": 3.0, "hold": true, "rates": [14.0, 6.0],
					"result": "BLUE WINS!", "who": 0, "at": [[0.0, func(): pass]]},
				{"cap": "CLIPPED BY THE EDGE OF A BANG?", "sub": "THE YELLOW-BLACK STRIPES ON ITS SIDES: THAT'S THE EDGE", "dur": 1.0 + b.full_charge_time + 0.1, "go": func():
						_put(0, mid - Vector2(140, 0), Vector2.RIGHT)
						_put(1, mid + Vector2(60, edge_off), Vector2.LEFT)
						_cam_goal = mid
						_cam_zoom_goal = 2.0,
					"at": [[1.0, 0, &"charge"]]},
				{"cap": "MASH TO DODGE IT!", "sub": "MASH FASTER THAN THE ONE WHO HIT YOU AND YOU SLIP AWAY",
					"keys": [[["@p2_bang"], "ORANGE"]], "dur": 3.0, "hold": true, "rates": [5.0, 14.0], "result": "DODGED!", "who": 1,
					"at": [[0.0, 0, &"release"]]},
			]
		"crews":
			var K := LobangCharacters.Kind
			var D: Dictionary = LobangCharacters.DATA
			return [
				{"cap": "LESSON 5: THE THREE CREWS", "sub": "PICK ONE BEFORE A MATCH. EACH PLAYS ITS OWN WAY", "dur": 3.5, "go": func():
					_clear_parts()
					_kind(0, K.AGILE)
					_put(0, Vector2(330, DEMO_Y), Vector2.RIGHT)
					_put(1, Vector2(900, DEMO_Y), Vector2.LEFT)
					goals[0] = Vector2(520, DEMO_Y)
					_cam_goal = Vector2(690, DEMO_Y)
					_cam_focus = _cam_goal},
				{"cap": "ZIP: THE FASTEST, AND THE SMALLEST", "sub": "QUICK TO CHARGE, THE LONGEST LUNGE. TOO LIGHT TO BREAK WALLS",
					"keys": [[["HOLD", "@p1_bang"], ""]], "dur": 6.0, "result": "LONG REACH!", "go": func(): _marks(500, 320, true, true),
					"at": [[1.4, 0, &"charge"], [1.4 + float(D[K.AGILE].charge_time) + 0.1, 0, &"release"]]},
				{"cap": "PUFF: GOOD AT EVERYTHING", "sub": "NORMAL SPEED AND REACH. BREAKS GLASS AND 2 LAYERS OF A THICK WALL",
					"keys": [[["HOLD", "@p1_bang"], ""]], "dur": 6.0, "result": "THROWN!", "go": func():
						_kind(0, K.BALANCED)
						_marks(520, 240, true, true),
					"at": [[1.4, 0, &"charge"], [1.4 + float(D[K.BALANCED].charge_time) + 0.1, 0, &"release"]]},
				{"cap": "ROBOT: SLOW, BUT HITS THE HARDEST", "sub": "THROWS PEOPLE FURTHEST AND RAMS THROUGH GLASS. SLOW TO CHARGE",
					"keys": [[["HOLD", "@p1_bang"], ""]], "dur": 7.0, "result": "THROWN FAR!", "go": func():
						_kind(0, K.HEAVY)
						_marks(560, 190, true, true),
					"at": [[1.4, 0, &"charge"], [1.4 + float(D[K.HEAVY].charge_time) + 0.1, 0, &"release"]]},
				{"cap": "AND THE ROBOT IS TOUGH", "sub": "A TAP OR A HALF BANG KNOCKS ONLY ONE PART OFF IT", "dur": 5.5,
					"result": "ONLY 1 PART FELL", "who": 0, "go": func():
						_marks(600, 80, false, false)
						face = [Vector2.RIGHT, Vector2.LEFT]
						for n in 2:
							var loot := _drop_part(m.players[0].position, Vector2.ZERO)
							loot.carrier = m.players[0]
							m.players[0].inventory.append(loot)
							loot.hide(),
					"at": [[1.2, 1, &"charge"], [1.28, 1, &"release"]]},
			]
		"walls":
			var K := LobangCharacters.Kind
			var bal: Dictionary = LobangCharacters.DATA[K.BALANCED]
			var hv: Dictionary = LobangCharacters.DATA[K.HEAVY]
			var w := 1.4
			return [
				{"cap": "LESSON 4: WALLS", "sub": "EVERY WALL TAKES A BANG ITS OWN WAY", "dur": 3.5, "go": func():
					_put(1, turned(Vector2(1290, 400)), Vector2.DOWN)
					_station("glass", true)
					_cam_goal = Vector2(520, 300)
					_cam_focus = _cam_goal},
				{"cap": "GLASS: ONE TAP SHATTERS IT", "keys": [[["TAP", "@p1_bang"], ""]], "dur": 4.0, "result": "SHATTERED!",
					"who": 0, "go": func(): _station("glass"),
					"at": [[w, 0, &"charge"], [w + 0.08, 0, &"release"]]},
				{"cap": "ZIP IS TOO LIGHT: IT CAN'T BREAK WALLS", "sub": "IT GOES ROUND THEM INSTEAD", "dur": 4.5, "result": "NOTHING...",
					"who": 0, "go": func():
						_fresh_walls()
						_kind(0, K.AGILE)
						_station("glass"),
					"at": [[w, 0, &"charge"], [w + 0.6, 0, &"release"]]},
				{"cap": "THE ROBOT RAMS RIGHT THROUGH GLASS", "dur": 4.5, "result": "SMASHED THROUGH!", "who": 0, "go": func():
						_fresh_walls()
						_kind(0, K.HEAVY)
						_station("glass", false, Vector2(0, 40)),
					"at": [[w, 0, &"charge"], [w + float(hv.charge_time) * 0.6, 0, &"release"]]},
				{"cap": "THICK WALL: 3 LAYERS", "sub": "PUFF: A TAP TAKES 1 LAYER, A FULL BANG TAKES 2",
					"keys": [[["HOLD", "@p1_bang"], ""]], "dur": 7.5, "result": "BROKEN IN 2 HITS", "who": 0, "go": func():
						_fresh_walls()
						_kind(0, K.BALANCED)
						_station("thick"),
					"at": [[w, 0, &"charge"], [w + 0.08, 0, &"release"], [w + 2.0, 0, &"charge"], [w + 2.0 + float(bal.charge_time) + 0.1, 0, &"release"]]},
				{"cap": "ROBOT: A PERFECT TAKES ALL 3 AT ONCE", "sub": "A TAP TAKES 1, A FULL BANG 2",
					"keys": [[["HOLD", "@p1_bang"], ""]], "dur": 6.0, "result": "ONE HIT!", "who": 0, "go": func():
						_fresh_walls()
						_kind(0, K.HEAVY)
						_station("thick"),
					"at": [[w, 0, &"charge"], [w + perf, 0, &"release"]]},
				{"cap": "STEEL NEVER BREAKS", "sub": "AND IT STOPS A BANG DEAD: HIDE BEHIND IT", "dur": 5.0, "result": "CLANG!", "who": 0,
					"go": func():
						_kind(0, K.BALANCED)
						_station("steel"),
					"at": [[w, 0, &"charge"], [w + float(bal.charge_time) + 0.1, 0, &"release"]]},
				{"cap": "A DOOR SWINGS WHEN YOU BANG IT", "sub": "IT CAN'T BREAK. IT FLIPS TO THE OTHER SIDE", "dur": 4.5, "result": "SWUNG!",
					"who": 0, "go": func(): _station("door"),
					"at": [[w, 0, &"charge"], [w + 0.5, 0, &"release"]]},
				# User 12-12: close-ups on the low wall: people can't cross it, parts and lava fly over it.
				{"cap": "LOW WALL: YOU CAN'T WALK OVER IT", "dur": 3.4, "zoom": 4.2, "result": "BLOCKED!", "who": 0, "go": func():
						_station("low", false, Vector2(0, 40))
						goals[0] = TOUR_STAND.low[0] + Vector2(0, -80)
						_cam_goal = Vector2(920, 318)},
				{"cap": "...BUT A PART FLIES RIGHT OVER IT", "sub": "BANG A PART AND IT CAN LAND ON THE OTHER SIDE", "dur": 4.2, "zoom": 4.0,
					"result": "OVER THE WALL!", "who": 0, "go": func():
						# off to the side of the pen, so the BANG misses the glass (the next beats still need it)
						_put(0, Vector2(LOW_PART_AT.x, 384), Vector2.UP)
						_low_part = _drop_part(LOW_PART_AT, Vector2.ZERO)
						_low_part.lock_player(0, 99.0)   # knocked, not picked up on the lunge
						_cam_goal = Vector2(940, 318),
					"at": [[1.0, 0, &"charge"], [1.0 + LOW_PART_CHARGE, 0, &"release"],
						# a hard knock: it slides on across the wall and into the pen
						[1.0 + LOW_PART_CHARGE + 0.12, func():
							if is_instance_valid(_low_part) and _low_part.carrier == null:
								_low_part.velocity = Vector2(0, -520)]]},
				{"cap": "LAVA FLIES OVER IT TOO", "sub": "NO WALL STOPS A BLOB OF LAVA. WATCH ITS SHADOW", "dur": 4.2, "zoom": 3.0, "go": func():
						_put(0, TOUR_STAND.low[0] + Vector2(0, 10), Vector2.UP)
						_cam_goal = Vector2(920, 300),
					"at": [[0.5, func(): _lob_lava(Vector2(1010, 440), Vector2(915, 262))],
						[1.3, func(): _lob_lava(Vector2(900, 236), Vector2(1030, 372))]]},
				{"cap": "...BUT YOUR BANG GOES OVER", "sub": "THE GLASS INSIDE IS ONLY REACHED BY A BANG", "dur": 4.5, "result": "OVER THE WALL!",
					"who": 0, "go": func():
						_fresh_walls()
						_put(0, TOUR_STAND.low[0], Vector2.UP),
					"at": [[0.8, 0, &"charge"], [0.8 + float(bal.charge_time) + 0.1, 0, &"release"]]},
				{"cap": "BARREL: BANG IT AND IT BLOWS UP", "sub": "THE BOOM SMASHES WALLS AND THROWS PEOPLE. STAND BACK!", "dur": 5.0,
					"result": "BOOM!", "who": 0, "go": func(): _station("barrel"),
					"at": [[w, 0, &"charge"], [w + float(bal.charge_time) + 0.1, 0, &"release"]]},
				{"cap": "AIRDROPS! FOUR PODS FALL AROUND YOU", "sub": "THE SHADOWS SHOW WHERE THEY LAND", "dur": 4.2, "zoom": 2.6,
					"go": func():
						_fresh_walls()
						_reset_pods()
						_put(0, POD_DEMO_AT, Vector2.RIGHT)
						_cam_goal = POD_DEMO_AT,
					"at": [[0.6, func(): _drop_pods(0, POD_DEMO_AT)]]},
				{"cap": "BANG A POD OPEN, THEN WALK OVER THE ITEM", "sub": "SPEED SHOES: YOU RUN FASTER FOR A WHILE", "dur": 5.0, "zoom": 2.6,
					"result": "SPEED!", "who": 0, "go": func(): _put(0, POD_DEMO_AT, Vector2.RIGHT),
					"at": [[0.8, 0, &"charge"], [1.3, 0, &"release"], [2.2, func(): goals[0] = POD_DEMO_AT + POD_SPOTS[0]]]},
				{"cap": "EVERY POD HOLDS A DIFFERENT ITEM", "sub": "MAGNET: LOOSE PARTS NEARBY SLIDE TO YOU", "dur": 5.0, "zoom": 2.6,
					"result": "MAGNET!", "who": 0, "go": func(): _put(0, POD_DEMO_AT, Vector2.LEFT),
					"at": [[0.8, 0, &"charge"], [1.3, 0, &"release"], [2.2, func(): goals[0] = POD_DEMO_AT + POD_SPOTS[1]]]},
			]
		"hazards":
			# User 12-12: lava pits, eruptions and conveyor belts were never explained.
			var pit_mid := HAZ_PIT.get_center()
			# once blue has fallen in (it wakes up at home), it stays there and its part is gone for good
			var fell := func():
				if m.players[0].position.x < 480.0:
					goals[0] = null
					_clear_parts()
			return [
				{"cap": "LAVA PIT: DON'T WALK INTO IT", "sub": "FALL IN AND EVERYTHING YOU CARRY IS GONE", "dur": 2.7, "slow": true,
					"zoom": 3.0, "cut": true, "go": func():
						_clear_parts()
						m.hazards.reset()
						_put(1, turned(Vector2(220, 312)), Vector2.LEFT)
						_put(0, Vector2(890, pit_mid.y), Vector2.LEFT)
						_drop_part(Vector2(860, pit_mid.y), Vector2.ZERO)
						goals[0] = pit_mid
						_cam_goal = pit_mid + Vector2(70, 0),
					"at": [[1.0, fell], [1.3, fell], [1.6, fell], [1.9, fell], [2.2, fell], [2.5, fell]]},
				{"cap": "YOU WAKE UP AT HOME WITH EMPTY HANDS", "sub": "THE PARTS YOU CARRIED ARE LOST", "dur": 3.2, "zoom": 2.4, "cut": true,
					"result": "PARTS LOST!", "who": 0, "go": func():
						fell.call()
						_cam_goal = Vector2(300, 312)},
				{"cap": "A PIT GLOWS AND RUMBLES... THEN IT ERUPTS", "sub": "A RED RING MARKS WHERE EACH BLOB WILL LAND. GET OUT OF IT!", "dur": 7.5,
					"zoom": 1.4, "go": func():
						_clear_parts()
						_put(0, Vector2(380, 404), Vector2.RIGHT)
						_cam_goal = Vector2(600, 330),
					"at": [[0.5, func(): _rumble(HAZ_PIT)], [0.5 + float(m.hazards.rumble_time), func(): _erupt_now(HAZ_PIT)]]},
				{"cap": "HIT BY LAVA: YOU ARE THROWN, A PART BURNS OFF", "sub": "THE SPLASH STAYS HOT FOR A WHILE: WALKING ON IT SLOWS YOU", "dur": 5.5,
					"result": "BURNT!", "who": 0, "go": func():
						m.hazards.reset()
						_put(0, Vector2(760, 404), Vector2.LEFT)
						_drop_part(Vector2(760, 404), Vector2.ZERO)
						_cam_goal = Vector2(720, 380),
					"at": [[0.9, func(): _lob_lava(pit_mid, m.players[0].position)], [3.2, func(): goals[0] = Vector2(700, 404)]]},
				{"cap": "CONVEYOR BELT: RUN WITH IT AND YOU ARE FASTER", "sub": "THE ARROWS SHOW WHICH WAY IT RUNS", "dur": 4.5,
					"go": func():
						_clear_parts()
						m.hazards.reset()
						_put(0, Vector2(1230, HAZ_BELT.get_center().y), Vector2.LEFT)
						goals[0] = Vector2(790, HAZ_BELT.get_center().y)
						_cam_goal = HAZ_BELT.get_center() + Vector2(0, -40)},
				{"cap": "A LOOSE PART RIDES THE BELT BY ITSELF", "sub": "KNOCK A PART ONTO A BELT AND IT TRAVELS", "dur": 4.5,
					"go": func():
						_put(0, Vector2(1240, 320), Vector2.LEFT)
						goals[0] = null
						var loot := _drop_part(Vector2(1160, HAZ_BELT.get_center().y), Vector2.ZERO)
						loot.lock_player(0, 99.0)
						_cam_goal = HAZ_BELT.get_center() + Vector2(0, -40)},
			]
		"bang":
			# User 12-11 (first mockup): too quick, slow it down a little; explain the charge bar.
			var w := 1.5   ## walk-in time before each BANG
			return [
				{"cap": "LESSON 3: BANG", "sub": "ONE KEY DOES EVERYTHING", "keys": [[["@p1_bang"], "BLUE"], [["@p2_bang"], "ORANGE"]],
					"dur": 4.5, "go": func():
						# From off screen: blue walks in from the left, orange from the right.
						_marks(560, 90, false, true)
						m.players[0].position.x = 330
						m.players[1].position.x = 1200
						demo_part.position = m.players[1].position
						goals = [Vector2(560, DEMO_Y), Vector2(650, DEMO_Y)]},
				{"cap": "HOLD BANG: THE BAR FILLS UP", "sub": "WHERE IT IS WHEN YOU LET GO DECIDES THE BANG", "keys": [[["HOLD", "@p1_bang"], ""]],
					"dur": 3.8, "slow": true, "bar": true, "go": func(): _marks(380, 440, true, false),
					"at": [[0.8, 0, &"charge"], [0.8 + b.overcharge_time * 0.93, 0, &"release"]]},
				{"cap": "TAP = A SHORT HOP", "sub": "IT KNOCKS THEIR PARTS LOOSE", "keys": [[["TAP", "@p1_bang"], ""]],
					"dur": 6.5, "result": "PART KNOCKED LOOSE", "go": func(): _marks(560, 90),
					"at": [[w, 0, &"charge"], [w + 0.08, 0, &"release"]]},
				{"cap": "HOLD A BIT = A LONGER LUNGE", "sub": "THEY GO DIZZY FOR A MOMENT", "keys": [[["HOLD", "@p1_bang"], ""]],
					"dur": 8.0, "result": "DIZZY", "go": func(): _marks(500, 150),
					"at": [[w, 0, &"charge"], [w + full * 0.5, 0, &"release"]]},
				{"cap": "HOLD TILL THE BAR TURNS GOLD = FULL", "sub": "IT THROWS THEM, AND EVERY PART THEY CARRY",
					"keys": [[["HOLD", "@p1_bang"], ""]], "dur": 8.5, "result": "THROWN!", "go": func(): _marks(420, 250),
					"at": [[w, 0, &"charge"], [w + full + 0.1, 0, &"release"]]},
				{"cap": "LET GO IN THE CYAN FLASH = PERFECT!", "sub": "THROWS THEM FURTHER AND STUNS THEM",
					"keys": [[["HOLD", "@p1_bang"], ""]], "dur": 8.5, "result": "THROWN FAR + DIZZY", "go": func(): _marks(430, 210),
					"at": [[w, 0, &"charge"], [w + perf, 0, &"release"]]},
				{"cap": "HOLD TOO LONG = IT BLOWS UP ON YOU", "sub": "BAR GOES RED? LET GO RIGHT NOW",
					"keys": [[["HOLD", "@p1_bang"], ""]], "dur": 8.0, "result": "OUCH! STUCK FOR A MOMENT", "go": func(): _marks(480, 260, true, false),
					"at": [[w, 0, &"charge"], [w + b.overcharge_time + 0.1, 0, &"release"]]},
			]
	return []


## Pushes the camera in while a demo plays, eases it back after. A hit close-up (ArtUI's cine) owns the camera while
## it runs; this picks up from wherever it left it.
func _cam_step(delta: float) -> void:
	if not _cam_on:
		return
	if String(ui._cine.get("mode", "")) != "":
		return
	var real := delta / maxf(Engine.time_scale, 0.01)
	var want := 1.0 if demo_on else 0.0
	_cam_k = move_toward(_cam_k, want, real / 0.7)
	_cam_focus = _cam_focus.lerp(_cam_goal, 1.0 - exp(-4.0 * real))
	_cam_zoom = lerpf(_cam_zoom, _cam_zoom_goal, 1.0 - exp(-3.0 * real))
	var fit: Array = m.camera_fit()
	var e := _cam_k * _cam_k * (3.0 - 2.0 * _cam_k)
	m.camera.zoom = (fit[0] as Vector2) * lerpf(1.0, _cam_zoom, e)
	m.camera.position = (fit[1] as Vector2).lerp(_cam_focus, e)
	if not demo_on and _cam_k <= 0.0:
		_cam_on = false
		m.camera.zoom = fit[0]
		m.camera.position = fit[1]


## Demo overlay (UI pixels): letterbox bars, the lesson tag and SKIP on top, the beat's caption and keys at the bottom.
func _draw_demo(C: Dictionary, t: float) -> void:
	if cg_t >= 0.0:
		_draw_cg(C)
		return
	var beat: Dictionary = demo_beats[demo_i]
	var bar := 34.0
	if beat.get("western", false):
		_draw_western(C, t)
		bar = 52.0
	var cine := String(ui._cine.get("mode", "")) != ""
	# Black fade while the actors are put on their marks.
	if demo_total < DEMO_FADE + 0.3:
		var a := clampf(1.0 - (demo_total - DEMO_FADE) / 0.3, 0.0, 1.0)
		ui._r(0, 0, 640, 360, Color("#05080c", a))
	ui._r(0, 0, 640, bar, Color("#05080c"))
	ui._r(0, 360 - bar - 8, 640, bar + 8, Color("#05080c"))
	ui._r(0, bar, 640, 1, Color(C.G, 0.5))
	ui._r(0, 360 - bar - 9, 640, 1, Color(C.G, 0.5))
	if not cine:
		ui._t("WATCH", 10, 8, C.G, true, false)
		ui._t("LESSON %d" % (step + 1), 10, 19, C.mut, false, false)
		if int(t * 2.0) % 2 == 0:
			ui._t("TAB: SKIP", 640 - 10 - ui._tw("TAB: SKIP", false), 12, C.mut, false, false)
		# Beat dots.
		var n := demo_beats.size()
		for k in n:
			var c: Color = C.G if k < demo_i else (C.w if k == demo_i else C.seg)
			ui._r(320 - n * 5 + k * 10, 14, 6, 6, c)
	if not cine:
		_draw_big_bar(C, t, 360 - bar - 46)
		if beat.get("slots", false):
			_draw_slots(C, t, 360 - bar - 40)
		_draw_result(C, beat)
	# Caption: double size, the line under it and the key being used.
	var cap: String = beat.get("cap", "")
	var y := 360 - bar - 2
	var fade := clampf(demo_t / 0.2, 0.0, 1.0)
	ui._tc(cap, 320, y, Color(C.ink, fade), true, true, 2)
	var sub: String = beat.get("sub", "")
	var keys: Array = _keys(beat.get("keys", []))
	var kw: float = 0.0 if keys.is_empty() else float(ui._hints(0, 0, keys, true, C.ink, 12, true))
	var sw: float = ui._tw(sub, true)
	var row := sw + (kw + 16 if kw > 0 else 0.0)
	var rx := roundf(320 - row / 2.0)
	if kw > 0:
		# The key lights up while the demo holds it.
		var held: bool = m.players[0].charging
		if held:
			ui._r(rx - 3, y + 17, kw + 6, 15, Color(C.G, 0.35 + 0.25 * sin(t * 12.0)))
		ui._hints(rx, y + 19, keys, true, C.ink, 12)
	ui._t(sub, rx + (kw + 16 if kw > 0 else 0.0), y + 21, Color(C.txt, fade), true, false)


## Key names on the prompts come from the input map ("@p1_bang" -> E), so they follow when the keys are rebound
## (user 12-11: orange's keys become 1 and 2).
func _keys(items: Array) -> Array:
	var out := []
	for item in items:
		var names := []
		for k in item[0]:
			names.append(_key_name(String(k)) if String(k).begins_with("@") else k)
		out.append([names, item[1]])
	return out


static func _key_name(token: String) -> String:
	var action := StringName(token.substr(1))
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
				return OS.get_keycode_string(code).to_upper()
	return token.substr(1).to_upper()


func _set_slow(on: bool) -> void:
	if on == _slow:
		return
	_slow = on
	Engine.time_scale = 0.45 if on else 1.0


## Charge bar zones for a player, in seconds held: [from, to, label, colour] (same split as the bar over their head).
func _bar_zones(p: LobangPlayer) -> Array:
	var mid := p.medium_power * p.full_charge_time
	var warn := p.overcharge_time * 0.9
	var perfect_end := p.perfect_start + p.perfect_window
	return [[0.0, mid, "TAP", Color("#7d8ea3")], [mid, p.perfect_start, "HALF", Color("#c9d3df")],
		[p.perfect_start, perfect_end, "PERFECT", Color("#80edff")],
		[perfect_end, p.full_charge_time, "", Color("#c9d3df")],
		[p.full_charge_time, warn, "FULL", Color("#ffd45d")], [warn, p.overcharge_time, "BOOM", Color("#ff635e")]]


## The charge bar drawn big over the caption while the demo holds BANG (user 12-11: explain the bar). Each zone is
## named under it; the one the line is in lights up.
func _draw_big_bar(C: Dictionary, t: float, y: float) -> void:
	var p: LobangPlayer = m.players[0]
	var beat: Dictionary = demo_beats[demo_i]
	var always: bool = beat.get("bar", false)
	if (not p.charging or demo_name != "bang") and not always:
		return
	var w := 360.0
	var h := 12.0
	var x0 := roundf(320 - w / 2.0)
	var k := w / p.overcharge_time
	var now := p.charge_time if p.charging else 0.0
	ui._r(x0 - 4, y - 14, w + 8, h + 34, Color("#05080c", 0.88))
	ui._r(x0 - 1, y - 1, w + 2, h + 2, ui.K)
	for z in _bar_zones(p):
		var zx := roundf(x0 + float(z[0]) * k)
		var zw := roundf(float(z[1] - z[0]) * k)
		var col: Color = z[3]
		var here: bool = p.charging and now >= float(z[0]) and now < float(z[1])
		var tall := 4.0 if z[2] == "PERFECT" else 0.0
		ui._r(zx, y - tall, zw, h + tall * 2, Color(col, 0.3))
		var fill := clampf(now - float(z[0]), 0.0, float(z[1] - z[0])) * k
		if fill > 0.0:
			ui._r(zx, y - tall, roundf(fill), h + tall * 2, col)
		if z[2] == "PERFECT":
			ui._r(zx - 1, y - tall - 1, 1, h + tall * 2 + 2, C.w)
			ui._r(zx + zw, y - tall - 1, 1, h + tall * 2 + 2, C.w)
		# Name under the zone (PERFECT above, it is narrow).
		var ly := y - tall - 10 if z[2] == "PERFECT" else y + h + 4
		var lc: Color = col if here else Color(col, 0.45)
		ui._tc(String(z[2]), zx + zw / 2.0, ly, lc, false, false)
		if here:
			ui._r(zx, y + h + 12, zw, 1, col)
	var nx := roundf(x0 + clampf(now, 0.0, p.overcharge_time) * k)
	ui._r(nx - 1, y - 6, 3, h + 12, C.w)
	ui._r(nx, y - 5, 1, h + 10, ui.K)


## What the BANG did, over the one it happened to, from a moment after the release to the end of the beat (user
## 12-11: each beat ended too soon; it now holds on the result for a few seconds).
func _draw_result(C: Dictionary, beat: Dictionary) -> void:
	var text: String = beat.get("result", "")
	var at: Array = beat.get("at", [])
	if text == "" or at.is_empty():
		return
	var after: float = float(at[at.size() - 1][0]) + 0.35
	if demo_t < after:
		return
	var who: LobangPlayer = m.players[int(beat.get("who", 0 if text.begins_with("OUCH") else 1))]
	var a: Vector2 = ui._to_art(who.position) + Vector2(0, -44)
	var pop := clampf((demo_t - after) / 0.15, 0.0, 1.0)
	var w: float = ui._tw(text, true) + 10
	a.x = clampf(a.x, w / 2.0 + 4, 636 - w / 2.0)
	ui._r(a.x - w / 2.0, a.y - 3, w, 13, Color(ui.K, pop))
	ui._r(a.x - w / 2.0, a.y - 3, w, 1, Color(C.G, pop))
	ui._tc(text, a.x, a.y, Color(C.G, pop), true, false)


## Right after a demo the players try it (user 12-11: "straight away; don't hit each other, split the screen, a
## dummy each"). BANG: the room gets a low wall across the middle, each player stands in their lane with a training
## dummy in front.
func _practice(which: String) -> void:
	match which:
		"showdown":
			_load_ground(LEVEL_OPEN)
			_set_up_mash()
		"crews":
			_load_ground(LEVEL_SPLIT)
			_clear_parts()
			bots.clear()
			crews = [{}, {}]
			pads.clear()
			for i in 2:
				for k in CREW_PADS.size():
					var at := Vector2(470 + k * 90, 330)
					pads.append([at if i == 0 else turned(at) + Vector2(0, 50), i])
				var me := Vector2(420, 400)
				_put(i, me if i == 0 else turned(me) + Vector2(0, 50), Vector2.RIGHT if i == 0 else Vector2.LEFT)
			_split_on()
		"walls":
			_load_ground(LEVEL_WALLS, true)
			tour = [{}, {}]
			tour_crate = [null, null]
			_reset_pods()
			for i in 2:
				var me := Vector2(400, 390)
				_put(i, me if i == 0 else turned(me), Vector2.UP if i == 0 else Vector2.DOWN)
			_split_on()
		"hazards":
			_load_ground(LEVEL_HAZ, true)
			_clear_parts()
			bots.clear()
			m.hazards.reset()
			haz = [{}, {}]
			haz_run = [0.0, 0.0]
			haz_last = [Vector2.INF, Vector2.INF]
			haz_hurt = [false, false]
			haz_part_wait = [0.0, 0.0]
			haz_erupt = HAZ_FIRST
			haz_phase = 0
			for i in 2:
				var me := Vector2(360, 400)
				_put(i, me if i == 0 else turned(me), Vector2.RIGHT if i == 0 else Vector2.LEFT)
				_drop_part(HAZ_PART if i == 0 else turned(HAZ_PART), Vector2.ZERO)
			_split_on()
		"parts", "dig":
			_load_ground(LEVEL_SPLIT)
			_clear_parts()
			bots.clear()
			for i in 2:
				var me := Vector2(640, 370)
				var at := Vector2(440, 370)
				if i == 1:
					# Orange's lane is below the middle wall: the same spots turned, then moved down its lane so the key
					# prompt over the heap stays clear of that wall.
					me = turned(me) + Vector2(0, 50)
					at = turned(at) + Vector2(0, 50)
				_put(i, me, Vector2.LEFT if i == 0 else Vector2.RIGHT)
				var loot := _drop_part(at, Vector2.ZERO)
				if which == "dig":
					loot.stuck = LobangLoot.Stuck.RUBBLE
			_split_on()
		"bang":
			_load_ground(LEVEL_SPLIT)
			bots.clear()
			for i in 2:
				var me := Vector2(520, 340)
				var dummy := Vector2(610, 340)
				if i == 1:
					me = turned(me)
					dummy = turned(dummy)
				var p: LobangPlayer = m.players[i]
				p.reset_at(me)
				p.facing = Vector2.RIGHT if i == 0 else Vector2.LEFT
				bots.append({"team": i, "pos": dummy, "home": dummy, "dir": 0.0, "vel": Vector2.ZERO, "stun": 0.0,
					"part": false, "regrow": 0.0, "hit_t": -9.0, "dummy": true, "tag": "", "tag_t": -9.0})
			_split_on()


## A training dummy hit (BANG practice): it reacts the way a player would to that BANG, and says which one it was.
func _hit_dummy(bot: Dictionary, facing: Vector2, tier: String) -> void:
	var push := {"TAP": 140.0, "HALF": 200.0, "FULL": 520.0, "PERFECT": 640.0}
	var stun := {"TAP": 0.3, "HALF": 1.3, "FULL": 0.7, "PERFECT": 1.5}
	bot.vel = facing * float(push.get(tier, 200.0))
	bot.stun = float(stun.get(tier, 0.5))
	bot.hit_t = ui._clock
	bot["hit_dir"] = facing
	bot["hit_tier"] = tier
	_impact(bot.pos - facing * 10.0, facing, tier)
	bot.tag = tier + "!"
	bot.tag_t = ui._clock
	m.shake = maxf(m.shake, 6.0 if tier in ["FULL", "PERFECT"] else 3.0)


const SPLIT_ZOOM := 1.8           ## each half's camera, times the normal fit

## Two cameras side by side, blue on the left half and orange on the right, both looking at the same world.
func _split_on() -> void:
	_split_off()
	split = CanvasLayer.new()
	split.name = "TutorialSplit"
	split.layer = 5
	add_child(split)
	views.clear()
	for i in 2:
		var box := SubViewportContainer.new()
		box.stretch = true
		box.position = Vector2(i * 640, 0)
		box.size = Vector2(640, 720)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		split.add_child(box)
		var vp := SubViewport.new()
		vp.size = Vector2i(640, 720)
		vp.world_2d = m.get_viewport().world_2d
		vp.gui_disable_input = true
		vp.handle_input_locally = false
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		box.add_child(vp)
		var cam := Camera2D.new()
		vp.add_child(cam)
		cam.make_current()
		views.append({"cam": cam, "pos": _split_focus(i)})
	var line := ColorRect.new()
	line.color = Color("#05080c")
	line.position = Vector2(636, 0)
	line.size = Vector2(8, 720)
	split.add_child(line)
	_split_step(0.0)


func _split_off() -> void:
	if split != null and is_instance_valid(split):
		split.queue_free()
	split = null
	views.clear()


## Where a half looks: between its player and their dummy, a little high so the action sits below the instruction
## panel (the key prompt over a heap was hidden under it).
func _split_focus(i: int) -> Vector2:
	return _split_look(i) + Vector2(0, -40)


func _split_look(i: int) -> Vector2:
	var p: LobangPlayer = m.players[i]
	for bot in bots:
		if int(bot.team) == i:
			return p.position.lerp(bot.home, 0.5)
	if step in [S_PARTS, S_DIG]:
		return p.position.lerp(m.arena.homes[i].get_center(), 0.3)
	if step == S_CREWS and pads.size() == 6:
		return (pads[i * 3 + 1][0] as Vector2).lerp(p.position, 0.25) + Vector2(0, 30 if i == 0 else -30)
	if step == S_WALLS:
		# The stations are up the lane from the walkway (orange's: down).
		return p.position + Vector2(0, -20 if i == 0 else 100)
	return p.position


func _split_step(delta: float) -> void:
	if split == null:
		return
	var fit: Array = m.camera_fit()
	for i in views.size():
		var v: Dictionary = views[i]
		v.pos = (v.pos as Vector2).lerp(_split_focus(i), 1.0 - exp(-5.0 * delta)) if delta > 0.0 else _split_focus(i)
		var cam: Camera2D = v.cam
		cam.zoom = (fit[0] as Vector2) * SPLIT_ZOOM
		cam.position = v.pos


## World point -> UI pixels (640 x 360) in player i's half; INF when it is outside that half.
func _view_art(i: int, world: Vector2) -> Vector2:
	var v: Dictionary = views[i]
	var cam: Camera2D = v.cam
	var screen: Vector2 = (world - cam.position) * cam.zoom + Vector2(320 + i * 640, 360)
	if screen.x < i * 640 + 8 or screen.x > i * 640 + 632:
		return Vector2.INF
	return screen / 2.0


## Split-screen markers: an arrow over each half's dummy until that player is done, what the last hit was over the
## dummy, and BLEW UP / MISSED over the player.
func _draw_split_marks(C: Dictionary, t: float) -> void:
	if step == S_CREWS:
		for k in pads.size():
			var i: int = pads[k][1]
			var a := _view_art(i, pads[k][0])
			if not a.is_finite():
				continue
			var crew: Array = CREW_PADS[k % CREW_PADS.size()]
			var name: String = crew[1]
			var got: bool = crews[i].has(crew[0])
			var w: float = ui._tw(name, true) + 10
			ui._r(a.x - w / 2.0, a.y + 14, w, 13, ui.K)
			ui._tc(name, a.x, a.y + 17, C.ok if got else ui.TEAM[i].L, true, false)
		return
	if step == S_WALLS:
		for i in 2:
			var next := ""
			for key: String in TOUR:
				var a := _view_art(i, _sign_at(key, i))
				if not tour[i].has(key) and next == "":
					next = key
				if not a.is_finite():
					continue
				if tour[i].has(key):
					_tag(a - Vector2(ui._tw(TOUR_SIGN[key], false) / 2.0 + 3, 0), TOUR_SIGN[key], ui.K, C.ok)
				else:
					_tag(a - Vector2(ui._tw(TOUR_SIGN[key], false) / 2.0 + 3, 0), TOUR_SIGN[key], ui.TEAM[i].L, Color("#05080c", 0.9))
			if next != "" and not done[i]:
				var a := _view_art(i, _sign_at(next, i))
				if a.is_finite():
					_arrow(a, ui.TEAM[i].M, t, 4.0)
		# the items part: an arrow on every pod still shut, and on every item still on the floor
		for d: Dictionary in pods:
			if d.wall != null and is_instance_valid(d.wall) and d.wall.alive:
				var a := _view_art(d.team, d.at)
				if a.is_finite():
					_arrow(a, ui.TEAM[d.team].M, t, 14.0)
					_tag(a + Vector2(-ui._tw("BANG IT", false) / 2.0 - 3, 10), "BANG IT", ui.TEAM[d.team].L, Color("#05080c", 0.9))
		for item in m.items.get_children():
			if item.is_queued_for_deletion():
				continue
			var i := 0 if _in_lane(item.position, 0) else 1
			var a := _view_art(i, item.position)
			if a.is_finite():
				_arrow(a, C.G, t, 14.0)
				_tag(a + Vector2(-ui._tw("PICK UP", false) / 2.0 - 3, 10), "PICK UP", ui.K, C.G)
		return
	if step in [S_PARTS, S_DIG, S_HAZARDS]:
		for i in 2:
			if done[i] or (step == S_HAZARDS and haz[i].has("home")):
				continue
			var carrying: bool = not m.players[i].inventory.is_empty()
			var target: Vector2 = m.arena.homes[i].get_center()
			if not carrying:
				for loot: LobangLoot in m.resources.get_children():
					if loot.carrier == null and not loot.is_queued_for_deletion() and _in_lane(loot.position, i):
						target = loot.position
			var a := _view_art(i, target)
			if a.is_finite():
				_arrow(a, ui.TEAM[i].M, t, 30.0 if carrying else 22.0)
				if carrying:
					_tag(a + Vector2(-12, -60), "HOME", ui.K, ui.TEAM[i].L)
	for bot in bots:
		var i: int = bot.team
		var a := _view_art(i, bot.pos)
		if not a.is_finite():
			continue
		if not done[i]:
			_arrow(a, ui.TEAM[i].M, t, 30.0)
		var tag: String = bot.get("tag", "")
		var age: float = ui._clock - float(bot.get("tag_t", -9.0))
		if tag != "" and age < 1.6:
			var good := tag == "PERFECT!"
			var w: float = ui._tw(tag, true) + 10
			var y := a.y - 44 - minf(age, 0.2) * 20.0
			ui._r(a.x - w / 2.0, y - 3, w, 13, ui.K)
			ui._r(a.x - w / 2.0, y - 3, w, 1, C.u if good else ui.TEAM[i].L)
			ui._tc(tag, a.x, y, C.u if good else ui.TEAM[i].L, true, false)
	for i in 2:
		if last_tier[i] == "":
			continue
		var a := _view_art(i, m.players[i].position)
		if a.is_finite():
			_tag(a + Vector2(0, -34), last_tier[i], C.R, Color("#151f2e"))


func _put(i: int, at: Vector2, facing: Vector2) -> void:
	var p: LobangPlayer = m.players[i]
	p.reset_at(at)
	p.facing = facing
	face[i] = facing
	goals[i] = null


## Five part slots over the caption: the rocket blue is building (lesson 1: what winning takes).
func _draw_slots(C: Dictionary, t: float, y: float) -> void:
	var n: int = m.target_score
	var have: int = clampi(m.scores[0], 0, n)
	var size := 18.0
	var gap := 4.0
	var w := n * size + (n - 1) * gap
	var x0 := roundf(320 - (w + 70) / 2.0)
	ui._r(x0 - 6, y - 6, w + 82, size + 12, Color("#05080c", 0.88))
	for k in n:
		var x := x0 + k * (size + gap)
		ui._r(x, y, size, size, ui.K)
		ui._r(x + 1, y + 1, size - 2, size - 2, Color(ui.TEAM[0].M, 0.85) if k < have else Color("#1a2333"))
		if k < have and _part_icon != null:
			ui._c.draw_texture(_part_icon, Vector2(x + (size - _part_icon.get_width()) / 2.0, y + (size - _part_icon.get_height()) / 2.0))
	ui._t("= WIN!", x0 + w + 8, y + 5, C.G, true, false)


func _kind(i: int, kind: int) -> void:
	m.picks[i] = kind
	m.players[i].apply_kind(kind)


## Walls demo: the actor steps onto a station's spot (placed, or walking the last bit), the camera on it.
func _station(key: String, placed := false, back := Vector2.ZERO) -> void:
	var stand: Vector2 = TOUR_STAND[key][0]
	var facing: Vector2 = TOUR_STAND[key][1]
	if placed:
		_put(0, stand + back, facing)
	else:
		var p: LobangPlayer = m.players[0]
		p.knockback = Vector2.ZERO
		if p.position.distance_to(stand + back) > 160.0:
			_put(0, stand + back + Vector2(-90, 30), facing)
		goals[0] = stand + back
		face[0] = facing
	_cam_goal = Vector2(stand.x, 290)


## Walls demo: every wall back as it was (the level built again), the actors where they stand.
func _fresh_walls() -> void:
	var at := [m.players[0].position, m.players[1].position]
	_load_ground(LEVEL_WALLS, true)
	for i in 2:
		m.players[i].position = at[i]
		m.players[i].lunge_from = at[i]


## Walls lesson, the items part (user 12-12: four airdrops land around the player; they smash each one, pick up what
## it drops, and a card with a picture says what that item does). Each pod holds a different item.
const POD_KINDS := [LobangItem.Kind.SHOES, LobangItem.Kind.MAGNET, LobangItem.Kind.FULL, LobangItem.Kind.SHIELD]
## Where the four pods land around the player (blue's lane; turned for orange): right, left, above, below.
const POD_SPOTS := [Vector2(84, 0), Vector2(-84, 0), Vector2(0, -50), Vector2(0, 46)]
const POD_DEMO_AT := Vector2(1200, 380)
const POD_ROW_Y := 380.0          ## the walkway row the pods are centred on (blue's lane)
const CARD_TIME := 5.0
var pods: Array = []              ## {wall, at, kind, team}: the lesson's pods, landed
var pods_sent := [false, false]
var pod_wait := [0.0, 0.0]
var _pods_due: Array = []         ## {at, kind, team}: pods in the air
var got: Array = [{}, {}]         ## item kinds each player has picked up
var card: Array = [{}, {}]        ## the item card each player is shown: {kind, t0}


func _reset_pods() -> void:
	pods.clear()
	_pods_due.clear()
	pods_sent = [false, false]
	pod_wait = [0.0, 0.0]
	got = [{}, {}]
	card = [{}, {}]
	for item in m.items.get_children():
		item.queue_free()
	for p: LobangPlayer in m.players:
		p.shoes_left = 0.0
		p.magnet_left = 0.0
		p.shield_left = 0.0
		p.full_ready = false


## Four pods for lane `i` around `center` (blue-lane coordinates): the game's own falling pods.
func _drop_pods(i: int, center: Vector2) -> void:
	var hz = m.hazards
	for k in POD_SPOTS.size():
		var at: Vector2 = center + POD_SPOTS[k]
		if i == 1:
			at = turned(at)
		var rect := Rect2(at - hz.cargo_size * 0.5, hz.cargo_size)
		hz.falling.append({"rect": rect, "t": 0.0, "total": hz.cargo_fall})
		hz.cargo_falling.emit(rect)
		_pods_due.append({"at": at, "kind": POD_KINDS[k], "team": i})
	pods_sent[i] = true


func _on_cargo_landed(wall: LobangWall) -> void:
	if not active or step != S_WALLS:
		return
	for k in _pods_due.size():
		if (_pods_due[k].at as Vector2).distance_to(wall.center()) < 8.0:
			var d: Dictionary = _pods_due[k]
			d["wall"] = wall
			pods.append(d)
			_pods_due.remove_at(k)
			return


## An item appeared: if it came out of one of the lesson's pods, it is that pod's item, and it waits for the player.
func _on_item_node(node: Node) -> void:
	if not active or step != S_WALLS or not node is LobangItem:
		return
	for d: Dictionary in pods:
		if (d.at as Vector2).distance_to(node.position) < 30.0:
			node.kind = d.kind
			node.life_left = 9999.0
			return


## Walls practice: once a player has tried every wall, their four pods come down around them (not on top of them).
func _step_drops(delta: float) -> void:
	for i in 2:
		if pods_sent[i] or tour[i].size() < TOUR.size():
			continue
		var p: LobangPlayer = m.players[i]
		var q := p.position if i == 0 else turned(p.position)
		var center := Vector2(clampf(q.x, 340.0, 1220.0), POD_ROW_Y)
		pod_wait[i] += delta
		if pod_wait[i] < 1.0:
			continue
		var clear := true
		for off: Vector2 in POD_SPOTS:
			if Rect2(center + off - m.hazards.cargo_size * 0.5, m.hazards.cargo_size).grow(p.body_radius + 6.0).has_point(q):
				clear = false
		if not clear and pod_wait[i] < 3.0:
			continue
		if not clear:
			center.x += 120.0 if center.x < 800.0 else -120.0
		_drop_pods(i, center)


func _item_info(kind: int) -> Array:
	var p: LobangPlayer = m.players[0]
	match kind:
		LobangItem.Kind.SHOES:
			return ["SPEED SHOES", "YOU RUN FASTER", "FOR %d SECONDS" % int(p.shoes_time)]
		LobangItem.Kind.MAGNET:
			return ["MAGNET", "LOOSE PARTS NEARBY SLIDE TO YOU", "FOR %d SECONDS" % int(p.magnet_time)]
		LobangItem.Kind.FULL:
			return ["FULL BANG", "YOUR NEXT BANG IS FULL POWER", "THE MOMENT YOU PRESS. NO CHARGING"]
	return ["SHIELD", "BLOCKS THE NEXT HIT ON YOU", "LASTS %d SECONDS" % int(p.shield_time)]


## The item card (picture and text) in a player's half of the screen, for a few seconds after they pick one up.
func _draw_item_card(C: Dictionary, i: int) -> void:
	var c: Dictionary = card[i]
	if c.is_empty():
		return
	var age: float = ui._clock - float(c.t0)
	if age > CARD_TIME:
		return
	var info := _item_info(c.kind)
	var w := 0.0
	for line: String in info:
		w = maxf(w, ui._tw(line, true))
	w += 52.0
	var h := 44.0
	var x := roundf(160.0 + i * 320.0 - w / 2.0)
	var y := 196.0 - (6.0 * (1.0 - clampf(age / 0.12, 0.0, 1.0)))
	var strong := LobangItem.is_strong(c.kind)
	ui._r(x - 1, y - 1, w + 2, h + 2, C.G if strong else C.w)
	ui._r(x, y, w, h, Color("#0b111a", 0.95))
	ui._r(x + 4, y + 4, 36, 36, Color("#1c2a40"))
	var sh: Dictionary = ui.skin._sheet("item_icons") if ui.skin != null else {}
	if not sh.is_empty():
		var kk := clampi(c.kind, 0, sh.n - 1)
		ui._c.draw_texture_rect_region(sh.tex, Rect2(x + 6, y + 6, 32, 32), Rect2(kk * sh.w, 0, sh.w, sh.h))
	ui._t(info[0], x + 46, y + 5, C.G if strong else C.w, true, false)
	ui._t(info[1], x + 46, y + 18, C.w, true, false)
	ui._t(info[2], x + 46, y + 30, C.u, true, false)


# ---------------------------------------------------------------- hazards lesson (user 12-12)

const HAZ_PIT := Rect2(560, 296, 96, 56)       ## blue's lane; orange's is the turned twin (levels/level_tutorial_hazards.gd)
const HAZ_BELT := Rect2(820, 372, 360, 40)
const HAZ_PART := Vector2(1290, 392)
const HAZ_FIRST := 5.0            ## practice: the first eruption comes this long after the start (s)
const HAZ_AGAIN := 4.0            ## and again this long after one ended, until both players have stayed clear of one
const HAZ_RUN := 200.0            ## how far to run along the belt for its tick (world px)
var haz: Array = [{}, {}]         ## per player: "belt", "dodge", "home" once done
var haz_run := [0.0, 0.0]
var haz_last := [Vector2.INF, Vector2.INF]
var haz_hurt := [false, false]    ## lava got them during the eruption that is on
var haz_part_wait := [0.0, 0.0]
var haz_erupt := 0.0              ## counts down to the next rumble
var haz_phase := 0                ## 0 waiting, 1 rumbling, 2 erupting


func _pit_of(i: int) -> Rect2:
	if i == 0:
		return HAZ_PIT
	var a := turned(HAZ_PIT.position)
	var b := turned(HAZ_PIT.end)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), HAZ_PIT.size)


## The pit glows and bubbles (the game's own warning) without the match's eruption timer.
func _rumble(pit: Rect2) -> void:
	var hz = m.hazards
	hz.rumbles.append({"pit": pit, "left": hz.rumble_time, "total": hz.rumble_time})
	hz.rumbled.emit(pit)


func _erupt_now(pit: Rect2) -> void:
	var hz = m.hazards
	for r in hz.rumbles.duplicate():
		if r.pit == pit:
			hz.rumbles.erase(r)
	hz._erupt(pit)


func _on_hurt(player: LobangPlayer, cause: String) -> void:
	if active and step == S_HAZARDS and cause == "lava":
		haz_hurt[player.player_number - 1] = true


## Hazards practice, the eruptions: both pits go together, again and again until each player has come through one
## without being hit.
func _step_eruptions(delta: float) -> void:
	var hz = m.hazards
	match haz_phase:
		0:
			if haz[0].has("dodge") and haz[1].has("dodge"):
				return
			haz_erupt -= delta
			if haz_erupt <= 0.0:
				haz_phase = 1
				haz_erupt = hz.rumble_time
				for i in 2:
					_rumble(_pit_of(i))
		1:
			haz_erupt -= delta
			if haz_erupt <= 0.0:
				haz_phase = 2
				haz_hurt = [false, false]
				for i in 2:
					_erupt_now(_pit_of(i))
		2:
			if hz.eruptions.is_empty() and hz.blobs.is_empty():
				haz_phase = 0
				haz_erupt = HAZ_AGAIN
				for i in 2:
					if not haz_hurt[i] and not haz[i].has("dodge"):
						haz[i]["dodge"] = true
						ui._play("gold", 1.5, -10.0)


func _step_hazards(i: int, delta: float) -> void:
	if i == 0:
		_step_eruptions(delta)
	var p: LobangPlayer = m.players[i]
	# the belt: distance run along it, with it
	var dir: Vector2 = m.arena.belt_dir_at(p.position)
	if dir != Vector2.ZERO and haz_last[i] != Vector2.INF and not haz[i].has("belt"):
		var step_len: float = (p.position - haz_last[i]).dot(dir)
		if step_len > 0.0 and step_len < 40.0:
			haz_run[i] += step_len
		if haz_run[i] >= HAZ_RUN:
			haz[i]["belt"] = true
			ui._play("gold", 1.5, -10.0)
	haz_last[i] = p.position
	# the part: a new one whenever the lane has none left (it fell in the pit with them)
	if not haz[i].has("home"):
		var have := not p.inventory.is_empty()
		for loot: LobangLoot in m.resources.get_children():
			if not loot.is_queued_for_deletion() and loot.carrier == null and _in_lane(loot.position, i):
				have = true
		if have:
			haz_part_wait[i] = 0.0
		else:
			haz_part_wait[i] += delta
			if haz_part_wait[i] > 1.0:
				haz_part_wait[i] = 0.0
				_drop_part(HAZ_PART if i == 0 else turned(HAZ_PART), Vector2.ZERO)
	done[i] = haz[i].size() >= 3


## Crews lesson pads (practice): stand on one to become that crew. [kind, name]
const CREW_PADS := [[LobangCharacters.Kind.AGILE, "ZIP"], [LobangCharacters.Kind.BALANCED, "PUFF"], [LobangCharacters.Kind.HEAVY, "ROBOT"]]
var crews: Array = [{}, {}]       ## crews lesson: the kinds each player has BANGed as


func _step_crew_pads(i: int) -> void:
	var p: LobangPlayer = m.players[i]
	for k in CREW_PADS.size():
		var pad: Array = pads[i * CREW_PADS.size() + k]
		var kind: int = CREW_PADS[k][0]
		if p.position.distance_to(pad[0]) < 20.0 and p.kind != kind and not p.charging and p.lunge_left <= 0.0:
			_kind(i, kind)
			ui._play("gold", 1.8, -12.0)


## Western look for the showdown beats: a warm wash, dust blowing across, a faint film flicker.
func _draw_western(C: Dictionary, t: float) -> void:
	var flick := 0.03 * (1.0 if int(t * 24.0) % 5 == 0 else 0.0)
	ui._r(0, 0, 640, 360, Color(0.95, 0.62, 0.28, 0.2 + flick))
	for k in 26:
		var seed := float(k) * 37.1
		var y := fmod(seed * 3.7, 250.0) + 55.0
		var x := fmod(seed * 11.0 + t * (160.0 + fmod(seed, 90.0)), 700.0) - 30.0
		var len := 6.0 + fmod(seed, 14.0)
		ui._r(x, y, len, 1, Color(0.95, 0.82, 0.6, 0.35))


# ---------------------------------------------------------------- hit bursts (user 12-11: lesson 3 needs a hit animation)

const IMPACT_SIZE := {"TAP": 7.0, "HALF": 10.0, "FULL": 15.0, "PERFECT": 20.0}
const IMPACT_STOP := {"TAP": 0.04, "HALF": 0.05, "FULL": 0.08, "PERFECT": 0.11}
const IMPACT_LIFE := 0.42


## A burst where a BANG lands: white flash, a spiky star, a ring and sparks flying on along the hit, plus a tiny
## freeze (hit-stop) so the blow reads.
func _impact(at: Vector2, dir: Vector2, tier: String, stop := true) -> void:
	impacts.append({"pos": at, "t0": ui._clock, "tier": tier, "dir": dir if dir != Vector2.ZERO else Vector2.RIGHT})
	if stop and hitstop <= 0.0:
		hitstop = float(IMPACT_STOP.get(tier, 0.05))
		Engine.time_scale = 0.05


func _on_player_hit(attacker: LobangPlayer, victim: LobangPlayer, power: float, perfect: bool, strong: bool) -> void:
	if not active or step != S_BANG:
		return
	var tier := _tier(attacker, power, perfect)
	var dir := attacker.position.direction_to(victim.position)
	# Strong hits already get the game's own close-up and slow motion: no extra freeze on top of that.
	_impact(victim.position - dir * 10.0, dir, tier, not strong)


func _draw_fx() -> void:
	if not active:
		return
	var now: float = ui._clock
	var keep: Array = []
	for fx in impacts:
		var age: float = now - float(fx.t0)
		if age > IMPACT_LIFE:
			continue
		keep.append(fx)
		var c: Vector2 = (fx.pos / 2.0).round()
		var r: float = IMPACT_SIZE.get(fx.tier, 10.0)
		var d: Vector2 = fx.dir
		var gold: bool = fx.tier == "PERFECT"
		var edge := Color("#5ff3ff") if gold else Color("#ffd23f")
		var k := age / IMPACT_LIFE
		if age < 0.05:
			_fx.draw_circle(c, r * 0.75, Color.WHITE)
		# star: 8 spikes, long ones along the hit
		var grow := minf(1.0, age / 0.08)
		var fade := clampf(1.0 - (age - 0.12) / 0.2, 0.0, 1.0)
		if fade > 0.0:
			var pts := PackedVector2Array()
			var inner := PackedVector2Array()
			for j in 16:
				var a := j * TAU / 16.0 + d.angle()
				var along := absf(cos(a - d.angle()))
				var rr := r * (0.6 + 0.6 * grow) * ((1.0 + 0.5 * along) if j % 2 == 0 else 0.45)
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
				inner.append(c + Vector2(cos(a), sin(a)) * rr * 0.62)
			_fx.draw_colored_polygon(pts, Color(edge, fade))
			_fx.draw_colored_polygon(inner, Color(1, 1, 1, fade))
		# ring
		_fx.draw_arc(c, r * (0.8 + 1.4 * k), 0.0, TAU, 20, Color(edge, 1.0 - k), 1.0)
		# sparks fly on along the hit
		var rng := RandomNumberGenerator.new()
		rng.seed = int(float(fx.t0) * 1000.0)
		for j in (6 if fx.tier in ["FULL", "PERFECT"] else 4):
			var a := d.angle() + rng.randf_range(-0.9, 0.9)
			var v := Vector2(cos(a), sin(a))
			var p0 := c + v * (r * 0.5 + age * rng.randf_range(90.0, 160.0))
			_fx.draw_line(p0, p0 + v * 3.0, Color(edge if j % 2 else Color.WHITE, 1.0 - k), 1.0)
	impacts = keep


# ---------------------------------------------------------------- to-do checklist (user 12-11: "I can't see what I
# haven't done yet"): every task of the step, one line each, with a box that gets a tick.

const TOUR_NAME := {"glass": "GLASS", "thick": "THICK WALL", "steel": "STEEL", "door": "DOOR", "low": "LOW WALL",
	"barrel": "BARREL", "crate": "AIRDROP CRATE"}


func _checklist(i: int, s: Dictionary) -> Array:
	match step:
		S_BANG:
			return [["TAP", tiers[i].has("TAP")], ["FULL", tiers[i].has("FULL")], ["PERFECT", tiers[i].has("PERFECT")]]
		S_WALLS:
			var out := []
			if tour[i].size() >= TOUR.size():
				# every wall tried: the list turns into the four items
				for kind: int in POD_KINDS:
					out.append(["GET THE " + String(_item_info(kind)[0]), got[i].has(kind)])
				return out
			for k in TOUR:
				out.append([TOUR_NAME[k], tour[i].has(k)])
			return out
		S_HAZARDS:
			return [["RUN WITH THE BELT", haz[i].has("belt")], ["STAY CLEAR OF AN ERUPTION", haz[i].has("dodge")],
				["CARRY THE PART HOME", haz[i].has("home")]]
		S_CREWS:
			var out := []
			for k in CREW_PADS:
				out.append(["BANG AS " + String(k[1]), crews[i].has(k[0])])
			return out
		S_PARTS:
			var carrying: bool = not m.players[i].inventory.is_empty()
			return [["PICK UP A PART", carrying or done[i]], ["CARRY IT HOME", done[i]]]
		S_DIG:
			var g := 3 if done[i] else _dig_stage(i)
			return [["DIG IT OUT", g >= 1], ["PICK IT UP", g >= 2], ["CARRY IT HOME", done[i]]]
		S_STEAL:
			var g := 3 if done[i] else _steal_stage(i)
			return [["HIT THE BOT", g >= 1], ["PICK UP THE PART", g >= 2], ["CARRY IT HOME", done[i]]]
	return [[String(s.task), done[i]]]


func _draw_checklist(C: Dictionary, i: int, s: Dictionary, t: float) -> void:
	var rows := _checklist(i, s)
	var tm: Dictionary = ui.TEAM[i]
	var rh := 11.0 if rows.size() > 4 else 13.0
	var wmax := 0.0
	for r in rows:
		wmax = maxf(wmax, ui._tw(r[0], true))
	var head := ("BLUE" if i == 0 else "ORANGE") + " TO DO"
	var left := 0
	for r in rows:
		if not r[1]:
			left += 1
	if left == 0:
		head = ("BLUE" if i == 0 else "ORANGE") + " ALL DONE!"
	wmax = maxf(wmax + 18.0, ui._tw(head, false) + 4.0)
	var w := wmax + 12.0
	var h := 14.0 + rows.size() * rh + 3.0
	var x: float = 8.0 if i == 0 else 632.0 - w
	var y := chip_y
	ui._r(x, y, w, h, ui.K)
	ui._r(x + 1, y + 1, w - 2, h - 2, Color("#151f2e", 0.92))
	ui._r(x + 1, y + 1, w - 2, 9, tm.E)
	ui._t(head, x + 5, y + 3, C.ok if left == 0 else tm.L, false, false)
	for k in rows.size():
		var label: String = rows[k][0]
		var ok: bool = rows[k][1]
		var key := "%d:%s:%d" % [i, label, step]
		if ok and not ticked.has(key):
			ticked[key] = ui._clock
		var age: float = ui._clock - float(ticked.get(key, -9.0)) if ok else 9.0
		var ry := y + 13.0 + k * rh
		var bx := x + 5.0
		var by := ry + (rh - 9.0) / 2.0
		# a fresh tick pops: the row flashes and the box swells for a moment
		if age < 0.5:
			ui._r(x + 1, ry, w - 2, rh, Color(C.ok, 0.35 * (1.0 - age / 0.5)))
		var pop := 2.0 if age < 0.12 else (1.0 if age < 0.25 else 0.0)
		ui._r(bx - pop, by - pop, 9 + pop * 2, 9 + pop * 2, ui.K)
		ui._r(bx + 1 - pop, by + 1 - pop, 7 + pop * 2, 7 + pop * 2, C.ok if ok else Color("#22304a"))
		if ok:
			for q in [[1, 4], [2, 5], [3, 6], [4, 5], [5, 4], [6, 3], [7, 2]]:
				ui._r(bx + q[0], by + q[1] - 1, 1, 2, ui.K)
		ui._t(label, bx + 14, by + 1, C.ok if ok else C.w, true, false)


## Walls demo, low wall: where the loose part waits in front of it, and how long blue charges to knock it over.
const LOW_PART_AT := Vector2(972, 345)
var _low_part: LobangLoot
const LOW_PART_CHARGE := 0.5


## One blob of lava thrown from `from` to `to` (as an eruption throws them), for the demos.
func _lob_lava(from: Vector2, to: Vector2) -> void:
	var hz = m.hazards
	hz.blobs.append({"from": from, "to": to, "t": 0.0, "total": hz.blob_flight, "height": 70.0 + from.distance_to(to) * 0.45,
		"r": hz.blob_radius})
	hz.lava_thrown.emit(from)
