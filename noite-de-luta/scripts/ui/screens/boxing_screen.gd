extends BaseScreen
## Circuito independente. O menu de MMA pode continuar com uma carreira carregada.
const Camp := preload("res://scripts/systems/boxing_camp.gd")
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
var camp := "normal"
var contract := "garantia"
var chosen := 0
var opponent := 1
var distance := 6
var prep := {}
var _section := "deal"
var _preparing := 0
var _prepared_cycle := -1
var _first := true
var _dirty := false
var _new_seed := 0
var _write_path := League.PATH
var _backup_warning := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	max_content_width = 1510 if wide() else 850
	scroll().follow_focus = true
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


static func wide() -> bool:
	return UILayout.viewport.x >= 1240 and UILayout.viewport.x > UILayout.viewport.y


static func columns(host: VBoxContainer, ratio := 0.9) -> Array:
	if not wide():
		return [host,host]
	var boxes := []
	var row := UIKit.hbox(26)
	host.add_child(row)
	for side in 2:
		var col := UIKit.vbox(7)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		col.size_flags_stretch_ratio = ratio if side == 0 else 1.0
		row.add_child(col)
		boxes.append(col)
	return boxes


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
		var portrait := _face(league.w, f, 192 if wide() else clampi(int(content_width() * 0.33),112,232))
		portrait.belt = league.rank_of(f.id) == 0
		line.add_child(portrait)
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
	var reason := ""
	if not offer.is_empty() and offer.get("stage","ranked") != "ranked":
		reason = stage_name(offer)
	elif league.reigns[league.div_of(f.id)].challenger == f.id:
		reason = "Desafiante oficial"
	var line2 := "%s  •  %s" % [style(f) if reason.is_empty() else reason, f.record_text()]
	texts.add_child(_text(line2,"Meta",MUTED if reason.is_empty() else GOLD))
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
	max_content_width = 1510 if wide() and tab not in ["quick","settings"] else 850
	var c := reset()
	c.add_theme_constant_override(&"separation", 12)
	var playing := league.player != 0
	var first := "camp" if playing else "choose"
	var back := _exit_boxing if tab == first else _navigate.bind(first)
	if tab == "plan":
		heading(c,back,"PREPARAÇÃO   /   " + stage_name(league.quote(league.player,opp)).to_upper())
		_planner(c)
		return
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
	var cols := columns(c)
	_hero(cols[0], selected)
	if wide():
		cols[0].add_child(UIKit.section_header("Perfil de carreira"))
		_note(cols[0],Camp.TACTICS[selected.look.bx_style][2])
		ribbon(cols[0],"Objetivo",_path_label(group,selected.id))
		ribbon(cols[0],"Caixa inicial",cash(3000))
	c = cols[1]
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


static func stage_name(row: Dictionary) -> String:
	var stage := String(row.get("stage","title" if row.get("title",false) else "ranked"))
	return {"title":"Cinturão mundial","mandatory":"Defesa obrigatória","eliminator":"Eliminatória",
		"comeback":"Recuperação","ranked":"Ranking"}.get(stage,"Ranking")


func _path_label(d: int, id: int) -> String:
	var reign: Dictionary = league.reigns[d]
	var rank := league.rank_of(id)
	if rank == 0:
		if reign.challenger:
			return ("Defesa obrigatória" if league.mandatory(d) else "Próxima defesa") + "   •   " + league.w.fighter(reign.challenger).last
		return "Defesa livre   •   Top 4"
	if id == reign.challenger:
		return "Vaga garantida no mundial"
	if reign.challenger:
		return "Desafiante   •   " + league.w.fighter(reign.challenger).last
	if rank == 1 and league.w.fighter(id).streak >= 0 or rank in [2,3] and league.w.fighter(id).streak >= 2:
		return "Disputa de título disponível"
	if league.w.fighter(id).streak <= -2:
		return "Volte a vencer para disputar a vaga"
	return "Vença a eliminatória" if rank <= 4 else "Entre no Top 4"


func _race(c: VBoxContainer, d: int) -> void:
	# Uma foto do campeão e o primeiro da fila dão contexto ao ranking.
	var champ := league.w.fighter(league.crowns[d])
	var state: Dictionary = league.reigns[d]
	var target := league.player if league.player and league.div_of(league.player) == d else champ.id
	var row := UIKit.hbox(14)
	var face := _face(league.w,champ,100)
	face.belt = true
	row.add_child(face)
	var panel := UIKit.vbox(1)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := UIKit.hbox(8)
	line.add_child(_text("CAMPEÃ MUNDIAL" if champ.is_female() else "CAMPEÃO MUNDIAL","Meta",GOLD))
	line.add_child(UIKit.colored("%d DEF" % state.defenses,GOLD,"Meta"))
	panel.add_child(line)
	panel.add_child(_fighter_name(champ,24))
	panel.add_child(_text(_path_label(d,target),"Small",MUTED))
	row.add_child(panel)
	row.add_child(UIKit.icon_rect("forward",22,GOLD))
	var press := UIKit.tap_row(row, _division_story.bind(d),"RowPanel")
	press.find_child("Tap",true,false).accessibility_name = "Histórico do cinturão"
	c.add_child(press)


func _division_story(d: int) -> void:
	var box := UIKit.vbox(12)
	var champ := league.w.fighter(league.crowns[d])
	var reign: Dictionary = league.reigns[d]
	ribbon(box,League.DIVISIONS[d][1],"TÍTULO MUNDIAL")
	_hero(box,champ)
	ribbon(box,"Defesas no reinado",str(reign.defenses))
	if reign.since > 0:
		ribbon(box,"Conquista",GameWorld.fight_date_text(reign.since))
	if reign.challenger:
		var f := league.w.fighter(reign.challenger)
		ribbon(box,"Desafiante","Obrigatória" if league.mandatory(d) else "Vaga garantida")
		_row(box,f,func():
			UIManager.close_modal()
			_bio(f))
	else:
		box.add_child(UIKit.label("Vencer a eliminatória garante a vaga. A disputa direta também está aberta ao número 1 sem derrota na última luta e ao Top 3 com duas vitórias seguidas.", "Small",true))
	var items := league.recent(d,0,18)
	if not items.is_empty():
		box.add_child(UIKit.section_header("Noites da divisão"))
		for item: Dictionary in items:
			_history_row(box,item,0)
	box.add_child(UIKit.button("Voltar","GhostButton",UIManager.close_modal))
	UIManager.show_modal(box,true)


func _history_row(c: VBoxContainer, item: Dictionary, id: int) -> void:
	var win := int(item.winner)
	var victor := int(item.a if win == 0 else item.b)
	var name := "%s   vs   %s" % [item.red,item.blue]
	var tag := "EMP" if win < 0 else ("V" if id == victor else "D")
	var tint := MUTED if win < 0 else (BLUE if id == victor else RED)
	var result := "%s   R%d" % [item.method,item.round]
	if id != 0:
		name = String(item.red if item.b == id else item.blue)
		if id == league.player and item.net > 0:
			result += "   •   " + Fmt.money(item.net)
		if not item.after.is_empty():
			var pos := int(item.after[0 if id == item.a else 1])
			name += "   /   " + ("C" if pos == 0 else "#%d" % pos)
	else:
		tag = "R%d" % item.round
		tint = GOLD if item.stage in ["mandatory","title"] else MUTED
		result = "Empate" if win < 0 else "%s   •   %s" % [item.red if win == 0 else item.blue,item.method]
	var line := UIKit.hbox(12)
	line.add_child(UIKit.pill(tag,tint))
	var info := UIKit.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_text(name,"Section"))
	ribbon(info,stage_name(item),GameWorld.fight_date_text(item.week),GOLD if item.stage in ["eliminator","title","mandatory"] else MUTED)
	info.add_child(_text(item.venue + "   /   " + result,"Meta",MUTED))
	line.add_child(info)
	for row: Dictionary in league.journal + league.archive:
		if row.a == item.a and row.b == item.b and row.week == item.week:
			line.add_child(UIKit.icon_rect("play",24,RED))
			c.add_child(UIKit.tap_row(line,func():
				UIManager.close_modal()
				_live(row,"replay")))
			return
	c.add_child(line)


func _camp(c: VBoxContainer) -> void:
	var f := league.w.fighter(league.player)
	group = league.div_of(f.id)
	var parts := columns(c)
	var profile: VBoxContainer = parts[0]
	ribbon(profile, League.DIVISIONS[group][1], "Caixa   " + cash(league.balance))
	_hero(profile, f)
	_race(profile,group)
	if wide() or not league.journal.is_empty() or not league.pending.is_empty():
		profile.add_child(UIKit.section_header("Minha equipe", "Extrato", _ledger))
		if not league.journal.is_empty():
			var last: Dictionary = league.journal[0]
			var verdict: String = ["Vitória","Derrota"][last.result.winner] if last.result.winner >= 0 else "Empate"
			ribbon(profile, "%s   /   %s" % [verdict,last.blue.last],"+" + cash(last.net))
		ribbon(profile,"Carga acumulada","%d / 7" % league.carried_load())
		profile.add_child(UIKit.bar(league.carried_load(),7,RED,7))
		if league.carried_load() > 0:
			_note(profile, "Prolongue o camp ou contrate fisioterapia para preservar o gás.")
	c = parts[1]
	if not league.pending.is_empty():
		var row := league.pending
		ribbon(c, stage_name(row), GameWorld.fight_date_text(row.week))
		var rival := league.w.fighter(row.b)
		_row(c, rival, _bio.bind(rival),false,row)
		ribbon(c, League.GYMS[row.focus], League.CAMPS[row.get("camp","normal")])
		if row.has("prep"):
			ribbon(c,Camp.DRILLS[row.prep.drill],Camp.FINISH[row.prep.finish])
			ribbon(c,Camp.STAFF[row.prep.staff],"Entrada paga   " + cash(row.advance))
			ribbon(c,"Abertura",League.PLANS[row.prep.plan])
			_note(c,Camp.TACTICS[row.prep.plan][2])
		if not row.plans.is_empty():
			ribbon(c,"Retomar","Round %d de %d" % [row.plans.size()+1,row.rounds])
		var label := "Voltar ao ringue" if not row.plans.is_empty() else "Ir ao ringue"
		footer().add_child(UIKit.button(label,"PrimaryButton",_live.bind(row,"career")))
		return
	var choices := league.options()
	if not choices.has(opp):
		opp = choices[0]
	c.add_child(UIKit.section_header("Propostas","Meu histórico",_bio.bind(f)))
	for id: int in choices:
		_row(c,league.w.fighter(id),func():
			opp = id
			refresh(),id == opp,league.quote(f.id,id))
	var offer := league.quote(f.id,opp)
	var blue := league.w.fighter(opp)
	if wide():
		_note(c, Camp.INTEL[blue.look.bx_style])
	var actions := UIKit.hbox(8)
	actions.add_child(UIKit.button("Observar","GhostButton",_training.bind("scout"),"search"))
	var action := "Defender" if league.rank_of(f.id) == 0 else ("Cinturão" if offer.title else "Negociar")
	var choose := UIKit.button(action + "   /   " + blue.last,"PrimaryButton", _training.bind("deal"))
	choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choose.clip_text = true
	actions.add_child(choose)
	footer().add_child(actions)


func _ledger() -> void:
	var panel := UIKit.vbox(12)
	ribbon(panel,"Caixa disponível",cash(league.balance))
	if league.pending.get("advance",0) > 0:
		ribbon(panel,"Serviço já pago","−" + cash(league.pending.advance))
	if league.journal.is_empty():
		_note(panel,"A primeira luta começa com US$ 3.000. A bolsa entra ao final do combate.")
	for row: Dictionary in league.journal:
		panel.add_child(UIKit.section_header(row.blue.last + "   /   " + GameWorld.fight_date_text(row.week)))
		ribbon(panel,"Bolsa + bônus",cash(row.gross + row.get("bonus",0)))
		ribbon(panel,"Equipe e camp","−" + cash(row.cost - int(row.get("advance",0))))
		if row.has("prep"):
			ribbon(panel,Camp.STAFF[row.prep.staff],"−" + cash(row.advance))
		ribbon(panel,"Líquido","+" + cash(row.net))
	_note(panel, "O extrato guarda até dez lutas. A entrada da equipe é paga ao assinar e já está incluída nos custos.")
	UIManager.show_modal(panel,true)


static func cash(value: int) -> String:
	var text := str(absi(value))
	var ix := text.length() - 3
	while ix > 0:
		text = text.insert(ix, ".")
		ix -= 3
	return ("−" if value < 0 else "") + "US$ " + text


static func _note(c: VBoxContainer, label: String, tint := MUTED) -> void:
	c.add_child(UIKit.colored(label,tint,"Small",true))


func editor_back() -> bool:
	if tab == "plan":
		_navigate("camp")
		return true
	if _dirty:
		_exit_boxing()
		return true
	return false


func _training(section := "deal") -> void:
	if not league.pending.is_empty() or opp not in league.options():
		return
	if _preparing != opp or _prepared_cycle != league.cycle:
		_preparing = opp
		_prepared_cycle = league.cycle
		var advice := _report(league.quote(league.player, opp))
		prep = {"drill":advice.drill, "finish":"timing", "staff":"gym", "plan":advice.plan, "policy":"coach"}
		contract = "garantia"
		camp = "normal"
		focus = "manoplas"
	_section = section
	_navigate("plan")


func _report(row: Dictionary) -> Dictionary:
	return Camp.scout(league.w.fighter(row.a),league.w.fighter(row.b),row.rounds)


func _terms(field: String, value: String) -> void:
	if field in ["camp","focus","contract"]:
		set(field,value)
	else:
		prep[field] = value
	refresh()


func _pick(c: VBoxContainer, key: String, choices: Dictionary, selected: String) -> void:
	var buttons := []
	for id: String in choices:
		buttons.append([id,choices[id]])
	c.add_child(UIKit.segment(buttons,selected,func(value: String): _terms(key,value)))


func _planner(c: VBoxContainer) -> void:
	var row := league.quote(league.player, opp, contract, camp)
	var red := league.w.fighter(row.a)
	var blue := league.w.fighter(row.b)
	var estimate := league.project(row,focus,prep)
	var advice := _report(row)
	var sections := [["scout","Rival"],["deal","Contrato"],["camp","Treino"],["strategy","Plano"]]
	var cols := columns(c,0.88)
	var brief: VBoxContainer = cols[0]
	var box: VBoxContainer = cols[1]
	var order := UIKit.hbox(12)
	order.add_child(_face(league.w,red,98 if wide() else 74))
	var names := UIKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(_text("%s   vs   %s" % [red.last,blue.last],"Section",Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER))
	names.add_child(_text("%s   /   %d R" % [row.venue,row.rounds],"Meta",GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	names.add_child(_text(GameWorld.fight_date_text(row.week),"Meta",MUTED,HORIZONTAL_ALIGNMENT_CENTER))
	order.add_child(names)
	order.add_child(_face(league.w,blue,98 if wide() else 74))
	brief.add_child(order)
	if row.stage == "eliminator":
		_note(brief,"O vencedor garante uma disputa pelo cinturão.",GOLD)
	elif league.reigns[row.div].challenger == league.player and not row.title:
		_note(brief,"Assinar esta luta abre mão da vaga no mundial.",RED)
	if wide():
		brief.add_child(UIKit.section_header("Plano da equipe"))
		ribbon(brief,League.CAMPS[camp],League.GYMS[focus] + "   /   " + Camp.DRILLS[prep.drill])
		ribbon(brief,Camp.FINISH[prep.finish],Camp.STAFF[prep.staff])
		ribbon(brief,"Primeiro round",League.PLANS[prep.plan])
		brief.add_child(UIKit.section_header("Fluxo de caixa"))
		_budget(brief,row,estimate)
	box.add_child(UIKit.segment(sections,_section,func(key: String):
		_section = key
		refresh()
		scroll_to_top()))
	match _section:
		"scout": _scout(box, red, blue, advice)
		"deal": _deal(box,row,estimate)
		"camp": _sessions(box,estimate)
		"strategy": _strategy(box,advice)
	var bar := UIKit.hbox(8)
	var ok: bool = estimate.advance <= league.balance and estimate.net >= 0
	var net := "Líquido   " + cash(estimate.net)
	var total := _text(net if ok else "Caixa insuficiente","Small",GOLD if ok else RED)
	total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(total)
	var sign := UIKit.button("Revisar contrato","PrimaryButton",_review_contract)
	sign.disabled = not ok
	bar.add_child(sign)
	footer().add_child(bar)


func _budget(c: VBoxContainer, row: Dictionary, estimate: Dictionary) -> void:
	ribbon(c,"Caixa antes do camp",cash(league.balance))
	ribbon(c,"Entrada hoje","−" + cash(estimate.advance))
	ribbon(c,"Bolsa fixa",cash(row.gross))
	ribbon(c,"Equipe e camp","−" + cash(row.cost))
	ribbon(c,"Líquido garantido",cash(estimate.net))
	if row.win_bonus:
		ribbon(c,"Com vitória",cash(estimate.net + row.win_bonus))
	if estimate.advance > league.balance:
		_note(c,"A entrada supera seu caixa. Escolha a equipe local ou um serviço mais barato.",RED)


func _scout(c: VBoxContainer, red: Fighter, blue: Fighter, intel: Dictionary) -> void:
	ribbon(c,style(blue),"%s   /   %d%% das vitórias por KO" % [blue.stance_name(),intel.power])
	_note(c,intel.threat,BLUE)
	ribbon(c, red.last, blue.last)
	for k: String in ["reach","maos","potencia","movimentacao","defesa","cardio","queixo","qi"]:
		var a := red.reach_cm if k == "reach" else roundi(red.a(k))
		var b := blue.reach_cm if k == "reach" else roundi(blue.a(k))
		var title := "Alcance (cm)" if k == "reach" else String(Fighter.ATTR_NAMES[k]).trim_suffix(" em pé")
		var line := UIKit.hbox(12)
		line.add_child(_text(str(a),"Meta",RED if a >= b else MUTED))
		line.add_child(UIKit.colored(title,Color.WHITE,"Meta"))
		line.add_child(_text(str(b),"Meta",BLUE if b >= a else MUTED,HORIZONTAL_ALIGNMENT_RIGHT))
		c.add_child(line)
		var scale := maxf(a,b) if k == "reach" else 100.0
		var bars := UIKit.hbox(8)
		for side in 2:
			var meter := UIKit.bar(a if side == 0 else b, scale,RED if side == 0 else BLUE,5)
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if side == 0:
				meter.fill_mode = ProgressBar.FILL_END_TO_BEGIN
			bars.add_child(meter)
		c.add_child(bars)
	_note(c,intel.reason,GOLD)
	c.add_child(UIKit.button("Ensaiar   /   " + League.PLANS[intel.plan],"GhostButton",_adopt.bind(intel)))
	var recent := league.recent(group,blue.id,3)
	if not recent.is_empty():
		c.add_child(UIKit.section_header("Últimas lutas do rival"))
		for item: Dictionary in recent:
			_history_row(c,item,blue.id)


func _deal(c: VBoxContainer, row: Dictionary, estimate: Dictionary) -> void:
	ribbon(c,"Bolsa",cash(row.gross))
	_pick(c,"contract",{"garantia":"Fixa","vitoria":"Bônus","tv":"TV"},contract)
	match contract:
		"tv": _note(c,"Mais 3 de popularidade e duas semanas de divulgação. O treino rende 20% menos.")
		"vitoria": _note(c,"A garantia é menor. A vitória acrescenta " + cash(row.win_bonus) + ".")
		_: _note(c,"Receba a bolsa inteira mesmo em caso de derrota ou empate.")
	ribbon(c,"Duração","%d semanas de repouso médico" % row.rest if row.rest > 0 else "Liberação imediata")
	_pick(c,"camp",League.CAMPS,camp)
	ribbon(c,"Evolução","%d%% do treino normal" % roundi(100*League.camp_gain(camp,contract)))
	ribbon(c,"Serviço do camp","Entrada   " + cash(estimate.advance))
	_pick(c,"staff",Camp.STAFF,prep.staff)
	var notes := {"gym":"Sem adiantamento. Os custos comuns saem da bolsa.", "coach":"Técnico particular aumenta em 27% os ganhos permanentes deste camp.", "physio":"Elimina até 3 de carga anterior, dá +1 de cardio e velocidade e reduz em 1 a carga seguinte."}
	_note(c,notes[prep.staff])
	if not wide():
		_budget(c,row,estimate)
	c.add_child(UIKit.button("Organizar sessões","GhostButton",_page.bind("camp"),"forward"))


func _sessions(c: VBoxContainer, estimate: Dictionary) -> void:
	var block: Array = estimate.blocks
	ribbon(c,"01   /   Base","%d semanas" % block[0])
	_pick(c,"focus",League.GYMS,focus)
	ribbon(c,"02   /   Trabalho técnico","%d semanas" % block[1])
	_pick(c,"drill",Camp.DRILLS,prep.drill)
	ribbon(c,"03   /   Reta final",Fmt.plural(block[2],"semana","semanas"))
	_pick(c,"finish",Camp.FINISH,prep.finish)
	var notes := {"hard":"Mais evolução de defesa e velocidade. Custa 4 de gás e velocidade nesta luta e soma 2 de carga futura.", "rest":"Reduza o ritmo para ganhar 3 de gás e velocidade na noite da luta.", "timing":"Reforce a precisão das mãos e o QI de luta em 2 pontos neste combate."}
	_note(c,notes[prep.finish])
	var gains := PackedStringArray()
	for key: String in estimate.gains:
		gains.append("%s +%.2f" % [String(Fighter.ATTR_NAMES[key]).trim_suffix(" em pé"),estimate.gains[key]])
	ribbon(c,"Ganhos permanentes",League.CAMPS[camp])
	_note(c,"   /   ".join(gains),Color.WHITE)
	ribbon(c,"Só nesta luta","Carga restante   %d / 7" % estimate.fatigue)
	var temp := PackedStringArray()
	for key: String in estimate.boost:
		temp.append("%s %+d" % [String(Fighter.ATTR_NAMES[key]).trim_suffix(" em pé"),estimate.boost[key]])
	_note(c,"   /   ".join(temp) + "   ·   Limite 99.",GOLD)
	c.add_child(UIKit.button("Preparar o canto","GhostButton",_page.bind("strategy"),"forward"))


func _page(key: String) -> void:
	_section = key
	refresh()
	scroll_to_top()


func _adopt(intel: Dictionary) -> void:
	prep.drill = intel.drill
	prep.plan = intel.plan
	_page("strategy")


func _strategy(c: VBoxContainer, intel: Dictionary) -> void:
	ribbon(c,"Olheiro",League.PLANS[intel.plan])
	_note(c,intel.reason,GOLD)
	_note(c,intel.threat)
	c.add_child(UIKit.button("Adotar   /   " + Camp.DRILLS[intel.drill] + " + " + League.PLANS[intel.plan],"GhostButton",_adopt.bind(intel)))
	ribbon(c,"Primeiro round",League.PLANS[prep.plan])
	var list := []
	for key: String in League.PLANS:
		list.append([key,League.PLANS[key]])
	c.add_child(UIKit.option_grid(list,prep.plan,func(key: String): _terms("plan",key),3 if wide() else 2))
	_note(c,Camp.TACTICS[prep.plan][2],Color.WHITE)
	ribbon(c,"Ao simular",Camp.POLICIES[prep.policy])
	_pick(c,"policy",Camp.POLICIES,prep.policy)
	_note(c,Camp.POLICY_INFO[prep.policy])


func _review_contract() -> void:
	var row := league.quote(league.player,opp,contract,camp)
	var estimate := league.project(row,focus,prep)
	var box := UIKit.vbox(13)
	box.add_child(UIKit.section_header("Revisar contrato"))
	ribbon(box,league.w.fighter(opp).last,stage_name(row))
	ribbon(box,GameWorld.fight_date_text(row.week),"%d rounds   /   %s" % [row.rounds,row.venue])
	ribbon(box,League.CAMPS[camp],League.CONTRACTS[contract])
	ribbon(box,League.GYMS[focus],Camp.DRILLS[prep.drill])
	ribbon(box,Camp.FINISH[prep.finish],Camp.STAFF[prep.staff])
	ribbon(box,"Primeiro round",League.PLANS[prep.plan])
	ribbon(box,"Ao simular",Camp.POLICIES[prep.policy])
	_budget(box,row,estimate)
	if league.reigns[row.div].challenger == league.player and not row.title:
		_note(box,"Assinar abre mão da vaga no mundial.",RED)
	_note(box,"Ao assinar, a equipe recebe a entrada e o treino é aplicado uma única vez. O restante é pago após a luta.")
	box.add_child(UIKit.button("Assinar e ir ao ringue","PrimaryButton",func():
		UIManager.close_modal()
		_book()))
	box.add_child(UIKit.button("Continuar preparando","GhostButton",UIManager.close_modal))
	UIManager.show_modal(box,true)


func _book() -> void:
	if not league.book(opp,focus,contract,camp,prep):
		UIManager.toast("Reveja o caixa e as condições da luta.",RED)
		return
	_navigate("camp")
	if _save():
		_live(league.pending,"career")


func _bio(f: Fighter) -> void:
	var box := UIKit.vbox(12)
	_hero(box,f)
	ribbon(box,DataDB.nation_name(f.nation), f.city)
	ribbon(box,"%d títulos" % f.titles_won,"%d defesas na carreira" % f.title_defenses)
	ribbon(box,"Popularidade","%d   /   100" % roundi(f.popularity))
	box.add_child(UIKit.bar(f.popularity,100,GOLD,6))
	var d := league.div_of(f.id)
	var list: Array = league.ladder[d]
	chosen = list.find(f.id)
	opponent = 1 if chosen == 0 else 0
	if league.player and league.pending.is_empty() and f.id in league.options():
		var offer := league.quote(league.player,f.id)
		box.add_child(UIKit.button("Negociar   •   " + stage_name(offer),"PrimaryButton",func():
			opp = f.id
			UIManager.close_modal()
			_navigate("camp")
			_training()))
	var recent := league.recent(d,f.id,20)
	if not recent.is_empty():
		box.add_child(UIKit.section_header("Últimas lutas"))
		for item: Dictionary in recent:
			_history_row(box,item,f.id)
	box.add_child(UIKit.button("Luta de exibição", "InkButton",func():
		group = d
		UIManager.close_modal()
		_navigate("quick")))
	UIManager.show_modal(box,true)


func _rankings(c: VBoxContainer) -> void:
	_division(c)
	var cols := columns(c)
	_race(cols[0],group)
	if wide():
		_hero(cols[0],league.w.fighter(league.crowns[group]))
		for item: Dictionary in league.recent(group,0,3):
			_history_row(cols[0],item,0)
	c = cols[1]
	c.add_child(UIKit.section_header("Ranking mundial","Noites da divisão",_division_story.bind(group)))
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
		row.stage = "ranked"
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
		var cols := columns(c)
		for block in [league.journal,league.archive]:
			c = cols[0] if block == league.journal else cols[1]
			ribbon(c,"Seu cartel" if block == league.journal else "Última noite mundial","Ver reprise")
			for row: Dictionary in block:
				var info := UIKit.vbox(3)
				var winner := int(row.result.winner)
				ribbon(info, League.DIVISIONS[row.div][1], GameWorld.fight_date_text(row.week), GOLD if row.title else MUTED)
				if row.title or row.get("stage","") == "eliminator":
					info.add_child(_text(stage_name(row).to_upper(),"Meta",GOLD))
				info.add_child(_text("%s  vs  %s" % [row.red.last,row.blue.last],"Section"))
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
	_preparing = 0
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
		_preparing = 0
		opp = 0
		_save()
		_navigate("camp"))
