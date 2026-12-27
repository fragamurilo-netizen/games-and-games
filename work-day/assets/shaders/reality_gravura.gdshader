shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Recorte em papel, sem luz da cena, relevo, UV ou texturas do corpo.
instance uniform float altura = 1.7;
instance uniform float lavagem = 0.0;
varying float h;

void vertex() {
	h = VERTEX.y / altura;
}

float bolhas(vec2 p, float radius) {
	vec2 tile = floor(p);
	float seed = fract(sin(dot(tile,vec2(44.2,11.5))) * 2301.9);
	vec2 q = fract(p)-vec2(0.25+0.50*seed,0.23+0.54*fract(seed*23.61));
	float r = radius * (0.39 + 0.61*fract(seed*4.38));
	return 1.0-smoothstep(r-0.06,r+0.04,length(q));
}

void fragment() {
	float fase = clamp(lavagem,0.0,1.0);
	float espuma = smoothstep(0.18,0.32,fase)*(1.0-smoothstep(0.82,0.95,fase));
	vec2 p = FRAGCOORD.xy / max(10.0, VIEWPORT_SIZE.y * 0.027);
	p.y -= fase * 4.0;
	p += vec2(sin(p.y * 1.15 + fase*3.0), cos(p.x * 0.92))*0.43;
	p = mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*p;
	float onda = h + 0.02*sin(p.x*0.86+fase*11.0) + 0.008*sin(p.x*2.41);
	float tinta = step(0.38,onda) + step(0.61,onda) + step(0.81,onda);
	vec3 papel = mix(vec3(0.014,0.026,0.083),vec3(0.015,0.20,0.29),tinta/3.0);
	float faixa = smoothstep(0.42,0.49,onda)*(1.0-smoothstep(0.76,0.88,onda));
	float grao = max(bolhas(p,0.32),bolhas(p*2.4+0.52,0.34));
	float soap = smoothstep(0.46,0.65,espuma*(grao*0.53 + faixa*0.74));
	ALBEDO = mix(papel, mix(vec3(0.22,0.86,0.82),vec3(0.90,1.0,0.97),grao), soap);
}
