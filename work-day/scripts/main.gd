extends Node
## Entrada do jogo. Sem argumentos, abre o escritório e começa o expediente. Com
## "-- --tool=NOME", roda a ferramenta tools/NOME.gd (testes, fotos) com os autoloads prontos:
##   godot --headless --path . -- --tool=check


func _ready() -> void:
	await ShaderWarmup.prepare(self)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tool="):
			var path := "res://tools/%s.gd" % a.substr(7)
			var s: Script = load(path)
			if s == null or not s.can_instantiate():
				push_error("ferramenta não encontrada ou com erro: " + path)
				get_tree().quit(2)
				return
			var n: Node = s.new()
			n.name = "Ferramenta"
			add_child(n)
			return
	var g: Node = (load("res://scripts/game.gd") as Script).new()
	g.name = "Jogo"
	add_child(g)
