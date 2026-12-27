extends Node
## Retratos dos corpos de partida do editor (Physique.CORPOS): mesma pessoa, mesma altura e mesma luz, só muda o corpo.
## bash tools/run.sh --foto fotos_corpo [--ids=seco,fundo] [--sexo=m|f] [--refaz]
## Grava assets/ui/corpos/<sexo>_<modelo>.jpg. Para conferir de perto sem tocar nas fotos do jogo: --dir=/tmp/corpos [--giro=150] [--kit=collant]
const LADO := 336
const DIR := "res://assets/ui/corpos/"


func _ready() -> void:
	var a := {"ids": "", "sexo": "", "dir": DIR, "giro": "-32", "kit": "atletismo", "alvo": "0.63", "quadro": "1.50", "def": ""}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.substr(s.find("=") + 1)
	var refaz: bool = "--refaz" in OS.get_cmdline_user_args()
	var pasta: String = ProjectSettings.globalize_path(a["dir"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(pasta)
	AthleteBody.warm_up()
	Clips.load_all()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	for e: WorldEnvironment in w.find_children("*", "WorldEnvironment", true, false):
		e.environment.ssil_enabled = false
		e.environment.glow_enabled = false
		e.environment.ssr_enabled = false
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 14.0
	cam.make_current()
	var guarda: Athlete = null
	for sexo: String in ["f", "m"]:
		if a["sexo"] != "" and a["sexo"] != sexo:
			continue
		for id: String in Person.Physique.CORPOS:
			if a["ids"] != "" and not id in str(a["ids"]).split(","):
				continue
			var nome := "%s_%s" % [sexo, id]
			if not refaz and FileAccess.file_exists(pasta + nome + ".jpg"):
				continue
			var ev := Roster.event("100m_f" if sexo == "f" else "100m")
			var p: Dictionary = Roster.person(ev, "BRA", 5 if sexo == "f" else 11)
			var sp: Dictionary = (p["spec"] as Dictionary).duplicate(true)
			sp.merge({"cabelo": "coque" if sexo == "f" else "curto2", "tatuagem": 0, "barba": 0.0, "barba_tipo": "", "altura": 1.69 if sexo == "f" else 1.80,
				"pele": "#a8714f" if sexo == "f" else "#9a6446", "idade": 25, "turbante": 0, "headwear": 0, "ac_oculos": 0}, true)
			Person.Physique.corpo_modelo(sp, id)
			if a["def"] != "":
				sp["definicao"] = float(a["def"])
			sp["uni"] = {str(a["kit"]): {"perna": 0.35 if sexo == "f" else 0.0, "cos": 0.0}}
			p["spec"] = sp
			var r := Cast.make(p, a["kit"], false)
			w.add_child(r)
			r.set_process(false)
			for i in 50:
				r.tick(1.0 / 60.0)
			var giro := deg_to_rad(float(a["giro"]))
			var alvo := r.global_position + Vector3(0, r.height() * float(a["alvo"]), 0.0)
			var longe := float(a["quadro"]) * 0.5 / tan(deg_to_rad(cam.fov * 0.5)) + 0.12
			cam.look_at_from_position(alvo + Vector3(sin(giro), 0.03, cos(giro)) * longe, alvo)
			for i in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var h := im.get_height()
			im = im.get_region(Rect2i((im.get_width() - h) / 2, 0, h, h))
			if a["dir"] == DIR:
				im.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
			im.save_jpg(pasta + nome + ".jpg", 0.9)
			printerr("foto %s · %d kg" % [nome, Person.Physique.weight_kg(sp, sexo == "f")])
			if guarda == null:
				guarda = r
				r.visible = false
			else:
				r.free()
	OS.kill(OS.get_process_id())
