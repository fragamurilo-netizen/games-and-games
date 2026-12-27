shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;
// Água no ar. Luz calculada à mão: o conjunto dos respingos clareia no alto e do lado do sol e
// escurece embaixo, em vez de cada quadradinho parecer uma bola de algodão.
uniform sampler2D atlas : filter_linear_mipmap;
uniform sampler2D prof : hint_depth_texture, filter_nearest;
uniform int tipo = 0;             // 0 respingo, 1 névoa, 2 gota esticada pela velocidade
uniform float opaco = 0.75;
uniform float cresce = 1.8;
uniform float cb = 5.0;
uniform vec3 sol_dir = vec3(0.3, 0.5, -0.6);
uniform vec3 sol_cor = vec3(1.0);
uniform vec3 ceu_cor = vec3(0.45, 0.6, 0.8);
varying float vida; varying float quadro; varying float acaso; varying float alto; varying float some;
void vertex() {
	vida = INSTANCE_CUSTOM.y; quadro = floor(INSTANCE_CUSTOM.x); acaso = INSTANCE_CUSTOM.w / 6.283;
	vec3 V = (COLOR.rgb - 0.5) * 60.0;
	alto = COLOR.a;
	vec4 o = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	MODELVIEW_MATRIX = mat4(1.0);
	some = 1.0;
	if (tipo == 2) {
		// risco do obturador: velocidade relativa à onda (a câmera costuma ir junto com ela)
		vec3 vv = (VIEW_MATRIX * vec4(V - vec3(0.0, 0.0, cb * 0.7), 0.0)).xyz;
		vec2 dir = length(vv.xy) > 0.01 ? normalize(vv.xy) : vec2(0.0, 1.0);
		float larg = INSTANCE_CUSTOM.z;
		float minimo = -o.z * 0.0011;   // nunca menor que um pixel: perde força em vez de piscar
		some = clamp(larg / minimo, 0.12, 1.0); larg = max(larg, minimo);
		float comp = larg + length(vv.xy) * 0.006;
		VERTEX = o.xyz + vec3(dir * VERTEX.y * comp + vec2(-dir.y, dir.x) * VERTEX.x * larg, 0.0);
	} else {
		float tam = INSTANCE_CUSTOM.z * (0.45 + cresce * sqrt(vida));
		float a = tipo == 1 ? INSTANCE_CUSTOM.w : (INSTANCE_CUSTOM.w - 3.14) * 0.35; float c = cos(a), s = sin(a);
		VERTEX = o.xyz + vec3(mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy * tam, 0.0);
	}
	if (mod(quadro, 2.0) > 0.5) UV.x = 1.0 - UV.x;
}
void fragment() {
	float a;
	if (tipo == 2) { vec2 q = UV * 2.0 - 1.0; a = clamp(1.0 - dot(q, q), 0.0, 1.0); }
	else {
		a = tipo == 1 ? texture(atlas, UV).r : texture(atlas, (vec2(mod(floor(quadro + 0.5), 4.0), floor((quadro + 0.5) / 4.0)) + clamp(UV, 0.01, 0.99)) * 0.25).r;
		float limiar = tipo == 1 ? vida * 0.1 : 0.10 + vida * 0.55;
		a = max(a - limiar, 0.0) / (1.0 - limiar);
	}
	float d = textureLod(prof, SCREEN_UV, 0.0).r; vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, d), 1.0);
	float suave = clamp((-w.z / w.w + VERTEX.z) / (tipo == 2 ? 0.1 : 0.7), 0.0, 1.0) * smoothstep(tipo == 2 ? 0.2 : 0.6, tipo == 2 ? 0.8 : 3.2, -VERTEX.z);
	vec3 olha = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 L = normalize(sol_dir);
	// luz: de frente reflete, de costas atravessa (borda acesa), embaixo só o azul do céu e da água
	float mu = dot(-olha, L);
	float fase_l = 0.62 + 0.38 * mu * mu + 1.5 * pow(clamp(mu, 0.0, 1.0), 8.0) * (1.0 - a * 0.6);
	float dens = tipo == 2 ? 0.0 : a;
	float sombra = mix(0.42, 1.0, clamp(alto * 0.85 + (acaso - 0.5) * 0.55 + (0.5 - UV.y) * 0.45, 0.0, 1.0));
	vec3 cor = sol_cor * 2.3 * clamp(L.y * 1.2 + 0.35, 0.0, 1.0) * fase_l * sombra + ceu_cor * vec3(0.95, 1.0, 1.02) * (0.6 + 0.4 * alto);
	cor *= mix(1.0, 0.82, dens * (1.0 - alto));
	ALBEDO = cor;
	ALPHA = clamp(a * opaco * some * suave * smoothstep(0.0, 0.06, vida) * (tipo == 2 ? 1.0 - vida * vida * vida : (1.0 - vida) * (1.0 + vida * 0.6)), 0.0, 1.0);
}
