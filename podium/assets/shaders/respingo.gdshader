shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap;
// Respingo dos esportes: gota fina esticada no rumo da queda e, a cada cinco, um tufo de água batida.
// Serve a qualquer ParticleProcessMaterial com o eixo Y alinhado à velocidade.
uniform sampler2D atlas : filter_linear_mipmap;
uniform vec3 cor : source_color = vec3(0.93, 0.97, 1.0);
uniform float grossura = 1.0;
uniform float tufos = 1.0;
varying float vida;
varying flat float quadro;
varying flat float tufo;
varying float some;

void vertex() {
	vida = INSTANCE_CUSTOM.y;
	tufo = INSTANCE_ID % 5 == 0 ? tufos : 0.0;
	quadro = float((INSTANCE_ID * 7) % 16);
	float sc = max(length(MODEL_MATRIX[0].xyz), 0.0001);
	vec3 eixo = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz / max(length(MODEL_MATRIX[1].xyz), 0.0001), 0.0)).xyz;
	vec4 o = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	MODELVIEW_MATRIX = mat4(1.0);
	some = 1.0;
	if (tufo < 0.01) {
		vec2 d = length(eixo.xy) > 0.05 ? normalize(eixo.xy) : vec2(0.0, 1.0);
		float larg = (0.0035 + 0.0085 * sc * sc) * grossura;
		float minimo = -o.z * 0.0010;
		some = clamp(larg / minimo, 0.15, 1.0);
		larg = max(larg, minimo);
		VERTEX = o.xyz + vec3(d * VERTEX.y * (larg * 1.4 + 0.040 * sc * length(eixo.xy)) + vec2(-d.y, d.x) * VERTEX.x * larg, 0.0);
	} else {
		float a = float(INSTANCE_ID) * 2.399;
		float tam = sc * (0.16 + 0.42 * sqrt(vida)) * grossura;
		VERTEX = o.xyz + vec3(mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * tam, 0.0);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.7));
}

void fragment() {
	float a;
	if (tufo < 0.01) {
		vec2 q = UV * 2.0 - 1.0;
		a = clamp(1.0 - dot(q, q), 0.0, 1.0) * 0.9 * (1.0 - vida * vida * vida);
	} else {
		a = texture(atlas, (vec2(mod(quadro, 4.0), floor(quadro / 4.0)) + clamp(UV, 0.01, 0.99)) * 0.25).r;
		float l = 0.06 + vida * 0.6;
		a = max(a - l, 0.0) / (1.0 - l) * 0.75 * (1.0 - vida) * tufo;
	}
	ALBEDO = cor * COLOR.rgb;
	ROUGHNESS = 0.35;
	SPECULAR = 0.5;
	BACKLIGHT = vec3(0.45);
	ALPHA = clamp(a * some * max(COLOR.a, 0.25), 0.0, 1.0);
}
