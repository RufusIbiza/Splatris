extends Node2D
class_name GameBoard

signal game_over(winner: int)
signal score_changed(p1_score: int, p2_score: int)
signal equator_shifted(new_equator: int)
signal piece_spawned(player: int, shape: String)

# Grid representation: ROWS x COLS. Contains Color if occupied, null if empty
var grid: Array = []

# Equator position (row index where territory splits)
var equator: int = 12

# Player piece states
var p1_shape: String = ""
var p1_pos: Vector2i = Vector2i.ZERO
var p1_rot: int = 0
var p1_color: Color = Color.WHITE

var p2_shape: String = ""
var p2_pos: Vector2i = Vector2i.ZERO
var p2_rot: int = 0
var p2_color: Color = Color.WHITE

# Visual variables for smooth rendering
var p1_visual_pos: Vector2 = Vector2.ZERO
var p2_visual_pos: Vector2 = Vector2.ZERO
var p1_visual_rot: float = 0.0
var p2_visual_rot: float = 0.0
var equator_visual: float = 12.0

# Scores
var p1_score: int = 0
var p2_score: int = 0

# Game loop timers
var p1_fall_timer: float = 0.0
var p2_fall_timer: float = 0.0
var fall_delay: float = 1.0 # seconds per fall step

# Is game active
var active: bool = false
var is_boss_mode: bool = false

# Ghost piece positions
var p1_ghost_y: int = 0
var p2_ghost_y: int = 0

# Particle effect node
var particles_container: Node2D
# Collision body for platformer mode
var collision_body: StaticBody2D

func _ready() -> void:
	# Create static body for collisions
	collision_body = StaticBody2D.new()
	collision_body.name = "CollisionBody"
	add_child(collision_body)
	
	particles_container = Node2D.new()
	particles_container.name = "Particles"
	add_child(particles_container)
	
	reset_board()

func reset_board() -> void:
	grid.clear()
	for y in range(Global.ROWS):
		var row = []
		for x in range(Global.COLS):
			row.append(null)
		grid.append(row)
		
	equator = 12
	p1_score = 0
	p2_score = 0
	p1_shape = ""
	p2_shape = ""
	active = false
	p1_visual_pos = Vector2(Global.P1_SPAWN)
	p2_visual_pos = Vector2(Global.P2_SPAWN)
	p1_visual_rot = 0.0
	p2_visual_rot = 0.0
	equator_visual = 12.0
	
	update_collisions()
	queue_redraw()

func start_game(boss_mode: bool = false) -> void:
	is_boss_mode = boss_mode
	reset_board()
	active = true
	
	spawn_piece(1)
	if not is_boss_mode:
		spawn_piece(2)
	else:
		# In boss mode, P2 is controlled by the Boss AI
		spawn_piece(2)
		
	p1_visual_pos = Vector2(p1_pos)
	p2_visual_pos = Vector2(p2_pos)
	p1_visual_rot = float(p1_rot) * PI/2.0
	p2_visual_rot = float(p2_rot) * PI/2.0
	equator_visual = float(equator)
	
	emit_signal("score_changed", p1_score, p2_score)
	emit_signal("equator_shifted", equator)

func _process(delta: float) -> void:
	# Smoothly interpolate visuals
	if p1_shape != "":
		if p1_visual_pos.distance_to(Vector2(p1_pos)) > 4.0:
			p1_visual_pos = Vector2(p1_pos)
			p1_visual_rot = float(p1_rot) * PI/2.0
		else:
			p1_visual_pos = p1_visual_pos.lerp(Vector2(p1_pos), 25.0 * delta)
			p1_visual_rot = lerp_angle(p1_visual_rot, float(p1_rot) * PI/2.0, 20.0 * delta)
			
	if p2_shape != "":
		if p2_visual_pos.distance_to(Vector2(p2_pos)) > 4.0:
			p2_visual_pos = Vector2(p2_pos)
			p2_visual_rot = float(p2_rot) * PI/2.0
		else:
			p2_visual_pos = p2_visual_pos.lerp(Vector2(p2_pos), 25.0 * delta)
			p2_visual_rot = lerp_angle(p2_visual_rot, float(p2_rot) * PI/2.0, 20.0 * delta)
			
	equator_visual = lerp(equator_visual, float(equator), 8.0 * delta)
	queue_redraw()

	if not active:
		return
		
	# Handle gravity for Player 1 (falls DOWN, +Y)
	p1_fall_timer += delta
	if p1_fall_timer >= fall_delay:
		p1_fall_timer = 0.0
		step_gravity(1)
		
	# Handle gravity for Player 2 (falls UP, -Y)
	p2_fall_timer += delta
	if p2_fall_timer >= fall_delay:
		p2_fall_timer = 0.0
		step_gravity(2)

func spawn_piece(player: int) -> void:
	var shape = Global.SHAPE_LIST[randi() % Global.SHAPE_LIST.size()]
	if player == 1:
		p1_fall_timer = 0.0
		p1_shape = shape
		p1_pos = Global.P1_SPAWN
		p1_rot = 0
		p1_color = Global.COLORS_P1[shape]
		# Check if spawned in block
		if check_collision(p1_shape, p1_pos, p1_rot, 1):
			end_match(2) # Player 2 wins
	else:
		p2_fall_timer = 0.0
		p2_shape = shape
		p2_pos = Global.P2_SPAWN
		p2_rot = 0
		p2_color = Global.COLORS_P2[shape]
		if check_collision(p2_shape, p2_pos, p2_rot, 2):
			end_match(1) # Player 1 wins
			
	emit_signal("piece_spawned", player, shape)
	calculate_ghosts()
	queue_redraw()

func step_gravity(player: int) -> void:
	if player == 1:
		if not move_piece(1, 0, 1):
			lock_piece(1)
	else:
		if not move_piece(2, 0, -1):
			lock_piece(2)

func move_piece(player: int, dx: int, dy: int) -> bool:
	if player == 1:
		if not check_collision(p1_shape, p1_pos + Vector2i(dx, dy), p1_rot, 1):
			p1_pos += Vector2i(dx, dy)
			calculate_ghosts()
			queue_redraw()
			return true
	else:
		if not check_collision(p2_shape, p2_pos + Vector2i(dx, dy), p2_rot, 2):
			p2_pos += Vector2i(dx, dy)
			calculate_ghosts()
			queue_redraw()
			return true
	return false

func rotate_piece(player: int, dir: int) -> bool:
	if player == 1:
		var next_rot = (p1_rot + dir + 4) % 4
		# Basic Wall Kick
		var kicks = [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]
		for kick in kicks:
			if not check_collision(p1_shape, p1_pos + kick, next_rot, 1):
				p1_pos += kick
				p1_rot = next_rot
				calculate_ghosts()
				SoundManager.play_rotate()
				queue_redraw()
				return true
	else:
		var next_rot = (p2_rot + dir + 4) % 4
		var kicks = [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]
		for kick in kicks:
			if not check_collision(p2_shape, p2_pos + kick, next_rot, 2):
				p2_pos += kick
				p2_rot = next_rot
				calculate_ghosts()
				SoundManager.play_rotate()
				queue_redraw()
				return true
	return false

func drop_piece(player: int, hard: bool) -> void:
	if not active:
		return
	if player == 1:
		if hard:
			var dropped = 0
			while move_piece(1, 0, 1):
				dropped += 1
			lock_piece(1)
		else:
			step_gravity(1)
	else:
		if hard:
			var dropped = 0
			while move_piece(2, 0, -1):
				dropped += 1
			lock_piece(2)
		else:
			step_gravity(2)

func check_collision(shape: String, pos: Vector2i, rot: int, player: int = 1) -> bool:
	var offsets = Global.get_rotated_offsets(shape, rot)
	for offset in offsets:
		var cell = pos + offset
		if cell.x < 0 or cell.x >= Global.COLS:
			return true
			
		# Vertical boundaries depend on player orientation and the equator
		if player == 1:
			if cell.y >= equator:
				return true # Collides with the equator boundary
			if cell.y < 0:
				continue # Allowed to spawn above top
		else:
			if cell.y < equator:
				return true # Collides with the equator boundary
			if cell.y >= Global.ROWS:
				continue # Allowed to spawn below bottom
				
		if grid[cell.y][cell.x] != null:
			return true
	return false

func lock_piece(player: int) -> void:
	if not active:
		return
	SoundManager.play_lock()
	
	if player == 1:
		var offsets = Global.get_rotated_offsets(p1_shape, p1_rot)
		for offset in offsets:
			var cell = p1_pos + offset
			if cell.y >= 0 and cell.y < Global.ROWS and cell.x >= 0 and cell.x < Global.COLS:
				grid[cell.y][cell.x] = p1_color
		spawn_piece(1)
	else:
		var offsets = Global.get_rotated_offsets(p2_shape, p2_rot)
		for offset in offsets:
			var cell = p2_pos + offset
			if cell.y >= 0 and cell.y < Global.ROWS and cell.x >= 0 and cell.x < Global.COLS:
				grid[cell.y][cell.x] = p2_color
		spawn_piece(2)
		
	check_line_clears()
	update_collisions()
	queue_redraw()

func check_line_clears() -> void:
	var lines_to_clear = []
	for y in range(Global.ROWS):
		var row_full = true
		for x in range(Global.COLS):
			if grid[y][x] == null:
				row_full = false
				break
		if row_full:
			lines_to_clear.append(y)
			
	if lines_to_clear.size() == 0:
		return
		
	SoundManager.play_clear()
	
	# Clear lines and shift equator
	for y in lines_to_clear:
		# Spawn line clear particles
		spawn_clear_particles(y)
		
		if y < equator:
			# P1 Cleared line above equator -> Equator moves down, P1 scores
			p1_score += 100
			equator = min(equator + 1, Global.ROWS - 2)
			grid.remove_at(y)
			# Insert new empty row at top (row 0)
			var new_row = []
			for x in range(Global.COLS):
				new_row.append(null)
			grid.insert(0, new_row)
		else:
			# P2 Cleared line below/at equator -> Equator moves up, P2 scores
			p2_score += 100
			equator = max(equator - 1, 2)
			grid.remove_at(y)
			# Insert new empty row at bottom (row 23)
			var new_row = []
			for x in range(Global.COLS):
				new_row.append(null)
			grid.insert(Global.ROWS - 1, new_row)
			
	emit_signal("score_changed", p1_score, p2_score)
	emit_signal("equator_shifted", equator)
	
	# After lines cleared and shifted, double check if equator crush occurred
	if equator <= 2:
		end_match(2) # Player 2 wins
	elif equator >= Global.ROWS - 2:
		end_match(1) # Player 1 wins

func calculate_ghosts() -> void:
	# P1 Ghost (falls down)
	if p1_shape != "":
		var gy = p1_pos.y
		while not check_collision(p1_shape, Vector2i(p1_pos.x, gy + 1), p1_rot, 1):
			gy += 1
		p1_ghost_y = gy
		
	# P2 Ghost (falls up)
	if p2_shape != "":
		var gy = p2_pos.y
		while not check_collision(p2_shape, Vector2i(p2_pos.x, gy - 1), p2_rot, 2):
			gy -= 1
		p2_ghost_y = gy

func end_match(winner: int) -> void:
	if not active:
		return
	active = false
	SoundManager.play_gameover()
	emit_signal("game_over", winner)

func update_collisions() -> void:
	if not is_inside_tree():
		return
	# Remove old shapes
	for child in collision_body.get_children():
		child.queue_free()
		
	# Create shapes for locked blocks
	for y in range(Global.ROWS):
		for x in range(Global.COLS):
			if grid[y][x] != null:
				var col_shape = CollisionShape2D.new()
				var rect = RectangleShape2D.new()
				rect.size = Vector2(Global.CELL_SIZE, Global.CELL_SIZE)
				col_shape.shape = rect
				col_shape.position = Vector2(
					x * Global.CELL_SIZE + Global.CELL_SIZE / 2.0,
					y * Global.CELL_SIZE + Global.CELL_SIZE / 2.0
				)
				collision_body.add_child(col_shape)

func spawn_clear_particles(row: int) -> void:
	# Create visual burst for line clear
	var particles = CPUParticles2D.new()
	particles.position = Vector2(Global.COLS * Global.CELL_SIZE / 2.0, row * Global.CELL_SIZE + Global.CELL_SIZE / 2.0)
	particles.emitting = true
	particles.amount = 30
	particles.one_shot = true
	particles.lifetime = 0.5
	particles.explosiveness = 1.0
	particles.spread = 180.0
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = 50.0
	particles.initial_velocity_max = 150.0
	particles.scale_amount_min = 3.0
	particles.scale_amount_max = 6.0
	particles.color = Color(0.9, 0.2, 0.9)
	particles_container.add_child(particles)
	
	# Auto free particles when done
	var timer = get_tree().create_timer(0.6)
	timer.timeout.connect(particles.queue_free)

# Draw function helper
func draw_neon_cell(x: int, y: int, color: Color, is_active: bool, alpha: float = 1.0) -> void:
	draw_neon_cell_f(float(x), float(y), color, is_active, alpha)

func draw_neon_cell_f(x: float, y: float, color: Color, is_active: bool, alpha: float = 1.0) -> void:
	var size = Global.CELL_SIZE
	var rect = Rect2(x * size + 1.0, y * size + 1.0, size - 2.0, size - 2.0)
	
	var fill = Color(color.r, color.g, color.b, (0.55 if is_active else 0.35) * alpha)
	draw_rect(rect, fill, true)
	
	var border = Color(color.r, color.g, color.b, (1.0 if is_active else 0.75) * alpha)
	draw_rect(rect, border, false, 1.5)
	
	var highlight = Color(1.0, 1.0, 1.0, (0.45 if is_active else 0.25) * alpha)
	draw_line(
		Vector2(x * size + 2, y * size + 2),
		Vector2((x + 1) * size - 3, y * size + 2),
		highlight,
		1.0
	)
	draw_line(
		Vector2(x * size + 2, y * size + 2),
		Vector2(x * size + 2, (y + 1) * size - 3),
		highlight,
		1.0
	)

func _draw() -> void:
	var width = Global.COLS * Global.CELL_SIZE
	var height = Global.ROWS * Global.CELL_SIZE
	
	# 1. Draw Grid Background Grid lines
	draw_rect(Rect2(0, 0, width, height), Color(0.04, 0.04, 0.07), true)
	for x in range(Global.COLS + 1):
		draw_line(Vector2(x * Global.CELL_SIZE, 0), Vector2(x * Global.CELL_SIZE, height), Color(0.12, 0.12, 0.18), 1.0)
	for y in range(Global.ROWS + 1):
		draw_line(Vector2(0, y * Global.CELL_SIZE), Vector2(width, y * Global.CELL_SIZE), Color(0.12, 0.12, 0.18), 1.0)
		
	# 2. Draw Locked blocks
	for y in range(Global.ROWS):
		for x in range(Global.COLS):
			if grid[y][x] != null:
				draw_neon_cell(x, y, grid[y][x], false)
				
	# 3. Draw Player 1 Active Piece & Ghost Piece
	if p1_shape != "":
		# Ghost
		var p1_offsets = Global.get_rotated_offsets(p1_shape, p1_rot)
		for offset in p1_offsets:
			var cell = Vector2i(p1_pos.x, p1_ghost_y) + offset
			draw_neon_cell(cell.x, cell.y, p1_color, false, 0.25)
		# Active (Smooth visual pos and rotation)
		var base_offsets = Global.SHAPES[p1_shape]
		for offset in base_offsets:
			var rotated_offset = Vector2(offset).rotated(p1_visual_rot)
			var draw_pos = p1_visual_pos + rotated_offset
			draw_neon_cell_f(draw_pos.x, draw_pos.y, p1_color, true)
			
	# 4. Draw Player 2 Active Piece & Ghost Piece
	if p2_shape != "":
		# Ghost
		var p2_offsets = Global.get_rotated_offsets(p2_shape, p2_rot)
		for offset in p2_offsets:
			var cell = Vector2i(p2_pos.x, p2_ghost_y) + offset
			draw_neon_cell(cell.x, cell.y, p2_color, false, 0.25)
		# Active (Smooth visual pos and rotation)
		var base_offsets = Global.SHAPES[p2_shape]
		for offset in base_offsets:
			var rotated_offset = Vector2(offset).rotated(p2_visual_rot)
			var draw_pos = p2_visual_pos + rotated_offset
			draw_neon_cell_f(draw_pos.x, draw_pos.y, p2_color, true)
			
	# 5. Draw Equator Line (Smoothly lerped Y position)
	var eq_y = equator_visual * Global.CELL_SIZE
	var time = Time.get_ticks_msec() / 1000.0
	var alpha = 0.7 + 0.3 * sin(time * 5.0)
	var glow_color = Color(1.0, 0.0, 0.5, alpha) # Magenta/Pink
	
	# Draw line with dashes
	var dash_length = 8
	var space_length = 6
	var draw_pos = 0
	while draw_pos < width:
		draw_line(
			Vector2(draw_pos, eq_y),
			Vector2(min(draw_pos + dash_length, width), eq_y),
			glow_color,
			3.0
		)
		draw_pos += dash_length + space_length
