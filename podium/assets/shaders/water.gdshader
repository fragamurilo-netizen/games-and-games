shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform vec3 deep : source_color = vec3(0.0, 0.22, 0.42);
uniform vec3 shallow : source_color = vec3(0.05, 0.55, 0.72);
uniform vec3 foam : source_color = vec3(0.95, 0.98, 1.0);
uniform float wave_h = 0.02;
uniform float wave_s = 1.0;
uniform float clarity = 0.75;     // 1 = fundo da piscina bem visível
uniform vec4 wakes[16];           // xz, força, raio
uniform int n_wakes = 0;
uniform vec2 flow = vec2(0.0);
uniform float chop = 0.0;
uniform sampler2D bottom : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform bool optical = false;
varying vec3 wp;

// Distância até a primeira superfície opaca na direção da câmera.
float water_depth(vec2 uv, mat4 inv, float z) {
	float raw = textureLod(depth_map,uv,0.).r;
	vec4 point = inv*vec4(uv*2.-1.,mix(CLIP_SPACE_FAR,1.,raw),1.);
	return clamp(-point.z/max(0.0001,point.w)+z,0.,18.);
}
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float waves(vec2 p, float t) {
	p = p * wave_s - flow * t * wave_s;
	float a = sin(p.x * 1.3 + p.y * 0.7 + t * 1.6) + sin(p.x * -0.9 + p.y * 1.7 + t * 1.9) * 0.8;
	a += sin(p.x * 3.1 + p.y * 2.3 - t * 2.7) * 0.35 + (n(p * 2.2 + t * 0.6) - 0.5) * 1.6 + (n(p * 5.1 - t * 0.9) - 0.5) * 0.8;
	return a * 0.4;
}
float wake(vec2 p) {
	float s = 0.0;
	for (int i = 0; i < n_wakes; i++) {
		float d = distance(p, wakes[i].xy);
		float r = d / max(wakes[i].w,0.01);
		float trail = 0.78 + 0.22*cos(16.0*r-TIME*7.3-float(i));
		s += wakes[i].z * (exp(-r*r)*trail + 0.075*exp(-r*0.66)*sin(17.*r-TIME*6.0));
	}
	return clamp(s,0.,1.65);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = wake(wp.xz);
	VERTEX.y += waves(wp.xz, TIME) * wave_h * (1.0 + w * 2.0) + w * 0.05 * sin(TIME * 9.0 + wp.x * 7.0 + wp.z * 5.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	float e = 0.04;
	float px = length(fwidth(p));
	float fade = clamp(1.3 - px * 1.8, 0.08, 1.0);
	float w = wake(p);
	float a = waves(p, TIME);
	float k = (0.05 + wave_h * 1.6 + w * 0.12) * fade / e;
	vec3 nn = normalize(vec3((a - waves(p + vec2(e, 0), TIME)) * k, 1.0, (a - waves(p + vec2(0, e), TIME)) * k));
	vec2 surface = p - flow * TIME;
	vec2 fine = vec2(n(surface*16.0 + vec2(TIME,-TIME)),n(surface*21.0-TIME*0.91))-0.5;
	nn.xz += fine*(0.036+0.12*w)*fade;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 c = mix(shallow, deep, clamp(0.35 + fr * 0.6 - a * 0.12, 0.0, 1.0));
	// rede de luz
	float ca = abs(sin(n(p * 1.7 + TIME * 0.25) * 9.0 + TIME * 0.4)) * abs(sin(n(p * 2.1 - TIME * 0.2 + 5.0) * 8.0));
	c += vec3(0.10, 0.18, 0.18) * pow(1.0 - ca, 6.0) * clarity * fade;
	float fo = smoothstep(0.35, 0.9, w * (0.5 + n(p * 9.0 + TIME * 1.5) * 0.9 + n(p * 23.0 - TIME) * 0.5));
	fo = max(fo, chop * smoothstep(0.62, 0.8, n(p * 0.7 * wave_s + TIME * 0.3) * 0.6 + a * 0.3 + n(p * 6.0) * 0.25));
	float bubbles = n(surface*68.0 + TIME*2.12);
	fo *= mix(1.0,0.45+smoothstep(0.25,0.81,bubbles)*0.70,fade);
	fo = clamp(fo,0.0,1.0);
	c = mix(c, foam, fo * 0.9);
	ALBEDO = c;
	ROUGHNESS = mix(0.08, 0.7, fo);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	float opacity = clamp(mix(1.0 - clarity * 0.62, 1.0, fr) + fo, 0.0, 1.0);
	if (optical && clarity > 0.02) {
		float depth = water_depth(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z);
		vec2 offset = (mat3(VIEW_MATRIX)*vec3(nn.x,0.,nn.z)).xy;
		vec2 sample_uv = clamp(SCREEN_UV-offset*min(0.044,0.09*depth)*fade,vec2(0.001),vec2(0.999));
		// Impede vazamento do nadador ou da borda da piscina sobre o fundo.
		float through = water_depth(sample_uv, INV_PROJECTION_MATRIX, VERTEX.z);
		sample_uv = mix(SCREEN_UV,sample_uv,smoothstep(0.015,0.16,through));
		vec3 floor_rgb = textureLod(bottom,sample_uv,0.).rgb;
		vec3 absorb = exp(-vec3(0.54,0.18,0.095)*depth*(1.28-clarity*0.67));
		vec3 trans = absorb * clarity * (1.-fr)*(1.-fo);
		// A faixa de luz junto à borda acompanha a ondulação e respeita a profundidade.
		float edge = 1.0-smoothstep(0.0,0.14,depth);
		float meniscus = edge*smoothstep(0.0,0.02,depth)*(1.0-fo);
		float caustic = pow(clamp(1.0-abs(2.0*ca-1.0),0.0,1.0),4.0)*fade;
		floor_rgb *= 1.0+0.21*caustic*smoothstep(0.07,0.62,depth);
		ROUGHNESS = mix(ROUGHNESS,0.16,meniscus);
		SPECULAR = 0.52+0.23*meniscus;
		trans = mix(trans,vec3(0.94),edge*(1.-fo));
		ALBEDO = c*(1.-trans);
		EMISSION = floor_rgb*trans*(0.98+0.26*pow(1.0-ca,7.)*fade);
		opacity = 1.0-0.64*edge;
	}
	ALPHA = opacity;
}
