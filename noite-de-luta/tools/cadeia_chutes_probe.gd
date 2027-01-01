extends SceneTree
## Verifica os deslocamentos relativos à guarda durante todo o ciclo.
## A prova de contato mede o resultado depois de aplicar o esqueleto.
const Dynamics := preload("res://scripts/ui/fight2d/kick_dynamics.gd")
var failures := 0
var cycles := 0
var peak := 0.


func _check(ok: bool, info: String) -> void:
	if not ok:
		failures += 1
		if failures < 10:
			push_error(info)


func _sample(r: Rig2D, k: String, zone: String, p: float, result: String, fatigue: float) -> Dynamics:
	var contact: Array = FightStage2D.CONTACT[k]
	var cue := {"k":k,"at":contact[1],"p":p,"zone":zone,"hit":result == "acerto"}
	var d := Dynamics.new()
	d.strike(r,cue,contact[0] == "Ll",result == "defesa",fatigue)
	return d


func _cycle(r: Rig2D, k: String, zone: String, result: String, fatigue: float) -> void:
	var previous := PackedFloat32Array()
	var max_jump := 0.
	var end := 0.
	var finite := true
	for i in 121:
		var d := _sample(r,k,zone,i/120.,result,fatigue)
		var values := PackedFloat32Array([d.pelvis.x,d.pelvis.y,d.chest.x,d.chest.y,d.chin.x,d.chin.y,
			d.hips,d.shoulders,d.lateral,d.lean,d.sweep,d.protect,d.draw,d.arc,d.post,d.brake])
		for j in values.size():
			finite = finite and is_finite(values[j])
			if i in [0,120]:
				end = maxf(end,absf(values[j]))
			if i > 0:
				max_jump = maxf(max_jump,absf(values[j]-previous[j]))
		previous = values
	peak = maxf(peak,max_jump)
	cycles += 1
	_check(finite and end < .0001 and max_jump < .25,"%s %s retorno %.5f, salto %.4f" % [k,result,end,max_jump])


func _initialize() -> void:
	var r := Rig2D.new()
	var kicks := 0
	for k in FightStage2D.KICKS:
		if not k.begins_with("chute_") or k == "chute_frontal_salto":
			continue
		kicks += 1
		var at := float(FightStage2D.CONTACT[k][1])
		var zone: String = FightEngine.STRIKES[k].zone
		for guard in ["mma_thai","mma_karate","mma_dutch"]:
			r.guard = guard
			for fatigue in [0.,1.]:
				for result in ["acerto","defesa","erro"]:
					_cycle(r,k,zone,result,fatigue)
				var contact := _sample(r,k,zone,at,"acerto",fatigue)
				var p := lerpf(at,1.,.135)
				var block := _sample(r,k,zone,p,"defesa",fatigue)
				var miss := _sample(r,k,zone,p,"erro",fatigue)
				_check(contact.protect > .99 and contact.draw < .001,k+" mão e extensão")
				_check(block.brake > .6 and is_zero_approx(miss.brake) and block.draw > miss.draw,k+" frenagem")
	r.guard = "mma_thai"
	var t := float(FightStage2D.CONTACT.chute_corpo[1])
	var thai := _sample(r,"chute_corpo","body",t*.65,"acerto",0.)
	r.guard = "mma_karate"
	var karate := _sample(r,"chute_corpo","body",t*.65,"acerto",0.)
	_check(thai.arc > karate.arc and thai.hips > 0. and thai.shoulders < 0.,"contrapeso no circular")
	print("Cadeia dos chutes · %d golpes, %d ciclos · maior passo %.4f · %d falhas" % [kicks,cycles,peak,failures])
	quit(1 if failures > 0 or kicks == 0 else 0)
