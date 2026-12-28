extends Node
## Compara as miniaturas reais com a mesma ficha a 360 px, em pasta de dados de teste.
## godot --script res://tools/design_shots.gd -- --runner=portrait_clarity_runner --out=/tmp/retratos
const SIZES := [360, 216, 112, 72, 48]
const STEP := Vector2i(864, 376)
const SEEDS := [1, 9, 15, 6, 21, 29, 7, 8]
var out_dir := ""
var _errors := 0

func _check(ok: bool, msg: String) -> void:
	if not ok:
		_errors += 1
		push_error(msg)

func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(STEP.x * 2, STEP.y * 4)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("0d1117")
	bg.size = vp.size
	vp.add_child(bg)
	var views := []
	var positions := []
	var t0 := Time.get_ticks_msec()
	for i in SEEDS.size():
		var n: int = SEEDS[i]
		var f := Fighter.new()
		f.face_seed = 912753 + n * 119
		f.first = "Teste"
		f.last = str(i)
		f.sex = "f" if i % 2 == 1 else "m"
		f.eth = n % FaceGen.ETH_COUNT
		f.look = {"dna":VisualIdentity.genome(f.face_seed)}
		if f.is_female():
			f.look.fem = 1
		if i > 3:
			f.look.drawn_portrait = 1
		var spec := Portraits.spec_of(null, f, "realista")
		_check(bool(spec.get("procedural", false)) == (i <= 3), "Renderizador")
		var p := Vector2i((i % 2) * STEP.x + 8, (i / 2) * STEP.y)
		for px in SIZES:
			var view := Portrait.new().setup(spec, px)
			var pos := p + Vector2i(0, (STEP.y - px) / 2)
			positions.append(pos)
			view.position = pos
			view.size = Vector2(px, px)
			vp.add_child(view)
			views.append(view)
			p.x += px + 10
	while Portraits.pending() and Time.get_ticks_msec() - t0 < 90000:
		await get_tree().process_frame
	_check(Portraits.pending() == 0, "Fila de retratos pendente")
	for view: Portrait in views:
		_check(view._tex != null and not view._tex.has_meta(&"photograph"), "Retrato ausente")
	print("Fila de %d, %d criados, %d lidos, %d ms, memória de retratos %d" % [
		views.size(),Portraits.made,Portraits.loaded,Time.get_ticks_msec()-t0,Portraits._bytes])
	await get_tree().create_timer(0.32).timeout
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	_check(img.save_png(out_dir.path_join("escalas.png")) == OK, "Imagem da galeria")
	for p in [0,4]:
		for j in range(1, SIZES.size()):
			var n: int = SIZES[j]
			var error := 0.0
			var count := 0
			for i in range(p,p+4):
				var k := i * SIZES.size()
				var ref := img.get_region(Rect2i(positions[k], Vector2i.ONE * SIZES[0]))
				# Uma miniatura do estúdio usa um quadro mais fechado. A
				# referência é o mesmo pedaço do rosto em alta resolução.
				if p == 0:
					var inset := smoothstep(0.007, 0.018, 1.0/n)
					var crop := roundi(SIZES[0] * 0.202 * inset)
					ref = ref.get_region(Rect2i(crop/2, roundi(crop * 0.017), SIZES[0]-crop, SIZES[0]-crop))
				ref.resize(n, n, Image.INTERPOLATE_LANCZOS)
				var sample := img.get_region(Rect2i(positions[k+j], Vector2i.ONE * n))
				var low := 1.0
				var high := 0.0
				for y in range(roundi(n * 0.16),roundi(n * 0.84)):
					for x in range(roundi(n * 0.31),roundi(n * 0.69)):
						var a := ref.get_pixel(x,y).get_luminance()
						var b := sample.get_pixel(x,y).get_luminance()
						low = minf(low,b)
						high = maxf(high,b)
						error += absf(a-b)
						count += 1
				_check(high - low > 0.12, "Miniatura sem variação de luz")
			var mae := 255.0 * error/count
			_check(mae > 0.0 and mae < (5.5 if p == 0 else 10.0), "Luminância a %d px" % n)
			print("Diferença média de luminância %s a %d px = %.3f/255" % ["estúdio" if p == 0 else "desenho",n,mae])
	print("Retratos em cinco escalas, %d falhas" % _errors)
	get_tree().quit(0 if _errors == 0 else 1)
