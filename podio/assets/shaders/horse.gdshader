shader_type spatial;
// Pelo do cavalo. COLOR: r pontos escuros (canelas, focinho), g oclusão, b mancha branca (>0,5 cara; <0,5 canelas), a casco.
render_mode cull_back;
uniform vec4 coat : source_color = vec4(0.30, 0.13, 0.06, 1.0);
uniform vec4 belly : source_color = vec4(0.42, 0.22, 0.11, 1.0);
uniform vec4 points : source_color = vec4(0.03, 0.022, 0.02, 1.0);
uniform vec4 hoof : source_color = vec4(0.10, 0.085, 0.075, 1.0);
uniform float blaze = 0.0;          // mancha na cara 0..1
uniform float socks = 0.0;          // canelas brancas 0..1
uniform float dapple = 0.0;         // rodado do tordilho
uniform float sweat = 0.15;
uniform sampler2D pores : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 rp;
void vertex() { rp = CUSTOM0.xyz; }
#include "athlete_light.gdshaderinc"
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	float far = clamp(1.0 - fwidth(rp.y) * 90.0, 0.0, 1.0);
	float big = n3(rp * 5.0);
	float fib = n3(vec3(rp.x * 240.0, rp.y * 60.0, rp.z * 240.0));
	float under = smoothstep(1.22, 0.92, rp.y) * smoothstep(0.62, 0.80, rp.y);
	vec3 c = mix(coat.rgb, belly.rgb, clamp(under * 0.7 + (big - 0.5) * 0.35, 0.0, 1.0));
	if (dapple > 0.0) {
		float d = (0.35 + 0.65 * smoothstep(0.40, 0.75, n3(rp * 34.0))) * smoothstep(0.7, 1.0, rp.y) * (0.55 + 0.45 * big);
		c = mix(c, belly.rgb, d * dapple);
	}
	float jag = (n3(rp * 60.0) - 0.5) * 0.30;
	c = mix(c, points.rgb, smoothstep(0.25, 0.75, COLOR.r + jag * step(0.02, COLOR.r)));
	float fc = clamp((COLOR.b - 0.5) * 2.0, 0.0, 1.0) * step(0.6, rp.y);
	float sk = clamp(COLOR.b * 2.0, 0.0, 1.0) * step(rp.y, 0.6);
	vec3 white = vec3(0.80, 0.77, 0.72);
	c = mix(c, white, smoothstep(0.35, 0.65, fc + jag) * blaze);
	c = mix(c, white, smoothstep(0.35, 0.65, sk + jag) * socks);
	c *= 0.90 + 0.20 * mix(0.5, fib, far);
	float hf = smoothstep(0.4, 0.6, COLOR.a);
	vec3 hc = mix(hoof.rgb, vec3(0.42, 0.34, 0.26), socks * 0.5) * (0.85 + 0.3 * n3(vec3(rp.x * 20.0, rp.y * 200.0, rp.z * 20.0)));
	ALBEDO = mix(c, hc, hf);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(n3(rp * 38.0), n3(rp * 38.0 + 7.0), n3(rp * 38.0 + 19.0)) - 0.5, 0.0)).xyz * 0.10
		+ (VIEW_MATRIX * vec4(vec3(fib, n3(rp * 200.0 + 3.0), fib) - 0.5, 0.0)).xyz * 0.12 * far);
	ROUGHNESS = mix(mix(0.50, 0.36, sweat), 0.32, hf) + (big - 0.5) * 0.12;
	SPECULAR = 0.40;
	RIM = 0.25 * (1.0 - hf);
	RIM_TINT = 0.7;
	AO = COLOR.g;
	AO_LIGHT_AFFECT = 0.45;
}
