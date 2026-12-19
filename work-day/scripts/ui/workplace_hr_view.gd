extends CanvasLayer
signal closed
var _hr: WorkplaceHr
var _box: VBoxContainer
var _notice: Label
var _roles: OptionButton
var _offers: SpinBox
var _candidate := ""
var _person := ""
var _confirm := ""
var _tab := "vagas"

func start(hr: WorkplaceHr) -> void:
	_hr = hr
	layer = 15
	var backdrop := ColorRect.new()
	add_child(backdrop)
	backdrop.color = Color(0.03, 0.05, 0.07, 0.86)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	backdrop.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -480
	panel.offset_right = 480
	panel.offset_top = -310
	panel.offset_bottom = 310
	var pad := MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		pad.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(pad)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	pad.add_child(layout)
	_label(layout,"RECURSOS HUMANOS",32)
	_label(layout,"Vagas, entrevista e folha · as alterações entram no próximo marco do expediente.",17)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 10)
	layout.add_child(strip)
	_button(strip, "Vagas e candidatos", func(): _choose_tab("vagas"), "AbaVagas")
	_button(strip, "Equipe e folha", func(): _choose_tab("folha"), "AbaFolha")
	_button(strip, "Fechar  [Esc]", func(): closed.emit(), "FecharRH")
	_notice = _label(layout, "", 18)
	_notice.modulate = Color("#efc96d")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 414.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 9)
	scroll.add_child(_box)
	refresh()

func _label(parent: Control, value: String, size: int) -> Label:
	var n := Label.new()
	n.text = value
	n.add_theme_font_size_override("font_size", size)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size.x = 500
	parent.add_child(n)
	return n

func _button(parent: Control, value: String, action: Callable, id: String) -> Button:
	var n := Button.new()
	n.name = id
	n.text = value
	n.custom_minimum_size.y = 34
	n.pressed.connect(action)
	parent.add_child(n)
	return n

func _choose_tab(tab: String) -> void:
	_tab = tab
	_confirm = ""
	refresh()

func _message(value: String) -> void:
	_notice.text = value
	refresh()

func _clear() -> void:
	for n in _box.get_children():
		_box.remove_child(n)
		n.queue_free()

func refresh() -> void:
	_clear()
	if _tab == "folha":
		_payroll()
	else:
		_recruiting()

func _recruiting() -> void:
	_label(_box, "Caixa R$ %s  ·  Mesas disponíveis: %d" % [OfficeSim._money(_hr.sim.money), _hr.free_desks().size()], 20)
	_roles = OptionButton.new()
	_roles.name = "CargoVaga"
	for role: Dictionary in _hr.cargos():
		_roles.add_item(str(role.nome))
		_roles.set_item_metadata(_roles.item_count - 1, role.id)
	_box.add_child(_roles)
	var price := float(_hr.rules.get("anuncio_custo", 0.0))
	var publish := _button(_box,"Publicar vaga · R$ %s" % OfficeSim._money(price), _open_vacancy, "PublicarVaga")
	publish.disabled = _roles.item_count == 0 or _hr.free_desks().is_empty() or _hr.sim.money < price
	for vacancy: Dictionary in _hr.vacancies:
		if not vacancy.aberta:
			continue
		_label(_box, "%s · R$ %s/mês · %s" % [vacancy.cargo.nome, OfficeSim._money(vacancy.salario), vacancy.mesa],18)
		var vacancy_id := str(vacancy.id)
		_button(_box,"Encerrar anúncio",func(): _hr.close_vacancy(vacancy_id); _message("Anúncio encerrado. Não há devolução do custo."), "Encerrar_" + vacancy_id)
	var rows: Array = _hr.waiting()
	var active := 0
	for c: Dictionary in _hr.candidates.values():
		if c.status == "a_caminho":
			active += 1
		elif c.status == "contratado":
			_label(_box,"%s · Entrada agendada para o dia %d" % [c.dados.nome, int(c.comeca_dia)], 18)
	_label(_box,"No processo: %d a caminho · %d na recepção" % [active, rows.size()],18)
	for c: Dictionary in rows:
		var id := str(c.id)
		_button(_box, "%s · %s" % [c.dados.nome, "entrevistado" if c.status == "entrevistado" else "aguardando entrevista"],
			func(): _candidate = id; refresh(), "Pessoa_" + id)
		if _candidate != id:
			continue
		if c.status == "aguardando":
			_button(_box,"Entrevistar sobre experiência, equipe e pretensão",func(): _interview(id),"Entrevistar")
		else:
			for line: Array in c.falas:
				if line.size() >= 2:
					_label(_box,"%s: %s" % [line[0], line[1]],17)
			_offers = SpinBox.new()
			_offers.name = "SalarioProposta"
			_offers.min_value = 1000
			_offers.max_value = 50000
			_offers.step = 50
			_offers.value = float(c.pretensao)
			_offers.prefix = "R$ "
			_box.add_child(_offers)
			_button(_box,"Fazer proposta mensal",func(): _offer(id),"FazerProposta")

func _open_vacancy() -> void:
	if _roles.selected < 0:
		return
	var r: Dictionary = _hr.open_vacancy(str(_roles.get_selected_metadata()))
	_message(str(r.get("why","Anúncio registrado. Candidatos chegam ao longo do expediente.")))

func _interview(id: String) -> void:
	var result: Dictionary = _hr.interview(id,["experiencia","equipe","pretensao"])
	_message(str(result.get("why","Entrevista concluída. A proposta depende de valor e aceitação.")))

func _offer(id: String) -> void:
	var result: Dictionary = _hr.offer(id,float(_offers.value))
	var accepted := bool(result.get("aceitou",false))
	_message("Proposta aceita. Entrada no dia %d." % int(result.comeca_dia) if accepted else str(result.get("motivo","Proposta não aceita.")).capitalize())

func _payroll() -> void:
	var row := _hr.payroll()
	_label(_box,"%d vínculos ativos · R$ %s/mês · R$ %s por expediente" % [row.pessoas,OfficeSim._money(row.total_mes),OfficeSim._money(row.por_dia)],21)
	for person: Dictionary in row.linhas:
		var id := str(person.id)
		_button(_box,"%s · %s · R$ %s" % [person.nome,person.cargo,OfficeSim._money(person.salario)],
			func(): _person = id; _confirm = ""; refresh(), "Vinculo_" + id)
		if id != _person:
			continue
		var e: Employee = _hr.sim.by_id.get(id)
		var label := "Desligar · R$ %s" % OfficeSim._money(_hr.rescission_estimate(e))
		if _confirm == id:
			var go := _button(_box,"Confirmar " + label.to_lower(),func(): _dismiss(id),"ConfirmarDesligamento")
			go.disabled = _hr.sim.money < _hr.rescission_estimate(e)
		else:
			_button(_box,label,func(): _confirm = id; refresh(),"PrepararDesligamento")

func _dismiss(id: String) -> void:
	if _confirm != id:
		return
	var result := _hr.dismiss(id)
	_confirm = ""
	_person = ""
	_message(str(result.why) if result.has("why") else "Vínculo encerrado. Rescisão debitada: R$ %s." % OfficeSim._money(float(result.custo)))
