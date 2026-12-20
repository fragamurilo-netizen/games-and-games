extends Node
## Confere a apresentação na mesma escala, alternando a preferência de estilo.
var out_dir := "/tmp/headshots"
var errors := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1270, 508)
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.size = vp.size
	bg.color = Color("cacaca")
	vp.add_child(bg)
	var cards := []
	for i in 5:
		var f := Fighter.new()
		f.face_seed = 912753 + [1,9,15,6,21][i] * 119
		f.first = "Teste"
		f.last = str(i)
		f.eth = i
		f.sex = "f" if i == 3 else "m"
		f.look = {"dna": VisualIdentity.genome(f.face_seed), "hs":[FaceGen.H_BALD,FaceGen.H_SHORT,FaceGen.H_BUZZ,FaceGen.H_SHORT,0][i], "sk":[3,5,9,2,4][i], "fem":int(f.is_female())}
		if i == 4:
			f.vida.real = 1
		for j in 2:
			var spec := Portraits.spec_of(null, f, ["realista","2d"][j])
			spec.temp = true
			var card := Portrait.new().setup(spec,254)
			card.position = Vector2(i,j)*254
			card.size = Vector2.ONE*254
			card.cutout = true
			vp.add_child(card)
			cards.append(card)
	await _settle()
	for n in cards.size():
		var texture: Texture2D = cards[n]._tex
		check(texture != null and (texture == Portraits.SILHOUETTE) == (n >= 8), "Real sem foto, gerado com identidade")
	await get_tree().create_timer(0.35).timeout
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out_dir)
	check(img.save_png(out_dir.path_join("retratos.png")) == OK, "Exportação da galeria")
	for row in 2:
		var face := img.get_pixel(1143, row * 254 + 111)
		check(maxf(face.r, maxf(face.g, face.b)) < 0.01, "Silhueta preta")
		for col in 4:
			var top := 0
			while top < 254 and img.get_pixel(col * 254 + 127, row * 254 + top).is_equal_approx(img.get_pixel(0, 0)):
				top += 1
			check(top >= 1 and top <= 34, "Cabelo dentro do quadro")
	await _photo_changes()
	print("Retratos · ", errors, " falhas")
	get_tree().quit(int(errors != 0))


func _settle() -> void:
	var start := Time.get_ticks_msec()
	while Portraits.pending() and Time.get_ticks_msec() - start < 90000:
		await get_tree().process_frame
	check(Portraits.pending() == 0, "Fila concluída")


func _photo_changes() -> void:
	# Apenas o índice em memória. Nenhum arquivo na galeria do aparelho.
	var path := out_dir.path_join("teste-sem-arquivo.png")
	var view := Portrait.new().setup({"photo_path":path, "photo_only":true}, 64)
	view.belt = true
	add_child(view)
	check(view._tex == Portraits.SILHOUETTE and not view._belt.visible, "Sem foto e sem placa solta")
	RealPhotos._has[path] = true
	RealPhotos.updates.changed.emit(path)
	await _settle()
	check(view._tex == Portraits.SILHOUETTE, "Arquivo ilegível mantém silhueta")
	var sample := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	sample.fill(Color("bf8456"))
	RealPhotos._img_lock.lock()
	RealPhotos._master[path] = sample
	RealPhotos._versions[path] = 1
	RealPhotos._img_lock.unlock()
	RealPhotos.updates.changed.emit(path)
	await _settle()
	check(view._tex != null and view._tex.has_meta(&"photograph"), "Primeira foto aparece sem reabrir a tela")
	RealPhotos._changed(path)
	check(view._tex == Portraits.SILHOUETTE, "Exclusão restaura a silhueta")
	view.queue_free()
