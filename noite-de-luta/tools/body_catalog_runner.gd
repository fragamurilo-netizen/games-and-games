extends Node
## Catálogo de corpos do BodyBank, sem cabeça: todos, com a mesma pele e o mesmo
## uniforme, para conferir porte, recorte, máscaras e emendas de uma vez.
## godot -s res://tools/design_shots.gd -- --runner=body_catalog_runner --out=/tmp/corpos
const Bodies := preload("res://scripts/generation/body_bank.gd")
const TONES := ["edbfa2", "bd825c", "754531"]
const CELL := Vector2i(300, 400)
var out_dir := "/tmp/corpos"
var failures := 0


func _check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		push_error(text)


func _ready() -> void:
	_check(Bodies.ready(), "Banco de corpos")
	for fem in [false, true]:
		var ids := []
		for i in Bodies.bodies.size():
			var b: Dictionary = Bodies.bodies[i]
			if bool(b.fem) == fem:
				ids.append(i)
				_check(b.juntas.size() == 8 and float(b.un) > 100.0 and float(b.cos) > float(b.queixo[1]), "Medidas de " + String(b.id))
				_check(float(b.pescoco[3]) > float(b.pescoco[2]) and float(b.cintura[1]) > float(b.cintura[0]), "Pescoço e cintura de " + String(b.id))
		_check(ids.size() >= 12, "Poucos corpos")
		if DisplayServer.get_name() != "headless":
			await _sheet(ids, "corpos-%s.png" % ["f" if fem else "m"])
	print("Corpos · %d no banco, %d cinturões, %d falhas" % [Bodies.bodies.size(), Bodies.belts.size(), failures])
	get_tree().quit(int(failures > 0))


func _sheet(ids: Array, file: String) -> void:
	var columns := 9
	var vp := SubViewport.new()
	vp.size = Vector2i(columns, ceili(ids.size() / float(columns))) * CELL
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	for i in ids.size():
		var body := {"id": ids[i], "mirror": false, "shoulders": 1.0, "waist": 1.0, "tall": 1.0, "scale": 1.0}
		var b: Dictionary = Bodies.bodies[ids[i]]
		var textures := {}
		var pages := Bodies.pages(body, 512)
		for key: String in pages:
			_check(pages[key] != null, "Imagem de " + String(b.id))
			textures[key] = ImageTexture.create_from_image(pages[key])
		var tone := Color(TONES[i % 3])
		var look := {"pigment": Vector3(tone.r, tone.g, tone.b), "garment": Vector3(0.10, 0.22, 0.55), "trim": Vector3(0.9, 0.9, 0.9)}
		var cell := ColorRect.new()
		cell.position = Vector2(Vector2i(i % columns, i / columns) * CELL)
		cell.size = Vector2(CELL)
		var tall := 3.1
		var view := Rect2(-tall * 0.375, -0.12, tall * 0.75, tall)
		cell.material = Bodies.material(body, view, Bodies.neck_of(body), look, textures, null, Rect2())
		vp.add_child(cell)
		var label := Label.new()
		label.text = String(b.id)
		label.position = cell.position + Vector2(8, 4)
		vp.add_child(label)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_check(vp.get_texture().get_image().save_png(out_dir.path_join(file)) == OK, file)
	vp.queue_free()
