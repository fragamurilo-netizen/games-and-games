extends SceneTree
## godot --headless --script res://tools/studio_identity_probe.gd
## Traço, pigmento, persistência e lateralidade independentes da GPU.
const PrintMap := preload("res://scripts/ui/fight2d/kit_print.gd")
var checks := 0
var fails := 0


func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 8:
			push_error(label)


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var fabrics := {}
	for pattern in Wardrobe.PRINTS.size():
		var previous := 0
		for width: float in [0.65,1.0,1.82]:
			var img := PrintMap.mask(pattern,width)
			verify(img.has_mipmaps(),"Filtragem dos painéis")
			var samples := img.get_data()
			var sum := 0
			for i in PrintMap.SIZE*PrintMap.SIZE:
				sum += samples[i]
			verify(sum>previous if pattern else sum==0,"Largura do traço " + Wardrobe.PRINTS[pattern])
			previous = sum
			if pattern:
				var code := hash(samples)
				verify(not fabrics.has(code),"Painéis repetidos")
				fabrics[code] = true
	var motifs := {}
	var designs := {}
	for i in 768:
		var f := Fighter.new()
		f.sex = "m" if i%2 else "f"
		f.look = {"tt":1+i%3}
		f.face_seed = 731+1297*i
		f.vida = {"rep":{"treino":true}}
		var age := 19 + i%24
		InkStudio.design(f,age)
		if not f.look.has("ink"):
			continue
		var saved := f.look.duplicate(true)
		var copy := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
		verify(InkStudio.clean(copy.look.ink)==saved.ink,"Recarga de tatuagem")
		InkStudio.design(f,age+4)
		verify(saved == f.look,"Regerou tinta existente")
		designs[hash(saved.ink)] = true
		for key: String in saved.ink:
			var m := String(saved.ink[key].m)
			verify(m in InkStudio.available(key.get_slice("_",0)),"Região inválida")
			motifs[m] = true
	verify(motifs.size()>=40 and designs.size()>370,"Diversidade de desenhos")
	var rig := Rig2D.new()
	for side: float in [1.0,-1.0]:
		rig.dir = side
		verify(rig._ink_side(true) == -side and rig._ink_side(false) == side,"Lado da câmera")
		var img := Image.create(64,64,false,Image.FORMAT_RGB8)
		img.fill(Color.WHITE)
		var hue := Color(0.7,0.11,0.15,0.65)
		RigInk.paint_triangle(img,0,Vector2(-17,0),Vector2(46,7),Vector2(0,80),hue,hue,hue,false)
		var pixel := img.get_pixel(10,10)
		verify(pixel.g < pixel.r and img.get_pixel(63,63)==Color.WHITE, "Cor e limite da tinta")
	print("Identidade • ",checks," verificações, ",motifs.size()," motivos, ",designs.size()," composições, ",fabrics.size()," estampas com espessura e 3 lisas, ",fails," falhas")
	quit(int(fails>0))
