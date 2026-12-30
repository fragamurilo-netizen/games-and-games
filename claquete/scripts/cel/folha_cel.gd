class_name FolhaCel
extends Control
## FolhaCel que sobe do pé da tela: menus, escolhas e recados do celular. Fecha arrastando para baixo, tocando fora ou no X.

const ALTO_MAX := 0.90
var jogo
var fecha_fora := true
var ao_fechar := Callable()
var _p: PanelContainer
var _rola: ScrollContainer
var _dentro: Control
var _veu: ColorRect
var _pe: Control
var _agarra := -1.0
var _tw: Tween


## conteudo rola; pe_ fica sempre à vista no pé da folha.
static func abrir(j, titulo: String, conteudo: Control, fecha := true, pe_: Control = null, sobre := "") -> FolhaCel:
	var f := FolhaCel.new()
	f.jogo = j
	f.fecha_fora = fecha
	Ui.limpar(j.por_cima())
	j.camada.visible = true
	if fecha: j.camada.set_meta("fecha", true)
	elif j.camada.has_meta("fecha"): j.camada.remove_meta("fecha")
	j.camada.add_child(f)
	f.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	f._monta(titulo, sobre, conteudo, pe_)
	return f


## Folha por cima de uma sala já aberta: fechar volta para a sala.
var _solta := false
static func sobre(no: Control, j, titulo: String, conteudo: Control, pe_: Control = null) -> FolhaCel:
	var f := FolhaCel.new()
	f.jogo = j
	f._solta = true
	no.add_child(f)
	f.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	f._monta(titulo, "", conteudo, pe_)
	return f


func _monta(titulo: String, sobre: String, conteudo: Control, pe_: Control) -> void:
	mouse_filter = MOUSE_FILTER_STOP
	if pe_ == null: pe_ = Cel.tira_pe(conteudo)
	if pe_ == null: pe_ = _botoes_do_fim(conteudo)
	_veu = ColorRect.new()
	_veu.color = Color(0.03, 0.015, 0.03, 0.62)
	_veu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_veu)
	_veu.gui_input.connect(func(e): if Ui.tocou(e) and fecha_fora: fecha())
	_p = PanelContainer.new()
	var s := Ui.caixa(Ui.PAINEL, 0, 0)
	s.corner_radius_top_left = 22; s.corner_radius_top_right = 22
	s.border_width_top = 1
	s.border_color = Ui.BORDA
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 18
	_p.add_theme_stylebox_override("panel", s)
	add_child(_p)
	var alca := Control.new()
	alca.custom_minimum_size.y = 20
	alca.draw.connect(func(): alca.draw_style_box(Ui.caixa(Ui.BORDA, 3), Rect2(alca.size.x * 0.5 - 21, 9, 42, 4)))
	var cab := Ui.coluna([alca], 0)
	if titulo != "":
		var t := Ui.tit(titulo, 32)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_theme_constant_override("line_spacing", -4)
		var tx := Ui.coluna([Ui.cresce(t)], -3)
		if sobre != "":
			tx.add_child(Ui.sobretitulo(sobre, Ui.destaque, 12))
			tx.move_child(tx.get_child(-1), 0)
		var l := Ui.linha([Ui.cresce(tx)], 8)
		if fecha_fora: l.add_child(x_fecha(fecha))
		cab.add_child(Ui.margem(l, 18, 0, 12, 8))
	cab.mouse_filter = MOUSE_FILTER_STOP
	cab.gui_input.connect(_puxa)
	_soltos(cab)
	_dentro = conteudo
	_rola = ScrollContainer.new()
	_rola.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rola.set_meta("nome", "folha")
	Ui.enche(_rola)
	var m := Ui.margem(conteudo, 18, 2, 18, 18)
	Ui.cresce(m)
	Ui.cresce(conteudo)
	_rola.add_child(m)
	var c := Ui.coluna([cab, _rola], 0)
	if pe_:
		_pe = Ui.margem(pe_, 16, 10, 16, 12)
		c.add_child(Ui.separador())
		c.add_child(_pe)
	c.add_child(Ui.espaco(Cel.pe))
	_p.add_child(c)
	resized.connect(_mede)
	m.minimum_size_changed.connect(_mede, CONNECT_DEFERRED)
	_mede()
	if Ui.calmo or not is_inside_tree(): return
	_veu.modulate.a = 0.0
	var onde := _p.position.y
	_p.position.y = size.y
	_tw = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tw.tween_property(_veu, "modulate:a", 1.0, 0.2)
	_tw.tween_method(func(v: float): _p.position.y = lerpf(size.y, size.y - _p.size.y, v), 0.0, 1.0, 0.32)
	if onde < 0.0: pass


## A última fileira de uma janela costuma ser a dos botões: ela fica presa no pé, com o principal embaixo do polegar.
func _botoes_do_fim(c: Control) -> Control:
	if not c is VBoxContainer or c.get_child_count() < 2: return null
	var u := c.get_child(-1)
	if not u is BoxContainer or u.vertical: return null
	var bs := u.get_children().filter(func(x): return x is Button)
	if bs.is_empty() or u.get_children().any(func(x): return not x is Button and not Cel._vao(x)): return null
	c.remove_child(u)
	for x in u.get_children():
		if not x is Button: x.visible = false
		elif x.text != "": x.size_flags_horizontal = SIZE_EXPAND_FILL
	return u


## Troca o conteúdo sem fechar nem perder a altura da rolagem.
func troca(novo: Control) -> void:
	var mg := _dentro.get_parent()
	mg.remove_child(_dentro)
	_dentro.queue_free()
	_dentro = novo
	Ui.cresce(novo)
	mg.add_child(novo)
	_mede.call_deferred()


func troca_pe(novo: Control) -> void:
	if not is_instance_valid(_pe): return
	Ui.limpar(_pe)
	_pe.add_child(novo)
	_mede.call_deferred()


func rotulo_pe(t: String) -> void:
	if is_instance_valid(_pe) and _pe.get_child(0) is Button: _pe.get_child(0).text = t


static func x_fecha(acao: Callable) -> Button:
	var b := Ui.bot_ic("fechar", acao, "Fechar", 17)
	b.size_flags_vertical = SIZE_SHRINK_BEGIN
	return b


func _soltos(c: Node) -> void:
	for f in c.get_children():
		if f is Control and not f is BaseButton: f.mouse_filter = MOUSE_FILTER_PASS
		_soltos(f)


## A folha tem a altura do conteúdo, até quase a tela inteira. O teclado empurra tudo para cima.
func _mede() -> void:
	if size.x < 10.0 or not is_instance_valid(_p): return
	var w := minf(size.x, 600.0)
	Cel.cabe(_dentro, w - 36.0)
	if _pe: Cel.cabe(_pe, w)
	var tecla := teclado()
	var cabe := (size.y - Cel.topo) * ALTO_MAX - tecla
	var fora: float = _p.get_child(0).get_combined_minimum_size().y - _rola.get_combined_minimum_size().y
	var alto := minf(cabe, fora + _dentro.get_parent().get_combined_minimum_size().y)
	_p.size = Vector2(w, alto)
	_p.position = Vector2((size.x - w) * 0.5, size.y - tecla - alto)


func teclado() -> float:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD): return 0.0
	return DisplayServer.virtual_keyboard_get_height() * size.y / maxf(1.0, get_window().size.y)


var _tec := 0.0
func _process(_dt: float) -> void:
	var t := teclado()
	if absf(t - _tec) > 1.0:
		_tec = t
		_mede()
		var foco := get_viewport().gui_get_focus_owner()
		if t > 0.0 and foco and _rola.is_ancestor_of(foco): _rola.ensure_control_visible.call_deferred(foco)


func _puxa(e: InputEvent) -> void:
	if not fecha_fora: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _agarra = e.global_position.y
		elif _agarra >= 0.0:
			var foi: float = e.global_position.y - _agarra
			_agarra = -1.0
			if foi > 90.0: fecha()
			else: _p.create_tween().tween_property(_p, "position:y", size.y - _tec - _p.size.y, 0.16)
	elif e is InputEventMouseMotion and _agarra >= 0.0: _p.position.y = size.y - _tec - _p.size.y + maxf(0.0, e.global_position.y - _agarra)


func fecha() -> void:
	if is_queued_for_deletion(): return
	var fim := func():
		if ao_fechar.is_valid(): ao_fechar.call()
		if _solta: queue_free()
		elif is_inside_tree() and jogo.camada.is_ancestor_of(self): jogo._fecha_camada()
	if Ui.calmo or not is_inside_tree():
		fim.call()
		return
	mouse_filter = MOUSE_FILTER_IGNORE
	if _tw and _tw.is_valid(): _tw.kill()
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_veu, "modulate:a", 0.0, 0.16)
	tw.tween_property(_p, "position:y", size.y + 20.0, 0.18)
	tw.chain().tween_callback(fim)


## Uma linha de menu, com figura, nome, explicação e quantas coisas esperam lá.
static func item(figura: Control, nome: String, sub: String, acao: Callable, n := 0, seta := true, cor_sub := Color.TRANSPARENT) -> Control:
	var tx := Ui.coluna([Ui.rot(nome, 17, Ui.TINTA, true, true)], 1)
	if sub != "": tx.add_child(Ui.rot(sub, 14, cor_sub if cor_sub.a > 0.0 else Ui.CINZA, false, true))
	tx.size_flags_vertical = SIZE_SHRINK_CENTER
	var l := Ui.linha([], 13)
	if figura:
		figura.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(figura)
	l.add_child(Ui.cresce(tx))
	if n > 0: l.add_child(bola(n))
	if seta: l.add_child(Icone.no("avante", 17, Ui.APAGADO))
	return Ui.clicavel(l, acao, false, 9)


static func bola(n: int) -> Control:
	var p := Ui.etiqueta(str(n), Ui.AMARELO, Ui.ESCURO, 13)
	p.add_theme_stylebox_override("panel", _redonda())
	return p


static func _redonda() -> StyleBox:
	var s := StyleBoxFlat.new()
	s.bg_color = Ui.AMARELO
	s.set_corner_radius_all(12)
	s.content_margin_left = 8; s.content_margin_right = 8
	s.content_margin_top = 1; s.content_margin_bottom = 2
	return s


## Quadro com a pintura do lugar.
static func quadro(k: String, w := 78.0) -> Control:
	var t := QuadroMini.new()
	t.custom_minimum_size = Vector2(w, w * 0.72)
	t.tex = Telao.mini(k)
	t.tex.changed.connect(t.queue_redraw)
	return t


class QuadroMini extends Control:
	var tex: Texture2D

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var v := Gravura._contorno(Rect2(Vector2.ZERO, size), 9.0)
		var ts := tex.get_size()
		if ts.x < 8.0:
			draw_colored_polygon(v, Ui.PAINEL2)
			return
		var k := maxf(size.x / ts.x, size.y / ts.y)
		var vista := size / (ts * k)
		var uv := PackedVector2Array()
		for p in v: uv.append(Vector2(0.5, 0.5) + (p / size - Vector2(0.5, 0.5)) * vista)
		draw_colored_polygon(v, Color.WHITE, uv, tex)
		v.append(v[0])
		draw_polyline(v, Color(1, 1, 1, 0.16), 1.2, true)
