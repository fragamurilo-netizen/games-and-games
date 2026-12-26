extends SceneTree
## Passa as fotos de uma pasta pelo caminho de gravação do retrato (o mesmo do aparelho) e salva
## os quadrados resultantes. Serve para comparar o recorte antes e depois de uma mudança.
##   godot --headless --path . -s tools/retrato_padrao_lote.gd -- <pasta de fotos> <pasta de saída>
## O prefixo do arquivo diz a fonte simulada (ufc_, pfl_, one_, espn_, wiki_, galeria_).

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var src: String = args[0]
	var dst: String = args[1]
	DirAccess.make_dir_recursive_absolute(dst)
	for name in DirAccess.get_files_at(src):
		var img := Image.load_from_file(src.path_join(name))
		if img == null or img.is_empty():
			continue
		var origin := name.get_slice("_", 0)
		var item := {}
		if origin in ["ufc", "pfl", "one", "espn", "sherdog", "fighthub", "wiki", "banco"]:
			item = {"source": origin, "credit": "teste", "page": ""}
		var key := name.get_basename()
		var err := RealPhotos.save_for("teste", key, img, Rect2i(), item)
		var path := RealPhotos.path_for("teste", key)
		var shown := RealPhotos.image_at(path, RealPhotos.SIDE)
		if err != "" or shown == null:
			print("falhou: ", name, " ", err)
			continue
		var out := shown.duplicate() as Image
		out.save_png(dst.path_join(key + ".png"))
		print("ok ", name)
	quit()
