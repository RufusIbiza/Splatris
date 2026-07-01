shader_type canvas_item;

uniform vec4 grid_color : source_color = vec4(1.0, 0.05, 0.55, 0.35); // Hot Pink
uniform float speed = 0.3;

void fragment() {
	vec2 uv = UV;
	
	// 3D Perspective warp: make grid lines converge toward the horizon (top of screen)
	float horizon = 0.05;
	float y = uv.y;
	float x = uv.x - 0.5;
	
	// Avoid division by zero
	float depth = 1.0 / (max(y, 0.001) + horizon);
	float px = x * depth;
	float py = depth + TIME * speed;
	
	// Check grid lines using sine function (gives a softer, glowing look)
	float grid_line_x = smoothstep(0.9, 1.0, sin(px * 12.0) * 0.5 + 0.5);
	float grid_line_y = smoothstep(0.9, 1.0, sin(py * 12.0) * 0.5 + 0.5);
	
	float grid = max(grid_line_x, grid_line_y);
	
	// Fade out grid near the horizon
	float fade = smoothstep(0.0, 0.7, y);
	
	// Dark space background color
	vec3 bg_color = vec3(0.04, 0.03, 0.06);
	
	// Add some blue/purple ambient gradient
	bg_color += vec3(0.04, 0.0, 0.08) * (1.0 - y);
	
	// Mix background and grid
	COLOR = vec4(bg_color + grid_color.rgb * grid * fade, 1.0);
}
