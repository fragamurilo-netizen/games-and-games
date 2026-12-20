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
	_check(Studio.eligible(f, f.look, true), "Elenco sem foto usa o estúdio")
	_check(Studio.eligible(f, {"ed": 1}, true), "Perfil de fábrica não força a ilustração")
	_check(not Studio.eligible(f, {"drawn_portrait": 1}, true), "Desenho explícito do elenco")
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
	if "--pesos" in OS.get_cmdline_user_args():
		await _weights()
		await _axes(false)
		await _axes(true)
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
	var gaps := 0
	var scale := Studio.FRAMING.x * TILE
	var patch := Vector2i(roundi(scale * 0.41), roundi(scale * 0.46))
	var top := roundi(TILE * Studio.FRAMING.y + scale * 0.21)
	var offset_face := Vector2i((TILE - patch.x) / 2, top)
	var cast := GameWorld.new()
	var count := 8192 if "--amplo" in OS.get_cmdline_user_args() else 2048
	for offset in range(0, count, BATCH):
		var vp := SubViewport.new()
		vp.size = Vector2i(TILE * 8, TILE * 8)
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(vp)
		for n in BATCH:
			var f := _fixture(n + offset, fem)
			f.id = cast.new_id()
			f.division = "F57" if fem else "M77"
			f.birth_year = cast.year() - 28
			preload("res://scripts/generation/portrait_cast.gd").assign(cast, f)
			var spec := Portraits.spec_of(null,f)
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
			if not _continuous(img,origin):
				if gaps < 3:
					var path := "falha-%s-%d.png" % ["f" if fem else "m",offset+n]
					img.get_region(Rect2i(origin, Vector2i(TILE,TILE))).save_png(out_dir.path_join(path))
				gaps += 1
			var face := img.get_region(Rect2i(origin + offset_face, patch))
			_check(face.get_pixel(patch.x / 2, patch.y / 2).a > 0.95, "Rosto ausente")
			exact[hash(face.get_data())] = true
			face.resize(16, 16, Image.INTERPOLATE_BILINEAR)
			face.convert(Image.FORMAT_L8)
			tiny[hash(face.get_data())] = true
		vp.queue_free()
	_check(exact.size() == count and tiny.size() == count, "Repetição")
	_check(gaps == 0, "Lacunas visíveis entre a testa e o pescoço")
	print("Continuidade do retrato · ",count," amostras, ",gaps," com lacunas")
	print("%s: %d renderizações em %d ms, %d contornos, %d combinações de fontes, %d imagens diferentes e %d distintas a 16x16 em cinza" % [
		"Feminino" if fem else "Masculino", count, Time.get_ticks_msec() - start,
		types.size(), combinations.size(), exact.size(), tiny.size()])


## Verifica o interior da silhueta. A região de teste afunila na
## altura do queixo para não contar o fundo ao lado do pescoço.
func _continuous(img: Image, origin: Vector2i) -> bool:
	var zoom := Studio.FRAMING.x
	var margin := Studio.FRAMING.y * TILE
	# Comparar em coordenadas anatômicas. A partir do queixo o fundo
	# encosta no pescoço. Testar cada pixel, até a base do tórax.
	for y in range(roundi(margin + zoom * 21), TILE):
		var level := (y + 0.5 - margin) / zoom
		var span := floori(zoom * (10 if level < 55 else (7 if level < 65 else 4)))
		if level > 93:
			span = 12
		for x in range(-span,span+1):
			if img.get_pixel(origin.x+TILE/2+x,origin.y+y).a < .83:
				return false
	return true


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

## O mesmo rosto é mantido em quatro categorias de cada vez.
## As oito categorias masculinas e quatro femininas vêm do catálogo.
func _weights() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1408, 1552)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("101217")
	bg.size = vp.size
	vp.add_child(bg)
	var divisions := ["M57","M61","M66","M70","M77","M84","M93","M120","F52","F57","F61","F66"]
	for row in 4:
		var fem := row >= 2
		var first := Vector4.ZERO
		var base_width := 0.0
		for col in 4:
			var f := _fixture([15,7,6,9][row], fem)
			f.division = divisions[mini(2,row) * 4 + col]
			var d := DataDB.division(f.division)
			f.look.wt = d.wt
			f.look.body_kg = float(d.limit_kg) + 4.0
			var spec := Portraits.spec_of(null, f)
			var shape := Studio.recipe(spec)
			if col == 0:
				first = shape.base
				base_width = shape.neck_profile.y
			else:
				_check(first == shape.base, "O peso não troca a pessoa")
			if col == 3:
				var delta: float = 100.0 * (shape.neck_profile.y / base_width - 1.0)
				_check(delta > 0, "Resposta ao peso")
				print("Linha %d, pescoço %+.2f%% da primeira à quarta coluna" % [row+1,delta])
			var p := Portrait.new().setup(spec,332)
			var pos := Vector2(10 + col * 352, 8 + row * 388)
			p.position = pos
			p.size = Vector2.ONE * 332
			vp.add_child(p)
			var label := Label.new()
			label.text = "%s  ·  %s kg" % [String(d.name).to_upper(), ("%.1f" % d.limit_kg).replace(".",",")]
			label.position = pos + Vector2(0,334)
			label.size = Vector2(332,42)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override(&"font_size",18)
			label.add_theme_color_override(&"font_color",Color("eceff5"))
			vp.add_child(label)
	var start := Time.get_ticks_msec()
	while Portraits.pending() and Time.get_ticks_msec() - start < 90000:
		await get_tree().process_frame
	_check(Portraits.pending() == 0, "Fila das categorias")
	await get_tree().create_timer(0.30).timeout
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_check(vp.get_texture().get_image().save_png(out_dir.path_join("categorias.png")) == OK, "Grade das categorias")
	vp.queue_free()

## Verifica a ação isolada de cada eixo renderizando a mesma pessoa três
## vezes por eixo. Não extrapola a contagem para combinações não testadas.
func _axes(fem: bool) -> void:
	var axes := ["width","length","jaw","chin","cheek","eyes","spacing","lid","nose","bridge","tip",
		"mouth","lips","asym","slant","brow","brow_gap","orbit","ears","volume","density","neck",
		"neck_width","shoulders","slope","cuts"]
	if not fem:
		axes.append("growth")
	var vp := SubViewport.new()
	const PX := 160
	vp.size = Vector2i(PX * 9, PX * 9)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var pages := Studio.load_pages(fem)
	var spec := Portraits.spec_of(null,_fixture(1 if not fem else 6, fem))
	for i in axes.size():
		for j in 3:
			spec.look["an_" + axes[i]] = (j - 1) * 0.95
			var part := Studio.draw_at(PX, Studio.recipe(spec), pages)
			spec.look.erase("an_" + axes[i])
			part.position = Vector2(3 * (i % 3) + j, i / 3) * PX
			vp.add_child(part)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var effective := 0
	for i in axes.size():
		var hashes := {}
		for j in 3:
			var p := Vector2i(3 * (i % 3) + j, i / 3) * PX
			var tile := img.get_region(Rect2i(p,Vector2i.ONE * PX))
			tile.resize(48,48,Image.INTERPOLATE_LANCZOS)
			tile.convert(Image.FORMAT_L8)
			hashes[hash(tile.get_data())] = true
		if hashes.size() == 3:
			effective += 1
		else:
			print("Sem diferença em ", axes[i])
	print("%s, %d/%d eixos mudaram a miniatura de 48px nos três níveis" % ["Feminino" if fem else "Masculino",effective,axes.size()])
	_check(effective >= 24,"Variação em menos de 24 eixos")
	vp.queue_free()
