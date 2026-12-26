extends Node
## Exercita o editor real e as malhas compartilhadas entre pele e roupa.
## godot --headless --path work-day -- --tool=character_editor_test

var checked := 0
var failed := 0
var model_count := 0

func _check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		push_error(label)

func _ready() -> void:
	var sample_cases: Array = []
	var stored := JSON.stringify(NpcStore.load_all())
	var dna_controls_checked := false
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		DB.use_company(cid)
		var layout := OfficeLayout.new()
		layout.build(DB.office)
		var cast := NpcStore.base_cast(DB.company, layout)
		for sx: String in ["m", "f"]:
			for person: Dictionary in cast:
				if person.get("sexo") == sx:
					await _editor_case(cid, person, not dna_controls_checked)
					dna_controls_checked = true
					sample_cases.append({"company": cid, "profile": sx})
					break
	await _list_case()
	_check(sample_cases.size() == 6, "dois perfis adultos em cada empresa")
	_check(JSON.stringify(NpcStore.load_all()) == stored, "nenhuma ficha salva durante teste de prévia")
	print("CHARACTER_EDITOR_REPORT ", JSON.stringify({"checks": checked, "failed": failed, "model_count": model_count, "companies": sample_cases}))
	get_tree().quit(0 if failed == 0 else 1)

func _ready_body(editor: NpcEditor) -> bool:
	var until := Time.get_ticks_msec() + 11000
	while Time.get_ticks_msec() < until:
		if editor._body != null and editor._job == null and editor._rebuild_t < 0.0:
			return true
		await get_tree().create_timer(0.012).timeout
	return false

func _editor_case(cid: String, person: Dictionary, feature_tests: bool) -> void:
	var editor := NpcEditor.new()
	add_child(editor)
	var original: Dictionary = person.duplicate(true)
	editor.open_person(cid, original.duplicate(true), false)
	_check(await _ready_body(editor), "prévia inicial " + cid)
	if editor._body == null:
		editor.queue_free()
		return
	_check(editor._tabs.get_tab_count() == 7, "sete abas mantidas")
	var probe: Dictionary = editor._appearance_probe()
	var original_proportions := HumanBuilder.proportions(editor._appearance_origin)
	var edited_proportions := HumanBuilder.proportions(probe)
	_check(HumanBuilder.all_joints(original_proportions) == HumanBuilder.all_joints(edited_proportions), "sem mutação ao abrir ficha antiga")
	_check(Anatomy.derive(editor._appearance_origin) == Anatomy.derive(probe), "mesmos genes antes/depois de abrir")
	var legacy_mass := Anatomy.kg(probe)
	_check(absf(legacy_mass - editor._mass_slider.value) <= 0.101, "massa do legacy exibida sem migração")
	var height_control := editor.find_child("Altura", true, false) as HSlider
	_check(height_control != null, "controle de altura nomeado")
	if height_control == null:
		editor.queue_free()
		return
	var face := Anatomy.derive(probe)["rosto"] as Dictionary
	height_control.value = clampf(height_control.value + 0.02, 1.45, 2.05)
	_check(absf(Anatomy.kg(editor._appearance_probe()) - legacy_mass) <= 0.101, "altura próxima preserva kg")
	_check(Anatomy.derive(editor._appearance_probe())["rosto"] == face, "altura não resorteia genes da face")
	for h: float in [1.45, 2.05]:
		height_control.value = h
		var lo := editor._mass_slider.min_value
		var hi := editor._mass_slider.max_value
		_check(hi > lo and lo > 35.0 and hi < 185.0, "limites do modelo coerentes")
		var old_fat := -1.0
		for kg: float in [lo, hi]:
			editor._mass_slider.value = kg
			var ap := editor._appearance_probe()
			var mass := Anatomy.kg(ap)
			_check(absf(mass - kg) <= 0.11, "peso extremo selecionável")
			_check(float(ap["peso"]) >= old_fat and float(ap["peso"]) <= 1.0, "peso é monotônico e save preserva escala")
			old_fat = float(ap["peso"])
			for prop: String in ["busto", "quadril", "gluteo", "m_abdomen", "m_peito"]:
				var slider := editor.find_child("corpo_" + prop, true, false) as HSlider
				_check(slider != null, "controle corporal existente")
				if slider != null:
					slider.value = -0.8 if kg < hi else 0.8
			_check(is_equal_approx(Anatomy.kg(editor._appearance_probe()), mass), "contornos não mudam kg")
			_check(Anatomy.derive(editor._appearance_probe())["rosto"] == face, "mudança de forma não resorteia face")
			_check(await _ready_body(editor), "prévia carrega após extremos")
			var built := HumanBuilder.build_arrays(editor._appearance_probe())
			_check_geometry(built)
	var draft := JSON.stringify(editor.data)
	editor._compare_button.button_pressed = true
	_check(await _ready_body(editor), "comparação pronta")
	_check(is_equal_approx(float((editor._body.get_meta("j") as Dictionary)["H"]), float(editor._appearance_origin.get("altura", 1.72))), "comparação usa estatura original")
	_check(JSON.stringify(editor.data) == draft, "comparação não altera ficha")
	editor._compare_button.button_pressed = false
	_check(await _ready_body(editor), "retorno ao rascunho")
	_check(is_equal_approx(float((editor._body.get_meta("j") as Dictionary)["H"]), 2.05), "rascunho retorna sem perder medidas")
	if feature_tests:
		editor._tabs.current_tab = 2
		_check(editor._face_cam, "aba de rosto aproxima câmera")
		var before := editor._cam.position.z
		editor._focus_feature("boca")
		_check(editor._cam.position.z < before, "enquadramento focal")
		var buttons := editor.find_children("*", "Button", true, false)
		for child in buttons:
			var btn := child as Button
			if btn.text == "Oval":
				btn.pressed.emit()
				break
		_check(editor._tabs.current_tab == 2 and is_equal_approx(float(editor.data["aparencia"]["rosto"]["mandibula"]), -0.36), "preset atua e mantém aba")
		var bookmarked := JSON.stringify(editor.data["aparencia"])
		var refreshed_buttons := editor.find_children("*", "Button", true, false)
		for child in refreshed_buttons:
			var b_btn := child as Button
			if b_btn.text == "Guardar rascunho visual":
				b_btn.pressed.emit()
				break
		editor.data["aparencia"]["rosto"]["nariz_larg"] = 0.99
		for child in refreshed_buttons:
			var b_btn := child as Button
			if b_btn.text == "Restaurar rascunho visual":
				b_btn.pressed.emit()
				break
		_check(JSON.stringify(editor.data["aparencia"]) == bookmarked, "round-trip do rascunho")
		_check(editor._tabs.current_tab == 2 and editor._tabs.get_tab_bar().has_focus(), "aba e teclado preservados")
		await _catalog_case(editor)
		# Um rascunho parcial perde para a alteração mais nova, não pode aparecer no lugar da ficha nova.
		editor._start_build()
		height_control = editor.find_child("Altura", true, false) as HSlider
		height_control.value = 1.58
		_check(await _ready_body(editor), "revisão mais nova conclui")
		_check(is_equal_approx(float((editor._body.get_meta("j") as Dictionary)["H"]), 1.58), "resultado de build obsoleto descartado")
	editor.queue_free()
	await get_tree().process_frame

func _check_geometry(built: Dictionary) -> void:
	model_count += 1
	var joints := HumanBuilder.all_joints(built["j"])
	_check(joints.size() == 60 and (joints[HumanBuilder.CABECA] as Vector3).is_finite(), "rig finito")
	var surfaces: Array = built["surfaces"]
	# corpo e roupa; no corpo MakeHuman ainda vêm os cartões (cabelo, sobrancelha, cílios), cada um
	# na sua superfície por causa da textura com transparência
	var extra_ok := true
	for k in range(2, surfaces.size()):
		extra_ok = extra_ok and (surfaces[k] as Dictionary).has("card")
	_check(surfaces.size() >= 2 and not (surfaces[0] as Dictionary).has("card") and extra_ok, "corpo e roupa usam superfícies esperadas")
	for surface: Dictionary in surfaces:
		var arrays: Array = surface["arrays"]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var bad := false
		for i in verts.size():
			var sum := weights[i * 4] + weights[i * 4 + 1] + weights[i * 4 + 2] + weights[i * 4 + 3]
			if not verts[i].is_finite() or absf(sum - 1.0) > 0.001:
				bad = true
				break
		_check(not bad, "vértices e pesos finitos nas duas superfícies")


func _choose(editor: NpcEditor, key: String, id: String) -> void:
	var box := editor.find_child(key, true, false) as OptionButton
	if box != null:
		for i in box.item_count:
			if box.get_item_metadata(i) == id:
				box.select(i)
				box.item_selected.emit(i)
				return
	_check(false, "Opção ausente no catálogo " + key + " / " + id)


func _catalog_case(editor: NpcEditor) -> void:
	var clean := editor.data.duplicate(true)
	_check(editor._tabs.current_tab == 2, "rosto antes de escolher o figurino")
	editor._tabs.current_tab = 3
	_check(not editor._face_cam, "roupas voltam ao corpo inteiro")
	for key: String in ["cabelo", "barba", "blusa", "estampa_blusa", "oculos", "estampa_calca"]:
		var choice := editor.find_child(key, true, false) as OptionButton
		_check(choice != null, "seletor de " + key)
		if choice == null:
			continue
		var catalog: Dictionary = DB.looks.editor["estampa_blusa" if key == "estampa_calca" else key]
		var displayed := {}
		for i in choice.item_count:
			displayed[choice.get_item_metadata(i)] = choice.get_item_text(i)
		for id: String in catalog:
			_check(displayed.get(id) == catalog[id], "nome e ID de " + key + " / " + id)
	_choose(editor, "calca", "bermuda")
	_choose(editor, "blusa", "vestido")
	_check(not editor._ap().has("calca"), "vestido substitui a parte de baixo")
	_choose(editor, "blusa", "blazer")
	_check(editor._ap().get("calca") == "bermuda", "restaura última parte de baixo")
	_choose(editor, "cabelo", "tranca_lateral")
	_choose(editor, "barba", "ancora")
	_choose(editor, "oculos", "quadrado")
	_choose(editor, "estampa_blusa", "risca")
	_choose(editor, "estampa_calca", "xadrez")
	for key: String in ["mechas_cor", "barba_cor", "cor_camisa"]:
		var picker := editor.find_child(key, true, false) as ColorPickerButton
		var reset := editor.find_child("Padrao_" + key, true, false) as Button
		_check(picker != null and reset != null, "cor opcional " + key)
		if picker == null or reset == null:
			continue
		picker.color_changed.emit(Color("596741"))
		_check(editor._ap().get(key) == "#596741" and not reset.disabled, "define cor " + key)
		reset.pressed.emit()
		_check(not editor._ap().has(key) and reset.disabled, "restaura padrão " + key)
		picker.color_changed.emit(Color("a88364"))
	var tie := editor.find_child("Acessorio_gravata", true, false) as CheckBox
	var bow := editor.find_child("Acessorio_gravata_borboleta", true, false) as CheckBox
	_check(tie != null and bow != null, "opções de gravata")
	if tie != null and bow != null:
		tie.button_pressed = true
		bow.button_pressed = true
		_check(not tie.button_pressed and "gravata" not in editor._ap().acessorios, "gravatas mutuamente exclusivas")
		_check("gravata_borboleta" in editor._ap().acessorios, "gravata borboleta na prévia")
	var draft := editor.data.duplicate(true)
	editor._edit(JSON.parse_string(JSON.stringify(draft)), false)
	for key: String in ["mechas_cor", "barba_cor", "cor_camisa", "oculos", "estampa_blusa", "estampa_calca", "blusa", "acessorios", "cabelo", "barba"]:
		_check(editor._ap().get(key) == draft.aparencia.get(key), "serialização do novo visual " + key)
	_check(await _ready_body(editor), "prévia com visual completo")
	editor._edit(clean, false)


func _list_case() -> void:
	var editor := NpcEditor.new()
	add_child(editor)
	editor.open_company("agencia")
	await get_tree().process_frame
	var person: Dictionary = editor._cast[3].data
	var before := JSON.stringify(person)
	editor._edit(person)
	_choose(editor, "cabelo", "pixie")
	editor._show_list()
	await get_tree().process_frame
	_check(editor._sel() == 3 and editor.data.id == person.id, "volta à pessoa selecionada ao cancelar")
	_check(JSON.stringify(person) == before, "cancelar a edição mantém os dados originais")
	editor.queue_free()
	await get_tree().process_frame
