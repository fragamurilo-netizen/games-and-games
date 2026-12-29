extends Node
## Entrada. Com `-- --tool=NOME` roda uma ferramenta de tools_jogo/; sem isso, abre o menu.

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tool="):
			var s: Script = load("res://testes/%s.gd" % a.get_slice("=", 1))
			var n: Node = s.new()
			add_child.call_deferred(n)
			return
	add_child(Jogo.new())
