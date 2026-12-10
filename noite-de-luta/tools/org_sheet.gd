extends SceneTree
## Folha dos emblemas das organizações (1.54): os circuitos, o Contender, a LGC, a versão de uma
## cor (lona) e as molduras de liga das séries regionais. Roda com --headless.
## godot --headless --path . --script res://tools/org_sheet.gd -- --out=/tmp/orgs.png [--px=200]
## A lógica fica em org_sheet_runner.gd, carregado depois do primeiro quadro (autoloads).


func _initialize() -> void:
	process_frame.connect(_start, CONNECT_ONE_SHOT)


func _start() -> void:
	load("res://tools/org_sheet_runner.gd").new().run(OS.get_cmdline_user_args())
	quit()
