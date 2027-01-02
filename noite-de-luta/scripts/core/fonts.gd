class_name Fonts
extends RefCounted
## Uma família só na interface: a Archivo, com a largura como recurso. Pesada e estreita nos nomes e
## nos títulos, normal na leitura. É o princípio do cartaz de luta impresso em tipos de madeira:
## nome comprido aperta, nome curto alarga, e os dois enchem a linha (`poster` e PosterLabel).
## A marca usa a Saira; a transmissão da luta usa a Barlow direto dos arquivos; o jornal do jogo tem a letra dele (`news`).

const ARCHIVO := "res://assets/fonts/Archivo-Jogo.ttf"
const CYRILLIC := "res://assets/fonts/NotoSans-Cyrillic.ttf"
const CHINESE := "res://assets/fonts/NotoSansSC-Jogo.ttf"
const SAIRA := "res://assets/fonts/Saira-Variable.ttf"
## O texto corrido do jornal (Combate).
const NEWS := ["res://assets/fonts/Jornal-Regular.ttf", "res://assets/fonts/Jornal-Bold.ttf"]
## A largura da Archivo, em % (62 é a extra condensada, 125 a expandida).
const NARROW := 62.0
const WIDE := 125.0
## De quanto em quanto `poster` anda na largura: cada degrau é uma letra a mais na memória.
const STEP := 3.0

static var _cuts := {}


## A Archivo num peso (100 a 900) e numa largura (62 a 125). A mesma combinação devolve a mesma fonte:
## quem precisar mudar algo nela usa `ui`, que devolve uma nova.
static func cut(weight: float, width: float, tracking: int = 0) -> FontVariation:
	var key := "%d|%d|%d" % [roundi(weight), roundi(width), tracking]
	if not _cuts.has(key):
		_cuts[key] = _make(weight, width, tracking)
	return _cuts[key]


static func _make(weight: float, width: float, tracking: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(ARCHIVO)
	f.variation_opentype = {"weight": clampf(weight, 100.0, 900.0), "width": clampf(width, NARROW, WIDE)}
	f.spacing_glyph = tracking
	# Estreita, a Archivo cola as palavras: o espaço ganha um respiro.
	f.spacing_space = 5 if width < 66.0 else (3 if width < 80.0 else 1)
	# Número de placar: todos com a mesma largura, para a coluna não dançar.
	f.opentype_features = {"tnum": 1}
	return add_fallbacks(f, weight, width)


## Títulos, botões e números: condensada. `weight` segue a escala antiga (500 a 760).
static func condensed(weight: int = 600, tracking: int = 0) -> FontVariation:
	return cut(clampf(weight + 190.0, 620.0, 900.0), 70.0, tracking)


## Nome de atleta, modo de jogo e manchete: a mais pesada e estreita.
static func display() -> FontVariation:
	return cut(900.0, NARROW)


## A letra de leitura no peso e na largura pedidos (escala das telas: 430 é o texto, 620 o destaque,
## 860 o rótulo pesado; 100 é a largura normal e 74 a condensada).
static func ui(weight: float, width: float, spacing: int = 0) -> FontVariation:
	return _make(_weight(weight), width * 0.94, spacing)


## Na mesma numeração a Archivo desenha mais escura que as letras anteriores acima de 600.
static func _weight(w: float) -> float:
	return w + 20.0 if w <= 620.0 else 640.0 + (w - 620.0) * 0.62


## A largura que faz `text` ocupar `room` no tamanho `px`: nome comprido aperta, curto alarga até
## `most`. Se nem a mais estreita couber, quem chama diminui o tamanho (ver PosterLabel).
static func poster(text: String, px: int, room: float, most: float = WIDE) -> FontVariation:
	var low := 0
	var high := int((most - NARROW) / STEP)
	while low < high:
		var mid := (low + high + 1) >> 1
		if cut(900.0, NARROW + mid * STEP).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room:
			low = mid
		else:
			high = mid - 1
	return cut(900.0, NARROW + low * STEP)


## A letra com serifa do Combate: só no texto impresso do jornal, nunca em menu.
static func news(bold := false) -> FontVariation:
	var key := "jornal|%s" % bold
	if not _cuts.has(key):
		var f := FontVariation.new()
		f.base_font = load(NEWS[int(bold)])
		_cuts[key] = add_fallbacks(f, 700.0 if bold else 450.0, 100.0)
	return _cuts[key]


## A Saira da marca, com peso e largura (o "CAGEPULSE", as siglas e os letreiros das ligas).
static func saira(weight: float, width: float, spacing: int = 0) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(SAIRA)
	f.variation_opentype = {"weight": weight, "width": width}
	f.spacing_glyph = spacing
	f.spacing_top = -2
	f.spacing_bottom = -3
	return add_fallbacks(f, weight, width)


## Liga as reservas de idioma numa letra (`weight` 100 a 900, `width` em %).
static func add_fallbacks(fv: FontVariation, weight: float, width: float) -> FontVariation:
	var list: Array[Font] = []
	if ResourceLoader.exists(CYRILLIC):
		var cyr := FontVariation.new()
		cyr.base_font = load(CYRILLIC)
		cyr.variation_opentype = {"weight": weight, "width": clampf(width, 62.5, 100.0)}
		list.append(cyr)
	if ResourceLoader.exists(CHINESE):
		var zh := FontVariation.new()
		zh.base_font = load(CHINESE)
		# O chinês desenha maior e mais escuro que a Archivo no mesmo tamanho.
		zh.variation_opentype = {"weight": clampf(weight - 80.0, 300.0, 800.0)}
		list.append(zh)
	fv.fallbacks = list
	return fv
