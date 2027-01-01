extends SceneTree
## godot --headless --path . --script res://tools/cabeca_braco_probe.gd
## Mesma dupla da folha de clinch. Mede as quatro mãos na geometria
## final, por 90 quadros após 0,5 s de estabilização da pegada.
const Bio := preload("res://tools/biomecanica_probe.gd")
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AppSettings.fight_quality = 1
	var w := GameWorld.new()
	w.rng.seed = 5
	var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
	fa.base = "wrestling"
	fb.base = "muay_thai"
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(460, 400)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view._tie.pin = "cabeca_braco"
	view.size = st.size
	root.add_child(view)
	st.set_process(false)
	view.set_process(false)
	await process_frame
	st.add_beat({"r":1,"t":1.0,"type":"clinch","side":0,"pos":"clinch","g":"","top":-1,"cage":false,"dist":1,"control":0,"grip":"cintura"})
	var held := 0
	var stretched := 0
	var peak := Vector4.ZERO
	var gap := Vector4.ZERO
	var count := 0
	for tick in 360:
		st._process(DT)
		view._process(DT)
		if view._tie.weight < 1.0:
			continue
		held += 1
		if held <= 30:
			continue
		for i in 2:
			var p: PackedVector3Array = view._figs[i].spots[0]
			var q: PackedVector3Array = view._figs[1-i].spots[0]
			var u := float(view._figs[i].joints.U)
			var arm: PackedFloat32Array = view._tie._build[i].arm
			for s in 2:
				var ratio := p[Bio.SH+s].distance_to(p[Bio.WR+s]) / (arm[0]+arm[1])
				var skin := Bio.skin(p, s, q, u, float(view._figs[1-i].joints.U), view._tie._solid.girth[1-i])
				var n := i * 2 + s
				peak[n] = maxf(peak[n], ratio)
				gap[n] += absf(skin) * 21.5 / 90.0
				stretched += int(ratio >= 0.98)
				count += 1
		if held >= 120:
			break
	print("Cabeça e braço M77 · pico T0 T1 B0 B1 ", peak, " · extensão ≥98% ", stretched, "/", count, " · distância média absoluta da palma (cm) ", gap)
	# O atleta prensado inicia o single. O atacante passa a conduzir
	# a pegada sem que os dois precisem atravessar um ao outro.
	var tie := view._tie
	var owner := tie._top
	var old_axis := tie._yaw
	tie._cage = 1.0
	var attempt := {"side": 1 - owner, "b": {"td": "single", "how": "whizzer"}}
	tie._stuffed(st, attempt, 0.15)
	var axis_ok := (tie._top == 1 - owner and is_zero_approx(tie._cage)
		and absf(angle_difference(old_axis + PI, tie._yaw)) < 0.001)
	tie._hold_on(st, owner, "cintura", true, "clinch")
	axis_ok = axis_ok and tie._top == owner and absf(angle_difference(old_axis, tie._yaw)) < 0.001
	if not axis_ok:
		push_error("A inversão da pegada girou os corpos durante a defesa de queda")
	view.queue_free()
	await process_frame
	# A média por mão impede que um único punho solto desapareça na
	# média do par. A distância inclui também o que entrou na pele.
	quit(int(not axis_ok or count != 360 or stretched > 0 or not peak.is_finite() or not gap.is_finite() or gap[gap.max_axis_index()] > 2.0))
