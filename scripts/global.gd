extends Node

# Grid constants
const COLS = 10
const ROWS = 24
const CELL_SIZE = 24

# Spawn positions
const P1_SPAWN = Vector2i(4, 0)
const P2_SPAWN = Vector2i(4, 23)

enum Mode { LOCAL, NETWORK, BOSS }

# Tetromino shapes defined by local offset coordinates relative to a pivot (0,0)
# P1 blocks fall Down (normal), P2 blocks fall Up (reverse).
const SHAPES = {
	"I": [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	"O": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	"T": [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)],
	"S": [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(0, -1), Vector2i(1, -1)],
	"Z": [Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, -1), Vector2i(-1, -1)],
	"J": [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0)],
	"L": [Vector2i(1, -1), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0)]
}

const SHAPE_LIST = ["I", "O", "T", "S", "Z", "J", "L"]

# Single canonical block colors: all P1 blocks are blue, all P2 blocks are pink.
# Pieces, ghosts, and queues all use these; shape-based colors are gone.
const P1_BLOCK_COLOR: Color = Color(0.25, 0.65, 1.0)   # electric blue
const P2_BLOCK_COLOR: Color = Color(1.0,  0.25, 0.65)  # neon pink

# Legacy per-shape color tables kept only so existing code referencing them
# doesn't crash — they now all return the unified color.
const COLORS_P1 = {
	"I": P1_BLOCK_COLOR, "O": P1_BLOCK_COLOR, "T": P1_BLOCK_COLOR,
	"S": P1_BLOCK_COLOR, "Z": P1_BLOCK_COLOR, "J": P1_BLOCK_COLOR, "L": P1_BLOCK_COLOR
}
const COLORS_P2 = {
	"I": P2_BLOCK_COLOR, "O": P2_BLOCK_COLOR, "T": P2_BLOCK_COLOR,
	"S": P2_BLOCK_COLOR, "Z": P2_BLOCK_COLOR, "J": P2_BLOCK_COLOR, "L": P2_BLOCK_COLOR
}

# How far the equator shifts toward the opponent for a simultaneous line clear.
# 1 line  -> 0 rows (just clears the line, no territory gain)
# 2 lines -> 1 row
# 3 lines -> 2 rows
# 4 lines -> 4 rows (max reward, incentivising the "tetris")
func equator_shift_for_lines(n: int) -> int:
	match n:
		2: return 1
		3: return 2
		4: return 4
		_: return 0

# Rotate block offsets clockwise by 90 degrees
func get_rotated_offsets(shape: String, rotation_index: int) -> Array[Vector2i]:
	var base_offsets = SHAPES[shape]
	if shape == "O":
		var typed_offsets: Array[Vector2i] = []
		for o in base_offsets:
			typed_offsets.append(o)
		return typed_offsets # O shape doesn't rotate
		
	var r = rotation_index % 4
	var result: Array[Vector2i] = []
	for offset in base_offsets:
		var curr = offset
		for i in range(r):
			# Rotate clockwise: (x, y) -> (-y, x)
			curr = Vector2i(-curr.y, curr.x)
		result.append(curr)
	return result
