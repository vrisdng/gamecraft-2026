class_name LobangArtUI
extends CanvasLayer

const FONT := preload("res://art/ui/ui_font.gd")
const CHEAT_FRAMES := preload("res://art/ui/cheat_frames.gd")
const SpaceCast := preload("res://art/art_cast.gd")
## Pixel-art menus and HUD for the art version (art/). Every screen is drawn in art pixels (640 x 360, shown at 2x)
## with the 5x7 / 3x5 pixel fonts in art/ui/. It drives the match only through what the graybox already exposes:
## picks, bots, target_score, start_match(), return_to_menu() and the online session. The graybox UI
## (ui/interface.gd) keeps running underneath, hidden. No gameplay code changes.
##
## Screens: main menu, fighter select (lobby), online room, in-game HUD (+ bot-vs-bot watch bar and banners),
## pause, results, settings, how to play.

const UI := "res://art/ui/"
const SND := "res://art/snd/"
const SETTINGS_FILE := "user://lobang_settings.cfg"
const K := Color("#0b111a")
const C := {
	"bg": Color("#0b1019"), "panel": Color("#111925"), "card": Color("#121b28"), "line": Color("#2a3850"), "line2": Color("#3a4d6a"),
	"ink": Color("#e6edf5"), "mut": Color("#93a4b8"), "dim": Color("#5d6e84"), "txt": Color("#cbd8e6"),
	"G": Color("#ffcd53"), "gd": Color("#3a2f12"), "gm": Color("#7a5a1a"), "u": Color("#80edff"), "r": Color("#e0483f"), "R": Color("#ff7a6e"),
	"w": Color("#f5f8ff"), "s": Color("#8b9bb0"), "bar": Color("#0e1520"), "ok": Color("#7ee0a0"), "seg": Color("#22304a"),
}
const TEAM := [
	{"L": Color("#bfe6ff"), "M": Color("#61bfff"), "D": Color("#2f7bc0"), "E": Color("#1b4a7a"), "name": "BLUE"},
	{"L": Color("#ffd6b8"), "M": Color("#ff9759"), "D": Color("#c75a2a"), "E": Color("#7a3415"), "name": "ORANGE"},
]
const SPRITE := {LobangCharacters.Kind.AGILE: "agile", LobangCharacters.Kind.BALANCED: "mid", LobangCharacters.Kind.HEAVY: "heavyA"}
## Speed / carry / power bars on the fighter cards (from the character numbers, rounded for the eye).
const STATS := {LobangCharacters.Kind.AGILE: [0.95, 0.55, 0.3], LobangCharacters.Kind.BALANCED: [0.75, 0.7, 0.6], LobangCharacters.Kind.HEAVY: [0.45, 0.9, 1.0]}
const SPEEDS := [1.0, 2.0, 4.0, 8.0]
## The fighter cards' lines in the art version (12-09: brick and thick walls are cement now, wet / dry / hard).
## v3.5: the walls are glass, thick walls and steel now (the cement words were out of date), and the planet is
## restless (lava bursts, cargo pods from orbit instead of crates).
const BLURB := {
	LobangCharacters.Kind.AGILE: "FITS THROUGH VENTS. FAST, FRAGILE. CAN'T BREAK WALLS, ONLY PODS.",
	LobangCharacters.Kind.BALANCED: "SHATTERS GLASS. CRACKS THICK WALLS ONE LAYER A HIT.",
	LobangCharacters.Kind.HEAVY: "SLOW, CARRIES WELL, HITS HARDEST. A PERFECT SMASHES A THICK WALL.",
}
const TIPS := [
	"HEAVY: A PERFECT BANG SMASHES A THICK WALL IN ONE HIT.",
	"GLASS SHATTERS ON A BALANCED OR HEAVY HIT.",
	"THE PLANET IS RESTLESS. WATCH THE LAVA PITS.",
	"A RED RING ON THE FLOOR? LAVA IS COMING DOWN THERE.",
	"CARGO PODS FALL FROM ORBIT. SMASH ONE FOR AN ITEM.",
	"LET GO IN THE CYAN ZONE FOR A PERFECT HIT.",
	"MORE PARTS ON YOUR BACK = SLOWER.",
	"AGILE SQUEEZES THROUGH THE VENTS.",
	"HOLD TOO LONG AND YOUR BANG BLOWS UP ON YOU.",
	"CATCH THEM AT THE EDGE OF YOUR BANG, THEN MASH!",
	"BANG HEAD-ON INTO THEIR BANG AND IT'S A MASHING MATCH.",
]
const INTENTS := {"GET GOLD": "PARTS", "MORE GOLD": "MORE PARTS", "HOME": "CARRY HOME", "WAIT": "WAITING", "GET ITEM": "AN ITEM", "BREAK CRATE": "A CARGO POD", "IDLE": "THINKING"}

enum Screen { MAIN, LOBBY, ONLINE, PLAY, PAUSE, RESULTS, SETTINGS, HOWTO, INTRO }

var m: Node2D
var skin: Node2D
var screen := Screen.MAIN
var _c: Control
var _tex := {}
var _f57: Texture2D
var _f35: Texture2D
var _clock := 0.0
var _speaker: AudioStreamPlayer
var _sounds := {}

# Clickable regions from the last draw: [{id, rect, on}], the hovered id, keyboard focus per screen.
var _hits: Array[Dictionary] = []
var _mouse := Vector2(-100, -100)
var _focus := {}
var _order: Array = []
var _lock := 0.0

# Fighter select.
var _bot: Array[bool] = [false, false]
var _ready: Array[bool] = [false, false]
var _count := -1.0
var _mode := "local"

# Online room.
var _code := ""
var _addr := "ws://127.0.0.1:8080"
var _addr_edit := false
var _adv := false
var _role := ""
var _online_match := false

# Match.
var _spectate := false
var _speed := 0
var _auto := true
var _series: Array[int] = [0, 0]
var _game_no := 1
var _last_scores: Array[int] = [0, 0]
var _banner := {"name": "", "t": 0.0}
var _tip := 0
var _stats := {}
var _knocks: Array = []
var _rematch: Array[bool] = [false, false]
var _results_t := 0.0
var _winner := 0
var _pause_online := false

# Pages that come back to where they were opened from.
var _back_to := Screen.MAIN
var _page := 0
## The training ground (art/art_tutorial.gd), reached from the main menu.
var tut: Node
## The opening film (art/art_intro.gd): plays when the game opens, REPLAY INTRO on the main menu plays it again.
var film: Node
## What follows the film when the game opens (user 12-12: "the tutorial follows the opening film"): "first" = the
## tutorial the first time the game is opened on this machine and the main menu from then on, "always" = the
## tutorial every time, "never" = always the main menu. A replay from the menu always returns to the menu.
const INTRO_THEN_TUTORIAL := "first"
var _intro_at_launch := false
var _cfg := {"music": 0.6, "sfx": 0.8, "full": false, "shake": 0, "cards": true, "tut_seen": false, "shop_mode": false, "shop_seen": false}
## The shop's close-ups (art/art_shop_cg.gd).
var shop_cg: Node
## The shop intro (user 12-12: "the first time someone plays SHOP mode, an animation introduces the shop"; the
## tutorial thread makes it). If SHOP_INTRO exists it plays once before the first SHOP match, any key skips it, and
## _cfg.shop_seen remembers it. Its script works like art/art_intro.gd: signal finished(skipped), setup(art_ui),
## play(), frame(delta), skip(), draw() (640x360 art pixels), fade(delta) and veil.
const SHOP_INTRO := "res://art/art_shop_intro.gd"
var shop_intro: Node
## What the INTRO screen is showing: the opening film or the shop intro.
var _reel: Node


func setup(game: Node2D) -> void:
	m = game
	skin = m.get_node_or_null("World/ArtSkin")
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_c = Control.new()
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.scale = Vector2(2, 2)
	_c.size = Vector2(640, 360)
	_c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_c.draw.connect(_draw_ui)
	add_child(_c)
	_f57 = load(UI + "font57.png")
	_f35 = load(UI + "font35.png")
	m.ui.visible = false
	if m.online.menu != null and m.online.menu.get("endpoint") != null and m.online.menu.endpoint.text != "":
		_addr = m.online.menu.endpoint.text
	for name in ["gold", "perfect_in", "bang_s", "bonk"]:
		if ResourceLoader.exists(SND + name + ".wav"):
			_sounds[name] = load(SND + name + ".wav")
	_speaker = AudioStreamPlayer.new()
	_speaker.volume_db = -8.0
	add_child(_speaker)
	_make_buses()
	_load_settings()
	_start_music()
	# Match stats for the results screen (local matches; online clients only see snapshots).
	m.gold_knocked_loose.connect(_on_knocked)
	if m.has_signal("player_hit"):
		m.player_hit.connect(_on_player_hit)
		m.struggle_started.connect(_on_struggle_started)
		m.struggle_ended.connect(_on_struggle_ended)
	m.blast_shown.connect(_on_blast)
	m.arena.wall_added.connect(_watch_wall)
	for player in m.players:
		player.detonated.connect(_on_detonated)
	_reset_stats()
	tut = preload("res://art/art_tutorial.gd").new()
	tut.name = "Tutorial"
	add_child(tut)
	tut.setup(self)
	film = preload("res://art/art_intro.gd").new()
	film.name = "Intro"
	add_child(film)
	film.setup(self)
	film.finished.connect(_on_intro_finished)
	_reel = film
	if m.get("shop") != null:
		shop_cg = preload("res://art/art_shop_cg.gd").new()
		shop_cg.name = "ShopCG"
		add_child(shop_cg)
		shop_cg.setup(self)
		m.shop_mode = bool(_cfg.shop_mode)
	if ResourceLoader.exists(SHOP_INTRO):
		shop_intro = load(SHOP_INTRO).new()
		shop_intro.name = "ShopIntro"
		add_child(shop_intro)
		shop_intro.setup(self)
		shop_intro.finished.connect(_on_shop_intro_finished)
	screen = Screen.MAIN


# ---------------------------------------------------------------- frame

func _process(delta: float) -> void:
	if m == null:
		return
	_clock += delta
	_lock = maxf(0.0, _lock - delta)
	_pick_music()
	if not get_tree().paused:
		_step_cine(delta / maxf(0.0001, Engine.time_scale))
		m.camera.offset *= [1.0, 0.35, 0.0][_cfg.shake]
	var online = m.online
	# The graybox room panel must not stay "open" behind the art screens, or the session would grab all input.
	if online.menu != null and online.socket == null and online.menu.panel.visible:
		online.menu.panel.visible = false
	var old_button = online.menu.get("online_button") if online.menu != null else null
	if old_button != null and online.socket == null and old_button.visible:
		old_button.visible = false
	film.fade(delta / maxf(0.01, Engine.time_scale))
	if shop_intro != null:
		shop_intro.fade(delta / maxf(0.01, Engine.time_scale))
	match screen:
		Screen.INTRO:
			_reel.frame(delta / maxf(0.01, Engine.time_scale))
		Screen.LOBBY:
			_step_countdown(delta)
		Screen.ONLINE:
			if online.round_started and online.shown_winner < 0:
				_online_match = true
				_spectate = false
				_set_speed(0)
				_reset_stats()
				_last_scores.assign(m.scores)
				_go(Screen.PLAY)
				_show_banner("bang")
		Screen.PLAY, Screen.PAUSE:
			_step_match(delta)
		Screen.RESULTS:
			_results_t += delta / maxf(0.01, Engine.time_scale)
			if _online_match:
				if online.socket == null:
					_go(Screen.ONLINE)
				elif online.round_started and online.shown_winner < 0:
					_reset_stats()
					_last_scores.assign(m.scores)
					_go(Screen.PLAY)
					_show_banner("bang")
			elif _spectate and _auto and _results_t > 3.0:
				_game_no += 1
				_start_local()
	if _banner.name != "":
		if screen == Screen.PLAY:
			_banner.t += delta / maxf(0.01, Engine.time_scale)
		if _banner.t > 1.5:
			_banner.name = ""
	_c.queue_redraw()


func _step_match(_delta: float) -> void:
	if tut.frame(_delta):
		return
	var online = m.online
	if _online_match:
		if online.socket == null:
			get_tree().paused = false
			_go(Screen.ONLINE)
			return
		if online.shown_winner >= 0 and screen == Screen.PLAY:
			if _hold_for_liftoff(_delta):
				return
			_winner = online.shown_winner
			_show_results()
			return
	elif screen == Screen.PLAY and not m.playing and m.ui.victory:
		if _hold_for_liftoff(_delta):
			return
		_winner = 0 if String(m.ui.title.text).begins_with("Blue") else 1
		_show_results()
		return
	# Banners from score changes (works for local and online).
	for i in 2:
		if m.scores[i] > _last_scores[i]:
			# Space cast (v3.1): wreckage, not gold ("PART!"), and the band moves off the homes (_banner_y).
			_show_banner("match_point" if m.scores[i] == m.target_score - 1 else ("part" if SpaceCast.on else "gold"))
	_last_scores.assign(m.scores)
	if int(_clock / 7.0) != _tip:
		_tip = int(_clock / 7.0)


## Space cast (12-10): the last part finishes the rocket at home and its engine fires; hold on that for a moment
## before the results cover the map.
## v3.6: 2.6 s, so the standing rocket clears the deck in its smoke cloud before the results.
const LIFTOFF_HOLD := 2.6
var _liftoff_wait := 0.0


func _hold_for_liftoff(delta: float) -> bool:
	if not SpaceCast.on or _liftoff_wait >= LIFTOFF_HOLD:
		_liftoff_wait = 0.0
		return false
	# Game time, like the rocket's own animation: if the last part goes in during a hit camera's slow motion, the hold
	# waits for the rocket instead of cutting to the results mid-flight (12-11 hit check).
	_liftoff_wait += delta
	return true


func _show_results() -> void:
	get_tree().paused = false
	_results_t = 0.0
	_rematch = [false, false]
	_lock = 0.8
	if _spectate:
		_series[_winner] += 1
	_stats.bank = [m.scores[0], m.scores[1]]
	_go(Screen.RESULTS)
	_play("gold", 0.8)


func _go(to: Screen) -> void:
	if to != Screen.PLAY and to != Screen.PAUSE:
		_end_cine()
	screen = to
	_hits.clear()
	_addr_edit = false


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if m == null:
		return
	if event is InputEventMouseMotion:
		_mouse = event.position / 2.0
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		_set_full(DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN)
		_handled()
		return
	if screen == Screen.INTRO:
		# The film takes every key and click: any of them skips it.
		if event is InputEventKey or event is InputEventMouseButton:
			_handled()
			if event.pressed and not event.is_echo():
				_reel.skip()
		return
	if screen == Screen.PLAY:
		_input_play(event)
		# Between the last bank and the results (the 1.4 s liftoff) the match is no longer playing, so the
		# graybox's menu keys (A/D and arrows pick a character, M map, B bots) would fire and swap a player's
		# character on screen. Keep those keys here.
		if not m.playing and not m.online.captures_input() and (event is InputEventKey or event is InputEventMouseButton):
			_handled()
		return
	# Every other screen takes all keys and clicks, so the graybox's own menu keys (A/D, M, B, Esc) never fire.
	if event is InputEventMouseButton or event is InputEventKey:
		_handled()
	if event is InputEventMouseButton:
		_mouse = event.position / 2.0
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var id := _hit_at(_mouse)
			if id != "":
				_click(id)
		return
	if not (event is InputEventKey and event.pressed):
		return
	match screen:
		Screen.MAIN, Screen.PAUSE, Screen.RESULTS:
			_input_list(event)
		Screen.LOBBY:
			_input_lobby(event)
		Screen.ONLINE:
			_input_online(event)
		Screen.SETTINGS:
			_input_settings(event)
		Screen.HOWTO:
			if event.echo:
				return
			if _is(event, ["ui_cancel"]):
				_go(_back_to)
			elif _is(event, ["p1_left", "p2_left"]):
				_page = maxi(0, _page - 1)
			elif _is(event, ["p1_right", "p2_right", "ui_accept"]) or event.physical_keycode == KEY_E:
				_page = mini(_howto_pages() - 1, _page + 1)


func _handled() -> void:
	get_viewport().set_input_as_handled()


func _is(event: InputEvent, actions: Array) -> bool:
	for action in actions:
		if InputMap.has_action(action) and event.is_action_pressed(action, true):
			return true
	return false


func _input_play(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := _hit_at(event.position / 2.0)
		if id != "":
			_handled()
			_click(id)
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if tut.active and tut.intro:
		_handled()
		tut.end_intro()
		return
	if tut.active and tut.finished:
		_handled()
		if tut.finish_t > tut.FINISH_HOLD and (event.physical_keycode in [KEY_E, KEY_1, KEY_KP_1, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]):
			_leave_match(Screen.MAIN)
		return
	if tut.active and event.physical_keycode == KEY_TAB:
		_handled()
		tut.skip()
		return
	if event.physical_keycode == KEY_ESCAPE or _is(event, ["pause_match"]):
		_handled()
		_open_pause()
	elif _spectate and event.physical_keycode == KEY_SPACE:
		_handled()
		_set_speed((_speed + 1) % SPEEDS.size())


## Up/down (W/S, arrows) moves the focus, E / Enter / Space picks, Esc goes back. Used by the main menu, pause and results.
func _input_list(event: InputEventKey) -> void:
	var ids := _order
	if ids.is_empty():
		return
	var at := maxi(0, ids.find(_focus.get(screen, ids[0])))
	if _is(event, ["p1_up", "p2_up", "p1_left", "p2_left"]):
		_focus[screen] = ids[posmod(at - 1, ids.size())]
		_play("perfect_in", 1.6, -18.0)
	elif _is(event, ["p1_down", "p2_down", "p1_right", "p2_right"]):
		_focus[screen] = ids[posmod(at + 1, ids.size())]
		_play("perfect_in", 1.6, -18.0)
	elif event.echo:
		return
	elif event.physical_keycode == KEY_ESCAPE or (screen == Screen.PAUSE and _is(event, ["pause_match"])):
		match screen:
			Screen.PAUSE:
				_click("resume")
			Screen.RESULTS:
				_click("leave" if _online_match else "menu")
	elif event.physical_keycode in [KEY_E, KEY_1, KEY_KP_1, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if _lock > 0.0:
			return
		var id: String = ids[at]
		# Local 2P (user 12-12): either player's own key (P1 E, P2 1) starts the next match straight away; _lock
		# still stops a BANG mashed at the end of the match from skipping the results.
		_click(id)


func _hit_at(p: Vector2) -> String:
	for i in range(_hits.size() - 1, -1, -1):
		var h: Dictionary = _hits[i]
		if h.on and (h.rect as Rect2).has_point(p):
			return h.id
	return ""


func _hit(id: String, r: Rect2, on := true) -> void:
	_hits.append({"id": id, "rect": r, "on": on})


func _focused(id: String) -> bool:
	return _focus.get(screen, "") == id


func _click(id: String) -> void:
	if id.is_empty():
		return
	if screen in [Screen.MAIN, Screen.PAUSE, Screen.RESULTS, Screen.SETTINGS, Screen.ONLINE] and _order.has(id):
		_focus[screen] = id
	_play("gold", 1.5, -14.0)
	match screen:
		Screen.MAIN:
			match id:
				"tutorial": _start_tutorial()
				"intro": play_intro()
				"local": _enter_lobby([false, false], "local")
				"bot": _enter_lobby([false, true], "bot")
				"botbot": _enter_lobby([true, true], "botbot")
				"online":
					_role = ""
					_go(Screen.ONLINE)
				"howto": _open_page(Screen.HOWTO)
				"settings": _open_page(Screen.SETTINGS)
				"quit": get_tree().quit()
		Screen.LOBBY:
			_click_lobby(id)
		Screen.ONLINE:
			_click_online(id)
		Screen.PLAY:
			match id:
				"pause_btn": _open_pause()
				"spd0", "spd1", "spd2", "spd3": _set_speed(int(id.substr(3)))
				"auto": _auto = not _auto
				"change_bots": _leave_match(Screen.LOBBY)
		Screen.PAUSE:
			match id:
				"resume":
					get_tree().paused = false
					for player in m.players:
						if player.has_method("sync_charge_after_pause"):
							player.sync_charge_after_pause()
					_go(Screen.PLAY)
				"restart":
					get_tree().paused = false
					if tut.active:
						tut.start()
					else:
						_start_local()
				"howto": _open_page(Screen.HOWTO)
				"settings": _open_page(Screen.SETTINGS)
				"fighters": _leave_match(Screen.LOBBY)
				"quit": _leave_match(Screen.MAIN)
				"leave":
					m.online.leave_room()
					_go(Screen.ONLINE)
		Screen.RESULTS:
			if _lock > 0.0:
				return
			match id:
				"rematch":
					if _online_match:
						m.online._local_or_rematch(false)
						_rematch[m.online.slot if m.online.slot >= 0 else 0] = true
					else:
						if _spectate:
							_game_no += 1
						_start_local()
				"fighters": _leave_match(Screen.LOBBY)
				"menu": _leave_match(Screen.MAIN)
				"leave":
					m.online.leave_room()
					_go(Screen.ONLINE)
		Screen.SETTINGS:
			_click_settings(id)
		Screen.HOWTO:
			match id:
				"back": _go(_back_to)
				"page": _page = (_page + 1) % _howto_pages()


## The opening film. at_launch: the game has just been opened (art_main.gd), so what follows is INTRO_THEN_TUTORIAL's
## business; from the menu it simply comes back to the menu.
func play_intro(at_launch := false) -> void:
	_intro_at_launch = at_launch
	_reel = film
	_go(Screen.INTRO)
	film.play()


## The shop intro is over (or skipped): the SHOP match it was waiting for starts.
func _on_shop_intro_finished(_skipped: bool) -> void:
	_reel = film
	_start_local()


func _on_intro_finished(_skipped: bool) -> void:
	var to_tutorial: bool = _intro_at_launch and (INTRO_THEN_TUTORIAL == "always" or (INTRO_THEN_TUTORIAL == "first" and not _cfg.tut_seen))
	_intro_at_launch = false
	_go(Screen.MAIN)
	if to_tutorial:
		_start_tutorial()


func _start_tutorial() -> void:
	# Tests run headless with the player's own settings file: they must not use up the first-time tutorial.
	if not _cfg.tut_seen and DisplayServer.get_name() != "headless":
		_cfg.tut_seen = true
		_save_settings()
	tut.start()


func _open_page(to: Screen) -> void:
	_back_to = screen
	_page = 0
	_go(to)


func _open_pause() -> void:
	_pause_online = _online_match
	if not _online_match:
		get_tree().paused = true
	_focus[Screen.PAUSE] = "resume"
	_go(Screen.PAUSE)


func _leave_match(to: Screen) -> void:
	get_tree().paused = false
	tut.stop()
	_set_speed(0)
	m.return_to_menu()
	if to == Screen.LOBBY:
		_enter_lobby(_bot.duplicate(), _mode)
	else:
		_go(Screen.MAIN)


# ---------------------------------------------------------------- fighter select

func _enter_lobby(bots: Array, mode: String) -> void:
	_mode = mode
	_bot.assign(bots)
	for i in 2:
		_ready[i] = _bot[i]
	_count = -1.0
	if mode != "botbot":
		_series = [0, 0]
		_game_no = 1
	_go(Screen.LOBBY)


func _input_lobby(event: InputEventKey) -> void:
	if event.physical_keycode == KEY_ESCAPE and not event.echo:
		_count = -1.0
		_go(Screen.MAIN)
		return
	if event.physical_keycode == KEY_TAB and not event.echo:
		_set_shop_mode(not m.shop_mode)
		return
	for i in 2:
		var p := "p%d_" % (i + 1)
		if _is(event, [p + "left"]):
			_change_pick(i, -1)
		elif _is(event, [p + "right"]):
			_change_pick(i, 1)
		elif not event.echo and _is(event, [p + "up", p + "down"]):
			_set_bot(i, not _bot[i])
		elif not event.echo and _is(event, [p + "bang"]):
			_set_ready(i, true)
		elif not event.echo and _is(event, [p + "item"]):
			_set_ready(i, false)
	if event.physical_keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
		_set_target(m.target_score - 1)
	elif event.physical_keycode in [KEY_EQUAL, KEY_KP_ADD]:
		_set_target(m.target_score + 1)


func _click_lobby(id: String) -> void:
	if id.begins_with("mode:"):
		_set_shop_mode(id == "mode:1")
		return
	match id:
		"back":
			_count = -1.0
			_go(Screen.MAIN)
		"first_dec": _set_target(m.target_score - 1)
		"first_inc": _set_target(m.target_score + 1)
		_:
			var i := int(id.substr(1, 1))
			match id.substr(3):
				"prev": _change_pick(i, -1)
				"next": _change_pick(i, 1)
				"player": _set_bot(i, false)
				"bot": _set_bot(i, true)
				"ready": _set_ready(i, not _ready[i])


## CLASSIC or SHOP (user 12-12), remembered between runs.
func _set_shop_mode(on: bool) -> void:
	if m.get("shop") == null:
		return
	m.shop_mode = on
	_cfg.shop_mode = on
	if DisplayServer.get_name() != "headless":
		_save_settings()
	_restart_count()
	_play("perfect_in", 1.2 if on else 0.9, -12.0)


func _change_pick(i: int, step: int) -> void:
	m.picks[i] = LobangCharacters.next_kind(m.picks[i], step)
	m._apply_picks()
	if not _bot[i]:
		_ready[i] = false
	_restart_count()
	_play("perfect_in", 1.4, -14.0)


func _set_bot(i: int, on: bool) -> void:
	if on and not m.ui.bot_ready:
		return
	_bot[i] = on
	_ready[i] = on
	_restart_count()


func _set_ready(i: int, on: bool) -> void:
	_ready[i] = on
	if on:
		_play("perfect_in", 1.0)
	_restart_count()


func _set_target(n: int) -> void:
	m.target_score = clampi(n, 1, 20)
	m.ui.target_score = m.target_score
	_restart_count()


func _restart_count() -> void:
	_count = -1.0


func _step_countdown(delta: float) -> void:
	if not (_ready[0] and _ready[1]):
		_count = -1.0
		return
	if _count < 0.0:
		_count = 3.0
		_play("perfect_in", 1.0)
		return
	var before := ceili(_count)
	_count -= delta
	if ceili(_count) != before and _count > 0.0:
		_play("perfect_in", 1.0)
	if _count <= 0.0:
		_count = -1.0
		if not (_bot[0] and _bot[1]):
			_series = [0, 0]
		_start_local()


func _start_local() -> void:
	if m.shop_mode and shop_intro != null and not _cfg.shop_seen and not (_bot[0] and _bot[1]):
		# Tests run headless with the player's own settings file: they must not use up the first-time shop intro.
		if DisplayServer.get_name() != "headless":
			_cfg.shop_seen = true
			_save_settings()
		else:
			_cfg.shop_seen = true
		_reel = shop_intro
		_go(Screen.INTRO)
		shop_intro.play()
		return
	if m.shop_mode and shop_cg != null:
		shop_cg.warm()
	get_tree().paused = false
	_liftoff_wait = 0.0
	_online_match = false
	m.bots[0] = _bot[0]
	m.bots[1] = _bot[1]
	m.players[0].mouse_controls = not _bot[0] and _bot[1]
	_spectate = _bot[0] and _bot[1]
	if not _spectate:
		_set_speed(0)
	else:
		_set_speed(_speed)
	_reset_stats()
	m.start_match()
	for wall in m.arena.walls:
		_watch_wall(wall)
	for brain in m._brains:
		brain.draw_debug = false
	_last_scores = [0, 0]
	_go(Screen.PLAY)
	_show_banner("bang")
	_play("bang_s", 1.0, -6.0)


func _set_speed(at: int) -> void:
	_speed = at
	var s: float = SPEEDS[at] if _spectate else 1.0
	Engine.time_scale = s
	Engine.physics_ticks_per_second = 60 * int(s)
	Engine.max_physics_steps_per_frame = 8 * int(s)


## Where the announcement band goes (UI pixels): the middle of the screen, unless a home is there (space cast: the
## rocket being built there must stay in view). On the default map both homes sit in the middle, so it goes lower.
func _banner_y() -> float:
	if not SpaceCast.on or screen != Screen.PLAY:
		return 158.0
	var xf: Transform2D = m.arena.get_global_transform_with_canvas()
	for y in [158.0, 236.0, 80.0]:
		var band := Rect2(0, y * 2.0, 1280, 88)
		var clear := true
		for home: Rect2 in m.arena.homes:
			if (xf * home).intersects(band):
				clear = false
		if clear:
			return y
	return 158.0


func _show_banner(name: String) -> void:
	_banner = {"name": name, "t": 0.0}


# ---------------------------------------------------------------- stats

func _reset_stats() -> void:
	_stats = {"bank": [0, 0], "hits": [0, 0], "loose": [0, 0], "perfect": [0, 0], "walls": [0, 0]}
	_knocks.clear()


func _watch_wall(wall: LobangWall) -> void:
	if not wall.broken.is_connected(_on_wall_broken):
		wall.broken.connect(_on_wall_broken)


func _on_wall_broken(_wall: LobangWall, _from: Vector2) -> void:
	if screen == Screen.PLAY and m._breaker != null:
		_stats.walls[m._breaker.player_number - 1] += 1


func _on_detonated(player: LobangPlayer, _power: float, overcharged: bool, perfect: bool, _facing: Vector2) -> void:
	var i := player.player_number - 1
	if perfect:
		_stats.perfect[i] += 1
	if overcharged:
		# Blowing yourself up drops your own gold: nobody knocked it loose.
		for k in _knocks:
			if k[0] == i and k[2] == Engine.get_physics_frames():
				k[1] = 0


func _on_knocked(player: LobangPlayer, count: int) -> void:
	_knocks.append([player.player_number - 1, count, Engine.get_physics_frames()])
	_flush_knocks.call_deferred()


func _flush_knocks() -> void:
	for k in _knocks:
		if k[1] > 0:
			_stats.loose[1 - k[0]] += k[1]
	_knocks.clear()


func _on_blast(point: Vector2, _radius: float, _color: Color, caption: String, _facing: Vector2, _beam := Vector3.ZERO) -> void:
	if not m.playing:
		return
	var near := 0 if m.players[0].position.distance_to(point) <= m.players[1].position.distance_to(point) else 1
	match caption:
		"RAM!":
			_stats.hits[1 - near] += 1
		"BANG!", "PERFECT!":
			var v: LobangPlayer = m.players[1 - near]
			var snap := {"stun": v.stun_left, "kb": v.knockback.length(), "charging": v.charging, "inv": v.inventory.size()}
			_check_hit.call_deferred(near, snap)


func _check_hit(attacker: int, snap: Dictionary) -> void:
	var v: LobangPlayer = m.players[1 - attacker]
	if v.stun_left > snap.stun + 0.01 or v.knockback.length() > snap.kb + 1.0 or (snap.charging and not v.charging) or v.inventory.size() < snap.inv:
		_stats.hits[attacker] += 1


# ---------------------------------------------------------------- online

func _input_online(event: InputEventKey) -> void:
	var s = m.online
	var ctrl_v := event.physical_keycode == KEY_V and (event.ctrl_pressed or event.meta_pressed)
	if _addr_edit:
		if event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_TAB]:
			_addr_edit = false
		elif event.physical_keycode == KEY_BACKSPACE:
			_addr = _addr.substr(0, _addr.length() - 1)
		elif ctrl_v:
			_addr = (_addr + DisplayServer.clipboard_get().strip_edges()).substr(0, 120)
		elif event.unicode >= 32 and event.unicode < 127 and _addr.length() < 120:
			_addr += char(event.unicode)
		return
	if event.physical_keycode == KEY_ESCAPE and not event.echo:
		if s.socket != null:
			s.leave_room()
		else:
			_go(Screen.MAIN)
		return
	if event.physical_keycode == KEY_TAB or (not event.echo and _is(event, ["p2_up", "p2_down"])):
		var at := maxi(0, _order.find(_focus.get(Screen.ONLINE, "host")))
		var step := -1 if (event.shift_pressed or _is(event, ["p2_up"])) else 1
		_focus[Screen.ONLINE] = _order[posmod(at + step, _order.size())]
		return
	if s.socket != null:
		return
	if ctrl_v:
		var pasted := ""
		for ch in DisplayServer.clipboard_get().to_upper():
			if ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789":
				pasted += ch
		_code = (_code + pasted).substr(0, 6)
		_focus[Screen.ONLINE] = "join" if _code.length() == 6 else "code"
		return
	if event.physical_keycode == KEY_BACKSPACE:
		_code = _code.substr(0, _code.length() - 1)
		_focus[Screen.ONLINE] = "code"
		return
	if event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		var f: String = _focus.get(Screen.ONLINE, "host")
		if f in ["code", "join"]:
			_click_online("join")
		else:
			_click_online(f)
		return
	var ch := char(event.unicode).to_upper() if event.unicode > 0 else ""
	if ch != "" and ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789" and _code.length() < 6:
		_code += ch
		_focus[Screen.ONLINE] = "join" if _code.length() == 6 else "code"


func _click_online(id: String) -> void:
	var s = m.online
	match id:
		"back":
			if s.socket != null:
				s.leave_room()
			_go(Screen.MAIN)
		"host":
			if s.socket == null:
				_role = "host"
				s.menu.status.text = ""
				_online_picks(s)
				s.connect_room(_addr.strip_edges(), "", true)
		"copy":
			var code := _room_code()
			if code != "":
				DisplayServer.clipboard_set(code)
		"code":
			_focus[Screen.ONLINE] = "code"
		"join":
			if s.socket == null and _code.length() == 6:
				_role = "join"
				s.menu.status.text = ""
				_online_picks(s)
				s.connect_room(_addr.strip_edges(), _code, false)
		"adv":
			_adv = not _adv
		"addr":
			_adv = true
			_addr_edit = true
		"cancel":
			if s.socket != null:
				s.leave_room()


## The room takes the map on screen (the host's counts) and P1's fighter as yours, where the session supports it.
func _online_picks(s: Node) -> void:
	if "selected_level" in s:
		s.selected_level = m.arena.level_path
	if "selected_character" in s:
		s.selected_character = m.picks[0]


func _room_code() -> String:
	var s = m.online
	if s.menu == null:
		return ""
	var text: String = s.menu.status.text
	if text.begins_with("Room "):
		return text.substr(5, 6)
	return ""


# ---------------------------------------------------------------- settings

func _make_buses() -> void:
	for name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, name)
	_speaker.bus = "SFX"
	if skin != null:
		for speaker in skin._speakers:
			speaker.bus = "SFX"


## Background music (user 12-12): two tracks. Matches (and their pause screen) play the battle track by Tatamusic; the
## menus, fighter select, settings and results play the menu track by Mykola Sosin (Pixabay). Both are credited on the
## main menu and in SETTINGS. One player swaps between them when the screen changes (each starts from the top); if
## the menu track is missing, the battle track plays everywhere. On the Music bus, so the MUSIC setting sets the
## volume; they loop. The opening film keeps the music off while it plays (art_intro.gd). The battle track is about
## 3.5 dB louder than the old theme, so it sits that much lower. If a Music autoload (audio/music.gd) is in the
## project, that one plays and only moves to the bus.
const MUSIC := "res://audio/bgm_tatamusic.ogg"
const MENU_MUSIC := "res://audio/bgm_menu_mykola_sosin.ogg"
const MUSIC_CREDITS := ["MUSIC BY MYKOLA SOSIN FROM PIXABAY", "BATTLE MUSIC: TATAMUSIC"]
const MUSIC_DB := -12.5
const MENU_MUSIC_DB := -12.5
var _tracks := {}
var _track := ""
var music: AudioStreamPlayer


func _start_music() -> void:
	var auto := get_node_or_null("/root/Music")
	if auto != null and auto.get("player") is AudioStreamPlayer:
		music = auto.player
		music.bus = "Music"
		return
	for e in [["battle", MUSIC, MUSIC_DB], ["menu", MENU_MUSIC, MENU_MUSIC_DB]]:
		if ResourceLoader.exists(e[1]):
			var stream: AudioStream = (load(e[1]) as AudioStream).duplicate()
			if stream is AudioStreamOggVorbis:
				stream.loop = true
				stream.loop_offset = 0.0
			_tracks[e[0]] = [stream, e[2]]
	if _tracks.is_empty():
		return
	music = AudioStreamPlayer.new()
	music.name = "ThemeMusic"
	music.bus = "Music"
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	_play_track("menu" if _tracks.has("menu") else "battle")


## Battle music in a match and its pause screen, menu music everywhere else (not while a film holds the music off).
func _pick_music() -> void:
	if music == null or _tracks.size() < 2 or screen == Screen.INTRO or music.stream_paused:
		return
	var want := "battle" if screen == Screen.PLAY or screen == Screen.PAUSE else "menu"
	if want != _track:
		_play_track(want)


func _play_track(name: String) -> void:
	_track = name
	music.stream = _tracks[name][0]
	music.volume_db = _tracks[name][1]
	music.play()


func _load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(SETTINGS_FILE) == OK:
		for key in _cfg:
			_cfg[key] = file.get_value("settings", key, _cfg[key])
	_cfg.shake = clampi(int(_cfg.shake), 0, 2)
	_apply_settings()
	if _cfg.full:
		_set_full(true)


func _save_settings() -> void:
	var file := ConfigFile.new()
	for key in _cfg:
		file.set_value("settings", key, _cfg[key])
	file.save(SETTINGS_FILE)


func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(_cfg.music, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(_cfg.sfx, 0.0001)))


func _set_full(on: bool) -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		_cfg.full = on
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_MAXIMIZED)
	_cfg.full = on
	_save_settings()


func _input_settings(event: InputEventKey) -> void:
	var ids := ["music", "sfx", "full", "shake", "cards"]
	var at := maxi(0, ids.find(_focus.get(Screen.SETTINGS, "music")))
	if event.physical_keycode == KEY_ESCAPE and not event.echo:
		_go(_back_to)
	elif _is(event, ["p1_up", "p2_up"]):
		_focus[Screen.SETTINGS] = ids[posmod(at - 1, ids.size())]
	elif _is(event, ["p1_down", "p2_down"]):
		_focus[Screen.SETTINGS] = ids[posmod(at + 1, ids.size())]
	elif _is(event, ["p1_left", "p2_left"]):
		_change_setting(ids[at], -1)
	elif _is(event, ["p1_right", "p2_right"]) or (not event.echo and event.physical_keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
		_change_setting(ids[at], 1)


func _change_setting(id: String, step: int) -> void:
	match id:
		"music", "sfx":
			_cfg[id] = clampf(snappedf(_cfg[id] + 0.1 * step, 0.1), 0.0, 1.0)
		"full":
			_set_full(not _cfg.full)
		"shake":
			_cfg.shake = posmod(_cfg.shake + step, 3)
		"cards":
			_cfg.cards = not _cfg.cards
	_apply_settings()
	_save_settings()
	_play("perfect_in", 1.4, -14.0)


func _click_settings(id: String) -> void:
	if id == "back":
		_go(_back_to)
		return
	var parts := id.split(":")
	_focus[Screen.SETTINGS] = parts[0]
	match parts[0]:
		"music", "sfx":
			if parts.size() > 1:
				_cfg[parts[0]] = clampf(float(parts[1]), 0.0, 1.0)
				_apply_settings()
				_save_settings()
		"full":
			if parts.size() > 1 and (parts[1] == "0") != _cfg.full:
				_set_full(parts[1] == "0")
		"shake":
			if parts.size() > 1:
				_cfg.shake = int(parts[1])
				_save_settings()
		"cards":
			if parts.size() > 1:
				_cfg.cards = parts[1] == "0"
				_save_settings()


func _play(name: String, pitch := 1.0, db := -8.0) -> void:
	if not _sounds.has(name):
		return
	_speaker.stream = _sounds[name]
	_speaker.pitch_scale = pitch
	_speaker.volume_db = db
	_speaker.play()


# ================================================================ drawing (art pixels)

func _draw_ui() -> void:
	_hits.clear()
	_order = []
	match screen:
		Screen.MAIN: _draw_main()
		Screen.LOBBY: _draw_lobby()
		Screen.ONLINE: _draw_online()
		Screen.PLAY: _draw_play()
		Screen.PAUSE:
			_draw_play(true)
			_draw_pause()
		Screen.RESULTS: _draw_results()
		Screen.SETTINGS: _draw_settings()
		Screen.HOWTO: _draw_howto()
		Screen.INTRO: _reel.draw()
	if film.veil > 0.0:
		_r(0, 0, 640, 360, Color("#05080c", film.veil))
	if shop_intro != null and shop_intro.veil > 0.0:
		_r(0, 0, 640, 360, Color("#05080c", shop_intro.veil))


# ---------------------------------------------------------------- pieces

func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	if w > 0 and h > 0:
		_c.draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), c)


func _img(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(UI + name + ".png") if ResourceLoader.exists(UI + name + ".png") else null
	return _tex[name]


func _pic(name: String, x: float, y: float, k := 1.0, tint := Color.WHITE) -> Vector2:
	var t := _img(name)
	if t == null:
		return Vector2.ZERO
	_c.draw_texture_rect(t, Rect2(roundf(x), roundf(y), t.get_width() * k, t.get_height() * k), false, tint)
	return Vector2(t.get_width(), t.get_height()) * k


## A bold title image (art/ui/title_*.png), centred on cx unless align is "left".
func _title(name: String, cx: float, y: float, k := 2.0, align := "center", tint := Color.WHITE) -> Vector2:
	var t := _img("title_" + name)
	if t == null:
		return Vector2.ZERO
	var x := cx - floorf(t.get_width() * k / 2.0) if align == "center" else cx
	return _pic("title_" + name, x, y, k, tint)


func _glyph(big: bool, ch: String) -> Vector2i:
	var f: Dictionary = FONT.F57 if big else FONT.F35
	return f.get(ch, f.get(ch.to_upper(), f[" "]))


func _tw(s: String, big := true, k := 1) -> int:
	var w := -1
	for ch in s:
		w += _glyph(big, ch).y + 1
	return maxi(0, w) * k


## Pixel text. big = 5x7 font, else 3x5. Returns the width.
func _t(s: String, x: float, y: float, c: Color, big := true, shadow := true, k := 1) -> int:
	var tex := _f57 if big else _f35
	var h := 7 if big else 5
	var cx := roundf(x)
	y = roundf(y)
	for ch in s.to_upper():
		var g := _glyph(big, ch)
		var src := Rect2(g.x, 0, g.y, h)
		if shadow:
			_c.draw_texture_rect_region(tex, Rect2(cx, y + k, g.y * k, h * k), src, K)
		_c.draw_texture_rect_region(tex, Rect2(cx, y, g.y * k, h * k), src, c)
		cx += (g.y + 1) * k
	return int(cx - roundf(x)) - k


func _tc(s: String, cx: float, y: float, c: Color, big := true, shadow := true, k := 1) -> void:
	_t(s, cx - floorf(_tw(s, big, k) / 2.0), y, c, big, shadow, k)


func _tr(s: String, rx: float, y: float, c: Color, big := true, shadow := true, k := 1) -> void:
	_t(s, rx - _tw(s, big, k), y, c, big, shadow, k)


func _wrap(s: String, w: int, big := false) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in s.to_upper().split(" "):
		var t := word if line == "" else line + " " + word
		if _tw(t, big) > w and line != "":
			out.append(line)
			line = word
		else:
			line = t
	if line != "":
		out.append(line)
	return out


func _para(s: String, x: float, y: float, w: int, c: Color, big := false, lh := 7, center := false) -> int:
	var lines := _wrap(s, w, big)
	for i in lines.size():
		if center:
			_tc(lines[i], x + w / 2.0, y + i * lh, c, big, false)
		else:
			_t(lines[i], x, y + i * lh, c, big, false)
	return lines.size() * lh


func _ellipse(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for j in range(-int(ceilf(ry)), int(ceilf(ry)) + 1):
		var f := 1.0 - pow((j + 0.5 - 0.5) / ry, 2.0)
		if f <= 0.0:
			continue
		var half := rx * sqrt(f)
		_r(cx - half, cy + j, half * 2.0, 1, c)


func _panel(x: float, y: float, w: float, h: float, fill := Color("#111925"), edge := Color("#2a3850"), top := Color("#3a4d6a"), corners := Color(0, 0, 0, 0), accent := -1, shadow := true) -> void:
	if shadow:
		_r(x + 3, y + 3, w, h, Color(0, 0, 0, 0.45))
	_r(x + 1, y, w - 2, h, K)
	_r(x, y + 1, w, h - 2, K)
	_r(x + 1, y + 1, w - 2, h - 2, edge)
	_r(x + 2, y + 2, w - 4, h - 4, fill)
	_r(x + 2, y + 1, w - 4, 1, top)
	if accent >= 0:
		_r(x + 2, y + 2, w - 4, 2, TEAM[accent].M)
		_r(x + 2, y + 4, w - 4, 1, TEAM[accent].D)
	if corners.a > 0.0:
		for p in [[x + 4, y + 4, 1, 1], [x + w - 5, y + 4, -1, 1], [x + 4, y + h - 5, 1, -1], [x + w - 5, y + h - 5, -1, -1]]:
			for i in 6:
				_r(p[0] + p[2] * i, p[1], 1, 1, corners)
				_r(p[0], p[1] + p[3] * i, 1, 1, corners)


## A key-cap button. Focus = gold rim (or team colour), hover = lighter, disabled = grey. Registers a click region.
func _button(id: String, x: float, y: float, w: float, h: float, label: String, opts := {}) -> void:
	var on: bool = opts.get("on", true)
	var focus := on and _focused(id)
	var hov := on and Rect2(x, y, w, h).has_point(_mouse)
	var press := hov and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var team: int = opts.get("team", -1)
	var tc: Dictionary = TEAM[team] if team >= 0 else {}
	var top: Color = (tc.E if team >= 0 else C.gd) if focus else (Color("#2b3a52") if hov else (Color("#161e2a") if not on else Color("#1f2b3d")))
	var rim: Color = (tc.M if team >= 0 else C.G) if focus else (Color("#4d6585") if hov else (Color("#222c3a") if not on else C.line2))
	var front: Color = (tc.D if team >= 0 else C.gm) if focus else Color("#141c28")
	var sink := 2 if press else 0
	var fh := 3 - sink
	_r(x + 1, y + sink, w - 2, h - sink, K)
	_r(x, y + 1 + sink, w, h - 2 - sink, K)
	_r(x + 1, y + 1 + sink, w - 2, h - 2 - sink - fh, top)
	_r(x + 1, y + h - 1 - fh, w - 2, fh, front)
	_r(x + 2, y + 1 + sink, w - 4, 1, rim)
	_r(x + 1, y + 2 + sink, 1, h - 4 - sink - fh, rim)
	if focus:
		var fc: Color = tc.M if team >= 0 else C.G
		_r(x - 1, y + sink, 1, h - sink, fc)
		_r(x + w, y + sink, 1, h - sink, fc)
		_r(x + 1, y - 1 + sink, w - 2, 1, fc)
	var big: bool = opts.get("big", true)
	var lc: Color = opts.get("color", (tc.L if team >= 0 else C.G) if focus else (C.dim if not on else C.ink))
	var th := 7 if big else 5
	var face := h - 5
	var ty := y + 1 + sink + floorf((face - th) / 2.0)
	var lx := 0.0
	var icon: String = opts.get("icon", "")
	var iw := 0.0
	if icon != "" and _img(icon) != null:
		iw = _img(icon).get_width() + 4
	if opts.get("align", "center") == "center":
		lx = x + floorf((w - _tw(label, big) - iw) / 2.0)
	else:
		lx = x + 8
		if focus:
			_t("▶", x + 6, ty, lc)
			lx = x + 14
	if icon != "":
		var it := _img(icon)
		if it != null:
			_pic(icon, lx, ty + floorf((th - it.get_height()) / 2.0))
			lx += iw
	_t(label, lx, ty, lc, big)
	var sub: String = opts.get("sub", "")
	if sub != "":
		_tr(sub, x + w - 7, ty + (th - 5), Color("#c9b98a") if focus else C.mut, false, false)
	_hit(id, Rect2(x - 1, y - 1, w + 2, h + 2), on)
	if not _order.has(id) and on and opts.get("focusable", true):
		_order.append(id)


func _keycap(x: float, y: float, label: String, big := false) -> int:
	var w := _tw(label, big) + 4
	var h := 11 if big else 8
	_r(x, y, w, h, K)
	_r(x + 1, y, w - 2, h - 2, Color("#33435a"))
	_r(x + 1, y, w - 2, 1, Color("#4a5d78"))
	_r(x + 1, y + h - 2, w - 2, 1, Color("#18212e"))
	_t(label, x + 2, y + 1, C.w, big, false)
	return w


## Keys and what they do: [[["W","S","/","↑","↓"], "MOVE"], ...]. "/", "·", "+" are written as plain text.
func _hints(x: float, y: float, items: Array, big := false, c := Color("#93a4b8"), gap := 10, dry := false) -> int:
	var cx := x
	for item in items:
		for key in item[0]:
			if key in ["/", "·", "+"]:
				cx += (_tw(key, false) if dry else _t(key, cx + 1, y + (3 if big else 2), c, false, false)) + 3
				continue
			cx += (_tw(key, big) + 4 if dry else _keycap(cx, y, key, big)) + 2
		if item[1] != "":
			cx += (_tw(item[1], false) if dry else _t(item[1], cx + 2, y + (3 if big else 2), c, false, false)) + 4
		cx += gap
	return int(cx - x)


func _toggle(id: String, x: float, y: float, opts: Array, sel: int, team := -1, on := true) -> int:
	var ws: Array[int] = []
	var total := 2
	for o in opts:
		ws.append(_tw(o, false) + 8)
		total += ws[-1]
	_r(x, y, total, 11, K)
	var cx := x + 1
	var col: Dictionary = TEAM[team] if team >= 0 else {"M": C.G, "D": C.gm}
	for i in opts.size():
		var lit := i == sel
		_r(cx, y + 1, ws[i], 9, (col.M if on else C.s) if lit else Color("#1f2b3d"))
		if lit:
			_r(cx, y + 9, ws[i], 1, col.D if on else C.dim)
		_t(opts[i], cx + 4, y + 3, K if lit else C.mut, false, false)
		_hit("%s:%d" % [id, i], Rect2(cx, y, ws[i], 11), on)
		cx += ws[i]
	return total


func _segbar(x: float, y: float, w: float, h: float, frac: float, color: Color, segs := 10) -> void:
	_r(x, y, w, h, K)
	var sw := (w - 2 - (segs - 1)) / segs
	for i in segs:
		var sx := roundf(x + 1 + i * (sw + 1))
		var lit := (i + 0.5) / segs < frac
		_r(sx, y + 1, roundf(sw), h - 2, color if lit else C.seg)
		if lit:
			_r(sx, y + 1, roundf(sw), 1, Color(1, 1, 1, 0.35))


func _header(ttl: String, badge := "", badge_col := Color("#ffcd53"), badge_bg := Color("#3a2f12")) -> void:
	_r(0, 0, 640, 26, C.bar)
	_r(0, 26, 640, 1, C.line)
	_r(0, 27, 640, 1, K)
	var hov := Rect2(6, 3, 80, 20).has_point(_mouse)
	var x := 12 + _t("← BACK", 12, 10, C.ink if hov else C.mut)
	_keycap(x + 4, 9, "ESC")
	_hit("back", Rect2(6, 3, 80, 20))
	_t(ttl, 96, 10, C.G)
	if badge != "":
		var w := _tw(badge, false) + 10
		_r(628 - w, 8, w, 11, K)
		_r(629 - w, 9, w - 2, 9, badge_bg)
		_t(badge, 633 - w, 11, badge_col, false, false)


func _footer(items: Array, right := []) -> void:
	_r(0, 338, 640, 22, C.bar)
	_r(0, 337, 640, 1, C.line)
	_hints(16, 345, items)
	if not right.is_empty():
		var w := _hints(0, 0, right, false, C.mut, 10, true)
		_hints(640 - 6 - w, 345, right)


func _dim(a: float) -> void:
	_r(0, 0, 640, 360, Color("#070a10", a))


## A character frame from the art sheets (agile/mid/heavyA _ blue/orange _ anim), feet at (cx, foot_y), scaled by s.
func _person(kind: int, team: int, anim: String, f: int, cx: float, foot_y: float, flip := false, s := 1.0, shadow := true) -> void:
	if skin == null:
		return
	var name := "%s_%s_%s" % [SpaceCast.sheet(SPRITE[kind]), "blue" if team == 0 else "orange", anim]
	var sh: Dictionary = skin._sheet(name)
	if sh.is_empty():
		return
	if shadow:
		var rx := SpaceCast.shadow(SPRITE[kind])
		_ellipse(cx, foot_y, rx * s, 1.6 * s, Color(0, 0, 0, 0.4))
	var i := posmod(f, sh.n)
	var at := Vector2(roundf(cx - 16 * s), roundf(foot_y - 26 * s))
	if flip:
		_c.draw_set_transform(Vector2(at.x + sh.w * s, at.y), 0.0, Vector2(-s, s))
	else:
		_c.draw_set_transform(at, 0.0, Vector2(s, s))
	_c.draw_texture_rect_region(sh.tex, Rect2(0, 0, sh.w, sh.h), Rect2(i * sh.w, 0, sh.w, sh.h))
	_c.draw_set_transform(Vector2.ZERO)


func _level_name() -> String:
	var name := String(m.arena.level_name).to_upper()
	return name.get_slice(":", 1).strip_edges() if name.contains(":") else name


func _anim(fps: float, n: int, offset := 0.0) -> int:
	return int((_clock + offset) * fps) % maxi(1, n)


# ---------------------------------------------------------------- main menu

## 12-12 main menu, direction B "orbit" (the user picked it from three animated previews): the three ships
## cruise over the planet while parts drift by (art/ui/menu_orbit.png, 60 baked frames of 320x180, drawn 2x),
## LOBANG! with a glint, and the menu on a see-through hologram console with scanlines.
const ORBIT_FPS := 11.0
const ORBIT_N := 60
const ORBIT_COLS := 10
const LOGO_GLINT_N := 16
const LOGO_GLINT_EVERY := 4.0    # seconds between glints across the logo
const HOLO := {"edge": Color("#80edff"), "fill": Color(0.04, 0.13, 0.2, 0.62), "scan": Color(0.5, 0.93, 1.0, 0.055),
	"sweep": Color(0.78, 0.98, 1.0, 0.22), "sel": Color(0.5, 0.93, 1.0, 0.36), "sub": Color("#4f8aa0"), "subon": Color("#cfeff7")}
var _menu_sel := ""
var _menu_sel_at := 0.0


func _draw_main() -> void:
	var orb := _img("menu_orbit")
	if orb != null:
		var f := int(_clock * ORBIT_FPS) % ORBIT_N
		_c.draw_texture_rect_region(orb, Rect2(0, 0, 640, 360), Rect2((f % ORBIT_COLS) * 320, (f / ORBIT_COLS) * 180, 320, 180))
	else:
		_pic("menu_bg", 0, 0)
	_r(0, 0, 640, 14, Color.BLACK)                     # cinematic bars
	_r(0, 336, 640, 24, Color.BLACK)
	# Title with a white glint sweeping across every few seconds.
	var logo := _img("menu_logo")
	var lx := 170.0 - (logo.get_width() / 2.0 if logo != null else 0.0)
	var ly := 36.0 + roundf(sin(_clock * 1.6))
	_pic("menu_logo", lx, ly)
	var glint := _img("menu_logo_glint")
	if glint != null and logo != null:
		var gi := int(fmod(_clock, LOGO_GLINT_EVERY) * 30.0)
		if gi < LOGO_GLINT_N:
			var lw := logo.get_width()
			_c.draw_texture_rect_region(glint, Rect2(roundf(lx), ly, lw, logo.get_height()), Rect2(gi * lw, 0, lw, logo.get_height()))
	_tc("A SPACE SCRAMBLE FOR 2", 170, 94, HOLO.edge)
	# The hologram console.
	var hx := 40.0
	var hy := 112.0
	var hw := 244.0
	var hh := 206.0
	_r(hx, hy, hw, hh, HOLO.fill)
	for y in range(int(hy), int(hy + hh), 2):
		_r(hx, y, hw, 1, HOLO.scan)
	_r(hx + 1, hy + fmod(_clock * 33.0, hh), hw - 2, 1, HOLO.sweep)
	var ec: Color = HOLO.edge
	ec.a = 0.75 + 0.15 * sin(_clock * 3.0)
	_r(hx, hy, hw, 1, ec)
	_r(hx, hy + hh - 1, hw, 1, ec)
	_r(hx, hy, 1, hh, ec)
	_r(hx + hw - 1, hy, 1, hh, ec)
	for cx in [hx, hx + hw - 1]:
		for cy in [hy, hy + hh - 1]:
			_r(cx - 2, cy - 2, 5, 5, HOLO.edge)
	if not _focus.has(Screen.MAIN):
		_focus[Screen.MAIN] = "local"
	if _focus[Screen.MAIN] != _menu_sel:
		_menu_sel = _focus[Screen.MAIN]
		_menu_sel_at = _clock
	var bots: bool = m.ui.bot_ready
	var modes := [["tutorial", "TUTORIAL", "LEARN TO PLAY · 2 PLAYERS", true], ["local", "LOCAL 2P", "ONE KEYBOARD", true], ["bot", "VS BOT", "YOU + MOUSE AIM", bots], ["botbot", "BOT VS BOT", "WATCH TWO BOTS", bots], ["online", "ONLINE 1V1", "ROOM CODE", m.online.menu != null]]
	for i in modes.size():
		var md: Array = modes[i]
		_holo_item(md[0], hx + 10, hy + 8 + i * 25, hw - 20, 22, md[1], md[2], md[3], true)
	var small := ["howto", "settings", "intro"] if OS.has_feature("web") else ["howto", "settings", "intro", "quit"]
	var labels := {"howto": "HOW TO PLAY", "settings": "SETTINGS", "intro": "REPLAY INTRO", "quit": "QUIT"}
	_r(hx + 10, hy + 139, hw - 20, 1, Color(0.5, 0.93, 1.0, 0.3))
	for i in small.size():
		var alone: bool = i % 2 == 0 and i == small.size() - 1
		var sw := hw - 20 if alone else (hw - 24) / 2.0
		_holo_item(small[i], hx + 10 + (i % 2) * (sw + 4), hy + 146 + (i / 2) * 25, sw, 20, labels[small[i]], "", true, false)
	# Footer: keys left, music credit right (with a bobbing note).
	_hints(14, 344, [[["W", "S", "/", "↑", "↓"], "MOVE"], [["E", "/", "ENTER"], "/ CLICK  SELECT"]], false, C.s)
	var cw := 0
	for line in MUSIC_CREDITS:
		cw = maxi(cw, _tw(line, false))
	var nx := 640.0 - 12 - cw - 10
	var ny := 342.0 + (1.0 if int(_clock * 3.0) % 2 == 0 else 0.0)
	_r(nx + 3, ny, 1, 6, C.G)
	_r(nx + 4, ny, 2, 1, C.G)
	_r(nx + 1, ny + 4, 3, 3, C.G)
	for i in MUSIC_CREDITS.size():
		_tr(MUSIC_CREDITS[i], 628, 341 + i * 8, C.s, false, false)


## One line of the hologram console: big = label over a small sub line; the focused one gets a growing light bar.
func _holo_item(id: String, x: float, y: float, w: float, h: float, label: String, sub: String, on: bool, big: bool) -> void:
	var focus := on and _focused(id)
	var hov := on and Rect2(x, y, w, h).has_point(_mouse)
	if focus:
		var k := clampf((_clock - _menu_sel_at) / 0.18, 0.0, 1.0)
		var bw := roundf(w * (0.25 + 0.75 * (1.0 - pow(1.0 - k, 3.0))))
		_r(x, y, bw, h, HOLO.sel)
		_r(x, y, 2, h, C.w)
		var ax := x + w - 9 - (1.0 if int(_clock * 4.0) % 2 == 0 else 0.0)
		_t("◀", ax, y + floorf((h - 7) / 2.0), C.w, true, false)
	elif hov:
		_r(x, y, w, h, Color(0.5, 0.93, 1.0, 0.14))
	elif not big:
		_r(x, y, w, h, Color(0.5, 0.93, 1.0, 0.06))
	var lc: Color = C.w if focus else (HOLO.edge if on else Color(0.5, 0.93, 1.0, 0.3))
	if big:
		_t(label, x + 10, y + 3, lc, true, false)
		_t(sub, x + 10, y + 13, HOLO.subon if focus else (HOLO.sub if on else Color(0.31, 0.54, 0.63, 0.4)), false, false)
	else:
		_tc(label, x + w / 2.0, y + floorf((h - 5) / 2.0), lc, false, false)
	_hit(id, Rect2(x - 1, y - 1, w + 2, h + 2), on)
	if not _order.has(id) and on:
		_order.append(id)


# ---------------------------------------------------------------- fighter select

func _draw_lobby() -> void:
	_pic("menu_bg", 0, 0)
	var badge: String = {"local": "LOCAL 2P", "bot": "VS BOT", "botbot": "BOT VS BOT"}.get(_mode, "LOCAL 2P")
	if _bot[0] and not _bot[1]:
		badge = "BOT VS P2"
	elif not _bot[0] and not _bot[1]:
		badge = "LOCAL 2P"
	elif not _bot[0] and _bot[1]:
		badge = "VS BOT"
	elif _bot[0] and _bot[1]:
		badge = "BOT VS BOT"
	if m.shop_mode:
		badge += " · SHOP"
	_header("PICK YOUR FIGHTERS", badge)
	_fighter_card(12, 36, 208, 300, 0)
	_fighter_card(420, 36, 208, 300, 1)
	var x := 228.0
	var w := 184.0
	_panel(x, 36, w, 160, C.card)
	# User 12-12: two modes, CLASSIC (no shop) and SHOP. Click one or press TAB.
	_t("MODE", x + 10, 46, C.G)
	_toggle("mode", x + 44, 44, ["CLASSIC", "SHOP"], 1 if m.shop_mode else 0)
	var say := "CARRY PARTS AND PRESS R / 2 / RIGHT CLICK: TRADE THEM FOR YOUR CREW'S GEAR. TAB SWITCHES." if m.shop_mode else "THE PLAIN GAME: GRAB PARTS, BANG, BUILD YOUR ROCKET. NO SHOP. TAB SWITCHES."
	_para(say, x + 10, 60, int(w - 20), C.mut)
	var mm := _img("minimap")
	if mm != null:
		var tx := x + floorf((w - mm.get_width()) / 2.0) - 1
		_r(tx, 86, mm.get_width() + 2, mm.get_height() + 2, K)
		_pic("minimap", tx + 1, 87)
		_t("STAGE 1 · %s" % _level_name(), x + 11, 86 + mm.get_height() + 8, C.ink, false, false)
		for i in 3:
			_r(x + w - 35 + i * 8, 86 + mm.get_height() + 8, 6, 5, C.G if i == 0 else C.line2)
	_panel(x, 204, w, 32, C.card)
	_t("FIRST TO", x + 10, 216, C.txt)
	var hd := Rect2(x + w - 60, 210, 14, 18)
	var hi := Rect2(x + w - 24, 210, 14, 18)
	_t("◀", x + w - 56, 216, C.G if hd.has_point(_mouse) else C.mut)
	_tc(str(m.target_score), x + w - 33, 213, C.G, true, true, 2)
	_t("▶", x + w - 20, 216, C.G if hi.has_point(_mouse) else C.mut)
	_hit("first_dec", hd)
	_hit("first_inc", hi)
	var dy := 286.0
	var dh := 46.0
	var dash := C.gm if _count < 0.0 else C.G
	for i in range(0, int(w), 2):
		_r(x + i, dy, 1, 1, dash)
		_r(x + i, dy + dh, 1, 1, dash)
	for j in range(int(dy), int(dy + dh) + 1, 2):
		_r(x, j, 1, 1, dash)
		_r(x + w - 1, j, 1, 1, dash)
	if _count >= 0.0:
		var n := clampi(ceili(_count), 1, 3)
		var pulse := 1.0 + 0.0 * (_count - floorf(_count))
		_title("n%d" % n, x + w / 2.0, 240, 3 * pulse)
		_tc("GET READY…", x + w / 2.0, dy + 9, C.G)
		_tc("3 · 2 · 1 · BANG!", x + w / 2.0, dy + 21, C.txt)
		_tc("ANYONE UN-READIES → COUNTDOWN STOPS", x + w / 2.0, dy + 34, C.dim, false, false)
	else:
		_title("vs", x + w / 2.0, 244, 3)
		_tc("BOTH READY →", x + w / 2.0, dy + 8, C.txt)
		_tc("3 · 2 · 1 · BANG!", x + w / 2.0, dy + 20, C.G)
		_tc("ANYONE UN-READIES → COUNTDOWN STOPS", x + w / 2.0, dy + 33, C.dim, false, false)


func _fighter_card(x: float, y: float, w: float, h: float, t: int) -> void:
	var tm: Dictionary = TEAM[t]
	var kind: int = m.picks[t]
	var data: Dictionary = LobangCharacters.DATA[kind]
	var ready := _ready[t]
	var p := "p%d" % t
	_panel(x, y, w, h, C.card, tm.M if ready else tm.D, tm.L, Color(0, 0, 0, 0), t)
	_t("P%d · %s" % [t + 1, tm.name], x + 10, y + 11, tm.L)
	var tw := _tw("PLAYER", false) + _tw("BOT", false) + 18
	_toggle(p + "_tog", x + w - 10 - tw, y + 9, ["PLAYER", "BOT"], 1 if _bot[t] else 0, t, true)
	# The toggle registers "p0_tog:0" / ":1"; map them to player / bot.
	for i in range(_hits.size() - 2, _hits.size()):
		_hits[i].id = p + ("_player" if _hits[i].id.ends_with(":0") else "_bot")
		_hits[i].on = _hits[i].id.ends_with("_player") or m.ui.bot_ready
	var sx := x + 8
	var sy := y + 26
	var sw := w - 16
	var sh := 118.0
	_r(sx, sy, sw, sh, K)
	_r(sx + 1, sy + 1, sw - 2, sh - 2, Color("#0d141f"))
	for yy in range(0, int(sh) - 2, 16):
		for xx in range(0, int(sw) - 2, 16):
			_r(sx + 1 + xx, sy + 1 + yy, mini(16, int(sw) - 2 - xx), mini(16, int(sh) - 2 - yy), Color("#101826") if ((xx + yy) / 16) % 2 else Color("#0f1622"))
	var fy := sy + sh - 22
	_ellipse(sx + sw / 2.0, fy, 30, 6, Color(tm.E, 0.7))
	_ellipse(sx + sw / 2.0, fy, 26, 4.5, Color(tm.D, 0.35))
	var idle := "idle" if not ready else "ready"
	_person(kind, t, idle, _anim(3.0, 2, t * 0.3), sx + floorf(sw / 2.0), fy, t == 1, 2.0, false)
	if _bot[t] and _img("icon_robot") != null:
		_pic("icon_robot", sx + sw / 2.0 - 7, sy + 8, 2.0)
	var prv := Rect2(sx + 2, sy + sh / 2.0 - 12, 20, 24)
	var nxt := Rect2(sx + sw - 22, sy + sh / 2.0 - 12, 20, 24)
	_t("◀", sx + 8, sy + sh / 2.0 - 7, tm.L if prv.has_point(_mouse) else tm.M, true, true, 2)
	_tr("▶", sx + sw - 8, sy + sh / 2.0 - 7, tm.L if nxt.has_point(_mouse) else tm.M, true, true, 2)
	_hit(p + "_prev", prv)
	_hit(p + "_next", nxt)
	var at := LobangCharacters.ORDER.find(kind)
	for i in 3:
		_r(sx + sw / 2.0 - 11 + i * 8, sy + sh - 8, 6, 3, tm.M if i == at else C.line)
	_tc(String(data.name), x + w / 2.0, sy + sh + 8, C.w, true, true, 2)
	var lines := _wrap(String(BLURB.get(kind, data.blurb)), int(w - 24))
	for i in mini(lines.size(), 3):
		_tc(lines[i], x + w / 2.0, sy + sh + 28 + i * 7, C.mut, false, false)
	var st: Array = STATS[kind]
	var names := ["SPEED", "CARRY", "POWER"]
	for i in 3:
		var yy := sy + sh + 50 + i * 10
		_t(names[i], x + 12, yy, C.txt, false, false)
		_segbar(x + 44, yy - 1, w - 56, 7, st[i], tm.M)
	var by := y + h - 56
	var rr := Rect2(x + 10, by, w - 20, 20)
	if ready:
		_r(x + 10, by, w - 20, 20, K)
		_r(x + 11, by, w - 22, 17, tm.M)
		_r(x + 11, by, w - 22, 1, tm.L)
		_r(x + 11, by + 17, w - 22, 2, tm.D)
		_tc("BOT READY ✓" if _bot[t] else "READY ✓", x + w / 2.0, by + 5, K, true, false)
	else:
		var col: Color = tm.L if rr.has_point(_mouse) else tm.M
		for i in range(0, int(w) - 20, 2):
			_r(x + 10 + i, by, 1, 1, col)
			_r(x + 10 + i, by + 19, 1, 1, col)
		for j in range(0, 20, 2):
			_r(x + 10, by + j, 1, 1, col)
			_r(x + w - 11, by + j, 1, 1, col)
		var key := "E" if t == 0 else "1"
		if t == 0 and not _bot[0] and _bot[1]:
			_tc("PRESS E OR CLICK WHEN READY", x + w / 2.0, by + 6, col)
		else:
			_tc("PRESS %s WHEN READY" % key, x + w / 2.0, by + 6, col)
	_hit(p + "_ready", rr)
	var l1: Array = [[["A", "D"], "FIGHTER"], [["W", "S"], "PLAYER/BOT"]] if t == 0 else [[["←", "→"], "FIGHTER"], [["↑", "↓"], "PLAYER/BOT"]]
	var l2: Array = [[["E"], "READY"], [["R"], "UNREADY"]] if t == 0 else [[["1"], "READY"], [["2"], "UNREADY"]]
	_hints(x + floorf((w - _hints(0, 0, l1, false, C.mut, 6, true)) / 2.0), y + h - 30, l1, false, C.mut, 6)
	_hints(x + floorf((w - _hints(0, 0, l2, false, C.mut, 6, true)) / 2.0), y + h - 19, l2, false, C.mut, 6)


# ---------------------------------------------------------------- online room

func _cells(x: float, y: float, chars: Array, cursor := -1, team := 0, dim_all := false) -> void:
	for i in chars.size():
		var cx := x + i * 36
		var c: String = chars[i]
		var cur := i == cursor
		_r(cx, y, 30, 38, K)
		_r(cx + 1, y + 1, 28, 36, C.G if cur else (C.line2 if c != "" else C.line))
		_r(cx + 2, y + 2, 26, 34, Color("#0f1724") if c != "" else Color("#0c121b"))
		_r(cx + 2, y + 33, 26, 2, TEAM[team].D if c != "" else Color("#151e2b"))
		if c != "" and c != "_":
			_tc(c, cx + 16, y + 6, C.dim if dim_all else C.G, true, true, 4)
		if cur and int(_clock * 2.0) % 2 == 0:
			_r(cx + 7, y + 28, 16, 3, C.G)


func _slot(x: float, y: float, w: float, h: float) -> void:
	for i in range(0, int(w), 3):
		_r(x + i, y, 1, 1, C.line2)
		_r(x + i, y + h - 1, 1, 1, C.line2)
	for j in range(0, int(h), 3):
		_r(x, y + j, 1, 1, C.line2)
		_r(x + w - 1, y + j, 1, 1, C.line2)
	_tc("?", x + w / 2.0 + 1, y + h / 2.0 - 10, C.dim, true, true, 3)


func _draw_online() -> void:
	var s = m.online
	_pic("menu_bg", 0, 0)
	_header("ONLINE 1V1")
	var connected: bool = s.socket != null
	var status: String = String(s.menu.status.text).to_upper() if s.menu != null else ""
	var code := _room_code()
	if not _focus.has(Screen.ONLINE):
		_focus[Screen.ONLINE] = "host"
	# Host.
	var x := 12.0
	var y := 38.0
	var w := 304.0
	var h := 240.0
	_panel(x, y, w, h, C.card, C.line, C.line2, C.G if _role == "host" else Color(0, 0, 0, 0), 0)
	_t("HOST A ROOM", x + 12, y + 12, TEAM[0].L, true, true, 2)
	_t("YOU PLAY BLUE. TELL YOUR FRIEND THE CODE.", x + 12, y + 32, C.mut, false, false)
	var hosting := connected and _role == "host"
	var chars := []
	for i in 6:
		chars.append(code[i] if code.length() == 6 else "")
	_cells(x + floorf((w - 210) / 2.0), y + 44, chars)
	if hosting and code != "":
		_button("copy", x + 64, y + 92, 130, 20, "COPY CODE")
		_hints(x + 202, y + 98, [[["CTRL", "+", "C"], ""]])
		var dots := int(_clock * 3.0) % 3
		for i in 3:
			_r(x + 72 + i * 6, y + 128, 4, 4, C.ink if i == dots else C.dim)
		_t("WAITING FOR OPPONENT…", x + 94, y + 127, C.txt)
		_tc("WHEN THEY JOIN THE MATCH STARTS", x + w / 2.0, y + 142, C.dim, false, false)
	elif hosting:
		_button("cancel", x + 64, y + 92, 176, 20, "CANCEL", {"focusable": false})
		_tc("CONNECTING…", x + w / 2.0, y + 127, C.txt)
	else:
		_button("host", x + floorf((w - 176) / 2.0), y + 92, 176, 20, "CREATE ROOM", {"on": not connected})
		_tc("THE SERVER GIVES YOU A 6-LETTER CODE", x + w / 2.0, y + 127, C.dim, false, false)
	var py := y + 202
	_ellipse(x + 92, py, 22, 5, Color(TEAM[0].E, 0.7))
	_person(m.picks[0], 0, "idle", _anim(3.0, 2), x + 92, py, false, 2.0, false)
	_slot(x + 188, py - 44, 48, 50)
	_tc("VS", x + 152, py - 26, C.dim)
	# Join.
	x = 324.0
	var joining := connected and _role == "join"
	_panel(x, y, w, h, C.card, C.line, C.line2, C.G if _role == "join" else Color(0, 0, 0, 0), 1)
	_t("JOIN A ROOM", x + 12, y + 12, TEAM[1].L, true, true, 2)
	_t("YOU PLAY ORANGE. TYPE THE 6-LETTER CODE.", x + 12, y + 32, C.mut, false, false)
	var typed := []
	for i in 6:
		typed.append(_code[i] if i < _code.length() else "")
	var cur := _code.length() if (_focused("code") or _focused("join")) and _code.length() < 6 and not connected else -1
	if cur >= 0:
		typed[cur] = "_"
	_cells(x + floorf((w - 210) / 2.0), y + 44, typed, cur, 1, joining)
	_hit("code", Rect2(x + floorf((w - 210) / 2.0), y + 44, 210, 38))
	if not _order.has("code"):
		_order.append("code")
	var pw := _hints(0, 0, [[["CTRL", "+", "V"], "PASTE WORKS TOO"]], false, C.mut, 10, true)
	_hints(x + floorf((w - pw) / 2.0), y + 88, [[["CTRL", "+", "V"], "PASTE WORKS TOO"]])
	if joining:
		_button("cancel", x + floorf((w - 130) / 2.0), y + 102, 130, 20, "CANCEL", {"focusable": false})
	else:
		_button("join", x + floorf((w - 130) / 2.0), y + 102, 130, 20, "JOIN", {"on": _code.length() == 6 and not connected})
	_tc("LIGHTS UP AT 6 LETTERS", x + w / 2.0, y + 126, C.dim, false, false)
	_ellipse(x + w - 92, py, 22, 5, Color(TEAM[1].E, 0.7))
	_person(m.picks[1], 1, "idle", _anim(3.0, 2, 0.3), x + w - 92, py, true, 2.0, false)
	_slot(x + 68, py - 44, 48, 50)
	_tc("VS", x + 152, py - 26, C.dim)
	# Status / error line under whichever side is in use.
	if status != "" and not status.begins_with("ROOM "):
		var err := not connected
		var ex := 12.0 if _role == "host" else 324.0
		var line := ("× " if err else "") + status
		var lines := _wrap(line, 280, true)
		var ly := y + 136 if _role != "host" else y + 148
		for i in lines.size():
			var lw := _tw(lines[i]) + 12
			var lx := ex + floorf((w - lw) / 2.0)
			_r(lx, ly + i * 13, lw, 13, Color(C.r, 0.18) if err else Color(C.G, 0.12))
			_r(lx, ly + i * 13, 2, 13, C.r if err else C.G)
			_t(lines[i], lx + 7, ly + 3 + i * 13, C.R if err else C.G)
	# Advanced: server address (folded).
	var ay := 290.0
	_r(12, ay, 616, 18, C.bar)
	_r(12, ay, 616, 1, C.line)
	var ah := Rect2(12, ay, 250 if not _adv else 128, 18)
	_t("▼" if _adv else "▶", 20, ay + 6, C.dim)
	_t("ADVANCED: SERVER ADDRESS", 30, ay + 7, C.ink if ah.has_point(_mouse) else C.mut, false, false)
	_hit("adv", ah)
	if not _order.has("adv"):
		_order.append("adv")
	if _adv:
		var bw := 300.0
		_r(140, ay + 4, bw, 11, C.G if _addr_edit else K)
		_r(141, ay + 5, bw - 2, 9, Color("#0b1019"))
		var shown := _addr if _tw(_addr, false) < bw - 10 else "…" + _addr.right(int((bw - 20) / 4.0))
		_t(shown, 145, ay + 7, C.ink if _addr_edit else C.txt, false, false)
		if _addr_edit and int(_clock * 2.0) % 2 == 0:
			_r(146 + _tw(shown, false), ay + 6, 1, 7, C.G)
		_hit("addr", Rect2(140, ay + 4, bw, 11))
		_t("CLICK TO EDIT, ENTER TO FINISH" if not _addr_edit else "TYPE THE ADDRESS, ENTER TO FINISH", 450, ay + 7, C.dim, false, false)
	else:
		_t("FOLDED BY DEFAULT, ONLY FOR TESTING", 282, ay + 7, C.dim, false, false)
	_footer([[["TAB"], "HOST / JOIN"], [["ENTER"], "CONFIRM"], [["CTRL", "+", "V"], "PASTE"]], [[["ESC"], "BACK"]])


# ---------------------------------------------------------------- in-game HUD

func _you() -> int:
	if _online_match:
		return m.online.slot
	if m.players[0].mouse_controls:
		return 0
	return -1


func _status_chip(i: int) -> Array:
	var p: LobangPlayer = m.players[i]
	if p.charging:
		if p.in_perfect():
			return ["PERFECT!", K, C.u]
		if p.charge_time >= p.overcharge_time * 0.8:
			return ["RELEASE!", K, C.R if int(_clock * 10.0) % 2 == 0 else C.r]
		return ["CHARGE %d%%" % roundi(clampf(p.charge_fraction(), 0, 1) * 100), K, C.G]
	if p.cooldown_left > 0.0:
		return ["BANG %.1fS" % p.cooldown_left, C.mut, Color("#1f2b3d")]
	return ["BANG READY", K, TEAM[i].M]


func _hud_side(i: int) -> void:
	var tm: Dictionary = TEAM[i]
	var right := i == 1
	var label := "P%d %s" % [i + 1, tm.name]
	if _spectate:
		label = "BOT %s · %s" % [tm.name, String(LobangCharacters.DATA[m.players[i].kind].name)]
	elif _you() == i and (_online_match or m.players[0].mouse_controls):
		label = "YOU · %s" % tm.name
	elif m.bots[i]:
		label = "BOT %s" % tm.name
	var target: int = m.target_score
	var step := 8 if target <= 8 else maxi(4, int(64.0 / target))
	if _spectate:
		# Two lines: who, then score and what the bot is going for.
		var line2 := "%d / %d  ·  GOING FOR: %s" % [m.scores[i], target, _going_for(i)]
		if right:
			_pic("icon_robot", 623, 3)
			_tr(label, 619, 3, tm.L)
			_tr(line2, 619, 13, C.mut, false, false)
		else:
			_pic("icon_robot", 10, 3)
			_t(label, 21, 3, tm.L)
			_t(line2, 21, 13, C.mut, false, false)
		return
	var chip := _status_chip(i)
	var w := 10 + _tw(label) + 6 + step * target + 2 + _tw("%d/%d" % [m.scores[i], target]) + 6 + _tw(chip[0], false) + 8
	var x := 640.0 - 10 - w if right else 10.0
	_pic("icon_blob_orange" if i == 1 else "icon_blob_blue", x, 5)
	x += 10
	x += _t(label, x, 4, tm.L) + 6
	for k in target:
		if k < m.scores[i]:
			if step >= 8:
				_pic("icon_part" if SpaceCast.on else "icon_coin", x + k * step, 5)
			else:
				_r(x + k * step, 6, step - 1, 4, C.G)
		else:
			_r(x + k * step + 1, 5, mini(4, step - 2), 1, C.line)
			_r(x + k * step, 6, 1, 3, C.line)
			_r(x + k * step + mini(5, step - 1), 6, 1, 3, C.line)
			_r(x + k * step + 1, 9, mini(4, step - 2), 1, C.line)
	x += step * target + 2
	x += _t("%d/%d" % [m.scores[i], target], x, 4, C.w) + 6
	var cw := _tw(chip[0], false) + 8
	_r(x, 3, cw, 9, K)
	_r(x + 1, 4, cw - 2, 7, chip[2])
	_t(chip[0], x + 4, 5, chip[1], false, false)


func _going_for(i: int) -> String:
	for brain in m._brains:
		if brain.player == m.players[i]:
			var intent: String = brain.intent
			if intent.begins_with("CHASE"):
				return "CHASING " + TEAM[1 - i].name
			var what: String = INTENTS.get(intent, intent)
			if intent in ["GET GOLD", "MORE GOLD"] and brain.goal != Vector2.ZERO:
				return "PARTS, " + _compass(brain.goal)
			return what
	return "…"


func _compass(p: Vector2) -> String:
	var c: Vector2 = m.arena.floor_rect.get_center()
	var d := p - c
	var ns := "NORTH" if d.y < -60 else ("SOUTH" if d.y > 60 else "")
	var ew := "WEST" if d.x < -120 else ("EAST" if d.x > 120 else "")
	if ns != "" and ew != "":
		return ns + "-" + ew
	if ns + ew == "":
		return "MIDDLE"
	return ns + ew


func _to_art(world: Vector2) -> Vector2:
	return (m.get_canvas_transform() * world) / 2.0


func _draw_play(frozen := false) -> void:
	# Bot targets (watch mode): a dotted line from each bot to where it's heading.
	if _spectate and not frozen:
		for brain in m._brains:
			if brain.goal == Vector2.ZERO:
				continue
			var i: int = brain.player.player_number - 1
			var a := _to_art(brain.player.position)
			var b := _to_art(brain.goal)
			var n := int(a.distance_to(b) / 4.0)
			for k in range(2, n):
				var q := a.lerp(b, float(k) / n).round()
				_r(q.x, q.y, 1, 1, Color(TEAM[i].L, 0.8))
			for p in [[-5, -5, 1, 1], [5, -5, -1, 1], [-5, 5, 1, -1], [5, 5, -1, -1]]:
				for k in 3:
					_r(roundf(b.x) + p[0] + p[2] * k, roundf(b.y) + p[1], 1, 1, TEAM[i].L)
					_r(roundf(b.x) + p[0], roundf(b.y) + p[1] + p[3] * k, 1, 1, TEAM[i].L)
	# Top bar.
	_r(0, 0, 640, 22, C.bar)
	_r(0, 22, 640, 1, K)
	_hud_side(0)
	_hud_side(1)
	_title("lobang", 320, -1, 1)
	var sub := "BOT VS BOT · GAME %d" % _game_no if _spectate else ("ONLINE 1V1 · FIRST TO %d" % m.target_score if _online_match else "FIRST TO %d · STAGE 1" % m.target_score)
	if m.shop_mode and not _online_match and not tut.active:
		sub += " · SHOP"
	_tc(sub, 320, 13, C.mut, false, false)
	if not frozen:
		_button("pause_btn", 372, 3, 15, 16, "II", {"big": false, "focusable": false})
	# Banner.
	if _banner.name != "" and not frozen:
		_draw_banner()
	# Bottom bar.
	if _spectate:
		_draw_watch_bar()
	elif _cfg.cards:
		_draw_cards()
	if not frozen:
		_draw_cine()
	tut.draw_ui()
	if shop_cg != null and m.shop.cg_on():
		shop_cg.draw()


func _draw_banner() -> void:
	var t: float = _banner.t
	var a := clampf(t / 0.12, 0.0, 1.0) * clampf((1.5 - t) / 0.4, 0.0, 1.0)
	var y := _banner_y()
	_r(0, y, 640, 44, Color("#05080c", 0.85 * a))
	_r(0, y, 640, 1, Color(C.G, 0.5 * a))
	_r(0, y + 43, 640, 1, Color(C.G, 0.5 * a))
	var slide := (1.0 - clampf(t / 0.15, 0.0, 1.0)) * 40.0
	for i in 6:
		var ca := (0.5 - i * 0.07) * a
		for j in 9:
			_r(150 - i * 18 + j - slide, y + 13 + j, 2, 1, Color(C.G, ca))
			_r(150 - i * 18 + j - slide, y + 30 - j, 2, 1, Color(C.G, ca))
			_r(490 + i * 18 - j + slide, y + 13 + j, 2, 1, Color(C.G, ca))
			_r(490 + i * 18 - j + slide, y + 30 - j, 2, 1, Color(C.G, ca))
	var tint := Color(1, 1, 1, a)
	match _banner.name:
		"bang":
			var pre := "3 · 2 · 1 · "
			var tw := _tw(pre, true, 2)
			var ti := _img("title_bang")
			var total := tw + 4 + (ti.get_width() * 3 if ti else 0)
			var x0 := 320 - floorf(total / 2.0)
			_t(pre, x0, y + 15, Color(C.dim, a), true, true, 2)
			_title("bang", x0 + tw + 4, y + 3, 3, "left", tint)
		"gold":
			_title("gold", 320, y + 3, 3, "center", tint)
			_pic("icon_coin_big", 250, y + 14, 2, tint)
			_pic("icon_coin_big", 374, y + 14, 2, tint)
		"part":
			_title("part", 320, y + 3, 3, "center", tint)
			_pic("icon_debris_gear", 246, y + 10, 1.0, tint)
			_pic("icon_debris_battery", 378, y + 10, 1.0, tint)
		"match_point":
			_title("match_point", 320, y + 3, 3, "center", tint)


func _draw_cards() -> void:
	var by := 327.0
	_r(0, by, 640, 33, C.bar)
	_r(0, by, 640, 1, C.line)
	var you := _you()
	for i in 2:
		var tm: Dictionary = TEAM[i]
		var kind_name := String(LobangCharacters.DATA[m.players[i].kind].name)
		var title := "PLAYER %d · %s" % [i + 1, kind_name]
		var items: Array = []
		if _online_match:
			if i == you:
				title = "YOU · %s" % kind_name
				items = [[["W", "A", "S", "D"], "MOVE"], [["MOUSE"], "AIM"], [["CLICK"], "BANG"]]
			else:
				title = "OPPONENT · ONLINE"
		elif m.bots[i]:
			title = "BOT · %s" % kind_name
		elif i == 0 and m.players[0].mouse_controls:
			title = "YOU · %s" % kind_name
			items = [[["W", "A", "S", "D"], "MOVE"], [["MOUSE"], "AIM"], [["CLICK"], "BANG"]]
		elif i == 0:
			items = [[["W", "A", "S", "D"], "MOVE & AIM"], [["E"], "BANG"]]
		else:
			items = [[["↑", "←", "↓", "→"], "MOVE & AIM"], [["1"], "BANG"]]
		if i == 0:
			_t(title, 10, by + 6, tm.M)
			_hints(10, by + 18, items, false, C.mut, 2)
		else:
			_tr(title, 630, by + 6, tm.M)
			_hints(630 - _hints(0, 0, items, false, C.mut, 2, true) + 2, by + 18, items, false, C.mut, 2)
	var notice: String = m.ui.notice
	var tip: String = notice.to_upper() if notice != "" else "TIP: " + TIPS[_tip % TIPS.size()]
	if tut.active:
		tip = "TAB: SKIP THIS STEP"
	var lines := _wrap(tip, 200)
	_tc(lines[0], 320, by + 8, C.G if notice != "" else C.mut, false, false)
	var esc := [[["ESC"], "MENU" if _online_match else "PAUSE"]]
	_hints(320 - floorf(_hints(0, 0, esc, false, C.mut, 10, true) / 2.0) + 5, by + 18, esc)


func _draw_watch_bar() -> void:
	var by := 327.0
	_r(0, by, 640, 33, C.bar)
	_r(0, by, 640, 1, C.line)
	var x := 12.0
	var cy := by + 12
	x += _t("SPEED", x, cy + 2, C.mut, false, false) + 5
	var ws := _toggle("spd", x, cy - 1, ["1×", "2×", "4×", "8×"], _speed)
	for i in 4:
		_hits[_hits.size() - 4 + i].id = "spd%d" % i
	x += ws + 4
	x += _keycap(x, cy, "SPACE") + 12
	_r(x, by + 7, 1, 20, C.line)
	x += 12
	x += _t("NEXT GAME", x, cy + 2, C.mut, false, false) + 5
	var aw := _toggle("auto", x, cy - 1, ["AUTO ✓" if _auto else "AUTO"], 0 if _auto else -1)
	_hits[-1].id = "auto"
	x += aw + 12
	_r(x, by + 7, 1, 20, C.line)
	x += 12
	x += _t("SERIES", x, cy + 2, C.mut, false, false) + 6
	x += _t(str(_series[0]), x, cy + 1, TEAM[0].M) + 1
	x += _t("–", x, cy + 1, C.dim) + 1
	x += _t(str(_series[1]), x, cy + 1, TEAM[1].M) + 12
	_r(x, by + 7, 1, 20, C.line)
	x += 12
	_button("change_bots", x, by + 7, 80, 18, "CHANGE BOTS", {"big": false, "color": C.txt, "focusable": false})
	var esc := [[["ESC"], "PAUSE"]]
	_hints(628 - _hints(0, 0, esc, false, C.mut, 10, true) + 10, cy, esc)


# ---------------------------------------------------------------- pause

func _draw_pause() -> void:
	_dim(0.72)
	var x := 220.0
	var y := 40.0
	var w := 200.0
	var h := 278.0
	_panel(x, y, w, h, C.panel, C.line, C.line2, C.G)
	_title("paused", 320, y + 12, 3)
	var parts := [["BLUE %d" % m.scores[0], TEAM[0].M], [" – ", C.dim], ["%d ORANGE" % m.scores[1], TEAM[1].M], ["  ·  FIRST TO %d" % m.target_score, C.mut]]
	var total := 0
	for p in parts:
		total += _tw(p[0]) + 1
	var px := 320 - floorf(total / 2.0)
	for p in parts:
		px += _t(p[0], px, y + 56, p[1]) + 1
	var items: Array = [["resume", "RESUME"], ["howto", "HOW TO PLAY"], ["settings", "SETTINGS"]]
	if not _pause_online:
		items = [["resume", "RESUME"], ["restart", "RESTART MATCH"], ["howto", "HOW TO PLAY"], ["settings", "SETTINGS"], ["fighters", "CHANGE FIGHTERS"]]
		if tut.active:
			items = [["resume", "RESUME"], ["restart", "RESTART TUTORIAL"], ["howto", "HOW TO PLAY"], ["settings", "SETTINGS"]]
	for i in items.size():
		_button(items[i][0], x + 16, y + 74 + i * 25, w - 32, 20, items[i][1], {"align": "left"})
	_r(x + 16, y + 202, w - 32, 1, C.line)
	if _pause_online:
		_button("leave", x + 16, y + 210, w - 32, 20, "LEAVE ROOM", {"align": "left", "color": C.R})
		_tc("THE GAME KEEPS RUNNING ONLINE", 320, y + 242, C.dim, false, false)
	else:
		_button("quit", x + 16, y + 210, w - 32, 20, "QUIT TO MAIN MENU", {"align": "left", "color": C.R})
		_tc("EITHER PLAYER CAN STEER", 320, y + 242, C.dim, false, false)
	var it := [[["W", "S", "/", "↑", "↓"], ""], [["E", "/", "ENTER"], "PICK"], [["ESC"], "RESUME"]]
	var hw := _hints(0, 0, it, false, C.mut, 4, true)
	_hints(320 - floorf(hw / 2.0) + 2, y + 254, it, false, C.mut, 4)


# ---------------------------------------------------------------- results

func _draw_results() -> void:
	_pic("menu_bg", 0, 0)
	var win := _winner
	_title("orange_wins" if win == 1 else "blue_wins", 320, 14, 4)
	var sc := [["BLUE %d" % m.scores[0], TEAM[0].M], [" – ", C.dim], ["%d ORANGE" % m.scores[1], TEAM[1].M]]
	var total := 0
	for p in sc:
		total += _tw(p[0], true, 2) + 2
	var px := 320 - floorf(total / 2.0)
	for p in sc:
		px += _t(p[0], px, 70, p[1], true, true, 2) + 2
	var py := 94.0
	var ph := 160.0
	var lose := 1 - win
	var lx := 24.0 if lose == 0 else 456.0
	var wx := 456.0 if win == 1 else 24.0
	# Loser.
	_panel(lx, py, 160, ph, C.panel)
	_tc("LOSER", lx + 80, py + 10, C.dim, false, false)
	_ellipse(lx + 80, py + 120, 34, 7, Color(TEAM[lose].E, 0.6))
	var lk: int = m.players[lose].kind
	_person(lk, lose, "dizzy", _anim(6.0, 4), lx + 80, py + 120, lose == 1, 4.0 if lk == LobangCharacters.Kind.AGILE else 3.0, false)
	_tc("%s · %s" % [TEAM[lose].name, String(LobangCharacters.DATA[lk].name)], lx + 80, py + 136, TEAM[lose].M)
	# Winner.
	_panel(wx, py, 160, ph, Color("#1a1a1c"), TEAM[win].D, TEAM[win].L, C.G, win)
	_tc("WINNER", wx + 80, py + 10, C.G, false, false)
	_ellipse(wx + 80, py + 120, 40, 8, Color(TEAM[win].E, 0.7))
	_ellipse(wx + 80, py + 120, 30, 5, Color(C.G, 0.25))
	var wk: int = m.players[win].kind
	var ws := 4.0 if wk == LobangCharacters.Kind.AGILE else 3.0
	_person(wk, win, "perfect", _anim(6.0, 4), wx + 80, py + 120, win == 1, ws, false)
	var top := 14 if wk == LobangCharacters.Kind.AGILE else (11 if wk == LobangCharacters.Kind.BALANCED else 8)
	_pic("icon_crown", wx + 69, py + 120 - 26 * ws + top * ws - 18 + roundf(sin(_clock * 3.0)), 2)
	for d in [[-46, 0], [-38, 2], [44, 1], [52, -1], [36, 4]]:
		_pic("icon_part_big" if SpaceCast.on else "icon_coin_big", wx + 80 + d[0] - 4, py + 116 + d[1] - 4)
	for i in 4:
		var sp := Vector2([wx + 30, wx + 130, wx + 120, wx + 40][i], [py + 40, py + 50, py + 30, py + 74][i])
		if int(_clock * 4.0 + i) % 3 != 0:
			_r(sp.x, sp.y, 1, 1, C.w if i % 2 == 0 else C.G)
			_r(sp.x - 1, sp.y, 3, 1, Color(C.G, 0.6))
			_r(sp.x, sp.y - 1, 1, 3, Color(C.G, 0.6))
	_tc("%s · %s" % [TEAM[win].name, String(LobangCharacters.DATA[wk].name)], wx + 80, py + 136, TEAM[win].M)
	# Stats.
	var sx := 196.0
	var sw := 248.0
	_panel(sx, py, sw, ph, C.panel)
	_t("BLUE", sx + 14, py + 10, TEAM[0].M)
	_tc("STATS", sx + sw / 2.0, py + 10, C.G)
	_tr("ORANGE", sx + sw - 14, py + 10, TEAM[1].M)
	_r(sx + 8, py + 21, sw - 16, 1, C.line)
	if _online_match:
		_tc("PARTS BANKED", sx + sw / 2.0, py + 35, C.txt, false, false)
		_t(str(m.scores[0]), sx + 16, py + 31, C.G if m.scores[0] > m.scores[1] else C.dim, true, true, 2)
		_tr(str(m.scores[1]), sx + sw - 16, py + 31, C.G if m.scores[1] > m.scores[0] else C.dim, true, true, 2)
		_para("THE OTHER NUMBERS ARE ONLY COUNTED IN LOCAL GAMES FOR NOW.", sx + 24, py + 70, int(sw - 48), C.dim, false, 7, true)
	else:
		var rows := [["PARTS BANKED", "bank"], ["BANG HITS", "hits"], ["PARTS KNOCKED LOOSE", "loose"], ["PERFECTS", "perfect"], ["WALLS SMASHED", "walls"]]
		for i in rows.size():
			var ry := py + 28 + i * 26
			if i % 2 == 0:
				_r(sx + 4, ry - 2, sw - 8, 24, Color("#141e2c"))
			var a: int = _stats[rows[i][1]][0]
			var b: int = _stats[rows[i][1]][1]
			var ca: Color = C.G if a > b else (C.dim if a < b else C.txt)
			var cb: Color = C.G if b > a else (C.dim if b < a else C.txt)
			_t(str(a), sx + 16, ry + 3, ca, true, true, 2)
			_tr(str(b), sx + sw - 16, ry + 3, cb, true, true, 2)
			_tc(rows[i][0], sx + sw / 2.0, ry + 7, C.txt, false, false)
			if a > b:
				_t("◀", sx + 40, ry + 6, C.gm)
			if b > a:
				_tr("▶", sx + sw - 40, ry + 6, C.gm)
	# Buttons.
	var bw := 128.0
	var bx := 320 - floorf((bw * 3 + 16) / 2.0)
	if _online_match:
		_button("rematch", 320 - bw - 4, 266, bw, 22, "REMATCH", {"on": not _rematch[maxi(0, m.online.slot)]})
		_button("leave", 324, 266, bw, 22, "LEAVE ROOM", {"color": C.R if not _focused("leave") else C.G})
	else:
		_button("rematch", bx, 266, bw, 22, "NEXT GAME" if _spectate else "REMATCH")
		_button("fighters", bx + bw + 8, 266, bw, 22, "CHANGE BOTS" if _spectate else "CHANGE FIGHTERS")
		_button("menu", bx + 2 * (bw + 8), 266, bw, 22, "MAIN MENU")
	if not _focus.has(Screen.RESULTS) or not _order.has(_focus[Screen.RESULTS]):
		_focus[Screen.RESULTS] = "rematch"
	# Who still has to press rematch.
	var line := ""
	if _online_match:
		line = "WAITING FOR THE OTHER PLAYER…" if _rematch[maxi(0, m.online.slot)] else "REMATCH NEEDS BOTH PLAYERS"
	elif _spectate:
		line = "NEXT GAME IN %d…" % maxi(1, ceili(3.0 - _results_t)) if _auto else "AUTO NEXT GAME IS OFF"
	if line != "":
		var lw := _tw(line, false)
		_r(320 - lw / 2.0 - 10, 300, lw + 20, 16, Color("#05080c", 0.6))
		_tc(line, 320, 305, C.mut, false, false)
	elif not (_bot[0] or _bot[1]):
		# Either player can start the next match (user 12-12): BLUE [E] OR ORANGE [1]: PLAY AGAIN.
		var draw_line := func(dry: bool) -> int:
			var x := 0.0 if dry else _rx
			var w := 0
			for i in 2:
				var s: String = TEAM[i].name
				w += (_tw(s) if dry else _t(s, x + w, 305, TEAM[i].M)) + 4
				var key := "E" if i == 0 else "1"
				w += (_tw(key, false) + 4 if dry else _keycap(x + w, 304, key)) + 6
				if i == 0:
					w += (_tw("OR", false) if dry else _t("OR", x + w, 306, C.dim, false, false)) + 6
			w += (_tw("TO PLAY AGAIN", false) if dry else _t("TO PLAY AGAIN", x + w, 306, C.mut if _lock > 0.0 else C.G, false, false))
			return w
		var lw: int = draw_line.call(true)
		_rx = 320 - floorf(lw / 2.0)
		_r(_rx - 10, 300, lw + 20, 16, Color("#05080c", 0.6))
		draw_line.call(false)
	else:
		var hint := "PRESS E / 1 OR CLICK"
		_tc(hint, 320, 305, C.dim, false, false)


var _rx := 0.0


# ---------------------------------------------------------------- settings

func _draw_settings() -> void:
	_pic("menu_bg", 0, 0)
	_header("SETTINGS", "✓ SAVED RIGHT AWAY", C.ok, Color("#12301f"))
	if not _focus.has(Screen.SETTINGS):
		_focus[Screen.SETTINGS] = "music"
	var x := 110.0
	var w := 420.0
	var r0 := x + w - 16
	_panel(x, 36, w, 252, C.card)
	var sect := func(y: float, s: String) -> void:
		var tw := _t(s, x + 14, y, C.G, false, false)
		_r(x + 20 + tw, y + 2, w - 34 - tw, 1, C.line)
	var row := func(y: float, id: String, label: String) -> void:
		var f := _focused(id)
		var hov := Rect2(x + 4, y, w - 8, 22).has_point(_mouse)
		if f or hov:
			_r(x + 4, y, w - 8, 22, Color("#1c2a3d") if f else Color("#172231"))
		if f:
			_r(x + 4, y, 2, 22, C.G)
		_t(label, x + 16, y + 8, C.G if f else C.ink)
		_hit(id, Rect2(x + 4, y, 150, 22))
	sect.call(46, "SOUND")
	for e in [[56, "music", "MUSIC"], [80, "sfx", "SOUND EFFECTS"]]:
		row.call(e[0], e[1], e[2])
		var v: float = _cfg[e[1]]
		var f := _focused(e[1])
		_tr("%d%%" % roundi(v * 100), r0, e[0] + 8, C.G if f else C.txt)
		var bx := r0 - 162
		if f:
			_t("◀", bx - 10, e[0] + 8, C.G)
			_t("▶", r0 - 34, e[0] + 8, C.G)
		_segbar(bx, e[0] + 7, 120, 9, v, C.G if f else C.s, 10)
		for k in 11:
			_hit("%s:%.1f" % [e[1], k / 10.0], Rect2(bx - 6 + k * 12, e[0] + 3, 12, 16))
	_tr(MUSIC_CREDITS[0] + " · " + MUSIC_CREDITS[1], r0, 104, C.dim, false, false)
	sect.call(114, "SCREEN")
	var tog := func(y: float, id: String, opts: Array, sel: int) -> float:
		var tw := 2
		for o in opts:
			tw += _tw(o, false) + 8
		_toggle(id, r0 - tw, y + 6, opts, sel)
		return r0 - tw
	row.call(124, "full", "FULL SCREEN")
	var lx: float = tog.call(124, "full", ["ON", "OFF"], 0 if _cfg.full else 1)
	var it := [[["F11"], "ANYTIME"]]
	_hints(lx - _hints(0, 0, it, false, C.mut, 10, true) - 2, 130, it)
	row.call(148, "shake", "SCREEN SHAKE")
	tog.call(148, "shake", ["FULL", "LESS", "OFF"], _cfg.shake)
	row.call(172, "cards", "SHOW CONTROL CARDS IN GAME")
	tog.call(172, "cards", ["ON", "OFF"], 0 if _cfg.cards else 1)
	sect.call(206, "CONTROLS")
	_t("KEY LAYOUT", x + 16, 224, C.ink)
	_tr("VIEW ONLY FOR THE JAM", r0, 224, C.dim, false, false)
	_t("P1", x + 16, 246, TEAM[0].M)
	_hints(x + 36, 244, [[["W", "A", "S", "D"], "MOVE"], [["E"], "BANG"], [["R"], "ITEM / SHOP"]], true, C.mut, 6)
	_t("P2", x + 16, 266, TEAM[1].M)
	_hints(x + 36, 264, [[["↑", "←", "↓", "→"], "MOVE"], [["1"], "BANG"], [["2"], "ITEM / SHOP"]], true, C.mut, 6)
	_footer([[["W", "S", "/", "↑", "↓"], "ROW"], [["A", "D", "/", "←", "→"], "CHANGE VALUE"]], [[["ESC"], "BACK"]])


# ---------------------------------------------------------------- how to play

## Page 3 of HOW TO PLAY (12-11, with the tutorial): the cheat sheet for what the first two pages don't cover yet:
## stealing, the two kinds of mash, the four items. Drawn live (fighters from the game's sheets). Off until the
## person has seen it (their rule: art is shown before it goes in).
const CHEAT_SHEET := true
const ITEM_SHEETS := [["item_shoes", "SHOES", "6 S OF EXTRA SPEED."], ["item_magnet", "MAGNET", "PULLS LOOSE PARTS TO YOU FOR 5 S."],
	["item_full", "FULL", "YOUR NEXT BANG IS FULLY CHARGED AT ONCE."], ["item_shield", "SHIELD", "BLOCKS THE NEXT HIT (UP TO 10 S)."]]


func _howto_pages() -> int:
	return 4 if CHEAT_SHEET else 3


func _draw_howto() -> void:
	if _back_to == Screen.PAUSE:
		_dim(1.0)
	var last := _howto_pages() - 1
	if _page == last:
		_draw_shop_page()
	elif _page >= 2:
		_draw_cheat_sheet()
	else:
		_pic("howto1" if _page == 0 else "howto2", 0, 0)
		_howto_fixes(_page)
		if true:
			# The baked pages say "PAGE n / 2": the badge is redrawn for all the pages.
			var label := "PAGE %d / %d" % [_page + 1, last + 1]
			var w := _tw(label, false) + 10
			_r(560, 7, 70, 13, C.bar)
			_r(628 - w, 8, w, 11, K)
			_r(629 - w, 9, w - 2, 9, C.gd)
			_r(629 - w, 9, w - 2, 1, C.gm)
			_t(label, 633 - w, 11, C.G, false, false)
	_hit("back", Rect2(6, 3, 80, 20))
	_hit("page", Rect2(0, 30, 640, 300))
	if Rect2(6, 3, 80, 20).has_point(_mouse):
		_t("← BACK", 12, 10, C.ink)


## v3.12 (user 12-12 "update how to play as well"): what changed since the first two pages were baked, drawn over them.
## Page 1: the new keys (no cancel; R / 2 / right click is the item and shop key), digging, the 5-part rocket.
## Page 2: the robot's wall layers (tap 1, full 2, PERFECT 3) and its new look.
func _howto_fixes(page: int) -> void:
	if page == 0:
		var texts := {0: "WALK OVER PARTS. CARRY UP TO 3. MORE PARTS = SLOWER. A BURIED PART: TAP BANG TO DIG IT OUT.",
			1: "STEP INTO YOUR OWN BASE: EACH PART BUILDS YOUR ROCKET. 5 PARTS AND IT LIFTS OFF: YOU WIN."}
		for k in texts:
			var x := 19.0 + float(k) * 156.0
			_r(x, 162, 138, 44, C.card)
			_para(texts[k], x + 1, 166, 136, C.ink)
		var pads := [
			["P1", TEAM[0].M, [[["W", "A", "S", "D"], "MOVE"]], [[["E"], "BANG"], [["R"], "ITEM / SHOP"]]],
			["P2", TEAM[1].M, [[["↑", "←", "↓", "→"], "MOVE"]], [[["1"], "BANG"], [["2"], "ITEM / SHOP"]]],
			["VS BOT", C.G, [[["W", "A", "S", "D"], "MOVE"], [["MOUSE"], "AIM"]], [[["CLICK"], "BANG"], [["RIGHT CLICK"], "SHOP"]]],
		]
		for i in 3:
			var x := 13.0 + i * 208
			_panel(x, 221, 198, 58, C.panel)
			_t(pads[i][0], x + 8, 229, pads[i][1], true, false)
			_hints(x + 8, 242, pads[i][2], true, C.mut, 8)
			_hints(x + 8, 259, pads[i][3], true, C.mut, 8)
	else:
		_r(299, 57, 119, 34, C.card)
		_para("SHATTERS GLASS IN ONE HIT. THICK WALLS: A TAP TAKES 1 LAYER, FULL OR PERFECT 2.", 299, 59, 118, C.ink)
		_r(507, 57, 119, 34, C.card)
		_para("SLOW, CARRIES WELL, HITS HARDEST. THICK WALLS: TAP 1 LAYER, FULL 2, PERFECT ALL 3.", 507, 59, 118, C.ink)
		_r(437, 45, 62, 62, Color("#0d141f"))
		_person(LobangCharacters.Kind.HEAVY, 0, "idle", _anim(3.0, 2), 468, 104, false, 2.0, true)
		_r(93, 241, 114, 28, C.card)
		_para("A TAP TAKES A LAYER, A FULL BANG 2. THE ROBOT'S PERFECT TAKES ALL 3.", 93, 243, 112, C.ink)


## The last page (user 12-12): the two modes and the shop, every crew's three items with their price in parts.
const SHOP_PAGE := [
	[LobangCharacters.Kind.AGILE, "ZIP", [
		["ENERGY DOME", "SHUTS THEIR BASE FOR 10 S: NOTHING CAN BE DELIVERED, THEY BOUNCE OFF."],
		["POWER CORE", "ZIP HITS LIKE THE ROBOT (WALLS 1/2/3 LAYERS) UNTIL ZIP FALLS IN LAVA."],
		["REMOTE", "A SIGNAL CHASES THEM: ALL THEIR PARTS DROP, THEIR KEYS FLIP FOR 2 S."]]],
	[LobangCharacters.Kind.BALANCED, "PUFF", [
		["HOMING MISSILE", "2 SHOTS, 5 S APART. IT FLIES AT THEM: BANG IT AWAY AS IT COMES. HIT = 10 S LIMP."],
		["JETPACK", "3 HOPS: PRESS THE ITEM KEY TO HOP OVER LAVA. GONE IF YOU FALL IN."],
		["EXO MECH", "BANG THROWS THE CLAW. A CATCH PUNCHES THEM ROUND THE PLANET. 6 DENTS WRECK IT."]]],
	[LobangCharacters.Kind.HEAVY, "ROBOT", [
		["BOMB", "THROWN AHEAD, GOES OFF 1 S AFTER IT LANDS. NO BANG STOPS IT: RUN OUT OF THE RING."],
		["MAGNET", "PULLS LOOSE PARTS TO YOU, AND ONE OFF THEIR BACK IF CLOSE, EVEN OVER LAVA."],
		["ORBITAL STRIKE", "12 BEAMS FOLLOW THEM FOR ABOUT 10 S. KEEP RUNNING. THE LAST ONE NEVER MISSES."]]],
]


func _draw_shop_page() -> void:
	_r(0, 0, 640, 360, C.bg)
	_header("HOW TO PLAY", "PAGE %d / %d" % [_howto_pages(), _howto_pages()])
	# Modes and how to buy.
	_panel(14, 34, 612, 84, C.panel, C.line, C.line2)
	_t("TWO MODES", 22, 41, C.G)
	_para("CLASSIC: THE PLAIN GAME. SHOP: TRADE THE PARTS YOU CARRY FOR YOUR CREW'S GEAR. PICK THE MODE ON THE FIGHTER SCREEN (TAB).", 22, 54, 196, C.ink, true, 10)
	_r(226, 40, 1, 72, C.line)
	_t("HOW TO BUY", 234, 41, C.G)
	var steps := [
		[[["R"], ""], [["2"], ""], [["RIGHT CLICK"], "OPENS THE SHOP WHILE YOU CARRY PARTS"]],
		[[["W", "S"], "PICK"], [["R"], "BUY: 1, 2 OR 3 PARTS"]],
	]
	_hints(234, 54, steps[0], false, C.mut, 4)
	_hints(234, 66, steps[1], false, C.mut, 6)
	_para("STAND STILL WHILE THE BAR FILLS (1.5 / 2.4 / 3.6 S): A HIT BREAKS IT. THEN THE GEAR DROPS IN AND THE ITEM KEY USES IT. FALL IN LAVA AND IT'S GONE. SPENT PARTS COME BACK TO THE MAP.", 234, 80, 384, C.txt, true, 10)
	# The nine items.
	for c in 3:
		var crew: Array = SHOP_PAGE[c]
		var x := 14.0 + c * 206
		var y := 124.0
		_panel(x, y, 198, 207, C.panel, C.line, C.line2)
		_r(x + 6, y + 6, 30, 30, Color("#0d141f"))
		var kind: int = crew[0]
		var sc := 1.0
		_person(kind, c % 2, "idle", _anim(3.0, 2), x + 21, y + 33, false, sc, false)
		_t(crew[1], x + 42, y + 9, C.G)
		_t(String(LobangCharacters.DATA[kind].name), x + 42, y + 22, C.mut, false, false)
		for k in 3:
			var item: Array = crew[2][k]
			var iy := y + 44 + k * 54
			_r(x + 6, iy - 4, 186, 1, C.line)
			for pip in k + 1:
				var px := x + 8 + pip * 7
				_r(px, iy + 1, 5, 5, K)
				_r(px + 1, iy + 2, 3, 3, C.G)
			_t(item[0], x + 32, iy, C.ink)
			_para(item[1], x + 8, iy + 13, 182, C.txt, true, 10)
	_footer([[["A", "D", "/", "←", "→"], "PAGE"], [["ESC"], "BACK"]])


func _draw_cheat_sheet() -> void:
	_r(0, 0, 640, 360, C.bg)
	_header("HOW TO PLAY", "PAGE 3 / %d" % _howto_pages())
	var cards := [
		["1 · BANG", "HIT SOMEONE CARRYING PARTS: THE PARTS FLY OFF. THE ONE YOU HIT CAN'T GRAB THEM FOR 1 S."],
		["2 · EDGE MASH", "ONLY YOU ATTACK. YOUR STRIPED EDGE BRUSHES THEM: MASH BANG! WIN = BIG HIT. LOSE = THEY DODGE."],
		["3 · HEAD-ON MASH", "YOU BOTH ATTACK. TWO BANGS MEET FACE TO FACE: MASH BANG! THE WINNER'S BANG LANDS."],
	]
	for i in 3:
		var x := 14.0 + i * 206
		var y := 36.0
		_panel(x, y, 198, 172, C.panel, C.line, C.line2)
		_t(cards[i][0], x + 8, y + 7, C.G)
		_r(x + 6, y + 20, 186, 112, Color("#0d1420"))
		_cheat_vignette(i, x + 6, y + 20)
		_r(x + 6, y + 132, 186, 1, C.line)
		_para(cards[i][1], x + 8, y + 138, 182, C.txt, true, 10)
	# Items.
	var iy := 214.0
	_panel(14, iy, 404, 116, C.panel, C.line, C.line2)
	_t("ITEMS", 22, iy + 7, C.G)
	_t("SMASH A CARGO POD, GRAB THE ITEM. IT'S GONE AFTER 20 S.", 60, iy + 9, C.mut, false, false)
	for k in 4:
		var col := k % 2
		var row := k / 2
		var x := 22.0 + col * 198
		var y := iy + 26 + row * 46
		_r(x, y, 36, 36, Color("#0d1420"))
		var sh: Dictionary = skin._sheet(ITEM_SHEETS[k][0]) if skin != null else {}
		if not sh.is_empty():
			var f := _anim(8, sh.n, k * 0.3)
			_c.draw_texture_rect_region(sh.tex, Rect2(x + 2, y + 2, 32, 32), Rect2(f * sh.w, 0, sh.w, sh.h))
		_t(ITEM_SHEETS[k][1], x + 42, y + 4, C.ink)
		_para(ITEM_SHEETS[k][2], x + 42, y + 16, 148, C.mut, true, 9)
	# Tutorial pointer and the planet's two hazards that slow or stop you.
	_panel(426, iy, 200, 116, C.panel, C.line, C.line2, C.G)
	_t("NEW HERE?", 434, iy + 7, C.G)
	_para("PLAY THE TUTORIAL ON THE MAIN MENU: EIGHT SHORT STEPS, THEN A REAL MATCH.", 434, iy + 22, 184, C.txt, true, 9)
	_hints(434, iy + 50, [[["TAB"], "SKIPS A STEP"]])
	_r(432, iy + 66, 188, 1, C.line)
	_t("ALSO GOOD TO KNOW", 434, iy + 71, C.G, false, false)
	_para("HOT LAVA SLOWS YOU. A POD LANDING ON YOU KNOCKS ALL YOUR PARTS OFF.", 434, iy + 82, 184, C.mut, true, 9)
	_footer([[["A", "D", "/", "←", "→"], "PAGE"], [["ESC"], "BACK"]])


## The little scenes on the cheat sheet: short clips recorded from the real game (tools/cap_cheat.gd), drawn 1:1 on
## screen and looped, with the struggle's tug bar and big word drawn on top from the recorded data.
const CHEAT_CLIPS := ["bang", "edge", "clash"]
const CHEAT_HOLD := 1.2         # seconds the last frame stays before the clip starts again


func _cheat_vignette(i: int, x: float, y: float) -> void:
	var name: String = CHEAT_CLIPS[i]
	var tex := _img("cheat_" + name)
	var rows: Array = CHEAT_FRAMES.DATA.get(name, [])
	if tex == null or rows.is_empty():
		return
	var n := rows.size()
	var t := fmod(_clock, n / float(CHEAT_FRAMES.FPS) + CHEAT_HOLD)
	var k := mini(int(t * CHEAT_FRAMES.FPS), n - 1)
	var fw: int = CHEAT_FRAMES.W
	var fh: int = CHEAT_FRAMES.H
	_c.draw_texture_rect_region(tex, Rect2(x, y, fw * 0.5, fh * 0.5), Rect2((k % CHEAT_FRAMES.COLS) * fw, (k / CHEAT_FRAMES.COLS) * fh, fw, fh))
	var bar: float = rows[k][0]
	var word: String = rows[k][1]
	var w := fw * 0.5
	if word != "":
		var col := C.G
		if word == "CRUSHED!":
			col = TEAM[0].L
		var tw := _tw(word)
		_r(x + (w - tw) / 2.0 - 4, y + 3, tw + 8, 11, Color(0, 0, 0, 0.7))
		_tc(word, x + w / 2.0, y + 5, col)
	if bar >= 0.0:
		# The tug bar as the game shows it: blue pulls from the left, orange from the right.
		var bx := x + 33.0
		var by := y + 100.0
		var bw := 120.0
		_r(bx - 1, by - 1, bw + 2, 7, K)
		var split := roundf(bw * clampf(bar, 0.0, 1.0))
		_r(bx, by, split, 5, TEAM[0].M)
		_r(bx + split, by, bw - split, 5, TEAM[1].M)
		_r(bx + split - 1, by - 2, 2, 9, C.ink)
		_t("P1", bx - 13, by, TEAM[0].L, false, false)
		_t("P2", bx + bw + 4, by, TEAM[1].L, false, false)
	match i:
		0:
			# Orange's parts fly off; each lock ring shows how long orange must wait (about 1 s).
			if k >= n - 22:
				_tag("1 S: CAN'T GRAB BACK", x + 4, y + 102, TEAM[1].L)
		1:
			if bar < 0.0 and word == "":
				_tag("ONLY BLUE ATTACKS", x + 4, y + 102, TEAM[0].L)
		2:
			if bar < 0.0 and word == "":
				_tag("BOTH ATTACK", x + 4, y + 102, C.G)


## A small dark label with bright text, for the cheat-sheet pictures.
func _tag(s: String, x: float, y: float, c: Color) -> void:
	var w := _tw(s, false)
	_r(x, y, w + 6, 9, Color(0, 0, 0, 0.75))
	_t(s, x + 3, y + 2, c, false, false)


# ---------------------------------------------------------------- camera moments (v3.4)
## User 12-10: when a BANG lands, the camera zooms in on the two and plays the impact, everything around runs slow so
## the parts fly out slowly, then the camera pulls back and play goes on; the zoom has to feel fast and heavy. And
## the edge struggle (gameplay: match.struggle): the camera rushes in closer, bars close in top and bottom, the rest
## darkens, a tug bar between the two with each one's BANG key, then LUCKY DODGE! or CRUSHED!.
## Times are real seconds; Engine.time_scale runs the slow motion. Zoom is on top of the match camera's own fit
## (match.camera_fit()); 1.5 and 2 keep the art pixels whole.
const CINE_STOP := 0.07          # frozen frame at contact
const CINE_IN := 0.11            # punch-in (overshoots a little)
const CINE_SLOW := 0.55          # slow motion after it
const CINE_OUT := 0.34           # pull back, speeding up again
const CINE_SLOW_SCALE := 0.22
const CINE_ZOOM := 1.5
const CINE_ZOOM_BIG := 1.75      # PERFECT, a struggle won
const CINE_STRUGGLE_ZOOM := 2.0
const CINE_STRUGGLE_IN := 0.24
const CINE_GAP := 0.5            # a ram and its BANG land together: one moment, not two
var _cine := {"mode": "", "t": 0.0}
var _cine_ts := 1.0
var _cine_real := 0.0
var _cine_end := -9.0
var _cam_focus := Vector2.ZERO
var _cam := {"from": Vector2(1, 0), "to": Vector2(1, 0), "t": 0.0, "dur": 0.0, "ease": "back", "z": 1.0, "w": 0.0}
var _cam_kick := 0.0
var _mash_seen := [0, 0]
var _mash_flash := [-9.0, -9.0]


func _cine_on() -> bool:
	return screen == Screen.PLAY and not _online_match and not (_spectate and _speed > 0)


func _on_player_hit(attacker: LobangPlayer, victim: LobangPlayer, _power: float, perfect: bool, strong: bool) -> void:
	if not strong or not _cine_on():
		return
	if _cine.mode == "hit" and _cine.t < CINE_GAP:
		return
	_start_hit(attacker, victim, CINE_ZOOM_BIG if perfect or _cine.mode == "struggle" else CINE_ZOOM, "", Color.WHITE)


func _start_hit(attacker: LobangPlayer, victim: LobangPlayer, zoom: float, caption: String, col: Color) -> void:
	if _cine.mode == "":
		_cine_ts = Engine.time_scale
		_cam_focus = attacker.position.lerp(victim.position, 0.6)
	_cine = {"mode": "hit", "t": 0.0, "a": attacker, "v": victim, "caption": caption, "col": col, "out": false}
	_cam_go(zoom, 1.0, CINE_IN, "back")
	_cam_kick = 0.12


func _on_struggle_started(attacker: LobangPlayer, victim: LobangPlayer) -> void:
	if not _cine_on():
		return
	if _cine.mode == "":
		_cine_ts = Engine.time_scale
		_cam_focus = attacker.position.lerp(victim.position, 0.5)
	_cine = {"mode": "struggle", "t": 0.0, "a": attacker, "v": victim}
	_mash_seen = [0, 0]
	_mash_flash = [-9.0, -9.0]
	_cam_go(CINE_STRUGGLE_ZOOM, 1.0, CINE_STRUGGLE_IN, "back")
	_cam_kick = 0.15
	_play("perfect_in", 0.75, -6.0)


func _on_struggle_ended(attacker: LobangPlayer, victim: LobangPlayer, won: bool) -> void:
	if not _cine_on():
		return
	var i := attacker.player_number - 1 if won else victim.player_number - 1
	if won:
		# player_hit came first and started the hit; it gets the word.
		if _cine.mode != "hit":
			_start_hit(attacker, victim, CINE_ZOOM_BIG, "", Color.WHITE)
		_cine.caption = "CRUSHED!"
		_cine.col = TEAM[i].L
		_play("bang_s", 0.7, -4.0)
	elif m.get("struggle_last") and m.struggle_last.get("clash", false):
		# A head-on draw: the old CLASH, both thrown apart.
		_start_hit(attacker, victim, CINE_ZOOM_BIG, "CLASH!", C.G)
		_play("bang_s", 0.85, -4.0)
	else:
		if _cine.mode == "":
			_cine_ts = Engine.time_scale
		_cine = {"mode": "dodge", "t": 0.0, "a": attacker, "v": victim, "caption": "LUCKY DODGE!", "col": TEAM[i].L, "out": false}
		_cam_go(CINE_ZOOM_BIG, 1.0, 0.18, "inout")
		_play("perfect_in", 1.3, -6.0)


func _cam_go(zoom: float, weight: float, dur: float, ease_name: String) -> void:
	_cam.from = Vector2(_cam.z, _cam.w)
	_cam.to = Vector2(zoom, weight)
	_cam.t = 0.0
	_cam.dur = dur
	_cam.ease = ease_name


static func _ease(k: float, name: String) -> float:
	k = clampf(k, 0.0, 1.0)
	if name == "back":
		var c1 := 2.2
		return 1.0 + (c1 + 1.0) * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)
	if name == "inout":
		return 4.0 * k * k * k if k < 0.5 else 1.0 - pow(-2.0 * k + 2.0, 3.0) / 2.0
	return 1.0 - pow(1.0 - k, 3.0)


func _step_cine(real: float) -> void:
	if _cine.mode == "":
		return
	if not _cine_on() and screen != Screen.PAUSE:
		_end_cine()
		return
	_cine_real += real
	_cine.t += real
	var t: float = _cine.t
	var ts := 1.0
	match _cine.mode:
		"hit", "dodge":
			var stop := CINE_STOP if _cine.mode == "hit" else 0.0
			if t < stop:
				ts = 0.03
			elif t < CINE_IN + CINE_SLOW:
				ts = CINE_SLOW_SCALE
			elif t < CINE_IN + CINE_SLOW + CINE_OUT:
				if not _cine.out:
					_cine.out = true
					_cam_go(1.0, 0.0, CINE_OUT, "inout")
				var k := (t - CINE_IN - CINE_SLOW) / CINE_OUT
				ts = lerpf(CINE_SLOW_SCALE, 1.0, k * k)
			else:
				_end_cine()
				return
		"struggle":
			if not m.struggle.is_empty():
				for side in 2:
					if m.struggle.presses[side] > _mash_seen[side]:
						_mash_seen[side] = m.struggle.presses[side]
						_mash_flash[side] = _cine_real
						_cam_kick = maxf(_cam_kick, 0.035)
						_play("bonk", 1.5 + 0.3 * side, -20.0)
	_cine_set_ts(ts)
	# The camera follows the pair (the one hit flies), a little behind.
	var a: LobangPlayer = _cine.a
	var v: LobangPlayer = _cine.v
	var mid := a.position.lerp(v.position, 0.6 if _cine.mode == "hit" else 0.5)
	_cam_focus = _cam_focus.lerp(mid, 1.0 - exp(-10.0 * real))
	_cam.t += real
	var e := _ease(_cam.t / maxf(_cam.dur, 0.001), _cam.ease)
	_cam.z = lerpf(_cam.from.x, _cam.to.x, e)
	_cam.w = lerpf(_cam.from.y, _cam.to.y, e)
	_cam_kick = move_toward(_cam_kick, 0.0, real * 0.9)
	var fit: Array = m.camera_fit()
	m.camera.zoom = (fit[0] as Vector2) * (_cam.z + _cam_kick)
	m.camera.position = (fit[1] as Vector2).lerp(_cam_focus, clampf(_cam.w, 0.0, 1.0))


func _cine_set_ts(k: float) -> void:
	Engine.time_scale = _cine_ts * k


## Back to the normal camera and speed (end of a moment, or leaving the match).
func _end_cine() -> void:
	if _cine.mode == "":
		return
	_cine = {"mode": "", "t": 0.0}
	_cine_end = _cine_real
	Engine.time_scale = _cine_ts
	_cam = {"from": Vector2(1, 0), "to": Vector2(1, 0), "t": 0.0, "dur": 0.0, "ease": "back", "z": 1.0, "w": 0.0}
	_cam_kick = 0.0
	var fit: Array = m.camera_fit()
	m.camera.zoom = fit[0]
	m.camera.position = fit[1]


## The overlays (UI pixels, 640x360).
func _draw_cine() -> void:
	if _cine.mode == "":
		return
	var t: float = _cine.t
	var v: LobangPlayer = _cine.v
	var a: LobangPlayer = _cine.a
	var vp := _to_art(v.position)
	var ap := _to_art(a.position)
	# Bars close in for a struggle and stay through its result.
	if _cine.mode == "struggle":
		_draw_letterbox(clampf(t / 0.18, 0.0, 1.0))
	elif _cine.mode == "dodge" or _cine.caption != "":
		_draw_letterbox(clampf(1.0 - (t - CINE_IN - CINE_SLOW) / CINE_OUT, 0.0, 1.0))
	match _cine.mode:
		"hit":
			# White frame at contact, speed lines rushing in, a burst on the one hit.
			if t < 0.06:
				_r(0, 0, 640, 360, Color(1, 1, 1, 0.45 * (1.0 - t / 0.06)))
			if t < 0.32:
				_speed_lines(Vector2(320, 180), t / 0.32, Color(C.w, 0.8))
			if t < 0.4:
				_impact_burst(vp, t / 0.4, TEAM[a.player_number - 1].L)
		"dodge":
			if t < 0.3:
				_speed_lines(Vector2(320, 180), t / 0.3, Color(TEAM[v.player_number - 1].L, 0.7))
		"struggle":
			_draw_struggle(ap, vp)
	if _cine.get("caption", "") != "" and t < CINE_IN + CINE_SLOW + 0.15:
		var k: float = clampf(t / 0.08, 0.0, 1.0)
		var sh := Vector2(randf_range(-1, 1), randf_range(-1, 1)).round() if t < 0.25 else Vector2.ZERO
		var size := 3 if k >= 1.0 else 4
		_tc(_cine.caption, 320 + sh.x, 52 + sh.y, _cine.col, true, true, size)


func _draw_letterbox(k: float) -> void:
	var h := roundf(30.0 * _ease(k, "out"))
	if h <= 0.0:
		return
	_r(0, 0, 640, h, Color(K, 0.96))
	_r(0, 360 - h, 640, h, Color(K, 0.96))
	_r(0, h, 640, 1, Color(C.G, 0.35))
	_r(0, 359 - h, 640, 1, Color(C.G, 0.35))


## Lines rushing in towards `c` (k 0..1 over their life).
func _speed_lines(c: Vector2, k: float, col: Color) -> void:
	for i in 26:
		var ang := i * TAU / 26.0 + float((i * 37) % 11) * 0.03
		var d := Vector2.from_angle(ang)
		var r0 := lerpf(330.0, 120.0, _ease(k, "out")) + float((i * 53) % 40)
		var r1 := r0 + 40.0 + float((i * 29) % 30)
		var n := int((r1 - r0) / 3.0)
		var thick := 3.0 if i % 3 == 0 else 2.0
		for j in n:
			var q := (c + d * (r0 + j * 3.0)).round()
			_r(q.x, q.y, thick, thick, Color(col, col.a * (1.0 - k * k)))


## A comic impact star on the one hit: spikes shooting out, a hot middle.
func _impact_burst(c: Vector2, k: float, col: Color) -> void:
	var c0 := c + Vector2(0, -8)
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12.0 + 0.2)
		var len := (10.0 + float((i * 7) % 3) * 6.0) * _ease(k * 1.6, "out")
		var n := int(len / 2.0)
		for j in n:
			var q := (c0 + d * (6.0 + j * 2.0)).round()
			_r(q.x, q.y, 2, 2, Color(C.w if j < n / 2 else col, 1.0 - k))
	var rr := 6.0 * (1.0 - k)
	_r(c0.x - rr, c0.y - rr, rr * 2.0, rr * 2.0, Color(C.w, 0.9 * (1.0 - k)))


func _draw_struggle(ap: Vector2, vp: Vector2) -> void:
	var s: Dictionary = m.struggle
	var t: float = _cine.t
	# Darken around the two.
	var box := Rect2(Vector2(320, 176) - Vector2(118, 74), Vector2(236, 148))
	var dark := Color(K, 0.66 * clampf(t / 0.2, 0.0, 1.0))
	_r(0, 30, 640, box.position.y - 30, dark)
	_r(0, box.end.y, 640, 330 - box.end.y, dark)
	_r(0, box.position.y, box.position.x, box.size.y, dark)
	_r(box.end.x, box.position.y, 640 - box.end.x, box.size.y, dark)
	if s.is_empty():
		return
	var a: LobangPlayer = s.attacker
	var v: LobangPlayer = s.victim
	var go: bool = s.t >= 0.0
	# Title.
	var clash: bool = s.get("clash", false)
	if not go and clash:
		# Head-on: the two BANGs meet.
		var sh := Vector2(randf_range(-1, 1), randf_range(-1, 1)).round() if float(s.t) < 0.15 - float(m.struggle_intro) else Vector2.ZERO
		_tc("CLASH!", 320 + sh.x, 38 + sh.y, C.w, true, true, 4)
	elif not go:
		_tc("READY...", 320, 40, C.mut, true, true, 2)
	else:
		var pulse := 3 if int(_cine_real * 8.0) % 2 == 0 or s.t > 0.3 else 4
		_tc("MASH BANG!", 320, 38, C.G, true, true, pulse)
	# The tug bar: each side in the colour of the one standing on that side of the screen.
	var a_left := ap.x <= vp.x
	var left: LobangPlayer = a if a_left else v
	var right: LobangPlayer = v if a_left else a
	var tug_left: float = float(s.tug) if a_left else -float(s.tug)
	# Sparks where the two strain against each other.
	if go:
		var mid := (ap + vp) * 0.5 + Vector2(0, -10)
		for i in 7:
			var d := Vector2.from_angle(randf() * TAU)
			var q := (mid + d * randf_range(2.0, 14.0)).round()
			_r(q.x, q.y, 2, 2, C.G if i % 2 == 0 else C.w)
	var bx := 170.0
	var bw := 300.0
	var by := 262.0
	var bh := 16.0
	var mx := roundf(320.0 + tug_left * bw * 0.5)
	_r(bx - 72, by - 20, bw + 144, bh + 42, Color(K, 0.9))
	_r(bx - 72, by - 20, bw + 144, 1, Color(C.G, 0.5))
	_r(bx - 72, by + bh + 21, bw + 144, 1, Color(C.G, 0.5))
	_r(bx - 3, by - 3, bw + 6, bh + 6, C.w)
	_r(bx - 2, by - 2, bw + 4, bh + 4, K)
	_r(bx, by, mx - bx, bh, TEAM[left.player_number - 1].M)
	_r(mx, by, bx + bw - mx, bh, TEAM[right.player_number - 1].M)
	_r(bx, by, mx - bx, 3, TEAM[left.player_number - 1].L)
	_r(mx, by, bx + bw - mx, 3, TEAM[right.player_number - 1].L)
	_r(bx, by + bh - 3, mx - bx, 3, TEAM[left.player_number - 1].D)
	_r(mx, by + bh - 3, bx + bw - mx, 3, TEAM[right.player_number - 1].D)
	# The two win lines at the ends.
	_r(bx + 2, by - 1, 1, bh + 2, Color(C.w, 0.5))
	_r(bx + bw - 3, by - 1, 1, bh + 2, Color(C.w, 0.5))
	# The marker: a bright post with a glow that pulses on each press.
	var glow := 0.25 + 0.5 * clampf(1.0 - (_cine_real - maxf(float(_mash_flash[0]), float(_mash_flash[1]))) / 0.12, 0.0, 1.0)
	_r(mx - 5, by - 7, 10, bh + 14, Color(C.G, glow * 0.6))
	_r(mx - 3, by - 6, 6, bh + 12, K)
	_r(mx - 2, by - 5, 4, bh + 10, C.w)
	_r(319, by + bh + 2, 2, 3, Color(C.w, 0.5))
	# Time left: a line under the bar.
	var left_t := clampf(1.0 - float(s.t) / maxf(m.struggle_time, 0.01), 0.0, 1.0) if go else 1.0
	_r(bx, by + bh + 7, roundf(bw * left_t), 2, Color(C.G, 0.85))
	# Each side: who, their key (it lights on each press), presses, and what they're after.
	for side in 2:
		var who: LobangPlayer = left if side == 0 else right
		var idx: int = 0 if who == a else 1
		var i := who.player_number - 1
		var x := bx - 8 if side == 0 else bx + bw + 8
		var lit: bool = _cine_real - float(_mash_flash[idx]) < 0.08
		var key := "BOT" if who.is_bot else ("CLICK" if who.mouse_controls else ("E" if i == 0 else "1"))
		var label := "P%d" % (i + 1)
		var goal := "SMASH!" if who == a or clash else "ESCAPE!"
		var kw := _tw(key, true) + 4
		var kx := x - kw if side == 0 else x
		if lit:
			_r(kx - 2, by + 1, kw + 4, 15, TEAM[i].L)
		_keycap(kx, by + 3, key, true)
		if side == 0:
			_tr(label, x, by - 15, TEAM[i].L)
			_tr(goal, x, by + bh + 5, Color(TEAM[i].L, 0.85), false)
			_tr(str(s.presses[idx]), kx - 5, by + 5, C.w)
		else:
			_t(label, x, by - 15, TEAM[i].L)
			_t(goal, x, by + bh + 5, Color(TEAM[i].L, 0.85), false)
			_t(str(s.presses[idx]), kx + kw + 5, by + 5, C.w)
