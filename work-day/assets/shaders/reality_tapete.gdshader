shader_type spatial;
// Tapete de lã, desenho inspirado nas curvas dos calçadões.
// UV em metros para manter o passo dos fios, independentemente do corte.
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 borda : source_color;
uniform vec2 dimensoes;
uniform vec2 planta;
uniform sampler2D contato : hint_default_white,filter_linear_mipmap,repeat_disable;
varying vec2 xy;
void vertex() {
	xy = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz/planta;
}
float traco(float d, float largura, float filtro) {
	return 1.0-smoothstep(largura-filtro,largura+filtro,abs(d));
}
void fragment() {
	vec2 p = UV - 0.5*dimensoes;
	vec2 q = abs(p) - 0.5*dimensoes;
	float aa = max(0.001, length(fwidth(p))*0.44);
	float orla = max(q.x,q.y);
	float curva = p.y + 0.42*cos(p.x*2.0) + 0.12*sin(p.x*4.0);
	float trilha = abs(mod(curva+0.47,0.94)-0.47);
	float onda = traco(trilha,0.135,aa);
	float veio = traco(trilha-0.20,0.023,aa);
	float fita = traco(orla+0.13,0.016,aa) + traco(orla+0.214,0.006,aa);
	float rolo = 0.5+0.5*sin(UV.y*610.0)*cos(UV.x*540.0);
	float detalhe = 1.0-smoothstep(0.001,0.008,aa);
	float fio = mix(0.5,rolo,detalhe);
	vec3 base = mix(color_a,color_b,0.09+0.42*onda);
	base = mix(base,borda,clamp(fita+0.30*veio*smoothstep(0.22,0.4,-orla),0.0,1.0));
	float sombra = textureLod(contato,xy,2.5).r;
	ALBEDO = base*(0.76+0.18*fio)*mix(1.0,sombra,OUTPUT_IS_SRGB ? 0.36 : 0.08);
	AO = sombra;
	AO_LIGHT_AFFECT = 0.44;
	ROUGHNESS = 0.96;
	SPECULAR = 0.22;
	NORMAL_MAP = vec3(0.5+detalhe*0.12*sin(UV.x*540.0),0.5+detalhe*0.12*cos(UV.y*610.0),1.0);
}
