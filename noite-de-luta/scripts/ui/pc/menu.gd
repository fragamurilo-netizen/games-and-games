extends "res://scripts/ui/screens/menu_screen.gd"
## No PC, trocar o modo também troca o cartaz, a chamada e o destino da ação principal.
## A carreira e as capas instaladas continuam usando as rotas do menu compartilhado.
const Duel := preload("res://scripts/systems/distance_duel.gd")
const INK := Color("#090B10")
var _modes: Array[Dictionary] = []
var _backdrop: Control
var _preview: Control
var _play: Button
var _heading: Label
var _summary: Label
var _category: Label
var _active := -1
var _fade_in: Tween
var _short := false
var _arrows: HBoxContainer


func refresh() -> void:
	if UILayout.viewport.x < 1120 or UILayout.viewport.x < UILayout.viewport.y * 1.21:
		_modes.clear()
		super.refresh()
		return
	var root := reset()
	root.add_theme_constant_override(&"separation", 0)
	var save := _slot()
	_modes.clear()
	_entries.clear()
	_active = -1
	if not save.is_empty():
		_add_mode(4, I18n.t("Continuar"), _save_role(save), String(save.get("team","")) + "   /   " + GameWorld.week_short(int(save.get("week",0))), _open_slot.bind(GameManager.slot))
	_add_mode(3, I18n.t("Luta rápida"), I18n.t("Exibição"), I18n.t("Escolha os atletas, as regras e o seu córner."), UIManager.push.bind("quick_fight"))
	_add_mode(0, I18n.t("Carreira MMA" if save.is_empty() else "Nova carreira"), I18n.t("Carreira"), I18n.t("Atleta") + "    /    " + I18n.t("Empresário") + "    /    " + I18n.t("Presidente"), _new)
	_add_mode(1, I18n.t("Noite de lutas"), "CagePulse TV", I18n.t("Monte o card e acompanhe cada luta."), UIManager.push.bind("fight_night"))
	_add_mode(2, I18n.t("Boxe"), I18n.t("Ringue"), I18n.t("Entre no ringue e dispute o cinturão."), UIManager.push.bind("boxing"))
	_selected = clampi(_selected, 0, _modes.size()-1)
	_short = UILayout.viewport.y < 820
	var gutter := roundi(UILayout.viewport.x * .047)
	var canvas := Control.new()
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.clip_contents = true
	canvas.custom_minimum_size.y = 580
	root.add_child(canvas)
	_backdrop = Control.new()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(_backdrop)
	var layout := UIKit.vbox(0)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(layout)
	var head := _masthead(gutter, UILayout.viewport.x < (1480 if save else 1250),save) as PanelContainer
	head.add_theme_stylebox_override(&"panel",Kit.surface(Color.TRANSPARENT))
	layout.add_child(head)
	layout.add_child(UIKit.margin(Kit.strip(Color("#FFFFFF28")),gutter,0,gutter,0))
	var stage := Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(stage)
	var callout := UIKit.vbox(8 if _short else 13)
	stage.add_child(callout)
	_preview = callout
	var tag := UIKit.hbox(16)
	var bars := Control.new()
	bars.custom_minimum_size = Vector2(36,20)
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bars.draw.connect(func():
		for i in 3:
			var x := float(i * 11)
			bars.draw_colored_polygon(PackedVector2Array([Vector2(x,20),Vector2(x+7,20),Vector2(x+14,0),Vector2(x+7,0)]),Kit.RED))
	tag.add_child(bars)
	_category = Kit.line("",21,Color("#F4F4F7"),false,3)
	tag.add_child(_category)
	callout.add_child(tag)
	_heading = Kit.line("",100)
	_heading.clip_text = true
	_heading.add_theme_font_override("font",Fonts.display())
	_heading.resized.connect(_size_title)
	callout.add_child(_heading)
	_summary = Kit.fitted("",25,Color("#E3E4EC"),false)
	callout.add_child(_summary)
	callout.add_child(UIKit.gap(10 if _short else 20))
	var actions := UIKit.hbox(14)
	_play = Front.launch(I18n.t("Jogar agora"),_activate)
	_play.name = "PCDefault"
	actions.add_child(_play)
	var demo := Kit.text_button(I18n.t("Lessa × Brook"),_demo,"play",23)
	demo.tooltip_text = I18n.t("Demonstração")
	demo.add_theme_color_override("font_color",Color.WHITE)
	actions.add_child(demo)
	callout.add_child(actions)
	_arrows = UIKit.hbox(10)
	for d: int in [-1,1]:
		_arrows.add_child(Front.arrow(d, _cycle_art.bind(d)))
	stage.add_child(_arrows)
	var place := func():
		if not is_instance_valid(callout):
			return
		callout.size = Vector2(minf(848.,stage.size.x*.455),callout.get_combined_minimum_size().y)
		callout.position = Vector2(gutter,maxf(0., (stage.size.y-callout.size.y)*.49))
		_arrows.reset_size()
		_arrows.position = stage.size - _arrows.size - Vector2(gutter,27)
	stage.resized.connect(place)
	callout.minimum_size_changed.connect(place)
	place.call_deferred()
	var rail := UIKit.hbox(15)
	for i in _modes.size():
		var button := _tile(i)
		rail.add_child(button)
		_track(button)
		button.focus_entered.connect(_show.bind(i))
		button.mouse_entered.connect(_hover.bind(i))
	layout.add_child(UIKit.margin(rail,gutter,2,gutter,20))
	root.add_child(_footline(gutter,false))
	for i in _entries.size():
		var b := _entries[i]
		if i > 0:
			b.focus_neighbor_left = b.get_path_to(_entries[i-1])
			b.focus_neighbor_top = b.focus_neighbor_left
		if i+1 < _entries.size():
			b.focus_neighbor_right = b.get_path_to(_entries[i+1])
			b.focus_neighbor_bottom = b.focus_neighbor_right
	_entries[0].focus_neighbor_top = _entries[0].get_path_to(_play)
	_play.focus_neighbor_bottom = _play.get_path_to(_entries[_selected])
	_show(_selected)
	_fit_height.call_deferred()
	_focus_item.call_deferred()


func _add_mode(art: int, title: String, category: String, desc: String, action: Callable) -> void:
	_modes.append({"art":art,"title":title,"category":category,"desc":desc,"action":action})


func _size_title() -> void:
	if _heading.size.x < 10.:
		return
	var px := clampi(int(UILayout.viewport.y*.145),80,162)
	while px > 24 and Fonts.display().get_string_size(_heading.text,0,-1,px).x > _heading.size.x-10:
		px -= 2
	if _heading.get_theme_font_size("font_size") != px:
		_heading.add_theme_font_size_override("font_size",px)


func _activate() -> void:
	_modes[_active].action.call()


func _demo() -> void:
	var w := Duel.create()
	var bout: Bout = w.bouts.values()[0]
	var view := "2d" if AppSettings.no_rigs else AppSettings.fight_view
	UIManager.push("fight", {"exhibition":w,"bout":bout.id,"spectator":true,
		"control":-1,"view":view,"distance_duel":true})


func _hover(i:int) -> void:
	if UIManager.current() == self and not UIManager.has_modal() and _entries[i].is_visible_in_tree():
		_entries[i].grab_focus()
		_show(i)


func _show(i: int) -> void:
	if _active == i or i >= _modes.size():
		return
	var old := _active
	_active = i
	_selected = i
	var m := _modes[i]
	_heading.text = String(m.title).to_upper()
	_size_title()
	_category.text = String(m.category).to_upper()
	_summary.text = m.desc
	_play.text = I18n.t("Continuar" if m.art == 4 else "Jogar agora").to_upper()
	_play.accessibility_name = m.title
	_play.focus_neighbor_bottom = _play.get_path_to(_entries[i])
	_arrows.visible = m.art in [3,4]
	_paint(m.art)
	for b in _entries:
		b.queue_redraw()
	if _fade_in != null:
		_fade_in.kill()
	_preview.modulate.a = 1.
	if old >= 0 and Anim.on():
		_fade_in = create_tween()
		_fade_in.tween_property(_preview,"modulate:a",1.,.18).from(.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _cycle_art(direction:int) -> void:
	_cover = posmod(_cover + direction, COVERS.size()+1 if AppSettings.world_real else 2)
	_paint(_modes[_active].art)


func _paint(idx: int) -> void:
	UIKit.clear(_backdrop)
	if idx in [3,4] and _cover > 0:
		_poster(_backdrop,false)
	else:
		var host := Control.new()
		host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backdrop.add_child(host)
		var art := _art(idx)
		host.draw.connect(func():
			var s := host.size
			if s.x < 2 or s.y < 2:
				return
			var dest := Rect2(Vector2.ZERO,s)
			if idx < 3:
				dest.position.x = s.x * .24
				dest.size.x *= .76
			host.draw_rect(Rect2(Vector2.ZERO,s),INK)
			_photo(host,art,dest,idx)
			var width := .74 if idx < 3 else .56
			_shade(host,Rect2(0,0,s.x*.29,s.y),INK,INK,false)
			_shade(host,Rect2(s.x*.29,0,s.x*(width-.29),s.y),INK,Color(INK,0),false))
	var glass := Control.new()
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(glass)
	glass.draw.connect(func():
		var s := glass.size
		_shade(glass,Rect2(0,0,s.x,s.y*.24),Color("#07090EDB"),Color(INK,0), true)
		_shade(glass,Rect2(0,s.y*.52,s.x,s.y*.48),Color(INK,0),INK,true))


static func _shade(host:Control, r:Rect2, a:Color, b:Color, vertical:bool) -> void:
	if not r.has_area():
		return
	host.draw_polygon(PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]),
		PackedColorArray([a,a,b,b] if vertical else [a,b,b,a]))


static func _art(idx:int) -> Texture2D:
	if idx == 4:
		return load("res://assets/ui/menu/arena.png")
	return load(Front.COVER if idx == 3 else Front.STRIPS)


static func _photo(host:Control, art:Texture2D, dest:Rect2, idx:int) -> void:
	var src := Rect2(Vector2.ZERO,art.get_size())
	if idx < 3:
		var h := src.size.y/3.
		src = Rect2(0,h*idx+4,src.size.x,h-8)
	var crop := dest.size / maxf(dest.size.x/src.size.x,dest.size.y/src.size.y)
	var pos := Vector2(.5,.24) if idx >= 3 else Vector2([.68,.23,.76][idx],.38)
	host.draw_texture_rect_region(art,dest,Rect2(src.position+(src.size-crop)*pos,crop))


func _tile(i:int) -> Button:
	var m := _modes[i]
	var b := Kit.button("",m.action)
	b.accessibility_name = m.title
	b.size_flags_horizontal = Kit.WIDE
	b.custom_minimum_size.y = clampf(UILayout.viewport.y*.187,120.,242.)
	var tex := _art(m.art)
	var text := String(m.title).to_upper()
	var font := Fonts.display()
	b.draw.connect(func():
		var s := b.size
		var r := Rect2(Vector2.ZERO,s)
		if not r.has_area():
			return
		var chosen := i == _active
		_photo(b,tex,r,m.art)
		_shade(b,r,Color("#080B1055") if not chosen else Color("#080B1000"),Color("#07090EF6"),true)
		var px := clampi(int(s.x*.111),24,44)
		while px > 16 and font.get_string_size(text,0,-1,px).x > s.x-58:
			px -= 1
		b.draw_string(font,Vector2(19,s.y-22),text,0,s.x-36,px,Color.WHITE if chosen else Color("#D9DCE5"))
		if chosen:
			b.draw_rect(r,Color.WHITE if b.has_focus() else Kit.RED,false,3.)
			b.draw_rect(Rect2(0,s.y-7,s.x,7),Kit.RED)
		else:
			b.draw_rect(r,Color("#FFFFFF30"),false,1.))
	return b
