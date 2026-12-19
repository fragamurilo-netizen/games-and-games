extends Node
## Exercita a fila real e verifica imagens de milhares de atletas, sem
## armazenar o lote. Executar com renderizador, em pasta de dados de teste.
## godot --script res://tools/design_shots.gd -- --runner=studio_portrait_runner --out=/tmp/retratos --lote

const Studio := preload("res://scripts/generation/studio_portrait.gd")
const BATCH := 64
const TILE := 96
var out_dir := "/tmp/retratos"
var failures := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		if failures < 8:
			push_error(msg)


func _fixture(i: int, fem: bool) -> Fighter:
	var f := Fighter.new()
	f.face_seed = 912753 + i * 119
	f.first = "Atleta"
	f.last = "Teste%d" % i
	f.sex = "f" if fem else "m"
	f.eth = i % FaceGen.ETH_COUNT
	f.look = {"dna": VisualIdentity.genome(f.face_seed)}
	if fem:
		f.look.fem = 1
	return f


func _contracts() -> void:
	var f := _fixture(1, false)
	var spec := Portraits.spec_of(null, f)
	_check(spec.get("procedural", false), "Fictício sem foto")
	_check(not Studio.eligible(f, f.look, true), "Atleta real")
	_check(not Studio.eligible(f, {"geo": {}}, false), "Geometria medida")
	_check(not Studio.eligible(f, {"scan": {}}, false), "Rosto escaneado")
	_check(not Studio.eligible(f, {"ed": 1}, false), "Rosto do editor")
	f.look0 = f.look.duplicate(true)
	f.look.ed = 1
	f.look.sh_d = 7
	_check(Studio.eligible(f, f.look, false), "Troca de roupa")
	f.look.hs = 7
	_check(not Studio.eligible(f, f.look, false), "Penteado editado")
	var alt := spec.duplicate(true)
	alt.erase("procedural")
	_check(Portraits.key_of(spec, 2) != Portraits.key_of(alt, 2), "Cache de desenho")
	var first := Studio.recipe(spec)
	_check(first == Studio.recipe(spec.duplicate(true)), "Determinismo")
	var mature := spec.duplicate(true)
	mature.age = 47
	var old := Studio.recipe(mature)
	_check(first.base == old.base and first.orbit == old.orbit and first.light != old.light, "Mesma identidade ao envelhecer")
	var mark := spec.duplicate(true)
	mark.recovery = Vector3i(2, 1, -1)
	var healing := Studio.recipe(mark)
	_check(first.alar == healing.alar and first.healing != healing.healing, "Recuperação")
	for axis in ["width", "jaw", "eyes", "nose", "mouth", "neck"]:
		var edited := spec.duplicate(true)
		edited.look["an_" + axis] = 0.42
		_check(first != Studio.recipe(edited), "Resposta ao genoma " + axis)


func _ready() -> void:
	_contracts()
	await _gallery()
	if "--editor" in OS.get_cmdline_user_args():
		await _editor()
	if "--lote" in OS.get_cmdline_user_args():
		for fem in [false, true]:
			await _stress(fem)
	print("Verificações de retrato, falhas %d" % failures)
	get_tree().quit(1 if failures > 0 else 0)


func _gallery() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1280)
	viewport.transparent_bg = false
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var bg := ColorRect.new()
	bg.color = Color("101114")
	bg.size = viewport.size
	viewport.add_child(bg)
	var before := Time.get_ticks_msec()
	var all: Array = []
	# A prancha mostra o alcance dos contornos. O lote abaixo usa todas
	# as sementes consecutivas, inclusive quem compartilha um contorno.
	var types := {}
	var pick := 0
	for i in 24:
		var spec := {}
		var fem := i >= 12
		var shape := Vector4.ZERO
		for attempt in 128:
			spec = Portraits.spec_of(null, _fixture(pick, fem))
			pick += 1
			shape = Studio.recipe(spec).base
			if not types.has(shape):
				break
		types[shape] = true
		var p := Portrait.new()
		p.size = Vector2(312, 312)
		p.position = Vector2(4 + (i % 6) * 320, 4 + (i / 6) * 320)
		viewport.add_child(p)
		p.setup(spec, 312)
		all.append(p)
	while Portraits.pending() and Time.get_ticks_msec() - before < 90000:
		await get_tree().process_frame
	print("24 solicitações em %d ms, renderizadas %d, lidas %d" % [Time.get_ticks_msec() - before, Portraits.made, Portraits.loaded])
	_check(Portraits.pending() == 0, "Retratos pendentes")
	for p: Portrait in all:
		_check(p._tex != null and not p._tex.has_meta(&"photograph"), "Retrato sintético não é foto oficial")
	await get_tree().create_timer(0.25).timeout
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var file := out_dir.path_join("retratos.png")
	_check(viewport.get_texture().get_image().save_png(file) == OK, "Salvar galeria")
	viewport.queue_free()


## A comparação descarta a moldura e os ombros. Além dos pixels originais
## verifica se os rostos ainda diferem reduzidos a apenas 16x16 em cinza.
func _stress(fem: bool) -> void:
	var pages := Studio.load_pages(fem)
	var start := Time.get_ticks_msec()
	var exact := {}
	var tiny := {}
	var types := {}
	var combinations := {}
	var count := 8192 if "--amplo" in OS.get_cmdline_user_args() else 2048
	for offset in range(0, count, BATCH):
		var vp := SubViewport.new()
		vp.size = Vector2i(TILE * 8, TILE * 8)
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(vp)
		for n in BATCH:
			var spec := Portraits.spec_of(null, _fixture(n + offset, fem))
			var recipe := Studio.recipe(spec)
			_check(spec.get("procedural", false) and bool(spec.look.get("fem", 0)) == fem, "Sexo")
			types[recipe.base] = true
			combinations[[recipe.base, recipe.crown, recipe.orbit, recipe.alar, recipe.lips]] = true
			var part := Studio.draw_at(TILE, recipe, pages)
			part.position = Vector2(n % 8, n / 8) * TILE
			vp.add_child(part)
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		if offset == 0:
			img.save_png(out_dir.path_join("amostra-f.png" if fem else "amostra-m.png"))
		for n in BATCH:
			var origin := Vector2i(n % 8, n / 8) * TILE
			var face := img.get_region(Rect2i(origin + Vector2i(28, 20), Vector2i(40, 44)))
			_check(face.get_pixel(20, 20).a > 0.95, "Rosto ausente")
			exact[hash(face.get_data())] = true
			face.resize(16, 16, Image.INTERPOLATE_BILINEAR)
			face.convert(Image.FORMAT_L8)
			tiny[hash(face.get_data())] = true
		vp.queue_free()
	_check(exact.size() == count and tiny.size() == count, "Repetição")
	print("%s: %d renderizações em %d ms, %d contornos, %d combinações de fontes, %d imagens diferentes e %d distintas a 16x16 em cinza" % [
		"Feminino" if fem else "Masculino", count, Time.get_ticks_msec() - start,
		types.size(), combinations.size(), exact.size(), tiny.size()])


func _editor() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for frame in 8:
		await get_tree().process_frame
	var w: GameWorld = preload("res://tools/career_editor_probe.gd").scene_world()
	GameManager.world = w
	Tutorial.skip(w)
	var f := w.fighter(w.bouts.values()[0].a)
	var sample := Fighter.from_dict(f.to_dict().duplicate(true))
	var expected := Portraits.key_of(Portraits.spec_of(w, sample), 2)
	UIManager.goto("settings")
	UIManager.push("look", {"id": f.id, "sample": sample, "tab": "rosto"})
	var page: Variant = UIManager.current()
	page._set_view("todos")
	for step in 4:
		page._update_preview()
		var begin := Time.get_ticks_msec()
		while Portraits.pending() > 0 and Time.get_ticks_msec() - begin < 30000:
			await get_tree().process_frame
		await get_tree().create_timer(0.35).timeout
		await RenderingServer.frame_post_draw
		var pic: Portrait = page._media_face
		_check(pic.visible == (step != 2), "Modo do editor %d" % step)
		if pic.visible:
			var key := Portraits.key_of(Portraits.spec_of(w, sample), 2)
			_check(pic._key == key and pic._tex != null, "Identidade da ficha no editor")
			_check((key == expected) == (step == 0), "Alteração de proporção")
		var file := out_dir.path_join("editor-%d.png" % step)
		_check(get_viewport().get_texture().get_image().save_png(file) == OK, "Captura do editor")
		match step:
			0: page._put("an_width", -0.96)
			1: page._put("fs", 12)
			2: page._undo_last()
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
