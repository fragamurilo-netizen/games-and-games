extends Node
## Transporte de uma consulta. Só faz GET a fontes selecionadas e revalida
## destinos de redirecionamento. Cancelar interrompe também a leitura atual.
const Catalog := preload("res://scripts/generation/real_photo_gallery.gd")
const PAGE_LIMIT := 2 * 1024 * 1024
const IMAGE_LIMIT := 8 * 1024 * 1024
var _request: HTTPRequest
var stopped := false
var offline := false
var last_code := 0
var _active := false
## 3.45: modo síncrono, para as threads do RealPhotoFetcher (fora da árvore). Cada consulta roda
## com HTTPClient até o fim e o `await` de quem chama volta na hora. Continua baixando com o app
## em segundo plano, quando o laço principal do Godot para.
var sync := false
## Foto de qualquer site (link colado, busca de imagens). Só GET, https, sem endereço local.
var web := false


func cancel() -> void:
	if stopped:
		return
	stopped = true
	if _active and is_instance_valid(_request):
		_request.cancel_request()
		_request.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())


func _exit_tree() -> void:
	if is_instance_valid(_request):
		_request.cancel_request()


func _bytes(url: String, image: bool) -> PackedByteArray:
	if sync:
		return _bytes_sync(url, image)
	if stopped or _active:
		return PackedByteArray()
	var accept := "image/png,image/jpeg,image/webp" if image else "text/html,application/json"
	var agent := "CagePulse/%s (Godot; Android)" % ProjectSettings.get_setting("application/config/version")
	for hop in 4:
		if stopped or not _allowed(url, image):
			return PackedByteArray()
		_request = HTTPRequest.new()
		_request.use_threads = true
		_request.max_redirects = 0
		_request.timeout = 15.0 if image else 9.0
		_request.body_size_limit = IMAGE_LIMIT if image else PAGE_LIMIT
		add_child(_request)
		var proxy := OS.get_environment("HTTPS_PROXY").trim_prefix("http://").trim_suffix("/")
		if proxy.count(":") == 1 and proxy.get_slice(":", 1).is_valid_int() and "@" not in proxy:
			_request.set_https_proxy(proxy.get_slice(":", 0), int(proxy.get_slice(":", 1)))
		var err := _request.request(url, ["User-Agent: " + agent, "Accept: " + accept, "Accept-Language: pt-BR,pt;q=0.9,en;q=0.6"])
		if err != OK:
			offline = true
			_request.queue_free()
			return PackedByteArray()
		_active = true
		var reply: Array = await _request.request_completed
		_active = false
		_request.queue_free()
		if stopped:
			return PackedByteArray()
		last_code = int(reply[1])
		if int(reply[0]) == HTTPRequest.RESULT_SUCCESS and last_code == 200:
			return reply[3]
		if last_code not in [301, 302, 303, 307, 308]:
			offline = last_code == 0 or last_code >= 500 or last_code in [403, 429]
			return PackedByteArray()
		var target := ""
		for line: String in reply[2]:
			if line.to_lower().begins_with("location:"):
				target = line.substr(9).strip_edges()
		if target.begins_with("/") and not target.begins_with("//"):
			target = "https://" + url.get_slice("/", 2) + target
		url = target
	return PackedByteArray()


func _allowed(url: String, image: bool) -> bool:
	if Edition.store:
		return false
	return Catalog.allowed(url, image) or (image and web and Catalog.allowed_web(url))


func _agent() -> String:
	return "CagePulse/%s (Godot; Android)" % ProjectSettings.get_setting("application/config/version")


## A mesma consulta de `_bytes`, sem nó e sem esperar quadro: HTTPClient em laço, com limite de
## tempo e de tamanho, e os redirecionamentos revalidados.
func _bytes_sync(url: String, image: bool) -> PackedByteArray:
	var accept := "image/png,image/jpeg,image/webp,image/*" if image else "text/html,application/json"
	var limit := IMAGE_LIMIT if image else PAGE_LIMIT
	var wait_ms := 15000 if image else 9000
	for hop in 4:
		if stopped or not _allowed(url, image):
			return PackedByteArray()
		var host := url.get_slice("/", 2)
		var path := url.substr(8 + host.length())
		if path.is_empty():
			path = "/"
		var http := HTTPClient.new()
		var proxy := OS.get_environment("HTTPS_PROXY").trim_prefix("http://").trim_suffix("/")
		if proxy.count(":") == 1 and proxy.get_slice(":", 1).is_valid_int() and "@" not in proxy:
			http.set_https_proxy(proxy.get_slice(":", 0), int(proxy.get_slice(":", 1)))
		var deadline := Time.get_ticks_msec() + wait_ms
		if http.connect_to_host(host, 443, TLSOptions.client()) != OK:
			offline = true
			return PackedByteArray()
		while http.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]:
			http.poll()
			if stopped or Time.get_ticks_msec() > deadline:
				http.close()
				offline = not stopped
				return PackedByteArray()
			OS.delay_msec(8)
		if http.get_status() != HTTPClient.STATUS_CONNECTED:
			http.close()
			offline = true
			last_code = 0
			return PackedByteArray()
		var err := http.request(HTTPClient.METHOD_GET, path, ["User-Agent: " + _agent(), "Accept: " + accept, "Accept-Language: pt-BR,pt;q=0.9,en;q=0.6"])
		if err != OK:
			http.close()
			offline = true
			return PackedByteArray()
		while http.get_status() == HTTPClient.STATUS_REQUESTING:
			http.poll()
			if stopped or Time.get_ticks_msec() > deadline:
				http.close()
				offline = not stopped
				return PackedByteArray()
			OS.delay_msec(8)
		if not http.get_status() in [HTTPClient.STATUS_BODY, HTTPClient.STATUS_CONNECTED]:
			http.close()
			offline = true
			last_code = 0
			return PackedByteArray()
		last_code = http.get_response_code()
		var headers := http.get_response_headers()
		var body := PackedByteArray()
		if last_code == 200:
			while http.get_status() == HTTPClient.STATUS_BODY:
				http.poll()
				var chunk := http.read_response_body_chunk()
				if chunk.is_empty():
					OS.delay_msec(4)
				else:
					body.append_array(chunk)
					if body.size() > limit:
						http.close()
						return PackedByteArray()
				if stopped or Time.get_ticks_msec() > deadline:
					http.close()
					return PackedByteArray()
		http.close()
		if last_code == 200:
			return body
		if last_code not in [301, 302, 303, 307, 308]:
			offline = last_code >= 500 or last_code in [403, 429]
			return PackedByteArray()
		var target := ""
		for line: String in headers:
			if line.to_lower().begins_with("location:"):
				target = line.substr(9).strip_edges()
		if target.begins_with("/") and not target.begins_with("//"):
			target = "https://" + host + target
		url = target
	return PackedByteArray()


func photo(url: String) -> Image:
	# As fichas incluem URLs sem www que passam por dois redirecionamentos
	# no Brasil. Tente o mesmo caminho direto no domínio do catálogo local.
	var direct := url
	if url.begins_with("https://ufc.com/images/") or url.begins_with("https://www.ufc.com/images/"):
		direct = "https://www.ufc.com.br/images/" + url.split("/images/", true, 1)[1]
	var buf := await _bytes(direct, true)
	if not stopped and buf.is_empty() and direct != url and last_code != 0:
		buf = await _bytes(url, true)
	if stopped:
		return null
	var img := RealPhotos.image_from_buffer(buf)
	if img == null or mini(img.get_width(), img.get_height()) < 64:
		return null
	var longest := maxi(img.get_width(), img.get_height())
	if longest > 1280:
		var scale_k := 1280.0 / longest
		img.resize(maxi(1, roundi(img.get_width() * scale_k)), maxi(1, roundi(img.get_height() * scale_k)), Image.INTERPOLATE_BILINEAR)
	return img


## 3.27: a ficha do atleta na internet (ESPN). Vazio quando não acha ou sem rede.
func info(first: String, last: String) -> Dictionary:
	var key := RealPhotos.slug(first, last)
	if key == "":
		return {}
	var found := await _bytes(Catalog.espn_url(first, last), false)
	if stopped or found.is_empty():
		return {}
	var id := Catalog.espn_id(found.get_string_from_utf8(), key)
	if id == "":
		return {}
	var raw := await _bytes(Catalog.ESPN_ATHLETE + id, false)
	if stopped or raw.is_empty():
		return {}
	var out := Catalog.espn_info(raw.get_string_from_utf8())
	if not out.is_empty():
		out["pagina"] = "https://www.espn.com/mma/fighter/_/id/" + id
	return out


func search(source: String, first: String, last: String, hint := "") -> Array:
	var key := RealPhotos.slug(first, last)
	if key == "" or (source != "ufc" and RealPhotos.HOMONYMS.has(key)):
		return []
	if Catalog.SPORT_PAGES.has(source):
		var profile := Catalog.page(source,key)
		if profile == "" or stopped:
			return []
		var content := await _bytes(profile,false)
		return [] if stopped else Catalog.sports(source,content.get_string_from_utf8(),key,profile)
	if source == "wiki":
		var js := await _bytes(Catalog.wiki_url(first, last), false)
		var files := Catalog.wiki_files(js.get_string_from_utf8(), key)
		if stopped:
			return []
		# 3.16: a categoria do atleta no Commons traz mais ângulos que o verbete.
		# 3.45: o Wikidata acha a foto do verbete em qualquer língua (atleta sem página em inglês).
		if files.size() < 2 and not stopped:
			var found := await _bytes(Catalog.wikidata_search_url(first, last), false)
			var ids := Catalog.wikidata_ids(found.get_string_from_utf8(), key)
			if not ids.is_empty() and not stopped:
				var claims := await _bytes(Catalog.wikidata_claims_url(ids), false)
				for file: String in Catalog.wikidata_files(claims.get_string_from_utf8()):
					if file not in files:
						files.append(file)
		if not files.is_empty() and files.size() < Catalog.LIMIT:
			var cat := await _bytes(Catalog.commons_category_url(first, last), false)
			files.append_array(Catalog.category_files(cat.get_string_from_utf8(), key, last, files))
			files = files.slice(0, Catalog.LIMIT)
		if files.is_empty() or stopped:
			return []
		var meta := await _bytes(Catalog.commons_url(files), false)
		return Catalog.commons(meta.get_string_from_utf8(), files)
	if source == "web":
		var page := await _bytes(Catalog.bing_url(first, last), false)
		if stopped:
			return []
		return Catalog.bing(page.get_string_from_utf8(), key)
	if source == "espn":
		var found := await _bytes(Catalog.espn_url(first, last), false)
		return Catalog.espn(found.get_string_from_utf8(), key)
	if source == "banco":
		var found := await _bytes(Catalog.sportsdb_url(first, last), false)
		return Catalog.sportsdb(found.get_string_from_utf8(), key)
	if source == "sherdog":
		var listing := await _bytes(Catalog.sherdog_search(first, last), false)
		for link: String in Catalog.sherdog_pages(listing.get_string_from_utf8(), key):
			if stopped:
				break
			var page := await _bytes(link, false)
			var rows := Catalog.sherdog(page.get_string_from_utf8(), key, link)
			if not rows.is_empty():
				return rows
		return []
	var slugs := Catalog.slugs(key, hint if source == "ufc" else "", source)
	if slugs.is_empty():
		return []
	var rows := Catalog.official(key, source, slugs[0])
	for sl: String in slugs:
		var link := Catalog.page(source, sl)
		var body := await _bytes(link, false)
		if stopped or offline:
			break
		if body.is_empty():
			continue
		var html := body.get_string_from_utf8()
		var fresh := []
		match source:
			"ufc": fresh = Catalog.ufc(html, key, link)
			"pfl": fresh = Catalog.pfl(html, key, link)
			"one": fresh = Catalog.one(html, key, link)
			"fighthub": fresh = Catalog.fighthub(html, key, link)
		if fresh.is_empty():
			continue
		for old: Dictionary in rows:
			Catalog._add(fresh, old.url, old.source, old.kind, old.page, old.credit)
		return fresh
	if source == "ufc" and rows.is_empty() and not stopped and not slugs.is_empty():
		var en := "https://www.ufc.com/athlete/" + slugs[0]
		var page := await _bytes(en, false)
		if not page.is_empty():
			return Catalog.ufc(page.get_string_from_utf8(), key, en)
	return rows


## A galeria consulta um grupo apenas depois do toque do jogador.
## Miniaturas só são baixadas na seleção e ficam em memória.
func browse(group: String, first: String, last: String, hint := "") -> Array:
	if group == "web":
		return await search(group,first,last,hint)
	var key := RealPhotos.slug(first,last)
	if key.is_empty() or stopped:
		return []
	var combined := []
	var sources := Catalog.selections(group,key)
	for source: String in sources:
		for item: Dictionary in Catalog.official(key,source,key):
			Catalog._add(combined,item.url,source,item.kind,item.page,item.credit)
	for source: String in sources:
		if stopped or combined.size() >= Catalog.LIMIT:
			break
		offline = false
		var rows := await search(source,first,last,hint)
		for item: Dictionary in rows:
			Catalog._add(combined,item.url,source,item.kind,item.page,item.credit,item.caption)
		if offline and last_code == 0:
			break
		if combined.size() >= 3 and group == "portrait":
			break
	combined.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var order := {"portrait":0,"body":1,"archive":2,"event":3}
		return int(order.get(a.kind,4)) < int(order.get(b.kind,4)))
	return combined
