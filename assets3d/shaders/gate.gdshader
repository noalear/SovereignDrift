// Hyperspace window: the bright rectangle a ship passes through as it leaves or arrives.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(0.4, 0.8, 1.0);
uniform float amount = 1.0;
uniform vec2 aspect = vec2(1.0, 1.0);

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	// distance to the edge in the same units along both sides, so the frame has an even thickness
	vec2 e = (1.0 - abs(p)) * aspect / max(aspect.x, aspect.y);
	float edge = min(e.x, e.y);
	float frame = smoothstep(0.05, 0.0, abs(edge - 0.035));
	float halo = smoothstep(0.22, 0.0, edge) * 0.35;
	// the sheet itself: faint, with bands of light running across it
	float band = 0.5 + 0.5 * sin(p.y * 26.0 + TIME * 7.0 + sin(p.x * 5.0 + TIME * 2.0) * 2.0);
	float grain = hash21(floor(p * 60.0) + floor(TIME * 24.0));
	float sheet = step(0.0, edge) * (0.1 + 0.1 * band * band + 0.05 * grain);
	float a = (frame * 1.3 + halo + sheet) * amount * step(0.0, edge);
	ALBEDO = mix(color, vec3(1.0), frame * 0.5) * a;
	ALPHA = 1.0;
}
