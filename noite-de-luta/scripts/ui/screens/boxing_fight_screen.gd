extends BaseScreen
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Playbook := preload("res://scripts/systems/corner_book.gd")
## Transmissão, instruções de intervalo e reprises do circuito de boxe.
## O relógio só revela os dados que já chegaram ao ringue.
## Desde a 4.23, durante o round ficam só o ringue, o placar e as ordens do córner. Velocidade, danos,
## tela cheia e pular moram na pausa (`PauseMenu`), a faixa conta o que a ordem rendeu e a luta
## para nos momentos decisivos (`BoxingMoments`).
const PC := preload("res://scripts/ui/pc_controls.gd")
const Theater := preload("res://scripts/ui/components/fight_theater.gd")
const BoxUI = preload("res://scripts/ui/screens/boxing_screen.gd")
const League = preload("res://scripts/systems/boxing_world.gd")
const Camp := preload("res://scripts/systems/boxing_camp.gd")
const Match = preload("res://scripts/systems/boxing_match.gd")
const Report := preload("res://scripts/ui/components/boxing_report.gd")
const Moments := preload("res://scripts/systems/boxing_moments.gd")
const EchoStrip := preload("res://scripts/ui/components/fight_echo.gd")
const MomentCard := preload("res://scripts/ui/components/fight_moment.gd")
const RingPlay := preload("res://scripts/ui/components/ring_play.gd")
const CornerHands := preload("res://scripts/ui/components/corner_hands.gd")
## O nome curto de cada ordem, do jeito que se grita do canto.
const SHOUTS := [["sair","Jab!"],["cortar","Cerca!"],["pare","Amarra!"],["baixo","Corpo!"],["agora","Acelera!"]]
## Segundos de luta até a faixa contar o que a ordem rendeu.
const ORDER_S := 35.0
## Espera máxima para o golpe terminar na imagem antes de a folha abrir.
const MOMENT_WAIT_S := 2.6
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
var _choosing_call := false
var _echo: EchoStrip
var _calls_row: HBoxContainer
## Momento deste round, a memória da luta, a folha aberta e a ordem que a faixa está medindo.
var _memo := Moments.memo()
var _moment := {}
var _moment_wait := 0.0
var _moment_card: MomentCard
var _order_out := {}
var _decided: Array = []
var _slow_until := -1.0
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
var _time: Label
var _score := []
var _gauge := []
var _shown := 0
var _reports := []
var _write_path := League.PATH
var _save_error := false
var _full := false
## Depois do último lance o ringue fica no ar para o anúncio do vencedor, o cinturão e a entrevista (4.36).
var _ceremony_t := 0.0
## Quem abriu a luta de exibição (o torneio) recebe o resultado uma vez.
var _done := Callable()
var _ceremony_tail := 0.0
const CEREMONY_MAX_S := 75.0
var _overlay: Control
var _wide: VBoxContainer
var _theater: Theater
var _desk_slot: VBoxContainer
## Round jogado no controle: a imagem com os comandos, o motor da luta jogada, as ordens do round aberto e os lances dos
## rounds jogados, que só vivem nesta sessão para a reprise.
var _live: RingPlay
var _duel: FightEngine
var _orders_open: Array = []
var _reels := {}
## Fita do replay da pausa, e a luta a que ela pertence.
var _tape: FightTape
var _tape_of: RefCounted
## O gelo e o cotonete na mão de quem só assiste, aberto pelo painel.
var _hands: CornerHands
## De quem o médico já cuidou neste intervalo: [round, lados].
var _examined := [0,[]]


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
	_done = p.get("done",Callable())
	_world.week = int(_row.week)
	for k in ["red","blue"]:
		var f := Fighter.from_dict(_row[k].duplicate(true))
		_world.fighters[f.id] = f
		_f.append(f)
	_rebuild()


func _rebuild() -> void:
	_engine = _league.open_match(_row)
	_engine.reels = _reels
	_duel = null
	_examined = [0,[]]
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
	_memo = Moments.memo()
	_decided.clear()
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
	_close_hands()
	if _live != null:
		_live.hold(true)
	if _full:
		Theater.spread(_overlay, false)
	if is_instance_valid(_stage):
		_stage.set_process(false)
	if _save_error:
		_league.save(_write_path)


## Voltar sai da tela cheia antes de sair da luta.
func editor_back() -> bool:
	if is_instance_valid(_moment_card):
		_moment_card.leave()
		return true
	if _hands != null:
		_hands.finish()
		return true
	if _live != null:
		_live.back()
		return true
	if _state in ["live", "ceremony"]:
		_pause_menu()
		return true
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
	if _state in ["live", "ceremony"] and is_instance_valid(_stage):
		if not _full and _live == null:
			_display.custom_minimum_size.y = _ring_height()
			_fit_ring.call_deferred()
		return
	var c := reset()
	c.add_theme_constant_override(&"separation",UITokens.S1 + 2 if _state == "live" else 9)
	_margin_node.add_theme_constant_override(&"margin_bottom",0 if _state == "live" else UITokens.S6)
	var label := ("TORNEIO" if _row.has("cup") else "EXIBIÇÃO") if _mode == "friendly" else ("CAGEPULSE TV" if _mode == "replay" else BoxUI.stage_name(_row).to_upper())
	BoxUI.heading(c,_leave,label)
	if _state != "live" or PC.enabled():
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
			if _mode != "replay":
				# Uma vez por intervalo: o minuto é um só.
				var cared: bool = _engine.record(_engine.round_no+1).has("care")
				var treat := UIKit.button(I18n.t("Rosto tratado neste intervalo" if cared else "Tratar o rosto com a mão"),"GhostButton" if cared else "InkButton",_tend_here)
				treat.name = "Tratar"
				treat.disabled = cared
				box.add_child(treat)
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
		BoxUI.faceoff(overview,_world,_f[0],_f[1],_row)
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
	var next: Button
	if _mode == "replay":
		next = UIKit.button("Round %d" % (_engine.round_no+1),"PrimaryButton",_start_round,"play")
	else:
		# Lutar é a escolha da frente. Assistir continua a um toque, round a round.
		next = UIKit.button(I18n.t("Lutar o R%d") % (_engine.round_no+1),"PrimaryButton",_fight_round,"glove")
		next.name = "Lutar"
		next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(next)
		next = UIKit.button(I18n.t("Assistir"),"InkButton",_start_round,"play")
		next.name = "Assistir"
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(next)
	if _mode != "replay":
		footer().add_child(actions)
		actions = UIKit.hbox(10)
		actions.alignment = BoxContainer.ALIGNMENT_CENTER
		var skip := UIKit.button("Simular R%d" % (_engine.round_no+1) + ("   [R]" if PC.enabled() else ""),"GhostButton",_simulate_one)
		skip.tooltip_text = "Simular apenas este round e voltar ao canto"
		skip.accessibility_name = skip.tooltip_text
		actions.add_child(skip)
	actions.add_child(UIKit.button("Resultado" if _mode == "replay" else "Até o fim","GhostButton",_resolve))
	footer().add_child(actions)


## Devolve se a luta acabou no médico, antes de o round abrir.
func _next(auto := false) -> bool:
	# Quem segue sem lutar também passa pelo médico, só que fora da tela.
	for found: Dictionary in _called():
		var answer := _answer(found,FightEngine.Doctor.reads(found.chart,0.0))
		if answer.answer == FightEngine.Doctor.STOP:
			_round = _engine.halt(found.side,found.kind)
			_row.played = _engine.played.duplicate(true)
			return true
	var pair := _orders(auto)
	_round = _engine.run_round(pair[0],pair[1])
	_plans.append(_round.plans.duplicate())
	return false


## As ordens dos dois cantos para o próximo round.
func _orders(auto := false) -> Array:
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
	return pair


func _start_round() -> void:
	if _state != "corner":
		return
	if _mode == "replay" and _engine.record(_engine.round_no + 1).has("b") and not _reels.has(_engine.round_no + 1):
		# Os lances de um round jogado em outra sessão não ficam no arquivo. A reprise segue pelos números dele.
		_next()
		_store_damage()
		_after_round()
		return
	# A conta do córner é a dos rounds já vistos: o round novo ainda não aconteceu para ele.
	var trend := int(_engine.read_corner(0).trend) if _engine.pro and _mode != "replay" else 0
	var halted := _next()
	_moment = Moments.find(_round,_engine.rounds,trend,_memo,_names()) if _engine.pro and _mode != "replay" and not halted else {}
	_moment_wait = 0.0
	_order_out = {}
	_slow_until = -1.0
	_index = 0
	_choosing_call = false
	_clock = 0
	if halted:
		# Só falta ver o fim.
		_index = _round.beats.size() - 2
		_clock = _round.time
	_paused = false
	_shown = 0
	_state = "live"
	scroll().scroll_vertical = 0
	refresh()
	if AppSettings.fight_theater and not _full:
		_expand()
	_feed()
	set_process(true)


# --- Round no controle ---------------------------------------------------------------------

func _fight_round() -> void:
	if _state != "corner" or _mode == "replay":
		return
	_state = "live"
	# Quem conduz o round é o ringue; a fila de lances prontos da tela espera o resultado.
	set_process(false)
	scroll().scroll_vertical = 0
	refresh()
	_live = RingPlay.new()
	_live.title = _mode != "friendly" and not (_row.get("belts",[]) as Array).is_empty() or bool(_row.get("title",false))
	add_child(_live)
	_live.mount(_stage,_display)
	_live.round_over.connect(_played_over)
	_live.gave_up.connect(_gave_up)
	_live.tended.connect(_tended)
	_live.plan.connect(_leave_ring)
	_see_doctor(_begin_played)


func _begin_played() -> void:
	_open_played()
	_live.begin(_engine,_duel)


## Abre o round na luta do circuito: descanso, cuidado do canto e as ordens que o rival vai cumprir.
func _open_played() -> void:
	var pair := _orders(false)
	_orders_open = _engine.open_round(pair[0],pair[1])
	_ready_duel()


func _ready_duel() -> void:
	if _duel == null:
		_duel = Match.Bout.engine(_engine,_f[0],_f[1],AppSettings.fight_level,_engine.round_no)


# --- Médico --------------------------------------------------------------------------------

## Quem ele ainda quer ver antes do próximo round.
func _called() -> Array:
	if _mode == "replay" or not _engine.record(_engine.round_no).has("b") or not _engine.result.is_empty():
		return []
	if _examined[0] != _engine.round_no:
		_examined = [_engine.round_no,[]]
	_ready_duel()
	var care: Array = _engine.record(_engine.round_no+1).get("care",[])
	return Match.Bout.called(_engine,_duel.doctor,_care,care).filter(func(f: Dictionary): return not f.side in _examined[1])


func _answer(found: Dictionary, score: float) -> Dictionary:
	var answer: Dictionary = _duel.doctor.judge(found,score)
	_duel.doctor.keep(found,answer,_engine.round_no,false)
	_examined[1].append(found.side)
	return answer


## Antes do gongo o médico olha quem precisa, um de cada vez. `then` abre o round; quem ele segura perde ali.
func _see_doctor(then: Callable) -> void:
	var due := _called()
	if due.is_empty():
		then.call()
		return
	var found: Dictionary = due[0]
	_live.examine(found,false,func(score: float) -> Dictionary: return _answer(found,score),
		func(answer: Dictionary):
			if answer.answer == FightEngine.Doctor.STOP:
				_round = _engine.halt(found.side,found.kind)
				_row.played = _engine.played.duplicate(true)
				_stage.add_beat(_round.beats.back())
				_ring_ends()
			else:
				_see_doctor(then))


## O juiz ergue o braço, o locutor lê as papeletas: daqui em diante é a mesma noite de quem assiste.
func _ring_ends() -> void:
	_index = _round.beats.size()
	_shown = _index
	_clock = _round.time
	_moment = {}
	_paused = false
	_live.offer([["Ver o resultado","InkButton",_skip]],true)
	set_process(true)


## O que aconteceu no ringue vira o round da papeleta.
func _keep_played() -> void:
	_engine.write(_engine.round_no,Match.Bout.pack(_engine,_duel))
	var reel := Match.Bout.reel(_duel,_live.from)
	_reels[_engine.round_no] = reel
	_round = _engine.play_round(_orders_open,_engine.record(_engine.round_no),reel)
	_plans.append(_round.plans.duplicate())
	_row.played = _engine.played.duplicate(true)


func _played_over() -> void:
	_keep_played()
	# O encerramento sai da posição em que os dois pararam.
	var last: Dictionary = (_round.beats.back() as Dictionary).duplicate()
	last.merge(_live.place(),true)
	if bool((_duel.beats.back() as Dictionary).get("counted",false)):
		last["counted"] = true
	_stage.add_beat(last)
	if not _engine.result.is_empty():
		_ring_ends()
		return
	_store_damage()
	_keep_career()
	_live.tend(_world,[_engine.boxer(0),_engine.boxer(1)])


## O trabalho da mão entra no round que vem. Quem não encostou fica com o cuidado da equipe, como sempre.
func _tended(care: Array, onward: bool) -> void:
	_keep_care(care)
	if onward:
		_play_on()
	else:
		_live.offer([["Round %d" % (_engine.round_no+1),"PrimaryButton",_play_on],["Painel do canto","InkButton",_leave_ring]])


func _keep_care(care: Array) -> void:
	if care.is_empty():
		return
	_engine.write(_engine.round_no+1,{"care":care})
	_row.played = _engine.played.duplicate(true)
	_keep_career()


## Do painel: o canto abre por cima da tela, o trabalho fica guardado para o próximo round e a pessoa volta para o plano.
func _tend_here() -> void:
	if _state != "corner" or _hands != null or _round.is_empty() or not _engine.result.is_empty():
		return
	_hands = CornerHands.new()
	_hands.label_go = I18n.t("Pronto")
	add_child(_hands)
	if UIManager.main != null:
		UIManager.main.controller.release()
	_hands.done.connect(func(care: Array, _onward: bool):
		_keep_care(care if _hands.cut.worked else [])
		_close_hands()
		refresh())
	_hands.open_alone(_world,_f[0],_f[1],"ranked",[_engine.boxer(0),_engine.boxer(1)],0,_engine.round_no)


func _close_hands() -> void:
	if _hands == null:
		return
	_hands.close()
	_hands.queue_free()
	_hands = null


## O próximo round sem sair do ringue.
func _play_on() -> void:
	if _live == null or _live.playing() or _live.examining():
		return
	if _row.has("prep") and _mode == "career" and not _manual:
		_use_order(Camp.next_order(_row.prep,_engine))
	if not _book.is_empty():
		_apply_board()
	set_process(false)
	_see_doctor(_begin_played)


## Largou o controle no meio do round: o atleta termina sozinho, do ponto em que os dois estavam.
func _gave_up(watch: bool) -> void:
	var at := _duel.t
	_keep_played()
	_index = _round.beats.size()
	for n in _round.beats.size():
		if float(_round.beats[n].t) > at and not _round.beats[n].has("direct"):
			_index = n
			break
	_shown = _index
	_clock = at
	_moment = {}
	_order_out = {}
	_paused = false
	_drop_live(true)
	_controls()
	if watch:
		if AppSettings.fight_theater:
			_expand()
		_feed()
		set_process(true)
		return
	_stage.skip()
	_complete()


## Tira os comandos da frente. `keep`: a imagem volta para a tela, com a luta ainda correndo.
func _drop_live(keep := false) -> void:
	if _live == null:
		return
	if keep:
		_stage.set_theater(false)
		_stage.gloved = false
		_display.size_flags_vertical = Control.SIZE_FILL
		_display.custom_minimum_size.y = _ring_height()
		_display.reparent(_desk_slot if _desk_slot != null else content(),false)
		if _desk_slot == null:
			content().move_child(_display,1)
			_fit_ring.call_deferred()
	remove_child(_live)
	_live.queue_free()
	_live = null


func _ring_height() -> float:
	return clampf(UILayout.viewport.y - 204.0, 300.0, 886.0) if PC.enabled() else clampf(content_width() * 0.68, 250, 536)


## No celular o ringue ocupa o que sobra do placar e das ordens.
func _fit_ring() -> void:
	if _state not in ["live", "ceremony"] or _full or PC.enabled() or not is_instance_valid(_display) or _display.get_parent() != content():
		return
	var used := float(_margin_node.get_theme_constant(&"margin_top") + _margin_node.get_theme_constant(&"margin_bottom"))
	for n: Node in content().get_children():
		if n is Control and n != _display and (n as Control).visible and not n.is_queued_for_deletion():
			used += (n as Control).get_combined_minimum_size().y
			used += content().get_theme_constant(&"separation")
	_display.custom_minimum_size.y = clampf(scroll().size.y - used, 250.0, 960.0)


func _input(event: InputEvent) -> void:
	if _hands != null:
		if UIManager.current() == self and not UIManager.has_modal() and _hands.handle(event):
			get_viewport().set_input_as_handled()
		return
	if _live != null:
		if UIManager.current() == self and not UIManager.has_modal() and _live.handle(event):
			get_viewport().set_input_as_handled()
		return
	if UIManager.current() != self or UIManager.has_modal():
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START and _state in ["live", "ceremony"]:
		_pause_menu()
		get_viewport().set_input_as_handled()
		return
	if not PC.enabled():
		return
	if not event is InputEventKey or not event.pressed or event.echo or event.alt_pressed or event.is_command_or_control_pressed():
		return
	if is_instance_valid(_moment_card):
		if event.keycode in [KEY_1,KEY_2,KEY_3]:
			_moment_card.pick_index(event.keycode - KEY_1)
			get_viewport().set_input_as_handled()
		return
	if _state == "corner" and _mode != "replay" and event.keycode == KEY_R:
		_simulate_one()
		get_viewport().set_input_as_handled()
		return
	if _state != "live":
		return
	match event.keycode:
		KEY_SPACE: _pause_menu()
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
	# Luta com cinturão de entidade em jogo veste o ringue como noite de título.
	var staked := _mode != "friendly" and not (_row.get("belts",[]) as Array).is_empty()
	_stage.setup_boxing(_world,_f[0],_f[1],"title" if staked else String(_row.get("stage","title" if _row.title else "ranked")))
	# O palco é novo a cada round, a fita é a da luta inteira.
	if not is_same(_tape_of,_engine):
		_tape_of = _engine
		_tape = _stage.tape
		_tape.bell = func() -> Array: return [_engine.round_no,Fmt.clock(maxf(0,_engine.limit - _clock))]
	_stage.tape = _tape
	_stage.boxing_card(_row,_champion(),_holders())
	_stage.event_shown.connect(_on_event_shown)
	BroadcastBooth.attach(_stage, [_f[0].short_name(), _f[1].short_name()], _f[0].is_female(),
		BroadcastBooth.ring_brief(_world, _f[0], _f[1], bool(_row.get("title", false)) or staked, _mode != "replay"))
	_display = _stage
	if AppSettings.fight_view == "octagon3d":
		var view := FightView3D.new()
		view.setup(_stage, _stage._org, _stage.logo)
		_display = view
	_display.custom_minimum_size.y = _ring_height()
	_stage.intro = _engine.round_no == 1 and _mode != "replay"
	# A entrada de cada um abre a noite, como no MMA; a reprise começa direto no sino.
	_stage.walkout = _stage.intro
	_stage.time_scale = SPEED[_speed]
	_stage.clip_contents = true
	if _desk_slot != null:
		_desk_slot.add_child(_display)
	else:
		c.add_child(_display)
	# Uma linha só: nome, golpes certos e tentados, o relógio no meio e o fôlego embaixo.
	var header := UIKit.hbox(UITokens.S1)
	_score.clear()
	for i in 2:
		if i == 1:
			_time = UIKit.colored("",BoxUI.GOLD,"Section")
			_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			header.add_child(_time)
		var who := BoxUI._text(_f[i].last,"Section",TINT[i],HORIZONTAL_ALIGNMENT_LEFT if i==0 else HORIZONTAL_ALIGNMENT_RIGHT)
		var stat := UIKit.colored("0 / 0",BoxUI.MUTED,"Meta")
		stat.autowrap_mode = TextServer.AUTOWRAP_OFF
		stat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_score.append(stat)
		header.add_child(who if i == 0 else stat)
		header.add_child(stat if i == 0 else who)
	c.add_child(header)
	_gauge.clear()
	var gas := UIKit.hbox(14)
	for i in 2:
		var bar := UIKit.bar(100,100,TINT[i],8)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN if i else ProgressBar.FILL_BEGIN_TO_END
		_gauge.append(bar)
		gas.add_child(bar)
	c.add_child(gas)
	_controls()
	# O rodapé cresce depois do ringue: a altura se acerta quando a área de cima assenta.
	if not scroll().resized.is_connected(_fit_ring):
		scroll().resized.connect(_fit_ring)
	_fit_ring.call_deferred()


## O rodapé do round: a faixa do que a ordem rendeu, as cinco ordens e o botão de ajustes. Na reprise
## e no amador não há ordem ao vivo.
func _controls() -> void:
	var foot := footer()
	UIKit.clear(foot)
	_calls_row = null
	_echo = EchoStrip.new()
	if _engine.pro and _mode != "replay":
		_echo.who = _f[0].last
		_echo.who_ink = TINT[0]
	foot.add_child(_echo)
	_echo.rest("")
	var row := UIKit.hbox(UITokens.S1)
	if _engine.pro and _mode != "replay":
		_calls_row = UIKit.hbox(UITokens.S1)
		_calls_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_calls_row)
		_fill_calls()
	else:
		var skip := UIKit.button("Pular round","GhostButton",_skip)
		skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(skip)
	var stop := UIKit.icon_button("pause",_pause_menu,I18n.t("Pausa"))
	stop.custom_minimum_size = Vector2(UITokens.H_BUTTON_SM,UITokens.H_BUTTON_SM)
	row.add_child(stop)
	foot.add_child(row)


## A ordem do round fica acesa e as outras apagam: o córner só é ouvido uma vez por round.
func _fill_calls() -> void:
	if not is_instance_valid(_calls_row):
		return
	UIKit.clear(_calls_row)
	var given: String = Match.call_info(_plans.back()[0]).get("key","") if not _plans.is_empty() else ""
	var open := _can_call()
	for it: Array in SHOUTS:
		var key := String(it[0])
		var b := UIKit.chip(I18n.t(String(it[1])),key == given,null,_shout.bind(key,String(it[1])))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = UITokens.H_BUTTON_SM
		b.add_theme_font_size_override(&"font_size",19)
		b.disabled = not open
		b.tooltip_text = I18n.t(Match.CALLS[key])
		_calls_row.add_child(b)


func _shout(key: String, text: String) -> void:
	if not _order_now(key,I18n.t(text)):
		UIManager.toast(I18n.t("Não foi possível transmitir a instrução."))


## Manda a ordem e guarda o placar deste segundo, para a faixa contar o que ela rendeu.
func _order_now(key: String, tag: String) -> bool:
	if not _call(key):
		return false
	_order_out = {"tag":tag,"t":_clock,"from":_stats_now(),"moment":""}
	_say(tag,I18n.t("O recado saiu do canto."),0)
	return true


func _stats_now() -> Array:
	if _shown <= 0:
		return [{"landed":0,"kd":0},{"landed":0,"kd":0}]
	return (_round.beats[_shown-1].stats as Array).duplicate(true)


func _say(tag: String, text: String, tone: int) -> void:
	if is_instance_valid(_echo):
		_echo.say(tag,text,tone)


## A janela da ordem fechou (ou o round acabou): conta na faixa e guarda para o resultado.
func _follow_order(force := false) -> void:
	if _order_out.is_empty() or (not force and _clock < float(_order_out.t) + ORDER_S):
		return
	var o := _order_out
	_order_out = {}
	var now := {"stats":_round.stats if force else _stats_now(),"end":force and _round.end,"round":_round.round}
	var got := Moments.outcome(now,o.from,_engine.result)
	_say(String(o.tag),String(got[1]),int(got[0]))
	if String(o.moment) != "":
		_decided.append([int(_round.round),float(o.t),String(o.tag),String(got[1]),int(got[0])])


# --- Momentos decisivos --------------------------------------------------------------------

func _open_moment() -> void:
	if is_instance_valid(_moment_card):
		return
	if not _paused:
		_pause()
	Sfx.vibrate(40)
	Sfx.play("sheet",-9.0)
	_moment_card = MomentCard.new()
	var host: Control = _theater if _full else self
	_moment_card.setup(_moment,"R%d · %s" % [_round.round,Fmt.clock(maxf(0,_engine.limit - _clock))],
		I18n.t("Deixar com a atleta") if _f[0].is_female() else I18n.t("Deixar com o atleta"),TINT[0],1 if _full else -1)
	_moment_card.chosen.connect(_decide)
	host.add_child(_moment_card)


## A escolha gasta a ordem do round. O futuro do round é refeito dali em diante.
func _decide(pick: Dictionary) -> void:
	Moments.used(_memo,_round,String(_moment.key))
	_moment = {}
	if is_instance_valid(_moment_card):
		_moment_card.queue_free()
	_moment_card = null
	if not pick.is_empty() and _order_now(String(pick.key),String(pick.text)):
		_order_out["moment"] = String(pick.key)
		_slow_until = _clock + 22.0
	if _paused:
		_pause()


## A mesma pausa do MMA (PauseMenu): velocidade, danos, opções, pular e sair, com o round parado.
func _pause_menu() -> void:
	if _state not in ["live", "ceremony"] or UIManager.has_modal() or is_instance_valid(_moment_card):
		return
	if _choosing_call:
		_finish_call()
	if not _paused:
		_pause()
	var lines: Array = [{"title": I18n.t("Continuar")}]
	lines.append_array(ReplayDeck.lines(_stage, func() -> Control: return _display))
	if _state == "live":
		lines.append({"title": _speed_line(), "stay": func() -> String:
			_set_speed((_speed + 1) % SPEED.size())
			return _speed_line()})
		if _shown > 0:
			lines.append({"title": I18n.t("Danos"), "page": func(_menu: PauseMenu, _tab: String) -> Control:
				return DamageMap.boxing_panel(_f[0], _f[1], _damage_rounds(), true, int(_engine.limit))})
	lines.append(PauseMenu.options_line({"fight": true, "speed": _speed, "speeds": [[0, "1×"], [1, "2×"], [2, "6×"]], "set_speed": _set_speed,
		"cinema": _full, "set_cinema": func(_on: bool): _choose_full()}))
	lines.append({"title": I18n.t("Pular o round") if _state == "live" else I18n.t("Pular a cerimônia"), "go": _skip})
	lines.append(PauseMenu.ask_line(I18n.t("Sair da luta"), I18n.t("Sair"), _leave))
	PauseMenu.open({"stage": func() -> Control: return _display, "head": "%s  %s" % [I18n.t("%dº round") % _engine.round_no, Fmt.clock(maxf(0, _engine.limit - _clock))],
		"lines": lines, "hide": [_theater], "closed": func():
			if is_inside_tree() and _paused and _state in ["live", "ceremony"]:
				_pause()})


func _speed_line() -> String:
	return "%s %d×" % [I18n.t("Velocidade"), int(SPEED[_speed])]


func _set_speed(k: int) -> void:
	_speed = k
	_slow_until = -1.0
	if is_instance_valid(_stage):
		_stage.time_scale = SPEED[_speed]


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
			content().move_child(_display, 1)
			_fit_ring.call_deferred()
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
		if command != "cancel" and not _order_now(command,I18n.t(Match.CALLS[command])):
			UIManager.toast(I18n.t("Não foi possível transmitir a instrução."))
		_finish_call()
		return
	match command:
		"call": _call_menu()
		"pause": _pause_menu()
		"speed":
			_set_speed((_speed + 1) % SPEED.size())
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
			var ok := _order_now(key,I18n.t(Match.CALLS[key]))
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
	if not _can_call() or Match.call_name(key) == "":
		return false
	var updated: Array = _plans.back().duplicate()
	updated[0] = "%s@%d.%s" % [updated[0],ceili(_clock + 1.0),key]
	if not Match.valid_plan(updated[0],true):
		return false
	var engine = _league.open_match(_row)
	engine.reels = _reels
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
	# O round mudou dali em diante. O momento que estava por vir era do round antigo.
	_moment = {}
	_fill_calls()
	return true


func _feed() -> void:
	var beats: Array = _round.beats
	while _index < beats.size() and beats[_index].t <= _clock + 0.001:
		_stage.add_beat(beats[_index])
		_index += 1
	_show_clock()


func _on_event_shown(beat: Dictionary) -> void:
	if _state != "live" or _live != null or _shown >= _round.beats.size() or not is_same(beat,_round.beats[_shown]):
		return
	_shown += 1
	for voice: Dictionary in beat.get("calls",[]):
		if voice.side == 0:
			_say(I18n.t("Ouviu"),I18n.t(Match.call_name(voice.key)),1)
	var line := ""
	if beat.type == "golpe":
		var action := String(FightEngine.STRIKE_NAMES.get(beat.k,"um soco")).trim_prefix("um ").trim_prefix("uma ")
		var label := "Acerto" if beat.hit else "Esquiva"
		match String(beat.get("impact_kind","")):
			"guard": label = "Na guarda"
			"glance": label = "Raspão"
			"damped": label = "Parcial"
		line = "%s   •   %s   /   %s" % [_f[beat.side].last,action,label]
	elif beat.type == "kd":
		line = "Knockdown   •   " + _f[beat.side].last
	elif beat.has("sanction"):
		line = ("Advertência" if beat.sanction == "warning" else "−1 ponto") + "   •   " + _f[beat.offender].last
	if line != "" and is_instance_valid(_echo):
		_echo.rest(line)
	for i in 2:
		var stats: Dictionary = beat.stats[i]
		_score[i].text = "%d / %d" % [stats.landed,stats.thrown]
		_gauge[i].value = float(beat.stamina[i])*100.0


func _store_damage() -> void:
	if not _history.is_empty() and int(_history.back().round) == int(_round.round):
		# O fim que o médico deu no intervalo é do round que já está guardado.
		return
	if not _book.is_empty():
		_debrief.append(Playbook.record(_round.round,0,_round.stats,_decision))
	_reports.append(DamageMap.boxing_round(_round.beats,_round.beats.size(),int(_engine.limit)))
	_history.append({"stats":_round.stats,"round":_round.round,"plans":_round.plans,
		"cards":_round.cards,"stamina":_round.stamina,"damage":_round.damage,"calls":Report.instructions(_round)})
	_inspect = _history.size() - 1


func _damage_rounds() -> Array:
	var rounds := _reports.duplicate()
	if _state == "live" and _shown > 0:
		rounds.append(DamageMap.boxing_round(_round.beats,_shown,int(_engine.limit)))
	return rounds


func _open_damage() -> void:
	var live := _state == "live"
	var rounds := _damage_rounds()
	if rounds.is_empty() or (live and _shown == 0):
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
	if _clock >= _engine.limit - 3.0 and is_instance_valid(_calls_row) and not (_calls_row.get_child(0) as Button).disabled:
		_fill_calls()
		if _full and _theater.button("call") != null:
			_theater_buttons()
	_time.text = "R%d   %s" % [_engine.round_no,remaining]
	_stage.set_clock(_engine.round_no,remaining)


func _process(delta: float) -> void:
	if _state == "ceremony":
		if _paused or not is_instance_valid(_stage):
			return
		_ceremony_t += delta
		var talk: CageInterview = _stage._iv
		var spoke := talk == null or not talk.active() or talk.over()
		_ceremony_tail = _ceremony_tail + delta if spoke and _stage._ann > CageInterview.T0 + 1.2 else 0.0
		if _ceremony_tail > 1.6 or _ceremony_t > CEREMONY_MAX_S:
			_end_ceremony()
		return
	if _state != "live" or _paused or not is_instance_valid(_stage):
		return
	if _stage.holding() or not _stage.replay.is_empty():
		return
	if _stage.is_counting():
		_clock = clampf(_stage.count_clock(),_clock,_round.time)
		_show_clock()
		return
	_clock = minf(_round.time, _clock + delta * (1.0 if _clock < _slow_until else SPEED[_speed]))
	if not _moment.is_empty():
		# O round já está resolvido: a imagem para no lance e espera a escolha.
		_clock = minf(_clock,float(_moment.t))
	_feed()
	_follow_order()
	if not _moment.is_empty() and _index > int(_moment.i) and _clock >= float(_moment.t) - 0.01:
		_moment_wait += delta
		if _stage.idle() or _moment_wait > MOMENT_WAIT_S:
			_open_moment()
		return
	if _index >= _round.beats.size() and _stage.idle():
		_complete()


func _skip() -> void:
	if _state == "ceremony":
		_end_ceremony()
		return
	if _state != "live":
		return
	if is_instance_valid(_stage) and _stage.holding() and _clock <= 0.001 and _engine.round_no == 1:
		# Durante a entrada e a apresentação, Pular corta só a cerimônia: o round começa no sino.
		_stage.skip_ceremony()
		return
	_moment = {}
	_stage.skip()
	_complete()


func _complete() -> void:
	set_process(false)
	_follow_order(true)
	_store_damage()
	if not _engine.result.is_empty() and _mode != "replay" and not AppSettings.reduce_motion and _stage._ended:
		_begin_ceremony()
		return
	_leave_ring()


func _leave_ring() -> void:
	_drop_live()
	if _full:
		_expand()
	_stage.set_process(false)
	_stage = null
	_after_round()


## Quem era o dono do cinturão quando a luta foi marcada (0 se nenhum dos dois).
func _champion() -> int:
	var ranks: Array = _row.get("ranks",[])
	if ranks.size() == 2:
		for i in 2:
			if int(ranks[i]) == 0:
				return _f[i].id
		return 0
	var holder := int(_league.crowns[int(_row.div)]) if int(_row.div) < _league.crowns.size() else 0
	return holder if holder in [_f[0].id,_f[1].id] else 0


## Quem sobe ao ringue com cinturão de entidade (só na carreira: a exibição não põe cinturão em jogo).
func _holders() -> Array:
	var out := []
	if _mode != "career" or (_row.get("belts",[]) as Array).is_empty():
		return out
	for i in 2:
		if not _league.belts_of(_f[i].id).is_empty():
			out.append(_f[i].id)
	return out


## A chamada do locutor para quem venceu valendo cinturão: indiscutível, unificado, mundial ou de uma entidade.
func _belt_caption(side: int) -> String:
	var fem := _f[side].is_female()
	var stake: Array = _row.get("belts",[]) if _mode == "career" else []
	if not stake.is_empty():
		var mine: Array = _league.belts_of(_f[side].id)
		var total := mine.duplicate()
		for k: int in stake:
			if not total.has(k):
				total.append(k)
		if total.size() == League.BODIES.size() and mine.size() < total.size():
			return "CAMPEÃ INDISCUTÍVEL!" if fem else "CAMPEÃO INDISCUTÍVEL!"
		if bool(_row.get("unify",false)):
			return "CAMPEÃ UNIFICADA!" if fem else "CAMPEÃO UNIFICADO!"
		if not bool(_row.get("title",false)):
			var body := String(League.BODIES[stake[0]][0])
			if mine.has(stake[0]):
				return ("E AINDA CAMPEÃ DA %s!" if fem else "E AINDA CAMPEÃO DA %s!") % body
			return ("E A NOVA CAMPEÃ DA %s!" if fem else "E O NOVO CAMPEÃO DA %s!") % body
	if _champion() == _f[side].id:
		return "E AINDA CAMPEÃ!" if fem else "E AINDA CAMPEÃO!"
	return "E A NOVA CAMPEÃ!" if fem else "E O NOVO CAMPEÃO!"


## Fim de luta no ringue: o locutor lê o resultado, o árbitro ergue o braço de quem venceu, o cinturão vai
## para a cintura do campeão e o repórter sobe para a entrevista. O resultado em números vem depois.
func _begin_ceremony() -> void:
	_state = "ceremony"
	_ceremony_t = 0.0
	_ceremony_tail = 0.0
	var result: Dictionary = _engine.result
	var side := int(result.winner)
	var belt := false
	var caption := ""
	var staked := _mode == "career" and not (_row.get("belts",[]) as Array).is_empty()
	if (bool(_row.get("title",false)) or staked) and side >= 0:
		belt = true
		caption = _belt_caption(side)
		if String(_row.get("cup","")) == "final":
			caption = "CAMPEÃ DO TORNEIO!" if _f[side].is_female() else "CAMPEÃO DO TORNEIO!"
	var cards := []
	if not result.method in ["KO","TKO"]:
		var judges: Array = _engine.judge_names()
		for j in mini(judges.size(),(result.cards as Array).size()):
			cards.append([String(judges[j]),int(result.cards[j][0]),int(result.cards[j][1])])
	var headline := _f[side].display_name() if side >= 0 else "%s  ×  %s" % [_f[0].short_name(),_f[1].short_name()]
	var early: bool = result.method in ["KO","TKO"]
	_stage.result_info = {"side":side,"name":headline,"method":I18n.t(BoxUI.METHOD[result.method]),
		"when":"%s %d · %s" % [I18n.t("ROUND"),int(result.round),Fmt.elapsed(float(result.time))] if early else "",
		"caption":caption,"cards":cards,"round":int(result.round),"secs":float(result.time),"rounds":int(_row.rounds)}
	_stage.announce(belt,caption)
	_ceremony_footer()
	if _live != null:
		_live.offer([["Ver o resultado","InkButton",_end_ceremony]],true)
	if _full and _theater != null:
		_theater.set_buttons([["skip","","Resultado"]],true)
	set_process(true)


func _ceremony_footer() -> void:
	var foot := footer()
	UIKit.clear(foot)
	_calls_row = null
	_echo = null
	var done := UIKit.button("Ver o resultado","PrimaryButton",_end_ceremony)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(done)


func _end_ceremony() -> void:
	if _state != "ceremony":
		return
	set_process(false)
	_state = "live"
	_leave_ring()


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
		_keep_career()
		refresh()
		scroll().scroll_vertical = 0
	else:
		_commit()


func _keep_career() -> void:
	if _mode == "career":
		_row.plans = _plans.duplicate(true)
		_save_error = not _league.save(_write_path)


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
	if _mode == "friendly" and _done.is_valid():
		_done.call(_engine.result)
		_done = Callable()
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
	if not _decided.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Na hora decisiva")))
		for d: Array in _decided:
			BoxUI.ribbon(c,"R%d %s   %s" % [int(d[0]),Fmt.clock(maxf(0,_engine.limit - float(d[1]))),String(d[2])],String(d[3]),Color.WHITE)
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
