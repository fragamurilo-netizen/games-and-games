extends RefCounted
## A tinta da transmissão (4.63): chapa, sombra, letra que se revela, bandeira e a luz que corre. Todo grafismo de TV é montado
## só com estas peças, por isso o placar, o nome, os números e a papeleta parecem da mesma emissora.
## Nada aqui guarda estado nem gasta sorteio: cada peça recebe o instante e desenha aquele instante.
const Flags := preload("res://scripts/ui/components/nation_flag.gd")
const BOLD := preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")

static var _drop: StyleBoxFlat
static var _veils: Array[GradientTexture2D] = []


# --- Tempo ------------------------------------------------------------------------------------

## Quanto um grafismo já abriu (x) e quanto já fechou (y), de 0 a 1. Sai sempre mais depressa do que entra.
static func span(t: float, from: float, to: float, open_s: float = 0.62, close_s: float = 0.26) -> Vector2:
	if t <= from or t >= to:
		return Vector2(0.0, 1.0)
	if AppSettings.reduce_motion:
		return Vector2(1.0, 0.0)
	return Vector2(clampf((t - from) / open_s, 0.0, 1.0), clampf((t - to + close_s) / close_s, 0.0, 1.0))


## Um trecho da abertura, já freado: `part(k, 0.2, 0.7)` só anda entre 20% e 70% dela.
static func part(k: float, from: float, to: float) -> float:
	return 1.0 - pow(1.0 - clampf((k - from) / (to - from), 0.0, 1.0), 3.4)


# --- Chapa ------------------------------------------------------------------------------------

## Sombra curta e macia: solta o grafismo da imagem sem precisar de contorno.
static func drop(ci: CanvasItem, r: Rect2, u: float, k: float) -> void:
	if r.size.x < 4.0 or k <= 0.01:
		return
	if _drop == null:
		_drop = StyleBoxFlat.new()
		_drop.bg_color = Color.TRANSPARENT
	_drop.shadow_color = Color(0, 0, 0, 0.34 * k)
	_drop.shadow_size = maxi(2, roundi(11.0 * u))
	_drop.shadow_offset = Vector2(0, 2.5 * u)
	ci.draw_style_box(_drop, r)


## Chapa com a luz vindo de cima: degradê vertical e um fio claro na borda.
static func plate(ci: CanvasItem, r: Rect2, ink: Color, edge: float = 0.10) -> void:
	if r.size.x < 0.5 or r.size.y < 0.5:
		return
	var top := Color(ink.lerp(Color(1, 1, 1, ink.a), 0.055), ink.a)
	var low := Color(ink.darkened(0.34), ink.a)
	four(ci, r, top, top, low, low)
	if edge > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, maxf(1.0, r.size.y * 0.022))), Color(1, 1, 1, edge * ink.a))


## Bloco na cor do canto, mais fundo embaixo.
static func block(ci: CanvasItem, r: Rect2, ink: Color) -> void:
	if r.size.x < 0.5:
		return
	var top := Color(ink.lightened(0.07), ink.a)
	var low := Color(ink.darkened(0.30), ink.a)
	four(ci, r, top, top, low, low)


## Quatro cantos, quatro cores: cima esquerda, cima direita, baixo direita, baixo esquerda.
static func four(ci: CanvasItem, r: Rect2, a: Color, b: Color, c: Color, d: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, b, c, d]))


## Cor que some para dentro da chapa, a partir da borda do lado dela.
static func tint(ci: CanvasItem, r: Rect2, ink: Color, from_right: bool) -> void:
	var none := Color(ink, 0.0)
	if from_right:
		four(ci, r, none, ink, ink, none)
	else:
		four(ci, r, ink, none, none, ink)


## A luz que atravessa a chapa uma vez, quando ela acaba de abrir. `k` de 0 a 1.
static func gleam(ci: CanvasItem, r: Rect2, k: float, power: float = 0.20) -> void:
	if k <= 0.0 or k >= 1.0 or r.size.x < 2.0 or AppSettings.reduce_motion:
		return
	var band := maxf(r.size.y * 1.5, r.size.x * 0.16)
	var mid := lerpf(r.position.x - band, r.end.x + band, k)
	for s: float in [-1.0, 1.0]:
		var far := mid + band * s
		var x0 := clampf(minf(mid, far), r.position.x, r.end.x)
		var x1 := clampf(maxf(mid, far), r.position.x, r.end.x)
		if x1 - x0 < 0.5:
			continue
		var a0 := Color(1, 1, 1, power * (1.0 - absf(x0 - mid) / band))
		var a1 := Color(1, 1, 1, power * (1.0 - absf(x1 - mid) / band))
		four(ci, Rect2(x0, r.position.y, x1 - x0, r.size.y), a0, a1, a1, a0)


## Escurecido que nasce num canto de baixo e morre antes do meio do quadro: dá leitura à letra sem caixa.
static func veil(ci: CanvasItem, r: Rect2, right: bool, a: float) -> void:
	if a <= 0.01:
		return
	if _veils.is_empty():
		for side in 2:
			var ramp := Gradient.new()
			ramp.offsets = PackedFloat32Array([0.0, 0.28, 0.55, 0.8, 1.0])
			ramp.colors = PackedColorArray([Color(0, 0, 0, 1.0), Color(0, 0, 0, 0.86), Color(0, 0, 0, 0.50), Color(0, 0, 0, 0.14), Color(0, 0, 0, 0.0)])
			var tex := GradientTexture2D.new()
			tex.gradient = ramp
			tex.width = 128
			tex.height = 128
			tex.fill = GradientTexture2D.FILL_RADIAL
			tex.fill_from = Vector2(float(side), 1.0)
			tex.fill_to = Vector2(1.0 - float(side), 1.0)
			_veils.append(tex)
	ci.draw_texture_rect(_veils[1 if right else 0], r, false, Color(1, 1, 1, a))


# --- Letra ------------------------------------------------------------------------------------

static func wide(font: Font, words: String, px: int, gap: float = 0.0) -> float:
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + gap * maxi(0, words.length() - 1)


## Letra que aparece conforme a borda da chapa passa por ela. `k` de 0 a 1 percorre a palavra; em 1 é a letra comum.
## `gap` abre as letras, para as linhas pequenas. Devolve a largura.
static func write(ci: CanvasItem, font: Font, at: Vector2, words: String, px: int, ink: Color, k: float = 1.0, gap: float = 0.0, from_right: bool = false) -> float:
	var all := wide(font, words, px, gap)
	if words.is_empty() or k <= 0.0 or ink.a <= 0.0:
		return all
	at = at.round()
	if k >= 1.0 and gap == 0.0:
		ci.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		return all
	var line := TextLine.new()
	line.add_string(words, font, px)
	var server := TextServerManager.get_primary_interface()
	var soft := maxf(all * 0.34, px * 1.4)
	var lead := lerpf(0.0, all + soft, k)
	var x := 0.0
	for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
		var step := float(glyph.advance) + gap
		var seen := x + step * 0.5
		var show := clampf((lead - (all - seen if from_right else seen)) / soft, 0.0, 1.0)
		var face: RID = glyph.font_rid
		if show > 0.0 and face.is_valid():
			# A letra sobe um fio enquanto acende.
			var rise := (1.0 - show) * (1.0 - show) * px * 0.30
			server.font_draw_glyph(face, ci.get_canvas_item(), int(glyph.font_size), at + Vector2(x, rise) + (glyph.offset as Vector2), int(glyph.index), Color(ink, ink.a * show))
		x += step
	return all


## Centralizada na caixa, com a altura da maiúscula no meio dela.
static func center(ci: CanvasItem, font: Font, box: Rect2, words: String, px: int, ink: Color, k: float = 1.0, gap: float = 0.0) -> void:
	write(ci, font, Vector2(box.get_center().x - wide(font, words, px, gap) * 0.5, box.get_center().y + px * 0.35), words, px, ink, k, gap)


static func fit(font: Font, words: String, px: int, room: float, gap: float = 0.0) -> int:
	while px > 8 and wide(font, words, px, gap) > room:
		px -= 1
	return px


## Etiqueta cheia, com a letra escura em cima: posição no ranking, campeão, replay. `k` abre a partir da esquerda.
static func chip(ci: CanvasItem, at: Vector2, words: String, px: int, back: Color, ink: Color, k: float = 1.0, right: bool = false) -> float:
	var gap := px * 0.045
	var all := wide(BOLD, words, px, gap) + px * 0.72
	var high := px * 1.24
	var body := Rect2(at - Vector2(all if right else 0.0, 0.0), Vector2(all, high))
	var open := part(k, 0.0, 0.8)
	var r := body
	r.size.x *= open
	if right:
		r.position.x = body.end.x - r.size.x
	block(ci, r, back)
	center(ci, BOLD, body, words, px, ink, clampf((k - 0.25) / 0.75, 0.0, 1.0), gap)
	return all


# --- Bandeira ---------------------------------------------------------------------------------

static func has_flag(nation: String) -> bool:
	return Flags._codes.find(nation) >= 0


## O pedaço da prancha com a bandeira deste país. Vazio quando ela não existe.
static func flag_cell(nation: String) -> Rect2:
	var index := Flags._codes.find(nation)
	return Rect2(104 * (index % 16) + 4, 72 * (index >> 4) + 4, 96, 64).grow(-1.0) if index >= 0 else Rect2()


## A bandeira da prancha do jogo com a mesma luz das chapas. País sem desenho não ganha bandeira inventada.
static func flag(ci: CanvasItem, nation: String, r: Rect2, a: float) -> void:
	var full := flag_cell(nation)
	if full.size.x <= 0.0 or a <= 0.01 or r.size.x < 1.0:
		return
	# A prancha é 3:2. Caixa mais estreita mostra o miolo, sem espremer.
	var want := r.size.x / r.size.y
	var have := full.size.x / full.size.y
	if want < have:
		full = full.grow_individual(-(full.size.x - full.size.y * want) * 0.5, 0, -(full.size.x - full.size.y * want) * 0.5, 0)
	elif want > have:
		full = full.grow_individual(0, -(full.size.y - full.size.x / want) * 0.5, 0, -(full.size.y - full.size.x / want) * 0.5)
	ci.draw_texture_rect_region(Flags.FLAGS, r, full, Color(0.94, 0.94, 0.95, a))
	var bright := Color(1, 1, 1, 0.13 * a)
	var deep := Color(0, 0, 0, 0.30 * a)
	four(ci, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.45)), bright, bright, Color(1, 1, 1, 0), Color(1, 1, 1, 0))
	four(ci, Rect2(r.position + Vector2(0, r.size.y * 0.45), Vector2(r.size.x, r.size.y * 0.55)), Color(0, 0, 0, 0), Color(0, 0, 0, 0), deep, deep)


## A marca no tamanho exato em que vai à tela. A arte tem centenas de pontos de largura: encolhida na hora, a borda serrilha.
static func small(tex: Texture2D, to: Vector2) -> Texture2D:
	var size := Vector2i(to.round())
	if tex == null or size.x < 2 or size.y < 2 or tex.get_width() < size.x * 1.5:
		return tex
	var key := "%d|%d|%d" % [tex.get_rid().get_id(), size.x, size.y]
	if not _small.has(key):
		if _small.size() > 24:
			_small.clear()
		var img := tex.get_image()
		if img == null:
			return tex
		if img.is_compressed() and img.decompress() != OK:
			return tex
		img.convert(Image.FORMAT_RGBA8)
		img.fix_alpha_edges()
		img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		_small[key] = ImageTexture.create_from_image(img)
	return _small[key]


static var _small := {}
