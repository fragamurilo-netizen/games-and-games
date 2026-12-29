class_name FichaPessoa
extends RefCounted
## Ficha de quem trabalha com cinema: retrato, medidas, carreira, números, prêmios e parceiros; à direita, a mesa de negócio.

const ABAS := [["retrato", "Perfil"], ["filmes", "Filmografia"], ["numeros", "Números"], ["premios", "Prêmios e parceiros"]]


static func topo(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var fav := m.favoritos.has(id)
	var b := Ui.bot_ic("estrela", func():
		if fav: m.favoritos.erase(id)
		else: m.favoritos.append(id)
		m.salvar()
		t.jogo.atualizar(), "Tirar da minha lista" if fav else "Guardar na minha lista", 18)
	Ui.marca(b, fav)
	return Ui.linha([t.abas("ficha", ABAS, "retrato"), b], 8)


static func monta(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var p := m.pessoa(id)
	var meio: Control
	match t.est.get("ficha", "retrato"):
		"filmes": meio = _filmografia(t, id)
		"numeros": meio = _numeros(t, id)
		"premios": meio = _premios(t, id)
		_: meio = _perfil(t, id)
	var f: Dictionary = m.filmes.get(t.jogo.escalando.get("filme", ""), {})
	var dir := Negociacao.monta(t, id, f, t.jogo.escalando.cargo) if f and id != Fundador.ID else _lado(t, id)
	dir.custom_minimum_size.x = 372
	dir.size_flags_horizontal = Control.SIZE_FILL
	return Ui.linha([_coluna(t, id, p), Ui.enche(Ui.coluna([_cabeca(t, id, p), Ui.enche(meio)], 10)), dir], 22)


## Foto grande, régua de altura e os fatos.
static func _coluna(t: Tela, id: String, p: Dictionary) -> Control:
	var m: Mundo = t.m
	var q := Banco.foto_de(id)
	var foto := Retrato.novo(m, id, 270, 304 if q else 340, {"perfil": true})
	var fora := Ui.coluna([foto], 10)
	if foto.foto:
		var credito := LinkButton.new()
		credito.text = "Foto · " + String(q[3]).left(19) + " · " + q[4]
		credito.tooltip_text = foto.tooltip_text
		credito.add_theme_font_size_override("font_size", 13)
		credito.pressed.connect(func(): OS.shell_open(q[5]))
		fora.add_child(credito)
	var ids := [id]
	var f: Dictionary = m.filmes.get(t.jogo.escalando.get("filme", ""), {})
	if f:
		for pp in f.papeis: if pp.ator != "" and pp.ator != id and ids.size() < 3: ids.append(pp.ator)
	else:
		for x in Elenco.parceiros(m, id).slice(0, 1): ids.append(Banco.id_de(x[0]))
	var rg := Regua.nova(m, ids, 214)
	rg.tooltip_text = "Altura e peso em escala%s" % (", ao lado do elenco do filme" if f and ids.size() > 1 else (", ao lado de parceiros de tela" if ids.size() > 1 else ""))
	fora.add_child(Ui.enche(rg))
	var c := Ui.larg(fora, 270)
	c.size_flags_horizontal = Control.SIZE_FILL
	return c


static func _cabeca(t: Tela, id: String, p: Dictionary) -> Control:
	var m: Mundo = t.m
	var ofs := []
	if id == Fundador.ID: ofs.append("produção")
	for k in Banco.PAPEIS: if int(p.bits) & int(Banco.PAPEIS[k]): ofs.append(Banco.NOME_PAPEL[k])
	var med := "%s%d,%02d m, %s%d kg" % ["cerca de " if p.altura_est else "", int(p.altura) / 100, int(p.altura) % 100, "~" if p.peso_est else "", int(p.peso)]
	var l := Ui.linha([Bandeira.no(p.pais, 18), Ui.rot("%s, %d anos, %s" % [Banco.pais(p.pais), Elenco.idade(m, id), med], 16, Ui.CINZA)], 8)
	var nome := Ui.tit(p.nome, 58 if String(p.nome).length() < 22 else 44)
	var ofic := Ui.linha([Pecas.estrelas(m.fama(id), 18), Ui.rot(", ".join(ofs).capitalize(), 15, Ui.TINTA)], 12)
	return Ui.coluna([Ui.linha([Ui.cresce(nome)]), l, ofic], 2)


static func _perfil(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var p := m.pessoa(id)
	var c := Ui.coluna([], 16)
	c.add_child(Ui.rot(Elenco.biografia(m, id), 16, Ui.TINTA, false, true))
	var ator: bool = int(p.bits) & 1
	var ks: Array = Banco.ATRIB_ATOR if ator else Banco.ATRIB_TEC
	var vis := Elenco.talento_visto(m, id)
	var at := Ui.coluna([], 7)
	for k in ks: at.add_child(Ui.medidor(Banco.NOME_ATRIB[k], Elenco.atrib_visto(m, id, k), 112))
	at.add_child(Ui.linha([Ui.larg(Ui.rot("Talento", 16, Ui.TINTA, true), 112), Ui.rot("%d" % int(vis.v) if vis.margem < 1 else "entre %d e %d" % [vis.v - vis.margem, minf(99, vis.v + vis.margem)], 16, Ui.cor_nota(vis.v), true)]))
	var gs := []
	var ord: Array = Banco.GEN.duplicate()
	ord.sort_custom(func(a, b): return p.generos[a] > p.generos[b])
	for g in ord.slice(0, 7): gs.append([Banco.genero(g), p.generos[g], Pecas.cor_genero(g)])
	c.add_child(Ui.linha([Ui.cresce(Tela.secao("Atributos", at)), Ui.cresce(Tela.secao("Onde rende mais", Grafico.barras(gs, {"max": 100.0, "nome": 104, "num": 28, "fmt": func(v): return str(int(v))})))], 28))
	var cv := _curva(m, id)
	if cv.size() > 2: c.add_child(Tela.secao("Fama ao longo da carreira", Grafico.linha([{"nome": p.nome, "v": cv, "cor": Grafico.SERIE[3]}], {"alt": 150, "min": 0.0, "max": 100.0, "area": true, "fmt": func(v): return str(int(v)), "fmt_x": func(x): return str(int(x))})))
	var ls := Ui.fluxo([], 6)
	for l in p.linguas: ls.add_child(Ui.etiqueta(Banco.lingua(l).capitalize()))
	c.add_child(Tela.secao("Línguas", ls))
	var fam := Ui.fluxo([], 14)
	var casa := []
	for iso in Banco.fatias(m.ano()).keys(): casa.append([iso, m.fama_em(id, iso)])
	casa.sort_custom(func(a, b): return a[1] > b[1])
	for x in casa.slice(0, 8): fam.add_child(Ui.linha([Bandeira.no(x[0], 13), Ui.rot("%s %d" % [Banco.pais(x[0]), int(x[1])], 14, Ui.TINTA)], 5))
	c.add_child(Tela.secao("Onde é mais conhecido" if p.sexo == "M" else ("Onde é mais conhecida" if p.sexo == "F" else "Onde a fama é maior"), fam))
	return Tela.rola("perfil", c)


static func _curva(m: Mundo, id: String) -> Array:
	var v := []
	var i := Banco.linha(id)
	if i < 0: return v
	for a in range(maxi(int(Banco.G[i][15]), Banco.g_nasc[i] + 5), m.ano() + 1):
		var x := float(Banco.fama_real(i, a))
		if a == m.ano(): x = m.fama(id)
		v.append([a, x])
	return v


static func _papel_txt(bits: int) -> String:
	var v := []
	for k in Banco.PAPEIS: if bits & int(Banco.PAPEIS[k]): v.append(Banco.NOME_PAPEL[k])
	return ", ".join(v)


static func _filmografia(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var todos := Elenco.carreira(m, id)
	var ordem: String = t.est.get("ordem_c", "ano")
	match ordem:
		"nota": todos.sort_custom(func(a, b): return a.nota > b.nota)
		"bil": todos.sort_custom(func(a, b): return Banco.corrige(a.bil, a.ano) > Banco.corrige(b.bil, b.ano))
	var g := Ui.fluxo([], 10)
	g.add_theme_constant_override("v_separation", 12)
	for x in todos.slice(0, int(t.est.get("n_c", 36))):
		var o := m.obra(x.id)
		if o.is_empty(): continue
		var c := Ui.coluna([Poster.novo(m, o, 104), Ui.corta(Ui.rot(x.titulo, 13, Ui.AMARELO if not x.real else Ui.TINTA, true))], 2)
		var nota := Ui.linha([Ui.rot(str(x.ano), 13, Ui.CINZA), Ui.espaco()], 4)
		if x.nota > 0: nota.add_child(Ui.rot(str(x.nota), 13, Ui.cor_nota(x.nota), true))
		c.add_child(nota)
		var papeis := _papel_txt(x.bits)
		if x.get("producao", false):
			c.add_child(Ui.rot("produção", 13, EditorFundador.AGUA, true))
		if papeis: c.add_child(Ui.rot(papeis, 13, Ui.CINZA, false, true))
		Ui.larg(c, 104)
		c.tooltip_text = "%s (%d)\n%s" % [x.titulo, x.ano, "Bilheteria %s%s" % ["estimada " if x.est else "", m.dinheiro(x.bil)] if x.bil > 0.0 else "Sem bilheteria registrada"]
		g.add_child(Ui.clicavel(c, t.jogo.abrir_obra.bind(x.id), false, 4))
	var tudo := Ui.coluna([g], 14)
	if todos.size() > int(t.est.get("n_c", 36)): tudo.add_child(Ui.bot("Mostrar mais", func(): t.muda("n_c", int(t.est.get("n_c", 36)) + 36)))
	var i := Banco.linha(id)
	if i >= 0:
		var ss := Banco.series_da(i).filter(func(x): return int(Banco.S[x[0]][3]) <= m.ano())
		if ss:
			var gs := Ui.fluxo([], 10)
			for x in ss.slice(0, 24):
				var S: Array = Banco.S[x[0]]
				gs.add_child(Ui.clicavel(Ui.linha([Icone.no("tv", 18, Ui.CINZA), Ui.rot("%s (%d)" % [S[1], S[3]], 14)], 6), t.jogo.abrir_obra.bind("S%d" % int(S[0])), false, 6, Ui.PAINEL))
			tudo.add_child(Tela.secao("Séries", gs))
	if todos.is_empty(): return Tela.vazio("Nenhum filme ainda", "A carreira começa no seu próximo projeto.")
	return Ui.coluna([Ui.linha([Ui.rot("%d %s" % [todos.size(), "obra" if todos.size() == 1 else "obras"], 15, Ui.CINZA), Ui.espaco(), t.abas("ordem_c", [["ano", "Mais recentes"], ["nota", "Melhor nota"], ["bil", "Maior bilheteria"]], "ano")]), Tela.rola("carreira", tudo)], 8)


static func _numeros(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var v := Elenco.carreira(m, id)
	if v.is_empty(): return Tela.vazio("Sem números ainda", "Faltam filmes lançados.")
	var notas := v.filter(func(x): return x.nota > 0)
	var com := v.filter(func(x): return x.bil > 0.0)
	var soma := 0.0
	for x in com: soma += Banco.corrige(x.bil, x.ano)
	var med := 0.0
	for x in notas: med += x.nota
	med /= maxf(1, notas.size())
	var topo_ := Ui.linha([Pecas.numero(str(v.size()), "filmes"), Pecas.numero(m.dinheiro(soma * m.indice()), "bilheteria somada, em dinheiro de hoje"), Pecas.numero(str(int(med)) if notas else "-", "nota média", Ui.cor_nota(med)), Pecas.numero(str(notas.filter(func(x): return x.nota >= 75).size()), "elogiados pela crítica")], 34)
	var pts := []
	for x in notas: pts.append([x.ano, x.nota, x.titulo, x.id])
	var c := Ui.coluna([topo_], 18)
	c.add_child(Tela.secao("Nota de cada filme", Grafico.pontos([{"nome": "Filmes", "v": pts, "cor": Grafico.SERIE[0]}], {"nome_x": "Ano", "nome_y": "Nota da crítica", "fmt": func(y): return str(int(y)), "fmt_x": func(x): return str(int(x)), "acao": func(d): t.jogo.abrir_obra(d)})))
	com.sort_custom(func(a, b): return Banco.corrige(a.bil, a.ano) > Banco.corrige(b.bil, b.ano))
	var ba := []
	for x in com.slice(0, 10): ba.append(["%s (%d)" % [x.titulo, x.ano], Banco.corrige(x.bil, x.ano) * m.indice(), Grafico.SERIE[2], t.jogo.abrir_obra.bind(x.id)])
	if ba: c.add_child(Tela.secao("Maiores bilheterias, em dinheiro de hoje", Grafico.barras(ba, {"nome": 230, "num": 92, "fmt": func(y): return m.dinheiro(y)})))
	var i := Banco.linha(id)
	if i >= 0:
		var gen := {}
		for o in Banco.filmes_da(i):
			if int(Banco.F[o[0]][3]) > m.ano(): continue
			var g: String = m.obra("Q%d" % int(Banco.F[o[0]][0])).genero
			gen[g] = gen.get(g, 0) + 1
		var ks: Array = gen.keys()
		ks.sort_custom(func(a, b): return gen[a] > gen[b])
		c.add_child(Tela.secao("Filmes por gênero", Grafico.barras(ks.map(func(k): return [Banco.genero(k), gen[k], Pecas.cor_genero(k)]), {"nome": 120, "num": 30, "fmt": func(y): return str(int(y))})))
	return Tela.rola("numeros", c)


static func _premios(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var c := Ui.coluna([], 18)
	var pr := Elenco.premios_ate(m, id)
	var l := Ui.coluna([], 5)
	for x in pr.slice(0, 40): l.add_child(Pecas.corpo_icone("trofeu", "%s%s%s" % [x[0], " (%d)" % x[1] if x[1] > 0 else "", ", por " + x[2] if x[2] != "" else ""], Ui.AMARELO, 15))
	if pr.is_empty(): l.add_child(Ui.rot("Nenhum prêmio registrado até aqui.", 15, Ui.CINZA))
	c.add_child(Tela.secao("Prêmios (%d)" % pr.size(), l))
	var par := Elenco.parceiros(m, id)
	if par:
		var g := Ui.grade(3, [], 8)
		for x in par: g.add_child(Ui.cresce(Pecas.pessoa(m, Banco.id_de(x[0]), t.jogo, "%d %s" % [x[1], "filme" if x[1] == 1 else "filmes"], null, 48)))
		c.add_child(Tela.secao("Quem mais trabalhou junto", g))
	return Tela.rola("premios", c)


## Sem negociação aberta: o que esperar, agenda e convite para um filme da casa.
static func _lado(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var c := Ui.coluna([], 14)
	var p := m.pessoa(id)
	c.add_child(Ui.linha([Pecas.numero(m.dinheiro(Elenco.preco(m, id)), "cachê de protagonista" if int(p.bits) & 1 else "cachê de referência", Ui.TINTA, 44)], 20))
	if id == Fundador.ID:
		var carreira := preload("res://scripts/ui/tela_fundador.gd")
		c.add_child(Ui.bot("Produzir e atuar", carreira.dupla.bind(t.jogo), true))
		c.add_child(Ui.bot("Meus filmes", func(): t.jogo.estado("fundador").aba = "agenda"; t.jogo.ir("fundador")))
		c.add_child(Tela.secao("Agenda", agenda(m, id)))
		return Tela.rola("lado", c)
	var gt := Ui.coluna([], 3)
	for g in Elenco.gostos(m, id): gt.add_child(Pecas.corpo_icone("ok", Elenco.TXT_GOSTO[g], Ui.destaque, 14))
	var rel: float = m.vivo(id).rel
	gt.add_child(Pecas.corpo_icone("aperto", "Relação com o estúdio: %s" % ("ótima" if rel > 25 else ("boa" if rel > 8 else ("nova" if rel > -8 else "abalada"))), Ui.BOM if rel > 8 else (Ui.RUIM if rel < -8 else Ui.CINZA), 14))
	c.add_child(Tela.secao("Na hora de negociar", gt))
	c.add_child(Tela.secao("Agenda", agenda(m, id)))
	var l := Ui.coluna([], 5)
	for f in m.meus("desenvolvimento"):
		for cg in Producao.cargos(f):
			if Producao.quem(f, cg) != "" or not Elenco.serve(m, id, cg, f.papeis[cg.substr(1).to_int()] if cg.begins_with("p") else {}): continue
			var ir := func():
				t.jogo.escalando = {"filme": f.id, "cargo": cg}
				t.jogo.atualizar()
			l.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, f, 34), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(Producao.nome_cargo(f, cg), 15, Ui.TINTA, true)), Ui.corta(Ui.rot(f.titulo, 13, Ui.CINZA))], 0)), Ui.selo(Elenco.encaixe_visto(m, id, f, cg), 32)], 10), ir, false, 6, Ui.PAINEL))
			if l.get_child_count() >= 8: break
	if l.get_child_count(): c.add_child(Tela.secao("Convidar para", l))
	else: l.free()
	return Tela.rola("lado", c)


static func agenda(m: Mundo, id: String) -> Control:
	var ag := Elenco.agenda(m, id)
	if ag.is_empty(): return Pecas.corpo_icone("ok", "Agenda livre", Ui.BOM, 15)
	var l := Ui.coluna([], 5)
	for a in ag.slice(0, 6):
		l.add_child(Ui.linha([Ui.larg(Ui.rot("%s a %s" % [m.data_curta(a.de).left(-5), m.data_curta(a.ate)], 13, Ui.CINZA), 138), Ui.corta(Ui.rot(a.txt, 14, Ui.AMARELO if m.filmes.has(a.filme) else Ui.TINTA))], 8))
	return l
