extends Node
## Compila todos os scripts e shaders e mostra os erros.
func _ready() -> void:
	var bad := 0
	var n := 0
	for d in ["res://scripts/core", "res://scripts/athlete", "res://scripts/venue", "res://scripts/sports", "res://tools"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				var s: Script = load(d + "/" + f)
				if s == null or not s.can_instantiate():
					print("ERRO ", f)
					bad += 1
	print("%d scripts, %d com erro" % [n, bad])
	get_tree().quit(1 if bad else 0)
