// Energy shield shell: invisible until hit, then a hex lattice flares and ripples out from the impact.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(0.3, 0.7, 1.0);
uniform vec4 hits[6];          // xyz = direction on the unit shell, w = seconds since the hit (<0 = unused)
uniform float strength[6];
uniform float idle = 0.0;      // faint always-on shimmer (0 = none)
uniform float hex_scale = 9.0;
uniform int pattern = 0;       // 0 hex lattice, 1 flowing water caustics, 2 angular web
varying vec3 v_dir;

float hex_edge(vec2 p) {
	// distance to hexagon cell edge, 0 at the edge
	vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	return 0.5 - max(g.x, g.x * 0.5 + g.y * 0.8660254);
}

float lattice(vec3 d) {
	// project the shell direction to 2D by its dominant axis so cells stay even
	vec3 a = abs(d);
	vec2 uv = a.x > a.y && a.x > a.z ? d.yz / a.x : (a.y > a.z ? d.xz / a.y : d.xy / a.z);
	uv *= hex_scale;
	if (pattern == 1) {
		float w = sin(uv.x * 1.3 + TIME * 1.7 + sin(uv.y * 1.1 + TIME)) + sin(uv.y * 1.6 - TIME * 1.3 + sin(uv.x * 0.9));
		return smoothstep(0.25, 0.0, abs(w) * 0.5);
	}
	if (pattern == 2) {
		float ang = atan(uv.y, uv.x);
		float rad = length(uv);
		float spokes = smoothstep(0.08, 0.0, abs(fract(ang / 6.2831853 * 12.0) - 0.5) * 2.0 * 0.5 - 0.0) ;
		float rings = smoothstep(0.1, 0.0, abs(fract(rad * 0.7) - 0.5) - 0.38);
		return max(smoothstep(0.92, 1.0, 1.0 - abs(fract(ang / 6.2831853 * 12.0) - 0.5) * 2.0 * 0.12 * rad), rings);
	}
	return smoothstep(0.07, 0.0, hex_edge(uv));
}

void vertex() {
	v_dir = normalize(VERTEX);
}

void fragment() {
	vec3 d = normalize(v_dir);
	float fres = pow(clamp(1.0 - dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
	float lat = lattice(d);
	float e = idle * (0.25 * fres + 0.12 * lat);
	for (int i = 0; i < 6; i++) {
		float age = hits[i].w;
		if (age < 0.0) {
			continue;
		}
		float ang = acos(clamp(dot(d, normalize(hits[i].xyz)), -1.0, 1.0));
		float life = clamp(1.0 - age / 1.1, 0.0, 1.0);
		float front = age * 2.6;                                   // ripple travels across the shell
		float ring = exp(-pow((ang - front) * 7.0, 2.0));
		float spot = exp(-ang * ang * 9.0) * life * life;
		float area = exp(-ang * ang * 1.6);
		float s = strength[i];
		e += s * (spot * 2.2 + ring * life * 0.9 + area * life * (0.06 + lat * 0.7) + fres * area * life * 0.5);
	}
	// many hits at once must not fill the whole shell with light
	e = e / (1.0 + 0.55 * e);
	// the shell is glass, not paint: cell interiors facing the camera stay thin so the hull
	// shows through, the lattice lines and the rim carry the light
	e *= mix(0.38, 1.0, clamp(max(fres * 1.4, lat), 0.0, 1.0));
	ALBEDO = mix(color, vec3(1.0), clamp(e - 1.1, 0.0, 0.6)) * e * 0.5;
	ALPHA = 1.0;
}
