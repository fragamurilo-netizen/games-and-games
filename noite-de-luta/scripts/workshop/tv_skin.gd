class_name TvSkin
extends RefCounted
## A cara de uma transmissão, já resolvida: cores, letras, corte das placas, modelo e lugar de cada coisa. Os
## valores de partida são os da transmissão do jogo, e com eles o desenho sai igual ao de sempre. Quem desenha
## é EssentialTV (e TvBoards, para os modelos que não são o do jogo).

enum { HEAVY, MID, NUM }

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


static func now() -> TvSkin:
	return on_air if on_air != null else base()


## A transmissão do jogo.
static func base() -> TvSkin:
	if _base == null:
		_base = TvSkin.new()
	return _base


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
	if not own or absf(_light(snow) - _light(back)) > 0.30:
		return snow
	return DARK if _light(back) > 0.45 else SNOW


## Texto de apoio: `usual` nas placas escuras, um tom abaixo da letra nas claras.
func faint(back: Color, usual: Color) -> Color:
	if not own or _light(back) < 0.30 and _light(snow) > 0.6:
		return usual
	return ink(back).lerp(back, 0.28)


static func _light(c: Color) -> float:
	return sqrt(clampf(c.r * c.r * 0.299 + c.g * c.g * 0.587 + c.b * c.b * 0.114, 0.0, 1.0))


# --- Letras ------------------------------------------------------------------------------------

func _spec(role: int) -> Array:
	return FACES[digits if role == NUM else title][1 + role]


## O tamanho de verdade da letra: as maiúsculas de todas as famílias têm a mesma altura no quadro.
func _true(role: int, px: int) -> int:
	return maxi(1, roundi(px * 0.7 / float(_spec(role)[3]))) if own else px


func _gap(px: int) -> int:
	return roundi(px * space)


func font(role: int, px: int = 24) -> Font:
	if not own:
		return [UfcTv.heavy(), UfcTv.mid(), UfcTv.num()][role]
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


func wide(role: int, words: String, px: int) -> float:
	var w := font(role, px).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _true(role, px)).x
	return w - _gap(px) if own and role != NUM and words != "" else w


## O maior tamanho até `px` que cabe em `room`.
func fit(role: int, words: String, px: int, room: float) -> int:
	var w := wide(role, words, px)
	return px if w <= room or w <= 0.0 else maxi(7, int(floor(float(px) * room / w)))


## `at`: começo da linha de base.
func write(ci: Object, role: int, at: Vector2, words: String, px: int, tone: Color) -> void:
	ci.draw_string(font(role, px), at.round(), words, HORIZONTAL_ALIGNMENT_LEFT, -1, _true(role, px), tone)


func outline(ci: Object, role: int, at: Vector2, words: String, px: int, thick: int, tone: Color) -> void:
	ci.draw_string_outline(font(role, px), at.round(), words, HORIZONTAL_ALIGNMENT_LEFT, -1, _true(role, px), thick, tone)


func centre(ci: Object, role: int, box: Rect2, words: String, px: int, tone: Color) -> void:
	write(ci, role, Vector2(box.get_center().x - wide(role, words, px) * 0.5, box.get_center().y + px * 0.35), words, px, tone)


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


func pane(ci: Object, r: Rect2, u: float, tone: Color, ends: int = 3) -> void:
	if tone.a <= 0.0 or r.size.x < 0.5 or r.size.y < 0.5:
		return
	if cut == "reto":
		ci.draw_rect(r, tone)
	else:
		fill(ci, shape(r, u, ends), tone)


## Um pedaço (`part`) da placa `whole`: a faixa do corner, o fôlego, o fio de cima. Segue o corte da placa.
func slice(ci: Object, whole: Rect2, part: Rect2, u: float, tone: Color, ends: int = 3) -> void:
	if tone.a <= 0.0 or part.size.x < 0.3 or part.size.y < 0.3:
		return
	if cut == "reto":
		ci.draw_rect(part, tone)
		return
	var strip := PackedVector2Array([part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y)])
	if cut == "inclinado" and part.size.y >= whole.size.y - 0.5:
		# Faixa de cima a baixo: inclina junto.
		fill(ci, shape(part, u), tone)
		return
	if cut == "inclinado":
		var s := minf(whole.size.y, 40.0 * u) * 0.24
		for i in 4:
			strip[i].x += s * (whole.end.y - strip[i].y) / whole.size.y
		fill(ci, strip, tone)
		return
	for poly in Geometry2D.intersect_polygons(shape(whole, u, ends), strip):
		fill(ci, poly, tone)


static func fill(ci: Object, pts: PackedVector2Array, tone: Color) -> void:
	if pts.size() < 3 or tone.a <= 0.0:
		return
	ci.draw_colored_polygon(pts, tone)
	var edge := pts.duplicate()
	edge.append(pts[0])
	ci.draw_polyline(edge, Color(tone, tone.a * 0.55), 1.0, true)
