extends "res://tools/corner_board_runner.gd"
## --runner=strike_drill_runner --out=...
func _run() -> void:
	OS.low_processor_usage_mode = false
	AppSettings.reduce_motion = false
	AppSettings.fight_view = "2d"
	AppSettings.music = false
	AppSettings.sound = false
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	var career := GameManager.world
	UIManager.goto("tecnicas",{"show":1})
	await _frames(5)
	var tv: Variant = UIManager.current()
	tv._speed = 0
	tv._change_group("solo")
	await _press("Combinar")
	var editor: Variant = UIManager.top_modal().find_child("Sequencia",true,false)
	if editor == null:
		editor = UIManager.top_modal()
	editor._example("counter")
	await _frames(3)
	await _press("Focar2")
	await _press("Defesa3")
	await _press("Autor3")
	await _photo("01-sequencia")
	await _press("Treinar")
	_check(tv._beats.size()==4 and tv._focus_hit==2,"Quatro golpes, terceiro em foco")
	_check(tv._beats[0].side==0 and not tv._beats[0].hit and tv._beats[2].side==1 and tv._beats[2].hit,"Bloqueio e resposta")
	_check(tv._beats[2].get("intercept")=="block","Contra-ataque durante a defesa")
	_check(tv._beats[3].side==0 and not tv._beats[3].hit,"Mudanças na montagem")
	for spatial in [false,true]:
		if tv._spatial!=spatial:
			tv._switch_view()
		if not tv._armed:
			tv._freeze.pressed.emit()
		for i in 420:
			if tv._paused:
				break
			await _frames(1)
		print("Pausa ",tv._index," / ",tv._beats.size()," · ",tv._position," · 3D ",spatial)
		_check(tv._paused and tv._index==3 and is_equal_approx(tv._position,(2+tv._mark)/4.),"Pausa no terceiro contato")
		await _photo("03-resposta3D" if spatial else "02-resposta2D")
		for rig: Rig2D in tv._stage.rigs:
			_check(rig.body_dmg==0. and rig.leg_dmg==0.,"Treino sem desgaste")
		if not spatial:
			tv._switch_view()
			_check(tv._armed,"Rearmar na outra vista")
	tv._switch_actor()
	tv._switch_cover()
	_check(tv._beats[2].side==(1-tv._side) and not tv._beats[2].hit,"Inverter dupla e defesa")
	tv._step_by(1)
	_check(tv._focus_hit==3,"Próximo contato")
	tv._pick_group()
	tv._change_group("alto")
	tv._choose("chute_alto")
	_check(tv._beats.size()==1 and tv._focus_hit==0 and tv._beats[0].k=="chute_alto","Volta ao repertório")
	_check(GameManager.world==career,"Carreira preservada")
	UIManager.goto("menu")
	await _frames(4)
	print("Sequências · falhas ",fails)
	get_tree().quit(1 if fails else 0)
