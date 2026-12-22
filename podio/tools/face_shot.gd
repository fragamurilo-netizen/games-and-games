extends Node
## Retratos de perto de gente de vários países. Salva /tmp/rosto.jpg. --sd=N --cabelos=rabo,tranca,coque,chanel --giro=graus
func _ready() -> void:
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia")
	var sd := 1
	var hs := PackedStringArray()
	var yaw := 0.0
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--sd="):
			sd = int(s.substr(5))
		if s.begins_with("--cabelos="):
			hs = s.substr(10).split(",")
		if s.begins_with("--giro="):
			yaw = float(s.substr(7))
	var x := -0.42
	var k := 0
	for c: String in ["BRA", "JPN", "SWE", "FRA"]:
		var ev := Roster.event("100m" if k % 2 == 0 else "volei_f")
		var p: Dictionary = Roster.make(ev, c, sd + k)[0]
		var sp: Dictionary = p.get("spec", p)
		if hs.size() > k:
			sp = (Roster.make(Roster.event("volei_f"), c, sd + k)[0]["spec"] as Dictionary).duplicate()
			sp["cabelo"] = hs[k]
		var b := AthleteBody.assemble(AthleteBody.build(sp), sp)
		var sk: Skeleton3D = b["skeleton"]
		w.add_child(sk)
		sk.position = Vector3(x, 1.7 - float(sp.get("altura", 1.75)), 0)
		sk.rotation_degrees.y = -18 + 6 * k + yaw
		x += 0.28
		k += 1
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 1.60, 3.4)
	cam.fov = 9.0
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/rosto.jpg", 0.92)
	OS.kill(OS.get_process_id())
