// MultiMesh of velocity-aligned streaks: tracer rounds, missiles and explosion sparks.
// Instance basis X length = width, basis Z = direction * length. COLOR.rgb = colour (HDR), COLOR.a = fade.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

varying vec4 v_col;

void vertex() {
	v_col = COLOR;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[2].xyz;
	float len = length(axis);
	vec3 dir = axis / max(len, 1e-5);
	float width = length(MODEL_MATRIX[0].xyz);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - origin);
	vec3 side = cross(dir, to_cam);
	float sl = length(side);
	side = sl > 1e-4 ? side / sl : vec3(1.0, 0.0, 0.0);
	// far away a round would shrink to nothing: hold it at a couple of pixels wide and a short dash long
	float depth = max(-(VIEW_MATRIX * vec4(origin, 1.0)).z, 0.1);
	float px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	width = max(width, px * 2.6);
	len = max(len, px * 16.0);
	vec3 wp = origin + dir * (VERTEX.y * max(len, width)) + side * (VERTEX.x * width);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(to_cam, 0.0)).xyz;
}

void fragment() {
	float across = clamp(1.0 - abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	float along = clamp(UV.y, 0.0, 1.0);                       // 0 = head, 1 = tail (quad mesh V runs top to bottom)
	float head = pow(1.0 - along, 1.5);
	float a = pow(across, 2.0) * head;
	float core = pow(across, 8.0) * pow(1.0 - along, 4.0);
	ALBEDO = (v_col.rgb * a + vec3(1.0) * core * 0.6) * v_col.a;
	ALPHA = 1.0;
}
