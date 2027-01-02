extends RefCounted
## A cabeça do rival na luta jogada. Guarda a luta inteira, de um round para o outro e depois de cada clinch ou queda:
## o que quem joga faz quando é atacado, por onde ele começa, o que vem depois e em que compasso. Guarda também o que
## deu certo e o que custou caro para ele mesmo. Daí sai um projeto de alguns segundos (explorar um vício, armar uma
## isca, roubar o fim do round) que muda a escolha das séries, a distância, o ritmo e o trabalho no chão.
## Só entra aqui o que já aconteceu e qualquer um veria da grade. Nunca o direcional, os botões ou o comando na fila.
## Quem lê melhor é quem tem mais leitura na ficha (`_savvy`), e o nível do rival multiplica isso. Ninguém bate mais forte.
const Striking := preload("res://scripts/systems/direct_striking.gd")

## Memória curta: uma pista perde metade do peso em pouco mais de um minuto de luta.
const FORGET := 1.0 / 110.0
## No intervalo o canto repete o que viu. Parte fica.
const BETWEEN := 0.72
## Quanto vale a fita das lutas passadas, em pistas vistas ao vivo.
const TAPE := 2.2
## Janela depois do golpe em que a resposta do outro ainda é resposta a ele.
const WATCH := 0.95

## O que quem joga faz diante de um golpe. `cobre` inclui as duas alturas de guarda; `troca` é devolver na hora.
const REPLIES := ["cobre", "embaixo", "esquiva", "checa", "recua", "troca", "derruba", "nada"]
## Quanto cada resposta aparece em quem não tem vício nenhum.
const USUAL := {"cobre": 0.30, "embaixo": 0.06, "esquiva": 0.12, "checa": 0.05, "recua": 0.16, "troca": 0.30, "derruba": 0.03, "nada": 0.40}
const OPENERS := ["jab", "reta", "curva", "perna", "chute", "derruba"]

## O que se faz contra cada vício no MMA de verdade. `s` são as séries, `at` de onde partem, `w` o peso e `need` a escola.
const ANSWERS := {
	# Casulo: a guarda alta entrega a costela, o meio e as pernas de quem está plantado.
	"cobre": [{"s": ["jab", "gancho_figado"], "at": 1, "w": 1.3}, {"s": ["direto_corpo", "gancho"], "at": 1, "w": 1.0}, {"s": ["gancho_figado", "uppercut"], "at": 1, "w": 1.0},
		{"s": ["jab_corpo_passo", "direto_corpo"], "at": 0, "w": 0.9}, {"s": ["jab", "chute_corpo"], "at": 0, "w": 0.9, "need": "chutes"}, {"s": ["jab", "chute_baixo"], "at": 0, "w": 1.1, "need": "chutes"},
		{"s": ["jab", "direto", "queda"], "at": 1, "w": 1.1, "need": "queda"}, {"s": ["direto", "clinch"], "at": 1, "w": 0.7, "need": "clinch"}, {"s": ["gancho_costela", "uppercut_curto"], "at": 2, "w": 0.8}],
	# Cotovelo baixo: o rosto ficou sem dono.
	"embaixo": [{"s": ["jab", "direto"], "at": 1, "w": 1.2}, {"s": ["jab_corpo_passo", "overhand"], "at": 0, "w": 1.3}, {"s": ["direto", "gancho"], "at": 1, "w": 1.0},
		{"s": ["direto_corpo", "gancho"], "at": 1, "w": 1.0}, {"s": ["jab", "chute_alto"], "at": 0, "w": 0.6, "need": "chutes"}],
	# Sai da linha: a cabeça encontra o que vem curvo, e a perna e o corpo não saem junto.
	"esquiva": [{"s": ["jab_finta", "gancho"], "at": 1, "w": 1.3}, {"s": ["jab", "gancho"], "at": 1, "w": 1.0}, {"s": ["jab_finta", "direto_corpo"], "at": 1, "w": 1.0},
		{"s": ["chute_baixo"], "at": 0, "w": 1.3, "need": "chutes"}, {"s": ["chute_corpo"], "at": 0, "w": 1.0, "need": "chutes"}, {"s": ["jab_finta", "uppercut"], "at": 1, "w": 0.9}],
	# Canela sempre pronta: o pé no ar não sai da frente da mão.
	"checa": [{"s": ["chute_joelho_falso", "direto_passo"], "at": 0, "w": 0.9, "need": "chutes"}, {"s": ["jab", "direto"], "at": 1, "w": 1.2}, {"s": ["direto", "gancho"], "at": 1, "w": 1.0},
		{"s": ["jab_passo", "direto"], "at": 0, "w": 1.1}, {"s": ["chute_pergunta_frente"], "at": 0, "w": 0.5, "need": "chutes"}],
	# Recua em linha reta: a segunda e a terceira mão vão com passo, e o que tem mais alcance fecha a série.
	"recua": [{"s": ["jab_passo", "direto_passo"], "at": 0, "w": 1.5}, {"s": ["jab", "jab_passo", "direto_passo"], "at": 0, "w": 1.2}, {"s": ["direto_passo", "chute_corpo"], "at": 0, "w": 0.9, "need": "chutes"},
		{"s": ["jab_passo", "chute_baixo_passo"], "at": 0, "w": 1.1, "need": "chutes"}, {"s": ["jab_passo", "chute_alto_passo"], "at": 0, "w": 0.5, "need": "chutes"}, {"s": ["direto_passo", "queda"], "at": 0, "w": 0.7, "need": "queda"},
		{"s": ["superman", "gancho_longo"], "at": 0, "w": 0.4}],
	# Devolve sempre: mostra uma mão sozinha e espera a dele. O contragolpe do contragolpe.
	"troca": [{"s": ["jab"], "at": 0, "w": 1.5, "draw": true}, {"s": ["jab_finta"], "at": 0, "w": 1.1, "draw": true}, {"s": ["chute_baixo_recuo"], "at": 0, "w": 0.9, "need": "chutes", "draw": true},
		{"s": ["jab_recuo"], "at": 0, "w": 0.9, "draw": true}, {"s": ["chute_panturrilha"], "at": 0, "w": 0.8, "need": "chutes"}, {"s": ["jab", "queda"], "at": 1, "w": 1.0, "need": "queda"}],
	# Mergulha quando é atacado: o que sobe pelo meio, e nada de tirar o pé do chão.
	"derruba": [{"s": ["jab", "uppercut"], "at": 1, "w": 1.4}, {"s": ["uppercut", "gancho"], "at": 1, "w": 1.1}, {"s": ["jab"], "at": 0, "w": 1.0}, {"s": ["jab_passo", "direto"], "at": 0, "w": 0.9},
		{"s": ["joelhada_longa"], "at": 1, "w": 0.6, "need": "clinch"}],
}
## Isca: a mesma entrada algumas vezes, de verdade, e depois a que se esconde atrás dela. `to` é a resposta que ela espera.
const BAITS := [
	{"show": ["chute_baixo"], "pay": ["jab", "chute_pergunta_frente"], "to": ["embaixo", "checa"], "need": "chutes", "w": 0.8},
	{"show": ["chute_baixo"], "pay": ["chute_joelho_falso", "direto_passo", "gancho"], "to": ["checa", "recua"], "need": "chutes", "w": 0.9},
	{"show": ["jab_corpo_passo"], "pay": ["jab_finta", "overhand"], "to": ["embaixo", "cobre", "nada"], "need": "maos", "w": 1.2},
	{"show": ["jab", "direto"], "pay": ["jab", "gancho_figado", "gancho"], "to": ["cobre", "nada"], "need": "maos", "w": 1.1},
	{"show": ["jab"], "pay": ["jab_finta", "direto_passo", "gancho"], "to": ["cobre", "esquiva", "recua"], "need": "maos", "w": 1.1},
	{"show": ["chute_corpo"], "pay": ["chute_alto"], "to": ["embaixo", "nada"], "need": "chutes", "w": 0.6},
	{"show": ["finta_queda"], "pay": ["finta_queda", "overhand"], "to": ["embaixo", "recua", "nada"], "need": "queda", "w": 1.1},
	{"show": ["jab", "queda"], "pay": ["jab", "uppercut", "gancho"], "to": ["derruba", "embaixo", "nada"], "need": "queda", "w": 0.8},
]
## O que espera quem começa sempre do mesmo jeito: cada abertura tem a resposta que chega antes ou passa por cima.
const MEETS := {
	"jab": {"direto": 1.6, "direto_cruzado": 1.9, "chute_baixo": 1.4, "jab_recuo": 1.1},
	"reta": {"gancho": 1.7, "direto_desvio": 1.8, "chute_frontal": 1.3, "jab_recuo": 1.2},
	"curva": {"jab": 1.7, "direto": 1.8, "chute_frontal": 1.5, "jab_encontro": 1.6},
	"perna": {"direto": 1.9, "jab": 1.2, "direto_passo": 1.8},
	"chute": {"direto": 1.7, "direto_passo": 1.8, "jab": 1.1},
	"derruba": {"uppercut": 2.6, "joelhada_longa": 2.0, "chute_frontal": 0.3, "chute_baixo": 0.1},
}
## O que a cabine e o canto dizem quando a leitura aparece.
const SAYS := {
	"cobre": "%s percebe a guarda fechada e passa a bater no corpo e no meio.", "embaixo": "%s vê o rosto descoberto e sobe as mãos.",
	"esquiva": "%s para de mirar a cabeça que se mexe e procura o gancho e as pernas.", "checa": "%s vê a canela subir e troca o chute pelas mãos.",
	"recua": "%s percebe o recuo em linha reta e entra com mais passos.", "troca": "%s mostra uma mão só e espera a resposta para contragolpear.",
	"derruba": "%s espera a entrada nas pernas com o uppercut pronto.",
	"jab": "%s já lê o jab e começa a responder por cima.", "reta": "%s já lê o direto e sai da linha.", "curva": "%s vê o gancho armar e bate por dentro.",
	"perna": "%s já espera o chute na perna para entrar com a mão.", "chute": "%s já espera o chute para encurtar.",
}

## Desligada no treino, onde o parceiro faz o que foi pedido, e nas medidas que comparam com e sem.
var off := false
## {estímulo: {resposta: peso}}. Estímulo: "mao", "corpo", "perna" ou "finta".
var habits := {}
## Por onde ele começa depois de uma pausa e o que vem depois de cada coisa.
var opens := {}
var follows := {}
## O que faz no chão e no clinch: {"cima"|"baixo"|"clinch": {comando: peso}}.
var holds := {}
## Saldo de cada arma do próprio rival: {nome: [tentou, entrou, custou]}.
var tried := {}
## O vício que ele explora agora, a isca em curso e até quando.
var idea := ""
var until := 0.0
var bait := {}
var _shown := 0
var _spent := [0.0, 0.0]
var _sour := {}
var _next := 6.0
var _round := 0
var _watch := {}
var _opened := -9.0
var _last := ""
var _last_at := -9.0
var _gaps: Array[float] = []
var _said := -60.0
var _told := {}
var _draw := 0.0
var _mine := ""
var _mine_at := -9.0


# --- O que ele viu -------------------------------------------------------------------------

static func _add(book: Dictionary, key: String, n := 1.0) -> void:
	book[key] = float(book.get(key, 0.0)) + n


static func _sum(book: Dictionary) -> float:
	var all := 0.0
	for k: String in book:
		all += float(book[k])
	return all


static func opener(kind: String) -> String:
	if kind in ["queda", "clinch"]:
		return "derruba"
	var base := Striking.family(kind)
	if not FightEngine.STRIKES.has(base):
		return ""
	var spec: Dictionary = FightEngine.STRIKES[base]
	if spec.skill == "chutes":
		return "perna" if spec.zone == "legs" else "chute"
	if base.begins_with("jab"):
		return "jab"
	return "reta" if base.begins_with("direto") else "curva"


static func _stimulus(kind: String) -> String:
	if kind.begins_with("finta"):
		return "finta"
	var spec: Dictionary = FightEngine.STRIKES[Striking.family(kind)]
	if spec.skill == "chutes":
		return "perna" if spec.zone == "legs" else "corpo"
	return "mao" if spec.zone == "head" else "corpo"


## Fita das lutas passadas: o canto do rival já chega com uma ideia, fraca, de quem ele vai enfrentar.
func study(f: Fighter, savvy: float) -> void:
	var tape: Variant = f.vida.get("fita")
	if not tape is Dictionary:
		return
	for pair: Array in [["h", habits], ["o", opens]]:
		var from: Variant = (tape as Dictionary).get(pair[0])
		if not from is Dictionary:
			continue
		var to: Dictionary = pair[1]
		for key: String in from:
			if pair[0] == "h" and from[key] is Dictionary:
				to[key] = {}
				for r: String in from[key]:
					to[key][r] = TAPE * savvy * clampf(float(from[key][r]), 0.0, 1.0)
			elif pair[0] == "o":
				to[key] = TAPE * savvy * clampf(float(from[key]), 0.0, 1.0)


## O que fica gravado de quem jogou: só proporções, para o próximo rival estudar.
func tape() -> Dictionary:
	var out := {"h": {}, "o": {}}
	for stim: String in habits:
		var all := _sum(habits[stim])
		if all >= 4.0:
			out.h[stim] = {}
			for r: String in habits[stim]:
				out.h[stim][r] = snappedf(float(habits[stim][r]) / all, 0.01)
	var all := _sum(opens)
	if all >= 4.0:
		for k: String in opens:
			out.o[k] = snappedf(float(opens[k]) / all, 0.01)
	return {} if out.h.is_empty() and out.o.is_empty() else out


## Saiu um golpe ou uma finta do rival. A guarda vista no contato já conta; o resto da resposta vem na janela.
func watched(e: FightEngine, i: int, kind: String, guard: String, landed: bool) -> void:
	if off:
		return
	_settle()
	var seen := {"guarda": "cobre", "guarda_baixa": "embaixo", "esquiva": "esquiva", "checar": "checa", "sprawl": "embaixo"}
	_watch = {"stim": _stimulus(kind), "until": e.t + WATCH, "did": seen.get(guard, "")}
	_mine = _name(kind)
	_mine_at = e.t
	if not FightEngine.STRIKES.has(Striking.family(kind)):
		return
	var row: Array = tried.get(_mine, [0.0, 0.0, 0.0])
	row[0] += 1.0
	row[1] += 1.0 if landed else (0.25 if e._last_defense in ["block", "cover"] else 0.0)
	tried[_mine] = row
	if not idea.is_empty():
		_spent[0] += 1.0
		_spent[1] += float(landed)


## As variações de uma arma contam juntas: o saldo é da ideia, não do nome do golpe.
static func _name(kind: String) -> String:
	var base := Striking.family(kind)
	if not FightEngine.STRIKES.has(base):
		return base
	return opener(base) + ":" + String(FightEngine.STRIKES[base].zone)


func _settle() -> void:
	if _watch.is_empty():
		return
	if not habits.has(_watch.stim):
		habits[_watch.stim] = {}
	_add(habits[_watch.stim], String(_watch.did) if not String(_watch.did).is_empty() else "nada")
	_watch = {}


## Quem joga fez alguma coisa em pé. Serve para a janela, para as aberturas e para o que costuma vir em seguida.
func saw(e: FightEngine, i: int, kind: String, hit: bool) -> void:
	if off:
		return
	var what := opener(kind)
	if what.is_empty():
		return
	if not _watch.is_empty() and e.t <= float(_watch.until):
		# Cobrir e devolver são dois hábitos: ele guarda os dois.
		var stim: String = _watch.stim
		if String(_watch.did).is_empty():
			_watch.did = "derruba" if what == "derruba" else "troca"
			_settle()
		else:
			_settle()
			_add(habits[stim], "derruba" if what == "derruba" else "troca", 0.6)
	if hit and e.t - _mine_at < 1.1 and tried.has(_mine):
		tried[_mine][2] += 0.5 + minf(1.0, e._contact.z)
	if e.t - _last_at > 1.25:
		if _opened > 0.0 and e.t - _opened < 7.0:
			_gaps.append(e.t - _opened)
			if _gaps.size() > 5:
				_gaps.pop_front()
		_opened = e.t
		_add(opens, what)
	else:
		if not follows.has(_last):
			follows[_last] = {}
		_add(follows[_last], what)
	_last = what
	_last_at = e.t


func saw_hold(where: String, command: String) -> void:
	if off:
		return
	if not holds.has(where):
		holds[where] = {}
	_add(holds[where], command)


# --- O que ele conclui ---------------------------------------------------------------------

## De 0 a 1, o quanto essa resposta passa do que qualquer um faria, já com a certeza de quem viu poucas vezes.
func tends(reply: String, stim := "") -> float:
	var n := 0.0
	var hit := 0.0
	for key: String in ([stim] if not stim.is_empty() else habits.keys()):
		if habits.has(key):
			n += _sum(habits[key])
			hit += float(habits[key].get(reply, 0.0))
	var rate := (hit + 2.0 * float(USUAL[reply])) / (n + 2.0)
	return clampf((rate - float(USUAL[reply])) / (1.0 - float(USUAL[reply])) * 1.5, 0.0, 1.0) * smoothstep(1.5, 6.0, n)


## Chance de a próxima coisa dele ser essa, de 0 a 1, já descontado o que se espera de todo mundo.
func expects(e: FightEngine, what: String) -> float:
	var book := opens
	if e.t - _last_at < 1.25 and follows.has(_last):
		book = follows[_last]
	var n := _sum(book)
	if n < 1.5:
		return 0.0
	return clampf((float(book.get(what, 0.0)) / (n + 1.0) - 0.34) / 0.50, 0.0, 1.0) * smoothstep(1.5, 5.5, n)


## Chance de ele ir às pernas agora ou logo atrás da mão com que costuma abrir.
func dives(e: FightEngine) -> float:
	var now := maxf(tends("derruba"), expects(e, "derruba"))
	var first := ""
	for what: String in opens:
		if first.is_empty() or float(opens[what]) > float(opens[first]):
			first = what
	if follows.has(first):
		var n := _sum(follows[first])
		# Quantas das aberturas dele viram queda, não só quantas das que continuam.
		var share := float(follows[first].get("derruba", 0.0)) / maxf(float(opens[first]), n) if n > 0.0 else 0.0
		now = maxf(now, clampf((share - 0.15) / 0.45, 0.0, 1.0) * smoothstep(1.0, 3.5, n))
	return now


func favorite(e: FightEngine) -> String:
	var best := ""
	for what: String in OPENERS:
		if expects(e, what) > (0.25 if best.is_empty() else expects(e, best)):
			best = what
	return best


## Quem ataca sempre no mesmo compasso é esperado um instante antes. Devolve se a hora é agora.
func due(e: FightEngine) -> bool:
	if off or _gaps.size() < 4 or e.t - _last_at < 0.5:
		return false
	var mean := 0.0
	for g: float in _gaps:
		mean += g / _gaps.size()
	var off_beat := 0.0
	for g: float in _gaps:
		off_beat += absf(g - mean) / _gaps.size()
	if off_beat > 0.20 * mean:
		return false
	var left := _opened + mean - e.t
	return left > 0.10 and left < 0.42


## Quanto a defesa dele já esperava este golpe. Variar zera a conta.
func braced(e: FightEngine, i: int, kind: String) -> float:
	if off:
		return 0.0
	return 0.13 * expects(e, opener(kind)) * e._savvy(i) * e._support(i)


## Responder por cima do jab é dar o quadril a quem entra atrás dele.
func patience(e: FightEngine, i: int) -> float:
	return 1.0 if off else 1.0 - 0.75 * dives(e) * e._savvy(i)


## Saldo de uma arma do próprio rival: 1 é o esperado, abaixo disso custou mais do que rendeu.
func worth(kind: String) -> float:
	var row: Array = tried.get(_name(kind), [])
	if row.is_empty():
		return 1.0
	var rate := (float(row[1]) + 1.05 - 0.55 * float(row[2])) / (float(row[0]) + 3.0)
	return clampf(0.40 + rate / 0.35 * 0.60, 0.45, 1.75)


## O que o canto de quem joga percebe que já foi lido: a abertura de sempre ou a resposta de sempre. Vazio quando varia.
func obvious() -> String:
	var n := _sum(opens)
	for what: String in OPENERS:
		if n >= 5.0 and float(opens.get(what, 0.0)) / n > 0.62:
			return what
	for reply: String in ["recua", "cobre", "derruba"]:
		if tends(reply) > 0.45:
			return reply
	return ""


# --- O que ele decide ----------------------------------------------------------------------

func advance(e: FightEngine, i: int, dt: float) -> void:
	if off:
		return
	if e.round_no != _round:
		_turn_round(e)
	var keep := exp(-dt * FORGET)
	for book: Dictionary in [opens]:
		for k: String in book:
			book[k] *= keep
	for books: Dictionary in [habits, follows]:
		for name: String in books:
			for k: String in books[name]:
				books[name][k] *= keep
	for name: String in tried:
		for c in 3:
			tried[name][c] *= keep
	_draw = maxf(0.0, _draw - dt)
	if not _watch.is_empty():
		# Andar para trás só conta quando não havia outra defesa: cobrir e recuar é cobrir.
		if String(_watch.did).is_empty() and e._pilot._velocity.x < -0.42:
			_watch.did = "recua"
		if e.t > float(_watch.until):
			_settle()
	if e.t >= _next:
		_next = e.t + lerpf(7.0, 3.2, e._savvy(i))
		_review(e, i)


func _turn_round(e: FightEngine) -> void:
	_round = e.round_no
	_watch = {}
	_opened = -9.0
	_last_at = -9.0
	_mine_at = -9.0
	_gaps.clear()
	_next = 5.0
	until = 0.0
	idea = ""
	bait = {}
	_sour.clear()
	_said = -30.0
	for books: Dictionary in [habits, follows, holds]:
		for name: String in books:
			for k: String in books[name]:
				books[name][k] *= BETWEEN
	for k: String in opens:
		opens[k] *= BETWEEN
	for name: String in tried:
		for c in 3:
			tried[name][c] *= BETWEEN


## De tempos em tempos ele pesa o que viu. Um projeto que não rendeu é largado por um bom tempo.
func _review(e: FightEngine, i: int) -> void:
	for k: String in _sour.keys():
		if e.t > float(_sour[k]):
			_sour.erase(k)
	if not idea.is_empty():
		if _spent[0] >= 5.0 and _spent[1] / _spent[0] < 0.20:
			_sour[idea] = e.t + 45.0
			idea = ""
		elif e.t > until:
			idea = ""
	if idea.is_empty():
		var best := 0.16
		for reply: String in ANSWERS:
			if _sour.has(reply):
				continue
			var found := tends(reply) * e._savvy(i)
			if found > best:
				best = found
				idea = reply
		if not idea.is_empty():
			until = e.t + lerpf(14.0, 30.0, e._savvy(i))
			_spent = [0.0, 0.0]
			_say(e, i, idea)
	if bait.is_empty() and e.rng.randf() < 0.12 + 0.30 * e._savvy(i):
		_arm(e, i)
	var start := favorite(e)
	if not start.is_empty() and expects(e, start) * e._savvy(i) > 0.30:
		_say(e, i, start)


func _able(e: FightEngine, i: int, need: String) -> float:
	match need:
		"chutes":
			return 0.0 if e.boxe != null else pow(clampf(e._at(i, "chutes") / 68.0, 0.3, 1.5), 2.0) * (1.0 - 0.7 * float(e.s[i].legs))
		"queda":
			return 0.0 if e.boxe != null else pow(clampf(e._at(i, "queda") / 68.0, 0.3, 1.5), 2.0) * [0.15, 1.0, 1.5][clampi(int(e.plans[i].jogo), 0, 2)]
		"clinch":
			return 0.0 if e.boxe != null else pow(clampf(e._at(i, "clinch") / 68.0, 0.3, 1.5), 2.0)
	return pow(clampf(e._at(i, "maos") / 68.0, 0.5, 1.4), 1.5)


func _arm(e: FightEngine, i: int) -> void:
	var weights: Array = []
	for b: Dictionary in BAITS:
		var w := float(b.w) * _able(e, i, b.need)
		if e.boxe != null and not (b.show + b.pay).all(func(k: String) -> bool: return e.boxe.hand(k)):
			w = 0.0
		var fits := 0.0
		for r: String in b.to:
			fits += tends(r)
		weights.append(w * (0.35 + 1.4 * fits))
	var pick := RngUtil.weighted_index(e.rng, weights)
	if pick >= 0 and float(weights[pick]) > 0.15:
		bait = BAITS[pick]
		_shown = 2 if e.rng.randf() < 0.6 else 3


## A série que o projeto pede agora: a isca, a cobrança dela ou a resposta ao vício. Vazia quando ele segue o repertório.
func line(e: FightEngine, i: int) -> Dictionary:
	if off:
		return {}
	if float(e.s[i].st) < 0.22 or float(e.s[i].rock) > 0.2:
		return {}
	# Isca é para quem responde. Quem não faz nada leva a série inteira.
	if not bait.is_empty() and e.rng.randf() < 0.44 * (1.0 - tends("nada")):
		var moves: Array = bait.show if _shown > 0 else bait.pay
		if _shown <= 0:
			bait = {}
		_shown -= 1
		return {"s": moves.duplicate(), "at": 0}
	if idea.is_empty() or e.rng.randf() > 0.22 + 0.55 * tends(idea) * e._savvy(i):
		return {}
	var options: Array = ANSWERS[idea]
	var weights: Array = []
	for o: Dictionary in options:
		var w := float(o.w) * _able(e, i, String(o.get("need", "maos")))
		for kind: String in o.s:
			if FightEngine.STRIKES.has(Striking.family(kind)):
				w *= sqrt(worth(kind))
			if e.boxe != null and not e.boxe.hand(kind):
				w = 0.0
		if int(e.plans[i].alvo) > 0 and not (o.s as Array).any(func(k: String) -> bool:
				return FightEngine.STRIKES.has(k) and FightEngine.STRIKES[k].zone == ["", "head", "body", "legs"][int(e.plans[i].alvo)]):
			w *= 0.55
		weights.append(w)
	var pick := RngUtil.weighted_index(e.rng, weights)
	if pick < 0 or float(weights[pick]) <= 0.0:
		return {}
	if options[pick].get("draw", false):
		_draw = 2.4
	return {"s": (options[pick].s as Array).duplicate(), "at": int(options[pick].at)}


## Mostrou a mão para puxar a resposta: agora é a vez do contragolpe.
func drawing() -> bool:
	return _draw > 0.0


## Peso de cada golpe do repertório pelo que já rendeu nesta luta e pelo que o outro anda fazendo.
func taste(e: FightEngine, i: int, kind: String) -> float:
	if off:
		return 1.0
	var savvy := e._savvy(i)
	var w := lerpf(1.0, worth(kind), savvy)
	var spec: Dictionary = FightEngine.STRIKES[kind]
	if spec.skill == "chutes":
		# Tirar o pé do chão na frente de quem mergulha é dar a queda.
		w *= 1.0 - 0.65 * dives(e) * savvy
		if spec.zone == "legs":
			w *= 1.0 - 0.55 * tends("checa") * savvy
	return w


## Peso de cada golpe que espera quem vem. Sabendo por onde o outro começa, ele já traz a resposta certa.
func meets(e: FightEngine, i: int, kind: String) -> float:
	if off:
		return 1.0
	var w := 1.0
	for what: String in MEETS:
		var sure := dives(e) if what == "derruba" else expects(e, what)
		w *= lerpf(1.0, float((MEETS[what] as Dictionary).get(kind, 0.75)), sure * e._savvy(i))
	return w


## Golpes que só entram na conta quando a leitura já está feita.
func extra_meets(e: FightEngine, i: int) -> Array:
	var out: Array = []
	if off:
		return out
	var what := favorite(e)
	if what.is_empty():
		return out
	for kind: String in MEETS[what]:
		if kind in ["direto_cruzado", "direto_desvio", "jab_encontro", "direto_passo"]:
			out.append([kind, "jab" if kind.begins_with("jab") else "reta", 0.8 * expects(e, what) * e._savvy(i)])
	return out


## Quanto ele anda para a frente ou para trás do lugar de sempre, na régua da distância.
func stand(e: FightEngine, i: int) -> float:
	if off:
		return 0.0
	var savvy := e._savvy(i)
	# Persegue quem foge; dá um passo a mais para quem mergulha, chuta a perna ou vive do jab, e entra de lá.
	var back := dives(e) * 0.55 + expects(e, "perna") * 0.25 + expects(e, "jab") * 0.20
	var on := tends("recua") * 0.45 + tends("cobre") * 0.25
	return (on - back) * savvy + 0.30 * steal(e, i)


## Os últimos segundos de um round parelho ficam na cabeça dos juízes. Quem sabe disso aperta ali.
func steal(e: FightEngine, i: int) -> float:
	if off or e.boxe != null and e.boxe.counting():
		return 0.0
	var left := e.round_s - e.t
	if left > 32.0 or left < 1.0 or float(e.s[i].st) < 0.25 or float(e.s[i].rock) > 0.2:
		return 0.0
	var rs: Dictionary = e.round_stats.back()[i]
	var so: Dictionary = e.round_stats.back()[1 - i]
	var margin := FightStudy.margin(rs, so, 0.8)
	return e._savvy(i) * (1.0 - smoothstep(0.9, 2.6, absf(margin))) * smoothstep(32.0, 24.0, left)


## Golpes a mais na próxima série: quem assiste leva mais, quem devolve tudo leva menos.
func series(e: FightEngine, i: int) -> float:
	return 0.0 if off else (0.6 * tends("nada") - 0.4 * tends("troca")) * e._savvy(i)


func pace(e: FightEngine, i: int) -> float:
	if off:
		return 1.0
	var k := 1.0 + 0.45 * steal(e, i)
	# Quem só se cobre ou só foge não cobra nada: solta mais. Quem devolve tudo pede paciência.
	k *= 1.0 + (0.22 * tends("cobre") + 0.15 * tends("recua") - 0.16 * tends("troca") - 0.15 * dives(e)) * e._savvy(i)
	return k


## Vontade de ir às pernas: some quando o outro já espera e cresce quando ele só cuida do rosto.
func shoot(e: FightEngine, i: int) -> float:
	if off:
		return 1.0
	var k := 1.0 + (0.45 * tends("cobre", "mao") + 0.35 * tends("troca", "mao")) * e._savvy(i)
	return k * (1.0 + 0.8 * steal(e, i) if int(e.plans[i].jogo) > 0 else 1.0)


# --- Clinch e chão -------------------------------------------------------------------------

## O que ele já sabe do outro agarrado. Vazio quando não há hábito claro ou quando preferiu seguir o plano.
func grapple(e: FightEngine, i: int, roll: float) -> String:
	if off or e.boxe != null:
		return ""
	var where := "clinch" if e.pos == "clinch" else ("baixo" if i == e.top else "cima")
	if not holds.has(where):
		return ""
	var book: Dictionary = holds[where]
	var n := _sum(book)
	var most := ""
	for k: String in book:
		if most.is_empty() or float(book[k]) > float(book[most]):
			most = k
	if n < 2.5:
		return ""
	var sure := clampf((float(book[most]) / n - 0.36) / 0.44, 0.0, 1.0) * smoothstep(2.0, 6.0, n) * e._savvy(i) * e._support(i)
	if roll > 0.62 * sure:
		return ""
	match where:
		"baixo":
			match most:
				"levantar":
					# Quem só quer ficar em pé dá o quadril: pesa em cima ou passa enquanto ele apoia a mão.
					return "dominar" if e.pin_edge < 0.20 and not e.ground_warned else ("passar" if e.gpos != "costas" else "bater")
				"raspar", "ponte":
					return "dominar" if e.pin_edge < 0.28 and not e.ground_warned else "bater"
				"finalizar", "prender":
					return "postura" if e.gpos in ["guarda", "meia"] else "bater"
				"repor":
					return "passar" if e.gpos not in ["costas", "montada"] else "bater"
		"cima":
			match most:
				"bater", "soco", "martelo", "cotovelada", "postura":
					# Quem ergue o tronco para bater perde a base: puxa de volta ou aproveita o espaço.
					if e.gpos not in ["guarda", "meia"]:
						return "repor"
					return "prender" if roll < 0.30 * sure and FightEngine.Holds.current(e) != "em_pe" else "raspar"
				"passar", "montar", "pegar_costas":
					return "repor" if e.gpos not in ["guarda", "meia"] else "levantar"
				"dominar":
					return "levantar" if e.gpos in ["guarda", "meia"] else "ponte"
		"clinch":
			match most:
				"soltar":
					# Foge da pegada: bate enquanto ele empurra, e prende de novo se for o dono.
					return "joelhada" if float(e.s[i].st) > 0.25 and roll < 0.34 * sure else ("dominar" if i == e.tie_owner else "")
				"queda", "trip", "corpo":
					return "esgrima"
				"joelhada", "joelhada_puxada", "nuca":
					return "esgrima"
	return ""


# --- Voz -----------------------------------------------------------------------------------

func _say(e: FightEngine, i: int, key: String) -> void:
	if not e.narrate or not SAYS.has(key) or e.t - _said < 28.0 or e.t - float(_told.get(key, -999.0)) < 120.0 and int(_told.get(key + "r", 0)) == e.round_no:
		return
	_said = e.t
	_told[key] = e.t
	_told[key + "r"] = e.round_no
	e._log(i, "info", I18n.t(SAYS[key]) % e.f[i].short_name())
