class_name SalasCasa
extends RefCounted
## O filme nas salas, contado como o mercado conta, e em casa: aluguel digital, serviços de streaming e Top 10.


## O nome do serviço numa placa com a cor dele. Não usa logotipo.
static func placa(id: String, tam := 15, larg := 0.0) -> Control:
	var l := Ui.rot(Plataformas.nome(id), tam, Color.WHITE, true)
	Ui.fixa(l, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.caixa(Color(Plataformas.dados(id).cor), 5, 6))
	p.add_child(l)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if larg > 0.0: p.custom_minimum_size.x = larg
	return p


# ---------------------------------------------------------------- streaming

static func streaming(t: Tela) -> Control:
	var m: Mundo = t.m
	var ids := Plataformas.ativas(m.ano())
	if ids.is_empty(): return Tela.vazio("O streaming ainda não existe", "Os primeiros serviços de filmes pela internet chegam em 2008.")
	ids.sort_custom(func(a, b): return Plataformas.assinantes(a, m.ano_f()) > Plataformas.assinantes(b, m.ano_f()))
	var id: String = t.est.get("svc", ids[0])
	if id not in ids: id = ids[0]
	var lista := Ui.coluna([], 5)
	for k in ids:
		var p := Plataformas.dados(k)
		var meus: int = m.filmes.values().filter(func(f): return f.has("no_ar") and f.no_ar.servico == k and m.semana <= int(f.no_ar.ate) and m.semana >= int(f.no_ar.desde)).size()
		var tx := Ui.coluna([Ui.rot(assina(Plataformas.assinantes(k, m.ano_f())), 13, Ui.CINZA), Ui.rot(Plataformas.QUER[p.quer] + ("  ·  %d seu%s" % [meus, "" if meus == 1 else "s"] if meus else ""), 13, Ui.TINTA)], 0)
		lista.add_child(Ui.clicavel(Ui.linha([placa(k, 14, 122), Ui.cresce(tx)], 10), t.muda.bind("svc", k), k == id, 7, Ui.PAINEL))
	return Ui.linha([Ui.larg(Tela.rola("svcs", lista), 282), Ui.enche(Tela.rola("top_" + id, _servico(t, id)), 1.0), Ui.larg(Tela.rola("meus_svc", _meus(t)), 296)], 18)


static func assina(v: float) -> String:
	return ("%d milhões de assinantes" % roundi(v)) if v >= 10.0 else (("%.1f milhões de assinantes" % v).replace(".", ",") if v >= 1.0 else "%d mil assinantes" % roundi(v * 1000.0))


static func _servico(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var p := Plataformas.dados(id)
	var gs := Ui.fluxo([], 6)
	for g in p.gosta: gs.add_child(Pecas.tarja(g, 14))
	var c := Ui.coluna([Ui.linha([placa(id, 26), Ui.cresce(Ui.coluna([Ui.linha([Bandeira.no(p.iso, 13), Ui.rot(assina(Plataformas.assinantes(id, m.ano_f())), 16, Ui.TINTA, true)], 7), Ui.rot(p.desc, 15, Ui.CINZA, false, true)], 3))], 16), gs], 12)
	var top := Plataformas.top(m, id)
	var g := Ui.grade(5, [], 4)
	for i in top.size():
		var x: Dictionary = top[i]
		var o: Dictionary = x.obra
		var num := Ui.tit(str(i + 1), 58 if i < 9 else 46, Ui.AMARELO if o.get("meu", false) else Ui.TINTA)
		num.size_flags_vertical = Control.SIZE_SHRINK_END
		var cab := Ui.linha([Ui.larg(num, 34 if i < 9 else 44), Poster.novo(m, o, 78)], 2)
		var it := Ui.coluna([cab, Ui.corta(Ui.rot(o.titulo, 14, Ui.AMARELO if o.get("meu", false) else Ui.TINTA, true)), Ui.rot(curto(x.v) + ("  ·  novo" if x.k == 0 else "  ·  %dª sem." % (x.k + 1)), 13, Ui.CINZA)], 3)
		it.custom_minimum_size.x = 116
		g.add_child(Ui.clicavel(it, t.jogo.abrir_obra.bind(o.id), false, 6))
	c.add_child(Tela.secao("Top 10 de filmes, semana de " + m.data_txt(m.semana), g if top.size() else Ui.rot("Nenhum lançamento recente neste serviço.", 15, Ui.CINZA)))
	var hist := []
	for a in range(int(p.de), m.ano() + 1): hist.append([a, Plataformas.assinantes(id, a)])
	if hist.size() > 2: c.add_child(Tela.secao("Assinantes, em milhões (estimativa)", Grafico.linha([{"nome": p.nome, "v": hist, "cor": Grafico.SERIE[0]}], {"alt": 130, "area": true, "min": 0.0, "fmt": func(v): return str(roundi(v)) if v >= 10 else ("%.1f" % v).replace(".", ","), "fmt_x": func(x): return str(int(x))})))
	c.add_child(Ui.rot("Audiência simulada nesta partida. Uma visualização é o filme visto do começo ao fim.", 13, Ui.CINZA, false, true))
	return c


static func curto(v: float) -> String:
	return ("%.1f mi" % v).replace(".", ",") if v >= 1.0 else "%d mil" % maxi(1, roundi(v * 1000.0))


static func _meus(t: Tela) -> Control:
	var m: Mundo = t.m
	var c := Ui.coluna([], 10)
	var fs := m.filmes.values().filter(func(f): return f.has("no_ar") and not f.get("empresa_anterior", false))
	fs.sort_custom(func(a, b): return a.no_ar.desde > b.no_ar.desde)
	c.add_child(Ui.tit("Seus filmes em casa", 26))
	if fs.is_empty():
		c.add_child(Ui.rot("Quando um filme sai de cartaz, os serviços fazem ofertas. Também dá para vender direto, sem passar pelas salas.", 15, Ui.CINZA, false, true))
		return c
	for f in fs.slice(0, 12): c.add_child(Ui.painel(em_casa(t, f, true), 12))
	return c


## Resumo do filme em casa: serviço, audiência, meta e aluguel digital.
static func em_casa(t: Tela, f: Dictionary, com_poster := false) -> Control:
	var m: Mundo = t.m
	var c := Ui.coluna([], 7)
	if f.has("no_ar"):
		var n: Dictionary = f.no_ar
		var topo := Ui.linha([placa(n.servico, 14), Ui.cresce(Ui.rot("chega em " + m.data_curta(n.desde) if m.semana < int(n.desde) else ("até " + m.data_curta(n.ate) if m.semana <= int(n.ate) else "contrato encerrado"), 13, Ui.CINZA))], 9)
		if com_poster: topo = Ui.linha([Poster.novo(m, f, 46), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(f.titulo, 16, Ui.TINTA, true)), topo], 5))], 10)
		c.add_child(Ui.clicavel(topo, t.jogo.abrir_filme.bind(f.id), false, 0) if com_poster else topo)
		if n.semanas:
			c.add_child(Ui.linha([Pecas.numero(curto(n.total), "visualizações", Ui.TINTA, 28), Pecas.numero("%dº" % n.melhor if int(n.melhor) > 0 else "fora", "melhor posição", Ui.TINTA, 28)], 20))
			c.add_child(Grafico.colunas(n.semanas.slice(0, 16), {"alt": 84, "limpo": true, "fmt": func(v): return curto(v), "cor": Grafico.SERIE[0]}))
			var quatro: float = n.semanas.slice(0, 4).reduce(func(a, b): return a + b, 0.0)
			c.add_child(Ui.rot("Meta de quatro semanas: %s de %s. %s" % [curto(quatro), curto(n.meta), ("Bônus de %s pago." % m.dinheiro(n.bonus) if quatro >= n.meta else "Sem bônus.") if n.pago else "Ainda contando."], 13, Ui.BOM if quatro >= n.meta else Ui.CINZA, false, true))
	if f.has("digital"): c.add_child(Ui.rot("Aluguel e compra digital: %s em %d semanas." % [m.dinheiro(f.digital.total), f.digital.semanas.size()], 14, Ui.TINTA, false, true))
	return c


# ---------------------------------------------------------------- salas

## Semana a semana como sai no jornal do setor.
static func carreira(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	var ls := Exibicao.carreira(f)
	if ls.is_empty(): return Control.new()
	var c := Ui.coluna([], 10)
	var x := Exibicao.multiplicador(f)
	var nums := Ui.linha([Pecas.numero(m.dinheiro(ls[0].fds), "fim de semana de estreia", Ui.TINTA, 32), Pecas.numero(("%.1f×" % x).replace(".", ","), "multiplicador", Ui.TINTA, 32)], 26)
	if m.ano0 + int(f.lancado) / 52 >= 1979: nums.add_child(Pecas.numero(Exibicao.saida(f), "nota na saída", Ui.cor_nota(f.publico_nota), 32))
	c.add_child(nums)
	c.add_child(Ui.rot(Exibicao.le_multiplicador(x), 14, Ui.CINZA, false, true))
	var cols := [["Semana", 62], ["Fim de sem.", 88], ["Queda", 58], ["Salas", 60], ["Por sala", 74], ["Total", 88]]
	var tab := Ui.coluna([], 2)
	var linha := func(v: Array, cor: Array, forte: bool) -> Control:
		var l := Ui.linha([], 6)
		for i in v.size():
			var r := Ui.rot(v[i], 14, cor[i], forte)
			l.add_child(Ui.larg(r if i == 0 else Ui.ao_lado(r), cols[i][1]))
		return l
	tab.add_child(linha.call(cols.map(func(q): return q[0]), cols.map(func(_q): return Ui.CINZA), false))
	for i in ls.size():
		var e: Dictionary = ls[i]
		var q: float = e.queda * 100.0
		tab.add_child(linha.call([str(i + 1), m.dinheiro(e.fds), "" if i == 0 else ("%+d%%" % roundi(q)).replace("-", "−"), Dados.milhar(e.salas), m.dinheiro(e.media / 1000000.0), m.dinheiro(e.total)],
			[Ui.CINZA, Ui.TINTA, Ui.BOM if q > -35.0 else (Ui.RUIM if q < -58.0 else Ui.TINTA), Ui.TINTA, Ui.TINTA, Ui.CINZA], false))
	c.add_child(tab)
	var d: Array = ls[0].dias
	var dias := []
	for i in 5: if d[i] > 0.0: dias.append([["Quinta à noite", "Sexta", "Sábado", "Domingo", "Segunda a quinta"][i], ls[0].bruta * d[i], Grafico.SERIE[0]])
	c.add_child(Tela.secao("A primeira semana", Grafico.barras(dias, {"nome": 122, "num": 92, "fmt": func(v): return m.dinheiro(v)})))
	var fo := Exibicao.formatos(m, f)
	if fo.size() > 1: c.add_child(Tela.secao("Por tipo de sala", Grafico.barras(fo.map(func(q): return [q[0], q[1] * 100.0, Grafico.SERIE[3]]), {"nome": 122, "num": 92, "max": 100.0, "fmt": func(v): return "%d%%" % roundi(v)})))
	return c


## Escolha da janela na mesa de estreia.
static func janela(t: Tela, P: Dictionary, f: Dictionary) -> Control:
	var m: Mundo = t.m
	var atual: int = P.get("janela", Exibicao.dias(m, f))
	var c := Ui.fluxo([], 8)
	for d in Exibicao.opcoes(m):
		var x: Array = Exibicao.JANELAS[d]
		c.add_child(t._opc(x[0], x[1], atual == d, func(): P.janela = d; t.refaz()))
	return Tela.secao("Quando chega em casa", c)
