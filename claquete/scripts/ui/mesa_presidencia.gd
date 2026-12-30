class_name MesaPresidencia
extends Control
## A mesa de quem manda no estúdio, vista de cima: a carta do conselho, o livro-caixa aberto, a bandeja do que espera resposta,
## os recortes de jornal e quatro objetos que levam a outros lugares. O cenário vem pintado (tools/telao/mesa.js); aqui só se escreve nele.

const TINTA := Color("2a211a")
const CINZA := Color("665640")
const CANETA := Color("27406f")
const VERMELHO := Color("a3231c")
const VERDE := Color("2f6b3c")

var jogo
var m: Mundo
var avisos := []                ## [ícone, texto, ação, cor]
var metas := []                 ## [texto, parte cumprida, como está, já valeu]
var _p := {}                    ## peças por nome


static func nova(j, avisos_: Array, metas_: Array) -> MesaPresidencia:
	var x := MesaPresidencia.new()
	x.jogo = j
	x.m = j.m
	x.avisos = avisos_
	x.metas = metas_
	return x


func _ready() -> void:
	if Ui.cel: custom_minimum_size = Vector2(0, 1500)
	else: custom_minimum_size = Vector2(1180, 560)
	clip_contents = true
	add_child(Pecas.arte("mesa", true))
	_p.carta = _carta()
	_p.livro = _livro()
	_p.bandeja = _bandeja()
	_p.recortes = _recortes()
	_p.objetos = [
		Objeto.novo("mesa_pasta", "Abrir diretoria", jogo.ir.bind("diretoria"), "Equipe, reuniões, contratos e o anuário da casa", true),
		Objeto.novo("mesa_quadro", "Minha carreira", jogo.ir.bind("fundador"), "Papéis, convites de fora, agenda e palcos", false, _foto()),
		Objeto.novo("mesa_fone", "Contratar", _diretoria.bind("selecao"), "Entrevistar gente para a equipe"),
		Objeto.novo("mesa_caderno", "Criar filme", _diretoria.bind("ideias"), "Abrir o caderno de ideias")]
	for o in _p.objetos: add_child(o)
	resized.connect(_arruma)
	_arruma()


func _diretoria(aba: String) -> void:
	jogo.estado("diretoria").aba = aba
	jogo.ir("diretoria")


func _peca(n: String, dentro: Rect2, conteudo: Control) -> Control:
	var c := Pecas.pintado(n, dentro, conteudo)
	add_child(c)
	return c


## Divide a mesa: carta, livro e bandeja em cima; objetos e recortes embaixo. O livro nunca estica além da própria forma.
func _arruma() -> void:
	var s := size
	if Ui.cel:
		_arruma_cel(s.x)
		return
	if s.x < 100.0: return
	var pe := clampf(s.y * 0.33, 186.0, 270.0)          # a fileira dos objetos
	var alto := s.y - pe - 10.0
	var a := clampf(s.x * 0.226, 286.0, minf(430.0, alto * 0.86))
	var c := clampf(s.x * 0.285, 350.0, 600.0)
	var livre := s.x - a - c - 36.0
	var b := minf(livre, alto * 1.95)
	var folga := (livre - b) / 4.0                      # tela muito larga: o que sobra vira respiro
	var x := 8.0 + folga
	_poe(_p.carta, Rect2(x, 8, a, alto))
	_p.assina.visible = true
	_p.assina.visible = _p.escrito.get_combined_minimum_size().y <= alto * 0.862      # letra grande: a assinatura cede o lugar
	x += a + 10.0 + folga
	_poe(_p.livro, Rect2(x, 4, b, alto + 6.0))
	x += b + 10.0 + folga
	var gaveta := clampf(150.0 + avisos.size() * 62.0, 210.0, s.y * 0.54)
	_poe(_p.bandeja, Rect2(x, 4, c, gaveta))
	_poe(_p.recortes, Rect2(x + 14.0, gaveta + 14.0, c - 30.0, s.y - gaveta - 26.0))
	var vao: float = (x - 18.0 - folga) / float(_p.objetos.size())
	for i in _p.objetos.size(): _poe(_p.objetos[i], Rect2(12.0 + folga * 0.5 + vao * i, s.y - pe, vao, pe - 8.0))


## No celular a mesa é comprida: bandeja, os quatro objetos, a carta, o livro com uma folha embaixo da outra e o jornal.
var _w := 0.0
func _arruma_cel(w: float) -> void:
	if w < 100.0 or is_equal_approx(w, _w): return
	_w = w
	_empilha_cel()
	for i in 2:                    # o texto só sabe a altura depois de receber a largura
		await get_tree().process_frame
		_empilha_cel()


func _empilha_cel() -> void:
	var w := _w
	var y := 8.0
	var alto := 104.0
	for r in _p.bandeja.find_children("*", "Recado", true, false): alto += maxf(56.0, r.get_combined_minimum_size().y) + 8.0
	if avisos.is_empty(): alto = 150.0
	_poe(_p.bandeja, Rect2(4, y, w - 8, alto))
	y += alto + 12.0
	var cada := (w - 20.0) * 0.5
	for i in 4:
		_poe(_p.objetos[i], Rect2(6 + (cada + 8.0) * (i % 2), y, cada, 146))
		if i % 2 == 1: y += 158.0
	alto = maxf(360.0, _p.escrito.get_combined_minimum_size().y / 0.862 + 8.0)
	_poe(_p.carta, Rect2(10, y, w - 20, alto))
	y += alto + 14.0
	alto = _p.livro.get_combined_minimum_size().y
	_poe(_p.livro, Rect2(10, y, w - 20, alto))
	y += alto + 16.0
	alto = _p.recortes.get_child(0).get_combined_minimum_size().y + 6.0
	_poe(_p.recortes, Rect2(14, y, w - 26, alto))
	y += alto + 18.0
	custom_minimum_size.y = y


static func _poe(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size


# ---------------------------------------------------------------- a carta do conselho

func _carta() -> Control:
	var c := Ui.coluna([], 9)
	var marca := Emblema.ficha(m.estudio.marca if m.estudio.get("marca", {}).get("nome", "") else (m.estudio.get("marca", {}) as Dictionary).merged({"nome": m.estudio.nome}, true), 42)
	marca.size_flags_vertical = SIZE_SHRINK_CENTER
	var nome := Ui.fixa(Ui.tit("O que o conselho espera de %d" % m.ano(), 25), TINTA)
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nome.size_flags_vertical = SIZE_SHRINK_CENTER
	c.add_child(Ui.linha([marca, Ui.cresce(nome)], 11))
	var fio := ColorRect.new()
	fio.color = Color(VERMELHO, 0.55)
	fio.custom_minimum_size.y = 2
	c.add_child(fio)
	for t in metas: c.add_child(Meta.nova(t))
	c.add_child(Ui.espaco())
	var faltam := 52 - posmod(m.semana, 52)
	c.add_child(Pecas.maquina("Balanço em %d semana%s." % [faltam, "" if faltam == 1 else "s"], 14, CINZA))
	var ass := Pecas.fonte(Ui.fixa(Ui.rot("O conselho", 27), CANETA), "Parisienne")
	c.add_child(ass)
	_p.escrito = c
	_p.assina = ass
	return _peca("mesa_carta", Rect2(0.105, 0.062, 0.79, 0.862), c)


## Um pedido do conselho: a caixinha marcada a lápis, o que falta e a barra rabiscada.
class Meta extends HBoxContainer:
	var v := []

	static func nova(v_: Array) -> Meta:
		var x := Meta.new()
		x.v = v_
		x.add_theme_constant_override("separation", 10)
		x.mouse_filter = MOUSE_FILTER_IGNORE
		var cx := Control.new()
		cx.custom_minimum_size = Vector2(22, 22)
		cx.size_flags_vertical = SIZE_SHRINK_BEGIN
		cx.draw.connect(func():
			cx.draw_rect(Rect2(2, 3, 17, 17), Color(TINTA, 0.8), false, 1.8, true)
			if v_[1] >= 1.0: cx.draw_polyline(PackedVector2Array([Vector2(4, 11), Vector2(9, 18), Vector2(23, -2)]), VERMELHO, 3.2, true))
		x.add_child(cx)
		var b := Control.new()
		b.custom_minimum_size.y = 11
		b.draw.connect(func():
			var w := b.size.x
			b.draw_rect(Rect2(0.5, 1.5, w - 1, 8), Color(TINTA, 0.55), false, 1.2)
			var ate: float = (w - 3) * clampf(v_[1], 0.0, 1.0)
			var i := 0.0
			while i < ate:
				b.draw_line(Vector2(1.5 + i, 9), Vector2(1.5 + minf(i + 5.0, ate), 2), Color(VERDE if v_[1] >= 1.0 else CANETA, 0.9), 2.0, true)
				i += 3.2)
		x.add_child(Ui.cresce(Ui.coluna([Pecas.maquina_forte(v_[0], 15, TINTA, true), b, Pecas.maquina(v_[2], 14, CINZA)], 3)))
		return x


# ---------------------------------------------------------------- o livro-caixa

func _livro() -> Control:
	var a := m.resumo_ano(m.ano())
	var h := m.historico.slice(-130)
	var fas: String = Mundo.gente_txt(float(m.estudio.seguidores) / 1e6) if m.estudio.seguidores >= 1000 else str(m.estudio.seguidores)
	var esq := _folha_livro("Caixa", m.dinheiro(m.estudio.caixa), Curva.nova(h.map(func(q): return [int(q.s), float(q.caixa)]), CANETA, m, func(v): return m.dinheiro(v)),
		[["Entrou no ano", m.dinheiro(m.estudio.faturou), VERDE], ["Saiu no ano", m.dinheiro(m.estudio.gastou), VERMELHO], ["Já prometido", m.dinheiro(m.comprometido()), TINTA]], "contas", "Abrir as contas do estúdio")
	var dir := _folha_livro("Prestígio", str(int(m.estudio.prestigio)), Curva.nova(h.map(func(q): return [int(q.s), float(q.prestigio)]), VERMELHO, m, func(v): return str(int(v)), 100.0),
		[["Estreias no ano", str(a.filmes), TINTA], ["Bilheteria no ano", m.dinheiro(a.bilheteria), TINTA], ["Fãs do estúdio", fas, TINTA]], "historia", "Abrir a história do estúdio")
	if Ui.cel:
		for x in [esq, dir]: x.custom_minimum_size.y = 246
		var f := Pecas.folha(Ui.coluna([esq, Pecas.linha_fina(), dir], 6), 10, Color("f6ecd2"))
		add_child(f)
		return f
	var c := Ui.linha([Ui.enche(esq), Ui.enche(dir)], 0)
	c.add_theme_constant_override("separation", 34)
	return _peca("mesa_livro", Rect2(0.052, 0.062, 0.896, 0.868), c)


func _folha_livro(nome: String, valor: String, curva: Control, linhas: Array, aba: String, dica: String) -> Control:
	var c := Ui.coluna([], 2)
	c.add_child(Ui.linha([Ui.cresce(Ui.fixa(Ui.tit(nome, 27), TINTA)), Ui.fixa(Ui.tit(valor, 36), TINTA)], 8))
	c.add_child(Ui.enche(curva))
	for l in linhas: c.add_child(Conta.nova(l[0], l[1], l[2]))
	var b := Pagina.new()
	b.tooltip_text = dica
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.focus_mode = FOCUS_ALL
	b.acao = func(): jogo.tela_no.muda("aba", aba)
	b.set_meta("acao", b.acao)
	b.add_child(Ui.margem(c, 14, 6, 12, 6))
	b.get_child(0).set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	b.get_child(0).mouse_filter = MOUSE_FILTER_IGNORE
	for f in c.find_children("*", "Control", true, false): if not f is Curva: f.mouse_filter = MOUSE_FILTER_IGNORE
	c.mouse_filter = MOUSE_FILTER_IGNORE
	curva.set("pagina", b)
	return b


## Meia folha do livro: clicar abre as contas completas.
class Pagina extends Control:
	var acao: Callable
	var _em := false

	func _ready() -> void:
		mouse_entered.connect(func(): _em = true; queue_redraw())
		mouse_exited.connect(func(): _em = false; queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _gui_input(e: InputEvent) -> void:
		if Ui.tocou(e) or e.is_action_pressed("ui_accept"):
			accept_event()
			Sons.toque("papel")
			acao.call()

	func _draw() -> void:
		if _em: draw_rect(Rect2(Vector2.ZERO, size), Color("fff6dc", 0.4))
		if has_focus(): draw_rect(Rect2(Vector2.ONE * 2, size - Vector2.ONE * 4), Color(CANETA, 0.7), false, 2.0)


## Linha de livro-caixa: nome, pontinhos e o valor no fim da linha.
class Conta extends HBoxContainer:
	static func nova(nome: String, valor: String, cor: Color) -> Conta:
		var x := Conta.new()
		x.add_theme_constant_override("separation", 6)
		var p := Control.new()
		Ui.cresce(p)
		p.custom_minimum_size.x = 8
		p.draw.connect(func():
			var i := 0.0
			while i < p.size.x:
				p.draw_circle(Vector2(i, p.size.y - 7), 0.9, Color(TINTA, 0.5))
				i += 6.0)
		x.add_child(Pecas.maquina(nome, 15, TINTA, false))
		x.add_child(p)
		x.add_child(Pecas.maquina_forte(valor, 16, cor))
		return x


## Curva a bico de pena no papel do livro. O ponto debaixo do mouse conta a data e o valor.
class Curva extends Control:
	var v := []                  ## [[semana, valor], …]
	var cor := CANETA
	var m: Mundo
	var fmt: Callable
	var teto := 0.0
	var pagina: Control
	var _x := -1.0

	static func nova(v_: Array, cor_: Color, m_: Mundo, fmt_: Callable, teto_ := 0.0) -> Curva:
		var c := Curva.new()
		c.v = v_
		c.cor = cor_
		c.m = m_
		c.fmt = fmt_
		c.teto = teto_
		c.custom_minimum_size = Vector2(120, 96)
		c.mouse_filter = MOUSE_FILTER_PASS
		c.mouse_exited.connect(func(): c._x = -1.0; c.queue_redraw())
		return c

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			_x = e.position.x
			queue_redraw()

	func _draw() -> void:
		var f: Font = load("res://assets/fontes/CourierPrime.ttf")
		if v.size() < 3:
			draw_multiline_string(f, Vector2(0, size.y * 0.42), Fala.t("A curva começa depois das primeiras semanas."), HORIZONTAL_ALIGNMENT_LEFT, size.x, 15, -1, CINZA)
			return
		var baixo := 0.0
		var alto := teto
		for q in v:
			baixo = minf(baixo, q[1])
			alto = maxf(alto, q[1])
		if alto <= baixo: alto = baixo + 1.0
		if teto == 0.0: alto += (alto - baixo) * 0.06
		var r := Rect2(2, 20, size.x - 6, size.y - 42)
		var s0: int = v[0][0]
		var s1: int = v[-1][0]
		var px := func(s: float) -> float: return r.position.x + r.size.x * (s - s0) / maxf(1.0, s1 - s0)
		var py := func(y: float) -> float: return r.end.y - r.size.y * (y - baixo) / (alto - baixo)
		# de onde a onde vai a escala, escrito a lápis
		for y in ([baixo, (alto + baixo) * 0.5, alto] if teto > 0.0 else [0.0, alto]):
			var a: float = py.call(y)
			for i in int(r.size.x / 8.0): draw_line(Vector2(r.position.x + i * 8.0, a), Vector2(r.position.x + i * 8.0 + 4.0, a), Color(TINTA, 0.28), 1.0)
			draw_string(f, Vector2(r.position.x, a - 4.0), Fala.t(fmt.call(y)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CINZA)
		# virada de ano
		for ano in range(int(ceilf(s0 / 52.0)), int(s1 / 52.0) + 1):
			var a: float = px.call(ano * 52.0)
			if a > r.end.x - 26.0: continue
			draw_line(Vector2(a, r.position.y), Vector2(a, r.end.y), Color(TINTA, 0.16), 1.0)
			draw_string(f, Vector2(a + 3.0, r.end.y + 16.0), str(m.ano0 + ano), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CINZA)
		var pts := PackedVector2Array()
		for q in v: pts.append(Vector2(px.call(float(q[0])), py.call(float(q[1]))))
		var zero: float = py.call(maxf(0.0, baixo))
		# hachura de lápis entre a curva e o zero
		var i := 0
		var x := r.position.x
		while x < r.end.x:
			while i < pts.size() - 2 and pts[i + 1].x < x: i += 1
			var t := clampf((x - pts[i].x) / maxf(0.001, pts[i + 1].x - pts[i].x), 0.0, 1.0)
			var y := lerpf(pts[i].y, pts[i + 1].y, t)
			draw_line(Vector2(x, y), Vector2(x - 3.0, zero), Color(cor if y <= zero else VERMELHO, 0.2), 1.1, true)
			x += 5.0
		draw_polyline(pts, Color(cor, 0.35), 4.2, true)
		draw_polyline(pts, cor, 2.2, true)
		draw_circle(pts[-1], 4.2, cor, true, -1.0, true)
		if _x < 0.0: return
		var k := 0
		for j in pts.size(): if absf(pts[j].x - _x) < absf(pts[k].x - _x): k = j
		var txt: String = "%s: %s" % [m.data_curta(v[k][0]), fmt.call(v[k][1])]
		var forte: Font = load("res://assets/fontes/CourierPrimeBold.ttf")
		var l := forte.get_string_size(Fala.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var ox := clampf(pts[k].x - l * 0.5, 2.0, size.x - l - 8.0)
		var oy := pts[k].y - 32.0 if pts[k].y > 44.0 else pts[k].y + 14.0
		draw_line(Vector2(pts[k].x, r.position.y), Vector2(pts[k].x, r.end.y), Color(TINTA, 0.4), 1.0)
		draw_circle(pts[k], 5.0, Color("fffaf0"), true, -1.0, true)
		draw_circle(pts[k], 5.0, cor, false, 2.0, true)
		draw_rect(Rect2(ox - 6, oy, l + 12, 21), TINTA)
		draw_string(forte, Vector2(ox, oy + 15), Fala.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fff6dc"))


# ---------------------------------------------------------------- a bandeja

func _bandeja() -> Control:
	var l := Ui.coluna([], 7)
	for i in avisos.size(): l.add_child(Recado.novo(avisos[i], i))
	if avisos.is_empty():
		var ok := Ui.coluna([Ui.ao_lado(Ui.fixa(Ui.tit("Bandeja vazia", 30), Color("ffe6b8")), HORIZONTAL_ALIGNMENT_CENTER), Ui.ao_lado(Ui.fixa(Ui.rot("Nada parado na sua mesa.", 16), Color("f0d9b4")), HORIZONTAL_ALIGNMENT_CENTER)], 2)
		ok.alignment = BoxContainer.ALIGNMENT_CENTER
		return _peca("mesa_bandeja", Rect2(0.07, 0.08, 0.86, 0.82), ok)
	var cab := Ui.linha([Ui.cresce(Ui.fixa(Ui.tit("Esperando você", 25), Color("ffe6b8"))), Ui.fixa(Ui.rot("%d recado%s" % [avisos.size(), "" if avisos.size() == 1 else "s"], 14), Color("f0d9b4"))], 8)
	return _peca("mesa_bandeja", Rect2(0.072, 0.062, 0.856, 0.845), Ui.coluna([cab, Ui.enche(Tela.rola("mesa2", l))], 5))


## Um recado na bandeja: papel de recado com a aba da cor da urgência. O mouse puxa o papel para fora.
class Recado extends PanelContainer:
	const PAPEIS := [Color("f8f0dc"), Color("e6eef0"), Color("f6e6e0"), Color("ebf0de")]
	var v := []
	var _s: StyleBoxFlat

	static func novo(v_: Array, i: int) -> Recado:
		var x := Recado.new()
		x.v = v_
		x._s = Ui.caixa(PAPEIS[i % PAPEIS.size()], 2, 0)
		x._s.border_color = (v_[3] as Color).darkened(0.25)
		x._s.border_width_left = 7
		x._s.content_margin_left = 16; x._s.content_margin_right = 10; x._s.content_margin_top = 8; x._s.content_margin_bottom = 8
		x._s.shadow_color = Color(0, 0, 0, 0.5)
		x._s.shadow_size = 4
		x._s.shadow_offset = Vector2(2, 3)
		x.add_theme_stylebox_override("panel", x._s)
		var ic := TextureRect.new()
		ic.texture = Icone.tex(v_[0], 24, TINTA)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(26, 26)
		var seta := TextureRect.new()
		seta.texture = Icone.tex("avante", 16, CINZA)
		seta.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		var l := Ui.linha([ic, Ui.cresce(Ui.fixa(Ui.rot(v_[1], 15, TINTA, false, true), TINTA)), seta], 10)
		x.add_child(l)
		Ui._soltar(l)
		x.focus_mode = FOCUS_ALL
		x.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		x.set_meta("acao", v_[2])
		x.mouse_entered.connect(x._puxa.bind(true))
		x.mouse_exited.connect(x._puxa.bind(false))
		x.focus_entered.connect(x._puxa.bind(true))
		x.focus_exited.connect(x._puxa.bind(false))
		return x

	func _puxa(sim: bool) -> void:
		_s.border_width_left = 14 if sim else 7
		_s.content_margin_left = 23 if sim else 16
		_s.shadow_size = 8 if sim else 4

	func _gui_input(e: InputEvent) -> void:
		if Ui.tocou(e) or e.is_action_pressed("ui_accept"):
			accept_event()
			Sons.toque("papel")
			v[2].call()


# ---------------------------------------------------------------- os recortes

func _recortes() -> Control:
	var fora := Control.new()
	fora.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fora)
	fora.draw.connect(func():       # o recorte velho que aparece por baixo
		fora.draw_set_transform(Vector2(6, 10), 0.02)
		fora.draw_rect(Rect2(-6, 6, fora.size.x + 4, fora.size.y - 14), Color("120804", 0.35))
		fora.draw_rect(Rect2(-8, 0, fora.size.x + 4, fora.size.y - 14), Color("cdbf9d"))
		fora.draw_set_transform(Vector2.ZERO))
	var l := Ui.coluna([], 7)
	var ns := m.noticias.filter(func(x): return x.tipo in ["estudio", "conquista", "producao", "premio"]).slice(0, 6 if Ui.cel else 12)
	for i in ns.size():
		var t := Ui.fixa(Ui.rot(ns[i].txt, 19 if i == 0 else 15, TINTA, false, true), TINTA)
		if i == 0:
			Pecas.fonte(t, "PlayfairDisplay")
			t.add_theme_constant_override("line_spacing", -4)
			l.add_child(t)
			continue
		if i > 0:
			var fio := ColorRect.new()
			fio.color = Color(TINTA, 0.25)
			fio.custom_minimum_size.y = 1
			l.add_child(fio)
		var d := Ui.fixa(Ui.rot(m.data_curta(ns[i].s).left(-5), 13, CINZA, true), CINZA)
		d.size_flags_vertical = SIZE_SHRINK_BEGIN
		l.add_child(Ui.linha([Ui.larg(d, 50), Ui.cresce(t)], 8))
	if ns.is_empty(): l.add_child(Ui.fixa(Ui.rot("O estúdio ainda não virou notícia.", 15, CINZA, false, true), CINZA))
	var cab := PanelContainer.new()
	cab.add_theme_stylebox_override("panel", _tarja())
	cab.add_child(Ui.linha([Ui.cresce(Ui.fixa(Ui.tit("Últimas do estúdio", 21), Color("f6eeda"))), Ui.fixa(Ui.rot(m.data_curta(m.semana), 13), Color("dccfb0"))], 8))
	var p := Pecas.folha(Ui.coluna([cab, Ui.enche(Tela.rola("mesa", l))], 8), 12, Color("efe6cf"))
	fora.add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return fora


static func _tarja() -> StyleBoxFlat:
	var s := Ui.caixa(TINTA, 0, 0)
	s.content_margin_left = 9; s.content_margin_right = 9; s.content_margin_top = 0; s.content_margin_bottom = 1
	return s


# ---------------------------------------------------------------- os objetos

func _foto() -> Control:
	if m.fundador.is_empty():        # sem fundador criado, o porta-retrato guarda a marca da casa
		var d: Dictionary = m.estudio.get("marca", {})
		return Emblema.placa(d if d.get("nome", "") else d.merged({"nome": m.estudio.nome}, true), Vector2(100, 100), 0)
	return Retrato.novo(m, Fundador.ID, 170.0, 208.0)


## Um objeto pintado com a plaquinha embaixo. Chegar perto levanta o objeto da mesa.
class Objeto extends Control:
	const MOLDURA := Rect2(46, 42, 328, 388)     ## onde a foto aparece no porta-retrato pintado (420 por 480)
	var _t: TextureRect
	var _b: Button
	var _foto: Control
	var _g: Control

	static func novo(arte: String, nome: String, acao: Callable, dica: String, principal := false, foto: Control = null) -> Objeto:
		var x := Objeto.new()
		x.mouse_filter = MOUSE_FILTER_IGNORE
		x._g = Control.new()
		x._g.mouse_filter = MOUSE_FILTER_STOP
		x._g.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		x._g.tooltip_text = dica
		x._g.gui_input.connect(func(e):
			if Ui.tocou(e):
				x._g.accept_event()
				acao.call())
		x.add_child(x._g)
		if foto:
			x._foto = foto
			x._g.add_child(foto)
			foto.rotation = 0.045
		x._t = TextureRect.new()
		x._t.texture = Telao.pintura(arte, true)
		x._t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		x._t.stretch_mode = TextureRect.STRETCH_SCALE
		x._t.mouse_filter = MOUSE_FILTER_IGNORE
		x._g.add_child(x._t)
		x._b = Ui.bot(nome, acao, principal)
		x._b.tooltip_text = dica
		x.add_child(x._b)
		for c in [x._g, x._b]:
			c.mouse_entered.connect(x._ergue.bind(true))
			c.mouse_exited.connect(x._ergue.bind(false))
		x._b.focus_entered.connect(x._ergue.bind(true))
		x._b.focus_exited.connect(x._ergue.bind(false))
		x.resized.connect(x._arruma)
		return x

	func _arruma() -> void:
		var bs := _b.get_combined_minimum_size()
		_b.size = bs
		_b.position = Vector2((size.x - bs.x) * 0.5, size.y - bs.y - 2)
		var cabe := Vector2(size.x - 6.0, size.y - bs.y - 2.0)
		var tx := _t.texture.get_size() if _t.texture and _t.texture.get_width() > 8 else Vector2(560, 420)
		var k := minf(cabe.x / tx.x, cabe.y / tx.y)
		_g.size = tx * k
		_g.position = Vector2((size.x - _g.size.x) * 0.5, maxf(0.0, cabe.y - _g.size.y) * 0.5)
		_g.pivot_offset = _g.size * 0.5
		_t.size = _g.size
		if _foto:
			_foto.custom_minimum_size = Vector2.ZERO
			_foto.size = Vector2(268, 328) * k
			_foto.pivot_offset = _foto.size * 0.5
			_foto.position = Vector2(210, 236) * k - _foto.size * 0.5

	func _ergue(sim: bool) -> void:
		if not is_inside_tree(): return
		var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(_g, "scale", Vector2.ONE * (1.05 if sim else 1.0), 0.01 if Ui.calmo else 0.16)
