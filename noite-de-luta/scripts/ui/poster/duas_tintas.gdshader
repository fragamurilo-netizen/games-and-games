shader_type canvas_item;
// Foto do próprio jogo impressa em duas tintas: o preto e o vermelho da fita da luva, sobre papel.
// Tudo que não é vermelho de verdade (luva, sangue, poste, calção) vira preto e branco.
// A borda rasgada é a do papel colado na parede: fibra branca e dente irregular, sempre no mesmo lugar.

uniform vec2 extent = vec2(1000.0, 1000.0);
uniform vec3 paper : source_color = vec3(0.97, 0.96, 0.935);
uniform vec3 red_ink : source_color = vec3(0.87, 0.055, 0.04);
uniform float contrast = 1.34;
uniform float middle = 0.40;
uniform float lift = -0.05;
uniform float grain = 0.042;
// Quanto cada lado é rasgado, em px: esquerda, cima, direita, baixo. Zero = corte reto.
uniform vec4 torn = vec4(0.0);
// Quanto da foto já foi colada, da esquerda para a direita.
uniform float reveal = 1.0;
// Faixa do alto que escurece para a marca e os botões ficarem legíveis, em px.
uniform float roof = 0.0;
// 0 = a foto inteira; 1 = preta (pausa e folhas por cima).
uniform float shade = 0.0;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash1(i), hash1(i + 1.0), f);
}

// Recorte (0 a 1) e largura da fibra ao longo da borda.
vec2 rip(float t, float salt) {
	float edge = noise1(t * 0.011 + salt) * 0.56 + noise1(t * 0.052 + salt * 3.1) * 0.28 + noise1(t * 0.24 + salt * 7.7) * 0.16;
	float fiber = 1.2 + 5.2 * noise1(t * 0.085 + salt * 5.3) * noise1(t * 0.41 + salt);
	return vec2(edge, fiber);
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float l = dot(c, vec3(0.45, 0.42, 0.13));
	l = clamp((l - middle) * contrast + middle + lift, 0.0, 1.0);
	float high = max(c.r, max(c.g, c.b));
	float low = min(c.r, min(c.g, c.b));
	float sat = (high - low) / max(high, 0.001);
	// Matiz em volta do vermelho puro. A pele fica sempre mais para o laranja e sai em preto e branco.
	float hue = (c.g - c.b) / max(high - low, 0.001);
	float red = step(c.g, c.r) * step(c.b, c.r) * smoothstep(0.27, 0.13, abs(hue)) * smoothstep(0.40, 0.56, sat) * smoothstep(0.10, 0.26, high);
	vec3 print = paper * l;
	vec3 tinted = red_ink * clamp(0.20 + 1.02 * c.r, 0.0, 1.0);
	tinted = mix(tinted, paper, smoothstep(0.55, 0.95, low) * 0.5);
	print = mix(print, tinted, red);
	float dust = hash2(floor(FRAGCOORD.xy * 0.5)) - 0.5;
	print += dust * grain * (0.45 + 0.55 * (1.0 - l));
	print *= 1.0 - shade;
	print *= mix(0.16, 1.0, smoothstep(0.0, max(roof, 0.001), place.y + step(roof, 0.5) * 1000.0));

	vec2 at = place;
	float cover = 1.0;
	float paper_core = 0.0;
	if (torn.x > 0.0) {
		vec2 r = rip(at.y, 3.0);
		float d = at.x - r.x * torn.x;
		cover *= clamp(d, 0.0, 1.0);
		paper_core = max(paper_core, 1.0 - clamp(d - r.y, 0.0, 1.0));
	}
	if (torn.y > 0.0) {
		vec2 r = rip(at.x, 11.0);
		float d = at.y - r.x * torn.y;
		cover *= clamp(d, 0.0, 1.0);
		paper_core = max(paper_core, 1.0 - clamp(d - r.y, 0.0, 1.0));
	}
	if (torn.z > 0.0) {
		vec2 r = rip(at.y, 23.0);
		float d = extent.x - at.x - r.x * torn.z;
		cover *= clamp(d, 0.0, 1.0);
		paper_core = max(paper_core, 1.0 - clamp(d - r.y, 0.0, 1.0));
	}
	if (torn.w > 0.0) {
		vec2 r = rip(at.x, 41.0);
		float d = extent.y - at.y - r.x * torn.w;
		cover *= clamp(d, 0.0, 1.0);
		paper_core = max(paper_core, 1.0 - clamp(d - r.y, 0.0, 1.0));
	}
	print = mix(print, paper * (0.80 + 0.14 * hash2(floor(at * 0.7))) * (1.0 - shade), paper_core);
	cover *= step(at.x, reveal * extent.x);
	COLOR = vec4(print, cover);
}
