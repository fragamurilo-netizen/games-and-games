extends RefCounted
## Contratos, datas de corte e competição por salas. Exercita o mesmo relógio da carreira.

static func rodar(t: RefCounted) -> void:
	_temporada(t, "novela", 120)
	_temporada(t, "curta", 10)
	_datas(t)
	_sessoes(t)


static func _avancar(m: Mundo) -> void:
	while m.pendencias: m.decidir(0)
	m.avancar()


static func _temporada(t: RefCounted, formato: String, n: int) -> void:
	var m := Mundo.novo("Sala de roteiro", "gigante", 2015, "BR", 9)
	var s := Series.criar(m, {"formato": formato, "genero": "drama"})
	Series.escalar(m, s)
	s.blocos = [0.8, 1.0, 1.3]
	t.ok(Series.gravar_piloto(m, s), "piloto de " + formato)
	for i in 5: _avancar(m)
	while m.pendencias: m.decidir(0)
	t.ok(s.fase == "producao", "contrato da primeira temporada de " + formato)
	var id: String = s.id
	var vaga := "teste_mercado_" + formato
	var base: float = s.gasto
	var total: float = s.custo_ep * (n / 3 * 1.8 + (n - (n / 3) * 2) * 1.3) if n % 3 == 0 else s.custo_ep * (4 * 1.8 + 2 * 1.3)
	for p in s.papeis: total += p.cache
	var prazo := 14 if formato == "novela" else 5
	var previstos := []
	for i in prazo:
		if i == prazo / 2:
			t.ok(m.salvar(vaga) == OK, "salvar no meio das diárias de " + formato)
			m = Mundo.abrir(vaga)
			s = m.series[id]
		var parcelas := Series.parcelas(s)
		var futuro: float = parcelas.reduce(func(a, v): return a + v, 0.0)
		var falta: float = total - (s.gasto - base)
		previstos.append([m.comprometido(), s.gasto])
		t.ok(parcelas.size() == prazo - i and is_equal_approx(futuro, falta) and is_equal_approx(futuro, m.comprometido()), "parcelas futuras de %s na semana %d" % [formato, i])
		_avancar(m)
	for p in previstos: t.ok(is_equal_approx(p[0], s.gasto - p[1]), "o compromisso de %s bateu com todos os pagamentos efetivos" % formato)
	t.ok(is_zero_approx(m.comprometido()) and is_equal_approx(s.gasto - base, total), "temporada integralmente paga")
	for i in 35:
		if s.fase != "no_ar": break
		_avancar(m)
	var temp: Dictionary = s.temporadas[0]
	t.ok(temp.aud.size() == n and temp.abandono.size() == n and temp.conclusao.size() == n, "uma medição por episódio de " + formato)
	t.ok(is_equal_approx(temp.receita, s.licenca * n), "canal pagou cada episódio de " + formato)
	t.ok(Series.exportar(m, s, "KR") and not Series.exportar(m, s, "KR"), "não vende duas vezes a temporada na Coreia")
	print("  %s · %d episódios · %d parcelas · %s pagos e previstos" % [formato, n, prazo, m.dinheiro(total)])
	DirAccess.remove_absolute(Mundo.PASTA + "/" + vaga + ".sav")


static func _datas(t: RefCounted) -> void:
	var m := Mundo.novo("Filme no tempo", "gigante", 2026, "BR", 92)
	var primeiro := {}
	for o in Rivais.calendario(m, 2026):
		if not primeiro or o.semana < primeiro.semana: primeiro = o
	for i in primeiro.semana: _avancar(m)
	var obra := m.obra(primeiro.id)
	t.ok(is_equal_approx(obra.bil, Rivais.renda_semana(obra, 0)) and obra.est, "primeira semana histórica sem o total do futuro")
	t.ok(m.gerados[2027].all(func(o): return is_zero_approx(o.bil)), "nenhuma renda contratada na geração")
	while m.semana < 51: _avancar(m)
	t.ok(m.salvar("mercado_virada") == OK, "salvar antes da virada")
	var outra := Mundo.abrir("mercado_virada")
	var atual := {}
	for k in 12:
		_avancar(m)
		_avancar(outra)
		var candidatos := Rivais.maiores(m, 2027, 2027, 200)
		if candidatos:
			atual = candidatos[0]
			break
	t.ok(atual and atual.semanas_bil.size() == 1 and is_equal_approx(atual.bil, atual.semanas_bil[0]), "ranking da estreia do rival")
	var s := m.semana
	var observada: float = atual.bil
	var linha := Dados.base(m).filter(func(r): return r[Dados.ID] == atual.id)
	t.ok(linha.size() == 1 and is_equal_approx(linha[0][Dados.BIL], observada / Banco.indice(2027)), "dados até a estreia")
	for k in 5:
		_avancar(m)
		_avancar(outra)
	t.ok(m.rng.state == outra.rng.state and m.obra(atual.id).semanas_bil == outra.obra(atual.id).semanas_bil, "salvar preserva a competição semanal")
	var edicao := Rivais.parada(m, s, 500).filter(func(x): return x.obra.id == atual.id)
	t.ok(edicao and is_equal_approx(edicao[0].obra.bil, observada) and is_equal_approx(edicao[0].total, observada), "reler edição antiga mostra a renda da época")
	print("  %s · só %s na estreia · %s após seis semanas" % [atual.titulo, m.dinheiro(observada), m.dinheiro(m.obra(atual.id).bil)])
	DirAccess.remove_absolute(Mundo.PASTA + "/mercado_virada.sav")


static func _sessoes(t: RefCounted) -> void:
	var m := Mundo.novo("Exibição", "medio", 2027, "BR", 48)
	var a := {"id": "R1", "genero": "drama", "circuitos": {"BR": 250.0}, "semanas_bil": [], "bil": 0.0,
		"critica": 74.0, "ret": 0.65, "escala": 85.0}
	var b := a.duplicate(true)
	b.id = "R2"
	var c := a.duplicate(true)
	c.id = "R3"
	c.circuitos = {"KR": 80.0}
	Rivais.Circuito.rodar(m, [], [c])
	var coreia: float = c.bil
	c.semanas_bil.clear()
	c.erase("em_sala")
	c.bil = 0.0
	var d := a.duplicate(true)
	var e := b.duplicate(true)
	Rivais.Circuito.rodar(m, [], [a, b, c])
	t.ok(is_equal_approx(coreia, c.bil), "uma exclusiva brasileira não tira salas da Coreia")
	for p in m.mercado_vivo.oferta.values():
		t.ok(p.ocupadas + p.arquivo + p.reserva <= p.sessoes, "oferta de sessões finita")
	Rivais.Circuito.rodar(m, [], [e, d])
	t.ok(is_equal_approx(a.bil, d.bil) and is_equal_approx(b.bil, e.bil), "a ordem não compra a melhor sala")
