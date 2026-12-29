class_name Tomatometro
extends RefCounted
## O tomate, a pipoca e a página do agregador de críticas. As contas ficam em Tomate.

const VERMELHO := Color("e8361e")
const VERDE := Color("7fae2f")


# ---------------------------------------------------------------- desenhos

static func icone(qual: String, alt := 28.0, dica := "") -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(qual)
	t.custom_minimum_size = Vector2(alt, alt)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	t.tooltip_text = dica if dica else Tomate.nome(qual)
	return t


static func tex(qual: String) -> Texture2D:
	return Fabrica.textura("tomate2|" + qual, func():
		var s := Svg.new()
		match qual:
			"cert": _certificado(s)
			"fresco": _tomate(s, Vector2(0, 0.06), 0.84)
			"podre": _podre(s)
			"cheia", "quente": _balde(s, qual == "quente")
			"virada": _virado(s)
			_: s.pinta(Svg.oval(Vector2.ZERO, 0.5, 0.5), Color(0.5, 0.55, 0.62, 0.35))
		return s.imagem(192, 192, Rect2(-1, -1, 2, 2)))


static func _tomate(s: Svg, c: Vector2, r: float) -> void:
	s.em(c, r)
	var corpo := PackedVector2Array([Vector2(0, -0.66), Vector2(0.42, -0.74), Vector2(0.83, -0.46), Vector2(0.97, 0.05), Vector2(0.8, 0.56), Vector2(0.4, 0.86), Vector2(0, 0.9), Vector2(-0.4, 0.86), Vector2(-0.8, 0.56), Vector2(-0.97, 0.05), Vector2(-0.83, -0.46), Vector2(-0.42, -0.74)])
	var d := Svg.curva(corpo, true)
	s.forma(d, s.radial(Vector2(-0.28, -0.22), 1.5, [[0.0, Color("ff6a45")], [0.4, Color("f0341a")], [0.78, Color("c41a10")], [1.0, Color("8d0f0c")]]))
	s.recorta(d)
	s.borrao(Vector2(0.36, 0.52), 0.7, 0.5, Color(0.42, 0, 0, 0.35))
	s.borrao(Vector2(-0.44, -0.18), 0.34, 0.24, Color(1, 0.92, 0.84, 0.75), -32)
	s.borrao(Vector2(0.55, 0.68), 0.3, 0.1, Color(1, 0.6, 0.4, 0.5), -35)
	s.borrao(Vector2(0, -0.6), 0.5, 0.2, Color(0.35, 0, 0, 0.5))
	s.fecha()
	# folhas do cabo
	for i in 6:
		var a := deg_to_rad([-172, -138, -98, -48, -12, 24][i] if i < 5 else 152)
		var v := Vector2.from_angle(a)
		var q := v.orthogonal()
		var L: float = [0.62, 0.56, 0.34, 0.54, 0.62, 0.42][i]
		var b := Vector2(0, -0.62)
		var folha := Svg.curva(PackedVector2Array([b - q * 0.05, b + v * L * 0.45 + q * 0.13 + Vector2(0, -0.05), b + v * L + Vector2(0, 0.09), b + v * L * 0.5 - q * 0.1 + Vector2(0, -0.01)]), true)
		s.forma(folha, s.linear(b, b + v * L, [[0.0, Color("2c7a26")], [1.0, Color("63b83a")]]))
	s.traco(Svg.curva(Svg.quad(Vector2(0, -0.6), Vector2(0.02, -0.86), Vector2(0.17, -0.98))), Color("2f7d28"), 0.13)
	s.traco(Svg.curva(Svg.quad(Vector2(-0.02, -0.64), Vector2(0.0, -0.86), Vector2(0.13, -0.97))), Color("7ccc4c"), 0.04)
	s.fecha()


static func _podre(s: Svg) -> void:
	var p := PackedVector2Array()
	var raios := [0.92, 0.56, 0.8, 0.5, 0.9, 0.6, 0.72, 0.5, 0.95, 0.58, 0.8, 0.48, 0.86, 0.56, 0.74, 0.52]
	for i in raios.size(): p.append(Vector2.from_angle(TAU * i / raios.size() - 0.35) * raios[i] * Vector2(1.0, 0.92))
	var d := Svg.curva(p, true, 0.2)
	s.forma(d, s.radial(Vector2(-0.2, -0.2), 1.15, [[0.0, Color("b6d84b")], [0.55, Color("7da82a")], [1.0, Color("4d7318")]]))
	s.recorta(d)
	s.borrao(Vector2(0.2, 0.32), 0.6, 0.42, Color(0.16, 0.25, 0.02, 0.45))
	s.fecha()
	s.forma(Svg.oval(Vector2(0.02, 0.02), 0.4, 0.33), s.radial(Vector2(-0.06, -0.08), 0.5, [[0.0, Color("dcec86")], [1.0, Color("96bd38")]]))
	for q in [[-0.14, -0.04, 20], [0.12, -0.1, -25], [0.16, 0.13, 40], [-0.06, 0.17, -10], [0.0, 0.03, 70]]:
		s.em(Vector2(q[0], q[1]), 1.0, q[2])
		s.pinta(Svg.oval(Vector2.ZERO, 0.055, 0.032), Color("f6efb2"))
		s.fecha()
	for q in [[0.86, -0.62, 0.09], [-0.88, -0.56, 0.07], [-0.74, 0.78, 0.1], [0.82, 0.74, 0.06]]: s.pinta(Svg.oval(Vector2(q[0], q[1]), q[2], q[2] * 0.9), Color("86b02e"))
	s.borrao(Vector2(-0.34, -0.36), 0.2, 0.11, Color(1, 1, 0.86, 0.7), -30)


static func _certificado(s: Svg) -> void:
	var p := PackedVector2Array()
	for i in 48: p.append(Vector2.from_angle(TAU * i / 48) * (0.97 if i % 2 == 0 else 0.88))
	s.forma(Svg.curva(p, true), s.linear(Vector2(-0.7, -0.9), Vector2(0.7, 0.9), [[0.0, Color("fff0a6")], [0.35, Color("f3c33c")], [0.6, Color("c98a14")], [1.0, Color("ffe07a")]]))
	s.traco(Svg.oval(Vector2.ZERO, 0.79, 0.79), Color("8f5b08"), 0.03)
	s.forma(Svg.oval(Vector2.ZERO, 0.75, 0.75), s.radial(Vector2(-0.2, -0.3), 1.2, [[0.0, Color("fffdf2")], [1.0, Color("f1dba0")]]))
	_tomate(s, Vector2(0, 0.06), 0.6)


static func _balde(s: Svg, quente: bool) -> void:
	if quente:
		var p := PackedVector2Array()
		for i in 40: p.append(Vector2.from_angle(TAU * i / 40) * (0.98 if i % 2 == 0 else 0.88))
		s.forma(Svg.curva(p, true), s.linear(Vector2(-0.7, -0.9), Vector2(0.7, 0.9), [[0.0, Color("ffe98f")], [0.5, Color("e9a820")], [1.0, Color("ffd95e")]]))
		s.em(Vector2(0, 0.02), 0.76)
	_flores(s, [[-0.5, -0.4, 0.2], [0.5, -0.4, 0.2], [-0.26, -0.55, 0.23], [0.24, -0.58, 0.24], [0.0, -0.74, 0.22], [-0.02, -0.42, 0.24], [-0.42, -0.62, 0.13], [0.46, -0.65, 0.13]])
	var d := Svg.reta(PackedVector2Array([Vector2(-0.68, -0.3), Vector2(0.68, -0.3), Vector2(0.48, 0.94), Vector2(-0.48, 0.94)]))
	_listras(s, d)
	if quente: s.fecha()


static func _listras(s: Svg, d: String) -> void:
	s.pinta(d, Color("fff6e8"))
	s.recorta(d)
	for i in 4:
		var a := -0.68 + i * 0.389
		var b := -0.48 + i * 0.274
		s.pinta(Svg.reta(PackedVector2Array([Vector2(a, -0.32), Vector2(a + 0.194, -0.32), Vector2(b + 0.137, 0.96), Vector2(b, 0.96)])), Color("e2301e"))
	s.forma(d, s.linear(Vector2(-0.68, 0), Vector2(0.68, 0), [[0.0, Color(0.3, 0, 0, 0.35)], [0.25, Color(1, 1, 1, 0.18)], [0.6, Color(1, 1, 1, 0.0)], [1.0, Color(0.2, 0, 0, 0.45)]]))
	s.pinta(Svg.ret(-0.7, -0.33, 1.4, 0.09), Color(1, 1, 1, 0.55))
	s.fecha()


static func _flores(s: Svg, v: Array) -> void:
	for q in v:
		var c := Vector2(q[0], q[1])
		var r: float = q[2]
		for k in 5:
			var o := c + Vector2.from_angle(k * TAU / 5 + q[0] * 3.0) * r * 0.52
			s.forma(Svg.oval(o, r * 0.62, r * 0.58), s.radial(o - Vector2(r, r) * 0.2, r * 0.85, [[0.0, Color("fffbe2")], [0.6, Color("ffe89a")], [1.0, Color("e8b23c")]]))
		s.borrao(c + Vector2(0.01, 0.03), r * 0.4, r * 0.34, Color(0.75, 0.42, 0.05, 0.5))


static func _virado(s: Svg) -> void:
	s.borrao(Vector2(0, 0.8), 0.95, 0.16, Color(0, 0, 0, 0.35))
	s.em(Vector2(0.24, 0.24), 0.78, -112)
	_listras(s, Svg.reta(PackedVector2Array([Vector2(-0.68, -0.3), Vector2(0.68, -0.3), Vector2(0.48, 0.94), Vector2(-0.48, 0.94)])))
	s.pinta(Svg.oval(Vector2(0, -0.3), 0.68, 0.16), Color("6d1810"))
	s.fecha()
	_flores(s, [[-0.32, 0.3, 0.15], [-0.42, 0.62, 0.17], [-0.66, 0.68, 0.14], [-0.2, 0.72, 0.14], [-0.82, 0.5, 0.1], [-0.55, 0.4, 0.1]])


# ---------------------------------------------------------------- peças

static func _pct(v: int, tam: int) -> Label:
	return Ui.tit("%d%%" % v if v >= 0 else "sem nota", tam if v >= 0 else maxi(14, tam / 2), Ui.TINTA if v >= 0 else Ui.CINZA)


## Tomate e pipoca lado a lado, para listas e cabeçalhos. Nada quando a obra ainda não tem número.
static func par(m: Mundo, o: Variant, tam := 20, pronto := {}) -> Control:
	var t: Dictionary = pronto if pronto else Tomate.de(m, o)
	if t.is_empty(): return null
	var l := Ui.linha([], maxi(4, tam / 4))
	if t.pct >= 0:
		l.add_child(icone(t.estado, tam * 1.15, "%s: %d%% da crítica recomenda" % [Tomate.nome(t.estado), t.pct]))
		l.add_child(_pct(t.pct, tam))
	if t.pip >= 0:
		if t.pct >= 0: l.add_child(Ui.larg(Control.new(), tam * 0.25))
		l.add_child(icone(Tomate.pipoca(t.pip), tam * 1.15, "%d%% do público gostou" % t.pip))
		l.add_child(_pct(t.pip, tam))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## O quadro grande da ficha: os dois números, de onde vieram e o consenso.
static func placar(m: Mundo, o: Variant, op := {}) -> Control:
	var t := Tomate.de(m, o)
	if t.is_empty(): return null
	var tam: int = op.get("tam", 54)
	var l := Ui.fluxo([], 30)
	if t.pct >= 0:
		var sub := "Metascore %d" % t.meta if t.real and t.meta > 0 else ("%d críticas  ·  média %s" % [t.n, ("%.1f" % t.media).replace(".", ",")] if not t.real else "Crítica")
		l.add_child(_bloco(t.estado, t.pct, "Tomatômetro", sub, tam))
	if t.pip >= 0:
		var sub := "IMDb %s" % ("%.1f" % t.imdb).replace(".", ",") if t.real else ("%s respostas na saída" % Dados.milhar(t.pip_n) if t.get("pip_n", 0) else "Público")
		l.add_child(_bloco(Tomate.pipoca(t.pip), t.pip, "Pipocômetro", sub, tam))
	var c := Ui.coluna([l], 10)
	if t.consenso != "" and op.get("consenso", true):
		c.add_child(Ui.painel(Ui.coluna([Ui.rot("Consenso da crítica", 13, Ui.CINZA, true), Ui.rot(t.consenso, 17, Ui.TINTA, false, true)], 3), 12, Ui.PAINEL2))
	elif t.real and op.get("consenso", true):
		c.add_child(Ui.rot("Números reais: Rotten Tomatoes%s%s, pela Wikidata. O Pipocômetro é estimado a partir da nota do público." % [", Metacritic" if t.meta > 0 else "", " e IMDb" if t.pip >= 0 else ""], 13, Ui.CINZA, false, true))
	return c


static func _bloco(qual: String, v: int, nome: String, sub: String, tam: int) -> Control:
	return Ui.linha([icone(qual, tam * 1.35), Ui.coluna([_pct(v, tam), Ui.rot(nome, 15, Ui.TINTA, true), Ui.rot(sub, 13, Ui.CINZA)], 0)], 12)


## Resenha curta no mural: tomatinho, frase e veículo.
static func trecho(r: Dictionary, de: String, iso := "") -> Control:
	var q := Ui.linha([], 6)
	if iso: q.add_child(Bandeira.no(iso, 11))
	q.add_child(Ui.cresce(Ui.corta(Ui.rot(de, 13, Ui.CINZA, true))))
	q.add_child(Ui.rot("%d/100" % int(r.nota), 13, Ui.CINZA))
	return Ui.painel(Ui.linha([icone("fresco" if int(r.nota) >= Tomate.FRESCO else "podre", 30), Ui.cresce(Ui.coluna([Ui.rot(r.txt, 15, Ui.TINTA, false, true), q], 6))], 12), 12)


# ---------------------------------------------------------------- a página

static func pagina(t: Tela) -> Control:
	var m: Mundo = t.m
	var filtro: String = t.est.get("tom_f", "cartaz")
	var ano: int = t.est.get("tom_ano", m.ano())
	var filtros := Ui.linha([Ui.escolha([["cartaz", "Em cartaz"], ["frescos", "Melhores do ano"], ["podres", "Os mais podres"], ["meus", "Do meu estúdio"]], filtro, func(v): t.muda("tom_f", v)), Ui.espaco()], 12)
	if filtro in ["frescos", "podres"]:
		var anos := range(m.ano(), maxi(1915, m.ano() - 40), -1)
		filtros.add_child(Ui.opcoes(anos.map(func(a): return str(a)), anos.find(ano), func(k): t.muda("tom_ano", anos[k])))
	var v := []
	match filtro:
		"frescos": v = Tomate.do_ano(m, ano, false, 40)
		"podres": v = Tomate.do_ano(m, ano, true, 40)
		"meus":
			for f in m.filmes.values():
				var x := Tomate.de(m, f)
				if x: v.append({"o": m.obra(f.id), "t": x, "l": f.lancado})
			v.sort_custom(func(a, b): return a.l > b.l)
		_: v = Tomate.em_cartaz(m, 24)
	if v.is_empty():
		return Ui.enche(Ui.coluna([filtros, Tela.vazio("Ainda sem tomates", "Os filmes do seu estúdio aparecem aqui quando as críticas saem." if filtro == "meus" else "Nenhum filme com números neste recorte.")], 14))
	var c := Ui.coluna([_destaque(t, v[0])], 14)
	var g := Ui.fluxo([], 14)
	g.add_theme_constant_override("v_separation", 18)
	for i in range(1, v.size()): g.add_child(_ficha(t, v[i], i + 1 if filtro in ["frescos", "podres"] else 0))
	c.add_child(g)
	var dir := Ui.coluna([], 16)
	dir.add_child(_lista(t, "Certificados de %d" % ano, Tomate.do_ano(m, ano, false, 60).filter(func(x): return x.t.estado == "cert").slice(0, 8)))
	dir.add_child(_lista(t, "Tomates podres de %d" % ano, Tomate.do_ano(m, ano, true, 60).filter(func(x): return x.t.estado == "podre").slice(0, 6)))
	dir.add_child(_legenda())
	return Ui.enche(Ui.coluna([filtros, Ui.enche(Ui.linha([Ui.enche(Tela.rola("tom|" + filtro + str(ano), Ui.margem(c, 0, 0, 10, 16))), Tela.lateral(Tela.rola("tomd", dir), 330)], 24))], 14))


static func _destaque(t: Tela, x: Dictionary) -> Control:
	var m: Mundo = t.m
	var o: Dictionary = x.o
	var c := Ui.coluna([Ui.tit(o.titulo, 40 if String(o.titulo).length() < 28 else 30)], 8)
	var det := "%d  ·  %s  ·  %s" % [o.ano, Banco.genero(o.genero), o.estudio if o.estudio else Banco.pais(o.pais)]
	if x.has("semanas"): det += "  ·  %dª semana em cartaz" % x.semanas
	c.add_child(Ui.rot(det, 15, Ui.CINZA, false, true))
	c.add_child(placar(m, o))
	Ui.cresce(c)
	return Ui.clicavel(Ui.linha([Poster.novo(m, o, 172), c], 22), t.jogo.abrir_obra.bind(o.id), false, 16, Ui.PAINEL)


static func _ficha(t: Tela, x: Dictionary, lugar := 0) -> Control:
	var m: Mundo = t.m
	var o: Dictionary = x.o
	var nome := Ui.corta(Ui.rot(o.titulo, 15, Ui.AMARELO if o.get("meu", false) else Ui.TINTA, true))
	var sub := "%dº do ano" % lugar if lugar else ("%dª semana" % x.semanas if x.has("semanas") else str(o.ano))
	return Ui.clicavel(Ui.larg(Ui.coluna([Poster.novo(m, o, 134), par(m, o, 18, x.t), nome, Ui.rot(sub, 13, Ui.CINZA)], 4), 134), t.jogo.abrir_obra.bind(o.id), false, 6)


static func _lista(t: Tela, titulo: String, v: Array) -> Control:
	var l := Ui.coluna([], 2)
	for x in v:
		var d := Ui.linha([icone(x.t.estado, 22), Ui.larg(Ui.ao_lado(Ui.rot("%d%%" % x.t.pct, 16, Ui.TINTA, true)), 42), Ui.cresce(Ui.corta(Ui.rot(x.o.titulo, 15, Ui.AMARELO if x.o.get("meu", false) else Ui.TINTA)))], 8)
		l.add_child(Ui.clicavel(d, t.jogo.abrir_obra.bind(x.o.id), false, 5))
	if v.is_empty(): l.add_child(Ui.rot("Ninguém ainda.", 14, Ui.CINZA))
	return Tela.secao(titulo, l)


static func _legenda() -> Control:
	var l := Ui.coluna([], 8)
	for q in [["cert", "Certificado Fresco: 75% ou mais e muitas críticas publicadas."], ["fresco", "Fresco: pelo menos 60% da crítica recomenda."], ["podre", "Podre: menos de 60%."], ["cheia", "Pipoca cheia: 60% do público deu três estrelas e meia ou mais."], ["virada", "Balde virado: menos de 60% do público gostou."]]:
		l.add_child(Ui.linha([icone(q[0], 26), Ui.cresce(Ui.rot(q[1], 13, Ui.CINZA, false, true))], 10))
	return Tela.secao("Como ler", l)
