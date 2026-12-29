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
var _prova := false
var _gestos := []
var _tempo := 0.0
var _ritmo := 0.0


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
		if r.tex.get_width() < 8: Fabrica.pronta.connect(r._foto_pronta)
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		r.tooltip_text = "Foto de %s · %s\nWikimedia Commons · recorte do fundo\n%s" % [q[3], q[4], q[5]]
	else:
		r.esboco = ficha.has("esboco")
		if r.esboco:
			r.mouse_filter = Control.MOUSE_FILTER_PASS
			r.tooltip_text = "Estudo a lápis: a base não tem a aparência desta pessoa."
		var estilo := {"idade": Figurino.idade(r.p, ano), "roupa": op.get("roupa", Figurino.traje(r.p, ano)), "expr": op.get("expr", ["sorriso", "neutro", "charme", "serio"][absi(hash(r.p.id)) / 7 % 4])}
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
	r.set_process(not r._gestos.is_empty())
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


func _foto_pronta(chave: String) -> void:
	if chave != "foto|" + str(p.id): return
	Fabrica.pronta.disconnect(_foto_pronta)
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
	draw_rect(a, Grafite.PAPEL if esboco else cor)
	if not esboco: draw_texture_rect(_fundo(), a, false)
	if tex == null: return
	if _prova and tex.get_width() > 8:
		var t := tex.get_size()
		var dim := t * maxf(size.x / t.x, size.y / t.y)
		draw_texture_rect(tex, Rect2((size - dim) * Vector2(0.5, 0.23), dim), false)
		return
	if foto:
		# encosta embaixo, sem distorcer
		var t := tex.get_size()
		if t.x < 8: return
		var k := minf(size.x / t.x, size.y * 0.97 / t.y) if t.y / t.x > size.y / size.x * 0.8 else size.x / t.x
		k = maxf(k, size.x / t.x * 0.82)
		draw_texture_rect(tex, Rect2(Vector2((size.x - t.x * k) * 0.5, maxf(size.y - t.y * k, size.y * 0.03)), t * k), false)
		return
	draw_texture_rect(tex, a, false)
