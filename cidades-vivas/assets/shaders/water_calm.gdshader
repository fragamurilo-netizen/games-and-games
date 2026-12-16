shader_type spatial;
// Água parada ou de correnteza mansa (rios, lagos, represas do mapa de Costa Verde): quase sem
// onda, cor pela profundidade (buffer de profundidade), espuma fina na beira, reflexo do céu
// pelo ângulo de visão (Fresnel) e leve correnteza no sentido do rio (UV.y = metros ao longo).
// O mar fica com water.gdshader; este é só para água interior.
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

global uniform float cv_night;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 shallow : source_color = vec4(0.32, 0.52, 0.42, 1.0);
uniform vec4 deep : source_color = vec4(0.08, 0.2, 0.18, 1.0);
uniform vec4 foam_color : source_color = vec4(0.9, 0.9, 0.84, 1.0);
uniform vec4 sky_day : source_color = vec4(0.62, 0.76, 0.86, 1.0);
uniform vec4 sky_night : source_color = vec4(0.06, 0.09, 0.15, 1.0);
uniform float depth_scale = 0.7;
uniform float flow = 0.0;        // m/s da correnteza (0 = lago)
uniform float murk = 0.0;        // 0 transparente .. 1 barrento (não deixa ver o fundo)

varying vec3 wpos;
varying vec2 flow_uv;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), u.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), u.x), u.y);
}

float ripples(vec2 p, float t) {
	// marolas pequenas: ruído que desliza com a correnteza e um pouco de vento
	float w = (vn(p * 0.55 + vec2(t * 0.11, t * 0.07)) - 0.5) * 0.8;
	w += (vn(p * 1.7 - vec2(t * 0.23, -t * 0.13)) - 0.5) * 0.35;
	w += (vn(p * 4.1 + vec2(-t * 0.31, t * 0.29)) - 0.5) * 0.12;
	return w;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flow_uv = UV;
}

void fragment() {
	float t = TIME;
	// coordenadas que andam com o rio (UV.y ao longo, UV.x de lado); lago usa o mundo
	vec2 p = mix(wpos.xz, vec2(flow_uv.x, flow_uv.y - t * flow), step(0.001, flow));
	float e = 0.2;
	float h0 = ripples(p, t);
	float hx = ripples(p + vec2(e, 0.0), t);
	float hz = ripples(p + vec2(0.0, e), t);
	vec3 nw = normalize(vec3(-(hx - h0) / e * 0.07, 1.0, -(hz - h0) / e * 0.07));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vp.xyz /= vp.w;
	float thick = max(-vp.z + VERTEX.z, 0.0);
	float k = 1.0 - exp(-thick * depth_scale * (1.0 + murk * 3.0));
	vec3 col = mix(shallow.rgb, deep.rgb, k);
	vec2 refr = SCREEN_UV + nw.xz * 0.008 * (1.0 - k);
	vec3 under = textureLod(screen_tex, refr, 0.0).rgb;
	col = mix(under * shallow.rgb * 1.4, col, clamp(k * 1.3 + 0.2 + murk * 0.5, 0.0, 1.0));
	// reflexo do céu: mais forte olhando rasante
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 sky = mix(sky_day.rgb, sky_night.rgb, cv_night);
	col = mix(col, sky, clamp(0.12 + fres * 0.6, 0.0, 0.7));
	// espuma fina na beira e riscos de correnteza
	float edge = 1.0 - smoothstep(0.0, 0.35, thick);
	float foam_n = vn(p * 1.8 + vec2(t * 0.3, -t * 0.2));
	float foam = edge * (0.35 + foam_n * 0.6);
	foam += flow * 0.12 * smoothstep(0.86, 0.97, vn(vec2(p.x * 0.5, p.y * 0.08)));
	col = mix(col, foam_color.rgb, clamp(foam, 0.0, 0.85));
	ALBEDO = col;
	ROUGHNESS = mix(0.05, 0.5, clamp(foam, 0.0, 1.0));
	SPECULAR = 0.55;
	ALPHA = clamp(0.78 + k * 0.22 + foam * 0.3 + murk * 0.2, 0.0, 1.0);
}
