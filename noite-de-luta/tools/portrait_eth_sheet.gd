extends SceneTree
## Retratos por população (uma fileira por etnia), gerados como no jogo (país, cultura, físico e
## visual do lutador), no tamanho do cache maior (220 lógicos) e com a revelação de foto. Serve para
## conferir se cada população lê como gente de lá e se os rostos variam dentro dela.
## xvfb-run -a -s "-screen 0 3000x3000x24" godot --path . --resolution 2800x2800 --script res://tools/portrait_eth_sheet.gd -- --out=/tmp/eth.png
## Opções:
##   --eth=0,7,8        etnias (índices de FaceGen, padrão: todas as 22)
##   --n=6              retratos por fileira; --cell=220 lado de cada um na imagem; --logical=220
##   --seed=N           sorteio do mundo; --fem (lutadoras); --raw (sem a revelação de foto)
##   --bust             recorte de busto como nos cards (sem fundo, corte mais fechado e base sumindo)
##   --light            fundo claro dos menus (o padrão é o escuro das noites)
##   --time             mede quanto leva para montar cada retrato (64, 112 e 220 lógicos)

const ETH_KEYS := ["nor", "eur", "med", "arb", "lat", "and", "mix", "afr", "eas", "sas", "hae", "pac", "sea", "slv", "bal",
	"cel", "cau", "naf", "cas", "nil", "mel", "sah"]


func _initialize() -> void:
	var out := "/tmp/retratos_etnias.png"
	var eths: Array = []
	var n := 6
	var cell := 220
	var logical := 220
	var seed := 5150
	var fem := false
	var raw := false
	var bust := false
	var light := false
	var timing := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--eth="):
			for s in a.substr(6).split(","):
				eths.append(int(s))
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--cell="):
			cell = int(a.substr(7))
		elif a.begins_with("--logical="):
			logical = int(a.substr(10))
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
		elif a == "--fem":
			fem = true
		elif a == "--raw":
			raw = true
		elif a == "--bust":
			bust = true
		elif a == "--light":
			light = true
		elif a == "--time":
			timing = true
	if eths.is_empty():
		for i in FaceGen.ETH_COUNT:
			eths.append(i)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	# Lutadores de todos os países do MMA, separados pela etnia que saiu no sorteio
	var w := GameWorld.new()
	w.rng.seed = seed
	var divs := ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120"] if not fem else ["F52", "F57", "F61", "F66"]
	var by_eth := {}
	var nations: Array = DataDB.mma()["nations"].keys()
	var want := {}
	for e in eths:
		want[int(e)] = true
	for round_i in 30:
		for nat: String in nations:
			var f := FighterGenerator.make(w, divs[w.rng.randi_range(0, divs.size() - 1)], w.rng.randf_range(55.0, 82.0), 0, false, nat)
			if not want.has(f.eth):
				continue
			if not by_eth.has(f.eth):
				by_eth[f.eth] = []
			var lst: Array = by_eth[f.eth]
			if lst.size() < n:
				lst.append(f)
		var full := true
		for e in eths:
			if (by_eth.get(int(e), []) as Array).size() < n:
				full = false
		if full:
			break
	var bg := ColorRect.new()
	bg.color = Color("#EFEFEF") if light else Color("#15161A")
	bg.size = Vector2(9000, 9000)
	root.add_child(bg)
	var lh := 16
	var row := 0
	var labels: Array = []
	var times := [0.0, 0.0, 0.0]
	var counted := 0
	for e in eths:
		var lst: Array = by_eth.get(int(e), [])
		for k in lst.size():
			var f: Fighter = lst[k]
			var age := w.age_of(f)
			var pos := Vector2(4 + k * (cell + 4), 4 + row * (cell + lh + 4))
			var kit := Wardrobe.fight_kit(w, f)
			var v := PortraitView.new()
			v.stage = false
			v.gear_trim = kit.trim
			v.gear_color = kit.color
			v.size = Vector2(logical, logical)
			v.set_face(f.face_seed, f.eth, age, f.look)
			if timing:
				var sizes := [64, 112, 220]
				for si in 3:
					var tv := PortraitView.new()
					tv.stage = false
					tv.size = Vector2(sizes[si], sizes[si])
					tv.set_face(f.face_seed, f.eth, age, f.look)
					var t0 := Time.get_ticks_usec()
					tv.build_layers()
					times[si] += float(Time.get_ticks_usec() - t0) / 1000.0
					tv.free()
				counted += 1
			if bust:
				# Como o Portrait de recorte (zoom 1,3): corta os lados e a barriga, a base some
				var holder := Control.new()
				holder.position = pos
				holder.size = Vector2(cell, cell)
				holder.clip_contents = true
				root.add_child(holder)
				var zoom := 1.3
				v.scale = Vector2.ONE * (float(cell) / logical) * zoom
				v.position = Vector2(-cell * (zoom - 1.0) * 0.5, -cell * 0.04 * zoom)
				holder.add_child(v)
				var fade := ColorRect.new()
				fade.size = Vector2(cell, cell * 0.2)
				fade.position = Vector2(0, cell * 0.8)
				var m := ShaderMaterial.new()
				var sh := Shader.new()
				sh.code = "shader_type canvas_item; uniform vec4 bg : source_color; void fragment(){ COLOR = vec4(bg.rgb, smoothstep(0.0, 1.0, UV.y)); }"
				m.shader = sh
				m.set_shader_parameter(&"bg", bg.color)
				fade.material = m
				holder.add_child(fade)
			else:
				v.scale = Vector2.ONE * (float(cell) / logical)
				v.position = pos
				root.add_child(v)
			var ff := FaceGen.features(f.face_seed, f.eth, age, f.look)
			labels.append([pos, "%s %s %d · %s" % [ETH_KEYS[int(e)], f.nation, age, f.short_name()]])
		row += 1
	if not raw:
		root.add_child(load("res://scripts/autoload/portraits.gd").photo_grade(512, Vector2(9000, 9000)))
	for it: Array in labels:
		var l := Label.new()
		l.text = it[1]
		l.position = (it[0] as Vector2) + Vector2(0, cell)
		l.size = Vector2(cell, lh)
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_color", Color("#222222") if light else Color("#D8D8D8"))
		l.clip_text = true
		root.add_child(l)
	for i in 3:
		await process_frame
	if timing and counted > 0:
		print("montagem média (ms): 64=%.0f 112=%.0f 220=%.0f em %d rostos" % [times[0] / counted, times[1] / counted, times[2] / counted, counted])
	var img := root.get_texture().get_image()
	var w2 := mini(img.get_width(), 4 + n * (cell + 4))
	var h2 := mini(img.get_height(), 4 + row * (cell + lh + 4))
	img.get_region(Rect2i(0, 0, w2, h2)).save_png(out)
	print("ok ", out)
	quit()
