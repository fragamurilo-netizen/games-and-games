extends RefCounted
## Traços marcados: quanto cada escolha do editor de rosto puxa a malha do retrato, nas medidas do FaceBank. As
## medidas da ficha foram feitas para gente sorteada, em que dois narizes quase iguais são o normal; quem escolhe
## "Batatudo" numa lista espera ver a batata. Só a montagem da Oficina com `rosto_forte` usa isto: quem nasce no
## jogo e quem foi copiado continuam como eram.

## Além das medidas da malha: "olheira" escurece a pálpebra de baixo, "furo" marca o furo do queixo.
const EXTRA := ["olheira", "furo"]
const LIMIT := 2.6

const LISTS := {
	"face_shape": ["", "bochecha 1.6, rosto_alt -1.1, maxilar_y -0.9, queixo_quad -1.2", "maxilar 0.8, maxilar_y 1.5, queixo_quad 1.3, rosto_alt -0.5",
		"testa_larg 1.2, maxilar -1, queixo_larg -1.4, queixo_quad -1.2", "malar_larg 1.8, testa_larg -1.2, maxilar -0.7, queixo_larg -0.9", "rosto_alt 1.6, rosto_larg -0.6",
		"maxilar 1.1, testa_larg -1.3, maxilar_y 0.7", "rosto_alt 1.1, maxilar 0.5, maxilar_y 1.4, queixo_quad 1.2", "rosto_larg -1.7", "rosto_larg 1.6",
		"queixo_y 1, queixo_larg 1.5, queixo_quad 1.2", "queixo_y -1.1, queixo_larg -0.9, papada 0.4", "malar_y 1.9, malar_larg 1.3", "maxilar 0.9, maxilar_y 1.6, bochecha -0.8",
		"rosto_alt -1.5", "rosto_larg 1.1, bochecha 0.5", "rosto_larg -1.1", "maxilar 1, bochecha 1.2, testa_larg -1", "testa_larg -1.7", "maxilar_y -1.8",
		"malar_larg 1.8, queixo_larg -1.6, queixo_quad -1", "rosto_alt 0.8, maxilar_y 0.9, queixo_quad 0.6", "queixo_larg 1.7, testa_alt 1.2", "queixo_y -1.1", "maxilar_y 1.9",
		"testa_larg 1.6, maxilar 0.5", "malar_y -1.9, malar_larg 0.8", "malar_larg 1.3, maxilar 0.5, queixo_quad 0.9, testa_larg -0.5", "rosto_alt 1.3, queixo_larg 1.6",
		"bochecha 1.3, testa_larg 1.3, rosto_alt -0.7"],
	"chin_type": ["", "furo 0.9", "queixo_y -1.2, queixo_larg -0.7", "queixo_y 1.1, queixo_larg 0.6", "queixo_larg -2, queixo_quad -1.2", "queixo_larg 2", "furo 0.9, queixo_larg 1.7",
		"queixo_y -1.2, queixo_quad -1.3", "queixo_quad 1.8, queixo_larg 1", "queixo_larg -1.6, queixo_y 1.3", "queixo_y -0.9, queixo_larg -0.3", "queixo_y 1.1, queixo_larg 1.7"],
	"eye_shape": ["", "olho_alt 2, olho_larg 1.4", "olho_alt -1.8", "olho_incl -1.9", "olho_incl 2.1, olho_alt -0.5", "sobr_y -1.2, palpebra 0.7, olho_alt -0.5", "olho_dist 2", "olho_dist -2",
		"palpebra 1.8, sobr_y -0.6", "olho_alt 2.1, palpebra -1.2, olho_larg 0.6", "olho_larg -1.8, olho_alt -1.2", "olho_incl -2.1, palpebra 0.8, sobr_incl -1.6",
		"olho_incl 2.3, olho_alt -0.6, olho_larg 0.9, canto 0.8", "aperto 1.3, palpebra 0.7", "olho_larg 1.7, olho_alt 1, olho_incl 0.6", "olho_alt 2.2, olho_larg -0.6", "olho_incl -1.1",
		"olho_alt -1.6, olho_incl 1.8", "palpebra 2", "olho_larg -1.5, olho_alt -1, sobr_y -1.1", "olho_alt 1.6, olho_dist 1.7", "olho_alt -1.2, olho_larg 1", "palpebra -1.5, olho_alt 0.5",
		"palpebra 0.9, canto -1.2", "olheira 0.9, palpebra 0.4", "olho_alt 1.5, olho_y 0.4, palpebra -0.8", "olho_larg 0.8, olho_alt 0.6", "palpebra 1.2, olho_incl -1",
		"sobr_y -1.4, sobr_esp 0.8, palpebra 0.5", "olho_incl 1.5, olho_larg 0.9", "olho_incl -0.8, olho_alt 0.8", "olho_incl 0.9, olho_alt 0.8", "olho_alt -0.8, canto 1.4, olho_larg 0.8",
		"olho_alt 1, palpebra 0.8", "olho_larg 2, olho_alt -0.7", "olho_larg -1.7, olho_alt 0.7", "palpebra -1.2, olho_alt -0.6", "palpebra 1.3, olho_alt 0.9", "olho_larg 1.2, olho_dist -0.8",
		"olho_larg 1.6, olho_dist 0.6, olho_incl 0.5", "aperto 0.6, olho_alt 0.4", "olho_alt -0.5, olho_y -0.5", "palpebra 1.1, olho_alt 0.3", "olho_alt 1.7", "canto -0.9, palpebra 0.5",
		"sobr_y -1, sobr_arco 0.8", "olho_larg 1.7, olho_incl 1.5", "olho_alt 2.4, palpebra -0.8", "palpebra 1.7, olho_alt -1, canto -0.8", "palpebra 1.5, sobr_y -1.4", "olho_incl -1.6",
		"olho_alt -2.1, aperto 0.7", "olho_alt 1.7, olho_larg 1.7", "olho_dist 1.8, olho_incl 1.7", "olho_dist -1.8, sobr_y -1.1", "olho_alt 1.5, sobr_arco 0.7", "olheira 0.6, aperto 0.4",
		"canto 1.2, olho_larg 1.2", "olho_alt 2.5, palpebra -1.5", "olho_larg -1.6, olho_alt 0.4"],
	"brow_type": ["", "sobr_arco -1.8", "sobr_arco 2.1", "sobr_esp 2.1", "sobr_esp -2.1", "sobr_incl -2.1", "sobr_arco -1.6, sobr_esp 1.9", "sobr_esp -1.5", "sobr_arco 1.6, sobr_incl 1.3",
		"sobr_y -1.6, sobr_esp 1.3", "sobr_y 1.9", "sobr_esp 1.4", "sobr_arco 0.9", "sobr_arco 1.7, sobr_esp 1.7", "sobr_arco -1.6, sobr_esp -1.7", "sobr_dist 1.7", "sobr_dist -1.6",
		"sobr_esp 1.8, sobr_y -1.1", "sobr_incl -1.8, sobr_esp 1.6", "sobr_arco 1.3", "sobr_y 1.5, sobr_incl 0.8", "sobr_esp 1.9, sobr_dist -1"],
	"nose_type": ["", "nariz_y -1.5, asa -1, ponta 0.3", "ponta 2, nariz_larg 1", "giba 1.6, nariz_y 0.9, ponte_larg 0.6, ponta -0.6", "nariz_larg 1.8, ponte_larg 1",
		"nariz_larg -1.8, ponte_larg -1.4, ponta -0.8", "nariz_larg 1.5, ponte_larg 1.8, nariz_y -0.8", "ponte_larg 0.9, nariz_y 0.6, nariz_larg -0.7, giba -0.6",
		"giba 2, nariz_y 1.5, ponta -0.9, asa 1", "desvio 0.7, ponte_larg 1.2, giba 1", "ponta -2, nariz_larg -0.8", "nariz_y 1.9", "nariz_y -1.4, nariz_larg -1.2, ponta -0.6",
		"nariz_larg 1.9, asa 0.6", "ponte_larg 2", "nariz_y 1.2, asa -0.9, ponta 0.4", "nariz_larg 1.5, ponte_larg 1.2, nariz_y 0.9", "nariz_larg 1.5, nariz_y -1.4",
		"giba 1.8, ponte_larg 1, nariz_y 0.7", "nariz_y -1.4, nariz_larg 1.4", "nariz_larg -1.6, ponte_larg -1.2, nariz_y 1.5", "ponta 1.7", "asa -1.8", "desvio 0.35", "ponta 2.3, nariz_larg 0.4",
		"nariz_y -1.1, nariz_larg 0.8, asa -1.2", "ponta -2.2", "nariz_larg 2.1", "ponte_larg 1.6, giba -1", "giba 2.2, ponte_larg 0.5", "ponte_larg 1.9, nariz_larg 1.1, desvio 0.4, nariz_y -0.5",
		"nariz_y -1.3, nariz_larg -1.2, ponta -0.8", "ponta 1.3, ponte_larg 0.3", "ponta 1.8, nariz_larg -1", "ponta -1.5, nariz_larg 0.9", "nariz_y 0.7, asa -1.5", "ponte_larg -1.6, nariz_larg 1.5",
		"ponte_larg 1.7, ponta -1.6", "ponta 1.9, nariz_y 0.5", "asa 1.6, nariz_larg 0.5", "asa 1.8, nariz_y -0.7", "asa -1.8, nariz_y 0.8", "giba -1.6, nariz_y -0.6", "giba 1.3, nariz_y 0.4",
		"ponta 0.9, desvio 0.2", "nariz_y -1.1, ponta 1.2", "ponte_larg -0.8, nariz_larg -1.3, giba 0.5", "ponte_larg 1.4, nariz_larg -0.4", "ponta -1.6, ponte_larg -0.3", "ponta 2.1, nariz_larg 1.9",
		"giba 2.5, nariz_y 1.9, ponta -1.1", "ponte_larg 2.2, nariz_larg 1.7, nariz_y -1", "nariz_y -2, asa -0.8", "nariz_y 2.2, asa -1", "desvio -0.7, ponte_larg 1.7, giba 1.5, nariz_larg 0.6",
		"nariz_larg 1.9, nariz_y -1, ponta -0.5", "ponte_larg -1.8, giba 0.7", "ponta 2.2, nariz_larg 0.9", "nariz_y -1.3, nariz_larg 1.3", "nariz_larg -1.7, nariz_y 1.2",
		"ponte_larg 0.7, giba -1, nariz_y 0.9, nariz_larg -1", "ponta 1.7, nariz_larg 1.4, nariz_y 1.4"],
	"mouth_type": ["", "labio_s -1.9", "labio_s 1.5, labio_i 1.5", "boca_larg 2", "boca_larg -2", "labio_i 2", "sorriso -0.9", "arco_cup 2.2, labio_s 0.4", "labio_s -1.7, labio_i -1.6, arco_cup -1.8",
		"labio_s 2.2, labio_i 2.2, boca_larg 0.4", "labio_s 2", "labio_s 1, labio_i 1.2", "arco_cup 1.9, labio_s 1.2, boca_larg -1", "boca_larg -1.6, labio_s 1.3, labio_i 1.4",
		"boca_larg 1.7, labio_s -1.4, labio_i -1.3", "labio_i -1.9", "sorriso 0.9", "arco_cup -1.6", "arco_cup 1.4, boca_y 0.5", "arco_cup 1.2, labio_i 0.6", "labio_i 2.3, labio_s 0.8, boca_larg -0.9",
		"meio_sorriso 0.9", "boca_larg 1.7, labio_s 1.3, labio_i 1.4", "boca_larg -1.7, labio_s -1.3, labio_i -1.2", "arco_cup -1.5, labio_i 1.6", "boca_larg 0.8, sorriso 0.4, arco_cup 0.6",
		"arco_cup 1.8, labio_s 0.9", "arco_cup -1, boca_larg 0.7", "arco_cup -1.7, labio_i 1.3", "arco_cup 1.3, labio_i 0.5, boca_larg 0.5", "arco_cup 1.6, labio_s 0.8, labio_i -1.5",
		"arco_cup -1.2, labio_s 1.2", "boca_larg 1.5, labio_s 0.6, labio_i 0.6", "boca_larg -1.5, labio_s 1, labio_i 1", "labio_s 1.7, arco_cup -0.9", "labio_i 1.9, arco_cup 0.5",
		"labio_s 1.1, labio_i 1.1, arco_cup -1.1", "labio_s -1.3, labio_i -1.2, arco_cup 1.4", "sorriso -0.7, arco_cup -0.7", "sorriso 0.7, arco_cup 1.2", "meio_sorriso 0.45",
		"arco_cup 2.3, boca_larg 0.3", "labio_s 1.7, labio_i 1.5, arco_cup 1.7", "boca_larg 2.1, labio_s -1.5, labio_i -1.5", "labio_s -1.6, labio_i 1.7", "labio_s 1.9, labio_i -0.5",
		"boca_larg -2, labio_s 1.2, labio_i 1.2", "sorriso -1.1", "boca_larg 1.8, arco_cup -1.6", "labio_i 1.4", "arco_cup 2, labio_s 1.8, labio_i 1.5, boca_larg -0.9", "meio_sorriso -1.2",
		"boca_larg 1.9, labio_s 1.9, labio_i 1.9", "boca_y 0.9, arco_cup 1.5", "labio_s -2.1, labio_i -2, arco_cup -1.5", "labio_i 1.9, sorriso -0.4"],
	"ear_type": ["", "orelha_tam -2, orelha_fora -1.8", "orelha_tam 2.2", "orelha_fora 2.2", "orelha_lobulo -1.9", "orelha_tam 1, orelha_lobulo -0.8", "orelha_tam -0.5, orelha_fora 0.5",
		"orelha_fora -1.9", "orelha_lobulo 2.2", "orelha_tam 1.6, orelha_fora -1.3", "orelha_tam -0.9, orelha_fora 0.6", "orelha_fora 1.2", "orelha_tam 0.8", "orelha_tam -0.8", "orelha_fora 0.8",
		"orelha_fora -0.9", "orelha_tam 1.5", "orelha_tam -1.4", "orelha_lobulo -1", "orelha_lobulo 1.5", "orelha_fora 1.5, orelha_tam 0.4", "orelha_fora -1.5, orelha_tam 0.9",
		"orelha_fora 0.5, orelha_lobulo -0.5", "orelha_tam 0.5, orelha_lobulo 0.6"],
	"expr": ["", "sorriso 0.5", "sorriso 1.3, malar_y 0.6", "sobr_incl 0.7", "sobr_incl 1.6, sobr_dist -1, aperto 0.4", "meio_sorriso -0.5", "sobr_y 1.2, olho_alt 1.5", "palpebra 1.2, olheira 0.4",
		"sobr_y 0.5, sobr_incl -0.6", "aperto 0.7, sobr_y -0.6", "sobr_incl 1, sobr_dist -0.8", "meio_sorriso -0.7", "nariz_larg 0.9, sobr_y 0.3", "sobr_incl 1.2, aperto 0.5"],
}
## As réguas de −1 a 1 do editor: no fim delas, o rosto muda de verdade.
const AXES := {"width": "rosto_larg 1.1", "length": "rosto_alt 1.1", "jaw": "maxilar 0.7", "chin": "queixo_larg 1.5", "cheek": "malar_larg 1.4", "asym": "queixo_lado 0.8, meio_sorriso 0.3",
	"eyes": "olho_larg 1.2, olho_alt 1", "spacing": "olho_dist 1.4", "lid": "palpebra 1.2", "slant": "olho_incl 1.6", "orbit": "sobr_y -1, palpebra 0.3", "brow": "sobr_esp 1.5", "brow_gap": "sobr_y 1.4",
	"nose": "nariz_larg 1.3", "bridge": "ponte_larg 1.5", "tip": "ponta 1.6", "mouth": "boca_larg 1.4", "lips": "labio_s 1.3, labio_i 1.3", "ears": "orelha_tam 1.5"}

static var _read := {}


static func _pull(line: String) -> Dictionary:
	if not _read.has(line):
		var out := {}
		for part in line.split(", ", false):
			var bit := part.split(" ")
			out[bit[0]] = float(bit[1])
		_read[line] = out
	return _read[line]


## Soma nas medidas `values` o que os traços `f` e as réguas `dna` pedem. Volta o que não é da malha.
static func press(values: Dictionary, f: Dictionary, dna: Dictionary, full_face: float) -> Dictionary:
	var add := {"bochecha": 1.1 * full_face}
	for k: String in LISTS:
		var rows: Array = LISTS[k]
		var kind := int(f.get(k, 0))
		if kind >= 0 and kind < rows.size():
			_sum(add, _pull(rows[kind]), 1.0)
	for k: String in AXES:
		_sum(add, _pull(AXES[k]), float(dna.get(k, 0.0)))
	for k: String in add:
		if k not in EXTRA:
			values[k] = clampf(float(values.get(k, 0.0)) + float(add[k]), -LIMIT, LIMIT)
	# Um traço empurra o outro: o nariz comprido desce a boca, e a boca cheia pede queixo.
	values["asa"] = clampf(values.asa, -1.5, 1.5)
	values["boca_y"] = maxf(values.boca_y, 1.15 * values.nariz_y + 0.25 * maxf(0.0, values.labio_s) - 1.55)
	values["queixo_y"] = maxf(values.queixo_y, 0.5 * values.boca_y + 0.3 * maxf(0.0, values.labio_i) - 1.55)
	return {"olheira": clampf(float(add.get("olheira", 0.0)), 0.0, 1.0), "furo": clampf(float(add.get("furo", 0.0)), 0.0, 1.0)}


static func _sum(add: Dictionary, more: Dictionary, k: float) -> void:
	for key: String in more:
		add[key] = float(add.get(key, 0.0)) + float(more[key]) * k
