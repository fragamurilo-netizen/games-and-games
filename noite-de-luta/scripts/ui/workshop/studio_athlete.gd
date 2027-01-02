class_name StudioAthlete
extends StudioFace
## O atleta inteiro do criador de personagem. O corpo 3D acompanha a régua enquanto ela anda, e a câmera vai para a parte
## que está aberta. O retrato dos menus fica no canto: um toque troca os dois de lugar.
##
## O corpo é refeito numa tarefa por vez, fora da linha principal, sempre com o pedido mais novo: os do meio do caminho são
## pulados, e a imagem vai de um ao outro sem salto (`StudioMorph`). A cabeça da luta sai do retrato, que demora mais: com a
## mão mexendo ela usa um esboço da última leitura (`HumanPortrait.sketch`), e a leitura de verdade entra quando a mão para.

signal swapped
## O dedo bateu na pele, na aba das tatuagens: {z, s, x, y}, como numa peça de `look.tinta`.
signal skin_touched(place: Dictionary)
## Dois dedos com uma peça aberta: quanto ela cresceu e quantos graus girou.
signal pinched(grow: float, turn: float)

## Onde a câmera olha e quanto cabe. No corpo, em partes da altura dos olhos; na cabeça, em decímetros a partir deles,
## com o ângulo em que a parte aparece melhor.
const BackTasks := preload("res://scripts/core/back_tasks.gd")
const BODY_AT := {"Porte": [0.545, 1.25], "Proporções": [0.545, 1.25], "Ombros e peito": [0.815, 0.54], "Cintura e quadril": [0.635, 0.47], "Braços": [0.72, 0.59],
	"Pernas": [0.31, 0.69], "Mãos e pés": [0.31, 0.72], "Pele": [0.66, 0.8], "Tatuagens": [0.545, 1.25], "calcao": [0.595, 0.57]}
const HEAD_AT := {"Pessoa": [-1.0, 5.4, 0.3], "Formato": [-0.35, 3.9, 0.36], "Olhos": [0.0, 2.1, 0.1], "Nariz": [-0.35, 2.1, 0.4], "Boca": [-0.8, 2.1, 0.14],
	"Queixo": [-0.85, 2.8, 0.34], "Orelhas": [-0.25, 2.9, 1.1], "Pele": [-0.3, 3.4, 0.24], "Cabelo": [0.15, 4.0, 0.5], "Barba": [-0.7, 3.0, 0.3], "Maquiagem": [-0.25, 2.8, 0.12]}
## Do osso da cabeça até o meio dela, e daí até a pele do rosto.
const SKULL := 0.35
const SKIN := 0.45
## De que lado se vê melhor o que a régua muda.
const SIDE := {"dorsais": 0.82, "costas": 1.0, "trapezio": 0.9, "posterior": 0.8, "gluteos": 0.66, "panturrilha": 0.72, "panturrilha_alta": 0.72, "barriga": 0.5,
	"peito_fundo": 0.5, "triceps": 0.7, "pico": 0.25, "nariz_frente": 0.48, "giba": 0.42, "raiz": 0.45, "ponta_alta": 0.45, "queixo_frente": 0.5, "nuca": 0.5,
	"testa_reta": 0.5, "boca_frente": 0.5, "olhos_fundos": 0.36, "papada": 0.4, "maxilar_y": 0.3, "orelha_tam": 0.42, "orelha_fora": 0.0, "orelha_lobulo": 0.42,
	"canela": 0.3, "cauliflower": 0.42, "er": 0.42}
## Com outra pessoa no rosto, o esboço da anterior não serve: a cabeça espera a leitura.
const ANOTHER := ["gente", "studio_cast", "rosto", "base_visual"]

var _actor: Fighter
## O pedido mais novo, o que está sendo montado e o que já está no palco: {f, live}.
var _next := {}
var _job := {}
var _on_stage: Fighter
var _task := -1
var _sketching := false
var _made: Node3D
var _out := {}
## O corpo do palco e o de onde ele veio (`StudioMorph.record`), a passagem entre os dois e a régua que está andando.
var _rec := {}
var _was := {}
var _morph: StudioMorph
var _live := {}
var _took := 0.22
var _began := 0
## A última leitura de verdade do retrato, com a ficha de quando ela foi feita.
var _read_key := ""
var _read_look := {}
var _rest := -1.0
var _spec_mark := 0
var _spot: Array = []
var _head_spot := false
var _touch := {}
var _pressed_at := Vector2.INF
var _twist := 0.0
var _spread := 0.0
var _card := Panel.new()
var _card_button := Button.new()
## Na abertura o retrato ocupa o palco até o corpo ficar pronto com o rosto certo, e daí vai para o canto.
const PATIENCE := 5.0
var _patience := PATIENCE
var _spare: Node3D
var _shrink := 0.0
## Leituras feitas aqui: só a última fica no aparelho.
var _read_here: Array[String] = []


func _init() -> void:
	super()
	scene = FIGHT
	angle = 0.34


func cast(w: GameWorld, f: Fighter) -> void:
	super(w, f)
	scene = FIGHT


func scenes() -> Array:
	return []


func _ready() -> void:
	super()
	# O quadro do canto é uma foto 3x4: papel em volta, fundo escuro.
	var print_ := StyleBoxFlat.new()
	print_.bg_color = UIColors.INK_2
	print_.border_color = UIColors.L_SURFACE
	print_.set_border_width_all(3)
	_card.add_theme_stylebox_override(&"panel", print_)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_card_button.name = "TrocarRetrato"
	_card_button.flat = true
	_card_button.focus_mode = Control.FOCUS_NONE
	_card_button.tooltip_text = I18n.t("Trocar o retrato e o corpo de lugar")
	_card_button.accessibility_name = _card_button.tooltip_text
	for look: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		_card_button.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	_card_button.pressed.connect(swap)
	add_child(_card_button)
	_place()


## Trocar de lugar na tela tira e põe o palco na árvore sem perder o que está sendo montado. Só ao sumir de vez a tarefa
## fica para trás, e quem ela montou é jogado fora quando terminar.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	if is_instance_valid(_spare):
		_spare.free()
	if _ink_task >= 0 and BackTasks.busy.has(_ink_task):
		_left.append([_ink_task, {}])
	if _task >= 0:
		if not BackTasks.busy.has(_task):
			# O jogo está fechando e `drain` já recolheu a tarefa.
			if is_instance_valid(_out.get("caixa")):
				(_out.caixa as Node).free()
			return
		_left.append([_task, _out])
	if not _left.is_empty():
		var loop := Engine.get_main_loop() as SceneTree
		if loop != null and not loop.process_frame.is_connected(_sweep):
			loop.process_frame.connect(_sweep)
		if not BackTasks.leaving.has(_sweep):
			BackTasks.leaving.append(_sweep)


static var _left: Array = []


static func _sweep() -> void:
	for it: Array in _left.duplicate():
		if not BackTasks.busy.has(it[0]) or WorkerThreadPool.is_task_completed(it[0]):
			BackTasks.collect(it[0])
			if is_instance_valid(it[1].get("caixa")):
				(it[1].caixa as Node).free()
			_left.erase(it)
	var loop := Engine.get_main_loop() as SceneTree
	if _left.is_empty() and loop != null and loop.process_frame.is_connected(_sweep):
		loop.process_frame.disconnect(_sweep)


func swap() -> void:
	show_scene(PORTRAIT if scene == FIGHT else FIGHT)
	swapped.emit()


func show_scene(key: String) -> void:
	scene = key
	_sync_scene()
	_place()
	_shoot()


func _sync_scene() -> void:
	if _box == null:
		return
	for i in _cards.size():
		_cards[i].visible = i == _front
	mouse_default_cursor_shape = Control.CURSOR_DRAG


# --- O atleta ----------------------------------------------------------------------------------

## O atleta como ele está agora. `what` é a parte que mudou ("rosto", "corpo", "calcao" ou "" para tudo) e `k`, a régua que
## está andando, quando é uma.
func show_athlete(f: Fighter, what := "", k := "") -> void:
	var before := _actor
	_actor = Workshop.double_of(f)
	if _view == null:
		return
	set_process(true)
	if what == "tinta" and is_instance_valid(_model) and _task < 0 and _next.is_empty():
		# A tatuagem troca só a folha da pele, sem refazer o corpo.
		_ink_wait = true
		_rest = 0.4
		_ask_in = 0.3
		_live = {}
		return
	if what == "calcao" and is_instance_valid(_model) and _task < 0 and _next.is_empty() and _same_cloth(_actor):
		_rig = Studio._studio_rig(_world, _actor)
		_paint(true)
		_on_stage = _actor
		_shoot()
		return
	_rest = 0.4
	_ask_in = 0.1 if _ask_in < 0.0 else _ask_in
	if not is_instance_valid(_model):
		# Abrindo: a leitura do rosto e o retrato saem já.
		_rest = 0.0
		_ask_in = 0.0
	elif _follow(before, k):
		return
	_live = {}
	_ask(_actor)


func _ask(f: Fighter, live := {}) -> void:
	_next = {"f": f, "live": live}
	set_process(true)


## A mesma malha de pano: só cor e desenho mudaram.
func _same_cloth(f: Fighter) -> bool:
	if _on_stage == null:
		return false
	var cut := func(x: Fighter) -> Array:
		var r := Studio._studio_rig(_world, x)
		return [r.kit_cut, r.kit_length, r.kit_fit, r.kit_fabric, r.glove]
	return cut.call(f) == cut.call(_on_stage)


func wear(_kind_: String, _data_: Dictionary) -> void:
	pass


func _dress(_quick: bool) -> void:
	pass


func _draft() -> Fighter:
	return _actor if _actor != null else sample("m")


# --- Tatuagens ---------------------------------------------------------------------------------

var _ink_wait := false
var _ink_task := -1
var _ink_out := {}
## A pele do corpo que está no palco, para achar o lugar tocado e o da peça aberta.
var _skin: InkTouch
var _piece := {}


## A câmera vai até a peça `it`. {} volta ao quadro do grupo.
func face_piece(it: Dictionary) -> void:
	if it == _piece:
		return
	_piece = it.duplicate()
	if it.is_empty():
		_piece_at = []
		_aim_again()
	_ink_wait = true
	set_process(true)


var _piece_at := []
var _near := []
## Enquanto o dedo leva a peça: [onde ela está na tela, o lugar da pele ali]. [] sem dedo.
var _grip := []


## O quanto a peça anda na pele quando o dedo anda `by` na tela, em centímetros.
func _along(by: Vector2) -> Vector2:
	var body: Human3D = _model.get_meta("body")
	var at := body.skel.global_transform
	var k := _box.size / Vector2(_view.size)
	# A peça vai para a pele que está embaixo do dedo. Fora dela (o braço acaba, o tronco vira) vale a régua das vizinhas.
	if _grip.is_empty():
		_grip = [_cam.unproject_position(at * (_near[0][0] as Vector3)) * k, {}] if not _near.is_empty() else [Vector2.INF, {}]
		_grip[1] = _under(_grip[0])
	var last: Dictionary = _grip[1]
	_grip = [_grip[0] + by, _under(_grip[0] + by)]
	var way := InkTouch.slope(_near.map(func(it: Array) -> Array: return [_cam.unproject_position(at * (it[0] as Vector3)) * k, it[1]]))
	var guess: Vector2 = way[0] * by.x + way[1] * by.y if not way.is_empty() else by * float(_now[1]) / zoom / maxf(1.0, size.y) * 10.0
	if last.is_empty() or _grip[1].is_empty():
		return guess
	var step := Vector2(_grip[1].x - last.x, _grip[1].y - last.y)
	# Um salto é o dedo passando para outra dobra do corpo, não a peça andando.
	return step if step.length() < guess.length() * 3.0 + 0.3 else guess


## O lugar da pele da peça em mãos que aparece neste ponto do palco.
func _under(at: Vector2) -> Dictionary:
	if _skin == null or not at.is_finite() or _piece.is_empty():
		return {}
	var on := at * Vector2(_view.size) / _box.size
	var back := (_model.get_meta("body") as Human3D).skel.global_transform.affine_inverse()
	return _skin.hit(back * _cam.project_ray_origin(on), (back.basis * _cam.project_ray_normal(on)).normalized(), String(_piece.z))


## A tatuagem da mão aparece inteira: aqui o atleta fica sem luva.
func _bare_hands() -> void:
	var body: Human3D = _model.get_meta("body")
	if body.glove_mat != null:
		for mi: MeshInstance3D in body._skinned:
			if mi.material_override == body.glove_mat:
				mi.visible = _kind != "tinta"


func _pump_ink() -> void:
	if _ink_task >= 0:
		if not WorkerThreadPool.is_task_completed(_ink_task):
			return
		BackTasks.collect(_ink_task)
		_ink_task = -1
		if _ink_out.corpo == _model:
			_skin = _ink_out.pele
			if _ink_out.pintar:
				_press_ink(_ink_out.folha)
			if not _piece.is_empty() and not (_ink_out.onde as Array).is_empty():
				_fly(_ink_out.onde)
		_ink_out = {}
	if _ink_wait and _task < 0 and is_instance_valid(_model) and not _rec.is_empty():
		_ink_wait = false
		var rig := Studio._studio_rig(_world, _actor)
		_ink_out = {"corpo": _model, "pele": _skin, "pintar": _on_stage != _actor, "onde": [], "folha": null}
		_on_stage = _actor
		_ink_task = BackTasks.start(_work_ink.bind(rig, _skins() if _skin == null else [], _rec, _piece, _ink_out), "tatuagem do criador")


## Fora da linha principal.
static func _work_ink(rig: Rig2D, skins: Array, rec: Dictionary, it: Dictionary, out: Dictionary) -> void:
	if out.pele == null:
		out.pele = InkTouch.of(skins, rec.ossos, rec.base)
	if out.pintar:
		out.folha = HumanDress.ink_layer(rig)
	if not it.is_empty():
		out.onde = (out.pele as InkTouch).find(it)


## As malhas da pele: as que leem a folha das tatuagens.
func _skins() -> Array:
	var body: Human3D = _model.get_meta("body")
	var out := []
	for i in body.kept.size():
		for mi: MeshInstance3D in body._skinned:
			if _paints(mi, 0) and (body.kept[i][0] == mi.mesh or _morph != null and _morph.stands_for(mi, body.kept[i][0])):
				out.append(_rec.malhas[i])
	return out


func _paints(mi: MeshInstance3D, k: int) -> bool:
	var m := mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(k)
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.ends_with("human_skin.gdshader")


func _press_ink(sheet: Texture2D) -> void:
	var body: Human3D = _model.get_meta("body")
	for mi: MeshInstance3D in body._skinned:
		if not _paints(mi, 0):
			continue
		var m := (mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)) as ShaderMaterial
		m.set_shader_parameter("inked", sheet != null)
		if sheet != null:
			m.set_shader_parameter("ink_map", sheet)
			m.set_shader_parameter("ink_fit", InkSkin.BODY if sheet.has_meta("more") else 1.0)
	_shoot()


## De frente para a peça, com ela ocupando metade do quadro.
func _fly(where: Array) -> void:
	_near = where[2]
	# Com o dedo levando a peça, a câmera espera.
	if _drag:
		return
	_piece_at = where
	_aim_again()
	var body: Human3D = _model.get_meta("body")
	var out: Vector3 = body.skel.global_transform.basis * (where[1] as Vector3)
	if Vector2(out.x, out.z).length() > 0.25:
		var goal := atan2(out.z, out.x)
		if absf(wrapf(goal - angle, -PI, PI)) > 0.12:
			swing(goal)


func face_layer(l: Dictionary) -> void:
	if _kind == "tinta":
		face_piece(l)
	else:
		super(l)


func _tap(at: Vector2) -> void:
	if _skin == null or scene != FIGHT:
		return
	var on := at * Vector2(_view.size) / _box.size
	var back := (_model.get_meta("body") as Human3D).skel.global_transform.affine_inverse()
	var place := _skin.hit(back * _cam.project_ray_origin(on), (back.basis * _cam.project_ray_normal(on)).normalized())
	if not place.is_empty():
		skin_touched.emit(place)


# --- A régua que anda --------------------------------------------------------------------------

const RULES := {"c_": Sculpt.BODY, "r_": Sculpt.FACE}


## Montar um corpo leva alguns décimos de segundo, e o dedo não espera. Ao tocar numa régua o palco monta a ponta dela para
## o lado em que o dedo vai, e daí em diante o corpo anda no mesmo quadro, entre o de antes e o da ponta.
## `_live`: a régua, o valor de saída (`a`), o da ponta (`e`), o de agora (`v`) e o corpo de saída (`from`).
func _follow(before: Fighter, k: String) -> bool:
	var part := String(RULES.get(k.left(2), ""))
	if part == "" or before == null or _kind == "calcao":
		return false
	var key := k.substr(2)
	if _live.get("key", "") != key or _live.part != part:
		_live = {"part": part, "key": key, "a": _rule(before, part, key), "e": 0.0, "v": 0.0, "from": []}
	elif _live.has("solta"):
		return false
	_live.v = _rule(_actor, part, key)
	var a: float = _live.a
	# Perto de uma ponta, a outra serve para os dois lados.
	var e := -signf(a) if absf(a) > 0.7 else (1.0 if _live.v >= a else -1.0)
	if e != _live.e and (is_zero_approx(_live.e) or _way(_live, _live.v) < -0.2):
		_live.e = e
		var end := Workshop.double_of(_actor)
		end.look[part] = (end.look.get(part, {}) as Dictionary).duplicate()
		end.look[part][key] = e
		_ask(end, _live)
	return true


static func _rule(f: Fighter, part: String, key: String) -> float:
	return float((f.look.get(part, {}) as Dictionary).get(key, 0.0))


## Em que ponto do caminho entre o corpo de saída e o da ponta fica o valor `v`.
static func _way(live: Dictionary, v: float) -> float:
	return clampf((v - live.a) / (live.e - live.a), -0.45, 1.2)


## O que está à vista: dois corpos e o ponto entre eles.
func _seen_now() -> Array:
	return [_was, _rec, _morph.at if _morph != null else 1.0]


# --- Montagem ----------------------------------------------------------------------------------

func _pump() -> void:
	if _task >= 0 or _next.is_empty() or not is_inside_tree():
		return
	_job = _next
	_next = {}
	_began = Time.get_ticks_msec()
	var f: Fighter = _job.f
	var key := HumanPortrait.key_of(f, _world) if HumanPortrait.allowed(f, _world) else ""
	var from := HumanPortrait.pack(_read_key)
	var ready_ := HumanPortrait.pack(key)
	if key == "" or from.is_empty() or not ready_.is_empty() and not ready_.has(HumanPortrait.SKETCH):
		if not ready_.is_empty():
			_note(key, f)
		_build_it()
		return
	if is_instance_valid(_model) and ANOTHER.any(func(k: String) -> bool: return f.look.get(k) != _read_look.get(k)):
		# Outro rosto: o corpo antigo fica até a cabeça nova chegar.
		_job = {}
		return
	var changed := func(names: Array) -> bool: return names.any(func(k: String) -> bool: return f.look.get(k) != _read_look.get(k))
	_sketching = true
	_task = BackTasks.start(HumanPortrait.sketch.bind(key, from, Portraits.spec_of(_world, f), _tone(f.look), changed.call(["hs", "hc", "rosto_corte", "hair_tint", "hair_taper"]),
			changed.call(["bd", "rosto_pelos", "stubble_tone"])), "esboço do rosto")


## Quanto o tom de agora é do tom da última leitura, por canal.
func _tone(look: Dictionary) -> Vector3:
	if not look.has("sk") or not _read_look.has("sk") or is_equal_approx(float(look.sk), float(_read_look.sk)):
		return Vector3.ONE
	var a := FaceGen.skin_at(float(_read_look.sk))
	var b := FaceGen.skin_at(float(look.sk))
	return Vector3(b.r / maxf(a.r, 0.02), b.g / maxf(a.g, 0.02), b.b / maxf(a.b, 0.02))


func _note(key: String, f: Fighter) -> void:
	_read_key = key
	_read_look = f.look.duplicate()


func _build_it() -> void:
	var who: Fighter = _job.f
	if _loose:
		who = Workshop.double_of(who)
		who.look["placa"] = 0
	var rig := Studio._studio_rig(_world, who)
	# Com outra pose (as mãos no alto do calção) não há caminho de um corpo ao outro.
	var from := [] if _kind == "calcao" or _rec.is_empty() else _seen_now()
	var live: Dictionary = _job.live
	if not live.is_empty():
		if (live.from as Array).is_empty():
			live.from = from
		from = live.from
	elif AppSettings.reduce_motion:
		from = []
	_sketching = false
	_out = {}
	_task = BackTasks.start(_make.bind(_world, _job.f, rig, from, _out), "corpo do criador")


## Fora da linha principal.
static func _make(w: GameWorld, f: Fighter, rig: Rig2D, from: Array, out: Dictionary) -> void:
	var box := Node3D.new()
	Human3D.keep = true
	Studio.build(w, f, box, -1, 0.0, rig)
	Human3D.keep = false
	var model := box.get_child(0) as Node3D
	var now := StudioMorph.record(model)
	var was := StudioMorph.between(from[0], from[1], from[2]) if not from.is_empty() else {}
	out.merge({"ficha": now, "antes": was, "passagem": StudioMorph.weave(was, now, model), "caixa": box})


func _collect() -> void:
	BackTasks.collect(_task)
	_task = -1
	if _sketching:
		_build_it()
		return
	_made = _out.caixa
	_took = lerpf(_took, clampf((Time.get_ticks_msec() - _began) / 1000.0, 0.08, 0.5), 0.5)
	if is_instance_valid(_spare):
		_spare.free()
	var live: Dictionary = _job.live
	if not live.is_empty() and (not is_same(live, _live) or _out.passagem == null):
		# A mão já foi para outra régua, ou não há caminho até a ponta: este corpo não serve.
		_made.free()
		if is_same(live, _live):
			_live["solta"] = true
			_ask(_actor)
		return
	if not is_instance_valid(_model) and _patience > 0.0 and _read_key == "" and HumanPortrait.usable(_job.f, _world):
		# O corpo chegou antes do rosto: espera por ele fora do palco.
		_spare = _made
		return
	_put()


func _put() -> void:
	var opening := not is_instance_valid(_model)
	var live: Dictionary = _job.live
	var shown := 0.0
	if not live.is_empty() and live.has("no_palco"):
		# A mão passou para o outro lado: o valor à vista continua o mesmo, medido pela ponta nova.
		shown = _way(live, live.de + _morph.at * (live.no_palco - live.de))
	if is_instance_valid(_model):
		_view.remove_child(_model)
		_model.queue_free()
	_model = _made.get_child(0)
	_made.remove_child(_model)
	_made.free()
	_view.add_child(_model)
	_rec = _out.ficha
	_was = _out.antes
	_morph = _out.passagem
	_out = {}
	if not live.is_empty():
		live["no_palco"] = live.e
		live["de"] = live.a
	var body: Human3D = _model.get_meta("body")
	_rig = body.rig
	_on_stage = _job.f
	_skin = null
	_ink_wait = _kind == "tinta"
	_bare_hands()
	_job = {}
	if _kind == "calcao":
		_raise_hands(body)
		_rec = {}
	if _morph != null:
		_morph.step(shown)
	_aim_again()
	if opening:
		_now = _aim.duplicate()
		_shrink = 0.0 if AppSettings.reduce_motion else 1.0
		_place()
	_look()


## O corpo anda: atrás do dedo, ou até o fim da passagem.
func _walk(delta: float) -> void:
	if _morph == null:
		return
	var goal := 1.0
	var t := 1.0
	if _live.has("no_palco"):
		goal = clampf((_live.v - _live.de) / (_live.no_palco - _live.de), -0.45, 1.2)
		t = goal if absf(goal - _morph.at) < 0.002 else lerpf(_morph.at, goal, 1.0 - exp(-delta * 22.0))
	else:
		t = move_toward(_morph.at, 1.0, delta / _took)
	if t == _morph.at:
		return
	_morph.step(t)
	_aim_again()
	_look()


## Parou de mexer: entra o corpo exato, e a cabeça é lida do retrato de agora.
func _settle() -> void:
	if _actor == null:
		return
	if not _live.is_empty():
		_live = {}
		_ask(_actor)
	if not HumanPortrait.usable(_actor, _world):
		return
	var key := HumanPortrait.key_of(_actor, _world)
	if HumanPortrait.ensure(_actor, _world, _head_ready.bind(key, _actor)) and _read_key != key:
		_head_ready(key, _actor)


func _head_ready(key: String, f: Fighter) -> void:
	if not is_inside_tree() or HumanPortrait.pack(key).is_empty():
		return
	_note(key, f)
	if not _read_here.has(key):
		for old in _read_here:
			DirAccess.remove_absolute(HumanPortrait._file(old))
		_read_here = [key]
	if not _live.is_empty():
		return
	if f == _actor or HumanPortrait.key_of(_actor, _world) == key:
		_ask(_actor)
	else:
		_rest = 0.0


# --- Câmera ------------------------------------------------------------------------------------

## O grupo `group` da parte `kind` abriu.
## Quem luta de cabelo comprido prende: na aba do cabelo ele aparece solto, como nas entradas, até a pessoa mexer em como
## fica na luta.
var _loose := false


func _let_down(on: bool) -> void:
	if on == _loose:
		return
	_loose = on
	if _rig != null and (_rig.tie > 0 or not on):
		_rec = {}
		_live = {}
		_ask(_actor)


func visit(kind: String, group: String) -> void:
	_let_down(group == "Cabelo")
	var pose_was := _kind == "calcao"
	_kind = kind
	_piece = {}
	_piece_at = []
	_ink_wait = _ink_wait or kind == "tinta"
	_head_spot = kind == "rosto"
	_spot = HEAD_AT.get(group, HEAD_AT.Formato) if _head_spot else BODY_AT.get("calcao" if kind == "calcao" and group != "Detalhes" else group, BODY_AT.Porte)
	turn_to(group if _head_spot else "")
	_aim_again()
	_spin = false
	var best := float(_spot[2]) if _head_spot else 0.34
	if absf(wrapf(absf(angle) - best, -PI, PI)) > (0.2 if _head_spot else 0.5):
		swing(best * (-1.0 if angle < 0.0 else 1.0))
	if pose_was != (kind == "calcao") and _actor != null and is_instance_valid(_model):
		_rec = {}
		_live = {}
		_ask(_actor)
	if is_instance_valid(_model):
		_bare_hands()
	set_process(true)


## Quanto vale um decímetro do molde no estúdio, com o corpo no meio de uma passagem também.
func _scale() -> float:
	return _model.scale.y * _morph.unit() if _morph != null else super()


func _aim_again() -> void:
	if _spot.is_empty() or not is_instance_valid(_model):
		return
	var body: Human3D = _model.get_meta("body")
	if not _piece_at.is_empty():
		var spot := body.skel.global_transform * (_piece_at[0] as Vector3) / _scale()
		_aim = [spot.y - _model.position.y / _scale(), maxf(3.4, float(_piece.get("cm", 12.0)) * 0.2), spot.x, spot.z]
		return
	var head := _morph.head() if _morph != null else body.head_at() / maxf(0.01, body.unit)
	if _head_spot:
		# A câmera gira em volta da cabeça. De perto, em volta do pedaço do rosto que está aberto.
		var near := clampf(inverse_lerp(3.4, 2.0, float(_spot[1])), 0.0, 1.0)
		_aim = [head.y + float(_spot[0]), float(_spot[1]), head.x + SKULL + SKIN * near, head.z]
	else:
		_aim = [head.y * float(_spot[0]), head.y * float(_spot[1]), 0.0, 0.0]
	if _now.is_empty():
		_now = _aim.duplicate()


## A régua `k` acabou de ser tocada: o atleta vira para o lado em que ela aparece.
func point(k: String, _item: int) -> void:
	if k in ["placa", "hs", "corte_de"]:
		_let_down(k != "placa")
	var name_ := k.trim_prefix("c_").trim_prefix("r_")
	if SIDE.has(name_):
		var goal := PI * float(SIDE[name_])
		if absf(wrapf(absf(angle) - goal, -PI, PI)) > 0.5:
			swing(goal * (-1.0 if angle < 0.0 else 1.0))


# --- Os dois quadros ---------------------------------------------------------------------------

func _inset() -> Rect2:
	var side := clampf(minf(size.x * 0.26, size.y * 0.34), 92.0, 210.0)
	return Rect2(Vector2(18.0, size.y - side - 18.0), Vector2.ONE * side)


func _place() -> void:
	if _box == null or _cards.is_empty():
		return
	var small := _inset()
	var in_it := small.grow(-3.0)
	var opening := not is_instance_valid(_model)
	var big := scene == PORTRAIT or opening
	_box.visible = not opening
	_card.visible = not opening
	_card_button.visible = not opening
	if big:
		super()
		_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_box.position = in_it.position
		_box.size = in_it.size
	else:
		if _shrink > 0.0:
			super()
		_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for p in _cards:
			p.size = in_it.size.lerp(p.size, _shrink)
			p.position = in_it.position.lerp(p.position, _shrink)
	# De baixo para cima: o quadro grande, a moldura do pequeno, o pequeno, o papel rasgado e o botão.
	var order: Array = (_cards + [_card, _box]) if big else ([_box, _card] + _cards)
	for i in order.size():
		move_child(order[i], i)
	move_child(_edge, order.size())
	_card.position = small.position
	_card.size = small.size
	_card_button.position = small.position
	_card_button.size = small.size
	_card.modulate.a = 1.0 - _shrink
	_look()


func _process(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_collect()
	_pump()
	_pump_ink()
	_walk(delta)
	if not is_instance_valid(_model):
		_patience -= delta
		if _patience <= 0.0 and is_instance_valid(_spare) and _task < 0:
			_made = _spare
			_spare = null
			_put()
	if _shrink > 0.0:
		_shrink = maxf(0.0, _shrink - delta / 0.28)
		var t := _shrink
		_shrink = t * t * (3.0 - 2.0 * t)
		_place()
		_shrink = t
	# Com o dedo parado na régua, mas sem soltar, o corpo segue como está.
	if _rest >= 0.0 and (_live.is_empty() or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		_rest -= delta
		if _rest < 0.0:
			_settle()
	var spin := _spin
	super(delta)
	_spin = spin
	_order_card(delta)


## O retrato, grande ou no canto, sai pequeno com a mão mexendo e nítido quando ela para.
func _order_card(delta: float) -> void:
	if scene == PORTRAIT:
		return
	if _ask_in >= 0.0:
		_ask_in -= delta
		if _ask_in < 0.0:
			_order(160 if is_instance_valid(_model) else 440)
			_fine_in = 0.45
	elif _fine_in >= 0.0 and not _loading:
		_fine_in -= delta
		if _fine_in < 0.0:
			_order(220)
	if _loading and _cards[1 - _front]._real:
		_cards[_front].visible = false
		_front = 1 - _front
		_cards[_front].visible = true
		_loading = false


func _order(px: int) -> void:
	var spec := Portraits.spec_of(_world, _draft())
	var mark := hash([spec, px >= 400])
	if mark == _spec_mark and _cards[_front]._real:
		return
	_spec_mark = mark
	super(px)


func _gui_input(event: InputEvent) -> void:
	# Dois dedos aproximam.
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch[event.index] = event.position
		else:
			_touch.erase(event.index)
		_spread = 0.0
		return
	if event is InputEventScreenDrag and _touch.has(event.index):
		_touch[event.index] = event.position
		if _touch.size() == 2:
			var ends: Array = _touch.values()
			var apart := (ends[0] as Vector2).distance_to(ends[1])
			var lean := ((ends[1] as Vector2) - (ends[0] as Vector2)).angle()
			_pressed_at = Vector2.INF
			if _spread > 0.0 and hold:
				pinched.emit(apart / _spread, rad_to_deg(wrapf(lean - _twist, -PI, PI)))
			elif _spread > 0.0 and scene == FIGHT:
				zoom = clampf(zoom * apart / _spread, 0.6, 2.6)
				_look()
			_spread = apart
			_twist = lean
		return
	if _touch.size() > 1:
		return
	if _kind == "tinta" and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed_at = event.position
			_grip = []
		elif _pressed_at.distance_to(event.position) < 10.0:
			_tap(event.position)
		elif not _piece.is_empty():
			_ink_wait = true
			set_process(true)
	elif _kind == "tinta" and event is InputEventMouseMotion and _drag and hold and is_instance_valid(_model):
		moved.emit(_along(event.relative) * 0.1)
		accept_event()
		return
	super(event)
