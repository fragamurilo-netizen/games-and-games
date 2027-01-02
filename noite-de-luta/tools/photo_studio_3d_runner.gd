extends Node
## godot --audio-driver Dummy --resolution 390x844 -s res://tools/design_shots.gd -- --runner=photo_studio_3d_runner --out=/tmp/estudio
const Photo := preload("res://scripts/ui/components/photo_studio_3d.gd")

var out_dir := "user://estudio"
var checks := 0
var failed := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(message)


func _shot(key: String) -> void:
	await get_tree().create_timer(0.23).timeout
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	check(image.save_png(out_dir.path_join(key + ".png")) == OK, "Captura de " + key)


func _pick(host: Node, label: String) -> void:
	for b: Button in host.find_children("*", "Button", true, false):
		if b.text == I18n.t(label).to_upper() and b.is_visible_in_tree():
			b.button_pressed = true
			b.pressed.emit()
			return
	check(false, "Controle ausente " + label)


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	await UIManager.screens_ready()
	var w: GameWorld = preload("res://tools/career_editor_probe.gd").scene_world()
	var f := w.fighter(w.bouts.values()[0].a)
	f.first = "Caio"
	f.last = "Dourado"
	f.face_seed = 912753
	f.look = {"dna": VisualIdentity.genome(f.face_seed), "hs": 3, "bd": 4}
	f.promo.clear()
	GameManager.world = w
	Tutorial.skip(w)
	UIManager.goto("settings")
	var draft := Fighter.from_dict(f.to_dict().duplicate(true))
	UIManager.push("wardrobe", {"id": f.id, "sample": draft, "tab": "rosto"})
	var page: Variant = UIManager.current()
	_pick(page._modes, "3D")
	page._put("an_width", -0.63)
	page._update_preview()
	await _shot("editor-3d")
	var previous := f.to_dict().duplicate(true)
	var state := w.rng.state
	var button := page.find_child("PhotoStudio", true, false) as Button
	check(button != null, "Atalho no editor 3D")
	button.pressed.emit()
	await _shot("estudio-3d")
	var photo := main.find_child("Studio3D", true, false) as Photo
	check(photo != null and photo._stamp == page._model._stamp, "Mesmo rascunho no editor e no ensaio")
	var instance := photo._model.get_instance_id()
	var first := PackedByteArray()
	for key: String in ["rosto", "perfil", "card", "rosto"]:
		_pick(photo.get_parent().get_parent(), key.capitalize())
		_pick(photo.get_parent().get_parent(), {"rosto": "Neutro", "perfil": "Sem fundo", "card": "Rubro"}[key])
		if key != "rosto":
			await _shot("estudio-" + key)
		await get_tree().process_frame
		var image := await photo.capture()
		check(image != null and image.get_size() == Photo.SIZES[key], "Resolução do " + key)
		check(image.get_pixel(0, 0) != image.get_pixel(image.get_width()/2, image.get_height()/2), "Modelo visível no " + key)
		check((image.get_pixel(0, 0).a < 0.01) == (key == "perfil"), "Transparência do fundo")
		check(Photo.Pose.write_png(out_dir.path_join(key + ".png"), image), "PNG do " + key)
		if key == "rosto":
			if not first.is_empty():
				check(first == image.get_data(), "Retorno à câmera original reproduz a imagem")
			first = image.get_data()
		photo.orbit(-PI / 8, photo.close_up)
		check(photo._model.get_instance_id() == instance, "A câmera preserva a malha")
	var actor: Fighter = page._preview_actor()
	photo.show_actor(w, actor)
	check(photo._model.get_instance_id() == instance, "Reutiliza identidade")
	var changed := Fighter.from_dict(actor.to_dict().duplicate(true))
	changed.face_seed += 1
	photo.show_actor(w, changed)
	check(photo._model.get_instance_id() != instance, "Outra semente reconstrói o modelo")
	instance = photo._model.get_instance_id()
	changed.birth_year -= 5
	photo.show_actor(w, changed)
	check(photo._model.get_instance_id() != instance, "Envelhecer atualiza o modelo")
	check(w.rng.state == state and previous == f.to_dict(), "Ensaio não altera carreira nem sorteios")
	UIManager.close_modal()
	UIManager.goto("settings")
	await get_tree().create_timer(0.4).timeout
	await UIManager.screens_ready()
	main.queue_free()
	await get_tree().process_frame
	UIManager.stacks.clear()
	UIManager.stack.clear()
	UIManager.main = null
	GameManager.world = null
	await get_tree().process_frame
	print("ESTÚDIO 3D · %d verificações · %d falhas" % [checks, failed])
	get_tree().quit(int(failed > 0))
