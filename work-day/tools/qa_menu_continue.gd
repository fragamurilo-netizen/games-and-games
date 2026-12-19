extends Node
## Entrada pelo botão real, sem --empresa nem chamada direta ao Game._start.
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("CONTINUE_FAIL ", label)

func _ready() -> void:
	_probe.call_deferred()

func _probe() -> void:
	var cid := ""
	var wanted := ""
	for bit in OS.get_cmdline_user_args():
		if bit.begins_with("--target="): cid = bit.trim_prefix("--target=")
		if bit.begins_with("--zone="): wanted = bit.trim_prefix("--zone=")
	var path := "user://work_day_agency_boundary_v1_%s_m.json" % cid
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var original := FileAccess.get_sha256(path)
	var game: Node = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	var button: Button = game._campaign_buttons[cid]
	check(button.text == "Continuar campanha" and button.tooltip_text.ends_with(wanted), "known_marker_in_menu")
	var f: Button
	var m: Button
	for n in game.find_children("*", "Button", true, false):
		if n.text == "a chefe": f = n
		if n.text == "o chefe": m = n
	f.pressed.emit()
	check(button.text == "Assumir esta empresa", "separate_female_advancement")
	m.pressed.emit()
	check(button.text == "Continuar campanha", "returns_to_matching_profile")
	check(FileAccess.get_sha256(path) == original, "menu_no_save_write")
	button.pressed.emit()
	# Ler o minuto no próprio clique; só depois pode rodar o primeiro quadro do expediente.
	check(game.sim != null and game.sim.company.id == cid and game.sim.money == float(raw.cash) and game.sim.day == int(raw.day) and game.sim.abs_min == float(raw.minute), "correct_campaign_id_clock_and_cash")
	game.hud.set_speed(0)
	await get_tree().process_frame
	check(game.builder.get_node_or_null("DetalhesTeto") != null, "new_ceiling_mesh_mounted")
	if wanted == "Rua":
		check(game._departure != null and game.lift.floor_id == OfficeLift.Stop.PRIMEIRO and game.boss_w.global_position.distance_to(OfficeLiftFloor.STREET_MARK) < 0.12, "street_resume")
	elif wanted == "Casa":
		check(game._home.world != null and int(game._home.state.snapshot.cash_cents) == int(raw.home.cash_cents), "one_payout_preserved_and_home_resume")
	else:
		check(not game.sim.day_over and game.hud.visible and game._departure == null, "morning_resumes_shift")
	check(FileAccess.get_sha256(path) == original, "load_same_bytes_without_writing")
	print("CONTINUE_C8 ", cid, " ", wanted, " ", checks, " ", failures)
	get_tree().quit(0 if failures == 0 else 1)
