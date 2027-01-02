// O rosto ponto por ponto (`fight_wounds.gd`): cada corte abre no lugar, no ângulo e no tamanho do golpe, e o sangue sai dele.
// Os caminhos continuam os assados em `skin_flow.gdshaderinc`. Quatro feridas têm caminho próprio; o corte usa o da mais
// próxima, puxado até onde ele está, e o filete volta à anatomia do rosto enquanto desce.
uniform float harmed = 0.; // 0 dispensa a conta inteira
uniform int cut_count = 0;
uniform vec4 cut_at[6]; // lugar no molde (z, y), ângulo e meio comprimento em cm
uniform vec4 cut_now[6]; // meia largura em cm, profundidade, rasgado/fatiado/esfolado, toalha
uniform vec4 cut_run[6]; // quanto correu em pé e deitado, quanto ainda está vivo, quanto correu antes da toalha
uniform vec4 cut_warp[6]; // puxão no mapa (u, v), ângulo do corte no rosto e caminho que ele usa
// Linhas: lado direito, lado esquerdo (sobrancelha, embaixo do olho, maçã, mandíbula) e meio (testa, nariz, boca, queixo).
uniform vec4 puffs[3];
uniform vec4 bruises[3];
uniform vec4 ripes[3];
uniform vec4 raws[3];
uniform vec2 eye_puff = vec2(0.); // volume em volta do olho direito e do esquerdo
uniform vec4 nose_now = vec4(0.); // desvio, quebrado, lábio aberto, sangue na boca
uniform vec4 nose_run = vec4(0.); // narina direita, esquerda, boca, quanto disso correu deitado
uniform float nose_live = 0.;
uniform vec4 limbs[2]; // direito e esquerdo: coxa, panturrilha, costela e antebraço

vec4 channel(float k) {
	return vec4(k < .5 ? 1. : 0., k > .5 && k < 1.5 ? 1. : 0., k > 1.5 && k < 2.5 ? 1. : 0., k > 2.5 ? 1. : 0.);
}

float film_at(float amount, float at, float soft) {
	float over = max(amount - at, 0.);
	float t = min(over / soft, 1.);
	return t * (2. - t) * (.46 + .54 * min(over / .50, 1.));
}
