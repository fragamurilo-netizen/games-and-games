class_name NpcExpression
extends RefCounted
## Expressão e linguagem corporal de uma pessoa. Lê o estado do funcionário (humor, estresse,
## energia, traços, o que está fazendo, bronca ou elogio recente do chefe), escolhe a emoção pelas
## regras de `data/expressoes.json` e entrega ao HumanAnimator os parâmetros de rosto, postura e
## andar já misturados. A troca de emoção é gradual: ninguém fecha a cara num quadro só.
##
## Emoções: neutro, feliz, cansado, irritado, ansioso, concentrado, preocupado, entusiasmado,
## frustrado, confiante, desinteressado. Só em cena (conversa, briga): triste, envergonhado,
## surpreso e rindo.

const EMOTIONS := ["neutro", "feliz", "cansado", "irritado", "ansioso", "concentrado", "preocupado",
	"entusiasmado", "frustrado", "confiante", "desinteressado", "triste", "envergonhado", "surpreso", "rindo"]
## Parâmetros que multiplicam (valem 1 quando ausentes); o resto soma (vale 0).
const MULS := ["respira", "respira_amp", "andar_vel", "andar_braco", "andar_balanco", "olhar_vaga"]
const KEYS := ["sorriso", "sobrancelha", "franze", "inclina_sob", "palpebra", "olhar_baixo", "olhar_vaga", "boca_abre",
	"boca_larga", "coluna", "peito", "ombros", "cabeca", "inclina", "respira", "respira_amp", "inquieto", "andar_vel",
	"andar_braco", "andar_balanco"]
const SCOLD := ["xingar", "humilhar", "ameacar", "cobrar", "cortar_salario", "confrontar", "mandar_trabalhar"]
const PRAISE := ["elogiar", "elogiar_publico", "bonus", "aumento", "promover", "folga"]
const MEMORY_MIN := 90.0           # minutos de jogo que uma bronca ou um elogio ficam no rosto
const PICK_EVERY := 0.6            # segundos reais entre uma decisão e outra

static var _rules_cache: Array = []
static var _motion_rules: Dictionary = {}
const MOTION_KEYS := ["tension", "confidence", "openness", "listen", "focus"]
const MOTION_INPUTS := ["atrasada", "observado", "autonomia", "disfarce", "novato", "eloquente",
	"concluida", "reunioes", "silencioso", "escuta", "apoio", "meticuloso", "tarefa", "distraido"]

var emotion := "neutro"
var intensity := 0.0
var params: Dictionary = {}        # parâmetros misturados, prontos para o animador
var _target: Dictionary = {}
var _pick_in := 0.0
var forced := ""                   # teste e editor: fixa uma emoção
var screen_body := ""              # jeito de quem abriu outra coisa no computador (Computers.body)
var forced_intensity := 1.0


func _init() -> void:
	params = neutral()
	_target = neutral()


static func neutral() -> Dictionary:
	var d := {}
	for k: String in KEYS:
		d[k] = 1.0 if k in MULS else 0.0
	return d


## Parâmetros de uma emoção numa intensidade (0..1), por cima do neutro.
static func params_for(name: String, k: float) -> Dictionary:
	var base := neutral()
	var src: Dictionary = (DB.expressions.get("emocoes", {}) as Dictionary).get(name, {})
	for key: String in KEYS:
		if not src.has(key):
			continue
		var v := float(src[key])
		if key in MULS:
			base[key] = lerpf(1.0, v, k)
		else:
			base[key] = v * k
	return base


static func _rules() -> Array:
	if _rules_cache.is_empty():
		for r: Dictionary in DB.expressions.get("regras", []):
			var ex := Expression.new()
			if ex.parse(str(r["peso"]), PackedStringArray(_var_names())) != OK:
				push_error("expressoes.json: fórmula inválida %s (%s)" % [r["peso"], ex.get_error_text()])
				continue
			_rules_cache.append({"emocao": str(r["emocao"]), "ex": ex})
	return _rules_cache


static func _var_names() -> Array:
	var names: Array = ["humor", "estresse", "energia", "motivacao", "satisfacao", "respeito", "medo", "simpatia",
		"trabalhando", "conversando", "falando", "bronca", "elogio"]
	for t: Dictionary in DB.traits.values():
		names.append("t_" + str(t["id"]))
	return names


## Variáveis das regras para um funcionário agora.
static func vars_of(e: Employee, now_min: float) -> Dictionary:
	var out := {}
	for k: String in ["humor", "estresse", "energia", "motivacao", "satisfacao", "respeito", "medo", "simpatia"]:
		out[k] = e.v(k)
	var act := str(e.act.get("id", ""))
	out["trabalhando"] = 1.0 if act == "trabalhar" and not e.moving else 0.0
	out["conversando"] = 1.0 if act == "conversar" or e.talking else 0.0
	out["falando"] = 1.0 if e.fala != "" else 0.0
	out["bronca"] = _recent(e, SCOLD, now_min)
	out["elogio"] = _recent(e, PRAISE, now_min)
	for t: Dictionary in DB.traits.values():
		out["t_" + str(t["id"])] = e.t(str(t["id"]))
	return out


static func _recent(e: Employee, acts: Array, now_min: float) -> float:
	var best := 0.0
	for a: String in acts:
		var age := now_min - e.ultima(a)
		if age >= 0.0 and age < MEMORY_MIN:
			best = maxf(best, 1.0 - age / MEMORY_MIN)
	return best


## Escolhe a emoção pelas regras. Devolve [emoção, intensidade 0..1].
static func choose(vars: Dictionary) -> Array:
	var names := _var_names()
	var vals: Array = []
	for n: String in names:
		vals.append(float(vars.get(n, 0.5)))
	var best := "neutro"
	var best_w := 0.0
	for r: Dictionary in _rules():
		var ex: Expression = r["ex"]
		var w: Variant = ex.execute(vals, null, false)
		if ex.has_execute_failed():
			continue
		if float(w) > best_w:
			best_w = float(w)
			best = r["emocao"]
	if best_w < float(DB.expressions.get("limiar", 0.22)):
		return ["neutro", 0.0]
	return [best, clampf(best_w, 0.0, 1.0)]


## A IA já decidiu o que fazer. Só lemos esse contexto no ritmo da escolha de
## emoção. Não há referências ao funcionário, sorteios ou dados novos no save.
func _motion(e: Employee, now_min: float, vars: Dictionary) -> void:
	var cfg: Dictionary = DB.expressions.gestures
	var style: String = e.mente.get("identity", {}).get("style", "")
	var reason: String = e.mente.get("activity_reason", "")
	var habits: Array = e.vida.get("manias", [])
	var task: Dictionary = e.mente.get("tarefa", {})
	var disguise := float(e.mente.get("fingindo_ate", -1.0)) > now_min
	var first := bool(e.mente.get("personal_day", {}).get("first_day", false))
	var watch := clampf(float(e.mente.get("vigiado", 0.0)) / 4.0, 0.0, 1.0)
	var acc: Array = e.aparencia.get("acessorios", [])
	var role := ""
	var job := e.cargo.to_lower()
	for group: String in cfg.roles:
		for marker: String in cfg.roles[group]:
			if job.contains(marker):
				role = group
				break
		if role != "":
			break
	var names := _var_names()
	names.append_array(MOTION_INPUTS)
	vars.merge({"atrasada": float(task.get("atrasada", false) and not task.get("feita", false)),
		"observado": watch, "autonomia": float(style == "independence"), "disfarce": float(disguise),
		"novato": float(first), "eloquente": float(style in ["credit", "influence"]),
		"concluida": float(task.get("feita", false)), "reunioes": float("reunioes" in habits),
		"silencioso": float("silencioso" in habits), "escuta": float(style in ["listen", "study"]),
		"apoio": float(reason in ["welcome", "support", "review"]), "meticuloso": float(style in ["clarity", "pace"] or "organizado" in habits),
		"tarefa": float(reason in ["task", "agreed"] or "workaholic" in habits),
		"distraido": float("bagunceiro" in habits or "celular" in habits)})
	var values := []
	for name: String in names:
		values.append(vars[name])
	for key: String in MOTION_KEYS:
		if not _motion_rules.has(key):
			var ex := Expression.new()
			if ex.parse(cfg.weights[key], PackedStringArray(names)) != OK:
				push_error(ex.get_error_text())
				continue
			_motion_rules[key] = ex
		var rule: Expression = _motion_rules[key]
		var result: Variant = rule.execute(values, null, false)
		if not rule.has_execute_failed():
			_target[key] = float(result)
	# Valores discretos só escolhem o próximo gesto. Os pesos entram suavemente.
	_target["office"] = {"role": role, "headset": "headset" in acc, "watch": "relogio" in acc,
		"glasses": HumanBuilder._glasses_of(e.aparencia) not in ["", "nenhum"], "coffee": "cafe_toda_hora" in habits,
		"punctual": "pontual" in habits or style == "pace", "disguise": disguise,
		"curious": "fofoqueiro" in habits, "watched": watch > 0.35, "quiet": "silencioso" in habits, "tela": screen_body}
	# Resíduos emocionais aparecem mesmo se a emoção dominante for concentração.
	var pressure := float(_target.get("tension", 0.0))
	var assured := float(_target.get("confidence", 0.0)) * (1.0 - pressure)
	_target.ombros += 4.3 * pressure - 1.6 * assured
	_target.peito += 3.2 * pressure - 5.0 * assured
	_target.cabeca += 3.0 * pressure - 3.5 * assured
	_target.respira *= 1.0 + 0.33 * pressure
	_target.inquieto = maxf(_target.inquieto, pressure * 0.78)
	_target.andar_braco *= 1.0 + 0.18 * assured - 0.23 * pressure
	_target.sorriso = clampf(_target.sorriso - 0.24 * pressure + 0.11 * assured, -1.0, 1.0)
	_target.inclina_sob += 4.8 * pressure


## Atualiza a cada quadro (tempo real). `e` nulo é o chefe.
func update(e: Employee, now_min: float, real_dt: float) -> void:
	_pick_in -= real_dt
	if _pick_in <= 0.0:
		_pick_in = PICK_EVERY
		var pick: Array
		var context := {}
		if forced != "":
			pick = [forced, forced_intensity]
		elif e == null:
			var bc: Dictionary = DB.expressions.get("chefe", {})
			pick = [str(bc.get("emocao", "confiante")), float(bc.get("intensidade", 0.5))]
		else:
			context = vars_of(e, now_min)
			pick = choose(context)
		emotion = pick[0]
		intensity = pick[1]
		_target = params_for(emotion, intensity)
		if not context.is_empty():
			_motion(e, now_min, context)
			params["office"] = _target.office
		elif params.has("office"):
			params.erase("office")
			for key: String in MOTION_KEYS:
				params.erase(key)
	# rosto muda em ~0,5 s, corpo em ~1,5 s
	var fast := 1.0 - exp(-4.0 * maxf(real_dt, 0.0))
	var slow := 1.0 - exp(-1.4 * maxf(real_dt, 0.0))
	if params.has("office"):
		for key: String in MOTION_KEYS:
			params[key] = lerpf(float(params.get(key, 0.0)), float(_target.get(key, 0.0)), fast if key == "tension" else slow)
	for k: String in KEYS:
		var f := fast if k in ["sorriso", "sobrancelha", "franze", "inclina_sob", "palpebra", "boca_abre", "boca_larga", "olhar_baixo"] else slow
		params[k] = lerpf(float(params[k]), float(_target[k]), f)


## Fixa já os parâmetros (troca de corpo, teste).
func snap() -> void:
	params = _target.duplicate()
