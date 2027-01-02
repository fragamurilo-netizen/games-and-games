extends SceneTree
## godot --headless --path . --script res://tools/vitoria_acrobatica_probe.gd
## Mede primeiro a trajetória local e depois os próprios ossos e a lente
## que chegam à transmissão, inclusive na troca entre poses.
const M := preload("res://scripts/ui/fight2d/victory_motion.gd")
const P := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Cast := preload("res://scripts/ui/fight2d/victory_cast_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const Finish := preload("res://scripts/ui/fight2d/tv_finish_3d.gd")
var failures := 0
var checks := 0


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 8:
			printerr(msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AppSettings.fight_quality = 1
	AppSettings.reduce_motion = false
	AppSettings.sound = false
	await _film("M77", Vector2i(960,540), 0, 8)
	await _film("F57", Vector2i(390,630), 1, 6)
	print("Comemorações · %d verificações · %d falhas" % [checks, failures])
	quit(int(failures > 0))


func _jump(r: Rig2D, body: Human3D) -> void:
	var u := r.height_k
	var shoulder := body.shoulder_offset(0,u)
	var start := M.center(M.somersault(r,M.JUMP,body.hw,shoulder).points)
	var end := M.center(M.somersault(r,M.LAND,body.hw,shoulder).points)
	var height := 0.
	for i in 121:
		var x := i/120.
		var t := M.JUMP + M.AIR*x
		var p: PackedVector3Array = M.somersault(r,t,body.hw,shoulder).points
		var offset := M.center(p) - start.lerp(end,x)
		height = maxf(height,offset.y)
		_check(absf(offset.x)<.001 and absf(offset.y-.5*P.GRAVITY*(t-M.JUMP)*(M.LAND-t))<.001,"Impulso durante o voo")
		_check(p[P.HEAD].y > .85*u and p[P.AN].y>.095*u,"Parte do corpo sob a lona")
		if i == 60:
			_check(p[P.HIP].y > p[P.HEAD].y + 2.*u,"Sem inversão")
	_check(absf(height*.215-.686)<.01,"Altura do salto")
	var plant: PackedVector3Array = M.somersault(r,M.LAND+.186,body.hw,shoulder).points
	_check(plant[P.HIP].y + .65*u < M.somersault(r,M.LAND,body.hw,shoulder).points[P.HIP].y,"Pouso sem flexão")
	print("Centro de massa · elevação %.1f cm" % (height*21.5))


func _film(division: String, viewport: Vector2i, winner: int, sides: int) -> void:
	var w := GameWorld.new()
	w.rng.seed = 78
	var a := FighterGenerator.make(w,division,74.,26,false,"BRA","boxe")
	var b := FighterGenerator.make(w,division,74.,25,false,"USA","wrestling")
	var st := FightStage2D.new()
	st.setup(w,a,b)
	st.size = viewport
	st.cage_sides = sides
	st.intro = false
	st.walkout = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = viewport
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	st.lined = true
	st._ended = true
	st._winner = winner
	st._method = "DEC"
	st._end_t = 4.
	st._ann_from = [-2.1,2.1]
	st._ann = 0.
	var r: Rig2D = st.rigs[winner]
	var f: Dictionary = view._figs[winner]
	_jump(r,f.body)
	var state := w.rng.state
	_cut_party(st, view, winner, division)
	# Sem os cortes de câmera continua valendo o gesto calculado.
	AppSettings.cinema = false
	for id: int in [M.FLIP,M.MESH,M.CROWD,M.THANKS]:
		view._snap = true
		st._ann = 14.
		st._ann_c = 4.
		_check(st.request_victory(id) and st._signature == id and is_zero_approx(st._ann_c),"Pedido de comemoração")
		var gap := 100.
		var reach := 0.
		var grip := INF
		var foot := INF
		var lowest := 100.
		var radius := INF
		var wall := Cast.wall(st,view._bowl.apothem)
		var normal := wall.normalized()
		var start := st._ann
		for i in ceili((st._victory_end-start)*30.):
			st._ann = start + i/30.
			st._time += 1./30.
			st._animate(1./30.)
			st._animate_ref(1./30.)
			view._process(1./30.)
			if not Cast.active(st):
				continue
			var p := Steady.points(f)
			var q := st._signature_t()-st._climb_start
			_check(view._scene == "assinatura" and p.size() == P.COUNT,"Câmera do vencedor")
			for point: Vector3 in p:
				var screen := view._cam.unproject_position(point)/Vector2(view._vp.size)
				gap = minf(gap,minf(.5-absf(screen.x-.5),.5-absf(screen.y-.5)))
				lowest = minf(lowest,point.y)
			for j in 2:
				reach = maxf(reach,p[P.EL+j].distance_to(p[P.WR+j])/(r.forearm*r.height_k*r.reach_k))
				reach = maxf(reach,p[P.HP+j].distance_to(p[P.KN+j])/(r.thigh_length*r.height_k))
				if id == M.MESH and st._signature_t() > .16 and st._signature_t() < .53:
					var buckle := p[P.HIP].lerp(p[P.NECK],.20)
					var contact := Geometry3D.get_closest_point_to_segment(buckle,p[P.EL+j],p[P.WR+j])
					radius = minf(radius,contact.distance_to(buckle)/r.height_k)
				if id == M.MESH and q>1.1 and q<2.:
					foot = minf(foot,(wall-p[P.TO+j]).dot(normal))
			if id == M.MESH and q>1.1 and q<2.:
				grip = minf(grip,p[P.WR+1].y-view.FENCE_H)
				_check(absf((wall-p[P.WR+1]).dot(normal))<.62,"Mão longe da barra")
		print("%s gesto %d · margem %.3f · osso %.3f · piso %.3f" % [division,id,gap,reach,lowest])
		_check(gap > .015,"Atleta cortado")
		_check(reach < 1.17,"Membro esticado")
		_check(lowest > -.015,"Abaixo da lona")
		if id == M.MESH:
			print("Grade · mão %.3f · pé %.3f · distância ao centro da cintura %.3f" % [grip,foot,radius])
			_check(radius > .63,"Antebraço dentro da cintura na virada")
			_check(grip > .19 and grip < .8 and absf(foot)<.28,"Contato com a grade")
	AppSettings.cinema = true
	_check(w.rng.state == state,"Sorteio da luta afetado pelo gesto")
	st.ring = true
	_check(not st.request_victory(M.MESH),"Grade no ringue")
	st.ring = false
	AppSettings.reduce_motion = true
	_check(not st.request_victory(M.FLIP),"Mortal com movimento reduzido")
	AppSettings.reduce_motion = false
	st._winner = -1
	_check(not st.request_victory(M.FLIP),"Mortal no empate")
	view.queue_free()
	await process_frame


## A mesma comemoração pedida na transmissão com cortes: gente gravada, com a equipe, em todos os pedidos da ficha.
func _cut_party(st: FightStage2D, view: FightView3D, winner: int, division: String) -> void:
	AppSettings.cinema = true
	_check(st.tv_scenes(), "Transmissão com cortes desligada")
	var f: Dictionary = view._figs[winner]
	var r: Rig2D = f.rig
	var u := r.height_k
	for id in range(1, RosterLook.VICTORIES.size()):
		view._snap = true
		st._ann = 14.0
		st._ann_c = 4.0
		_check(st.request_victory(id) and st._signature == 0 and st._party > 0.0 and is_zero_approx(st._ann_c), "Pedido na transmissão %d" % id)
		var end := st._victory_end
		var gap := INF
		var reach := 0.0
		var lowest := INF
		var shots := {}
		var wrong := 0
		for i in ceili((end - st._ann) * 20.0):
			st._ann += 0.05
			st._time += 0.05
			st._animate(0.05)
			st._animate_ref(0.05)
			view._process(0.05)
			if not st.party_on():
				continue
			wrong += int(view._tv.on != "festa_final")
			var shot: String = view._tv.finish.shot()
			shots[shot] = int(shots.get(shot, 0)) + 1
			var p := Steady.points(f)
			if p.size() != P.COUNT:
				wrong += 1
				continue
			for point: Vector3 in p:
				lowest = minf(lowest, point.y)
			for j in 2:
				reach = maxf(reach, p[P.EL + j].distance_to(p[P.WR + j]) / (r.forearm * u * r.reach_k))
				reach = maxf(reach, p[P.HP + j].distance_to(p[P.KN + j]) / (r.thigh_length * u))
			if shots[shot] > 3:
				var eye := view._cam.unproject_position(p[P.HEAD]) / Vector2(view._vp.size)
				gap = minf(gap, minf(0.5 - absf(eye.x - 0.5), 0.5 - absf(eye.y - 0.5)))
		print("%s pedido %d · %s · %s · rosto %.3f · osso %.3f · piso %.3f" % [division, id, view._tv.finish._name, " ".join(shots.keys()), gap, reach, lowest])
		_check(wrong == 0 and not shots.is_empty(), "Cena da comemoração %d" % id)
		_check(id == 1 or view._tv.finish._name == Finish.POR_PEDIDO[id], "Comemoração trocada %d" % id)
		_check(id != 1 or int(shots.get("grade", 0)) > 60, "Grade curta: %s" % [shots])
		_check(gap > 0.02, "Rosto fora do quadro %d" % id)
		_check(reach < 1.17, "Membro esticado %d" % id)
		_check(lowest > -0.03, "Abaixo da lona %d" % id)
