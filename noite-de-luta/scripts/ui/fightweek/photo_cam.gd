extends Node
## Máquina fotográfica da cena 3D: fotografa uma pessoa só, recortada do fundo, com a pose daquele instante e a luz própria dela, sem
## mexer no que está na tela. Serve ao ensaio do cartaz e a qualquer retrato que o jogo queira guardar.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const M := ArenaBowl.METER
## Camada só de quem está sendo fotografado.
const ONLY := 1 << 17

var px := Vector2i(640, 720)
var _vp: SubViewport
var _cam: Camera3D
var _lamps: Array = []


## `left` e `right`: a cor do recorte de cada lado.
func open(view: Control, left := Color.WHITE, right := Color.WHITE) -> void:
	var level: int = view.quality.level
	if level < 2:
		px = Vector2i(480, 540)
	_vp = SubViewport.new()
	_vp.size = px
	_vp.world_3d = (view._view as SubViewport).find_world_3d()
	_vp.transparent_bg = true
	_vp.gui_disable_input = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.positional_shadow_atlas_size = 0
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.cull_mask = ONLY
	_cam.near = 0.3
	_cam.far = 120.0
	var env: Environment = (view._env as Environment).duplicate()
	env.glow_enabled = false
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_energy = 0.10
	env.tonemap_exposure = 1.16
	env.adjustment_contrast = 1.12
	_cam.environment = env
	_vp.add_child(_cam)
	_cam.current = true
	# As luzes do retrato moram na camada dele: a câmera da cena não as enxerga, e a foto não enxerga as da cena.
	(view.cam as Camera3D).cull_mask &= ~ONLY
	Studio.key_light(_lamp(view.room, Vector3(-2.5, 2.7, 2.1), Color("#FFF6EA"), 2.25), level, 60.0)
	_lamp(view.room, Vector3(2.8, 0.9, 2.2), Color("#DCE7F8"), 0.20)
	_lamp(view.room, Vector3(-3.0, 1.7, -2.2), left.lerp(Color.WHITE, 0.45), 2.1)
	_lamp(view.room, Vector3(3.0, 1.9, -2.0), right.lerp(Color.WHITE, 0.45), 2.3)


func _lamp(room: Node3D, from: Vector3, tint: Color, power: float) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.light_color = tint
	l.light_energy = power
	room.add_child(l)
	l.look_at_from_position(from, Vector3.ZERO)
	l.layers = ONLY
	_lamps.append(l)
	return l


func _exit_tree() -> void:
	for l: Node in _lamps:
		if is_instance_valid(l):
			l.queue_free()


## Fotografa `who` da cintura para cima, com as mãos dentro do quadro. `fov` grande aproxima a lente: o punho cresce.
## Devolve {"img": foto recortada, "span": metros que a altura mostra, "cx": quanto o quadro saiu do meio dele}, ou {} sem placa de vídeo.
func take(who: RefCounted, fov := 24.0) -> Dictionary:
	var tall: float = who.root.scale.y
	var spot := (who.at as Vector2) / M
	var low := 0.80 * tall
	var top := maxf((who.head as Vector3).y / M + 0.27, 1.50 * tall)
	var left := -0.40
	var right := 0.40
	for h: Vector3 in who.hands:
		top = maxf(top, h.y / M + 0.17)
		left = minf(left, h.x / M - spot.x - 0.17)
		right = maxf(right, h.x / M - spot.x + 0.17)
	var ratio := float(px.x) / px.y
	var span := maxf(top - low, (right - left) / ratio)
	var cx := (left + right) * 0.5
	_only(who.root, true)
	var half := tan(deg_to_rad(fov) * 0.5)
	var mid := Vector3(spot.x + cx, low + span * 0.5, spot.y)
	_cam.fov = fov
	_cam.look_at_from_position((mid + Vector3(0, 0, span * 0.5 / half)) * M, mid * M)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_instance_valid(_vp) or not is_inside_tree():
		return {}
	var img := _vp.get_texture().get_image()
	if is_instance_valid(who.root):
		_only(who.root, false)
	return {"img": img, "span": span, "cx": cx} if img != null and not img.is_empty() else {}


func _only(n: Node, on: bool) -> void:
	for c in n.get_children():
		if c is VisualInstance3D and not (c is Light3D):
			var v := c as VisualInstance3D
			v.layers = v.layers | ONLY if on else v.layers & ~ONLY
		_only(c, on)
