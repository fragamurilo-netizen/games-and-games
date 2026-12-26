shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Vela: pano com barriga para o lado do vento de baixo, que treme quando perde o vento. UV: x da frente para trás, y para cima.
uniform float barriga = 0.2;       // metros, com sinal
uniform float bate = 0.0;          // 0 cheia, 1 panejando
uniform vec3 cor : source_color = vec3(0.95);
uniform vec3 cor2 : source_color = vec3(0.1, 0.3, 0.7);
uniform sampler2D bandeira : source_color, filter_linear_mipmap;
uniform float filme = 0.0;         // 1 = vela de windsurf, com janela transparente
uniform vec4 quadro = vec4(0.18, 0.50, 0.62, 0.62);   // onde fica a bandeira
varying vec2 u;
void vertex() {
	u = UV;
	float prof = sin(PI * pow(UV.x, 0.72)) * (1.0 - 0.45 * UV.y) * smoothstep(-0.05, 0.12, UV.y);
	float onda = sin(UV.x * 13.0 - TIME * 17.0 + UV.y * 4.0) * UV.x * 0.16 + sin(UV.x * 23.0 - TIME * 29.0) * UV.x * 0.05;
	float leve = sin(UV.x * 9.0 - TIME * 11.0 + UV.y * 7.0) * pow(UV.x, 4.0) * 0.02;
	VERTEX.x += barriga * prof * (1.0 - 0.7 * bate) + onda * bate + leve;
	float dx = barriga * cos(PI * pow(UV.x, 0.72)) * 1.6;
	NORMAL = normalize(vec3(1.0, 0.0, dx));
}
void fragment() {
	vec3 c = cor;
	float a = 1.0;
	float w = fwidth(u.y);
	// talas e emendas dos painéis
	float s = abs(fract(u.y * 6.0 + u.x * 0.35) - 0.5);
	float linha = 1.0 - smoothstep(0.010, 0.010 + w * 6.0 + 0.004, s);
	if (filme > 0.5) {
		float faixa = smoothstep(0.62, 0.64, u.y + u.x * 0.25);
		float pe = 1.0 - smoothstep(0.10, 0.12, u.y - u.x * 0.05);
		float opaco = max(max(faixa, pe), 1.0 - smoothstep(0.10, 0.12, u.x));
		c = mix(vec3(0.62, 0.74, 0.80), mix(cor, cor2, step(0.78, u.y + u.x * 0.25)), opaco);
		a = mix(0.42, 1.0, opaco);
		linha *= 0.9;
	} else {
		c = mix(c, cor2, step(0.90, u.y) + (1.0 - step(0.035, u.y)));
		linha *= 0.35;
	}
	c = mix(c, c * 0.35, linha);
	a = max(a, linha);
	vec2 f = (u - quadro.xy) / (quadro.zw - quadro.xy);
	if (abs(quadro.w - quadro.y) > 0.001 && f.x > 0.0 && f.x < 1.0 && f.y > 0.0 && f.y < 1.0) {
		c = texture(bandeira, vec2(FRONT_FACING ? f.x : 1.0 - f.x, 1.0 - f.y)).rgb;
		a = 1.0;
	}
	ALBEDO = c;
	ALPHA = a;
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
	BACKLIGHT = c * 0.55;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
