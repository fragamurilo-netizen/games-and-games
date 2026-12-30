extends RefCounted
## Elenco como grupo: laços de família com idades possíveis, sobrenome da casa, elenco de apoio e efeito na nota.

static func rodar(t: Variant) -> void:
	var ok: Callable = t.ok
	var m := Mundo.novo("Vaga-lume", "medio", 2016, "US", 771, 2)
	var ruins := []
	var tamanhos := {}
	var parentes := 0
	var casa := 0
	for i in 600:
		var r := Roteiro.criar(m, {"autor": "", "base": 55.0})
		tamanhos[r.papeis.size()] = tamanhos.get(r.papeis.size(), 0) + 1
		var nomes := {}
		for k in r.papeis.size():
			var p: Dictionary = r.papeis[k]
			if nomes.has(Nomes.chama(p)): ruins.append("nome repetido: %s" % p.nome)
			nomes[Nomes.chama(p)] = true
			var l: String = p.laco
			if Conjunto.funcao(r, k) == "" or Conjunto.funcao(r, k).contains("{"): ruins.append("sem função: " + l)
			if not Conjunto.LACOS.has(l) or Mirins.papel(r.papeis[0]): continue
			var L: Array = Conjunto.LACOS[l]
			var dif := (int(p.idade_max) - 9) - (int(r.papeis[0].idade_max) - 9)
			if L[4]:
				parentes += 1
				if dif < int(L[2]) - 1 or dif > int(L[3]) + 1: ruins.append("%s com %d anos de diferença" % [l, dif])
				if String(p.nome).contains(" ") and Nomes.sobrenome(p.nome, p.iso) == Nomes.sobrenome(r.papeis[0].nome, p.iso): casa += 1
			if r.epoca in ["antiguidade", "medieval"] and l in Conjunto.MODERNOS: ruins.append("%s em %s" % [l, r.epoca])
	ok.call(ruins.is_empty(), "600 roteiros com laços e idades coerentes: %s" % [ruins.slice(0, 5)])
	ok.call(tamanhos.size() >= 4 and tamanhos.keys().max() >= 8 and tamanhos.keys().min() >= 4, "elencos de tamanhos diferentes: %s" % tamanhos)
	ok.call(parentes > 200 and casa > parentes * 0.6, "parentes usam o sobrenome da casa: %d de %d" % [casa, parentes])
	_grupo(ok, m)


static func _grupo(ok: Callable, m: Mundo) -> void:
	m.estudio.caixa += 500.0
	var f := Producao.criar(m, Roteiro.criar(m, {"genero": "drama", "genero2": "", "publico": "12", "base": 70.0}))
	m.filmes[f.id] = f
	ok.call(Conjunto.leitura(m, f).is_empty() and Conjunto.ajuste(m, f) == 0.0, "sem elenco não há leitura")
	m.escalar_tudo(f)
	ok.call(f.papeis.all(func(p): return p.ator != ""), "o departamento fecha todos os papéis")
	ok.call(absf(Conjunto.ajuste(m, f)) <= 6.0, "o ajuste fica entre -6 e 6")
	# mãe mais nova que a filha: o público estranha
	var g := f.duplicate(true)
	for x in g.papeis: x.erase("laco")   # só a mãe conta: os outros parentes também mudariam com a idade do protagonista
	g.papeis[3].laco = "mae"
	var jovens := Elenco.procurar(m, {"cargo": "ator", "idade_min": 20, "idade_max": 24, "quantos": 1})
	var velhos := Elenco.procurar(m, {"cargo": "ator", "idade_min": 50, "idade_max": 56, "quantos": 2})
	g.papeis[0].ator = velhos[0]
	g.papeis[3].ator = jovens[0]
	var a := Conjunto.ajuste(m, g)
	ok.call(Conjunto.leitura(m, g).any(func(x): return x.v < -1.0 and x.texto.contains("estranha")), "mãe mais nova que o filho é notada")
	g.papeis[0].ator = jovens[0]
	g.papeis[3].ator = velhos[0]
	ok.call(Conjunto.ajuste(m, g) > a, "a idade certa vale mais que a errada")
	ok.call(Conjunto.combina(m, g, g.papeis[3], velhos[0]) > Conjunto.combina(m, g, g.papeis[3], jovens[0]), "a sugestão prefere quem tem idade de mãe")
	var custos := range(3).map(func(n): return Conjunto.custo(f, n))
	ok.call(custos[0] == 0.0 and custos[1] < custos[2], "elenco de apoio caprichado custa mais")
	var estado := m.rng.state
	var caixa: float = m.estudio.caixa
	Conjunto.escalar(m, f)
	ok.call(m.rng.state == estado, "o elenco de apoio não mexe na sorte da partida")
	ok.call(is_equal_approx(caixa - m.estudio.caixa, Conjunto.custo(f)), "o apoio é pago uma vez")
	var ids: Array = f.apoio.map(func(x): return x.id)
	var gente := Producao.gente(f)
	ok.call(ids.size() >= 10 and ids.all(func(x): return ids.count(x) == 1 and x not in gente and not Mirins.menor(m, x)), "%d falas pequenas, sem repetir gente nem usar menores" % ids.size())
	ok.call(Conjunto.figurantes(m, f) >= 12, "há figurantes")
