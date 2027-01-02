shader_type canvas_item;
// Foto inteira de uma pessoa do banco (4.22). A foto já tem a luz, a pele e o
// cabelo certos: aqui só entra o que a carreira muda. UV é a posição na foto e
// COLOR.rg a posição na cabeça média, comum a todos.
uniform sampler2D photo : filter_linear_mipmap, repeat_disable;
uniform sampler2D parts : filter_linear, repeat_disable;        // pelos, roupa, pele
uniform sampler2D detail_mask : filter_linear, repeat_disable;  // globo, sobrancelha, lábio, couro
uniform sampler2D relief_mask : filter_linear, repeat_disable;  // normal xy, barba, orelha
uniform sampler2D age_map : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D ink_map : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float age_lod = 5.0;
uniform bool has_ink = false;
uniform sampler2D face_ink : hint_default_white, filter_linear_mipmap, repeat_disable; // rosto e cabeça, na cabeça média
uniform bool has_face_ink = false;
uniform vec4 ink_view = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 photo_tone = vec3(0.7, 0.5, 0.4);
uniform vec3 pigment = vec3(0.7, 0.5, 0.4);
uniform vec3 hair_from = vec3(0.1);
uniform vec4 dye = vec4(0.0);        // cor nova dos fios e quanto dela entra
uniform float gray = 0.0;
uniform vec4 marks = vec4(0.0);      // só o envelhecimento (w)
uniform vec4 scar_track = vec4(0.0);
uniform vec3 healing = vec3(0.0);
uniform vec3 garment = vec3(0.1);
uniform float cauli = 0.0;
uniform float seed = 0.0;
uniform float session = 0.0;
uniform float side = 512.0;
uniform bool has_second = false;
uniform float lend_mouth = 1.0;
uniform sampler2D second_map : filter_linear_mipmap, repeat_disable;  // de quem vêm olhos, nariz e boca
uniform sampler2D zones : filter_linear, repeat_disable;              // olhos, nariz, boca
varying vec2 atlas;
varying vec2 lent;
varying vec2 place;

void vertex() {
	atlas = COLOR.rg;
	lent = COLOR.ba;
	place = VERTEX / side;
	COLOR = vec4(1.0);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

#include "res://assets/portrait/studio/revelacao.gdshaderinc"

float spot(vec2 d, vec2 r) {
	vec2 q = d / r;
	return exp(-dot(q, q));
}

// Preto e branco ficam no lugar; o tom médio cai no pedido.
vec3 repaint(vec3 c, vec3 source, vec3 goal, float amount) {
	source = clamp(source, 0.02, 0.96);
	vec3 k = clamp(log(clamp(goal, 0.02, 0.96)) / log(source), 0.62, 1.55);
	vec3 painted = clamp(pow(clamp(c, 0.002, 1.0), k) * goal / pow(source, k), 0.0, 1.0);
	return mix(c, painted, amount);
}

void fragment() {
	vec4 px_color = texture(photo, UV);
	vec3 c = px_color.rgb;
	vec3 m = texture(parts, UV).rgb;
	float hair = m.r;
	float cloth = m.g * (1.0 - hair);
	float skin = clamp(m.b + 0.4, 0.0, 1.0) * (1.0 - hair) * (1.0 - cloth);
	float px = max(fwidth(atlas.x), fwidth(atlas.y));
	vec4 detail = texture(detail_mask, atlas);
	vec4 relief = texture(relief_mask, atlas);
	float globe = detail.r;
	float lip = detail.b;
	float dx = atlas.x - 0.501;
	float open_skin = skin * (1.0 - globe) * (1.0 - lip);
	vec3 field = textureLod(photo, UV, max(0.0, log2(float(textureSize(photo, 0).x) / 40.0))).rgb;
	// ---- traços de outra pessoa, na luz e no tom desta ----
	if (has_second) {
		vec3 z = texture(zones, atlas).rgb;
		float k = smoothstep(0.10, 0.60, max(z.r, max(z.g, z.b * lend_mouth))) * (1.0 - smoothstep(0.25, 0.75, hair) * step(atlas.y, 0.45));
		if (k > 0.002) {
			vec3 other = texture(second_map, lent).rgb;
			vec3 wide = textureLod(second_map, lent, max(0.0, log2(float(textureSize(second_map, 0).x) / 40.0))).rgb;
			c = mix(c, clamp(other * clamp(field / max(wide, vec3(0.012)), 0.45, 2.2), 0.0, 1.0), k);
		}
	}
	// ---- tempo ----
	if (marks.w > 0.01 && atlas.y < 0.86) {
		vec3 old = texture(age_map, atlas).rgb / max(textureLod(age_map, atlas, age_lod - 0.6).rgb, vec3(0.03));
		float keep = open_skin * (1.0 - 0.8 * detail.g) * (1.0 - smoothstep(0.74, 0.84, atlas.y)) * (1.0 - smoothstep(0.19, 0.24, abs(dx)));
		c *= mix(1.0, clamp(luma(old), 0.60, 1.30), marks.w * keep);
	}
	// ---- fios: tintura e branco ----
	if (hair > 0.01) {
		float y = luma(c);
		if (dye.a > 0.0) {
			vec3 tinted = repaint(c, hair_from, dye.rgb, 1.0);
			c = mix(c, mix(tinted, dye.rgb * (0.25 + 0.75 * luma(tinted) / max(0.02, luma(dye.rgb))), 0.5), hair * dye.a);
		}
		if (gray > 0.0) {
			// O branco começa na têmpora e no queixo e segue fio a fio.
			float zone = spot(vec2(abs(dx) - 0.25, atlas.y - 0.33), vec2(0.09, 0.15)) + 0.7 * spot(vec2(dx, atlas.y - 0.76), vec2(0.10, 0.07));
			float strand = grain_at(floor(atlas * vec2(430.0, 96.0)) + seed * 13.0);
			float reach = clamp(gray * (0.62 + 0.55 * zone), 0.0, 1.0);
			float white = smoothstep(1.0 - reach, 1.30 - reach, strand + 0.10);
			float lift = 0.24 + 1.10 * y;
			c = mix(c, vec3(lift) * vec3(1.0, 0.99, 0.97), hair * clamp(0.22 * reach + 0.66 * white * reach, 0.0, 0.85));
		}
	}
	// ---- pele: o tom do corpo do atleta é o da foto; a diferença é pequena ----
	c = repaint(c, photo_tone, pigment, skin * (1.0 - 0.9 * globe) * (1.0 - 0.3 * lip));
	// ---- tatuagem ----
	if (has_ink) {
		vec2 k = ink_view.xy + place * ink_view.zw;
		if (all(greaterThan(k, vec2(0.0))) && all(lessThan(k, vec2(1.0)))) {
			// O pescoço começa embaixo da mandíbula: a tinta dele não sobe no rosto.
			float under = smoothstep(-0.012, 0.004, atlas.y - 0.775 + dx * dx * (1.6 + 30.0 * dx * dx));
			c *= mix(vec3(1.0), texture(ink_map, k).rgb, skin * under);
		}
	}
	if (has_face_ink) {
		c *= mix(vec3(1.0), texture(face_ink, atlas).rgb, open_skin * (1.0 - 0.8 * detail.g));
	}
	// ---- cicatriz ----
	if (scar_track.w > 0.5) {
		vec2 center = vec2(0.501 + scar_track.y, 0.47 + scar_track.z);
		vec2 axis = normalize(vec2(1.0, 0.53));
		float half_len = 0.024;
		if (abs(scar_track.x) > 0.5) {
			center = vec2(0.501 + scar_track.x * 0.125, 0.338);
			axis = normalize(vec2(-scar_track.x * 0.42, 1.0));
			half_len = 0.030;
		}
		vec2 rel = atlas - center;
		float t = dot(rel, axis) / half_len;
		float d = dot(rel, vec2(-axis.y, axis.x)) + 0.0016 * t * t + 0.0006 * sin(t * 8.0 + seed * 6.0);
		float tip = 1.0 - smoothstep(0.5, 1.0, abs(t));
		float line = tip * (1.0 - smoothstep(0.0010, 0.0034, abs(d)));
		c = mix(c, field * vec3(1.10, 1.02, 1.0) + vec3(0.05), 0.62 * line);
		c *= 1.0 - 0.13 * tip * (1.0 - smoothstep(0.001, 0.0032, abs(d - 0.0040)));
	}
	// ---- orelha de luta: a concha enche e perde o desenho ----
	if (cauli > 0.0 && relief.a > 0.05) {
		float swell = 0.5 + 0.5 * sin(atlas.y * 150.0 + 2.2 * sin(atlas.x * 190.0) + seed * 9.0);
		vec3 lump = field * (0.90 + 0.18 * swell) * vec3(1.06, 0.95, 0.93);
		c = mix(c, mix(c, lump, 0.72), smoothstep(0.1, 0.8, relief.a) * cauli * skin);
	}
	// ---- recuperação clínica, a mesma marca do retrato montado ----
	if (healing.x > 0.0) {
		float age = clamp((healing.y - 1.0) * 0.5, 0.0, 1.0);
		float amount = 1.0 - age * 0.76;
		vec2 ep = vec2(dx - healing.z * 0.103, atlas.y - 0.385);
		vec2 center = ep - vec2(0.021 * healing.z, 0.032);
		vec2 spread = vec2(0.075, 0.038);
		if (healing.x == 1.0) {
			center = ep - vec2(0.024 * healing.z, -0.042);
			center.y += center.x * healing.z * 0.23;
			spread = vec2(0.056, 0.030);
		} else if (healing.x == 2.0) {
			center = vec2(dx - healing.z * 0.018, atlas.y - 0.474);
			spread = vec2(0.046, 0.063);
		}
		float puff = spot(center, spread);
		float peri = spot(center - vec2(0.0, 0.012 + 0.021 * age), spread * 1.43);
		float tissue = clamp(1.0 - globe - 0.85 * lip, 0.0, 1.0);
		float weight = tissue * amount * clamp(0.52 * puff + 0.64 * peri, 0.0, 1.0);
		vec3 bruise = mix(vec3(0.62, 0.32, 0.56), vec3(0.94, 0.81, 0.52), age);
		c *= mix(vec3(1.0), bruise, weight * 0.88);
		c += weight * vec3(0.084, 0.006, 0.013) * (1.0 - age);
		// O inchaço pega a luz de cima e faz sombra embaixo.
		c *= 1.0 - 0.16 * puff * tissue * amount * clamp(center.y / spread.y, -1.0, 1.0);
		if (healing.x == 1.0) {
			float seam = center.y + 0.003 + 0.0025 * sin(181.0 * center.x + seed);
			float stroke = spot(vec2(center.x, seam), vec2(0.032, max(0.0043, px * 0.59)));
			float edge = spot(vec2(center.x, seam + 0.006), vec2(0.035, 0.0031));
			c = mix(c, vec3(0.245, 0.031, 0.022), stroke * amount * tissue);
			c += vec3(0.19, 0.111, 0.09) * edge * amount * tissue;
		}
	}
	// ---- roupa ----
	if (cloth > 0.01) {
		float y = luma(c);
		c = mix(c, clamp(garment * (0.55 + 2.4 * y) + vec3(0.10 * y), 0.0, 1.0), cloth);
	}
	// ---- luz da tomada de imprensa ----
	if (session > 0.0) {
		float rim = clamp(1.0 - min(texture(photo, UV + vec2(0.022, 0.0)).a, texture(photo, UV - vec2(0.022, 0.0)).a), 0.0, 1.0);
		c = session_light(c, clamp(dx / 0.29, -1.2, 1.2), session, 0.30 * rim * (1.0 - 0.85 * hair));
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), px_color.a);
}
