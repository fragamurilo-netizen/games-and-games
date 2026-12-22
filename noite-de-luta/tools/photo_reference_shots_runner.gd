extends Node
## Gera a própria referência com outro personagem fictício da carreira de teste.
const Sample := preload("res://tools/career_editor_probe.gd")
var out_dir := "user://shots"
var prefix := ""


func _shot(slug: String) -> void:
	for i in 6:
		await get_tree().process_frame
	var n := 0
	while Portraits.pending() > 0 and n < 480:
		await get_tree().process_frame
		n += 1
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, slug])
	print("[foto] ", slug, " ", result)


func _source(w: GameWorld, other: Fighter, full: bool, path: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(420, 800) if full else Vector2i(600, 600)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var render: Control
	if full:
		var model := BodyView.new()
		model.live = true
		model.set_fighter(w, other)
		model.ref_cm = other.height_cm + 6
		render = model
	else:
		var face := PortraitView.new()
		face.cutout = true
		face.set_face(other.face_seed, other.eth, w.age_of(other), other.look)
		render = face
	viewport.add_child(render)
	render.size = Vector2(viewport.size)
	for i in 3:
		await RenderingServer.frame_post_draw
	var result := viewport.get_texture().get_image().save_png(path)
	assert(result == OK)
	viewport.queue_free()


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	var w := Sample.scene_world()
	GameManager.world = w
	w.tut = {"on": false, "tips_on": false, "skipped": true}
	var b: Bout = w.bouts.values()[0]
	var fighter := w.fighter(b.a)
	var other := w.fighter(b.b)
	var original := fighter.look.duplicate(true)
	UIManager.goto("settings")
	UIManager.push("career_editor", {"fighter": b.a})
	var editor := UIManager.current()
	editor.call("_open_visual", "rosto")
	var look := UIManager.current()
	var draft: Fighter = look.get("_f")
	var before := draft.look.duplicate(true)
	for full in [false, true]:
		var slug := "corpo" if full else "rosto"
		var path := "%s/%s-fonte.png" % [out_dir, slug]
		await _source(w, other, full, path)
		look.call("_photo_ref", full)
		var ref := UIManager.current()
		await _shot(slug + "-inicio")
		ref.call("_open", path)
		await _shot(slug + "-pontos")
		var model: Variant = ref.get("_study")
		print("[foto] ", slug, " ", model.problem(), " ", model.points, " ", model.targets())
		assert(model.problem() == "")
		ref.call("_select", "1" if full else "3")
		var guide: Variant = ref.get("_guides")
		guide.magnify(2)
		ref.refresh()
		guide = ref.get("_guides")
		await get_tree().process_frame
		await get_tree().process_frame
		var pos: Vector2 = guide._origin() + model.points[guide._slots()[0]] * guide._scale_px()
		guide._press(pos)
		guide._move(pos + Vector2(8, 0))
		assert(model.points != model.original)
		await _shot(slug + "-lupa")
		ref.call("_undo")
		assert(model.points == model.original)
		# Variações da mesma imagem em escalas diferentes, uma espelhada.
		var paths := PackedStringArray()
		for i in 2:
			var image: Image = model.img.duplicate()
			image.resize(int(image.get_width() * (0.85 - i * 0.16)), int(image.get_height() * (0.85 - i * 0.16)))
			if i == 1:
				image.flip_x()
			var alternate := "%s/%s-fonte-%d.png" % [out_dir, slug, i]
			var saved := image.save_png(alternate)
			assert(saved == OK)
			paths.append(alternate)
		ref.set("_add", true)
		ref.call("_open_many", paths)
		assert(ref.get("_studies").size() == 3)
		ref.call("_remove")
		assert(ref.get("_studies").size() == 2)
		ref.call("_undo")
		assert(ref.get("_studies").size() == 3)
		model = ref.get("_study")
		ref.call("_select", "8" if full else "3")
		await _shot(slug + "-grupo")
		if not full:
			ref.call("_orientation", "side")
			await _shot("perfil-reguas")
			var lateral: Variant = ref.get("_study")
			assert(lateral.profile and lateral.problem().is_empty())
			ref.call("_flip_profile")
			ref.call("_undo")
			ref.call("_compare")
			assert(ref.get("_proposal").has("an_tip") and ref.get("_proposal").has("an_width"))
			await _shot("perfil-3d")
			ref.set("_preview_angle", "angle")
			ref.set("_original", false)
			ref.refresh()
			await _shot("perfil-3d-antes-depois")
			ref.call("_accept")
			assert(draft.look.has("an_tip") and fighter.look == original)
			look.call("_undo_last")
			assert(draft.look == before)
			look.call("_photo_ref", full)
			ref = UIManager.current()
			ref.set("_add", true)
			ref.call("_open_many", PackedStringArray([path, paths[0], paths[1]]))
			model = ref.get("_study")
			ref.call("_select", "12")
			ref.call("_toggle_color")
			await _shot("rosto-cor")
			assert(model.sampled[0])
			ref.call("_select", "13")
			ref.call("_toggle_color")
			assert(model.sampled[1])
		ref.call("_compare")
		if not full:
			ref.call("_toggle_style", "hs")
			ref.call("_toggle_style", "bd")
			ref.call("_toggle_style", "fs")
			assert(ref.get("_proposal").has("hs"))
		await _shot(slug + "-previa")
		ref.set("_single", true)
		ref.set("_original", false)
		ref.refresh()
		await _shot(slug + "-individual")
		assert(model.propose(draft, 0.75, w).an_shoulders == ref.get("_proposal").an_shoulders if full else model.propose(draft, 0.75, w).an_width == ref.get("_proposal").an_width)
		ref.set("_single", false)
		ref.refresh()
		assert(draft.look == before and fighter.look == original)
		ref.call("_accept")
		await _shot(slug + "-aplicado")
		assert(draft.look != before and fighter.look == original)
		look.call("_undo_last")
		assert(draft.look == before)
		look.call("_photo_ref", full)
		UIManager.current().call("_open", path)
		UIManager.current().call("_rotate")
		var rotated: Variant = UIManager.current().get("_study")
		assert(rotated.img.get_width() == Image.load_from_file(path).get_height())
		UIManager.current().call("_undo")
		assert(UIManager.current().get("_study").img.get_size() == Image.load_from_file(path).get_size())
		UIManager.back()
		assert(draft.look == before)
		print("[foto] ", slug, " aplicar, desfazer e cancelar OK")
	UIManager.goto("menu")
	while Portraits.pending() > 0:
		await get_tree().process_frame
	main.queue_free()
	for i in 3:
		await get_tree().process_frame
	UIManager.main = null
	UIManager.stacks.clear()
	UIManager.stack.clear()
	GameManager.close_career()
	get_tree().quit.call_deferred()
