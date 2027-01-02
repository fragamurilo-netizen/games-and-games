class_name OrgBadge
extends Control
## Emblema de uma organização (ver Promotions.identity): a forma (octógono, escudo, losango,
## estrela, círculo, hexágono) na cor principal, borda na segunda cor e a sigla por cima.

var ident: Dictionary = {}


static func make(id: Dictionary, size_px: float = 44.0) -> OrgBadge:
	var b := OrgBadge.new()
	b.ident = id
	# A marca do UFC é escrita (larga), não um emblema
	var wide := String(id.get("key", "")) == "ufc" or RealOrgs.has_logo(RealOrgs.of(id))
	b.custom_minimum_size = Vector2(size_px * (2.3 if wide else 1.25), size_px)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func shape_points(shape: String, c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match shape:
		"octogono":
			for i in 8:
				var a := TAU * (float(i) + 0.5) / 8.0
				pts.append(c + Vector2(cos(a), sin(a)) * r)
		"hexagono":
			for i in 6:
				var a := TAU * float(i) / 6.0
				pts.append(c + Vector2(cos(a) * 1.12, sin(a)) * r)
		"losango":
			pts = PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 1.2, 0), c + Vector2(0, r), c + Vector2(-r * 1.2, 0)])
		"escudo":
			pts = PackedVector2Array([c + Vector2(-r, -r * 0.85), c + Vector2(r, -r * 0.85), c + Vector2(r, r * 0.1), c + Vector2(0, r), c + Vector2(-r, r * 0.1)])
		"estrela":
			for i in 10:
				var a := TAU * float(i) / 10.0 - PI * 0.5
				var rr := r if i % 2 == 0 else r * 0.55
				pts.append(c + Vector2(cos(a) * 1.1, sin(a)) * rr)
		_:
			for i in 20:
				var a := TAU * float(i) / 20.0
				pts.append(c + Vector2(cos(a) * 1.15, sin(a)) * r)
	return pts


static var _word_font: FontVariation = null


func _draw() -> void:
	if ident.is_empty():
		return
	# Mundo real: o logo oficial no fundo em que ele foi feito para aparecer (o selo do site).
	var real := RealOrgs.of(ident) if String(ident.get("key", "")) != "ufc" or MirrorWorld.active() or LeagueSheet.touched("ufc") else {}
	if not real.is_empty() and RealOrgs.has_logo(real):
		_draw_real(real)
		return
	if String(ident.get("key", "")) == "ufc":
		# Logo oficial (licença): ocupa a altura toda, centrado; sem ele, a sigla desenhada.
		var tex := OrgMarks.logo(ident)
		if tex != null:
			var lh := minf(size.y * 0.86, size.x * 0.94 / OrgMarks.aspect(tex))
			OrgMarks.draw_centered(self, tex, size * 0.5, lh)
			return
		_draw_wordmark(String(ident.get("logo", "UFC")), ident.get("c1", Color("#D20A0A")))
		return
	var c1: Color = ident.get("c1", Color("#C8102E"))
	var c2: Color = ident.get("c2", Color("#101216"))
	var r := minf(size.x / 1.25, size.y) * 0.5
	var c := size * 0.5
	var league := OrgMarks.league(ident)
	if league != "":
		var nameplate := OrgMarks.league_texture(league)
		OrgMarks.draw_centered(self, nameplate, c, minf(size.y, size.x * 0.49))
		return
	# Os circuitos têm emblema próprio (ver OrgEmblems); as séries regionais e a organização do
	# presidente, a moldura de liga com o símbolo e a sigla na faixa.
	var key := String(ident.get("key", ""))
	if OrgEmblems.has(key):
		OrgEmblems.draw(self, key, c, r * 0.98, c1, c2)
		return
	if key in ["reg", "org", "rival", "reality"]:
		if _draw_league(key, c, r * 0.98, c1, c2):
			return
	var outer := shape_points(String(ident.get("shape", "octogono")), c, r)
	var inner := shape_points(String(ident.get("shape", "octogono")), c, r * 0.84)
	draw_colored_polygon(outer, c2)
	draw_colored_polygon(inner, c1)
	var logo := I18n.t(String(ident.get("logo", "")))
	if logo == "":
		return
	var font := get_theme_default_font()
	var fs := int(r * 0.9)
	while fs > 6 and font.get_string_size(logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r * 2.0:
		fs -= 1
	var tw := font.get_string_size(logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ink := Color.WHITE if c1.get_luminance() < 0.6 else Color("#101216")
	draw_string(font, Vector2(c.x - tw * 0.5, c.y + fs * 0.36), logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


## Marca de liga (OrgEmblems.mark_texture): a série regional pela identidade, a organização do
## presidente pela forma escolhida na criação. Falso quando não há o que desenhar.
func _draw_league(key: String, c: Vector2, r: float, c1: Color, c2: Color) -> bool:
	var px := OrgEmblems._px_for(self, r * 2.0)
	var tex: Texture2D = null
	if key == "org":
		var w: GameWorld = Autoloads.world()
		var t: Team = w.user_team() if w != null else null
		if t == null:
			return false
		if not t.logo_art.is_empty():
			tex = LogoArt.texture(t.logo_art, LogoArt.who(t).merged({"c1": c1, "c2": c2}, true), px, LogoArt.level(r * 2.0), false)
			OrgMarks.draw_centered(self, tex, c, minf(r * 2.0, r * 2.4 / OrgMarks.aspect(tex)))
			return true
		tex = OrgEmblems.mark_texture(t.short.to_upper(), GymLogo.league_frame(GymLogo.style_of(t)), c1, c2, px)
	elif key in ["rival", "reality"]:
		tex = OrgLook.mark(OrgLook.of(ident), px)
	else:
		tex = OrgEmblems.series_texture(ident, px)
	if tex == null:
		return false
	draw_texture_rect(tex, Rect2(c - Vector2(r * 1.2, r), Vector2(r * 2.4, r * 2.0)), false)
	return true


## O UFC licenciado não usa emblema genérico: é a sigla em letra pesada, larga e inclinada, em
## vermelho com contorno escuro, como a marca aparece no octógono e na transmissão.
func _draw_wordmark(logo: String, red: Color) -> void:
	if _word_font == null:
		_word_font = BrandLogo.saira(900.0, 125.0, 0)
	var fs := int(size.y * 0.92)
	var tw := _word_font.get_string_size(logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	while fs > 6 and tw > size.x * 0.92:
		fs -= 1
		tw = _word_font.get_string_size(logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := Vector2((size.x - tw) * 0.5 + fs * 0.08, size.y * 0.5 + fs * 0.36)
	# Inclinação para a frente, pela linha de base (a letra não sai do lugar)
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2(0.22 * base.y, 0)))
	draw_string_outline(_word_font, base, logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.12)), Color("#0B0B0D"))
	draw_string(_word_font, base, logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, red)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Selo da casa real: placa arredondada na cor de fundo do logo, com o logo inteiro dentro.
func _draw_real(real: Dictionary) -> void:
	if real.get("mirror",false) or LeagueSheet.crest(real) != null or real.get("id") == "ufc":
		var mark := RealOrgs.logo(real, "cor" if UIColors.light else "escuro")
		OrgMarks.draw_centered(self, mark, size * 0.5, minf(size.y, size.x * 0.93 / OrgMarks.aspect(mark)))
		return
	var tex := RealOrgs.icon(real) if size.x < size.y * 1.6 else RealOrgs.logo(real)
	if tex == null:
		return
	var ground := RealOrgs.logo_ground(real)
	var box := Rect2(Vector2.ZERO, size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = ground
	sb.set_corner_radius_all(int(minf(size.y * 0.16, 8.0)))
	if ground.get_luminance() > 0.9:
		sb.border_color = Color(0, 0, 0, 0.12)
		sb.set_border_width_all(1)
	draw_style_box(sb, box)
	var pad := size.y * 0.14
	var inner := box.grow(-pad)
	var h := minf(inner.size.y, inner.size.x / OrgMarks.aspect(tex))
	OrgMarks.draw_centered(self, tex, inner.get_center(), h)
