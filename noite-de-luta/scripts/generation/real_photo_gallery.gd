extends RefCounted
## Pesquisa de imagens fixas. Uma ficha precisa identificar o atleta antes
## de oferecer qualquer foto. Desde a 3.16 o jogador pode pedir que as fotos
## achadas modelem o rosto (PhotoModel); a foto em si nunca vai para o save.
const UFC := "https://www.ufc.com.br/athlete/"
const PFL := "https://pflmma.com/all-fighter/"
const ONE := "https://www.onefc.com/athletes/"
const PFL_BODY := "https://pflmma-prod.s3.amazonaws.com/fighters/bodyshots/"
const ONE_CDN := RealPhotos.ONE_CDN
const WIKI := "https://en.wikipedia.org/w/api.php?"
const COMMONS := "https://commons.wikimedia.org/w/api.php?"
const LIMIT := 10
const HOSTS := ["www.ufc.com.br", "www.ufc.com", "ufc.com", "dmxg5wxfqgb4u.cloudfront.net"]
const ESPN := "https://site.web.api.espn.com/apis/search/v2?"
const ESPN_HEADSHOTS := "https://a.espncdn.com/i/headshots/mma/players/full/"
## 3.27: a pose de corpo inteiro recortada da mesma ficha (tatuagens e porte) e a ficha em si.
const ESPN_STANCE := "https://a.espncdn.com/i/headshots/mma/players/stance/left/"
const ESPN_ATHLETE := "https://site.web.api.espn.com/apis/common/v3/sports/mma/athletes/"
## 3.48: a página de histórico (carreira luta a luta), lida por FightHistoryWeb.
const ESPN_HISTORY := "https://www.espn.com/mma/fighter/history/_/id/"
const SHERDOG := "https://www.sherdog.com"
## FightHub, a pedido do Murilo para uso pessoal. A ficha traz o retrato recortado em PNG.
const FIGHTHUB := "https://fighthub-app.com/en/fighters/"
const FIGHTHUB_UPLOADS := "https://fighthub-app.com/wp-content/uploads/"
## Banco público de fichas (chave de teste do TheSportsDB). Só entra quem é de luta.
const SPORTSDB := "https://www.thesportsdb.com/api/v1/json/3/searchplayers.php?p="
const GROUPS := [["portrait", "Retrato"], ["leagues", "Organizações"], ["archive", "Arquivo"], ["web", "Web"]]
const KSW := "https://www.kswmma.com/zawodnik/"
const GLORY := "https://glorykickboxing.com/fighters/"
const ACA := "https://www.aca-mma.com/en/fighters/"
const SPORT_PAGES := {"ksw":KSW, "aca":ACA, "glory":GLORY}
const SPORT_ASSETS := {"ksw":"https://www.kswmma.com/storage/", "aca":"https://www.aca-mma.com/Upload/Pictures/Fighters/",
	"glory":"https://glory.pinkyellow.network/assets/"}
const SPORT_NAMES := {"ksw":"KSW", "aca":"ACA", "glory":"GLORY"}
## 3.45: Wikidata (foto do verbete em qualquer língua, pela propriedade P18) e busca de imagens
## da web (Bing, filtro de retrato). A da web aceita qualquer site, então vem por último na fila.
const WIKIDATA := "https://www.wikidata.org/w/api.php?"
const BING := "https://www.bing.com/images/search?"
## Fontes da busca completa do "Modelar pelas fotos" (3.16), na ordem. O banco é o último recurso.
const ALL_SOURCES := ["ufc", "pfl", "one", "espn", "sherdog", "fighthub", "wiki", "banco", "web"]


static func slugs(key: String, suggested: String, source := "ufc") -> Array[String]:
	var out: Array[String] = []
	var official := RealPhotos.page_slug(key, source)
	var values := [official if official != key else "", suggested, key, key.trim_suffix("-jr")]
	if source == "ufc":
		values.append(RealPhotos.HEADINGS.get(key, ""))
	if RealPhotos.HOMONYMS.has(key):
		values = [RealPhotos.PAGES[key]]
	for raw: String in values:
		if raw.length() < 2 or raw.length() > 90 or raw != RealPhotos.slug(raw, "") or out.has(raw):
			continue
		out.append(raw)
	return out


static func page(source: String, slug: String) -> String:
	if slug.is_empty() or slug != RealPhotos.slug(slug, ""):
		return ""
	if SPORT_PAGES.has(source):
		var route := RealPhotos.aca_page(slug) if source == "aca" else slug
		return String(SPORT_PAGES[source]) + route if route != "" else ""
	match source:
		"ufc": return UFC + slug
		"pfl": return PFL + slug
		"one": return ONE + slug + "/"
		"fighthub": return FIGHTHUB + slug + "/"
	return ""


static func _safe(url: String) -> bool:
	if not url.begins_with("https://") or url.length() > 2048:
		return false
	for bad: String in ["\\", "..", "@", "\n", "\r", "\t", "#", " "]:
		if bad in url:
			return false
	var path := url.get_slice("?", 0).to_lower()
	# A CDN do UFC guarda alguns retratos antigos com %252F literal na chave.
	# Manter a URL intacta e abrir a exceção somente para os caminhos locais
	# conferidos. URLs livres, inclusive as de redirecionamento, seguem restritas.
	if "%25" in path and RealPhotos.known_legacy_photo(url):
		path = path.replace("%252f", "")
	for part: String in ["%2e", "%2f", "%5c", "%25", "%0a", "%0d", "%00"]:
		if part in path:
			return false
	return true


static func allowed(url: String, image: bool) -> bool:
	if not _safe(url):
		return false
	if not image:
		for root: String in SPORT_PAGES.values():
			if url.begins_with(root):
				return RegEx.create_from_string("^[a-zA-Z0-9_-]{2,115}/?$").search(url.trim_prefix(root)) != null
		for root: String in [UFC, PFL, ONE, "https://www.ufc.com/athlete/", "https://ufc.com/athlete/", "https://pflmma.com/fighter/", WIKI, COMMONS,
				ESPN, ESPN_ATHLETE, ESPN_HISTORY, SHERDOG + "/stats/fightfinder?", SHERDOG + "/fighter/", SPORTSDB, WIKIDATA, BING, FIGHTHUB]:
			if url.begins_with(root):
				return true
		return false
	var host := url.get_slice("/", 2)
	var path := url.get_slice("?", 0).to_lower()
	if not path.get_extension() in ["jpg", "jpeg", "webp", "png"]:
		return false
	for word: String in ["logo", "placeholder", "default-", "_default", "comingsoon", "no_image", "no-profile", "montagem", "silhouette"]:
		if path.contains(word):
			return false
	for sport: String in SPORT_ASSETS:
		var root := String(SPORT_ASSETS[sport])
		if not url.begins_with(root):
			continue
		var file := url.trim_prefix(root)
		if sport == "ksw":
			return RegEx.create_from_string("^[0-9]{4}-[0-9]{2}/[0-9]+-[A-Za-z0-9_.-]+$").search(file) != null
		if sport == "aca":
			return RegEx.create_from_string("^[0-9a-fA-F]{32}_[A-Za-z0-9]+_[0-9]+x[0-9]+[.](png|jpg|webp)$").search(file) != null
		return RegEx.create_from_string("^(fighters/[a-zA-Z0-9_-]+/)?[a-zA-Z0-9_.-]+$").search(file) != null
	if host in HOSTS:
		var local := path.trim_prefix("https://" + host)
		return local.begins_with("/images/") or local.begins_with("/styles/") or local.begins_with("/s3/files/")
	if url.begins_with(RealPhotos.PFL_HEADSHOTS) or url.begins_with(PFL_BODY):
		return RealPhotos.is_site_photo(url.replace(PFL_BODY, RealPhotos.PFL_HEADSHOTS))
	if url.begins_with(ONE_CDN):
		return true
	if url.begins_with(ESPN_HEADSHOTS) or url.begins_with(ESPN_STANCE):
		return url.get_file().get_basename().is_valid_int()
	if url.begins_with(SHERDOG + "/image_crop/"):
		return "/_images/fighter/" in path
	if url.begins_with(FIGHTHUB_UPLOADS):
		return RegEx.create_from_string("^/wp-content/uploads/\\d{4}/\\d{2}/[a-z0-9-]+\\.(png|jpe?g|webp)$").search(path.trim_prefix("https://fighthub-app.com")) != null
	if host in ["www.thesportsdb.com", "r2.thesportsdb.com"]:
		return "/images/media/player/" in path
	return host in ["upload.wikimedia.org", "thumb.wikimedia.org"] and path.begins_with("https://" + host + "/wikipedia/commons/")


## Foto de um site qualquer (link colado pelo jogador ou achado na busca de imagens): só https,
## caminho limpo e nunca endereço da própria rede. O conteúdo ainda passa pela leitura de imagem.
static func allowed_web(url: String) -> bool:
	if not _safe(url):
		return false
	var host := url.get_slice("/", 2).to_lower()
	if host.is_empty() or ":" in host or not "." in host or host.ends_with(".local") or host.ends_with(".internal") or host == "localhost":
		return false
	var parts := host.split(".")
	if parts.size() == 4 and parts[0].is_valid_int() and parts[3].is_valid_int():
		var a := int(parts[0])
		var b := int(parts[1])
		if a in [0, 10, 127] or (a == 169 and b == 254) or (a == 172 and b >= 16 and b <= 31) or (a == 192 and b == 168) or a >= 224:
			return false
	return true


static func _match(text: String, pattern: String) -> String:
	var result := RegEx.create_from_string(pattern).search(text)
	return result.get_string(1).strip_edges().xml_unescape() if result != null else ""


static func _attr(tag: String, key: String) -> String:
	var pattern := "(?i)\\s" + key + "\\s*=\\s*"
	var value := _match(tag, pattern + '"([^"]*)"')
	return value if value != "" else _match(tag, pattern + "'([^']*)'")


static func _without_nick(title: String) -> String:
	return RegEx.create_from_string('[“"«][^”"»]{1,52}[”"»]').sub(title, "", true)


static func _plain(text: String) -> String:
	return RegEx.create_from_string("<[^>]*>").sub(text, "", true).xml_unescape().replace("\n", " ").strip_edges().left(220)


static func _add(items: Array, url: String, source: String, kind: String, link: String, credit: String, caption := "") -> void:
	if not allowed(url, true) or items.size() >= LIMIT:
		return
	var filename := url.get_slice("?", 0).get_file().to_lower()
	for item: Dictionary in items:
		if item.url.get_slice("?", 0).get_file().to_lower() == filename and item.kind == kind:
			return
	items.append({"url": url, "source":source, "kind":kind, "page":link, "credit":credit, "caption":caption})


static func official(key: String, source: String, slug: String) -> Array:
	var out := []
	if source == "espn":
		var id := RealPhotos.sports_id(key)
		if id != "":
			_add(out, ESPN_HEADSHOTS + id + ".png", "espn", "portrait", "https://www.espn.com/mma/fighter/_/id/" + id, "ESPN")
		return out
	if source != "" and source == RealPhotos.official_source(key):
		var profile := RealPhotos.page_slug(key, source)
		var credit := "ONE Championship" if source == "one" else source.to_upper()
		_add(out, RealPhotos.official_url(key), source, "portrait", page(source, profile if profile != "" else slug), credit)
	return out


static func _matches(label: String, key: String) -> bool:
	var clean := RealPhotos.slug(_without_nick(label), "")
	for target: String in [key, RealPhotos.HEADINGS.get(key, key)]:
		if clean == target or clean.begins_with(target + "-"):
			return true
	return false


static func ufc(html: String, key: String, link: String) -> Array:
	if key.is_empty() or not RealPhotos.page_matches(html, key):
		return []
	var out := []
	var photos := []
	var reports := []
	_add(out, RealPhotos._portrait_url(html), "ufc", "portrait", link, "UFC")
	for result: RegExMatch in RegEx.create_from_string("(?i)<(?:img|source|meta)\\b[^>]{1,4000}>").search_all(html):
		var tag := result.get_string()
		var url := _attr(tag, "src")
		var caption := _attr(tag, "alt")
		if tag.begins_with("<meta") and _attr(tag, "property") in ["og:image", "og:image:url"]:
			url = _attr(tag, "content")
			if url.get_slice("/", 2) in HOSTS and RealPhotos.is_site_photo(url):
				_add(out, url, "ufc", "portrait", link, "UFC")
			continue
		if url.is_empty():
			url = _attr(tag, "data-src")
		if url.is_empty():
			url = _attr(tag, "srcset").get_slice(" ", 0).trim_suffix(",")
		if url.begins_with("/") and not url.begins_with("//"):
			url = "https://" + link.get_slice("/", 2) + url
		if url.get_slice("/", 2) not in HOSTS or not allowed(url, true):
			continue
		if "hero-profile__image" in _attr(tag, "class") or "/athlete_bio_full_body/" in url:
			if caption == "" or _matches(caption, key):
				_add(out, url, "ufc", "body", link, "UFC")
		elif "headshot" in url and RealPhotos.slug(caption, "") in [key, RealPhotos.HEADINGS.get(key, key)]:
			_add(photos, url, "ufc", "portrait", link, "UFC")
		elif _matches(caption, key) and not "headshot" in url:
			var credit := _match(caption, "\\(([^()]{3,155})\\)\\s*$")
			if credit != "":
				caption = caption.trim_suffix("(" + credit + ")").strip_edges()
			_add(reports, url, "ufc", "event", link, credit if credit != "" else "UFC", _plain(caption))
	for item: Dictionary in photos + reports:
		_add(out, item.url, item.source, item.kind, item.page, item.credit, item.caption)
	return out


static func pfl(html: String, key: String, link: String) -> Array:
	var out := []
	# A PFL acrescenta a categoria após a barra vertical em parte das fichas.
	var title := _match(html, "(?is)<title>([^<]+)</title>").get_slice("|", 0)
	if key.is_empty() or RealPhotos.slug(title, "") != key:
		return out
	var portrait := _match(html, '"url"\\s*:\\s*"(https://pflmma-prod\\.s3\\.amazonaws\\.com/fighters/headshots/[^"]+)"')
	_add(out, portrait, "pfl", "portrait", link, "PFL")
	for result: RegExMatch in RegEx.create_from_string("(?i)<img\\b[^>]{1,2048}>").search_all(html):
		var tag := result.get_string()
		var url := _attr(tag, "src")
		if "fighter-body" in _attr(tag, "class") and url.begins_with(PFL_BODY):
			_add(out, url, "pfl", "body", link, "PFL")
			break
	return out


static func one(html: String, key: String, link: String) -> Array:
	var out := []
	var name := _match(html, "(?is)<h1[^>]*>([^<]+)</h1>")
	if key.is_empty() or RealPhotos.slug(_without_nick(name), "") != key:
		return out
	var tag := _match(html, '(?i)(<meta[^>]{0,600}property="og:image"[^>]{0,600}>)')
	var url := _attr(tag, "content")
	if not url.begins_with(ONE_CDN):
		return out
	# A foto de capa pode vir só com o apelido no nome do arquivo. Nesses
	# casos conferir o mesmo endereço no bloco do retrato, antes do título.
	var banner := html.find('class="athlete-banner')
	var end := html.find("<h1", banner) if banner >= 0 else -1
	var header := html.substr(banner, end - banner) if end > banner and end - banner <= 16000 else ""
	var photo := _match(header, "(?i)(<img[^>]{1,8192}>)")
	if _matches(url.get_file().replace("_", " "), key) or (photo != "" and url in photo):
		_add(out, url, "one", "portrait", link, "ONE Championship")
		var small := _attr(photo, "src")
		if small.begins_with(ONE_CDN) and small.get_basename() == url.get_basename() + "-600x583":
			_add(out, small, "one", "portrait", link, "ONE Championship")
	return out


## ESPN: a busca devolve o atleta de MMA com o retrato oficial da ficha.
static func espn_url(first: String, last: String) -> String:
	return ESPN + "limit=10&type=player&query=" + (first + " " + last).strip_edges().left(96).uri_encode()


static func espn(raw: String, key: String) -> Array:
	var out := []
	var answer: Variant = (JSON.parse_string(raw) if raw.strip_edges() != "" else null)
	if not answer is Dictionary or not answer.get("results") is Array:
		return out
	for group: Variant in answer.results:
		if not group is Dictionary or not group.get("contents") is Array:
			continue
		for row: Variant in group.contents:
			if not row is Dictionary or _text(row.get("sport", "")) != "mma" or not _matches(_text(row.get("displayName", "")), key):
				continue
			var image: Variant = row.get("image")
			var url := _text(image.get("default", "")) if image is Dictionary else _text(image)
			var link: Variant = row.get("link")
			var web := _text(link.get("web", "")) if link is Dictionary else ""
			var page_url := web if web.begins_with("https://www.espn.com/mma/fighter/") else "https://www.espn.com/mma/"
			# 3.27: sem imagem na busca (atletas das ligas regionais), tenta pelo número da ficha.
			var found := RegEx.create_from_string("/id/(\\d+)").search(web)
			var id := found.get_string(1) if found != null else url.get_slice("?", 0).get_file().get_basename()
			if url == "" and id.is_valid_int():
				url = ESPN_HEADSHOTS + id + ".png"
			_add(out, url, "espn", "portrait", page_url, "ESPN")
			# 3.27: a mesma ficha tem a pose de corpo inteiro, sem fundo.
			if id.is_valid_int():
				_add(out, ESPN_STANCE + id + ".png", "espn", "body", page_url, "ESPN")
	return out


## 3.27: o número do atleta na ESPN (a busca acha pelo nome; a ficha vem pelo número).
static func espn_id(raw: String, key: String) -> String:
	var answer: Variant = (JSON.parse_string(raw) if raw.strip_edges() != "" else null)
	if not answer is Dictionary or not answer.get("results") is Array:
		return ""
	for group: Variant in answer.results:
		if not group is Dictionary or not group.get("contents") is Array:
			continue
		for row: Variant in group.contents:
			if not row is Dictionary or _text(row.get("sport", "")) != "mma" or not _matches(_text(row.get("displayName", "")), key):
				continue
			var link: Variant = row.get("link")
			var web := _text(link.get("web", "")) if link is Dictionary else ""
			var found := RegEx.create_from_string("/id/(\\d+)").search(web)
			if found != null:
				return found.get_string(1)
	return ""


## 3.27: a ficha do atleta na ESPN, no formato da ficha do jogo. Só o que a ficha traz.
## {apelido, altura (cm), envergadura (cm), nascimento [ano, mês, dia], base ("canhoto"/"destro"),
##  equipe, cartel [v, d, e], pais (nome), categoria, fonte}.
static func espn_info(raw: String) -> Dictionary:
	var answer: Variant = (JSON.parse_string(raw) if raw.strip_edges() != "" else null)
	if not answer is Dictionary:
		return {}
	var a: Variant = answer.get("athlete", answer)
	if not a is Dictionary or _text(a.get("displayName", "")) == "":
		return {}
	var out := {"nome": _text(a.displayName), "fonte": "ESPN"}
	var nick := _text(a.get("nickname", "")).strip_edges()
	if nick != "" and nick.length() <= 40:
		out["apelido"] = nick
	var h := _inches(_text(a.get("displayHeight", "")))
	if h > 0.0:
		out["altura"] = roundi(h * 2.54)
	var r := _inches(_text(a.get("displayReach", "")))
	if r > 0.0:
		out["envergadura"] = roundi(r * 2.54)
	var dob := _text(a.get("displayDOB", "")).split("/")
	# A ficha da ESPN escreve dia/mês/ano (Khamzat Chimaev: 1/5/1994, nascido em 1º de maio).
	if dob.size() == 3 and dob[2].is_valid_int() and dob[0].is_valid_int() and dob[1].is_valid_int() and int(dob[1]) <= 12:
		out["nascimento"] = [int(dob[2]), int(dob[1]), int(dob[0])]
	var stance: Variant = a.get("stance")
	var stance_text := _text(stance.get("text", "")) if stance is Dictionary else ""
	if stance_text.to_lower() in ["southpaw", "orthodox", "switch"]:
		out["base"] = {"southpaw": "canhoto", "orthodox": "destro", "switch": "troca"}[stance_text.to_lower()]
	var team: Variant = a.get("association")
	if team is Dictionary and _text(team.get("name", "")) != "":
		out["equipe"] = _text(team.name)
	if _text(a.get("citizenship", "")) != "":
		out["pais"] = _text(a.citizenship)
	var wc: Variant = a.get("weightClass")
	if wc is Dictionary and _text(wc.get("text", "")) != "":
		out["categoria"] = _text(wc.text)
	var summary: Variant = a.get("statsSummary")
	if summary is Dictionary and summary.get("statistics") is Array:
		for st: Variant in summary.statistics:
			if st is Dictionary and _text(st.get("name", "")) == "wins-losses-draws":
				var parts := _text(st.get("displayValue", "")).split("-")
				if parts.size() == 3 and parts[0].is_valid_int() and parts[1].is_valid_int() and parts[2].is_valid_int():
					out["cartel"] = [int(parts[0]), int(parts[1]), int(parts[2])]
	return out


## Texto de um campo do JSON: null (campo vazio na ESPN) vira "".
static func _text(v: Variant) -> String:
	return "" if v == null else str(v)


## 6' 2" → 74; 75" → 75.
static func _inches(text: String) -> float:
	var t := text.replace("\"", "").strip_edges()
	if t == "":
		return 0.0
	if "'" in t:
		var ft := t.get_slice("'", 0).strip_edges()
		var inch := t.get_slice("'", 1).strip_edges()
		if not ft.is_valid_int():
			return 0.0
		return float(int(ft)) * 12.0 + (float(inch) if inch.is_valid_float() else 0.0)
	return float(t) if t.is_valid_float() else 0.0


## Sherdog: a busca por nome leva à ficha; a ficha tem a foto oficial do atleta.
static func sherdog_search(first: String, last: String) -> String:
	return SHERDOG + "/stats/fightfinder?SearchTxt=" + (first + " " + last).strip_edges().left(96).uri_encode()


static func sherdog_pages(html: String, key: String) -> Array[String]:
	var out: Array[String] = []
	for result: RegExMatch in RegEx.create_from_string('href="(/fighter/([A-Za-z0-9-]{3,90})-(\\d{1,8}))"').search_all(html):
		var name := result.get_string(2).replace("-", " ")
		var link := SHERDOG + result.get_string(1)
		if _matches(name, key) and link not in out:
			out.append(link)
	return out.slice(0, 2)


static func sherdog(html: String, key: String, link: String) -> Array:
	var out := []
	var title := _match(html, "(?is)<title>([^<]+)</title>").get_slice(" MMA Stats", 0)
	if not _matches(title, key):
		return out
	var tag := _match(html, '(?i)(<meta[^>]{0,300}property="og:image"[^>]{0,300}>)')
	var path := _attr(tag, "content")
	if path.begins_with("/image_crop/") and "/_images/fighter/" in path:
		var original := path.get_slice("/_images/", 1)
		_add(out, SHERDOG + "/image_crop/600/900/_images/" + original, "sherdog", "portrait", link, "Sherdog")
	return out


## O retrato da ficha do FightHub é o PNG da biblioteca de mídia com o nome do atleta.
## As miniaturas da mesma foto (sufixo -LxA) voltam para o arquivo inteiro.
static func fighthub(html: String, key: String, link: String) -> Array:
	var out := []
	var title := _match(html, "(?is)<title>([^<]+)</title>").get_slice(":", 0)
	if not _matches(title, key):
		return out
	var sized := RegEx.create_from_string("-\\d{2,4}x\\d{2,4}(\\.[a-z]+)$")
	for found: RegExMatch in RegEx.create_from_string('(?i)<img[^>]{0,600}>').search_all(html):
		var src := _attr(found.get_string(), "src")
		if not src.begins_with(FIGHTHUB_UPLOADS):
			continue
		src = sized.sub(src.get_slice("?", 0), "$1")
		var name := src.get_file().get_basename()
		if name == key or (name.begins_with(key + "-") and name.trim_prefix(key + "-").is_valid_int()):
			_add(out, src, "fighthub", "portrait", link, "FightHub")
	return out


static func sportsdb_url(first: String, last: String) -> String:
	return SPORTSDB + (first + " " + last).strip_edges().left(96).uri_encode()


## Só ficha de luta com o nome certo. Futebol e outros esportes ficam de fora.
static func sportsdb(raw: String, key: String) -> Array:
	var out := []
	var answer: Variant = (JSON.parse_string(raw) if raw.strip_edges() != "" else null)
	if not answer is Dictionary or not answer.get("player") is Array:
		return out
	for row: Variant in answer.player:
		if not row is Dictionary or not _matches(_text(row.get("strPlayer", "")), key):
			continue
		var sport := _text(row.get("strSport", "")).to_lower()
		if sport not in ["fighting", "mma", "mixed martial arts"]:
			continue
		var page_url := _text(row.get("strWebsite", ""))
		if not page_url.begins_with("https://"):
			page_url = "https://www.thesportsdb.com/player/" + _text(row.get("idPlayer", ""))
		for field: String in ["strCutout", "strThumb", "strRender"]:
			var url := _text(row.get(field, ""))
			if url.begins_with("https://"):
				var kind := "body" if field == "strRender" else "portrait"
				_add(out, url, "banco", kind, page_url, "TheSportsDB")
	return out


## Commons: as fotos da categoria do atleta (mais ângulos que o verbete).
static func commons_category_url(first: String, last: String) -> String:
	var title := (first + " " + last).strip_edges().left(96).replace("|", "")
	if title == title.to_lower() or title == title.to_upper():
		title = title.capitalize()
	return COMMONS + "action=query&format=json&list=categorymembers&cmtype=file&cmlimit=40&cmtitle=" + ("Category:" + title).uri_encode()


static func category_files(raw: String, key: String, last: String, have: Array) -> Array:
	var out := []
	var answer: Variant = (JSON.parse_string(raw) if raw.strip_edges() != "" else null)
	if not answer is Dictionary or not answer.get("query") is Dictionary or not answer.query.get("categorymembers") is Array:
		return out
	var surname := RealPhotos.slug(last, "").get_slice("-", 0)
	for row: Variant in answer.query.categorymembers:
		if not row is Dictionary or not row.get("title") is String:
			continue
		var file := String(row.title)
		var fn := RealPhotos.slug(file.trim_prefix("File:").replace("_", " "), "")
		if file.begins_with("File:") and file not in have and file not in out and not "-vs-" in fn and (surname == "" or surname in fn) \
				and file.get_extension().to_lower() in ["jpg", "jpeg", "png", "webp"]:
			out.append(file)
	return out


## Usa o verbete de MMA como índice. Uma categoria homônima no Commons
## pode ser de outro esportista. Só são exibidos arquivos daquele verbete.
static func wiki_url(first: String, last: String) -> String:
	var title := (first + " " + last).strip_edges().left(96).replace("|", "")
	if title == title.to_lower() or title == title.to_upper():
		title = title.capitalize()
	return WIKI + "action=query&format=json&redirects=1&prop=extracts%7Cpageimages%7Cimages&exintro=1&explaintext=1&pilicense=free&piprop=name&imlimit=100&titles=" + (title + "|" + title + " (fighter)|" + title + " (mixed martial artist)").uri_encode()


static func _pages(raw: String) -> Array:
	var answer: Variant = (JSON.parse_string(raw) if raw.strip_edges() != "" else null)
	if answer is Dictionary and answer.get("query") is Dictionary and answer.query.get("pages") is Dictionary:
		return answer.query.pages.values()
	return []


static func wiki_files(raw: String, key: String) -> Array:
	var out := []
	for doc: Variant in _pages(raw):
		if not doc is Dictionary or doc.has("missing") or not doc.get("title") is String:
			continue
		if RealPhotos.slug(doc.title.get_slice(" (", 0), "") != key or not "mixed martial artist" in String(doc.get("extract", "")).to_lower():
			continue
		var main := String(doc.get("pageimage", "")).replace("_", " ")
		if main != "":
			out.append("File:" + main)
		if doc.get("images") is Array:
			for row: Variant in doc.images:
				if not row is Dictionary or not row.get("title") is String:
					continue
				var file := String(row.title)
				var fn := RealPhotos.slug(file.trim_prefix("File:").replace("_", " "), "")
				if file.begins_with("File:") and fn.begins_with(key + "-") and not "-vs-" in fn and file not in out and file.get_extension().to_lower() in ["jpg", "jpeg", "png", "webp"]:
					out.append(file)
	return out.slice(0, LIMIT)


static func commons_url(files: Array) -> String:
	return COMMONS + "action=query&format=json&prop=imageinfo&iiprop=url%7Cextmetadata&iiurlwidth=800&iiurlheight=1024&iiextmetadatafilter=Artist%7CLicenseShortName%7CUsageTerms&titles=" + "|".join(files).uri_encode()


static func _metadata(info: Dictionary, field: String) -> String:
	var data: Variant = info.get("extmetadata")
	if data is Dictionary and data.get(field) is Dictionary:
		return _plain(String(data[field].get("value", "")))
	return ""


static func commons(raw: String, files: Array) -> Array:
	var out := []
	for doc: Variant in _pages(raw):
		if not doc is Dictionary or doc.get("title") not in files or not doc.get("imageinfo") is Array or doc.imageinfo.is_empty():
			continue
		var info: Variant = doc.imageinfo[0]
		if not info is Dictionary:
			continue
		var url := String(info.get("thumburl", info.get("url", ""))).get_slice("?", 0)
		var credit := _metadata(info, "Artist")
		var license := _metadata(info, "LicenseShortName")
		var link := String(info.get("descriptionurl", ""))
		if not _safe(link) or not link.begins_with("https://commons.wikimedia.org/wiki/File:") or license == "" or credit == "" or url.get_slice("/", 2) not in ["upload.wikimedia.org", "thumb.wikimedia.org"]:
			continue
		_add(out, url, "wiki", "archive", link, credit + "  ·  " + license)
	return out


# --- Wikidata (3.45) --------------------------------------------------------------------------

static func wikidata_search_url(first: String, last: String) -> String:
	return WIKIDATA + "action=wbsearchentities&format=json&language=en&uselang=en&type=item&limit=7&search=" + (first + " " + last).strip_edges().left(96).uri_encode()


const FIGHTER_WORDS := ["martial", "mma", "fighter", "kickbox", "boxer", "wrestler", "judoka", "grappler", "lutador", "luchador", "combattant"]


## Itens com o nome do atleta e descrição de lutador.
static func wikidata_ids(raw: String, key: String) -> Array:
	var out := []
	var answer: Variant = (JSON.parse_string(raw) if raw.strip_edges() != "" else null)
	if not answer is Dictionary or not answer.get("search") is Array:
		return out
	for row: Variant in answer.search:
		if not row is Dictionary:
			continue
		var id := _text(row.get("id", ""))
		var desc := _text(row.get("description", "")).to_lower()
		var label := _text(row.get("label", ""))
		if not id.begins_with("Q") or not id.substr(1).is_valid_int() or not _matches(label, key):
			continue
		for word: String in FIGHTER_WORDS:
			if word in desc:
				out.append(id)
				break
	return out.slice(0, 3)


static func wikidata_claims_url(ids: Array) -> String:
	return WIKIDATA + "action=wbgetentities&format=json&props=claims&ids=" + "|".join(ids).uri_encode()


## Os arquivos do Commons da propriedade "imagem" (P18), no formato "File:Nome.jpg".
static func wikidata_files(raw: String) -> Array:
	var out := []
	var answer: Variant = (JSON.parse_string(raw) if raw.strip_edges() != "" else null)
	if not answer is Dictionary or not answer.get("entities") is Dictionary:
		return out
	for ent: Variant in answer.entities.values():
		if not ent is Dictionary or not ent.get("claims") is Dictionary or not ent.claims.get("P18") is Array:
			continue
		for claim: Variant in ent.claims.P18:
			if not claim is Dictionary or not claim.get("mainsnak") is Dictionary:
				continue
			var snak: Dictionary = claim.mainsnak
			var value: Variant = snak.get("datavalue", {}).get("value") if snak.get("datavalue") is Dictionary else null
			if value is String and String(value).get_extension().to_lower() in ["jpg", "jpeg", "png", "webp"]:
				var file := "File:" + String(value).replace("_", " ")
				if file not in out:
					out.append(file)
	return out.slice(0, LIMIT)


# --- Busca de imagens da web (3.45) -----------------------------------------------------------

static func bing_url(first: String, last: String) -> String:
	var q := ("\"%s\" mma" % (first + " " + last).strip_edges().left(96))
	return BING + "q=" + q.uri_encode() + "&qft=%2Bfilterui%3Aface-portrait&form=IRFLTR&first=1"


## Os resultados da busca de imagens: cada `class="iusc"` traz um `m="{...}"` com a imagem
## (murl), a página (purl) e o título (t). Fica só o que tem o sobrenome no título ou na página.
static func bing(html: String, key: String) -> Array:
	var out := []
	var last_word := key.get_slice("-", key.get_slice_count("-") - 1)
	for m: RegExMatch in RegEx.create_from_string('(?s)class="iusc"[^>]{0,400}?\\sm="([^"]{20,4000})"').search_all(html):
		if out.size() >= LIMIT:
			break
		var data: Variant = JSON.parse_string(m.get_string(1).xml_unescape())
		if not data is Dictionary:
			continue
		var url := _text(data.get("murl", ""))
		var page_url := _text(data.get("purl", ""))
		var title := RealPhotos.slug(_text(data.get("t", "")), "")
		if not (last_word in title or last_word in RealPhotos.slug(page_url, "")):
			continue
		if not allowed_web(url) or not page_url.begins_with("https://") or not _safe(page_url):
			continue
		var dup := false
		for item: Dictionary in out:
			if item.url == url:
				dup = true
		if not dup:
			out.append({"url": url, "source": "web", "kind": "portrait", "page": page_url, "credit": page_url.get_slice("/", 2), "caption": _text(data.get("t", "")).left(120)})
	return out


## O endereço da foto que está na área de transferência: link direto, link do Google Imagens
## (`imgres?imgurl=`) ou a própria imagem em base64 (miniatura do Google). Vazio se não for foto.
static func clip_url(text: String) -> String:
	text = text.strip_edges()
	if text.begins_with("data:image/") and ";base64," in text:
		return text
	if not text.begins_with("https://"):
		return ""
	if "imgurl=" in text:
		var inner := text.get_slice("imgurl=", 1).get_slice("&", 0).uri_decode()
		if inner.begins_with("https://"):
			text = inner
	return text if allowed_web(text) else ""


## Consulta dedicada a retratos fixos. Exige o nome completo na ficha
## e no retrato, e rejeita promoções, fotos de fundo e outros atletas.
static func sports(source: String, html: String, key: String, link: String) -> Array:
	var out := []
	if not SPORT_PAGES.has(source) or key == "" or link.is_empty() or RealPhotos.HOMONYMS.has(key) or link != page(source,key):
		return out
	var title := _plain(_match(html,"(?is)<title[^>]*>(.*?)</title>"))
	var heading := _plain(_match(html,"(?is)<h1[^>]*>(.*?)</h1>"))
	if source == "ksw":
		heading = title.get_slice("|",0).strip_edges()
	if RealPhotos.slug(_without_nick(heading),"") != key:
		return out
	if source == "aca":
		for meta in RegEx.create_from_string("(?i)<meta[^>]+>").search_all(html):
			if _attr(meta.get_string(), "property") == "og:image":
				var image := _attr(meta.get_string(), "content").replace("/en/Upload/","/Upload/")
				if image.begins_with(SPORT_ASSETS.aca):
					_add(out, image, source, "portrait", link, SPORT_NAMES[source])
				break
		return out
	for m in RegEx.create_from_string("(?i)<img[^>]+>").search_all(html):
		var tag := m.get_string()
		if RealPhotos.slug(_without_nick(_attr(tag,"alt")),"") != key:
			continue
		var classes := _attr(tag,"class").split(" ")
		var url := _attr(tag,"src")
		if source == "ksw":
			if "fighter-photo" not in classes and "fighter-photo-lg" not in classes:
				continue
			if url.begins_with("/storage/"):
				url = "https://www.kswmma.com" + url
		elif "front" not in classes or "flag" in url or "spotlight" in url or int(_attr(tag,"width")) < 240:
			continue
		if url.begins_with(SPORT_ASSETS[source]):
			_add(out, url, source, "portrait", link, SPORT_NAMES[source])
	return out


static func selections(group: String, key: String) -> Array:
	if group == "archive":
		return ["sherdog","fighthub","wiki","banco"]
	if group == "leagues":
		var sources := ["ksw","aca","glory","one","pfl","ufc"]
		var home := RealPhotos.sports_league(key)
		if home in sources:
			sources.erase(home)
			sources.push_front(home)
		return sources
	if RealPhotos.HOMONYMS.has(key):
		return ["ufc"]
	var home := RealPhotos.official_source(key)
	if home == "":
		home = RealPhotos.sports_league(key)
	var candidates := ["espn","ufc","pfl","one"]
	if home != "" and (SPORT_PAGES.has(home) or home in candidates):
		candidates.erase(home)
		candidates.push_front(home)
	return candidates
