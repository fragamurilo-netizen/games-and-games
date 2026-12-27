extends Node3D
## Pessoas da rua têm o mesmo esqueleto dos funcionários. Não entram no quadro
## de pessoal da empresa nem recebem rotinas ou recursos do OfficeSim.
var actors: Array[Dictionary] = []
var _player := Vector3.ZERO
var _clock := 0.0


func setup(people: Array, stalls: Dictionary) -> void:
	for spec: Dictionary in people:
		var place: String = spec.get("loja","")
		var model := Node3D.new()
		model.name = spec.aparencia.nome
		add_child(model)
		var lane: Array = spec.get("via",[])
		if not lane.is_empty():
			model.position = Vector3(lane[0],0,lane[1])
			model.rotation.y = PI*0.5*signf(lane[2])
		else:
			model.position = stalls[place]
		actors.append({"node":model,"job":HumanBuilder.start(spec.aparencia),"anim":null,
			"interval":0.0,"place":place,"lane":lane,"greeting":0.0,"near":false})


func _exit_tree() -> void:
	for actor in actors:
		if actor.job != null:
			actor.job.drop()
	actors.clear()


func react(place: String) -> void:
	for actor in actors:
		if actor.place == place:
			actor.greeting = 2.75
			if actor.anim != null:
				actor.anim.play_action("aceno")


func advance(dt: float, player: Vector3) -> void:
	_clock += dt
	_player = player
	var can_assemble := true
	var cam := get_viewport().get_camera_3d()
	for person in actors:
		var unit: Node3D = person.node
		if person.job != null:
			# Uma montagem por quadro. As seis malhas são calculadas fora da
			# thread de renderização e reaproveitadas nas próximas visitas.
			if not can_assemble or not person.job.done():
				continue
			var body := HumanBuilder.assemble(person.job.take())
			person.job = null
			unit.add_child(body)
			person.anim = HumanAnimator.new()
			person.anim.setup(body.get_node("esqueleto"),body.get_meta("j"),absi(unit.name.hash()))
			can_assemble = false
		var anim: HumanAnimator = person.anim
		if person.lane.is_empty():
			_serve(person,unit,anim,dt)
		else:
			_walk(person,unit,anim,dt)
		var center := unit.global_position + Vector3.UP
		var distance := center.distance_squared_to(cam.global_position) if cam else 0.0
		var on_screen := cam == null or cam.is_position_in_frustum(center)
		unit.visible = on_screen or distance < 36
		var near := distance < 100
		person.interval = minf(0.16,person.interval+dt)
		if not unit.visible or person.interval < (0.032 if near else 0.074):
			continue
		anim.face_on = near
		anim.lod = 0 if near else 2
		anim.update(person.interval)
		person.interval = 0.0


func _serve(person: Dictionary, unit: Node3D, anim: HumanAnimator, dt: float) -> void:
	var gap := _player - unit.position
	var nearby := gap.length_squared() < 7.5 and gap.z > 0
	if nearby and not person.near:
		anim.play_action("aceno")
	person.near = nearby
	person.greeting = maxf(0,person.greeting-dt)
	var attention := clampf(atan2(gap.x,gap.z),-0.75,0.75) if nearby else 0.18*sin(_clock*0.7+unit.position.x)
	unit.rotation.y = lerp_angle(unit.rotation.y,attention*0.35,1.0-exp(-dt*6))
	anim.look = attention*0.65
	anim.talking = person.greeting > 0.35
	anim.smile = 0.72 if nearby else 0.18
	anim.set_pose("conversar" if anim.talking else "em_pe")


func _walk(person: Dictionary, unit: Node3D, anim: HumanAnimator, dt: float) -> void:
	var lane_z: float = person.lane[1]
	var velocity: float = person.lane[2]
	var side := 1 if velocity > 0 else -1
	var gap := _player-unit.position
	var ahead := gap.x*side
	# Ao cruzar o caminho da chefia, abre espaço do lado de fora da fila.
	var offset := 0.0
	if ahead > -0.70 and ahead < 2.25 and absf(_player.z-lane_z) < 0.72:
		offset = 0.91 if lane_z > 10 else -0.85
	var dz := move_toward(unit.position.z,lane_z+offset,dt*1.38)-unit.position.z
	unit.position.z += dz
	unit.position.x = fposmod(unit.position.x+dt*velocity+9,60)-9
	unit.rotation.y = lerp_angle(unit.rotation.y,atan2(velocity*dt,dz),1-exp(-dt*7))
	anim.look = 0.27*sin(_clock*0.6+lane_z)
	anim.speed = absf(velocity)
	anim.set_pose("andar")
