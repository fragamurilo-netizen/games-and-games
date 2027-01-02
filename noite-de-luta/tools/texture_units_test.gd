extends SceneTree
## Placa de celular lê 16 texturas por ponto. O motor guarda as últimas para ele (reflexo, sombra do sol, sombra dos
## refletores e tela) e o material só pode usar as 12 primeiras; passou disso, duas texturas caem na mesma unidade e a
## peça sai preta ou some. A pele tinha 15 até a 4.62. Como ver na tela: tools/unidades_gl.c.
## godot --headless --path . --script res://tools/texture_units_test.gd
const LIMIT := 12
const DIRS := ["res://scripts", "res://assets"]


func _initialize() -> void:
	var bad := 0
	var seen := 0
	var most := ["", 0]
	for dir: String in DIRS:
		for path in _shaders(dir):
			var sh: Shader = load(path)
			if sh == null or sh.get_mode() != Shader.MODE_SPATIAL:
				continue
			var n := 0
			for u in sh.get_shader_uniform_list():
				if int(u.type) == TYPE_OBJECT:
					n += 1
			seen += 1
			if n > most[1]:
				most = [path.get_file(), n]
			if n > LIMIT:
				bad += 1
				print("FALHOU ", path, ": ", n, " texturas, o limite é ", LIMIT)
	print("TEXTURAS %d materiais, o maior é %s com %d" % [seen, most[0], most[1]])
	print("TEXTURAS OK" if bad == 0 and seen > 5 else "TEXTURAS FALHOU")
	quit(0 if bad == 0 and seen > 5 else 1)


func _shaders(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_shaders(dir.path_join(d)))
	return out
