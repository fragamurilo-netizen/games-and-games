extends RefCounted


const PATH := "res://data/reality/atelie_marcas.json"


const FINISH := [
	["Puro", "liso", 4, 7, 1, 7, 0.22, 0.15, 0.14, 0.63, 0.92, 0.07, 0.17],
	["Risco", "risca", 0, 7, 7, 7, 0.43, 0.38, 0.7, 0.89, 0.38, 0.38, 0.29],
	["Bloco", "liso", 3, 5, 13, 2, 0.91, 0.95, 0.55, 0.45, 0.72, 0.66, 0.94],
	["Trilha", "listras_finas", 1, 6, 1, 2, 0.67, 0.49, 0.26, 0.17, 0.14, 0.47, 0.58],
	["Jardim", "floral", 0, 5, 7, 1, 0.32, 0.58, 0.91, 0.72, 0.59, 0.95, 0.11],
	["Grade", "xadrez", 2, 6, 7, 2, 0.79, 0.74, 0.42, 0.31, 0.27, 0.24, 0.73]
]


static func expand(data: Dictionary) -> void:
	var design: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data.marcas = design.marcas
	data.modelos = {}
	for brand: String in data.marcas:
		var info: Dictionary = data.marcas[brand]
		for base: Array in info.bases:
			var order := 0
			for style: Array in FINISH:
				var id := "%s / %s / %s" % [brand, base[0], style[0]]
				data.modelos[id] = _look(brand, info, base, style, order)
				order += 1


static func _look(brand: String, info: Dictionary, base: Array, style: Array, i: int) -> Dictionary:
	var colors: Array = info.cores
	var a: String = colors[i]
	var b: String = colors[[1, 0, 0, 2, 5, 4][i]]
	var trim: String = colors[[3, 2, 3, 0, 1, 1][i]]
	var beach: bool = "banho" in info.ocasioes
	var motif := str(style[1])
	if beach:
		motif = ["liso", "risca", "poa", "listras", "floral", "xadrez"][i]
	elif brand == "Vox 5K":
		motif = ["liso", "risca", "liso", "listras", "faixa_peito", "listras_finas"][i]
	var pattern := {"tipo": motif, "cor2": trim, "escala": [1.0, 0.75, 1.35, 1.25, 0.64, 1.47][i]}
	var pants := int(style[5])
	if brand == "Sela 71": pants = 3 if i == 2 else 2
	if brand == "Vox 5K": pants = 13 if base[3] == "calca_moletom" else 1
	if base[3] == "calca_social": pants = 7
	if base[3] == "calca_couro": pants = 3
	if base[3] in ["pantalona", "calca_linho"]: pants = 7
	var cut := {"vivo": trim, "pala": style[2], "lateral": style[3], "tecido": style[4], "sarja": pants,
		"volume": style[6], "largura": style[7], "barra": style[8], "comprimento": style[9], "manga": style[10],
		"pregas": style[11], "sola": style[12], "marca": brand}
	var look := {"blusa": base[2], "calca": base[3], "calcado": base[4 + i % 2], "cor_blusa": a,
		"cor_calca": b, "cor_calcado": colors[[0, 2, 1, 0, 1, 2][i]], "estampa_blusa": pattern,
		"estampa_calca": "liso", "cinto": base[2] == "camisa" and base[3] == "calca_social", "atelie": cut}
	if "pijama" in info.ocasioes:
		cut.tecido = 1 if i % 2 == 0 else 7
		cut.sarja = cut.tecido
		cut.pala = 4
		cut.lateral = 5
		cut.altura_cos = style[6]
		cut.alca = "alca" if base[2] == "biquini_cima" else "regata"
		look.cor_calca = a if i in [0, 2, 4] else b
		look.estampa_calca = {"tipo": "liso", "cor2": trim, "escala": 1.0} if i % 2 == 0 else pattern.duplicate()
		look.acessorios = []
		set_lace(look, base[1] == "f" and i != 1)
	if beach:
		cut.altura_cos = style[7]
		look.estampa_calca = pattern.duplicate()
		if base[2] == "maio": look.cor_calca = a
		if base[3] in ["biquini_alto", "biquini_retro"]: look.cava = 0.28 + 0.68 * float(style[9])
		look.acessorios = []
	return look


static func choose(data: Dictionary, p: Dictionary, occasion: String, roll: int) -> String:
	var available := []
	var preferred := []
	var signature := []
	var brands: Array = preload("res://scripts/reality/view/cast_style.gd").BRANDS.get(p.get("proposta", ""), [])
	for brand: String in data.marcas:
		var info: Dictionary = data.marcas[brand]
		if occasion not in info.ocasioes: continue
		for base: Array in info.bases:
			if base[1] not in ["u", p.sexo]: continue
			var key := brand + " / " + str(base[0])
			available.append(key)
			if brand in brands: signature.append(key)
			if p.get("estilo", "") in info.estilos: preferred.append(key)
	if available.is_empty(): return ""
	var pool: Array = preferred if not preferred.is_empty() and roll % 5 != 0 else available
	if not signature.is_empty() and roll % 4 != 0: pool = signature
	return "%s / %s" % [pool[(roll / 5) % pool.size()], FINISH[(roll / 137) % FINISH.size()][0]]


static func set_lace(look: Dictionary, enabled: bool) -> void:
	if not look.get("atelie") is Dictionary: look.atelie = {}
	look.atelie.renda = enabled
	for key: String in ["estampa_blusa", "estampa_calca"]:
		var old: Variant = look.get(key, "liso")
		var fabric: Dictionary = old if old is Dictionary else {"tipo": str(old), "cor2": look.atelie.get("vivo", "#e9ddce")}
		fabric.escala = clampf(fmod(float(fabric.get("escala", 1.0)), 4.0), 0.4, 2.5) + (4.0 if enabled else 0.0)
		look[key] = fabric
