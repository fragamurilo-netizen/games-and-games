extends RefCounted
## Botões que fazem a tarefa: cada um precisa existir na hora certa, cobrar o que diz e deixar a partida inteira.


static func rodar(t: Variant) -> void:
	_festival(t)
	var m := Mundo.novo("Atalho", "medio", 2025, "US", 77, 2)
	m.estudio.caixa = 300.0
	var rs := Atalhos.lista(m, "roteiros")
	t.ok(rs.size() == 2 and rs[0].custo > 0.0, "a casa de roteiros oferece comprar e produzir")
	if rs.is_empty(): return
	var caixa: float = m.estudio.caixa
	t.ok(rs[0].faz.call() != "" and is_equal_approx(m.estudio.caixa, caixa - rs[0].custo), "comprar cobra o preço do botão")
	var f: Dictionary = m.filmes.values().filter(func(x): return x.estudio == "jogador")[0]
	t.ok(Atalhos.lista(m, "filmes", f.id).any(func(a): return a.id == "escalar"), "filme sem equipe oferece contratar todo mundo")
	# escalação
	f.orcamento = Producao.orc_ideal(m, f)
	var antes := m.rng.state
	var ini := Time.get_ticks_msec()
	var listas := {}
	for c in Producao.falta_cargos(f): listas[c] = Atalhos.candidatos(m, f, c)
	print("    candidatos de %d cargos em %d ms" % [listas.size(), Time.get_ticks_msec() - ini])
	t.ok(m.rng.state == antes, "olhar candidatos não mexe no sorteio da partida")
	var medias := {}
	for e in Atalhos.ESTILOS:
		var p := Atalhos.proposta(f, listas, e)
		var ids := p.values().map(func(x): return x.id)
		var unicos := {}
		for id in ids: unicos[id] = true
		t.ok(p.size() >= listas.size() - 1 and unicos.size() == ids.size(), "estilo %s: %d de %d cargos, ninguém repetido" % [e, p.size(), listas.size()])
		medias[e] = [p.values().reduce(func(a, x): return a + x.fama, 0.0) / p.size(), p.values().reduce(func(a, x): return a + x.pede, 0.0), p.values().reduce(func(a, x): return a + x.talento, 0.0) / p.size(), p.values().filter(func(x): return x.inventado).size()]
	print("    ", medias)
	t.ok(medias.estrelas[0] > medias.equilibrio[0] and medias.estrelas[0] > medias.revelacoes[0] + 15.0, "nomes famosos têm mais fama")
	t.ok(medias.economia[1] <= medias.equilibrio[1] and medias.economia[1] < medias.estrelas[1], "economia custa menos")
	t.ok(medias.premio[2] >= medias.equilibrio[2], "talento puro tem mais talento")
	t.ok(medias.inventados[3] >= medias.equilibrio[3] and medias.inventados[3] >= 3, "só inventados traz inventados")
	var a := Atalhos.proposta(f, listas, "equilibrio")
	var preso: String = a.keys()[1]
	var b := Atalhos.proposta(f, listas, "estrelas", {}, {preso: a[preso]})
	t.ok(b[preso].id == a[preso].id, "quem está no cadeado fica")
	t.ok(b.values().filter(func(x): return x.id == a[preso].id).size() == 1, "e não aparece em outro cargo")
	var pula := {}
	for c in listas: pula[c] = 1
	var c2 := Atalhos.proposta(f, listas, "equilibrio", pula)
	t.ok(a.keys().filter(func(c): return c2[c].id != a[c].id).size() >= a.size() - 1, "outras opções trocam os nomes")
	t.ok(Atalhos.contratar(m, f, a) == a.size() and Producao.falta(f).size() == listas.size() - a.size(), "contratar fecha os cargos")
	var menores := Producao.gente(f).filter(func(id): return Mirins.menor(m, id))
	t.ok(menores.all(func(id): return m.novatos.has(id)), "jovem no elenco é sempre inventado")
	# filme inteiro por conta da Lia
	var x := Atalhos.lista(m, "roteiros").filter(func(k): return k.id == "tocar")
	t.ok(x.size() == 1 and x[0].faz.call() != "", "comprar e produzir por mim")
	var g: Dictionary = m.filmes.values().filter(func(k): return k.get("auto", false))[0]
	for i in 170:
		if g.fase in ["cartaz", "catalogo"]: break
		while m.pendencias: m.decidir(0)
		m.avancar()
	t.ok(g.fase in ["cartaz", "catalogo"], "o filme da Lia estreia sozinho (parou em %s, semana %d)" % [g.fase, m.semana])
	t.ok(f.fase == "desenvolvimento", "o filme que a pessoa não entregou fica parado")
	g.auto = true
	# talentos, diretoria e outros lugares
	var v := Atalhos.lista(m, "olheiros")
	for k in ["olheiro", "viajar"]:
		var q := v.filter(func(z): return z.id == k)
		if q: t.ok(q[0].faz.call() != "", "talentos: " + q[0].txt)
	t.ok(m.olheiros.equipe.all(func(s): return not s.missao.is_empty()) or Atalhos.lista(m, "olheiros").any(func(z): return z.id == "viajar"), "olheiro parado sempre tem botão")
	for i in 16:
		while m.pendencias: m.decidir(0)
		m.avancar()
	v = Atalhos.lista(m, "olheiros").filter(func(z): return z.id in ["assinar", "aulas"])
	for q in v: t.ok(q.faz.call() != "", "talentos: " + q.txt)
	for l in ["roteiros", "filmes", "montagem", "atelie", "mercado", "viagens", "olheiros", "estrelato", "diretoria", "escritorio", "series", "selo", "jornal", "dados"]:
		for q in Atalhos.lista(m, l, f.id): t.ok(q.txt != "" and q.dica != "" and (q.id == "escalar" or q.faz.is_valid()), "%s: %s" % [l, q.txt])
	var d := Atalhos.vagas_diretoria(m)
	if d:
		var n: int = m.diretoria.equipe.size()
		Atalhos.diretoria(m)
		t.ok(m.diretoria.equipe.size() > n, "a chefia foi contratada (%d)" % (m.diretoria.equipe.size() - n))


## A Lia enxerga o festival que combina com o filme pronto, respeita a primeira exibição e a tarefa inscreve de verdade.
static func _festival(t: Variant) -> void:
	var m := Mundo.novo("Festival", "medio", 2012, "BR", 334)
	m.estudio.prestigio = 100.0
	m.estudio.caixa = 50.0
	var f := m.comprar_roteiro(m.roteiros[0].id)
	f.fase = "pronto"
	f.critica = 90.0
	var tarefa := {}
	for i in 52:
		for x in Assistente.tarefas(m): if x.id == "festival|" + f.id: tarefa = x
		if tarefa: break
		m.semana += 1
	t.ok(not tarefa.is_empty(), "a Lia sugere um festival para um filme bom")
	if tarefa.is_empty(): return
	var c := Premios.festival(tarefa.fest)
	t.ok(Viagens.aberto(m, c) and Viagens.semanas_ate(m, c) <= 16 and Viagens.chance(m, f, c) >= 0.45, "a inscrição está aberta em %s e a chance é boa" % c.nome)
	f.circuito = [["BR", "salas", m.semana]]
	var outro := Assistente.melhor_festival(m, f)
	t.ok(outro.is_empty() or not Viagens.exclusivo(outro), "filme que já passou não vai para festival de primeira exibição")
	f.circuito = []
	t.ok(Assistente.fazer(m, tarefa) != "" and f.fest_fase == "inscrito" and f.festival == tarefa.fest, "a tarefa inscreve em " + c.nome)
	t.ok(Assistente.melhor_festival(m, f).is_empty(), "filme já inscrito não recebe outro convite")
