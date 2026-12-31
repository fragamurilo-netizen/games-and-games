class_name Cinejornal
extends Control
## Sessão em tela cheia que conta um pedaço da campanha: quadros pintados que se movem devagar, legenda batida à máquina
## e o retrato de quem fala. Um quadro é {"arte", "txt", "quem"} ou uma cartela {"cartela", "txt", "sub"}.
## Clique, toque, Espaço ou Enter avança; Esc ou o botão pula tudo. No fim, chama o que foi pedido.

const NOMES := {"nicanor": "Seu Nicanor", "lia": "Lia"}
const CREME := Color("f6e9d8")
const LETRAS := 58.0          ## letras por segundo na legenda

var jogo
var quadros := []
var fim := Callable()
var i := -1
var _tex: Texture2D
var _t := 0.0
var _letras := 0.0
var _total := 0
var _fala: Label
var _quem: Label
var _rosto: Control
var _legenda: Control
var _dica: Label
var _pular: Button
var _saindo := false
var _veu := 1.0               ## 1 = preto; cada quadro nasce do escuro


static func passar(j, quadros_: Array, fim_ := Callable()) -> Cinejornal:
	var c := Cinejornal.new()
	c.jogo = j
	c.quadros = quadros_
	c.fim = fim_
	j.add_child(c)
	return c


## O rosto de quem fala. Gente inventada, sempre a mesma.
static func rosto(quem: String, lado := 176) -> Texture2D:
	if quem == "lia": return Fabrica.busto(Hud.lia(), {"idade": 38, "roupa": "blazer", "expr": "sorriso"}, lado, lado, "retrato")
	var r := RandomNumberGenerator.new()
	r.seed = 1958
	var f := Fisico.sortear(r, {"fem": 0.0, "regiao": "america_latina", "cabelo": "raspado", "cor": "preto", "oculos": "redondo", "pele": 0.55, "barba": "bigode", "calv_ini": 30.0, "calv_vel": 1.4, "gris_ini": 34.0, "gris_vel": 1.5})
	return Fabrica.busto(f, {"idade": 74, "roupa": "colete", "expr": "sorriso"}, lado, lado, "retrato")


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Ui.no_escuro(func():
		_quem = Ui.fixa(Ui.sobretitulo("", Ui.AMARELO, 14 if Ui.cel else 15), Ui.AMARELO)
		_fala = Ui.fixa(Ui.rot("", 20 if Ui.cel else 25, CREME, false, true), CREME)
		_fala.add_theme_constant_override("line_spacing", 5)
		_fala.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		_fala.add_theme_constant_override("shadow_offset_y", 2)
		_rosto = CenterContainer.new()
		_rosto.size_flags_vertical = SIZE_SHRINK_BEGIN
		var texto := Ui.coluna([_quem, _fala], 4)
		texto.size_flags_horizontal = SIZE_EXPAND_FILL
		_legenda = Ui.linha([_rosto, texto], 20)
		_legenda.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_legenda)
		_dica = Ui.fixa(Ui.rot("", 14), Color(1, 1, 1, 0.5))
		_dica.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_dica)
		_pular = Ui.bot("Pular", pula)
		_pular.focus_mode = FOCUS_NONE
		add_child(_pular))
	resized.connect(_arruma)
	grab_focus.call_deferred()
	Sons.toque("claquete", 0.5)
	_mostra(0)


## Onde a pintura aparece: faixa larga de cinema no computador, o alto da tela no celular.
func _janela() -> Rect2:
	if Ui.cel:
		var alto := minf(size.x * 420.0 / 720.0, size.y * 0.42)
		return Rect2(0, Cel.topo + 58.0, size.x, alto)
	var faixa := roundf(size.y * 0.085)
	return Rect2(0, faixa, size.x, size.y - faixa * 2.0)


func _arruma() -> void:
	if size.x < 10.0: return
	var r := _janela()
	if Ui.cel:
		_legenda.position = Vector2(22, r.end.y + 22.0)
		_legenda.size = Vector2(size.x - 44.0, 0)
		_dica.position = Vector2(22, size.y - Cel.pe - 44.0)
		_pular.position = Vector2(size.x - _pular.get_combined_minimum_size().x - 14.0, Cel.topo + 10.0)
	else:
		var larg := minf(1180.0, size.x - 120.0)
		_legenda.size = Vector2(larg, 0)
		_legenda.position = Vector2((size.x - larg) * 0.5, r.end.y - 62.0 - maxf(96.0, _legenda.get_combined_minimum_size().y))
		_dica.position = Vector2(size.x - _dica.get_combined_minimum_size().x - 28.0, size.y - (size.y - r.end.y) * 0.5 - 10.0)
		_pular.position = Vector2(size.x - _pular.get_combined_minimum_size().x - 24.0, (r.position.y - _pular.get_combined_minimum_size().y) * 0.5)
	queue_redraw()


func _mostra(n: int) -> void:
	i = n
	var q: Dictionary = quadros[i]
	_t = 0.0
	_veu = 1.0
	_letras = 0.0
	var cartela := q.has("cartela")
	_tex = null if cartela else Gravura.pintura(q.get("arte", ""))
	if _tex and not _tex.changed.is_connected(queue_redraw): _tex.changed.connect(queue_redraw)
	_legenda.visible = not cartela
	_fala.text = "" if cartela else q.get("txt", "")
	var quem: String = q.get("quem", "")
	_quem.text = NOMES.get(quem, "")
	_quem.visible = quem != ""
	Ui.limpar(_rosto)
	_rosto.visible = quem != ""
	if quem != "": _rosto.add_child(Hud.Medalha.nova(rosto(quem), 72.0 if Ui.cel else 104.0, Ui.AMARELO))
	_total = _fala.get_total_character_count() if not cartela else 0
	_fala.visible_characters = -1 if Ui.calmo else 0
	if Ui.calmo: _letras = _total
	_dica.text = ("Toque para continuar" if Ui.cel else "Espaço ou clique: continuar") if i < quadros.size() - 1 else ("Toque para começar" if Ui.cel else "Espaço ou clique: começar")
	if i > 0: Sons.toque("passa", 0.5)
	_arruma()
	_arruma.call_deferred()


func _process(dt: float) -> void:
	if i < 0: return
	_t += dt
	_veu = move_toward(_veu, 1.0 if _saindo else 0.0, dt * (3.4 if not Ui.calmo else 99.0))
	if _saindo and _veu >= 1.0:
		set_process(false)
		queue_free()
		if fim.is_valid(): fim.call()
		return
	if _letras < _total:
		if _total != _fala.get_total_character_count(): _total = _fala.get_total_character_count()
		_letras = minf(_total, _letras + dt * LETRAS)
		_fala.visible_characters = int(_letras)
		if int(_letras) % 3 == 0: Sons.toque_raro("maquina", 0.16, 0.07)
		if _letras >= _total: _fala.visible_characters = -1
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("050305"))
	if i < 0: return
	var r := _janela()
	var q: Dictionary = quadros[i]
	if q.has("cartela"): _cartela(r, q)
	elif _tex and _tex.get_size().x > 8:
		# a pintura cobre a janela e anda devagar: aproxima num quadro, afasta no outro
		var ts := _tex.get_size()
		var u := 0.0 if Ui.calmo else smoothstep(0.0, 1.0, minf(1.0, _t / 16.0))
		var zoom := 1.03 + 0.07 * (u if i % 2 == 0 else 1.0 - u)
		var k := maxf(r.size.x / ts.x, r.size.y / ts.y) * zoom
		var vista := r.size / k
		var folga := ts - vista
		var onde := Vector2(0.5 + (0.22 if i % 2 == 0 else -0.22) * (u - 0.5), 0.42)
		draw_texture_rect_region(_tex, r, Rect2(folga * onde, vista))
		# cintilação de projetor e o escuro do pé, onde mora a legenda
		if not Ui.calmo: draw_rect(r, Color(0, 0, 0, 0.035 + 0.03 * sin(_t * 23.0) * sin(_t * 7.3)))
		if not Ui.cel:
			var alto := r.size.y * 0.52
			draw_polygon(PackedVector2Array([Vector2(r.position.x, r.end.y - alto), Vector2(r.end.x, r.end.y - alto), r.end, Vector2(r.position.x, r.end.y)]),
				PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.02, 0.01, 0.02, 0.93), Color(0.02, 0.01, 0.02, 0.93)]))
	# furos de película no alto: um por quadro, aceso o que está na tela
	var n := quadros.size()
	var w := 22.0
	var x0 := (size.x - n * (w + 10.0) + 10.0) * 0.5 if not Ui.cel else 18.0
	var y := (r.position.y - 10.0) * 0.5 if not Ui.cel else Cel.topo + 24.0
	for k in n:
		draw_style_box(_furo(k == i, k < i), Rect2(x0 + k * (w + 10.0), y, w, 10))
	if _veu > 0.001: draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.02, _veu))


## Cartela de cinema mudo: moldura dupla, o número da lata, o título e onde e quando.
func _cartela(r: Rect2, q: Dictionary) -> void:
	var c := r.get_center()
	var w := minf(r.size.x - 40.0, 980.0)
	var h := minf(r.size.y - 30.0, 430.0)
	var m := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
	draw_rect(m, Color("0d090c"))
	draw_rect(m, Color(CREME, 0.85), false, 3.0)
	draw_rect(m.grow(-9), Color(CREME, 0.4), false, 1.0)
	for p in [m.position, Vector2(m.end.x, m.position.y), m.end, Vector2(m.position.x, m.end.y)]:
		draw_circle(p + (c - p).sign() * 22.0, 5.0, Color(Ui.AMARELO, 0.9), true, -1.0, true)
	var tam := 76 if not Ui.cel else 44
	var alto := float(tam)
	draw_string(Ui.miudo, Vector2(m.position.x, c.y - alto * 0.9), Fala.t(String(q.cartela)).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, 17 if not Ui.cel else 14, Ui.AMARELO)
	draw_string(Ui.titulo, Vector2(m.position.x + 20.0, c.y + alto * 0.28), Fala.t(String(q.get("txt", ""))).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w - 40.0, tam, CREME)
	draw_line(Vector2(c.x - 70, c.y + alto * 0.62), Vector2(c.x + 70, c.y + alto * 0.62), Color(CREME, 0.5), 1.5)
	draw_string(Ui.texto, Vector2(m.position.x, c.y + alto * 1.12), Fala.t(String(q.get("sub", ""))), HORIZONTAL_ALIGNMENT_CENTER, w, 21 if not Ui.cel else 16, Color(CREME, 0.85))


static var _furos := {}
static func _furo(aceso: bool, passou: bool) -> StyleBoxFlat:
	var k := 2 if aceso else int(passou)
	if not _furos.has(k): _furos[k] = Ui.caixa([Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.42), Ui.AMARELO][k], 3)
	return _furos[k]


## Primeiro termina de escrever; depois passa ao próximo quadro.
func avanca() -> void:
	if _saindo: return
	if _letras < _total:
		_letras = _total
		_fala.visible_characters = -1
		return
	if _veu > 0.5 and _t < 0.15: return
	if i >= quadros.size() - 1: pula()
	else: _mostra(i + 1)


func pula() -> void:
	if _saindo: return
	_saindo = true
	_pular.disabled = true
	if Ui.calmo or DisplayServer.get_name() == "headless": _veu = 1.0


func _gui_input(e: InputEvent) -> void:
	if Ui.tocou(e):
		accept_event()
		avanca()


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.is_pressed() or e.is_echo(): return
	get_viewport().set_input_as_handled()
	if e.keycode in [KEY_ESCAPE, KEY_BACK]: pula()
	elif e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT, KEY_DOWN]: avanca()


## O Voltar do celular pula a sessão.
func recua() -> void:
	pula()
