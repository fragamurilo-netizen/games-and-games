extends VBoxContainer
const Board := preload("res://scripts/ui/components/corner_board.gd")
## Programa de exibição fora da carreira. Os dados da ficha, o retrato e o
## combate nascem da mesma dupla. Cada exibição começa com um mundo próprio.
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const Duel := preload("res://scripts/systems/distance_duel.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Photo := preload("res://scripts/ui/components/combate_photo.gd")
const SHOWS := [
	["M77",0,412,"BRA","USA","kickboxing","wrestling",3],
	["F57",1,7301,"JPN","FRA","judo","boxe",3],
	["M93",2,2811,"USA","BRA","boxe","muay_thai",5]
]
var _previews: Array[GameWorld] = []
var _vertical := false
var _selection := 0
var _choices: Array[Button] = []
var _stage: PanelContainer
var _save_index: Callable


static func fighters(i: int) -> GameWorld:
	if i == 0:
		return Duel.create()
	var match_up: Array = SHOWS[i]
	var w := Night.create(match_up[1],1,match_up[2])
	var pair: Array[Fighter] = []
	for n in 2:
		var f := FighterGenerator.make(w,match_up[0],79.,26+n*3,false,match_up[3+n])
		f.base = match_up[5+n]
		VisualIdentity.sync(f)
		pair.append(f)
	Night.replace_pair(w,w.bouts.values()[0],pair,match_up[7])
	return w


static func play(i: int,side := -1) -> void:
	var w := fighters(i)
	var bout: Bout = w.bouts.values()[0]
	var view := "2d" if AppSettings.no_rigs else AppSettings.fight_view
	UIManager.push("fight", {"exhibition":w,"bout":bout.id,"spectator":true,
		"control":side,"view":view,"distance_duel":i == 0,"city":SHOWS[i][1]})


func setup(vertical: bool, current: int, save_index: Callable) -> Control:
	_vertical = vertical
	_save_index = save_index
	size_flags_vertical = Kit.WIDE
	add_theme_constant_override("separation",12)
	var bar := UIKit.hbox(8)
	bar.add_child(Kit.fitted(I18n.t("Exibição").to_upper(),27))
	if not vertical:
		bar.add_child(Kit.line("CAGEPULSE  TV",22,Kit.MUTED,false,1))
	var coach := Kit.button(I18n.t("Córner"),_coach,"tactics")
	coach.name = "Comandar"
	bar.add_child(coach)
	var gym := Kit.button(I18n.t("Técnicas"), func(): UIManager.push("tecnicas", {"show":_selection}), "", true)
	gym.name = "Tecnicas"
	bar.add_child(gym)
	add_child(bar)
	_stage = PanelContainer.new()
	_stage.add_theme_stylebox_override(&"panel",Kit.surface(Kit.PANEL))
	_stage.size_flags_vertical = Kit.WIDE
	add_child(_stage)
	var buttons: BoxContainer = UIKit.vbox(6) if vertical else UIKit.hbox(9)
	for i in SHOWS.size():
		var w := fighters(i)
		_previews.append(w)
		var b: Bout = w.bouts.values()[0]
		var title := w.fighter(b.a).short_name()+"   ×   "+w.fighter(b.b).short_name()
		var item := Kit.button("",_show.bind(i))
		item.accessibility_name = title
		item.name = "Duelo%d" % i
		item.toggle_mode = true
		item.size_flags_horizontal = Kit.WIDE
		item.custom_minimum_size.y = 80 if vertical else 101
		item.add_theme_stylebox_override("pressed",Kit.surface(Color("#2A2C33")))
		var labels := UIKit.vbox(0)
		labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(labels)
		labels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		labels.offset_left = 20
		labels.offset_right = -20
		labels.alignment = BoxContainer.ALIGNMENT_CENTER
		labels.add_child(Kit.fitted((w.event(b.event_id).city+"   /   "+Matchmaker.division_short(b.division)).to_upper(),18,Kit.MUTED,false))
		labels.add_child(Kit.fitted(title.to_upper(),30))
		item.draw.connect(func():
			if item.button_pressed:
				item.draw_rect(Rect2(0,0,6,item.size.y),Kit.RED))
		buttons.add_child(item)
		_choices.append(item)
	add_child(buttons)
	_show(current)
	return self


func _coach() -> void:
	var i := _selection
	var w := fighters(i)
	var b: Bout = w.bouts.values()[0]
	Board.new().open([w.fighter(b.a),w.fighter(b.b)],b.rounds,func(side: int, draft: Dictionary):
		UIManager.push("fight", {"exhibition":w,"bout":b.id,"coach":side,"book":draft,
			"control":-1,"view":"2d" if AppSettings.no_rigs else AppSettings.fight_view,
			"distance_duel":i==0,"city":SHOWS[i][1]}))


func _show(i: int) -> void:
	_selection = i
	_save_index.call(i)
	for j in _choices.size():
		_choices[j].set_pressed_no_signal(j == i)
		_choices[j].queue_redraw()
	UIKit.clear(_stage)
	var w := _previews[i]
	var b: Bout = w.bouts.values()[0]
	var red := w.fighter(b.a)
	var blue := w.fighter(b.b)
	var split: BoxContainer = UIKit.vbox(0) if _vertical else UIKit.hbox(0)
	_stage.add_child(split)
	var photo := Photo.new().compose(w,[red,blue],Photo.ARENA,260,true)
	photo.size_flags_vertical = Kit.WIDE
	photo.size_flags_horizontal = Kit.WIDE
	photo.size_flags_stretch_ratio = 1.18
	split.add_child(photo)
	Kit.gradient(photo,Color("#0A0B0C00"),Color("#0A0B0CEF"),false)
	(photo.get_child(-1) as Control).anchor_top = 0.56
	var names := UIKit.hbox(12)
	photo.add_child(names)
	names.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	names.offset_bottom = -16
	names.offset_top = -83
	names.offset_left = 17
	names.offset_right = -17
	for f: Fighter in [red,blue]:
		if f == blue:
			names.add_child(Kit.line("VS",30))
		var label := Kit.fitted(f.display_name().to_upper(),43)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		names.add_child(label)
	var stats := UIKit.vbox(5 if _vertical else 12)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	var pad := 17 if _vertical else 24
	var margin := UIKit.margin(stats,pad,pad,pad,pad)
	margin.size_flags_horizontal = Kit.WIDE
	split.add_child(margin)
	var header := UIKit.hbox(8)
	header.add_child(UIKit.flag(red.nation,43))
	header.add_child(_cell("%s   /   %d ROUNDS" % [Matchmaker.division_short(b.division),b.rounds],26))
	header.add_child(UIKit.flag(blue.nation,43))
	stats.add_child(header)
	var team := UIKit.hbox(3)
	team.add_child(Kit.strip(Kit.RED,0,5))
	team.add_child(Kit.strip(Color("#327DFF"),0,5))
	for child in team.get_children():
		child.size_flags_horizontal = Kit.WIDE
	stats.add_child(team)
	for row: Array in [[Styles.name(red.base),"Base",Styles.name(blue.base)],[Fmt.height(red.height_cm),"Altura",Fmt.height(blue.height_cm)],[Fmt.height(red.reach_cm),"Envergadura",Fmt.height(blue.reach_cm)]]:
		var pair := UIKit.hbox(0)
		pair.add_child(_cell(row[0],23))
		pair.add_child(_cell(I18n.t(row[1]),19,Kit.MUTED))
		pair.add_child(_cell(row[2],23))
		stats.add_child(pair)
		stats.add_child(Kit.strip(Kit.RULE))
	var watch := Kit.button(I18n.t("Assistir"),play.bind(i,-1),"play",true,26)
	watch.name = "PCDefault"
	watch.custom_minimum_size.y = 62
	stats.add_child(watch)
	if not AppSettings.no_rigs:
		var control := UIKit.hbox(8)
		for side in 2:
			var fighter := red if side == 0 else blue
			var action := Kit.button(I18n.t("Controlar")+" "+fighter.short_name(),play.bind(i,side),"",false,21)
			action.size_flags_horizontal = Kit.WIDE
			action.clip_text = true
			action.custom_minimum_size.y = 59
			action.add_theme_stylebox_override("normal",Kit.surface(Color("#292D35")))
			control.add_child(action)
		stats.add_child(control)


func _cell(text: String, px: int, color := Kit.WHITE) -> Label:
	var label := Kit.fitted(text.to_upper(),px,color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
