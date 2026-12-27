extends RefCounted
## A aparência de cada atleta fictício, com as combinações que se veem na vida real: tom de pele, textura e cor natural do
## cabelo, corte que aquela textura permite, barba, olhos e sardas saem juntos, da mesma origem. As porcentagens são
## aproximações de população, com variação dentro de cada grupo, e a tintura é exceção. Quem define a origem é a lista
## "gente" de cada país (data/paises.json); países misturados também geram gente misturada.
## Tem sorteio próprio: mudar aqui não muda força, altura nem resultado de prova.

const NORTE := ["NOR", "SWE", "DEN", "FIN", "IRL", "GBR", "NED", "GER", "POL", "BEL", "AUT", "SUI", "CZE", "SLO", "UKR", "AUS", "NZL", "CAN", "USA", "RSA", "HUN"]
const AFRICA := ["KEN", "NGR", "UGA", "BOT", "RSA", "ETH"]
const NEGRO := "#120d0b"
const EBANO := "#1c1410"
const ESCURO := "#2a1c14"
const CASTANHO := "#46301f"
const CLARO := "#6b4c32"
const LOIRO_ESC := "#8d6b45"
const LOIRO := "#b8945f"
const LOIRO_CL := "#cfb07c"

## tons: [claro, escuro]; forma: pesos do rosto; texturas: liso, ondulado, cacheado, crespo; barba: chance e densidade
const G := {
	"eu_n": {"tons": ["#f0cdb5", "#d9a67f"], "forma": [1.0, 0.0, 0.0], "tex": [0.48, 0.41, 0.11, 0.0], "barba": [0.42, 0.75, 1.0], "sardas": 0.22,
		"cor": [[ESCURO, 0.20], [CASTANHO, 0.32], [CLARO, 0.20], [LOIRO_ESC, 0.13], [LOIRO, 0.08], [LOIRO_CL, 0.02], ["ruivo", 0.05]],
		"olhos": [["#4f6f8f", 0.24], ["#5d7788", 0.14], ["#6b7a80", 0.08], ["#5b6f4c", 0.12], ["#6a5a36", 0.14], ["#4a2c18", 0.28]]},
	"eu_s": {"tons": ["#e8bd98", "#bd8a62"], "forma": [1.0, 0.0, 0.0], "tex": [0.38, 0.45, 0.17, 0.0], "barba": [0.52, 0.8, 1.0], "sardas": 0.08,
		"cor": [[EBANO, 0.30], [ESCURO, 0.40], [CASTANHO, 0.21], [CLARO, 0.06], [LOIRO_ESC, 0.02], ["ruivo", 0.01]],
		"olhos": [["#3a2414", 0.42], ["#4a2c18", 0.32], ["#6a5a36", 0.13], ["#5b6f4c", 0.08], ["#5d7788", 0.05]]},
	"af": {"tons": ["#9c6b49", "#3a261c"], "forma": [0.0, 1.0, 0.0], "tex": [0.0, 0.0, 0.08, 0.92], "barba": [0.46, 0.6, 0.95], "sardas": 0.0,
		"cor": [[NEGRO, 0.80], [EBANO, 0.20]], "olhos": [["#24150d", 0.62], ["#331e12", 0.38]]},
	"af_a": {"tons": ["#6b4530", "#291a14"], "forma": [0.0, 1.0, 0.0], "tex": [0.0, 0.0, 0.02, 0.98], "barba": [0.34, 0.5, 0.85], "sardas": 0.0,
		"cor": [[NEGRO, 0.94], [EBANO, 0.06]], "olhos": [["#1f120b", 0.7], ["#2c1a10", 0.3]]},
	"et": {"tons": ["#7f553c", "#42291e"], "forma": [0.28, 0.72, 0.0], "tex": [0.0, 0.02, 0.40, 0.58], "barba": [0.24, 0.45, 0.8], "sardas": 0.0,
		"cor": [[NEGRO, 0.90], [EBANO, 0.10]], "olhos": [["#24150d", 0.7], ["#331e12", 0.3]]},
	"la": {"tons": ["#dfb18b", "#8f6043"], "forma": [0.56, 0.20, 0.24], "tex": [0.34, 0.40, 0.24, 0.02], "barba": [0.42, 0.55, 0.95], "sardas": 0.03,
		"cor": [[NEGRO, 0.24], [EBANO, 0.34], [ESCURO, 0.31], [CASTANHO, 0.10], [CLARO, 0.01]],
		"olhos": [["#2e1c10", 0.40], ["#3a2414", 0.38], ["#4a2c18", 0.13], ["#6a5a36", 0.07], ["#5b6f4c", 0.02]]},
	"as": {"tons": ["#f3d5b5", "#d2a178"], "forma": [0.0, 0.0, 1.0], "tex": [0.92, 0.08, 0.0, 0.0], "barba": [0.10, 0.28, 0.5], "sardas": 0.0,
		"cor": [[NEGRO, 0.72], [EBANO, 0.25], [ESCURO, 0.03]], "olhos": [["#22140d", 0.6], ["#331f13", 0.4]]},
	"se": {"tons": ["#d9a97c", "#966341"], "forma": [0.0, 0.12, 0.88], "tex": [0.72, 0.24, 0.04, 0.0], "barba": [0.13, 0.3, 0.55], "sardas": 0.0,
		"cor": [[NEGRO, 0.82], [EBANO, 0.18]], "olhos": [["#22140d", 0.65], ["#331f13", 0.35]]},
	"sa": {"tons": ["#c08c60", "#6a4630"], "forma": [0.78, 0.10, 0.12], "tex": [0.46, 0.43, 0.11, 0.0], "barba": [0.62, 0.75, 1.0], "sardas": 0.0,
		"cor": [[NEGRO, 0.76], [EBANO, 0.22], [ESCURO, 0.02]], "olhos": [["#22140d", 0.5], ["#331f13", 0.42], ["#5a4526", 0.08]]},
	"me": {"tons": ["#e2b48e", "#a5744e"], "forma": [0.93, 0.07, 0.0], "tex": [0.22, 0.47, 0.30, 0.01], "barba": [0.66, 0.8, 1.0], "sardas": 0.02,
		"cor": [[NEGRO, 0.38], [EBANO, 0.38], [ESCURO, 0.20], [CASTANHO, 0.04]],
		"olhos": [["#2e1c10", 0.46], ["#42281a", 0.36], ["#6a5a36", 0.12], ["#5b6f4c", 0.06]]},
	"ca": {"tons": ["#ecc49f", "#bd8b61"], "forma": [0.38, 0.0, 0.62], "tex": [0.84, 0.15, 0.01, 0.0], "barba": [0.22, 0.4, 0.75], "sardas": 0.0,
		"cor": [[NEGRO, 0.60], [EBANO, 0.33], [ESCURO, 0.07]], "olhos": [["#2a190f", 0.6], ["#42281a", 0.33], ["#6a5a36", 0.07]]},
	"pa": {"tons": ["#aa7750", "#63402a"], "forma": [0.22, 0.36, 0.42], "tex": [0.08, 0.30, 0.38, 0.24], "barba": [0.40, 0.6, 0.95], "sardas": 0.0,
		"cor": [[NEGRO, 0.70], [EBANO, 0.28], [ESCURO, 0.02]], "olhos": [["#24150d", 0.7], ["#331e12", 0.3]]},
}
## Cortes que cada textura usa no esporte: 0 liso, 1 ondulado, 2 cacheado, 3 crespo.
const CORTES_M := [
	[["curto1", 12], ["crop", 5], ["curto2", 13], ["pompa", 3], ["curto4", 13], ["degrade", 17], ["topete", 10], ["curto3", 7], ["maquina", 10], ["baguncado", 2], ["cortina", 3], ["raspado", 5]],
	[["curto2", 16], ["crop", 5], ["ondulado", 5], ["degrade", 17], ["topete", 10], ["pompa", 4], ["baguncado", 4], ["curto1", 11], ["maquina", 10], ["cortina", 4], ["raspado", 3], ["mullet", 1]],
	[["cacheado", 23], ["franja_cacheada", 9], ["degrade", 17], ["burst", 4], ["crespo_fade", 16], ["ondulado", 3], ["maquina", 16], ["raspado", 6], ["curto4", 6]],
	[["raspado", 20], ["maquina", 20], ["crespo_fade", 15], ["burst", 7], ["crespo_curto", 14], ["careca", 6], ["nago", 6], ["crespo_alto", 5], ["nago_longo", 4], ["afro", 3]],
]
const CORTES_F := [
	[["rabo", 26], ["rabo_alto", 24], ["coque", 13], ["coque2", 13], ["tranca", 9], ["tranca2", 7], ["chanel", 2], ["lob", 2], ["chanel2", 2], ["pixie", 1], ["bixie", 1]],
	[["rabo", 24], ["rabo_alto", 23], ["coque", 16], ["coque2", 11], ["tranca", 9], ["tranca2", 6], ["bob_ondas", 3], ["lob", 2], ["ondulado", 2], ["bixie", 1], ["pixie", 2]],
	[["rabo_alto", 24], ["cacheado", 15], ["franja_cacheada", 5], ["coque", 24], ["rabo", 14], ["coque2", 12], ["tranca2", 6]],
	[["nago", 21], ["nago_longo", 16], ["tranca2", 15], ["coque2", 19], ["rabo_alto", 8], ["crespo_curto", 7], ["burst", 2], ["afro", 5], ["crespo_alto", 4], ["raspado", 3]],
]
## Skate, BMX, surfe e vôlei de praia puxam para cortes mais soltos, dentro do que a textura permite.
const RUA_M := [["cortina", "topete", "surf", "mullet"], ["cortina", "surf", "topete", "mullet"], ["cacheado", "mullet", "franja_cacheada"], ["nago_longo", "crespo_alto", "nago", "burst"]]
const RUA_F := [["surf", "repicado", "trancas_duplas", "tranca", "bixie"], ["surf", "repicado", "trancas_duplas", "lob"], ["cacheado", "franja_cacheada", "surf"], ["nago_longo", "tranca2", "afro"]]
const RUIVOS := ["#813725", "#a84a22", "#d49968"]


static func _pick(r: RandomNumberGenerator, l: Array) -> Variant:
	var t := 0.0
	for e: Array in l:
		t += float(e[1])
	var x := r.randf() * t
	for e: Array in l:
		x -= float(e[1])
		if x <= 0.0:
			return e[0]
	return l[-1][0]


static func group(g: String, cod: String) -> String:
	if g == "eu":
		return "eu_n" if cod in NORTE else "eu_s"
	if g == "af" and cod in AFRICA:
		return "af_a"
	return g


## Reescreve em spec só o que é aparência. g: origem sorteada pelo país; gente: todas as origens dele.
static func apply(spec: Dictionary, g: String, c: Dictionary, sem: int, sport: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sem + 550021
	var cod := str(c["cod"])
	var k := group(g, cod)
	var d: Dictionary = G[k]
	var fem: bool = spec["sexo"] == "f"
	var idade := int(spec["idade"])
	# tom no meio da faixa com mais frequência que nas pontas
	var u := (r.randf() + r.randf()) * 0.5
	var tom := Color.html(d["tons"][0]).lerp(Color.html(d["tons"][1]), u)
	var forma: Array = (d["forma"] as Array).duplicate()
	var tex: Array = (d["tex"] as Array).duplicate()
	if k == "la":
		# a mistura latina vai de um lado a outro: a pele, o rosto e o cabelo acompanham
		var af := clampf(r.randfn(0.16, 0.15), 0.0, 0.6)
		var ind := clampf(r.randfn(0.24, 0.16), 0.0, 0.7 - af * 0.5)
		forma = [1.0 - af - ind, af, ind]
		tom = Color.html("#e4b994").lerp(Color.html("#7d523a"), clampf(af * 1.25 + ind * 0.55 + r.randf_range(-0.10, 0.12), 0.0, 1.0))
		tex = [0.22 + ind * 0.9, 0.40, 0.10 + af * 0.8, maxf(0.0, af - 0.28) * 1.4]
	var outros: Array = []
	for q: String in (c["gente"] as Dictionary):
		if q != g:
			outros.append(q)
	if not outros.is_empty() and r.randf() < 0.24:
		# pais de origens diferentes, em país onde isso é comum
		var o: Dictionary = G[group(outros[r.randi() % outros.size()], cod)]
		var m := r.randf_range(0.25, 0.5)
		tom = tom.lerp(Color.html(o["tons"][0]).lerp(Color.html(o["tons"][1]), (r.randf() + r.randf()) * 0.5), m)
		for i in 3:
			forma[i] = lerpf(forma[i], o["forma"][i], m)
		for i in 4:
			tex[i] = lerpf(tex[i], o["tex"][i], m)
	spec["pele"] = "#" + tom.to_html(false)
	# ninguém tem o rosto médio do seu grupo: até uns 14% da forma vem de fora dele
	var solto := r.randf_range(0.0, 0.14)
	var lado := r.randf()
	var soma := 0.0
	for i in 3:
		forma[i] = float(forma[i]) * (1.0 - solto) + solto * [lado * 0.5, (1.0 - lado) * 0.5, 0.5][i]
		soma += forma[i]
	var et := {}
	var resto := 1.0
	var maior := "caucasian" if forma[0] >= forma[1] and forma[0] >= forma[2] else ("african" if forma[1] >= forma[2] else "asian")
	for i in 3:
		var nm: String = ["caucasian", "african", "asian"][i]
		if nm != maior and forma[i] / soma > 0.004:
			et[nm] = snappedf(forma[i] / soma, 0.001)
			resto -= et[nm]
	et[maior] = resto
	spec["etnia"] = et
	var tx := int(_pick(r, [[0, tex[0]], [1, tex[1]], [2, tex[2]], [3, tex[3]]]))
	# ---- corte
	var corte := str(_pick(r, (CORTES_F if fem else CORTES_M)[tx]))
	if sport in ["skate", "bmx", "surfe", "volei_praia"] and r.randf() < 0.55:
		var l: Array = (RUA_F if fem else RUA_M)[tx]
		corte = l[r.randi() % l.size()]
	if not fem and idade >= 29 and r.randf() < 0.05 + 0.02 * (idade - 29) and not k in ["as", "se", "ca"]:
		corte = "careca" if r.randf() < 0.5 else "maquina"
	spec["cabelo"] = corte
	# ---- cor
	var nat := str(_pick(r, d["cor"]))
	var ruivo := nat == "ruivo"
	if ruivo:
		nat = RUIVOS[r.randi() % RUIVOS.size()]
		if k == "eu_n":
			spec["pele"] = "#" + tom.lerp(Color.html("#f4d6c3"), 0.6).to_html(false)
	var base := Color.html(nat)
	if not ruivo:
		base = base.lightened(r.randf_range(0.0, 0.035)).darkened(r.randf_range(0.0, 0.10))
	var cor := base
	spec["luzes"] = ""
	var x := r.randf()
	if not corte in ["careca", "raspado"]:
		if fem:
			if k in ["eu_n", "eu_s"] and not ruivo:
				if x < 0.16:
					cor = Color.html([LOIRO_ESC, LOIRO, LOIRO_CL][r.randi() % 3])
				elif x < 0.21:
					cor = Color.html(RUIVOS[r.randi() % 2])
			elif k == "la" or k == "me":
				if x < 0.10:
					cor = Color.html([CLARO, LOIRO_ESC, LOIRO][r.randi() % 3])
				elif x < 0.13:
					cor = Color.html(RUIVOS[r.randi() % 2])
				elif x < 0.24 and corte in ["rabo", "rabo_alto", "surf", "repicado", "bob_ondas", "chanel"]:
					spec["luzes"] = ["#94734a", "#a5804f"][r.randi() % 2]
			elif k in ["as", "ca", "se"] and x < 0.17:
				cor = Color.html([CASTANHO, CLARO][r.randi() % 2])
			elif k in ["af", "pa"] and corte in ["nago", "nago_longo", "tranca2"] and x < 0.12:
				cor = Color.html(["#6e3f26", "#8d6b45", "#6b1f2b"][r.randi() % 3])
		else:
			if x < 0.022:
				cor = Color.html("#d8c08a")          # descolorido
			elif k == "as" and x < 0.07:
				cor = Color.html(CASTANHO)
	var gris := clampf((float(idade) - 32.0) / 14.0, 0.0, 0.32) * r.randf()
	cor = cor.lerp(Color(0.55, 0.55, 0.55), gris)
	spec["cabelo_cor"] = nat if ruivo and cor == base else "#" + cor.to_html(false)
	# ---- barba: da cor natural, um pouco mais quente em quem tem cabelo castanho
	spec["barba"] = 0.0
	spec["barba_tipo"] = ""
	spec["barba_comp"] = 0.0
	spec["barba_rala"] = 0.0
	if not fem:
		var b: Array = d["barba"]
		if r.randf() < float(b[0]) * clampf(0.55 + (idade - 18) * 0.06, 0.55, 1.15):
			var rala := float(b[1]) < 0.5
			var tipos := [["por_fazer", 0.0016, 26], ["por_fazer", 0.0026, 18], ["curta", 0.005, 13], ["caixa", 0.006, 7], ["curta", 0.008, 9], ["balbo", 0.010, 3], ["cheia", 0.012, 8], ["italiana", 0.014, 3], ["cavanhaque", 0.008, 5], ["ancora", 0.007, 2], ["bigode", 0.006, 2], ["chevron", 0.009, 1], ["longa", 0.026, 2], ["sem_bigode", 0.008, 1]]
			if rala:
				tipos = [["por_fazer", 0.0014, 52], ["cavanhaque", 0.005, 18], ["ancora", 0.005, 8], ["bigode", 0.004, 14], ["queixo", 0.006, 8]]
			elif k in ["me", "sa"]:
				tipos = [["por_fazer", 0.0024, 26], ["curta", 0.006, 21], ["caixa", 0.007, 7], ["curta", 0.009, 12], ["balbo", 0.010, 4], ["cheia", 0.014, 14], ["italiana", 0.016, 6], ["bigode", 0.007, 2], ["chevron", 0.009, 2], ["cavanhaque", 0.008, 4], ["longa", 0.028, 2]]
			var t: Array = _pick(r, tipos.map(func(q: Array) -> Array: return [q, q[2]]))
			spec["barba_tipo"] = t[0]
			spec["barba_comp"] = float(t[1]) * r.randf_range(0.85, 1.2)
			spec["barba"] = r.randf_range(b[1], b[2])
		elif r.randf() < float(b[0]) * 0.9:
			spec["barba_rala"] = snappedf(r.randf_range(0.18, 0.55) * float(b[2]), 0.01)
	var cb := base.lerp(Color.html("#5a3220"), 0.18 if k in ["eu_n", "eu_s"] and not ruivo and base.get_luminance() > 0.05 else 0.0)
	spec["barba_cor"] = "#" + cb.lerp(Color(0.6, 0.6, 0.6), gris * 1.3).to_html(false)
	# ---- olhos: cor clara acompanha pele e cabelo claros
	var ol: Array = d["olhos"]
	if ruivo:
		ol = [["#5b6f4c", 0.32], ["#4f6f8f", 0.30], ["#6a5a36", 0.26], ["#4a2c18", 0.12]]
	elif k == "eu_n" and nat in [LOIRO_ESC, LOIRO, LOIRO_CL]:
		ol = [["#4f6f8f", 0.42], ["#5d7788", 0.24], ["#5b6f4c", 0.16], ["#6a5a36", 0.10], ["#4a2c18", 0.08]]
	spec["olhos"] = str(_pick(r, ol))
	# ---- sardas
	spec["sardas"] = 0.0
	if ruivo:
		spec["sardas"] = snappedf(r.randf_range(0.45, 1.0), 0.01) if r.randf() < 0.82 else 0.0
	elif r.randf() < float(d["sardas"]):
		spec["sardas"] = snappedf(r.randf_range(0.15, 0.55), 0.01)
	# ---- na cabeça: turbante só onde é costume; boné, qualquer um
	var h := r.randf()
	spec["turbante"] = 0
	if fem and k in ["af", "af_a", "la"] and h < (0.09 if k != "la" else 0.03):
		spec["turbante"] = r.randi_range(1, 4)
	elif not fem and k == "sa" and cod == "IND" and h < 0.05:
		spec["turbante"] = 2
	elif h > 0.955:
		spec["turbante"] = 5
