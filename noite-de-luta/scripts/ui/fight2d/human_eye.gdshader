shader_type spatial;
render_mode cull_back;
// Globo ocular: esclera com vasos, íris raiada, pupila e o reflexo úmido da córnea.
uniform vec4 iris_l : source_color = vec4(.22, .12, .06, 1.);
uniform vec4 iris_r : source_color = vec4(.22, .12, .06, 1.);
uniform vec4 state; // cansaço, inchaço, clarão, 0
varying vec3 tp;

void vertex() {
	tp = CUSTOM0.xyz;
}

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9173.13);
}

void fragment() {
	float s = tp.z > 0. ? 1. : -1.;
	vec3 d = tp - vec3(1.245, 7.283, .308 * s);
	float r = length(d.yz) / .1465;
	float a = atan(d.y, d.z);
	vec3 white = vec3(.68, .64, .60);
	float vessel = pow(abs(sin(a * 9. + 5. * sin(r * 7. + a * 3.))), 22.) * smoothstep(.55, 1.1, r);
	white = mix(white, vec3(.52, .17, .13), clamp(vessel * .5 + .28 * smoothstep(.7, 1.15, r), 0., 1.) * (.45 + .5 * state.x));
	vec3 pigment = s > 0. ? iris_l.rgb : iris_r.rgb;
	float ray = .72 + .28 * sin(a * 46. + 3. * sin(a * 17.)) * (.5 + .5 * h2(floor(vec2(a * 30., r * 9.))));
	vec3 iris = pigment * (.75 + 1.1 * smoothstep(.18, .42, r)) * ray;
	iris *= 1. - .8 * smoothstep(.40, .49, r);
	vec3 c = mix(iris, white, smoothstep(.455, .50, r));
	c = mix(vec3(.004), c, smoothstep(.17, .205, r));
	// Sombra da pálpebra de cima
	c *= .52 + .48 * smoothstep(.13, -.02, d.y);
	ALBEDO = c;
	ROUGHNESS = .06;
	SPECULAR = .6;
}
