extends SceneTree
## Teste rápido das fotos do Mundo real (RealPhotos, 1.80): o nome no jeito do site do UFC, a foto
## achada na página do atleta e na resposta da Wikipédia (amostras guardadas aqui, já que o teste
## não usa a rede), o recorte no rosto de uma foto de corpo inteiro recortada e de uma foto comum,
## e o retrato que passa a usar a foto.
## godot --headless --path . --script res://tools/real_photos_test.gd

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	# Nome no endereço.
	_ok(RealPhotos.slug("Jiří", "Procházka") == "jiri-prochazka", "acento some do endereço (%s)" % RealPhotos.slug("Jiří", "Procházka"))
	_ok(RealPhotos.slug("Georges", "St-Pierre") == "georges-st-pierre", "hífen fica")
	_ok(RealPhotos.slug("Junior", "dos Santos") == "junior-dos-santos", "sobrenome composto")
	_ok(RealPhotos.slug("Sean", "O'Malley") == "sean-omalley", "apóstrofo some")
	_ok(RealPhotos.slug("Mateusz", "Gamrot") == "mateusz-gamrot", "nome simples")

	# Página do atleta.
	var full := "<div class=\"hero-profile__image-wrap\"><img class=\"hero-profile__image\" src=\"https://dmxg5wxfqgb4u.cloudfront.net/styles/athlete_bio_full_body/s3/2025-03/PEREIRA_ALEX_L_BELT.png?itok=ab&amp;c=1\" alt=\"Alex Pereira\"></div>" \
		+ "<img src=\"https://dmxg5wxfqgb4u.cloudfront.net/styles/event_results_athlete_headshot/s3/OUTRO.png\">"
	_ok(RealPhotos.parse_ufc(full) == "https://dmxg5wxfqgb4u.cloudfront.net/styles/athlete_bio_full_body/s3/2025-03/PEREIRA_ALEX_L_BELT.png?itok=ab&c=1",
		"página do UFC: a foto de corpo inteiro do topo (%s)" % RealPhotos.parse_ufc(full))
	var old := "<img src=\"/images/styles/athlete_bio_full_body/s3/2019-01/JONES_JON.png?itok=x\">"
	_ok(RealPhotos.parse_ufc(old) == "https://www.ufc.com/images/styles/athlete_bio_full_body/s3/2019-01/JONES_JON.png?itok=x", "endereço sem o site ganha o site")
	var srcset := "<img srcset=\"https://x.net/styles/athlete_bio_full_body/s3/a.png 1x, https://x.net/styles/athlete_bio_full_body/s3/a2.png 2x\">"
	_ok(RealPhotos.parse_ufc(srcset) == "https://x.net/styles/athlete_bio_full_body/s3/a.png", "srcset: o primeiro endereço")
	var hero := "<img class=\"hero-profile__image\" src=\"https://x.net/styles/event_fight_card_upper_body_of_standing_athlete/s3/b.png\">"
	_ok(RealPhotos.parse_ufc(hero).ends_with("/b.png"), "sem corpo inteiro: a imagem do topo")
	var og := "<meta property=\"og:image\" content=\"https://www.ufc.com/images/c.jpg\" />"
	_ok(RealPhotos.parse_ufc(og) == "https://www.ufc.com/images/c.jpg", "sem nada: a imagem de compartilhamento")
	_ok(RealPhotos.parse_ufc("<html>não encontrado</html>") == "", "página sem foto: nada")

	# Wikipédia.
	var wj := "{\"query\":{\"pages\":{\"123\":{\"pageid\":123,\"title\":\"Fedor Emelianenko\",\"thumbnail\":{\"source\":\"https://upload.wikimedia.org/x/640px-Fedor.jpg\",\"width\":640,\"height\":800}}}}}"
	_ok(RealPhotos.parse_wiki(wj) == "https://upload.wikimedia.org/x/640px-Fedor.jpg", "Wikipédia: a miniatura do primeiro achado")
	_ok(RealPhotos.parse_wiki("{\"batchcomplete\":\"\"}") == "", "Wikipédia sem achado: nada")
	_ok(RealPhotos.wiki_url("Fedor", "Emelianenko").contains("pilicense=free"), "Wikipédia: só imagem de licença livre")

	# Recorte de corpo inteiro recortado (fundo transparente): cabeça no alto, à direita do meio.
	var img := Image.create(400, 1000, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var head := Vector2(240, 120)
	for y in range(60, 1000):
		for x in range(100, 380):
			var p := Vector2(x, y)
			var body := y > 190 and absf(x - 240) < 120 - (y - 190) * 0.02
			if p.distance_to(head) < 60 or body:
				img.set_pixel(x, y, Color(0.6, 0.4, 0.3, 1.0) if p.distance_to(head) < 60 else Color(0.1, 0.1, 0.1, 1.0))
	var c := RealPhotos.crop(img)
	_ok(c.get_width() == RealPhotos.SIDE and c.get_height() == RealPhotos.SIDE, "recorte quadrado de %d" % RealPhotos.SIDE)
	# A cabeça (cor de pele) tem de estar no alto do quadro, no meio.
	var skin := Vector2.ZERO
	var n := 0
	for y in range(0, c.get_height(), 4):
		for x in range(0, c.get_width(), 4):
			var px := c.get_pixel(x, y)
			if px.a > 0.5 and px.r > 0.45:
				skin += Vector2(x, y)
				n += 1
	if n > 0:
		skin /= n
	_ok(n > 0 and absf(skin.x - c.get_width() * 0.5) < c.get_width() * 0.12, "cabeça no meio do quadro (x %.0f)" % skin.x)
	_ok(n > 0 and skin.y < c.get_height() * 0.45 and skin.y > c.get_height() * 0.12, "cabeça no alto do quadro (y %.0f)" % skin.y)
	# Foto comum em pé: quadrado do alto.
	var ph := Image.create(300, 500, false, Image.FORMAT_RGB8)
	ph.fill(Color(0.2, 0.3, 0.4))
	_ok(RealPhotos.crop(ph).get_width() == RealPhotos.SIDE, "foto comum vira quadrado")
	# JPG e PNG pelo começo do arquivo.
	_ok(RealPhotos.image_from_buffer(ph.save_jpg_to_buffer(0.9)) != null, "lê JPG")
	_ok(RealPhotos.image_from_buffer(ph.save_png_to_buffer()) != null, "lê PNG")
	_ok(RealPhotos.image_from_buffer("<html>".to_utf8_buffer()) == null, "página de erro não vira foto")

	# O retrato do lutador real passa a ser a foto.
	RealPhotos.remove_all()
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var real: Fighter = null
	var fake: Fighter = null
	for f: Fighter in w.fighters.values():
		if real == null and RealWorld.is_real_fighter(f):
			real = f
		elif fake == null and not RealWorld.is_real_fighter(f):
			fake = f
	_ok(not RealPhotos.has_photo(real), "sem foto guardada: retrato desenhado")
	var rev0 := RealPhotos.rev
	_ok(RealPhotos.save_for(real.first, real.last, img) == "", "guarda a foto de %s" % real.short_name())
	_ok(RealPhotos.has_photo(real) and RealPhotos.rev != rev0, "a foto fica no aparelho e o retrato troca")
	_ok(RealPhotos.show_photo(real), "a ficha usa a foto por padrão")
	real.look["drawn_portrait"] = 1
	_ok(not RealPhotos.show_photo(real) and RealPhotos.has_photo(real), "o desenho preserva a foto no aparelho")
	real.look.erase("drawn_portrait")
	_ok(RealPhotos.show_photo(real), "a foto volta sem novo download")
	var im := RealPhotos.image_at(RealPhotos.path_of(real), 256)
	_ok(im != null and im.get_width() == 256, "a foto sai no tamanho do retrato")
	RealPhotos.save_for(fake.first, fake.last, img)
	_ok(not RealPhotos.has_photo(fake), "lutador inventado não usa foto, mesmo com o mesmo nome")
	_ok(RealPhotos.wanted().size() > RealWorld.count(), "a lista de fotos tem o elenco e as lendas (%d)" % RealPhotos.wanted().size())
	RealPhotos.remove_all()
	_ok(RealPhotos.count() == 0 and not RealPhotos.has_photo(real), "apagar as fotos volta ao desenho")

	print("real_photos_test: " + ("tudo certo" if fails == 0 else "%d falha(s)" % fails))
	quit(1 if fails > 0 else 0)
