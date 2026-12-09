class_name OrgMarks
extends RefCounted
## Marcas oficiais das organizações licenciadas (desde a 1.24.0). Hoje só o UFC: o logo oficial
## enviado pela dona da licença, em vermelho (fundo claro ou escuro com contraste) e em branco
## (sobre o vermelho ou sobre foto). Com a opção "Nome real do UFC" desligada, nada aqui aparece:
## a organização volta a ser a Liga Global de Combate, com o emblema desenhado.

const UFC_RED := Color("#D20A0A")
## Dourado de campeão das peças do UFC (cinturão, luta principal), mais fosco que o amarelo de
## cartaz do jogo.
const UFC_GOLD := Color("#C9A54C")
const _UFC_FONT_PATH := "res://assets/fonts/ufc/sternbach_bold_italic.otf"
const _UFC_RED_PATH := "res://assets/brand/ufc/ufc_vermelho.png"
const _UFC_WHITE_PATH := "res://assets/brand/ufc/ufc_branco.png"

static var _cache := {}


## Logo oficial para a identidade `ident` (ver Promotions.identity), ou null quando a organização
## não tem marca oficial no jogo. `white`: a versão branca.
static func logo(ident: Dictionary, white: bool = false) -> Texture2D:
	if String(ident.get("key", "")) != "ufc" or String(ident.get("logo", "")) != "UFC":
		return null
	return ufc(white)


static func ufc(white: bool = false) -> Texture2D:
	if not Promotions.licensed():
		return null
	var path := _UFC_WHITE_PATH if white else _UFC_RED_PATH
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## Fonte de títulos do UFC (a da identidade enviada), ou null fora da licença. Só maiúsculas,
## números e acentos latinos: nomes em cirílico ou chinês caem na fonte do jogo.
static func ufc_font() -> Font:
	if not Promotions.licensed():
		return null
	if not _cache.has(_UFC_FONT_PATH):
		var f: Font = null
		if ResourceLoader.exists(_UFC_FONT_PATH):
			var fv := FontVariation.new()
			fv.base_font = load(_UFC_FONT_PATH)
			fv = Fonts.add_fallbacks(fv, 800.0, 100.0)
			# Letras que a fonte não tem (ł, č, ő...) saem na Saira pesada, antes do cirílico.
			var fb: Array[Font] = [BrandLogo.font(800.0, 100.0)]
			fb.append_array(fv.fallbacks)
			fv.fallbacks = fb
			f = fv
		_cache[_UFC_FONT_PATH] = f
	return _cache[_UFC_FONT_PATH]


## Fonte de títulos da organização `ident`: a do UFC licenciado ou `fallback`.
static func title_font(ident: Dictionary, fallback: Font) -> Font:
	if String(ident.get("key", "")) == "ufc" and String(ident.get("logo", "")) == "UFC":
		var f := ufc_font()
		if f != null:
			return f
	var own := OrgEmblems.font(String(ident.get("key", "")))
	return own if own != null else fallback


## Nome da noite sem a sigla quando o logo já aparece do lado ("UFC 343" vira "343", "UFC Fight
## Night 263" vira "Fight Night 263"): com o logo e a sigla juntos, o UFC aparecia três vezes.
static func short_event_name(ident: Dictionary, event_name: String) -> String:
	if logo(ident) != null and event_name.begins_with("UFC "):
		return event_name.substr(4)
	return event_name


## Proporção largura/altura do logo (para reservar espaço antes de desenhar).
static func aspect(tex: Texture2D) -> float:
	if tex == null or tex.get_height() == 0:
		return 2.3
	return float(tex.get_width()) / float(tex.get_height())


## Desenha `tex` centrado em `center`, com altura `h`, num CanvasItem (dentro de _draw).
static func draw_centered(ci: CanvasItem, tex: Texture2D, center: Vector2, h: float, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var w := h * aspect(tex)
	ci.draw_texture_rect(tex, Rect2(center - Vector2(w, h) * 0.5, Vector2(w, h)), false, tint)
