extends RefCounted
## O ritmo do rival em pé na luta jogada: mede de fora, entra com uma série inteira, sai num ângulo e
## espera a próxima brecha. Antes ele soltava um golpe, parava quatro segundos e soltava outro, chutava
## a mesma perna o round todo e socava o vazio quando o jogador recuava.
## As séries são as da escola do atleta e as que toda academia ensina, pesadas pelo tipo dele, pelo
## round e pelo que as trocas mostraram. Nada aqui lê o direcional, os botões ou o comando na fila.
const Striking := preload("res://scripts/systems/direct_striking.gd")
const Level := preload("res://scripts/systems/fight_level.gd")

enum Phase { MEDE, ENTRA, SAI }

## Golpes por segundo de quem luta no ritmo 1. O de cada atleta multiplica por `FightEngine._rate`.
const TEMPO := 0.46
## Fração do golpe que precisa estar paga para a série começar. O resto ele deve e descansa depois.
const ENTRY := 0.72
## Onde ele espera e onde trabalha, na régua da distância (0 longe, 2 colado).
const STAND := [0.22, 0.68, 1.16]
const WORK := [0.42, 1.14, 1.76]
## Séries de qualquer academia. `at` é de onde partem.
const BOOK := [
	{"s": ["jab"], "at": 0, "w": 1.5}, {"s": ["jab_passo"], "at": 0, "w": 1.1}, {"s": ["jab", "jab_passo"], "at": 0, "w": 0.9},
	{"s": ["jab_passo", "direto"], "at": 0, "w": 1.5}, {"s": ["jab", "jab_passo", "direto"], "at": 0, "w": 1.0},
	{"s": ["jab_passo", "direto", "gancho"], "at": 0, "w": 0.9}, {"s": ["jab_finta", "direto_passo"], "at": 0, "w": 0.6},
	{"s": ["jab_corpo_passo", "overhand"], "at": 0, "w": 0.7}, {"s": ["direto_passo", "gancho"], "at": 0, "w": 0.7},
	{"s": ["chute_baixo"], "at": 0, "w": 1.0}, {"s": ["chute_panturrilha"], "at": 0, "w": 0.8}, {"s": ["chute_baixo_dentro", "direto_passo"], "at": 0, "w": 0.7},
	{"s": ["chute_frontal"], "at": 0, "w": 0.9}, {"s": ["chute_corpo"], "at": 0, "w": 0.9}, {"s": ["chute_chicote"], "at": 0, "w": 0.6},
	{"s": ["chute_frontal", "direto_passo"], "at": 0, "w": 0.6}, {"s": ["jab", "chute_corpo"], "at": 0, "w": 0.7}, {"s": ["jab", "chute_baixo"], "at": 0, "w": 0.9},
	{"s": ["jab", "chute_alto"], "at": 0, "w": 0.4}, {"s": ["superman"], "at": 0, "w": 0.25}, {"s": ["gancho_gazela", "direto"], "at": 0, "w": 0.3},
	{"s": ["jab"], "at": 1, "w": 1.0}, {"s": ["jab", "direto"], "at": 1, "w": 1.8}, {"s": ["jab", "jab", "direto"], "at": 1, "w": 1.0},
	{"s": ["jab", "direto", "gancho"], "at": 1, "w": 1.5}, {"s": ["jab", "direto", "gancho", "direto"], "at": 1, "w": 0.8},
	{"s": ["direto", "gancho"], "at": 1, "w": 1.1}, {"s": ["gancho", "direto"], "at": 1, "w": 0.9}, {"s": ["jab", "gancho"], "at": 1, "w": 0.8},
	{"s": ["jab", "direto_corpo"], "at": 1, "w": 1.0}, {"s": ["jab", "direto", "gancho_figado"], "at": 1, "w": 1.0}, {"s": ["gancho_figado", "gancho"], "at": 1, "w": 0.9},
	{"s": ["jab", "gancho_figado", "direto"], "at": 1, "w": 0.7}, {"s": ["direto_corpo", "gancho", "direto"], "at": 1, "w": 0.7},
	{"s": ["jab", "uppercut", "gancho"], "at": 1, "w": 0.7}, {"s": ["direto", "gancho_figado", "gancho"], "at": 1, "w": 0.7},
	{"s": ["jab_corpo_passo", "overhand"], "at": 1, "w": 0.7}, {"s": ["overhand", "gancho"], "at": 1, "w": 0.6},
	{"s": ["jab", "direto", "chute_baixo"], "at": 1, "w": 1.0}, {"s": ["direto", "gancho", "chute_baixo"], "at": 1, "w": 0.8},
	{"s": ["jab", "direto", "chute_corpo"], "at": 1, "w": 0.7}, {"s": ["gancho", "direto", "chute_alto_frente"], "at": 1, "w": 0.3},
	{"s": ["chute_baixo"], "at": 1, "w": 0.6}, {"s": ["chute_corpo"], "at": 1, "w": 0.5},
	{"s": ["gancho_costela", "gancho"], "at": 2, "w": 1.1}, {"s": ["uppercut_curto", "gancho_tras"], "at": 2, "w": 1.0}, {"s": ["soco_curto", "soco_curto", "uppercut"], "at": 2, "w": 0.8},
	{"s": ["gancho_figado", "uppercut", "gancho"], "at": 2, "w": 1.0}, {"s": ["gancho", "uppercut"], "at": 2, "w": 0.9}, {"s": ["joelhada_curta"], "at": 2, "w": 0.8},
	{"s": ["cotovelada", "gancho"], "at": 2, "w": 0.8}, {"s": ["cotovelada_horizontal", "joelhada_curta"], "at": 2, "w": 0.7}, {"s": ["soco_cintura", "gancho_figado", "uppercut"], "at": 2, "w": 0.7},
]
## O gosto de cada tipo. Os números saem do estudo de lutas reais: quem pressiona trabalha o corpo, o
## nocauteador planta o alvo com chute na perna, o chutador acerta mais tronco do que perna.
const TASTE := {
	"pressao": {"jab": 0.9, "reta": 1.3, "gancho": 1.2, "corpo": 1.5, "perna": 1.1, "chute": 0.6, "perto": 1.2, "entra": 0.7},
	"contragolpe": {"jab": 1.5, "reta": 1.2, "gancho": 0.8, "corpo": 0.9, "perna": 1.4, "chute": 0.7, "perto": 0.6, "entra": 0.5},
	"nocauteador": {"jab": 0.7, "reta": 1.1, "gancho": 1.8, "corpo": 0.7, "perna": 2.0, "chute": 0.6, "perto": 0.8, "entra": 1.3},
	"distancia": {"jab": 0.8, "reta": 0.6, "gancho": 0.4, "corpo": 0.5, "perna": 1.2, "chute": 2.9, "perto": 0.5, "entra": 0.7},
	"sprawl": {"jab": 1.2, "reta": 1.4, "gancho": 1.2, "corpo": 0.9, "perna": 1.1, "chute": 0.6, "perto": 0.8, "entra": 0.7},
	"wrestleboxe": {"jab": 1.2, "reta": 1.3, "gancho": 1.1, "corpo": 0.8, "perna": 0.9, "chute": 0.4, "perto": 1.0, "entra": 0.8},
	"grade": {"jab": 1.0, "reta": 0.9, "gancho": 1.0, "corpo": 1.1, "perna": 1.0, "chute": 0.5, "perto": 2.0, "entra": 0.8},
	"pressao_chao": {"jab": 1.3, "reta": 1.1, "gancho": 0.9, "corpo": 0.7, "perna": 0.8, "chute": 0.5, "perto": 1.0, "entra": 0.7},
	"controle": {"jab": 1.3, "reta": 1.1, "gancho": 0.8, "corpo": 0.7, "perna": 1.1, "chute": 0.6, "perto": 1.0, "entra": 0.6},
	"finalizador": {"jab": 1.2, "reta": 1.1, "gancho": 0.8, "corpo": 0.8, "perna": 1.0, "chute": 0.6, "perto": 1.1, "entra": 0.7},
	"brigador": {"jab": 0.6, "reta": 1.1, "gancho": 2.0, "corpo": 1.0, "perna": 1.0, "chute": 0.6, "perto": 1.6, "entra": 1.1},
	"completo": {"jab": 1.0, "reta": 1.0, "gancho": 1.0, "corpo": 1.0, "perna": 1.2, "chute": 1.0, "perto": 1.0, "entra": 0.8},
}
## Iniciativa de cada tipo. O contra-atacador abre menos séries e cobra mais o erro do outro.
const DRIVE := {"pressao": 1.12, "brigador": 1.08, "contragolpe": 0.70, "nocauteador": 0.88, "controle": 0.86, "finalizador": 0.86}
const TRAP := {"contragolpe": 1.42, "sprawl": 1.12, "pressao": 0.86, "brigador": 0.90}
## Chute na perna por round nas lutas que foram aos juízes: um em quatro no primeiro, um em oito no terceiro.
const LOW_BY_ROUND := [1.35, 1.0, 0.72, 0.66, 0.60]
## O mesmo membro com outro alvo, outro alcance ou colado.
const LOW := {"jab": "jab_corpo_passo", "jab_passo": "jab_corpo_passo", "direto": "direto_corpo", "direto_passo": "direto_corpo", "gancho": "gancho_figado",
	"gancho_tras": "gancho_costela", "overhand": "gancho_costela", "uppercut": "soco_cintura", "uppercut_curto": "gancho_figado", "uppercut_frente": "uppercut_corpo"}
const HIGH := {"jab_corpo_passo": "jab", "direto_corpo": "direto", "gancho_figado": "gancho", "gancho_costela": "gancho_tras", "soco_cintura": "uppercut",
	"uppercut_corpo": "uppercut_frente", "chute_corpo": "chute_alto", "chute_redondo_frente": "chute_alto_frente"}
const LONG := {"jab": "jab_passo", "direto": "direto_passo", "gancho": "gancho_longo", "gancho_tras": "overhand_passo", "overhand": "overhand_passo", "uppercut": "direto_passo",
	"uppercut_frente": "gancho_longo", "direto_corpo": "direto_baixo", "gancho_figado": "jab_corpo_passo", "gancho_costela": "direto_baixo", "chute_baixo": "chute_baixo_passo",
	"chute_corpo": "chute_frontal_troca", "chute_alto": "chute_alto_passo", "chute_frontal": "chute_frontal_passo"}
const CLOSE := {"jab": "soco_curto", "jab_passo": "soco_curto", "direto": "uppercut", "direto_passo": "uppercut", "direto_corpo": "gancho_costela", "jab_corpo_passo": "gancho_figado",
	"overhand": "overhand_curto", "overhand_passo": "overhand_curto", "gancho_longo": "gancho", "direto_baixo": "gancho_costela"}

## A mão seguinte de cada resposta: a outra, no andar que ficou aberto.
const AFTER := {"direto": ["gancho", "direto"], "direto_passo": ["gancho", "direto"], "direto_desvio": ["gancho", "direto"], "direto_cruzado": ["gancho"], "direto_recuo": ["gancho"],
	"gancho": ["direto", "gancho_figado"], "gancho_tras": ["gancho", "direto"], "cruzado_pivo": ["direto", "gancho"], "cruzado_saida": ["direto"], "gancho_figado": ["gancho", "direto"],
	"gancho_costela": ["gancho", "uppercut"], "uppercut": ["gancho", "direto"], "uppercut_frente": ["direto", "gancho"], "uppercut_intercepta": ["gancho"], "uppercut_curto": ["gancho_tras"],
	"jab": ["direto", "gancho"], "jab_passo": ["direto", "gancho"], "jab_encontro": ["direto", "gancho"], "jab_recuo": ["direto"], "jab_ascendente": ["direto", "gancho"], "jab_plexo": ["overhand"],
	"jab_corpo_passo": ["overhand", "gancho"], "direto_corpo": ["gancho", "direto"], "overhand": ["gancho"], "overhand_frente": ["direto"], "soco_curto": ["uppercut", "gancho"],
	"chute_baixo": ["direto"], "chute_baixo_frente": ["direto"], "chute_frontal": ["direto_passo"], "chute_corpo": ["direto"], "superman": ["gancho"]}

var phase := Phase.MEDE
var line: Array[String] = []
var step := 0
var at := 1
## Golpes que o ritmo dele já pagou.
var owed := 1.3
var _cost := 1.0
var _since := 0.0
var _late := 0.0
var _rest := 0.0
var _type := "completo"
var _used := {}
var _name := ""
var _sway := 0.0
var _crowded := 0.0
## Uma brecha vista agora: a mão que voltou pelo vazio ou a terceira entrada igual.
var _cue := 0.0
var _weighed := -1.0
## Tentativas recentes de agarrar.
var _grabs := 0.0


func begin(e: FightEngine, i: int) -> void:
	_type = Archetype.of(e.f[i])
	phase = Phase.MEDE
	_grabs = 0.0
	_since = 0.0
	owed = 1.3
	_used.clear()
	drop()


## Larga a série. Mudar de posição, levar um golpe limpo ou perder o alcance encerra o que estava armado.
func drop() -> void:
	line.clear()
	step = 0
	_name = ""
	if phase == Phase.ENTRA:
		phase = Phase.MEDE
		_since = 0.0


func _pace(e: FightEngine, i: int) -> float:
	# Na simulação o mais lento solta um terço do mais ativo. Jogando, esperar dez segundos é ver o outro parado.
	var rate := (0.34 + 0.72 * clampf(e._rate(i), 0.40, 1.65)) * float(Level.PACE[e.level]) * float(DRIVE.get(_type, 1.0))
	# A ameaça de queda é o que esfria a mão de quem troca.
	rate *= 1.0 - 0.34 * clampf(e._tr(1 - i, "chain") * 0.6 + float(e._level_threat[1 - i]) * 0.5, 0.0, 1.0)
	# Quem viu o outro balançar não espera o relógio.
	return rate + 1.3 * float(e.s[1 - i].rock) * e._killer(i)


func advance(e: FightEngine, i: int, dt: float) -> void:
	_since += dt
	_sway += dt
	_cue = maxf(0.0, _cue - dt)
	owed = minf(owed + dt * TEMPO * _pace(e, i), 5.0)
	for name: String in _used:
		_used[name] = maxf(0.0, float(_used[name]) - dt * 0.05)
	_grabs = maxf(0.0, _grabs - dt * 0.052)
	_crowded = _crowded + dt if e.direct_range > 1.62 else 0.0
	match phase:
		Phase.SAI:
			if _since > _rest:
				phase = Phase.MEDE
				_since = 0.0
		Phase.ENTRA:
			# Perseguiu e não alcançou: volta a medir em vez de socar o vazio. No meio da série a
			# paciência é curta: se o alvo saiu, a mão seguinte não espera por ele.
			_late = 0.0 if not e._pilot._preparing.is_empty() else _late + dt
			if step == 0 and _late > 1.9:
				drop()
			elif step > 0 and _late > 0.75:
				leave(e, i, 0.1)


## Onde o pé dele quer estar. Medindo, entra e sai meio palmo, como quem marca o compasso.
func place(e: FightEngine, i: int, goal: float) -> float:
	var body: Dictionary = e.s[i]
	if body.rock >= 0.25 or body.winded > 0.32 or body.st < 0.28:
		return goal
	if phase == Phase.ENTRA:
		return float(WORK[at])
	var stand := lerpf(float(STAND[clampi(floori(goal), 0, 2)]), float(STAND[clampi(ceili(goal), 0, 2)]), goal - floorf(goal))
	# Braço mais comprido mede de mais longe.
	stand -= 0.16 * e._edge(i, e._span_edge)
	var life := e._support(i) * smoothstep(0.2, 0.6, float(body.st))
	return clampf(stand + 0.13 * life * sin(_sway * (3.1 + 0.9 * e._tr(i, "blitz"))), 0.0, 2.0)


## Empurrão do passo de entrada: curto, com o pé de trás, e mais lento em quem já cansou.
func lunge(e: FightEngine, i: int) -> float:
	return 1.0 + (1.35 * e._support(i) * smoothstep(0.15, 0.5, float(e.s[i].st)) if phase == Phase.ENTRA else 0.0)


## Entrar nas pernas ou amarrar outra vez, logo depois de ser parado, sai cada vez mais caro. Sem isto
## o lutador de chão entrava a cada dez segundos e quem saía do clinch era agarrado de volta em três.
func may_grab(e: FightEngine, i: int) -> bool:
	return e.rng.randf() < exp(-_grabs * (1.25 - 0.35 * maxf(e._tr(i, "chain"), 0.6 * e._tr(i, "cage"))))


func grabbed() -> void:
	_grabs = minf(3.0, _grabs + 1.0)


func cue(seconds: float) -> void:
	_cue = maxf(_cue, seconds)


## Uma abertura é pesada uma vez só. Sem isso ele sortearia a mesma resposta a cada trinta avos de segundo.
func weigh(until: float) -> void:
	_weighed = until


## Quanto ele espera pelo erro do outro. Multiplica a chance de responder a uma mão que passou.
func trap() -> float:
	return float(TRAP.get(_type, 1.0))


func paid() -> bool:
	return phase == Phase.ENTRA


## Respondeu ou puniu: a mão que entrou pode trazer a outra, se sobrar fôlego e escola para isso.
func reply(e: FightEngine, i: int, kind: String) -> String:
	line.clear()
	step = 0
	phase = Phase.ENTRA
	_since = 0.0
	_late = 0.0
	at = maxi(1, e.dist)
	if AFTER.has(kind) and e.rng.randf() < 0.24 + 0.17 * float(e.plans[i].combinacoes) + 0.12 * Level.SERIES[e.level]:
		var tail: Array = AFTER[kind]
		line.assign(tail.slice(0, 2 if _want(e, i) > 2.4 else 1))
	return kind


func faked() -> void:
	if line.is_empty():
		drop()
		return
	phase = Phase.ENTRA
	_since = 0.0
	_late = 0.0


## A mão ainda não saiu e o alvo já está fora dela. Os distraídos soltam assim mesmo.
func holds_back(e: FightEngine, i: int, command: String) -> bool:
	if e.pos != "solto" or not e.STRIKES.has(Striking.family(command)) or reaches(e, i, command, 0.0):
		return false
	return e.rng.randf() < 0.30 + 0.62 * e._savvy(i)


## Chegou a hora de decidir? A série só começa paga e no alcance. Uma brecha fura a espera.
func ready(e: FightEngine, i: int) -> bool:
	var chance := float(e._pilot._counter[i])
	if step == 0 and (_cue > 0.0 or (chance > 0.0 and absf(e.t + chance - _weighed) > 0.05)):
		_cue = 0.0
		return true
	match phase:
		Phase.SAI:
			return false
		Phase.MEDE:
			if line.is_empty():
				_plan(e, i)
			if owed < _cost:
				return _crowded > 0.9
			phase = Phase.ENTRA
			_since = 0.0
			_late = 0.0
	return line.is_empty() or reaches(e, i, line[0]) or (LONG.has(line[0]) and reaches(e, i, LONG[line[0]]))


## O golpe chega ao alvo que se afasta? Conta o passo que os dois já estão dando, não o comando.
func reaches(e: FightEngine, i: int, kind: String, tell_time := 0.30) -> bool:
	var base := Striking.family(kind)
	if not e.STRIKES.has(base):
		return e.direct_range > 0.5
	var time := tell_time + Striking.flight(kind)
	# Quem recua costuma continuar recuando. O próprio passo encurta quando a mão sai.
	var closing := clampf(e._pilot._velocity.x, -1.3, 0.5) + 0.55 * maxf(0.0, e._pilot._chase_speed)
	return e._pilot._striking._margin(e, i, kind, e.STRIKES[base].zone) + 0.34 * closing * time > 0.015


## O próximo golpe da série, já no alcance e no alvo que a defesa deixou aberto.
func next(e: FightEngine, i: int) -> String:
	while not line.is_empty():
		var kind := _fit(e, i, _turn(e, i, line.pop_front()))
		if not kind.is_empty():
			return kind
		if step > 0:
			break
	line.clear()
	return ""


## Guarda alta mostra a costela, guarda baixa mostra o rosto, cabeça para o lado encontra o gancho.
func _turn(e: FightEngine, i: int, kind: String) -> String:
	if step == 0:
		return kind
	var seen: String = e._pilot._rival.last_seen(e.t)
	var read := e._savvy(i) * e._support(i)
	if seen.is_empty() or e.rng.randf() > 0.20 + 0.62 * read:
		return kind
	match seen:
		"guarda":
			return LOW.get(kind, kind) if line.size() > 0 or e.rng.randf() < 0.6 else kind
		"guarda_baixa":
			return HIGH.get(kind, kind)
		"esquiva":
			if kind in ["jab", "direto"] and e.direct_range > 0.7:
				var drift: float = e._pilot._step.drift[1 - i]
				if absf(drift) > 0.10:
					return "gancho" if (drift > 0.0) == ((e._stance(i) == 1) == (i == 0)) else "gancho_tras"
	return kind


## O alvo mudou de lugar: alonga, encurta ou guarda a mão. À queima-roupa a perna vira joelho.
func _fit(e: FightEngine, i: int, kind: String) -> String:
	if not e.STRIKES.has(Striking.family(kind)):
		return kind
	if kind in e.ELBOWS and not e.rules.get("elbows", true):
		kind = "gancho"
	if e.dist == 2:
		if kind.begins_with("chute") and kind != "chute_curto":
			if e.direct_range > 1.5:
				return ["joelhada_coxa", "chute_curto"][e.rng.randi_range(0, 1)] if e.STRIKES[kind].zone == "legs" else "joelhada_diagonal"
		elif CLOSE.has(kind):
			return CLOSE[kind]
	if reaches(e, i, kind):
		return kind
	var longer := String(LONG.get(kind, ""))
	return longer if not longer.is_empty() and reaches(e, i, longer) else ""


static func _class(kind: String) -> String:
	if kind in ["superman", "gancho_gazela", "cruzado_salto", "joelhada_voadora", "chute_voador"]:
		return "entra"
	var spec: Dictionary = FightEngine.STRIKES[kind]
	if spec.skill == "chutes":
		return "perna" if spec.zone == "legs" else "chute"
	if spec.skill == "clinch":
		return "perto"
	if spec.zone == "body":
		return "corpo"
	if kind.begins_with("jab"):
		return "jab"
	return "reta" if kind.begins_with("direto") else "gancho"


## Quantos golpes ele quer na próxima série.
func _want(e: FightEngine, i: int) -> float:
	var body: Dictionary = e.s[i]
	var n := 1.55 + 0.50 * float(e.plans[i].combinacoes) + 0.55 * e._tr(i, "volume") + 0.35 * e._tr(i, "blitz")
	n += 0.7 * e._late_risk[i] + 1.6 * float(e.s[1 - i].rock) * e._killer(i) + float(Level.SERIES[e.level])
	# De costas para a grade o outro não tem para onde recuar.
	n += 0.5 * smoothstep(0.55, 0.95, e._edge(i, e.space))
	return n - 1.7 * (1.0 - float(body.st)) * (1.0 - float(body.st)) - 1.2 * float(body.winded) - 2.0 * float(body.rock)


func _plan(e: FightEngine, i: int) -> void:
	var foe: Dictionary = e.s[1 - i]
	var me: Dictionary = e.s[i]
	var taste: Dictionary = TASTE.get(_type, TASTE.completo)
	var savvy := e._savvy(i)
	var rival: RefCounted = e._pilot._rival
	var zone := {"head": 1.0, "body": 1.0 + 0.9 * rival.high * savvy + 0.5 * float(foe.body) * savvy + 0.5 * (1.0 - float(foe.st)) * savvy,
		"legs": (1.0 + 1.1 * float(foe.legs) * savvy) * float(LOW_BY_ROUND[clampi(e.round_no - 1, 0, 4)]) * (1.0 - 0.6 * e._pilot._striking.checked())}
	var focus: String = ["", "head", "body", "legs"][clampi(int(e.plans[i].alvo), 0, 3)]
	if zone.has(focus):
		zone[focus] *= 1.55
	var hands := pow(clampf(e._at(i, "maos") / 68.0, 0.5, 1.4), 1.5)
	var legs := pow(clampf(e._at(i, "chutes") / 68.0, 0.4, 1.4), 1.7) * (1.0 - 0.6 * float(me.legs)) * (1.0 - 0.45 * float(e._level_threat[1 - i]))
	var inside := pow(clampf(e._at(i, "clinch") / 68.0, 0.5, 1.4), 1.4)
	var elbows := bool(e.rules.get("elbows", true))
	var want := maxf(1.0, _want(e, i))
	var here := clampi(roundi(e.direct_range), 0, 2)
	var base := clampi(e._pilot._goal, 0, 2)
	var drive := e._shot_window(i, true) * e._shot_bias(i) * float(e.TD_INTENT[e.plans[i].jogo])
	var options: Array = []
	var weights: Array = []
	for combo: Dictionary in e.prof[i].combos:
		if combo.elbows and not elbows:
			continue
		var moves: Array[String] = []
		for part: Array in combo.parts:
			moves.append(String(LOW.get(part[0], part[0])) if part[1] == "body" else String(part[0]))
		var from: Array = combo.get("d", [0, 1])
		var start := int(from[0])
		for d: Variant in from:
			if absi(int(d) - base) < absi(start - base):
				start = int(d)
		options.append({"s": moves, "at": start, "after": combo.get("after", ""), "w": 1.25 * float(combo.w)})
	options.append_array(BOOK)
	for option: Dictionary in options:
		var w := float(option.w)
		var moves: Array = option.s
		var fits := 0.0
		for kind: String in moves:
			if not elbows and kind in e.ELBOWS:
				w = 0.0
				break
			var skill := String(e.STRIKES[kind].skill)
			fits += float(taste[_class(kind)]) * float(zone[e.STRIKES[kind].zone]) * (hands if skill == "maos" else (legs if skill == "chutes" else inside))
		w *= fits / moves.size()
		var off := moves.size() - want
		w *= exp(-off * off / 2.0)
		# Parte de onde ele já está, ou de onde o plano dele quer trabalhar.
		w *= [1.0, 0.42, 0.10][absi(int(option.at) - base)] * (1.15 if int(option.at) == here else 1.0)
		if option.get("after", "") == "shot":
			w *= 0.45 + 5.0 * drive
		w /= 1.0 + 2.6 * float(_used.get("+".join(moves), 0.0))
		weights.append(w)
	var chosen: Dictionary = options[maxi(0, RngUtil.weighted_index(e.rng, weights))]
	line.assign(chosen.s)
	at = clampi(int(chosen.at), 0, 2)
	step = 0
	_name = "+".join(line)
	_used[_name] = float(_used.get(_name, 0.0)) + 1.0
	match String(chosen.get("after", "")):
		"shot":
			if e.rng.randf() < minf(0.85, 0.10 + 4.2 * drive):
				line.append("queda")
		"clinch":
			if e.rng.randf() < 0.14 + 0.36 * maxf(e._tr(i, "plum"), maxf(e._tr(i, "cage"), e._tr(i, "throws"))):
				line.append("clinch")
	_cost = line.size() * ENTRY * e.rng.randf_range(0.72, 1.30)


## Saiu um golpe. Devolve quanto falta para a mão seguinte poder partir.
func threw(e: FightEngine, i: int, kind: String, landed: bool, duration: float) -> float:
	step += 1
	_late = 0.0
	owed = maxf(-1.5, owed - 1.0)
	if phase != Phase.ENTRA:
		phase = Phase.ENTRA
		_since = 0.0
	if not line.is_empty() and not _stops(e, i, kind, landed):
		var tired := 1.0 + 0.8 * float(e.s[i].effort) + 0.6 * (1.0 - float(e.s[i].st))
		var foot := 0.56 if e.STRIKES[kind].skill == "chutes" else 0.30
		return clampf(duration * foot, 0.06, 0.40) * tired * float(Level.LINK[e.level])
	leave(e, i, duration)
	return duration


func _stops(e: FightEngine, i: int, kind: String, landed: bool) -> bool:
	var body: Dictionary = e.s[i]
	if body.st < 0.16 or body.rock > 0.30:
		return true
	if landed or e._last_defense in ["block", "cover"]:
		return false
	# Passou no vazio: quem pensa não insiste na mesma entrada.
	return e.rng.randf() < 0.22 + 0.34 * e._savvy(i)


func leave(e: FightEngine, i: int, duration: float) -> void:
	line.clear()
	step = 0
	phase = Phase.SAI
	_since = 0.0
	_rest = duration + e.rng.randf_range(0.35, 0.95)
	e._pilot._rival.recover(e, i, 0.8, duration)


## Levou uma mão no meio da série. Golpe limpo para a entrada, raspão não.
func struck(e: FightEngine, i: int, weight: float) -> void:
	if phase == Phase.ENTRA and weight > 0.30 + 0.24 * e._tr(i, "tough") + 0.16 * float(e.pers[i].get("composure", 0.5)):
		leave(e, i, 0.25)


## Aviso do golpe seguinte: a série já está na cara, o corpo não arma tudo de novo. Quem tem leitura
## às vezes segura a mão meio tempo para pegar a defesa que saiu cedo.
func tell(e: FightEngine, i: int, kind: String) -> float:
	var wind := 0.24 if e.STRIKES[kind].skill == "chutes" else (0.13 if kind.begins_with("jab") or kind.begins_with("direto") else 0.16)
	wind *= clampf(1.16 - e._at(i, "velocidade") * 0.0023, 0.88, 1.19) * (1.0 + 0.5 * float(e.s[i].effort)) * float(Level.LINK[e.level])
	if e.rng.randf() < 0.05 + 0.15 * e._savvy(i) * minf(1.0, float(Level.READ[e.level])):
		wind += e.rng.randf_range(0.14, 0.30)
	return maxf(wind, 0.10)


## Colado contra a vontade: abre espaço com as mãos ou amarra, conforme a escola.
func crowded(e: FightEngine, i: int, roll: float) -> String:
	if _crowded < 0.7 or e.direct_range < 1.5 or int(e.plans[i].distancia) == 2 or float(e.s[i].st) < 0.18:
		return ""
	if roll > 0.34 + 0.30 * e._savvy(i):
		return ""
	_crowded = 0.0
	return "clinch" if e.rng.randf() < 0.30 * maxf(e._tr(i, "plum"), e._tr(i, "cage")) + 0.25 * float(e.s[i].winded) else "empurrar"
