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
var _msg: Label
var _refresh_t := 0.0
var _interview := ""             # candidato em entrevista
var _asked: Array = []
var _tone := "cordial"
var _confirm_fire := ""


func bind(b: StructureBridge, scene_cut: SceneCut) -> void:
	bridge = b
	cut = scene_cut


func _ready() -> void:
	layer = 6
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
	_panel.offset_top = 184
	_panel.offset_bottom = -18
	_panel.hide()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := _label(head, "GESTÃO", 26, UI.PAPER)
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

func _fill_hr() -> void:
	_clear(_hr_box)
	var hr := bridge.hr
	var pay := hr.payroll()
	_label(_hr_box, "Folha de pagamento", 19, Color(1, 0.85, 0.45))
	_label(_hr_box, "%d pessoas · R$ %s por mês (R$ %s por dia de expediente)" % [int(pay["pessoas"]), OfficeSim._money(pay["total_mes"]), OfficeSim._money(pay["por_dia"])], 14)
	# entrevista em andamento
	if _interview != "" and hr.candidates.has(_interview):
		_fill_interview(hr.candidates[_interview])
		return
	_label(_hr_box, "Abrir vaga", 17, Color(0.85, 0.9, 1.0))
	var row := HBoxContainer.new()
	_hr_box.add_child(row)
	var pick := OptionButton.new()
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c: Dictionary in hr.cargos():
		pick.add_item(str(c.get("nome", "")))
		pick.set_item_metadata(pick.item_count - 1, str(c.get("id", "")))
	row.add_child(pick)
	var free := hr.free_desks().size()
	_button(row, "Anunciar (R$ %s)" % OfficeSim._money(float(hr.rules.get("anuncio_custo", 0))), func() -> void:
		var v := hr.open_vacancy(str(pick.get_item_metadata(pick.selected)))
		say(str(v.get("why", "Vaga aberta. Candidatos chegam em até dois dias.")))
		refresh(), free > 0 and Campanha.role.can("abrir_vaga"), "não tem mesa livre" if free == 0 else "")
	_label(_hr_box, "1 mesa livre" if free == 1 else "%d mesas livres" % free, 15, UI.SOFT)
	for v: Dictionary in hr.vacancies:
		if v["aberta"]:
			var n := hr.candidates.values().filter(func(c: Dictionary) -> bool: return c["vaga"] == v["id"] and c["status"] in ["a_caminho", "aguardando", "entrevistado"]).size()
			var vid := str(v["id"])
			var vrow := HBoxContainer.new()
			_hr_box.add_child(vrow)
			_label(vrow, "Vaga de %s · %d candidato(s)" % [v["cargo"].get("nome", ""), n], 14)
			_button(vrow, "Fechar", func() -> void: hr.close_vacancy(vid); refresh())
	_label(_hr_box, "Candidatos na recepção", 17, Color(0.85, 0.9, 1.0))
	var w := hr.waiting()
	if w.is_empty():
		_label(_hr_box, "Ninguém esperando agora.", 13, Color(0.7, 0.75, 0.82))
	for c: Dictionary in w:
		var d: Dictionary = c["dados"]
		var cid := str(c["id"])
		_label(_hr_box, "%s, %d anos · %s%s" % [d["nome"], int(d["idade"]), d["cargo"], " (já entrevistado)" if c["status"] == "entrevistado" else ""], 15)
		var crow := HBoxContainer.new()
		_hr_box.add_child(crow)
		_button(crow, "Entrevistar", func() -> void:
			_interview = cid
			_asked.clear()
			refresh(), Campanha.role.can("entrevistar"))
		_button(crow, "Dispensar", func() -> void: c["status"] = "dispensado"; refresh())
	_label(_hr_box, "Equipe", 17, Color(0.85, 0.9, 1.0))
	for line: Dictionary in pay["linhas"]:
		var e: Employee = bridge.sim.by_id.get(line["id"])
		if e == null:
			continue
		var erow := HBoxContainer.new()
		_hr_box.add_child(erow)
		var l := _label(erow, "%s · %s · R$ %s" % [e.apelido, e.cargo, OfficeSim._money(e.salario)], 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var eid := e.id
		if _confirm_fire == eid:
			var est := hr.rescission_estimate(e, false)
			_button(erow, "Confirmar (≈R$ %s)" % OfficeSim._money(est["total"]), func() -> void:
				var r := hr.dismiss(eid, false)
				_confirm_fire = ""
				say(str(r.get("why", "Demitido(a). Rescisão: R$ %s." % OfficeSim._money(float(r.get("custo", 0.0))))))
				refresh())
			_button(erow, "Não", func() -> void: _confirm_fire = ""; refresh())
		else:
			var dismiss := _button(erow, "Demitir", func() -> void: _confirm_fire = eid; refresh(), Campanha.role.can("demitir"))
			dismiss.add_theme_color_override("font_color", UI.RED)


func _fill_interview(c: Dictionary) -> void:
	var hr := bridge.hr
	var d: Dictionary = c["dados"]
	_label(_hr_box, "Entrevista: %s" % d["nome"], 19, Color(1, 0.85, 0.45))
	_label(_hr_box, "%d anos · %s · na sala: %s" % [int(d["idade"]), d["cargo"], bridge.sim.layout.room_name(hr.interview_room())], 14)
	for f: Variant in c["falas"]:
		var pair: Array = f
		_label(_hr_box, "%s: %s" % [pair[0], pair[1]], 14, Color(0.8, 0.86, 0.95) if pair[0] == "você" else Color(0.95, 0.9, 0.8))
	var rev: Dictionary = c["revelado"]
	if not rev.is_empty():
		var parts := PackedStringArray()
		for k: String in rev:
			var val: Variant = rev[k]
			parts.append("%s: %s" % [k.replace("_", " "), ("R$ " + OfficeSim._money(float(val))) if k == "pretensao" else str(val)])
		_label(_hr_box, "O que você sabe: " + ", ".join(parts), 13, Color(0.7, 0.95, 0.75))
	_label(_hr_box, "Escolha até três perguntas e o tom:", 14)
	for q: Dictionary in hr.questions():
		var cb := CheckBox.new()
		cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb.text = str(q["texto"]) + (" (!)" if q.get("inadequada", false) else "")
		cb.tooltip_text = "Pergunta inadequada: pode virar queixa." if q.get("inadequada", false) else ""
		cb.button_pressed = q["id"] in _asked
		var qid := str(q["id"])
		cb.toggled.connect(func(on: bool) -> void:
			if on and not qid in _asked and _asked.size() < 3:
				_asked.append(qid)
			elif not on:
				_asked.erase(qid)
			cb.set_pressed_no_signal(qid in _asked))
		_hr_box.add_child(cb)
	var tone := OptionButton.new()
	for t: Dictionary in hr.tones():
		tone.add_item(str(t["nome"]))
		tone.set_item_metadata(tone.item_count - 1, str(t["id"]))
		if t["id"] == _tone:
			tone.select(tone.item_count - 1)
	tone.item_selected.connect(func(i: int) -> void: _tone = str(tone.get_item_metadata(i)))
	_hr_box.add_child(tone)
	_button(_hr_box, "Fazer as perguntas", func() -> void:
		var r := hr.interview(str(c["id"]), _asked, _tone)
		_asked.clear()
		say(str(r.get("why", "")))
		refresh(), c["status"] in ["aguardando", "entrevistado"])
	if c["status"] in ["aguardando", "entrevistado"]:
		var orow := HBoxContainer.new()
		_hr_box.add_child(orow)
		var spin := SpinBox.new()
		spin.min_value = 1000
		spin.max_value = 60000
		spin.step = 50
		spin.value = float(c["pretensao"]) if rev.has("pretensao") else float(d.get("salario", 4000))
		spin.prefix = "R$"
		orow.add_child(spin)
		var chance := _label(_hr_box, "", 13, Color(0.7, 0.75, 0.82))
		var upd := func(val: float) -> void: chance.text = "chance de aceitar ≈ %d%%" % int(hr.accept_chance(str(c["id"]), val) * 100.0)
		upd.call(spin.value)
		spin.value_changed.connect(upd)
		_button(_hr_box, "Fazer proposta", func() -> void:
			var r := hr.offer(str(c["id"]), spin.value)
			say("Aceitou! Começa no dia %d." % int(r["comeca_dia"]) if r["aceitou"] else "Recusou: %s." % r["motivo"])
			_interview = ""
			refresh(), Campanha.role.can("contratar"))
	else:
		_label(_hr_box, "Situação: %s" % c["status"], 14, Color(1, 0.6, 0.55))
	_button(_hr_box, "Voltar", func() -> void: _interview = ""; refresh())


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
