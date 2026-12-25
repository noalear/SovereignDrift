// One MultiMesh of camera-facing puffs draws every fireball, smoke cloud, flash and shockwave.
// COLOR.rgb = tint, COLOR.a = age 0..1.  INSTANCE_CUSTOM = (seed, kind, rotation, intensity).
// kind: 0 fire, 1 smoke, 2 soft glow / flash, 3 shockwave ring, 4 tinted plasma burst, 5 spark star
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

varying vec4 v_cd;
varying vec4 v_col;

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
	v_col = COLOR;
	vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sx.x, INV_VIEW_MATRIX[1] * sx.y,
			INV_VIEW_MATRIX[2] * sx.z, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

vec3 fire_ramp(float h) {
	vec3 c = mix(vec3(0.25, 0.02, 0.0), vec3(1.0, 0.28, 0.03), smoothstep(0.0, 0.35, h));
	c = mix(c, vec3(1.0, 0.72, 0.2), smoothstep(0.3, 0.65, h));
	c = mix(c, vec3(1.0, 0.96, 0.85), smoothstep(0.6, 1.0, h));
	return c;
}

void fragment() {
	float age = clamp(v_col.a, 0.0, 1.0);
	float seed = v_cd.x;
	int kind = int(v_cd.y + 0.5);
	float inten = v_cd.w;
	vec2 p = (UV - 0.5) * 2.0;
	float cr = cos(v_cd.z);
	float sr = sin(v_cd.z);
	p = vec2(p.x * cr - p.y * sr, p.x * sr + p.y * cr);
	float r = length(p);
	vec3 add = vec3(0.0);
	float alpha = 0.0;
	vec3 solid = vec3(0.0);
	if (kind == 0 || kind == 4) {
		float n = fbm(p * 1.7 + seed * vec2(13.1, 7.7) + vec2(0.0, -age * 0.7));
		float n2 = fbm(p * 4.0 + seed * 3.3 + age);
		float d = (1.0 - r) + (n - 0.5) * 0.95 + (n2 - 0.5) * 0.25;
		float m = smoothstep(age * 0.75, age * 0.75 + 0.22, d) * smoothstep(1.0, 0.82, r);
		float heat = clamp(d * 1.7 - age * 1.9 + 0.45, 0.0, 1.0);
		vec3 ramp = fire_ramp(heat);
		if (kind == 4) {
			ramp = mix(v_col.rgb * 0.25, v_col.rgb, smoothstep(0.0, 0.5, heat));
			ramp = mix(ramp, vec3(1.0), smoothstep(0.7, 1.0, heat) * 0.35);
		}
		add = ramp * m * inten * (0.14 + heat * 0.46) * (1.0 - age * age);
		// the cooling shell turns to dark smoke that hides what is behind it
		float smoke = m * smoothstep(0.25, 0.7, age) * (1.0 - age) * 0.55 * (1.0 - heat);
		alpha = smoke;
		solid = vec3(0.035, 0.03, 0.028) * smoke;
	} else if (kind == 1) {
		float n = fbm(p * 1.6 + seed * vec2(5.1, 9.7) + vec2(0.0, -age * 0.4));
		float d = (1.0 - r) + (n - 0.5) * 0.9;
		float m = smoothstep(0.1 + age * 0.3, 0.5 + age * 0.3, d) * smoothstep(1.0, 0.8, r);
		alpha = m * (1.0 - age) * smoothstep(0.0, 0.1, age) * 0.6 * inten;
		solid = v_col.rgb * (0.5 + 0.5 * n) * alpha;
	} else if (kind == 2) {
		float g = pow(max(0.0, 1.0 - r), 2.4);
		float core = pow(max(0.0, 1.0 - r * 3.0), 2.0);
		float st = pow(max(0.0, 1.0 - abs(p.y) * 22.0), 2.0) * pow(max(0.0, 1.0 - abs(p.x)), 3.0) * 0.25;
		float f = (1.0 - age);
		add = (v_col.rgb * (g * 0.35 + st) + vec3(1.0) * core * 0.5) * f * f * inten;
	} else if (kind == 3) {
		float rr = mix(0.08, 0.92, sqrt(age));
		// a thin bright front with a soft wake behind it, thinning as it spreads
		float w = mix(0.018, 0.006, age);
		float d = r - rr;
		float ring = exp(-(d / w) * (d / w)) + (d < 0.0 ? 0.3 * exp(d / (w * 6.0)) : 0.0);
		float inner = smoothstep(rr, rr - 0.25, r) * smoothstep(0.0, rr, r) * 0.04;
		add = v_col.rgb * (ring + inner) * (1.0 - age) * (1.0 - age) * inten;
	} else {
		// spark star: four thin rays
		float a = max(pow(max(0.0, 1.0 - abs(p.x) * 18.0), 2.0) * max(0.0, 1.0 - abs(p.y)),
				pow(max(0.0, 1.0 - abs(p.y) * 18.0), 2.0) * max(0.0, 1.0 - abs(p.x)));
		a += pow(max(0.0, 1.0 - r * 2.5), 3.0);
		add = v_col.rgb * a * (1.0 - age) * inten;
	}
	ALBEDO = add + solid;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
