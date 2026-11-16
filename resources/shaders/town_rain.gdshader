shader_type canvas_item;

uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 grid = UV * vec2(135.0, 82.0);
	float column = floor(grid.x);
	float seed = fract(sin(column * 71.37) * 43758.5453);
	float vertical = fract(grid.y * 0.19 + TIME * (0.8 + seed * 0.55) + seed);
	float horizontal = abs(fract(grid.x + seed * 0.4) - 0.5);
	float streak = (1.0 - smoothstep(0.015, 0.055, horizontal))
		* (1.0 - smoothstep(0.04, 0.18, vertical));
	COLOR = vec4(0.70, 0.81, 0.90, streak * rain_amount * 0.11);
}
