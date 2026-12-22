extends Node
## Percurso funcional completo sem head mounted mouse/sem salva. Testa o Game real e portas.

var game: Node
var lift: OfficeLift
var checks: Array = []
var failed := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks.append({"ok": ok, "test": label})
	if not ok:
		failed += 1
		push_error("LIFT_FAIL: " + label)


func _phase(p: int, max_count := 500) -> bool:
	for i in max_count:
		if lift.phase == p:
			return true
		game._process(0.035)
	return lift.phase == p


func _arrive_near() -> bool:
	for i in 500:
		if lift._near_call():
			return true
		game._process(0.045)
	return lift._near_call()


func _ride(dest: int) -> bool:
	lift._call.pressed.emit()
	if not _phase(OfficeLift.Phase.PAINEL):
		return false
	lift._destinations[dest].pressed.emit()
	if not _phase(OfficeLift.Phase.LIVRE):
		return false
	return lift.floor_id == dest


func _run() -> void:
	var cid := "agencia"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			cid = a.substr(10)
	game = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	game._start(cid)
	lift = game.lift
	var boss: Worker = game.boss_w
	var office: OfficeSim = game.sim
	var original_staff := office.staff.size()
	var original_builder: OfficeBuilder = game.builder
	office.rng.seed = 863
	office._next_check = INF
	_check(not lift.request_board(), "longe do hall não há teleporte")
	game.hud.set_speed(4)
	_check(lift.request_access(), "pedido longe encaminha a pé pelo hall")
	_check((office.boss["path"] as PackedVector3Array).has(office.layout.entrance), "passa pela porta real")
	if not _arrive_near():
		_check(false, "chegada a pé à cabine")
		_finish(cid)
		return
	_check(boss.global_position.distance_to(lift.hall_point()) < 1.56, "chefe chegou ao hall")
	# Pausa mantém o expediente e a cabine ainda é operável. A perspectiva segue.
	game.hud.set_speed(0)
	game.rig.set_mode(CameraRig.Mode.PRIMEIRA)
	var before := office.abs_min
	var from := boss.global_position
	if not _ride(OfficeLift.Stop.PRIMEIRO):
		_check(false, "escritório para 1º andar")
		_finish(cid)
		return
	_check(lift.door_amount >= 0.9 and lift.floor_id == OfficeLift.Stop.PRIMEIRO, "desembarque no primeiro andar, porta aberta")
	_check(not original_builder.visible and lift.active_navigation().layout != office.layout, "andar tem mapa e grade independentes")
	_check(not is_equal_approx(from.distance_to(boss.global_position), 0.0), "viajou entre plantas após embarcar")
	_check(is_equal_approx(office.abs_min, before) and game.rig.mode == CameraRig.Mode.PRIMEIRA, "perspectiva e pausa preservadas")
	_check(bool(office.boss.get("offsite", false)) and not office.boss_near(office.staff[0]), "chefe fora da percepção dos NPCs do escritório")
	var office_action := office.boss_act(office.staff[0].id,"mandar_cafe")
	_check(not office_action.is_empty(), "não conversa por andar errado")
	var p := Vector3(6.0, 0.0, 5.0)
	lift.navigate_to(p)
	for i in 140:
		game._process(0.05)
	_check((lift.active_navigation().boss["pos"] as Vector3).distance_to(p) < 0.08, "anda no primeiro andar com escritório pausado")
	_check(lift.request_access() and _arrive_near(), "volta à cabine caminhando")
	game.rig.set_mode(CameraRig.Mode.TERCEIRA)
	if not _ride(OfficeLift.Stop.ESTACIONAMENTO):
		_check(false, "primeiro para estacionamento")
		_finish(cid)
		return
	_check(lift.floor_id == OfficeLift.Stop.ESTACIONAMENTO and game.rig.mode == CameraRig.Mode.TERCEIRA, "terceira acompanha até estacionamento")
	_check(lift._levels.size() == 2 and not (lift._levels[OfficeLift.Stop.PRIMEIRO] as Node3D).visible, "só o piso atual desenha")
	var parking := Vector3(9.0,0.0,9.0)
	lift.navigate_to(parking)
	for i in 180: game._process(0.05)
	_check((lift.active_navigation().boss["pos"] as Vector3).distance_to(parking) < 0.08, "estacionamento tem rota real")
	game.hud.set_speed(4)
	before = office.abs_min
	_check(lift.request_access() and _arrive_near(), "retorna ao elevador pela garagem")
	if not _ride(OfficeLift.Stop.ESCRITORIO):
		_check(false, "estacionamento para escritório")
		_finish(cid)
		return
	_check(not lift.is_offsite() and original_builder.visible and lift.active_navigation() == office, "retorno reata simulação original")
	_check(boss == game.boss_w and office.staff.size() == original_staff and office.abs_min > before, "mesmo avatar/equipe; relógio também roda quando não pausado")
	_check(not bool(office.boss.get("offsite", true)), "presença no escritório restaurada")
	_check(game.rig.set_mode(CameraRig.Mode.GERENCIAL) and game.rig.set_full_walls(true) and not CameraRig.cutaway_enabled, "paredes inteiras ainda alteráveis após viagem")
	_check(game.rig.set_full_walls(false) and CameraRig.cutaway_enabled, "recorte recuperado após viagem")
	_finish(cid)


func _finish(company: String) -> void:
	game.queue_free()
	await get_tree().process_frame
	print("ELEVATOR_REPORT ",JSON.stringify({"company":company,"checks":checks,"failed":failed,"display":DisplayServer.get_name()}))
	get_tree().quit(1 if failed else 0)
