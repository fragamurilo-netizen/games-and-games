extends RefCounted
## Locomoção contínua na planta da casa. As portas são os vãos da malha,
## e a célula de destino é a mesma que a simulação usa para os móveis.
const WALK := 1.53
const RANGE := 2.05
const CAR_ENTRY := Vector3(20.84, 0, 7.02)
var home: HomeSim
var first := false
var active := false
var paused := false
var yaw := 0.0
var pitch := -0.12
var arm := 2.3
var distance := 2.3
var speed := 0.0
var _walls: Array[AABB] = []
var _closed: Array[AABB] = []
var _elapsed := 0.0
var _shower: Node3D
var action_time := 0.0
var action := ""
var look_target := Vector3.INF
var _approach := PackedVector3Array()
var _chair := Vector3.INF
var _stand := Vector3.INF
var _sitting := 0.0


func setup(h: HomeSim, shower: Node3D) -> void:
	home = h
	_shower = shower
	for w: Dictionary in h.layout.walls:
		if (w.left == "" or w.right == "") and (w.left in ["V","J"] or w.right in ["V","J"]):
			continue # a cerca baixa do jardim fica abaixo da câmera
		var a: Vector2 = w.a
		var b: Vector2 = w.b
		var low := a.min(b)
		var size := (a-b).abs()
		_walls.append(AABB(Vector3(low.x-0.10,0,low.y-0.10), Vector3(size.x+0.2,2.8,size.y+0.2)))
	for door: Dictionary in h.layout.doors:
		if door.left != "B" and door.right != "B":
			continue
		var a: Vector2 = door.a
		var b: Vector2 = door.b
		_closed.append(AABB(Vector3(a.x-0.12,0,a.y-0.12),Vector3(b.x-a.x+0.24,2.8,b.y-a.y+0.24)))


func reset() -> void:
	pitch = -0.12
	yaw = 0.0
	arm = distance
	_approach.clear()
	_chair = Vector3.INF
	_sitting = 0.0
	_elapsed = 0.0
	speed = 0.0
	action_time = 0.0
	action = ""
	look_target = Vector3.INF


func look(delta: Vector2) -> void:
	yaw = wrapf(yaw - delta.x * 0.0027, -PI, PI)
	pitch = clampf(pitch - delta.y * 0.0027, -1.23, 1.12)


func _free(p: Vector3) -> bool:
	var l := home.layout
	if p.x < 0.18 or p.z < 0.18 or p.x > l.W-0.18 or p.z > l.D-0.18:
		return false
	if l.nav.is_point_solid(l.to_cell(p)):
		return false
	if l.room_at(p) == "B" and (home.bathroom_locked() or _shower.contains(p, 0.15)):
		return false
	# Complementos da decoração que não são móveis da planta.
	if absf(p.z - 3.83) < 0.33 and (absf(p.x - 1.81) < 0.35 or absf(p.x - 4.19) < 0.35):
		return false
	if absf(p.z - 10.4) < 1.24 and absf(p.z - 10.4) > 0.69 and absf(p.x - 8.60) < 0.78:
		return false
	if p.z > 14.2 and p.x < 16.1 and absf(p.x-5.5) > 1.05:
		return false
	return true


func approaching() -> bool:
	return not _approach.is_empty()


func release(player: Node3D) -> void:
	if _sitting > 0.0 and _stand.is_finite():
		player.position = _stand
	_sitting = 0.0
	_chair = Vector3.INF
	_approach.clear()
	action = ""
	action_time = 0.0
	look_target = Vector3.INF


func perform(player: Node3D, verb: String) -> void:
	release(player)
	action = verb
	action_time = 5.3 if action == "banho" else 3.5
	var obj: Dictionary = home.objects.objects[home.target]
	look_target = obj.pos
	if verb in ["sentar","ler","descansar"]:
		var best := INF
		for slot: Dictionary in home.layout.slots_by_tag("descansar"):
			var d := player.position.distance_to(slot.approach)
			if slot.room == obj.room and d < best:
				best = d
				_chair = slot.pos
				_stand = slot.approach
				look_target = slot.pos + Basis(Vector3.UP,slot.yaw).z
	elif verb == "jantar":
		# As cadeiras de jantar são parte do cenário da residência.
		var side := 1.0 if player.position.z >= obj.pos.z else -1.0
		var x := 8.15 if player.position.x < 8.6 else 9.05
		_chair = Vector3(x,0,obj.pos.z + side*0.98)
		_stand = _chair + Vector3(0,0,side*0.45)
	if _chair.is_finite():
		_approach = home.layout.path(player.position,_stand)
	elif verb in ["cozinhar","ovo","lavar_louca","escovar","barbear","agua","cerveja","lanche","roupa"] and _free(obj.approach):
		_approach = home.layout.path(player.position,obj.approach)


func step(player: Node3D, dt: float) -> bool:
	speed = 0.0
	if paused:
		return false
	var motion := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): motion.z -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): motion.z += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): motion.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): motion.x += 1
	if not motion.is_zero_approx() and action != "" and action != "banho":
		release(player)
	if approaching():
		var dir := _approach[0]-player.position
		if dir.length_squared() > 0.001:
			player.rotation.y = lerp_angle(player.rotation.y,atan2(dir.x,dir.z),minf(1.0,dt*13))
		player.position = player.position.move_toward(_approach[0],dt*WALK)
		if player.position.is_equal_approx(_approach[0]):
			_approach.remove_at(0)
		speed = WALK
		return false
	if action != "":
		action_time = maxf(0.0, action_time - dt)
		if action_time <= 0.0:
			release(player)
		elif _chair.is_finite():
			_sitting = minf(1.0,_sitting+dt/0.62)
			player.position = _stand.lerp(_chair,smoothstep(0.0,1.0,_sitting))
	if action == "banho":
		return false
	if not motion.is_zero_approx():
		var rate := WALK * (OfficeSim.RUN_MULTIPLIER if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		var stride := Basis(Vector3.UP, yaw) * motion.normalized() * rate * minf(0.2, dt)
		# Dividir o avanço antes de testar os dois eixos impede atravessar uma
		# quina ao correr, inclusive quando há um quadro longo.
		var steps := maxi(1, ceili(stride.length()/0.075))
		var part := stride / steps
		var start := player.position
		for i in steps:
			var x := player.position + Vector3.RIGHT * part.x
			if _free(x):
				player.position = x
			var z := player.position + Vector3.BACK * part.z
			if _free(z):
				player.position = z
		var moved := player.position - start
		if moved.length_squared() > 0.000001:
			player.rotation.y = lerp_angle(player.rotation.y, atan2(moved.x,moved.z), 1.0-exp(-dt*16.0))
			speed = moved.length() / maxf(0.001,dt)
			home.player_room = home.layout.room_at(player.position)
			home.target = ""
			home.last_member = ""
			home.last_action = ""
	elif look_target.is_finite():
		var d := look_target - player.position
		player.rotation.y = lerp_angle(player.rotation.y, atan2(d.x,d.z), 1.0-exp(-dt*9.0))
	_elapsed += dt
	if _elapsed >= 1.5:
		_elapsed -= 1.5
		home.advance(1.0)
		return true
	return false


func _arm_length(eye: Vector3, target: Vector3) -> float:
	var limit := eye.distance_to(target)
	for box: AABB in _walls:
		var hit: Variant = box.intersects_segment(eye,target)
		if hit is Vector3:
			limit = minf(limit, maxf(0.0,eye.distance_to(hit)-0.085))
	if home.bathroom_locked():
		for box: AABB in _closed:
			var hit: Variant = box.intersects_segment(eye,target)
			if hit is Vector3:
				limit = minf(limit, maxf(0.0,eye.distance_to(hit)-0.1))
	# O braço também recolhe no box, no carro e nos móveis altos.
	var ray := (target-eye).normalized()
	var point := 0.1
	while point < limit:
		var p := eye + ray * point
		if _shower.contains(p,0.12) or (p.y < 1.58 and absf(p.x-19.5) < 1.04 and absf(p.z-7.5)<2.23) or (p.y < 2.05 and p.x > 15.93 and p.x < 17.0 and absf(p.z-9.0)<0.52):
			return maxf(0.0,point-0.12)
		point += 0.1
	return limit


func camera(eye: Camera3D, entry: Dictionary, dt: float) -> void:
	var player: Node3D = entry.node
	var height := float(home.boss_look.get("altura", 1.74))
	var drop := float(entry.anim._cur_root.y) if entry.anim != null else 0.0
	var angle := Basis.from_euler(Vector3(pitch,yaw,0))
	eye.near = 0.04
	eye.fov = 73.0 if first else 65.0
	var base := player.position + Vector3.UP * clampf(height-0.125+drop,0.82,2.15)
	if first:
		eye.transform = Transform3D(angle,base)
		player.hide()
		return
	var center := base - Vector3.UP*0.21
	var ideal := center + angle.z * distance + angle.x * 0.33
	ideal.y = clampf(ideal.y,0.24,2.49)
	var limit := _arm_length(center, ideal)
	arm = minf(limit,lerpf(arm,limit,1.0-exp(-dt*9.0)))
	var offset := (ideal-center).normalized() * arm
	player.visible = arm > 0.51
	eye.transform = Transform3D(angle,center+offset)


func _score(p: Vector3, at: Vector3, reach: float) -> float:
	var d := at - p
	d.y = 0.0
	if d.length() > reach:
		return INF
	var dot := d.normalized().dot(-Basis(Vector3.UP,yaw).z)
	if dot < -0.24 and d.length() > 0.72:
		return INF
	return d.length() + (1.0-dot) * 1.4


func target(actors: Dictionary) -> Dictionary:
	var pos: Vector3 = actors.boss.node.position
	var here := home.layout.room_at(pos)
	var best := INF
	var result := {}
	if home.bathroom_locked():
		for door: AABB in _closed:
			if _score(pos,door.get_center(),1.7) < 2.0:
				return {"kind":"wait","id":"B","label":home.bathroom_message(),"at":door.get_center()}
	for obj: Dictionary in home.objects.in_room(here):
		var score := _score(pos,obj.pos,3.05 if obj.kind == "carro" else RANGE)
		if score < best:
			best = score
			result = {"kind":"object","id":obj.id,"label":obj.name,"at":obj.pos}
	for m: Dictionary in home.family:
		if m.sala != here or m.id == home.shower_occupant():
			continue
		var at: Vector3 = actors[m.id].node.position
		var score := _score(pos,at,2.35)
		if score < best:
			best = score
			result = {"kind":"family","id":m.id,"label":m.nome,"at":at}
	return result
