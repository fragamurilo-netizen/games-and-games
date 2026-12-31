class_name Carreteis
extends Control
## Menu do lado: cada etapa do estúdio é um carretel de filme. Os carretéis giram enquanto o tempo corre; o ponteiro em cima
## de um deles puxa a película com os lugares daquela etapa. Clique para deixar a película aberta, Esc para recolher.

const LARGO := 92.0            ## largura da faixa
const PASSO := 97.0            ## altura de cada carretel com o nome
const RAIO := 29.0
const EIXO := 49.0             ## centro dos carretéis, para sobrar lugar para a fita que os liga
const ETAPAS := [["Estúdio", "casa", Color("e3b04b")], ["Gente", "pessoas", Color("b79af0")], ["Criar", "claquete", Color("35b3a4")], ["Lançar", "bilhete", Color("e0506a")], ["Mundo", "globo", Color("6aa7e0")]]
const N := 5                   ## quantas etapas; a Central vem depois delas
const VOLTAS := [0.0, 0.55, 1.5, 3.6]      ## radianos por segundo em cada velocidade do jogo

var jogo
var rolos: Array[Rolo] = []
var fita: Fita
var presa := false             ## aberta por clique: só fecha com outro clique ou Esc
var _pai: Control              ## a moldura, onde a película aparece por baixo da faixa
var _giro := 0.0
var _vel := 0.0
var _quer := -1
var _conta := 0.0


static func novo(j, pai: Control) -> Carreteis:
	var c := Carreteis.new()
	c.jogo = j
	c._pai = pai
	c.custom_minimum_size.x = LARGO
	c.mouse_filter = MOUSE_FILTER_PASS
	return c


func _ready() -> void:
	for i in N + 2:
		var r := Rolo.novo(self, i - 1)
		add_child(r)
		rolos.append(r)
	resized.connect(_arruma)
	_arruma()
	atualiza()


## Lote em cima, as etapas no meio e a Central no pé.
func _arruma() -> void:
	var folga := minf(PASSO, (size.y - 16.0) / float(N + 2))
	for i in rolos.size():
		rolos[i].position = Vector2(0, 8.0 + i * folga) if i < N + 1 else Vector2(0, maxf(8.0 + (N + 1) * folga, size.y - folga - 4.0))
		rolos[i].size = Vector2(LARGO, folga)
	queue_redraw()


func atualiza() -> void:
	var av := Assistente.avisos(jogo.m)
	for r in rolos: r.conta(av)
	if is_instance_valid(fita): fita.conta(av)


func _process(dt: float) -> void:
	var alvo: float = 0.0 if Ui.calmo else VOLTAS[clampi(jogo.veloc, 0, 3)]
	_vel = lerpf(_vel, alvo, 1.0 - exp(-dt * 3.0))
	if _vel > 0.004:
		_giro += _vel * dt
		queue_redraw()
		for r in rolos: r.queue_redraw()
	_ponteiro(dt)


## Abre depois de um instante parado em cima, para a película não pular quando o ponteiro só passa. Fecha com folga.
func _ponteiro(dt: float) -> void:
	if not is_visible_in_tree() or jogo.camada.visible: return
	var p := get_global_mouse_position()
	var em := -1
	for r in rolos: if r.etapa >= 0 and r.etapa < N and r.get_global_rect().has_point(p) and r._perto: em = r.etapa
	var aberta := fita.etapa if is_instance_valid(fita) else -1
	if em >= 0 and em != aberta and not presa:
		if _quer != em:
			_quer = em
			_conta = 0.0
		_conta += dt
		if _conta > (0.13 if aberta >= 0 else 0.10): abre(em)
		return
	_quer = -1
	if aberta < 0 or presa: return
	if em == aberta or fita.get_global_rect().grow(14).has_point(p) or fita.tem_foco():
		_conta = 0.0
		return
	_conta += dt
	if _conta > 0.34: fecha()


func abre(etapa: int, prende := false) -> void:
	if is_instance_valid(fita) and fita.etapa == etapa:
		presa = prende or presa
		return
	if is_instance_valid(fita): fita.recolhe()
	_conta = 0.0
	presa = prende
	fita = Fita.nova(jogo, etapa)
	_pai.add_child(fita)
	_pai.move_child(fita, _pai.menu.get_index())
	var r := rolos[etapa + 1]
	fita.solta(LARGO, r.get_global_rect().get_center().y - _pai.global_position.y - 6.0, Hud.ALTO + 8.0, _pai.size.y - 8.0)
	Sons.toque("pelicula")
	if not Ui.calmo: create_tween().tween_property(self, "_giro", _giro + 2.6, 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	for x in rolos: x.queue_redraw()


## Recolhe a película. Devolve se havia uma aberta.
func fecha() -> bool:
	if not is_instance_valid(fita): return false
	fita.recolhe()
	fita = null
	presa = false
	_conta = 0.0
	for x in rolos: x.queue_redraw()
	return true


func _input(e: InputEvent) -> void:
	if presa and e is InputEventMouseButton and e.pressed and is_instance_valid(fita):
		if not fita.get_global_rect().has_point(e.global_position) and not get_global_rect().has_point(e.global_position): fecha()


## A fita que passa por todos os carretéis, como no caminho do projetor.
func _draw() -> void:
	if rolos.is_empty(): return
	var a := rolos[0].position.y + RAIO
	var b := rolos[-1].position.y + RAIO
	var x := EIXO - RAIO - 7.0
	draw_rect(Rect2(x, a, 11, b - a), Color("120d11"))
	draw_line(Vector2(x, a), Vector2(x, b), Color(1, 1, 1, 0.10), 1.0)
	var y := a + fposmod(_giro * RAIO, 9.0)
	while y < b - 4:
		draw_rect(Rect2(x + 2.0, y, 3.0, 4.5), Color(0.86, 0.82, 0.74, 0.5))
		y += 9.0


# ---------------------------------------------------------------- um carretel

class Rolo extends Control:
	var dono: Carreteis
	var etapa := -1            ## -1 é o lote; N é a Central
	var espera := 0
	var _luz := 0.0
	var _alvo := 0.0
	var _perto := false
	var _tex: Texture2D

	static func novo(dono_: Carreteis, i: int) -> Rolo:
		var r := Rolo.new()
		r.dono = dono_
		r.etapa = i
		r.focus_mode = FOCUS_ALL
		r.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		r.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		r.tooltip_text = "Voltar para o lote do estúdio" if i < 0 else ("Todos os lugares numa tela só (M)" if i == N else "")
		if i < 0:
			r._tex = Telao.mini("portao")
			r._tex.changed.connect(r.queue_redraw)
		return r

	func _ready() -> void:
		mouse_entered.connect(func(): _perto = true; _acende(true))
		mouse_exited.connect(func(): _perto = false; _acende(false))
		focus_entered.connect(_acende.bind(true))
		focus_exited.connect(_acende.bind(false))
		set_process(false)

	func nome() -> String:
		return "Lote" if etapa < 0 else ("Central" if etapa == N else ETAPAS[etapa][0])

	func cor() -> Color:
		return Ui.AMARELO if etapa < 0 or etapa == N else ETAPAS[etapa][2]

	func ativo() -> bool:
		if etapa < 0: return dono.jogo.local == ""
		return etapa < N and dono.jogo.local in dono.jogo.GRUPOS[etapa][1]

	func conta(av: Dictionary) -> void:
		espera = 0
		if etapa >= 0 and etapa < N: for k in dono.jogo.GRUPOS[etapa][1]: espera += int(av.get(k, 0))
		queue_redraw()

	func _acende(liga: bool) -> void:
		_alvo = 1.0 if liga or has_focus() else 0.0
		if liga: Sons.toque("passa")
		if Ui.calmo: _luz = _alvo
		set_process(true)

	func _process(dt: float) -> void:
		_luz = move_toward(_luz, _alvo, dt * 6.0)
		queue_redraw()
		if _luz == _alvo: set_process(false)

	func aciona(teclado := false) -> void:
		Sons.toque("entra")
		if etapa < 0:
			dono.fecha()
			dono.jogo.fechar()
		elif etapa == N:
			dono.fecha()
			dono.jogo.central()
		elif dono.presa and is_instance_valid(dono.fita) and dono.fita.etapa == etapa: dono.fecha()
		else:
			dono.presa = false
			dono.abre(etapa, true)
			if teclado: dono.fita.foca()

	func _gui_input(e: InputEvent) -> void:
		if Ui.tocou(e):
			accept_event()
			aciona()
		elif e.is_action_pressed("ui_accept") or (e.is_action_pressed("ui_right") and etapa >= 0 and etapa < N):
			accept_event()
			aciona(true)

	func _draw() -> void:
		var c := Vector2(EIXO, RAIO + 5.0)
		var sim := ativo()
		var solto := is_instance_valid(dono.fita) and dono.fita.etapa == etapa
		var q := RAIO * (1.0 + 0.06 * _luz)
		var k := cor()
		if sim: # luz da etapa em que a pessoa está
			var w := size.x
			draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, size.y - 4), Vector2(0, size.y - 4)]), PackedColorArray([Color(k, 0.34), Color(k, 0.02), Color(k, 0.02), Color(k, 0.34)]))
			draw_rect(Rect2(0, 6, 4, size.y - 16), Ui.sobre_painel(k))
		draw_circle(c + Vector2(0, 2.5), q + 1.5, Color(0, 0, 0, 0.38), true, -1.0, true)
		if etapa < 0: _porta(c, q, sim)
		elif etapa == N: _central(c, q)
		else: _carretel(c, q, k, sim or solto)
		var f: Font = Ui.forte
		draw_string(f, Vector2(4, c.y + RAIO + 21.0), Fala.t(nome()), HORIZONTAL_ALIGNMENT_CENTER, size.x + 2, 14, Ui.TINTA if sim or _luz > 0.4 or solto else Ui.CINZA)
		if espera > 0:
			var t := str(espera)
			var tw := maxf(21.0, f.get_string_size(Fala.t(t), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 12.0)
			var b := Rect2(c.x + 13.0, c.y - q - 3.0, tw, 21.0)
			draw_style_box(QuadroLugar._bola(), b)
			draw_string(f, Vector2(b.position.x, b.position.y + 15.5), Fala.t(t), HORIZONTAL_ALIGNMENT_CENTER, tw, 13, Ui.ESCURO)

	## Aro de metal, película enrolada, cinco janelas e o miolo com o desenho da etapa, que não gira.
	func _carretel(c: Vector2, q: float, k: Color, aceso: bool) -> void:
		draw_circle(c, q, Color("8f8a94").lerp(k.lightened(0.35), 0.55 if aceso else 0.18 * _luz), true, -1.0, true)
		draw_circle(c, q - 2.2, Color("2a2029"), true, -1.0, true)
		for i in 3: draw_arc(c, q - 4.0 - i * 1.5, 0.0, TAU, 40, Color("4b3a35").lightened(0.05 * i), 0.8, true)
		draw_circle(c, q - 8.0, Color("6d6773").lerp(Color("9c95a3"), _luz * 0.6), true, -1.0, true)
		draw_arc(c, q - 8.0, PI * 1.05, PI * 1.75, 20, Color(1, 1, 1, 0.42), 1.4, true)
		for i in 5:
			var a := dono._giro + TAU * i / 5.0 - PI * 0.5
			var o := c + Vector2.from_angle(a) * (q - 12.4)
			draw_circle(o, 4.6, Color("1a1218"), true, -1.0, true)
			draw_arc(o, 4.6, a + PI * 0.3, a + PI * 1.0, 8, Color(1, 1, 1, 0.20), 1.0, true)
		draw_circle(c, 12.6, Color("1a1218"), true, -1.0, true)
		draw_circle(c, 11.4, k.darkened(0.05) if aceso or _luz > 0.3 else k.darkened(0.28), true, -1.0, true)
		draw_texture_rect(Icone.tex(ETAPAS[etapa][1], 15, Color("1c1218")), Rect2(c - Vector2(7.5, 7.5), Vector2(15, 15)), false)

	## O portão do estúdio numa janela redonda.
	func _porta(c: Vector2, q: float, sim: bool) -> void:
		draw_circle(c, q, Ui.AMARELO if sim else Color("8f8a94").lerp(Ui.AMARELO, _luz), true, -1.0, true)
		if _tex == null or _tex.get_size().x < 20: return
		var v := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in 40:
			var d := Vector2.from_angle(TAU * i / 40.0)
			v.append(c + d * (q - 2.6))
			uv.append(Vector2(0.5, 0.52) + d * Vector2(0.5 * 9.0 / 16.0, 0.5) * 0.94)
		draw_colored_polygon(v, Color.WHITE if sim or _luz > 0.3 else Color(0.8, 0.8, 0.8), uv, _tex)
		draw_arc(c, q - 2.6, 0, TAU, 40, Color(0, 0, 0, 0.35), 1.2, true)

	## Doze quadrinhos: todos os lugares de uma vez.
	func _central(c: Vector2, q: float) -> void:
		draw_circle(c, q, Color("8f8a94").lerp(Ui.AMARELO, _luz), true, -1.0, true)
		draw_circle(c, q - 2.4, Color("221a22"), true, -1.0, true)
		for y in 3:
			for x in 3:
				var i := y * 3 + x
				var k: Color = ETAPAS[i % N][2]
				draw_rect(Rect2(c + Vector2(x * 11.0 - 15.5, y * 9.0 - 12.5), Vector2(9, 7)), k if _luz > 0.3 else k.darkened(0.12))


# ---------------------------------------------------------------- a película

class Fita extends Control:
	const Q := 208.0           ## largura de cada quadro
	const VAO := 10.0
	const GUIA := 46.0         ## ponta da película, com o nome da etapa
	const FURO := 17.0
	var jogo
	var etapa := 0
	var quadros: Array[QuadroLugar] = []
	var _col := 4
	var _fil := 1
	var _saindo := false

	static func nova(j, i: int) -> Fita:
		var f := Fita.new()
		f.jogo = j
		f.etapa = i
		var ks: Array = j.GRUPOS[i][1]
		f._col = 3 if ks.size() in [3, 5, 6] else 4
		f._fil = ceili(ks.size() / float(f._col))
		var av := Assistente.avisos(j.m)
		for n in ks.size():
			var q := QuadroLugar.novo(j, ks[n], Q)
			q.conta(av)
			q.position = Vector2(GUIA + VAO + (n % f._col) * (Q + VAO), f._linha(n / f._col) + FURO)
			q.size = q.custom_minimum_size
			f.add_child(q)
			f.quadros.append(q)
		f.size = Vector2(GUIA + VAO + f._col * (Q + VAO) + 6.0, f._linha(f._fil) - 4.0)
		f.mouse_filter = MOUSE_FILTER_STOP
		return f

	func _alto() -> float: return roundf(Q * 9.0 / 16.0) + 46.0 + FURO * 2.0
	func _linha(n: int) -> float: return n * (_alto() + 4.0)

	func conta(av: Dictionary) -> void:
		for q in quadros: q.conta(av)

	func foca() -> void: quadros[0].grab_focus()

	func tem_foco() -> bool:
		return quadros.any(func(q): return q.has_focus())

	## Sai de trás da faixa, na altura do carretel, sem passar das bordas da tela.
	func solta(x: float, centro: float, topo: float, pe: float) -> void:
		position = Vector2(x, clampf(centro - _alto() * 0.5, topo, maxf(topo, pe - size.y)))
		if Ui.calmo: return
		position.x = x - size.x
		create_tween().tween_property(self, "position:x", x, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func recolhe() -> void:
		if _saindo: return
		_saindo = true
		mouse_filter = MOUSE_FILTER_IGNORE
		for q in quadros: q.mouse_filter = MOUSE_FILTER_IGNORE; q.focus_mode = FOCUS_NONE
		if Ui.calmo:
			queue_free()
			return
		var t := create_tween()
		t.tween_property(self, "position:x", LARGO - size.x, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(queue_free)

	func _draw() -> void:
		var k: Color = ETAPAS[etapa][2]
		for i in 10: draw_rect(Rect2(Vector2(-20, 0), size + Vector2(20, 0)).grow(i * 2.4), Color(0, 0, 0, 0.030))
		for n in _fil:
			var y := _linha(n)
			var h := _alto()
			draw_rect(Rect2(-20, y, size.x + 20, h), Color("1d151a"))
			draw_rect(Rect2(-20, y, size.x + 20, 1.0), Color(1, 1, 1, 0.13))
			draw_rect(Rect2(-20, y + h - 1.0, size.x + 20, 1.0), Color(1, 1, 1, 0.07))
			var x := 8.0
			var i := 0
			while x < size.x - 12:
				for z in [y + 4.5, y + h - 12.5]: draw_style_box(Hud._furo(), Rect2(x, z, 12, 8))
				x += 24.0
				i += 1
			for j in _col:   # marcas de borda, como em rolo de verdade
				draw_string(Ui.miudo, Vector2(GUIA + VAO + j * (Q + VAO) + Q - 38.0, y + h - 14.0), Fala.t("%d%s" % [etapa * 8 + n * _col + j + 1, "A" if j % 2 else ""]), HORIZONTAL_ALIGNMENT_RIGHT, 34, 10, Color("d99a2b", 0.0))
		# a ponta colorida da película, com o nome da etapa de pé
		draw_rect(Rect2(-20, FURO, GUIA + 14.0, size.y - FURO * 2.0), k.darkened(0.12))
		draw_rect(Rect2(GUIA - 9.0, FURO, 3.0, size.y - FURO * 2.0), Color(1, 1, 1, 0.35))
		draw_set_transform(Vector2(GUIA - 17.0, size.y * 0.5), -PI * 0.5)
		var t: String = ETAPAS[etapa][0].to_upper()
		var w := Ui.titulo.get_string_size(Fala.t(t), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string(Ui.titulo, Vector2(-w * 0.5, 0), Fala.t(t), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("1c1218"))
		draw_set_transform(Vector2.ZERO)
