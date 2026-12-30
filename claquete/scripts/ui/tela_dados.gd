extends Tela
## Central de estatísticas: rankings do cinema inteiro, números da casa, duelo lado a lado, um século em gráficos e caminhos entre pessoas.

const Pesquisa = preload("res://scripts/sim/investigacao.gd")
const OURO := [Color("e8c15a"), Color("c3ccd8"), Color("c98a5a")]


func topo() -> Control:
	return abas("aba", [["ranking", "Rankings"], ["memoria", "Investigar"], ["casa", "Meu estúdio"], ["duelo", "Lado a lado"], ["seculo", "Um século"], ["teia", "Conexões"]], "ranking")


func monta() -> Control:
	match est.get("aba", "ranking"):
		"memoria": return _memoria()
		"casa": return _casa()
		"duelo": return _duelo()
		"seculo": return _seculo()
		"teia": return _teia()
	return _ranking()


func _valor(por: String, v: float) -> String:
	match por:
		"bil", "custo", "tombo", "porfilme": return m.dinheiro(v * m.indice())
		"nominal": return m.dinheiro(v)
		"ing":
			if v > 1000: return ("%.2f bi" % (v / 1000)).replace(".", ",")
			return ("%.1f mi" % v).replace(".", ",") if v >= 1.0 else Mundo.gente_txt(v)
		"media", "nota": return ("%.1f" % v).replace(".", ",")
		"retorno": return ("%.1f x" % v).replace(".", ",")
		"dur": return "%dh%02d" % [int(v) / 60, int(v) % 60]
	return Dados.milhar(int(v))


func _menu(itens: Array, chave: String, padrao: Variant) -> OptionButton:
	var k := 0
	for i in itens.size(): if itens[i][0] == est.get(chave, padrao): k = i
	var b := Ui.opcoes(itens.map(func(x): return x[1]), k, func(i): muda(chave, itens[i][0]))
	b.fit_to_longest_item = false
	b.clip_text = true
	return b


func _paises_menu(vazio_: String) -> Array:
	var v: Array = Banco.paises.keys().map(func(p): return [p, Banco.pais(p)])
	v.sort_custom(func(a, b): return Banco.simples(a[1]) < Banco.simples(b[1]))
	return [["", vazio_]] + v


func _decadas() -> Array:
	var v := []
	for d in range(m.ano() / 10 * 10, 1909, -10): v.append(d)
	return v


# ---------------------------------------------------------------- rankings

func _abrir(quem: String, id: String) -> Callable:
	match quem:
		"filmes": return jogo.abrir_obra.bind(id)
		"paises": return func(): est.merge({"quem": "filmes", "por": "bil", "pais": id}, true); refaz()
		"generos": return func(): est.merge({"quem": "filmes", "por": "bil", "genero": id}, true); refaz()
		"casas": return Callable()
	return jogo.abrir_pessoa.bind(id)


func _ranking() -> Control:
	var quem: String = est.get("quem", "filmes")
	var gente := quem not in ["filmes", "casas", "paises", "generos"]
	var pors: Array = Dados.DE_FILME if quem == "filmes" else (Dados.DE_GENTE if gente else Dados.DE_GENTE.slice(0, -1))
	var por: String = est.get("por", "bil")
	if por not in pors: por = pors[0]
	var dec: int = est.get("dec", 0)
	var o := {"fonte": est.get("fonte", ""), "genero": est.get("genero", "") if quem != "generos" else "", "pais": est.get("pais", "") if quem != "paises" else ""}
	if dec > 0: o.merge({"de": dec, "ate": dec + 9})
	if est.get("numero", "") != "":
		var alvo: String = est.numero
		return _detalhe(quem, por, alvo, o)
	# --- à esquerda, a pergunta
	var ps := Ui.coluna([], 2)
	for k in Dados.QUEM: ps.add_child(Ui.clicavel(Ui.linha([Icone.no({"filmes": "rolo", "ator": "mascara", "direcao": "megafone", "roteiro": "lapis", "musica": "play", "fotografia": "camera", "montagem": "tesoura", "casas": "claquete", "paises": "globo", "generos": "grade"}[k], 18, Ui.destaque if k == quem else Ui.CINZA), Ui.rot(Dados.QUEM[k], 16, Ui.TINTA, k == quem)], 10), muda.bind("quem", k), k == quem, 8))
	var fil := Ui.coluna([Ui.rot("Época", 14, Ui.CINZA), _menu([[0, "Todos os tempos"]] + _decadas().map(func(d): return [d, "%d a %d" % [d, mini(d + 9, m.ano())]]), "dec", 0)], 6)
	if quem != "generos": fil.add_child(Ui.rot("Gênero", 14, Ui.CINZA)); fil.add_child(_menu([["", "Todos"]] + Banco.GEN.map(func(g): return [g, Banco.genero(g)]), "genero", ""))
	if quem != "paises": fil.add_child(Ui.rot("País" if not gente else "País da pessoa", 14, Ui.CINZA)); fil.add_child(_menu(_paises_menu("Mundo todo"), "pais", ""))
	fil.add_child(Ui.rot("Origem da renda", 14, Ui.CINZA))
	fil.add_child(_menu(Dados.FONTES.keys().map(func(k): return [k, Dados.FONTES[k]]), "fonte", ""))
	if o.genero != "" or o.pais != "" or dec > 0 or o.fonte != "":
		fil.add_child(Ui.bot("Limpar", func():
			for k in ["dec", "genero", "pais", "fonte"]: est.erase(k)
			refaz()))
	var filtro := {"quem": quem, "por": por, "dec": dec, "genero": o.genero, "pais": o.pais, "fonte": o.fonte}
	var atalho := Ui.fluxo([Ui.bot("Salvar filtro", _guardar.bind(filtro))], 4)
	if m.mercado_vivo.has("filtro"):
		atalho.add_child(Ui.bot("Aplicar salvo", func(): est.merge(m.mercado_vivo.filtro, true); refaz()))
	var esq := rola("quem", Ui.coluna([atalho, ps, Ui.painel(fil, 14)], 12))
	# --- no centro, o pódio e a lista
	var v := Dados.ranking(m, quem, por, o, 60)
	var c := Ui.coluna([Ui.escolha(pors.map(func(k): return [k, Dados.POR[k]]), por, muda.bind("por"), 14, true)], 12)
	if v.is_empty():
		c.add_child(Ui.enche(vazio("Nada por aqui", "Nenhum registro com esse recorte. Tente outra época ou outro país.")))
		return filtrado("O que comparar", esq, Ui.enche(c), 230, int(dec > 0) + int(o.genero != "") + int(o.pais != "") + int(o.fonte != ""))
	var pod := Ui.linha([], 6 if Ui.cel else 18)
	Ui.como_esta(pod)
	pod.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in [1, 0, 2]: if i < v.size(): pod.add_child(_degrau(quem, por, v[i], i))
	var l := Ui.coluna([], 2)
	for i in range(3, v.size()):
		var x: Dictionary = v[i]
		var b := ColorRect.new()
		b.color = Ui.AMARELO if x.meu else Grafico.SERIE[0]
		b.custom_minimum_size = Vector2(maxf(3.0, 262.0 * x.v / v[0].v), 9)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		var tx := Ui.coluna([Ui.corta(Ui.rot(x.nome, 16, Ui.AMARELO if x.meu else Ui.TINTA, true)), Ui.corta(Ui.rot(x.sub + (", inclui estimativa" if x.est else ""), 13, Ui.CINZA))], 0)
		if Ui.cel:
			l.add_child(_linha_cel(quem, por, x, i, v[0].v))
			continue
		var li := Ui.linha([Ui.larg(Ui.ao_lado(Ui.tit(str(i + 1), 26, Ui.CINZA)), 36)], 12)
		var fig := _figura(quem, x, 32.0)
		if fig: li.add_child(fig)
		li.add_child(Ui.cresce(tx))
		li.add_child(Ui.larg(Ui.linha([b]), 266))
		var ac := _abrir(quem, x.id)
		var item: Control = Ui.clicavel(li, ac, false, 4) if ac.is_valid() else Ui.margem(li, 4, 4)
		var numero := Ui.larg(Ui.ao_lado(Ui.rot(_valor(por, x.v), 16, Ui.TINTA, true)), 122)
		l.add_child(Ui.linha([Ui.cresce(item), Ui.clicavel(numero, _ver_numero.bind(x), false, 7, Ui.PAINEL)]))
	var nota_ := Dados.definicao(m, por, o)
	var corpo_ := Ui.coluna([pod, l], 14)
	c.add_child(Ui.enche(rola("lista|%s|%s" % [quem, por], corpo_)))
	c.add_child(Ui.rot("Clique no valor para abrir a amostra.  " + nota_, 14, Ui.CINZA, false, true))
	return filtrado("O que comparar", esq, Ui.enche(c), 230, int(dec > 0) + int(o.genero != "") + int(o.pais != "") + int(o.fonte != ""))


func _linha_cel(quem: String, por: String, x: Dictionary, i: int, topo_: float) -> Control:
	var tx := Ui.coluna([Ui.corta(Ui.rot(x.nome, 15, Ui.AMARELO if x.meu else Ui.TINTA, true)), Ui.corta(Ui.rot(x.sub + (", inclui estimativa" if x.est else ""), 13, Ui.CINZA)), Ui.barra(100.0 * x.v / topo_, Ui.AMARELO if x.meu else Grafico.SERIE[0], 5)], 1)
	tx.size_flags_vertical = SIZE_SHRINK_CENTER
	var li := Ui.linha([Ui.larg(Ui.ao_lado(Ui.tit(str(i + 1), 24, Ui.CINZA)), 24)], 9)
	var fig := _figura(quem, x, 34.0)
	if fig:
		fig.size_flags_vertical = SIZE_SHRINK_CENTER
		li.add_child(fig)
	li.add_child(Ui.cresce(tx))
	var ac := _abrir(quem, x.id)
	var numero := Ui.larg(Ui.ao_lado(Ui.rot(_valor(por, x.v), 15, Ui.TINTA, true)), 82)
	return Ui.como_esta(Ui.linha([Ui.cresce(Ui.clicavel(li, ac, false, 4) if ac.is_valid() else Ui.margem(li, 4, 4)), Ui.clicavel(numero, _ver_numero.bind(x), false, 7, Ui.PAINEL)], 6))


func _figura(quem: String, x: Dictionary, w: float) -> Control:
	match quem:
		"filmes": return Poster.novo(m, m.obra(x.id), w)
		"paises": return Bandeira.no(x.id, w * 0.7)
		"casas": return null
		"generos":
			var q := ColorRect.new()
			q.color = Pecas.cor_genero(x.id)
			q.custom_minimum_size = Vector2(w, w)
			return q
	return Retrato.novo(m, x.id, w, w * 1.25)


## Degrau do pódio: figura grande, valor e o bloco com o número.
func _degrau(quem: String, por: String, x: Dictionary, i: int) -> Control:
	var w: float = [112.0, 96.0, 96.0][i] if Ui.cel else [178.0, 144.0, 128.0][i]
	var c := Ui.coluna([], 6)
	c.alignment = BoxContainer.ALIGNMENT_END
	c.size_flags_vertical = SIZE_SHRINK_END
	c.custom_minimum_size.x = 0 if Ui.cel else 250
	if Ui.cel: Ui.cresce(c)
	var fig := _figura(quem, x, w)
	if fig and quem == "generos": fig.custom_minimum_size = Vector2(w, w * 0.6)
	if fig:
		fig.size_flags_horizontal = SIZE_SHRINK_CENTER
		var ac := _abrir(quem, x.id)
		c.add_child(Ui.clicavel(fig, ac, false, 3) if ac.is_valid() else fig)
		c.get_child(0).size_flags_horizontal = SIZE_SHRINK_CENTER
	var nome := Ui.ao_lado(Ui.rot(x.nome, 15 if Ui.cel else 18, Ui.AMARELO if x.meu else Ui.TINTA, true, true), HORIZONTAL_ALIGNMENT_CENTER)
	nome.max_lines_visible = 2
	c.add_child(nome)
	var sub := Ui.ao_lado(Ui.rot(x.sub + ("  ·  estimativa" if x.est else ""), 13, Ui.CINZA), HORIZONTAL_ALIGNMENT_CENTER)
	c.add_child(Ui.corta(sub) if Ui.cel else sub)
	var bl := PanelContainer.new()
	var sb := Ui.caixa(OURO[i].lerp(Color.WHITE, 0.78) if Ui.claro else OURO[i].darkened(0.62), 4, 8, OURO[i])
	sb.set_border_width_all(0)
	sb.border_width_top = 4
	bl.add_theme_stylebox_override("panel", sb)
	bl.custom_minimum_size.y = [108.0, 84.0, 66.0][i]
	var tx := Ui.linha([Ui.tit(str(i + 1), [64, 50, 42][i], OURO[i]), Ui.tit(_valor(por, x.v), [38, 32, 28][i])], 14)
	tx.alignment = BoxContainer.ALIGNMENT_CENTER
	if Ui.cel:
		Ui.limpar(tx)
		tx = Ui.coluna([Ui.ao_lado(Ui.tit(str(i + 1), [44, 34, 30][i], OURO[i]), HORIZONTAL_ALIGNMENT_CENTER), Ui.ao_lado(Ui.rot(_valor(por, x.v), 15, Ui.TINTA, true), HORIZONTAL_ALIGNMENT_CENTER)], -4)
		tx.alignment = BoxContainer.ALIGNMENT_CENTER
	bl.add_child(tx)
	var acao := Ui.clicavel(bl, _ver_numero.bind(x), false, 2)
	acao.tooltip_text = "Ver definição e amostra de " + x.nome
	c.add_child(acao)
	return c


# ---------------------------------------------------------------- a casa

func _casa() -> Control:
	var v := Dados.da_casa(m)
	if v.is_empty(): return vazio("O estúdio ainda não lançou um filme", "Depois da primeira estreia, cada número aparece aqui.")
	var bil := 0.0; var luc := 0.0; var nota_ := 0.0; var pr := 0; var no_azul := 0; var ing := 0.0
	for x in v:
		bil += x.bil; luc += x.lucro; nota_ += x.nota; pr += x.premios; ing += x.f.ingressos
		if x.lucro > 0.0: no_azul += 1
	var top := Ui.linha([Pecas.numero(str(v.size()), "filmes lançados"), Pecas.numero(m.dinheiro(bil), "de bilheteria"), Pecas.numero(m.dinheiro(luc), "de resultado", Ui.BOM if luc >= 0.0 else Ui.RUIM), Pecas.numero("%d de %d" % [no_azul, v.size()], "se pagaram"), Pecas.numero(str(int(nota_ / v.size())), "nota média", Ui.cor_nota(nota_ / v.size())), Pecas.numero(str(pr), "prêmios", Ui.AMARELO), Pecas.numero(Mundo.gente_txt(ing).get_slice(" ", 0) + " " + Mundo.gente_txt(ing).get_slice(" ", 1), "ingressos")], 40)
	var ab: String = est.get("casa", "filmes")
	var cab := Ui.linha([top], 10)
	var meio: Control
	match ab:
		"dinheiro": meio = _casa_dinheiro(v)
		"generos": meio = _casa_generos(v)
		"gente": meio = _casa_gente()
		_: meio = _casa_filmes(v)
	return Ui.coluna([cab, Ui.escolha([["filmes", "Filme a filme"], ["dinheiro", "Dinheiro"], ["generos", "Gêneros e épocas do ano"], ["gente", "Quem trabalhou aqui"]], ab, muda.bind("casa"), 14), Ui.enche(meio)], 14)


func _casa_filmes(v: Array) -> Control:
	var pts := []
	for x in v: pts.append([x.nota, x.lucro, x.titulo, x.id])
	var gr := Grafico.pontos([{"nome": "Filmes", "v": pts, "cor": Ui.AMARELO}], {"alt": 300 if Ui.cel else 430, "nome_x": "Nota da crítica", "nome_y": "Resultado", "fmt": func(y): return m.dinheiro(y), "fmt_x": func(x): return str(int(x)), "acao": func(d): jogo.abrir_obra(d)})
	var ord: String = est.get("ord", "s")
	var t := v.duplicate()
	t.sort_custom(func(a, b): return a[ord] > b[ord])
	var cols := [["custo", "Custo", 92], ["receita", "Receita", 92], ["lucro", "Resultado", 96], ["nota", "Crítica", 58], ["publico", "Público", 60], ["premios", "Prêmios", 66]]
	if Ui.cel:
		var l2 := Ui.coluna([], 4)
		for x in t:
			var tx := Ui.coluna([Ui.corta(Ui.rot(x.titulo, 15, Ui.TINTA, true)), Ui.corta(Ui.rot("Custou %s, rendeu %s" % [m.dinheiro(x.custo), m.dinheiro(x.receita)], 13, Ui.CINZA)), Ui.corta(Ui.rot("Crítica %d, público %d%s" % [int(x.nota), int(x.publico), "" if x.premios < 1 else (", 1 prêmio" if x.premios == 1 else ", %d prêmios" % x.premios)], 13, Ui.CINZA))], 0)
			var vl := Ui.rot(m.dinheiro(x.lucro), 15, Ui.BOM if x.lucro >= 0.0 else Ui.RUIM, true)
			vl.size_flags_vertical = SIZE_SHRINK_CENTER
			l2.add_child(Ui.como_esta(Ui.clicavel(Ui.linha([Poster.novo(m, x.f, 40), Ui.cresce(tx), vl], 10), jogo.abrir_obra.bind(x.id), false, 6, Ui.PAINEL)))
		var ks := [["s", "Mais recentes"], ["lucro", "Resultado"], ["receita", "Receita"], ["custo", "Custo"], ["nota", "Crítica"], ["publico", "Público"], ["premios", "Prêmios"]]
		var o := Ui.opcoes(ks.map(func(k): return k[1]), maxi(0, ks.find_custom(func(k): return k[0] == ord)), func(i): muda("ord", ks[i][0]))
		return Ui.coluna([Ui.linha([Ui.cresce(Ui.rot("Em ordem de", 14, Ui.CINZA)), o], 8), l2, secao("Nota e resultado de cada filme", gr)], 12)
	var cab := Ui.linha([Ui.cresce(_ord("s", "Filme", 0, ord))], 10)
	for q in cols: cab.add_child(_ord(q[0], q[1], q[2], ord))
	var l := Ui.coluna([], 2)
	for x in t:
		var li := Ui.linha([Poster.novo(m, x.f, 30), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(x.titulo, 15, Ui.TINTA, true)), Ui.rot("%d, %s" % [x.ano, Banco.genero(x.genero).to_lower()], 13, Ui.CINZA)], 0))], 10)
		for q in cols:
			var val = x[q[0]]
			var cor: Color = Ui.TINTA
			if q[0] == "lucro": cor = Ui.BOM if val >= 0.0 else Ui.RUIM
			elif q[0] in ["nota", "publico"]: cor = Ui.cor_nota(val)
			li.add_child(Ui.larg(Ui.ao_lado(Ui.rot(m.dinheiro(val) if q[0] in ["custo", "receita", "lucro"] else str(int(val)), 14, cor, q[0] in ["lucro", "nota"])), q[2]))
		l.add_child(Ui.clicavel(li, jogo.abrir_obra.bind(x.id), false, 4))
	return Ui.linha([Ui.enche(Ui.coluna([Ui.margem(cab, 4, 0, 18, 0), rola("casa_f", l)], 4), 1.35), Ui.enche(secao("Nota e resultado de cada filme", gr))], 26)


func _ord(k: String, nome: String, w: float, atual: String) -> Control:
	var r := Ui.rot(nome, 13, Ui.destaque if k == atual else Ui.CINZA, k == atual)
	if w > 0: Ui.ao_lado(r)
	var c := Ui.clicavel(r, muda.bind("ord", k), false, 2)
	if w > 0: c.custom_minimum_size.x = w
	return c


func _casa_dinheiro(v: Array) -> Control:
	var cx := []
	for h in m.historico: cx.append([h.s, h.caixa])
	cx.append([m.semana, m.estudio.caixa])
	var pg := []
	for h in m.historico: pg.append([h.s, h.prestigio])
	var fx := func(x): return m.data_curta(int(x))
	var a := Ui.coluna([], 18)
	a.add_child(secao("Caixa do estúdio", Grafico.linha([{"nome": "Caixa", "v": cx, "cor": Grafico.SERIE[0]}], {"alt": 230, "area": true, "fmt": func(y): return m.dinheiro(y), "fmt_x": fx})))
	a.add_child(secao("Prestígio", Grafico.linha([{"nome": "Prestígio", "v": pg, "cor": Grafico.SERIE[3]}], {"alt": 170, "min": 0.0, "max": 100.0, "area": true, "fmt": func(y): return str(int(y)), "fmt_x": fx})))
	var b := Ui.coluna([], 18)
	var t := v.duplicate()
	t.reverse()
	t = t.slice(-24)
	b.add_child(secao("Resultado dos últimos filmes", Grafico.colunas(t.map(func(x): return x.lucro), {"alt": 230, "rotulos": t.map(func(x): return str(x.ano)), "dicas": t.map(func(x): return x.titulo), "cores": t.map(func(x): return Ui.BOM if x.lucro >= 0.0 else Ui.RUIM), "fmt": func(y): return m.dinheiro(y)})))
	var ps := {}
	for x in v: for i in x.f.por_pais: ps[i] = ps.get(i, 0.0) + x.f.por_pais[i]
	var ks := ps.keys()
	ks.sort_custom(func(p, q): return ps[p] > ps[q])
	b.add_child(secao("De onde veio a bilheteria", Grafico.barras(ks.slice(0, 12).map(func(i): return [Banco.pais(i), ps[i]]), {"nome": 150, "num": 96, "fmt": func(y): return m.dinheiro(y)})))
	return Ui.linha([Ui.enche(rola("din", a)), Ui.enche(rola("din2", b))], 28)


func _casa_generos(v: Array) -> Control:
	var g := {}
	for x in v:
		if not g.has(x.genero): g[x.genero] = {"n": 0, "lucro": 0.0, "nota": 0.0}
		g[x.genero].n += 1; g[x.genero].lucro += x.lucro; g[x.genero].nota += x.nota
	var ks := g.keys()
	ks.sort_custom(func(a, b): return g[a].lucro > g[b].lucro)
	var l := Ui.coluna([], 4)
	for k in ks:
		var d: Dictionary = g[k]
		l.add_child(Ui.clicavel(Ui.linha([Pecas.tarja(k, 15), Ui.espaco(), Ui.larg(Ui.ao_lado(Ui.rot("%d %s" % [d.n, "filme" if d.n == 1 else "filmes"], 14, Ui.CINZA)), 80), Ui.larg(Ui.ao_lado(Ui.rot(m.dinheiro(d.lucro), 16, Ui.BOM if d.lucro >= 0 else Ui.RUIM, true)), 110), Ui.selo(d.nota / d.n, 32)], 10), func(): jogo.estado("dados").merge({"aba": "ranking", "quem": "filmes", "por": "bil", "genero": k}, true); refaz(), false, 5))
	# gênero x mês de estreia, da casa
	var mat := []
	for k in ks:
		var z := []
		z.resize(12)
		z.fill(0.0)
		mat.append(z)
	for x in v: mat[ks.find(x.genero)][mini(11, x.s % 52 * 12 / 52)] += x.bil
	var d2 := Ui.coluna([secao("Bilheteria por gênero e mês de estreia", Grafico.calor(mat, {"linhas": ks.map(func(k): return Banco.genero(k)), "colunas": ["Jan", "Fev", "Mar", "Abr", "Mai", "Jun", "Jul", "Ago", "Set", "Out", "Nov", "Dez"], "nome": 130, "fmt": func(y): return m.dinheiro(y).replace("US$ ", ""), "alt": 34.0 * ks.size() + 26}))], 20)
	d2.add_child(secao("Gosto do público agora", Grafico.barras(Jornal.termometro(m).map(func(x): return [Banco.genero(x[0]), x[1] * 100.0, Pecas.cor_genero(x[0])]), {"nome": 130, "num": 50, "fmt": func(y): return "%+d%%" % int(round(y - 100))})))
	return Ui.linha([lateral(rola("gen", secao("Resultado por gênero", l)), 480), Ui.enche(rola("gen2", d2))], 28)


func _casa_gente() -> Control:
	var g := Ui.fluxo([], 10)
	for x in Dados.parceiros_da_casa(m).slice(0, 36): g.add_child(Pecas.cartao(m, x.id, jogo.abrir_pessoa.bind(x.id), {"sub": "%d %s, %s" % [x.n, "filme" if x.n == 1 else "filmes", m.dinheiro(x.lucro)], "nota": x.nota}))
	return rola("gente", g)


# ---------------------------------------------------------------- lado a lado

func _duelo() -> Control:
	var tipo: String = est.get("duelo", "gente")
	var padrao := _padrao(tipo)
	var ids := [est.get(tipo + "0", padrao[0]), est.get(tipo + "1", padrao[1])]
	var cab := Ui.linha([Ui.escolha([["gente", "Pessoas"], ["filme", "Filmes"]], tipo, muda.bind("duelo"), 14), Ui.espaco(), Ui.bot("Sortear", func(): for k in 2: est[tipo + str(k)] = _sorteia(tipo); refaz()), Ui.bot("Trocar os lados", func(): est[tipo + "0"] = ids[1]; est[tipo + "1"] = ids[0]; refaz())], 10)
	var meio := _duelo_gente(ids) if tipo == "gente" else _duelo_filme(ids)
	if Ui.cel:
		for x in cab.get_children(): if x is Button: x.add_theme_font_size_override("font_size", 14)
		cab.add_theme_constant_override("separation", 6)
		cab.get_child(-1).text = "Inverter"
		var dois := Ui.linha([_canto(tipo, 0, ids[0]), _canto(tipo, 1, ids[1])], 12)
		for x in dois.get_children(): Ui.cresce(x)
		return Ui.coluna([cab, Ui.como_esta(dois), meio], 12)
	return Ui.coluna([cab, Ui.enche(Ui.linha([_canto(tipo, 0, ids[0]), Ui.enche(meio), _canto(tipo, 1, ids[1])], 26))], 12)


func _padrao(tipo: String) -> Array:
	if tipo == "gente":
		var v := Elenco.procurar(m, {"cargo": "ator", "quantos": 2})
		return v if v.size() > 1 else [v[0], v[0]]
	var r := Dados.ranking(m, "filmes", "bil", {"de": m.ano() - 10}, 2)
	var meus := m.lancados()
	return [meus[-1].id if meus else r[1].id, r[0].id]


func _sorteia(tipo: String) -> String:
	if tipo == "gente": return Elenco.procurar(m, {"cargo": "ator", "quantos": 150}).pick_random()
	return Dados.ranking(m, "filmes", "bil", {}, 300).pick_random().id


## Canto do duelo: figura grande e busca para trocar.
func _canto(tipo: String, k: int, id: String) -> Control:
	var c := Ui.coluna([], 10)
	var busca := LineEdit.new()
	busca.placeholder_text = "Trocar: nome" if tipo == "gente" else "Trocar: título"
	busca.clear_button_enabled = true
	var achados := Ui.coluna([], 2)
	var procura := func(t: String):
		Ui.limpar(achados)
		if t.strip_edges().length() < 2: return
		for x in (Elenco.procurar(m, {"texto": t, "quantos": 6}) if tipo == "gente" else Dados.achar_filme(m, t, 6)):
			achados.add_child(Pecas.pessoa(m, x, jogo, "", null, 34, false, muda.bind(tipo + str(k), x)) if tipo == "gente" else Pecas.obra(m, m.obra(x), jogo, str(m.obra(x).ano), null, 26, muda.bind(tipo + str(k), x)))
		if achados.get_child_count() == 0: achados.add_child(Ui.rot("Ninguém com esse nome." if tipo == "gente" else "Nenhum filme com esse título.", 14, Ui.CINZA))
	busca.text_changed.connect(procura)
	if tipo == "gente":
		c.add_child(Pecas.cartao(m, id, jogo.abrir_pessoa.bind(id), {"w": 184.0 if Ui.cel else 270.0}))
	else:
		var o := m.obra(id)
		c.add_child(Ui.clicavel(Poster.novo(m, o, 178 if Ui.cel else 270), jogo.abrir_obra.bind(id), false, 3))
		c.add_child(Ui.rot(o.titulo, 16 if Ui.cel else 20, Ui.AMARELO if o.meu else Ui.TINTA, true, true))
	c.add_child(busca)
	c.add_child(achados)
	return c if Ui.cel else lateral(c, 280)


## Linha da comparação: valor de cada lado e quem leva vantagem. maior: +1 quando maior é melhor, -1 menor, 0 sem vencedor.
func _linha(nome: String, a: Variant, b: Variant, txt: Callable, maior := 1) -> Control:
	var va := float(a) if a != null else 0.0
	var vb := float(b) if b != null else 0.0
	var ga: bool = maior != 0 and a != null and b != null and (va - vb) * maior > 0.0001
	var gb: bool = maior != 0 and a != null and b != null and (vb - va) * maior > 0.0001
	var l := Ui.linha([Ui.cresce(Ui.ao_lado(Ui.tit(txt.call(a) if a != null else "sem registro", (24 if Ui.cel else 30) if a != null else (16 if Ui.cel else 20), Grafico.SERIE[0].lightened(0.25) if ga else (Ui.TINTA if a != null else Ui.APAGADO)))), Ui.larg(Ui.ao_lado(Ui.rot(nome, 14, Ui.CINZA, false, Ui.cel), HORIZONTAL_ALIGNMENT_CENTER), 120 if Ui.cel else 190), Ui.cresce(Ui.tit(txt.call(b) if b != null else "sem registro", (24 if Ui.cel else 30) if b != null else (16 if Ui.cel else 20), Grafico.SERIE[1].lightened(0.2) if gb else (Ui.TINTA if b != null else Ui.APAGADO)))], 8)
	return Ui.como_esta(l)


func _placar(c: Control) -> Control:
	var p := [0, 0]
	for l in c.get_children():
		if not l is BoxContainer or l.get_child_count() != 3: continue
		for k in 2: if l.get_child(k * 2).get_theme_color("font_color") in [Grafico.SERIE[0].lightened(0.25), Grafico.SERIE[1].lightened(0.2)]: p[k] += 1
	var r := Ui.linha([Ui.tit(str(p[0]), 74, Grafico.SERIE[0].lightened(0.25)), Ui.tit("a", 34, Ui.CINZA), Ui.tit(str(p[1]), 74, Grafico.SERIE[1].lightened(0.2))], 20)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	return r


func _duelo_gente(ids: Array) -> Control:
	var num := func(v): return str(int(v))
	var din := func(v): return m.dinheiro(v * m.indice())
	var d := []
	for id in ids:
		var c := Elenco.carreira(m, id)
		var notas := c.filter(func(x): return x.nota > 0)
		var bil := 0.0; var maior := 0.0; var soma := 0.0; var alta := 0
		for x in c: bil += Banco.corrige(x.bil, x.ano); maior = maxf(maior, Banco.corrige(x.bil, x.ano))
		for x in notas: soma += x.nota; alta = maxi(alta, x.nota)
		var p := m.pessoa(id)
		d.append({"p": p, "idade": Elenco.idade(m, id), "alt": p.altura, "fama": m.fama(id), "n": c.size(), "bil": bil if bil > 0.0 else null, "maior": maior if maior > 0.0 else null, "media": soma / notas.size() if notas else null, "alta": alta if alta else null, "bons": notas.filter(func(x): return x.nota >= 75).size(), "premios": Elenco.premios_ate(m, id).size(), "cache": Elenco.preco(m, id) / m.indice()})
	var t := Ui.coluna([], 1)
	t.add_child(_linha("Idade", d[0].idade, d[1].idade, func(v): return "%d anos" % v, 0))
	t.add_child(_linha("Altura", d[0].alt, d[1].alt, func(v): return ("%.2f m" % (v / 100.0)).replace(".", ","), 0))
	for q in [["Fama", "fama", num], ["Filmes", "n", num], ["Bilheteria somada", "bil", din], ["Maior bilheteria", "maior", din], ["Nota média", "media", num], ["Filme mais elogiado", "alta", num], ["Filmes com nota 75+", "bons", num], ["Prêmios", "premios", num], ["Cachê pedido", "cache", din]]:
		t.add_child(_linha(q[0], d[0][q[1]], d[1][q[1]], q[2]))
	var c := Ui.coluna([_placar(t), t], 12)
	var ser := []
	for k in 2: ser.append({"nome": d[k].p.nome, "v": preload("res://scripts/ui/ficha_pessoa.gd")._curva(m, ids[k]), "cor": Grafico.SERIE[k]})
	var ator := ids.all(func(id): return int(m.pessoa(id).bits) & 1)
	var ks: Array = Banco.ATRIB_ATOR if ator else Banco.ATRIB_TEC
	var rd := Grafico.radar(ks.map(func(k): return Banco.NOME_ATRIB[k]), [0, 1].map(func(i): return {"nome": d[i].p.nome, "v": ks.map(func(k): return Elenco.atrib_visto(m, ids[i], k)), "cor": Grafico.SERIE[i]}), {"alt": 270})
	var dois_: Array = [Ui.cresce(rd)] + ([Ui.cresce(secao("Fama ao longo da vida", Grafico.linha(ser, {"alt": 210, "min": 0.0, "max": 100.0, "fmt": func(y): return str(int(y)), "fmt_x": func(x): return str(int(x))})))] if ser.all(func(s): return s.v.size() > 1) else [])
	c.add_child(Ui.coluna(dois_, 20) if Ui.cel else Ui.linha(dois_, 20))
	var jt := Elenco.juntos(m, ids[0], ids[1]) if ids[0] != ids[1] else []
	if jt: c.add_child(Ui.ao_lado(Ui.rot("Já dividiram %d %s na base." % [jt.size(), "filme" if jt.size() == 1 else "filmes"], 15, Ui.CINZA), HORIZONTAL_ALIGNMENT_CENTER))
	return rola("duelo", c)


func _duelo_filme(ids: Array) -> Control:
	var num := func(v): return str(int(v))
	var din := func(v): return m.dinheiro(v * m.indice())
	var d := []
	for id in ids:
		var o := m.obra(id)
		var ix := Banco.indice(o.ano)
		var sabe: bool = o.get("custo", 0.0) > 0.0 and o.bil > 0.0 and not o.est
		var fm := 0.0
		for q in o.elenco.slice(0, 5): if q != "" and not m.pessoa(q).is_empty(): fm += m.fama(q) / maxi(1, mini(5, o.elenco.size()))
		d.append({"ano": o.ano, "bil": Banco.corrige(o.bil, o.ano) if o.bil > 0 else null, "nom": o.bil if o.bil > 0 else null, "custo": o.custo / ix if o.get("custo", 0.0) > 0 else null, "ret": o.bil / o.custo if sabe else null, "nota": o.critica if o.critica > 0 else null, "dur": o.dur if o.dur > 0 else null, "elenco": fm if fm > 0 else null, "o": o})
	var t := Ui.coluna([], 1)
	t.add_child(_linha("Ano", d[0].ano, d[1].ano, num, 0))
	t.add_child(_linha("Bilheteria na época", d[0].nom, d[1].nom, func(v): return m.dinheiro(v), 0))
	t.add_child(_linha("Bilheteria em dinheiro de hoje", d[0].bil, d[1].bil, din))
	t.add_child(_linha("Custo em dinheiro de hoje", d[0].custo, d[1].custo, din, 0))
	t.add_child(_linha("Retorno por dólar gasto", d[0].ret, d[1].ret, func(v): return ("%.1f x" % v).replace(".", ",")))
	t.add_child(_linha("Nota da crítica", d[0].nota, d[1].nota, num))
	t.add_child(_linha("Fama do elenco hoje", d[0].elenco, d[1].elenco, num))
	t.add_child(_linha("Duração", d[0].dur, d[1].dur, func(v): return "%dh%02d" % [int(v) / 60, int(v) % 60], 0))
	var c := Ui.coluna([_placar(t), t], 12)
	var ser := []
	for k in 2:
		var o: Dictionary = d[k].o
		var w := []
		var ac := 0.0
		var meu: Dictionary = m.filmes.get(o.id, {})
		for s in 20:
			var r: float = Rivais.renda_semana(o, s) if meu.is_empty() else (meu.semanas_bil[s] if s < meu.semanas_bil.size() else 0.0)
			ac += r / Banco.indice(o.ano) * m.indice()
			w.append([s + 1, ac])
		if ac > 0.0: ser.append({"nome": o.titulo, "v": w, "cor": Grafico.SERIE[k]})
	if ser.size() == 2: c.add_child(secao("Renda acumulada semana a semana, em dinheiro de hoje", Grafico.linha(ser, {"alt": 220, "fmt": func(y): return m.dinheiro(y), "fmt_x": func(x): return "%dª" % int(x)})))
	return rola("duelo", c)


# ---------------------------------------------------------------- um século

func _seculo() -> Control:
	var h := Dados.historia(m)
	var ds := h.keys()
	ds.sort()
	var dec: int = est.get("dec_s", ds[-1])
	if not h.has(dec): dec = ds[-1]
	var c := Ui.coluna([], 22)
	# mapa da produção, com a década escolhida
	var mp := Mapa.novo(400)
	var pais_: Dictionary = h[dec].paises
	var topo_: float = pais_.values().max() if pais_ else 1.0
	for i in Banco.paises: mp.dicas[i] = "%s: %d filmes" % [Banco.pais(i), pais_.get(i, 0)]
	for i in pais_: mp.valores[i] = pow(pais_[i] / topo_, 0.45)
	mp.clique = func(i): est.merge({"aba": "ranking", "quem": "filmes", "por": "bil", "pais": i, "dec": dec}, true); refaz()
	var ks := pais_.keys()
	ks.sort_custom(func(a, b): return pais_[a] > pais_[b])
	var lado := secao("Quem mais filmou", Grafico.barras(ks.slice(0, 13).map(func(i): return [Banco.pais(i), pais_[i]]), {"nome": 130, "num": 46, "fmt": func(y): return str(int(y))}))
	c.add_child(Ui.coluna([Ui.linha([Ui.cresce(Ui.tit("Onde se fazia cinema", 28)), Ui.escolha(ds.map(func(d): return [d, str(d)]), dec, muda.bind("dec_s"), 13)]), Ui.linha([Ui.cresce(mp), lateral(lado, 370)], 20)], 8))
	# gêneros por década, em porcentagem
	var mat := []
	for g in 12: mat.append(ds.map(func(d): return 100.0 * h[d].gen[g] / h[d].n))
	c.add_child(secao("Que histórias se contavam: parte de cada gênero nos filmes da década", Grafico.calor(mat, {"linhas": Banco.GEN.map(func(g): return Banco.genero(g)), "colunas": ds.map(func(d): return str(d)), "nome": 130, "fmt": func(y): return "%d%%" % int(round(y)), "acao": func(q): est.merge({"aba": "ranking", "quem": "filmes", "por": "bil", "genero": Banco.GEN[q[0]], "dec": ds[q[1]]}, true); refaz()})))
	var g3 := Ui.linha([], 26)
	var ld := func(k: String, tit: String, fmt: Callable, cor: Color): return Ui.cresce(secao(tit, Grafico.colunas(ds.map(func(d): return h[d][k] * (m.indice() if k == "custo" else 1.0)), {"alt": 190, "cor": cor, "rotulos": ds.map(func(d): return "%02d" % (d % 100) if d % 100 or d < 2000 else "2000"), "dicas": ds.map(func(d): return "Década de %d" % d), "fmt": fmt})))
	g3.add_child(ld.call("dur", "Duração média", func(y): return "%d min" % int(y), Grafico.SERIE[0]))
	g3.add_child(ld.call("custo", "Custo médio, em dinheiro de hoje", func(y): return m.dinheiro(y), Grafico.SERIE[0]))
	g3.add_child(ld.call("nota", "Nota média da crítica", func(y): return str(int(y)), Grafico.SERIE[0]))
	c.add_child(g3)
	c.add_child(Ui.rot("Conta com %s filmes registrados até hoje. Custo só de quem divulgou orçamento, por isso puxa para os filmes grandes." % Dados.milhar(Dados.base(m).size()), 13, Ui.CINZA, false, true))
	return rola("seculo", c)


# ---------------------------------------------------------------- conexões

func _teia() -> Control:
	var padrao := _padrao("gente")
	var a: String = est.get("ta", padrao[0])
	var b: String = est.get("tb", "")
	if b == "":
		var v := Elenco.procurar(m, {"cargo": "ator", "pais": "KR" if m.pessoa(a).pais != "KR" else "BR", "quantos": 1})
		b = v[0] if v else padrao[1]
	var t := Dados.teia(m, a)
	var cam := Dados.caminho(m, a, b)
	var passos := cam.size() / 2
	var c := Ui.coluna([], 18)
	var tit_ := "%s e %s nunca se cruzam: nenhum filme liga os dois." % [m.pessoa(a).nome, m.pessoa(b).nome] if cam.is_empty() else ("É a mesma pessoa." if passos == 0 else ("%s e %s já dividiram um filme" % [m.pessoa(a).nome, m.pessoa(b).nome] if passos == 1 else "%d filmes ligam %s a %s" % [passos, m.pessoa(a).nome, m.pessoa(b).nome]))
	c.add_child(Ui.ao_lado(Ui.tit(tit_, 36), HORIZONTAL_ALIGNMENT_CENTER))
	# a corrente: pessoa, filme, pessoa
	var w := clampf(1500.0 / maxf(1.0, cam.size()) - 30.0, 84.0, 170.0)
	var fila := Ui.linha([], 0)
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in cam.size():
		var no: Control
		if i % 2 == 0: no = Pecas.cartao(m, cam[i], jogo.abrir_pessoa.bind(cam[i]), {"w": w})
		else:
			var o := m.obra(cam[i])
			no = Ui.coluna([Ui.clicavel(Poster.novo(m, o, w * 0.72), jogo.abrir_obra.bind(o.id), false, 3), Ui.larg(Ui.ao_lado(Ui.rot(o.titulo, 14, Ui.TINTA, true, true), HORIZONTAL_ALIGNMENT_CENTER), w * 0.8), Ui.ao_lado(Ui.rot(str(o.ano), 13, Ui.CINZA), HORIZONTAL_ALIGNMENT_CENTER)], 3)
		no.size_flags_vertical = SIZE_SHRINK_CENTER
		fila.add_child(no)
		if i < cam.size() - 1:
			var fio := ColorRect.new()
			fio.color = Ui.destaque
			fio.custom_minimum_size = Vector2(26, 3)
			fio.size_flags_vertical = SIZE_SHRINK_CENTER
			fila.add_child(fio)
	c.add_child(fila)
	var troca := Ui.linha([_acha("ta", "De onde sair", a), _acha("tb", "Aonde chegar", b)], 30)
	c.add_child(troca)
	var so := Ui.linha([], 40)
	so.alignment = BoxContainer.ALIGNMENT_CENTER
	var nomes := ["já dividiram filme com %s", "a dois filmes de distância", "a três", "a quatro", "a cinco", "a seis ou mais"]
	for i in mini(5, t.passos.size()): so.add_child(Pecas.numero(Dados.milhar(t.passos[i]), nomes[i] % m.pessoa(a).nome if i == 0 else nomes[i], Ui.destaque.lightened(0.3) if i == 0 else Ui.TINTA, 44))
	c.add_child(so)
	return rola("teia", c)


func _acha(k: String, nome: String, id: String) -> Control:
	var busca := LineEdit.new()
	busca.placeholder_text = m.pessoa(id).nome
	busca.clear_button_enabled = true
	var achados := Ui.linha([], 6)
	busca.text_changed.connect(func(t):
		Ui.limpar(achados)
		if t.strip_edges().length() > 1:
			for x in Elenco.procurar(m, {"texto": t, "quantos": 3}): achados.add_child(Ui.cresce(Pecas.pessoa(m, x, jogo, "", null, 34, false, muda.bind(k, x)))))
	var so := Ui.bot("Sortear", func(): muda(k, Elenco.procurar(m, {"cargo": "ator", "quantos": 400}).pick_random()))
	return Ui.cresce(Ui.coluna([Ui.linha([Ui.rot(nome, 15, Ui.CINZA), Ui.cresce(busca), so], 10), achados], 6))


func _guardar(filtro: Dictionary) -> void:
	m.mercado_vivo.filtro = filtro
	jogo.avisar("Filtro salvo com a carreira." if m.salvar() == OK else "O filtro vale nesta sessão. A gravação falhou.")
	refaz()


func _ver_numero(x: Dictionary) -> void:
	est.nome_numero = x.nome
	est.pagina = 0
	est.rol_ranking = rolagens()
	muda("numero", x.id)


func _voltar_ranking() -> void:
	muda("numero", "")
	repoe.call_deferred(est.get("rol_ranking", {}))


func _paginar(total: int, pagina: int, chave: String) -> Control:
	var fim := maxi(1, ceili(total / 30.0))
	var ant := Ui.bot("‹", muda.bind(chave, pagina - 1))
	var prox := Ui.bot("›", muda.bind(chave, pagina + 1))
	ant.disabled = pagina == 0
	prox.disabled = pagina + 1 == fim
	return Ui.linha([ant, Ui.rot("%d / %d" % [pagina + 1, fim], 14, Ui.CINZA), prox], 8)


func _detalhe(quem: String, por: String, alvo: String, o: Dictionary) -> Control:
	var premio := por == "premios"
	var v := Dados.trofeus(m, alvo, o) if premio else Dados.componentes(m, quem, por, alvo, o)
	var pagina := clampi(est.get("pagina", 0), 0, maxi(0, ceili(v.size() / 30.0) - 1))
	var cab := Ui.linha([Ui.bot("‹ Rankings", _voltar_ranking), Ui.corta(Ui.tit(est.get("nome_numero", alvo), 30))], 12)
	if not premio: cab.add_child(Ui.bot("Exportar amostra · CSV", _csv.bind(v)))
	if v.size() > 30: cab.add_child(_paginar(v.size(), pagina, "pagina"))
	var periodo := "Até " + m.data_curta(m.semana)
	if o.has("de"): periodo = "%d a %d" % [o.de, mini(o.ate, m.ano())]
	var resumo := Ui.coluna([Pecas.maquina_forte("%s    /    %s    /    %d registros" % [Dados.POR[por].to_upper(), periodo, v.size()], 18),
		Pecas.maquina(Dados.definicao(m, por, o))], 6)
	var linhas := Ui.coluna([], 6)
	if not premio:
		var n := [0, 0, 0]
		var nominal := 0.0
		var corr := 0.0
		var ing := 0.0
		for x in v:
			n[["arquivo", "estimada", "partida"].find(x[Dados.FONTE])] += 1
			nominal += x[Dados.NOMINAL]
			corr += x[Dados.BIL]
			ing += x[Dados.ING]
		resumo.add_child(Pecas.maquina("Rendas documentadas %d   ·   estimadas %d   ·   simuladas %d" % n))
		resumo.add_child(Pecas.maquina("Nominal %s   ·   Em %d %s   ·   Público %s" % [m.dinheiro(nominal), m.ano(), m.dinheiro(corr * m.indice()), _valor("ing", ing)]))
	for x in v.slice(pagina * 30, pagina * 30 + 30):
		if premio:
			linhas.add_child(Ui.rot("%s  ·  %s  ·  %s" % [str(x[1]) if x[1] else "Sem ano", x[0], x[2] if x[2] else "Sem obra associada"], 16, Ui.TINTA, false, true))
			continue
		var info := "%d  ·  %s  ·  %s  ·  %s  ·  %s" % [x[Dados.ANO], Dados.FONTES[x[Dados.FONTE]], Banco.genero(Banco.GEN[x[Dados.G1]]),
			"Crítica %d" % x[Dados.NOTA] if x[Dados.NOTA] else "Sem nota", "%d min" % x[Dados.DUR] if x[Dados.DUR] else "Duração ausente"]
		var titulo := Ui.coluna([Ui.corta(Ui.rot(x[Dados.TIT], 17, Ui.TINTA, true)), Ui.corta(Ui.rot(info, 14, Ui.CINZA))], 3)
		var renda := Ui.coluna([Ui.rot("%s nominais  ·  %s corrigidos" % [m.dinheiro(x[Dados.NOMINAL]), m.dinheiro(x[Dados.BIL] * m.indice())]),
			Ui.rot("%s ingressos %s  ·  %s" % [_valor("ing", x[Dados.ING]), "estimados" if x[Dados.ING_EST] else "simulados",
				"Custo de %s em %d" % [m.dinheiro(x[Dados.CUSTO] * m.indice()), m.ano()] if x[Dados.CUSTO] else "Custo desconhecido"], 14, Ui.CINZA)], 3)
		linhas.add_child(Ui.clicavel(Ui.linha([Ui.cresce(titulo), renda], 15), jogo.abrir_obra.bind(x[Dados.ID]), false, 10, Ui.PAINEL))
	return Ui.coluna([cab, Pecas.folha(resumo, 16), Ui.enche(rola("amostra%d" % pagina, linhas))], 12)


func _csv(v: Array) -> void:
	var box := FileDialog.new()
	box.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	box.access = FileDialog.ACCESS_FILESYSTEM
	box.add_filter("*.csv", "Obras da amostra")
	box.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	box.current_file = "Amostra-%d.csv" % m.ano()
	box.file_selected.connect(func(path):
		jogo.avisar("Amostra exportada." if Dados.exportar(m, v, path) == OK else "Falha ao gravar o CSV.")
		box.queue_free())
	box.canceled.connect(box.queue_free)
	add_child(box)
	box.popup_centered_ratio(0.65)


func _abrir_fonte(x: Dictionary) -> void:
	if m.series.has(x.obra):
		jogo.estado("series").merge({"aba": "minhas", "temp": x.get("temporada", 0), "ep": x.get("ep", 0)}, true)
	jogo.abrir_obra(x.obra)


func _memoria() -> Control:
	var tipo: String = est.get("pergunta", "perdas")
	var chaves := Pesquisa.PERGUNTAS.keys()
	var menu := Ui.coluna([], 4)
	for k in chaves:
		var txt := Ui.rot(Pesquisa.PERGUNTAS[k][0], 16, Ui.TINTA, k == tipo, true)
		menu.add_child(Ui.clicavel(txt, muda.bind("pergunta", k), k == tipo, 11, Ui.PAINEL))
	var linhas := Pesquisa.apurar(m, tipo)
	var q: Array = Pesquisa.PERGUNTAS[tipo]
	var folha := Ui.coluna([Pecas.maquina_forte(q[0], 20), Pecas.maquina(q[1]),
		Pecas.maquina("%s    /    %d registros" % [m.data_curta(m.semana), linhas.size()], 14, Pecas.CINZA_PAPEL)], 8)
	if tipo == "carreira" and m.fundador:
		var d := m.fundador
		folha.add_child(Pecas.maquina("Patrimônio %s  ·  Participação %.1f%%  ·  Pró-labore recebido %s  ·  Dividendos %s" % [
			m.dinheiro(d.patrimonio), d.participacao, m.dinheiro(d.pagos), m.dinheiro(d.dividendos)]))
		if d.sucessor: folha.add_child(Pecas.maquina("Sucessão de %s" % d.sucessor))
	var c := Ui.coluna([Pecas.folha(folha, 16)], 12)
	if not linhas: c.add_child(Ui.rot("Ainda não há dados suficientes para esta comparação.", 16, Ui.CINZA, false, true))
	var chave := "pag_" + tipo
	var pg := clampi(est.get(chave, 0), 0, maxi(0, ceili(linhas.size() / 30.0) - 1))
	if linhas.size() > 30: c.add_child(_paginar(linhas.size(), pg, chave))
	for x in linhas.slice(pg * 30, pg * 30 + 30):
		var cab := Ui.linha([Ui.corta(Ui.rot(x.titulo, 18, Ui.TINTA, true)), Ui.rot(x.valor, 18, Ui.destaque, true)], 10)
		if x.pessoa: cab.add_child(Ui.bot("Carreira", jogo.abrir_pessoa.bind(x.pessoa)))
		if x.obra and not x.has("obras"): cab.add_child(Ui.bot("Ver obra", _abrir_fonte.bind(x)))
		var bloco := Ui.coluna([cab, Ui.rot(x.texto, 15, Ui.CINZA, false, true)], 6)
		if x.get("obras", []):
			var itens: Array = x.obras
			var lista := []
			for obra in itens:
				var detalhe: String = obra.get("texto", "")
				if obra.has("valor"): detalhe = m.dinheiro(obra.valor)
				if obra.has("audiencia"): detalhe = Mundo.gente_txt(obra.audiencia)
				lista.append(m.obra(obra.id).get("titulo", obra.id) + ("    ·    " + detalhe if detalhe else ""))
			var indice := [0]
			var op := Ui.opcoes(lista, 0, func(i): indice[0] = i)
			op.fit_to_longest_item = false
			op.clip_text = true
			bloco.add_child(Ui.linha([Ui.cresce(op), Ui.bot("Ver obra", func(): _abrir_fonte({"obra": itens[indice[0]].id}))], 12))
		c.add_child(Ui.painel(bloco, 14))
	return mestre("pergunta", rola("investigar", menu), rola("%s_%d" % [tipo, pg], c), 262)
