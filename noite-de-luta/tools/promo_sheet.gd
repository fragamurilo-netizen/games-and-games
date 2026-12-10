extends SceneTree
## Folha das marcas das promoções do mundo (1.54): as 39 promoções nacionais e as seis séries de
## nome genérico, num fundo claro e num escuro. Roda com --headless.
## godot --headless --path . --script res://tools/promo_sheet.gd -- --out=/tmp/promos.png [--px=160] [--dark]
## A lógica fica em promo_sheet_runner.gd, carregado depois do primeiro quadro (autoloads).


func _initialize() -> void:
	process_frame.connect(_start, CONNECT_ONE_SHOT)


func _start() -> void:
	load("res://tools/promo_sheet_runner.gd").new().run(OS.get_cmdline_user_args())
	quit()
