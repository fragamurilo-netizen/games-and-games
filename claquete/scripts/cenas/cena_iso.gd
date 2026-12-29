class_name CenaIso
extends Control
## Palco isométrico: câmera com arraste e zoom, sprites ordenados pela posição no chão, gente que anda e dia que vira noite.

const ESC := 20.0

var dens := 1.0                      ## pontos desenhados por ponto do palco; mais que 1 para cenas vistas de perto
var palco := Node2D.new()
var chao := Node2D.new()
var objetos := Node2D.new()
var aereo := Node2D.new()
var mundo := Rect2(0, 0, 100, 100)   ## em metros
var zoom := 0.7
var zoom_min := 0.4
var zoom_max := 1.7
var foco := Vector2.ZERO             ## ponto do palco no centro da tela
var alvo_zoom := 0.7
var alvo_foco := Vector2.ZERO
var hora := 14.0                     ## 0 a 24
var noite := 0.0
var _arrasta := false
var _moveu := 0.0
var _tinta := Color.WHITE
var _pintaveis: Array[CanvasItem] = []
var _luzes: Array[CanvasItem] = []
static var _soma: CanvasItemMaterial


func _init() -> void:
	clip_contents = true
	set_anchors_preset(PRESET_FULL_RECT)
	add_child(palco)
	palco.add_child(chao)
	objetos.y_sort_enabled = true
	palco.add_child(objetos)
	palco.add_child(aereo)
	if _soma == null:
		_soma = CanvasItemMaterial.new()
		_soma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


static func tela(x: float, y: float, z := 0.0) -> Vector2:
	return Iso.proj(x, y, z, ESC)


static func chao_de(p: Vector2) -> Vector2:
	var a := p.x / (Iso.KX * ESC)
	var b := p.y / (Iso.KY * ESC)
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


## Coloca uma peça. planta [w, d, h]; a ordem usa o centro da base, bom para volumes baixos e prédios separados por ruas.
func poe(chave: String, desenho: Callable, x: float, y: float, planta: Array, luz := Callable()) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.centered = false
	var base := tela(x + planta[0] * 0.5, y + planta[1] * 0.5)
	sp.position = base
	sp.texture = Fabrica.textura(chave, desenho)
	var o := Vector2(planta[1] * Iso.KX * ESC + 2.0 * ESC, (planta[2] + 5.0) * ESC)
	sp.offset = (tela(x, y) - o - base) * dens
	sp.scale = Vector2.ONE / dens
	if dens > 1.0: sp.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	objetos.add_child(sp)
	_pintaveis.append(sp)
	if luz.is_valid():
		var l := Sprite2D.new()
		l.centered = false
		l.offset = sp.offset
		l.texture = Fabrica.textura(chave + "|luz", luz)
		l.material = _soma
		sp.add_child(l)
		_luzes.append(l)
	return sp


func predio(nome: String, x: float, y: float, op := {}) -> Sprite2D:
	var k := "p|%s|%s" % [nome, str(op)]
	return poe(k, func(): return Predios.imagem(nome, ESC, op), x, y, Predios.PLANTA[nome], func(): return Predios.imagem(nome, ESC, op, true))


## Objeto solto: desenha(Iso) a partir do canto (0,0).
func objeto(nome: String, x: float, y: float, planta: Array, desenha: Callable, com_luz := false) -> Sprite2D:
	Fabrica.confere(desenha)
	var esc := ESC * dens
	var faz := func(so_luz: bool) -> Dictionary:
		var s := Svg.new()
		desenha.call(Iso.new(s, esc, so_luz))
		return Predios.recorte(s, planta, esc)
	return poe("o|" + nome, faz.bind(false), x, y, planta, faz.bind(true) if com_luz else Callable())


## Piso desenhado de uma vez: desenha(Iso) em metros do mundo. alto: folga para paredes no fundo.
func piso(chave: String, desenha: Callable, alto := 0.0) -> Sprite2D:
	var m := mundo
	var esq := tela(m.position.x, m.end.y).x
	var dir := tela(m.end.x, m.position.y).x
	var cima := tela(m.position.x, m.position.y, alto).y
	var baixo := tela(m.end.x, m.end.y).y
	var r := Rect2(esq, cima, dir - esq, baixo - cima).grow(8.0)
	var sp := Sprite2D.new()
	sp.centered = false
	sp.position = r.position
	Fabrica.confere(desenha)
	var k := dens
	sp.texture = Fabrica.textura("c|" + chave, func():
		var s := Svg.new()
		desenha.call(Iso.new(s, ESC * k))
		return s.imagem(int(r.size.x * k), int(r.size.y * k), Rect2(r.position * k, r.size * k)))
	sp.scale = Vector2.ONE / dens
	chao.add_child(sp)
	_pintaveis.append(sp)
	return sp


func anda(f: Figurante) -> Figurante:
	objetos.add_child(f)
	_pintaveis.append(f)
	return f


func define_hora(h: float) -> void:
	hora = fposmod(h, 24.0)
	var d := hora
	noite = 1.0 - smoothstep(5.0, 7.5, d) if d < 12.0 else smoothstep(17.5, 20.0, d)
	var por := exp(-pow((d - 18.2) / 1.1, 2.0)) + 0.6 * exp(-pow((d - 6.4) / 0.9, 2.0))
	var c := Color(1, 1, 1).lerp(Color(0.36, 0.42, 0.68), noite)
	c = c.lerp(Color(1.0, 0.76, 0.6), clampf(por, 0.0, 1.0) * 0.55)
	if c.is_equal_approx(_tinta):
		return
	_tinta = c
	_pintaveis = _pintaveis.filter(func(n): return is_instance_valid(n))
	for n in _pintaveis:
		n.self_modulate = c
	for l in _luzes:
		if is_instance_valid(l):
			l.self_modulate = Color(1, 1, 1, noite)
			l.visible = noite > 0.02


func centra(p: Vector2, z := -1.0, ja := false) -> void:
	alvo_foco = p
	if z > 0.0:
		alvo_zoom = clampf(z, zoom_min, zoom_max)
	if ja:
		foco = alvo_foco
		zoom = alvo_zoom
		_aplica()


func _aplica() -> void:
	palco.scale = Vector2.ONE * zoom
	palco.position = (size * 0.5 - foco * zoom).round()


func _process(dt: float) -> void:
	var k := 1.0 - exp(-dt * 9.0)
	zoom = lerpf(zoom, alvo_zoom, k)
	foco = foco.lerp(alvo_foco, k)
	_aplica()


func _limita() -> void:
	var g := chao_de(alvo_foco)
	g = g.clamp(mundo.position, mundo.end)
	alvo_foco = tela(g.x, g.y)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and ev.pressed:
			var antes := alvo_zoom
			alvo_zoom = clampf(alvo_zoom * (1.12 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12), zoom_min, zoom_max)
			var d: Vector2 = ev.position - size * 0.5
			alvo_foco += d / antes - d / alvo_zoom
			_limita()
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_arrasta = true
				_moveu = 0.0
			else:
				_arrasta = false
				if _moveu < 6.0:
					clicou((ev.position - palco.position) / zoom)
	elif ev is InputEventMouseMotion:
		if _arrasta:
			_moveu += ev.relative.length()
			alvo_foco -= ev.relative / alvo_zoom
			foco = alvo_foco
			_limita()
		else:
			passou((ev.position - palco.position) / zoom)


func clicou(_p: Vector2) -> void:
	pass


func passou(_p: Vector2) -> void:
	pass
