class_name NpcExpression
extends RefCounted
## Expressão e linguagem corporal de uma pessoa. Lê o estado do funcionário (humor, estresse,
## energia, traços, o que está fazendo, bronca ou elogio recente do chefe), escolhe a emoção pelas
## regras de `data/expressoes.json` e entrega ao HumanAnimator os parâmetros de rosto, postura e
## andar já misturados. A troca de emoção é gradual: ninguém fecha a cara num quadro só.
##
## Emoções: neutro, feliz, cansado, irritado, ansioso, concentrado, preocupado, entusiasmado,
## frustrado, confiante, desinteressado.

const EMOTIONS := ["neutro", "feliz", "cansado", "irritado", "ansioso", "concentrado", "preocupado",
	"entusiasmado", "frustrado", "confiante", "desinteressado"]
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

var emotion := "neutro"
var intensity := 0.0
var params: Dictionary = {}        # parâmetros misturados, prontos para o animador
var _target: Dictionary = {}
var _pick_in := 0.0
var forced := ""                   # teste e editor: fixa uma emoção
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


## Atualiza a cada quadro (tempo real). `e` nulo é o chefe.
func update(e: Employee, now_min: float, real_dt: float) -> void:
	_pick_in -= real_dt
	if _pick_in <= 0.0:
		_pick_in = PICK_EVERY
		var pick: Array
		if forced != "":
			pick = [forced, forced_intensity]
		elif e == null:
			var bc: Dictionary = DB.expressions.get("chefe", {})
			pick = [str(bc.get("emocao", "confiante")), float(bc.get("intensidade", 0.5))]
		else:
			pick = choose(vars_of(e, now_min))
		emotion = pick[0]
		intensity = pick[1]
		_target = params_for(emotion, intensity)
	# rosto muda em ~0,5 s, corpo em ~1,5 s
	var fast := 1.0 - exp(-4.0 * maxf(real_dt, 0.0))
	var slow := 1.0 - exp(-1.4 * maxf(real_dt, 0.0))
	for k: String in KEYS:
		var f := fast if k in ["sorriso", "sobrancelha", "franze", "inclina_sob", "palpebra", "boca_abre", "boca_larga", "olhar_baixo"] else slow
		params[k] = lerpf(float(params[k]), float(_target[k]), f)


## Fixa já os parâmetros (troca de corpo, teste).
func snap() -> void:
	params = _target.duplicate()
