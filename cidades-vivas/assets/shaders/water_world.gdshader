shader_type spatial;
// Água do mapa de Costa Verde: mar aberto, rios e lagos. (O mar com física da fatia de Porto
// Aurora tem shader próprio, water.gdshader.) Cor pela profundidade lida do buffer, refração do
// fundo, reflexo do céu pelo ângulo de visão (Fresnel), brilho do sol, espuma irregular na beira
// e, no mar, cristas quebradas por ruído (sem padrão repetido). Em rios a correnteza arrasta
// listras e espuma ao longo do leito (UV.y = metros ao longo do rio).
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

#include "res://assets/shaders/rain.gdshaderinc"
uniform int wake_count = 0;
#include "res://assets/shaders/water_surface.gdshaderinc"
global uniform vec4 cv_breeze;
global uniform float cv_night;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 shallow : source_color = vec4(0.30, 0.80, 0.74, 1.0);
uniform vec4 deep : source_color = vec4(0.03, 0.20, 0.33, 1.0);
uniform vec4 foam_color : source_color = vec4(0.96, 0.98, 0.97, 1.0);
uniform vec4 sky_color : source_color = vec4(0.62, 0.74, 0.86, 1.0);
uniform float depth_scale = 0.42;
uniform float still = 0.0;        // 0 = mar com ondas; 1 = rio ou lago (água parada ou correnteza)
uniform float flow = 0.0;         // m/s ao longo de UV.y (rios)
uniform float ocean_time = -1.0;  // mesmo relógio da física em Ocean
uniform float tide = 0.0;
uniform float murk = 0.0;         // 0 = transparente; 1 = barrenta (quase não se vê o fundo)
// buraco (x0, z0, x1, z1) onde outra água já é desenhada; desligado quando x1 <= x0
uniform vec4 hole = vec4(0.0);

varying vec3 wpos;

// Distância até o trecho com física de Porto Aurora. As duas grades
// terminam no mesmo nível de repouso ao longo da costura.
float shore_window(vec2 pos) {
	vec2 sides = min(pos - hole.xy, hole.zw - pos);
	return min(sides.x, sides.y);
}

// Altura e inclinação da onda pela fase, com dispersão em água funda.
// A derivada sai das mesmas três fases, sem triplicar o ruído por pixel.
vec3 wave_band(vec2 p, vec2 dir, float k, float amp, float phase) {
	float clock = ocean_time < 0.0 ? TIME : ocean_time;
	float a = dot(p, dir) * k - clock * sqrt(9.81 * k) + phase;
	return amp * vec3(sin(a), k * cos(a) * dir);
}

vec3 waves(vec2 p) {
	vec2 dir = cv_breeze.xy;
	vec2 side = vec2(-dir.y, dir.x);
	vec3 w = wave_band(p, dir, 0.224, 0.54, 0.0);
	if (still < 0.5) {
		// Segunda harmônica presa à fase dominante de Ocean._regional_wave.
		float clock = ocean_time < 0.0 ? TIME : ocean_time;
		float a = dot(p, dir) * 0.224 - clock * sqrt(9.81 * 0.224);
		w += 0.065 * (0.135 + 0.87 * cv_weather.w) * vec3(-cos(2.0 * a), 0.448 * sin(2.0 * a) * dir);
	}
	w += wave_band(p, dir * 0.8 + side * 0.6, 0.359, 0.28, 2.76);
	w += wave_band(p, dir * 0.6 - side * 0.8, 0.55, 0.18, 5.21);
	return w;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// As malhas de rios e lagos têm as cotas da margem e do leito.
	// No mar, desloca apenas comprimentos resolvidos pela grade próxima.
	if (still < 0.5) {
		float gain = 1.0 - smoothstep(3.0, 10.0, UV.y);
		float height = tide;
		if (gain > 0.0) height += waves(wpos.xz).x * (0.135 + 0.87 * cv_weather.w) * gain;
		if (hole.z > hole.x) height *= smoothstep(11.0, 44.0, -shore_window(wpos.xz));
		VERTEX.y += height;
		wpos.y += height;
	}
}

void fragment() {
	float px = length(fwidth(wpos.xz));
	if (hole.z > hole.x && shore_window(wpos.xz) >= 0.0) discard;
	float t = ocean_time < 0.0 ? TIME : ocean_time;
	vec2 p = wpos.xz;
	vec2 fp = p;
	float coverage = 1.0;
	float storm = cv_weather.w;
	float rain = cv_weather.x;
	float bank = 1000.0;
	if (flow > 0.0) {
		bank = max(UV2.x - abs(UV.x), 0.0);
		coverage = smoothstep(0.0, 1.0, UV2.y) * smoothstep(0.0, min(1.5, UV2.x * 0.4), bank);
		if (coverage < 0.001) discard;
		fp = vec2(UV.x, UV.y - t * flow);
	}
	float detail = 1.0 - smoothstep(0.23, 1.45, px);
	vec3 swell = waves(p);
	vec2 slope = swell.yz * mix(0.135 + storm * 0.87, 0.044 + storm * 0.36, still);
	vec2 drift = cv_breeze.xy * t;
	float white = 0.5;
	if (detail > 0.001) {
		// Marolas menores acompanham o vento, mesmo com rio em sentido oposto.
		vec3 chop = cv_water_noise(p * 0.76 - drift * 0.92);
		white = chop.x;
		slope += chop.yz * (0.066 + storm * 0.135) * detail;
		if (cv_weather.z > 0.5 && px < 0.32) {
			slope += cv_water_noise(p * 2.96 - drift * 1.72).yz * (0.039 + 0.07 * storm) * (1.0 - smoothstep(0.09, 0.32, px));
		}
		slope += cv_ripples(p, px, TIME, rain) * 0.31;
	}
	vec3 nw = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize(mat3(VIEW_MATRIX) * nw);

	// espessura da água até o fundo
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vp.xyz /= vp.w;
	float thick = max(-vp.z + VERTEX.z, 0.0);
	float depth = max(wpos.y - (INV_VIEW_MATRIX * vec4(vp.xyz, 1.0)).y, 0.0);
	float edge_n = cv_water_noise(fp * 0.67 - drift * 0.25).x;
	float eddy = 1.0 - smoothstep(0.0, 2.8, bank);
	float mud = cv_sediment(depth, storm, still, flow, eddy, edge_n);
	float k = 1.0 - exp(-depth * depth_scale * (1.0 + murk * 3.0));
	vec3 col = cv_storm_color(mix(shallow.rgb, deep.rgb, k), mud, storm, k, still);
	vec2 refr = SCREEN_UV + NORMAL.xy * 0.012 * (1.0 - k) * detail * smoothstep(0.02, 0.45, thick);
	vec3 under = textureLod(screen_tex, refr, 0.0).rgb;
	if (still < 0.5) {
		// Mesma absorção por canal e distância óptica da praia de Porto Aurora.
		float path = depth * 1.3;
		vec3 trans = exp(-path * vec3(0.46, 0.12, 0.10));
		col = mix(col, under * trans, exp(-path * (0.42 + mud * 1.25)));
	} else {
		float clear = (1.0 - k) * (1.0 - murk * 0.85) * (1.0 - mud);
		col = mix(col, under * mix(vec3(1.0), shallow.rgb * 1.25, 0.6), clamp(clear, 0.0, 1.0));
	}

	// reflexo do céu: mais forte de lado (Fresnel), quase nada olhando de cima
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 sky = sky_color.rgb * mix(vec3(1.0), vec3(0.62, 0.56, 0.52), storm);
	sky *= 1.0 - 0.87 * cv_night;
	col = mix(col, sky, clamp(fres * 0.64 + 0.034, 0.0, 0.62));

	// A margem avança e recua com a série, deixando uma renda de espuma.
	float wash = 0.64 + edge_n * 0.64 + swell.x * 0.35;
	float reach = mix(0.84, 0.28, still) * (1.0 + storm * 0.8);
	float shore = 1.0 - smoothstep(0.0, reach * wash, thick);
	float bubbles = 0.5;
	if (detail > 0.001 && shore > 0.001) {
		bubbles = smoothstep(0.34, 0.74, cv_water_noise(fp * 3.1 - drift * 0.48).x);
	}
	float foam = shore * (0.22 + 0.61 * bubbles);
	if (still < 0.5) {
		foam *= mix(0.28, 1.0, smoothstep(0.27, 0.73, edge_n + 0.14 * swell.x));
		float crest = smoothstep(0.47 - storm * 0.21, 0.84, swell.x + (white - 0.5) * 0.46);
		float patches = cv_water_noise(p * 0.074 - drift * 0.09).x;
		foam += crest * smoothstep(0.43 - storm * 0.24, 0.69, patches) * (0.44 + 0.48 * storm);
	} else {
		// Vento sobre o espelho do lago e remoinhos alvos nas margens.
		foam += smoothstep(0.65, 0.95, white) * storm * storm * 0.32;
	}
	if (flow > 0.0 && detail > 0.001) {
		float streak = smoothstep(0.61 - storm * 0.15, 0.9, cv_water_noise(fp * vec2(1.35, 0.135)).x);
		// Acúmulo de espuma nos cotovelos da margem depois da chuva.
		float curl = eddy * smoothstep(0.42, 0.81, edge_n) * (0.22 + 0.48 * cv_weather.y);
		foam += (streak * (0.19 + 0.37 * storm + 0.37 * eddy) + curl) * detail;
	}
	foam += cv_contact(thick, storm, bubbles) * (1.0 - 0.65 * still);
	foam += cv_wake_foam(p) * (0.55 + 0.38 * white);
	foam = clamp(foam, 0.0, 1.0);
	col = mix(col, foam_color.rgb, foam);

	ALBEDO = col;
	ROUGHNESS = mix(mix(0.086, 0.065, still) + 0.1 * storm + 0.044 * rain, 0.62, foam);
	SPECULAR = 0.55;
	ALPHA = still < 0.5 ? smoothstep(0.0, 0.12, thick) : coverage * clamp(0.62 + k * 0.38 + murk * 0.35 + mud * 0.28 + foam * 0.3, 0.0, 1.0);
}
