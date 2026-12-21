shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Chão do bairro visto do alto: asfalto com faixas, travessias, meio-fio e calçada, tudo tirado da
// posição no mundo. À noite, poças de luz dos postes (cv_night).
global uniform float cv_night;
uniform vec2 center;
uniform vec2 first;     // meia distância até a primeira rua de cada eixo
uniform float pitch = 46.0;
uniform float road = 11.0;
varying vec3 at;

float rnd(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.103, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(rnd(i), rnd(i + vec2(1, 0)), f.x), mix(rnd(i + vec2(0, 1)), rnd(i + vec2(1, 1)), f.x), f.y);
}

// Distância com sinal até o eixo da rua mais próxima.
float lane(float v, float start) {
	float a = abs(v);
	if (a < start) {
		return (a - start) * sign(v);
	}
	return ((fract((a - start) / pitch + 0.5) - 0.5) * pitch) * sign(v);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz - center;
	vec2 d = vec2(lane(p.x, first.x), lane(p.y, first.y));
	vec2 a = abs(d);
	float w = max(fwidth(p.x), fwidth(p.y));
	float hw = road * 0.5;
	float in_x = 1.0 - smoothstep(hw - w, hw + w, a.x);
	float in_y = 1.0 - smoothstep(hw - w, hw + w, a.y);
	float street = max(in_x, in_y);
	float cross_ = in_x * in_y;
	float grain = soft(p * 1.7) * 0.5 + soft(p * 0.21) * 0.5;
	vec3 tar = mix(vec3(0.052, 0.055, 0.062), vec3(0.086, 0.088, 0.094), grain);
	// Remendos e trilha escura dos pneus.
	float along = in_x > in_y ? p.y : p.x;
	float off = in_x > in_y ? d.x : d.y;
	tar *= 1.0 - 0.18 * smoothstep(0.55, 0.0, abs(abs(abs(off) - 2.75) - 0.8));
	float paint = 0.0;
	float fade = 1.0 - smoothstep(0.5, 1.6, w);
	float free_ = street * (1.0 - cross_);
	float near = in_x > in_y ? a.y : a.x;          // até o cruzamento
	float body = step(hw + 4.6, near);
	paint += (1.0 - smoothstep(0.07, 0.07 + w, abs(abs(off) - 0.16))) * body;
	paint += (1.0 - smoothstep(0.06, 0.06 + w, abs(abs(off) - (hw - 0.55)))) * body * step(0.5, fract(along * 0.22)) * 0.55;
	float zebra = step(hw + 0.9, near) * step(near, hw + 3.6);
	paint += zebra * smoothstep(0.42, 0.52, abs(fract(off / 1.05) - 0.5) * 2.0);
	paint += step(hw + 4.1, near) * step(near, hw + 4.5) * step(0.0, off * sign(in_x > in_y ? d.y : -d.x));
	vec3 yellow = vec3(0.78, 0.53, 0.08);
	vec3 mark = zebra > 0.5 || abs(off) > 1.0 ? vec3(0.72, 0.71, 0.66) : yellow;
	vec3 col = mix(tar, mark, clamp(paint, 0.0, 1.0) * free_ * fade * 0.85);
	// Calçada em placas, com faixa clara do meio-fio.
	vec2 tile = fract(p * 0.55);
	float joint = 1.0 - smoothstep(0.02, 0.02 + w, min(min(tile.x, tile.y), min(1.0 - tile.x, 1.0 - tile.y)));
	vec3 walk = mix(vec3(0.33, 0.31, 0.28), vec3(0.43, 0.405, 0.365), soft(p * 0.5)) * (0.93 + 0.12 * rnd(floor(p * 0.55)));
	walk *= 1.0 - 0.3 * joint * (1.0 - smoothstep(0.2, 0.7, w));
	float curb = 1.0 - smoothstep(0.18, 0.18 + w, min(abs(a.x - hw), abs(a.y - hw)) - 0.1);
	walk = mix(walk, vec3(0.56, 0.55, 0.51), curb * 0.8);
	col = mix(walk, col, street);
	// Postes a cada 15 m nos dois lados.
	vec2 lamp = vec2(fract(p.y / 15.0) - 0.5, a.x - hw - 0.5) * vec2(15.0, 1.0);
	vec2 lamp2 = vec2(fract(p.x / 15.0) - 0.5, a.y - hw - 0.5) * vec2(15.0, 1.0);
	float pool = exp(-dot(lamp, lamp) * 0.045) + exp(-dot(lamp2, lamp2) * 0.045);
	ALBEDO = col;
	ROUGHNESS = mix(0.86, 0.7, street);
	SPECULAR = 0.3;
	EMISSION = col * vec3(1.0, 0.66, 0.33) * pool * cv_night * 5.5;
}
