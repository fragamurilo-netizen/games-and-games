class_name Fonts
extends RefCounted
## Anton nas manchetes, Oswald nos títulos e placares, Barlow na leitura.
## A marca usa Saira. As famílias compartilham as reservas de idioma.

const CYRILLIC := "res://assets/fonts/NotoSans-Cyrillic.ttf"
const CHINESE := "res://assets/fonts/NotoSansSC-Jogo.ttf"
const SAIRA := "res://assets/fonts/Saira-Variable.ttf"
const BARLOW_DIR := "res://assets/fonts/"

static var _files := {}
static var _heads := {}


## Fontes compartilhadas. A métrica vertical da Oswald inclui muito espaço
## acima das maiúsculas. Ajustar o respiro mantém os acentos dentro da linha.
static func condensed(weight: int = 600, tracking: int = 0) -> FontVariation:
	var key := Vector2i(weight, tracking)
	if not _heads.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Oswald-Variable.ttf")
		f.variation_opentype = {"weight": weight}
		f.spacing_top = -3
		f.spacing_bottom = -2
		f.spacing_glyph = tracking
		f.opentype_features = {"tnum": 1}
		f.fallbacks = [ui(860 if weight >= 600 else 620, 74)]
		_heads[key] = f
	return _heads[key]


static func display() -> FontVariation:
	if not _heads.has("display"):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Anton-Regular.ttf")
		f.fallbacks = [ui(900, 72)]
		_heads["display"] = f
	return _heads["display"]


## O arquivo da Barlow para um peso (100 a 900, na escala da Saira) e uma largura (% da Saira).
## A Barlow desenha mais escura que a Saira no mesmo número: o título 820 da Saira é a
## SemiBold condensada, o texto 430 é a Medium.
static func ui_file(weight: float, width: float) -> String:
	var fam := "Barlow" if width >= 96.0 else ("BarlowSemiCondensed" if width >= 80.0 else "BarlowCondensed")
	var cut := "Medium"
	if weight >= 900.0 and fam == "BarlowCondensed":
		cut = "ExtraBold"
	elif weight >= 850.0:
		cut = "Bold"
	elif weight >= 600.0:
		cut = "SemiBold"
	return BARLOW_DIR + fam + "-" + cut + ".ttf"


## A letra da interface: Barlow no peso e na largura pedidos, com as reservas.
static func ui(weight: float, width: float, spacing: int = 0) -> FontVariation:
	var path := ui_file(weight, width)
	if not _files.has(path):
		_files[path] = load(path) if ResourceLoader.exists(path) else load(SAIRA)
	var f := FontVariation.new()
	f.base_font = _files[path]
	f.spacing_glyph = spacing
	var sai := FontVariation.new()
	sai.base_font = load(SAIRA)
	sai.variation_opentype = {"weight": weight, "width": clampf(width, 50.0, 125.0)}
	add_fallbacks(f, weight, width)
	var list: Array[Font] = [sai]
	list.append_array(f.fallbacks)
	f.fallbacks = list
	return f


## A Saira da marca, com peso e largura (o "CAGEPULSE", as siglas e os letreiros das ligas).
static func saira(weight: float, width: float, spacing: int = 0) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(SAIRA)
	f.variation_opentype = {"weight": weight, "width": width}
	f.spacing_glyph = spacing
	f.spacing_top = -2
	f.spacing_bottom = -3
	return add_fallbacks(f, weight, width)


## Liga as reservas numa variação da Saira (`weight` 100 a 900, `width` em %).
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
		# O chinês desenha maior e mais escuro que a Saira no mesmo tamanho.
		zh.variation_opentype = {"weight": clampf(weight - 80.0, 300.0, 800.0)}
		list.append(zh)
	fv.fallbacks = list
	return fv
