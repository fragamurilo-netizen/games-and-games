extends RefCounted


const Atelier = preload("res://scripts/reality/view/atelier.gd")
## Aparência e guarda-roupa do elenco. `random_looks` inventa uma pessoa (rosto, pele, cabelo, corpo,
## barba, óculos, brincos, estilo) e `outfit` veste essa pessoa para uma ocasião. Tudo sai de
## data/reality/roupas.json e do gerador de anatomia que já existe (Anatomy.generate).

const OCCASIONS := ["casual", "festa", "pijama", "banho", "treino", "prova"]
const PATH := "res://data/reality/roupas.json"
## Penteados do catálogo que entram no sorteio conforme o fio: [mulher, homem].
const MORE_HAIR := {
	"liso": [["longo_medio", "long_bob", "longo_muito", "medio_curvo", "medio_bico", "medio_reto", "rabo_alto", "rabo_baixo", "coque_alto", "coque_baixo", "tranca_unica", "lateral_raspada", "maria_trancas"],
		["curto_fino", "curto_cheio", "curto_solto", "onda_moderna", "topete_alto", "undercut", "mullet", "samurai", "long_bob"]],
	"ondulado": [["ondulado_medio", "ondulado", "long_bob", "rabo_baixo", "coque_alto", "tranca_alta", "longo_muito", "lateral_raspada"], ["onda_moderna", "curto_cheio", "mullet", "undercut", "samurai", "ondulado_medio"]],
	"cacheado": [["cachos_definidos", "cachos_longos", "rabo_cacheado", "abacaxi", "cacheado", "puff_duplo", "box_braids"], ["cachos_definidos", "moicano_crespo", "cacheado_curto", "twist", "dreads_curto"]],
	"crespo": [["crespo_definido", "black_power", "box_braids", "box_braids_longa", "box_braids_chanel", "box_braids_rabo", "nago_longa", "boxeadora", "puff_duplo", "abacaxi", "twist", "dreads_longo", "cachos_definidos"],
		["black_baixo", "black_quadrado", "dreads_curto", "dreads_longo", "nago", "twist", "moicano_crespo", "crespo_definido", "black_power"]]}

const CUTS := {
	"liso": ["liso_repartido", "chanel_lateral", "clavicut", "topete_lateral", "corte_italiano", "curto_irregular"],
	"ondulado": ["camadas", "ondas_praia", "bob_onda", "curto_irregular", "corte_italiano", "topete_lateral"],
	"crespo": ["anelado", "crespo_medio", "cachos_degrade"],
	"cacheado": ["cachos_degrade", "anelado", "bob_onda", "ondas_praia"]
}
const SUMMER := {
	"liso": ["pixie_lateral", "bob_frances", "escova_longa", "slick_back", "crop_reto"],
	"ondulado": ["wolf_cut", "butterfly", "bro_flow", "franja_cortina"],
	"cacheado": ["shag_cacheado", "taper_cacheado"],
	"crespo": ["high_top", "black_redondo", "burst_fade"]
}
const BUILD_NAMES := {"velocista": "Velocista", "remadora": "Remo", "longilinea": "Longilíneo", "compacta": "Compacto", "nadador": "Natação", "potente": "Potência", "corredor": "Fundo", "robusto": "Robusto"}
const SILHOUETTES := {
	"velocista": {"quadril": 0.3, "perna": 0.43, "cintura": -0.27},
	"remadora": {"ombros": 0.49, "m_bracos": 0.54, "m_peito": 0.26},
	"longilinea": {"quadril": -0.18, "cintura": -0.25, "perna": 0.09},
	"compacta": {"ombros": 0.31, "cintura": 0.37, "quadril": 0.31},
	"nadador": {"ombros": 0.66, "m_peito": 0.6, "cintura": -0.36},
	"potente": {"ombros": 0.67, "m_bracos": 0.74, "m_peito": 0.68, "cintura": 0.28},
	"corredor": {"perna": 0.27, "braco": -0.2, "cintura": -0.33},
	"robusto": {"cintura": 0.44, "barriga": 0.38, "ombros": 0.35, "m_bracos": 0.34}}
const SHAPES := {
	"velocista": {"panturrilha": 0.51, "coxa": 0.64, "flanco": -0.28, "deltoide": 0.21},
	"remadora": {"costas": 0.54, "deltoide": 0.59, "trapezio": 0.25, "antebraco": 0.44},
	"longilinea": {"pernas_comp": 0.63, "bracos_comp": 0.31, "flanco": -0.28, "antebraco": -0.21},
	"compacta": {"pernas_comp": -0.37, "trapezio": 0.21, "coxa": 0.44, "flanco": 0.33},
	"nadador": {"costas": 0.66, "deltoide": 0.54, "peitoral": 0.41, "bracos_comp": 0.3},
	"potente": {"coxa": 0.56, "deltoide": 0.58, "trapezio": 0.62, "braco_gros": 0.53, "barriga_alta": 0.29},
	"corredor": {"pernas_comp": 0.52, "panturrilha": 0.36, "deltoide": -0.15, "braco_gros": -0.27},
	"robusto": {"barriga_baixa": 0.4, "peitoral": 0.38, "braco_gros": 0.39, "panturrilha": 0.45},
	"magra": {"deltoide": -0.18, "antebraco": -0.2, "coxa": -0.24, "peitoral": -0.22},
	"esbelta": {"pernas_comp": 0.36, "barriga_alta": -0.22, "flanco": -0.14},
	"atletica": {"deltoide": 0.39, "panturrilha": 0.38, "coxa": 0.42, "costas": 0.24, "antebraco": 0.28},
	"curvilinea": {"culote": 0.43, "barriga_baixa": 0.24, "coxa": 0.38, "busto_sep": 0.28},
	"gorda": {"flanco": 0.4, "braco_gros": 0.3, "barriga_baixa": 0.46, "culote": 0.27},
	"magro": {"pescoco_gros": -0.2, "braco_gros": -0.24, "deltoide": -0.21, "coxa": -0.18},
	"definido": {"peitoral": 0.33, "trapezio": 0.31, "panturrilha": 0.38, "deltoide": 0.36},
	"fortao": {"deltoide": 0.48, "trapezio": 0.52, "antebraco": 0.45, "pescoco_gros": 0.37, "coxa": 0.37},
	"barriga": {"flanco": 0.33, "barriga_baixa": 0.45, "barriga_alta": 0.49, "ombro_caido": 0.3},
	"gordo": {"flanco": 0.45, "barriga_baixa": 0.55, "pescoco_gros": 0.25, "braco_gros": 0.31}
}

static var _data: Dictionary = {}


## Lê os dados e junta as peças novas (sunga, maiô, top...) ao catálogo de roupas. Chame na thread
## principal antes de montar corpos; as funções daqui já chamam.
static func data() -> Dictionary:
	if _data.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {}
		var pieces: Dictionary = (DB.clothes.get("pecas", {}) as Dictionary).duplicate()
		pieces.merge(_data.get("pecas", {}))
		DB.clothes["pecas"] = pieces
	return _data


static func random_looks(sexo: String, idade: int, rng: RandomNumberGenerator, biotype := "") -> Dictionary:
	var A: Dictionary = data()["aparencia"]
	var p := Anatomy.generate(rng, sexo, idade)
	p["sexo"] = sexo
	p["idade"] = idade
	p["colecao"] = true
	p["nome"] = "vg_%d" % rng.randi()
	# origem: perfis com mais contraste que a média, para o elenco mostrar o Brasil inteiro
	var anc := _ancestry(A["ancestrais"], rng)
	p["ancestralidade"] = anc
	var w: Dictionary = (DB.anatomy["pele"] as Dictionary)["melanina"]
	var mel := 0.0
	for o: String in anc:
		mel += float(anc[o]) * float(w.get(o, 0.3))
	mel = clampf(mel + rng.randfn(0.05, 0.08), 0.13, 0.97)
	p["melanina"] = mel
	p["pele"] = Anatomy.skin_color(mel, float(p["subtom"]))
	p["textura"] = Anatomy._pick_texture(rng, anc, {}, {})
	p["cabelo_cor"] = Anatomy._pick_hair_color(rng, anc, mel, idade, {}, {})
	# rosto: um tipo marcante, a origem e a variação da pessoa
	var bias: Dictionary = DB.anatomy.get("rosto_por_origem", {})
	var types: Array = A["rostos"]
	var type: Dictionary = types[rng.randi_range(0, types.size() - 1)]
	var type_k := rng.randf_range(0.65, 1.0)
	var face := {}
	for k: String in Anatomy.FACE_GENES:
		var v := rng.randfn(0.0, 0.44)
		for o: String in anc:
			v += float(anc[o]) * float((bias.get(k, {}) as Dictionary).get(o, 0.0))
		v = lerpf(v, float(type.get(k, v)), 0.8 * type_k)
		if k in ["olhos_dist", "orelhas", "orelhas_abertas", "olhos_incl", "sobrancelha_osso"]:
			v *= 0.7       # nesses, o extremo vira caricatura
		face[k] = clampf(v, -1.0, 1.0)
	face["olhos_cor"] = Anatomy._pick_eye_color(rng, anc, {}, {})
	face["sobrancelha_grossa"] = clampf(rng.randfn(0.25 if sexo == "m" else -0.1, 0.4), -0.9, 1.0)
	p["rosto"] = face
	p["olhos_cor"] = face["olhos_cor"]
	var builds: Array = A["corpos"][sexo]
	var build: Array = _weighted(builds, rng, 1)
	if biotype != "":
		for choice: Array in builds:
			if choice[0] == biotype:
				build = choice
				break
	var fat := clampf(float(build[2]) + rng.randfn(0.0, 0.05) + maxf(0.0, idade - 40) * 0.003, 0.05, 1.0)
	var mus := clampf(float(build[3]) + rng.randfn(0.0, 0.06) - maxf(0.0, idade - 50) * 0.006, 0.1, 1.0)
	var body: Dictionary = p["corpo"]
	var z := float(body.get("altura_z", 0.0))
	var stature := clampf(z * 1.18, -3.15, 3.15)
	body.altura_z = stature
	p.altura = clampf(Anatomy.height_for(sexo, idade, stature), 1.4, 2.1)
	fat = clampf(0.45 + 1.09 * (fat - 0.45), 0.05, 1.0)
	body["gordura"] = fat
	body["musculo"] = mus
	body["barriga"] = clampf(float(body.get("barriga", 0.0)) * 0.6 + (fat - 0.45) * 1.2, -0.8, 1.0)
	body["cintura"] = clampf(float(body.get("cintura", 0.0)) + (fat - 0.45) * 0.5, -1.0, 1.0)
	if build[0] == "curvilinea":
		body["quadril"] = 0.7
		body["gluteo"] = 0.8
		body["busto"] = 0.6
		body["cintura"] = -0.35
		body["barriga"] = -0.1
	elif build[0] == "fortao":
		body["ombros"] = 0.6
		body["m_peito"] = 0.8
		body["m_bracos"] = 0.9
	body.merge(SILHOUETTES.get(build[0], {}), true)
	p["corpo"] = body
	p["peso"] = fat
	p["musculo"] = mus
	p["biotipo"] = build[0]
	# cabelo
	var styles: Dictionary = ((A["cabelo"] as Dictionary)[sexo] as Dictionary).get(p["textura"], {"curto": 1})
	p["cabelo"] = _pick(styles, rng)
	if idade > 58 and p["cabelo"] in ["longo", "rabo", "black", "tranca_lateral"] and rng.randf() < 0.5:
		p["cabelo"] = "medio" if sexo == "f" else "social"
	# os cartões clareiam o fio: castanho natural fica castanho, não ruivo
	var natural := Color.html(str(p["cabelo_cor"]))
	if natural.v < 0.6:
		natural = Color.from_hsv(natural.h, natural.s * 0.86, natural.v * 0.74)
	else:
		natural = Color.from_hsv(natural.h, natural.s * 0.85, natural.v * 0.84)
	p["cabelo_cor"] = "#" + natural.to_html(false)
	p["cabelo_cor_natural"] = p["cabelo_cor"]
	if rng.randf() < clampf((idade - 42) / 26.0, 0.0, 0.85) * (1.0 if sexo == "m" else 0.45):
		p["cabelo_cor"] = ["#6d6a66", "#8f8b85", "#b8b4ad"][rng.randi_range(0, 2)]
	elif rng.randf() < float((A["chance_tintura"] as Dictionary)[sexo]):
		p["cabelo_cor"] = str((_weighted(A["tintura_" + sexo], rng, 1) as Array)[0])
	elif rng.randf() < float((A["chance_mechas"] as Dictionary)[sexo]):
		p["mechas_cor"] = Color.html(p["cabelo_cor"]).lightened(0.42).lerp(Color("#c49a5a"), 0.4).to_html(false)
		p["mechas_cor"] = "#" + str(p["mechas_cor"])
	# barba, óculos e enfeites
	p["barba"] = _pick(A["barba"], rng) if sexo == "m" else "nenhuma"
	p["barba_cor"] = p["cabelo_cor_natural"] if p["cabelo_cor"] not in ["#6d6a66", "#8f8b85", "#b8b4ad"] else p["cabelo_cor"]
	p["oculos"] = ""
	if rng.randf() < float(A["chance_oculos"]) + maxf(0.0, idade - 45) * 0.012:
		p["oculos"] = (A["oculos"] as Array)[rng.randi_range(0, 2)]
	var acc: Array = []
	var odds: Dictionary = (A["acessorios"] as Dictionary)[sexo]
	for k: String in odds:
		if rng.randf() < float(odds[k]):
			acc.append(k)
	p["acessorios"] = acc
	p["metal"] = "ouro" if rng.randf() < 0.55 else "prata"
	p["cor_batom"] = (A["batons"] as Array)[rng.randi_range(0, (A["batons"] as Array).size() - 1)]
	var kinds: Array = (_data["estilos"] as Dictionary).keys()
	p["estilo"] = kinds[rng.randi_range(0, kinds.size() - 1)]
	if idade > 50 and p["estilo"] in ["urbano", "alternativo"] and rng.randf() < 0.7:
		p["estilo"] = ["social", "basico", "sertanejo", "romantico"][rng.randi_range(0, 3)]
	p["semente"] = rng.randi() % 1000000
	_details(p, sexo, idade, mel, rng)
	_individual(p)
	return outfit(p, int(p["semente"]), "casual")


## O que faz cada um ser um: formas finas do rosto, assimetria, proporções, pele, tatuagem e penteado.
static func _details(p: Dictionary, sexo: String, idade: int, mel: float, rng: RandomNumberGenerator) -> void:
	var shapes: Dictionary = shapes_data()
	var f := {}
	for id: String in shapes:
		var g := str(shapes[id]["grupo"])
		var sd: float = {"Assimetria": 0.34, "Proporção": 0.24, "Tronco": 0.22, "Pernas": 0.28, "Braços": 0.26}.get(g, 0.32)
		var v := rng.randfn(0.0, sd)
		if id in ["covinha", "queixo_furo", "papada", "bolsa", "bochecha_baixa", "orelha_ponta", "corcunda"]:
			v = maxf(0.0, v - 0.12) if id != "orelha_ponta" else v * 0.4
		if id in ["papada", "bolsa", "bochecha_baixa"]:
			v += maxf(0.0, idade - 42) * 0.012 + (maxf(0.0, float(p["peso"]) - 0.6) * 0.9 if id == "papada" else 0.0)
		if absf(v) > 0.05:
			f[id] = snappedf(clampf(v, -1.0, 1.0), 0.01)
	p["formas"] = f
	var light := 1.0 - smoothstep(0.25, 0.6, mel)
	p["pele_det"] = {"sardas": snappedf(rng.randf_range(0.3, 1.0), 0.01) if rng.randf() < 0.05 + 0.20 * light else 0.0, "pintas": snappedf(clampf(rng.randfn(0.28, 0.2), 0.0, 1.0), 0.01),
		"olheiras": snappedf(clampf(rng.randfn(0.18, 0.2), 0.0, 1.0), 0.01), "rugas": snappedf(clampf(rng.randfn((idade - 38) * 0.014, 0.08), 0.0, 1.0), 0.01), "vermelhidao": snappedf(clampf(rng.randfn(0.08, 0.16), 0.0, 1.0), 0.01),
		"oleosidade": snappedf(clampf(rng.randfn(0.34, 0.2), 0.0, 1.0), 0.01), "manchas": snappedf(clampf(rng.randfn((idade - 45) * 0.014, 0.08), 0.0, 1.0), 0.01), "vitiligo": 0.0 if rng.randf() > 0.012 else snappedf(rng.randf_range(0.3, 0.8), 0.01),
		"cicatriz": "" if rng.randf() > 0.10 else ["sobrancelha", "bochecha", "queixo", "labio", "testa", "nariz"][rng.randi() % 6]}
	var painter := RandomNumberGenerator.new()
	painter.seed = hash([p.nome, "iris"])
	p.rosto.iris_raio = snappedf(clampf(painter.randfn(0.5, 0.16), 0.1, 0.9), 0.01)
	p.rosto.iris_anel = snappedf(clampf(painter.randfn(0.64 - 0.006 * (idade - 30), 0.2), 0.04, 1.0), 0.01)
	p.rosto.iris_dourado = snappedf(painter.randf_range(0.0, 0.85), 0.01)
	p.pele_det.poros = snappedf(clampf(painter.randfn(0.42 + 0.004 * (idade - 25), 0.21), 0.05, 1.0), 0.01)
	var ink := []
	if rng.randf() < (0.56 if idade < 45 else 0.28):
		var des := ["estrela", "coracao", "ancora", "rosa", "tribal", "onda", "sol", "lua", "borboleta", "seta", "triangulos", "mandala", "escrita", "folha", "raio", "olho", "faixa", "cobra"]
		var pls := ["braco_e", "braco_d", "biceps_e", "antebraco_e", "antebraco_d", "antebraco_fora_d", "ombro_d", "escapula_e", "costela_d", "coxa_e", "panturrilha_d", "tornozelo_e", "pescoco_d", "nuca", "costas_alto", "lombar", "peito_lado_e", "mao_d"]
		for k in 1 + int(rng.randf() < 0.5) + int(rng.randf() < 0.25):
			var pl: String = pls.pop_at(rng.randi() % pls.size())
			var d: String = des.pop_at(rng.randi() % des.size())
			var small := pl.get_slice("_", 0) in ["tornozelo", "pescoco", "nuca", "mao", "costela"]
			if d == "faixa" and pl.get_slice("_", 0) not in ["braco", "biceps", "antebraco", "panturrilha"]:
				d = "escrita"
			ink.append({"desenho": d, "lugar": pl, "tam": snappedf(rng.randf_range(0.017, 0.028) if small else rng.randf_range(0.034, 0.062), 0.001), "giro": 0.0, "forca": 0.9, "tinta": "preto" if rng.randf() < 0.8 else ["vermelho", "azul", "colorida"][rng.randi() % 3]})
	p["tatuagens"] = ink
	var more: Array = (MORE_HAIR.get(str(p.get("textura", "liso")), MORE_HAIR["liso"]) as Array)[1 if sexo == "m" else 0]
	if rng.randf() < 0.52 and not (sexo == "m" and idade > 52):
		p["cabelo"] = more[rng.randi() % more.size()]
	if p.has("mechas_cor"):
		p["cabelo_fx"] = {"tinta": ["luzes", "luzes", "pontas", "frente"][rng.randi() % 4]}
	if sexo == "f" and rng.randf() < 0.62:
		p["make"] = {"blush": [["#d9707a", "#c4574f", "#e08a7a", "#a8433f"][rng.randi() % 4], snappedf(rng.randf_range(0.15, 0.45), 0.01)], "delineado": ["", "fino", "fino", "gatinho"][rng.randi() % 4], "contorno": snappedf(rng.randf_range(0.0, 0.35), 0.01), "gloss": snappedf(rng.randf_range(0.0, 0.6), 0.01)}


static func _individual(p: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p.nome, "identidade"])
	var hair: Dictionary = p.get("cabelo_fx", {})
	if rng.randf() < 0.29:
		var list: Array = CUTS.get(p.textura, CUTS.liso)
		p.cabelo = list[rng.randi() % list.size()]
	var age := smoothstep(42.0, 83.0, float(p.idade))
	hair["soltura"] = snappedf(rng.randf_range(0.13, 0.84), 0.01)
	hair["densidade"] = snappedf(clampf(rng.randfn(0.71 - age * 0.16, 0.2), 0.04, 1.0), 0.01)
	hair["grisalho"] = snappedf(age * rng.randf_range(0.32, 1.0), 0.01)
	hair["lado"] = snappedf(rng.randf_range(-0.41, 0.41), 0.01)
	hair["volume"] = snappedf(rng.randf_range(-0.15, 0.18), 0.01)
	p.cabelo_fx = hair
	p.barba_densidade = snappedf(rng.randf_range(0.26, 0.95), 0.01)
	p.rosto.relevo_maca = snappedf(rng.randf_range(-0.66, 0.85), 0.01)
	p.rosto.arco_mandibula = snappedf(rng.randf_range(-0.78, 0.74), 0.01)
	p.rosto.sulco = snappedf(clampf(rng.randfn(age * 0.54, 0.24), -0.52, 0.95), 0.01)
	p.rosto.fenda_queixo = snappedf(rng.randf_range(-0.53, 0.8), 0.01)
	p.rosto.arco_sobrancelha = snappedf(rng.randf_range(-0.76, 0.73), 0.01)
	p.rosto.inclinacao_sobrancelha = snappedf(rng.randf_range(-0.61, 0.72), 0.01)
	var local := RandomNumberGenerator.new()
	local.seed = hash([p.nome, p.semente, "planos"])
	var aspect := local.randf_range(-1.0, 1.0)
	var width := local.randf_range(-1.0, 1.0)
	var orbit := local.randf_range(-1.0, 1.0)
	var dorsum := local.randf_range(-1.0, 1.0)
	var face: Dictionary = p.rosto
	face.rosto_comp = clampf(face.rosto_comp * 0.85 + aspect * 0.42, -0.92, 0.92)
	face.cabeca_larg = clampf(face.cabeca_larg * 0.82 - 0.25 * aspect + 0.32 * width, -0.92, 0.92)
	face.queixo = clampf(face.queixo * 0.69 + width * 0.38, -0.92, 0.92)
	face.mandibula = clampf(face.mandibula * 0.65 + width * 0.36, -0.88, 0.88)
	face.nariz_ponte = clampf(face.nariz_ponte + dorsum * 0.32, -0.86, 0.86)
	face.olhos_incl = clampf(face.olhos_incl + orbit * 0.31, -0.72, 0.72)
	var offsets := {"nariz_proj": dorsum * 0.45, "nariz_raiz": dorsum * 0.22, "queixo_comp": aspect * 0.29,
		"olho_abert": orbit * 0.28, "maxilar_alt": width * 0.24, "olho_interno": -orbit * 0.27}
	for key: String in offsets:
		p.formas[key] = snappedf(clampf(float(p.formas.get(key, 0.0)) + float(offsets[key]), -0.92, 0.92), 0.01)
	var body: Dictionary = SHAPES.get(p.biotipo, {})
	for key: String in body:
		p.formas[key] = clampf(float(p.formas.get(key, 0.0)) * 0.6 + float(body[key]), -1.0, 1.0)
	for key: String in ["corcunda", "ombro_caido", "papada", "palpebra_caida"]:
		p.formas[key] = clampf(float(p.formas.get(key, 0.0)) + rng.randf_range(0.1, 0.39) * age, -1.0, 1.0)
	p.rosto.pupila = snappedf(rng.randf_range(0.3, 0.59), 0.01)
	p.rosto.reflexo_ocular = snappedf(rng.randf_range(0.34, 0.86), 0.01)
	p.rosto.esclera = snappedf(rng.randf_range(0.39, 0.76) - age * 0.19, 0.01)
	p.pele_det.translucidez = snappedf(rng.randf_range(0.24, 0.8), 0.01)
	p.pele_det.subtom = snappedf(rng.randf_range(0.27, 0.73), 0.01)
	if rng.randf() < 0.38:
		var cuts: Array = SUMMER.get(p.textura, SUMMER.liso)
		p.cabelo = cuts[rng.randi() % cuts.size()]
		if rng.randf() < 0.43:
			hair.tinta = "balayage" if rng.randf() < 0.5 else "contorno"
	for key: String in ["brilho", "espessura", "balanco"]:
		hair[key] = snappedf(rng.randf_range(0.21, 0.87), 0.01)
	for key: String in ["celulite", "estrias", "sardas_corpo", "foliculos"]:
		p.pele_det[key] = snappedf(pow(rng.randf(), 1.65), 0.01)


static func seaside(id: String) -> Dictionary:
	var row: Array = data().banho.linhas[id]
	var trim := {"tipo": "liso", "cor2": row[4]}
	return {"blusa": row[0], "calca": row[1], "cor_blusa": row[2], "cor_calca": row[3],
		"estampa_blusa": trim, "estampa_calca": trim.duplicate(), "calcado": "descalco",
		"acessorios": [], "cinto": false, "cor_calcado": "#523520"}


static var _shapes: Dictionary = {}


static func shapes_data() -> Dictionary:
	if _shapes.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/reality/formas.json"))
		_shapes = d["formas"] if d is Dictionary else {}
	return _shapes


## Veste o que a pessoa separou no armário. Cada ocasião aceita vários conjuntos; o dia escolhe um.
static func _closet(p: Dictionary, occasion: String, variant: int) -> bool:
	var sets: Array = (p.get("armario", {}) as Dictionary).get(occasion, [])
	if sets.is_empty():
		return false
	var c: Dictionary = sets[posmod(variant, sets.size())]
	for k: String in ["atelie", "cava", "blusa", "cor_blusa", "estampa_blusa", "calca", "cor_calca", "estampa_calca", "calcado", "cor_calcado", "cabeca", "cor_cabeca", "cor_cabeca2", "acessorios", "cinto"]:
		if c.has(k):
			p[k] = c[k].duplicate() if c[k] is Array or c[k] is Dictionary else c[k]
	return true


static func _ancestry(profiles: Array, rng: RandomNumberGenerator) -> Dictionary:
	var pick: Dictionary = profiles[0]
	var roll := rng.randf()
	for q: Dictionary in profiles:
		roll -= float(q["peso"])
		if roll <= 0.0:
			pick = q
			break
	var out := {}
	var sum := 0.0
	for o: String in Anatomy.ORIGINS:
		out[o] = maxf(0.0, float(pick[o]) + (rng.randfn(0.0, 0.07) if float(pick[o]) > 0.0 else 0.0))
		sum += float(out[o])
	for o: String in out:
		out[o] = float(out[o]) / maxf(sum, 0.01)
	return out


static func _weighted(rows: Array, rng: RandomNumberGenerator, col: int) -> Variant:
	var total := 0.0
	for r: Array in rows:
		total += float(r[col])
	var roll := rng.randf() * total
	for r: Array in rows:
		roll -= float(r[col])
		if roll <= 0.0:
			return r
	return rows[0]


static func _pick(d: Dictionary, rng: RandomNumberGenerator) -> String:
	var rows: Array = []
	for k: String in d:
		rows.append([k, d[k]])
	return str((_weighted(rows, rng, 1) as Array)[0])


# ------------------------------------------------------------------ roupa por ocasião

## A mesma pessoa vestida para a ocasião. `id` aceita variação e equipe: "casual", "festa:3" (outro
## look do mesmo guarda-roupa, por exemplo o dia) e "prova:2" (cor da equipe 2).
static func outfit(looks: Dictionary, seed_v: int, id: String) -> Dictionary:
	var D := data()
	var occasion := id.get_slice(":", 0)
	var variant := int(id.get_slice(":", 1)) if ":" in id else 0
	if occasion not in OCCASIONS:
		occasion = "casual"
	var p := looks.duplicate(true)
	p.erase("atelie")
	p.erase("cava")
	p.erase("estampa_calca")
	var sexo := str(p.get("sexo", "f"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%s|%d" % [seed_v, occasion, variant])
	if occasion in ["banho", "pijama", "treino", "prova"]:
		p["cabeca"] = ""          # chapéu fica para a sala e para a festa
	if occasion != "prova" and _closet(p, occasion, variant):
		if occasion == "banho":
			p["oculos"] = ""
		p["ocasiao"] = occasion
		return p
	var styles: Dictionary = D["estilos"]
	var style: Dictionary = styles.get(str(p.get("estilo", "")), styles.values()[posmod(seed_v, styles.size())])
	var combos: Array
	var tops: Array
	var bottoms: Array
	match occasion:
		"casual", "festa":
			combos = (style[occasion] as Dictionary)[sexo]
			tops = style["cores"] if occasion == "casual" else style["festa_cores"]
			bottoms = style["baixo"]
		"prova":
			var g: Dictionary = D["prova"]
			combos = (g["combos"] as Dictionary)[sexo]
			var teams: Array = g["equipes"]
			tops = [teams[posmod(variant, teams.size())]]
			bottoms = [g["baixo"]]
		_:
			var g: Dictionary = D[occasion]
			combos = (g["combos"] as Dictionary)[sexo]
			tops = g["cores"]
			bottoms = g.get("baixo", g["cores"])
	var c: Array = combos[rng.randi_range(0, combos.size() - 1)]
	p["blusa"] = c[0]
	p["calca"] = c[1]
	p["calcado"] = c[2]
	var top: String = tops[rng.randi_range(0, tops.size() - 1)]
	var bottom: String = bottoms[rng.randi_range(0, bottoms.size() - 1)]
	# em cima e embaixo não podem ter o mesmo tom (menos no pijama e no banho, que são conjunto)
	for i in 6:
		if absf(Color.html(top).get_luminance() - Color.html(bottom).get_luminance()) > 0.16:
			break
		bottom = bottoms[rng.randi_range(0, bottoms.size() - 1)]
	if occasion == "banho" and sexo == "f":
		bottom = top
	elif occasion == "banho":
		bottom = tops[rng.randi_range(0, tops.size() - 1)]
	elif occasion == "pijama" and rng.randf() < 0.6:
		bottom = top
	p["cor_blusa"] = _shade(top, rng) if occasion != "prova" else top
	p["cor_calca"] = _shade(bottom, rng) if occasion not in ["prova", "banho"] else (p["cor_blusa"] if occasion == "banho" and sexo == "f" else bottom)
	p["estampa_blusa"] = "liso"
	if c.size() > 3:
		var light := Color.html(p["cor_blusa"]).get_luminance() > 0.45
		p["estampa_blusa"] = {"tipo": c[3], "cor2": "#2d3b52" if light else "#f0e3c8", "escala": rng.randf_range(0.85, 1.3)}
		if c[3] == "floral":
			p["estampa_blusa"] = {"tipo": "floral", "cor2": ["#d9566b", "#3f8f6a", "#e8a03a", "#4a78b8"][rng.randi_range(0, 3)] if light else "#f3d9b8", "escala": rng.randf_range(0.5, 0.8)}
	elif occasion == "prova":
		p["estampa_blusa"] = {"tipo": "faixa_peito", "cor2": (D["prova"] as Dictionary)["detalhe"], "escala": 0.62}
	var shoes: Dictionary = {"tenis": ["#f1f1ee", "#1c1c1f", "#c9ccd2", "#8a2f2f", "#26344d", "#e4e0d6"], "sapato": ["#1b1512", "#4a2c1d"],
		"sapatenis": ["#5a4030", "#23262b", "#d8d2c4"], "bota": ["#4a2c1d", "#1b1512", "#8a5a34"], "coturno": ["#17171a", "#4b1f24"],
		"chinelo": ["#1c1c1f", "#2c4a7a", "#c0263b", "#e9e4d8", "#2ab7a9"], "sandalia": ["#a8703f", "#1c1c1f", "#d9c7a8"],
		"sapatilha": ["#1c1c1f", "#c98f8f", "#8a5a34"], "salto": ["#141416", "#b8323f", "#c9a86a"]}
	var sc: Array = shoes.get(c[2], ["#1c1c1c"])
	p["cor_calcado"] = sc[rng.randi_range(0, sc.size() - 1)] if occasion != "prova" else "#f1f1ee"
	p["cinto"] = p["calca"] == "calca_social" and p["blusa"] == "camisa"
	# água, sono e esforço não combinam com tudo que se usa na sala
	var acc: Array = (looks.get("acessorios", []) as Array).duplicate()
	if occasion in ["banho", "treino", "pijama", "prova"]:
		for k: String in ["batom", "relogio", "colar", "pulseira"]:
			acc.erase(k)
	if occasion == "banho":
		p["oculos"] = ""
	elif occasion == "festa" and sexo == "f":
		for k: String in ["batom", "brincos"]:
			if k not in acc:
				acc.append(k)
	p["acessorios"] = acc
	if occasion == "festa" and sexo == "f" and p.has("make"):
		# noite pede mais maquiagem que o café da manhã
		var mk: Dictionary = (p["make"] as Dictionary).duplicate(true)
		if not mk.has("sombra"):
			mk["sombra"] = [["#5b3a4a", "#7a4b2f", "#3b4a63", "#8a3f5a", "#b98a3a"][rng.randi() % 5], 0.62]
		mk["delineado"] = "gatinho" if str(mk.get("delineado", "")) in ["", "fino"] else mk["delineado"]
		p["make"] = mk
	Atelier.dress(p, occasion, seed_v, variant)
	p["ocasiao"] = occasion
	return p


static func _shade(hex: String, rng: RandomNumberGenerator) -> String:
	var c := Color.html(hex)
	return "#" + Color.from_hsv(fposmod(c.h + rng.randf_range(-0.012, 0.012), 1.0), clampf(c.s * rng.randf_range(0.85, 1.08), 0.0, 1.0),
		clampf(c.v * rng.randf_range(0.9, 1.08), 0.0, 1.0)).to_html(false)
