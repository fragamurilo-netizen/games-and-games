class_name BodyDesign
extends RefCounted
## O corpo de um atleta numa ficha que dá para guardar e levar para outro: músculo, gordura e as réguas do criador
## (`Sculpt`), por cima das proporções com que ele nasceu. Altura, envergadura e peso são da pessoa: aparecem quando se
## edita um atleta (`dono`) e ficam fora da criação guardada, que veste qualquer um no tamanho que ele já tem.
##
## Aplicado, mora no visual do atleta: `ms`, `bf`, `chest_hair` e `regua_corpo`. O corpo copiado de outro atleta leva
## também as proporções dele já contadas (`AthleteAnatomy.LENT`).

const RULE := "c_"
const BASE := "base"
## O que é da pessoa e não do modelo.
const HIS := ["dono", "altura", "envergadura", "peso"]
const GROUPS := ["Porte", "Proporções", "Ombros e peito", "Cintura e quadril", "Braços", "Pernas", "Mãos e pés", "Pele"]
## Tudo o que esta ficha escreve no visual.
const KEYS := ["ms", "bf", "chest_hair", Sculpt.BODY, AthleteAnatomy.LENT]
const MUSCLE := Vector2(0.1, 1.0)
const FAT := Vector2(0.04, 0.5)

static var _fields: Array = []
static var _ready: Array = []


static func fields() -> Array:
	if _fields.is_empty():
		var D := DesignSpec
		var g := "Porte"
		var his := func(d: Dictionary) -> bool: return bool(d.get("dono", false))
		var list := [
			D.loose(D.always(D.pick("sexo", "Atleta", [["m", "Homem"], ["f", "Mulher"]], "m", g))),
			D.seen(D.measured(D.num("altura", "Altura", 145.0, 215.0, 178.0, g, "", 1.0), " cm"), his),
			D.seen(D.measured(D.num("envergadura", "Envergadura", 130.0, 240.0, 182.0, g, "", 1.0), " cm"), his),
			D.seen(D.measured(D.num("peso", "Peso", 40.0, 190.0, 80.0, g, "", 0.5), " kg", 1.0, 1), his),
			D.always(D.measured(D.num("ms", "Músculo", MUSCLE.x, MUSCLE.y, 0.55, g, "", 0.01), "%", 100.0)),
			D.always(D.measured(D.num("bf", "Gordura", FAT.x, FAT.y, 0.15, g, "", 0.005), "%", 100.0))]
		for row: Array in Sculpt.BODY_ROWS:
			var f := D.num(RULE + String(row[0]), row[1], -1.0, 1.0, 0.0, row[2], "", 0.01)
			if row[0] == "peitoral":
				f["nome_f"] = "Busto"
			list.append(f)
		list.append(D.when(D.always(D.num("chest_hair", "Pelos no corpo", 0.0, 1.0, 0.0, "Pele", "", 0.01)), "sexo", ["m"]))
		var mine := D.flag("dono", "", false, g)
		mine["fixo"] = true
		list.append(mine)
		list.append(D.sealed(BASE, AthleteAnatomy.frame_ok, g))
		for name_: String in GROUPS:
			_fields.append_array(list.filter(func(f: Dictionary) -> bool: return f.grupo == name_))
	return _fields


static func clean(raw: Variant) -> Dictionary:
	var d := DesignSpec.clean(fields(), raw)
	return DesignSpec.trim(fields(), d) if not d.is_empty() else d


static func full(raw: Variant) -> Dictionary:
	return DesignSpec.full(fields(), raw)


## O que fica guardado nos modelos: o corpo, sem o tamanho de quem o vestia.
static func shelf(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	for k: String in HIS:
		out.erase(k)
	return out


static func rules(d: Dictionary) -> Dictionary:
	var out := {}
	for row: Array in Sculpt.BODY_ROWS:
		out[row[0]] = d.get(RULE + String(row[0]), 0.0)
	return Sculpt.clean(out, Sculpt.BODY)


# --- No atleta ---------------------------------------------------------------------------------

## O que o atleta tem hoje, com o tamanho dele, para editar.
static func own(f: Fighter, w: GameWorld) -> Dictionary:
	var look := RealPhotos.model_look(f, w)
	var d := {"dono": true, "sexo": "f" if f.is_female() else "m", "altura": f.height_cm, "envergadura": f.reach_cm, "peso": f.natural_kg,
		"ms": float(look.get("ms", 0.55)), "bf": float(look.get("bf", 0.15)), "chest_hair": _hair(f, w, look)}
	var rule := Sculpt.clean(f.look.get(Sculpt.BODY), Sculpt.BODY)
	for k: String in rule:
		d[RULE + k] = rule[k]
	if f.look.has(AthleteAnatomy.LENT):
		d[BASE] = f.look[AthleteAnatomy.LENT]
	return DesignSpec.clean(fields(), d)


static func _hair(f: Fighter, w: GameWorld, look: Dictionary) -> float:
	if f.is_female():
		return 0.0
	if look.has("chest_hair"):
		return clampf(float(look.chest_hair), 0.0, 1.0)
	return AthleteAnatomy.chest_hair(FaceGen.features(int(look.get("semente", f.face_seed)), int(look.get("base_visual", f.eth)), w.age_of(f) if w != null else 28, look))


## O corpo dele para outro vestir: as proporções de nascença vão junto, e o tamanho fica.
static func taken_from(f: Fighter, w: GameWorld) -> Dictionary:
	var d := shelf(own(f, w))
	var bare := Workshop.double_of(f)
	bare.look.erase(Sculpt.BODY)
	var rig := Rig2D.from_fighter(w if w != null else GameWorld.new(), bare, 1.0)
	d[BASE] = rig.face.get("anatomy", {})
	return clean(d)


static func has_own(f: Fighter) -> bool:
	if f.look.has(Sculpt.BODY) or f.look.has(AthleteAnatomy.LENT):
		return true
	return not f.look0.is_empty() and ["ms", "bf", "chest_hair"].any(func(k: String) -> bool: return not FaceDesign._alike(f.look.get(k), f.look0.get(k)))


## As pontas de altura, envergadura e peso deste atleta. `cap` é o limite de peso de uma categoria de boxe (0 para o
## pesado, que não tem); negativo, vale a categoria do atleta.
static func limits(f: Fighter, height := 0, cap := -1.0) -> Dictionary:
	var h := height if height > 0 else f.height_cm
	var kilos := Vector2(cap if cap > 0.0 else 90.8, cap * 1.1 if cap > 0.0 else 160.0)
	if cap < 0.0:
		var top := float(DataDB.division(f.division).get("limit_kg", 77.0))
		kilos = Vector2(top * (0.78 if f.division == "M120" else 0.87), top * 1.2)
	return {"altura": Vector2(145.0, 215.0), "envergadura": Vector2(h - 15.0, h + 25.0), "peso": Vector2(ceilf(kilos.x * 2.0) * 0.5, floorf(kilos.y * 2.0) * 0.5)}


## Guarda uma vez como o atleta era antes da mão do jogador.
static func keep_birth(f: Fighter) -> void:
	if f.look0.is_empty():
		f.look0 = f.look.duplicate(true)
		f.look0["o"] = 1
		f.look0["measurements"] = [f.height_cm, f.reach_cm, f.natural_kg]


static func put_on(f: Fighter, raw: Dictionary) -> void:
	var d := clean(raw)
	if d.is_empty():
		_give_back(f)
		return
	d = full(d)
	keep_birth(f)
	var rule := rules(d)
	for it: Array in [[Sculpt.BODY, rule], [AthleteAnatomy.LENT, d[BASE]]]:
		if (it[1] as Dictionary).is_empty():
			f.look.erase(it[0])
		else:
			f.look[it[0]] = (it[1] as Dictionary).duplicate(true)
	f.look["ms"] = float(d.ms)
	f.look["bf"] = float(d.bf)
	if not f.is_female():
		f.look["chest_hair"] = float(d.chest_hair)
	if bool(d.dono):
		f.height_cm = int(d.altura)
		f.reach_cm = clampi(int(d.envergadura), f.height_cm - 15, f.height_cm + 25)
		f.natural_kg = float(d.peso)
	f.look["ed"] = 1
	VisualIdentity.sync(f)


## Só as réguas, para o corpo acompanhar o dedo. Vale depois de um `put_on` em que o resto da ficha era o mesmo.
static func nudge(f: Fighter, d: Dictionary) -> void:
	var rule := rules(d)
	if rule.is_empty():
		f.look.erase(Sculpt.BODY)
	else:
		f.look[Sculpt.BODY] = rule


## O corpo volta a ser o de nascença; o rosto e a roupa que o jogador mudou ficam.
static func _give_back(f: Fighter) -> void:
	if f.look0.is_empty():
		return
	for k: String in KEYS:
		if f.look0.has(k):
			f.look[k] = f.look0[k].duplicate(true) if f.look0[k] is Dictionary else f.look0[k]
		else:
			f.look.erase(k)
	var was: Variant = f.look0.get("measurements")
	if was is Array and (was as Array).size() == 3:
		f.height_cm = int(was[0])
		f.reach_cm = int(was[1])
		f.natural_kg = float(was[2])
	VisualIdentity.sync(f)
	FaceDesign.calm(f)


## O atleta de amostra com este corpo, para a miniatura da lista e o palco.
static func model(data: Dictionary) -> Fighter:
	var f := Workshop.sample(String(data.get("sexo", "m")))
	if not data.is_empty():
		put_on(f, shelf(data))
	return f


## Ao trocar de homem para mulher na lista, o que só existe no outro corpo sai.
static func settle(d: Dictionary, k := "") -> void:
	if k == "sexo" and d.sexo == "f":
		d["chest_hair"] = 0.0
	elif k in ["altura", "envergadura"]:
		d["envergadura"] = clampf(float(d.envergadura), float(d.altura) - 15.0, float(d.altura) + 25.0)


# --- Sortear -----------------------------------------------------------------------------------

## Cada grupo mexe só no que é dele. No porte, o corpo inteiro: um dos prontos, com a mão um pouco solta.
static func shuffle(group: String, rng: RandomNumberGenerator, now: Dictionary) -> Dictionary:
	var d := now.duplicate(true)
	if group == "Porte":
		var some := presets().filter(func(p: Array) -> bool: return p[2].sexo == d.sexo)
		var from := full(some[rng.randi() % some.size()][2])
		for f: Dictionary in fields():
			if f.k in HIS + ["sexo", BASE] or bool(f.get("fixo", false)):
				continue
			var v := float(from[f.k])
			if String(f.k).begins_with(RULE):
				v = v * rng.randf_range(0.55, 1.1) + (rng.randfn(0.0, 0.14) if rng.randf() < 0.5 else 0.0)
			elif f.k in ["ms", "bf"]:
				v *= rng.randf_range(0.88, 1.12)
			d[f.k] = DesignSpec.value(f, v)
		return d
	for f: Dictionary in fields():
		if f.grupo != group or bool(f.get("fixo", false)) or not DesignSpec.visible(f, d):
			continue
		if f.k == "chest_hair":
			d[f.k] = snappedf(rng.randf(), 0.01) if rng.randf() < 0.5 else 0.0
		else:
			d[f.k] = DesignSpec.value(f, clampf(rng.randfn(0.0, 0.42), -1.0, 1.0))
	return d


# --- Prontos -----------------------------------------------------------------------------------

## [chave, nome, sexo, músculo, gordura, "régua valor, régua valor"]
const READY := [
	["leve_seco", "Leve e seco", "m", 0.42, 0.07, "cintura -0.5, definicao 0.55, veias 0.5, abdomen 0.5, panturrilha_alta 0.4, pescoco -0.25, braco -0.25, coxa -0.2"],
	["compacto", "Compacto", "m", 0.76, 0.13, "tronco 0.6, perna_parte -0.5, pescoco 0.7, pescoco_alto -0.6, trapezio 0.7, ombros 0.35, coxa 0.5, antebraco 0.35, peito_fundo 0.4"],
	["longilineo", "Longilíneo", "m", 0.42, 0.1, "tronco -0.6, perna_parte 0.6, braco_parte 0.5, pescoco_alto 0.7, ombros -0.15, braco -0.4, coxa -0.4, panturrilha -0.3, panturrilha_alta 0.7, maos 0.2"],
	["tronco_v", "Tronco em V", "m", 0.72, 0.1, "ombros 0.75, dorsais 0.85, cintura -0.6, quadril -0.45, peito_largo 0.4, abdomen 0.35"],
	["ombros_boxe", "Ombros de boxe", "m", 0.6, 0.11, "deltoides 0.75, triceps 0.6, ombros 0.4, trapezio 0.25, coxa -0.35, panturrilha -0.3, cintura -0.2"],
	["pernas_chute", "Pernas de chute", "m", 0.62, 0.11, "coxa 0.45, quadriceps 0.7, posterior 0.55, panturrilha 0.6, gluteos 0.35, braco -0.15, ombros -0.1"],
	["luta_agarrada", "Luta agarrada", "m", 0.7, 0.15, "pescoco 0.7, trapezio 0.7, antebraco 0.9, punho 0.5, costas 0.9, dorsais 0.35, maos 0.3, cintura 0.35, peitoral -0.25"],
	["touro", "Pescoço de touro", "m", 0.8, 0.15, "pescoco 1, trapezio 0.95, pescoco_alto -0.45, peito_fundo 0.55, peito_largo 0.4, antebraco 0.35"],
	["tanque", "Tanque", "m", 0.82, 0.2, "peito_largo 0.7, peito_fundo 0.7, cintura 0.45, quadril 0.45, coxa 0.45, braco 0.35, pescoco 0.5, tornozelo 0.35"],
	["musculoso", "Musculoso", "m", 1.0, 0.07, "braco 0.55, biceps 0.7, pico 0.6, triceps 0.6, peitoral 0.75, dorsais 0.7, quadriceps 0.7, deltoides 0.6, cintura -0.4, definicao 0.8, veias 0.7"],
	["fibra", "Só fibra", "m", 0.56, 0.05, "definicao 1, veias 1, abdomen 0.8, cintura -0.45, braco -0.1, panturrilha_alta 0.5, canela 0.5"],
	["pesado_forte", "Pesado e forte", "m", 0.88, 0.19, "ombros 0.7, peito_largo 0.8, peitoral 0.5, braco 0.6, coxa 0.5, pescoco 0.5, trapezio 0.45, cintura 0.25"],
	["barrigudo", "Barrigudo", "m", 0.6, 0.34, "barriga 0.75, cintura 0.55, definicao -0.7, peitoral -0.15, braco 0.2, pescoco 0.35"],
	["gigante_mole", "Grandalhão", "m", 0.5, 0.4, "barriga 0.5, cintura 0.7, quadril 0.5, coxa 0.45, braco 0.45, definicao -1, peito_fundo 0.4"],
	["base_larga", "Base larga", "m", 0.66, 0.15, "quadril 0.6, gluteos 0.6, coxa 0.55, panturrilha 0.5, tornozelo 0.5, ombros -0.25, tronco 0.2"],
	["veterano", "Veterano", "m", 0.52, 0.24, "barriga 0.35, cintura 0.3, definicao -0.4, ombros 0.1, abdomen -0.6, trapezio 0.2"],
	["maos_pedra", "Mãos de pedra", "m", 0.66, 0.13, "maos 0.9, palmas 0.6, dedos_grossos 0.7, punho 0.85, antebraco 0.75, braco 0.15"],
	["corredor", "Corredor", "m", 0.3, 0.06, "cintura -0.5, peito_largo -0.5, ombros -0.3, braco -0.7, coxa -0.6, panturrilha -0.2, canela 0.4, panturrilha_alta 0.8, perna_parte 0.35"],

	["atletica", "Atlética", "f", 0.58, 0.17, "abdomen 0.5, ombros 0.15, cintura -0.25, quadriceps 0.35, definicao 0.3"],
	["leve_f", "Leve e seca", "f", 0.42, 0.13, "cintura -0.35, peitoral -0.6, definicao 0.5, abdomen 0.6, braco -0.3, coxa -0.3, panturrilha -0.4, panturrilha_alta 0.5"],
	["cintura_fina", "Cintura fina", "f", 0.52, 0.19, "cintura -0.75, quadril 0.55, gluteos 0.55, coxa 0.2, peitoral 0.2, cintura_alta 0.35"],
	["nadadora", "Ombros de nadadora", "f", 0.64, 0.15, "ombros 0.7, dorsais 0.75, cintura -0.25, quadril -0.45, deltoides 0.45, peitoral -0.3"],
	["pernas_f", "Pernas de chute", "f", 0.6, 0.18, "coxa 0.5, quadriceps 0.7, posterior 0.6, gluteos 0.6, panturrilha 0.5, braco -0.1"],
	["luta_f", "Luta agarrada", "f", 0.7, 0.18, "trapezio 0.5, pescoco 0.5, costas 0.5, antebraco 0.5, ombros 0.35, cintura 0.2, tronco 0.25"],
	["potente_f", "Potente", "f", 0.84, 0.2, "ombros 0.4, braco 0.45, coxa 0.45, gluteos 0.45, peito_fundo 0.35, trapezio 0.3"],
	["definida_f", "Definida", "f", 0.8, 0.1, "definicao 1, veias 0.6, abdomen 1, biceps 0.5, quadriceps 0.5, cintura -0.35, peitoral -0.4"],
	["esguia", "Esguia", "f", 0.34, 0.15, "pescoco_alto 0.6, tronco -0.5, perna_parte 0.5, ombros -0.4, quadril -0.4, coxa -0.7, braco -0.6, panturrilha -0.7, panturrilha_alta 0.7, peitoral -0.3"],
	["curvas", "Curvas", "f", 0.5, 0.26, "quadril 0.7, gluteos 0.75, coxa 0.5, peitoral 0.65, cintura -0.25, definicao -0.5"],
	["compacta", "Compacta", "f", 0.68, 0.19, "tronco 0.6, perna_parte -0.5, pescoco_alto -0.45, coxa 0.45, panturrilha 0.3, ombros 0.25, antebraco 0.3"],
	["pesada_f", "Pesada", "f", 0.6, 0.34, "cintura 0.5, barriga 0.45, quadril 0.45, coxa 0.45, braco 0.45, definicao -0.8, peitoral 0.4"],
]


static func presets() -> Array:
	if _ready.is_empty():
		for it: Array in READY:
			var d := {"sexo": it[2], "ms": it[3], "bf": it[4]}
			for bit: String in String(it[5]).split(", "):
				d[RULE + bit.get_slice(" ", 0)] = float(bit.get_slice(" ", 1))
			_ready.append([it[0], it[1], d])
	return _ready
