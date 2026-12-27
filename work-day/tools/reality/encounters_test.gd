extends Node

const Season = preload("res://scripts/reality/sim/season.gd")
const Talk = preload("res://scripts/reality/talk/talk.gd")
const D = preload("res://scripts/reality/sim/defs.gd")
var checks := 0
var errors := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA ", what)


func _sample() -> RefCounted:
	var s := Season.new()
	s.talk = Talk.new()
	s.text_on = true
	s.rich = true
	s.create({"modo": "participante", "participantes": 12, "dias": 40}, 4132, [], 0)
	s.talk.set_cast(s.cast)
	s.now = 690.0
	for p: RefCounted in [s.cast[0], s.cast[1]]:
		p.loc = s.cast[0].loc + Vector3.RIGHT * p.id
		p.room = "S"
		p.needs.fill(0.9)
	return s


func _ready() -> void:
	var demo := _sample()
	for kind: String in demo.encounters.KINDS:
		_pair(kind)
	_variety()
	_initiative()
	_boundaries()
	_replies()
	_interrupt()
	var auto := Season.new()
	auto.create({"modo": "espectador", "participantes": 12, "dias": 40}, 4132)
	auto.run_until(41 * 1440)
	for key: String in ["convidou", "tempo_juntos", "recordou", "retomou"]:
		print(key, " ", auto.freq.get(key, 0))
		check(auto.freq.get(key, 0) > 0, "autonomia " + key)
	check(auto.finished, "final")
	print("%d verificações, %d erros" % [checks, errors])
	get_tree().quit(1 if errors > 0 else 0)


func _say(s: RefCounted, offer: Dictionary, answer: int) -> bool:
	var a: RefCounted = s.cast[1]
	s.encounters.invite(a, s.cast[0], offer)
	check(s.prompt.get("tipo") == "encontro", "pergunta " + str(offer))
	if s.prompt.is_empty(): return false
	check(s.prompt.opcoes.size() == (3 if offer.size() == 1 else 2), "opções")
	s.answer(answer)
	check(s.convs.has(a.conv), "conversa")
	if not s.convs.has(a.conv): return false
	var c: Dictionary = s.convs[a.conv]
	check(c.lines.size() == c.encontro.falas.size() and c.ok == (answer == 1), "resposta encenada")
	s.now = c.t1
	s.social.finish(c)
	return true


func _pair(kind: String) -> void:
	var s := _sample()
	s.sujeira = 0.7
	if kind == "dancar": s.party = "Festa"
	if kind == "roda_fogo": s.now = 1200.0
	if not _say(s, {"tipo": kind}, 1): return
	var a: RefCounted = s.cast[1]
	var b: RefCounted = s.cast[0]
	check(a.act.get("id") == kind and b.act.get("id") == kind, kind)
	if not a.act.has("dupla"): return
	check(a.slot != b.slot and s.space.occ[a.slot] == 1 and s.space.occ[b.slot] == 0, "lugares distintos")
	check(a.act.ate == b.act.ate and a.act.dupla == 0 and b.act.dupla == 1, "par sincronizado")
	s.now = a.act.juntos + 1.0
	check(not s.social.available(b), "sem interrupção na chegada")
	if kind == "sofa":
		var path := "user://teste-dupla-%s.save" % OS.get_process_id()
		check(s.save_file(path), "salvar")
		s = _sample()
		check(s.load_file(path), "carregar")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		a = s.cast[1]
		b = s.cast[0]
		check(not s.encounters.last_use.is_empty(), "repertório salvo")
		check(s.space.occ[b.slot] == 0 and a.act.get("dupla") == 0, "dupla e reserva salvas")
	s.now = a.act.ate
	s._end_act(a)
	s._end_act(b)
	check(s.freq.get("tempo_juntos") == 1 and b.encounters.has(1) and a.encounters.has(0), "registro único de " + kind)
	if kind == "sofa":
		s.now += 601.0
		var init: float = a.rel[0][D.INTI]
		_say(s, {"tipo": kind, "lembrar": true}, 0)
		check(is_equal_approx(init, a.rel[0][D.INTI]) and a.encounters.is_empty(), "pode mudar de assunto")


func _boundaries() -> void:
	var s := _sample()
	var a: RefCounted = s.cast[1]
	var b: RefCounted = s.cast[0]
	check(s.encounters.nearby(a, b), "lado a lado")
	a.loc.x += 10.0
	check(not s.encounters.nearby(a, b), "longe")
	a.loc.x -= 10.0
	a.room = "W"
	b.room = "W"
	check(not s.encounters.nearby(a, b), "privacidade")
	a.room = "S"
	b.room = "S"
	s.bonds.hurt(b, 1, "acusar", 0.8)
	check(s.bonds.space(b, 1) and not s.encounters.nearby(a, b), "pedido de espaço")
	check(s.encounters.seats("dancar", a, b).is_empty(), "sem festa")
	s.now = 1300.0
	check(s.encounters.seats("piscina_borda", a, b).is_empty(), "à noite")
	s.space.occ.fill(4)
	check(s.encounters.seats("sofa", a, b).is_empty(), "sem vagas")


func _replies() -> void:
	var s := _sample()
	var a: RefCounted = s.cast[1]
	if not _say(s, {"tipo": "jogos"}, 2): return
	check(a.act.is_empty() and a.encounters.get(0, {}).get("adiado", false), "adiar")
	s.now += 605
	_say(s, {"tipo": "jogos", "adiado": true}, 0)
	check(a.encounters.is_empty() and a.act.is_empty() and not s.freq.has("tempo_juntos"), "recusar")


func _interrupt() -> void:
	var s := _sample()
	var a: RefCounted = s.cast[1]
	var b: RefCounted = s.cast[0]
	var c: Dictionary = s.encounters.invite(a, b, {"tipo": "sofa"}, 1)
	s.social.finish(c)
	check(a.act.is_empty() and b.act.is_empty(), "proposta interrompida")
	if not _say(s, {"tipo": "sofa"}, 1): return
	s.now = a.act.juntos + 1
	s._end_act(a)
	s.now = b.act.ate
	s._end_act(b)
	check(a.encounters.is_empty() and b.encounters.is_empty(), "saída cedo")


func _initiative() -> void:
	var s := _sample()
	var opts: Array = s.encounters.options_for(1)
	check(opts.size() >= 3, "alternativas espontâneas")
	check(s.encounters.player_invite(1, {"tipo": "sofa", "resposta": 1}).is_empty(), "não forçar o sim")
	var c: Dictionary = s.encounters.player_invite(1, opts[0])
	check(c.has("encontro") and c.a == 0 and c.b == 1, "iniciativa do jogador")
	if c.is_empty(): return
	s.now = c.t1
	s.social.finish(c)
	check(s.encounters.options_for(1).is_empty(), "sem insistência")


func _variety() -> void:
	var s := _sample()
	var pool: Array = s.encounters.bank.lavar_louca.convites
	var lines := {}
	var state: int = s.rng.state
	for i in pool.size():
		var phrase: String = s.encounters._pick(pool, s.cast[0], s.cast[1])
		check(not phrase.contains("{") and not lines.has(phrase), "variação da fala")
		lines[phrase] = true
	check(s.rng.state == state, "falas não mudam a simulação")
