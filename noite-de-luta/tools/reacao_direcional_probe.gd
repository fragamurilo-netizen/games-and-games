extends SceneTree
## godot --headless --path . --script res://tools/reacao_direcional_probe.gd
## Mesmo golpe na outra base, em contracampo e em cadências diferentes.
## O lado da mão deve coincidir com o da têmpora, da inércia e da proteção.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Mat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const Inertia := preload("res://scripts/ui/fight2d/hit_inertia.gd")
var checks := 0
var failures := 0
var reversed := 0
var wrong_guard := 0
var contacts := 0
var stage: FightStage2D


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 8:
			printerr(msg)


func _read(cue: Dictionary, age: float) -> Motion:
	var d := 1-int(cue.side)
	var r: Rig2D = stage.rigs[d]
	var event := cue.duplicate()
	event.p = event.at + age/event.seconds
	var j := r.joints(0,0,1)
	var pose := Motion.new()
	pose.sample(r,j,d,event)
	pose.ready(r,stage.rigs[1-d],d,event,j)
	return pose


func _contact(actor: int, k: String) -> Dictionary:
	var b := {"k":k,"hit":true,"quality":0.90,"impulse":0.82,"imbalance":0.34,"z":"head"}
	stage._act = {"side":actor,"type":"golpe","b":b,"dur":0.59,"p":0.0}
	var event := stage.motion_cue()
	var striker: Rig2D = stage.rigs[actor]
	var defender: Rig2D = stage.rigs[1-actor]
	var hand := striker.lead() if event.code.begins_with("L") else striker.rear()
	var sign_z := 1.0 if hand == "n" else -1.0
	var inertia := Inertia.new()
	inertia.strike(stage.rigs,event)
	inertia.step(stage.rigs,{},0.035,false)
	_check(event.code != "","Técnica ausente na tabela de contato")
	var hit := _read(event,0.035)
	var ready := _read(event,0.122)
	var side := ready.catch_front.w - ready.catch_rear.w
	contacts += 1
	if hit.turn_head*inertia.head[1-actor].x <= 0.0:
		reversed += 1
	if (side > 0.0) != (hand == defender.lead()) or is_zero_approx(side):
		wrong_guard += 1
	_check(hit.slip*sign_z < 0.0, "A cabeça entrou no arco de quem bateu")
	# Trocar a câmera troca a profundidade, sem mudar o giro anatômico.
	defender.dir *= -1.0
	striker.dir *= -1.0
	var replay := _read(event,0.035)
	defender.dir *= -1.0
	striker.dir *= -1.0
	_check(is_equal_approx(hit.turn_head,replay.turn_head) and is_equal_approx(hit.slip,-replay.slip),"Inversão na reprise")
	return event


## Integrar nas amostras que cada tela realmente mostraria. Um espasmo
## mais curto que um quadro muda a área, mesmo alinhando a pose final.
func _area(cue: Dictionary, hz: int) -> Vector4:
	var area := Vector4.ZERO
	var t := 0.0
	for n in int(0.3*hz):
		t += 1.0/hz
		var hit := _read(cue,t)
		area += Vector4(hit.face.w,hit.turn_head,hit.release_air,hit.guard_shift.x)/hz
	return area


func _time(cue: Dictionary) -> void:
	var peak := _read(cue,0.045)
	var glance := _read(cue.merged({"impact_kind":"glance"},true),0.045)
	var weak := _read(cue.merged({"impulse":0.04},true),0.045)
	var body := cue.merged({"k":"direto_corpo","zone":"body"},true)
	var low := cue.merged({"k":"chute_baixo","code":"Rl","zone":"leg"},true)
	var shield := cue.merged({"hit":false,"defense":"block"},true)
	var slip := cue.merged({"hit":false,"defense":"slip"},true)
	_check(peak.face.w > glance.face.w and glance.face.w > weak.face.w,"Pálpebra igual em choque, raspão e toque")
	_check(absf(weak.turn_head)<0.30*absf(peak.turn_head),"Toque leve girou o pescoço como um direto")
	_check(_read(low,0.040).face.w < _read(body,0.040).face.w and _read(body,0.040).face.w < peak.face.w,"Reflexo ocular sem atraso por zona")
	_check(_read(body,0.11).release_air > _read(cue,0.11).release_air,"Faltou a expiração no abdome")
	_check(_read(shield,0.035).guard_shift.x < 0.0 and _read(slip,0.035).guard_shift.is_zero_approx(),"Apoio do bloqueio e esquiva")
	for e: Dictionary in [cue,low,body,shield,slip]:
		var saved := e.duplicate(true)
		for age: float in [-0.03,0.0]:
			var early := _read(e,age)
			_check(is_zero_approx(early.face.w) and is_zero_approx(early.reaction) and is_zero_approx(early.turn_head),"Resposta antes do toque")
		var final := _read(e,float(e.seconds)*(1.0-float(e.at)))
		_check(final.face.w < 0.001 and absf(final.turn_head) < 0.001,"Restou reação no fim do golpe")
		var d := 1 - int(e.side)
		for t: float in [0.035,0.075,0.124,0.205]:
			var event := e.duplicate()
			event.p = event.at + t/event.seconds
			var j := Mat.pose(stage.rigs[d],stage.rigs[1-d],Vector3(0,0,1),d,event,t)
			_check(Vector4(j.expression_2d).is_equal_approx(_read(e,t).face),"Divergência da expressão em 2D e 3D")
		var ref := _area(e,120)
		var delta := 0.0
		for hz in [30,60,90]:
			delta = maxf(delta,_area(e,hz).distance_to(ref))
			_check(delta < 0.004,"Diferença nos primeiros 300 ms em %d Hz" % hz)
		print(e.zone," ",e.defense," · maior desvio da integral em relação a 120 Hz ",snappedf(delta,0.00001))
		_check(saved == e,"Amostra alterou a fita")
	var miss := _read(slip,0.045)
	var zero := _read(cue.merged({"impulse":0.0},true),0.035)
	_check(miss.face.w == 0.0 and miss.reaction == 0.0 and zero.turn_head == 0.0 and zero.face.w == 0.0,"Reação sem transferência")
	print("Reflexo em 45 ms, limpo / raspão / toque / esquiva ", Vector4(peak.face.w,glance.face.w,weak.face.w,miss.face.w))


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 92
	stage = FightStage2D.new()
	stage.setup(w,FighterGenerator.make(w,"M77",77,27,false,"BRA"),FighterGenerator.make(w,"M77",76,26,false,"USA"))
	stage.intro = false
	stage.spatial_view = true
	for i in 30:
		stage._process(1.0/60.0)
	var state := w.rng.state
	for a in [true,false]:
		for b in [true,false]:
			stage.rigs[0].southpaw = a
			stage.rigs[1].southpaw = b
			for who in 2:
				for k: String in ["jab","direto","gancho","gancho_tras","uppercut","overhand"]:
					_contact(who,k)
	_time(stage.motion_cue())
	_check(state == w.rng.state,"A reação consumiu o sorteio da carreira")
	_check(reversed == 0 and wrong_guard == 0,"A proteção ou o giro inverteu")
	print("Contatos ",contacts," · giro contrário à inércia ",reversed," · luva oposta primeiro ",wrong_guard)
	print("Reação direcional · ",checks," verificações · ",failures," falhas")
	stage.free()
	quit(int(failures>0))
