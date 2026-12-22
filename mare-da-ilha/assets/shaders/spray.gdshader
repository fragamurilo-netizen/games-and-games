shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D atlas : filter_linear_mipmap;
uniform sampler2D prof : hint_depth_texture, filter_nearest;
uniform bool nevoa = false;
uniform float opaco = 0.75;
uniform float cresce = 1.8;
uniform vec3 sol_dir;
varying float vida; varying float quadro;
void vertex() {
	vida = INSTANCE_CUSTOM.y; quadro = INSTANCE_CUSTOM.x;
	float tam = INSTANCE_CUSTOM.z * (0.45 + cresce * sqrt(vida));
	float a = nevoa ? INSTANCE_CUSTOM.w : (INSTANCE_CUSTOM.w - 3.14) * 0.25; float c = cos(a), s = sin(a);
	vec2 v = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy * tam;
	vec4 o = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = o.xyz + vec3(v, 0.0);
	NORMAL = normalize(vec3(v * 0.8, 1.0));
	if (mod(quadro, 2.0) > 0.5) UV.x = 1.0 - UV.x;
}
void fragment() {
	float a = nevoa ? texture(atlas, UV).r : texture(atlas, (vec2(mod(quadro, 4.0), floor(quadro / 4.0)) + clamp(UV, 0.01, 0.99)) * 0.25).r;
	float limiar = vida * (nevoa ? 0.1 : 0.45);
	a = max(a - limiar, 0.0) / (1.0 - limiar);
	float d = textureLod(prof, SCREEN_UV, 0.0).r; vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float suave = clamp((-w.z / w.w + VERTEX.z) / 0.6, 0.0, 1.0) * smoothstep(0.6, 3.2, -VERTEX.z);
	ALBEDO = vec3(0.93, 0.95, 0.96);
	vec3 L = normalize((VIEW_MATRIX * vec4(sol_dir, 0.0)).xyz);
	BACKLIGHT = vec3(0.55);
	ALPHA = a * opaco * suave * smoothstep(0.0, 0.06, vida) * (1.0 - vida * vida);
	ROUGHNESS = 1.0;
}
