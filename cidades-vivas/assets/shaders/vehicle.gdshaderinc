// Material único dos veículos (VehicleFold): todas as peças opacas de um carro (lataria, pneu,
// aro, frisos, plástico, cromado, faróis e lanternas) viram uma superfície só, desenhada de uma vez.
// Cor no vértice (sRGB), aspereza e metal no UV, verniz e luz no UV2 (UV2.y > 0: brilho próprio
// com essa força; -1: farol; -2: freio/lanterna; -3 e -4: seta esquerda e direita; -5: luz de ré).
// As setas piscam aqui mesmo, pelo TIME, sem custo por quadro no script. Freio e farol acendem por carro, com parâmetros
// por instância (sem material próprio por carro). Alfa abaixo de 0,5 indica granulado.
// Poeira por carro (instância "dirt", 0 = limpo): barro e pó na parte de baixo, em manchas, que
// tiram o brilho do verniz. As rodas giram e ficam sem (não recebem o parâmetro).

global uniform float cv_wet;
uniform vec3 head_color : source_color = vec3(1.0, 0.93, 0.8);
uniform vec3 brake_color : source_color = vec3(1.0, 0.08, 0.05);
uniform sampler2D flakes : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float flake_scale = 3.0;
instance uniform float head_energy = 0.0;
instance uniform float brake_energy = 0.3;
instance uniform float dirt = 0.0;
instance uniform vec4 signals = vec4(0.0); // seta esquerda, seta direita, ré, defasagem do pisca
instance uniform vec3 body_tint = vec3(1.0); // sRGB, como a pintura de vértice original

varying vec3 v_obj;
varying vec3 v_objn;
varying vec3 v_pos;

float vf_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vf_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(vf_hash(i), vf_hash(i + vec2(1.0, 0.0)), u.x), mix(vf_hash(i + vec2(0.0, 1.0)), vf_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec3 vf_srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	// As peças fixas têm alfa 0 ou 1. As pintáveis usam 0,25 ou 0,75 no
	// molde. Recuperar o granulado no vértice evita interpolar a marca.
	if (COLOR.a > 0.1 && COLOR.a < 0.9) {
		COLOR.rgb = body_tint;
		COLOR.a = step(0.5, COLOR.a);
	}
	COLOR.rgb = vf_srgb_to_linear(COLOR.rgb);
	v_obj = VERTEX * flake_scale;
	v_objn = NORMAL;
	v_pos = VERTEX;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	float rough = UV.x;
	float flake = 1.0 - COLOR.a;
	if (flake > 0.001) {
		vec3 w = abs(v_objn);
		w /= max(w.x + w.y + w.z, 1e-4);
		float f = texture(flakes, v_obj.zy).r * w.x + texture(flakes, v_obj.xz).r * w.y + texture(flakes, v_obj.xy).r * w.z;
		rough *= mix(1.0, f, flake);
	}
	float cc = UV2.x;
	if (dirt > 0.001) {
		// mais forte perto do chão (respingo de pneu e de poça), sobe em manchas pela lateral
		float low = 1.0 - smoothstep(0.06, 0.62 + 0.35 * dirt, v_pos.y);
		vec2 q = vec2(v_pos.z + v_pos.x * 0.6, v_pos.y * 2.2);
		float n = vf_noise(q * 3.1) * 0.65 + vf_noise(q * 9.0) * 0.35;
		float d = clamp(dirt * low * (0.35 + 1.3 * n), 0.0, 1.0);
		ALBEDO = mix(ALBEDO, vec3(0.28, 0.22, 0.16), d * 0.75);
		rough = mix(rough, 0.93, d);
		cc *= 1.0 - d;
	}
	// Verniz automotivo molhado. Só as superfícies expostas e envernizadas
	// recebem a película, sem polir bancos, pneus e plástico fosco.
	float wet = clamp(cv_wet, 0.0, 1.0) * cc;
	ROUGHNESS = mix(rough, rough * 0.64, wet);
	ALBEDO *= 1.0 - wet * 0.09;
	METALLIC = UV.y;
	CLEARCOAT = cc;
	CLEARCOAT_ROUGHNESS = mix(0.12, 0.05, wet);
	float e = UV2.y;
	vec3 em = vec3(0.0);
	if (e > 0.0) {
		em = COLOR.rgb * e;
	} else if (e < -4.5) {
		em = vec3(1.0, 0.98, 0.94) * signals.z * 2.2;
	} else if (e < -2.5) {
		float on = e < -3.5 ? signals.y : signals.x;
		em = vec3(1.0, 0.42, 0.03) * on * 3.4 * step(fract(TIME * 1.45 + signals.w), 0.5);
	} else if (e < -1.5) {
		em = brake_color * brake_energy;
	} else if (e < -0.5) {
		em = head_color * head_energy;
	}
	// Frisos prismáticos da lente, atenuados quando cabem em menos de dois pixels.
	if (e < -0.5) {
		float line = v_pos.y * 72.0;
		float resolved = 1.0 - smoothstep(0.14, 0.5, fwidth(line));
		float prism = resolved * cos(line * 6.2831853);
		ALBEDO *= 0.88 + prism * 0.12;
		ROUGHNESS = 0.15 + prism * 0.05;
		CLEARCOAT = 0.85;
		em *= 1.0 + prism * 0.18;
	}
	EMISSION = em;
}
