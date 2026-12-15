class_name RealPhotos
extends RefCounted
## Fotos de verdade dos lutadores do Mundo real (1.80, versão pessoal). Ficam só no aparelho, em
## `user://fotos_reais/<slug>.png` (nunca no repositório): baixadas no celular pelo
## `RealPhotoFetcher` (site do UFC primeiro, Wikipédia se não achar) ou escolhidas na galeria pela
## ficha do lutador. Valem pelo nome, então passam de uma carreira para a outra.
##
## Com foto, o retrato do lutador (Portraits, `spec.photo`) é a foto recortada no rosto e nos
## ombros; o boneco da luta 2D continua desenhado.

const DIR := "user://fotos_reais"
const SIDE := 512
const ACCENTS := {"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "ą": "a", "é": "e", "è": "e", "ê": "e", "ë": "e",
	"ę": "e", "ě": "e", "í": "i", "ì": "i", "î": "i", "ï": "i", "ı": "i", "ó": "o", "ò": "o", "ô": "o", "õ": "o", "ö": "o", "ő": "o",
	"ø": "o", "ú": "u", "ù": "u", "û": "u", "ü": "u", "ů": "u", "ű": "u", "ç": "c", "č": "c", "ć": "c", "ñ": "n", "ń": "n", "ň": "n",
	"ř": "r", "š": "s", "ś": "s", "ș": "s", "ş": "s", "ž": "z", "ź": "z", "ż": "z", "ď": "d", "đ": "d", "ť": "t", "ț": "t", "ł": "l",
	"ľ": "l", "ý": "y", "ğ": "g", "ė": "e", "İ": "i"}

## Sobe a cada foto nova ou apagada (o retrato guardado na memória troca).
static var rev := 0
static var _has := {}
static var _profiles := {}
static var _links := {}
static var _pfl := {}
const PFL_HEADSHOTS := "https://pflmma-prod.s3.amazonaws.com/fighters/headshots/"
## A grafia da ficha às vezes difere da usada no ranking.
const PAGES := {"anthony-romero":"anthony-romero-0", "regina-tarin":"regina-malpica-rivera", "abusupiyan-magomedov":"abus-magomedov",
	"sharabutdin-magomedov":"shara-magomedov", "beatriz-mesquita":"bia-mesquita",
	"patricio-pitbull":"patricio-freire", "quinton-jackson":"rampage-jackson"}
const HEADINGS := {"maheshate-hayisaer":"maheshate", "rong-zhu":"rongzhu", "alateng-heili":"alatengheili",
	"mingyang-zhang":"zhang-mingyang", "weili-zhang":"zhang-weili",
	"xiaonan-yan":"yan-xiaonan", "cong-wang":"wang-cong",
	"su-mudaerji":"sumudaerji", "mizuki-inoue":"mizuki", "benson-henderson":"ben-henderson",
	"abusupiyan-magomedov":"abus-magomedov", "sharabutdin-magomedov":"shara-magomedov",
	"beatriz-mesquita":"bia-mesquita", "quinton-jackson":"rampage-jackson"}
## O endereço sem sufixo é do peso-leve canadense. Só aceitar a
## ficha de Los Angeles para o atleta do peso-pena, inclusive ao renovar a foto.
const HOMONYMS := {"anthony-romero": "Los Angeles"}
static var _versions := {}
static var _cleared_at := 0

class Updates:
	extends RefCounted
	signal changed(path: String)
static var updates := Updates.new()

## Mapeamento consultado em 14/12/2026 nas fichas oficiais. Só caminhos
## relativos do site, sem guardar imagens nem identificar o jogador na rede.
static func official_url(key: String) -> String:
	if _links.is_empty():
		_links = DataDB._load("res://data/world/fotos_ufc.json")
		_pfl = DataDB._load("res://data/world/fotos_pfl.json")
	if _pfl.has(key):
		var url := PFL_HEADSHOTS + String(_pfl[key])
		return url if is_site_photo(url) else ""
	var leaf := String(_links.get(key, ""))
	if leaf.is_empty() or ".." in leaf or ":" in leaf or leaf.begins_with("/"):
		return ""
	return "https://www.ufc.com.br/images/" + leaf


## As lendas aposentadas da primeira temporada entram pelo arquivo de
## história, sem a marca de lutador ativo. A chave da história vale só
## dentro do próprio mundo, inclusive em carreiras de versões anteriores.
static func eligible(f: Fighter, w: GameWorld = null) -> bool:
	if RealWorld.is_real_fighter(f):
		return true
	return w != null and f != null and f.retired and RealWorld.is_real(w) and w.fighter(f.id) == f and History.is_legend(w, f)


static func _changed(path: String) -> void:
	rev += 1
	if path == "":
		_has.clear()
		_versions.clear()
		_cleared_at = rev
	else:
		_has.erase(path)
		_versions[path] = rev
	updates.changed.emit(path)


## A escolha posterior do jogador prevalece sobre uma fila já iniciada.
static func changed_since(first: String, last: String, since: int) -> bool:
	return int(_versions.get(path_for(first, last), _cleared_at)) > since


## Cada nova foto só invalida a textura do respectivo atleta.
static func bind_photo(spec: Dictionary) -> void:
	var path := String(spec.photo_path)
	if _available(path):
		spec["photo"] = "%s#%d" % [path, int(_versions.get(path, 0))]
		spec["temp"] = true
	else:
		spec.erase("photo")
		spec.erase("temp")


## Estudo de rosto para a foto estática. Os índices são os do editor, em ordem
## de formato, olhos, nariz, boca, sobrancelhas, queixo e expressão. As medidas
## locais an_* seguem VisualIdentity. O desenho é uma interpretação artística.
static func profile(key: String) -> Dictionary:
	if _profiles.is_empty():
		_profiles = DataDB._load("res://data/world/retratos_reais.json")
	var study: Dictionary = _profiles.get(key, {})
	if not study.has_all(["fs", "es", "ns", "mt", "bw", "cn", "ex"]) and not official_url(key).is_empty():
		# Quando só temos a ficha e o endereço oficial, o desenho provisório
		# usa variações moderadas, estáveis por atleta e independentes da vaga.
		# Não inventar uma análise facial nem copiar a foto no save ou no rig.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["retrato provisório", key])
		var fallback := {}
		for part: String in ["fs", "es", "ns", "mt", "bw", "cn"]:
			fallback[part] = rng.randi_range(0, RosterLook.OPTIONS[part].size() - 1)
		fallback["ex"] = [0, 1, 3, 5][rng.randi_range(0, 3)]
		study.merge(fallback, false)
		_profiles[key] = study
	return study


## A ficha antiga também recebe o retrato. Nunca gravar esta cópia no lutador,
## no save nem no rig. Respeitar edições e o elenco do jogador.
static func portrait_look(f: Fighter, w: GameWorld = null) -> Dictionary:
	if not eligible(f, w):
		return f.look
	# Um visual importado ou uma edição sem original guardado já é uma
	# interpretação completa do jogador.
	if f.look.has("ed") and (f.look0.is_empty() or f.look0.has("ed")):
		return f.look
	var key := slug(f.first, f.last)
	var study := profile(key)
	if study.is_empty():
		return f.look
	var out := f.look.duplicate()
	var seed_value := hash(["retrato", key])
	out["semente"] = seed_value
	# A vaga sorteada não escolhe maxilar, cor do cabelo ou marcas do rosto.
	var dna := VisualIdentity.genome(seed_value)
	for axis: String in VisualIdentity.AXES:
		dna[axis] = snappedf(float(dna[axis]) * 0.33, 0.001)
	out["dna"] = dna
	out["portrait_turn"] = (float(seed_value % 101) - 50.0) * 0.006
	out["portrait_roll"] = 0.0
	out["portrait_pitch"] = 0.14
	out["sc"] = 0.0
	out["marks"] = 0
	# Nada de palavras, brasões ou desenhos sorteados no peito.
	out["tt"] = 0
	out["chest_hair"] = minf(0.32, float(out.get("chest_hair", 0.1)))
	out["er"] = 0
	out.merge(study, true)
	# Um ajuste de roupa não troca o rosto. Em edições antigas, comparar
	# com o original. Nas novas, também vale selecionar o valor de fábrica.
	if f.look.has("ed"):
		var selected: Array = f.look0.get("portrait_keys", [])
		for control: String in out.keys():
			if control in selected or f.look.get(control) != f.look0.get(control):
				if f.look.has(control):
					out[control] = f.look[control]
				else:
					out.erase(control)
	return out


## O nome no jeito dos endereços do site do UFC: "Jiří Procházka" → "jiri-prochazka".
static func slug(first: String, last: String) -> String:
	var s := (first + " " + last).to_lower().strip_edges()
	var out := ""
	for ch in s:
		var c: String = ACCENTS.get(ch, ch)
		if c == " " or c == "-":
			if not out.ends_with("-") and out != "":
				out += "-"
		elif (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
	return out.trim_suffix("-")


static func path_for(first: String, last: String) -> String:
	return DIR.path_join(slug(first, last) + ".png")


static func path_of(f: Fighter) -> String:
	return path_for(f.first, f.last) if f != null else ""


## Tem foto guardada (só os lutadores do Mundo real).
static func has_photo(f: Fighter, w: GameWorld = null) -> bool:
	return eligible(f, w) and _available(path_of(f))


static func _available(path: String) -> bool:
	if not _has.has(path):
		if _has.size() > 4000:
			_has.clear()
		_has[path] = FileAccess.file_exists(path)
	return bool(_has[path])


## A imagem é compartilhada no aparelho. A escolha de exibi-la é da carreira.
static func show_photo(f: Fighter, w: GameWorld = null) -> bool:
	return has_photo(f, w) and int(f.look.get("drawn_portrait", 0)) == 0


static func count() -> int:
	var d := DirAccess.open(DIR)
	if d == null:
		return 0
	var n := 0
	for fn in d.get_files():
		if fn.ends_with(".png"):
			n += 1
	return n


static func remove_all() -> void:
	var d := DirAccess.open(DIR)
	if d != null:
		for fn in d.get_files():
			if fn.ends_with(".png") or fn.ends_with(".png.credit"):
				d.remove(fn)
	_changed("")


static func remove(f: Fighter) -> void:
	if f != null and FileAccess.file_exists(path_of(f)):
		DirAccess.remove_absolute(path_of(f))
		if FileAccess.file_exists(path_of(f) + ".credit"):
			DirAccess.remove_absolute(path_of(f) + ".credit")
		_changed(path_of(f))


# --- Imagem ------------------------------------------------------------------------------------

## A imagem de um arquivo baixado ou escolhido (JPG, PNG ou WebP, pelo começo do arquivo).
static func image_from_buffer(buf: PackedByteArray) -> Image:
	if buf.size() < 12:
		return null
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if buf[0] == 0xFF and buf[1] == 0xD8:
		err = img.load_jpg_from_buffer(buf)
	elif buf[0] == 0x89 and buf[1] == 0x50:
		err = img.load_png_from_buffer(buf)
	elif buf[0] == 0x52 and buf[1] == 0x49 and buf[8] == 0x57:
		err = img.load_webp_from_buffer(buf)
	return img if err == OK and not img.is_empty() else null


## O maior trecho contínuo evita confundir luva levantada, franja
## solta ou ruído nas bordas com a posição horizontal da cabeça.
static func _span(img: Image, used: Rect2i, row: int) -> Vector2i:
	var step := maxi(1, used.size.x / 384)
	var best := Vector2i.ZERO
	var start := -1
	for x in range(used.position.x, used.end.x, step):
		if img.get_pixel(x, row).a >= 0.52:
			if start < 0:
				start = x
			var width := x - start + step
			if width > best.y:
				best = Vector2i((start + x) / 2, width)
		else:
			start = -1
	return best


## Busca a passagem do pescoço para os ombros. A transição pode vir
## antes da metade da foto quando a ficha traz também o tronco. A mesma
## regra serve para as poses de corpo inteiro e para os recortes da galeria.
static func framing(img: Image) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var side := mini(w, h)
	var center := w / 2
	var y := 0 if h <= w else mini(int(h * 0.04), h - side)
	if img.detect_alpha() == Image.ALPHA_NONE:
		return Rect2i(center - side / 2, y, side, side)
	var used := img.get_used_rect()
	var tall := used.size.y
	if used.size.x < 16 or tall < 32:
		return Rect2i(center - side / 2, y, side, side)
	var centers: Array[int] = []
	var widths: Array[int] = []
	# A escala vem da silhueta, inclusive se o enquadramento for largo.
	var ref := mini(tall, used.size.x * 3)
	for pct: int in [6, 8, 10, 12, 14]:
		var span := _span(img, used, used.position.y + ref * pct / 100)
		if span.y >= used.size.x / 12:
			centers.append(span.x)
			widths.append(span.y)
	var full := float(tall) / used.size.x > 1.6
	var target := roundi(tall * 0.28) if full else tall
	if centers.size() >= 3:
		centers.sort()
		widths.sort()
		center = centers[centers.size() / 2]
		var head := widths[widths.size() / 2]
		var run := 0
		var stride := maxi(1, tall / 100)
		for row in range(ref * 12 / 100, tall * 60 / 100, stride):
			var upper := _span(img, used, used.position.y + row)
			if upper.y >= 1.55 * head and absi(upper.x - center) < head:
				run += 1
				if run == 3:
					var neck := row - 2 * stride
					# Restringir o zoom para não cortar a cabeça quando o cabelo
					# forma um pequeno trecho isolado no alto da foto.
					if neck >= head * 0.78 and neck <= head * 2.5:
						target = maxi(roundi(neck * 1.71), roundi(head * 1.94))
					break
			else:
				run = 0
	else:
		center = used.get_center().x
	side = clampi(target, mini(side, 16), side)
	y = clampi(used.position.y - int(side * 0.065), 0, h - side)
	return Rect2i(clampi(center - side / 2, 0, w - side), y, side, side)


static func crop(src: Image, frame: Rect2i = Rect2i()) -> Image:
	if frame.size.x <= 0 or frame.size.x != frame.size.y or not Rect2i(Vector2i.ZERO, src.get_size()).encloses(frame):
		frame = framing(src)
	var out := src.get_region(frame)
	if out.get_format() != Image.FORMAT_RGBA8:
		out.convert(Image.FORMAT_RGBA8)
	var alpha := out.detect_alpha() != Image.ALPHA_NONE
	if alpha:
		out.fix_alpha_edges()
	out.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
	if not alpha:
		_soft_edges(out)
	return out


## Foto com fundo: o pé e os lados somem aos poucos, para assentar no cartaz e no quadro do
## retrato como as fotos recortadas.
static func _soft_edges(img: Image) -> void:
	var s := img.get_width()
	for y in s:
		var fy := clampf((1.0 - float(y) / s) / 0.22, 0.0, 1.0)
		for x in s:
			var e := minf(float(x), float(s - 1 - x)) / s
			var a := fy * clampf(e / 0.05, 0.0, 1.0)
			if a < 1.0:
				var c := img.get_pixel(x, y)
				c.a *= a * a * (3.0 - 2.0 * a)
				img.set_pixel(x, y, c)


## Guarda a foto (já recortada) de um lutador. "" se deu certo, senão o motivo.
static func save_for(first: String, last: String, img: Image, frame: Rect2i = Rect2i(), source: Dictionary = {}) -> String:
	if img == null or img.is_empty():
		return "Imagem inválida."
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := path_for(first, last)
	var tmp := path + ".part"
	if crop(img, frame).save_png(tmp) != OK or DirAccess.rename_absolute(tmp, path) != OK:
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(tmp)
		return "Não foi possível guardar a foto."
	var credit := path + ".credit"
	if FileAccess.file_exists(credit):
		DirAccess.remove_absolute(credit)
	if not source.is_empty():
		var f := FileAccess.open(credit, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"credit":source.credit, "page":source.page, "source":source.source}))
			f.close()
	_changed(path)
	return ""


static func credit_for(first: String, last: String) -> Dictionary:
	var file := path_for(first, last) + ".credit"
	if not FileAccess.file_exists(file):
		return {}
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if info is Dictionary and info.get("credit") is String and info.get("page") is String and info.get("source") is String:
		return info
	return {}


## Foto escolhida na galeria para um lutador.
static func gallery_image(src: String) -> Image:
	var fa := FileAccess.open(src, FileAccess.READ)
	if fa == null:
		return null
	var img := image_from_buffer(fa.get_buffer(fa.get_length()))
	if img != null:
		var longest := maxi(img.get_width(), img.get_height())
		if longest > 2048:
			var scale_k := 2048.0 / longest
			img.resize(maxi(1, roundi(img.get_width() * scale_k)), maxi(1, roundi(img.get_height() * scale_k)), Image.INTERPOLATE_BILINEAR)
	return img


## A foto no tamanho pedido, com a cor já multiplicada pela opacidade (como os retratos do
## Portraits), ou null. Roda na thread dos retratos.
static func image_at(path: String, px: int) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	img.premultiply_alpha()
	return img


# --- Onde está a foto ----------------------------------------------------------------------------

## Busca por nome e sobrenome, nunca pelo nome de um adversário citado
## na página. Só aceita a ficha se o título também identificar o atleta.
static func page_matches(html: String, key: String) -> bool:
	if HOMONYMS.has(key) and not html.contains(String(HOMONYMS[key])):
		return false
	var h := html.find("hero-profile__name")
	if h < 0:
		return false
	var i := html.find(">", h)
	var j := html.find("<", i + 1)
	if i < 0 or j <= i or j - i > 128:
		return false
	var label := html.substr(i + 1, j - i - 1).strip_edges().xml_unescape()
	var title := slug(label.replace("’", "'").replace("&#039;", "'"), "")
	return title == key or title == HEADINGS.get(key, key)


static func is_site_photo(url: String) -> bool:
	if not url.begins_with("https://"):
		return false
	if url.begins_with(PFL_HEADSHOTS):
		var file := url.trim_prefix(PFL_HEADSHOTS)
		return file.ends_with(".png") and file.get_file() == file and not ".." in file and file.trim_suffix(".png").replace("-", "").is_valid_hex_number()
	var host := url.get_slice("/", 2).to_lower()
	if host not in ["www.ufc.com", "ufc.com", "www.ufc.com.br", "dmxg5wxfqgb4u.cloudfront.net"]:
		return false
	for word: String in ["logo", "comingsoon", "no_image", "no-profile-image", "placeholder", "default-avatar", "/photo_galleries/"]:
		if url.to_lower().contains(word):
			return false
	return true


## A ficha atual do UFC fornece o retrato de rosto em og:image. No
## histórico da mesma página há também fotos dos adversários.
static func _portrait_url(html: String) -> String:
	var m := html.find('property="og:image"')
	if m < 0:
		return ""
	var c := html.find('content="', m)
	if c < 0 or c > m + 200 or html.find(">", m) < c:
		return ""
	var end := html.find('"', c + 9)
	if end <= c + 9:
		return ""
	var url := html.substr(c + 9, end - c - 9).xml_unescape()
	return url if is_site_photo(url) else ""


## Se o retrato mudou de endereço, usar o novo. Se o próprio endereço
## da ficha já falhou, tentar o corpo inteiro, que permite recorte local.
static func parse_ufc(html: String, failed_url: String = "") -> String:
	var portrait := _portrait_url(html)
	if portrait != "" and (failed_url == "" or portrait.get_slice("/images/", 1) != failed_url.get_slice("/images/", 1)):
		return portrait
	var i := html.find("styles/athlete_bio_full_body/")
	if i < 0:
		var h := html.find("hero-profile__image")
		if h >= 0:
			var s2 := html.find("src=\"", h)
			if s2 >= 0 and s2 - h < 800:
				i = s2 + 5
	if i >= 0:
		var url := ""
		# srcset traz vários endereços separados por espaço: fica o da foto.
		for tok in _quoted_at(html, i).split(" ", false):
			if tok.contains("/") and (url == "" or tok.contains("athlete_bio_full_body") and not url.contains("athlete_bio_full_body")):
				url = tok.trim_suffix(",")
		if url.begins_with("/"):
			url = "https://www.ufc.com" + url
		if url.begins_with("http"):
			return url
	return ""


## O texto entre aspas que contém a posição `i`.
static func _quoted_at(html: String, i: int) -> String:
	var a := maxi(html.rfind("\"", i), html.rfind("'", i))
	var b := html.find("\"", i)
	var b2 := html.find("'", i)
	if b < 0 or (b2 >= 0 and b2 < b):
		b = b2
	if a < 0 or b < 0 or b - a > 1200:
		return ""
	return html.substr(a + 1, b - a - 1).replace("&amp;", "&").strip_edges()


## Para as lendas sem foto no catálogo do UFC, consultar o verbete exato.
## Para nomes importados ou se o site mudou, buscar com a modalidade.
static func wiki_url(first: String, last: String) -> String:
	var api := "https://en.wikipedia.org/w/api.php?action=query&format=json&redirects=1&prop=pageimages&piprop=thumbnail&pithumbsize=640&pilicense=free"
	var key := slug(first, last)
	var title := (first + " " + last).strip_edges()
	if not profile(key).is_empty() and official_url(key).is_empty():
		if key == "maurice-smith":
			title += " (fighter)"
		return api + "&titles=" + title.uri_encode()
	return api + "&generator=search&gsrlimit=1&gsrsearch=" + (title + " mixed martial artist").uri_encode()


static func parse_wiki(body: String, key: String = "") -> String:
	var d: Variant = JSON.parse_string(body)
	if not d is Dictionary or not d.get("query") is Dictionary:
		return ""
	var pages: Variant = d.query.get("pages", {})
	if not pages is Dictionary:
		return ""
	for k: Variant in pages:
		if not pages[k] is Dictionary:
			continue
		var p: Dictionary = pages[k]
		var title := slug(String(p.get("title", "")).get_slice(" (", 0), "")
		if key != "" and title != key:
			continue
		var t: Variant = p.get("thumbnail")
		if not t is Dictionary:
			continue
		var url := String(t.get("source", ""))
		if not url.begins_with("https://upload.wikimedia.org/") and not url.begins_with("https://thumb.wikimedia.org/"):
			continue
		# Evitar miniaturas de eventos, duplas ou logotipos.
		var file := slug(url.get_slice("?", 0).get_file().uri_decode().replace("_", " "), "")
		if key == "" or (not file.contains("-vs-") and file.replace("-", "").contains(key.replace("-", ""))):
			return url
	return ""


## Quem o Mundo real pode mostrar com foto: o elenco e as lendas da história real. [[nome, sobrenome, slug do UFC]]
static func wanted() -> Array:
	var out: Array = []
	var seen := {}
	var cats: Dictionary = RealWorld.doc().get("categorias", {})
	# Baixar primeiro os campeões de todas as categorias, depois os
	# primeiros colocados de cada uma. Uma fila longa pode ser interrompida.
	var depth := 0
	for group: Array in cats.values():
		depth = maxi(depth, group.size())
	for index in depth:
		for div: String in cats:
			if index >= cats[div].size() or not cats[div][index] is Dictionary:
				continue
			var e: Dictionary = cats[div][index]
			var n := String(e.get("nome", ""))
			var s := String(e.get("sobrenome", ""))
			var k := slug(n, s)
			if k != "" and not seen.has(k):
				seen[k] = true
				out.append([n, s, String(e.get("ufc", k))])
	var hist := DataDB._load("res://data/world/historia_real.json")
	for key: String in (hist.get("lendas", {}) as Dictionary):
		var d: Dictionary = hist["lendas"][key]
		var k2 := slug(String(d["n"]), String(d["s"]))
		if not seen.has(k2):
			seen[k2] = true
			out.append([String(d["n"]), String(d["s"]), k2])
	return out
