extends SceneTree
## godot --headless --script res://tools/punch_chain_probe.gd
## Mede os canais de rotação aplicados também sobre a captura,
## a mão de proteção no plano e a volta após o impacto.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const LENS := Vector3(0,0,1)
var errors := 0
var cases := 0
var gap := 0.0


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		if errors < 8:
			push_error(label)


func _measure(r: Rig2D, k: String, front: bool) -> void:
	var cue := {"type":"golpe","side":0,"pos":"solto","k":k,"code":"La" if front else "Ra",
		"zone":"head","at":0.4,"seconds":0.5,"p":0.0,"hit":true,"defense":"","quality":0.87,"impulse":0.74}
	var wrist := (r.rear() if front else r.lead())+"a_wr"
	var direction := -1.0 if front else 1.0
	var hip := Vector2.ZERO
	var shoulder := Vector2.ZERO
	var hit := -1
	var miss := -1
	for tick in 251:
		cue.p = tick/250.0
		var m := Motion.new()
		var pose := m.planar(r,LENS,0,cue)
		if tick < 100:
			if m.hip_turn*direction > hip.y:
				hip = Vector2(tick,m.hip_turn*direction)
			if m.shoulder_turn*direction > shoulder.y:
				shoulder = Vector2(tick,m.shoulder_turn*direction)
		if tick == 100:
			gap = maxf(gap,Vector2(pose[wrist]).distance_to(pose.head)/m.u)
			_check(is_equal_approx(m.contact,1.0),k+" perdeu a fase do contato")
			_check(Motion.new().planar(r,LENS,0,cue) == pose,k+" divergiu na reprise")
		if tick == 45:
			cue.linked = true
			var combo := Motion.new()
			combo.sample(r,r.joints(0,0,1),0,cue)
			_check(combo.setup_arc < m.setup_arc*0.75,k+" armou outra vez na combinação")
			cue.linked = false
		if tick > 100 and miss < 0:
			cue.hit = false
			var air := Motion.new()
			air.sample(r,r.joints(0,0,1),0,cue)
			if air.to_guard > 0.5:
				miss = tick
			if hit < 0 and m.to_guard > 0.5:
				hit = tick
			cue.hit = true
		if tick == 250:
			_check(is_zero_approx(absf(m.hip_turn)+absf(m.shoulder_turn)+m.punch_guard+m.to_guard),k+" sem repouso")
	_check(hip.x > 0 and hip.x+5 < shoulder.x and shoulder.x < 99,k+" fora de fase")
	_check(hit > 0 and hit < miss,k+" voltou tarde após contato")
	if cases < 4:
		print("%s · pico bacia/ombro %d/%d ms · contato 200 ms · meia volta após acerto/erro %d/%d ms" % [
			k,hip.x*2,shoulder.x*2,2*(hit-100),2*(miss-100)])
	cases += 1


func _initialize() -> void:
	for boxing in [false,true]:
		for southpaw in [false,true]:
			for side in [-1.0,1.0]:
				var r := Rig2D.new()
				r.boxing = boxing
				r.southpaw = southpaw
				r.dir = side
				r.pose = r.stance()
				for k: String in ["jab","direto","gancho","uppercut"]:
					_measure(r,k,k in ["jab","gancho"])
	_check(gap < 0.66,"Mão oposta afastada do rosto")
	print("Socos · %d casos · distância máxima da guarda 2D %.3f alturas de cabeça · %d falhas" % [cases,gap,errors])
	quit(int(errors > 0))
