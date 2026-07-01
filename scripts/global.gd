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

# Colors for block types (used to tint pieces)
const COLORS_P1 = {
	"I": Color(0.0, 0.8, 1.0), # Cyan
	"O": Color(0.9, 0.9, 0.0), # Yellow
	"T": Color(0.8, 0.2, 1.0), # Purple
	"S": Color(0.0, 1.0, 0.4), # Lime Green
	"Z": Color(1.0, 0.1, 0.3), # Neon Red
	"J": Color(0.2, 0.4, 1.0), # Electric Blue
	"L": Color(1.0, 0.6, 0.0)  # Neon Orange
}

# Player 2 colors (shifted slightly to give a warm/hot theme vs P1's cold/neon theme)
const COLORS_P2 = {
	"I": Color(1.0, 0.2, 0.6), # Neon Pink
	"O": Color(1.0, 0.8, 0.0), # Gold
	"T": Color(1.0, 0.4, 0.0), # Orange-Red
	"S": Color(0.8, 1.0, 0.0), # Neon Yellow
	"Z": Color(1.0, 0.0, 0.2), # Bright Crimson
	"J": Color(0.6, 0.2, 1.0), # Purple-Indigo
	"L": Color(1.0, 0.5, 0.2)  # Coral
}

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
