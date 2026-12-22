class_name Computers
extends RefCounted
## O que cada um faz de verdade no computador da firma: trabalha, enrola, joga, aposta, procura
## emprego, faz bico, lê e-mail alheio. Quem percebe a chefia chegando troca de tela; quem não
## percebe é pego. Colega que passa atrás vê e comenta, colega chamado vem assistir, amigo avisa.
## Sites, jogos, falas e números ficam em data/computer/na_tela.json. Site adulto só aparece borrado.

signal caught(id: String)          # a chefia viu (ou quase viu) uma tela

const BOSS := "_chefe"
const NONE := -9999.0
const FAR := 1.0e9

var data: Dictionary = DB._read("computer/na_tela.json", {})
var use: Dictionary = {}           # pessoa -> sessão aberta fora do trabalho
var ills: Dictionary = {}          # pessoa -> {since, until, called}
var off: Dictionary = {}           # pessoa -> minuto em que a máquina volta
var spent: Dictionary = {}         # pessoa -> {app: minutos de hoje}
var pops: Dictionary = {}          # pessoa -> até quando o recado da chefia fica na tela
var catches: Array = []            # flagras [{dia, hora, quem, app, prova}]
var blocked: Array = []            # categorias bloqueadas pela chefia
var watching := false              # monitoramento ligado
var told := false                  # a equipe sabe do monitoramento
var card: Dictionary = {}          # o que a chefia tem diante dos olhos agora
var hits := 0
var opened := 0
var hidden := 0
var tales := 0                     # assuntos que saíram das telas hoje
var _next: Dictionary = {}
var _flags: Dictionary = {}
var _game: Dictionary = {}
var _cursor: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	_rng.seed = hash("telas|%s|%s" % [s.rng.seed, s.company.id])
	for g: Dictionary in DB.details.get("gostos", []):
		_flags["g_" + g.id] = 0.0
	for m: Dictionary in DB.details.get("manias", []):
		_flags["m_" + m.id] = 0.0
	for a: Dictionary in data.apps.values():
		for m: RegExMatch in RegEx.create_from_string("s_\\w+").search_all(a.peso):
			_flags[m.get_string()] = 0.0


func new_day() -> void:
	use.clear()
	ills.clear()
	off.clear()
	spent.clear()
	pops.clear()
	card = {}
	hits = 0
	tales = 0
	_game = {}
	for e: Employee in sim.staff:
		_next[e.id] = sim.abs_min + _rng.randf_range(24.0, 85.0)
	if watching and not told and sim.day > 1 and _rng.randf() < 0.22:
		_leaked()


# ------------------------------------------------------------------ leitura

func app(id: String) -> Dictionary:
	return data.apps[id]


## Está sentado na própria mesa, com o computador ligado.
func at_desk(e: Employee) -> bool:
	return e.status == "presente" and not e.moving and e.phase == "fazendo" and e.doing("trabalhar") and e.mesa != "" and e.slot.get("owner", "") == e.mesa


## Sessão visível na tela agora. {} se está trabalhando ou já trocou de janela.
func on(e: Employee) -> Dictionary:
	var s: Dictionary = use.get(e.id, {})
	return s if not s.is_empty() and float(s.hidden) < 0.0 else {}


## Fração do trabalho que sai. Trocar de janela para fingir também não produz muito.
func focus(e: Employee) -> float:
	if off.has(e.id) or ills.has(e.id):
		return 0.0
	var s: Dictionary = use.get(e.id, {})
	if s.is_empty():
		return 1.0
	return 0.6 if float(s.hidden) >= 0.0 else float(app(s.app).rende)


## O corpo de quem usa: rola, assiste, joga, digita, dorme...
func body(e: Employee) -> String:
	if ills.has(e.id):
		return "panico"
	var s := on(e)
	return "" if s.is_empty() or not at_desk(e) else str(app(s.app).corpo)


func _fwd(e: Employee) -> Vector3:
	var yaw := float(e.slot.get("yaw", e.yaw))
	return Vector3(sin(yaw), 0, cos(yaw))


## Quem está atrás ou ao lado de quem usa enxerga a tela; quem está na frente, não.
func sees_screen(from: Vector3, e: Employee, reach: float) -> bool:
	var screen: Vector3 = e.slot.get("pos", e.pos) + _fwd(e) * 0.62
	var to := from - screen
	to.y = 0.0
	var d := to.length()
	return d < reach and d > 0.05 and (-_fwd(e)).dot(to / d) > 0.38 and OfficePerception._barriers(sim.layout, from, e.pos).x == 0


## Lugar em pé atrás da cadeira, de onde se lê a tela.
func view_spot(e: Employee, side := 1.0) -> Vector3:
	var fwd := _fwd(e)
	var right := fwd.cross(Vector3.UP)
	var seat: Vector3 = e.slot.get("pos", e.pos)
	for k: Array in [[0.95, 0.42], [0.95, -0.42], [1.2, 0.0], [0.7, 0.8], [0.7, -0.8], [1.5, 0.3], [0.35, 1.0], [0.35, -1.0]]:
		var at := seat - fwd * float(k[0]) + right * float(k[1]) * side
		if not sim.layout.nav.is_point_solid(sim.layout.to_cell(at)) and sim.layout.room_at(at) == sim.layout.room_at(seat):
			return at
	return seat - fwd * 1.0


func minutes(e: Employee) -> float:
	var n := 0.0
	for a: String in spent.get(e.id, {}):
		n += float(spent[e.id][a])
	return n


func _amity(e: Employee, id: String) -> float:
	return float(e.rel(id).amizade) / 100.0 if sim.by_id.has(id) and id != e.id else 0.0


func _vars(e: Employee) -> Dictionary:
	var v := {}
	for k: String in DB.traits:
		v[k] = e.t(k)
	for k: String in ["humor", "estresse", "energia", "motivacao", "satisfacao", "respeito", "medo", "simpatia", "fome"]:
		v[k] = e.v(k)
	v.merge(_flags)
	for g: String in e.vida.get("gostos", []):
		if v.has("g_" + g):
			v["g_" + g] = 1.0
	for m: String in e.vida.get("manias", []):
		if v.has("m_" + m):
			v["m_" + m] = 1.0
	for s: Dictionary in e.segredos:
		if v.has("s_" + str(s.id)) and not str(s.id) in e.segredos_resolvidos:
			v["s_" + str(s.id)] = 1.0
	v.velho = clampf((e.idade - 38) / 18.0, 0.0, 1.0)
	v.solteiro = float(e.vida.get("estado_civil", "") in ["solteiro", "divorciado", "separado", "viuvo"])
	v.vicio = float(e.mente.get("aposta", {}).get("vicio", 0.0))
	v.salario_baixo = clampf((4200.0 - e.salario) / 2600.0, 0.0, 1.0)
	v.humilhado = float(NpcMind.posture(e, sim.day).humilhado)
	v.ti = float(_tech(e))
	v.tarde = float(sim.hour > 15.0)
	v.boato_quente = sim.rumors.itch(e)
	v.chefe_perto = float(sim.boss_near(e))
	v.pressao = sim._pressure()
	v.monitora = float(watching and told)
	v.reservado = 0.1 if v.chefe_perto > 0.0 or sim.staff.any(func(o: Employee) -> bool: return o != e and o.present() and sees_screen(o.pos, e, float(data.ritmo.vista))) else 1.0
	return v


static func _tech(e: Employee) -> bool:
	var job := e.cargo.to_lower()
	return "infraestrutura" in job or " ti" in job or "desenvolved" in job


func _line(pool: Array, e: Employee, fields := {}) -> String:
	if pool.is_empty():
		return ""
	var key := hash(pool[0])
	var i: int = _cursor.get(key, _rng.randi() % pool.size())
	_cursor[key] = i + 1
	fields.merge({"nome": e.apelido, "eu": e.apelido})
	return e.g(str(pool[i % pool.size()]).format(fields))


## Banco por aplicativo, por categoria e, por fim, o geral.
func _bank(bank: Dictionary, a: Dictionary) -> Array:
	return bank.get(a.cat, bank["_"])


# ------------------------------------------------------------------ o dia corre

func tick(dm: float) -> void:
	_football()
	for e: Employee in sim.staff:
		if e.gone():
			continue
		if not at_desk(e):
			if use.has(e.id):
				close(e)
			continue
		if ills.has(e.id):
			_sick(e)
		elif off.has(e.id):
			if sim.abs_min >= float(off[e.id]):
				off.erase(e.id)
		elif use.has(e.id):
			_run(e, use[e.id], dm)
		elif sim.abs_min >= float(_next.get(e.id, 0.0)):
			_tempt(e)
	_look(dm)


func _tempt(e: Employee) -> void:
	_next[e.id] = sim.abs_min + _rng.randf_range(float(data.ritmo.cada[0]), float(data.ritmo.cada[1]))
	if e.ocupado_chefe or e.talking or sim.brawls.holds(e) or float(e.mente.get("quieto_tela", NONE)) > sim.abs_min:
		return
	var v := _vars(e)
	if _rng.randf() < sim.formula(data.ritmo.tentacao, v):
		var pick := _choose(e, v)
		if pick != "":
			open(e, pick)


func _choose(e: Employee, v: Dictionary) -> String:
	var row: Array = []
	var total := 0.0
	for id: String in data.apps:
		var a: Dictionary = data.apps[id]
		if a.cat in blocked and not (v.ti > 0.0 and e.t("disciplina") < 0.6):
			continue
		var w := maxf(0.0, sim.formula(a.peso, v))
		if id == e.mente.get("ultima_tela", ""):
			w *= 0.35
		if id == "futebol":
			w *= 1.0 if not game_now().fim else 0.12
		if id == "caso" and _lover(e) == null:
			w = 0.0
		if w > 0.01:
			total += w
			row.append([w, id])
	var roll := _rng.randf() * total
	for r: Array in row:
		roll -= r[0]
		if roll <= 0.0:
			return r[1]
	return ""


func _lover(e: Employee) -> Employee:
	for s: Dictionary in e.segredos:
		if str(s.id).begins_with("caso_"):
			for o: Employee in sim.staff:
				if o != e and o.present() and str(s.id).ends_with(IntentParser.normalize(o.apelido)):
					return o
	return null


## Abre um site, jogo ou janela no lugar do trabalho.
func open(e: Employee, id: String, length := -1.0) -> Dictionary:
	var a := app(id)
	var seed_value := _rng.randi() & 0x7fffffff
	var s := {"app": id, "item": _rng.randi() % 97, "seed": seed_value, "since": sim.abs_min,
		"until": sim.abs_min + (length if length > 0.0 else _rng.randf_range(float(a.dur[0]), float(a.dur[1]))),
		"hidden": -1.0, "alarm": NONE, "care": true, "view": 0.0, "saw": false, "eyes": {}, "with": [], "pass": sim.abs_min + 1.0,
		"share": sim.abs_min + _rng.randf_range(1.5, 5.0) if _rng.randf() < float(a.mostra) * float(data.ritmo.mostrar) * (0.5 + e.t("sociabilidade")) else INF,
		"play": {}, "talk": [], "title": "", "who": [], "boatos": [], "shout": false}
	if PcGames.RATE.has(a.tela):
		s.play = PcGames.start(a.tela, seed_value, clampf(e.habilidade * 0.5 + float("games" in e.vida.get("gostos", [])) * 0.35 + 0.1, 0.0, 1.0))
	if a.tela == "zap":
		_write_chat(e, s, a)
	use[e.id] = s
	opened += 1
	e.mente.ultima_tela = id
	return s


## Fecha e colhe o que aconteceu: aposta perdida, recorde, vírus, relatório do robô.
func close(e: Employee) -> void:
	var s: Dictionary = use.get(e.id, {})
	use.erase(e.id)
	_next[e.id] = maxf(float(_next.get(e.id, 0.0)), sim.abs_min + _rng.randf_range(float(data.ritmo.cada[0]), float(data.ritmo.cada[1])))
	if s.is_empty():
		return
	var length := sim.abs_min - float(s.since)
	if length < 1.5:
		return
	match str(s.app):
		"aposta", "broker":
			_settle(e, s, length)
		"cobrinha", "blocos", "minas", "paciencia":
			_record(e, s, length)
		"vagas", "curriculo":
			e.mente.saida = clampf(float(e.mente.get("saida", 0.0)) + 0.1, 0.0, 1.0)
		"freela":
			e.mente.bico = float(e.mente.get("bico", 0.0)) + length * 9.0
		"robo":
			if _rng.randf() < 0.1:
				_robot_blunder(e)


func _run(e: Employee, s: Dictionary, dm: float) -> void:
	var a := app(s.app)
	if float(s.hidden) < 0.0:
		var mine: Dictionary = spent.get_or_add(e.id, {})
		mine[s.app] = float(mine.get(s.app, 0.0)) + dm
		for k: String in a.efeitos:
			e.add(k, float(a.efeitos[k]) * dm)
	_alert(e, s, dm)
	if e.talking or e.ocupado_chefe:
		s.until += dm
		return
	if float(s.hidden) >= 0.0 or not use.has(e.id):
		return
	if sim.abs_min >= float(s.pass):
		s["pass"] = sim.abs_min + float(data.ritmo.passa)
		_passers(e, s, a)
	if sim.abs_min >= float(s.share):
		s.share = INF
		_call_over(e, s)
	if a.tela == "caca" and not s.shout and sim.abs_min - float(s.since) > 3.0 and _rng.randf() < 0.02 * dm:
		s.shout = true
		_shout(e, "ganhou")
		s.jackpot = 100 + _rng.randi() % 9 * 50
	if sim.abs_min >= float(s.until) and s.with.is_empty():
		var chance: float = data.ritmo.virus.get(s.app, 0.0)
		close(e)
		if _rng.randf() < chance:
			infect(e, s.app)
		elif _rng.randf() < float(data.ritmo.encadeia) * (1.3 - e.t("disciplina")):
			var next := _choose(e, _vars(e))
			if next != "":
				open(e, next)


# ------------------------------------------------------------------ perceber e esconder

func _alert(e: Employee, s: Dictionary, dm: float) -> void:
	var near := sim.boss_near(e)
	if float(s.hidden) >= 0.0:
		if near or sim.abs_min < float(s.hidden):
			return
		if _rng.randf() < sim.formula(data.ritmo.volta, {"medo": e.v("medo"), "disciplina": e.t("disciplina")}):
			s.hidden = -1.0
			s.alarm = NONE
			s.saw = false
			s.view = 0.0
			s.until = maxf(float(s.until), sim.abs_min + 3.0)
		else:
			close(e)
		return
	if not near:
		s.alarm = NONE
		return
	if float(s.alarm) == NONE:
		if _notices(e, s, dm) or _warned(e, s, dm):
			s.alarm = sim.abs_min + _rng.randf_range(float(data.ritmo.reage[0]), float(data.ritmo.reage[1])) * (1.35 - e.habilidade * 0.6)
			s.care = _rng.randf() < sim.formula(data.ritmo.esconde, {"medo": e.v("medo"), "grave": float(app(s.app).grave), "orgulho": e.t("orgulho"), "excessos": e.t("excessos")})
	elif sim.abs_min >= float(s.alarm) and s.care:
		hide(e)
	elif sim.abs_min >= float(s.alarm) and float(s.alarm) < FAR:
		s.alarm = FAR
		if (sim.boss.pos as Vector3).distance_to(e.pos) < 3.2 and not e.talking:
			sim._say(e, _line(data.reacao.nem_ai, e))


func _notices(e: Employee, s: Dictionary, dm: float) -> bool:
	var to: Vector3 = sim.boss.pos - e.pos
	to.y = 0.0
	var ahead := _fwd(e).dot(to.normalized()) > 0.12
	var kind: String = app(s.app).corpo
	var p := sim.formula(data.ritmo.nota, {"de_frente": float(ahead), "medo": e.v("medo"), "imerso": float(kind in ["joga", "assiste", "aposta", "torce"]) + 2.0 * float(kind == "dorme"),
		"fone": float("headset" in e.aparencia.get("acessorios", []) or "silencioso" in e.vida.get("manias", [])), "sorrateiro": float(sim.boss.pose == "esgueirar")})
	return _rng.randf() < clampf(p, 0.02, 2.5) * dm * clampf(1.35 - to.length() * 0.11, 0.35, 1.2)


## Um amigo que vê a chefia chegando dá o aviso.
func _warned(e: Employee, s: Dictionary, dm: float) -> bool:
	for o: Employee in sim.staff:
		if o == e or not sim.free.reachable(o) or o.talking or o.pos.distance_to(e.pos) > 4.2 or o.pos.distance_to(sim.boss.pos) > 6.5 or use.has(o.id):
			continue
		var p := sim.formula(data.ritmo.avisa, {"sociabilidade": o.t("sociabilidade"), "lealdade": o.t("lealdade"), "amizade": _amity(o, e.id), "respeito": o.v("respeito")})
		if _rng.randf() < p * dm * 0.5:
			sim._say(o, _line(data.entre_eles.avisa, o, {"nome": e.apelido}))
			sim.free._gesture(o.id, "gossip", 1.8, 0, e.id)
			o.add_rel(e.id, "amizade", 1.0)
			e.add_rel(o.id, "amizade", 3.0)
			s.warned = o.id
			return true
	return false


## Alt+Tab: a planilha volta para a tela e o rosto tenta acompanhar.
func hide(e: Employee) -> void:
	var s: Dictionary = use.get(e.id, {})
	if s.is_empty() or float(s.hidden) >= 0.0:
		return
	hidden += 1
	s.hidden = sim.abs_min + _rng.randf_range(3.0, 8.0)
	e.mente.fingindo_ate = maxf(float(e.mente.get("fingindo_ate", 0.0)), sim.abs_min + 5.0)
	e.add("estresse", 1.5)
	for id: String in s.with:
		if sim.by_id.has(id):
			sim.errands.drop(sim.by_id[id])
	s.with.clear()
	if not card.is_empty() and card.id == e.id and not card.get("done", false) and card.mode == "indo":
		card.mode = "trocou"
		card.since = sim.abs_min
		caught.emit(e.id)
	var d := (sim.boss.pos as Vector3).distance_to(e.pos)
	if d < 3.4 and not e.talking and _rng.randf() < 0.75:
		sim._say(e, _line(data.reacao.percebeu, e))
		sim.free._gesture(e.id, "startle", 1.1, 0, BOSS)


## A chefia olha em volta: tela aberta no campo de visão vira flagra.
func _look(dm: float) -> void:
	if not card.is_empty():
		_card_tick()
	if sim.boss.get("offsite", false):
		return
	var busy: String = card.id if not card.is_empty() and not card.done else ""      # uma tela de cada vez
	for id: String in use:
		var s: Dictionary = use[id]
		if s.saw or float(s.hidden) >= 0.0 or busy != "" and busy != id:
			continue
		var e: Employee = sim.by_id[id]
		if sees_screen(sim.boss.pos, e, float(data.ritmo.alcance)):
			s.view = float(s.view) + dm
			if float(s.view) >= float(data.ritmo.flagra):
				_spot(e, s)
				return
		else:
			s.view = 0.0


func _spot(e: Employee, s: Dictionary) -> void:
	var a := app(s.app)
	s.saw = true
	s.seen = sim.abs_min
	hits += 1
	catches.push_front({"dia": sim.day, "hora": sim.clock_text(), "quem": e.id, "app": s.app, "prova": false})
	if catches.size() > 60:
		catches.pop_back()
	e.mente.tela = {"app": s.app, "dia": sim.day, "min": sim.abs_min, "ha": roundi(sim.abs_min - float(s.since))}
	sim.goals.count("flagra", 1)
	card = {"id": e.id, "mode": "tela", "since": sim.abs_min, "app": s.app, "secret": _reveal(e, a), "result": "", "done": false}
	caught.emit(e.id)
	if float(s.alarm) == NONE and not e.talking:
		# Só agora sentiu alguém atrás.
		var bold := _rng.randf() > sim.formula(data.ritmo.esconde, {"medo": e.v("medo"), "grave": float(a.grave), "orgulho": e.t("orgulho"), "excessos": e.t("excessos")})
		s.alarm = FAR if bold else sim.abs_min + _rng.randf_range(1.2, 3.2)
		s.care = not bold
		sim.free._at(1.6, _notice_late.bind(e.id, bold))


func _notice_late(id: String, bold: bool) -> void:
	var e: Employee = sim.by_id.get(id)
	if e == null or not use.has(id) or e.talking or card.get("id", "") != id or card.done:
		return
	sim._say(e, _line(data.reacao.nem_ai if bold else data.reacao.susto, e))
	if not bold:
		sim.free._gesture(id, "startle", 1.2, 0, BOSS)
		sim.free.mood(id, "envergonhado", 5.0)


## O que estava na tela às vezes conta um segredo inteiro.
func _reveal(e: Employee, a: Dictionary) -> String:
	var want: String = a.get("segredo", "")
	if want == "":
		return ""
	for sc: Dictionary in e.segredos:
		var hit: bool = str(sc.id) == want or want == "caso" and str(sc.id).begins_with("caso_") or want == "fraude" and str(sc.id) in ["maquia_meta", "comissao_inflada"] or want == "banco" and str(sc.id) in ["honorario_por_fora", "testamento"]
		if hit and not str(sc.id) in e.segredos_conhecidos:
			e.segredos_conhecidos.append(str(sc.id))
			sim._feed("Você viu na tela de %s: %s" % [e.apelido, sc.texto], "social", e.id)
			return str(sc.texto)
	return ""


# ------------------------------------------------------------------ colegas em volta

func _passers(e: Employee, s: Dictionary, a: Dictionary) -> void:
	for o: Employee in sim.staff:
		if o == e or not o.present() or s.eyes.has(o.id) or o.id in s.with or not sees_screen(o.pos, e, float(data.ritmo.vista)):
			continue
		if at_desk(o) and _rng.randf() < 0.75:
			continue          # sentado de costas para o assunto
		s.eyes[o.id] = true
		if a.cat == "adulto":
			_disgust(o, e, false)
			return
		if _rng.randf() < 0.15 + float(a.grave) * 0.55:
			_talk_about(e, a, [o.id])
		if sim.free._idle(o) and s.with.is_empty() and float(a.mostra) > 0.2 and _rng.randf() < 0.25 + o.t("sociabilidade") * 0.3 and _amity(o, e.id) > 0.1:
			_join(o, e, s)
		return


## Joguinho só vira assunto quando já virou hábito no dia; coisa grave corre na hora.
func _talk_about(e: Employee, a: Dictionary, who: Array) -> void:
	var lover := _lover(e) if a.boato == "caso" else null
	if a.boato == "" or a.boato == "caso" and lover == null or tales >= int(data.ritmo.boatos_dia) or float(a.grave) < 0.3 and minutes(e) < float(data.ritmo.vicio_do_dia):
		return
	tales += 1
	sim.rumors.start(a.boato, e.id, {"sabem": who, "forca": 0.35 + float(a.grave) * 0.6, "x": a.x, "com": lover.id if lover != null else ""})


## Tela adulta aberta não é piada para todo mundo.
func _disgust(o: Employee, e: Employee, invited: bool) -> void:
	var shame := o.t("etica") * 0.6 + o.t("empatia") * 0.2 - o.t("excessos") * 0.5 + (0.25 if invited else 0.0)
	_talk_about(e, app("adulto"), [o.id])
	if shame < 0.25:
		sim._say(o, _line(data.entre_eles.vendo.adulto, o, {"nome": e.apelido}))
		sim.free._gesture(o.id, "laugh", 2.4, 0, e.id)
		return
	sim._say(o, _line(data.entre_eles.nojo if shame > 0.5 else data.entre_eles.adulto_visto, o, {"nome": e.apelido}))
	sim.free._gesture(o.id, "annoyed", 2.2, 0, e.id)
	sim.free.mood(e.id, "envergonhado", 9.0)
	o.add_rel(e.id, "amizade", -9.0 - shame * 8.0)
	o.add("humor", -4)
	e.add("estresse", 6)
	if use.has(e.id):
		close(e)
	if _rng.randf() < shame * 0.6:
		sim.report.queixas += 1
		o.mente.queixa_tela = {"dia": sim.day, "sobre": e.id}
		sim._feed("%s foi ao RH reclamar do que viu na tela de %s." % [o.apelido, e.apelido], "ruim", o.id)


## "Vem ver isso!": o vizinho levanta, para atrás da cadeira e assiste junto.
func _call_over(e: Employee, s: Dictionary) -> void:
	var best: Employee = null
	var top := 0.0
	for o: Employee in sim.staff:
		if o == e or not sim.free._idle(o) or o.pos.distance_to(e.pos) > 7.5 or sim.errands.busy(o) or sim.layout.room_at(o.pos) != sim.layout.room_at(e.pos):
			continue
		var w := 0.4 + _amity(e, o.id) + o.t("sociabilidade") * 0.4 - o.pos.distance_to(e.pos) * 0.05 + _rng.randf() * 0.3
		if w > top:
			top = w
			best = o
	if best == null:
		return
	sim._say(e, _line(data.entre_eles.chama, e, {"nome": best.apelido}))
	sim.free._gesture(e.id, "gossip", 1.6, 0, best.id)
	_join(best, e, s)


func _join(o: Employee, e: Employee, s: Dictionary) -> void:
	if s.with.size() >= 2 or sim.errands.give(o, {"id": "ver_tela", "nome": "vendo a tela de " + e.apelido, "alvo": e.id, "passos": [{"faz": "tela", "min": _rng.randf_range(float(data.ritmo.assistir[0]), float(data.ritmo.assistir[1]))}]}) != "":
		return
	s.with.append(o.id)
	s.eyes[o.id] = true
	s.until = maxf(float(s.until), sim.abs_min + 5.0)


## Chamado pela tarefa quando o colega chegou atrás da cadeira. Falso: não tem mais o que ver.
func arrived(o: Employee, host: String) -> bool:
	var e: Employee = sim.by_id.get(host)
	var s: Dictionary = use.get(host, {})
	if e == null or s.is_empty() or float(s.hidden) >= 0.0 or not at_desk(e):
		return false
	var to := e.pos + _fwd(e) * 0.6 - o.pos
	o.yaw = atan2(to.x, to.z)
	o.pose = "em_pe"
	if app(s.app).cat == "adulto":
		_disgust(o, e, true)
		return use.has(host)
	return true


## Um comentário de quem assiste, de vez em quando.
func watch(o: Employee, host: String, dm: float) -> bool:
	var e: Employee = sim.by_id.get(host)
	var s: Dictionary = use.get(host, {})
	if e == null or s.is_empty() or float(s.hidden) >= 0.0:
		return false
	o.add("humor", 0.5 * dm)
	o.add_rel(host, "amizade", 0.5 * dm)
	e.add_rel(o.id, "amizade", 0.5 * dm)
	if o.fala == "" and e.fala == "" and _rng.randf() < 0.45 * dm:
		var a := app(s.app)
		sim._say(o, _line(_bank(data.entre_eles.vendo, a), o, {"nome": e.apelido}))
		if a.cat in ["video", "redes", "jogos", "atalho", "paquera"] and _rng.randf() < 0.6:
			sim.free._gesture(o.id, "laugh", 2.2, 0, host)
			if _rng.randf() < 0.6:
				sim.free._gesture(e.id, "laugh", 2.2, 0, o.id, Vector3.INF, 0.4)
	return true


func left(o: Employee, host: String) -> void:
	var s: Dictionary = use.get(host, {})
	if not s.is_empty():
		s.with.erase(o.id)
	if s.is_empty():
		return
	var a := app(s.app)
	if _rng.randf() < 0.25:
		_talk_about(sim.by_id[host], a, [o.id])


# ------------------------------------------------------------------ o que sai da tela

func _shout(e: Employee, key: String) -> void:
	sim._say(e, _line(data.entre_eles[key], e))
	var glad := key in ["ganhou", "recorde", "gol"]
	sim.free._gesture(e.id, "jump" if glad and e.t("sociabilidade") > 0.45 else ("clap" if glad else "facepalm"), 2.0, 0)
	sim.free.mood(e.id, "eufórico" if glad else "irritado", 6.0)
	for o: Employee in sim.staff:
		if o != e and sim.free.reachable(o) and o.pos.distance_to(e.pos) < 6.0 and sim.free.visual(o.id).is_empty() and _rng.randf() < 0.4:
			sim.free._gesture(o.id, "laugh" if o.v("humor") > 0.45 else "annoyed", 1.8, 0, e.id, Vector3.INF, 0.5)


func _settle(e: Employee, s: Dictionary, length: float) -> void:
	var net := 0
	if s.app == "aposta" and int(s.play.step) > 2:
		PcGames.advance(s.play, length)
		net = int(s.play.net)
	else:
		net = 90 + _rng.randi() % 500 if _rng.randf() < float(data.ritmo.ganha) else -(15 + _rng.randi() % 95)
	net += int(s.get("jackpot", 0))
	var m: Dictionary = e.mente.get("aposta", {"saldo": 0, "vicio": 0.0, "pediu": 0})
	m.saldo = int(m.saldo) + net
	m.vicio = clampf(float(m.vicio) + 0.03 + (0.03 if net > 0 else 0.015) + e.t("excessos") * 0.02, 0.0, 1.0)
	e.mente.aposta = m
	e.add("humor", 9 if net > 120 else (3 if net > 0 else -5))
	e.add("estresse", -4 if net > 0 else 6)
	if net < -70 and not s.shout and not e.talking:
		_shout(e, "perdeu")


func _record(e: Employee, s: Dictionary, length: float) -> void:
	var p: Dictionary = s.play
	var top := int(p.best)
	if int(p.step) == 0:      # ninguém olhou a partida: um resultado plausível
		top = {"cobrinha": 40 + _rng.randi() % 26 * 10, "blocos": 400 + _rng.randi() % 60 * 100, "minas": 60 + _rng.randi() % 260, "paciencia": 40 + _rng.randi() % 60 * 5}[s.app]
	var mine: Dictionary = e.mente.get("recordes", {})
	var floor_best := best(s.app)
	if top > int(mine.get(s.app, 0)):
		mine[s.app] = top
		e.mente.recordes = mine
		if top > int(floor_best.pontos) and floor_best.quem != "" and length > 4.0:
			_shout(e, "recorde")
			sim._feed("%s passou %s em %s: %d pontos." % [e.apelido, sim.by_id[floor_best.quem].apelido if floor_best.quem != e.id else "o próprio recorde", app(s.app).nome, top], "social", e.id)


## Recorde do andar num jogo: {quem, pontos}.
func best(id: String) -> Dictionary:
	var out := {"quem": "", "pontos": 0}
	for e: Employee in sim.staff:
		var n := int(e.mente.get("recordes", {}).get(id, 0))
		if n > int(out.pontos):
			out = {"quem": e.id, "pontos": n}
	return out


func _robot_blunder(e: Employee) -> void:
	sim.reputacao = maxf(0.0, sim.reputacao - 1.2)
	sim._feed("O cliente recebeu um texto de %s que começa com 'Claro! Segue uma versão mais cansada'." % e.apelido, "ruim", e.id)
	e.add("estresse", 8)
	sim.rumors.start("robo", e.id, {"sabem": [e.id], "forca": 0.7})


func infect(e: Employee, by: String) -> void:
	use.erase(e.id)
	ills[e.id] = {"since": sim.abs_min, "until": sim.abs_min + float(data.ritmo.virus_dura), "by": by, "called": false}
	e.add("estresse", 12)
	_shout(e, "virus")
	sim.free.burst.emit("virus", e.pos + _fwd(e) * 0.6 + Vector3.UP, "")
	sim._feed("O computador de %s pegou vírus. A tela não para de abrir janela." % e.apelido, "ruim", e.id)


## A pessoa de TI levanta e vai limpar. Sem TI, o susto passa sozinho.
func _sick(e: Employee) -> void:
	var ill: Dictionary = ills[e.id]
	if not ill.called and sim.abs_min - float(ill.since) > 3.0:
		ill.called = true
		for o: Employee in sim.staff:
			if o != e and _tech(o) and sim.free._idle(o) and not sim.errands.busy(o):
				sim.errands.give(o, {"id": "limpar_pc", "nome": "limpando o computador de " + e.apelido, "alvo": e.id, "passos": [{"faz": "tela", "min": 7.0}]})
				break
	if sim.abs_min > float(ill.until):
		cure(e, null)
	elif e.fala == "" and not e.talking and _rng.randf() < 0.004:
		sim._say(e, _line(data.entre_eles.virus, e))


func cure(e: Employee, by: Employee) -> void:
	ills.erase(e.id)
	_next[e.id] = sim.abs_min + float(data.ritmo.quieto)
	if by != null:
		sim._say(by, _line(data.entre_eles.ti_resolve, by))
		e.add_rel(by.id, "amizade", 5.0)
		sim._feed("%s limpou o computador de %s." % [by.apelido, e.apelido], "bom", by.id)


# ------------------------------------------------------------------ futebol da tarde

## O jogo do dia: começa às 14h30, um minuto de jogo por minuto de bola.
func game_now() -> Dictionary:
	if _game.is_empty():
		var names: Array = DB.details.get("times", []).map(func(t: Dictionary) -> String: return t.nome)
		var i := _rng.randi() % names.size()
		var j := (i + 1 + _rng.randi() % (names.size() - 1)) % names.size()
		var goals: Array = []
		for k in _rng.randi() % 6:
			goals.append([4 + _rng.randi() % 86, _rng.randi() % 2])
		goals.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		_game = {"casa": names[i], "fora": names[j], "lances": goals, "feitos": 0, "gols": [0, 0], "minuto": 0, "fim": true, "gol_em": NONE, "grito": false}
	var m := int((sim.hour - 14.5) * 60.0)
	_game.minuto = clampi(m, 0, 90)
	_game.fim = m < 0 or m > 90
	_game.grito = sim.abs_min - float(_game.gol_em) < 2.0
	return _game


func _football() -> void:
	var g := game_now()
	while int(g.feitos) < g.lances.size() and int(g.lances[g.feitos][0]) <= int(g.minuto) and not g.fim:
		var side: int = g.lances[g.feitos][1]
		g.feitos += 1
		g.gols[side] += 1
		g.gol_em = sim.abs_min
		for id: String in use:
			if use[id].app != "futebol" or float(use[id].hidden) >= 0.0:
				continue
			var e: Employee = sim.by_id[id]
			var team: String = e.vida.get("time", "")
			_shout(e, "sofre_gol" if team == (g.fora if side == 0 else g.casa) else "gol")


# ------------------------------------------------------------------ o que a chefia faz

func _card_tick() -> void:
	var e: Employee = sim.by_id.get(card.id)
	if e == null or e.gone():
		card = {}
		return
	var d := (sim.boss.pos as Vector3).distance_to(e.pos)
	match str(card.mode):
		"indo":
			if not at_desk(e) or not sim.boss.moving and d > 3.0 and sim.abs_min - float(card.since) > 1.0:
				card = {}
			elif not sim.boss.moving and d < 2.4:
				var fwd := e.pos + _fwd(e) * 0.6 - (sim.boss.pos as Vector3)
				sim.boss.yaw = atan2(fwd.x, fwd.z)
				if on(e).is_empty() and sim.abs_min - float(card.since) > 0.4:
					card.mode = "trabalha" if not use.has(e.id) else "trocou"
					card.since = sim.abs_min
					caught.emit(e.id)
		"junto":
			if sim.abs_min >= float(card.until):
				_joined_end(e)
		_:
			if d > 5.0 or card.get("done", false) and sim.abs_min - float(card.since) > 5.0 or sim.abs_min - float(card.since) > 40.0:
				card = {}


## Vai de fininho até atrás da cadeira. Devolve "" ou por que não dá.
func peek(id: String) -> String:
	var e: Employee = sim.by_id.get(id)
	if e == null or not at_desk(e):
		return "A pessoa não está no computador."
	if sim.boss.get("offsite", false) or sim.boss.talking or not sim.boss.task.is_empty() and sim.boss.task.has("acao"):
		return "Termine o que está fazendo."
	card = {"id": id, "mode": "indo", "since": sim.abs_min, "app": "", "secret": "", "result": "", "done": false}
	if sees_screen(sim.boss.pos, e, 2.6):
		return ""
	sim.boss_walk_to(view_spot(e))
	sim.boss.pose = "esgueirar"
	return ""


## Opções diante da tela, conforme o que ela mostra e quem é a pessoa.
func options() -> Array:
	if card.is_empty() or card.done or card.mode in ["indo", "junto"]:
		return []
	var ids: Array = ["historico", "piada", "bronca", "fingir"]
	if card.mode == "trabalha":
		ids = ["historico", "elogiar", "fingir"]
	elif card.mode == "tela":
		match str(app(card.app).cat):
			"adulto": ids = ["fingir", "piada", "explicar", "bronca", "print", "anunciar", "advertir"]
			"apostas": ids = ["ajudar", "piada", "bronca", "juntar", "print", "cabo", "advertir"] if card.app != "bolao" else ["juntar", "piada", "fingir", "bronca", "cabo"]
			"vagas": ids = ["segurar", "fingir", "piada", "explicar", "bronca", "anunciar"]
			"freela": ids = ["comissao", "fingir", "explicar", "bronca", "print", "advertir"]
			"espia", "fraude": ids = ["explicar", "print", "bronca", "advertir", "fingir"]
			"conversa": ids = ["ler", "fingir", "piada", "explicar", "bronca", "anunciar"]
			_: ids = ["juntar", "piada", "fingir", "explicar", "bronca", "cabo", "anunciar"]
	return ids.map(func(id: String) -> Dictionary: return {"id": id, "nome": data.chefia[id].nome, "dica": data.chefia[id].dica})


func act(option: String) -> String:
	var e: Employee = sim.by_id.get(card.get("id", ""))
	if e == null or card.get("done", false) or not options().any(func(o: Dictionary) -> bool: return o.id == option):
		return "Tarde demais."
	var s: Dictionary = use.get(e.id, {})
	var a: Dictionary = app(card.app) if card.app != "" else {}
	var post := NpcMind.posture(e, sim.day)
	var words: Variant = data.fala_chefia.get(option, [])
	if words is Dictionary:
		words = words.get(a.get("cat", "_"), words["_"])
	if not words.is_empty():
		sim._boss_say(_line(words, e, {"nome": e.apelido, "app": a.get("nome", "")}))
	card.done = true
	card.since = sim.abs_min
	call("_do_" + option, e, s, a, post)
	return ""


func _end(e: Employee, key: String, result: String, mood := "", quiet := false) -> void:
	card.result = result
	sim.free._at(1.3, _answer.bind(e.id, key, mood))
	if quiet:
		e.mente.quieto_tela = sim.abs_min + float(data.ritmo.quieto) * (0.5 + e.v("medo") + e.t("disciplina") * 0.5)
	if quiet and use.has(e.id):
		close(e)


func _answer(id: String, key: String, mood: String) -> void:
	var e: Employee = sim.by_id.get(id)
	if e == null or not e.present():
		return
	var bank: Array = data.reacao.get(key, [])
	if key.begins_with("desculpa/") or key.begins_with("confessa/"):
		var part := key.split("/")
		bank = data[part[0]].get(part[1], data[part[0]]["_"])
	sim._say(e, _line(bank, e))
	if mood != "":
		sim.free.mood(id, mood, 9.0)


func _eyes(e: Employee) -> Array:
	return sim.perception.gather(sim.layout, sim.staff, e.pos, e.id).keys()


func _do_fingir(e: Employee, _s: Dictionary, _a: Dictionary, _post: Dictionary) -> void:
	e.add("simpatia", 3)
	e.add("respeito", -3)
	_end(e, "fingiu", "Você passou reto. A pessoa sabe que você viu.")


func _do_elogiar(e: Employee, _s: Dictionary, _a: Dictionary, _post: Dictionary) -> void:
	sim.boss_act(e.id, "elogiar")
	card.result = "Estava trabalhando de verdade."


func _do_piada(e: Employee, s: Dictionary, _a: Dictionary, post: Dictionary) -> void:
	var good: bool = e.v("simpatia") * 0.7 + e.v("humor") * 0.4 - post.raiva * 0.7 > 0.42
	e.add("simpatia", 5 if good else -2)
	e.add("humor", 6 if good else -3)
	e.add("medo", -2 if good else 2)
	sim.free._gesture(e.id, "laugh" if good else "annoyed", 2.2, 0, BOSS, Vector3.INF, 1.0)
	_end(e, "riu" if good else "sem_graca", "Riu, fechou e voltou a trabalhar." if good else "Fechou a tela sem rir.", "", true)
	s.clear()


func _do_explicar(e: Employee, _s: Dictionary, a: Dictionary, post: Dictionary) -> void:
	var honest: bool = e.t("etica") * 0.6 + post.confia * 0.6 + _rng.randf() * 0.3 > 0.72
	e.add("medo", 3)
	e.add("respeito", 2)
	e.mente.tela.mentiu = not honest
	if honest:
		e.add("simpatia", 1)
	NpcMind.remember(e, sim.day, sim.abs_min, "tela", -0.12, 0.5)
	_end(e, ("confessa/" if honest else "desculpa/") + str(a.cat), "Contou a verdade." if honest else "Deu uma desculpa. Você decide se acredita.", "envergonhado", true)


func _do_bronca(e: Employee, _s: Dictionary, _a: Dictionary, post: Dictionary) -> void:
	var back: bool = e.t("orgulho") * 0.45 + e.t("temperamento") * 0.45 + post.raiva * 0.4 - e.v("medo") * 0.6 > 0.42
	e.add("medo", 5)
	e.add("simpatia", -6)
	e.add("respeito", 3 if not back else -2)
	e.add("estresse", 6)
	e.acelera_ate = sim.abs_min + 60.0
	NpcMind.remember(e, sim.day, sim.abs_min, "bronca", -0.35, 0.8, not _eyes(e).is_empty())
	sim.rumors.start("cagueta_chefe", e.id, {"sabem": _eyes(e), "forca": 0.5})
	if back:
		sim.brawls.simmer(e)
	sim.free._gesture(BOSS, "argue", 2.4, 1, e.id)
	_end(e, "retruca" if back else "obedece", "Respondeu na sua cara e voltou a trabalhar com raiva." if back else "Fechou e vai render mais por uma hora.", "irritado" if back else "envergonhado", true)


func _do_juntar(e: Employee, s: Dictionary, _a: Dictionary, _post: Dictionary) -> void:
	if s.is_empty():
		card.result = "A tela já fechou."
		return
	card.mode = "junto"
	card.done = false
	card.until = sim.abs_min + 6.0
	s.until = card.until + 2.0
	s.with.append(BOSS)
	s.alarm = FAR
	card.result = "Vocês estão vendo juntos."
	sim.free._at(1.2, _answer.bind(e.id, "juntou", "alegre"))
	sim.free._gesture(e.id, "laugh", 2.4, 0, BOSS, Vector3.INF, 3.0)


func _joined_end(e: Employee) -> void:
	var s: Dictionary = use.get(e.id, {})
	if not s.is_empty():
		s.with.erase(BOSS)
	e.add("simpatia", 8)
	e.add("humor", 9)
	e.add("medo", -5)
	e.add("respeito", -2)
	sim.estilo = minf(100.0, sim.estilo + 1.5)
	var eyes := _eyes(e)
	if not eyes.is_empty():
		sim.rumors.start("chefe_jogando", BOSS, {"sabem": eyes, "forca": 0.6, "com": e.id, "x": app(card.app).x if app(card.app).x != "" else "coisa pessoal"})
	card.mode = "tela"
	card.done = true
	card.since = sim.abs_min
	_end(e, "fim_junto", "Seis minutos bem gastos. O andar inteiro viu.", "alegre", true)


func _do_print(e: Employee, _s: Dictionary, _a: Dictionary, _post: Dictionary) -> void:
	for c: Dictionary in catches:
		if c.quem == e.id and c.app == card.app:
			c.prova = true
			break
	e.add("medo", 9)
	e.add("simpatia", -7)
	e.add("estresse", 8)
	sim.free.burst.emit("foto", (sim.boss.pos as Vector3) + Vector3.UP * 1.4, "CLIC!")
	sim.free._gesture(BOSS, "film", 1.8, 0, e.id)
	_end(e, "foto", "Você tem uma prova. Ela vale numa advertência ou numa justa causa.", "preocupado", true)


func _do_cabo(e: Employee, s: Dictionary, a: Dictionary, _post: Dictionary) -> void:
	off[e.id] = sim.abs_min + 6.0
	sim.free.burst.emit("cabo", e.pos + _fwd(e) * 0.6 + Vector3.UP, "PUF!")
	sim.free._gesture(e.id, "stagger" if a.cat == "jogos" else "startle", 1.6, 0, BOSS)
	e.add("humor", -8)
	e.add("simpatia", -5)
	e.add("medo", 4)
	for id: String in _eyes(e):
		if _rng.randf() < 0.6 and sim.free.visual(id).is_empty():
			sim.free._gesture(id, "laugh", 2.0, 0, e.id, Vector3.INF, 0.5)
	s.play = {}
	use.erase(e.id)
	_end(e, "cabo", "Tela preta. O que não estava salvo foi embora.", "irritado", true)


func _do_anunciar(e: Employee, _s: Dictionary, a: Dictionary, _post: Dictionary) -> void:
	var eyes := _eyes(e)
	var grave := float(a.grave)
	sim.free._gesture(BOSS, "shout", 2.0, 0, e.id)
	for id: String in eyes:
		sim.free._gesture(id, "laugh" if _rng.randf() < 0.7 - grave * 0.3 else "facepalm", 2.2, 0, e.id, Vector3.INF, 0.6)
	e.add("humor", -12)
	e.add("simpatia", -10)
	e.add("medo", 5)
	e.add("estresse", 10)
	NpcMind.remember(e, sim.day, sim.abs_min, "humilhar", -0.75, 1.0, true)
	tales = 0          # a chefia anunciou: vira assunto de qualquer jeito
	_talk_about(e, a, eyes)
	sim.estilo = maxf(-100.0, sim.estilo - 3.0)
	if _rng.randf() < 0.25 + e.t("orgulho") * 0.35:
		e.queixas += 1
		sim.report.queixas += 1
		sim._feed("%s registrou no RH que você expôs a tela dele(a) para o andar.".replace("dele(a)", "dela" if e.sexo == "f" else "dele") % e.apelido, "ruim", e.id)
	_end(e, "anunciado", "O andar inteiro sabe. E não vai esquecer.", "envergonhado", true)


func _do_advertir(e: Employee, _s: Dictionary, a: Dictionary, _post: Dictionary) -> void:
	var n := sim.hr.warn(e, "uso do computador (%s)" % a.nome)
	_end(e, "advertido", "Advertência nº %d em 30 dias." % n, "irritado", true)


func _do_ajudar(e: Employee, _s: Dictionary, _a: Dictionary, post: Dictionary) -> void:
	var m: Dictionary = e.mente.get("aposta", {"saldo": 0, "vicio": 0.0, "pediu": 0})
	var yes: bool = post.confia + float(m.vicio) * 0.4 + e.v("estresse") * 0.2 - e.t("orgulho") * 0.35 > 0.3
	if yes:
		m.vicio = maxf(0.0, float(m.vicio) * 0.35)
		m.ajuda = sim.day
		e.mente.aposta = m
		e.add("simpatia", 10)
		e.add("satisfacao", 5)
		e.add("estresse", -10)
		if "divida_apostas" in e.segredos_conhecidos and not "divida_apostas" in e.segredos_resolvidos:
			e.segredos_resolvidos.append("divida_apostas")
			e.lembrar(sim.day, "Você ajudou a parar de apostar.")
		sim.free._gesture(e.id, "cry", 3.0, 0, BOSS, Vector3.INF, 1.0)
	_end(e, "aceita_ajuda" if yes else "nega_ajuda", "Aceitou ajuda. A vontade de apostar caiu bastante." if yes else "Ainda não quer falar disso.", "triste" if yes else "", true)


## O que mais falta para a pessoa ficar: dinheiro, respeito, futuro ou folga.
func missing(e: Employee, post: Dictionary) -> String:
	var needs := {"dinheiro": clampf((4600.0 - e.salario) / 3000.0, 0.0, 1.0) + 0.25, "respeito": post.raiva + post.humilhado, "futuro": e.t("ambicao") * 0.75, "folga": e.v("estresse") * 0.9}
	return needs.keys().reduce(func(x: String, y: String) -> String: return x if needs[x] >= needs[y] else y)


func _do_segurar(e: Employee, _s: Dictionary, _a: Dictionary, post: Dictionary) -> void:
	var want := missing(e, post)
	e.mente.falta = {"o_que": want, "dia": sim.day}
	e.mente.saida = maxf(0.0, float(e.mente.get("saida", 0.0)) - 0.3)
	e.add("simpatia", 6)
	e.add("respeito", 5)
	_end(e, "falta_" + want, {"dinheiro": "Quer aumento. Agora você sabe.", "respeito": "Quer ser tratad(a) com respeito.", "futuro": "Quer crescer: promoção ou curso.", "folga": "Quer descansar: folga ou menos pressão."}[want].replace("(a)", "a" if e.sexo == "f" else "o"), "", true)


func _do_comissao(e: Employee, s: Dictionary, a: Dictionary, _post: Dictionary) -> void:
	var job: Array = a.itens[int(s.get("item", 0)) % a.itens.size()]
	var yes: bool = (1.0 - e.t("etica")) * 0.5 + e.v("medo") * 0.5 + _rng.randf() * 0.3 > 0.5
	if yes:
		var cut := float(job[2]) * 0.3
		sim.money += cut
		e.add("respeito", -4)
		sim._feed("Você ficou com R$ %d do bico de %s." % [roundi(cut), e.apelido], "bom", e.id)
	else:
		e.add("simpatia", -4)
	_end(e, "topa_dividir" if yes else "nao_divide", "Dividiu. E agora sabe do que você é capaz." if yes else "Fechou o arquivo e não dividiu nada.", "", not yes)


## Ler por cima do ombro: o grupo da firma conta o que anda circulando.
func _do_ler(e: Employee, s: Dictionary, _a: Dictionary, _post: Dictionary) -> void:
	var news := 0
	for id: int in s.get("boatos", []):
		var r := sim.rumors.by_id(id)
		if not r.is_empty() and not r.chefe:
			sim.rumors.tell_boss(r)
			news += 1
			sim._feed("No grupo sem você: %s." % str(sim.rumors.type(r).nome).format({"sobre": sim.rumors._name(r.sobre), "com": sim.rumors._name(r.com)}), "social", e.id)
	card.result = "Você leu a conversa. %s" % ("Tem novidade no Rádio Corredor." if news else "Falam de você. Nada que dê processo.")
	e.add("medo", 4)
	e.add("simpatia", -4)
	_end(e, "susto", card.result, "envergonhado", true)


func _do_historico(e: Employee, _s: Dictionary, _a: Dictionary, _post: Dictionary) -> void:
	var mine: Dictionary = spent.get(e.id, {})
	var top := ""
	for id: String in mine:
		if top == "" or float(mine[id]) > float(mine[top]):
			top = id
	if top == "" or float(mine[top]) < 1.5:
		e.add("simpatia", -5)
		e.add("satisfacao", -3)
		_end(e, "historico_limpo", "Nada. Só trabalho. Ficou um clima ruim.", "irritado")
		return
	var a := app(top)
	card.app = top
	e.add("medo", 6)
	e.add("simpatia", -5)
	e.mente.tela = {"app": top, "dia": sim.day, "min": sim.abs_min, "ha": roundi(mine[top])}
	catches.push_front({"dia": sim.day, "hora": sim.clock_text(), "quem": e.id, "app": top, "prova": true})
	_reveal(e, a)
	_end(e, "historico_sujo", "%s: %d minutos hoje." % [a.nome, roundi(mine[top])], "envergonhado", true)


## Pedido feito em conversa: "fecha isso", "me mostra o histórico", "posso jogar também?".
func asked(e: Employee, what: String) -> void:
	var s: Dictionary = use.get(e.id, {})
	match what:
		"fechar":
			e.add("medo", 1)
			scolded(e)
		"mostrar":
			var mine: Dictionary = spent.get(e.id, {})
			var top: String = s.get("app", "")
			for id: String in mine:
				if top == "" or float(mine[id]) > float(mine.get(top, 0.0)):
					top = id
			if top == "":
				return
			e.add("estresse", 4)
			e.mente.tela = {"app": top, "dia": sim.day, "min": sim.abs_min, "ha": roundi(mine.get(top, 0.0))}
			_reveal(e, app(top))
			scolded(e)
		"juntar":
			if s.is_empty():
				s = open(e, "cobrinha" if e.t("disciplina") > 0.4 else "blocos", 30.0)
			card = {"id": e.id, "mode": "tela", "since": sim.abs_min, "app": s.app, "secret": "", "result": "", "done": false}
			_do_juntar(e, s, app(s.app), {})


## Bronca ou ordem dada por outro caminho (conversa, menu): fecha a tela e sossega um tempo.
func scolded(e: Employee) -> void:
	if use.has(e.id):
		close(e)
	e.mente.quieto_tela = sim.abs_min + float(data.ritmo.quieto) * (0.4 + e.v("medo") * 0.8)


# ------------------------------------------------------------------ rede da firma

func block(cat: String, yes: bool) -> void:
	if yes == (cat in blocked):
		return
	var a: Array = data.categorias[cat]
	if not yes:
		blocked.erase(cat)
		sim._feed(str(data.politica.liberar).format({"app": a[0]}), "info")
		return
	blocked.append(cat)
	sim._feed(str(data.politica.bloquear).format({"app": a[0]}), "info")
	var told_one := false
	for e: Employee in sim.active_staff():
		var used := false
		for id: String in spent.get(e.id, {}):
			used = used or app(id).cat == cat
		if used or _rng.randf() < 0.3:
			e.add("satisfacao", float(a[1]))
			e.add("simpatia", float(a[1]) * 0.7)
		if use.has(e.id) and app(use[e.id].app).cat == cat:
			close(e)
			if not told_one and e.present():
				told_one = true
				sim._say(e, _line(data.entre_eles.bloqueou, e, {"app": a[0]}))


func monitor(yes: bool, tell := false) -> void:
	if watching == yes and told == tell:
		return
	watching = yes
	told = yes and tell
	sim._feed(data.politica.desligar if not yes else (data.politica.aviso if tell else data.politica.secreto), "info")
	if yes and tell:
		for e: Employee in sim.active_staff():
			e.add("satisfacao", -2.0 - e.t("orgulho") * 2.0)
			e.add("medo", 4)


func _leaked() -> void:
	told = true
	sim._feed(data.politica.vazou, "ruim")
	var all: Array = []
	for e: Employee in sim.active_staff():
		all.append(e.id)
		e.add("simpatia", -5.0 - e.t("orgulho") * 6.0)
		e.add("respeito", -5)
		e.add("satisfacao", -4)
	sim.rumors.start("chefe_espia", BOSS, {"sabem": all.slice(0, 5), "forca": 0.9})


## Recado da chefia que salta na tela de quem está sendo vigiado. Devolve o que aconteceu.
func popup(id: String) -> String:
	var e: Employee = sim.by_id.get(id)
	if e == null or not at_desk(e):
		return "Não tem ninguém nessa mesa agora."
	if float(e.mente.get("recado_tela", NONE)) > sim.abs_min:
		return "%s acabou de receber um recado seu." % e.apelido
	e.mente.recado_tela = sim.abs_min + 12.0
	pops[id] = sim.abs_min + 6.0
	var s := on(e)
	sim.free._gesture(id, "startle", 1.4, 0, BOSS)
	if not told:
		told = true          # o recado entrega o segredo
		sim.rumors.start("chefe_espia", BOSS, {"sabem": [id], "forca": 0.8})
	if s.is_empty():
		e.add("estresse", 5)
		e.add("simpatia", -5)
		sim.free._at(1.5, func() -> void: sim._say(e, _line(data.reacao.recado_a_toa, e)))
		return "%s estava trabalhando. Levou um susto à toa." % e.apelido
	var a := app(s.app)
	catches.push_front({"dia": sim.day, "hora": sim.clock_text(), "quem": id, "app": s.app, "prova": true})
	e.mente.tela = {"app": s.app, "dia": sim.day, "min": sim.abs_min, "ha": roundi(sim.abs_min - float(s.since))}
	sim.goals.count("flagra", 1)
	_reveal(e, a)
	e.add("medo", 8)
	e.add("simpatia", -4)
	e.add("estresse", 7)
	scolded(e)
	sim.free.mood(id, "envergonhado", 8.0)
	sim.free._at(1.5, func() -> void: sim._say(e, _line(data.reacao.recado, e)))
	return "%s pulou na cadeira e fechou %s." % [e.apelido, a.nome]


## Provas guardadas contra a pessoa nos últimos 30 dias. Site adulto e fraude valem por duas.
func proofs(e: Employee) -> int:
	var n := 0
	for c: Dictionary in catches:
		if c.quem == e.id and c.prova and sim.day - int(c.dia) <= 30:
			n += 2 if float(app(c.app).grave) >= 0.8 else 1
	return n


## Linha por pessoa para o painel "Telas da equipe".
func rows() -> Array:
	var out: Array = []
	for e: Employee in sim.active_staff():
		if e.mesa == "":
			continue
		var s := on(e)
		out.append({"id": e.id, "nome": e.apelido, "mesa": at_desk(e), "app": s.get("app", ""), "fora": minutes(e), "trabalho": e.trabalho_min_hoje, "virus": ills.has(e.id)})
	return out


# ------------------------------------------------------------------ o que aparece no monitor

func _write_chat(e: Employee, s: Dictionary, a: Dictionary) -> void:
	var bank: Dictionary = a.itens
	if s.app == "caso":
		var o := _lover(e)
		if o == null:
			return
		s.who = [o.apelido]
		s.title = o.apelido + " (NÃO ABRIR)"
		for i in 7:
			var pool: Array = bank.meio if i in [1, 2, 4, 5] else (bank.abre if i == 0 else (bank.chefe if i == 3 else bank.fim))
			s.talk.append([[e.apelido, o.apelido][i % 2], pool[(int(s.seed) + i) % pool.size()]])
		return
	var pals: Array = sim.staff.filter(func(o: Employee) -> bool: return o != e and not o.gone() and o.status != "hospital" and _amity(e, o.id) > -0.15)
	pals.sort_custom(func(x: Employee, y: Employee) -> bool: return _amity(e, x.id) > _amity(e, y.id))
	pals = pals.slice(0, 4)
	if pals.is_empty():
		return
	s.title = bank.grupo[int(s.seed) % bank.grupo.size()]
	s.who = [s.title] + pals.map(func(o: Employee) -> String: return o.apelido)
	var voice := func(i: int) -> Employee: return pals[(int(s.seed) + i) % pals.size()]
	s.talk.append([voice.call(0).apelido, bank.abre[int(s.seed) % bank.abre.size()]])
	var teller: Employee = null
	for r: Dictionary in sim.rumors.list:
		if r.sobre == e.id or pals.any(func(o: Employee) -> bool: return o.id == r.sobre):
			continue
		var knows: Array = ([e] + pals).filter(func(o: Employee) -> bool: return r.sabem.has(o.id))
		if knows.is_empty():
			continue
		teller = knows[0]
		var line := sim.rumors._line(sim.rumors.type(r).abre.filter(func(x: String) -> bool: return not x.contains("{nome}")), r, teller.id, e.id)
		if line == "":
			continue
		s.talk.append([teller.apelido, line])
		s.boatos.append(r.id)
		for o: Employee in [e] + pals:
			sim.rumors.learn(o, r, teller.id, _rng.randf() < 0.8)
		if s.boatos.size() >= 2:
			break
	for i in 3:
		s.talk.append([voice.call(i + 1).apelido if i != 1 else e.apelido, bank.meio[(int(s.seed) / 7 + i * 3) % bank.meio.size()]])
	s.talk.append([voice.call(2).apelido, bank.chefe[int(s.seed) % bank.chefe.size()]])
	s.talk.append([e.apelido, bank.fim[(int(s.seed) / 3) % bank.fim.size()]])


func _peers(e: Employee, n: int) -> Array:
	var out: Array = []
	for o: Employee in sim.staff:
		if o != e and not o.gone() and out.size() < n:
			out.append(o.apelido)
	return out


## Quadro que o monitor desenha. {} quando a tela é a do trabalho.
func frame(e: Employee) -> Dictionary:
	if off.has(e.id):
		return {"mode": 0}
	if float(pops.get(e.id, NONE)) > sim.abs_min:
		return {"layout": "web/recado", "id": "recado", "tela": "recado", "app": "Recado", "url": "", "user": e.apelido, "seed": 0, "item": 0, "clock": sim.abs_min, "auxiliary": false, "variant": 0}
	var out := {"layout": "web/virus", "id": "virus", "tela": "virus", "app": "Socorro", "url": "", "user": e.apelido, "job": e.cargo, "auxiliary": false, "variant": 0}
	if ills.has(e.id):
		out.merge({"virus": true, "janelas": data.virus.janelas, "seed": hash(e.id), "clock": sim.abs_min - float(ills[e.id].since)}, true)
		return out
	var s := on(e)
	if s.is_empty():
		return {}
	var a := app(s.app)
	var t := sim.abs_min - float(s.since)
	if not s.play.is_empty():
		PcGames.advance(s.play, t)
	out.merge({"layout": "web/" + str(s.app), "id": s.app, "tela": a.tela, "app": a.nome if a.tela != "zap" else "Zapinho Web", "url": a.url, "clock": t, "seed": s.seed, "item": s.item, "itens": a.itens, "salario": e.salario,
		"aba": str(sim.projects[0].nome) if not sim.projects.is_empty() else "Relatório", "play": s.play, "papo": s.talk, "titulo": s.title}, true)
	match str(a.tela):
		"zap":
			out.contatos = s.who
		"bolao":
			out.contatos = _peers(e, 8) + [e.apelido]
		"espia":
			var who := _peers(e, 9)
			out.contatos = who
			out.alvo = who[int(s.item) % who.size()] if not who.is_empty() else "alguém"
		"placar":
			out.jogo = game_now()
		"cobra", "blocos", "minas", "cartas":
			out.recorde = int(e.mente.get("recordes", {}).get(s.app, 0))
	return out


# ------------------------------------------------------------------ campanha

func to_save() -> Dictionary:
	return {"bloqueio": blocked.duplicate(), "monitora": watching, "avisou": told, "flagras": catches.duplicate(true)}


func from_save(d: Dictionary) -> void:
	blocked = d.get("bloqueio", []).filter(func(c: Variant) -> bool: return data.categorias.has(c))
	watching = d.get("monitora", false)
	told = d.get("avisou", false)
	catches.clear()
	for c: Variant in d.get("flagras", []):
		if c is Dictionary and data.apps.has(c.get("app", "")) and sim.by_id.has(c.get("quem", "")):
			catches.append({"dia": int(c.dia), "hora": str(c.hora), "quem": c.quem, "app": c.app, "prova": c.get("prova", false)})
