// Ribbon trail behind small craft. The mesh is built in world space by Trail3D:
// VERTEX = point on the path, NORMAL = path direction, UV.x = side (0 or 1), UV.y = age 0..1.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform vec3 color : source_color = vec3(0.45, 0.72, 1.0);
uniform float width = 1.0;

void vertex() {
	vec3 wp = VERTEX;                       // already world space (node is top-level, identity)
	vec3 dir = normalize(NORMAL);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 side = normalize(cross(dir, to_cam));
	float age = UV.y;
	float depth = max(-(VIEW_MATRIX * vec4(wp, 1.0)).z, 0.1);
	float px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	// never thinner than a few pixels, so a fighter's wake still reads from the far camera
	float w = max(width, px * 4.5) * mix(1.0, 0.25, age);
	wp += side * (UV.x - 0.5) * w;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(to_cam, 0.0)).xyz;
}

void fragment() {
	float across = clamp(1.0 - abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	float age = clamp(UV.y, 0.0, 1.0);
	float a = pow(across, 2.5) * pow(1.0 - age, 2.0);
	vec3 c = mix(color, vec3(1.0), pow(across, 6.0) * (1.0 - age) * 0.7);
	ALBEDO = c * a * 0.85;
	ALPHA = 1.0;
}
