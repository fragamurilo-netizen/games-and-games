extends "res://tools/broadcast_profiles_runner.gd"
## Ensaio de montagem do pacote TV + levantada 2D + octógono 3D, sem carregar saves do usuário.

func _mount_smoke(p: String) -> void:
	AppSettings.fight_view = "2d"
	AppSettings.fight_speed = 1
	AppSettings.reduce_motion = true
	AppSettings.real_ufc = p != "neutral"
	var w := _fixture("empresario")
	if w == null:
		return
	Tutorial.skip(w)
	var event := _arena(w,"UFC 345",w.week)
	event.ppv = true
	if p != "ufc":
		event.tier = 0
		event.name = {"pfl":"PFL 5","one":"ONE 177","rizin":"RIZIN 50","neutral":"Copa da Serra"}[p]
		event.kind = {"pfl":"vfl","one":"zen","rizin":"","neutral":""}[p]
	var a := _sport(w,75)
	var b := _sport(w,74)
	a.team_id = w.user_team_id
	var bout := Matchmaker.make_bout(w,event,a,b,false,false)
	GameManager.use_slot(1)
	GameManager.start_career(w)
	RealWorld.activate(true)
	UIManager.goto("hub")
	await _frames(2)
	UIManager.push("fight",{"bout":bout.id,"spectator":false})
	var f := UIManager.current() as FightScreen
	if not _check(f != null,p+" abriu a tela oficial"):
		return
	f.set_process(false)
	f._stage.set_process(false)
	_check(f._stage.broadcast_profile()==p,p+" pacote correto")
	f._stage.skip()
	for i in 28:
		f._stage._process(1.0/20.0)
		f._process(1.0/20.0)
	var model := [f._e.get_instance_id(),f._e.t,f._clock,f._bi,f._cue_i,f._clock_lbl.text,w.rng.state]
	_check(f._clock>0.0 and f._stage.broadcast_frame().clock == f._clock_lbl.text,p+" placar sobre a transmissão no relógio único")
	for mode in ["2d","texto","octagon3d","2d","octagon3d"]:
		AppSettings.fight_view = mode
		f._mount_view()
		# Em pé o placar da transmissão vai sobre a imagem em toda organização (4.23).
		_check(f._board_matchup.visible == (mode == "texto" or p=="neutral" and not f._open_stage()),p+" · cabeçalho "+mode)
		_check(f._stage_holder.visible==(mode!="texto"),p+" · palco "+mode)
		_check((f._stage!=null)==(mode!="texto") and (f._view3d!=null)==(mode=="octagon3d"),p+" · render exclusivo "+mode)
		if f._stage:
			f._stage.set_process(false)
			_check(f._stage.broadcast_profile()==p and f._stage.broadcast_frame().clock==f._clock_lbl.text,p+" · Transmissão recupera relógio e pacote")
		if f._view3d:
			f._view3d.set_process(false)
			_check(f._view3d.brain == f._stage and f._stage.spatial_view and f._stage.broadcast_frame().clock == f._clock_lbl.text,p+" · 3D retoma no segundo correto")
		if f._board_matchup.visible:
			_check(f._clock_lbl.visible and f._clock_lbl.horizontal_alignment==HORIZONTAL_ALIGNMENT_CENTER,p+" · relógio central em "+mode)
		_check(model==[f._e.get_instance_id(),f._e.t,f._clock,f._bi,f._cue_i,f._clock_lbl.text,w.rng.state],p+" · trocar visual não muda a luta")
	print("MOUNT ",p," "+f._clock_lbl.text," ",f._bi," lances")
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames(2)

func _ready() -> void:
	if GameManager.any_save():
		push_error("Use um XDG_DATA_HOME vazio para o smoke da composição.")
		get_tree().quit(1)
		return
	Portraits.process_mode=Node.PROCESS_MODE_DISABLED
	var main: Node=load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(3)
	await UIManager.screens_ready()
	for p in ["ufc","pfl","one","rizin","neutral"]:
		await _mount_smoke(p)
	main.queue_free()
	await _frames(3)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main=null
	print("OCTAGON COMPOSITION SMOKE ",checks," verificações / ",fails," falhas")
	get_tree().quit(1 if fails else 0)

