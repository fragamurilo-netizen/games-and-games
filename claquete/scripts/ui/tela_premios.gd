extends Tela
## Sala de prêmios: a estante com as 36 estatuetas do cinema, a corrida do ano e a história de quem venceu.

const MADEIRA := Color("2a1a14")


func topo() -> Control:
	return abas("aba", [["estante", "Estante"], ["temporada", "Temporada"], ["historia", "História"]], "estante")


func monta() -> Control:
	match est.get("aba", "estante"):
		"temporada": return _temporada()
		"historia": return _historia()
	return _estante()


static func curto(c: Dictionary) -> String:
	var n: String = c.nome
	for x in ["Festival de ", "Festival do ", "Prêmio da Academia do ", "Prêmio ", "Mostra de "]: n = n.trim_prefix(x)
	for x in [" Film Awards", " Awards", " di Donatello"]: n = n.trim_suffix(x)
	return n if c.id != "mostrasp" else "Mostra de SP"


static func todos() -> Array:
	var v: Array = Banco.cerimonias + Banco.festivais
	v.sort_custom(func(a, b): return a.peso > b.peso)
	return v


# ---------------------------------------------------------------- estante

func _estante() -> Control:
	var meus := Premios.estante(m)
	var por := {}
	for t in meus:
		if not por.has(t.id): por[t.id] = []
		por[t.id].append(t)
	var mov := Ui.coluna([], 0)
	var ts := todos()
	var cada := 4 if Ui.cel else 9
	for i in 36 / cada: mov.add_child(Ui.enche(_prateleira(ts.slice(i * cada, i * cada + cada), por, cada)))
	var cx := PanelContainer.new()
	var sb := Ui.caixa(MADEIRA, 6, 14, Color("4c3123"))
	sb.set_border_width_all(5)
	cx.add_theme_stylebox_override("panel", sb)
	cx.add_child(mov)
	if Ui.cel:
		sb.set_content_margin_all(7)
		return Ui.coluna([_placar(meus), cx], 18)
	return Ui.linha([Ui.enche(cx, 1.0), _placar(meus)], 22)


func _prateleira(cs: Array, por: Dictionary, n := 9) -> Control:
	var pn := Control.new()
	pn.custom_minimum_size.y = 128 if Ui.cel else 160
	pn.draw.connect(func():
		var w := pn.size.x
		var h := pn.size.y
		pn.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h - 34), Vector2(0, h - 34)]), PackedColorArray([Color("5b3d28"), Color("5b3d28"), Color("241610"), Color("241610")]))
		for i in n:
			var x := w * (i + 0.5) / n
			pn.draw_polygon(PackedVector2Array([Vector2(x - 13, 2), Vector2(x + 13, 2), Vector2(x + w / 21.0, h - 36), Vector2(x - w / 21.0, h - 36)]), PackedColorArray([Color(1, 0.9, 0.66, 0.4), Color(1, 0.9, 0.66, 0.4), Color(1, 0.85, 0.55, 0.05), Color(1, 0.85, 0.55, 0.05)]))
			pn.draw_circle(Vector2(x, 2), 3.0, Color("fff3cf"))
		pn.draw_rect(Rect2(0, h - 36, w, 9), Color("7a5236"))
		pn.draw_rect(Rect2(0, h - 27, w, 23), Color("3a251a"))
		pn.draw_rect(Rect2(0, h - 4, w, 4), Color("170d08")))
	var l := Ui.linha([], 0)
	l.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pn.add_child(l)
	for c in cs:
		var g: Array = por.get(c.id, [])
		var futuro: bool = int(c.desde) > m.ano()
		var tr := Trofeu.no(c.id, 78 if Ui.cel else 104, g.is_empty())
		tr.size_flags_vertical = SIZE_EXPAND_FILL
		tr.size_flags_horizontal = SIZE_FILL
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if futuro: tr.modulate = Color(1, 1, 1, 0.35)
		var nome := Ui.fixa(Ui.ao_lado(Ui.corta(Ui.rot(curto(c) + (" ×%d" % g.size() if g.size() > 1 else ""), 13, Ui.TINTA, not g.is_empty())), HORIZONTAL_ALIGNMENT_CENTER), Color("ffd98a") if g else Color("b39c86"))
		var cel := Ui.coluna([Ui.margem(tr, 0, 6, 0, 0), nome], 5)
		nome.custom_minimum_size.y = 26
		nome.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		tr.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
		var q := Ui.clicavel(cel, func():
			est.evento = c.id
			muda("aba", "temporada"), false, 0)
		q.tooltip_text = _dica(c, g, futuro)
		Ui.enche(q)
		l.add_child(q)
	return pn


func _dica(c: Dictionary, g: Array, futuro: bool) -> String:
	var t := "%s\n%s" % [c.nome, c.get("premio", Banco.pais(c.iso))]
	if futuro: return t + "\nA primeira edição será em %d." % int(c.desde)
	if g.is_empty(): return t + "\nAinda falta na estante."
	for x in g.slice(0, 8): t += "\n%d: %s, %s" % [x.ano, x.titulo, Banco.categorias.get(x.cat, x.cat).to_lower()]
	return t


func _placar(meus: Array) -> Control:
	var ind := 0
	for f in m.filmes.values(): ind += f.indicacoes.size()
	var tipos := {}
	for t in meus: tipos[t.id] = true
	var c := Ui.coluna([Ui.linha([Pecas.numero(str(meus.size()), "troféu" if meus.size() == 1 else "troféus", Ui.AMARELO, 54), Pecas.numero(str(ind), "indicações", Ui.TINTA, 54), Pecas.numero("%d de 36" % tipos.size(), "da coleção", Ui.TINTA, 54)], 30)], 18)
	if meus.is_empty():
		c.add_child(Ui.rot("A estante espera o primeiro. Festivais aceitam filmes na pós-produção ou prontos; as premiações olham sozinhas para tudo o que estreou no ano.", 15, Ui.CINZA, false, true))
		c.add_child(Ui.bot("Ver festivais no mapa", func(): jogo.ir("viagens")))
		c.add_child(secao("Próximas noites", _proximas(7)))
	else:
		var l := Ui.coluna([], 3)
		for t in meus.slice(0, 40):
			var ob: Dictionary = m.filmes.get(t.obra, m.series.get(t.obra, {}))
			var qm: String = m.pessoa(t.pessoa).get("nome", "") if t.pessoa != "" else ""
			l.add_child(Ui.clicavel(Ui.linha([Trofeu.no(t.id, 52), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(Banco.categorias.get(t.cat, t.cat) if not t.nome.contains(",") else t.nome.get_slice(", ", 1), 15, Ui.TINTA, true)), Ui.corta(Ui.rot("%s, %d" % [t.titulo + (" (" + qm + ")" if qm != "" else ""), t.ano], 13, Ui.CINZA))], 0)), Poster.novo(m, t.obra, 32) if ob.has("papeis") and not ob.has("eps") else Ui.larg(Control.new(), 32)], 10), jogo.abrir_obra.bind(t.obra), false, 5))
		var q := {}
		for t in meus: if t.pessoa != "": q[t.pessoa] = q.get(t.pessoa, 0) + 1
		var ks := q.keys()
		ks.sort_custom(func(a, b): return q[a] > q[b])
		c.add_child(Ui.enche(secao("Conquistas", rola("conq", l)), 1.0))
		if ks:
			var pl := Ui.coluna([], 3)
			for id in ks.slice(0, 4): pl.add_child(Pecas.pessoa(m, id, jogo, "%d com o estúdio" % q[id] if q[id] > 1 else "1 com o estúdio", Trofeu.no("oscar", 34)))
			c.add_child(secao("Quem venceu com você", pl))
	c.custom_minimum_size.x = 384
	c.size_flags_horizontal = SIZE_FILL
	return c


## Quantas semanas faltam para a próxima edição.
func _falta(c: Dictionary) -> int:
	var d := posmod(int(c.semana) - m.semana % 52, 52)
	return 52 if d == 0 and m.anais.get(c.id, {}).has(m.ano()) else d


func _proximas(n: int) -> Control:
	var v := todos().filter(func(c): return int(c.desde) <= m.ano())
	v.sort_custom(func(a, b): return _falta(a) < _falta(b))
	var l := Ui.coluna([], 2)
	for c in v.slice(0, n):
		l.add_child(Ui.clicavel(Ui.linha([Trofeu.no(c.id, 46), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(c.nome, 15, Ui.TINTA, true)), Ui.rot(m.data_curta(m.semana + _falta(c)), 13, Ui.CINZA)], 0)), Ui.rot("agora" if _falta(c) == 0 else "em " + Mundo.semanas_txt(_falta(c)), 13, Ui.CINZA)], 10), func():
			est.evento = c.id
			muda("aba", "temporada"), false, 4))
	return l


# ---------------------------------------------------------------- temporada

func _temporada() -> Control:
	var ts := todos().filter(func(c): return int(c.desde) <= m.ano())
	if ts.is_empty(): return vazio("Ainda não existem prêmios de cinema", "O primeiro Oscar será entregue em 1929 e o Festival de Veneza começa em 1932.")
	var c := {}
	for x in ts: if x.id == est.get("evento", ""): c = x
	if c.is_empty():
		ts.sort_custom(func(a, b): return _falta(a) - a.peso * 0.12 < _falta(b) - b.peso * 0.12)
		c = ts[0]
	est.evento = c.id
	var regua_ := _linha_do_ano(ts, c)
	if Ui.cel:      # a régua do ano corre para o lado e abre na semana de hoje
		regua_.custom_minimum_size.x = 1080
		var s := InicioCel.de_lado(regua_)
		s.set_meta("cel_fixo", true)
		var onde: float = est.get("_x_ano", 1080.0 * (m.semana % 52) / 52.0 - 150.0)
		(func():
			await get_tree().process_frame
			if is_instance_valid(s):
				s.scroll_horizontal = int(onde)
				s.get_h_scroll_bar().value_changed.connect(func(v): est._x_ano = v)).call_deferred()
		return Ui.coluna([s, _evento(c)], 14)
	return Ui.coluna([regua_, Ui.enche(_evento(c))], 14)


## O ano inteiro numa régua: premiações e festivais na semana em que acontecem.
func _linha_do_ano(ts: Array, sel: Dictionary) -> Control:
	var p := Control.new()
	p.custom_minimum_size.y = 172
	var hoje := m.semana % 52
	p.draw.connect(func():
		var w := p.size.x
		p.draw_rect(Rect2(0, 146, w, 2), Ui.LINHA)
		for i in 12:
			var x := w * i / 12.0
			p.draw_rect(Rect2(x, 140, 1, 14), Ui.LINHA)
			p.draw_string(Ui.texto, Vector2(x + 6, 168), Fala.t(Elenco.MESES[i].capitalize()), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Ui.CINZA)
		var x := w * (hoje + 0.5) / 52.0
		p.draw_rect(Rect2(x - 1, 0, 2, 154), Ui.AMARELO)
		p.draw_colored_polygon(PackedVector2Array([Vector2(x - 6, 154), Vector2(x + 6, 154), Vector2(x, 146)]), Ui.AMARELO))
	var ev := ts.duplicate()
	ev.sort_custom(func(a, b): return a.semana < b.semana)
	var fim := [-99.0, -99.0, -99.0]
	for c in ev:
		var x: float = (float(c.semana) + 0.5) / 52.0
		var f := 0
		for i in 3: if fim[i] <= x: f = i; break
		if fim[f] > x:
			for i in 3: if fim[i] < fim[f]: f = i
		fim[f] = x + 0.031
		var g := _meu_no(c)
		var b := Ui.clicavel(Trofeu.no(c.id, 42), muda.bind("evento", c.id), c.id == sel.id, 1, Color(Ui.AMARELO, 0.16) if g else Color.TRANSPARENT)
		b.tooltip_text = "%s, %s%s" % [c.nome, m.data_curta(m.semana + _falta(c)), "\nVocê está na disputa." if g else ""]
		p.add_child(b)
		b.position.y = 2 + f * 46
		if int(c.semana) < hoje: b.modulate = Color(1, 1, 1, 0.5)
		p.resized.connect(func(): b.position.x = p.size.x * x - 17)
	return p


func _meu_no(c: Dictionary) -> bool:
	if c.has("premio"): return m.filmes.values().any(func(f): return f.festival == c.id and f.get("fest_fase", "") in ["inscrito", "selecionado"])
	return m.temporada.get(c.id, {}).get("cats", {}).values().any(func(l): return l.any(func(x): return x.meu))


func _evento(c: Dictionary) -> Control:
	var fest: bool = c.has("premio")
	var ult := {}
	for q in m.premiacoes: if q.cerimonia == c.id: ult = q; break
	var tem: bool = m.temporada.get(c.id, {}).get("ano", -1) == m.ano() and not fest
	var modos := [["vem", "Indicados de %d" % m.ano() if tem else ("Cotados" if fest else "Palpites para a próxima")]]
	if ult: modos.append(["foi", "Vencedores de %d" % ult.ano])
	var modo: String = est.get("modo", "vem")
	if modo == "foi" and ult.is_empty(): modo = "vem"
	# coluna da estatueta
	var pal := Control.new()
	pal.custom_minimum_size = Vector2(280, 190 if Ui.cel else 262)
	pal.draw.connect(func():
		var w := pal.size.x
		var h := pal.size.y
		pal.draw_polygon(PackedVector2Array([Vector2(w * 0.5 - 22, 0), Vector2(w * 0.5 + 22, 0), Vector2(w * 0.95, h - 22), Vector2(w * 0.05, h - 22)]), PackedColorArray([Color(1, 0.95, 0.8, 0.36), Color(1, 0.95, 0.8, 0.36), Color(1, 0.95, 0.8, 0.02), Color(1, 0.95, 0.8, 0.02)]))
		var e := PackedVector2Array()
		for i in 40: e.append(Vector2(w * 0.5 + cos(TAU * i / 40.0) * w * 0.4, h - 22 + sin(TAU * i / 40.0) * 16))
		pal.draw_colored_polygon(e, Color(1, 0.93, 0.75, 0.13)))
	var tr := Trofeu.no(c.id, 240)
	pal.add_child(tr)
	tr.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var esq := Ui.coluna([pal, Ui.linha([Bandeira.no(c.iso, 16), Ui.tit(c.nome, 32 if c.nome.length() < 22 else 26)], 10), Pecas.estrelas(float(c.peso), 16)], 6)
	esq.add_child(Ui.rot(("%s. " % c.premio if fest else "") + ("É nesta semana." if _falta(c) == 0 else "Em %s, %s." % [Mundo.semanas_txt(_falta(c)), m.data_curta(m.semana + _falta(c))]) + " Desde %d." % int(c.desde), 15, Ui.CINZA, false, true))
	if not fest and c.so != "": esq.add_child(Ui.rot("Só para filmes %s." % ("do país" if c.so == m.estudio.pais else "feitos " + Banco.no_pais(c.so)), 15, Ui.CINZA if c.so == m.estudio.pais else Ui.MEDIO, false, true))
	if fest:
		esq.add_child(Ui.rot("O júri costuma gostar de %s." % ", ".join(c.bom.map(func(g): return Banco.genero(g).to_lower())), 15, Ui.CINZA, false, true))
		esq.add_child(Ui.bot("Ver no mapa", func():
			jogo.estado("viagens").fest = c.id
			jogo.ir("viagens")))
	elif tem and m.temporada[c.id].campanha > 0.0: esq.add_child(Pecas.corpo_icone("megafone", "Sua campanha está na rua.", Ui.BOM, 15))
	esq.custom_minimum_size.x = 290
	esq.size_flags_horizontal = SIZE_FILL
	var corpo_: Control
	if modo == "foi": corpo_ = _resultado(ult)
	elif fest: corpo_ = _cotados(c)
	else: corpo_ = _indicados(c, m.temporada[c.id].cats if tem else Premios.palpites(m, c), m.temporada[c.id].campanha if tem else 0.0)
	var cab := Ui.linha([Ui.escolha(modos, modo, func(v): muda("modo", v), 15)], 8)
	if not tem and not fest and modo == "vem": cab.add_child(Ui.rot("Só com o que estreou até hoje. Os indicados saem %s antes da festa." % Mundo.semanas_txt(Premios.ANTECEDENCIA), 14, Ui.CINZA))
	return Ui.linha([esq, Ui.enche(Ui.coluna([cab, Ui.enche(rola("ind|" + c.id, corpo_))], 10))], 26)


func _cotados(c: Dictionary) -> Control:
	var l := Ui.coluna([], 12)
	for f in m.filmes.values():
		if f.festival != c.id or f.get("fest_fase", "") not in ["inscrito", "selecionado"]: continue
		l.add_child(Ui.painel(Ui.linha([Poster.novo(m, f, 62), Ui.cresce(Ui.coluna([Ui.tit(f.titulo, 30), Ui.rot("Selecionado para a competição." if f.fest_fase == "selecionado" else "Inscrito. A seleção sai três semanas antes.", 15, Ui.BOM if f.fest_fase == "selecionado" else Ui.MEDIO)], 0))], 14), 12))
	var v := []
	for o in Rivais.calendario(m, m.ano()):
		if (o.critica >= 72 and o.genero in c.bom) or o.critica >= 86: v.append({"obra": o.id, "pessoa": o.diretor, "titulo": o.titulo, "nota": o.critica * 0.9, "meu": false})
	v.sort_custom(func(a, b): return a.nota > b.nota)
	l.add_child(Ui.tit("Filmes do ano com cara deste festival", 24, Ui.destaque.lightened(0.3)))
	l.add_child(_fila(v.slice(0, 7), [], "filme", ""))
	if v.is_empty(): l.add_child(Ui.rot("Nenhum filme deste ano chama a atenção do júri até agora.", 15, Ui.CINZA))
	return l


func _indicados(c: Dictionary, cats: Dictionary, camp: float) -> Control:
	var l := Ui.coluna([], 16)
	if cats.is_empty(): return Ui.rot("Nada do que estreou neste ano concorre aqui por enquanto.", 16, Ui.CINZA)
	for k in cats: l.add_child(Ui.coluna([Ui.tit(Banco.categorias[k], 24, Ui.destaque.lightened(0.3)), _fila(cats[k], Premios.chances(cats[k], camp, 2.4 if m.temporada.has(c.id) else 6.0), k, "")], 6))
	return l


func _resultado(q: Dictionary) -> Control:
	var l := Ui.coluna([], 16)
	for x in q.cats:
		var cab := Ui.linha([Ui.tit(Banco.categorias.get(x.cat, x.cat), 24, Ui.destaque.lightened(0.3))], 12)
		if x.mudou: cab.add_child(Ui.etiqueta("Na vida real venceu %s" % x.no_lugar, Color(Ui.AMARELO, 0.2), Ui.AMARELO))
		l.add_child(Ui.coluna([cab, _fila(x.indicados.slice(0, 7), [], x.cat, x.vence)], 6))
	return l


## Os concorrentes lado a lado: cartaz ou rosto, título e chance.
func _fila(l: Array, ch: Array, k: String, vence: String) -> Control:
	var h := Ui.fluxo([], 8)
	var gente: bool = k.contains("ator") or k.contains("atriz") or k == "direcao"
	for i in l.size():
		var x: Dictionary = l[i]
		var ganhou: bool = vence != "" and x.obra == vence
		var img: Control = Retrato.novo(m, x.pessoa, 72, 92) if gente and x.pessoa != "" else Poster.novo(m, x.obra, 61)
		if vence != "" and not ganhou: img.modulate = Color(1, 1, 1, 0.45)
		var nome: String = m.pessoa(x.pessoa).get("nome", x.titulo) if gente and x.pessoa != "" else x.titulo
		var sub: String = x.titulo if gente else (m.pessoa(x.pessoa).get("nome", "") if x.pessoa != "" else "")
		var t := Ui.coluna([], 1)
		var tn := Ui.rot(nome, 14, Ui.AMARELO if x.meu else Ui.TINTA, true, true)
		tn.max_lines_visible = 2
		t.add_child(tn)
		if sub != "": t.add_child(Ui.corta(Ui.rot(sub, 13, Ui.CINZA)))
		if ch.size(): t.add_child(Ui.linha([Ui.barra(ch[i] * 100.0, Ui.destaque if not x.meu else Ui.AMARELO, 6), Ui.rot("%d%%" % int(round(ch[i] * 100)), 13, Ui.TINTA, true)], 6))
		if ganhou: t.add_child(Pecas.corpo_icone("trofeu", "Venceu", Ui.AMARELO, 14))
		t.custom_minimum_size.x = 98 if Ui.cel else 134
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		var ac: Callable = jogo.abrir_pessoa.bind(x.pessoa) if gente and x.pessoa != "" else jogo.abrir_obra.bind(x.obra)
		h.add_child(Ui.clicavel(Ui.linha([img, t], 9), ac, ganhou, 5, Ui.PAINEL))
	return h


# ---------------------------------------------------------------- história

func _historia() -> Control:
	var cs := todos().filter(func(c): return int(c.desde) <= m.ano() and (not (c.galeria is String and c.galeria == "") and not (c.galeria is Dictionary and c.galeria.is_empty()) or m.anais.has(c.id)))
	if cs.is_empty(): return vazio("A história ainda não começou", "O primeiro Oscar será entregue em 1929.")
	var c: Dictionary = cs[0]
	for x in cs: if x.id == est.get("hist", ""): c = x
	var lado := Ui.coluna([], 3)
	for x in cs: lado.add_child(Ui.clicavel(Ui.linha([Trofeu.no(x.id, 46), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(curto(x), 15, Ui.TINTA, true)), Ui.rot("desde %d" % int(x.desde), 13, Ui.CINZA)], 0))], 8), muda.bind("hist", x.id), x.id == c.id, 4))
	var cats := ["filme"]
	if not c.has("premio"):
		cats = Premios.categorias(c, m.ano()).filter(func(k): return c.galeria.has(k) or m.anais.get(c.id, {}).values().any(func(a): return a.has(k)))
	var k: String = est.get("cat", cats[0])
	if k not in cats: k = cats[0]
	var h := Premios.historia(m, c, k)
	var cab: Control = Ui.escolha(cats.map(func(x): return [x, _maius(Banco.categorias[x])]), k, func(v): muda("cat", v), 13, true) if cats.size() > 1 else Ui.tit(c.get("premio", c.nome), 28)
	return trilho("hs", lado, Ui.linha([Ui.enche(Ui.coluna([cab, Ui.enche(rola("hist|%s|%s" % [c.id, k], _mural(h, k)))], 10), 1.0), _recordes(c, k, h)], 22), 196)


static func _maius(t: String) -> String:
	t = t.trim_prefix("Melhor ").trim_prefix("Melhores ")
	return t.left(1).to_upper() + t.substr(1)


## Os vencedores ano a ano, agrupados por década.
func _mural(h: Array, k: String) -> Control:
	var l := Ui.coluna([], 14)
	var gente: bool = k.contains("ator") or k.contains("atriz") or k == "direcao"
	var dec := -1
	var g: HFlowContainer
	for x in h:
		if int(x[0]) / 10 != dec:
			dec = int(x[0]) / 10
			g = Ui.fluxo([], 8)
			l.add_child(Ui.coluna([Ui.tit("Anos %d" % (dec * 10), 24, Ui.CINZA), g], 6))
		var qm: String = x[3][0] if x[3] else ""
		var img: Control = Retrato.novo(m, qm, 100, 132) if gente and qm != "" else Poster.novo(m, x[1], 100)
		var nome := Ui.rot(m.pessoa(qm).get("nome", "") if gente and qm != "" else x[2], 13, Ui.AMARELO if x[4] else Ui.TINTA, true, true)
		nome.max_lines_visible = 2
		var t := Ui.coluna([img, Ui.rot(str(x[0]), 13, Ui.CINZA), nome], 1)
		if gente and qm != "": t.add_child(Ui.corta(Ui.rot(x[2], 12, Ui.CINZA)))
		t.custom_minimum_size.x = 100
		var b := Ui.clicavel(t, jogo.abrir_pessoa.bind(qm) if gente and qm != "" else jogo.abrir_obra.bind(x[1]), x[4], 5, Ui.PAINEL)
		b.tooltip_text = "%s, %d%s" % [x[2], x[0], "\nNa vida real venceu %s." % x[5] if x[5] != "" else ""]
		g.add_child(b)
	if h.is_empty(): l.add_child(Ui.rot("Sem registros desta categoria até hoje.", 15, Ui.CINZA))
	return l


func _recordes(c: Dictionary, k: String, h: Array) -> Control:
	var gente := {}
	var pais := {}
	var gen := {}
	for x in h:
		for p in x[3]: gente[p] = gente.get(p, 0) + 1
		var o := m.obra(x[1])
		if o.is_empty(): continue
		pais[o.pais] = pais.get(o.pais, 0) + 1
		gen[o.genero] = gen.get(o.genero, 0) + 1
	var col := Ui.coluna([Ui.linha([Pecas.numero(str(h.size()), "vencedores", Ui.TINTA, 40), Pecas.numero(str(pais.size()), "país" if pais.size() == 1 else "países", Ui.TINTA, 40), Pecas.numero(str(h.filter(func(x): return x[4]).size()), "seus", Ui.AMARELO, 40)], 26)], 14)
	var ord := func(d: Dictionary) -> Array:
		var ks := d.keys()
		ks.sort_custom(func(a, b): return d[a] > d[b])
		return ks
	var topo_ := []
	for p in ord.call(gente): if gente[p] > 1 and topo_.size() < 6: topo_.append(p)
	if topo_:
		var l := Ui.coluna([], 2)
		for p in topo_: l.add_child(Pecas.pessoa(m, p, jogo, "%d vezes" % gente[p], null, 38))
		col.add_child(secao("Quem mais venceu", l))
	var inteiro := {"fmt": func(v): return str(int(v)), "nome": 118, "num": 30}
	if pais.size() > 1: col.add_child(secao("Países", Grafico.barras(ord.call(pais).slice(0, 7).map(func(x): return [Banco.pais(x), pais[x]]), inteiro.duplicate())))
	if gen: col.add_child(secao("Gêneros", Grafico.barras(ord.call(gen).slice(0, 7).map(func(x): return [Banco.genero(x), gen[x]]), inteiro.duplicate())))
	var s := rola("rec", col)
	s.custom_minimum_size.x = 318
	s.size_flags_horizontal = SIZE_FILL
	return s
