extends SceneTree
## O padrão único do retrato (PortraitStandard): toda fonte sai com o rosto no mesmo lugar.
##   godot --headless --path . -s tools/portrait_standard_test.gd

var fails := 0


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		fails += 1
		print("FALHOU: ", msg)


## Uma "pessoa" desenhada: cabeça (oval) e ombros, em qualquer escala e posição.
func _figure(w: int, h: int, head: Vector2, r: float, bg: Color, alpha: bool) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0) if alpha else bg)
	for y in h:
		for x in w:
			var d := Vector2((x - head.x) / r, (y - head.y) / (r * 1.25))
			var ombros := y > head.y + r * 1.6 and absf(x - head.x) < r * 2.6
			var pescoco := y > head.y and absf(x - head.x) < r * 0.55
			if d.length() < 1.0 or ombros or pescoco:
				img.set_pixel(x, y, Color(0.62, 0.45, 0.36) if not ombros else Color(0.2, 0.25, 0.42))
	return img


func _initialize() -> void:
	var s := float(PortraitStandard.SIDE)
	var box := PortraitStandard.face_box()
	_ok(absf(box.get_center().x - s * 0.5) < 1.0 and absf(box.position.y - s * PortraitStandard.FACE_TOP) < 1.0, "caixa do rosto no lugar do padrão")
	# O quadro em volta de um rosto medido: mesmo tamanho relativo e mesmo lugar, venha de onde vier.
	for face: Rect2 in [Rect2(100, 80, 60, 60), Rect2(400, 300, 200, 200), Rect2(10, 5, 30, 30)]:
		var f := PortraitStandard.frame_for(face, Vector2i(2000, 2000))
		_ok(absf(face.size.y / f.size.y - PortraitStandard.FACE_H) < 0.001, "rosto ocupa FACE_H do quadro")
		_ok(absf((face.position.y - f.position.y) / f.size.y - PortraitStandard.FACE_TOP) < 0.001, "topo do rosto em FACE_TOP")
		_ok(absf((face.get_center().x - f.position.x) / f.size.x - 0.5) < 0.001, "rosto no centro")
	# Recorte transparente nunca é aproximado nem deslocado (a sobra é transparente).
	var cut := PortraitStandard.frame_for(Rect2(0, 0, 100, 100), Vector2i(300, 300))
	_ok(cut.position.x < 0.0 and cut.position.y < 0.0, "recorte transparente fica na régua mesmo saindo da foto")
	# Foto com fundo pequena demais aproxima até ZOOM.
	var tight := PortraitStandard.frame_for(Rect2(50, 50, 200, 200), Vector2i(300, 300), true)
	_ok(tight.size.x < 200.0 / PortraitStandard.FACE_H - 1.0 and tight.size.x <= 200.0 / PortraitStandard.FACE_H * PortraitStandard.ZOOM + 0.5, "foto com fundo aproxima um pouco")
	# Silhuetas de tamanhos e posições diferentes saem com a cabeça no mesmo lugar.
	var tops: Array[float] = []
	var centers: Array[float] = []
	var widths: Array[float] = []
	for spec: Array in [[400, 900, Vector2(200, 120), 60.0], [1200, 900, Vector2(900, 300), 110.0], [300, 300, Vector2(90, 60), 25.0]]:
		var img := _figure(spec[0], spec[1], spec[2], spec[3], Color.BLACK, true)
		var out := PortraitStandard.apply(img)
		_ok(out.get_width() == PortraitStandard.SIDE and out.get_height() == PortraitStandard.SIDE, "quadrado de %d" % PortraitStandard.SIDE)
		var used := out.get_used_rect()
		tops.append(used.position.y / s)
		var row := roundi(used.position.y + s * 0.12)
		var a := -1
		var b := -1
		for x in out.get_width():
			if out.get_pixel(x, row).a > 0.5:
				if a < 0:
					a = x
				b = x
		centers.append((a + b) * 0.5 / s)
		widths.append((b - a) / s)
	tops.sort()
	centers.sort()
	widths.sort()
	_ok(tops[-1] - tops[0] < 0.03, "topo da cabeça igual nos três tamanhos (%.3f a %.3f)" % [tops[0], tops[-1]])
	_ok(absf(centers[0] - 0.5) < 0.03 and absf(centers[-1] - 0.5) < 0.03, "cabeça no centro (%.3f a %.3f)" % [centers[0], centers[-1]])
	_ok(widths[-1] - widths[0] < 0.05, "cabeça do mesmo tamanho (%.3f a %.3f)" % [widths[0], widths[-1]])
	# Fundo liso de estúdio, escuro ou claro, sai; fundo de cena fica.
	for tone: Color in [Color("#1e1e20"), Color("#ececee")]:
		var studio := _figure(500, 600, Vector2(250, 180), 70.0, tone, false)
		studio.convert(Image.FORMAT_RGB8)
		var clean := PortraitStandard.plain_cutout(studio)
		_ok(clean != studio and clean.get_pixel(3, 3).a < 0.01 and clean.get_pixel(250, 180).a > 0.99, "fundo liso %s vira recorte" % tone.to_html(false))
	var scene := _figure(500, 600, Vector2(250, 180), 70.0, Color.BLACK, false)
	scene.fill_rect(Rect2i(0, 0, 500, 40), Color(0.2, 0.5, 0.3))
	scene.convert(Image.FORMAT_RGB8)
	_ok(PortraitStandard.plain_cutout(scene) == scene, "fundo de cena fica")
	print("portrait_standard_test: " + ("tudo certo" if fails == 0 else "%d falha(s)" % fails))
	quit(1 if fails > 0 else 0)
