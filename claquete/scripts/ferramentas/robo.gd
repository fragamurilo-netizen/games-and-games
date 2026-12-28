class_name Robo
extends RefCounted
## Joga sozinho, com decisões sensatas de um jogador mediano. Serve ao teste de equilíbrio e ao teste de fumaça.

var m: Mundo
var max_filmes := 2


func _init(mundo: Mundo) -> void:
	m = mundo


func semana() -> void:
	while not m.pendencias.is_empty():
		m.decidir(m.rng.randi() % m.pendencias[0].opcoes.size())
	var ativos := m.meus().filter(func(f): return f.fase in ["desenvolvimento", "pre", "filmagem", "pos", "pronto"])
	if ativos.size() < max_filmes and m.estudio.caixa > 6.0:
		_comecar()
	for f in ativos:
		if f.fase == "desenvolvimento":
			_montar(f)
		elif f.fase == "pronto" and f.data < 0:
			_lancar(f)
	if m.estudio.caixa < 1.0 and m.limite_credito() > 5.0:
		m.emprestar(m.limite_credito() * 0.5)
	elif m.estudio.divida > 0 and m.estudio.caixa > m.estudio.divida * 3.0:
		m.quitar(m.estudio.divida)
	if m.estudio.caixa > 150.0:
		for d in m.estudio.deps:
			if m.custo_melhoria(d) < m.estudio.caixa * 0.08:
				m.melhorar(d)


func verba() -> float:
	return m.estudio.caixa * 0.42


func _comecar() -> void:
	var melhor := {}
	var nota := -1.0
	for r in m.roteiros:
		var tam: float = verba() / float(Banco.generos[r.genero].orc)
		var n: float = r.leitura + minf(tam, 1.0) * 30.0 + m.demanda[r.genero] * 15.0
		if r.preco < m.estudio.caixa * 0.2 and n > nota:
			nota = n
			melhor = r
	if melhor:
		m.comprar_roteiro(melhor.id)


func _montar(f: Dictionary) -> void:
	var total := minf(verba(), float(Banco.generos[f.genero].orc) * 1.6)
	f.orcamento = snappedf(total * 0.72, 0.1)
	if f.diretor == "":
		_contratar(f, -1, total * 0.1)
	for i in f.papeis.size():
		if f.papeis[i].ator == "":
			_contratar(f, i, total * 0.16 * f.papeis[i].peso + 0.05)
	m.sinal_verde(f)


func _contratar(f: Dictionary, i: int, teto: float) -> void:
	var papel: Dictionary = f.papeis[i] if i >= 0 else {}
	var lista := []
	for id in m.vivos:
		var p := m.pessoa(id)
		if (p.papel == "diretor") != (i < 0) or not Elenco.livre(m, id) or (i >= 0 and (not Elenco.serve(m, id, papel) or f.papeis.any(func(x): return x.ator == id))):
			continue
		if m.negociacoes.get(id + "|" + str(f.id), {"fechada": false}).fechada:
			continue
		var av := Elenco.avaliar(m, id, f, papel)
		if av.pedido > teto or not av.aceita_conversar:
			continue
		var enc := Elenco.encaixe(m, id, f, papel) if i >= 0 else Elenco.encaixe_direcao(m, id, f)
		lista.append([enc + m.vivos[id].fama * 0.35, id, av.pedido])
	lista.sort_custom(func(a, b): return a[0] > b[0])
	if lista:
		m.propor(f, lista[0][1], i, lista[0][2], 0.0)


func _lancar(f: Dictionary) -> void:
	if not f.testado:
		m.testar_publico(f)
	if f.teste.publico < 40 and not f.refilmou and m.custo_refilmar(f) < m.estudio.caixa * 0.2:
		m.refilmar(f)
		return
	var mk: float = minf(m.estudio.caixa * 0.5, f.orcamento * 0.45 + 1.0)
	var tipo := "massivo" if f.orcamento > 80 else ("amplo" if mk > 6.0 else "limitado")
	var plano := {"digital": 0.0, "tv": 0.0, "imprensa": 0.0, "festival": 0.0}
	var bons := plano.keys().filter(func(c): return f.genero in Banco.mercado.marketing[c].bom)
	mk = maxf(0.0, minf(mk, m.estudio.caixa - float(Banco.mercado.estreias[tipo].custo)) - 0.1)
	for c in bons:
		plano[c] = mk / bons.size()
	var melhor := m.semana + 2
	for s in range(m.semana + 2, m.semana + 14):
		if Bilheteria.temporada(s % 52).mult > Bilheteria.temporada(melhor % 52).mult:
			melhor = s
	if not m.agendar(f, maxi(melhor, int(f.get("livre_em", 0))), tipo, plano):
		m.vender_direto(f)
