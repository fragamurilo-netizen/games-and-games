class_name Produto
extends Control
## Um artigo da loja do selo, desenhado com a arte do próprio filme: camiseta, livro, vinil, objeto de cena, serigrafia ou vela.

const L := 200.0


static func novo(m: Mundo, f: Dictionary, tipo: String, tam := 130.0) -> Produto:
	var p := Produto.new()
	p.custom_minimum_size = Vector2(tam, tam)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var e := Poster.ficha(m, f)
	var pal: Array = e.get("paleta", e.get("cores", [])) if e.get("paleta", []) is Array else []
	var k := absi(hash(f.id))
	var cor := Color(pal[0]) if pal.size() and str(pal[0]).is_valid_html_color() else Pecas.cor_genero(f.genero).darkened(0.35)
	var acento := Color(pal[1]) if pal.size() > 1 and str(pal[1]).is_valid_html_color() else Pecas.cor_genero(f.genero).lightened(0.4)
	var chave := "prod|%s|%s|%s|%d" % [tipo, cor.to_html(), acento.to_html(), k % 4]
	var fundo := TextureRect.new()
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fundo.texture = Fabrica.textura(chave, func(): return desenho(tipo, cor, acento, k % 4))
	p.add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var arte: Array = {"camiseta": [74, 62, 52], "livro": [58, 26, 92], "vinil": [18, 40, 0], "objeto": [], "cartaz": [48, 12, 104], "vela": [79, 106, 42]}[tipo]
	if arte:
		var q := Poster.novo(m, f, 160)
		q.texture = Capa.textura(e, 240)
		q.custom_minimum_size = Vector2.ZERO
		if tipo == "vinil":   # a capa do disco é quadrada: usa o miolo do cartaz
			var at := AtlasTexture.new()
			q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			arte = [16, 42, 118]
			q.set_meta("alto", 118.0)
			at = null
		p.add_child(q)
		var w: float = arte[2]
		var h: float = q.get_meta("alto", w * 1.5)
		var z := tam / L
		q.position = Vector2(arte[0], arte[1]) * z
		q.size = Vector2(w, h) * z
	return p


static func desenho(tipo: String, cor: Color, ac: Color, k: int) -> Image:
	var s := Svg.new()
	var sombra := Color(0, 0, 0, 0.28)
	match tipo:
		"camiseta":
			var pano: Color = [Color("23242a"), Color("efe9db"), cor.darkened(0.25), Color("3a4a45")][k]
			var d := "M7000.0 3400.0 C8400.0 4800.0 11600.0 4800.0 13000.0 3400.0 L16600.0 4800.0 L18800.0 8800.0 L16000.0 10200.0 L15200.0 9000.0 L15400.0 18200.0 C12000.0 19000.0 8000.0 19000.0 4600.0 18200.0 L4800.0 9000.0 L4000.0 10200.0 L1200.0 8800.0 L3400.0 4800.0 Z"
			s.borrao(Vector2(100, 186), 66, 7, sombra)
			s.pinta(d, pano)
			s.traco("M7000.0 3400.0 C8400.0 5400.0 11600.0 5400.0 13000.0 3400.0", pano.darkened(0.3), 5)
			s.traco("M4800.0 9000.0 L4600.0 12000.0 M15200.0 9000.0 L15400.0 12000.0", pano.darkened(0.25), 2)
			s.forma("M4600.0 18200.0 C6000.0 15000.0 5400.0 12000.0 6200.0 10400.0 C5800.0 14000.0 7000.0 16000.0 6400.0 18600.0 Z", "#000", 0.10)
			s.forma("M15400.0 18200.0 C14200.0 15000.0 14800.0 12000.0 14000.0 10400.0 C14200.0 14000.0 13200.0 16000.0 13800.0 18600.0 Z", "#000", 0.10)
			s.forma("M3400.0 4800.0 L1200.0 8800.0 L2400.0 9300.0 L4600.0 6000.0 Z", "#fff", 0.06)
		"livro":
			s.borrao(Vector2(104, 172), 70, 9, sombra)
			s.pinta("M5000.0 2000.0 L5600.0 1400.0 L15800.0 1400.0 L15800.0 16000.0 L15000.0 16800.0 L5000.0 16800.0 Z", Color("e9e2d0"))
			s.traco("M15400.0 2000.0 L15400.0 16200.0 M15700.0 1700.0 L15700.0 16000.0", Color("bdb39a"), 1.2)
			s.pinta(Svg.ret(44, 20, 108, 148, 3), cor.darkened(0.2))
			s.pinta(Svg.ret(44, 20, 11, 148, 2), cor.darkened(0.45))
			s.traco("M5700.0 2000.0 L5700.0 16800.0", Color(1, 1, 1, 0.14), 1.4)
		"vinil":
			s.borrao(Vector2(100, 166), 80, 8, sombra)
			s.pinta(Svg.oval(Vector2(128, 101), 57, 57), Color("15151a") if k % 2 else ac.darkened(0.15))
			for r in [52, 47, 42, 37, 32, 27]: s.traco(Svg.oval(Vector2(128, 101), r, r), Color(1, 1, 1, 0.10) if r % 2 else Color(0, 0, 0, 0.22), 1.1)
			s.forma("M12800.0 10100.0 L17600.0 6600.0 A5800.0 5800.0 0 0 1 18500.0 9200.0 Z", "#fff", 0.13)
			s.pinta(Svg.oval(Vector2(128, 101), 19, 19), cor)
			s.pinta(Svg.oval(Vector2(128, 101), 3, 3), Color("f4efe2"))
			s.pinta(Svg.ret(14, 40, 122, 122, 2), Color("0d0d10"))
		"cartaz":
			s.borrao(Vector2(100, 178), 58, 7, sombra)
			s.pinta(Svg.ret(41, 5, 118, 176, 1), Color("f6f1e4"))
			s.traco(Svg.ret(41, 5, 118, 176, 1), Color("cfc6b0"), 1)
			s.traco("M5000.0 17500.0 C5600.0 17100.0 6000.0 17700.0 6600.0 17300.0 C7000.0 17100.0 7400.0 17600.0 8000.0 17400.0", Color("4a4a52"), 1.2)
			s.traco("M13600.0 17400.0 L15000.0 17400.0", Color("4a4a52"), 1.2)
		"vela":
			s.borrao(Vector2(100, 184), 52, 8, sombra)
			s.borrao(Vector2(100, 40), 34, 34, Color(1.0, 0.76, 0.32, 0.5))
			s.pinta("M10000.0 2200.0 C11000.0 3800.0 10900.0 5000.0 10000.0 5400.0 C9100.0 5000.0 9000.0 3800.0 10000.0 2200.0 Z", Color("ffc64d"))
			s.pinta("M10000.0 3400.0 C10500.0 4300.0 10400.0 5000.0 10000.0 5200.0 C9600.0 5000.0 9500.0 4300.0 10000.0 3400.0 Z", Color("fff3c9"))
			s.traco("M10000.0 5200.0 L10000.0 7200.0", Color("3a2d22"), 2.4)
			s.pinta("M5600.0 7000.0 L14400.0 7000.0 L14000.0 17600.0 C13000.0 18600.0 7000.0 18600.0 6000.0 17600.0 Z", ac.lerp(Color("f2e6cf"), 0.55))
			s.pinta(Svg.oval(Vector2(100, 70), 44, 10), ac.lerp(Color("fff8e8"), 0.75))
			s.pinta(Svg.oval(Vector2(100, 71), 30, 6), ac.lerp(Color("f2d9a8"), 0.5))
			s.forma("M5600.0 7000.0 L7000.0 8000.0 L7200.0 18000.0 C6600.0 18000.0 6200.0 17800.0 6000.0 17600.0 Z", "#fff", 0.22)
			s.forma("M14400.0 7000.0 L13000.0 8000.0 L12800.0 18100.0 C13400.0 18000.0 13800.0 17800.0 14000.0 17600.0 Z", "#000", 0.13)
			s.pinta(Svg.ret(74, 101, 52, 73, 2), Color("f6f1e4"))
		"objeto":
			s.borrao(Vector2(100, 178), 62, 8, sombra)
			s.pinta(Svg.ret(38, 150, 124, 26, 4), Color("2b221c"))
			s.pinta(Svg.ret(74, 158, 52, 11, 2), Color("d8b45a"))
			match k:
				0:   # chave antiga
					s.traco(Svg.oval(Vector2(100, 48), 22, 22), Color("c9a24a"), 9)
					s.traco("M10000.0 7000.0 L10000.0 14600.0", Color("c9a24a"), 10)
					s.traco("M10000.0 12400.0 L12200.0 12400.0 M10000.0 14000.0 L11600.0 14000.0", Color("c9a24a"), 8)
					s.traco("M9700.0 7200.0 L9700.0 14400.0", Color(1, 1, 1, 0.35), 2)
				1:   # máscara
					s.pinta("M5800.0 4000.0 C8000.0 2400.0 12000.0 2400.0 14200.0 4000.0 C14600.0 9200.0 12800.0 13200.0 10000.0 14600.0 C7200.0 13200.0 5400.0 9200.0 5800.0 4000.0 Z", Color("e8dfcc"))
					s.pinta("M7000.0 7000.0 C8000.0 6000.0 9000.0 6200.0 9400.0 7400.0 C8400.0 8000.0 7600.0 8000.0 7000.0 7000.0 Z M13000.0 7000.0 C12000.0 6000.0 11000.0 6200.0 10600.0 7400.0 C11600.0 8000.0 12400.0 8000.0 13000.0 7000.0 Z", Color("1b1a1d"))
					s.traco("M8000.0 11000.0 C9200.0 12200.0 10800.0 12200.0 12000.0 11000.0", cor.darkened(0.1), 4)
					s.pinta("M9400.0 7800.0 L10000.0 9800.0 L10600.0 7800.0 Z", Color("cdbfa4"))
					s.forma("M14200.0 4000.0 C14600.0 9200.0 12800.0 13200.0 10000.0 14600.0 C12200.0 11800.0 13000.0 8000.0 12600.0 3200.0 Z", "#000", 0.12)
				2:   # rolo de filme
					s.pinta(Svg.oval(Vector2(100, 88), 58, 58), Color("9aa0a8"))
					s.traco(Svg.oval(Vector2(100, 88), 55, 55), Color("5c6169"), 3)
					for i in 5: s.pinta(Svg.oval(Vector2(100, 88) + Vector2(0, -34).rotated(TAU * i / 5.0), 13, 13), Color("22242a"))
					s.pinta(Svg.oval(Vector2(100, 88), 8, 8), Color("22242a"))
					s.forma("M4600.0 7000.0 A5800.0 5800.0 0 0 1 12000.0 3400.0 L10800.0 6000.0 A3400.0 3400.0 0 0 0 6800.0 8000.0 Z", "#fff", 0.2)
				_:   # caixinha de música
					s.pinta("M5200.0 9800.0 L14800.0 9800.0 L14800.0 14800.0 L5200.0 14800.0 Z", cor.darkened(0.1))
					s.pinta("M5200.0 9800.0 L6200.0 4400.0 L15800.0 4400.0 L14800.0 9800.0 Z", cor.darkened(0.35))
					s.pinta("M6400.0 9200.0 L7100.0 5200.0 L14600.0 5200.0 L13900.0 9200.0 Z", ac.lerp(Color("f3e7d0"), 0.4))
					s.traco("M10000.0 9800.0 L10000.0 7200.0", Color("d8b45a"), 3)
					s.pinta("M10000.0 5000.0 C10800.0 5600.0 10600.0 6600.0 10000.0 7000.0 C9400.0 6600.0 9200.0 5600.0 10000.0 5000.0 Z M8800.0 8200.0 L11200.0 8200.0 L10000.0 6800.0 Z", Color("f6f1e4"))
					s.traco("M5200.0 11200.0 L14800.0 11200.0", Color("d8b45a"), 2)
					s.traco("M14800.0 12400.0 L16400.0 12400.0 L16400.0 11200.0", Color("d8b45a"), 4)
	return s.imagem(320, 320, Rect2(0, 0, L, L), false)
