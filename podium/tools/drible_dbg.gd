extends Node
## Trancos de braço do acervo de drible, sozinho: bash tools/run.sh drible_dbg [--v=3] [--diz=1]
func _ready() -> void:
	var a := {"v": "3", "diz": "0"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1)
	Cast.stub = true
	var spec := {"sexo": "m", "altura": 1.98, "pele": "#7a4a30", "musculo": 0.6, "gordura": 0.2, "cabelo": "raspado"}
	var at := Athlete.create(spec, {}, AthleteBody.build(spec))
	add_child(at)
	at.set_process(false)
	var m := Mover.new(at, Vector3.ZERO, 0.0)
	m.inert = true
	var B := [6, 7, 10, 11]
	for modo in 2:
		at.acervo = Steps.de("quique") if modo > 0 else null
		var q0: Array = []
		var w0: Array = []
		var n := 0
		var pior := 0.0
		var soma := 0.0
		for i in 2400:
			var ang := sin(i / 60.0 * 0.6) * 2.0
			var v := float(a["v"]) * (0.5 + 0.5 * sin(i / 60.0 * 0.9))
			m.go(m.p + Vector3(sin(ang), 0, cos(ang)) * 3.0, v)
			m.step(1.0 / 60.0)
			at.advance(1.0 / 60.0)
			var q: Array = []
			var w: Array = []
			for k in 4:
				q.append(at.sk.get_bone_pose_rotation(B[k]))
				if not q0.is_empty():
					var d: Quaternion = (q0[k] as Quaternion).inverse() * (q[k] as Quaternion)
					w.append(Vector3(d.x, d.y, d.z) * 2.0 * (-1.0 if d.w < 0.0 else 1.0) * 60.0)
					if not w0.is_empty():
						var j := ((w[k] as Vector3) - (w0[k] as Vector3)).length()
						pior = maxf(pior, j)
						soma += j
						if j > 25.0:
							n += 1
							if a["diz"] == "1" and modo == 1 and i < 900:
								print("%.3f %d %.0f sf %.2f w %.2v cor %.3v bola %.2v" % [i / 60.0, B[k], j, at._sf, at.bola_maos, at._cor[0 if k < 2 else 1], at.bola])
			q0 = q
			w0 = w
		print("%s: %d trancos em 40 s, pior %.0f, média %.2f" % [["corrida livre", "drible"][modo], n, pior, soma / 9600.0])
	get_tree().quit()
