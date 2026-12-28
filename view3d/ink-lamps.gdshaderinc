// The moods and lamps of the 3D view, set once per change by Ink3D and shared by every ink material.
global uniform vec3 ink_sun_dir;   // toward the sun
global uniform vec3 ink_sun;       // linear light colours
global uniform vec3 ink_ambient;
global uniform vec3 ink_line;      // the pen's colour
global uniform int ink_lamp_count;
global uniform vec4 ink_lamp_pos0; // xyz = place, w = 1 / reach
global uniform vec4 ink_lamp_pos1;
global uniform vec4 ink_lamp_pos2;
global uniform vec4 ink_lamp_pos3;
global uniform vec4 ink_lamp_pos4;
global uniform vec4 ink_lamp_pos5;
global uniform vec3 ink_lamp_col0;
global uniform vec3 ink_lamp_col1;
global uniform vec3 ink_lamp_col2;
global uniform vec3 ink_lamp_col3;
global uniform vec3 ink_lamp_col4;
global uniform vec3 ink_lamp_col5;

vec3 lamp(vec4 l, vec3 c, vec3 p, vec3 n) {
	vec3 d = l.xyz - p;
	float r = length(d);
	float fall = clamp(1.0 - r * l.w, 0.0, 1.0);
	return c * (fall * fall * clamp(dot(n, d) / max(r, 0.001) * 0.7 + 0.3, 0.0, 1.0));
}

vec3 lamps(vec3 p, vec3 n) {
	vec3 s = vec3(0.0);
	if (ink_lamp_count > 0) {
		s += lamp(ink_lamp_pos0, ink_lamp_col0, p, n);
		if (ink_lamp_count > 1) {
			s += lamp(ink_lamp_pos1, ink_lamp_col1, p, n);
		}
		if (ink_lamp_count > 2) {
			s += lamp(ink_lamp_pos2, ink_lamp_col2, p, n);
			s += lamp(ink_lamp_pos3, ink_lamp_col3, p, n);
			s += lamp(ink_lamp_pos4, ink_lamp_col4, p, n);
			s += lamp(ink_lamp_pos5, ink_lamp_col5, p, n);
		}
	}
	return s;
}

// Pigment on paper is a little paler and greyer than flat paint. sRGB in, linear out.
vec3 pigment(vec3 c) {
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.74) * 0.84 + vec3(0.14, 0.13, 0.11);
	return c * c;
}
