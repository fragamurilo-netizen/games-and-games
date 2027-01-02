shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, depth_draw_never, shadows_disabled;
#include "cor_saida.gdshaderinc"

// O molde já tem duas faixas por olho. A curvatura dos cílios acompanha
// a abertura, o piscar e a pressão da pálpebra pelas formas da própria face.
uniform vec4 tint : source_color, color_conversion_disabled = vec4(.07,.04,.03,1.);
uniform float fullness = .5;
uniform float dm = .44;
uniform vec2 lift = vec2(0.); // quanto cada pálpebra subiu além do repouso: direita e esquerda

void vertex() {
	// A pálpebra de cada rosto tem um volume, e a raiz da faixa some dentro dela: um milímetro e meio para o lado da câmera.
	// Com o olho arregalado a beira entra por baixo da dobra: a raiz some ali e o fio aponta para a frente, não para cima.
	float open_k = (CUSTOM0.z > 0. ? lift.x : lift.y) * step(.041, UV.y);
	float out_k = clamp((CUSTOM0.x - 1.385) / .055, 0., 1.);
	VERTEX.y -= dm * open_k * (.020 + .050 * out_k);
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.)).xyz;
	VERTEX -= normalize(VERTEX) * .006 * dm;
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
}

float lash_luck(float i) {
	return fract(sin(i * 12.9898 + 4.1414) * 43758.5453);
}

void fragment() {
	bool top = UV.y > .041;
	float u = abs(UV.x - .70825);
	float side = (u - .023) * 50.;
	float edge = abs(side);
	// A base das faixas no UV do molde sobe mais no canto externo.
	// A espessura também varia. Normalizar raiz e ponta separadamente
	// evita fios interrompidos no meio da pálpebra ao fechar o olho.
	float slope = side - .20;
	float start = top ? .06232 + .0032*side + side*side*mix(.009,.013,step(.0,side))
		: .02444 - .009 * slope*slope;
	float tip = top ? .05293 + .0059*(side - .064)*(side - .064)
		: .03294 - .0053*slope*slope;
	float v = (UV.y - start) / (tip - start);
	// Fios curtos no canto interno, mais compridos no de fora, e em dois ou três por tufo. Duas fileiras desencontradas:
	// de longe elas se fundem numa franja, que é o que se vê do cílio na transmissão.
	// O cílio de verdade cobre meia pálpebra de frente, e some antes do canto: comprido até lá ele virava boneca e gancho.
	float reach = smoothstep(-1.02, -.35, side) * (1. - smoothstep(.70, .96, side));
	float veil = 0.;
	float shaft = 0.;
	float aa = fwidth(side) * (top ? 38. : 30.);
	for (int row = 0; row < 2; row++) {
		float many = top ? 38. : 30.;
		float x = side * many + float(row) * .47;
		float lean = mix(-.35, 1.5, smoothstep(-.8, .9, side));
		float phase = x - v * v * lean - v * .30 * sin(x * 1.05 + float(row) * 2.);
		float id = floor(phase) + float(row) * 57.;
		float luck = lash_luck(id);
		float len = mix(.55, 1., luck) * reach * (top ? .36 + .30 * fullness : .24 + .18 * fullness);
		float grow = clamp(v / max(len, .01), 0., 1.);
		float half_w = (top ? mix(.15, .21, fullness) : .085) * (1. - smoothstep(.10, 1., grow));
		float gap = abs(fract(phase) - .5 - .22 * (luck - .5));
		float soft = max(aa * .75, .03);
		float k = (1. - smoothstep(half_w - soft * .5, half_w + soft, gap)) * step(v, len);
		// O fio mais fino que o ponto da imagem vira densidade.
		k = mix(k, 2.2 * half_w * step(v, len), smoothstep(.45, 1.1, aa));
		if (k > veil) { veil = k; shaft = luck; }
	}
	// A raiz dos fios juntos é uma linha escura na beira da pálpebra de cima; maquiada, ela engrossa.
	float line = top ? (1. - smoothstep(.02, .07 + .05 * fullness, v)) * smoothstep(-.10, -.02, v) * smoothstep(.96, .78, edge) : 0.;
	veil = max(veil * (top ? 1. : .62), line * (.55 + .35 * fullness));
	veil *= step(-.10, v) * step(edge, 1.02);
	if (veil < .03) discard;
	ALPHA = clamp(veil, 0., 1.);
	// O fio fino não devolve a luz como a pele: aceso de frente, o cílio loiro virava risco branco.
	ALBEDO = tint.rgb * (.55 + .25 * v + .18 * shaft) * (top ? 1. : .8);
	ROUGHNESS = .80;
	SPECULAR = .04;
	COR_SAIDA
}
