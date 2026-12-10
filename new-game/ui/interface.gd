class_name LobangUI
extends Control

signal start_requested(versus_bot: bool)
signal menu_requested
signal resume_requested

const PLAY_MENU := preload("res://ui/play_menu.gd")

var play_menu := PLAY_MENU.new()

var players: Array[LobangPlayer]
var scores: Array[int]
var target_score: int
var picks: Array[int] = []
var level_name := ""
var has_switch := true
var bots: Array[bool] = [false, false]
## Whether res://bot/bot_brain.gd exists (B does nothing without it).
var bot_ready := false
var notice := ""
var online_slot := -1
var victory := false
var pause_open := false

@onready var overlay: ColorRect = $Overlay
@onready var title: Label = $Overlay/Panel/Content/Title
@onready var instructions: Label = $Overlay/Panel/Content/Instructions
@onready var button: Button = $Overlay/Panel/Content/Modes/Play
@onready var secondary_button: Button = $Overlay/Panel/Content/Modes/Secondary


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.add_child(play_menu)
	PLAY_MENU.style_button(button, PLAY_MENU.GOLD, true)
	PLAY_MENU.style_button(secondary_button, PLAY_MENU.GOLD, false)
	button.pressed.connect(_primary_pressed)
	secondary_button.pressed.connect(_secondary_pressed)


func _input(event: InputEvent) -> void:
	if not pause_open:
		return
	if event.is_action_pressed(&"p1_cancel") or event.is_action_pressed(&"pause_match"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		menu_requested.emit()


func _primary_pressed() -> void:
	if pause_open:
		resume_requested.emit()
	else:
		start_requested.emit(victory and players[0].mouse_controls)


func _secondary_pressed() -> void:
	if pause_open or victory:
		menu_requested.emit()
	else:
		start_requested.emit(true)


func show_start(mode := PLAY_MENU.Mode.HOME) -> void:
	victory = false
	refresh_picks()
	$Overlay/Panel.hide()
	overlay.show()
	play_menu.bot_ready = bot_ready
	play_menu.target_score = target_score
	play_menu.show_mode(mode)


func show_pause() -> void:
	pause_open = true
	get_tree().paused = true
	title.text = "Paused"
	title.modulate = PLAY_MENU.GOLD
	instructions.text = "Press R to resume"
	button.text = "Resume"
	secondary_button.text = "Main menu"
	secondary_button.show()
	play_menu.hide()
	$Overlay/Panel.show()
	overlay.show()
	button.grab_focus()


func close_pause() -> void:
	if pause_open:
		pause_open = false
		hide_overlay()
		get_tree().paused = false


func _exit_tree() -> void:
	if pause_open:
		get_tree().paused = false


func show_victory(player: LobangPlayer) -> void:
	victory = true
	title.text = "%s rocket lifts off!" % ("Blue" if player.player_number == 1 else "Orange")
	title.modulate = player.team_color
	button.text = "Rematch"
	secondary_button.text = "Main menu" if online_slot < 0 else "Leave room"
	secondary_button.show()
	play_menu.hide()
	$Overlay/Panel.show()
	refresh_picks()
	overlay.show()
	button.grab_focus()


func refresh_picks() -> void:
	var versus_bot := victory and players[0].mouse_controls
	var characters: Array[String] = []
	for index in range(picks.size()):
		var data: Dictionary = LobangCharacters.DATA[picks[index]]
		var use_bot := index == 1 if versus_bot else bots[index]
		characters.append("P%d%s  %s" % [index + 1, "  [BOT]" if use_bot else "", data.name])
	var details := "%s\n%s" % [level_name, "   ·   ".join(characters)]
	if victory:
		instructions.text = ("BLUE  %d   /   %d  ORANGE\n\n" % scores) + details
	else:
		instructions.text = details


func hide_overlay() -> void:
	button.release_focus()
	secondary_button.release_focus()
	overlay.hide()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if players.size() != 2:
		return
	var font := ThemeDB.fallback_font
	# Layout for the 1280 x 720 screen (12-08): HUD on top, field 70-630, control cards at the bottom.
	draw_string(font, Vector2(540, 36), "L O B A N G !", HORIZONTAL_ALIGNMENT_CENTER, 200, 26, Color("#ffcf59"))
	draw_string(font, Vector2(540, 57), "ROCKET: %d PARTS" % target_score, HORIZONTAL_ALIGNMENT_CENTER, 200, 13, Color("#b0bfd0"))
	if online_slot < 0:
		draw_string(font, Vector2(420, 36), "[P] Pause", HORIZONTAL_ALIGNMENT_CENTER, 112, 15, PLAY_MENU.MUTED)
		if players[0].mouse_controls:
			_draw_control_card(Rect2(24, 638, 500, 76), 0, "YOU", true)
			draw_string(font, Vector2(756, 680), "ORANGE BOT  •  Esc to leave", HORIZONTAL_ALIGNMENT_CENTER, 500, 16, Color("#b0bfd0"))
		else:
			_draw_control_card(Rect2(24, 638, 500, 76), 0, "PLAYER 1", false)
			_draw_control_card(Rect2(756, 638, 500, 76), 1, "PLAYER 2", false)
	else:
		var card_x := 24.0 if online_slot == 0 else 756.0
		_draw_control_card(Rect2(card_x, 638, 500, 76), online_slot, "YOU", true)
		var other_x := 756.0 if online_slot == 0 else 24.0
		draw_string(font, Vector2(other_x, 680), "PVP (ONLINE)  •  Esc to leave", HORIZONTAL_ALIGNMENT_CENTER, 500, 16, Color("#b0bfd0"))
	var rules := "Walls block BANG. Brick: 1 hit. Thick: shows hits left. Steel: never. "
	rules += "SWITCH opens or shuts the middle gates. F11: full screen." if has_switch else "Heavy lunges through brick and people. F11: full screen."
	var tip := notice if not notice.is_empty() else rules
	draw_multiline_string(font, Vector2(534, 652), tip, HORIZONTAL_ALIGNMENT_CENTER, 212, 12, 5, Color("#ffcf59") if not notice.is_empty() else Color("#b0bfd0"))
	_draw_player_hud(0, Rect2(24, 6, 380, 58), "P1  BLUE")
	_draw_player_hud(1, Rect2(876, 6, 380, 58), "P2  ORANGE")


func _draw_player_hud(index: int, panel: Rect2, name_text: String) -> void:
	var player := players[index]
	var accent := player.team_color
	var font := ThemeDB.fallback_font
	var origin := panel.position
	draw_rect(panel, Color("#172130"))
	draw_rect(Rect2(origin, Vector2(3, panel.size.y)), accent)
	draw_string(font, origin + Vector2(15, 24), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, accent)
	draw_string(font, origin + Vector2(150, 24), "%d / %d" % [scores[index], target_score], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	var pip_width := minf(26.0, 180.0 / target_score - 4.0)
	for pip in range(target_score):
		draw_rect(Rect2(origin + Vector2(15 + pip * (pip_width + 4), 40), Vector2(pip_width, 10)), accent if pip < scores[index] else Color("#344457"))

	var fraction := 1.0 - player.cooldown_left / maxf(player.cooldown_duration, 0.01)
	var status := "BANG READY" if player.cooldown_left == 0.0 else "BANG %.1fs" % player.cooldown_left
	var meter_color := accent
	if player.charging:
		fraction = player.charge_fraction()
		var danger := player.charge_time >= player.overcharge_time * 0.8
		status = "RELEASE!" if danger else "CHARGE %d%%" % roundi(fraction * 100)
		meter_color = Color("#ff635e") if danger else Color("#ffd45d")
		if player.in_perfect():
			status = "PERFECT!"
			meter_color = Color("#80edff")
	draw_string(font, origin + Vector2(235, 24), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, meter_color)
	draw_rect(Rect2(origin + Vector2(235, 40), Vector2(127, 10)), Color("#344457"))
	draw_rect(Rect2(origin + Vector2(235, 40), Vector2(127 * clampf(fraction, 0, 1), 10)), meter_color)

func _draw_control_card(card: Rect2, index: int, player_label: String, mouse_controls: bool) -> void:
	var font := ThemeDB.fallback_font
	var origin := card.position
	var accent := players[index].team_color
	var uses_wasd := mouse_controls or index == 0
	var move_keys := ["W", "A", "S", "D"] if uses_wasd else ["↑", "←", "↓", "→"]
	var bang_key := "E" if index == 0 else "Enter"
	if mouse_controls:
		bang_key = "Left click"
	var cancel_key := "R" if uses_wasd else "Backspace"
	draw_rect(card, Color("#1c2635"))
	draw_rect(card, Color("#35465b"), false, 1)
	draw_string(font, origin + Vector2(16, 19), "%s  %s" % [player_label, LobangCharacters.DATA[players[index].kind].name], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, accent)
	if players[index].is_bot:
		draw_string(font, origin + Vector2(16, 51), "BOT", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#b0bfd0"))
		return
	var movement_label := "Move" if mouse_controls else "Move and aim"
	draw_string(font, origin + Vector2(135, 65), movement_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#b0bfd0"))
	if mouse_controls:
		draw_string(font, origin + Vector2(135, 45), "Aim with mouse", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#b0bfd0"))
	_draw_keycap(origin + Vector2(52, 24), move_keys[0])
	for key_index in range(3):
		_draw_keycap(origin + Vector2(16 + 36 * key_index, 48), move_keys[key_index + 1])
	for binding in [[248, bang_key, "Hold / release", 100], [360, cancel_key, "Cancel charge", 120]]:
		_draw_keycap(origin + Vector2(binding[0], 22), binding[1], binding[3])
		draw_string(font, origin + Vector2(binding[0], 64), binding[2], HORIZONTAL_ALIGNMENT_CENTER, binding[3], 13, accent)


func _draw_keycap(origin: Vector2, key_label: String, width: float = 32.0) -> void:
	var cap := Rect2(origin, Vector2(width, 23))
	draw_rect(cap, Color("#303d50"))
	draw_rect(cap, Color("#586981"), false, 1)
	draw_string(ThemeDB.fallback_font, origin + Vector2(0, 17), key_label, HORIZONTAL_ALIGNMENT_CENTER, width, 15, Color("#f5f8ff"))
