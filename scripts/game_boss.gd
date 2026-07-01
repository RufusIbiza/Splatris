extends Control

var board: GameBoard

# AI Settings (drives Player 2 - bottom-up)
enum AIState { THINKING, MOVING, ALIGNED }
var ai_state: AIState = AIState.THINKING
var ai_state_timer: float = 0.0
var ai_stuck_counter: int = 0

var ai_target_x: int = 4
var ai_target_rot: int = 0

# Level progression
var level: int = 1
var lines_cleared: int = 0
var last_score: int = 0

# Screen shake variables
var shake_intensity: float = 0.0
var shake_decay: float = 20.0
var board_start_pos: Vector2 = Vector2(456, 36)

# UI Elements
var ui_level_lbl: Label
var ui_speed_lbl: Label
var ui_score_lbl: Label
var ui_level_flash: Label
var ui_winner_panel: Panel
var ui_winner_label: Label
var ui_hud: Control

# Input Repeat Settings (DAS/ARR)
const DAS_DELAY: float = 0.16
const ARR_RATE: float = 0.04
const SOFT_DROP_RATE: float = 0.03

var left_held: bool = false
var left_timer: float = 0.0
var left_arr_timer: float = 0.0

var right_held: bool = false
var right_timer: float = 0.0
var right_arr_timer: float = 0.0

var soft_drop_held: bool = false
var soft_drop_timer: float = 0.0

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

	# 2. Instantiate and center Board
	var board_scene = load("res://scenes/shared/board.tscn")
	board = board_scene.instantiate()
	board.position = board_start_pos
	add_child(board)
	
	# Connect board signals
	board.game_over.connect(_on_board_game_over)
	board.score_changed.connect(_on_score_changed)
	board.piece_spawned.connect(_on_board_piece_spawned)

	# 3. Create HUD & UI
	_create_hud()
	
	# Start Game
	reset_and_start()

func _create_hud() -> void:
	ui_hud = Control.new()
	ui_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ui_hud)
	
	# Back to Menu button
	var btn_back = Button.new()
	btn_back.text = "Exit to Menu"
	btn_back.custom_minimum_size = Vector2(140, 40)
	btn_back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_back.position = Vector2(20, -20)
	btn_back.grow_vertical = Control.GROW_DIRECTION_BEGIN
	btn_back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	ui_hud.add_child(btn_back)
	
	var style_btn = StyleBoxFlat.new()
	style_btn.bg_color = Color(0.08, 0.08, 0.12, 0.8)
	style_btn.border_width_left = 1
	style_btn.border_width_right = 1
	style_btn.border_width_top = 1
	style_btn.border_width_bottom = 1
	style_btn.border_color = Color(0.5, 0.5, 0.5, 0.5)
	style_btn.corner_radius_top_left = 4
	btn_back.add_theme_stylebox_override("normal", style_btn)
	btn_back.add_theme_stylebox_override("hover", style_btn)
	
	# Controls help panel (Left Side)
	var help_lbl = Label.new()
	help_lbl.text = "YOUR CONTROLS (P1):\n\nZ : Move Left\nX : Move Right\n' : Rotate Right\n/ : Rotate Left\nSpace : Soft Drop\nEnter : Hard Drop"
	help_lbl.position = Vector2(20, 100)
	help_lbl.add_theme_font_size_override("font_size", 15)
	help_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	ui_hud.add_child(help_lbl)

	# Stats Panel (Right Side)
	var stats_vbox = VBoxContainer.new()
	stats_vbox.position = Vector2(850, 100)
	stats_vbox.custom_minimum_size = Vector2(250, 0)
	ui_hud.add_child(stats_vbox)
	
	ui_level_lbl = Label.new()
	ui_level_lbl.text = "LEVEL: 1"
	ui_level_lbl.add_theme_font_size_override("font_size", 24)
	ui_level_lbl.add_theme_color_override("font_color", Color(1.0, 0.8, 0.0)) # Gold
	stats_vbox.add_child(ui_level_lbl)
	
	ui_speed_lbl = Label.new()
	ui_speed_lbl.text = "AI SPEED: 100%"
	ui_speed_lbl.add_theme_font_size_override("font_size", 16)
	ui_speed_lbl.add_theme_color_override("font_color", Color(1.0, 0.2, 0.6)) # Neon Pink
	stats_vbox.add_child(ui_speed_lbl)
	
	ui_score_lbl = Label.new()
	ui_score_lbl.text = "YOUR SCORE: 0\nAI SCORE: 0"
	ui_score_lbl.add_theme_font_size_override("font_size", 18)
	ui_score_lbl.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	stats_vbox.add_child(ui_score_lbl)

	# Level up flashing label (Center Top)
	ui_level_flash = Label.new()
	ui_level_flash.text = "LEVEL UP!"
	ui_level_flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_level_flash.add_theme_font_size_override("font_size", 32)
	ui_level_flash.add_theme_color_override("font_color", Color(1.0, 0.0, 0.5))
	ui_level_flash.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui_level_flash.position.y = 80
	ui_level_flash.visible = false
	ui_hud.add_child(ui_level_flash)
	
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
	pstyle.border_color = Color(0.1, 0.9, 0.2, 0.8) # Green glow
	ui_winner_panel.add_theme_stylebox_override("panel", pstyle)
	
	var pvbox = VBoxContainer.new()
	pvbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	pvbox.alignment = BoxContainer.ALIGNMENT_CENTER
	ui_winner_panel.add_child(pvbox)
	
	ui_winner_label = Label.new()
	ui_winner_label.text = "VICTORY!"
	ui_winner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_winner_label.add_theme_font_size_override("font_size", 28)
	pvbox.add_child(ui_winner_label)
	
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	pvbox.add_child(spacer)
	
	var btn_retry = Button.new()
	btn_retry.text = "Play Again"
	btn_retry.custom_minimum_size = Vector2(160, 40)
	btn_retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_retry.pressed.connect(reset_and_start)
	pvbox.add_child(btn_retry)
	btn_retry.add_theme_stylebox_override("normal", style_btn)
	btn_retry.add_theme_stylebox_override("hover", style_btn)

func reset_and_start() -> void:
	ui_winner_panel.visible = false
	level = 1
	lines_cleared = 0
	last_score = 0
	ai_state = AIState.THINKING
	ai_state_timer = 0.0
	ai_stuck_counter = 0
	
	board.start_game(true) # Set is_boss_mode to true
	board.fall_delay = 1.0 # Reset P1 gravity fall speed
	
	_update_stats_ui()
	shake_intensity = 0.0
	board.position = board_start_pos

func _process(delta: float) -> void:
	if not board or not board.active:
		return
		
	# Process player DAS/ARR inputs
	_process_player_inputs(delta)
		
	# 1. Screen Shake decay
	if shake_intensity > 0.0:
		shake_intensity -= shake_decay * delta
		if shake_intensity <= 0.0:
			shake_intensity = 0.0
			board.position = board_start_pos
		else:
			var offset = Vector2(
				randf_range(-shake_intensity, shake_intensity),
				randf_range(-shake_intensity, shake_intensity)
			)
			board.position = board_start_pos + offset
			
	# 2. Humanized AI State Machine
	if board.p2_shape != "":
		ai_state_timer += delta
		match ai_state:
			AIState.THINKING:
				# Human reaction time delay (scaled down slightly by level)
				var think_delay = max(0.12, 0.28 - (level - 1) * 0.03)
				if ai_state_timer >= think_delay:
					ai_state = AIState.MOVING
					ai_state_timer = 0.0
			AIState.MOVING:
				# Input execution delay (simulates key tapping rate)
				var move_delay = max(0.03, 0.06 - (level - 1) * 0.005)
				if ai_state_timer >= move_delay:
					ai_state_timer = 0.0
					
					var prev_pos = board.p2_pos
					var prev_rot = board.p2_rot
					
					# Rotate first (safer in middle of board), then move horizontally
					if board.p2_rot != ai_target_rot:
						board.rotate_piece(2, 1)
					elif board.p2_pos.x < ai_target_x:
						board.move_piece(2, 1, 0)
					elif board.p2_pos.x > ai_target_x:
						board.move_piece(2, -1, 0)
					else:
						ai_state = AIState.ALIGNED
						ai_state_timer = 0.0
						ai_stuck_counter = 0
						
					if ai_state == AIState.MOVING:
						if board.p2_pos == prev_pos and board.p2_rot == prev_rot:
							ai_stuck_counter += 1
							if ai_stuck_counter > 4:
								# Stuck! Force-drop piece at current position
								print("[AI] Stuck! Force-dropping piece at current X: ", board.p2_pos.x)
								board.drop_piece(2, true)
								ai_stuck_counter = 0
						else:
							ai_stuck_counter = 0
			AIState.ALIGNED:
				# Mini drop confirmation delay
				var drop_delay = max(0.04, 0.1 - (level - 1) * 0.01)
				if ai_state_timer >= drop_delay:
					board.drop_piece(2, true)

func _process_player_inputs(delta: float) -> void:
	# 1. Left movement (Z key)
	if Input.is_key_pressed(KEY_Z):
		if not left_held:
			left_held = true
			left_timer = 0.0
			left_arr_timer = 0.0
			board.move_piece(1, -1, 0)
		else:
			left_timer += delta
			if left_timer >= DAS_DELAY:
				left_arr_timer += delta
				if left_arr_timer >= ARR_RATE:
					left_arr_timer = 0.0
					board.move_piece(1, -1, 0)
	else:
		left_held = false
		
	# 2. Right movement (X key)
	if Input.is_key_pressed(KEY_X):
		if not right_held:
			right_held = true
			right_timer = 0.0
			right_arr_timer = 0.0
			board.move_piece(1, 1, 0)
		else:
			right_timer += delta
			if right_timer >= DAS_DELAY:
				right_arr_timer += delta
				if right_arr_timer >= ARR_RATE:
					right_arr_timer = 0.0
					board.move_piece(1, 1, 0)
	else:
		right_held = false
		
	# 3. Soft drop (Space key)
	if Input.is_key_pressed(KEY_SPACE):
		if not soft_drop_held:
			soft_drop_held = true
			soft_drop_timer = 0.0
			board.drop_piece(1, false)
		else:
			soft_drop_timer += delta
			if soft_drop_timer >= SOFT_DROP_RATE:
				soft_drop_timer = 0.0
				board.drop_piece(1, false)
	else:
		soft_drop_held = false

func _step_ai_movement() -> void:
	if board.p2_rot != ai_target_rot:
		board.rotate_piece(2, 1)
	elif board.p2_pos.x < ai_target_x:
		board.move_piece(2, 1, 0)
	elif board.p2_pos.x > ai_target_x:
		board.move_piece(2, -1, 0)
	else:
		# Aligned! Drop the piece (rises up)
		board.drop_piece(2, true)

# Smart Tetris AI calculation for Player 2 (falls UP)
func calculate_ai_move() -> void:
	if board.p2_shape == "":
		return
		
	var best_score = -999999.0
	var best_x = 4
	var best_rot = 0
	
	# Test all rotations
	for r in range(4):
		var offsets = Global.get_rotated_offsets(board.p2_shape, r)
		
		# Test all valid columns
		for x in range(Global.COLS):
			# Validate X boundaries
			var valid_col = true
			for offset in offsets:
				var cx = x + offset.x
				if cx < 0 or cx >= Global.COLS:
					valid_col = false
					break
			if not valid_col:
				continue
				
			# Test if spawn position collides
			if board.check_collision(board.p2_shape, Vector2i(x, board.p2_pos.y), r, 2):
				continue
				
			# Find where the piece lands (moving UP, -Y)
			var test_y = board.p2_pos.y
			while not board.check_collision(board.p2_shape, Vector2i(x, test_y - 1), r, 2):
				test_y -= 1
				
			# Base score: incentivize locking closer to the equator (smaller Y coordinates)
			var score = 0.0
			
			# 1. Simulate locked heights for P2 (stacking downwards from equator to 23)
			# Find the maximum Y index containing blocks in each column to get height
			var heights = []
			for cx in range(Global.COLS):
				var h = 0
				for cy in range(board.equator, Global.ROWS):
					var has_block = board.grid[cy][cx] != null
					for offset in offsets:
						if x + offset.x == cx and test_y + offset.y == cy:
							has_block = true
							break
					if has_block:
						h = cy - board.equator + 1 # Stack height measured downwards
				heights.append(h)
				
			var max_height = heights.max()
			score -= pow(max_height, 2.0) * 3.0 # Quadratic penalty for stack height as it gets closer to spawn
			
			# Spawn blockage check: placing a block directly in the P2 spawn footprint is fatal
			var blocks_spawn = false
			for offset in offsets:
				var cell = Vector2i(x, test_y) + offset
				# P2 spawn footprint covers Y=23 (X from 3 to 6) and Y=22 (X from 3 to 5)
				if (cell.y == 23 and cell.x >= 3 and cell.x <= 6) or (cell.y == 22 and cell.x >= 3 and cell.x <= 5):
					blocks_spawn = true
					break
			if blocks_spawn:
				score -= 99999.0
			
			# 2. Hole Penalty: count all unique trapped empty cells under the stack
			var holes = 0
			for cx in range(Global.COLS):
				var maxY = board.equator + heights[cx] - 1
				for cy in range(board.equator, maxY):
					var is_empty = board.grid[cy][cx] == null
					if is_empty:
						for offset in offsets:
							if x + offset.x == cx and test_y + offset.y == cy:
								is_empty = false
								break
					if is_empty:
						holes += 1
			score -= holes * 200.0 # Heavy penalty for trapping holes
			
			# 3. Bumpiness Penalty: keep stack flat
			var bumpiness = 0
			for cx in range(Global.COLS - 1):
				bumpiness += abs(heights[cx] - heights[cx + 1])
			score -= bumpiness * 4.0
			
			# 4. Line Clears Reward: encourage completing lines
			var lines_cleared_sim = 0
			for cy in range(board.equator, Global.ROWS):
				var row_full = true
				for cx in range(Global.COLS):
					var has_block = board.grid[cy][cx] != null
					for offset in offsets:
						if x + offset.x == cx and test_y + offset.y == cy:
							has_block = true
							break
					if not has_block:
						row_full = false
						break
				if row_full:
					lines_cleared_sim += 1
			score += lines_cleared_sim * 300.0
			
			if score > best_score:
				best_score = score
				best_x = x
				best_rot = r
				
	ai_target_x = best_x
	ai_target_rot = best_rot

# ----------------- INPUT HANDLING FOR PLAYER 1 PIECE (Top down blocks) -----------------
func _input(event: InputEvent) -> void:
	if not board or not board.active:
		return
		
	if event is InputEventKey and event.pressed and not event.is_echo():
		match event.keycode:
			KEY_APOSTROPHE:
				board.rotate_piece(1, 1) # Rotate right
				get_viewport().set_input_as_handled()
			KEY_SLASH:
				board.rotate_piece(1, -1) # Rotate left
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				board.drop_piece(1, true) # Hard drop
				get_viewport().set_input_as_handled()

# ----------------- EVENT CALLBACKS & PROGRESSION -----------------

func _on_score_changed(p1_score: int, p2_score: int) -> void:
	_update_stats_ui()
	
	# Check line clears based on Player 1 (player) score increase (100 pts per line)
	if p1_score > last_score:
		var diff = p1_score - last_score
		var lines = diff / 100
		last_score = p1_score
		lines_cleared += lines
		
		# Every 5 lines cleared -> LEVEL UP!
		if lines_cleared >= level * 5:
			level += 1
			# Speed up the player's gravity fall delay (falls down faster naturally)
			board.fall_delay = max(0.25, 1.0 - (level - 1) * 0.1)
			
			_trigger_level_up_flash()
			_update_stats_ui()

func _trigger_level_up_flash() -> void:
	ui_level_flash.text = "LEVEL %d\nAI SPEED UP!" % level
	ui_level_flash.visible = true
	SoundManager.play_clear()
	
	var tween = create_tween()
	ui_level_flash.scale = Vector2(0.5, 0.5)
	ui_level_flash.pivot_offset = Vector2(100, 30)
	tween.tween_property(ui_level_flash, "scale", Vector2(1.2, 1.2), 0.3)
	tween.tween_property(ui_level_flash, "scale", Vector2(1.0, 1.0), 0.1)
	
	# Hide after 1.5 seconds
	get_tree().create_timer(1.5).timeout.connect(func(): ui_level_flash.visible = false)

func _update_stats_ui() -> void:
	ui_level_lbl.text = "LEVEL: %d" % level
	
	# Calculate speed percentage based on P1's fall delay
	var speed_pct = int((1.0 / board.fall_delay) * 100.0)
	ui_speed_lbl.text = "GRAVITY SPEED: %d%%" % speed_pct
	
	ui_score_lbl.text = "YOUR SCORE: %d\nAI SCORE: %d" % [board.p1_score, board.p2_score]

func _on_board_piece_spawned(player: int, shape: String) -> void:
	if player == 2:
		calculate_ai_move()
		ai_state = AIState.THINKING
		ai_state_timer = 0.0
		ai_stuck_counter = 0

func _on_board_game_over(winner: int) -> void:
	board.active = false
	shake_intensity = 20.0
	ui_winner_panel.visible = true
	
	print("[GAME OVER] Winner: ", winner, " (P1: ", board.p1_score, ", P2: ", board.p2_score, ")")
	print("[BOARD STATE AT GAME OVER]")
	for y in range(Global.ROWS):
		var line = ""
		if y == board.equator:
			line += "=== EQUATOR (%d) === " % board.equator
		else:
			line += "%02d: " % y
		for x in range(Global.COLS):
			if board.grid[y][x] != null:
				line += "#"
			else:
				line += "."
		print(line)
	
	var pstyle = ui_winner_panel.get_theme_stylebox("panel") as StyleBoxFlat
	
	if winner == 1:
		# Player (P1) won by crushing P2 (AI)
		ui_winner_label.text = "VICTORY!\nAI CRUSHED"
		ui_winner_label.add_theme_color_override("font_color", Color(0.1, 0.9, 0.2))
		if pstyle:
			pstyle.border_color = Color(0.1, 0.9, 0.2)
		SoundManager.play_clear()
	else:
		# AI (P2) won by crushing Player (P1)
		ui_winner_label.text = "DEFEATED!\nYOU WERE CRUSHED"
		ui_winner_label.add_theme_color_override("font_color", Color(1.0, 0.1, 0.3))
		if pstyle:
			pstyle.border_color = Color(1.0, 0.1, 0.3)
		SoundManager.play_gameover()
