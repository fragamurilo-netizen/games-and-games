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
	return s


func _ready() -> void:
	_provenance()
	_dispute()
	_player()
	_warning()
	_votes()
	_ai()
	print("%d verificações, %d erros" % [checks, errors])
	get_tree().quit(1 if errors > 0 else 0)


func _provenance() -> void:
	var s := _sample()
	var p: RefCounted = s.cast[0]
	s.strat.after_vote({1: 0}, false)
	check(s.accounts.recent(p).is_empty(), "sem acesso à urna")
	var k: int = s.social.add_info("quer_votar", 1, 0, true, 0.75, true, [1, 2, 4])
	s.social.learn(p, k, 0.5, 2)
	var r: Dictionary = p.know[k]
	var anger: float = p.emo[3]
	s.social.learn(p, k, 0.9, 2)
	s.social.learn(s.cast[3], k, 0.7, 2)
	s.social.learn(p, k, 0.8, 3)
	check(r.c == 0.5 and not r.has("outras"), "eco direto e indireto")
	check(anger == p.emo[3], "sem nova raiva por ouvir um eco")
	s.social.learn(p, k, 0.6, 4)
	check(0.5 < r.c and r.c < 1.0 and r.outras.size() == 1, "confirmação parcial independente")
	var last: float = r.c
	s.social.learn(p, k, 0.9, 4)
	check(r.c == last, "segunda fonte repetida")
	check(s.accounts.targets(p, k) == {"origem": 2, "ouvir": 1}, "sem acesso a outros nomes")
	check(s.accounts.start(p, s.cast[5], "origem", k).is_empty(), "só conversa com fontes que conhece")
	var c: Dictionary = s.accounts.start(p, s.cast[2], "origem", k)
	check(not c.is_empty() and c.priv and c.lines.size() == 4, "diálogo contextual")
	s.social.finish(c)
	check(not r.has("passos") and p.conv == -1, "interrupção antes da conversa")


func _dispute() -> void:
	var s := _sample()
	var p: RefCounted = s.cast[0]
	var k: int = s.social.add_info("quer_votar", 1, 0, false, 0.8, true, [])
	s.infos[k].autor = 2
	s.social.learn(p, k, 0.6, 2)
	check(p.belief_vote[1] == 0, "pessoa acredita na acusação")
	var c: Dictionary = s.accounts.start(p, s.cast[1], "ouvir", k, "nega")
	check(c.priv and c.clima == "tensao" and c.versao.resposta == "nega", "negativa sem anunciar verdade")
	check(s.cast[2].apelido not in c.lines[0].txt, "fonte oculta")
	var path := "user://vigiados_teste/versoes.sav"
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var reload := _sample()
	check(s.save_file(path) and reload.load_file(path), "carregar antes de ouvir a resposta")
	var after: RefCounted = reload.cast[0]
	var next: Dictionary = reload.convs[after.conv]
	check(next.lines == c.lines or next.lines[1].txt == c.lines[1].txt, "resposta não é sorteada outra vez")
	var trust: float = after.rel[2][D.CRED]
	reload.now = next.t1
	reload.social.finish(next)
	var r: Dictionary = after.know[k]
	check(r.c < 0.6 and r.c > 0.0 and r.estado == "nega", "dúvida graduada")
	check(after.rel[2][D.CRED] == trust and not reload.cast[1].know.has(k), "sem punição mágica nem vazamento")
	check(r.passos.size() == 1 and r.passos[0].fala == next.lines[1].txt, "memória do que foi dito")
	check(not reload.accounts.targets(after, k).has("ouvir"), "sem repetir a pressão")
	var ev: Dictionary = reload.events[-1]
	check(ev.d.marco == "versao" and ev.d.trecho.size() == 4 and ev.d.palco.size() == 2, "material de edição e replay")
	check(reload.story.has("versao", [0, 1]), "arco de versões")
	var n: Array = reload.cast.map(func(z: RefCounted) -> String: return z.apelido)
	check(ev.d.fala in reload.talk.post(ev, "noticia", n, reload.trng), "citação real nas redes")
	reload.now += 7201.0
	check(reload.accounts.recent(after).is_empty() and reload.accounts.targets(after, k).is_empty(), "prazo para questionar")


func _player() -> void:
	for i in 3:
		var s := _sample()
		var p: RefCounted = s.cast[0]
		var a: RefCounted = s.cast[1]
		var k: int = s.social.add_info("falou_mal", 0, 1, true, 0.8, true, [0, 2])
		s.social.learn(a, k, 0.62, 2)
		s.accounts.start(a, p, "ouvir", k)
		check(s.prompt.get("tipo") == "versao" and not s.prompt.has("autor"), "aguarda o jogador")
		s.answer(i + 1)
		var c: Dictionary = s.convs[a.conv]
		check(c.versao.resposta == ["confirma", "nega", "silencio"][i], "decisão respeitada")
		s.now = c.t1
		s.social.finish(c)
		check(a.know[k].estado == c.versao.resposta, "resultado lembrado")


func _warning() -> void:
	var s := _sample()
	var p: RefCounted = s.cast[0]
	var k: int = s.social.add_info("quer_votar", 1, 3, true, 0.75, true, [1, 0])
	var b: RefCounted = s.cast[3]
	var c: Dictionary = s.accounts.start(p, b, "avisar", k)
	check(not b.know.has(k), "só ouve depois da conversa")
	s.now = c.t1
	s.social.finish(c)
	check(b.know[k].f == 0 and not s.cast[4].know.has(k), "o alvo ouviu e os demais não")
	check(not s.accounts.targets(p, k).has("avisar"), "sem repetir aviso")
	var q: RefCounted = s.cast[5]
	q.vote_target = 6
	var probe: Dictionary = s.accounts.start(p, q, "sondar")
	check(probe.versao.resposta in ["palpite", "silencio"], "direito de não abrir o voto")
	s.now = probe.t1
	s.social.finish(probe)
	check(s.accounts.start(p, q, "sondar").is_empty(), "limite de uma sondagem por doze horas")
	if probe.versao.resposta == "palpite": check(p.belief_vote[5] == 6, "intenção conhecida")
	s.bonds.hurt(p, 7, "acusar", 0.72)
	s.bonds.space(p, 7)
	check(s.accounts.start(p, s.cast[7], "sondar").is_empty(), "respeito ao pedido de espaço")


func _votes() -> void:
	for open in [true, false]:
		var s := _sample()
		var p: RefCounted = s.cast[0]
		var q: RefCounted = s.cast[1]
		var k: int = s.social.add_info("quer_votar", 1, 2, true, 0.7, true, [1])
		s.social.learn(p, k, 0.8, 1)
		var memo: Dictionary = p.know[k]
		s.strat.after_vote({1: 3}, open)
		check(memo.has("urna") == open, "só acompanha o voto aberto")
		if open:
			check(s.accounts.targets(p, k) == {"mudanca": 1}, "pode pedir explicação")
			var c: Dictionary = s.accounts.start(p, q, "mudanca", k, "muda")
			check(s.cast[2].apelido in c.lines[0].txt and s.cast[3].apelido in c.lines[0].txt, "voto e declaração reais")
			s.now = c.t1
			s.social.finish(c)
			check(memo.estado == "muda" and s.accounts.targets(p, k).is_empty(), "explicação única")
		else:
			s.strat.after_vote({1: 2}, true)
			check(not memo.has("urna") and s.accounts.targets(p, k).is_empty(), "não confunde semanas")
		var again := {"room": p.room, "versao": {"acao": "sondar", "resposta": "palpite", "chave": -1, "citado": 2, "falas": ["", "a mesma pessoa"]}}
		s.accounts.apply(again, p, q)
		check(not memo.has("urna") and not memo.has("ciclo_fechado"), "nova declaração sobre o mesmo alvo")
		s.strat.after_vote({1: 2}, true)
		check(memo.get("estado") == "bateu", "compara a segunda declaração com o novo voto")


func _ai() -> void:
	var s := Season.new()
	s.create({"modo": "espectador", "participantes": 12, "dias": 40}, 4132)
	s.run_until(1440.0 * 41, 200000)
	var amount: int = s.freq.get("versao", 0)
	print("Autonomia em 40 dias • ", amount, " conversas sobre versões")
	check(amount > 0 and s.finished and s.champion >= 0, "temporada autônoma")
