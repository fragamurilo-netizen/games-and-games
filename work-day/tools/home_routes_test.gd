extends Node
## --tool=home_routes_test. Usa os mesmos atores, box, colisões e seleção da casa.
const STEP := OfficeLayout.CELL / 2.0
var home := HomeSim.new()
var scene := preload("res://scripts/home/home_view.gd").new()
var walk := scene.walk
var checks := 0
var failed := 0
var rooms := {}
var spawn := Vector3.ZERO


func _check(ok: bool, key: String) -> void:
	checks += 1
	if not ok:
		push_error(key)
		failed += 1


func _routes() -> void:
	# Passos ortogonais, sem atalhos diagonais nas quinas. O ponto intermediário
	# também passa pela colisão real, como nos subpassos de home_walk.step.
	var queue: Array[Vector3] = [spawn]
	var seen := {spawn:true}
	var index := 0
	while index < queue.size():
		var p := queue[index]
		index += 1
		var room := home.layout.room_at(p)
		if not rooms.has(room):
			rooms[room] = PackedVector3Array()
		rooms[room].append(p)
		for direction: Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var next := p + STEP * direction
			if seen.has(next) or not walk._free(next) or not walk._free(p.lerp(next,0.5)):
				continue
			queue.append(next)
			seen[next] = true
	print("Casa · ",queue.size()," pontos acessíveis a partir de ",spawn)


func _aim(p: Vector3, target: Vector3) -> Dictionary:
	scene._actors.boss.node.position = p
	var dir := target - p
	walk.yaw = atan2(-dir.x,-dir.z)
	return walk.target(scene._actors)


func _reach(room: String, point: Vector3, id: String, kind: String) -> bool:
	var closest := INF
	for p: Vector3 in rooms.get(room,[]):
		var dist := p.distance_to(point)
		closest = minf(closest,dist)
		if dist > 2.0 or dist < 0.35:
			continue
		var target := _aim(p,point)
		if target.get("kind") == kind and target.get("id") == id:
			print("Alvo ",id," · ",p," · %.2f m" % dist)
			return true
	print("Sem acesso a ",id," · menor distância ",closest," · ",room," ",point)
	return false


func _near(room: String, pos: Vector3) -> bool:
	for point: Vector3 in rooms.get(room,[]):
		if point.distance_to(pos) < STEP and walk._free(point.lerp(pos,0.5)):
			return walk._free(pos)
	return false


func _ready() -> void:
	home.setup("m",42)
	home.arrive_home(18.6,1)
	add_child(scene)
	scene.setup(home)
	scene.set_walk(true)
	scene.set_process(false)
	spawn = scene._actors.boss.node.position
	_check(scene.shower.is_inside_tree() and not home.bathroom_locked(), "Box montado e livre")
	_check(walk._free(spawn), "Ponto de chegada livre %s" % spawn)
	_routes()
	for id: String in home.layout.rooms:
		_check(rooms.has(id), "Sem caminho para " + home.layout.room_name(id))
	_check(_near(home.layout.room_at(home.layout.entrance_in),home.layout.entrance_in), "Entrada da casa")
	for obj: Dictionary in home.objects.objects.values():
		_check(_reach(obj.room,obj.pos,obj.id,"object"),"Interação inalcançável " + obj.id)
	for m: Dictionary in home.family:
		_check(_reach(m.sala,scene._actors[m.id].node.position,m.id,"family"),"Pessoa ou pet inalcançável " + m.id)
	var car := home.objects.find_kind("carro")
	_check(_near(car.room,walk.CAR_ENTRY), "Lateral do carro " + str(walk.CAR_ENTRY))
	_check(_aim(walk.CAR_ENTRY,car.pos).get("id") == car.id,"Interação ao lado do carro")
	var box := home.objects.find_kind("chuveiro")
	_check(not walk._free(box.pos),"Sem atravessar o vidro do box")
	var front := scene.shower.to_global(Vector3(0,0,1.20))
	_check(_near("B",front) and _aim(front,box.pos).get("id") == box.id,"Interação na frente do box")
	scene._actors.boss.node.position = spawn
	home.advance(12)
	scene.update_scene(true)
	_check(home.bathroom_locked() and not walk._free(front),"Porta ocupada")
	var wait := false
	for door: AABB in walk._closed:
		for p: Vector3 in rooms.get("E",[]):
			if _aim(p,door.get_center()).get("kind") == "wait":
				wait = true
				break
	_check(wait and home.wait_for_bathroom() and walk._free(front),"Aguardar no corredor e entrar")
	home.sleep_until_morning()
	scene.update_scene(true)
	_check(_near("Q",scene._actors.boss.node.position),"Do quarto ao carro ao amanhecer")
	scene.queue_free()
	await get_tree().process_frame
	print("Rotas da casa · verificações ",checks," · falhas ",failed)
	get_tree().quit(1 if failed else 0)
