shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
// Nível da bebida calculado a partir da gravidade em espaço local.
// O vidro e a bebida são superfícies independentes do mesmo copo.
instance uniform float bebido : hint_range(0.0,1.0) = 0.0;
uniform vec3 cor : source_color;
uniform float fundo;
uniform float linha;
uniform float topo;
uniform float raio;
uniform bool gelo = false;
uniform bool taca = false;
varying float superficie;

void vertex() {
	vec3 v = VERTEX;
	vec3 gravidade = vec3(MODEL_MATRIX[0].y,MODEL_MATRIX[1].y,MODEL_MATRIX[2].y);
	vec2 inclinacao = gravidade.xz/max(gravidade.y,0.38);
	float plano = min(topo-raio*length(inclinacao),mix(linha,fundo+0.014,bebido));
	float nivel = plano-dot(inclinacao,v.xz);
	float onda = sin(TIME*5.2 + v.x*71.0 + v.z*44.0) * 0.0007;
	float h = clamp(nivel+onda,fundo+0.003,topo);
	superficie = smoothstep(linha-0.004,linha,v.y);
	if (gelo) {
		v.y += h-linha;
		v.y = max(fundo+0.002,v.y);
	} else {
		float t = clamp((v.y-fundo)/(linha-fundo),0.0,1.0);
		float antes = v.y;
		v.y = mix(fundo,h,t);
		if (taca) {
			float r1 = smoothstep(fundo,linha,antes);
			float r2 = smoothstep(fundo,linha,v.y);
			v.xz *= clamp((0.50+r2)/(0.50+r1),0.55,1.0);
		} else {
			v.xz *= 1.0+min(v.y-antes,0.0)*1.60;
		}
		NORMAL = normalize(mix(NORMAL,normalize(gravidade),superficie));
	}
	VERTEX = v;
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float edge = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	ALBEDO = cor*(0.75+0.25*superficie)+edge*0.12;
	ROUGHNESS = gelo ? 0.18 : 0.085;
	SPECULAR = 0.8;
	ALPHA = gelo ? 0.58 : 0.88;
}
