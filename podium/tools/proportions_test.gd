extends Node
## Variação de porte e coerência entre a ficha, a pele e o esqueleto.
## godot --headless --path . -- --tool=proportions_test
var bad := 0
var models := 0
var profiles := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		bad += 1
		if bad <= 12:
			print("FALHOU ", msg)


func measure(spec: Dictionary, label: String) -> void:
	var sh := AthleteBody._shape(spec)
	var vertices: PackedVector3Array = sh[0]
	var joints: Dictionary = sh[1]
	var lengths: Dictionary = sh[3]
	var h := float(spec["altura"])
	var low := INF
	var high := -INF
	var valid := true
	for i in MhBase._parts["pele"]["v"]:
		var v := vertices[i]
		if not v.is_finite():
			valid = false
			break
		low = minf(low, v.y)
		high = maxf(high, v.y)
	check(valid and absf(high - low - h) < 0.02, label + " altura da pele")
	for v: Vector3 in sh[2]:
		check(v.is_finite(), label + " osso inválido")
	# Faixas de segurança do modelo. Um cotovelo ou joelho deslocado pode
	# parecer certo parado e quebrar o alcance de uma passada ou braçada.
	var arm := float(lengths["arm"])
	var leg := float(lengths["leg"])
	var thigh := (joints["l-upper-leg"] as Vector3).distance_to(joints["l-knee"])
	var width := (joints["l-shoulder"] as Vector3).distance_to(joints["r-shoulder"])
	var hand := (joints["l-hand"] as Vector3).distance_to(joints["l-finger-3-4"])
	var span := (width + 2.0 * (arm + hand)) / h
	check(span >= 0.94 and span <= 1.10, label + " envergadura")
	check(arm / h >= 0.26 and arm / h <= 0.35, label + " braço")
	check(leg / h >= 0.42 and leg / h <= 0.55, label + " perna")
	check(thigh / leg >= 0.38 and thigh / leg <= 0.62, label + " joelho")
	# Abertura antes do ajuste de escala da piscada no shader.
	var gap := (vertices[FineHead.LID_UP].y - vertices[FineHead.LID_DOWN].y) * 1.75 / h
	check(gap > 0.004 and gap < 0.020, label + " abertura das pálpebras")
	models += 1


## Isola os traços do retrato. Com a mesma base, a geometria deve mudar,
## mas o encaixe dos olhos e o esqueleto precisam continuar no lugar.
func portraits() -> void:
	for id: String in ["100m", "volei_f"]:
		var spec: Dictionary = Roster.person(Roster.event(id), "BRA", 1)["spec"]
		var original := AthleteBody._shape(spec)
		var base: PackedVector3Array = original[0]
		var other := spec.duplicate(true)
		other.erase("retrato")  # ficha de uma edição anterior
		var reference := AthleteBody._shape(other)
		var neutral: PackedVector3Array = reference[0]
		var delta := 0.0
		for i in FineHead._face_points:
			delta = maxf(delta, base[i].distance_to(neutral[i]))
		check(delta > 0.0005 and delta < 0.02, id + " relevo do rosto")
		for i in [FineHead.LID_UP, FineHead.LID_DOWN]:
			check(base[i].is_equal_approx(neutral[i]), id + " encaixe da pálpebra")
		check(original[1] == reference[1], id + " juntas deslocadas pelo retrato")
		check(base == AthleteBody._shape(spec)[0], id + " rosto diferente ao remontar")


## Testa camisa, calção e cós nos dois uniformes de todos os países.
func wardrobe() -> void:
	var kinds := {}
	for event: Dictionary in DB.sports:
		kinds[event["kit"]] = true
	for special: String in ["goleiro", "judogi_azul", "boxe_azul", "arbitro", "colete"]:
		kinds[special] = true
	var count := 0
	for country: Dictionary in DB.countries:
		for sex: String in ["m", "f"]:
			var p := {"pais": country["cod"], "sexo": sex, "num": 77}
			for kind: String in kinds:
				for away: bool in [false, true]:
					var kit: Dictionary = Kits.make(kind, p, away)[1]
					var design := int(kit.get("design", -1))
					check(design >= 0 and design < Kits.Cut.size(), kind + " corte desconhecido")
					check(kit.get("bot_on", 1.0) > 0.0 or kit.get("top_on", 1.0) > 0.0, kind + " sem peças")
					check(not kit["tucked"] or kit["top_hem"] <= kit["bot_waist"], kind + " cós")
					count += 1
	print("Uniformes: %d modelos, %d combinações" % [kinds.size(), count])


## Os controles de porte alteram a malha e a ficha, sem deslocar os
## centros de rotação dos joelhos ou dos quadris. A ficha antiga continua válida.
func legs_and_ink() -> void:
	var athlete := Roster.person(Roster.event("keirin"), "BRA", 71)
	var old: Dictionary = athlete.spec.duplicate(true)
	old.porte.erase("extensores")
	old.porte.erase("quadriceps")
	var neutral := AthleteBody._shape(old)
	var sculpt := old.duplicate(true)
	sculpt.porte.extensores = 0.11
	sculpt.porte.quadriceps = 0.105
	var full := AthleteBody._shape(sculpt)
	check(neutral[1] == full[1], "articulações da perna")
	var hip: Vector3 = neutral[1]["l-upper-leg"]
	var knee: Vector3 = neutral[1]["l-knee"]
	var relief := Vector2.ZERO
	for i in MhBase._parts["pele"]["v"]:
		var p: Vector3 = neutral[0][i]
		var delta: Vector3 = full[0][i] - p
		if p.y <= knee.y:
			check(delta.is_zero_approx(), "joelho deslocado")
		elif p.y > hip.y - 0.06:
			relief.x = maxf(relief.x, -delta.z)
		else:
			relief.y = maxf(relief.y, delta.z)
	check(relief.x > 0.002 and relief.y > 0.002 and relief.length() < 0.035, "relevo da perna")
	check(Person.Physique.weight_kg(sculpt, true) >= Person.Physique.weight_kg(old, true), "peso editado")
	var original := Extras.pick("atletismo", athlete)
	for style in range(Extras.INK_STYLES + 1):
		athlete.spec.tatuagem = style
		var ink: Vector4i = Extras.pick("atletismo", athlete).tattoo
		check(ink.x + ink.y == style and ink.z == 0 and ink.w == 0, "tatuagem editada")
		check(ink == Extras.pick("basquete", athlete).tattoo, "troca de uniforme")
	athlete.spec.tatuagem = -1
	check(Extras.pick("atletismo", athlete) == original, "restaurar tatuagens")
	for seed_id in 48:
		athlete.visual = seed_id
		check(Extras.pick("basquete", athlete).tattoo == Extras.pick("collant", athlete).tattoo,
			"tatuagens do atleta salvo ao trocar de modalidade")


## Exercita a mesma geração usada nas provas, sem forçar os visuais
## do editor. A seleção de acessórios não deve consumir o sorteio global.
func looks() -> void:
	var red := [0, 0]
	var covers := {}
	var art := {}
	var event := Roster.event("100m_f")
	seed(133)
	var expected := randi()
	seed(133)
	for sd in 512:
		var p := Roster.person(event, "BRA", sd)
		var spec: Dictionary = p.spec
		var cut: String = spec.cabelo
		var style := int(spec.turbante)
		covers[style] = true
		check(AthleteEditor.HEADWEAR.has(style), "acessório desconhecido")
		if spec.cabelo_cor in Person.REDHEADS:
			red[int(spec.sardas > 0.0)] += 1
			check(AthleteEditor.HAIR.has(spec.cabelo_cor), "ruivo fora da paleta")
		var ink: Vector4i = Extras.pick("boxe", p).tattoo
		check(ink == Extras.pick("boxe_azul", p).tattoo, "tatuagem mudou no canto azul")
		for code in [ink.x, ink.y]:
			art[code] = true
		if style > 0:
			var shirt: Dictionary = Kits.make("atletismo", p)[0]
			check(shirt.get("casco", false), "falta medir a copa do acessório")
			if style < 5:
				check(shirt.cabelo == "raspado", "cabelo fora do turbante")
			check(cut == spec.cabelo, "penteado perdido ao vestir o acessório")
			for kit: String in ["natacao", "beisebol", "ciclismo", "boxe"]:
				check(Extras._cover(kit, p) == 0, "acessório incompatível com " + kit)
	check(red[0] > 0 and red[1] > 0, "ruivas com e sem sardas")
	check(covers.size() == AthleteEditor.HEADWEAR.size(), "variedade de acessórios")
	for k in [0, 11, 12, 13, 14, 15]:
		check(art.has(k), "variedade de tatuagens no boxe")
	check(randi() == expected, "sorteio global alterado pela aparência")


## O molde do esporte deve aparecer na malha, sem mudar juntas, alcance
## ou desempenho. A ficha antiga sem os novos campos conserva seu formato.
func section_shapes() -> void:
	var base: Dictionary = Roster.person(Roster.event("100m"), "BRA", 71)["spec"].duplicate(true)
	base.porte.erase("contornos")
	var neutral := AthleteBody._shape(base)
	var old: PackedVector3Array = neutral[0]
	var shape: Dictionary = base.duplicate(true)
	shape.porte.contornos = {}
	check(AthleteBody._shape(shape)[0] == old, "compatibilidade da malha anterior")
	var neutral_fitness := Person.Physique.fitness(base)
	var neutral_mass := Person.Physique.weight_kg(base, false)
	var knee: Vector3 = neutral[1]["l-knee"]
	var hip: Vector3 = neutral[1]["l-upper-leg"]
	var ankle: Vector3 = neutral[1]["l-ankle"]
	var shoulder: Vector3 = neutral[1]["l-shoulder"]
	var elbow: Vector3 = neutral[1]["l-elbow"]
	var changed := {}
	for key: String in ["natacao","ginastica","atletismo","maratona","esqui","snowboard","futebol","basquete"]:
		shape.porte.contornos = Person.Physique.contours(key, 0, 0, 0, 0, 0)
		var current := AthleteBody._shape(shape)
		var pts: PackedVector3Array = current[0]
		check(neutral[1] == current[1] and neutral[2] == current[2], "juntas e ossos de " + key)
		check(Person.Physique.fitness(shape) == neutral_fitness, "atributos de " + key)
		check(Person.Physique.weight_kg(shape, false) == neutral_mass, "massa de " + key)
		var radius := Vector3.ZERO
		var max_move := 0.0
		for i in MhBase._parts["pele"]["v"]:
			var y := old[i].y
			var d := pts[i].distance_to(old[i])
			max_move = maxf(max_move, d)
			if y > elbow.y and y < shoulder.y:
				radius.x = maxf(radius.x, d)
			elif y > knee.y and y < hip.y:
				radius.y = maxf(radius.y, d)
			elif y > ankle.y and y < knee.y:
				radius.z = maxf(radius.z, d)
		check(max_move > 0.0001 and max_move < 0.020, "deslocamento local de " + key)
		changed[key] = radius
		print("Contorno %s · tronco e braços %.1f mm · coxa %.1f mm · perna %.1f mm" % [key, radius.x * 1000.0, radius.y * 1000.0, radius.z * 1000.0])
	check(changed.natacao.x > changed.atletismo.x, "relevo de tronco e braços")
	check(changed.esqui.y > changed.snowboard.y, "perfis distintos de neve")
	check(changed.futebol.z > changed.natacao.z, "relevo de panturrilha")


## A posição dá forma ao uniforme sem alterar massa, técnica ou alcance.
func roles() -> void:
	for id: String in ["fut_m", "fut_f"]:
		var p := Roster.person(Roster.event(id), "BRA", 71)
		var roster := Roster.mates(p, 10, "equipe")
		check(roster == Roster.mates(p, 10, "equipe"), id + " elenco por posição instável")
		var source: Dictionary = p.spec
		var keeper := source.duplicate(true)
		var mid := source.duplicate(true)
		Person.Physique.role_contours(keeper, "futebol", "goleiro")
		Person.Physique.role_contours(mid, "futebol", "meio")
		check(keeper.porte.contornos.dorso > mid.porte.contornos.dorso, id + " perfis de tronco")
		check(Person.Physique.fitness(keeper) == Person.Physique.fitness(mid), id + " força da malha")
		var female := id.ends_with("_f")
		check(Person.Physique.weight_kg(keeper, female) == Person.Physique.weight_kg(mid, female), id + " massa da malha")
		var k := AthleteBody._shape(keeper)
		var m := AthleteBody._shape(mid)
		check(k[1] == m[1] and k[2] == m[2], id + " juntas por posição")
		check(k[0] != m[0], id + " contornos da malha por posição")
		Person.Physique.corpo_modelo(keeper, "compacto")
		var saved := keeper.duplicate(true)
		Person.Physique.role_contours(keeper, "futebol", "atacante")
		check(keeper == saved, id + " posição alterou edição")


func winter_stature() -> void:
	for id: String in ["ski_m", "ski_f", "snow_m", "snow_f"]:
		var ev := Roster.event(id)
		var ref: Vector4 = Person.Physique.HEIGHTS[ev.forte]
		var female := id.ends_with("_f")
		var mean := 0.0
		var second := 0.0
		for i in 128:
			var spec: Dictionary = Roster.person(ev, "FRA", 610 + i)["spec"]
			var cm := float(spec.altura) * 100.0
			mean += cm / 128.0
			second += cm * cm / 128.0
		var sd := sqrt(maxf(second - mean * mean, 0.0))
		check(absf(mean - (ref.y if female else ref.x)) < 1.75, id + " centro da estatura")
		check(absf(sd - (ref.w if female else ref.z)) < 1.55, id + " dispersão de estatura")
		print("%s · n=128 · altura %.1f ± %.1f cm" % [id, mean, sd])


func _ready() -> void:
	AthleteBody.warm_up()
	section_shapes()
	roles()
	winter_stature()
	if "--contornos" in OS.get_cmdline_user_args():
		print("Contornos e estaturas de inverno, %d falhas" % bad)
		get_tree().quit(1 if bad > 0 else 0)
		return
	wardrobe()
	portraits()
	legs_and_ink()
	var means := {}
	var countries := ["BRA", "GRE", "JPN", "USA", "AUS", "GBR", "NZL", "CAN"]
	for ev: Dictionary in DB.sports:
		var id := str(ev["id"])
		var builds := {}
		var height := 0.0
		var key := Person.Physique.discipline(ev.forte, id)
		check(Person.Physique.HEIGHTS.has(key), id + " sem referência de estatura")
		for sd in 32:
			var cod: String = countries[sd % countries.size()]
			var p := Roster.person(ev, cod, sd)
			var spec: Dictionary = p["spec"]
			height += float(spec.altura)
			check(float(spec.altura) >= 1.50 and float(spec.altura) <= 2.10001, id + " limites de estatura")
			var kg := Person.Physique.weight_kg(spec, p.sexo == "f")
			check(kg >= 40 and kg <= 160, id + " peso")
			if str(ev.prova).begins_with("Até ") and str(ev.prova).ends_with(" kg"):
				var limit := int(str(ev.prova).get_slice(" ",1))
				check(kg <= limit and kg >= limit * 0.92, id + " pesagem de %d kg" % kg)
			check(int(spec["idade"]) >= 18 and p == Roster.person(ev, cod, sd), id + " ficha ou sorteio")
			var style: String = spec["cabelo"]
			check(style == "careca" or style in AthleteBody.FIOS or style in AthleteBody.CUTS
				or style in AthleteBody.HAIRS, id + " corte desconhecido " + style)
			builds[hash(spec["porte"])] = true
			profiles += 1
			if sd < 2:
				measure(spec, "%s, semente %d" % [id, sd])
			if sd == 0 and ev.get("time", false):
				for q: Dictionary in Roster.mates(p, 3, p["tipo"]):
					check(q.get("prova_id") == id, id + " companheiro de outra prova")
					check(q["modalidade"] == p["modalidade"] and q["forca"] == p["forca"], id + " equipe")
					check(q["spec"]["porte"] != spec["porte"], id + " colega com o mesmo porte")
		check(builds.size() == 32, id + " pouca variação")
		means[id] = height / 32.0
	for pair: Array in [["basq_f", "solo", 0.21], ["basq_m", "solo_m", 0.23],
			["altura", "maratona_f", 0.12], ["peso_arr", "peso_m", 0.12]]:
		check(means[pair[0]] - means[pair[1]] > pair[2], "estatura de %s e %s" % [pair[0], pair[1]])
	looks()
	print("Corpos: %d perfis, %d malhas, %d falhas" % [profiles, models, bad])
	get_tree().quit(1 if bad > 0 else 0)
