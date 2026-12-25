// Solborn hull: plated industrial armour, team paint, lit windows, radiators.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "hull_common.gdshaderinc"

uniform vec3 hull_color : source_color = vec3(0.60, 0.62, 0.66);
uniform vec3 trim_color : source_color = vec3(0.43, 0.45, 0.50);
instance uniform vec2 aim = vec2(1.0, 0.0);   // cos, sin of the turret yaw (0 = facing forward)
uniform float self_light = 0.07;   // raised on the fallback renderer, which has little ambient
uniform vec3 glow_color : source_color = vec3(0.55, 0.85, 1.0);
uniform vec3 engine_color : source_color = vec3(0.45, 0.75, 1.0);
uniform vec3 window_color : source_color = vec3(1.0, 0.78, 0.42);
uniform vec3 radiator_color : source_color = vec3(1.0, 0.33, 0.08);
uniform vec3 rim_color : source_color = vec3(0.35, 0.5, 0.8);
uniform float panel_div = 34.0;      // big panels per ship length
uniform float window_size = 2.2;     // metres
uniform float rust = 0.0;            // pirates: 1 = rusted and patched

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
	v_mat = UV.x * 8.0;
	v_flex = UV.y;
	// turret houses and barrels carry their pivot in the second UV set (u = x + 1000, v = 1 - z):
	// turn them about the vertical axis. Plating stays put because v_pos keeps the rest pose.
	if (UV2.x > 500.0) {
		vec2 pv = vec2(UV2.x - 1000.0, UV2.y - 1.0);
		vec2 d = VERTEX.xz - pv;
		VERTEX.xz = pv + vec2(d.x * aim.x - d.y * aim.y, d.x * aim.y + d.y * aim.x);
		NORMAL.xz = vec2(NORMAL.x * aim.x - NORMAL.z * aim.y, NORMAL.x * aim.y + NORMAL.z * aim.x);
	}
}

// Hierarchical plating: big cells, some split into 2x2 or 4x4.
// Returns distance to plate edge (metres) in x, plate hash in y, plate size in z, edge slope in gx/gy.
vec3 plates(vec2 uv, float size, out vec2 slope, out vec2 cell_uv) {
	vec2 c = floor(uv / size);
	float h = hash21(c + seed);
	float s = size;
	if (h < 0.42) {
		s *= 0.5;
		c = floor(uv / s);
		float h2 = hash21(c + 11.3 + seed);
		if (h2 < 0.35) {
			s *= 0.5;
			c = floor(uv / s);
		}
	}
	// stagger rows a little like brickwork
	vec2 f = fract(uv / s);
	cell_uv = f;
	vec2 dm = min(f, 1.0 - f) * s;
	vec2 sgn = step(0.5, f) * 2.0 - 1.0;
	float bw = size * 0.05;
	slope = sgn * (1.0 - smoothstep(0.0, bw, dm));
	return vec3(min(dm.x, dm.y), hash21(c * 1.7 + 3.1 + seed), s);
}

void fragment() {
	int m = int(floor(v_mat));
	vec3 p = v_pos;
	vec3 nm = normalize(v_nrm);
	vec3 emission = vec3(0.0);
	if (wipe(p, emission) || cloak_cut(FRAGCOORD.xy, p)) {
		discard;
	}
	vec2 uv;
	vec3 ax_u;
	vec3 ax_v;
	int axis;
	planar(p, nm, uv, ax_u, ax_v, axis);

	float ao = COLOR.r;
	float prnd = COLOR.g;
	float size = max(ship_len / panel_div, 0.35);
	vec2 slope;
	vec2 cuv;
	vec3 pl = plates(uv + prnd * 37.0, size, slope, cuv);
	float px = fwidth(uv.x) + fwidth(uv.y);        // metres per pixel-ish
	float line_w = size * 0.012;
	float line = 1.0 - smoothstep(line_w, line_w + px * 1.2, pl.x);
	float line_fade = clamp(size * 0.06 / max(px, 1e-5), 0.0, 1.0); // fade plating when sub-pixel
	line *= line_fade;
	float tint = pl.y;
	float grime = fbm3(p * (14.0 / max(ship_len, 1.0)) + seed);
	// streaks running aft
	float streak = vnoise3(vec3(p.x * 60.0 / ship_len, p.y * 60.0 / ship_len, p.z * 5.0 / ship_len));

	vec3 albedo;
	float rough = 0.5;
	float metal = 0.5;
	float bump = 0.55;
	float pulse = 0.5 + 0.5 * sin(TIME * 2.0 + COLOR.b * 6.283);

	if (m == M_HULL) {
		float lot = hash11(tint * 91.7 + 0.31);
		// plate families: light fresh plating, older grey, dark replacement plates, the odd painted one
		float shade = mix(0.72, 1.04, tint) * mix(1.0, 0.6, step(0.87, lot) * line_fade);
		albedo = hull_color * shade * mix(vec3(1.03, 1.0, 0.95), vec3(0.93, 0.97, 1.03), lot);
		float painted = step(lot, 0.05) * line_fade * step(20.0, ship_len);
		albedo = mix(albedo, team_color * 0.75, painted * 0.7);
		// louvred vent plates
		float vent = step(0.9, tint) * step(lot, 0.7) * step(0.06, lot) * line_fade;
		float inner = step(0.16, cuv.x) * step(cuv.x, 0.84) * step(0.2, cuv.y) * step(cuv.y, 0.8);
		float slats = step(0.5, fract(cuv.y * 7.0));
		albedo = mix(albedo, vec3(0.025), vent * inner * slats * 0.85);
		// worn plate edges show bare metal
		float edge = smoothstep(line_w * 7.0, line_w * 1.5, pl.x) * line_fade;
		albedo += vec3(0.08) * edge * (0.3 + 0.7 * grime);
		rough = 0.5 + 0.28 * tint - 0.12 * edge;
		metal = 0.55;
		// windows: rows of small lit rectangles on some of the larger plates
		if (ship_len > 24.0 && axis != 1) {
			float ws = window_size * clamp(ship_len / 300.0, 0.55, 2.0);
			vec2 wuv = uv / ws;
			vec2 wc = floor(wuv);
			vec2 wf = fract(wuv);
			float band = hash21(vec2(floor(wuv.y * 0.25) + 7.0, floor(wuv.x / 14.0)) + seed + prnd * 9.0);
			float row = step(0.5, fract(wuv.y * 0.5));          // every other row
			float lit = step(0.42, hash21(wc + seed));
			float rect = step(0.2, wf.x) * step(wf.x, 0.8) * step(0.3, wf.y) * step(wf.y, 0.72);
			float wfade = clamp(ws * 0.5 / max(px, 1e-5), 0.0, 1.0);
			float w = step(0.72, band) * row * lit * rect;
			// keep windows off plate seams
			w *= step(line_w * 3.0, pl.x);
			emission += window_color * w * 1.8 * mix(0.3, 1.0, wfade);
			albedo = mix(albedo, vec3(0.02), w);
		}
	} else if (m == M_TRIM) {
		// machinery, struts and deck fittings: gunmetal. Kept only half metallic: a mirror-metal
		// part has nothing to reflect out here and reads as a black hole in the hull.
		albedo = trim_color * (0.8 + 0.5 * tint);
		rough = 0.42 + 0.2 * tint;
		metal = 0.5;
	} else if (m == M_ACCENT) {
		albedo = team_color * (0.8 + 0.3 * tint);
		// chipped paint
		float chip = smoothstep(0.62, 0.7, grime + 0.25 * streak);
		albedo = mix(albedo, hull_color * 0.5, chip * 0.7);
		rough = 0.45;
		metal = 0.35;
		emission += team_color * 0.12;
	} else if (m == M_GLOW) {
		albedo = glow_color * 0.2;
		emission += glow_color * (1.4 + 1.6 * pulse);
		rough = 0.3;
		bump = 0.0;
		line = 0.0;
	} else if (m == M_ENGINE) {
		albedo = vec3(0.02);
		float hot = 0.25 + thrust * 1.0;
		emission += mix(engine_color, vec3(1.0), 0.3 * thrust) * (0.6 + 3.2 * hot);
		bump = 0.0;
		line = 0.0;
	} else if (m == M_GLASS) {
		// window bands and hangar mouths: lit glass with mullions
		float ws = max(size * 0.5, 0.4);
		vec2 g = fract(uv / ws);
		float mull = step(0.1, g.x) * step(0.14, g.y);
		float hcell = hash21(floor(uv / ws) + seed);
		float flick = mix(0.12, 1.0, step(0.35, hcell)) * (0.7 + 0.3 * hcell);
		albedo = vec3(0.03, 0.04, 0.05);
		emission += window_color * mull * flick * mix(0.4, 0.95, step(24.0, ship_len));
		rough = 0.08;
		metal = 0.9;
		bump = 0.0;
		line = 0.0;
	} else {
		// radiators: dark fins with glowing heat lines
		float fins = smoothstep(0.35, 0.5, abs(fract(uv.x / max(size * 0.22, 0.12)) - 0.5));
		albedo = vec3(0.035, 0.035, 0.04);
		float heat = 0.25 + 0.75 * thrust;
		emission += radiator_color * fins * heat * (0.55 + 0.45 * vnoise3(p * 0.3 + TIME * 0.2));
		rough = 0.6;
		metal = 0.7;
		bump = 0.0;
		line = 0.0;
	}

	if (rust > 0.0 && m <= M_ACCENT) {
		float rn = fbm3(p * (30.0 / max(ship_len, 1.0)) + 40.0 + seed);
		float patch_m = smoothstep(0.45, 0.6, rn + 0.2 * streak);
		albedo = mix(albedo, vec3(0.36, 0.15, 0.06) * (0.6 + 0.8 * rn), patch_m * 0.75 * rust);
		rough = mix(rough, 0.9, patch_m * rust);
		metal = mix(metal, 0.2, patch_m * rust);
	}
	// seams, grime, AO
	albedo *= 1.0 - 0.6 * line;
	albedo *= 0.72 + 0.4 * grime;
	albedo *= mix(1.0, 0.76, streak * streak * step(float(m), 2.5));
	// undersides sit in their own shadow
	albedo *= mix(0.74, 1.0, smoothstep(-0.7, 0.15, nm.y) * step(float(m), 2.5) + step(2.5, float(m)));
	rough = clamp(rough + 0.25 * line + 0.15 * (grime - 0.5), 0.05, 1.0);
	// small fittings sit right on the plating, where the baked occlusion is near zero: ease it
	// for them or they come out black
	float ao_floor = (m == M_TRIM) ? 0.78 : 0.3;
	albedo *= mix(ao_floor, 1.0, ao);

	// pillowed plates
	vec3 n2 = normalize(nm + (ax_u * slope.x + ax_v * slope.y) * bump * line_fade * 0.6);

	apply_damage(p, albedo, emission, rough);

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	emission += rim_color * fres * 0.22 * ao;
	// a trace of self-light so the shadowed side keeps its plating
	emission += albedo * self_light * ao;
	emission += vec3(1.0, 0.95, 0.9) * flash * 3.0;

	apply_cloak(p, dot(NORMAL, VIEW), albedo, emission);
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
	EMISSION = emission;
	AO = mix((m == M_TRIM) ? 0.65 : 0.25, 1.0, ao);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n2, 0.0)).xyz);
}
