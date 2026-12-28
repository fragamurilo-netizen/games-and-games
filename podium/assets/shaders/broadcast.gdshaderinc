// Última passagem antes do placar: a lente e o sensor da câmera de TV. O jogo desenha uma imagem perfeita demais; aqui
// entram o recorte de cor da lente, o halo quente das luzes fortes, o grão do sensor e a curva de cor da emissora.
uniform int look = 0;                                   // 0 Natural, 1 Transmissão, 2 Cinema, 3 Sem filtro
uniform float detail : hint_range(0., 1.) = 0.26;
uniform float grao : hint_range(0., 2.) = 1.0;           // 0 tira o grão (opção de movimento reduzido)
global uniform float temporal_paint;

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

float h(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 raw = textureLod(frame, uv, 0.).rgb;
	if (look == 3) {
		COLOR = vec4(raw, 1.);
	} else {
		vec2 px = SCREEN_PIXEL_SIZE;
		vec2 dx = vec2(px.x, 0.);
		vec2 dy = vec2(0., px.y);
		// aberração lateral: vermelho e azul se separam menos de um pixel, só perto das bordas do quadro
		vec2 q = uv - 0.5;
		float r2 = dot(q, q);
		vec3 c = raw;
		if (look == 2) {
			vec2 ca = q * r2 * px * 2.6;
			c = vec3(textureLod(frame, uv + ca, 0.).r, raw.g, textureLod(frame, uv - ca, 0.).b);
		}
		float mid = luma(c);
		vec3 n = textureLod(frame, uv - dy, 0.).rgb;
		vec3 s = textureLod(frame, uv + dy, 0.).rgb;
		vec3 w = textureLod(frame, uv - dx, 0.).rgb;
		vec3 e = textureLod(frame, uv + dx, 0.).rgb;
		vec3 viz = (n + s + w + e) * 0.25;
		// Inclui o centro no contraste local. Um brilho isolado não deve
		// receber nitidez extra quando os quatro vizinhos têm o mesmo tom.
		float north = luma(n);
		float south = luma(s);
		float west = luma(w);
		float east = luma(e);
		float hi = max(mid, max(max(north, south), max(west, east)));
		float lo = min(mid, min(min(north, south), min(west, east)));
		float contrast = hi - lo;
		// O mesmo degrau em luz de estádio e na arquibancada escura
		// requer contrastes absolutos diferentes para ser perceptível.
		float cutoff = 0.032 + 0.047 * hi;
		float edge = smoothstep(cutoff, cutoff + 0.115, contrast);
		vec2 curve_xy = abs(vec2(west + east, north + south) - 2.0 * mid);
		float ridge = max(curve_xy.x, curve_xy.y);
		float thin = smoothstep(1.03, 1.85, ridge / max(0.01, contrast));
		// MSAA cobre as arestas da malha. Em recortes de cabelo, tramas e
		// reflexos o degrau nasce dentro do triângulo. Integrar ao longo
		// da tangente local conserva a largura da linha e a cor dos lados.
		if (edge > 0.0) {
			vec2 gradient = vec2(east - west, south - north);
			float strength = max(abs(gradient.x), abs(gradient.y));
			vec2 along = vec2(-gradient.y, gradient.x) / max(strength, 0.001);
			vec2 step_uv = along * px * 0.68;
			// Nas bordas horizontais e verticais os dois vizinhos já
			// estão em registradores. Só as diagonais pedem mais leituras.
			float diagonal = min(abs(along.x), abs(along.y));
			vec3 axis_pair = 0.5 * (abs(along.x) >= abs(along.y) ? w + e : n + s);
			vec3 pair = mix(c, axis_pair, 0.68);
			if (diagonal > 0.065) {
				pair = 0.5 * (textureLod(frame, uv - step_uv, 0.).rgb + textureLod(frame, uv + step_uv, 0.).rgb);
			}
			float direction = smoothstep(0.18, 0.70, strength / contrast);
			// A troca entre lados de um fio fino pode inverter o gradiente.
			// Limitar a correção onde não existe uma direção dominante.
			pair = clamp(pair, min(c, viz), max(c, viz));
			// Um fio branco sobre fundo escuro tem duas bordas. Conservar
			// o pico de luz ao filtrar ao longo dele, inclusive nas redes.
			vec3 parallel = curve_xy.x > curve_xy.y ? (n + s) * 0.5 : (w + e) * 0.5;
			vec3 ridge_pair = clamp(parallel, min(c, viz), max(c, viz));
			vec3 weak = mix(mix(c, viz, 0.14), mix(c, ridge_pair, 0.19), thin);
			vec3 filtered = mix(weak, mix(c, pair, 0.71), direction);
			// O acumulador temporal já combina amostras vizinhas. Evitar
			// uma segunda suavização forte em nomes, números e redes.
			c = mix(c, filtered, edge * (1.0 - 0.63 * temporal_paint));
		}
		// Contraste de detalhe na direção da textura. A derivada menor
		// cruza menos contornos. Um ponto saturado, um degrau ou uma
		// área sem sinal não devem ganhar outro halo.
		float weight = (1.0 - edge) * smoothstep(0.03, 0.18, mid) * smoothstep(0.003, 0.021, contrast);
		float horizontal = abs(east - west);
		float vertical = abs(north - south);
		float axis = (vertical + 0.012) / (horizontal + vertical + 0.024);
		float base = mix(north + south, west + east, axis) * 0.5;
		float signal = clamp(mid - base, -min(0.035, mid - lo), min(0.035, hi - mid));
		c += signal * weight * detail * (1.0 + 0.28 * temporal_paint) * (1.0 - 0.81 * thin);
		// Só a lente de cinema difunde as altas luzes; a tela de jogo já
		// recebe o antisserrilhado antes deste passe, sem atingir o HUD.
		if (look == 2) {
			c = mix(c, viz, 0.12 * smoothstep(0.12, 0.45, hi - lo));
		}
		// halo: a luz forte atravessa o sensor, volta e deixa um contorno quente
#ifdef CINEMA_LENS
		vec3 halo = max(textureLod(frame, uv, 4.5).rgb - 0.72, vec3(0.));
		c += halo * vec3(0.17, 0.075, 0.035) * (1.0 - mid);
#endif
		float skin = smoothstep(0.005, 0.085, c.r - c.g) * smoothstep(-0.02, 0.04, c.g - c.b);
		float shadow = smoothstep(0.015, 0.16, mid) * (1. - smoothstep(0.20, 0.54, mid));
		float light = smoothstep(0.42, 0.82, mid) * (1. - smoothstep(0.88, 1.0, mid));
		float amount = look == 2 ? 1.0 : (look == 1 ? 0.40 : 0.30);
		vec3 tint = shadow * vec3(-0.013, 0.005, 0.028) + light * vec3(0.024, 0.008, -0.021);
		c += tint * amount * (1. - 0.58 * skin);
		// a câmera enxerga menos cor que a paleta, sobretudo no verde da grama e no azul das placas
		float g = max(c.r, max(c.g, c.b));
		float sat = (g - min(c.r, min(c.g, c.b))) / max(g, 0.001);
		float verde = smoothstep(0.0, 0.12, c.g - max(c.r, c.b));
		float saturation = look == 2 ? 0.84 : (look == 1 ? 0.985 : 0.945);
		saturation -= 0.20 * verde + 0.13 * smoothstep(0.55, 0.95, sat);
		c = mix(vec3(luma(c)), c, mix(saturation, 1.0, skin * 0.75));
		// Contraste em luminância, com o pé da curva mais aberto nas
		// arquibancadas. Devolve a crominância sem recortar um canal
		// isolado nas luzes de quadra, nas camisas claras ou na pele.
		float y = clamp(luma(c),0.0,1.0);
		// Curva monotônica. A luz difusa recupera a leitura do rosto e
		// a curva comprime os realces sem deslocar o preto e o branco.
		float shoulder = smoothstep(0.58, 0.96, y);
		float toe = 1.0 - smoothstep(0.16, 0.54, y);
		// A transmissão abre os meios-tons baixos do uniforme e conserva
		// textura nas faixas claras da quadra e na pintura branca.
		float print_contrast = (look == 1 ? 0.116 : 0.056) * (y - 0.42);
		float curve = y + y * (1.0-y) * (toe * (look == 1 ? 0.183 : 0.134) - 0.13 * shoulder + print_contrast);
		if (look == 2) {
			curve = y + (y-0.43)*y*(1.0-y)*0.26 + shadow*0.005;
		}
		vec3 chroma = c - vec3(y);
		float high = max(0.001,max(chroma.r,max(chroma.g,chroma.b)));
		float low = max(0.001,-min(chroma.r,min(chroma.g,chroma.b)));
		float room = min((1.0-curve)/high,curve/low);
		float knee = smoothstep(0.83,1.15,room);
		c = vec3(curve) + chroma * mix(clamp(0.94*room,0.0,1.0),1.0,knee);
		c += shadow * (look == 2 ? 0.012 : 0.003);
		float rim = smoothstep(0.18, 1.0, dot(q * vec2(1.5, 1.25), q * vec2(1.5, 1.25)));
		c *= 1.0 - (look == 2 ? 0.12 : 0.009) * rim;
		// grão do sensor: mais nos meios-tons e na sombra, quase nada no branco; muda a cada quadro
		if (look != 0 && grao > 0.0) {
			vec2 gp = floor(uv / px / max(1.0, 1.0 / (px.y * 1080.0)));
			float t = floor(mod(TIME * 30.0, 512.0));
			float gr = h(gp + t * vec2(17.3, 9.1)) + h(gp + t * vec2(5.7, 23.9) + 71.0) - 1.0;
			c += gr * grao * (look == 2 ? 0.015 : 0.005) * (0.35 + 0.65 * (1.0 - smoothstep(0.25, 0.95, mid))) * smoothstep(0.0, 0.05, mid);
		}
		COLOR = vec4(clamp(c, 0., 1.), 1.);
	}
}
