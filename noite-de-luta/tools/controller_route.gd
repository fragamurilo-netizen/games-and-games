extends SceneTree
## Fluxo reproduzível com eventos de controle em Viewport. Use um perfil temporário.
## godot -s res://tools/controller_route.gd -- --pc --out=PASTA
const Pad := preload("res://scripts/ui/components/fight_pad.gd")
const Duel := preload("res://scripts/systems/distance_duel.gd")
var out := ""
var ui:Node
var errors := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _frames(count:=4) -> void:
	for n in count:
		await process_frame


func _test(ok:bool, msg:String) -> void:
	checks += 1
	if ok:
		print("OK ", msg)
	else:
		errors += 1
		push_error(msg)


func _shot(label:String) -> void:
	if not out.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_test(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,label)


func _button(code:JoyButton, down:bool) -> void:
	var joy := InputEventJoypadButton.new()
	joy.device = 7
	joy.button_index = code
	joy.pressed = down
	root.push_input(joy,true)


func _press(code:JoyButton) -> void:
	_button(code,true)
	_button(code,false)


func _axis(value:float) -> void:
	var joy := InputEventJoypadMotion.new()
	joy.device = 7
	joy.axis = JOY_AXIS_LEFT_X
	joy.axis_value = value
	root.push_input(joy,true)


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	OS.low_processor_usage_mode = false
	AppSettings.load_settings()
	AppSettings.intro = false
	AppSettings.reduce_motion = true
	AppSettings.fight_view = "2d"
	AppSettings.fight_quality = 0 if DisplayServer.get_name() == "headless" else 1
	AppSettings.music = false
	AppSettings.sound = false
	AppSettings.fight_theater = false
	AppSettings.fight_panels = true
	ui = root.get_node("UIManager")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(6)
	await ui.screens_ready()
	if "--reprise" in OS.get_cmdline_user_args():
		await _replay()
		return
	var desktop:bool = ui.main.desktop != null
	var menu:Variant = ui.current()
	_test(menu.screen_name == "menu","Tela inicial")
	if desktop and UILayout.viewport.x >= 1120 and UILayout.viewport.x >= UILayout.viewport.y*1.21:
		_axis(.14)
		_test(menu._selected == 0,"Zona morta")
		_axis(.81)
		_axis(.76)
		_axis(0.)
		await _frames()
		_test(menu._selected == 1,"Um toque de analógico muda exatamente um modo")
		await _shot("01-Carreira")
		_press(JOY_BUTTON_DPAD_LEFT)
		await _frames()
		_test(menu._selected == 0,"Direcional volta à luta rápida")
	else:
		_press(JOY_BUTTON_DPAD_DOWN)
		await _frames()
		_test(root.gui_get_focus_owner() != null,"Direcional inicia foco sem mouse")
	await _shot("02-Menu")
	_press(JOY_BUTTON_BACK)
	await _frames()
	_test(ui.has_modal(),"Guia do controle")
	await _shot("03-Guia")
	_press(JOY_BUTTON_B)
	await _frames()
	_test(not ui.has_modal(),"B fecha o guia")
	_press(JOY_BUTTON_START)
	await _frames()
	_test(ui.current().screen_name == "settings","Start abre opções")
	_press(JOY_BUTTON_B)
	await _frames()
	_test(ui.current().screen_name == "menu","B volta ao menu")
	_press(JOY_BUTTON_A)
	await _frames(7)
	_test(ui.current().screen_name == "quick_fight","A abre a exibição")
	if ui.current().screen_name == "quick_fight":
		var card:Variant = ui.current()
		for n in 3000:
			if card._loaded:
				break
			await process_frame
		_test(card._loaded,"Elencos da seleção")
		await _frames(6)
		var weight:String = card._division
		_press(JOY_BUTTON_RIGHT_SHOULDER)
		await _frames(3)
		_test(card._division != weight,"RB troca o peso")
		_press(JOY_BUTTON_LEFT_SHOULDER)
		await _frames(3)
		_test(card._division == weight,"LB volta ao peso anterior")
		var w := Duel.create()
		var fight:Bout = w.bouts.values()[0]
		card._change_weight("M77")
		for i in 2:
			card._seat(i,Fighter.from_dict(w.fighter([fight.a,fight.b][i]).to_dict()))
			card._fill(i)
		card._pool.rng.seed = 412
		card.refresh()
		await _frames(6)
		await _shot("04-Duelo")
		if "--cartaz" in OS.get_cmdline_user_args():
			quit(0)
			return
		_press(JOY_BUTTON_X)
		await _frames(2)
		_test(ui.has_modal(),"X compara atletas")
		await _shot("05-Medidas")
		_press(JOY_BUTTON_B)
		await _frames()
		_test(not ui.has_modal() and ui.current() == card,"B fecha a comparação")
		card._wheels[0].grab_focus()
		_press(JOY_BUTTON_A)
		await _frames(2)
		_test(card._ready_side[0],"A confirma o lutador")
		_press(JOY_BUTTON_B)
		await _frames(2)
		_test(not card._ready_side[0] and ui.current() == card,"B desfaz o pronto sem sair")
		card._control = "0"
		card._view = "2d"
		_press(JOY_BUTTON_START)
		await _frames(5)
	if ui.current().screen_name == "fight":
		var live:Variant = ui.current()
		_test(live._pad != null,"Controle direto na exibição")
		if live._pad != null:
			_press(JOY_BUTTON_X)
			_test(live._pad.uses_gamepad(),"Controle assume a luta")
			_button(JOY_BUTTON_RIGHT_SHOULDER,true)
			_test(live._pad._held("r1"),"Guarda mantida")
			_button(JOY_BUTTON_RIGHT_SHOULDER,false)
			await _shot("06-Luta2D")
			var e:FightEngine = live._e
			_press(JOY_BUTTON_BACK)
			_test(live._view3d != null and live._e == e,"Mudança para 3D preserva motor")
			await _frames(5)
			await _shot("07-Luta3D")
			_press(JOY_BUTTON_START)
			await _frames()
			_test(ui.has_modal() and live._desk_paused,"Pausa direta")
			_press(JOY_BUTTON_A)
			await _frames()
			_test(not ui.has_modal() and not live._desk_paused,"Retoma com A")
			if not ui.has_modal():
				live._set_control(-1)
				_press(JOY_BUTTON_START)
				_test(live._desk_paused,"Start pausa transmissão")
				_press(JOY_BUTTON_BACK)
				_test(live._stage != null and live._view3d == null and live._desk_paused,"Muda de vista com pausa preservada")
				_press(JOY_BUTTON_START)
				_test(not live._desk_paused,"Transmissão retomada")
	else:
		_test(false,"A exibição deveria ter começado")
	_test(Pad.feedback({"side":0,"hit":false},false,0) == Vector3.ZERO,"Erro no ar silencioso")
	var hit := {"side":1,"hit":true,"dmg":.64,"quality":.93}
	_test(Pad.feedback(hit,false,0).y > Pad.feedback(hit,false,1).y and Pad.feedback(hit,false,1).y > Pad.feedback(hit,true,1).y,"Contato limpo, aplicado e bloqueado")
	ui.goto("menu")
	await _frames(4)
	print("Rota do controle · ",checks," verificações · ",errors," falhas")
	quit(1 if errors else 0)


func _replay() -> void:
	var w := Duel.create()
	var b: Bout = w.bouts.values()[0]
	var e := Duel.Night.engine(w,b)
	Duel.prepare(e)
	Duel.Night.settle(w,b,e,e.run_all())
	var key := w.rng.state
	ui.push("replay", {"bout":b.id,"tv_world":w,"exhibition":true,"view":"octagon3d"})
	await _frames(7)
	var tv:Variant = ui.current()
	var view:FightView3D = tv._display
	_test(view != null and view._figs.size() == 2,"Reprise da luta em 3D")
	_press(JOY_BUTTON_START)
	await _frames(2)
	_test(tv._pause,"Pausa da reprise")
	var mark:Variant = tv._stage._act.duplicate(true)
	var count:int = tv._pending.size()
	var updated := 0
	for i in 4:
		var before := view._cam.transform
		_press(JOY_BUTTON_BACK)
		await _frames(2)
		if view._cam.transform != before:
			updated += 1
		_test(tv._angle == (i+1)%4 and tv._stage._act == mark and tv._pending.size() == count,"Ângulo preserva lance e relógio")
		await _shot("08-" + str(i) + "-" + view._shot)
	_test(updated == 4,"Quatro enquadramentos diferentes")
	_test(key == w.rng.state,"Gerador aleatório preservado na reprise")
	_press(JOY_BUTTON_Y)
	_test(tv._speed == 1,"Y muda velocidade")
	_press(JOY_BUTTON_X)
	await _frames(3)
	_test(tv._cinema,"X amplia a reprise")
	await _shot("09-Reprise")
	_press(JOY_BUTTON_X)
	await _frames(3)
	tv._review()
	await _frames(2)
	_test(ui.has_modal(),"Leitura do replay")
	if ui.has_modal():
		var menu := ui.top_modal() as Control
		var reader:Variant = menu
		if not reader.has_method("_show_read"):
			for c in menu.find_children("*","VBoxContainer",true,false):
				if c.has_method("_show_read"):
					reader = c
					break
		if reader.has_method("_show_read"):
			for k in reader._ids.size():
				if reader._beats[reader._ids[k]].has("anticipate"):
					reader._slider.value = k
					await _frames(2)
					_test(reader._text.text.contains("Compromisso"),"Leitura da defesa")
					break
		await _shot("10-Leitura")
		ui.close_modal()
	ui.goto("menu")
	await _frames(4)
	print("Reprise · ",checks," verificações · ",errors," falhas")
	quit(1 if errors else 0)
