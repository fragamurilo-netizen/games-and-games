shader_type spatial;
// Folhagem: copas de árvore e folhas de palmeira. Balança com o vento, recorta a borda com ruído
// para não parecer bola lisa e deixa a luz atravessar um pouco (aparência de folha).
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert_wrap;

global uniform vec3 cv_focus;
global uniform float cv_xray;
global uniform float cv_wet;
global uniform float cv_wind; // vento do clima em m/s (Weather), 0 a ~17

uniform int mode = 0; // 0 copa, 1 folha de palmeira (usa UV), 2 touceira de capim (usa UV)
uniform vec4 leaf_a : source_color = vec4(0.22, 0.42, 0.16, 1.0);
uniform vec4 leaf_b : source_color = vec4(0.45, 0.6, 0.2, 1.0);
uniform float wind = 1.0;

varying vec3 wpos;
// recortes (raio-x, parede cortada) valem só para a câmera: na passada de sombra o telhado e a
// parede continuam fazendo sombra, senão a sombra ganha um buraco sem sentido
varying vec3 main_fwd;
varying float shadow_pass;
varying float canopy_up;

// Manter a parte fracionária mesmo a dezenas de quilômetros da origem.
float h3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
float h2(vec2 p) {
	return h3(p.xyx);
}
float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = h3(i);
	float n100 = h3(i + vec3(1, 0, 0));
	float n010 = h3(i + vec3(0, 1, 0));
	float n110 = h3(i + vec3(1, 1, 0));
	float n001 = h3(i + vec3(0, 0, 1));
	float n101 = h3(i + vec3(1, 0, 1));
	float n011 = h3(i + vec3(0, 1, 1));
	float n111 = h3(i + vec3(1, 1, 1));
	return mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y), mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
}

void vertex() {
	main_fwd = -MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
	shadow_pass = distance(INV_VIEW_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.01 ? 1.0 : 0.0;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = COLOR.a; // quanto o vértice balança (0 no tronco, 1 na ponta)
	// vento do clima: brisa balança pouco, temporal dobra a copa para o lado do vento e chacoalha
	float wk = clamp(cv_wind / 6.0, 0.25, 3.2);
	float t = TIME * (1.0 + wk * 0.6) + wp.x * 0.15 + wp.z * 0.11;
	float gust = 0.6 + 0.4 * sin(TIME * 0.7 + wp.x * 0.02);
	vec3 lean = vec3(0.9, 0.0, 0.35) * max(wk - 0.8, 0.0) * 0.09 * gust;
	vec3 off = (vec3(sin(t) * 0.06 + sin(t * 2.7) * 0.025, 0.0, cos(t * 0.8) * 0.05) * wk + lean) * w * wind;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	wpos = wp;
	canopy_up = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	if (cv_xray > 0.0 && shadow_pass < 0.5 && wpos.y > cv_focus.y + 1.2) {
		vec3 fwd = normalize(main_fwd);
		vec3 v = wpos - cv_focus;
		float t = dot(v, fwd);
		float r = length(v - fwd * t);
		float R = cv_xray * 1.1;
		if (t < -0.4 && r < R) {
			float a = smoothstep(R, R * 0.65, r);
			vec2 px = floor(FRAGCOORD.xy);
			float bayer = fract(dot(px, vec2(0.5, 0.25)) + 0.125 * mod(px.y, 2.0) + 0.0625 * mod(px.x + px.y, 4.0));
			if (a > bayer) {
				discard;
			}
		}
	}
	float n;
	float alpha = 1.0;
	float shade = 1.0;
	if (mode == 0) {
		// Os ramos somem no interior da copa. Na borda aparecem folhas em
		// grupos, com a sombra entre elas. A textura acompanha o balanço.
		float fw = max(length(dFdx(wpos)), length(dFdy(wpos)));
		float detail = 1.0 - smoothstep(0.035, 0.135, fw);
		float branch = vn3(wpos * 2.75);
		float leaves = 0.5;
		if (detail > 0.0) {
			vec3 q = vec3(wpos.x + 0.45 * wpos.z, wpos.y, wpos.z - 0.45 * wpos.x);
			leaves = smoothstep(0.28, 0.72, vn3(q * vec3(7.0, 13.0, 9.0)));
		}
		leaves = mix(0.5, leaves, detail);
		float rim = 1.0 - abs(dot(NORMAL, VIEW));
		float density = 0.61 * branch + 0.39 * leaves;
		alpha = step(rim * 0.93, density + 0.19);
		float crown = smoothstep(-0.75, 0.93, canopy_up);
		n = clamp(1.26 * density - 0.22 + 0.16 * crown, 0.0, 1.0);
		shade = (0.71 + 0.34 * crown) * (0.87 + 0.21 * leaves + 0.16 * branch);
	} else if (mode == 2) {
		// capim: lâminas finas que afinam para a ponta, mais altas no meio da touceira
		float nb = 6.0;
		float bi = floor(UV.x * nb);
		float mid = 1.0 - abs(UV.x - 0.5) * 1.2;
		float hgt = (0.3 + 0.7 * h2(vec2(bi, 3.7))) * mid;
		float bend = (h2(vec2(bi, 8.1)) - 0.5) * 0.6 * UV.y;
		float across = abs(fract(UV.x * nb + bend) - 0.5) * 2.0;
		alpha = step(UV.y, hgt) * step(across, (1.0 - UV.y / max(hgt, 0.01)) * 0.9 + 0.2);
		n = h2(vec2(bi, 1.3)) * 0.7 + UV.y * 0.3;
		shade = 0.57 + 0.48 * smoothstep(0.0, 0.53, UV.y);
	} else {
		float along = UV.y;
		float across = abs(UV.x - 0.5) * 2.0;
		float phase = along * 70.0 - across * 2.2;
		float detail = 1.0 - smoothstep(0.8, 2.8, fwidth(phase));
		float leaflets = mix(0.68, abs(sin(phase)), detail);
		float width = (1.0 - along) * 0.9 + 0.1;
		alpha = step(across, width * mix(0.10, 1.0, step(0.26, leaflets))) * step(0.02, along);
		n = mix(0.5, h2(floor(vec2(phase / PI, UV.x * 2.0))), detail);
		shade = 0.74 + 0.26 * leaflets + 0.18 * (1.0 - smoothstep(0.0, 0.08, across));
	}
	if (alpha < 0.5) {
		discard;
	}
	vec3 col = mix(leaf_a.rgb, leaf_b.rgb, clamp(n * 1.1 + COLOR.r * 0.3 - 0.15, 0.0, 1.0));
	ALBEDO = col * (0.75 + 0.35 * COLOR.g) * shade * (1.0 - cv_wet * 0.10);
	ROUGHNESS = 0.81 - 0.30 * cv_wet;
	BACKLIGHT = col * 0.33 * shade;
}
