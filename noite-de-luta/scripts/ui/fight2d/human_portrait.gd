class_name HumanPortrait
extends RefCounted
## A cabeça 3D a partir do retrato que o jogo já mostra: a foto baixada do atleta real ou o retrato
## realista do atleta gerado. Do retrato saem a pele aberta em volta do rosto, a barba e a linha do
## cabelo, a silhueta do cabelo em volta do crânio e a cor dele ponto a ponto. O retrato realista
## também dá a forma do rosto, porque a malha dele tem os mesmos pontos do molde 3D.
## Tudo no aparelho. Nada daqui entra no save nem no APK.

## Mapa da pele, no desdobramento de `face_uv`.
const W := 320
const H := 448
const LW := 40
const LH := 56
## Mapa do cabelo, no plano da frente do molde: z de -HZ a HZ, y de HY0 (topo) a HY1.
const HW := 192
const HH := 224
const HZ := 1.9
const HY0 := 9.75
const HY1 := 5.3
## Contorno do cabelo em volta do crânio: ângulos de -RIM_A a RIM_A a partir do topo.
const RIM := 65
const RIM_A := 2.4
const RIM_Y := 7.35
const RIM_MAX := 1.1
## Quanto da luz larga do estúdio sai da pele.
const EVEN := 0.86
## Do plano do retrato realista (1024) para o molde (dm); ajuste com erro médio de 0,02 dm.
const CANON_Z := Vector2(0.0029582, -1.4973)
const CANON_Y := Vector2(-0.0029154, 8.45805)
## Perspectiva da foto: quanto o alto da cabeça parece menor por estar mais longe.
const DEEP := 1.04
const KEEP := 12
const PhotoHair := preload("res://scripts/ui/fight2d/photo_hair.gd")
const PUPILS := [468, 473]

static var _lock := Mutex.new()
static var _packs := {}
static var _skull := PackedFloat32Array()


static func pack(key: String) -> Dictionary:
	if key == "":
		return {}
	_lock.lock()
	var p: Dictionary = _packs.get(key, {})
	_lock.unlock()
	return p


## Guarda na memória. As imagens viram textura aqui, na linha principal.
static func store(key: String, p: Dictionary) -> void:
	for map: String in MAPS:
		if p.get(map) is Image:
			p[map] = ImageTexture.create_from_image(p[map])
	_lock.lock()
	if not _packs.has(key) and _packs.size() >= KEEP:
		_packs.erase(_packs.keys()[0])
	_packs[key] = p
	_lock.unlock()


# --- No jogo -------------------------------------------------------------------------------------

## Suba quando a leitura mudar: os arquivos guardados no aparelho são refeitos.
const VERSION := 22
const MAPS := ["mapa", "pelo", "cor_fios", "fino"]
const STUDIO_PX := 640

static var _queue: Array[Dictionary] = []
static var _running := false
static var _missed := {}


## O retrato deste atleta serve para o boneco? Quem o jogador editou, a reprise com visual antigo e o
## modo de retrato desenhado seguem a ficha.
static func allowed(f: Fighter, w: GameWorld) -> bool:
	if f == null or w == null or not f.replay_look.is_empty() or f.look.has("bx_div") or int(f.look.get("rosto", 0)) == FaceDesign.DRAWN:
		return false
	if RealPhotos.real_identity(f, w):
		return RealPhotos.eligible(f, w) and (f.look0.get("portrait_keys", []) as Array).is_empty()
	return AppSettings.portrait_style != "2d" and not RealPhotos.show_photo(f, w)


## Dá para ler agora? O atleta real precisa da foto no aparelho ou das medidas dele (`HumanLikeness`).
static func usable(f: Fighter, w: GameWorld) -> bool:
	return allowed(f, w) and (not RealPhotos.eligible(f, w) or RealPhotos.has_photo(f, w) or HumanLikeness.has(RealPhotos.slug_of(f)))


## O pacote guardado não vale mais: a foto chegou ou saiu depois dele.
static func _stale(p: Dictionary, f: Fighter, w: GameWorld) -> bool:
	return RealPhotos.eligible(f, w) and p.has("sem_foto") == RealPhotos.has_photo(f, w)


## Deixa o retrato pronto para `Rig2D.from_fighter`. Volta true se ele já está na memória ou no
## aparelho. Senão entra na fila, uma leitura por vez em segundo plano, e `then` é chamado no fim.
static func ensure(f: Fighter, w: GameWorld, then := Callable()) -> bool:
	if DisplayServer.get_name() == "headless" or not usable(f, w):
		return false
	if at_hand(f, w):
		return true
	var key := key_of(f, w)
	if _missed.has(key):
		return false
	for job in _queue:
		if job.key == key:
			job.then.append(then)
			return false
	var job := {"key": key, "then": [then], "fem": f.is_female(), "real": RealPhotos.eligible(f, w)}
	if job.real:
		job["path"] = RealPhotos.path_of(f) if RealPhotos.has_photo(f, w) else ""
		var rig := Rig2D.from_fighter(w, f, 1.0)
		job["shaven"] = rig.beard_kind <= HairShape.BD_STUBBLE
		job["careca"] = rig.bald
	else:
		job["spec"] = load("res://scripts/autoload/portraits.gd").spec_of(w, f)
		job["corte"] = int(Rig2D.from_fighter(w, f, 1.0).face.get("style", 0))
		job["barbado"] = PhotoHair.bearded(f)
		job["careca"] = PhotoHair.cut(f) == "careca"
		job["cacho"] = PhotoHair.cut(f).begins_with("cacho") or PhotoHair.cut(f) == "afro"
		job["cor"] = String(PhotoHair.person(f).get("cor", ""))
	_queue.append(job)
	_next()
	return false


## Já lido, na memória ou no aparelho? Não põe ninguém na fila.
static func at_hand(f: Fighter, w: GameWorld) -> bool:
	var key := key_of(f, w)
	if not pack(key).is_empty() and not pack(key).has(SKETCH) and not _stale(pack(key), f, w):
		return true
	var kept := _open_file(key, f, w)
	if kept.is_empty():
		return false
	store(key, kept)
	return true


## A leitura desta chave está na fila ou andando.
static func reading(key: String) -> bool:
	return _queue.any(func(job: Dictionary) -> bool: return job.key == key)


# --- Esboço ----------------------------------------------------------------------------------------

## No criador de personagem a régua anda mais rápido que a leitura do retrato. O pacote já lido serve de molde: a pele é a
## mesma, e a forma, o tom e o fio acompanham a ficha nova. Fica só na memória, um por vez, até a leitura de verdade.
const SKETCH := "esboco"
## O que a leitura diz do cabelo e da barba. Trocado o corte, vale o da ficha enquanto o retrato novo não chega.
const OF_HAIR := ["camadas", "fio_claro", "fio_foto", "cor_fios", "cabelo", "casco", "franja"]
const OF_BEARD := ["camadas", "barba", "barba_clara", "barba_queda", "barba_vista", "dourada"]
static var _sketched := ""


## `from` é um pacote lido; `tone`, quanto o tom novo da pele é do antigo. Pode rodar fora da linha principal.
static func sketch(key: String, from: Dictionary, spec: Dictionary, tone := Vector3.ONE, cut := false, shave := false) -> void:
	if from.is_empty():
		return
	var p := from.duplicate()
	var studio: Script = load("res://scripts/generation/studio_portrait.gd")
	var recipe: Dictionary = studio.recipe(spec)
	if not recipe.is_empty():
		var still := recipe.duplicate()
		still["pose"] = Vector2.ZERO
		p["forma"] = shape_of(still)
		p["pontos"] = ruled(studio.ruler_mesh(recipe, studio.mesh_of(recipe)))
	if tone != Vector3.ONE and p.get("tom") is Color:
		p["tom"] = Color(p.tom.r * tone.x, p.tom.g * tone.y, p.tom.b * tone.z)
		p["ganho"] = tone * (p.get("ganho", Vector3.ONE) as Vector3)
	for k: String in (OF_HAIR if cut else []) + (OF_BEARD if shave else []):
		p.erase(k)
	p[SKETCH] = true
	_lock.lock()
	if _sketched != key and (_packs.get(_sketched, {}) as Dictionary).has(SKETCH):
		_packs.erase(_sketched)
	_sketched = key
	_packs[key] = p
	_lock.unlock()


## Números das tarefas no WorkerThreadPool. Toda tarefa precisa ser recolhida: as que ficavam soltas
## faziam o jogo abortar ao fechar.
static var _tasks: Array[int] = []


static func _task(work: Callable, label: String) -> void:
	for tid: int in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_tasks.erase(tid)
	_tasks.append(WorkerThreadPool.add_task(work, false, label))


## Espera o que ainda está sendo montado em outra thread. Chamado ao fechar o jogo (`Portraits._exit_tree`).
static func drain() -> void:
	for tid: int in _tasks:
		preload("res://scripts/core/back_tasks.gd").settle(tid)
	_tasks.clear()


static func _next() -> void:
	if _running or _queue.is_empty():
		return
	_running = true
	_task(_work.bind(_queue[0]), "retrato 3D")


static func _work(job: Dictionary) -> void:
	if job.real:
		if job.path == "":
			_finish.call_deferred(job, HumanLikeness.build(job.key, null, null))
			return
		var photo := RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(job.path))
		# A foto oficial já medida vira pele sem a luz do estúdio. Outra foto segue a leitura de sempre.
		var sheet := HumanLikeness.lay(photo, job.key)
		if not sheet.is_empty():
			HumanLikeness.draw.call_deferred(sheet, _cleaned.bind(job, photo))
			return
		var seen := read(photo, PackedVector2Array(), job.fem, job.key, {"sem_barba": job.shaven, "careca": job.careca})
		_level(seen, 0.0, 0.0)
		_finish.call_deferred(job, seen)
		return
	# A receita e as páginas do retrato realista podem ser abertas fora da linha principal; o desenho não.
	var studio: Script = load("res://scripts/generation/studio_portrait.gd")
	var recipe: Dictionary = studio.recipe(job.spec)
	if recipe.is_empty():
		_finish.call_deferred(job, {})
		return
	recipe["ink_mask"] = studio.ink_for(recipe)
	recipe["mesh"] = studio.mesh_of(recipe)
	_draw.call_deferred(job, recipe, studio.load_pages(job.fem, recipe, STUDIO_PX))


static func _cleaned(img: Image, job: Dictionary, photo: Image) -> void:
	_task(func() -> void: _finish.call_deferred(job, HumanLikeness.build(job.key, img, photo)), "retrato 3D")


static func _draw(job: Dictionary, recipe: Dictionary, pages: Dictionary) -> void:
	# O retrato que ficou pronto com o jogo já fechando não tem mais janela onde se desenhar.
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var studio: Script = load("res://scripts/generation/studio_portrait.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i.ONE * STUDIO_PX
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	tree.root.add_child(vp)
	vp.add_child(studio.draw_at(STUDIO_PX, recipe, pages))
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	_task(_read_drawn.bind(job, recipe, img), "retrato 3D")


static func _read_drawn(job: Dictionary, recipe: Dictionary, img: Image) -> void:
	var studio: Script = load("res://scripts/generation/studio_portrait.gd")
	var even: PackedVector2Array = studio.ruler_mesh(recipe, recipe.mesh)
	var out := read(img, studio_points(even, studio.FRAMING, STUDIO_PX), job.fem, "", {"sem_barba": not job.barbado, "careca": job.careca,
			"claro": PhotoHair.NAMED.has(job.cor) and job.cor != "gray", "cacho": job.cacho,
			"malha": studio_mesh(even, studio.FRAMING, STUDIO_PX), "olhar": studio_points(recipe.mesh, studio.FRAMING, STUDIO_PX)})
	if not out.is_empty():
		var still := recipe.duplicate()
		still["pose"] = Vector2.ZERO
		out["corte"] = job.corte
		out["barbado"] = float(job.barbado)
		out["careca"] = float(job.careca)
		if out.has("fio_claro"):
			out["fio_claro"] = PhotoHair.true_tone(out.fio_claro, job.cor)
		out["forma"] = shape_of(still)
		out["pontos"] = ruled(even)
		_level(out, out.barbado, out.careca)
	_finish.call_deferred(job, out)


## Ganho largo que iguala a pele do mapa do rosto: a barba feita sai amarela na foto e o reflexo da testa sai cinza,
## e na luz da arena os dois viravam mancha. Sai a cor larga que foge do tom do atleta; ruga, pinta, lábio, fio e
## sombra pequena ficam.
## Em quem tem barba, o dourado e o escuro da mandíbula são fio: ali o mapa fica como a foto mostra.
## Na cabeça raspada o alto da testa vai quase todo para o tom: o brilho do estúdio ali desenhava um T cinza.
static func _level(out: Dictionary, bearded: float, shaved: float) -> void:
	if not out.has("mapa"):
		return
	var map: Image = out.mapa
	map.clear_mipmaps()
	var img := map.duplicate() as Image
	# O fio guardado fora do recorte da pele não entra na média: escurecia a borda e abria uma faixa clara na raiz.
	img.premultiply_alpha()
	img.resize(LW, LH, Image.INTERPOLATE_BILINEAR if img.get_width() < LW * 2 else Image.INTERPOLATE_LANCZOS)
	var goal := Vector3(out.tom.r, out.tom.g, out.tom.b)
	var tl := maxf(0.03, goal.dot(Vector3(0.3, 0.6, 0.1)))
	var gain := PackedFloat32Array()
	gain.resize(LW * LH * 3)
	gain.fill(1.0)
	for y in LH:
		var v := (y + 0.5) / LH
		for x in LW:
			var c := img.get_pixel(x, y)
			if c.a < 0.08:
				continue
			var side := absf((x + 0.5) / LW - 0.5)
			var own := Vector3(maxf(c.r / c.a, 0.02), maxf(c.g / c.a, 0.02), maxf(c.b / c.a, 0.02))
			var l := own.dot(Vector3(0.3, 0.6, 0.1))
			var lip := smoothstep(0.075, 0.060, side) * smoothstep(0.685, 0.70, v) * smoothstep(0.795, 0.78, v)
			var eye := smoothstep(0.38, 0.41, v) * smoothstep(0.53, 0.50, v) * smoothstep(0.02, 0.05, side)
			# Matiz: para o tom da pele, com a claridade que já estava lá.
			var fur := bearded * maxf(smoothstep(0.63, 0.69, v), smoothstep(0.52, 0.58, v) * smoothstep(0.07, 0.11, side))
			var dome := shaved * smoothstep(0.35, 0.28, v)
			var pull := lerpf(0.72, 0.97, dome) * (1.0 - 0.55 * lip) * (1.0 - 0.7 * eye) * (1.0 - 0.9 * fur) * c.a
			# Claridade: só o que passa do tom na testa, e um pouco do claro largo no resto.
			var lift := clampf(tl / l, 0.72, 1.12)
			lift = lerpf(lift, clampf(tl / l, 0.5, 1.5), dome)
			var level := lerpf(1.0, lift, (lerpf(0.75, 0.96, dome) if v < 0.38 else 0.35) * (1.0 - lip) * (1.0 - eye) * (1.0 - fur) * c.a)
			for k in 3:
				gain[(y * LW + x) * 3 + k] = lerpf(1.0, goal[k] / tl * l / own[k], pull) * level
	var wide := Image.create_from_data(LW, LH, false, Image.FORMAT_RGBF, gain.to_byte_array())
	wide.resize(map.get_width(), map.get_height(), Image.INTERPOLATE_BILINEAR)
	var k := wide.get_data().to_float32_array()
	var px := map.get_data()
	for i in map.get_width() * map.get_height():
		for c in 3:
			px[i * 4 + c] = mini(255, int(px[i * 4 + c] * k[i * 3 + c] + 0.5))
	map.set_data(map.get_width(), map.get_height(), false, Image.FORMAT_RGBA8, px)
	map.generate_mipmaps()


static func _finish(job: Dictionary, p: Dictionary) -> void:
	_queue.erase(job)
	_running = false
	if p.has("mapa"):
		_save_file(job.key, p)
		store(job.key, p)
		for then: Callable in job.then:
			if then.is_valid():
				then.call()
	else:
		_missed[job.key] = true
	_next()


static func _file(key: String) -> String:
	return HumanPhoto.DIR.path_join("%s~retrato%d.bin" % [key, VERSION])


static func _save_file(key: String, p: Dictionary) -> void:
	var out := p.duplicate()
	for map: String in MAPS:
		if out.get(map) is Image:
			var img := (out[map] as Image).duplicate() as Image
			img.clear_mipmaps()
			out[map] = [img.get_width(), img.get_height(), img.get_format(), img.get_data().compress(FileAccess.COMPRESSION_ZSTD), img.get_data().size()]
	DirAccess.make_dir_recursive_absolute(HumanPhoto.DIR)
	var file := FileAccess.open(_file(key), FileAccess.WRITE)
	if file != null:
		file.store_buffer(var_to_bytes(out))


static func _open_file(key: String, f: Fighter, w: GameWorld) -> Dictionary:
	var path := _file(key)
	if not FileAccess.file_exists(path):
		return {}
	# Uma foto trocada depois invalida a leitura.
	if RealPhotos.has_photo(f, w) and FileAccess.get_modified_time(RealPhotos.path_of(f)) > FileAccess.get_modified_time(path):
		return {}
	var got: Variant = bytes_to_var(FileAccess.get_file_as_bytes(path))
	if not (got is Dictionary) or not (got as Dictionary).has("mapa") or _stale(got, f, w):
		return {}
	for map: String in MAPS:
		var raw: Variant = got.get(map)
		if raw is Array and (raw as Array).size() == 5:
			var img := Image.create_from_data(raw[0], raw[1], false, raw[2], (raw[3] as PackedByteArray).decompress(raw[4], FileAccess.COMPRESSION_ZSTD))
			img.generate_mipmaps()
			got[map] = img
	return got


## Lê um retrato. `pts` são os 60 pontos do FacePoints na imagem; sem eles, o detector procura.
## `slug` é o atleta real medido nas fotos: o contorno do rosto vem da medida, porque a barba esconde o
## queixo do detector. `about` é o que já se sabe da pessoa: "sem_barba"; "careca" (o escuro da têmpora é sombra e o
## mapa vale até o alto); "claro" (a barba quase da cor da pele também conta); "cacho" (metade do cabelo é sombra).
static func read(src: Image, pts := PackedVector2Array(), female := false, slug := "", about := {}) -> Dictionary:
	if src == null or src.is_empty():
		return {}
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	# O detector lê a imagem sobre um fundo liso, como nas fotos com que foi treinado.
	var flat := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	flat.fill(Color("#8b8f96"))
	flat.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	if pts.size() != FacePoints.COUNT:
		var faces := FaceFinder.find(flat, 0.2)
		if faces.is_empty():
			return {}
		pts = FacePoints.fit(flat, faces[0].rect)
		if pts.size() != FacePoints.COUNT or absf(FacePoints.turn(pts)) > HumanPhoto.MAX_TURN:
			return {}
	pts = _measured_jaw(pts, slug)
	var field := _field(flat, img, pts)
	if field.is_empty():
		return {}
	var out := {"camadas": field.camadas}
	out.merge(_skin(flat, img, pts, field, female, slug == "", about))
	if out.has("mapa"):
		_look(img, about.get("olhar", pts), out)
		_hair(flat, img, pts, field, out)
		if slug != "":
			_neck(img, pts, field, out)
	return out


## Troca o contorno (testa, mandíbula e queixo) pelo do rosto medido, encaixado pelos olhos, nariz e boca.
static func _measured_jaw(pts: PackedVector2Array, slug: String) -> PackedVector2Array:
	var off := HumanScan.offsets(slug)
	if off.is_empty():
		return pts
	var at: PackedVector3Array = HumanScan._load_mesh().at
	var ids := []
	var cm := Vector2.ZERO
	var cp := Vector2.ZERO
	for id: int in FacePoints.I:
		if id < 468 and int(FacePoints.I[id]) >= 28 and int(FacePoints.I[id]) < 50:
			ids.append(id)
	var own := func(id: int) -> Vector2:
		var p := at[id] + off[id]
		return Vector2(-p.z, -p.y)
	for id: int in ids:
		cm += own.call(id)
		cp += pts[FacePoints.I[id]]
	cm /= ids.size()
	cp /= ids.size()
	var re := 0.0
	var im := 0.0
	var n := 0.0
	for id: int in ids:
		var a: Vector2 = own.call(id) - cm
		var b := pts[FacePoints.I[id]] - cp
		re += a.dot(b)
		im += a.cross(b)
		n += a.length_squared()
	var out := pts.duplicate()
	for id: int in FacePoints.I:
		var k: int = FacePoints.I[id]
		if id >= 468 or (k >= 18 and k < 50):
			continue
		var a: Vector2 = own.call(id) - cm
		var there := cp + Vector2(a.x * re - a.y * im, a.x * im + a.y * re) / n
		# Bigode cheio engana o detector na boca: longe demais da medida, vale a medida.
		var near := smoothstep(0.10, 0.04, there.distance_to(pts[k]) / pts[FacePoints.I[468]].distance_to(pts[FacePoints.I[473]])) if k >= 50 else 0.0
		out[k] = there.lerp(pts[k], near)
	return out


## A grade de camadas da foto com o cabelo revisto: o recorte do retrato já separa o fundo, então o
## que está acima da testa e não tem a cor da pele é cabelo, mesmo tingido ou raspado.
static func _field(flat: Image, img: Image, pts: PackedVector2Array) -> Dictionary:
	var g := PhotoLayers._read(flat, pts)
	if g.is_empty():
		return {}
	var prob := PhotoLayers._classify(g.L, g.inside, g.skin, g.bg)
	var n := PhotoLayers.NU * PhotoLayers.NV
	var hair := PackedFloat32Array()
	hair.resize(n)
	var size := img.get_size()
	var solid := img.get_pixel(1, 1).a > 0.5
	var skin: Vector3 = g.skin
	for j in PhotoLayers.NV:
		var v := PhotoLayers.V0 + PhotoLayers.STEP * j
		for i in PhotoLayers.NU:
			var u := PhotoLayers.U0 + PhotoLayers.STEP * i
			var at := j * PhotoLayers.NU + i
			var o := at * PhotoLayers.NC
			var h := prob[o + 1]
			if not solid:
				var p := (g.o as Vector2) + Vector2(u, v).rotated(g.ang) * float(g.iod)
				var a := 0.0
				if p.x >= 0.0 and p.y >= 0.0 and p.x < size.x and p.y < size.y:
					a = img.get_pixelv(Vector2i(p)).a
				var d: Vector3 = g.L[at] - skin
				var other := smoothstep(13.0, 25.0, maxf(0.0, -d.x) + Vector2(d.y, d.z).length())
				# Entre a sobrancelha e a raiz o recorte não ajuda: vale só o que a rede disse.
				var zone := smoothstep(-0.95, -1.2, v) if absf(u) < 1.15 else smoothstep(-0.3, -0.6, v)
				h = maxf(h, other * zone)
				# Descolorido e loiro são claros como a pele, só que quase sem cor.
				var faded := Vector2(skin.y, skin.z).length() - Vector2(g.L[at].y, g.L[at].z).length()
				var pale := smoothstep(8.0, 14.0, faded) if d.x > -6.0 else 0.0
				h = maxf(h, pale * smoothstep(-1.12, -1.28, v)) * smoothstep(0.3, 0.8, a)
				prob[o + 1] = h
				prob[o + 3] = minf(prob[o + 3], 1.0 - h)
			hair[at] = h
	_unshade(hair, g.L, skin)
	# Franja da cor da pele (loiro, tingido): desce da raiz enquanto parecer mais cabelo que testa.
	var crown_c: Array[Vector3] = []
	for at in range(0, PhotoLayers.NU * 20):
		if hair[at] > 0.8:
			crown_c.append(g.L[at])
	var crown_l := 0.0
	for c in crown_c:
		crown_l += c.x / crown_c.size()
	# Só para cabelo claro ou tingido. No escuro a sombra da testa e da têmpora se confunde com fio.
	if crown_c.size() > 20 and crown_l > skin.x * 0.55 and crown_l > 28.0:
		for i in PhotoLayers.NU:
			var u := PhotoLayers.U0 + PhotoLayers.STEP * i
			if absf(u) > 1.4:
				continue
			for j in range(10, 26):
				var at := j * PhotoLayers.NU + i
				if hair[at] > 0.5 or hair[at - PhotoLayers.NU] < 0.5:
					continue
				var c: Vector3 = g.L[at]
				var own := INF
				for q in range(0, crown_c.size(), maxi(1, crown_c.size() / 60)):
					own = minf(own, (crown_c[q] - c).length())
				var far := (c - skin).length()
				if far > 9.0 and own < far * 0.6:
					hair[at] = 0.9
	# Cabelo solto ao lado do rosto: desce de onde já é cabelo enquanto a cor for a dele.
	if crown_c.size() > 20:
		var step := maxi(1, crown_c.size() / 60)
		for j in range(12, PhotoLayers.NV):
			var v := PhotoLayers.V0 + PhotoLayers.STEP * j
			for i in PhotoLayers.NU:
				var u := absf(PhotoLayers.U0 + PhotoLayers.STEP * i)
				var at := j * PhotoLayers.NU + i
				if u < (0.85 if v < 1.2 else 1.1) or hair[at] > 0.5:
					continue
				var above := hair[at - PhotoLayers.NU]
				if i > 0:
					above = maxf(above, hair[at - PhotoLayers.NU - 1])
				if i < PhotoLayers.NU - 1:
					above = maxf(above, hair[at - PhotoLayers.NU + 1])
				if above < 0.5:
					continue
				var p := (g.o as Vector2) + Vector2(PhotoLayers.U0 + PhotoLayers.STEP * i, v).rotated(g.ang) * float(g.iod)
				if p.x < 0.0 or p.y < 0.0 or p.x >= size.x or p.y >= size.y or (not solid and img.get_pixelv(Vector2i(p)).a < 0.5):
					continue
				var c: Vector3 = g.L[at]
				var own := INF
				for q in range(0, crown_c.size(), step):
					own = minf(own, (crown_c[q] - c).length())
				var far := (c - skin).length()
				if far > 9.0 and own < far * 0.55:
					hair[at] = 0.9
	return {"p": hair, "o": g.o, "ang": g.ang, "iod": g.iod, "camadas": PhotoLayers.descriptors(g.L, prob, skin)}


## A têmpora de quem tem pele escura cai na sombra do estúdio e parece raiz de cabelo. A sombra guarda a
## cor da pele; o fio é mais neutro que ela. Só vale quando o cabelo do alto é mesmo mais neutro.
static func _unshade(hair: PackedFloat32Array, lab: Array[Vector3], skin: Vector3) -> void:
	var own := Vector2(skin.y, skin.z).length() / maxf(8.0, skin.x)
	var tops := []
	for at in range(0, PhotoLayers.NU * 16):
		if hair[at] > 0.8:
			tops.append(Vector2(lab[at].y, lab[at].z).length() / maxf(8.0, lab[at].x) / own)
	if tops.size() < 20:
		return
	tops.sort()
	var fiber: float = tops[tops.size() / 2]
	if fiber > 0.80:
		return
	for j in PhotoLayers.NV:
		var v := PhotoLayers.V0 + PhotoLayers.STEP * j
		if v < -2.1 or v > -0.2:
			continue
		for i in PhotoLayers.NU:
			var u := absf(PhotoLayers.U0 + PhotoLayers.STEP * i)
			if u < 0.45 or u > 1.5:
				continue
			var at := j * PhotoLayers.NU + i
			var c := lab[at]
			# Preto fechado não tem cor para medir: continua cabelo.
			if c.x > skin.x or c.x < 14.0:
				continue
			var hue := Vector2(c.y, c.z).length() / maxf(8.0, c.x) / own
			hair[at] *= lerpf(1.0, 1.0 - smoothstep(lerpf(fiber, 1.0, 0.45), lerpf(fiber, 1.0, 0.75), hue), smoothstep(0.45, 0.65, u))


static func _prob(field: Dictionary, p: Vector2) -> float:
	var d := (p - (field.o as Vector2)).rotated(-float(field.ang)) / float(field.iod)
	var gx := clampf((d.x - PhotoLayers.U0) / PhotoLayers.STEP, 0.0, PhotoLayers.NU - 1.001)
	var gy := clampf((d.y - PhotoLayers.V0) / PhotoLayers.STEP, 0.0, PhotoLayers.NV - 1.001)
	var i := int(gx)
	var j := int(gy)
	var h: PackedFloat32Array = field.p
	var at := j * PhotoLayers.NU + i
	return lerpf(lerpf(h[at], h[at + 1], gx - i), lerpf(h[at + PhotoLayers.NU], h[at + PhotoLayers.NU + 1], gx - i), gy - j)


# --- Pele, barba e linha do cabelo ---------------------------------------------------------------

## `drawn` é o retrato do próprio jogo: nele o que a foto mostra vale mais que o rótulo do banco, que às vezes diz
## "sem barba" de quem tem cavanhaque.
static func _skin(img: Image, clean: Image, pts: PackedVector2Array, field: Dictionary, female: bool, drawn: bool, about: Dictionary) -> Dictionary:
	var shaven := bool(about.get("sem_barba", false))
	var bald := bool(about.get("careca", false))
	var pale := bool(about.get("claro", false))
	var at: PackedVector3Array = HumanScan._load_mesh().at
	var from := PackedVector2Array()
	var to := PackedVector2Array()
	var weights := PackedFloat32Array()
	for id: int in FacePoints.I:
		if id >= 468:
			continue
		var p := at[id]
		var k: int = FacePoints.I[id]
		from.append(Vector2(atan2(-p.z, p.x - 0.45) / 1.75, (8.45 - p.y) / 2.5 * 2.0 - 1.0))
		to.append(pts[k])
		weights.append(HumanPhoto.LOOSE if k < 18 and id != 152 else 1.0)
	var u0 := (HumanPhoto.X0 + 0.5) / W * 2.0 - 1.0
	var u1 := (HumanPhoto.X1 - 0.5) / W * 2.0 - 1.0
	var gw := 25
	var gh := 45
	var grid := FaceScan.warp_grid(from, to, weights, [u0, u1, -1.0, 1.0, gw, gh])
	if grid.is_empty():
		return {}
	if about.has("malha"):
		_settle(grid, gw, gh, Vector2(u0, u1), about.malha, at)
	var px := HumanPhoto._open(img, grid, gw, gh).to_float32_array()
	# Cabelo na grade larga e o tom da pele: a mediana das maçãs e da testa.
	var fur := PackedFloat32Array()
	fur.resize(LW * LH)
	var seen := PackedFloat32Array()
	seen.resize(LW * LH)
	for y in LH:
		for x in LW:
			var from_photo := _at(grid, gw, gh, (x + 0.5) / LW, (y + 0.5) / LH)
			fur[y * LW + x] = _prob(field, from_photo)
			var inside := from_photo.x >= 1.0 and from_photo.y >= 1.0 and from_photo.x < clean.get_width() - 1.0 and from_photo.y < clean.get_height() - 1.0
			seen[y * LW + x] = smoothstep(0.7, 0.98, clean.get_pixelv(Vector2i(from_photo)).a) if inside else 0.0
	seen = _smooth(seen, LW, LH, 1, 1, 1)
	if bald:
		fur.fill(0.0)
	# A ponta da franja tem pouca chance de cabelo e sujava a testa: a mecha de cima empresta a dela para baixo e para os lados.
	var fringed := fur.duplicate()
	for y in range(0, int(LH * 0.40)):
		for x in LW:
			var most := 0.0
			for j in range(maxi(0, y - 3), y + 1):
				for i in range(maxi(0, x - 1), mini(LW, x + 2)):
					most = maxf(most, fur[j * LW + i])
			fringed[y * LW + x] = most
	var crisp := _fine(img, grid, gw, gh, fringed, seen)
	_delight(px, fur, seen)
	_relight(px, fur, seen)
	# Acima da raiz tudo é cabelo: brilho e risca não abrem falha no meio do couro.
	for x in LW:
		for y in range(LH / 2, 0, -1):
			var under := fur[y * LW + x]
			if under > 0.5:
				fur[(y - 1) * LW + x] = maxf(fur[(y - 1) * LW + x], under)
	var chans: Array = [[], [], []]
	for y in range(int(H * 0.27), int(H * 0.68), 3):
		for x in range(int(W * 0.40), int(W * 0.60), 3):
			var v := (y + 0.5) / H
			if (v > 0.36 and v < 0.52) or fur[(y * LH / H) * LW + x * LW / W] > 0.3:
				continue
			for c in 3:
				chans[c].append(px[(y * W + x) * 3 + c])
	if chans[0].size() < 60:
		return {}
	for c in 3:
		(chans[c] as Array).sort()
	var mid := int(chans[0].size() * 0.55)
	var tone := Vector3(chans[0][mid], chans[1][mid], chans[2][mid])
	var tl := maxf(0.03, tone.dot(Vector3(0.3, 0.6, 0.1)))
	# Rosto sem barba: o escuro da bochecha e do queixo é sombra do estúdio, não pelo.
	var chin_l := 0.0
	var chin_n := 0
	var chin_c := Vector3.ZERO
	for y in range(int(H * 0.85), int(H * 0.91), 2):
		for x in range(int(W * 0.43), int(W * 0.57), 2):
			var a := (y * W + x) * 3
			chin_l += px[a] * 0.3 + px[a + 1] * 0.6 + px[a + 2] * 0.1
			chin_n += 1
			chin_c += Vector3(px[a], px[a + 1], px[a + 2])
	var chin_k := chin_l / chin_n / tl
	var bearded := 1.0 - smoothstep(0.72, 0.92, chin_k)
	if shaven:
		bearded = 1.0 - smoothstep(0.50, 0.56, chin_k) if drawn else 0.0
	if female:
		bearded = 0.0
	# Barba ruiva guarda a cor da pele: nela a cor não separa fio de sombra e quem decide é o escuro.
	var tone_red := maxf(0.02, tone.x / (tone.x + tone.y + tone.z) - 0.333)
	# Só com barba cheia: o queixo de quem está por fazer (Pereira) tem a mesma cor e fica pela metade do escuro.
	var full := bearded * smoothstep(0.62, 0.52, chin_k)
	var ginger := full * smoothstep(0.75, 1.05, (chin_c.x / maxf(0.01, chin_c.x + chin_c.y + chin_c.z) - 0.333) / tone_red)
	# Barba loira ou ruiva é quase tão clara quanto a pele: quem a denuncia é a falta de azul no fio, medida na
	# ponta do queixo, onde a sombra do estúdio não chega.
	var tone_blue := tone.z / maxf(0.02, tone.x)
	var gold := 0.0
	var tip_n := 0
	var grain := 0.0
	for y in range(int(H * 0.845), int(H * 0.888), 2):
		for x in range(int(W * 0.44), int(W * 0.56), 2):
			var a := (y * W + x) * 3
			var b := ((y - 5) * W + x) * 3
			var l := px[a] * 0.3 + px[a + 1] * 0.6 + px[a + 2] * 0.1
			gold += tone_blue - px[a + 2] / maxf(0.02, px[a])
			grain += absf(l - (px[b] * 0.3 + px[b + 1] * 0.6 + px[b + 2] * 0.1))
			tip_n += 1
	var pale_beard := 0.0
	if drawn and not female and (not shaven or (pale and gold / tip_n > 0.055 and grain / tip_n / tl > 0.085)):
		pale_beard = 1.0 - bearded
	# A barba cheia ruiva ou loira escurece o queixo como a preta, mas a cor dela continua dourada.
	var golden := maxf(pale_beard, bearded * smoothstep(0.03, 0.05, gold / tip_n)) if pale else pale_beard
	# Luz larga só da pele: pelo, narina e olho não puxam a média.
	var sum := PackedFloat32Array()
	sum.resize(LW * LH * 4)
	for y in H:
		for x in range(HumanPhoto.X0, HumanPhoto.X1):
			var a := (y * W + x) * 3
			var l := px[a] * 0.3 + px[a + 1] * 0.6 + px[a + 2] * 0.1
			var cell := (y * LH / H) * LW + x * LW / W
			var lower := smoothstep(0.58, 0.66, (y + 0.5) / H) * bearded
			var wt := lerpf(0.4 + 0.6 * smoothstep(0.10, 0.45, l / tl), smoothstep(0.42, 0.72, l / tl), lower) * (1.0 - smoothstep(0.15, 0.5, fur[cell])) + 0.002
			var q := cell * 4
			sum[q] += px[a] * wt
			sum[q + 1] += px[a + 1] * wt
			sum[q + 2] += px[a + 2] * wt
			sum[q + 3] += wt
	# Um pouco do tom médio fecha os buracos (barba cheia, testa coberta).
	var fill := (W * H) / float(LW * LH) * 0.03
	for i in LW * LH:
		sum[i * 4] += tone.x * fill
		sum[i * 4 + 1] += tone.y * fill
		sum[i * 4 + 2] += tone.z * fill
		sum[i * 4 + 3] += fill
	var near := _smooth(sum.duplicate(), LW, LH, 4, 1, 2)
	sum = _smooth(sum, LW, LH, 4, 3, 3)
	var low := PackedFloat32Array()
	low.resize(LW * LH * 3)
	for i in LW * LH:
		for c in 3:
			# Na bochecha e na lateral da mandíbula a sombra é estreita, ao lado do contraluz: média curta.
			var cheek := smoothstep(0.07, 0.12, absf((i % LW + 0.5) / LW - 0.5)) * smoothstep(0.44, 0.52, (i / LW + 0.5) / LH)
			cheek *= 1.0 - bearded * smoothstep(0.56, 0.62, (i / LW + 0.5) / LH)
			low[i * 3 + c] = lerpf(sum[i * 4 + c] / sum[i * 4 + 3], near[i * 4 + c] / near[i * 4 + 3], cheek)
	# O cabelo da foto entra inteiro: raiz, fio e ponta da franja. Sai só a luz do estúdio, que deixa o alto no
	# escuro. A cor do fio é a da parte iluminada; a média vinha quase preta em quem é loiro.
	var strand := PackedFloat32Array()
	strand.resize(LW * LH * 2)
	var shades := PackedFloat32Array()
	shades.resize(64 * 4)
	# Só os três centímetros acima da testa pegam a luz de frente: mais para cima a foto já está na sombra.
	var root := PackedInt32Array()
	root.resize(LW)
	for x in LW:
		root[x] = -1
		for y in range(0, int(LH * 0.45)):
			if fur[y * LW + x] > 0.5:
				root[x] = y
			elif root[x] >= 0:
				break
	for y in range(int(H * 0.03), int(H * 0.42)):
		for x in range(HumanPhoto.X0, HumanPhoto.X1):
			var cell := (y * LH / H) * LW + x * LW / W
			var h := smoothstep(0.55, 0.85, fur[cell]) * smoothstep(0.75, 1.0, seen[cell] / 9.0)
			if h <= 0.0:
				continue
			var a := (y * W + x) * 3
			var l := px[a] * 0.3 + px[a + 1] * 0.6 + px[a + 2] * 0.1
			strand[cell * 2] += l * h
			strand[cell * 2 + 1] += h
			if absf((x + 0.5) / W - 0.5) < 0.17 and y * LH / H > root[x * LW / W] - 7:
				var bin := mini(63, int(l * 64.0)) * 4
				shades[bin] += px[a] * h
				shades[bin + 1] += px[a + 1] * h
				shades[bin + 2] += px[a + 2] * h
				shades[bin + 3] += h
	# O cabelo preso delas brilha esticado: a parte mais clara é reflexo, não cor.
	var lit := _between(shades, 0.40, 0.76) if female else _between(shades, 0.52, 0.88)
	if bool(about.get("cacho", false)):
		lit = _between(shades, 0.68, 0.95)
	var lit_l := maxf(0.02, lit.dot(Vector3(0.3, 0.6, 0.1)))
	for i in LW * LH:
		strand[i * 2] += lit_l * 0.8
		strand[i * 2 + 1] += 0.8
	strand = _smooth(strand, LW, LH, 2, 2, 2)
	var glow := PackedFloat32Array()
	glow.resize(LW * LH * 4)
	for i in LW * LH:
		glow[i * 4] = clampf(pow(lit_l / maxf(0.01, strand[i * 2] / strand[i * 2 + 1]), 0.80), 0.65, 2.6)
		glow[i * 4 + 1] = fur[i]
		glow[i * 4 + 2] = seen[i] / 9.0
		glow[i * 4 + 3] = maxf(fur[i], 0.85 * fringed[i])
	var bright := Image.create_from_data(LW, LH, false, Image.FORMAT_RGBAF, glow.to_byte_array())
	bright.resize(W, H, Image.INTERPOLATE_BILINEAR)
	var shine_map := bright.get_data().to_float32_array()
	var wide := Image.create_from_data(LW, LH, false, Image.FORMAT_RGBF, low.to_byte_array())
	wide.resize(W, H, Image.INTERPOLATE_BILINEAR)
	var lo := wide.get_data().to_float32_array()
	var jaw := HumanScan._jaw_line(W)
	var threads := _grain(px) if not female and maxf(bearded, pale_beard) > 0.0 else PackedFloat32Array()
	var face := PackedByteArray()
	face.resize(W * H * 4)
	var hw := W / 2
	var hh := H / 2
	var down := PackedByteArray()
	down.resize(hw * hh * 3)
	var beard := Vector3.ZERO
	var beard_n := 0.0
	var beard_shades := PackedFloat32Array()
	beard_shades.resize(64 * 4)
	for y in H:
		var v := (y + 0.5) / H
		for x in W:
			var cx := clampi(x, HumanPhoto.X0, HumanPhoto.X1 - 1)
			var a := (y * W + cx) * 3
			var o := (y * W + x) * 4
			var ll := maxf(0.02, lo[a] * 0.3 + lo[a + 1] * 0.6 + lo[a + 2] * 0.1)
			var l := px[a] * 0.3 + px[a + 1] * 0.6 + px[a + 2] * 0.1
			# A claridade larga volta ao tom médio; o desenho fino e a cor local ficam.
			var k := pow(tl / ll, EVEN)
			# Brilho de estúdio: o que passa muito da pele em volta é reflexo.
			var shine := l * k / tl
			if shine > 1.06:
				k *= (1.06 + (shine - 1.06) * 0.25) / shine
			var side := absf((x + 0.5) / W - 0.5)
			# O reflexo do refletor é cinza. Fora dos lábios ele volta para o tom do atleta.
			var gleam := smoothstep(0.98, 1.35, maxf(ll, l) / tl) * 0.75 * (1.0 - smoothstep(0.60, 0.66, v) * smoothstep(0.09, 0.06, side))
			# A sombra estreita ao lado do contraluz não é barba nem cor: sobe para perto da pele em volta.
			var sum3 := maxf(0.01, px[a] + px[a + 1] + px[a + 2])
			var red := (px[a] / sum3 - 0.333) / maxf(0.02, tone.x / (tone.x + tone.y + tone.z) - 0.333)
			var hairy := maxf(smoothstep(0.80, 0.50, red), smoothstep(0.36, 0.24, l / tl) * maxf(smoothstep(0.70, 0.76, v), smoothstep(0.07, 0.05, side)))
			var clear := maxf(ll, tl * 0.92 * smoothstep(0.62, 0.72, v))
			hairy = maxf(hairy, ginger * smoothstep(0.16, 0.36, 1.0 - l / clear) * smoothstep(0.66, 0.73, v))
			var hollow := smoothstep(0.055, 0.09, side) * smoothstep(0.50, 0.56, v) * smoothstep(0.86, 0.80, v) * (1.0 - hairy)
			k *= lerpf(1.0, pow(clampf(ll / maxf(l, 0.01), 1.0, 3.0), 0.7), hollow)
			var lum := l * k / tl
			# Na borda da mandíbula a sombra com o pescoço era uma rachadura escura. Só a barba escura pode ser escura ali.
			var least_l := 0.74 * (1.0 - bearded) * smoothstep(0.085, 0.115, side) * smoothstep(0.62, 0.68, v)
			if lum < least_l:
				k *= least_l / maxf(lum, 0.02)
				lum = least_l
			# O contraluz do estúdio contorna a maçã e a mandíbula de cinza e lilás. Claro e sem a cor da
			# pele só pode ser reflexo: volta para o tom do atleta e perde o brilho.
			var backlit := smoothstep(0.88, 0.62, red) * smoothstep(0.36, 0.56, l / tl) * smoothstep(0.05, 0.085, side) * smoothstep(0.22, 0.30, v)
			gleam = maxf(gleam, backlit)
			lum = lerpf(lum, minf(lum, 0.96), backlit)
			# Mancha de um a dois centímetros na bochecha, ao lado do nariz e na testa é resto da sombra do estúdio. O poro, a
			# pinta e o risco voltam pelo mapa fino; olho, sobrancelha, narina, lábio e barba ficam como na foto.
			var plain := (1.0 - hairy) * (1.0 - smoothstep(0.35, 0.38, v) * smoothstep(0.52, 0.49, v) * smoothstep(0.015, 0.035, side))
			plain *= (1.0 - smoothstep(0.60, 0.62, v) * smoothstep(0.80, 0.78, v) * smoothstep(0.085, 0.065, side)) * (1.0 - bearded * smoothstep(0.60, 0.66, v))
			var even_l := lerpf(lum, 1.0 if lum < 1.0 else minf(lum, 1.04), 0.62 * plain)
			k *= even_l / maxf(lum, 0.02)
			lum = even_l
			var fringe_k := smoothstep(0.22, 0.55, shine_map[(y * W + cx) * 4 + 1]) * smoothstep(0.46, 0.42, v)
			# A barba loira ou ruiva nasce nas camadas de fio. Se o dourado ficasse também na pele, virava mancha
			# amarela na bochecha e no queixo: aqui sobra a pele limpa, com o claro e escuro suavizado.
			var gilt := 0.0
			if golden > 0.0 and v > 0.54:
				gilt = golden * smoothstep(0.015, 0.075, tone_blue - px[a + 2] / maxf(0.02, px[a])) * smoothstep(0.54, 0.60, v)
				gleam = maxf(gleam, 0.92 * gilt)
				lum = lerpf(lum, clampf(lum, 0.90, 1.04), 0.8 * gilt)
			if not female:
				# Na lateral da mandíbula a foto traz falhas de sombra e fio borrado que na luta pareciam sujeira. O fio
				# que existe ali vem do campo da barba e é riscado na pele; por baixo ela fica limpa.
				# Um pouco acima, o vão da bochecha vinha com a sombra do estúdio e parecia hematoma.
				var flank := smoothstep(0.070, 0.100, side) * maxf(smoothstep(0.60, 0.66, v), 0.85 * smoothstep(0.50, 0.55, v))
				if bald:
					# Resto de raiz da foto no alto da testa.
					flank = maxf(flank, 0.8 * smoothstep(0.32, 0.26, v))
				gleam = maxf(gleam, 0.80 * flank)
				lum = lerpf(lum, clampf(lum, 0.86, 1.03), 0.85 * flank)
			for c in 3:
				face[o + c] = clampi(int(lerpf(lerpf(px[a + c] * k, tone[c] * lum, gleam), px[a + c] * shine_map[(y * W + cx) * 4], fringe_k) * 255.0), 0, 255)
			# Lateral que a luz do estúdio não alcançou não tem o que mostrar: fica o tom da pele.
			var lost := 1.0 - smoothstep(0.22, 0.45, ll / tl)
			var h := shine_map[(y * W + cx) * 4 + 1]
			var chin := 1.0 - smoothstep(-0.035, 0.012, v - jaw[x])
			# No meio do rosto o bigode começa abaixo do nariz: a sombra da narina não é pelo.
			var zone := lerpf(smoothstep(0.625, 0.65, v), smoothstep(0.55, 0.60, v), smoothstep(0.07, 0.10, side))
			var room := smoothstep(0.75, 1.0, shine_map[(y * W + cx) * 4 + 2])
			# A quina da testa fica na sombra ou no contraluz: ali a pele do molde segue o tom, sem mancha.
			room *= 1.0 - smoothstep(0.065, 0.15, side) * smoothstep(0.355, 0.30, v)
			# Em pele escura a sombra da testa começa bem antes da quina e virava uma faixa vertical de cada lado.
			var dusk := smoothstep(0.035, 0.075, side) * smoothstep(0.36, 0.30, v) * maxf(smoothstep(0.93, 0.72, ll / tl), smoothstep(0.88, 0.66, lum)) * (1.0 - smoothstep(0.15, 0.5, h))
			# Uma mecha solta na têmpora, ao lado da ponta da sobrancelha, virava um risco em pé.
			dusk = maxf(dusk, smoothstep(0.075, 0.10, side) * smoothstep(-0.003, -0.014, v - _brow_top(side)) * maxf(maxf(smoothstep(0.94, 0.80, lum), smoothstep(0.10, 0.30, h)), smoothstep(0.10, 0.13, side)))
			room *= (1.0 - dusk) * smoothstep(0.02, 0.09, v)
			if bald:
				# A raiz da cabeça raspada é desenhada na pele, em volta de todo o crânio. O recorte da foto terminava num
				# quadrado de fios no alto da testa.
				room *= smoothstep(0.165, 0.225, v)
			face[o + 3] = int(255.0 * room * (1.0 - lost * smoothstep(0.08, 0.14, side)) * chin * (1.0 - smoothstep(0.17, 0.25, side)) * (1.0 - smoothstep(0.30, 0.62, shine_map[(y * W + cx) * 4 + 3]) * (1.0 - zone)))
			if (x & 1) == 0 and (y & 1) == 0:
				var q := ((y / 2) * hw + x / 2) * 3
				# Barba cheia escurece a própria média em volta e sumia da conta (Merab). Do bigode para baixo
				# o fio se compara com a pele limpa do rosto.
				var dark := 0.0 if female else maxf(smoothstep(0.16, 0.42, 1.0 - l / ll), smoothstep(0.20, 0.42, 1.0 - l / clear) * full) * zone * bearded
				# Na maçã do rosto a sombra guarda a cor da pele; o fio é mais neutro que ela.
				var cheek := smoothstep(0.045, 0.08, side)
				if cheek > 0.0 and dark > 0.0:
					dark *= lerpf(1.0, hairy, cheek)
				if golden > 0.0:
					var least := 0.075 if shaven else 0.045
					dark = maxf(dark, golden * smoothstep(least, least + 0.075, tone_blue - px[a + 2] / maxf(0.02, px[a])) * zone)
				if dark > 0.0 and y >= H / 2:
					# O fio claro quase não faz contraste com a pele: nele o grão pesa menos.
					dark *= lerpf(threads[(y - H / 2) * W + x], 1.0, 0.6 * golden)
				# Abaixo da mandíbula o escuro é a sombra do queixo no pescoço.
				dark *= 1.0 - smoothstep(0.005, 0.045, v - jaw[x])
				down[q] = int(255.0 * dark)
				down[q + 1] = int(255.0 * h * (1.0 - zone))
				# Onde a foto mostra o cabelo de frente e de perto: dali ele vale fio por fio.
				down[q + 2] = int(255.0 * smoothstep(0.75, 1.0, shine_map[(y * W + cx) * 4 + 2]) * (1.0 - smoothstep(0.65, 1.0, side / lerpf(0.135, 0.22, smoothstep(0.26, 0.13, v)))) * smoothstep(0.0, 0.05, v) * smoothstep(0.46, 0.40, v))
				if v > 0.79 and v < 0.93 and side < 0.13 and chin > 0.5:
					var bin := mini(63, int(l * 64.0)) * 4
					beard_shades[bin] += px[a]
					beard_shades[bin + 1] += px[a + 1]
					beard_shades[bin + 2] += px[a + 2]
					beard_shades[bin + 3] += 1.0
				if dark > 0.35 and v > 0.70 and v < 0.9 and side < 0.14:
					beard += Vector3(px[a], px[a + 1], px[a + 2])
					beard_n += 1.0
	# O couro, as orelhas e o corpo seguem a pele da borda do mapa, para a emenda sumir.
	var rim := [[], [], []]
	for y in range(int(H * 0.14), int(H * 0.58), 4):
		for x in range(HumanPhoto.X0, HumanPhoto.X1, 3):
			var o := (y * W + x) * 4
			if face[o + 3] > 150 and absf((x + 0.5) / W - 0.5) > (0.09 if y > H * 0.3 else 0.0):
				for c in 3:
					rim[c].append(face[o + c])
	if rim[0].size() > 80:
		var near_tone := Vector3.ZERO
		for c in 3:
			(rim[c] as Array).sort()
			near_tone[c] = rim[c][rim[c].size() / 2] / 255.0
		tone = tone.lerp(near_tone, 0.75)
	# Linha da franja: até onde o cabelo desce em cada coluna do rosto, em dm do molde.
	var fringe := PackedFloat32Array()
	fringe.resize(LW)
	for x in LW:
		var low_y := -1
		for y in range(0, int(LH * 0.5)):
			if fur[y * LW + x] > 0.5:
				low_y = y
			elif low_y >= 0:
				break
		fringe[x] = 8.45 - 2.5 * (low_y + 1.0) / LH if low_y >= 0 else 8.2
	var tex := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, face)
	tex.generate_mipmaps()
	# Barba nasce dos dois lados: o que só existe de um lado é sombra do estúdio.
	for y in hh:
		for x in hw / 2:
			var a := (y * hw + x) * 3
			var b := (y * hw + hw - 1 - x) * 3
			var least := mini(down[a], down[b])
			var both := least + int(0.30 * absi(down[a] - down[b]))
			down[a] = mini(down[a], both)
			down[b] = mini(down[b], both)
	# A barba é mancha contínua, não fio a fio: abrir e suavizar o campo.
	var soft := Image.create_from_data(hw, hh, false, Image.FORMAT_RGB8, down)
	soft.resize(hw / 4, hh / 4, Image.INTERPOLATE_BILINEAR)
	_soften(soft)
	soft.resize(hw, hh, Image.INTERPOLATE_CUBIC)
	soft.generate_mipmaps()
	var out := {"tom": Color(tone.x, tone.y, tone.z), "mapa": tex, "pelo": soft, "franja": fringe, "fino": crisp}
	# Barba comprida desce abaixo do queixo: ali o fio é bem mais escuro que a sombra do pescoço.
	var hang := 0.0
	var hang_n := 0
	for y in range(int(H * 0.935), int(H * 0.985), 2):
		for x in range(int(W * 0.44), int(W * 0.56), 2):
			var a := (y * W + x) * 3
			if not threads.is_empty():
				hang += smoothstep(0.36, 0.22, (px[a] * 0.3 + px[a + 1] * 0.6 + px[a + 2] * 0.1) / tl) * threads[(y - H / 2) * W + x]
			hang_n += 1
	out["barba_queda"] = bearded * hang / hang_n
	out["barba_vista"] = maxf(bearded, pale_beard)
	out["dourada"] = golden
	if lit != Vector3.ZERO:
		out["fio_claro"] = Color(lit.x, lit.y, lit.z)
		out["fio_foto"] = out.fio_claro
	if beard_n > 40.0:
		beard /= beard_n
		out["barba"] = Color(beard.x, beard.y, beard.z)
		# Na barba escura a pele que aparece entre os fios clareava a conta; a loira é quase da cor dela.
		var clear_beard := _between(beard_shades, 0.25, 0.60) if pale_beard > 0.3 or ((pale or ginger > 0.5) and chin_k > 0.48) else _between(beard_shades, 0.05, 0.30)
		out["barba_clara"] = Color(clear_beard.x, clear_beard.y, clear_beard.z)
	return out


## Fio tem textura e sombra é lisa: na pele escura só isso separa a barba da sombra do queixo. Metade de baixo do mapa,
## de 0 (liso) a 1 (fio), pelo contraste em volta de cada ponto.
static func _grain(px: PackedFloat32Array) -> PackedFloat32Array:
	var top := H / 2
	var rows := H - top
	var luma := PackedFloat32Array()
	luma.resize(W * rows)
	for y in rows:
		for x in W:
			var a := ((y + top) * W + clampi(x, HumanPhoto.X0, HumanPhoto.X1 - 1)) * 3
			luma[y * W + x] = px[a] * 0.3 + px[a + 1] * 0.6 + px[a + 2] * 0.1
	var near := _smooth(luma.duplicate(), W, rows, 1, 2, 1)
	var out := PackedFloat32Array()
	out.resize(luma.size())
	for i in out.size():
		out[i] = absf(luma[i] - near[i] / 25.0)
	out = _smooth(out, W, rows, 1, 5, 1)
	var wide := _smooth(luma, W, rows, 1, 5, 1)
	for i in out.size():
		out[i] = clampf((out[i] / maxf(wide[i], 2.8) - 0.035) / 0.05, 0.0, 1.0)
	return out


## Altura da linha de cima da sobrancelha no mapa, do meio do rosto para fora (pontos 107, 66, 105, 63 e 70).
static func _brow_top(side: float) -> float:
	if side < 0.124:
		return lerpf(0.380, 0.373, clampf((side - 0.039) / 0.044, 0.0, 1.0))
	return lerpf(0.375, 0.412, clampf((side - 0.124) / 0.056, 0.0, 1.0))


## A densidade da barba (r) vem célula a célula e saía listrada na bochecha: média com os vizinhos.
static func _soften(img: Image) -> void:
	var b := img.get_data()
	var w := img.get_width()
	var h := img.get_height()
	var out := b.duplicate()
	for y in h:
		for x in w:
			var sum := 0
			var n := 0
			for j in range(maxi(0, y - 1), mini(h, y + 2)):
				for i in range(maxi(0, x - 1), mini(w, x + 2)):
					var k := (2 if i == x else 1) * (2 if j == y else 1)
					sum += b[(j * w + i) * 3] * k
					n += k
			out[(y * w + x) * 3] = sum / n
	img.set_data(w, h, false, img.get_format(), out)


## A luz do estúdio vem de um lado e às vezes metade do rosto some no escuro: sobrancelha pela metade, barba onde
## só há sombra, mancha marrom na maçã. Onde um lado tem menos da metade da luz do outro, vale o outro espelhado.
## O mesmo quando a cabeça um pouco virada esconde a têmpora e no lugar dela só há fundo.
static func _relight(px: PackedFloat32Array, fur: PackedFloat32Array, seen: PackedFloat32Array) -> void:
	var low := PackedFloat32Array()
	low.resize(LW * LH * 2)
	for y in range(0, H, 2):
		for x in range(HumanPhoto.X0, HumanPhoto.X1, 2):
			var a := (y * W + x) * 3
			var cell := (y * LH / H) * LW + x * LW / W
			low[cell * 2] += px[a] * 0.3 + px[a + 1] * 0.6 + px[a + 2] * 0.1
			low[cell * 2 + 1] += 1.0
	low = _smooth(low, LW, LH, 2, 2, 2)
	var swap := PackedFloat32Array()
	swap.resize(LW * LH)
	var any := false
	for y in LH:
		for x in LW:
			var a := (y * LW + x) * 2
			var b := (y * LW + LW - 1 - x) * 2
			if low[a + 1] <= 0.0 or low[b + 1] <= 0.0:
				continue
			var ratio := (low[a] / low[a + 1]) / maxf(0.01, low[b] / low[b + 1])
			var k := smoothstep(0.62, 0.44, ratio) * smoothstep(0.02, 0.05, absf((x + 0.5) / LW - 0.5))
			var mine := seen[y * LW + x] / 9.0
			var theirs := seen[y * LW + LW - 1 - x] / 9.0
			k = maxf(k, smoothstep(0.95, 0.60, mine) * smoothstep(0.80, 0.98, theirs))
			swap[y * LW + x] = k
			any = any or swap[y * LW + x] > 0.0
	if not any:
		return
	var wide := Image.create_from_data(LW, LH, false, Image.FORMAT_RF, swap.to_byte_array())
	wide.resize(W, H, Image.INTERPOLATE_BILINEAR)
	var k := wide.get_data().to_float32_array()
	var from := px.duplicate()
	for y in H:
		for x in range(maxi(HumanPhoto.X0, W - HumanPhoto.X1), mini(HumanPhoto.X1, W - HumanPhoto.X0)):
			var t := k[y * W + x]
			if t <= 0.0:
				continue
			var a := (y * W + x) * 3
			var b := (y * W + W - 1 - x) * 3
			for c in 3:
				px[a + c] = lerpf(from[a + c], from[b + c], t)
	var had := fur.duplicate()
	var was := seen.duplicate()
	for y in LH:
		for x in LW:
			fur[y * LW + x] = lerpf(had[y * LW + x], had[y * LW + LW - 1 - x], swap[y * LW + x])
			seen[y * LW + x] = lerpf(was[y * LW + x], was[y * LW + LW - 1 - x], swap[y * LW + x])


## Cor média das faixas de claridade entre duas frações da soma (64 faixas de r, g, b e peso).
static func _between(shades: PackedFloat32Array, from: float, to: float) -> Vector3:
	var total := 0.0
	for i in 64:
		total += shades[i * 4 + 3]
	if total < 40.0:
		return Vector3.ZERO
	var sum := Vector3.ZERO
	var mass := 0.0
	var run := 0.0
	for i in 64:
		var n := shades[i * 4 + 3]
		if n <= 0.0:
			continue
		var take := clampf(minf(run + n, to * total) - maxf(run, from * total), 0.0, n) / n
		run += n
		sum += Vector3(shades[i * 4], shades[i * 4 + 1], shades[i * 4 + 2]) * take
		mass += n * take
	return sum / maxf(0.001, mass)


# --- A foto sem a luz do estúdio e com a nitidez dela --------------------------------------------

## Mapa de nitidez, de frente: u = 0,5 - z / FINE_Z, v = (FINE_TOP - y) / FINE_Y, em dm do molde. O mapa da pele é aberto em
## volta do rosto e nele a boca cabe em 45 pontos; aqui cada milímetro da foto guarda o poro, a sarda e a barba por fazer.
const FINE_Z := 1.72
const FINE_Y := 2.24
const FINE_TOP := 8.26
## Grade pequena do molde visto de frente, com a volta do rosto (u do mapa da pele) em cada ponto.
const TW := 86
const TH := 112
## Grade das normais do molde no mapa da pele.
const NW := 80
const NH := 112
static var _round := PackedFloat32Array()
static var _shown := PackedFloat32Array() # quanto cada ponto visto de frente é pele do rosto
static var _tilt := PackedVector3Array()


## Nitidez do mapa: a foto tem uns 190 pontos por decímetro; aqui cabem 223.
const FINE := Vector2i(384, 500)


## De que lado o molde olha em cada ponto do mapa da pele, e onde cada ponto visto de frente cai nesse mapa.
static func _tables() -> void:
	_lock.lock()
	if not _round.is_empty():
		_lock.unlock()
		return
	var d := HumanData.get_one()
	var tri: PackedInt32Array = d.tris["head"]
	var normal := {}
	for t in range(0, tri.size(), 3):
		var a: int = d.rpos[tri[t]]
		var b: int = d.rpos[tri[t + 1]]
		var c: int = d.rpos[tri[t + 2]]
		var n := (d.pos[b] - d.pos[a]).cross(d.pos[c] - d.pos[a])
		for v: int in [a, b, c]:
			normal[v] = normal.get(v, Vector3.ZERO) + n
	var out_side := 0.0
	for v: int in normal:
		normal[v] = (normal[v] as Vector3).normalized()
		out_side += (normal[v] as Vector3).dot((d.pos[v] - Vector3(0.42, 7.4, 0.0)).normalized())
	var flip := 1.0 if out_side > 0.0 else -1.0
	var deep := PackedFloat32Array()
	deep.resize(NW * NH)
	deep.fill(-1.0)
	_tilt.resize(NW * NH)
	var front := PackedFloat32Array()
	front.resize(TW * TH)
	front.fill(-INF)
	_round.resize(TW * TH)
	for t in range(0, tri.size(), 3):
		var ids := [d.rpos[tri[t]], d.rpos[tri[t + 1]], d.rpos[tri[t + 2]]]
		var p0: Vector3 = d.pos[ids[0]]
		var p1: Vector3 = d.pos[ids[1]]
		var p2: Vector3 = d.pos[ids[2]]
		if minf(p0.x, minf(p1.x, p2.x)) < 0.35 or maxf(p0.y, maxf(p1.y, p2.y)) < 5.9:
			continue
		var pts3: Array[Vector3] = [p0, p1, p2]
		for plane in 2:
			var q: Array[Vector2] = []
			for p in pts3:
				if plane == 0:
					q.append(Vector2((0.5 - atan2(p.z, p.x - 0.45) / 3.5) * NW, (8.45 - p.y) / 2.5 * NH))
				else:
					q.append(Vector2((0.5 - p.z / FINE_Z) * TW, (FINE_TOP - p.y) / FINE_Y * TH))
			var area := (q[1] - q[0]).cross(q[2] - q[0])
			if absf(area) < 1e-6:
				continue
			var w := NW if plane == 0 else TW
			var h := NH if plane == 0 else TH
			for y in range(maxi(0, int(floorf(minf(q[0].y, minf(q[1].y, q[2].y)) - 0.5))), mini(h, int(ceilf(maxf(q[0].y, maxf(q[1].y, q[2].y)) + 0.5)))):
				for x in range(maxi(0, int(floorf(minf(q[0].x, minf(q[1].x, q[2].x)) - 0.5))), mini(w, int(ceilf(maxf(q[0].x, maxf(q[1].x, q[2].x)) + 0.5)))):
					var c := Vector2(x + 0.5, y + 0.5)
					var b1 := (c - q[0]).cross(q[2] - q[0]) / area
					var b2 := (q[1] - q[0]).cross(c - q[0]) / area
					var b0 := 1.0 - b1 - b2
					if minf(b0, minf(b1, b2)) < -0.02:
						continue
					var at := p0 * b0 + p1 * b1 + p2 * b2
					var i := y * w + x
					if plane == 0:
						# De dentro para fora: o nariz por cima da narina, o lábio por cima da boca.
						var far := Vector2(at.z, at.x - 0.45).length()
						if far > deep[i]:
							deep[i] = far
							_tilt[i] = ((normal[ids[0]] * b0 + normal[ids[1]] * b1 + normal[ids[2]] * b2) as Vector3).normalized() * flip
					elif at.x > front[i]:
						front[i] = at.x
						_round[i] = 0.5 - atan2(at.z, at.x - 0.45) / 3.5
	_shown.resize(TW * TH)
	for y in TH:
		for x in TW:
			var z := absf(0.5 - (x + 0.5) / TW) * FINE_Z
			var up := FINE_TOP - (y + 0.5) / TH * FINE_Y
			var inside := 1.0
			for j in range(-1, 2):
				for i in range(-1, 2):
					var n := clampi(y + j, 0, TH - 1) * TW + clampi(x + i, 0, TW - 1)
					inside = minf(inside, float(front[n] > 0.62))
			inside *= smoothstep(0.84, 0.72, z) * smoothstep(1.0, 1.35, Vector2((z - 0.308) / 0.140, (up - 7.285) / (0.058 if up > 7.285 else 0.048)).length())
			inside *= 1.0 - smoothstep(0.215, 0.195, z) * smoothstep(0.034, 0.018, absf(up - 6.605))
			_shown[y * TW + x] = inside
	# Fora da cabeça vale o vizinho de dentro.
	for y in TH:
		for side: int in [-1, 1]:
			var last := 0.5
			for k in range(0, TW / 2 + 1):
				var x := TW / 2 + side * k
				if x < 0 or x >= TW:
					continue
				var i := y * TW + x
				if front[i] > -INF:
					last = _round[i]
				else:
					_round[i] = last
	_lock.unlock()


## Tira da pele a luz do estúdio. O rosto do molde diz para onde cada ponto olha; a claridade da pele em função dessa
## direção (harmônicos até a segunda ordem) é a luz, e o que sobra é a pele. Antes a sombra do lado do nariz, da bochecha e
## do queixo ficava pintada e aparecia como mancha na luta.
static func _delight(px: PackedFloat32Array, fur: PackedFloat32Array, seen: PackedFloat32Array) -> void:
	_tables()
	var cells := NW * NH
	var lit := PackedFloat32Array()
	lit.resize(cells * 2)
	for y in range(0, H, 2):
		for x in range(HumanPhoto.X0, HumanPhoto.X1, 2):
			var a := (y * W + x) * 3
			var i := (y * NH / H) * NW + x * NW / W
			lit[i * 2] += pow(maxf(0.0, px[a] * 0.3 + px[a + 1] * 0.6 + px[a + 2] * 0.1), 2.2)
			lit[i * 2 + 1] += 1.0
	var rows: Array[PackedFloat64Array] = []
	var light := PackedFloat64Array()
	var trust := PackedFloat64Array()
	for i in cells:
		if lit[i * 2 + 1] <= 0.0 or _tilt[i] == Vector3.ZERO:
			continue
		var u := (i % NW + 0.5) / NW
		var v := (i / NW + 0.5) / NH
		var cell := int(v * LH) * LW + int(u * LW)
		var side := absf(u - 0.5)
		# Só pele limpa: sem cabelo, sobrancelha, olho, narina, boca nem o que o recorte não mostra.
		var w := (1.0 - smoothstep(0.1, 0.4, fur[cell])) * smoothstep(0.6, 0.95, seen[cell] / 9.0) * smoothstep(0.21, 0.17, side)
		w *= 1.0 - smoothstep(0.36, 0.38, v) * smoothstep(0.53, 0.50, v) * smoothstep(0.025, 0.045, side)
		w *= 1.0 - smoothstep(0.605, 0.62, v) * smoothstep(0.80, 0.78, v) * smoothstep(0.10, 0.08, side)
		w *= 1.0 - 0.75 * smoothstep(0.66, 0.74, v)
		if w < 0.02:
			continue
		rows.append(_waves(_tilt[i]))
		light.append(lit[i * 2] / lit[i * 2 + 1])
		trust.append(w)
	if rows.size() < 300:
		return
	var coef := PackedFloat64Array()
	var mid := light.duplicate()
	mid.sort()
	var level := maxf(0.01, mid[mid.size() / 2])
	for turn in 4:
		var a := []
		var b := PackedFloat64Array()
		b.resize(9)
		for r in 9:
			var row := PackedFloat64Array()
			row.resize(9)
			a.append(row)
		for k in rows.size():
			var w := trust[k]
			if not coef.is_empty():
				# Pinta, barba e sombra projetada não são a luz: quanto mais longe da conta, menos pesam.
				var guess := 0.0
				for c in 9:
					guess += coef[c] * rows[k][c]
				var miss := (light[k] - guess) / level
				w *= 1.0 / (1.0 + pow(miss / (0.22 if miss < 0.0 else 0.35), 2.0))
			for r in 9:
				var wr := w * rows[k][r]
				b[r] += wr * light[k]
				for c in range(r, 9):
					a[r][c] += wr * rows[k][c]
		for r in 9:
			for c in r:
				a[r][c] = a[c][r]
			a[r][r] += (0.02 if r < 4 else 0.35) * rows.size() * 0.05
		coef = _solve(a, b)
	# O ganho leva cada direção à claridade da pele bem iluminada.
	var shade := PackedFloat32Array()
	shade.resize(cells)
	var lights := []
	for i in cells:
		if _tilt[i] == Vector3.ZERO:
			shade[i] = -1.0
			continue
		var w := _waves(_tilt[i])
		var sum := 0.0
		for c in 9:
			sum += coef[c] * w[c]
		shade[i] = sum
		if (i % NW + 0.5) / NW > 0.36 and (i % NW + 0.5) / NW < 0.64:
			lights.append(sum)
	lights.sort()
	var goal: float = maxf(level * 0.5, lights[int(lights.size() * 0.62)])
	for i in cells:
		shade[i] = 1.0 if shade[i] < 0.0 and _tilt[i] == Vector3.ZERO else clampf(pow(goal / maxf(shade[i], goal * 0.10), 1.0 / 2.2), 0.72, 2.3)
	shade = _smooth(shade, NW, NH, 1, 1, 1)
	for i in cells:
		shade[i] /= 9.0
	var wide := Image.create_from_data(NW, NH, false, Image.FORMAT_RF, shade.to_byte_array())
	wide.resize(W, H, Image.INTERPOLATE_BILINEAR)
	var gain := wide.get_data().to_float32_array()
	for y in H:
		for x in range(HumanPhoto.X0, HumanPhoto.X1):
			var i := y * W + x
			var k := gain[i]
			var a := i * 3
			# O preto do fio, da narina e da pupila continua preto.
			var l := px[a] * 0.3 + px[a + 1] * 0.6 + px[a + 2] * 0.1
			k = lerpf(1.0, k, smoothstep(0.02, 0.16, l))
			px[a] = minf(1.0, px[a] * k)
			px[a + 1] = minf(1.0, px[a + 1] * k)
			px[a + 2] = minf(1.0, px[a + 2] * k)


## A grade sai de 60 pontos e entre eles a foto escorregava alguns milímetros. Os 468 pontos do retrato dizem o erro em
## cada lugar; aqui ele é espalhado na grade, e a pálpebra, a asa do nariz e o lábio caem no lugar do molde.
static func _settle(grid: PackedVector2Array, gw: int, gh: int, u: Vector2, mesh: PackedVector2Array, at: PackedVector3Array) -> void:
	var sum := PackedVector2Array()
	sum.resize(gw * gh)
	var mass := PackedFloat32Array()
	mass.resize(gw * gh)
	for id in mini(468, mesh.size()):
		var p := at[id]
		var gx := (atan2(-p.z, p.x - 0.45) / 1.75 - u.x) / (u.y - u.x) * (gw - 1)
		var gy := (8.45 - p.y) / 2.5 * (gh - 1)
		if gx < 0.0 or gy < 0.0 or gx > gw - 1.01 or gy > gh - 1.01:
			continue
		var i := int(gx)
		var j := int(gy)
		var a := j * gw + i
		var miss := mesh[id] - grid[a].lerp(grid[a + 1], gx - i).lerp(grid[a + gw].lerp(grid[a + gw + 1], gx - i), gy - j)
		# No contorno a foto já virou fundo: ali o ponto pesa menos.
		var trust := lerpf(1.0, 0.35, smoothstep(0.58, 0.74, absf(p.z)))
		for y in range(maxi(0, j - 1), mini(gh, j + 3)):
			for x in range(maxi(0, i - 1), mini(gw, i + 3)):
				var w := trust * exp(-1.3 * Vector2(x - gx, y - gy).length_squared())
				sum[y * gw + x] += miss * w
				mass[y * gw + x] += w
	for i in grid.size():
		grid[i] += sum[i] / (mass[i] + 0.25)


## A nitidez da foto: cada ponto dividido pela média em volta dele. Poro, sarda, ruga, risco do lábio e barba por fazer
## ficam; a luz larga do estúdio some na divisão. Metade do valor em cada canal: 127 não muda a pele.
static func _fine(img: Image, grid: PackedVector2Array, gw: int, gh: int, fur: PackedFloat32Array, seen: PackedFloat32Array) -> Image:
	_tables()
	var w := FINE.x
	var h := FINE.y
	var spots := PackedFloat32Array()
	spots.resize(TW * TH * 3)
	for y in TH:
		var v := (8.45 - FINE_TOP + (y + 0.5) / TH * FINE_Y) / 2.5
		for x in TW:
			var i := y * TW + x
			var at := _at(grid, gw, gh, _round[i], v)
			spots[i * 3] = at.x
			spots[i * 3 + 1] = at.y
			var cell := clampi(int(v * LH), 0, LH - 1) * LW + clampi(int(_round[i] * LW), 0, LW - 1)
			# Cabelo da testa, costeleta e o que o recorte não mostra não são pele.
			spots[i * 3 + 2] = _shown[i] * smoothstep(0.75, 1.0, seen[cell] / 9.0) * (1.0 - smoothstep(0.12, 0.42, fur[cell]) * smoothstep(0.47, 0.42, v))
	var where := Image.create_from_data(TW, TH, false, Image.FORMAT_RGBF, spots.to_byte_array())
	where.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var at_px := where.get_data().to_float32_array()
	# A foto dobrada antes poupa a conta dos quatro vizinhos em cada ponto.
	var big := img.duplicate() as Image
	big.convert(Image.FORMAT_RGB8)
	var bw := big.get_width() * 2
	var bh := big.get_height() * 2
	big.resize(bw, bh, Image.INTERPOLATE_CUBIC)
	var photo := big.get_data()
	var got := PackedByteArray()
	got.resize(w * h * 3)
	for i in w * h:
		var o := (clampi(int(at_px[i * 3 + 1] * 2.0), 0, bh - 1) * bw + clampi(int(at_px[i * 3] * 2.0), 0, bw - 1)) * 3
		var q := i * 3
		got[q] = photo[o]
		got[q + 1] = photo[o + 1]
		got[q + 2] = photo[o + 2]
	var soft := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, got)
	soft.convert(Image.FORMAT_RGBF)
	soft.resize(w / 10, h / 10, Image.INTERPOLATE_TRILINEAR)
	soft.resize(w, h, Image.INTERPOLATE_CUBIC)
	var lo := soft.get_data().to_float32_array()
	for i in w * h:
		var q := i * 3
		var k := at_px[q + 2]
		if k <= 0.004:
			got[q] = 127
			got[q + 1] = 127
			got[q + 2] = 127
			continue
		var r := got[q] / 255.0 / maxf(lo[q], 0.03)
		var g := got[q + 1] / 255.0 / maxf(lo[q + 1], 0.03)
		var b := got[q + 2] / 255.0 / maxf(lo[q + 2], 0.03)
		var l := r * 0.3 + g * 0.6 + b * 0.1
		# O ponto claro é quase sempre brilho do estúdio: entra pela metade. A cor do risco fica, sem franja colorida na borda.
		var at := 1.0 + (l - 1.0) * (0.5 if l > 1.0 else 1.0)
		got[q] = clampi(int((1.0 + (at - 1.0 + clampf(r - l, -0.10, 0.10)) * k) * 127.5 + 0.5), 38, 205)
		got[q + 1] = clampi(int((1.0 + (at - 1.0 + clampf(g - l, -0.10, 0.10)) * k) * 127.5 + 0.5), 38, 205)
		got[q + 2] = clampi(int((1.0 + (at - 1.0 + clampf(b - l, -0.10, 0.10)) * k) * 127.5 + 0.5), 38, 205)
	var out := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, got)
	out.generate_mipmaps()
	return out


static func _waves(n: Vector3) -> PackedFloat64Array:
	return PackedFloat64Array([1.0, n.x, n.y, n.z, n.x * n.y, n.x * n.z, n.y * n.z, n.x * n.x - n.z * n.z, 3.0 * n.y * n.y - 1.0])


static func _at(grid: PackedVector2Array, gw: int, gh: int, u: float, v: float) -> Vector2:
	var t0 := float(HumanPhoto.X0) / W
	var t1 := float(HumanPhoto.X1 - 1) / W
	var gx := clampf((u - t0) / (t1 - t0) * (gw - 1), 0.0, gw - 1.001)
	var gy := clampf(v * (gh - 1), 0.0, gh - 1.001)
	var i := int(gx)
	var at := int(gy) * gw + i
	return grid[at].lerp(grid[at + 1], gx - i).lerp(grid[at + gw].lerp(grid[at + gw + 1], gx - i), gy - int(gy))


static func _smooth(src: PackedFloat32Array, w: int, h: int, ch: int, r: int, passes: int) -> PackedFloat32Array:
	var a := src
	for n in passes:
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var b := PackedFloat32Array()
			b.resize(a.size())
			for y in h:
				for x in w:
					for q in range(-r, r + 1):
						var at := (clampi(y + step.y * q, 0, h - 1) * w + clampi(x + step.x * q, 0, w - 1)) * ch
						var o := (y * w + x) * ch
						for c in ch:
							b[o + c] += a[at + c]
			a = b
	return a


# --- Olhar e expressão ----------------------------------------------------------------------------

## Cor da íris de cada olho e a expressão de repouso, lidas nos pontos do rosto.
static func _look(img: Image, pts: PackedVector2Array, out: Dictionary) -> void:
	var q := func(id: int) -> Vector2: return pts[FacePoints.I[id]]
	var iod: float = q.call(468).distance_to(q.call(473))
	var found: Array[Vector3] = []
	for eye: Array in [[468, 33, 133, 160, 144, 158, 153], [473, 263, 362, 387, 373, 385, 380]]:
		var at: Vector2 = q.call(eye[0])
		var gap: float = (q.call(eye[3]).distance_to(q.call(eye[4])) + q.call(eye[5]).distance_to(q.call(eye[6]))) * 0.5
		# O detector erra a pupila por alguns pixels: o centro é o ponto mais escuro ali perto.
		var best := INF
		var c := at
		var span := maxi(1, int(iod * 0.05))
		for dy in range(-span, span + 1):
			for dx in range(-span, span + 1):
				var l := 0.0
				for k in 9:
					l += _px(img, at + Vector2(dx + (k % 3 - 1) * iod * 0.018, dy + (k / 3 - 1) * iod * 0.018)).get_luminance()
				l += Vector2(dx, dy).length() / span * 0.25
				if l < best:
					best = l
					c = at + Vector2(dx, dy)
		var ring := []
		for k in 48:
			var a := TAU * k / 48.0
			# Os lados da íris: em cima a pálpebra faz sombra e o reflexo do refletor cobre a cor.
			if absf(sin(a)) > 0.62 and sin(a) < 0.0:
				continue
			for r: float in [0.046, 0.056, 0.066]:
				var d := Vector2(cos(a), sin(a)) * r * iod
				if absf(d.y) > gap * 0.42:
					continue
				var s := _px(img, c + d)
				ring.append(Vector4(s.r, s.g, s.b, s.get_luminance()))
		if ring.size() < 14:
			continue
		ring.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)
		var sum := Vector3.ZERO
		var lo := int(ring.size() * 0.30)
		var hi := int(ring.size() * 0.70)
		for k in range(lo, hi):
			sum += Vector3(ring[k].x, ring[k].y, ring[k].z)
		found.append(sum / (hi - lo))
	if not found.is_empty():
		var c := found[0] if found.size() == 1 else (found[0] + found[1]) * 0.5
		out["iris"] = Color(c.x, c.y, c.z)
	# Medidas em distância das pupilas, contra o rosto neutro médio das fotos oficiais.
	var ear := 0.0
	for e: Array in [[33, 133, 160, 144, 158, 153], [263, 362, 387, 373, 385, 380]]:
		ear += (q.call(e[2]).distance_to(q.call(e[3])) + q.call(e[4]).distance_to(q.call(e[5]))) / (4.0 * q.call(e[0]).distance_to(q.call(e[1])))
	var brow: float = ((q.call(33) + q.call(133) - q.call(107) - q.call(66)).length() + (q.call(263) + q.call(362) - q.call(336) - q.call(296)).length()) * 0.25 / iod
	var mid: Vector2 = (q.call(13) + q.call(14)) * 0.5
	var ends: Vector2 = (q.call(61) + q.call(291)) * 0.5
	out["ar"] = Vector4(ear, brow, (mid.y - ends.y) / iod, q.call(13).distance_to(q.call(14)) / iod)


static func _px(img: Image, p: Vector2) -> Color:
	return img.get_pixel(clampi(int(p.x), 0, img.get_width() - 1), clampi(int(p.y), 0, img.get_height() - 1))


# --- Pescoço --------------------------------------------------------------------------------------

## A meia largura do pescoço (dm). A tinta do busto foi tentada e saiu: a foto some em degradê logo
## abaixo do pescoço e só chegavam retalhos ao boneco.
static func _neck(img: Image, pts: PackedVector2Array, field: Dictionary, out: Dictionary) -> void:
	# Sem recorte não dá para separar o pescoço do fundo.
	if img.get_pixel(1, 1).a > 0.5:
		return
	var m := _front(pts)
	var size := img.get_size()
	var chin: Vector2 = pts[FacePoints.I[152]]
	var down := Vector2(0, 1).rotated(float(m[3]))
	var side := Vector2(1, 0).rotated(float(m[3]))
	var step: float = (m[2] as Vector2).y * 0.03
	var narrow: Array[float] = []
	# O queixo medido pode estar um pouco baixo: começa acima dele, onde a mandíbula é sempre mais larga.
	for row in range(-12, 17):
		var c := chin + down * step * row
		var half := [0.0, 0.0]
		var clean := true
		for s in 2:
			var n := 0
			while n < 220:
				var q := c + side * (n * 0.01 * (m[2] as Vector2).x * (1.0 if s == 0 else -1.0))
				if q.x < 1.0 or q.y < 1.0 or q.x >= size.x - 1.0 or q.y >= size.y - 1.0 or img.get_pixelv(Vector2i(q)).a < 0.5:
					break
				n += 1
			half[s] = n * 0.01
			var edge := c + side * ((n - 6) * 0.01 * (m[2] as Vector2).x * (1.0 if s == 0 else -1.0))
			if _prob(field, edge) > 0.35 or n >= 220:
				clean = false
		if clean and minf(half[0], half[1]) > 0.35:
			narrow.append((half[0] + half[1]) * 0.5)
	# Cabelo solto ao lado do pescoço esconde a borda dele.
	var fall: Vector2 = out.get("queda", Vector2(8.0, 8.0))
	if narrow.size() >= 5 and minf(fall.x, fall.y) > 6.45:
		narrow.sort()
		out["pescoco"] = narrow[1]


## Leva o pescoço da malha à largura da foto. `span` é a distância do olho ao queixo na malha (dm).
static func fit_neck(d: HumanData, p: PackedVector3Array, j: PackedVector3Array, key: String, span: float) -> void:
	var pk := pack(key)
	if not pk.has("pescoco") or float(pk.get("queixo", 0.0)) < 0.5:
		return
	if pk.has("puro"):
		# A foto oficial foi medida inteira: a malha é lida do mesmo jeito, e o pescoço anda até a silhueta bater.
		var want := float(pk.pescoco)
		var eye := spans(d, p)
		var chin := eye.x - eye.y
		for turn in 3:
			var at := _neck_seen(d, p, chin)
			var q := p.duplicate()
			var k := j.duplicate()
			var step := 0.5 if want > at else -0.5
			d.morph(q, k, "neck-circ", step)
			var gain := (_neck_seen(d, q, chin) - at) / step
			if absf(want - at) < 0.008 or gain < 0.01:
				break
			d.morph(p, j, "neck-circ", clampf((want - at) / gain, -1.0, 1.0))
		return
	var goal: float = float(pk.pescoco) * clampf(span / float(pk.queixo), 0.9, 1.12)
	var ids: PackedInt32Array = HumanFit.bands(d).neck
	var now := 0.0
	for v in ids:
		now = maxf(now, absf(p[v].z))
	var slope: float = HumanFit._slope(d)["neck-circ"][7]
	if now < 0.1 or slope < 0.01:
		return
	# A lente e o trapézio da foto são outros: vai metade do caminho, com limite.
	d.morph(p, j, "neck-circ", clampf((goal / now - 1.0) * 0.6 / slope, -0.8, 0.8))


static var _nape := PackedInt32Array()


## Meia largura do pescoço como a foto de frente a vê (dm), da altura do queixo a um dedo embaixo dele.
static func _neck_seen(d: HumanData, p: PackedVector3Array, chin: float) -> float:
	# Vários retratos são lidos ao mesmo tempo: quem monta a tabela tranca os outros.
	_lock.lock()
	if _nape.is_empty():
		var found := {}
		for part: String in ["body", "head"]:
			for q in d.tris[part]:
				var v: int = d.rpos[q]
				# Do trapézio para baixo é ombro: quem tem o trapézio alto não tem por isso o pescoço grosso.
				if d.pos[v].y > 5.92 and d.pos[v].y < 6.75 and absf(d.pos[v].z) < 0.62 and d.pos[v].x < 1.2:
					found[v] = true
		_nape = PackedInt32Array(found.keys())
	_lock.unlock()
	var rows := PackedFloat32Array()
	rows.resize(3)
	for v in _nape:
		var q := p[v]
		var row := roundi((q.y - chin + 0.12) / 0.06)
		for r in range(maxi(0, row - 1), mini(3, row + 2)):
			if absf(q.y - chin + 0.12 - r * 0.06) < 0.05:
				rows[r] = maxf(rows[r], absf(q.z) * CAMERA / (CAMERA + 1.3 - q.x))
	return (rows[0] + rows[1] + rows[2]) / 3.0


# --- Cabelo --------------------------------------------------------------------------------------

## Contorno do crânio do molde visto de frente, por ângulo a partir do topo.
static func _skull_rim() -> PackedFloat32Array:
	_lock.lock()
	if _skull.is_empty():
		var d := HumanData.get_one()
		var out := PackedFloat32Array()
		out.resize(RIM)
		for q in d.tris["head"]:
			var p := d.pos[d.rpos[q]]
			if p.y < 6.9 or (absf(p.z) > 0.70 and p.y < 7.62):
				continue
			var a := atan2(p.z, p.y - RIM_Y)
			var i := roundi((a / RIM_A * 0.5 + 0.5) * (RIM - 1))
			if i >= 0 and i < RIM:
				out[i] = maxf(out[i], Vector2(p.z, p.y - RIM_Y).length())
		# Ângulos sem vértice ficam entre os vizinhos que têm.
		for i in RIM:
			if out[i] > 0.3:
				continue
			var a := i
			var b := i
			while a > 0 and out[a] <= 0.3:
				a -= 1
			while b < RIM - 1 and out[b] <= 0.3:
				b += 1
			var ra := out[a] if out[a] > 0.3 else out[b]
			var rb := out[b] if out[b] > 0.3 else ra
			out[i] = lerpf(ra, rb, float(i - a) / maxi(1, b - a))
		var even := out.duplicate()
		for i in range(1, RIM - 1):
			even[i] = maxf(out[i], (out[i - 1] + out[i + 1]) * 0.5)
		out = even
		_skull = out
	_lock.unlock()
	return _skull


## Do plano da frente do molde (z, y) para a foto: giro dos olhos e uma escala por eixo.
static func _front(pts: PackedVector2Array) -> Array:
	var at: PackedVector3Array = HumanScan._load_mesh().at
	var ang := (pts[FacePoints.I[473]] - pts[FacePoints.I[468]]).angle()
	var cm := Vector2.ZERO
	var cp := Vector2.ZERO
	var n := 0
	for id: int in FacePoints.I:
		if id < 468:
			cm += Vector2(-at[id].z, -at[id].y)
			cp += pts[FacePoints.I[id]].rotated(-ang)
			n += 1
	cm /= n
	cp /= n
	var s := Vector2.ZERO
	var t := Vector2.ZERO
	for id: int in FacePoints.I:
		if id < 468:
			var a := Vector2(-at[id].z, -at[id].y) - cm
			var b := pts[FacePoints.I[id]].rotated(-ang) - cp
			s += a * b
			t += a * a
	return [cm, cp, s / t, ang]


static func _to_photo(m: Array, z: float, y: float) -> Vector2:
	return ((Vector2(-z, -y) - (m[0] as Vector2)) * (m[2] as Vector2) + (m[1] as Vector2)).rotated(m[3])


static func _hair(flat: Image, img: Image, pts: PackedVector2Array, field: Dictionary, out: Dictionary) -> void:
	var m := _front(pts)
	var size := img.get_size()
	var col := PackedFloat32Array()
	col.resize(HW * HH * 4)
	var total := 0.0
	var mean := Vector3.ZERO
	var bright := 0.0
	var tone: Color = out.tom
	for y in HH:
		var my := lerpf(HY0, HY1, (y + 0.5) / HH)
		for x in HW:
			var mz := lerpf(HZ, -HZ, (x + 0.5) / HW)
			var p := _to_photo(m, mz, my)
			if p.x < 1.0 or p.y < 1.0 or p.x >= size.x - 1.0 or p.y >= size.y - 1.0:
				continue
			var c := img.get_pixelv(Vector2i(p))
			var k := smoothstep(0.55, 0.85, _prob(field, p)) * smoothstep(0.6, 0.95, c.a)
			# Pele entre os fios fica de fora da cor.
			var away := Vector3(c.r - tone.r, c.g - tone.g, c.b - tone.b).length()
			k *= smoothstep(0.05, 0.16, away)
			if my < 7.0 and absf(mz) < 0.75:
				k = 0.0
			var o := (y * HW + x) * 4
			col[o] = c.r * k
			col[o + 1] = c.g * k
			col[o + 2] = c.b * k
			col[o + 3] = k
			total += k
			var lit := k * (0.05 + c.get_luminance())
			mean += Vector3(c.r, c.g, c.b) * lit
			bright += lit
	out["fios"] = total / (HW * HH)
	if out.fios < 0.006:
		return
	mean /= bright
	out["cabelo"] = Color(mean.x, mean.y, mean.z)
	# Preenche o que a foto não mostra com a cor mais próxima, do detalhe para o largo.
	var fine := Image.create_from_data(HW, HH, false, Image.FORMAT_RGBAF, col.to_byte_array())
	var acc := col.duplicate()
	var side := Vector2i(HW, HH)
	for level in 5:
		side /= 2
		var small := fine.duplicate() as Image
		small.resize(maxi(3, side.x), maxi(3, side.y), Image.INTERPOLATE_BILINEAR if level < 1 else Image.INTERPOLATE_LANCZOS)
		small.resize(HW, HH, Image.INTERPOLATE_BILINEAR)
		var s := small.get_data().to_float32_array()
		for i in HW * HH:
			var o := i * 4
			var room := 1.0 - minf(1.0, acc[o + 3])
			if room <= 0.001 or s[o + 3] <= 0.004:
				continue
			var take := minf(room, s[o + 3] * 4.0) / s[o + 3]
			for c in 4:
				acc[o + c] += maxf(0.0, s[o + c]) * take
	# O brilho da luz de estúdio no fio não é cor: perto do branco ele volta para o tom do cabelo.
	var base_l := maxf(0.03, mean.dot(Vector3(0.3, 0.6, 0.1)))
	var bytes := PackedByteArray()
	bytes.resize(HW * HH * 4)
	for i in HW * HH:
		var o := i * 4
		var room := maxf(0.0, 1.0 - acc[o + 3])
		var div := acc[o + 3] + room
		var rgb := Vector3(acc[o] + mean.x * room, acc[o + 1] + mean.y * room, acc[o + 2] + mean.z * room) / div
		var l := maxf(0.01, rgb.dot(Vector3(0.3, 0.6, 0.1))) / base_l
		# O contraluz frio pinta de azul a lateral raspada. Cabelo tingido de azul fica como está.
		var cold := smoothstep(0.0, 0.05, (rgb.z - rgb.x) / maxf(0.02, rgb.x + rgb.y + rgb.z)) if mean.z < mean.x * 1.05 else 0.0
		rgb = rgb.lerp(mean * minf(l, 1.0), cold)
		l = lerpf(l, minf(l, 1.0), cold)
		if l > 1.0:
			rgb = rgb.lerp(mean * l, smoothstep(1.2, 2.4, l) * 0.7) * (1.0 + (l - 1.0) * 0.45) / l
		for c in 3:
			bytes[o + c] = clampi(int(rgb[c] * 255.0), 0, 255)
		bytes[o + 3] = clampi(int(col[o + 3] * 255.0), 0, 255)
	var tex := Image.create_from_data(HW, HH, false, Image.FORMAT_RGBA8, bytes)
	tex.generate_mipmaps()
	# Queda ao lado do rosto: a altura mais baixa com cabelo de cada lado (x: lado direito dele, y: esquerdo).
	var fall := Vector2(7.2, 7.2)
	for y in HH:
		var my := lerpf(HY0, HY1, (y + 0.5) / HH)
		var a := 0.0
		var b := 0.0
		for x in HW:
			var mz := lerpf(HZ, -HZ, (x + 0.5) / HW)
			if absf(mz) > 0.62:
				if mz > 0.0:
					a += col[(y * HW + x) * 4 + 3]
				else:
					b += col[(y * HW + x) * 4 + 3]
		if a > 3.0:
			fall.x = minf(fall.x, my)
		if b > 3.0:
			fall.y = minf(fall.y, my)
	out["queda"] = fall
	out["cor_fios"] = tex
	# Silhueta: até onde o cabelo chega em cada direção, a partir do meio da cabeça.
	var reach := PackedFloat32Array()
	reach.resize(RIM)
	var cut := false
	for i in RIM:
		var a := (float(i) / (RIM - 1) * 2.0 - 1.0) * RIM_A
		var body := 0.0
		for s in range(30, 125):
			var q := Vector2(sin(a), cos(a)) * (s * 0.02)
			var p := _to_photo(m, q.x, q.y + RIM_Y)
			if p.y < 2.0:
				# A foto corta o alto do cabelo: quem diz a altura são os vizinhos. Se o fio acabou antes, a medida vale.
				if absf(a) < 1.2 and body >= (s - 2) * 0.02:
					cut = true
					reach[i] = -1.0
				break
			if p.x < 1.0 or p.x >= size.x - 1.0 or p.y >= size.y - 1.0 or (absf(a) > 1.9 and s > 75):
				break
			if img.get_pixelv(Vector2i(p)).a > 0.45:
				body = s * 0.02
				if _prob(field, p) > 0.4:
					reach[i] = body
		# Em volta do alto a borda do recorte é a do cabelo.
		if reach[i] >= 0.0 and absf(a) < 1.25:
			reach[i] = body
	if cut:
		var tall := 0.0
		for v in reach:
			tall = maxf(tall, v)
		for i in RIM:
			if reach[i] < 0.0:
				reach[i] = tall
	reach = _smooth(reach, RIM, 1, 1, 1, 1)
	for i in RIM:
		reach[i] /= 9.0
	# Com a luz forte numa têmpora a foto não acha fio daquele lado e a nuca saía cortada ao meio.
	for i in RIM / 2:
		var j := RIM - 1 - i
		var most := maxf(reach[i], reach[j])
		if minf(reach[i], reach[j]) < most * 0.6:
			reach[i] = most
			reach[j] = most
	out["raio"] = reach
	# Do olho ao queixo na foto, na mesma régua do raio: a proporção manda no alto do crânio.
	var eye := (pts[FacePoints.I[468]] + pts[FacePoints.I[473]]) * 0.5
	var drop := (pts[FacePoints.I[152]] - eye).rotated(-float(m[3])).y / (m[2] as Vector2).y
	var c0 := _to_photo(m, 0.0, RIM_Y)
	out["queixo"] = drop
	out["olho"] = (eye - c0).rotated(-float(m[3])).y / (m[2] as Vector2).y


## Separa o crânio do cabelo na silhueta. `top` é a altura do corte no alto e `face` a distância do
## olho ao queixo na malha, em dm. Devolve o alto do crânio acima do olho e o fio em volta da cabeça.
static func crown(p: Dictionary, top: float, face: float) -> Dictionary:
	var reach: PackedFloat32Array = p.get("raio", PackedFloat32Array())
	if reach.size() != RIM or float(p.get("queixo", 0.0)) < 0.5:
		return {}
	var skull := _skull_rim()
	var mid := RIM / 2
	var high := (reach[mid - 2] + reach[mid] + reach[mid + 2]) / 3.0
	if high < 0.6:
		return {}
	# O alto da cabeça fica atrás do rosto e a foto o mostra um pouco menor.
	var ratio := (high + float(p.olho)) * DEEP / float(p.queixo)
	var bone := clampf(ratio * face - top, face * 0.93, face * 1.06)
	var k := (high - top) / skull[mid]
	var rim := PackedFloat32Array()
	rim.resize(RIM)
	for i in RIM:
		var a := (float(i) / (RIM - 1) * 2.0 - 1.0) * RIM_A
		var up := maxf(0.0, cos(a))
		rim[i] = clampf(reach[i] - skull[i] * lerpf(1.0, k, up), minf(0.05, top) * up + 0.012, RIM_MAX)
	rim[mid] = maxf(rim[mid], top)
	for i in RIM:
		rim[i] *= lerpf(0.45, 1.0, maxf(0.0, cos((float(i) / (RIM - 1) * 2.0 - 1.0) * RIM_A))) if rim[i] < 0.3 else 1.0
	if ratio * face - top > face * 1.06:
		# Cabelo muito alto: o que o crânio não alcança é fio.
		var extra := ratio * face - top - face * 1.06
		for i in RIM:
			rim[i] = minf(RIM_MAX, rim[i] + extra * maxf(0.0, cos((float(i) / (RIM - 1) * 2.0 - 1.0) * RIM_A)))
	var strip := Image.create_from_data(RIM, 1, false, Image.FORMAT_RF, rim.to_byte_array())
	return {"alto": bone, "contorno": strip}


## Do olho ao queixo e ao alto da cabeça na malha, em dm.
static func spans(d: HumanData, p: PackedVector3Array) -> Vector3:
	var chin := INF
	var top := -INF
	var eye := 0.0
	var n := 0
	for q in d.tris["head"]:
		var v: int = d.rpos[q]
		var a := d.pos[v]
		if a.x > 1.15 and absf(a.z) < 0.12 and a.y < 6.4 and a.y > 6.0:
			chin = minf(chin, p[v].y)
		if a.y > 8.3:
			top = maxf(top, p[v].y)
	for q in d.tris["eyes"]:
		eye += p[d.rpos[q]].y
		n += 1
	eye /= maxi(1, n)
	return Vector3(eye, eye - chin, top - eye)


## O alto do crânio na altura do retrato. As raízes do cabelo andam junto.
static func fit_crown(d: HumanData, p: PackedVector3Array, move: float) -> void:
	var done := {}
	for q in d.tris["head"]:
		var v: int = d.rpos[q]
		if done.has(v):
			continue
		done[v] = true
		var y := d.pos[v].y
		if y > 7.6:
			p[v].y += move * clampf((y - 7.6) / 0.88, 0.0, 1.0)


# --- Forma do retrato realista -------------------------------------------------------------------

## Os 60 pontos do retrato realista, já no quadro dele (0 a `px`).
static func studio_points(mesh: PackedVector2Array, framing: Vector2, px: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(FacePoints.COUNT)
	for id: int in FacePoints.I:
		var q := mesh[id] / 1024.0
		pts[FacePoints.I[id]] = Vector2(0.5 + (q.x - 0.5) * framing.x, framing.y + q.y * framing.x) * px
	return pts


static func studio_mesh(mesh: PackedVector2Array, framing: Vector2, px: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(mesh.size())
	for i in mesh.size():
		var q := mesh[i] / 1024.0
		out[i] = Vector2(0.5 + (q.x - 0.5) * framing.x, framing.y + q.y * framing.x) * px
	return out


## Desvio de cada ponto em relação ao molde, de frente. A profundidade vem dos rostos medidos: a
## mistura deles que mais se parece com o desenho de frente diz quanto o nariz e o queixo avançam.
## A forma do rosto do retrato realista. A foto inteira tem o enquadramento dela (mais perto, mais baixa
## quando o cabelo é alto); as pupilas voltam ao lugar da cabeça média antes da conta.
static func shape_of(recipe: Dictionary) -> PackedVector3Array:
	var studio: Script = load("res://scripts/generation/studio_portrait.gd")
	var mesh: PackedVector2Array = studio.ruler_mesh(recipe, studio.mesh_of(recipe))
	var canon: PackedVector2Array = studio.Bank.canon
	if recipe.has("pessoa") and mesh.size() > PUPILS[1]:
		var a := mesh[PUPILS[0]]
		var b := mesh[PUPILS[1]]
		var u := canon[PUPILS[0]]
		var v := canon[PUPILS[1]]
		var fit := Transform2D(0.0, Vector2.ONE * (v.distance_to(u) / maxf(1.0, b.distance_to(a))), 0.0, Vector2.ZERO)
		fit.origin = (u + v) * 0.5 - fit * ((a + b) * 0.5)
		mesh = fit * mesh
	return offsets(mesh, canon)


static func offsets(mesh: PackedVector2Array, canon: PackedVector2Array) -> PackedVector3Array:
	var f := HumanScan._people()
	var n := int(f.get("n", 0))
	if n == 0 or mesh.size() < n:
		return PackedVector3Array()
	var out := PackedVector3Array()
	out.resize(n)
	for i in n:
		var d := mesh[i] - canon[i]
		out[i] = Vector3(0.0, d.y * CANON_Y.x, -d.x * CANON_Z.x)
	# A cabeça média do retrato é a média das pessoas medidas, não o molde cru.
	var mean: PackedFloat32Array = f.mean
	var k := mini(int(f.k), 24)
	var base: PackedByteArray = f.base
	var left := PackedFloat32Array()
	left.resize(n * 3)
	for i in n:
		left[i * 3 + 1] = out[i].y
		left[i * 3 + 2] = out[i].z
	var depth := PackedFloat32Array()
	depth.resize(n)
	for c in k:
		var span := float(f.span[c])
		var at := c * n * 6
		var hit := 0.0
		var norm := 0.0
		for i in n:
			var by := base.decode_s16(at + i * 6 + 2) * span
			var bz := base.decode_s16(at + i * 6 + 4) * span
			hit += by * left[i * 3 + 1] + bz * left[i * 3 + 2]
			norm += by * by + bz * bz
		var top := absf(float(f.top[c])) * 127.0
		var w := clampf(hit / maxf(norm, 1e-9) * 0.8, -top, top)
		for i in n:
			depth[i] += base.decode_s16(at + i * 6) * span * w
			left[i * 3 + 1] -= base.decode_s16(at + i * 6 + 2) * span * w
			left[i * 3 + 2] -= base.decode_s16(at + i * 6 + 4) * span * w
	for i in n:
		out[i] += Vector3(mean[i * 3] + depth[i], mean[i * 3 + 1], mean[i * 3 + 2])
	return out


# --- A malha por cima do retrato -----------------------------------------------------------------

## Distância da câmera do retrato, em dm.
const CAMERA := 20.0
## Pontos de osso, que dizem para onde a cabeça do retrato está virada: sem sobrancelha, queixo nem barba.
const RIGID := [33, 133, 263, 362, 168, 6, 197, 195, 5, 4, 1, 2, 98, 327, 9, 8, 127, 356, 234, 454, 93, 323, 116, 345, 50, 280, 61, 291]


## Os 468 pontos do retrato e as duas pupilas na régua delas: origem entre os olhos, 1 é a distância entre elas.
static func ruled(mesh: PackedVector2Array) -> PackedVector2Array:
	var a := mesh[PUPILS[0]]
	var b := mesh[PUPILS[1]]
	var iod := maxf(1.0, a.distance_to(b))
	var out := PackedVector2Array()
	out.resize(mesh.size())
	for i in mesh.size():
		out[i] = (mesh[i] - (a + b) * 0.5) / iod
	return out


## Onde um ponto da cabeça (relativo ao meio dos olhos) cai no retrato. `v` é giro (3), lente e deslocamento (2).
static func _seen(x: Vector3, turn: Basis, v: PackedFloat64Array) -> Vector2:
	var q := turn * x
	return Vector2(-q.z, -q.y) * v[3] / (CAMERA - q.x) + Vector2(v[4], v[5])


static func _turn(v: PackedFloat64Array) -> Basis:
	var w := Vector3(v[0], v[1], v[2])
	return Basis.IDENTITY if w.length() < 1e-9 else Basis(w.normalized(), w.length())


## Giro, lente e posição da cabeça no retrato, pelos pontos de osso (Gauss-Newton). `level` segura a inclinação quando ela já
## é conhecida: a conta confunde nariz curto e arrebitado com queixo erguido.
static func pose_in(now: PackedVector3Array, eye: Vector3, goal: PackedVector2Array, level := NAN) -> PackedFloat64Array:
	var wide := absf(now[33].z - now[263].z) / maxf(0.1, goal[33].distance_to(goal[263]))
	var v := PackedFloat64Array([0.0, 0.0, 0.0, CAMERA / maxf(0.1, wide), 0.0, 0.0])
	for step in 8:
		var turn := _turn(v)
		var a := []
		var b := PackedFloat64Array()
		b.resize(6)
		for r in 6:
			var row := PackedFloat64Array()
			row.resize(6)
			a.append(row)
		var nudged := []
		for c in 6:
			var w := v.duplicate()
			w[c] += 1e-3 if c != 3 else 0.02
			nudged.append([w, _turn(w), 1e-3 if c != 3 else 0.02])
		for id: int in RIGID:
			var x := now[id] - eye
			var here := _seen(x, turn, v)
			var gap := goal[id] - here
			var g: Array[Vector2] = []
			for c in 6:
				g.append((_seen(x, nudged[c][1], nudged[c][0]) - here) / float(nudged[c][2]))
			for r in 6:
				b[r] += g[r].dot(gap)
				for c in 6:
					a[r][c] += g[r].dot(g[c])
		# A cabeça olha para a câmera: girar custa um pouco, para erro de forma não virar inclinação.
		for c in 3:
			a[c][c] += 0.10
			b[c] -= 0.10 * v[c]
		if not is_nan(level):
			a[2][2] += 400.0
			b[2] -= 400.0 * (v[2] - level)
		var x6 := _solve(a, b)
		for c in 6:
			v[c] += x6[c]
	return v


static func _solve(a: Array, b: PackedFloat64Array) -> PackedFloat64Array:
	var n := b.size()
	for c in n:
		var best := c
		for r in range(c + 1, n):
			if absf(a[r][c]) > absf(a[best][c]):
				best = r
		if absf(a[best][c]) < 1e-12:
			b.fill(0.0)
			return b
		var t: PackedFloat64Array = a[c]
		a[c] = a[best]
		a[best] = t
		var tb := b[c]
		b[c] = b[best]
		b[best] = tb
		for r in range(c + 1, n):
			var f: float = a[r][c] / a[c][c]
			if f == 0.0:
				continue
			for q in range(c, n):
				a[r][q] -= f * a[c][q]
			b[r] -= f * b[c]
	for r in range(n - 1, -1, -1):
		for q in range(r + 1, n):
			b[r] -= a[r][q] * b[q]
		b[r] /= a[r][r]
	return b


## Leva a malha já pronta até os pontos do retrato, vistos pela câmera dele. As formas anteriores dão a profundidade;
## esta conta acerta a altura do queixo, a boca fechada, a sobrancelha e o contorno, que erravam até 9 mm.
## `hair` é a altura do fio no alto da cabeça (dm); `level`, a inclinação do retrato quando é conhecida.
static func align(d: HumanData, p: PackedVector3Array, j: PackedVector3Array, pk: Dictionary, hair: float, level := NAN) -> void:
	var goal: PackedVector2Array = pk.get("pontos", PackedVector2Array())
	var m := HumanScan._load_mesh()
	if m.is_empty() or goal.size() <= PUPILS[1]:
		return
	var n: int = m.n
	var long_beard := smoothstep(0.2, 0.7, float(pk.get("barba_queda", 0.0)))
	var v := PackedFloat64Array()
	var eye := Vector3.ZERO
	for turn_no in 2:
		var now := HumanScan._on(m, p)
		eye = (j[d.joint_id["l-eye"]] + j[d.joint_id["r-eye"]]) * 0.5
		v = pose_in(now, eye, goal, level)
		var turn := _turn(v)
		var back := turn.inverse()
		var left := PackedVector3Array()
		left.resize(n)
		for i in n:
			var q := turn * (now[i] - eye)
			var k := v[3] / (CAMERA - q.x)
			var gap := (goal[i] - _seen(now[i] - eye, turn, v)) / k
			left[i] = (back * Vector3(0.0, -gap.y, -gap.x)).limit_length(0.22)
		HumanScan.seal(left)
		# Atrás da barba comprida ninguém vê o queixo: a foto manda só em parte.
		for id: int in HumanScan.JAW:
			left[id] *= 1.0 - 0.6 * long_beard
		HumanScan.pull(d, p, j, now, left)
	HumanScan.calm_lips(d, p)
	# O alto do crânio: o do retrato menos o fio, visto da mesma câmera.
	if float(pk.get("queixo", 0.0)) < 0.5 or not pk.has("raio"):
		return
	var reach: PackedFloat32Array = pk.raio
	var mid := RIM / 2
	var high := (reach[mid - 2] + reach[mid] + reach[mid + 2]) / 3.0
	if high < 0.6:
		return
	var want := (high + float(pk.olho)) / float(pk.queixo) * goal[152].y
	var span := spans(d, p)
	for pass_no in 3:
		var turn := _turn(v)
		var top := -INF
		var scale := 1.0
		for q in d.tris["head"]:
			var r := d.rpos[q]
			if d.pos[r].y < 8.0:
				continue
			var x := turn * (p[r] - eye)
			var k := v[3] / (CAMERA - x.x)
			if (x.y + hair) * k - v[5] > top:
				top = (x.y + hair) * k - v[5]
				scale = k
		var now_top := spans(d, p).z
		var aim := clampf(now_top + (want - top) / scale, span.y * 0.85, span.y * 1.07)
		if absf(aim - now_top) < 0.002:
			break
		fit_crown(d, p, aim - now_top)


# --- Ligação com o atleta ------------------------------------------------------------------------

static func key_of(f: Fighter, w: GameWorld) -> String:
	if f == null:
		return ""
	if RealPhotos.eligible(f, w):
		return RealPhotos.slug_of(f)
	# O estúdio troca o porte em sequência. Reaproveitar somente o mapa
	# da cabeça. A malha e o enquadramento continuam usando o visual todo.
	var face_look := f.look
	for key: String in ["physique", "calcao", "placa", Sculpt.BODY]:
		if face_look.has(key):
			if is_same(face_look, f.look):
				face_look = face_look.duplicate()
			face_look.erase(key)
	# A cabeça da luta pinta as tatuagens por cima; na imagem lida aparecem só as do pescoço.
	if face_look.has("tinta"):
		var near := (face_look.tinta as Array).filter(func(it: Dictionary) -> bool: return it.z == "neck")
		if near.size() != (face_look.tinta as Array).size():
			face_look = face_look.duplicate()
			face_look.tinta = near
			if near.is_empty():
				face_look.erase("tinta")
	return "g%d-%x" % [f.id, hash([f.face_seed, f.eth, face_look, f.look0])]


## O corte e a barba do boneco acompanham o retrato quando a ficha diz outra coisa: a foto baixada
## pode ser mais nova que o estudo do atleta.
static func restyle(look: Dictionary, key: String, female: bool) -> Dictionary:
	var p := pack(key)
	if not p.has("camadas"):
		return look
	var got := PhotoLayers.pick(p.camadas, female, look)
	var out := look.duplicate()
	# Black power e cacho armado enchem a foto, e a régua de comprimento se perde neles.
	if String(got.get("nivel_atual", "")) == "volume" and float(p.get("fios", 0.0)) > 0.06:
		got.erase("hs")
	# Lutadora prende o cabelo para lutar: o corte da ficha fica, a foto dá a cor.
	if female and look.has("hs"):
		got.erase("hs")
	# O retrato realista já nasceu da ficha: só o comprimento do cabelo pode divergir dela.
	if p.has("forma"):
		got.erase("bd")
		var falls := float(HairShape.of(int(p.get("corte", 0))).get("back", 0.0)) >= 0.2
		if not falls or String(got.get("nivel", "")) == "longo":
			got.erase("hs")
	# De frente a nuca comprida quase não aparece: a foto não desfaz o mullet que está na ficha.
	if got.has("hs") and nape_only(HairShape.of(int(look.get("hs", 0)))) and String(got.get("nivel", "")) != "longo":
		got.erase("hs")
	# Ruivo e loiro na máquina têm quase a cor da pele e a foto parece careca: vale o corte da ficha.
	if got.has("hs") and look.has("hs") and bool(HairShape.of(int(got.hs)).get("bald", false)) \
			and not bool(HairShape.of(int(look.hs)).get("bald", false)):
		got.erase("hs")
	for k: String in ["hs", "bd"]:
		if got.has(k):
			out[k] = got[k]
	return out


## Altura da linha do cabelo no meio da testa e na quina dela, em dm do molde.
static func brow_line(p: Dictionary) -> Vector2:
	var f: PackedFloat32Array = p.franja
	var half := LW / 2
	var mid := (f[half - 2] + f[half - 1] + f[half] + f[half + 1]) * 0.25
	var corner := 0.0
	for k in [4, 5]:
		corner += (f[half - 1 - k] + f[half + k]) * 0.25
	mid = clampf(mid, 7.75, 8.25)
	return Vector2(mid, clampf(corner, mid - 0.12, mid + 0.22))


## Expressão de repouso da foto, em pesos leves: olho mais fechado, testa franzida e canto da boca.
static func calm_of(key: String) -> Vector3:
	var a: Variant = pack(key).get("ar")
	# Com a malha por cima do retrato, a sobrancelha e a pálpebra já estão no lugar: somar o peso deixava todos bravos.
	if not (a is Vector4) or pack(key).has("pontos"):
		return Vector3.ZERO
	return Vector3(clampf((0.245 - a.x) / 0.11 * 0.45, 0.0, 0.40), clampf((0.335 - a.y) / 0.05 * 0.35, 0.0, 0.32),
			clampf((a.z - 0.022) / 0.05 * 0.35, 0.0, 0.30))


## Curto em cima e dos lados, comprido só atrás (mullet, moicano com nuca).
static func nape_only(hs: Dictionary) -> bool:
	return float(hs.get("back", 0.0)) >= 0.5 and float(hs.get("back", 0.0)) < 0.9 and float(hs.get("side", 1.0)) < 0.09 \
			and int(hs.get("bun", 0)) == HairShape.BUN_NONE and not bool(hs.get("strands", false)) and int(hs.get("rows", 0)) == 0


## Cor do fio solto: a do retrato quando ele foi lido, senão a da ficha.
static func fiber(r: Rig2D) -> Color:
	var p := pack(String(r.face.get("portrait_key", "")))
	return HumanDress.fiber_unlit(p.cabelo) if p.has("cabelo") else HumanDress.hair_tone(r.hair)


## A cor da íris para o globo 3D. Numa foto de 512 px a sombra dos cílios escurece a íris, então a
## claridade sobe um pouco; o matiz e a saturação são os da foto. A ficha só decide o empate.
static func iris_of(seen: Color, card: Color) -> Color:
	var v := clampf(seen.v * 1.10, 0.13, 0.62)
	# Íris cinza na foto pequena é reflexo do refletor: o matiz fica com a ficha e a claridade com a foto.
	# O castanho devolve metade do azul que devolve de vermelho. Perto da metade para cima o olho é claro, visto sob luz
	# quente: sai a cor da luz, e o azul e o verde do retrato chegam à luta.
	var light_eye := smoothstep(0.72, 0.84, seen.b / maxf(seen.r, 0.01))
	var sure := maxf(smoothstep(0.18, 0.42, seen.s), light_eye)
	seen = seen.lerp(Color(seen.r * 0.84, seen.g * 1.04, seen.b * 1.22), light_eye)
	v = lerpf(v, maxf(v, 0.40), light_eye)
	var pure := Color.from_hsv(seen.h, clampf(seen.s * 1.05, 0.08, 0.72), v)
	var known := Color.from_hsv(card.h, minf(card.s, 0.62), v)
	return known.lerp(pure, sure)


# --- Cortina de cabelo ---------------------------------------------------------------------------

## Azimutes e alturas do casco. O azimute 0 é o nariz; a altura vai de -60 a 90 graus.
const CASK_A := 48
const CASK_E := 24
const CASK_C := Vector3(0.42, 7.50, 0.0)


## O crânio deste atleta em volta do osso da cabeça, para as mechas compridas correrem por cima dele.
## `p` são os vértices do molde já no tamanho da luta e `origin` o osso da cabeça.
static func cask(d: HumanData, p: PackedVector3Array, origin: Vector3, unit: float, key: String) -> void:
	var pk := pack(key)
	if pk.has("franja") and (pk.has("cor_fios") or pk.has("puro")):
		pk["casco"] = cask_of(d, p, origin, unit)


static func cask_of(d: HumanData, p: PackedVector3Array, origin: Vector3, unit: float) -> Dictionary:
	var center := Vector3.ZERO
	var near := INF
	for q in d.tris["head"]:
		var v: int = d.rpos[q]
		var far := d.pos[v].distance_squared_to(Vector3(CASK_C.x, 8.45, 0.0))
		if far < near:
			near = far
			center = p[v] - Vector3(0.0, 8.45 - CASK_C.y, 0.0) * unit
	center.z = 0.0
	var grid := PackedFloat32Array()
	grid.resize(CASK_A * CASK_E)
	var seen := {}
	for q in d.tris["head"]:
		var v: int = d.rpos[q]
		# A orelha fica de fora: a mecha passa por cima dela.
		if seen.has(v) or (absf(d.pos[v].z) > 0.70 and d.pos[v].y < 7.62):
			continue
		seen[v] = true
		var o := p[v] - center
		var e := asin(clampf(o.y / maxf(o.length(), 1e-4), -1.0, 1.0))
		var i := posmod(roundi(atan2(o.z, o.x) / TAU * CASK_A), CASK_A)
		var j := roundi((e + PI / 3.0) / (PI * 5.0 / 6.0) * (CASK_E - 1))
		if j < 0:
			continue
		for di in range(-1, 2):
			var at := j * CASK_A + posmod(i + di, CASK_A)
			grid[at] = maxf(grid[at], o.length())
	# Perto do cocuruto quase nenhum ângulo tem vértice: vale a altura média dele, e os buracos entre
	# dois vértices ficam no meio dos dois.
	var top := 0.0
	var found := 0
	for at in range((CASK_E - 4) * CASK_A, CASK_E * CASK_A):
		if grid[at] > 0.0:
			top += grid[at]
			found += 1
	top = top / found if found > 0 else unit * 0.95
	for i in CASK_A:
		grid[(CASK_E - 1) * CASK_A + i] = top
		var above := CASK_E - 1
		for j in range(CASK_E - 2, -1, -1):
			if grid[j * CASK_A + i] <= 0.0:
				continue
			for k in range(j + 1, above):
				grid[k * CASK_A + i] = lerpf(grid[j * CASK_A + i], grid[above * CASK_A + i], float(k - j) / (above - j))
			above = j
		for j in above:
			grid[j * CASK_A + i] = grid[above * CASK_A + i]
	# Vértice isolado não faz degrau no cabelo.
	grid = _smooth_ring(grid)
	return {"grade": grid, "centro": center - origin, "osso": origin, "un": unit}


## Cabelo solto de quem não tem retrato: risca de lado, testa aberta e pontas na altura do peito.
static func styled(d: HumanData, p: PackedVector3Array, origin: Vector3, unit: float, seed_v: int) -> Dictionary:
	var fringe := PackedFloat32Array()
	fringe.resize(64)
	var part := 32.0 + (5.0 if seed_v % 2 == 0 else -5.0)
	for x in fringe.size():
		fringe[x] = 8.40 - absf(x + 0.5 - part) * 0.006
	var low := 4.95 + 0.35 * float(posmod(seed_v, 7)) / 6.0
	return {"casco": cask_of(d, p, origin, unit), "franja": fringe, "queda": Vector2(low, low)}


## Cabelo solto pelas medidas do barbeiro (`HairShape.barber`): a risca e a franja viram a linha da testa que
## `HumanLocks._curtain` lê, e o comprimento de cada lado cai do ponto em que o fio nasce.
static func barbered(d: HumanData, p: PackedVector3Array, origin: Vector3, unit: float, cut: Dictionary) -> Dictionary:
	var fringe := PackedFloat32Array()
	fringe.resize(64)
	var full := String(cut.franja) == "cheia"
	var aside := String(cut.franja) == "lateral"
	var tip := 8.12 - 0.088 * float(cut.frente)
	for x in fringe.size():
		var u := (x + 0.5) / fringe.size() - 0.5
		if full:
			fringe[x] = maxf(7.56, tip) + 0.10 * absf(u) + 0.035 * sin(x * 2.3) * (0.4 + float(cut.solta))
		elif aside:
			fringe[x] = clampf(lerpf(8.30, maxf(7.50, tip), smoothstep(-0.20, 0.16, u)), 7.50, 8.30)
		else:
			fringe[x] = 8.40 - absf(u - float(cut.risca)) * 0.4
	var skull := cask_of(d, p, origin, unit)
	return {"casco": skull, "franja": fringe, "queda": Vector2.ONE * cut_low(cut, 1.57), "corte": cut,
		"tronco": preload("res://scripts/ui/fight2d/hair_fall.gd").drape(d, p, skull.centro + origin, unit)}


## Altura (dm do molde) em que a mecha acaba naquele azimute.
static func cut_low(cut: Dictionary, az: float) -> float:
	var side := 8.20 - 0.095 * float(cut.lado)
	var nape := 7.35 - 0.098 * float(cut.nuca)
	var front := 8.15 - 0.090 * float(cut.frente)
	if cut.franja == "lateral":
		# A franja varrida passa por cima da sobrancelha e acaba na maçã do rosto: o olho fica livre.
		front = maxf(front, 7.42)
	return lerpf(lerpf(front, side, smoothstep(0.55, 1.10, az)), nape, smoothstep(1.75, 2.45, az))


static func _smooth_ring(g: PackedFloat32Array) -> PackedFloat32Array:
	for turn in 2:
		var out := g.duplicate()
		for j in CASK_E:
			for i in CASK_A:
				var sum := 0.0
				for d in range(-1, 2):
					sum += g[j * CASK_A + posmod(i + d, CASK_A)] + g[clampi(j + d, 0, CASK_E - 1) * CASK_A + i]
				out[j * CASK_A + i] = sum / 6.0
		g = out
	return g


static func cask_at(c: Dictionary, az: float, el: float) -> float:
	var g: PackedFloat32Array = c.grade
	var x := fposmod(az / TAU * CASK_A, CASK_A)
	var y := clampf((el + PI / 3.0) / (PI * 5.0 / 6.0) * (CASK_E - 1), 0.0, CASK_E - 1.001)
	var i := int(x) % CASK_A
	var j := int(y)
	var k := (i + 1) % CASK_A
	var t := x - floorf(x)
	return lerpf(lerpf(g[j * CASK_A + i], g[j * CASK_A + k], t), lerpf(g[(j + 1) * CASK_A + i], g[(j + 1) * CASK_A + k], t), y - j)
