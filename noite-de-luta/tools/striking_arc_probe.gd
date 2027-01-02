extends SceneTree
## godot --headless --script res://tools/striking_arc_probe.gd
## Para capturas, godot --resolution 832x314 --script res://tools/striking_arc_probe.gd -- --gallery=/tmp/gesto.png
## Cada linha vai da preparação ao recolhimento e usa dois atletas gerados.
const Flat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const CASES := [["jab","head",""],["direto","head",""],["gancho","head",""],["uppercut","head",""],
	["overhand","head",""],["gancho","head","roll"],["chute_corpo","body",""],
	["chute_frontal","body",""],["chute_alto","head","lean"],["chute_baixo","leg","check"]]
const DT := 1.0/60.0
var stage: FightStage2D
var arena: FightView3D
## A vista plana sozinha, como ela é jogada: com a 3D ligada, os pés do palco seguem os do corpo em volume.
var flat: FightStage2D
var gallery := ""
var grid: Image
var errors := 0
var saved := []
var saved_flat := []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gallery=") and DisplayServer.get_name()!="headless":
			gallery = arg.trim_prefix("--gallery=")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_run.call_deferred()


func _check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		errors += 1


## O braço ou a perna que bate na vista plana de `on`: dobradiça e ponta a partir da cabeça ou do quadril, e quanto está esticado.
func _read_flat(on: FightStage2D, cue: Dictionary, clock: float) -> Array:
	var actor: Rig2D = on.rigs[0]
	var foe: Rig2D = on.rigs[1]
	var j := Flat.pose(actor,foe,Vector3(0,0,1),0,cue,clock)
	var d := Flat.pose(foe,actor,Vector3(0,0,1),1,cue,clock)
	Flat.contact(on.rigs,[j,d],cue)
	var arm: bool = cue.code.ends_with("a")
	var a := (actor.lead() if cue.code.begins_with("L") else actor.rear())+("a" if arm else "l")
	var ref: Vector2 = j.head if arm else j.hip
	var screen := Vector2(actor.dir,-1.0)/float(j.U)
	var stretch := 1.0
	if arm:
		stretch = (j[a+"_sh"] as Vector2).distance_to(j[a+"_wr"])/((actor.upper_arm+actor.forearm)*actor.reach_k*float(j.U))
	return [(j[a+("_el" if arm else "_kn")]-ref)*screen, (j[a+("_wr" if arm else "_an")]-ref)*screen, stretch]


func _read(cue: Dictionary, clock: float) -> Array:
	var actor: Rig2D = stage.rigs[0]
	var u := float(Flat.pose(actor,stage.rigs[1],Vector3(0,0,1),0,cue,clock).U)
	var side := actor.lead() if cue.code.begins_with("L") else actor.rear()
	var s := 0 if (side=="n") == (actor.dir>0) else 1
	var body: Human3D = arena._figs[0].body
	var arm: bool = cue.code.ends_with("a")
	var head := body.skel.get_bone_pose_position(Body3D.B_HEAD)
	var hip := body.skel.get_bone_pose_position(Body3D.B_PELVIS)
	var start: Vector3 = body.skel.get_bone_pose_position(Body3D.side_bone(s,Body3D.P_UARM if arm else Body3D.P_THIGH))
	var hinge := body.skel.get_bone_pose_position(Body3D.side_bone(s,Body3D.P_FARM if arm else Body3D.P_SHIN))
	var end := body.skel.get_bone_pose_position(Human3D.B_HAND+s if arm else Body3D.side_bone(s,Body3D.P_FOOT))
	var front := body.skel.get_bone_pose(Body3D.B_CHEST).basis.x
	var pelvis := body.skel.get_bone_pose(Body3D.B_PELVIS).basis.x
	var wrist := body.skel.get_bone_pose_position(Human3D.B_HAND+s)
	var eye := head if arm else hip
	var line := Vector3(actor.dir,1.0,1.0 if side=="n" else -1.0)/u
	var el := (hinge-eye)*line
	var tip := (end-eye)*line
	# O lugar da dobradiça e da ponta na vista plana entra depois, medido na luta plana.
	var elbow := Vector2.ZERO
	var hand := Vector2.ZERO
	# Quanto do braço está esticado, em 3D e em 2D. Medir da cabeça ao punho reprovava quem tem braço mais curto.
	var stretch := Vector2.ONE
	if arm:
		stretch = Vector2(start.distance_to(end)/(start.distance_to(hinge)+hinge.distance_to(end)),1.0)
	return [el,tip,elbow,hand,(wrist-head)*line,Vector2(front.z,pelvis.z)*line.z,head,hip,start,end,stretch]


func _snap(row: int, column: int) -> void:
	if gallery=="":
		return
	stage.queue_redraw()
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var size:=Vector2i(518,196)
	if grid == null:
		grid=Image.create(size.x*3,size.y*CASES.size(),false,img.get_format())
	img.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
	grid.blit_rect(img,Rect2i(Vector2i.ZERO,size),size*Vector2i(column,row))


## As mesmas três poses (preparação, contato e volta) na luta plana.
func _flat_poses(event: Dictionary) -> Array:
	var poses := []
	flat.add_beat(event.duplicate())
	for tick in 100:
		flat._process(DT)
		var cue := flat.motion_cue()
		if cue.get("type")=="golpe" and poses.size()<3 and cue.p >= [float(cue.at)*0.61,cue.at,float(cue.at)+0.185][poses.size()]:
			var parts := _read_flat(flat,cue,flat._time)
			poses.append(parts)
			saved_flat.append([flat._frame(DT),parts,flat._time])
		if flat.idle():
			break
	return poses


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w,"M77",70,0,false,"BRA")
	var b := FighterGenerator.make(w,"M77",70,0,false,"USA")
	a.base = "boxe"
	b.base = "muay_thai"
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	# A prova mede o arco de base de cada golpe, na guarda da escola. A guarda própria do atleta (4.38)
	# inclina o tronco e muda a distância do contato de propósito, como as de `Capture.OWN`.
	for rig: Rig2D in stage.rigs:
		rig.capture_style = {}
	arena = FightView3D.new()
	arena.setup(stage)
	root.add_child(arena)
	arena.release()
	arena.size = Vector2(root.size.x/2,root.size.y) if gallery!="" else Vector2(540,360)
	arena.position.x = arena.size.x
	root.add_child(stage)
	stage.size = arena.size
	stage.position = Vector2.ZERO
	stage.set_process(false)
	arena.set_process(false)
	arena._hud.visible = false
	if gallery!="":
		arena._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await process_frame
	flat = FightStage2D.new()
	flat.setup(w,a,b)
	for rig: Rig2D in flat.rigs:
		rig.capture_style = {}
	root.add_child(flat)
	flat.size = arena.size
	flat.visible = false
	flat.set_process(false)
	for n in 60:
		stage._process(DT)
	# A luta plana sozinha é a mesma de antes dos socos gravados, quadro a quadro. Nela a distância do golpe depende do começo da
	# cena: com 60 ou 66 quadros de espera a versão 4.62 também chega com o braço do jab a 0,93 e 0,94. Com 72 ela passa.
	for n in 72:
		flat._process(DT)
	var rng := w.rng.state
	for i in CASES.size():
		var key: String = CASES[i][0]
		var event := {"r":1,"t":10.0+i,"type":"golpe","side":0,"k":key,"pos":"solto",
			"dist":1,"cage":false,"g":"","top":-1,"z":CASES[i][1],"hit":CASES[i][2]=="","def":CASES[i][2],
			"quality":0.74,"dmg":0.28,"impulse":0.54,"cadence":100}
		stage.add_beat(event)
		var poses := []
		for tick in 100:
			stage._process(DT)
			arena._process(DT)
			var cue:=stage.motion_cue()
			if cue.get("type")=="golpe":
				var parts := _read(cue,stage._time)
				if "--detail" in OS.get_cmdline_user_args():
					print(key, " ",snappedf(float(cue.p)-float(cue.at),0.001)," ",parts[0].snappedf(0.01)," ",parts[1].snappedf(0.01)," ",parts[2].snappedf(0.01)," ",parts[3].snappedf(0.01)," ",parts[4].snappedf(0.01)," ",parts[5].snappedf(0.01))
				if poses.size()<3 and cue.p >= [float(cue.at)*0.61,cue.at,float(cue.at)+0.185][poses.size()]:
					await _snap(i,poses.size())
					poses.append(parts)
					saved.append([stage._frame(DT),parts.duplicate(),stage._time])
			if stage.idle():
				break
		var plain := _flat_poses(event)
		if poses.size()==3 and plain.size()==3:
			for n in 3:
				poses[n][2] = plain[n][0]
				poses[n][3] = plain[n][1]
				poses[n][10] = Vector2(poses[n][10].x,plain[n][2])
			_measure(i,poses)
		for n in 19:
			stage._process(DT)
			arena._process(DT)
			flat._process(DT)
	if grid:
		_check(grid.save_png(gallery)==OK,"Tira")
	_check(w.rng.state==rng,"Interferiu no sorteio")
	_check(saved.size()==3*CASES.size(),"Trajetória incompleta")
	_test_check()
	stage.replay = {"test":true}
	stage._ended = true
	var drift := 0.0
	for frame: Array in saved:
		stage._apply_frame(frame[0])
		arena._stage_cast()
		var actual := _read(stage.motion_cue(),frame[2])
		for j in actual.size():
			drift = maxf(drift,actual[j].distance_to(frame[1][j]))
			if "--detail" in OS.get_cmdline_user_args() and actual[j].distance_to(frame[1][j]) > 0.0005:
				print("GAP ",stage.motion_cue().k, " ",j," ", actual[j].distance_to(frame[1][j]))
	# A vista plana também: a reprise dela sai da própria fita.
	_check(saved_flat.size()==3*CASES.size(),"Trajetória plana incompleta")
	flat.replay = {"test":true}
	flat._ended = true
	for frame: Array in saved_flat:
		flat._apply_frame(frame[0])
		var actual := _read_flat(flat,flat.motion_cue(),frame[2])
		for j in 2:
			drift = maxf(drift,(actual[j] as Vector2).distance_to(frame[1][j]))
		drift = maxf(drift,absf(float(actual[2])-float(frame[1][2])))
	_check(drift<0.0005,"Reprise perdeu a trajetória")
	if "--detail" in OS.get_cmdline_user_args():
		for frame: Array in saved_flat:
			print("PLANO ",frame[1])
	print("Poses ",saved.size(),"  desvio da reprise ",drift,"  falhas ",errors)
	stage.free()
	flat.free()
	arena.free()
	quit(1 if errors>0 else 0)


func _measure(i: int, poses: Array) -> void:
	# Em cada amostra, dobradiça e extremidade em 3D e 2D, mão, giro e base.
	var pre: Array = poses[0]
	var hit: Array = poses[1]
	var back: Array = poses[2]
	if "--detail" in OS.get_cmdline_user_args():
		print("TRES ",CASES[i]," 3D ",pre[1]," ",hit[1]," ",back[1]," braço ",pre[10]," ",hit[10]," ",back[10]," 2D ",pre[3]," ",hit[3]," ",back[3])
	match i:
		0,1:
			# A volta se mede no braço. Da cabeça ao punho entrava o giro do tronco: quem vira o ombro no jab tem a mão longe
			# do queixo com o braço já dobrado. Na 4.62 o braço voltava a 0,53 no jab e a 0,60 no direto.
			_check(hit[10].x>0.94 and back[10].x<0.60,"Recolhimento do reto em 3D")
			_check(hit[10].y>0.98 and back[3].x<1.18,"Recolhimento do reto em 2D")
		2:
			_check(pre[1].z>1.0 and absf(hit[0].y-hit[1].y)<0.71,"Cotovelo do gancho 3D")
			_check(absf(hit[2].y-hit[3].y)<0.58,"Cotovelo do gancho 2D")
		3:
			# A mão sobe na cena e sobe em relação à cabeça. Só a segunda medida, com 0,42, dependia do passo
			# em que o golpe pegava o atleta: o corpo sobe junto com o uppercut de 0 a 0,33, e em sete começos
			# de cena a medida ia de 0,27 a 0,50 (0,22 a 0,41 com o passo da 4.43). Na cena a mão sobe de 0,36
			# a 0,60 com os dois passos.
			_check(pre[1].y< -0.95 and hit[9].y>pre[9].y+0.34 and hit[1].y>pre[1].y+0.20,"Subida do uppercut 3D")
			_check(pre[3].y< -0.70 and hit[3].y>pre[3].y+0.42,"Subida do uppercut 2D")
		4:
			_check(pre[1].y>0.12 and pre[3].y>0.55,"Arco descendente do overhand")
		5:
			_check(back[1].z< -0.42,"Gancho no vazio deve cruzar a linha")
		6,7,8,9:
			_check(back[0].y>back[1].y+0.91 and back[2].y>back[3].y+1.04,"Recolhimento do chute")
			_check(hit[4].y> -0.51 if i==7 else hit[4].x<0.08,"Contrapeso do chute")
	if "--detail" not in OS.get_cmdline_user_args():
		return
	print("ARC ",CASES[i][0])
	for p: Array in poses:
		print("    ",p[0].snappedf(0.01)," ",p[1].snappedf(0.01)," ",p[2].snappedf(0.01)," ",p[3].snappedf(0.01)," ",p[4].snappedf(0.01)," ",p[5].snappedf(0.01))


func _test_check() -> void:
	var state := {"side":0,"range":0.0,"dist":0,"pos":"solto","guard":"checar","space":0.0,
		"lane":0.0,"angle":0.0,"move":"circular","mover":0,"cage":false,"stance":0,
		"stances":[0,1],"check_left":0.34}
	for n in 35:
		state.check_left=maxf(0.0,0.34-n*DT)
		if n>=21:
			state.guard=""
		stage.set_direct_state(state)
		stage._process(DT)
		arena._process(DT)
		if n not in [10,34]:
			continue
		var cue := stage.motion_cue()
		var r: Rig2D = stage.rigs[0]
		var lead := r.lead()+"l"
		var j := Flat.pose(r,stage.rigs[1],Vector3(0,0,1),0,cue,stage._time)
		var sk: Skeleton3D = arena._figs[0].body.skel
		var s := 0 if (lead=="nl")==(r.dir>0) else 1
		var heel := sk.get_bone_pose_position(Body3D.side_bone(s,Body3D.P_FOOT))
		var lift := Vector2(-j[lead+"_an"].y,heel.y)/float(j.U)
		print("Checagem ",n," ",lift)
		if n==10:
			_check(lift.x>0.72 and lift.y>0.72,"Erguer a canela em guarda sem ataque")
		else:
			_check(lift.x<0.55 and lift.y<0.55,"Retorno à base")
	stage.set_direct_state({})
