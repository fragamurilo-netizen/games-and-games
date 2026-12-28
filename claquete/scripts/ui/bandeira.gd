class_name Bandeira
extends RefCounted
## Bandeiras desenhadas de data/bandeiras.json, em folha de 3 por 2. Quem não tem desenho mostra a sigla.

static func no(iso: String, alt := 14.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(iso)
	t.custom_minimum_size = Vector2(alt * 1.5, alt)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	t.tooltip_text = Banco.pais(iso)
	return t


static func tex(iso: String) -> Texture2D:
	return Fabrica.textura("band|" + iso, func():
		var s := Svg.new()
		desenha(s, iso)
		return s.imagem(72, 48, Rect2(0, 0, 3, 2)))


static func estrela(c: Vector2, r: float, giro := 0.0) -> String:
	var p := PackedVector2Array()
	for i in 10: p.append(c + Vector2.from_angle(-PI / 2 + deg_to_rad(giro) + i * PI / 5) * (r if i % 2 == 0 else r * 0.4))
	return Svg.reta(p)


static func desenha(s: Svg, iso: String) -> void:
	if not Banco.bandeiras.has(iso):
		s.pinta(Svg.ret(0, 0, 3, 2), Color("3a4457"))
		s.pinta(Letras.caminho(iso if iso != "" else "?", "LeagueGothic", 1.5, Vector2(1.5, 1.52), 0.5), Color("a3aebd"))
		return
	for q in Banco.bandeiras[iso]:
		match q[0]:
			"h", "v":
				var tot := 0.0
				for i in q[1].size(): tot += float(q[2][i]) if q.size() > 2 else 1.0
				var a := 0.0
				for i in q[1].size():
					var w := (float(q[2][i]) if q.size() > 2 else 1.0) / tot
					if q[0] == "h": s.pinta(Svg.ret(0, a * 2.0, 3, w * 2.0 + 0.01), Color(q[1][i]))
					else: s.pinta(Svg.ret(a * 3.0, 0, w * 3.0 + 0.01, 2), Color(q[1][i]))
					a += w
			"r": s.pinta(Svg.ret(q[2], q[3], q[4], q[5]), Color(q[1]))
			"d": s.pinta(Svg.oval(Vector2(q[2], q[3]), q[4], q[4]), Color(q[1]))
			"e": s.pinta(estrela(Vector2(q[2], q[3]), q[4], q[5]), Color(q[1]))
			"t": s.pinta(Svg.reta([Vector2(0, 0), Vector2(q[2], 1), Vector2(0, 2)]), Color(q[1]))
			"x":
				s.pinta(Svg.ret(q[3] - q[2] * 0.5, 0, q[2], 2), Color(q[1]))
				s.pinta(Svg.ret(0, 1.0 - q[2] * 0.5, 3, q[2]), Color(q[1]))
			"l":
				s.pinta(Svg.oval(Vector2(q[3], q[4]), q[5], q[5]), Color(q[1]))
				s.pinta(Svg.oval(Vector2(q[3] + q[6], q[4]), q[5] * 0.8, q[5] * 0.8), Color(q[2]))
			"p":
				var p := PackedVector2Array()
				for i in range(0, q[2].size(), 2): p.append(Vector2(q[2][i], q[2][i + 1]))
				s.pinta(Svg.reta(p), Color(q[1]))
			"s":
				for k in [[Vector2(0, 0), Vector2(3, 2)], [Vector2(0, 2), Vector2(3, 0)]]: s.traco(Svg.reta(PackedVector2Array(k), false), Color(q[1]), q[2])
			"u": _uniao(s, q[1], q[2], q[3], q[4])


static func _uniao(s: Svg, x: float, y: float, w: float, h: float) -> void:
	s.recorta(Svg.ret(x, y, w, h))
	s.pinta(Svg.ret(x, y, w, h), Color("012169"))
	var k := h / 2.0
	for c in [[Color.WHITE, 0.4], [Color("c8102e"), 0.14]]:
		for d in [[Vector2(x, y), Vector2(x + w, y + h)], [Vector2(x, y + h), Vector2(x + w, y)]]: s.traco(Svg.reta(PackedVector2Array(d), false), c[0], c[1] * k)
	for c in [[Color.WHITE, 0.66], [Color("c8102e"), 0.4]]:
		s.pinta(Svg.ret(x + w * 0.5 - c[1] * k * 0.5, y, c[1] * k, h), c[0])
		s.pinta(Svg.ret(x, y + h * 0.5 - c[1] * k * 0.5, w, c[1] * k), c[0])
	s.fecha()
