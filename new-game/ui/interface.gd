class_name LobangUI
extends Control

signal start_requested

var players: Array[LobangPlayer]
var scores: Array[int]
var target_score: int
var notice := ""

@onready var overlay: ColorRect = $Overlay
@onready var title: Label = $Overlay/Panel/Content/Title
@onready var instructions: Label = $Overlay/Panel/Content/Instructions
@onready var button: Button = $Overlay/Panel/Content/Play


func _ready() -> void:
	button.pressed.connect(func() -> void: start_requested.emit())


func show_start() -> void:
	title.text = "Lobang!"
	title.modulate = Color("#ffcf59")
	instructions.text = "Grab gold from the middle. Bank it at your base.\nFirst to %d wins. Your own base protects you.\n\nP1  WASD · E · Q · R     P2  Arrows · Enter · Slash · Backspace\nTap BANG for a quick blast. Hold and release for a bigger blast.\nHold too long and you'll stun yourself and drop your gold." % target_score
	button.text = "Start match"
	overlay.show()
	button.grab_focus()


func show_victory(player: LobangPlayer) -> void:
	title.text = "%s wins!" % ("Blue" if player.player_number == 1 else "Orange")
	title.modulate = player.team_color
	instructions.text = "BLUE  %d   /   %d  ORANGE" % scores
	button.text = "Rematch"
	overlay.show()
	button.grab_focus()


func hide_overlay() -> void:
	button.release_focus()
	overlay.hide()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if players.size() != 2:
		return
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(460, 52), "L O B A N G !", HORIZONTAL_ALIGNMENT_CENTER, 200, 26, Color("#ffcf59"))
	draw_string(font, Vector2(460, 77), "FIRST TO %d" % target_score, HORIZONTAL_ALIGNMENT_CENTER, 200, 13, Color("#b0bfd0"))
	_draw_control_card(Rect2(32, 592, 520, 92), players[0].team_color, "PLAYER 1", ["W", "A", "S", "D"], "E", "Q", "R")
	_draw_control_card(Rect2(568, 592, 520, 92), players[1].team_color, "PLAYER 2", ["↑", "←", "↓", "→"], "Enter", "/", "Backspace")
	var tip := notice if not notice.is_empty() else "Carry up to 3 gold. Hold BANG for more reach and release just before full charge for a Perfect BANG."
	draw_string(font, Vector2(32, 707), tip, HORIZONTAL_ALIGNMENT_CENTER, 1056, 15, Color("#ffcf59") if not notice.is_empty() else Color("#b0bfd0"))
	_draw_player_hud(0, Rect2(32, 19, 380, 72), "P1  BLUE")
	_draw_player_hud(1, Rect2(708, 19, 380, 72), "P2  ORANGE")


func _draw_player_hud(index: int, panel: Rect2, name_text: String) -> void:
	var player := players[index]
	var accent := player.team_color
	var font := ThemeDB.fallback_font
	var origin := panel.position
	draw_rect(panel, Color("#172130"))
	draw_rect(Rect2(origin, Vector2(3, panel.size.y)), accent)
	draw_string(font, origin + Vector2(15, 26), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, accent)
	draw_string(font, origin + Vector2(150, 26), "%d / %d" % [scores[index], target_score], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	var pip_width := minf(26.0, 180.0 / target_score - 4.0)
	for pip in range(target_score):
		draw_rect(Rect2(origin + Vector2(15 + pip * (pip_width + 4), 46), Vector2(pip_width, 10)), accent if pip < scores[index] else Color("#344457"))

	var fraction := 1.0 - player.cooldown_left / maxf(player.cooldown_duration, 0.01)
	var status := "BANG READY" if player.cooldown_left == 0.0 else "BANG %.1fs" % player.cooldown_left
	var meter_color := accent
	if player.charging:
		fraction = player.charge_fraction()
		var danger := player.charge_time >= player.overcharge_time * 0.8
		status = "RELEASE!" if danger else "CHARGE %d%%" % roundi(fraction * 100)
		meter_color = Color("#ff635e") if danger else Color("#ffd45d")
		if player.charge_time >= player.full_charge_time - player.perfect_window and fraction < 1.0:
			status = "PERFECT!"
			meter_color = Color("#80edff")
	draw_string(font, origin + Vector2(235, 26), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, meter_color)
	draw_rect(Rect2(origin + Vector2(235, 46), Vector2(127, 10)), Color("#344457"))
	draw_rect(Rect2(origin + Vector2(235, 46), Vector2(127 * clampf(fraction, 0, 1), 10)), meter_color)

func _draw_control_card(card: Rect2, accent: Color, player_label: String, move_keys: Array[String], bang_key: String, dash_key: String, cancel_key: String) -> void:
	var font := ThemeDB.fallback_font
	var origin := card.position
	draw_rect(card, Color("#1c2635"))
	draw_rect(card, Color("#35465b"), false, 1)
	draw_string(font, origin + Vector2(16, 23), player_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, accent)
	draw_string(font, origin + Vector2(143, 65), "Move", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#b0bfd0"))
	_draw_keycap(origin + Vector2(52, 28), move_keys[0])
	for index in range(3):
		_draw_keycap(origin + Vector2(16 + 36 * index, 58), move_keys[index + 1])
	var index := 0 if player_label == "PLAYER 1" else 1
	var dash_status := "Dash %.1fs" % players[index].dash_ready_in if players[index].dash_ready_in > 0.0 else "Dash"
	for binding in [[214, bang_key, "BANG!", 62], [304, dash_key, dash_status, 62], [394, cancel_key, "Cancel BANG", 105]]:
		_draw_keycap(origin + Vector2(binding[0], 29), binding[1], binding[3])
		draw_string(font, origin + Vector2(binding[0], 75), binding[2], HORIZONTAL_ALIGNMENT_CENTER, binding[3], 13, accent)


func _draw_keycap(origin: Vector2, key_label: String, width: float = 32.0) -> void:
	var cap := Rect2(origin, Vector2(width, 26))
	draw_rect(cap, Color("#303d50"))
	draw_rect(cap, Color("#586981"), false, 1)
	draw_string(ThemeDB.fallback_font, origin + Vector2(0, 18), key_label, HORIZONTAL_ALIGNMENT_CENTER, width, 15, Color("#f5f8ff"))
