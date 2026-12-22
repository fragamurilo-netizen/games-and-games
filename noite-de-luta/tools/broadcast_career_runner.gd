extends "res://tools/career_diary_runner.gd"
## Usa as cenas de produção; acelera só o relógio, sem fabricar frames ou lances.
const PHONES := [Vector2i(390, 844), Vector2i(844, 390)]
var _result_signature := ""


func _motion(fight: FightScreen, delta := 1.0 / 60.0) -> void:
	if fight._stage_audible() and not fight._recap_pause:
		fight._stage._process(delta)
	fight._process(delta)


func _silence(fight: FightScreen) -> void:
	fight.set_process(false)
	if is_instance_valid(fight._stage):
		fight._stage.set_process(false)


func _live_frame(stage: FightStage2D) -> String:
	var fr := stage._frame(0.0)
	return _pose_key(fr)


func _pose_key(fr: Dictionary) -> String:
	# Poses, coordenadas, direção, contato dos pés e dano; relógio do
	# render e partículas são diferentes entre tomadas por definição.
	return str([fr.p, fr.x, fr.d, fr.ft, fr.damage])


func _caption_is_inside(button: Button, _screen: Vector2i) -> bool:
	if button == null:
		return false
	var r := button.get_global_rect()
	var visible := button.get_viewport_rect()
	if not visible.grow(1.0).encloses(r):
		print("Controle ",button.text," ",r," área útil ",visible," tela ",_screen)
	return visible.grow(1.0).encloses(r)


func _recap(fight: FightScreen, phone: Vector2i) -> void:
	var stage := fight._stage
	for i in 100:
		if not stage.replay.has("pend") and stage._wipe <= 0.0:
			break
		_motion(fight)
	var snap: Dictionary = stage.replay.get("snap", {})
	if not _check(not snap.is_empty() and stage.replay.get("reel", false), "Gongo abre reprise de lances reais; guarda pose ao vivo"):
		return
	var frozen_live := _pose_key(snap)
	var tape := str(stage.replay.frames)
	var r := fight._e.round_no
	var clock_before: String = stage.bug.clock
	await _frames(10)
	_check(_caption_is_inside(_action("Pausar"), phone) and _caption_is_inside(_action("Pular reprise"), phone),
		"Reprise tem controles no visor " + str(phone))
	var pause_control := _action("Pausar")
	pause_control.grab_focus()
	if not await _tap_prefix("Pausar"):
		return
	_check(pause_control == _action("Continuar") and pause_control.has_focus(), "Pausar mantém o mesmo controle em foco")
	var held := [stage.replay_take(), stage.replay.t, _live_frame(stage), fight._clock_lbl.text, fight._round_lbl.text]
	for i in 16:
		_motion(fight)
	_check(fight._recap_pause and not stage.is_processing() and held == [stage.replay_take(), stage.replay.t, _live_frame(stage), fight._clock_lbl.text, fight._round_lbl.text],
		"Pausa congela tomada, pose, placar e relógio")
	if not await _tap_prefix("Continuar"):
		return
	stage.set_process(false)
	var resumed := float(stage.replay.t)
	var seen := {}
	for i in 15:
		_motion(fight)
		if fight._state != "recap":
			break
		seen[stage.replay_take()] = true
	_check(not fight._recap_pause and fight._state == "recap" and resumed != float(stage.replay.t), "Continuar retoma a imagem")
	_check(tape == str(stage.replay.frames), "Controle e câmera não alteram os quadros gravados")
	_check(String(stage.bug.clock) == clock_before and int(stage.bug.r) == r, "O placar oficial não foi substituído pelo relógio da reprise")
	# Testa a ação enquanto a imagem está parada: a pose ao vivo tem
	# de voltar mesmo que a animação de reprise não rode mais.
	if not await _tap_prefix("Pausar"):
		return
	var skip := _action("Pular reprise")
	if not _check(skip != null and skip.size.y >= 44.0, "Pular é tocável durante a pausa"):
		return
	skip.pressed.emit()
	stage.set_process(false)
	_check(fight._state == "corner" and not stage.in_replay() and not fight._recap_pause, "Pular em pausa libera o intervalo")
	_check(_live_frame(stage) == frozen_live, "Pular restaura direção, posição, apoio e dano do fim do round")
	_check(fight._clock_lbl.text == "0:00" and fight._round_lbl.text.begins_with("R%d" % r), "O placar mostra o fim do round correto")


func _go(phone: Vector2i, mode: String, slot: int) -> void:
	get_tree().root.size = phone
	AppSettings.fight_view = mode
	AppSettings.fight_speed = 1
	AppSettings.reduce_motion = false
	var data = JSON.parse_string(FileAccess.get_file_as_string(base_save))
	if not _check(data is Dictionary and data.bouts.size() == 204, "Fixture original 3.31 antes de criar card de teste"):
		return
	var w := GameWorld.from_dict(data)
	Tutorial.skip(w)
	var event := _arena(w,"Arena QA CagePulse",w.week)
	var a := _sport(w,73.0)
	var z := _sport(w,72.0)
	a.team_id = w.user_team_id
	a.contract = {"cut":0.2,"fights":6}
	var b := Matchmaker.make_bout(w,event,a,z,false,true)
	GameManager.use_slot(slot)
	GameManager.start_career(w)
	if not await _agenda(w,event) or not await _tap("Preparar a luta") or not await _tap("Entrar no octógono"):
		return
	var fight := UIManager.current() as FightScreen
	if not _check(fight != null and fight._b.id == b.id and fight._stage_audible() == (mode == "2d"), "Controle de modo abre o mesmo card " + mode):
		return
	_silence(fight)
	var first_round := fight._e.round_no
	var held_clock := fight._clock
	if mode == "2d":
		var intro_held := false
		for i in 300:
			var before := fight._clock
			_motion(fight)
			if fight._stage.holding() and before == fight._clock:
				intro_held = true
				break
		_check(intro_held and first_round == 1, "Entrada segura o relógio de R1 enquanto os atletas chegam")
	var has_recap := false
	var has_live := false
	var has_corner := false
	for step in 35000:
		if fight._state == "round":
			_motion(fight)
			has_live = has_live or (fight._clock > held_clock and fight._e.t > 1.0)
		elif fight._state == "recap":
			await _recap(fight,phone)
			_silence(fight)
			has_recap = true
		elif fight._state == "corner":
			has_corner = true
			_check(_said("Intervalo") or _said("Números"), "Números do round liberados no intervalo")
			if not await _tap_prefix("Começar o "):
				return
			_silence(fight)
		elif fight._state == "done":
			break
		if step % 500 == 0:
			await get_tree().process_frame
	_check(has_live and has_corner and (mode != "2d" or has_recap), "Entrada, luta, gongo, reprise e intervalo aconteceram na ordem")
	if not _check(fight._state == "done" and b.status == "feita" and b.result.has("career_impact") and not b.reel.is_empty(),
			"Resultado e fita durável vieram uma vez da luta real"):
		return
	var signature := JSON.stringify([b.result,b.reel,b.log,w.rng.state,w.fighter(b.a).record,w.fighter(b.b).record])
	if _result_signature == "":
		_result_signature = signature
	else:
		_check(signature == _result_signature, "2D, Texto, retrato e paisagem produziram resultado/fita/RNG idênticos")
	print("TV 2D · ", phone, " · ", mode, " · ", b.result.method, " · R", b.result.round, " · assinatura ", signature.sha256_text())
	var id := b.id
	var event_id := event.id
	# A ficha dos juízes pode ter sua própria tela de revelação.
	if _action("Voltar ao card") == null and _action("Revelar tudo") != null:
		await _tap_prefix("Revelar tudo")
	if not await _tap_prefix("Voltar ao card"):
		return
	_check(int(UIManager.current().params.id) == event_id,"Volta ao card que abriu a mesma luta")
	var saved := await _save(w,slot)
	if saved != null:
		var again := saved.bout(id)
		var once := int(saved.event(event_id).bouts.count(id)) == 1
		# O save original compacta as estatísticas para décimos/inteiros.
		var same_result := _canonical(again.to_dict().res) == _canonical(b.to_dict().res)
		var same_tape := _canonical(again.reel) == _canonical(b.reel)
		_check(once and same_result and same_tape, "Save reaberto tem uma única luta, placar e fita (única %s, resultado %s, fita %s)" % [once,same_result,same_tape])
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()


func _canonical(data: Variant) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(data)))


func _identity() -> void:
	var w := GameWorld.new()
	w.rng.seed = 60277
	var appearances := {}
	for i in 6:
		var f := FighterGenerator.make(w,["M120","F66","M61","F52","M84","F57"][i],70.0)
		var sig := ""
		var stage := FightStage2D.new()
		stage.setup(w,f,FighterGenerator.make(w,f.division,70.0))
		stage.custom_minimum_size = Vector2.ZERO
		get_tree().root.add_child(stage)
		stage.set_process(false)
		var rig: Rig2D = stage.rigs[0]
		rig.face["eye"] = [Color("#3C2714"),Color("#9B6041"),Color("#345D82"),Color("#398562"),Color("#B7994C"),Color("#75899F")][i]
		rig.face["eye_b"] = Color("#375E73") if i % 2 == 0 else Color("#693D21")
		rig.face["hetero"] = 1 if i < 4 else 0
		var side := -1.0 if i % 2 == 0 else 1.0
		rig.face["hetero_side"] = side
		rig.eye_col = PortraitView._iris_natural(rig.face.eye)
		rig._prep_eye()
		var expected := PortraitView._iris_natural(rig.face.eye_b if i < 4 else rig.face.eye)
		var initial := PortraitView._iris_natural(rig.face.eye)
		var boot := stage._frame(0.0)
		rig.dir = side
		_check(rig.visible_iris() == expected,"Perfil da ficha mostra a íris do seu lado " + str(i))
		var live := stage._frame(0.0)
		stage._apply_frame(live,{},0.0,true)
		_check(rig.visible_iris() == initial,"O contracampo aponta o olho oposto sem trocar a identidade " + str(i))
		stage._apply_frame(live)
		_check(rig.visible_iris() == expected and rig.face.eye != Color.TRANSPARENT,"Volta da reprise conserva identidade " + str(i))
		sig = str([rig.skin,rig.face.get("hair_seed"),rig._skull_scale,initial])
		appearances[sig]=true
		stage._apply_frame(boot)
		stage.free()
	_check(appearances.size() == 6,"Seis combinações distintas de pele/cabelo/forma/cor no rig 2D")
	_check(AppSettings.FIGHT_VIEWS == ["2d","texto","octagon3d"] and "3d" not in AppSettings.FIGHT_VIEWS,"O seletor mantém a vista 3D legada fora da lista")


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="):
			base_save = arg.substr(10)
	if base_save == "" or GameManager.any_save():
		push_error("Use um perfil descartável para a sonda de TV.")
		get_tree().quit(1)
		return
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	AppSettings.real_ufc = false
	RealWorld.pending = false
	await _go(PHONES[0],"2d",1)
	await _go(PHONES[1],"2d",2)
	await _go(PHONES[0],"texto",3)
	_identity()
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	main.queue_free()
	await _frames()
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Transmissão 2D · %d verificações · %d falhas" % [checks,fails])
	get_tree().quit(1 if fails > 0 else 0)
