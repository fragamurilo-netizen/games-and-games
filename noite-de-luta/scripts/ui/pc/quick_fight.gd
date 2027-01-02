extends "res://scripts/ui/screens/quick_fight_screen.gd"
## Mesa da exibição. Escolha e partida continuam no mesmo objeto de luta rápida.
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")


func setup(p:Dictionary) -> void:
	super.setup(p)
	max_content_width = 1850
	_pose = 2


func refresh() -> void:
	if UILayout.viewport.x < 1170 or not UILayout.is_landscape() or params.has("night"):
		super.refresh()
		return
	var c := reset()
	var short := UILayout.viewport.y < 835
	var gap := 7 if short else 13
	var row := UIKit.hbox(26)
	row.size_flags_vertical = Kit.WIDE
	c.add_child(row)
	var left := UIKit.vbox(gap)
	left.size_flags_horizontal = Kit.WIDE
	left.size_flags_stretch_ratio = 1.72
	row.add_child(left)
	var head := UIKit.hbox(12)
	head.add_child(Kit.fitted(Matchmaker.division_short(_division).to_upper(),36))
	head.add_child(Kit.text_button(I18n.t("Comparar"),comparison,"tactics"))
	head.add_child(Kit.text_button(I18n.t("Duelo de estilos"),_styles,"swap"))
	left.add_child(head)
	var height := clampi(int(UILayout.viewport.y)-410,248,628)
	var studio := FightKit.BoutPortrait.available(_pool,_pair[0],_pair[1])
	if studio:
		var photo := FightKit.faceoff(_pool,_pair[0],_pair[1],height,true,false,false,true,_pose)
		# O estúdio continua com as duas fichas em escala comum. Os nomes
		# são botões para o seletor e dispensam a legenda da versão vertical.
		var stage:Control = photo.get_child(0)
		photo.remove_child(stage)
		photo.free()
		stage.size_flags_vertical = Kit.WIDE
		left.add_child(stage)
	else:
		left.add_child(FightKit.faceoff(_pool,_pair[0],_pair[1],height-60,true,false,false,true,-1))
	var cards := UIKit.hbox(14)
	for i in 2:
		cards.add_child(_athlete(i,short))
	left.add_child(cards)
	if studio:
		left.add_child(UIKit.segment([["0","Pesagem"],["1","Guarda"],["2","Encarada"]],str(_pose),_switch_pose))
	var right := UIKit.vbox(gap)
	var panel := Kit.panel(right,Color("#171A21"),20)
	panel.size_flags_horizontal = Kit.WIDE
	row.add_child(panel)
	right.add_child(Kit.line(I18n.t("Regulamento").to_upper(),32))
	right.add_child(Kit.strip(Kit.RULE))
	var button := PickSheet.button(Matchmaker.division_short(_division)+"   ·   "+Fmt.kg(DataDB.division(_division).limit_kg),func():
		PickSheet.divisions("",_division,_change_division))
	right.add_child(_option("Categoria",button))
	right.add_child(_option("Rounds",UIKit.segment([["1","1"],["3","3"],["5","5"]],str(_rounds),func(k:String): _rounds = int(k))))
	right.add_child(_option("Arena",UIKit.segment([["cage","Grade"],["ring","Ringue"]],"ring" if _ring else "cage",func(k:String):
		_ring = k == "ring"
		refresh())))
	right.add_child(Kit.fitted(I18n.t("Tóquio  ·  Julgamento da luta inteira" if _ring else "São Paulo  ·  Pontos por round"),20,Kit.MUTED,false))
	var profile:Dictionary = Promotions.ELBOW_PROFILES.get(_elbow_profile,{})
	right.add_child(_option("Cotoveladas",PickSheet.button(String(profile.get("name","Regra da arena")),_choose_elbows,not profile.is_empty(),"Cotoveladas")))
	right.add_child(_option("Câmera",preload("res://scripts/ui/components/view_choice.gd").segment(_view,func(k:String): _view = k)))
	right.add_child(Kit.strip(Kit.RULE))
	right.add_child(Kit.line(I18n.t("Controle").to_upper(),24))
	right.add_child(UIKit.segment([["0","Vermelho"],["1","Azul"],["-1","Assistir"]],str(_side),func(k:String): _side = int(k)))
	right.add_child(UIKit.spacer())
	var start := Kit.button(I18n.t("Começar luta"),_start,"play",true,29)
	start.custom_minimum_size.y = 62 if short else 72
	start.name = "PCDefault"
	right.add_child(start)
	if not short:
		right.add_child(Kit.fitted(I18n.t("LB / RB   Atleta     X   Comparar     Y   Pose     Start   Lutar"),19,Kit.MUTED,false))


func _option(title:String, control:Control) -> Control:
	var row := UIKit.hbox(8)
	var label := Kit.fitted(I18n.t(title),22,Color("#E2E4EB"),false)
	label.size_flags_stretch_ratio = .51
	row.add_child(label)
	control.size_flags_horizontal = Kit.WIDE
	row.add_child(control)
	return row


func _athlete(i:int,short:bool) -> Button:
	var f := _pair[i]
	var b := Kit.button("",_select.bind(i))
	b.accessibility_name = f.display_name()
	b.size_flags_horizontal = Kit.WIDE
	b.custom_minimum_size.y = 108 if short else 128
	var box := UIKit.vbox(0)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 22.
	box.offset_right = -18.
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_row := UIKit.hbox(9)
	var flag := UIKit.flag(f.nation,34)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(flag)
	name_row.add_child(Kit.fitted(f.display_name().to_upper(),31))
	name_row.add_child(Kit.line("LB" if i == 0 else "RB",18,CORNERS[i],false))
	box.add_child(name_row)
	box.add_child(Kit.fitted(Styles.short(f.base)+"    /    "+f.stance_name(),21,CORNERS[i],false))
	box.add_child(Kit.fitted(Fmt.height(f.height_cm)+"    ·    "+I18n.t("Alcance %s") % Fmt.height(f.reach_cm),20,Kit.MUTED,false))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child:Control in box.find_children("*","Control",true,false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	b.draw.connect(func(): b.draw_rect(Rect2(0,0,5,b.size.y),CORNERS[i]))
	return b
