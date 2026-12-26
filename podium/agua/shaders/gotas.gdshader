shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;
uniform sampler2D atlas : filter_linear_mipmap;
uniform vec3 sol_dir = vec3(0.3, 0.8, 0.3);
uniform vec3 sol_cor = vec3(1.0);
uniform vec3 ceu_cor = vec3(0.45, 0.55, 0.65);
varying float vida; varying float quadro; varying float some; varying float tufo;
void vertex() {
	vida = INSTANCE_CUSTOM.y; quadro = floor(INSTANCE_CUSTOM.x); tufo = step(0.25, fract(INSTANCE_CUSTOM.x));
	vec4 o = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	MODELVIEW_MATRIX = mat4(1.0); some = 1.0;
	if (tufo < 0.5) {
		vec3 vv = (VIEW_MATRIX * vec4((COLOR.rgb - 0.5) * 20.0, 0.0)).xyz;
		vec2 dir = length(vv.xy) > 0.01 ? normalize(vv.xy) : vec2(0.0, 1.0);
		float larg = INSTANCE_CUSTOM.z, minimo = -o.z * 0.0010;
		some = clamp(larg / minimo, 0.12, 1.0); larg = max(larg, minimo);
		VERTEX = o.xyz + vec3(dir * VERTEX.y * (larg + length(vv.xy) * 0.008) + vec2(-dir.y, dir.x) * VERTEX.x * larg, 0.0);
	} else {
		float tam = INSTANCE_CUSTOM.z * (0.6 + 1.5 * sqrt(vida)), c = cos(INSTANCE_CUSTOM.w), s = sin(INSTANCE_CUSTOM.w);
		VERTEX = o.xyz + vec3(mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy * tam, 0.0);
	}
}
void fragment() {
	float a;
	if (tufo < 0.5) { vec2 q = UV * 2.0 - 1.0; a = clamp(1.0 - dot(q, q), 0.0, 1.0); }
	else { a = texture(atlas, (vec2(mod(floor(quadro + 0.5), 4.0), floor((quadro + 0.5) / 4.0)) + clamp(UV, 0.01, 0.99)) * 0.25).r; float l = 0.08 + vida * 0.6; a = max(a - l, 0.0) / (1.0 - l); }
	vec3 olha = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), L = normalize(sol_dir);
	float mu = dot(-olha, L);
	ALBEDO = sol_cor * clamp(L.y + 0.2, 0.0, 1.0) * (0.62 + 0.38 * mu * mu + 1.2 * pow(clamp(mu, 0.0, 1.0), 8.0)) + ceu_cor * 0.55;
	ALPHA = clamp(a * some * (tufo < 0.5 ? 0.9 * (1.0 - vida * vida * vida) : 0.55 * (1.0 - vida)), 0.0, 1.0);
}
