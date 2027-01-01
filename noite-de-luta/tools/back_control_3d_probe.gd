extends SceneTree
## godot --headless --script res://tools/back_control_3d_probe.gd
## Controle lateral e mata-leão em atletas fictícios, nos dois lados da lona.
const Mat := preload("res://scripts/ui/fight2d/mat_3d.gd")
var limits := {}
var failures := 0
var frames := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures < 8:
			printerr(label)


func _measure(name_of: String, value: float, lo: float, hi: float) -> void:
	var span: Vector2 = limits.get(name_of, Vector2(INF,-INF))
	limits[name_of] = Vector2(minf(span.x,value),maxf(span.y,value))
	_check(value>=lo and value<=hi,"%s fora da faixa %.3f" % [name_of,value])


func _gap(v: Vector3, a: Vector3, b: Vector3) -> float:
	return v.distance_to(Geometry3D.get_closest_point_to_segment(v,a,b))


## Igual a menos do arredondamento: 0,00001 é um centésimo de milímetro.
func _still(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	for n in a.size():
		if a[n].distance_to(b[n])>0.00001:
			return false
	return a.size()==b.size()


func _contacts(mat: Mat, ride: bool, arm: int) -> void:
	var top: PackedVector3Array = mat.shown[mat._top]
	var bot: PackedVector3Array = mat.shown[1-mat._top]
	var u := 0.5*(mat._build[0].u+mat._build[1].u)
	var chest := top[Mat.HIP].lerp(top[Mat.NECK],0.70)
	var back := bot[Mat.HIP].lerp(bot[Mat.NECK],0.70)
	var elbow := top[Mat.EL+arm]
	var wrist := top[Mat.WR+arm]
	_measure("peito e costas",chest.distance_to(back)/u,0.72,1.15)
	_measure("cabeças",top[Mat.HEAD].distance_to(bot[Mat.HEAD])/u,0.68,1.74)
	if not ride:
		_measure("antebraço e pescoço",_gap(bot[Mat.NECK],elbow,wrist)/u,0.23,0.64)
	for i in 2:
		var palm := bot[Mat.WR+i]+bot[Mat.EL+i].direction_to(bot[Mat.WR+i])*0.24*u
		_measure("luva e antebraço",_gap(palm,elbow,wrist)/u,0.03,0.52)
		# O gancho encosta com a canela, sem entrar: a de cima deita na coxa, a de baixo prende a canela.
		# Medir pelo tornozelo aceitava a perna dobrada ao contrário (`ground_legs_probe`).
		var on := Mat.HP if i==arm else Mat.KN
		var near := Geometry3D.get_closest_points_between_segments(top[Mat.KN+i],top[Mat.AN+i],bot[on+i],bot[on+i+2])
		var hook := near[0].distance_to(near[1])/u
		if i==arm:
			# Panturrilha e coxa somam 0,60 a 0,74 de carne (`solid_bodies_3d.gd`): menos que 0,42 é perna dentro de perna.
			_measure("gancho e coxa",hook,0.42,0.78)
		else:
			_measure("gancho e canela",hook,0.28,0.61)
	for points: PackedVector3Array in [top,bot]:
		for n in points.size():
			_check(points[n].is_finite() and points[n].y>=0.0,"Articulação fora da lona: ponto %d de quem está %s, %.3f" % [n,"por cima" if points==top else "por baixo",points[n].y])
	frames += 1


func _probe(stage: FightStage2D, figs: Array, top: int, flip: bool, ride: bool) -> void:
	var mat := Mat.new()
	for i in 2:
		mat._measure(i,figs[i])
	mat._top = top
	mat._g = "costas"
	mat._pick = 2
	mat._yaw = 1.84 if top == 0 else -0.2
	mat._flip = flip
	if not ride:
		mat._key = "mata_leao"
		mat._fin = Mat.Fins.sheet(mat._key,mat._g)
		mat._prey = 1-top
	var arm := 0 if mat._mirror()>0.0 else 1
	var dt := 1.0/60.0
	for n in 181:
		var t := n*dt
		mat._taut = 0.0 if ride else sin(PI*n/180.0)
		mat._solve(stage,{},"pausa" if ride else "aperta",0.4,t,dt)
		_contacts(mat,ride,arm)
		var previous: PackedVector3Array = mat.shown[top]
		mat._solve(stage,{},"pausa" if ride else "aperta",0.4,t,0.0)
		_check(_still(previous,mat.shown[top]),"O mesmo instante mudou de pose")
	if not ride:
		mat._tap = 0.18
		mat._solve(stage,{},"fim",0.4,3.1,dt)
		_check(mat.open[1-top][1-arm]>0.79,"Mão de desistência presa")


## A reprise deve reencontrar até as mãos de quem se defende na mesma
## altura, sem resolver o encaixe de novo na posição do quadro posterior.
func _replay(stage: FightStage2D, view: FightView3D) -> void:
	var beat := {"r":1,"t":1.0,"type":"queda","side":0,"pos":"chao","g":"costas",
		"top":0,"cage":false,"dist":1,"td":"duas_pernas","ok":true}
	stage.add_beat(beat)
	var dt := 1.0/60.0
	var sent := false
	var tape := []
	for tick in 420:
		stage._process(dt)
		view._process(dt)
		if not sent and tick>30 and stage.idle():
			stage.add_beat(beat.merged({"type":"fin","sub":"mata_leao","lock":true},true))
			sent = true
		if view._floor._key == "mata_leao" and view._floor._u>=0.99:
			tape.append([stage._frame(dt),view._free.duplicate(true)])
			if tape.size()==5:
				break
	_check(tape.size()==5,"Faltou o encaixe na gravação")
	stage.replay = {"test":true}
	stage._ended = true
	tape.reverse()
	for entry: Array in tape:
		stage._apply_frame(entry[0])
		view._stage_cast()
		for i in 2:
			_check(view._free[i].get("points")==entry[1][i].points,"Posição mudou na reprise")
			_check(view._free[i].get("palms")==entry[1][i].palms,"Pegada mudou na reprise")
	print("Quadros de reprise conferidos ",tape.size())


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 5
	for category: String in ["M77","F57"]:
		var a := FighterGenerator.make(w,category,74,28,false,"BRA")
		var b := FighterGenerator.make(w,category,74,29,false,"USA")
		var stage := FightStage2D.new()
		stage.setup(w,a,b)
		stage.intro = false
		var view := FightView3D.new()
		view.setup(stage)
		root.add_child(view)
		await process_frame
		view.set_process(false)
		stage.set_process(false)
		var rng := w.rng.state
		for top in 2:
			for flip: bool in [false,true]:
				for ride: bool in [false,true]:
					_probe(stage,view._figs,top,flip,ride)
		_replay(stage,view)
		_check(rng==w.rng.state,"Sorteio alterado")
		view.queue_free()
		await process_frame
	for k in limits:
		print(k," em alturas de cabeça ", limits[k])
	print("Controle das costas | quadros %d | falhas %d" % [frames,failures])
	quit(int(failures>0))
