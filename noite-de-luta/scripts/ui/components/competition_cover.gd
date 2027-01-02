extends Control
## A capa do card usa as duas fotos de imprensa da ficha e uma composição
## da casa. Nada sorteado pelo desenho entra na carreira.
const Watch := preload("res://scripts/systems/competition_watch.gd")
const Guide := preload("res://scripts/ui/components/competition_guide.gd")
const Index := preload("res://scripts/ui/components/league_index.gd")
const ARENA := preload("res://assets/ui/menu/bastidores.png")
const STAGE := preload("res://assets/ui/eventos/noites.png")
var _p: Dictionary
var _portraits: Array[Portrait] = []
var _logo: TextureRect
var _copy: VBoxContainer
var _title: Label
var _date: Label


func setup(w: GameWorld, p: Dictionary, ev: FightEvent, h: int) -> Control:
	_p = p
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.y = h
	var main := Guide.main(w,ev)
	var headline := RealOrgs.title_of(w,ev,false) if ev else String(p.name)
	var meta := String(p.channel)
	if ev:
		meta = GameWorld.fight_date_text(ev.week, true, ev.weekday()) + "   /   " + ev.city
	if main:
		var a := w.fighter(main.a)
		var b := w.fighter(main.b)
		headline = "%s  vs  %s" % [a.short_name(), b.short_name()]
		for f: Fighter in [a,b]:
			var spec := Portraits.spec_of(w,f)
			var right := f == b
			if not RealPhotos.real_identity(f,w) and not spec.has("photo") and not spec.has("scan"):
				spec["press_side"] = -1 if right else 1
				spec["press_mood"] = 1
			var face := Portrait.new()
			face.cutout = true
			face.flip = right
			face.setup(spec,320)
			face.custom_minimum_size = Vector2.ZERO
			if Watch.title(main):
				FightKit.champion_belt(face,w,f)
				face.set_profile_belt()
			_portraits.append(face)
			add_child(face)
	_logo = TextureRect.new()
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.texture = OrgLook.mark(p,224,true)
	add_child(_logo)
	var shade := TextureRect.new()
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0,0.36,0.59,0.84,1])
	g.colors = PackedColorArray([Color(0,0,0,0.10),Color.TRANSPARENT,Color(0,0,0,0.65),Color(p.panel.darkened(0.52),0.97),p.panel.darkened(0.52)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 2
	tex.height = 128
	tex.fill_to = Vector2.DOWN
	shade.texture = tex
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_copy = UIKit.vbox(1)
	var label := RealOrgs.title_of(w,ev,false) if main else (I18n.t("Agenda") if ev else I18n.t("Organização"))
	if main and Watch.title(main):
		label += "    /    " + I18n.t("Cinturão")
	_copy.add_child(_caption(label,19,p.highlight))
	_title = _caption(headline,48,Color.WHITE)
	_title.add_theme_font_override(&"font", OrgLook.title_font(p))
	_copy.add_child(_title)
	_date = _caption(meta,18,Color("#e7e9ed"))
	_copy.add_child(_date)
	add_child(_copy)
	resized.connect(_position_art)
	_copy.minimum_size_changed.connect(_position_art)
	_position_art()
	return self


func _caption(value: String, px: int, color: Color) -> Label:
	var l := Index.line(value.to_upper(),px,color,"headline",16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override(&"outline_size",3)
	l.add_theme_color_override(&"font_outline_color",Color(0,0,0,0.62))
	l.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	return l


func _position_art() -> void:
	if size.x < 2 or size.y < 2:
		return
	var w := size.x
	var h := size.y
	var center := w * 0.5
	var gap := 0.248 if _p.layout in ["ladder","ticket"] else 0.23
	var s := minf(h * 1.13, w * 0.60)
	for i in _portraits.size():
		var x := center + (-1 if i == 0 else 1) * minf(w * gap,h * 0.62)
		_portraits[i].size = Vector2(s,s).round()
		_portraits[i].position = Vector2(x-s*0.5, h*0.36 - s*0.39).round()
	var single := _portraits.is_empty()
	var scale := 1.8 if single else 1.0
	var lw := minf(w*0.22,h*0.43)*scale
	_logo.size = Vector2(lw,h*0.30*scale).round()
	_logo.position = Vector2(center-lw/2,h*(0.06 if single else 0.09)).round()
	_copy.size = Vector2(w-32,_copy.get_combined_minimum_size().y)
	_copy.position = Vector2(16,h-_copy.size.y-10)
	queue_redraw()


func _draw() -> void:
	if _p.is_empty() or size.x < 2 or size.y < 2:
		return
	var box := Rect2(Vector2.ZERO,size)
	var w := size.x
	var h := size.y
	var mid := size * 0.5
	var ink: Color = _p.stripe
	var key: Color = _p.highlight
	var style := String(_p.layout)
	var bg := STAGE if style in ["seal","ticket","mast"] else ARENA
	var idx := 1 if style == "seal" else (2 if style in ["rail","ticket"] else 0)
	var band := Vector2(bg.get_width()-8,bg.get_height()/3.0-8)
	var target := size * minf(band.x/w,band.y/h)
	draw_texture_rect_region(bg,box,Rect2(Vector2(4,idx*bg.get_height()/3.0+4)+(band-target)/2,target))
	draw_rect(box,Color(_p.panel,0.61))
	OrgLook.draw_pattern(self,box,_p.pattern,Color(key,0.075),1.5)
	match style:
		"seal":
			for i in 5:
				draw_arc(mid,h*(0.49+i*0.073),0,TAU,96,Color(key,0.44 if i==1 else 0.18),6 if i==0 else 2,true)
		"ladder":
			for i in 4:
				var span := Vector2(w*(0.42-i*0.016),h*(0.40-i*0.046))
				draw_rect(Rect2(mid-span,span*2), Color(ink,0.8 if i==0 else 0.35),false,5 if i==0 else 2)
			draw_rect(Rect2(w*0.495,h*0.43,w*0.01,h*0.3),ink)
		"mast","rail":
			for y in [0.19,0.25,0.68]:
				draw_rect(Rect2(0,h*y,w,4 if y==0.19 else 2),Color(key,0.5))
			for x in [0.0,w-15.0]:
				draw_rect(Rect2(x,0,15,h),ink)
		"ticket":
			for i in range(0,int(h),18):
				for x in [0.06,0.94]:
					draw_rect(Rect2(w*x,i,3,9),Color(key,0.8))
			draw_rect(Rect2(0,h*0.29,w,h*0.19),Color(ink,0.49))
		_:
			for sign_x in [-1,1]:
				var point := Vector2(w*(0.5+0.45*sign_x),0)
				var slant: int = sign_x if style == "split" else 1
				for i in 4:
					var q := point + Vector2(14*i*sign_x,0)
					draw_line(q,q+Vector2(-h*0.36*slant,h),Color(ink,0.89 if i==0 else 0.53),17 if i==0 else 5,true)
	draw_rect(Rect2(0,h-5,w,5),ink)
