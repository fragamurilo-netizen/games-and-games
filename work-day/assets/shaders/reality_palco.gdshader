shader_type spatial;
// Painéis de LED da cabine. Motivos desenhados em metros no espaço da tela,
// batida acumulada na mesma linha temporal da pista e das cabeças móveis.
uniform vec3 cores[4] : source_color;
uniform float batida = 0.0;
uniform float ligada = 0.0;
uniform int estilo = 0;
uniform float ato = 0.0;
float contorno(float f) {
	float aa = min(0.095, fwidth(f));
	return (1.0 - smoothstep(0.012, 0.031 + aa, abs(f))) + 0.24 * exp(-11.0*abs(f));
}
float repete(float f, float passo) {
	return mod(f+passo*0.5, passo) - passo*0.5;
}
void fragment() {
	vec2 p = (UV - 0.5)*vec2(7.5,2.32);
	float b = batida * (0.72 + ato * 0.15);
	float r = length(p);
	float a = atan(p.y, p.x+0.0001);
	float d;
	float grad;
	// Verão, piscina, fantasia, gala, eletrônica, brasileira, retrô, festival, luau e futurista.
	if (estilo == 0) {
		d = min(abs(r - 0.89), abs(repete(a * 1.8 - 0.1*b, 0.3*PI)) + max(0.0, 1.1-r));
		grad = p.y;
	} else if (estilo == 1) {
		float onda = p.y + 0.26*sin(2.5*p.x+b*0.75) + 0.14*sin(4.2*p.x-b*0.81);
		d = repete(onda,0.29);
		grad = onda;
	} else if (estilo == 2) {
		d = repete(r - 0.20*sin(a*8.0-b*0.47) - 0.06*b,0.38);
		grad = cos(a*6.0+0.25*b);
	} else if (estilo == 3) {
		vec2 q = vec2(repete(p.x,1.48), p.y);
		float arco = length(vec2(q.x, min(0.0, q.y+0.26)));
		d = min(abs(arco-0.61),abs(arco-0.48));
		grad = sin(p.x*2.13+0.2*b);
	} else if (estilo == 4) {
		float tunel = abs(p.x)*0.58+abs(p.y);
		d = repete(tunel-b*0.14,0.51);
		grad = tunel;
	} else if (estilo == 5) {
		d = repete(p.y + 0.34*cos(p.x*3.14+b*0.38),0.19);
		grad = cos(p.x*2.0+b*0.41);
	} else if (estilo == 6) {
		d = repete(max(abs(p.x)*0.6-p.y*0.5,p.y)+0.12*b,0.41);
		grad = p.y;
	} else if (estilo == 7) {
		float coluna = floor(abs(p.x)*7.0);
		float altura = 0.71 + 0.21*sin(1.24*b+coluna*1.45) + 0.23*cos(0.9*b-coluna*0.18);
		d = max(abs(repete(p.x-0.071,1.0/7.0)),abs(p.y)-altura);
		grad = coluna*0.18;
	} else if (estilo == 8) {
		float lua = length(p+vec2(0.0,0.16));
		d = min(abs(lua-0.69), abs(repete(p.y+0.042*sin(5.0*p.x-b*0.7),0.15))+max(0.0,0.35-p.y));
		grad = lua;
	} else {
		d = repete(max(abs(p.y),abs(p.x)*0.55+0.5*abs(p.y))-0.12*b,0.42);
		grad = r+cos(a*4.0);
	}
	float faixa = 0.5+0.5*cos(grad*3.0-b*0.45);
	vec3 cor = mix(cores[0],cores[1],faixa);
	cor = mix(cor,cores[2],0.5+0.5*cos(2.7*p.x+b*0.21));
	float junta = smoothstep(0.985,1.0,abs(fract(UV.x*9.0)-0.5)*2.0);
	ALBEDO = vec3(0.013,0.014,0.022);
	ROUGHNESS = 0.32;
	EMISSION = (cor*0.12 + mix(cor,cores[3],0.13)*contorno(d)*1.55)
		* (1.0-junta*0.74) * ligada * (0.72 + 0.13*ato + 0.15*cos(b*PI));
}
