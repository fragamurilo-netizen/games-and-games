class_name Brand
extends RefCounted
## Marca do Podium: cores, símbolo, nome e ícones. Os desenhos vêm de data/marca.json (tools/content/gerar_marca.py)
## em vetor e são gerados no tamanho em que aparecem, então ficam nítidos em qualquer resolução.
##
## A ideia da marca: três raias de atletismo que formam o P e terminam em degraus. Elas voltam na interface inteira:
## no canto redondo das placas, na abertura, nas passagens de tela e no carregamento.

const INK := Color("#101418")       # fundo e placas
const INK2 := Color("#212930")      # placa em destaque
const CHALK := Color("#F1F4F5")     # placa de quem está escolhido, com letra em INK
const DIM := Color("#A9B3BB")
const GOLD := Color("#F2B93B")
const SILVER := Color("#DDE3E8")
const BRONZE := Color("#D08A54")
const RED := Color("#E8492E")
const GREEN := Color("#2FC08B")
const LANES := [GOLD, SILVER, BRONZE]

## Cada grupo de esportes tem a cor do lugar onde é disputado. Ela tinge a luz do estúdio e os detalhes do menu.
const PLACES := {
	"pista": [Color("#E0522F"), ["Atletismo", "Levantamento de peso", "Pentatlo moderno"]],
	"agua": [Color("#2394D6"), ["Natação", "Saltos ornamentais", "Vela", "Canoagem slalom", "Remo", "Canoagem velocidade", "Maratona aquática", "Triatlo", "Polo aquático", "Surfe", "Nado artístico"]],
	"campo": [Color("#3FA65A"), ["Hipismo", "Golfe", "Futebol", "Hóquei sobre grama", "Lacrosse", "Rugby 7", "Flag football", "Mountain bike", "Críquete", "Beisebol", "Softbol", "Tiro com arco"]],
	"quadra": [Color("#E39A34"), ["Basquete", "Basquete 3x3", "Vôlei", "Vôlei de praia", "Handebol", "Tênis", "Tênis de mesa", "Badminton", "Squash"]],
	"combate": [Color("#CF3F5C"), ["Boxe", "Taekwondo", "Esgrima", "Judô", "Luta livre", "Luta greco-romana"]],
	"ginasio": [Color("#8C6BE0"), ["Ginástica artística", "Ginástica de trampolim", "Ginástica rítmica"]],
	"inverno": [Color("#71BCE2"), ["Esqui alpino", "Snowboard"]],
	"rua": [Color("#23B3A6"), ["Skate", "Ciclismo BMX", "Escalada esportiva", "Ciclismo de estrada", "Ciclismo de pista", "Tiro esportivo"]],
}

static var _art := {}
static var _tex := {}
static var _place := {}
static var px := 1.0                # pontos da tela por ponto da interface


static func place(sport: String) -> Color:
	if _place.is_empty():
		for k: String in PLACES:
			for s: String in PLACES[k][1]:
				_place[s] = PLACES[k][0]
	return _place.get(sport, GOLD)


static func art(n: String) -> Array:
	if _art.is_empty():
		_art = DB.read("marca")
	return _art.get(n, _art.get("i:estrela", ["", 24, 24]))


## Largura do desenho para a altura h.
static func width(n: String, h: float) -> float:
	var a := art(n)
	return h * float(a[1]) / float(a[2])


## Desenho n com h pontos de altura. Os tamanhos andam em degraus, para uma animação não gerar uma imagem por quadro.
static func tex(n: String, h: float) -> Texture2D:
	var want := maxf(8.0, h * px)
	var stepped := int(ceilf(pow(1.19, ceilf(log(want) / log(1.19)))))
	var k := "%s@%d" % [n, stepped]
	if not _tex.has(k):
		var a := art(n)
		var img := Image.new()
		if img.load_svg_from_string(str(a[0]), float(stepped) / float(a[2])) != OK:
			return null
		img.generate_mipmaps()
		_tex[k] = ImageTexture.create_from_image(img)
	return _tex[k]


## Meio da raia k do símbolo, em pontos (símbolo de 126 por 150), do pé até o fim.
static func lane(k: int) -> PackedVector2Array:
	var x := 7.0 + k * 18.0
	var r := 50.0 - k * 18.0
	var xr := 69.0
	var out := PackedVector2Array([Vector2(x, [150.0, 132.0, 114.0][k]), Vector2(x, x)])
	for i in 25:
		var a := -PI / 2 + PI * i / 24.0
		out.append(Vector2(xr + cos(a) * r, x + r + sin(a) * r))
	out.append(Vector2(x if k == 2 else 54.0, x + 2.0 * r))
	return out


## Pedaço de uma linha entre as frações a e b do comprimento.
static func cut(pts: PackedVector2Array, a: float, b: float) -> PackedVector2Array:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var out := PackedVector2Array()
	var d := 0.0
	var from := clampf(a, 0, 1) * total
	var to := clampf(b, 0, 1) * total
	if to - from < 0.01:
		return out
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		if d + l >= from and d <= to and l > 0.0:
			if out.is_empty():
				out.append(pts[i].lerp(pts[i + 1], clampf((from - d) / l, 0, 1)))
			out.append(pts[i].lerp(pts[i + 1], clampf((to - d) / l, 0, 1)))
		d += l
	return out
