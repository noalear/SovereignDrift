// Deep-space sky: baked nebula panorama + crisp procedural stars + the sun's disc and corona.
shader_type sky;

uniform sampler2D nebula : source_color, filter_linear, repeat_enable;
uniform bool has_nebula = false;
uniform float nebula_energy = 1.0;
uniform vec3 nebula_tint : source_color = vec3(1.0);
uniform float star_energy = 1.0;
// The home galaxy seen edge-on: a band of star haze and dust lanes below the horizon.
uniform float galaxy_drop = 0.55;
uniform vec3 galaxy_core = vec3(-0.35, -0.75, -0.55);
uniform float galaxy_energy = 1.0;
uniform float sun_size = 0.012;
uniform float yaw = 0.0;
// turns the baked panorama so its bright band sits where the map wants it
uniform mat3 nebula_basis = mat3(1.0);
// a world hanging in the sky: angular radius in radians, 0 hides it
uniform vec3 planet_dir = vec3(0.0, -1.0, 0.0);
uniform float planet_size = 0.0;
uniform vec3 planet_a : source_color = vec3(0.75, 0.55, 0.35);
uniform vec3 planet_b : source_color = vec3(0.35, 0.2, 0.15);
uniform vec3 planet_atmo : source_color = vec3(0.4, 0.6, 1.0);
uniform float planet_bands = 1.0;
uniform float planet_clouds = 0.7;
uniform float planet_ice = 1.0;
// light the night side gives off by itself (lava, cities)
uniform vec3 planet_night : source_color = vec3(0.0);
// Turns the light on the planet toward the viewer (0 = true sun). A world seen from its night
// side is a black hole in the sky; a little licence shows it three-quarters lit instead.
uniform float planet_light_bias = 0.0;
uniform vec3 planet_axis = vec3(0.2, 0.95, 0.1);
uniform float ring_inner = 0.0;
uniform float ring_outer = 0.0;
uniform vec3 ring_color : source_color = vec3(0.8, 0.72, 0.6);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float moon_size = 0.0;
uniform vec3 moon_color : source_color = vec3(0.6, 0.6, 0.62);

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

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = i.x + i.y * 57.0 + i.z * 113.0;
	vec2 a = mix(vec2(hash21(vec2(n, 0.0)), hash21(vec2(n + 113.0, 0.0))), vec2(hash21(vec2(n + 1.0, 0.0)), hash21(vec2(n + 114.0, 0.0))), f.x);
	vec2 b = mix(vec2(hash21(vec2(n + 57.0, 0.0)), hash21(vec2(n + 170.0, 0.0))), vec2(hash21(vec2(n + 58.0, 0.0)), hash21(vec2(n + 171.0, 0.0))), f.x);
	vec2 c = mix(a, b, f.y);
	return mix(c.x, c.y, f.z);
}

float fbm3(vec3 p) {
	float t = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		t += vnoise3(p) * a;
		p = p * 2.03 + 11.3;
		a *= 0.5;
	}
	return t;
}

// A lit sphere on the sky. Returns colour in rgb and coverage in a.
vec4 body(vec3 d, vec3 c, float size, vec3 light, vec3 col_a, vec3 col_b, vec3 atmo, float bands, vec3 axis, float clouds, float ice_amt, vec3 night, out float t_hit) {
	t_hit = -1.0;
	float r = sin(size);
	float b = dot(d, c);
	float disc = b * b - (1.0 - r * r);
	if (b <= 0.0) {
		return vec4(0.0);
	}
	if (disc <= 0.0) {
		// thin glow of air just off the limb, on the sunlit side
		float miss = sqrt(max(1.0 - b * b, 0.0)) - r;
		vec3 nearest = normalize(d * b - c);
		float lit = clamp(dot(nearest, light) * 0.5 + 0.6, 0.0, 1.0);
		return vec4(atmo * exp(-miss / (r * 0.05)) * lit * 0.55, 0.0);
	}
	float t = b - sqrt(disc);
	t_hit = t;
	vec3 n = normalize(d * t - c);
	float lat = dot(n, axis);
	vec3 sp = n * 3.0;
	float turb = fbm3(sp * vec3(1.0, 1.0, 1.0) + lat * 2.0);
	vec3 col;
	vec3 glow = vec3(0.0);
	if (bands > 0.5) {
		float v = lat * 9.0 + (turb - 0.5) * 2.2;
		float stripe = 0.5 + 0.5 * sin(v * 3.14159);
		float fine = 0.5 + 0.5 * sin(v * 9.4 + turb * 4.0);
		col = mix(col_b, col_a, stripe * 0.75 + fine * 0.25);
		float storm = smoothstep(0.62, 0.7, fbm3(n * 7.0 + 4.0));
		col = mix(col, col_a * 1.25, storm * 0.5);
	} else {
		float land = fbm3(n * 2.4 + 7.0);
		float seas = smoothstep(0.42, 0.52, land);
		col = mix(col_b, col_a, seas) * (0.75 + 0.5 * fbm3(n * 9.0));
		float cloud = smoothstep(0.5, 0.72, fbm3(n * 4.0 + vec3(turb) + 21.0));
		col = mix(col, vec3(0.92), cloud * clouds);
		float ice = smoothstep(0.78, 0.9, abs(lat)) * ice_amt;
		col = mix(col, vec3(0.95), ice);
		glow = night * (1.0 - seas) * smoothstep(0.45, 0.62, fbm3(n * 11.0 + 2.0)) * (1.0 - cloud * clouds);
	}
	float ndl = dot(n, light);
	float day = smoothstep(-0.12, 0.35, ndl);
	float rim = 1.0 - clamp(dot(n, -d), 0.0, 1.0);
	rim = rim * rim * rim;
	vec3 lit = col * day * 1.15;
	// sunset tint along the terminator, air glow on the rim
	lit += atmo * rim * (0.25 + 1.3 * smoothstep(-0.3, 0.4, ndl));
	lit += col * atmo * 0.03 + glow;
	return vec4(lit, 1.0);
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
	vec3 dr = nebula_basis * vec3(d.x * cy - d.z * sy, d.y, d.x * sy + d.z * cy);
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
		if (galaxy_energy > 0.0) {
			// The battle camera always looks down at about the same slope, so the band is laid along
			// that slope (wavering a little) and some of it shows whichever way the player turns.
			float az = atan(d.x, d.z);
			float gl = d.y + galaxy_drop + 0.16 * sin(az * 2.0 + 1.0) + 0.07 * sin(az * 5.0);
			float band = exp(-gl * gl * 11.0);
			float wide = exp(-gl * gl * 2.5);
			// noise stretched along the band, so haze and dust run in streaks rather than blots
			vec3 q = vec3(cos(az) * 2.2, sin(az) * 2.2, gl * 7.0);
			float clouds = fbm3(q * 1.6 + 2.0);
			float lanes = fbm3(q * 3.2 + 9.0);
			float heart = max(0.0, dot(d, normalize(galaxy_core)));
			heart *= heart;
			float dark = smoothstep(0.45, 0.8, lanes) * band * 0.75;
			vec3 gcol = mix(vec3(0.16, 0.2, 0.36), vec3(0.42, 0.38, 0.4), heart);
			float dens = band * (0.25 + 1.1 * clouds * clouds) * (0.55 + 0.9 * heart) + wide * 0.08;
			col += gcol * dens * (1.0 - 0.8 * dark) * 0.17 * galaxy_energy * (1.0 - clamp(lum * 1.6, 0.0, 0.75));
			st += star_layer(d.yzx, 320.0, 0.2, 71.0) * band * (1.0 - dark) * 0.55;
		}
		col += st * star_energy * (1.0 - clamp(lum * 1.6, 0.0, 0.75));
	}
	vec3 light = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.3, 0.6, 0.4);
	if (LIGHT0_ENABLED) {
		float c = dot(d, LIGHT0_DIRECTION);
		float ang = acos(clamp(c, -1.0, 1.0));
		float disc = smoothstep(sun_size, sun_size * 0.8, ang);
		float near = max(0.0, 1.0 - ang / 0.5);
		float tight = max(0.0, 1.0 - ang / 0.09);
		float corona = near * near * near * near * near * near * 0.6 + tight * tight * tight * 2.0;
		// six soft flare spikes round the disc
		vec3 t1 = normalize(cross(LIGHT0_DIRECTION, vec3(0.0, 1.0, 0.001)));
		vec3 t2 = cross(LIGHT0_DIRECTION, t1);
		float az = atan(dot(d, t2), dot(d, t1));
		float spike = abs(cos(az * 3.0));
		spike = spike * spike;
		spike = spike * spike;
		spike = spike * spike;
		spike = spike * spike * spike;
		float flare = spike * exp(-ang * 11.0) * step(0.0, c);
		vec3 sc = LIGHT0_COLOR * LIGHT0_ENERGY;
		col += sc * (disc * 14.0 + corona * 0.5 + flare * 1.1);
	}
	if (moon_size > 0.0 && dot(d, moon_dir) > cos(moon_size * 1.6)) {
		float tm;
		vec4 mb = body(d, normalize(moon_dir), moon_size, light, moon_color, moon_color * 0.45, vec3(0.0), 0.0, vec3(0.0, 1.0, 0.0), 0.0, 0.0, vec3(0.0), tm);
		// moons are airless: no clouds or ice, just the rock
		if (mb.a > 0.0) {
			vec3 n = normalize(d * tm - normalize(moon_dir));
			float crater = fbm3(n * 6.0 + 3.0);
			float day = smoothstep(-0.05, 0.25, dot(n, light));
			col = moon_color * (0.45 + 0.8 * crater) * day;
		}
	}
	if (planet_size > 0.0) {
		vec3 pc = normalize(planet_dir);
		float cosang = dot(d, pc);
		float reach = planet_size * (ring_outer > 0.0 ? ring_outer + 0.2 : 1.5);
		if (cosang > cos(min(reach, 3.0))) {
			float tp;
			vec3 plight = normalize(light - pc * planet_light_bias);
			vec4 pb = body(d, pc, planet_size, plight, planet_a, planet_b, planet_atmo, planet_bands, normalize(planet_axis), planet_clouds, planet_ice, planet_night, tp);
			if (pb.a > 0.0) {
				col = pb.rgb;
			} else {
				col += pb.rgb;
			}
			if (ring_outer > 0.0) {
				vec3 rn = normalize(planet_axis);
				float dn = dot(d, rn);
				if (abs(dn) > 1e-4) {
					float tr = dot(pc, rn) / dn;
					if (tr > 0.0 && (tp < 0.0 || tr < tp)) {
						vec3 rp = d * tr - pc;
						float rr = length(rp) / sin(planet_size);
						if (rr > ring_inner && rr < ring_outer) {
							float f = (rr - ring_inner) / (ring_outer - ring_inner);
							float lanes = 0.55 + 0.45 * sin(f * 60.0 + sin(f * 13.0) * 3.0);
							float gap = smoothstep(0.02, 0.05, abs(f - 0.62));
							float dens = lanes * gap * smoothstep(0.0, 0.06, f) * smoothstep(1.0, 0.9, f);
							// the planet's shadow falls across the far side of the ring
							float along = dot(rp, plight);
							float off = length(rp - plight * along);
							float shade = (along < 0.0 && off < sin(planet_size)) ? 0.12 : 1.0;
							vec3 rc = ring_color * (0.5 + 0.5 * hash21(vec2(floor(f * 90.0), 3.0))) * shade * (0.55 + 0.45 * abs(dot(rn, plight)));
							col = mix(col, rc, dens * 0.82);
						}
					}
				}
			}
		}
	}
	COLOR = col;
}
