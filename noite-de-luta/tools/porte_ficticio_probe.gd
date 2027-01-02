extends SceneTree
## Ficha de cada atleta do elenco em JSON, para comparar o personagem do mundo fictício com o atleta que o inspirou.
##   godot --headless --path . --script res://tools/porte_ficticio_probe.gd -- --saida=real.json [--ficticio]
## Roda também dentro da cópia da loja, que já nasce fictícia. `tools/porte_ficticio_compara.py a.json b.json` compara.


const Cast := preload("res://scripts/generation/person_cast.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var to := ""
	var fake := Edition.store
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--saida="):
			to = a.trim_prefix("--saida=")
		elif a == "--ficticio":
			fake = true
	if fake:
		MirrorWorld.pending = true
	else:
		RealWorld.pending = true
	var w: GameWorld = WorldGenerator.generate(2027)
	var out := {}
	for f: Fighter in w.fighters.values():
		if not f.vida.has("real") or f.retired:
			continue
		var r := Rig2D.from_fighter(w, f, 1.0)
		var look := RealPhotos.model_look(f, w)
		if not fake:
			look = look.merged(HumanLikeness.catalogue(RealPhotos.slug_of(f), f.is_female(), look), true)
		var goal := HumanFrame.goal(r)
		for k: String in goal:
			goal[k] = snappedf(float(goal[k]), 0.01)
		var kit: Dictionary = preload("res://scripts/generation/ufc_fightwear.gd").profile(w, f)
		var style := OwnStyle.card(f)
		out[str(f.id)] = {"nome": f.display_name(), "apelido": f.nickname, "fem": f.is_female(), "div": f.division, "altura": f.height_cm,
			"envergadura": f.reach_cm, "peso": f.natural_kg, "nascimento": [f.birth_year, f.birth_month], "pais": f.nation,
			"cartel": [f.record.get("w", 0), f.record.get("l", 0), f.record.get("d", 0)], "lutas": f.history.size(),
			"base": [f.base, f.base2], "canhoto": r.face.get("southpaw", f.stance if "stance" in f else ""), "atributos": str(f.attrs).hash(), "corpo": goal,
			"cabelo": look.get("hs", -1),
			"barba": look.get("bd", -1),
			"corte": Cast.cut_kind(int(look.get("hs", r.face.style))), "feitio": Cast.beard_kind(int(look.get("bd", r.face.beard))), "cor": FaceGen.HAIR_COLORS[int(look.get("hc", r.face.hair_i))].to_html(false),
			"pele": r.skin.to_html(false), "calcao": [kit.get("cor", ""), kit.get("detalhe", "")],
			"jeito": [style.get("pe", ""), style.get("entrada", ""), style.get("chao", ""), str(style.get("armas", [])), str(r.capture_style).hash(), str(Movimento.de(f)).hash()],
			"entrada": str(RealStyle.of(f)), "tinta": (f.look.get("tinta", []) as Array).size(), "tinta_real": MirrorWorld.ink_level(f.look) if f.look.has("ink") else 0,
			"rosto": [snappedf(r.face.jaw, 0.001), snappedf(r.face.nose_w, 0.001), snappedf(r.face.eye_dx, 0.001)], "foto": RealPhotos.likeness_key(f, w)}
	FileAccess.open(to, FileAccess.WRITE).store_string(JSON.stringify(out))
	print("Atletas gravados: ", out.size())
	quit()
