extends RefCounted
## O ritmo do rival em pé na luta jogada: mede de fora, entra com uma série inteira, sai num ângulo e
## espera a próxima brecha. Antes ele soltava um golpe, parava quatro segundos e soltava outro, chutava
## a mesma perna o round todo e socava o vazio quando o jogador recuava.
## Quem ele é vem de `Conduta`: volume, quedas, perna, corpo, clinch, o que muda com o placar a favor e
## contra, a fome de quem viu o outro balançar e o que faz quando é ele quem balança. O atleta real sai
## dos números dele no UFC. As séries são as da escola dele e as que toda academia ensina.
## Nada aqui lê o direcional, os botões ou o comando na fila: só o que já aconteceu e o passo à vista.
const Striking := preload("res://scripts/systems/direct_striking.gd")
const Level := preload("res://scripts/systems/fight_level.gd")

enum Phase { MEDE, ENTRA, SAI }

## Golpes por segundo de um atleta médio. No UFC são 8,3 por minuto contando clinch e chão. Jogando é o
## dobro disso, para todos na mesma proporção: dez segundos sem nada é ver o outro parado.
const TEMPO := 0.30
## Médias do UFC (2014 a 2026) que dão a medida de cada hábito.
const MEAN := {"volume": 8.3, "perna": 0.10, "corpo": 0.14, "clinch": 0.08, "chao": 0.08, "fin": 0.42, "controle": 0.20}
## Quedas e agarrões tentados contra os da vida real, pelo mesmo motivo.
const SHOTS := 1.6
## Agarrões em 15 minutos de quem passa no clinch o tempo médio.
const TIES := 4.2
## Fração do golpe que precisa estar paga para a série começar. O resto ele deve e descansa depois.
const ENTRY := 0.72
## Onde ele espera e onde trabalha, na régua da distância (negativo é fora do alcance, 2 é colado).
const STAND := [-1.20, -0.60, 0.30]
const WORK := [-0.15, 0.95, 1.72]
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
## Entrada nas pernas e agarrão, quase sempre atrás das mãos: a seco o outro já está esperando.
const ENTRIES := {
	"queda": [[["queda"], 0.8], [["jab", "queda"], 1.2], [["jab_passo", "queda"], 0.9], [["direto", "queda"], 0.9], [["jab", "direto", "queda"], 1.2],
		[["overhand", "queda"], 0.5], [["finta", "queda"], 0.7]],
	"clinch": [[["clinch"], 0.6], [["jab", "clinch"], 1.0], [["jab", "direto", "clinch"], 1.2], [["direto", "clinch"], 0.8], [["gancho", "clinch"], 0.7]],
}
## O gosto de cada tipo nas mãos e nas pernas. Quanto vai na coxa e no corpo sai dos números de cada um.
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
## A mão ou o pé que espera quem entra sem nada na frente.
const MEET := [["jab", "jab", 1.0], ["direto", "reta", 0.7], ["chute_frontal", "chute", 0.9], ["jab_recuo", "jab", 0.6], ["chute_baixo", "perna", 0.5], ["gancho", "gancho", 0.45],
	["uppercut", "gancho", 0.25], ["joelhada_longa", "perto", 0.25]]

var phase := Phase.MEDE
var line: Array[String] = []
var step := 0
var at := 1
## Golpes que o ritmo dele já pagou.
var owed := 1.3
## O que ele balançado escolheu fazer: "amarrar", "trocar" ou "recuar". Vazio quando está inteiro.
var nerve := ""
var conduct := {}
var _cost := 1.0
var _since := 0.0
var _late := 0.0
var _rest := 0.0
var _type := "completo"
## Gosto, séries e distância da luta em curso. No ringue são os do boxe (`boxing_rules.gd`).
var _taste: Dictionary = TASTE.completo
var _book: Array = BOOK
var _meet: Array = MEET
var _stand: Array = STAND
var _used := {}
var _name := ""
var _beat := 0.0
var _crowded := 0.0
## Uma brecha vista agora: a mão que voltou pelo vazio ou a terceira entrada igual.
var _cue := 0.0
var _weighed := -1.0
## Entradas que o hábito dele já pagou e a partir de quanto a próxima sai.
var _due := {"queda": 0.0, "clinch": 0.0}
var _when := {"queda": 1.0, "clinch": 1.0}
## Golpes soltos em pé, para a perna e o corpo saírem na proporção dele.
var _count := {"n": 0, "legs": 0, "body": 0}
## Passo falso: arma a entrada e volta, para ver a resposta.
var _false := 0.0
var _next_false := 3.0
## Para que lado ele gira enquanto mede, e até quando.
var _lap := 0.0
var _lap_left := 0.0
var _inside := false
var _met := false
var _timed := false
var _turned := 0.0


func begin(e: FightEngine, i: int) -> void:
	_type = Archetype.of(e.f[i])
	conduct = Conduta.luta(e.f[i], e.prof[i])
	_taste = TASTE.get(_type, TASTE.completo)
	_book = BOOK
	_meet = MEET
	_stand = STAND
	if e.boxe != null:
		conduct = e.boxe.conduct(i, conduct)
		_taste = e.Boxe.TASTE[e.boxe.style[i]]
		_book = e.Boxe.BOOK
		_meet = e.Boxe.MEET
		_stand = e.Boxe.STAND
	phase = Phase.MEDE
	nerve = ""
	_since = 0.0
	owed = 1.3
	_used.clear()
	_count = {"n": 0, "legs": 0, "body": 0}
	for what: String in _due:
		_due[what] = e.rng.randf_range(0.0, 0.7)
		_when[what] = e.rng.randf_range(0.6, 1.4)
	if e.boxe != null:
		_due["queda"] = -9.0
	_beat = e.rng.randf_range(0.0, 9.0)
	_next_false = e.rng.randf_range(2.0, 5.0)
	_lap_left = 0.0
	_turned = e.rng.randf_range(6.0, 14.0)
	drop()


## Larga a série. Mudar de posição, levar um golpe limpo ou perder o alcance encerra o que estava armado.
func drop() -> void:
	line.clear()
	step = 0
	_name = ""
	if phase == Phase.ENTRA:
		phase = Phase.MEDE
		_since = 0.0


## Quanto ele faz mais ou menos de alguma coisa que a média do UFC.
func habit(what: String, curve := 0.7) -> float:
	return clampf(pow(float(conduct[what]) / float(MEAN[what]), curve), 0.3, 2.6)


## O placar que o córner leu: com um round de vantagem e com um de desvantagem ele luta diferente.
func _board(e: FightEngine, i: int, what: String) -> float:
	var behind := int(e.corner_balance[i])
	if e.round_no < 2 or behind == 0:
		return 1.0
	return float((conduct.atras if behind > 0 else conduct.na_frente)[what])


func _pace(e: FightEngine, i: int) -> float:
	var me: Dictionary = e.s[i]
	var rate := habit("volume", 0.8) * float(Level.PACE[e.level]) * _board(e, i, "volume")
	rate *= float(conduct.inicio) if e.round_no == 1 else (float(conduct.fim) if e.round_no > 2 else 1.0)
	rate *= lerpf(1.0, float(e.RATE_RITMO[int(e.plans[i].ritmo)]) / 0.85, 0.5) * lerpf(1.0, e._urgency(i), 0.7)
	if e.spar != null:
		rate *= e.spar.pace()
	# O corpo que já pagou caro solta menos, e quem balançou respira antes.
	rate *= (0.62 + 0.38 * float(me.st)) * (1.0 - 0.45 * float(me.rock)) * (1.0 - 0.20 * float(me.effort)) * (1.0 - 0.18 * float(me.winded) - 0.06 * float(me.sting))
	# A ameaça de queda é o que esfria a mão de quem troca.
	rate *= 1.0 - 0.34 * clampf(e._tr(1 - i, "chain") * 0.6 + float(e._level_threat[1 - i]) * 0.5, 0.0, 1.0)
	if e.ducking():
		rate *= 1.0 - 0.42 * float(e._pilot._heads.wary[i])
	rate *= e.mind(i).pace(e, i)
	# Quem viu o outro balançar não espera o relógio. Uns partem para fechar, outros conferem antes.
	return rate + 2.6 * float(e.s[1 - i].rock) * float(conduct.faro)


## Entradas por segundo: o que ele tenta na vida real, o plano da noite, o placar e o cansaço.
func _want_hold(e: FightEngine, i: int, what: String) -> float:
	if e.boxe != null:
		return e.boxe.want_hold(e, i) if what == "clinch" else 0.0
	if e.spar != null and e.spar.hold_rate(what) >= 0.0:
		return e.spar.hold_rate(what)
	var me: Dictionary = e.s[i]
	var rate: float
	if what == "queda":
		rate = float(conduct.quedas) * SHOTS * [0.45, 1.0, 1.15][clampi(int(e.plans[i].jogo), 0, 2)] * _board(e, i, "quedas")
		rate *= 0.90 if e.round_no == 1 else 1.10
	else:
		rate = TIES * habit("clinch", 0.9) * SHOTS * [0.6, 1.0, 1.2][clampi(int(e.plans[i].jogo), 0, 2)]
	return rate / 900.0 * smoothstep(0.12, 0.40, float(me.st)) * e.mind(i).shoot(e, i)


func advance(e: FightEngine, i: int, dt: float) -> void:
	_since += dt
	_beat += dt
	_cue = maxf(0.0, _cue - dt)
	_false = maxf(0.0, _false - dt)
	owed = minf(owed + dt * TEMPO * _pace(e, i), 5.0)
	for name: String in _used:
		_used[name] = maxf(0.0, float(_used[name]) - dt * 0.05)
	for what: String in _due:
		_due[what] = minf(float(_due[what]) + dt * _want_hold(e, i, what), 1.6)
	_crowded = _crowded + dt if e.direct_range > 1.62 else 0.0
	_lap_left -= dt
	_turned -= dt
	_shaken(e, i)
	e.mind(i).advance(e, i, dt)
	_approach(e, i)
	_time(e, i)
	match phase:
		Phase.MEDE:
			if _since > _next_false and owed < _cost and e._pilot._preparing.is_empty():
				_false = 0.40
				_next_false = _since + e.rng.randf_range(3.0, 7.5)
		Phase.SAI:
			if _since > _rest:
				phase = Phase.MEDE
				_since = 0.0
				_next_false = e.rng.randf_range(1.2, 5.5)
		Phase.ENTRA:
			# Perseguiu e não alcançou: volta a medir em vez de socar o vazio. No meio da série a
			# paciência é curta: se o alvo saiu, a mão seguinte não espera por ele.
			_late = 0.0 if not e._pilot._preparing.is_empty() else _late + dt
			if step == 0 and _late > 1.9 + 0.5 * float(conduct.pressao):
				drop()
			elif step > 0 and _late > 0.75:
				leave(e, i, 0.1)


## Balançou: amarra, troca ou recua, e fica com a escolha até firmar as pernas. Cada um tem o seu jeito.
func _shaken(e: FightEngine, i: int) -> void:
	var hurt := maxf(float(e.s[i].rock), 0.66 * float(e.s[i].shock))
	if hurt < 0.09:
		nerve = ""
	elif hurt > 0.21 and nerve.is_empty():
		nerve = RngUtil.weighted_key(e.rng, conduct.aperto)
		if nerve != "trocar":
			drop()


## Alguém atravessou a zona de fora andando, sem nada na frente. É a hora de quem espera: a mão ou o pé
## sai no caminho. Um por entrada, e quem entra atrás de uma finta ou num ângulo não paga esse preço.
func _approach(e: FightEngine, i: int) -> void:
	var near := reaches(e, i, "jab_passo", 0.20)
	if near and not _inside and phase == Phase.MEDE and nerve.is_empty() and float(e.s[i].st) > 0.25:
		if e._pilot._velocity.x * e._pilot._step.gait(e.direct_range) > 0.7 and e._pilot._feinted_at < e.t - 0.8:
			if e.rng.randf() < 0.10 + (0.20 + 0.42 * float(conduct.contra)) * e._savvy(i) * e._support(i):
				_cue = 0.35
				_met = true
	_inside = near


## O outro entra sempre no mesmo compasso: a resposta sai um instante antes da mão dele.
func _time(e: FightEngine, i: int) -> void:
	var now: bool = phase == Phase.MEDE and nerve.is_empty() and float(e.s[i].st) > 0.25 and e.mind(i).due(e)
	if now and not _timed and e.rng.randf() < 0.15 + 0.50 * e._savvy(i) * e._support(i) * e.mind(i).patience(e, i):
		_cue = 0.35
		_met = true
	_timed = now


## Onde o pé dele quer estar. Medindo, entra e sai, como quem marca o compasso do lado de fora.
func place(e: FightEngine, i: int, goal: float) -> float:
	var body: Dictionary = e.s[i]
	if e.spar != null and e.spar.still():
		return e.direct_range
	match nerve:
		"amarrar": return 1.9
		"trocar": return float(WORK[1])
		"recuar": return -1.7
	if phase == Phase.ENTRA:
		if e.ducking():
			return minf(2.0, float(WORK[at]) + e._pilot._heads.lure(e, i) / (e._pilot._step.metres(0.0) - e._pilot._step.metres(1.0)))
		return float(WORK[at])
	if int(e.plans[i].jogo) == 2 and int(e.plans[i].distancia) < 2:
		# Quem vai às pernas também mede de fora: a entrada precisa de um passo para ganhar força.
		goal = minf(goal, 1.0)
	var stand := lerpf(float(_stand[clampi(floori(goal), 0, 2)]), float(_stand[clampi(ceili(goal), 0, 2)]), goal - floorf(goal))
	if body.rock >= 0.25 or body.winded > 0.32 or body.st < 0.28:
		return stand - 0.25 if goal < 1.0 else goal
	# Braço mais comprido mede de mais longe. Quem anda para a frente come a zona de fora do outro.
	stand += 0.40 * float(conduct.pressao) - 0.16 * e._edge(i, e._span_edge)
	# De costas para a grade o outro não tem para onde ir: fecha a saída. Balançado, mais ainda.
	stand += 0.45 * smoothstep(0.55, 0.95, e._edge(i, e.space)) + e.mind(i).stand(e, i)
	stand = lerpf(stand, float(WORK[1]), smoothstep(0.18, 0.45, float(e.s[1 - i].rock)) * float(conduct.faro))
	if phase == Phase.SAI:
		return clampf(stand - 0.30, -3.0, 2.0)
	var life := e._support(i) * smoothstep(0.2, 0.6, float(body.st)) * lerpf(0.75, 1.2, e._tr(i, "blitz"))
	var sway := 0.46 * sin(_beat * 0.86) + 0.27 * sin(_beat * 2.17 + 1.3)
	return clampf(stand + life * sway + 0.85 * smoothstep(0.0, 0.12, _false), -3.0, 2.0)


## Empurrão do passo de entrada: curto, com o pé de trás, e mais lento em quem já cansou. O passo falso
## sai igual: só dá para saber qual é qual vendo o que vem depois.
func lunge(e: FightEngine, i: int) -> float:
	if phase != Phase.ENTRA and _false <= 0.0:
		return 1.0
	return 1.0 + 1.35 * e._support(i) * smoothstep(0.15, 0.5, float(e.s[i].st))


## Quanto do espaço ele devolve quando o outro avança. Em luta real de 5 a 30%: segura a base, bate no
## caminho ou sai de lado. Recuar reto é de quem acabou a série ou balançou.
func yields(e: FightEngine, _i: int, advancing: float) -> float:
	if e.spar != null and e.spar.still():
		return 0.0
	if phase == Phase.SAI or nerve == "recuar":
		return 1.0
	var holds := lerpf(0.66, lerpf(0.32, 0.10, 0.5 + 0.5 * float(conduct.pressao)), smoothstep(0.12, 0.55, advancing))
	# Peito com peito ninguém fica plantado: é empurrado ou se ajeita.
	return lerpf(holds, 0.75, smoothstep(1.3, 2.0, e.direct_range))


## Medindo, mais da metade do passo de uma luta é para o lado. Gira, para, muda de mão, e foge mais da
## mão pesada do outro do que da leve.
func circle(e: FightEngine, i: int) -> float:
	if phase == Phase.ENTRA or not nerve.is_empty() or e.spar != null and e.spar.still():
		return 0.0
	if _lap_left <= 0.0:
		_lap_left = e.rng.randf_range(1.1, 4.2)
		if e.rng.randf() < 0.34:
			_lap = 0.0
		else:
			var away := 1.0 if (e._stance(1 - i) == 1) == (i == 0) else -1.0
			_lap = (away if e.rng.randf() < 0.64 else -away) * e.rng.randf_range(0.22, 0.40) * (0.75 + 0.55 * clampf(e._at(i, "movimentacao") / 90.0, 0.3, 1.0))
	if absf(e.lane) > 0.72 and signf(_lap) == signf(e.lane):
		_lap = -_lap
	return _lap * smoothstep(0.14, 0.42, float(e.s[i].st))


## Entrar nas pernas ou amarrar além do que é dele, ou logo depois de ser parado, quase nunca acontece.
## Sem isto o lutador de chão entrava a cada dez segundos e quem saía do clinch era agarrado de volta.
func may_grab(e: FightEngine, i: int, what: String) -> bool:
	if line.is_empty() and step > 0 and _name.ends_with(what):
		return true
	return nerve == "amarrar" or e.rng.randf() < smoothstep(0.0, 0.9, float(_due[what]))


func grabbed(e: FightEngine, what: String) -> void:
	_due[what] = maxf(-0.6, float(_due[what]) - 1.0)
	_when[what] = e.rng.randf_range(0.6, 1.4)


## Foi parado na entrada. Quem encadeia troca de perna ou sobe para o tronco sem soltar; os outros saem.
func refused(e: FightEngine, i: int, what: String) -> bool:
	var body: Dictionary = e.s[i]
	var chance := float(conduct.insiste) * (0.20 + 0.40 * e._tr(i, "chain")) * smoothstep(0.2, 0.55, float(body.st)) * (1.0 - float(body.rock))
	if e.direct_range < 0.5 or _again or e.rng.randf() >= chance:
		_again = false
		return false
	_again = true
	line.assign(["clinch" if what == "queda" and e.direct_range > 1.2 and e.rng.randf() < 0.35 + 0.3 * e._tr(i, "throws") else "queda"])
	_name = line[0]
	phase = Phase.ENTRA
	step = 1
	_since = 0.0
	_late = 0.0
	return true


var _again := false


func cue(seconds: float) -> void:
	_cue = maxf(_cue, seconds)


## Uma abertura é pesada uma vez só. Sem isso ele sortearia a mesma resposta a cada trinta avos de segundo.
func weigh(until: float) -> void:
	_weighed = until


## Quanto ele espera pelo erro do outro. Multiplica a chance de responder a uma mão que passou.
func trap(baited := false) -> float:
	return 0.80 + 0.75 * float(conduct.contra) + (0.9 if baited else 0.0)


func paid() -> bool:
	return phase == Phase.ENTRA


## O golpe que espera quem vem andando. Vazio quando não era essa a brecha.
func meets(e: FightEngine, i: int) -> String:
	if not _met:
		return ""
	_met = false
	var mind := e.mind(i)
	var options: Array = _meet + mind.extra_meets(e, i)
	var weights: Array = []
	for option: Array in options:
		var kind := String(option[0])
		var fits: bool = reaches(e, i, kind) and (e.boxe == null or e.boxe.hand(kind))
		weights.append(float(option[2]) * float(_taste[option[1]]) * mind.meets(e, i, kind) if fits else 0.0)
	var pick := RngUtil.weighted_index(e.rng, weights)
	return String(options[pick][0]) if pick >= 0 and float(weights[pick]) > 0.0 else ""


## Respondeu ou puniu: a mão que entrou pode trazer a outra, se sobrar fôlego e escola para isso.
## Se o alvo está fora do alcance, primeiro o pé: a resposta vira uma entrada.
func reply(e: FightEngine, i: int, kind: String) -> String:
	line.clear()
	step = 0
	if e.STRIKES.has(Striking.family(kind)) and not reaches(e, i, kind):
		var longer := String(LONG.get(kind, ""))
		if longer.is_empty() or not reaches(e, i, longer):
			if e.direct_range < -0.9:
				return ""
			line.assign([kind])
			_cost = 0.0
			phase = Phase.ENTRA
			at = 0 if e.POOL[0].has(Striking.family(kind)) else 1
			_since = 0.0
			_late = 0.0
			return ""
		kind = longer
	if e.STRIKES.has(kind) and e.dist < 2 and _class(kind) in ["jab", "reta"] and _owes_leg(e, i):
		# Por baixo da mão que passou: a perna da frente do outro está plantada.
		var low := "chute_panturrilha" if e.rng.randf() < 0.4 else "chute_baixo"
		if reaches(e, i, low):
			kind = low
	phase = Phase.ENTRA
	_since = 0.0
	_late = 0.0
	at = maxi(1, e.dist)
	if AFTER.has(kind) and e.rng.randf() < 0.24 + 0.17 * float(e.plans[i].combinacoes) + 0.12 * Level.SERIES[e.level]:
		var tail: Array = AFTER[kind]
		line.assign(tail.slice(0, 2 if _want(e, i) > 2.4 else 1))
		if _class(kind) != "perna" and _owes_leg(e, i):
			# Mão, mão e perna: a saída mais comum de uma série no MMA.
			line.append("chute_baixo")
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
	if not nerve.is_empty():
		return e.direct_range > 0.5 or nerve == "recuar" and e.direct_range > -0.5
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
			# Quem ficou parado no alcance dele não espera a vez.
			if owed < _cost * (0.66 if e.direct_range > 0.35 else 1.0):
				return _crowded > 0.9
			phase = Phase.ENTRA
			_since = 0.0
			_late = 0.0
	return line.is_empty() or reaches(e, i, line[0]) or (LONG.has(line[0]) and reaches(e, i, LONG[line[0]]))


## O golpe chega ao alvo que se afasta? Conta o passo que os dois já estão dando, não o comando.
func reaches(e: FightEngine, i: int, kind: String, tell_time := 0.30) -> bool:
	var base := Striking.family(kind)
	if not e.STRIKES.has(base):
		return e.direct_range > (-0.5 if kind == "finta" else 0.5)
	var time := tell_time + Striking.flight(kind)
	if e.ducking():
		time = maxf(time, Striking.voyage(e, i, kind))
	# Quem recua costuma continuar recuando. O próprio passo encurta quando a mão sai.
	var closing := (clampf(e._pilot._velocity.x, -1.3, 0.5) + 0.55 * maxf(0.0, e._pilot._chase_speed)) * e._pilot._step.gait(e.direct_range)
	var room := e._pilot._striking._margin(e, i, kind, e.STRIKES[base].zone)
	if e.ducking() and e.STRIKES[base].zone == "head":
		room -= e._pilot._heads.lure(e, i)
	return room + 0.34 * clampf(closing, -2.2, 1.1) * time > 0.015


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
	if e.ducking():
		var found := e._pilot._heads.retarget(e, i, kind)
		if found != kind:
			return found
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
	var n := 1.50 + 0.45 * float(e.plans[i].combinacoes) + 0.55 * (habit("volume", 1.0) - 1.0) + 0.35 * e._tr(i, "blitz") + 0.30 * e._tr(i, "volume")
	n += 0.7 * e._late_risk[i] + 2.4 * float(e.s[1 - i].rock) * float(conduct.faro) + float(Level.SERIES[e.level]) + e.mind(i).series(e, i)
	if e.ducking():
		n -= 0.9 * float(e._pilot._heads.wary[i])
	# De costas para a grade o outro não tem para onde recuar.
	n += 0.5 * smoothstep(0.55, 0.95, e._edge(i, e.space))
	return n - 1.7 * (1.0 - float(body.st)) * (1.0 - float(body.st)) - 1.2 * float(body.winded) - 2.0 * float(body.rock)


## Quem já foi mais vezes naquele alvo do que costuma muda de andar. Quem ainda não foi, vai.
func _share(zone: String, target: float) -> float:
	return clampf(pow(2.2, target * float(_count.n + 4) - float(_count[zone])), 0.15, 5.0)


## A perna está atrasada na conta dele? Quase toda resposta sai com a mão, e sem isto o chute sumia da luta de quem é atacado.
func _owes_leg(e: FightEngine, i: int) -> bool:
	if e.boxe != null or e.spar != null or float(e.s[i].legs) > 0.6 or e.plans[i].alvo in [1, 2]:
		return false
	var want := float(conduct.perna) * float(LOW_BY_ROUND[clampi(e.round_no - 1, 0, 4)]) * (1.0 - 0.6 * e._pilot._striking.checked())
	want *= 1.0 - 0.7 * e.mind(i).dives(e)
	return want * float(_count.n + 2) - float(_count.legs) > 0.8 and e.rng.randf() < 0.5


## A próxima entrada é nas pernas ou no corpo do outro? Só quando o hábito dele já pagou.
func _plan_hold(e: FightEngine, i: int) -> bool:
	for what: String in ["queda", "clinch"]:
		var due := float(_due[what])
		if what == "queda":
			# Foi parado e leu o quadril do outro: espera mais. Com o outro fora da base, antecipa.
			due += 0.35 * float(e._unstable[1 - i]) - 0.5 * e._pilot.shot_read(e, i, true)
		if due < float(_when[what]):
			continue
		var options: Array = ENTRIES[what]
		var weights: Array = []
		for option: Array in options:
			weights.append(float(option[1]) * (0.35 if (option[0] as Array).size() == 1 and e._savvy(i) > 0.55 else 1.0))
		line.assign(options[maxi(0, RngUtil.weighted_index(e.rng, weights))][0])
		at = 1
		step = 0
		_name = "+".join(line)
		_cost = (line.size() - 1) * ENTRY
		return true
	return false


func _plan(e: FightEngine, i: int) -> void:
	if _plan_hold(e, i):
		return
	var mind := e.mind(i)
	var own := mind.line(e, i)
	if not own.is_empty():
		line.assign(own.s)
		at = int(own.at)
		step = 0
		_name = "+".join(line)
		_cost = maxi(1, line.size() - int(line.back() in ["queda", "clinch"])) * ENTRY * e.rng.randf_range(0.72, 1.20)
		return
	var foe: Dictionary = e.s[1 - i]
	var me: Dictionary = e.s[i]
	var savvy := e._savvy(i)
	var rival: RefCounted = e._pilot._rival
	var low := float(conduct.perna) * float(LOW_BY_ROUND[clampi(e.round_no - 1, 0, 4)])
	var zone := {"head": 1.0, "body": _share("body", float(conduct.corpo)) * (1.0 + 0.9 * rival.high * savvy + 0.5 * float(foe.body) * savvy + 0.5 * (1.0 - float(foe.st)) * savvy),
		"legs": _share("legs", low) * (1.0 + 1.1 * float(foe.legs) * savvy) * (1.0 - 0.6 * e._pilot._striking.checked())}
	if e.ducking():
		# Cabeça que não para se pega pelo tronco, que não tem para onde ir.
		zone.body *= 1.0 + 0.9 * float(e._pilot._heads.restless[1 - i]) * savvy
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
	var hunts := float(_due.queda) > 0.25
	var holds := float(_due.clinch) > 0.25
	# O corte que sangra e o olho que não vê puxam a mão daquele lado.
	var lure := e.hurt.lures(1 - i) if e.hurt != null else Vector2.ZERO
	var options: Array = []
	var weights: Array = []
	for combo: Dictionary in e.prof[i].combos:
		if combo.elbows and not elbows:
			continue
		var moves: Array[String] = []
		for part: Array in combo.parts:
			moves.append(String(LOW.get(part[0], part[0])) if part[1] == "body" else String(part[0]))
		if e.boxe != null and not moves.all(e.boxe.hand):
			continue
		var from: Array = combo.get("d", [0, 1])
		var start := int(from[0])
		for d: Variant in from:
			if absi(int(d) - base) < absi(start - base):
				start = int(d)
		options.append({"s": moves, "at": start, "after": combo.get("after", ""), "w": 1.25 * float(combo.w)})
	options.append_array(_book)
	for option: Dictionary in options:
		var w := float(option.w)
		var moves: Array = option.s
		var fits := 0.0
		for kind: String in moves:
			if not elbows and kind in e.ELBOWS or e.spar != null and not e.spar.allows(kind):
				w = 0.0
				break
			var skill := String(e.STRIKES[kind].skill)
			var fit := mind.taste(e, i, kind) * float(_taste[_class(kind)]) * float(zone[e.STRIKES[kind].zone]) * (hands if skill == "maos" else (legs if skill == "chutes" else inside))
			if lure != Vector2.ZERO and e.STRIKES[kind].zone == "head":
				fit *= e.hurt.pull(e, i, kind, lure)
			if e.spar != null:
				fit *= e.spar.taste(kind)
			fits += fit
		w *= fits / moves.size()
		var off := moves.size() - want
		w *= exp(-off * off / 2.0)
		# Parte de onde ele já está, ou de onde o plano dele quer trabalhar.
		w *= [1.0, 0.42, 0.10][absi(int(option.at) - base)] * (1.15 if int(option.at) == here else 1.0)
		if option.get("after", "") == "shot":
			w *= 1.6 if hunts else 0.5
		w /= 1.0 + 2.6 * float(_used.get("+".join(moves), 0.0))
		weights.append(w)
	var chosen: Dictionary = options[maxi(0, RngUtil.weighted_index(e.rng, weights))]
	if e.spar != null and not (chosen.s as Array).all(e.spar.allows):
		# Nada do repertório dele cabe neste treino: trabalha a mão da frente, uma ou duas vezes.
		chosen = {"s": ["jab", "jab"] if e.rng.randf() < 0.4 else ["jab"], "at": 0}
	line.assign(chosen.s)
	at = clampi(int(chosen.at), 0, 2)
	step = 0
	_name = "+".join(line)
	_used[_name] = float(_used.get(_name, 0.0)) + 1.0
	_cost = line.size() * ENTRY * e.rng.randf_range(0.72, 1.30)
	match String(chosen.get("after", "")):
		"shot":
			if hunts:
				line.append("queda")
				_name += "+queda"
		"clinch":
			if holds:
				line.append("clinch")
				_name += "+clinch"


## Saiu um golpe. Devolve quanto falta para a mão seguinte poder partir.
func threw(e: FightEngine, i: int, kind: String, landed: bool, duration: float) -> float:
	step += 1
	_late = 0.0
	owed = maxf(-1.5, owed - 1.0)
	_count.n += 1
	var zone := String(e.STRIKES[kind].zone)
	if _count.has(zone):
		_count[zone] += 1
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


## Balançado, com o outro na cara: abraça, devolve ou empurra com a mão da frente enquanto sai.
func survive(e: FightEngine, i: int) -> String:
	match nerve:
		"amarrar" when e.boxe != null:
			return "clinch" if e.dist > 0 else ("jab" if e.rng.randf() < 0.5 and reaches(e, i, "jab") else "")
		"amarrar":
			if e.dist == 2 or (e.dist == 1 and (e._edge(i, e.space) < -0.59 or e._tr(i, "chain") < 0.4)):
				return "clinch"
			return "queda" if e.dist > 0 else ""
		"trocar":
			if line.is_empty() and step == 0:
				line.assign([["gancho", "gancho_tras"], ["direto", "gancho"], ["overhand", "gancho"], ["uppercut", "gancho", "direto"]][e.rng.randi_range(0, 3)])
				phase = Phase.ENTRA
				at = 1
			return next(e, i)
	return ("jab" if e.rng.randf() < 0.7 else "chute_frontal") if float(e.s[i].st) > 0.26 and e.rng.randf() < 0.35 and reaches(e, i, "jab") else ""


## Troca de base no meio da medição. Só quem luta dos dois lados.
func switches(e: FightEngine, _i: int) -> bool:
	if conduct.get("base", "") != "troca" or _turned > 0.0 or phase != Phase.MEDE or not nerve.is_empty() or not e._pilot._preparing.is_empty():
		return false
	_turned = e.rng.randf_range(7.0, 18.0)
	return true


## Colado contra a vontade: abre espaço com as mãos ou amarra, conforme a escola.
func crowded(e: FightEngine, i: int, roll: float) -> String:
	if _crowded < 0.7 or e.direct_range < 1.5 or int(e.plans[i].distancia) == 2 or float(e.s[i].st) < 0.18:
		return ""
	if roll > 0.34 + 0.30 * e._savvy(i):
		return ""
	_crowded = 0.0
	return "clinch" if e.rng.randf() < 0.30 * maxf(e._tr(i, "plum"), e._tr(i, "cage")) + 0.25 * float(e.s[i].winded) else "empurrar"


## Por baixo cada um tem a sua saída: uns só querem ficar em pé, outros raspam.
func beneath(e: FightEngine, i: int, near_wall: bool) -> String:
	var up := (0.30 + 1.10 * float(conduct.levanta)) * (1.35 if int(e.plans[i].por_baixo) == 0 else 1.0) * (1.30 if near_wall else 1.0)
	var sweep := 0.18 + 1.70 * float(conduct.raspa)
	return "levantar" if e.rng.randf() * (up + sweep) < up else "raspar"
