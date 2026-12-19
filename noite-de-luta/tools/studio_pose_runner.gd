extends Node
## godot --audio-driver Dummy --resolution 390x844 --script res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/poses --editor

const Pose := preload("res://scripts/ui/components/studio_pose.gd")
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


func _ready() -> void:
	for i in 2:
		await gallery(i == 1)
	if "--editor" in OS.get_cmdline_user_args():
		await navigation()
	check(checked >= 200, "Amostra completa")
	print("POSES · %d verificações · %d falhas" % [checked, failed])
	get_tree().quit(1 if failed > 0 else 0)


func settle() -> void:
	var time := Time.get_ticks_msec()
	while Portraits.pending() > 0 and Time.get_ticks_msec() - time < 30000:
		await get_tree().process_frame
	check(Portraits.pending() == 0, "Retratos pendentes")
	await get_tree().create_timer(0.26).timeout


func gallery(fem: bool) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(2040, 1600)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#17191d")
	bg.size = vp.size
	vp.add_child(bg)
	var poses := []
	for row in 4:
		for column in 2:
			var index := row * 2 + column
			var f := sample(index, fem)
			if index == 7:
				f.look.drawn_portrait = 1
			var before := f.to_dict().duplicate(true)
			var spec := Portraits.spec_of(null, f)
			var params := Pose.parameters(f, spec)
			check(params == Pose.parameters(f, spec), "Constituição estável")
			for mode in 3:
				var p := Pose.new()
				p.setup(null, f, mode, true)
				p.position = Vector2(340 * (3 * column + mode), 400 * row)
				p.size = Vector2(340, 400)
				vp.add_child(p)
				poses.append(p)
				check(p._values == params and p.key == Portraits.key_of(spec, 2), "Identidade")
				check(p._values.fem == int(fem), "Uniforme correto")
				check(p.pose == mode and p.texture == Portraits.texture(p.key), "Fila de retrato")
			check(before == f.to_dict(), "Não editar o lutador")
	await settle()
	for p in poses:
		check(p.texture != null and not p.texture.has_meta(&"photograph"), "Recorte do avatar")
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	for i in 8:
		var origin := Vector2i((i % 2) * 1020, (i / 2) * 400)
		var a := img.get_region(Rect2i(origin, Vector2i(340, 400)))
		var b := img.get_region(Rect2i(origin + Vector2i(340, 0), Vector2i(340, 400)))
		var c := img.get_region(Rect2i(origin + Vector2i(680, 0), Vector2i(340, 400)))
		check(a.get_data() != b.get_data() and b.get_data() != c.get_data(), "Três poses distintas")
	check(img.save_png(out_dir.path_join("poses-f.png" if fem else "poses-m.png")) == OK, "Galeria")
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
		buttons[i].button_pressed = true
		buttons[i].pressed.emit()
		await shot(context + str(i))
		check(pic.key == expected and pic.pose == [Pose.HALF, Pose.FACE, Pose.BELT][i], "Identidade da prévia · " + context)
		check(before == w.champions, "Cinturão cênico")
		check(buttons[i].get_global_rect().end.x <= get_viewport().get_visible_rect().size.x, "Largura dos botões")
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
	check(hero != null and hero.pose == Pose.HALF, "Perfil sem atribuição indevida de cinturão")
	await exercise(w, f, "ficha")
	w.champions[f.division] = f.id
	UIManager.current().refresh()
	await shot("campeao")
	hero = UIManager.current().find_child("AthleteHeroPortrait", true, false)
	check(hero != null and hero.pose == Pose.BELT, "Cartaz do campeão")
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
