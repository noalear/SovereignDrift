// Skethra hull: cut black chitin. Glossy faceted plates with a beetle sheen, ember light bleeding
// through the seams in a slow double heartbeat, burning eyes, amber brood sacs and pale silk.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "hull_common.gdshaderinc"

uniform vec3 hull_color : source_color = vec3(0.3, 0.25, 0.36);
uniform vec3 hull_color_b : source_color = vec3(0.42, 0.18, 0.22);
uniform vec3 trim_color : source_color = vec3(0.2, 0.18, 0.18);
uniform vec3 glow_color : source_color = vec3(1.0, 0.2, 0.05);
uniform vec3 engine_color : source_color = vec3(1.0, 0.33, 0.1);
uniform vec3 sheen_a : source_color = vec3(0.35, 0.1, 0.55);
uniform vec3 sheen_b : source_color = vec3(0.05, 0.45, 0.35);
uniform vec3 sac_color : source_color = vec3(1.0, 0.55, 0.12);
uniform vec3 silk_color : source_color = vec3(0.72, 0.8, 0.95);

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
	v_mat = UV.x * 8.0;
	v_flex = UV.y;
}

float heartbeat(float t) {
	t = fract(t);
	return exp(-11.0 * t) + 0.55 * exp(-13.0 * abs(t - 0.24));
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
	// small plates and the large seams between plate groups
	float cell = max(ship_len / 34.0, 0.22);
	vec2 vo = voronoi_edge(uv / cell + prnd * 17.0);
	float px = (fwidth(uv.x) + fwidth(uv.y)) / cell;
	float detail = clamp(0.25 / max(px, 1e-5), 0.0, 1.0);
	float groove = (1.0 - smoothstep(0.0, 0.07, vo.x)) * detail;
	float big = cell * 3.6;
	vec2 vb = voronoi_edge(uv / big + prnd * 5.0 + 3.7);
	float pxb = (fwidth(uv.x) + fwidth(uv.y)) / big;
	float detail_b = clamp(0.3 / max(pxb, 1e-5), 0.0, 1.0);
	float seam = (1.0 - smoothstep(0.0, 0.045, vb.x)) * detail_b;
	float tone = fbm3(p * (6.0 / max(ship_len, 1.0)) + seed);
	float k = 7.0 / max(ship_len, 1.0);
	float beat = heartbeat(TIME * 0.55 + p.z * k * 0.35 + COLOR.b * 0.15 + seed * 0.1);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = (1.0 - ndv) * (1.0 - ndv);

	vec3 albedo;
	float rough = 0.3;
	float metal = 0.12;
	if (m == M_HULL) {
		albedo = mix(hull_color, hull_color_b, smoothstep(0.45, 0.8, tone)) * (0.7 + 0.6 * vo.y);
		albedo *= 1.0 - 0.6 * groove;
		rough = 0.42 + 0.25 * vo.y;
		// beetle sheen: colour shifts with the plate and the view angle
		vec3 sheen = mix(sheen_a, sheen_b, clamp(vo.y * 1.3 + fres * 0.8 - 0.3, 0.0, 1.0));
		albedo += sheen * (0.06 + fres * 0.5);
		// ember seams: only where the mask lets the light through
		float lit = seam * smoothstep(0.42, 0.62, fbm3(p * (2.6 / max(ship_len, 1.0)) + seed * 1.7 + 9.0));
		emission += mix(glow_color, team_color, 0.3) * lit * (0.35 + 1.5 * beat);
	} else if (m == M_TRIM) {
		float ridge = 0.5 + 0.5 * sin((uv.x - uv.y) / cell * 9.0);
		albedo = trim_color * (0.6 + 0.5 * ridge) * (0.8 + 0.4 * vo.y);
		rough = 0.55;
		metal = 0.0;
	} else if (m == M_ACCENT) {
		// war paint: team colour chevrons over the shell
		float chev = abs(fract((uv.y + abs(uv.x) * 0.8) / (cell * 2.4)) - 0.5) * 2.0;
		float band = smoothstep(0.3, 0.42, chev);
		albedo = mix(hull_color * 1.2, team_color * 0.5, band) * (0.75 + 0.4 * vo.y);
		albedo *= 1.0 - 0.5 * groove;
		emission += team_color * band * (0.1 + 0.3 * beat);
		rough = 0.5;
		metal = 0.0;
	} else if (m == M_GLOW) {
		float flick = 0.85 + 0.15 * sin(TIME * 7.0 + COLOR.b * 40.0);
		albedo = glow_color * 0.3;
		emission += mix(glow_color, vec3(1.0, 0.8, 0.5), 0.35 * ndv) * (0.9 + 1.0 * ndv * ndv) * flick;
		rough = 0.1;
		metal = 0.0;
	} else if (m == M_ENGINE) {
		albedo = vec3(0.02);
		emission += mix(engine_color, vec3(1.0, 0.9, 0.7), 0.3 * thrust) * (0.6 + 3.2 * (0.25 + thrust));
	} else if (m == M_GLASS) {
		// brood sac: amber resin lit from inside, dark shapes drifting within
		float inner = fbm3(p * (30.0 / max(ship_len, 1.0)) + vec3(0.0, TIME * 0.15, 0.0) + prnd * 9.0);
		albedo = sac_color * 0.12;
		emission += sac_color * (0.18 + 0.7 * ndv * smoothstep(0.3, 0.7, inner)) * (0.7 + 0.6 * beat);
		emission += sac_color * fres * 0.35;
		rough = 0.08;
		metal = 0.0;
	} else if (m == M_SPECIAL) {
		// silk: pale threads with dew beads of light sliding along them
		float run = dot(p, vec3(0.7, 0.9, 0.6)) * (40.0 / max(ship_len, 1.0));
		float bead = max(0.0, sin(run - TIME * 1.4 + COLOR.b * 30.0));
		bead = bead * bead * bead * bead;
		// wound thread: fine diagonal wraps catch the light
		float wrap = 0.5 + 0.5 * sin(run * 9.0 + sin(run * 0.7) * 3.0);
		albedo = silk_color * (0.2 + 0.16 * wrap);
		emission += silk_color * (0.035 + 0.3 * bead) + team_color * 0.03;
		rough = 0.5;
		metal = 0.0;
	} else {
		albedo = hull_color;
	}
	albedo *= mix(0.4, 1.0, ao);
	apply_damage(p, albedo, emission, rough);
	// space is dark and so is chitin: a little self-light and a rim keep the facets readable
	emission += albedo * 0.3;
	emission += mix(sheen_a, glow_color, 0.45) * fres * 0.45 * ao;
	emission += vec3(1.0, 0.85, 0.7) * flash * 3.0;
	apply_cloak(p, dot(NORMAL, VIEW), albedo, emission);
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.35;
	EMISSION = emission;
	AO = mix(0.3, 1.0, ao);
	AO_LIGHT_AFFECT = 0.3;
}
