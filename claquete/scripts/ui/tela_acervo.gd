extends Tela
## Acervo do cinema: a locadora com as prateleiras, os movimentos da história, a sabatina, a coleção de quem joga e a ficha de cada obra.

const MADEIRA := Color("5a3d26")


func topo() -> Control:
	if est.get("obra", "") != "" and not m.obra(est.obra).is_empty(): return Ui.linha([Ui.bot_ic("voltar", muda.bind("obra", ""), "Voltar ao acervo", 16, "Acervo")])
	return abas("aba", [["prateleiras", "Prateleiras"], ["movimentos", "História do cinema"], ["sabatina", "Sabatina"], ["colecao", "Minha coleção"]], "prateleiras")


func monta() -> Control:
	var id: String = est.get("obra", "")
	if id != "" and not m.obra(id).is_empty(): return _obra(m.obra(id))
	match est.get("aba", "prateleiras"):
		"movimentos": return _movimentos()
		"sabatina": return _sabatina()
		"colecao": return _colecao()
	return _prateleiras()


# ---------------------------------------------------------------- prateleiras

func _capa(id: String, w: float) -> Control:
	var o := m.obra(id)
	if o.is_empty(): return null
	var c := Ui.clicavel(Poster.novo(m, o, w), jogo.abrir_obra.bind(id), false, 2)
	c.tooltip_text = "%s (%d)\n%s%s" % [o.titulo, o.ano, Banco.genero(o.genero), ", nota %d" % int(o.critica) if o.critica > 0 else ""]
	c.size_flags_vertical = SIZE_SHRINK_END
	return c


## Tábua de madeira com as capas em pé.
func _tabua(ids: Array, w: float) -> Control:
	var fila := Ui.linha([], 7)
	fila.custom_minimum_size.y = w * 1.5 + 4
	for id in ids:
		var c := _capa(id, w)
		if c: fila.add_child(c)
	if Ui.cel: fila = Ui.linha([InicioCel.de_lado(fila)])
	var t := PanelContainer.new()
	var sb := Ui.caixa(MADEIRA, 2, 0)
	sb.border_width_top = 2
	sb.border_color = MADEIRA.lightened(0.25)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(0, 5)
	t.add_theme_stylebox_override("panel", sb)
	t.custom_minimum_size.y = 13
	return Ui.coluna([Ui.margem(fila, 10, 0, 10, 0), t], 0)


func _filtrado() -> bool:
	return ["texto", "genero", "pais", "dec"].any(func(k): return est.get(k, "") is String and est.get(k, "") != "" or est.get(k, 0) is int and est.get(k, 0) != 0) or est.get("tipo", "") != ""


func _prateleiras() -> Control:
	var busca := LineEdit.new()
	busca.placeholder_text = "Título do filme ou da série"
	busca.text = est.get("texto", "")
	busca.clear_button_enabled = true
	busca.text_submitted.connect(func(t): muda("texto", t))
	busca.text_changed.connect(func(t): if t == "" and est.get("texto", "") != "": muda("texto", ""))
	var decs := [[0, "Qualquer época"]]
	for d in range(m.ano() / 10 * 10, 1909, -10): decs.append([d, "%d a %d" % [d, mini(d + 9, m.ano())]])
	var isos: Array = Banco.paises.keys().map(func(p): return [p, Banco.pais(p)])
	isos.sort_custom(func(a, b): return Banco.simples(a[1]) < Banco.simples(b[1]))
	var c := Ui.coluna([busca, Ui.escolha([["", "Tudo"], ["filmes", "Filmes"], ["series", "Séries"]], est.get("tipo", ""), muda.bind("tipo"), 14)], 9)
	for q in [["Época", decs, "dec", 0], ["Gênero", [["", "Todos"]] + Banco.GEN.map(func(g): return [g, Banco.genero(g)]), "genero", ""], ["País", [["", "Mundo todo"]] + isos, "pais", ""], ["Ordem", [["fama", "Mais lembrados"], ["nota", "Melhor nota"], ["ano", "Mais novos"], ["antigo", "Mais antigos"], ["bil", "Maior bilheteria"]], "ordem", "fama"]]:
		c.add_child(Ui.rot(q[0], 14, Ui.CINZA))
		var k := 0
		for i in q[1].size(): if q[1][i][0] == est.get(q[2], q[3]): k = i
		var b := Ui.opcoes(q[1].map(func(x): return x[1]), k, func(i): muda(q[2], q[1][i][0]))
		b.fit_to_longest_item = false
		b.clip_text = true
		c.add_child(b)
	if _filtrado(): c.add_child(Ui.bot("Voltar à entrada", func(): for k in ["texto", "genero", "pais", "dec", "tipo", "ordem", "n"]: est.erase(k); refaz()))
	c.add_child(Ui.bot("Pegar um ao acaso", func():
		var v := Acervo.prateleira(m, _pedido(600))
		if v: jogo.abrir_obra(v.pick_random()), true))
	c.add_child(Ui.rot("%s filmes e %s séries na casa" % [Dados.milhar(Dados.base(m).size()), Dados.milhar(Banco.S.reduce(func(a, s): return a + (1 if int(s[3]) <= m.ano() else 0), 0))], 13, Ui.CINZA, false, true))
	var e := Ui.coluna([], 20)
	if _filtrado():
		var n: int = est.get("n", 56)
		var v := Acervo.prateleira(m, _pedido(n + 1))
		if v.is_empty(): return filtrado("Escolher na estante", Ui.painel(c, 14), vazio("Prateleira vazia", "Nenhuma obra com esse recorte até aqui."), 262)
		var cada := 3 if Ui.cel else 9
		for i in range(0, mini(n, v.size()), cada): e.add_child(_tabua(v.slice(i, mini(n, i + cada)), 112 if Ui.cel else 126))
		if v.size() > n: e.add_child(Ui.bot("Mostrar mais", muda.bind("n", n + 54)))
	else:
		for x in Acervo.estantes(m):
			var v := Acervo.prateleira(m, x.o.merged({"quantos": 11}))
			if v.size() < 3: continue
			var ir := func():
				est.merge({"tipo": x.o.get("tipo", "filmes"), "genero": x.o.get("genero", ""), "pais": x.o.get("pais", ""), "dec": int(x.o.get("de", 0)) / 10 * 10, "ordem": x.o.get("ordem", "fama") if x.o.get("ordem", "fama") in ["fama", "nota", "ano"] else "fama"}, true)
				refaz()
			e.add_child(Ui.coluna([Ui.linha([Ui.tit(x.nome, 25, Ui.destaque.lightened(0.35)), Ui.espaco(), Ui.bot("Ver todos", ir) if not x.o.has("joias") and not x.o.has("tombos") else Control.new()]), _tabua(v, 103)], 4))
	return filtrado("Escolher na estante", Ui.painel(c, 14), rola("estantes", Ui.margem(e, 0, 0, 14, 16)), 262, int(_filtrado()))


func _pedido(n: int) -> Dictionary:
	var o := {"tipo": est.get("tipo", "filmes") if est.get("tipo", "") != "" else "filmes", "texto": est.get("texto", ""), "genero": est.get("genero", ""), "pais": est.get("pais", ""), "ordem": est.get("ordem", "fama"), "quantos": n}
	var d: int = est.get("dec", 0)
	if d: o.merge({"de": d, "ate": d + 9})
	return o


# ---------------------------------------------------------------- movimentos

func _movimentos() -> Control:
	var v := Acervo.movimentos(m)
	var id: String = est.get("mov", "")
	var x: Dictionary = v[-1]
	for q in v: if q.id == id: x = q
	if id == "": for q in v: if m.estudio.pais in q.iso: x = q
	var lm := LinhaMovimentos.novo(v, m.ano(), x.id, muda.bind("mov"))
	var cor: Color = LinhaMovimentos.COR[x.regiao]
	var tr := Ui.fluxo([], 8)
	for t in x.tracos: tr.add_child(Ui.etiqueta(t, cor.darkened(0.6), Ui.TINTA, 14))
	var esq := Ui.coluna([Ui.tit(x.nome, 44, cor.lightened(0.35)), Ui.linha([Bandeira.no(x.iso[0], 16), Ui.rot("%d a %s" % [x.de, str(int(x.ate)) if int(x.ate) < m.ano() else "hoje"], 16, Ui.CINZA)], 8), Ui.rot(x.txt, 18, Ui.TINTA, false, true), tr], 12)
	var g := Ui.fluxo([], 8)
	for i in Acervo.gente_do(x):
		var q := Banco.id_de(i)
		if Elenco.idade(m, q) >= 18: g.add_child(Pecas.cartao(m, q, jogo.abrir_pessoa.bind(q), {"w": 104.0}))
	var fs := Acervo.filmes_do(m, x)
	var dir := Ui.coluna([], 14)
	for i in range(0, mini(fs.size(), 25), 5): dir.add_child(_tabua(fs.slice(i, i + 5).map(func(k): return "Q%d" % int(Banco.F[k][0])), 98))
	if fs.is_empty(): dir.add_child(Ui.rot("O acervo ainda não tem cópia dos filmes desta época.", 15, Ui.CINZA, false, true))
	esq.add_child(secao("O que ver" if fs.size() < 2 else "O que ver, de %d no acervo" % fs.size(), dir))
	if g.get_child_count(): esq.add_child(secao("Quem fez", g))
	return Ui.linha([Ui.enche(rola("movl", lm)), lateral(rola("mov|" + x.id, Ui.margem(esq, 0, 0, 12, 14)), 590)], 26)


# ---------------------------------------------------------------- ficha da obra

func _obra(o: Dictionary) -> Control:
	var serie: bool = o.get("serie", false)
	# --- a capa e o que quem joga acha
	var nota_: float = m.acervo.notas.get(o.id, 0.0)
	var est_ := Ui.linha([], 2)
	for k in 5:
		est_.add_child(Ui.bot_ic("estrela" if k < nota_ else "estrela_o", func(): Acervo.avaliar(m, o.id, k + 1.0); refaz(), "Dar %d %s" % [k + 1, "estrela" if k == 0 else "estrelas"], 20))
	var quer: bool = o.id in m.acervo.quer
	var esq := Ui.coluna([Poster.novo(m, o, 300), secao("Minha nota", est_), Ui.bot("Na minha lista" if quer else "Quero ver", func(): Acervo.querer(m, o.id); refaz())], 12)
	if not serie: esq.add_child(Ui.bot("Comparar com outro filme", func(): jogo.estado("dados").merge({"aba": "duelo", "duelo": "filme", "filme0": o.id}, true); jogo.ir("dados")))
	# --- o centro
	var orig: String = (Banco.S if serie else Banco.F)[o.i][2] if o.has("i") else ""
	var meta := Ui.fluxo([Bandeira.no(o.pais, 18), Ui.rot(Banco.pais(o.pais), 16, Ui.CINZA), Ui.rot("%d%s" % [o.ano, " a %d" % o.fim if serie and int(o.get("fim", 0)) > int(o.ano) and int(o.fim) <= m.ano() else ""], 16, Ui.TINTA, true), Pecas.tarja(o.genero, 14)], 10)
	if o.genero2 != "": meta.add_child(Pecas.tarja(o.genero2, 14))
	if o.dur > 0: meta.add_child(Ui.rot("%dh%02d" % [o.dur / 60, o.dur % 60], 16, Ui.CINZA))
	if o.estudio != "": meta.add_child(Ui.rot(o.estudio, 16, Ui.CINZA))
	var c := Ui.coluna([Ui.tit(o.titulo, 58 if o.titulo.length() < 26 else 42)], 12)
	c.get_child(0).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if orig != "": c.add_child(Ui.rot("Título em inglês · %s" % orig, 15, Ui.CINZA))
	if o.has("i"):
		var arte := Cartaz.AcervoArte.legenda(o, m.ano())
		if arte: c.add_child(Ui.rot(arte, 15, Ui.AMARELO, false, true))
		var fonte: Array = Banco.fontes_titulos.get(o.id, [0, ""])
		var rotulos := ["Nome de catálogo · título brasileiro por confirmar", "Brasil · ficha da Wikipédia em português", "Brasil · rótulo pt-BR da Wikidata", "Nome do artigo em português · lançamento brasileiro por confirmar"]
		c.add_child(Ui.rot("%s · %s" % [rotulos[int(fonte[0])], o.id], 13, Ui.CINZA, false, true))
		if fonte[1]: c.add_child(Ui.rot("Também conhecido como " + fonte[1], 14, Ui.CINZA, false, true))
	c.add_child(meta)
	if o.get("anterior", false):
		c.add_child(Ui.rot("Obra fictícia da carreira anterior de %s no papel de %s." % [m.pessoa(o.elenco[0]).nome, o.papel], 16, Ui.CINZA, false, true))
		if o.trofeu: c.add_child(Ui.rot("Troféu Ribalta de interpretação   ·   %d" % o.ano, 16, Ui.AMARELO))
	var tom := Tomatometro.placar(m, o)
	if tom: c.add_child(tom)
	c.add_child(_numeros(o, serie))
	var g := Ui.fluxo([], 8)
	for q in o.elenco.slice(0, 12): if q != "" and not m.pessoa(q).is_empty(): g.add_child(Pecas.cartao(m, q, jogo.abrir_pessoa.bind(q), {"w": 112.0}) if Elenco.idade(m, q) >= 18 else _jovem(q))
	if g.get_child_count(): c.add_child(secao("Elenco", g))
	var eq := _equipe(o)
	if eq: c.add_child(secao("Equipe", eq))
	if not serie and o.bil > 0.0 and not o.get("anterior", false): c.add_child(secao("Bilheteria semana a semana, na partida", Grafico.colunas(range(16).map(func(k): return Rivais.renda_semana(o, k)), {"alt": 150, "rotulos": range(16).map(func(k): return "%dª" % (k + 1)), "fmt": func(y): return m.dinheiro(y)})))
	# --- a coluna da direita
	var d := Ui.coluna([], 18)
	var pr := Acervo.premios(m, o)
	if pr:
		var l := Ui.coluna([], 6)
		for x in pr.slice(0, 12): l.add_child(Ui.linha([Icone.no("trofeu", 16, Ui.AMARELO), Ui.cresce(Ui.rot("%s (%d)%s" % [x[0], x[1], ", " + x[2] if x[2] != "" else ""], 14, Ui.AMARELO, false, true))], 8))
		d.add_child(secao("Prêmios", l))
	for x in Acervo.do_filme(m, o): d.add_child(Ui.clicavel(Ui.linha([Icone.no("rolo", 22, LinhaMovimentos.COR[x.regiao]), Ui.cresce(Ui.coluna([Ui.rot(x.nome, 16, Ui.TINTA, true), Ui.rot("Faz parte deste movimento", 13, Ui.CINZA)], 0))], 10), func(): est.merge({"obra": "", "aba": "movimentos", "mov": x.id}, true); refaz(), false, 10, Ui.PAINEL))
	var mesma := []
	if o.diretor != "" and not m.pessoa(o.diretor).is_empty():
		for x in Elenco.carreira(m, o.diretor): if x.id != o.id and mesma.size() < 8: mesma.append(x.id)
	if mesma: d.add_child(secao("Da mesma direção" if not serie else "De quem criou", _mini(mesma)))
	var par := _parecidos(o, serie, mesma)
	if par: d.add_child(secao("Na mesma prateleira", _mini(par)))
	return Ui.linha([lateral(rola("ob1" + o.id, esq), 318), Ui.enche(rola("ob2" + o.id, c)), lateral(rola("ob3" + o.id, d), 340)], 26)


func _jovem(q: String) -> Control:
	return Ui.larg(Ui.painel(Ui.coluna([Ui.rot(m.pessoa(q).nome, 14, Ui.TINTA, true, true), Ui.rot("Infância ou adolescência na época", 12, Ui.CINZA, false, true)], 2), 8), 112)


func _numeros(o: Dictionary, serie: bool) -> Control:
	var l := Ui.fluxo([], 26)
	if o.critica > 0 and Tomate.de(m, o).is_empty(): l.add_child(Pecas.numero(str(int(o.critica)), "nota da crítica", Ui.cor_nota(o.critica), 42))
	if serie:
		if int(o.get("temporadas", 0)) > 0: l.add_child(Pecas.numero(str(int(o.temporadas)), "temporada" if int(o.temporadas) == 1 else "temporadas", Ui.TINTA, 42))
		if int(o.get("eps", 0)) > 0: l.add_child(Pecas.numero(str(int(o.eps)), "episódios", Ui.TINTA, 42))
		if o.get("audiencia", 0.0) > 0: l.add_child(Pecas.numero(Mundo.gente_txt(o.audiencia), "por episódio, estimativa", Ui.TINTA, 42))
		return l
	if o.bil > 0:
		l.add_child(Pecas.numero(m.dinheiro(o.bil), "bilheteria estimada" if o.est else "bilheteria", Ui.TINTA, 42))
		if m.ano() - int(o.ano) > 3: l.add_child(Pecas.numero(m.dinheiro(Banco.corrige(o.bil, o.ano) * m.indice()), "em dinheiro de %d" % m.ano(), Ui.TINTA, 42))
	if o.get("custo", 0.0) > 0:
		l.add_child(Pecas.numero(m.dinheiro(o.custo), "de custo", Ui.TINTA, 42))
		if not o.est and o.bil > 0: l.add_child(Pecas.numero(("%.1f x" % (o.bil / o.custo)).replace(".", ","), "o que custou", Ui.BOM if o.bil > o.custo * 2.2 else (Ui.MEDIO if o.bil > o.custo else Ui.RUIM), 42))
	var r := Rivais.maiores(m, o.ano, o.ano, 40)
	for i in r.size(): if r[i].id == o.id: l.add_child(Pecas.numero("%dº" % (i + 1), "maior renda de %d" % o.ano, Ui.AMARELO if i < 3 else Ui.TINTA, 42))
	return l


func _equipe(o: Dictionary) -> Control:
	var l := Ui.grade(3, [], 8)
	var v := []
	if o.has("i"):
		var f: Array = (Banco.S if o.get("serie", false) else Banco.F)[o.i]
		if o.get("serie", false): v = [["criação", f[10]]]
		else: v = [["direção", f[9]], ["roteiro", f[10]], ["música", f[11]], ["fotografia", f[12]], ["montagem", f[13]]]
	elif o.diretor != "": v = [["direção", [o.diretor]]]
	for x in v:
		for q in x[1].slice(0, 2):
			var id: String = q if q is String else Banco.id_de(int(q))
			if not m.pessoa(id).is_empty(): l.add_child(Ui.cresce(Pecas.pessoa(m, id, jogo, x[0].capitalize(), null, 44)))
	if l.get_child_count(): return l
	l.free()
	return null


func _mini(ids: Array) -> Control:
	var g := Ui.grade(4, [], 6)
	for id in ids: if not m.obra(id).is_empty(): g.add_child(_capa(id, 74))
	return g


func _parecidos(o: Dictionary, serie: bool, fora: Array) -> Array:
	var v := Acervo.prateleira(m, {"tipo": "series" if serie else "filmes", "genero": o.genero, "pais": o.pais, "de": int(o.ano) - 6, "ate": int(o.ano) + 6, "quantos": 24})
	return v.filter(func(x): return x != o.id and x not in fora).slice(0, 8)


# ---------------------------------------------------------------- sabatina

func _comeca(n := 0) -> void:
	est.quiz = {"lista": Acervo.sabatina(m, hash([m.semana, Time.get_ticks_msec()])), "n": n, "certas": 0, "marcada": -1, "vale": Acervo.pode_sabatina(m) == 0, "hist": []}
	for i in n: est.quiz.hist.append(i % 3 != 1)
	refaz()


func _sabatina() -> Control:
	var q: Dictionary = est.get("quiz", {})
	if q.is_empty() or q.get("fim", false):
		var claro := Color("fff0f6")
		var c := Ui.coluna([], 12)
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		if q.get("fim", false):
			c.add_child(Ui.ao_lado(Ui.fixa(Ui.tit("%d de %d" % [q.certas, q.lista.size()], 92), Color("ffd35c") if q.certas >= 7 else claro), HORIZONTAL_ALIGNMENT_CENTER))
			c.add_child(Ui.ao_lado(Ui.fixa(Ui.rot(q.txt, 17, Ui.CLARO, false, true), claro), HORIZONTAL_ALIGNMENT_CENTER))
		else: c.add_child(Ui.ao_lado(Ui.fixa(Ui.rot("Dez perguntas tiradas do acervo, cada uma mais difícil que a anterior. Quem vai bem ganha admiradores para o estúdio.", 18, Ui.CLARO, false, true), claro), HORIZONTAL_ALIGNMENT_CENTER))
		var placar := Ui.linha([], 12)
		for x in [[m.acervo.recorde, "melhor marca"], [m.acervo.sabatinas, "sabatinas"], [m.acervo.acertos, "respostas certas"]]:
			var visor := PanelContainer.new()
			visor.add_theme_stylebox_override("panel", Ui.caixa(Color("12060f"), 5, 8, Color("e0a94a")))
			visor.add_child(Ui.coluna([Ui.ao_lado(Ui.fixa(Ui.tit(str(int(x[0])), 44), Color("ffb14a")), HORIZONTAL_ALIGNMENT_CENTER), Ui.ao_lado(Ui.fixa(Ui.rot(x[1], 13), Color("e8cfd8")), HORIZONTAL_ALIGNMENT_CENTER)], -4))
			placar.add_child(Ui.cresce(visor))
		c.add_child(placar)
		var esp := Acervo.pode_sabatina(m)
		var bot := Ui.bot("Começar" if esp == 0 else "Treinar sem valer pontos", _comeca, true)
		bot.custom_minimum_size = Vector2(240, 54)
		bot.size_flags_horizontal = SIZE_SHRINK_CENTER
		c.add_child(bot)
		if esp > 0: c.add_child(Ui.ao_lado(Ui.fixa(Ui.rot("A próxima que vale é em %s." % Mundo.semanas_txt(esp), 14), Color("e8cfd8")), HORIZONTAL_ALIGNMENT_CENTER))
		return _palco(c, 0.0)
	var p: Dictionary = q.lista[q.n]
	var marcada: int = q.marcada
	var pontos_ := Ui.linha([], 5)
	for i in q.lista.size():
		var b := ColorRect.new()
		b.custom_minimum_size = Vector2(46, 8)
		b.color = Ui.destaque if i == q.n else (Ui.LINHA if i > q.n else (Ui.BOM if q.hist[i] else Ui.RUIM))
		pontos_.add_child(b)
	pontos_.alignment = BoxContainer.ALIGNMENT_CENTER
	var tit_ := Ui.ao_lado(Ui.tit(p.p, 46), HORIZONTAL_ALIGNMENT_CENTER)
	tit_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var c := Ui.coluna([pontos_, tit_], 26)
	var responde := func(i: int):
		if q.marcada >= 0: return
		q.marcada = i
		q.hist.append(i == p.certa)
		if i == p.certa: q.certas += 1
		refaz()
	var cor := func(i: int) -> Color: return Ui.PAINEL2 if marcada < 0 else (Color("1f5a3c") if i == p.certa else (Color("6a2530") if i == marcada else Ui.PAINEL))
	var ops: Control
	if p.has("capas"):
		ops = Ui.linha([], 22)
		ops.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in 4: ops.add_child(Ui.clicavel(Ui.larg(Ui.coluna([Poster.novo(m, m.obra(p.capas[p.ops[i]]), 190), Ui.ao_lado(Ui.rot(p.ops[i], 16, Ui.TINTA, true, true), HORIZONTAL_ALIGNMENT_CENTER)], 8), 190), responde.bind(i), false, 10, cor.call(i)))
	else:
		var l := Ui.grade(2, [], 12)
		for i in 4: l.add_child(Ui.cresce(Ui.clicavel(Ui.ao_lado(Ui.rot(p.ops[i], 20, Ui.TINTA, true, true), HORIZONTAL_ALIGNMENT_CENTER), responde.bind(i), false, 20, cor.call(i))))
		l.custom_minimum_size.x = 760
		l.size_flags_vertical = SIZE_SHRINK_CENTER
		ops = Ui.linha([Poster.novo(m, m.obra(p.obra), 230), l], 34)
		ops.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(ops)
	var pe := Ui.linha([], 14)
	pe.alignment = BoxContainer.ALIGNMENT_CENTER
	pe.custom_minimum_size.y = 50
	if marcada >= 0:
		var o := m.obra(p.obra)
		pe.add_child(Ui.rot(("Certo. " if marcada == p.certa else "Era %s. " % p.ops[p.certa]) + "%s é de %d." % [o.titulo, o.ano], 17, Ui.BOM if marcada == p.certa else Ui.RUIM, true))
		pe.add_child(Ui.bot("Próxima" if q.n < q.lista.size() - 1 else "Ver resultado", func():
			if q.n < q.lista.size() - 1:
				q.n += 1
				q.marcada = -1
			else:
				q.fim = true
				q.txt = Acervo.fecha_sabatina(m, q.certas) if q.vale else "Foi só treino."
			refaz(), true))
	c.add_child(pe)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	return _palco(c, 0.7)


## O palco do programa. O véu escurece o cenário na hora da pergunta; sem ele, o conteúdo fica entre os púlpitos.
func _palco(c: Control, veu: float) -> Control:
	var fora := Control.new()
	fora.custom_minimum_size = Vector2(1000, 600)
	fora.clip_contents = true
	fora.add_child(Pecas.arte("sabatina", true))
	if veu > 0.0:
		var v := ColorRect.new()
		v.color = Color(Ui.FUNDO, veu)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		v.set_anchors_preset(PRESET_FULL_RECT)
		fora.add_child(v)
	fora.add_child(c)
	var r := Rect2(0.04, 0.03, 0.92, 0.94) if veu > 0.0 else Rect2(0.335, 0.33, 0.33, 0.56)
	c.anchor_left = r.position.x; c.anchor_top = r.position.y; c.anchor_right = r.end.x; c.anchor_bottom = r.end.y
	c.grow_horizontal = GROW_DIRECTION_BOTH
	c.grow_vertical = GROW_DIRECTION_BOTH
	return Ui.enche(fora)


# ---------------------------------------------------------------- coleção

func _colecao() -> Control:
	var ns: Dictionary = m.acervo.notas
	if ns.is_empty() and m.acervo.quer.is_empty(): return vazio("Sua coleção começa vazia", "Abra qualquer filme ou série, dê a sua nota ou guarde para ver depois.", Ui.bot("Ir às prateleiras", muda.bind("aba", "prateleiras"), true))
	var e := Ui.coluna([], 20)
	var ids := ns.keys().filter(func(i): return not m.obra(i).is_empty())
	ids.sort_custom(func(a, b): return ns[a] > ns[b])
	if ids:
		var soma := 0.0; var gs := {}; var dif := 0.0; var nd := 0
		for i in ids:
			var o := m.obra(i)
			soma += ns[i]
			gs[o.genero] = gs.get(o.genero, 0) + 1
			if o.critica > 0: dif += ns[i] * 20.0 - o.critica; nd += 1
		var ks := gs.keys()
		ks.sort_custom(func(a, b): return gs[a] > gs[b])
		e.add_child(Ui.linha([Pecas.numero(str(ids.size()), "obras com a minha nota"), Pecas.numero(("%.1f" % (soma / ids.size())).replace(".", ","), "estrelas em média", Ui.AMARELO), Pecas.numero(Banco.genero(ks[0]), "gênero que mais vi"), Pecas.numero("%+d" % int(round(dif / maxi(1, nd))), "pontos em relação à crítica")], 40))
	for k in range(5, 0, -1):
		var v := ids.filter(func(i): return int(ns[i]) == k)
		for i in range(0, v.size(), 13): e.add_child(Ui.coluna(([Pecas.estrelas(k * 20.0, 20)] if i == 0 else []) + [_tabua(v.slice(i, i + 13), 104)], 4))
	var w: Array = m.acervo.quer
	for i in range(0, w.size(), 13): e.add_child(Ui.coluna(([Ui.tit("Quero ver", 26, Ui.destaque.lightened(0.35))] if i == 0 else []) + [_tabua(w.slice(i, i + 13), 104)], 4))
	return rola("colecao", Ui.margem(e, 0, 0, 14, 16))
