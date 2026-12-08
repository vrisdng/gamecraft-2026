extends Node

## Watch bots play. Open bot/watch.tscn in Godot and press F6 (or run the game normally and press B on the start screen).
## Keys here: F1 / F2 = blue / orange is a bot or a person (from the next match).  F3 / F4 = change blue / orange bot style.
##            F6 = show or hide bot paths.  F7 = game speed x1 / x2 / x4.  The usual keys pick characters (A/D, arrows) and maps (M).
## When both sides are bots the next match starts by itself. A running bot record sits in the bar at the bottom.
## Command line extras after --:  p1=agile p2=heavy s1=GREEDY s2=HUNTER map=0 quit_after_matches=1

const KINDS := {"agile": LobangCharacters.Kind.AGILE, "balanced": LobangCharacters.Kind.BALANCED, "heavy": LobangCharacters.Kind.HEAVY}
const SPEEDS := [1.0, 2.0, 4.0]

var main: Node
var speed_at := 0
var wins := [0, 0]
var draws := 0
var matches := 0
var quit_after := 0
var hint: Label
var _restart_left := 2.0
var _was_playing := false


func _ready() -> void:
	main = load("res://main.tscn").instantiate()
	add_child(main)
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		if parts.size() == 2:
			args[parts[0]] = parts[1]
	if args.has("p1"):
		main.picks[0] = KINDS[args.p1]
	if args.has("p2"):
		main.picks[1] = KINDS[args.p2]
	LobangBot.side_styles = [args.get("s1", "AUTO"), args.get("s2", "AUTO")]
	LobangBot.show_paths = true
	if args.has("map"):
		main.arena.level_path = LobangLevels.LIST[clampi(int(args.map), 0, LobangLevels.LIST.size() - 1)]
		main.arena.build()
		main._on_level_built()
		main.ui.level_name = main.arena.level_name
	quit_after = int(args.get("quit_after_matches", "0"))
	main.bots.assign([true, true])
	main._apply_picks()
	main.ui.refresh_picks()
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var bar := ColorRect.new()
	bar.color = Color(0.02, 0.03, 0.05, 0.92)
	bar.position = Vector2(0, 694)
	bar.size = Vector2(1280, 26)
	layer.add_child(bar)
	hint = Label.new()
	hint.position = Vector2(12, 698)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	layer.add_child(hint)
	_apply()


func _side(i: int) -> String:
	if not main.bots[i]:
		return "PERSON"
	var style: String = LobangBot.side_styles[i]
	if style == "AUTO":
		style = "AUTO=" + LobangBot.AUTO_STYLE.get(main.picks[i], "MIXED")
	return "BOT " + style


func _apply() -> void:
	# Live brains pick up a style change straight away.
	for brain in main._brains:
		brain.style_name = LobangBot.side_styles[brain.index]
	main.ui.refresh_picks()
	hint.text = "BLUE: %s   ORANGE: %s   |  F1/F2 bot on/off  F3/F4 style  F6 paths  F7 speed x%d   |  record: blue %d  orange %d  draw %d" % [
		_side(0), _side(1), int(SPEEDS[speed_at]), wins[0], wins[1], draws]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_F1, KEY_F2:
			var i := 0 if key.physical_keycode == KEY_F1 else 1
			main.bots[i] = not main.bots[i]
		KEY_F3, KEY_F4:
			var i := 0 if key.physical_keycode == KEY_F3 else 1
			var at := LobangBot.STYLE_ORDER.find(LobangBot.side_styles[i])
			LobangBot.side_styles[i] = LobangBot.STYLE_ORDER[posmod(at + 1, LobangBot.STYLE_ORDER.size())]
		KEY_F6:
			LobangBot.show_paths = not LobangBot.show_paths
		KEY_F7:
			speed_at = (speed_at + 1) % SPEEDS.size()
			Engine.time_scale = SPEEDS[speed_at]
			Engine.physics_ticks_per_second = 60 * int(SPEEDS[speed_at])
			Engine.max_physics_steps_per_frame = 8 * int(SPEEDS[speed_at])
		_:
			return
	_apply()
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if main.playing:
		_was_playing = true
		return
	if _was_playing:
		_was_playing = false
		matches += 1
		var target: int = main.target_score
		if main.scores[0] >= target:
			wins[0] += 1
		elif main.scores[1] >= target:
			wins[1] += 1
		else:
			draws += 1
		_restart_left = 3.0
		_apply()
		if quit_after > 0 and matches >= quit_after:
			get_tree().quit()
			return
	if main.bots[0] and main.bots[1]:
		_restart_left -= delta / Engine.time_scale
		if _restart_left <= 0.0:
			_restart_left = 3.0
			main.start_match()
			_apply()
	hint.text = hint.text
