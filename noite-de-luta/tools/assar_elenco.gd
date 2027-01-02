extends SceneTree
## Prepara as imagens 3D do elenco que vão dentro do pacote do Windows (ver assar_elenco_runner.gd).
## Precisa de janela: godot --audio-driver Dummy --path . --script res://tools/assar_elenco.gd -- --pc


func _initialize() -> void:
	process_frame.connect(func() -> void:
		OS.low_processor_usage_mode = false
		root.add_child(load("res://tools/assar_elenco_runner.gd").new()), CONNECT_ONE_SHOT)
