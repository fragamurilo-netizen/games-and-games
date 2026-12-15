extends BaseScreen
## Transmissão, instruções de intervalo e reprises do circuito de boxe.
## O relógio só revela os dados que já chegaram ao ringue.
const BoxUI = preload("res://scripts/ui/screens/boxing_screen.gd")
const League = preload("res://scripts/systems/boxing_world.gd")
const SPEED := [1.0, 2.0, 6.0]
const TINT := [BoxUI.RED,BoxUI.BLUE]
var _league: League
var _row: Dictionary
var _mode: String
var _engine
var _world := GameWorld.new()
var _f: Array[Fighter] = []
var _stage: FightStage2D
var _state := "corner"
var _round := {}
var _plans := []
var _plan := "equilibrado"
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


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	intro_enabled = false
	max_content_width = 1100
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
	_plan = "equilibrado"
	_state = "corner"
	_index = 0
	_reports.clear()
	_shown = 0
	if _mode == "career":
		# Apenas rounds já vistos entram no arquivo de retomada.
		for pair: Array in _row.plans:
			_round = _engine.run_round(pair[0],pair[1])
			_store_damage()
			_plans.append(pair)
			_plan = pair[0]
	set_process(false)


func on_hide() -> void:
	set_process(false)
	if is_instance_valid(_stage):
		_stage.set_process(false)
	if _save_error:
		_league.save(_write_path)


func _leave() -> void:
	if _save_error and not _league.save(_write_path):
		UIManager.info("Boxe","Sem espaço para salvar. Libere espaço e tente novamente.")
		return
	UIManager.back()


func refresh() -> void:
	if _state == "live" and is_instance_valid(_stage):
		if not _full:
			_stage.custom_minimum_size.y = clampf(content_width()*0.68,250,536)
		return
	var c := reset()
	c.add_theme_constant_override(&"separation",14)
	var label := "EXIBIÇÃO" if _mode == "friendly" else ("CAGEPULSE TV" if _mode == "replay" else "CINTURÃO" if _row.title else "CIRCUITO MUNDIAL")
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


func _corner(c: VBoxContainer) -> void:
	if _round.is_empty():
		c.add_child(UIKit.ink_card(func(box: VBoxContainer): BoxUI.faceoff(box,_world,_f[0],_f[1],content_width()-40)))
		for i in 2:
			var f := _f[i]
			BoxUI.ribbon(c, f.display_name(), "%d cm  /  %d de alcance" % [f.height_cm,f.reach_cm], TINT[i])
	else:
		BoxUI.ribbon(c,"Intervalo", "Após o round %d" % _engine.round_no)
		_line(c,_f[0].last,"",_f[1].last)
		_stats(c,_round)
		_line(c, "%.0f%%" % (_round.stamina[0]*100),"Fôlego","%.0f%%" % (_round.stamina[1]*100))
		_line(c, "%.0f%%" % (_round.damage[0]*100),"Desgaste","%.0f%%" % (_round.damage[1]*100))
		c.add_child(UIKit.button("Mapa de danos","GhostButton",_open_damage))
	if _mode != "replay":
		c.add_child(UIKit.section_header("Seu canto   /   " + _f[0].last))
		for pair in [["equilibrado","pressao","distancia"],["contra","corpo","clinch"]]:
			var row := UIKit.hbox(7)
			for key in pair:
				var b := UIKit.button(League.PLANS[key],"ChipButton",func():
					_plan = key
					refresh())
				b.add_theme_font_size_override(&"font_size",21)
				b.clip_text = true
				b.toggle_mode = true
				b.button_pressed = key == _plan
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(b)
			c.add_child(row)
		var notes := {"equilibrado":"Alterne jab e combinações conforme a distância.","pressao":"Encurte o ringue e aumente o volume. Gasta mais fôlego.","distancia":"Use o jab e saia pelas laterais.","contra":"Espere o ataque e responda na abertura.","corpo":"Concentre os golpes no tronco para cansar o rival.","clinch":"Trave a curta distância e recupere o fôlego."}
		c.add_child(UIKit.colored(notes[_plan],BoxUI.MUTED,"Small",true))
	else:
		c.add_child(UIKit.label("Reprise com as instruções originais dos dois cantos.", "Small",true))
	var actions := UIKit.hbox(10)
	var next := UIKit.button("Round %d" % (_engine.round_no+1),"PrimaryButton",_start_round,"play")
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(next)
	actions.add_child(UIKit.button("Resultado" if _mode == "replay" else "Simular luta","GhostButton",_resolve))
	footer().add_child(actions)


func _next() -> void:
	var plans: Array = _row.plans
	var pair := [_plan,"equilibrado"]
	if _mode == "replay":
		pair = plans[_engine.round_no] if _engine.round_no < plans.size() else ["equilibrado","equilibrado"]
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
	_plans.append(pair.duplicate())


func _start_round() -> void:
	if _state != "corner":
		return
	_next()
	_index = 0
	_clock = 0
	_paused = false
	_shown = 0
	_state = "live"
	scroll().scroll_vertical = 0
	refresh()
	_feed()
	set_process(true)


func _show_ring(c: VBoxContainer) -> void:
	_stage = FightStage2D.new()
	_stage.setup_boxing(_world,_f[0],_f[1])
	_stage.event_shown.connect(_on_event_shown)
	_stage.custom_minimum_size.y = clampf(content_width()*0.68,250,536)
	_stage.intro = _engine.round_no == 1 and _mode != "replay"
	_stage.walkout = false
	_stage.time_scale = SPEED[_speed]
	_stage.clip_contents = true
	c.add_child(_stage)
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
	c.add_child(_map_button)
	var actions := UIKit.hbox(9)
	_pause_button = UIKit.button("Pausar","GhostButton",_pause)
	_pause_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_pause_button)
	actions.add_child(UIKit.button("Ampliar","GhostButton",_expand))
	actions.add_child(UIKit.button("Pular round","InkButton",_skip))
	footer().add_child(actions)


func _expand() -> void:
	if _full:
		_stage.bug = {}
		_stage.size_flags_vertical = Control.SIZE_FILL
		_stage.custom_minimum_size.y = clampf(content_width()*0.68,250,536)
		_stage.reparent(content(),false)
		content().move_child(_stage,2)
		_overlay.queue_free()
		_full = false
		return
	_full = true
	_overlay = ColorRect.new()
	_overlay.color = Color.BLACK
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wide = UIKit.vbox(0)
	_overlay.add_child(_wide)
	_overlay.resized.connect(_layout_wide)
	_layout_wide()
	_stage.custom_minimum_size.y = 0
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.reparent(_wide,false)
	_stage.set_scorebug({"a":_f[0].last,"b":_f[1].last,"rounds":_engine.rounds})
	_stage.set_clock(_engine.round_no,Fmt.clock(maxf(0, _engine.limit - _clock)))
	var controls := UIKit.hbox(8)
	var toggle := UIKit.button(_pause_button.text,"GhostButton",_pause)
	toggle.pressed.connect(func(): toggle.text = _pause_button.text)
	controls.add_child(toggle)
	var close := UIKit.button("Voltar à transmissão","GhostButton",_expand)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(close)
	controls.add_child(UIKit.button("Pular round","InkButton",_skip))
	_wide.add_child(controls)


func _layout_wide() -> void:
	if not _full:
		return
	var bounds := _overlay.size
	var upright := bounds.y > bounds.x
	_wide.rotation = PI * 0.5 if upright else 0.0
	_wide.position = Vector2(bounds.x,0) if upright else Vector2.ZERO
	_wide.size = Vector2(bounds.y,bounds.x) if upright else bounds


func _pause() -> void:
	_paused = not _paused
	_pause_button.text = "Continuar" if _paused else "Pausar"
	_stage.set_process(not _paused)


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
	for i in 2:
		var stats: Dictionary = beat.stats[i]
		_score[i].text = "%d / %d" % [stats.landed,stats.thrown]
		_gauge[i].value = float(beat.stamina[i])*100.0


func _store_damage() -> void:
	_reports.append(DamageMap.boxing_round(_round.beats,_round.beats.size(),int(_engine.limit)))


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
	if _engine.result.is_empty():
		_state = "corner"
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
	while _engine.result.is_empty():
		_next()
		_store_damage()
	_commit()


func _commit() -> void:
	_state = "done"
	if _mode == "career":
		_row = _league.finish(_engine.result,_plans)
		_save_error = not _league.save(_write_path)
	scroll().scroll_vertical = 0
	refresh()


static func _line(c: VBoxContainer, left: String, middle: String, right: String) -> void:
	var row := UIKit.hbox(10)
	row.add_child(BoxUI._text(left,"Small",BoxUI.RED))
	row.add_child(UIKit.colored(middle,BoxUI.MUTED,"Meta"))
	row.add_child(BoxUI._text(right,"Small",BoxUI.BLUE,HORIZONTAL_ALIGNMENT_RIGHT))
	c.add_child(row)


static func _stats(c: VBoxContainer, data: Dictionary) -> void:
	var a: Dictionary = data.stats[0]
	var b: Dictionary = data.stats[1]
	_line(c,"%d / %d" % [a.landed,a.thrown],"Socos certos","%d / %d" % [b.landed,b.thrown])
	_line(c,"%d / %d" % [a.jab_landed,a.jabs],"Jabs","%d / %d" % [b.jab_landed,b.jabs])
	_line(c,str(a.body),"Tronco",str(b.body))
	_line(c,str(a.kd),"Knockdowns",str(b.kd))


func _verdict(c: VBoxContainer) -> void:
	var result: Dictionary = _engine.result
	var name_win := _f[result.winner].display_name() if result.winner >= 0 else "Empate"
	var label := String(BoxUI.METHOD[result.method])
	c.add_child(UIKit.ink_card(func(box: VBoxContainer):
		if result.winner >= 0:
			box.add_child(BoxUI._face(_world,_f[result.winner],148))
		box.add_child(BoxUI._text(name_win,"Screen",Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER))
		box.add_child(BoxUI._text("%s   •   R%d   %s" % [label,result.round,Fmt.clock(result.time)],"Small",BoxUI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))))
	if not result.method in ["KO","TKO"]:
		var scores := PackedStringArray()
		for pair in result.cards:
			scores.append("%d–%d" % [pair[0],pair[1]])
		c.add_child(BoxUI._text("    /    ".join(scores),"Section",Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER))
	_line(c,_f[0].last,"",_f[1].last)
	_stats(c,result)
	if _mode == "career":
		var f := _league.w.fighter(_league.player)
		BoxUI.ribbon(c,"Cartel " + f.record_text(), ("Campeã" if f.is_female() else "Campeão") if _league.rank_of(f.id) == 0 else "#%d no mundo" % _league.rank_of(f.id))
		BoxUI.ribbon(c,"Bolsa " + Fmt.money(_row.gross), "Equipe e camp  −" + Fmt.money(_row.cost))
		BoxUI.ribbon(c,"Líquido",Fmt.money(_row.net))
	c.add_child(UIKit.button("Mapa de danos","GhostButton",_open_damage))
	var buttons := UIKit.hbox(10)
	var again := UIKit.button("Reprise","GhostButton",func():
		_mode = "replay"
		_row = _row.duplicate(true)
		_row.plans = _plans.duplicate(true)
		_rebuild()
		refresh())
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(again)
	var close := UIKit.button("Voltar","PrimaryButton",_leave)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(close)
	footer().add_child(buttons)
