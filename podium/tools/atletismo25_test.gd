extends Node
## godot --headless --path . -- --tool=atletismo25_test
const Race := preload("res://scripts/sports/race_track.gd")
const Jump := preload("res://scripts/sports/field_jump.gd")
const Throw := preload("res://scripts/sports/field_throw.gd")
var checks := 0
var failures := 0


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 14:
			print("FALHA · ",msg)


func _ready() -> void:
	Save.dry = true
	Athlete.lod = false
	AthleteBody.warm_up()
	for suffix: String in ["","_f"]:
		_run_pair("100m"+suffix)
		_board("distancia"+suffix)
		_shot("peso_arr"+suffix)
	print("Atletismo · %d verificações · %d falhas" % [checks,failures])
	get_tree().quit(int(failures != 0))


func _actor(id: String) -> Athlete:
	var person := Roster.person(Roster.event(id),"BRA",2028)
	var actor := Athlete.create(person.spec,{})
	add_child(actor)
	actor.set_process(false)
	return actor


func _run_pair(id: String) -> void:
	var before := _actor(id)
	var after := _actor(id)
	var old_error := 0.0
	var new_error := 0.0
	var contacts := 0
	var dt := 1.0 / 60.0
	for i in range(1,151):
		var beat := float(i)/15.0
		for a in [before, after]:
			a.position.z += 9.2 * dt
			a.run_at(9.2)
			if a == before:
				a.speed = 0.0
				a.clip_t = fposmod(0.5*beat+0.18,1.0)*Clips.length("corrida")
			else:
				Race.sync_stride(a,beat,dt)
			a.advance(dt)
		if i > 30 and i % 15 == 0:
			var side := (i / 15) % 2
			var old := before.sole_point(side,true) - before.position
			var now := after.sole_point(side,true) - after.position
			contacts += 1
			old_error += absf(old.z)
			new_error += absf(now.z)
			check(after.position == before.position and after.speed > 0.0, "Avanço e velocidade " + id)
			check(now.is_finite() and absf(now.y)<0.065, "Apoio medido na pista " + id + " " + str(now))
	check(new_error < old_error, "Redução do desvio de apoio " + id)
	print("%s · distância média do antepé ao eixo na passada %.1f → %.1f cm" % [id, old_error*100.0/contacts, new_error*100.0/contacts])
	before.free()
	after.free()


func _board(id: String) -> void:
	var jump := Jump.new()
	for side in 2:
		var a := _actor(id)
		var dt := 1.0 / 60.0
		var mark := -0.078 if side == 0 else 0.036
		a.rotation.y = PI*0.5
		for i in range(-60,1):
			var remaining := -9.0 * dt * i
			a.position.x = Jump.BOARD + mark - remaining
			a.run_at(9.0)
			Race.sync_stride(a,4.0+side+float(i)/15.0,dt)
			if i >= -10:
				Jump.board_support(a,side,remaining,9.0)
			if i == 0:
				a.play_keys(jump._jump_keys(side,0),{"blend":0.1})
			a.advance(dt)
		var delta := a.sole_point(side,true) - a.position
		print("%s · apoio %d · erro x %.1f mm · y %.1f mm" % [id,side,delta.x*1000.0,delta.y*1000.0])
		check(absf(delta.x)<0.035 and absf(delta.y)<0.035,"Contato junto à tábua " + id)
		check(is_equal_approx(a.position.x, Jump.BOARD + mark),"Marca original " + id)
		Jump.board_support(a,side,-0.76,9.0)
		check(a.ik.is_empty() and a.hip_offset == Vector3.ZERO,"Libera o pé " + id)
		var leg := "kl" if side == 0 else "kr"
		var hop: Dictionary = jump._jump_keys(side,0)[-1][1]
		var step: Dictionary = jump._jump_keys(side,1)[-1][1]
		check(hop[leg]<step[leg], "Alternância no triplo " + id)
		a.free()
	jump.free()


func _shot(id: String) -> void:
	var a := _actor(id)
	var pose := Pose.new()
	for spin in [false,true]:
		var keys := Throw.shot_keys(a,spin)
		var neck_dist := 0.0
		var start := Vector3.ZERO
		var launch := Vector3.ZERO
		for i in 71:
			var rig := Athlete.sample_keys(keys,i*0.01)
			a.solve_rig(rig,pose)
			a.pose.copy_from(pose)
			a.repose()
			var shot := Throw.shot_center(a)
			check(shot.is_finite() and absf(shot.distance_to(a.palm(1)) - 0.057) < 0.0002, "Centro do peso " + id)
			if i < 6:
				neck_dist = maxf(neck_dist,shot.distance_to(a.bone_pos(Athlete.Bn.PESCOCO)))
			if i == 0:
				start = shot
			if i == 16:
				launch = shot
		var state := {"p":Vector3(0.0,2.15,0.7),"v":Vector3(0,8,10)}
		var original := state.duplicate()
		Throw.detach(state,launch)
		check(Throw.implement_position(state,0.0).is_equal_approx(launch), "Sem salto da palma " + id)
		check(Throw.implement_position(state,0.16).is_equal_approx(original.p) and state.v == original.v,"Voo original " + id)
		check(launch.y > start.y + 0.18 and launch.z > start.z + 0.32 and neck_dist < 0.19,"Extensão e ancoragem " + id)
		print("%s · giro %s · pescoço %.1f cm · extensão %.1f cm" % [id,spin,neck_dist * 100.0,launch.distance_to(start)*100.0])
	a.free()
