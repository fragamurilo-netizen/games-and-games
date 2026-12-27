extends Node


const Editor = preload("res://scripts/reality/ui/editor.gd")
const Manner = preload("res://scripts/reality/view/avatar_manner.gd")
const Body = preload("res://scripts/reality/view/avatar_body.gd")
const Cast = preload("res://scripts/reality/sim/cast_gen.gd")

var failures := PackedStringArray()
var checks := 0


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures.append(note)
		push_error(note)


func _wait(ed: Editor) -> bool:
	var until := Time.get_ticks_msec() + 30000
	while ed._av._job != null and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	return ed._av._job == null and ed._av.ready_body()


func _ready() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	var quiet := Manner.values({"extroversao": 0.0, "humor": 0.0, "autoconfianca": 0.0}, {}, 3)
	var open := Manner.values({"extroversao": 1.0, "humor": 1.0, "autoconfianca": 1.0}, {}, 3)
	check(quiet.gesto < open.gesto and quiet.contato < open.contato, "personalidade modula o corpo")
	check(Manner.values({}, {}, 9) == Manner.values({}, {}, 9), "repetível")
	check(Manner.values({}, {}, 8) != Manner.values({}, {}, 9), "identidades distintas")
	check(Manner.values({}, {"contato": -0.5, "postura": NAN}, 8).contato == 0.0, "limites da ficha importada")
	var gen := Cast.new()
	gen.rng = RandomNumberGenerator.new()
	gen.rng.seed = 12
	var card := Cast.card(gen._person("m", "anonimos", 1))
	check(card.looks.rosto.has("iris_raio") and card.looks.pele_det.has("poros"), "detalhes naturais")
	card.looks.rosto.iris_raio = 0.58
	card.looks.rosto.iris_anel = 0.75
	card.looks.rosto.iris_dourado = 0.47
	card.looks.pele_det.poros = 0.63
	var ed := Editor.new()
	ed.open(card)
	check(ed.looks.jeito.is_empty(), "compatibilidade com ficha anterior")
	add_child(ed)
	ed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ed.show_tab("olhos")
	ed.show_tab("pele")
	ed.show_tab("jeito")
	check(ed._pose == "andar" and ed._poses_menu.selected == Editor.POSES.keys().find("andar"), "ensaio de caminhada")
	if await _wait(ed):
		await _exercise(ed, gen, out)
	else:
		check(false, "tempo de criação do corpo")
	ed.queue_free()
	await get_tree().process_frame
	print("Movimento e retrato: ", checks, " verificações. ", "OK" if failures.is_empty() else failures)
	get_tree().quit(0 if failures.is_empty() else 1)


func _exercise(ed: Editor, gen: Cast, out: String) -> void:
	var av := ed._av
	var body := av.body
	if Body.available():
		var mesh_data := Body.build_arrays(av.looks)
		var arrays: Array = mesh_data.surfaces[0].arrays
		var tags: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var marks: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		var iris := false
		var pores := false
		for i in tags.size():
			if tags[i].x == Body.M_EYE:
				iris = is_equal_approx(marks[4 * i], 0.58) and is_equal_approx(marks[4 * i + 1], 0.75) and is_equal_approx(marks[4 * i + 2], 0.47)
			elif tags[i].y == 4096.0 + roundf(127.0 * 0.63):
				pores = true
		check(iris, "íris chega à malha")
		check(pores, "folículos chegam à malha")
	var params: Dictionary = ed._manner_data
	check(params.perfis.size() >= 6 and params.campos.size() == 8, "perfis e controles")
	for profile: Array in params.perfis:
		ed._use_manner(profile[1])
		check(av.body == body and av._job == null, "sem reconstrução para " + str(profile[0]))
		check(is_equal_approx(av.anim.style.contato, float(profile[1][5])), "olhar de " + str(profile[0]))
		check(is_equal_approx(av.anim.style.passo, lerpf(0.88, 1.13, profile[1][1])), "passo de " + str(profile[0]))
	ed._use_manner([])
	check(ed.looks.jeito.is_empty(), "voltar ao automático")
	ed._use_manner(params.perfis[2][1])
	ed.looks.jeito.mao = "esquerda"
	ed._preview_manner()
	check(av.anim.style.mao == 1, "mão dominante")
	var an := av.anim
	an._eye_focus = Vector2.ZERO
	an._look_now = Vector2.ZERO
	an.look_target = Vector2(0.8, 0.03)
	an.look_w = 1.0
	an._focus_step(0.016)
	check(an._eye_focus.x > an._look_now.x and an._look_now.x > 0, "olhos antecipam a cabeça")
	check(an._blink_in <= 0.05 or an._blink_t >= 0.0, "mudança brusca de foco")
	ed._hold = 0.01
	ed._process(0.05)
	ed.undo()
	check(ed.looks.jeito.is_empty(), "desfazer os ajustes")
	ed.redo()
	check(ed.looks.jeito.mao == "esquerda", "refazer os ajustes")
	ed._dirty = -1.0
	var restored := gen.from_card(JSON.parse_string(JSON.stringify(ed.result())))
	check(restored.looks.jeito.mao == "esquerda" and is_equal_approx(restored.looks.jeito.contato, an.style.contato), "reabrir no elenco")
	check(is_equal_approx(restored.looks.rosto.iris_anel, 0.75) and is_equal_approx(restored.looks.pele_det.poros, 0.63), "reabrir os detalhes")
	if out != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(out)
		for tab: String in ["jeito", "olhos"]:
			ed.show_tab(tab)
			ed._frame(1.0)
			for i in 5: await RenderingServer.frame_post_draw
			var err := get_viewport().get_texture().get_image().save_png(out.path_join("editor_" + tab + ".png"))
			check(err == OK, "gravar captura")
	ed.show_tab("rosto")
	check(ed._pose == "", "restaurar pose")
	av.set_outfit("festa")
	check(await _wait(ed), "trocar de roupa")
	check(av.outfit_id == "festa" and av.anim.style.mao == 1 and av.anim.style == an.style, "mesma pessoa na festa")
