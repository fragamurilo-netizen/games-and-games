extends Control
## O atleta de corpo inteiro ao lado dos rostos da seleção. O modelo é o mesmo da luta 3D,
## renderizado uma vez e guardado como imagem: percorrer o elenco não mantém corpos vivos na tela.
## Sem 3D no aparelho entra o corpo desenhado da ficha.
## Montar um corpo leva perto de um segundo. Ele é montado fora da linha principal, um por vez, e a lista continua
## respondendo; `waiting` avisa quem quer pôr outra imagem no lugar enquanto ele não chega.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const BackTasks := preload("res://scripts/core/back_tasks.gd")
## Quanto a escolha precisa parar antes de montar o corpo.
const REST := 0.12
const KEEP := 24
## A imagem de cada atleta fica guardada no disco, pronta: na segunda vez ela abre na hora, sem montar o corpo. Os
## vizinhos da escolha são preparados antes de o jogador chegar neles. No Android ela mora na pasta de cache do sistema,
## como os retratos, fora do backup.
static var SHELF: String = _shelf_dir()
const SHELF_MAX := 900
const SHELF_MAX_PHONE := 260
## As que já vêm no pacote do Windows, feitas por `tools/assar_elenco.gd` antes de exportar.
const PACKED := "res://data/elenco3d"
const KEEP_PC := 90
## Largura sobre altura da imagem.
const ASPECT := 0.62
const SIZES := [Vector2i(310, 500), Vector2i(446, 720), Vector2i(595, 960), Vector2i(868, 1400)]

## O corpo que esta figura pede ainda não está pronto (true) ou acabou de entrar (false).
signal waiting(on: bool)

static var _cache := {}
## O que está sendo montado agora, para qualquer figura: {tarefa, caixa de volta, atleta...}. Vazio, a vez está livre.
static var _job := {}
## Chaves que não deram imagem: não tentar de novo a cada quadro.
static var _spoiled := {}
static var _saves: Array[int] = []
## Figuras cujo atleta escolhido ainda falta: os vizinhos da outra esperam.
static var _urgent := {}

## Na seleção horizontal de PC a câmera sobe até a face e o lutador
## confirmado vira de perfil. A régua de altura segue comum aos dois.
var faceoff := false
## Vai para o cartaz: a luz de contorno é branca, que é a que sobra quando a foto vira duas tintas.
var printed := false
var side := 0
var _w: GameWorld
var _f: Fighter
var _guard := false
var _key := ""
var _tex: Texture2D
var _wait := 0.0
var _fade: Tween
var _flat: Control
var _soon: Array = []
## Altura do rival: os dois corpos dividem a mesma régua.
var rival_cm := 0:
	set(v):
		rival_cm = v
		queue_redraw()


func _init(corner := 0) -> void:
	side = corner
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(_fit_flat)
	# O Godot liga o processamento ao entrar na cena; só interessa com um corpo na fila.
	ready.connect(func(): set_process(_wait > 0.0))


static func solid() -> bool:
	if AppSettings.no_rigs or DisplayServer.get_name() == "headless":
		return false
	return not (OS.has_feature("mobile") and Quality.current() == Quality.PERFORMANCE)


static func _shelf_dir() -> String:
	var system := OS.get_cache_dir() if OS.get_name() == "Android" else ""
	return system.path_join("elenco3d") if system.is_absolute_path() and system != "/" else "user://elenco3d"


static func forget() -> void:
	_cache.clear()
	_spoiled.clear()


## `guard` troca a pesagem pela guarda de combate.
func show_athlete(w: GameWorld, f: Fighter, guard := false) -> void:
	_w = w
	_f = f
	_guard = guard
	if f == null:
		_key = ""
		_urgent.erase(get_instance_id())
		_tex = null
		_drop_flat()
		queue_redraw()
		return
	var key := _name_of(w, f, guard)
	if key == _key:
		return
	# Só a pose mudou: o corpo que está na tela espera o outro.
	var same := _tex != null and _key.get_slice("|", 1) == key.get_slice("|", 1)
	_key = key
	_soon.clear()
	if _cache.has(key):
		_use(_cache[key])
		return
	if not same:
		if _tex != null or _flat != null:
			_to(0.0, 0.10)
		waiting.emit(solid())
	_urgent[get_instance_id()] = true
	_wait = REST
	set_process(true)


## Os próximos da roda, [mundo, atleta], na ordem em que podem ser escolhidos.
func warm(people: Array) -> void:
	_soon.clear()
	if not solid():
		return
	for item: Array in people:
		if item[1] != null and item[1] != _f:
			_soon.append(item)
	if not _soon.is_empty():
		if _cache.has(_key):
			_wait = 0.35
		set_process(true)


func _name_of(w: GameWorld, f: Fighter, guard: bool) -> String:
	var key := "%d|%d|%s|%d|%d|%d" % [w.get_instance_id(), f.id, f.last, hash(f.look), side, int(guard)]
	return key + "|pc%d%s" % [Quality.current(), "t" if printed else ""] if faceoff else key


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _f == null or not is_visible_in_tree():
		return
	if not solid():
		set_process(false)
		_paint_flat()
		return
	if _cache.has(_key) and _tex != _cache[_key]:
		_use(_cache[_key])
	# Nem com um corpo na montagem nem com um retrato na leitura: os dois passam pelas mesmas contas.
	if busy() or not HumanPortrait._queue.is_empty():
		return
	if _cache.has(_key) or _spoiled.has(_key):
		_urgent.erase(get_instance_id())
		if not _urgent.is_empty():
			return
	var next := _next_up()
	if next.is_empty():
		set_process(false)
		return
	var w: GameWorld = next[1]
	var f: Fighter = next[2]
	# O corpo usa o rosto lido do retrato, que sai em poucos décimos. Montar antes dele era montar duas vezes.
	var settled := HumanPortrait.ensure(f, w) or not HumanPortrait.usable(f, w)
	if not HumanPortrait._queue.is_empty():
		return
	_start(next[0], w, f, next[3], settled)


## Alguma figura está com um corpo na montagem.
static func busy() -> bool:
	return not _job.is_empty()


## O que falta: primeiro o atleta escolhido, depois os vizinhos. [chave, mundo, atleta, guarda]
func _next_up() -> Array:
	if not _cache.has(_key) and not _spoiled.has(_key):
		return [_key, _w, _f, _guard]
	while not _soon.is_empty():
		var key := _name_of(_soon[0][0], _soon[0][1], false)
		if not _cache.has(key) and not _spoiled.has(key):
			return [key, _soon[0][0], _soon[0][1], false]
		_soon.pop_front()
	return []


## Tudo o que o corpo usa entra no nome do arquivo: mudou o cabelo, o peso ou o calção, a imagem é outra.
func _shelf_name(w: GameWorld, f: Fighter, guard: bool) -> String:
	return _file_of(Rig2D.from_fighter(w, f, 1.0), "%d%d%d%s" % [side, int(guard), int(faceoff), "t" if printed else ""])


static func _file_of(rig: Rig2D, view: String) -> String:
	var parts := []
	for p: Dictionary in rig.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not p.name in ["dir", "pose"]:
			parts.append(var_to_str(rig.get(p.name)))
	return "%d-%s-%s" % [Portraits.VERSION, var_to_str(parts).md5_text(), view]


static func _shelf_path(file: String, level := -1) -> String:
	return "%s/%s-%d.webp" % [SHELF, file, level if level >= 0 else Quality.current()]


static func _from_shelf(file: String, level: int) -> Image:
	for path: String in [_shelf_path(file, level), "%s/%s.bin" % [PACKED, file]]:
		if not FileAccess.file_exists(path):
			continue
		var picture := Image.new()
		if picture.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) == OK and not picture.is_empty():
			picture.generate_mipmaps()
			return picture
	return null


static func _store(key: String, tex: Texture2D) -> void:
	_cache.erase(key)
	_cache[key] = tex
	while _cache.size() > (KEEP_PC if AppSettings.only_3d() else KEEP):
		_cache.erase(_cache.keys()[0])


## Fora da linha principal.
static func _put_on_shelf(picture: Image, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(SHELF)
	var mine := "%d-" % Portraits.VERSION
	var files := Array(DirAccess.get_files_at(SHELF))
	# Imagem de versão antiga não serve mais, e a prateleira não cresce sem fim.
	for old: String in files:
		if not old.begins_with(mine):
			DirAccess.remove_absolute(SHELF.path_join(old))
	var most := SHELF_MAX if AppSettings.only_3d() else SHELF_MAX_PHONE
	if files.size() > most:
		files.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(SHELF.path_join(a)) < FileAccess.get_modified_time(SHELF.path_join(b)))
		for old: String in files.slice(0, files.size() - most):
			DirAccess.remove_absolute(SHELF.path_join(old))
	# Com outro nome até o fim: quem procura a imagem não pega metade dela.
	picture.save_webp(path + ".tmp", true, 0.94)
	DirAccess.rename_absolute(path + ".tmp", path)


func _to(alpha: float, seconds: float) -> void:
	if _fade != null:
		_fade.kill()
	if not Anim.on() or not is_inside_tree():
		self_modulate.a = alpha
		return
	_fade = create_tween()
	_fade.tween_property(self, ^"self_modulate:a", alpha, seconds)


func _use(tex: Texture2D) -> void:
	_drop_flat()
	_tex = tex
	queue_redraw()
	self_modulate.a = 0.35
	_to(1.0, 0.16)
	_urgent.erase(get_instance_id())
	waiting.emit(false)


func _drop_flat() -> void:
	if is_instance_valid(_flat):
		_flat.queue_free()
	_flat = null


func _paint_flat() -> void:
	_drop_flat()
	_tex = null
	_flat = FightKit.body(_w, _f, maxi(220, int(size.y)))
	_flat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flat)
	_fit_flat()
	self_modulate.a = 1.0
	queue_redraw()


func _fit_flat() -> void:
	if not is_instance_valid(_flat):
		return
	var h := size.y * _scale()
	_flat.size = Vector2(maxf(h * 0.48, _flat.custom_minimum_size.x), h)
	_flat.position = Vector2((size.x - _flat.size.x) * 0.5, size.y - h)


func _scale() -> float:
	if _f == null:
		return 1.0
	return clampf(float(_f.height_cm) / maxf(_f.height_cm, rival_cm), 0.80, 1.0)


func _draw() -> void:
	if _tex == null or size.y < 8.0:
		return
	var h := size.y * _scale()
	var w := h * _tex.get_width() / _tex.get_height()
	draw_texture_rect(_tex, Rect2((size.x - w) * 0.5, size.y - h, w, h), false)


func _exit_tree() -> void:
	_urgent.erase(get_instance_id())


# --- Montagem -----------------------------------------------------------------------------------

## A imagem não depende da figura que pediu: trocada a escolha ou fechada a tela, ela vai para a memória e para o disco.
func _start(key: String, w: GameWorld, f: Fighter, guard: bool, settled: bool) -> void:
	var corner := side if guard or faceoff else -1
	var job := {"key": key, "w": w, "f": f, "guard": guard, "faceoff": faceoff, "printed": printed, "side": side, "corner": corner,
		"level": Quality.current(), "view": "%d%d%d%s" % [side, int(guard), int(faceoff), "t" if printed else ""],
		"named": Rig2D.from_fighter(w, f, 1.0) if settled else null, "rig": Studio._studio_rig(w, f, corner)}
	_job = job
	var out := {}
	job["out"] = out
	var tree := get_tree()
	job["beat"] = _tick.bind(tree)
	job["id"] = BackTasks.start(_prepare.bind(w, f, job.named, job.rig, job.view, corner, job.level, out), "atleta da seleção", out)
	tree.process_frame.connect(job.beat)


## Fora da linha principal: a imagem guardada ou, na primeira vez, o corpo.
static func _prepare(w: GameWorld, f: Fighter, named: Rig2D, rig: Rig2D, view: String, corner: int, level: int, out: Dictionary) -> void:
	if named != null:
		out["arquivo"] = _file_of(named, view)
		var kept := _from_shelf(out.arquivo, level)
		if kept != null:
			out["foto"] = kept
			return
	var box := Node3D.new()
	# A vez vale até a pose: ninguém passa pelas mesmas contas em outra linha enquanto isso (ver `studio_portrait._turn`).
	Human3D.gate.lock()
	Studio.build(w, f, box, corner, 0.0, rig)
	Human3D.gate.unlock()
	out["caixa"] = box


static func _tick(tree: SceneTree) -> void:
	if BackTasks.busy.has(_job.id) and not WorkerThreadPool.is_task_completed(_job.id):
		return
	tree.process_frame.disconnect(_job.beat)
	BackTasks.collect(_job.id)
	var out: Dictionary = _job.out
	if is_instance_valid(out.get("caixa")):
		_expose(tree, _job, out)
		return
	if out.has("foto"):
		_store(_job.key, ImageTexture.create_from_image(out.foto))
	else:
		_spoiled[_job.key] = true
	_job = {}


static func _expose(tree: SceneTree, job: Dictionary, out: Dictionary) -> void:
	var level: int = job.level
	var guard: bool = job.guard
	var faceoff_: bool = job.faceoff
	var vp := SubViewport.new()
	vp.own_world_3d = true
	# Uma imagem por escolha, com mais amostras que o visor em baixa.
	# O palco ao vivo continua no nível pedido pelo jogador.
	vp.size = SIZES[mini(level + int(faceoff_), Quality.ULTRA)]
	vp.handle_input_locally = false
	vp.transparent_bg = true
	vp.msaa_3d = Quality.MSAA[maxi(level, 1)]
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	tree.root.add_child(vp)
	var box: Node3D = out.caixa
	var actor: Node3D = box.get_child(0)
	vp.add_child(box)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var d := 1.0 if job.side == 0 else -1.0
	# Na pesagem os dois olham para a frente, um pouco para dentro. Na guarda, para o rival.
	var turn := 0.62 if guard else 0.24
	if faceoff_:
		turn = 0.96 if guard else 0.67
	Studio.frame(cam, actor, d * turn)
	var env := ArenaLight.environment(level, Color("#8FB4E8"), Color("#C8CCD2"))
	env.ambient_light_energy = 0.16 if faceoff_ else 0.23
	env.tonemap_exposure = 1.08
	env.glow_enabled = false
	cam.environment = env
	# A luz do canto vem de trás do ombro. O rosto e a parte de
	# dentro dos braços recebem branco, mesmo na guarda confirmada.
	var key_dir := Vector3(3.6, 2.9, -0.38 * d)
	Studio.key_light(_light(vp, key_dir, Color("#FFF3E8"), 1.68), level, cam.position.length())
	var fill := _light(vp, Vector3(0.3, 0.8, 3.0 * d), Color("#DBEAFF"), 0.49)
	fill.light_specular = 0.28
	var corner := Color.WHITE if job.printed else (Color("#FF795F") if job.side == 0 else Color("#70ADFF"))
	_light(vp, Vector3(-3.4, 1.2, -0.58 * d), corner, 1.78 if faceoff_ else 1.54)
	_light(vp, Vector3(-1.5, 2.7, -3.1 * d), Color("#F1F5FF"), 1.12)
	await RenderingServer.frame_post_draw
	_job = {}
	if not is_instance_valid(vp):
		return
	var picture := vp.get_texture().get_image()
	vp.queue_free()
	if picture == null or picture.is_empty():
		_spoiled[job.key] = true
		return
	if out.has("arquivo"):
		for id: int in _saves.duplicate():
			if not BackTasks.busy.has(id) or WorkerThreadPool.is_task_completed(id):
				BackTasks.collect(id)
				_saves.erase(id)
		_saves.append(BackTasks.start(_put_on_shelf.bind(picture.duplicate(), _shelf_path(out.arquivo, level)), "guardar atleta"))
	picture.generate_mipmaps()
	_store(job.key, ImageTexture.create_from_image(picture))


static func _light(vp: SubViewport, from: Vector3, tint: Color, power: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	vp.add_child(light)
	light.light_color = tint
	light.light_energy = power
	light.look_at_from_position(from, Vector3.ZERO)
	return light
