// Fases espaciais em metros, frequência angular em rad/s. O deslocamento
// geométrico, a refração e os focos de luz usam a mesma escala de onda.
uniform vec4 sol_direto = vec4(0.0,0.85,0.52,0.92);

vec2 declive(vec2 p, vec2 k, float omega, float amp) {
	return k * (amp * cos(dot(p,k)+omega*TIME));
}

vec2 ondas(vec2 p) {
	vec2 q = p+0.083*vec2(sin(p.y*2.1+TIME*0.78),cos(p.x*1.9-TIME*0.71));
	vec2 g = declive(q,vec2(2.17,0.76),1.10,0.0085);
	g += declive(q,vec2(-1.45,3.62),1.70,0.0050);
	g += declive(q,vec2(5.20,-4.80),2.32,0.0028);
	g += declive(q,vec2(-9.71,-4.81),3.60,0.0013);
	g += declive(q,vec2(6.13,12.47),4.61,0.0008);
	return g;
}

// Concentração de luz quando os raios vizinhos convergem no fundo.
// Nomes com "o" na frente: `a` e `b` são cores em quem inclui este arquivo, e o Godot troca uma coisa pela outra.
// A crista de cada onda desloca a malha de luz vizinha.
float foco(vec2 p) {
	vec2 k = p+0.16*vec2(sin(3.7*p.y-1.61*TIME),cos(4.4*p.x+1.75*TIME));
	float oa = sin(dot(k,vec2(6.71,2.23))+1.92*TIME);
	float ob = sin(dot(k,vec2(-2.91,7.14))-2.23*TIME);
	float oc = sin(dot(k,vec2(5.13,-6.94))+2.54*TIME);
	float od = sin(dot(k,vec2(-8.13,-3.57))-2.69*TIME);
	float f = (1.0-0.51*oa-0.43*oc)*(1.0-0.53*ob-0.47*od)-0.08*(oa-ob)*(oa-ob);
	return 1.0/(0.19+3.7*abs(f));
}
