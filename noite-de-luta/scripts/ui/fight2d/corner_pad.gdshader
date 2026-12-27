shader_type spatial;
render_mode diffuse_burley;
// Vinil granulado. A emenda e a fita passam ao redor da espuma,
// acompanhando a curvatura do poste ou do tubo da grade.
uniform vec4 dye : source_color;
uniform float bands = 3.;
uniform float length_ratio = 3.;
uniform bool rail = false;

float speckle(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * .1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void fragment() {
	vec2 v = UV * vec2(1., length_ratio);
	float pixel = max(.0001, length(fwidth(v)));
	float grain = (speckle(floor(v * 145.)) - .5) * (1. - smoothstep(.004,.019,pixel));
	float seam = abs(fract(UV.y * bands + .5) - .5);
	float line = abs(fract(UV.x * 4. + .02) - .5);
	float bevel = 1. - smoothstep(.0, .015 + pixel, line);
	float band = 1. - smoothstep(.018, .024 + pixel*.35, seam);
	float stitch = 1. - smoothstep(.001, .006 + pixel, abs(line - .036));
	float marks = stitch * step(.45, fract(v.y * 58.)) * (1.-smoothstep(.008, .024, pixel));
	float crease = sin(v.y * 48. + sin(v.x * 21.)) * sin(v.y*6.7 + sin(v.x*14.));
	vec3 base = max(dye.rgb,vec3(.012,.015,.021));
	vec3 vinyl = base * (.97 + .06 * crease + .2 * grain - .32 * bevel + .56 * marks);
	ALBEDO = mix(vinyl, vec3(.008,.01,.014), band*.70);
	ROUGHNESS = clamp(.53 + grain*.29 - band*.18 + crease*.047, .26, .81);
	SPECULAR = rail ? .47 : .36;
	NORMAL_MAP = vec3(.5 + grain*.055, .5 + .02 * crease - band * .054, 1.);
}
