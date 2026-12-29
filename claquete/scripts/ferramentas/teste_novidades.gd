extends RefCounted
## O que entrou na 1.3: assistente, sorteio, notas de fruta, campanha de capas, trailers e franquias, sobre uma partida jogada pelo robô.

static func rodar(t: Variant) -> void:
	var ok: Callable = t.ok
	var m: Mundo = load("res://scripts/ferramentas/robo.gd").jogar(2016, "US", "medio", 4, 311).m
	var prontos: Array = m.lancados().filter(func(f): return f.fase == "catalogo" and f.papeis.size() >= 2)
	ok.call(prontos.size() >= 3, "%d filmes encerrados para provar" % prontos.size())
	if prontos.is_empty(): return
	m.estudio.caixa = 900.0
	_sorteio(ok, m)
	_tomate(ok, m, prontos)
	_capas(ok, m, prontos)
	_trailers(ok, m, prontos)
	_franquias(ok, m, prontos)
	_assistente(ok)


static func _sorteio(ok: Callable, m: Mundo) -> void:
	var vistos := {}
	var ruins := 0
	for i in 60:
		var r := RandomNumberGenerator.new()
		r.seed = 9000 + i
		var e := Sorteio.estudio(r)
		vistos[e.criacao.estudio] = true
		if not Banco.paises.has(e.onde.iso) or not Banco.mercado.inicios.has(e.criacao.porte) and e.criacao.porte != "sala" or not Selo.MANIFESTOS.has(e.opt.selo): ruins += 1
	ok.call(ruins == 0 and vistos.size() > 50, "60 estúdios sorteados, %d nomes diferentes" % vistos.size())
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 5
	b.seed = 5
	ok.call(str(Sorteio.estudio(a)) == str(Sorteio.estudio(b)), "o mesmo dado dá o mesmo estúdio")
	var antes := [m.rng.state, m.contador, m.titulos.size()]
	var x := Sorteio.ideia(m)
	var y := Sorteio.ideia(m, x, ["genero", "titulo", "papeis"])
	ok.call(y.genero == x.genero and y.titulo == x.titulo and y.papeis.map(func(p): return p.nome) == x.papeis.map(func(p): return p.nome), "o que está preso não muda no sorteio")
	ok.call(antes == [m.rng.state, m.contador, m.titulos.size()], "sortear ideias não mexe na partida")
	for k in Sorteio.PECAS: ok.call(not Sorteio.peca(m, x.duplicate(true), k[0]).is_empty(), "sorteia só: " + k[1])
	var velhos: Array = x.papeis.map(func(p): return p.nome)
	Sorteio.nomes_novos(m, x)
	var chamam: Array = x.papeis.map(func(p): return Nomes.chama(p))
	ok.call(x.papeis.map(func(p): return p.nome) != velhos and chamam.all(func(c): return chamam.count(c) == 1), "nomes novos e sem repetir no mesmo filme")


static func _tomate(ok: Callable, m: Mundo, fs: Array) -> void:
	for f in fs:
		var d := Tomate.de(m, f)
		if d.is_empty() or d.pct < 0 or d.pct > 100 or d.boas > d.n or d.pip < 0 or d.pip > 100 or d.consenso == "": ok.call(false, "nota inválida em " + f.titulo)
		if (d.estado == "podre") != (d.pct < Tomate.FRESCO): ok.call(false, "fresco ou podre errado em " + f.titulo)
		if str(d) != str(Tomate.de(m, f)): ok.call(false, "a nota muda sozinha em " + f.titulo)
	var v: Array = fs.duplicate()
	v.sort_custom(func(a, b): return a.critica < b.critica)
	ok.call(Tomate.de(m, v[-1]).pct > Tomate.de(m, v[0]).pct, "filme melhor (%d%%) passa do pior (%d%%)" % [Tomate.de(m, v[-1]).pct, Tomate.de(m, v[0]).pct])
	var reais := 0
	for id in Banco.notas.keys().slice(0, 400):
		var o := m.obra("Q" + id)
		if o.is_empty() or not o.get("real", false): continue
		reais += 1
		var d := Tomate.de(m, o)
		if d and d.consenso != "": ok.call(false, "frase inventada em filme real: " + o.titulo)
	ok.call(reais > 100, "%d filmes reais só com números, sem frase inventada" % reais)
	var anual := Tomate.do_ano(m, m.ano() - 1)
	ok.call(anual.size() >= 5 and anual[0].t.pct >= anual[-1].t.pct, "lista dos melhores do ano em ordem")


static func _capas(ok: Callable, m: Mundo, fs: Array) -> void:
	var comps := {}
	for f in fs.slice(0, 6):
		var d := Cartaz.dados(m, f)
		var l: Array = Cartaz.leva(d, hash(f.id), 12).map(func(q): return q.e)
		ok.call(l.size() == 12, "%s: 12 opções de capa" % f.titulo)
		for e in l:
			comps[e.comp] = true
			if not Banco.capas.composicoes.has(e.comp) or int(Banco.capas.composicoes[e.comp][1]) > d.pers.size(): ok.call(false, "capa %s pede gente que o filme não tem" % e.comp)
		var c := Versoes.campanha(d, l[0], hash(f.id), m.ano())
		ok.call(c.size() >= 6 and c.map(func(q): return q.txt).all(func(q): return q != ""), "%s: campanha com %d peças" % [f.titulo, c.size()])
	ok.call(comps.size() >= 20, "%d composições diferentes em seis filmes" % comps.size())


static func _trailers(ok: Callable, m: Mundo, fs: Array) -> void:
	var prova: Array = fs.filter(func(f): return Trailer.cenas_prontas(f, 1).size() > 3)
	ok.call(prova.size() > 0, "%d filmes com cenas para trailer" % prova.size())
	for f in prova.slice(0, 5):
		var jeitos := {}
		for e in Trailer.estilos(m.ano()):
			var tr := Trailer.montar(m, f, {"estilo": e, "seg": 60, "semente": 7})
			jeitos[str(tr.cortes.map(func(c): return [c.t, c.get("plano", "")]))] = true
			var s := Trailer.duracao(tr.cortes)
			if absf(s - 60.0) > 12.0: ok.call(false, "trailer %s de %s com %.0f s" % [e, f.titulo, s])
			for c in tr.cortes: if c.dur <= 0.0 or (c.t == "quadro" and c.cena >= f.cenas.size()): ok.call(false, "corte inválido em %s" % f.titulo)
			if tr.nota < 0.0 or tr.nota > 100.0: ok.call(false, "nota de trailer fora da escala")
		ok.call(jeitos.size() >= Trailer.estilos(m.ano()).size() - 1, "%s: %d montagens diferentes" % [f.titulo, jeitos.size()])


static func _franquias(ok: Callable, m: Mundo, fs: Array) -> void:
	var f: Dictionary = fs[0]
	var g: Dictionary = fs[1]
	ok.call(Franquias.anunciar(m, f) and not Franquias.anunciar(m, f), "a trilogia se promete uma vez")
	Franquias.garante(m, g)
	var caixa: float = m.estudio.caixa
	for tipo in ["sequencia", "preludio", "derivado", "encontro"]:
		var trava := Franquias.trava(m, f, tipo)
		ok.call(trava == "", "%s liberado%s" % [tipo, ": " + trava if trava else ""])
		var n := Franquias.criar(m, f, tipo, {"papel": 1, "com": g.id})
		if n.is_empty():
			ok.call(false, "%s não saiu" % tipo)
			continue
		ok.call(n.franquia == Franquias.nome(f) and n.titulo != f.titulo and n.papeis.size() >= 2, "%s: %s" % [tipo, n.titulo])
		var chamam: Array = n.papeis.map(func(p): return Nomes.chama(p))
		var quem := Nomes.chama(f.papeis[1 if tipo == "derivado" else 0])
		ok.call(quem in chamam, "%s traz %s de volta" % [tipo, quem])
		ok.call(chamam.all(func(c): return chamam.count(c) == 1), "%s sem dois personagens com o mesmo nome: %s" % [tipo, ", ".join(chamam)])
	ok.call(m.estudio.caixa < caixa, "franquia custa dinheiro")
	ok.call(Franquias.trava(m, f, "remake") != "" and Franquias.trava(m, f, "legado") != "", "refilmagem e volta esperam os anos passarem")
	var h: Dictionary = f.duplicate(true)
	ok.call(Franquias.apelo(m, h).x > 0.4 and Franquias.apelo(m, h).x < 2.5, "o peso da marca fica numa faixa justa")


## A assistente cuidando de tudo tem de levar um filme do roteiro à estreia sem quebrar a casa.
static func _assistente(ok: Callable) -> void:
	var m := Mundo.novo("Vaga-lume", "medio", 2016, "US", 616, 2)
	for a in Assistente.AREAS: Assistente.entregar(m, a, true)
	ok.call(Assistente.AREAS.keys().all(func(a): return Assistente.cuida(m, a)), "todas as áreas entregues")
	var ts := Assistente.tarefas(m)
	ok.call(ts.size() > 0 and ts.all(func(x): return x.titulo != "" and x.txt != "" and x.lugar != ""), "%d tarefas com texto e destino" % ts.size())
	for i in 156:
		while m.pendencias: m.decidir(Assistente.escolha(m, m.pendencias[0]))
		if not m.avancar(): break
		if i % 26 == 0:
			var nova: Array = Assistente.tarefas(m).filter(func(x): return x.faz != "" and x.lugar == "roteiros")
			if nova: Assistente.fazer(m, nova[0])
	ok.call(m.fim == "" and m.lancados().size() > 0, "em três anos ela estreou %d filmes e a casa está de pé" % m.lancados().size())
	ok.call(m.estudio.lia.diario.size() > 5, "ela conta o que fez: %d notas" % m.estudio.lia.diario.size())
	for p in ["preciso de dinheiro", "quero um filme de terror", "montar o elenco", "o que eu faço agora", "escolher a data de estreia", "trailer", "capa nova"]:
		ok.call(Assistente.pedir(m, p).fala != "", "entende: " + p)
	ok.call(Assistente.pedir(m, "xyzzy").fala == "", "não finge que entendeu")
	Assistente.entregar(m, "decisoes", false)
	ok.call(not Assistente.cuida(m, "decisoes"), "dá para tirar uma área dela")
