class_name Retrato
extends Control
## Pessoa num quadro. Foto livre recortada quando existe; busto ilustrado para gente inventada pelo jogo;
## silhueta com as iniciais para quem ainda não tem foto livre. A foto nunca é alterada.

const CORES := [Color("3a5a78"), Color("7a5140"), Color("47684f"), Color("6a4a72"), Color("864848"), Color("46686f"), Color("736544"), Color("545a86")]
var p := {}
var tex: Texture2D
var ini := ""
var cor := Color.WHITE
var foto := false


## op: expr, roupa, cor, inteiro (mostra tudo sem cortar embaixo)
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
	var q := Banco.foto_de(r.p.id)
	if q.size():
		r.foto = true
		r.tex = Fabrica.textura("foto|" + r.p.id, func(): return Banco.foto(q))
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		r.tooltip_text = "Foto: %s (%s), Wikimedia Commons" % [q[3], q[4]]
	elif r.p.get("ficticio", false):
		var idade := m.ano() - int(r.p.nasc)
		r.tex = Fabrica.busto(Figurino.ficticia(r.p), {"idade": clampi(idade, 18, 95), "roupa": op.get("roupa", "blazer" if hash(r.p.id) % 2 else "camisa"), "expr": op.get("expr", "sorriso")}, int(w * 1.5), int(h * 1.5))
	else:
		var partes: PackedStringArray = String(r.p.nome).split(" ", false)
		r.ini = (partes[0].left(1) + (partes[-1].left(1) if partes.size() > 1 else "")).to_upper()
		r.tex = Fabrica.textura("silhueta|%s|%d" % [r.p.sexo, int(h)], func(): return _silhueta(int(w * 1.5), int(h * 1.5), r.p.sexo == "F"))
	return r


static func _silhueta(w: int, h: int, fem: bool) -> Image:
	var s := Svg.new()
	var c := Color(0.05, 0.06, 0.09, 0.62)
	if fem: s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.8, -0.2), Vector2(-0.62, -0.92), Vector2(0, -1.14), Vector2(0.62, -0.92), Vector2(0.8, -0.2), Vector2(0.86, 0.75), Vector2(0.5, 1.2), Vector2(-0.5, 1.2), Vector2(-0.86, 0.75)]), true), c)
	else: s.pinta(Svg.oval(Vector2(0, -0.12), 0.7, 0.92) + Svg.oval(Vector2(-0.7, -0.02), 0.1, 0.17) + Svg.oval(Vector2(0.7, -0.02), 0.1, 0.17), c)
	var o := 1.65 if fem else 1.95
	s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.34, 0.6), Vector2(-0.36, 1.12), Vector2(-o * 0.72, 1.42), Vector2(-o, 1.9), Vector2(-o * 1.06, 4), Vector2(o * 1.06, 4), Vector2(o, 1.9), Vector2(o * 0.72, 1.42), Vector2(0.36, 1.12), Vector2(0.34, 0.6)]), true), c)
	var alt := 3.7
	return s.imagem(w, h, Rect2(-alt * w / h * 0.5, -1.45, alt * w / h, alt))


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
	if foto:
		# encosta embaixo, sem distorcer
		var t := tex.get_size()
		if t.x < 8: return
		var k := minf(size.x / t.x, size.y * 0.97 / t.y) if t.y / t.x > size.y / size.x * 0.8 else size.x / t.x
		k = maxf(k, size.x / t.x * 0.82)
		draw_texture_rect(tex, Rect2(Vector2((size.x - t.x * k) * 0.5, maxf(size.y - t.y * k, size.y * 0.03)), t * k), false)
		return
	draw_texture_rect(tex, a, false)
	if ini != "":
		var n := int(size.y * 0.24)
		draw_string(Ui.titulo, Vector2(size.x * 0.08, size.y - n * 0.32), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, n, Color(1, 1, 1, 0.85))
