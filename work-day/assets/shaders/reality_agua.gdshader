shader_type spatial;
// Água da piscina: ondas em várias escalas, refração da tela, absorção pela profundidade,
// fresnel com a cor do céu, faixa molhada na borda e brilho das luzes subaquáticas à noite.
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx, shadows_disabled;
global uniform float cv_night;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D fundo : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ceu : source_color = vec3(0.55, 0.74, 0.92);
uniform vec3 raso : source_color = vec3(0.28, 0.78, 0.80);
uniform vec3 luz_noite : source_color = vec3(0.05, 0.62, 0.86);
uniform float agito = 1.0;
uniform vec4 gente[8];          // x, z, força, fase de quem está na água
uniform int quantos = 0;
uniform float chuva = 0.0;
varying vec3 w;

vec2 onda(vec2 p, vec2 d, float k, float sp, float a) {
	float f = dot(p, d) * k + TIME * sp;
	return d * k * a * cos(f + 0.6 * sin(f * 0.5));
}

vec2 grad(vec2 p) {
	vec2 q = p + 0.22 * vec2(sin(p.y * 1.7 + TIME * 0.7), cos(p.x * 1.5 - TIME * 0.6));
	vec2 g = onda(q, normalize(vec2(1.0, 0.35)), 2.3, 1.1, 0.0085);
	g += onda(q, normalize(vec2(-0.4, 1.0)), 3.9, 1.7, 0.0050);
	g += onda(q, normalize(vec2(0.8, -0.7)), 7.3, 2.3, 0.0025);
	g += onda(q, normalize(vec2(-0.9, -0.3)), 13.0, 3.3, 0.0013);
	g += onda(q, normalize(vec2(0.2, 1.0)), 23.0, 4.4, 0.0006);
	return g * agito;
}

// Anéis que saem de cada pessoa e a espuma perto do corpo de quem bate perna.
vec2 aneis(vec2 p, out float espuma) {
	vec2 g = vec2(0.0);
	espuma = 0.0;
	for (int i = 0; i < quantos; i++) {
		vec2 d = p - gente[i].xy;
		float r = length(d) + 0.001;
		float f = gente[i].z;
		g += d / r * cos(r * 19.0 - TIME * 8.5 + gente[i].w) * exp(-r * 1.25) * 0.11 * f * smoothstep(0.08, 0.4, r);
		float n = sin(p.x * 41.0 + TIME * 5.0 + sin(p.y * 33.0)) * sin(p.y * 47.0 - TIME * 6.0 + sin(p.x * 29.0));
		espuma += f * smoothstep(0.95, 0.25, r) * smoothstep(0.15, 0.75, n + 0.55 * f * (1.0 - r));
	}
	espuma = clamp(espuma, 0.0, 1.0);
	return g;
}

// Luz do sol dobrada pelas ondas, desenhando a rede clara no fundo.
float rede(vec2 p) {
	float t = TIME * 0.8;
	float a = sin(p.x * 3.1 + sin(p.y * 2.3 + t) * 1.3 + t) + sin(p.y * 2.9 + sin(p.x * 2.1 - t * 0.8) * 1.4 - t * 0.7);
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 1.37;
	float b = sin(q.x * 3.3 + sin(q.y * 2.6 - t * 1.1) * 1.2 - t) + sin(q.y * 3.0 + sin(q.x * 2.4 + t) * 1.3 + t * 0.6);
	return pow(clamp(1.0 - abs(a) * 0.55, 0.0, 1.0), 5.0) + 0.8 * pow(clamp(1.0 - abs(b) * 0.6, 0.0, 1.0), 5.0);
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float espuma;
	vec2 g = grad(w.xz) + aneis(w.xz, espuma);
	if (chuva > 0.02) {
		// cada pingo abre um anel na própria casa da grade, em tempos diferentes
		for (int k = 0; k < 2; k++) {
			vec2 q = w.xz * (3.2 + 1.9 * float(k)) + float(k) * 7.3;
			vec2 id = floor(q);
			float s = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5);
			float t = fract(TIME * 1.35 + s);
			vec2 d = fract(q) - 0.5 - 0.22 * vec2(sin(s * 40.0), cos(s * 57.0));
			float r = length(d);
			g += d / max(r, 0.01) * sin((r - t * 0.5) * 60.0) * exp(-pow((r - t * 0.5) * 11.0, 2.0)) * (1.0 - t) * 0.30 * step(1.0 - chuva * 0.9, fract(s * 7.7));
		}
	}
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec2 suv = SCREEN_UV + g * 0.10 / max(1.0, -VERTEX.z * 0.25);
	float d = textureLod(fundo, suv, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, d, 1.0);
	float esp = (-v.z / v.w) - (-VERTEX.z);
	if (esp < 0.0) {
		suv = SCREEN_UV;
		d = textureLod(fundo, suv, 0.0).r;
		v = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, d, 1.0);
		esp = max(0.0, (-v.z / v.w) - (-VERTEX.z));
	}
	vec3 baixo = textureLod(tela, suv, 0.0).rgb;
	vec3 chao = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	baixo *= 1.0 + rede(chao.xz * 1.5 + g * 2.0) * mix(1.25, 0.55, cv_night) * smoothstep(0.03, 0.35, esp) * exp(-esp * 0.28);
	vec3 trans = exp(-esp * vec3(0.50, 0.075, 0.05));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
	vec3 corpo = baixo * trans + raso * (1.0 - trans.r) * mix(0.16, 0.012, cv_night);
	corpo += luz_noite * cv_night * (1.0 - exp(-esp * 0.7)) * 0.30;
	ALBEDO = vec3(0.0);
	METALLIC = 0.0;
	ROUGHNESS = 0.045;
	SPECULAR = 0.55;
	// linha de espuma fina na borda e em volta de quem nada
	espuma = max(espuma, 0.35 * smoothstep(0.05, 0.0, esp));
	EMISSION = mix(corpo * (1.0 - fr) + ceu * fr * 0.55, vec3(0.92, 0.97, 1.0) * mix(0.62, 0.10, cv_night), espuma * 0.7);
	ROUGHNESS = mix(0.045, 0.6, espuma);
}
