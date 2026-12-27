extends SceneTree
## Medidas da malha em repouso e marcos da pesagem das doze fichas da prancha.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Sheet := preload("res://tools/morphology_sheet.gd")
var checks := 0
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(i: int, label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("Amostra %d · %s" % [i, label])


func _run() -> void:
	var world := GameWorld.new()
	world.rng.seed = 21
	for i in 12:
		if i == 4:
			world.rng.seed = 1031
		var offset := -1 if i < 4 else (0 if i < 8 else 4)
		var f := Sheet.sample_fighter(world, offset, i % 4)
		_measure(i, f, Sheet.sample_rig(world, f, i >= 4, i % 4))
	print("Proporções de 12 atletas · %d verificações · %d falhas" % [checks, errors])
	quit(1 if errors else 0)


func _measure(i: int, f: Fighter, r: Rig2D) -> void:
	r.height_k = 1.0
	var holder := Node3D.new()
	root.add_child(holder)
	var body := Human3D.make(r, holder)
	Studio._stand(body, r)
	var d := HumanData.get_one()
	var w := HumanFit.widths(d, body.shape_pos, body.shape_joints, 1.0)
	var kg := HumanFit.kilos(d, body.shape_pos, r.face.body_fat) * pow(r.stature_scale, 3)
	var cm := HumanFit.CM * r.stature_scale
	var u := body._limb
	var h := float(f.height_cm)
	var sk := AthleteAnatomy.measure(r.face, h, f.reach_cm)
	var span: float = (sk.socket_span + 2.0 * (sk.upper_arm + sk.forearm + sk.hand)) * sk.unit_cm
	_check(i, "envergadura", absf(span - f.reach_cm) < 0.1)
	_check(i, "reserva da mão", absf(sk.hand - 0.44 * clampf(r.hand_size, 0.93, 1.12)) < 0.001)
	_check(i, "massa", absf(kg / r.face.weight_kg - 1.0) < 0.035)
	# Diâmetros médios das seções amostradas por HumanFit, relativos à altura.
	var arm := 2.0 * w[4] * cm / h
	var thigh := 2.0 * w[5] * cm / h
	var calf := 2.0 * w[6] * cm / h
	_check(i, "braço", arm > 0.045 and arm < 0.080)
	_check(i, "antebraço", w[8] < w[4] and w[8] > 0.63 * w[4])
	_check(i, "coxa", thigh > 0.085 and thigh < 0.129)
	_check(i, "panturrilha", calf > 0.048 and calf < 0.076)
	for side in 2:
		var lengths := [r.upper_arm, r.forearm, r.thigh_length, r.shin_length]
		for part in lengths.size():
			var limb: Array = u[Body3D.side_bone(side, part)]
			_check(i, "comprimento %d/%d" % [side,part], absf(limb[0].distance_to(limb[1]) - lengths[part]) < 0.0001)
		var foot: Array = u[Body3D.side_bone(side, Body3D.P_FOOT)]
		_check(i, "apoio", absf(foot[0].y) < 0.0001 and absf(foot[1].y) < 0.0001)
	var vals := PackedStringArray([str(i),f.division,str(f.height_cm),str(f.reach_cm),str(snappedf(r.face.weight_kg,0.1))])
	for value: float in [kg,w[1]*2*cm,w[2]*2*cm,w[4]*2*cm,w[8]*2*cm,w[5]*2*cm,w[6]*2*cm,
			u[3][0].y*cm,u[3][1].y*cm,u[4][1].y*cm,u[5][0].y*cm,u[5][1].y*cm]:
		vals.append("%.2f" % value)
	print("MED ", ",".join(vals))
	holder.free()
