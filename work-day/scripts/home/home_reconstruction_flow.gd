extends CanvasLayer
## Optional host overlay. This module does not create, advance, pause or restore OfficeSim.
## See docs/HOME_777_RECONSTRUCTION.md for the single-writer host contract.
signal morning_departure(next_day: int)
signal domestic_notice(text: String)

const State = preload("res://scripts/home/home_reconstruction.gd")
const World = preload("res://scripts/home/home_reconstruction_world.gd")
const Broker = preload("res://scripts/home/home_broker_overlay.gd")
const TEXT := {
	"save_indisponivel": "Não foi possível abrir o progresso de casa.",
	"versao_nova": "A casa foi salva em uma versão mais recente.",
	"falha_ao_salvar": "Não foi possível salvar em casa. Nada foi aplicado.",
	"confirmar_sono": "Pressione E novamente para dormir e avançar até 07h30.",
	"objeto_distante": "Aproxime-se do objeto pelo lado livre.",
	"precisa_dormir": "O expediente agora é amanhã. Durma antes de sair.",
	"ja_dormiu": "Você já descansou nesta noite.",
	"tarde_demais": "Já é muito tarde. É melhor descansar.",
	"hora_de_trabalhar": "É hora do próximo expediente.",
	"sem_integracao": "O retorno ao expediente ainda não está conectado.",
	"saldo_insuficiente": "Saldo pessoal insuficiente.",
	"fora_de_casa": "A corretora fecha antes do expediente começar.",
	"compra_invalida": "Este imóvel não está disponível para essa mudança.",
	"turno_inconsistente": "A data da empresa e a da casa não coincidem. Nenhum turno avançou."
}
var state := State.new()
var world: World
var _root: Control
var _view: SubViewport
var _headline: Label
var _needs: Label
var _status: Label
var _prompt: Label
var _household: Label
var _exit_pending := false
var _sleep_arm := false
var _looks: Dictionary
var _broker: Broker
var _switching_house := false

func prepare(company: String, boss_looks: Dictionary, test_save := "") -> Dictionary:
	_looks = boss_looks.duplicate(true)
	return state.open(company, test_save)

func prepare_embedded(company: String, profile: String, campaign: String, boss_looks: Dictionary, loaded: Dictionary, commit: Callable) -> Dictionary:
	_looks = boss_looks.duplicate(true)
	return state.open_embedded(company, profile, campaign, loaded, commit)

func enter_after_report(day: int, clock_minute: int, personal_payout_cents: int) -> Dictionary:
	if not is_inside_tree():
		return {"ok": false, "error": "host_ausente"}
	var outcome := state.begin_evening(day, clock_minute, personal_payout_cents)
	if outcome.ok:
		resume()
	else:
		announce(str(outcome.error))
	return outcome

func resume() -> bool:
	if not is_inside_tree() or state.snapshot.is_empty() or state.snapshot.phase not in ["evening", "morning_ready"]:
		return false
	if is_instance_valid(_root):
		return true
	layer = 30
	_exit_pending = false
	_sleep_arm = false
	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wrap := SubViewportContainer.new()
	wrap.stretch = true
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(wrap)
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.world_3d = World3D.new()
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_view.size = Vector2i(1024, 576)
	wrap.add_child(_view)
	GraphicsQuality.apply(_view, null, true)
	_mount_property()
	_make_hud()
	_refresh()
	return true

func office_checkpoint_ack(office_day: int) -> Dictionary:
	if not _exit_pending:
		return {"ok": false, "error": "turno_inconsistente"}
	var result := state.mark_office_started(office_day)
	if not result.ok:
		release_departure(str(result.error))
		return result
	_root.queue_free()
	_root = null
	world = null
	_view = null
	_exit_pending = false
	return result

func release_departure(code: String) -> void:
	_exit_pending = false
	announce(code)

func interact_here() -> Dictionary:
	if _switching_house or is_instance_valid(_broker):
		return {"ok": false, "error": "menu_aberto"}
	if world == null:
		return {"ok": false, "error": "fora_de_casa"}
	var nearest: Dictionary = world.nearest()
	if nearest.is_empty():
		_sleep_arm = false
		announce("objeto_distante")
		return {"ok": false, "error": "objeto_distante"}
	return attempt(str(nearest.id))

func attempt(id: String) -> Dictionary:
	if _switching_house or is_instance_valid(_broker):
		return {"ok": false, "error": "menu_aberto"}
	if world == null or _exit_pending or not world.can_use(id):
		_sleep_arm = false
		announce("objeto_distante")
		return {"ok": false, "error": "objeto_distante"}
	var result: Dictionary = state.action(id, _sleep_arm and id == "sleep")
	_sleep_arm = not result.ok and result.error == "confirmar_sono"
	if not result.ok:
		announce(str(result.error))
		return result
	if result.has("office_day"):
		if morning_departure.get_connections().size() != 1:
			announce("sem_integracao")
			return {"ok": false, "error": "sem_integracao"}
		_exit_pending = true
		morning_departure.emit(int(result.office_day))
	elif result.has("properties"):
		open_broker(result.properties)
	else:
		announce(str(result.message))
		if not result.get("no_change", false):
			world.cue(id, str(result.get("pose", "parado")))
		_refresh()
	return result

func _mount_property() -> void:
	if is_instance_valid(world):
		_view.remove_child(world)
		world.queue_free()
	world = World.new()
	_view.add_child(world)
	world.build(state.plan(), state.catalog.palette, state.catalog.family, _looks)
	world.set_family_station(state.family_station())

func open_broker(listings: Array) -> void:
	if world == null or not world.can_use("broker") or is_instance_valid(_broker):
		return
	world.set_drive(Vector2.ZERO)
	_broker = Broker.new()
	_root.add_child(_broker)
	_broker.setup(listings, _format_cash(int(state.snapshot.cash_cents)), state.snapshot.phase == "evening")
	_broker.close_requested.connect(close_broker)
	_broker.purchase_requested.connect(_purchase_at_broker)

func close_broker() -> void:
	if not is_instance_valid(_broker):
		return
	_broker.hide()
	_broker.queue_free()
	_broker = null

func _purchase_at_broker(id: String) -> void:
	if _switching_house or not is_instance_valid(_broker) or not world.can_use("broker"):
		return
	var outcome := state.buy(id, true)
	if not outcome.ok:
		_broker.show_problem(str(TEXT.get(outcome.error, outcome.error)))
		return
	_switching_house = true
	close_broker()
	var transition := ColorRect.new()
	transition.color = Color("#222733")
	_root.add_child(transition)
	transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mount_property()
	_refresh()
	announce("Mudança concluída. Você está na entrada da nova casa.")
	var fade := transition.create_tween()
	fade.tween_property(transition, "modulate:a", 0.0, 0.4)
	fade.finished.connect(func() -> void:
		transition.queue_free()
		_switching_house = false)


func announce(code_or_text: String) -> void:
	var message := str(TEXT.get(code_or_text, code_or_text))
	if is_instance_valid(_status):
		_status.text = message
	domestic_notice.emit(message)

func _refresh() -> void:
	if not is_instance_valid(_headline):
		return
	var morning: bool = state.snapshot.phase == "morning_ready"
	var minute := int(state.snapshot.minute)
	var label := str(state.catalog.properties[int(state.snapshot.tier)].label)
	_headline.text = "%s  ·  Dia %d, %02d:%02d  ·  %s pessoais" % [label, int(state.snapshot.day) + int(morning), minute / 60, minute % 60, _format_cash(int(state.snapshot.cash_cents))]
	var needs := PackedStringArray()
	for id: String in state.catalog.needs_labels:
		needs.append("%s %d" % [state.catalog.needs_labels[id], int(state.snapshot.needs[id])])
	_needs.text = "   ·   ".join(needs)
	world.set_family_station(state.family_station())
	if morning:
		world.show_morning()

func _format_cash(cents: int) -> String:
	return "R$ %d,%02d" % [cents / 100, cents % 100]

func _make_hud() -> void:
	var top := PanelContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 20.0
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(vb)
	_headline = _label(vb, 29)
	_needs = _label(vb, 21)
	var footer := PanelContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	footer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	footer.offset_bottom = -22.0
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(lines)
	_prompt = _label(lines, 23)
	_household = _label(lines, 19)
	_household.hide()
	_status = _label(lines, 20)
	_status.custom_minimum_size.x = 660.0
	_status.custom_minimum_size.y = 30.0
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "WASD anda  ·  O alterna o ângulo  ·  E usa o alvo próximo"

func _label(parent: Control, font: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _process(_delta: float) -> void:
	if world == null:
		return
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var z := int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	world.set_drive(Vector2.ZERO if _exit_pending or _switching_house or is_instance_valid(_broker) else Vector2(x, z))
	var nearby := world.nearest()
	var id := str(nearby.get("id", ""))
	if _sleep_arm and id != "sleep":
		_sleep_arm = false
	_prompt.text = "E  %s" % state.catalog.actions[id].label if not id.is_empty() else "Caminhe até um objeto ou pessoa"
	var proposal := state.household_choice()
	_household.visible = not proposal.is_empty() and not _exit_pending and not _switching_house and not is_instance_valid(_broker) and world.can_use("family")
	if _household.visible:
		_household.text = "F  %s" % str(proposal.label)

func _share_household() -> void:
	if _switching_house or _exit_pending or is_instance_valid(_broker) or world == null or not world.can_use("family"):
		return
	_sleep_arm = false
	var outcome := state.share_household_time()
	if not outcome.ok:
		announce(str(outcome.error))
		return
	announce(str(outcome.message))
	if not outcome.get("no_change", false):
		world.cue("household", str(outcome.pose))
		_refresh()


func _input(event: InputEvent) -> void:
	if world == null or not event is InputEventKey or not event.pressed or event.echo:
		return
	if is_instance_valid(_broker):
		if event.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_broker()
		return
	if event.physical_keycode == KEY_E:
		get_viewport().set_input_as_handled()
		interact_here()
	elif event.physical_keycode == KEY_F:
		get_viewport().set_input_as_handled()
		_share_household()
	elif event.physical_keycode == KEY_O:
		get_viewport().set_input_as_handled()
		world.toggle_camera()
