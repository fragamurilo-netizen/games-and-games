class_name Titulo
extends Control
## A primeira imagem do jogo: o estúdio à noite, pintado em seis camadas que andam com o ponteiro. Holofotes varrem o céu,
## as estrelas piscam, uma ou outra cai, e a caixa-d'água leva o símbolo da casa de quem joga.

const W := 1600.0
const H := 900.0
const CAMADAS := [["titulo_ceu", 4.0], ["titulo_nuvens", 8.0], ["titulo_colinas", 13.0], ["titulo_cidade", 19.0], ["titulo_estudio", 29.0], ["titulo_frente", 54.0]]   ## [pintura, quanto anda]
const CAIXA_DAGUA := Rect2(1145, 292, 100, 100)
const LUZES := [[70.0, 0.55, 0.0], [330.0, 0.42, 1.9], [640.0, 0.50, 3.4], [930.0, 0.37, 0.8], [1180.0, 0.46, 2.6], [1500.0, 0.40, 4.4]]   ## [x, velocidade, fase]

var t := 0.0
var foco := 1.0            ## 1 no menu, 0 com outra página por cima: escurece e afasta
var _foco := 1.0
var _nos := []
var _luz := []             ## camadas desenhadas: [controle, quanto anda, o que é]
var _olho := Vector2.ZERO
var _emb: Emblema
var _disco: Control
var marca := {}


static func novo(marca_ := {}) -> Titulo:
	var x := Titulo.new()
	x.marca = marca_
	x.mouse_filter = MOUSE_FILTER_IGNORE
	x.clip_contents = true
	return x


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for c in CAMADAS:
		var r := TextureRect.new()
		r.texture = Telao.pintura(c[0], true)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(r)
		_nos.append(r)
		match c[0]:
			"titulo_ceu": _junta(c[1], "ceu", true)
			"titulo_colinas": _junta(c[1], "feixes", true)
			"titulo_estudio":
				_junta(c[1], "lote", true)
				if not marca.is_empty(): _na_caixa(r)
			"titulo_frente": _junta(c[1] * 1.3, "perto", true)
	_junta(0.0, "veu", false)
	resized.connect(_ajusta)
	_ajusta()


func _junta(anda: float, qual: String, soma: bool) -> void:
	var c := Control.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	if soma:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		c.material = m
	c.draw.connect(func(): call("_d_" + qual, c))
	add_child(c)
	_luz.append([c, anda])


## O símbolo da última partida no lugar do rolo pintado.
func _na_caixa(pai: Control) -> void:
	var d := Marca.completa(marca)
	if d.simbolo == "" and d.moldura == "": d.simbolo = "monograma"
	if d.material in ["neon", "vidro", "gravura"]: d.material = "chapado"
	d.efeito = ""
	_disco = Control.new()
	_disco.mouse_filter = MOUSE_FILTER_IGNORE
	_disco.draw.connect(func():
		var o := _disco.size * 0.5
		var r := _disco.size.x * 0.5
		_disco.draw_circle(o, r * 1.03, Color("5b2a12"), true, -1.0, true)
		_disco.draw_circle(o, r * 0.97, Color("e0aa4c"), true, -1.0, true)
		_disco.draw_circle(o, r * 0.88, Color(d.cores[0]), true, -1.0, true))
	pai.add_child(_disco)
	_emb = Emblema.novo(d, false, "simbolo")
	_disco.add_child(_emb)


func _escala() -> float:
	return maxf(size.x / W, size.y / H) * (1.06 + 0.03 * (1.0 - _foco))


func _ajusta() -> void:
	if size.x < 4: return
	var k := _escala()
	var tam := Vector2(W, H) * k
	var o := (size - tam) * 0.5
	for i in _nos.size():
		var no: TextureRect = _nos[i]
		no.size = tam
		no.position = o + Vector2(_olho.x, _olho.y * 0.5) * CAMADAS[i][1] * k + (Vector2(sin(t * 0.045) * 26.0 * k, 0) if i == 1 else Vector2.ZERO)
	for x in _luz:
		x[0].size = tam
		x[0].position = o + Vector2(_olho.x, _olho.y * 0.5) * x[1] * k
	if _disco:
		_disco.position = CAIXA_DAGUA.position * k
		_disco.size = CAIXA_DAGUA.size * k
		_emb.position = _disco.size * 0.19
		_emb.size = _disco.size * 0.62


func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	if not Ui.calmo: t += dt
	_foco = foco if Ui.calmo else lerpf(_foco, foco, 1.0 - exp(-dt * 4.0))
	var rato := Vector2.ZERO
	if not Ui.calmo and DisplayServer.get_name() != "headless": rato = -(get_local_mouse_position() / size.max(Vector2.ONE) - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	_olho = _olho.lerp(rato, 1.0 - exp(-dt * 2.6))
	_ajusta()
	for x in _luz: x[0].queue_redraw()


# ---------------------------------------------------------------- luzes

func _poe(c: Control) -> void:
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _escala())


func _bola(c: Control, p: Vector2, r: float, cor: Color) -> void:
	c.draw_texture_rect(Abertura._bola(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, cor)


static func _s(i: int, k: float) -> float:
	return fposmod(sin(i * 127.1 + k * 311.7) * 43758.5453, 1.0)


func _d_ceu(c: Control) -> void:
	_poe(c)
	for i in 70:
		var p := Vector2(_s(i, 1.0) * W, pow(_s(i, 2.0), 1.5) * 430.0)
		var a := maxf(0.0, sin(t * (0.7 + _s(i, 3.0) * 1.7) + i * 2.4))
		_bola(c, p, 3.0 + 4.0 * _s(i, 4.0), Color(0.85, 0.9, 1.0, a * 0.8))
	_bola(c, Vector2(960, 133), 210.0 + 12.0 * sin(t * 0.6), Color(0.75, 0.80, 1.0, 0.14))
	var ciclo := fmod(t + 3.0, 17.0)   # estrela cadente
	if ciclo < 0.9:
		var f := ciclo / 0.9
		var n := int((t + 3.0) / 17.0)
		var de := Vector2(500.0 + _s(n, 8.0) * 800.0, 30.0 + _s(n, 9.0) * 90.0)
		var p := de + Vector2(-330, 150) * f
		for i in 18: _bola(c, p + Vector2(13, -6) * i, 7.0 - i * 0.34, Color(1, 1, 1, sin(PI * f) * (1.0 - i / 18.0)))


func _d_feixes(c: Control) -> void:
	_poe(c)
	for x in LUZES:
		var o := Vector2(x[0], 800)
		var ang: float = -PI * 0.5 + sin(t * x[1] * 0.55 + x[2]) * 0.46
		var d := Vector2.from_angle(ang)
		var n := Vector2(-d.y, d.x)
		var liga := 0.72 + 0.28 * sin(t * 0.9 + x[2] * 3.0)
		for i in 3:
			var g := 0.060 * (1.0 - i * 0.28)
			var l := Color(1.0, 0.93, 0.80, 0.13 * liga)
			c.draw_polygon(PackedVector2Array([o - n * 7.0, o + n * 7.0, o + d * 1080.0 + n * 1080.0 * g, o + d * 1080.0 - n * 1080.0 * g]), PackedColorArray([l, l, Color(l, 0.0), Color(l, 0.0)]))
		_bola(c, o + Vector2(0, -80), 130.0, Color(1.0, 0.90, 0.72, 0.13))


func _d_lote(c: Control) -> void:
	_poe(c)
	var alarme := pow(maxf(0.0, sin(t * 1.9)), 3.0)   # luz de obstáculo no alto da caixa-d'água
	_bola(c, Vector2(1195, 181), 46.0, Color(1.0, 0.25, 0.18, 0.9 * alarme)); _bola(c, Vector2(1195, 181), 11.0, Color(1.0, 0.75, 0.7, alarme))
	for x in [[160.0, 712.0], [426.0, 717.0], [1457.0, 714.0]]: _bola(c, Vector2(x[0], x[1]), 150.0, Color(1.0, 0.70, 0.36, 0.15 + 0.03 * sin(t * 2.3 + x[0])))
	_bola(c, Vector2(787, 612), 170.0, Color(1.0, 0.68, 0.40, 0.18 + 0.05 * sin(t * 1.3)))
	for i in 5:   # a imprensa no portão
		var f := fposmod(t * 0.42 + _s(i, 5.0) * 7.0, 1.0 + 2.6 * _s(i, 6.0))
		if f < 0.07: _bola(c, Vector2(690.0 + _s(int(t * 0.42) + i * 3, 7.0) * 200.0, 705.0 + 26.0 * _s(i, 9.0)), 58.0, Color(0.9, 0.95, 1.0, 1.0 - f / 0.07))


func _d_perto(c: Control) -> void:
	_poe(c)
	for i in 26:   # poeira iluminada, bem perto da câmera
		var y := H - fposmod(_s(i, 1.0) * 1000.0 + t * (7.0 + 15.0 * _s(i, 2.0)), 1000.0)
		var x := _s(i, 3.0) * W + sin(t * 0.4 + i) * 34.0
		_bola(c, Vector2(x, y), 5.0 + 15.0 * _s(i, 4.0), Color(1.0, 0.78, 0.50, 0.13 * (0.6 + 0.4 * sin(t + i * 2.0))))


func _d_veu(c: Control) -> void:
	_poe(c)
	var a := Color(0.035, 0.012, 0.045, 0.80)
	var z := Color(a, 0.0)
	c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(780, 0), Vector2(600, H), Vector2(0, H)]), PackedColorArray([a, z, z, a]))
	c.draw_polygon(PackedVector2Array([Vector2(0, 760), Vector2(W, 760), Vector2(W, H), Vector2(0, H)]), PackedColorArray([z, z, Color(a, 0.72), Color(a, 0.72)]))
	if _foco < 0.995: c.draw_rect(Rect2(-60, -60, W + 120, H + 120), Color(0.045, 0.02, 0.05, 0.62 * (1.0 - _foco)))
