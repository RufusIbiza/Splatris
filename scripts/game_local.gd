extends Control

var board: GameBoard
var sub_viewport_1: SubViewport
var sub_viewport_2: SubViewport

var ui_p1_score: Label
var ui_p2_score: Label
var ui_winner_panel: Panel
var ui_winner_label: Label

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
		
	# 2. Main horizontal split
	var hsplit = HBoxContainer.new()
	hsplit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hsplit.add_theme_constant_override("separation", 10)
	add_child(hsplit)
	
	# Left Viewport (Player 1)
	var container1 = SubViewportContainer.new()
	container1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container1.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container1.stretch = true
	hsplit.add_child(container1)
	
	sub_viewport_1 = SubViewport.new()
	sub_viewport_1.disable_3d = true
	container1.add_child(sub_viewport_1)
	
	# Instantiate Board inside SubViewport 1
	var board_scene = load("res://scenes/shared/board.tscn")
	board = board_scene.instantiate()
	sub_viewport_1.add_child(board)
	
	# P1 Camera (normal)
	var cam1 = Camera2D.new()
	cam1.position = Vector2(Global.COLS * Global.CELL_SIZE / 2.0, Global.ROWS * Global.CELL_SIZE / 2.0)
	sub_viewport_1.add_child(cam1)
	
	# Right Viewport (Player 2)
	var container2 = SubViewportContainer.new()
	container2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container2.stretch = true
	hsplit.add_child(container2)
	
	sub_viewport_2 = SubViewport.new()
	sub_viewport_2.disable_3d = true
	# CRITICAL: Share World2D with SubViewport 1
	sub_viewport_2.world_2d = sub_viewport_1.world_2d
	container2.add_child(sub_viewport_2)
	
	# P2 Camera (rotated 180 degrees)
	var cam2 = Camera2D.new()
	cam2.position = Vector2(Global.COLS * Global.CELL_SIZE / 2.0, Global.ROWS * Global.CELL_SIZE / 2.0)
	cam2.rotation_degrees = 180.0
	sub_viewport_2.add_child(cam2)
	
	# 3. Create UI Overlay
	var ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	
	var hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(hud)
	
	# Player 1 score UI
	ui_p1_score = Label.new()
	ui_p1_score.text = "P1 Score: 0"
	ui_p1_score.add_theme_font_size_override("font_size", 20)
	ui_p1_score.add_theme_color_override("font_color", Color(0, 0.8, 1.0))
	ui_p1_score.position = Vector2(20, 20)
	hud.add_child(ui_p1_score)
	
	# Player 2 score UI
	ui_p2_score = Label.new()
	ui_p2_score.text = "P2 Score: 0"
	ui_p2_score.add_theme_font_size_override("font_size", 20)
	ui_p2_score.add_theme_color_override("font_color", Color(1.0, 0.2, 0.6))
	# Position at top right
	ui_p2_score.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ui_p2_score.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui_p2_score.position = Vector2(-20, 20)
	hud.add_child(ui_p2_score)
	
	# Back to Menu button
	var btn_back = Button.new()
	btn_back.text = "Exit to Menu"
	btn_back.custom_minimum_size = Vector2(140, 40)
	btn_back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_back.position = Vector2(20, -20)
	btn_back.grow_vertical = Control.GROW_DIRECTION_BEGIN
	btn_back.pressed.connect(_on_back_pressed)
	hud.add_child(btn_back)
	
	# Style Back button
	var style_btn = StyleBoxFlat.new()
	style_btn.bg_color = Color(0.08, 0.08, 0.12, 0.8)
	style_btn.border_width_left = 1
	style_btn.border_width_right = 1
	style_btn.border_width_top = 1
	style_btn.border_width_bottom = 1
	style_btn.border_color = Color(0.5, 0.5, 0.5, 0.5)
	style_btn.corner_radius_top_left = 4
	style_btn.corner_radius_top_right = 4
	style_btn.corner_radius_bottom_left = 4
	style_btn.corner_radius_bottom_right = 4
	btn_back.add_theme_stylebox_override("normal", style_btn)
	btn_back.add_theme_stylebox_override("hover", style_btn)
	
	# Game Over/Winner panel (hidden initially)
	ui_winner_panel = Panel.new()
	ui_winner_panel.custom_minimum_size = Vector2(400, 200)
	ui_winner_panel.set_anchors_preset(Control.PRESET_CENTER)
	ui_winner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_winner_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	ui_winner_panel.visible = false
	hud.add_child(ui_winner_panel)
	
	var style_panel = StyleBoxFlat.new()
	style_panel.bg_color = Color(0.05, 0.05, 0.08, 0.95)
	style_panel.border_width_left = 3
	style_panel.border_width_right = 3
	style_panel.border_width_top = 3
	style_panel.border_width_bottom = 3
	style_panel.border_color = Color(1.0, 0.0, 0.5, 0.8) # Pink glow
	style_panel.shadow_color = Color(0, 0, 0, 0.5)
	style_panel.shadow_size = 12
	ui_winner_panel.add_theme_stylebox_override("panel", style_panel)
	
	var panel_vbox = VBoxContainer.new()
	panel_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	ui_winner_panel.add_child(panel_vbox)
	
	ui_winner_label = Label.new()
	ui_winner_label.text = "PLAYER 1 WINS!"
	ui_winner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_winner_label.add_theme_font_size_override("font_size", 28)
	panel_vbox.add_child(ui_winner_label)
	
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	panel_vbox.add_child(spacer)
	
	var btn_rematch = Button.new()
	btn_rematch.text = "Rematch"
	btn_rematch.custom_minimum_size = Vector2(160, 40)
	btn_rematch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_rematch.pressed.connect(_on_rematch_pressed)
	panel_vbox.add_child(btn_rematch)
	btn_rematch.add_theme_stylebox_override("normal", style_btn)
	btn_rematch.add_theme_stylebox_override("hover", style_btn)
	
	# Connect board signals
	board.score_changed.connect(_on_score_changed)
	board.game_over.connect(_on_game_over)
	
	# Start match
	board.start_game(false)

func _unhandled_input(event: InputEvent) -> void:
	if not board or not board.active:
		return
		
	# Player 1 Inputs (WASD + Space)
	if event.is_action_pressed("ui_p1_left", true) or event.is_echo():
		if Input.is_key_pressed(KEY_A):
			board.move_piece(1, -1, 0)
	if event.is_action_pressed("ui_p1_right", true) or event.is_echo():
		if Input.is_key_pressed(KEY_D):
			board.move_piece(1, 1, 0)
	if event.is_action_pressed("ui_p1_down", true) or event.is_echo():
		if Input.is_key_pressed(KEY_S):
			board.drop_piece(1, false)
	if event.is_action_pressed("ui_p1_rotate", true):
		if Input.is_key_pressed(KEY_W):
			board.rotate_piece(1, 1)
	if event.is_action_pressed("ui_p1_hard_drop", true):
		if Input.is_key_pressed(KEY_SPACE):
			board.drop_piece(1, true)
			
	# Player 2 Inputs (Arrows + Enter)
	# NOTE: Because P2's view is rotated 180 degrees:
	# - Pressing Left arrow should move the piece right (relative to world coord)
	# - Pressing Right arrow should move the piece left (relative to world coord)
	if event.is_action_pressed("ui_p2_left", true) or event.is_echo():
		if Input.is_key_pressed(KEY_LEFT):
			board.move_piece(2, 1, 0)
	if event.is_action_pressed("ui_p2_right", true) or event.is_echo():
		if Input.is_key_pressed(KEY_RIGHT):
			board.move_piece(2, -1, 0)
	if event.is_action_pressed("ui_p2_down", true) or event.is_echo():
		if Input.is_key_pressed(KEY_DOWN):
			board.drop_piece(2, false) # Falls UP in board coordinates
	if event.is_action_pressed("ui_p2_rotate", true):
		if Input.is_key_pressed(KEY_UP):
			board.rotate_piece(2, 1)
	if event.is_action_pressed("ui_p2_hard_drop", true):
		if Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER):
			board.drop_piece(2, true)

# Input helper to trigger events since we aren't using the project settings input map yet
func _input(event: InputEvent) -> void:
	# Custom action dispatch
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

func _on_score_changed(p1_score: int, p2_score: int) -> void:
	ui_p1_score.text = "P1 Score: %d" % p1_score
	ui_p2_score.text = "P2 Score: %d" % p2_score

func _on_game_over(winner: int) -> void:
	ui_winner_panel.visible = true
	ui_winner_label.text = "PLAYER %d WINS!" % winner
	if winner == 1:
		ui_winner_label.add_theme_color_override("font_color", Color(0, 0.8, 1.0))
	else:
		ui_winner_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.6))

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _on_rematch_pressed() -> void:
	ui_winner_panel.visible = false
	board.start_game(false)
