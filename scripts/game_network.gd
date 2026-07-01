extends Control

var board: GameBoard
var cam: Camera2D

# UI Nodes
var ui_lobby: Panel
var ui_ip_input: LineEdit
var ui_status: Label
var ui_hud: Control
var ui_p1_score: Label
var ui_p2_score: Label
var ui_winner_panel: Panel
var ui_winner_label: Label

var is_host: bool = false
const PORT = 12345

func _ready() -> void:
	# 1. Background shader
	var shader_rect = ColorRect.new()
	shader_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shader_rect)
	var shader = load("res://assets/shader_starfield.gdshader")
	if shader:
		var mat = ShaderMaterial.new()
		mat.shader = shader
		shader_rect.material = mat

	# 2. Setup Viewport/Camera
	var viewport_container = SubViewportContainer.new()
	viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport_container.stretch = true
	add_child(viewport_container)
	
	var sub_viewport = SubViewport.new()
	sub_viewport.disable_3d = true
	viewport_container.add_child(sub_viewport)
	
	# Instantiate Board
	var board_scene = load("res://scenes/shared/board.tscn")
	board = board_scene.instantiate()
	sub_viewport.add_child(board)
	
	# Connect board signals
	board.score_changed.connect(_on_score_changed)
	board.game_over.connect(_on_game_over)
	
	# Camera
	cam = Camera2D.new()
	cam.position = Vector2(Global.COLS * Global.CELL_SIZE / 2.0, Global.ROWS * Global.CELL_SIZE / 2.0)
	sub_viewport.add_child(cam)
	
	# 3. Network Lobby UI
	_create_lobby_ui()
	
	# 4. HUD
	_create_hud_ui()
	
	# Set up multiplayer connection signals
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connection_success)
	multiplayer.connection_failed.connect(_on_connection_fail)
	multiplayer.server_disconnected.connect(_on_server_disconnect)

func _create_lobby_ui() -> void:
	ui_lobby = Panel.new()
	ui_lobby.custom_minimum_size = Vector2(400, 300)
	ui_lobby.set_anchors_preset(Control.PRESET_CENTER)
	ui_lobby.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_lobby.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(ui_lobby)
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.12, 0.95)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.1, 0.6, 0.9, 0.8)
	style.corner_radius_top_left = 8
	style_lobby_styling(style)
	
	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 15)
	ui_lobby.add_child(vbox)
	
	var title = Label.new()
	title.text = "NETWORK MULTIPLAYER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	vbox.add_child(title)
	
	# Host button
	var btn_host = Button.new()
	btn_host.text = "HOST SERVER (Port 12345)"
	btn_host.custom_minimum_size = Vector2(280, 45)
	btn_host.pressed.connect(_on_host_pressed)
	vbox.add_child(btn_host)
	
	# Separator label
	var or_lbl = Label.new()
	or_lbl.text = "— OR —"
	or_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(or_lbl)
	
	# IP address input
	var ip_hbox = HBoxContainer.new()
	ip_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(ip_hbox)
	
	var ip_lbl = Label.new()
	ip_lbl.text = "Host IP: "
	ip_hbox.add_child(ip_lbl)
	
	ui_ip_input = LineEdit.new()
	ui_ip_input.text = "127.0.0.1"
	ui_ip_input.custom_minimum_size = Vector2(180, 35)
	ip_hbox.add_child(ui_ip_input)
	
	# Join button
	var btn_join = Button.new()
	btn_join.text = "JOIN SERVER"
	btn_join.custom_minimum_size = Vector2(280, 45)
	btn_join.pressed.connect(_on_join_pressed)
	vbox.add_child(btn_join)
	
	ui_status = Label.new()
	ui_status.text = "Idle"
	ui_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_status.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	vbox.add_child(ui_status)
	
	# Back to menu
	var btn_back = Button.new()
	btn_back.text = "Cancel / Back"
	btn_back.custom_minimum_size = Vector2(120, 30)
	btn_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	vbox.add_child(btn_back)

func style_lobby_styling(style: StyleBoxFlat) -> void:
	ui_lobby.add_theme_stylebox_override("panel", style)

func _create_hud_ui() -> void:
	ui_hud = Control.new()
	ui_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_hud.visible = false
	add_child(ui_hud)
	
	ui_p1_score = Label.new()
	ui_p1_score.text = "P1: 0"
	ui_p1_score.add_theme_font_size_override("font_size", 20)
	ui_p1_score.add_theme_color_override("font_color", Color(0, 0.8, 1.0))
	ui_p1_score.position = Vector2(20, 20)
	ui_hud.add_child(ui_p1_score)
	
	ui_p2_score = Label.new()
	ui_p2_score.text = "P2: 0"
	ui_p2_score.add_theme_font_size_override("font_size", 20)
	ui_p2_score.add_theme_color_override("font_color", Color(1.0, 0.2, 0.6))
	ui_p2_score.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ui_p2_score.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui_p2_score.position = Vector2(-20, 20)
	ui_hud.add_child(ui_p2_score)
	
	var btn_disconnect = Button.new()
	btn_disconnect.text = "Disconnect"
	btn_disconnect.custom_minimum_size = Vector2(140, 40)
	btn_disconnect.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_disconnect.position = Vector2(20, -20)
	btn_disconnect.grow_vertical = Control.GROW_DIRECTION_BEGIN
	btn_disconnect.pressed.connect(_on_disconnect_pressed)
	ui_hud.add_child(btn_disconnect)
	
	# Winner Screen
	ui_winner_panel = Panel.new()
	ui_winner_panel.custom_minimum_size = Vector2(400, 200)
	ui_winner_panel.set_anchors_preset(Control.PRESET_CENTER)
	ui_winner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_winner_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	ui_winner_panel.visible = false
	ui_hud.add_child(ui_winner_panel)
	
	var pstyle = StyleBoxFlat.new()
	pstyle.bg_color = Color(0.05, 0.05, 0.08, 0.95)
	pstyle.border_width_left = 3
	pstyle.border_width_right = 3
	pstyle.border_width_top = 3
	pstyle.border_width_bottom = 3
	pstyle.border_color = Color(1.0, 0.0, 0.5, 0.8)
	ui_winner_panel.add_theme_stylebox_override("panel", pstyle)
	
	var pvbox = VBoxContainer.new()
	pvbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	pvbox.alignment = BoxContainer.ALIGNMENT_CENTER
	ui_winner_panel.add_child(pvbox)
	
	ui_winner_label = Label.new()
	ui_winner_label.text = "PLAYER 1 WINS!"
	ui_winner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_winner_label.add_theme_font_size_override("font_size", 28)
	pvbox.add_child(ui_winner_label)
	
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	pvbox.add_child(spacer)
	
	var btn_lobby = Button.new()
	btn_lobby.text = "Return to Lobby"
	btn_lobby.custom_minimum_size = Vector2(180, 40)
	btn_lobby.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_lobby.pressed.connect(_on_return_to_lobby)
	pvbox.add_child(btn_lobby)

# ----------------- NETWORKING EVENT HANDLERS -----------------

func _on_host_pressed() -> void:
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_server(PORT, 2)
	if err != OK:
		ui_status.text = "Error hosting: %d" % err
		return
	multiplayer.multiplayer_peer = peer
	is_host = true
	ui_status.text = "Server hosted. Waiting for players..."
	ui_ip_input.editable = false
	
	# Host view is normal camera
	cam.rotation_degrees = 0.0

func _on_join_pressed() -> void:
	var ip = ui_ip_input.text.strip_edges()
	if ip == "":
		ip = "127.0.0.1"
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_client(ip, PORT)
	if err != OK:
		ui_status.text = "Error joining: %d" % err
		return
	multiplayer.multiplayer_peer = peer
	is_host = false
	ui_status.text = "Connecting to %s..." % ip
	ui_ip_input.editable = false
	
	# Client view is rotated 180 degrees
	cam.rotation_degrees = 180.0

func _on_peer_connected(id: int) -> void:
	if is_host:
		ui_status.text = "Peer %d connected! Starting game..." % id
		# Wait a small frame and start game
		get_tree().create_timer(0.5).timeout.connect(start_network_match)

func _on_peer_disconnected(id: int) -> void:
	ui_status.text = "Player disconnected."
	board.end_match(1 if is_host else 2)

func _on_connection_success() -> void:
	ui_status.text = "Connected successfully!"

func _on_connection_fail() -> void:
	ui_status.text = "Connection failed."
	_reset_networking()

func _on_server_disconnect() -> void:
	ui_status.text = "Server disconnected."
	_reset_networking()

func _reset_networking() -> void:
	multiplayer.multiplayer_peer = null
	ui_lobby.visible = true
	ui_hud.visible = false
	ui_ip_input.editable = true
	board.reset_board()

func _on_disconnect_pressed() -> void:
	_reset_networking()

func _on_return_to_lobby() -> void:
	ui_winner_panel.visible = false
	ui_lobby.visible = true
	ui_hud.visible = false
	_reset_networking()

func start_network_match() -> void:
	# Host initializes board and sends start signal
	if is_host:
		board.start_game(false)
		rpc("client_start_game")
		ui_lobby.visible = false
		ui_hud.visible = true
		_update_hud_labels()

@rpc("any_peer", "call_local")
func client_start_game() -> void:
	board.start_game(false)
	ui_lobby.visible = false
	ui_hud.visible = true
	_update_hud_labels()

func _update_hud_labels() -> void:
	ui_p1_score.text = "P1 (Host) Score: %d" % board.p1_score
	ui_p2_score.text = "P2 (Client) Score: %d" % board.p2_score

# ----------------- INPUT PROCESSING & SYNC -----------------

func _unhandled_input(event: InputEvent) -> void:
	if not board or not board.active:
		return
		
	if is_host:
		# Host controls Player 1 (WASD + Space)
		if event.is_action_pressed("ui_p1_left", true) or event.is_echo():
			if Input.is_key_pressed(KEY_A):
				if board.move_piece(1, -1, 0):
					rpc("sync_p1_piece", board.p1_pos, board.p1_rot)
		if event.is_action_pressed("ui_p1_right", true) or event.is_echo():
			if Input.is_key_pressed(KEY_D):
				if board.move_piece(1, 1, 0):
					rpc("sync_p1_piece", board.p1_pos, board.p1_rot)
		if event.is_action_pressed("ui_p1_down", true) or event.is_echo():
			if Input.is_key_pressed(KEY_S):
				# Host moves and locks P1 piece authoritatively
				board.drop_piece(1, false)
				rpc("sync_p1_piece", board.p1_pos, board.p1_rot)
				_broadcast_grid_state()
		if event.is_action_pressed("ui_p1_rotate", true):
			if Input.is_key_pressed(KEY_W):
				if board.rotate_piece(1, 1):
					rpc("sync_p1_piece", board.p1_pos, board.p1_rot)
		if event.is_action_pressed("ui_p1_hard_drop", true):
			if Input.is_key_pressed(KEY_SPACE):
				board.drop_piece(1, true)
				rpc("sync_p1_piece", board.p1_pos, board.p1_rot)
				_broadcast_grid_state()
	else:
		# Client controls Player 2 (WASD/Arrows, but we can map Arrow keys normally here since camera is rotated 180!)
		# From the Client's 180-degree perspective:
		# Left Arrow is Left on client's screen, which means Right in world coord (+X).
		# Right Arrow is Right on client's screen, which means Left in world coord (-X).
		# Down Arrow is Down on client's screen, which means Up in world coord (-Y).
		var moved = false
		var rotated = false
		var hard_dropped = false
		var soft_dropped = false
		
		if event.is_action_pressed("ui_p2_left", true) or event.is_echo():
			if Input.is_key_pressed(KEY_LEFT):
				# Locally move
				if board.move_piece(2, 1, 0): moved = true
		if event.is_action_pressed("ui_p2_right", true) or event.is_echo():
			if Input.is_key_pressed(KEY_RIGHT):
				if board.move_piece(2, -1, 0): moved = true
		if event.is_action_pressed("ui_p2_down", true) or event.is_echo():
			if Input.is_key_pressed(KEY_DOWN):
				# Just soft drop locally. The host handles actual lock, client asks host to sync
				soft_dropped = true
		if event.is_action_pressed("ui_p2_rotate", true):
			if Input.is_key_pressed(KEY_UP):
				if board.rotate_piece(2, 1): rotated = true
		if event.is_action_pressed("ui_p2_hard_drop", true):
			if Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER):
				hard_dropped = true

		if moved or rotated:
			# Sync piece position to host
			rpc_id(1, "client_update_p2", board.p2_pos, board.p2_rot)
		elif soft_dropped:
			# Request soft drop step from host
			rpc_id(1, "client_request_p2_drop", false)
		elif hard_dropped:
			# Request hard drop from host
			rpc_id(1, "client_request_p2_drop", true)

# Input dispatcher for keyboard events mapping to actions
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_A: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p1_left")
			KEY_D: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p1_right")
			KEY_S: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p1_down")
			KEY_W: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p1_rotate")
			KEY_SPACE: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p1_hard_drop")
			
			KEY_LEFT: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p2_left")
			KEY_RIGHT: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p2_right")
			KEY_DOWN: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p2_down")
			KEY_UP: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p2_rotate")
			KEY_ENTER: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p2_hard_drop")
			KEY_KP_ENTER: get_viewport().set_input_as_handled(); _unhandled_input_custom("ui_p2_hard_drop")

func _unhandled_input_custom(action_name: String) -> void:
	var ev = InputEventAction.new()
	ev.action = action_name
	ev.pressed = true
	Input.parse_input_event(ev)

# ----------------- NETWORK RPC SYNCS -----------------

# 1. Sync P1 piece position (Host -> Client)
@rpc("any_peer")
func sync_p1_piece(pos: Vector2i, rot: int) -> void:
	if not is_host:
		board.p1_pos = pos
		board.p1_rot = rot
		board.calculate_ghosts()
		board.queue_redraw()

# 2. Client sends updates to Host (Client -> Host)
@rpc("any_peer")
func client_update_p2(pos: Vector2i, rot: int) -> void:
	if is_host:
		board.p2_pos = pos
		board.p2_rot = rot
		board.calculate_ghosts()
		board.queue_redraw()
		# Broadcast P2 position to client just in case or keep client updated
		rpc("sync_p2_piece", pos, rot)

# 3. Broadcast P2 piece position (Host -> Client)
@rpc("any_peer")
func sync_p2_piece(pos: Vector2i, rot: int) -> void:
	if not is_host:
		board.p2_pos = pos
		board.p2_rot = rot
		board.calculate_ghosts()
		board.queue_redraw()

# 4. Client requests Host to drop P2 piece (Client -> Host)
@rpc("any_peer")
func client_request_p2_drop(hard: bool) -> void:
	if is_host:
		board.drop_piece(2, hard)
		# Send P2 updated position back
		rpc("sync_p2_piece", board.p2_pos, board.p2_rot)
		_broadcast_grid_state()

# 5. Broadcast complete grid state and scoring (Host -> Client)
func _broadcast_grid_state() -> void:
	if is_host:
		var grid_serializable = []
		for y in range(Global.ROWS):
			var row = []
			for x in range(Global.COLS):
				var cell = board.grid[y][x]
				if cell != null:
					# Store color as hex string
					row.append(cell.to_html(false))
				else:
					row.append("")
			grid_serializable.append(row)
		rpc("sync_grid_state", grid_serializable, board.equator, board.p1_score, board.p2_score, board.active)

@rpc("any_peer")
func sync_grid_state(grid_serializable: Array, eq: int, p1_sc: int, p2_sc: int, game_active: bool) -> void:
	if not is_host:
		board.equator = eq
		board.p1_score = p1_sc
		board.p2_score = p2_sc
		board.active = game_active
		
		# Parse colors back
		for y in range(Global.ROWS):
			for x in range(Global.COLS):
				var val = grid_serializable[y][x]
				if val != "":
					board.grid[y][x] = Color.html(val)
				else:
					board.grid[y][x] = null
					
		board.update_collisions()
		board.calculate_ghosts()
		_update_hud_labels()
		board.queue_redraw()

# 6. Game Over Broadcast (Host -> Client)
# We can connect this on the Host and broadcast it
func _on_game_over(winner: int) -> void:
	if is_host:
		rpc("net_game_over", winner)

@rpc("any_peer", "call_local")
func net_game_over(winner: int) -> void:
	ui_winner_panel.visible = true
	ui_winner_label.text = "PLAYER %d WINS!" % winner
	if winner == 1:
		ui_winner_label.add_theme_color_override("font_color", Color(0, 0.8, 1.0))
	else:
		ui_winner_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.6))
	board.active = false

# Connect signals
func _on_score_changed(p1_sc: int, p2_sc: int) -> void:
	_update_hud_labels()
	# The host broadcasts the score with grid sync
	if is_host:
		_broadcast_grid_state()

# Hook game over signal
func _on_peer_connected_setup_board() -> void:
	pass # Managed by start_network_match
