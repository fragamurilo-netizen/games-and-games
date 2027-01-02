extends RefCounted
## Patrocinadores costurados no calção. As marcas são inventadas; a da academia e a do contrato do atleta são
## as mesmas que pagam no caixa, então o que foi assinado aparece na luta.
## A prancha tem uma marca por linha, só a máscara: a cor da linha vem do pano.
const HOUSE := ["VÉRTICE", "IMPACTO", "GARRA", "MURALHA", "NORTE", "COMETA"]
const WIDE := 512
const TALL := 80
## Lugares, na mesma ordem dos bits de `brand_slots` no material do pano.
const SIDE := 1
const THIGH := 2
const HIP := 4
const SEAT := 8
const WAIST := 16
## Combinações reais de calção: do estreante com uma marca na coxa ao campeão com a perna inteira vendida.
const SMALL := [THIGH, HIP, SEAT]
const GROWN := [SIDE, SIDE | SEAT, THIGH | SEAT, THIGH | HIP, SIDE | WAIST]
const FAMOUS := [SIDE | SEAT | WAIST, THIGH | HIP | SEAT | WAIST, SIDE | HIP | SEAT, SIDE | THIGH | SEAT | WAIST]
const FACES := ["res://assets/fonts/Anton-Regular.ttf", "res://assets/fonts/BarlowCondensed-ExtraBold.ttf", "res://assets/fonts/Barlow-Bold.ttf"]

static var _words := {}
static var _sheets := {}
static var _lock := Mutex.new()


## O que este atleta leva no calção: {"names": [3 marcas], "slots": bits}. Vazio para quem ainda não vende espaço.
static func of(w: GameWorld, f: Fighter) -> Dictionary:
	# O uniforme oficial do UFC não leva patrocinador do atleta.
	if not preload("res://scripts/generation/ufc_fightwear.gd").profile(w, f).is_empty():
		return {}
	var pick := absi(hash([f.id, f.root_name()[0], f.root_name()[1], "patrocinio"]))
	var names: Array = []
	# O atleta do jogador veste o que ele vendeu, no lugar em que vendeu (athlete_brands.gd), e mais nada.
	if w != null and w.role == "atleta" and int(w.athlete.get("id", -1)) == f.id:
		var sold: Dictionary = preload("res://scripts/systems/athlete_brands.gd").marks(w)
		if not sold.is_empty() or not w.athlete.has("sponsor"):
			return sold if not Promotions.on_roster(w, f) else {}
	if w != null:
		var own := _signed(w, f)
		if own != "":
			names.append(own)
	if names.is_empty() and (not f.is_pro() or f.popularity < 6.0):
		return {}
	for i in HOUSE.size():
		var word: String = HOUSE[(pick + i * 5) % HOUSE.size()]
		if names.size() < 3 and not word in names:
			names.append(word)
	var sets: Array = FAMOUS if f.popularity >= 48.0 else (GROWN if f.popularity >= 20.0 else SMALL)
	var slots: int = sets[(pick >> 5) % sets.size()]
	return {"names": names, "slots": slots}


## A marca que está pagando agora, ou "".
static func _signed(w: GameWorld, f: Fighter) -> String:
	if w.role == "atleta" and int(w.athlete.get("id", -1)) == f.id:
		var deal: Dictionary = w.athlete.get("sponsor", {})
		if deal.has("brand"):
			return _mark(String(deal.brand))
	if w.is_president() or not w.is_user_fighter(f):
		return ""
	var house := Business.sponsor(w)
	if house.has("name") and int(house.get("until", 0)) >= w.week:
		return _mark(String(house.name))
	return ""


## No pano vai o nome curto da marca: "Trovão Fight Wear" assina só como TROVÃO.
static func _mark(brand: String) -> String:
	for word: String in Business.BRAND_WORDS:
		if brand.begins_with(word):
			return word.to_upper()
	return brand.get_slice(" ", 0).to_upper()


## {"map": textura, "size": largura/altura de cada linha}
static func sheet(names: Array) -> Dictionary:
	var key := "|".join(names)
	_lock.lock()
	var saved: Dictionary = _sheets.get(key, {})
	_lock.unlock()
	if not saved.is_empty():
		return saved
	var img := Image.create(WIDE, TALL * 3, false, Image.FORMAT_L8)
	var size := Vector3.ZERO
	for i in mini(3, names.size()):
		if String(names[i]) == "":
			continue
		var word := _word(String(names[i]))
		if word == null:
			continue
		img.blit_rect(word, Rect2i(Vector2i.ZERO, word.get_size()), Vector2i(0, i * TALL))
		size[i] = float(word.get_width()) / TALL
	img.generate_mipmaps()
	var made := {"map": ImageTexture.create_from_image(img), "size": size}
	_lock.lock()
	if _sheets.size() > 24:
		_sheets.clear()
	_sheets[key] = made
	_lock.unlock()
	return made


## O logotipo: símbolo e palavra, em branco sobre preto, com a altura de uma linha da prancha.
static func _word(text: String) -> Image:
	_lock.lock()
	var saved: Image = _words.get(text)
	_lock.unlock()
	if saved != null:
		return saved
	var seed_v := absi(hash([text, "marca"]))
	var font: Font = load(FACES[seed_v % FACES.size()])
	var letters := _letters(text, font, 84)
	if letters == null:
		return null
	var used := letters.get_used_rect()
	letters = letters.get_region(used)
	var tall := TALL - 12
	var wide := mini(roundi(used.size.x * float(tall) / used.size.y), WIDE - TALL - 6)
	letters.resize(wide, tall, Image.INTERPOLATE_LANCZOS)
	var icon := _icon(seed_v)
	var out := Image.create(wide + TALL + 6, TALL, false, Image.FORMAT_L8)
	out.blit_rect(icon, Rect2i(0, 0, TALL, TALL), Vector2i.ZERO)
	# A palavra inclina um pouco, como nos logotipos de material esportivo.
	var lean := 0.16 if (seed_v >> 4) % 3 != 0 else 0.0
	for y in tall:
		var shift := roundi(lean * (tall * 0.5 - y))
		out.blit_rect(letters, Rect2i(0, y, wide, 1), Vector2i(TALL + 2 + shift, y + 6))
	_lock.lock()
	_words[text] = out
	_lock.unlock()
	return out


## Uma palavra recortada rente às letras, para quem monta a própria etiqueta.
static func letters(text: String, face: String, size: int) -> Image:
	var img := _letters(text, load(face), size)
	return img.get_region(img.get_used_rect())


## Letras de verdade, desenhadas pela mesma biblioteca de texto do jogo, sem passar pela placa de vídeo.
static func _letters(text: String, font: Font, size: int) -> Image:
	var ts := TextServerManager.get_primary_interface()
	var line := TextLine.new()
	line.add_string(text, font, size)
	var glyphs := ts.shaped_text_get_glyphs(line.get_rid())
	var width := ceili(line.get_size().x) + 24
	var height := ceili(line.get_size().y) + 24
	var out := Image.create(width, height, false, Image.FORMAT_L8)
	var pen := 10.0
	var base := 12.0 + line.get_line_ascent()
	for g: Dictionary in glyphs:
		var rid: RID = g.get("font_rid", RID())
		var index := int(g.get("index", 0))
		if rid.is_valid() and index != 0:
			var at := Vector2i(int(g.font_size), 0)
			ts.font_render_glyph(rid, at, index)
			var page := ts.font_get_glyph_texture_idx(rid, at, index)
			if page >= 0:
				var source := ts.font_get_texture_image(rid, at, page)
				var box := Rect2i(ts.font_get_glyph_uv_rect(rid, at, index))
				var offset := ts.font_get_glyph_offset(rid, at, index) + Vector2(g.get("offset", Vector2.ZERO))
				var from := Vector2i(roundi(pen + offset.x), roundi(base + offset.y))
				for y in box.size.y:
					for x in box.size.x:
						var px := source.get_pixel(box.position.x + x, box.position.y + y)
						var k := px.a
						var to := from + Vector2i(x, y)
						if k > 0.0 and to.x >= 0 and to.y >= 0 and to.x < width and to.y < height and k > out.get_pixelv(to).r:
							out.set_pixelv(to, Color(k, k, k))
		pen += float(g.get("advance", 0.0)) * maxi(1, int(g.get("repeat", 1)))
	return out


## Símbolo simples e forte: legível a cinco metros, que é a distância da câmera da luta.
static func _icon(seed_v: int) -> Image:
	var shapes: Array = []
	match (seed_v >> 7) % 6:
		0: # pico
			shapes = [PackedVector2Array([Vector2(.5, .06), Vector2(.96, .92), Vector2(.70, .92), Vector2(.5, .52), Vector2(.30, .92), Vector2(.04, .92)])]
		1: # três garras
			for i in 3:
				var x := .10 + .27 * i
				shapes.append(PackedVector2Array([Vector2(x + .22, .05), Vector2(x + .30, .10), Vector2(x + .13, .95), Vector2(x, .72)]))
		2: # raio
			shapes = [PackedVector2Array([Vector2(.62, .03), Vector2(.12, .58), Vector2(.44, .58), Vector2(.34, .97), Vector2(.88, .40), Vector2(.55, .40)])]
		3: # duas setas para cima
			for i in 2:
				var y := .08 + .40 * i
				shapes.append(PackedVector2Array([Vector2(.5, y), Vector2(.95, y + .32), Vector2(.95, y + .50), Vector2(.5, y + .20), Vector2(.05, y + .50), Vector2(.05, y + .32)]))
		4: # losango vazado
			shapes = [PackedVector2Array([Vector2(.5, .03), Vector2(.97, .5), Vector2(.5, .97), Vector2(.5, .74), Vector2(.74, .5), Vector2(.5, .26)]),
				PackedVector2Array([Vector2(.5, .03), Vector2(.03, .5), Vector2(.5, .97), Vector2(.5, .74), Vector2(.26, .5), Vector2(.5, .26)])]
		_: # barras em degrau
			for i in 3:
				var x := .06 + .32 * i
				shapes.append(PackedVector2Array([Vector2(x, .66 - .27 * i), Vector2(x + .24, .52 - .27 * i + .02), Vector2(x + .24, .94), Vector2(x, .94)]))
	var out := Image.create(TALL, TALL, false, Image.FORMAT_L8)
	for y in TALL:
		for x in TALL:
			var k := 0.0
			for sub in 4:
				var p := Vector2(x + .25 + .5 * (sub & 1), y + .25 + .5 * (sub >> 1)) / TALL
				for poly: PackedVector2Array in shapes:
					if Geometry2D.is_point_in_polygon(p, poly):
						k += .25
						break
			if k > 0.0:
				out.set_pixel(x, y, Color(k, k, k))
	return out
