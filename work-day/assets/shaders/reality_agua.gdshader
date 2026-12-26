shader_type spatial;
// Água da piscina: ondas em várias escalas, refração da tela, absorção pela profundidade,
// fresnel com a cor do céu, faixa molhada na borda e brilho das luzes subaquáticas à noite.
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx, shadows_disabled;
global uniform float cv_night;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D fundo : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ceu : source_color = vec3(0.55, 0.74, 0.92);
uniform vec3 raso : source_color = vec3(0.28, 0.78, 0.80);
uniform vec3 luz_noite : source_color = vec3(0.05, 0.62, 0.86);
uniform float agito = 1.0;
varying vec3 w;

vec2 onda(vec2 p, vec2 d, float k, float sp, float a) {
	float f = dot(p, d) * k + TIME * sp;
	return d * k * a * cos(f + 0.6 * sin(f * 0.5));
}

vec2 grad(vec2 p) {
	vec2 q = p + 0.22 * vec2(sin(p.y * 1.7 + TIME * 0.7), cos(p.x * 1.5 - TIME * 0.6));
	vec2 g = onda(q, normalize(vec2(1.0, 0.35)), 2.3, 1.1, 0.0085);
	g += onda(q, normalize(vec2(-0.4, 1.0)), 3.9, 1.7, 0.0050);
	g += onda(q, normalize(vec2(0.8, -0.7)), 7.3, 2.3, 0.0025);
	g += onda(q, normalize(vec2(-0.9, -0.3)), 13.0, 3.3, 0.0013);
	g += onda(q, normalize(vec2(0.2, 1.0)), 23.0, 4.4, 0.0006);
	return g * agito;
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = grad(w.xz);
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec2 suv = SCREEN_UV + g * 0.10 / max(1.0, -VERTEX.z * 0.25);
	float d = textureLod(fundo, suv, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, d, 1.0);
	float esp = (-v.z / v.w) - (-VERTEX.z);
	if (esp < 0.0) {
		suv = SCREEN_UV;
		d = textureLod(fundo, suv, 0.0).r;
		v = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, d, 1.0);
		esp = max(0.0, (-v.z / v.w) - (-VERTEX.z));
	}
	vec3 baixo = textureLod(tela, suv, 0.0).rgb;
	vec3 trans = exp(-esp * vec3(0.50, 0.075, 0.05));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
	vec3 corpo = baixo * trans + raso * (1.0 - trans.r) * mix(0.16, 0.012, cv_night);
	corpo += luz_noite * cv_night * (1.0 - exp(-esp * 0.7)) * 0.30;
	ALBEDO = vec3(0.0);
	METALLIC = 0.0;
	ROUGHNESS = 0.045;
	SPECULAR = 0.55;
	EMISSION = corpo * (1.0 - fr) + ceu * fr * 0.55;
}
