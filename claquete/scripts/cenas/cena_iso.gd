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

# Luz calculada (Solar). Quem quer liga em `solar` antes de montar.
var solar := false
var dens_piso := 1.0                 ## o chão ganha detalhe do material: não precisa de tantos pontos
var area := Rect2()                  ## pedaço do mundo que faz e recebe sombra, em metros
var relevo := [4.0, 25.5]            ## pontos por metro e altura máxima da planta de alturas
var passo := 1.0                     ## tamanho dos passos da sombra: menor em cena vista de perto
var luz := {}                        ## sol, céu e noite deste instante
var lampadas := []                   ## [x, y, raio, cor]: o que os postes e as portas acendem
var _vivos := []                     ## [peça, material, chave, canto x, canto y, anda]
var _planos := {}
var _altura: Image
var _altura_tex := ImageTexture.new()
var _lamp_tex: ImageTexture
var _refaz := false
var _teto := 25.5
var _hora_luz := -99.0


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
	Fabrica.pronta.connect(_chegou)


static func tela(x: float, y: float, z := 0.0) -> Vector2:
	return Iso.proj(x, y, z, ESC)


static func chao_de(p: Vector2) -> Vector2:
	var a := p.x / (Iso.KX * ESC)
	var b := p.y / (Iso.KY * ESC)
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


## Coloca uma peça. planta [w, d, h]; a ordem usa o centro da base, bom para volumes baixos e prédios separados por ruas.
func poe(chave: String, desenho: Callable, x: float, y: float, planta: Array, luz := Callable(), anda := false, amplia := 1.0) -> Sprite2D:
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
	if solar: _ilumina(sp, chave, x, y, anda, Vector2(planta[0], planta[1]) * 0.5 / amplia, dens * amplia)
	if solar and amplia != 1.0: sp.material.set_shader_parameter("amplia", amplia)
	else: _pintaveis.append(sp)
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
	var k := "p|%s|%s|%s" % [nome, str(op), dens if solar else 0.0]
	var esc := ESC * dens
	var geo := relevo if solar else []
	return poe(k, func(): return Predios.imagem(nome, esc, op, false, geo), x, y, Predios.PLANTA[nome], func(): return Predios.imagem(nome, esc, op, true, [], not geo.is_empty()))


## Objeto solto: desenha(Iso) a partir do canto (0,0).
func objeto(nome: String, x: float, y: float, planta: Array, desenha: Callable, com_luz := false, anda := false) -> Sprite2D:
	Fabrica.confere(desenha)
	var esc := ESC * dens
	var geo := relevo if solar else []
	var faz := func(so_luz: bool) -> Dictionary:
		var s := Svg.new()
		var i := Iso.new(s, esc, so_luz)
		if geo and not so_luz: i.grava(anda)
		i.calcula = not geo.is_empty()
		desenha.call(i)
		return Predios.recorte(s, planta, esc, i, geo)
	return poe("o|%s%s" % ["s|" if solar else "", nome], faz.bind(false), x, y, planta, faz.bind(true) if com_luz else Callable(), anda)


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
	var k := dens_piso if solar else dens
	var geo := relevo if solar else []
	var ch := "c|%s%s" % ["s|" if solar else "", chave]
	sp.texture = Fabrica.textura(ch, func():
		var s := Svg.new()
		var i := Iso.new(s, ESC * k)
		if geo: i.grava()
		desenha.call(i)
		var vb := Rect2(r.position * k, Vector2(int(r.size.x * k), int(r.size.y * k)))
		var im := s.imagem(int(vb.size.x), int(vb.size.y), vb)
		if not geo: return im
		return Solar.empilha(im, i, vb).merged({"o": -vb.position, "alto": Solar.planta(i, m, geo[0], geo[1]), "folga": m.position, "teto": i.tampas.reduce(func(a, q): return maxf(a, q.z), 0.0)}))
	sp.scale = Vector2.ONE / k
	chao.add_child(sp)
	if solar: _ilumina(sp, ch, 0, 0, false, m.get_center(), k)
	else: _pintaveis.append(sp)
	return sp


# ---------------------------------------------------------------- luz calculada

func _ilumina(sp: CanvasItem, chave: String, x: float, y: float, anda: bool, meio := Vector2.ZERO, dens_ := 1.0) -> void:
	if area.size == Vector2.ZERO: area = mundo
	var mt := ShaderMaterial.new()
	mt.shader = Solar.shader()
	sp.material = mt
	sp.visible = chave == ""
	if sp is Sprite2D: sp.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mt.set_shader_parameter("ruido", Solar.ruido())
	mt.set_shader_parameter("esc", ESC * dens_)
	mt.set_shader_parameter("origem", Vector2(x, y))
	mt.set_shader_parameter("meio", meio)
	mt.set_shader_parameter("campo", chave == "")
	mt.set_shader_parameter("passo", passo)
	mt.set_shader_parameter("topo", relevo[1])
	mt.set_shader_parameter("cresce", 0.052 if passo >= 1.0 else 0.03)
	mt.set_shader_parameter("teto", _teto)
	mt.set_shader_parameter("sombras", not Solar.leve)
	mt.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	mt.set_shader_parameter("alturas", _altura_tex)
	mt.set_shader_parameter("lampadas", _lampadas())
	if luz: _poe_luz(mt)
	_vivos.append([sp, mt, chave, x, y, anda, sp.position])
	if chave != "" and Fabrica.dados(chave): _veste(_vivos[-1])


## A peça acabou de ser desenhada: entrega ao material dela as faces e pede a planta de alturas de novo.
func _chegou(chave: String) -> void:
	for v in _vivos:
		if v[2] == chave and is_instance_valid(v[0]): _veste(v)


func _veste(v: Array) -> void:
	var d := Fabrica.dados(v[2])
	if not d.has("planos"): return
	if not _planos.has(v[2]): _planos[v[2]] = ImageTexture.create_from_image(d.planos)
	var sp: Sprite2D = v[0]
	sp.region_enabled = true
	sp.region_rect = Rect2(0, 0, d.w, d.h)
	sp.visible = true
	var mt: ShaderMaterial = v[1]
	mt.set_shader_parameter("planos", _planos[v[2]])
	mt.set_shader_parameter("n_planos", float(d.n))
	mt.set_shader_parameter("canto", d.o)
	mt.set_shader_parameter("geo_y", float(d.h))
	mt.set_shader_parameter("geo_k", d.k)
	_refaz = true


## Junta as alturas de tudo o que está em cena numa planta só, vista de cima.
func _levanta() -> void:
	_refaz = false
	var t := Vector2i((area.size * relevo[0]).ceil())
	_altura = Image.create_empty(t.x, t.y, false, Image.FORMAT_RGBA8)
	_altura.fill(Color(0, 0, 0, 1))
	_vivos = _vivos.filter(func(v): return is_instance_valid(v[0]) and not v[0].is_queued_for_deletion())
	for v in _vivos:
		if v[5] or v[2] == "": continue
		var d := Fabrica.dados(v[2])
		if not d.has("alto"): continue
		var im: Image = d.alto
		_altura.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(((Vector2(v[3], v[4]) + d.folga - area.position) * relevo[0]).round()))
	_teto = 0.0
	for v in _vivos: _teto = maxf(_teto, Fabrica.dados(v[2]).get("teto", 0.0))
	for v in _vivos: v[1].set_shader_parameter("teto", _teto)
	if _altura_tex.get_width() == t.x: _altura_tex.update(_altura)
	else: _altura_tex.set_image(_altura)


func _lampadas() -> ImageTexture:
	if _lamp_tex: return _lamp_tex
	var k := 1.5 / passo
	var s := Svg.new()
	s.pinta(Svg.ret(0, 0, area.size.x * k, area.size.y * k), Color.BLACK)
	for l in lampadas:
		var o := (Vector2(l[0], l[1]) - area.position) * k
		var paradas := []
		for q in 7: paradas.append([q / 6.0, Color(l[3], pow(1.0 - q / 6.0, 1.7))])
		s.forma(Svg.oval(o, l[2] * k, l[2] * k), s.radial(o, l[2] * k, paradas))
	_lamp_tex = ImageTexture.create_from_image(s.imagem(int(area.size.x * k), int(area.size.y * k), Rect2(0, 0, int(area.size.x * k), int(area.size.y * k)), false))
	return _lamp_tex


func _poe_luz(mt: ShaderMaterial) -> void:
	mt.set_shader_parameter("sol", luz.sol)
	mt.set_shader_parameter("cor_sol", Vector3(luz.cor.r, luz.cor.g, luz.cor.b))
	mt.set_shader_parameter("ceu", Vector3(luz.ceu.r, luz.ceu.g, luz.ceu.b))
	mt.set_shader_parameter("rebate", Vector3(luz.rebate.r, luz.rebate.g, luz.rebate.b))
	mt.set_shader_parameter("noite", luz.noite)
	mt.set_shader_parameter("foco", luz.get("foco", Vector4.ZERO))


## Luz de palco ou de estúdio no lugar da hora do dia.
func acende(l: Dictionary) -> void:
	luz = l
	noite = l.noite
	for v in _vivos: _poe_luz(v[1])
	for q in _luzes:
		if is_instance_valid(q):
			q.self_modulate = Color(1, 1, 1, noite)
			q.visible = noite > 0.02


## Quanto sol bate neste ponto do chão, de 0 a 1: a mesma conta do shader, para a gente que passa.
func ensolarado(x: float, y: float, z := 0.9) -> float:
	if luz.is_empty(): return 1.0
	var s: Vector3 = luz.sol
	var cheio := 1.0
	if luz.has("foco"): cheio = 1.0 - smoothstep(luz.foco.z, luz.foco.w, Vector2(x - luz.foco.x, y - luz.foco.y).length())
	if _altura == null: return cheio
	var d := 0.6 * passo
	for k in 18:
		var h: float = z + s.z * d
		if h > relevo[1]: break
		var q := Vector2i((Vector2(x + s.x * d, y + s.y * d) - area.position) * relevo[0])
		if q.x < 0 or q.y < 0 or q.x >= _altura.get_width() or q.y >= _altura.get_height(): break
		var a := _altura.get_pixelv(q)
		if a.r * relevo[1] > h and a.g * relevo[1] < h: return 0.0
		d += 0.35 * passo + d * 0.12
	return cheio


## A cor da luz em quem está em pé aqui.
func luz_em(x: float, y: float, sol_: float) -> Color:
	var c: Color = luz.ceu * (1.15 if not luz.has("foco") else 0.7 + 0.45 * sol_) + luz.cor * 0.52 * sol_ + luz.rebate * 0.5
	if luz.noite > 0.02:
		for l in lampadas:
			var d := Vector2(x - l[0], y - l[1]).length() / float(l[2])
			if d < 1.0: c += l[3] * (pow(1.0 - d, 2.6) * 1.5 * luz.noite)
	return Color(pow(clampf(c.r, 0.0, 1.4), 0.4545), pow(clampf(c.g, 0.0, 1.4), 0.4545), pow(clampf(c.b, 0.0, 1.4), 0.4545))


## Acende uma peça de leve quando o ponteiro passa por cima.
func destaca(no: CanvasItem, sim: bool) -> void:
	if no.material is ShaderMaterial: no.material.set_shader_parameter("realce", 1.0 if sim else 0.0)
	else: no.self_modulate = _tinta * (Color(1.16, 1.14, 1.08) if sim else Color.WHITE)


func anda(f: Figurante) -> Figurante:
	objetos.add_child(f)
	if solar: f.recebe_luz(self)
	else: _pintaveis.append(f)
	return f


func define_hora(h: float) -> void:
	hora = fposmod(h, 24.0)
	var d := hora
	noite = 1.0 - smoothstep(5.0, 7.5, d) if d < 12.0 else smoothstep(17.5, 20.0, d)
	var por := exp(-pow((d - 18.2) / 1.1, 2.0)) + 0.6 * exp(-pow((d - 6.4) / 0.9, 2.0))
	var c := Color(1, 1, 1).lerp(Color(0.36, 0.42, 0.68), noite)
	c = c.lerp(Color(1.0, 0.76, 0.6), clampf(por, 0.0, 1.0) * 0.55)
	if solar and (luz.is_empty() or absf(hora - _hora_luz) > 0.03):
		_hora_luz = hora
		luz = Solar.do_dia(hora)
		noite = luz.noite
		for v in _vivos: _poe_luz(v[1])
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
	if _refaz: _levanta()
	if solar and is_visible_in_tree() and Solar.vigia(dt): for v in _vivos: v[1].set_shader_parameter("sombras", false)
	for v in _vivos:      # o que anda leva a luz junto
		if v[5] and is_instance_valid(v[0]) and v[0].position != v[6]:
			var d := chao_de(v[0].position - v[6])
			v[3] += d.x
			v[4] += d.y
			v[6] = v[0].position
			v[1].set_shader_parameter("origem", Vector2(v[3], v[4]))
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
