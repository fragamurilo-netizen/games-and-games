shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, fog_disabled;
#include "cor_saida.gdshaderinc"
// A área de espera atrás da cortina, quase no escuro: pano preto em dobras, piso de borracha preta que devolve as luzes
// pequenas do lugar, e as telas da mesa de produção. O UV vem nas medidas do cenário.

uniform int part = 0; // 0 cortina, 1 piso, 2 tampo da mesa, 3 tela
uniform int kind = 0; // o que a tela mostra: 0 câmeras, 1 onda do som, 2 roteiro, 3 placar
uniform vec3 tint : source_color, color_conversion_disabled = vec3(0.65, 0.12, 0.12);
// As luzes pequenas que o piso reflete: posição e tamanho, e a cor.
uniform vec4 glow_at[10];
uniform vec3 glow_ink[10];
uniform int glows = 0;
varying vec3 at;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
}

// Altura da dobra do pano ao longo da parede: gomos desiguais, mais fundos embaixo.
float fold(vec2 q) {
	float x = q.x + 0.5 * noise(vec2(q.x * 0.35, 1.7));
	float a = sin(x * 4.6 + 1.3 * noise(vec2(x * 0.7, 3.1)));
	float b = sin(x * 9.7 + 2.1 + q.y * 0.05);
	return (a * 0.72 + b * 0.28) * mix(0.75, 1.0, smoothstep(14.0, 0.0, q.y));
}

// Reflexo borrado de cada luz pequena num piso ou tampo virado para cima.
vec3 mirror(vec3 ray, float rough) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < glows; i++) {
		vec3 to = glow_at[i].xyz - at;
		float t = max(dot(to, ray), 0.0);
		float miss = length(to - ray * t) / (glow_at[i].w + rough * t * 0.34);
		sum += glow_ink[i] * exp(-miss * miss) * 2.4 / (1.0 + rough * t * 0.10);
	}
	return sum;
}

vec3 screen(vec2 q) {
	vec3 c = vec3(0.02, 0.025, 0.03);
	if (kind == 0) {
		vec2 g = q * vec2(4.0, 3.0);
		vec2 id = floor(g);
		vec2 f = fract(g);
		float lit = step(0.05, f.x) * step(f.x, 0.95) * step(0.07, f.y) * step(f.y, 0.93);
		float luck = hash(id + 3.0);
		vec3 mat = mix(vec3(0.10, 0.14, 0.24), vec3(0.50, 0.62, 0.78), smoothstep(0.62, 0.50, f.y + 0.25 * (luck - 0.5)) * 0.8);
		mat = mix(mat, vec3(0.62, 0.42, 0.30), smoothstep(0.13, 0.07, length(f - vec2(0.35 + 0.3 * luck, 0.48))));
		c = mix(c, mat * (0.55 + 0.5 * luck), lit);
		c = mix(c, vec3(0.9, 0.10, 0.08), (1.0 - lit) * step(abs(id.x - 1.0) + abs(id.y - 1.0), 0.5));
	} else if (kind == 1) {
		float band = floor(q.y * 5.0);
		float wave = noise(vec2(q.x * 46.0, band * 7.0)) * noise(vec2(q.x * 9.0, band * 3.0));
		float v = abs(fract(q.y * 5.0) - 0.5);
		c = mix(c, mix(vec3(0.20, 0.85, 0.55), vec3(0.95, 0.75, 0.20), step(0.62, wave * 1.5)), step(v, 0.06 + wave * 0.5));
		c += vec3(0.05, 0.07, 0.10);
	} else if (kind == 2) {
		float row = floor(q.y * 15.0);
		float on = step(hash(vec2(row, floor(q.x * 26.0))), 0.62) * step(0.28, fract(q.y * 15.0)) * step(q.x, 0.25 + 0.7 * hash(vec2(row, 2.0)));
		c = vec3(0.10, 0.34, 0.20) + vec3(0.35, 0.62, 0.42) * on;
	} else {
		c = mix(vec3(0.03, 0.035, 0.05), tint * 0.9, step(0.80, q.y) + step(q.y, 0.12));
		c += vec3(0.75, 0.78, 0.82) * step(abs(q.y - 0.56), 0.085) * step(abs(q.x - 0.5), 0.36) * step(0.30, hash(vec2(floor(q.x * 24.0), 5.0)));
		c += vec3(0.55, 0.57, 0.62) * step(abs(q.y - 0.34), 0.05) * step(abs(q.x - 0.5), 0.24) * step(0.35, hash(vec2(floor(q.x * 30.0), 9.0)));
	}
	return c;
}

void fragment() {
	vec3 color = vec3(0.02);
	float rough = 0.8;
	vec3 ray = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	if (part == 0) {
		float h = fold(UV);
		float slope = (fold(UV + vec2(0.03, 0.0)) - h) / 0.03;
		// O veludo só aparece na quina da dobra, com um sopro azulado da casa.
		float edge = smoothstep(-0.2, 1.0, h) * (0.55 + 0.45 * noise(UV * vec2(0.5, 0.2)));
		color = vec3(0.060, 0.062, 0.072) * (0.45 + 0.75 * edge);
		// Sobra da luz de serviço: sem ela a parede some e a equipe parece andar no vazio.
		EMISSION = (vec3(0.022, 0.024, 0.030) + vec3(0.120, 0.135, 0.170) * edge * edge) * smoothstep(24.0, 4.0, UV.y);
		NORMAL_MAP = vec3(0.5 - clamp(slope * 0.07, -0.42, 0.42), 0.5, 1.0);
		rough = 0.92;
		SPECULAR = 0.18;
	} else if (part == 1) {
		vec2 q = at.xz;
		float wear = noise(q * 0.45) * 0.55 + noise(q * 2.1) * 0.30 + noise(q * 8.0) * 0.15;
		// Borracha preta no caminho dele, e do lado direito o piso claro da arena, gasto.
		float path = smoothstep(-5.6, -6.1, q.y + 0.25 * noise(vec2(q.x * 0.5, 4.0)));
		color = mix(vec3(0.060, 0.062, 0.068), vec3(0.185, 0.175, 0.162), path) * (0.70 + 0.60 * wear);
		// Fita de marcação no meio, com as setas de quem conduz.
		float tape = smoothstep(0.085, 0.055, abs(q.y - 3.9)) * smoothstep(0.30, 0.46, wear + 0.14);
		color = mix(color, vec3(0.62, 0.60, 0.54), tape * 0.8);
		rough = mix(0.20, 0.50, wear) + 0.22 * path;
		SPECULAR = 0.5;
		float fresnel = 0.05 + 0.80 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.6);
		EMISSION = mirror(ray, rough) * fresnel * (1.0 - 0.7 * path) + color * 0.10;
	} else if (part == 2) {
		float wear = noise(at.xz * 1.4);
		color = vec3(0.145, 0.143, 0.137) * (0.86 + 0.22 * wear);
		rough = 0.30 + 0.16 * wear;
		SPECULAR = 0.5;
		float fresnel = 0.06 + 0.74 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.6);
		EMISSION = mirror(ray, rough) * fresnel + vec3(0.012, 0.014, 0.018);
	} else {
		vec3 c = screen(UV);
		float away = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		color = vec3(0.01);
		rough = 0.35;
		EMISSION = c * mix(0.45, 1.0, away);
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	COR_SAIDA_LUZ
}
