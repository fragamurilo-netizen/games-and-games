extends SceneTree
## Passo 20a: o que os atletas gerados do jogo pedem ao banco de pessoas.
## godot --headless --script res://tools/retratos_hd/20_demanda.gd -- saida.json [2027,41,7] [save.json]
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const Cast := preload("res://scripts/generation/person_cast.gd")
const Reserve := preload("res://scripts/generation/portrait_cast.gd")


func _initialize() -> void:
	_run()
	quit()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var rows := []
	for seed in String(args[1] if args.size() > 1 else "2027,41,7").split(","):
		_read(WorldGenerator.generate(int(seed)), rows, seed)
	if args.size() > 2:
		_read(GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(args[2]))), rows, "save")
	FileAccess.open(args[0], FileAccess.WRITE).store_string(JSON.stringify(rows))
	print("ok ", rows.size())


func _read(w: GameWorld, rows: Array, tag: String) -> void:
	for f: Fighter in w.fighters.values():
		if f.retired or not Reserve._eligible(f):
			continue
		var g := FaceGen.features(f.face_seed, f.eth, w.age_of(f), f.look)
		rows.append({"mundo": tag, "fem": f.is_female(), "eth": int(g.eth), "nat": f.nation, "age": w.age_of(f), "cut": Cast.cut_kind(g.style, g.get("balding", false)),
			"beard": Cast.beard_kind(g.beard) if not f.is_female() else "limpo", "hc": [g.hair.r, g.hair.g, g.hair.b], "gray": g.gray, "tone": Studio._luma(Studio.photo_skin(g.skin)),
			"kg": f.look.get("body_kg", 0), "freck": g.get("freckles", false)})
