// Sangue e dano da luta. Os caminhos foram calculados gota a gota sobre o molde
// (`tools/corpo3d/sangue/`): cada ponto do mapa guarda quanto o filete precisa ter andado
// para molhar ali. Um número por corte basta para abrir, escorrer, secar e voltar no replay.
uniform sampler2D blood_run : hint_default_white, filter_linear_mipmap, repeat_disable; // em pé: sobrancelha, maçã, nariz, boca
uniform sampler2D blood_lie : hint_default_white, filter_linear_mipmap, repeat_disable; // os mesmos cortes, de costas na lona
uniform sampler2D wound_map : hint_default_white, filter_linear_mipmap, repeat_disable; // fenda, esfregado de cima e de baixo, respingo
uniform sampler2D bruise_map : hint_default_black, filter_linear_mipmap, repeat_disable; // olho, maçã, nariz, boca
uniform sampler2D scrape_map : hint_default_white, filter_linear_mipmap, repeat_disable; // esfolado e trama dos vasos
uniform sampler2D body_blood : hint_default_white, filter_linear_mipmap, repeat_enable; // filete, respingo, esfregado, trama
uniform vec4 run_up : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 run_back : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 run_live : source_color, color_conversion_disabled = vec4(0.); // 1 corre agora, 0 já secou
uniform vec2 rubbed = vec2(0.);
uniform vec4 site_side : source_color, color_conversion_disabled = vec4(1.); // lado do rosto de cada lesão

// Espessura da película: a borda e a ponta arredondam como menisco. Onde o sangue acabou de chegar
// ele é fino e deixa ver a pele; por onde já passou muito, engrossa e escurece.
vec4 film4(vec4 amount, vec4 at, float soft) {
	vec4 over = max(amount - at, vec4(0.));
	vec4 t = min(over / soft, vec4(1.));
	return t * (2. - t) * (.46 + .54 * min(over / .50, vec4(1.)));
}

float film1(float amount, float at, float soft) {
	float t = clamp((amount - at) / soft, 0., 1.);
	return t * (2. - t);
}

// Região do rosto a que o ponto pertence: sobrancelha, maçã, nariz e boca somam 1.
vec4 face_zone(vec3 p) {
	float high = smoothstep(7.20, 7.36, p.y);
	float low = 1. - smoothstep(6.70, 6.82, p.y);
	float mid = (1. - high) * (1. - low) * (1. - smoothstep(.13, .21, abs(p.z)));
	return vec4(high, max(0., 1. - high - low - mid), mid, low);
}

// O sangue é um filtro: fino deixa a pele aparecer em vermelho vivo, grosso fica quase preto.
// Seco, perde o brilho, puxa para o marrom e junta na borda.
vec3 blood_over(vec3 skin, float h, float live) {
	vec3 absorb = mix(vec3(1.62, 5.4, 4.9), vec3(1.02, 6.6, 6.2), live);
	vec3 body = mix(vec3(.062, .013, .008), vec3(.128, .004, .005), live);
	float rim = smoothstep(.02, .20, h) * (1. - smoothstep(.28, .72, h)) * (1. - live);
	float depth = pow(h, 1.25) + .22 * rim;
	return skin * exp(-depth * absorb) + body * (1. - exp(-2.6 * h));
}

// Pancada na pele: primeiro ela avermelha, depois o sangue preso embaixo escurece e arroxeia.
vec3 bruise_over(vec3 skin, float k, float ripe) {
	float red = smoothstep(0., .40, k);
	float deep = smoothstep(.20, 1.10, k * (.38 + .58 * ripe));
	skin *= exp(-red * vec3(.04, .46, .38) * (1. - .55 * deep));
	return skin * exp(-deep * vec3(.70, 1.02, .52)) + vec3(.030, .004, .022) * deep;
}
