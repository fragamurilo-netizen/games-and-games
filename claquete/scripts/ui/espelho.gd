class_name Espelho
extends Control
## O reflexo de quem está sendo criado. Pisca, respira e acompanha o cursor de leve.
## Mostra o rosto, o corpo inteiro com régua ou a foto de estúdio autografada, a que sai no jogo.
## A imagem só troca quando a nova fica pronta: arrastar um controle nunca deixa o espelho vazio.

const POSE := {"expr": "charme", "pose": "uma_mao", "cena": "retrato", "fundo": 1, "vira": 0, "ergue": 0, "pende": 0}
var d := {}
var ano := 2027
var passo := 0              ## 0 agora, 1 com vinte anos a mais, 2 com quarenta
var modo := "rosto"         ## rosto, corpo ou foto
var _tex: Texture2D
var _fecha: Texture2D       ## a mesma imagem com os olhos fechados
var _vem: Texture2D
var _vem_fecha: Texture2D
var _vem_modo := "rosto"
var _era := "rosto"
var _sujo := true
var _t := 0.0
var _pisca_em := 2.4
var _olho := Vector2.ZERO
var _letra: Font            ## a assinatura da foto: solta depois do desenho, a fonte some da tela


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


## A pose da foto oficial, com o que a pessoa ainda não escolheu.
static func pose(ficha: Dictionary) -> Dictionary:
	return POSE.merged(ficha.get("retrato", {}), true)


## Um rosto pronto para usar em miniaturas. "tipo" é o recorte do corpo: retrato, cara, peito, roupa, rosto.
## Sem cenário atrás e sem giro: a foto posada é a função foto.
static func rosto(ficha: Dictionary, idade_: int, roupa: String, expr: String, w: int, h: int, tipo := "retrato", fecha := false) -> Texture2D:
	var f := ficha.duplicate()
	f.erase("retrato")
	var e: Variant = expr if expr else pose(ficha).expr
	if fecha: e = Fisico.EXPRESSOES.get(e, {}).merged({"pisca": 1.0}, true)
	return Fabrica.busto(f, {"idade": idade_, "roupa": roupa, "expr": e, "pose": "parado" if tipo == "roupa" else "uma_mao", "solto": true}, w, h, tipo)


## A foto oficial: luz, fundo, giro e expressão que a pessoa escolheu.
static func foto(ficha: Dictionary, idade_: int, roupa: String, w: int, h: int) -> Texture2D:
	var f := ficha
	if not f.has("retrato"): f = ficha.merged({"retrato": POSE.duplicate()})
	return Fabrica.busto(f, {"idade": idade_, "roupa": roupa, "expr": pose(f).expr}, w, h, "retrato")


static func corpo(ficha: Dictionary, idade_: int, roupa: String, grande := false, em := "") -> Texture2D:
	return Regua.corpo(ficha, {"nasc": 0, "morte": 0, "sexo": "X", "altura": ficha.altura, "roupa": roupa, "id": Fundador.ID}, idade_, roupa, em if em else str(pose(ficha).pose), grande)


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
	_vem_modo = modo
	_vem_fecha = null
	match modo:
		"corpo": _vem = corpo(ficha, idade(), d.roupa, true)
		"foto": _vem = foto(ficha, idade(), d.roupa, 640, 800)
		_:
			_vem = rosto(ficha, idade(), d.roupa, "", 660, 825)
			_vem_fecha = rosto(ficha, idade(), d.roupa, "", 660, 825, "retrato", true)


func _process(dt: float) -> void:
	_t += dt
	if _vem and _vem.get_width() > 8 and (_vem_fecha == null or _vem_fecha.get_width() > 8):
		_tex = _vem
		_fecha = _vem_fecha
		_era = _vem_modo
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
		match _era:
			"corpo": _inteiro(a)
			"foto": _posada(a)
			_:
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


## A foto de divulgação presa no espelho com fita, assinada à mão.
func _posada(a: Vector2) -> void:
	var h := a.y * 0.9
	var w := h * 0.8
	draw_set_transform(a * 0.5 + _olho * Vector2(-4, -3), -0.022, Vector2.ONE)
	var r := Rect2(-w * 0.5, -h * 0.5, w, h)
	for i in 5: draw_rect(r.grow(12.0 - i * 2.0).abs(), Color(0, 0, 0, 0.09))
	draw_rect(Rect2(r.position + Vector2(5, 9), r.size), Color(0, 0, 0, 0.3))
	draw_rect(r, Color("f7f1e2"))
	var f := r.grow(-13)
	draw_texture_rect(_tex, f, false)
	draw_rect(f, Color(0, 0, 0, 0.3), false, 1.0)
	for l in [-1.0, 1.0]:
		var c := Vector2(l * w * 0.44, -h * 0.485)
		var q := Vector2.from_angle(l * 0.72)
		var n := q.orthogonal()
		draw_colored_polygon(PackedVector2Array([c - q * 40 - n * 12, c + q * 40 - n * 12, c + q * 40 + n * 12, c - q * 40 + n * 12]), Color(1, 0.96, 0.8, 0.42))
	var nome: String = d.get("artistico", "").strip_edges() if d.get("artistico", "").strip_edges() else str(d.get("civil", ""))
	var arq := "res://assets/fontes/%s.ttf" % Vivencia.ASSINATURAS.get(d.get("assinatura", "fina"), Vivencia.ASSINATURAS.fina)[0]
	if _letra == null or _letra.resource_path != arq: _letra = load(arq)
	var letra := _letra
	var tam := 58
	while tam > 24 and letra.get_string_size(Fala.t(nome), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > w * 0.74: tam -= 2
	draw_set_transform(a * 0.5 + _olho * Vector2(-4, -3), -0.1, Vector2.ONE)
	for k in [[Vector2(1.5, 2.0), Color(0, 0, 0, 0.45)], [Vector2.ZERO, Color("fffaf0")]]: draw_string(letra, Vector2(-w * 0.40, h * 0.40) + k[0], Fala.t(nome), HORIZONTAL_ALIGNMENT_LEFT, -1, tam, k[1])
	draw_set_transform(Vector2.ZERO)


## De corpo inteiro, com a altura marcada na moldura.
func _inteiro(a: Vector2) -> void:
	var h := a.y * 0.97
	var chao := a.y * 0.985
	var f: Font = Ui.texto
	for cm in range(20, 221, 10):
		var y := chao - h * cm / 230.0
		var forte := cm % 50 == 0
		draw_line(Vector2(0, y), Vector2(26.0 if forte else 12.0, y), Color(1, 0.93, 0.78, 0.8 if forte else 0.4), 2.0 if forte else 1.0)
		if forte: draw_string(f, Vector2(32, y + 5), Fala.t("%d cm" % cm), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.93, 0.78, 0.85))
	var topo := chao - h * float(d.ficha.altura) / 230.0
	draw_dashed_line(Vector2(84, topo), Vector2(a.x - 20, topo), Color(1, 0.85, 0.5, 0.45), 1.5, 7.0)
	draw_string(f, Vector2(a.x - 96, topo - 8), Fala.t("%d cm" % int(d.ficha.altura)), HORIZONTAL_ALIGNMENT_RIGHT, 76, 17, Color(1, 0.88, 0.6))
	draw_set_transform(Vector2(a.x * 0.5, chao), 0.0, Vector2(1.0, 0.16))
	draw_circle(Vector2.ZERO, a.x * 0.17, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO)
	var w := h * 120.0 / 230.0
	draw_texture_rect(_tex, Rect2((a.x - w) * 0.5 - _olho.x * 6.0, chao - h, w, h), false)
