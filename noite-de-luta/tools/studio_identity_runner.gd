extends Node
## godot --audio-driver Dummy --script res://tools/design_shots.gd -- --runner=studio_identity_runner --out=/tmp/identidade
## Teste controlado de geometria. Congela doadores, iluminação, expressão,
## pigmentação, manchas, idade, penteado e roupa. Apenas a anatomia muda.
## O índice usa uma região central em cinza, sem o cabelo e sem as orelhas.
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const Cast := preload("res://scripts/generation/portrait_cast.gd")
const PX := 256
const SIDE := 8
const CONTROL := ["base", "crown", "hair_cut", "shaved", "clear_fringe", "helix", "roots", "expression",
	"tint_hair", "orbit", "alar", "lips", "tint_base", "tint_eyes", "tint_nose", "tint_lips",
	"bounds", "profile", "beard", "braids", "plait_root", "plait_trim", "collar_lift",
	"throat_color", "pigment", "iris", "hair", "light", "surface", "complexion", "frame",
	"ink", "structure", "garment", "trim", "physique", "healing", "lip_color", "skin_optics", "hues", "brow_tone", "scar_track"]
var out_dir := "/tmp/identidade"
var failures := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error(msg)


func _spec(i: int, fem: bool, controlled: bool, world: GameWorld = null) -> Dictionary:
	var person := 921631 + i * 521 + (39 if fem else 0)
	var f := Fighter.new()
	f.face_seed = person
	f.sex = "f" if fem else "m"
	f.eth = 1 if controlled else i % FaceGen.ETH_COUNT
	f.look = {"dna": VisualIdentity.genome(person), "fem": int(fem)}
	if controlled:
		f.look.merge({"hs": FaceGen.H_SHORT, "bd": 0, "sk": 4, "hc": 1, "ex": 0, "body_kg": 60.0 if fem else 74.0})
	else:
		f.birth_year = world.year() - 28
		Cast.assign(world, f)
		_check(Studio.stored_parts(f.look, fem).x >= 0, "Reserva das peças")
	return Portraits.spec_of(null, f, "realista")


func _recipe(i: int, fem: bool, controlled: bool, world: GameWorld = null) -> Dictionary:
	return Studio.recipe(_spec(i, fem, controlled, world))


func _drain() -> void:
	var start := Time.get_ticks_msec()
	while Portraits.pending() > 0 and Time.get_ticks_msec() - start < 45000:
		await get_tree().process_frame
	_check(Portraits.pending() == 0, "Fim da fila")


func _compact_cache() -> void:
	var previous := Portraits.budget
	Portraits.budget = 48 * 1024 * 1024
	var w := GameWorld.new()
	var keys := []
	for i in 8:
		var spec := _spec(100 + i, i % 2 != 0, false, w)
		spec.temp = true
		keys.append(Portraits.want(spec, 60))
	await _drain()
	for key in keys:
		_check(Portraits.texture(key) != null, "Miniatura da lista mista")
	var total := Portraits._pages.size()
	_check(total >= 4 and total <= 6, "Limite de pranchas durante o lote misto")
	_check(Portraits._bytes + Studio.texture_bytes(total) <= Portraits.budget, "Limite do cache móvel")
	var recent := Portraits._pages.keys().slice(-3)
	var deadline := Time.get_ticks_msec() + Portraits.ATLAS_GRACE_MS + 3000
	while Portraits._pages.size() > 3 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(Portraits._pages.keys() == recent, "Retenção das três últimas ao parar")
	var next := {}
	for i in 120:
		var candidate := _spec(i + 130, i % 2 == 0, false, w)
		var page := int(Studio.recipe(candidate).base.w)
		var path: String = Studio.PAGES[int(i % 2 == 0)][page]
		if not path in recent:
			next = candidate
			break
	_check(not next.is_empty(), "Recarga necessária")
	if not next.is_empty():
		next.temp = true
		var key := Portraits.want(next, 60)
		await _drain()
		_check(Portraits.texture(key) != null and Portraits._pages.size() > 3, "Recarga sob demanda")
	print("CACHE · %d bytes no lote, %d em repouso" % [Studio.texture_bytes(total), Studio.texture_bytes(3)])
	Portraits.budget = previous


## Vetor de luminância centralizado com norma 1. Um ajuste uniforme de
## brilho ou de contraste sozinho não aumenta a distância entre fotos.
func _vector(face: Image) -> PackedFloat32Array:
	var scale := PX * Studio.FRAMING.x
	var w := roundi(0.39 * scale)
	var h := roundi(0.44 * scale)
	var top := roundi(PX * Studio.FRAMING.y + 0.284 * scale)
	var crop := face.get_region(Rect2i((PX - w) / 2, top, w, h))
	crop.resize(24, 27, Image.INTERPOLATE_LANCZOS)
	crop.convert(Image.FORMAT_L8)
	var values := PackedFloat32Array(Array(crop.get_data()))
	var mean := 0.0
	for value in values:
		mean += value
	mean /= values.size()
	var norm := 0.0
	for i in values.size():
		values[i] -= mean
		norm += values[i] * values[i]
	_check(norm > 100.0, "Rosto sem contraste")
	norm = sqrt(maxf(0.001, norm))
	for i in values.size():
		values[i] /= norm
	return values


func _compare(sex: String, samples: Array, unique: int) -> void:
	var nearest := PackedFloat32Array()
	nearest.resize(samples.size())
	nearest.fill(2.0)
	var pair := Vector2i.ZERO
	var minimum := 2.0
	for i in samples.size():
		var a: PackedFloat32Array = samples[i]
		for j in i:
			var b: PackedFloat32Array = samples[j]
			var sum := 0.0
			for k in a.size():
				var d := a[k] - b[k]
				sum += d * d
			var distance := sqrt(sum)
			nearest[i] = minf(nearest[i], distance)
			nearest[j] = minf(nearest[j], distance)
			if distance < minimum:
				minimum = distance
				pair = Vector2i(i, j)
	nearest.sort()
	var hi := samples.size() / 2
	var median := 0.5 * (nearest[hi - 1] + nearest[hi])
	print("GEOMETRIA %s · %d/%d distintas · mínimo %.5f (%d,%d) · mediana do vizinho mais próximo %.5f" % [
		sex, unique, samples.size(), minimum, pair.x, pair.y, median])
	_check(unique == samples.size() and minimum > 0.001, "Repetição · " + sex)


## Mover a mesma prancha por cada entrada do shader não pode mudar o
## retrato. As entradas restantes recebem outra textura para também
## detectar uma leitura da página errada durante a importação parcial.
func _check_pages(fem: bool) -> void:
	var pages := Studio.load_pages(fem)
	var paths: Array = Studio.PAGES[int(fem)]
	_check(pages.size() == 8 and not pages.has(null), "Pranchas disponíveis")
	if pages.size() != 8 or pages.has(null):
		return
	_check(pages[2].resource_path == Studio.TORSO, "Anatomia na posição 2")
	for i in paths.size():
		var tex: Texture2D = pages[i if i < 2 else i + 1]
		var available := i if ResourceLoader.exists(paths[i]) else 1
		_check(tex.resource_path == paths[available], "Prancha %d ou reserva" % i)
		_check(tex.get_size() == Vector2(1254, 1254), "Dimensões da prancha %d" % i)
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.size = Vector2i(PX, PX)
	add_child(vp)
	var recipe := _recipe(0, fem, true)
	var baseline := PackedByteArray()
	for page in 7:
		var layout := pages.duplicate()
		layout.fill(pages[1])
		layout[2] = pages[2]
		layout[page if page < 2 else page + 1] = pages[0]
		for key in ["base", "crown", "orbit", "alar", "lips", "plait_root"]:
			recipe[key].w = float(page)
		var partial := Studio.load_pages(fem, recipe)
		var textures := {}
		for tex: Texture2D in partial:
			textures[tex.resource_path] = true
		_check(textures.size() == 2, "Apenas uma prancha e uma placa para a receita")
		var face := Studio.draw_at(PX, recipe, layout)
		vp.add_child(face)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var pixels := vp.get_texture().get_image().get_data()
		if page == 0:
			baseline = pixels
		else:
			_check(pixels == baseline, "Consulta da prancha %d" % page)
		face.free()
	var w := GameWorld.new()
	for i in 4:
		var mixed := _recipe(i, fem, false, w)
		var subset := Studio.load_pages(fem, mixed)
		var retained := {}
		for tex: Texture2D in subset:
			retained[tex.resource_path] = true
		_check(retained.size() <= 7 and retained.has(Studio.TORSO), "Orçamento de uma receita")
		for which in 2:
			var face := Studio.draw_at(PX, mixed, pages if which == 0 else subset)
			vp.add_child(face)
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var pixels := vp.get_texture().get_image().get_data()
			if which == 0:
				baseline = pixels
			else:
				_check(pixels == baseline, "Subconjunto e galeria usam as mesmas peças")
			face.free()
	vp.queue_free()
	print("PRANCHAS %s · 7 canais · %d texturas declaradas" % ["f" if fem else "m", paths.size()])


func _sheet(fem: bool, controlled: bool, output: Image, page := -1) -> void:
	var sex := "f" if fem else "m"
	var pages := Studio.load_pages(fem)
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.size = Vector2i(SIDE, SIDE if controlled else 2) * PX
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("17191d")
	bg.size = vp.size
	vp.add_child(bg)
	var world := GameWorld.new()
	var ref := _recipe(0, fem, true) if controlled else {}
	if page >= 0:
		# Mesmo recorte central da página nos quatro pontos. Todas as
		# pessoas do grupo recebem também a mesma cobertura do couro.
		var id := int(Studio.sources(fem)[page * 9 + 4])
		var spec := _spec(0, fem, true)
		spec.look[Cast.FIELD] = Studio.pack_parts(Vector4i(id, id, id, id))
		ref = Studio.recipe(spec)
		_check(int(ref.base.w) == page, "Referência da página %d" % page)
		sex += "-%d" % (page + 1)
	var count := SIDE * (SIDE if controlled else 2)
	for i in count:
		var p := _recipe(i, fem, controlled, world)
		if controlled:
			for key in CONTROL:
				if ref.has(key):
					p[key] = ref[key]
		var part := Studio.draw_at(PX, p, pages)
		part.position = Vector2(i % SIDE, i / SIDE) * PX
		vp.add_child(part)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var size := Vector2i(SIDE, 1 if controlled else 2) * PX
	output.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(0, size.y if fem else 0))
	if controlled:
		var samples := []
		var unique := {}
		for i in count:
			var pos := Vector2i(i % SIDE, i / SIDE) * PX
			var v := _vector(img.get_region(Rect2i(pos, Vector2i(PX, PX))))
			samples.append(v)
			unique[hash(v)] = true
		_compare(sex, samples, unique.size())
		_check(img.save_png(out_dir.path_join("grupo-" + sex + ".png")) == OK, "Grade")
	vp.queue_free()
	await get_tree().process_frame


func _ready() -> void:
	AppSettings.portrait_style = "realista"
	for fem in [false, true]:
		await _check_pages(fem)
	if "--mobile" in OS.get_cmdline_user_args():
		await _compact_cache()
	for controlled in [true, false]:
		var output := Image.create(SIDE * PX, (2 if controlled else 4) * PX, false, Image.FORMAT_RGBA8)
		for fem in [false, true]:
			await _sheet(fem, controlled, output)
		_check(output.save_png(out_dir.path_join("geometria.png" if controlled else "variedade.png")) == OK, "Amostra")
	if "--all" in OS.get_cmdline_user_args():
		for page in Studio.sources(false).size() / 9:
			var output := Image.create(SIDE * PX, 2 * PX, false, Image.FORMAT_RGBA8)
			for fem in [false, true]:
				await _sheet(fem, true, output, page)
			_check(output.save_png(out_dir.path_join("geometria-%d.png" % (page + 1))) == OK, "Grupo de controle")
	print("Identidade · %d falhas" % failures)
	get_tree().quit(1 if failures > 0 else 0)
