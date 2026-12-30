extends RefCounted
## Selo da casa: identidade, fãs, diretores, compra em festival e loja.

static func rodar(t: Variant) -> void:
	var ok: Callable = t.ok
	var m := Mundo.novo("Vaga-lume", "independente", 2016, "US", 919, 2, {"selo": "autor"})
	ok.call(Selo.tem(m) and Selo.manifesto(m).nome == "Cinema de autor", "a partida pode nascer com selo")
	var sem := Mundo.novo("Vaga-lume", "independente", 2016, "US", 919, 2)
	ok.call(not Selo.tem(sem) and Selo.gosto(sem, sem.roteiros[0]) == 0.0 and Selo.mercado(sem).is_empty(), "sem selo nada muda")
	m.estudio.caixa = 200.0
	# cara
	var d := Roteiro.criar(m, {"genero": "drama", "genero2": "", "base": 70.0})
	d.partes.original = 85.0
	var a := Roteiro.criar(m, {"genero": "aventura", "genero2": "", "base": 70.0, "franquia": "X", "parte": 3})
	a.partes.original = 30.0
	ok.call(Selo.cara(m, d).v > 70.0 and Selo.cara(m, a).v < 35.0, "drama original %d, terceira aventura %d" % [Selo.cara(m, d).v, Selo.cara(m, a).v])
	for id in Selo.MANIFESTOS:
		var M: Dictionary = Selo.MANIFESTOS[id]
		ok.call((M.generos + M.fora).all(func(g): return Banco.generos.has(g)) and not M.generos.any(func(g): return g in M.fora), "gêneros do manifesto " + id)
	# fãs
	var certo := _solto(m, d, 86.0, 80.0, 30.0)
	var f0: float = m.estudio.selo.fas
	Selo.encerrou(m, certo)
	ok.call(m.estudio.selo.fas > f0, "filme com a cara da casa traz fãs: %.1f mil" % m.estudio.selo.fas)
	var f1: float = m.estudio.selo.fas
	Selo.encerrou(m, _solto(m, a, 40.0, 45.0, 30.0))
	ok.call(m.estudio.selo.fas < f1, "filme fora da cara e ruim afasta fãs")
	certo.estreia = "limitado"
	var lim := Selo.empurrao(m, certo)
	certo.estreia = "amplo"
	ok.call(lim > Selo.empurrao(m, certo) and lim <= 0.09, "fãs pesam mais na estreia pequena")
	# festival
	while Selo.mercado(m).is_empty(): Selo.semana(m); m.semana += 1
	var k := Selo.mercado(m)
	ok.call(k.filmes.size() >= 3, "%s tem %d filmes à venda" % [k.nome, k.filmes.size()])
	for x in k.filmes: ok.call(x.pede > 0.0 and Selo.chance(m, x, 1.6) >= Selo.chance(m, x, 1.0), "%s pede %s" % [x.titulo, m.dinheiro(x.pede)])
	var comprado := {}
	var x: Dictionary = k.filmes[0]
	for i in 30:
		x.estado = "aberto"
		var caixa: float = m.estudio.caixa
		comprado = Selo.ofertar(m, x, 1.6)
		if comprado:
			ok.call(absf(caixa - m.estudio.caixa - snappedf(x.pede * 1.6, 0.001)) < 0.01, "paga só o preço combinado: %.3f por %.3f" % [caixa - m.estudio.caixa, x.pede * 1.6])
			break
		ok.call(is_equal_approx(caixa, m.estudio.caixa), "perder a disputa não custa")
	ok.call(comprado and comprado.fase == "pronto" and comprado.copia and comprado.capa_nota > 0.0, "o filme comprado chega pronto, com cópia e capa")
	if comprado:
		ok.call(absf(comprado.critica - x.critica) < 6.0, "a nota é a do festival: %d e %d" % [comprado.critica, x.critica])
		ok.call(Producao.falta(comprado).is_empty(), "com equipe e elenco completos")
		ok.call(m.agendar(comprado, m.semana + 3, "limitado", {"digital": 0.3}, "mundo"), "pode estrear")
		m.pendencias.clear()
		for i in 40:
			m.avancar()
			m.pendencias.clear()
		ok.call(comprado.fase == "catalogo" and comprado.has("cara") and comprado.bilheteria > 0.0, "fez carreira: %s" % m.dinheiro(comprado.bilheteria))
	# casa
	m.estudio.selo.amor = 80.0
	var c := Selo.candidatos(m)
	ok.call(c.size() >= 4, "há diretores para convidar")
	var bons := c.filter(func(id): return Selo.trava_casa(m, id) == "")
	ok.call(bons.size() > 0 and Selo.assinar(m, bons[0]) and Selo.na_casa(m, bons[0]), "um diretor vira da casa")
	if bons:
		ok.call(not Selo.assinar(m, bons[0]), "não assina duas vezes")
		for i in 18:
			m.avancar()
			m.pendencias.clear()
		ok.call(m.roteiros.any(func(r): return r.get("da_casa", "") == bons[0]), "quem é da casa traz roteiro")
	# loja
	if comprado:
		m.estudio.selo.fas = 100.0
		ok.call(Selo.lancar_produto(m, comprado, "camiseta") and not Selo.lancar_produto(m, comprado, "camiseta"), "produto entra uma vez na loja")
		var antes: float = m.estudio.selo.vendeu
		Selo.semana(m)
		ok.call(m.estudio.selo.vendeu > antes, "a loja vende: %s na semana" % m.dinheiro(m.estudio.selo.vendeu - antes))
	ok.call(m.salvar("teste_selo") == OK and Mundo.abrir("teste_selo").estudio.selo.id == "autor", "o selo é salvo")
	DirAccess.remove_absolute(Mundo.PASTA + "/teste_selo.sav")
	Selo.fundar(m, "popular")
	ok.call(not Selo.pode_mudar(m) and m.estudio.selo.id == "popular", "mudar de rumo tem carência de dois anos")


static func _solto(m: Mundo, r: Dictionary, critica: float, publico: float, bil: float) -> Dictionary:
	var f := Producao.criar(m, r)
	f.merge({"critica": critica, "publico_nota": publico, "bilheteria": bil, "fase": "catalogo", "orcamento": Producao.orc_ideal(m, f) * 0.5}, true)
	m.filmes[f.id] = f
	return f
