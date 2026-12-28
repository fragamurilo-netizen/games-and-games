extends RefCounted
## Diagramação das chamadas do Combate, independente da origem da matéria.
const Photo := preload("res://scripts/ui/components/combate_photo.gd")


static func panel_style(bg: Color, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_content_margin_all(padding)
	return style


static func title(text: String, px: int, color: Color) -> Label:
	var line := UIKit.colored(text, color, "H3", true)
	line.add_theme_font_override(&"font", BrandLogo.font(860, 69))
	line.add_theme_font_size_override(&"font_size", px)
	line.add_theme_constant_override(&"line_spacing", -maxi(1,px / 7))
	line.uppercase = true
	return line


static func tag(text: String) -> PanelContainer:
	var label := UIKit.colored(text.to_upper(), Color.WHITE, "Caps")
	label.add_theme_font_override(&"font", BrandLogo.font(840, 84, 1))
	label.add_theme_font_size_override(&"font_size", 17)
	var p := PanelContainer.new()
	var sb := panel_style(UIColors.L_RED, 5)
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	p.add_theme_stylebox_override(&"panel",sb)
	p.add_child(label)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return p


static func picture(w: GameWorld, a: Dictionary, height: int, detail := false, marked := true) -> Control:
	var people := Photo.subjects(w,a)
	var image := Photo.new().compose(w, people.slice(0,2 if Photo.is_pair(a) else 1), Photo.scene_for(a), height, detail)
	if marked:
		var label := tag(Combate.kind_name(String(a.k)))
		label.position = Vector2(14,14)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.add_child(label)
	return image


static func duration(a: Dictionary) -> String:
	var words := String(a.get("l","")).get_slice_count(" ")
	for paragraph: String in a.get("p",[]):
		words += paragraph.get_slice_count(" ")
	for answer: Dictionary in a.get("qa",[]):
		words += String(answer.q).get_slice_count(" ")+String(answer.a).get_slice_count(" ")
	return I18n.t("%d min de leitura") % maxi(1,ceili(words/200.0))


static func tap(control: Control, label: String, cb: Callable, bg: Color, padding := 0) -> PanelContainer:
	var p := UIKit.tap_row(control,cb)
	p.add_theme_stylebox_override(&"panel",panel_style(bg,padding))
	var button := p.find_child("Tap",true,false) as Button
	if button:
		button.accessibility_name = label
	return p


static func cover(w: GameWorld, a: Dictionary, cb: Callable, wide: bool) -> PanelContainer:
	var v := UIKit.vbox(0)
	v.add_child(picture(w,a,226 if wide else 298))
	var info := UIKit.vbox(7)
	info.add_child(title(String(a.t),35 if wide else 41,UIColors.ON_INK))
	info.add_child(UIKit.colored(String(a.l),UIColors.ON_INK_MUTED,"",true))
	v.add_child(UIKit.margin(info,20,13,20,19))
	return tap(v, String(a.t), cb, Color.BLACK)


static func row(w: GameWorld, a: Dictionary, cb: Callable, compact := false) -> PanelContainer:
	var h := UIKit.hbox(14)
	var pic := picture(w,a,90 if compact else 110,false,false)
	pic.custom_minimum_size.x = 100 if compact else 138
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pic)
	var v := UIKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cap := Combate.kind_name(String(a.k))
	if not compact:
		cap += "   /   "+GameWorld.week_short(int(a.get("wk",w.week)))
	v.add_child(UIKit.colored(cap.to_upper(),UIColors.ACCENT,"Caps",true))
	v.add_child(title(String(a.t),23 if compact else 26,UIColors.TEXT))
	h.add_child(v)
	return tap(h,String(a.t),cb,UIColors.SURFACE,11)


static func question(f: Fighter, item: Dictionary) -> Control:
	var body := UIKit.vbox(7)
	body.add_child(UIKit.label(String(item.q),"H3",true))
	var h := UIKit.hbox(14)
	var rule := ColorRect.new()
	rule.color = UIColors.L_RED
	rule.custom_minimum_size.x = 4
	h.add_child(rule)
	var answer := UIKit.vbox(3)
	answer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f:
		answer.add_child(UIKit.colored(f.display_name().to_upper(),UIColors.ACCENT,"Caps",true))
	answer.add_child(UIKit.label(String(item.a),"",true))
	h.add_child(answer)
	body.add_child(h)
	return UIKit.margin(body,0,8,0,10)


static func print_photo(w: GameWorld, f: Fighter, scene: int) -> Control:
	var v := UIKit.vbox(10)
	var image := Photo.new().compose(w,[f],scene,420,true)
	image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(image)
	v.add_child(tag(I18n.t("Combate")))
	v.add_child(title(f.display_name(),46,UIColors.ON_INK))
	v.add_child(UIKit.colored("%s   /   %s   /   %s" % [DataDB.nation_name(f.nation), Matchmaker.division_name(f.division),GameWorld.week_short(w.week)], UIColors.ON_INK_MUTED,"",true))
	return v
