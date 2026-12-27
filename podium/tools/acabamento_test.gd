extends Node
## Mede a camada de acabamento (scripts/anim/acabamento.gd) ligada e desligada: quanto a cabeça treme na corrida, quanto o
## pulso se move em relação ao antebraço e quanto a mão desvia da animação. bash tools/run.sh acabamento_test
func _ready() -> void:
	AthleteBody.warm_up()
	Cast.stub = true
	var falhas := 0
	for v: float in [4.0, 7.0, 9.5]:
		var r := []
		for on: bool in [false, true]:
			Acabamento.ligado = on
			var a := Athlete.create({"sexo": "m", "altura": 1.80}, {"top_sleeve": -1.0, "top_hem": -0.3, "bot_leg": 0.3})
			add_child(a)
			a.set_process(false)
			var ant := Quaternion.IDENTITY
			var punho := Quaternion.IDENTITY
			var cab := 0.0
			var mao := 0.0
			var mx := 0.0
			var n := 0
			for i in 360:
				a.run_at(v)
				a.position.z += v / 60.0
				a.advance(1.0 / 60.0)
				var h := a.sk.get_bone_global_pose(4).basis.get_rotation_quaternion()
				var p := a.sk.get_bone_pose_rotation(8)
				if i > 120:
					cab += pow(ant.angle_to(h) * 60.0, 2.0)
					mao += pow(punho.angle_to(p) * 60.0, 2.0)
					mx = maxf(mx, a.acabamento._phi[0].length())
					n += 1
				ant = h
				punho = p
			r.append([rad_to_deg(sqrt(cab / n)), rad_to_deg(sqrt(mao / n)), rad_to_deg(mx)])
			a.queue_free()
		print("%4.1f m/s  cabeça %5.1f -> %5.1f graus/s   pulso %5.1f -> %5.1f graus/s   mão solta até %4.1f graus" % [v, r[0][0], r[1][0], r[0][1], r[1][1], r[1][2]])
		if float(r[1][0]) > float(r[0][0]) or float(r[1][2]) > 24.0:
			falhas += 1
	Acabamento.ligado = true
	print("acabamento: %s" % ("tudo certo" if falhas == 0 else "%d falhas" % falhas))
	get_tree().quit(1 if falhas > 0 else 0)
