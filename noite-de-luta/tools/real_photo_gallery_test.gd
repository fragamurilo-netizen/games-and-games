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
	print("Busca por nome e catálogo · UFC, PFL, ONE e Wikimedia · %d falhas" % _errors)
	quit(int(_errors > 0))
