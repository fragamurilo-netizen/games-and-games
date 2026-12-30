extends "res://tools/studio_portrait_runner.gd"
## Mesmo estúdio da ficha, em alta resolução e sem moldura. Verifica a
## continuidade no pescoço com a cabeça de frente e virada para cada corner.
## godot -s res://tools/design_shots.gd -- --runner=portrait_junction_runner --out=/tmp/juncao

const Pose := preload("res://scripts/ui/components/studio_pose.gd")
const DIVISIONS := ["M57", "M77", "M93", "M120", "F52", "F57", "F61", "F66"]
const SEEDS := [1, 7, 3, 15, 6, 9, 2, 7]
const SIDE := 512


func _ready() -> void:
	for side in [0, -1, 1]:
		await _junction(side)
	await _thumbnail()
	print("Verificações de mandíbula e pescoço, falhas %d" % failures)
	get_tree().quit(1 if failures else 0)


func _junction(side: int) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(4, 2) * SIDE
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var origins: Array[Vector2i] = []
	for i in DIVISIONS.size():
		var fem := i >= 4
		var f := _fixture(SEEDS[i], fem)
		f.division = DIVISIONS[i]
		var d := DataDB.division(f.division)
		f.look.wt = d.wt
		f.look.body_kg = float(d.limit_kg) + 4.0
		var spec := Portraits.spec_of(null, f, "realista")
		spec.press_side = side
		var params := Studio.recipe(spec)
		var mesh := Studio.mesh_of(params)
		var cast := hash([params.parts, params.whiskers, params.cap, params.body.id, mesh])
		print(f.division, " • giro ", side, " • identidade e malha ", cast)
		params["ink_mask"] = Studio.ink_for(params)
		params["mesh"] = mesh
		var head := Studio.draw_at(SIDE, params, Studio.load_pages(fem, params, SIDE))
		head.position = Vector2(i % 4, i / 4) * SIDE
		vp.add_child(head)
		var session := Pose.parameters(spec)
		_check(session.chin == params.chin and session.jaw == params.jaw and session.neck == params.neck, "Ensaio e ficha de " + f.division)
		var chin: Vector2 = params.chin
		var at := Vector2(0.5, Studio.FRAMING.y) + (chin - Vector2(0.5, 0.0)) * Studio.FRAMING.x
		origins.append(Vector2i(head.position + at * SIDE))
	await RenderingServer.frame_post_draw
	var frame := vp.get_texture().get_image()
	for i in origins.size():
		_check(_solid(frame, origins[i]), "Vão sob o maxilar de %s, giro %d" % [DIVISIONS[i], side])
	if side == 0:
		var matte := Image.create_empty(vp.size.x, vp.size.y, false, Image.FORMAT_RGBA8)
		matte.fill(Color("343e4a"))
		matte.blend_rect(frame, Rect2i(Vector2i.ZERO, vp.size), Vector2i.ZERO)
		_check(matte.save_png(out_dir.path_join("pescoco.png")) == OK, "Prancha")
	vp.queue_free()


func _solid(frame: Image, at: Vector2i) -> bool:
	var unit := SIDE * Studio.FRAMING.x
	var radius := roundi(0.112 * unit)
	for y in range(at.y - roundi(0.083 * unit), at.y + roundi(0.19 * unit)):
		for x in range(at.x - radius, at.x + radius):
			if frame.get_pixel(x, y).a < 0.93:
				return false
	return true


## Regressão do lote de 384 fichas. Esta combinação cria um triângulo
## estreito entre o nariz e o lábio. A textura original é opaca na região.
func _thumbnail() -> void:
	var f := _fixture(325, true)
	f.division = "F57"
	f.look.studio_cast = Studio.pack_parts(Vector4i(124, 26, 83, 33))
	var params := Studio.recipe(Portraits.spec_of(null, f, "realista"))
	var vp := SubViewport.new()
	vp.size = Vector2i(TILE, TILE)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	vp.add_child(Studio.draw_at(TILE, params, Studio.load_pages(true, params, TILE)))
	await RenderingServer.frame_post_draw
	_check(_continuous(vp.get_texture().get_image(), Vector2i.ZERO), "Transparência indevida na miniatura")
	vp.queue_free()
