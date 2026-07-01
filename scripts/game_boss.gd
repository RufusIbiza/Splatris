extends Control

var board: GameBoard

# AI Settings (drives Player 2 - bottom-up)
enum AIState { THINKING, MOVING, ALIGNED }
var ai_state: AIState = AIState.THINKING
var ai_state_timer: float = 0.0
var ai_stuck_counter: int = 0

var ai_target_x: int = 4
var ai_target_rot: int = 0
var ai_will_hold: bool = false  # decided during planning, executed in THINKING state

# ---------------- AI DIFFICULTY TUNING ----------------
# The AI's *brain* (move selection) is always maximal. Difficulty is controlled
# purely by how fast it reacts and how fast it executes its moves. Higher delays
# = easier (early levels); the delays shrink toward the MIN floors as the level
# climbs, turning the AI formidable.
#
# Reaction time: pause before the AI starts acting on a freshly spawned piece.
const AI_REACT_MAX: float = 0.65   # Level 1 (slow, forgiving)
const AI_REACT_MIN: float = 0.06   # High level (near-instant)
const AI_REACT_STEP: float = 0.06  # Reduction per level

# Move interval: time between individual rotations/horizontal steps (input rate).
const AI_MOVE_MAX: float = 0.24
const AI_MOVE_MIN: float = 0.02
const AI_MOVE_STEP: float = 0.025

# Drop confirm: pause once aligned before committing the hard drop.
const AI_DROP_MAX: float = 0.20
const AI_DROP_MIN: float = 0.03
const AI_DROP_STEP: float = 0.02

# ---------------- AI HEURISTIC WEIGHTS ----------------
# Tuned so the AI keeps a flat, hole-free stack and, above all, hunts the
# multi-line clears that push the equator (its win path). Single-line clears
# earn almost nothing, so the AI hoards rows for doubles/triples/tetrises and
# only downstacks a single when survival demands it.
const W_LINE_CLEAR: float = 25.0    # Value per cleared line (mostly for survival)
const W_EQUATOR_PUSH: float = 850.0 # Value per row the equator advances on THIS move
const W_EQUATOR_STATE: float = 90.0 # Value for every row the equator has already advanced
const W_AGG: float = 7.0            # Penalty per unit of aggregate stack height
const W_HOLES: float = 150.0        # Penalty per trapped empty cell
const W_BUMP: float = 7.0           # Penalty per unit of surface bumpiness
const W_DANGER: float = 75.0        # Extra penalty for stacking toward the spawn zone
const AI_LOOKAHEAD_CANDIDATES: int = 6 # Top current placements re-scored with the next piece
const AI_LOOKAHEAD_WEIGHT: float = 0.6 # Blend: how much the next-piece outcome counts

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
	board.equator_shifted.connect(_on_equator_shifted)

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
	help_lbl.text = "YOUR CONTROLS (P1):\n\nZ : Move Left\nX : Move Right\n' : Rotate Right\n/ : Rotate Left\nSpace : Soft Drop\nEnter : Hard Drop\n. : Hold Piece"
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
				# Reaction time delay (long at low levels, near-instant at high levels)
				if ai_state_timer >= _ai_react_time():
					if ai_will_hold and board.p2_can_hold:
						# Execute the hold decision. hold_piece emits piece_spawned,
						# which re-enters this callback and replans for the new piece.
						# p2_can_hold is then false, so _ai_should_hold returns false
						# and we proceed to MOVING normally after the second THINKING.
						ai_will_hold = false
						board.hold_piece(2)
					else:
						ai_will_hold = false
						ai_state = AIState.MOVING
						ai_state_timer = 0.0
			AIState.MOVING:
				# Input execution delay (simulates key tapping rate)
				if ai_state_timer >= _ai_move_interval():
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
				if ai_state_timer >= _ai_drop_delay():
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

# ---------------- AI TIMING (difficulty by speed, not skill) ----------------
func _ai_react_time() -> float:
	return max(AI_REACT_MIN, AI_REACT_MAX - (level - 1) * AI_REACT_STEP)

func _ai_move_interval() -> float:
	return max(AI_MOVE_MIN, AI_MOVE_MAX - (level - 1) * AI_MOVE_STEP)

func _ai_drop_delay() -> float:
	return max(AI_DROP_MIN, AI_DROP_MAX - (level - 1) * AI_DROP_STEP)

# When P1 clears lines the equator can shift, changing P2's play area and where
# lines complete. Re-plan the current piece against the new board immediately.
func _on_equator_shifted(_new_equator: int) -> void:
	if board and board.active and board.p2_shape != "":
		calculate_ai_move()
		# If we were about to drop, step back to repositioning for the new layout.
		if ai_state == AIState.ALIGNED:
			ai_state = AIState.MOVING
			ai_state_timer = 0.0
		ai_stuck_counter = 0

# Returns the best single-placement score for `shape` on the current board,
# used to compare current vs. held piece without running the full lookahead.
func _score_best_for(shape: String) -> float:
	if shape == "":
		return -INF
	var best = -INF
	var base_grid = _copy_grid(board.grid)
	for r in range(4):
		for x in range(Global.COLS):
			var res = _simulate_placement(base_grid, board.equator, shape, r, x)
			if not res["valid"]:
				continue
			var s = _score_state(res["grid"], res["eq"]) + _clear_reward(res["lines"])
			if s > best:
				best = s
	return best

# Decide whether using hold would meaningfully improve the AI's position.
# Compares the best single-placement score for the current piece vs. what would
# enter play if hold is used. Only recommends hold when the gain is substantial,
# or when the held piece would complete more lines than the current one.
func _ai_should_hold() -> bool:
	if not board.p2_can_hold or board.p2_shape == "":
		return false
	# What piece would enter play if we hold right now?
	var candidate: String
	if board.p2_hold_shape != "":
		candidate = board.p2_hold_shape
	else:
		var upcoming = board.get_next_shapes(2, 1)
		if upcoming.is_empty():
			return false
		candidate = upcoming[0]
	# Never cycle the same piece back in immediately
	if candidate == board.p2_shape:
		return false
	var current_score = _score_best_for(board.p2_shape)
	var hold_score   = _score_best_for(candidate)
	# Use hold when the candidate is meaningfully better, or clears more lines.
	return hold_score > current_score + 650.0

# Formidable Tetris AI for Player 2 (falls UP). Evaluates every rotation/column,
# simulates the landing, and scores the resulting board with a tuned heuristic.
func calculate_ai_move() -> void:
	if board.p2_shape == "":
		return

	var base_grid = _copy_grid(board.grid)
	var base_eq = board.equator
	var upcoming = board.get_next_shapes(2, 1)
	var next_piece = upcoming[0] if upcoming.size() > 0 else ""

	# Phase 1: score every placement of the CURRENT piece on its own.
	var candidates := []
	for r in range(4):
		for x in range(Global.COLS):
			var res = _simulate_placement(base_grid, base_eq, board.p2_shape, r, x)
			if not res["valid"]:
				continue
			res["score"] = _score_state(res["grid"], res["eq"]) + _clear_reward(res["lines"])
			res["x"] = x
			res["rot"] = r
			candidates.append(res)

	if candidates.is_empty():
		return # No legal placement (AI is doomed anyway) - keep previous target.

	# Phase 2: re-score the strongest candidates using the known next piece, so
	# the AI can deliberately set up the multi-line clears that push the equator.
	candidates.sort_custom(func(a, b): return a["score"] > b["score"])
	var best_score = -INF
	var best_x = candidates[0]["x"]
	var best_rot = candidates[0]["rot"]
	var limit = min(AI_LOOKAHEAD_CANDIDATES, candidates.size())
	for i in range(limit):
		var c = candidates[i]
		var total = c["score"]
		if next_piece != "":
			var best_next = -INF
			for r2 in range(4):
				for x2 in range(Global.COLS):
					var res2 = _simulate_placement(c["grid"], c["eq"], next_piece, r2, x2)
					if not res2["valid"]:
						continue
					var s2 = _score_state(res2["grid"], res2["eq"]) + _clear_reward(res2["lines"])
					if s2 > best_next:
						best_next = s2
			if best_next > -INF:
				total = c["score"] * (1.0 - AI_LOOKAHEAD_WEIGHT) + best_next * AI_LOOKAHEAD_WEIGHT
		if total > best_score:
			best_score = total
			best_x = c["x"]
			best_rot = c["rot"]

	ai_target_x = best_x
	ai_target_rot = best_rot

func _copy_grid(src: Array) -> Array:
	var g: Array = []
	for row in src:
		g.append(row.duplicate())
	return g

# Collision test for a P2 piece against an arbitrary grid/equator (falls UP).
func _collides(grid_state: Array, eq: int, offsets: Array, pos: Vector2i) -> bool:
	for o in offsets:
		var cell = pos + o
		if cell.x < 0 or cell.x >= Global.COLS:
			return true
		if cell.y < eq:
			return true # hit the equator boundary
		if cell.y >= Global.ROWS:
			continue # allowed to poke past the spawn edge
		if grid_state[cell.y][cell.x] != null:
			return true
	return false

# Drop `shape` (rotation `rot`) in column-position `x` onto a copy of the given
# board, lock it, resolve line clears + equator shift, and return the outcome.
func _simulate_placement(grid_state: Array, eq: int, shape: String, rot: int, x: int) -> Dictionary:
	var offsets = Global.get_rotated_offsets(shape, rot)

	for o in offsets:
		var cx = x + o.x
		if cx < 0 or cx >= Global.COLS:
			return {"valid": false}
	if _collides(grid_state, eq, offsets, Vector2i(x, Global.P2_SPAWN.y)):
		return {"valid": false}

	var land_y = Global.P2_SPAWN.y
	while not _collides(grid_state, eq, offsets, Vector2i(x, land_y - 1)):
		land_y -= 1

	# Suffocating the spawn footprint is fatal for P2 -> never choose it.
	for o in offsets:
		var c = Vector2i(x + o.x, land_y + o.y)
		if (c.y == 23 and c.x >= 3 and c.x <= 6) or (c.y == 22 and c.x >= 3 and c.x <= 5):
			return {"valid": false}

	var g = _copy_grid(grid_state)
	for o in offsets:
		var c = Vector2i(x + o.x, land_y + o.y)
		if c.y >= 0 and c.y < Global.ROWS:
			g[c.y][c.x] = board.p2_color

	# Resolve clears (all completed rows here belong to P2's region).
	var full_rows := []
	for cy in range(eq, Global.ROWS):
		var full = true
		for cx in range(Global.COLS):
			if g[cy][cx] == null:
				full = false
				break
		if full:
			full_rows.append(cy)

	var new_eq = eq
	var lines = full_rows.size()
	if lines > 0:
		full_rows.sort()
		full_rows.reverse()
		for cy in full_rows:
			g.remove_at(cy)
		for i in range(lines):
			g.append(board._make_empty_row())
		new_eq = max(eq - Global.equator_shift_for_lines(lines), 2)

	return {"valid": true, "grid": g, "eq": new_eq, "lines": lines}

func _clear_reward(lines: int) -> float:
	return lines * W_LINE_CLEAR + Global.equator_shift_for_lines(lines) * W_EQUATOR_PUSH

# Score a static board (no active piece) from P2's point of view.
func _score_state(grid_state: Array, eq: int) -> float:
	var heights := []
	heights.resize(Global.COLS)
	for cx in range(Global.COLS):
		var top_occ = -1
		for cy in range(eq, Global.ROWS):
			if grid_state[cy][cx] != null:
				top_occ = cy
		heights[cx] = 0 if top_occ < 0 else (top_occ - eq + 1)

	var agg_height = 0
	var max_height = 0
	for h in heights:
		agg_height += h
		max_height = max(max_height, h)

	var holes = 0
	for cx in range(Global.COLS):
		var maxY = eq + heights[cx] - 1
		for cy in range(eq, maxY):
			if grid_state[cy][cx] == null:
				holes += 1

	var bumpiness = 0
	for cx in range(Global.COLS - 1):
		bumpiness += abs(heights[cx] - heights[cx + 1])

	var score = 0.0
	score -= agg_height * W_AGG
	score -= holes * W_HOLES
	score -= bumpiness * W_BUMP
	# Reward how far the equator has already been pushed toward P1 (lower = better).
	score += (12 - eq) * W_EQUATOR_STATE

	# Discourage stacking into the spawn zone as the region gets tight.
	var region = Global.ROWS - eq
	if max_height >= region - 2:
		score -= (max_height - (region - 3)) * W_DANGER

	return score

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
			KEY_PERIOD:
				board.hold_piece(1) # Hold / swap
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
	# AI speed ramps from its slow starting reaction toward the near-instant floor.
	var ai_pct = int(clamp(
		(AI_REACT_MAX - _ai_react_time()) / (AI_REACT_MAX - AI_REACT_MIN) * 100.0,
		0.0, 100.0))
	ui_speed_lbl.text = "GRAVITY SPEED: %d%%\nAI SPEED: %d%%" % [speed_pct, ai_pct]
	
	ui_score_lbl.text = "YOUR SCORE: %d\nAI SCORE: %d" % [board.p1_score, board.p2_score]

func _on_board_piece_spawned(player: int, shape: String) -> void:
	if player == 2:
		# Check hold before planning — if we'll swap in a better piece, plan for
		# that piece instead. ai_will_hold is executed in the THINKING state so
		# the reaction delay applies to the hold action too.
		ai_will_hold = _ai_should_hold()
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
