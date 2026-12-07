extends SceneTree
## Referência isolada: não gera nem altera atletas do elenco.
## DISPLAY=:17 godot --resolution 1000x1000 --script res://tools/anatomy_reference.gd
var out := "imagens/1.15.0/referencia-anatomica.png"

func _initialize() -> void:
	call_deferred("run")

func label_at(text: String, position: Vector2, px := 17) -> void:
	var l := Label.new()
	l.text = text
	l.position = position
	l.add_theme_font_size_override("font_size",px)
	root.add_child(l)

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string("res://imagens/1.15.0/atletas.json"))
	var f := Fighter.from_dict(roster[1])
	f.height_cm = 178
	f.reach_cm = 180
	f.natural_kg = 77
	f.look["ms"] = 0.72
	f.look["bf"] = 0.15
	f.look["tt"] = 0
	f.look["kit_cut"] = 0
	VisualIdentity.sync(f)
	var features := FaceGen.features(f.face_seed,f.eth,w.age_of(f),f.look)
	var m := AthleteAnatomy.measure(features,f.height_cm,f.reach_cm)
	var bg := ColorRect.new()
	bg.color = Color("e8e8e2")
	bg.size = Vector2(1000,1000)
	root.add_child(bg)
	label_at("REFERÊNCIA ANATÔMICA · 178 cm · 77 kg · alcance 180 cm",Vector2(24,18),24)
	for x in [0,480]:
		var b := BodyView.new()
		b.position = Vector2(x+26,120)
		b.size = Vector2(440,820)
		b.set_fighter(w,f)
		b.ref_cm = 178
		b.modulate = Color("171b24") if x==0 else Color.WHITE
		root.add_child(b)
		if x==0:
			# Modulação preta conserva o contorno real, incluindo a pose e os pés.
			b.modulate = Color.BLACK
	var height := 820.0*0.97
	var unit := height/float(m.heads)
	var top := 120+820*0.985-height
	for i in 8:
		var line := ColorRect.new()
		line.color = Color(0.12,0.16,0.21,0.20)
		line.position = Vector2(34,top+i*unit)
		line.size = Vector2(890,1)
		root.add_child(line)
		label_at(str(i),Vector2(8,top+i*unit-9),15)
	label_at("SILHUETA",Vector2(165,84),21)
	label_at("MESMO ESQUELETO + VOLUMES",Vector2(530,84),21)
	label_at("%.2f cabeças · ombros %.2f · virilha %.2f · pescoço %.2f" % [m.heads,m.shoulder_span,m.crotch,m.neck],Vector2(55,952),20)
	for child in root.get_children():
		if child is Label:
			child.add_theme_color_override("font_color",Color("20252b"))
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	FileAccess.open("imagens/1.15.0/referencia-medidas.json",FileAccess.WRITE).store_string(JSON.stringify(m,"\t"))
	print("Referência isolada: ",out)
	quit()
