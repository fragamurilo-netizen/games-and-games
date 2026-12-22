shader_type spatial;
// Roupas modeladas (ativos do MakeHuman, CC0). A textura traz só dobras (oclusão), relevo e o
// desenho do tecido; a cor de cada peça vem do personagem, no vértice.
// COLOR.a = modo: 0 cor lisa com dobras; 0.5 jeans (desbotado e costuras do tecido);
// 1 terno e sapato (o escuro pega a cor, o claro — camisa, gravata, sola — fica como é).
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_n = false;
uniform float base_rough = 0.85;
uniform float base_spec = 0.25;

varying vec2 tuv;
void vertex() {
	tuv = UV2;
}

void fragment() {
	vec4 t = texture(tex, tuv);
	if (t.a < 0.4) {
		discard;
	}
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float mode = COLOR.a;
	float ratio = t.r * 2.0;          // desenho do tecido em volta da média da região
	float ao = mix(0.35, 1.0, t.g);   // dobras e costuras
	float lum = t.b;                  // brilho original
	vec3 c;
	if (mode < 0.25) {
		// cor lisa: só um pouco do desenho (trama), as dobras inteiras
		c = tint * mix(1.0, ratio, 0.05) * ao;
	} else if (mode < 0.75) {
		c = tint * pow(ratio, 1.6) * ao;
	} else {
		float light = smoothstep(0.32, 0.62, lum);
		vec3 orig = vec3(pow(lum, 2.2)) * 1.05;
		c = mix(tint * ratio * ao, orig * ao, light);
	}
	ALBEDO = c;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		ALBEDO *= 0.6;
	}
	if (use_n) {
		NORMAL_MAP = texture(tex_n, tuv).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	}
	ROUGHNESS = base_rough;
	SPECULAR = base_spec;
}
