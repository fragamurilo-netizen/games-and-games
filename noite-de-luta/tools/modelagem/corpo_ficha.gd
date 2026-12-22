extends SceneTree
## Medidas do corpo que o jogo desenha para cada atleta real (AthleteAnatomy), para comparar com as
## da foto (tools/modelagem/corpo_medidas.py). Sem as medidas da foto, a não ser com --com_medida.
## godot --headless --path . --script res://tools/modelagem/corpo_ficha.gd -- --out=ficha.json [--com_medida]
func _initialize() -> void:
	var out := "/tmp/ficha.json"
	var keep := "--com_medida" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var rows := {}
	for f: Fighter in w.fighters.values():
		if not RealPhotos.eligible(f, w):
			continue
		var r := Rig2D.from_fighter(w, f, 1.0)
		if not keep:
			r.face.anatomy.erase("medida")
		var m := AthleteAnatomy.measure(r.face, f.height_cm, f.reach_cm)
		var v: Dictionary = m.volumes
		rows[RealPhotos.slug(f.first, f.last)] = {"fem": f.is_female(), "cm": f.height_cm, "alcance": f.reach_cm, "kg": r.face.weight_kg, "kg_natural": f.natural_kg, "div": f.division,
			"cabecas": m.heads, "ombro": m.shoulder_span, "gancho": m.crotch, "joelho": m.knee, "pescoco_h": m.neck,
			"chest": v.chest, "waist": v.waist, "hips": v.hips, "arm": v.arm, "thigh": v.thigh, "calf": v.calf, "neck": v.neck,
			"ms": r.face.muscle, "bf": r.face.body_fat}
	var fh := FileAccess.open(out, FileAccess.WRITE)
	fh.store_string(JSON.stringify(rows))
	print("fichas: ", rows.size())
	quit()
