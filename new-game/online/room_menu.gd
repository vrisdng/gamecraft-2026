extends Control

signal requested(url: String, code: String, create: bool)
signal left

const MENU := preload("res://ui/play_menu.gd")

var panel: PanelContainer
var endpoint: LineEdit
var code: LineEdit
var summary: Label
var status: Label
var create_button: Button
var join_button: Button
var back_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = PanelContainer.new()
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color("#101821")
	panel.add_theme_stylebox_override("panel", shade)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	panel.add_child(center)
	var stack := VBoxContainer.new()
	stack.custom_minimum_size.x = 600
	stack.add_theme_constant_override("separation", 18)
	center.add_child(stack)

	back_button = MENU.make_button("←  Match setup")
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.pressed.connect(func() -> void: left.emit())
	stack.add_child(back_button)
	stack.add_child(MENU.label("PvP (online)", 44, MENU.INK))
	summary = MENU.label("", 18, MENU.MUTED)
	stack.add_child(summary)

	var content := MENU.section(stack)
	content.add_child(MENU.label("Server address", 16, MENU.MUTED))
	endpoint = _field(content, "wss://…", 250)
	endpoint.text = "wss://168-144-242-215.sslip.io/"
	content.add_child(MENU.label("Room code", 16, MENU.MUTED))
	code = _field(content, "Enter a code to join a friend", 6)
	code.text_submitted.connect(func(_text: String) -> void:
		if not join_button.disabled:
			_request(false)
	)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)
	create_button = MENU.make_button("Create room", MENU.GOLD, true)
	join_button = MENU.make_button("Join room")
	for button in [create_button, join_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	create_button.pressed.connect(_request.bind(true))
	join_button.pressed.connect(_request.bind(false))
	status = MENU.label("", 17, MENU.GOLD)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 28
	stack.add_child(status)
	panel.hide()


func _field(parent: Control, placeholder: String, limit: int) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.max_length = limit
	field.custom_minimum_size.y = 42
	field.add_theme_font_size_override("font_size", 18)
	parent.add_child(field)
	return field


func open(level: String, character: int) -> void:
	var character_name: String = LobangCharacters.DATA[character].name.capitalize()
	summary.text = "%s if you host  ·  Your character: %s" % [MENU.map_title(level), character_name]
	set_status("", false)
	panel.show()
	code.grab_focus()


func _request(create: bool) -> void:
	requested.emit(endpoint.text.strip_edges(), code.text.strip_edges().to_upper(), create)


func set_status(message: String, busy: bool) -> void:
	status.text = message
	create_button.disabled = busy
	join_button.disabled = busy
	endpoint.editable = not busy
	code.editable = not busy
	if busy:
		back_button.grab_focus()


func is_open() -> bool:
	return panel.visible


func close_panel() -> void:
	panel.hide()
