extends RefCounted
## Arte estática de abertura. A legenda e a área de toque continuam nativas.
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const COVER := "res://assets/ui/menu/disputa.png"
const STRIPS := "res://assets/ui/menu/modalidades.png"
## Capas de modo fora da prancha de modalidades: arquivo e faixa (−1 = imagem inteira).
const EXTRA := {7: ["res://assets/ui/menu/bastidores.png", 1], 4: ["res://assets/ui/menu/arena.png", -1], 5: ["res://assets/ui/profile/octogono.png", 1], 6: ["res://assets/ui/menu/academia.png", -1],
	8: ["res://assets/ui/eventos/noites.png", 2], 9: ["res://assets/ui/eventos/noites.png", 1]}


static func texture(idx: int) -> Texture2D:
	if EXTRA.has(idx):
		return load(EXTRA[idx][0])
	return load(STRIPS if idx < 3 else COVER)


## O pedaço da imagem que pertence ao modo.
static func region(idx: int, art: Texture2D) -> Rect2:
	var strip := idx if idx < 3 else int(EXTRA.get(idx, ["", -1])[1])
	if strip < 0:
		return Rect2(Vector2.ZERO, art.get_size())
	var part := art.get_height() / 3.0
	return Rect2(0, strip * part + 4, art.get_width(), part - 8)


## O título inteiro numa linha, ou em duas quando a capa é estreita.
static func lines(text: String, font: Font, px: int, room: float) -> PackedStringArray:
	if font.get_string_size(text, 0, -1, px).x <= room or not text.contains(" "):
		return [text]
	var cut := text.rfind(" ")
	return [text.left(cut), text.substr(cut + 1)]


static func cover(host: Control, vertical: bool) -> void:
	var tex: Texture2D = load(COVER)
	host.draw.connect(func():
		var s := host.size
		if minf(s.x,s.y) < 2.0:
			return
		var full := tex.get_size()
		var k := maxf(s.x / full.x, s.y / full.y)
		var crop := s/k
		var focus := Vector2(0.64,0.28) if vertical else Vector2(0.5,0.36)
		var at := (full - crop)*focus
		host.draw_texture_rect_region(tex,Rect2(Vector2.ZERO,s),Rect2(at,crop)))


static func headline(title: String, px: int) -> Label:
	var l := Kit.line(title.to_upper(), px)
	l.add_theme_font_override(&"font", Fonts.display())
	return UIKit.fit_font(l, 32)


static func link(caption: String, action: Callable, icon: String, compact := false) -> Button:
	var b := Kit.text_button("" if compact else caption,action,icon,22)
	b.accessibility_name = caption
	b.tooltip_text = caption
	b.custom_minimum_size = Vector2(66,66) if compact else Vector2(0,54)
	if compact:
		b.add_theme_constant_override(&"icon_max_width",31)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_color_override(&"font_color", Color("#DCDFE6"))
	return b


static func arrow(d: int, action: Callable) -> Button:
	var b := link(I18n.t("Capa anterior" if d < 0 else "Próxima capa"),action,"back" if d < 0 else "forward",true)
	b.custom_minimum_size = Vector2(57,57)
	b.add_theme_constant_override(&"icon_max_width",23)
	var style := Kit.surface(Color("#0C0F1680"),4)
	style.set_border_width_all(1)
	style.border_color = Color("#FFFFFF65")
	b.add_theme_stylebox_override(&"normal",style)
	b.add_theme_stylebox_override(&"hover",Kit.surface(Kit.ACTIVE,4))
	return b


static func launch(caption: String, action: Callable) -> Button:
	var b := Kit.button(caption,action,"forward",true,27)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.custom_minimum_size = Vector2(274,72)
	b.add_theme_constant_override(&"h_separation",26)
	for mode in ["normal","pressed","hover"]:
		var style := b.get_theme_stylebox(mode).duplicate() as StyleBoxFlat
		style.content_margin_left = 26
		style.content_margin_right = 24
		b.add_theme_stylebox_override(mode,style)
	return b


static func mode(idx: int, title: String, action: Callable, height: int, vertical: bool) -> Button:
	var b := Kit.button("", action)
	b.accessibility_name = title
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Kit.WIDE
	b.clip_contents = true
	var art := texture(idx)
	var source := region(idx, art)
	var font := Fonts.display()
	var text := title.to_upper()
	b.draw.connect(func():
		var s := b.size
		if minf(s.x,s.y) < 2.0:
			return
		var active := b.has_focus() or b.is_hovered()
		var shade := 1.06 if active else 0.93
		var crop := s/maxf(s.x/source.size.x,s.y/source.size.y)
		var start := (source.size-crop)*Vector2(0.38 if idx!=3 else 0.20,0.52 if idx!=3 else 0.32)
		b.draw_texture_rect_region(art, Rect2(Vector2.ZERO,s), Rect2(start+source.position,crop),Color(shade,shade,shade))
		var dark := Color("#08080BCA")
		var clear := Color("#08080B06")
		b.draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(s.x,0),s,Vector2(0,s.y)]),PackedColorArray([dark,clear,clear,dark]))
		var x := 24.0
		var y := s.y*0.50 + 1.0 if vertical else s.y - 48.0
		var narrow := s.x < 330.0
		# Com muitos modos numa linha só, a seta sai para o nome caber.
		var slim := s.x < 170.0
		var room := (s.x - (36.0 if slim else 72.0)) if narrow else s.x*0.71
		var px := 36 if vertical else 41
		var rows := lines(text, font, mini(px, 30), room) if narrow else PackedStringArray([text])
		for row in rows:
			while px > 18 and font.get_string_size(row,0,-1,px).x > room:
				px -= 1
		if not vertical:
			b.draw_rect(Rect2(x,y-px*(0.90+0.52*(rows.size()-1))-8,36,5),Kit.RED)
		for k in rows.size():
			var line_y := y + (k - 0.5*(rows.size()-1))*px*1.04
			b.draw_string(font,Vector2(x,line_y+0.5*(font.get_ascent(px)-font.get_descent(px))),rows[k],0,-1,px,Color.WHITE)
		var right := Vector2(s.x-33,y)
		if not slim:
			b.draw_polyline(PackedVector2Array([right+Vector2(-7,-10),right+Vector2(3,0),right+Vector2(-7,10)]),Color.WHITE,3,true)
		if active:
			b.draw_rect(Rect2(Vector2.ZERO,s),Color.WHITE if b.has_focus() else Kit.RED,false,4.0,true))
	return b


static func heading(caption: String, action := "", callback := Callable()) -> Control:
	var h := UIKit.section_header(caption,action,callback)
	var bar := ColorRect.new()
	bar.color = Color("#FF1E36")
	bar.custom_minimum_size = Vector2(26,5)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bar)
	h.move_child(bar,0)
	if h.get_child_count() == 3:
		var link: Button = h.get_child(2)
		# O botão de texto ocupa só a largura da ação ao lado do título.
		link.size_flags_horizontal = Control.SIZE_SHRINK_END
		link.add_theme_color_override(&"font_color", Color("#FF626B"))
	return h
