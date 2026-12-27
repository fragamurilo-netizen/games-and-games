extends Node
## Busca, ritmo e restauração do instante ao vivo.
var bad := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHOU ",label)


func _ready() -> void:
	var sport := Sport.new()
	var director := Diretor.new(sport)
	var rep := Replay.new(sport)
	director.rep = rep
	var state := {"t":1.2,"tm":1.3,"t0":0.1,"t1":2.8}
	for fps in [30.0,60.0]:
		Ctl.clear()
		director.paused = false
		rep.rate = 1.0/fps
		state.t = 1.2
		Ctl._now = {"x":true}
		director._transport(state,rep.rate)
		check(director.paused,"pausa")
		Ctl._now = {"left":true}
		director._transport(state,rep.rate)
		check(absf(float(state.t)-1.2+rep.rate)<0.0001,"quadro anterior")
		Ctl._now = {"right":true}
		director._transport(state,rep.rate)
		check(absf(float(state.t)-1.2)<0.0001,"quadro seguinte")
		Ctl._now = {"l":true}
		director._transport(state,rep.rate)
		check(state.t==state.t0 and not director.paused,"início")
		Ctl._now = {"left":true}
		director._transport(state,rep.rate)
		check(state.t==state.t0,"limite inferior")
		Ctl._now = {"r":true}
		director._transport(state,rep.rate)
		check(state.t==state.tm and director.paused,"instante decisivo")
		Ctl._now = {"right":true}
		Ctl._prev = Ctl._now.duplicate()
		for j in 240:
			director._transport(state,rep.rate)
		check(state.t==state.t1 and director.paused,"fim do recorte")
	Ctl.clear()
	var world := Node3D.new()
	add_child(world)
	var cam := TvCam.new()
	world.add_child(cam)
	var runner := Athlete.new()
	world.add_child(runner)
	var sk := Skeleton3D.new()
	sk.add_bone("base")
	runner.add_child(sk)
	var net := NetCloth.make(world,Vector3(-1,1,0),Vector3(1,1,0),Vector3(1,0,0),Vector3(-1,0,0))
	var middle := net.P.size()/2
	rep = Replay.new(world)
	for k in 30:
		net.awake = 1.0 if k>4 else 0.0
		net.P[middle].z = net.H[middle].z+(0.01*k if k>4 else 0.0)
		runner.set_wetness(k/30.0)
		runner.set_sand(1.0-k/30.0)
		runner._suor_was = k/60.0
		rep.record(1.0/60.0,cam)
	var c := rep.cut(0.0,rep.clock)
	var frames: Array = c.f
	var game_net := net.P.duplicate()
	var live := Vector3(runner.body.cloth_water,runner.sand,runner._suor_was)
	c.e = [[0.17,"som","apito",0.1,1.0,Vector3.ZERO]]
	rep.begin(c)
	for k in [16,2,19]:
		rep.seek(c,float(frames[k].t),0.0,false)
		var visible: PackedVector3Array = net.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		check(absf(visible[middle].z-net.H[middle].z-(0.01*k if k>4 else 0.0))<0.0003,"rede no quadro "+str(k))
		check(net.P==game_net,"simulação isolada")
		check(absf(float(runner.body.cloth_water)-k/30.0)<0.0001,"água")
		check(absf(runner.sand-(1.0-k/30.0))<0.0001,"areia")
		check(absf(runner._suor_was-k/60.0)<0.0001,"suor")
		check(rep._ev==(1 if k>10 else 0),"fila de som")
	rep.restore()
	check(live.is_equal_approx(Vector3(runner.body.cloth_water,runner.sand,runner._suor_was)),"retomada")
	# Bola a 75 m/s, troca de plano e último quadro do recorte.
	var ball := Node3D.new()
	world.add_child(ball)
	var pole := MeshInstance3D.new()
	world.add_child(pole)
	var grip := CylinderMesh.new()
	var bent := ArrayMesh.new()
	rep = Replay.new(world)
	rep.rate = 1.0 / 30.0
	for j in 5:
		if j == 1:
			pole.mesh = grip
		if j == 3:
			pole.mesh = bent
		if j == 4:
			cam.cut(Vector3(1, 2, 3), Vector3.ZERO)
			ball.visible = false
		ball.position.x = j * 2.5
		rep.record(rep.rate, cam)
	c = rep.cut(0, rep.clock)
	rep.begin(c)
	rep.seek(c, 2 * rep.rate, 0, false)
	check(pole.mesh == grip, "vara na corrida")
	rep.seek(c, rep.rate, 0, false)
	check(pole.mesh == null, "antes de pegar a vara")
	rep.seek(c, 3.5 * rep.rate, 0, false)
	check(is_equal_approx(ball.position.x, 6.25), "bola rápida a 30 Hz")
	rep.seek(c, 4.5 * rep.rate, 0, false)
	check(ball.visible and is_equal_approx(ball.position.x, 7.5), "último instante antes do corte")
	rep.seek(c, rep.clock, 0, false)
	check(not ball.visible and is_equal_approx(ball.position.x, 10.0), "fim exato no corte")
	rep.restore()
	check(pole.mesh == bent, "restaura a vara ao vivo")
	world.free()
	director.free()
	sport.free()
	Replay.rec = null
	print("Controles de replay: %d verificações, %d falhas" % [checks,bad])
	get_tree().quit(int(bad>0))
