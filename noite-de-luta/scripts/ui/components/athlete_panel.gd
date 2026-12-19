extends RefCounted
## Ficha reutilizada na escolha e no início da semana. A foto do ringue é
## estática. A identidade do retrato vem do mesmo save usado na luta.
const Desk := preload("res://scripts/ui/components/editor_ui.gd")
const Art := preload("res://scripts/ui/components/menu_art.gd")


static func organization(w: GameWorld, f: Fighter) -> String:
	if Promotions.on_roster(w, f):
		return Promotions.top_short()
	if Leagues.signed(f):
		return Leagues.name_of(Leagues.org_of(f))
	if not f.is_pro():
		return "Amador"
	return Promotions.circuit_name(Promotions.circuit_of(f))


static func identity(w: GameWorld, f: Fighter) -> Control:
	var bg := Control.new()
	bg.clip_contents = true
	bg.custom_minimum_size.y = 252 if Desk.wide() else 224
	Art.photo(bg, Art.ARENA, Color(0.36,0.39,0.49), Vector2(0.5,0.48))
	bg.draw.connect(func():
		bg.draw_rect(Rect2(0,0,7,bg.size.y), Desk.RED))
	var row := UIKit.hbox(0)
	var profile := UIKit.vbox(1)
	profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := UIKit.hbox(12)
	top.add_child(UIKit.flag(f.nation, 34))
	top.add_child(Desk.line(organization(w,f).to_upper() + "   /   " + w.rank_text(f).to_upper(), 21))
	profile.add_child(top)
	profile.add_child(Desk.line(f.display_name().to_upper(), 45))
	profile.add_child(Desk.line("%s   ·   %d anos" % [Matchmaker.division_name(f.division), w.age_of(f)], 22, Desk.MUTED, false))
	profile.add_child(Desk.line("%s   ·   %s" % [f.style_label(), f.stance_name()], 21, Desk.MUTED, false))
	profile.add_child(Desk.line("%s     /     NÍVEL  %d" % [f.record_text(), f.level()], 27))
	row.add_child(profile)
	var image := FightKit.cutout(w, f, int(bg.custom_minimum_size.y) - 4, false, 1.05)
	image.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(image)
	var margin := UIKit.margin(row, 28, 2, 2, 0)
	bg.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return bg


static func card(host: VBoxContainer, title: String) -> VBoxContainer:
	var box := UIKit.card("Card", 11)
	host.add_child(UIKit.card_panel(box))
	box.add_child(Desk.line(title.to_upper(), 25, UIColors.TEXT))
	return box


static func meter(host: VBoxContainer, title: String, value: float, tint: Color) -> void:
	host.add_child(UIKit.kv(title, "%d%%" % roundi(value)))
	host.add_child(UIKit.bar(value,100,tint,8))


static func skills(host: VBoxContainer, f: Fighter) -> void:
	for group: Array in [["Em pé", ["maos","chutes","potencia","clinch","defesa"]], ["Wrestling", ["queda","def_queda","por_cima"]], ["Jiu-jitsu", ["por_baixo","finalizacao","def_finalizacao"]], ["Físico", ["forca","velocidade","cardio","queixo"]]]:
		var value := f.avg(group[1])
		host.add_child(UIKit.kv(group[0], str(roundi(value))))
		host.add_child(UIKit.bar(value,100,UIColors.attr_color(value),8))
