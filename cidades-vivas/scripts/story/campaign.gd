extends CanvasLayer
## Cola a campanha ao mundo jogável já montado. O elenco ocupa os pontos da
## etapa ativa. Fora da cena e do fichário, ficam só os dados do diário.

const Journal = preload("res://scripts/story/journal.gd")
const Portrait = preload("res://scripts/story/portrait.gd")
const Clues = preload("res://scripts/story/clues.gd")
const REACH := 3.4

var game: Node
var journal := Journal.new()
var target := Vector3.INF
var launch_at := Vector3.INF
var house: Dictionary = {}
var bar: Button
var card: PanelContainer
var content: VBoxContainer
var choices: PanelContainer
var answers: VBoxContainer
var casting := Node3D.new()
var roles: Array = []
var dialogue: DialogueBox
var speaking := ""
var checkpoint_path := Journal.SAVE
var _owns_pause := false
var _marker: Label3D


func setup(g: Node, resume: bool) -> void:
	game = g
	journal.setup()
	if journal.spec.is_empty():
		push_error("Maré Alta: roteiro não carregado")
		queue_free()
		return
	if resume:
		if not journal.restore(checkpoint_path):
			game.hud.toast("Checkpoint indisponível. A história voltou à chegada.", "missao")
		elif journal.moment >= 0.0:
			Clock.advance(journal.moment - Clock.minutes)
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	dialogue = game.hud.dialogue
	dialogue.appearance_provider = _appearance
	dialogue.finished.connect(_dialogue_done)
	game.player.fishing.caught.connect(_fish_caught)
	game.world.add_child(casting)
	casting.name = "ElencoMareAlta"
	_marker = Label3D.new()
	_marker.font_size = 28
	_marker.outline_size = 7
	_marker.modulate = Color("#ebc097")
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.pixel_size = 0.009
	casting.add_child(_marker)
	_make_ui()
	_load_target()
	if launch_at.is_finite():
		_arrive(launch_at)
	if not resume:
		_checkpoint()
	game.hud.show_intro("MARÉ ALTA", "Porto Aurora · J abre o diário")


func _appearance(id: String) -> Dictionary:
	if id == "protagonista":
		var current: Dictionary = game.player.looks
		return current
	return DB.characters.get(id, {}).get("aparencia", {})


func _location(key: String) -> Dictionary:
	var loc: Dictionary = journal.spec["locais"].get(key, {})
	if loc.is_empty():
		return {}
	if loc.has("area"):
		var coast: CostaVerde = game.get("costa")
		return _map_location(coast.data, loc) if is_instance_valid(coast) else {}
	if loc.has("pier"):
		for pier: Pier in game.piers:
			if pier.def.get("nome", "") == loc["pier"]:
				var x := float(pier.def["x"])
				var z := float(pier.def["z0"])
				return {"at": Vector3(x, pier.deck_y, z + float(loc.get("avanco", 6.0))),
					"outside": Vector3(x, game.city.terrain.height(x, z - 6.0), z - 6.0), "deck": true}
	if loc.has("at"):
		var q := DB.v3(loc["at"])
		q.y = game.city.terrain.height(q.x, q.z)
		var point: Vector3 = game.sidewalk_near(q)
		return {"at": point, "outside": point}
	for b: Building in game.city.buildings:
		var match_name: bool = loc.has("predio") and b.display_name == loc["predio"]
		var match_kind: bool = loc.has("tipo_predio") and String(b.def.get("id", "")).get_slice("_", 0) == loc["tipo_predio"]
		if not (match_name or match_kind):
			continue
		if not loc.has("comodo"):
			return {"at": b.entrance_world, "outside": b.entrance_world}
		var fallback: Dictionary = {}
		for rm: Dictionary in b.rooms.values():
			if rm.get("tipo", "") != loc["comodo"]:
				continue
			var result := {"at": rm["center"], "outside": b.entrance_world, "bid": b.bid, "unit": rm["unit"]}
			if int(rm["floor"]) == int(loc.get("andar", 0)):
				return result
			if fallback.is_empty():
				fallback = result
		return fallback
	return {}


## Usa uma área pública publicada no mapa, nunca um prédio inventado ou
## coordenadas da fatia de Porto Aurora como se fossem outra cidade.
static func _map_location(data: WorldData, loc: Dictionary) -> Dictionary:
	var districts: Array = data.meta.get("bairros", [])
	var best: Dictionary = {}
	var nearest := INF
	for area: Dictionary in data.meta.get("areas", []):
		if area.get("tipo", "") != loc["area"]:
			continue
		var i := int(area.get("bairro", -1))
		if i < 0 or i >= districts.size() or districts[i].get("cidade") != loc["cidade"]:
			continue
		if loc.has("bairro") and districts[i].get("nome") != loc["bairro"]:
			continue
		var center := DB.v3(area["c"])
		var reference := DB.v3(districts[i].get("c", area["c"]))
		var score := center.distance_to(reference)
		if score > float(loc.get("limite_bairro", INF)) or score >= nearest:
			continue
		var r := float(area.get("rot", 0.0))
		for s: float in [1.0, -1.0]:
			var point := center + Basis(Vector3.UP, r) * Vector3(0, 0, s * (float(area.get("d", 12.0)) * 0.5 + 7.0))
			if data.is_water(point.x, point.z):
				continue
			point.y = data.height(point.x, point.z)
			nearest = score
			best = {"at": point, "outside": point, "state_map": true}
			break
	return best


func _arrive(point: Vector3) -> void:
	var coast: CostaVerde = game.get("costa")
	if is_instance_valid(coast) and not coast.in_handmade_slice(point):
		coast.preload_around(point, 1)
	game.player.global_position = point + Vector3.UP * 0.18
	game.player.velocity = Vector3.ZERO
	game.camera.focus = game.player.global_position
	game.camera._apply(true)


func _load_target() -> void:
	for actor in casting.get_children():
		if actor != _marker:
			actor.queue_free()
	_drop_roles()
	var beat := journal.step()
	if beat.is_empty():
		_marker.hide()
		target = Vector3.INF
		bar.text = "MARÉ ALTA  ·  J   Diário"
		return
	var loc := _location(beat["local"])
	if loc.is_empty():
		target = Vector3.INF
		_marker.hide()
		bar.text = "Destino não disponível nesta versão  ·  J  Diário"
		return
	target = loc["at"]
	_marker.global_position = target + Vector3.UP * 2.37
	_marker.text = beat.get("acao", "MARÉ ALTA")
	if beat.has("adereco"):
		var prop := Clues.create(beat["adereco"])
		casting.add_child(prop)
		prop.global_position = target + Vector3(0, 0, -1.55)
	launch_at = loc["outside"]
	house = _location("sala")
	if not house.is_empty() and journal.evidence.has("chave"):
		game.sim.player_home = {"bid": house["bid"], "unit": house["unit"]}
	var ids: Array = beat.get("elenco", [])
	for i in ids.size():
		var id: String = ids[i]
		var look := _appearance(id)
		if look.is_empty():
			continue
		var at := target + Vector3((float(i) - (ids.size() - 1) * 0.5) * 1.05, 0, -0.7)
		if loc.get("state_map", false):
			at.y = game.costa.ground_height(at.x, at.z)
		elif not loc.get("deck", false):
			at.y = game.city.terrain.height(at.x, at.z)
		roles.append({"id": id, "look": look, "at": at, "actor": null, "job": null})
	game.hud.set_waypoint(launch_at)


func _process(dt: float) -> void:
	if not is_instance_valid(game) or journal.step().is_empty():
		return
	var player: Player = game.player
	var distance := player.global_position.distance_to(target)
	var close := distance < 32.0
	_marker.visible = close and speaking.is_empty()
	for role: Dictionary in roles:
		var existing: Node3D = role["actor"]
		if is_instance_valid(existing):
			if distance > 96.0:
				existing.queue_free()
				role["actor"] = null
				role.erase("anim")
			else:
				existing.visible = close
				if not get_tree().paused and close:
					role["anim"].update(dt)
			continue
		if role["job"] == null and close:
			role["job"] = HumanBuilder.start(role["look"])
		var job: HumanBuilder.BuildJob = role["job"]
		if job != null and job.done():
			if not close:
				job.drop()
				role["job"] = null
				continue
			var actor := HumanBuilder.assemble(job.take())
			casting.add_child(actor)
			actor.global_position = role["at"]
			actor.rotation.y = PI if player.global_position.z < target.z else 0.0
			var a := HumanAnimator.new()
			a.setup(actor.get_node("esqueleto"), actor.get_meta("j"), int(hash(role["id"])))
			role["actor"] = actor
			role["anim"] = a
			role["job"] = null
	var nearby := player.global_position.distance_to(target) <= REACH and player.mode == Player.FOOT
	var beat := journal.step()
	if not target.is_finite():
		return
	var act := str(beat.get("acao", "Conversar"))
	var prompt := ("E  " + act) if nearby else ("%d m" % ceili(player.global_position.distance_to(target)) if target.is_finite() else "")
	bar.text = "%s  ·  %s  |  %s  ·  J Diário" % [beat["missao"], journal.spec["locais"][beat["local"]]["nome"], prompt]


func _input(ev: InputEvent) -> void:
	if not is_instance_valid(game) or not is_instance_valid(bar):
		return
	var key := ev as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_J and speaking.is_empty() and (card.visible or not get_tree().paused):
		_toggle_journal()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("pausar") and (card.visible or not speaking.is_empty()):
		if card.visible:
			_hide_journal()
		else:
			speaking = ""
			dialogue.cancel()
			dialogue.manual = false
			choices.hide()
			_unpause()
		get_viewport().set_input_as_handled()
	elif not get_tree().paused and ev.is_action_pressed("interagir") and begin():
		get_viewport().set_input_as_handled()


func begin() -> bool:
	var p: Player = game.player
	if not speaking.is_empty() or p.mode != Player.FOOT or p.global_position.distance_to(target) > REACH:
		return false
	var beat := journal.step()
	if beat.is_empty():
		return false
	speaking = journal.current
	var event: String = beat.get("evento", "")
	var hours: Array = beat.get("horario", [])
	var too_early := hours.size() == 2 and not Clock.in_window(Clock.hour_f(), float(hours[0]), float(hours[1]))
	if too_early or (event != "" and not journal.flags.get(event, false)):
		_pause()
		var reason := str(beat.get("fora_horario", "Ainda não é hora. A oferta pode chegar por escrito.")) if too_early else "Pesque perto do Joca ou ajude a remendar a rede."
		_alternative_panel(reason, too_early)
		return true
	dialogue.manual = true
	_pause()
	for line: Array in journal.lines(beat):
		dialogue.show_line(line[0], line[1], line[2])
	if not dialogue.visible:
		_dialogue_done()
	return true


func _fish_caught(fish: Dictionary) -> void:
	if journal.current != "pesca_joca" or not target.is_finite() or game.player.global_position.distance_to(target) > 32.0:
		return
	var name_pt := "Pescado"
	for species: Dictionary in DB.fishing.get("peixes", []):
		if species.get("id", "") == fish.get("id", ""):
			name_pt = str(species.get("nome", name_pt))
			break
	journal.flags["pescou_joca"] = true
	journal.evidence["pescado_joca"] = "%s · %.2f kg. Joca espera para conferir a partilha." % [name_pt, fish.get("kg", 0.0)]
	_checkpoint()
	game.hud.toast("Mostre a captura a Joca.", "missao")


func _alternative_panel(label: String, wait_allowed: bool) -> void:
	for child in answers.get_children():
		answers.remove_child(child)
		child.queue_free()
	answers.add_child(_line(label, 21))
	var alt := Button.new()
	alt.text = journal.step().get("sem_horario", "Encontrar Lívia no cais") if wait_allowed else "Ajudar Joca a remendar a rede"
	answers.add_child(alt)
	alt.pressed.connect(func() -> void:
		if journal.fallback(speaking):
			_checkpoint()
			_load_target()
		_close_choice())
	if wait_allowed:
		var wait := Button.new()
		wait.text = "Esperar o horário de atendimento"
		answers.add_child(wait)
		wait.pressed.connect(func() -> void:
			Clock.advance(fposmod(float(journal.step()["horario"][0]) * 60.0 - Clock.minute_of_day(), 1440.0) + 0.1)
			_close_choice()
			begin())
	var again := Button.new()
	again.text = "Voltar"
	answers.add_child(again)
	again.pressed.connect(_close_choice)
	choices.show()
	alt.grab_focus()


func _close_choice() -> void:
	speaking = ""
	dialogue.manual = false
	choices.hide()
	_unpause()


func _dialogue_done() -> void:
	if speaking.is_empty():
		return
	var options := journal.options(journal.step())
	if options.is_empty():
		_resolve(-1)
		return
	for item in answers.get_children():
		item.queue_free()
	answers.add_child(_line("O que Bastos faz?", 21))
	var first: Button
	for i in options.size():
		var b := Button.new()
		b.text = options[i]["texto"]
		b.pressed.connect(_resolve.bind(i))
		answers.add_child(b)
		if i == 0:
			first = b
	choices.show()
	if first:
		first.grab_focus()


func _resolve(i: int) -> void:
	var beat := journal.step()
	var destination: Dictionary = {}
	if beat.has("transferencia"):
		destination = _location(beat["transferencia"])
		if destination.is_empty():
			_close_choice()
			game.hud.toast("O terminal de destino não está disponível neste mapa. Seu progresso foi mantido.", "missao")
			return
	var next := journal.confirm(speaking, i)
	if not next:
		return
	speaking = ""
	dialogue.manual = false
	choices.hide()
	_unpause()
	if beat.has("espera_ate"):
		Clock.advance(fposmod(float(beat["espera_ate"]) * 60.0 - Clock.minute_of_day(), 1440.0) + 0.1)
	if not destination.is_empty():
		Clock.advance(76.0)
	_checkpoint()
	_load_target()
	if not destination.is_empty():
		_arrive(destination["outside"])
		game.hud.show_intro("NOVA PAULÂNIA", "Capítulo 2 · Concreto")
	if journal.current.is_empty():
		game.hud.toast("Trecho disponível concluído. O diário guarda as decisões.", "missao")


func _checkpoint() -> void:
	journal.moment = Clock.minutes
	if journal.checkpoint(checkpoint_path) != OK:
		game.hud.toast("Não foi possível salvar o diário de Maré Alta.", "missao")


func _pause() -> void:
	if not get_tree().paused:
		_owns_pause = true
		get_tree().paused = true


func _unpause() -> void:
	if _owns_pause:
		get_tree().paused = false
		_owns_pause = false


func _toggle_journal() -> void:
	if card.visible:
		_hide_journal()
		return
	if not speaking.is_empty() or get_tree().paused:
		return
	_pause()
	_show_journal()


func _hide_journal() -> void:
	card.hide()
	_unpause()


func _make_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	bar = Button.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_left = -300
	bar.offset_right = 300
	bar.offset_top = -39
	bar.offset_bottom = -7
	bar.text = "MARÉ ALTA  ·  J Diário"
	bar.pressed.connect(_toggle_journal)
	root.add_child(bar)
	card = PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_left = 44
	card.offset_right = -44
	card.offset_top = 37
	card.offset_bottom = -52
	root.add_child(card)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 11)
	scroll.add_child(content)
	card.hide()
	choices = PanelContainer.new()
	choices.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	choices.offset_left = -330
	choices.offset_right = 330
	choices.offset_top = -264
	choices.offset_bottom = -52
	root.add_child(choices)
	answers = VBoxContainer.new()
	answers.add_theme_constant_override("separation", 7)
	choices.add_child(answers)
	choices.hide()


func _show_journal() -> void:
	_clear_content()
	content.add_child(_line("MARÉ ALTA  /  Diário de Bastos", 38))
	var beat := journal.step()
	if not beat.is_empty():
		content.add_child(_line("Agora: " + str(beat["objetivo"]), 22))
	for mission: Dictionary in journal.spec["missoes"]:
		if mission["id"] in journal.completed or mission["id"] == beat.get("missao", ""):
			var mark := "Concluída" if mission["id"] in journal.completed else "Em andamento"
			content.add_child(_line("%s  %s  ·  %s" % [mission["id"], mission["titulo"], mark], 18))
	if not journal.evidence.is_empty():
		content.add_child(_line("Pistas registradas", 27))
		for evidence: String in journal.evidence.values():
			content.add_child(_line(evidence, 19))
	if "04" in journal.completed and journal.ledger.has("caixa_quiosque"):
		content.add_child(_line("Caixa do quiosque: R$ %d  ·  saldo da dívida: R$ %d" % [journal.ledger["caixa_quiosque"], journal.ledger["saldo_divida"]], 20))
	content.add_child(_line("Pessoas conhecidas", 27))
	var list := HFlowContainer.new()
	content.add_child(list)
	for id: String in journal.seen:
		var b := Button.new()
		b.text = DB.characters[id]["nome"]
		b.pressed.connect(_show_bio.bind(id))
		list.add_child(b)
	_button("Voltar ao jogo  ·  J", _hide_journal)
	card.show()


func _show_bio(id: String) -> void:
	var row: Dictionary = DB.characters.get(id, {})
	if row.is_empty() or id not in journal.seen:
		return
	_clear_content()
	content.add_child(_line(row["nome"], 37))
	content.add_child(_line("%s  ·  %s" % [row["papel"], row["cidade"]], 20))
	var portrait := Portrait.new()
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	portrait.custom_minimum_size = Vector2(268, 268)
	content.add_child(portrait)
	portrait.show_person(id, _appearance(id))
	content.add_child(_line(row.get("bio", ""), 24))
	for id_evidence: String in row.get("revelacoes", {}):
		if journal.evidence.has(id_evidence):
			content.add_child(_line("Descoberto: " + str(row["revelacoes"][id_evidence]), 19))
	_button("Voltar ao diário", _show_journal)


func _clear_content() -> void:
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()


func _button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	content.add_child(b)
	b.pressed.connect(action)


func _line(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	return l


func _exit_tree() -> void:
	_drop_roles()
	if is_instance_valid(casting):
		casting.queue_free()


func _drop_roles() -> void:
	for role: Dictionary in roles:
		var job: HumanBuilder.BuildJob = role["job"]
		if job:
			job.drop()
	roles.clear()
