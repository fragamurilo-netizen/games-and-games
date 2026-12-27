shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Os dois lados se encontram à frente. O forro superior acompanha os
// gomos sempre acima da cabeça, inclusive enquanto o tecido se recolhe.
instance uniform float closure = 1.0;

void vertex() {
	float bend = (1.0 - closure) * UV.x;
	mat2 turn = mat2(vec2(cos(bend), sin(bend)),vec2(-sin(bend),cos(bend)));
	VERTEX.xz = turn * VERTEX.xz;
	NORMAL.xz = turn * NORMAL.xz;
}

void fragment() {
	float side = abs(UV.x) / 3.14159265;
	float binding = smoothstep(0.985,0.991,side);
	vec3 trim = vec3(0.68,0.46,0.23);
	ALBEDO = mix(COLOR.rgb, trim, binding);
	ROUGHNESS = mix(0.87,0.47,binding);
}
