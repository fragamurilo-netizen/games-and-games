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
	var url_pfl := RealPhotos.official_url("mitch-mckee")
	_ok(url_pfl.begins_with(RealPhotos.PFL_HEADSHOTS) and RealPhotos.is_site_photo(url_pfl), "retrato da ficha oficial da PFL")
	_ok(not RealPhotos.is_site_photo(RealPhotos.PFL_HEADSHOTS + "../abcdef.png"), "recusa outro caminho no servidor da PFL")
	var homonym := '<div class="hero-profile__name">Anthony Romero</div>'
	_ok(RealPhotos.PAGES["anthony-romero"] == "anthony-romero-0" and RealPhotos.official_url("anthony-romero").ends_with("ROMERO_ANTHONY_10-03.png"), "Anthony Romero do peso-pena tem ficha própria")
	_ok(RealPhotos.page_matches(homonym + "Los Angeles", "anthony-romero") and not RealPhotos.page_matches(homonym + "Welland", "anthony-romero"), "recusa a ficha do homônimo canadense")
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

	var original_url := "https://www.ufc.com.br/images/2026-12/TESTE_ATLETA.png"
	var profile := '<meta property="og:image" content="' + original_url + '">' + full
	_ok(RealPhotos.parse_ufc(profile) == original_url, "a foto da ficha tem prioridade sobre o recorte de corpo inteiro")
	_ok(RealPhotos.parse_ufc(profile, original_url) == RealPhotos.parse_ufc(full), "foto indisponível usa o recorte de corpo inteiro")
	_ok(RealPhotos.parse_ufc(profile.replace("TESTE_ATLETA", "comingsoon")) == RealPhotos.parse_ufc(full), "imagem provisória é ignorada")
	_ok(not RealPhotos.is_site_photo("https://ufc.com/images/image/photo_galleries/Archive_01/123.jpg"), "uma imagem de galeria não é um retrato")

	# Wikipédia.
	var wj := "{\"query\":{\"pages\":{\"123\":{\"pageid\":123,\"title\":\"Fedor Emelianenko\",\"thumbnail\":{\"source\":\"https://upload.wikimedia.org/x/640px-Fedor.jpg\",\"width\":640,\"height\":800}}}}}"
	_ok(RealPhotos.parse_wiki(wj) == "https://upload.wikimedia.org/x/640px-Fedor.jpg", "Wikipédia: a miniatura do primeiro achado")
	_ok(RealPhotos.parse_wiki("{\"batchcomplete\":\"\"}") == "", "Wikipédia sem achado: nada")
	_ok(RealPhotos.wiki_url("Fedor", "Emelianenko").contains("pilicense=free"), "Wikipédia: só imagem de licença livre")

	_ok(RealPhotos.wiki_url("Maurice", "Smith").uri_decode().ends_with("&titles=Maurice Smith (fighter)"), "distingue a lenda de homônimos")
	_ok(RealPhotos.parse_wiki('{"query":null}', "alex-pereira") == "", "resposta incompleta não vira foto")
	_ok(RealPhotos.page_matches("<h1 class='hero-profile__name'>Zhang Weili</h1>", "weili-zhang"), "sobrenome antes do nome")
	var page := "<h1 class='hero-profile__name'>Ciryl Gane</h1>" + full
	_ok(RealPhotos.page_matches(page, "ciryl-gane") and not RealPhotos.page_matches(page, "alex-pereira"), "a ficha não pertence ao adversário")
	_ok(RealPhotos.page_matches("<h1 class='hero-profile__name'>Shara Magomedov</h1>", "sharabutdin-magomedov"), "grafia usada pela organização")
	_ok(not RealPhotos.is_site_photo("https://ufc.com/images/comingsoon_headshot.png"), "sem silhueta provisória")
	_ok(not RealPhotos.is_site_photo("https://ufc.com.example.org/foto.png"), "confere o domínio")
	_ok(RealPhotos.parse_wiki(wj, "fedor-emelianenko") == "", "não confia numa miniatura sem o nome completo")
	_ok(RealPhotos.parse_wiki(wj.replace("Fedor.jpg","Fedor_Emelianenko.jpg"), "fedor-emelianenko") != "", "foto e título compatíveis")
	_ok(RealPhotos.parse_wiki(wj, "alex-pereira") == "", "não troca atletas da Wikipédia")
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
	# Em um recorte de meio corpo a cabeça ocupa muito mais de 1/8
	# da altura. A luva à esquerda não é o centro do rosto.
	var torso := Image.create(420, 640, false, Image.FORMAT_RGBA8)
	torso.fill(Color.TRANSPARENT)
	torso.fill_rect(Rect2i(180, 52, 136, 188), Color.WHITE)
	torso.fill_rect(Rect2i(98, 240, 304, 400), Color.WHITE)
	torso.fill_rect(Rect2i(8, 62, 98, 146), Color.WHITE)
	# Busto pequeno e deslocado (recorte transparente): volta ao padrão único do retrato.
	var loose := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	loose.fill(Color(0, 0, 0, 0))
	for y in range(250, 512):
		for x in range(250, 512):
			var cabeca := Vector2(x, y).distance_to(Vector2(380, 300)) < 46
			var ombros := y > 350 and absf(x - 380) < 110
			if cabeca or ombros:
				loose.set_pixel(x, y, Color(0.6, 0.45, 0.35, 1.0))
	var fit := RealPhotos.normalize_square(loose)
	var body := fit.get_used_rect()
	_ok(fit.get_width() == RealPhotos.SIDE and absf(float(body.get_center().x) - float(RealPhotos.SIDE) * 0.5) < 24.0, "foto deslocada volta ao centro (x %d)" % body.get_center().x)
	_ok(body.position.y < int(RealPhotos.SIDE * 0.16) and body.end.y > int(RealPhotos.SIDE * 0.7), "cabeça no alto e ombros embaixo (y %d)" % body.position.y)
	var tight := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	tight.fill(Color.WHITE)
	_ok(RealPhotos.normalize_square(tight) == tight, "retrato sem rosto e já quadrado não mexe")
	_ok(RealPhotos.normalize_square(fit) == fit, "retrato que acabou de entrar no padrão não é refeito")
	var face_box := RealPhotos.frame_around_face(Rect2(180, 40, 80, 96), 420, 640)
	_ok(face_box.size.x == face_box.size.y and face_box.position.y < 40 and Rect2(face_box).has_point(Vector2(220, 88)), "o rosto achado fica no alto e inteiro no quadro")
	_ok(RealPhotos.frame_around_face(Rect2(0, 0, 4, 4), 100, 100).size.x == 0, "rosto pequeno demais não vira quadro")
	var box := RealPhotos.framing(torso)
	_ok(absi(box.get_center().x - 248) < 8 and box.position.y <= 52 and box.end.y > 286,
		"o recorte inclui cabelo, queixo e ombros mesmo com a guarda alta")
	# O fundo do estúdio tem o mesmo tom da luva e dos olhos.
	# A travessia desde a margem não pode perfurar o atleta.
	var studio := Image.create(220, 280, false, Image.FORMAT_RGB8)
	var dark := Color("#0e0e0e")
	studio.fill(dark)
	studio.fill_rect(Rect2i(67, 11, 86, 109), Color("#944e3b"))
	studio.fill_rect(Rect2i(87, 54, 9, 5), dark)
	studio.fill_rect(Rect2i(28, 116, 157, 164), Color("#94563e"))
	var isolated := RealPhotos.studio_cutout(studio)
	_ok(isolated != studio and isolated.get_pixel(2, 4).a < 0.01 and isolated.get_pixel(89, 57).a > 0.99, "o fundo escuro sai sem apagar o olho")
	_ok(studio.get_pixel(2, 4).a > 0.99, "a imagem original da galeria permanece intacta")
	studio.fill_rect(Rect2i(210, 0, 10, 200), Color.RED)
	_ok(RealPhotos.studio_cutout(studio) == studio, "fundo irregular preservado")
	var pose := RealPhotos.bust_image(torso)
	_ok(pose != null and pose.get_height() == RealPhotos.SIDE and pose.get_width() == RealPhotos.SIDE and pose.get_used_rect().position.y > 0, "busto com margem acima do cabelo")
	# Foto comum em pé: quadrado do alto.
	var ph := Image.create(300, 500, false, Image.FORMAT_RGB8)
	ph.fill(Color(0.2, 0.3, 0.4))
	_ok(RealPhotos.crop(ph).get_width() == RealPhotos.SIDE, "foto comum vira quadrado")
	ph.fill_rect(Rect2i(200, 400, 100, 100), Color.RED)
	var chosen := RealPhotos.crop(ph, Rect2i(200, 400, 100, 100))
	_ok(chosen.get_pixel(256, 256).r > 0.95 and RealPhotos.crop(ph).get_pixel(256, 256).r < 0.5, "salva a região escolhida na prévia")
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
	_profiles(w, real, fake)
	_ok(not RealPhotos.has_photo(real), "sem foto guardada: retrato desenhado")
	var sample := {"source":"ufc","page":"https://www.ufc.com.br/athlete/teste","credit":"UFC"}
	var path := RealPhotos.path_for("Amostra", "Local")
	_ok(RealPhotos.save_for("Amostra", "Local", img, Rect2i(), sample, torso) == "", "salva o rosto e a pose da mesma ficha")
	var standing := RealPhotos.image_at(path + ".pose.webp", 512)
	_ok(standing != null and standing.get_used_rect().size.y >= 480, "foto em pé para o ranking")
	var tile := RealPhotos.image_at(path, 144)
	var large := RealPhotos.image_at(path + ".bust.webp", 512)
	_ok(RealPhotos.count() == 1 and tile != null and large != null and tile.get_width() == 144 and large.get_width() == 512, "duas escalas e um único atleta")
	_ok(RealPhotos.credit_for("Amostra", "Local").get("page") == sample.page, "crédito vinculado ao atleta")
	_ok(RealPhotos.save_for("Amostra", "Local", ph, Rect2i(200, 400, 100, 100)) == "" and not FileAccess.file_exists(path + ".bust.webp"), "escolher outra foto remove o busto anterior")
	_ok(not FileAccess.file_exists(path + ".pose.webp"), "recorte manual remove a pose anterior")
	_ok(RealPhotos.image_at(path, 144).get_pixel(72, 72).r > 0.92, "o recorte manual prevalece sobre a foto de estúdio")
	var rev0 := RealPhotos.rev
	_ok(RealPhotos.save_for(real.first, real.last, img) == "", "guarda a foto de %s" % real.short_name())
	_ok(RealPhotos.has_photo(real) and RealPhotos.rev != rev0, "a foto fica no aparelho e o retrato troca")
	_ok(RealPhotos.changed_since(real.first, real.last, rev0) and not RealPhotos.changed_since(fake.first, fake.last, rev0), "a galeria prevalece sobre downloads em andamento só para essa foto")
	_ok(RealPhotos.show_photo(real), "a ficha usa a foto por padrão")
	real.look["drawn_portrait"] = 1
	_ok(RealPhotos.show_photo(real) and RealPhotos.has_photo(real), "a foto oficial continua na ficha mesmo com o desenho marcado")
	real.look.erase("drawn_portrait")
	_ok(RealPhotos.show_photo(real), "a foto volta sem novo download")
	var im := RealPhotos.image_at(RealPhotos.path_of(real), 256)
	_ok(im != null and im.get_width() == 256, "a foto sai no tamanho do retrato")
	var kept := {"photo_path":RealPhotos.path_of(real)}
	RealPhotos.bind_photo(kept)
	var handle: String = kept.photo
	RealPhotos.save_for(fake.first, fake.last, img)
	RealPhotos.bind_photo(kept)
	_ok(handle == kept.photo, "baixar outra imagem não invalida a primeira")
	_ok(RealPhotos.save_for(real.first, real.last, ph) == "", "substituição da foto existente")
	RealPhotos.bind_photo(kept)
	_ok(handle != kept.photo, "invalida só a textura substituída")
	_ok(not RealPhotos.has_photo(fake), "lutador inventado não usa foto, mesmo com o mesmo nome")
	_ok(RealPhotos.wanted().size() > RealWorld.count(), "a lista de fotos tem o elenco e as lendas (%d)" % RealPhotos.wanted().size())
	RealPhotos.remove_all()
	_ok(RealPhotos.count() == 0 and not RealPhotos.has_photo(real), "apagar as fotos volta ao desenho")

	print("real_photos_test: " + ("tudo certo" if fails == 0 else "%d falha(s)" % fails))
	quit(1 if fails > 0 else 0)


func _profiles(w: GameWorld, real: Fighter, fake: Fighter) -> void:
	var missing := []
	var urls := {}
	var seen := {}
	var drawn := 0
	var history := 0
	var active := {}
	for div: String in RealWorld.doc().categorias:
		for row: Dictionary in RealWorld.doc().categorias[div]:
			active[RealPhotos.slug(row.nome, row.sobrenome)] = true
	var order := RealPhotos.wanted(false)
	# Aposentados recentes do arquivo ainda sem estudo de retrato ("sem_estudo"): como os
	# regionais, ficam com o rosto gerado até a foto chegar ao aparelho.
	var no_study := {}
	var legends: Dictionary = DataDB._load("res://data/world/historia_real.json").get("lendas", {})
	for lk: String in legends:
		if bool(legends[lk].get("sem_estudo", false)):
			no_study[RealPhotos.slug(String(legends[lk].n), String(legends[lk].s))] = true
	var champions := {}
	for group: Array in RealWorld.doc().categorias.values():
		champions[RealPhotos.slug(group[0].nome, group[0].sobrenome)] = true
	var first_batch := 0
	for row: Array in order.slice(0, champions.size()):
		if champions.has(RealPhotos.slug(row[0], row[1])):
			first_batch += 1
	_ok(first_batch == champions.size(), "os campeões das categorias abrem a fila de fotos")
	for row: Array in order:
		var key := RealPhotos.slug(row[0], row[1])
		var study := RealPhotos.profile(key)
		var url := RealPhotos.official_url(key)
		if no_study.has(key) and study.is_empty():
			continue
		if study.is_empty() or (url == "" and active.has(key)):
			missing.append(key)
		for part: String in ["fs", "es", "ns", "mt", "bw", "cn", "ex"]:
			var idx := int(study.get(part, -1))
			if idx < 0 or idx >= RosterLook.OPTIONS[part].size():
				missing.append([key, part])
		for part: String in ["hs", "hc", "bd", "ey"]:
			if study.has(part) and (int(study[part]) < 0 or int(study[part]) >= RosterLook.OPTIONS[part].size()):
				missing.append([key, part])
		if url != "":
			if urls.has(url) or not RealPhotos.is_site_photo(url):
				missing.append([key, "foto"])
			urls[url] = true
		seen[key] = false
	var regional := 0
	for f: Fighter in w.fighters.values():
		if not RealPhotos.eligible(f, w):
			continue
		var before := hash(f.look)
		var look := RealPhotos.portrait_look(f, w)
		var key := RealPhotos.slug(f.first, f.last)
		# Regional, ONE e promessa sem estudo de retrato: o rosto é o gerado pela vaga.
		# A foto do aparelho entra por cima quando existe. Não pode mudar sozinho.
		if (f.vida.has("liga_real") or f.vida.has("promessa") or no_study.has(key)) and RealPhotos.profile(key).is_empty():
			if look != f.look or hash(f.look) != before:
				missing.append([key, "regional mudou sem estudo"])
			regional += 1
			continue
		if seen.get(key, false):
			missing.append([key, "duplicado"])
		seen[key] = true
		if not look.has("semente") or hash(f.look) != before:
			missing.append([key, "perfil não aplicado"])
		else:
			var features := FaceGen.features(f.face_seed, f.eth, w.age_of(f), look)
			if not is_finite(float(features.fw)) or features.fw <= 0:
				missing.append([key, "proporções"])
			drawn += 1
			if f.retired:
				history += 1
	for key: String in seen:
		if not seen[key]:
			missing.append([key, "ausente do mundo"])
	_ok(missing.is_empty(), "%d perfis, %d aposentados, %d fotos oficiais distintas, %d regionais sem estudo, pendências %s" % [drawn, history, urls.size(), regional, str(missing)])
	var previous := real.look.duplicate(true)
	real.look["ed"] = 1
	real.look["fs"] = 4
	_ok(RealPhotos.portrait_look(real, w) == real.look, "edição manual preservada")
	real.look = previous
	var base := RealPhotos.portrait_look(real, w)
	real.look0 = previous.duplicate(true)
	real.look = previous.duplicate(true)
	real.look.merge({"ed":1, "sh_d":1}, true)
	var dressed := RealPhotos.portrait_look(real, w)
	_ok(dressed.fs == base.fs and dressed.semente == base.semente and dressed.sh_d == 1, "trocar a roupa mantém o rosto")
	real.look["fs"] = (int(base.fs) + 1) % FaceGen.FACE_SHAPES.size()
	real.look0["portrait_keys"] = ["fs"]
	var changed := RealPhotos.portrait_look(real, w)
	_ok(changed.fs == real.look.fs and changed.es == base.es and changed.ns == base.ns, "ajustar um traço preserva o resto")
	real.look0 = {}
	real.look = previous
	_ok(RealPhotos.portrait_look(fake, w) == fake.look, "não muda o desenho fictício")
