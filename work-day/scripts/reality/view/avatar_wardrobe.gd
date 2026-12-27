extends RefCounted
## Aparência e guarda-roupa do elenco. `random_looks` inventa uma pessoa (rosto, pele, cabelo, corpo,
## barba, óculos, brincos, estilo) e `outfit` veste essa pessoa para uma ocasião. Tudo sai de
## data/reality/roupas.json e do gerador de anatomia que já existe (Anatomy.generate).

const OCCASIONS := ["casual", "festa", "pijama", "banho", "treino", "prova"]
const PATH := "res://data/reality/roupas.json"
const Persona = preload("res://scripts/reality/view/avatar_persona.gd")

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


# ------------------------------------------------------------------ aparência

## Aparência completa e diversa no formato do HumanBuilder, já vestida de casual. `ctx` diz de onde a pessoa vem, no que
## trabalha e como é (ver avatar_persona.gd), para tudo combinar.
static func random_looks(sexo: String, idade: int, rng: RandomNumberGenerator, ctx := {}) -> Dictionary:
	var A: Dictionary = data()["aparencia"]
	var p := Anatomy.generate(rng, sexo, idade)
	p["sexo"] = sexo
	p["idade"] = idade
	p["nome"] = "vg_%d" % rng.randi()
	# origem: perfis com mais contraste que a média, para o elenco mostrar o Brasil inteiro
	var anc := _ancestry(Persona.origins(ctx), rng)
	p["ancestralidade"] = anc
	var w: Dictionary = (DB.anatomy["pele"] as Dictionary)["melanina"]
	var mel := 0.0
	for o: String in anc:
		mel += float(anc[o]) * float(w.get(o, 0.3))
	mel = clampf(mel + rng.randfn(0.05, 0.08), 0.13, 0.97)
	var hue := Anatomy._pick_hair_color(rng, anc, mel, idade, {}, {})
	# ruivo e loiro de nascença vêm com pele clara
	if hue == "#8a3b1f":
		mel = minf(mel, 0.17)
	elif Color.html(hue).v > 0.6:
		mel = minf(mel, 0.24)
	p["melanina"] = mel
	# com a luz calculada a pele já aparece no tom certo; o retinto para antes do preto, como na vida
	var skin := Color.html(Anatomy.skin_color(minf(0.94, mel + 0.05 * smoothstep(0.28, 0.62, mel)), float(p["subtom"])))
	skin.s = minf(1.0, skin.s * (1.0 + 0.06 * smoothstep(0.2, 0.6, mel)))
	p["pele"] = "#" + skin.to_html(false)
	p["textura"] = Anatomy._pick_texture(rng, anc, {}, {})
	p["cabelo_cor"] = hue
	# rosto: um tipo marcante, a origem e a variação da pessoa
	var bias: Dictionary = DB.anatomy.get("rosto_por_origem", {})
	var types: Array = A["rostos"]
	var type: Dictionary = types[rng.randi_range(0, types.size() - 1)]
	var type_k := rng.randf_range(0.65, 1.0)
	var face := {}
	for k: String in Anatomy.FACE_GENES:
		var v := rng.randfn(0.0, 0.44)
		for o: String in anc:
			v += 1.25 * float(anc[o]) * float((bias.get(k, {}) as Dictionary).get(o, 0.0))
		# o tipo marcante soma na origem, nunca a apaga
		v += 0.62 * type_k * float(type.get(k, 0.0))
		if k in ["olhos_dist", "orelhas", "orelhas_abertas", "olhos_incl", "sobrancelha_osso"]:
			v *= 0.7       # nesses, o extremo vira caricatura
		elif k in ["boca_larg", "queixo", "mandibula"]:
			v = v * 0.6 - (0.12 if sexo == "f" and k != "boca_larg" else 0.0)      # boca e queixo largos demais endurecem o rosto
		# passa de leve do comum e quase nunca chega à ponta do controle, que é coisa do editor
		face[k] = 0.78 * tanh(v * 1.05)
	face["olhos_cor"] = Anatomy._pick_eye_color(rng, anc, {}, {})
	if Color.html(hue).v > 0.52 and rng.randf() < 0.55:
		face["olhos_cor"] = ["#5d84a8", "#5b7a46", "#80602e", "#7d8a92"][rng.randi_range(0, 3)]
	face["sobrancelha_grossa"] = clampf(rng.randfn(0.25 if sexo == "m" else -0.1, 0.4), -0.9, 1.0)
	p["rosto"] = face
	var fine := {}
	for k: String in type.get("formas", {}):
		fine[k] = type_k * float(type["formas"][k])
	p["olhos_cor"] = face["olhos_cor"]
	p["estilo"] = Persona.style(sexo, idade, ctx, rng)
	# corpo: magro, forte, médio, gordo... e o trabalho que exige do corpo aparece nele
	var build: Array = _weighted((A["corpos"] as Dictionary)[sexo], rng, 1)
	if str(ctx.get("profissao", "")) in Persona.data()["forte"]:
		for i in 6:
			if float(build[3]) >= 0.4 or float(build[2]) < 0.3 and sexo == "f":
				break
			build = _weighted((A["corpos"] as Dictionary)[sexo], rng, 1)
	var fat := clampf(float(build[2]) + rng.randfn(0.0, 0.05) + maxf(0.0, idade - 40) * 0.003, 0.05, 1.0)
	var mus := clampf(float(build[3]) + rng.randfn(0.0, 0.06) - maxf(0.0, idade - 50) * 0.006, 0.1, 1.0)
	var body: Dictionary = p["corpo"]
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
	p["corpo"] = body
	p["peso"] = fat
	p["musculo"] = mus
	p["biotipo"] = build[0]
	# cabelo
	p["cabelo"] = Persona.hair(p, ctx, rng)
	# os cartões clareiam o fio: castanho natural fica castanho, não ruivo
	var natural := Color.html(str(p["cabelo_cor"]))
	if natural.v < 0.6:
		natural = Color.from_hsv(natural.h, natural.s * 0.86, natural.v * 0.74)
	else:
		natural = Color.from_hsv(natural.h, natural.s * 0.85, natural.v * 0.84)
	p["cabelo_cor"] = "#" + natural.to_html(false)
	p["cabelo_cor_natural"] = p["cabelo_cor"]
	Persona.dye(p, rng)
	p["barba"] = Persona.beard(p, ctx, rng)
	p["barba_cor"] = p["cabelo_cor_natural"] if p["cabelo_cor"] not in ["#6d6a66", "#8f8b85", "#b8b4ad"] else p["cabelo_cor"]
	Persona.extras(p, ctx, rng)
	p["semente"] = rng.randi() % 1000000
	_details(p, sexo, idade, mel, rng, ctx, fine)
	return outfit(p, int(p["semente"]), "casual")


## O que faz cada um ser um: formas finas do rosto, assimetria, proporções, pele, tatuagem e penteado.
static func _details(p: Dictionary, _sexo: String, idade: int, mel: float, rng: RandomNumberGenerator, ctx: Dictionary, fine := {}) -> void:
	var shapes: Dictionary = shapes_data()
	var f := {}
	var pull: Dictionary = Persona.data()["formas_origem"]
	for id: String in shapes:
		var g := str(shapes[id]["grupo"])
		var sd: float = {"Assimetria": 0.22, "Olhos": 0.38, "Nariz": 0.38, "Formato": 0.36, "Proporção": 0.24, "Tronco": 0.22, "Pernas": 0.28, "Braços": 0.26}.get(g, 0.32)
		var v := rng.randfn(0.0, sd)
		for o: String in pull:
			if pull[o] is Dictionary:
				v += float((p["ancestralidade"] as Dictionary).get(o, 0.0)) * float((pull[o] as Dictionary).get(id, 0.0))
		if id in ["covinha", "queixo_furo", "papada", "bolsa", "bochecha_baixa", "orelha_ponta", "corcunda"]:
			v = maxf(0.0, v - 0.12) if id != "orelha_ponta" else v * 0.4
		if id in ["papada", "bolsa", "bochecha_baixa"]:
			v += maxf(0.0, idade - 42) * 0.012 + (maxf(0.0, float(p["peso"]) - 0.6) * 0.9 if id == "papada" else 0.0)
		v += float(fine.get(id, 0.0))
		if absf(v) > 0.05:
			f[id] = snappedf(clampf(v, -1.0, 1.0), 0.01)
	p["formas"] = f
	var light := 1.0 - smoothstep(0.25, 0.6, mel)
	var hc := Color.html(str(p["cabelo_cor_natural"]))
	var red := hc.h < 0.06 and hc.s > 0.6 and hc.v > 0.35
	p["pele_det"] = {"sardas": snappedf(rng.randf_range(0.3, 1.0), 0.01) if rng.randf() < 0.02 + 0.20 * light + (0.6 if red else 0.0) else 0.0, "pintas": snappedf(clampf(rng.randfn(0.28, 0.2), 0.0, 1.0), 0.01),
		"olheiras": snappedf(clampf(rng.randfn(0.18, 0.2), 0.0, 1.0), 0.01), "rugas": snappedf(clampf(rng.randfn((idade - 38) * 0.014, 0.08), 0.0, 1.0), 0.01), "vermelhidao": snappedf(clampf(rng.randfn(0.08, 0.16), 0.0, 1.0), 0.01),
		"oleosidade": snappedf(clampf(rng.randfn(0.34, 0.2), 0.0, 1.0), 0.01), "manchas": snappedf(clampf(rng.randfn((idade - 45) * 0.014, 0.08), 0.0, 1.0), 0.01), "vitiligo": 0.0 if rng.randf() > 0.006 else snappedf(rng.randf_range(0.3, 0.8), 0.01),
		"cicatriz": "" if rng.randf() > 0.10 else ["sobrancelha", "bochecha", "queixo", "labio", "testa", "nariz"][rng.randi() % 6]}
	var ink := []
	if rng.randf() < Persona.ink_chance(p, ctx):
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
	if p["cabelo_cor"] == p["cabelo_cor_natural"] and str(p["sexo"]) == "f" and float(p["melanina"]) < 0.55 and str(p["textura"]) in ["liso", "ondulado"] and rng.randf() < 0.16:
		# luzes: mechas dois tons acima do natural
		p["mechas_cor"] = "#" + Color.html(p["cabelo_cor"]).lightened(0.16).lerp(Color("#a87c48"), 0.30).to_html(false)
		p["cabelo_fx"] = {"tinta": ["luzes", "luzes", "pontas"][rng.randi() % 3]}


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
	for k: String in ["blusa", "cor_blusa", "estampa_blusa", "calca", "cor_calca", "estampa_calca", "calcado", "cor_calcado", "cabeca", "cor_cabeca", "cor_cabeca2", "acessorios", "cinto"]:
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
	if occasion != "prova":
		top = Persona.off_skin(tops, top, str(p.get("pele", "#c68a63")), rng)
		bottom = Persona.off_skin(bottoms, bottom, str(p.get("pele", "#c68a63")), rng)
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
	p["ocasiao"] = occasion
	return p


static func _shade(hex: String, rng: RandomNumberGenerator) -> String:
	var c := Color.html(hex)
	return "#" + Color.from_hsv(fposmod(c.h + rng.randf_range(-0.012, 0.012), 1.0), clampf(c.s * rng.randf_range(0.85, 1.08), 0.0, 1.0),
		clampf(c.v * rng.randf_range(0.9, 1.08), 0.0, 1.0)).to_html(false)
