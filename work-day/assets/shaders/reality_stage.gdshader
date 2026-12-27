shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 ink : source_color;
uniform vec3 accent : source_color;
uniform float clock = 0.0;

// Curvas concêntricas num ciclorama de LED. O relógio pertence à direção de cena.
float hash(vec2 p) { return fract(52.982 * fract(dot(p,vec2(0.06711,0.00584)))); }
void fragment() {
	vec2 p = (UV - vec2(.5,.56)) * vec2(4.3,1.);
	float h = length(p * vec2(.58,1.65) + vec2(.11,.15));
	float a = atan(p.y+.05,p.x+.17);
	float w = h + .025 * sin(a*3.+clock*.75) + .012*cos(a*8.-clock);
	float d = abs(fract(w*4. - clock*.12) - .5);
	vec3 color = mix(vec3(.002,.003,.014), ink, .18+.22*pow(max(0.,cos(h*9.+clock*.6)),2.));
	color += accent * (.015+.36*exp(-d*23.)+1.8*exp(-d*185.)) * (.56+.44*sin(a*3.+clock));
	color += ink * (.05+.12*pow(max(cos(w*284.+clock*1.7),0.),4.));
	vec2 g = p * 23.;
	float v = hash(floor(g));
	float r = length(fract(g)-.5);
	float blink = pow(.5+.5*sin(clock*3.+v*90.),3.);
	color += mix(accent, vec3(1.), .4) * step(.86,v) * (2.3*exp(-r*21.)+.2*exp(-r*5.))*blink;
	ALBEDO = color;
}
