shader_type canvas_item;

// Hyperspace tunnel: light streaks flying outward from the center of the screen.
// Rendered on the game's pixel grid so it matches the pixel art.

uniform vec4 base_color : source_color = vec4(0.06, 0.015, 0.08, 1.0);
uniform vec4 glow_color : source_color = vec4(0.5, 0.1, 0.42, 1.0);
uniform vec4 streak_color : source_color = vec4(1.0, 0.6, 0.88, 1.0);
uniform vec2 resolution = vec2(480.0, 270.0);
uniform float speed = 0.55;
uniform float streak_count = 160.0;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec2 uv = (floor(UV * resolution) + 0.5) / resolution;
	vec2 p = (uv - 0.5) * vec2(resolution.x / resolution.y, 1.0);
	float r = length(p);
	float angle = atan(p.y, p.x) / TAU + 0.5;

	// Each angular lane carries at most one streak, with its own speed and phase
	float lane_id = floor(angle * streak_count);
	float rnd_speed = hash(lane_id);
	float rnd_phase = hash(lane_id + 31.7);
	float rnd_exists = hash(lane_id + 77.3);

	float travel = fract(rnd_phase + TIME * speed * (0.5 + rnd_speed));
	// Fake perspective: streaks accelerate and stretch as they move outward
	float head = travel * travel * 1.3;
	float tail_length = 0.03 + 0.3 * travel;
	float streak = smoothstep(head - tail_length, head, r) * step(r, head);
	float lane_offset = abs(fract(angle * streak_count) - 0.5);
	streak *= step(lane_offset, 0.12);
	streak *= step(0.3, rnd_exists);
	streak *= travel * smoothstep(0.03, 0.18, r);

	vec3 color = base_color.rgb;
	color += glow_color.rgb * smoothstep(0.6, 0.0, r) * 0.7;
	color += streak_color.rgb * streak;
	color *= mix(0.45, 1.0, smoothstep(1.0, 0.3, r));

	COLOR = vec4(color, 1.0);
}
