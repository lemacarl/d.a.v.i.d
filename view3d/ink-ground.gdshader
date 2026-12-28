shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Ground, floors, walls and water: a mottled wash with loose pen marks. Two texture reads a pixel.
#include "ink-lamps.gdshaderinc"

global uniform float ink_ground_tile; // texture tiles per metre, so strokes keep one size on screen
uniform sampler2D marks : filter_linear_mipmap, repeat_enable;
uniform vec3 paint;                   // sRGB
uniform vec4 pen = vec4(0.0, 1.0, 0.0, 0.0); // which marks: x grass, y earth, w water
uniform float flow = 0.0;
uniform float bare = 0.0; // 1 = plain bright paint times vertex colour, no light or pen (sky, windows, lamps)

varying vec3 v_paint;
varying vec3 v_w;
varying vec3 v_n;
varying vec2 v_uv;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_uv = abs(v_n.y) > 0.5 ? v_w.xz : (abs(v_n.z) > 0.5 ? vec2(v_w.x, -v_w.y) : vec2(v_w.z, -v_w.y));
	v_uv *= ink_ground_tile;
	v_paint = bare > 0.5 ? mix(paint / 12.92, pow((paint + 0.055) / 1.055, vec3(2.4)), step(0.04045, paint)) * COLOR.rgb : pigment(paint);
}

void fragment() {
	if (bare > 0.5) {
		ALBEDO = v_paint;
	} else {
		vec4 m = texture(marks, v_uv + vec2(TIME * flow, 0.0));
		float wash = texture(marks, v_uv.yx * 0.31 + 0.37).b;
		float sun = clamp(dot(v_n, ink_sun_dir), 0.0, 1.0) * 0.85 + 0.15;
		vec3 col = v_paint * (0.74 + 0.52 * wash) * (ink_ambient + ink_sun * sun + lamps(v_w, v_n));
		col *= 1.18 / (1.0 + 0.4 * col);
		ALBEDO = mix(col, ink_line, clamp(dot(m, pen), 0.0, 1.0) * 0.6);
	}
}
