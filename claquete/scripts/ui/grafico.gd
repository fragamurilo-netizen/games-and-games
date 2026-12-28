class_name Grafico
extends Control
## Série única: colunas (bilheteria por semana) ou linha (caixa ao longo do tempo).

var valores := []
var em_linha := false
var fmt: Callable


static func novo(v: Array, linha: bool, formato: Callable, altura := 150) -> Grafico:
	var g := Grafico.new()
	g.valores = v
	g.em_linha = linha
	g.fmt = formato
	g.custom_minimum_size = Vector2(200, altura)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.mouse_exited.connect(g.queue_redraw)
	return g


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		queue_redraw()


func _draw() -> void:
	if valores.is_empty():
		return
	var topo: float = maxf(0.001, valores.max())
	var base: float = minf(0.0, valores.min())
	var x0 := 92.0
	var a := Rect2(x0, 8, size.x - x0 - 4, size.y - 16)
	var y := func(v: float) -> float: return a.end.y - (v - base) / (topo - base) * a.size.y
	for i in 3:
		var v := lerpf(base, topo, i / 2.0)
		draw_line(Vector2(a.position.x, y.call(v)), Vector2(a.end.x, y.call(v)), Ui.LINHA, 1)
		draw_string(Ui.texto, Vector2(0, y.call(v) + 5), fmt.call(v), HORIZONTAL_ALIGNMENT_RIGHT, x0 - 8, 13, Ui.CINZA)
	var n := valores.size()
	var passo := a.size.x / maxf(1, n if not em_linha else n - 1)
	var mx := get_local_mouse_position()
	var alvo := -1
	if Rect2(Vector2.ZERO, size).has_point(mx) and mx.x > x0:
		alvo = clampi(int((mx.x - a.position.x) / passo + (0.5 if em_linha else 0.0)), 0, n - 1)
	if em_linha:
		var pts := PackedVector2Array()
		for i in n: pts.append(Vector2(a.position.x + passo * i, y.call(valores[i])))
		if n > 1: draw_polyline(pts, Ui.VINHO2, 2.0, true)
		if alvo >= 0: draw_circle(pts[alvo], 5, Ui.VINHO2, true, -1, true)
	else:
		var larg := minf(46.0, passo - 3)
		for i in n:
			draw_rect(Rect2(a.position.x + passo * i, y.call(valores[i]), larg, a.end.y - y.call(valores[i])), Ui.VINHO if i == alvo else Ui.VINHO2)
	if alvo >= 0:
		var t: String = fmt.call(valores[alvo]) if em_linha else "Semana %d: %s" % [alvo + 1, fmt.call(valores[alvo])]
		var lt := Ui.forte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16
		var px := clampf(mx.x + 10, x0, size.x - lt)
		draw_rect(Rect2(px, 8, lt, 26), Ui.TINTA)
		draw_string(Ui.forte, Vector2(px + 8, 26), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
