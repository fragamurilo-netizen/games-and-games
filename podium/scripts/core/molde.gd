class_name Molde
extends RefCounted
## O que se muda no uniforme: molde, gola, manga, estampa, cores, meia, número e calçado. As escolhas ficam na ficha do
## atleta (spec.uni[esporte]) ou valem para a delegação inteira (Save.d.uniformes[país][esporte]). Kits.make monta o
## uniforme do esporte e chama forma() antes das medidas e acaba() no fim. Campo ausente = como é no esporte.

## Peças em que o regulamento fixa cor e corte: só o caimento e o comprimento mudam.
const FIXO := ["judogi", "judogi_azul", "dobok", "esgrima", "arbitro"]
## Peças coladas: não têm folga, barra solta nem camisa para fora.
const JUSTO := ["natacao", "sunga", "polo", "collant", "collant_curto", "neoprene", "peso", "luta", "remo", "ciclismo", "vela", "inverno", "colete", "hipismo"]

const MODELOS := {"": "Do esporte", "classico": "Clássico", "slim": "Ajustado", "retro": "Retrô", "largo": "Largo anos 90",
	"regata": "Regata", "longa": "Manga longa", "compressao": "Compressão",
	"circuito":"Circuito", "treino":"Treino", "universitario":"Universitário", "quadra":"Quadra",
	"gola_alta":"Gola alta", "polo_retro":"Polo retrô", "canoa":"Canoa ampla", "manga_34":"Manga ¾",
	"regata_larga":"Regata larga", "velocista":"Velocista"}

## Cada conjunto dá a forma inicial. Controles individuais como gola, estampa,
## brilho e tecido continuam a prevalecer. As cores seguem a delegação.
## Folga de cima e de baixo, manga, barra, perna, por dentro, gola, tecido,
## brilho, punho, estampa da camisa e acabamento do calção.
const COLLECTION := {
	"circuito":      [0.30, 0.49, 0.14, 0.14, 0.18, false, "v",       "furos",    0.16, 1,  7, 31],
	"treino":        [1.13, 1.06, 0.46, 0.00, 0.36, false, "careca",  "jersey",   0.18, 0, 23, 20],
	"universitario": [1.26, 1.27, 0.52, 0.07, 0.44, true,  "cruzada", "cetim",    0.63, 2,  2, 30],
	"quadra":        [0.74, 0.85, 0.22, 0.12, 0.24, false, "henley",  "pique",    0.13, 1, 22, 32],
	"gola_alta":     [0.21, 0.37, 0.97, 0.06, 0.42, true,  "alta",    "canelado", 0.19, 3,  1, 20],
	"polo_retro":    [1.02, 0.63, 0.36, 0.04, 0.17, true,  "polo",    "pique",    0.07, 3,  6,  0],
	"canoa":         [1.36, 1.18, 0.39,-0.04, 0.33, false, "canoa",   "jersey",   0.15, 0,  3, 31],
	"manga_34":      [0.67, 0.91, 0.73, 0.03, 0.28, false, "v",       "sarja",    0.34, 2, 24, 32],
	"regata_larga":  [1.37, 1.44,-1.00,-0.03, 0.49, false, "v_fundo", "furos",    0.25, 0, 11, 30],
	"velocista":     [0.13, 0.22,-1.00, 0.15, 0.33, false, "nadador", "sarja",    0.42, 0, 10,  1],
}
const GOLAS := {"": "Do esporte", "careca": "Careca", "canoa": "Canoa", "v": "Em V", "v_fundo": "V profundo", "cruzada": "V transpassada",
	"polo": "Polo", "henley": "Com botões", "alta": "Alta", "nadador": "Nadador"}
const MANGAS := {"": "Do esporte", "sem": "Sem manga", "cava": "Só no ombro", "curta": "Curta", "meia": "Até o cotovelo", "tres": "Três quartos", "longa": "Longa"}
const PUNHOS := {-1: "Do esporte", 0: "Simples", 1: "Uma faixa", 2: "Duas faixas", 3: "Canelado"}
const DENTRO := {-1: "Do esporte", 0: "Para fora", 1: "Por dentro"}
const ESTAMPAS := {-1: "Do esporte", 0: "Lisa", 1: "Laterais", 2: "Faixa no peito", 3: "Diagonal", 11: "Faixa central", 10: "Chevron", 25: "Faixa dupla",
	5: "Listras largas", 12: "Listras finas", 6: "Aros", 21: "Xadrez", 9: "Metade", 22: "Corte diagonal", 8: "Recortes", 7: "Ombros", 23: "Raglã", 24: "Mangas",
	4: "Degradê", 13: "Listras em degradê", 19: "Pontos em degradê", 14: "Ondas", 27: "Ziguezague", 26: "Escamas", 15: "Raios", 16: "Triângulos", 18: "Pinceladas", 17: "Manchas"}
const RELEVOS := {-1: "Do país", 0: "Sem relevo", 1: "Diagonais", 2: "Pontos", 3: "Degraus", 4: "Curvas de nível", 5: "Losangos", 6: "Favo", 7: "Raios", 8: "Ondas", 9: "Trançado"}
const CALCAO := {-1: "Do esporte", 0: "Liso", 20: "Friso lateral", 32: "Friso duplo", 31: "Cunha lateral", 30: "Faixa na barra", 33: "Igual à camisa"}
const TECIDOS := {"": "Do esporte", "furos": "Tela leve", "jersey": "Jersey", "pique": "Piquê", "sarja": "Microfibra", "canelado": "Canelado", "cetim": "Cetim"}
const MEIAS := {-1: "Do esporte", 0: "Lisa", 1: "Uma faixa", 2: "Duas faixas", 3: "Três faixas", 4: "Aros", 5: "Bicolor", 6: "Sola colorida"}
const LETRAS := {-1: "Do esporte", 0: "Arredondada", 1: "Em bloco"}
const NUMEROS := {-1: "Do esporte", 0: "Com contorno", 1: "Cheio", 2: "Com sombra", 3: "Vazado"}
const SIM := {-1: "Do esporte", 0: "Sem", 1: "Com"}
const CALCADOS := {-1: "Do esporte", 0: "Modelo 1", 1: "Modelo 2", 2: "Modelo 3"}
const ALCANCE := {0: "Só este atleta", 1: "Seleção inteira"}
const AMOSTRAS := {"": "Do país", "#f4f5f7": "Branco", "#d9dde3": "Gelo", "#9aa2ad": "Prata", "#565d69": "Chumbo", "#262b35": "Grafite", "#101319": "Preto",
	"#e8112d": "Vermelho", "#c4152a": "Escarlate", "#8c1327": "Vinho", "#5e0f22": "Bordô", "#ff5a3c": "Coral", "#ff7a1a": "Laranja", "#d95f0e": "Terracota",
	"#ffcf1a": "Amarelo", "#f7e04b": "Canário", "#d7a520": "Ouro", "#a8782a": "Ocre", "#6b4a28": "Marrom", "#e9dcc0": "Areia", "#cfe84a": "Limão",
	"#7ac142": "Verde-claro", "#1fa34a": "Verde", "#0b7a3b": "Bandeira", "#0c4f33": "Verde-mata", "#33443a": "Musgo", "#1fc7a8": "Menta", "#0f8f8c": "Turquesa",
	"#0c5a66": "Petróleo", "#6fc3ea": "Celeste", "#2b8fe0": "Azul-claro", "#1457c8": "Royal", "#123a94": "Azul", "#142a5c": "Marinho", "#0c1a38": "Noite",
	"#7a5bd6": "Lilás", "#5a2ca0": "Roxo", "#3a1a66": "Uva", "#f04a94": "Rosa", "#ff9ec4": "Rosa-claro"}
const CORES := {"cor1": "top_col", "cor2": "top_col2", "cor3": "top_col3", "cor_vivo": "trim_col", "cor_baixo": "bot_col", "cor_baixo2": "bot_col2", "cor_meia": "sock_col"}

## Abas do editor: rótulo, campo e opções ou limites do controle.
const ABAS := {
	"Molde": [["Esporte", "kit"], ["Vale para", "uni.alcance", ALCANCE], ["Modelo", "uni.modelo", MODELOS], ["Folga da camisa", "uni.folga", [-1.0, 1.0, 0.05]],
		["Comprimento", "uni.barra", [-1.0, 1.0, 0.05]], ["Camisa", "uni.dentro", DENTRO], ["Folga do calção", "uni.folga2", [-1.0, 1.0, 0.05]],
		["Comprimento do calção", "uni.perna", [-1.0, 1.0, 0.05]], ["Altura do cós", "uni.cos", [-1.0, 1.0, 0.05]]],
	"Gola": [["Gola", "uni.gola", GOLAS], ["Abertura", "uni.decote", [-1.0, 1.0, 0.05]], ["Manga", "uni.manga", MANGAS], ["Ajuste da manga", "uni.manga_aj", [-1.0, 1.0, 0.05]],
		["Punho", "uni.punho", PUNHOS], ["Largura do debrum", "uni.vivo", [-1.0, 1.0, 0.05]], ["Tecido", "uni.tecido", TECIDOS], ["Brilho", "uni.brilho", [-1.0, 1.0, 0.05]]],
	"Estampa": [["Desenho", "uni.estampa", ESTAMPAS], ["Escala", "uni.escala", [-1.0, 1.0, 0.05]], ["Altura do desenho", "uni.altura", [-1.0, 1.0, 0.05]],
		["Contraste", "uni.contraste", [0.0, 1.0, 0.05]], ["Relevo da malha", "uni.relevo", RELEVOS], ["Força do relevo", "uni.relevo_f", [0.0, 1.0, 0.05]], ["Calção", "uni.baixo", CALCAO],
		["Lateral", "uni.lateral", CamisaBasquete.LATERAIS]],
	"Cores": [["Camisa", "uni.cor1", AMOSTRAS], ["Segunda cor", "uni.cor2", AMOSTRAS], ["Terceira cor", "uni.cor3", AMOSTRAS], ["Debrum", "uni.cor_vivo", AMOSTRAS],
		["Calção", "uni.cor_baixo", AMOSTRAS], ["Detalhe do calção", "uni.cor_baixo2", AMOSTRAS], ["Meia", "uni.cor_meia", AMOSTRAS], ["Letras e números", "uni.cor_num", AMOSTRAS],
		["Calçado", "uni.cor_pe", AMOSTRAS], ["Detalhe do calçado", "uni.cor_pe2", AMOSTRAS]],
	"Acabamento": [["Altura da meia", "uni.meia", [-1.0, 1.0, 0.05]], ["Desenho da meia", "uni.meia_des", MEIAS], ["Calçado", "uni.tenis", CALCADOS],
		["Letras", "uni.fonte", LETRAS], ["Números", "uni.numero", NUMEROS], ["Tamanho do número", "uni.numero_t", [-1.0, 1.0, 0.05]], ["Nome nas costas", "uni.nome", SIM], ["Escudo", "uni.escudo", SIM],
		["Sortear uniforme", "sortear_uniforme"], ["Voltar ao do esporte", "limpar_uniforme"]]
}
## Valor de cada campo quando a pessoa nunca mexeu nele.
const PADRAO := {"alcance": 0, "modelo": "", "gola": "", "manga": "", "tecido": "", "punho": -1, "dentro": -1, "estampa": -1, "relevo": -1, "baixo": -1, "meia_des": -1,
	"numero": -1, "fonte": -1, "lateral": -1, "nome": -1, "escudo": -1, "tenis": -1, "contraste": 1.0, "relevo_f": 0.5}


static func padrao(campo: String) -> Variant:
	return PADRAO.get(campo, "" if campo.begins_with("cor") else 0.0)


## Campos que fazem sentido para esta peça.
static func campos(aba: String, kind: String) -> Array:
	var fora: Array[String] = []
	if kind != "basquete":
		fora.append("lateral")
	if kind in FIXO:
		fora.append_array(["fonte", "modelo", "dentro", "gola", "decote", "manga", "punho", "vivo", "tecido", "brilho", "estampa", "escala", "altura", "contraste", "relevo", "relevo_f", "baixo",
			"cor1", "cor2", "cor3", "cor_vivo", "cor_baixo", "cor_baixo2", "cor_num", "numero", "numero_t", "nome", "escudo"])
	elif kind in JUSTO:
		fora.append_array(["modelo", "folga", "folga2", "barra", "dentro", "cos", "nome", "escudo", "relevo", "relevo_f"])
		if kind in ["natacao", "sunga", "polo"]:
			fora.append_array(["fonte", "gola", "decote", "manga", "manga_aj", "punho", "tecido", "meia", "meia_des", "tenis", "cor_meia", "cor_pe", "cor_pe2", "numero", "numero_t"])
	if kind == "inverno":
		fora.append_array(["estampa", "escala", "altura", "contraste", "gola", "decote", "tecido", "baixo"])      # o corte da neve depende do molde
	return (ABAS[aba] as Array).filter(func(f: Array) -> bool: return not str(f[1]).trim_prefix("uni.") in fora)


## As escolhas que valem para esta pessoa nesta peça: primeiro as da seleção, por cima as dela.
static func regra(p: Dictionary, kind: String) -> Dictionary:
	var o := {}
	var times: Dictionary = Save.d.get("uniformes", {})
	var pais: Dictionary = times.get(str(p.get("pais", "")), {})
	o.merge(pais.get(kind, {}), true)
	var uni: Variant = (p.get("spec", {}) as Dictionary).get("uni", {})
	if uni is Dictionary:
		var meu: Dictionary = (uni as Dictionary).get(kind, {})
		if int(meu.get("alcance", 0)) == 1:
			o = {}                       # a ficha aberta no editor já traz o desenho inteiro da seleção
		for c: String in meu:
			if meu[c] != padrao(c):
				o[c] = meu[c]
	return o


## Guarda o desenho para a delegação inteira.
static func guarda(cod: String, kind: String, u: Dictionary) -> void:
	var times: Dictionary = Save.d.get("uniformes", {})
	var pais: Dictionary = times.get(cod, {})
	var novo := {}
	for c: String in u:
		if c != "alcance" and u[c] != padrao(c):
			novo[c] = u[c]
	if novo.is_empty():
		pais.erase(kind)
	else:
		pais[kind] = novo
	times[cod] = pais
	Save.d["uniformes"] = times


static func _n(u: Dictionary, c: String) -> float:
	return clampf(float(u.get(c, padrao(c))), -1.0, 1.0)


## Recorte, medidas, estampa e cores. Antes de Kits._fit, que dá a sobra de tecido e confere os limites.
static func forma(sp: Dictionary, k: Dictionary, u: Dictionary, kind: String, away: bool, evita: String) -> void:
	if u.is_empty():
		return
	var fixo := kind in FIXO
	var solto := not fixo and not kind in JUSTO
	if solto:
		_modelo(sp, k, str(u.get("modelo", "")))
	if not fixo:
		_gola(k, str(u.get("gola", "")))
		_manga(k, str(u.get("manga", "")))
	var up := float(sp.get("folga_cima", 0.0))
	var lo := float(sp.get("folga_baixo", 0.0))
	if up > 0.0:
		sp["folga_cima"] = clampf(up * (1.0 + 0.62 * _n(u, "folga")), 0.08, 1.7)
	elif _n(u, "folga") > 0.0 and solto:
		sp["folga_cima"] = 0.9 * _n(u, "folga")
	if lo > 0.0:
		sp["folga_baixo"] = clampf(lo * (1.0 + 0.58 * _n(u, "folga2")), 0.10, 1.65)
	elif _n(u, "folga2") > 0.0 and solto:
		sp["folga_baixo"] = 0.9 * _n(u, "folga2")
	if solto:
		if int(u.get("dentro", -1)) >= 0:
			k["tucked"] = int(u["dentro"]) == 1
		if float(k["top_hem"]) < 0.42:
			k["top_hem"] = clampf(float(k["top_hem"]) - 0.115 * _n(u, "barra"), -0.16, 0.36)
		else:
			k["top_hem"] = clampf(float(k["top_hem"]) - 0.10 * _n(u, "barra"), 0.36, 0.60)
		if float(k.get("bot_on", 1.0)) > 0.5 and k.has("bot_waist"):
			k["bot_waist"] = clampf(float(k["bot_waist"]) + 0.055 * _n(u, "cos"), 0.23, 0.42)
	if float(k.get("top_sleeve", -1.0)) > 0.0:
		k["top_sleeve"] = clampf(float(k["top_sleeve"]) + 0.16 * _n(u, "manga_aj"), 0.10, 0.985)
	if k.has("bot_leg") and float(k.get("bot_on", 1.0)) > 0.5:
		var perna := float(k["bot_leg"])
		if float(k.get("bot_cut", 0.0)) > 0.0 and _n(u, "perna") > 0.05:
			# na pista e na areia cada atleta escolhe entre sunquíni, short e bermuda colada
			k["bot_cut"] = 0.0
			k["bot_leg"] = lerpf(0.13, 0.40, _n(u, "perna"))
		else:
			k["bot_leg"] = clampf(perna + (0.13 if perna < 0.6 else 0.20) * _n(u, "perna"), 0.10, 0.965)
	if sp.has("saia"):
		sp["saia"] = clampf(float(sp["saia"]) - 0.10 * _n(u, "perna"), -0.32, -0.02)
		k["skirt_hem"] = sp["saia"]
	if fixo:
		return
	var neck: Vector4 = k["top_neck"]
	if neck.y < 0.999 and neck.x > 0.0:
		neck.x = clampf(neck.x + 0.055 * _n(u, "decote"), 0.035, 0.26)
		neck.z = clampf(neck.z + 0.05 * _n(u, "decote"), 0.30, 0.56)
		k["top_neck"] = neck
	k["trim_w"] = clampf(float(k.get("trim_w", 0.012)) * pow(2.4, _n(u, "vivo")), 0.003, 0.030)
	if int(u.get("punho", -1)) >= 0:
		k["punho"] = int(u["punho"])
	if u.get("tecido", "") != "":
		k["pano"] = str(u["tecido"])
		k["tela"] = 1.0 if k["pano"] == "furos" else 0.0
		if k["pano"] == "cetim":
			k["cloth_gloss"] = maxf(0.62, float(k.get("cloth_gloss", 0.15)))
	k["cloth_gloss"] = clampf(float(k.get("cloth_gloss", 0.15)) + 0.42 * _n(u, "brilho"), 0.02, 0.88)
	if int(u.get("estampa", -1)) >= 0 and kind != "inverno":
		k["top_pattern"] = int(u["estampa"])
		k["recorte"] = 0.0 if solto else 0.35
		if kind == "basquete" and int(k["top_pattern"]) > 0:
			k["basq"] = 2                # a estampa escolhida não disputa espaço com as faixas da seleção
	if kind == "basquete" and int(u.get("lateral", -1)) >= 0:
		k["basq"] = int(u["lateral"])
	if int(u.get("fonte", -1)) >= 0:
		k["letra_bloco"] = int(u["fonte"]) == 1
		k["glyphs"] = AthleteBody.glyphs(k["letra_bloco"])
	if int(u.get("baixo", -1)) >= 0 and kind != "inverno":
		k["bot_pattern"] = int(u["baixo"])
	k["estampa_aj"] = Vector4(pow(2.1, _n(u, "escala")), 0.22 * _n(u, "altura"), clampf(float(u.get("contraste", 1.0)), 0.0, 1.0), 0.0)
	_cores(k, u, away, evita)
	if absf(_n(u, "meia")) > 0.0:
		var cano := float(k.get("sock", 0.0))
		k["sock"] = clampf(cano + 0.30 * _n(u, "meia"), 0.04, maxf(0.62, cano))
	if int(u.get("meia_des", -1)) >= 0:
		k["meia_des"] = int(u["meia_des"])


static func _modelo(sp: Dictionary, k: Dictionary, m: String) -> void:
	var manga := float(k.get("top_sleeve", 0.3))
	var perna := float(k.get("bot_leg", 0.3))
	var curta := perna < 0.6
	if COLLECTION.has(m):
		var c: Array = COLLECTION[m]
		sp.merge({"folga_cima":c[0], "folga_baixo":c[1]}, true)
		k.merge({"top_sleeve":c[2], "top_hem":c[3], "tucked":c[5], "pano":c[7], "cloth_gloss":c[8],
			"tela":1.0 if c[7] == "furos" else 0.0, "punho":c[9], "top_pattern":c[10], "bot_pattern":c[11],
			"elastico":1.0, "recorte":0.0}, true)
		if curta and float(k.get("bot_on", 1.0)) > 0.5:
			k["bot_leg"] = c[4]
			k["bot_cut"] = 0.0
		_gola(k, c[6])
		return
	match m:
		"classico":
			sp.merge({"folga_cima": 0.80, "folga_baixo": 0.95}, true)
			k.merge({"top_sleeve": 0.355, "top_hem": 0.06, "tucked": false, "elastico": 1.0}, true)
		"slim":
			sp.merge({"folga_cima": 0.34, "folga_baixo": 0.55}, true)
			k.merge({"top_hem": 0.085, "bot_leg": perna - 0.035 if curta else perna, "tucked": false}, true)
			if manga > 0.0 and manga < 0.6:
				k["top_sleeve"] = 0.27
		"retro":
			sp.merge({"folga_cima": 0.92, "folga_baixo": 0.72}, true)
			k.merge({"top_sleeve": 0.40, "top_hem": 0.10, "tucked": true, "elastico": 1.0, "bot_leg": 0.215 if curta else perna}, true)
			_gola(k, "polo")
		"largo":
			sp.merge({"folga_cima": 1.45, "folga_baixo": 1.45}, true)
			k.merge({"top_sleeve": 0.49, "top_hem": 0.02, "tucked": false, "elastico": 1.0, "bot_leg": 0.455 if curta else perna}, true)
		"regata":
			sp["folga_cima"] = maxf(0.55, float(sp.get("folga_cima", 0.0)))
			_manga(k, "sem")
		"longa":
			_manga(k, "longa")
		"compressao":
			sp.merge({"folga_cima": 0.0, "folga_baixo": 0.0}, true)
			k.merge({"top_sleeve": 0.33, "top_hem": 0.13, "elastico": 0.0, "bot_leg": 0.42 if curta else perna, "tucked": false, "cloth_gloss": 0.34}, true)


## Cada seleção tem a sua gola, sempre a mesma no esporte. "" é a do molde.
const DA_SELECAO := {"futebol": ["", "careca", "polo", "v", "cruzada", "henley", "careca"], "volei": ["", "careca", "v", "cruzada", "careca"],
	"rugby": ["", "polo", "careca"], "raquete": ["polo", "careca", "henley", "polo", "v"]}


static func gola_da_selecao(k: Dictionary, kind: String, cod: String) -> void:
	if not DA_SELECAO.has(kind):
		return
	var lista: Array = DA_SELECAO[kind]
	var g: String = "v" if cod == "BRA" and kind == "futebol" else lista[hash(cod + "gola") % lista.size()]
	# sem manga não há onde assentar a aba da polo nem a carcela
	if float(k["top_sleeve"]) < 0.0 and g in ["polo", "henley"]:
		g = "v"
	_gola(k, g)


static func _gola(k: Dictionary, g: String) -> void:
	var n: Vector4 = k["top_neck"]
	var alca := n.w
	match g:
		"careca": n = Vector4(0.052, 0.0, 0.35, alca)
		"canoa": n = Vector4(0.070, 0.0, 0.53, alca)
		"v": n = Vector4(0.115, 0.86, 0.36, alca)
		"v_fundo": n = Vector4(0.200, 0.93, 0.38, alca)
		"cruzada": n = Vector4(0.125, 0.86, 0.36, alca)
		"polo": n = Vector4(0.074, 0.92, 0.355, alca)
		"henley": n = Vector4(0.055, 0.10, 0.35, alca)
		"alta": n = Vector4(-0.045, 0.0, 0.42, alca)
		"nadador": n = Vector4(0.125, 0.0, 0.36, 0.585)
		_: return
	k["top_neck"] = n
	k["gola"] = {"polo": 1, "henley": 2, "cruzada": 3}.get(g, -1)      # −1 tira a carcela do molde do esporte
	if g == "nadador":
		k["top_sleeve"] = -1.0


static func _manga(k: Dictionary, m: String) -> void:
	if m == "":
		return
	k["top_sleeve"] = {"sem": -1.0, "cava": 0.13, "curta": 0.29, "meia": 0.50, "tres": 0.71, "longa": 0.945}[m]


## A cor de casa. O reserva continua invertendo as cores do país, e ninguém fica com a camisa do adversário.
static func _cores(k: Dictionary, u: Dictionary, away: bool, evita: String) -> void:
	if away:
		return
	var c1 := str(u.get("cor1", ""))
	if evita != "" and c1 != "":
		var a := Color(c1)
		var b := Color(evita)
		if Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.42:
			return
	for c: String in CORES:
		if str(u.get(c, "")) != "":
			k[CORES[c]] = Color(str(u[c]))
	if c1 != "":
		k["text_col"] = Kits.ink(Color(c1))
	if str(u.get("cor_num", "")) != "":
		k["text_col"] = Color(str(u["cor_num"]))


## Depois do molde pronto: identificação, relevo e calçado.
static func acaba(k: Dictionary, u: Dictionary, kind: String) -> void:
	if u.is_empty() or kind in FIXO:
		return
	if int(u.get("relevo", -1)) >= 0:
		k["sub"] = int(u["relevo"])
	k["sub_forca"] = 2.0 * clampf(float(u.get("relevo_f", 0.5)), 0.0, 1.0)
	if int(u.get("numero", -1)) >= 0:
		k["num_estilo"] = int(u["numero"])
	k["num_escala"] = 1.0 + 0.28 * _n(u, "numero_t")
	if int(u.get("escudo", -1)) == 0:
		k["crest"] = 0.0
	if int(u.get("nome", -1)) == 0:
		k["nome_prop"] = Vector2.ZERO
	if int(u.get("tenis", -1)) >= 0 and k.has("shoe_edition"):
		k["shoe_edition"] = int(u["tenis"])
	if str(u.get("cor_pe", "")) != "":
		k["shoe_col"] = Color(str(u["cor_pe"]))
	if str(u.get("cor_pe2", "")) != "":
		k["shoe_col2"] = Color(str(u["cor_pe2"]))


## Um uniforme inteiro que combina: três cores que se separam, um molde e um desenho.
static func sorteia(kind: String, cod: String, rg: RandomNumberGenerator) -> Dictionary:
	var u := {}
	var cores := AMOSTRAS.keys().slice(1)
	var base: Array[Color] = [Person.col(cod, 0), Person.col(cod, 1), Person.col(cod, 2)]
	if rg.randf() < 0.55:
		# as cores do país em outra ordem
		var i := rg.randi() % 3
		u["cor1"] = "#" + base[i].to_html(false)
		u["cor2"] = "#" + base[(i + 1) % 3].to_html(false)
		u["cor3"] = "#" + base[(i + 2) % 3].to_html(false)
	else:
		var a := str(cores[rg.randi() % cores.size()])
		var tent := 0
		var b := a
		while tent < 30 and absf(Color(b).get_luminance() - Color(a).get_luminance()) < 0.25:
			b = str(cores[rg.randi() % cores.size()])
			tent += 1
		u["cor1"] = a
		u["cor2"] = b
		u["cor3"] = str(cores[rg.randi() % cores.size()])
	if not kind in FIXO:
		u["cor_baixo"] = u[["cor1", "cor2", "cor2", "cor3"][rg.randi() % 4]]
		u["cor_vivo"] = u[["cor2", "cor3"][rg.randi() % 2]]
		u["cor_meia"] = u[["cor1", "cor2"][rg.randi() % 2]]
		var est := ESTAMPAS.keys().slice(1)
		u["estampa"] = est[rg.randi() % est.size()]
		u["escala"] = snappedf(rg.randf_range(-0.7, 0.7), 0.05)
		u["relevo"] = rg.randi_range(0, 9)
		u["meia_des"] = rg.randi_range(0, 6)
		u["baixo"] = [0, 20, 30, 31, 32][rg.randi() % 5]
	if not kind in FIXO and not kind in JUSTO:
		var mo := MODELOS.keys()
		u["modelo"] = mo[rg.randi() % mo.size()]
		if u["modelo"] in ["", "slim", "classico", "largo", "longa"]:
			u["gola"] = ["", "careca", "v", "polo", "henley", "cruzada", "canoa"][rg.randi() % 7]
		u["punho"] = rg.randi_range(0, 3)
	return u
