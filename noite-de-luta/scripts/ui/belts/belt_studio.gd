class_name BeltStudio
extends Node
## O estúdio que fotografa os cinturões 3D para os menus. Quem desenha pede a foto (`photo`) e recebe a textura
## ou nada; enquanto não sai, desenha o que tiver e se registra em `wait` para ser avisado. Cada foto é tirada uma
## vez: o arquivo é lido fora da linha principal, a cena vive dois quadros e a imagem fica guardada.
##
## Jeitos: "frente" (o cinturão aberto, 1 x 0,36), "placa" (só a peça do meio, 1 x 0,9), "capa" (de perto e de lado,
## com o couro perdendo o foco, 1 x 0,56), "ombro" e "ombro_dir" (em pé, da dobra do ombro até o pé da placa,
## 1 x 1,25), "pendurado" (em pé e inteiro, 1 x 2,6) e "cintura" e "cintura_esq" (fechado, visto de lado, com a placa
## virada para a direita ou a esquerda de quem olha) e "cintura_meio" (fechado, de frente), os três 1 x 0,8.

signal developed(key: String)

## Memória para fotos guardadas (bytes): no celular e no computador.
const BUDGET := [24_000_000, 96_000_000]
## Segundos sem pedido até soltar os desenhos 3D da memória.
const REST := 3.0
## Largura da foto para cada largura pedida: poucas medidas, para a mesma foto servir a muita gente.
const SIZES := [320, 640, 1100, 1800]
const ASPECT := {"frente": .36, "placa": .90, "capa": .56, "ombro": 1.25, "ombro_dir": 1.25, "pendurado": 2.6, "cintura": .8, "cintura_esq": .8, "cintura_meio": .8}
## Volta da cintura (mm) nos jeitos "cintura": o giro da placa, a largura que a foto cobre (m) e o passo para o lado.
const WAIST := 840.0
const WAIST_SHOTS := {"cintura": [.68, .345, .012], "cintura_esq": [-.68, .345, -.012], "cintura_meio": [0.0, .38, 0.0]}
## Quanto da largura de "cintura_meio" é corpo.
const WAIST_SPAN := .863

static var _me: BeltStudio
static var _photos := {}
static var _order: Array[String] = []
static var _bytes := 0
## Fotos que já saíram da memória do estúdio mas ainda estão com alguém (key -> WeakRef). Quem desenha guarda a sua:
## sem isto, uma tela com mais cinturões do que a memória aguenta pediria as mesmas fotos para sempre.
static var _lent := {}
static var _queue: Array[Dictionary] = []
static var _failed := {}

var _job := {}
var _task := -1
var _raw := {}
var _vp: SubViewport
## Quadro em que a foto recebe o acabamento (só a "capa"); nos outros jeitos é o próprio `_vp`.
var _out: SubViewport
var _step := 0
var _waited := 0
var _idle := 0.0
var _belt: Belt3D


## Sem placa de vídeo (testes, servidor) não há foto: quem pede fica com o desenho simples.
static func available() -> bool:
	return DisplayServer.get_name() != "headless" and BeltForge.has("jaula")


## `want`: shot, px, kind (ver BeltDesigns.of), vacant e info (name, division, nation, wins, word).
static func photo(look: Dictionary, want: Dictionary = {}) -> Texture2D:
	if look.is_empty() or not available():
		return null
	var key := key_of(look, want)
	if _photos.has(key):
		_order.erase(key)
		_order.append(key)
		return _photos[key]
	var lent: WeakRef = _lent.get(key)
	if lent != null:
		if lent.get_ref() != null:
			return lent.get_ref()
		_lent.erase(key)
	if _failed.has(key):
		return null
	for q: Dictionary in _queue:
		if q.key == key:
			return null
	if _me != null and is_instance_valid(_me) and _me._job.get("key", "") == key:
		return null
	_queue.append({"key": key, "look": look, "want": want})
	_open()
	return null


## A foto pedida ainda vai sair (falso quando não há estúdio ou quando ela falhou).
static func coming(look: Dictionary, want: Dictionary = {}) -> bool:
	return available() and not look.is_empty() and not _failed.has(key_of(look, want))


## Ainda há foto na fila ou no estúdio.
static func busy() -> bool:
	return not _queue.is_empty() or (_me != null and is_instance_valid(_me) and not _me._job.is_empty())


static func key_of(look: Dictionary, want: Dictionary) -> String:
	var info: Dictionary = want.get("info", {})
	return "%s|%s|%s%s|%s|%s|%d|%s|%s|%s" % [look.get("key", ""), look.get("name", ""), look.get("belt", {}), BeltDesigns.edits(look), MirrorWorld.active(), want.get("shot", "frente"),
		_size(int(want.get("px", 640))), want.get("kind", ""), want.get("vacant", false), info]


static func _size(px: int) -> int:
	for s: int in SIZES:
		if px <= s:
			return s
	return SIZES.back()


## Avisa `who` (redesenha, ou chama `then`) quando a próxima foto ficar pronta.
static func wait(who: CanvasItem, then := Callable()) -> void:
	_open()
	var call_ := (then if then.is_valid() else who.queue_redraw).unbind(1)
	if _me != null and not _me.developed.is_connected(call_):
		_me.developed.connect(call_, CONNECT_ONE_SHOT)


static func forget() -> void:
	_photos.clear()
	_order.clear()
	_bytes = 0
	_lent.clear()
	_failed.clear()


static func _open() -> void:
	if _me != null and is_instance_valid(_me):
		_me.set_process(true)
		return
	_me = BeltStudio.new()
	_me.name = "BeltStudio"
	_me.process_mode = Node.PROCESS_MODE_ALWAYS
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_me)


func _process(dt: float) -> void:
	if _job.is_empty():
		if _queue.is_empty():
			# As fotos ficam; os desenhos, que pesam mais, saem quando ninguém pede.
			_idle += dt
			if _idle > REST:
				BeltForge.rest()
				set_process(false)
			return
		_idle = 0.0
		_start(_queue.pop_front())
		return
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		BeltForge.keep(_raw)
		_raw = {}
		_build()
		return
	# Dois quadros com a marca já gravada; sem ela (falha da placa de vídeo), o que houver.
	_waited += 1
	if _belt.ink.texture != null or _waited > 40:
		_step += 1
	if _step >= (3 if _out == _vp else 5):
		_develop()


func _start(job: Dictionary) -> void:
	_job = job
	_step = 0
	_waited = 0
	var style := BeltDesigns.of(job.look, String(job.want.get("kind", "")))
	job.style = style
	# Uma foto pequena não precisa do atlas inteiro.
	job.small = _size(int(job.want.get("px", 640))) <= 320
	if String(style.id).is_empty():
		_done(null)
	elif BeltForge.ready(style.id, job.small):
		_build()
	else:
		_task = WorkerThreadPool.add_task(_read.bind(String(style.id), bool(job.small)), false, "cinturão")


func _read(id: String, small: bool) -> void:
	_raw = BeltForge.read(id, small)


func _build() -> void:
	var style: Dictionary = _job.style
	var b := Belt3D.make(style.id, _job.small)
	if b == null:
		_done(null)
		return
	var want: Dictionary = _job.want
	var shot := String(want.get("shot", "frente"))
	var w := _size(int(want.get("px", 640)))
	_belt = b
	_vp = SubViewport.new()
	_vp.size = Vector2i(w, roundi(w * float(ASPECT[shot])))
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.positional_shadow_atlas_size = 0
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_out = _vp
	if shot == "capa":
		_out = _finish(_vp)
		add_child(_out)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	_vp.add_child(cam)
	_vp.add_child(b)
	b.dress(vacant(style) if want.get("vacant", false) else style)
	b.mat.set_shader_parameter("luz", Vector3.ONE * 1.28)
	b.engrave(_job.look, BeltDesigns.inscription(want.get("info", {}), style), 1536 if w > 640 else 1024)
	aim(b, cam, shot)


static func _finish(from: SubViewport) -> SubViewport:
	var out := SubViewport.new()
	out.size = from.size
	out.transparent_bg = true
	out.gui_disable_input = true
	out.disable_3d = true
	out.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var pic := TextureRect.new()
	pic.texture = from.get_texture()
	pic.size = from.size
	pic.material = ShaderMaterial.new()
	pic.material.shader = load("res://scripts/ui/belts/belt_cover.gdshader")
	out.add_child(pic)
	return out


## Câmera e pose de cada jeito de fotografar.
static func aim(b: Belt3D, cam: Camera3D, shot: String) -> void:
	match shot:
		"placa":
			cam.fov = 8.0
			b.pose(b.showcase())
			var mm: Array = b.meta.campos.placa
			var span := maxf(float(mm[0]), float(mm[1]) / .90) * .001 * 1.03
			cam.position = Vector3(0, .05, span * .5 / tan(deg_to_rad(4.0)) + .02)
			cam.look_at(Vector3(0, 0, .02))
		"ombro", "ombro_dir":
			cam.fov = 7.0
			b.pose(b.hanging(shot == "ombro_dir"))
			cam.position = Vector3(0, .004, .150 / tan(deg_to_rad(3.5)))
			cam.look_at(Vector3(0, .004, 0))
		"capa":
			cam.fov = 26.0
			b.pose(b.showcase(900.0))
			b.rotation.z = -.20
			var to := Vector3(.118, -.016, -.015)
			cam.position = to + Vector3(.40, .10, .90).normalized() * (.225 / tan(deg_to_rad(13.0)))
			cam.look_at(to)
			b.environment("arena")
		"pendurado":
			cam.fov = 7.0
			b.pose(b.hanging())
			cam.position = Vector3(0, -.20, .17 / tan(deg_to_rad(3.5)))
			cam.look_at(Vector3(0, -.20, 0))
		"cintura", "cintura_esq", "cintura_meio":
			var turn: Array = WAIST_SHOTS[shot]
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			b.pose(b.standing(.001, WAIST))
			b.rotation.y = turn[0]
			cam.size = turn[1]
			cam.position = Vector3(turn[2], .05, 2.0)
			cam.rotation.x = -atan(.05 / 2.0)
		_:
			cam.fov = 17.0
			b.pose(b.showcase())
			# A placa alta (com um dedo de couro em volta) afasta a câmera em vez de sair cortada.
			var tall := (float(b.meta.campos.placa[1]) + 24.0) * .001 * 1.05 / float(ASPECT.frente)
			cam.position = Vector3(0, .16, 2.55 * maxf(1.0, tall / .762))
			cam.look_at(Vector3(0, -.004, 0))


## O cinturão sem dono: aço apagado e pedras sem cor.
static func vacant(style: Dictionary) -> Dictionary:
	var out := style.duplicate()
	out.a = BeltDesigns.METALS.chumbo
	out.b = BeltDesigns.METALS.negro
	out.stone = Color("#3A3C42")
	out.enamel = Color("#08080A")
	return out


func _develop() -> void:
	var img := _out.get_texture().get_image()
	if img == null or img.is_empty():
		_done(null)
		return
	img.generate_mipmaps()
	_done(ImageTexture.create_from_image(img))


func _done(tex: Texture2D) -> void:
	var key := String(_job.key)
	if tex != null:
		_photos[key] = tex
		_order.append(key)
		_bytes += _weight(tex)
		while _bytes > int(BUDGET[1 if PcAssets.on() else 0]) and _order.size() > 1:
			var old: String = _order.pop_front()
			_bytes -= _weight(_photos[old])
			_lent[old] = weakref(_photos[old])
			_photos.erase(old)
	else:
		_failed[key] = true
	if _vp != null:
		if _out != _vp:
			_out.queue_free()
		_vp.queue_free()
		_vp = null
		_out = null
		_belt = null
	_job = {}
	developed.emit(key)


static func _weight(tex: Texture2D) -> int:
	return tex.get_width() * tex.get_height() * 16 / 3


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _me == self:
		_me = null
