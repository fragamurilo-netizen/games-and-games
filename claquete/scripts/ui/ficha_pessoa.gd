class_name FichaPessoa
extends RefCounted
## Ficha de quem trabalha com cinema: retrato, medidas, carreira, números, prêmios e parceiros; à direita, a mesa de negócio.

const ABAS := [["retrato", "Perfil"], ["filmes", "Filmografia"], ["numeros", "Números"], ["premios", "Prêmios"], ["trajeto", "Carreira"]]


static func topo(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var fav := m.favoritos.has(id)
	var b := Ui.bot_ic("estrela", func():
		if fav: m.favoritos.erase(id)
		else: m.favoritos.append(id)
		m.salvar()
		t.jogo.atualizar(), "Tirar da minha lista" if fav else "Guardar na minha lista", 18)
	Ui.marca(b, fav)
	var abas := ABAS.duplicate()
	if Trajetoria.pode_conversar(m, id):
		abas.append(["conversa", "Conversar"])
		abas.append(["ensaio", "Prova de câmera"])
	if m.novatos.has(id) and Estrelato.pode_promover(m, id): abas.append(["plano", "Plano de fama"])
	if m.ano() >= 1992: abas.append(["roupa", "Provador"])
	return Ui.linha([t.abas("ficha", abas, "retrato"), b], 8)


static func monta(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var p := m.pessoa(id)
	if t.est.get("ficha", "") == "roupa" and m.ano() >= 1992: return Provador.monta(t, id)
	var meio: Control
	match t.est.get("ficha", "retrato"):
		"conversa": meio = Camarim.conversa(t, id) if Trajetoria.pode_conversar(m, id) else Camarim.linha(t, id)
		"ensaio": meio = Camarim.prova(t, id) if Trajetoria.pode_conversar(m, id) else Camarim.linha(t, id)
		"trajeto": meio = Camarim.linha(t, id)
		"filmes": meio = _filmografia(t, id)
		"numeros": meio = _numeros(t, id)
		"premios": meio = _premios(t, id)
		"plano": meio = Tela.rola("plano", preload("res://scripts/ui/tela_estrelato.gd").painel(t, id)) if Estrelato.pode_promover(m, id) else _perfil(t, id)
		_: meio = _perfil(t, id)
	var f: Dictionary = m.filmes.get(t.jogo.escalando.get("filme", ""), {})
	var dir := Negociacao.monta(t, id, f, t.jogo.escalando.cargo) if f and id != Fundador.ID and Elenco.ativo(m, id) else _lado(t, id)
	if Ui.cel:
		var c := Ui.coluna([_alto_cel(t, id, p)], 16)
		var negocia: bool = not f.is_empty() and id != Fundador.ID and Elenco.ativo(m, id)
		if negocia: c.add_child(dir)
		c.add_child(meio)
		if t.est.get("ficha", "retrato") == "retrato":
			if not negocia: c.add_child(dir)
			var col := _coluna(t, id, p)
			var foto := col.get_child(0)
			col.remove_child(foto)
			foto.queue_free()
			c.add_child(col)
		elif not negocia: dir.queue_free()
		return c
	dir.custom_minimum_size.x = 372
	dir.size_flags_horizontal = Control.SIZE_FILL
	return Ui.linha([_coluna(t, id, p), Ui.enche(Ui.coluna([_cabeca(t, id, p), Ui.enche(meio)], 10)), dir], 22)


## Celular: o retrato toma a largura toda, com o nome sobre ele, e encolhe nas outras abas.
static func _alto_cel(t: Tela, id: String, p: Dictionary) -> Control:
	var m: Mundo = t.m
	var inteiro: bool = t.est.get("ficha", "retrato") == "retrato"
	var cab := _cabeca(t, id, p)
	if not inteiro: return Ui.linha([Retrato.novo(m, id, 84, 98, {"conversa": t.est.get("ficha", "") == "conversa" and Trajetoria.pode_conversar(m, id)}), Ui.cresce(cab)], 12)
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 372)
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := Retrato.novo(m, id, 384, 372)
	r.custom_minimum_size = Vector2.ZERO
	c.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veu := TextureRect.new()
	veu.texture = Pecas._veu()
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(veu)
	for l in cab.find_children("*", "Label", true, false): Ui.fixa(l, Color("f4efe6"))
	c.add_child(cab)
	cab.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	cab.offset_left = 14; cab.offset_right = -14; cab.offset_bottom = -10
	cab.grow_vertical = Control.GROW_DIRECTION_BEGIN
	Cel.cabe.call_deferred(cab, 356.0)
	return c


## Retrato grande, régua de altura e os fatos.
static func _coluna(t: Tela, id: String, p: Dictionary) -> Control:
	var m: Mundo = t.m
	var foto := Retrato.novo(m, id, 270, 310, {"conversa": t.est.get("ficha", "") == "conversa" and Trajetoria.pode_conversar(m, id)})
	var fora := Ui.coluna([foto], 10)
	var ids := [id]
	var f: Dictionary = m.filmes.get(t.jogo.escalando.get("filme", ""), {})
	if f:
		for pp in f.papeis: if pp.ator != "" and pp.ator != id and ids.size() < 3: ids.append(pp.ator)
	else:
		for x in Elenco.parceiros(m, id).slice(0, 1): ids.append(Banco.id_de(x[0]))
	var rg := Regua.nova(m, ids, 214)
	rg.tooltip_text = "Altura e peso em escala%s" % (", ao lado do elenco do filme" if f and ids.size() > 1 else (", ao lado de parceiros de tela" if ids.size() > 1 else ""))
	fora.add_child(Ui.enche(rg))
	if m.ano() >= 1992 and not Mirins.menor(m, id):
		fora.add_child(Ui.bot("Ver corpo inteiro e vestir", func(): t.muda("ficha","roupa")))
	var c := Ui.larg(fora, 270)
	c.size_flags_horizontal = Control.SIZE_FILL
	return c


static func _cabeca(t: Tela, id: String, p: Dictionary) -> Control:
	var m: Mundo = t.m
	var ofs := []
	if id == Fundador.ID: ofs.append("produção")
	for k in Banco.PAPEIS: if int(p.bits) & int(Banco.PAPEIS[k]): ofs.append(Banco.NOME_PAPEL[k])
	var fisico:=Constituicao.medidas(p,m.ano())
	var med := "%s%d,%02d m, %s%d kg" % ["cerca de " if p.altura_est else "", int(fisico.x) / 100, int(fisico.x) % 100, "~" if p.peso_est else "", int(fisico.y)]
	var l := Ui.linha([Bandeira.no(p.pais, 18), Ui.rot("%s, %d anos, %s" % [Banco.pais(p.pais), Elenco.idade(m, id), med], 14 if Ui.cel else 16, Ui.CINZA)], 8)
	if Trajetoria.morte(m, id):
		l.get_child(1).text = "%s    ·    %d a %d    ·    Em memória" % [Banco.pais(p.pais), p.nasc, p.morte]
	var nome := Ui.tit(p.nome, (46 if String(p.nome).length() < 20 else 36) if Ui.cel else (58 if String(p.nome).length() < 22 else 44))
	var ofic := Ui.linha([Pecas.estrelas(m.fama(id), 18), Ui.rot(Estrelato.nome_degrau(m, id), 15, Ui.TINTA, true), Ui.rot(", ".join(ofs).capitalize(), 15, Ui.TINTA)], 12)
	return Ui.coluna([Ui.linha([Ui.cresce(nome)]), l, ofic], 2)


static func _perfil(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var p := m.pessoa(id)
	var c := Ui.coluna([], 16)
	c.add_child(Camarim.indicadores(m, id))
	c.add_child(Ui.rot(Elenco.biografia(m, id), 16, Ui.TINTA, false, true))
	if Mirins.menor(m, id): c.add_child(Pecas.corpo_icone("relogio", "%s A família assina filme por filme." % Mirins.regra({"idade_max": Elenco.idade(m, id)}), Ui.TINTA, 15))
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
	if i < 0:
		v = m.pessoa(id).get("curva", []).duplicate()
		if v: v.append([m.ano() + 1 if v[-1][0] == m.ano() else m.ano(), m.fama(id)])
		return v
	for a in range(maxi(int(Banco.G[i][15]), Banco.g_nasc[i] + 5), (Trajetoria.morte(m, id) if Trajetoria.morte(m, id) else m.ano()) + 1):
		var x := float(Banco.fama_real(i, a))
		if a == m.ano(): x = m.fama(id)
		v.append([a, x])
	return v


static func _papel_txt(bits: int) -> String:
	var v := []
	for k in Banco.PAPEIS: if bits & int(Banco.PAPEIS[k]): v.append(Banco.NOME_PAPEL[k])
	return ", ".join(v)


static func _creditos(m: Mundo, id: String) -> Array:
	var todos := Elenco.carreira(m, id)
	var i := Banco.linha(id)
	if i >= 0:
		for x in Banco.series_da(i):
			var s: Array = Banco.S[x[0]]
			if int(s[3]) > m.ano(): continue
			var ob := Series.real(m, x[0])
			todos.append({"id": ob.id, "titulo": s[1], "ano": int(s[3]), "nota": int(ob.critica), "bits": int(x[1]) if x.size() > 1 else 1, "serie": true, "real": true, "bil": 0, "est": false})
	return todos


static func _filmografia(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var todos := _creditos(m, id)
	var qtd := todos.size()
	var tipo: String = t.est.get("meio", "tudo")
	if tipo != "tudo": todos = todos.filter(func(x): return x.get("serie", false) == (tipo == "tv"))
	todos.sort_custom(func(a, b): return a.ano > b.ano)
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
		var tom := Tomate.de(m, o)
		if tom and tom.pct >= 0: nota.add_child(Tomatometro.icone(tom.estado, 16)); nota.add_child(Ui.rot("%d%%" % tom.pct, 13, Ui.TINTA, true))
		elif x.nota > 0: nota.add_child(Ui.rot(str(x.nota), 13, Ui.cor_nota(x.nota), true))
		c.add_child(nota)
		if x.get("serie", false): c.add_child(Ui.rot("Série", 13, Ui.destaque, true))
		var papeis := _papel_txt(x.bits)
		var nomes := []
		if o.get("anterior", false): nomes.append(o.papel)
		if m.filmes.has(x.id):
			for papel in m.filmes[x.id].papeis:
				if papel.ator == id: nomes.append(papel.nome)
		elif m.series.has(x.id):
			for temp in m.series[x.id].temporadas:
				for papel in temp.get("papeis", []):
					if papel.ator == id: nomes.append("%s · T%d" % [papel.nome, temp.n])
		if nomes: c.add_child(Ui.rot("\n".join(nomes), 13, Camarim.COBRE, false, true))
		if x.get("producao", false):
			c.add_child(Ui.rot("produção", 13, EditorFundador.AGUA, true))
		if papeis: c.add_child(Ui.rot(papeis, 13, Ui.CINZA, false, true))
		Ui.larg(c, 104)
		c.tooltip_text = "%s (%d)\n%s" % [x.titulo, x.ano, "Bilheteria %s%s" % ["estimada " if x.est else "", m.dinheiro(x.bil)] if x.bil > 0.0 else "Sem bilheteria registrada"]
		g.add_child(Ui.clicavel(c, t.jogo.abrir_obra.bind(x.id), false, 4))
	var tudo := Ui.coluna([g], 14)
	if todos.size() > int(t.est.get("n_c", 36)): tudo.add_child(Ui.bot("Mostrar mais", func(): t.muda("n_c", int(t.est.get("n_c", 36)) + 36)))
	if todos.is_empty(): tudo.add_child(Ui.rot("Nenhuma estreia nesta seleção.", 16, Ui.CINZA))
	return Ui.coluna([Ui.linha([Ui.rot("%d de %d" % [todos.size(), qtd], 14, Ui.CINZA), t.abas("meio", [["tudo", "Tudo"], ["longa", "Filmes"], ["tv", "Séries"]], "tudo"), Ui.espaco(), t.abas("ordem_c", [["ano", "Ano"], ["nota", "Nota"], ["bil", "Bilheteria"]], "ano")]), Tela.rola("carreira", tudo)], 8)


static func _numeros(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var todos := _creditos(m, id)
	if todos.is_empty(): return Tela.vazio("Sem números ainda", "Ainda não há filmes ou séries lançados.")
	var v := todos.filter(func(x): return not x.get("serie", false))
	var tv := todos.filter(func(x): return x.get("serie", false))
	var notas := v.filter(func(x): return x.nota > 0)
	var com := v.filter(func(x): return x.bil > 0.0)
	var soma := 0.0
	for x in com: soma += Banco.corrige(x.bil, x.ano)
	var med := 0.0
	for x in notas: med += x.nota
	med /= maxf(1, notas.size())
	var topo_ := Ui.fluxo([Pecas.numero(str(v.size()), "filmes"), Pecas.numero(str(tv.size()), "séries"), Pecas.numero(m.dinheiro(soma * m.indice()), "bilheteria corrigida"), Pecas.numero(str(int(med)) if notas else "–", "média no cinema", Ui.cor_nota(med))], 26)
	var pts := []
	for x in notas: pts.append([x.ano, x.nota, x.titulo, x.id])
	var c := Ui.coluna([topo_], 18)
	if tv:
		var tv_pts := []
		for x in tv:
			if x.nota > 0: tv_pts.append([x.ano, x.nota, x.titulo, x.id])
		if tv_pts: c.add_child(Tela.secao("Nota de cada série", Grafico.pontos([{"nome": "Séries", "v": tv_pts, "cor": Grafico.SERIE[2]}], {"nome_x": "Ano", "nome_y": "Nota da crítica", "fmt": func(y): return str(int(y)), "fmt_x": func(x): return str(int(x)), "acao": func(d): t.jogo.abrir_obra(d)})))
	if pts: c.add_child(Tela.secao("Nota de cada filme", Grafico.pontos([{"nome": "Filmes", "v": pts, "cor": Grafico.SERIE[0]}], {"nome_x": "Ano", "nome_y": "Nota da crítica", "fmt": func(y): return str(int(y)), "fmt_x": func(x): return str(int(x)), "acao": func(d): t.jogo.abrir_obra(d)})))
	com.sort_custom(func(a, b): return Banco.corrige(a.bil, a.ano) > Banco.corrige(b.bil, b.ano))
	var ba := []
	for x in com.slice(0, 10): ba.append(["%s (%d)" % [x.titulo, x.ano], Banco.corrige(x.bil, x.ano) * m.indice(), Grafico.SERIE[2], t.jogo.abrir_obra.bind(x.id)])
	if ba: c.add_child(Tela.secao("Maiores bilheterias, em dinheiro de hoje", Grafico.barras(ba, {"nome": 230, "num": 92, "fmt": func(y): return m.dinheiro(y)})))
	if v:
		var gen := {}
		for item in v:
			var g: String = m.obra(item.id).get("genero", "")
			if g != "": gen[g] = gen.get(g, 0) + 1
		var ks: Array = gen.keys()
		ks.sort_custom(func(a, b): return gen[a] > gen[b])
		c.add_child(Tela.secao("Filmes por gênero", Grafico.barras(ks.map(func(k): return [Banco.genero(k), gen[k], Pecas.cor_genero(k)]), {"nome": 120, "num": 30, "fmt": func(y): return str(int(y))})))
	return Tela.rola("numeros", c)


static func _premios(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var c := Ui.coluna([], 18)
	var juri: Array = m.vivo(id).get("juri", [])
	if juri:
		var js := Ui.coluna([], 6)
		for h in juri:
			var item := Ui.rot("%d   ·   %s   ·   %s" % [h.ano, "Vitória" if h.ganhou else "Indicação", h.titulo], 15, Camarim.COBRE if h.ganhou else Ui.TINTA, false, true)
			if m.obra(h.obra): js.add_child(Ui.clicavel(item, t.jogo.abrir_obra.bind(h.obra), false, 9, Ui.PAINEL))
			else: js.add_child(item)
		c.add_child(Tela.secao("Na partida   ·   %d disputas e %d vitórias" % [juri.size(), juri.filter(func(h): return h.ganhou).size()], js))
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
	if not Elenco.ativo(m, id):
		c.add_child(Ui.tit("Memorial" if Trajetoria.morte(m, id) else "Fora de atividade", 38, Camarim.CREME))
		c.add_child(Ui.rot("Registro histórico" if not p.ficticio else "Personagem da partida", 15, Ui.CINZA))
		c.add_child(Ui.bot("Ver filmografia", func(): t.muda("ficha", "filmes")))
		c.add_child(Ui.bot("Prêmios e indicações", func(): t.muda("ficha", "premios")))
		return c
	if Trajetoria.pode_conversar(m, id):
		c.add_child(Ui.rot("PERSONAGEM DA PARTIDA", 13, Camarim.COBRE, true))
		if t.est.get("ficha", "") != "conversa": c.add_child(Ui.bot("Conversar no camarim", func(): t.muda("ficha", "conversa"), true))
		else:
			c.add_child(Ui.rot(Trajetoria.MOTIVOS[Trajetoria.perfil(id)], 16, Ui.TINTA, false, true))
			c.add_child(Ui.bot("Voltar ao camarim", Camarim.abrir.bind(t.jogo)))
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
