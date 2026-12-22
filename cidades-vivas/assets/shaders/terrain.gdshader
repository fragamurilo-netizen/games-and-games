shader_type spatial;
// Terreno: grama, areia (seca e molhada), rocha e terra, misturados pela cor do vértice
// (r = areia, g = rocha, b = terra) e pela inclinação. Detalhe procedural em várias escalas e
// relevo por derivadas (bump) com areia escaneada na praia.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_wet;

uniform vec4 grass_a : source_color = vec4(0.30, 0.45, 0.19, 1.0);
uniform vec4 grass_b : source_color = vec4(0.47, 0.56, 0.24, 1.0);
uniform vec4 grass_dry : source_color = vec4(0.58, 0.55, 0.33, 1.0);
uniform vec4 sand_a : source_color = vec4(0.90, 0.82, 0.64, 1.0);
uniform vec4 sand_b : source_color = vec4(0.80, 0.70, 0.52, 1.0);
uniform vec4 sand_wet : source_color = vec4(0.60, 0.52, 0.40, 1.0);
uniform vec4 rock_a : source_color = vec4(0.66, 0.64, 0.61, 1.0);
uniform vec4 rock_b : source_color = vec4(0.54, 0.525, 0.50, 1.0);
uniform vec4 dirt_a : source_color = vec4(0.43, 0.33, 0.23, 1.0);
uniform float sea_level = -0.6;
uniform float bump_strength = 1.0;

#include "res://assets/shaders/ground.gdshaderinc"
#include "res://assets/shaders/coast_sand.gdshaderinc"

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
	vec2 p0 = wpos.xz;
	float fw = max(length(fwidth(p0)), 1e-5);
	float big = fbm(p0 * 0.045);
	float mid0 = fbm(p0 * 0.35);
	float fine0 = vnoise(p0 * 4.0);
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);

	// pesos (cor do vértice + inclinação), no ponto de cima
	float w_sand = smoothstep(0.35, 0.65, clamp(vcol.r + (mid0 - 0.5) * 0.35, 0.0, 1.0));
	float w_rock = clamp(vcol.g + smoothstep(0.42, 0.62, slope + (mid0 - 0.5) * 0.25), 0.0, 1.0);
	float w_dirt = clamp(vcol.b + smoothstep(0.55, 0.8, 1.0 - fine0) * 0.15 * (1.0 - w_sand), 0.0, 1.0);
	float w_grass = (1.0 - w_dirt) * (1.0 - w_sand) * (1.0 - w_rock);
	float wd = w_dirt * (1.0 - w_sand) * (1.0 - w_rock);
	float ws = w_sand * (1.0 - w_rock);
	// o tipo que manda neste pixel decide o relevo do parallax
	int kind = G_GRASS;
	float wmax = w_grass;
	if (wd > wmax) { kind = G_DIRT; wmax = wd; }
	if (ws > wmax) { kind = G_SAND; wmax = ws; }
	if (w_rock > wmax) { kind = G_ROCK; wmax = w_rock; }
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float wet = 1.0 - smoothstep(sea_level + 0.08, sea_level + 0.55, wpos.y);
	float amount = g_pom_amount(fw) * (kind == G_SAND ? 1.0 - wet * 0.8 : 1.0);
	vec4 gd = vec4(dFdx(p0), dFdy(p0));
	vec2 slope_xz = vec2(0.0);
	vec2 p = g_pom(kind, p0, V, fw, wpos.y, 1.0, amount);

	vec3 col = vec3(0.0);
	float h = 0.0;
	float rough = 0.0;
	if (w_grass > 0.005) {
		float r;
		float dry = smoothstep(0.62, 0.8, mid0) * 0.25;
		vec2 sl;
		vec4 g = g_grass(p, gd, fw, mix(grass_a.rgb, grass_b.rgb, smoothstep(0.35, 0.65, big) * 0.5), grass_b.rgb, dry, 1.0, r, sl);
		slope_xz += sl * w_grass;
		col += g.rgb * w_grass; h += g.a * w_grass; rough += r * w_grass;
	}
	if (wd > 0.005) {
		float r;
		vec2 sl;
		vec4 d = g_dirt(p, gd, fw, dirt_a.rgb, dirt_a.rgb * vec3(0.8, 0.78, 0.75), r, sl);
		slope_xz += sl * wd;
		col += d.rgb * wd; h += d.a * wd; rough += r * wd;
	}
	if (ws > 0.005) {
		float rip = sin(p.y * 1.9 + p.x * 0.35 + mid0 * 5.0) * 0.5 + 0.5;
		vec3 sand = mix(sand_a.rgb, sand_b.rgb, mid0 * 0.8 + big * 0.2);
		float hs = g_sand_h(p, fw);
		sand *= 0.9 + 0.12 * hs + 0.05 * (vnoise(p * 4.0) - 0.5);
		sand *= 0.96 + 0.08 * g_hash12(floor(p * 180.0)) * g_detail(fw, 0.01);
		sand = mix(sand, sand_wet.rgb, wet * 0.85);
		col += sand * ws; h += mix(hs, rip * 0.4, wet) * ws; rough += mix(0.92, 0.35, wet) * ws;
	}
	if (w_rock > 0.005) {
		float r;
		vec2 sl;
		vec4 k = g_rock(p, wpos.y, gd, fw, rock_a.rgb, rock_b.rgb, r, sl);
		slope_xz += sl * w_rock;
		col += k.rgb * w_rock; h += k.a * w_rock; rough += r * w_rock;
	}
	rough = mix(rough, 0.3, cv_wet * 0.6);
	col *= 1.0 - cv_wet * 0.25;

	vec3 nw = normalize(wnrm);
	if (ws > 0.005) {
		nw = g_sand_normal(p, g_sand_h(p, fw), fw, nw, bump_strength * ws);
	}
	nw = normalize(nw + vec3(slope_xz.x, 0.0, slope_xz.y) * bump_strength * (1.0 - smoothstep(0.02, 0.30, fw) * 0.8));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float occlusion = g_ao(kind, h);
	cv_sand(p, fw, max(wet, 0.73 * cv_wet), ws, h * 0.7 + mid0 * 0.3, mat3(VIEW_MATRIX), NORMAL, col, rough, occlusion);
	ALBEDO = col;
	ROUGHNESS = rough;
	AO = occlusion;
	AO_LIGHT_AFFECT = 0.5;
	if (kind == G_GRASS) {
		BACKLIGHT = col * 0.22 * h;
	}
}
