extends BaseScreen
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Playbook := preload("res://scripts/systems/corner_book.gd")
## Transmissão, instruções de intervalo e reprises do circuito de boxe.
## O relógio só revela os dados que já chegaram ao ringue.
const PC := preload("res://scripts/ui/pc_controls.gd")
const Theater := preload("res://scripts/ui/components/fight_theater.gd")
const BoxUI = preload("res://scripts/ui/screens/boxing_screen.gd")
const League = preload("res://scripts/systems/boxing_world.gd")
const Camp := preload("res://scripts/systems/boxing_camp.gd")
const Match = preload("res://scripts/systems/boxing_match.gd")
const Report := preload("res://scripts/ui/components/boxing_report.gd")
const DEFENSE := [["movel","Móvel"],["alta","Alta"],["fechada","Costelas"]]
const PACE := [["medido","Poupar"],["regular","Normal"],["forte","Acelerar"]]
const CARE := [["folego","Fôlego"],["gelo","Gelo"],["corte","Corte"]]
const ADJUST := [
	["Entrada",[["livre","Livre"],["duplo","Jab duplo"],["isca","Finta"],["tronco","Peito"]]],
	["Saída",[["livre","Livre"],["pivo","Pivô"],["cerco","Cerco"],["amarrar","Amarrar"]]],
	["Reação",[["livre","Livre"],["salvar","Proteger"],["ferir","Atacar"],["roubar","30 s"]]],
	["Força",[["livre","Livre"],["toque","Toque"],["peso","Potência"]]]]
const EFFECT := {
	"duplo":"Dobre o jab para ocupar a guarda e ganhar terreno.",
	"isca":"Finja a entrada e responda quando o rival se abrir.",
	"tronco":"Entre com o jab no peito para frear o avanço.",
	"pivo":"Gire para o lado e saia da linha de resposta.",
	"cerco":"Corte a saída lateral e leve o rival às cordas.",
	"amarrar":"Abafe a troca na curta. Insistir pode custar um ponto.",
	"salvar":"Se sentir um golpe, interrompa a troca e se proteja.",
	"ferir":"Se o rival sentir um golpe, acelere para buscar o nocaute.",
	"roubar":"Acelere nos 30 segundos finais se ainda tiver fôlego e equilíbrio.",
	"toque":"Use golpes mais rápidos e leves para pontuar.",
	"peso":"Firme os pés para bater forte. Gasta mais gás e expõe a guarda."}
const FREE := ["O atleta escolhe como abrir a combinação.","O atleta escolhe a saída após golpear.",
	"Sem mudança de ritmo programada.","O atleta dosa a força dos golpes."]
const NOTES := {
	"equilibrado":"Alterne o jab e as combinações.",
	"pressao":"Feche as saídas e aumente o volume.",
	"distancia":"Pontue com o jab e saia pelo lado.",
	"contra":"Espere o rival entrar para responder.",
	"corpo":"Castigue o tronco para tirar o fôlego.",
	"clinch":"Trave a curta distância. Insistir pode custar um ponto."}
const SPEED := [1.0, 2.0, 6.0]
const TINT := [BoxUI.RED,BoxUI.BLUE]
var _league: League
var _row: Dictionary
var _mode: String
var _engine
var _world := GameWorld.new()
var _f: Array[Fighter] = []
var _stage: FightStage2D
var _display: Control
var _state := "corner"
var _round := {}
var _plans := []
var _book := {}
var _decision := {}
var _debrief: Array = []
var _plan := "equilibrado"
var _guard := "movel"
var _pace := "regular"
var _care := "folego"
var _extra := ["livre","livre","livre","livre"]
var _manual := false
var _call_button: Button
var _choosing_call := false
var _resume_call := false
var _panel := "plan"
var _metric := "attack"
var _report := "evolution"
var _history := []
var _inspect := 0
var _clock := 0.0
var _index := 0
var _speed := 0
var _paused := false
var _label: Label
var _time: Label
var _score := []
var _gauge := []
var _shown := 0
var _reports := []
var _map_button: Button
var _write_path := League.PATH
var _save_error := false
var _full := false
var _pause_button: Button
var _overlay: Control
var _wide: VBoxContainer
var _theater: Theater
var _desk_slot: VBoxContainer


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	intro_enabled = false
	max_content_width = 1900 if PC.enabled() else 1100
	_league = p.league
	_row = p.row
	_mode = p.mode
	_write_path = p.get("path",League.PATH)
	_world.week = int(_row.week)
	for k in ["red","blue"]:
		var f := Fighter.from_dict(_row[k].duplicate(true))
		_world.fighters[f.id] = f
		_f.append(f)
	_rebuild()


func _rebuild() -> void:
	_engine = _league.open_match(_row)
	_plans = []
	_round = {}
	_use_order("equilibrado")
	_history.clear()
	_inspect = 0
	_book.clear()
	_debrief.clear()
	_decision.clear()
	_manual = false
	_metric = "attack"
	_report = "evolution"
	_panel = "read" if _mode == "replay" else "plan"
	_state = "corner"
	_index = 0
	_reports.clear()
	_shown = 0
	if _mode == "career":
		if _row.has("prep"):
			_use_order(Camp.next_order(_row.prep,_engine))
		# Apenas rounds já vistos entram no arquivo de retomada.
		for pair: Array in _row.plans:
			_manual = _changed(pair[0])
			_round = _engine.run_round(pair[0],pair[1])
			_store_damage()
			_plans.append(pair)
			_use_order(pair[0])
		if _row.has("prep") and not _manual and not _round.is_empty() and _engine.result.is_empty():
			_use_order(Camp.next_order(_row.prep,_engine))
	set_process(false)


func on_hide() -> void:
	set_process(false)
	if _full:
		Theater.spread(_overlay, false)
	if is_instance_valid(_stage):
		_stage.set_process(false)
	if _save_error:
		_league.save(_write_path)


## Voltar sai da tela cheia antes de sair da luta.
func editor_back() -> bool:
	if not _full:
		return false
	_choose_full()
	return true


func _leave() -> void:
	if _save_error and not _league.save(_write_path):
		UIManager.info("Boxe","Sem espaço para salvar. Libere espaço e tente novamente.")
		return
	UIManager.back()


func refresh() -> void:
	if _state == "live" and is_instance_valid(_stage):
		if not _full:
			_display.custom_minimum_size.y = _ring_height()
		return
	var c := reset()
	c.add_theme_constant_override(&"separation",14 if _state == "live" else 9)
	var label := "EXIBIÇÃO" if _mode == "friendly" else ("CAGEPULSE TV" if _mode == "replay" else BoxUI.stage_name(_row).to_upper())
	BoxUI.heading(c,_leave,label)
	BoxUI.ribbon(c,League.DIVISIONS[_row.div][1], "%s   •   %d × %d min" % [_row.venue,_row.rounds,int(_engine.limit / 60)])
	if _save_error:
		c.add_child(UIKit.label("Falha ao salvar. Libere espaço antes de sair.","Small",true))
	if _state == "live":
		_show_ring(c)
	elif _state == "done":
		_verdict(c)
	else:
		_corner(c)


func _use_order(order: String) -> void:
	var fields := Match.orders(order)
	_plan = fields[0]
	_guard = fields[1]
	_pace = fields[2]
	_care = fields[3]
	_extra = fields.slice(4)


func _order() -> String:
	return Match.command(_plan,_guard,_pace,_care,_extra[0],_extra[1],_extra[2],_extra[3])


## O par já salvo permite reconstruir a decisão do jogador sem adicionar
## campos à carreira. Repete-se a intervenção até a volta ao plano do camp.
func _changed(order: String) -> bool:
	return _engine.pro and _mode == "career" and _row.has("prep") and order.get_slice("@",0) != Camp.next_order(_row.prep,_engine)


func _options(c: VBoxContainer, heading: String, choices: Array, current: String, select: Callable) -> void:
	var row := UIKit.hbox(8)
	var name_label := UIKit.colored(I18n.t(heading).to_upper(), BoxUI.MUTED, "Meta")
	name_label.custom_minimum_size.x = 101
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)
	var controls := UIKit.segment(choices, current, func(key: String):
		select.call(key)
		refresh())
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(controls)
	c.add_child(row)


func _advice(read: Dictionary) -> String:
	var diff := absi(int(_f[0].reach_cm - _f[1].reach_cm))
	var own: Dictionary = {} if _round.is_empty() else _round.stats[0]
	var other: Dictionary = {} if _round.is_empty() else _round.stats[1]
	match read.reason:
		"curto": return "O rival tem %d cm a mais de alcance. Entre por trás do jab." % diff
		"longo": return "Use os %d cm de vantagem no alcance. Pontue de fora." % diff
		"atras": return "A luta parece desfavorável. Precisamos tomar a iniciativa."
		"frente": return "Parece que temos vantagem. Pontue sem aceitar a troca."
		"queda": return "Você derrubou o rival. Corte as saídas sem se expor."
		"recuperar": return "Recupere o fôlego. Saia da linha depois de golpear."
		"resposta": return "Entraram %d contragolpes. Encurte as séries e saia de lado." % other.counters
		"costelas": return "%d acertos no tronco. Feche os cotovelos e responda." % other.body
		"jab": return "Você tomou %d jabs. Tire a distância do rival." % other.jab_landed
		"volume": return "O rival ditou o ritmo. Espere a entrada para responder."
		"bloqueio": return "%d golpes pararam na guarda. Varie a altura dos ataques." % own.blocked
		"abertura": return "%d acertos no corpo. Continue buscando essa abertura." % own.body
	return NOTES[_f[0].look.bx_style]


static func _caption(options: Array, value: String) -> String:
	for option in options:
		if option[0] == value:
			return I18n.t(option[1])
	return "—"


func _order_text(order: String, basic: bool) -> String:
	var parts := PackedStringArray()
	var fields := Match.orders(order)
	if basic:
		parts.append(I18n.t(League.PLANS[fields[0]]))
		parts.append(_caption(DEFENSE,fields[1]))
		parts.append(_caption(PACE,fields[2]))
		if not _round.is_empty():
			parts.append(_caption(CARE,fields[3]))
	for i in ADJUST.size():
		if fields[i+4] != "livre":
			parts.append(_caption(ADJUST[i][1],fields[i+4]))
	return "  ·  ".join(parts)


func _names() -> Array:
	return [_f[0].last,_f[1].last]


func _corner_card(c: VBoxContainer) -> void:
	var read: Dictionary = _engine.read_corner(0)
	var tip: Dictionary = _engine.suggest(0)
	var active: bool = tip.order == _order()
	c.add_child(UIKit.ink_card(func(box: VBoxContainer):
		BoxUI.ribbon(box,I18n.t("Técnico   /   R%d") % (_engine.round_no+1),_f[0].last)
		var row := UIKit.hbox(12)
		var note := UIKit.colored(I18n.t(tip.note if tip.note else _advice(read)),Color.WHITE,"Small",true)
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(note)
		var apply := UIKit.button(I18n.t("Em uso" if active else "Aplicar"),"ChipButton",func():
			_use_order(tip.order)
			refresh())
		apply.accessibility_name = I18n.t("Aplicar a recomendação completa do técnico")
		apply.disabled = active
		apply.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(apply)
		box.add_child(row)
		box.add_child(UIKit.colored(_order_text(tip.order,true),BoxUI.GOLD,"Meta",true))
		if read.warning:
			box.add_child(UIKit.colored("Advertência por amarrar. Reincidir pode custar um ponto.", BoxUI.GOLD, "Small", true))
		if not _round.is_empty():
			var metrics := UIKit.hbox(12)
			for spec in [["Fôlego",_round.stamina[0],Color("#53D9B9")],["Inchaço",read.swell,BoxUI.GOLD],["Corte",read.cut,BoxUI.RED]]:
				var tile := UIKit.vbox(4)
				tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var value := clampf(spec[1],0.0,1.0)
				tile.add_child(BoxUI._text("%s  %d%%" % [I18n.t(spec[0]),roundi(value*100)],"Meta",BoxUI.MUTED))
				tile.add_child(UIKit.bar(value,1.0,spec[2],7))
				metrics.add_child(tile)
			box.add_child(metrics)
	, 8))


func _round_review(c: VBoxContainer, final: bool) -> void:
	if _history.is_empty():
		return
	var data: Dictionary = _history[_inspect]
	var options := []
	for i in _history.size():
		options.append([str(i),"R%d" % (i+1)])
	c.add_child(UIKit.scroll_tabs(options,str(_inspect),func(key: String):
		_inspect = int(key)
		refresh()))
	Report.line(c,_f[0].last,"R%d" % data.round,_f[1].last)
	for side in 2:
		if side == 1 and not (final or _mode == "replay"):
			continue
		if not data.calls[side].is_empty():
			BoxUI.ribbon(c,I18n.t("Voz do canto"),_f[side].last,TINT[side])
			BoxUI._note(c,data.calls[side],Color.WHITE)
	Report.detail(c,data,_metric,func(key: String):
		_metric = key
		refresh())
	if final or _mode == "replay":
		var red := Match.orders(data.plans[0])
		var blue := Match.orders(data.plans[1])
		c.add_child(UIKit.separator())
		Report.line(c,League.PLANS[red[0]],"Plano",League.PLANS[blue[0]])
		if _engine.modern:
			var controls := [["Guarda",DEFENSE],["Ritmo",PACE],["Cuidado",CARE]]
			if _engine.pro:
				controls.append_array(ADJUST)
			for i in controls.size():
				if i == 2 and data.round == 1:
					continue
				var choices: Array = controls[i][1]
				Report.line(c,_caption(choices,red[i+1]),controls[i][0],_caption(choices,blue[i+1]))
	if final and data.cards[0] != [0,0]:
		c.add_child(UIKit.separator())
		for i in 3:
			var pts: Array = data.cards[i]
			Report.line(c,str(pts[0]),I18n.t("Jurado %d") % (i+1),str(pts[1]))


func _apply_board(opening := false) -> void:
	var stats: Array = [] if opening else _round.get("stats",[])
	var gas := 1.0 if stats.is_empty() else float(_round.stamina[0])
	_decision = Playbook.choose(_book,stats,0,gas,_engine.round_no+1==_engine.rounds)
	_use_order(Playbook.box_order(_decision.action,_care))


func _open_board() -> void:
	Board.new().open(_f, _engine.rounds-_engine.round_no, func(_side: int, draft: Dictionary):
		_book = draft
		_apply_board(true)
		refresh(),0,true,_book)


func _plan_controls(c: VBoxContainer) -> void:
	if _engine.pro and _mode!="replay":
		var bar := UIKit.hbox(9)
		var coach := UIKit.button(I18n.t("Roteiro do córner" if _book.is_empty() else "Editar roteiro"),"InkButton",_open_board,"tactics")
		coach.name = "Comandar"
		coach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(coach)
		if not _book.is_empty():
			bar.add_child(UIKit.button("Desligar","GhostButton",func():
				_book.clear()
				refresh()))
		c.add_child(bar)
		if not _book.is_empty():
			if _order() == Playbook.box_order(_decision.action,_care):
				c.add_child(Board.note(_decision))
			else:
				BoxUI._note(c,"Ajuste manual neste round. O roteiro volta no próximo intervalo.",BoxUI.GOLD)

	var title := _f[0].last
	if _engine.pro and _row.has("prep"):
		title = I18n.t("Manual") if _changed(_order()) else I18n.t("Plano do camp")
	BoxUI.ribbon(c,I18n.t("Plano de luta"),title)
	for pair in [["equilibrado","pressao","distancia"],["contra","corpo","clinch"]]:
		var row := UIKit.hbox(7)
		for key in pair:
			var b := UIKit.button(I18n.t(League.PLANS[key]),"ChipButton",func():
				_plan = key
				refresh())
			b.add_theme_font_size_override(&"font_size",21)
			b.clip_text = true
			b.toggle_mode = true
			b.button_pressed = key == _plan
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(b)
		c.add_child(row)
	BoxUI._note(c,I18n.t(Camp.TACTICS[_plan][2]))
	if not _engine.modern:
		return
	_options(c,"Guarda",DEFENSE,_guard,func(key: String): _guard = key)
	_options(c,"Ritmo",PACE,_pace,func(key: String): _pace = key)
	if not _round.is_empty():
		_options(c,"Cuidado",CARE,_care,func(key: String): _care = key)
		var care_text := {"corte":"O cuidado reduz o sangramento.", "gelo":"O gelo reduz o inchaço em 28%.", "folego":"Recupere gás extra. O dano no tronco reduz o ganho."}
		BoxUI._note(c,I18n.t(care_text[_care]),BoxUI.GOLD)
	if _engine.pro:
		var text := _order_text(_order(),false)
		BoxUI.ribbon(c,I18n.t("Ajustes em uso"),I18n.t("Livre") if text.is_empty() else text)


func _advanced(c: VBoxContainer) -> void:
	BoxUI.ribbon(c,I18n.t("R%d   /   %s") % [_engine.round_no+1,I18n.t(League.PLANS[_plan])],_f[0].last)
	for i in ADJUST.size():
		_options(c,ADJUST[i][0],ADJUST[i][1],_extra[i],func(key: String): _extra[i] = key)
		BoxUI._note(c,I18n.t(EFFECT.get(_extra[i],FREE[i])),BoxUI.GOLD if _extra[i] != "livre" else BoxUI.MUTED)
	BoxUI.ribbon(c,I18n.t("Árbitro"),I18n.t(_engine.referee_name()))
	var reset_extra := UIKit.button(I18n.t("Deixar os quatro ajustes livres"),"GhostButton",func():
		_extra.fill("livre")
		refresh())
	reset_extra.disabled = _extra.count("livre") == 4
	c.add_child(reset_extra)


func _automation(c: VBoxContainer) -> void:
	if _row.has("prep"):
		var camp_order := Camp.next_order(_row.prep,_engine)
		var policy: String = _row.prep.get("policy","coach")
		var active := camp_order == _order()
		var title := I18n.t("Camp em uso") if active else I18n.t("Voltar ao camp")
		var shortcut := UIKit.button("%s   /   %s" % [title,I18n.t(League.PLANS[Match.instructions(camp_order)[0]])],"GhostButton",func():
			_use_order(camp_order)
			refresh())
		shortcut.disabled = active
		c.add_child(shortcut)
		if _engine.round_no + 1 == _engine.rounds:
			return
		if _engine.pro and not active:
			BoxUI._note(c,I18n.t("Ao lutar este round, você mantém a ordem para o próximo intervalo, inclusive ao recarregar."),BoxUI.GOLD)
		BoxUI.ribbon(c,I18n.t("Ao simular"),I18n.t(Camp.POLICIES[policy]))
		BoxUI._note(c,I18n.t(Camp.POLICY_INFO[policy]))
	if _engine.pro and _engine.round_no + 1 < _engine.rounds:
		BoxUI._note(c,I18n.t("“Até o fim” usa a ordem atual neste round. Nos seguintes, o camp assume.") if _row.has("prep") else I18n.t("“Até o fim” usa a ordem atual neste round. Nos seguintes, o técnico assume."))


func _corner(c: VBoxContainer) -> void:
	var split := BoxUI.wide()
	var sections := BoxUI.columns(c)
	var overview: VBoxContainer = sections[0]
	var controls: VBoxContainer = sections[1]
	var first := _round.is_empty()
	if _mode != "replay":
		var tabs := [["plan","Plano"]]
		if _engine.pro:
			tabs.append(["advanced","Ajustes"])
		if not first:
			tabs.append(["read","Análise"])
		if tabs.size() > 1:
			controls.add_child(UIKit.segment(tabs,_panel,func(tab: String):
				_panel = tab
				refresh()
				scroll().scroll_vertical = 0))
	if first and (split or _panel != "advanced"):
		overview.add_child(UIKit.ink_card(func(box: VBoxContainer): BoxUI.faceoff(box,_world,_f[0],_f[1],content_width()-40)))
		Report.line(overview,"%d / %d" % [_f[0].height_cm,_f[0].reach_cm],"Altura / alcance (cm)","%d / %d" % [_f[1].height_cm,_f[1].reach_cm])
	if not first and (split or _panel != "advanced"):
		Report.reading(overview,_history,_names())
		if split or _panel == "read":
			BoxUI._note(overview,I18n.t("Estimativa por acertos, golpes limpos, quedas e descontos. Os jurados só revelam as notas no fim."))
	if _mode != "replay" and _engine.modern and (split or _panel == "plan"):
		_corner_card(overview)
	if split and not first:
		Report.line(overview,_f[0].last,I18n.t("Round %d") % _round.round,_f[1].last)
		Report.overview(overview,_round)
		Report.line(overview,"%d%%" % roundi(_round.stamina[0]*100),"Fôlego","%d%%" % roundi(_round.stamina[1]*100))
		overview.add_child(UIKit.button("Mapa de danos","GhostButton",_open_damage))
	if _panel == "read":
		if first:
			controls.add_child(UIKit.label("Reprise com as instruções originais dos dois cantos.","Small",true))
		else:
			_round_review(controls,false)
			if not split:
				controls.add_child(UIKit.button("Mapa de danos","GhostButton",_open_damage))
	else:
		if _panel == "advanced":
			_advanced(controls)
		else:
			_plan_controls(controls)
		_automation(controls)
	var actions := UIKit.hbox(10)
	var next := UIKit.button("Round %d" % (_engine.round_no+1),"PrimaryButton",_start_round,"play")
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(next)
	if _mode != "replay":
		var skip := UIKit.button("Simular R%d" % (_engine.round_no+1) + ("   [R]" if PC.enabled() else ""),"GhostButton",_simulate_one)
		skip.tooltip_text = "Simular apenas este round e voltar ao canto"
		skip.accessibility_name = skip.tooltip_text
		actions.add_child(skip)
	actions.add_child(UIKit.button("Resultado" if _mode == "replay" else "Até o fim","GhostButton",_resolve))
	footer().add_child(actions)


func _next(auto := false) -> void:
	var plans: Array = _row.plans
	var pair := [_plan,"equilibrado"]
	if _mode == "replay":
		pair = plans[_engine.round_no] if _engine.round_no < plans.size() else ["",""]
	elif _engine.modern:
		var order := _order()
		if auto:
			order = Camp.next_order(_row.prep,_engine) if _row.has("prep") else ""
		if not _book.is_empty():
			if auto:
				_care = Match.orders(order)[3] if not order.is_empty() else "folego"
				_apply_board()
				order = _order()
			elif order != Playbook.box_order(_decision.action,_care):
				_decision = {"reason":"Ajuste no intervalo","rule":0,"action":"manual"}
		_manual = _changed(order)
		pair = [order, ""]
	elif _engine.round_no > 0:
		# O outro canto administra o gás, reage à desvantagem e
		# procura responder à última instrução do jogador.
		var behind := 0
		for card in _engine.cards:
			behind += int(card[0])-int(card[1])
		if _round.stamina[1] < 0.32 and _engine.round_no < _engine.rounds - 1:
			pair[1] = "clinch"
		elif behind > 2 and _engine.round_no * 2 >= _engine.rounds:
			pair[1] = "pressao"
		elif _round.plans[0] == "pressao":
			pair[1] = "contra"
		elif _round.damage[1] > 0.56:
			pair[1] = "distancia"
	_round = _engine.run_round(pair[0],pair[1])
	_plans.append(_round.plans.duplicate())


func _start_round() -> void:
	if _state != "corner":
		return
	_next()
	_index = 0
	_choosing_call = false
	_clock = 0
	_paused = false
	_shown = 0
	_state = "live"
	scroll().scroll_vertical = 0
	refresh()
	if AppSettings.fight_theater and not _full:
		_expand()
	_feed()
	set_process(true)


func _ring_height() -> float:
	return clampf(UILayout.viewport.y - 204.0, 300.0, 886.0) if PC.enabled() else clampf(content_width() * 0.68, 250, 536)


func _input(event: InputEvent) -> void:
	if not PC.enabled() or UIManager.current() != self or UIManager.has_modal():
		return
	if not event is InputEventKey or not event.pressed or event.echo or event.alt_pressed or event.is_command_or_control_pressed():
		return
	if _state == "corner" and _mode != "replay" and event.keycode == KEY_R:
		_simulate_one()
		get_viewport().set_input_as_handled()
		return
	if _state != "live":
		return
	match event.keycode:
		KEY_SPACE: _pause()
		KEY_T: _choose_full()
		KEY_C:
			if _can_call():
				_call_menu()
			else:
				return
		_: return
	get_viewport().set_input_as_handled()


func _show_ring(c: VBoxContainer) -> void:
	_desk_slot = null
	if PC.enabled():
		var split := UIKit.hbox(24)
		c.add_child(split)
		_desk_slot = UIKit.vbox(0)
		_desk_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		split.add_child(_desk_slot)
		c = UIKit.vbox(22)
		c.custom_minimum_size.x = clampf(UILayout.viewport.x * 0.30, 416.0, 536.0)
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		split.add_child(c)
	_stage = FightStage2D.new()
	_stage.setup_boxing(_world,_f[0],_f[1],String(_row.get("stage","title" if _row.title else "ranked")))
	_stage.event_shown.connect(_on_event_shown)
	_display = _stage
	if AppSettings.fight_view == "octagon3d":
		var view := FightView3D.new()
		view.setup(_stage, _stage._org, _stage.logo)
		_display = view
	_display.custom_minimum_size.y = _ring_height()
	_stage.intro = _engine.round_no == 1 and _mode != "replay"
	_stage.walkout = false
	_stage.time_scale = SPEED[_speed]
	_stage.clip_contents = true
	if _desk_slot != null:
		_desk_slot.add_child(_display)
	else:
		c.add_child(_display)
	var header := UIKit.hbox(12)
	for i in 2:
		if i == 1:
			_time = UIKit.colored("",BoxUI.GOLD,"Section")
			_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			header.add_child(_time)
		header.add_child(BoxUI._text(_f[i].last,"Section",TINT[i],HORIZONTAL_ALIGNMENT_LEFT if i==0 else HORIZONTAL_ALIGNMENT_RIGHT))
	c.add_child(header)
	_score.clear()
	_gauge.clear()
	var gas := UIKit.hbox(14)
	for i in 2:
		var bar := UIKit.bar(100,100,TINT[i],8)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN if i else ProgressBar.FILL_BEGIN_TO_END
		_gauge.append(bar)
		gas.add_child(bar)
	c.add_child(gas)
	var punches := UIKit.hbox(4)
	for i in 2:
		if i == 1:
			punches.add_child(UIKit.colored("CONECTADOS",BoxUI.MUTED,"Meta"))
		var stat := BoxUI._text("0 / 0","Section",TINT[i],HORIZONTAL_ALIGNMENT_LEFT if i==0 else HORIZONTAL_ALIGNMENT_RIGHT)
		punches.add_child(stat)
		_score.append(stat)
	c.add_child(punches)
	_label = BoxUI._text("","Meta",BoxUI.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	c.add_child(_label)
	var speeds := [["0","Normal"],["1","2×"],["2","6×"]]
	c.add_child(UIKit.segment(speeds,str(_speed),func(k: String):
		_speed = int(k)
		_stage.time_scale = SPEED[_speed]))
	_map_button = UIKit.button("Mapa de danos","GhostButton",_open_damage)
	_map_button.disabled = true
	var tools := UIKit.hbox(8)
	_map_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(_map_button)
	if _engine.pro and _mode != "replay":
		_call_button = UIKit.button(I18n.t("Córner") + ("   [C]" if PC.enabled() else ""), "InkButton", _call_menu)
		_call_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_call_button.accessibility_name = I18n.t("Instrução ao vivo")
		tools.add_child(_call_button)
	c.add_child(tools)
	var actions := UIKit.hbox(9)
	_pause_button = UIKit.button("Pausar","GhostButton",_pause)
	_pause_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_pause_button)
	actions.add_child(UIKit.button("Tela cheia","GhostButton",_choose_full))
	actions.add_child(UIKit.button("Pular round","InkButton",_skip))
	footer().add_child(actions)


## Escolha de quem assiste: vale para os próximos rounds e lutas, como no MMA.
func _choose_full() -> void:
	if _choosing_call:
		_finish_call()
	_expand()
	AppSettings.fight_theater = _full
	AppSettings.save_settings()


func _expand() -> void:
	if _full:
		_stage.bug = {}
		_stage.set_theater(false)
		Theater.spread(_overlay, false)
		_display.size_flags_vertical = Control.SIZE_FILL
		_display.custom_minimum_size.y = _ring_height()
		if _desk_slot != null:
			_display.reparent(_desk_slot, false)
		else:
			_display.reparent(content(), false)
			content().move_child(_display, 2)
		_theater = null
		_overlay.queue_free()
		_full = false
		return
	_full = true
	_overlay = ColorRect.new()
	_overlay.color = Color.BLACK
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge := Theater.spread(_overlay, true)
	_wide = UIKit.vbox(0)
	_overlay.add_child(_wide)
	_overlay.resized.connect(_layout_wide)
	_theater = Theater.new()
	_theater.action.connect(_theater_action)
	_overlay.add_child(_theater)
	_layout_wide()
	_display.custom_minimum_size.y = 0
	_display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_display.reparent(_wide,false)
	_stage.set_scorebug({"a":_f[0].last,"b":_f[1].last,"rounds":_engine.rounds})
	_stage.set_clock(_engine.round_no,Fmt.clock(maxf(0, _engine.limit - _clock)))
	# Com o aparelho em pé a luta deita na tela: o recorte do alto fica à esquerda do quadro.
	_stage.set_theater(true, AppSettings.theater_score, Vector2(edge.position.y, 0.0) if _upright() else edge.position)
	_theater_buttons()


func _upright() -> bool:
	return UILayout.viewport.y > UILayout.viewport.x


func _theater_buttons() -> void:
	if _theater == null:
		return
	if _choosing_call:
		# O jogo já está girado no celular. A escolha acompanha a orientação
		# da imagem e ocupa a mesma barra, inclusive em aparelhos estreitos.
		_theater.set_buttons([["sair","","Jab + giro"],["cortar","","Cerco"],
			["pare","","Amarrar"],["baixo","","Corpo"],["agora","","Ritmo +"],["cancel","","Voltar"]],true)
	else:
		var items := [["pause", "", "Continuar" if _paused else "Pausar"],
			["speed", "", ["1×", "2×", "6×"][_speed]], ["score", "", "Placar"]]
		if _can_call():
			items.append(["call","","Córner"])
		items.append_array([["skip", "", "Pular"], ["exit", "", "Painéis"]])
		_theater.set_buttons(items,true)
	_theater.pin(_paused)


func _finish_call() -> void:
	_choosing_call = false
	if _resume_call and _paused:
		_pause()
	else:
		_theater_buttons()


func _theater_action(command: String) -> void:
	if _choosing_call:
		if command != "cancel" and not _call(command):
			UIManager.toast(I18n.t("Não foi possível transmitir a instrução."))
		_finish_call()
		return
	match command:
		"call": _call_menu()
		"pause": _pause()
		"speed":
			_speed = (_speed + 1) % SPEED.size()
			_stage.time_scale = SPEED[_speed]
			_theater_buttons()
		"score":
			AppSettings.theater_score = not AppSettings.theater_score
			AppSettings.save_settings()
			_stage.set_theater(true, AppSettings.theater_score, _stage.theater_inset)
			_theater_buttons()
		"skip": _skip()
		"exit": _choose_full()


func _layout_wide() -> void:
	if not _full:
		return
	var bounds := _overlay.size
	var upright := bounds.y > bounds.x
	_wide.rotation = PI * 0.5 if upright else 0.0
	_wide.position = Vector2(bounds.x,0) if upright else Vector2.ZERO
	_wide.size = Vector2(bounds.y,bounds.x) if upright else bounds
	# Os comandos giram junto com a imagem, dentro da área segura.
	var edge := Theater.insets()
	var free := Rect2(edge.position, bounds - edge.position - edge.size)
	_theater.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_theater.rotation = _wide.rotation
	_theater.position = Vector2(free.end.x, free.position.y) if upright else free.position
	_theater.size = Vector2(free.size.y, free.size.x) if upright else free.size


func _pause() -> void:
	_choosing_call = false
	_paused = not _paused
	_pause_button.text = "Continuar" if _paused else "Pausar"
	_stage.set_process(not _paused)
	if _display is FightView3D:
		(_display as FightView3D).play_motion(not _paused)
	_theater_buttons()


func _can_call() -> bool:
	return _state == "live" and _mode != "replay" and _engine.pro and not _plans.is_empty() and "@" not in _plans.back()[0] and _clock < _engine.limit - 3.0


func _call_menu() -> void:
	if not _can_call() or UIManager.has_modal():
		return
	if _full:
		if _choosing_call:
			_finish_call()
			return
		_resume_call = not _paused
		if _resume_call:
			_pause()
		_choosing_call = true
		_theater_buttons()
		return
	var resume := not _paused
	if resume:
		_pause()
	var box := UIKit.vbox(10)
	box.add_child(UIKit.section_header(I18n.t("Instrução ao vivo")))
	box.add_child(UIKit.label(I18n.t("Uma chamada por round. O atleta precisa ouvir e terminar a troca antes de reagir."),"Small",true))
	var actions := {
		"sair":"Dobre o jab, gire e proteja a cabeça.",
		"cortar":"Finte e feche a rota de fuga. Pressione se o rival sentir.",
		"pare":"Amarre na curta. O árbitro pode descontar pontos.",
		"baixo":"Comece no peito e tire o espaço do rival.",
		"agora":"Plante os pés e acelere nos 30 segundos finais."}
	for key: String in Match.CALLS:
		box.add_child(UIKit.menu_row("glove",I18n.t(Match.CALLS[key]),I18n.t(actions[key]),func():
			var ok := _call(key)
			UIManager.close_modal()
			if not ok:
				UIManager.toast(I18n.t("Não foi possível transmitir a instrução."))))
	var dialog := UIManager.show_modal(box,true)
	dialog.tree_exited.connect(func():
		if is_inside_tree() and _state == "live" and resume and _paused:
			_pause(), CONNECT_ONE_SHOT)


## A transmissão tem uma fila de poses. Refazer só o futuro mantém inclusive
## as referências dos lances já entregues ao palco e o relógio em andamento.
func _call(key: String) -> bool:
	if not _can_call() or not Match.CALLS.has(key):
		return false
	var updated: Array = _plans.back().duplicate()
	updated[0] = "%s@%d.%s" % [updated[0],ceili(_clock + 1.0),key]
	if not Match.valid_plan(updated[0],true):
		return false
	var engine = _league.open_match(_row)
	for n in _plans.size()-1:
		engine.run_round(_plans[n][0],_plans[n][1])
	var rd: Dictionary = engine.run_round(updated[0],updated[1])
	if rd.is_empty() or rd.beats.size() < _index:
		return false
	for n in _index:
		var known: Dictionary = _round.beats[n]
		var fresh: Dictionary = rd.beats[n]
		if known.type != fresh.type or known.t != fresh.t or known.side != fresh.side or known.get("k","") != fresh.get("k",""):
			return false
		rd.beats[n] = known
	_engine = engine
	_round = rd
	_plans[-1] = updated
	_call_button.disabled = true
	_call_button.text = I18n.t("Enviada")
	_label.text = I18n.t(Match.CALLS[key])
	return true


func _feed() -> void:
	var beats: Array = _round.beats
	while _index < beats.size() and beats[_index].t <= _clock + 0.001:
		_stage.add_beat(beats[_index])
		_index += 1
	_show_clock()


func _on_event_shown(beat: Dictionary) -> void:
	if _state != "live" or _shown >= _round.beats.size() or not is_same(beat,_round.beats[_shown]):
		return
	_shown += 1
	for voice: Dictionary in beat.get("calls",[]):
		if voice.side == 0:
			if is_instance_valid(_call_button):
				_call_button.text = I18n.t("Recebida")
			UIManager.toast(I18n.t("Córner") + "   •   " + I18n.t(Match.CALLS[voice.key]))
	_map_button.disabled = false
	if beat.type == "golpe":
		var action := String(FightEngine.STRIKE_NAMES.get(beat.k,"um soco")).trim_prefix("um ").trim_prefix("uma ")
		var label := "Acerto" if beat.hit else "Esquiva"
		match String(beat.get("impact_kind","")):
			"guard": label = "Na guarda"
			"glance": label = "Raspão"
			"damped": label = "Parcial"
		_label.text = "%s   •   %s   /   %s" % [_f[beat.side].last,action,label]
	elif beat.type == "kd":
		_label.text = "Knockdown   •   " + _f[beat.side].last
	elif beat.has("sanction"):
		_label.text = ("Advertência" if beat.sanction == "warning" else "−1 ponto") + "   •   " + _f[beat.offender].last
	for i in 2:
		var stats: Dictionary = beat.stats[i]
		_score[i].text = "%d / %d" % [stats.landed,stats.thrown]
		_gauge[i].value = float(beat.stamina[i])*100.0


func _store_damage() -> void:
	if not _book.is_empty():
		_debrief.append(Playbook.record(_round.round,0,_round.stats,_decision))
	_reports.append(DamageMap.boxing_round(_round.beats,_round.beats.size(),int(_engine.limit)))
	_history.append({"stats":_round.stats,"round":_round.round,"plans":_round.plans,
		"cards":_round.cards,"stamina":_round.stamina,"damage":_round.damage,"calls":Report.instructions(_round)})
	_inspect = _history.size() - 1


func _open_damage() -> void:
	var rounds := _reports.duplicate()
	var live := _state == "live"
	if live:
		if _shown == 0:
			return
		rounds.append(DamageMap.boxing_round(_round.beats,_shown,int(_engine.limit)))
	if rounds.is_empty():
		return
	var resume := live and not _paused
	if resume:
		_pause()
	var modal := DamageMap.show_boxing(_f[0],_f[1],rounds,resume,int(_engine.limit))
	if resume:
		modal.tree_exited.connect(func():
			if _state == "live" and _paused and is_instance_valid(_stage):
				_pause(), CONNECT_ONE_SHOT)


func _show_clock() -> void:
	var remaining := Fmt.clock(maxf(0, _engine.limit - _clock))
	if _clock >= _engine.limit - 3.0 and is_instance_valid(_call_button):
		_call_button.disabled = true
		if _full and _theater.button("call") != null:
			_theater_buttons()
	_time.text = "R%d   %s" % [_engine.round_no,remaining]
	_stage.set_clock(_engine.round_no,remaining)


func _process(delta: float) -> void:
	if _state != "live" or _paused or not is_instance_valid(_stage):
		return
	if _stage.holding() or not _stage.replay.is_empty():
		return
	if _stage.is_counting():
		_clock = clampf(_stage.count_clock(),_clock,_round.time)
		_show_clock()
		return
	_clock = minf(_round.time, _clock + delta * SPEED[_speed])
	_feed()
	if _index >= _round.beats.size() and _stage.idle():
		_complete()


func _skip() -> void:
	if _state != "live":
		return
	_stage.skip()
	_complete()


func _complete() -> void:
	set_process(false)
	_store_damage()
	if _full:
		_expand()
	_stage.set_process(false)
	_stage = null
	_after_round()


func _simulate_one() -> void:
	if _state != "corner" or _mode == "replay":
		return
	_next()
	_store_damage()
	_after_round()


func _after_round() -> void:
	if _engine.result.is_empty():
		_state = "corner"
		if _row.has("prep") and _mode == "career" and not _manual:
			_use_order(Camp.next_order(_row.prep,_engine))
		if not _book.is_empty():
			_apply_board()
		_panel = "read" if _mode == "replay" else "plan"
		if _mode == "career":
			_row.plans = _plans.duplicate(true)
			_save_error = not _league.save(_write_path)
		refresh()
		scroll().scroll_vertical = 0
	else:
		_commit()


func _resolve() -> void:
	if _state != "corner":
		return
	var auto := false
	while _engine.result.is_empty():
		_next(auto)
		auto = true
		_store_damage()
	_commit()


func _commit() -> void:
	_state = "done"
	if _mode == "career":
		_row = _league.finish(_engine.result,_plans)
		_save_error = not _league.save(_write_path)
	scroll().scroll_vertical = 0
	refresh()


func _payment(c: VBoxContainer) -> void:
	var f := _league.w.fighter(_league.player)
	c.add_child(UIKit.section_header("Acerto da luta"))
	BoxUI.ribbon(c,"Garantia " + BoxUI.cash(_row.gross), "Equipe e camp  −" + BoxUI.cash(_row.cost))
	if _row.get("win_bonus", 0) > 0:
		BoxUI.ribbon(c,"Bônus de vitória",BoxUI.cash(_row.get("bonus",0)))
	BoxUI.ribbon(c,"Líquido",BoxUI.cash(_row.net))
	if _row.has("prep"):
		BoxUI.ribbon(c,Camp.STAFF[_row.prep.staff],"Entrada já incluída   " + BoxUI.cash(_row.advance))
		BoxUI.ribbon(c,"Caixa atual",BoxUI.cash(_league.balance))
		BoxUI.ribbon(c,"Próxima luta","Carga   %d / 7" % _row.fatigue)
		var pause := maxi(0,f.rest_until - _league.w.week)
		BoxUI._note(c,"%d semanas de repouso obrigatório antes do próximo camp. Depois, prolongue o treino ou contrate fisioterapia para reduzir o desgaste." % pause)


func _verdict(c: VBoxContainer) -> void:
	var result: Dictionary = _engine.result
	var cols := BoxUI.columns(c)
	c = cols[0]
	var name_win := _f[result.winner].display_name() if result.winner >= 0 else I18n.t("Empate")
	var label := I18n.t(BoxUI.METHOD[result.method])
	c.add_child(UIKit.ink_card(func(box: VBoxContainer):
		var row := UIKit.hbox(14)
		if result.winner >= 0:
			row.add_child(BoxUI._face(_world,_f[result.winner],128 if BoxUI.wide() else 102))
		var info := UIKit.vbox(5)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.add_child(BoxUI._text(name_win,"Screen",Color.WHITE))
		info.add_child(BoxUI._text("%s   •   R%d   %s" % [label,result.round,Fmt.clock(result.time)],"Small",BoxUI.GOLD))
		if not result.method in ["KO","TKO"]:
			var scores := PackedStringArray()
			for pair in result.cards:
				scores.append("%d–%d" % pair)
			info.add_child(BoxUI._text("    /    ".join(scores),"Section",Color.WHITE))
		row.add_child(info)
		box.add_child(row)
		BoxUI._note(box,Report.outcome(result,_round.beats,_names()),Color.WHITE)))
	if not _debrief.is_empty():
		c.add_child(Board.report(_debrief,_f[0].short_name(),true))
	if _mode == "career":
		var f := _league.w.fighter(_league.player)
		BoxUI.ribbon(c,"Cartel " + f.record_text(), ("Campeã" if f.is_female() else "Campeão") if _league.rank_of(f.id) == 0 else "#%d no mundo" % _league.rank_of(f.id))
	if BoxUI.wide():
		Report.line(c,_f[0].last,"Total",_f[1].last)
		Report.overview(c,result)
		c.add_child(UIKit.button("Mapa de danos","GhostButton",_open_damage))
	c = cols[1]
	var tabs := [["evolution","Evolução"],["judges","Súmulas"],["round","Rounds"]]
	if _mode == "career":
		tabs.append(["payment","Bolsa"])
	c.add_child(UIKit.segment(tabs,_report,func(key: String):
		_report = key
		refresh()
		scroll().scroll_vertical = 0))
	match _report:
		"evolution":
			Report.evolution(c,_history,_names())
			if _mode == "career":
				Report.training(c,result)
			if not BoxUI.wide():
				c.add_child(UIKit.separator())
				Report.line(c,_f[0].last,"Total",_f[1].last)
				Report.overview(c,result)
		"judges":
			Report.line(c,_f[0].last,"Notas",_f[1].last)
			Report.scorecards(c,_history,result,_engine.judge_names(),_engine.referee_name())
		"round": _round_review(c,true)
		"payment": _payment(c)
	if not BoxUI.wide():
		c.add_child(UIKit.button("Mapa de danos","GhostButton",_open_damage))
	var buttons := UIKit.hbox(10)
	var again := UIKit.button("Reprise","GhostButton",func():
		_mode = "replay"
		_row = _row.duplicate(true)
		_row.plans = _plans.duplicate(true)
		_rebuild()
		refresh()
		scroll().scroll_vertical = 0)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(again)
	var close := UIKit.button("Voltar","PrimaryButton",_leave)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(close)
	footer().add_child(buttons)
