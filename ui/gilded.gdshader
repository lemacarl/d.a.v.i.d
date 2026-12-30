shader_type canvas_item;
// Gold letters, light at the top, with a slow gleam passing over them. The dark outline stays as it is.

uniform vec2 box = vec2(800.0, 90.0);
uniform vec3 high : source_color = vec3(1.0, 0.96, 0.8);
uniform vec3 low : source_color = vec3(0.93, 0.6, 0.2);

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float letter = step(0.5, COLOR.r);
	vec3 gold = mix(high, low, smoothstep(0.25, 0.8, at.y / box.y));
	// One pass takes about 2 of every 7 seconds.
	float x = (at.x + at.y * 0.5) / box.x;
	float gleam = 1.0 - smoothstep(0.0, 0.09, abs(x - fract(TIME / 7.0) * 4.0 + 0.3));
	COLOR.rgb = mix(COLOR.rgb, mix(gold, vec3(1.0), gleam * 0.85), letter);
}
