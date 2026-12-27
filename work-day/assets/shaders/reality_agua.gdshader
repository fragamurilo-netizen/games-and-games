shader_type spatial;
// Água da piscina: ondas em várias escalas, refração da tela, absorção pelo caminho real da luz dentro
// d'água, fresnel, reflexo do que está na tela (jardim, muros, gente) e, fora dela, do céu.
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx, shadows_disabled;
global uniform float cv_night;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D fundo : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ceu : source_color = vec3(0.55, 0.74, 0.92);
uniform vec3 raso : source_color = vec3(0.16, 0.66, 0.74);
uniform vec3 luz_noite : source_color = vec3(0.05, 0.62, 0.86);
uniform float agito = 1.0;
uniform int passos : hint_range(0, 48) = 20;      // reflexo na tela: 0 desliga
uniform vec4 gente[8];          // x, z, força, fase de quem está na água
uniform int quantos = 0;
uniform float chuva = 0.0;
varying vec3 w;

vec2 onda(vec2 p, vec2 d, float k, float sp, float a) {
	float f = dot(p, d) * k + TIME * sp;
	return d * k * a * cos(f + 0.6 * sin(f * 0.5));
}

vec2 grad(vec2 p, float longe) {
	vec2 q = p + 0.22 * vec2(sin(p.y * 1.7 + TIME * 0.7), cos(p.x * 1.5 - TIME * 0.6));
	vec2 g = onda(q, normalize(vec2(1.0, 0.35)), 2.3, 1.1, 0.0085);
	g += onda(q, normalize(vec2(-0.4, 1.0)), 3.9, 1.7, 0.0050);
	g += onda(q, normalize(vec2(0.8, -0.7)), 7.3, 2.3, 0.0025);
	g += (onda(q, normalize(vec2(-0.9, -0.3)), 13.0, 3.3, 0.0013) + onda(q, normalize(vec2(0.2, 1.0)), 23.0, 4.4, 0.0006)) * longe;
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

float prof(vec2 uv, mat4 ip) {
	vec4 v = ip * vec4(uv * 2.0 - 1.0, textureLod(fundo, uv, 0.0).r, 1.0);
	return -v.z / v.w;
}

// Caminha pelo reflexo no espaço da câmera. rgb = cor achada, a = confiança.
vec4 espelho(vec3 o, vec3 d, mat4 pm, mat4 ip, float sorte) {
	float t = 0.12 + 0.10 * sorte;
	float antes = 0.0;
	for (int i = 0; i < passos; i++) {
		vec3 p = o + d * t;
		vec4 c = pm * vec4(p, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (c.w <= 0.05 || uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) {
			break;
		}
		float dz = -p.z - prof(uv, ip);
		if (dz > 0.0 && dz < 0.35 + (t - antes) * 1.6) {
			float a = antes;
			float b = t;
			for (int k = 0; k < 4; k++) {          // acerta o ponto de encontro
				float m = (a + b) * 0.5;
				vec3 q = o + d * m;
				vec4 cq = pm * vec4(q, 1.0);
				vec2 uq = cq.xy / cq.w * 0.5 + 0.5;
				if (-q.z > prof(uq, ip)) {
					b = m;
					uv = uq;
				} else {
					a = m;
				}
			}
			vec2 beira = smoothstep(vec2(0.0), vec2(0.10), uv) * smoothstep(vec2(0.0), vec2(0.06), 1.0 - uv);
			return vec4(min(textureLod(tela, uv, 0.0).rgb, vec3(6.0)), beira.x * beira.y);
		}
		antes = t;
		t = t * 1.28 + 0.06;
	}
	return vec4(0.0);
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float espuma;
	float dist = length(VERTEX);
	vec2 g = grad(w.xz, 1.0 - smoothstep(6.0, 16.0, dist)) + aneis(w.xz, espuma);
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
	// o fundo aparece deslocado pela onda, tanto mais quanto mais fundo
	float funda = clamp(prof(SCREEN_UV, INV_PROJECTION_MATRIX) + VERTEX.z, 0.0, 2.0);
	vec2 suv = clamp(SCREEN_UV + g * 0.16 * min(funda, 1.0) / max(1.0, -VERTEX.z * 0.25), vec2(0.001), vec2(0.999));
	float z = prof(suv, INV_PROJECTION_MATRIX);
	if (z < -VERTEX.z) {
		suv = SCREEN_UV;
		z = prof(suv, INV_PROJECTION_MATRIX);
	}
	vec3 baixo = textureLod(tela, suv, 0.0).rgb;
	float altura = max(0.0, (z + VERTEX.z) / -VERTEX.z * (CAMERA_POSITION_WORLD.y - w.y));      // quanto o fundo está abaixo do espelho d'água
	float seno = length(cross(NORMAL, VIEW)) * 0.752;
	float caminho = altura * (1.0 / sqrt(1.0 - seno * seno) + 1.1);       // o que se vê, já dobrado, mais a descida do sol
	vec3 trans = exp(-caminho * vec3(0.42, 0.052, 0.030));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
	vec3 corpo = baixo * trans + raso * (1.0 - trans.r) * mix(0.20, 0.012, cv_night) * clamp(dot(ceu, vec3(0.45)), 0.1, 1.0);
	corpo += luz_noite * cv_night * (1.0 - exp(-altura * 0.9)) * 0.13;
	ALBEDO = vec3(0.0);
	METALLIC = 0.0;
	SPECULAR = 0.36;
	// linha de espuma fina na borda e em volta de quem nada
	espuma = max(espuma, 0.30 * smoothstep(0.05, 0.0, altura));
	EMISSION = mix(corpo * (1.0 - fr), vec3(0.92, 0.97, 1.0) * mix(0.62, 0.10, cv_night), espuma * 0.7);
	ROUGHNESS = mix(0.045, 0.6, espuma);
	vec3 r = reflect(-VIEW, NORMAL);
	vec3 rw = (INV_VIEW_MATRIX * vec4(r, 0.0)).xyz;
	// muro e plantas fecham o horizonte do jardim: rente à água não chega céu
	float muro = 1.0 - smoothstep(0.10, 0.42, rw.y);
	vec4 refl = vec4(ceu * mix(0.20, 0.10, cv_night) * vec3(0.92, 1.0, 0.80), muro * 0.75);
	if (passos > 0) {
		vec4 s = espelho(VERTEX, r, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))));
		refl = vec4(mix(refl.rgb, s.rgb, s.a), max(refl.a * (1.0 - s.a), s.a));
	}
	RADIANCE = refl;
}
