extends Node
## godot --audio-driver Dummy --script res://tools/design_shots.gd -- --runner=studio_identity_runner --out=/tmp/identidade
## Teste controlado de geometria. Congela doadores, iluminação, expressão,
## pigmentação, manchas, idade, penteado e roupa. Apenas a malha muda.
## O índice usa uma região central em cinza, sem o cabelo e sem as orelhas.
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const Cast := preload("res://scripts/generation/portrait_cast.gd")
const PX := 256
const SIDE := 8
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


## Um lote misto cabe no teto de memória do celular e nada fica preso depois.
func _compact_cache() -> void:
	var previous := Portraits.budget
	Portraits.budget = 48 * 1024 * 1024
	var w := GameWorld.new()
	var keys := []
	for i in 40:
		var spec := _spec(100 + i, i % 2 != 0, false, w)
		spec.temp = true
		keys.append(Portraits.want(spec, 220))
	await _drain()
	_check(Portraits.texture(keys.back()) != null, "Último retrato do lote")
	_check(Portraits._bytes <= Portraits.budget, "Limite do cache móvel")
	print("CACHE · %d bytes no lote" % Portraits._bytes)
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


func _sheet(fem: bool, controlled: bool, output: Image) -> void:
	var sex := "f" if fem else "m"
	var world := GameWorld.new()
	var ref := _recipe(0, fem, true) if controlled else {}
	var shared := Studio.load_pages(fem, ref, PX) if controlled else {}
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.size = Vector2i(SIDE, SIDE if controlled else 2) * PX
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("17191d")
	bg.size = vp.size
	vp.add_child(bg)
	var count := SIDE * (SIDE if controlled else 2)
	for i in count:
		var p := _recipe(i, fem, controlled, world)
		if controlled:
			var values: Dictionary = p.values
			p = ref.duplicate(true)
			p.values = values
		var part := Studio.draw_at(PX, p, shared if controlled else Studio.load_pages(fem, p, PX))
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
	if "--mobile" in OS.get_cmdline_user_args():
		await _compact_cache()
	for controlled in [true, false]:
		var output := Image.create(SIDE * PX, (2 if controlled else 4) * PX, false, Image.FORMAT_RGBA8)
		for fem in [false, true]:
			await _sheet(fem, controlled, output)
		_check(output.save_png(out_dir.path_join("geometria.png" if controlled else "variedade.png")) == OK, "Amostra")
	print("Identidade · %d falhas" % failures)
	get_tree().quit(1 if failures > 0 else 0)
