extends RefCounted
## O técnico na beira do tatame. Pede um golpe, uma sequência ou uma defesa por vez, olhando o que está acontecendo: a guarda
## que o parceiro fechou, a canela que está entrando, o que a pessoa ainda não usou. Cumprir em seguida multiplica os pontos.

const Strikes := preload("res://scripts/systems/direct_striking.gd")

## id: [o que ele grita, passos na ordem, posição, peso]. Um passo só precisa acertar; na sequência basta uma mão entrar.
const CALLS := {
	"jab": ["Jab!", ["jab"], "solto", 1.0],
	"jabs": ["Jab, jab!", ["jab", "jab"], "solto", 1.0],
	"um_dois": ["Jab, direto!", ["jab", "reto"], "solto", 1.5],
	"um_dois_gancho": ["Jab, direto, gancho!", ["jab", "reto", "gancho"], "solto", 1.2],
	"reto_gancho": ["Direto, gancho!", ["reto", "gancho"], "solto", 1.0],
	"gancho": ["Gancho!", ["gancho"], "solto", 0.8],
	"upper": ["Uppercut!", ["upper"], "solto", 0.7],
	"corpo": ["Bate no corpo!", ["corpo"], "solto", 0.9],
	"jab_corpo": ["Jab em cima, corpo embaixo!", ["jab", "corpo"], "solto", 0.8],
	"perna": ["Chuta a perna!", ["perna"], "solto", 0.9],
	"mao_perna": ["Mãos, depois a perna!", ["mao", "mao", "perna"], "solto", 0.8],
	"chute": ["Solta o chute!", ["chute"], "solto", 0.6],
	"sai": ["Sai da linha!", ["sai"], "defesa", 0.9],
	"responde": ["Defende e responde!", ["defende", "contra"], "defesa", 1.4],
	"checa": ["Ergue a canela!", ["checa"], "chutes", 0.3],
	"freia": ["Não deixa ele te derrubar!", ["freia"], "quedas", 1.6],
	"queda": ["Derruba!", ["queda"], "luta", 0.7],
	"clinch": ["Encurta e abraça!", ["clinch"], "luta", 0.3],
	"joelho": ["Joelho!", ["perto"], "clinch", 1.0],
	"sai_clinch": ["Sai do abraço!", ["solta"], "clinch", 0.7],
	"bate": ["Bate por cima!", ["bate", "bate"], "cima", 1.0],
	"passa": ["Passa a guarda!", ["passa"], "cima", 1.2],
	"pega": ["Procura a finalização!", ["fin"], "cima", 0.7],
	"levanta": ["Levanta!", ["levanta"], "baixo", 1.3],
	"raspa": ["Gira o quadril e inverte!", ["raspa"], "baixo", 1.0],
	"pega_baixo": ["Procura a finalização!", ["fin"], "baixo", 0.5],
}
const ARM := "arma"
## Pausa entre dois pedidos e tempo para cumprir um.
const REST := Vector2(1.8, 4.2)
const WINDOW := 7.0
## Entre dois golpes da mesma sequência.
const LINK := 1.5
const PRAISE := ["Isso!", "Boa!", "Limpo!", "É essa!", "De novo assim!"]

var _spar: RefCounted
var _rng := RandomNumberGenerator.new()
## Pedidos feitos, cumpridos, a sequência de agora e a maior.
var asked := 0
var done := 0
var streak := 0
var best := 0
var id := ""
var text := ""
## Quanto do tempo do pedido ainda resta, de 1 a 0, e quantos passos já saíram.
var left := 0.0
var at := 0
var steps: Array = []
## "" sem pedido, "pede", "feito" ou "passou": o que a tela mostra, e há quanto tempo.
var state := ""
var since := 0.0
var _window := WINDOW
var _wait := 3.0
var _last_t := -9.0
var _hit := false
var _said := {}
var _blocked := 0.0
var _kicked := 0.0
var _jabbed := 0.0
var _used := {"corpo": 0, "perna": 0, "jab": 0, "gancho": 0}
var _defended := -9.0


func _init(spar: RefCounted, seed_value: int) -> void:
	_spar = spar
	_rng.seed = seed_value


func bell(_e: FightEngine) -> void:
	_clear()
	_wait = 3.2
	streak = 0


func _clear() -> void:
	id = ""
	text = ""
	steps = []
	at = 0
	left = 0.0
	state = ""
	since = 0.0


func tick(e: FightEngine, dt: float) -> void:
	since += dt
	_blocked = maxf(0.0, _blocked - dt * 0.14)
	_kicked = maxf(0.0, _kicked - dt * 0.08)
	_jabbed = maxf(0.0, _jabbed - dt * 0.12)
	if state == "pede":
		if not _fits(e, id):
			# A luta mudou de lugar. O pedido não vale mais, e ninguém paga por isso.
			asked -= 1
			_clear()
			_wait = 1.2
			return
		left = maxf(0.0, left - dt / _window)
		if left <= 0.0:
			state = "passou"
			since = 0.0
			streak = 0
			_wait = _rng.randf_range(REST.x, REST.y)
		return
	_wait -= dt
	if _wait <= 0.0 and e.round_s - e.t > 6.0 and e._submission == null:
		_ask(e)


func _place(e: FightEngine) -> String:
	match e.pos:
		"clinch": return "clinch"
		"chao": return "cima" if e.top == 0 else "baixo"
	return "solto"


## O pedido cabe na posição de agora e no parceiro de hoje?
func _fits(e: FightEngine, call: String) -> bool:
	var need: String = "solto" if call.begins_with(ARM) else String(CALLS[call][2])
	var here := _place(e)
	var b: String = _spar.behavior
	match need:
		"defesa": return here == "solto" and _spar.pace() > 0.0
		"chutes": return here == "solto" and (b == "chutes" or b == "livre")
		"quedas": return here == "solto" and (b == "quedas" or b == "livre" and id == call)
		"luta": return here == "solto"
	return here == need


func _ask(e: FightEngine) -> void:
	var options: Array = []
	var weights: Array = []
	for call: String in CALLS:
		if not _fits(e, call):
			continue
		var w := float(CALLS[call][3]) / (1.0 + 1.8 * float(_said.get(call, 0.0)))
		match call:
			"corpo", "jab_corpo":
				w *= 1.0 + 1.6 * _blocked + (0.8 if _used.corpo == 0 and e.t > 40.0 else 0.0)
			"perna", "mao_perna":
				w *= 1.0 + (0.9 if _used.perna == 0 and e.t > 40.0 else 0.0)
			"checa":
				w *= (3.0 if _spar.behavior == "chutes" else 1.0) + 3.5 * _kicked
			"responde", "sai":
				w *= 1.0 + 1.2 * _jabbed
			"queda", "clinch":
				w *= 0.15 if _spar.behavior in ["jab", "boxe", "chutes", "quedas"] else 1.0
			"um_dois_gancho", "mao_perna":
				w *= 0.6 + 0.2 * e.level
		options.append(call)
		weights.append(w)
	if e.pos == "solto":
		# O golpe da pessoa: o que ela equipou ou traz de casa.
		for kind: String in e.direct_school_actions().slice(0, 3):
			options.append(ARM + ":" + kind)
			weights.append(0.45 / (1.0 + 1.8 * float(_said.get(ARM + ":" + kind, 0.0))))
	if options.is_empty():
		_wait = 1.0
		return
	var total := 0.0
	for w: float in weights:
		total += w
	var roll := _rng.randf() * total
	var pick := 0
	while pick < options.size() - 1 and roll > float(weights[pick]):
		roll -= float(weights[pick])
		pick += 1
	id = options[pick]
	if id.begins_with(ARM):
		var kind := id.get_slice(":", 1)
		text = "%s!" % e.direct_school_label(kind)
		steps = ["=" + kind]
	else:
		text = I18n.t(String(CALLS[id][0]))
		steps = CALLS[id][1]
		if id == "corpo" and _blocked > 1.0:
			text = I18n.t("Ele fechou em cima. Corpo!")
	for call: String in _said:
		_said[call] = float(_said[call]) * 0.7
	_said[id] = float(_said.get(id, 0.0)) + 1.0
	asked += 1
	at = 0
	_hit = false
	_last_t = e.t
	_window = (WINDOW + 1.6 * (steps.size() - 1)) * (1.16 - 0.08 * e.level)
	if id in ["queda", "passa", "raspa", "levanta", "pega", "pega_baixo", "freia", "clinch"]:
		_window += 6.0
	left = 1.0
	state = "pede"
	since = 0.0


func see(e: FightEngine, b: Dictionary) -> void:
	_learn(b, e.t)
	if state != "pede" or at >= steps.size():
		return
	var want := String(steps[at])
	if not _matches(want, b, e.t):
		return
	if steps.size() > 1 and at > 0 and e.t - _last_t > LINK:
		# Parou no meio: a sequência recomeça deste golpe, se ele for o primeiro.
		at = 0
		_hit = false
		if not _matches(String(steps[0]), b, e.t):
			return
	var struck: bool = b.type in ["golpe", "gnp"] and int(b.side) == 0
	if struck:
		_hit = _hit or bool(b.get("hit", false))
		if steps.size() == 1 and not _hit:
			return
	_last_t = e.t
	at += 1
	if at < steps.size():
		return
	if struck and not _hit:
		at = 0
		return
	done += 1
	streak += 1
	best = maxi(best, streak)
	_spar._score(roundi(300.0 * minf(2.0, 1.0 + 0.2 * (streak - 1))), e)
	state = "feito"
	since = 0.0
	text = I18n.t(PRAISE[_rng.randi_range(0, PRAISE.size() - 1)])
	_wait = _rng.randf_range(REST.x, REST.y) * (1.0 - 0.10 * mini(streak, 4))


func _learn(b: Dictionary, now: float) -> void:
	if b.type != "golpe":
		return
	var kind := Strikes.family(String(b.k))
	if int(b.side) == 0:
		if b.get("def", "") in ["block", "cover", "parry"] and b.z == "head":
			_blocked += 1.0
		if b.z == "body":
			_used.corpo += 1
		elif b.z == "legs":
			_used.perna += 1
		return
	if b.hit:
		if b.z == "legs":
			_kicked += 1.0
		elif kind.begins_with("jab"):
			_jabbed += 1.0
	elif b.get("def", "") != "back":
		_defended = now


func _matches(want: String, b: Dictionary, now: float) -> bool:
	var mine := int(b.side) == 0
	match String(b.type):
		"golpe":
			var kind := Strikes.family(String(b.k))
			if not mine:
				var def := String(b.get("def", ""))
				if b.hit or def.is_empty():
					return false
				match want:
					"sai": return def in ["slip", "roll", "lean", "legback"]
					"checa": return def == "check"
					"defende": return def != "back"
				return false
			if want.begins_with("="):
				return String(b.k) == want.substr(1) or kind == Strikes.family(want.substr(1))
			var skill := String(FightEngine.STRIKES[kind].skill)
			match want:
				"jab": return kind.begins_with("jab")
				"reto": return kind.begins_with("direto")
				"gancho": return kind.begins_with("gancho") or kind.begins_with("cruzado") or kind.begins_with("overhand")
				"upper": return kind.begins_with("uppercut")
				"mao": return skill == "maos"
				"corpo": return b.z == "body"
				"perna": return b.z == "legs"
				"chute": return skill == "chutes"
				"perto": return skill == "clinch"
				"contra": return now - _defended < 1.9
		"gnp": return mine and want == "bate"
		"queda": return want == "queda" and mine and b.get("ok", false) or want == "freia" and not mine and not b.get("ok", false)
		"clinch": return mine and want == "clinch"
		"solta": return mine and want == "solta"
		"passa": return mine and want == "passa"
		"raspa": return mine and want == "raspa"
		"levanta": return mine and want == "levanta"
		"fin": return mine and want == "fin"
	return false


## Uma frase para o descanso: o que mais custou, ou o que faltou.
func advice(e: FightEngine) -> String:
	var took: Dictionary = _spar.taken
	var all := int(took.head) + int(took.body) + int(took.legs)
	var hits: int = _spar.landed[0]
	if all >= 6 and int(took.legs) >= all * 0.45:
		return I18n.t("Ele está chutando a sua perna. Ergue a canela antes de responder.")
	if all >= 8 and _jabbed > 1.2:
		return I18n.t("O jab dele está entrando de graça. Tira a cabeça e devolve.")
	if all > hits + 5:
		return I18n.t("Você está parado na frente dele. Bate e sai para o lado.")
	if float(e.s[0].st) < 0.35:
		return I18n.t("Solta menos e respira entre uma série e outra.")
	if hits >= 8 and _used.corpo == 0:
		return I18n.t("Está tudo indo na cabeça. Mistura o corpo.")
	if _spar.thrown[0] >= 20 and hits < _spar.thrown[0] * 0.3:
		return I18n.t("Muito golpe no vazio. Encurta um passo antes de soltar.")
	if _spar.best_combo < 3 and hits >= 6:
		return I18n.t("Um golpe por vez ele lê. Solta dois, três e sai.")
	if streak >= 4:
		return I18n.t("É isso. Agora com ele mais duro.")
	return I18n.t("Bom. Mesma calma no próximo.")
