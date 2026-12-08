class_name LobangUI
extends Control

signal start_requested(versus_bot: bool)
signal menu_requested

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

@onready var overlay: ColorRect = $Overlay
@onready var title: Label = $Overlay/Panel/Content/Title
@onready var instructions: Label = $Overlay/Panel/Content/Instructions
@onready var button: Button = $Overlay/Panel/Content/Modes/Play
@onready var secondary_button: Button = $Overlay/Panel/Content/Modes/Secondary


func _ready() -> void:
	button.pressed.connect(func() -> void: start_requested.emit(victory and players[0].mouse_controls))
	secondary_button.pressed.connect(_secondary_pressed)


func _secondary_pressed() -> void:
	if victory:
		menu_requested.emit()
	else:
		start_requested.emit(true)


func show_start() -> void:
	victory = false
	title.text = "Lobang!"
	title.modulate = Color("#ffcf59")
	button.text = "Shared-screen play"
	secondary_button.text = "Player vs Bot"
	secondary_button.visible = bot_ready
	refresh_picks()
	overlay.show()
	button.grab_focus()


func show_victory(player: LobangPlayer) -> void:
	victory = true
	title.text = "%s wins!" % ("Blue" if player.player_number == 1 else "Orange")
	title.modulate = player.team_color
	button.text = "Rematch"
	secondary_button.text = "Main menu"
	secondary_button.visible = online_slot < 0
	refresh_picks()
	overlay.show()
	button.grab_focus()


func refresh_picks() -> void:
	var lines := ""
	if victory:
		lines = "BLUE  %d   /   %d  ORANGE\n\n" % scores
	else:
		lines = "Grab the gold and carry it to your bank. First to %d wins.\nHold BANG to charge (you slow down), release to lunge and blast.\n\n" % target_score
	lines += "Map: %s   (M to change)\nPick a character:  P1 A / D      P2 ← / →\n" % level_name
	for index in range(picks.size()):
		var data: Dictionary = LobangCharacters.DATA[picks[index]]
		var who := ""
		if index < bots.size() and bots[index]:
			who = "  [BOT]"
		lines += "\nP%d%s  %s  —  %s" % [index + 1, who, data.name, data.blurb]
	instructions.text = lines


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
	draw_string(font, Vector2(540, 57), "FIRST TO %d" % target_score, HORIZONTAL_ALIGNMENT_CENTER, 200, 13, Color("#b0bfd0"))
	if online_slot < 0:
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
		draw_string(font, Vector2(other_x, 680), "ONLINE 1v1  •  Esc to leave", HORIZONTAL_ALIGNMENT_CENTER, 500, 16, Color("#b0bfd0"))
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
