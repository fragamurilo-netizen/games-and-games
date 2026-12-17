extends RefCounted
## CagePulse Studio C1. A scope is read-only presentation data for a subtree.
## No global palette, RNG, save, roster, network or per-frame work.
const Book := preload("res://scripts/ui/studio/competition_signatures.gd")
const PrintMark := preload("res://scripts/ui/studio/print_mark.gd")
const HEAD := preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
const BODY := preload("res://assets/fonts/Barlow-Medium.ttf")
const EMPHASIS := preload("res://assets/fonts/Barlow-Bold.ttf")
const BLACK := Color("#111111")
const WHITE := Color.WHITE
const MAX_CACHED := 96
static var _scopes := {}
static var _themes := {}
static var _boxes := {}
static var _tnum: Font
static var _base_display: Font
static var _base_body: Font
static var _base_emphasis: Font
static var _scopes_built := 0
static var _themes_built := 0
static var _dark_project: Theme

static func _face(source: Font) -> Font:
	var f := FontVariation.new()
	f.base_font = source
	var pf := ThemeDB.get_project_theme()
	if pf != null:
		var font := pf.get_font(&"font",&"Label")
		if font != null: f.fallbacks = [font]
	return f

static func _luma(c: Color) -> float:
	var linear := c.srgb_to_linear()
	return linear.r*0.2126+linear.g*0.7152+linear.b*0.0722
static func contrast(a: Color,b: Color) -> float:
	var x := _luma(a)
	var y := _luma(b)
	return (maxf(x,y)+0.05)/(minf(x,y)+0.05)
static func _fg(bg: Color) -> Color:
	return WHITE if contrast(WHITE,bg) > contrast(Color.BLACK,bg) else Color.BLACK
static func _read(c: Color, bg: Color, minimum: float = 4.5) -> Color:
	if contrast(c,bg) >= minimum:
		return c
	var target := _fg(bg)
	for i in range(1,17):
		var v := c.lerp(target,float(i)/16.0)
		if contrast(v,bg) >= minimum: return v
	return target

static func scope(ident: Dictionary = {}, arena: bool = false) -> Dictionary:
	var key := str(ident.get("key",""))
	var item: Dictionary = RealOrgs.of(ident)
	var id := str(item.get("id",key))
	# Both seasons are key=reg when fictional. Known real competitions always win over this key.
	if item.is_empty() and key=="reg" and str(ident.get("league","")) in ["vfl","zen"]:
		id=str(ident.get("league"))
	if key == "ufc":
		id = "ufc" if Promotions.licensed() else "lgc"
	if id == "": id = "cage"
	var c1: Color = ident.get("c1",Color("#D20A0A")) if ident.get("c1") is Color else Color("#D20A0A")
	var c2: Color = ident.get("c2",BLACK) if ident.get("c2") is Color else BLACK
	var signature := Book.pick(id,ident)
	var dark := arena or str(item.get("tema","claro")) == "escuro" or (id == "cage" and AppSettings.dark_ui())
	var ck := "%s|%s|%s|%s|%s|%s" % [id,c1.to_html(false),c2.to_html(false),str(signature),int(arena),int(dark)]
	if _scopes.has(ck): return _scopes[ck]
	var paper := Color("#111111") if dark else Color("#F3F3F3")
	var surface := Color("#1E1E1E") if dark else WHITE
	var panel := Color("#111111")
	var accent := Color("#D20A0A")
	if not item.is_empty():
		accent = RealOrgs.color(item,"destaque",accent)
		panel = RealOrgs.color(item,"painel",panel)
		paper = panel if arena else RealOrgs.color(item,"fundo",paper)
		surface = paper.lerp(WHITE,0.075) if dark else WHITE
	elif id != "cage" and id != "ufc":
		accent = c1
		panel = c2.lerp(Color.BLACK,0.50)
		if arena: paper = panel
	if id == "ufc" or id == "cage":
		paper = BLACK if dark else Color("#F3F3F3")
		surface = Color("#1E1E1E") if dark else WHITE
		panel = BLACK
		accent = Color("#D20A0A")
	var ink := _read(Color("#F3F3F3") if dark else BLACK, paper)
	var muted := _read(Color("#BCBDC1") if dark else Color("#585B63"),paper)
	var typography: Font = RealOrgs.font(item) if not item.is_empty() and id != "ufc" else null
	if _base_display == null: _base_display = _face(HEAD)
	if _base_body == null: _base_body = _face(BODY)
	if _base_emphasis == null: _base_emphasis = _face(EMPHASIS)
	if typography == null: typography = _base_display
	if _tnum == null:
		var f := _face(BODY) as FontVariation
		f.opentype_features = {"tnum":1,"lnum":1}
		_tnum = f
	var s := {"cache_key":ck,"id":id,"arena":arena,"dark":dark,"paper":paper,"surface":surface,"ink":ink,
		"muted":muted,"rule":ink.lerp(paper,0.73),"accent":accent,"on_accent":_fg(accent),
		"accent_text":_read(accent,paper),"panel":panel,"on_panel":_fg(panel),"foil":_read(accent,panel,3.0),
		"title_gold":Color("#D6A846"),"display_font":typography,"number_font":_tnum,
		"body_font":_base_body,"emphasis_font":_base_emphasis,"layout":signature[0],"pattern":signature[1],
		"cut":signature[2],"sides":signature[3],"signature":"/".join(signature.slice(0,3)) + "/"+str(signature[3])}
	_scopes_built += 1
	if _scopes.size()>=MAX_CACHED:
		var oldest = _scopes.keys()[0]
		_scopes.erase(oldest)
		_themes.erase(oldest)
	_scopes[ck] = s
	return s

## A replay may switch both bout and world without a route change; callers supply the active world.
## Missing/archived contests get a neutral arena rather than inheriting the previous league.
static func scope_for_bout(w:GameWorld,bout_id:int,arena:bool=true) -> Dictionary:
	if w!=null:
		var b:=w.bout(bout_id)
		if b!=null:
			var ev:=w.event(b.event_id)
			if ev!=null: return scope(Promotions.identity(w,ev),arena)
	return scope({},arena)

static func _box(bg:Color, stroke:Color, width:int=0, cut:String="rule", fill:bool=true) -> StyleBoxFlat:
	var key := "%s/%s/%d/%s/%s" % [bg.to_html(),stroke.to_html(),width,cut,str(fill)]
	if _boxes.has(key): return _boxes[key]
	var b:= StyleBoxFlat.new()
	b.bg_color=bg; b.draw_center=fill; b.border_color=stroke
	b.content_margin_left=16; b.content_margin_right=16; b.content_margin_top=8; b.content_margin_bottom=8
	b.set_border_width_all(width)
	if width>0 and fill:
		match cut:
			"rule": b.border_width_left=0;b.border_width_right=0;b.border_width_top=0
			"split": b.border_width_left=4;b.border_width_right=0;b.border_width_top=0
			"notch": b.border_width_left=4; b.border_width_right=4;b.border_width_top=0
			"double": b.border_width_top=2;b.border_width_bottom=2;b.border_width_left=0;b.border_width_right=0
			"cut": b.corner_radius_top_right=5;b.corner_radius_bottom_left=5
			"rail": b.border_width_left=3;b.border_width_top=0;b.border_width_bottom=0;b.border_width_right=0
	if _boxes.size()>=512: _boxes.erase(_boxes.keys()[0])
	_boxes[key]=b
	return b

## Computed once per treatment per theme, not once per widget class. Selected tabs use
## ink + fill + heavy rail, so selection still reads without color.
static func _button_profile(s:Dictionary,treatment:String) -> Dictionary:
	var primary:=treatment=="primary"
	var bg:Color=s.accent if primary else s.surface
	var ink:Color=s.on_accent if primary else _read(s.ink,bg)
	var opposite:=_fg(bg)
	var styles:Dictionary={}
	var colors:Dictionary={}
	for state_name:String in ["normal","hover","pressed","hover_pressed","disabled"]:
		var state_bg:=bg
		var state_fg:=ink
		var edge:=str(s.cut)
		match state_name:
			"hover": state_bg=bg.lerp(opposite,.10)
			"pressed","hover_pressed":
				if treatment=="tab":
					state_bg=s.accent;state_fg=s.on_accent;edge="split"
				else: state_bg=bg.lerp(opposite,.22)
			"disabled": state_bg=s.paper.lerp(s.ink,.11);state_fg=s.muted
		styles[state_name]=_box(state_bg,_read(s.rule,state_bg,1.8),1,edge)
		var tkey: String = {"normal":"font_color","hover":"font_hover_color","pressed":"font_pressed_color","hover_pressed":"font_hover_pressed_color","disabled":"font_disabled_color"}[state_name]
		colors[tkey]=_read(state_fg,state_bg)
	styles["focus"]=_box(Color.TRANSPARENT,_fg(bg),3,"frame",false)
	colors["font_focus_color"]=ink
	return {"styles":styles,"colors":colors}

static func theme_for(s:Dictionary) -> Theme:
	var ck:String=s.cache_key
	if _themes.has(ck): return _themes[ck]
	if s.dark and _dark_project==null: _dark_project=load("res://assets/theme/dark_theme.tres")
	var source: Theme = _dark_project if s.dark else ThemeDB.get_project_theme()
	var t: Theme = source.duplicate(false) if source != null else Theme.new()
	# Shallow copy retains fallback/complex controls; never mutate a shared StyleBox.
	t.default_font=s.body_font
	for vart:String in ["Label","Title","Display","Screen","Section","H2","H3","Caps","Kicker","Meta","Muted","Small","Score","Stat","StatBig","Mono"]:
		if vart!="Label": t.set_type_variation(vart,&"Label")
		t.set_color(&"font_color",vart,s.muted if vart in ["Meta","Muted","Kicker"] else s.ink)
		if vart in ["Title","Display","Screen","Section","H2"]: t.set_font(&"font",vart,s.display_font)
		elif vart in ["Stat","StatBig","Mono","Score"]: t.set_font(&"font",vart,s.number_font)
	var profiles:Dictionary={}
	for tr:String in ["primary","tab","secondary"]: profiles[tr]=_button_profile(s,tr)
	for vart:String in ["Button","PrimaryButton","InkButton","ChipButton","TabButton","SegmentButton","GhostButton","TextButton"]:
		if vart!="Button": t.set_type_variation(vart,&"Button")
		var tr: String="primary" if vart in ["PrimaryButton","InkButton"] else ("tab" if vart in ["ChipButton","TabButton","SegmentButton"] else "secondary")
		var prof: Dictionary=profiles[tr]
		for st:String in prof.styles: t.set_stylebox(st,vart,prof.styles[st])
		for st:String in prof.colors: t.set_color(st,vart,prof.colors[st])
		t.set_font(&"font",vart,s.emphasis_font)
	for vart:String in ["Card","CardFlat","CardInset","RowPanel","Sheet","Popover","Dialog"]:
		t.set_type_variation(vart,&"PanelContainer")
		t.set_stylebox(&"panel",vart,_box(s.surface,s.rule,1,s.cut))
	t.set_color(&"font_color",&"LineEdit",s.ink)
	t.set_color(&"font_placeholder_color",&"LineEdit",s.muted)
	t.set_stylebox(&"normal",&"LineEdit",_box(s.surface,s.rule,1,"frame"))
	t.set_stylebox(&"focus",&"LineEdit",_box(Color.TRANSPARENT,s.accent_text,3,"frame",false))
	if _themes.size()>=MAX_CACHED: _themes.erase(_themes.keys()[0])
	_themes_built+=1; _themes[ck]=t
	return t
static func apply_scope(root:Control,s:Dictionary) -> void:
	root.theme=theme_for(s)
	root.set_meta(&"cp_studio_scope",s.id)
static func _label(parent:Control,text_:String,face:Font,fg:Color,px:int) -> Label:
	var l:=Label.new();l.text=text_;l.add_theme_font_override(&"font",face)
	l.add_theme_font_size_override(&"font_size",px);l.add_theme_color_override(&"font_color",fg)
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l);return l
static func header(parent:Control,s:Dictionary,kicker:String,title:String,subtitle:String="") -> VBoxContainer:
	var box:=VBoxContainer.new();box.name="StudioHeader";box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation",5);parent.add_child(box)
	var strip:=PrintMark.new();strip.paper=s.panel;strip.ink=s.on_panel;strip.foil=s.foil
	strip.pattern=s.pattern;strip.sides=s.sides
	var line:=ColorRect.new();line.color=s.rule;line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y=2
	match str(s.layout):
		"ladder","rail","slant": box.add_child(strip)
		_: pass
	var eye:Label
	if kicker!="": eye=_label(box,kicker,s.emphasis_font,s.accent_text,19);eye.uppercase=true
	var h:=_label(box,title,s.display_font,s.ink,42 if s.layout!="rail" else 38)
	match str(s.layout):
		"seal": h.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;box.add_child(strip)
		"ticket","split": box.add_child(strip);strip.custom_minimum_size.y=24
		"mast": box.add_child(strip);strip.custom_minimum_size.y=14
	if eye!=null and s.layout=="seal": eye.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if subtitle!="": _label(box,subtitle,s.body_font,s.muted,22)
	box.add_child(line)
	return box
static func badge(parent:Control,s:Dictionary,text_:String,role:String="neutral") -> Label:
	var bg:Color=s.surface
	match role:
		"title","belt","champion":bg=s.title_gold
		"red_corner":bg=Color("#A3202C")
		"blue_corner":bg=Color("#214D93")
		"gain":bg=Color("#185537")
		"loss":bg=Color("#76282C")
	var l:=_label(parent,text_,s.emphasis_font,_fg(bg),19)
	l.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	l.add_theme_stylebox_override(&"normal",_box(bg,s.rule,1,s.cut))
	return l
static func button(parent:Control,s:Dictionary,text_:String,cb:Callable,role:String="primary") -> Button:
	var b:=Button.new();b.text=text_;b.theme_type_variation=&"PrimaryButton" if role=="primary" else &"GhostButton"
	b.theme=theme_for(s);b.focus_mode=Control.FOCUS_ALL;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.custom_minimum_size.y=72;b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	b.disabled=role=="disabled" or not cb.is_valid()
	if cb.is_valid(): b.pressed.connect(cb)
	parent.add_child(b);return b
static func number(label:Label,s:Dictionary) -> void:
	label.add_theme_font_override(&"font",s.number_font)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
static func state(parent:Control,s:Dictionary,kind:String,title:String,detail:String="") -> VBoxContainer:
	var b:=VBoxContainer.new();b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.name="StudioState";parent.add_child(b)
	b.add_theme_constant_override(&"separation",6)
	var col:Color=s.muted if kind!="error" else _read(Color("#A12B36"),s.paper)
	var mark:=ColorRect.new();mark.color=col;mark.custom_minimum_size=Vector2(32 if kind=="empty" else 64,3)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE;mark.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN;b.add_child(mark)
	_label(b,title,s.emphasis_font,s.ink,24)
	if detail!="": _label(b,detail,s.body_font,s.muted,21)
	return b
static func cache_stats() -> Dictionary:
	return {"scopes":_scopes.size(),"themes":_themes.size(),"boxes":_boxes.size(),"scope_builds":_scopes_built,"theme_builds":_themes_built}

## Safe additional primitives. Fiscal/actions/ticks always belong to the caller.
static func tab(parent:Control,s:Dictionary,text_:String,active:bool,cb:Callable) -> Button:
	var b:=button(parent,s,text_,cb,"primary" if active else "secondary")
	b.toggle_mode=true;b.button_pressed=active
	return b
static func card(parent:Control,s:Dictionary) -> VBoxContainer:
	var frame:=PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel",_box(s.surface,s.rule,1,s.cut));frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation",8);frame.add_child(body)
	return body
static func gauge(parent:Control,s:Dictionary,label_text:String,value:float,maximum:float,readout:String) -> VBoxContainer:
	var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(body)
	var row:=HBoxContainer.new();body.add_child(row)
	_label(row,label_text,s.body_font,s.ink,22)
	var l:=_label(row,readout,s.number_font,s.ink,22);number(l,s);l.size_flags_horizontal=Control.SIZE_SHRINK_END
	var bar:=ProgressBar.new();bar.show_percentage=false;bar.custom_minimum_size.y=7;bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	# Non-comparable / missing is not an invented zero. Caller prints its own explanatory readout.
	bar.visible=maximum>0.0 and is_finite(maximum) and is_finite(value)
	if bar.visible:
		bar.max_value=maximum;bar.step=0;bar.value=clampf(value,0,maximum)
	var back:=StyleBoxFlat.new();back.bg_color=s.rule
	var fill:=StyleBoxFlat.new();fill.bg_color=_read(s.accent,s.paper,3.0)
	bar.add_theme_stylebox_override(&"background",back);bar.add_theme_stylebox_override(&"fill",fill);body.add_child(bar)
	return body
static func compare(parent:Control,s:Dictionary,caption:String,left:float,right:float,limit:float,left_text:String,right_text:String) -> Control:
	var body:=card(parent,s);_label(body,caption,s.emphasis_font,s.ink,24)
	gauge(body,s,I18n.t("Corner vermelho"),left,limit,left_text)
	gauge(body,s,I18n.t("Corner azul"),right,limit,right_text)
	return body
static func confirmation(parent:Control,s:Dictionary,title:String,detail:String,accept:String,cancel:String,cb:Callable) -> ConfirmationDialog:
	# Native AcceptDialog traps focus, accepts Escape and restores the original focus owner.
	var dlg:=ConfirmationDialog.new();dlg.title=title;dlg.dialog_text=detail;dlg.ok_button_text=accept;dlg.cancel_button_text=cancel
	dlg.theme=theme_for(s);dlg.transient=true;dlg.exclusive=true;parent.add_child(dlg)
	var origin:=parent.get_viewport().gui_get_focus_owner()
	if cb.is_valid(): dlg.confirmed.connect(cb)
	dlg.visibility_changed.connect(func():
		if not dlg.visible:
			if is_instance_valid(origin):origin.grab_focus.call_deferred()
			dlg.queue_free())
	dlg.popup_centered_clamped(Vector2i(480,230),0.9)
	dlg.get_cancel_button().grab_focus.call_deferred()
	return dlg
