class_name Vinheta
extends Control
## Cartela vetorial de abertura. O filme guarda uma cópia da marca da data da produção.

const SIMBOLOS := ["Sol nascente", "Rolo de filme", "Estrela do norte", "Montanhas"]
const MOVIMENTOS := ["Nascer do sol", "Projeção", "Giro de bobina"]
const PALETAS := [["142736", "f1ddbf"], ["542339", "f9d9a8"], ["214e42", "d8f0b5"], ["e4cfb5", "242338"],
	["192536", "81dfdf"], ["371f43", "fac7db"], ["171717", "f2efe8"], ["171e38", "ff967e"]]
var marca := {}
var tempo := 0.0
var som := false          ## toca a abertura escolhida ao repetir
var fica := 2.5           ## quanto dura a animação desta marca
var _notas := []
var _vozes: Array[AudioStreamPlayer] = []


static func nova(d: Dictionary, animada := true) -> Vinheta:
	var c := Vinheta.new()
	c.marca = d.duplicate(true)
	c.custom_minimum_size = Vector2(176, 100)
	c.clip_contents = true
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.fica = duracao(d)
	c.tempo = 0.0 if animada and not Ui.calmo else c.fica
	c.set_process(animada or not d.get("logo", {}).is_empty())
	return c


static func duracao(d: Dictionary) -> float:
	return Logotipo.DUR if not d.get("logo", {}).is_empty() else 2.5


func repetir() -> void:
	fica = duracao(marca)
	tempo = fica if Ui.calmo else 0.0
	_notas = Logotipo.TOQUES.get(marca.get("logo", {}).get("toque", ""), ["", []])[1].duplicate() if som else []
	for v in _vozes: v.stop()
	set_process(true)
	queue_redraw()


func _process(dt: float) -> void:
	var tem: bool = not marca.get("logo", {}).is_empty()
	if tem and is_visible_in_tree() and size.x > 4 and not Logotipo.pronto(marca, size.x):   # o relógio espera as letras ficarem prontas
		queue_redraw()
		return
	tempo = minf(fica, tempo + minf(dt, 0.1))
	while _notas and _notas[0][0] <= tempo: _nota(_notas.pop_front())
	queue_redraw()
	if tempo >= fica: set_process(false)


func _nota(q: Array) -> void:
	var v: AudioStreamPlayer = null
	for x in _vozes: if not x.playing: v = x
	if v == null:
		if _vozes.size() >= 10: return
		v = AudioStreamPlayer.new()
		add_child(v)
		_vozes.append(v)
	v.stream = Som.amostra(q[1])
	v.pitch_scale = pow(2.0, float(q[2]) / 12.0)
	v.volume_db = linear_to_db(float(q[3]) * 0.55)
	v.play()
	if q[1] in ["projetor", "drone"]: get_tree().create_timer(1.4).timeout.connect(v.stop)


func _draw() -> void:
	desenha(self, marca, Rect2(Vector2.ZERO, size), tempo)


static func desenha(c: Control, d: Dictionary, a: Rect2, t := 2.5) -> void:
	if not d.get("logo", {}).is_empty():
		Logotipo.desenha(c, d, a, t)
		return
	var cor: Array = d.get("cores", PALETAS[0])
	var fundo := Color(cor[0])
	c.draw_rect(a, fundo)
	var v: int = d.get("vinheta", 0)
	var u := smoothstep(0, 1.35, t)
	var tinta := Color(Color(cor[1]), smoothstep(0.0, 0.55, t))
	var h := minf(a.size.y, a.size.x * 0.73)
	var w := a.size.x * 0.86
	var o := a.get_center()
	var p := o - Vector2(0, h * 0.14)
	var r := h * 0.156
	if v == 0: p.y += r * (1 - u)
	if v == 1:
		r *= 0.2 + u * 0.8
		for i in 2:
			var quina := a.position + Vector2(i * a.size.x, a.size.y)
			c.draw_colored_polygon(PackedVector2Array([quina, p + Vector2(-r, -r), p + Vector2(r, -r)]), Color(tinta, 0.12 * sin(u * PI)))
	var giro := (u - 1) * TAU if v == 2 else 0.0
	c.draw_arc(p, r * 1.1, -PI * 0.5, -PI * 0.5 + u * TAU, 90, tinta, maxf(1, r * 0.04), true)
	match int(d.get("simbolo", 0)):
		0:
			for i in 15:
				var dir := Vector2.from_angle(giro + PI + i * PI / 14)
				c.draw_line(p + dir * r * 0.55, p + dir * r * 0.91, tinta, r * 0.06, true)
			c.draw_arc(p, 0.38 * r, giro + PI, giro + TAU, 30, tinta, r * 0.11, true)
			for i in 4:
				var y := (0.12 + 0.19 * i) * r
				var x := sqrt(r * r * 0.81 - y * y)
				c.draw_line(p + Vector2(-x, y).rotated(giro), p + Vector2(x, y).rotated(giro), tinta, r * 0.07, true)
		1:
			c.draw_circle(p, r * 0.95, tinta, true, -1, true)
			for i in 5: c.draw_circle(p + Vector2.from_angle(giro + i * TAU / 5) * r * 0.58, r * 0.27, fundo, true, -1, true)
			c.draw_circle(p, r * 0.12, fundo)
		2:
			var estrela := PackedVector2Array()
			for i in 16: estrela.append(p + Vector2.from_angle(giro + i * PI / 8) * r * (0.96 if i % 4 == 0 else (0.58 if i % 2 == 0 else 0.2)))
			if r > 1: c.draw_colored_polygon(estrela, tinta)
		3:
			for i in 2:
				var pts := PackedVector2Array()
				for pt in [Vector2(-0.81, 0.39), Vector2(-0.18, -0.68), Vector2(0.46, 0.39)]:
					pts.append(p + Vector2(pt.x * (1 if i == 0 else -1), pt.y * (1.0 if i == 0 else 0.73)).rotated(giro) * r)
				c.draw_colored_polygon(pts, tinta)
				c.draw_polyline(pts, fundo, r * 0.06, true)
	var sub := Color(tinta, smoothstep(0.6, 1.45, t))
	for dir in [-1, 1]:
		c.draw_line(p + Vector2(dir * h * 0.23, 0), p + Vector2(dir * minf(h * 0.49, w * 0.47) * u, 0), sub, 1.0)
	_linha(c, Ui.titulo, String(d.get("nome", "")).to_upper(), o.y + h * 0.225, o.x, w, h * 0.18, sub)
	_linha(c, Ui.forte, d.get("lema", ""), o.y + h * 0.349, o.x, w, h * 0.056, Color(tinta, smoothstep(1.05, 1.9, t)))


static func _linha(c: Control, fonte: Font, texto: String, y: float, x: float, w: float, alvo: float, tinta: Color) -> void:
	var tamanho := maxi(6, int(alvo))
	var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	tamanho = maxi(6, int(tamanho * minf(1, w / maxf(1, largura))))
	c.draw_string(fonte, Vector2(x - w * 0.5, y), texto, HORIZONTAL_ALIGNMENT_CENTER, w, tamanho, tinta)
