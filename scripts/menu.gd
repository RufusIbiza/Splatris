extends Control

var title_label: Label
var button_box: VBoxContainer
var shader_rect: ColorRect

func _ready() -> void:
	# 1. Background Rect with Shader
	shader_rect = ColorRect.new()
	shader_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shader_rect)
	
	# Load and assign shader
	var shader = load("res://assets/shader_starfield.gdshader")
	if shader:
		var mat = ShaderMaterial.new()
		mat.shader = shader
		shader_rect.material = mat
		
	# 2. Main Title Layout
	var margin_container = MarginContainer.new()
	margin_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin_container.add_theme_constant_override("margin_top", 60)
	margin_container.add_theme_constant_override("margin_bottom", 60)
	add_child(margin_container)
	
	var vbox = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin_container.add_child(vbox)
	
	# Title
	title_label = Label.new()
	title_label.text = "SPLATRIS\nGRAVITY CLASH"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	
	# Style the Title font size and shadows programmatically
	var font_size = 54
	title_label.add_theme_font_size_override("font_size", font_size)
	title_label.add_theme_color_override("font_shadow_color", Color(0.9, 0.0, 0.5, 0.7))
	title_label.add_theme_constant_override("shadow_offset_x", 4)
	title_label.add_theme_constant_override("shadow_offset_y", 4)
	title_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 1))
	title_label.add_theme_constant_override("outline_size", 4)
	
	vbox.add_child(title_label)
	
	# Spacer
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	vbox.add_child(spacer)
	
	# Buttons container
	button_box = VBoxContainer.new()
	button_box.alignment = BoxContainer.ALIGNMENT_CENTER
	button_box.custom_minimum_size = Vector2(300, 0)
	button_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(button_box)
	
	create_menu_button("1-PLAYER: BOSS CLIMB", _on_boss_pressed)
	create_menu_button("2-PLAYER: SAME SCREEN", _on_local_pressed)
	create_menu_button("2-PLAYER: NETWORKED", _on_network_pressed)
	create_menu_button("QUIT GAME", _on_quit_pressed)

func _process(delta: float) -> void:
	# Add subtle wave/bobbing animation to the title
	var time = Time.get_ticks_msec() / 1000.0
	var offset_y = sin(time * 3.0) * 8.0
	title_label.position.y = offset_y
	
	# Pulsing outline thickness
	var outline = int(4.0 + 2.0 * sin(time * 6.0))
	title_label.add_theme_constant_override("outline_size", outline)

func create_menu_button(btn_text: String, press_callback: Callable) -> Button:
	var btn = Button.new()
	btn.text = btn_text
	btn.custom_minimum_size = Vector2(320, 50)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.flat = true
	
	# Create custom styleboxes for neon effect
	var style_normal = StyleBoxFlat.new()
	style_normal.bg_color = Color(0.08, 0.08, 0.12, 0.6)
	style_normal.border_width_left = 2
	style_normal.border_width_right = 2
	style_normal.border_width_top = 2
	style_normal.border_width_bottom = 2
	style_normal.border_color = Color(0.1, 0.6, 0.9, 0.5)
	style_normal.corner_radius_top_left = 6
	style_normal.corner_radius_top_right = 6
	style_normal.corner_radius_bottom_left = 6
	style_normal.corner_radius_bottom_right = 6
	
	var style_hover = style_normal.duplicate()
	style_hover.bg_color = Color(0.12, 0.12, 0.18, 0.8)
	style_hover.border_color = Color(1.0, 0.0, 0.5, 0.9) # Pink glow border
	style_hover.shadow_color = Color(1.0, 0.0, 0.5, 0.3)
	style_hover.shadow_size = 8
	
	var style_pressed = style_hover.duplicate()
	style_pressed.bg_color = Color(0.05, 0.05, 0.08, 0.9)
	style_pressed.border_color = Color(1.0, 1.0, 1.0, 1.0)
	
	btn.add_theme_stylebox_override("normal", style_normal)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("pressed", style_pressed)
	btn.add_theme_stylebox_override("focus", style_hover)
	
	btn.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_font_size_override("font_size", 16)
	
	# Connect signals
	btn.pressed.connect(press_callback)
	
	# Hover sounds
	btn.mouse_entered.connect(func():
		SoundManager.play_rotate()
		# Tiny scale animation
		var tween = create_tween()
		tween.tween_property(btn, "scale", Vector2(1.04, 1.04), 0.1)
	)
	btn.mouse_exited.connect(func():
		var tween = create_tween()
		tween.tween_property(btn, "scale", Vector2(1.0, 1.0), 0.1)
	)
	
	# Ensure scaling pivots from the center of the button
	btn.pivot_offset = Vector2(160, 25)
	
	button_box.add_child(btn)
	return btn

func _on_boss_pressed() -> void:
	SoundManager.play_jump()
	get_tree().change_scene_to_file("res://scenes/game_boss.tscn")

func _on_local_pressed() -> void:
	SoundManager.play_jump()
	get_tree().change_scene_to_file("res://scenes/game_local.tscn")

func _on_network_pressed() -> void:
	SoundManager.play_jump()
	get_tree().change_scene_to_file("res://scenes/game_network.tscn")

func _on_quit_pressed() -> void:
	get_tree().quit()
