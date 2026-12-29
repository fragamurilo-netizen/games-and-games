class_name Kits
extends RefCounted
const Collection := preload("res://scripts/core/collection.gd")
## Uniformes por esporte: cada um devolve [ajustes do corpo, uniforme].


# Os mesmos índices de CUT_* em athlete_kit.gdshader.
enum Cut {
	BASE, SPRINT, AQUATIC, POLO, GYM, WEIGHT, WRESTLING,
	GI, BOXING, FENCING, FOOTBALL, KEEPER, HOCKEY, RUGBY,
	BASKETBALL, VOLLEYBALL, BEACH, RACKET, CYCLING, ROWING, NEOPRENE,
	VEST, PRECISION, RIDING, SKATE, CLIMBING, BASEBALL, CRICKET,
	OFFICIAL, STAFF
}


## Licenciadores fictícios dos Jogos Mundiais. O fornecedor de cada
## delegação é o mesmo no uniforme principal, no reserva e no do goleiro.
const SUPPLIERS := ["RUVEKO", "TYZORA", "VELTRU"]


static func code(s: String, where := 1) -> Vector4i:
	var a := Vector4i(-1, -1, -1, where)
	for i in mini(3, s.length()):
		var o := s.unicode_at(i)
		a[i] = o - 65 if o >= 65 else 26 + o - 48
	return a


static func number(n: int, where := 2) -> Vector4i:
	var s := str(n)
	var a := Vector4i(-1, -1, -1, where)
	for i in mini(3, s.length()):
		a[i] = 26 + s.unicode_at(i) - 48
	return a


static func ink(c: Color) -> Color:
	return Color("#101426") if c.get_luminance() > 0.45 else Color.WHITE


## A primeira cor da lista que não se confunde com nenhuma das outras. Se todas se confundem, a que mais se afasta.
static func longe(lista: Array[Color], outras: Array) -> Color:
	var melhor := lista[0]
	var folga := -1.0
	for cor in lista:
		var perto := INF
		for o: Color in outras:
			perto = minf(perto, Vector3(cor.r - o.r, cor.g - o.g, cor.b - o.b).length())
		if perto > 0.42:
			return cor
		if perto > folga:
			folga = perto
			melhor = cor
	return melhor


## Camisa, segunda cor e terceira cor. O reserva inverte as duas primeiras; `evita`, na ficha, é a camisa do outro time.
static func cores(p: Dictionary, away := false) -> Array[Color]:
	var cod: String = p["pais"]
	if Collection.choice(p) in [1,4,7]:
		away = not away
	var a := Person.col(cod, 1 if away else 0)
	var b := Person.col(cod, 0 if away else 1)
	var c := Person.col(cod, 2)
	var evita := str((p.get("spec", {}) as Dictionary).get("evita", ""))
	if evita != "":
		var deles := Color(evita)
		a = longe([a, b, c, Color("#f2f2ee"), Color("#14213d")], [deles])
		b = longe([Person.col(cod, 0 if away else 1), c, Color("#f2f2ee"), Color("#14213d"), Color("#949eac")], [deles, a])
	return [a, b, c]


static func make(kind: String, p: Dictionary, away := false) -> Array:
	var cod: String = p["pais"]
	var tons := cores(p, away)
	var a := tons[0]
	var b := tons[1]
	var c := tons[2]
	var fem: bool = p["sexo"] == "f"
	var event := str(p.get("prova_id", ""))
	var mode := str((p.get("spec", {}) as Dictionary).get("modalidade", ""))
	var indoor := (mode == "futsal" or event.begins_with("futsal_")) and kind in ["futebol", "goleiro"]
	var quadra := indoor or event.begins_with("hand_")      # piso de quadra pede sola lisa, sem trava
	var beach_soccer := (mode == "areia" or event.begins_with("areia_")) and kind == "praia"
	# Variações estáveis por seleção. O segundo uniforme inverte as cores.
	var pat := int(hash(cod + kind) % 5)
	var navy := Color("#111d35")
	var dark := a.darkened(0.14) if a.get_luminance() < 0.24 else navy
	var accent := c if absf(c.get_luminance() - a.get_luminance()) > 0.26 else b
	var sp := {"tenis": true}
	var k := {"design": Cut.BASE, "tucked": false, "undershirt": false, "top_col": a, "top_col2": b, "top_col3": c, "trim_col": b, "bot_col": a, "bot_col2": b,
		"text_col": ink(a), "code": code(cod, 1),
		"top_neck": Vector4(0.11, 0, 0.42, 0.72), "shoe_col": Color("#f2f2f2"), "shoe_col2": a, "sock_col": Color("#f0f0f0"), "cloth_gloss": 0.15}
	match kind:
		"atletismo":
			k.merge({"top_sleeve": -1.0, "top_pattern": 0, "design": Cut.SPRINT, "bot_col": dark, "bot_col2": a, "trim_w": 0.007,
				"shoe_col": Color("#ff5a4e") if a.r < 0.7 else Color("#d8ff3a"), "number": number(p["num"] + 100, 1), "bib": 1.0}, true)
			if fem:
				k.merge({"top_hem": 0.52, "bot_leg": 0.1, "bot_waist": 0.33, "bib": 0.0, "number": Vector4i(-1, -1, -1, 0)}, true)
			else:
				k.merge({"top_hem": 0.29, "bot_waist": 0.31, "bot_leg": 0.37, "tucked": true}, true)
		"fundo":
			# regata justa por dentro do short curto de corrida
			sp.merge({"folga_cima": 0.0, "folga_baixo": 0.6 if not fem else 0.0}, true)
			k.merge({"top_sleeve": -1.0, "top_hem": 0.22 if not fem else 0.5, "top_pattern": 1, "bot_col": dark, "trim_w": 0.008,
				"tucked": not fem, "elastico": 1.0 if not fem else 0.0, "bot_leg": 0.17 if not fem else 0.12, "bot_waist": 0.32, "shoe_col": Color("#d8ff3a"),
				"number": number(p["num"] + 100, 1), "bib": 1.0 if not fem else 0.0}, true)
			if fem:
				k["number"] = Vector4i(-1, -1, -1, 0)
		"arremesso":
			sp.merge({"folga_cima": 0.72, "folga_baixo": 0.35}, true)
			k.merge({"top_sleeve": 0.22, "top_hem": 0.07, "top_pattern": 1, "bot_col": dark, "trim_w": 0.008, "bot_leg": 0.31,
				"number": number(p["num"] + 100, 1), "bib": 1.0}, true)
		"natacao":
			sp["tenis"] = false
			if fem:
				k.merge({"top_sleeve": -1.0, "top_hem": 0.15, "top_neck": Vector4(0.16, 0, 0.42, 0.6), "bot_leg": 0.415, "bot_waist": 0.36, "top_pattern": 0}, true)
			else:
				k.merge({"top_on": 0.0, "bot_leg": 0.45, "bot_waist": 0.2}, true)
			k.merge({"cap": 1.0, "cap_col": a, "cloth_gloss": 0.5, "wet": 1.0}, true)
			sp["cabelo"] = ""
		"sunga":
			sp["tenis"] = false
			if fem:
				k.merge({"top_sleeve": -1.0, "top_hem": -0.3, "top_neck": Vector4(0.18, 0, 0.42, 0.62), "top_cut": 0.24, "bot_on": 0.0, "top_pattern": 0}, true)
			else:
				# corte reto: com a coxa levantada (carpado, grupado) a sunga curta sumia da vista
				k.merge({"top_on": 0.0, "bot_leg": 0.135, "bot_waist": 0.24}, true)
			k.merge({"wet": 1.0, "cloth_gloss": 0.45}, true)
		"collant":
			sp["tenis"] = false
			if fem:
				k.merge({"top_sleeve": 0.9, "top_hem": -0.3, "top_neck": Vector4(0.2, 0.2, 0.42, 0.7), "top_cut": 0.22, "bot_on": 0.0,
					"top_pattern": 0, "cloth_gloss": 0.7, "brilho": 1.0}, true)
			else:
				k.merge({"top_sleeve": -1.0, "top_hem": 0.26, "bot_waist": 0.29, "tucked": true, "bot_leg": 0.95,
					"bot_col": Color("#f4f4f4") if a.get_luminance() < 0.8 else c, "top_neck": Vector4(0.16, 0, 0.42, 0.62), "top_pattern": 0, "sock": 0.1}, true)
			k.merge({"design": Cut.GYM, "trim_w": 0.006, "code": code(cod, 2)}, true)
		"collant_curto":
			sp["tenis"] = false
			k.merge({"top_sleeve": -1.0, "top_hem": -0.3, "bot_leg": 0.18 if not fem else 0.1, "top_neck": Vector4(0.16, 0, 0.42, 0.62),
				"top_pattern": 0, "design": Cut.GYM, "trim_w": 0.006, "code": code(cod, 2), "cloth_gloss": 0.6}, true)
		"peso":
			k.merge({"top_sleeve": -1.0, "top_hem": 0.08, "design": Cut.WEIGHT, "bot_col": dark, "bot_col2": a, "bot_leg": 0.36,
				"top_neck": Vector4(0.24, 0, 0.42, 0.62), "top_pattern": 0, "belt": 1.0, "belt_col": Color("#6a4326"), "trim_w": 0.014}, true)
		"luta":
			k.merge({"top_sleeve": -1.0, "top_hem": 0.15, "design": Cut.WRESTLING, "bot_leg": 0.36, "top_neck": Vector4(0.27, 0, 0.42, 0.62),
				"top_pattern": 0, "trim_w": 0.02, "shoe_col": a.darkened(0.3)}, true)
		"judogi", "judogi_azul":
			sp.merge({"tenis": false, "folga_cima": 1.03, "folga_baixo": 1.10}, true)
			var w := Color("#edece7") if kind == "judogi" else Color("#204490")
			k.merge({"top_sleeve": 0.946, "top_hem": -0.20, "top_neck": Vector4(0.085 if fem else 0.308, 1.0, 0.46, 0.6), "top_col": w, "top_pattern": 0,
				"trim_col": w.darkened(0.12), "trim_w": 0.027, "bot_leg": 0.92, "bot_col": w,
				"design": Cut.GI, "undershirt": fem, "belt": 1.0, "belt_col": Color("#22232c"), "text_col": ink(w), "code": code(cod, 2)}, true)
		"dobok":
			sp.merge({"tenis": false, "folga_cima": 1.04, "folga_baixo": 1.12, "dobok": true, "colete": true, "casco": true}, true)
			k.merge({"top_sleeve": 0.887, "glove": 0.35, "glove_col": Color("#f4f4f4"), "top_hem": -0.14, "dobok": true, "top_neck": Vector4(0.205, 1.0, 0.46, 0.6), "top_col": Color("#f6f6f6"),
				"top_pattern": 0, "trim_col": Color("#15151a"), "trim_w": 0.027, "bot_leg": 0.95, "bot_col": Color("#f6f6f6"),
				"design": Cut.GI, "belt": 1.0, "belt_col": Color("#25262d"), "text_col": Color("#15151a"), "code": code(cod, 2)}, true)
		"boxe", "boxe_azul":
			sp.merge({"folga_cima": 0.4, "folga_baixo": 1.15}, true)
			var bc := Color("#c8182c") if kind == "boxe" else Color("#1c54c0")
			k.merge({"top_sleeve": -1.0, "top_hem": 0.355, "top_neck": Vector4(0.14, 0.08, 0.44, 0.75), "design": Cut.BOXING, "tucked": true, "trim_w": 0.008, "top_col": bc,
				"top_pattern": 0, "elastico": 2.0, "bot_leg": 0.405, "bot_col": bc, "bot_waist": 0.383, "glove": 0.64, "glove_col": bc,
				"trim_col": Color.WHITE, "text_col": Color.WHITE,
				"shoe_col": Color("#f4f4f4"), "code": code(cod, 2)}, true)
		"esgrima":
			sp.merge({"folga_cima": 0.45, "folga_baixo": 0.35}, true)
			k.merge({"top_sleeve": 0.98, "top_hem": -0.03, "top_neck": Vector4(-0.05, 0, 0.42, 0.7), "top_col": Color("#f4f5f8"),
				"top_pattern": 0, "design": Cut.FENCING, "trim_col": Color("#dfe1e7"), "trim_w": 0.007, "bot_leg": 0.57,
				"bot_col": Color("#f4f5f8"), "sock": 0.95, "sock_col": Color("#f4f5f8"),
				"glove": 1.0, "glove_col": Color("#e8e8ec"), "text_col": a if a.get_luminance() < 0.7 else c, "code": code(cod, 2)}, true)
			# colete metálico: no florete cobre o tronco, no sabre também as mangas
			if event.begins_with("florete"):
				k["top_pattern"] = 60
			elif event.begins_with("sabre"):
				k["top_pattern"] = 61
		"futebol":
			sp.merge({"folga_cima": 0.72 if not fem else 0.60, "folga_baixo": 1.02 if not fem else 0.90}, true)
			k.merge({"top_sleeve": 0.30 if not fem else 0.27, "top_hem": 0.063, "tela": 1.0, "elastico": 1.0, "top_pattern": [0, 1, 3, 5, 7, 11, 23, 0, 25, 13][int(hash(cod + kind) % 10)],
				"design": Cut.FOOTBALL, "top_neck": Vector4(0.089, 0.64, 0.392, 0.69), "trim_w": 0.0115, "bot_leg": 0.355 if not fem else 0.305, "bot_waist": 0.3,
				"bot_col": b, "sock": 0.45, "sock_col": a, "number": number(p["num"], 3), "code": code("", 0)}, true)
			if cod == "BRA" and not away:
				k.merge({"sock_col": Color("#f5f6f9"), "top_pattern": 0, "bot_col": c}, true)
		"goleiro":
			sp.merge({"folga_cima": 0.73, "folga_baixo": 0.91, "cotoveleiras": true}, true)
			var gk := _keeper_color(a)
			k.merge({"top_sleeve": 0.937, "top_hem": 0.065, "tela": 0.76, "elastico": 1.0, "top_col": gk, "top_pattern": 0, "design": Cut.KEEPER,
				"trim_col": navy, "trim_w": 0.010, "top_col2": gk.lerp(navy, 0.56), "top_col3": gk.lightened(0.38),
				"top_neck": Vector4(0.088, 0.47, 0.402, 0.69), "bot_leg": 0.36, "bot_waist": 0.31, "bot_col": gk.darkened(0.20), "sock": 0.45,
				"sock_col": gk, "number": number(1, 3), "text_col": Color("#101426"),
				"glove": 1.0, "glove_col": Color("#f4f4f4"), "code": code("", 0)}, true)
		"hoquei":
			sp.merge({"folga_cima": 0.9 if not fem else 0.4, "folga_baixo": 0.9 if not fem else 0.0}, true)
			k.merge({"top_sleeve": 0.32 if not fem else -1.0, "top_hem": 0.08 if not fem else 0.21, "tela": 1.0, "elastico": 1.0,
				"top_pattern": 7, "design": Cut.HOCKEY, "bot_leg": 0.29 if not fem else 0.12, "bot_waist": 0.3,
				"bot_col": b if b.get_luminance() < 0.85 else c, "sock": 0.45, "sock_col": a, "number": number(p["num"], 3), "code": code("", 0)}, true)
			if fem:
				sp["saia"] = -0.11
				k["skirt_hem"] = -0.11
		"polo":
			sp.merge({"tenis": false, "cabelo": ""}, true)
			if fem:
				k.merge({"top_sleeve": -1.0, "top_hem": -0.3, "top_neck": Vector4(0.12, 0, 0.42, 0.66), "top_cut": 0.16, "bot_on": 0.0, "top_pattern": 0}, true)
			else:
				k.merge({"top_on": 0.0, "bot_leg": 0.125, "bot_waist": 0.23}, true)
			k.merge({"wet": 1.0, "cloth_gloss": 0.5, "cap": 1.0, "cap_col": a}, true)
		"rugby":
			sp.merge({"folga_cima": 0.4, "folga_baixo": 0.7}, true)
			k.merge({"top_sleeve": 0.29, "top_hem": 0.26, "tucked": true, "elastico": 1.0, "tela": 1.0, "top_pattern": 6 if pat % 2 else 7, "trim_w": 0.014,
				"design": Cut.RUGBY, "bot_leg": 0.24, "bot_waist": 0.3, "bot_col": b, "sock": 0.43, "sock_col": a, "number": number(p["num"], 2)}, true)
		"basquete":
			# Regata por dentro do cós: a barra solta atravessava o calção
			# ao levantar o joelho na bandeja e na arrancada.
			sp.merge({"folga_cima": 0.86 if not fem else 0.60, "folga_baixo": 1.30 if not fem else 1.05}, true)
			k.merge({"top_sleeve": -1.0, "top_hem": 0.285, "tela": 1.0, "elastico": 1.0, "top_neck": Vector4(0.150, 0.80, 0.405, 0.78),
				"top_pattern": 0, "design": Cut.BASKETBALL, "tucked": true, "bot_leg": 0.432 if not fem else 0.375, "bot_waist": 0.325,
				"number": number(p["num"], 3), "sock": [0.17, 0.23, 0.27][posmod(int(p["num"]), 3)], "code": code(cod, 1)}, true)
			CamisaBasquete.veste(k, cod, tons)
		"volei":
			sp.merge({"folga_cima": 0.66 if not fem else 0.25, "folga_baixo": 0.92 if not fem else 0.0}, true)
			k.merge({"top_sleeve": 0.28 if not fem else 0.18, "top_hem": 0.078 if not fem else 0.165, "tela": 1.0,
				"elastico": 1.0 if not fem else 0.0, "top_pattern": [0, 24, 25, 22, 0, 19, 23][int(hash(cod + kind) % 7)], "design": Cut.VOLLEYBALL, "trim_w": 0.009,
				"bot_leg": 0.305 if not fem else 0.175, "bot_waist": 0.3, "bot_col": b if b.get_luminance() < 0.8 else c,
				"number": number(p["num"], 3), "sock": [0.24, 0.40][posmod(int(p["num"]), 2)], "code": code("", 0)}, true)
		"praia":
			sp["tenis"] = false
			sp.merge({"folga_cima": 0.6 if not fem else 0.0, "folga_baixo": 0.95 if not fem else 0.0}, true)
			var dk := c if c.get_luminance() < 0.8 else a
			k.merge({"top_sleeve": -1.0, "top_hem": 0.06, "tucked": not fem, "top_pattern": 0, "design": Cut.BEACH, "trim_w": 0.008, "bot_leg": 0.40,
				"bot_waist": 0.3, "bot_col": dk, "elastico": 1.0, "number": number(p["num"] % 2 + 1, 3), "code": code("", 0)}, true)
		"raquete":
			sp.merge({"folga_cima": 0.8 if not fem else 0.3, "folga_baixo": 1.0 if not fem else 0.0}, true)
			k.merge({"top_sleeve": 0.36 if not fem else (-1.0 if pat % 2 else 0.16), "top_hem": 0.085 if not fem else 0.23, "tela": 1.0,
				"elastico": 1.0, "top_pattern": [0, 23, 0, 25, 13][pat], "design": Cut.RACKET, "trim_w": 0.007, "bot_leg": 0.31 if not fem else 0.12, "bot_waist": 0.3,
				"bot_col": Color("#f2f3f6") if a.get_luminance() < 0.7 else navy, "sock": 0.17, "code": code(cod, 2)}, true)
			if fem:
				sp["saia"] = -0.10
				k["skirt_hem"] = -0.10
		"ciclismo":
			k.merge({"top_sleeve": 0.4, "top_hem": 0.21, "top_pattern": 0, "trim_w": 0.008, "design": Cut.CYCLING, "tela": 1.0, "bot_leg": 0.44,
				"bot_col": Color("#15171d"), "sock": 0.3, "cloth_gloss": 0.4, "glove": 0.35, "glove_col": Color("#15151a"), "number": number(p["num"], 2)}, true)
		"remo":
			k.merge({"top_sleeve": -1.0, "top_hem": 0.19, "bot_col": dark, "design": Cut.ROWING, "bot_leg": 0.4, "top_pattern": 1,
				"cloth_gloss": 0.3, "code": code(cod, 3)}, true)
		"vela":
			# roupa de neoprene inteira, botinha e luva; o colete entra na prova
			k.merge({"top_sleeve": 0.92, "top_hem": 0.15, "design": Cut.NEOPRENE, "trim_w": 0.006, "trim_col": navy,
				"top_col": Color("#1d2430"), "top_col2": a, "top_pattern": 1, "bot_leg": 0.93, "bot_col": Color("#1d2430"), "bot_pattern": 20,
				"bot_col2": a, "cloth_gloss": 0.35,
				"glove": 1.0, "glove_col": Color("#1a1d24"), "shoe_col": Color("#1a1d24"), "shoe_col2": a, "sock": 0.3, "sock_col": Color("#1d2430"), "text_col": Color.WHITE, "code": code(cod, 3)}, true)
		"colete":
			k.merge({"top_sleeve": 0.9, "top_hem": 0.03, "top_pattern": 0, "design": Cut.VEST, "bot_col": navy, "bot_leg": 0.4,
				"cloth_gloss": 0.3, "code": code(cod, 3)}, true)
		"neoprene":
			sp["tenis"] = false
			k.merge({"top_sleeve": 0.3, "top_hem": 0.03, "top_pattern": 0, "design": Cut.NEOPRENE, "trim_w": 0.006, "bot_col": navy,
				"bot_leg": 0.42, "wet": 0.7, "cloth_gloss": 0.5, "number": number(p["num"] % 9 + 1, 3), "code": code("", 0)}, true)
		"mira":
			sp.merge({"folga_cima": 0.7, "folga_baixo": 0.5}, true)
			k.merge({"top_sleeve": 0.34, "top_hem": 0.06, "top_pattern": 7, "design": Cut.PRECISION, "trim_w": 0.008, "bot_leg": 0.95,
				"bot_col": Color("#1c2438"), "code": code(cod, 3)}, true)
		"hipismo":
			sp["folga_cima"] = 0.4
			k.merge({"top_sleeve": 0.95, "top_hem": -0.12,
				"top_col": a if a.get_luminance() < 0.5 else (c if c.get_luminance() < 0.5 else Color("#1c2850")), "top_pattern": 0,
				"design": Cut.RIDING, "trim_w": 0.005, "trim_col": navy, "code": code(cod, 2), "top_neck": Vector4(0.2, 1.0, 0.4, 0.6),
				"bot_leg": 0.62, "bot_col": Color("#f2efe6"),
				"sock": 0.40, "sock_col": Color("#17120f"), "shoe_col": Color("#17120f"), "shoe_col2": Color("#17120f"), "glove": 1.0, "glove_col": Color("#f2f2f2")}, true)
			k["text_col"] = ink(k["top_col"])
		"inverno":
			var board := event.begins_with("snow_")
			sp["winter_cut"] = 2 if board else 1
			sp.merge({"casco": true, "folga_cima": 0.79 if board else 0.10, "folga_baixo": 0.82 if board else 0.08}, true)
			k.merge({"top_sleeve": 0.97, "top_hem": 0.11 if board else 0.21, "top_pattern": 6 if board else 7,
				"design": Cut.CYCLING, "trim_w": 0.012, "trim_col": accent, "cloth_gloss": 0.15,
				"top_neck": Vector4(0.125, 1.0, 0.4, 0.6), "bot_leg": 0.96, "bot_waist": 0.31, "bot_pattern": 20,
				"bot_col": dark, "bot_col2": a, "sock": 0.39, "sock_col": navy, "glove": 1.0, "glove_col": navy,
				"shoe_col": navy, "shoe_col2": accent, "number": number(p["num"], 2), "code": code(cod, 3)}, true)
		"skate":
			_street(sp, k, p, a, b, cod)
		"escalada":
			# camiseta regata leve; mulheres com legging, homens com bermuda
			sp["folga_cima"] = 0.5 if not fem else 0.0
			if not fem:
				sp["folga_baixo"] = 0.9
			k.merge({"top_sleeve": -1.0, "top_hem": 0.07 if not fem else 0.12, "elastico": 1.0, "top_pattern": 4, "design": Cut.CLIMBING,
				"trim_w": 0.009, "bot_waist": 0.3, "bot_leg": 0.40 if not fem else 0.9,
				"bot_col": c if c.get_luminance() < 0.8 else a.darkened(0.3), "code": code(cod, 2)}, true)
		"beisebol":
			if str((p.get("spec", {}) as Dictionary).get("cabelo", "")) in ["afro", "topete", "baguncado", "cacheado"]:
				sp["cabelo"] = "curto1"        # não cabe debaixo do boné nem do capacete
			sp.merge({"folga_cima": 0.9, "folga_baixo": 0.85}, true)
			k.merge({"top_sleeve": 0.42, "top_hem": 0.27, "top_pattern": 0, "design": Cut.BASEBALL, "tucked": true, "trim_w": 0.009,
				"bot_leg": 0.8, "bot_waist": 0.31, "bot_col": Color("#f0f0ee"), "bot_pattern": 20, "sock": 0.6, "sock_col": a, "belt_bot": 1.0,
				"belt_col": Color("#15151a"), "number": number(p["num"], 2), "code": code(cod, 2)}, true)
		"cricket":
			if str((p.get("spec", {}) as Dictionary).get("cabelo", "")) in ["afro", "topete", "baguncado", "cacheado"]:
				sp["cabelo"] = "curto1"
			sp.merge({"folga_cima": 0.85, "folga_baixo": 0.9}, true)
			k.merge({"top_sleeve": 0.4, "top_hem": 0.05, "tela": 1.0, "top_pattern": 7, "design": Cut.CRICKET, "trim_w": 0.010, "bot_leg": 0.95,
				"bot_col": a, "number": number(p["num"], 2)}, true)
		"tecnico":
			# Comissão técnica. A polo usa as cores do país no vivo e no escudo.
			sp.merge({"folga_cima": 0.67, "folga_baixo": 0.58}, true)
			k.merge({"top_sleeve": 0.315, "top_hem": 0.065, "top_col": Color("#182138"), "top_col2": a,
				"top_col3": b, "top_pattern": 0, "top_neck": Vector4(0.079, 0.96, 0.365, 0.71), "design": Cut.STAFF,
				"trim_col": a, "trim_w": 0.007, "bot_leg": 0.955, "bot_col": Color("#12192b"), "bot_col2": a,
				"text_col": Color("#f5f6fa"), "code": code("", 0), "number": number(0, 0),
				"shoe_col": Color("#1c2436"), "shoe_col2": Color("#e4e6ea"), "sock_col": navy}, true)
		"arbitro":
			sp.merge({"folga_cima": 0.8, "folga_baixo": 0.85}, true)
			k.merge({"top_sleeve": 0.34, "top_hem": 0.06, "top_col": Color("#17c3b2"), "top_pattern": 0, "design": Cut.OFFICIAL,
				"trim_col": navy, "trim_w": 0.009, "bot_leg": 0.95, "bot_col": Color("#0b1437"), "code": code("", 0)}, true)
			KitJuiz.veste(sp, k, p)
		_:
			push_error("uniforme desconhecido: " + kind)
	if kind in ["natacao", "sunga", "polo"]:
		# O fundo escuro mantém o tecido opaco nas seleções que usam branco.
		k.merge({"design": Cut.POLO if kind == "polo" else Cut.AQUATIC, "top_col": dark, "bot_col": dark,
			"top_col2": a, "bot_col2": a, "top_col3": accent, "trim_col": b, "trim_w": 0.006,
			"text_col": Color.WHITE, "code": code(cod, 3)}, true)
	if kind in ["atletismo", "fundo", "praia", "collant", "collant_curto", "boxe", "boxe_azul"]:
		_performance(sp, k, kind, p, beach_soccer)
		sp["recorte_perna"] = maxf(float(k.get("bot_cut", 0.0)), float(k.get("top_cut", 0.0)))
	if kind == "goleiro" and event.begins_with("hand_"):
		# goleiro do handebol: calça comprida folgada e mão nua
		sp.merge({"folga_baixo": 0.95, "cotoveleiras": false}, true)
		k.merge({"glove": 0.0, "bot_leg": 0.93, "bot_col": Color("#20232c"), "bot_col2": Color("#20232c"), "sock": 0.2}, true)
	elif kind == "goleiro" and event.begins_with("hoq_"):
		# colete e calção acolchoados por baixo do uniforme
		sp.merge({"casco": true, "folga_cima": 1.05, "folga_baixo": 1.0}, true)
		k.merge({"glove": 1.0, "glove_col": Color("#1b1e26"), "bot_leg": 0.44, "bot_col": Color("#20232c"), "bot_col2": Color("#20232c")}, true)
	elif event.begins_with("lax_") and (kind == "goleiro" or not fem):
		sp.merge({"casco": true, "folga_cima": 1.0, "folga_baixo": 1.0, "cotoveleiras": false}, true)
		k.merge({"glove": 1.0, "glove_col": Color("#1b1e26"), "bot_leg": 0.42}, true)
	if indoor:
		k.merge({"tucked": true, "bot_leg": 0.289, "tela": 0.96, "top_hem": 0.166}, true)
		sp["folga_baixo"] = 0.72
	if kind == "ciclismo" and str(p.get("prova_id", "")).begins_with("bmx_race"):
		_street(sp, k, p, a, b, cod)
	if kind in ["beisebol", "cricket", "ciclismo", "vela", "hipismo", "skate", "colete", "arbitro", "esgrima"] and sp.get("casco", true):
		sp["casco"] = true
	Molde.gola_da_selecao(k, kind, cod)
	var u := Collection.rules(p, kind, Molde.regra(p, kind), away)
	Molde.forma(sp, k, u, kind, away, str((p.get("spec", {}) as Dictionary).get("evita", "")))
	if sp["tenis"]:
		var model := preload("res://scripts/athlete/footwear.gd").model("skate" if sp.has("street_style") else ("futebol" if kind == "arbitro" and str(p.get("juiz", "")) == "futebol" else kind))
		if quadra:
			model = preload("res://scripts/athlete/footwear.gd").Style.COURT
		sp["solado"] = model
		k["shoe_model"] = model
		k["shoe_sock_tint"] = k["sock_col"]
		# A combinação de cabedal, recortes e atacadores é estável por
		# atleta. Os modelos de quadra distinguem o pivô do tênis baixo.
		var edition := posmod(int(p["num"]), 3)
		k["shoe_edition"] = edition
		var black := Color("#151c28")
		var cream := Color("#f1f0e8")
		var bright := a if a.get_luminance() > 0.24 else accent
		if kind in ["futebol", "goleiro", "rugby", "hoquei", "beisebol", "cricket"]:
			k["shoe_col"] = [black, cream, Color("#203258")][edition]
			k["shoe_col2"] = [bright, b if b.get_luminance() < 0.62 else black, Color("#ff7446")][edition]
		elif kind == "basquete":
			k["shoe_col"] = [Color("#232331"), cream, Color("#913934")][edition]
			k["shoe_col2"] = [bright, Color("#253358"), cream][edition]
		elif kind in ["volei", "raquete", "esgrima"]:
			k["shoe_col"] = [cream, Color("#dce3e9"), Color("#d5e4dd")][edition]
			k["shoe_col2"] = b if b.get_luminance() < 0.55 else navy
		elif kind == "fundo":
			k["shoe_col"] = [Color("#f55841"), Color("#c1ee53"), Color("#e4f2ee")][edition]
			k["shoe_col2"] = navy
		elif model == preload("res://scripts/athlete/footwear.gd").Style.ROAD:
			k["shoe_col"] = [black, cream, Color("#d6d9e3")][edition]
			k["shoe_col2"] = black if edition else cream
			k["shoe_sock_tint"] = cream
		elif kind.begins_with("boxe"):
			k["shoe_col"] = black
			k["shoe_col2"] = k["top_col"]
	_finish(sp, k, cod)
	if kind == "arbitro":
		k["sponsor_ratio"] = 0.0          # juiz não leva patrocinador no peito
	_fit(sp, k, clampf(float((p.get("spec", {}) as Dictionary).get("caimento", 0.0)), -1.0, 1.0))
	if float(k.get("top_on", 1.0)) < 0.5:
		sp["tem_cima"] = false
	if float(k.get("bot_on", 1.0)) < 0.5:
		sp["tem_baixo"] = false
	# estampa tom sobre tom e escudo: por país, nos uniformes de tecido estampado
	if beach_soccer or not kind.trim_suffix("_azul") in ["natacao", "sunga", "collant", "collant_curto", "judogi", "dobok", "boxe", "neoprene", "esgrima", "mira", "arbitro", "hipismo", "luta", "praia", "polo", "peso", "colete", "vela", "skate", "remo"]:
		k["sub"] = 0 if kind in ["tecnico", "basquete"] else int(hash(cod + "s") % 5)
		k["crest"] = 1.0
		k["lateral_cheia"] = 1.0 if hash(cod + "lado") % 3 == 0 else 0.0
		# A camisa reserva conserva o desenho e as cores originais do escudo.
		k["team_code"] = code(cod)
		k["team_primary"] = Person.col(cod, 0)
		k["team_secondary"] = Person.col(cod, 1)
		k["team_style"] = {"BRA": 0, "USA": 1, "ITA": 2, "JPN": 3, "FRA": 4, "GER": 5}.get(cod, posmod(hash("escudo:" + cod), 6))
	if kind in ["basquete", "volei", "futebol", "goleiro", "rugby", "hoquei", "beisebol"] and not beach_soccer:
		# sobrenome acima do número nas costas; na regata do basquete, o país por extenso no peito
		var bloco: bool = k.get("letra_bloco", false)
		var costas := Letreiro.tira(str(p.get("sobrenome", "")), bloco)
		var peito := Letreiro.tira(CamisaBasquete.PEITO.get(cod, Letreiro.pais(cod)) if bloco else Letreiro.pais(cod), bloco, 1.22 if bloco else 1.0) if kind == "basquete" else [null, 0.0]
		k["nome_prop"] = Vector2(float(peito[1]), float(costas[1]))
		if costas[0] != null:
			k["nome_costas"] = costas[0]
		if peito[0] != null:
			k["nome_peito"] = peito[0]
	else:
		k["nome_prop"] = Vector2.ZERO
	Molde.acaba(k, u, kind)
	# O desenho do editor e os trajes regulamentados preservam o molde próprio.
	k["panel_cut"] = int(u.get("painel",0)) if int(k.get("design",0)) in [Cut.SPRINT,Cut.FOOTBALL,Cut.VOLLEYBALL,Cut.BASKETBALL,Cut.HOCKEY,Cut.RACKET,Cut.RUGBY,Cut.CYCLING,Cut.ROWING,Cut.BASEBALL,Cut.CRICKET] else 0
	# atleta que troca de roupa não herda o desenho da anterior
	k.merge({"estampa_aj": Vector4(1, 0, 1, 0), "sub": 0, "sub_forca": 1.0, "recorte": 1.0, "lateral_cheia": 0.0, "punho": 0, "gola": 0, "meia_des": -1, "num_estilo": 0, "num_escala": 1.0,
		"letra_bloco": false, "nome_arco": 0.85, "glyphs": AthleteBody.glyphs()})
	Extras.headwear(sp, kind, p)
	sp["stud_allowed"] = kind in ["atletismo", "fundo", "arremesso", "tenis", "golfe", "tecnico"]
	k.merge(Extras.pick(kind, p), false)
	return [sp, k]


## 0 escolhe o modelo uma vez pela atleta ou pela equipe. Os três
## moldes mantêm cores e identificação da seleção em todas as provas.
static func _performance(sp: Dictionary, k: Dictionary, kind: String, p: Dictionary, beach_soccer: bool) -> void:
	var spec: Dictionary = p.get("spec", {})
	var adult := int(spec.get("idade", 0)) >= 18
	var fem := str(p["sexo"]) == "f"
	var variant := clampi(int(spec.get("corte_esportivo", 0)), 0, 3)
	if variant == 0:
		var pick := hash(str(p["pais"]) + kind) if kind == "praia" else int(p.get("semente", 0))
		var id := posmod(pick, 6)
		variant = 1 if id < 2 else (2 if id < 5 else 3)
	if not adult:
		variant = 3
	var short := variant == 1
	var full := variant == 3
	var i := variant - 1
	k["athletic_cut"] = variant
	match kind:
		"atletismo", "fundo":
			var road := kind == "fundo"
			k.merge({"design": Cut.SPRINT, "tela": 0.76 if road else 0.48,
				"top_neck": Vector4(0.116 if short else 0.085, 0.0, 0.412, 0.67 if short else 0.74),
				"cloth_gloss": 0.12 if road else 0.24, "bot_col2": k.top_col,
				"top_pattern": 0, "bot_waist": 0.32 if not short else 0.286}, true)
			if fem:
				# Lateral arqueada de competição, bermuda de compressão
				# e legging com regata comprida. Centro e forro opacos.
				k.merge({"top_hem": [0.532, 0.472, 0.265][i], "bot_leg": [0.139, 0.202, 0.79 if road else 0.452][i],
					"bot_cut": 0.140 if short else 0.0, "tucked": full, "trim_w": 0.0065}, true)
				if full:
					k.merge({"bib": 1.0, "number": number(p["num"] + 100, 1)}, true)
			else:
				k["bot_leg"] = ([0.155,0.209,0.346] if road else [0.25,0.359,0.458])[i]
				if road:
					sp["folga_baixo"] = 0.55 if not full else 0.21
		"praia":
			if beach_soccer:
				# Futebol na areia usa a numeração inteira de cada equipe.
				# Regata ou camisa leve e calção, sempre com pés descalços.
				var keeper := bool(spec.get("goleiro", false))
				sp.merge({"folga_cima": 0.66, "folga_baixo": 0.81, "cotoveleiras": keeper}, true)
				k.merge({"top_hem": 0.19, "top_sleeve": 0.91 if keeper else (-1.0 if short else 0.255),
					"top_neck": Vector4(0.092, 0.52, 0.40, 0.74), "bot_waist": 0.295, "bot_leg": [0.243,0.287,0.357][i],
					"bot_cut": 0.0, "tucked": true, "tela": 0.95, "elastico": 1.0, "cloth_gloss": 0.09,
					"number": number(1 if keeper else p["num"], 3), "design": Cut.KEEPER if keeper else Cut.FOOTBALL}, true)
				if keeper:
					var gk := _keeper_color(k.top_col)
					k.merge({"top_col": gk, "bot_col": gk.darkened(0.24), "trim_col": Color("#141c2e"),
						"top_col2": gk.darkened(0.55), "top_col3": gk.lightened(0.40), "text_col": Color("#101426"),
						"glove": 1.0, "glove_col": Color("#eceef4")}, true)
			elif fem:
				k.merge({"top_hem": [0.55,0.465,0.185][i], "top_sleeve": 0.50 if full else -1.0,
					"top_neck": Vector4(0.091, 0.0, 0.392, 0.669 if short else 0.71),
					"bot_leg": [0.138,0.166,0.78][i], "bot_waist": [0.248,0.292,0.313][i], "bot_cut": 0.148 if short else 0.0,
					"elastico": 0.0, "trim_w": 0.008, "cloth_gloss": 0.21}, true)
			else:
				k.merge({"bot_leg": [0.316,0.385,0.443][i], "top_sleeve": 0.29 if full else -1.0, "tela": 0.82}, true)
		"collant", "collant_curto":
			var long_event := kind == "collant"
			k.merge({"cloth_gloss": 0.48, "trim_w": 0.006, "top_pattern": 0,
				"top_neck": Vector4(0.116 if short else 0.079, 0.27, 0.465, 0.70)}, true)
			if fem and long_event and not full:
				k.merge({"top_sleeve": 0.70 if short else 0.917, "top_hem": -0.30, "top_cut": 0.228 if short else 0.171,
					"bot_on": 0.0, "brilho": 0.86}, true)
			else:
				k.merge({"top_sleeve": 0.93 if fem and full else -1.0, "top_hem": 0.172, "tucked": true,
					"top_cut": 0.0, "bot_on": 1.0, "bot_waist": 0.266, "brilho": 0.74 if fem else 0.0,
					"bot_leg": 0.953 if full or long_event else (0.158 if short else 0.233)}, true)
				if fem or not long_event:
					k["bot_col"] = k.top_col
		"boxe", "boxe_azul":
			# Regata canelada de malha e calção amplo de cetim com cós
			# de competição. O cós continua claramente acima do quadril.
			sp.merge({"cetim": true, "folga_baixo": [0.91,1.055,1.16][i], "folga_cima": 0.29 if fem else 0.43}, true)
			k.merge({"tela": 0.86, "top_hem": 0.294, "top_neck": Vector4(0.104 if fem else 0.147,0.16,0.43,0.68 if short else 0.755),
				"bot_leg": [0.33,0.397,0.445][i], "bot_waist": 0.358, "cloth_gloss": 0.095}, true)


static func _keeper_color(base: Color) -> Color:
	return Color("#18bee3") if base.r > 0.75 and base.g < 0.45 else Color("#ff6819")


## O freestyle e o BMX de pista usam moldes diferentes dos usados no
## ciclismo de estrada. As cores secundárias são da delegação do atleta.
static func _street(sp: Dictionary, k: Dictionary, p: Dictionary, a: Color, b: Color, cod: String) -> void:
	var event := str(p.get("prova_id", ""))
	var style := 1
	if event.begins_with("skate_park"):
		style = 2
	elif event.begins_with("bmx_free"):
		style = 3
	elif event.begins_with("bmx_race"):
		style = 4
	var variant := posmod(int(p.get("semente", 1)), 3)
	var graphite := Color("#1c2028")
	var bone := Color("#eae5d7")
	var pants: Color = [Color("#917855"), Color("#586250"), Color("#5a6b83")][variant]
	var shoe: Color = [bone, graphite, Color("#534038")][variant]
	var team := b if a.get_luminance() > 0.76 and b.get_luminance() < 0.70 else a
	var shirt := graphite.lerp(team, 0.105)
	var arm := 0.427
	var hem := 0.063
	match style:
		2:
			shirt = bone
			arm = 0.488
			pants = Color("#344052")
		3:
			shirt = Color("#e5e0d6")
			pants = Color("#35373f")
			arm = 0.935
			hem = 0.028
		4:
			shirt = a
			pants = Color("#222531")
			arm = 0.962
			hem = 0.233
			shoe = graphite
	var race := style == 4
	sp.merge({"street_style":style, "folga_cima":0.56 if race else (1.02 if style == 3 else 1.34),
		"folga_baixo":0.49 if race else (0.88 if style == 3 else 1.21)}, true)
	k.merge({"design":Cut.SKATE, "street_style":style, "street_accent":team, "street_ink":graphite,
		"top_col":shirt, "top_col2":b, "top_sleeve":arm, "top_hem":hem, "top_pattern":0,
		"top_neck":Vector4(0.072 if race else 0.083, 0.6 if race else 0.0, 0.385, 0.7),
		"trim_w":0.014, "trim_col":graphite, "bot_leg":0.946 if race else 0.935, "bot_waist":0.291,
		"bot_col":pants, "shoe_col":shoe, "shoe_col2":bone, "sock":0.21, "sock_col":graphite,
		"glove":1.0 if race else (0.68 if style == 3 else 0.0), "glove_col":graphite,
		"cloth_gloss":0.22 if race else 0.053, "tela":0.72 if race else 0.0, "tucked":race,
		"number":number(p["num"], 2 if race or style == 2 else 0), "code":code(cod, 0),
		"text_col":ink(shirt)}, true)


## Massa e elasticidade do pano, transmitidas à física de cada peça.
## x = rigidez relativa, y = resposta ao ar, z = retenção de suor.
static func _finish(sp: Dictionary, k: Dictionary, cod: String) -> void:
	var cut := int(k["design"])
	var key := hash("tecido:" + cod)
	var i := posmod(key ^ (key >> 1), SUPPLIERS.size())
	if cut != Cut.OFFICIAL:
		var supplier: String = SUPPLIERS[i]
		k["supplier"] = i + 1
		k["brand_l"] = code(supplier.left(3))
		k["brand_r"] = code(supplier.right(3))
		preload("res://scripts/core/kit_art.gd").apply(k, cod)
	else:
		k["supplier"] = 0
	# Ao trocar o uniforme do mesmo atleta não herdar uma arte do anterior.
	k.merge({"crest": 0.0, "team_ratio": 0.0, "sponsor_ratio": 0.0})
	var cloth := Vector3(1.0, 1.0, 0.69)
	match cut:
		Cut.GI: cloth = Vector3(1.16, 0.73, 0.68) if k.get("dobok", false) else Vector3(1.53, 0.40, 1.0)         # trançado grosso
		Cut.FENCING, Cut.RIDING, Cut.PRECISION: cloth = Vector3(1.42, 0.50, 0.54)
		Cut.SKATE: cloth = Vector3(1.27, 0.72, 0.48) if k["street_style"] == 4 else Vector3(1.14, 0.89, 0.88)
		Cut.BASEBALL, Cut.CRICKET: cloth = Vector3(1.18, 0.82, 0.91)
		Cut.RUGBY, Cut.KEEPER: cloth = Vector3(1.25, 0.69, 0.65)
		Cut.BASKETBALL: cloth = Vector3(0.93, 1.16, 0.75)
		Cut.BOXING: cloth = Vector3(1.02, 0.87, 0.72)
		Cut.BEACH: cloth = Vector3(0.98, 1.08, 0.41)
		Cut.SPRINT, Cut.CLIMBING, Cut.WEIGHT, Cut.WRESTLING, Cut.CYCLING, Cut.GYM, Cut.ROWING:
			cloth = Vector3(1.08, 0.93, 0.45)
		Cut.NEOPRENE, Cut.AQUATIC, Cut.POLO: cloth = Vector3(1.35, 0.0, 0.0)
	if sp.get("winter_cut",0) == 2:
		cloth = Vector3(1.36,0.63,0.16)
	elif sp.get("winter_cut",0) == 1:
		cloth = Vector3(1.16,0.49,0.26)
	sp["tecido"] = cloth
	k["absorption"] = cloth.z


## Medidas únicas para a geometria e o recorte do material. O ajuste do atleta
## (-1 justo, 0 normal, 1 solto) respeita a elasticidade própria de cada peça.
static func _fit(sp: Dictionary, k: Dictionary, fit: float) -> void:
	var upper := float(sp.get("folga_cima", 0.0))
	var lower := float(sp.get("folga_baixo", 0.0))
	var tucked := bool(k["tucked"])
	var belt := float(k.get("belt", 0.0)) > 0.0
	var hem := float(k.get("top_hem", -0.2))
	var sleeve := float(k.get("top_sleeve", 0.3))
	var leg := float(k.get("bot_leg", 0.3))
	if upper > 0.0:
		sp["folga_cima"] = clampf(upper * (1.0 + 0.38 * fit), 0.12, 1.75)
		if not tucked:
			hem -= (0.025 if belt else 0.058) * fit
	elif hem > 0.42:
		hem -= 0.027 * fit
	if lower > 0.0:
		sp["folga_baixo"] = clampf(lower * (1.0 + 0.34 * fit), 0.15, 1.65)
	if tucked and k.has("bot_waist"):
		# por dentro do short com sobra: curvar ou girar o tronco não mostra a barriga
		hem = minf(hem, float(k["bot_waist"]) - 0.09)
	if sleeve > 0.0:
		sleeve = minf(0.995, sleeve + fit * (0.045 if upper > 0.0 and sleeve < 0.60 else 0.018))
	if leg > 0.0:
		var length := 0.040 if lower > 0.0 and leg < 0.50 else 0.018
		leg = clampf(leg + fit * length, 0.085, 0.975)
	if sp.has("saia"):
		sp["saia"] = float(sp["saia"]) - 0.033 * fit
		k["skirt_hem"] = sp["saia"]
	k.merge({"top_hem": hem, "top_sleeve": sleeve, "bot_leg": leg}, true)
	sp.merge({"barra": hem, "manga": sleeve, "perna": leg, "cinto": belt, "por_dentro": tucked,
		"cintura": float(k.get("bot_waist", 0.42)), "decote": k["top_neck"]}, true)
