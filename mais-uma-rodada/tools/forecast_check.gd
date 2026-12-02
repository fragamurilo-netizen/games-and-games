extends SceneTree
## Prancheta tática: mostra a previsão do próximo jogo e como ela muda com cada escolha do plano.
##   godot --headless --path . --script res://tools/forecast_check.gd


func _initialize() -> void:
	process_frame.connect(func(): root.add_child(load("res://tools/forecast_check_runner.gd").new()), CONNECT_ONE_SHOT)
