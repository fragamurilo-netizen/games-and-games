extends RefCounted
const UfcArt := preload("res://scripts/ui/brand/ufc_art.gd")
## Gravuras de placar originais do Cage Pulse. Um bake por emblema; sem shader, fontes
## externas, animações ou marcas de promotora. 112 px de fonte para mostrar em 40/64 UI px.
const WARM := Color("#FFE0A3")
const ICE := Color("#CEE9FF")
const ROSE := Color("#FFC4BD")
const BODY := Color("#E6EFF8")
const SUB := Color("#BDCFE0")
const TEX_PX := 112
const CROWN := """<svg xmlns="http://www.w3.org/2000/svg" width="112" height="112" viewBox="0 0 112 112">
<defs><linearGradient id="a" x1="0" x2="1" y1="0" y2="1"><stop stop-color="#ffefb8"/><stop offset=".46" stop-color="#ce8c44"/><stop offset=".76" stop-color="#fbe1a0"/><stop offset="1" stop-color="#75442b"/></linearGradient><radialGradient id="b"><stop stop-color="#64391f"/><stop offset="1" stop-color="#281912"/></radialGradient></defs>
<path d="M12 39 28 18h56l16 21v34L84 94H28L12 73z" fill="#1e1512" stroke="#7c593d" stroke-width="2"/>
<path d="M20 42 34 23h44l14 19v28L78 89H34L20 70z" fill="url(#b)" stroke="url(#a)" stroke-width="4"/>
<path d="M30 37 42 30h28l12 7M28 64l10 15h36l10-15" fill="none" stroke="#e2a060" stroke-width="1.7"/>
<path d="M25 51l9 4m-9 4 9 4m53-12-9 4m9 4-9 4M40 72h32" fill="none" stroke="#ecbd7e" stroke-width="2"/>
<path d="m56 35 18 18-10 1-8-8-8 8-10-1z" fill="#fff1c4"/>
<path d="m56 53 15 11-8 4-7-6-7 6-8-4z" fill="url(#a)"/>
<path d="M56 5v10M8 15l10 9m86-9-10 9M4 56h10m84 0h10M22 90l-8 10m76-10 8 10" fill="none" stroke="#edb971" stroke-linecap="round" stroke-width="2.5"/>
<path d="m49 16 7-7 7 7-7 7z" fill="#fff1c4"/><circle cx="34" cy="27" r="2" fill="#fbe1a0"/><circle cx="78" cy="27" r="2" fill="#fbe1a0"/>
</svg>"""
const SHIELD := """<svg xmlns="http://www.w3.org/2000/svg" width="112" height="112" viewBox="0 0 112 112">
<defs><linearGradient id="a" x1="0" x2="1" y1="0" y2="1"><stop stop-color="#eef5ff"/><stop offset=".49" stop-color="#6395b7"/><stop offset=".73" stop-color="#d3eaff"/><stop offset="1" stop-color="#4a628f"/></linearGradient><linearGradient id="b" x1="0" x2="0" y1="0" y2="1"><stop stop-color="#1a344d"/><stop offset="1" stop-color="#122137"/></linearGradient></defs>
<path d="M16 27h80l5 8v38l-5 9H16l-5-9V35z" fill="#101d30" stroke="#577997" stroke-width="2"/>
<path d="M32 17 56 9l24 8 9 13v36L78 85 56 99 34 85 23 66V30z" fill="url(#b)" stroke="url(#a)" stroke-width="4"/>
<path d="M40 23 56 17l16 6 9 11v29l-8 16-17 10-17-10-8-16V34z" fill="none" stroke="#8eb6d3" stroke-width="1.8"/>
<path d="M16 42h7m-7 11h7m-7 11h7m66-22h7m-7 11h7m-7 11h7" fill="none" stroke="#9fcce6" stroke-width="2"/>
<path d="m56 33 15 10-3 16-12 11-12-11-3-16z" fill="#274766" stroke="#e1f1ff" stroke-width="2.4"/>
<path d="M50 48h12v9l-6 5-6-5z" fill="#e1f1ff"/><path d="m56 22 4 4-4 4-4-4z" fill="#d8edff"/>
<path d="M12 86h20m48 0h20M19 96h18m38 0h18" fill="none" stroke="#567a9d" stroke-linecap="round" stroke-width="2"/>
</svg>"""
const SPLIT := """<svg xmlns="http://www.w3.org/2000/svg" width="112" height="112" viewBox="0 0 112 112">
<defs><linearGradient id="a" x1="0" x2="1" y1="0" y2="1"><stop stop-color="#c3a49e"/><stop offset="1" stop-color="#665053"/></linearGradient></defs>
<path d="M15 42 29 24h21l8 10-15 16 8 12-13 14 5 12H29L15 70z" fill="#31272e" stroke="url(#a)" stroke-width="3"/>
<path d="m64 25 19-1 14 18v28L83 88H54l-6-12 16-15-7-13 13-14z" fill="#33292f" stroke="url(#a)" stroke-width="3"/>
<path d="m24 50 10 3m44 1 10-4M25 65l10 2m42 1 10-3m-45 30h32" fill="none" stroke="#9d7e82" stroke-width="2"/>
<path d="m60 34-12 15 8 13-14 15" fill="none" stroke="#dc9c9a" stroke-width="2.2"/>
<path d="M8 94h17m62 0h17M18 102h16m44 0h16" fill="none" stroke="#59464b" stroke-width="1.8"/>
</svg>"""
static var _atlas: Dictionary = {}


static func motif(kind: String) -> String:
	match kind:
		"won": return "ascensao"
		"lost": return "passagem"
	return "guarda"


static func texture(kind: String) -> Texture2D:
	var key := motif(kind)
	if _atlas.has(key):
		return _atlas[key]
	var img := Image.new()
	if img.load_svg_from_string(CROWN if key == "ascensao" else (SPLIT if key == "passagem" else SHIELD)) != OK:
		return null
	if img.get_size() != Vector2i(TEX_PX,TEX_PX):
		return null
	var art := ImageTexture.create_from_image(img)
	_atlas[key] = art
	return art


static func style(kind: String) -> Array:
	match kind:
		"won": return [Color("#321E17"), Color("#A77748"), WARM, "NOVO REINADO"]
		"defended": return [Color("#172A3D"), Color("#7297B8"), ICE, "NOVA DEFESA"]
		"retained": return [Color("#172A3D"), Color("#577C9C"), ICE, "REINADO MANTIDO"]
		"lost": return [Color("#2E242C"), Color("#84636D"), ROSE, "FIM DO REINADO"]
	return [Color("#1A140C"), Color("#C4A15A"), WARM, "REINADO ATUAL"]


static func band(kind: String, headline: String, subtitle: String = "", compact := false, quiet := false) -> PanelContainer:
	var s := style(kind)
	var p := PanelContainer.new()
	p.name = "TitleArtwork_" + kind
	var box := StyleBoxFlat.new()
	box.bg_color = s[0]
	# 3.36: a faixa no recorte dos cartões (canto de cima à direita chanfrado), com o filete dourado
	# só à esquerda e a luz da arena por trás do cinturão.
	box.border_color = s[1]
	box.border_width_left = 4 if not quiet else 2
	box.corner_radius_top_right = UITokens.CUT
	box.corner_detail = 1
	box.anti_aliasing = true
	box.content_margin_left = 10
	box.content_margin_right = 12
	box.content_margin_top = 8 if compact else 12
	box.content_margin_bottom = 8 if compact else 12
	p.add_theme_stylebox_override(&"panel",box)
	if not quiet:
		UIKit.backdrop(p, UIKit.ARENA, UITokens.CUT, Vector2(0.0, 0.0))
	var row := UIKit.hbox(9)
	p.add_child(row)
	var emblem := TextureRect.new()
	emblem.name = "Emblema"
	var photo := UfcArt.plate() if kind in ["current", "won", "defended", "retained"] else null
	emblem.texture = photo if photo != null else texture(kind)
	emblem.custom_minimum_size = (Vector2(78, 70) if compact else Vector2(96, 88)) if photo != null else (Vector2(42,42) if compact else Vector2(64,64))
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(emblem)
	var caption := UIKit.vbox(3)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var over := UIKit.colored(s[3], s[2], "Small", true)
	over.add_theme_font_size_override(&"font_size",18)
	caption.add_child(over)
	var main := UIKit.colored(headline, BODY, "H3", true)
	main.add_theme_font_size_override(&"font_size",23 if compact else 28)
	caption.add_child(main)
	if not subtitle.is_empty():
		caption.add_child(UIKit.colored(subtitle, SUB, "Small", true))
	return p


static func result_headline(kind: String, who: String) -> String:
	match kind:
		"won": return "%s conquistou o título" % who
		"defended": return "%s defendeu o título" % who
		"retained": return "%s retém o título" % who
		"lost": return "%s perdeu o título" % who
	return who
