extends RefCounted
## Uma pessoa inteira fora da luta: anda, espera, conversa, treina. Usa o mesmo corpo, o mesmo rosto e a mesma
## captura de movimento do combate. A raiz fica no piso e o corpo em repouso olha para +X.
const Brands := preload("res://scripts/systems/athlete_brands.gd")
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Moves := preload("res://scripts/ui/gym3d/walk_moves.gd")
const TeamKit := preload("res://scripts/ui/fight2d/team_kit.gd")
## Unidades do corpo por metro.
const M := ArenaBowl.METER
## Qual das esperas gravadas (Cena3D.WAITS) é a quieta.
const CALM := 3

var root := Node3D.new()
var rig: Rig2D
var body: Human3D
var locks: HumanLocks
var u := 1.0
## Quem é: id do atleta (0 quando é equipe ou família) e o papel nesta cena.
var fid := 0
var role := ""
var label := ""
## Lugar no piso, rumo (radianos, 0 olha para +X) e passo.
var at := Vector2.ZERO
var yaw := 0.0
var speed := 0.0
var clock := 0.0
var entry := "equipe"
var wait := 0
## O que está fazendo além de esperar: ver `Moves`.
var act := ""
var act_t := 0.0
var act_w := 0.0
var act_data := {}
var talk := 0.0
var smile := 0.0
var tired := 0.0
## Ponto do mundo que ele olha; INF segue a pose.
var gaze := Vector3.INF
## Cena dirigida: anda com esta velocidade (unidades por segundo) e ninguém mais manda no olhar dele.
var will := Vector2.ZERO
var lead := false
var head := Vector3.ZERO
var chest_at := Vector3.ZERO
var hands := [Vector3.ZERO, Vector3.ZERO]
var feet := [Vector3.ZERO, Vector3.ZERO]

## De que mundo ele vem; vazio = a carreira aberta.
var house: GameWorld
var _who: Fighter
var _garb: Array = []
var _light := false
var _moved := 0.0
var _still := 1.0
var _last: Dictionary = {}
var _blend := 1.0
var _from: Dictionary = {}
var _look := Vector2.ZERO
var _tall := 1.0
var _shade: MeshInstance3D
var _skip := 0
## O que a luta deixou no corpo: campos do boneco (bruise, swelling, sheen…), repostos quando ele é refeito.
var worn := {}


## Atleta da carreira. `wear`: "luta" (calção e luvas), "balanca" (calção e mãos limpas), "treino" (camisa da academia), "entrada" (a da noite da luta),
## "casa" (roupa de rua).
func athlete(parent: Node3D, f: Fighter, wear := "treino", tint := Color("#1D1F25"), accent := Color("#D20A0A"), print := "") -> void:
	fid = f.id
	label = f.display_name()
	_who = f
	_garb = [wear, tint, accent, print]
	_light = Human3D.reduce
	_tall = clampf(f.height_cm / 179.0, 0.86, 1.14)
	# O rosto 3D sai do retrato dele. Na primeira vez a leitura leva um instante e o corpo é refeito quando ela chega.
	HumanPortrait.ensure(f, _from_world(), _refit)
	_dress()
	_mount(parent)
	_bare_hands()
	_hold("")


## O atleta com a roupa pedida.
func _dress() -> void:
	rig = Studio._studio_rig(_from_world(), _who, -1)
	if String(_garb[0]) not in ["luta", "balanca"]:
		rig.outfit = "walk"
		# 1 camiseta, 2 moletom (o mesmo número no 3D e no editor).
		rig.walk_top = 1 if String(_garb[0]) in ["treino", "entrada"] else 2
		rig.shirt = _garb[1]
		rig.trim = _garb[2]
		rig.walk_name = _garb[3]
		if String(_garb[0]) == "treino":
			rig.tee_look = TeamKit.gym(String(_garb[3]), "", 0.1 + 0.5 * fmod(_who.id * 0.37, 1.0))
			# A marca que comprou a camisa de treino dele entra no lugar da de casa.
			var own := Brands.on_shirt(_from_world(), _who, "treino")
			if own != "":
				rig.tee_look["marks"] = [own, own]
		elif String(_garb[0]) == "entrada":
			rig.tee_look = TeamKit.walk(_from_world(), _who, "")


## Tira as luvas em cena, e elas não voltam quando o corpo é refeito.
func bare_hands() -> void:
	_bare = true
	_bare_hands()


var _bare := false


## Na balança não tem luva.
func _bare_hands() -> void:
	if (_bare or String(_garb[0]) == "balanca") and body.glove_mat != null:
		for piece in body.skel.get_children():
			if piece is MeshInstance3D and (piece as MeshInstance3D).material_override == body.glove_mat:
				(piece as MeshInstance3D).visible = false


## O retrato acabou de ser lido: o mesmo corpo, na mesma pose, agora com o rosto certo.
func _refit() -> void:
	if not is_instance_valid(root) or root.is_queued_for_deletion() or body == null:
		return
	var old: Array = [body.skel]
	if locks != null:
		old.append(locks.loose)
		old.append_array(locks.knots)
	_hands = {}
	var was := Human3D.reduce
	Human3D.reduce = _light
	_dress()
	_flesh()
	Human3D.reduce = was
	_bare_hands()
	_hold(_worn)
	for piece: Variant in old:
		if piece is Node:
			(piece as Node).queue_free()
	if not _last.is_empty():
		_lay(_last)


## Já dá para montar com o rosto do retrato? Quem não tem retrato para ler também responde sim.
static func studied(f: Fighter, w: GameWorld = null) -> bool:
	var at := w if w != null else _career()
	return f == null or at == null or HumanPortrait.ensure(f, at) or not HumanPortrait.usable(f, at) or HumanPortrait._missed.has(HumanPortrait.key_of(f, at))


## Vai lendo em segundo plano o rosto de quem aparece a seguir, um por vez.
static func study(list: Array) -> void:
	for f: Fighter in list:
		if f != null:
			HumanPortrait.ensure(f, _career())


func _from_world() -> GameWorld:
	return house if house != null else _career()


## O mundo da carreira: é por ele que o corpo encontra o mesmo rosto do retrato.
static func _career() -> GameWorld:
	var box := (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"GameManager")
	return box.get(&"world") as GameWorld if box != null else null


## Quem já tem corpo e roupa prontos (o dirigente da casa).
func staff(parent: Node3D, own: Rig2D, who: String, tall := 1.78) -> void:
	label = who
	rig = own
	_tall = clampf(tall / 1.79, 0.86, 1.12)
	rig.height_k = 1.0
	_mount(parent)


## Equipe, família e quem mais não luta. `look`: {"seed","ethnic","age","fem","hair"}.
func person(parent: Node3D, look: Dictionary, wear := "tecnico", tint := Color("#202733"), accent := Color("#D20A0A")) -> void:
	label = String(look.get("name", ""))
	rig = Rig2D.new()
	var extra := {"fem": int(look.get("fem", 0))}
	if look.has("hair"):
		extra["hs"] = int(look.hair)
	rig.face = FaceGen.features(int(look.get("seed", 1)), int(look.get("ethnic", FaceGen.E_LAT)), int(look.get("age", 40)), extra)
	rig.skin = rig.face.skin
	rig.hair = rig.face.hair
	rig._read_face()
	# Parente e gente da mesa usam camisa polo e calça; quem entrega medalha, terno.
	rig.dress_staff(String({"casa": "auxiliar", "oficial": "auxiliar", "terno": "promotor"}.get(wear, wear)))
	_tall = clampf(float(look.get("height", 166 if extra.fem else 177)) / 179.0, 0.55, 1.12)
	rig.height_k = 1.0
	rig.shirt = tint
	rig.trim = accent
	_mount(parent)


func _mount(parent: Node3D) -> void:
	parent.add_child(root)
	root.scale = Vector3.ONE * _tall
	_flesh()
	clock = float(rig.manner.get("phase", 0.0)) * 7.0
	wait = absi(int(rig.face.get("seed", 0))) % 4
	_ground_shade()


func _flesh() -> void:
	rig.dir = 1.0
	# No 3D o lado de perto é a direita do corpo: a base troca de sinal, como na luta (`spatial_view`).
	rig.southpaw = not rig.southpaw
	u = float(rig.joints(0.0, 0.0, 1.0).U)
	body = Human3D.make(rig, root)
	locks = HumanLocks.make(rig, root)
	mark_up()


## Veste as marcas de `worn`.
func mark_up() -> void:
	if worn.is_empty():
		return
	for key: String in worn:
		rig.set(key, worn[key])
	body.damage([], 0)


## Sombra de contato: lê o peso no piso em qualquer nível de gráfico.
func _ground_shade() -> void:
	var soft := GradientTexture2D.new()
	soft.width = 64
	soft.height = 64
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.30), Color(0, 0, 0, 0)])
	soft.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = soft
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shade = MeshInstance3D.new()
	var area := PlaneMesh.new()
	area.size = Vector2(1.0, 1.0)
	_shade.mesh = area
	_shade.material_override = mat
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_shade)


## Vira no lugar, sem dar passo.
func turn_to(face: float, delta: float, rate := 5.0) -> void:
	yaw = lerp_angle(yaw, face, 1.0 - exp(-delta * rate))
	place(at, yaw)


func place(spot: Vector2, face: float) -> void:
	at = spot
	yaw = face
	root.position = Vector3(at.x, root.position.y, at.y)
	root.rotation.y = -yaw


func facing() -> Vector2:
	return Vector2(cos(yaw), sin(yaw))


## Velocidade do passo gravado, em unidades por segundo no mundo.
func stride() -> float:
	return Moves.pace(rig, u, entry) * _tall


## Troca de atividade com emenda: a pose atual vai para a nova em `seconds`.
func perform(name: String, data := {}, keep := false) -> void:
	if act == name and keep:
		act_data.merge(data, true)
		return
	_from = _last
	_blend = 0.0
	act = name
	act_t = 0.0
	act_data = data


## Espera calma, de quem está numa conversa: sai do trecho gravado em que a pessoa se alonga e se abaixa.
func settle() -> void:
	if wait == CALM:
		return
	wait = CALM
	_from = _last
	_blend = 0.0


## Um quadro. `go`: velocidade no piso (unidades por segundo), já com colisão resolvida.
func tick(delta: float, go := Vector2.ZERO) -> void:
	clock += delta
	act_t += delta
	var pace := go.length()
	speed = lerpf(speed, pace, 1.0 - exp(-delta * 12.0))
	if pace > 0.05:
		yaw = lerp_angle(yaw, go.angle(), 1.0 - exp(-delta * 9.0))
	at += go * delta
	place(at, yaw)
	_moved += speed * delta / _tall
	var rest := clampf(1.0 - speed / (1.1 * _tall), 0.0, 1.0)
	_still = lerpf(_still, rest, 1.0 - exp(-delta * (14.0 if rest < _still else 7.0)))
	if _still > 0.995:
		_still = 1.0
	elif _still < 0.01:
		_still = 0.0
	_blend = minf(1.0, _blend + delta * (3.2 if act == "" else 3.8))
	pose()


func pose() -> void:
	var p: Dictionary
	if act != "":
		p = Moves.pose(self)
	elif _still >= 1.0:
		p = Cena3D.stand(rig, u, clock, wait)
	else:
		p = Moves.walk(rig, u, entry, _moved, _still, clock, wait)
	if _blend < 1.0 and not _from.is_empty():
		p = Cena3D.step(_from, p, smoothstep(0.0, 1.0, _blend), u)
	_last = p
	_lay(p)


## Veste a pose no corpo. Mesma conta de quem anda na entrada da luta.
func _lay(p: Dictionary) -> void:
	var r := rig
	var hip: Vector3 = p.hip
	var spine := (p.spine as Vector3).normalized()
	var neck := hip + spine * r.torso_length * u
	var chest := (p.chest as Basis).orthonormalized()
	var pelvis := (p.pelvis as Basis).orthonormalized()
	var look: Vector3 = p.look
	var lowered := look - Vector3.UP * look.y * 0.7
	if gaze != Vector3.INF:
		var home := root.global_transform.affine_inverse() * gaze
		var line := home - (neck + Vector3.UP * 0.96 * u)
		var turn := clampf(-atan2(line.z, line.x), -1.15, 1.15)
		var lift := clampf(atan2(line.y, Vector2(line.x, line.z).length()), -0.5, 0.35)
		_look = _look.lerp(Vector2(turn, lift), 0.12)
		lowered = Basis(Vector3.UP, _look.x) * (Basis(Vector3.BACK, _look.y) * Vector3.RIGHT)
	else:
		_look = _look.lerp(Vector2.ZERO, 0.12)
	var nod := 0.0
	if talk > 0.0:
		nod = talk * (0.05 * sin(clock * 5.3) + 0.035 * sin(clock * 8.9 + 1.0))
	var level := Capture.frame((lowered + Vector3.UP * nod).normalized(), (p.crown as Vector3).lerp(Vector3.UP, 0.4))
	var collar: Vector3 = body.rest_pos[Body3D.B_HEAD] - body.rest_pos[Body3D.B_CHEST]
	var skull := neck + Human3D.Cervical.studio_offset(collar, r.neck_length, chest, level)
	var big := AthleteAnatomy.cranial_scale(r.face)
	body.pose_block(Body3D.B_PELVIS, hip, pelvis)
	body.pose_block(Body3D.B_CHEST, neck, chest)
	body.pose_block(Body3D.B_HEAD, skull, level, Vector3.ONE * big)
	var aims: Array = p.get("aims", [null, null])
	var opens: Array = p.get("open", [0.5, 0.5])
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		var key := "n" if s == 0 else "f"
		# Braço.
		var bones: Array = p[key + "a"]
		var s0 := neck + chest * body.shoulder_offset(s, u) + Vector3(0, float(p.get("shrug", 0.0)) * u, 0)
		var el := s0 + (bones[0] as Vector3).normalized() * r.upper_arm * u
		var wr := el + (bones[1] as Vector3).normalized() * r.forearm * u
		if aims[s] != null:
			var mark: Array = aims[s]
			var want: Vector3 = wr.lerp(mark[0], float(mark[1]))
			var pole := el - (s0 + wr) * 0.5
			if mark.size() > 2:
				pole = pole.lerp(mark[2], float(mark[1]))
			var chain := Motion.solve(s0, el, want, pole, r.upper_arm * u, r.forearm * u, 0.06, 1.0)
			el = chain[0]
			wr = chain[1]
		var hint := ((s0 + wr) * 0.5 - el) * 4.0 + chest.x * 0.2 + spine * 0.1
		body.pose_limb(Body3D.side_bone(s, Body3D.P_UARM), s0, el, hint)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_FARM), el, wr, hint)
		var gd := (wr - el).normalized()
		var hang := smoothstep(0.2, -0.6, gd.y)
		var ahead := (chest.x - gd * gd.dot(chest.x)).normalized()
		var dorsal := (pelvis.z * flank).lerp(Basis(gd, PI * 0.5 * flank) * ahead if absf(gd.y) < 0.5 else ahead, 1.0 - hang)
		var grips: Array = p.get("dorsal", [null, null])
		if grips[s] != null:
			dorsal = grips[s]
		body.pose_hand(s, dorsal, float(opens[s]))
		hands[s] = root.transform * (wr + gd * 0.24 * u)
		# Perna.
		var step: Array = p[key + "l"]
		var h0 := hip + pelvis * Vector3(0, 0, flank * body.hw)
		var a := r.thigh_length * u
		var b := r.shin_length * u
		var knee := h0 + (step[0] as Vector3).normalized() * a
		var ankle: Vector3 = step[1]
		var bend := Motion.solve(h0, knee, ankle, knee - (h0 + ankle) * 0.5 + pelvis.x * 0.35 * u, a, b, 0.1, 1.0)
		var kn: Vector3 = bend[0]
		var an: Vector3 = bend[1]
		var toe: Vector3 = (step[2] as Vector3) + an - ankle
		body.pose_limb(Body3D.side_bone(s, Body3D.P_THIGH), h0, kn, toe - an + Vector3.UP * 0.2)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_SHIN), kn, an, toe - an + Vector3.UP * 0.2)
		body.pose_foot(s, an, toe)
		feet[s] = root.transform * an
	body.settle(Vector3.INF, skull + level.x * 30.0)
	body.bound()
	var beat := fposmod(clock + float(r.manner.get("phase", 0.0)) * 5.0, 3.9)
	var blink := 1.0 - smoothstep(0.01, 0.09, absf(beat - 1.8))
	var mouth := 0.03 + 0.22 * tired * (0.5 + 0.5 * sin(clock * 5.2))
	if talk > 0.0:
		mouth += talk * smoothstep(-0.9, -0.2, sin(clock * 3.9)) * (0.34 + 0.24 * sin(clock * 21.0) + 0.14 * sin(clock * 33.0))
	var strain := float(p.get("strain", 0.0))
	body.mood(clampf(blink + 0.25 * strain, 0.0, 1.0), clampf(mouth, 0.0, 1.0), 0.6 * strain, 0.08 + 0.5 * strain, 0.05 + 0.3 * strain, smile)
	body.hair_move(level.x, level.y, r)
	if locks != null:
		locks.pose(r, skull, level.x, level.y, u * big, neck, hip.lerp(neck, 0.34))
	head = root.transform * skull
	chest_at = root.transform * (neck - spine * 0.45 * u)
	var centre := hip.lerp(neck, 0.3)
	var low := 1.0 - smoothstep(0.6 * u, 3.4 * u, hip.y)
	_shade.position = Vector3(centre.x, 0.02, centre.z)
	_shade.scale = Vector3(4.4 + 2.4 * low, 1.0, 3.4 + 0.4 * low)


const Wrap := preload("res://scripts/ui/fight2d/hand_wrap_3d.gd")
const BoxingKit := preload("res://scripts/ui/fight2d/boxing_kit_3d.gd")
## O que já foi vestido nas mãos ("bandagem", "mma", "boxe") e o que está à vista.
var _hands := {}
var _worn := ""


## Luvas de treino por cima da roupa da academia: a de boxe, com tira, para bater saco, pera e manopla; a aberta para chute e
## queda. Sem luva, quem treina fica de bandagem. Cada malha sai da própria mão, uma vez só.
func gloves(on: bool, boxing := false) -> void:
	_hold("" if not on else ("boxe" if boxing else "mma"))


func _hold(what: String) -> void:
	_worn = what
	var show := what if what != "" else ("bandagem" if _who != null and String(_garb[0]) == "treino" else "")
	if show != "" and not _hands.has(show):
		match show:
			"bandagem":
				_hands[show] = Wrap.wear(body, rig)
			"boxe":
				_hands[show] = BoxingKit.new().bag_gloves(body, rig)
			_:
				var d := HumanData.get_one()
				var dress := HumanDress.new(body, rig)
				var skin := body._surface(d, "body", body.shape_pos, body._normals_of(d, body.shape_pos, ["body"]))
				var m := ArrayMesh.new()
				body._layer(m, dress.mitts(skin, d), [])
				_hands[show] = body._instance(m, dress.glove())
	for k: String in _hands:
		(_hands[k] as MeshInstance3D).visible = k == show


func leave() -> void:
	root.queue_free()
