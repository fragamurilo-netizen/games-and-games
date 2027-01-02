class_name MovesDesign
extends RefCounted
## Como um atleta se posta e anda: a guarda (tronco, mãos, perfil), a base e os passos, o que ele finge entre um
## golpe e outro e as manias. Aplicado, mora em `f.vida.movimento` e soma à guarda que o atleta já tem
## (OwnStyle.guard e Rig2D). Muda só o que se vê na luta 3D: o resultado sai do motor e dos atributos.

const KEY := "movimento"
const PLAY := "res://scripts/ui/fight2d/guard_play.gd"
## Guardas de partida: as gravadas para cada escola (capture_layer.gd, STYLES).
const GUARDS := [["", "A do atleta"], ["mma", "Solta de MMA"], ["boxe", "Boxe"], ["thai", "Tailandesa"], ["kick", "Kickboxing"], ["dutch", "Holandesa"],
	["kyokushin", "Kyokushin"], ["karate", "Caratê"], ["tkd", "Taekwondo"], ["capoeira", "Capoeira"], ["wrestler", "Wrestling"], ["greco", "Greco-romana"],
	["judo", "Judô"], ["sambo", "Sambo"], ["sumo", "Sumô"], ["bjj", "Jiu-jítsu"]]
## De onde vem o balanço parado: gravações de gente de verdade na guarda.
const HOLDS := {"boxe": ["boxe_a", "boxe_c"], "firme": ["firme_a", "firme_b"], "solto": ["solto_a", "solto_b"], "baixo": ["baixo_a", "baixo_b"], "troca": ["solto_a", "firme_b"]}
## O que ele finge (guard_play.gd), na ordem de lá, e a vontade geral.
const FEINTS := [["f_jab", "Finge o jab"], ["f_mao", "Tateia com a mão"], ["f_direto", "Ameaça o direto"], ["f_nivel", "Ameaça a queda"], ["f_cabeca", "Tira a cabeça da linha"], ["f_ombro", "Chama com o ombro"]]
const HABITS := [["", "A do atleta"], ["nada", "Nenhuma"], ["luvas", "Bate as luvas"], ["ombros", "Solta os ombros"], ["pescoco", "Estala o pescoço"], ["mao_baixa", "Baixa a mão"], ["aponta", "Aponta para o outro"]]

static var _fields: Array = []


static func fields() -> Array:
	if _fields.is_empty():
		var D := DesignSpec
		_fields = [
			D.pick("guarda", "Guarda de partida", GUARDS, "", "Guarda"),
			D.pick("solta", "Como segura", [["", "A do atleta"], ["boxe", "Fechada"], ["firme", "Plantada"], ["solto", "Solta"], ["baixo", "Baixa"], ["troca", "Alterna"]], "", "Guarda"),
			D.num("inclina", "Tronco à frente", -14.0, 14.0, 0.0, "Guarda", "", 0.5),
			D.num("perfil", "De perfil", -26.0, 26.0, 0.0, "Guarda", "", 0.5),
			D.num("frente_alt", "Mão da frente: altura", -1.1, 0.6, 0.0, "Guarda", "", 0.01),
			D.num("frente_longe", "Mão da frente: distância", -0.35, 0.95, 0.0, "Guarda", "", 0.01),
			D.num("tras_alt", "Mão de trás: altura", -1.1, 0.5, 0.0, "Guarda", "", 0.01),
			D.num("tras_longe", "Mão de trás: distância", -0.25, 0.75, 0.0, "Guarda", "", 0.01),
			D.num("abre", "Mãos abertas", -0.25, 0.4, 0.0, "Guarda", "", 0.01),
			D.num("ritmo", "Ritmo", 0.8, 1.2, 1.0, "Pés"),
			D.num("largura", "Largura da base", 0.72, 1.35, 1.0, "Pés"),
			D.num("comprimento", "Comprimento da base", 0.72, 1.35, 1.0, "Pés"),
			D.num("altura", "Altura da base", 0.86, 1.03, 1.0, "Pés"),
			D.num("quica", "Quica", 0.0, 2.2, 1.0, "Pés"),
			D.num("passada", "Tamanho do passo", 0.65, 1.45, 1.0, "Pés"),
			D.num("lateral", "Anda de lado", 0.4, 1.8, 1.0, "Pés"),
			D.num("cadencia", "Pressa nos pés", 0.75, 1.3, 1.0, "Pés"),
			D.num("finta", "Quanto finge", 0.0, 2.0, 1.0, "Fintas"),
		]
		for it: Array in FEINTS:
			_fields.append(D.num(it[0], it[1], 0.0, 4.0, 1.0, "Fintas"))
		_fields.append_array([
			D.pick("mania", "Mania", HABITS, "", "Jeito"),
			D.pick("cara", "Na troca", [["", "A do atleta"], ["fecha", "Não pisca"], ["ri", "Ri quando apanha"], ["fala", "Fala o tempo todo"]], "", "Jeito"),
			D.num("provoca", "Provoca", -1.0, 1.0, 0.0, "Jeito"),
			D.num("avanca", "Anda para cima", -1.0, 1.0, 0.0, "Jeito"),
			D.num("solto", "Corpo solto", 0.4, 1.8, 1.0, "Jeito"),
		])
	return _fields


static func clean(raw: Variant) -> Dictionary:
	return DesignSpec.trim(fields(), raw)


# --- No atleta ---------------------------------------------------------------------------------

static func of(f: Fighter) -> Dictionary:
	var d: Variant = f.vida.get(KEY)
	return d if d is Dictionary else {}


static func put_on(f: Fighter, raw: Dictionary) -> void:
	var d := clean(raw)
	if d.is_empty():
		f.vida.erase(KEY)
	else:
		f.vida[KEY] = d


## A guarda do atleta escrita a partir da solta de MMA: assim ela vale igual em quem receber.
static func taken_from(f: Fighter) -> Dictionary:
	if not of(f).is_empty():
		return of(f).duplicate(true)
	var styles: Dictionary = (load(OwnStyle.CAPTURE) as GDScript).get_script_constant_map()["STYLES"]
	var family := Rig2D.guard_of(f)
	family = family.substr(4) if family.begins_with("mma_") else family
	var now := OwnStyle.guard(f, family)
	if now.is_empty():
		now = styles.get(family, styles.mma)
	var base: Dictionary = styles.mma
	var lead: Vector3 = now.lead - base.lead
	var rear: Vector3 = now.rear - base.rear
	var hold := ""
	for id: String in HOLDS:
		if String((now.idle as Array)[0]) in HOLDS[id]:
			hold = id
			break
	return clean({"guarda": "mma", "solta": hold, "inclina": float(now.lean) - float(base.lean), "perfil": float(now.blade) - float(base.blade),
		"frente_alt": lead.y, "frente_longe": lead.x, "tras_alt": rear.y, "tras_longe": rear.x, "abre": (lead.z + rear.z) * 0.5, "ritmo": float(now.speed),
		"largura": float(now.get("width", 1.0)), "comprimento": float(now.get("length", 1.0)), "altura": float(now.get("height", 1.0)), "quica": float(now.get("bounce", 1.0))})


# --- Na luta 3D --------------------------------------------------------------------------------

## A guarda dele com o que o jogador mudou por cima. `own` é a que o jogo daria.
static func guard(own: Dictionary, d: Dictionary, styles: Dictionary) -> Dictionary:
	var start: Dictionary = styles[d.guarda] if styles.has(d.get("guarda", "")) else own
	var out := start.duplicate()
	var wide := Vector3(0.0, 0.0, float(d.get("abre", 0.0)))
	out["lean"] = clampf(float(out.lean) + float(d.get("inclina", 0.0)), -18.0, 20.0)
	out["blade"] = clampf(float(out.blade) + float(d.get("perfil", 0.0)), -32.0, 32.0)
	out["lead"] = (out.lead as Vector3) + Vector3(float(d.get("frente_longe", 0.0)), float(d.get("frente_alt", 0.0)), 0.0) + wide
	out["rear"] = (out.rear as Vector3) + Vector3(float(d.get("tras_longe", 0.0)), float(d.get("tras_alt", 0.0)), 0.0) + wide
	out["speed"] = clampf(float(out.speed) * float(d.get("ritmo", 1.0)), 0.78, 1.18)
	if HOLDS.has(d.get("solta", "")):
		out["idle"] = HOLDS[d.solta]
	for pair: Array in [["largura", "width"], ["comprimento", "length"], ["altura", "height"], ["quica", "bounce"]]:
		if d.has(pair[0]):
			# Por cima do que ele já tem de seu: 1 é "como ele anda", não "como todo mundo anda".
			out[pair[1]] = float(out.get(pair[1], 1.0)) * float(d[pair[0]])
	return out


## O resto mora no boneco: passos, fintas e manias.
static func on_rig(r: Rig2D, f: Fighter) -> void:
	var d := of(f)
	if d.is_empty():
		return
	r.style_motion.gait *= Vector4(float(d.get("cadencia", 1.0)), float(d.get("passada", 1.0)), 1.0, float(d.get("lateral", 1.0)))
	# O quadril do desenho desce junto com o da gravação: o mais alto dos dois é o que vale.
	r.style_motion.stance["crouch"] = float(r.style_motion.stance.get("crouch", 0.0)) + 2.2 * (1.0 - float(d.get("altura", 1.0)))
	var low := minf(0.0, float(d.get("frente_alt", 0.0))) + minf(0.0, float(d.get("tras_alt", 0.0)))
	r.manner["hands"] = float(r.manner.hands) + 18.0 * low
	r.manner["tempo"] = float(r.manner.tempo) * lerpf(1.0, float(d.get("ritmo", 1.0)), 0.5)
	for k: String in ["bounce", "sway"]:
		r.manner[k] = float(r.manner[k]) * float(d.get("solto", 1.0))
	if d.has("mania"):
		r.manner["habit"] = "" if d.mania == "nada" else d.mania
	match String(d.get("cara", "")):
		"fecha":
			r.manner["stare"] = true
		"ri":
			r.manner["smile_hit"] = true
		"fala":
			r.manner["talk"] = true
	if not r.capture_style.is_empty() and (d.has("guarda") or d.has("finta") or FEINTS.any(func(it: Array) -> bool: return d.has(it[0]))):
		var table: Dictionary = (load(PLAY) as GDScript).get_script_constant_map()["TASTE"]
		r.capture_style["taste"] = taste(table.get(d.get("guarda", r.family()), table.mma), d)
	r.manner["show"] = clampf(float(r.manner.show) + float(d.get("provoca", 0.0)), 0.0, 1.0)
	r.manner["press"] = clampf(float(r.manner.press) + float(d.get("avanca", 0.0)), 0.0, 1.0)


## O gosto dele por cada finta: o da escola vezes o que o jogador pediu.
static func taste(school: Array, d: Dictionary) -> Array:
	var out := school.duplicate()
	for n in FEINTS.size():
		out[n] = float(out[n]) * float(d.get(FEINTS[n][0], 1.0))
	out[6] = clampf(float(out[6]) * float(d.get("finta", 1.0)), 0.0, 0.97)
	return out


# --- Prontas -----------------------------------------------------------------------------------

static func presets() -> Array:
	return [
		["filadelfia", "Guarda de ombro", {"guarda": "boxe", "solta": "boxe", "perfil": 18.0, "inclina": -4.0, "frente_alt": -0.9, "frente_longe": 0.05, "tras_alt": 0.1, "f_ombro": 3.0, "f_cabeca": 3.0, "passada": 0.85}],
		["casca", "Casca fechada", {"guarda": "boxe", "solta": "boxe", "inclina": 5.0, "perfil": -6.0, "frente_alt": 0.3, "frente_longe": -0.2, "tras_alt": 0.25, "tras_longe": -0.1, "avanca": 0.8, "f_cabeca": 2.4, "passada": 0.85}],
		["alta", "Guarda alta", {"guarda": "dutch", "frente_alt": 0.35, "tras_alt": 0.3, "altura": 1.02, "finta": 0.8}],
		["longa", "Mão na cara do outro", {"guarda": "mma", "solta": "firme", "frente_longe": 0.85, "frente_alt": 0.15, "perfil": 6.0, "f_mao": 4.0, "ritmo": 0.9}],
		["quadril", "Mãos na cintura", {"guarda": "karate", "solta": "solto", "frente_alt": -0.5, "tras_alt": -0.5, "provoca": 0.8, "ritmo": 1.12, "mania": "mao_baixa"}],
		["marcha", "Marcha tailandesa", {"guarda": "thai", "solta": "firme", "ritmo": 0.9, "passada": 0.8, "altura": 1.02, "f_mao": 2.5, "avanca": 0.5}],
		["danca", "Não fica parado", {"guarda": "mma", "solta": "solto", "ritmo": 1.2, "quica": 1.9, "lateral": 1.7, "passada": 1.2, "cadencia": 1.2, "finta": 1.7, "f_jab": 2.0, "solto": 1.6}],
		["pulinho", "Entra num pulo", {"guarda": "karate", "ritmo": 1.18, "quica": 2.0, "passada": 1.4, "comprimento": 1.2, "largura": 0.85, "f_direto": 3.0}],
		["baixo", "Pronto para a queda", {"guarda": "wrestler", "solta": "baixo", "altura": 0.92, "largura": 1.15, "inclina": 4.0, "f_nivel": 4.0, "finta": 1.4}],
		["tanque", "Tanque", {"guarda": "dutch", "solta": "boxe", "avanca": 1.0, "quica": 0.3, "passada": 0.75, "cadencia": 0.9, "ritmo": 0.9, "altura": 0.97, "finta": 0.6, "cara": "fecha"}],
		["judoca", "Procura a pegada", {"guarda": "judo", "f_mao": 4.0, "ritmo": 0.88, "largura": 1.1, "lateral": 1.3}],
		["ginga", "Ginga", {"guarda": "capoeira", "ritmo": 1.15, "lateral": 1.8, "passada": 1.3, "solto": 1.8, "f_cabeca": 4.0, "finta": 1.5, "provoca": 0.5}],
		["gelo", "Gelo", {"guarda": "mma", "solta": "firme", "ritmo": 0.82, "quica": 0.2, "finta": 0.3, "solto": 0.5, "cara": "fecha", "mania": "nada", "cadencia": 0.85}],
		["malandro", "Malandro", {"guarda": "mma", "solta": "solto", "frente_alt": -0.8, "tras_alt": -0.35, "provoca": 1.0, "mania": "mao_baixa", "cara": "fala", "f_ombro": 3.0, "finta": 1.6}],
	]
