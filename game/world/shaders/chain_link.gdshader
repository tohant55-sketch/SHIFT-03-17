shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
varying vec3 world_pos;
uniform float across_x = 1.0;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float u = mix(world_pos.z, world_pos.x, across_x);
	float a = abs(fract((u + world_pos.y) * 5.0) - 0.5);
	float b = abs(fract((u - world_pos.y) * 5.0) - 0.5);
	float d = min(a,b);
	// Real diamond-shaped mesh instead of a translucent wall.
	float w = clamp(fwidth(d) * 0.38, 0.035, 0.12);
	ALPHA = 1.0 - smoothstep(w, w + 0.025, d);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = vec3(0.23,0.25,0.26);
	ROUGHNESS = 0.76;
	METALLIC = 0.42;
}
