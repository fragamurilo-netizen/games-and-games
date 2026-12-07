extends SceneTree
## Inspeção ampliada do mesmo elenco: detalhes, miniaturas ou sete apresentações.
var directory := "build/visual-1.16"
var mode := "detalhes"
var roster_path := "res://imagens/1.16.0/visual/atletas.json"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			directory = arg.substr(6)
		if arg.begins_with("--mode="):
			mode = arg.substr(7)
		if arg.begins_with("--roster="):
			roster_path = arg.substr(9)
	call_deferred("_run")

func _label(canvas: Control, text: String, at: Vector2) -> void:
	var label := Label.new()
	label.position = at
	label.text = text
	label.add_theme_font_size_override("font_size",18)
	canvas.add_child(label)

func _run() -> void:
	OS.low_processor_usage_mode = false
	DirAccess.make_dir_recursive_absolute(directory)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string(roster_path))
	var canvas := Control.new()
	root.add_child(canvas)
	var bg := ColorRect.new()
	bg.color = Color("101116")
	bg.size = root.size
	canvas.add_child(bg)
	if mode=="revisao":
		# Um único par para revisão antes da galeria completa; identidades intactas.
		var sample := [0,6,24,19]
		for slot in sample.size():
			var f := Fighter.from_dict(roster[sample[slot]])
			var origin := Vector2((slot%2)*620,(slot/2)*680)
			_label(canvas,f.first+" "+f.last,origin+Vector2(10,8))
			var portrait := PortraitView.new()
			portrait.position = origin+Vector2(8,44)
			portrait.size = Vector2(360,360)
			var kit := Wardrobe.fight_kit(w,f)
			portrait.gear_color = kit.color
			portrait.gear_trim = kit.trim
			portrait.set_face(f.face_seed,f.eth,w.age_of(f),f.look)
			canvas.add_child(portrait)
			var body := BodyView.new()
			body.position = origin+Vector2(375,48)
			body.size = Vector2(240,610)
			body.set_fighter(w,f)
			body.ref_cm = 200
			canvas.add_child(body)
	elif mode=="roupas":
		# Extremos de massa nos dois sexos, sem alterar nenhuma medida do elenco.
		var sample := [0,6,20,24]
		for row in sample.size():
			for outfit in 7:
				var f := Fighter.from_dict(roster[sample[row]])
				f.look = f.look.duplicate(true)
				f.look.outfit = outfit
				f.look.kit_color = [2,1,3,4][row]
				var origin := Vector2(outfit*240,row*450)
				_label(canvas,f.short_name()+" · "+str(outfit),origin+Vector2(8,6))
				_label(canvas,I18n.t(Wardrobe.NAMES[outfit]),origin+Vector2(8,30))
				var body := BodyView.new()
				body.position = origin+Vector2(10,63)
				body.size = Vector2(220,380)
				body.set_fighter(w,f)
				body.ref_cm = 200
				canvas.add_child(body)
	else:
		var sample := [0,6,7,19,20,24,26,39]
		for slot in sample.size():
			var f := Fighter.from_dict(roster[sample[slot]])
			var origin := Vector2((slot%4)*440,(slot/4)*500)
			_label(canvas,f.short_name(),origin+Vector2(10,8))
			var sizes := [64,112,220] if mode=="miniaturas" else [420]
			var x := 0.0
			for side in sizes:
				var portrait := PortraitView.new()
				portrait.position = origin+Vector2(x+8,44)
				portrait.size = Vector2(side,side)
				var kit := Wardrobe.fight_kit(w,f)
				portrait.gear_color = kit.color
				portrait.gear_trim = kit.trim
				portrait.set_face(f.face_seed,f.eth,w.age_of(f),f.look)
				canvas.add_child(portrait)
				x += side+8
	for i in 5:
		await process_frame
	root.get_texture().get_image().save_png(directory+"/"+mode+".png")
	canvas.queue_free()
	await process_frame
	print("FOLHA ",mode," — ",directory)
	quit()
