class_name TelaBastidores
extends Tela
## Clube Refletor: a revista de fofocas da época, os casais, as crises, os favores guardados e o cinema para maiores.

const ABAS := [["revista", "A revista"], ["casais", "Casais"], ["crises", "Crises"], ["favores", "Favores e conduta"], ["adulto", "Cinema adulto"]]
const ROSA := Color("e24d8b")
const PAPEL := Color("efe7d8")


func topo() -> Control:
	if not Bastidores.ligado(m): return null
	var n := Bastidores.abertas(m).size()
	return abas("aba", ABAS.filter(func(x): return x[0] != "adulto" or Bastidores.adulto(m)).map(func(x): return [x[0], x[1] + (" (%d)" % n if x[0] == "crises" and n else "")]), "revista")


func monta() -> Control:
	if not Bastidores.ligado(m):
		var c := Ui.coluna([Ui.tit("O clube está fechado", 34), Ui.larg(Ui.rot("Esta partida corre sem fofoca, suborno nem escândalo. Dá para abrir as portas agora: só personagens inventados entram nessas histórias.", 17, Ui.CINZA, false, true), 520), _niveis()], 12)
		var x := CenterContainer.new()
		x.add_child(c)
		return Ui.enche(x)
	match est.get("aba", "revista"):
		"casais": return _casais()
		"crises": return _crises()
		"favores": return _favores()
		"adulto": return _adulto()
	return _revista()


func _niveis() -> Control:
	var c := Ui.coluna([], 6)
	for i in Bastidores.NIVEIS.size():
		c.add_child(Ui.clicavel(Ui.coluna([Ui.rot(Bastidores.NIVEIS[i][0], 15, Ui.TINTA, true), Ui.rot(Bastidores.NIVEIS[i][1], 13, Ui.CINZA, false, true)], 1), func():
			Bastidores.mudar_nivel(m, i)
			jogo.atualizar(), int(m.bastidores.get("nivel", 0)) == i, 9, Ui.PAINEL2))
	return Ui.larg(c, 340)


## O cartaz só ilustra uma polêmica quando ninguém real está no filme: notícia inventada não encosta em gente de verdade.
func _cartaz_livre(id: String) -> bool:
	return m.filmes.has(id) and Producao.gente(m.filmes[id]).all(func(x): return m.pessoa(x).get("ficticio", false))


func _rosto(id: String, w := 92.0, op := {}) -> Control:
	return Retrato.novo(m, m.pessoa(id), w, w * 1.22, op)


# ---------------------------------------------------------------- a decisão que interrompe a semana

const SUBS := {"favor": "TROCA DE FAVOR", "casal": "COLUNA SOCIAL", "crise": "CRISE", "denuncia": "DENÚNCIA", "cobranca": "COBRANÇA", "": "CENSURA"}


static func carta(j, p: Dictionary) -> Control:
	var mm: Mundo = j.m
	var sub: String = p.get("sub", "")
	var cor: Color = {"favor": Color("d9a441"), "casal": Color("e24d8b"), "crise": Color("e76624"), "denuncia": Color("8f7bff"), "cobranca": Color("d9a441")}.get(sub, Color("9fb0c4"))
	var tx := Ui.coluna([Ui.linha([Icone.no(p.ic, 18, cor), Ui.rot(SUBS[sub], 14, cor, true)], 6), Ui.tit(p.titulo, 42), Ui.rot(p.texto, 18, Ui.TINTA, false, true)], 6)
	Ui.cresce(tx)
	var topo_ := Ui.linha([], 20)
	var fotos := Ui.linha([], 8)
	for id in p.quem:
		var q := mm.pessoa(id)
		if q.is_empty(): continue
		var nome := Ui.rot(q.nome, 13, Ui.TINTA, true, true)
		nome.custom_minimum_size.x = 112
		var ofi := Ui.rot(q.get("empresa", "%d anos" % Elenco.idade(mm, id)), 12, Ui.CINZA, false, true)
		ofi.custom_minimum_size.x = 112
		fotos.add_child(Ui.coluna([Retrato.novo(mm, q, 112, 142, {"roupa": q.roupa} if q.has("roupa") else {}), nome, ofi], 2))
	if fotos.get_child_count(): topo_.add_child(fotos)
	elif p.tipo == "censura" and mm.filmes.has(p.filme): topo_.add_child(Poster.novo(mm, mm.filmes[p.filme], 112))
	topo_.add_child(tx)
	var cx := Ui.coluna([topo_, Ui.espaco(2)], 9)
	for i in p.opcoes.size():
		var o: Dictionary = p.opcoes[i]
		cx.add_child(Ui.clicavel(Ui.linha([Ui.rot(o.t, 17, Ui.TINTA, true), Ui.espaco(), Ui.rot(o.det, 15, Ui.CINZA)]), func(): j.avisar(mm.decidir(i)); mm.salvar(); j.atualizar(), false, 12, Ui.PAINEL2))
	return cx


# ---------------------------------------------------------------- a revista

func _revista() -> Control:
	var P := Pecas
	var rv := Bastidores.revista(m.ano())
	var ano := m.ano()
	var tela := ano >= 2000
	var tinta := Color("1c1418")
	var capa: Array = m.bastidores.coluna
	var nome := Ui.tit(rv.nome, 92, Color("c21f4e") if not tela else ROSA)
	P.fonte(nome, "PlayfairDisplay" if ano < 1960 else "LeagueGothic")
	var pag := Ui.coluna([], 12)
	pag.add_child(Ui.linha([nome, Ui.espaco(), P.maquina("%s\n%s" % [rv.lema, m.data_txt()], 14, Color("6f5d60"), false)], 10))
	var risco := ColorRect.new()
	risco.color = tinta
	risco.custom_minimum_size.y = 3
	pag.add_child(risco)
	if capa.is_empty():
		pag.add_child(P.fonte(Ui.rot("Semana calma. Calma demais.", 40, tinta, false, true), "PlayfairDisplay"))
		pag.add_child(P.maquina("A redação espera o primeiro romance, a primeira briga ou o primeiro envelope. Não deve demorar.", 17, Color("4b3d41")))
	else:
		var n: Dictionary = capa[0]
		for x in capa.slice(0, 20): if x.quem.size() and m.semana - int(x.s) < 40: n = x; break
		var fotos := Ui.linha([], 6)
		for id in n.quem.slice(0, 2): fotos.add_child(P.folha(_rosto(id, 210.0, {"expr": "serio" if n.tipo == "crise" else "sorriso"}), 7, Color("fffaf0")))
		if n.quem.is_empty() and _cartaz_livre(n.filme): fotos.add_child(P.folha(Poster.novo(m, m.filmes[n.filme], 176), 7, Color("fffaf0")))
		var man := P.fonte(Ui.rot(n.txt, 38 if String(n.txt).length() < 90 else 30, tinta, false, true), "PlayfairDisplay")
		var tarja := Ui.etiqueta({"casal": "ROMANCE", "crise": "ESCÂNDALO", "favor": "PODER", "denuncia": "JUSTIÇA", "censura": "TESOURA"}.get(n.tipo, "EXCLUSIVO"), Color("c21f4e"), Color.WHITE, 13)
		tarja.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var tx := Ui.coluna([tarja, man, P.maquina(m.data_txt(n.s), 14, Color("6f5d60"), false)], 10)
		Ui.cresce(tx)
		if fotos.get_child_count(): pag.add_child(Ui.linha([fotos, tx], 22))
		else: pag.add_child(tx)
		var notas := Ui.grade(2, [], 14)
		for x in capa:
			if x == n or notas.get_child_count() >= 10: continue
			var t := Ui.coluna([P.maquina(m.data_curta(x.s).to_upper(), 12, Color("9b2a4a"), false), P.fonte(Ui.rot(x.txt, 16, tinta, false, true), "PlayfairDisplay")], 0)
			Ui.cresce(t)
			var l := Ui.linha([], 9)
			for id in x.quem.slice(0, 2): l.add_child(_rosto(id, 46.0))
			l.add_child(t)
			Ui.cresce(l)
			notas.add_child(l)
		var r2 := ColorRect.new()
		r2.color = Color(tinta, 0.25)
		r2.custom_minimum_size.y = 1
		pag.add_child(r2)
		pag.add_child(notas)
	var folha := P.folha(pag, 28, PAPEL)
	folha.size_flags_vertical = Control.SIZE_EXPAND_FILL
	Ui.cresce(folha)
	var dir := Ui.coluna([secao("O que se diz do estúdio", Ui.painel(Ui.coluna([_regua("Clima no set", m.bastidores.clima, "Pesa na vontade de trabalhar aqui e na qualidade das cenas."), _regua("Ética", m.bastidores.etica, "Cai com segredos e sobe quando você faz a coisa certa."), _regua("Boa vontade da imprensa", m.bastidores.imprensa, "Decide quanto uma crise esquenta.")], 14), 14))], 14)
	var ab := Bastidores.abertas(m)
	var lc := Ui.coluna([], 6)
	for c in ab: lc.add_child(_linha_crise(c))
	if ab.is_empty(): lc.add_child(Ui.rot("Nada pegando fogo esta semana.", 15, Ui.CINZA))
	dir.add_child(secao("Pegando fogo", lc))
	dir.add_child(secao("Nesta partida", _niveis()))
	var lado := Ui.larg(rola("lado", dir), 360)
	lado.size_flags_horizontal = Control.SIZE_FILL
	return Ui.linha([rola("revista", folha), lado], 20)


func _regua(nome: String, v: float, dica: String) -> Control:
	var c := Ui.coluna([Ui.linha([Ui.rot(nome, 15, Ui.TINTA, true), Ui.espaco(), Ui.tit(str(int(v)), 26, Ui.cor_nota(v))]), Ui.barra(v, Ui.cor_nota(v), 8), Ui.rot(dica, 13, Ui.CINZA, false, true)], 3)
	return c


func _linha_crise(c: Dictionary) -> Control:
	var t := Ui.coluna([Ui.corta(Ui.rot(c.titulo, 15, Ui.TINTA, true)), Ui.barra(c.calor, _cor_calor(c.calor), 6)], 4)
	Ui.cresce(t)
	return Ui.clicavel(Ui.linha([Icone.no("fogo", 22, _cor_calor(c.calor)), t], 10), func():
		est.crise = c.id
		est.aba = "crises"
		jogo.atualizar(), est.get("crise", "") == c.id and est.get("aba", "") == "crises", 9, Ui.PAINEL)


static func _cor_calor(v: float) -> Color:
	return Color("ff6a3d") if v >= 60 else (Color("f0a63a") if v >= 30 else Color("8aa0b8"))


# ---------------------------------------------------------------- casais

func _casais() -> Control:
	var g := Ui.fluxo([], 12)
	var cs: Array = m.bastidores.casais.duplicate()
	cs.sort_custom(func(a, b): return (a.fase in Bastidores.JUNTOS) and not (b.fase in Bastidores.JUNTOS))
	for c in cs: g.add_child(_casal(c))
	var esq: Control = rola("casais", g) if cs.size() else vazio("Ninguém namorando", "Quando dois personagens inventados se encontram num filme, a chance aparece. Você também pode marcar um jantar.")
	return Ui.linha([Ui.enche(esq), Ui.larg(_jantar(), 372)], 20)


func _casal(c: Dictionary) -> Control:
	var junto: bool = c.fase in Bastidores.JUNTOS
	var cor: Color = {"casados": Color("ff5c93"), "noivado": Color("ff7fae"), "namoro": ROSA, "boato": Color("9887ef"), "crise": Color("e76624")}.get(c.fase, Ui.APAGADO)
	var fotos := Control.new()
	fotos.custom_minimum_size = Vector2(300, 176)
	var a := Retrato.novo(m, c.a, 147, 176)
	var b := Retrato.novo(m, c.b, 147, 176)
	b.position.x = 153
	fotos.add_child(a)
	fotos.add_child(b)
	var bola := Control.new()
	bola.position = Vector2(150, 146)
	bola.draw.connect(func():
		bola.draw_circle(Vector2.ZERO, 25, Ui.PAINEL, true, -1, true)
		bola.draw_circle(Vector2.ZERO, 21, cor, true, -1, true)
		if not junto: bola.draw_polyline(PackedVector2Array([Vector2(-3, -12), Vector2(4, -4), Vector2(-4, 3), Vector2(3, 12)]), Ui.PAINEL, 3.0, true))
	var ic := Icone.no("coracao", 24, Color.WHITE)
	ic.position = Vector2(-12, -11)
	bola.add_child(ic)
	ic.size = Vector2(24, 24)
	ic.show_behind_parent = not junto
	fotos.add_child(bola)
	var pa := m.pessoa(c.a)
	var pb := m.pessoa(c.b)
	var fase: String = "Romance de divulgação" if c.fingido else Bastidores.FASE_TXT[c.fase]
	var q := Bastidores.quimica(m, c.a, c.b)
	var x := Ui.coluna([fotos, Ui.espaco(3), Ui.larg(Ui.corta(Ui.rot("%s e %s" % [pa.nome, pb.nome], 15, Ui.TINTA, true)), 300),
		Ui.linha([Ui.rot(fase, 14, cor.lightened(0.2), true), Ui.espaco(), Ui.rot("desde %s" % m.data_curta(c.mudou), 13, Ui.CINZA)])], 3)
	if junto and not c.fingido: x.add_child(Ui.barra(c.forca, cor, 7))
	x.add_child(Ui.rot("Química em cena %s" % Ui.sinal(q) if absf(q) > 0.1 else "Sem efeito em cena", 13, Ui.CINZA))
	if c.historia.size(): x.add_child(Ui.larg(Ui.rot(c.historia[-1][1], 13, Color("c9d0da"), false, true), 300))
	return Ui.painel(x, 12)


func _jantar() -> Control:
	var v := Bastidores.colunaveis(m).filter(func(id): return Bastidores.casal_de(m, id).is_empty())
	v.sort_custom(func(a, b): return m.fama(a) > m.fama(b))
	var a: String = est.get("ja", "")
	var b: String = est.get("jb", "")
	if a not in v: a = ""
	if b not in v or b == a: b = ""
	var mesa := Ui.linha([], 10)
	for id in [a, b]:
		if id == "":
			var vaga := CenterContainer.new()
			vaga.custom_minimum_size = Vector2(150, 184)
			vaga.add_child(Icone.no("pessoa", 44, Ui.APAGADO))
			mesa.add_child(Ui.painel(vaga, 4, Ui.PAINEL2))
		else: mesa.add_child(Ui.coluna([_rosto(id, 158.0), Ui.larg(Ui.corta(Ui.rot(m.pessoa(id).nome, 14, Ui.TINTA, true)), 158)], 3))
	var pode: bool = a != "" and b != "" and int(m.bastidores.get("jantar", -9)) != m.semana
	var bt := Ui.bot("Marcar o jantar" if int(m.bastidores.get("jantar", -9)) != m.semana else "Um jantar por semana", func():
		jogo.avisar(Bastidores.jantar(m, a, b))
		est.erase("ja")
		est.erase("jb")
		jogo.atualizar(), true)
	bt.disabled = not pode
	var lista := Ui.coluna([], 3)
	for id in v.slice(0, 40):
		lista.add_child(Pecas.pessoa(m, id, jogo, "%d anos, %s" % [Elenco.idade(m, id), Banco.do_pais(m.pessoa(id).pais)], Pecas.estrelas(m.fama(id), 11), 34.0, id in [a, b], func():
			if id == a: est.ja = ""
			elif id == b: est.jb = ""
			elif a == "": est.ja = id
			else: est.jb = id
			refaz()))
	return Ui.coluna([Ui.tit("Marcar um jantar", 24, Ui.destaque.lightened(0.3)), Ui.rot("Escolha duas pessoas livres. O resto não depende de você.", 14, Ui.CINZA, false, true), mesa, bt, rola("livres", lista)], 8)


# ---------------------------------------------------------------- crises

func _crises() -> Control:
	var todas: Array = m.bastidores.crises
	if todas.is_empty(): return vazio("Nenhum escândalo", "Aproveite. A assessoria sugere usar este tempo para reforçar a conduta do estúdio.")
	var sel: Dictionary = {}
	for c in todas: if c.id == est.get("crise", ""): sel = c
	if sel.is_empty(): sel = todas[0]
	est.crise = sel.id
	var lista := Ui.coluna([], 6)
	for c in todas.filter(func(x): return x.aberta): lista.add_child(_linha_crise(c))
	var velhas := todas.filter(func(x): return not x.aberta)
	if velhas.size():
		lista.add_child(Ui.rot("Já passou", 14, Ui.CINZA, true))
		for c in velhas.slice(0, 20): lista.add_child(Ui.clicavel(Ui.coluna([Ui.corta(Ui.rot(c.titulo, 14, Ui.CINZA, true)), Ui.rot(c.fim, 12, Ui.APAGADO)], 1), func(): muda("crise", c.id), c.id == sel.id, 8, Ui.PAINEL))
	return dividir(rola("crises", lista), _crise(sel), 320)


func _crise(c: Dictionary) -> Control:
	var tx := Ui.coluna([Ui.tit(c.titulo, 46), Ui.rot(c.texto, 18, Ui.TINTA, false, true)], 4)
	var saber := "Ninguém no estúdio sabe ao certo o que aconteceu." if not c.sabe else Bastidores.veredito(c)
	tx.add_child(Pecas.corpo_icone("olho" if c.sabe else "busca", saber, Ui.BOM if c.sabe else Ui.MEDIO, 15))
	Ui.cresce(tx)
	var cab := Ui.linha([], 18)
	for k in ["x", "y"]: if c.ctx.get(k, "") != "" and not m.pessoa(c.ctx[k]).is_empty(): cab.add_child(Ui.clicavel(_rosto(c.ctx[k], 118.0, {"expr": "serio"}), jogo.abrir_pessoa.bind(c.ctx[k]), false, 3))
	if cab.get_child_count() == 0 and _cartaz_livre(c.filme): cab.add_child(Poster.novo(m, m.filmes[c.filme], 108))
	cab.add_child(tx)
	cab.add_child(_termometro(c.calor))
	var acoes := Ui.grade(4, [], 8)
	for a in Banco.bastidores.acoes:
		var d: Dictionary = Banco.bastidores.acoes[a]
		var nao := Bastidores.impede(m, c, a)
		var custo := Bastidores.custo_acao(m, c, a)
		var corpo := Ui.coluna([Ui.linha([Icone.no(d.ic, 20, Ui.destaque.lightened(0.25) if nao == "" else Ui.APAGADO), Ui.rot(d.nome, 15, Ui.TINTA if nao == "" else Ui.APAGADO, true)], 7),
			Ui.rot(d.desc if nao == "" else nao, 13, Ui.CINZA if nao == "" else Ui.APAGADO, false, true)], 4)
		if custo > 0.0 and nao == "": corpo.add_child(Ui.rot(m.dinheiro(custo), 13, Ui.MEDIO, true))
		corpo.custom_minimum_size.y = 92
		var b := Ui.clicavel(corpo, func():
			if Bastidores.impede(m, c, a) != "": return
			jogo.avisar(Bastidores.agir(m, c, a))
			jogo.atualizar(), false, 11, Ui.PAINEL2 if nao == "" else Ui.PAINEL)
		Ui.cresce(b)
		acoes.add_child(b)
	var meio := Ui.linha([], 16)
	var curva: Array = [c.calor] if c.curva.is_empty() else c.curva
	if curva.size() > 1:
		var gr := Grafico.linha([{"nome": "Temperatura", "v": range(curva.size()).map(func(i): return [i, curva[i]])}], {"alt": 190, "min": 0, "max": 100, "fmt_x": func(v): return "sem. %d" % int(v)})
		meio.add_child(Ui.enche(secao("Temperatura por semana", gr)))
	var log_ := Ui.coluna([], 7)
	for i in range(c.log.size() - 1, -1, -1):
		var l: Array = c.log[i]
		var t := Ui.coluna([Ui.rot(m.data_curta(l[0]), 12, Ui.APAGADO), Ui.rot(l[2], 14, Ui.TINTA, false, true)], 0)
		Ui.cresce(t)
		log_.add_child(Ui.linha([Icone.no(Banco.bastidores.acoes.get(l[1], {"ic": "fogo"}).ic, 18, Ui.CINZA), t], 9))
	if c.log.is_empty(): log_.add_child(Ui.rot("O estúdio ainda não respondeu.", 14, Ui.CINZA))
	meio.add_child(Ui.enche(secao("O que já foi feito", log_)))
	return rola("crise", Ui.coluna([Ui.painel(cab, 18), acoes, meio], 14))


func _termometro(v: float) -> Control:
	var t := Control.new()
	t.custom_minimum_size = Vector2(74, 150)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.tooltip_text = "Temperatura do assunto: %d de 100" % int(v)
	t.draw.connect(func():
		var cor := _cor_calor(v)
		t.draw_style_box(Ui.caixa(Color("0e1219"), 9), Rect2(28, 0, 18, 118))
		var h := 108.0 * v / 100.0
		t.draw_style_box(Ui.caixa(cor, 6), Rect2(32, 114 - h, 10, h + 8))
		t.draw_circle(Vector2(37, 128), 19, Color("0e1219"), true, -1, true)
		t.draw_circle(Vector2(37, 128), 15, cor, true, -1, true)
		t.draw_string(Ui.forte, Vector2(17, 133), str(int(v)), HORIZONTAL_ALIGNMENT_CENTER, 40, 15, Ui.ESCURO))
	return t


# ---------------------------------------------------------------- favores e conduta

func _favores() -> Control:
	var P := Pecas
	var todos: Array = m.bastidores.favores
	var g := Ui.fluxo([], 12)
	for s in todos:
		var fig := m.pessoa(s.fig)
		var est_: Array = {"segredo": ["SEGREDO", "8a2d24"], "vazou": ["VAZOU", "c2410c"], "esquecido": ["ESQUECIDO", "6d6350"]}[s.estado]
		var tx := Ui.coluna([Ui.linha([P.maquina_forte(est_[0], 15, Color(est_[1])), Ui.espaco(), P.maquina(m.data_curta(s.s), 13, P.CINZA_PAPEL, false)]), P.maquina_forte(fig.nome, 18, P.TINTA_PAPEL, true), P.maquina("%s, %s" % [fig.desc, fig.empresa], 13, P.CINZA_PAPEL)], 2)
		Ui.cresce(tx)
		var filme: String = m.filmes[s.filme].titulo
		var corpo := Ui.coluna([Ui.linha([_rosto(s.fig, 74.0, {"roupa": fig.roupa}), tx], 12), P.maquina(("Denúncia engavetada em %s." % filme) if s.tipo == "abafado" else "%s.\nFilme: %s" % [String(s.txt).left(1).to_upper() + String(s.txt).substr(1), filme], 15)], 8)
		if s.estado == "segredo": corpo.add_child(P.leitura("Chance de vazar", clampf(s.risco * 60.0, 4, 100), 0.0, 140.0))
		var fo := P.folha(corpo, 16, Color("efe3c8"))
		fo.custom_minimum_size.x = 380
		g.add_child(fo)
	var cofre: Control = rola("favores", g) if todos.size() else vazio("O cofre está vazio", "Nenhum favor aceito por fora. Quando alguém oferecer algo em troca de um papel, o que você aceitar fica guardado aqui, até vazar.")
	var cond := Ui.coluna([], 8)
	for k in Banco.bastidores.conduta: cond.add_child(_conduta(k))
	return Ui.linha([Ui.enche(secao("O cofre", cofre)), Ui.larg(secao("Conduta do estúdio", rola("conduta", cond), Ui.rot("%s por semana" % m.dinheiro(Bastidores.folha(m)), 14, Ui.CINZA)), 430)], 20)


func _conduta(k: String) -> Control:
	var d: Dictionary = Banco.bastidores.conduta[k]
	var n := Bastidores.conduta(m, k)
	var botoes := Ui.linha([], 4)
	for i in 4:
		var b := Ui.bot(["Nenhum", "Básico", "Bom", "Exemplar"][i], func():
			m.bastidores.conduta[k] = i
			jogo.atualizar())
		b.add_theme_font_size_override("font_size", 14)
		b.tooltip_text = "sem custo" if i == 0 else "%s por semana" % m.dinheiro(Bastidores.custo_conduta(m, k, i))
		if i == n: Ui.marca(b, true)
		Ui.cresce(b)
		botoes.add_child(b)
	return Ui.painel(Ui.coluna([Ui.rot(d.nome, 16, Ui.TINTA, true), Ui.rot(d.desc, 14, Ui.CINZA, false, true), botoes], 5), 12)


# ---------------------------------------------------------------- cinema para maiores

func _adulto() -> Control:
	var fs := m.meus().filter(func(f): return f.fase == "desenvolvimento" or f.has("adulto"))
	fs.reverse()
	if fs.is_empty(): return vazio("Nenhum filme em jogo", "O tom ousado se escolhe antes do sinal verde. Compre um roteiro e volte aqui.", Ui.bot("Ver os roteiros", func(): jogo.ir("roteiros"), true))
	var f: Dictionary = fs[0]
	for x in fs: if x.id == est.get("filme", jogo.filme_sel): f = x
	var lista := Ui.coluna([], 5)
	for x in fs:
		var t := Censura.tom(x)
		lista.add_child(_obra(x, t.nome if t else ("Em preparação" if x.fase == "desenvolvimento" else "Passou pela censura"), x.id == f.id))
	return dividir(rola("filmes18", lista), rola("tons", _tons(f) if f.fase == "desenvolvimento" else _exame(f)), 270)


func _obra(x: Dictionary, sub: String, marcado: bool) -> Control:
	var t := Ui.coluna([Ui.corta(Ui.rot(x.titulo, 15, Ui.TINTA, true)), Ui.corta(Ui.rot(sub, 13, Ui.CINZA))], 0)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.cresce(t)
	return Ui.clicavel(Ui.linha([Poster.novo(m, x, 40), t], 10), func(): muda("filme", x.id), marcado, 5)


func _tons(f: Dictionary) -> Control:
	var atual := Censura.tom(f)
	var ous: int = f.adulto.ousadia if f.has("adulto") else 1
	var g := Ui.grade(3, [], 10)
	for t in Banco.bastidores.tons:
		var nao := Censura.impede(m, f, t)
		var moda: float = Banco.entre(t.moda, m.ano_f())
		var c := Ui.coluna([Ui.linha([Ui.rot(t.nome, 17, Ui.TINTA if nao == "" else Ui.APAGADO, true), Ui.espaco(), Ui.etiqueta("em alta", ROSA, Color.WHITE, 12) if moda > 1.18 and nao == "" else Ui.espaco()]),
			Ui.rot(t.desc, 14, Ui.CINZA if nao == "" else Ui.APAGADO, false, true)], 4)
		if nao: c.add_child(Ui.rot(nao, 13, Color("e0a79f"), true, true))
		else: c.add_child(Ui.linha([Ui.larg(Ui.rot("Moda em %d" % m.ano(), 13, Ui.CINZA), 100), Ui.barra(clampf((moda - 0.5) * 90.0, 3, 100), ROSA, 6)], 8))
		c.custom_minimum_size.y = 112
		var b := Ui.clicavel(c, func():
			var r := Censura.definir(m, f, t.id, int(t.nivel))
			if r: jogo.avisar(r)
			jogo.atualizar(), not atual.is_empty() and atual.id == t.id, 12, Ui.PAINEL2 if nao == "" else Ui.PAINEL)
		Ui.cresce(b)
		g.add_child(b)
	var cab := Ui.linha([Ui.tit(f.titulo, 40), Ui.espaco()], 12)
	if atual: cab.add_child(Ui.bot("Voltar ao tom normal", func(): Censura.definir(m, f, "", 0); jogo.atualizar()))
	var c := Ui.coluna([cab, Ui.rot("O tom muda a classificação, a moda que o filme pega e a conversa com a censura. Nada é mostrado: o que é forte fica fora do quadro. Filme sensual só leva elenco e direção inventados, maiores de 21.", 15, Ui.CINZA, false, true), g], 10)
	if atual:
		var ops := Ui.linha([], 10)
		for i in [1, 2, 3]:
			var b := Ui.clicavel(Ui.coluna([Ui.rot(Censura.OUSADIA[i], 16, Ui.TINTA, true), Ui.rot(Censura.OUSADIA_DESC[i], 13, Ui.CINZA, false, true)], 2), func():
				var r := Censura.definir(m, f, atual.id, i)
				if r: jogo.avisar(r)
				jogo.atualizar(), ous == i, 11, Ui.PAINEL2)
			Ui.cresce(b)
			ops.add_child(b)
		c.add_child(secao("Até onde vai", ops))
		c.add_child(secao("Como cada país deve reagir em %d" % m.ano(), _paises(f)))
		if Censura.sensual(f): c.add_child(Ui.bot("Escalar o elenco inventado", func(): jogo.abrir_filme(f.id), true))
	return c


func _paises(f: Dictionary) -> Control:
	var g := Ui.grade(4, [], 8)
	var isos: Array = [m.estudio.pais]
	for i in ["US", "BR", "FR", "GB", "IT", "JP", "KR", "IN", "ES", "MX", "AR", "DE", "CN", "SE", "PT", "RU"]: if i not in isos: isos.append(i)
	for iso in isos.slice(0, 16):
		var o := Censura.orgao(iso, m.ano())
		var v := Censura.porta(m, f, iso)
		if iso == m.estudio.pais:
			var l := Censura.leitura(m, f)
			v = 1.0 if l.min <= 0 else (0.1 if l.proibe else 0.5)
		var s: Array = ["ok", "Passa inteiro", Ui.BOM] if v > 0.92 else (["tesoura", "Pede cortes", Ui.MEDIO] if v > 0.3 else ["cadeado", "Proíbe", Ui.RUIM])
		var t := Ui.coluna([Ui.linha([Bandeira.no(iso, 13), Ui.corta(Ui.rot(Banco.pais(iso), 15, Ui.TINTA, true))], 7), Ui.corta(Ui.rot(o.nome, 12, Ui.APAGADO)), Pecas.corpo_icone(s[0], s[1], s[2], 14)], 2)
		var p := Ui.painel(t, 10, Ui.PAINEL2 if iso == m.estudio.pais else Ui.PAINEL)
		p.tooltip_text = o.nome
		Ui.cresce(p)
		g.add_child(p)
	return g


func _exame(f: Dictionary) -> Control:
	var t := Censura.tom(f)
	var a: Dictionary = f.adulto
	var o := Censura.orgao(m.estudio.pais, m.ano0 + maxi(0, f.lancado if f.lancado >= 0 else m.semana) / 52)
	var sit: Array = {"": ["Ainda não passou pela censura", Ui.CINZA], "livre": ["LIBERADO", Color("2f6b3c")], "exigiu": ["EM EXAME", Color("8a6a14")], "cortado": ["LIBERADO COM CORTES", Color("8a6a14")], "sugerido": ["LIBERADO", Color("2f6b3c")], "integral": ["SEM CORTES, EXIBIÇÃO RESTRITA", Color("a03325")], "proibido": ["PROIBIDO", Color("a03325")]}[a.exame]
	var P := Pecas
	var cert := Ui.coluna([P.maquina(String(o.nome).to_upper(), 16, P.CINZA_PAPEL, false), P.maquina("CERTIFICADO DE EXAME", 13, P.CINZA_PAPEL, false), Ui.espaco(6), P.maquina_forte(f.titulo, 34, P.TINTA_PAPEL, true),
		P.maquina("Gênero: %s\nTom: %s\nMetragem aprovada: %d minutos\nPúblico: %s" % [Banco.genero(f.genero), t.get("nome", "Sem tom especial"), int(f.corte.get("dur", f.dur)), "livre" if f.publico == "livre" else "maiores de %s anos" % f.publico], 17), Ui.espaco(8)], 4)
	var cx := PanelContainer.new()
	var sb := Ui.caixa(Color.TRANSPARENT, 4, 12, sit[1])
	sb.set_border_width_all(3)
	cx.add_theme_stylebox_override("panel", sb)
	cx.add_child(P.maquina_forte(sit[0], 26, sit[1]))
	cx.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cert.add_child(cx)
	if a.min > 0: cert.add_child(P.maquina("Cortes: %d minutos." % int(a.min), 16))
	var folha := P.folha(cert, 30, Color("f1e8d2"))
	folha.custom_minimum_size.x = 560
	var lado := Ui.coluna([Poster.novo(m, f, 220)], 10)
	var nao := Censura.pode_diretor(m, f)
	if a.versao == "cortada":
		var b := Ui.bot("Relançar a versão do diretor", func(): jogo.avisar(Censura.versao_do_diretor(m, f)); jogo.atualizar(), true)
		b.disabled = nao != ""
		lado.add_child(b)
		if nao: lado.add_child(Ui.rot(nao, 13, Ui.CINZA))
	lado.add_child(Ui.bot("Abrir o filme", jogo.abrir_filme.bind(f.id)))
	return Ui.coluna([Ui.linha([folha, lado], 26)], 10)
