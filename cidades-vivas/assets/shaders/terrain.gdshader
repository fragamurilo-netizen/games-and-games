shader_type spatial;
// Terreno: grama, areia (seca e molhada), rocha e terra, misturados pela cor do vértice
// (r = areia, g = rocha, b = terra) e pela inclinação. Detalhe procedural em várias escalas e
// relevo por derivadas (bump), sem texturas.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_wet;

uniform vec4 grass_a : source_color = vec4(0.30, 0.45, 0.19, 1.0);
uniform vec4 grass_b : source_color = vec4(0.47, 0.56, 0.24, 1.0);
uniform vec4 grass_dry : source_color = vec4(0.58, 0.55, 0.33, 1.0);
uniform vec4 sand_a : source_color = vec4(0.90, 0.82, 0.64, 1.0);
uniform vec4 sand_b : source_color = vec4(0.80, 0.70, 0.52, 1.0);
uniform vec4 sand_wet : source_color = vec4(0.60, 0.52, 0.40, 1.0);
uniform vec4 rock_a : source_color = vec4(0.60, 0.57, 0.52, 1.0);
uniform vec4 rock_b : source_color = vec4(0.43, 0.41, 0.38, 1.0);
uniform vec4 dirt_a : source_color = vec4(0.43, 0.33, 0.23, 1.0);
uniform float sea_level = -0.6;
uniform float bump_strength = 1.0;

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 vcol;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR;
}

void fragment() {
	vec2 p = wpos.xz;
	float big = fbm(p * 0.045);
	float mid = fbm(p * 0.35);
	float fine = vnoise(p * 4.0);
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);

	// grama: manchas grandes de tom, tufos e partes secas
	vec3 grass = mix(grass_a.rgb, grass_b.rgb, smoothstep(0.35, 0.65, big));
	grass = mix(grass, grass_dry.rgb, smoothstep(0.62, 0.8, mid) * 0.45);
	grass *= 0.86 + 0.26 * fine;
	float h_grass = fine * 0.6 + mid * 0.4;

	// areia: ondulações do vento, molhada perto da água
	float rip = sin(p.y * 1.9 + p.x * 0.35 + mid * 5.0) * 0.5 + 0.5;
	vec3 sand = mix(sand_a.rgb, sand_b.rgb, mid * 0.8 + big * 0.2);
	sand *= 0.95 + 0.07 * rip + 0.05 * (fine - 0.5);
	float wet = 1.0 - smoothstep(sea_level + 0.08, sea_level + 0.55, wpos.y);
	sand = mix(sand, sand_wet.rgb, wet * 0.85);
	float h_sand = rip * 0.35 + fine * 0.15;

	// rocha: camadas e fissuras
	float strata = sin(wpos.y * 3.0 + mid * 4.0) * 0.5 + 0.5;
	vec3 rock = mix(rock_a.rgb, rock_b.rgb, smoothstep(0.3, 0.7, mid + strata * 0.25));
	rock *= 0.82 + 0.3 * fine;
	float h_rock = mid * 0.7 + strata * 0.3 + fine * 0.3;

	vec3 dirt = dirt_a.rgb * (0.82 + 0.3 * mid);

	float w_sand = clamp(vcol.r + (mid - 0.5) * 0.35, 0.0, 1.0);
	w_sand = smoothstep(0.35, 0.65, w_sand);
	float w_rock = clamp(vcol.g + smoothstep(0.42, 0.62, slope + (mid - 0.5) * 0.25), 0.0, 1.0);
	float w_dirt = clamp(vcol.b + smoothstep(0.55, 0.8, 1.0 - fine) * 0.15 * (1.0 - w_sand), 0.0, 1.0);

	vec3 col = mix(grass, dirt, w_dirt);
	float h = mix(h_grass, 0.3, w_dirt);
	col = mix(col, sand, w_sand);
	h = mix(h, h_sand, w_sand);
	col = mix(col, rock, w_rock);
	h = mix(h, h_rock, w_rock);

	float rough = mix(0.95, 0.88, w_rock);
	rough = mix(rough, mix(0.92, 0.35, wet), w_sand);
	rough = mix(rough, 0.3, cv_wet * 0.6);
	col *= 1.0 - cv_wet * 0.25;

	// relevo (Mikkelsen, sem tangentes)
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	// mesma proteção do personagem: normal degenerada vira NaN e estoura em brilho branco
	vec3 nb = abs(det) * NORMAL - grad * 0.08 * bump_strength;
	float l2 = dot(nb, nb);
	if (l2 > 1e-24) {
		vec3 bn = nb * inversesqrt(l2);
		if (dot(bn, NORMAL) > 0.2) {
			NORMAL = bn;
		}
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	AO = 0.85 + 0.15 * h;
	AO_LIGHT_AFFECT = 0.4;
}
