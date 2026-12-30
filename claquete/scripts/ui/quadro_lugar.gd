class_name QuadroLugar
extends Control
## Um lugar do estúdio num fotograma: a pintura dele, o nome, o que acontece lá agora e quantas coisas esperam por você.
## Mora na película que sai dos carretéis e na Central. Fica sempre sobre película escura, nos dois modos de cor.

const TINTA := Color("f7ecd5")
const TINTA2 := Color("c3b49b")
const TONS := {"": TINTA2, "bom": Color("93dba4"), "ruim": Color("ff9c86")}
var jogo
var id := ""
var nome := ""
var cor := Color.WHITE
var fala := ""
var tom := ""
var espera := 0            ## tarefas que pedem atenção
var aqui := false          ## a pessoa já está neste lugar
var apagado := false       ## outro quadro está aceso
var acao := Callable()
var _tex: Texture2D
var _luz := 0.0
var _alvo := 0.0


static func novo(j, k: String, largura := 212.0) -> QuadroLugar:
	var q := QuadroLugar.new()
	q.jogo = j
	q.id = k
	q.nome = j.CURTOS[k][0] if k != "lote" else "Lote do estúdio"
	q.cor = j.LUGARES[k][1] if k != "lote" else Ui.AMARELO
	q.aqui = j.local == ("" if k == "lote" else k)
	q.custom_minimum_size = Vector2(largura, roundf(largura * 9.0 / 16.0) + 46.0)
	q.focus_mode = FOCUS_ALL
	q.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	q.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	q.tooltip_text = j.CURTOS[k][1] if k != "lote" else "Volte para o lote e visite cada prédio."
	q._tex = Telao.mini("portao" if k == "lote" else k)
	q._tex.changed.connect(q.queue_redraw)
	q.acao = j.ir.bind(k) if k != "lote" else j.fechar
	q.set_process(false)
	return q


func _ready() -> void:
	mouse_entered.connect(_acende.bind(true))
	mouse_exited.connect(_acende.bind(false))
	focus_entered.connect(_acende.bind(true))
	focus_exited.connect(_acende.bind(false))


func conta(avisos: Dictionary) -> void:
	var p := Pulso.lugar(jogo.m, id)
	fala = p[0]
	tom = p[1]
	espera = int(avisos.get(id, 0))
	queue_redraw()


func _acende(liga: bool) -> void:
	_alvo = 1.0 if liga or has_focus() else 0.0
	if Ui.calmo: _luz = _alvo
	if liga:
		Sons.toque("passa")
		z_index = 1
	else: z_index = 0
	set_process(true)


func _process(dt: float) -> void:
	_luz = move_toward(_luz, _alvo, dt * 7.0)
	queue_redraw()
	if _luz == _alvo: set_process(false)


func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or e.is_action_pressed("ui_accept"):
		accept_event()
		Sons.toque("entra")
		acao.call()


func _draw() -> void:
	var w := size.x
	var h := roundf(w * 9.0 / 16.0)
	var r := Rect2(0, 0, w, h)
	var v := Gravura._contorno(r, 5.0)
	draw_colored_polygon(v, Color("16121a"))
	if _tex and _tex.get_size().x > 8:
		var k := 1.0 / (1.0 + 0.075 * smoothstep(0.0, 1.0, _luz))
		var uv := PackedVector2Array()
		for p in v: uv.append(Vector2(0.5, 0.5) + (p / r.size - Vector2(0.5, 0.5)) * k)
		var b := 0.88 + 0.18 * _luz + (0.08 if aqui else 0.0) - (0.16 if apagado and _luz < 0.1 else 0.0)
		draw_colored_polygon(v, Color(b, b, b), uv, _tex)
	var pe := PackedVector2Array([Vector2(0, h * 0.55), Vector2(w, h * 0.55), Vector2(w, h - 4), Vector2(0, h - 4)])   # assenta o quadro na película
	draw_polygon(pe, PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.42)]))
	v.append(v[0])
	draw_polyline(v, Ui.AMARELO if aqui else Color(1, 1, 1, 0.10).lerp(cor.lightened(0.25), _luz), 3.0 if aqui else 1.5 + _luz * 1.5, true)
	draw_string(Ui.forte, Vector2(3, h + 20), nome, HORIZONTAL_ALIGNMENT_LEFT, w - 6, 16, TINTA.lerp(Color.WHITE, _luz))
	if fala: draw_string(Ui.texto, Vector2(3, h + 38), _cabe(fala, w - 6, 13), HORIZONTAL_ALIGNMENT_LEFT, w, 13, TONS.get(tom, TINTA2))
	if aqui: _tarja("AQUI", Vector2(8, 8), Ui.AMARELO, Ui.ESCURO)
	if espera > 0:
		var t := str(espera)
		var tw := maxf(22.0, Ui.forte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 13.0)
		var b := Rect2(w - tw - 7, 7, tw, 22)
		draw_style_box(_bola(), b)
		draw_string(Ui.forte, Vector2(b.position.x, b.position.y + 16), t, HORIZONTAL_ALIGNMENT_CENTER, tw, 13, Ui.ESCURO)


func _tarja(t: String, p: Vector2, fundo: Color, tinta: Color) -> void:
	var tw := Ui.forte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
	draw_rect(Rect2(p, Vector2(tw, 18)), fundo)
	draw_string(Ui.forte, p + Vector2(6, 13), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tinta)


## Corta no fim com reticências, porque manchete não tem tamanho certo.
static func _cabe(t: String, w: float, tam: int) -> String:
	if Ui.texto.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x <= w: return t
	while t.length() > 3 and Ui.texto.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > w: t = t.left(-1)
	return t.strip_edges() + "…"


static var _bl: StyleBoxFlat
static func _bola() -> StyleBoxFlat:
	if _bl == null:
		_bl = Ui.caixa(Color("ffc94a"), 8)
		_bl.shadow_color = Color(0, 0, 0, 0.45)
		_bl.shadow_size = 4
	return _bl
