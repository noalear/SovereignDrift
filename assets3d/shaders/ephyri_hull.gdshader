// Ephyri hull: living skin. Pearly, wet, iridescent at glancing angles, with bioluminescent
// spots that pulse in waves down the body. Tentacles (flex weight in UV.y) sway on their own.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "hull_common.gdshaderinc"

uniform vec3 hull_color : source_color = vec3(0.16, 0.42, 0.46);
uniform vec3 hull_color_b : source_color = vec3(0.42, 0.3, 0.55);
uniform vec3 trim_color : source_color = vec3(0.07, 0.11, 0.16);
uniform vec3 glow_color : source_color = vec3(0.3, 1.0, 0.85);
uniform vec3 engine_color : source_color = vec3(0.35, 1.0, 0.85);
uniform vec3 iris_color : source_color = vec3(0.95, 0.45, 0.9);
uniform vec3 rim_color : source_color = vec3(0.25, 0.9, 0.8);
uniform float sway = 1.0;

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
	v_mat = UV.x * 8.0;
	v_flex = UV.y;
	if (UV.y > 0.001) {
		float f = UV.y;
		float amp = ship_len * 0.04 * f * f * sway * (1.0 - 0.45 * thrust);
		float ph = COLOR.b * 6.2831853 + seed;
		float k = 16.0 / max(ship_len, 1.0);
		float along = (VERTEX.z + VERTEX.y) * k;
		float w = TIME * 1.3;
		VERTEX += vec3(sin(w + along + ph), cos(w * 0.83 + along * 1.3 + ph * 1.7), sin(w * 0.6 + along * 0.7 + ph) * 0.3) * amp;
	}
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
	float cell = max(ship_len / 26.0, 0.3);
	vec2 vo = voronoi_edge(uv / cell + prnd * 13.0);
	float px = (fwidth(uv.x) + fwidth(uv.y)) / cell;
	float detail = clamp(0.25 / max(px, 1e-5), 0.0, 1.0);
	float edge = (1.0 - smoothstep(0.0, 0.09, vo.x)) * detail;
	float tone = fbm3(p * (7.0 / max(ship_len, 1.0)) + seed);
	float k = 9.0 / max(ship_len, 1.0);
	// a pulse that travels from bow (-Z) to stern
	float wave = 0.5 + 0.5 * sin(TIME * 1.6 + (p.z + p.y * 0.6) * k + COLOR.b * 2.0);
	wave = wave * wave;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);

	vec3 albedo;
	float rough = 0.28;
	float metal = 0.0;
	float bump = 0.0;
	if (m == M_HULL) {
		albedo = mix(hull_color, hull_color_b, smoothstep(0.35, 0.7, tone)) * (0.8 + 0.3 * vo.y);
		albedo *= 1.0 - 0.35 * edge;
		// light organs: some cells glow
		float spot = step(0.86, vo.y) * smoothstep(0.12, 0.3, vo.x) * detail;
		emission += mix(glow_color, iris_color, step(0.955, vo.y)) * spot * (0.2 + 1.2 * wave);
		albedo = mix(albedo, iris_color, fres * 0.55);
		bump = 0.5;
	} else if (m == M_TRIM) {
		float ridge = 0.5 + 0.5 * sin((uv.x + uv.y) / cell * 18.0);
		albedo = trim_color * (0.7 + 0.5 * ridge);
		rough = 0.45;
		albedo = mix(albedo, iris_color * 0.5, fres * 0.4);
	} else if (m == M_ACCENT) {
		float vein = (1.0 - smoothstep(0.0, 0.06, vo.x)) * detail;
		albedo = team_color * (0.55 + 0.3 * tone);
		emission += team_color * (0.14 + 0.7 * vein * (0.4 + 0.6 * wave));
		rough = 0.35;
	} else if (m == M_GLOW) {
		albedo = glow_color * 0.3;
		emission += mix(glow_color, team_color, 0.25) * (0.7 + 1.0 * wave);
	} else if (m == M_ENGINE) {
		albedo = vec3(0.02);
		emission += mix(engine_color, vec3(1.0), 0.3 * thrust) * (0.6 + 3.2 * (0.25 + thrust));
	} else if (m == M_SPECIAL) {
		// tentacles: darker stalk, glowing toward the tip, a bead of light running down
		float f = v_flex;
		albedo = mix(hull_color * 0.6, hull_color_b * 0.9, f);
		float bead = pow(max(0.0, sin(TIME * 2.2 - f * 9.0 + COLOR.b * 6.28)), 6.0);
		vec3 tcol = mix(glow_color, iris_color, 0.5 + 0.5 * sin(COLOR.b * 17.0 + f * 2.0));
		emission += tcol * (f * f * 0.42 + bead * 0.9 * f);
		emission += team_color * 0.07;
	} else {
		albedo = hull_color;
	}
	albedo *= mix(0.35, 1.0, ao);
	albedo *= 0.8 + 0.3 * tone;
	vec3 n2 = nm;
	if (bump > 0.0) {
		// cells bulge a little: push the normal away from the cell edge
		float e = edge * bump;
		n2 = normalize(nm + (ax_u * (hash21(floor(uv / cell)) - 0.5) + ax_v * (vo.y - 0.5)) * e * 0.5);
	}
	apply_damage(p, albedo, emission, rough);
	emission += mix(rim_color, iris_color, smoothstep(0.4, 0.75, tone)) * fres * 0.3 * ao;
	emission += vec3(0.9, 1.0, 1.0) * flash * 3.0;
	apply_cloak(p, dot(NORMAL, VIEW), albedo, emission);
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.65;
	EMISSION = emission;
	AO = mix(0.3, 1.0, ao);
	AO_LIGHT_AFFECT = 0.3;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n2, 0.0)).xyz);
}
