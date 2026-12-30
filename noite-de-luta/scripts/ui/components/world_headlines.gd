extends VBoxContainer
## Agenda editorial. A capa acompanha a semana da carreira e a ordem do Circuito.
## Trocar a capa não muda o mundo nem invalida o foco do controle nas setas.
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const Photo := preload("res://scripts/ui/components/combate_photo.gd")
const Pack := preload("res://scripts/ui/brand/org_package.gd")
const Circuit := preload("res://scripts/systems/circuit.gd")
const Tournament := preload("res://scripts/systems/tournament_path.gd")
const Front := preload("res://scripts/ui/components/front_page.gd")
var _world: GameWorld
var _future: Array
var _past: Array
var _tabs: Array[Button] = []
var _arrows: Array[Button] = []
var _body: PanelContainer
var _page: Label
var _results := false
var _roster := false
var _group: Array
var _recruit := false
var _index := 0
var _wide := false
var _home_bout: Bout
var _home_event: FightEvent


static func lineup(w: GameWorld, mine: Array) -> Array:
	var free := mine.is_empty()
	var group := mine.duplicate()
	if free:
		var y := w.year()
		var m := w.month()
		for f: Fighter in w.fighters.values():
			if f.team_id >= 0 or f.retired or f.stage(y, m) != "amador":
				continue
			var pos := group.bsearch_custom(f, func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level(), false)
			if pos < 4:
				group.insert(pos, f)
				if group.size() > 4:
					group.pop_back()
	else:
		group.sort_custom(func(a: Fighter, b: Fighter) -> bool:
			if a.injury.is_empty() != b.injury.is_empty():
				return b.injury.is_empty()
			return a.condition < b.condition)
		group = group.slice(0, 4)
	return group


static func nav() -> Control:
	var row := UIKit.hbox(0)
	for pair: Array in [["Mundo","competicao","globe"],["Combate","combate","news"],["CagePulse TV","highlights","play"]]:
		var b := Kit.text_button(I18n.t(pair[0]), UIManager.push.bind(pair[1]), pair[2], 23)
		b.name = pair[1]
		b.custom_minimum_size.y = 65
		b.size_flags_horizontal = Kit.WIDE
		b.clip_text = true
		b.add_theme_color_override("font_color", Kit.WHITE)
		row.add_child(b)
	return Kit.panel(row,Kit.PANEL)


func setup(w: GameWorld, wide := false, ev: FightEvent = null, bout: Bout = null) -> Control:
	add_theme_constant_override("separation",0)
	name = "AgendaMundial"
	_world = w
	_wide = wide
	_home_event = ev
	_home_bout = bout
	_future = Circuit.cards(w,"all",false)
	_past = Circuit.cards(w,"all",true)
	if ev != null and not ev.done:
		_future.erase(ev)
		_future.push_front(ev)
	elif not _future.is_empty():
		# Na estreia do empresário há edições anunciadas sem lutas.
		# Abrir na primeira com duelo, mantendo as demais navegáveis.
		for item: FightEvent in _future:
			if Circuit.spotlight(w,item) != null:
				_future.erase(item)
				_future.push_front(item)
				break
	if wide and not w.is_president() and bout == null:
		var mine := w.user_fighters()
		_recruit = mine.is_empty()
		_group = lineup(w,mine)
	if _future.is_empty() and _past.is_empty() and _group.is_empty():
		add_child(UIKit.menu_row("globe","Mundo","Ligas e competições",UIManager.push.bind("competicao")))
		return self
	var bar := UIKit.hbox(8)
	for section: String in ["Equipe" if not _recruit else "Mercado","Agenda","Resultados"]:
		if _collection(section).is_empty():
			continue
		var tab := Kit.text_button(I18n.t(section),_select.bind(section), "", 23)
		tab.name = section
		tab.toggle_mode = true
		tab.custom_minimum_size.y = 49 if wide else 64
		tab.add_theme_stylebox_override(&"pressed", Kit.surface(Color.TRANSPARENT,8))
		tab.draw.connect(func():
			if tab.button_pressed:
				tab.draw_rect(Rect2(8,tab.size.y-4,tab.size.x-16,4), Kit.RED))
		bar.add_child(tab)
		_tabs.append(tab)
	bar.add_child(UIKit.spacer())
	_page = Kit.line("",18,Kit.MUTED,false)
	bar.add_child(_page)
	for d: int in [-1,1]:
		var b := Front.arrow(d,_turn.bind(d))
		b.name = "Anterior" if d<0 else "Proximo"
		b.custom_minimum_size = Vector2(53,48) if wide else Vector2(61,62)
		b.add_theme_stylebox_override(&"normal",Kit.surface(Color.TRANSPARENT))
		bar.add_child(b)
		_arrows.append(b)
	add_child(Kit.panel(UIKit.margin(bar,11,0,6,0),Kit.PANEL))
	_body = PanelContainer.new()
	_body.size_flags_vertical = Kit.WIDE
	add_child(_body)
	_select(_tabs[0].name)
	return self


func _collection(section: String) -> Array:
	if section == "Agenda":
		return _future
	if section == "Resultados":
		return _past
	return _group


func _select(section: String) -> void:
	_results = section == "Resultados"
	_roster = section in ["Mercado","Equipe"]
	for b in _tabs:
		b.set_pressed_no_signal(b.name == section)
		b.queue_redraw()
	_index = 0
	_turn(0)


func _turn(step: int) -> void:
	var cards := _group if _roster else (_past if _results else _future)
	_index = posmod(_index + step, cards.size())
	_page.text = "%02d / %02d" % [_index+1,cards.size()]
	for b in _arrows:
		b.visible = cards.size() > 1
		if _roster:
			b.accessibility_name = I18n.t("Atleta anterior" if b.name == "Anterior" else "Próximo atleta")
		else:
			b.accessibility_name = I18n.t("Evento anterior" if b.name == "Anterior" else "Próximo evento")
		b.tooltip_text = b.accessibility_name
	UIKit.clear(_body)
	if _roster:
		_profile(cards[_index])
		return
	var ev: FightEvent = cards[_index]
	var look := Pack.of(OrgLook.of_event(_world,ev))
	var bout := _pick(ev)
	var wide := _wide
	var art := Control.new()
	art.clip_contents = true
	art.custom_minimum_size.y = 284 if wide else 295
	art.name = "Confronto"
	_body.add_theme_stylebox_override(&"panel",Kit.surface(look.panel))
	var mobile := UIKit.vbox(8) if not wide else null
	if wide:
		_body.add_child(art)
	else:
		_body.add_child(mobile)
	var pair := []
	if bout != null and _world.fighter(bout.a) != null and _world.fighter(bout.b) != null:
		pair = [_world.fighter(bout.a), _world.fighter(bout.b)]
	var photo := Photo.new().compose(_world,pair,Photo.ARENA if bout != null and (bout.title or bout.interim) else Photo.CAGE,0,true)
	art.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo.anchor_left = 0.34 if wide else 0.0
	if not wide:
		photo.anchor_bottom = 0.86
	if wide:
		Kit.gradient(photo,look.panel,Color(look.panel,0))
		(photo.get_child(-1) as Control).anchor_right = 0.16
	Kit.gradient(photo,Color("#06070A00"),Color("#06070AF7"),false)
	(photo.get_child(-1) as Control).anchor_top = 0.46
	var group := UIKit.hbox(4)
	art.add_child(group)
	group.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	group.offset_left = 21
	group.offset_right = -21
	group.offset_top = 17
	group.offset_bottom = -14
	var info := UIKit.vbox(3)
	info.size_flags_horizontal = Kit.WIDE
	if wide:
		group.add_child(info)
	else:
		mobile.add_child(UIKit.margin(info,19,11,19,0))
	var headline := UIKit.hbox(13)
	var logo := TextureRect.new()
	logo.texture = OrgLook.mark(look,98,true)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(74,48)
	headline.add_child(logo)
	var date := GameWorld.fight_date_text(ev.week,false)
	var label := _context(ev,bout)
	var mast := UIKit.vbox(0)
	mast.size_flags_horizontal = Kit.WIDE
	mast.add_child(Kit.fitted(label.to_upper(),21,look.highlight))
	mast.add_child(Kit.fitted(look.channel,18,Kit.MUTED,false))
	headline.add_child(mast)
	info.add_child(headline)
	if wide:
		info.add_child(UIKit.spacer())
	var edition := RealOrgs.title_of(_world,ev,false).get_slice(" · ",0).to_upper()
	if not wide:
		edition = edition.replace("NIGHTFALL","NF").replace("FIGHT NIGHT","FN")
	var title := Kit.fitted(edition,51 if wide else 42)
	title.add_theme_font_override(&"font",OrgLook.title_font(look))
	if wide:
		info.add_child(title)
	else:
		title.size_flags_stretch_ratio = 1.65
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		headline.add_child(title)
		mobile.add_child(art)
	var date_line := Kit.fitted(date + ("   ·   " + ev.city if not ev.city.is_empty() else ""),20,Kit.WHITE,false)
	if wide:
		info.add_child(date_line)
	var fights := Card.bouts(_world,ev)
	var total := Fmt.plural(fights.size(),"luta","lutas")
	var text := total
	if pair.is_empty() and not ev.done:
		text = I18n.t("Card em formação")
	if not pair.is_empty():
		text = Matchmaker.division_short(bout.division)
		if bout.title or bout.interim:
			text += "   ·   " + I18n.t("Cinturão" if bout.title else "Interino")
		if wide:
			text += "   ·   " + total
		if _results and bout.status == "feita":
			text = I18n.t(Circuit.result_line(_world,bout))
	var details := Kit.fitted(text,21,look.highlight)
	if wide:
		info.add_child(details)
	else:
		var line := UIKit.hbox(9)
		details.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(date_line)
		line.add_child(details)
		mobile.add_child(UIKit.margin(line,18,0,18,0))
		if _world.is_president() and ev.tier == 2 and not ev.done:
			var progress := UIKit.hbox(10)
			if bout != null:
				var heat := Hype.event_value(_world,ev)
				var hype := EventKit.hype_tag(heat,true)
				hype.add_theme_color_override("font_color",Pack.legible(EventKit.tone_color(heat),look.panel))
				progress.add_child(hype)
			var done := fights.filter(func(match_up: Bout): return match_up.status == "feita").size()
			var n := "%d/%d" % [done,fights.size()] if done > 0 else str(fights.size())
			var count := Kit.fitted(n+" "+I18n.t("lutas feitas" if done>0 else "lutas"),20)
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			progress.add_child(count)
			mobile.add_child(UIKit.margin(progress,18,0,18,0))
	var sides := UIKit.vbox(0)
	sides.size_flags_horizontal = Kit.WIDE
	sides.size_flags_stretch_ratio = 1.55
	group.add_child(sides)
	sides.add_child(UIKit.spacer())
	if not pair.is_empty():
		var names := UIKit.hbox(6)
		names.add_child(_corner(pair[0],false))
		names.add_child(Kit.line("VS",24))
		names.add_child(_corner(pair[1],true))
		sides.add_child(names)
	if wide:
		info.add_child(UIKit.spacer())
	var actions := UIKit.hbox(9)
	var primary := _action(ev,bout)
	primary.clip_text = true
	primary.size_flags_horizontal = Kit.WIDE
	primary.name = "PCDefault" if wide else "AbrirEvento"
	actions.add_child(primary)
	var league := Kit.text_button(I18n.t("Liga"),UIManager.push.bind("competicao",{"series":Promotions.series_route(look.ident)}),"globe",21)
	league.name = "VerLiga"
	league.tooltip_text = look.name
	league.add_theme_color_override("font_color",Kit.WHITE)
	if not wide:
		league.custom_minimum_size = Vector2(140,62)
		primary.custom_minimum_size.y = 62
	actions.add_child(league)
	if wide:
		info.add_child(actions)
	else:
		mobile.add_child(UIKit.margin(actions,18,0,18,13))


func _corner(f: Fighter, blue: bool) -> Control:
	var box := UIKit.vbox(0)
	box.size_flags_horizontal = Kit.WIDE
	box.add_child(Kit.strip(Color("#468CFF") if blue else Kit.RED,0,4))
	for item: Array in [[f.short_name().to_upper(),37],[f.record_text(),19]]:
		var line := Kit.fitted(item[0],item[1],Kit.WHITE,item[1] > 20)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(line)
	return box


func _pick(ev: FightEvent) -> Bout:
	if ev == _home_event and _home_bout != null:
		return _home_bout
	var bracket := Tournament.spotlight(_world,ev)
	if bracket != null:
		return bracket
	for b: Bout in Card.bouts(_world,ev):
		if b.main_event and b.status in ["marcada","feita"]:
			return b
	return Circuit.spotlight(_world,ev)


func _context(ev: FightEvent,b: Bout) -> String:
	if _results:
		return I18n.t("Resultado")
	var today := ev.week == _world.week
	if ev == _home_event:
		if b != null and b == _home_bout:
			return I18n.t("Luta da semana" if today else "Próxima luta")
		return I18n.t("Noite de luta" if today else "Próxima noite")
	return I18n.t("Esta semana" if today else "Pelo mundo")


func _action(ev: FightEvent,b: Bout) -> Button:
	if _home_event == ev and b != null and b == _home_bout and b.status == "marcada":
		if b.week > _world.week:
			var fid := b.a if _world.is_user_fighter(_world.fighter(b.a)) else b.b
			return Kit.button(I18n.t("Preparar luta"), UIManager.push.bind("fighter",{"id":fid,"tab":"treino"}),"",true,22)
		return Kit.button(I18n.t("Plano de luta"),UIManager.push.bind("fight_plan",{"bout":b.id}),"",true,22)
	var own := _world.is_president() and ev.tier == 2 and not ev.done
	var route := "org_event" if own else "event"
	var params := Tournament.card_route(ev,b) if b != null and not own and Tournament.spotlight(_world,ev) == b else {"id":ev.id}
	return Kit.button(I18n.t("Ver resultados" if ev.done else "Abrir card"),UIManager.push.bind(route,params),"",true,23)


## Destaque de contratação ou condição. A seleção é a mesma da faixa no celular.
func _profile(f: Fighter) -> void:
	var art := Control.new()
	art.custom_minimum_size.y = 284
	art.clip_contents = true
	_body.add_theme_stylebox_override(&"panel",Kit.surface(Kit.INK))
	_body.add_child(art)
	var photo := Photo.new().compose(_world,[f],Photo.GYM,0,true)
	art.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo.anchor_left = 0.29
	Kit.gradient(photo,Kit.INK,Color(Kit.INK,0))
	(photo.get_child(-1) as Control).anchor_right = 0.42
	var info := UIKit.vbox(3)
	art.add_child(info)
	info.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info.anchor_right = 0.55
	info.offset_left = 26
	info.offset_top = 20
	info.offset_bottom = -20
	var header := UIKit.hbox(13)
	header.add_child(UIKit.flag(f.nation,40))
	header.add_child(Kit.fitted(I18n.t("Amadores livres" if _recruit else "Condição da equipe").to_upper(),23))
	info.add_child(header)
	info.add_child(UIKit.spacer())
	info.add_child(Kit.fitted(f.display_name().to_upper(),55))
	info.add_child(Kit.fitted(Matchmaker.division_short(f.division) + "   ·   " + Styles.describe(f),22,Kit.WHITE,false))
	var age := Fmt.plural(f.age(_world.year(),_world.month()),"ano","anos")
	var condition := "   ·   " + I18n.t("Condição") + " %d%%" % roundi(f.condition) if not _recruit else ""
	info.add_child(Kit.fitted(age+"   ·   "+Fmt.height(f.height_cm)+"   ·   "+f.record_text()+condition,20,Kit.MUTED,false))
	info.add_child(UIKit.spacer())
	var actions := UIKit.hbox(12)
	var first := Kit.button(I18n.t("Abrir mercado" if _recruit else "Ver equipe"),UIManager.switch_area.bind("market" if _recruit else "team"),"forward",true,23)
	first.name = "PCDefault"
	actions.add_child(first)
	actions.add_child(Kit.text_button(I18n.t("Ver perfil"),UIManager.push.bind("fighter",{"id":f.id}),"user",22))
	info.add_child(actions)
