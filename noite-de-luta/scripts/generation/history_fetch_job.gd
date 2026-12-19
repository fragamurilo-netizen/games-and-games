extends "res://scripts/generation/real_photo_request.gd"
## Busca a carreira luta a luta de um atleta na internet (3.48): ESPN, depois Sherdog, depois
## Wikipedia. Usa o transporte das fotos (só GET, só os sites da lista, redirecionamentos
## conferidos). Devolve o que `FightHistoryWeb` leu ({} se nada) e `tried` diz por onde passou.

var tried: PackedStringArray = []


func history(first: String, last: String) -> Dictionary:
	var key := RealPhotos.slug(first, last)
	if key == "":
		return {}
	for source: String in ["espn", "sherdog", "wiki"]:
		if stopped:
			return {}
		var got: Dictionary = await _from(source, first, last, key)
		tried.append(source)
		if not got.is_empty() and not (got.get("lutas", []) as Array).is_empty():
			return got
	return {}


func _from(source: String, first: String, last: String, key: String) -> Dictionary:
	match source:
		"espn":
			var found := await _bytes(Catalog.espn_url(first, last), false)
			if stopped or found.is_empty():
				return {}
			var id := Catalog.espn_id(found.get_string_from_utf8(), key)
			if id == "":
				return {}
			var page := await _bytes(Catalog.ESPN_HISTORY + id, false)
			return {} if page.is_empty() else FightHistoryWeb.espn(page.get_string_from_utf8())
		"sherdog":
			var search := await _bytes(Catalog.sherdog_search(first, last), false)
			if stopped or search.is_empty():
				return {}
			for link: String in Catalog.sherdog_pages(search.get_string_from_utf8(), key):
				var page := await _bytes(link, false)
				if stopped:
					return {}
				if not page.is_empty():
					var out := FightHistoryWeb.sherdog(page.get_string_from_utf8())
					if not out.is_empty():
						out["pagina"] = link
						return out
			return {}
		"wiki":
			var q := (first + " " + last + " mixed martial artist").strip_edges().uri_encode()
			var search := await _bytes(Catalog.WIKI + "action=query&list=search&format=json&srlimit=3&srsearch=" + q, false)
			if stopped or search.is_empty():
				return {}
			var d: Variant = JSON.parse_string(search.get_string_from_utf8())
			if not d is Dictionary:
				return {}
			for hit: Variant in ((d as Dictionary).get("query", {}) as Dictionary).get("search", []):
				var title := String((hit as Dictionary).get("title", "")) if hit is Dictionary else ""
				if title == "" or not RealPhotos.slug(title, "").contains(RealPhotos.slug(last, "")):
					continue
				var page := await _bytes(Catalog.WIKI + "action=parse&prop=wikitext&format=json&formatversion=2&redirects=1&page=" + title.uri_encode(), false)
				if stopped or page.is_empty():
					continue
				var pd: Variant = JSON.parse_string(page.get_string_from_utf8())
				var text := String(((pd as Dictionary).get("parse", {}) as Dictionary).get("wikitext", "")) if pd is Dictionary else ""
				var out := FightHistoryWeb.wiki(text)
				if not out.is_empty():
					out["pagina"] = "https://en.wikipedia.org/wiki/" + title.replace(" ", "_").uri_encode()
					return out
			return {}
	return {}
