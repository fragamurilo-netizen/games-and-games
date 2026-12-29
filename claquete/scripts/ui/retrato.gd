class_name Retrato
extends Control
## Pessoa num quadro. Foto livre recortada quando existe; senão, o busto ilustrado com os traços da pessoa; estudo a lápis
## para quem não tem aparência registrada na base. A foto nunca é alterada.

const CORES := [Color("3a5a78"), Color("7a5140"), Color("47684f"), Color("6a4a72"), Color("864848"), Color("46686f"), Color("736544"), Color("545a86")]
var p := {}
var tex: Texture2D
var cor := Color.WHITE
var foto := false
var esboco := false


## op: expr, roupa, cor, boneco (desenho mesmo havendo foto), ano (em vez do ano da partida)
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
	var q := Banco.foto_de(r.p.id) if op.get("perfil", false) and not op.get("boneco", false) else []
	var ficha := {} if q.size() else Figurino.ficha(r.p, ano)
	if q.size():
		r.foto = true
		r.tex = Fabrica.textura("foto|" + r.p.id, func(): return Banco.foto(q))
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		r.tooltip_text = "Foto de %s · %s\nWikimedia Commons · recorte do fundo\n%s" % [q[3], q[4], q[5]]
	else:
		r.esboco = ficha.has("esboco")
		if r.esboco:
			r.mouse_filter = Control.MOUSE_FILTER_PASS
			r.tooltip_text = "Estudo a lápis: a base não tem a aparência desta pessoa."
		r.tex = Fabrica.busto(ficha, {"idade": Figurino.idade(r.p, ano), "roupa": op.get("roupa", Figurino.traje(r.p, ano)), "expr": op.get("expr", ["sorriso", "neutro", "charme"][absi(hash(r.p.id)) / 7 % 3])}, int(w * 1.5), int(h * 1.5), op.get("quadro", "retrato"))
	return r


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
	draw_rect(a, Grafite.PAPEL if esboco else cor)
	if not esboco: draw_texture_rect(_fundo(), a, false)
	if tex == null: return
	if foto:
		# encosta embaixo, sem distorcer
		var t := tex.get_size()
		if t.x < 8: return
		var k := minf(size.x / t.x, size.y * 0.97 / t.y) if t.y / t.x > size.y / size.x * 0.8 else size.x / t.x
		k = maxf(k, size.x / t.x * 0.82)
		draw_texture_rect(tex, Rect2(Vector2((size.x - t.x * k) * 0.5, maxf(size.y - t.y * k, size.y * 0.03)), t * k), false)
		return
	draw_texture_rect(tex, a, false)
