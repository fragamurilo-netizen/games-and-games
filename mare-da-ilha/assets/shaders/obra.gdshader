shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Acabamento das construções: reboco com umidade e respingo, tábua com veio, telha de barro ou metal, pedra e palha.
// A cor base vem no vértice; as medidas do UV são metros (u ao longo da peça).
global uniform float cv_wet;
uniform int tipo = 0;                 // 0 reboco, 1 madeira, 2 telha, 3 pedra, 4 palha
uniform float dia = 1.0;              // luz do dia que rebate no chão e clareia forro e beiral
uniform float pinta = 0.0;            // 1 = recebe a cor da casa
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foto_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec3 cor_casa : source_color = vec3(1.0);
instance uniform vec4 barra : source_color = vec4(1.0, 1.0, 1.0, 0.0);      // faixa pintada no pé da parede; a = altura (m)
varying vec3 lp; varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	vec3 c = COLOR.rgb, w = abs(ln); vec2 q = w.y > 0.6 ? lp.xz : (w.x > w.z ? lp.zy : lp.xy);
	vec3 n3 = vec3(0.0); float rug = 0.85, esp = 0.3, amb = 1.0;
	vec4 r1 = texture(ruido, q * 0.13), r2 = texture(ruido, q * 0.51 + 0.37);
	if (tipo == 0 || tipo == 3) {
		float e = tipo == 0 ? 0.42 : 0.55;
		vec3 f = texture(foto, q * e).rgb;
		vec3 nn = texture(foto_n, q * e).xyz * 2.0 - 1.0; n3 = (w.y > 0.6 ? vec3(nn.x, 0.0, -nn.y) : (w.x > w.z ? vec3(0.0, nn.y, nn.x) : vec3(nn.x, nn.y, 0.0))) * (tipo == 0 ? 0.55 : 1.1);
		if (pinta > 0.5) { c *= cor_casa; c = mix(c, barra.rgb, step(lp.y, barra.a) * step(0.01, barra.a)); }
		float l = dot(f, vec3(0.333));
		c *= tipo == 0 ? mix(0.80, 1.10, smoothstep(0.35, 0.75, l)) : l * 1.9;
		// respingo de terra no pé, escorrido embaixo do beiral, reboco velho aparecendo
		float pe = smoothstep(0.75, 0.0, lp.y + (r1.r - 0.5) * 0.9) * step(w.y, 0.5);
		c = mix(c, c * vec3(0.62, 0.48, 0.34), pe * 0.55);
		float esc = texture(ruido, vec2(q.x * 0.9, q.y * 0.045)).g;
		c *= 1.0 - 0.20 * smoothstep(0.52, 0.78, esc) * step(w.y, 0.5);
		if (tipo == 0) c = mix(c, vec3(0.36, 0.33, 0.29) * (0.7 + l * 0.5), smoothstep(0.735, 0.76, r1.g * 0.72 + r2.r * 0.28) * 0.7);
		rug = 0.9;
	} else if (tipo == 1) {
		float id = floor(UV.y / 0.145), v = fract(UV.y / 0.145), h = h21(vec2(id, floor(UV.x / 2.7 + h21(vec2(id, 3.0)) * 5.0)));
		float veio = texture(ruido, vec2(UV.x * 0.10 + h * 3.0, UV.y * 2.1 + h)).r, fino = texture(ruido, vec2(UV.x * 0.35 + h, UV.y * 9.0)).g;
		c *= mix(0.72, 1.18, h) * mix(0.62, 1.22, veio * 0.6 + fino * 0.4);
		c = mix(c, vec3(dot(c, vec3(0.34))) * vec3(1.06, 1.0, 0.92), 0.28 * r1.b);
		float junta = smoothstep(0.045, 0.0, min(v, 1.0 - v)) * smoothstep(0.10, 0.16, fwidth(UV.y) > 0.05 ? 0.0 : 0.2);
		c *= 1.0 - 0.62 * junta; amb = 1.0 - 0.5 * junta;
		float d = dFdx(fino) + dFdy(fino); n3 = ln.yzx * clamp(d * 1.2, -0.12, 0.12);
		rug = 0.78;
	} else if (tipo == 2) {
		// uv = (coluna, fiada): cada telha com a sua queima; limo e pó nas manchas
		vec2 id = floor(UV); float h = h21(id + 3.0), h2 = h21(id + 17.0);
		c *= mix(0.70, 1.22, h) * mix(vec3(1.0), vec3(1.06, 0.92, 0.84), h2);
		c = mix(c, vec3(0.13, 0.12, 0.10), smoothstep(0.50, 0.80, r1.r) * 0.42);
		c = mix(c, vec3(0.30, 0.30, 0.17), smoothstep(0.60, 0.80, r2.b) * 0.35);
		c *= mix(0.62, 1.0, smoothstep(0.0, 0.14, fract(UV.y))) ;
		rug = 0.88 - 0.35 * COLOR.a * 0.0;
	} else {
		float f = texture(ruido, vec2(UV.x * 5.3, UV.y * 0.33)).r * 0.55 + texture(ruido, vec2(UV.x * 1.9 + 0.4, UV.y * 0.16)).g * 0.45;
		c *= mix(0.42, 1.45, smoothstep(0.25, 0.75, f));
		if (UV.y < 0.34 && UV.y < 0.34 * smoothstep(0.30, 0.62, texture(ruido, vec2(UV.x * 3.1, 0.5)).b)) discard;
		amb = mix(0.6, 1.0, f); rug = 0.95; esp = 0.1;
	}
	if (dot(n3, n3) > 0.0) NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(n3, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0));
	EMISSION = c * vec3(0.30, 0.25, 0.18) * dia * smoothstep(0.1, -0.7, ln.y);
	float mo = cv_wet * smoothstep(-0.2, 0.5, ln.y + 0.3);
	ALBEDO = c * mix(1.0, 0.66, mo); ROUGHNESS = mix(rug, 0.25, mo * 0.85); SPECULAR = esp; AO = amb; AO_LIGHT_AFFECT = 0.4;
}
