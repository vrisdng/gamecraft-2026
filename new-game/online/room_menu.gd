extends Control

signal requested(url: String, code: String, create: bool)
signal left

var panel: PanelContainer
var online_button: Button
var endpoint: LineEdit
var code: LineEdit
var status: Label
var create_button: Button
var join_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	online_button = _button("Online 1v1")
	add_child(online_button)
	online_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	online_button.offset_left = -100
	online_button.offset_right = 100
	online_button.offset_top = -132
	online_button.offset_bottom = -90
	online_button.pressed.connect(_open_or_leave)

	var shade := StyleBoxFlat.new()
	shade.bg_color = Color("#172130")
	shade.set_corner_radius_all(12)
	shade.content_margin_left = 24
	shade.content_margin_right = 24
	shade.content_margin_top = 24
	shade.content_margin_bottom = 24
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", shade)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	panel.add_child(center)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 460
	content.add_theme_constant_override("separation", 12)
	center.add_child(content)
	var heading := Label.new()
	heading.text = "Online 1v1"
	heading.add_theme_font_size_override("font_size", 30)
	content.add_child(heading)
	endpoint = LineEdit.new()
	endpoint.placeholder_text = "Server address"
	endpoint.text = "ws://127.0.0.1:8080"
	endpoint.max_length = 250
	content.add_child(endpoint)
	code = LineEdit.new()
	code.placeholder_text = "Room code"
	code.max_length = 6
	content.add_child(code)
	var buttons := HBoxContainer.new()
	content.add_child(buttons)
	create_button = _button("Create Room")
	join_button = _button("Join Room")
	buttons.add_child(create_button)
	buttons.add_child(join_button)
	create_button.pressed.connect(func() -> void: _request(true))
	join_button.pressed.connect(func() -> void: _request(false))
	var back := _button("Back")
	content.add_child(back)
	back.pressed.connect(func() -> void: left.emit())
	status = Label.new()
	status.add_theme_color_override("font_color", Color("#ffcf59"))
	content.add_child(status)
	panel.hide()


func _button(label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 38
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func _request(create: bool) -> void:
	requested.emit(endpoint.text.strip_edges(), code.text.strip_edges().to_upper(), create)


func set_status(message: String, busy: bool) -> void:
	status.text = message
	create_button.disabled = busy
	join_button.disabled = busy
	endpoint.editable = not busy
	code.editable = not busy


func is_open() -> bool:
	return panel.visible


func close_panel() -> void:
	panel.hide()
	online_button.hide()


func show_leave() -> void:
	online_button.text = "Leave Room"
	online_button.show()


func _open_or_leave() -> void:
	if online_button.text == "Leave Room":
		left.emit()
	else:
		panel.show()
		online_button.hide()


func reset(message: String) -> void:
	online_button.text = "Online 1v1"
	set_status(message, false)
	panel.visible = not message.is_empty()
	online_button.visible = message.is_empty()
