extends "res://tools/photo_reference_shots_runner.gd"
## godot --path . --script res://tools/design_shots.gd -- --runner=real_photo_gallery_runner --out=DIR
## As miniaturas vêm do renderizador do jogo, com atletas fictícios.
const G := preload("res://scripts/generation/real_photo_gallery.gd")
var _errors := 0


func _check(ok: bool, report: String) -> void:
	if not ok:
		_errors += 1
		push_error(report)


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	var w := Sample.scene_world()
	GameManager.world = w
	Tutorial.skip(w)
	var b: Bout = w.bouts.values()[0]
	var f := w.fighter(b.a)
	f.first = "Rafa"
	f.last = "Coral"
	var original := f.look.duplicate(true)
	var face := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	face.fill(Color.TEAL)
	var body := face
	var visual := DisplayServer.get_name() != "headless"
	if visual:
		await _source(w, f, false, out_dir + "/retrato.png")
		await _source(w, f, true, out_dir + "/corpo.png")
		face = Image.load_from_file(out_dir + "/retrato.png")
		body = Image.load_from_file(out_dir + "/corpo.png")
	UIManager.goto("settings")
	UIManager.push("photo_gallery")
	var page = UIManager.current()
	if page == null or not page.has_method("_applicable"):
		get_tree().quit(1)
		return
	page._name = "Rafa Coral"
	page._fighter = f
	_check(not page._applicable(), "Fictício não recebe foto da internet")
	f.vida["real"] = true
	page._items = [{"source":"ufc", "page":G.UFC + "rafa-coral", "credit":"UFC", "kind":"portrait", "caption":""}, {"source":"ufc", "page":G.UFC + "rafa-coral", "credit":"UFC", "kind":"body", "caption":""}]
	page.refresh()
	_check(page._panels.get_child_count() > 0, "Fotos ainda não carregadas")
	page._textures = {0:ImageTexture.create_from_image(face), 1:ImageTexture.create_from_image(body)}
	page.refresh()
	_check(page._applicable(), "Perfil autorizado")
	page._select(1)
	for i in 7:
		await get_tree().process_frame
	_check(page.scroll().get_h_scroll_bar().max_value - page.scroll().size.x <= 1, "Largura da galeria")
	if visual:
		await _shot("01-galeria")
	page._select(0)
	if visual:
		await _shot("02-retrato")
	page._preview(page._textures[0], page._items[0])
	if visual:
		await _shot("03-recorte")
	UIManager.close_modal()
	page._name = "Outra Pessoa"
	_check(not page._applicable(), "A busca livre não substitui outra pessoa")
	_check(f.look == original, "Galeria alterou a aparência")
	page._stop()
	UIManager.back()
	for i in 8:
		await get_tree().process_frame
	print("Galeria por nome · controles, prévia e cancelamento · %d falhas" % _errors)
	get_tree().quit(int(_errors > 0))
