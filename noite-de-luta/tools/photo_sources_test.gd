extends SceneTree
## 3.45: fontes novas de foto (Wikidata e busca de imagens da web), link colado do Google,
## endereços proibidos e o recorte do fundo (BackgroundCut). Sem internet.
##   godot --headless --path . --script res://tools/photo_sources_test.gd

const Catalog := preload("res://scripts/generation/real_photo_gallery.gd")
var fails := 0


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		fails += 1
		print("FALHOU: ", msg)


func _initialize() -> void:
	# Busca de imagens: fica o resultado com o sobrenome, sai o de outra pessoa e o endereço local.
	var html := '<div><a class="iusc" style="height:200px" m="{&quot;cid&quot;:&quot;a1&quot;,&quot;purl&quot;:&quot;https://www.ufc.com/athlete/alex-pereira&quot;,&quot;murl&quot;:&quot;https://dmxg5wxfqgb4u.cloudfront.net/2024/alex-pereira.png&quot;,&quot;t&quot;:&quot;Alex Pereira | UFC&quot;}" mad="{}" href="/images/search?a"></a>' \
		+ '<a class="iusc" style="h" m="{&quot;purl&quot;:&quot;https://example.com/jon&quot;,&quot;murl&quot;:&quot;https://example.com/jon-jones.jpg&quot;,&quot;t&quot;:&quot;Jon Jones&quot;}" href="/b"></a>' \
		+ '<a class="iusc" style="h" m="{&quot;purl&quot;:&quot;https://example.com/pereira&quot;,&quot;murl&quot;:&quot;https://192.168.0.2/pereira.jpg&quot;,&quot;t&quot;:&quot;Alex Pereira&quot;}" href="/c"></a></div>'
	var rows := Catalog.bing(html, "alex-pereira")
	_ok(rows.size() == 1 and rows[0].url == "https://dmxg5wxfqgb4u.cloudfront.net/2024/alex-pereira.png" and rows[0].source == "web", "busca da web: só a foto certa %s" % str(rows))
	_ok(Catalog.allowed(Catalog.bing_url("Alex", "Pereira"), false), "página da busca permitida")
	# Wikidata: só item com nome e descrição de lutador; a P18 vira arquivo do Commons.
	var search := JSON.stringify({"search": [
		{"id": "Q123", "label": "Alex Pereira", "description": "Brazilian mixed martial artist"},
		{"id": "Q456", "label": "Alex Pereira", "description": "Portuguese footballer"},
		{"id": "Q789", "label": "Alexandre Silva", "description": "MMA fighter"}]})
	var ids := Catalog.wikidata_ids(search, "alex-pereira")
	_ok(ids == ["Q123"], "wikidata: só o lutador %s" % str(ids))
	_ok(Catalog.allowed(Catalog.wikidata_claims_url(ids), false), "consulta do wikidata permitida")
	var claims := JSON.stringify({"entities": {"Q123": {"claims": {"P18": [{"mainsnak": {"datavalue": {"value": "Alex_Pereira UFC 2023.jpg"}}}]}}}})
	_ok(Catalog.wikidata_files(claims) == ["File:Alex Pereira UFC 2023.jpg"], "wikidata: arquivo da P18")
	# Endereços de foto da web: https e nunca a rede de casa.
	for bad: String in ["http://example.com/a.jpg", "https://localhost/a.jpg", "https://127.0.0.1/a.jpg", "https://10.0.0.8/a.jpg", "https://172.20.1.1/a.jpg", "https://printer.local/a.jpg", "https://example.com:8080/a.jpg", "https://exa mple.com/a.jpg"]:
		_ok(not Catalog.allowed_web(bad), "proibido: " + bad)
	_ok(Catalog.allowed_web("https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcR"), "miniatura do Google permitida")
	# Link copiado do Google.
	_ok(Catalog.clip_url("https://www.google.com/imgres?imgurl=https%3A%2F%2Fcdn.site.com%2Ffoto.jpg&imgrefurl=https%3A%2F%2Fsite.com") == "https://cdn.site.com/foto.jpg", "imgres vira o link da foto")
	_ok(Catalog.clip_url("  https://cdn.site.com/a.webp ") == "https://cdn.site.com/a.webp", "link direto")
	_ok(Catalog.clip_url("Alex Pereira") == "" and Catalog.clip_url("http://site.com/a.jpg") == "", "texto e http ficam de fora")
	_ok(Catalog.clip_url("data:image/jpeg;base64,AAAA").begins_with("data:image/"), "miniatura em base64")
	_cut()
	print("photo_sources_test: %s" % ("tudo certo" if fails == 0 else "%d falhas" % fails))
	quit(1 if fails > 0 else 0)


## Recorte do fundo numa pessoa desenhada (cabeça e ombros) sobre fundo de cena com listras.
func _cut() -> void:
	var w := 300
	var h := 400
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var head := Vector2(150, 140)
	var r := 48.0
	for y in h:
		for x in w:
			var c := Color(0.25 + 0.4 * x / w, 0.45, 0.75 - 0.3 * y / h)
			if (x / 18) % 2 == 0:
				c = c.darkened(0.25)
			var d := Vector2((x - head.x) / r, (y - head.y) / (r * 1.25))
			if d.length() < 1.0 or (y > head.y and absf(x - head.x) < r * 0.55):
				c = Color(0.78, 0.56, 0.44)
			elif y > head.y + r * 1.6 and absf(x - head.x) < r * 2.4:
				c = Color(0.85, 0.15, 0.12)
			img.set_pixel(x, y, c)
	var face := Rect2(head.x - r * 0.85, head.y - r * 0.9, r * 1.7, r * 1.9)
	var t := Time.get_ticks_msec()
	var out := BackgroundCut.cut(img, face)
	print("recorte: %d ms" % (Time.get_ticks_msec() - t))
	_ok(out != img and out.detect_alpha() != Image.ALPHA_NONE, "recorte saiu")
	if out == img:
		return
	_ok(out.get_pixel(10, 10).a < 0.1 and out.get_pixel(w - 10, 60).a < 0.1, "fundo transparente")
	_ok(out.get_pixel(int(head.x), int(head.y)).a > 0.9, "rosto inteiro")
	_ok(out.get_pixel(int(head.x), h - 20).a > 0.9 and out.get_pixel(int(head.x + r * 1.8), h - 20).a > 0.9, "ombros ficam")
	_ok(out.get_pixel(int(head.x + r * 2.9), int(head.y)).a < 0.2, "lado da cabeça sai")
	# Rosto fora da foto ou foto já recortada: nada muda.
	_ok(BackgroundCut.cut(out, face) == out, "foto com transparência fica como está")
	_ok(BackgroundCut.cut(img, Rect2(0, 0, 2, 2)) == img, "sem rosto, fica como está")
