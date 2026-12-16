shader_type spatial;
// Mar: ondas suaves, cor pela profundidade (lê o buffer de profundidade), espuma na beira e
// brilho do sol. Fica num plano; o fundo de areia desce por baixo dele.
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 shallow : source_color = vec4(0.36, 0.78, 0.74, 1.0);
uniform vec4 deep : source_color = vec4(0.05, 0.26, 0.38, 1.0);
uniform vec4 foam_color : source_color = vec4(0.95, 0.97, 0.95, 1.0);
uniform float depth_scale = 0.55;

varying vec3 wpos;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), u.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), u.x), u.y);
}

float waves(vec2 p, float t) {
	float w = 0.0;
	w += sin(p.y * 0.35 + t * 1.1) * 0.5;
	w += sin(p.x * 0.21 + p.y * 0.17 + t * 0.8) * 0.35;
	w += (vn(p * 0.9 + vec2(t * 0.35, t * 0.2)) - 0.5) * 0.6;
	w += (vn(p * 2.7 - vec2(t * 0.5, -t * 0.3)) - 0.5) * 0.25;
	return w;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += waves(wpos.xz, TIME) * 0.08;
}

void fragment() {
	float t = TIME;
	float e = 0.15;
	float h0 = waves(wpos.xz, t);
	float hx = waves(wpos.xz + vec2(e, 0.0), t);
	float hz = waves(wpos.xz + vec2(0.0, e), t);
	vec3 nw = normalize(vec3(-(hx - h0) / e * 0.18, 1.0, -(hz - h0) / e * 0.18));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vp.xyz /= vp.w;
	float floor_dist = -vp.z;
	float surf_dist = -VERTEX.z;
	float thick = max(floor_dist - surf_dist, 0.0);
	float k = 1.0 - exp(-thick * depth_scale);
	vec3 col = mix(shallow.rgb, deep.rgb, k);
	vec2 refr = SCREEN_UV + nw.xz * 0.012 * (1.0 - k);
	vec3 under = textureLod(screen_tex, refr, 0.0).rgb;
	col = mix(under * shallow.rgb * 1.3, col, clamp(k * 1.4 + 0.15, 0.0, 1.0));
	float foam_line = 1.0 - smoothstep(0.0, 0.55, thick);
	float foam_n = vn(wpos.xz * 2.2 + vec2(t * 0.6, t * 0.4));
	float foam = clamp(foam_line * (0.55 + foam_n * 0.9), 0.0, 1.0);
	foam += smoothstep(0.62, 0.8, h0 * 0.5 + 0.5) * 0.25 * vn(wpos.xz * 1.3 - t * 0.2);
	col = mix(col, foam_color.rgb, clamp(foam, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = mix(0.06, 0.6, clamp(foam, 0.0, 1.0));
	SPECULAR = 0.6;
	ALPHA = clamp(0.72 + k * 0.28 + foam * 0.3, 0.0, 1.0);
}
