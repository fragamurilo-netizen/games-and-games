extends Node
## Abre todos os scripts, shaders e dados do reality e diz o que não compila: -- --tool=reality/check
## Cada script é lido uma vez com o motor de verdade; o primeiro erro de cada um sai no log do Godot.

var bad: Array = []
var n := 0


func _ready() -> void:
	for d: String in ["res://scripts/reality", "res://tools/reality", "res://data/reality", "res://assets/shaders"]:
		_walk(d)
	print("conferidos %d arquivos, %d com problema" % [n, bad.size()])
	for b: String in bad:
		print("FALHA ", b)
	get_tree().quit(1 if bad.size() else 0)


func _walk(d: String) -> void:
	for f: String in DirAccess.get_files_at(d):
		var p := d + "/" + f
		match f.get_extension():
			"gd":
				n += 1
				var s: Script = load(p)
				if s == null or not s.can_instantiate():
					bad.append(p)
			"json":
				n += 1
				var j := JSON.new()
				if j.parse(FileAccess.get_file_as_string(p)) != OK:
					bad.append("%s linha %d: %s" % [p, j.get_error_line(), j.get_error_message()])
			"gdshader":
				n += 1
				var sh: Shader = load(p)
				if sh == null or sh.get_shader_uniform_list().is_empty() and _has_uniform(sh.code):
					bad.append(p)
	for s: String in DirAccess.get_directories_at(d):
		_walk(d + "/" + s)


func _has_uniform(code: String) -> bool:
	## Textura de tela e de profundidade não entra na lista do motor, então não conta.
	for l: String in code.split("\n"):
		if l.begins_with("uniform ") and not l.contains("hint_screen") and not l.contains("hint_depth"):
			return true
	return false
