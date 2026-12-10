extends Control
## Title and match setup. The round result still uses Interface's overlay panel.

signal local_requested(versus_bot: bool, level: String, characters: Array, bot_slots: Array)
signal online_requested(level: String, character: int)

enum Mode { HOME, SHARED, PVE, PVP }

const GOLD := Color("#ffd464")
const BLUE := Color("#76caff")
const ORANGE := Color("#ffad71")
const INK := Color("#f4f3ee")
const MUTED := Color("#b9c4cf")
const SURFACE := Color("#18232e")
const BORDER := Color("#415061")
const MODE_NAMES := ["", "Shared-screen Play (beta)", "PvE", "PvP (online)"]
const MAP_NOTES := {
	"level_3_four_corners.gd": "Four wreck sites around two central bases.",
	"level_2_back_to_back.gd": "Central bases with wreckage at opposite ends.",
	"level_1_wide.gd": "Wide lanes, corner doors and serving hatches.",
	"level_1.gd": "The original house with bases at opposite ends.",
}
## Rocket sizes to pick from in local play (12-09: the person wants to try 3 and 5).
const ROCKET_PARTS := [3, 4, 5]
const CLASS_NOTES := ["Fast and small enough to slip through narrow gaps.", "An all-rounder who can break brick walls.", "Slow but hard to knock back. Can ram through brick."]
const PORTRAITS := [
	[preload("res://art/img/agile_blue_idle_32x32_2f.png"), preload("res://art/img/mid_blue_idle_32x32_2f.png"), preload("res://art/img/heavyA_blue_idle_32x32_2f.png")],
	[preload("res://art/img/agile_orange_idle_32x32_2f.png"), preload("res://art/img/mid_orange_idle_32x32_2f.png"), preload("res://art/img/heavyA_orange_idle_32x32_2f.png")],
]

var mode := Mode.HOME
var bot_ready := false
var target_score := 5
var content: VBoxContainer
var first_button: Button
var map_paths := {}
var character_picks := {}
var shared_bots := [false, false]
var map_buttons: Array[Button] = []
var map_preview: Control
var map_note: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for choice in [Mode.SHARED, Mode.PVE, Mode.PVP]:
		map_paths[choice] = LobangLevels.LIST[0]
		character_picks[choice] = [LobangCharacters.Kind.BALANCED, LobangCharacters.Kind.BALANCED]


func show_mode(next: Mode) -> void:
	mode = next
	show()
	if content != null:
		var old_page := content.get_parent()
		remove_child(old_page)
		old_page.queue_free()
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content = VBoxContainer.new()
	content.custom_minimum_size.x = 1120
	content.add_theme_constant_override("separation", 20)
	center.add_child(content)
	if mode == Mode.HOME:
		_build_home()
	else:
		_build_setup()
	first_button.grab_focus()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101821"))
	for x in range(0, int(size.x), 32):
		for y in range(0, int(size.y), 32):
			draw_rect(Rect2(x, y, 2, 2), Color("#24323f"))
	draw_rect(Rect2(0, 0, size.x * 0.5, 5), BLUE)
	draw_rect(Rect2(size.x * 0.5, 0, size.x * 0.5, 5), ORANGE)


func _build_home() -> void:
	var logo := HBoxContainer.new()
	logo.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(logo)
	_add_portrait(logo, 0, LobangCharacters.Kind.AGILE, 110)
	logo.add_child(label("LOBANG!", 82, GOLD))
	_add_portrait(logo, 1, LobangCharacters.Kind.HEAVY, 110)
	var objective := label("Grab the wreckage. First to build a %d-part rocket wins." % target_score, 24, MUTED)
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(objective)
	var divider := Control.new()
	divider.custom_minimum_size.y = 14
	content.add_child(divider)
	content.add_child(label("Choose a mode", 23, INK))
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 16)
	content.add_child(modes)
	first_button = _mode_card(modes, Mode.SHARED, BLUE, "Two players on one keyboard.\nBots can fill either slot.")
	var pve := _mode_card(modes, Mode.PVE, GOLD, "Play solo against a bot.\nWASD to move. Mouse to aim.")
	pve.disabled = not bot_ready
	_mode_card(modes, Mode.PVP, ORANGE, "Play a friend online.\nCreate a room or join with a code.")


func _mode_card(parent: HBoxContainer, choice: Mode, accent: Color, detail: String) -> Button:
	var button := make_button("", accent)
	button.custom_minimum_size = Vector2(0, 166)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.accessibility_name = MODE_NAMES[choice]
	button.add_theme_stylebox_override("pressed", _style(Color("#384b5b"), accent))
	parent.add_child(button)
	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 10)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 24
	body.offset_right = -24
	body.add_child(label(MODE_NAMES[choice] + "  →", 23, accent))
	body.add_child(label(detail, 17, MUTED))
	button.pressed.connect(show_mode.bind(choice))
	return button


func _build_setup() -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	content.add_child(top)
	first_button = make_button("←  Modes")
	top.add_child(first_button)
	first_button.pressed.connect(show_mode.bind(Mode.HOME))
	top.add_child(label(MODE_NAMES[mode], 36, INK))

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	content.add_child(columns)
	var maps := section(columns, 350)
	maps.add_child(label("Host map" if mode == Mode.PVP else "Map", 25, INK))
	map_preview = Control.new()
	map_preview.custom_minimum_size.y = 126
	map_preview.draw.connect(_draw_map)
	maps.add_child(map_preview)
	map_buttons.clear()
	for path in LobangLevels.LIST:
		var button := make_button(map_title(path))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		maps.add_child(button)
		map_buttons.append(button)
		button.pressed.connect(_select_map.bind(path))
	map_note = label("", 15, MUTED)
	map_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	maps.add_child(map_note)
	_select_map(map_paths[mode])
	if mode != Mode.PVP:
		maps.add_child(label("Rocket parts to win", 19, INK))
		var parts_row := HBoxContainer.new()
		parts_row.add_theme_constant_override("separation", 7)
		maps.add_child(parts_row)
		for parts: int in ROCKET_PARTS:
			var option := make_button(str(parts))
			option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			parts_row.add_child(option)
			option.pressed.connect(func() -> void:
				target_score = parts
				_show_parts(parts_row)
			)
		_show_parts(parts_row)

	var roster := section(columns)
	roster.add_child(label("Characters" if mode != Mode.PVP else "Your character", 25, INK))
	_add_character(roster, 0, "Blue · Player 1" if mode == Mode.SHARED else "You")
	if mode != Mode.PVP:
		_add_character(roster, 1, "Orange · Player 2" if mode == Mode.SHARED else "Orange · Bot")
	else:
		roster.add_child(label("Your opponent picks their own character.", 17, MUTED))

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	content.add_child(footer)
	var hint := "Blue: WASD + E   •   Orange: Arrow keys + Enter"
	if mode == Mode.PVE:
		hint = "WASD to move   •   Mouse to aim   •   Hold and release left click to BANG"
	elif mode == Mode.PVP:
		hint = "The host chooses the map. Join a room to play on the host’s map."
	var hint_label := label(hint, 17, MUTED)
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint_label)
	var action := make_button("Room setup  →" if mode == Mode.PVP else "Start match  →", GOLD, true)
	action.custom_minimum_size.x = 200
	footer.add_child(action)
	action.pressed.connect(_submit)


func _add_character(parent: VBoxContainer, slot: int, heading: String) -> void:
	var accent := BLUE if slot == 0 else ORANGE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var portrait := _add_portrait(row, slot, character_picks[mode][slot], 96)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 5)
	row.add_child(details)
	var roles := HBoxContainer.new()
	details.add_child(roles)
	var role := label(heading, 20, accent)
	role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roles.add_child(role)
	if mode == Mode.SHARED and bot_ready:
		var bot := make_button("Bot: On" if shared_bots[slot] else "Bot: Off", accent)
		bot.custom_minimum_size.y = 32
		roles.add_child(bot)
		bot.pressed.connect(func() -> void:
			shared_bots[slot] = not shared_bots[slot]
			bot.text = "Bot: On" if shared_bots[slot] else "Bot: Off"
		)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 7)
	details.add_child(choices)
	var description := label("", 16, MUTED)
	for kind in LobangCharacters.ORDER:
		var option := make_button(LobangCharacters.DATA[kind].name.capitalize(), accent)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choices.add_child(option)
		option.pressed.connect(func() -> void:
			character_picks[mode][slot] = kind
			_show_character(choices, portrait, description, slot)
		)
	details.add_child(description)
	_show_character(choices, portrait, description, slot)


func _show_character(choices: HBoxContainer, portrait: TextureRect, description: Label, slot: int) -> void:
	var kind: int = character_picks[mode][slot]
	var accent := BLUE if slot == 0 else ORANGE
	for index in range(choices.get_child_count()):
		style_button(choices.get_child(index), accent, LobangCharacters.ORDER[index] == kind)
	_set_portrait(portrait, slot, kind)
	description.text = CLASS_NOTES[kind]


func _submit() -> void:
	if mode == Mode.PVP:
		online_requested.emit(map_paths[mode], character_picks[mode][0])
	else:
		local_requested.emit(mode == Mode.PVE, map_paths[mode], character_picks[mode], shared_bots)


func _show_parts(row: HBoxContainer) -> void:
	for index in range(row.get_child_count()):
		style_button(row.get_child(index), GOLD, ROCKET_PARTS[index] == target_score)


func _select_map(path: String) -> void:
	map_paths[mode] = path
	map_note.text = MAP_NOTES.get(path.get_file(), "")
	for index in range(map_buttons.size()):
		style_button(map_buttons[index], GOLD, LobangLevels.LIST[index] == path)
	map_preview.queue_redraw()


func _draw_map() -> void:
	var data: Dictionary = load(map_paths[mode]).DATA
	var floor_rect: Rect2 = data.floor
	var scale_factor := minf((map_preview.size.x - 12) / floor_rect.size.x, (map_preview.size.y - 12) / floor_rect.size.y)
	var origin := (map_preview.size - floor_rect.size * scale_factor) * 0.5
	var project := func(rect: Rect2) -> Rect2:
		return Rect2(origin + (rect.position - floor_rect.position) * scale_factor, rect.size * scale_factor)
	var field := Rect2(origin, floor_rect.size * scale_factor)
	map_preview.draw_rect(field, Color("#2b3b47"))
	var homes: Array = data.get("homes", [
		Rect2(floor_rect.position, Vector2(144, floor_rect.size.y)),
		Rect2(floor_rect.end.x - 144, floor_rect.position.y, 144, floor_rect.size.y),
	])
	for slot in range(homes.size()):
		map_preview.draw_rect(project.call(homes[slot]), (BLUE if slot == 0 else ORANGE).darkened(0.45))
	var fixed: Dictionary = data.get("fixed", {})
	var center: Vector2 = data.get("center", floor_rect.get_center())
	for layout in [data.get("half", {}), fixed]:
		for pit in layout.get("pits", []):
			map_preview.draw_rect(project.call(pit), Color("#0e151e"))
			if layout != fixed and data.get("symmetry") == "turn":
				map_preview.draw_rect(project.call(Rect2(center * 2 - pit.end, pit.size)), Color("#0e151e"))
		for wall in layout.get("walls", []):
			for piece in wall.rects:
				map_preview.draw_rect(project.call(piece), Color("#81909e"))
				if layout != fixed and data.get("symmetry") == "turn":
					map_preview.draw_rect(project.call(Rect2(center * 2 - piece.end, piece.size)), Color("#81909e"))
	for zone in fixed.get("spawn_zones", [fixed.get("spawn_zone", Rect2(center, Vector2.ZERO))]):
		map_preview.draw_circle(project.call(zone).get_center(), 4, GOLD)
	map_preview.draw_rect(field, BORDER, false, 2)


static func map_title(path: String) -> String:
	var data: Dictionary = load(path).DATA
	return data.name.get_slice(": ", 1).capitalize() if ": " in data.name else data.name


static func label(words: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = words
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func section(parent: Control, width := 0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	if width == 0:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := _style(SURFACE, BORDER)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 16
	box.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", box)
	parent.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	panel.add_child(stack)
	return stack


static func make_button(words: String, accent := GOLD, selected := false) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size", 17)
	style_button(button, accent, selected)
	return button


static func style_button(button: Button, accent: Color, selected: bool) -> void:
	button.add_theme_stylebox_override("normal", _style(accent if selected else Color("#24323f"), accent if selected else BORDER))
	button.add_theme_stylebox_override("hover", _style(accent.lightened(0.2) if selected else Color("#304354"), accent))
	button.add_theme_stylebox_override("pressed", _style(accent, accent))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, INK, 2))
	button.add_theme_stylebox_override("disabled", _style(SURFACE, BORDER))
	var foreground := Color("#111923") if selected else INK
	button.add_theme_color_override("font_color", foreground)
	button.add_theme_color_override("font_hover_color", foreground)
	button.add_theme_color_override("font_focus_color", foreground)
	button.add_theme_color_override("font_pressed_color", Color("#111923"))


static func _style(fill: Color, edge: Color, thickness := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(thickness)
	box.set_corner_radius_all(8)
	box.content_margin_left = 14
	box.content_margin_right = 14
	return box


static func _add_portrait(parent: Control, slot: int, kind: int, extent: float) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(extent, extent)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(portrait)
	_set_portrait(portrait, slot, kind)
	return portrait


static func _set_portrait(portrait: TextureRect, slot: int, kind: int) -> void:
	var frame := AtlasTexture.new()
	frame.atlas = PORTRAITS[slot][kind]
	frame.region = Rect2(0, 0, 32, 32)
	portrait.texture = frame
