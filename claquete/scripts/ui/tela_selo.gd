extends Tela
## Meu selo: o que a casa defende, quem a segue, os filmes prontos que ela compra nos festivais, os diretores da casa e a loja.


func topo() -> Control:
	if not Selo.tem(m): return null
	var k := Selo.mercado(m)
	var n: int = k.filmes.filter(func(x): return x.estado == "aberto").size() if k else 0
	return abas("aba", [["cara", "Identidade"], ["comprar", "Comprar filmes" + (" (%d)" % n if n else "")], ["casa", "Diretores da casa"], ["loja", "Loja"]], "cara")


func monta() -> Control:
	if not Selo.tem(m) or est.get("trocar", false): return _escolher()
	match est.get("aba", "cara"):
		"comprar": return _comprar()
		"casa": return _casa()
		"loja": return _loja()
	return _cara()


static func cor(id: String) -> Color:
	return Color(Selo.MANIFESTOS[id].cor)


# ---------------------------------------------------------------- escolher o manifesto

func _escolher() -> Control:
	var tem := Selo.tem(m)
	var c := Ui.coluna([], 14)
	c.add_child(Ui.linha([Ui.cresce(Ui.coluna([Ui.tit("Que filmes só a sua casa faria?" if not tem else "Mudar de rumo", 40),
		Ui.rot("Um selo é um gosto que o público reconhece. Cada filme com a cara da casa traz fãs, e fã aparece na estreia pequena, compra na loja e puxa conversa. Filme fora da cara afasta." if not tem else "Quatro em cada dez fãs vão embora quando a casa muda de rumo. Depois, só dá para mudar de novo em dois anos.", 16, Ui.CINZA, false, true)], 4))] + ([Ui.bot("Voltar", func(): muda("trocar", false))] if tem else [Ui.bot_ic("varinha", _marca, "Símbolo, letras, material, fundo, entrada, efeitos e som", 18, "Mudar o logotipo")]), 16))
	var g := Ui.grade(4, [], 12)
	for id in Selo.MANIFESTOS:
		var M: Dictionary = Selo.MANIFESTOS[id]
		var gs := Ui.fluxo(M.generos.map(func(x): return Pecas.tarja(x)), 6)
		var faixa := ColorRect.new()
		faixa.color = cor(id)
		faixa.custom_minimum_size = Vector2(0, 6)
		var atual: bool = tem and m.estudio.selo.id == id
		var b := Ui.bot("É o rumo de hoje" if atual else "Escolher este", func():
			Selo.fundar(m, id)
			m.salvar()
			est.trocar = false
			jogo.avisar("O selo agora defende: %s" % M.lema)
			jogo.atualizar(), not atual)
		b.disabled = atual or (tem and not Selo.pode_mudar(m))
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		var tx := Ui.coluna([faixa, Ui.tit(M.nome, 30), Ui.rot(M.lema, 16, Ui.TINTA, true, true), Ui.enche(Ui.rot(M.texto, 15, Ui.CINZA, false, true)), gs, b], 9)
		var p := Ui.painel(tx, 16)
		p.custom_minimum_size.y = 268
		g.add_child(Ui.cresce(p))
	c.add_child(g)
	return rola("manifestos", c)


# ---------------------------------------------------------------- identidade

func _marca() -> void:
	var e := m.estudio
	AtelieMarca.abre(jogo, e.get("marca", {"nome": e.nome, "pais": e.pais, "lema": ""}), func(d):
		Fundador.trocar_marca(m, d)
		jogo.atualizar()
		jogo.avisar("Marca nova. Ela abre os próximos filmes; os antigos guardam a deles."))


func _cartao_marca() -> Control:
	var v := Vinheta.nova(m.estudio.get("marca", {"nome": m.estudio.nome, "lema": ""}), true)
	v.som = true
	v.custom_minimum_size = Vector2(300, 169)
	return secao("A marca da casa", Ui.coluna([v, Ui.linha([Ui.bot_ic("varinha", _marca, "Símbolo, letras, material, fundo, entrada, efeitos e som", 18, "Mudar o logotipo"), Ui.bot_ic("play", v.repetir, "Ver a abertura com som", 17)], 8)], 8))


func _cara() -> Control:
	var s: Dictionary = m.estudio.selo
	var M := Selo.manifesto(m)
	var esq := Ui.coluna([], 18)
	var cab := Ui.linha([], 18)
	var bloco := ColorRect.new()
	bloco.color = cor(s.id)
	bloco.custom_minimum_size = Vector2(8, 0)
	cab.add_child(bloco)
	cab.add_child(Ui.cresce(Ui.coluna([Ui.tit(M.lema, 44), Ui.rot("%s. %s" % [M.nome, M.texto], 16, Ui.CINZA, false, true)], 4)))
	var tr := Ui.bot("Mudar de rumo", func(): muda("trocar", true))
	tr.disabled = not Selo.pode_mudar(m)
	tr.tooltip_text = "" if Selo.pode_mudar(m) else "Dá para mudar de novo a partir de %s" % m.data_txt(int(s.mudou) + 104)
	tr.size_flags_vertical = SIZE_SHRINK_BEGIN
	cab.add_child(tr)
	esq.add_child(cab)
	esq.add_child(Ui.linha([Pecas.numero(Selo.fas_txt(m), "fãs do selo", Ui.TINTA, 40), Pecas.numero("%d" % int(s.amor), "carinho, de 0 a 100", Ui.cor_nota(s.amor), 40),
		Pecas.numero(m.dinheiro(s.vendeu), "vendido na loja", Ui.TINTA, 40), Pecas.numero(str(s.comprados.size()), "filmes comprados", Ui.TINTA, 40)], 44))
	# próximos filmes
	var vindo := Ui.coluna([], 8)
	var fila := m.meus().filter(func(f): return f.fase not in ["catalogo", "cartaz", "cancelado"])
	for f in fila: vindo.add_child(_linha_cara(f))
	esq.add_child(secao("O que vem aí", vindo if fila else Ui.rot("Nenhum filme em andamento. Os roteiros à venda mostram quais têm a cara da casa.", 15, Ui.CINZA, false, true)))
	# roteiros que combinam
	var rs := m.roteiros.duplicate()
	var nota := {}
	for r in rs: nota[r.id] = Selo.cara(m, r).v
	rs.sort_custom(func(a, b): return nota[a.id] > nota[b.id])
	var lr := Ui.grade(2, [], 8)
	for r in rs.slice(0, 4):
		var l := Ui.linha([Ui.selo(nota[r.id], 38), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(r.titulo, 16, Ui.TINTA, true)), Ui.corta(Ui.rot("%s. %s" % [Pecas.generos(r), m.dinheiro(r.preco)] + (" · da casa" if r.has("da_casa") else ""), 14, Ui.CINZA))], 0))], 10)
		lr.add_child(Ui.cresce(Ui.clicavel(l, func(): jogo.estado("roteiros").merge({"aba": "comprar", "sel": r.id}, true); jogo.ir("roteiros"), false, 8, Ui.PAINEL)))
	esq.add_child(secao("Roteiros à venda com a cara da casa", lr))
	var dir := Ui.coluna([_cartao_marca()], 18)
	if s.hist.size():
		var h: Array = s.hist.duplicate()
		var lin := Ui.coluna([], 8)
		for x in h.slice(0, 8):
			if not m.filmes.has(x.filme): continue
			var f: Dictionary = m.filmes[x.filme]
			var ganhou: float = x.fas
			lin.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, f, 36), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(f.titulo, 15, Ui.TINTA, true)), Ui.corta(Ui.rot(Selo.cara_txt(x.cara), 13, Ui.CINZA))], 0)),
				Ui.rot(("+" if ganhou >= 0 else "−") + Selo.numero(absf(ganhou)), 15, Ui.BOM if ganhou >= 0 else Ui.RUIM, true)], 10), jogo.abrir_obra.bind(f.id), false, 5))
		dir.add_child(secao("Quem trouxe e quem levou fãs", lin))
	var falas := Selo.fala_dos_fas(m)
	if falas:
		var fl := Ui.coluna([], 8)
		for x in falas: fl.add_child(Ui.painel(Ui.rot(x[0], 15, Ui.TINTA, false, true), 11))
		dir.add_child(secao("O que os fãs dizem", fl))
	dir.add_child(secao("Como o selo ajuda", Ui.coluna([
		Pecas.corpo_icone("pessoas", "Estreia limitada: mais %d%% de público que já sabe do filme" % roundi(Selo.empurrao(m, {"genero": M.generos[0], "cara": 90.0, "estreia": "limitado"}) * 100.0), Ui.TINTA, 15),
		Pecas.corpo_icone("megafone", "Quem dirige aceita convites com mais vontade a partir de 55 de carinho", Ui.TINTA, 15),
		Pecas.corpo_icone("dinheiro", "Fã compra na loja enquanto o filme é assunto", Ui.TINTA, 15)], 6)))
	return Ui.linha([Ui.enche(rola("cara", esq)), lateral(rola("cara_lado", dir), 370)], 26)


func _linha_cara(f: Dictionary) -> Control:
	var c := Selo.cara(m, f)
	var mot := Ui.fluxo([], 12)
	for x in c.motivos.slice(0, 4): mot.add_child(_motivo(x))
	return Ui.clicavel(Ui.linha([Poster.novo(m, f, 46), Ui.cresce(Ui.coluna([Ui.linha([Ui.cresce(Ui.corta(Ui.rot(f.titulo, 17, Ui.TINTA, true))), Ui.rot(Selo.cara_txt(c.v), 14, Ui.cor_nota(c.v), true)], 10), Ui.barra(c.v, cor(m.estudio.selo.id), 6), mot], 5))], 12),
		func(): jogo.filme_sel = f.id; jogo.ir("filmes"), false, 9, Ui.PAINEL)


static func _motivo(t: String) -> Control:
	var bom := t.begins_with("+")
	return Pecas.corpo_icone("mais" if bom else "menos", t.substr(2), Ui.BOM if bom else Ui.RUIM, 13)


# ---------------------------------------------------------------- comprar

func _comprar() -> Control:
	var k := Selo.mercado(m)
	var prox := Selo.agenda(m)
	var lado := Ui.coluna([], 6)
	for c in prox.slice(0, 8):
		lado.add_child(Ui.linha([Bandeira.no(c.iso, 13), Ui.cresce(Ui.corta(Ui.rot(c.nome, 15, Ui.TINTA, true))), Ui.rot("agora" if c.em == 0 else "em %s" % Mundo.semanas_txt(c.em), 14, Ui.CINZA)], 8))
	var dir := Ui.coluna([secao("Próximos mercados", lado)], 18)
	var comprados: Array = m.estudio.selo.comprados.filter(func(id): return m.filmes.has(id))
	if comprados:
		var l := Ui.coluna([], 6)
		for id in comprados.slice(0, 6):
			var f: Dictionary = m.filmes[id]
			var saldo := m.lucro(f)
			l.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, f, 36), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(f.titulo, 15, Ui.TINTA, true)), Ui.corta(Ui.rot("Pagou %s" % m.dinheiro(f.comprado.preco), 13, Ui.CINZA))], 0)),
				Ui.rot("Marque a estreia" if f.fase == "pronto" and f.data < 0 else m.dinheiro(saldo), 14, Ui.MEDIO if f.fase == "pronto" else (Ui.BOM if saldo > 0 else Ui.RUIM), true)], 8), func(): jogo.filme_sel = id; jogo.ir("filmes"), false, 5))
		dir.add_child(secao("Comprados pela casa", l))
	var esq := Ui.coluna([], 14)
	if k.is_empty():
		esq.add_child(vazio("Nenhum mercado aberto nesta semana", "Nos grandes festivais, filmes prontos procuram quem os lance. %s." % ("O próximo é o %s, em %s" % [prox[0].nome, Mundo.semanas_txt(maxi(1, prox[0].em))] if prox else "Os mercados de festival ainda não existem nesta época")))
	else:
		esq.add_child(Ui.coluna([Ui.tit("Mercado do " + k.nome, 38), Ui.rot("Filmes prontos, vistos hoje por quem compra. As notas são o burburinho dos corredores e podem errar. O mercado fecha em %s." % m.data_txt(int(k.ate) + 1), 16, Ui.CINZA, false, true)], 3))
		for x in k.filmes: esq.add_child(_a_venda(x))
	return Ui.linha([Ui.enche(rola("mercado", esq)), lateral(rola("mercado_lado", dir), 340)], 26)


func _a_venda(x: Dictionary) -> Control:
	var p := m.pessoa(x.direcao)
	var tx := Ui.coluna([Ui.linha([Pecas.tarja(x.genero), Bandeira.no(x.pais, 13), Ui.rot("Direção de %s" % p.nome, 14, Ui.CINZA)], 8), Ui.corta(Ui.tit(x.titulo, 30)), Ui.rot(x.roteiro.premissa, 15, Ui.TINTA, false, true)], 4)
	var c := Selo.cara(m, x.roteiro)
	tx.add_child(Ui.rot(Selo.cara_txt(c.v), 14, Ui.cor_nota(c.v), true))
	var notas := Ui.linha([Ui.coluna([Ui.selo(x.burburinho, 46), Ui.rot("crítica", 13, Ui.CINZA)], 3), Ui.coluna([Ui.selo(x.sala, 46), Ui.rot("sala", 13, Ui.CINZA)], 3)], 14)
	notas.size_flags_vertical = SIZE_SHRINK_CENTER
	var bots := Ui.coluna([], 5)
	bots.custom_minimum_size.x = 268
	bots.size_flags_vertical = SIZE_SHRINK_CENTER
	match x.estado:
		"aberto":
			for q in [["Pagar o pedido", 1.0], ["Cobrir a concorrência", 1.3], ["Fechar esta noite", 1.65]]:
				var v: float = x.pede * q[1]
				var b := Ui.bot("%s · %s" % [q[0], m.dinheiro(v)], func(): _ofertar(x, q[1]), q[1] == 1.3)
				b.tooltip_text = "Chance de levar: %d%%. %s também quer." % [roundi(Selo.chance(m, x, q[1]) * 100.0), x.rival]
				b.disabled = v > m.estudio.caixa
				bots.add_child(Ui.linha([Ui.cresce(b), Ui.larg(Ui.ao_lado(Ui.rot("%d%%" % roundi(Selo.chance(m, x, q[1]) * 100.0), 15, Ui.CINZA)), 42)], 6))
		"comprado": bots.add_child(Pecas.corpo_icone("ok", "É seu. Falta marcar a estreia.", Ui.BOM, 16))
		_: bots.add_child(Pecas.corpo_icone("fechar", "%s levou" % x.rival, Ui.CINZA, 16))
	return Ui.painel(Ui.linha([Ui.cresce(tx), notas, bots], 22), 14)


func _ofertar(x: Dictionary, vezes: float) -> void:
	var f := Selo.ofertar(m, x, vezes)
	m.salvar()
	if f:
		jogo.avisar("\"%s\" é da casa. Capa e estreia agora são com você." % f.titulo)
	else: jogo.avisar("%s cobriu a oferta e levou \"%s\"." % [x.rival, x.titulo])
	jogo.atualizar()


# ---------------------------------------------------------------- diretores da casa

func _casa() -> Control:
	var s: Dictionary = m.estudio.selo
	var c := Ui.coluna([], 20)
	var vivos: Array = s.casa.filter(func(x): return x.ate > m.semana)
	var g := Ui.grade(4, [], 14)
	for i in Selo.MAX_CASA:
		if i < vivos.size():
			var x: Dictionary = vivos[i]
			var p := m.pessoa(x.id)
			var col := Ui.coluna([Pecas.cartao(m, x.id, jogo.abrir_pessoa.bind(x.id), {"w": 190.0}), Ui.rot("Até %s" % m.data_txt(x.ate), 14, Ui.CINZA),
				Ui.rot("%d filme%s pela casa" % [x.filmes, "" if x.filmes == 1 else "s"] if x.filmes else "Ainda sem filme pela casa", 14, Ui.TINTA)], 4)
			var r := m.roteiros.filter(func(q): return q.get("da_casa", "") == x.id)
			if r.size(): col.add_child(Ui.bot("Ler \"%s\"" % r[0].titulo.left(20), func(): jogo.estado("roteiros").merge({"aba": "comprar", "sel": r[0].id}, true); jogo.ir("roteiros"), true))
			else: col.add_child(Ui.rot("Próxima ideia perto de %s" % m.data_txt(maxi(x.ideia, m.semana + 1)), 14, Ui.CINZA, false, true))
			g.add_child(col)
		else:
			var v := Ui.painel(Ui.coluna([Icone.no("mais", 34, Ui.APAGADO), Ui.rot("Lugar vago", 16, Ui.CINZA, true)], 8), 18)
			v.custom_minimum_size = Vector2(190, 120)
			v.size_flags_vertical = SIZE_SHRINK_BEGIN
			g.add_child(v)
	c.add_child(secao("Quem é da casa", Ui.coluna([Ui.rot("Quatro anos de contrato: a casa lê primeiro, paga menos pelo roteiro e garante o corte final. Em troca, quem dirige aceita quase todo convite e aproxima os fãs.", 15, Ui.CINZA, false, true), g], 12)))
	var l := Ui.grade(2, [], 10)
	for id in Selo.candidatos(m):
		var trava := Selo.trava_casa(m, id)
		var v := Selo.vontade(m, id)
		var b := Ui.bot("Assinar por %s" % m.dinheiro(Selo.custo_casa(m, id)), func():
			if Selo.assinar(m, id):
				m.salvar()
				jogo.avisar("%s agora é da casa." % m.pessoa(id).nome)
				jogo.atualizar(), trava == "")
		b.disabled = trava != ""
		b.tooltip_text = trava
		var p := m.pessoa(id)
		var sub := "%d anos, %s" % [Elenco.idade(m, id), Banco.pais(p.pais)]
		l.add_child(Ui.cresce(Ui.clicavel(Ui.linha([Retrato.novo(m, id, 64, 74), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(p.nome, 17, Ui.TINTA, true)), Ui.corta(Ui.rot(sub, 14, Ui.CINZA)), Ui.medidor("Vontade", v, 110)], 3)), b], 12), jogo.abrir_pessoa.bind(id), false, 9, Ui.PAINEL)))
	c.add_child(secao("Vozes que combinam com o selo", l))
	return rola("casa", c)


# ---------------------------------------------------------------- loja

func _loja() -> Control:
	var s: Dictionary = m.estudio.selo
	var fs := m.lancados().filter(func(f): return not f.get("empresa_anterior", false))
	fs.sort_custom(func(a, b): return a.lancado > b.lancado)
	if fs.is_empty(): return vazio("A loja abre com o primeiro filme", "Camiseta, roteiro em livro, vinil, objeto de cena, cartaz numerado e vela, sempre com a arte do filme.")
	var sel: Dictionary = fs[0]
	for f in fs: if f.id == est.get("filme", ""): sel = f
	var fita := Ui.linha([], 6)
	for f in fs.slice(0, 12): fita.add_child(Ui.clicavel(Poster.novo(m, f, 58), muda.bind("filme", f.id), f.id == sel.id, 5))
	var g := Ui.grade(3, [], 14)
	for k in Selo.PRODUTOS:
		var P: Dictionary = Selo.PRODUTOS[k]
		var ja: Array = s.loja.filter(func(x): return x.filme == sel.id and x.produto == k)
		var pe: Control
		if ja:
			var x: Dictionary = ja[0]
			pe = Ui.coluna([Ui.rot("%s vendidos, %s" % [_mil(x.vendeu), m.dinheiro(x.renda)], 15, Ui.BOM if x.renda > x.custo else Ui.TINTA, true), Ui.rot("Na loja desde %s" % m.data_txt(x.s), 13, Ui.CINZA)], 1)
		else:
			var trava := Selo.pode_vender(m, sel, k)
			pe = Ui.bot("Produzir por %s" % m.dinheiro(P.custo * m.indice()) if trava == "" else trava, func():
				if Selo.lancar_produto(m, sel, k):
					m.salvar()
					jogo.avisar("%s de \"%s\" na loja." % [P.nome, sel.titulo])
					jogo.atualizar(), trava == "")
			pe.disabled = trava != ""
		var im := CenterContainer.new()
		im.add_child(Produto.novo(m, sel, k, 170))
		g.add_child(Ui.cresce(Ui.painel(Ui.coluna([im, Ui.linha([Ui.cresce(Ui.rot(P.nome, 17, Ui.TINTA, true)), Ui.rot(m.dinheiro(P.preco * m.indice() / 1000000.0), 15, Ui.CINZA)], 8), Ui.rot(P.texto, 14, Ui.CINZA, false, true), pe], 6), 14)))
	var dir := Ui.coluna([], 18)
	var total := {}
	for x in s.loja:
		var n: int = x.semanas.size()
		for i in n: total[n - i] = total.get(n - i, 0) + x.semanas[i]
	if total.size() > 2:
		var v := []
		for i in range(mini(26, total.keys().max()), 0, -1): v.append(total.get(i, 0))
		dir.add_child(secao("Peças vendidas por semana", Grafico.colunas(v, {"alt": 130, "fmt": func(y): return _mil(int(y))})))
	var top: Array = s.loja.duplicate()
	top.sort_custom(func(a, b): return a.renda > b.renda)
	if top:
		var l := Ui.coluna([], 6)
		for x in top.slice(0, 7):
			if not m.filmes.has(x.filme): continue
			l.add_child(Ui.linha([Produto.novo(m, m.filmes[x.filme], x.produto, 48), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(Selo.PRODUTOS[x.produto].nome, 15, Ui.TINTA, true)), Ui.corta(Ui.rot(m.filmes[x.filme].titulo, 13, Ui.CINZA))], 0)), Ui.rot(m.dinheiro(x.renda), 15, Ui.TINTA, true)], 8))
		dir.add_child(secao("Mais vendidos", l))
	else: dir.add_child(secao("Quem compra", Ui.rot("Os %s fãs do selo. A procura é maior nas primeiras semanas depois da estreia e volta em dezembro." % Selo.fas_txt(m), 15, Ui.CINZA, false, true)))
	return Ui.linha([Ui.enche(Ui.coluna([fita, Ui.corta(Ui.tit("Loja de \"%s\"" % sel.titulo, 32)), rola("loja", g)], 12)), lateral(rola("loja_lado", dir), 330)], 26)


static func _mil(n: int) -> String:
	return "%.1f mil".replace("%.1f", ("%.1f" % (n / 1000.0)).replace(".", ",")) if n >= 1000 else str(n)
