extends Node
## Montagem da prova livre: elenco, notas, formação, jogo único contra a seleção escolhida e substituição durante a partida.
## bash tools/run.sh partida_test
var n := 0
var ruim := 0


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	Sport.draw_anim = false
	Save.d["escala"] = {}
	for e: Dictionary in DB.sports:
		if Escalacao.chave(e) == "":
			continue
		var p := Roster.person(e, "BRA", Escalacao.MUNDO)
		var m := Escalacao.medidas(e)
		var l := Escalacao.elenco(e, p)
		var b: Array = Escalacao.BANCO[Escalacao.chave(e)]
		_ve(l.size() == m[0] + b.size() and is_same(l[m[1]], p), "elenco de %s: %d" % [e["id"], l.size()])
		_ve(Escalacao.VAGAS[Escalacao.chave(e)].size() == m[0] and Escalacao.desenho(e, "").size() == m[0], "vagas de " + str(e["id"]))
		var nums := {}
		for q: Dictionary in l.slice(m[0]):
			nums[q["num"]] = true
		_ve(nums.size() == b.size(), "números do banco sem repetir em " + str(e["id"]))
		for f: String in Escalacao.formas(e):
			_ve(Escalacao.desenho(e, f).size() == m[0], "formação %s de %s" % [f, e["id"]])
			var top := Escalacao.melhor(e, l, f)
			var u := {}
			for i: int in top:
				u[i] = true
			_ve(u.size() == m[0], "melhor time sem repetir ninguém")
			var antes := Escalacao.geral(e, l.slice(0, m[0]), f)
			_ve(Escalacao.geral(e, top.map(func(i: int) -> Dictionary: return l[i]), f) >= antes, "melhor time não piora o geral")
		if m[0] > 6:
			var linha := 0.0
			for q: Dictionary in l.slice(1, m[0]):
				linha += Escalacao.nota(q, "goleiro") / float(m[0] - 1)
			_ve(Escalacao.nota(l[0], "goleiro") > linha + 2.0, "goleiro rende mais no gol que os de linha em " + str(e["id"]))
		var d := Escalacao.elenco(e, Roster.person(e, "BRA", Escalacao.MUNDO))
		_ve(Person.full(d[-1]) == Person.full(l[-1]) and Person.full(d[1]) == Person.full(l[1]), "o elenco é sempre o mesmo")
	_jogo("fut_m", "4-4-2")
	_jogo("basq_f", "")
	_jogo("volei_m", "")
	print("Montagem da partida: %d verificações, %d falhas" % [n, ruim])
	get_tree().quit(int(ruim > 0))


func _ve(ok: bool, o: String) -> void:
	n += 1
	if not ok:
		ruim += 1
		print("FALHA ", o)


## Monta um jogo único com um reserva no time e outra formação, joga e troca alguém com a bola parada.
func _jogo(id: String, f: String) -> void:
	seed(5)
	var ev := Roster.event(id).duplicate(true)
	ev["amistoso"] = true
	ev["n"] = 2
	var ps := Roster.make(ev, "BRA", Escalacao.MUNDO, {}, "JPN")
	_ve(ps.size() == 2 and str(ps[1]["pais"]) == "JPN", "o adversário é o escolhido")
	var m := Escalacao.medidas(ev)
	var todos := Escalacao.elenco(ev, ps[0])
	var o := range(todos.size())
	var t: int = m[0]
	o[2] = t + 1
	o[t + 1] = 2
	ps[0]["escala"] = {"o": o, "f": f}
	var hud := Hud.new()
	var s: Duel = Volley.new() if id.begins_with("volei") else (Basket.new() if id.begins_with("basq") else TeamSport.new())
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, ps, hud, 80)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	_ve(Person.full(s.home[2].info) == Person.full(todos[t + 1]), "o reserva escalado entrou em " + id)
	Ctl.clear()
	Ctl.bot_on = true
	if s is TeamSport:
		var j := s as TeamSport
		if f != "":
			_ve((j.M[0][8].data["base"] as Vector2).is_equal_approx(Escalacao.desenho(ev, f)[8]), "a formação vale em campo")
		while j.st != "jogo" and j.t < 60.0:
			_anda(s, 1)
		var l := j.elenco_do_jogo(0)
		_ve(l.size() == todos.size(), "elenco inteiro na pausa: %d de %d" % [l.size(), todos.size()])
		if j.has_gk:
			_ve(j.pede_troca(0, 5) != "", "goleiro não troca com jogador de linha")
		var i := l.find_custom(func(p: Dictionary) -> bool: return p.get("funcao", "") != "goleiro" and l.find(p) >= t)
		_ve(j.pede_troca(1, i) == "", "troca aceita")
		j.draw_anim = true
		var sai: Dictionary = j.M[0][1].a.info
		for k in 60 * 80:
			_anda(s, 1)
			if not is_same(j.M[0][1].a.info, sai):
				break
		j.draw_anim = false
		_ve(is_same(j.M[0][1].a.info, l[i]), "entrou quem foi pedido em " + id)
		_ve(j.home[1] == j.M[0][1].a and sai.get("saiu", false), "quem saiu está marcado")
		if j.trocas.limitado():
			_ve(j.subs_livres() == 4, "contou uma substituição")
			_ve(j.pede_troca(2, j.elenco_do_jogo(0).find_custom(func(p: Dictionary) -> bool: return is_same(p, sai))) != "", "quem saiu não volta")
		_anda(s, 600)
		_ve(j.folego_de(j.M[0][6 % t].a.info) < 0.99, "correr cansa")
	for k in 60 * 500:
		if s.phase == "fim":
			break
		_anda(s, 1)
	_ve(s.phase == "fim" and s.results.size() == 2, "jogo único termina com dois na classificação (%s, %d)" % [s.phase, s.results.size()])
	s.queue_free()
	hud.queue_free()


func _anda(s: Sport, q: int) -> void:
	for i in q:
		Ctl.poll()
		s.step(1.0 / 60.0)
