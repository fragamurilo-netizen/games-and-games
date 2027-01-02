shader_type canvas_item;
render_mode unshaded;
// O exame do médico pelos olhos do atleta (4.63): a pancada duplica e desfoca, a pálpebra inchada tapa um lado, o
// sangue escorre por cima e a lanterna ofusca. Uma passada só, com poucas amostras, para caber no celular.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float daze : hint_range(0.0, 1.0) = 0.0;
uniform float lid : hint_range(0.0, 1.0) = 0.0;
// +1 tapa a direita da tela, -1 a esquerda.
uniform float lid_side = 1.0;
uniform float blood : hint_range(0.0, 1.0) = 0.0;
uniform vec2 lamp = vec2(0.5);
uniform float glare = 0.0;
uniform float clock = 0.0;
uniform float aspect = 1.6;
uniform float amount : hint_range(0.0, 1.0) = 1.0;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float mist(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1.0, 0.0)), f.x), mix(grain(i + vec2(0.0, 1.0)), grain(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Cinco amostras em cruz: o bastante para perder o foco sem perder o rosto.
vec3 soft(vec2 uv, float r) {
	vec2 d = vec2(r, r * aspect);
	vec3 sum = texture(screen, uv).rgb * 2.0;
	sum += texture(screen, uv + vec2(d.x, 0.0)).rgb + texture(screen, uv - vec2(d.x, 0.0)).rgb;
	sum += texture(screen, uv + vec2(0.0, d.y)).rgb + texture(screen, uv - vec2(0.0, d.y)).rgb;
	return sum / 6.0;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = (uv - 0.5) * 2.0;
	float away = length(c * vec2(min(aspect, 1.3), 1.0));
	// As duas imagens se afastam e se juntam devagar.
	float split = daze * (0.010 + 0.016 * (0.5 + 0.5 * sin(clock * 1.25)));
	vec2 off = vec2(split, split * 0.28 * sin(clock * 0.7));
	float r = (0.0010 + 0.0062 * daze) * (0.55 + 0.75 * away);
	vec3 a = soft(uv + off, r);
	vec3 col = mix(a, soft(uv - off, r), 0.44 * smoothstep(0.02, 0.35, daze));
	// Fora do centro a atenção some.
	col *= 1.0 - (0.20 + 0.42 * daze) * smoothstep(0.55, 1.55, away);
	// O pulso bate nas bordas.
	float beat = pow(max(0.0, sin(clock * 7.4)), 6.0);
	col *= 1.0 - 0.16 * daze * beat * smoothstep(0.35, 1.3, away);

	// Pálpebra: pele escura que desce de cima e de fora, com a borda fora de foco.
	float x = c.x * lid_side;
	float y = -c.y;
	float skin = mist(vec2(c.x * 2.3, c.y * 5.0) + 3.0) * 0.10;
	float cover = x * 0.92 + 0.30 * y + 0.18 * x * y + skin - mix(1.55, 0.06, lid);
	float shut = smoothstep(-0.22, 0.24, cover) * smoothstep(0.02, 0.20, lid);
	vec3 flesh = mix(vec3(0.085, 0.018, 0.014), vec3(0.19, 0.045, 0.034), clamp(0.55 - cover * 0.5, 0.0, 1.0));
	col = mix(col, flesh + col * 0.05, shut * 0.97);

	// Sangue por cima do mesmo lado: lava o vermelho, não pinta a tela.
	float run = smoothstep(0.35, 0.72, mist(vec2(c.x * 3.4 + 7.0, c.y * 0.9 - clock * 0.05)) * 0.62 + 0.42 * y + 0.36 * x);
	float wet = blood * clamp(run + 0.24 * smoothstep(0.0, 1.0, x), 0.0, 1.0);
	col = mix(col, col * vec3(0.92, 0.20, 0.17) + vec3(0.085, 0.004, 0.003), wet * 0.82);

	// A lanterna acende o olho inteiro.
	vec2 q = (uv - lamp) * vec2(aspect, 1.0);
	float d = length(q);
	float core = exp(-d * d * 1500.0);
	float halo = exp(-d * 7.5) * 0.34 + exp(-d * 2.3) * 0.085;
	float ray = exp(-abs(q.y) * 95.0) * exp(-abs(q.x) * 4.6) * 0.34;
	float open = 1.0 - shut * 0.94;
	col += vec3(1.0, 0.955, 0.86) * (core * 1.5 + halo * (1.0 + 0.9 * daze) + ray) * glare * open;
	COLOR = vec4(mix(texture(screen, uv).rgb, col, amount), 1.0);
}
