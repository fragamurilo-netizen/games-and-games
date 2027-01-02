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
	if MirrorWorld.active() or String(ident.get("key", "")) != "ufc" or String(ident.get("logo", "")) != "UFC":
		return null
	var own := LeagueSheet.crest(RealOrgs.of(ident), white)
	return own if own != null else ufc(white)


static func ufc(white: bool = false) -> Texture2D:
	if not Promotions.licensed():
		return null
	if MirrorWorld.active():
		return MirrorMarks.texture("ufc", "branco" if white else "cor")
	var path := _UFC_WHITE_PATH if white else _UFC_RED_PATH
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## Fonte de títulos do UFC (a da identidade enviada), ou null fora da licença. Só maiúsculas,
## números e acentos latinos: nomes em cirílico ou chinês caem na fonte do jogo.
static func ufc_font() -> Font:
	if not Promotions.licensed():
		return null
	if MirrorWorld.active():
		return RealOrgs.font(RealOrgs.of_name("VANTA"))
	if not _cache.has(_UFC_FONT_PATH):
		var f: Font = null
		if ResourceLoader.exists(_UFC_FONT_PATH):
			var fv := FontVariation.new()
			fv.base_font = load(_UFC_FONT_PATH)
			fv = Fonts.add_fallbacks(fv, 800.0, 100.0)
			# Letras que a fonte não tem (ł, č, ő...) saem na Saira pesada, antes do cirílico.
			var fb: Array[Font] = [BrandLogo.saira(800.0, 100.0)]
			fb.append_array(fv.fallbacks)
			fv.fallbacks = fb
			f = fv
		_cache[_UFC_FONT_PATH] = f
	return _cache[_UFC_FONT_PATH]


## Fonte de títulos da organização `ident`: a do UFC licenciado ou `fallback`.
static func title_font(ident: Dictionary, fallback: Font) -> Font:
	if ident.get("mirror",false):
		return RealOrgs.font(RealOrgs.of(ident))
	if String(ident.get("key", "")) == "ufc" and String(ident.get("logo", "")) == "UFC":
		var f := ufc_font()
		if f != null:
			return f
	var own := OrgEmblems.font(String(ident.get("key", "")))
	return own if own != null else fallback


## Nome da noite sem a sigla quando o logo já aparece do lado ("UFC 343" vira "343", "UFC Fight
## Night 263" vira "Fight Night 263"): com o logo e a sigla juntos, o UFC aparecia três vezes.
static func short_event_name(ident: Dictionary, event_name: String) -> String:
	if ident.get("mirror",false):
		return event_name.trim_prefix(String(ident.get("logo", "")) + " ")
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

## Marcas das ligas do Mundo real. Não confundir um nome de ginásio escolhido pelo jogador
## com a identidade da liga, nem usar a marca no lugar das artes próprias da VFL e da Zenith.
static func league(ident: Dictionary) -> String:
	if MirrorWorld.active() or LeagueSheet.crest(RealOrgs.of(ident)) != null:
		return ""
	if ident.get("league") == "vfl" and ident.get("logo") == "PFL":
		return "pfl"
	if ident.get("league") == "zen" and ident.get("logo") == "ONE":
		return "one"
	return ""


## Desenho no espaço de 320 × 160, adaptado das referências recebidas. A marca do uniforme
## também é usada sem o degradê na lona, em contraluz nos telões e em relevo no metal.
static func league_paths(code: String, ink: String, detail: String) -> String:
	if code == "one":
		return ('<g fill="%s" fill-rule="evenodd">' % ink
			+ '<path d="M17 100L46 41Q50 33 60 33H113Q124 33 119 44L90 103Q86 111 77 111H24Q12 111 17 100ZM50 93H68L89 51H71Z"/>'
			+ '<path d="M92 111L132 32H156L165 81L202 7H231L171 126H149L138 73L119 111Z"/>'
			+ '<path d="M188 111L228 32H308L298 52H247L241 63H283L274 81H232L227 92H278L268 111Z"/>'
			+ '<path d="M12 126H133L136 133H9ZM180 126H262L259 133H176Z"/></g>')
	return ('<path fill="%s" d="M109 18L135 27C132 47 164 39 146 20L160 5L174 20C156 39 188 47 185 27L211 18L194 51H126Z"/>' % detail
		+ '<g fill="%s">' % ink
		+ '<path d="M6 126V62H83C118 62 118 109 83 109H51L31 90H77C83 90 83 82 77 82H31V126Z"/>'
		+ '<path d="M113 126V62H211V82H139V126ZM139 90H211V109H159Z"/>'
		+ '<path d="M220 62H246V106H314V126H242L220 106Z"/></g>')


static func league_texture(code: String, mono: bool = false, mat: bool = false) -> Texture2D:
	if MirrorWorld.active() and code in ["pfl", "one"]:
		return MirrorMarks.texture(code, "branco" if mono else ("cor" if mat else "escuro"))
	var key := code + ("_white" if mono else ("_mat" if mat else "_metal"))
	if _cache.has(key):
		return _cache[key]
	var ink := "#ffffff" if mono else ("#ed141d" if code == "pfl" else "#121316")
	var detail := "#ffffff" if mono else "#072780"
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="160" viewBox="0 -12 320 160">'
	if not (mono or mat):
		svg += ('<defs><linearGradient id="m" x1="0%" x2="0%" y1="0%" y2="100%">'
			+ '<stop stop-color="#f8fbff"/><stop offset="0.4" stop-color="#b8c5d6"/>'
			+ '<stop offset="0.59" stop-color="#8494ab"/><stop offset="1" stop-color="#ffffff"/></linearGradient></defs>')
		svg += '<g transform="translate(0 2)" stroke="#040813" stroke-width="7" stroke-linejoin="round">' + league_paths(code, "#05070d", "#05070d") + '</g>'
		ink = "url(#m)" if code == "pfl" else "#ffffff"
		detail = "#ef1823"
	svg += league_paths(code, ink, detail) + "</svg>"
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.5) != OK:
		return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
