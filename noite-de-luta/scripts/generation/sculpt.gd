class_name Sculpt
extends RefCounted
## As réguas do criador: o que o jogador mexe por cima do rosto e do corpo que o atleta já tem. No meio (0) ele é como
## nasceu; nas pontas (-1 e 1) vai bem além do que o sorteio do elenco alcança. Quem não foi editado não tem o campo e
## não passa por nenhuma destas contas.
##
## O corpo mora em `look.regua_corpo` e o rosto em `look.regua_rosto`, os dois como {régua: -1..1}. Cada régua puxa uma
## ou mais coisas, escritas no quarto campo como "tipo nome menor maior":
## - `alvo`: medida do corpo 3D em `HumanFrame.goal`, em vezes; vale também nos volumes do corpo desenhado.
## - `osso`: comprimento do esqueleto, em cabeças (ou em vezes, na cabeça, na mão e no pé).
## - `eixo`: soma ao campo de `face.anatomy`. `campo`: soma ao relevo de `HumanShape.sculpt`.
## - `forma`: forma da malha 3D antes das medidas. `perfil`: forma da cabeça 3D depois do retrato, que só é visto de frente.
## - `medida`: medida do retrato (`FaceBank.measures`), que a cabeça 3D acompanha. A ponta é um valor fixo, não uma soma:
##   quem já tem o olho grande não passa do maior olho que a malha aguenta.
## - `traco`: o mesmo no rosto desenhado do jogo. `marca`: o que não é forma (olheira, furo do queixo).

const FACE := "regua_rosto"
const BODY := "regua_corpo"

const BODY_ROWS := [
	["cabeca", "Tamanho da cabeça", "Proporções", "osso cabeca 0.87 1.15"],
	["pescoco_alto", "Comprimento do pescoço", "Proporções", "osso pescoco -0.085 0.10"],
	["tronco", "Comprimento do tronco", "Proporções", "osso tronco -0.27 0.27"],
	["braco_parte", "Braço e antebraço", "Proporções", "osso braco -0.048 0.048"],
	["perna_parte", "Coxa e canela", "Proporções", "osso perna -0.048 0.048"],
	["maos", "Tamanho das mãos", "Mãos e pés", "osso mao 0.82 1.25"],
	["palmas", "Largura das mãos", "Mãos e pés", "osso palma 0.86 1.18"],
	["dedos", "Comprimento dos dedos", "Mãos e pés", "forma hand-fingers-length -1 1, osso dedo 0.93 1.08"],
	["dedos_grossos", "Grossura dos dedos", "Mãos e pés", "forma hand-fingers-diameter -1.25 1.25"],
	["pes", "Tamanho dos pés", "Mãos e pés", "osso pe 0.84 1.22"],
	["pes_largos", "Largura dos pés", "Mãos e pés", "osso planta 0.86 1.2"],

	["ombros", "Largura dos ombros", "Ombros e peito", "alvo shoulder 0.83 1.24"],
	["queda", "Queda dos ombros", "Ombros e peito", "campo slope -2 2"],
	["trapezio", "Trapézio", "Ombros e peito", "campo girdle -1.2 1.5, alvo neck 0.98 1.05"],
	["deltoides", "Deltoides", "Ombros e peito", "eixo delts -0.5 0.9, forma upperarm-shoulder-muscle -0.8 1"],
	["pescoco", "Grossura do pescoço", "Ombros e peito", "alvo neck 0.80 1.32"],
	["peito_largo", "Largura do peito", "Ombros e peito", "alvo chest 0.86 1.15, alvo shoulder 0.98 1.05"],
	["peito_fundo", "Profundidade do peito", "Ombros e peito", "alvo chest_depth 0.84 1.20"],
	["peitoral", "Peitoral", "Ombros e peito", "forma torso-muscle-pectoral -1.2 1.5"],
	["dorsais", "Dorsais", "Ombros e peito", "forma torso-muscle-dorsi -1 1.1, campo dorsal -1.2 2.2, alvo chest 0.97 1.06"],
	["costas", "Relevo das costas", "Ombros e peito", "campo spine -1 1.8"],

	["cintura", "Cintura", "Cintura e quadril", "alvo waist 0.82 1.30, alvo hips 1 1.05"],
	["barriga", "Barriga", "Cintura e quadril", "alvo waist_depth 0.84 1.34, forma stomach-pregnant 0 0.16"],
	["cintura_alta", "Altura da cintura", "Cintura e quadril", "campo waist -1.4 1.4"],
	["abdomen", "Abdômen marcado", "Cintura e quadril", "forma stomach-tone -1.2 1.1, campo oblique -0.8 1.4"],
	["quadril", "Quadril", "Cintura e quadril", "alvo hips 0.85 1.17, alvo thigh 0.96 1.10"],
	["gluteos", "Glúteos", "Cintura e quadril", "forma buttocks-volume -1.2 1.5, alvo hips_depth 0.95 1.07"],

	["braco", "Braço", "Braços", "alvo arm 0.72 1.5"],
	["biceps", "Bíceps", "Braços", "eixo biceps -0.6 0.65, forma upperarm-muscle -0.6 0.8"],
	["pico", "Pico do bíceps", "Braços", "campo upper -2 2.2, eixo bicep_peak -0.1 0.1"],
	["triceps", "Tríceps", "Braços", "eixo triceps -0.7 1.1, campo arm -0.8 1.6"],
	["antebraco", "Antebraço", "Braços", "alvo forearm 0.78 1.28"],
	["punho", "Punho", "Braços", "eixo wrists -0.9 1.1, alvo wrist 0.86 1.18"],

	["coxa", "Coxa", "Pernas", "alvo thigh 0.76 1.38, alvo top 0.82 1.26"],
	["quadriceps", "Quadríceps", "Pernas", "eixo quads -0.5 0.42, campo quadriceps -1.2 1.5"],
	["posterior", "Posterior da coxa", "Pernas", "eixo hamstrings -0.5 0.8, campo posterior -1 2.4"],
	["joelhos", "Joelhos", "Pernas", "forma leg-valgus -1 1"],
	["panturrilha", "Panturrilha", "Pernas", "alvo calf 0.76 1.29"],
	["panturrilha_alta", "Altura da panturrilha", "Pernas", "campo lower -1.1 1.5, eixo calf_height -0.05 0.08"],
	["canela", "Relevo da canela", "Pernas", "campo shin -0.8 1.6"],
	["tornozelo", "Tornozelo", "Pernas", "eixo ankles -1 1.2, alvo ankle 0.87 1.17"],

	["definicao", "Definição", "Pele", "eixo cuts -1.6 1.6"],
	["veias", "Veias", "Pele", "eixo veins -1.6 1.6"],
]

const FACE_ROWS := [
	["rosto_larg", "Largura do rosto", "Rosto", "medida rosto_larg -2.7 2.7, traco fw -0.03 0.03"],
	["rosto_alt", "Comprimento do rosto", "Rosto", "medida rosto_alt -2.7 2.7, traco fh -0.02 0.022"],
	["testa_larg", "Largura da testa", "Rosto", "medida testa_larg -2.4 2.3, traco temple_width -0.14 0.14"],
	["testa_alt", "Altura da testa", "Rosto", "medida testa_alt -2.6 2.6, traco forehead -0.2 0.2"],
	["testa_reta", "Testa para a frente", "Rosto", "perfil forehead-nubian -0.3 0.4"],
	["malar_larg", "Maçãs do rosto", "Rosto", "medida malar_larg -3 3, traco cheek_w -0.13 0.13, traco cheekbone -0.35 0.35"],
	["malar_y", "Altura das maçãs", "Rosto", "medida malar_y -3 3, traco malar_height 0.03 -0.03"],
	["bochecha", "Bochechas", "Rosto", "medida bochecha -2.4 3, traco fat -0.2 0.4"],
	["papada", "Papada", "Rosto", "medida papada -1 3, perfil neck-double -0.3 1, traco fat 0 0.25"],
	["nuca", "Parte de trás da cabeça", "Rosto", "perfil head-back-scale-depth -1 1"],

	["olho_larg", "Largura dos olhos", "Olhos", "medida olho_larg -2 2.1, traco eye_w -0.045 0.05"],
	["olho_alt", "Abertura dos olhos", "Olhos", "medida olho_alt -2 3, traco eye_h -0.03 0.045"],
	["olho_dist", "Distância dos olhos", "Olhos", "medida olho_dist -1.9 2.1, traco eye_dx -0.06 0.065"],
	["olho_y", "Altura dos olhos", "Olhos", "medida olho_y 2.4 -2.3, traco eye_y 0.035 -0.035"],
	["olho_incl", "Inclinação dos olhos", "Olhos", "medida olho_incl -3 3, traco eye_tilt -0.06 0.07"],
	["canto", "Canto de dentro", "Olhos", "medida canto -3 3"],
	["palpebra", "Pálpebra de cima", "Olhos", "medida palpebra -3 2.4, traco lid -0.35 0.5"],
	["aperto", "Olhar apertado", "Olhos", "medida aperto -2 2.2, traco squint -0.4 0.9"],
	["olhos_fundos", "Olhos fundos", "Olhos", "perfil eye-push1 -1.4 1.4, perfil eye-push2 -1.4 1.4, traco deep -0.5 0.5"],
	["olheira", "Olheiras", "Olhos", "marca olheira 0 1, perfil eye-bag 0 1"],
	["sobr_y", "Altura da sobrancelha", "Olhos", "medida sobr_y -2.4 3, traco brow_raise -0.5 0.8"],
	["sobr_dist", "Distância das sobrancelhas", "Olhos", "medida sobr_dist -3 3, traco brow_gap -0.05 0.05"],
	["sobr_incl", "Inclinação da sobrancelha", "Olhos", "medida sobr_incl -3 3, traco brow_tilt -0.05 0.06"],
	["sobr_arco", "Arco da sobrancelha", "Olhos", "medida sobr_arco -3 3, traco brow_arch -0.035 0.045"],
	["sobr_esp", "Grossura da sobrancelha", "Olhos", "medida sobr_esp -3 3, traco brow_t -0.028 0.04"],

	["nariz_larg", "Largura do nariz", "Nariz", "medida nariz_larg -1.8 2.6, traco nose_w -0.05 0.08"],
	["nariz_y", "Comprimento do nariz", "Nariz", "medida nariz_y -2 2.5, traco nose_len -0.045 0.05"],
	["nariz_frente", "Nariz para a frente", "Nariz", "perfil nose-scale-depth -1 1.3"],
	["ponte_larg", "Largura da ponte", "Nariz", "medida ponte_larg -3 3, traco bridge_w -0.026 0.035"],
	["raiz", "Raiz do nariz", "Nariz", "perfil nose-greek -1 1"],
	["giba", "Osso do nariz", "Nariz", "medida giba -2 3, perfil nose-hump -0.6 1, traco nose_bump -0.5 1"],
	["ponta", "Ponta do nariz", "Nariz", "medida ponta -3 3, traco nose_tip -0.4 0.5"],
	["ponta_alta", "Ponta para cima", "Nariz", "perfil nose-point -0.4 1, traco nose_up -0.25 0.35"],
	["asa", "Altura das narinas", "Nariz", "medida asa -3 2.6, traco alar_slope -0.012 0.014"],
	["narinas", "Abertura das narinas", "Nariz", "perfil nose-flaring -1 1, perfil nose-nostrils-width -1 1"],
	["desvio", "Desvio do nariz", "Nariz", "medida desvio -2.1 2.1, traco nose_dx -0.08 0.08"],

	["boca_larg", "Largura da boca", "Boca", "medida boca_larg -2.7 3, traco mouth_w -0.07 0.08"],
	["boca_y", "Altura da boca", "Boca", "medida boca_y 2.3 -2.4, traco mouth_y 0.028 -0.028"],
	["labio_s", "Lábio de cima", "Boca", "medida labio_s -3 3, traco lip_u -0.02 0.028"],
	["labio_i", "Lábio de baixo", "Boca", "medida labio_i -3 3, traco lip_l -0.028 0.032"],
	["arco_cup", "Arco do lábio", "Boca", "medida arco_cup -3 3, traco bow -0.4 0.5"],
	["boca_frente", "Boca para a frente", "Boca", "perfil mouth-scale-depth -1 1"],
	["sorriso", "Cantos da boca", "Boca", "medida sorriso -2 2, traco smile -0.5 0.8"],
	["meio_sorriso", "Meio sorriso", "Boca", "medida meio_sorriso -2 2, traco smirk -0.7 0.7"],
	["covinhas", "Covinhas", "Boca", "perfil mouth-dimples 0 1"],

	["maxilar", "Maxilar", "Queixo", "medida maxilar -1.9 2.2, traco jaw -0.13 0.13"],
	["maxilar_y", "Ângulo do maxilar", "Queixo", "medida maxilar_y -2.8 2, traco jaw_v -0.08 0.08"],
	["queixo_larg", "Largura do queixo", "Queixo", "medida queixo_larg -3 3, traco chin_width -0.22 0.25"],
	["queixo_quad", "Queixo quadrado", "Queixo", "medida queixo_quad -2.4 1.9, traco chin_sq -0.5 1"],
	["queixo_y", "Comprimento do queixo", "Queixo", "medida queixo_y -2.2 2.3, traco chin_len -0.08 0.12"],
	["queixo_frente", "Queixo para a frente", "Queixo", "perfil chin-prominent -1 1, perfil chin-prognathism -0.6 0.6"],
	["queixo_lado", "Queixo para o lado", "Queixo", "medida queixo_lado -2.4 2.4, traco jaw_shift -0.025 0.025"],
	["furo", "Furo no queixo", "Queixo", "marca furo 0 1, perfil chin-cleft 0 1"],

	["orelha_tam", "Tamanho das orelhas", "Orelhas", "medida orelha_tam -3 3, traco ear -0.22 0.28"],
	["orelha_fora", "Orelhas de abano", "Orelhas", "medida orelha_fora -3 3, traco ear_out -0.2 0.5"],
	["orelha_lobulo", "Lóbulo", "Orelhas", "medida orelha_lobulo -3 3, traco lobe -0.5 0.5"],
]

## Traços que a ficha só escreve quando fogem do comum, com o valor de quem não tem.
const BLANK := {"lobe": 1.0, "lid": 0.0}
## O menor valor que o desenho aceita.
const LEAST := {"fat": 0.0, "lid": 0.0, "squint": 0.0, "brow_raise": -0.5, "nose_bump": 0.0, "ear_out": 0.0, "lobe": 0.0, "deep": 0.0,
	"brow_t": 0.014, "lip_u": 0.010, "lip_l": 0.014, "eye_h": 0.052, "bow": 0.0}

static var _index := {}
static var _lock := Mutex.new()


static func rows(part: String) -> Array:
	return BODY_ROWS if part == BODY else FACE_ROWS


## {régua: [[tipo, nome, menor, maior], ...]}, lido uma vez do texto das tabelas.
static func _effects(part: String) -> Dictionary:
	_lock.lock()
	if not _index.has(part):
		var all := {}
		for row: Array in rows(part):
			var list := []
			for it: String in String(row[3]).split(", "):
				var bit := it.split(" ")
				list.append([bit[0], bit[1], float(bit[2]), float(bit[3])])
			all[row[0]] = list
		_index[part] = all
	var out: Dictionary = _index[part]
	_lock.unlock()
	return out


## Só réguas que existem, dentro da faixa, sem as que estão no meio.
static func clean(raw: Variant, part: String) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		var known := _effects(part)
		for k: Variant in raw:
			if known.has(k) and (raw[k] is float or raw[k] is int):
				var v := snappedf(clampf(float(raw[k]), -1.0, 1.0), 0.001)
				if v != 0.0:
					out[k] = v
	return out


## Tudo o que as réguas de um campo do visual puxam, somado por tipo: {tipo: {nome: valor}}. Em `alvo` e nas partes do
## esqueleto contadas em vezes o valor é o fator; em `medida`, [ponta, quanto do caminho até ela]; nos outros, o que se soma.
static func pull(raw: Variant, part: String) -> Dictionary:
	var out := {}
	var rule := clean(raw, part)
	var known := _effects(part)
	for k: String in rule:
		var v: float = rule[k]
		for e: Array in known[k]:
			var kind: Dictionary = out.get_or_add(e[0], {})
			if e[0] == "medida":
				kind[e[1]] = [float(e[2]) if v < 0.0 else float(e[3]), absf(v)]
			elif e[0] == "alvo" or (e[0] == "osso" and float(e[2]) > 0.0):
				kind[e[1]] = float(kind.get(e[1], 1.0)) * lerpf(1.0, float(e[2]) if v < 0.0 else float(e[3]), absf(v))
			else:
				kind[e[1]] = float(kind.get(e[1], 0.0)) + lerpf(0.0, float(e[2]) if v < 0.0 else float(e[3]), absf(v))
	return out


# --- Rosto desenhado ---------------------------------------------------------------------------

## Soma as réguas nos traços do rosto desenhado do jogo (`FaceGen.features`).
static func draw(f: Dictionary, raw: Variant) -> void:
	var own: Dictionary = pull(raw, FACE).get("traco", {})
	for k: String in own:
		f[k] = maxf(float(LEAST.get(k, -INF)), float(f.get(k, BLANK.get(k, 0.0))) + float(own[k]))


# --- Corpo -------------------------------------------------------------------------------------

## Põe as réguas do corpo na ficha montada para a cena. `face.regua` fica com o que `HumanFrame`, `HumanShape` e
## `AthleteAnatomy.measure` leem.
static func press(face: Dictionary, look: Dictionary) -> void:
	if look.has(FACE):
		face["perfil"] = pull(look[FACE], FACE).get("perfil", {})
	if not look.has(BODY) or face.has("regua"):
		return
	var own := pull(look[BODY], BODY)
	if own.is_empty():
		return
	face["regua"] = own
	var a: Dictionary = face.get("anatomy", {})
	var axes: Dictionary = own.get("eixo", {})
	for k: String in axes:
		a[k] = float(a.get(k, 0.0)) + float(axes[k])


## Quanto o jogador mudou uma medida do corpo (`alvo`), em vezes.
static func girth(face: Dictionary, measure: String) -> float:
	return float((face.regua.get("alvo", {}) as Dictionary).get(measure, 1.0)) if face.has("regua") else 1.0


## Quanto mudou uma parte do esqueleto. `plain` é o valor de quem não mexeu nela.
static func bone(face: Dictionary, part: String, plain := 0.0) -> float:
	return float((face.regua.get("osso", {}) as Dictionary).get(part, plain)) if face.has("regua") else plain


static func relief(face: Dictionary, field: String) -> float:
	return float((face.regua.get("campo", {}) as Dictionary).get(field, 0.0)) if face.has("regua") else 0.0


static func shapes(face: Dictionary) -> Dictionary:
	return face.regua.get("forma", {}) if face.has("regua") else {}
