extends Node
## Foto de perto de equipamentos no corpo: --peca=cricket (capacetes de Gear.helmet) --kit=cricket
## Mostra homem e mulher de frente, de lado e de costas em /tmp/peca_NOME.jpg.
func _ready() -> void:
	var peca := "cricket"
	var kit := "cricket"
	var alt := 1.62
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--peca="):
			peca = q.substr(7)
		if q.begins_with("--kit="):
			kit = q.substr(6)
		if q.begins_with("--alt="):
			alt = float(q.substr(6))
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia", 20.0)
	for i in 6:
		var ev := Roster.event("cricket_f" if i > 2 else "cricket_m")
		var pp: Dictionary = Roster.make(ev, ["BRA", "GBR", "IND", "BRA", "AUS", "JPN"][i], i + 3)[0]
		(pp["spec"] as Dictionary)["cabelo"] = "" if peca == "esgrima" else ("curto1" if i < 3 else "coque2")
		var a := Cast.make(pp, kit)
		w.add_child(a)
		a.position.x = (i - 2.5) * 0.42
		a.rotation_degrees.y = [15.0, 90.0, 200.0, 15.0, 90.0, 200.0][i]
		if peca == "goleiro":
			Gear.keeper_gloves(a)
		elif peca != "":
			Gear.helmet(a, peca, Color("#1c3a78") if i % 2 == 0 else Color("#f2f2ee"))
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, alt, 4.0)
	cam.fov = 13
	cam.look_at(Vector3(0, alt, 0))
	for i in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/peca_%s.jpg" % peca, 0.9)
	OS.kill(OS.get_process_id())
