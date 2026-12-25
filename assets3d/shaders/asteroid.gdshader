// Rock: object-space noise for colour and bumps, craters, and glowing ore veins on resource rocks.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 rock_a : source_color = vec3(0.11, 0.095, 0.085);
uniform vec3 rock_b : source_color = vec3(0.27, 0.235, 0.2);
uniform float bump = 1.0;
// Per-rock values (MeshInstance3D instance parameters; MultiMesh rocks use the defaults).
instance uniform vec3 ore_color : source_color = vec3(0.3, 0.9, 1.0);
instance uniform float ore = 0.0;      // 0 = plain rock, 1 = rich seams
instance uniform float seed = 0.0;

varying vec3 v_pos;
varying vec3 v_nrm;

float hash31(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

float fbm3(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise3(p);
		p = p * 2.07 + vec3(11.3, 4.1, 7.9);
		a *= 0.5;
	}
	return s;
}

float height(vec3 p) {
	float h = fbm3(p * 2.2);
	// ridged detail
	h += 0.35 * (1.0 - abs(vnoise3(p * 6.0) * 2.0 - 1.0));
	return h;
}

void vertex() {
	v_pos = VERTEX;       // unit-ish rock, radius about 1
	v_nrm = NORMAL;
}

void fragment() {
	vec3 p = v_pos + seed * 3.17;
	vec3 n = normalize(v_nrm);
	float h = height(p);
	// bend the normal by the height field's gradient
	float e = 0.03;
	vec3 g = vec3(height(p + vec3(e, 0, 0)) - h, height(p + vec3(0, e, 0)) - h, height(p + vec3(0, 0, e)) - h) / e;
	g -= n * dot(g, n);
	vec3 n2 = normalize(n - g * 0.22 * bump);
	float tone = fbm3(p * 0.9 + 5.0);
	vec3 albedo = mix(rock_a, rock_b, smoothstep(0.3, 0.75, h * 0.6 + tone * 0.5));
	albedo *= 0.65 + 0.5 * smoothstep(0.35, 0.9, h);
	vec3 emission = vec3(0.0);
	float rough = 0.92;
	float metal = 0.05;
	if (ore > 0.01) {
		// seams follow a warped band pattern
		float w = fbm3(p * 1.6 + 20.0);
		float band = abs(sin((p.x * 1.3 + p.y * 2.1 - p.z * 0.9) * 2.2 + w * 9.0));
		float seam = smoothstep(0.12 * ore, 0.0, band) * smoothstep(0.35, 0.6, w + ore * 0.25);
		float crystal = smoothstep(0.80 - 0.1 * ore, 0.9, vnoise3(p * 7.0 + 3.0)) * ore;
		float glow = max(seam, crystal);
		albedo = mix(albedo, ore_color * 0.5, glow * 0.8);
		emission = ore_color * glow * (1.6 + 0.6 * sin(TIME * 1.5 + w * 20.0));
		rough = mix(rough, 0.25, glow);
		metal = mix(metal, 0.8, glow);
	}
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emission;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n2, 0.0)).xyz);
}
