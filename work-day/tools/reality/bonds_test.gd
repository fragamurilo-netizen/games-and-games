extends Node

const Season = preload("res://scripts/reality/sim/season.gd")
const Talk = preload("res://scripts/reality/talk/talk.gd")
const D = preload("res://scripts/reality/sim/defs.gd")
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA ", label)


func sample() -> RefCounted:
	var s := Season.new()
	s.talk = Talk.new()
	s.text_on = true
	s.rich = true
	s.create({"modo": "participante", "participantes": 12, "dias": 40, "festas": 0}, 4132, [], 0)
	s.talk.set_cast(s.cast)
	return s


func _ready() -> void:
	var s := sample()
	var p: RefCounted = s.cast[0]
	var q: RefCounted = s.cast[1]
	s.strat.after_vote({1: 0}, false)
	check(p.ties.is_empty(), "voto secreto")
	s.strat.after_vote({1: 0}, true)
	check(p.ties[1].causa == "o voto aberto" and q.ties.is_empty(), "assimetria")
	var before: float = s.strat.vote_score(p, 1, {})
	var r: Dictionary = p.ties[1]
	p.ties.erase(1)
	check(before > s.strat.vote_score(p, 1, {}), "peso no voto")
	p.ties[1] = r
	p.auto = false
	s.social.start(q, p, D.db().inter_by.pedir_desculpa)
	check(s.prompt.get("reparo", false), "escolha do participante")
	s.answer(0)
	check(s.bonds.apart(q, 0) and s.bonds.apart(p, 1), "espaço bilateral")
	check(s.player_interact(1, "papo").is_empty(), "bloqueia nova aproximação")
	check(not s.social.restricted(q, p, D.db().inter_by.terminar), "pode terminar")
	s.now += 1441
	check(not s.bonds.apart(p, 1), "fim da pausa")
	var c: Dictionary = s.social.start(q, p, D.db().inter_by.pedir_desculpa, {}, {"ok": true})
	check(c.priv and c.clima == "reparo" and c.lines.size() == 4 and "voto aberto" in c.lines[1].txt, "diálogo com lembrança")
	s.now = c.t1
	s.social.finish(c)
	check(r.fase == "teste", "desculpa não resolve tudo")
	s.bonds.give(q, p, "ajudar_tarefa")
	check(r.fase == "teste", "uma atitude imediata não resolve")
	check(s.story.has("reparo", [0, 1]), "arco da segunda chance")
	check(q.outreach[0].fase == "prova" and s.bonds.reminder(q, 0).begins_with("Dê tempo"), "intenção conhecida")
	var path := "user://vigiados_teste/lacos.sav"
	DirAccess.make_dir_recursive_absolute("user://vigiados_teste")
	var loaded := Season.new()
	check(s.save_file(path) and loaded.load_file(path), "arquivo comprimido")
	check(loaded.cast[0].ties[1].fase == "teste" and loaded.cast[0].ties[1].passos.size() == 3, "histórico gravado")
	loaded.now += 181.0
	var next := Season.new()
	next.talk = Talk.new()
	check(next.load_file(path), "retomar para verificar diálogo")
	next.talk.set_cast(next.cast)
	next.text_on = true
	next.now += 187
	var dirty: float = next.sujeira
	var support: Dictionary = next.social.start(next.cast[1], next.cast[0], D.db().inter_by.ajudar_tarefa, {}, {"ok": true})
	check(support.priv and support.lines.size() == 4, "retoma conversa depois de carregar")
	next.now = support.t1
	next.social.finish(support)
	check(next.sujeira < dirty and not next.cast[1].outreach.has(0), "tarefa realizada e plano concluído")
	var ev: Dictionary = next.events[-1]
	check(ev.d.get("marco") == "reparo" and not next.story.has("reparo", [0, 1]), "história encerrada")
	var names: Array = next.cast.map(func(actor: RefCounted) -> String: return actor.apelido)
	var post: String = next.talk.post(ev, "noticia", names, next.trng)
	check(names[1] in post and names[0] in post, "publicação da dupla correta")
	var seen: float = next.audience.seen[1]
	next.audience.react(ev, 0.6)
	check(next.audience.seen[1] > seen, "repercussão da atitude")
	var conf: float = loaded.cast[0].rel[1][D.CONF]
	loaded.cer._favor(0, 1, 0.6)
	check(loaded.cast[0].ties[1].fase == "reparo" and loaded.cast[0].rel[1][D.CONF] > conf, "proteção repara")
	loaded.bonds.hurt(loaded.cast[0], 1, "acusar", 0.5)
	check(loaded.cast[0].ties[1].quedas == 1, "recaída")
	s.now += 4321.0
	check(s.bonds.bias(p, 1) == 0, "fim do peso antes da virada")
	s.bonds.daily(p)
	check(r.fase == "frio", "frustração")
	s.bonds.hurt(p, 3, "segredo", 0.87, false)
	check(not s.cast[3].outreach.has(0), "não revela a descoberta do segredo")
	s.comida_pronta = 0.0
	check(s.social.restricted(p, q, D.db().inter_by.dar_comida), "não divide comida sem estoque")
	s.comida_pronta = 0.3
	s.cer._favor(0, 2, 0.6)
	check(s.bonds.bias(p, 2) < 0, "gratidão")
	s.now += 180.0
	s.bonds.give(p, s.cast[2], "dar_comida")
	check(p.ties[2].fase == "troca" and s.comida_pronta < 0.3, "favor retribuído")
	for i in 12:
		s.now += 1
		s.bonds.hurt(p, 1, "acusar", 0.5)
	check(r.passos.size() == 6, "limite de memória")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--antigo="):
			var old := Season.new()
			check(old.load_file(arg.get_slice("=", 1)), "partida anterior")
			check(old.now == 3000.0 and old.cast[0].ties.is_empty(), "sem falsas memórias")
			old.run_until(5600.0)
			check(old.now >= 5600, "continuar edição anterior")
	var seed_v := 7003
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--semente="): seed_v = int(arg.get_slice("=", 1))
	var sim := Season.new()
	sim.create({"modo": "espectador", "participantes": 18, "dias": 52}, seed_v)
	sim.run_until(60 * 1440)
	var found := 0
	var repaired := 0
	for actor: RefCounted in sim.cast:
		found += actor.ties.size()
		repaired += actor.st.get("reparos", 0)
	print("Temporada de ", sim.day(), " dias • laços ", found, " • reparos ", repaired, " • campeão ", sim.champion)
	check(sim.finished and sim.champion >= 0 and found > 0, "temporada autônoma")
	print(checks, " verificações, ", errors, " erros")
	get_tree().quit(1 if errors else 0)
