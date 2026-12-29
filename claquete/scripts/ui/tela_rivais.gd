extends Tela
## Rivais: o mercado ao vivo, as casas concorrentes e quem as comanda, o calendário de todo mundo e o placar das disputas.

const FILTROS := {"tudo": ["Tudo", []], "estreias": ["Salas e estreias", ["estreia", "mercado"]], "sets": ["Produção", ["producao"]], "gente": ["Elenco", ["elenco"]], "premios": ["Prêmios e festivais", ["premio", "festival"]], "casas": ["Casas rivais", []]}


func topo() -> Control:
	var n: int = Concorrentes.dados(m).get("duelos", []).size()
	return abas("aba", [["vivo", "Mercado ao vivo"], ["casas", "Casas rivais"], ["agenda", "Calendário"], ["placar", "Disputas" + (" (%d)" % n if n else "")]], "vivo")


func monta() -> Control:
	Concorrentes.comecar(m)
	match est.get("aba", "vivo"):
		"casas": return _casas()
		"agenda": return _agenda()
		"placar": return _placar()
	return _vivo()


static func cor_casa(c: Dictionary) -> Color:
	var a := Color(c.marca.cores[0])
	var b := Color(c.marca.cores[1])
	return a if a.s * a.v > b.s * b.v else b


## Símbolo da casa, pequeno, com as cores dela.
static func marca(c: Dictionary, larg := 72.0) -> Control:
	var v := Vinheta.nova(c.marca, false)
	v.custom_minimum_size = Vector2(larg, larg * 0.62)
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	return v


# ---------------------------------------------------------------- ao vivo

func _vivo() -> Control:
	var esq := Ui.coluna([], 18)
	var p := Rivais.parada(m, m.semana, 6)
	if p:
		var l := Ui.linha([], 14)
		for i in p.size():
			var x: Dictionary = p[i]
			var o: Dictionary = x.obra
			var c := Ui.coluna([Poster.novo(m, o, 122), Ui.linha([Ui.tit(str(i + 1), 30, Ui.AMARELO if o.meu else Ui.TINTA), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(o.titulo, 14, Ui.AMARELO if o.meu else Ui.TINTA, true)), Ui.corta(Ui.rot(m.dinheiro(x.renda), 13, Ui.CINZA))], -1))], 7)], 5)
			l.add_child(Ui.larg(Ui.clicavel(c, jogo.abrir_obra.bind(o.id), false, 4), 130))
		esq.add_child(secao("Nas salas do mundo, semana de %s" % m.data_curta(m.semana), l))
	var filtro: String = est.get("filtro", "tudo")
	esq.add_child(Ui.escolha(FILTROS.keys().map(func(k): return [k, FILTROS[k][0]]), filtro, func(v): muda("filtro", v)))
	var nomes := Concorrentes.casas(m).map(func(c): return c.nome)
	var vs := m.noticias.filter(func(n):
		if n.tipo in ["estudio", "conquista", "olheiro", "serie"]: return false
		if filtro == "casas": return nomes.any(func(x): return String(n.txt).contains(x))
		return FILTROS[filtro][1].is_empty() or n.tipo in FILTROS[filtro][1])
	var feed := Ui.coluna([], 5)
	var s := -1
	for n in vs.slice(0, 44):
		if n.s != s:
			s = n.s
			feed.add_child(Ui.rot("Esta semana" if s == m.semana else ("Semana passada" if s == m.semana - 1 else "Há %s" % Mundo.semanas_txt(m.semana - s)), 14, Ui.CINZA, true))
		feed.add_child(_noticia(n))
	if vs.is_empty(): feed.add_child(Ui.rot("Nada por aqui ainda. Avance uma semana e o mercado se mexe.", 15, Ui.CINZA, false, true))
	esq.add_child(feed)
	var dir := Ui.coluna([], 20)
	dir.add_child(secao("Quem mais vendeu em 12 meses", _ranking(8)))
	var vem := Ui.coluna([], 3)
	for o in Concorrentes.agenda(m, 12).slice(0, 7): vem.add_child(Pecas.obra(m, o, jogo, "%s · %s" % [m.data_curta(o.semana_abs), o.estudio], null, 34))
	if vem.get_child_count(): dir.add_child(secao("Vem aí", vem, Ui.bot("Calendário", func(): muda("aba", "agenda"); jogo.atualizar())))
	return Ui.linha([Ui.enche(rola("vivo", esq)), lateral(rola("vivo_lado", dir), 380)], 26)


func _noticia(n: Dictionary) -> Control:
	var l := Ui.linha([], 12)
	var o: Dictionary = m.obra(n.filme) if n.filme != "" else {}
	var meu: bool = o.get("meu", false) or String(n.txt).contains(m.estudio.nome)
	if n.quem != "" and not m.pessoa(n.quem).is_empty() and n.tipo in ["elenco", "producao"]: l.add_child(Retrato.novo(m, n.quem, 38, 48))
	elif not o.is_empty() and not o.get("serie", false): l.add_child(Poster.novo(m, o, 32))
	else: l.add_child(Icone.no("jornal", 20, Ui.CINZA))
	var t := Ui.rot(n.txt, 16, Ui.TINTA, meu, true)
	t.size_flags_vertical = SIZE_SHRINK_CENTER
	l.add_child(Ui.cresce(t))
	var fn := func(): pass
	if not o.is_empty(): fn = jogo.abrir_obra.bind(o.id)
	elif n.quem != "": fn = func(): jogo.pessoa_sel = n.quem; jogo.ir("elenco")
	return Ui.clicavel(l, fn, false, 7, Ui.PAINEL)


func _ranking(quantos: int) -> Control:
	var c := Ui.coluna([], 7)
	var r := Concorrentes.ranking(m, quantos)
	var topo_: float = maxf(0.0001, r[0].v)
	for x in r:
		var cor: Color = Ui.AMARELO if x.meu else (cor_casa(Concorrentes.casa(m, x.id)) if x.id and Concorrentes.casa(m, x.id).has("chefe") else Ui.CINZA)
		var nome := Ui.linha([Ui.larg(Ui.rot("%dº" % x.lugar if x.v > 0.0 else "–", 15, Ui.CINZA), 34), Ui.cresce(Ui.corta(Ui.rot(x.nome, 15, Ui.TINTA, x.meu or x.id != ""))), Ui.rot(m.dinheiro(x.v), 15, Ui.TINTA, true)], 6)
		var fn := func():
			if x.id and Concorrentes.casa(m, x.id).has("chefe"):
				est.casa = x.id
				est.aba = "casas"
				jogo.atualizar()
			elif x.obra: jogo.abrir_obra(x.obra.id)
		c.add_child(Ui.clicavel(Ui.coluna([nome, Ui.barra(100.0 * x.v / topo_, cor, 5)], 3), fn, x.meu, 5))
	return c


# ---------------------------------------------------------------- casas

func _casas() -> Control:
	var cs := Concorrentes.casas(m)
	cs.sort_custom(func(a, b): return a.rixa > b.rixa)
	var c: Dictionary = cs[0]
	for x in cs: if x.id == est.get("casa", ""): c = x
	var lista := Ui.coluna([], 6)
	for x in cs:
		var tx := Ui.coluna([Ui.corta(Ui.rot(x.nome, 16, Ui.TINTA, true)), Ui.corta(Ui.rot("%s, %s" % [x.chefe.nome, Concorrentes.temper_txt(x).to_lower()], 13, Ui.CINZA)), Ui.corta(Ui.rot(Concorrentes.laco(x), 13, Concorrentes.cor_laco(x), true))], 0)
		lista.add_child(Ui.clicavel(Ui.linha([Retrato.novo(m, x.chefe, 54, 66), Ui.cresce(tx)], 11), muda.bind("casa", x.id), x.id == c.id, 8, Ui.PAINEL))
	return Ui.linha([lateral(rola("lista_casas", lista), 320), Ui.enche(rola("casa_" + c.id, _casa(c)))], 24)


func _casa(c: Dictionary) -> Control:
	var T := Concorrentes.temper(c)
	var ch: Dictionary = c.chefe
	var v := Ui.coluna([], 20)
	var tx := Ui.coluna([Ui.linha([Bandeira.no(c.pais, 15), Ui.rot("%s · desde %d" % [Banco.pais(c.pais), c.fundado], 14, Ui.CINZA)], 7), Ui.corta(Ui.tit(c.nome, 44)),
		Ui.rot("%s, %d anos. %s." % [ch.nome, m.ano() - int(ch.nasc), Concorrentes.temper_txt(c)], 17, Ui.TINTA, true, true), Ui.rot(T.desc, 16, Ui.CINZA, false, true)], 3)
	if c.has("fala") and m.semana - int(c.fala.s) < 40: tx.add_child(Ui.rot("\"%s\"" % c.fala.txt, 16, Ui.TINTA, false, true))
	v.add_child(Ui.linha([Retrato.novo(m, ch, 150, 186), Ui.cresce(tx), marca(c, 150)], 20))
	v.add_child(Ui.linha([Pecas.numero("%d a %d" % [c.eu, c.eles], "seu placar contra a casa", Ui.BOM if c.eu > c.eles else (Ui.RUIM if c.eu < c.eles else Ui.TINTA), 38), Pecas.numero(m.dinheiro(c.bil), "bilheteria desde que você abriu", Ui.TINTA, 38),
		Pecas.numero(str(c.lancados), "filmes lançados", Ui.TINTA, 38), Pecas.numero("Apertado" if c.divida > c.caixa else ("Cheio" if c.caixa > c.inicial * 1.4 else "Em ordem"), "cofre, pelo que se comenta", Ui.TINTA, 38)], 40))
	var rel := Ui.coluna([Ui.linha([Ui.rot("Rivalidade", 15, Ui.TINTA, true), Ui.espaco(), Ui.rot(Concorrentes.laco(c), 15, Concorrentes.cor_laco(c), true)], 8), Ui.barra(c.rixa, Ui.RUIM, 8),
		Ui.linha([Ui.rot("Respeito", 15, Ui.TINTA, true), Ui.espaco(), Ui.rot(str(roundi(c.respeito)), 15, Ui.CINZA)], 8), Ui.barra(c.respeito, Ui.BOM, 8),
		Ui.rot("Rivalidade alta traz estreias em cima das suas e disputa por elenco. Respeito alto traz sociedade." , 14, Ui.CINZA, false, true)], 7)
	var ac := Ui.coluna([], 7)
	for a in Concorrentes.acoes(m, c):
		var b := Ui.bot(a[1], func():
			var r := Concorrentes.agir(m, c, a[0])
			m.salvar()
			jogo.avisar(r)
			jogo.atualizar())
		b.disabled = a[3] != ""
		b.custom_minimum_size.x = 210
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		ac.add_child(Ui.linha([b, Ui.cresce(Ui.rot(a[2] + ("" if a[3] == "" else " %s." % a[3]), 14, Ui.CINZA, false, true))], 12))
	v.add_child(Ui.linha([Ui.cresce(secao("Relação com a sua casa", rel), 0.8), Ui.cresce(secao("O que você pode fazer", ac))], 30))
	var fs := Concorrentes.filmes(m, c)
	var vindo := fs.filter(func(o): return o.semana_abs > m.semana - 1 or not o.get("fechado", false))
	vindo.reverse()
	if vindo: v.add_child(secao("Em cartaz e a caminho", _parede(vindo)))
	var ja := fs.filter(func(o): return o.get("fechado", false))
	if ja: v.add_child(secao("Catálogo", _parede(ja.slice(0, 18), true)))
	var turma: Array = c.relacoes.keys().filter(func(id): return c.relacoes[id] >= 2 and not m.pessoa(id).is_empty())
	turma.sort_custom(func(a, b): return c.relacoes[a] > c.relacoes[b])
	var pe := Ui.linha([], 30)
	if turma:
		var g := Ui.grade(2, [], 6)
		for id in turma.slice(0, 8): g.add_child(Ui.cresce(Pecas.pessoa(m, id, jogo)))
		pe.add_child(Ui.cresce(secao("Quem costuma filmar lá", g)))
	var hist := Ui.coluna([], 7)
	for x in c.historia.slice(0, 8): hist.add_child(Ui.linha([Ui.larg(Ui.rot(m.data_curta(x[0]), 13, Ui.CINZA), 92), Ui.cresce(Ui.rot(x[1], 15, Ui.TINTA, false, true))], 8))
	if c.historia: pe.add_child(Ui.cresce(secao("Entre vocês", hist)))
	if pe.get_child_count(): v.add_child(pe)
	return v


func _parede(fs: Array, renda := false) -> Control:
	var g := Ui.fluxo([], 14)
	for o in fs:
		var nota := Ui.linha([Ui.cresce(Ui.corta(Ui.rot(m.dinheiro(o.bil) if renda or o.semana_abs <= m.semana else m.data_curta(o.semana_abs), 13, Ui.CINZA)))], 5)
		var c := Ui.coluna([Poster.novo(m, o, 118), Ui.corta(Ui.rot(o.titulo, 14, Ui.TINTA, true)), nota, Ui.corta(Ui.rot("Crítica %d" % roundi(o.critica) if renda else Concorrentes.etapa(m, o), 13, Ui.cor_nota(o.critica) if renda else Ui.TINTA))], 2)
		g.add_child(Ui.larg(Ui.clicavel(c, jogo.abrir_obra.bind(o.id), false, 4), 126))
	return g


# ---------------------------------------------------------------- calendário

func _agenda() -> Control:
	var ob := Concorrentes.agenda(m, 30)
	var v := Ui.coluna([Ui.rot("As próximas trinta semanas, com as estreias de todas as casas. Semana cheia divide o público; semana vazia é oportunidade.", 16, Ui.CINZA, false, true)], 8)
	var por := {}
	for o in ob: por.get_or_add(int(o.semana_abs), []).append(o)
	for s in range(m.semana + 1, m.semana + 31):
		var fs: Array = por.get(s, [])
		fs.sort_custom(func(a, b): return (1000.0 if a.meu else 0.0) + float(a.custo) > (1000.0 if b.meu else 0.0) + float(b.custo))
		var l := Ui.linha([], 10)
		var meu: bool = fs.any(func(o): return o.meu)
		l.add_child(Ui.larg(Ui.coluna([Ui.rot(m.data_curta(s), 15, Ui.AMARELO if meu else Ui.TINTA, true), Ui.rot("em " + Mundo.semanas_txt(s - m.semana), 13, Ui.CINZA)], 0), 116))
		if fs.is_empty(): l.add_child(Ui.rot("Livre", 15, Ui.BOM))
		for o in fs.slice(0, 5):
			var item := Ui.linha([Poster.novo(m, o, 40), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(o.titulo, 14, Ui.AMARELO if o.meu else Ui.TINTA, true)), Ui.corta(Ui.rot(o.estudio, 13, Ui.CINZA)), Ui.corta(Ui.rot(Banco.genero(o.genero), 13, Ui.sobre_painel(Pecas.cor_genero(o.genero))))], 0))], 8)
			l.add_child(Ui.larg(Ui.clicavel(item, jogo.abrir_obra.bind(o.id), o.meu, 5, Ui.PAINEL2), 214))
		if fs.size() > 5: l.add_child(Ui.rot("+%d" % (fs.size() - 5), 15, Ui.CINZA))
		v.add_child(Ui.painel(l, 8))
	return rola("agenda", v)


# ---------------------------------------------------------------- disputas

func _placar() -> Control:
	var d := Concorrentes.dados(m)
	var v := Ui.coluna([], 20)
	if d.duelos.is_empty() and d.placar.is_empty():
		return vazio("Nenhuma disputa ainda", "Quando um filme seu e um da casa rival chegam às salas na mesma época, o placar fecha seis semanas depois. Vale prestígio; em aposta, vale dinheiro.", Ui.bot("Ver as casas rivais", func(): est.aba = "casas"; jogo.atualizar()))
	if d.duelos:
		var c := Ui.coluna([], 10)
		for x in d.duelos: if m.filmes.has(x.f): c.add_child(_duelo(m.obra(x.f), m.obra(x.o), x, false))
		v.add_child(secao("Em andamento", c))
	if d.placar:
		var c := Ui.coluna([], 10)
		for x in d.placar: if m.filmes.has(x.f): c.add_child(_duelo(m.obra(x.f), m.obra(x.o), x, true))
		v.add_child(secao("Encerradas", c))
	return rola("placar", v)


func _duelo(meu: Dictionary, o: Dictionary, x: Dictionary, fim: bool) -> Control:
	var a: float = x.get("meu", meu.bil)
	var b: float = x.get("deles", o.get("bil", 0.0))
	var lado := func(q: Dictionary, valor: float, vence: bool, dir: bool) -> Control:
		var t := Ui.coluna([Ui.corta(Ui.rot(q.titulo, 17, Ui.TINTA, true)), Ui.corta(Ui.rot(q.estudio, 14, Ui.CINZA)), Ui.tit(m.dinheiro(valor) if valor > 0.0 else m.data_curta(q.semana_abs), 28, Ui.BOM if vence else Ui.TINTA)], 0)
		if dir: for z in t.get_children(): z.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var l := Ui.linha([Ui.cresce(t), Poster.novo(m, q, 62)] if dir else [Poster.novo(m, q, 62), Ui.cresce(t)], 12)
		return Ui.cresce(Ui.clicavel(l, jogo.abrir_obra.bind(q.id), false, 4))
	var meio := Ui.coluna([Ui.ao_lado(Ui.rot("Você venceu" if x.get("ganhei", false) else ("Venceu a casa rival" if fim else "contra"), 15, Ui.CINZA if not fim else (Ui.BOM if x.ganhei else Ui.RUIM), true), HORIZONTAL_ALIGNMENT_CENTER)], 2)
	if x.valor > 0.0: meio.add_child(Ui.ao_lado(Ui.rot("Aposta de " + m.dinheiro(x.valor), 14, Ui.MEDIO), HORIZONTAL_ALIGNMENT_CENTER))
	meio.custom_minimum_size.x = 180
	meio.size_flags_vertical = SIZE_SHRINK_CENTER
	return Ui.painel(Ui.linha([lado.call(meu, a, fim and x.ganhei, false), meio, lado.call(o, b, fim and not x.ganhei, true)], 14), 12)


# ---------------------------------------------------------------- lance na mesa

## Decisão trazida por uma casa rival, com o rosto de quem manda nela.
static func carta(j, p: Dictionary) -> Control:
	var mm: Mundo = j.m
	var c := Concorrentes.casa(mm, p.casa)
	var tx := Ui.cresce(Ui.coluna([Ui.linha([marca(c, 58), Ui.rot(c.nome, 15, Ui.TINTA, true), Ui.rot(Concorrentes.laco(c), 14, Concorrentes.cor_laco(c))], 9), Ui.tit(p.titulo, 40), Ui.rot(p.texto, 17, Ui.TINTA, false, true)], 7))
	var topo_ := Ui.linha([Ui.coluna([Retrato.novo(mm, c.chefe, 122, 154), Ui.larg(Ui.rot(c.chefe.nome, 14, Ui.TINTA, true, true), 122), Ui.larg(Ui.rot(Concorrentes.temper_txt(c), 13, Ui.CINZA, false, true), 122)], 2), tx], 20)
	if p.ctx.has("quem"): topo_.add_child(Retrato.novo(mm, p.ctx.quem, 96, 122))
	elif mm.filmes.has(p.filme): topo_.add_child(Poster.novo(mm, mm.filmes[p.filme], 96))
	var cx := Ui.coluna([topo_, Ui.espaco(2)], 9)
	for i in p.opcoes.size():
		var o: Dictionary = p.opcoes[i]
		var pode: bool = o.custo <= mm.estudio.caixa
		var l := Ui.linha([Ui.rot(o.t, 17, Ui.TINTA if pode else Ui.CINZA, true), Ui.espaco(), Ui.rot(o.det if pode else "Falta dinheiro", 15, Ui.CINZA)])
		cx.add_child(Ui.clicavel(l, func():
			if not pode: return
			j.avisar(mm.decidir(i))
			mm.salvar()
			j.atualizar(), false, 12, Ui.PAINEL2))
	return cx
