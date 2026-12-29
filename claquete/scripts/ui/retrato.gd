class_name Retrato
extends Control
## Pessoa num quadro, sempre desenhada pelo motor 2D: busto ilustrado com os traços da pessoa. Quando a base não
## descreve a pessoa em detalhe, o retrato é aproximado e a dica diz isso. O jogo não usa fotografia.

const CORES := [Color("3a5a78"), Color("7a5140"), Color("47684f"), Color("6a4a72"), Color("864848"), Color("46686f"), Color("736544"), Color("545a86")]
var p := {}
var tex: Texture2D
var cor := Color.WHITE
var aprox := false
var _prova := false
var _gestos := []
var _tempo := 0.0
var _ritmo := 0.0


## op: expr, roupa, cor, ano (em vez do ano da partida)
static func novo(m: Mundo, id: Variant, w := 96.0, h := 0.0, op := {}) -> Retrato:
	var r := Retrato.new()
	r.p = id if id is Dictionary else m.pessoa(id)
	h = h if h > 0.0 else w * 1.25
	r.custom_minimum_size = Vector2(w, h)
	r.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r.clip_contents = true
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if r.p.is_empty(): return r
	r.cor = op.get("cor", CORES[absi(hash(r.p.id)) % CORES.size()])
	var ano: int = op.get("ano", m.ano())
	var ficha := Figurino.ficha(r.p, ano)
	r.aprox = ficha.has("aprox")
	if r.aprox:
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		r.tooltip_text = "Retrato aproximado, pelo país, idade, altura e peso: a base ainda não descreve o rosto desta pessoa."
	var estilo := {"idade": Figurino.idade(r.p, ano), "roupa": op.get("roupa", m.roupa_de(r.p, ano)), "expr": op.get("expr", r.p.get("ficha_propria", {}).get("retrato", {}).get("expr", ["sorriso", "neutro", "charme", "serio"][absi(hash(r.p.id)) / 7 % 4]))}
	for k in ["giro_teste", "luz_teste"]:
		if op.has(k): estilo[k] = op[k]
	r._prova = op.has("luz_teste")
	var zoom := 1.5 if w < 150 else 1.85
	r.tex = Fabrica.busto(ficha, estilo, int(w * zoom), int(h * zoom), op.get("quadro", "retrato"))
	if op.get("conversa", false) and r.p.get("ficticio", false):
		r._ritmo = 3.45 + float(ficha.semente % 13) / 12.0
		r._gestos = [r.tex]
		for e in [{"pisca": 1.0}, {"abre": 0.27, "sobr": 0.06}, {"abre": 0.48, "sobr": 0.17}, {"cenho": -0.4, "sorriso": 0.09}]:
			r._gestos.append(Fabrica.busto(ficha, estilo.merged({"expr": e}, true), int(w * zoom), int(h * zoom), "retrato"))
	r.set_process(not r._gestos.is_empty() and not Ui.calmo)
	return r


## Expressões redesenhadas pelo motor, sem deformar a textura.
func _process(delta: float) -> void:
	if _gestos.is_empty() or not is_visible_in_tree(): return
	if _tempo == 0.0 and _gestos.any(func(x): return x.get_width() < 8): return
	_tempo += delta
	var i := 0
	if _tempo < 3.4:
		var fase := sin(_tempo * 21.0) + 0.6 * sin(_tempo * 11.0)
		if fase > -0.12 and fmod(_tempo, 1.86) < 1.3: i = 2 if fase < 0.82 else 3
	elif fmod(_tempo, _ritmo * 2.0) > _ritmo: i = 4
	if fposmod(_tempo + 1.9, _ritmo) < 0.125: i = 1
	if tex != _gestos[i]:
		tex = _gestos[i]
		queue_redraw()


static var _grad: GradientTexture2D


static func _fundo() -> GradientTexture2D:
	if _grad == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.02), Color(0, 0, 0, 0.42)])
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		_grad = GradientTexture2D.new()
		_grad.gradient = g
		_grad.fill_from = Vector2(0.5, 0)
		_grad.fill_to = Vector2(0.5, 1)
		_grad.width = 8
		_grad.height = 64
	return _grad


func _draw() -> void:
	var a := Rect2(Vector2.ZERO, size)
	draw_rect(a, cor)
	draw_texture_rect(_fundo(), a, false)
	if tex == null: return
	if _prova and tex.get_width() > 8:
		var t := tex.get_size()
		var dim := t * maxf(size.x / t.x, size.y / t.y)
		draw_texture_rect(tex, Rect2((size - dim) * Vector2(0.5, 0.23), dim), false)
		return
	draw_texture_rect(tex, a, false)
