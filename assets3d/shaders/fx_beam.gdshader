// MultiMesh of beams stretched between two points. Instance basis X length = width,
// basis Z = (end - start). COLOR.rgb = colour, COLOR.a = fade. INSTANCE_CUSTOM = (seed, kind, 0, 0).
// kind: 0 laser, 1 ion cannon, 2 mining cutter, 3 repair stream, 4 tractor
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

varying vec4 v_col;
varying vec4 v_cd;
varying float v_len;
varying float v_width;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

float vnoise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), f);
}

void vertex() {
	v_col = COLOR;
	v_cd = INSTANCE_CUSTOM;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[2].xyz;
	float len = length(axis);
	vec3 dir = axis / max(len, 1e-5);
	float width = length(MODEL_MATRIX[0].xyz);
	v_len = len;
	v_width = width;
	// VERTEX.y runs -0.5..0.5 on the quad; map to 0..1 along the beam
	float t = VERTEX.y + 0.5;
	vec3 wp0 = origin + dir * (t * len);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - wp0);
	vec3 side = cross(dir, to_cam);
	float sl = length(side);
	side = sl > 1e-4 ? side / sl : vec3(1.0, 0.0, 0.0);
	vec3 wp = wp0 + side * (VERTEX.x * width);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(to_cam, 0.0)).xyz;
}

void fragment() {
	int kind = int(v_cd.y + 0.5);
	float seed = v_cd.x;
	float x = clamp((UV.x - 0.5) * 2.0, -1.0, 1.0);             // -1..1 across
	float along = clamp(1.0 - UV.y, 0.0, 1.0) * v_len;       // world units from the muzzle
	float u = along / max(v_width, 0.01);
	float t = TIME;
	float glow = pow(max(0.0, 1.0 - abs(x)), 2.2);
	float core = pow(max(0.0, 1.0 - abs(x) * 4.0), 1.5);
	vec3 c = v_col.rgb;
	vec3 outc = vec3(0.0);
	if (kind == 1) {
		// ion cannon: fat core, travelling pulses, two braided filaments
		float pulse = 0.7 + 0.3 * sin(u * 0.9 - t * 38.0 + seed);
		float w1 = sin(u * 0.55 - t * 20.0 + seed * 3.0) * 0.45;
		float w2 = sin(u * 0.55 - t * 20.0 + seed * 3.0 + 3.14159) * 0.45;
		float f1 = pow(max(0.0, 1.0 - abs(x - w1) * 6.0), 2.0);
		float f2 = pow(max(0.0, 1.0 - abs(x - w2) * 6.0), 2.0);
		float crackle = vnoise1(u * 2.0 - t * 60.0 + seed * 9.0);
		outc = c * (glow * 0.6 * pulse + (f1 + f2) * 0.8 * crackle) + vec3(1.0) * core * 1.1 * pulse;
	} else if (kind == 2) {
		// mining cutter: jittery, hot
		float j = (vnoise1(u * 1.3 - t * 30.0 + seed) - 0.5) * 0.5;
		float f = pow(max(0.0, 1.0 - abs(x - j) * 3.5), 2.0);
		float flick = 0.7 + 0.3 * vnoise1(t * 40.0 + seed * 5.0);
		outc = (c * (glow * 0.35 + f * 1.0) + vec3(1.0) * pow(f, 4.0) * 0.6) * flick;
	} else if (kind == 3 || kind == 4) {
		// repair / tractor: soft stream of moving beads
		float beads = pow(max(0.0, 0.5 + 0.5 * sin(u * 1.6 - t * (kind == 3 ? 14.0 : -9.0) + seed)), 3.0);
		float wav = sin(u * 0.4 + t * 3.0 + seed) * 0.25;
		float f = pow(max(0.0, 1.0 - abs(x - wav) * 2.5), 2.0);
		outc = c * (glow * 0.25 + f * (0.4 + beads * 1.0));
	} else {
		float shimmer = 0.85 + 0.15 * vnoise1(u * 3.0 - t * 50.0 + seed);
		outc = (c * glow * 0.8 + vec3(1.0) * core * 0.9) * shimmer;
	}
	// soften both ends
	float ends = smoothstep(0.0, 0.02, UV.y) * smoothstep(1.0, 0.985, UV.y);
	ALBEDO = outc * v_col.a * ends;
	ALPHA = 1.0;
}
