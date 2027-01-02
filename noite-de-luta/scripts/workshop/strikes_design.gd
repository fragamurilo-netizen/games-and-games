class_name StrikesDesign
extends RefCounted
## O jogo de um atleta, escrito pelo jogador: o jeito em pé, como leva para o chão, as armas golpe por golpe, as
## combinações dele e o quanto insiste em cada coisa. Aplicado, mora em `f.vida.golpes` e entra por cima do que
## OwnStyle sorteia: vale no motor, na luta jogada, na ficha e na 3D. Campo vazio deixa como o jogo fez.

const KEY := "golpes"
const ARMS := 6
const SHUN := 3
## Peso de cada combinação na escolha do motor (as da escola vão de 0,5 a 1,6).
const WEIGHT := {"pouco": 0.7, "normal": 1.5, "muito": 2.8}
## Quanto sobra de um golpe que ele quase não usa.
const SHUNNED := 0.12
## Peso somado à queda e à finalização marcadas.
const TD_W := 2.6
const SUB_W := 2.6

const FAMILIES := [["Mãos", ["jab", "direto", "gancho", "cruzado", "uppercut", "overhand", "soco", "superman", "backfist", "palmada"]],
	["Chutes", ["chute"]], ["Joelhos", ["joelhada"]], ["Cotovelos", ["cotovelada"]]]
## Marcas de estilo que o motor lê, de -1 a 1 somadas às do atleta.
const STANDING := [["volume", "Volume de golpes"], ["power", "Golpe para apagar"], ["counter", "Contragolpe"], ["head_movement", "Esquiva"],
	["blitz", "Entra e sai"], ["body", "Bate no corpo"], ["low_kicks", "Chuta a perna"], ["teep", "Chute de parada"], ["spin", "Giros"],
	["elbows", "Cotoveladas"], ["tough", "Não recua"]]
const TIED := [["plum", "Prende pela nuca"], ["dirty", "Soca no clinch"], ["cage", "Prensa na grade"], ["chain", "Emenda quedas"], ["throws", "Arremessa"],
	["sprawl", "Defende a queda"], ["catch", "Segura o chute"], ["guillotine", "Guilhotina na entrada"], ["scramble", "Levanta rápido"], ["ride", "Segura por cima"],
	["gnp", "Bate por cima"], ["guard", "Ataca de costas"], ["back", "Pega as costas"], ["legs", "Ataca as pernas"]]
## O que a pesquisa de comportamento mede (Conduta), quando ela existe neste jogo.
const CONDUCT := "res://scripts/systems/conduta.gd"
const HABITS := [["volume", "Golpes por minuto"], ["quedas", "Tentativas de queda"], ["fin", "Tentativas de finalização"], ["controle", "Tempo segurando"],
	["inicio", "Força no começo"], ["fim", "Força no fim"], ["pressao", "Anda para a frente"], ["contra", "Espera para responder"],
	["faro", "Parte para acabar"], ["levanta", "Levanta rápido"], ["raspa", "Inverte por baixo"], ["insiste", "Insiste na queda"]]

## A combinação nova já nasce sendo alguma coisa.
const START := ["jab", "direto", "", "", ""]

static var _fields: Array = []
static var _combo_sheet: Array = []
static var _strikes: Array = []


## Todos os golpes em pé: [[código, nome, família], ...], família por família.
static func strikes() -> Array:
	if _strikes.is_empty():
		for part: Array in FAMILIES:
			for stem: String in part[1]:
				var found := []
				for k: String in FightEngine.STRIKES:
					if k == stem or k.begins_with(stem + "_"):
						found.append([k, OwnStyle.strike_label(k), part[0]])
				found.sort_custom(func(a: Array, b: Array) -> bool: return String(a[1]).naturalnocasecmp_to(b[1]) < 0)
				_strikes.append_array(found)
	return _strikes


static func _named(table: Dictionary, first: Array) -> Array:
	var out := first.duplicate()
	for id: String in table:
		out.append([id, table[id].name])
	return out


static func _listed(table: String) -> Array:
	var out := []
	for id: String in (Styles.doc().get(table, {}) as Dictionary):
		var raw: Variant = Styles.doc()[table][id]
		var words := String((raw as Dictionary).get("name", id) if raw is Dictionary else raw)
		out.append([id, words.left(1).to_upper() + words.substr(1)])
	return out


static func fields() -> Array:
	if not _fields.is_empty():
		return _fields
	var D := DesignSpec
	var out := [
		D.pick("pe", "Em pé", _named(OwnStyle.STAND, [["", "O do atleta"]]), "", "Jeito"),
		D.pick("queda", "Como derruba", _named(OwnStyle.ENTRY, [["", "O do atleta"], ["nenhuma", "Não derruba"]]), "", "Jeito"),
		D.pick("chao", "No chão", _named(OwnStyle.MAT, [["", "O do atleta"], ["nenhum", "Nada em especial"]]), "", "Jeito"),
		D.some("quedas", "Quedas que procura", _listed("takedowns"), [], 0, "Jeito"),
		D.some("subs", "Finalizações que procura", _listed("subs"), [], 0, "Jeito"),
		D.items("combos", "Combinação", 6, [[{}, "Sequência"]], combo_fields, combo_name, "Combinações"),
	]
	for i in ARMS:
		out.append(D.pick("arma%d" % (i + 1), "%dª arma" % (i + 1), [["", "A do atleta"]] + strikes(), "", "Armas"))
	for i in SHUN:
		out.append(D.pick("evita%d" % (i + 1), "Quase não usa", [["", "Nenhum"]] + strikes(), "", "Armas"))
	for it: Array in STANDING:
		out.append(D.num(it[0], it[1], -1.0, 1.0, 0.0, "Em pé"))
	for it: Array in TIED:
		out.append(D.num(it[0], it[1], -1.0, 1.0, 0.0, "Agarrado"))
	if ResourceLoader.exists(CONDUCT):
		for it: Array in HABITS:
			out.append(D.num("c_" + String(it[0]), it[1], -1.0, 1.0, 0.0, "Ritmo"))
	_fields = out
	return out


## Uma combinação: até cinco golpes, cada um no alvo dele, e o que vem depois.
static func combo_fields(_it: Dictionary) -> Array:
	if not _combo_sheet.is_empty():
		return _combo_sheet
	var D := DesignSpec
	var all := strikes().map(func(s: Array) -> String: return s[0])
	# Só a mão que vai na cabeça pode descer: o chute e o joelho já têm o alvo no nome.
	var low := all.filter(func(k: String) -> bool: return FightEngine.STRIKES[k].zone == "head" and FightEngine.STRIKES[k].skill == "maos")
	var out := []
	for n in 5:
		var strike := D.pick("g%d" % (n + 1), "%dº golpe" % (n + 1), ([] if n == 0 else [["", "Para por aqui"]]) + strikes(), START[n])
		out.append(strike if n == 0 else D.when(strike, "g%d" % n, all))
		out.append(D.when(D.flag("b%d" % (n + 1), "No corpo", false), "g%d" % (n + 1), low))
	out.append(D.pick("depois", "Depois", [["", "Sai"], ["clinch", "Agarra"], ["shot", "Entra na queda"]], ""))
	out.append(D.pick("peso", "Quanto usa", [["pouco", "Pouco"], ["normal", "Normal"], ["muito", "Muito"]], "normal"))
	_combo_sheet = out
	return out


## Os golpes de uma combinação no formato de styles.json: ["jab", "direto@body"].
static func steps(it: Dictionary) -> Array:
	var out := []
	for n in 5:
		var k := String(it.get("g%d" % (n + 1), START[n]))
		if k == "":
			break
		out.append(k + ("@body" if bool(it.get("b%d" % (n + 1), false)) and FightEngine.STRIKES[k].zone == "head" and FightEngine.STRIKES[k].skill == "maos" else ""))
	return out


static func combo_name(it: Dictionary) -> String:
	var words := steps(it).map(func(s: String) -> String:
		var pair := s.split("@")
		return I18n.t(OwnStyle.strike_label(pair[0])) + (" " + I18n.t("no corpo") if pair.size() > 1 and pair[1] == "body" else ""))
	var out := ", ".join(PackedStringArray(words.map(func(w: String) -> String: return w.to_lower())))
	return out.left(1).to_upper() + out.substr(1)


static func clean(raw: Variant) -> Dictionary:
	return DesignSpec.trim(fields(), raw)


static func full(raw: Variant) -> Dictionary:
	return DesignSpec.full(fields(), raw)


# --- No atleta ---------------------------------------------------------------------------------

## O que o jogador escreveu para este atleta; {} quando nada.
static func of(f: Fighter) -> Dictionary:
	var d: Variant = f.vida.get(KEY)
	return d if d is Dictionary else {}


static func put_on(f: Fighter, raw: Dictionary) -> void:
	var d := clean(raw)
	# O comportamento medido guarda o valor de verdade: o editor diz quanto a mais ou a menos do que ele já faz.
	if ResourceLoader.exists(CONDUCT):
		f.vida.erase("conduta")
		var rules: GDScript = load(CONDUCT)
		var span: Dictionary = rules.get_script_constant_map().get("LIMITES", {})
		var now: Dictionary = rules.call(&"luta", f)
		var said := {}
		for it: Array in HABITS:
			var v := float(d.get("c_" + String(it[0]), 0.0))
			if v != 0.0 and span.has(it[0]) and now.has(it[0]):
				var edge: Vector2 = span[it[0]]
				said[it[0]] = snappedf(lerpf(float(now[it[0]]), edge.y if v > 0.0 else edge.x, absf(v)), 0.001)
		if not said.is_empty():
			f.vida["conduta"] = said
	if d.is_empty():
		f.vida.erase(KEY)
	else:
		f.vida[KEY] = d


## O jogo que o atleta já tem, para abrir no editor ou guardar na Oficina.
static func taken_from(f: Fighter) -> Dictionary:
	if not of(f).is_empty():
		return of(f).duplicate(true)
	var c := OwnStyle.card(f)
	var out := {"pe": c.pe, "queda": c.entrada if c.entrada != "" else "nenhuma", "chao": c.chao if c.chao != "" else "nenhum"}
	for i in mini(ARMS, (c.armas as Array).size()):
		out["arma%d" % (i + 1)] = c.armas[i]
	var list := []
	for combo: Dictionary in c.combos:
		var parts: Array = combo.s
		if parts.size() < 2 or list.size() >= 3:
			continue
		var it := {"g2": "", "depois": String(combo.get("after", ""))}
		for n in mini(5, parts.size()):
			var pair := String(parts[n]).split("@")
			it["g%d" % (n + 1)] = pair[0]
			if pair.size() > 1 and pair[1] == "body":
				it["b%d" % (n + 1)] = true
		list.append(it)
	out["combos"] = list
	return clean(out)


# --- Por dentro do OwnStyle --------------------------------------------------------------------

## A linha do atleta (estilos_proprios.json) com o que o jogador escreveu por cima.
static func over(row: Dictionary, d: Dictionary) -> Dictionary:
	var out := row.duplicate()
	if d.has("pe"):
		out["pe"] = d.pe
		out["linha"] = ""
	if d.has("queda"):
		out["queda"] = "" if d.queda == "nenhuma" else d.queda
	if d.has("chao"):
		out["chao"] = "" if d.chao == "nenhum" else d.chao
	var arms := arms_of(d)
	if not arms.is_empty():
		out["armas"] = arms
	if d.has("combos"):
		out["combos"] = (d.combos as Array).map(func(it: Dictionary) -> Dictionary:
			return {"s": steps(it), "after": String(it.get("depois", "")), "w": WEIGHT[it.get("peso", "normal")]})
	return out


static func arms_of(d: Dictionary) -> Array:
	var out := []
	for i in ARMS:
		var k := String(d.get("arma%d" % (i + 1), ""))
		if k != "" and not k in out:
			out.append(k)
	return out


## O que entra no cartão pronto: marcas, quedas, finalizações e os golpes que ele deixa de lado.
static func finish(card: Dictionary, d: Dictionary) -> void:
	for it: Array in STANDING + TIED:
		if d.has(it[0]):
			card.t[it[0]] = float((card.t as Dictionary).get(it[0], 0.0)) + float(d[it[0]])
	for t: String in d.get("quedas", []):
		card.td[t] = float((card.td as Dictionary).get(t, 0.0)) + TD_W
	for t: String in d.get("subs", []):
		card.subs[t] = float((card.subs as Dictionary).get(t, 0.0)) + SUB_W
	for i in SHUN:
		var k := String(d.get("evita%d" % (i + 1), ""))
		if k != "":
			card.k[k] = SHUNNED


# --- Prontas -----------------------------------------------------------------------------------

static func _c(list: Array, after := "", weight := "normal") -> Dictionary:
	var it := {"g2": "", "depois": after, "peso": weight}
	for n in list.size():
		var pair := String(list[n]).split("@")
		it["g%d" % (n + 1)] = pair[0]
		if pair.size() > 1:
			it["b%d" % (n + 1)] = true
	return it


static func presets() -> Array:
	return [
		["jab", "Jab e distância", {"pe": "jab_longo", "queda": "nenhuma", "arma1": "jab_passo", "arma2": "direto_recuo", "arma3": "jab_plexo", "arma4": "chute_frontal_passo", "teep": 0.4, "counter": 0.3,
			"combos": [_c(["jab", "jab", "direto"], "", "muito"), _c(["jab@body", "direto"]), _c(["jab_finta", "direto_plexo", "gancho_retorno"])]}],
		["corpo", "Caçador de fígado", {"pe": "pressao_boxe", "queda": "nenhuma", "arma1": "gancho_figado", "arma2": "gancho_interno", "arma3": "direto_corpo", "arma4": "uppercut_costela", "body": 0.8, "volume": 0.3, "tough": 0.3,
			"combos": [_c(["jab", "gancho_figado", "gancho"], "", "muito"), _c(["direto_corpo", "gancho_figado"]), _c(["uppercut_frente", "gancho_interno", "gancho_tras"])]}],
		["apaga", "Uma mão basta", {"pe": "mao_pesada", "queda": "nenhuma", "arma1": "overhand_passo", "arma2": "gancho_tras", "arma3": "direto_cruzado", "arma4": "gancho_ombro", "power": 0.8, "volume": -0.4,
			"combos": [_c(["jab", "overhand"], "", "muito"), _c(["cruzado_finta", "gancho_tras"])]}],
		["perna", "Derruba pela perna", {"pe": "chute_baixo", "arma1": "chute_panturrilha", "arma2": "chute_baixo_externo", "arma3": "chute_panturrilha_troca", "arma4": "chute_baixo_dentro", "low_kicks": 1.0,
			"combos": [_c(["jab", "direto", "chute_baixo"], "", "muito"), _c(["gancho", "chute_panturrilha"]), _c(["direto", "gancho", "chute_baixo_externo"])]}],
		["tailandes", "Oito armas", {"pe": "clinch_thai", "arma1": "joelhada_puxada", "arma2": "cotovelada_corte", "arma3": "chute_corpo", "arma4": "cotovelada_ascendente", "plum": 0.8, "elbows": 0.8, "teep": 0.5,
			"combos": [_c(["direto", "cotovelada"], "clinch", "muito"), _c(["joelhada_diagonal", "cotovelada_volta"], "clinch"), _c(["chute_frontal", "direto", "chute_corpo"])]}],
		["canela", "Chute alto na hora certa", {"pe": "chutador", "arma1": "chute_costela", "arma2": "chute_alto_troca", "arma3": "chute_medio_troca", "arma4": "chute_frontal_tras", "teep": 0.4,
			"combos": [_c(["chute_corpo", "chute_alto"], "", "muito"), _c(["jab", "direto", "chute_alto_frente"]), _c(["chute_baixo_frente", "chute_pergunta"])]}],
		["espada", "Entra e some", {"pe": "lateral", "queda": "nenhuma", "arma1": "chute_lateral", "arma2": "direto_passo", "arma3": "superman", "arma4": "chute_gancho", "blitz": 0.9, "counter": 0.4,
			"combos": [_c(["chute_lateral", "direto_passo"], "", "muito"), _c(["direto_passo", "jab_recuo"]), _c(["jab_finta", "superman"])]}],
		["giro", "Ninguém esperava", {"pe": "giros", "arma1": "cotovelada_giratoria", "arma2": "chute_giratorio", "arma3": "backfist", "arma4": "chute_pergunta", "arma5": "joelhada_voadora", "spin": 1.0,
			"combos": [_c(["jab", "backfist"], "", "muito"), _c(["chute_corpo", "chute_giratorio"]), _c(["chute_baixo", "chute_rodado"])]}],
		["contra", "Espera e cobra", {"pe": "contragolpe", "queda": "nenhuma", "arma1": "direto_esquiva", "arma2": "gancho_retorno", "arma3": "uppercut_intercepta", "arma4": "jab_encontro", "counter": 1.0, "head_movement": 0.7, "volume": -0.3,
			"combos": [_c(["direto_esquiva", "gancho"], "", "muito"), _c(["gancho_retorno", "direto", "chute_baixo_resposta"])]}],
		["metralha", "Não para nunca", {"pe": "volume", "arma1": "jab_vertical", "arma2": "direto", "arma3": "gancho_retorno", "arma4": "chute_baixo_frente", "volume": 1.0, "tough": 0.4,
			"combos": [_c(["jab", "direto", "gancho", "direto"], "", "muito"), _c(["jab", "gancho@body", "gancho", "chute_baixo"]), _c(["direto", "gancho", "direto", "gancho", "uppercut"])]}],
		["corrente", "Corrente de quedas", {"pe": "mao_pesada", "queda": "single", "chao": "castigo", "arma1": "overhand", "arma2": "jab_passo", "chain": 1.0, "ride": 0.6, "gnp": 0.7, "quedas": ["single", "duas_pernas", "ankle_pick"],
			"combos": [_c(["jab", "overhand"], "shot", "muito"), _c(["jab_passo", "direto"], "shot")]}],
		["grade", "Prensa e cansa", {"pe": "dirty", "queda": "cintura", "chao": "cem_quilos", "arma1": "uppercut_curto", "arma2": "soco_curto", "arma3": "joelhada_coxa", "cage": 1.0, "dirty": 0.8, "quedas": ["corpo", "trip", "levantamento"],
			"combos": [_c(["overhand", "gancho"], "clinch", "muito"), _c(["jab", "uppercut_frente"], "clinch")]}],
		["arremesso", "Voa quem encosta", {"pe": "dirty", "queda": "arremesso", "chao": "cem_quilos", "throws": 1.0, "ride": 0.4, "quedas": ["uchi_mata", "quadril", "suplex", "harai"], "subs": ["katagatame", "kimura"],
			"combos": [_c(["jab", "overhand"], "clinch", "muito")]}],
		["costas", "Sombra nas costas", {"pe": "jab_longo", "queda": "duplo", "chao": "costas", "back": 1.0, "ride": 0.4, "scramble": 0.4, "subs": ["mata_leao", "neck_crank"],
			"combos": [_c(["jab", "direto"], "shot", "muito")]}],
		["teia", "Teia por baixo", {"pe": "chute_baixo", "queda": "duplo", "chao": "guarda", "guard": 1.0, "guillotine": 0.5, "subs": ["triangulo", "chave_braco", "omoplata"], "quedas": ["puxar_guarda", "trip"],
			"combos": [_c(["jab", "direto"], "clinch")]}],
		["calcanhar", "Ninguém guarda a perna", {"pe": "volume", "queda": "single", "chao": "pernas", "legs": 1.0, "scramble": 0.6, "subs": ["chave_calcanhar", "chave_joelho", "botinha"], "quedas": ["ankle_pick", "single_baixa"],
			"combos": [_c(["jab", "direto"], "shot")]}],
	]


## Sorteio que combina: o jeito puxa as armas e as combinações da família dele.
static func shuffle(group: String, rng: RandomNumberGenerator, now: Dictionary) -> Dictionary:
	var out := now.duplicate(true)
	var stands := OwnStyle.STAND.keys()
	var stand: Dictionary = OwnStyle.STAND[now.pe if now.pe != "" and group != "Jeito" else stands[rng.randi() % stands.size()]]
	match group:
		"Jeito":
			out.pe = stands[rng.randi() % stands.size()]
			out.queda = (["nenhuma"] + OwnStyle.ENTRY.keys())[rng.randi() % 5]
			out.chao = (["nenhum"] + OwnStyle.MAT.keys())[rng.randi() % 7]
		"Armas":
			var pool: Array = (stand.arms as Array).duplicate()
			for s: Array in strikes():
				if rng.randf() < 0.05:
					pool.append(s[0])
			for i in ARMS:
				out["arma%d" % (i + 1)] = pool.pop_at(rng.randi() % pool.size()) if not pool.is_empty() and i < 5 else ""
		"Combinações":
			var list := []
			for i in 3:
				var base: Array = (stand.combos as Array)[rng.randi() % (stand.combos as Array).size()]
				var moves: Array = (base[0] as Array).duplicate()
				if moves.size() < 4 and rng.randf() < 0.6:
					moves.append((stand.arms as Array)[rng.randi() % (stand.arms as Array).size()])
				list.append(DesignSpec.full(combo_fields({}), _c(moves, base[1], ["pouco", "normal", "muito"][rng.randi() % 3])))
			out.combos = list
		_:
			out = DesignSpec.random(fields().filter(func(f: Dictionary) -> bool: return f.grupo == group), rng, now)
	return out
