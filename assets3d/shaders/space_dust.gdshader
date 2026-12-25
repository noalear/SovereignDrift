// Motes of dust that fill the space round the camera and wrap as it moves, so panning and zooming
// have something close to slide past. Instance origin = position inside a cube of side `box`.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform float box = 1400.0;
uniform vec3 color : source_color = vec3(0.6, 0.75, 1.0);
uniform float energy = 0.35;
varying float v_fade;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 rel = mod(o - cam + box * 0.5, box) - box * 0.5;
	vec3 vp = (VIEW_MATRIX * vec4(cam + rel, 1.0)).xyz;
	float depth = max(-vp.z, 0.1);
	float px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float size = max(0.35 + 0.5 * fract(o.x * 7.13), px * 1.6);
	vp.xy += VERTEX.xy * size;
	VERTEX = vp;
	float d = length(rel);
	// fade in from the camera and out toward the edge of the cube
	v_fade = smoothstep(8.0, 60.0, d) * (1.0 - smoothstep(box * 0.3, box * 0.5, d)) * (0.4 + 0.6 * fract(o.y * 3.7));
}

void fragment() {
	float r = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = color * r * r * v_fade * energy;
	ALPHA = 1.0;
}
