shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec3 iris_col : source_color = vec3(0.25, 0.14, 0.08);
#include "athlete_light.gdshaderinc"
#include "rosto.gdshaderinc"

float eh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float en(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(eh(i), eh(i + vec2(1, 0)), f.x), mix(eh(i + vec2(0, 1)), eh(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	rosto(VERTEX, NORMAL, TANGENT, CUSTOM2);
}

void fragment() {
	if (UV2.x > 9.0) {
		// dentes e língua: esmalte liso e claro, gengiva e língua úmidas
		bool tooth = COLOR.g > 0.5;
		ALBEDO = tooth ? vec3(0.83, 0.81, 0.74) : COLOR.rgb;
		ROUGHNESS = tooth ? 0.22 : 0.35;
		SPECULAR = 0.55;
	} else {
		float r = length(UV2);
		float ang = atan(UV2.y, UV2.x);
		// esclera: branco quebrado, rosada para os cantos, com veias finas
		vec3 c = mix(vec3(0.63, 0.62, 0.60), vec3(0.58, 0.44, 0.41), smoothstep(0.7, 1.6, r));
		float veins = smoothstep(0.55, 0.8, en(vec2(ang * 5.0, r * 1.6) + 7.0)) * smoothstep(0.5, 0.75, en(UV2 * 9.0 + 3.0));
		c = mix(c, vec3(0.72, 0.30, 0.27), veins * 0.30 * smoothstep(0.6, 1.2, r));
		// a íris ocupa um pouco mais do olho aberto: menos branco em volta, olhar menos arregalado
		r *= 0.93;
		// íris: fibras radiais, anel claro junto da pupila e anel escuro na borda
		float fib = en(vec2(ang * 9.0, r * 2.0)) * 0.55 + en(vec2(ang * 26.0, r * 6.0)) * 0.45;
		vec3 ic = iris_col * mix(1.75, 0.85, smoothstep(0.16, 0.5, r));
		ic *= 0.70 + 0.65 * fib;
		ic = mix(ic, iris_col * 2.1 + vec3(0.07, 0.05, 0.01), (1.0 - smoothstep(0.19, 0.30, r)) * 0.5);
		ic *= 1.0 - 0.78 * smoothstep(0.39, 0.52, r);
		c = mix(c, ic, 1.0 - smoothstep(0.49, 0.56, r));
		c = mix(c, vec3(0.010), 1.0 - smoothstep(0.155, 0.20, r));
		// sombra da pálpebra de cima
		c *= 1.0 - 0.58 * smoothstep(0.05, 0.75, UV2.y);
		c *= 1.0 - 0.22 * smoothstep(-0.3, -0.9, UV2.y);
		ALBEDO = c;
		ROUGHNESS = 0.05;
		SPECULAR = 0.75;
		// brilho da córnea: o reflexo do céu que dá vida ao olhar
		float hl = 1.0 - smoothstep(0.045, 0.085, length((UV2 - vec2(-0.17, 0.19)) * vec2(1.0, 1.25)));
		hl += 0.45 * (1.0 - smoothstep(0.02, 0.05, length(UV2 - vec2(0.19, -0.15))));
		EMISSION = vec3(0.95, 0.97, 1.0) * hl * 0.6 * (1.0 - smoothstep(0.5, 0.8, r));
	}
}
