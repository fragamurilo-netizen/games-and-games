extends SceneTree
## godot --headless --script res://tools/cor_transmissao_probe.gd
## Com janela mede também o resultado do shader em uma cartela de cores.
const Grade := preload("res://scripts/ui/fight2d/arena_grade.gd")
const Film := preload("res://scripts/ui/fight2d/broadcast_grade.gdshader")
var count := 0
var failed := 0


func _check(ok: bool, msg: String) -> void:
	count += 1
	if not ok:
		failed += 1
		if failed <= 6:
			push_error(msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var start := Time.get_ticks_usec()
	var atlas := Grade.atlas()
	print("Tabela %d³ · %.1f ms" % [Grade.SIZE,(Time.get_ticks_usec()-start)/1000.])
	_check(atlas == Grade.atlas(),"A tabela foi reconstruída")
	var previous := -1.
	for step in 257:
		var rgb := Grade.develop(Vector3.ONE*step/256.)
		var y := Grade.LUMA.dot(rgb)
		_check(y>previous,"Faixa de cinza invertida")
		_check(rgb[rgb.max_axis_index()]-rgb[rgb.min_axis_index()]<.033,"Cinza contaminado")
		previous = y
	var error := 0.
	for b in Grade.SIZE:
		for g in Grade.SIZE:
			for r in Grade.SIZE:
				var src := Vector3(r,g,b)/(Grade.SIZE-1.)
				var out := Grade.develop(src)
				var ref := src.dot(Grade.LUMA)
				var l := out.dot(Grade.LUMA)
				error = maxf(error,absf(l-Grade.develop(Vector3.ONE*ref).dot(Grade.LUMA)))
				_check(out.is_finite() and out[out.min_axis_index()]>=0. and out[out.max_axis_index()]<=1.,"Canal fora da gama")
				if src.x>src.y+.06 and src.y>src.z+.04:
					_check(out.x>out.y and out.y>out.z,"Inversão de cor em tons de pele")
	_check(error<.002,"Matiz mudou demais a exposição")
	print("Erro máximo na luminância para cores de mesmo valor %.5f" % error)
	for c: Vector3 in [Vector3(.83,.06,.13),Vector3(.09,.32,.94)]:
		var out := Grade.develop(c)
		_check(out.max_axis_index()==c.max_axis_index() and out[out.max_axis_index()]>.75,"Canto perdeu a identificação")
	var last := -1.
	for hz in [30,60,120]:
		var grade := Grade.new()
		var mat := ShaderMaterial.new()
		mat.shader = Film
		grade.bind(mat)
		grade.step(mat,"entrada",false,.0,true,0.)
		_check(grade._look==Vector3.RIGHT,"Entrada sem compensação")
		for frame in hz/2:
			grade.step(mat,"luta",false,1.,false,1./hz)
		if last>=0.:
			_check(absf(last-grade._look.x)<.0001,"Mudança de câmera depende da frequência")
		last = grade._look.x
		_check(last>0. and last<.08,"Íris não convergiu")
		grade.step(mat,"luta",true,0.,true,.01)
		_check(grade._look==Vector3.BACK,"Corte para reprise")
		grade.step(mat,"luta",false,0.,false,0.)
		_check(grade._look==Vector3.BACK,"Imagem mudou durante a pausa")
	if DisplayServer.get_name()!="headless":
		await _chart()
	print("Cor de transmissão · %d verificações · %d falhas" % [count,failed])
	quit(int(failed>0))


func _chart() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var mat := ShaderMaterial.new()
	mat.shader = Film
	Grade.new().bind(mat)
	mat.set_shader_parameter(&"vignette",0.)
	var rect := TextureRect.new()
	root.add_child(rect)
	rect.size = Vector2(512,256)
	rect.material = mat
	var pattern := Image.create(512,256,false,Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 459
	for i in 128:
		pattern.fill_rect(Rect2i(i%16*32,i/16*32,32,32),Color(rng.randf(),rng.randf(),rng.randf()))
	rect.texture = ImageTexture.create_from_image(pattern)
	await process_frame
	await RenderingServer.frame_post_draw
	var signal_img := root.get_texture().get_image()
	var max_error := 0.
	for i in 128:
		var pixel := Vector2i(i%16*32+16,i/16*32+16)
		var c := pattern.get_pixelv(pixel)
		var ref := Grade.develop(Vector3(c.r,c.g,c.b))
		var read := signal_img.get_pixelv(pixel)
		var delta := (ref-Vector3(read.r,read.g,read.b)).abs()
		max_error = maxf(max_error,delta[delta.max_axis_index()])
		_check(delta[delta.max_axis_index()]<.021,"Cartela com desvio maior que 2,1%")
	print("Cartela na tela · 128 amostras · desvio máximo %.5f" % max_error)
	rect.free()
