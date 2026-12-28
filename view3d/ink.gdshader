shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// Pen and wash: watercolour light in soft steps, pen hatching in the shade, drawn creases, and an ink
// outline. One material draws every solid model, and all lighting is per vertex, so it costs less on a
// TV box than the engine's lit material.
// Vertex data (see Ink3D): COLOR = sRGB paint, UV = metres along the surface,
// UV2.x = 0 plain, 1 outline shell, -1 scribbled (leaves, wool), UV2.y = drawn crease 0..1.
#include "ink-lamps.gdshaderinc"

uniform sampler2D hatch : filter_linear_mipmap, repeat_enable;

const float LINE_M = 0.022;   // pen width on a model near the field camera's distance, metres
const float LINE_MIN = 1.5;   // and its limits on screen, in 1080p pixels
const float LINE_MAX = 3.4;

varying vec3 v_light;
varying vec2 v_tone;          // shade 0..1, scribble
varying vec2 v_uv;

void vertex() {
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	float px_per_m = 540.0 * abs(PROJECTION_MATRIX[1][1]); // its sign depends on the render target
	// Hatching keeps its pen spacing on screen: double it for every halving of the distance.
	float depth0 = max(-(VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).z, 0.5);
	v_uv = UV * size * exp2(floor(log2(px_per_m / depth0 / 230.0) + 0.5));
	v_tone = vec2(dot(n, ink_sun_dir) * 0.5 + 0.5, -min(UV2.x, 0.0));
	v_light = ink_ambient * (0.82 + 0.18 * n.y) + lamps(w, n);
	COLOR.rgb = pigment(COLOR.rgb);
	vec4 clip = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
	if (UV2.x > 0.5) {
		vec2 dir = (VIEW_MATRIX * vec4(n, 0.0)).xy;
		// A hand is never quite steady.
		float hand = 0.8 + 0.35 * sin(dot(VERTEX, vec3(23.0, 17.0, 29.0)));
		float px = clamp(LINE_M * px_per_m / clip.w, LINE_MIN, LINE_MAX) * hand;
		dir.y *= sign(PROJECTION_MATRIX[1][1]);
		clip.xy += dir / max(length(dir), 0.25) * px / vec2(960.0, 540.0) * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	if (UV2.x > 0.5) {
		ALBEDO = ink_line;
	} else {
		vec3 pen = texture(hatch, v_uv).rgb;
		float t = v_tone.x;
		float wash = 0.2 + 0.36 * smoothstep(0.34, 0.46, t) + 0.44 * smoothstep(0.56, 0.72, t);
		vec3 col = COLOR.rgb * (v_light + ink_sun * wash);
		col *= 1.18 / (1.0 + 0.4 * col); // bright paper never burns out
		float strokes = mix(pen.r * (1.0 - smoothstep(0.42, 0.6, t)) + pen.g * (1.0 - smoothstep(0.2, 0.36, t)),
				pen.b * (1.15 - 0.45 * smoothstep(0.35, 0.8, t)), v_tone.y);
		// A crease is drawn where UV2.y peaks at 1: a line of steady width that dies out as the peak drops.
		float crease = 1.0 - smoothstep(0.7, 1.9, (1.0 - UV2.y) / max(fwidth(UV2.y), 0.0001));
		ALBEDO = mix(col, ink_line, clamp(max(strokes * 0.62, crease * 0.88), 0.0, 1.0));
	}
}
