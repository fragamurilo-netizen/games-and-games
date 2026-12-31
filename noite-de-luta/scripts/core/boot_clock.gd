class_name BootClock
extends RefCounted
## Relógio da entrada no jogo: quanto tempo passou desde que o processo abriu até cada marco
## (primeiro quadro da abertura, scripts compilados, menu desenhado, telas compiladas).
## `godot --path . -- --sonda-entrada` (com tela) imprime os marcos e fecha o jogo.

static var marks: Array = []


static func mark(name: String) -> void:
	marks.append([name, Time.get_ticks_msec()])


static func probing() -> bool:
	return "--sonda-entrada" in OS.get_cmdline_user_args()


static func after_first_frame(node: Node) -> void:
	await RenderingServer.frame_post_draw
	mark("primeiro quadro do menu")
	_script(node)
	if not probing():
		return
	await UIManager.screens_ready()
	while UIManager._warm_state != 2:
		await node.get_tree().process_frame
	mark("telas compiladas")
	var all: Array = marks.duplicate()
	var boot := node.get_node_or_null(^"/root/Boot")
	if boot != null:
		all.append_array(boot.get("marks"))
	all.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) < int(b[1]))
	for m: Array in all:
		print("[entrada] %s: %d ms" % [m[0], m[1]])
	node.get_tree().quit()


## `-- --roteiro=NOME` roda `res://tools/NOME.gd` (um Node) dentro do jogo de verdade, depois de
## o menu aparecer: serve para provar o que só existe fora das ferramentas (a entrada, a cortina
## da luta, os avisos de espera). A pasta tools/ não vai no jogo exportado.
static func _script(node: Node) -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--roteiro="):
			var path := "res://tools/%s.gd" % a.substr(10)
			if ResourceLoader.exists(path):
				var n := Node.new()
				n.set_script(load(path))
				node.get_tree().root.add_child(n)
