shader_type canvas_item;

// A picture received by a bad radio: lines torn sideways, snow and scanlines

uniform float clock = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 0.5;
/** Height of the picture, in lines */
uniform float lines = 32.0;

float random(vec2 seed) {
	return fract(sin(dot(seed, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float frame = floor(clock * 14.0);
	float line = floor(UV.y * lines);
	// Some lines are torn, more of them during the bursts
	float burst = step(0.75, random(vec2(floor(clock * 3.0), 7.0)));
	float torn = step(1.0 - strength * (0.12 + 0.4 * burst), random(vec2(line, frame)));
	vec2 uv = UV;
	uv.x += torn * (random(vec2(frame, line)) - 0.5) * 0.5;
	vec4 picture = texture(TEXTURE, clamp(uv, 0.0, 1.0));
	float snow = random(floor(UV * lines) + vec2(frame));
	picture.rgb *= mix(1.0, 0.45 + snow, strength);
	picture.rgb *= 1.0 - 0.25 * strength * mod(line, 2.0);
	COLOR = picture;
}
