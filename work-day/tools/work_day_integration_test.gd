extends Node
## Integração pelo Game real: empresa, corpos, relógio, evento e editor.
## Use HOME/XDG_DATA_HOME descartáveis e --qa-save para testar gravação. Recusa save preexistente.
## godot --headless --path . -- --tool=work_day_integration_test --empresa=agencia --qa-save
var passed := 0
var failed := 0
var company := "agencia"
var allow_save := false
var own_save := false
var checks: Array = []
var game: Node
var started := 0

func _ready() -> void:
	started = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			company = a.substr(10)
		if a == "--qa-save":
			allow_save = true
	if allow_save and FileAccess.file_exists(NpcStore.PATH):
		push_error("QA recusa usar diretório que já tem um save de NPCs. Use HOME/XDG_DATA_HOME novos.")
		get_tree().quit(2)
		return
	if await _run() != true:
		_check(false, "runner terminou sem erro de runtime")
	if own_save:
		DirAccess.remove_absolute(NpcStore.PATH)
	if is_instance_valid(game):
		game.queue_free()
	await get_tree().process_frame
	print("INTEGRATION_REPORT ", JSON.stringify({"company": company, "passed": passed, "failed": failed, "elapsed_ms": Time.get_ticks_msec() - started, "configured_renderer": RenderingServer.get_current_rendering_method(), "display_server": DisplayServer.get_name(), "visual_verified": false, "checks": checks}))
	get_tree().quit(1 if failed > 0 else 0)

func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + label)
	checks.append({"label": label, "pass": ok})

func _wait_bodies() -> bool:
	var until := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < until:
		game._process(1.0 / 60)
		var ready: bool = game.boss_w.ready_body()
		for w: Worker in game.workers.values():
			ready = ready and w.ready_body() and w._job == null
		if ready:
			return true
		await get_tree().create_timer(0.01).timeout
	return false

func _choose_first() -> void:
	for n in game.hud._modal_box.get_children():
		if n is Button:
			(n as Button).pressed.emit()
			return

func _run() -> bool:
	seed(8817)
	game = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	game._start(company)
	var first_sim: OfficeSim = game.sim
	game._start(company)
	_check(game.sim == first_sim, "atalho e start não duplicam partida")
	game.hud.set_speed(0)
	_check(str(game.sim.company["id"]) == company, "entrada real abre empresa pedida")
	_check(game.workers.size() == int(DB.company["total_funcionarios"]), "elenco completo da empresa")
	_check(DB.errors.is_empty(), "DB íntegro no Game")
	var ready := await _wait_bodies()
	_check(ready, "todos os corpos assíncronos montados no Game")
	if not ready:
		return false
	var bone_ok: bool = game.boss_w.anim.sk.get_bone_count() == 60
	for w: Worker in game.workers.values():
		bone_ok = bone_ok and w.anim.sk.get_bone_count() == 60
	_check(bone_ok, "todos os personagens preservam rig de 60 ossos")
	# Chega até 10:10, aceitando eventos pela mesma ação do botão do HUD.
	for i in 320:
		game.sim.tick(0.5)
		if not game.sim.pending_event.is_empty():
			_choose_first()
	for i in 90:
		game._process(1.0 / 60)
	var before: float = game.sim.abs_min
	game.hud.set_speed(1)
	game._process(0.15)
	_check(absf(game.sim.abs_min - before - 0.1) < 0.0001, "relógio avança no ritmo1x")
	game.hud.set_speed(0)
	before = game.sim.abs_min
	game._process(1.0)
	_check(is_equal_approx(game.sim.abs_min, before), "pausa não altera relógio")
	game.hud.set_speed(4)
	before = game.sim.abs_min
	game._process(0.15)
	_check(absf(game.sim.abs_min - before - 2.0) < 0.0001, "relógio avança20x sem erro")
	game.hud.set_speed(1)
	game.sim._trigger(DB.events["cliente_novo"], {})
	_check(game.hud.modal_open() and not game.sim.pending_event.is_empty(), "evento real abre escolhas no HUD")
	before = game.sim.abs_min
	game._process(1.0)
	_check(is_equal_approx(game.sim.abs_min, before), "evento aguarda decisão sem consumir expediente")
	_choose_first()
	_check(game.sim.pending_event.is_empty() and not game.hud.modal_open(), "botão resolve evento e fecha modal")
	game._process(0.15)
	_check(game.sim.abs_min > before, "relógio retoma depois da escolha")
	var e: Employee = game.sim.staff[0]
	for candidate: Employee in game.sim.staff:
		if candidate.present() and not candidate.moving and candidate.pose == "sentado_mesa":
			e = candidate
			break
	game._select(e.id)
	_check(game.workers[e.id].selected and game.selected == e.id, "ficha seleciona o Worker real")
	var history := e.historia
	var state := e.estado.duplicate(true)
	game._open_person_editor(e.id)
	_check(game._editor != null and game.speed == 0.0, "editor abre e pausa a partida")
	_check(game._editor._tabs.get_tab_count() == 7, "sete abas do editor preservadas")
	var until := Time.get_ticks_msec() + 60000
	while game._editor._body == null and Time.get_ticks_msec() < until:
		await get_tree().create_timer(0.01).timeout
	_check(game._editor._body != null, "prévia real do editor monta corpo")
	if allow_save:
		var old_body: Node3D = game.workers[e.id].body
		var nickname := e.apelido + " QA"
		var height := clampf(float(e.aparencia.get("altura", 1.7)) + 0.02, 1.45, 2.05)
		var slider_found := false
		for control in game._editor.find_children("*", "HSlider", true, false):
			var slider := control as HSlider
			if is_equal_approx(slider.min_value, 1.45) and is_equal_approx(slider.max_value, 2.05):
				slider.value = height # emite o mesmo sinal usado ao arrastar o controle
				slider_found = true
				break
		_check(slider_found and is_equal_approx(float(game._editor.data["aparencia"]["altura"]), height), "controle de altura atualiza aparência no editor")
		game._editor.data["apelido"] = nickname
		own_save = true
		game._editor._save()
		game.hud.set_speed(0)
		_check(game._editor == null and e.apelido == nickname, "salvar editor atualiza funcionário e fecha editor")
		_check(await _wait_bodies(), "rebuild após salvar conclui")
		_check(game.workers[e.id].body != old_body, "corpo é substituído sem duplicar Worker")
		_check(is_equal_approx(game.workers[e.id].anim.H, height), "novo corpo usa a altura salva pelo controle")
		_check(game.workers[e.id].anim.pose == game.workers[e.id]._anim_pose(e.pose), "rebuild preserva pose contextual")
		_check(e.historia == history and e.estado == state, "editar aparência/ficha não reescreve história nem necessidades")
		var stored := NpcStore.changes(company)
		_check(stored["editados"].has(e.id) and str(stored["editados"][e.id]["apelido"]) == nickname, "save persiste por id na empresa")
		var isolated := true
		for cid: String in DB.companies:
			if cid != company:
				isolated = isolated and (NpcStore.changes(cid)["editados"] as Dictionary).is_empty()
		_check(isolated, "save não contamina outras empresas")
		var reload := OfficeSim.new()
		reload.setup(company, "f", 8817)
		_check(reload.by_id[e.id].apelido == nickname, "nova partida carrega edição salva")
		NpcStore.reset_company(company)
	else:
		game._close_editor()
	_check(DB.errors.is_empty(), "integração termina sem erro de conteúdo")
	return true
