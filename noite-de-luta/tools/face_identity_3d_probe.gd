extends SceneTree
## godot --headless --path . --script res://tools/face_identity_3d_probe.gd
## Compara o mesmo adulto fictício mudando somente um traço da ficha por vez.

const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")

var failures := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func _mesh(r: Rig2D, d: HumanData) -> PackedVector3Array:
	var p := d.pos.duplicate()
	HumanFit.face_details(r, d, p, d.joints.duplicate())
	return p


# O estúdio normaliza a altura do esqueleto. Comparamos proporções
# projetadas na malha para que essa mudança de escala não afete o teste.
func _ratios(r: Rig2D, d: HumanData) -> Dictionary:
	var holder := Node3D.new()
	var body := Human3D.make(r, holder)
	var ratios := HumanFit.face_ratios(d, body.shape_pos)
	holder.free()
	return ratios


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 14
	var d := HumanData.get_one()
	var ids := HumanFit._mark_ids(d)
	var nose := ids[FacePoints.I[4]]
	var lip := ids[FacePoints.I[61]]
	var eye := ids[FacePoints.I[33]]
	for div: String in ["M77", "F57"]:
		var f := FighterGenerator.make(w, div, 72.0, 28, false, "BRA")
		var r := Rig2D.from_fighter(w, f, 1.0)
		var initial := w.rng.state
		var fight := _ratios(r, d)
		var preview := _ratios(Studio._studio_rig(w, f), d)
		for name: String in ["nariz", "olho", "abertura", "boca", "mandibula"]:
			var error := absf(float(fight[name]) - float(preview[name]))
			_check(error < 0.0005, div + " diferença entre estúdio e luta em " + name + " " + str(error))
		r.face = r.face.duplicate(true)
		r.face.merge({"cauli": 0.0, "nose_dx": 0.0, "nose_dx_t": 0.0, "lip_asym": 0.0}, true)
		var neutral := _mesh(r, d)
		r.face.nose_dx = 0.09
		var bent := _mesh(r, d)
		_check(neutral[nose].z - bent[nose].z > 0.04 and bent[eye] == neutral[eye] and bent[lip] == neutral[lip], div + " desvio nasal")
		r.face.nose_dx = 0.0
		r.face.lip_asym = 0.8
		var crooked := _mesh(r, d)
		_check(crooked[lip].y - neutral[lip].y > 0.01 and crooked[nose] == neutral[nose], div + " canto do lábio")
		r.face.lip_asym = 0.0
		r.face.cauli = 1.0
		var swollen := _mesh(r, d)
		var ear := 0.0
		for id in d.tris["head"]:
			var i := d.rpos[id]
			var t := d.pos[i]
			if absf(t.z) > 0.65 and absf(t.y - 7.1) < 0.25 and absf(t.x - 0.47) < 0.2:
				ear = maxf(ear, swollen[i].distance_to(neutral[i]))
		_check(ear > 0.02 and ear < 0.13 and swollen[eye] == neutral[eye], div + " orelha " + str(ear))
		r.face.cauli = 0.0
		_check(_mesh(r, d) == neutral, div + " detalhe não reproduzível")
		r.face.eye_h = 0.08
		r.face.jaw = 0.68
		var narrow := HumanFit.face_goal(r.face)
		r.face.eye_h = 0.15
		r.face.jaw = 0.9
		var wide := HumanFit.face_goal(r.face)
		_check(not narrow.is_empty() and not wide.is_empty() and wide.abertura > narrow.abertura and wide.mandibula > narrow.mandibula, div + " pálpebra e mandíbula")
		_check(initial == w.rng.state, div + " sorteio indevido")
	print("Identidade 3D em dois adultos fictícios, falhas ", failures)
	quit(1 if failures else 0)
