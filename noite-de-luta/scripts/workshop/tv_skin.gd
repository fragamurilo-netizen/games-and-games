class_name TvSkin
extends RefCounted
## A cara de uma transmissão, já resolvida: cores, letras, corte das placas, modelo e lugar de cada coisa. Os
## valores de partida são os da transmissão do jogo. Ela é desenhada por EssentialTV; um pacote da Oficina é desenhado
## por TvBoards, sempre com as peças daqui: placa com a luz vindo de cima, sombra, letra que acende e luz que corre.

const Ink := preload("res://scripts/ui/fight2d/tv_ink.gd")
## As letras de um pacote: título, apoio, número e o título maior da tela.
enum { HEAVY, MID, NUM, BIG }

const NIGHT := Color(0.022, 0.025, 0.031)
const PLATE := Color(0.052, 0.057, 0.068)
const SNOW := Color(0.965, 0.97, 0.98)
const GOLD := Color("#E7BE62")
const LATE := Color("#FF6A5C")
const DARK := Color(0.045, 0.049, 0.058)
## Cada letra: [nome, título, texto, número]; cada uma é [arquivo, peso, largura, altura da maiúscula].
const FACES := {
	"jogo": ["Estreita", ["BarlowCondensed-Bold", 0, 0, 0.7], ["BarlowCondensed-SemiBold", 0, 0, 0.7], ["BarlowSemiCondensed-Bold", 0, 0, 0.7]],
	"forte": ["Estreita forte", ["BarlowCondensed-ExtraBold", 0, 0, 0.7], ["BarlowCondensed-Bold", 0, 0, 0.7], ["BarlowCondensed-ExtraBold", 0, 0, 0.7]],
	"aberta": ["Aberta", ["Barlow-Bold", 0, 0, 0.7], ["Barlow-SemiBold", 0, 0, 0.7], ["Barlow-Bold", 0, 0, 0.7]],
	"cartaz": ["Cartaz", ["Anton-Regular", 0, 0, 0.86], ["BarlowCondensed-SemiBold", 0, 0, 0.7], ["Anton-Regular", 0, 0, 0.86]],
	"larga": ["Larga", ["Archivo-Jogo", 900, 125, 0.688], ["Archivo-Jogo", 620, 112, 0.688], ["Archivo-Jogo", 800, 112, 0.688]],
	"tecnica": ["Técnica", ["Saira-Variable", 820, 108, 0.688], ["Saira-Variable", 600, 100, 0.688], ["Saira-Variable", 760, 108, 0.688]],
	"fina": ["Fina", ["Oswald-Variable", 420, 0, 0.81], ["Oswald-Variable", 300, 0, 0.81], ["Oswald-Variable", 420, 0, 0.81]],
	"manchete": ["Manchete", ["Oswald-Variable", 700, 0, 0.81], ["Oswald-Variable", 400, 0, 0.81], ["Oswald-Variable", 700, 0, 0.81]],
}

static var _fonts := {}
static var _base: TvSkin
## A transmissão da luta aberta: quem desenha o palco põe aqui antes de cada quadro.
static var on_air: TvSkin

## Há um pacote valendo? Sem ele nada abaixo muda.
var own := false
## A ficha inteira (DesignSpec.full): as escolhas que só um desenho lê saem daqui.
var d := {}

var night := NIGHT
var plate := PLATE
var snow := SNOW
var gold := GOLD
var late := LATE
## A cor da casa do pacote; sem ela vale a da competição.
var has_house := false
var house := SNOW
var _corners: Array = [null, null]

## Como a luz bate nas placas: "luz", "chapado" ou "brilho".
var finish := "luz"
## Enquanto um grafismo abre: só se pinta dentro de `gate` (sem área, tudo), e a letra acende até `lit`.
var gate := Rect2()
var lit := 1.0

var board := "barra"
var high_up := false
var side := "meio"
var size := 1.0
var cut := "reto"
var glass := 0.88

var title := "jogo"
var digits := "jogo"
var capital := true
var space := 0.0
var slant := 0.0


## Daqui em diante só se pinta dentro de `r`. Uma janela ainda fechada não pinta nada.
func window(r: Rect2) -> void:
	gate = Rect2(r.position, r.size.max(Vector2(0.01, 0.01)))


static func now() -> TvSkin:
	return on_air if on_air != null else base()


## A transmissão do jogo.
static func base() -> TvSkin:
	if _base == null:
		_base = TvSkin.new()
	return _base


## O pacote completo do jogo (Opções, Gráficos da TV) vale quando não há um da Oficina no ar: quem escolheu um vê o dele.
static func complete() -> bool:
	return AppSettings.tv_full and not now().own


## `raw`: só o que o pacote muda.
static func of(raw: Dictionary) -> TvSkin:
	if raw.is_empty():
		return base()
	var s := TvSkin.new()
	s.own = true
	s.d = DesignSpec.full(TvPackage.fields(), raw)
	for it: Array in [["fundo", &"night"], ["placa", &"plate"], ["texto", &"snow"], ["destaque", &"gold"], ["alerta", &"late"]]:
		if raw.has(it[0]):
			s.set(it[1], Color(String(raw[it[0]])))
	if s.d.assina == "propria":
		s.has_house = true
		s.house = Color(String(s.d.casa))
	s._corners = [Color(String(raw.vermelho)) if raw.has("vermelho") else null, Color(String(raw.azul)) if raw.has("azul") else null]
	s.board = s.d.placar
	s.high_up = s.d.altura == "alto"
	s.side = s.d.lado
	s.size = s.d.tamanho
	s.cut = s.d.corte
	s.glass = s.d.vidro
	s.finish = s.d.acabamento
	s.title = s.d.letra
	s.digits = s.d.letra if s.d.numero == "igual" else s.d.numero
	s.capital = s.d.caixa == "alta"
	s.space = s.d.espaco
	s.slant = s.d.inclina
	return s


## O valor de uma escolha do pacote; sem pacote, `none`.
func pick(k: String, none: Variant) -> Variant:
	return d.get(k, none)


# --- Cores -------------------------------------------------------------------------------------

func corner(i: int) -> Color:
	if _corners[clampi(i, 0, 1)] != null:
		return _corners[clampi(i, 0, 1)]
	return UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE


## A letra que se lê em cima de `back`: a do pacote quando há contraste, senão a clara ou a escura.
func ink(back: Color) -> Color:
	if not own or absf(_light(snow) - _light(back)) > 0.44:
		return snow
	return DARK if _light(back) > 0.52 else SNOW


## Texto de apoio: `usual` nas placas escuras, um tom abaixo da letra nas claras.
func faint(back: Color, usual: Color) -> Color:
	if not own or _light(back) < 0.30 and _light(snow) > 0.6:
		return usual
	return ink(back).lerp(back, 0.28)


## `tone` se lê em cima de `back`?
func clear(tone: Color, back: Color) -> bool:
	return absf(_light(tone) - _light(back)) > 0.22


## O chão do relógio nos dez segundos finais.
func hot() -> Color:
	return Color("#B4231B") if late == LATE else late.darkened(0.25)


static func _light(c: Color) -> float:
	return sqrt(clampf(c.r * c.r * 0.299 + c.g * c.g * 0.587 + c.b * c.b * 0.114, 0.0, 1.0))


# --- Letras ------------------------------------------------------------------------------------

func _spec(role: int) -> Array:
	return FACES[digits if role == NUM else title][1 if role == BIG else 1 + role]


## O tamanho de verdade da letra: as maiúsculas de todas as famílias têm a mesma altura no quadro.
func _true(role: int, px: int) -> int:
	return maxi(1, roundi(px * 0.7 / float(_spec(role)[3]))) if own else px


func _gap(px: int) -> int:
	return roundi(px * space)


func font(role: int, px: int = 24) -> Font:
	if not own:
		return [UfcTv.heavy(), UfcTv.mid(), UfcTv.num(), Ink.BOLD][role]
	var it := _spec(role)
	var apart := _gap(px) if role != NUM else 0
	var lean := slant if role != MID else slant * 0.6
	var key := "%s|%s|%s|%d|%.3f" % [it[0], it[1], it[2], apart, lean]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/%s.ttf" % it[0])
		f.fallbacks = [UfcTv.heavy()]
		var axes := {}
		if int(it[1]) > 0:
			axes["weight"] = it[1]
		if int(it[2]) > 0:
			axes["width"] = it[2]
		if not axes.is_empty():
			f.variation_opentype = axes
		f.spacing_glyph = apart
		if lean != 0.0:
			f.variation_transform = Transform2D(Vector2(1, lean), Vector2(0, 1), Vector2.ZERO)
		_fonts[key] = f
	return _fonts[key]


## `gap`: espaço a mais entre as letras, como nas linhas pequenas da transmissão.
func wide(role: int, words: String, px: int, gap := 0.0) -> float:
	var w := font(role, px).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _true(role, px)).x + gap * maxi(0, words.length() - 1)
	return w - _gap(px) if own and role != NUM and words != "" else w


## O maior tamanho até `px` que cabe em `room`.
func fit(role: int, words: String, px: int, room: float, gap := 0.0) -> int:
	if not own:
		return Ink.fit(font(role), words, px, room, gap)
	var w := wide(role, words, px, gap)
	return px if w <= room or w <= 0.0 else maxi(7, int(floor(float(px) * room / w)))


## `at`: começo da linha de base. A letra acende conforme `k` anda de 0 a 1.
func write(ci: Object, role: int, at: Vector2, words: String, px: int, tone: Color, k := 1.0, gap := 0.0, from_right := false) -> void:
	k = minf(k, lit)
	if k <= 0.0 or words.is_empty() or tone.a <= 0.0:
		return
	if not ci is CanvasItem or k >= 1.0 and gap == 0.0:
		ci.draw_string(font(role, px), at.round(), words, HORIZONTAL_ALIGNMENT_LEFT, -1, _true(role, px), tone)
	else:
		Ink.write(ci, font(role, px), at, words, _true(role, px), tone, k, gap, from_right)


func outline(ci: Object, role: int, at: Vector2, words: String, px: int, thick: int, tone: Color) -> void:
	tone.a *= smoothstep(0.2, 0.9, lit)
	if tone.a > 0.0:
		ci.draw_string_outline(font(role, px), at.round(), words, HORIZONTAL_ALIGNMENT_LEFT, -1, _true(role, px), thick, tone)


func centre(ci: Object, role: int, box: Rect2, words: String, px: int, tone: Color, k := 1.0, gap := 0.0) -> void:
	write(ci, role, Vector2(box.get_center().x - wide(role, words, px, gap) * 0.5, box.get_center().y + px * 0.35), words, px, tone, k, gap)


## Caixa alta ou como se escreve.
func say(words: String) -> String:
	return words.to_upper() if capital else words


# --- Placas ------------------------------------------------------------------------------------

## O contorno de uma placa com o corte do pacote. `ends`: quais pontas levam o corte (1 esquerda, 2 direita).
func shape(r: Rect2, u: float, ends: int = 3) -> PackedVector2Array:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var out := PackedVector2Array()
	match cut:
		"inclinado":
			# A inclinação é uma só na fila inteira: placas vizinhas encostam sem fresta.
			var s := minf(r.size.y, 40.0 * u) * 0.24
			return PackedVector2Array([Vector2(x0 + s, y0), Vector2(x1 + s, y0), Vector2(x1, y1), Vector2(x0, y1)])
		"chanfro":
			var c := minf(r.size.y * 0.34, 15.0 * u)
			if ends & 1:
				out.append_array([Vector2(x0, y0 + c), Vector2(x0 + c, y0)])
			else:
				out.append(Vector2(x0, y0))
			out.append(Vector2(x1, y0))
			if ends & 2:
				out.append_array([Vector2(x1, y1 - c), Vector2(x1 - c, y1)])
			else:
				out.append(Vector2(x1, y1))
			out.append(Vector2(x0, y1))
			return out
		"redondo":
			var c := minf(minf(r.size.y * 0.5, 17.0 * u), r.size.x * 0.5)
			for it: Array in [[1, x0 + c, y0 + c, PI, Vector2(x0, y0)], [2, x1 - c, y0 + c, PI * 1.5, Vector2(x1, y0)], [2, x1 - c, y1 - c, 0.0, Vector2(x1, y1)], [1, x0 + c, y1 - c, PI * 0.5, Vector2(x0, y1)]]:
				if ends & int(it[0]):
					for n in 7:
						out.append(Vector2(it[1], it[2]) + Vector2.from_angle(float(it[3]) + PI * 0.5 * n / 6.0) * c)
				else:
					out.append(it[4])
			return out
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


## Quanto o meio de uma placa de altura `high` anda para o lado com o corte inclinado: a letra vai junto.
func lean(high: float, u: float) -> float:
	return minf(high, 40.0 * u) * 0.12 if cut == "inclinado" else 0.0


## A bandeira no formato das placas. `plain`: um retângulo simples, para a que vai no meio de uma linha.
func flag(ci: Object, nation: String, r: Rect2, u: float, a: float, ends: int = 3, plain := false) -> void:
	if a <= 0.01 or r.size.x < 1.0:
		return
	if not ci is CanvasItem:
		# Na miniatura basta uma bandeira qualquer.
		var tones := [Color("#1d8a4a"), Color("#f2cf3b"), Color("#2b4fa2")] if nation == "BRA" else [Color("#b3263a"), Color("#f2f2ee"), Color("#2b3f7a")]
		for i in 3:
			ci.draw_rect(Rect2(r.position + Vector2(r.size.x * i / 3.0, 0), Vector2(r.size.x / 3.0 + 0.3, r.size.y)), Color(tones[i], a))
		return
	if plain or cut == "reto":
		Ink.flag(ci, nation, r, a)
		return
	var cell := Ink.flag_cell(nation)
	if not cell.has_area():
		return
	var want := r.size.x / r.size.y
	if want < cell.size.x / cell.size.y:
		cell = cell.grow_individual(-(cell.size.x - cell.size.y * want) * 0.5, 0, -(cell.size.x - cell.size.y * want) * 0.5, 0)
	else:
		cell = cell.grow_individual(0, -(cell.size.y - cell.size.x / want) * 0.5, 0, -(cell.size.y - cell.size.x / want) * 0.5)
	var full: Vector2 = Ink.Flags.FLAGS.get_size()
	var pts := shape(r, u, ends)
	var uvs := PackedVector2Array()
	var inks := PackedColorArray()
	for p in pts:
		var t := (p - r.position) / r.size
		if cut == "inclinado":
			t.x = (p.x - minf(r.size.y, 40.0 * u) * 0.24 * (r.end.y - p.y) / r.size.y - r.position.x) / r.size.x
		uvs.append((cell.position + cell.size * t) / full)
		var tone := lerpf(1.0, 0.70, clampf(t.y, 0.0, 1.0))
		inks.append(Color(tone, tone, tone, a))
	ci.draw_polygon(pts, inks, uvs, Ink.Flags.FLAGS)


## Os pedaços de `part` que ficam dentro da placa `whole` (e da janela, enquanto o grafismo abre).
func _pieces(whole: Rect2, part: Rect2, u: float, ends: int) -> Array:
	if gate.has_area():
		part = part.intersection(gate)
	if part.size.x < 0.3 or part.size.y < 0.3:
		return []
	var strip := PackedVector2Array([part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y)])
	if cut == "reto":
		return [strip]
	if cut == "inclinado":
		# Cada pedaço inclina junto com a placa.
		var s := minf(whole.size.y, 40.0 * u) * 0.24
		for i in 4:
			strip[i].x += s * (whole.end.y - strip[i].y) / whole.size.y
		return [strip]
	return Geometry2D.intersect_polygons(shape(whole, u, ends), strip).filter(func(pts: PackedVector2Array) -> bool: return _area(pts) > 0.4)


static func _area(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for i in pts.size():
		sum += pts[i].cross(pts[(i + 1) % pts.size()])
	return absf(sum) * 0.5


## De `a` até `b`, de cima para baixo ou (`across`) da esquerda para a direita, no pedaço `part` da placa `whole`.
func blend(ci: Object, whole: Rect2, part: Rect2, u: float, a: Color, b: Color, across := false, ends: int = 3) -> void:
	var soft := cut != "reto"
	for pts: PackedVector2Array in _pieces(whole, part, u, ends):
		var inks := PackedColorArray()
		for p in pts:
			inks.append(a.lerp(b, clampf((p.x - part.position.x) / part.size.x if across else (p.y - part.position.y) / part.size.y, 0.0, 1.0)))
		ci.draw_polygon(pts, inks)
		if soft:
			pts.append(pts[0])
			inks.append(inks[0])
			for i in inks.size():
				inks[i].a *= 0.5
			ci.draw_polyline_colors(pts, inks, 1.0, true)


## Sombra curta em volta da placa: solta o grafismo da imagem.
func drop(ci: Object, r: Rect2, u: float, k: float) -> void:
	if gate.has_area():
		r = r.intersection(gate)
	if r.size.x < 4.0 or k <= 0.01 or not ci is CanvasItem:
		return
	if _shadow == null:
		_shadow = StyleBoxFlat.new()
		_shadow.draw_center = false
	_shadow.set_corner_radius_all(0 if cut in ["reto", "inclinado"] else roundi(minf(r.size.y * 0.4, 15.0 * u)))
	_shadow.skew = Vector2(minf(r.size.y, 40.0 * u) * 0.24 / r.size.y if cut == "inclinado" else 0.0, 0.0)
	_shadow.shadow_color = Color(0, 0, 0, 0.34 * k)
	_shadow.shadow_size = maxi(2, roundi(10.0 * u))
	ci.draw_style_box(_shadow, Rect2(r.position + Vector2(minf(r.size.y, 40.0 * u) * 0.12 if cut == "inclinado" else 0.0, 0.0), r.size))


static var _shadow: StyleBoxFlat


## A placa inteira, com a luz do pacote.
func pane(ci: Object, r: Rect2, u: float, tone: Color, ends: int = 3) -> void:
	slice(ci, r, r, u, tone, ends)


## Um pedaço (`part`) da placa `whole`: o nome, a faixa do corner, o fôlego, o fio de cima. Segue o corte da placa.
func slice(ci: Object, whole: Rect2, part: Rect2, u: float, tone: Color, ends: int = 3) -> void:
	if tone.a <= 0.0 or part.size.x < 0.3 or part.size.y < 0.3:
		return
	# Numa placa clara a sombra é leve: branco não vira cinza.
	var deep := lerpf(0.32, 0.07, smoothstep(0.35, 0.9, _light(tone)))
	# O brilho é de placa estreita: num painel alto o risco do meio cortaria os números.
	match finish if part.size.y < 84.0 * u else ("luz" if finish == "brilho" else finish):
		"chapado":
			blend(ci, whole, part, u, tone, tone, false, ends)
		"brilho":
			var half := Vector2(part.size.x, part.size.y * 0.5)
			blend(ci, whole, Rect2(part.position, half), u, Color(tone.lerp(Color.WHITE, 0.30), tone.a), Color(tone.lerp(Color.WHITE, 0.09), tone.a), false, ends)
			blend(ci, whole, Rect2(part.position + Vector2(0, half.y), half), u, Color(tone.darkened(deep * 0.5), tone.a), Color(tone.darkened(deep * 0.1), tone.a), false, ends)
		_:
			blend(ci, whole, part, u, Color(tone.lerp(Color.WHITE, 0.06), tone.a), Color(tone.darkened(deep), tone.a), false, ends)


## A cor do corner que some para dentro da placa.
func tint(ci: Object, whole: Rect2, part: Rect2, u: float, tone: Color, from_right: bool, ends: int = 3) -> void:
	if _light(plate) > 0.6:
		tone.a *= 0.55
	var none := Color(tone, 0.0)
	blend(ci, whole, part, u, none if from_right else tone, tone if from_right else none, true, ends)


## A luz que atravessa a placa uma vez, quando ela acaba de abrir.
func gleam(ci: Object, whole: Rect2, u: float, k: float, power := 0.16, ends: int = 3) -> void:
	if k <= 0.0 or k >= 1.0 or whole.size.x < 2.0 or AppSettings.reduce_motion or finish == "chapado":
		return
	var band := maxf(whole.size.y * 1.5, whole.size.x * 0.16)
	var mid := lerpf(whole.position.x - band, whole.end.x + band, k)
	for side: float in [-1.0, 1.0]:
		var far := mid + band * side
		var x0 := clampf(minf(mid, far), whole.position.x, whole.end.x)
		var x1 := clampf(maxf(mid, far), whole.position.x, whole.end.x)
		if x1 - x0 >= 0.5:
			blend(ci, whole, Rect2(x0, whole.position.y, x1 - x0, whole.size.y), u, Color(1, 1, 1, power * (1.0 - absf(x0 - mid) / band)),
				Color(1, 1, 1, power * (1.0 - absf(x1 - mid) / band)), true, ends)
