extends Node
const Edit := preload("res://scripts/systems/career_edit.gd")
## A foto baixada aparece sempre (4.22). Cobre os caminhos em que o retrato ficava em silhueta com o
## arquivo no aparelho: a tela que fecha antes de a foto abrir, o retrato particular que sumiu do
## aparelho, o atleta que mudou de nome na carreira e o arquivo que falha uma vez na leitura.
## Com XDG_DATA_HOME descartável (apaga as fotos salvas):
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=foto_salva_runner

var out_dir := "user://"
var fails := 0
var w: GameWorld


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _wait(cond: Callable, limit := 500) -> bool:
	for i in limit:
		if cond.call():
			return true
		await get_tree().process_frame
		OS.delay_msec(4)
	return cond.call()


func _picture() -> Image:
	var img := Image.create(200, 240, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(20, 240):
		for x in range(20, 180):
			var head := Vector2(x, y).distance_to(Vector2(100, 65)) < 40
			if head or (y > 115 and absf(x - 100) < 75):
				img.set_pixel(x, y, Color(0.62, 0.42, 0.32) if head else Color(0.12, 0.12, 0.14))
	return img


## O retrato do atleta como as telas pedem, já carregado.
func _shown(f: Fighter) -> Portrait:
	var p := Portrait.new().setup(Portraits.spec_of(w, f), 64)
	add_child(p)
	await _wait(func() -> bool: return p._real)
	return p


func _photo_on(f: Fighter) -> bool:
	var p: Portrait = await _shown(f)
	var good := p._tex != null and p._tex.has_meta(&"photograph")
	p.free()
	return good


func _ready() -> void:
	AppSettings.portrait_style = "realista"
	RealPhotos.remove_all()
	RealWorld.pending = true
	w = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var real: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return RealPhotos.eligible(f, w) and not f.retired)
	var img := _picture()
	await get_tree().process_frame

	# 1) A tela fecha antes de a foto abrir: o próximo a pedir recebe a foto, não a silhueta.
	var list: Array = real.slice(0, 8)
	for f: Fighter in list:
		RealPhotos.save_for(f.first, f.last, img)
	for f: Fighter in list:
		var p := Portrait.new().setup(Portraits.spec_of(w, f), 64)
		add_child(p)
		p.free()
	await _wait(func() -> bool: return Portraits._jobs.is_empty())
	var dark := 0
	for f: Fighter in list:
		if not await _photo_on(f):
			dark += 1
	_ok(dark == 0, "foto na tela depois de sair e voltar (%d de %d em silhueta)" % [dark, list.size()])

	# 2) O retrato particular da ficha não está neste aparelho (carreira trazida de outro): a foto
	# baixada pelo nome continua valendo.
	var moved: Fighter = real[1]
	moved.vida["portrait_key"] = "0123456789abcdef0123456789abcdef"
	_ok(RealPhotos.has_photo(moved, w) and await _photo_on(moved), "carreira de outro aparelho usa a foto baixada")
	moved.vida.erase("portrait_key")

	# 3) O nome mudou na carreira depois de baixar.
	var renamed: Fighter = real[2]
	var before := renamed.last
	var edit := Edit.begin(w, "fighter", renamed.id)
	edit.draft["last"] = "Novo Sobrenome"
	_ok(String(Edit.apply(w, edit).error) == "" and renamed.last == "Novo Sobrenome", "nome trocado no editor")
	_ok(RealPhotos.has_photo(renamed, w) and await _photo_on(renamed), "atleta renomeado mantém a foto (%s)" % before)

	# 4) Arquivo que não abre: silhueta agora, sem ficar guardada. Trocado o arquivo, a foto volta.
	var broken: Fighter = real[3]
	var path := RealPhotos.path_of(broken)
	var bytes := FileAccess.get_file_as_bytes(path)
	RealPhotos.trim_images()
	Portraits._mem.clear()
	var hole := FileAccess.open(path, FileAccess.WRITE)
	hole.store_string("arquivo pela metade")
	hole.close()
	_ok(not await _photo_on(broken), "arquivo estragado não vira foto")
	var back := FileAccess.open(path, FileAccess.WRITE)
	back.store_buffer(bytes)
	back.close()
	_ok(await _photo_on(broken), "a foto volta quando o arquivo abre")

	# 5) Todo atleta real da carreira que pode ter foto está na fila de "Baixar fotos".
	var queue := {}
	for row: Array in RealPhotos.wanted():
		queue[RealPhotos.slug(row[0], row[1])] = true
	var out: Array = []
	for f: Fighter in w.fighters.values():
		if RealPhotos.eligible(f, w) and f != renamed and not queue.has(RealPhotos.slug(f.first, f.last)):
			out.append(f.display_name())
	_ok(out.is_empty(), "atletas reais fora da fila de fotos: %d %s" % [out.size(), str(out.slice(0, 5))])

	print("foto_salva_runner: " + ("tudo certo" if fails == 0 else "%d falha(s)" % fails))
	RealPhotos.remove_all()
	get_tree().quit(1 if fails > 0 else 0)
