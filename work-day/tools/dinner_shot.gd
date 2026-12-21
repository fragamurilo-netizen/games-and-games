extends Node
## --tool=dinner_shot --out=/tmp/wd --empresa=agencia --host=renata
const Visit := preload("res://scripts/story/dinner_visit.gd")


static func fixture(cid: String, host := "") -> OfficeSim:
	var sim := OfficeSim.new()
	sim.setup(cid,"m",17)
	sim.hour = 11
	var e: Employee = sim.by_id.get(host,sim.staff[0])
	e.estado.simpatia = 88
	e.estado.respeito = 90
	e.estado.estresse = 5
	e.estado.humor = 75
	e.estado.energia = 90
	e.estado.medo = 0
	e.mente.erase("abordagem")
	if not sim.ai.dinner._invite(e) or not sim.ai.dinner.accept():
		return null
	sim._end_day()
	return sim


func _ready() -> void:
	var out := "user://dinner"
	var cid := "agencia"
	var person := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
		elif arg.begins_with("--empresa="):
			cid = arg.substr(10)
		elif arg.begins_with("--host="):
			person = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(out)
	var sim := fixture(cid,person)
	if sim == null:
		get_tree().quit(1)
		return
	var visit := Visit.new()
	add_child(visit)
	visit.begin(sim)
	visit.set_process(false)
	for name_: String in ["mesa","prato","chefe","pessoa","decisao","conversa"]:
		if name_=="conversa":
			visit.choose(1)
			visit.advance()
		for i in 38:
			visit._process(1.0/30)
		if name_=="prato":
			visit._shot("plate")
		for i in 3:
			await RenderingServer.frame_post_draw
		var path := out.path_join(cid+"_"+name_+".png")
		if get_viewport().get_texture().get_image().save_png(path) != OK:
			get_tree().quit(1)
			return
		print(path)
		if name_!="mesa":
			visit.advance()
	visit.leave()
	visit.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
