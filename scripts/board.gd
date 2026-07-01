extends Node2D
class_name GameBoard

signal game_over(winner: int)
signal score_changed(p1_score: int, p2_score: int)
signal equator_shifted(new_equator: int)
signal piece_spawned(player: int, shape: String)

# Grid representation: ROWS x COLS. Contains Color if occupied, null if empty.
var grid: Array = []
# Parallel arrays tracking which player owns each cell (1 or 2, 0 = empty)
# and how far through the white cross-fade transition each cell is (0..1).
var grid_owner: Array = []
var grid_flash: Array = []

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

# Shared piece sequence: a single master order (7-bag shuffled) that BOTH players
# draw from, so each player receives the same pieces in the same order. Each
# player keeps its own cursor into the sequence.
var piece_sequence: Array = []
var p1_seq_index: int = 0
var p2_seq_index: int = 0
const QUEUE_PREVIEW: int = 4 # how many upcoming pieces to reveal

# Lock delay: a grounded piece waits briefly before locking so it can still be
# slid or rotated under an overhang. Hard drops bypass this and lock instantly.
const LOCK_DELAY: float = 0.4
const MAX_LOCK_RESETS: int = 15
var p1_lock_timer: float = 0.0
var p2_lock_timer: float = 0.0
var p1_grounded: bool = false
var p2_grounded: bool = false
var p1_lock_resets: int = 0
var p2_lock_resets: int = 0

# Next-piece preview queue: rounded panels + eased sliding as pieces shift.
const QUEUE_SLOT_H: float = 56.0
var p1_queue_last_index: int = 0
var p2_queue_last_index: int = 0
var p1_queue_anim: float = 0.0
var p2_queue_anim: float = 0.0
var _queue_style_p1: StyleBoxFlat
var _queue_style_p2: StyleBoxFlat

# Plasma equator rendering state
var equator_glow: float = 0.0         # spikes to 1.0 on line-clear, decays smoothly
var equator_glow_decay: float = 2.2   # how fast the spike fades per second (~0.45 s flash)
var equator_canvas: Node2D            # child drawn in additive blend mode for plasma layers

# Hold piece — one hold-swap per placed piece for each player
var p1_hold_shape: String = ""
var p1_can_hold: bool = true
var p2_hold_shape: String = ""
var p2_can_hold: bool = true
var _hold_style_p1: StyleBoxFlat
var _hold_style_p2: StyleBoxFlat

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

	_queue_style_p1 = _make_queue_style(Color(0.2, 0.6, 1.0))
	_queue_style_p2 = _make_queue_style(Color(1.0, 0.3, 0.6))
	_hold_style_p1  = _make_queue_style(Color(0.45, 0.55, 0.75))
	_hold_style_p2  = _make_queue_style(Color(0.75, 0.35, 0.55))

	# Separate child CanvasItem with additive blend so plasma layers bloom where
	# they overlap — the main board draws normally on top of this.
	equator_canvas = Node2D.new()
	equator_canvas.name = "EquatorCanvas"
	var eq_mat = CanvasItemMaterial.new()
	eq_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	equator_canvas.material = eq_mat
	add_child(equator_canvas)
	equator_canvas.draw.connect(_draw_plasma_additive)

	reset_board()

func _make_queue_style(border: Color) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.05, 0.09, 0.7)
	s.border_color = Color(border.r, border.g, border.b, 0.85)
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	return s

func reset_board() -> void:
	grid.clear()
	grid_owner.clear()
	grid_flash.clear()
	for y in range(Global.ROWS):
		var row = []
		var orow = []
		var frow = []
		for x in range(Global.COLS):
			row.append(null)
			orow.append(0)
			frow.append(0.0)
		grid.append(row)
		grid_owner.append(orow)
		grid_flash.append(frow)

	piece_sequence.clear()
	p1_seq_index = 0
	p2_seq_index = 0
	p1_queue_last_index = 0
	p2_queue_last_index = 0
	p1_queue_anim = 0.0
	p2_queue_anim = 0.0
	p1_lock_timer = 0.0
	p2_lock_timer = 0.0
	p1_grounded = false
	p2_grounded = false
	p1_lock_resets = 0
	p2_lock_resets = 0
	equator_glow = 0.0
	p1_hold_shape = ""
	p1_can_hold = true
	p2_hold_shape = ""
	p2_can_hold = true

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
			
	# Smooth equator position — ramp up speed during a glow spike so the
	# physical shift catches up quickly, then settle back to the normal pace.
	var eq_speed = 8.0 + equator_glow * 24.0
	equator_visual = lerp(equator_visual, float(equator), eq_speed * delta)
	equator_glow = max(0.0, equator_glow - equator_glow_decay * delta)

	# Kick off a slide whenever a player consumes pieces, then ease it to rest.
	if p1_seq_index != p1_queue_last_index:
		p1_queue_anim += (p1_seq_index - p1_queue_last_index) * QUEUE_SLOT_H
		p1_queue_last_index = p1_seq_index
	if p2_seq_index != p2_queue_last_index:
		p2_queue_anim += (p2_seq_index - p2_queue_last_index) * QUEUE_SLOT_H
		p2_queue_last_index = p2_seq_index
	p1_queue_anim = lerp(p1_queue_anim, 0.0, 12.0 * delta)
	p2_queue_anim = lerp(p2_queue_anim, 0.0, 12.0 * delta)

	# Decay block cross-fade flashes
	const FLASH_DECAY = 2.8
	for y in range(Global.ROWS):
		for x in range(Global.COLS):
			if grid_flash[y][x] > 0.0:
				grid_flash[y][x] = max(0.0, grid_flash[y][x] - FLASH_DECAY * delta)

	queue_redraw()
	if equator_canvas:
		equator_canvas.queue_redraw()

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

	# Lock delay: commit grounded pieces only after a short grace period.
	_process_lock(1, delta)
	_process_lock(2, delta)

# Grow the shared sequence with freshly shuffled 7-piece bags until it is long
# enough. The 7-bag guarantees an even spread (no long runs of one piece).
func _ensure_sequence(min_len: int) -> void:
	while piece_sequence.size() < min_len:
		var bag = Global.SHAPE_LIST.duplicate()
		bag.shuffle()
		piece_sequence.append_array(bag)

# Consume and return the next shape for a player, advancing their cursor.
func next_shape(player: int) -> String:
	var idx = p1_seq_index if player == 1 else p2_seq_index
	_ensure_sequence(idx + 1 + QUEUE_PREVIEW)
	var shape = piece_sequence[idx]
	if player == 1:
		p1_seq_index += 1
	else:
		p2_seq_index += 1
	return shape

# Peek (without consuming) the next `count` shapes for a player's preview queue.
func get_next_shapes(player: int, count: int) -> Array:
	var idx = p1_seq_index if player == 1 else p2_seq_index
	_ensure_sequence(idx + count)
	var result: Array = []
	for i in range(count):
		result.append(piece_sequence[idx + i])
	return result

func spawn_piece(player: int) -> void:
	var shape = next_shape(player)
	if player == 1:
		p1_fall_timer = 0.0
		p1_lock_timer = 0.0
		p1_grounded = false
		p1_lock_resets = 0
		p1_shape = shape
		p1_pos = Global.P1_SPAWN
		p1_rot = 0
		p1_color = Global.P1_BLOCK_COLOR
		# Check if spawned in block
		if check_collision(p1_shape, p1_pos, p1_rot, 1):
			end_match(2) # Player 2 wins
	else:
		p2_fall_timer = 0.0
		p2_lock_timer = 0.0
		p2_grounded = false
		p2_lock_resets = 0
		p2_shape = shape
		p2_pos = Global.P2_SPAWN
		p2_rot = 0
		p2_color = Global.P2_BLOCK_COLOR
		if check_collision(p2_shape, p2_pos, p2_rot, 2):
			end_match(1) # Player 1 wins
			
	emit_signal("piece_spawned", player, shape)
	calculate_ghosts()
	queue_redraw()

func step_gravity(player: int) -> void:
	# Move one step in the fall direction. Landing does NOT lock here; the lock
	# delay in _process_lock commits the piece after its grace period.
	if player == 1:
		if move_piece(1, 0, 1):
			p1_grounded = false
	else:
		if move_piece(2, 0, -1):
			p2_grounded = false

# Count down the lock delay for a grounded piece and commit it when it expires.
# If the piece can fall again (e.g. nudged over a gap) the timer is released.
func _process_lock(player: int, delta: float) -> void:
	if player == 1:
		if p1_shape == "":
			return
		if not check_collision(p1_shape, p1_pos + Vector2i(0, 1), p1_rot, 1):
			p1_grounded = false
			p1_lock_timer = 0.0
		else:
			p1_grounded = true
			p1_lock_timer += delta
			if p1_lock_timer >= LOCK_DELAY:
				lock_piece(1)
	else:
		if p2_shape == "":
			return
		if not check_collision(p2_shape, p2_pos + Vector2i(0, -1), p2_rot, 2):
			p2_grounded = false
			p2_lock_timer = 0.0
		else:
			p2_grounded = true
			p2_lock_timer += delta
			if p2_lock_timer >= LOCK_DELAY:
				lock_piece(2)

# Refresh the lock timer when a grounded piece is nudged, up to a reset cap so a
# piece can't be stalled forever.
func _reset_lock(player: int) -> void:
	if player == 1:
		if p1_grounded and p1_lock_resets < MAX_LOCK_RESETS:
			p1_lock_timer = 0.0
			p1_lock_resets += 1
	else:
		if p2_grounded and p2_lock_resets < MAX_LOCK_RESETS:
			p2_lock_timer = 0.0
			p2_lock_resets += 1

func move_piece(player: int, dx: int, dy: int) -> bool:
	if player == 1:
		if not check_collision(p1_shape, p1_pos + Vector2i(dx, dy), p1_rot, 1):
			p1_pos += Vector2i(dx, dy)
			if dx != 0:
				_reset_lock(1) # sliding under an overhang buys more lock time
			calculate_ghosts()
			queue_redraw()
			return true
	else:
		if not check_collision(p2_shape, p2_pos + Vector2i(dx, dy), p2_rot, 2):
			p2_pos += Vector2i(dx, dy)
			if dx != 0:
				_reset_lock(2)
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
				_reset_lock(1)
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
				_reset_lock(2)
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
		p1_can_hold = true  # piece placed, hold is available again
		var offsets = Global.get_rotated_offsets(p1_shape, p1_rot)
		for offset in offsets:
			var cell = p1_pos + offset
			if cell.y >= 0 and cell.y < Global.ROWS and cell.x >= 0 and cell.x < Global.COLS:
				grid[cell.y][cell.x] = p1_color
				grid_owner[cell.y][cell.x] = 1
				grid_flash[cell.y][cell.x] = 0.0
		spawn_piece(1)
	else:
		p2_can_hold = true
		var offsets = Global.get_rotated_offsets(p2_shape, p2_rot)
		for offset in offsets:
			var cell = p2_pos + offset
			if cell.y >= 0 and cell.y < Global.ROWS and cell.x >= 0 and cell.x < Global.COLS:
				grid[cell.y][cell.x] = p2_color
				grid_owner[cell.y][cell.x] = 2
				grid_flash[cell.y][cell.x] = 0.0
		spawn_piece(2)
		
	check_line_clears()
	update_collisions()
	queue_redraw()

# Swap the player's active piece into the hold bin. Only allowed once per piece;
# resets when the current piece locks. Hold is P1-only (boss / local play).
func hold_piece(player: int) -> void:
	if not active:
		return
	if player == 1:
		if not p1_can_hold or p1_shape == "":
			return
		p1_can_hold = false
		SoundManager.play_rotate()
		var swapped_in = p1_hold_shape
		p1_hold_shape = p1_shape
		if swapped_in == "":
			spawn_piece(1)
		else:
			p1_shape = swapped_in
			p1_pos = Global.P1_SPAWN
			p1_rot = 0
			p1_color = Global.P1_BLOCK_COLOR
			p1_fall_timer = 0.0
			p1_lock_timer = 0.0
			p1_grounded = false
			p1_lock_resets = 0
			if check_collision(p1_shape, p1_pos, p1_rot, 1):
				end_match(2)
			calculate_ghosts()
			emit_signal("piece_spawned", 1, p1_shape)
	else:
		if not p2_can_hold or p2_shape == "":
			return
		p2_can_hold = false
		var swapped_in = p2_hold_shape
		p2_hold_shape = p2_shape
		if swapped_in == "":
			spawn_piece(2)
		else:
			p2_shape = swapped_in
			p2_pos = Global.P2_SPAWN
			p2_rot = 0
			p2_color = Global.P2_BLOCK_COLOR
			p2_fall_timer = 0.0
			p2_lock_timer = 0.0
			p2_grounded = false
			p2_lock_resets = 0
			if check_collision(p2_shape, p2_pos, p2_rot, 2):
				end_match(1)
			calculate_ghosts()
			emit_signal("piece_spawned", 2, p2_shape)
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
	equator_glow = 1.0  # flash the plasma line on any clear

	# Group cleared lines by territory. A single piece can only complete rows on
	# its own side of the equator, so each clear event belongs to one player.
	var p1_lines = []  # cleared rows above the equator (Player 1)
	var p2_lines = []  # cleared rows at/below the equator (Player 2)
	for y in lines_to_clear:
		spawn_clear_particles(y)
		if y < equator:
			p1_lines.append(y)
		else:
			p2_lines.append(y)

	# Remove every cleared row (highest index first so indices stay valid),
	# then replenish blank rows at each player's spawn end.
	var removal_order = lines_to_clear.duplicate()
	removal_order.sort()
	removal_order.reverse()
	for y in removal_order:
		grid.remove_at(y)
		grid_owner.remove_at(y)
		grid_flash.remove_at(y)
	for i in range(p1_lines.size()):
		grid.insert(0, _make_empty_row())
		grid_owner.insert(0, _make_empty_owner_row())
		grid_flash.insert(0, _make_empty_flash_row())
	for i in range(p2_lines.size()):
		grid.append(_make_empty_row())
		grid_owner.append(_make_empty_owner_row())
		grid_flash.append(_make_empty_flash_row())

	# Score and shift the equator based on how many lines each side cleared at once.
	if p1_lines.size() > 0:
		p1_score += 100 * p1_lines.size()
		equator = min(equator + Global.equator_shift_for_lines(p1_lines.size()), Global.ROWS - 2)
	if p2_lines.size() > 0:
		p2_score += 100 * p2_lines.size()
		equator = max(equator - Global.equator_shift_for_lines(p2_lines.size()), 2)

	# Any block now on the wrong side of the new equator flashes white then recolours.
	_refresh_block_sides()

	emit_signal("score_changed", p1_score, p2_score)
	emit_signal("equator_shifted", equator)
	
	# After lines cleared and shifted, double check if equator crush occurred
	if equator <= 2:
		end_match(2) # Player 2 wins
	elif equator >= Global.ROWS - 2:
		end_match(1) # Player 1 wins

func _make_empty_row() -> Array:
	var row = []
	for x in range(Global.COLS):
		row.append(null)
	return row

func _make_empty_owner_row() -> Array:
	var row = []
	for x in range(Global.COLS):
		row.append(0)
	return row

func _make_empty_flash_row() -> Array:
	var row = []
	for x in range(Global.COLS):
		row.append(0.0)
	return row

# After the equator shifts, any locked block that is now on the wrong side
# (e.g. a P2 block now above the equator because P1 pushed it down) needs to
# switch ownership. We trigger a white cross-fade so the recolouring is visible.
func _refresh_block_sides() -> void:
	for y in range(Global.ROWS):
		for x in range(Global.COLS):
			if grid[y][x] == null:
				continue
			var expected_owner = 1 if y < equator else 2
			if grid_owner[y][x] != expected_owner:
				grid_owner[y][x] = expected_owner
				grid[y][x] = Global.P1_BLOCK_COLOR if expected_owner == 1 else Global.P2_BLOCK_COLOR
				grid_flash[y][x] = 1.0  # start white, fade to new colour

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
		
	# 2. Draw Locked blocks (colour driven by owner + white cross-fade flash)
	for y in range(Global.ROWS):
		for x in range(Global.COLS):
			if grid[y][x] == null:
				continue
			var base_col = Global.P1_BLOCK_COLOR if grid_owner[y][x] == 1 else Global.P2_BLOCK_COLOR
			var flash = grid_flash[y][x]
			var display_col = base_col.lerp(Color.WHITE, flash) if flash > 0.0 else base_col
			draw_neon_cell(x, y, display_col, false)
				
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
			
	# 5. Plasma equator is drawn by equator_canvas (additive child) — nothing here.

	# 6. Next-piece preview queues to the right of the bucket.
	_draw_next_queues()

	# 7. Hold bin to the left of the bucket (P1 only).
	_draw_hold_bin()

# ---------------------------------------------------------------------------
# Plasma equator: a continuous sine-wave line whose colour shifts from
# cool-blue (P1 winning) through neutral grey to warm-pink (P2 winning),
# and whose brightness flares whenever lines are cleared.
# ---------------------------------------------------------------------------
# Called via equator_canvas.draw signal — runs inside that node's additive-blend
# draw context, so overlapping layers bloom rather than just alpha-blending.
func _draw_plasma_additive() -> void:
	var width = float(Global.COLS * Global.CELL_SIZE)
	var t = Time.get_ticks_msec() / 1000.0
	var eq_y = equator_visual * Global.CELL_SIZE
	var g = equator_glow

	# Hue: grey at mid, P1-blue when equator is low, P2-pink when high.
	var bias = clamp((equator_visual - 12.0) / 10.0, -1.0, 1.0)
	var neutral = Color(0.55, 0.55, 0.68)
	var base_col: Color = neutral.lerp(
		Global.P1_BLOCK_COLOR if bias <= 0.0 else Global.P2_BLOCK_COLOR,
		abs(bias))
	# Bleach toward white on glow spike.
	var col = base_col.lerp(Color.WHITE, g * 0.75)

	var danger = abs(bias)  # 0 at neutral equator, 1 at either extreme
	var shimmer = 0.55 + 0.20 * sin(t * 6.2 + 0.9)
	var amp_boost = (1.0 + danger * 0.8) * (1.0 + g * 2.4)

	# Four sine waves (same frequencies, retained from previous version).
	const WA_AMP = 2.4;  const WA_FQ = 0.16; const WA_SP =  3.9
	const WB_AMP = 1.2;  const WB_FQ = 0.37; const WB_SP = -5.6
	const WC_AMP = 0.75; const WC_FQ = 0.62; const WC_SP =  8.5
	const WD_AMP = 1.7;  const WD_FQ = 0.07; const WD_SP = -2.0

	# Three additive layers, each with its own shimmer frequency and phase so the
	# pulsing is never uniform. Frequency and amplitude both scale up as the equator
	# approaches either extreme (danger → 1), making the line visibly more agitated
	# the closer one player is to winning.
	var danger_freq = 1.0 + danger * 2.8
	var layers = [
		# Outer bloom — slow, lazy pulse
		{ "w": 18.0, "base_a": 0.10 + danger * 0.10 + 0.55 * g,
		  "s_amp": 0.13 + danger * 0.09, "s_freq": 4.0 * danger_freq, "s_phase": 0.0 },
		# Mid halo — medium pulse, offset phase
		{ "w":  7.0, "base_a": 0.32 + danger * 0.08 + 0.50 * g,
		  "s_amp": 0.16 + danger * 0.12, "s_freq": 7.3 * danger_freq, "s_phase": 1.35 },
		# Bright core — fast flutter, large phase offset
		{ "w":  2.0, "base_a": 0.78 + 0.20 * g,
		  "s_amp": 0.10 + danger * 0.16, "s_freq": 11.8 * danger_freq, "s_phase": 2.70 },
	]

	const STEP = 2
	var iw = int(width)
	for layer in layers:
		var shimmer_val = 1.0 + layer["s_amp"] * sin(t * layer["s_freq"] + layer["s_phase"])
		var la = clamp(layer["base_a"] * shimmer_val, 0.0, 1.0)
		var lc = Color(col.r, col.g, col.b, la)
		var lw: float = layer["w"]
		var x = 0
		while x < iw:
			var xa = float(x)
			var xb = float(min(x + STEP, iw))
			var ya = eq_y + amp_boost * (
				WA_AMP * sin(xa * WA_FQ + t * WA_SP) +
				WB_AMP * sin(xa * WB_FQ + t * WB_SP) +
				WC_AMP * sin(xa * WC_FQ + t * WC_SP) +
				WD_AMP * sin(xa * WD_FQ + t * WD_SP))
			var yb = eq_y + amp_boost * (
				WA_AMP * sin(xb * WA_FQ + t * WA_SP) +
				WB_AMP * sin(xb * WB_FQ + t * WB_SP) +
				WC_AMP * sin(xb * WC_FQ + t * WC_SP) +
				WD_AMP * sin(xb * WD_FQ + t * WD_SP))
			equator_canvas.draw_line(Vector2(xa, ya), Vector2(xb, yb), lc, lw, true)
			x += STEP

func _draw_hold_bin() -> void:
	var mini = 13.0
	var label_h = 26.0
	var box_w = 82.0
	var box_h = label_h + 62.0
	var box_x = -box_w - 22.0
	var height = float(Global.ROWS * Global.CELL_SIZE)
	var font = ThemeDB.fallback_font

	# P1 hold bin — top-left
	var p1_box = Rect2(box_x, 12.0, box_w, box_h)
	if _hold_style_p1:
		draw_style_box(_hold_style_p1, p1_box)
	if font:
		draw_string(font, Vector2(box_x + 10, 30), "HOLD",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.8, 1.0))
		draw_string(font, Vector2(box_x + 10, 12.0 + box_h - 8), "[ . ]",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.4, 0.45, 0.55))
	if p1_hold_shape != "":
		var center = Vector2(box_x + box_w / 2.0, 12.0 + label_h + 31.0)
		var a = 0.35 if not p1_can_hold else 1.0
		_draw_preview_piece(p1_hold_shape,
			Color(Global.P1_BLOCK_COLOR.r, Global.P1_BLOCK_COLOR.g, Global.P1_BLOCK_COLOR.b, a),
			center, mini)

	# P2 hold bin — bottom-left (mirrors P1's position for the AI)
	var p2_box_y = height - box_h - 12.0
	var p2_box = Rect2(box_x, p2_box_y, box_w, box_h)
	if _hold_style_p2:
		draw_style_box(_hold_style_p2, p2_box)
	if font:
		draw_string(font, Vector2(box_x + 10, p2_box_y + 18), "AI HOLD",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.7, 0.85))
	if p2_hold_shape != "":
		var center = Vector2(box_x + box_w / 2.0, p2_box_y + label_h + 31.0)
		var a = 0.35 if not p2_can_hold else 1.0
		_draw_preview_piece(p2_hold_shape,
			Color(Global.P2_BLOCK_COLOR.r, Global.P2_BLOCK_COLOR.g, Global.P2_BLOCK_COLOR.b, a),
			center, mini)

func _draw_mini_cell(px: float, py: float, size: float, color: Color) -> void:
	var rect = Rect2(px + 1.0, py + 1.0, size - 2.0, size - 2.0)
	draw_rect(rect, Color(color.r, color.g, color.b, 0.55 * color.a), true)
	draw_rect(rect, Color(color.r, color.g, color.b, color.a), false, 1.5)

func _draw_preview_piece(shape: String, color: Color, center: Vector2, mini: float) -> void:
	var offs = Global.SHAPES[shape]
	var minx = 99; var maxx = -99; var miny = 99; var maxy = -99
	for o in offs:
		minx = min(minx, o.x); maxx = max(maxx, o.x)
		miny = min(miny, o.y); maxy = max(maxy, o.y)
	var span = Vector2((maxx - minx + 1) * mini, (maxy - miny + 1) * mini)
	var origin = center - span / 2.0 - Vector2(minx, miny) * mini
	for o in offs:
		_draw_mini_cell(origin.x + o.x * mini, origin.y + o.y * mini, mini, color)

func _draw_next_queues() -> void:
	var mini = 13.0
	var slot_h = QUEUE_SLOT_H
	var box_w = 82.0
	var label_h = 26.0
	var box_h = label_h + slot_h * QUEUE_PREVIEW
	var panel_x = Global.COLS * Global.CELL_SIZE + 22.0
	var cx = panel_x + box_w / 2.0
	var height = Global.ROWS * Global.CELL_SIZE
	var font = ThemeDB.fallback_font

	# Player 1 queue (top): next piece nearest the top; pieces rise as consumed.
	var p1_box = Rect2(panel_x, 12.0, box_w, box_h)
	if _queue_style_p1:
		draw_style_box(_queue_style_p1, p1_box)
	if font:
		draw_string(font, Vector2(panel_x + 10, p1_box.position.y + 18), "P1 NEXT",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.85, 1.0))
	var p1_shapes = get_next_shapes(1, QUEUE_PREVIEW)
	var p1_slot0 = p1_box.position.y + label_h + slot_h / 2.0
	for i in range(p1_shapes.size()):
		var y = p1_slot0 + i * slot_h + p1_queue_anim
		_draw_preview_piece(p1_shapes[i], Global.COLORS_P1[p1_shapes[i]], Vector2(cx, y), mini)

	# Player 2 queue (bottom): next piece nearest the bottom; pieces sink as consumed.
	var p2_box = Rect2(panel_x, height - 12.0 - box_h, box_w, box_h)
	if _queue_style_p2:
		draw_style_box(_queue_style_p2, p2_box)
	if font:
		draw_string(font, Vector2(panel_x + 10, p2_box.position.y + box_h - 8), "P2 NEXT",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.6, 0.8))
	var p2_shapes = get_next_shapes(2, QUEUE_PREVIEW)
	var p2_slot0 = p2_box.position.y + box_h - label_h - slot_h / 2.0
	for i in range(p2_shapes.size()):
		var y = p2_slot0 - i * slot_h - p2_queue_anim
		_draw_preview_piece(p2_shapes[i], Global.COLORS_P2[p2_shapes[i]], Vector2(cx, y), mini)
