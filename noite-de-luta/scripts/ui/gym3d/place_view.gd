extends Control
## O lugar em 3D e quem está nele. Cuida do quadro, da câmera que acompanha o atleta, do andar com colisão e de
## dizer com quem ou com que dá para interagir. Não sabe de carreira: quem manda é a tela (`place_screen.gd`).
signal near_changed(spot: Dictionary)
signal arrived(spot: Dictionary)

const Place := preload("res://scripts/ui/gym3d/place_set.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const M := ArenaBowl.METER
## Passo de passeio e passo de quem tem pressa, em metros por segundo.
const STROLL := 1.30
const BRISK := 2.35
const BODY_R := 0.27
## Inclinação da câmera: de quase no piso até olhando de cima.
const PITCH := Vector2(-0.62, 0.20)

var place: Place
var room: Node3D
var hero: Body
var people: Array[Body] = []
var cam: Camera3D
var quality: Quality
var busy := false ## alguma cena ou treino manda: o direcional não anda
var near := {}
var drive := Vector2.ZERO ## direcional da tela ou do controle, -1 a 1
var spin := Vector2.ZERO ## analógico direito
## Câmera de quem anda.
var yaw := 0.0
var pitch := -0.16
var zoom := 1.0

var _view: SubViewport
var _surface: TextureRect
var _lens: ShaderMaterial
var _env: Environment
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _rims: Array = []
var _burst: DirectionalLight3D
var _mark := Vector3.ZERO
var _since_look := 9.0
var _elapsed := 0.0
var _shot := {}
var _shot_w := 0.0
var _cut := true
var _grid: AStarGrid2D
var _path := PackedVector2Array()
var _goal := {}
var _walked := 0.0
var _foot := 0
var _probe := 0
var _shake := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func build(scene: Callable) -> void:
	quality = Quality.new(AppSettings.fight_quality, OS.has_feature("mobile"), AppSettings.graphics_profile())
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_view.msaa_3d = Quality.MSAA[quality.level]
	_view.mesh_lod_threshold = Quality.MESH_ERROR[quality.level]
	_view.positional_shadow_atlas_size = 0
	add_child(_view)
	_surface = TextureRect.new()
	_surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_surface.mouse_filter = MOUSE_FILTER_IGNORE
	_surface.texture = _view.get_texture()
	_surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_surface)
	_surface.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	room = Node3D.new()
	_view.add_child(room)
	cam = Camera3D.new()
	cam.near = 0.25
	cam.far = 260.0
	cam.current = true
	_view.add_child(cam)
	_lights()
	if AppSettings.cinema:
		var grade := ShaderMaterial.new()
		grade.shader = preload("res://scripts/ui/fight2d/broadcast_grade.gdshader")
		preload("res://scripts/ui/fight2d/arena_grade.gd").new().bind(grade)
		# Aqui a imagem é de jogo, não de transmissão: sem curva de lente nem canto escuro forte.
		grade.set_shader_parameter(&"air", 0.25)
		_surface.material = grade
		if quality.level < Quality.HIGH:
			grade.set_shader_parameter(&"sharp", -0.09)
	place = Place.new()
	place.level = quality.level
	room.add_child(place)
	scene.call(place)
	_map()
	resized.connect(_resize)
	_resize()


func _lights() -> void:
	_env = ArenaLight.environment(quality.level, Color("#9DB2CC"), Color("#B8B4AE"))
	_env.background_color = Color("#0B0C0F")
	_env.ambient_light_energy = 0.36
	_env.tonemap_exposure = 1.12
	_env.adjustment_contrast = 1.08
	_env.adjustment_saturation = 1.05
	_env.glow_enabled = AppSettings.cinema and quality.level >= Quality.HIGH
	cam.environment = _env
	_sun = _lamp(Vector3(2.6, 6.2, 3.4), Color("#FFEAD2"), 1.18)
	Studio.key_light(_sun, quality.level, 60.0)
	_fill = _lamp(Vector3(-3.4, 2.2, 2.0), Color("#C4D3EA"), 0.44)
	_rims = [_lamp(Vector3(-1.2, 3.4, -4.2), Color("#D9E6F8"), 0.95)]


## Luz de cena sobre quem está no palco, no estúdio ou no banheiro. O cenário tem as próprias lâmpadas; isto é só o corpo.
## `left`/`right`: recorte de cada lado, na cor do canto.
func mood(kind: String, left := Color.WHITE, right := Color.WHITE) -> void:
	while _rims.size() < 2:
		_rims.append(_lamp(Vector3(1.2, 3.4, -4.2), Color.WHITE, 0.0))
	match kind:
		"palco":
			_env.ambient_light_energy = 0.24
			_sun.light_color = Color("#FFF3E4")
			_aim(_sun, Vector3(0.9, 4.6, 4.4), 1.42)
			_fill.light_color = Color("#C9D6EE")
			_aim(_fill, Vector3(-2.6, 1.2, 3.4), 0.34)
			_rims[0].light_color = left.lerp(Color.WHITE, 0.45)
			_rims[1].light_color = right.lerp(Color.WHITE, 0.45)
			_aim(_rims[0], Vector3(-3.6, 2.8, -2.8), 1.25)
			_aim(_rims[1], Vector3(3.6, 2.8, -2.8), 1.25)
		"estudio":
			_env.ambient_light_energy = 0.20
			_sun.light_color = Color("#FFF8EF")
			_aim(_sun, Vector3(-2.4, 2.7, 2.2), 1.35)
			_fill.light_color = Color("#DCE6F6")
			_aim(_fill, Vector3(3.0, 1.4, 2.4), 0.36)
			_rims[0].light_color = left.lerp(Color.WHITE, 0.40)
			_rims[1].light_color = right.lerp(Color.WHITE, 0.40)
			_aim(_rims[0], Vector3(-3.0, 2.2, -2.6), 1.05)
			_aim(_rims[1], Vector3(3.0, 2.2, -2.6), 1.35)
		"quadra":
			# Sol alto pelo basculante e lâmpada de ginásio: claro, com um lado do corpo mais quente.
			_env.ambient_light_energy = 0.27
			_sun.light_color = left
			_aim(_sun, Vector3(-2.2, 5.0, 3.2), 1.16)
			_fill.light_color = Color("#BFD0E4")
			_aim(_fill, Vector3(3.2, 2.0, 1.6), 0.26)
			_rims[0].light_color = right
			_aim(_rims[0], Vector3(1.6, 3.6, -4.0), 0.90)
			_rims[1].light_energy = 0.0
		"arena":
			# Quem anda fora da jaula recebe a sobra da luz dela: topo duro, frente baixa e recorte frio.
			_env.ambient_light_energy = 0.17
			_sun.light_color = Color("#FFF6EA")
			_aim(_sun, Vector3(1.2, 6.4, 1.9), 1.20)
			_fill.light_color = Color("#9FB6DC")
			_aim(_fill, Vector3(-3.0, 1.6, 3.0), 0.28)
			_rims[0].light_color = left.lerp(Color.WHITE, 0.5)
			_rims[1].light_color = right.lerp(Color.WHITE, 0.5)
			_aim(_rims[0], Vector3(-3.2, 2.9, -3.0), 1.05)
			_aim(_rims[1], Vector3(3.4, 2.7, -2.6), 0.85)
		"quarto":
			_env.ambient_light_energy = 0.20
			_sun.light_color = Color("#FFE3BE")
			_aim(_sun, Vector3(2.4, 4.2, 1.6), 1.12)
			_fill.light_color = Color("#B9C8DA")
			_aim(_fill, Vector3(-2.4, 1.5, 2.6), 0.24)
			_rims[0].light_color = Color("#CFE0EA")
			_aim(_rims[0], Vector3(-2.2, 2.4, -3.0), 0.60)
			_rims[1].light_energy = 0.0


func _aim(l: DirectionalLight3D, from: Vector3, power: float) -> void:
	l.light_energy = power
	l.look_at_from_position(from, Vector3.ZERO)


## Flash de fotógrafo: clareia quem está na frente por um instante.
func pop(power := 1.0) -> void:
	if AppSettings.reduce_motion:
		return
	if _burst == null:
		_burst = _lamp(Vector3(-0.8, 1.7, 4.0), Color("#F2F6FF"), 0.0)
	_burst.light_energy = maxf(_burst.light_energy, 1.9 * power)


func _lamp(from: Vector3, tint: Color, power: float) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.light_color = tint
	l.light_energy = power
	room.add_child(l)
	l.look_at_from_position(from, Vector3.ZERO)
	return l


func _resize() -> void:
	if _view != null and size.x >= 2.0 and size.y >= 2.0:
		_view.size = quality.resolution(size, get_screen_transform().get_scale())
		_cut = true


# --- Gente -----------------------------------------------------------------------------------

func put_hero(b: Body, at: Vector2, face: float) -> void:
	hero = b
	b.place(at * M, face)
	b.pose()
	yaw = face
	_cut = true


func add_person(b: Body, at: Vector2, face: float) -> void:
	people.append(b)
	b.place(at * M, face)
	b.act_data["home"] = face
	b.pose()


func person(role: String) -> Body:
	for b in people:
		if b.role == role:
			return b
	return null


# --- Andar -----------------------------------------------------------------------------------

## Mapa do piso para o toque que manda andar até um lugar.
func _map() -> void:
	_grid = AStarGrid2D.new()
	var cell := 0.25
	var span := Vector2i(ceili(place.size.x / cell), ceili(place.size.z / cell))
	_grid.region = Rect2i(-span / 2, span)
	_grid.cell_size = Vector2(cell, cell)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for y in range(_grid.region.position.y, _grid.region.end.y):
		for x in range(_grid.region.position.x, _grid.region.end.x):
			var p := Vector2(x, y) * cell
			if place.keep_out(p, BODY_R + 0.04).distance_to(p) > 0.02:
				_grid.set_point_solid(Vector2i(x, y))


func _free_cell(p: Vector2) -> Vector2i:
	var at := Vector2i((p / 0.25).round()).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
	if not _grid.is_point_solid(at):
		return at
	for ring in range(1, 9):
		var best := at
		var gap := INF
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var q := (at + Vector2i(dx, dy)).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
				if not _grid.is_point_solid(q):
					var d := (Vector2(q) * 0.25).distance_to(p)
					if d < gap:
						gap = d
						best = q
		if gap < INF:
			return best
	return at


## Anda sozinho até `to` (metros). Chegando, vira para `goal.mark` e avisa em `arrived`.
func go_to(to: Vector2, goal := {}) -> void:
	var from := _free_cell(hero.at / M)
	_path = _grid.get_point_path(from, _free_cell(to))
	_goal = goal
	if _path.size() > 1:
		_path.remove_at(0)
	if _path.is_empty():
		_path = PackedVector2Array([to])


func halt() -> void:
	_path = PackedVector2Array()
	_goal = {}


func walking() -> bool:
	return not _path.is_empty()


func _step(delta: float) -> void:
	if hero == null:
		return
	var go := Vector2.ZERO
	var push := drive.limit_length(1.0)
	if hero.lead:
		hero.tick(delta, hero.will)
		return
	if not busy and push.length() > 0.12:
		halt()
		var ahead := Vector2(cos(yaw), sin(yaw))
		var side := Vector2(-ahead.y, ahead.x)
		var want := (ahead * -push.y + side * push.x).normalized()
		go = want * lerpf(STROLL, BRISK, smoothstep(0.35, 0.95, push.length())) * (0.55 + 0.45 * smoothstep(0.12, 0.35, push.length()))
	elif not _path.is_empty():
		var here := hero.at / M
		var next := _path[0]
		while _path.size() > 1 and here.distance_to(next) < 0.30:
			_path.remove_at(0)
			next = _path[0]
		var left := here.distance_to(next)
		if _path.size() == 1 and left < 0.10 or _goal.has("who") and here.distance_to((_goal.who.at as Vector2) / M) < 1.15:
			_arrive()
		else:
			go = (next - here).normalized() * minf(BRISK, 0.7 + left * 2.4 if _path.size() == 1 else BRISK)
	if go != Vector2.ZERO:
		hero.entry = "concentrado" if go.length() < 1.7 else "apressado"
		var was := hero.at / M
		var others: Array = []
		for b in people:
			others.append({"c": b.at / M, "r": 0.24})
		var to := place.keep_out(was + go * delta, BODY_R, others)
		go = (to - was) / maxf(delta, 0.001)
	hero.tick(delta, go * M)
	# Som do passo quando o pé pousa.
	_walked += hero.speed * delta / M
	if hero.speed > 2.0 and _walked > 0.74:
		_walked = 0.0
		AudioManager.play("passo", -23.0, 0.10)


func _arrive() -> void:
	var goal := _goal
	_path = PackedVector2Array()
	_goal = {}
	if goal.has("who"):
		hero.yaw = ((goal.who.at as Vector2) - hero.at).angle()
	elif goal.has("mark"):
		hero.yaw = ((goal.mark as Vector2) - hero.at / M).angle()
	arrived.emit(goal)


# --- Câmera ----------------------------------------------------------------------------------

## Plano fixo enquanto durar a conversa ou o treino. `from`/`to` no mundo (unidades), `fov` vertical.
func shot(from: Vector3, to: Vector3, fov := 38.0, cut := false) -> void:
	_shot = {"from": from, "to": to, "fov": fov}
	if cut:
		_shot_w = 1.0
		_cut = true


## O mesmo plano, mas gira em volta do alvo até achar um lado sem parede, aparelho nem gente na frente.
## `skip`: quem pode aparecer entre a câmera e o alvo (os próprios corpos da cena).
## Devolve onde a câmera ficou.
func frame_shot(from: Vector3, to: Vector3, fov := 38.0, skip: Array = [], cut := false) -> Vector3:
	var best := from
	var top := -INF
	var arm := from - to
	for turn: float in [0.0, 0.35, -0.35, 0.75, -0.75, 1.2, -1.2, 1.7, -1.7, 2.3, -2.3, PI]:
		var at := to + arm.rotated(Vector3.UP, turn)
		var open := minf(place.clear_line(to / M, at / M), to.distance_to(place.camera_room(to / M, at / M) * M) / maxf(0.01, to.distance_to(at)))
		for b in people:
			if b in skip or not b.root.visible:
				continue
			var near := Geometry2D.get_closest_point_to_segment(b.at, Vector2(to.x, to.z), Vector2(at.x, at.z))
			if near.distance_to(b.at) < 0.42 * M:
				open = minf(open, 0.72)
		var score := open - absf(turn) * 0.045
		if score > top:
			top = score
			best = to + arm.rotated(Vector3.UP, turn) * clampf(open - 0.05 if open < 1.0 else 1.0, 0.45, 1.0)
	shot(best, to, fov, cut)
	return best


func release_shot() -> void:
	_shot = {}


func kick_camera(power: float) -> void:
	if not AppSettings.reduce_motion:
		_shake = minf(1.0, _shake + power)


func look(by: Vector2) -> void:
	_since_look = 0.0
	yaw += by.x
	pitch = clampf(pitch - by.y, PITCH.x, PITCH.y)


func _camera(delta: float) -> void:
	if hero == null:
		return
	var tall := size.y > size.x
	_since_look += delta
	if spin.length() > 0.15 and not busy:
		look(spin * spin.length() * delta * 2.9)
	# Andando sem mexer na câmera, ela volta devagar para trás do atleta. De frente para a lente ela não gira.
	if not busy and hero.speed > 2.5 and _since_look > 0.9:
		var off := angle_difference(yaw, hero.yaw)
		if absf(off) < 2.35:
			yaw += off * (1.0 - exp(-delta * (1.15 if _path.is_empty() else 1.8)))
	var spot := Vector3(hero.at.x, 1.38 * M * hero.root.scale.y, hero.at.y)
	_mark = spot if _cut else _mark.lerp(spot, 1.0 - exp(-delta * 9.0))
	var far := (4.1 if tall else 3.45) * zoom * M
	var aim := Vector3(cos(yaw) * cos(pitch), sin(pitch), sin(yaw) * cos(pitch))
	var side := Vector3(-aim.z, 0, aim.x).normalized()
	var focus := _mark + side * (0.0 if tall else 0.34 * M) + Vector3.UP * (0.10 * M)
	var from := focus - aim * far
	from.y = clampf(from.y, 0.28 * M, (place.size.y - 0.25) * M)
	# Encostado na parede ou com um aparelho alto na frente da lente, a câmera chega mais perto até o limite em que o
	# atleta ainda cabe no quadro. O que sobrar entre os dois sai pelo plano de corte.
	var open := minf(place.clear_line(focus / M, from / M), focus.distance_to(place.camera_room(focus / M, from / M) * M) / maxf(0.01, focus.distance_to(from)))
	var least := (2.9 if tall else 2.35) / (4.1 if tall else 3.45)
	var held := maxf(open - 0.06, least)
	_reach = held if _cut else lerpf(_reach, held, 1.0 - exp(-delta * (9.0 if held < _reach else 2.6)))
	from = focus.lerp(from, minf(1.0, _reach))
	var span := focus.distance_to(from)
	cam.near = clampf(span - span * minf(1.0, open / maxf(0.01, _reach)) + 0.62 * M, 0.25, maxf(0.3, span - 0.62 * M)) if open < _reach else 0.25
	var fov := 57.0 if tall else 50.0
	_shot_w = move_toward(_shot_w, 0.0 if _shot.is_empty() else 1.0, delta * 2.3)
	if _shot_w > 0.0:
		cam.near = minf(cam.near, 0.6)
	if _shot_w > 0.0 and not _shot.is_empty():
		var k := 1.0 if AppSettings.reduce_motion else smoothstep(0.0, 1.0, _shot_w)
		from = from.lerp(_shot.from, k)
		focus = focus.lerp(_shot.to, k)
		fov = lerpf(fov, float(_shot.fov), k)
		_last_shot = _shot
	elif _shot_w > 0.0 and not _last_shot.is_empty():
		var k := 0.0 if AppSettings.reduce_motion else smoothstep(0.0, 1.0, _shot_w)
		from = from.lerp(_last_shot.from, k)
		focus = focus.lerp(_last_shot.to, k)
		fov = lerpf(fov, float(_last_shot.fov), k)
	if _shake > 0.002:
		_shake *= exp(-delta * 9.0)
		var t := Time.get_ticks_msec() * 0.001
		from += Vector3(sin(t * 61.0), sin(t * 73.0 + 1.0), cos(t * 67.0)) * 0.05 * _shake * M
	cam.fov = fov
	if from.distance_squared_to(focus) > 0.01:
		cam.look_at_from_position(from, focus)
	_cut = false


var _last_shot := {}
var _reach := 1.0


# --- Quadro ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _view == null or hero == null or not is_visible_in_tree():
		return
	_elapsed += delta
	var rate := 30.0 if quality.level <= Quality.BALANCED else 60.0
	if _elapsed + 0.0001 < 1.0 / rate:
		return
	var step := minf(0.08, _elapsed)
	_elapsed = 0.0
	if _burst != null and _burst.light_energy > 0.0:
		_burst.light_energy = maxf(0.0, _burst.light_energy * exp(-step * 11.0) - 0.01)
	_step(step)
	_crowd(step)
	_camera(step)
	_clear_lens()
	_notice()
	frame(step)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Gancho de quem herda ou escuta: roda uma vez por quadro desenhado.
var on_frame := Callable()


func frame(step: float) -> void:
	if on_frame.is_valid():
		on_frame.call(step)


func _crowd(delta: float) -> void:
	_probe += 1
	for i in people.size():
		var b := people[i]
		if b.lead:
			b.tick(delta, b.will)
			continue
		var gap := b.at.distance_to(hero.at) / M
		b.act_data["debt"] = float(b.act_data.get("debt", 0.0)) + delta
		# Quem está longe ou fora do quadro se mexe em menos quadros.
		var every := 1 if gap < 4.0 else (2 if gap < 8.0 else 3)
		if not cam.is_position_in_frustum(b.head) and gap > 1.6:
			every = 5
		if (_probe + i) % every != 0:
			continue
		var owed := float(b.act_data.debt)
		b.act_data.debt = 0.0
		# Quem está parado nota o atleta que chega perto.
		if not b.act_data.get("blind", false):
			b.gaze = hero.head if gap < 2.6 else Vector3.INF
		b.tick(owed)


## Quem pode ficar colado na lente (os dois de uma conversa).
var near_ok: Array = []


## Ninguém tapa a câmera com a nuca.
func _clear_lens() -> void:
	for b in people:
		if b.root != null:
			b.root.visible = near_ok.has(b) or cam.position.distance_to(b.head) > 1.25 * M


## O que está ao alcance: gente primeiro, depois aparelho.
func _notice() -> void:
	var found := {}
	if not busy:
		var here := hero.at / M
		var ahead := hero.facing()
		var best := INF
		for b in people:
			if b.role == "" or b.act_data.get("mute", false):
				continue
			var d := (b.at / M) - here
			var score := d.length() - 0.5 * maxf(0.0, ahead.dot(d.normalized()))
			if d.length() < 1.75 and score < best:
				best = score
				found = {"id": "gente", "who": b, "name": b.label, "at": b.at / M - d.normalized() * 1.05, "mark": b.at / M, "r": 1.7}
		for s: Dictionary in place.spots:
			if String(s.name) == "":
				continue
			var d := (s.at as Vector2).distance_to(here)
			if d < float(s.r) and d + 0.25 < best:
				best = d + 0.25
				found = s
	if found.get("id", "") != near.get("id", "") or found.get("who") != near.get("who") or found.get("at", Vector2.INF) != near.get("at", Vector2.INF) and found.get("id", "") != "gente":
		near = found
		near_changed.emit(near)
	elif not found.is_empty():
		near = found


## Onde um ponto do mundo aparece na tela; `Vector2.INF` quando está atrás da câmera.
func on_screen(at: Vector3) -> Vector2:
	if cam.is_position_behind(at):
		return Vector2.INF
	var p := cam.unproject_position(at)
	return p * size / Vector2(_view.size)


## O lugar ou a pessoa que o dedo apontou.
func picked(at: Vector2) -> Dictionary:
	var best := {}
	var gap := 58.0
	for b in people:
		if b.role == "":
			continue
		var p := on_screen(b.chest_at)
		if p != Vector2.INF and p.distance_to(at) < gap + 14.0:
			gap = p.distance_to(at)
			var d := ((b.at - hero.at) / M)
			best = {"id": "gente", "who": b, "name": b.label, "at": b.at / M - d.normalized() * 1.05, "mark": b.at / M, "r": 1.7}
	for s: Dictionary in place.spots:
		if String(s.name) == "":
			continue
		var p := on_screen(Vector3(s.mark.x, 1.2, s.mark.y) * M)
		if p != Vector2.INF and p.distance_to(at) < gap:
			gap = p.distance_to(at)
			best = s
	return best


## Ponto do piso embaixo do dedo, em metros.
func floor_at(at: Vector2) -> Vector2:
	var p := at * Vector2(_view.size) / size
	var from := cam.project_ray_origin(p)
	var ray := cam.project_ray_normal(p)
	if ray.y > -0.02:
		return Vector2.INF
	var hit := from + ray * (-from.y / ray.y)
	var half := Vector2(place.size.x, place.size.z) * 0.5
	return (Vector2(hit.x, hit.z) / M).clamp(-half, half)
