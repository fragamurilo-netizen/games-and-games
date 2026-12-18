extends Node
## Retratos gerados (atletas sem foto) pelo mesmo caminho das telas: PortraitCache, revelação e
## o shader do `Portrait`. Uma fileira por tamanho em que o jogo mostra o retrato (linha de lista,
## cartão, ficha e o recorte do topo da ficha), com a pose de estúdio do elenco do UFC. Com
## `--ref=DIR`, os PNG da pasta (fotos oficiais recortadas no mesmo quadrado) entram na primeira
## fileira, para comparar recorte, tamanho da cabeça e luz com o padrão das fotos.
## xvfb-run -a -s "-screen 0 1800x1800x24" godot --path . --resolution 1500x1400 \
##   --script res://tools/design_shots.gd -- --runner=retratos_gerados_runner --out=/tmp/rg [--ref=DIR] [--seed=N] [--fem]
## Grava `retratos_gerados.png` em `--out`. `--medidas` imprime, para cada retrato (64, 112 e 220), o alto da
## cabeça, a linha dos olhos, o queixo e a largura do rosto em frações do quadro.

var out_dir := "/tmp/rg"
var prefix := ""
const TILE := 106
const CARD := 220
const CUT := 300
const COLS := 6


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	_run()


func _pick(w: GameWorld, fem: bool) -> Array:
	var out: Array = []
	var seen := {}
	var pool: Array = w.fighters.values()
	pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	for f: Fighter in pool:
		if out.size() >= COLS:
			break
		if not f.is_pro() or f.retired or f.is_female() != fem or RealPhotos.has_photo(f, w):
			continue
		# Variedade: um por etnia e país até completar.
		var tag := "%d/%s" % [f.eth, f.nation]
		if seen.has(tag) and seen.size() < 4:
			continue
		seen[tag] = true
		out.append(f)
	return out


func _run() -> void:
	var seed := 2027
	var fem := false
	var ref_dir := ""
	var measure := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed = int(a.substr(7))
		elif a == "--fem":
			fem = true
		elif a.begins_with("--ref="):
			ref_dir = a.substr(6)
		elif a == "--medidas":
			measure = true
	var w := WorldGenerator.generate(seed)
	GameManager.world = w
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await _frames(3)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color("#F3F3F3")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	var picks := _pick(w, fem)
	var specs: Array = []
	for f: Fighter in picks:
		var spec := Portraits.spec_of(w, f)
		spec.erase("photo_path")
		spec.erase("photo")
		# A pose de estúdio do elenco do UFC (o lugar onde o gerado fica ao lado das fotos).
		spec["studio"] = true
		spec.look = (spec.look as Dictionary).duplicate()
		spec.look["studio_pose"] = true
		specs.append(spec)
	var y := 12.0
	if ref_dir != "":
		var x := 12.0
		var files := DirAccess.get_files_at(ref_dir)
		files.sort()
		for fn: String in files:
			if not fn.ends_with(".png"):
				continue
			var img := Image.load_from_file(ref_dir.path_join(fn))
			if img == null or img.is_empty():
				continue
			var tr := TextureRect.new()
			tr.texture = ImageTexture.create_from_image(img)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.position = Vector2(x, y)
			tr.size = Vector2(TILE, TILE)
			root.add_child(tr)
			x += TILE + 10
		y += TILE + 14
	var all: Array = []
	# Linha de lista, no fundo escuro dos cards de cinturão.
	var x2 := 12.0
	for spec: Dictionary in specs:
		var p := Portrait.new()
		p.tone = Color("#26262A")
		p.position = Vector2(x2, y)
		p.size = Vector2(TILE, TILE)
		root.add_child(p)
		p.setup(spec, TILE)
		all.append(p)
		x2 += TILE + 10
	y += TILE + 14
	# Cartão e ficha.
	x2 = 12.0
	for spec: Dictionary in specs:
		var p := Portrait.new()
		p.position = Vector2(x2, y)
		p.size = Vector2(CARD, CARD)
		root.add_child(p)
		p.setup(spec, CARD)
		all.append(p)
		x2 += CARD + 10
	y += CARD + 14
	# Recorte do topo da ficha, sobre o vermelho do cabeçalho.
	var band := ColorRect.new()
	band.color = Color("#5A0A0E")
	band.position = Vector2(0, y - 6)
	band.size = Vector2(4000, CUT + 12)
	root.add_child(band)
	x2 = 12.0
	for k in mini(specs.size(), 4):
		var p := Portrait.new()
		p.cutout = true
		p.zoom = 1.25
		p.position = Vector2(x2, y)
		p.size = Vector2(CUT, CUT)
		root.add_child(p)
		p.setup(specs[k], CUT)
		all.append(p)
		x2 += CUT + 10
	y += CUT + 12
	var t0 := Time.get_ticks_msec()
	while Portraits.pending() > 0 and Time.get_ticks_msec() - t0 < 120000:
		await _frames(2)
	await _frames(6)
	if measure:
		for spec: Dictionary in specs:
			for logical: int in [64, 112, 220]:
				var v: PortraitView = Portraits._view(spec, logical)
				print("medidas %d %d %s" % [int(spec.seed), logical, JSON.stringify(v.head_metrics())])
				v.free()
	var img := get_tree().root.get_texture().get_image()
	var wpx := mini(img.get_width(), int(12 + COLS * (CARD + 10)))
	var hpx := mini(img.get_height(), int(y + 4))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var path := out_dir.path_join(prefix + "retratos_gerados.png")
	img.get_region(Rect2i(0, 0, wpx, hpx)).save_png(path)
	print("ok ", path, " ", picks.size(), " atletas")
	get_tree().quit()
