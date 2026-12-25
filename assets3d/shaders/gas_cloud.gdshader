// Nebula pockets (the fleet's Exotics): one MultiMesh of camera-facing wisps and motes.
// COLOR.rgb = tint.  INSTANCE_CUSTOM = (seed, kind, spin, intensity).  kind: 0 wisp, 1 mote.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 core_color : source_color = vec3(0.3, 0.95, 0.9);

varying vec4 v_cd;
varying vec3 v_col;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.1 + vec2(13.7, 5.3);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	v_cd = INSTANCE_CUSTOM;
	v_col = COLOR.rgb;
	vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sx.x, INV_VIEW_MATRIX[1] * sx.y,
			INV_VIEW_MATRIX[2] * sx.z, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float seed = v_cd.x;
	vec2 p = (UV - 0.5) * 2.0;
	float ang = seed * 6.283 + TIME * v_cd.z;
	float cr = cos(ang);
	float sr = sin(ang);
	p = vec2(p.x * cr - p.y * sr, p.x * sr + p.y * cr);
	float r = length(p);
	vec3 col = vec3(0.0);
	if (v_cd.y < 0.5) {
		// wisp: torn cloud, brighter and cooler toward its heart
		float n = fbm(p * 1.7 + seed * 17.0 + vec2(TIME * 0.02, 0.0));
		float n2 = fbm(p * 4.0 - seed * 9.0);
		float body = 1.0 - smoothstep(0.15, 1.0, r);
		float a = body * smoothstep(0.38, 0.78, n + 0.22 * body) * (0.35 + 1.3 * n2 * n2);
		col = mix(v_col, core_color, body * body * body * 0.5) * a;
	} else {
		// mote: a soft twinkling point
		float tw = 0.45 + 0.55 * sin(TIME * (1.0 + seed * 2.0) + seed * 40.0);
		float a = 1.0 - smoothstep(0.0, 0.9, r);
		col = mix(v_col, vec3(1.0), 0.35) * a * a * a * tw;
	}
	ALBEDO = col * v_cd.w;
}
