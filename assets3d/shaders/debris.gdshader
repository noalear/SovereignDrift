// Hull wreckage flung out of an explosion: dark scorched shards with edges still glowing.
// COLOR.rgb = glow tint, COLOR.a = remaining heat 0..1.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying vec4 v_col;
varying vec3 v_pos;

void vertex() {
	v_col = COLOR;
	v_pos = VERTEX;
}

void fragment() {
	float heat = clamp(v_col.a, 0.0, 1.0);
	// the torn edge (far from the shard's centre) stays hot longest
	float edge = smoothstep(0.44, 0.62, length(v_pos));
	ALBEDO = vec3(0.16, 0.155, 0.15);
	ROUGHNESS = 0.6;
	METALLIC = 0.3;
	// only the rim glows, and it cools quickly: a whole glowing shard reads as orange paper
	EMISSION = v_col.rgb * heat * heat * (0.04 + 1.5 * edge * heat);
}
