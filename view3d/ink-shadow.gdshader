shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The hatched shadow a model throws on the ground: the model again, pressed flat along the sun's rays.
// The strokes are punched out (no blending), so overlapping parts never double up.
#include "ink-lamps.gdshaderinc"

uniform sampler2D hatch : filter_linear_mipmap, repeat_enable;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w -= ink_sun_dir * (max(w.y, 0.0) / max(ink_sun_dir.y, 0.35));
	w.y = 0.045;
	vec4 clip = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
	POSITION = clip;
}

void fragment() {
	// The camera never moves, so strokes laid on the screen stay put on the ground.
	if (texture(hatch, FRAGCOORD.xy / 230.0).r < 0.38) {
		discard;
	}
	ALBEDO = ink_line;
}
