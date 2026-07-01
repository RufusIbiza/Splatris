extends Node2D
class_name BlockCell

var color: Color = Color.WHITE:
	set(val):
		color = val
		queue_redraw()

# Determine if this block is active (part of falling piece) or locked in grid
var is_active: bool = false:
	set(val):
		is_active = val
		queue_redraw()

const INNER_PADDING = 1.5

func _draw() -> void:
	var size = Global.CELL_SIZE
	var rect = Rect2(INNER_PADDING, INNER_PADDING, size - INNER_PADDING * 2, size - INNER_PADDING * 2)
	
	# Draw filled body with alpha
	var fill_color = Color(color.r, color.g, color.b, 0.55 if is_active else 0.35)
	draw_rect(rect, fill_color, true)
	
	# Draw neon border
	var border_color = Color(color.r, color.g, color.b, 1.0 if is_active else 0.75)
	draw_rect(rect, border_color, false, 1.5)
	
	# Draw a highlight line on the top and left to make it look slightly glossy/3D
	var highlight = Color(1.0, 1.0, 1.0, 0.45 if is_active else 0.25)
	draw_line(
		Vector2(INNER_PADDING + 1, INNER_PADDING + 1),
		Vector2(size - INNER_PADDING - 2, INNER_PADDING + 1),
		highlight,
		1.0
	)
	draw_line(
		Vector2(INNER_PADDING + 1, INNER_PADDING + 1),
		Vector2(INNER_PADDING + 1, size - INNER_PADDING - 2),
		highlight,
		1.0
	)
