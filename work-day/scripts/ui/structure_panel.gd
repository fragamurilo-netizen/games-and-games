class_name StructurePanel
extends CanvasLayer
## Painel "Gestão" do chefe: a própria sala (janela, persiana, porta, mesa, frigobar, sofá e os
## momentos a sós com corte de cena), o RH (folha, vagas, candidatos, entrevista, proposta,
## demissão) e as opções (censura com mosaico, papel do jogador). Só fala com StructureBridge.

signal open_pc
signal go_home

const UI := preload("res://scripts/ui/office_theme.gd")

var bridge: StructureBridge
var cut: SceneCut
var _root: Control
var _panel: PanelContainer
var _tabs: TabContainer
var _room_box: VBoxContainer
var _hr_box: VBoxContainer
var _opt_box: VBoxContainer
var _records_box: VBoxContainer
var _msg: Label
var _photos := preload("res://scripts/ui/staff_photo.gd").new()
var _refresh_t := 0.0
var _interview := ""             # candidato em entrevista
var _payroll := false
var _offer := 0.0
var _just_cause := false
var _role_index := 0
var _tone := "cordial"
var _confirm_fire := ""


func bind(b: StructureBridge, scene_cut: SceneCut) -> void:
	bridge = b
	cut = scene_cut
	bridge.sim.staff_left.connect(_refresh_staff, CONNECT_DEFERRED)
	bridge.sim.day_ended.connect(func(_report: Dictionary) -> void: set_open(false))


func _refresh_staff(id: String) -> void:
	if not is_open() or _tabs.current_tab != 1 or _interview != "":
		return
	if _confirm_fire != "" and _confirm_fire != id:
		return
	_confirm_fire = ""
	refresh()


func _ready() -> void:
	layer = 6
	add_child(_photos)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.theme = UI.create()
	_panel = PanelContainer.new()
	_root.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -555
	_panel.offset_right = -18
	_panel.offset_top = 164
	_panel.offset_bottom = -18
	_panel.hide()
	UI.drawer(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := _label(head, "GESTÃO", 30, UI.PAPER)
	title.add_theme_font_override("font", UI.TITLE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "Fechar", set_open.bind(false))
	_msg = Label.new()
	_msg.hide()
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.add_theme_color_override("font_color", UI.GOLD)
	vb.add_child(_msg)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_tabs)
	_room_box = _tab("Minha sala")
	_hr_box = _tab("RH")
	_opt_box = _tab("Opções")
	_records_box = _tab("Ocorrências")
	_tabs.tab_changed.connect(func(_i: int) -> void:
		say("")
		refresh())


func set_open(show_panel: bool) -> void:
	_panel.visible = show_panel
	say("")
	if show_panel:
		refresh()
	else:
		_confirm_fire = ""
		_interview = ""
		_offer = 0.0


func _unhandled_input(e: InputEvent) -> void:
	if is_open() and e.is_action_pressed("ui_cancel"):
		set_open(false)
		get_viewport().set_input_as_handled()


func _tab(title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.follow_focus = true
	sc.mouse_force_pass_scroll_events = false
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(sc)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	sc.add_child(box)
	return box


func _record_header(d: Dictionary, caption: String) -> void:
	var row := HBoxContainer.new()
	_hr_box.add_child(row)
	_photos.show_person(_photos.frame(row, 105), d)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	var tag := _label(info, caption, 14, UI.GOLD)
	tag.add_theme_font_override("font", UI.NUMBERS)
	var title := _label(info, str(d.nome), 28, UI.PAPER)
	title.add_theme_font_override("font", UI.TITLE)
	_label(info, "%s  /  %d anos" % [d.cargo, d.idade], 17, UI.SOFT)


func open_dismissal(id: String) -> void:
	_confirm_fire = id
	_just_cause = false
	_payroll = true
	_interview = ""
	_offer = 0.0
	open_hr()


func open_hr() -> void:
	_tabs.current_tab = 1
	set_open(true)


func is_open() -> bool:
	return _panel != null and _panel.visible


func over(p: Vector2) -> bool:
	return is_open() and _panel.get_global_rect().has_point(p)


func _process(delta: float) -> void:
	if bridge == null or not is_open():
		return
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 1.0
		if _tabs.current_tab == 0:
			refresh()


func say(t: String) -> void:
	_msg.text = t
	_msg.visible = not t.is_empty()


func refresh() -> void:
	if bridge == null:
		return
	match _tabs.current_tab:
		0: _fill_room()
		1: _fill_hr()
		2: _fill_options()
		3: _fill_records()


static func _clear(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _label(parent: Node, text: String, size := 15, col := Color(0.9, 0.92, 0.95)) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", maxi(16, size + 1))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, cb: Callable, enabled := true, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.tooltip_text = tip
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if parent is VBoxContainer:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


# ------------------------------------------------------------------ minha sala

func _fill_room() -> void:
	_clear(_room_box)
	var room := bridge.boss_room
	if room == "":
		_label(_room_box, "Esta empresa não tem sala do chefe.")
		return
	var inside := bridge.boss_in(room)
	_label(_room_box, bridge.sim.layout.room_name(room), 19, Color(1, 0.85, 0.45))
	var priv := bridge.objects.is_private(room)
	_label(_room_box, "Sala reservada: ninguém vê nem ouve." if priv["ok"] else "Não está reservada: %s." % priv["why"], 14,
		Color(0.6, 0.95, 0.7) if priv["ok"] else Color(0.75, 0.78, 0.84))
	_label(_room_box, Campanha.needs_summary(), 13, Color(0.7, 0.75, 0.82))
	if not inside:
		_button(_room_box, "Ir para a minha sala", func() -> void: bridge.sim.boss_go_desk())
	for o: Dictionary in bridge.objects.in_room(room):
		var st := str(o["state"])
		_label(_room_box, "%s%s" % [o["name"], ("  ·  " + st) if st != "" else ""], 17, UI.MINT)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		_room_box.add_child(flow)
		for v: Dictionary in bridge.objects.verbs(o["id"]):
			var ok: bool = v["ok"]
			var why := str(v["why"])
			var obj_id := str(o["id"])
			var verb_id := str(v["id"])
			_button(flow, str(v["nome"]), func() -> void: _use(obj_id, verb_id), ok, why)


func _use(obj_id: String, verb_id: String) -> void:
	var r := bridge.boss_use(obj_id, verb_id)
	if not r["ok"]:
		say("Não deu: " + str(r["why"]))
		var o: Dictionary = bridge.objects.objects.get(obj_id, {})
		if str(r["why"]).begins_with("vá até") and not o.is_empty():
			bridge.go_to(obj_id)
		return
	say("")
	if r["abre"] == "computador":
		open_pc.emit()
	if r["vai_para"] == "casa":
		go_home.emit()
	if r["cut"]:
		var minutes := float(r["minutes"])
		var text := "Algum tempo depois..." if str(r["partner"]) == "" else "Mais tarde, cada um voltou para o seu canto."
		if r["flagrado_por"] != "":
			text = "...e alguém abriu a porta."
		cut.play(text, r["censor"])
		bridge.pass_cut_time(minutes)
	refresh()


# ------------------------------------------------------------------ RH

func _hr_heading(text: String, tint := UI.PAPER) -> void:
	_label(_hr_box, text, 21, tint).add_theme_font_override("font", UI.TITLE)


func _hr_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	_hr_box.add_child(row)
	return row


func _hr_choice(parent: Node, choices: Array) -> OptionButton:
	var pick := OptionButton.new()
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.add_theme_stylebox_override("normal", UI.box(UI.WELL, 5, UI.LINE))
	for item: Dictionary in choices:
		pick.add_item(str(item.nome))
		pick.set_item_metadata(pick.item_count - 1, str(item.id))
	parent.add_child(pick)
	return pick


func _hr_back(payroll: bool, msg := "") -> void:
	_payroll = payroll
	_confirm_fire = ""
	_interview = ""
	_offer = 0.0
	say(msg)
	refresh()


func _fill_hr() -> void:
	_clear(_hr_box)
	(_hr_box.get_parent() as ScrollContainer).scroll_vertical = 0
	var hr := bridge.hr
	if _confirm_fire != "":
		var e: Employee = bridge.sim.by_id.get(_confirm_fire)
		if e != null and not e.gone():
			_fill_dismissal(e)
			return
		_confirm_fire = ""
	if _interview != "" and hr.candidates.has(_interview):
		_fill_interview(hr.candidates[_interview])
		return
	var pay := hr.payroll()
	var pages := _hr_row()
	for tab in [false, true]:
		var caption := "Equipe  %d" % pay.pessoas if tab else "Contratar  %d" % hr.waiting().size()
		var b := _button(pages, caption, _hr_back.bind(tab))
		b.toggle_mode = true
		b.button_pressed = _payroll == tab
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(_hr_box, "Folha   R$ %s/mês    ·    R$ %s/dia" % [OfficeSim._money(pay.total_mes), OfficeSim._money(pay.por_dia)], 16, UI.MINT)
	if _payroll:
		_hr_heading("FOLHA DE PAGAMENTO")
		for line: Dictionary in pay.linhas:
			var row := _hr_row()
			_label(row, "%s\n%s" % [line.nome, line.cargo], 16)
			var value := _label(row, "R$ " + OfficeSim._money(line.salario), 15, UI.SOFT)
			value.size_flags_horizontal = Control.SIZE_SHRINK_END
			value.autowrap_mode = TextServer.AUTOWRAP_OFF
			var dismiss := _button(row, "Demitir", open_dismissal.bind(str(line.id)), Campanha.role.can("demitir"))
			dismiss.add_theme_color_override("font_color", UI.RED)
		return
	var free := hr.free_desks().size()
	_hr_heading("NOVA VAGA    /    %d %s" % [free, "MESA LIVRE" if free == 1 else "MESAS LIVRES"])
	if free == 0:
		_label(_hr_box, "Todas as mesas estão ocupadas ou reservadas. Uma saída ou o encerramento de uma vaga libera lugar.", 15, UI.SOFT)
	else:
		var row := _hr_row()
		var pick := _hr_choice(row, hr.cargos())
		pick.select(clampi(_role_index, 0, pick.item_count - 1))
		var cost := float(hr.rules.anuncio_custo)
		var post := _button(row, "Anunciar · R$ %s" % OfficeSim._money(cost), func() -> void:
			var v := hr.open_vacancy(str(pick.get_item_metadata(pick.selected)))
			_hr_back(false, str(v.get("why", "Anúncio publicado. Já há gente na recepção."))), Campanha.role.can("abrir_vaga"))
		UI.primary(post)
		var band := _label(_hr_box, "", 15, UI.SOFT)
		var update := func(i: int) -> void:
			_role_index = i
			var limits: Array = hr.cargos()[i].salario
			band.text = "Faixa mensal   R$ %s a R$ %s" % [OfficeSim._money(limits[0]), OfficeSim._money(limits[1])]
		pick.item_selected.connect(update)
		update.call(pick.selected)
	for v: Dictionary in hr.vacancies:
		if not v.aberta:
			continue
		var group := _hr_row()
		var heading := _label(group, str(v.cargo.nome).to_upper() + "   /   R$ " + OfficeSim._money(v.salario), 19, UI.GOLD)
		heading.add_theme_font_override("font", UI.TITLE)
		_button(group, "Encerrar vaga", func() -> void:
			hr.close_vacancy(v.id)
			_hr_back(false, "Vaga encerrada. A mesa está livre."), Campanha.role.can("abrir_vaga"))
		for c: Dictionary in hr.candidates.values():
			if c.vaga != v.id:
				continue
			if c.status == "a_caminho":
				_label(_hr_box, "Dia %d   /   %s chega para a entrevista" % [c.chega_dia, c.dados.nome], 15, UI.SOFT)
			elif c.status in ["aguardando", "entrevistado"]:
				var cand := _hr_row()
				var progress := "Entrevista iniciada" if c.status == "entrevistado" else "Na recepção"
				_label(cand, "%s\n%s" % [c.dados.nome, progress], 16)
				_button(cand, "Retomar" if c.status == "entrevistado" else "Entrevistar", func() -> void:
					_interview = c.id
					_tone = "cordial"
					say("")
					refresh(), Campanha.role.can("entrevistar"))
	for c: Dictionary in hr.candidates.values():
		if c.status == "contratado":
			_hr_heading("ADMISSÃO   /   DIA %d" % int(c.comeca_dia), UI.MINT)
			_label(_hr_box, "%s  ·  %s\nR$ %s/mês  ·  %s" % [c.dados.nome, c.dados.cargo, OfficeSim._money(c.salario), _desk_name(c.dados.mesa)], 16)


func _desk_name(id: String) -> String:
	return id.replace("_", " ").capitalize()


func _fill_interview(c: Dictionary) -> void:
	var hr := bridge.hr
	_record_header(c.dados, "PROPOSTA" if _offer > 0.0 else "ENTREVISTA")
	if not c.status in ["aguardando", "entrevistado"]:
		_label(_hr_box, "A entrevista foi encerrada.", 17, UI.RED)
		_button(_hr_box, "Voltar", _hr_back.bind(false))
		return
	if _offer > 0.0:
		_fill_proposal(c)
		return
	if not c.falas.is_empty():
		var quote := Label.new()
		quote.text = "“%s”" % c.falas[-1][1]
		quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		quote.add_theme_stylebox_override("normal", UI.box(UI.PAPER, 4, Color.TRANSPARENT, 14, 12))
		quote.add_theme_color_override("font_color", UI.INK)
		_hr_box.add_child(quote)
	var parts := PackedStringArray()
	var names := {"habilidade": "Experiência estimada", "pretensao": "Pretensão", "estado_civil": "Estado civil",
		"sociabilidade": "Sociabilidade", "temperamento": "Temperamento", "lealdade": "Lealdade", "ambicao": "Ambição", "disciplina": "Disciplina"}
	for k: String in c.revelado:
		var val: Variant = c.revelado[k]
		var text := str(val)
		if k == "temperamento" and text in ["alta", "média", "baixa"]:
			text = text.left(-1) + "o"
		elif k in ["sociabilidade", "disciplina", "ambicao", "lealdade"] and text in ["alto", "médio", "baixo"]:
			text = text.left(-1) + "a"
		elif k == "pretensao":
			text = "R$ " + OfficeSim._money(val)
		elif k == "habilidade":
			text = "%d/100" % int(val)
		parts.append("%s  %s" % [names.get(k, k.capitalize()), text])
	if not parts.is_empty():
		_label(_hr_box, "   ·   ".join(parts), 15, UI.MINT)
	var remaining := hr.questions().filter(func(q: Dictionary) -> bool: return not q.id in c.get("perguntas", []))
	if not remaining.is_empty():
		_hr_heading("PERGUNTAS   /   ATÉ %d POR RODADA" % int(hr.rules.perguntas_por_rodada))
		var asked := []
		var boxes := VBoxContainer.new()
		boxes.add_theme_constant_override("separation", 2)
		_hr_box.add_child(boxes)
		var actions := _hr_row()
		var tone := _hr_choice(actions, hr.tones())
		for idx in tone.item_count:
			if tone.get_item_metadata(idx) == _tone:
				tone.select(idx)
		tone.item_selected.connect(func(i: int) -> void: _tone = str(tone.get_item_metadata(i)))
		var ask := _button(actions, "Perguntar", func() -> void:
			var reply := hr.interview(c.id, asked, _tone)
			say(str(reply.get("why", "Houve uma queixa sobre a entrevista." if reply.get("queixa", false) else "")))
			refresh(), false)
		for q: Dictionary in remaining:
			var cb := CheckBox.new()
			cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cb.text = q.texto
			if q.get("inadequada", false):
				cb.add_theme_color_override("font_color", UI.RED)
				cb.tooltip_text = "Pergunta inadequada. Pode gerar queixa."
			cb.toggled.connect(func(on: bool) -> void:
				if on and asked.size() < int(hr.rules.perguntas_por_rodada):
					asked.append(q.id)
				elif not on:
					asked.erase(q.id)
				cb.set_pressed_no_signal(q.id in asked)
				ask.disabled = asked.is_empty()
				ask.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND)
			boxes.add_child(cb)
	var nav := _hr_row()
	_button(nav, "Voltar", _hr_back.bind(false))
	_button(nav, "Dispensar", func() -> void:
		hr.decline(c.id)
		_hr_back(false, "%s saiu da seleção." % c.dados.apelido), Campanha.role.can("entrevistar"))
	var make_offer := _button(nav, "Fazer proposta", func() -> void:
		_offer = float(c.revelado.get("pretensao", c.get("anuncio", c.dados.salario)))
		say("")
		refresh(), Campanha.role.can("contratar"))
	make_offer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	make_offer.alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.primary(make_offer)
	if not c.falas.is_empty():
		_hr_heading("TRANSCRIÇÃO")
		for line: Array in c.falas:
			_label(_hr_box, "%s   /   %s" % [str(line[0]).capitalize(), line[1]], 15, UI.SOFT if line[0] == "você" else UI.PAPER)


func _fill_proposal(c: Dictionary) -> void:
	var hr := bridge.hr
	_hr_heading("SALÁRIO MENSAL")
	var spin := SpinBox.new()
	spin.min_value = float(hr.rules.salario_minimo)
	spin.max_value = float(hr.rules.salario_maximo)
	spin.step = 50
	spin.value = _offer
	spin.prefix = "R$"
	spin.update_on_text_changed = true
	_hr_box.add_child(spin)
	var amounts := _hr_row()
	var advertised := float(c.get("anuncio", c.dados.salario))
	_button(amounts, "Anúncio  R$ " + OfficeSim._money(advertised), func() -> void: spin.value = advertised)
	if c.revelado.has("pretensao"):
		_button(amounts, "Pedido  R$ " + OfficeSim._money(c.pretensao), func() -> void: spin.value = float(c.pretensao))
	var chance := _label(_hr_box, "", 17, UI.MINT)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	_hr_box.add_child(bar)
	var effect := _label(_hr_box, "", 16, UI.SOFT)
	var next_payroll := float(hr.payroll().total_mes)
	for pending: Dictionary in hr.candidates.values():
		if pending.status == "contratado":
			next_payroll += float(pending.salario)
	var upd := func(val: float) -> void:
		var odds := hr.accept_chance(c.id, val)
		bar.value = clampf(roundf(odds * 100.0), 1.0, 99.0) if odds > 0.0 and odds < 1.0 else odds * 100.0
		chance.text = "%d%% de chance de aceitar" % int(bar.value)
		effect.text = "Folha com esta contratação   R$ %s/mês" % OfficeSim._money(next_payroll + val)
	spin.value_changed.connect(upd)
	upd.call(spin.value)
	_label(_hr_box, "Início no dia %d  ·  %s\nSe aceitar, as outras candidaturas desta vaga serão encerradas." % [bridge.sim.day + int(hr.rules.dias_ate_comecar), _desk_name(c.dados.mesa)], 16)
	var nav := _hr_row()
	_button(nav, "Voltar", func() -> void:
		_offer = 0.0
		refresh())
	var send := _button(nav, "Enviar proposta", func() -> void:
		var r := hr.offer(c.id, spin.value)
		if r.aceitou:
			_hr_back(false, "%s começa no dia %d." % [c.dados.apelido, r.comeca_dia])
		else:
			_hr_back(false, "%s recusou a proposta. Motivo — %s." % [c.dados.apelido, r.motivo]), Campanha.role.can("contratar"))
	UI.primary(send)


func _fill_dismissal(e: Employee) -> void:
	var hr := bridge.hr
	_record_header(e.to_data(), "DESLIGAMENTO")
	var cost := hr.rescission_estimate(e, _just_cause)
	var slip := PanelContainer.new()
	slip.add_theme_stylebox_override("panel", UI.box(UI.PAPER, 3, Color.TRANSPARENT, 16, 12))
	_hr_box.add_child(slip)
	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", 3)
	slip.add_child(items)
	var names := {"saldo": "Saldo de salário", "ferias": "Férias", "aviso_previo": "Aviso prévio",
		"decimo_terceiro": "13º proporcional", "multa_fgts": "Multa do FGTS", "total": "RESCISÃO"}
	for key: String in names:
		if not cost.has(key):
			continue
		var row := HBoxContainer.new()
		items.add_child(row)
		var n := 19 if key == "total" else 15
		_label(row, names[key], n, UI.INK)
		var amount := _label(row, "R$ " + OfficeSim._money(cost[key]), n, UI.INK)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		amount.add_theme_font_override("font", UI.NUMBERS)
	_label(_hr_box, "Caixa após rescisão   R$ %s" % OfficeSim._money(bridge.sim.money - float(cost.total)), 16, UI.GOLD)
	var friends := PackedStringArray()
	for f: Employee in bridge.sim.active_staff():
		if f != e and float(f.relacoes.get(e.id, {}).get("amizade", 0)) > 30.0:
			friends.append(f.apelido)
	if not friends.is_empty():
		_label(_hr_box, "A saída pode abalar " + ", ".join(friends) + ".", 16, UI.SOFT)
	if e.queixas > 0 or e.assedio > 0:
		_label(_hr_box, "Há queixas anteriores. A saída pode virar processo.", 16, UI.RED)
	if not e.segredos_resolvidos.is_empty():
		var just := CheckBox.new()
		just.text = "Aplicar justa causa pela confissão"
		just.button_pressed = _just_cause
		just.toggled.connect(func(on: bool) -> void:
			_just_cause = on
			refresh())
		_hr_box.add_child(just)
	var pick := _hr_choice(_hr_box, hr.rules.comunicados)
	pick.visible = not _just_cause
	var nav := _hr_row()
	_button(nav, "Cancelar", _hr_back.bind(true))
	var confirm := _button(nav, "Confirmar demissão", func() -> void:
		if float(hr.rescission_estimate(e, _just_cause).total) != float(cost.total):
			say("A rescisão mudou. Confira os valores atualizados.")
			refresh()
			return
		var r := hr.dismiss(e.id, _just_cause, str(pick.get_item_metadata(pick.selected)))
		if r.has("why"):
			_hr_back(true, str(r.why))
			return
		var lines: Array = r.conversa.get("falas", [])
		var answer := "“%s”  " % lines[-1][1] if not lines.is_empty() else ""
		_hr_back(false, "%s%s saiu. Rescisão de R$ %s.%s" % [answer, e.apelido, OfficeSim._money(r.custo), " Há processo em aberto." if r.processo else ""]), Campanha.role.can("demitir"))
	confirm.add_theme_color_override("font_color", UI.RED)


# ------------------------------------------------------------------ opções

func _fill_options() -> void:
	_clear(_opt_box)
	_label(_opt_box, "Opções", 19, Color(1, 0.85, 0.45))
	var cens := CheckButton.new()
	cens.text = "Censura com mosaico nas cenas íntimas"
	cens.button_pressed = Campanha.censor_on()
	cens.toggled.connect(func(on: bool) -> void: Campanha.set_setting("censura_mosaico", on))
	_opt_box.add_child(cens)
	_label(_opt_box, "Cenas íntimas e o banho já acontecem fora de quadro, com corte de câmera. A censura cobre a tela com mosaico antes do corte.", 13, Color(0.7, 0.75, 0.82))
	_label(_opt_box, "Seu papel", 17, Color(0.85, 0.9, 1.0))
	for r: PlayerRole in PlayerRole.all().values():
		var b := _button(_opt_box, r.name + ("" if r.unlocked else " (em breve)"), func() -> void: pass, r.unlocked)
		b.toggle_mode = true
		b.button_pressed = Campanha.role == r


func _fill_records() -> void:
	_clear(_records_box)
	var sim := bridge.sim
	var incidents := sim.response
	var n := incidents.total
	var head := _label(_records_box, "LIVRO DE OCORRÊNCIAS     /     %03d" % n, 17, UI.GOLD)
	head.add_theme_font_override("font", UI.NUMBERS)
	if incidents.suspended_until >= sim.day:
		_label(_records_box, "Supervisão externa até o dia %d. Confrontos suspensos." % incidents.suspended_until, 17, UI.RED)
	if incidents.records.is_empty():
		_label(_records_box, "Nenhuma ocorrência registrada nesta empresa.", 18, UI.SOFT)
		return
	if n > incidents.records.size():
		_label(_records_box, "Últimos %d registros." % incidents.records.size(), 15, UI.SOFT)
	for fact: Dictionary in incidents.records:
		_records_box.add_child(HSeparator.new())
		var stamp := _label(_records_box, "Nº %03d     DIA %02d    %s     R$ %s" % [fact.id, fact.day, fact.clock, OfficeSim._money(fact.cost)], 16, UI.MINT)
		stamp.add_theme_font_override("font", UI.NUMBERS)
		_label(_records_box, fact.label, 19, UI.PAPER)
		var observers: int = fact.people.size()
		var witness_note := "Sem testemunhas presenciais."
		if observers > 0:
			witness_note = "Uma testemunha." if observers == 1 else "%d testemunhas." % observers
		var result := "Em atendimento."
		if fact.resolved:
			result = "Detenção e fim do expediente." if fact.get("detained", false) else "Denúncia registrada."
		_label(_records_box, witness_note + "  " + result, 16, UI.SOFT)
		var subject: Employee = sim.by_id.get(fact.victim)
		if fact.outcome == "critical" and subject and subject.status == "hospital":
			_label(_records_box, "Previsão de retorno no dia %d." % int(subject.mente.return_day), 16, UI.GOLD)
