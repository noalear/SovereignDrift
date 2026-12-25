// Engine exhaust cone: additive, soft-edged, flickering. Cone mesh runs along Y, wide end at the nozzle.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(0.45, 0.72, 1.0);
uniform float power = 1.0;
varying float v_t;

float hash(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

void vertex() {
	// UV.y runs 0 at the top (tip) to 1 at the bottom (nozzle) on CylinderMesh
	v_t = clamp(UV.y * 2.0, 0.0, 1.0);
}

void fragment() {
	float along = v_t;                       // 1 at nozzle, 0 at tip
	vec3 nn = NORMAL / max(length(NORMAL), 1e-5);
	float ndv = clamp(abs(dot(nn, normalize(VIEW))), 0.0, 1.0);
	float core = ndv * sqrt(max(ndv, 0.0));   // bright where we look through the middle
	float fade = along * along * step(0.01, along);
	float t = TIME * 26.0;
	float flick = 0.86 + 0.14 * mix(hash(floor(t)), hash(floor(t) + 1.0), fract(t));
	float shock = 0.75 + 0.25 * sin(along * 26.0 - TIME * 40.0);
	vec3 hot = mix(color, vec3(1.0), smoothstep(0.7, 1.0, along) * 0.5);
	float a = core * fade * flick * mix(1.0, shock, 0.35) * power;
	ALBEDO = hot * a * 0.75;
	ALPHA = 1.0;
}
