extends Control
## Desempenho: liga o nível gráfico inteiro (a parte que GraphicsQuality não conhece), mede e testa.
##   F3 mostra o medidor: quadros por segundo, 1% pior, tempo de CPU e GPU, chamadas, triângulos, memória de vídeo.
##   F9 roda o teste: uns 60 s passando pelos cinco níveis com a casa cheia, mostra o resultado e sugere um nível.
## Os números que valem são os do PC de quem joga; a nuvem não tem placa de vídeo.

const Kit = preload("res://scripts/reality/ui/kit.gd")
const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Pano = preload("res://scripts/reality/view/avatar_pano.gd")
const Options = preload("res://scripts/reality/ui/options.gd")
const LAJE := 3.36                    # até onde a parede esconde quem está atrás (mesma altura de house.gd)
const PLANOS := 4                     # câmeras por nível no teste
const PLANO_S := 3.0                  # segundos em cada câmera
const FOLGA_S := 1.0                  # começo de cada câmera que não conta (sombra e materiais se acertando)
const META_FPS := 60.0
const META_PIOR := 45.0

var g: Node                           # game.gd
var video: Dictionary = {}            # opções de vídeo do jogador
var _painel: PanelContainer
var _txt: Label
var _t := 0.0
var _ult := 0
var _ms := PackedFloat32Array()       # últimos quadros, em milissegundos
var _i := 0
var _dyn_t := 0.0
var _dyn := 1.0                       # fração da escala do nível
var _teste := false
var _lido := {}                       # resultado do teste: nível -> {fps, pior, gpu}
var _sugere := ""


# ------------------------------------------------------------------ nível gráfico

## Aplica o nível e tudo que acompanha. `house` pode ser nula. Vale na hora.
static func aplicar(vp: Viewport, house: Node, q: Dictionary = {}) -> void:
	if q.is_empty():
		q = GraphicsQuality.current()
	if q.is_empty():
		return
	GraphicsQuality.apply(vp, house, q)
	Avatar.lod_m = q.get("npc_lod_m", Avatar.lod_m)
	Avatar.face_m = float(q.get("npc_rosto_m", Avatar.face_m))
	var fino := clampi(int(q.get("efeitos", 2)), 0, 4)
	Pano.quality(fino)
	# meia resolução até o Ultra: a diferença some com o anti-serrilhado temporal e custa um quarto
	RenderingServer.environment_set_ssao_quality(fino as RenderingServer.EnvironmentSSAOQuality, fino < 4, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(mini(fino, 3) as RenderingServer.EnvironmentSSILQuality, true, 0.5, 4, 50.0, 300.0)
	var bruma: int = [48, 64, 64, 80, 112][fino]
	RenderingServer.environment_set_volumetric_fog_volume_size(bruma, bruma)
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X, Viewport.ANISOTROPY_16X][fino]


## Limite de quadros por segundo; 0 deixa livre (a sincronia com o monitor continua valendo).
static func limitar(fps: float) -> void:
	Engine.max_fps = int(fps)


## Paredes que escondem: o motor nem desenha a sala e as pessoas do outro lado. Só com a parede inteira de pé.
static func tapumes(house: Node3D) -> OccluderInstance3D:
	if house == null or house.layout == null:
		return null
	if house.has_node("Tapumes"):
		return house.get_node("Tapumes")
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for w: Dictionary in house.layout.walls:
		if w["kind"] == "vidro":
			continue
		var a: Vector2 = w["a"]
		var b: Vector2 = w["b"]
		var fora: bool = _fora(house, w["left"]) and _fora(house, w["right"])
		var h := 3.2 if fora else LAJE
		var k := v.size()
		v.append_array([Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y)])
		idx.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	if idx.is_empty():
		return null
	var o := ArrayOccluder3D.new()
	o.set_arrays(v, idx)
	var n := OccluderInstance3D.new()
	n.name = "Tapumes"
	n.occluder = o
	house.add_child(n)
	return n


static func _fora(house: Node3D, sala: String) -> bool:
	return sala == "" or bool((house.layout.rooms.get(sala, {}) as Dictionary).get("ext", false))


# ------------------------------------------------------------------ montagem

func setup(game: Node) -> void:
	g = game
	name = "Desempenho"
	mouse_filter = MOUSE_FILTER_IGNORE
	video = Options.load_options()["video"]
	limitar(video["limite"])
	tapumes(g.house)
	_painel = PanelContainer.new()
	_painel.add_theme_stylebox_override("panel", Kit.box(Color(Kit.DEEP, 0.88), 10, 0, Kit.LINE, 14))
	_painel.mouse_filter = MOUSE_FILTER_IGNORE
	_painel.position = Vector2(24, 300)
	_painel.visible = false
	_txt = Kit.label("", 19, Kit.WHITE, Kit.MONO)
	_painel.add_child(_txt)
	add_child(_painel)
	_ms.resize(1000)
	_ms.fill(0.0)
	_nivel.call_deferred()


func _enter_tree() -> void:
	if g != null:
		_nivel.call_deferred()


func _exit_tree() -> void:
	if _teste:
		_fim_do_teste()


func _notification(what: int) -> void:
	# o nível mudou no menu do jogo ou nas opções
	if what == GameOptions.NOTIFICATION_OPTIONS_CHANGED and g != null and is_inside_tree() and not _teste:
		_nivel.call_deferred()


func _nivel() -> void:
	if is_inside_tree() and g != null and not _teste:
		_dyn = 1.0
		aplicar(get_viewport(), g.house)
		_medir_gpu()


func _medir_gpu() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), _painel.visible or _teste or bool(video.get("dinamica", false)))


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo():
		return
	match (e as InputEventKey).keycode:
		KEY_F3:
			_painel.visible = not _painel.visible or _teste
			_medir_gpu()
			_escrever()
			get_viewport().set_input_as_handled()
		KEY_F9:
			testar()
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			if _sugere != "":
				GraphicsQuality.set_level(_sugere)
				_sugere = ""
				_lido = {}
				get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			if _teste or not _lido.is_empty():
				_teste = false
				_sugere = ""
				_lido = {}
				get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ medida

func _process(_dt: float) -> void:
	var agora := Time.get_ticks_usec()
	if _ult > 0:
		_ms[_i % _ms.size()] = (agora - _ult) / 1000.0
		_i += 1
	_ult = agora
	if g == null:
		return
	# com o corte de cima a parede desce: escondê-la atrás de um tapume inteiro sumiria com gente à vista
	var esconde: bool = not g.house._cut
	if get_viewport().use_occlusion_culling != esconde:
		get_viewport().use_occlusion_culling = esconde
	if bool(video.get("dinamica", false)) and not _teste:
		_resolucao()
	if _painel.visible:
		_t -= _dt
		if _t <= 0.0:
			_t = 0.5
			_escrever()


## [quadros por segundo, 1% pior] de uma lista de tempos em milissegundos.
static func conta(l: PackedFloat32Array) -> Array:
	if l.is_empty():
		return [0.0, 0.0]
	var o := l.duplicate()
	o.sort()
	var soma := 0.0
	for x in o:
		soma += x
	var n := maxi(1, ceili(o.size() * 0.01))
	var pior := 0.0
	for i in n:
		pior += o[o.size() - 1 - i]
	return [1000.0 * o.size() / maxf(soma, 0.001), 1000.0 * n / maxf(pior, 0.001)]


func _gpu() -> float:
	return RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())


func _cpu() -> float:
	return Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0


func _escrever() -> void:
	if _teste or not _painel.visible:
		return
	if not _lido.is_empty():
		return
	var vp := get_viewport()
	var rid := vp.get_viewport_rid()
	var c := conta(_ms.slice(0, mini(_i, _ms.size())))
	var tela := vp.get_window().size
	var esc := vp.scaling_3d_scale
	var des := RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	var tri := 0
	var cham := 0
	for tipo: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		tri += RenderingServer.viewport_get_render_info(rid, tipo as RenderingServer.ViewportRenderInfoType, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		cham += RenderingServer.viewport_get_render_info(rid, tipo as RenderingServer.ViewportRenderInfoType, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	_txt.text = "\n".join([
		"%3.0f quadros/s   1%% pior %3.0f" % [c[0], c[1]],
		"placa %5.1f ms   programa %4.1f ms   desenho %4.1f ms" % [_gpu(), _cpu(), des],
		"%d chamadas   %.2f milhões de triângulos" % [cham, tri / 1000000.0],
		"vídeo %.0f MB (texturas %.0f, malhas %.0f)" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0],
		"%s, %dx%d, cena a %d%%%s" % [GraphicsQuality.label(GraphicsQuality.current_id()), tela.x, tela.y, roundi(esc * 100.0), " (automática)" if bool(video.get("dinamica", false)) else ""],
		"%s (%s)" % [RenderingServer.get_video_adapter_name(), OS.get_name()],
		"versão %s   F3 fecha   F9 testa os níveis" % ProjectSettings.get_setting("application/config/version", "?")])


# ------------------------------------------------------------------ resolução automática

## Baixa a resolução da cena quando a placa não dá conta e sobe quando sobra. Muda pouco e devagar, para não piscar.
func _resolucao() -> void:
	_dyn_t += get_process_delta_time()
	if _dyn_t < 1.5:
		return
	_dyn_t = 0.0
	var ms := _gpu()
	if ms <= 0.0:
		return
	var alvo := 1000.0 / (float(video["limite"]) if float(video.get("limite", 0.0)) >= 30.0 else META_FPS)
	var antes := _dyn
	if ms > alvo * 0.95:
		_dyn = maxf(0.6, _dyn - (0.10 if ms > alvo * 1.3 else 0.05))
	elif ms < alvo * 0.72:
		_dyn = minf(1.0, _dyn + 0.05)
	if is_equal_approx(antes, _dyn):
		return
	var vp := get_viewport()
	var esc := float(GraphicsQuality.current().get("escala", 1.0)) * _dyn
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if esc >= 0.999 else Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = esc


# ------------------------------------------------------------------ teste

## As câmeras do teste: as três com mais gente em quadro e uma do jardim, onde a grama pesa.
func _planos() -> Array:
	var todos: Array = []
	var jardim := {}
	for c: Dictionary in g.house.camera_points():
		var n := 0
		var fwd: Vector3 = ((c["look"] as Vector3) - (c["pos"] as Vector3)).normalized()
		for a: Node3D in g.avatars.values():
			var d: Vector3 = a.global_position + Vector3.UP - (c["pos"] as Vector3)
			if a.visible and d.length() < 12.0 and d.normalized().dot(fwd) > 0.75:
				n += 1
		todos.append([n, c])
		if c["sala"] == "G" and jardim.is_empty():
			jardim = c
	todos.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array = []
	for t: Array in todos:
		if out.size() < PLANOS - (0 if jardim.is_empty() else 1) and t[1] != jardim:
			out.append(t[1])
	if not jardim.is_empty():
		out.append(jardim)
	return out


var _antes := {}


func testar(plano_s := PLANO_S) -> void:
	if _teste or g == null or g.s == null:
		return
	_teste = true
	_lido = {}
	_sugere = ""
	_painel.visible = true
	_medir_gpu()
	var vp := get_viewport()
	_antes = {"sinc": DisplayServer.window_get_vsync_mode(), "limite": Engine.max_fps, "cam": g.cam.process_mode, "olho": Avatar.view_cam}
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	g.cam.process_mode = Node.PROCESS_MODE_DISABLED
	g.house.set_cutaway(false)
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 900.0
	cam.attributes = g.cam.cam.attributes
	add_child(cam)
	cam.make_current()
	Avatar.view_cam = cam
	var planos := _planos()
	for id: String in GraphicsQuality.ORDER:
		if not GraphicsQuality.levels().has(id):
			continue
		aplicar(vp, g.house, GraphicsQuality.levels()[id])
		var l := PackedFloat32Array()
		var gpu := 0.0
		for c: Dictionary in planos:
			cam.fov = c["fov"]
			cam.position = c["pos"]
			cam.look_at(c["look"])
			g.house.set_focus(c["look"])
			_txt.text = "TESTE DE DESEMPENHO\n%s, %s\nnível %d de %d   Esc cancela" % [GraphicsQuality.label(id), c["nome"], GraphicsQuality.ORDER.find(id) + 1, GraphicsQuality.ORDER.size()]
			var ini := Time.get_ticks_usec()
			var ant := ini
			while _teste and Time.get_ticks_usec() - ini < plano_s * 1000000.0:
				await get_tree().process_frame
				var agora := Time.get_ticks_usec()
				if agora - ini > minf(FOLGA_S, plano_s * 0.4) * 1000000.0:
					l.append((agora - ant) / 1000.0)
					gpu += _gpu()
				ant = agora
			if not _teste or not is_inside_tree():
				break
		if not _teste or not is_inside_tree():
			break
		var r := conta(l)
		_lido[id] = {"fps": r[0], "pior": r[1], "gpu": gpu / maxf(1.0, l.size())}
	var inteiro := _teste
	cam.queue_free()
	_fim_do_teste()
	if inteiro:
		_mostrar()
	else:
		_lido = {}


func _fim_do_teste() -> void:
	_teste = false
	DisplayServer.window_set_vsync_mode(_antes["sinc"])
	Engine.max_fps = _antes["limite"]
	Avatar.view_cam = _antes["olho"]
	if g != null and is_instance_valid(g.cam):
		g.cam.process_mode = _antes["cam"]
		g.cam.cam.make_current()
		g.cam.set_mode(g.cam.mode)
	if is_inside_tree():
		_nivel()


## O nível mais bonito que ainda roda liso; se nenhum roda, o mais leve.
static func sugerir(r: Dictionary) -> String:
	var bom: String = GraphicsQuality.ORDER[0]
	for id: String in GraphicsQuality.ORDER:
		if r.has(id) and float(r[id]["fps"]) >= META_FPS and float(r[id]["pior"]) >= META_PIOR:
			bom = id
	return bom


func _mostrar() -> void:
	_sugere = sugerir(_lido)
	var gente: int = g.avatars.values().filter(func(a: Node3D) -> bool: return a.visible).size()
	var l := ["RESULTADO DO TESTE", "%s, %dx%d, %d pessoas" % [RenderingServer.get_video_adapter_name(), get_window().size.x, get_window().size.y, gente], ""]
	for id: String in _lido:
		var x: Dictionary = _lido[id]
		l.append("%-17s %4.0f quadros/s   1%% pior %4.0f   placa %5.1f ms%s" % [GraphicsQuality.label(id), x["fps"], x["pior"], x["gpu"], "  <" if id == _sugere else ""])
	l.append_array(["", "Sugestão: %s" % GraphicsQuality.label(_sugere), "Enter liga este nível   Esc fecha"])
	_txt.text = "\n".join(l)
	print(_txt.text)
	var f := FileAccess.open("user://vigiados/desempenho.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(_txt.text)
