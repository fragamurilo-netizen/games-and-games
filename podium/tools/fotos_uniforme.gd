extends Node
## Retratos que a grade do ateliê mostra em cada gola, manga, estampa, calção e meia: mesma pessoa, mesma luz, só muda a peça.
## bash tools/run.sh --foto fotos_uniforme [--campos=gola,estampa] [--ids=10,11] [--refaz] [--max=40]
## Grava assets/ui/uniforme/<campo>_<opção>.jpg e pula o que já existe, para continuar de onde parou.
## Para conferir outra roupa sem tocar nas fotos do jogo: --kind=raquete --sexo=f --dir=/tmp/molde
const LADO := 288
const DIR := "res://assets/ui/uniforme/"
## campo: [altura do alvo (parte do corpo), quadro (m), giro em graus]
const QUADROS := {"modelo": [0.60, 1.30, -24.0], "gola": [0.825, 0.40, -18.0], "manga": [0.72, 0.80, -38.0], "punho": [0.70, 0.34, -62.0], "tecido": [0.715, 0.13, -20.0],
	"estampa": [0.70, 0.72, -14.0], "relevo": [0.70, 0.30, -14.0], "baixo": [0.42, 0.62, -58.0], "meia_des": [0.145, 0.50, -58.0], "numero": [0.715, 0.46, 164.0],
	"corpo": [0.5, 1.95, -24.0]}


func _ready() -> void:
	var a := {"campos": "modelo,gola,manga,punho,tecido,estampa,relevo,baixo,meia_des,numero", "ids": "", "kind": "futebol", "sexo": "m", "dir": DIR, "max": "999", "pais": "BRA", "uni": "", "ev": ""}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.substr(s.find("=") + 1)
	var refaz: bool = "--refaz" in OS.get_cmdline_user_args()
	var pasta: String = ProjectSettings.globalize_path(a["dir"])
	if not pasta.ends_with("/"):
		pasta += "/"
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
	var kind: String = a["kind"]
	var ev := Roster.event(a["ev"] if a["ev"] != "" else ("fut_f" if a["sexo"] == "f" else "fut_m"))
	var feitas := 0
	var guarda: Athlete = null
	for campo: String in str(a["campos"]).split(","):
		var opcoes: Dictionary = {"": "corpo"}
		for aba: Array in Molde.ABAS.values():
			for f: Array in aba:
				if f[1] == "uni." + campo:
					opcoes = f[2]
		for id: Variant in opcoes:
			var nome := "%s_%s" % [campo, str(id) if str(id) != "" else "padrao"]
			if a["ids"] != "" and not str(id) in str(a["ids"]).split(","):
				continue
			if (not refaz and FileAccess.file_exists(pasta + nome + ".jpg")) or feitas >= int(a["max"]):
				continue
			var p: Dictionary = Roster.person(ev, a["pais"], 11)
			var sp: Dictionary = (p["spec"] as Dictionary).duplicate(true)
			sp.merge({"cabelo": "curto2" if a["sexo"] == "m" else "coque", "tatuagem": 0, "genes": {}, "barba": 0.0, "barba_tipo": ""}, true)
			var u := {}
			if a["dir"] == DIR:
				u = {"cor1": "#1457c8", "cor2": "#f4f5f7", "cor3": "#ffcf1a", "cor_vivo": "#0c1a38", "cor_baixo": "#f4f5f7", "cor_baixo2": "#1457c8", "cor_meia": "#1457c8", "cor_num": "#f4f5f7"}
				if campo in ["relevo", "tecido", "numero", "gola", "punho", "manga"]:
					u["estampa"] = 0
				if campo == "relevo":
					u["relevo_f"] = 1.0
			if a["uni"] != "":
				u.merge(JSON.parse_string(a["uni"]), true)
			if campo != "corpo":
				u[campo] = id
			sp["uni"] = {kind: u}
			p["spec"] = sp
			var r := Cast.make(p, kind, false)
			w.add_child(r)
			r.set_process(false)
			for i in 50:
				r.tick(1.0 / 60.0)
			var q: Array = QUADROS.get(campo, QUADROS["corpo"])
			var giro := deg_to_rad(float(q[2]))
			var alvo := r.global_position + Vector3(0, r.height() * float(q[0]), 0.0)
			var longe := float(q[1]) * 0.5 / tan(deg_to_rad(cam.fov * 0.5)) + 0.12
			cam.look_at_from_position(alvo + Vector3(sin(giro), 0.10, cos(giro)) * longe, alvo)
			for i in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var h := im.get_height()
			im = im.get_region(Rect2i((im.get_width() - h) / 2, 0, h, h))
			if a["dir"] == DIR:
				im.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
			im.save_jpg(pasta + nome + ".jpg", 0.88)
			feitas += 1
			printerr("foto ", nome)
			if guarda == null:
				guarda = r
				r.visible = false
			else:
				r.free()
	print("OK ", feitas)
	OS.kill(OS.get_process_id())
