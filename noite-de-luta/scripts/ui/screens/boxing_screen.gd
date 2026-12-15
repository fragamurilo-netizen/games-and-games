extends BaseScreen
## Circuito independente. O menu de MMA pode continuar com uma carreira carregada.
const League = preload("res://scripts/systems/boxing_world.gd")
const GOLD := Color("#EAC17B")
const RED := Color("#FF5260")
const BLUE := Color("#78ABFF")
const MUTED := Color("#AEB7C6")
const TABS := [["camp","Carreira"],["ranking","Ranking"],["tv","CagePulse TV"]]
const METHOD := {"KO":"Nocaute", "TKO":"Nocaute técnico", "DD":"Decisão dividida", "DU":"Decisão unânime", "DM":"Decisão majoritária", "EMP":"Empate"}
var league := League.new()
var tab := "choose"
var group := 2
var pick := 10
var opp := 0
var focus := "manoplas"
var chosen := 0
var opponent := 1
var distance := 6
var _first := true
var _dirty := false
var _new_seed := 0
var _write_path := League.PATH
var _backup_warning := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	max_content_width = 850
	intro_enabled = false
	_write_path = p.get("path", League.PATH)
	_new_seed = int(p.get("seed", int(Time.get_unix_time_from_system()) % 2147483647))
	if league.restore(_write_path):
		group = league.div_of(league.player)
		tab = "camp"
		_backup_warning = league.loaded_backup
	else:
		league.generate(_new_seed)
		_backup_warning = FileAccess.file_exists(_write_path)


func on_show() -> void:
	if not _first and tab == "camp":
		opp = 0
	_first = false
	refresh()
	if _backup_warning:
		_backup_warning = false
		UIManager.toast("Cópia de segurança recuperada." if league.player else "O arquivo do boxe não pôde ser aberto.")


func _navigate(to: String) -> void:
	tab = to
	if tab in ["camp","ranking"] and league.player:
		group = league.div_of(league.player)
	scroll().scroll_vertical = 0
	refresh()


func _save() -> bool:
	_dirty = not league.save(_write_path)
	if _dirty:
		UIManager.info("Falha ao salvar", "Libere espaço e salve de novo antes de sair do boxe.")
	return not _dirty


func _exit_boxing() -> void:
	if _dirty and not _save():
		return
	UIManager.back()


static func heading(c: VBoxContainer, back: Callable, caption: String, gear: Callable = Callable()) -> void:
	var h := UIKit.hbox(12)
	h.add_child(UIKit.icon_button("back", back, "Voltar"))
	var title := UIKit.colored("BOXE", Color.WHITE, "Screen")
	title.add_theme_font_override(&"font", BrandLogo.font(900, 72))
	h.add_child(title)
	var note := _text(caption, "Meta", GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	h.add_child(note)
	if gear.is_valid():
		h.add_child(UIKit.icon_button("gear", gear, "Opções do boxe"))
	c.add_child(h)


static func _text(value: String, kind := "Small", tint := Color.WHITE, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var tag := UIKit.fit_font(UIKit.colored(value, tint, kind), 16)
	tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.horizontal_alignment = alignment
	return tag


static func ribbon(c: VBoxContainer, left: String, right: String, tint := GOLD) -> void:
	var h := UIKit.hbox(8)
	h.add_child(_text(left.to_upper(), "Meta", tint))
	h.add_child(_text(right, "Meta", MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
	c.add_child(h)


static func div_name(d: int) -> String:
	var spec: Array = League.DIVISIONS[d]
	return String(spec[1]) + ("   •   %.2f kg" % spec[2] if spec[2] > 0 else "   •   +90,72 kg")


static func style(f: Fighter) -> String:
	return League.STYLES[f.look.bx_style]


static func _face(w: GameWorld, f: Fighter, px: int) -> Portrait:
	var face := Portrait.new()
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	face.setup({"seed":f.face_seed, "eth":f.eth, "look":f.look, "age":w.age_of(f)}, px)
	return face


static func _fighter_name(f: Fighter, flag_size := 31) -> HBoxContainer:
	var h := UIKit.hbox(10)
	var flag := UIKit.flag(f.nation, flag_size)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(flag)
	h.add_child(_text(f.display_name(),"Section"))
	return h


static func _tile(w: GameWorld, f: Fighter, px: int, label: String, color: Color) -> VBoxContainer:
	var panel := UIKit.vbox(4)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(_text(label, "Meta", color, HORIZONTAL_ALIGNMENT_CENTER))
	panel.add_child(_face(w, f, px))
	panel.add_child(_text(f.last, "Section", Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	panel.add_child(_text(f.record_text() + "  •  %d KO" % f.record.ko_w, "Small", MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	return panel


static func faceoff(c: VBoxContainer, w: GameWorld, red: Fighter, blue: Fighter, width: float) -> void:
	var row := UIKit.hbox(6)
	var px := clampi(int(width * 0.36), 96, 226)
	row.add_child(_tile(w,red,px,style(red).to_upper(),RED))
	row.add_child(UIKit.colored("VS", GOLD, "Section"))
	row.add_child(_tile(w,blue,px,style(blue).to_upper(),BLUE))
	c.add_child(row)


func _hero(c: VBoxContainer, f: Fighter) -> void:
	c.add_child(UIKit.ink_card(func(box: VBoxContainer):
		var line := UIKit.hbox(16)
		line.add_child(_face(league.w, f, clampi(int(content_width() * 0.33),112,232)))
		var info := UIKit.vbox(3)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(_text("CAMPEÃO" if league.rank_of(f.id) == 0 and not f.is_female() else ("CAMPEÃ" if league.rank_of(f.id) == 0 else "#%d   •   %s" % [league.rank_of(f.id), style(f).to_upper()]), "Meta", GOLD))
		info.add_child(_fighter_name(f))
		info.add_child(_text(f.record_text() + "   /   %d KO" % f.record.ko_w, "Section"))
		info.add_child(_text("%d anos   •   %s" % [league.w.age_of(f),f.stance_name()], "Meta", MUTED))
		info.add_child(_text("%d cm   •   %d de alcance" % [f.height_cm, f.reach_cm],"Meta", MUTED))
		line.add_child(info)
		box.add_child(line)
		var row := UIKit.hbox(12)
		for k in ["maos","potencia","defesa","cardio"]:
			var meter := UIKit.vbox(4)
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			meter.add_child(_text("%s  %d" % [Fighter.ATTR_NAMES[k].trim_suffix(" em pé"), roundi(f.a(k))],"Meta"))
			meter.add_child(UIKit.bar(f.a(k), 100, GOLD, 6))
			row.add_child(meter)
		box.add_child(row)))


func _division(c: VBoxContainer) -> void:
	var row := UIKit.hbox(8)
	for dir in [-1,1]:
		if dir == 1:
			row.add_child(_text(div_name(group),"Section",Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER))
		var b := UIKit.button("‹" if dir == -1 else "›","ChipButton",func():
			group = posmod(group + dir,League.DIVISIONS.size())
			refresh())
		b.custom_minimum_size = Vector2(64,58)
		b.accessibility_name = "Categoria anterior" if dir == -1 else "Próxima categoria"
		b.add_theme_font_size_override(&"font_size",36)
		row.add_child(b)
	c.add_child(row)


func _row(c: VBoxContainer, f: Fighter, cb: Callable, selected := false, offer: Dictionary = {}) -> void:
	var pos := league.rank_of(f.id)
	var line := UIKit.hbox(11)
	var rank := UIKit.colored("C" if pos == 0 else "%02d" % pos,GOLD if pos == 0 or selected else MUTED, "Section")
	rank.custom_minimum_size.x = 39
	line.add_child(rank)
	line.add_child(_face(league.w,f,65))
	var texts := UIKit.vbox(0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(_fighter_name(f,24))
	texts.add_child(_text("%s  •  %s" % [style(f), f.record_text()],"Meta",MUTED))
	line.add_child(texts)
	if not offer.is_empty():
		var details := UIKit.vbox(0)
		var r := UIKit.colored("%d R" % offer.rounds, GOLD if offer.title else Color.WHITE, "Small")
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		details.add_child(r)
		details.add_child(UIKit.colored(Fmt.money(offer.gross), MUTED, "Meta"))
		line.add_child(details)
	elif f.id == league.player:
		line.add_child(UIKit.kicker("VOCÊ",GOLD))
	else:
		line.add_child(UIKit.colored("%d KO" % f.record.ko_w, MUTED, "Meta"))
	if selected:
		line.add_child(UIKit.icon_rect("check",24,GOLD))
	var press := UIKit.tap_row(line,cb,"CardHighlight" if selected else "RowPanel")
	press.find_child("Tap",true,false).accessibility_name = f.display_name()
	c.add_child(press)


func refresh() -> void:
	var c := reset()
	c.add_theme_constant_override(&"separation", 12)
	var playing := league.player != 0
	var first := "camp" if playing else "choose"
	var back := _exit_boxing if tab == first else _navigate.bind(first)
	heading(c, back, GameWorld.week_short(league.w.week) if playing else "CIRCUITO MUNDIAL", _navigate.bind("settings"))
	if _dirty:
		c.add_child(UIKit.button("Salvar de novo","GhostButton",_save))
	if tab == "settings":
		_options(c)
		return
	c.add_child(UIKit.segment(TABS if playing else [["choose","Carreira"],["ranking","Ranking"],["quick","Exibição"]],tab,_navigate))
	match tab:
		"choose": _choose(c)
		"camp": _camp(c)
		"ranking": _rankings(c)
		"quick": _exhibition(c)
		"tv": _tv(c)


func _choose(c: VBoxContainer) -> void:
	_division(c)
	var list: Array = league.ladder[group]
	var selected := league.w.fighter(list[pick])
	_hero(c, selected)
	ribbon(c, "Escolha seu atleta", "14 por divisão")
	for ix in [10,11,12,13,7,4,1,0,2,3,5,6,8,9]:
		var id: int = list[ix]
		_row(c,league.w.fighter(id),func():
			pick = ix
			refresh()
			scroll_to_top(), ix == pick)
	footer().add_child(UIKit.button("Assumir " + selected.short_name(), "PrimaryButton", _start.bind(selected.id)))


func _start(id: int) -> void:
	league.choose(id)
	if league.player == 0:
		return
	_save()
	_navigate("camp")


func _camp(c: VBoxContainer) -> void:
	var f := league.w.fighter(league.player)
	group = league.div_of(f.id)
	ribbon(c, League.DIVISIONS[group][1], Fmt.money(league.balance))
	_hero(c, f)
	if not league.pending.is_empty():
		var row := league.pending
		ribbon(c, "Luta marcada", GameWorld.fight_date_text(row.week))
		var rival := league.w.fighter(row.b)
		_row(c, rival, _bio.bind(rival),false,row)
		c.add_child(_text("Treino   •   " + League.GYMS[row.focus]))
		var label := "Voltar ao ringue" if not row.plans.is_empty() else "Ir ao ringue"
		footer().add_child(UIKit.button(label,"PrimaryButton",_live.bind(row,"career")))
		return
	var choices := league.options()
	if not choices.has(opp):
		opp = choices[0]
	ribbon(c, "Próximo rival", "Bolsa bruta")
	for id: int in choices:
		_row(c,league.w.fighter(id),func():
			opp = id
			refresh(),id == opp,league.quote(f.id,id))
	var quote := league.quote(f.id,opp)
	var action := "Disputar cinturão" if quote.title else "Preparar luta"
	footer().add_child(UIKit.button(action + "   /   " + league.w.fighter(opp).last,"PrimaryButton", _training))


func _training() -> void:
	var box := UIKit.vbox(14)
	var row := league.quote(league.player, opp)
	ribbon(box, row.venue, GameWorld.fight_date_text(row.week))
	faceoff(box,league.w,league.w.fighter(row.a),league.w.fighter(row.b),content_width()-60)
	ribbon(box,"Cinturão" if row.title else "Bolsa bruta", Fmt.money(row.gross))
	box.add_child(UIKit.section_header("Treino principal"))
	var choices := []
	for key in League.CAMP:
		var attrs: Array = League.CAMP[key]
		choices.append([key,League.GYMS[key],"%s e %s" % [Fighter.ATTR_NAMES[attrs[0]],String(Fighter.ATTR_NAMES[attrs[1]]).to_lower()]])
	box.add_child(UIKit.option_grid(choices,focus,func(k: String):
		focus = k
		UIManager.close_modal()
		_training()))
	box.add_child(UIKit.button("Fechar   •   %d rounds" % row.rounds,"PrimaryButton",func():
		UIManager.close_modal()
		_book()))
	UIManager.show_modal(box,true)


func _book() -> void:
	if not league.book(opp,focus):
		return
	refresh()
	if _save():
		_live(league.pending,"career")


func _bio(f: Fighter) -> void:
	var box := UIKit.vbox(12)
	_hero(box,f)
	ribbon(box,DataDB.nation_name(f.nation), f.city)
	ribbon(box,style(f),"%d defesas de título" % f.title_defenses)
	var list: Array = league.ladder[league.div_of(f.id)]
	chosen = list.find(f.id)
	opponent = 1 if chosen == 0 else 0
	box.add_child(UIKit.button("Luta de exibição", "InkButton",func():
		UIManager.close_modal()
		_navigate("quick")))
	UIManager.show_modal(box,true)


func _rankings(c: VBoxContainer) -> void:
	_division(c)
	for id: int in league.ladder[group]:
		var f := league.w.fighter(id)
		_row(c,f,_bio.bind(f))
	footer().add_child(UIKit.button("Luta de exibição","InkButton",_navigate.bind("quick")))


func _exhibition(c: VBoxContainer) -> void:
	if league.player:
		ribbon(c, "Exibição", "Sem alterar o cartel")
	_division(c)
	var list: Array = league.ladder[group]
	var fa := league.w.fighter(list[chosen])
	var fb := league.w.fighter(list[opponent])
	c.add_child(UIKit.ink_card(func(box: VBoxContainer):
		faceoff(box,league.w,fa,fb,content_width()-40)))
	for i in 2:
		var h := UIKit.hbox(8)
		var f := fa if i == 0 else fb
		var n := _fighter_name(f)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(UIKit.button("Trocar","ChipButton",_swap.bind(i),"swap"))
		c.add_child(h)
	ribbon(c, "Rounds", "2 min" if fa.is_female() else "3 min")
	var lengths := [4,6,8,10] if fa.is_female() else [4,6,8,10,12]
	if not lengths.has(distance):
		distance = 10
	var labels := []
	for n in lengths:
		labels.append([str(n),str(n)])
	c.add_child(UIKit.segment(labels,str(distance),func(k: String): distance = int(k)))
	footer().add_child(UIKit.button("Começar exibição","PrimaryButton",func():
		var row := league.quote(fa.id,fb.id)
		row.rounds = distance
		row.title = false
		row.seed = randi()
		row.red = fa.to_dict()
		row.blue = fb.to_dict()
		row.plans = []
		row.week = league.w.week
		_live(row,"friendly")))


func _swap(side: int) -> void:
	var box := UIKit.vbox(6)
	box.add_child(UIKit.section_header("Canto vermelho" if side == 0 else "Canto azul"))
	for id in league.ladder[group]:
		var ix: int = league.ladder[group].find(id)
		if ix == (opponent if side == 0 else chosen):
			continue
		_row(box,league.w.fighter(id),func():
			if side == 0:
				chosen = ix
			else:
				opponent = ix
			UIManager.close_modal()
			refresh())
	UIManager.show_modal(box,true)


func _tv(c: VBoxContainer) -> void:
	if league.journal.is_empty():
		c.add_child(UIKit.label("Suas lutas e as do circuito ficam aqui após a primeira noite.", "Body", true))
	else:
		for block in [league.journal,league.archive]:
			ribbon(c,"Seu cartel" if block == league.journal else "Última noite mundial","Ver reprise")
			for row: Dictionary in block:
				var info := UIKit.vbox(3)
				var winner := int(row.result.winner)
				ribbon(info, League.DIVISIONS[row.div][1], GameWorld.fight_date_text(row.week), GOLD if row.title else MUTED)
				info.add_child(_text("%s  ×  %s" % [row.red.last,row.blue.last],"Section"))
				var label := "Empate" if winner < 0 else "%s   •   %s   R%d" % [row.red.last if winner == 0 else row.blue.last,row.result.method,row.result.round]
				info.add_child(_text(label, "Small", MUTED))
				var h := UIKit.hbox(12)
				h.add_child(UIKit.icon_rect("play",32,RED))
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				h.add_child(info)
				c.add_child(UIKit.tap_row(h,_live.bind(row,"replay")))
	footer().add_child(UIKit.button("Exibição","InkButton",_navigate.bind("quick")))


func _live(row: Dictionary, mode: String) -> void:
	UIManager.push("boxing_fight",{"league":league,"row":row,"mode":mode,"path":_write_path})



func _options(c: VBoxContainer) -> void:
	c.add_child(UIKit.section_header("Boxe profissional"))
	c.add_child(UIKit.label("Um espaço de carreira separado do MMA. A luta marcada e as instruções de cada round ficam salvas.", "Small",true))
	if league.player:
		c.add_child(UIKit.menu_row("archive","Exportar boxe","Salvar uma cópia .cpb",_file.bind(false)))
	c.add_child(UIKit.menu_row("archive","Importar boxe","Carregar arquivo .cpb",_file.bind(true)))
	c.add_child(UIKit.menu_row("swap","Novo circuito","Sortear outro elenco",func():
		if league.player:
			UIManager.confirm("Novo circuito","A carreira atual será substituída quando você assumir outro atleta. Exporte uma cópia para conservá-la.","Continuar",_reset_boxing)
		else:
			_reset_boxing()))
	c.add_child(UIKit.menu_row("glove","Exibição","Escolher os dois cantos",_navigate.bind("quick")))
	footer().add_child(UIKit.button("Menu inicial","GhostButton",_exit_boxing))


func _reset_boxing() -> void:
	league.generate(randi())
	opp = 0
	pick = 10
	_navigate("choose")


func _file(reading: bool) -> void:
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join("NoiteDeLuta")
	var file := "cagepulse-boxe.cpb"
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var mode := DisplayServer.FILE_DIALOG_MODE_OPEN_FILE if reading else DisplayServer.FILE_DIALOG_MODE_SAVE_FILE
		DisplayServer.file_dialog_show("Importar boxe" if reading else "Exportar boxe",folder,"" if reading else file,false,mode,PackedStringArray(),func(ok:bool, paths:PackedStringArray,_filter:int):
			if ok and not paths.is_empty() and is_inside_tree():
				_copy(reading,paths[0]))
	else:
		DirAccess.make_dir_recursive_absolute(folder)
		_copy(reading,folder.path_join(file))


func _copy(reading: bool, path: String) -> void:
	if not reading:
		UIManager.info("Boxe","Cópia salva em " + path if league.export_copy(path) else "Não foi possível exportar o arquivo.")
		return
	var imported := League.new()
	if not imported.restore(path,false):
		UIManager.info("Boxe","Escolha um arquivo .cpb válido.")
		return
	UIManager.confirm("Importar boxe","Substituir a carreira de boxe por %s?" % imported.w.fighter(imported.player).display_name(),"Importar",func():
		league = imported
		opp = 0
		_save()
		_navigate("camp"))
