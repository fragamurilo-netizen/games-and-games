extends Node
## Exercita as telas do portal com o renderer real e sem gravar a carreira.
## godot --resolution 450x900 -s res://tools/design_shots.gd -- --runner=combate_portal_runner --out=/tmp/portal [--ensaio|--legado]

const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const SAVE := "res://tests/saves/4.3.0-empresario-26sem.json.gz"
var out_dir := "user://portal"
var errors := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(label: String) -> void:
	await _frames(7)
	for i in 500:
		if Portraits.pending() == 0:
			break
		await get_tree().process_frame
	await _frames(4)
	await RenderingServer.frame_post_draw
	var sc := UIManager.current()
	var sz := sc.content().size
	print("TELA ", label, " ", sz, " / ", sc.size, " fila ", Portraits.pending())
	_check(sz.x <= sc.size.x + 1.0, "Estouro em " + label)
	_check(Portraits.pending() == 0, "Fila de retratos em " + label)
	var image := get_tree().root.get_texture().get_image()
	_check(image.save_png(out_dir.path_join(label + ".png")) == OK, "Gravar " + label)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var legacy := args.has("--legado")
	var essay := args.has("--ensaio")
	AppSettings.load_settings()
	AppSettings.intro = false
	AppSettings.reduce_motion = true
	AppSettings.music = false
	AppSettings.sound = false
	AppSettings.portrait_style = "realista"
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(7)
	var w: GameWorld
	if legacy or essay:
		var bytes := FileAccess.get_file_as_bytes(SAVE).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var decoded := GameManager.decode(bytes)
		var raw: Dictionary = JSON.parse_string(bytes.get_string_from_utf8()) if decoded.is_empty() else decoded.data
		w = GameWorld.from_dict(raw)
	else:
		w = Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 400000., 2027)
	w.tut.merge({"on":false, "skipped":true, "tips_on":false}, true)
	w.pops.clear()
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames(5)
	Combate.ensure(w)
	var arts: Array = Combate.latest(w).a
	for it: Dictionary in arts:
		print("PAUTA ", it.k, " ", it.t, "  ", it.f)
	var state := w.rng.state
	var archive := JSON.stringify(w.site)
	UIManager.push("combate")
	await _shot("01-capa")
	_check(_hits().size() >= arts.size(), "A capa abre cada matéria")
	UIManager.current().scroll().scroll_vertical = 900
	await _shot("02-capa-baixo")
	var n := 3
	for k in ["noticias", "redes", "listas"]:
		UIManager.current().call("_go", k)
		await _shot("0%d-%s" % [n, k])
		n += 1
	# Os endereços de antes ainda abrem a parte certa.
	for k in ["entrevistas", "materias", "bastidores", "p4p", "promessas", "aposentados"]:
		UIManager.replace("combate", {"tab": k})
		await _frames(6)
		_check(UIManager.current().content().get_child_count() > 1, "Endereço antigo: " + k)
	if essay:
		UIManager.replace("combate", {"tab": "noticias"})
		await _frames(6)
		# Procura quem está na manchete, sem acento e em minúsculas.
		var star := w.fighter(int(arts[0].f[0]))
		await _search(Sections.search_key(star.last if star.last != "" else star.first))
		await _shot("16-busca")
		var hits := _hits()
		_check(not hits.is_empty(), "Busca de matéria pelo nome")
		if not hits.is_empty():
			hits[0].pressed.emit()
			await _shot("17-achada")
			_check(not UIManager.current().get("_art").is_empty(), "Abrir matéria da busca")
			UIManager.back()
		await _search("zzzz")
		_check(_hits().is_empty(), "Busca sem resultado fica vazia")
	UIManager.replace("combate", {"tab": "fotos"})
	await _shot("07-fotos")
	if essay:
		await _album(w, arts)
	UIManager.replace("combate")
	await _frames(6)
	for it: Dictionary in arts:
		if it.k == "entrevista":
			UIManager.push("combate", {"art":it})
			await _shot("08-leitura")
			UIManager.current().scroll().scroll_vertical = 770
			await _shot("09-texto")
			UIManager.back()
			break
	if legacy:
		for it: Dictionary in arts:
			if it.k in ["analise","raiox","resultado"] and it.has("bout"):
				UIManager.push("combate", {"art":it})
				await _frames(48)
				await _shot("10-analise")
				UIManager.back()
				break
	_check(state == w.rng.state and archive == JSON.stringify(w.site), "A consulta alterou o mundo")
	UIManager.goto("menu")
	await _frames(10)
	print("FINAL ", errors)
	get_tree().quit(int(errors > 0))


func _hits() -> Array[Node]:
	return UIManager.current().content().find_children("Tap", "Button", true, false)


func _search(q: String) -> void:
	var fields := UIManager.current().content().find_children("*", "LineEdit", true, false)
	_check(not fields.is_empty(), "Caixa de busca")
	if not fields.is_empty():
		fields[0].text = q
		fields[0].text_changed.emit(q)
		fields[0].text_submitted.emit(q)
		await _frames(4)


func _album(w: GameWorld, arts: Array) -> void:
	for i in 6:
		var f := w.fighter(int(arts[[0,1,2,3,2,1][i]].f[0]))
		UIManager.replace("combate", {"tab": "fotos", "fid": f.id, "scene": i})
		await _frames(5)
		if i == 3:
			await _shot("11-coletiva")
		var img := await Moment.render(Newspaper.picture.bind(w, f, i, 470))
		print("FOTO ", f.display_name(), " ", i, " ", img.get_size())
		_check(img.get_size() == Moment.SIZE, "Tamanho da foto")
		_check(img.save_png(out_dir.path_join("foto-%d.png" % i)) == OK, "Salvar foto")
	var poster := await Moment.render(Moment.combate_cover.bind(w), Moment.TALL)
	_check(poster.save_png(out_dir.path_join("capa.png")) == OK, "Salvar capa")
