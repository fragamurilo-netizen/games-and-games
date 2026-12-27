extends Node

const Season = preload("res://scripts/reality/sim/season.gd")
const Routine = preload("res://scripts/reality/sim/routine.gd")
const D = preload("res://scripts/reality/sim/defs.gd")
const Stage = preload("res://scripts/reality/stage.gd")
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	errors += 1
	print("FALHA ", label)


func sample(enabled := true) -> RefCounted:
	var s := Season.new()
	s.create({"participantes": 12, "mutirao": enabled}, 429)
	return s


func task(s: RefCounted, p: RefCounted, activity: String, mins: float) -> void:
	s.do_activity(p, activity)
	check(p.act.get("id") == activity, "reserva de " + activity)
	if p.act.is_empty(): return
	p.act.ate = p.act.ini + mins
	s.now = p.act.ate
	p.trip = {}
	s._end_act(p)
	s.space.leave(p)


func _ready() -> void:
	_missions()
	_habits()
	_context()
	_resume()
	_physical()
	_autonomy()
	print("%d verificações, %d erros" % [checks, errors])
	get_tree().quit(1 if errors else 0)


func _missions() -> void:
	var s := sample()
	var p: RefCounted = s.cast[0]
	var job: Dictionary = s.flags.mutirao
	check(job.feito == 0 and job.meta == 4, "meta proporcional à casa")
	s.do_activity(p, "cozinhar")
	s.now = p.act.ini + 1
	s._end_act(p)
	check(job.feito == 0, "sem crédito ao abandonar")
	task(s, p, "cozinhar", 35)
	task(s, p, "refeicao", 26)
	check(job.feito == 1, "a mesma pessoa conta uma vez")
	var before: float = p.rel[1][D.CONF]
	for id in [1, 2, 3]: task(s, s.cast[id], "lavar_louca", 15)
	check(job.concluido and job.feito == 4, "grupo colaborou")
	check(p.rel[1][D.CONF] > before, "confiança por cooperação")
	check(not p.mem.is_empty() and p.mem[-1].tipo == "mutirao", "memória compartilhada")
	check(s.events[-1].tipo == "mutirao" and s.events[-1].quem == [3, 2, 1, 0], "um evento público")
	task(s, s.cast[4], "lavar_louca", 15)
	check(job.feito == 4, "não reabre depois do prêmio")
	s = sample()
	s.now = 1201
	task(s, s.cast[1], "refeicao", 25)
	check(s.flags.mutirao.feito == 0, "encerrado às vinte")
	s = sample(false)
	check(not s.flags.has("mutirao"), "regra opcional")


func _habits() -> void:
	var s := sample()
	var p: RefCounted = s.cast[0]
	var other: RefCounted = s.cast[1]
	var base: Dictionary = p.looks.duplicate(true)
	var base2: Dictionary = other.looks.duplicate(true)
	var f: float = p.skills.forca
	for i in 14:
		s.now = 1440 * i + 540
		for _meal in 3: task(s, p, "comer", 21)
		task(s, p, "treinar", 50)
		for _meal in 5: task(s, other, "comer", 21)
		s.now = 1440 * i + 1350
		task(s, p, "dormir", 420)
		task(s, other, "cochilar", 70)
		Routine.daily(s, p)
		Routine.daily(s, other)
	check(p.habits.dias.size() == 7 and p.habits.dias[0].sono == 420, "uma semana de janela móvel")
	check(p.habits.dias[0].refeicoes == 3.0 and p.habits.dias[0].exercicio == 50.0, "tempo e refeições por dia")
	check(p.skills.forca > f or p.skills.resistencia > s.cast[0].habits.inicio.vigor, "habilidades evoluem")
	check(p.look_rev > 0 and p.looks.musculo > base.musculo and p.looks.peso < base.peso, "treino com recuperação")
	check(other.looks.peso > base2.peso and other.habits.estado == "descanso", "superávit e sono curto")
	check(p.looks.musculo == p.looks.corpo.musculo and p.looks.peso == p.looks.corpo.gordura, "malha e ficha acompanham a mudança")
	check(other.fatigue > p.fatigue, "fadiga")
	check(p.looks.corpo.cintura < base.corpo.cintura and p.looks.corpo.m_bracos > base.corpo.m_bracos, "regiões anatômicas")
	print("14 dias • massa %+.4f • volume %+.4f / %+.4f • malhas %d" % [p.looks.musculo - base.musculo, p.looks.peso - base.peso, other.looks.peso - base2.peso, p.look_rev])


func _context() -> void:
	var s := sample()
	var p: RefCounted = s.cast[0]
	check(Routine.wardrobe(s, p) == "casual", "entrada preserva editor")
	check(Routine.choose(p, s, 1) and p.outfit == "treino", "escolha pessoal")
	check(Routine.wardrobe(s, p, "banho") == "banho", "atividade prevalece")
	s.now += 190
	check(Routine.wardrobe(s, p) == "casual", "fim da troca")
	s.now = 1120
	p.emo[16] = 0.8
	check(Routine.wardrobe(s, p) == "casual:1", "prefere conforto")
	p.emo[16] = 0.0
	check(Routine.wardrobe(s, p) == "casual:1", "evita trocas a cada mudança de humor")
	s.cer._party()
	var outfit: String = p.outfit
	check(outfit.begins_with("festa:") and not Routine.choose(p, s, 0), "festa")
	s.now = 1460
	check(Routine.wardrobe(s, p) == outfit, "mesmo look ao passar da meia-noite")
	var x := Routine.bonus(s, p, "treinar")
	p.habits.foco = "treino"
	check(Routine.bonus(s, p, "treinar") > x, "prioridade muda decisão")


func _resume() -> void:
	var s := sample()
	var p: RefCounted = s.cast[0]
	s.now = 1470
	s.do_activity(p, "dormir")
	p.act.ini = 1500
	p.act.ate = 1980
	s.now = 1800
	Routine.daily(s, p)
	check(p.habits.dias[0].sono == 300.0, "parte da noite até as seis")
	var path := "user://rotina-%d.save" % OS.get_process_id()
	check(s.save_file(path), "salvar durante o sono")
	s = sample()
	check(s.load_file(path), "carregar")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	p = s.cast[0]
	s.now = 1980
	s._end_act(p)
	check(p.habits.hoje.sono == 180.0, "apenas o restante da noite")
	var old: Dictionary = s.to_dict()
	for card: Dictionary in old.cast: card.erase("habits")
	s.from_dict(old)
	check(s.cast[0].habits.dias.is_empty() and s.cast[0].habits.inicio.peso == s.cast[0].looks.peso, "arquivo antigo")


func _physical() -> void:
	var s := sample()
	var p: RefCounted = s.cast[0]
	var stage := Stage.new()
	stage.s = s
	for a: Dictionary in D.db().ativ:
		if not a.get("rotina", false): continue
		s.do_activity(p, a.id)
		if p.act.is_empty():
			check(false, "atividade física " + a.id)
			continue
		s.now = p.act.ini + 0.7
		p.trip = {}
		var st: Dictionary = stage.state(p, {})
		check(st.pose == a.pose, "pose de " + a.id)
		check(a.id == "meditacao" or st.prop == a.id, "objeto de " + a.id)
		if a.id == "arrumar_cama": check(p.loc == s.space.slots[p.bed].approach and st.seat == -1.0, "ao lado da cama")
		s.now = p.act.ate
		s._end_act(p)
		s.space.leave(p)


func _autonomy() -> void:
	var s := Season.new()
	s.create({"participantes": 12, "dias": 40, "tema": "sessenta"}, 1906)
	s.run_until(1440.0 * 41)
	check(s.finished and s.champion >= 0, "edição 60+ chega à final")
	var revisions := 0
	var attended := 0
	for p: RefCounted in s.cast:
		check(p.idade >= 60 and p.idade <= 82, "idade de 60 a 82")
		check(p.habits.dias.size() <= 7, "histórico limitado")
		check(absf(p.habits.massa) <= 0.15 and absf(p.habits.volume) <= 0.13, "mudanças graduais")
		check(p.looks.peso >= 0.0 and p.looks.peso <= 1.0 and p.looks.musculo >= 0.0 and p.looks.musculo <= 1.0, "corpo dentro do intervalo")
		revisions += p.look_rev
		attended += p.habits.tarefas
	check(revisions > 0 and attended > 0, "evolução sem interferência")
	var community := 0
	for ev: Dictionary in s.events:
		if ev.tipo == "mutirao":
			community += 1
			check(ev.quem.size() == ev.d.meta, "um grupo por tarefa")
	check(community > 0, "mutirões espontâneos")
	print("60+ • %d dias • %d participantes • %d mutirões • %d atualizações de aparência" % [s.day(), s.cast.size(), community, revisions])
