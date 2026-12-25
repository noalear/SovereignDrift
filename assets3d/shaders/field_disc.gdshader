// Area-effect fields drawn as a disc on the play plane: gravity well (0), cloak field (1), guard field (2).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.5, 0.6, 1.0);
uniform int kind = 0;
uniform float power = 1.0;

// Distance to the nearest hexagon edge (0 on the edge, 0.5 at the centre) for a grid of the given scale.
float hex_edge(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 hc = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - hc.xy * s, p - (hc.zw + 0.5) * s);
	vec2 g = dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw;
	g = abs(g);
	return 0.5 - max(dot(g, s * 0.5), g.x);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	if (r > 1.0) {
		discard;
	}
	float a = atan(q.y, q.x);
	float px = fwidth(r) + 1e-5;
	// a crisp boundary line with a soft band inside it
	float v = (1.0 - smoothstep(px * 0.8, px * 2.4, abs(r - 0.99))) * 0.9;
	float inner = smoothstep(0.8, 0.99, r);
	v += inner * inner * 0.14;
	if (kind == 0) {
		// spiral arms winding inward and rings contracting on the core
		float sp = sin(a * 5.0 + log(max(r, 0.03)) * 8.0 + TIME * 1.3);
		v += smoothstep(0.8, 1.0, sp) * 0.2 * smoothstep(0.04, 0.3, r) * (1.0 - r * 0.6);
		float rings = fract(r * 7.0 + TIME * 0.35);
		v += (1.0 - smoothstep(0.0, 0.06, rings)) * 0.14 * smoothstep(0.05, 0.4, r);
		v += (1.0 - smoothstep(0.0, 0.12, r)) * 0.5;
	} else if (kind == 1) {
		// a slow moire, like heat over a road
		float n = sin(a * 26.0 + TIME * 0.5) * sin(r * 34.0 - TIME * 0.9);
		v += smoothstep(0.55, 1.0, n) * 0.07 * smoothstep(0.35, 0.95, r);
		v += 0.02 * (1.0 - r);
	} else {
		// hex cells that brighten toward the rim, with a pulse running outward
		float he = hex_edge(q * 13.0);
		float cells = 1.0 - smoothstep(0.0, 0.035 + px * 6.0, he);
		float pulse = 1.0 - smoothstep(0.0, 0.1, abs(fract(TIME * 0.22) * 1.2 - r));
		v += cells * (0.05 + 0.16 * inner + 0.2 * pulse) * smoothstep(0.1, 0.5, r);
	}
	ALBEDO = color * v * power;
}
