// Ephyri bell: a see-through dome. Thin in the middle, bright at the rim, with radial veins,
// so the glowing organs inside show through.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;

#include "hull_common.gdshaderinc"

uniform vec3 bell_color : source_color = vec3(0.25, 0.85, 0.8);
uniform vec3 rim_color : source_color = vec3(0.55, 1.0, 0.95);
uniform vec3 iris_color : source_color = vec3(0.9, 0.5, 1.0);
uniform float body = 0.16;

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
	v_mat = UV.x * 8.0;
	v_flex = UV.y;
}

void fragment() {
	vec3 p = v_pos;
	vec3 emission = vec3(0.0);
	if (wipe(p, emission) || cloak_cut(FRAGCOORD.xy, p)) {
		discard;
	}
	vec3 nm = normalize(v_nrm);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec2 uv;
	vec3 ax_u;
	vec3 ax_v;
	int axis;
	planar(p, nm, uv, ax_u, ax_v, axis);
	float cell = max(ship_len / 20.0, 0.3);
	vec2 vo = voronoi_edge(uv / cell + COLOR.g * 11.0);
	float px = (fwidth(uv.x) + fwidth(uv.y)) / cell;
	float detail = clamp(0.25 / max(px, 1e-5), 0.0, 1.0);
	float vein = (1.0 - smoothstep(0.0, 0.07, vo.x)) * detail;
	float k = 9.0 / max(ship_len, 1.0);
	float wave = 0.5 + 0.5 * sin(TIME * 1.6 + (p.z + p.y * 0.6) * k + COLOR.b * 2.0);
	vec3 col = mix(bell_color, iris_color, fres * 0.6);
	emission += mix(rim_color, iris_color, 0.35 + 0.35 * sin(p.z * k * 0.6 + COLOR.g * 9.0)) * fres * 0.7 + mix(bell_color, team_color, 0.35) * vein * (0.1 + 0.3 * wave);
	emission += vec3(0.9, 1.0, 1.0) * flash * 2.0;
	float rough = 0.12;
	apply_damage(p, col, emission, rough);
	apply_cloak(p, dot(NORMAL, VIEW), col, emission);
	ALBEDO = col * 0.6;
	EMISSION = emission;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.8;
	ALPHA = clamp(body + fres * 0.62 + vein * 0.09 + damage * 0.3, 0.0, 0.95) * (1.0 - cloak * 0.4);
}
