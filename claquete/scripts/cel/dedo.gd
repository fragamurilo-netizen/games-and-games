class_name Dedo
extends CanvasLayer
## O dedo do celular, num lugar só. Arrastar rola a lista mais próxima mesmo quando começa em cima de um botão, solta com embalo e
## nunca vale como clique. Segurar parado mostra a explicação que no computador aparece embaixo do mouse.

const FREIO := 4.2           ## quanto o embalo perde por segundo
static var preso := false    ## a peça tocada quer o arrasto para ela: marca quem segura um fader, um título da capa

var _p0 := Vector2.ZERO
var _ant := Vector2.ZERO
var _baixo := false
var _rola: ScrollContainer
var _deitado := false
var _engole := false         ## o resto deste toque já foi usado
var _cancela := false
var _peca: Control
var _valor := 0.0
var _foco: Control
var _vel := 0.0
var _quando := 0
var _resto := 0.0
var _t := 0.0
var _balao: PanelContainer


static func liga(dono: Node) -> Dedo:
	ProjectSettings.set_setting("gui/common/default_scroll_deadzone", 1000000)   # a rolagem de fábrica para nos botões; quem rola é daqui
	var d := Dedo.new()
	d.layer = 120
	d.name = "Dedo"
	dono.get_window().add_child.call_deferred(d)
	dono.get_window().move_child.call_deferred(d, 0)   # quem procura o jogo pega o último filho da raiz
	dono.get_tree().node_added.connect(func(n): if n is OptionButton or n is MenuButton: _lista(n))
	return d


## A lista que o Godot abriria embaixo do botão vira uma folha, com linhas do tamanho do dedo e busca quando é comprida.
static func _lista(b: Button) -> void:
	if b.has_meta("cel_lista"): return
	b.set_meta("cel_lista", true)
	b.button_mask = 0
	b.gui_input.connect(func(e): if Ui.tocou(e) and not b.disabled: _abre_lista(b))


static func _abre_lista(b: Button) -> void:
	var pop: PopupMenu = b.get_popup()
	pop.about_to_popup.emit()
	var jogo: Node = b.get_tree().root.get_child(-1)
	var linhas := []
	var l := Ui.coluna([], 4)
	var c := Ui.coluna([l], 10)
	var folha := {}
	var n: int = pop.item_count
	var marcada: Control = null
	for i in n:
		if pop.is_item_separator(i):
			if pop.get_item_text(i): l.add_child(Ui.margem(Ui.rot(pop.get_item_text(i), 14, Ui.CINZA, true), 6, 8, 0, 2))
			continue
		var sim: bool = b is OptionButton and b.selected == i
		var p := Ui.linha([Ui.cresce(Ui.rot(pop.get_item_text(i), 17, Ui.APAGADO if pop.is_item_disabled(i) else Ui.TINTA, sim, true))], 11)
		if pop.get_item_icon(i):
			var im := TextureRect.new()
			im.texture = pop.get_item_icon(i)
			im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			im.custom_minimum_size = Vector2(26, 20)
			p.add_child(im)
			p.move_child(im, 0)
		if sim: p.add_child(Icone.no("ok", 18, Ui.sobre_painel(Ui.destaque)))
		var escolhe := func():
			if pop.is_item_disabled(i): return
			folha.f.fecha()
			if not is_instance_valid(b): return
			if b is OptionButton:
				if b.selected == i: return
				b.select(i)
				b.item_selected.emit(i)
			else:
				pop.id_pressed.emit(pop.get_item_id(i))
				pop.index_pressed.emit(i)
		var x := Ui.clicavel(p, escolhe, sim, 11, Color(Ui.PAINEL2, 0.55))
		if sim: marcada = x
		linhas.append([x, Banco.simples(pop.get_item_text(i))])
		l.add_child(x)
	if linhas.size() > 14:
		var q := LineEdit.new()
		q.placeholder_text = "Procurar"
		q.clear_button_enabled = true
		q.text_changed.connect(func(t):
			var s := Banco.simples(t.strip_edges())
			for x in linhas: x[0].visible = s == "" or x[1].contains(s))
		c.add_child(q)
		c.move_child(q, 0)
	folha.f = FolhaCel.sobre(jogo, jogo, Ui.de_dedo(b.tooltip_text) if b.tooltip_text != "" and b.tooltip_text.length() < 42 else "Escolha", c)
	Cel.treme(8)
	if marcada:
		for i in 2: await b.get_tree().process_frame
		if is_instance_valid(marcada) and is_instance_valid(folha.f): folha.f._rola.scroll_vertical = maxi(0, int(marcada.position.y - 160))


func _input(e: InputEvent) -> void:
	if _cancela: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _aperta(e.position)
		else: _larga()
		if _engole: get_viewport().set_input_as_handled()
		if not e.pressed: _engole = false
	elif e is InputEventMouseMotion and _baixo:
		_anda(e.position)
		if _engole: get_viewport().set_input_as_handled()


func _aperta(p: Vector2) -> void:
	_engole = absf(_vel) > 90.0     # tocar numa lista correndo só a faz parar
	_vel = 0.0
	_baixo = true
	_rola = null
	_t = 0.0
	_p0 = p
	_ant = p
	preso = false
	Cel.segurou = false
	_peca = em(get_window(), p)
	_valor = _peca.value if _peca is Range else 0.0
	_foco = get_viewport().gui_get_focus_owner()


func _anda(p: Vector2) -> void:
	if _rola == null and not _engole and not preso and p.distance_to(_p0) > Cel.FOLGA:
		var d := (p - _p0).abs()
		_deitado = d.x > d.y
		if not (_deitado and _peca is Slider):
			_rola = _quem_rola(_peca, _deitado)
			if _rola:
				if _peca is Range: _peca.value = _valor
				_solta_peca()
				if (_peca is LineEdit or _peca is TextEdit) and _foco != _peca: _peca.release_focus()
				_engole = true
				_ant = p
				_quando = Time.get_ticks_usec()
				_resto = 0.0
	if _rola and is_instance_valid(_rola):
		var v := _ant.x - p.x if _deitado else _ant.y - p.y
		var agora := Time.get_ticks_usec()
		var dt := maxf(0.001, (agora - _quando) / 1000000.0)
		_vel = lerpf(_vel, v / dt, clampf(dt * 18.0, 0.12, 0.8))
		_quando = agora
		_corre(v)
	_ant = p


func _larga() -> void:
	_baixo = false
	if _balao: _balao.visible = false
	if Time.get_ticks_usec() - _quando > 90000: _vel = 0.0
	if not _rola: _vel = 0.0
	_vel = clampf(_vel, -4200.0, 4200.0)


func _corre(v: float) -> void:
	_resto += v
	var n := int(_resto)
	_resto -= n
	if _deitado: _rola.scroll_horizontal += n
	else: _rola.scroll_vertical += n


func _process(dt: float) -> void:
	if _baixo:
		_t += dt
		if _t > Cel.SEGURA and not _engole and not preso and _ant.distance_to(_p0) < 8.0: _explica()
		return
	if absf(_vel) < 12.0 or not is_instance_valid(_rola):
		_vel = 0.0
		return
	var antes := _rola.scroll_horizontal if _deitado else _rola.scroll_vertical
	_corre(_vel * dt)
	_vel *= exp(-FREIO * dt)
	if absf(_vel * dt) > 2.0 and antes == (_rola.scroll_horizontal if _deitado else _rola.scroll_vertical): _vel = 0.0   # bateu no fim


## Leva o dedo para longe e solta: o botão apertado volta ao normal sem valer como clique.
func _solta_peca() -> void:
	_cancela = true
	var longe := Vector2(-9999, -9999)
	var m := InputEventMouseMotion.new()
	m.position = longe
	m.global_position = longe
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(m, true)
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.position = longe
	b.global_position = longe
	get_viewport().push_input(b, true)
	_cancela = false


func _quem_rola(c: Node, deitado: bool) -> ScrollContainer:
	while c:
		if c is ScrollContainer:
			var b: ScrollBar = c.get_h_scroll_bar() if deitado else c.get_v_scroll_bar()
			if (c.horizontal_scroll_mode if deitado else c.vertical_scroll_mode) != ScrollContainer.SCROLL_MODE_DISABLED and b.max_value > b.page + 1.0: return c
		c = c.get_parent()
	return null


## A peça mais de cima neste ponto, como o Godot escolheria.
static func em(no: Node, p: Vector2) -> Control:
	if no is CanvasItem and not no.visible or no is Window and no.get_parent() and not no.visible: return null
	if no is CanvasLayer and (not no.visible or no is Dedo): return null
	if no is SubViewport: return null
	var dentro: bool = no is Control and no.get_global_rect().has_point(p)
	if no is Control and not dentro and (no.clip_contents or no is ScrollContainer): return null
	for i in range(no.get_child_count() - 1, -1, -1):
		var r := em(no.get_child(i), p)
		if r: return r
	return no if dentro and no.mouse_filter != Control.MOUSE_FILTER_IGNORE else null


func _explica() -> void:
	_t = -1000.0
	var txt := ""
	var c: Node = _peca
	for i in 5:
		if not c is Control: break
		txt = c.get_tooltip(c.get_global_transform().affine_inverse() * _p0)
		if txt == "": txt = c.tooltip_text
		if txt != "" or c.mouse_filter == Control.MOUSE_FILTER_STOP: break
		c = c.get_parent()
	txt = Ui.de_dedo(txt).strip_edges()
	if txt == "" or (c is Button and c.text == txt): return
	Cel.segurou = true
	Cel.treme(10)
	_solta_peca()
	_engole = true
	if _balao: _balao.queue_free()
	_balao = PanelContainer.new()
	var s := Ui.caixa(Color("fbf1dc"), 10, 12, Color("c99a5c"))
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 12
	_balao.add_theme_stylebox_override("panel", s)
	_balao.theme = Ui.tema()
	_balao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Ui.fixa(Ui.rot(txt, 15, Color("2a1c12"), false, true), Color("2a1c12"))
	var tela := get_viewport().get_visible_rect().size
	l.custom_minimum_size.x = minf(tela.x - 60.0, minf(300.0, Ui.texto.get_string_size(Fala.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 4.0))
	_balao.add_child(l)
	add_child(_balao)
	_balao.reset_size()
	var b := _balao
	await get_tree().process_frame
	if not is_instance_valid(b): return
	b.reset_size()
	var y := _p0.y - b.size.y - 44.0
	b.position = Vector2(clampf(_p0.x - b.size.x * 0.5, 10.0, tela.x - b.size.x - 10.0), y if y > Cel.topo + 4.0 else _p0.y + 44.0)
