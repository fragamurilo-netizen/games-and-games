extends SceneTree
## Ficha de cada lutador real para o ajuste dos retratos (retratos_hd/11_scan.py):
## corte, barba, tom, olhos e cabelo que o jogo daria a ele sem a medida.
## godot --headless --path . --script res://tools/retratos_elenco.gd -- --saida=/opt/scan/elenco.json


const Studio := preload("res://scripts/generation/studio_portrait.gd")


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	var path := "/opt/scan/elenco.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--saida="):
			path = arg.trim_prefix("--saida=")
	var out := {}
	for f: Fighter in w.fighters.values():
		if not RealWorld.is_real_fighter(f):
			continue
		var look: Dictionary = RealPhotos.portrait_look(f, w).duplicate()
		look["fem"] = 1 if f.is_female() else 0
		var spec := {"seed": f.face_seed, "eth": f.eth, "age": w.age_of(f)}
		var g := FaceGen.features(int(look.get("semente", spec.seed)), int(spec.eth), int(spec.age), look)
		var bp: Dictionary = FaceGen.BEARD_PARTS[clampi(int(g.beard), 0, FaceGen.BEARD_PARTS.size() - 1)]
		var c: Vector3 = Studio.photo_skin(g.skin)
		out[RealPhotos.slug(f.first, f.last)] = {"fem": f.is_female(), "org": String(f.league.get("o", "")), "hs": int(g.style), "bd": int(g.beard), "mu": bp.get("mu", 0), "cn": maxf(bp.get("cn", 0.0), 0.75 * float(bp.get("jw", 0.0))), "sd": bp.get("sd", 0.0), "ln": bp.get("ln", 0.0), "op": bp.get("op", 0.0), "cut": PortraitView.STYLE_P[int(g.style)], "tom": [c.x, c.y, c.z], "olho": [g.eye.r, g.eye.g, g.eye.b], "cab": [g.hair.r, g.hair.g, g.hair.b], "eth": f.eth, "seed": f.face_seed, "edit": look.has("ed"), "sabe": [look.has("hs"), look.has("bd")], "photo": RealPhotos.eligible(f, w), "nivel": f.level(), "nome": f.display_name(), "div": f.division, "idade": spec.age}
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	file.close()
	print("%d atletas" % out.size())
	quit(0)
