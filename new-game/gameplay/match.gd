extends Node2D

const LOOT := preload("res://gameplay/loot.tscn")
const BANG := preload("res://gameplay/bang.tscn")
## Written by the bot work, not part of the game. If it exists, B on the start screen turns players into bots.
## Contract: extends Node, func setup(match, player), func think(delta) called every physics frame before players move.
const BOT_BRAIN := "res://bot/bot_brain.gd"

## Lava or a falling pod hit someone (cause "lava" / "cargo").
signal player_hurt(player: LobangPlayer, cause: String)
## beam: (how far the strip runs back from point, how far it runs on, its width); all zero for a round blast.
signal blast_shown(point: Vector2, radius: float, color: Color, caption: String, facing: Vector2, beam: Vector3)

signal match_over(winner_index: int)
signal gold_picked(player: LobangPlayer, loot: LobangLoot)
signal gold_banked(player: LobangPlayer, count: int)
## Gold leaves a carrier for any reason except falling in a pit (blast, ram, misfire, swinging door).
signal gold_knocked_loose(player: LobangPlayer, count: int)
## A lost part (in lava, or stuck in a bank) came back: `from` is where it was lost, loot.position where it is now.
signal gold_respawned(loot: LobangLoot, from: Vector2)
## Someone tapped BANG at a stuck part (user 12-11); freed: that tap got it out.
signal part_mashed(player: LobangPlayer, loot: LobangLoot, freed: bool)
## A player took an item off the floor (kind is LobangItem.Kind).
signal item_picked(player: LobangPlayer, kind: int)
## A BANG or ram landed on `victim`. strong: it knocks them away or stuns them (not a tap that only stops a charge).
signal player_hit(attacker: LobangPlayer, victim: LobangPlayer, power: float, perfect: bool, strong: bool)
## An edge hit started a struggle (see edge_margin), and how it ended.
signal struggle_started(attacker: LobangPlayer, victim: LobangPlayer)
signal struggle_ended(attacker: LobangPlayer, victim: LobangPlayer, attacker_won: bool)

## Edge hits and the struggle (user 12-10): the BANG strip gets an edge band, edge_margin wider on each side. A medium
## or stronger BANG (taps don't count) that catches the other player only in that band, not in the strip itself,
## starts a struggle: the match stops, and after struggle_intro both mash BANG (keys, or the left mouse button) for up
## to struggle_time. Each press pulls the tug struggle_step towards that side; it ends early when it reaches a side.
## Attacker's side: the hit lands with struggle_knock x the push and struggle_stun of stun, and every carried part
## drops. The other side or a draw: a lucky dodge, nothing lands and they hop out sideways (dodge_hop). Bots mash at a
## rate picked between bot_mash.x and bot_mash.y presses a second. Not in online matches (the edge is a miss there).
@export var edge_struggles := true
@export var edge_margin := 12.0
@export var struggle_intro := 0.35
@export var struggle_time := 1.6
@export var struggle_step := 0.085
@export var struggle_knock := 1.6
@export var struggle_stun := 1.0
@export var dodge_hop := 320.0
@export var bot_mash := Vector2(6.0, 9.5)
## Head-on (user 12-10: "two characters ramming each other at once struggle too"): a BANG goes off while the other player is still dashing out their
## own BANG and the two strips meet with no wall between, or a Heavy's ram meets the other's dash: both mash it out
## the same way. Both BANGs have to be medium or stronger (taps keep the old CLASH: both knocked apart). Whoever wins
## lands their own BANG on the other (struggle_knock, struggle_stun, every part drops); a draw is the old CLASH.
## The restless planet (user 12-10, gameplay/hazards.gd): lava pits erupt now and then and throw lava onto the floor,
## and cargo pods fall from orbit instead of the level's fixed item crates. Numbers on the Hazards node.
@export var lava_eruptions := true
@export var cargo_drops := true
## A part that falls into a lava pit (on its own or with whoever carried it) comes back in a random gold zone other
## than the one it first appeared in (user 12-11), not back where it started (on a one-zone map: somewhere else in
## that zone). False: back at its starting spot.
@export var lava_respawn_elsewhere := true
## Stuck parts (user 12-11, drawn by the stuck-parts thread): after the opening drop, a part appears stuck with
## stuck_chance, rubble_share of those under a heap of wreckage, the rest nose-first in the ground. Tap BANG (let go
## within player.mash_tap) standing within mash_reach of one (past your own edge) and facing it to pull at it: no
## lunge, no cooldown. Taps needed: the character's mash_needed (ZIP 10, PUFF 8, robot 6), times rubble_mash under
## rubble. Progress stays with the part (whoever lands the last tap gets it); unpressed for mash_decay_wait it slips
## back a step every mash_decay_step. Out of the ground it goes straight into the last tapper's hands (if they have
## room); out of the rubble it is an ordinary loose part.
@export_range(0.0, 1.0) var stuck_chance := 0.33
@export_range(0.0, 1.0) var rubble_share := 0.5
@export var rubble_mash := 1.5
@export var mash_reach := 22.0
@export var mash_decay_wait := 1.0
@export var mash_decay_step := 0.5
@export var clash_struggles := true
@export var clash_gap := 18.0
## The struggle going on, or empty: attacker, victim, area, power, perfect, force, t (from -struggle_intro), tug
## (-1 victim .. 1 attacker), presses [attacker, victim], bot_rate, bot_acc; clash (head-on) and, for a clash, the
## victim's own b_area, b_power, b_perfect, b_force.
var struggle := {}
## The last struggle, kept after it ends (the art reads clash and the winner from it).
var struggle_last := {}
var hazards: LobangHazards
var _struggle_label: Label

## Rocket parts to build (12-09: the gold is now spaceship wreckage). Every part banked adds a piece to the rocket in
## that base; the first full rocket wins. Change it with set_rocket_parts() so the number of parts per match follows.
@export_range(1, 19, 2) var target_score := 5:
	set(value):
		var bounded := clampi(value, 1, 19)
		target_score = bounded + (1 - bounded % 2)
@export_range(0, 20) var opening_loot := 3
## On maps with several gold zones, this many of the opening gold appear in a second zone (12-08: 2 + 1).
@export_range(0, 20) var opening_split := 1
## Part supply: one more than both players can bank without winning.
var total_gold: int:
	get:
		return 2 * target_score - 1
@export var carry_limit := 3
## Two BANGs that meet within this window both land, and the two players are knocked apart (no CLASH defence, user 12-08).
@export var clash_window := 0.13
## User 12-11 (a tap that lands should still show): a tap BANG gives a little shove, about half a body (no stun);
## it still cancels the other one's charge and knocks parts loose as before.
@export var tap_push := 200.0
## A medium BANG pushes at least this many times a tap.
@export var medium_push := 1.6
@export var clash_knock := 460.0
## Knocked into a wall (user 12-12): stunned this long; a breakable wall loses one layer, two when they hit it at
## slam_hard or faster (about a full BANG's throw); glass and crates just break. If it breaks they fly on through.
@export var slam_stun := 0.6
@export var slam_hard := 560.0
var slams := 0
## Parts knocked off can't be picked up at once (user 12-09: some landed at someone's feet and were gone at once).
## The one who lost them waits drop_lockout, the one who knocked them off drop_lock_attacker (short, so the attacker
## gets first go), anyone else drop_lock_others (when nobody knocked them off: a misfire). They blink while locked.
@export var drop_lockout := 1.0
@export var drop_lock_attacker := 0.25
@export var drop_lock_others := 0.4
## Top speed of gold knocked off someone (it slides about speed² / 780 px, so 380 is up to ~185 px).
@export var scatter_speed := 380.0
## Loose gold keeps this far outside every bank, so it can never be blasted or dropped into a home.
@export var loot_radius := 11.0
## Loose gold on a belt (a speed strip marked "belt" in the level) drifts along it at this speed, on top of its own
## sliding (user 12-08: the back-alley express lane carries gold toward the next vault). Off the belt it stops as usual.
@export var belt_speed := 150.0
## Gold that stops on a low wall drifts off it at this speed (it ends up a few pixels past the edge).
@export var low_wall_drift := 60.0
## Rays used to find which walls a blast reaches (walls block the shockwave).
@export var wall_rays := 25
@export var barrel_radius := 136.0

@export_group("Items")
## Every broken crate drops one item (user 12-08). Strong items (FULL, SHIELD) are likelier for whoever is behind:
## this chance when the scores are level, plus strong_per_gold for each gold behind, up to strong_max;
## strong_leading when the one who broke it is ahead. Starting numbers.
@export var strong_even := 0.25
@export var strong_per_gold := 0.15
@export var strong_max := 0.7
@export var strong_leading := 0.1
@export var item_life := 20.0
## How hard the MAGNET pulls loose gold (top speed toward you).
@export var magnet_pull := 300.0

@onready var arena: LobangArena = $World/Arena
@onready var banks: Array[LobangBase] = [$World/Arena/BlueBase, $World/Arena/OrangeBase]
@onready var players: Array[LobangPlayer] = [$World/Players/Player1, $World/Players/Player2]
var spawns: Array[Vector2] = []
@onready var resources: Node2D = $World/Resources
@onready var effects: Node2D = $World/Effects
@onready var ui: LobangUI = $UI/Interface
@onready var camera: Camera2D = $Camera2D
@onready var blast_sound: AudioStreamPlayer = $BlastSound

var scores: Array[int] = [0, 0]
var picks: Array[int] = [LobangCharacters.Kind.BALANCED, LobangCharacters.Kind.BALANCED]
var playing := false
var online := preload("res://online/session.gd").new()
var issued := 0
var refill_requests := 0
## Zone of the opening gold this match, the zone that gets the split-off opening gold (a random other zone,
## the same zone on a map with one), and the zones the pending refills go to (one per request).
var opening_zone := 0
var opening_zone_2 := 0
var _refill_zones: Array[int] = []
var pending: Array[Dictionary] = []
var shake := 0.0
var switch_cooldown := 0.0
var debris: LobangDebris
var _breaker: LobangPlayer
## Shared-screen bot choices: B cycles none, P2, P1, both.
var bots: Array[bool] = [false, false]
var _brains: Array[Node] = []
## SHOP mode (user 12-12: "two modes, the first without the shop, the second with it"). Off: the classic game, the
## item key does nothing. On: gameplay/shop.gd trades carried parts for each crew's gear.
var shop_mode := false
var shop: LobangShop
## Items lying on the floor (LobangItem). Kept apart from resources, which only holds gold.
var items: Node2D


func _ready() -> void:
	debris = LobangDebris.new()
	$World.add_child(debris)
	hazards = LobangHazards.new()
	hazards.name = "Hazards"
	hazards.setup(self)
	$World.add_child(hazards)
	items = Node2D.new()
	items.name = "Items"
	$World.add_child(items)
	$World.move_child(items, resources.get_index() + 1)
	shop = LobangShop.new()
	shop.name = "Shop"
	$World.add_child(shop)
	shop.setup(self)
	ui.players = players
	ui.scores = scores
	ui.picks = picks
	ui.level_name = arena.level_name
	ui.target_score = target_score
	ui.bots = bots
	ui.bot_ready = ResourceLoader.exists(BOT_BRAIN)
	ui.start_requested.connect(start_local_match)
	ui.menu_requested.connect(return_to_menu)
	ui.resume_requested.connect(_resume_match)
	ui.play_menu.local_requested.connect(_start_from_setup)
	# Pieces that appear mid-match (change slots) break like any other wall.
	arena.wall_added.connect(func(wall: LobangWall) -> void: wall.broken.connect(_on_wall_broken))
	_on_level_built()
	ui.show_start()
	for player in players:
		player.pit_check = arena.pit_at
		player.mash_target = mash_target
		player.mashed.connect(_on_mashed)
		player.other_player = players[1 - players.find(player)]
		player.detonated.connect(_on_detonated)
		player.rammed.connect(_on_rammed)
		player.rammed_player.connect(_on_rammed_player)
		player.slammed.connect(_on_slammed)
		player.shield_blocked.connect(func(who: LobangPlayer) -> void: _visual_blast(who.position, 30.0, Color("#ffcd53"), "BLOCK!"))
		player.item_key.connect(shop.on_item_key)
	_apply_picks()
	online.game = self
	add_child(online)


## Spawns at the home centres, and the camera zoomed so the whole floor fits the field area of the screen.
func _on_level_built() -> void:
	spawns = [arena.homes[0].get_center(), arena.homes[1].get_center()]
	ui.has_switch = arena.has_switch
	for index in range(2):
		players[index].position = spawns[index]
	var fit := camera_fit()
	camera.zoom = fit[0]
	camera.position = fit[1]


## The normal camera for this level: [zoom, position], the whole floor fitting the field area of the screen.
## (The art build's close-ups start from and go back to this.)
func camera_fit() -> Array:
	var screen := Vector2(1280, 720)
	var field := Rect2(24, 70, 1232, 560)
	var zoom := minf(field.size.x / arena.floor_rect.size.x, field.size.y / arena.floor_rect.size.y)
	return [Vector2(zoom, zoom), arena.floor_rect.get_center() - (field.get_center() - screen * 0.5) / zoom]


func _input(event: InputEvent) -> void:
	# F11: full screen on/off. The game starts maximized and scales up to fill the window.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()
		return
	if online.captures_input():
		online.read_input(event)
		return
	if (playing or ui.victory) and event.is_action_pressed(&"ui_cancel"):
		return_to_menu()
		get_viewport().set_input_as_handled()
		return
	if playing:
		if event.is_action_pressed(&"pause_match"):
			ui.show_pause()
			get_viewport().set_input_as_handled()
			return
		if not struggle.is_empty():
			for player in players:
				if not player.is_bot and event.is_action_pressed(player.bang_action()):
					struggle_press(0 if player == struggle.attacker else 1)
			return
		for player in players:
			if shop.takes_input(player, event):
				continue
			player.record_input(event)
		return
	if not ui.victory and ui.play_menu.mode != ui.PLAY_MENU.Mode.HOME:
		if event.is_action_pressed(&"ui_cancel"):
			ui.play_menu.show_mode(ui.PLAY_MENU.Mode.HOME)
			get_viewport().set_input_as_handled()
		return
	# B on the start and victory screens: who is a bot (none, P2, P1, both).
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_B and ui.bot_ready and not players[0].mouse_controls:
		var order := [[false, false], [false, true], [true, false], [true, true]]
		var at := 2 * int(bots[0]) + int(bots[1])
		bots.assign(order[posmod(at + 1, order.size())])
		ui.play_menu.shared_bots.assign(bots)
		ui.refresh_picks()
		get_viewport().set_input_as_handled()
		return
	var setup_mode := ui.PLAY_MENU.Mode.PVE if ui.victory and players[0].mouse_controls else ui.PLAY_MENU.Mode.SHARED
	# Map select on the start and victory screens: M cycles the levels listed in levels/levels.gd.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		var at := LobangLevels.LIST.find(arena.level_path)
		var path := LobangLevels.LIST[posmod(at + 1, LobangLevels.LIST.size())]
		select_level(path)
		ui.play_menu.map_paths[setup_mode] = path
		ui.refresh_picks()
		get_viewport().set_input_as_handled()
		return
	# Character select on the start and victory screens: P1 A/D, P2 left/right.
	for index in range(2):
		var prefix := "p%d_" % (index + 1)
		var step := 0
		if event.is_action_pressed(prefix + "left"):
			step = -1
		elif event.is_action_pressed(prefix + "right"):
			step = 1
		if step != 0:
			picks[index] = LobangCharacters.next_kind(picks[index], step)
			ui.play_menu.character_picks[setup_mode][index] = picks[index]
			_apply_picks()
			ui.refresh_picks()
			get_viewport().set_input_as_handled()


func _apply_picks() -> void:
	for index in range(players.size()):
		players[index].apply_kind(picks[index])


func _physics_process(delta: float) -> void:
	if not playing:
		return
	if shop.cg_on():
		# A shop close-up (mech, remote, orbital strike) is playing: the match waits for it.
		shop.step_cg(delta)
		return
	if not struggle.is_empty():
		# Everything waits while the two mash it out.
		_step_struggle(delta)
		return
	switch_cooldown = maxf(0.0, switch_cooldown - delta)
	for brain in _brains:
		brain.think(delta)
	var before: Array[Vector2] = [players[0].position, players[1].position]
	for player in players:
		player.strip_dir = arena.strip_dir_at(player.position)
		player.step(delta)
	_separate_players(before)
	_stop_lunges_at_targets()

	_resolve_pending(delta)
	hazards.step(delta)
	shop.step(delta)
	var blocked: Array[Vector3] = []
	for player in players:
		blocked.append(Vector3(player.position.x, player.position.y, player.body_radius))
	for loot: LobangLoot in resources.get_children():
		if loot.carrier == null:
			blocked.append(Vector3(loot.position.x, loot.position.y, loot_radius))
	arena.step(delta, blocked)
	debris.step(delta, players, banks)
	for player in players:
		if arena.pit_at(player.position) and not player.flying:
			_drop_inventory(player, Vector2.ZERO, true)
			shop.on_fell(player)
			player.reset_at(spawns[player.player_number - 1])
			player.stun_left = 0.45
	_step_loot(delta)
	_step_items(delta)
	for index in range(players.size()):
		var player := players[index]
		if banks[index].contains_player(player) and not player.inventory.is_empty() and not shop.domed(index):
			var count := player.inventory.size()
			scores[index] += count
			_sync_rockets()
			for gold in player.inventory:
				gold.queue_free()
			player.inventory.clear()
			gold_banked.emit(player, count)
			if scores[index] >= target_score:
				playing = false
				ui.show_victory(player)
				match_over.emit(index)
				return

	while refill_requests > 0 and issued < total_gold:
		var zone_index := _refill_zones[0] if not _refill_zones.is_empty() else opening_zone
		if not _spawn_gold(zone_index, true):
			break
		refill_requests -= 1
		if not _refill_zones.is_empty():
			_refill_zones.pop_front()


func _process(delta: float) -> void:
	_sync_rockets()
	shake = move_toward(shake, 0.0, 55.0 * delta)
	camera.offset = Vector2.from_angle(randf() * TAU) * shake


## How many parts a rocket needs (the win target) and, with it, how many parts appear in a match.
func set_rocket_parts(parts: int) -> void:
	target_score = parts
	ui.target_score = target_score
	ui.play_menu.target_score = target_score
	_sync_rockets()


## Each base draws its rocket from the score (online clients get the score from snapshots, so this runs every frame).
func _sync_rockets() -> void:
	for index in range(banks.size()):
		banks[index].set_rocket(scores[index], target_score)


func select_level(path: String) -> void:
	if arena.level_path != path:
		arena.level_path = path
		arena.build()
		_on_level_built()
	ui.level_name = arena.level_name


func _start_from_setup(versus_bot: bool, level: String, characters: Array, bot_slots: Array) -> void:
	set_rocket_parts(ui.play_menu.target_score)
	select_level(level)
	picks.assign(characters)
	bots.assign(bot_slots)
	start_local_match(versus_bot)


func start_local_match(versus_bot: bool) -> void:
	players[0].mouse_controls = versus_bot
	start_match()


func _resume_match() -> void:
	for player in players:
		player.sync_charge_after_pause()
	ui.close_pause()


func return_to_menu() -> void:
	if ui.online_slot >= 0:
		online.leave_room()
		return
	ui.close_pause()
	playing = false
	struggle = {}
	struggle_last = {}
	shop.reset(false)
	_show_struggle_label()
	players[0].mouse_controls = false
	_set_up_bots(false)
	ui.show_start()


func start_match() -> void:
	ui.close_pause()
	struggle = {}
	struggle_last = {}
	_show_struggle_label()
	for container in [resources, effects, items]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	arena.reset()
	hazards.reset()
	for wall in arena.walls:
		wall.broken.connect(_on_wall_broken)
	debris.clear()
	_apply_picks()
	for index in range(players.size()):
		players[index].reset_at(spawns[index])
		scores[index] = 0
	shop.reset(shop_mode)
	_set_up_bots()
	blast_sound.stop()
	shake = 0.0
	camera.offset = Vector2.ZERO
	issued = 0
	refill_requests = 0
	_refill_zones.clear()
	# Maps with several gold zones: most of the opening gold appears in one zone picked at random, and
	# `opening_split` pieces in a random other zone (12-08: 2 + 1, so one trip can't take all three).
	opening_zone = randi() % arena.spawn_zones.size()
	opening_zone_2 = other_zone(opening_zone)
	switch_cooldown = 0.0
	pending.clear()
	ui.notice = ""
	var opening := mini(opening_loot, total_gold)
	for index in range(opening):
		_spawn_gold(opening_zone if index < opening - opening_split else opening_zone_2)
	ui.hide_overlay()
	playing = true


## Players don't collide through physics: two CharacterBody2Ds pushing on each other jittered every frame
## (12-08 playtest). After both move, any overlap is undone here instead. Whoever was moving into the other
## takes it, so walking into someone who stands still stops you and you slide round them; nobody gets shoved.
func _separate_players(before: Array[Vector2]) -> void:
	var a := players[0]
	var b := players[1]
	var offset := b.position - a.position
	var gap := a.body_radius + b.body_radius
	# A lunge moves up to ~40 px a frame, so it could jump right through the other player and get pushed out on
	# the far side (12-10: the small one went straight through the big one). If the two passed each other this
	# frame, roll both back along their paths to the moment they touched, as the hit lab does.
	var was := before[1] - before[0]
	var moved := offset - was
	var mm := moved.length_squared()
	if offset.dot(was) < 0.0 and mm > 0.001:
		var closest := clampf(-was.dot(moved) / mm, 0.0, 1.0)
		if (was + moved * closest).length() < gap:
			var qb := 2.0 * was.dot(moved)
			var qc := was.length_squared() - gap * gap
			var t := clampf((-qb - sqrt(maxf(qb * qb - 4.0 * mm * qc, 0.0))) / (2.0 * mm), 0.0, 1.0)
			a.position = before[0] + (a.position - before[0]) * t
			b.position = before[1] + (b.position - before[1]) * t
			return
	var dist := offset.length()
	if dist >= gap:
		return
	var normal := offset / dist if dist > 0.001 else Vector2.RIGHT
	var overlap := gap - dist
	var into_a := maxf(0.0, (a.position - before[0]).dot(normal))
	var into_b := maxf(0.0, (b.position - before[1]).dot(-normal))
	var share_a := 0.5 if into_a + into_b < 0.001 else into_a / (into_a + into_b)
	# A wall can stop one of them; the other then takes the rest.
	var left := _shift(a, -normal * overlap * share_a)
	left = _shift(b, normal * (overlap * (1.0 - share_a) + left))
	if left > 0.01:
		_shift(a, -normal * left)


## Moves a player by `by`, stopping at walls. Returns how much of it was blocked.
func _shift(player: LobangPlayer, by: Vector2) -> float:
	if by.length() < 0.001:
		return 0.0
	var hit := player.move_and_collide(by)
	return hit.get_remainder().length() if hit != null else 0.0


func _set_up_bots(enabled := true) -> void:
	for brain in _brains:
		brain.queue_free()
	_brains.clear()
	var script: Script = load(BOT_BRAIN) if enabled and ui.bot_ready else null
	var versus_bot := players[0].mouse_controls
	for index in range(players.size()):
		var player := players[index]
		var use_bot := index == 1 if versus_bot else bots[index]
		player.is_bot = use_bot and script != null
		player.bot_move = Vector2.ZERO
		if player.is_bot:
			var brain: Node = script.new()
			brain.draw_debug = not versus_bot
			add_child(brain)
			brain.setup(self, player)
			_brains.append(brain)


## may_stick: it may appear stuck (stuck_chance); the opening drop never does.
func _spawn_gold(zone_index := 0, may_stick := false) -> bool:
	var final := issued == total_gold - 1
	zone_index = posmod(zone_index, arena.spawn_zones.size())
	var point := _free_spot_in_zone(zone_index)
	if point == Vector2.INF:
		return false
	var loot := LOOT.instantiate() as LobangLoot
	loot.position = point
	loot.origin = point
	loot.zone = zone_index
	loot.final_gold = final
	if may_stick and randf() < stuck_chance:
		loot.stuck = LobangLoot.Stuck.RUBBLE if randf() < rubble_share else LobangLoot.Stuck.GROUND
	resources.add_child(loot)
	issued += 1
	if final:
		ui.notice = "LAST PART"
	return true


## A random spot in gold zone `zone_index` where a part may appear (not in a wall, pit or home, and clear of the
## other parts, `skip` aside), or INF when none turns up.
func _free_spot_in_zone(zone_index: int, skip: LobangLoot = null) -> Vector2:
	var zone := arena.spawn_zones[posmod(zone_index, arena.spawn_zones.size())]
	for attempt in range(80):
		var point := Vector2(randf_range(zone.position.x, zone.end.x), randf_range(zone.position.y, zone.end.y))
		if not arena.can_spawn_at(point):
			continue
		var clear := true
		for loot: LobangLoot in resources.get_children():
			if loot != skip and not loot.is_queued_for_deletion() and loot.position.distance_to(point) < 40.0:
				clear = false
				break
		if clear:
			return point
	return Vector2.INF


func _step_loot(delta: float) -> void:
	for loot: LobangLoot in resources.get_children():
		if loot.is_queued_for_deletion():
			continue
		loot.reveal_left = maxf(0.0, loot.reveal_left - delta)
		loot.tick_locks(delta)
		if loot.stuck != LobangLoot.Stuck.NONE:
			_step_stuck(loot, delta)
			loot.queue_redraw()
			continue
		if loot.carrier != null:
			loot.position = loot.carrier.position
			loot.fly_to = null
		else:
			_magnet_pull(loot, delta)
			_move_loot(loot, delta)
			if loot.fly_to != null:
				_fly_loot(loot, delta)
			elif arena.pit_at(loot.position):
				_recover_loot(loot, lava_respawn_elsewhere)
		if not loot.refill_triggered and loot.position.distance_to(loot.origin) > 22.0:
			_mark_moved(loot)
		if loot.carrier == null and loot.reveal_left <= 0.0:
			var closest: LobangPlayer
			for player in players:
				if player.inventory.size() < carry_limit and not _in_any_bank(player) and loot.can_pick_up(player):
					if closest == null or player.position.distance_to(loot.position) < closest.position.distance_to(loot.position):
						closest = player
			if closest != null:
				loot.carrier = closest
				closest.inventory.append(loot)
				loot.hide()
				_mark_moved(loot)
				gold_picked.emit(closest, loot)
		loot.queue_redraw()


## A stuck part doesn't move, and its progress slips back while nobody taps. One that a wall has grown over comes
## unstuck (it would be out of reach for good), and the usual rules push it out.
func _step_stuck(loot: LobangLoot, delta: float) -> void:
	loot.velocity = Vector2.ZERO
	for wall: Rect2 in arena.solid_rects():
		if wall.grow(10).has_point(loot.position):
			loot.stuck = LobangLoot.Stuck.NONE
			loot.mash = 0.0
			return
	if loot.mash <= 0.0:
		return
	loot.mash_idle += delta
	if loot.mash_idle >= mash_decay_wait:
		loot.mash_idle -= mash_decay_step
		loot.mash = maxf(0.0, loot.mash - 1.0 / _taps_needed(loot.mash_by, loot))
		if loot.mash < 0.001:
			loot.mash = 0.0


## Taps `player` needs for the whole of `loot` (its kind's mash_needed, more under rubble).
func _taps_needed(player: LobangPlayer, loot: LobangLoot) -> float:
	var need := float(player.mash_needed) if player != null else 8.0
	return need * (rubble_mash if loot.stuck == LobangLoot.Stuck.RUBBLE else 1.0)


## The stuck part `player` would pull at with a tap now: the nearest one within mash_reach of their edge that they
## face (or are standing on), or null. Not from inside a bank, while stunned or during a struggle.
func mash_target(player: LobangPlayer) -> LobangLoot:
	if not playing or not struggle.is_empty() or player.stun_left > 0.0 or _in_any_bank(player):
		return null
	var best: LobangLoot = null
	var best_d := INF
	for loot: LobangLoot in resources.get_children():
		if loot.stuck == LobangLoot.Stuck.NONE or loot.carrier != null or loot.reveal_left > 0.0 or loot.is_queued_for_deletion():
			continue
		var to := loot.position - player.position
		var d := to.length()
		if d > player.body_radius + mash_reach:
			continue
		if d > player.body_radius + 4.0 and player.facing.dot(to / d) < 0.3:
			continue
		if d < best_d:
			best_d = d
			best = loot
	return best


func _on_mashed(player: LobangPlayer, part: Node) -> void:
	var loot := part as LobangLoot
	if loot == null or loot.stuck == LobangLoot.Stuck.NONE or not playing:
		return
	loot.mash = minf(1.0, loot.mash + 1.0 / _taps_needed(player, loot))
	loot.mash_by = player
	loot.mash_idle = 0.0
	loot.mash_taps += 1
	var freed := loot.mash >= 0.999
	if freed:
		_free_part(loot, player)
	part_mashed.emit(player, loot, freed)


## The last tap: out of the ground it goes straight to `player` (when they have room); out of the rubble (or when
## their hands are full) it is an ordinary loose part again, sliding out to their feet.
func _free_part(loot: LobangLoot, player: LobangPlayer) -> void:
	var was := loot.stuck
	loot.stuck = LobangLoot.Stuck.NONE
	loot.mash = 0.0
	loot.reveal_left = 0.0
	loot.velocity = Vector2.ZERO
	if was == LobangLoot.Stuck.GROUND and player.inventory.size() < carry_limit and not _in_any_bank(player):
		loot.carrier = player
		player.inventory.append(loot)
		loot.hide()
		_mark_moved(loot)
		gold_picked.emit(player, loot)
	else:
		# It slides out to the tapper's feet (a big one taps from further off than it can pick up from).
		var gap := loot.position.distance_to(player.position) - LobangLoot.REACH * 0.6
		if gap > 0.0:
			loot.velocity = loot.position.direction_to(player.position) * sqrt(780.0 * gap)


## MAGNET item: loose gold within reach (and in plain view) slides toward the player. Not while they stand in a bank.
func _magnet_pull(loot: LobangLoot, delta: float) -> void:
	if loot.reveal_left > 0.0:
		return
	for player in players:
		if player.magnet_left <= 0.0 or _in_any_bank(player) or player.inventory.size() >= carry_limit:
			continue
		if loot.position.distance_to(player.position) > player.magnet_radius or not _clear_line(loot.position, player.position):
			continue
		loot.velocity = loot.velocity.move_toward(loot.position.direction_to(player.position) * magnet_pull, 1500.0 * delta)
		loot.fly_to = player
		loot.fly_left = 0.2
		return


## A part a magnet pulled flies over lava (user 12-12): over a pit it keeps coming to whoever pulled it, and only
## after 3 s stuck over lava (a wall in the way) does it fall in.
func _fly_loot(loot: LobangLoot, delta: float) -> void:
	loot.fly_left = maxf(0.0, loot.fly_left - delta)
	if arena.pit_at(loot.position):
		loot.fly_over += delta
		if is_instance_valid(loot.fly_to) and loot.fly_over < 3.0:
			var pull := loot.position.direction_to(loot.fly_to.position) * maxf(magnet_pull, 300.0)
			loot.velocity = loot.velocity.move_toward(pull, 2400.0 * delta)
			return
		loot.fly_to = null
		loot.fly_over = 0.0
		_recover_loot(loot, lava_respawn_elsewhere)
		return
	if loot.fly_left <= 0.0:
		loot.fly_to = null
		loot.fly_over = 0.0


## A broken crate drops an item where it stood.
func _drop_item(at: Vector2, breaker: LobangPlayer) -> LobangItem:
	var item := LobangItem.new()
	item.kind = roll_item(breaker)
	item.position = at
	item.life_left = item_life
	items.add_child(item)
	return item


## Which item a crate drops: strong (FULL or SHIELD) is likelier the further behind the one who broke it is.
func roll_item(breaker: LobangPlayer) -> int:
	var pool := LobangItem.STRONG if randf() < strong_chance(breaker) else LobangItem.WEAK
	return pool[randi() % pool.size()]


func strong_chance(breaker: LobangPlayer) -> float:
	if breaker == null:
		return strong_even
	var index := players.find(breaker)
	var behind := scores[1 - index] - scores[index]
	if behind < 0:
		return strong_leading
	return minf(strong_max, strong_even + strong_per_gold * behind)


func _step_items(delta: float) -> void:
	for item: LobangItem in items.get_children():
		if item.is_queued_for_deletion():
			continue
		item.reveal_left = maxf(0.0, item.reveal_left - delta)
		item.life_left -= delta
		if item.life_left <= 0.0:
			item.queue_free()
			continue
		var closest: LobangPlayer
		for player in players:
			if item.can_pick_up(player) and (closest == null or player.position.distance_to(item.position) < closest.position.distance_to(item.position)):
				closest = player
		if closest != null:
			closest.take_item(item.kind)
			item_picked.emit(closest, item.kind)
			item.queue_free()
			continue
		item.queue_redraw()


func _mark_moved(loot: LobangLoot) -> void:
	if not loot.refill_triggered:
		loot.refill_triggered = true
		refill_requests += 1
		# The refill appears in a random gold zone other than this one (user 12-08: not always the next corner).
		# With two zones that is always the other end; with one zone it is the same zone.
		_refill_zones.append(other_zone(loot.zone))


## A random gold zone other than `zone` (the same zone when the map has only one).
func other_zone(zone: int) -> int:
	var count := arena.spawn_zones.size()
	if count <= 1:
		return 0
	var pick := randi() % (count - 1)
	return pick if pick < posmod(zone, count) else pick + 1


func _move_loot(loot: LobangLoot, delta: float) -> void:
	_slide_off_low_walls(loot)
	var bounds := arena.floor_rect.grow(-11)
	var belt := arena.belt_dir_at(loot.position) * belt_speed if loot.reveal_left <= 0.0 else Vector2.ZERO
	var next := loot.position + (loot.velocity + belt) * delta
	var limited := next.clamp(bounds.position, bounds.end)
	if limited.x != next.x:
		loot.velocity.x *= -0.78
	if limited.y != next.y:
		loot.velocity.y *= -0.78
	for wall: Rect2 in arena.solid_rects():
		var hitbox := wall.grow(10)
		if hitbox.has_point(limited):
			if hitbox.has_point(Vector2(limited.x, loot.position.y)):
				limited.x = loot.position.x
				loot.velocity.x *= -0.78
			else:
				limited.y = loot.position.y
				loot.velocity.y *= -0.78
	limited = _keep_out_of_banks(loot, limited)
	loot.position = limited
	loot.velocity = loot.velocity.move_toward(Vector2.ZERO, 390.0 * delta)


## Gold slides over low walls (serving hatches) but never comes to rest on a thick one: a big character standing
## against it couldn't reach it, and a match stalled at 4:4 that way (12-08, map thread). On a low wall too thick for
## every character to reach the middle from either side, slow gold drifts off across it to the nearer side whose
## floor is clear (the other side if that one is blocked). Thin ones keep it: it can be picked up from both sides.
func _slide_off_low_walls(loot: LobangLoot) -> void:
	if loot.velocity.length() >= low_wall_drift:
		return
	var biggest := 0.0
	for data: Dictionary in LobangCharacters.DATA.values():
		biggest = maxf(biggest, data.radius)
	for wall: Rect2 in arena.low_rects():
		if not wall.has_point(loot.position):
			continue
		var across := Vector2.RIGHT if wall.size.x < wall.size.y else Vector2.DOWN
		var axis := 0 if across.x != 0.0 else 1
		if wall.size[axis] * 0.5 + biggest <= LobangLoot.REACH:
			return
		var near := -1.0 if loot.position[axis] - wall.position[axis] < wall.end[axis] - loot.position[axis] else 1.0
		var options := [near, -near]
		var pick := near
		for side: float in options:
			var spot := loot.position
			spot[axis] = (wall.end[axis] if side > 0.0 else wall.position[axis]) + side * loot_radius
			if _gold_spot_clear(spot):
				pick = side
				break
		loot.velocity = across * pick * low_wall_drift
		return


## Loose gold never enters a bank (12-08: banks can sit anywhere, not only at the two ends).
## Gold arriving from outside stops at the side it came in from and bounces back. Gold that is already
## inside (dropped there) leaves by the nearest clear spot just outside the bank: not in a wall, not in
## the other bank, on the floor. With no clear spot it goes back to where it appeared.
func _keep_out_of_banks(loot: LobangLoot, next: Vector2) -> Vector2:
	for bank in banks:
		var zone := bank.area_rect().grow(loot_radius)
		if not zone.has_point(next):
			continue
		if not zone.has_point(loot.position):
			# Came in from outside: the side it crossed is the one it is furthest beyond.
			var best: Array = []
			var best_cost := INF
			for side in [[0, zone.position.x, -1.0], [0, zone.end.x, 1.0], [1, zone.position.y, -1.0], [1, zone.end.y, 1.0]]:
				var coord: float = loot.position.x if side[0] == 0 else loot.position.y
				var cost: float = (side[1] - coord) * side[2]
				if cost < best_cost:
					best_cost = cost
					best = side
			var stop := next
			stop[best[0]] = best[1] + best[2] * 0.5
			if not _gold_spot_clear(stop):
				stop = loot.position
			next = stop
			var speed: float = loot.velocity[best[0]]
			loot.velocity[best[0]] = best[2] * absf(speed) * 0.78
			continue
		var exit := _nearest_exit(zone, next)
		if exit.is_empty():
			_recover_loot(loot)
			return loot.origin
		next = exit.point
		var outward: Vector2 = exit.normal
		var along := loot.velocity.dot(outward)
		loot.velocity += outward * (maxf(absf(along), 60.0) - along)
	return next


## Nearest clear spot just outside `zone` (searched along all four sides), with the side's outward normal.
func _nearest_exit(zone: Rect2, from: Vector2) -> Dictionary:
	var found := {}
	var best := INF
	var step := 6.0
	for side in [[Vector2(zone.position.x, 0), Vector2.LEFT], [Vector2(zone.end.x, 0), Vector2.RIGHT], [Vector2(0, zone.position.y), Vector2.UP], [Vector2(0, zone.end.y), Vector2.DOWN]]:
		var normal: Vector2 = side[1]
		var vertical := normal.x != 0.0
		var lo := zone.position.y if vertical else zone.position.x
		var hi := zone.end.y if vertical else zone.end.x
		var t := lo
		while t <= hi:
			var point := Vector2(side[0].x, t) if vertical else Vector2(t, side[0].y)
			point += normal * 0.5
			var cost := from.distance_squared_to(point)
			if cost < best and _gold_spot_clear(point):
				best = cost
				found = {"point": point, "normal": normal}
			t += step
	return found


func _gold_spot_clear(point: Vector2) -> bool:
	if not arena.floor_rect.grow(-loot_radius).has_point(point):
		return false
	for wall: Rect2 in arena.solid_rects():
		if wall.grow(10).has_point(point):
			return false
	for bank in banks:
		if bank.area_rect().grow(loot_radius).has_point(point):
			return false
	return true


func _in_any_bank(player: LobangPlayer) -> bool:
	for bank in banks:
		if bank.contains_player(player):
			return true
	return false


## Puts a lost part back: where it first appeared, or with `elsewhere` (it fell into lava) at a free spot in another
## gold zone, picked at random, which becomes its new starting spot (a new spot in the same zone on a map with only
## one). A part that didn't come from a gold zone (one a script put down, as in the tutorial) goes back to its spot.
func _recover_loot(loot: LobangLoot, elsewhere := false) -> void:
	var lost_at := loot.position
	var point := loot.origin
	var zone_count := arena.spawn_zones.size()
	if elsewhere and zone_count > 0 and arena.spawn_zones[posmod(loot.zone, zone_count)].grow(1.0).has_point(loot.origin):
		var zone := other_zone(loot.zone)
		var spot := _free_spot_in_zone(zone, loot)
		if spot != Vector2.INF:
			point = spot
			loot.zone = zone
			loot.origin = spot
	loot.position = point
	loot.velocity = Vector2.ZERO
	loot.fly_to = null
	loot.fly_over = 0.0
	loot.reveal_left = 1.0
	gold_respawned.emit(loot, lost_at)


## count 0 drops everything; otherwise only the last `count` pieces picked up.
## scatter: the pieces fly out in different directions around the player (a BANG or ram hit), not along `toward`.
## attacker: who knocked them off (null for a misfire); see drop_lockout.
func _drop_inventory(player: LobangPlayer, toward: Vector2, recover := false, count := 0, scatter := false, attacker: LobangPlayer = null) -> void:
	var keep := 0 if count <= 0 else maxi(0, player.inventory.size() - count)
	var spin := randf() * TAU
	for index in range(keep, player.inventory.size()):
		var loot := player.inventory[index] as LobangLoot
		loot.carrier = null
		loot.position = player.position
		loot.blocked_player = player
		for other in players:
			var wait := drop_lockout if other == player else (drop_lock_attacker if other == attacker else drop_lock_others)
			loot.lock_player(other.player_number - 1, 0.0 if recover else wait)
		if scatter:
			var share := TAU / float(player.inventory.size() - keep)
			loot.velocity = Vector2.from_angle(spin + share * (index - keep) + randf_range(-0.35, 0.35)) * randf_range(scatter_speed * 0.75, scatter_speed)
		else:
			loot.velocity = toward.rotated((index - 1) * 0.19)
		loot.show()
		if recover:
			_recover_loot(loot, lava_respawn_elsewhere)
	var dropped := player.inventory.size() - keep
	player.inventory.resize(keep)
	if dropped > 0 and not recover:
		gold_knocked_loose.emit(player, dropped)


func _on_detonated(player: LobangPlayer, power: float, overcharged: bool, perfect: bool, facing: Vector2) -> void:
	var travelled := clampf((player.position - player.lunge_from).dot(facing), 0.0, player.lunge_distance(player.full_charge_time) + player.ram_push * 2.0)
	var shot := {"player": player, "point": player.position, "power": power, "perfect": perfect, "facing": facing, "left": clash_window, "back": travelled,
		"planned": player.lunge_planned}
	if overcharged:
		_drop_inventory(player, Vector2.ZERO)
		# Only the one who held too long is hit (stunned, parts dropped), so the burst is drawn round them, not as a
		# full-size BANG ring (user 12-11: what it showed and what it did didn't match).
		_visual_blast(player.position, player.body_radius * 2.0, Color("#ff635e"), "MISFIRE!")
		return
	if not struggle.is_empty():
		return
	if _clash_head_on(shot):
		return
	# Every BANG lands right away. No CLASH defence any more (user 12-08): when the other player's BANG
	# went off within clash_window and the two strips overlap, both land and the two are knocked apart.
	_fire(shot)
	if not struggle.is_empty():
		return
	for rival in pending:
		var other: LobangPlayer = rival.player
		if other == player:
			continue
		if not _strips_meet(_strip(shot), _strip(rival)):
			continue
		pending.erase(rival)
		_knock_apart(player, other)
		return
	pending.append(shot)


## User 12-11: a lunge stops when it reaches the other player inside its strip (or its edge band), even off-centre,
## and the BANG goes off right there, instead of carrying the attacker on past them to the end of the strip.
func _stop_lunges_at_targets() -> void:
	for player in players:
		var shot := _dash_shot(player)
		if shot.is_empty():
			continue
		var area := _strip(shot)
		var facing: Vector2 = shot.facing
		for other in players:
			if other == player or banks[other.player_number - 1].contains_player(other):
				continue
			if not _reaches(area, other.position, other.body_radius):
				if not (_can_struggle(player, shot.power, shot.perfect) and _reaches(widened(area, edge_margin), other.position, other.body_radius)):
					continue
			var touch := player.body_radius + other.body_radius
			var ahead := (other.position - player.position).dot(facing)
			if ahead <= touch + 1.0 and ahead > -touch:
				# A lunge moves ~30 px a frame: step back to where it first came level (ground it just crossed).
				if ahead < touch:
					player.position -= facing * minf(touch - ahead, player.lunge_velocity.length() / Engine.physics_ticks_per_second)
				# User 12-11: the hit strip stops there too (it reaches just past them), it doesn't run on along the
				# rest of the planned path.
				player.lunge_planned = maxf((player.position - player.lunge_from).dot(facing), 0.0)
				player.end_lunge()
				break


## Recent BANGs, kept for clash_window so a BANG from the other player can meet them.
func _resolve_pending(delta: float) -> void:
	for index in range(pending.size() - 1, -1, -1):
		pending[index].left -= delta
		if pending[index].left <= 0.0:
			pending.remove_at(index)


## The BANG `player` is dashing out, as a shot from where they are now (empty when not dashing).
func _dash_shot(player: LobangPlayer) -> Dictionary:
	var q := player.dashing_shot()
	if q.is_empty():
		return {}
	var travelled := clampf((player.position - player.lunge_from).dot(q.facing), 0.0, player.lunge_planned + player.ram_push * 2.0)
	return {"player": player, "point": player.position, "power": q.power, "perfect": q.perfect, "facing": q.facing,
		"back": travelled, "planned": player.lunge_planned}


func _strong_shot(shot: Dictionary) -> bool:
	var player: LobangPlayer = shot.player
	return shot.perfect or shot.power >= player.medium_power


## `shot` just went off: if the other player is dashing out a BANG that meets it, start a head-on struggle.
func _clash_head_on(shot: Dictionary) -> bool:
	var player: LobangPlayer = shot.player
	for other in players:
		if other == player:
			continue
		var rival := _dash_shot(other)
		if rival.is_empty() or not _can_clash(shot, rival):
			continue
		if not _strips_meet(_strip(shot), _strip(rival)) or not _clear_line(player.position, other.position):
			continue
		_start_clash(shot, rival)
		return true
	return false


func _can_clash(a: Dictionary, b: Dictionary) -> bool:
	var pa: LobangPlayer = a.player
	var pb: LobangPlayer = b.player
	return clash_struggles and struggle.is_empty() and not online.captures_input() and _strong_shot(a) and _strong_shot(b) \
		and not banks[pa.player_number - 1].contains_player(pa) and not banks[pb.player_number - 1].contains_player(pb)


## Head-on: `a`'s BANG still hits walls, crates and loose parts; neither hits the other player yet.
func _start_clash(a: Dictionary, b: Dictionary) -> void:
	var pa: LobangPlayer = a.player
	var pb: LobangPlayer = b.player
	_fire(a, false)
	# Shoulder to shoulder, not one on top of the other (a ram meets them at touching distance).
	var dir := pa.position.direction_to(pb.position)
	if dir == Vector2.ZERO:
		dir = a.facing
	var need := pa.body_radius + pb.body_radius + clash_gap - pa.position.distance_to(pb.position)
	if need > 0.0:
		pa.move_and_collide(-dir * need * 0.5)
		pb.move_and_collide(dir * need * 0.5)
	var area_b := _strip(b)
	_start_struggle(pa, pb, _strip(a), a.power, a.perfect, _force(pa, a.power, a.perfect), {
		"clash": true, "b_area": area_b, "b_power": b.power, "b_perfect": b.perfect, "b_force": _force(pb, b.power, b.perfect)})


func _on_slammed(player: LobangPlayer, collider: Object, point: Vector2, normal: Vector2, speed: float) -> void:
	slams += 1
	player.receive_bang(Vector2.ZERO, slam_stun, true)
	var broke := false
	if collider is LobangWall and (collider as LobangWall).breakable():
		_breaker = player.knocked_by
		broke = (collider as LobangWall).take_hit(1, 2 if speed >= slam_hard else 1, point - normal * 4.0)
		_breaker = null
		shake = maxf(shake, 6.0)
	if not broke:
		# The wall held: they stop against it instead of grinding along it.
		player.knockback = player.knockback.slide(normal) * 0.3


func _force(player: LobangPlayer, power: float, perfect: bool) -> float:
	return lerpf(player.min_knockback, player.max_knockback, power) * (1.26 if perfect else 1.0)


func _knock_apart(a: LobangPlayer, b: LobangPlayer) -> void:
	var dir := a.position.direction_to(b.position)
	if dir == Vector2.ZERO:
		dir = a.facing
	a.knocked_by = b
	b.knocked_by = a
	if not banks[a.player_number - 1].contains_player(a):
		a.receive_bang(-dir * clash_knock, 0.0, true)
	if not banks[b.player_number - 1].contains_player(b):
		b.receive_bang(dir * clash_knock, 0.0, true)
	shake = maxf(shake, 8.0)
	_visual_blast(a.position.lerp(b.position, 0.5), 72.0, Color("#bcefff"), "CLASH!")


## Wall hits a BANG counts for: light and medium count once, full and PERFECT count twice.
static func wall_counts(power: float, perfect: bool) -> int:
	return 2 if perfect or power >= 1.0 else 1


## hit_players false: walls, crates, barrels and loose parts only (a head-on struggle starts instead).
func _fire(shot: Dictionary, hit_players := true) -> void:
	var player: LobangPlayer = shot.player
	var power: float = shot.power
	var perfect: bool = shot.perfect
	var area := _strip(shot)
	var force := _force(player, power, perfect)
	shop.on_bang(player, area)
	_visual_blast(area.point, blast_size(power), Color("#80edff") if perfect else Color("#ffd45d"), "PERFECT!" if perfect else "BANG!", area.facing, Vector3(area.back, area.tip, area.width))
	_launch_loose(area, force)
	for opponent in players:
		if not hit_players:
			break
		if opponent == player or banks[opponent.player_number - 1].contains_player(opponent):
			continue
		if not _reaches(area, opponent.position, opponent.body_radius):
			if _can_struggle(player, power, perfect) and _reaches(widened(area, edge_margin), opponent.position, opponent.body_radius) and not opponent.try_block({"edge": true}):
				_start_struggle(player, opponent, area, power, perfect, force)
			continue
		if opponent.try_block({"power": power, "perfect": perfect, "from": player.position, "by": player}):
			continue
		var stun := player.hit_stun_duration if perfect or (power >= player.medium_power and power < 1.0) else 0.0
		# Knock-back grows with the charge (user 12-12): tap < medium < full < PERFECT. A medium BANG used to stun
		# without pushing at all, so it moved them less than a tap. The robot's tap is scaled by the root of its
		# hit_force only (its tap threw people too far).
		var push := 0.0
		var mult := player.hit_force
		if perfect or power >= 1.0:
			push = force
		elif power < player.medium_power:
			push = tap_push
			mult = sqrt(player.hit_force)
		else:
			push = maxf(tap_push * medium_push, force * 0.7)
		var impulse := _push_dir(area, opponent.position) * push * mult
		opponent.knocked_by = player
		opponent.receive_bang(impulse, stun, perfect or power < player.medium_power)
		# strong: a stun or a real throw (the hit camera); a tap's shove isn't one.
		player_hit.emit(player, opponent, power, perfect, stun > 0.0 or perfect or power >= 1.0)
		# Heavy only loses one piece to a tap or medium BANG (user 12-08); full and PERFECT knock everything loose.
		var drop := 0 if perfect or power >= 1.0 else opponent.light_hit_drop
		# The gold scatters around the one who was hit (user 12-08); it no longer flies to the attacker.
		_drop_inventory(opponent, Vector2.ZERO, false, drop, true, player)
		player.boost_left = 0.7 * player.hit_reward
	_breaker = player
	_hit_walls(area, 1, player.wall_damage(power, perfect))
	_hit_switch(area)
	_trigger_barrels(area)
	_breaker = null


## How big a BANG looks and sounds (screen shake, sound pitch, the art skin's S/M/L words): the old blast radius.
static func blast_size(power: float) -> float:
	return lerpf(65.0, 180.0, clampf(power, 0.0, 1.0))


## The strip a BANG hits (user 12-09): along `facing`, `width` wide, from `back` behind `point` (where the lunge
## started) to the planned end of the lunge plus player.strip_reach. When a wall or hatch stopped the lunge short,
## the rest of the strip still counts (walls block it through _reaches; hatches don't).
## A shot without "back" (tests) is a BANG released at `point` that hasn't moved yet: the whole planned lunge is ahead.
func _strip(shot: Dictionary) -> Dictionary:
	var player: LobangPlayer = shot.player
	var power: float = shot.power
	var back: float = shot.get("back", 0.0)
	var planned: float = shot.get("planned", player.lunge_distance(power * player.full_charge_time))
	var tip := maxf(planned - back, 0.0) + player.strip_reach(power)
	return {"point": shot.point, "facing": shot.facing, "back": back, "tip": tip, "width": player.bang_width, "side_push": player.side_push}


## The same strip `margin` wider on each side (the edge band for struggles).
static func widened(area: Dictionary, margin: float) -> Dictionary:
	var wide := area.duplicate()
	wide.width = area.width + margin * 2.0
	return wide


func _can_struggle(attacker: LobangPlayer, power: float, perfect: bool) -> bool:
	return edge_struggles and struggle.is_empty() and (perfect or power >= attacker.medium_power) and not online.captures_input()


func _start_struggle(attacker: LobangPlayer, victim: LobangPlayer, area: Dictionary, power: float, perfect: bool, force: float, extra := {}) -> void:
	for who in [attacker, victim]:
		who.cancel_inputs()
		who.cancel_lunge()
		who.knockback = Vector2.ZERO
	var rates := [0.0, 0.0]
	for side in 2:
		rates[side] = randf_range(bot_mash.x, bot_mash.y)
	struggle = {"attacker": attacker, "victim": victim, "area": area, "power": power, "perfect": perfect, "force": force,
		"t": -struggle_intro, "tug": 0.0, "presses": [0, 0], "bot_rate": rates, "bot_acc": [0.0, 0.0], "clash": false}
	struggle.merge(extra, true)
	_show_struggle_label()
	struggle_started.emit(attacker, victim)


## One BANG press in the struggle: side 0 = attacker, 1 = the one hit. Presses during the intro don't count.
func struggle_press(side: int) -> void:
	if struggle.is_empty() or struggle.t < 0.0:
		return
	struggle.presses[side] += 1
	struggle.tug = clampf(struggle.tug + (struggle_step if side == 0 else -struggle_step), -1.0, 1.0)


func _step_struggle(delta: float) -> void:
	struggle.t += delta
	if struggle.t >= 0.0:
		for side in 2:
			var who: LobangPlayer = struggle.attacker if side == 0 else struggle.victim
			if not who.is_bot:
				continue
			struggle.bot_acc[side] += delta * struggle.bot_rate[side]
			while struggle.bot_acc[side] >= 1.0 and not struggle.is_empty():
				struggle.bot_acc[side] -= 1.0
				struggle_press(side)
	_show_struggle_label()
	if absf(struggle.tug) >= 1.0 or struggle.t >= struggle_time:
		_end_struggle()


func _end_struggle() -> void:
	var s := struggle
	struggle = {}
	struggle_last = s
	_show_struggle_label()
	var attacker: LobangPlayer = s.attacker
	var victim: LobangPlayer = s.victim
	# Presses move the tug in equal steps, so a draw sits at 0 give or take rounding.
	var won: bool = s.tug > 0.001
	for who in [attacker, victim]:
		who.sync_charge_after_pause()
	if s.clash:
		# Head-on: whoever pulled the tug their way lands their own BANG; a draw is the old CLASH.
		if absf(s.tug) <= 0.001:
			_knock_apart(attacker, victim)
			struggle_ended.emit(attacker, victim, false)
			return
		var winner: LobangPlayer = attacker if won else victim
		var loser: LobangPlayer = victim if won else attacker
		s.winner = winner
		if not loser.try_block():
			_crush(winner, loser, s.area if won else s.b_area, s.force if won else s.b_force, s.power if won else s.b_power,
				s.perfect if won else s.b_perfect)
		struggle_ended.emit(winner, loser, true)
		return
	if won:
		_crush(attacker, victim, s.area, s.force, s.power, s.perfect)
	else:
		var area: Dictionary = s.area
		var side: Vector2 = (area.facing as Vector2).orthogonal()
		var off: float = (victim.position - (area.point as Vector2)).dot(side)
		victim.knockback = _dodge_hop(victim, side * (signf(off) if off != 0.0 else 1.0))
	struggle_ended.emit(attacker, victim, won)


## A lucky dodge must not end in a lava pit (found 12-11 checking the hits): hop away from the strip unless that side
## is a pit, then hop the other way; if both sides are pits, hop only as far as is safe.
func _dodge_hop(victim: LobangPlayer, dir: Vector2) -> Vector2:
	var decel := maxf(victim.knockback_deceleration, 1.0)
	var reach := dodge_hop * dodge_hop / (2.0 * decel) + 6.0
	var safe := func(d: Vector2) -> float:
		var step := 3.0
		var go := step
		while go <= reach:
			if arena.pit_at(victim.position + d * go):
				return maxf(0.0, go - step - 6.0)
			go += step
		return reach
	var ahead: float = safe.call(dir)
	if ahead < reach:
		var back: float = safe.call(-dir)
		if back > ahead:
			dir = -dir
			ahead = back
	if ahead >= reach:
		return dir * dodge_hop
	return dir * sqrt(2.0 * decel * ahead)


## The struggle's winning hit: struggle_knock x the push, at least struggle_stun, every part drops.
func _crush(attacker: LobangPlayer, victim: LobangPlayer, area: Dictionary, force: float, power: float, perfect: bool) -> void:
	var impulse := _push_dir(area, victim.position) * force * attacker.hit_force * struggle_knock
	victim.knocked_by = attacker
	victim.receive_bang(impulse, maxf(struggle_stun, attacker.hit_stun_duration), true)
	player_hit.emit(attacker, victim, power, perfect, true)
	_drop_inventory(victim, Vector2.ZERO, false, 0, true, attacker)
	attacker.boost_left = 0.7 * attacker.hit_reward
	shake = maxf(shake, 12.0)


## Graybox only (the art build hides this UI and draws its own): who is mashing and the tug.
func _show_struggle_label() -> void:
	if _struggle_label == null:
		_struggle_label = Label.new()
		_struggle_label.name = "StruggleLabel"
		_struggle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_struggle_label.position = Vector2(340, 96)
		_struggle_label.size = Vector2(600, 40)
		_struggle_label.add_theme_font_size_override("font_size", 26)
		ui.add_child(_struggle_label)
	_struggle_label.visible = not struggle.is_empty()
	if struggle.is_empty():
		return
	var a: LobangPlayer = struggle.attacker
	var at := int(round((float(struggle.tug) + 1.0) * 5.0))
	var bar := "#".repeat(at) + "|" + "-".repeat(10 - at)
	_struggle_label.text = ("GET READY..." if struggle.t < 0.0 else "MASH BANG!") + "   P%d %s P%d" % [a.player_number, bar, struggle.victim.player_number]


## A round blast (barrels): everything within `radius` of `point`.
static func _round(point: Vector2, radius: float) -> Dictionary:
	return {"point": point, "radius": radius}


## True when a body of `target_radius` at `target` is inside the blast area (strip or round) and no wall stands
## between it and the blast (for a strip: from the nearest point of the lunge path, or from where the lunge stopped).
func _reaches(area: Dictionary, target: Vector2, target_radius: float) -> bool:
	var point: Vector2 = area.point
	if area.has("radius"):
		var reach: float = area.radius + target_radius
		return point.distance_squared_to(target) <= reach * reach and _clear_line(point, target)
	var facing: Vector2 = area.facing
	var back: float = area.back
	var tip: float = area.tip
	var width: float = area.width
	var local: Vector2 = target - point
	var along: float = local.dot(facing)
	var across: float = absf(local.dot(facing.orthogonal()))
	var dx: float = maxf(0.0, maxf(-back - along, along - tip))
	var dy: float = maxf(0.0, across - width * 0.5)
	if dx * dx + dy * dy > target_radius * target_radius:
		return false
	return _clear_line(point + facing * clampf(along, -back, 0.0), target)


## Which way the blast throws something at `target`: away from a round blast's centre; along a strip, plus side_push
## away from its middle line.
func _push_dir(area: Dictionary, target: Vector2) -> Vector2:
	var point: Vector2 = area.point
	if area.has("radius"):
		return point.direction_to(target)
	var facing: Vector2 = area.facing
	var side: Vector2 = facing.orthogonal()
	var offset: float = (target - point).dot(side)
	var width: float = area.width
	var push: float = area.side_push
	var weight: float = clampf(absf(offset) / maxf(width * 0.5, 1.0), 0.0, 1.0)
	return (facing + side * signf(offset) * push * weight).normalized()


## Two strips overlap (for the knock-apart when two BANGs meet).
static func _strips_meet(a: Dictionary, b: Dictionary) -> bool:
	var a_from: Vector2 = a.point - a.facing * a.back
	var a_to: Vector2 = a.point + a.facing * a.tip
	var b_from: Vector2 = b.point - b.facing * b.back
	var b_to: Vector2 = b.point + b.facing * b.tip
	var closest := Geometry2D.get_closest_points_between_segments(a_from, a_to, b_from, b_to)
	var widths: float = a.width + b.width
	return closest[0].distance_to(closest[1]) <= widths * 0.5


## True when no wall stands between the two points (walls block the shockwave).
func _clear_line(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Walls the blast reaches. A strip: every wall with a piece inside the strip that can be seen from the lunge path
## (a ray from the nearest point of the path, or from where the lunge stopped, reaches that wall first). A round
## blast: the first wall along each ray of a full circle.
func _walls_in_blast(area: Dictionary) -> Array[LobangWall]:
	var found: Array[LobangWall] = []
	var space := get_world_2d().direct_space_state
	var point: Vector2 = area.point
	if area.has("radius"):
		var radius: float = area.radius
		for index in range(wall_rays * 2):
			var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(point, point + Vector2.from_angle(TAU * index / (wall_rays * 2.0)) * radius, 1))
			var wall := hit.get("collider") as LobangWall
			if wall != null and wall.blocks() and not found.has(wall):
				found.append(wall)
		return found
	var bounds := _strip_bounds(area)
	for wall in arena.walls:
		if not wall.alive or not wall.blocks():
			continue
		for piece in wall.pieces:
			if piece.intersects(bounds) and _strip_sees(area, wall, piece):
				found.append(wall)
				break
	return found


func _strip_bounds(area: Dictionary) -> Rect2:
	var facing: Vector2 = area.facing
	var point: Vector2 = area.point
	var back: float = area.back
	var tip: float = area.tip
	var side: Vector2 = facing.orthogonal() * area.width * 0.5
	var bounds := Rect2(point - facing * back + side, Vector2.ZERO)
	for corner in [point - facing * back - side, point + facing * tip + side, point + facing * tip - side]:
		bounds = bounds.expand(corner)
	return bounds


## True when some point of `piece` inside the strip can be seen from the lunge path (the first thing a ray from the
## nearest point of the path, or from where the lunge stopped, runs into is this wall). Points every 6 px.
func _strip_sees(area: Dictionary, wall: LobangWall, piece: Rect2) -> bool:
	var space := get_world_2d().direct_space_state
	var facing: Vector2 = area.facing
	var side := facing.orthogonal()
	var point: Vector2 = area.point
	var back: float = area.back
	var tip: float = area.tip
	var half: float = area.width * 0.5 - 0.5
	var inner := piece.grow(-0.25)
	var columns := maxi(1, ceili(piece.size.x / 6.0))
	var rows := maxi(1, ceili(piece.size.y / 6.0))
	for column in range(columns):
		for row in range(rows):
			var sample := piece.position + Vector2((column + 0.5) * piece.size.x / columns, (row + 0.5) * piece.size.y / rows)
			# Pull points just outside the strip into it, so a thin overlap still counts.
			var along := clampf((sample - point).dot(facing), -back, tip)
			var across := clampf((sample - point).dot(side), -half, half)
			sample = point + facing * along + side * across
			if not inner.has_point(sample):
				continue
			var from := point + facing * minf(along, 0.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(from, sample, 1))
			if hit.get("collider") == wall:
				return true
	return false


func _hit_walls(area: Dictionary, counts: int, layers: int) -> void:
	for wall in _walls_in_blast(area):
		if wall.kind == LobangWall.Kind.SWING:
			_swing(wall)
		else:
			var point: Vector2 = area.point
			wall.take_hit(counts, layers, point)


## A blast reached a corner door: it swings to its other frame. Anyone standing where it lands is shoved out
## of the way and stunned 0.3 s (no gold lost); loose gold there is pushed out too.
func _swing(wall: LobangWall) -> void:
	var frame := arena.swing(wall)
	if not frame.has_area():
		return
	var vertical := frame.size.y > frame.size.x
	for player in players:
		if not frame.grow(player.body_radius).has_point(player.position):
			continue
		var side := signf(player.position.x - frame.get_center().x) if vertical else signf(player.position.y - frame.get_center().y)
		if side == 0.0:
			side = 1.0
		var push := Vector2(side, 0) if vertical else Vector2(0, side)
		if vertical:
			player.position.x = (frame.end.x if side > 0 else frame.position.x) + side * (player.body_radius + 1.0)
		else:
			player.position.y = (frame.end.y if side > 0 else frame.position.y) + side * (player.body_radius + 1.0)
		player.receive_bang(push * 220.0, 0.3, true)
	for loot: LobangLoot in resources.get_children():
		if loot.carrier == null and frame.grow(loot_radius).has_point(loot.position):
			var away := loot.position - frame.get_center()
			loot.velocity = (Vector2(signf(away.x), 0) if vertical else Vector2(0, signf(away.y))) * 260.0


func _hit_switch(area: Dictionary) -> void:
	if switch_cooldown > 0.0 or not arena.has_switch:
		return
	if _reaches(area, arena.switch_point, 12.0):
		arena.set_gates_open(not arena.gates_open)
		switch_cooldown = 0.5
		_visual_blast(arena.switch_point, 30.0, Color("#e8c15a"), "OPEN" if arena.gates_open else "SHUT")


func _on_rammed(player: LobangPlayer, wall: LobangWall) -> void:
	_breaker = player
	wall.take_hit(1, player.wall_layers, player.position)


func _on_rammed_player(player: LobangPlayer, other: LobangPlayer) -> void:
	if not struggle.is_empty():
		return
	if banks[other.player_number - 1].contains_player(other):
		return
	# Both dashing into each other: a head-on struggle instead of the ram.
	var mine := _dash_shot(player)
	var rival := _dash_shot(other)
	if not mine.is_empty() and not rival.is_empty() and _can_clash(mine, rival):
		_start_clash(mine, rival)
		return
	if other.try_block({"power": 1.0, "perfect": false, "from": player.position, "by": player}):
		return
	var push := player.lunge_velocity.normalized()
	if push == Vector2.ZERO:
		push = player.position.direction_to(other.position)
	other.knocked_by = player
	other.receive_bang(push * player.ram_knock, player.ram_stun, true)
	player_hit.emit(player, other, 1.0, false, true)
	_drop_inventory(other, Vector2.ZERO, false, 0, true, player)
	player.boost_left = 0.7 * player.hit_reward
	shake = maxf(shake, 6.0)
	_visual_blast(other.position, 26.0, Color("#ff9759"), "RAM!")


func _on_wall_broken(wall: LobangWall, from: Vector2) -> void:
	debris.spawn(wall, from, _breaker)
	shake = maxf(shake, 6.0)
	if wall.kind == LobangWall.Kind.CRATE:
		_drop_item(wall.center(), _breaker)


func _launch_loose(area: Dictionary, force: float) -> void:
	for loot: LobangLoot in resources.get_children():
		if loot.carrier == null and loot.reveal_left <= 0.0 and not loot.is_queued_for_deletion() and _reaches(area, loot.position, 0.0 if area.has("radius") else loot_radius):
			loot.velocity = _push_dir(area, loot.position) * force


func _trigger_barrels(area: Dictionary) -> void:
	for barrel: Vector2 in arena.barrels.duplicate():
		if arena.barrels.has(barrel) and _reaches(area, barrel, 0.0 if area.has("radius") else 10.0):
			arena.barrels.erase(barrel)
			arena.queue_redraw()
			_environment_blast(barrel, barrel_radius)


## Barrel explosion: throws people and gold in every direction and shatters any brick or thick wall it reaches.
func _environment_blast(point: Vector2, radius: float) -> void:
	_visual_blast(point, radius, Color("#ff8157"), "BOOM!")
	var area := _round(point, radius)
	_launch_loose(area, 480.0)
	for player in players:
		if _reaches(area, player.position, 0.0) and not banks[player.player_number - 1].contains_player(player):
			if player.try_block():
				continue
			var impulse := point.direction_to(player.position) * 480.0
			player.knocked_by = _breaker
			player.receive_bang(impulse, 0.35, true)
			_drop_inventory(player, impulse, false, 0, false, _breaker)
	for wall in _walls_in_blast(area):
		if wall.kind == LobangWall.Kind.SWING:
			_swing(wall)
		else:
			wall.shatter(point)
	_trigger_barrels(area)


func _visual_blast(point: Vector2, radius: float, color: Color, caption: String, facing := Vector2.ZERO, beam := Vector3.ZERO) -> LobangBang:
	blast_shown.emit(point, radius, color, caption, facing, beam)
	var blast := BANG.instantiate() as LobangBang
	blast.position = point
	blast.radius = radius
	blast.color = color
	blast.caption = caption
	blast.facing = facing
	blast.beam_back = beam.x
	blast.beam_tip = beam.y
	blast.beam_width = beam.z
	effects.add_child(blast)
	shake = maxf(shake, clampf(radius / 20.0, 3.0, 10.0))
	blast_sound.pitch_scale = lerpf(1.18, 0.8, clampf(radius / 180.0, 0.0, 1.0))
	blast_sound.play()
	return blast
