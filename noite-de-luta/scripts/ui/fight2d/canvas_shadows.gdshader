shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// Cada quadrilátero cobre só a penumbra de um segmento. O canal x guarda
// a fração ocupada pela parte reta da cápsula e os demais, a densidade nas pontas.
varying vec3 shape;

void vertex() {
	shape = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	vec2 p = abs(UV * 2. - 1.);
	p.x = max(0., p.x - shape.x) / max(1. - shape.x, .001);
	float radial = max(1. - dot(p, p), 0.);
	ALBEDO = vec3(.014, .018, .03);
	float along = (UV.x - .5) / max(shape.x,.002);
	float density = mix(shape.y,shape.z,smoothstep(-.5,.5,along));
	ALPHA = density * radial * radial * radial;
}
