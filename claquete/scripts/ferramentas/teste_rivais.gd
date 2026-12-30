extends RefCounted
## Casas rivais: nascem inventadas, produzem, disputam data, fazem lances e deixam o mercado com notícia toda semana.

static func rodar(t: Variant) -> void:
	var ok: Callable = t.ok
	var a := Mundo.novo("Vaga-lume", "independente", 2012, "US", 4242, 2)
	var sem := Mundo.novo("Vaga-lume", "independente", 2012, "US", 4242, 2, {"rivais": false})
	ok.call(a.rng.state == sem.rng.state and a.roteiros.map(func(r): return r.titulo) == sem.roteiros.map(func(r): return r.titulo), "criar rivais não mexe na sorte da partida")
	var cs := Concorrentes.casas(a)
	ok.call(cs.size() == Concorrentes.QUANTAS and cs.map(func(c): return c.temper).all(func(x): return cs.filter(func(c): return c.temper == x).size() == 1), "seis casas, um temperamento cada")
	ok.call(cs.all(func(c): return c.nome not in Banco.nomes.produtoras and c.chefe.ficticio and Banco.linha(c.chefe.id) < 0 and a.pessoa(c.chefe.id) == c.chefe), "casas e chefes são inventados e têm ficha")
	ok.call(cs.all(func(c): return c.carteira.size() >= 2) and cs.filter(func(c): return c.pais == "US").size() >= 4, "cada casa começa com filmes em andamento")
	for c in cs:
		for id in c.carteira:
			for q in a.obra(id).elenco: if a.pessoa(q).nasc > 0 and a.obra(id).ano - a.pessoa(q).nasc < 18 and not a.pessoa(q).ficticio: ok.call(false, "menor real no elenco de %s" % id)
	for v in [[1925, "US"], [1950, "BR"], [1974, "US"], [1999, "KR"], [2027, "BR"]]:   # toda época e todo país abrem com as seis casas
		var e := Mundo.novo("Vaga-lume", "medio", v[0], v[1], 900 + v[0], 2)
		var es := Concorrentes.casas(e)
		ok.call(es.all(func(x): return es.all(func(y): return x == y or not Concorrentes._parecem(x.nome, y.nome))), "%d, %s: nomes que não se confundem" % [v[0], v[1]])
		ok.call(Concorrentes.casas(e).size() == Concorrentes.QUANTAS, "%d, %s: seis casas rivais" % [v[0], v[1]])
	# duas partidas iguais andam iguais
	var b := Mundo.novo("Vaga-lume", "independente", 2012, "US", 4242, 2)
	for i in 30:
		for m in [a, b]:
			m.pendencias.clear()
			m.avancar()
	ok.call(a.noticias.slice(0, 40).map(func(n): return n.txt) == b.noticias.slice(0, 40).map(func(n): return n.txt), "mesma semente, mesmo mercado")
	# um ano e meio de vida
	var subs := {}
	var semanas := {}
	for i in 74:
		for p in a.pendencias.duplicate():
			if p.tipo == "rival":
				subs[p.sub] = subs.get(p.sub, 0) + 1
				ok.call(p.opcoes.size() >= 2 and not a.pessoa(Concorrentes.casa(a, p.casa).chefe.id).is_empty(), "lance %s tem rosto e escolha" % p.sub)
		a.pendencias.clear()
		a.avancar()
		if a.noticias.any(func(n): return n.s == a.semana and n.tipo in ["mercado", "producao", "elenco", "estreia"] and not a.filmes.has(n.filme)): semanas[a.semana] = 1
	cs = Concorrentes.casas(a)
	var feitos: int = cs.reduce(func(s, c): return s + c.catalogo.size(), 0)
	ok.call(feitos >= 8, "%d filmes rivais encerraram a carreira" % feitos)
	ok.call(cs.any(func(c): return c.bil > 0.0) and semanas.size() > 60, "%d de 74 semanas com notícia do mercado" % semanas.size())
	ok.call(cs.size() == Concorrentes.QUANTAS, "nunca faltam rivais")
	var rk := Concorrentes.ranking(a, 10)
	ok.call(rk.any(func(x): return x.meu) and rk[0].v >= rk[1].v, "ranking das casas inclui a sua; líder: %s" % rk[0].nome)
	print("lances vistos sem filme na casa: ", subs)
	# lances com filme na mesa
	var m := Mundo.novo("Vaga-lume", "medio", 2016, "US", 77, 2)
	m.estudio.caixa = 400.0
	var f := Producao.criar(m, m.roteiros[0])
	m.filmes[f.id] = f
	m.escalar_tudo(f)
	var c: Dictionary = Concorrentes.casas(m)[0]
	c.rixa = 60.0
	c.pais = "US"
	for i in f.papeis.size(): if m.novatos.has(f.papeis[i].ator): m.novatos[f.papeis[i].ator].fama = 60.0
	if Concorrentes._tenta(m, "assedio", c):
		var p: Dictionary = m.pendencias[0]
		var quem: String = p.ctx.quem
		var antes: float = f.papeis[p.ctx.p].cache
		m.decidir(0)
		ok.call(f.papeis[p.ctx.p].ator == quem and f.papeis[p.ctx.p].cache > antes, "cobrir a oferta segura o nome e custa mais")
		Concorrentes._tenta(m, "assedio", c)
		p = m.pendencias[0]
		m.decidir(2)
		ok.call(f.papeis[p.ctx.p].ator == "" and Producao.falta(f).size() == 1, "deixar ir abre a vaga")
	else: ok.call(false, "assédio não aconteceu")
	c.rixa = 10.0
	c.respeito = 60.0
	c.caixa = 900.0
	ok.call(Concorrentes._tenta(m, "parceria", c), "casa amiga propõe sociedade")
	m.decidir(0)
	ok.call(f.socio.parte == 0.35 and f.socio.nome == c.nome, "sociedade divide a conta")
	var r: Dictionary = {}
	for casa in Concorrentes.casas(m):
		if r.is_empty() and Concorrentes._tenta(m, "roteiro", casa): r = m.pendencias[0].ctx
	if r:
		var titulo: String = m.roteiros.filter(func(x): return x.id == r.r)[0].titulo
		var k: String = m.pendencias[0].casa
		m.decidir(1)
		ok.call(Concorrentes.filmes(m, Concorrentes.casa(m, k)).any(func(o): return o.titulo == titulo) and not m.roteiros.any(func(x): return x.id == r.r), "roteiro perdido vira filme da casa rival")
	else: ok.call(false, "nenhum roteiro disputado")
	# aposta
	f.fase = "pronto"
	f.data = m.semana + 6
	var o := m.obra(c.carteira.keys()[0])
	o.semana_abs = m.semana + 7
	f.socio.nome = ""
	ok.call(Concorrentes._tenta(m, "aposta", c), "aposta aparece com duas estreias próximas")
	m.decidir(0)
	ok.call(Concorrentes.dados(m).duelos.size() == 1, "aposta registrada")
	f.fase = "catalogo"
	f.lancado = f.data
	f.bilheteria = 9000.0
	m.semana += 20
	var caixa: float = m.estudio.caixa
	Concorrentes._duelos(m)
	ok.call(m.estudio.caixa > caixa and c.eu == 1 and Concorrentes.dados(m).placar[0].ganhei, "aposta vencida paga e entra no placar")
	# fechar
	c.lancados = 5
	c.divida = c.inicial * 2.0
	c.caixa = 0.0
	m.pendencias.clear()
	Concorrentes._saude(m)
	ok.call(m.pendencias.size() == 1 and m.pendencias[0].sub == "leilao", "casa quebrada vai a leilão")
	m.decidir(0)
	ok.call(Concorrentes.casas(m).size() == Concorrentes.QUANTAS and c not in Concorrentes.casas(m) and m.recebiveis.any(func(x): return x.semanas == 208), "o acervo rende e uma casa nova abre")
	for i in 60:
		m.pendencias.clear()
		m.avancar()
	# partida antiga
	sem.mercado_vivo.erase("rivais")
	sem.avancar()
	ok.call(Concorrentes.casas(sem).size() == Concorrentes.QUANTAS, "partida antiga ganha rivais na semana seguinte")
