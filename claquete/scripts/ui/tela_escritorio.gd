extends Tela
## Sala da presidência: metas do conselho, contas, setores e a história do estúdio.

func topo() -> Control:
	return abas("aba", [["mesa", "Mesa"], ["contas", "Contas"], ["setores", "Setores"], ["historia", "História"], ["trofeus", "Conquistas"]], "mesa")


func monta() -> Control:
	match est.get("aba", "mesa"):
		"contas": return _contas()
		"setores": return _setores()
		"historia": return _historia()
		"trofeus": return _conquistas()
	return _mesa()


# ---------------------------------------------------------------- mesa

func _mesa() -> Control:
	var a := m.resumo_ano(m.ano())
	var c := Ui.coluna([], 18)
	c.add_child(Ui.fluxo([Ui.bot("Abrir diretoria", jogo.ir.bind("diretoria"), true), Ui.bot("Minha carreira", jogo.ir.bind("fundador")), Ui.bot("Contratar", func(): jogo.estado("diretoria").aba = "selecao"; jogo.ir("diretoria")), Ui.bot("Criar filme", func(): jogo.estado("diretoria").aba = "ideias"; jogo.ir("diretoria"))]))
	var mt := Ui.linha([], 12)
	for t in m.metas:
		var v := _andamento(t, a)
		var cx := Ui.coluna([Pecas.maquina_forte(t.txt, 16, Pecas.TINTA_PAPEL, true), Pecas.maquina(v[1], 14, Pecas.CINZA_PAPEL), Ui.barra(v[0] * 100.0, Color("2f6b3c") if v[0] >= 1.0 else Color("8a6418"), 7)], 6)
		mt.add_child(Ui.cresce(Pecas.folha(cx, 14)))
	c.add_child(secao("O que o conselho espera de %d" % m.ano(), Ui.margem(mt, 2, 2, 6, 8)))
	c.add_child(secao("Caixa e prestígio", _curvas()))
	var cot := Ui.linha([Pecas.numero(str(a.filmes), "estreias no ano"), Pecas.numero(m.dinheiro(a.bilheteria), "bilheteria no ano"), Pecas.numero(m.dinheiro(m.estudio.faturou), "entrou", Ui.BOM), Pecas.numero(m.dinheiro(m.estudio.gastou), "saiu", Ui.RUIM), Pecas.numero(Mundo.gente_txt(float(m.estudio.seguidores) / 1e6) if m.estudio.seguidores >= 1000 else str(m.estudio.seguidores), "fãs do estúdio")], 34)
	c.add_child(cot)
	var pend := Ui.coluna([], 6)
	for s in _avisos(): pend.add_child(Ui.clicavel(Ui.linha([Icone.no(s[0], 22, s[3]), Ui.cresce(Ui.rot(s[1], 16, Ui.TINTA, false, true)), Icone.no("avante", 16, Ui.CINZA)], 12), s[2], false, 11, Ui.PAINEL))
	if pend.get_child_count() == 0: pend.add_child(Ui.rot("Nada parado na sua mesa.", 15, Ui.CINZA))
	var dir := Ui.coluna([secao("Esperando você", pend), secao("Últimas do estúdio", _notas())], 20)
	return Ui.linha([Ui.enche(rola("mesa", c), 1.7), Ui.enche(rola("mesa2", dir), 1.0)], 26)


func _andamento(t: Dictionary, a: Dictionary) -> Array:
	match t.tipo:
		"filmes": return [float(a.filmes) / t.alvo, "%d até agora" % a.filmes]
		"critica": return [clampf(a.critica / t.alvo, 0, 1) if a.filmes else 0.0, "média %d até agora" % int(a.critica) if a.filmes else "nenhuma estreia ainda"]
		"bilheteria": return [clampf(a.bilheteria / t.alvo, 0, 1), "%s até agora" % m.dinheiro(a.bilheteria)]
		"premio": return [1.0 if a.premios >= 1 else 0.0, "%d até agora" % a.premios]
		"lucro": return [1.0 if a.faturou > a.gastou else clampf(a.faturou / maxf(0.001, a.gastou), 0, 0.98), "saldo de %s" % m.dinheiro(a.faturou - a.gastou)]
	return [0.0, ""]


func _curvas() -> Control:
	if m.historico.size() < 3: return Ui.rot("Os gráficos começam depois das primeiras semanas.", 15, Ui.CINZA)
	var h := m.historico.slice(-130)
	var cx := h.map(func(x): return [m.ano0 + x.s / 52.0, x.caixa])
	var pr := h.map(func(x): return [m.ano0 + x.s / 52.0, x.prestigio])
	var fx := func(x): return str(int(x)) if absf(x - round(x)) < 0.02 else ("%.1f" % x).replace(".", ",")
	return Ui.linha([Ui.cresce(Ui.coluna([Ui.rot("Caixa", 14, Ui.CINZA), Grafico.linha([{"nome": "Caixa", "v": cx, "cor": Grafico.SERIE[2]}], {"alt": 190, "area": true, "fmt": func(v): return m.dinheiro(v), "fmt_x": fx})], 2)), Ui.cresce(Ui.coluna([Ui.rot("Prestígio", 14, Ui.CINZA), Grafico.linha([{"nome": "Prestígio", "v": pr, "cor": Grafico.SERIE[3]}], {"alt": 190, "min": 0.0, "max": 100.0, "fmt": func(v): return str(int(v)), "fmt_x": fx})], 2))], 22)


func _avisos() -> Array:
	var v := []
	for f in m.meus():
		var falta := m.motivo_sem_sinal(f) if f.fase == "desenvolvimento" else ""
		if f.fase == "desenvolvimento": v.append(["claquete", "%s: %s" % [f.titulo, falta if falta else "tudo pronto, falta o sinal verde."], jogo.abrir_filme.bind(f.id), Ui.BOM if falta == "" else Ui.MEDIO])
		elif f.fase == "pos" and not f.corte.get("seu", false): v.append(["tesoura", "%s está na montagem. O corte ainda é o da equipe." % f.titulo, func(): jogo.filme_sel = f.id; jogo.ir("montagem"), Ui.CINZA])
		elif f.fase == "pronto" and f.data < 0: v.append(["bilhete", "%s está pronto e sem data de estreia." % f.titulo, func(): jogo.filme_sel = f.id; jogo.ir("mercado"), Ui.RUIM])
	for s in m.series.values():
		if s.fase == "projeto" or s.fase == "desenvolvimento": v.append(["tv", "%s precisa de elenco e de um canal." % s.titulo, jogo.abrir_obra.bind(s.id), Ui.MEDIO])
	var novos: Array = m.olheiros.relatorios.filter(func(r): return r.estado == "novo")
	if novos: v.append(["binoculo", "%d relatório%s de olheiro para ler." % [novos.size(), "s" if novos.size() > 1 else ""], func(): jogo.estado("olheiros").aba = "caderno"; jogo.ir("olheiros"), Ui.MEDIO])
	for s in m.olheiros.equipe: if s.missao.is_empty(): v.append(["binoculo", "%s está sem busca marcada." % s.nome, func(): jogo.estado("olheiros").merge({"aba": "buscas", "olheiro": s.id}, true); jogo.ir("olheiros"), Ui.CINZA])
	if m.meus("desenvolvimento").is_empty() and m.meus().filter(func(f): return f.fase in Producao.FASES).size() < 2: v.append(["lapis", "Nenhuma história em desenvolvimento. Há %d roteiros à venda." % m.roteiros.size(), func(): jogo.ir("roteiros"), Ui.MEDIO])
	if m.estudio.caixa < m.custo_fixo() * 10: v.append(["dinheiro", "O caixa cobre só %d semanas de estrutura." % int(maxf(0.0, m.estudio.caixa) / m.custo_fixo()), func(): muda("aba", "contas"), Ui.RUIM])
	return v


func _notas() -> Control:
	var l := Ui.coluna([], 8)
	for n in m.noticias.filter(func(x): return x.tipo in ["estudio", "conquista", "producao", "premio"]).slice(0, 9):
		l.add_child(Ui.linha([Ui.larg(Ui.rot(m.data_curta(n.s).left(-5), 13, Ui.APAGADO), 52), Ui.cresce(Ui.rot(n.txt, 14, Ui.TINTA, false, true))], 8))
	return l


# ---------------------------------------------------------------- contas

func _contas() -> Control:
	var livre: float = m.estudio.caixa - m.comprometido()
	var c := Ui.coluna([], 18)
	c.add_child(Ui.linha([Pecas.numero(m.dinheiro(m.estudio.caixa), "em caixa", Ui.TINTA if m.estudio.caixa >= 0 else Ui.RUIM, 56), Pecas.numero(m.dinheiro(m.comprometido()), "já prometido às produções", Ui.MEDIO, 56), Pecas.numero(m.dinheiro(livre), "livre", Ui.BOM if livre >= 0 else Ui.RUIM, 56)], 44))
	c.add_child(_cascata(livre))
	var fs := m.filmes.values().filter(func(f): return f.gasto > 0.0)
	fs.sort_custom(func(a, b): return m.lucro(a) > m.lucro(b))
	var linhas := Ui.coluna([_linha_conta("Filme", "Gastou", "Recebeu", "Resultado", "", true)], 2)
	var tg := 0.0
	var tr := 0.0
	for f in fs:
		tg += f.gasto
		tr += f.receita
		var l := m.lucro(f)
		linhas.add_child(Ui.clicavel(_linha_conta(f.titulo, m.dinheiro(f.gasto), m.dinheiro(f.receita), m.dinheiro(l), "", false, Ui.BOM if l >= 0 else (Ui.RUIM if f.fase == "catalogo" else Ui.CINZA)), jogo.abrir_filme.bind(f.id), false, 5))
	linhas.add_child(Ui.separador())
	linhas.add_child(Ui.margem(_linha_conta("Total", m.dinheiro(tg), m.dinheiro(tr), m.dinheiro(tr - tg), "", true, Ui.BOM if tr >= tg else Ui.RUIM), 5, 2, 5, 2))
	c.add_child(secao("Resultado de cada filme", linhas))
	return Ui.linha([Ui.enche(rola("contas", c), 1.7), Ui.enche(rola("banco", _banco()), 1.0)], 28)


func _linha_conta(a: String, b: String, c: String, d: String, _e := "", forte := false, cor := Ui.TINTA) -> Control:
	return Ui.linha([Ui.cresce(Ui.corta(Ui.rot(a, 15, Ui.TINTA if not forte else Ui.CINZA, forte))), Ui.larg(Ui.ao_lado(Ui.rot(b, 15, Ui.CINZA)), 118), Ui.larg(Ui.ao_lado(Ui.rot(c, 15, Ui.CINZA)), 118), Ui.larg(Ui.ao_lado(Ui.rot(d, 15, cor, true)), 124)], 8)


## De onde sai e para onde vai o dinheiro nas próximas 26 semanas.
func _cascata(livre: float) -> Control:
	var rec := 0.0
	for r in m.recebiveis: rec += r.valor * minf(1.0, 26.0 / maxf(1.0, float(r.semanas))) if r.has("semanas") else r.valor
	var fixo := m.custo_fixo() * 26.0
	var jur := m.juros() * 26.0
	var it := [["Entra dos filmes já vendidos", rec, Ui.BOM.darkened(0.15)], ["Sai com a estrutura", fixo, Ui.RUIM.darkened(0.15)], ["Sai com as produções", m.comprometido(), Ui.RUIM.darkened(0.15)], ["Sai com juros", jur, Ui.RUIM.darkened(0.15)]]
	var fim: float = m.estudio.caixa + rec - fixo - m.comprometido() - jur
	return secao("Próximas 26 semanas, sem contar estreias novas", Ui.coluna([Grafico.barras(it, {"nome": 210, "num": 100, "fmt": func(v): return m.dinheiro(v)}), Ui.rot("Se nada novo estrear, sobram %s." % m.dinheiro(fim), 15, Ui.BOM if fim >= 0 else Ui.RUIM, true)], 8))


func _banco() -> Control:
	var c := Ui.coluna([], 14)
	var P := Pecas
	var lim := m.limite_credito()
	var folha := Ui.coluna([P.maquina_forte("BANCO", 20), P.maquina("Dívida de %s, a 9%% ao ano. Juros de %s por semana." % [m.dinheiro(m.estudio.divida), m.dinheiro(m.juros())] if m.estudio.divida > 0 else "Nenhuma dívida em aberto.", 15), P.maquina("Limite disponível: %s." % m.dinheiro(lim), 15)], 10)
	var val := P.maquina_forte("", 17)
	var v0: float = est.get("quer", snappedf(lim * 0.3, 0.001))
	est.quer = minf(v0, lim)
	val.text = m.dinheiro(est.quer)
	folha.add_child(Ui.linha([Ui.cresce(P.maquina("Pegar emprestado", 14, P.CINZA_PAPEL)), val]))
	folha.add_child(Ui.desliza(est.quer, 0, maxf(0.001, lim), maxf(0.0001, lim / 100.0), func(x): est.quer = x; val.text = m.dinheiro(x)))
	folha.add_child(P.bot_papel("Assinar", func():
		if est.quer <= 0.0: return
		m.emprestar(est.quer)
		m.salvar()
		jogo.avisar("O banco depositou %s." % m.dinheiro(est.quer))
		est.erase("quer")
		jogo.atualizar()))
	if m.estudio.divida > 0:
		for q in [0.25, 1.0]:
			var v: float = minf(m.estudio.divida * q, maxf(0.0, m.estudio.caixa))
			if v > 0.0: folha.add_child(P.bot_papel("Pagar %s" % m.dinheiro(v), func(): m.quitar(v); m.salvar(); jogo.atualizar()))
	c.add_child(Ui.margem(P.folha(folha, 20), 2, 4, 8, 10))
	var r := Ui.coluna([], 4)
	for x in m.recebiveis.slice(0, 12): r.add_child(Ui.linha([Ui.cresce(Ui.corta(Ui.rot(m.obra(x.filme).get("titulo", "Contrato"), 14))), Ui.rot("%s em %d sem." % [m.dinheiro(x.valor), int(x.get("semanas", 1))], 14, Ui.BOM)]))
	if m.recebiveis.is_empty(): r.add_child(Ui.rot("Nada a receber por enquanto.", 14, Ui.CINZA))
	c.add_child(secao("A receber", r))
	return c


# ---------------------------------------------------------------- setores

func _setores() -> Control:
	var g := Ui.grade(3, [], 16)
	for k in Banco.mercado.departamentos:
		var d: Dictionary = Banco.mercado.departamentos[k]
		var n := m.nivel(k)
		var custo := m.custo_melhoria(k)
		var pontos := Control.new()
		pontos.custom_minimum_size = Vector2(150, 16)
		pontos.draw.connect(func():
			for i in 5: pontos.draw_style_box(Ui.caixa(Ui.destaque if i < n else Color("2b3343"), 3), Rect2(i * 30, 2, 26, 12)))
		var b := Ui.bot("Ampliar por %s" % m.dinheiro(custo) if n < 5 else "No topo", func():
			if m.melhorar(k):
				m.salvar()
				jogo.avisar("%s chegou ao nível %d." % [d.nome, m.nivel(k)])
				jogo.atualizar(), n < 5 and custo <= m.estudio.caixa - m.comprometido())
		b.disabled = n >= 5 or custo > m.estudio.caixa
		var cx := Ui.coluna([_sala(k, n), Ui.linha([Ui.cresce(Ui.tit(d.nome, 30)), Ui.rot("Nível %d" % n, 15, Ui.CINZA)]), pontos, Ui.rot(d.efeito, 15, Ui.CINZA, false, true), b], 8)
		var p := Ui.painel(cx, 14)
		Ui.cresce(p)
		g.add_child(p)
	return rola("setores", Ui.coluna([g, Ui.rot("A estrutura custa %s por semana. Cada nível aumenta essa conta." % m.dinheiro(m.custo_fixo()), 15, Ui.CINZA)], 14))


## Lugar reservado ao diorama do setor.
func _sala(k: String, n: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(200, 118)
	c.draw.connect(func():
		var ic := Icone.tex(Banco.mercado.departamentos[k].icone, 72, Ui.destaque)
		c.draw_style_box(Ui.caixa(Color("12161e"), 4), Rect2(Vector2.ZERO, c.size))
		for i in 7: c.draw_line(Vector2(c.size.x * i / 6.0, c.size.y), Vector2(c.size.x * 0.5 + (i - 3) * 22.0, 36), Color(1, 1, 1, 0.05), 1)
		c.draw_texture_rect(ic, Rect2(c.size * 0.5 - Vector2(36, 36), Vector2(72, 72)), false))
	return c


# ---------------------------------------------------------------- história

func _historia() -> Control:
	var v := m.anuario.duplicate()
	v.append(m.resumo_ano(m.ano()))
	var c := Ui.coluna([], 18)
	if v.size() > 2:
		var fx := func(x): return str(int(x))
		c.add_child(Ui.linha([Ui.cresce(secao("Bilheteria por ano", Grafico.colunas(v.map(func(a): return a.bilheteria), {"alt": 170, "rotulos": v.map(func(a): return a.ano), "fmt": func(x): return m.dinheiro(x)}))), Ui.cresce(secao("Crítica média", Grafico.linha([{"nome": "Crítica", "v": v.filter(func(a): return a.filmes > 0).map(func(a): return [a.ano, a.critica]), "cor": Grafico.SERIE[3]}], {"alt": 170, "min": 0.0, "max": 100.0, "fmt": func(x): return str(int(x)), "fmt_x": fx})))], 24))
	var l := Ui.coluna([], 4)
	v.reverse()
	for a in v:
		var tops := ", ".join(a.topo.map(func(t): return t[1]))
		l.add_child(Ui.painel(Ui.linha([Ui.larg(Ui.tit(str(a.ano), 40, Ui.destaque.lightened(0.25)), 84), Ui.larg(Ui.coluna([Ui.rot("%d estreia%s" % [a.filmes, "" if a.filmes == 1 else "s"], 15, Ui.TINTA, true), Ui.rot("crítica %d" % int(a.critica) if a.filmes else "sem estreias", 13, Ui.CINZA)], 0), 110), Ui.larg(Ui.coluna([Ui.rot(m.dinheiro(a.bilheteria), 15, Ui.TINTA, true), Ui.rot(Mundo.gente_txt(a.ingressos) + " de ingressos" if a.ingressos >= 1.0 else Mundo.gente_txt(a.ingressos) + " ingressos", 13, Ui.CINZA)], 0), 170), Ui.larg(Ui.coluna([Ui.rot(m.dinheiro(a.faturou - a.gastou), 15, Ui.BOM if a.faturou >= a.gastou else Ui.RUIM, true), Ui.rot("resultado", 13, Ui.CINZA)], 0), 110), Ui.larg(Pecas.corpo_icone("trofeu", str(a.premios), Ui.AMARELO if a.premios else Ui.APAGADO, 16), 60), Ui.cresce(Ui.coluna([Ui.rot("Mais vistos no mundo", 13, Ui.CINZA), Ui.corta(Ui.rot(tops, 14))], 0))], 14), 10))
	c.add_child(secao("Ano a ano", l))
	return rola("hist", c)


func _conquistas() -> Control:
	var g := Ui.grade(3, [], 12)
	for k in Mundo.CONQUISTAS:
		var x: Array = Mundo.CONQUISTAS[k]
		var tem: bool = m.conquistas.has(k)
		var p := Ui.painel(Ui.linha([Icone.no("trofeu" if tem else "cadeado", 40, Ui.AMARELO if tem else Color("48536a")), Ui.cresce(Ui.coluna([Ui.rot(x[0], 18, Ui.TINTA if tem else Ui.CINZA, true), Ui.rot(x[1], 14, Ui.CINZA, false, true), Ui.rot(m.data_txt(m.conquistas[k]) if tem else "", 13, Ui.AMARELO)], 1))], 14), 14)
		g.add_child(Ui.cresce(p))
	return rola("conq", Ui.coluna([Ui.rot("%d de %d conquistas" % [m.conquistas.size(), Mundo.CONQUISTAS.size()], 16, Ui.CINZA), g], 12))
