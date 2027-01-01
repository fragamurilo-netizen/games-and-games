extends Node
## Foto grande de um cinturão, do jeito que o estúdio tira para os menus.
##   --runner=cinturao_prova_runner --out=DIR --org="UFC" [--loja] [--jeito=frente|placa|ombro] [--larg=1800] [--tipo=duro|boxe0] [--vago] [--pc]

var out_dir := "user://cinturoes"


func _ready() -> void:
	var wide := 1800
	var orgs: PackedStringArray = ["UFC"]
	var mirror := false
	var want := {"shot": "frente", "info": {"name": "Silva", "division": "Peso médio", "nation": "BRA", "wins": 3}}
	for a in OS.get_cmdline_user_args():
		if a == "--loja":
			mirror = true
		elif a == "--vago":
			want.vacant = true
		elif a.begins_with("--org="):
			orgs = a.substr(6).split(",")
		elif a.begins_with("--larg="):
			wide = int(a.substr(7))
		elif a.begins_with("--jeito="):
			want.shot = a.substr(8)
		elif a.begins_with("--tipo="):
			want.kind = a.substr(7)
	want.px = wide
	RealWorld.activate(true, mirror)
	for org: String in orgs:
		var look := OrgLook.of(Promotions.ident_of_name(null, org + " 1"))
		var t0 := Time.get_ticks_msec()
		var tex := BeltStudio.photo(look, want)
		while tex == null and Time.get_ticks_msec() - t0 < 30000:
			await get_tree().process_frame
			tex = BeltStudio.photo(look, want)
		if tex == null:
			print("sem foto de ", org)
			continue
		var img := tex.get_image()
		img.clear_mipmaps()
		var back := Image.create(img.get_width(), img.get_height(), false, img.get_format())
		back.fill(Color("#17181C"))
		back.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		var to := out_dir.path_join("%s_%s%s.png" % [want.shot, org.to_snake_case(), "_loja" if mirror else ""])
		back.save_png(to)
		print(to, " ", back.get_size(), " ", Time.get_ticks_msec() - t0, " ms")
	get_tree().quit()
