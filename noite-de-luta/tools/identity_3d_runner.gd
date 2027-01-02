extends "res://tools/boxing_runner.gd"
## godot --headless --script res://tools/design_shots.gd -- --runner=identity_3d_runner
const Pad = preload("res://scripts/ui/components/sculpt_pad.gd")
const League = preload("res://scripts/systems/boxing_world.gd")


func _pad(editor,face: bool):
	var pad = Pad.open(editor.world(),editor._actor,face,editor._apply_sculpt)
	for i in 4:
		await get_tree().process_frame
	return pad


func _drag(pad, i: int, span: Vector2) -> void:
	var at: Vector2 = pad._button_center(i)
	var button := InputEventMouseButton.new()
	button.position = at
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	pad._gui_input(button)
	var motion := InputEventMouseMotion.new()
	motion.position = at+span
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	pad._gui_input(motion)
	button.pressed = false
	pad._gui_input(button)


## Conjuntos, luvas e a pesagem moram na tela de roupa, aberta pelo criador.
func _wardrobe(creator):
	creator._away("calcao")
	for i in 4:
		await get_tree().process_frame
	var ed = UIManager.current()
	ed._set_view("3d")
	return ed


func _dressed(ed,creator) -> void:
	ed._done()
	for i in 4:
		await get_tree().process_frame
	_check(UIManager.current() == creator,"A roupa volta ao criador")


func _exercise() -> bool:
	UIManager.goto("boxing",{"path":path,"seed":78})
	var home = UIManager.current()
	var l: League = home.league
	var id: int = l.ladder[2][10]
	var f := l.w.fighter(id)
	var original := f.to_dict().duplicate(true)
	var state := l.w.rng.state
	_check(l.w.age_of(f)>=18,"Atleta adulto")
	home._tailor(f)
	var ed = UIManager.current()
	_check(ed._f != f and ed._actor != f and ed.world() == l.w,"Edição por cópia no mundo certo")
	await _shot("01-corpo",ed)
	var pad = await _pad(ed,false)
	_check(pad != null and pad.preview._model.has_meta("body_pins"),"Modelo de corpo")
	_drag(pad,0,Vector2(89,46))
	_check(pad._edits.has("an_shoulders") and pad._edits.has("an_delts"),"Duas medidas no mesmo gesto")
	await _shot("02-modelar",ed)
	pad._compare(true)
	pad._compare(false)
	var proposed: Dictionary = pad._edits.duplicate()
	pad._reset_area()
	_check(pad._edits.is_empty(),"Restaurar a área")
	_drag(pad,0,Vector2(89,46))
	var unsculpted: Dictionary = ed._actor.look.duplicate(true)
	pad._commit()
	_check(ed._actor.look.an_shoulders == proposed.an_shoulders and ed._past.size()==1,"Um passo no histórico")
	ed._undo()
	_check(ed._actor.look == unsculpted and ed._past.is_empty(),"Desfazer as duas medidas")
	ed._apply_sculpt({"an_waist":-0.64,"an_shoulders":0.65,"an_delts":0.59,"an_pecs":0.83,"an_biceps":0.57,"an_calves":0.65,"an_quads":0.55},false,0.0)
	ed._open_part(["corpo","Porte"])
	ed._change("altura",181.0)
	ed._change("envergadura",187.0)
	_check(ed._actor.height_cm == 181 and ed._actor.reach_cm == 187 and ed._actor.look.an_waist == -0.64,"Ficha e modelagem no mesmo corpo")
	ed._open_tab("rosto")
	ed._turn_to(ed._part_key(["rosto","Formato"]))
	pad = await _pad(ed,true)
	_check(pad.preview.close_up and pad.preview._model.get_meta("face_pins").size()==6,"Modelo de rosto")
	_drag(pad,1,Vector2(-24,-63))
	_drag(pad,3,Vector2(72,-22))
	_drag(pad,5,Vector2(42,36))
	await _shot("03-rosto",ed)
	_check(pad._edits.has("an_nose") and pad._edits.has("an_jaw"),"Forma do nariz e do maxilar")
	pad._commit()
	_check(f.to_dict()==original,"Nada muda fora da amostra antes de aplicar")
	var creator = ed
	ed = await _wardrobe(creator)
	ed._kit_section = "gear"
	for key: String in ["sh_panel","sh_edge","sh_patch","sh_boot","sh_glove","sh_c","sh_t","sh_print","sh_fabric"]:
		ed._put(key,{"sh_panel":2,"sh_edge":3,"sh_patch":1,"sh_boot":0,"sh_glove":6,"sh_c":2,"sh_t":1,"sh_print":0,"sh_fabric":1}[key],false)
	ed._save_kit()
	var favorite: Dictionary = ed._f.look.sh_saved["1"].duplicate(true)
	ed._put("sh_boot",1,false)
	ed._apply_kit(favorite)
	_check(ed._f.look.sh_boot == 0 and ed._f.look.sh_edge == 3,"Meus kits inclui equipamento")
	ed._model.orbit(0.21,false)
	await _shot("04-kit",ed)
	ed._set_view("corpo")
	if not headless:
		# A pesagem monta o retrato em segundo plano. Esperar a camada
		# final para que a captura também teste o rosto em 2D.
		for frame in 300:
			if ed._body._head != null and ed._body._warming == 0:
				break
			await get_tree().process_frame
		_check(ed._body._head != null and ed._body._head.face_seed == ed._body.face_seed,"Rosto na pesagem")
	await _shot("04-frente",ed,true)
	_check(ed._body.boxing and ed._body.kit_panel==2 and ed._body.boxing_boot == Wardrobe.SHORTS_COLORS[0],"Pesagem frontal")
	ed._set_view("guarda")
	await _shot("05-guarda",ed)
	await _dressed(ed,creator)
	creator._save()
	_check(l.w.rng.state == state and f.height_cm == 181 and f.reach_cm == 187,"Cadastro não sorteia eventos")
	_check(f.look.bx_div==2 and f.look.bx_style==original.look.bx_style and f.rating==original.rating,"Identidade competitiva")
	home._start(id)
	var old := l.w.fighter(id).to_dict().duplicate(true)
	home._tailor(f)
	ed = UIManager.current()
	_check(not ed._his_fields("corpo").any(func(d: Dictionary) -> bool: return d.k in BodyDesign.HIS),"Medidas fora da ficha depois da escolha")
	creator = ed
	ed = await _wardrobe(creator)
	ed._put("reach_cm",198,false)
	ed._put("sh_glove",5,false)
	_check(ed._f.reach_cm == 187,"Medidas preservadas depois da escolha")
	await _dressed(ed,creator)
	_check(creator._actor.look.sh_glove == 5 and creator._actor.reach_cm == 187,"A luva escolhida chega ao criador")
	UIManager.back()
	_check(old==f.to_dict(),"Sair sem aplicar")
	_check(l.restore(path,false),"Restaurar carreira")
	f = l.w.fighter(id)
	var rig := Rig2D.from_fighter(l.w,f,1.0,true)
	_check(rig.boxing and rig.kit_cut=="board" and rig.kit_fabric==1,"Regulamento e tecido")
	_check(rig.kit_label == KitLabel.text_of(f) and rig.kit_panel==2 and rig.kit_piping==3,"Etiqueta e costura")
	_check(rig.glove == Wardrobe.SHORTS_COLORS[6] and rig.boxing_boot == Wardrobe.SHORTS_COLORS[0],"Botas e luvas")
	var worn := rig.hand_size
	rig.equip_boxer(f,false)
	_check(is_equal_approx(rig.hand_size,worn),"Tamanho de luva não dobra")
	var book := l.book(l.options()[0],"manoplas")
	_check(book and l.pending.red.look.sh_panel==2,"Roupa no contrato")
	home._tailor(f)
	_check(UIManager.current()==home,"Roupa da luta assinada bloqueada")
	var outcome := l.simulate()
	l.finish(outcome,[])
	home._tailor(f)
	creator = UIManager.current()
	ed = await _wardrobe(creator)
	ed._put("sh_panel",3,false)
	await _dressed(ed,creator)
	creator._save()
	_check(l.restore(path,false) and l.w.fighter(id).look.sh_panel==3 and l.journal[0].red.look.sh_panel==2,"A reprise conserva o uniforme daquela noite")
	var old_kit := favorite.duplicate()
	for key in Wardrobe.DETAILS:
		old_kit.erase(key)
	var migrated := RosterLook._controls({"sh_saved":{"1":old_kit}})
	_check(migrated.sh_saved["1"].sh_boot == -1,"Conjunto salvo antes da 4.0.6")
	return true


func _ready() -> void:
	UILayout.force_tablet = "--tablet" in OS.get_cmdline_user_args()
	if headless:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	await UIManager.screens_ready()
	var prev := GameManager.world
	_check(await _exercise(),"Percurso do editor")
	_check(prev == GameManager.world,"Mundo de MMA intacto")
	UIManager.goto("menu")
	for i in 8:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Identidade 3D • %d verificações, %d falhas" % [checks,failures])
	get_tree().quit(int(failures > 0))
