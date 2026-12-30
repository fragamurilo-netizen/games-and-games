extends RefCounted
## Estrelato: gente inventada nas três épocas, sorte à parte, subida, plano de fama e a trava de idade.


static func rodar(t: Variant) -> void:
	var ok: Callable = t.ok
	for ano in [1935, 1999, 2027]:
		var m := Mundo.novo("Vaga-lume", "medio", ano, "US", 77, 2)
		var v := Estrelato.inventados(m, false)
		ok.call(v.size() >= Estrelato.INICIAIS, "%d abre com %d inventados adultos" % [ano, v.size()])
		ok.call(v.filter(func(id): return m.fama(id) < 28.0).size() > v.size() / 2, "a maioria começa pequena")
		ok.call(v.any(func(id): return m.fama(id) > 50.0), "e alguém já tem nome")
		ok.call(v.all(func(id): return m.novatos[id].ficticio and not Mirins.menor(m, id) and m.pessoa(id).nome.length() > 4), "só gente inventada e adulta")
	# A turma sorteia à parte: o dado da partida sai igual.
	var a := Mundo.novo("Vaga-lume", "medio", 2012, "US", 91, 2)
	var estado: int = a.rng.state
	Estrelato._trimestre_a_parte(a)
	Estrelato.virar_ano(a)
	ok.call(a.rng.state == estado, "o estrelato não desloca a sorte da partida")
	ok.call(Estrelato.degrau(0.0) == 0 and Estrelato.degrau(43.0) == 3 and Estrelato.degrau(99.0) == 6, "degraus")
	ok.call(is_equal_approx(Estrelato.caminho(35.5), 0.5) and Estrelato.caminho(95.0) == 1.0, "caminho até o próximo degrau")
	# Dez anos sem o jogador fazer nada: nasce estrela, alguém cai, e a base não incha.
	var antes := {}
	for id in Estrelato.inventados(a): antes[id] = a.fama(id)
	var topo := Estrelato.inventados(a).filter(func(id): return a.fama(id) >= 58.0).size()
	for ano in 10:
		for q in 4:
			a.semana += 13
			Estrelato._trimestre_a_parte(a)
		Estrelato.virar_ano(a)
	var vivos := Estrelato.inventados(a)
	var novas := vivos.filter(func(id): return a.fama(id) >= 58.0 and antes.get(id, 0.0) < 40.0)
	ok.call(novas.size() >= 2 and novas.size() <= 60, "em dez anos, %d anônimos viram estrela" % novas.size())
	ok.call(antes.keys().any(func(id): return a.novatos.has(id) and a.fama(id) < antes[id] - 5.0), "e há quem caia")
	ok.call(a.novatos.size() < 640, "quem não aconteceu sai de cena (%d na base)" % a.novatos.size())
	print("estrelas inventadas: %d no começo, %d depois de dez anos, %d vindas de baixo" % [topo, vivos.filter(func(id): return a.fama(id) >= 58.0).size(), novas.size()])
	ok.call(Estrelato.em_alta(a).size() > 0 and Estrelato.apostas(a).size() > 0, "listas da tela")
	# Plano de fama.
	var m := Mundo.novo("Vaga-lume", "medio", 2016, "US", 5, 2)
	var id: String = Estrelato.inventados(m).filter(func(x): return m.fama(x) < 20.0 and not Estrelato.pode_promover(m, x))[0]
	ok.call(Estrelato.promover(m, id, "imprensa") == "", "não promove quem não é da casa")
	m.mexe(id).filmes = ["x"]
	ok.call(Estrelato.veto(m, id, "turne") != "" and Estrelato.veto(m, id, "imprensa") == "", "cada passo pede o tamanho certo")
	var caixa: float = m.estudio.caixa
	var f0 := m.fama(id)
	ok.call(Estrelato.promover(m, id, "imprensa") != "" and m.fama(id) > f0 and m.estudio.caixa < caixa, "a entrevista custa e rende")
	ok.call(Estrelato.promover(m, id, "visual") == "", "imagem descansa dez semanas")
	f0 = m.fama(id)
	Estrelato.publicado(m, id, 93.0, 3.0, 1.0)
	ok.call(m.fama(id) > f0 + 6.0 and Estrelato.da_casa(m, id), "o papel da vida empurra de uma vez")
	# Menor de idade não entra em plano, lista nem notícia de fama.
	var jovem := ""
	for x in m.novatos: if Mirins.menor(m, x): jovem = x; break
	if jovem == "":
		jovem = id
		m.novatos[id].nasc = m.ano() - 14
	m.mexe(jovem).filmes = ["x"]
	ok.call(not Estrelato.pode_promover(m, jovem) and Estrelato.promover(m, jovem, "festa") == "" and jovem not in Estrelato.inventados(m), "menor de idade fica fora do plano de fama")
	# Gente real não entra.
	ok.call(not Estrelato.adulto_inventado(m, "Q34436"), "pessoa real fica fora")
