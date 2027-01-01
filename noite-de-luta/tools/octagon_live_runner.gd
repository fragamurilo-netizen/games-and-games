extends "res://tools/career_diary_runner.gd"
## Em perfil descartável: mesma ficha, relógio e motor; seis lutas, dois papéis.
var reference := ""
var render_only := false
var captured := false

func _freeze(f: FightScreen) -> void:
	f.set_process(false)
	if f._view3d:
		f._view3d.set_process(false)
	if f._stage:
		f._stage.set_process(false)

## A linha "Vista" da pausa: Opções, aba Luta.
func _view_row() -> OptionRow:
	var menu := UIManager.top_modal().get_child(0) as PauseMenu
	if menu == null:
		return null
	if menu._path.size() == 1:
		for b: PosterButton in menu._buttons:
			if b.title == I18n.t("Opções"):
				b.pressed.emit()
				break
		await _frames(2)
		menu._turn_to("luta")
		await _frames(2)
	for row: Node in menu.find_children("*","OptionRow",true,false):
		if not row.is_queued_for_deletion() and (row as OptionRow).title == I18n.t("Vista"):
			return row
	return null

func _step(f: FightScreen, dt: float) -> void:
	# Deixa correr os momentos decisivos: a paridade compara a mesma luta em três vistas.
	if is_instance_valid(f._moment_card):
		f._moment_card.leave()
		_freeze(f)
	if f._stage:
		f._stage._process(dt)
	f._process(dt)
	if f._view3d:
		f._view3d._process(dt)

func _verify_lens(f: FightScreen, label: String) -> void:
	var v := f._view3d
	_check(v._cam.current and v._vp.world_3d != get_viewport().world_3d,label+" mundo separado e câmera ativa")
	_check(v.brain == f._stage and v._figs.size() == 2 and v.brain._fgt[0].id == f._b.a and v.brain._fgt[1].id == f._b.b,label+" IDs corretos")
	_check(v._figs[0].rig != v._figs[1].rig and v._figs[0].body.skel != v._figs[1].body.skel,label+" identidades distintas")
	for fig: Dictionary in v._figs:
		var pos := FightView3D._v(fig.joints.hip, fig.depth)
		var on := v._cam.unproject_position(pos)
		_check(not v._cam.is_position_behind(pos) and Rect2(Vector2.ZERO,Vector2(v._vp.size)).has_point(on),label+" atleta enquadrado")
	_check(f._bi > 0 and v._cam_look.distance_to(v._bbox().get_center()) < 2.0,label+" câmera acompanha dupla")

func _pass(fixture: String, org: bool, mode: String) -> void:
	var w: GameWorld
	if fixture.is_empty():
		w = _fixture("presidente" if org else "empresario")
		if w == null:
			return
	else:
		var data = JSON.parse_string(FileAccess.get_file_as_string(fixture))
		if not _check(data is Dictionary,"Carreira QA disponível"):
			return
		w = GameWorld.from_dict(data)
	var ev := _arena(w,"UFC 336" if render_only else "Arena de teste",w.week)
	if render_only:
		AppSettings.real_ufc = true
		ev.ppv = true
	var a := _sport(w,77,"F61" if org else "M70")
	var z := _sport(w,74,"F61" if org else "M70")
	if not org:
		a.team_id = w.user_team_id
		a.contract = {"cut":0.2,"fights":5}
	var b := Matchmaker.make_bout(w,ev,a,z,false,true)
	Tutorial.skip(w)
	GameManager.use_slot(3)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames(2)
	AppSettings.no_rigs = false
	AppSettings.fight_view = mode
	AppSettings.fight_speed = 1
	AppSettings.reduce_motion = true
	UIManager.push("fight",{"bout":b.id,"spectator":org})
	var f := UIManager.current() as FightScreen
	_freeze(f)
	await _frames(4)
	if not _check(f != null and f._b.id == b.id,"Tela oficial de luta ativa"):
		return
	_check((f._stage!=null)==(mode!="texto") and (f._view3d!=null)==(mode=="octagon3d"),"Apenas a visão pedida foi montada")
	if f._stage:
		f._stage.skip()
	var switched := false
	var checked_cam := false
	for j in 22000:
		if f._state=="round":
			_step(f,1.0/48.0)
			if mode=="octagon3d" and f._clock > 14 and f._bi > 1 and not checked_cam:
				_verify_lens(f,"Ativo")
				checked_cam = true
			if mode=="octagon3d" and f._clock > 22 and checked_cam and not switched:
				if f._desk != null:
					f._desk_action("pause")
					var t0 := f._clock
					f._process(0.5)
					_check(t0 == f._clock and not f._stage.is_processing() and not f._view3d.is_processing(), "Pausa congela a luta e a câmera")
					f._desk_action("tv")
					_check(not f._side_col.visible and not f._board_holder.visible, "Modo TV oculta painéis")
					f._desk_action("tv")
					f._desk_action("pause")
					_check(f._stage.is_processing() and f._view3d.is_processing() and f._side_col.visible, "Retoma a transmissão")
					_freeze(f)
				var before := [f._e.get_instance_id(),f._e.t,f._e.round_no,f._bi,f._cue_i,f._clock,f._clock_lbl.text,f._e.beats.size(),w.rng.state]
				# No celular a vista mora nas opções da pausa; no computador, na barra de cima.
				var sheet := _action("3D") == null
				if sheet:
					f._pause_menu()
					await _frames(3)
				for name_tag: String in ["TEXTO","2D","3D"]:
					if sheet:
						var row := await _view_row()
						if not _check(row!=null,"Seletor real visível: "+name_tag):
							return
						for step in row.values.size():
							if row.value_name().to_upper() != name_tag:
								row.nudge(1)
						_check(row.value_name().to_upper() == name_tag,"Vista escolhida na pausa: "+name_tag)
						_freeze(f)
						continue
					var btn := _action(name_tag)
					if not _check(btn!=null,"Seletor real visível: "+name_tag):
						return
					btn.button_pressed = true
					btn.pressed.emit()
					_freeze(f)
				if sheet:
					UIManager.close_modal()
					await _frames(3)
					_freeze(f)
				var after := [f._e.get_instance_id(),f._e.t,f._e.round_no,f._bi,f._cue_i,f._clock,f._clock_lbl.text,f._e.beats.size(),w.rng.state]
				_check(before==after and f._stage!=null and f._view3d!=null and f._stage==f._view3d.brain,"Troca sem avançar tempo, RNG, índice ou criar outro motor")
				AppSettings.fight_view = "texto"
				AppSettings._read()
				_check(AppSettings.fight_view == "octagon3d","Preferência restaurada do disco")
				switched = true
			if render_only and switched and not captured and (f._clock>40 or f._state=="done"):
				for x in 12:
					f._view3d._process(1.0/60.0)
				await _frames(3)
				await RenderingServer.frame_post_draw
				var view: Image = f._view3d._vp.get_texture().get_image()
				var viewport: Image = get_viewport().get_texture().get_image()
				_check(view.save_png(out_dir+"/octagon-scene.png")==OK and viewport.save_png(out_dir+"/octagon-full.png")==OK,"Captura real")
				if f._desk != null:
					_check(f._desk.size.x <= f._body.size.x and f._side_col.get_global_rect().end.x <= f._body.get_global_rect().end.x + 1, "Controles de PC dentro da tela")
					f._desk_action("tv")
					_freeze(f)
					await _frames(3)
					await RenderingServer.frame_post_draw
					_check(get_viewport().get_texture().get_image().save_png(out_dir+"/octagon-tv.png")==OK,"Modo TV em tela cheia")
				print("CAPTURE 3D ",view.get_size()," / ",viewport.get_size()," position=",f._stage.st.get("pos")," conteudo=",f._stage.st.get("type"))
				# Baseline de frames na nuvem; não equivale ao Android.
				var us := PackedInt64Array()
				for frame in 34:
					var before_us := Time.get_ticks_usec()
					_step(f,1.0/60.0)
					await RenderingServer.frame_post_draw
					if frame >= 4:
						us.append(Time.get_ticks_usec()-before_us)
				us.sort()
				print("CPU_RENDER 30 frames median_ms=",float(us[15])/1000.0," p95_ms=",float(us[28])/1000.0)
				captured = true
				break
		elif f._state=="recap":
			f._leave_recap()
		elif f._state=="corner":
			f._start_round()
			_freeze(f)
		elif f._state=="done":
			break
		if j % 700 == 0:
			await _frames(1)
	if not render_only:
		_check(f._state=="done" and b.status=="feita" and not b.reel.is_empty(),"Resultado real gravado uma vez")
		var sig := JSON.stringify([b.result,b.log,b.reel,w.rng.state,a.record,z.record]).sha256_text()
		if reference == "":
			reference = sig
		_check(reference==sig,"Paridade do resultado, fita, RNG, cartel e narração")
		if mode=="octagon3d":
			_check(checked_cam and switched,"Câmera e troca no meio da luta exercitadas")
		print("PARITY ",w.role," ",mode," ",sig," dim=",f._clock_lbl.text," result=",b.result.get("method")," beats=",f._bi)
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames(3)

func _ready() -> void:
	var m := ""
	var o := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--manager="):
			m = arg.substr(10)
		if arg.begins_with("--org="):
			o = arg.substr(6)
		if arg=="--capture":
			render_only = true
	if not _check(not GameManager.any_save(),"Perfil de QA precisa estar vazio"):
		get_tree().quit(1)
		return
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(3)
	await UIManager.screens_ready()
	RealWorld.pending = false
	if render_only:
		await _pass(m,false,"octagon3d")
	else:
		for org in [false,true]:
			reference = ""
			for mode in ["texto","2d","octagon3d"]:
				await _pass(o if org else m,org,mode)
	main.queue_free()
	await _frames(2)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("OCTAGON QA ",checks," / falhas ",fails)
	get_tree().quit(1 if fails else 0)

