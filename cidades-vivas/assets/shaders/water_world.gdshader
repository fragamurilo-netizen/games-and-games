shader_type spatial;
// Água do mapa de Costa Verde: mar aberto, rios e lagos. (O mar com física da fatia de Porto
// Aurora tem shader próprio, water.gdshader.) Cor pela profundidade lida do buffer, refração do
// fundo, reflexo do céu pelo ângulo de visão (Fresnel), brilho do sol, espuma irregular na beira
// e, no mar, cristas quebradas por ruído (sem padrão repetido). Em rios a correnteza arrasta
// listras e espuma ao longo do leito (UV.y = metros ao longo do rio).
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 shallow : source_color = vec4(0.36, 0.78, 0.74, 1.0);
uniform vec4 deep : source_color = vec4(0.05, 0.26, 0.38, 1.0);
uniform vec4 foam_color : source_color = vec4(0.95, 0.97, 0.95, 1.0);
uniform vec4 sky_color : source_color = vec4(0.62, 0.74, 0.86, 1.0);
uniform float depth_scale = 0.55;
uniform float still = 0.0;        // 0 = mar com ondas; 1 = rio ou lago (água parada ou correnteza)
uniform float flow = 0.0;         // m/s ao longo de UV.y (rios)
uniform float murk = 0.0;         // 0 = transparente; 1 = barrenta (quase não se vê o fundo)
// buraco (x0, z0, x1, z1) onde outra água já é desenhada; desligado quando x1 <= x0
uniform vec4 hole = vec4(0.0);

varying vec3 wpos;

float h2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), u.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vn(p);
		p = p * 2.07 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}

// relevo da superfície: ondas do mar (direções que não se alinham) ou marola de rio e lago
float surface(vec2 p, float t) {
	if (still > 0.5) {
		return (fbm(p * 1.4 + vec2(t * 0.25, -t * 0.18)) - 0.5) * 0.35 + (vn(p * 4.0 - t * 0.6) - 0.5) * 0.12;
	}
	vec2 q = p + vec2(fbm(p * 0.04 + t * 0.02), fbm(p * 0.04 - 5.0)) * 9.0;
	float sea = sin(q.y * 0.31 + t * 1.05) * 0.45 + sin(q.x * 0.19 + q.y * 0.13 + t * 0.77) * 0.3;
	sea += (fbm(q * 0.55 + vec2(t * 0.3, t * 0.17)) - 0.5) * 0.9;
	return sea;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += surface(wpos.xz, TIME) * 0.08 * (1.0 - still);
}

void fragment() {
	if (hole.z > hole.x && wpos.x > hole.x && wpos.x < hole.z && wpos.z > hole.y && wpos.z < hole.w) {
		discard;
	}
	float t = TIME;
	vec2 p = wpos.xz;
	// rio: coordenada que corre com a água
	vec2 fp = p;
	float coverage = 1.0;
	if (flow > 0.0) {
		float bank = max(UV2.x - abs(UV.x), 0.0);
		coverage = smoothstep(0.0, 1.0, UV2.y) * smoothstep(0.0, min(1.5, UV2.x * 0.4), bank);
		if (coverage < 0.001) { discard; }
		fp = vec2(UV.x, UV.y - t * flow);
	}
	// some o detalhe fino quando a câmera está longe (sem padrão serrilhado)
	float px = length(fwidth(p));
	float detail = 1.0 - smoothstep(0.35, 2.5, px);
	float e = 0.2;
	float s0 = surface(fp, t);
	float sx = surface(fp + vec2(e, 0.0), t);
	float sz = surface(fp + vec2(0.0, e), t);
	float bump = mix(0.16, 0.07, still) * detail + 0.02;
	vec3 nw = normalize(vec3(-(sx - s0) / e * bump, 1.0, -(sz - s0) / e * bump));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	// espessura da água até o fundo
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vp.xyz /= vp.w;
	float thick = max(-vp.z + VERTEX.z, 0.0);
	float k = 1.0 - exp(-thick * depth_scale * (1.0 + murk * 3.0));
	vec3 col = mix(shallow.rgb, deep.rgb, k);
	vec2 refr = SCREEN_UV + nw.xz * 0.01 * (1.0 - k) * detail;
	vec3 under = textureLod(screen_tex, refr, 0.0).rgb;
	float clear = (1.0 - k) * (1.0 - murk * 0.85);
	col = mix(col, under * mix(vec3(1.0), shallow.rgb * 1.25, 0.6), clamp(clear, 0.0, 1.0));

	// reflexo do céu: mais forte de lado (Fresnel), quase nada olhando de cima
	vec3 v = normalize(-VERTEX);
	float fres = pow(1.0 - clamp(dot(NORMAL, v), 0.0, 1.0), 4.0);
	col = mix(col, sky_color.rgb, clamp(fres * 0.85 + 0.06, 0.0, 0.7));

	// espuma: na beira (água rasa) com contorno irregular
	float edge_n = fbm(fp * 0.7 + vec2(t * 0.15, -t * 0.1));
	float shore = 1.0 - smoothstep(0.0, mix(0.9, 0.35, still) * (0.6 + edge_n), thick);
	float bubbles = smoothstep(0.45, 0.75, vn(fp * 3.1 + t * 0.4));
	float foam = shore * (0.24 + 0.60 * bubbles);
	if (still < 0.5) {
		// Deixa a areia e o tom da água aparecerem nos bancos rasos.
		float swash = smoothstep(0.28, 0.76, edge_n + 0.14 * s0);
		foam *= mix(0.22, 1.0, swash);
		// mar: cristas aqui e ali, cortadas por um ruído grande (nunca em fileira)
		float patches = smoothstep(0.55, 0.75, fbm(p * 0.012 + vec2(t * 0.01, 0.0)));
		float crest = smoothstep(0.55, 0.85, s0 * 0.5 + 0.5) * patches * smoothstep(0.5, 0.8, vn(fp * 0.8 - t * 0.2));
		foam += crest * 0.6 * detail;
	}
	// rio: listras de espuma levadas pela correnteza
	if (flow > 0.0) {
		float streak = smoothstep(0.62, 0.9, vn(vec2(fp.x * 1.3, fp.y * 0.12))) * smoothstep(0.3, 0.7, vn(fp * 0.05));
		foam += streak * 0.35 * detail;
	}
	foam = clamp(foam, 0.0, 1.0);
	col = mix(col, foam_color.rgb, foam);

	ALBEDO = col;
	ROUGHNESS = mix(mix(0.04, 0.09, still), 0.6, foam);
	SPECULAR = 0.55;
	ALPHA = coverage * clamp(0.62 + k * 0.38 + murk * 0.35 + foam * 0.3, 0.0, 1.0);
}
