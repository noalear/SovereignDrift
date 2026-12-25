// Deep-space sky: baked nebula panorama + crisp procedural stars + the sun's disc and corona.
shader_type sky;

uniform sampler2D nebula : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_nebula = false;
uniform float nebula_energy = 1.0;
uniform vec3 nebula_tint : source_color = vec3(1.0);
uniform float star_energy = 1.0;
uniform float sun_size = 0.012;
uniform float yaw = 0.0;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec3 star_layer(vec3 d, float cells, float size, float seed) {
	// cube-face projection keeps star sizes even across the sky
	vec3 a = abs(d);
	vec2 uv;
	float face;
	if (a.x >= a.y && a.x >= a.z) { uv = d.yz / a.x; face = d.x > 0.0 ? 0.0 : 1.0; }
	else if (a.y >= a.z) { uv = d.xz / a.y; face = d.y > 0.0 ? 2.0 : 3.0; }
	else { uv = d.xy / a.z; face = d.z > 0.0 ? 4.0 : 5.0; }
	vec2 g = uv * cells;
	vec2 c = floor(g);
	vec2 f = fract(g);
	vec2 key = c + face * 71.7 + seed;
	float h = hash21(key);
	if (h < 0.72) {
		return vec3(0.0);
	}
	vec2 o = 0.2 + 0.6 * hash22(key + 5.1);
	float dist = length(f - o);
	float bright = pow((h - 0.72) / 0.28, 6.0);
	float s = size * (0.45 + bright * 1.5);
	float core = smoothstep(s, 0.0, dist);
	float temp = hash21(key + 9.7);
	vec3 col = mix(vec3(1.0, 0.72, 0.5), vec3(0.6, 0.78, 1.0), temp);
	col = mix(col, vec3(1.0), 0.45);
	return col * core * core * (0.12 + bright * 7.0);
}

void sky() {
	vec3 d = EYEDIR;
	float cy = cos(yaw);
	float sy = sin(yaw);
	vec3 dr = vec3(d.x * cy - d.z * sy, d.y, d.x * sy + d.z * cy);
	vec3 col = vec3(0.0);
	if (has_nebula) {
		vec2 uv = vec2(atan(dr.x, -dr.z) / 6.2831853 + 0.5, acos(clamp(dr.y, -1.0, 1.0)) / 3.14159265);
		col = texture(nebula, uv).rgb * nebula_tint * nebula_energy;
	}
	if (!AT_CUBEMAP_PASS) {
		vec3 st = star_layer(dr, 46.0, 0.055, 1.0) + star_layer(dr, 110.0, 0.07, 17.0) * 0.6
				+ star_layer(dr.zxy, 230.0, 0.09, 43.0) * 0.35;
		// dust dims the stars behind bright nebula
		float lum = dot(col, vec3(0.3, 0.5, 0.2));
		col += st * star_energy * (1.0 - clamp(lum * 1.6, 0.0, 0.75));
	}
	if (LIGHT0_ENABLED) {
		float c = dot(d, LIGHT0_DIRECTION);
		float ang = acos(clamp(c, -1.0, 1.0));
		float disc = smoothstep(sun_size, sun_size * 0.8, ang);
		float corona = pow(max(0.0, 1.0 - ang / 0.5), 6.0) * 0.6 + pow(max(0.0, 1.0 - ang / 0.09), 3.0) * 2.0;
		vec3 sc = LIGHT0_COLOR * LIGHT0_ENERGY;
		col += sc * (disc * 14.0 + corona * 0.5);
	}
	COLOR = col;
}
