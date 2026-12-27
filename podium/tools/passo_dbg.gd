extends Node
## Depuração da busca de movimento: um Mover corre num roteiro e imprime trecho, apoio e escorregão quadro a quadro.
func _ready() -> void:
	AthleteBody.warm_up()
	Cast.stub = true
	var a := Athlete.create({"sexo": "m", "altura": 1.80}, {"top_sleeve": -1.0, "top_hem": -0.3, "bot_leg": 0.3})
	add_child(a)
	a.set_process(false)
	var m := Mover.new(a, Vector3.ZERO)
	m.inert = true
	var lp := [Vector3.ZERO, Vector3.ZERO]
	for i in 200:
		if i == 5:
			m.go(Vector3(0, 0, 12), 5.5)
		m.face = Vector3(0, 0, 40)
		m.step(1.0 / 60.0)
		a.advance(1.0 / 60.0)
		var tx := ""
		var w := a.mode == 3
		for s in 2:
			var p := a.bone_pos(28 + s)
			tx += " | %s h%.3f v%.1f off(%.2f %.2f %.2f)" % ["T" if a._lk_on[s] else ".", p.y, (p - (lp[s] as Vector3)).length() * 60.0, a._lk_off[s].x, a._lk_off[s].y, a._lk_off[s].z]
			lp[s] = p
		if w:
			var st: Vector4 = Steps.de("passos").stat[int(a._sf) + (Steps.de("passos").count if a._sm else 0)]
			print("%3d v%.1f f%5d%s cv%.1f rate%.2f k%.2f ap%d%d drop%.2f%s" % [i, m.v.length(), int(a._sf), "m" if a._sm else " ", st.y * a.hip_h, a._s_rate, a.stride_k, st.z, st.w, a._drop, tx])
	get_tree().quit()
