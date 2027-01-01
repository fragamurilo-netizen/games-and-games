extends "res://tools/drape_motion_probe.gd"
## godot --headless --script res://tools/strike_chain_probe.gd
## --resolution 1024x360 -- --out=/tmp/golpes para comparar os dois ângulos.
const SHOTS := ["jab","direto","gancho","uppercut","chute_corpo","chute_frontal"]
const EVASIONS := [["gancho","roll"], ["direto","slip"], ["jab","pull"], ["chute_alto","lean"], ["direto","back"], ["gancho","duck"]]
const Mat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
## Até 1 cm da lona a sola apoia e não pode deslizar. Acima disso o pé está no ar: é o passo que o atleta dá para voltar
## à base depois do golpe (`biomech_3d.gd`, `Foot`), que sobe de 3 a 7 cm.
const SOLE := 0.047
var guard_frames := 0
var guard_gap := Vector2.ZERO
var launch_peak := Vector2.ZERO
var return_peak := Vector2.ZERO
var arrivals := 0
var positions := 0
var steps := 0
var drift := 0.0
var slid := 0.0
var old: Array = []


func _palm(f: Dictionary, side: String) -> Vector3:
	var near: bool = (side == "n") == (f.rig.dir > 0.0)
	return f.body.skel.get_bone_pose_position(Human3D.B_HAND + (0 if near else 1))


func _measure(cue: Dictionary) -> void:
	var actor: Rig2D = stage.rigs[0]
	var f: Dictionary = arena._figs[0]
	var j := Mat.pose(actor,stage.rigs[1],Vector3(0,0,1),0,cue,stage._time)
	var aim := Mat.pose(stage.rigs[1],actor,Vector3(0,0,1),1,cue,stage._time)
	Mat.contact(stage.rigs,[j,aim],cue)
	var unit := float(j.U)
	var head: Vector3 = f.body.skel.get_bone_pose_position(Body3D.B_HEAD)
	var attack := actor.lead() if String(cue.code).begins_with("L") else actor.rear()
	var guard := "n" if attack=="f" else "f"
	var glove2: Vector2 = j[guard+"a_wr"]
	var glove3: Vector3 = _palm(f,guard)
	var shot2: Vector2 = j[attack+"a_wr"]
	var shot3: Vector3 = _palm(f,attack)
	var phase := float(cue.p)-float(cue.at)
	var kick := String(cue.code).ends_with("l")
	# O lado que gira é diferente no jab e no gancho da frente.
	var leg := (guard if kick else (actor.rear() if cue.k=="jab" else attack))+"l"
	# O pé de apoio é o que está na tela: a bola do pé do corpo 3D, enquanto ninguém o tira da lona.
	var side := 0 if (leg == "nl") == (actor.dir > 0.0) else 1
	var ball: Vector3 = f.body.skel.get_bone_pose_position(Human3D.B_BALL + side)
	var pin := Vector2(ball.x, ball.z)
	var support: bool = arena._capture.resting(0, 1 if leg.begins_with(actor.lead()) else 0) and float(actor.feet_up[leg])<0.003 and float(actor._free_w[leg])<0.006 and ball.y<SOLE*unit
	var room := Vector2((glove2-j.head).length(),glove3.distance_to(head))/unit
	if phase>=-0.212 and phase<=0.257:
		var exposure := Vector2(maxf(0.0,room.x-0.79),maxf(0.0,room.y-1.029))
		guard_gap += exposure
		guard_frames += 1
		if is_zero_approx(phase):
			arrivals += 1
			print("%-16s distância da guarda = %s" % [cue.k,room.snappedf(0.01)])
	if not old.is_empty():
		if support and old[3]:
			steps += 1
			drift = maxf(drift,pin.distance_to(old[2])/unit)
			slid += pin.distance_to(old[2])/unit
			if "--detail" in OS.get_cmdline_user_args() and pin.distance_to(old[2]) > 0.02:
				print("PIS ",cue.k," p=",snappedf(cue.p,0.001)," ",leg," ",(pin-Vector2(old[2])).snappedf(0.001)," firme=",snappedf(arena._capture._firm[0],0.01))
		if not kick:
			var move := Vector2(shot2.distance_to(old[0]),shot3.distance_to(old[1]))/unit
			if phase<=0.008:
				launch_peak = launch_peak.max(move)
			else:
				return_peak = return_peak.max(move)
			if "--detail" in OS.get_cmdline_user_args():
				print(cue.k," ",snappedf(cue.p,0.01)," Δ=",move.snappedf(0.01)," punho=",Vector2((shot2-j.head)/unit).snappedf(0.01)," 3D=",((shot3-head)/unit).snappedf(0.01))
	old = [shot2,shot3,pin,support]
	positions += 1


## Uma esquiva não pode deixar a mão da frente parada no lugar
## da cabeça. A janela inclui a passada de saída depois do golpe.
func _evades(dt: float) -> void:
	var actor: Rig2D = stage.rigs[1]
	var f: Dictionary = arena._figs[1]
	var room := Vector2.ZERO
	var count := 0
	var crossed := 0
	for i in EVASIONS.size():
		var action := {"r":1, "t":20.0+i, "type":"golpe", "side":0, "k":EVASIONS[i][0], "pos":"solto",
			"dist":1,"cage":false,"g":"","top":-1,"z":"head","hit":false,"def":EVASIONS[i][1],
			"quality":0.74,"dmg":0.0,"impulse":0.16,"cadence":100}
		stage.add_beat(action)
		var shot := 0
		for tick in 90:
			stage._process(dt)
			arena._process(dt)
			var cue := stage.motion_cue()
			if cue.get("type")=="golpe":
				var t := float(cue.p)-float(cue.at)
				if t>=-0.081 and t<0.159:
					var j := Mat.pose(actor,stage.rigs[0],Vector3(0,0,1),1,cue,stage._time)
					var h: Vector3 = f.body.skel.get_bone_pose_position(Body3D.B_HEAD)
					var wrist: Vector2 = j[actor.lead()+"a_wr"]
					var mitt: Vector3 = _palm(f, actor.lead())
					room += Vector2(wrist.distance_to(j.head),mitt.distance_to(h))/float(j.U)
					count += 1
				if is_zero_approx(t):
					crossed += 1
				if shot<4 and t>=[-0.184,0.0,0.109,0.254][shot]:
					await _capture(true)
					shot += 1
			if stage.idle():
				break
		for wait in 24:
			stage._process(dt)
			arena._process(dt)
	room /= maxi(1,count)
	_check(count>=30 and crossed==EVASIONS.size(),"Esquiva incompleta")
	_check(room.x<1.25 and room.y<1.31,"A guarda ficou na linha do golpe")
	print("Esquivas ",crossed," amostras ",count," guarda 2D/3D ",room.snappedf(0.001))


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w,"M77",70,0,false,"BRA")
	var b := FighterGenerator.make(w,"M77",70,0,false,"USA")
	a.base = "boxe"
	b.base = "muay_thai"
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	arena = FightView3D.new()
	arena.setup(stage)
	root.add_child(arena)
	arena.release()
	arena.size = Vector2(root.size.x/2,root.size.y) if output!="" else Vector2(560,376)
	arena.position.x = arena.size.x
	root.add_child(stage)
	stage.size = arena.size
	stage.position = Vector2.ZERO
	stage.set_process(false)
	arena.set_process(false)
	arena._hud.visible = false
	if output!="":
		arena._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await process_frame
	var rng := w.rng.state
	var dt := 1.0/60.0
	for time in 60:
		stage._process(dt)
	for i in SHOTS.size():
		var event := {"r":1,"t":10.0+i,"type":"golpe","side":0,"k":SHOTS[i],"pos":"solto",
			"dist":1,"cage":false,"g":"","top":-1,"z":"body" if i>=4 else "head","hit":true,
			"quality":0.74,"dmg":0.33,"impulse":0.54,"cadence":100}
		stage.add_beat(event)
		var mark := 0
		for tick in 90:
			stage._process(dt)
			arena._process(dt)
			var cue := stage.motion_cue()
			if cue.get("type")=="golpe":
				_measure(cue)
				if mark<4 and cue.p>=cue.at+[-0.202,-0.094,0.0,0.149][mark]:
					await _capture(true)
					mark += 1
			if stage.idle():
				break
		for wait in 24:
			stage._process(dt)
			arena._process(dt)
		old.clear()
	await _evades(dt)
	_check(w.rng.state==rng,"Alterou o mundo")
	_check(arrivals==SHOTS.size() and positions>=120,"Sequência incompleta")
	# O relógio de teste é fixo em 60 Hz. Aguardar o contato sem
	# permitir que a mão avance uma cabeça inteira entre quadros.
	_check(launch_peak.x<0.865 and launch_peak.y<0.95,"Salto na extensão da luva")
	_check(return_peak.x<0.76 and return_peak.y<0.85,"Salto ao soltar o contato")
	_check(steps>=32 and slid/maxi(1,steps)<0.011 and drift<0.09,"Deslizamento do apoio no giro")
	_check(guard_frames>=36 and guard_gap.x<0.016*guard_frames and guard_gap.y<0.013*guard_frames,"Mão livre longe da guarda")
	print("Pico na volta ",return_peak.snappedf(0.001))
	print("quadros=%d contatos=%d guarda=%s pico=%s apoios=%d deslizamento=%.4f médio=%.4f falhas=%d" % [positions,arrivals,(guard_gap/maxi(1,guard_frames)).snappedf(0.0001),launch_peak.snappedf(0.0001),steps,drift,slid/maxi(1,steps),errors])
	stage.free()
	arena.free()
	quit(1 if errors else 0)
