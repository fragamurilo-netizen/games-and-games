class_name Caderno
extends RefCounted
## Caderno de nomes. Títulos: sorteia levas por estilo ou com uma palavra obrigatória, dá nota com os motivos e guarda
## favoritos. Gente: nomes do país e da geração escolhidos, para personagens.

const AZUL := Color("2b3f6b")
const VERMELHO := Color("a8382f")


static func _sorte() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.randomize()   # sorteio da tela não mexe na semente da partida
	return r


## Um campo de texto com dado do lado. gera() devolve um nome novo; mudou(texto) roda a cada troca.
static func campo(texto: String, gera: Callable, mudou: Callable, dica := "", maximo := 44, extra: Control = null) -> HBoxContainer:
	var x := LineEdit.new()
	x.text = texto
	x.placeholder_text = dica
	x.max_length = maximo
	x.text_changed.connect(mudou)
	var h := Ui.linha([Ui.cresce(x), Ui.bot_ic("dado", func():
		x.text = gera.call()
		mudou.call(x.text), "Sortear outro")], 6)
	if extra: h.add_child(extra)
	h.set_meta("campo", x)
	return h


## Folha pautada, com a margem vermelha e os furos do caderno.
static func _pauta(filho: Control, passo: float) -> PanelContainer:
	var p := Pecas.folha(filho, 0)
	var s: StyleBoxFlat = p.get_theme_stylebox("panel")
	s.content_margin_left = 58; s.content_margin_right = 18; s.content_margin_top = 14; s.content_margin_bottom = 14
	p.draw.connect(func():
		var y := 14.0 + passo
		while y < p.size.y - 6:
			p.draw_line(Vector2(0, y), Vector2(p.size.x, y), Color(0.35, 0.5, 0.75, 0.28), 1)
			y += passo
		p.draw_line(Vector2(46, 0), Vector2(46, p.size.y), Color(0.8, 0.25, 0.25, 0.45), 1.5)
		for k in 3: p.draw_circle(Vector2(20, p.size.y * (0.14 + 0.36 * k)), 8, Color(0.08, 0.1, 0.13, 0.85)))
	return p


static func _mao(t: String, tam := 27, cor := AZUL) -> Label:
	var l := Pecas.fonte(Ui.rot(t, tam, cor), "Caveat")
	return Ui.corta(l)


# ---------------------------------------------------------------- títulos

## r: roteiro, filme ou pedido (genero, loc, epoca, papeis). escolhe(texto) recebe o título aprovado.
static func titulos(jogo, r: Dictionary, atual: String, escolhe: Callable) -> void:
	var e: Dictionary = jogo.estado("caderno")
	var ch := "%s|%s|%s" % [r.get("id", ""), r.get("genero", ""), r.get("loc", "")]
	if e.get("chave", "") != ch:
		e.merge({"chave": ch, "leva": [], "favoritos": []}, true)
	e.atual = atual
	_abre(jogo, r, e, escolhe)


static func _nova(jogo, r: Dictionary, e: Dictionary) -> void:
	e.leva = Nomes.leva(jogo.m, _sorte(), r, 12, {"estilo": e.get("estilo", "tudo"), "palavra": e.get("palavra", "")})


static func _abre(jogo, r: Dictionary, e: Dictionary, escolhe: Callable) -> void:
	var m: Mundo = jogo.m
	if e.leva.is_empty(): _nova(jogo, r, e)
	var de_novo := func(): _abre(jogo, r, e, escolhe)
	# esquerda: o que sortear
	var estilos := Ui.fluxo([], 5)
	for x in Nomes.ESTILOS:
		var b := Ui.bot(x[1], func(): e.estilo = x[0]; e.palavra = ""; _nova(jogo, r, e); de_novo.call())
		b.add_theme_font_size_override("font_size", 14)
		Ui.marca(b, e.get("estilo", "tudo") == x[0] and e.get("palavra", "") == "")
		estilos.add_child(b)
	var pal := LineEdit.new()
	pal.text = e.get("palavra", "")
	pal.placeholder_text = "por exemplo: mar"
	pal.max_length = 18
	pal.text_submitted.connect(func(t): e.palavra = t.strip_edges(); _nova(jogo, r, e); de_novo.call())
	var fav := Ui.coluna([], 2)
	for t in e.favoritos:
		fav.add_child(Ui.clicavel(Ui.linha([Icone.no("estrela", 15, Ui.AMARELO), Ui.cresce(Ui.corta(Ui.rot(t, 15, Ui.TINTA)))], 8), func(): e.atual = t; de_novo.call(), e.atual == t, 5))
	if e.favoritos.is_empty(): fav.add_child(Ui.rot("A estrela ao lado de um título guarda ele aqui.", 14, Ui.CINZA, false, true))
	var esq := Ui.coluna([Ui.rot("Estilo", 15, Ui.CINZA), estilos, Ui.rot("Palavra que tem de aparecer", 15, Ui.CINZA), pal,
		Ui.bot_ic("dado", func(): e.palavra = pal.text.strip_edges(); _nova(jogo, r, e); de_novo.call(), "", 20, "Sortear outra leva"),
		Ui.separador(), Ui.rot("Guardados", 15, Ui.CINZA), Ui.enche(Tela.rola("fav", fav))], 9)
	esq.custom_minimum_size = Vector2(262, 0)
	# caderno
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 0)
	for x in e.leva:
		var t: String = x[0]
		var tem: bool = t in e.favoritos
		var est := Ui.bot_ic("estrela" if tem else "estrela_o", func():
			if tem: e.favoritos.erase(t)
			else: e.favoritos.append(t)
			de_novo.call(), "Guardar" if not tem else "Tirar dos guardados", 16)
		for k in ["normal", "hover", "pressed", "focus"]: est.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		est.icon = Icone.tex("estrela" if tem else "estrela_o", 16, Color("c98a00") if tem else Color("9c8f74"))
		var nota := Ui.larg(Ui.ao_lado(Pecas.maquina_forte(str(x[1].v), 16, Ui.cor_nota(x[1].v).darkened(0.45))), 28)
		var lin := Ui.clicavel(Ui.linha([nota, Ui.cresce(_mao(t, 27 if t.length() < 25 else 23, VERMELHO if e.atual == t else AZUL))], 8), func(): e.atual = t; de_novo.call(), false, 2)
		lin.tooltip_text = "\n".join(x[1].motivos.map(func(q): return q[1]))
		lin.custom_minimum_size = Vector2(286, 40)
		g.add_child(Ui.linha([lin, est], 0))
	var folha := _pauta(g, 40.0)
	# escolhido
	var nome := LineEdit.new()
	nome.text = e.atual
	nome.max_length = 44
	nome.add_theme_font_size_override("font_size", 22)
	var painel := Ui.coluna([], 4)
	var avalia := func(t: String):
		Ui.limpar(painel)
		var a := Nomes.avalia(m, t, r)
		var mot := Ui.coluna([], 2)
		for q in a.motivos.slice(0, 4): mot.add_child(Pecas.corpo_icone("ok" if q[0] > 0 else "alerta", q[1], Ui.BOM if q[0] > 0 else Ui.MEDIO, 14))
		if a.motivos.is_empty(): mot.add_child(Ui.rot("Título correto, sem nada que salte aos olhos.", 14, Ui.CINZA))
		mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		painel.add_child(Ui.linha([Ui.selo(a.v, 56), Ui.cresce(mot)], 14))
	avalia.call(e.atual)
	nome.text_changed.connect(func(t): e.atual = t; avalia.call(t))
	painel.custom_minimum_size.y = 84
	var usa := Ui.bot("Usar este título", func():
		var t: String = nome.text.strip_edges()
		if t == "": return
		jogo._fecha_camada()
		escolhe.call(t), true)
	var dir := Ui.coluna([folha, Ui.linha([Ui.cresce(nome), usa, Ui.bot("Voltar", jogo._fecha_camada)], 10), painel], 14)
	jogo.janela(Ui.coluna([Ui.linha([Ui.cresce(Ui.tit("Caderno de títulos", 40)), Pecas.tarja(r.genero), Ui.rot(Banco.locacao(r.loc).get("nome", ""), 15, Ui.CINZA)], 12), Ui.linha([esq, dir], 22)], 12), 1010, true)


# ---------------------------------------------------------------- gente

## o: {iso, sexo, epoca, idade, atual}. escolhe(nome, iso).
static func gente(jogo, o: Dictionary, escolhe: Callable) -> void:
	var m: Mundo = jogo.m
	var rng := _sorte()
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 0)
	var vistos := {}
	for i in 60:
		if vistos.size() >= 14: break
		var n := Nomes.personagem(rng, o.iso, o.sexo, o.get("epoca", "atual"), int(o.get("idade", 35)), m.ano())
		if vistos.has(n): continue
		vistos[n] = true
		var lin := Ui.clicavel(_mao(n, 28), func():
			jogo._fecha_camada()
			escolhe.call(n, o.iso), false, 2)
		lin.custom_minimum_size = Vector2(262, 40)
		g.add_child(lin)
	var isos := Banco.paises.keys()
	isos.sort_custom(func(a, b): return Banco.simples(Banco.pais(a)) < Banco.simples(Banco.pais(b)))
	var pais := Ui.opcoes(isos.map(func(i): return Banco.pais(i)), isos.find(o.iso), func(i): o.iso = isos[i]; gente(jogo, o, escolhe))
	var nome := LineEdit.new()
	nome.text = o.get("atual", "")
	nome.max_length = 32
	var usa := Ui.bot("Usar", func():
		var t := nome.text.strip_edges()
		if t == "": return
		jogo._fecha_camada()
		escolhe.call(t, o.iso), true)
	jogo.janela(Ui.coluna([Ui.tit("Nome da personagem", 40),
		Ui.linha([Ui.rot("Nascida em" if o.sexo == "F" else "Nascido em", 15, Ui.CINZA), Bandeira.no(o.iso, 16), Ui.cresce(pais), Ui.bot_ic("dado", func(): gente(jogo, o, escolhe), "", 20, "Outros nomes")], 10),
		_pauta(g, 40.0), Ui.linha([Ui.cresce(nome), usa, Ui.bot("Voltar", jogo._fecha_camada)], 10)], 14), 660, true)
