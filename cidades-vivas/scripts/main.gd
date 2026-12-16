extends Node
## Entrada do jogo. Sem argumentos, monta a cidade e começa a partida. Com "-- --tool=NOME", roda
## a ferramenta tools/NOME.gd (testes, sondas, fotos) já com os autoloads carregados:
##   godot --headless --path . -- --tool=check


func _ready() -> void:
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
	var game_scene: Script = load("res://scripts/game_root.gd")
	var g: Node = game_scene.new()
	g.name = "Jogo"
	add_child(g)
