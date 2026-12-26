extends SceneTree
## Corpo inteiro da ficha (BodyView) de atletas reais, um PNG transparente por atleta, para medir o
## desenho com a mesma régua das fotos (tools/modelagem/corpo_medidas.py).
## xvfb-run -a -s "-screen 0 2000x1100x24" godot --path . --resolution 1800x1000 \
##   --script res://tools/modelagem/corpo_desenho.gd -- --out=PASTA [--n=60 | --nomes=a,b]
func _initialize() -> void:
	var out := "/tmp/corpos"
	var n := 60
	var names := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--nomes="):
			names = a.substr(8).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var list: Array = []
	for f: Fighter in w.fighters.values():
		var key := RealPhotos.slug(f.first, f.last)
		if RealPhotos.eligible(f, w) and (key in names or (names.is_empty() and not RealPhotos.seen(key).is_empty())):
			list.append(f)
	if names.is_empty():
		var every := maxi(1, list.size() / n)
		var some: Array = []
		for i in range(0, list.size(), every):
			some.append(list[i])
		list = some
	for start in range(0, list.size(), 4):
		var pack: Array = []
		for k in mini(4, list.size() - start):
			var f: Fighter = list[start + k]
			var vp := SubViewport.new()
			vp.size = Vector2i(440, 1000)
			vp.transparent_bg = true
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			var bv := BodyView.new()
			bv.size = Vector2(440, 1000)
			bv.ref_cm = f.height_cm + 6
			bv.set_fighter(w, f)
			vp.add_child(bv)
			root.add_child(vp)
			pack.append([f, vp])
		for i in 5:
			await process_frame
		for p: Array in pack:
			p[1].get_texture().get_image().save_png(out.path_join(RealPhotos.slug(p[0].first, p[0].last) + "_l.png"))
			p[1].queue_free()
	print("corpos: ", list.size())
	quit()
