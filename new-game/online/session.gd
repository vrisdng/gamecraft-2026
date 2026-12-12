extends Node

const VIEW := preload("res://online/snapshot.gd")
const MENU := preload("res://online/room_menu.gd")
const ACTIONS := [&"charge", &"release", &"item"]
const SEND_INTERVAL := 0.05
const MAX_CONNECTIONS := 8
const CODE_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var game: Node2D
var socket: WebSocketMultiplayerPeer
var server := false
var slot := -1
var room_code := ""
var members: Array[int] = []
var connections: Array[int] = []
var ready_again: Array[int] = []
var menu: Control
var snapshot: RefCounted
var request: Dictionary
var send_left := 0.0
var connect_left := 0.0
var round_started := false
var shown_winner := -1
var last_input: Dictionary = {}
var selected_level := LobangLevels.LIST[0]
var selected_character := LobangCharacters.Kind.BALANCED
var room_level := LobangLevels.LIST[0]
var room_characters: Array[int] = [LobangCharacters.Kind.BALANCED, LobangCharacters.Kind.BALANCED]


func _ready() -> void:
	snapshot = VIEW.new(game)
	server = OS.get_cmdline_user_args().has("--server")
	if server:
		start_server()
	else:
		menu = MENU.new()
		game.ui.overlay.add_child(menu)
		menu.requested.connect(connect_room)
		menu.left.connect(leave_room)
		game.ui.play_menu.online_requested.connect(_open_room_menu)
		game.ui.start_requested.disconnect(game.start_local_match)
		game.ui.start_requested.connect(_local_or_rematch)


func start_server() -> void:
	var port_text := OS.get_environment("LOBANG_PORT")
	var port := 8080 if port_text.is_empty() else int(port_text)
	socket = WebSocketMultiplayerPeer.new()
	var result := socket.create_server(port, "127.0.0.1")
	if result != OK:
		push_error("Lobang server could not listen: %s" % error_string(result))
		get_tree().quit(1)
		return
	socket.peer_connected.connect(_accept_connection)
	socket.peer_disconnected.connect(_peer_left)
	game.blast_shown.connect(_broadcast_blast)
	print("Lobang server listening on ws://127.0.0.1:%d" % port)


func _open_room_menu(level: String, character: int) -> void:
	selected_level = level
	selected_character = character
	game.ui.play_menu.hide()
	menu.open(level, character)


func connect_room(url: String, code: String, create: bool) -> void:
	if socket != null:
		return
	if not (url.begins_with("ws://") or url.begins_with("wss://")):
		menu.set_status("Enter a ws:// or wss:// server URL.", false)
		return
	if not create and code.length() != 6:
		menu.set_status("Enter the six-character room code.", false)
		return
	request = {"type": "create" if create else "join", "code": code,
		"level": selected_level, "character": selected_character}
	socket = WebSocketMultiplayerPeer.new()
	if socket.create_client(url) != OK:
		leave_room("Could not open that server URL.")
		return
	connect_left = 8.0
	menu.set_status("Connecting…", true)


func captures_input() -> bool:
	return server or (menu != null and (menu.is_open() or socket != null))


func read_input(event: InputEvent) -> void:
	if not server and event.is_action_pressed(&"ui_cancel"):
		leave_room()
		get_viewport().set_input_as_handled()
		return
	if server or slot < 0 or not round_started or shown_winner >= 0:
		return
	for index in range(ACTIONS.size()):
		var matched := false
		match index:
			0: matched = event.is_action_pressed("mouse_bang")
			1: matched = event.is_action_released("mouse_bang")
			2: matched = event.is_action_pressed("mouse_item") or event.is_action_pressed("p1_item")
		if matched:
			var aim := game.get_global_mouse_position()
			if event is InputEventMouse:
				aim = game.get_canvas_transform().affine_inverse() * event.position
			_send(1, {"type": "input", "move": game.players[0].keyboard_move(), "aim": aim, "action": index})
			return


func _process(delta: float) -> void:
	if socket == null:
		return
	socket.poll()
	if not server:
		var status := socket.get_connection_status()
		if status == MultiplayerPeer.CONNECTION_DISCONNECTED:
			leave_room("Disconnected from the server.")
			return
		if not request.is_empty():
			connect_left -= delta
			if connect_left <= 0.0:
				leave_room("Connection timed out.")
				return
			if status == MultiplayerPeer.CONNECTION_CONNECTED:
				_send(1, request)
				request = {}
		elif slot < 0:
			connect_left -= delta
			if connect_left <= 0.0:
				leave_room("Server did not respond.")
				return
	for index in range(mini(socket.get_available_packet_count(), 64)):
		var sender := socket.get_packet_peer()
		var bytes := socket.get_packet()
		if bytes.size() > (1024 if server else 65536):
			continue
		var packet: Variant = bytes_to_var(bytes)
		if packet is Dictionary:
			if server:
				_server_message(sender, packet)
			else:
				_client_message(packet)
			if socket == null:
				return
	send_left -= delta
	if send_left > 0.0 or not round_started:
		return
	send_left = SEND_INTERVAL
	if server:
		for index in range(members.size()):
			if Time.get_ticks_msec() - int(last_input.get(members[index], 0)) > 500:
				game.players[index].remote_move = Vector2.ZERO
		_broadcast({"type": "state", "state": snapshot.capture()})
	elif shown_winner < 0:
		_send(1, {"type": "input", "move": game.players[0].keyboard_move(), "aim": game.get_global_mouse_position()})


func _accept_connection(peer: int) -> void:
	if connections.size() >= MAX_CONNECTIONS:
		socket.disconnect_peer(peer)
	else:
		connections.append(peer)


func _server_message(sender: int, packet: Dictionary) -> void:
	var index := members.find(sender)
	match packet.get("type"):
		"create":
			if index >= 0 or not members.is_empty():
				_send(sender, {"type": "error", "message": "The server already has a room."})
				return
			room_code = ""
			for character in range(6):
				room_code += CODE_ALPHABET[randi_range(0, CODE_ALPHABET.length() - 1)]
			room_level = _valid_level(packet.get("level"))
			room_characters[0] = _valid_character(packet.get("character"))
			members.append(sender)
			_send(sender, {"type": "room", "slot": 0, "code": room_code})
		"join":
			if index >= 0 or members.size() != 1 or packet.get("code") != room_code:
				_send(sender, {"type": "error", "message": "Room code is invalid or the room is full."})
				return
			room_characters[1] = _valid_character(packet.get("character"))
			members.append(sender)
			_send(sender, {"type": "room", "slot": 1, "code": room_code})
			_start_round()
		"input":
			if index < 0 or not game.playing:
				return
			var player: LobangPlayer = game.players[index]
			var move: Variant = packet.get("move")
			if move is Vector2 and move.is_finite():
				player.remote_move = move.limit_length()
				last_input[sender] = Time.get_ticks_msec()
			var aim: Variant = packet.get("aim")
			if aim is Vector2 and aim.is_finite():
				player.remote_aim = aim
			var action: Variant = packet.get("action")
			if action is int and action >= 0 and action < ACTIONS.size() and player._actions.size() < 8:
				player.bot_press(ACTIONS[action], player.remote_aim)
		"rematch":
			if index < 0 or game.playing or not round_started or ready_again.has(sender):
				return
			ready_again.append(sender)
			if ready_again.size() == 2:
				_start_round()


func _valid_level(level: Variant) -> String:
	return level if level is String and LobangLevels.LIST.has(level) else LobangLevels.LIST[0]


func _valid_character(character: Variant) -> int:
	return character if character is int and LobangCharacters.ORDER.has(character) else LobangCharacters.Kind.BALANCED


func _start_round() -> void:
	ready_again.clear()
	last_input.clear()
	game.select_level(room_level)
	game.picks.assign(room_characters)
	game.start_match()
	for player in game.players:
		player.remote_input = true
		player.remote_move = Vector2.ZERO
		player.remote_aim = Vector2.INF
	round_started = true
	_broadcast({"type": "start", "level": room_level})
	_broadcast({"type": "state", "state": snapshot.capture()})


func _peer_left(peer: int) -> void:
	connections.erase(peer)
	if not members.has(peer):
		return
	members.erase(peer)
	_broadcast({"type": "error", "message": "The other player left the room."})
	members.clear()
	ready_again.clear()
	game.playing = false
	round_started = false


func _client_message(packet: Dictionary) -> void:
	match packet.get("type"):
		"room":
			slot = packet.slot
			menu.set_status("Room %s  •  Waiting for player 2" % packet.code, true)
		"start":
			round_started = true
			game.ui.online_slot = slot
			shown_winner = -1
			snapshot.begin(_valid_level(packet.get("level")))
			game.ui.button.disabled = false
			menu.close_panel()
			game.ui.hide_overlay()
		"state":
			snapshot.apply(packet.state)
			var winner: int = packet.state.winner
			if winner >= 0 and winner != shown_winner:
				shown_winner = winner
				game.ui.show_victory(game.players[winner])
				game.ui.instructions.text = "BLUE  %d   /   %d  ORANGE\nBoth players must choose Rematch." % game.scores
		"blast":
			game._visual_blast(packet.point, packet.radius, packet.color, packet.caption, packet.facing, packet.get("beam", Vector3.ZERO))
		"error":
			leave_room(packet.message)


func _local_or_rematch(versus_bot: bool) -> void:
	if socket == null:
		if not menu.is_open():
			game.start_local_match(versus_bot)
	elif shown_winner >= 0:
		_send(1, {"type": "rematch"})
		game.ui.button.text = "Waiting for opponent…"
		game.ui.button.disabled = true


func leave_room(message := "") -> void:
	if socket != null:
		socket.close()
		socket = null
	request = {}
	slot = -1
	round_started = false
	shown_winner = -1
	snapshot.end()
	game.ui.online_slot = -1
	game.ui.button.disabled = false
	game.ui.show_start(game.ui.PLAY_MENU.Mode.PVP)
	if message.is_empty():
		menu.close_panel()
	else:
		_open_room_menu(selected_level, selected_character)
		menu.set_status(message, false)


func _broadcast_blast(point: Vector2, radius: float, color: Color, caption: String, facing: Vector2, beam: Vector3) -> void:
	_broadcast({"type": "blast", "point": point, "radius": radius, "color": color, "caption": caption, "facing": facing, "beam": beam})


func _broadcast(packet: Dictionary) -> void:
	for peer in members:
		_send(peer, packet)


func _send(peer: int, packet: Dictionary) -> void:
	socket.set_target_peer(peer)
	socket.put_packet(var_to_bytes(packet))
