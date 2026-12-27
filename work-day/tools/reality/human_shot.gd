extends Node


const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Portrait = preload("res://scripts/reality/view/portrait.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")
const CASES := [
	[27, "longo", "nenhuma", "#733f23"], [31, "topete", "cheia", "#281812"],
	[44, "ondulado", "nenhuma", "#2f1811"], [66, "social", "curta", "#9c9186"],
	[38, "cacheado", "nenhuma", "#201312"], [56, "black_baixo", "rala", "#32241e"],
	[68, "medio_bico", "nenhuma", "#8f8179"], [27, "degrade", "bigode", "#332220"],
	[23, "franja", "nenhuma", "#e1ad75"], [42, "risca_lateral", "cavanhaque", "#7c4d34"],
	[28, "coque_alto", "nenhuma", "#231710"], [35, "curto_cheio", "nenhuma", "#4d3226"]
]

func _ready() -> void:
	var args := {"nome": "elenco", "out": "user://fotos", "semente": "491", "n": "12", "lista": "", "ler": "", "gravar": "", "enquadramento": "1", "px": "360", "emocoes": "", "intensidade": "0.46", "perfis": "", "ficha": ""}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			args[arg.substr(2).get_slice("=", 0)] = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(args.out)
	var count := clampi(int(args.n), 1, CASES.size())
	var cell := Vector2i.ONE * clampi(int(args.px), 128, 680)
	var cols := mini(count, 4)
	var img := Image.create(cell.x * cols, cell.y * ceili(float(count) / cols), false, Image.FORMAT_RGB8)
	var studio := Portrait.new()
	add_child(studio)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.semente)
	var cases := []
	if args.ficha != "":
		var gen := preload("res://scripts/reality/sim/cast_gen.gd").new()
		gen.rng = RandomNumberGenerator.new()
		gen.rng.seed = int(args.ficha)
		var card := gen.card(gen._person("f", "anonimos", 1))
		for i in count: cases.append(card.looks.duplicate(true))
	elif args.ler != "":
		cases = HM.dec(JSON.parse_string(FileAccess.get_file_as_string(args.ler)))
	else:
		for i in count:
			var c: Array = CASES[i]
			var p := Wardrobe.random_looks("f" if i % 2 == 0 else "m", c[0], rng)
			p.merge({"cabelo": c[1], "cabelo_cor": c[3], "barba": c[2], "barba_cor": c[3], "oculos": "", "cabeca": "", "cabelo_fx": {}}, true)
			p.erase("mechas_cor")
			cases.append(p)
	if args.gravar != "":
		var f := FileAccess.open(args.gravar, FileAccess.WRITE)
		f.store_string(JSON.stringify(HM._enc(cases)))
		f.close()
	var styles := str(args.lista).split(",", false)
	var moods := str(args.emocoes).split(",", false)
	var angles := str(args.perfis).split(",", false)
	studio.framing = clampf(float(args.enquadramento), 0.42, 2.0)
	studio.mood_w = clampf(float(args.intensidade), 0.0, 1.0)
	for i in mini(count, cases.size()):
		var person: Dictionary = cases[i]
		if i < styles.size(): person.cabelo = styles[i]
		if i < moods.size(): studio.mood = moods[i]
		if i < angles.size(): studio.side = deg_to_rad(float(angles[i]))
		var pictures: Array = []
		studio.request(person, int(person.semente), cell, func(t: Texture2D) -> void: pictures.append(t))
		while pictures.is_empty():
			await get_tree().process_frame
		var tile: Image = pictures[0].get_image()
		if tile.has_mipmaps(): tile.clear_mipmaps()
		tile.convert(Image.FORMAT_RGB8)
		img.blit_rect(tile, Rect2i(Vector2i.ZERO, cell), Vector2i(i % cols, i / cols) * cell)
		print(i, "  ", person.idade, "  ", person.cabelo, "  ", person.barba)
	var path: String = args.out.path_join(args.nome + ".png")
	var status := img.save_png(path)
	print(path, "   ", Time.get_ticks_msec(), " ms")
	get_tree().quit(status)
