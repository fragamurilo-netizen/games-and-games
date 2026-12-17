extends SceneTree
## Godot --headless --path . --script res://tools/ink_reference_probe.gd
## Somente imagens sintéticas em memória e um lutador fictício.
const Study := preload("res://scripts/generation/ink_reference.gd")
const FULL := Rect2(0,0,1,1)
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		push_error(note)
		failures += 1


func _draw_test(skin: Color, color: Color) -> Image:
	var img := Image.create(150,110,false,Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var px := skin.darkened(x*0.002)
			if (x >= 69 and x < 81 and y >= 24 and y < 92) or (y >= 39 and y < 49 and x >= 54 and x < 96):
				px *= color
			img.set_pixel(x,y,px)
	return img


func _check_crop(img: Image) -> void:
	var screen: Script = load("res://scripts/ui/screens/ink_reference_screen.gd")
	var crop: Control = screen.Crop.new()
	crop.set("source",ImageTexture.create_from_image(img))
	crop.size = Vector2(400,366)
	for i in 4:
		crop.set("region",Rect2(0.1,0.1,0.8,0.8))
		var box: Rect2 = crop.call("_window")
		var corner: Vector2 = crop.call("_corners",box)[i]
		crop.call("_press",corner)
		crop.call("_drag",corner.lerp(box.get_center(),0.4))
		crop.call("_release")
		var region: Rect2 = crop.get("region")
		_check(FULL.encloses(region) and region.size.is_equal_approx(Vector2(0.64,0.64)),"Arraste no canto %d" % i)
	var current: Rect2 = crop.call("_window")
	crop.call("_press",current.get_center())
	crop.call("_drag",Vector2(-500,-500))
	crop.call("_release")
	var moved: Rect2 = crop.get("region")
	_check(moved.position == Vector2.ZERO and moved.size.is_equal_approx(Vector2(0.64,0.64)),"Mover sem sair da imagem")
	crop.free()


func _run() -> void:
	var study := Study.new()
	var img := _draw_test(Color("#c59678"),InkArt.INK_MULT[0])
	var original := img.get_data()
	_check_crop(img)
	for data: PackedByteArray in [img.save_jpg_to_buffer(0.95),img.save_png_to_buffer(),img.save_webp_to_buffer(false),img.save_webp_to_buffer(true)]:
		var decoded := Study.decode(data)
		_check(decoded != null and decoded.get_size() == img.get_size(),"Formato compatível")
		_check(not Study.measure(decoded,FULL).is_empty(),"Traço preservado")
	var too_large := img.save_png_to_buffer()
	too_large[17] = 1
	_check(Study.decode(too_large) == null,"Recusa dimensões antes de descomprimir")
	_check(Study.decode(PackedByteArray([255,216])) == null,"Foto truncada")
	var empty := Image.create(128,128,false,Image.FORMAT_RGBA8)
	empty.fill(Color.TRANSPARENT)
	_check(Study.decode(empty.save_png_to_buffer()) == null,"Transparência")
	_check(Study.measure(img,Rect2(0.05,0.1,0.18,0.8)).is_empty(),"Ignorar o desenho fora do recorte")
	for skin: Color in [Color("#f7c4a5"),Color("#6f4836"),Color("#482e27")]:
		_check(Study.measure(_draw_test(skin,Color.WHITE),FULL,2).is_empty(),"Gradiente sem tinta")
		for pigment: int in [0,1,2,4,5]:
			var measured := Study.measure(_draw_test(skin,InkArt.INK_MULT[pigment]),FULL)
			_check(not measured.is_empty() and measured.spec.tone == pigment+1,"Cor relativa à pele %s • %d" % [skin,pigment])
	var pale := _draw_test(Color("#d9a474"),Color("#b2b2b2"))
	_check(Study.measure(pale,FULL,0).is_empty() and not Study.measure(pale,FULL,2).is_empty(),"Sensibilidade ajustável")
	var sample := Study.measure(img,FULL)
	_check(img.get_data() == original,"Análise preserva fonte")
	if sample.is_empty():
		_check(false,"Nenhum desenho")
		quit(1)
		return
	var mask: Image = sample.mask
	_check(mask.get_pixel(mask.get_width()/2,mask.get_height()/2).a > 0 and mask.get_pixel(2,2).a == 0,"Máscara localizada")
	var actor := Fighter.new()
	actor.face_seed = 931
	actor.look = {"ink":{"delt_l":{"m":"rose","size":0,"tone":2},"pec_l":{"m":"rose","size":0,"tone":3}}}
	var before := actor.look.duplicate(true)
	for zone: String in InkStudio.ZONES:
		var ranked := study.ranked(sample,zone,-1.0,931,27)
		_check(not ranked.is_empty() and ranked == study.ranked(sample,zone,-1.0,931,27),"Ordem estável em " + zone)
		_check(ranked.all(func(item: Dictionary): return item.m in InkStudio.available(zone)),"Catálogo de " + zone)
		if ranked.is_empty():
			continue
		var spec: Dictionary = sample.spec.merged(ranked[0])
		spec.path = "local.jpg"
		var result := Study.propose(actor.look.ink,zone,-1.0,spec,false)
		var key := InkStudio.slot(zone,-1.0)
		_check(result[key].m == ranked[0].m and not result[key].has("path") and not result[key].has("score"),"Somente ajustes")
		_check(result.delt_l == before.ink.delt_l and result == InkStudio.clean(result),"Preserva outro lado")
		if zone == "chest":
			_check(not result.has("pec_l"),"Área exclusiva")
			var patch := Study.propose(result,"sternum",1.0,{"m":"clock"},false)
			_check(not patch.has("chest") and patch.sternum.m == "clock","Retirar peito inteiro")
		if zone in InkStudio.COVERED:
			_check(Study.propose(before.ink,zone,1.0,spec,true) == before.ink,"Área coberta")
	_check(before == actor.look,"Atleta intacto antes da confirmação")
	actor.look.ink = Study.propose(actor.look.ink,"forearm",1.0,{"m":"moth","turn":0,"finish":2,"flip":true},true)
	var copy := Fighter.from_dict(actor.to_dict().duplicate(true))
	_check(copy.look.ink == actor.look.ink,"Persistência pelo formato do jogo")
	print("[tatuagem por foto] %d testes, %d falhas" % [checks,failures])
	quit(1 if failures else 0)
