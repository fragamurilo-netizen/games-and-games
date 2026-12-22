extends Node
## godot --headless -s res://tools/design_shots.gd -- --runner=studio_pose_runner
## godot --audio-driver Dummy --resolution 390x844 --script res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/poses --editor --png

const Pose := preload("res://scripts/ui/components/studio_pose.gd")
const Cast := preload("res://scripts/generation/portrait_cast.gd")
var out_dir := "/tmp/poses"
var failed := 0
var checked := 0


func check(ok: bool, text: String) -> void:
	checked += 1
	if not ok:
		push_error(text)
		failed += 1


func sample(i: int, fem: bool) -> Fighter:
	var f := Fighter.new()
	f.face_seed = 912753 + i * 119 + (50 if fem else 0)
	f.first = "Atleta"
	f.last = "Teste%d" % i
	f.sex = "f" if fem else "m"
	f.natural_kg = [51.0, 62.0, 75.0][i % 3] if fem else [59.0, 80.0, 118.0][i % 3]
	f.height_cm = [159, 167, 175][i % 3] if fem else [171, 178, 187][i % 3]
	f.eth = i % FaceGen.ETH_COUNT
	f.look = {"dna": VisualIdentity.genome(f.face_seed), "sk": [-1, 1, 3, 5, 7, 9, 11, 4][i % 8], "body_kg": f.natural_kg}
	if fem:
		f.look.fem = 1
	return f


## Simula somente a presença no índice local. Não cria, lê ou substitui foto.
func identity() -> void:
	var previous := AppSettings.portrait_style
	var sheets := []
	for path: String in Pose.ATLAS + Pose.ALTERNATES:
		sheets.append(load(path))
		check(sheets.back() is Texture2D, "Textura do estúdio disponível")
	for fem in [false, true]:
		var seen := {}
		for i in range(24):
			var f := sample(i, fem)
			f.vida.real = 1
			var path := RealPhotos.path_of(f)
			var original: Variant = RealPhotos._has.get(path)
			var physique := []
			for style in ["realista", "2d"]:
				AppSettings.portrait_style = style
				RealPhotos._has[path] = false
				var fallback := Portraits.spec_of(null, f)
				check(RealPhotos.needs_silhouette(f) and not fallback.has("photo"), "Real sem foto")
				check(Portraits.texture(Portraits.want(fallback, 72)) == Portraits.SILHOUETTE, "Silhueta imediata em ambos os estilos")
				RealPhotos._has[path] = true
				var standard := Portraits.spec_of(null, f)
				check(standard.has("photo") == (style == "realista"), "Foto da ficha preservada")
				var studio := Pose.generated_spec(null, f)
				check(not studio.has("photo") and not studio.has("photo_path"), "O ensaio não lê fotos")
				var pose := Pose.new()
				pose.setup(null, f, Pose.BELT)
				for mode in [Pose.HALF, Pose.FACE, Pose.BELT]:
					pose.set_pose(mode)
					# 2D: cabeça e corpo desenhados. Realista: rosto e tronco do estúdio.
					var drawn_body := pose._body != null and pose._shader == null and pose.material == null
					var studio_body: bool = pose._body == null and pose._shader != null and pose._shader.get_shader_parameter(&"drawn") == false
					check(pose._values.drawn == (style == "2d") and (drawn_body if style == "2d" else studio_body), "Rosto e tronco no estilo selecionado")
					check(pose._body == null or pose._body.belt == (mode == Pose.BELT), "Cinturão no corpo desenhado")
				if style == "realista":
					var source := int(pose._values.sheet) + (Pose.ATLAS.size() if pose._values.alternate else 0)
					check(pose._shader.get_shader_parameter(&"bodies") == sheets[source], "Base do corpo selecionada para a pose")
					check(pose._shader.get_shader_parameter(&"divider_shift") == Pose.DIVIDER_SHIFT[source], "Limite entre os recortes")
				seen[pose._values.sheet] = true
				var body := [pose._values.sheet, pose._values.head, pose._values.shape, pose._values.build,
					pose._values.gear, pose._values.anatomy, pose._values.guard_pose, pose._values.pigment]
				if physique.is_empty():
					physique = body
				else:
					check(physique == body, "Mesmo corpo com ambos os estilos")
				check(pose._spec == studio and (pose._body != null or pose._shader.shader != null), "Estúdio usa o avatar")
				pose.free()
			if original == null:
				RealPhotos._has.erase(path)
			else:
				RealPhotos._has[path] = original
		check(seen.size() == Pose.ATLAS.size(), "Todas as variações de postura")
	AppSettings.portrait_style = previous


func _ready() -> void:
	identity()
	measurements()
	if DisplayServer.get_name() == "headless":
		print("POSES · %d verificações sem vídeo · %d falhas" % [checked, failed])
		get_tree().quit(1 if failed > 0 else 0)
		return
	AppSettings.portrait_style = "realista"
	if "--profile" in OS.get_cmdline_user_args():
		await navigation()
		print("FICHA · %d verificações · %d falhas" % [checked, failed])
		get_tree().quit(int(failed > 0))
		return
	if "--atlas" in OS.get_cmdline_user_args():
		for fem in [false, true]:
			var faces := _cast(fem)
			var pages := Pose.Studio.sources(fem).size() / 9
			if faces.size() == pages * 9:
				for index in range(2, pages):
					await gallery(fem, false, faces.slice(index * 9, index * 9 + 9), index + 1)
		print("ATLAS · %d verificações · %d falhas" % [checked, failed])
		get_tree().quit(1 if failed > 0 else 0)
		return
	if "--cohort" in OS.get_cmdline_user_args() or "--braids" in OS.get_cmdline_user_args():
		await cohort("--braids" in OS.get_cmdline_user_args())
		print("COORTE · %d verificações · %d falhas" % [checked, failed])
		get_tree().quit(1 if failed > 0 else 0)
		return
	if "--grooming" in OS.get_cmdline_user_args() or "--anatomy" in OS.get_cmdline_user_args():
		await grooming()
		if "--grooming" in OS.get_cmdline_user_args():
			print("CORTES · %d verificações · %d falhas" % [checked, failed])
			get_tree().quit(1 if failed > 0 else 0)
			return
	if "--anatomy" in OS.get_cmdline_user_args():
		await proportions()
	if "--divisions" in OS.get_cmdline_user_args():
		for style in ["realista", "2d"]:
			AppSettings.portrait_style = style
			await gallery(false, true)
			await gallery(true, true)
		AppSettings.portrait_style = "realista"
	else:
		for i in 2:
			await gallery(i == 1)
	if "--editor" in OS.get_cmdline_user_args():
		await navigation()
	check(checked >= 200, "Amostra completa")
	print("POSES · %d verificações · %d falhas" % [checked, failed])
	get_tree().quit(1 if failed > 0 else 0)


func settle() -> void:
	var time := Time.get_ticks_msec()
	await get_tree().process_frame
	while (Portraits.pending() > 0 or BodyView.pending > 0) and Time.get_ticks_msec() - time < 30000:
		await get_tree().process_frame
	check(Portraits.pending() == 0 and BodyView.pending == 0, "Retratos pendentes")
	await get_tree().create_timer(0.26).timeout


## O primeiro sorteio de cada contorno do catálogo. As peças vêm
## da mesma reserva da carreira, sem trocar olhos, nariz ou cabelo à mão.
func _cast(fem: bool) -> Array[Fighter]:
	var w := GameWorld.new()
	var ids := Pose.Studio.sources(fem)
	var seen := {}
	var selected: Array[Fighter] = []
	for i in 2048:
		var f := sample(i, fem)
		f.birth_year = w.year() - 28
		f.reach_cm = f.height_cm + (i % 16) - 2
		Cast.assign(w, f)
		var parts := Pose.Studio.stored_parts(f.look, fem)
		if parts.x in ids and not seen.has(parts.x):
			seen[parts.x] = f
			if seen.size() == ids.size():
				break
	for id: int in ids:
		check(seen.has(id), "Contorno %d disponível" % id)
		if seen.has(id):
			var f: Fighter = seen[id]
			var spec := Pose.generated_spec(null, f)
			var recipe := Pose.Studio.recipe(spec)
			check(int(recipe.base.w) == Pose.Studio._page(id), "Página do contorno %d" % id)
			check(int(recipe.base.w) == ids.find(id) / 9, "Ordem das referências %d" % id)
			selected.append(f)
	print("ATLAS %s · %d de %d contornos %s" % ["f" if fem else "m", selected.size(), ids.size(), ids])
	return selected


func gallery(fem: bool, divisions := false, faces: Array[Fighter] = [], page := 0) -> void:
	var categories: Array[Dictionary] = []
	var sex := "f" if fem else "m"
	for division: Dictionary in DataDB.divisions():
		if division.sex == sex:
			categories.append(division)
	var atlas := not faces.is_empty()
	var count := faces.size() if atlas else (categories.size() if divisions else 8)
	var columns := 3 if atlas else 2
	var rows := ceili(float(count) / columns)
	var dy := 442 if divisions else 400
	var vp := SubViewport.new()
	vp.size = Vector2i(1020 * columns, rows * dy)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#17191d")
	bg.size = vp.size
	vp.add_child(bg)
	var poses := []
	for row in rows:
		for column in columns:
			var index := row * columns + column
			if index >= count:
				continue
			var f := faces[index] if atlas else sample(index, fem)
			if divisions:
				var d := categories[index]
				f.division = d.id
				f.natural_kg = minf(119.0, float(d.limit_kg) * 1.075)
				f.height_cm = roundi(lerpf(157.0, 176.0, d.wt) if fem else lerpf(166.0, 196.0, d.wt))
				f.reach_cm = f.height_cm + [4, 7, -1, 5, 12, 3, -2, 7][index % 8]
				f.southpaw = index % 3 == 1
				f.look.body_kg = f.natural_kg
				f.look.wt = d.wt
				f.look.sk = [3, 7, 1, 9, -1, 5, 11, 4][index % 8]
				var label := "%s   /   %.1f kg     ·     %d cm" % [d.name, d.limit_kg, f.height_cm]
				var heading := UIKit.label(label.replace(".", ","), "Section")
				heading.position = Vector2(1020 * column, dy * row)
				heading.size = Vector2(1020, 42)
				heading.add_theme_font_size_override(&"font_size", 23)
				heading.add_theme_color_override(&"font_color", Color("e1c894"))
				heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				vp.add_child(heading)
			elif index == 7 and not atlas:
				f.look.drawn_portrait = 1
			var before := f.to_dict().duplicate(true)
			var spec := Portraits.spec_of(null, f)
			var params := Pose.parameters(f, spec)
			check(params == Pose.parameters(f, spec), "Constituição estável")
			var alt := spec.duplicate(true)
			alt.look.an_torso = 1.0
			alt.look.an_pecs = -1.0
			alt.look.an_forearms = 0.933
			var edited := Pose.parameters(f, alt)
			check(edited.shape != params.shape and params.head == edited.head, "Ajuste do corpo preserva a escala facial")
			for mode in 3:
				var p := Pose.new()
				p.setup(null, f, mode, true)
				p.position = Vector2(340 * (3 * column + mode), dy * (row + 1) - 400)
				p.size = Vector2(340, 400)
				vp.add_child(p)
				poses.append(p)
				check(p._values == params and (p._body != null or p.key == Portraits.key_of(spec, 2)), "Identidade")
				check(p._values.fem == int(fem), "Uniforme correto")
				check(p.pose == mode and p.texture == Portraits.texture(p.key), "Fila de retrato")
			check(before == f.to_dict(), "Não editar o lutador")
	await settle()
	for p in poses:
		check(p._body != null or (p.texture != null and not p.texture.has_meta(&"photograph")), "Recorte do avatar")
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	for i in count:
		var origin := Vector2i((i % columns) * 1020, (i / columns + 1) * dy - 400)
		var a := img.get_region(Rect2i(origin, Vector2i(340, 400)))
		var b := img.get_region(Rect2i(origin + Vector2i(340, 0), Vector2i(340, 400)))
		var c := img.get_region(Rect2i(origin + Vector2i(680, 0), Vector2i(340, 400)))
		check(a.get_data() != b.get_data() and b.get_data() != c.get_data(), "Três poses distintas")
	var tag := "divisoes-" + AppSettings.portrait_style if divisions else "poses"
	if atlas:
		tag = "atlas%d" % page
	check(img.save_png(out_dir.path_join("%s-%s.png" % [tag, sex])) == OK, "Galeria")
	vp.queue_free()
	await get_tree().process_frame


func shot(tag: String) -> void:
	await settle()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_png(out_dir.path_join(tag + ".png")) == OK, tag)


func exercise(w: GameWorld, f: Fighter, context: String) -> void:
	var button := UIManager.current().find_child("StudioPoses", true, false) as Button
	check(button != null and button.is_visible_in_tree(), "Botão visível · " + context)
	if button == null:
		return
	var view := get_viewport().get_visible_rect()
	if context.begins_with("ficha"):
		check(button.get_parent().name == "AthleteProfileActions", "Atalho junto de Editar atleta")
		var scroll := UIManager.current().scroll() as ScrollContainer
		scroll.ensure_control_visible(button)
		await get_tree().process_frame
	check(view.encloses(button.get_global_rect()), "Atalho dentro da tela")
	check(button.get_parent().get_global_rect().encloses(button.get_global_rect()), "Atalho dentro do grupo")
	var expected := Portraits.key_of(Pose.generated_spec(w, f), 2)
	var before := w.champions.duplicate()
	button.pressed.emit()
	await settle()
	var modal: Node = UIManager.main.modal_host
	var frame: Node = modal.find_child("StudioFrames", true, false)
	var pic: Node = modal.find_child("StudioPose", true, false)
	check(frame != null and pic != null, "Seletor · " + context)
	if frame == null or pic == null:
		return
	var buttons := frame.find_children("*", "Button", true, false)
	check(buttons.size() == 3, "Três ângulos")
	for i in buttons.size():
		buttons[i].grab_focus()
		buttons[i].button_pressed = true
		buttons[i].pressed.emit()
		await shot(context + str(i))
		check((pic._body != null or pic.key == expected) and pic.pose == [Pose.HALF, Pose.FACE, Pose.BELT][i], "Identidade da prévia · " + context)
		check(before == w.champions, "Cinturão cênico")
		check(buttons[i].get_global_rect().end.x <= get_viewport().get_visible_rect().size.x, "Largura dos botões")
		for name_id: String in ["StudioClose", "StudioSave"]:
			var control := modal.find_child(name_id, true, false) as Button
			check(control != null and view.encloses(control.get_global_rect()), "Ação dentro da tela · " + name_id)
		if context.begins_with("ficha") and "--png" in OS.get_cmdline_user_args():
			var img: Image = await pic.capture()
			check(img != null and img.get_size() == Vector2i(1080, 1350), "Dimensões do PNG")
			var dest := out_dir.path_join("foto-%s%d.png" % [context.trim_prefix("ficha"), i])
			check(Pose.write_png(dest, img), "Gravação da pose")
			var read := Image.load_from_file(dest)
			check(read != null and read.get_size() == img.get_size() and read.get_data() == img.get_data(), "PNG íntegro")
			check(not Pose.write_png(dest + ".jpg", img), "Proteção de outros formatos")
	UIManager.close_modal()
	await settle()


func navigation() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for frame in 8:
		await get_tree().process_frame
	await UIManager.screens_ready()
	var w: GameWorld = preload("res://tools/career_editor_probe.gd").scene_world()
	GameManager.world = w
	Tutorial.skip(w)
	var f := w.fighter(w.bouts.values()[0].a)
	w.champions.erase(f.division)
	UIManager.goto("settings")
	UIManager.push("fighter", {"id": f.id})
	await shot("perfil")
	var hero := UIManager.current().find_child("AthleteHeroPortrait", true, false)
	check(hero is Portrait and not hero.belt, "Perfil sem atribuição indevida de cinturão")
	await exercise(w, f, "ficha")
	w.champions[f.division] = f.id
	UIManager.current().refresh()
	await shot("campeao")
	hero = UIManager.current().find_child("AthleteHeroPortrait", true, false)
	check(hero is Portrait and hero.belt, "Cartaz do campeão")
	AppSettings.portrait_style = "2d"
	UIManager.current().refresh()
	await shot("modo-2d")
	var drawing := UIManager.current().find_child("AthleteHeroPortrait", true, false)
	check(drawing is Portrait and drawing.belt, "Retrato com o cinturão no modo 2D")
	check(not drawing._spec.get("procedural", false) and not drawing._spec.has("photo"), "Sem foto no modo 2D")
	await exercise(w, f, "ficha-2d-")
	AppSettings.portrait_style = "realista"
	f.vida.real = 1
	UIManager.current().refresh()
	await shot("sem-foto")
	var unknown := UIManager.current().find_child("AthleteHeroPortrait", true, false) as Portrait
	check(unknown != null and unknown._tex == Portraits.SILHOUETTE, "Silhueta no cartaz do campeão")
	check(UIManager.current().find_child("StudioPoses", true, false) == null, "Sem ensaio fictício no perfil real")
	f.vida.erase("real")
	var draft := Fighter.from_dict(f.to_dict().duplicate(true))
	UIManager.push("look", {"id": f.id, "sample": draft, "tab": "rosto"})
	var page: Variant = UIManager.current()
	page._set_view("frente")
	page._put("an_width", -0.83)
	page._update_preview()
	await shot("editor")
	await exercise(w, draft, "rascunho")
	UIManager.goto("settings")
	await get_tree().create_timer(0.45).timeout
	await UIManager.screens_ready()
	main.queue_free()
	await get_tree().process_frame
	UIManager.stacks.clear()
	UIManager.stack.clear()
	UIManager.main = null
	GameManager.world = null
	await get_tree().process_frame


func measurements() -> void:
	var w := GameWorld.new()
	for fem in [false, true]:
		var f := sample(1, fem)
		f.birth_year = w.year() - 27
		f.reach_cm = f.height_cm
		var spec := Pose.generated_spec(w, f)
		var before := Pose.parameters(f, spec)
		var head := Pose.Studio.recipe(spec)
		f.reach_cm += 13
		var longer := Pose.parameters(f, spec)
		check(longer.arms.x > before.arms.x and longer.head == before.head, "Alcance independente do rosto")
		f.reach_cm -= 13
		f.attrs.forca = 93
		var stronger := Pose.parameters(f, spec)
		check(stronger.skin.x > before.skin.x and stronger.shape.y > before.shape.y, "Força e definição")
		f.attrs.clear()
		f.height_cm += 12
		var taller := Pose.parameters(f, spec)
		check(taller.build.z > before.build.z and taller.head < before.head, "Estatura e proporção craniana")
		f.height_cm -= 12
		var padded := spec.duplicate(true)
		padded.look.bf = 0.45
		padded.look.an_waist = 1.0
		var condensed := Pose.parameters(f, padded)
		check(condensed.build.y > before.build.y and condensed.skin.y > before.skin.y, "Cintura e tecido adiposo")
		f.birth_year -= 24
		var old_spec := Pose.generated_spec(w, f)
		var older := Pose.parameters(f, old_spec)
		var aged := Pose.Studio.recipe(old_spec)
		var gesture := old_spec.duplicate(true)
		gesture.look.ex = 1
		var smile := Pose.Studio.recipe(gesture)
		gesture.look.ex = 3
		var neutral := Pose.Studio.recipe(gesture)
		check(smile.expression.x > neutral.expression.x and smile.base == neutral.base, "Expressão sem trocar de rosto")
		check(older.skin.z > before.skin.z and aged.tissue.w > head.tissue.w, "Maturidade de rosto e corpo")
		check(aged.base == head.base and aged.complexion == head.complexion and aged.orbit == head.orbit, "Idade mantém identidade")
		f.birth_year += 24
		var pose := Pose.new()
		pose.setup(w, f, Pose.HALF)
		var side: float = pose._shader.get_shader_parameter(&"stance").x
		pose.set_pose(Pose.BELT)
		check(side == pose._shader.get_shader_parameter(&"stance").x, "Lateralidade entre as poses")
		f.southpaw = not f.southpaw
		pose.setup(w, f, Pose.BELT)
		check(side == -pose._shader.get_shader_parameter(&"stance").x, "Guarda acompanha a mão dominante")
		pose.free()


## Quatro ajustes do mesmo avatar. Peso e estrutura não mudam a semente.
func proportions() -> void:
	var w := GameWorld.new()
	var vp := SubViewport.new()
	vp.size = Vector2i(1680, 1120)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#17191d")
	bg.size = vp.size
	vp.add_child(bg)
	var labels := ["Referência", "Estrutura longa", "Mais potência", "Veterano"]
	for row in 2:
		for col in 4:
			var fem := row == 1
			var f := sample(3, fem)
			f.look.sk = 4 if fem else 6
			f.birth_year = w.year() - (48 if col == 3 else 26)
			f.natural_kg = 62.0 if fem else 82.0
			f.height_cm = 167 if fem else 179
			f.reach_cm = f.height_cm + 2
			f.look.merge({"ms": 0.61, "bf": 0.155, "tr": 0.34, "wt": 0.48, "body_kg": f.natural_kg}, true)
			match col:
				1:
					f.height_cm += 10
					f.reach_cm += 21
					f.look.merge({"an_arms": 0.76, "an_torso": 0.48, "an_waist": -0.74, "an_forearms": -0.65}, true)
				2:
					f.attrs = {"forca": 96, "potencia": 92}
					f.look.merge({"ms": 0.97, "tr": 0.89, "bf": 0.09, "an_delts": 0.8, "an_pecs": 0.79,
						"an_shoulders": 0.83, "an_biceps": 0.74, "an_forearms": 0.85, "an_cuts": 0.85}, true)
				3:
					f.look.merge({"ms": 0.45, "bf": 0.33, "tr": 0.18, "an_waist": 0.71, "an_cuts": -0.36}, true)
			var label: String = "Veterana" if fem and col == 3 else labels[col]
			var header := UIKit.label(label, "Section")
			header.position = Vector2(420 * col, 560 * row + 7)
			header.size = Vector2(420, 42)
			header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			header.add_theme_font_size_override(&"font_size", 23)
			header.add_theme_color_override(&"font_color", Color("e1c894"))
			vp.add_child(header)
			var caption := UIKit.label("%d anos  ·  %d cm  ·  alcance %d cm" % [w.age_of(f), f.height_cm, f.reach_cm])
			caption.position = header.position + Vector2(0, 33)
			caption.size = header.size
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.add_theme_font_size_override(&"font_size", 18)
			caption.add_theme_color_override(&"font_color", Color("c8cdd5"))
			vp.add_child(caption)
			var pose := Pose.new()
			pose.setup(w, f, Pose.HALF, true)
			pose.position = header.position + Vector2(0, 63)
			pose.size = Vector2(420, 488)
			vp.add_child(pose)
	await settle()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	for row in 2:
		var image_ref := image.get_region(Rect2i(0, 560 * row + 180, 420, 320))
		for col in range(1, 4):
			var target := image.get_region(Rect2i(420 * col, 560 * row + 180, 420, 320))
			check(target.get_data() != image_ref.get_data(), "Variação corporal visível")
	check(image.save_png(out_dir.path_join("proporcoes.png")) == OK, "Controle de anatomia")
	vp.queue_free()
	await get_tree().process_frame


## Mesmo rosto com corte raspado, máquina e cabelo. Visualizador de
## regressões nas têmporas em diferentes tons de pele e tipos de barba.
func grooming() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1320, 990)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#17191d")
	bg.size = vp.size
	vp.add_child(bg)
	for col in 4:
		var f := sample([25, 43, 39, 7][col], col == 3)
		f.look.sk = [1, 5, 9, 2][col]
		f.look.bd = [0, 4, 6, 0][col]
		f.look.hc = [3, 1, 0, 4][col]
		for row in 3:
			f.look.hs = [FaceGen.H_BALD, FaceGen.H_BUZZ, FaceGen.H_SHORT][row]
			var spec := Pose.generated_spec(null, f)
			var parts := Pose.Studio.recipe(spec)
			check(parts.shaved == (row < 2), "Raspado, máquina e cabelo curto")
			check((parts.hair_cut.y == 0) == (row == 0), "Sem raiz residual no careca")
			var pic := Pose.new()
			pic.setup(null, f, Pose.FACE, true)
			pic.position = Vector2(col * 330, row * 330)
			pic.size = Vector2(330, 330)
			vp.add_child(pic)
	await settle()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	check(img.save_png(out_dir.path_join("cortes.png")) == OK, "Cortes")
	vp.queue_free()
	await get_tree().process_frame


## Regressão dos meios-médios e das moscas da safra gerada. As informações do atleta
## são comuns ao boneco da luta, às duas fichas e às três poses de estúdio.
func cohort(braids := false) -> void:
	var w := GameWorld.new()
	w.event_counters = {"_ufc_full": 1, "_real": 1}
	w.week = 52
	w.seed = 1478
	w.rng.seed = w.seed
	var vp := SubViewport.new()
	vp.size = Vector2i(1700, 1200)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#17191d")
	bg.size = vp.size
	vp.add_child(bg)
	var row := 0
	var contours := {}
	for div in DataDB.divisions():
		for level: float in [53.0, 68.0, 82.0]:
			var f := FighterGenerator.make(w, div.id, level)
			w.fighters[f.id] = f
			if div.id != ("F57" if braids else "M77"):
				continue
			var spec := Portraits.spec_of(w, f, "realista")
			var parts := Pose.Studio.recipe(spec)
			var r := Rig2D.from_fighter(w, f, 1.0)
			contours[parts.base] = true
			var color := Vector3(r.skin.r, r.skin.g, r.skin.b)
			var reference := Vector3(r.beard.r, r.beard.g, r.beard.b)
			check((parts.pigment - color).length() < 0.233, "Exposição próxima ao desenho")
			check(parts.beard.is_equal_approx(Vector4(reference.x, reference.y, reference.z, parts.beard.w)), "Cor da barba")
			check(Pose.Studio._beard_cost(r.beard_kind, int(parts.beard.w)) < 12.0, "Volume da barba")
			if braids:
				check(parts.braids.w > 0.0 and parts.plait_trim.w >= 1.0, "Tranças longas da ficha")
				check(parts.crown != parts.base, "Corte independente da face")
				if PortraitView.STYLE_P[r.face.style].has("twine"):
					check(parts.plait_trim.x > 0.0, "Fios de cor na trança")
				print("PENTEADO ", f.display_name(), " ", FaceGen.HAIR_STYLES[r.face.style], " comprimento ", parts.plait_trim.w)
			check(not r.bald or (parts.shaved and parts.hair_cut.y < 1), "Cabeça raspada")
			check(is_equal_approx(parts.expression.x, r.face.smile), "Expressão")
			print("COORTE ", f.display_name(), " cor=", color, " estúdio=", parts.pigment, " barba=", r.beard_kind, "/", parts.beard.w)
			for col in 5:
				AppSettings.portrait_style = "2d" if col >= 3 else "realista"
				var pic := Pose.new()
				pic.setup(w, f, col % 3, true)
				pic.position = Vector2(col * 340, row * 400)
				pic.size = Vector2(340, 400)
				vp.add_child(pic)
			row += 1
	check(row == 3, "Três atletas da safra")
	if not braids:
		check(contours.size() == row, "Três contornos distintos na safra de meios-médios")
	await settle()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	for i in row:
		for col in 5:
			var origin := Vector2i(340 * col, 400 * i)
			var center := img.get_pixelv(origin + Vector2i(170, 203))
			check(center != img.get_pixelv(origin), "Atleta visível no enquadramento")
	check(img.save_png(out_dir.path_join("trancas.png" if braids else "coorte.png")) == OK, "Coorte")
	vp.queue_free()
	await get_tree().process_frame
