shader_type spatial;
render_mode cull_back;
// Globo ocular: esclera com vasos, íris raiada, pupila e o reflexo úmido da córnea.
uniform vec4 iris_l : source_color = vec4(.22, .12, .06, 1.);
uniform vec4 iris_r : source_color = vec4(.22, .12, .06, 1.);
uniform vec4 state; // cansaço, inchaço, clarão, lado machucado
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
	float hurt = state.y * step(.01, state.w * s);
	vec3 white = vec3(.60, .57, .54) * (1. - .19 * smoothstep(.57, 1., r));
	float vessel = pow(abs(sin(a * 9. + 5. * sin(r * 7. + a * 3.))), 22.) * smoothstep(.55, 1.1, r);
	white = mix(white, vec3(.52, .17, .13), clamp(vessel * .5 + .28 * smoothstep(.7, 1.15, r), 0., 1.) * (.46 + .42 * state.x + .71 * hurt));
	vec3 pigment = s > 0. ? iris_l.rgb : iris_r.rgb;
	float ray = .78 + .22 * sin(a * 46. + 3. * sin(a * 17.)) * (.5 + .5 * h2(floor(vec2(a * 30., r * 9.))));
	vec3 iris = pigment * (.72 + 1.26 * smoothstep(.18, .38, r)) * ray;
	iris *= 1. - .8 * smoothstep(.40, .49, r);
	vec3 c = mix(iris, white, smoothstep(.455, .50, r));
	c = mix(vec3(.004), c, smoothstep(.19, .23, r + .016 * state.z));
	// Sombra da pálpebra de cima
	c *= 1. - .61 * smoothstep(-.017, .089, d.y);
	// A superfície curva da córnea devolve o painel do teto. O reflexo
	// se desloca com a vista e nunca é pintado sobre a pálpebra.
	vec3 axis = reflect(-VIEW, NORMAL);
	vec2 tilt = axis.xy - vec2(-.31, .40);
	float key = 1. - smoothstep(.045, .137, length(tilt * vec2(.92, 1.36)));
	// Reflexo menor da fileira de luzes à frente do atleta.
	float panel = 1. - smoothstep(.002, .010, length(d.zy - vec2(.022, .013)));
	float fill = 1. - smoothstep(.02, .073, length(axis.xy - vec2(.28, .29)));
	EMISSION = vec3(.89,.95,1.) * ((.68 * key + .25 * fill) * max(axis.z, .0) + .62 * panel);
	ALBEDO = c;
	ROUGHNESS = .19;
	SPECULAR = .6;
}
