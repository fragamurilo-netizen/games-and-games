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


func _ready() -> void:
	AthleteBody.warm_up()
	wardrobe()
	portraits()
	var countries := ["BRA", "GRE", "JPN", "USA", "AUS", "GBR", "NZL", "CAN"]
	for ev: Dictionary in DB.sports:
		var id := str(ev["id"])
		var builds := {}
		for sd in 32:
			var cod: String = countries[sd % countries.size()]
			var p := Roster.person(ev, cod, sd)
			var spec: Dictionary = p["spec"]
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
					check(q["modalidade"] == p["modalidade"] and q["forca"] == p["forca"], id + " equipe")
					check(q["spec"]["porte"] != spec["porte"], id + " colega com o mesmo porte")
		check(builds.size() == 32, id + " pouca variação")
	print("Corpos: %d perfis, %d malhas, %d falhas" % [profiles, models, bad])
	get_tree().quit(1 if bad > 0 else 0)
