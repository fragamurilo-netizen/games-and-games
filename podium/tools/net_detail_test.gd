extends Node
## Rede tubular com a mesma malha de simulação no gol, na quadra e no aro.
## bash tools/run.sh --foto net_detail_test --out=/tmp/fios
var bad := 0
var checks := 0
var cam: Camera3D
var prefix := ""


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		if bad < 5:
			print("FALHOU ",what)


func frame(id: String, eye: Vector3, point: Vector3, z: float) -> void:
	if prefix.is_empty():
		return
	cam.position = eye
	cam.look_at(point)
	cam.fov = z
	for i in 2:
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg(prefix+"_"+id+".jpg",0.96)


func _ready() -> void:
	var wire := preload("res://scripts/venue/net_rope.gd").new()
	wire._cols = 2
	wire._rows = 1
	var nodes := PackedVector3Array([Vector3(-1.0,0.125,3.0),Vector3(2,-0.5,0)])
	var image := wire._image(nodes)
	check(image.get_format() == Image.FORMAT_RGBAF and image.get_pixel(0,0) == Color(-1,0.125,3,1),"nó XYZ com quarto canal")
	nodes[1] = Vector3(0.0,1.25,-0.0625)
	check(wire._image(nodes).get_pixel(1,0) == Color(0,1.25,-0.0625,1),"nó após o impacto")
	wire.free()
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--out="):
			prefix = s.substr(6)
	RenderingServer.render_loop_enabled = false
	Stage.quality = 2
	Sport.draw_anim = true
	var world := Node3D.new()
	add_child(world)
	cam = Camera3D.new()
	world.add_child(cam)
	if not prefix.is_empty():
		Stage.sky(world,"dia",33.0)
		Stage.ground(world,"grama",Vector2(48,48))
	var p := Stage.net(world,Vector3(-5.4,0,0),Vector3(5.4,0,0),1.07,0.052,0.06,Color("#303644"),0.156)
	var ball := Gear.ball("tenis")
	world.add_child(ball)
	ball.position = Vector3(0,0.78,0.032)
	await frame("fita",Vector3(1.18,1.03,1.09),Vector3(0,0.75,0),24.0)
	p.step_ball(ball.position,Vector3(0,1,-17),0.035,1.0/60)
	check(p.awake > 0.0,"contato na fita")
	for j in 3:
		p.step_ball(Vector3.ONE*90,Vector3.ZERO,0.035,1.0/60)
	await frame("tensao",Vector3(1.18,1.03,1.09),Vector3(0,0.75,0),24.0)
	for k in p.P.size():
		if p.pin[k]:
			check(p.P[k]==p.H[k],"amarras")
	var hoop := HoopNet.new()
	world.add_child(hoop)
	hoop.position = Vector3(0,3.05,4.0)
	hoop.build()
	check(hoop.panels.size()==12,"doze ganchos")
	hoop.set_process(false)
	var b := Build.new()
	var ring: Array = []
	for i in 56:
		ring.append(Vector3(0.235*cos(TAU*i/56),3.05,4+0.235*sin(TAU*i/56)))
	b.color("#f54e18",0.28).tube(ring,0.014,10,true)
	world.add_child(b.node())
	ball.visible = false
	var basket := Gear.ball("basquete")
	world.add_child(basket)
	hoop.src = func() -> Vector3: return basket.position
	basket.position = Vector3(0,3.27,4)
	await frame("aro",Vector3(0.9,3.22,5.18),Vector3(0,3.0,4),31)
	hoop.strike(Vector3(0,3.02,4),Vector3(1,-5.2,0),0.9)
	for j in 120:
		basket.position = Vector3(0.034, 3.18 - (j+1)*0.078, 4)
		hoop._process(1.0/60)
		if j==4:
			await frame("cesta",Vector3(0.9,3.22,5.18),Vector3(0,3.0,4),31)
		for i in hoop.panels.size():
			var a: NetCloth = hoop.panels[i]
			var next: NetCloth = hoop.panels[(i+1)%hoop.panels.size()]
			if j < 10:
				for k in a.P.size():
					if a.pin[k]:
						check(a.P[k] == a.H[k],"gancho imóvel")
					else:
						check(a.to_global(a.P[k]).distance_to(basket.position) > 0.1229,"fio fora da bola")
			for k in a.NV:
				var rim := a.P[(k+1)*a.NU-1]
				check(rim.is_finite() and rim.distance_to(next.P[k*next.NU]) < 0.0001,"costura do aro")
	if not prefix.is_empty():
		check(p.ropes != null and p.ropes.mesh.get_surface_count()==1,"fios com seção")
		print("Vértices da rede de quadra ",p.ropes.mesh.surface_get_array_len(0))
	print("Redes · %d verificações · %d falhas" % [checks,bad])
	get_tree().quit(1 if bad else 0)
