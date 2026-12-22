class_name Worker
extends Node3D
## O corpo na tela de um funcionário (ou do chefe). Só espelha a simulação: posição, direção,
## pose, fala e humor vêm do Employee (ou do dicionário do chefe no OfficeSim). O corpo é montado
## em outra thread pelo HumanBuilder e animado pelo HumanAnimator.

const BUBBLE_H := 2.05

var emp: Employee = null
var sim: OfficeSim = null
var objects: OfficeObjects
var is_boss := false
var anim: HumanAnimator
var body: Node3D
var head_h := 1.7
var selected := false
## O chat usa o mesmo contrato de OfficeSim.encounter, com tempo local.
var chat_performance: Dictionary = {}
var _scene_mood := ""                # rosto que uma cena do andar deixou (briga, fofoca)

var _job: HumanBuilder.BuildJob
var _bubble: Label3D
var _tag: Label3D
var _ring: MeshInstance3D
var _pose := ""
var _yaw := 0.0
var _seed := 0
var _display_ready := false
var _was_visible := false
var _display_day := -1
var _visual_speed := 0.0
var _office_visual := OfficeInteractionVisual.new()
var _heat := preload("res://scripts/actors/heat_visual.gd").new()
var _incident_fx := preload("res://scripts/actors/confrontation_fx.gd").new()
var _improv_props := preload("res://scripts/actors/improv_props.gd").new()
var _break_props := preload("res://scripts/actors/break_props.gd").new()
const MealProps = preload("res://scripts/actors/meal_props.gd")
var _meal_props := MealProps.new()
var _meal_length := 0.0
var _meal_left := -1.0
## Câmera e distâncias de detalhe (o jogo atualiza pelo nível de qualidade gráfica). Longe da
## câmera, ou fora da tela, a animação pula quadros e o rosto fica neutro.
static var view_cam: Camera3D = null
static var face_m := 16.0
static var lod_m: Array = [16.0, 26.0, 40.0, 60.0]
var expr := NpcExpression.new()      # emoção do momento: rosto, postura e jeito de andar
var _anim_speed := 0.0               # velocidade do passo, com aceleração e frenagem suaves
var _prev_yaw := 0.0
var _view_management := true


func setup_employee(e: Employee, s: OfficeSim) -> void:
	emp = e
	sim = s
	_seed = absi(e.id.hash())
	name = "w_" + e.id
	_job = HumanBuilder.start(_looks(e.aparencia, e.nome, e.idade, e.sexo))
	_common()


func setup_boss(s: OfficeSim) -> void:
	sim = s
	is_boss = true
	_seed = 4242
	name = "chefe"
	var ap: Dictionary = (s.boss["aparencia"] as Dictionary).duplicate()
	_job = HumanBuilder.start(_looks(ap, str(ap.get("nome", "Chefe")), int(ap.get("idade", 40)), str(s.boss["sexo"])))
	_common()


func _looks(ap: Dictionary, nome: String, idade: int, sexo: String) -> Dictionary:
	var p := ap.duplicate()
	p["nome"] = nome
	p["idade"] = idade
	p["sexo"] = sexo
	return p


func _common() -> void:
	add_to_group("work_day_workers")
	_bubble = Label3D.new()
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.fixed_size = true
	_bubble.font = preload("res://assets/fonts/Barlow-SemiBold.ttf")
	_bubble.pixel_size = 0.00082
	_bubble.font_size = 30
	_bubble.outline_size = 7
	_bubble.modulate = Color(1, 1, 1)
	_bubble.outline_modulate = Color(0.08, 0.08, 0.1, 0.92)
	_bubble.width = 420
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.position.y = BUBBLE_H
	_bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_bubble.outline_render_priority = 5
	_bubble.render_priority = 6
	add_child(_bubble)
	_tag = Label3D.new()
	_tag.font = _bubble.font
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.fixed_size = true
	_tag.pixel_size = 0.0009
	_tag.font_size = 26
	_tag.outline_render_priority = 5
	_tag.render_priority = 6
	_tag.outline_size = 8
	_tag.outline_modulate = Color(0, 0, 0, 0.85)
	_tag.position.y = 1.92
	_tag.visible = false
	add_child(_tag)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	tm.rings = 32
	tm.ring_segments = 6
	_ring.mesh = tm
	_ring.scale = Vector3(1, 0.08, 1)
	_ring.position.y = 0.03
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.78, 0.2) if not is_boss else Color(0.35, 0.8, 1.0)
	m.no_depth_test = true
	m.render_priority = 4
	_ring.material_override = m
	_ring.visible = false
	add_child(_ring)


func rebuild() -> void:
	## Monta o corpo de novo com a aparência atual (o velho fica até o novo ficar pronto).
	if emp != null and _job == null:
		_job = HumanBuilder.start(_looks(emp.aparencia, emp.nome, emp.idade, emp.sexo))


func set_selected(v: bool) -> void:
	selected = v


func ready_body() -> bool:
	return body != null


func _state() -> Dictionary:
	if is_boss:
		var b: Dictionary = sim.boss
		return {"pos": b["pos"], "yaw": b["yaw"], "pose": b["pose"], "moving": b["moving"], "fala": b["fala"], "visible": true,
			"talking": b["talking"], "seat": b.get("seat", 0.46), "mood": 0.2, "act": "trabalhar" if b["pose"] == "sentado_mesa" else "",
			"energy": 0.8, "stress": 0.2}
	var e := emp
	var vis := e.status == "presente" or e.status == "saindo" or ((e.gone()) and e.moving)
	var pose := e.pose
	if e.moving:
		pose = "andar"
	var seat := float(e.slot.get("seat", 0.46)) if not e.slot.is_empty() else 0.46
	return {"pos": e.pos, "yaw": e.yaw, "pose": pose, "moving": e.moving, "fala": e.fala, "visible": vis,
		"talking": e.talking or e.fala != "", "seat": seat, "mood": (e.v("humor") - 0.5) * 2.0 - maxf(0.0, e.v("estresse") - 0.6) * 1.5,
		"act": str(e.act.get("id", "")), "energy": e.v("energia"), "stress": e.v("estresse")}


func tick(delta: float, real_delta: float) -> void:
	var rebuilt := false
	if _job != null and _job.done():
		var built := _job.take()
		_job = null
		if body != null:
			body.queue_free()   # troca de corpo depois do criador de NPCs
			_pose = ""
		body = HumanBuilder.assemble(built)
		add_child(body)
		var old_time := anim.t if anim != null else -1.0
		var old_phase := anim._phase if anim != null else 0.0
		anim = HumanAnimator.new()
		anim.setup(body.get_node("esqueleto"), body.get_meta("j"), _seed)
		if old_time >= 0.0:
			anim.t = old_time
			anim._phase = old_phase
		rebuilt = true
		head_h = float((body.get_meta("j") as Dictionary).get("H", 1.7))
		_tag.position.y = head_h + 0.22
		_bubble.position.y = head_h + 0.36
	var st := _state()
	visible = bool(st["visible"])
	if not visible:
		_improv_props.clear()
		_break_props.clear()
		if _was_visible:
			_incident_fx.clear()
		_was_visible = false
		return
	var target: Vector3 = st["pos"]
	var ty: float = st["yaw"]
	if not chat_performance.is_empty():
		# O chat só imobiliza o corpo visível. A rota e a cadeira permanecem
		# na simulação e voltam a ser usadas no quadro seguinte ao fechamento.
		var seated: bool = not st.moving and HumanAnimator.is_seated_pose(_anim_pose(st.pose, st.act))
		st.pose = "sentar_falando" if seated else "conversar"
		st.moving = false
		st.fala = ""
		st.talking = bool(chat_performance.speaking)
		if not seated:
			ty = float(chat_performance.yaw)
	var reset_display := not _display_ready or not _was_visible or _display_day != sim.day
	var previous := position
	# Só realoca ao entrar no escritório/começar outro dia. O antigo limite de 3 m
	# causava saltos visíveis no avanço rápido. A resposta exponencial independe do FPS.
	if reset_display:
		position = target
		_yaw = ty
		_visual_speed = 0.0
	else:
		position = position.lerp(target, 1.0 - exp(-12.0 * maxf(real_delta, 0.0)))
		_yaw = lerp_angle(_yaw, ty, 1.0 - exp(-10.0 * maxf(real_delta, 0.0)))
		# Metros por segundo de ANIMAÇÃO, não uma velocidade fixa para todo mundo.
		# Também representa a desaceleração ao chegar e a pressa de quem vai embora.
		_visual_speed = position.distance_to(previous) / maxf(delta, 0.00001) if delta > 0.0 else 0.0
	rotation.y = _yaw
	_display_ready = true
	_was_visible = true
	_display_day = sim.day
	var fala: String = st["fala"]
	_bubble.text = fala
	if _view_management != CameraRig.cutaway_enabled:
		_view_management = CameraRig.cutaway_enabled
		_bubble.no_depth_test = _view_management
		_tag.no_depth_test = _view_management
	_bubble.visible = fala != ""
	if _bubble.visible and is_instance_valid(view_cam) and not selected and not is_boss:
		var distance := view_cam.global_position.distance_to(global_position)
		var screen := view_cam.get_viewport().get_visible_rect().size
		var anchor := view_cam.unproject_position(_bubble.global_position)
		_bubble.visible = distance <= 17.0 and anchor.y > 225 and anchor.y < screen.y - 90 and anchor.x > 180 and anchor.x < screen.x - 180
	if is_boss:
		# a fala do chefe fica um pouco acima e azulada, pra não encavalar com a resposta
		_bubble.modulate = Color(0.75, 0.9, 1.0)
		_bubble.offset = Vector2(0, 40)
	else:
		# conversa de fundo fica menor e mais apagada; quem está na ficha fala alto
		_bubble.font_size = 30 if selected else 21
		_bubble.modulate = Color.WHITE if selected else Color(0.96, 0.95, 0.88, 0.97)
	_ring.visible = selected
	_tag.visible = selected and fala == ""
	if selected and emp != null:
		_tag.text = "%s · %s" % [emp.apelido, emp.feeling_word()]
	elif selected:
		_tag.text = str(sim.boss.aparencia.get("nome", "Você"))
	if anim == null:
		return
	var pose := _anim_pose(str(st["pose"]), str(st["act"]))
	# A simulação já chegou, mas a representação ainda está aproximando da cadeira.
	# Não inicia a pose sentada enquanto o corpo ainda desliza até o móvel.
	if not chat_performance.is_empty():
		pose = st.pose
	elif not reset_display and HumanAnimator.is_seated_pose(pose):
		if position.distance_to(target) > 0.10:
			pose = "andar" if _visual_speed > 0.03 else "em_pe"
		elif absf(angle_difference(_yaw, ty)) > 0.15:
			pose = "em_pe"
	elif not bool(st["moving"]) and _visual_speed > 0.06 and position.distance_to(target) > 0.03:
		pose = "andar"
	var shot := {}
	var rescue := {}
	if not sim.confrontation.active.is_empty():
		shot = sim.confrontation.visual("boss" if is_boss else emp.id)
	if not is_boss and emp.mente.has("casualty"):
		rescue = sim.response.visual(emp.id)
	if not shot.is_empty() or not rescue.is_empty():
		var held := HumanAnimator.is_seated_pose(_pose if rescue.get("down",false) else pose)
		if shot.get("role") == "target":
			held = shot.seated
		if not st.moving:
			pose = "sentar_falando" if held else "em_pe"
	var improv := {}
	if not sim.improv.active.is_empty() and not st.moving and chat_performance.is_empty():
		improv = sim.improv.visual("boss" if is_boss else emp.id)
		if not improv.is_empty() and pose != "andar":
			pose = "sentar_falando" if HumanAnimator.is_seated_pose(pose) else ("em_pe_falando" if is_boss else "em_pe")
	var antic := {}
	if shot.is_empty() and rescue.is_empty() and improv.is_empty():
		antic = sim.free.visual(sim.free.BOSS if is_boss else emp.id) if chat_performance.is_empty() else chat_performance.get("antic", {})
		if not antic.is_empty() and not st.moving and pose != "andar":
			pose = "sentar_falando" if HumanAnimator.is_seated_pose(pose) else "em_pe"
	if is_boss and sim.boss.task.get("acao") == "break_time" and pose == "em_pe" and not st.moving and chat_performance.is_empty() and shot.is_empty() and improv.is_empty():
		var kind := str(sim.boss.task.get("kind", ""))
		if kind in anim.break_motion.KINDS:
			pose = "break_time"
			anim.break_motion.kind = kind
			anim.break_motion.progress = clampf(float(sim.boss.task.get("progress", 0.0)), 0.0, 1.0)
	if pose in ["open_door", "pull_drawer"] and objects != null:
		var slot: Dictionary = sim.boss.task.get("slot", {}) if is_boss else emp.slot
		anim.hand_contacts = objects.hand_targets(slot.get("furn", -1), self)
	elif not anim.hand_contacts.is_empty():
		anim.hand_contacts = {}
	anim.seat_h = float(st["seat"])
	if pose == "comer":
		_serving()
	elif _meal_left >= 0.0:
		_meal_props.clear()
		if is_boss or not emp.doing("almocar"):
			_meal_left = -1.0
	# Aceleração e frenagem progressivas: o passo não salta de parado para andando. A subida é
	# mais rápida que a descida (ninguém freia seco), e o ruído do espelhamento some.
	var walking := pose == "andar" or pose == "correr"
	var want := _visual_speed if walking else 0.0
	var rate := 10.0 if want > _anim_speed else 7.0
	_anim_speed = lerpf(_anim_speed, want, 1.0 - exp(-rate * maxf(real_delta, 0.0)))
	if reset_display:
		_anim_speed = want
	anim.speed = _anim_speed if walking else 0.0
	var yr := angle_difference(_prev_yaw, _yaw) / maxf(real_delta, 0.0001) if real_delta > 0.0 else 0.0
	anim.yaw_rate = lerpf(anim.yaw_rate, clampf(yr, -4.0, 4.0), 1.0 - exp(-8.0 * maxf(real_delta, 0.0)))
	_prev_yaw = _yaw
	if chat_performance.is_empty() and emp != null:
		var left := sim.free.mood_of(emp.id)
		if left != _scene_mood:
			_scene_mood = left
			expr.forced = left
			expr.forced_intensity = 0.85
	if emp != null:
		expr.screen_body = sim.pcs.body(emp)
	expr.update(emp, sim.abs_min, real_delta)
	if rebuilt or reset_display:
		expr.snap()
	anim.emo = expr.params
	_update_lod()
	anim.energy = float(st["energy"])
	anim.stress = float(st["stress"])
	_office_visual.update(self, st, real_delta)
	if pose in ["comer", "break_time"]:
		# A caneca guardada continua no inventário, sem ocupar a mão do garfo.
		anim.office_cup = false
	anim.glance.update(self, delta)
	if not improv.is_empty() or not anim.improv.kind.is_empty():
		anim.improv.read(self, improv)
	if not antic.is_empty() or not anim.free.kind.is_empty():
		anim.free.read(self, antic, pose)
	if not shot.is_empty() or not rescue.is_empty() or not anim.confront.kind.is_empty():
		anim.confront.read(self,shot,rescue)
	if is_boss:
		anim.limp = 0.69 if sim.boss.get("wound_until", -1.0) > sim.abs_min else 0.0
	anim.smile = clampf(float(st["mood"]), -1.0, 1.0)
	if rebuilt or reset_display:
		# Recriar roupa/corpo não faz a pessoa levantar por um quadro.
		anim.snap_pose(pose)
	elif pose != _pose:
		var chair_change := HumanAnimator.is_seated_pose(pose) != HumanAnimator.is_seated_pose(_pose)
		# sentar leva ~1 s (aproxima, abaixa e se ajeita); levantar, um pouco menos
		var fade := 0.3
		if chair_change:
			fade = 1.15 if HumanAnimator.is_seated_pose(pose) else 1.25
		anim.set_pose(pose, fade)
	_pose = pose
	anim.update(delta)
	_heat.sync(self,delta)
	if pose == "comer":
		_meal_props.sync(self, anim)
	if not anim.confront.kind.is_empty() or _incident_fx.active():
		_incident_fx.sync(self)
	if anim.confront.fallen:
		_bubble.hide()
		_tag.hide()
	_office_visual.sync_cup(self)
	if is_boss:
		_improv_props.sync(self)
		_break_props.sync(self)
	_update_prop()
	_tag.position.y = head_h + anim._cur_root.y + 0.22
	if _tag.visible and is_instance_valid(view_cam):
		var bounds := view_cam.get_viewport().get_visible_rect()
		var anchor := view_cam.unproject_position(_tag.global_position)
		_tag.visible = bounds.has_point(anchor) and not view_cam.is_position_behind(_tag.global_position)
		var px := _tag.pixel_size * bounds.size.y
		var margin := _tag.font.get_string_size(_tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _tag.font_size).x * px * 0.54 + 8
		_tag.offset.x = (clampf(anchor.x, margin, bounds.size.x - margin) - anchor.x) / maxf(0.001, px)
	_bubble.position.y = head_h + anim._cur_root.y + 0.36


## O relógio da porção é o da atividade, inclusive durante uma pausa ou
## aceleração. Trocar de roupa no meio da refeição mantém o que já se comeu.
func _serving() -> void:
	var left := float(sim.boss.task.get("service_until", sim.abs_min + 4.0)) - sim.abs_min if is_boss else emp.act_left
	if _meal_left < 0.0 or left > _meal_left + 0.01:
		_meal_length = maxf(0.01, left)
	_meal_left = maxf(0.0, left)
	anim.meal.progress = clampf(1.0 - _meal_left / _meal_length, 0.0, 1.0)
	anim.meal.table_height = 0.755
	anim.meal.table_distance = 0.395
	anim.meal.dish = "" if is_boss else str(emp.vida.get("comida", ""))


## Reserva primeiro o espaço da resposta selecionada, depois o da fala
## do chefe. Conversas de fundo dividem o espaço restante da tela.
static func arrange_speech(workers: Dictionary, boss: Worker) -> void:
	if boss.anim:
		boss.anim.glance.poll(workers, boss)
	if not is_instance_valid(view_cam):
		return
	var speakers: Array[Worker] = []
	if boss._bubble.is_visible_in_tree():
		speakers.append(boss)
	for w: Worker in workers.values():
		if w._bubble.is_visible_in_tree():
			if w.selected:
				speakers.push_front(w)
			else:
				speakers.append(w)
	if speakers.size() < 2:
		return
	var occupied: Array[Rect2] = []
	var screen_h := view_cam.get_viewport().get_visible_rect().size.y
	for w in speakers:
		var label := w._bubble
		if view_cam.is_position_behind(label.global_position):
			label.hide()
			continue
		var anchor := view_cam.unproject_position(label.global_position)
		var scale_px := label.pixel_size * screen_h
		var extent := label.font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, label.width, label.font_size) * scale_px
		var box := Rect2(anchor - Vector2(extent.x * 0.5, extent.y + label.offset.y * scale_px), extent).grow(12)
		for other in occupied:
			if box.intersects(other):
				if w.is_boss:
					var lift := box.end.y - other.position.y + 4.0
					label.offset.y += lift / scale_px
					box.position.y -= lift
				else:
					label.hide()
				break
		if label.visible:
			occupied.append(box)


func _update_lod() -> void:
	if view_cam == null or not is_instance_valid(view_cam) or selected:
		anim.lod = 0
		anim.face_on = true
		return
	var cp := view_cam.global_position
	var d := cp.distance_to(global_position + Vector3(0, head_h * 0.8, 0))
	var lod := 0
	for i in lod_m.size():
		if d > float(lod_m[i]):
			lod = i + 1
	# Em primeiro plano a cintura pode sair do enquadramento enquanto
	# a boca, a mão e o objeto continuam visíveis.
	var focus_h := 0.85 if is_boss and sim.boss.task.get("acao") == "break_time" else 0.5
	if not view_cam.is_position_in_frustum(global_position + Vector3(0, head_h * focus_h, 0)):
		lod = maxi(lod, 3)
	anim.lod = lod
	anim.face_on = d < face_m


func _anim_pose(p: String, act := "") -> String:
	var q := _base_anim_pose(p)
	if q == "em_pe_usando":
		var slot: Dictionary = sim.boss.task.get("slot", {}) if is_boss else emp.slot
		if slot.get("tag") == "microondas":
			return "open_door"
		if slot.get("tag") in ["pia", "pia_copa"]:
			return "wash_hands"
		if objects != null and slot.has("furn"):
			var spec: Dictionary = objects.targets[slot.furn].spec
			if spec.get("pose") in HumanAnimator.OBJECT_POSES:
				return spec.pose
	# gestos do escritório por cima: digitar com pausas e manias, descansar largado, chorar,
	# tomar café ou água de pé
	match q:
		"sentado_mesa":
			if act == "trabalhar" or is_boss:
				return "digitar"
		"sentado":
			if act == "descansar":
				return "relaxar"
			if act == "chorar":
				return "chorar"
		"em_pe_usando":
			if act == "cafe":
				return "brew"
			if act == "agua":
				return "beber"
	return q


func _base_anim_pose(p: String) -> String:
	if p in HumanAnimator.OBJECT_POSES or p == "agachado":
		return p
	# A atividade pode trocar os braços sem cancelar o assento reservado pela simulação.
	if emp != null and not emp.moving and emp.phase == "fazendo":
		var seated := HumanAnimator.is_seated_pose(str(emp.slot.get("pose", "")))
		if seated:
			if p == "celular":
				return "sentar_celular"
			if emp.doing("almocar"):
				return "comer"
			if emp.doing("reuniao_rapida"):
				return "sentado_reuniao"
			if emp.talking or emp.fala != "":
				return "sentar_falando"
		if emp.doing("imprimir"):
			return "imprimir"
	if is_boss and HumanAnimator.is_seated_pose(p) and bool(sim.boss["talking"]):
		return "sentar_falando"
	match p:
		"andar", "correr", "sentado_mesa", "sentado", "comer", "sentar_celular", "sentar_falando", "sentado_reuniao", "imprimir", "taco", "em_pe_usando", "em_pe_falando", "conversar", "celular", "encolhido", "digitar", "relaxar", "chorar", "beber":
			return p
	return "em_pe"


func screen_point(cam: Camera3D) -> Vector2:
	var h := head_h * (0.55 if HumanAnimator.is_seated_pose(_pose) else 0.75)
	return cam.unproject_position(global_position + Vector3(0, h, 0))


func _exit_tree() -> void:
	# Fechar a empresa durante uma reconstrução não deixa trabalho órfão na pool.
	if _job != null:
		_job.drop()
		_job = null


# ------------------------------------------------------------------ objeto na mão

var _props := {}
var _prop_node: Node3D = null


## A borda do copo inclina junto aos lábios. O celular e o cigarro seguem a mão.
func _update_prop() -> void:
	var want := anim.prop
	if want in ["caneca", "copo"] and anim.office_cup:
		want = ""   # já tem a caneca de verdade na mão (OfficeInteractionVisual)
	if want == "" and _prop_node == null:
		return
	if _prop_node != null and (want == "" or _prop_node.name != want):
		_prop_node.visible = false
		_prop_node = null
	if want == "":
		return
	if not _props.has(want):
		_props[want] = _make_prop(want)
	_prop_node = _props[want]
	_prop_node.visible = true
	var sk: Skeleton3D = body.get_node("esqueleto")
	var hb := sk.global_transform * sk.get_bone_global_pose(HumanBuilder.MAO_D)
	var j: Dictionary = body.get_meta("j")
	var hl := float(j.get("H", 1.7)) * 0.1
	# meio da palma: um pouco abaixo do punho, do lado de dentro
	var p := hb * Vector3(0.022, -hl * 0.55, 0.012)
	if want in ["cue", "marker", "book", "remote"]:
		var orient := Basis(Vector3.UP, rotation.y)
		if want == "cue":
			orient *= Basis(Vector3.RIGHT, lerpf(0.09, 1.17, smoothstep(1.6, 2.55, anim.pose_t)))
		elif want == "book":
			var other := sk.global_transform * sk.get_bone_global_pose(HumanBuilder.MAO_E)
			p = p.lerp(other * Vector3(-0.022, -hl * 0.55, 0.012), 0.5)
			orient *= Basis(Vector3.RIGHT, -0.58)
		_prop_node.global_transform = Transform3D(orient, p)
	elif want in ["caneca", "copo"]:
		if anim.pose in ["brew", "beber"]:
			var cup := anim.meal.cup
			var offset := anim.sk.get_bone_global_pose(HumanBuilder.MAO_D).origin - anim.meal.wrist
			cup.origin += offset
			_prop_node.transform = cup
		else:
			_prop_node.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), p)
	else:
		_prop_node.global_transform = Transform3D(hb.basis.orthonormalized(), p)


func _make_prop(kind: String) -> Node3D:
	var n := Node3D.new()
	n.name = kind
	add_child(n)
	var mi := MeshInstance3D.new()
	n.add_child(mi)
	var m := StandardMaterial3D.new()
	match kind:
		"cue", "marker":
			var rod := CylinderMesh.new()
			var long := kind == "cue"
			rod.height = 1.46 if long else 0.135
			rod.bottom_radius = 0.016 if long else 0.009
			rod.top_radius = 0.006
			mi.mesh = rod
			mi.rotation.x = PI * 0.5
			mi.position.z = 0.34 if long else 0.023
			m.albedo_color = Color("cb9659") if long else Color("164589")
		"book", "remote":
			var mb := MeshBatch.new()
			if kind == "book":
				for side: float in [-1.0, 1.0]:
					var base := Transform3D(Basis(Vector3.BACK, side * 0.15), Vector3(side * 0.078, 0, 0))
					mb.box(base, Vector3(0.154, 0.022, 0.208), Mats.surface("papelada"))
					mb.box(base.translated_local(Vector3(0, -0.014, 0)), Vector3(0.157, 0.005, 0.212), Mats.surface("couro_preto"))
					for i in 8:
						mb.box(base.translated_local(Vector3(0, 0.0115, i * 0.017 - 0.065)), Vector3(0.11, 0.001, 0.002), Mats.surface("metal_grafite"))
			else:
				mb.rbox(Transform3D.IDENTITY, Vector3(0.046, 0.019, 0.148), 0.005, Mats.surface("metal_preto"))
				for i in 5:
					mb.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.011, i * 0.02 - 0.028)), Vector3(0.029, 0.003, 0.01), Mats.surface("papelada"))
			mi.mesh = mb.commit()
			return n
		"caneca", "copo":
			mi.mesh = MealProps.drinkware(kind == "caneca")
			return n
		"celular":
			var b := BoxMesh.new()
			b.size = Vector3(0.012, 0.15, 0.072)
			mi.mesh = b
			m.albedo_color = Color(0.08, 0.08, 0.09)
			m.roughness = 0.25
			var tela := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.064, 0.135)
			tela.mesh = q
			tela.rotation_degrees = Vector3(0, -90, 0)
			tela.position = Vector3(-0.0065, 0, 0)
			var tm := StandardMaterial3D.new()
			tm.albedo_color = Color(0.55, 0.7, 0.95)
			tm.emission_enabled = true
			tm.emission = Color(0.45, 0.6, 0.9)
			tm.emission_energy_multiplier = 0.8
			tela.material_override = tm
			n.add_child(tela)
		"cigarro":
			var c3 := CylinderMesh.new()
			c3.top_radius = 0.0045
			c3.bottom_radius = 0.0045
			c3.height = 0.08
			mi.mesh = c3
			mi.rotation_degrees = Vector3(0, 0, 90)
			m.albedo_color = Color(0.96, 0.95, 0.92)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n
