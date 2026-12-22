extends Node
## Integração no Game real. Scenario artificial only for an eligible manager modal;
## the conversations must arise and complete by normal OfficeSim ticks while offsite.
var game: Node
var sim: OfficeSim
var lift: OfficeLift
var cid := "agencia"
var checks: Array = []
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks.append({"ok": ok, "test": label})
	if not ok:
		failures += 1
		push_error("OFFSITE_SOCIAL_FAIL: " + label)


func _until(condition: Callable, frames := 600, delta := 0.055) -> bool:
	for i in frames:
		if bool(condition.call()):
			return true
		game._process(delta)
	return bool(condition.call())


func _ride(destination: int) -> bool:
	if not lift.request_access():
		return false
	if lift.phase == OfficeLift.Phase.LIVRE:
		if not _until(lift._near_call) or not lift.request_board():
			return false
	if not _until(func() -> bool: return lift.phase == OfficeLift.Phase.PAINEL):
		return false
	lift._destinations[destination].pressed.emit()
	return _until(func() -> bool: return lift.phase == OfficeLift.Phase.LIVRE and lift.floor_id == destination)


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--empresa="):
			cid = arg.substr(10)
	var social_path := "user://work_day_social_%s.json" % cid
	if FileAccess.file_exists(social_path) or FileAccess.file_exists("user://work_day_npcs.json"):
		_check(false, "precisa de diretório user:// vazio")
		_finish()
		return
	seed(777)
	game = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	game._start(cid)
	sim = game.sim
	lift = game.lift
	sim.rng.seed = 777
	sim._next_check = INF
	var boss: Worker = game.boss_w
	var original_id := boss.get_instance_id()
	var company_count := sim.staff.size()
	game.hud.set_speed(4)
	game.rig.set_mode(CameraRig.Mode.TERCEIRA)
	if not _ride(OfficeLift.Stop.PRIMEIRO):
		_check(false, "sai do escritório para o primeiro andar")
		_finish()
		return
	_check(game.rig.mode == CameraRig.Mode.TERCEIRA and lift.is_offsite() and sim.boss.get("offsite"), "primeiro andar mantém câmera e presença coerentes")
	game._open_desk("mesa_chefe")
	_check(game._desk_overlay == null and not sim.boss_act(sim.staff[0].id,"mandar_cafe").is_empty(), "fora não usa PC do escritório ou pede café à distância")
	var pending_fixture := {"quem":sim.staff[0].id,"nome":"QA","motivo":"QA","valor":0,"dia":sim.day}
	sim.processos.append(pending_fixture)
	sim._next_check = sim.abs_min
	game._process(0.1)
	_check(sim.pending_event.is_empty() and sim._checks_deferred_offsite and not pending_fixture.get("aberto", false), "modal de decisão adiado quando o chefe está fora")
	var social_before := sim.social.completed
	var clock_before := sim.abs_min
	_check(_until(func() -> bool: return sim.social.completed > social_before, 950, 0.10), "NPCs completam conversa real sem presença do chefe")
	_check(sim.abs_min > clock_before and sim.pending_event.is_empty() and not sim.social.records.is_empty(), "relógio e memória evoluem sem abrir modal no andar errado")
	game.hud.set_speed(0)
	game.rig.set_mode(CameraRig.Mode.PRIMEIRA)
	clock_before = sim.abs_min
	if not _ride(OfficeLift.Stop.ESTACIONAMENTO):
		_check(false,"primeiro para garagem mesmo com expediente pausado")
		_finish()
		return
	_check(game.rig.mode == CameraRig.Mode.PRIMEIRA and is_equal_approx(sim.abs_min,clock_before), "garagem retém primeira pessoa e pausa")
	# O movimento fora da empresa não espera o relógio. Voltar retoma o evento.
	game.hud.set_speed(4)
	if not _ride(OfficeLift.Stop.ESCRITORIO):
		_check(false, "volta da garagem")
		_finish()
		return
	game._process(0.1)
	_check(not sim.boss.get("offsite") and original_id == boss.get_instance_id() and sim.staff.size() == company_count, "retorno ao mesmo chefe, empresa e elenco")
	_check(not sim._checks_deferred_offsite and str(sim.pending_event.get("id","")) == "audiencia" and game.hud.modal_open(), "decisão pendente reaparece no piso correto")
	for child: Node in game.hud._modal_box.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			break
	_check(sim.pending_event.is_empty(), "retomada da decisão real pelo botão do HUD")
	sim._next_check = INF
	var why: String = game.desk_state.approach("mesa_chefe")
	_check(why.is_empty() and _until(func() -> bool: return game.desk_state.near("mesa_chefe")), "chefe retorna fisicamente à própria mesa")
	game._open_desk("mesa_chefe")
	_check(game._desk_overlay != null and not game.rig.is_mouse_look_active(), "PC abre no escritório, com cursor liberado")
	game._close_desk()
	game.set_process(false)
	game.hud.set_speed(0)
	var memory_before := sim.social.records.duplicate(true)
	game.queue_free()
	await get_tree().process_frame
	_check(FileAccess.file_exists(social_path), "Game salvou memória do escritório isoladamente")
	var restored := OfficeSim.new()
	restored.setup(cid, "m", 777, true)
	var expected := JSON.stringify(_canonical_memory(memory_before))
	var observed := JSON.stringify(_canonical_memory(restored.social.records))
	if expected != observed:
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(social_path))
		var before := _canonical_memory(memory_before)
		var after := _canonical_memory(restored.social.records)
		for who: String in before:
			if JSON.stringify(before[who]) != JSON.stringify(after.get(who, [])):
				print("MEMORY_DIFF ", who, " before=", before[who].size(), " saved=", (saved.get("memories",{}) as Dictionary).get(who,[]).size(), " after=", after.get(who,[]).size())
	_check(expected == observed, "memórias persistem após voltar da garagem e reabrir")
	var other := OfficeSim.new()
	other.setup("advocacia" if cid == "agencia" else "agencia", "m", 777, true)
	_check(other.social.records.is_empty() and not FileAccess.file_exists("user://work_day_npcs.json"), "memória não vaza para outra empresa nem para o editor")
	_finish()


func _canonical_memory(records: Dictionary) -> Dictionary:
	# JSON representa números como float no Godot; preserva dia e dados, não tipo numérico.
	var result := {}
	for who: String in records:
		var rows: Array = []
		for row: Dictionary in records[who]:
			rows.append({"other":str(row["other"]),"day":int(row["day"]),"kind":str(row["kind"]),
				"topic":str(row["topic"]),"outcome":str(row["outcome"])})
		result[who] = rows
	return result


func _finish() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await get_tree().process_frame
	print("OFFSITE_SOCIAL_REPORT ",JSON.stringify({"company":cid,"checks":checks,"failed":failures,"display":DisplayServer.get_name()}))
	get_tree().quit(1 if failures else 0)
