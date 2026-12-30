extends SceneTree
## godot --headless --script res://tools/recovery_motion_probe.gd
## Medição da volta da guarda, torque de reação e apoio na perna oposta.
## As comparações por tempo não dependem da frequência de renderização.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Inertia := preload("res://scripts/ui/fight2d/hit_inertia.gd")
const Yield := preload("res://scripts/ui/fight2d/hit_reaction.gd")
var failures := 0
var checks := 0


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 12:
			push_error(detail)


func _read(r: Rig2D, event: Dictionary, age: float, who := 1) -> Motion:
	var cue := event.duplicate()
	cue.p = cue.at+age/cue.seconds
	var action := Motion.new()
	action.sample(r,r.joints(0,0,1),who,cue)
	return action


func _reaction(rigs: Array, cue: Dictionary, hz: int) -> PackedVector3Array:
	var body := Yield.new()
	var rig: Rig2D = rigs[1]
	var joints := {}
	body.regain(cue.zone,rig.lead(),1.0,0.48,rig.winded,Vector2(0.74,-0.31))
	var recoil := Inertia.new()
	recoil.strike(rigs,cue)
	var out := PackedVector3Array()
	for n in hz/2:
		body.tick(1.0/hz,false,false)
		recoil.step(rigs,{},1.0/hz,false)
		if (n+1)%(hz/10)==0:
			joints.clear()
			body.apply(joints)
			out.append(Vector3(joints.get("head",0),joints.get("tw",0),joints.get("x",0)))
			out.append(recoil.head[1])
			out.append(recoil.trunk[1])
			out.append(Vector3(recoil.drift[1],0,0))
	return out


func _test(south: bool, face: float) -> void:
	var actor := Rig2D.new()
	var r := Rig2D.new()
	actor.southpaw = not south
	actor.dir = -face
	actor.pose = actor.stance()
	r.southpaw = south
	r.dir = face
	r.pose = r.stance()
	var cue := {"type":"golpe","side":0,"pos":"solto","k":"direto","code":"Ra","hit":true,
		"at":0.4,"seconds":0.7,"quality":0.82,"defense":"","zone":"head","impulse":0.72,
		"imbalance":0.58,"arrival":Vector3(0.04,0.03,0.79)}
	var saved := cue.duplicate(true)
	var initial := _read(r,cue,0.0)
	var fresh := _read(r,cue,0.115)
	r.winded = 0.94
	var tired := _read(r,cue,0.115)
	r.winded = 0.0
	_check(initial.catch_front.w==0.0 and initial.catch_rear.w==0.0,"Reflexo antecipou contato")
	_check(fresh.catch_front.w>tired.catch_front.w+0.13,"Fadiga não atrasou a mão")
	_check(fresh.hand_task(r,r.lead())>0.28,"Captura encobriu a guarda")
	_check(saved==cue,"A pose mudou o lance")
	var max_delta := 0.0
	for zone: String in ["head","body","leg"]:
		var beat := cue.merged({"zone":zone},true)
		var ref := _reaction([actor,r],beat,120)
		for hz in [30,60,90]:
			var pose := _reaction([actor,r],beat,hz)
			for n in ref.size():
				max_delta = maxf(max_delta,ref[n].distance_to(pose[n]))
		_check(max_delta<0.001,"A resposta mudou com FPS em "+zone)
		var miss := _read(r,beat.merged({"hit":false,"defense":"slip"},true),0.126)
		_check(miss.catch_front.w+miss.catch_rear.w+miss.yield_leg==0.0,"Golpe perdido gerou recuo")
		var frame := _read(r,beat,0.126)
		if zone=="leg":
			_check(frame.yield_leg>0.55 and frame.transfer_side*(1.0 if r.rear()=="n" else -1.0)>0.0,"Perdeu o contrapeso na perna oposta")
		elif zone=="body":
			_check(frame.catch_front.y>fresh.catch_front.y+0.55,"Guarda baixa sem costela")
	var kick := cue.merged({"k":"chute_alto","code":"Rl"},true)
	var extension := _read(actor,kick,0.0,0)
	var exit := _read(actor,kick,0.13,0)
	var stopped := _read(actor,kick.merged({"hit":false,"defense":"check"},true),0.13,0)
	_check(extension.counterweight>0.57 and stopped.counterweight<exit.counterweight,"O bloqueio não freou o arco")
	print("Base ",r.lead()," · orientação ",face," · proteção 115 ms (inteiro, cansado) ",Vector2(fresh.catch_front.w,tired.catch_front.w),
		" · máximo Δ entre frequências ",max_delta)


func _initialize() -> void:
	for south in [true,false]:
		for face in [-1.0,1.0]:
			_test(south,face)
	var hold := FightStage2D._floor_response(0.65,0.42,false,0.92,0.88)
	var free := FightStage2D._floor_response(0.65,0.42,false,0.01,0.88)
	var hit := FightStage2D._floor_response(0.65,0.42,true,0.01,0.88)
	_check(hold.y<free.y and free.y>hit.y and hit.z>free.z,"Ponte e cobertura não refletem o chão")
	_check(FightStage2D._floor_response(0.42,0.42,true,0.0,1.0)==Vector3.ZERO,"Contato antecipado no solo")
	_check(FightStage2D._floor_response(1.0,0.42,true,0.0,1.0)==Vector3.ZERO,"Postura não liberou o solo")
	print("Resposta no solo · preso ",hold," · com espaço ",free," · atingido ",hit)
	print("Reação e apoio · ",checks," verificações · ",failures," falhas")
	quit(int(failures>0))
