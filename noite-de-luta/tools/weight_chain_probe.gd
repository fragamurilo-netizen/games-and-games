extends SceneTree
## godot --headless -s res://tools/weight_chain_probe.gd
## Curvas de movimento avaliadas em unidades de altura da cabeça do rig.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
var errors := 0


func _check(condition: bool, text: String) -> void:
	if not condition:
		errors += 1
		push_error(text)


func _kick(phase: float, family := "thai", fatigue := 0.0, kind := "chute_alto") -> Vector4:
	var rig := Rig2D.new()
	rig.guard = family
	rig.pose = rig.stance()
	rig.winded = fatigue
	var j := rig.joints(0,0,1)
	var hip: Vector2 = j.hip
	var cue := {"type":"golpe","k":kind,"side":0,"code":"Rl","pos":"solto","at":0.44,"p":0.44*phase,
		"hit":true,"defense":"","quality":0.87,"zone":"head","seconds":0.71}
	var motion := Motion.new()
	motion.sample(rig,j,0,cue)
	return Vector4((hip.y-j.hip.y)/float(j.U),motion.hip_turn,motion.round_arc,motion.contact)


func _anticipation() -> void:
	var stage := FightStage2D.new()
	var world := GameWorld.new()
	world.rng.seed = 12
	var a := FighterGenerator.make(world,"M77",69.0,29,false,"BRA")
	var b := FighterGenerator.make(world,"M77",69.0,31,false,"USA")
	stage.setup(world,a,b)
	stage.intro = false
	var rng := world.rng.state
	stage._act = {"side":0,"type":"golpe","p":0.22,"dur":0.6,"b":{"k":"chute_alto","hit":true,
		"z":"head","anticipate":"legs","commitment":1.0}}
	var cue := stage.motion_cue()
	var watch: Vector4 = cue.get("watch",Vector4.ZERO)
	_check(watch.is_equal_approx(Vector4(0,0,1,1)), "A previsão errada de perna seguiu a cabeça")
	_check(cue.get("zone","")=="head" and cue.get("hit",false), "A leitura mudou o resultado")
	_check(Motion.read_start(watch,0.22,0.44,0.6).z>0.7, "Sem defesa antecipada")
	_check(Motion.read_start(watch,0.44,0.44,0.6).is_zero_approx(),"A antecipação alterou o contato")
	stage._act.b.commitment = 0.0
	var neutral: Vector4 = stage.motion_cue().get("watch",Vector4.ZERO)
	stage._act.b.erase("anticipate")
	stage._act.b.erase("commitment")
	_check(neutral==stage.motion_cue().get("watch",null), "O lance antigo mudou")
	_check(rng==world.rng.state, "A animação consumiu o sorteio do mundo")
	print("Linha prevista ",watch," · alvo ",cue.get("zone","?")," · confirmado ",cue.get("hit",false))
	stage.free()


func _run() -> void:
	var prep := _kick(0.23)
	var turn := _kick(0.66)
	var rise := _kick(0.79)
	var touch := _kick(1.0)
	var tired := _kick(0.66,"thai",1.0)
	var other := _kick(0.66,"mma")
	var teep := _kick(0.66,"thai",0.0,"chute_frontal")
	print("Quadril em altura relativa · carga %.4f · extensão %.4f · rotação %.4f rad" % [prep.x,rise.x,turn.y])
	print("Abertura do circular · thai %.4f · cansado %.4f · MMA %.4f · frontal %.4f" % [turn.z,tired.z,other.z,teep.z])
	_check(prep.x<0.0 and rise.x>0.0 and turn.y>prep.y,"Ordem de carga e rotação")
	_check(turn.z>other.z and turn.z>tired.z and is_zero_approx(teep.z),"Arco sem distinção de estilo ou cansaço")
	_check(is_zero_approx(touch.z) and is_equal_approx(touch.w,1.0),"Arco alterou a fase de contato")
	_anticipation()
	_check(FightStage2D.sub_response({},0.5).is_zero_approx(),"Lance legado ganhou resposta")
	var cases := {"ponte":0,"escapar":1,"apertar":2}
	for response: String in cases:
		var beat := {"response":response,"tension":0.67,"leverage":-0.34}
		var peak := Vector3.ZERO
		var last := Vector3.ZERO
		for sample in 61:
			var now := FightStage2D.sub_response(beat,sample/60.0)
			_check(now.is_finite() and last.distance_to(now)<0.13,"Salto de peso em "+response)
			if sample in [0,60]:
				_check(now.is_zero_approx(),"Descontinuidade na emenda de "+response)
			peak = peak.max(now)
			last = now
		print(response," · amplitudes ",peak)
		_check(peak.max_axis_index()==cases[response] and peak.length()>0.45,"Resposta incorreta em "+response)
	print("Biomecânica · falhas ",errors)
	quit(int(errors!=0))


func _initialize() -> void:
	_run.call_deferred()
