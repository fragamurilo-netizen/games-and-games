extends Node
## --headless -- --tool=improv_motion_test
## Executa todas as variantes pelo mesmo caminho das ações da diretoria.
const B = preload("res://scripts/actors/body/bones.gd")
const Motion = preload("res://scripts/actors/improv_motion.gd")
var checks := 0
var failed := 0
var reactions := {}
var boss := Worker.new()
var peer := Worker.new()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _actor(w: Worker, chief: bool) -> void:
	add_child(w)
	w.is_boss = chief
	w._common()
	var look := {"idade":37, "sexo":"f" if chief else "m", "altura":1.64 if chief else 1.84}
	w.body = HumanBuilder.instantiate(look)
	w.add_child(w.body)
	w.anim = HumanAnimator.new()
	w.anim.setup(w.body.get_node("esqueleto"), w.body.get_meta("j"), 801 if chief else 598)
	w.head_h = w.anim.H


func _ready() -> void:
	_actor(boss, true)
	_actor(peer, false)
	for id: String in Motion.KINDS:
		for option in 2:
			_run(id, option)
			await get_tree().process_frame
	_check(reactions.has("laugh") and reactions.has("annoyed") and reactions.has("neutral"), "três humores na plateia")
	print("GESTOS DE IMPROVISO | verificações ",checks," | reações ",reactions," | falhas ",failed)
	get_tree().quit(1 if failed else 0)


func _run(id: String, option: int) -> void:
	var sim := OfficeSim.new()
	sim.setup("agencia", "f", 777)
	sim._next_check = INF
	for i in 16:
		sim.tick(0.25)
	sim.hour = 11.0
	var show := sim.improv
	var target := show.targets()[0].id if show._index[id].target else ""
	var label := "%s/%d " % [id, option]
	var reason := show.start(id, target, option)
	_check(reason.is_empty(), label + reason)
	for i in 190:
		sim.tick(0.25)
		if not show.active.is_empty() or sim.boss.task.is_empty():
			break
	_check(not show.active.is_empty(), label + "começou")
	if show.active.is_empty():
		return
	var audience: Employee = sim.by_id[target if not target.is_empty() else show.active.people[0]]
	boss.sim = sim
	peer.sim = sim
	peer.emp = audience
	boss._display_ready = false
	peer._display_ready = false
	boss.tick(0.03, 0.03)
	peer.tick(0.03, 0.03)
	var sk := boss.anim.sk
	var can_sit := HumanAnimator.is_seated_pose(peer._pose)
	var start_pose := sk.get_bone_pose_rotation(B.BRACO_D)
	var mobile := 0.0
	var foot := sk.get_bone_global_pose(B.PE_E).origin
	var step := 0.0
	var props := boss._improv_props
	var shows_item := id not in ["mimic", "dance"]
	var valid := true
	var seen := false
	var seated := true
	var release_y := 0.0
	var flight := 0
	var arrivals := {}
	var colors := false
	var detail := false
	var duration: int = show.active.duration
	for i in duration * 15:
		sim.tick(1.0 / 15.0)
		boss.tick(0.1,0.1)
		peer.tick(0.1,0.1)
		var act := boss.anim.improv
		if act.weight < 0.65:
			continue
		seen = true
		reactions[peer.anim.improv.reaction] = true
		if can_sit and not HumanAnimator.is_seated_pose(peer.anim.pose):
			seated = false
		for joint: int in [B.MAO_D, B.MAO_E, B.CABECA, B.PEITO, B.PE_D, B.PE_E]:
			valid = valid and sk.get_bone_global_pose(joint).is_finite() and peer.anim.sk.get_bone_global_pose(joint).is_finite()
		mobile = maxf(mobile, start_pose.angle_to(sk.get_bone_pose_rotation(B.BRACO_D)))
		step = maxf(step, foot.distance_to(sk.get_bone_global_pose(B.PE_E).origin))
		if shows_item:
			valid = valid and is_instance_valid(props.held) and props.held.mesh.get_surface_count() > 0 and props.held.global_transform.is_finite()
		if id == "radio":
			detail = detail or (props.speaker.stream.get_length() > 2 and props.extra.global_transform.is_finite())
		if id == "birthday":
			detail = detail or (act.time > act.duration*0.65 and not props.extra.visible)
		if id == "printer":
			detail = detail or (act.time <= 1.17 and absf(props.held.global_position.y - 0.856) < 0.02)
		if id == "party":
			colors = colors or props.confetti.visible
		if id == "sport":
			valid = valid and props.basket.global_position.is_equal_approx(act.target)
			if act.relative < 0.0:
				release_y = props.held.global_position.y
				valid = valid and props.held.visible
			elif act.relative < act.flight:
				if props.held.global_position.y > release_y + 0.06:
					flight += 1
			elif act.relative >= act.flight + 0.52 and not arrivals.has(act.attempt):
				var pos := props.held.global_position - act.target
				var inside := Vector2(pos.x,pos.z).length() < 0.16
				arrivals[act.attempt] = true
				valid = valid and inside == act.hit
		if i == 17:
			var before := sk.get_bone_pose_rotation(B.MAO_D)
			boss.tick(0.0,0.0)
			_check(before.angle_to(sk.get_bone_pose_rotation(B.MAO_D)) < 0.002, label + "pausa preserva o gesto")
	_check(seen and valid, label + "ossos e objetos")
	_check(mobile > 0.1, label + "braço da chefia")
	_check(seated, label + "preserva assento")
	if id in ["printer", "birthday", "radio"]:
		_check(detail, label + "objeto em ação")
	if id == "dance":
		_check(step > 0.06, label + "pés participam da dança")
	if id == "party":
		_check(colors, label + "chuva de confetes")
	if id == "sport":
		_check(flight > 0 and arrivals.size() == 1 + option * 2, label + "trajetórias completas")
	sim.tick(0.1)
	boss.tick(0.15,0.15)
	peer.tick(0.15,0.15)
	_check(show.active.is_empty() and props.held == null and props.extra == null and props.confetti == null and props.basket == null, label + "objetos retirados")
	print(label, "movimento ", snappedf(mobile, 0.01)," rad  |  falhas acumuladas ",failed)
