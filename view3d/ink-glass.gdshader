shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha;
// Everything see-through: light, markers, smoke and the soft patch under feet. One shader does both
// kinds of blending, so the driver has fewer to compile.

uniform vec4 paint = vec4(1.0); // sRGB
uniform float glow = 0.0; // 0 = covers what is behind it, 1 = adds light to it
uniform float soft = 0.0; // 1 = fades out from the middle of a quad

void fragment() {
	float a = paint.a * mix(1.0, clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0), soft);
	// The blend expects colour already multiplied by alpha. PREMUL_ALPHA_FACTOR would do that, but it
	// doesn't compile in this renderer (Godot 4.7.2).
	ALBEDO = paint.rgb * a;
	ALPHA = a * (1.0 - glow);
}
