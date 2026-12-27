shader_type canvas_item;
// Corpo do retrato: uma pessoa inteira fotografada, sem a cabeça. As medidas
// estão em alturas de cabeça a partir do queixo, a mesma régua do rosto.
uniform sampler2D body_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D bust_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D parts_map : filter_linear_mipmap, repeat_disable; // top, calção, pele
uniform sampler2D ink_map : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D print_map : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec4 view = vec4(-0.6, -0.8, 1.2, 1.2);   // canto e tamanho do quadro
uniform vec4 frame = vec4(448.0, 230.0, 270.0, 1.0); // queixo x, y, pixels por cabeça, espelho
uniform vec2 sheet = vec2(896.0, 1088.0);
uniform vec4 bust_box = vec4(0.0, 0.0, 1.0, 1.0); // em pixels da folha
uniform vec4 ink_box = vec4(0.0, 0.0, 1.0, 1.0);  // em alturas de cabeça
uniform bool has_ink = false;
uniform bool has_print = false;
uniform vec4 build = vec4(1.0, 1.0, 1.0, 1.0);    // pescoço, ombros, cintura, altura
uniform vec4 levels = vec4(0.5, 1.9, 0.4, 1.1);   // ombro, cós, meia largura do ombro, cotovelo
uniform vec2 drop = vec2(0.0);                    // caimento dos ombros e volume dos braços
uniform vec3 tint = vec3(0.7, 0.5, 0.4);
uniform vec3 pigment = vec3(0.7, 0.5, 0.4);
uniform vec3 garment = vec3(0.09);
uniform vec3 trim = vec3(0.7, 0.2, 0.2);
uniform vec3 thread = vec3(0.9);
uniform vec4 finish = vec4(0.0, 0.0, 0.0, 1.0);   // sardas, faixa do cós, listra, luz
uniform vec2 cloth_level = vec2(0.2);            // claridade média do top e do calção na foto
uniform vec4 jaw = vec4(0.0);                      // ângulo do maxilar (meia largura, altura), pescoço no topo da foto (centro, meia largura)
uniform float brim = 0.4;                         // meia largura do corpo onde a pele espelhada começa
uniform float rise = 0.0;                         // quanto o corpo sobe para o trapézio ficar na altura real
uniform vec4 shadow = vec4(0.0, 0.05, 0.24, 0.13); // sombra do queixo: centro e raio

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 repaint(vec3 c, vec3 source, vec3 goal) {
	source = clamp(source, 0.02, 0.96);
	vec3 k = clamp(log(clamp(goal, 0.02, 0.96)) / log(source), 0.62, 1.55);
	return clamp(pow(clamp(c, 0.002, 1.0), k) * goal / pow(source, k), 0.0, 1.0);
}

float bell(float x, float r) {
	float q = x / r;
	return exp(-q * q);
}

// Revelação: exposição, contraste e cor de uma foto oficial de pesagem. Os
// valores foram ajustados contra as fotos de referência.
vec3 develop(vec3 c) {
	c = pow(clamp(c, 0.0, 1.0), vec3(0.89));
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.54);
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	return clamp(mix(vec3(y), c, 1.05), 0.0, 1.0);
}

void fragment() {
	vec2 p = view.xy + UV * view.zw;
	vec2 at = p;
	// Deformações suaves, só para um mesmo corpo não se repetir igual.
	at.y = at.y / build.w + rise;
	float ax = abs(at.x);
	float neck = (1.0 - smoothstep(0.02, 0.17, at.y)) * (1.0 - smoothstep(0.24, 0.50, ax));
	float upper = bell(at.y - levels.x - 0.25, 0.62) * smoothstep(0.12, 0.5, ax);
	float middle = bell(at.y - mix(levels.x, levels.y, 0.82), 0.60);
	at.y -= drop.x * smoothstep(0.16, levels.z, ax) * (1.0 - smoothstep(levels.x + 0.5, levels.x + 1.1, at.y));
	// O braço engrossa em volta do próprio eixo, por fora do peito.
	at.x -= sign(at.x) * drop.y * smoothstep(levels.z * 0.92, levels.z * 1.35, ax) * bell(at.y - mix(levels.x, levels.w, 0.55), 0.5);
	at.x /= mix(1.0, build.x, neck) * mix(1.0, build.y, upper) * mix(1.0, build.z, middle);
	float hide = 1.0;
	if (jaw.x > 0.0) {
		// A foto termina logo acima do queixo. Daí para cima o pescoço continua,
		// da largura real, e fecha atrás do maxilar sem quina ao lado do rosto.
		float shut = mix(min(build.x, jaw.x * 0.97 / max(0.05, jaw.w)), build.x, smoothstep(jaw.y, jaw.y * 0.25, p.y));
		at.x = mix(p.x / min(build.x, shut) + jaw.z, at.x, smoothstep(0.02, 0.17, p.y));
		// Corpo sem pescoço na foto: a pele do colo, espelhada, completa o que falta.
		float filled = rise < 0.0 ? 1.0 - smoothstep(0.02, 0.05, at.y) : 0.0;
		at.y = rise < 0.0 ? 0.045 + abs(at.y - 0.045) * (at.y < 0.045 ? 0.75 : 1.0) : max(at.y, -0.012);
		hide = smoothstep(jaw.y - 0.03, jaw.y + 0.02, p.y);
		// Ao lado do pescoço só pode haver resto de cabelo ou de orelha da foto.
		// O limite abre na curva do trapézio, sem degrau nos corpos muito largos.
		float t = max(0.0, p.y + 0.01);
		float room = jaw.w * 1.03 + 1.3 * t + 13.0 * t * t;
		// Na parte espelhada o trapézio desce do pescoço até a largura do próprio corpo.
		float line = max(0.02, (0.045 - rise) * build.w);
		room = rise < 0.0 && p.y < line ? min(room, mix(jaw.w * 1.03, max(brim, jaw.w * 1.03), pow(clamp(t / line, 0.0, 1.0), 1.7))) : room;
		hide *= 1.0 - smoothstep(room, room + 0.012 + (rise < 0.0 ? 0.02 : 0.10) * t, abs(at.x - jaw.z)) * max(filled, 1.0 - smoothstep(0.20, 0.26, p.y)) * max(filled, 1.0 - smoothstep(0.55, 0.75, abs(at.x - jaw.z)));
	}
	vec2 px = frame.xy + vec2(at.x * frame.w, at.y) * frame.z;
	vec2 uv = px / sheet;
	vec4 c = texture(body_map, uv);
	vec2 q = (px - bust_box.xy) / bust_box.zw;
	if (all(greaterThan(q, vec2(0.0))) && all(lessThan(q, vec2(1.0)))) {
		vec2 edge = smoothstep(vec2(0.0), vec2(0.05, 0.02), q) * smoothstep(vec2(0.0), vec2(0.05, 0.12), 1.0 - q);
		c = mix(c, texture(bust_map, q), edge.x * edge.y);
	}
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		c.a = 0.0;
	}
	vec3 parts = texture(parts_map, uv).rgb;
	float cloth = clamp(parts.r + parts.g, 0.0, 1.0);
	float y = luma(c.rgb);
	vec3 skin = repaint(c.rgb, tint, pigment);
	// O corpo e o rosto são de pessoas diferentes: aproximar o matiz.
	// Sombra puxa para o tom do atleta, luz abre para um branco morno.
	float sy = luma(skin);
	float py = max(0.02, luma(pigment));
	// Luz de estúdio macia: a foto do banco tem sombra e brilho duros demais.
	float soft = py * pow(max(sy, 0.004) / py, 1.02);
	// Osso e suor não chegam a branco: brilho forte ali parece plástico.
	float peak = py * 1.18;
	soft = soft > peak ? peak + (soft - peak) * 0.60 : soft;
	skin *= soft / max(0.004, sy);
	sy = soft;
	vec3 ramp = sy < py ? pigment * sy / py : mix(pigment, vec3(1.0, 0.955, 0.915), (sy - py) / max(0.02, 0.96 - py));
	skin = mix(skin, ramp, 0.78);
	if (has_ink) {
		// A folha de tatuagens segue o corpo antes do espelho: letra não inverte.
		vec2 k = (vec2(at.x * frame.w, at.y) - ink_box.xy) / ink_box.zw;
		if (all(greaterThan(k, vec2(0.0))) && all(lessThan(k, vec2(1.0)))) {
			vec3 ink = texture(ink_map, k).rgb;
			skin *= mix(vec3(1.0), ink, parts.b);
		}
	}
	// O tecido guarda dobras e brilho da foto e recebe a cor do uniforme.
	// O preto da foto quase não tem dobra: somar uma base evita virar cetim.
	float level = mix(cloth_level.x, cloth_level.y, step(parts.r, parts.g));
	float fold = clamp((y + 0.11) / (level + 0.11), 0.36, 1.62);
	vec3 dye = garment * (0.46 + 0.50 * fold) + vec3(0.020 * fold);
	float below = at.y - levels.y;
	float trunks = smoothstep(0.3, 0.7, parts.g) * step(-0.12, below);
	if (trunks > 0.0) {
		if (has_print) {
			vec4 art = texture(print_map, vec2(at.x * 0.8 + 0.5, below * 0.8));
			dye = mix(dye, thread * (0.4 + 0.5 * fold), art.r * 0.75 * trunks);
		}
		// A faixa acompanha a borda de cima do calção, reta ou caída na barriga.
		float above = texture(parts_map, uv - vec2(0.0, 0.088 * frame.z / sheet.y)).g;
		float band = (1.0 - smoothstep(0.35, 0.65, above)) * step(below, 0.42) * finish.y * trunks;
		dye = mix(dye, trim * (0.46 + 0.50 * fold), band);
	}
	vec3 color = mix(skin, clamp(dye, 0.0, 1.0), cloth);
	// Queixo e maxilar fazem sombra no pescoço.
	vec2 d = (p - shadow.xy) / shadow.zw;
	color *= 1.0 - 0.34 * exp(-dot(d, d));
	if (jaw.x > 0.0) {
		// Por baixo do maxilar a luz de cima não chega.
		color *= mix(vec3(0.60, 0.54, 0.52), vec3(1.0), smoothstep(jaw.y * 0.55, 0.085, p.y - 0.10 * abs(p.x)));
	}
	color *= finish.w;
	// A mesma queda de luz do rosto (rosto.gdshader).
	color *= 1.0 - 0.15 * smoothstep(-0.10, 0.26, p.x) + 0.03 * smoothstep(0.02, -0.24, p.x);
	COLOR = vec4(mix(develop(color), color, 0.6 * cloth), c.a * hide);
}
