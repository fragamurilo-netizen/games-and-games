extends SceneTree
## godot --headless --path . --script res://tools/real_photo_gallery_test.gd
const G := preload("res://scripts/generation/real_photo_gallery.gd")
const J := preload("res://scripts/generation/real_photo_request.gd")
var _errors := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		_errors += 1
		push_error(label)


func _initialize() -> void:
	var key := "rafa-coral"
	var link := G.UFC + key
	var html := '<h1 class="hero-profile__name">Rafa Coral</h1>' \
		+ '<meta content="https://ufc.com/images/CORAL_RAFA.png" property="og:image">' \
		+ '<img src="/images/styles/athlete_bio_full_body/s3/CORAL_RAFA_L.png" alt="Rafa Coral">' \
		+ '<img src="https://ufc.com/images/styles/event_results_athlete_headshot/s3/CORAL_RAFA.png" alt="Rafa Coral">' \
		+ '<img src="https://ufc.com/images/styles/event_results_athlete_headshot/s3/CORAL_ANA.png" alt="Ana Coral">' \
		+ '<img src="/images/photo_galleries/card/pesagem.jpg" alt="Rafa &quot;Sol&quot; Coral durante a pesagem. (Foto por Estúdio)">' \
		+ '<img src="/images/news/rival.jpg" alt="Bruno Luz enfrenta Rafa Coral">' \
		+ '<img src="//outro.site/b.jpg" alt="Rafa Coral">' \
		+ '<img src="https://ufc.com.brasil/images/x.jpg" alt="Rafa Coral">'
	var rows := G.ufc(html, key, link)
	_check(rows.size() == 3 and rows[0].kind == "portrait" and rows[1].kind == "body" and rows[2].credit == "Foto por Estúdio", "Retrato, corpo e matéria sem repetição ou rival")
	_check(G.ufc(html, "ana-coral", link).is_empty(), "Título incompatível")
	_check(G.slugs(key, "../").front() == key and G.slugs(key, "").front() == key, "Nome sem slug")
	_check(G.slugs("anthony-romero", "").size() == 1, "Bloqueio de homônimo")
	for url: String in ["http://www.ufc.com/images/x.jpg", "https://ufc.com@evil.com/images/x.jpg", "https://ufc.com/images/%2e%2e/f.jpg", "https://www.ufc.com.evil.org/images/x.jpg", "https://ufc.com/images/default-avatar.png", "https://ufc.com/styles/x.svg"]:
		_check(not G.allowed(url, true), "Endereço inseguro " + url)
	var pfl := '<title>Rafa Coral</title>{"url":"' + RealPhotos.PFL_HEADSHOTS + 'abc-123.png"}<img class="fighter-body" src="' + G.PFL_BODY + 'beef-456.png">'
	_check(G.pfl(pfl, key, G.PFL + key).size() == 2 and G.pfl(pfl, "bruno-luz", "").is_empty(), "PFL")
	var one := '<h1>Rafa “Sol” Coral</h1><meta property="og:image" content="' + G.ONE_CDN + 'Rafa_Coral-Hero.jpg">'
	_check(G.one(one, key, G.ONE + key).size() == 1 and G.one(one, "bruno-luz", "").is_empty(), "ONE")
	_check(G.pfl(pfl.replace("Coral</title>", "Coral | Lightweight (155)</title>"), key, G.PFL + key).size() == 2, "PFL com categoria no título")
	_check(G.slugs("costello-van-steenis", "", "pfl")[0] == "costello-vansteenis", "Grafia oficial da PFL")
	_check(G.slugs("vick-souza", "", "one")[0] == "victoria-souza", "Grafia oficial da ONE")
	_check(G.official("anatoly-malykhin", "ufc", "").is_empty(), "Crédito da ONE não migra para outra fonte")
	var count := 0
	var issues := []
	for source: String in ["ufc", "pfl", "one"]:
		for name_slug: String in DataDB._load("res://data/world/fotos_" + source + ".json"):
			var official := G.official(name_slug, source, name_slug)
			if official.size() != 1 or not G.allowed(official[0].page, false) or official[0].source != source:
				issues.append(name_slug)
			count += 1
	_check(issues.is_empty(), "URLs e origens válidas para %d fotos. Erros %s" % [count, str(issues)])
	var legacy := RealPhotos.official_url("frank-mir")
	_check(G.allowed(legacy, true) and not G.allowed(legacy.replace("FrankMir", "Other"), true), "Somente arquivos antigos conferidos")
	var wiki := {"query":{"pages":{"1":{"title":"Rafa Coral (fighter)", "extract":"Brazilian mixed martial artist", "pageimage":"Rafa_Coral.jpg", "images":[{"title":"File:Bruno Luz.jpg"}]}}}}
	var files := G.wiki_files(JSON.stringify(wiki), key)
	_check(files == ["File:Rafa Coral.jpg"], "Usar o arquivo da pessoa")
	_check(G.wiki_files(JSON.stringify(wiki).replace("mixed martial artist", "actor"), key).is_empty(), "Homônimo sem MMA")
	var metadata := {"Artist":{"value":"<b>Equipe</b>"}, "LicenseShortName":{"value":"CC BY 4.0"}}
	var info := {"thumburl":"https://thumb.wikimedia.org/wikipedia/commons/a/Rafa_Coral.jpg", "descriptionurl":"https://commons.wikimedia.org/wiki/File:Rafa_Coral.jpg", "extmetadata":metadata}
	var media := {"query":{"pages":{"2":{"title":"File:Rafa Coral.jpg", "imageinfo":[info]}}}}
	var commons := G.commons(JSON.stringify(media), files)
	_check(commons.size() == 1 and commons[0].credit == "Equipe  ·  CC BY 4.0", "Autoria e licença")
	# 3.16: ESPN, Sherdog e a categoria do Commons.
	var espn := {"results":[{"contents":[
		{"displayName":"Rafa Coral", "sport":"soccer", "image":{"default":"https://a.espncdn.com/i/headshots/soccer/players/full/1.png"}},
		{"displayName":"Rafa Coral", "sport":"mma", "image":{"default":G.ESPN_HEADSHOTS + "4705658.png"}, "link":{"web":"https://www.espn.com/mma/fighter/_/id/4705658/rafa-coral"}},
		{"displayName":"Bruno Luz", "sport":"mma", "image":{"default":G.ESPN_HEADSHOTS + "99.png"}}]}]}
	var espn_rows := G.espn(JSON.stringify(espn), key)
	_check(espn_rows.size() == 2 and espn_rows[0].url.ends_with("4705658.png") and espn_rows[0].source == "espn" and espn_rows[0].kind == "portrait", "ESPN: só o atleta de MMA")
	# 3.27: a mesma ficha dá a foto de corpo inteiro sem fundo (tatuagens e porte) e, sem imagem na
	# busca, o retrato sai do número da ficha.
	_check(espn_rows[1].kind == "body" and espn_rows[1].url == G.ESPN_STANCE + "4705658.png" and G.allowed(espn_rows[1].url, true), "ESPN: corpo inteiro")
	var bare := {"results":[{"contents":[{"displayName":"Rafa Coral", "sport":"mma", "image":null, "link":{"web":"https://www.espn.com/mma/fighter/_/id/77/rafa-coral"}}]}]}
	var bare_rows := G.espn(JSON.stringify(bare), key)
	_check(bare_rows.size() == 2 and bare_rows[0].url == G.ESPN_HEADSHOTS + "77.png" and G.espn_id(JSON.stringify(bare), key) == "77", "ESPN: retrato pelo número")
	var card := {"athlete":{"displayName":"Rafa Coral", "nickname":null, "displayHeight":"6' 2\"", "displayReach":"75\"", "displayDOB":"1/5/1994",
		"stance":{"text":"Southpaw"}, "association":{"name":"Equipe Luz"}, "statsSummary":{"statistics":[{"name":"wins-losses-draws", "displayValue":"15-1-0"}]}}}
	var data := G.espn_info(JSON.stringify(card))
	_check(data.get("altura") == 188 and data.get("envergadura") == 191 and data.get("nascimento") == [1994, 5, 1] and data.get("base") == "canhoto"
		and data.get("cartel") == [15, 1, 0] and not data.has("apelido"), "ESPN: ficha do lutador (%s)" % JSON.stringify(data))
	# 3.27: a pele do rosto escaneado vem do retrato oficial; foto ampliada ou virada fica fora.
	var pts := PackedVector2Array()
	pts.resize(FacePoints.COUNT)
	pts[FacePoints.I[468]] = Vector2(100, 100)
	pts[FacePoints.I[473]] = Vector2(160, 100)
	var face := {"rect": Rect2(60, 50, 140, 160), "points": pts, "turn": 0.05, "quality": 0.9, "item": {"source": "espn", "kind": "portrait"}}
	var old_photo := face.duplicate()
	old_photo["item"] = {"source": "sherdog", "kind": "portrait"}
	var turned := face.duplicate()
	turned["turn"] = 0.3
	var blocky := face.duplicate()
	blocky["degraus"] = 2.2
	_check(FaceScan.photo_score(face) > FaceScan.photo_score(old_photo) and FaceScan.photo_score(old_photo) > 0.0
		and FaceScan.photo_score(turned) == 0.0 and FaceScan.photo_score(blocky) == 0.0, "Rosto escaneado: escolha da foto")
	var grid := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v := float((x / 4 * 7 + y / 4 * 13) % 17) / 16.0
			grid.set_pixel(x, y, Color(v, v, v))
	_check(FaceScan.blockiness(grid, Rect2(4, 4, 56, 56)) > FaceScan.MAX_BLOCKS, "Rosto escaneado: foto ampliada")
	# Tatuagem achada na foto só entra onde o visual não tem peça.
	var had := {"delt_l": {"m": "rose", "tone": 0, "size": 2}, "pec_r": {"m": "lion", "tone": 0, "size": 2}}
	var found := {"delt_l": {"m": "fern", "tone": 0, "size": 2}, "chest": {"m": "wings", "tone": 0, "size": 2}, "forearm_r": {"m": "rose", "tone": 0, "size": 2}}
	var merged := InkScan.merged(had, found)
	_check(merged.delt_l.m == "rose" and not merged.has("chest") and merged.forearm_r.m == "rose" and merged.pec_r.m == "lion", "Tatuagem da foto soma às que já existem")
	# 3.28: penteado escolhido no editor tira o cabelo da foto; um novo escaneamento devolve.
	var styled := Fighter.new()
	styled.look0 = {"portrait_keys": ["sh_c", "hs"]}
	var with_hair := RealPhotos._photo_hair_rule(styled, {"scanh": "x~cabelo:1", "scan": "x:1"})
	RealPhotos.forget_hair_choice(styled)
	var again := RealPhotos._photo_hair_rule(styled, {"scanh": "x~cabelo:1"})
	_check(not with_hair.has("scanh") and with_hair.has("scan") and again.has("scanh") and styled.look0.portrait_keys == ["sh_c"], "Cabelo da foto e penteado do editor")
	_check("scanh" in PhotoModel.HAND_MADE_KEYS and PhotoModel.applicable_keys({"scanh": "x~cabelo:1"}).has("scanh"), "Cabelo da foto no visual feito à mão")
	# 3.29: corpo escaneado (atlas por peça, etiqueta "chave~corpo:hora:peças").
	var corner := BodyScan.uv("tronco", -1.0, -0.08)
	var leg_end := BodyScan.uv("perna_e", 1.0, 1.03)
	_check(BodyScan.bits_of("x~corpo:123:5") == 5 and BodyScan.bits_of("x~corpo:123") == 0 and BodyScan.count_parts(1 | 2) == 3
		and corner.is_equal_approx(Vector2(0.5 / BodyScan.AW, 0.5 / BodyScan.AH)) and leg_end.is_equal_approx(Vector2(495.5 / BodyScan.AW, 319.5 / BodyScan.AH)), "Corpo escaneado: atlas e etiqueta")
	var empty_photo := Image.create(300, 600, false, Image.FORMAT_RGBA8)
	_check(BodyScan.build(empty_photo).get("atlas") == null, "Corpo escaneado: foto sem atleta não dá atlas")
	_check("scanb" in PhotoModel.HAND_MADE_KEYS and PhotoModel.applicable_keys({"scanb": "x~corpo:1:3"}).has("scanb"), "Corpo da foto no visual feito à mão")
	_check(not G.allowed(G.ESPN_HEADSHOTS + "x.png", true) and G.allowed(G.espn_url("Rafa", "Coral"), false), "ESPN: endereços")
	var listing := '<a href="/fighter/Bruno-Luz-12">x</a><a href="/fighter/Rafa-Coral-224511">y</a>'
	_check(G.sherdog_pages(listing, key) == [G.SHERDOG + "/fighter/Rafa-Coral-224511"], "Sherdog: ficha pelo nome")
	var sd := '<title>Rafa &quot;Sol&quot; Coral MMA Stats, Pictures</title><meta property="og:image" content="/image_crop/300/300/_images/fighter/2022_Rafa_Coral_ff.JPG" />'
	var sd_rows := G.sherdog(sd, key, G.SHERDOG + "/fighter/Rafa-Coral-224511")
	_check(sd_rows.size() == 1 and sd_rows[0].url == G.SHERDOG + "/image_crop/600/900/_images/fighter/2022_Rafa_Coral_ff.JPG", "Sherdog: foto da ficha")
	_check(G.sherdog(sd.replace("Rafa", "Bruno"), key, "").is_empty() and not G.allowed(G.SHERDOG + "/image_crop/1/1/_images/fighter_small_default.jpg", true), "Sherdog: outro atleta e foto padrão")
	var fh := '<title>Rafa Coral: Record, Height &amp; Age - FightHub</title><img src="https://fighthub-app.com/wp-content/uploads/2026/08/rafa-coral-1-460x575.png"><img src="https://fighthub-app.com/wp-content/uploads/2026/08/bruno-luz.png"><img src="https://fighthub-app.com/wp-content/plugins/fighthub-data/assets/img/certified.webp">'
	var fh_rows := G.fighthub(fh, key, G.page("fighthub", key))
	_check(fh_rows.size() == 1 and fh_rows[0].url == G.FIGHTHUB_UPLOADS + "2026/08/rafa-coral-1.png" and G.allowed(G.page("fighthub", key), false), "FightHub: retrato da ficha")
	_check(G.fighthub(fh.replace("Rafa Coral:", "Bruno Luz:"), key, "").is_empty() and not G.allowed(G.FIGHTHUB_UPLOADS + "fighthub-og/fighter/rafa-coral-1a.jpg", true), "FightHub: outro atleta e cartão de compartilhar")
	var cat := {"query":{"categorymembers":[{"title":"File:Coral UFC 300.jpg"}, {"title":"File:Rafa Coral vs Bruno Luz.jpg"}, {"title":"File:Arena.jpg"}, {"title":"File:Rafa Coral.jpg"}]}}
	_check(G.category_files(JSON.stringify(cat), key, "Coral", ["File:Rafa Coral.jpg"]) == ["File:Coral UFC 300.jpg"], "Commons: categoria sem rival nem repetida")
	var first := "Teste " + str(OS.get_process_id())
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	if not rows.is_empty():
		_check(RealPhotos.save_for(first, "Coral", img, Rect2i(), rows[0]) == "", "Guardar retrato")
		_check(RealPhotos.credit_for(first, "Coral").get("page") == link, "Crédito local")
		RealPhotos.save_for(first, "Coral", img)
		_check(RealPhotos.credit_for(first, "Coral").is_empty(), "Substituição local remove crédito antigo")
		DirAccess.remove_absolute(RealPhotos.path_for(first, "Coral"))
	var saved := RealWorld._doc
	RealWorld._doc = {"categorias":{"M70":[{"nome":"Rafa", "sobrenome":"Coral"}, {"nome":"Rafa", "sobrenome":"Coral", "ufc":"rafa-coral-jr"}]}}
	var imported := RealPhotos.wanted()
	_check(imported.front() == ["Rafa","Coral",key] and imported.filter(func(row): return row[0] == "Rafa").size() == 1, "Importado por nome, uma vez")
	RealWorld._doc = saved
	var banco := '{"player":[{"strPlayer":"Rafa Coral","strSport":"Fighting","idPlayer":"9","strCutout":"https://www.thesportsdb.com/images/media/player/cutout/rafa.png","strThumb":"https://r2.thesportsdb.com/images/media/player/thumb/rafa.jpg","strRender":null},{"strPlayer":"Rafa Coral","strSport":"Soccer","strCutout":"https://www.thesportsdb.com/images/media/player/cutout/bola.png"}]}'
	var banco_rows := G.sportsdb(banco, key)
	_check(banco_rows.size() == 2 and banco_rows[0].source == "banco" and G.allowed(banco_rows[0].url, true) and G.allowed(banco_rows[1].url, true), "Banco: só ficha de luta")
	_check(G.sportsdb(banco, "bruno-luz").is_empty() and not G.allowed("https://www.thesportsdb.com/images/logo.png", true) and G.allowed(G.sportsdb_url("Rafa", "Coral"), false), "Banco: nome errado e endereço")
	print("Busca por nome e catálogo · UFC, PFL, ONE, Wikimedia, ESPN, Sherdog, FightHub e banco · %d falhas" % _errors)
	quit(int(_errors > 0))
