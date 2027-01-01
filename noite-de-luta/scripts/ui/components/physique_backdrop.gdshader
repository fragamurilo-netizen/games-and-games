shader_type canvas_item;
render_mode unshaded;

// Fundo infinito de estúdio. A faixa de luz encontra o piso sob a linha
// dos calcanhares do modelo de pesagem. O visor pode ter qualquer largura.
uniform float aspect = .62;
uniform bool full_length = true;

void fragment() {
	vec2 p = (UV - vec2(.5, .40)) * vec2(aspect, 1.);
	float c = exp(-5.6 * dot(p, p));
	vec3 light = mix(vec3(.034,.045,.065),vec3(.224,.273,.327),c);
	light += vec3(.025,.025,.023) * exp(-32. * pow(abs(p.x+p.y*.26-.11),2.));
	if (full_length) {
		float floor_light = smoothstep(.67,.975,UV.y);
		light += vec3(.102,.115,.139)*floor_light*exp(-9.*p.x*p.x);
		vec2 foot = (UV-vec2(.5,.973))*vec2(aspect,1.);
		float contact = exp(-dot(foot*vec2(8.,58.),foot*vec2(8.,58.)));
		float spill = exp(-dot(foot*vec2(4.,26.),foot*vec2(4.,26.)));
		light *= 1.-.63*contact-.23*spill;
	}
	// Grão fixo de baixa amplitude contra faixas na rampa escura.
	float grain = fract(52.982 * fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
	COLOR = vec4(light + (grain-.5)*.012,1.);
}
