class_name Espelho
extends Control
## O reflexo de quem está sendo criado. Pisca, respira e acompanha o cursor de leve.
## A imagem só troca quando a nova fica pronta: arrastar um controle nunca deixa o espelho vazio.

var d := {}
var ano := 2027
var passo := 0              ## 0 agora, 1 com vinte anos a mais, 2 com quarenta
var inteiro := false        ## corpo todo, com a régua de altura
var _tex: Texture2D
var _fecha: Texture2D       ## a mesma imagem com os olhos fechados
var _vem: Texture2D
var _vem_fecha: Texture2D
var _vem_inteiro := false
var _era_inteiro := false
var _sujo := true
var _t := 0.0
var _pisca_em := 2.4
var _olho := Vector2.ZERO


static func novo(dados: Dictionary, a: int) -> Espelho:
	var x := Espelho.new()
	x.d = dados
	x.ano = a
	x.clip_contents = true
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return x


func idade() -> int:
	return mini(95, int(d.idade) + passo * 20)


func mostra() -> void:
	_sujo = true


static func rosto(ficha: Dictionary, idade_: int, roupa: String, jeito: String, w: int, h: int, tipo := "retrato", fecha := false) -> Texture2D:
	var e: Variant = jeito if jeito else "charme"
	if fecha: e = Fisico.EXPRESSOES.get(e, {}).merged({"pisca": 1.0}, true)
	return Fabrica.busto(ficha, {"idade": idade_, "roupa": roupa, "expr": e, "pose": "parado" if tipo == "roupa" else "uma_mao"}, w, h, tipo)


static func corpo(ficha: Dictionary, idade_: int, roupa: String, grande := false) -> Texture2D:
	return Regua.corpo(ficha, {"nasc": 0, "morte": 0, "sexo": "X", "altura": ficha.altura, "roupa": roupa, "id": Fundador.ID}, idade_, roupa, "uma_mao", grande)


static var _sombra: GradientTexture2D


## Escurece atrás da cabeça para o rosto saltar do camarim.
static func _penumbra() -> GradientTexture2D:
	if _sombra == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0.09, 0.03, 0.05, 0.62), Color(0.09, 0.03, 0.05, 0.5), Color(0.09, 0.03, 0.05, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		_sombra = GradientTexture2D.new()
		_sombra.gradient = g
		_sombra.fill = GradientTexture2D.FILL_RADIAL
		_sombra.fill_from = Vector2(0.5, 0.5)
		_sombra.fill_to = Vector2(1.0, 0.5)
		_sombra.width = 256
		_sombra.height = 256
	return _sombra


static func limpa() -> void:
	_sombra = null


func _pede() -> void:
	_sujo = false
	var ficha: Dictionary = d.ficha.duplicate(true)
	ficha.semente = absi(hash(ficha))
	_vem_inteiro = inteiro
	if inteiro:
		_vem = corpo(ficha, idade(), d.roupa, true)
		_vem_fecha = null
	else:
		_vem = rosto(ficha, idade(), d.roupa, d.get("jeito", ""), 660, 825)
		_vem_fecha = rosto(ficha, idade(), d.roupa, d.get("jeito", ""), 660, 825, "retrato", true)


func _process(dt: float) -> void:
	_t += dt
	if _vem and _vem.get_width() > 8 and (_vem_fecha == null or _vem_fecha.get_width() > 8):
		_tex = _vem
		_fecha = _vem_fecha
		_era_inteiro = _vem_inteiro
		_vem = null
		queue_redraw()
	if _sujo and _vem == null: _pede()
	if Ui.calmo: return
	_pisca_em -= dt
	if _pisca_em < -0.13: _pisca_em = randf_range(1.8, 4.6)
	if get_viewport():
		var alvo := (get_local_mouse_position() / size.max(Vector2.ONE) - Vector2(0.5, 0.5)).clampf(-1.6, 1.6)
		_olho = _olho.lerp(alvo, minf(1.0, dt * 3.0))
	queue_redraw()


func _draw() -> void:
	var a := size
	var r := a.x * 1.24
	draw_texture_rect(_penumbra(), Rect2(a.x * 0.5 - r * 0.5, a.y * 0.52 - r * 0.5, r, r), false)
	if _tex:
		if _era_inteiro: _inteiro(a)
		else:
			var h := a.y * 1.18
			var w := h * 0.8
			var sopro := 1.0 + (0.0 if Ui.calmo else sin(_t * 1.7) * 0.0035)
			var p := Vector2((a.x - w) * 0.5, a.y * 0.035) + _olho * Vector2(-7.0, -4.0)
			draw_texture_rect(_fecha if _fecha and _pisca_em < 0.0 else _tex, Rect2(p + Vector2(0, h * (1.0 - sopro)), Vector2(w, h * sopro)), false)
	# o vidro: duas faixas de luz por cima de tudo e a sombra da moldura
	var x := _olho.x * 16.0
	draw_colored_polygon(PackedVector2Array([Vector2(a.x * 0.02 + x, 0), Vector2(a.x * 0.24 + x, 0), Vector2(-a.x * 0.02 + x, a.y), Vector2(-a.x * 0.24 + x, a.y)]), Color(1, 1, 1, 0.045))
	draw_colored_polygon(PackedVector2Array([Vector2(a.x * 0.80 + x, 0), Vector2(a.x * 0.86 + x, 0), Vector2(a.x * 0.60 + x, a.y), Vector2(a.x * 0.54 + x, a.y)]), Color(1, 1, 1, 0.06))
	for i in 6: draw_rect(Rect2(i, i, a.x - 2.0 * i, a.y - 2.0 * i), Color(0.08, 0.02, 0.03, 0.16 - i * 0.022), false, 1.0)


## De corpo inteiro, com a altura marcada na moldura.
func _inteiro(a: Vector2) -> void:
	var h := a.y * 0.97
	var chao := a.y * 0.985
	var f: Font = Ui.texto
	for cm in range(20, 221, 10):
		var y := chao - h * cm / 230.0
		var forte := cm % 50 == 0
		draw_line(Vector2(0, y), Vector2(26.0 if forte else 12.0, y), Color(1, 0.93, 0.78, 0.8 if forte else 0.4), 2.0 if forte else 1.0)
		if forte: draw_string(f, Vector2(32, y + 5), "%d cm" % cm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.93, 0.78, 0.85))
	var topo := chao - h * float(d.ficha.altura) / 230.0
	draw_dashed_line(Vector2(84, topo), Vector2(a.x - 20, topo), Color(1, 0.85, 0.5, 0.45), 1.5, 7.0)
	draw_string(f, Vector2(a.x - 96, topo - 8), "%d cm" % int(d.ficha.altura), HORIZONTAL_ALIGNMENT_RIGHT, 76, 17, Color(1, 0.88, 0.6))
	draw_set_transform(Vector2(a.x * 0.5, chao), 0.0, Vector2(1.0, 0.16))
	draw_circle(Vector2.ZERO, a.x * 0.17, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO)
	var w := h * 120.0 / 230.0
	draw_texture_rect(_tex, Rect2((a.x - w) * 0.5 - _olho.x * 6.0, chao - h, w, h), false)
