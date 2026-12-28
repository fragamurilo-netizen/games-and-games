extends Node
## godot --script res://tools/design_shots.gd -- --runner=athlete_identity_sheet --out=/tmp/identidade
## Grave só em pasta de dados de teste. --prova roda sem imagens em headless.
## --recuperacao mostra os estágios por semana de uma lesão facial.
## --contextos registra as mudanças do mesmo atleta. --amostra limita a seis atletas.
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const Lineup := preload("res://scripts/ui/components/lineup_portrait.gd")
const DIVISIONS := ["F52","F57","F61","F66","M57","M61","M66","M70","M77","M84","M93","M120"]
const TILE := Vector2i(848, 320)
const BASE := Color("#192232")
var out_dir := "/tmp/identidade"
var world := GameWorld.new()
var failures := 0
var prints := [{},{},{},{}]
var cast := {}
var features := {}


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error(msg)


func _test(f: Fighter, code: int) -> void:
	var first := Portraits.spec_of(world, f, "realista")
	_check(first.get("procedural", false) and world.age_of(f) >= 18, "Fictício adulto %02d" % code)
	var recipe := Studio.recipe(first)
	cast[recipe.parts] = true
	var a_side := first.merged({"press_side":1})
	var b_side := first.merged({"press_side":-1})
	var posed := Studio.recipe(a_side)
	var rival := Studio.recipe(b_side)
	_check(recipe.parts == posed.parts and recipe.parts == rival.parts and posed.pose.x > 0 and rival.pose.x < 0, "Encarada")
	_check(Portraits.key_of(first,1) != Portraits.key_of(a_side,1) and Portraits.key_of(a_side,1) != Portraits.key_of(b_side,1), "Chaves de cartaz")
	var r := Rig2D.from_fighter(world, f, 1.0)
	if "--diagnostico" in OS.get_cmdline_user_args():
		print("Cabelo ", code, " estilo ",r.face.style," barba ",r.face.beard," malha ",recipe.whiskers, " capa ",recipe.cap, " buzz ",r.hair_shape.buzz," careca ",r.hair_shape.bald," tx ",r._hair_style.get("tx","")," stubble ",r._hair_style.has("stubble"))
	var model := Lineup.Studio._studio_rig(world, f)
	_check(r.face == model.face and r.skin == model.skin and r.hair_shape == model.hair_shape, "Pesagem %02d" % code)
	features[hash(VisualIdentity.signature(r.face))] = true
	var replay := Fighter.from_dict(f.to_dict().duplicate(true))
	replay.replay_look = RealPhotos.model_look(f, world).duplicate(true)
	replay.replay_kit = Wardrobe.fight_kit(world, f).duplicate(true)
	replay.look.hs = FaceGen.H_BALD if not r.bald else 3
	replay.replay_kit.color = Color("#A17ED5")
	var frozen := Rig2D.from_fighter(world, replay, 1.)
	_check(frozen.face == r.face and frozen.shorts == replay.replay_kit.color, "Visual histórico %02d" % code)
	for variant: String in ["save", "idade", "academia", "categoria", "cabelo", "recuperação"]:
		var other := Fighter.from_dict(f.to_dict().duplicate(true))
		match variant:
			"idade": other.birth_year -= 14
			"academia": other.team_id = 7
			"categoria":
				other.division = ("F57" if f.division == "F61" else "F61") if f.is_female() else ("M77" if f.division == "M70" else "M70")
				other.look.wt = DataDB.division(other.division).wt
				other.natural_kg += 3.5
				VisualIdentity.sync(other)
			"cabelo": other.look.hs = 0 if int(r.face.style) != 0 else 3
			"recuperação": other.injury = {"part":"rosto","w0":world.week,"weeks":2,"key":"corte"}
		var next := Studio.recipe(Portraits.spec_of(world, other, "realista"))
		var changed := Rig2D.from_fighter(world, other, 1.)
		_check(other.face_seed == f.face_seed and next.parts == recipe.parts and other.look.dna == f.look.dna, "%02d mudou a identidade em %s" % [code,variant])
		for key: String in ["tattoo", "tattoo_side", "tattoo_seed"]:
			_check(r.face[key] == changed.face[key], "%02d alterou %s em %s" % [code,key,variant])
		if variant == "idade":
			_check(recipe.marks.w != next.marks.w, "Faltou envelhecimento")
		elif variant == "recuperação":
			_check(recipe.healing != next.healing, "Faltou marca transitória")
		elif variant == "cabelo":
			_check(changed.face.style != r.face.style, "Cabelo %02d" % code)
		elif variant != "categoria":
			# A serialização arredonda o peso aos gramas. O arredondamento
			# de ponto flutuante não pode alterar um traço visível.
			for key in r.face:
				var a: Variant = r.face[key]
				var b: Variant = changed.face.get(key)
				var same: bool = a == b or (a is float and b is float and absf(a - b) < 1e-9)
				_check(same, "%02d mudou %s em %s" % [code, key, variant])


func _ready() -> void:
	world.rng.seed = 816257
	AppSettings.fight_quality = 2
	var fighters: Array[Fighter] = []
	for i in 24:
		var f := FighterGenerator.make(world, DIVISIONS[i % 12], 76.0, 21 + i * 7 % 17)
		_test(f,i+1)
		fighters.append(f)
	_check(features.size() == 24, "Traços repetidos")
	print("24 fichas, 6 variações cada. Combinações do estúdio %d, assinaturas %d, falhas %d" % [cast.size(),features.size(),failures])
	if "--recuperacao" in OS.get_cmdline_user_args():
		await _contexts(fighters, true)
	elif "--contextos" in OS.get_cmdline_user_args():
		await _contexts(fighters)
	elif not "--prova" in OS.get_cmdline_user_args():
		for page in (1 if "--amostra" in OS.get_cmdline_user_args() else 4):
			await _page(fighters, page)
		print("Amostras distintas em retrato, 2D, 3D e pesagem ", prints.map(func(samples): return samples.size()))
	print("Reconhecimento por pessoas pendente. Falhas ", failures)
	get_tree().quit(int(failures > 0))


func _row(panel: Control, r: Rig2D, i: int) -> void:
	var font := ThemeDB.fallback_font
	panel.draw_rect(Rect2(Vector2.ZERO, TILE - Vector2i(4,4)), BASE)
	panel.draw_string(font, Vector2(14,29), "%02d" % (i+1), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#F1C880"))
	for pair: Array in [[109,"RETRATO"],[360,"2D"],[551,"3D"],[745,"PESAGEM"]]:
		panel.draw_string(font, Vector2(pair[0]-58,28), pair[1], HORIZONTAL_ALIGNMENT_CENTER,116,14,Color("#9AAFC9"))
	r.draw(panel, 350, 302, 31.5)


func _page(fighters: Array[Fighter], page: int) -> void:
	var vp := SubViewport.new()
	vp.size = TILE * Vector2i(2,3)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var portraits: Array[Portrait] = []
	var panels: Array[Control] = []
	for k in 6:
		var i := 6 * page + k
		var f := fighters[i]
		var panel := Control.new()
		vp.add_child(panel)
		panels.append(panel)
		panel.size = TILE
		panel.position = Vector2(TILE * Vector2i(k % 2, k / 2))
		panel.draw.connect(_row.bind(panel, Rig2D.from_fighter(world, f, 1.), i))
		for width: int in [188,56]:
			var p := Portrait.new()
			p.position = Vector2(15,46) if width == 188 else Vector2(81,249)
			p.size = Vector2.ONE * width
			p.setup(Portraits.spec_of(world, f, "realista"), width)
			panel.add_child(p)
			portraits.append(p)
	for k in 6:
		for guard: bool in [true,false]:
			var art := Lineup.new()
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			panels[k].add_child(art)
			var h := fighters[6*page+k].height_cm * 1.36
			art.size = Vector2(h * Lineup.WIDTH, h)
			art.position = Vector2((551 if guard else 745) - art.size.x * 0.5, 309 - h)
			await art._render(world, fighters[6*page+k], 0, guard)
			_check(art.texture != null, "Imagem 3D ausente")
	var start := Time.get_ticks_msec()
	while Portraits.pending() and Time.get_ticks_msec() - start < 60000:
		await get_tree().process_frame
	for p: Portrait in portraits:
		_check(p._real and p._tex != null and p._tex != Portraits.SILHOUETTE, "Retrato ausente")
	await get_tree().create_timer(0.25).timeout
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	_check(img.save_png(out_dir.path_join("identidade-%d.png" % (page+1))) == OK, "Gravação")
	for panel in panels:
		var left := [81,226,460,655]
		for lane in 4:
			var crop := Rect2i(81,249,56,56) if lane == 0 else Rect2i(left[lane],40,214 if lane==1 else 180,270)
			crop.position += Vector2i(panel.position)
			var stamp := img.get_region(crop)
			stamp.resize(24,32,Image.INTERPOLATE_LANCZOS)
			stamp.convert(Image.FORMAT_L8)
			var digest := hash(stamp.get_data())
			_check(not prints[lane].has(digest), "Recorte repetido na coluna %d" % lane)
			prints[lane][digest] = true
	vp.queue_free()


func _contexts(fighters: Array[Fighter], recovery := false) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1512, 1032)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = BASE
	bg.size = vp.size
	vp.add_child(bg)
	var ids := [0,2,5,11]
	var titles := ["FICHA", "CANTO A", "CANTO B", "PÓS-LUTA", "CORTE", "+14 ANOS"]
	if recovery:
		titles = ["ANTES", "PÓS-LUTA", "1 SEMANA", "2 SEMANAS", "3 SEMANAS", "RECUPERADO"]
	bg.draw.connect(func():
		for i in titles.size():
			bg.draw_string(ThemeDB.fallback_font, Vector2(42+244*i,29),titles[i],HORIZONTAL_ALIGNMENT_CENTER,244,17,Color("#A9C0DA"))
		for i in ids.size():
			bg.draw_string(ThemeDB.fallback_font, Vector2(10,154+246*i),"%02d" % (ids[i]+1),HORIZONTAL_ALIGNMENT_LEFT,34,17,Color("#FFCE8A")))
	var views: Array[Portrait] = []
	for i in ids.size():
		for k in titles.size():
			var f := Fighter.from_dict(fighters[ids[i]].to_dict().duplicate(true))
			if recovery:
				world.week = maxi(0, k - 1)
				if k in [1,2,3,4]:
					f.injury = {"part":"rosto", "w0":0, "weeks":5-k, "key":["corte","nariz","orbita","corte"][i]}
			else:
				match k:
					3: f.injury = {"part":"rosto","w0":world.week,"weeks":2,"key":"corte"}
					4: f.look.hs = 0 if int(Rig2D.from_fighter(world, f, 1.).face.style) != 0 else 3
					5: f.birth_year -= 14
			var p := Portrait.new()
			p.cutout = not recovery and k in [1,2]
			p.flip = not recovery and k == 2
			p.position = Vector2(46 + k*244, 43 + i*246)
			p.size = Vector2.ONE * 236
			p.setup(Portraits.spec_of(world, f, "realista"), 236)
			bg.add_child(p)
			views.append(p)
	var start := Time.get_ticks_msec()
	while Portraits.pending() and Time.get_ticks_msec() - start < 60000:
		await get_tree().process_frame
	for p in views:
		_check(p._real and p._tex != null and p._tex != Portraits.SILHOUETTE, "Faltou uma foto de contexto")
	await get_tree().create_timer(0.30).timeout
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_check(vp.get_texture().get_image().save_png(out_dir.path_join("recuperacao.png" if recovery else "contextos.png")) == OK, "Gravação de contexto")
	vp.queue_free()
