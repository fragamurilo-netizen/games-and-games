extends Node
## Retratos de perto de gente de vários países. Salva /tmp/rosto.jpg. --sd=N
func _ready() -> void:
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia")
	var sd := 1
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--sd="):
			sd = int(s.substr(5))
	var x := -1.05
	var k := 0
	for c: String in ["BRA", "JAM", "JPN", "SWE", "USA", "IND", "FRA", "CHN"]:
		var ev := Roster.event("100m" if k % 2 == 0 else "volei_f")
		var p: Dictionary = Roster.make(ev, c, sd + k)[0]
		var sp: Dictionary = p.get("spec", p)
		var b := AthleteBody.assemble(AthleteBody.build(sp), sp)
		var sk: Skeleton3D = b["skeleton"]
		w.add_child(sk)
		sk.position = Vector3(x, 1.7 - float(sp.get("altura", 1.75)), 0)
		sk.rotation_degrees.y = -18 + 6 * k
		x += 0.30
		k += 1
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 1.62, 3.4)
	cam.fov = 14.5
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/rosto.jpg", 0.92)
	OS.kill(OS.get_process_id())
