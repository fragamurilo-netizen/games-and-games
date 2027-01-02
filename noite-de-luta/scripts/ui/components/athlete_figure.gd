extends Control
## O atleta de corpo inteiro ao lado dos rostos da seleção. O modelo é o mesmo da luta 3D,
## renderizado uma vez e guardado como imagem: percorrer o elenco não mantém corpos vivos na tela.
## Sem 3D no aparelho entra o corpo desenhado da ficha.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
## Quanto a escolha precisa parar antes de montar o corpo.
const REST := 0.16
const KEEP := 14
## No computador a imagem de cada atleta fica guardada no disco, pronta: na segunda vez ela abre na hora, sem
## montar o corpo. Os vizinhos da escolha são preparados antes de o jogador chegar neles.
const SHELF := "user://elenco3d"
const SHELF_MAX := 900
## As que já vêm no pacote do Windows, feitas por `tools/assar_elenco.gd` antes de exportar.
const PACKED := "res://data/elenco3d"
const KEEP_PC := 90
## Largura sobre altura da imagem.
const ASPECT := 0.62
const SIZES := [Vector2i(310, 500), Vector2i(446, 720), Vector2i(595, 960), Vector2i(868, 1400)]

static var _cache := {}
static var _busy := false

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


static func forget() -> void:
	_cache.clear()


## `guard` troca a pesagem pela guarda de combate.
func show_athlete(w: GameWorld, f: Fighter, guard := false) -> void:
	_w = w
	_f = f
	_guard = guard
	if f == null:
		_key = ""
		_tex = null
		_drop_flat()
		queue_redraw()
		return
	var key := _name_of(w, f, guard)
	if key == _key:
		return
	_key = key
	_soon.clear()
	if not _cache.has(key):
		_take_from_shelf(key, w, f, guard)
	if _cache.has(key):
		_use(_cache[key])
		return
	if _tex != null or _flat != null:
		_to(0.0, 0.10)
	_wait = REST
	set_process(true)


## Os próximos da roda, [mundo, atleta], na ordem em que podem ser escolhidos. Só no computador.
func warm(people: Array) -> void:
	_soon.clear()
	if not AppSettings.only_3d() or not solid():
		return
	for item: Array in people:
		if item[1] != null and item[1] != _f:
			_soon.append(item)
	if not _soon.is_empty():
		_wait = maxf(_wait, 0.35)
		set_process(true)


func _name_of(w: GameWorld, f: Fighter, guard: bool) -> String:
	var key := "%d|%d|%s|%d|%d|%d" % [w.get_instance_id(), f.id, f.last, hash(f.look), side, int(guard)]
	return key + "|pc%d%s" % [Quality.current(), "t" if printed else ""] if faceoff else key


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _busy or _f == null or not is_visible_in_tree():
		return
	set_process(false)
	if not solid():
		_paint_flat()
		return
	if not _cache.has(_key):
		_render(_key, _w, _f, _guard)
		return
	while not _soon.is_empty():
		var next: Array = _soon.pop_front()
		var key := _name_of(next[0], next[1], false)
		if not _cache.has(key) and not _take_from_shelf(key, next[0], next[1], false):
			_render(key, next[0], next[1], false)
			return


## Tudo o que o corpo usa entra no nome do arquivo: mudou o cabelo, o peso ou o calção, a imagem é outra.
func _shelf_name(w: GameWorld, f: Fighter, guard: bool) -> String:
	var rig := Rig2D.from_fighter(w, f, 1.0)
	var parts := []
	for p: Dictionary in rig.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not p.name in ["dir", "pose"]:
			parts.append(var_to_str(rig.get(p.name)))
	return "%d-%s-%d%d%d%s" % [Portraits.VERSION, var_to_str(parts).md5_text(), side, int(guard), int(faceoff), "t" if printed else ""]


static func _shelf_path(file: String) -> String:
	return "%s/%s-%d.webp" % [SHELF, file, Quality.current()]


func _take_from_shelf(key: String, w: GameWorld, f: Fighter, guard: bool) -> bool:
	if not AppSettings.only_3d() or not solid():
		return false
	HumanPortrait.ensure(f, w)
	var file := _shelf_name(w, f, guard)
	var bytes := PackedByteArray()
	for path: String in [_shelf_path(file), "%s/%s.bin" % [PACKED, file]]:
		if FileAccess.file_exists(path):
			bytes = FileAccess.get_file_as_bytes(path)
			break
	var picture := Image.new()
	if bytes.is_empty() or picture.load_webp_from_buffer(bytes) != OK or picture.is_empty():
		return false
	picture.generate_mipmaps()
	_store(key, ImageTexture.create_from_image(picture))
	return true


static func _store(key: String, tex: Texture2D) -> void:
	_cache.erase(key)
	_cache[key] = tex
	while _cache.size() > (KEEP_PC if AppSettings.only_3d() else KEEP):
		_cache.erase(_cache.keys()[0])


func _put_on_shelf(picture: Image, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(SHELF)
	var mine := "%d-" % Portraits.VERSION
	var files := Array(DirAccess.get_files_at(SHELF))
	# Imagem de versão antiga não serve mais, e a prateleira não cresce sem fim.
	for old: String in files:
		if not old.begins_with(mine):
			DirAccess.remove_absolute(SHELF.path_join(old))
	if files.size() > SHELF_MAX:
		files.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(SHELF.path_join(a)) < FileAccess.get_modified_time(SHELF.path_join(b)))
		for old: String in files.slice(0, files.size() - SHELF_MAX):
			DirAccess.remove_absolute(SHELF.path_join(old))
	picture.save_webp(path, true, 0.94)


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


# O retrato pode terminar depois da troca de tela. A função estática
# invalida o cache mesmo quando o controle original já saiu da árvore.
static func _face_ready(ref: WeakRef, key: String) -> void:
	_cache.erase(key)
	var figure = ref.get_ref()
	if figure != null and figure._key == key and figure.is_inside_tree():
		figure._wait = 0.0
		figure.set_process(true)


func _render(key: String, w: GameWorld, f: Fighter, guard: bool) -> void:
	_busy = true
	# O rosto lido da foto chega depois, em segundo plano. Quando chega, o corpo é refeito.
	var settled := HumanPortrait.ensure(f, w, _face_ready.bind(weakref(self), key)) or not HumanPortrait.usable(f, w)
	var shelf := _shelf_path(_shelf_name(w, f, guard)) if AppSettings.only_3d() and settled else ""
	var level := Quality.current()
	var vp := SubViewport.new()
	vp.own_world_3d = true
	# Uma imagem por escolha, com mais amostras que o visor em baixa.
	# O palco ao vivo continua no nível pedido pelo jogador.
	vp.size = SIZES[mini(level + int(faceoff), Quality.ULTRA)]
	vp.handle_input_locally = false
	vp.transparent_bg = true
	vp.msaa_3d = Quality.MSAA[maxi(level, 1)]
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var actor := Studio.build(w, f, vp, side if guard or faceoff else -1)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var d := 1.0 if side == 0 else -1.0
	# Na pesagem os dois olham para a frente, um pouco para dentro. Na guarda, para o rival.
	var turn := 0.62 if guard else 0.24
	if faceoff:
		turn = 0.96 if guard else 0.67
	Studio.frame(cam, actor, d * turn)
	var env := ArenaLight.environment(level, Color("#8FB4E8"), Color("#C8CCD2"))
	env.ambient_light_energy = 0.16 if faceoff else 0.23
	env.tonemap_exposure = 1.08
	env.glow_enabled = false
	cam.environment = env
	# A luz do canto vem de trás do ombro. O rosto e a parte de
	# dentro dos braços recebem branco, mesmo na guarda confirmada.
	var key_dir := Vector3(3.6, 2.9, -0.38 * d)
	Studio.key_light(_light(vp, key_dir, Color("#FFF3E8"), 1.68), level, cam.position.length())
	var fill := _light(vp, Vector3(0.3, 0.8, 3.0 * d), Color("#DBEAFF"), 0.49)
	fill.light_specular = 0.28
	var corner := Color.WHITE if printed else (Color("#FF795F") if side == 0 else Color("#70ADFF"))
	_light(vp, Vector3(-3.4, 1.2, -0.58 * d), corner, 1.78 if faceoff else 1.54)
	_light(vp, Vector3(-1.5, 2.7, -3.1 * d), Color("#F1F5FF"), 1.12)
	await RenderingServer.frame_post_draw
	_busy = false
	if not is_instance_valid(self) or not is_instance_valid(vp):
		return
	var picture := vp.get_texture().get_image()
	vp.queue_free()
	if picture == null or picture.is_empty():
		return
	if shelf != "":
		_put_on_shelf(picture, shelf)
	picture.generate_mipmaps()
	var tex := ImageTexture.create_from_image(picture)
	_store(key, tex)
	if _key == key:
		_use(tex)
	if not _soon.is_empty() or not _cache.has(_key):
		set_process(true)


func _exit_tree() -> void:
	# Sair no meio de um quadro não pode travar a fila das outras telas.
	_busy = false


func _light(vp: SubViewport, from: Vector3, tint: Color, power: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	vp.add_child(light)
	light.light_color = tint
	light.light_energy = power
	light.look_at_from_position(from, Vector3.ZERO)
	return light
