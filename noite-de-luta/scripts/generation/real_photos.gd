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
	"ľ": "l", "ý": "y", "ğ": "g"}

## Sobe a cada foto nova ou apagada (o retrato guardado na memória troca).
static var rev := 0
static var _has := {}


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
static func has_photo(f: Fighter) -> bool:
	if f == null or not RealWorld.is_real_fighter(f):
		return false
	var p := path_of(f)
	var k := "%d:%s" % [rev, p]
	if not _has.has(k):
		if _has.size() > 4000:
			_has.clear()
		_has[k] = FileAccess.file_exists(p)
	return bool(_has[k])


## A imagem é compartilhada no aparelho. A escolha de exibi-la é da carreira.
static func show_photo(f: Fighter) -> bool:
	return has_photo(f) and int(f.look.get("drawn_portrait", 0)) == 0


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
			d.remove(fn)
	rev += 1


static func remove(f: Fighter) -> void:
	if f != null and FileAccess.file_exists(path_of(f)):
		DirAccess.remove_absolute(path_of(f))
	rev += 1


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


## Recorte de retrato: rosto e ombros num quadrado. Foto recortada (PNG transparente, como as de
## corpo inteiro do site do UFC): acha a cabeça pelo alto da figura. Foto comum: quadrado do
## alto, no meio.
static func crop(src: Image) -> Image:
	var img := src.duplicate() as Image
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var r := Rect2i()
	if img.detect_alpha() != Image.ALPHA_NONE:
		var used := img.get_used_rect()
		if used.size.x > 8 and used.size.y > 8:
			var top := used.position.y
			var tall := used.size.y
			# Corpo inteiro (bem mais alto que largo): cabeça e ombros no terço de cima.
			var full := float(tall) / float(used.size.x) > 1.6
			var side := int(tall * 0.36) if full else mini(used.size.x, tall)
			side = clampi(side, 16, mini(w, h))
			# O meio da cabeça: o centro dos pixels opacos numa faixa logo abaixo do topo.
			var band_y := top + int(tall * (0.05 if full else 0.15))
			var sx := 0.0
			var n := 0
			for x in range(used.position.x, used.position.x + used.size.x):
				if img.get_pixel(x, mini(band_y, h - 1)).a > 0.5:
					sx += x
					n += 1
			var cx := int(sx / n) if n > 0 else used.position.x + used.size.x / 2
			var y0 := maxi(0, top - int(side * 0.06))
			r = Rect2i(clampi(cx - side / 2, 0, maxi(0, w - side)), clampi(y0, 0, maxi(0, h - side)), side, side)
	if r.size.x <= 0:
		var side2 := mini(w, h)
		# Foto em pé: o rosto fica no alto (um pouco abaixo da borda).
		var y := 0 if h <= w else mini(int(h * 0.04), h - side2)
		r = Rect2i((w - side2) / 2, y, side2, side2)
	var out := img.get_region(r)
	out.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
	if img.detect_alpha() == Image.ALPHA_NONE:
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
static func save_for(first: String, last: String, img: Image) -> String:
	if img == null or img.is_empty():
		return "Imagem inválida."
	DirAccess.make_dir_recursive_absolute(DIR)
	var err := crop(img).save_png(path_for(first, last))
	rev += 1
	return "" if err == OK else "Não foi possível guardar a foto."


## Foto escolhida na galeria para um lutador.
static func import_file(f: Fighter, src: String) -> String:
	var fa := FileAccess.open(src, FileAccess.READ)
	if fa == null:
		return "Não foi possível abrir o arquivo."
	var img := image_from_buffer(fa.get_buffer(fa.get_length()))
	if img == null:
		return "O arquivo não é uma foto (JPG, PNG ou WebP)."
	return save_for(f.first, f.last, img)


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

## A foto do atleta na página dele no site do UFC: a de corpo inteiro do topo (PNG recortado);
## senão a imagem do topo da página; senão a de compartilhamento. "" se não achar.
static func parse_ufc(html: String) -> String:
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
	var m := html.find("property=\"og:image\"")
	if m >= 0:
		var c := html.find("content=\"", m)
		if c >= 0 and c - m < 200:
			var e := html.find("\"", c + 9)
			var u := html.substr(c + 9, e - c - 9).replace("&amp;", "&")
			if u.begins_with("http") and not u.to_lower().contains("logo"):
				return u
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


## A busca da Wikipédia (só imagens de licença livre): o endereço da miniatura do primeiro achado.
static func wiki_url(first: String, last: String) -> String:
	var q := ("%s %s mixed martial artist" % [first, last]).uri_encode()
	return "https://en.wikipedia.org/w/api.php?action=query&format=json&redirects=1&prop=pageimages&piprop=thumbnail" \
		+ "&pithumbsize=640&pilicense=free&generator=search&gsrlimit=1&gsrsearch=" + q


static func parse_wiki(body: String) -> String:
	var d: Variant = JSON.parse_string(body)
	if not d is Dictionary:
		return ""
	var pages: Variant = (d.get("query", {}) as Dictionary).get("pages", {})
	if not pages is Dictionary:
		return ""
	for k: Variant in pages:
		var p: Dictionary = pages[k]
		var t: Variant = p.get("thumbnail")
		if t is Dictionary and String(t.get("source", "")).begins_with("http"):
			return String(t["source"])
	return ""


## Quem o Mundo real pode mostrar com foto: o elenco e as lendas da história real. [[nome, sobrenome, slug do UFC]]
static func wanted() -> Array:
	var out: Array = []
	var seen := {}
	var cats: Dictionary = RealWorld.doc().get("categorias", {})
	for div: String in cats:
		for e: Variant in cats[div]:
			if e is Dictionary:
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
