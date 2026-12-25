// Camera-facing soft glow sprite (engine halo, muzzle flash, impact flare). Additive.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(0.45, 0.72, 1.0);
uniform float power = 1.0;
uniform float streak = 0.35;   // anamorphic horizontal streak amount
uniform float depth_bias = 0.0;
uniform float min_pixels = 18.0;
varying float v_far;

void vertex() {
	// billboard, keeping the node's scale
	vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	float depth = max(-(VIEW_MATRIX * MODEL_MATRIX[3]).z, 0.1);
	float px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	// hold a minimum size on screen so every drive is a point of light from the far camera
	float grow = max(1.0, px * min_pixels / max(sx.x, 1e-4));
	sx *= grow;
	v_far = clamp((grow - 1.0) * 0.5, 0.0, 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sx.x, INV_VIEW_MATRIX[1] * sx.y,
			INV_VIEW_MATRIX[2] * sx.z, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;
	float glow = pow(max(0.0, 1.0 - r), 2.6);
	float corev = pow(max(0.0, 1.0 - r * 3.2), 2.0) * 2.0;
	float st = pow(max(0.0, 1.0 - abs(d.y) * 26.0), 2.0) * pow(max(0.0, 1.0 - abs(d.x) * 2.0), 2.0) * streak;
	float a = (glow * 0.1 + corev * 0.3 + st * 0.4) * power;
	// grown flares are mostly colour: the white core would turn a far fleet into white dots
	ALBEDO = color * a * mix(1.5, 2.2, v_far) + vec3(1.0) * corev * 0.08 * power * (1.0 - v_far);
	ALPHA = 1.0;
}
