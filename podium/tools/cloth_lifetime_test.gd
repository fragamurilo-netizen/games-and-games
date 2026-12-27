extends Node
## Em Vulkan, testa a troca do simulador com atletas ainda em cena.
## A segunda saída é pelo próprio jogo. O log deve terminar sem RIDs soltos.
## bash tools/run.sh --foto cloth_lifetime_test


func _ready() -> void:
	if RenderingServer.get_rendering_device() == null:
		print("Teste de liberação de tecidos requer Vulkan.")
		get_tree().quit(2)
		return
	AthleteBody.warm_up()
	var p := Roster.person(Roster.event("fut_m"), "BRA", 6)
	for round_id in 2:
		var a := Cast.make(p, "futebol", false, 6)
		add_child(a)
		await get_tree().process_frame
		if not is_instance_valid(Cloth._me) or Cloth._adj.is_empty() or a.cloth.is_empty():
			push_error("Não foi possível vestir o atleta.")
			get_tree().quit(1)
			return
		if round_id == 0:
			Cloth._me.free()
			if not a.cloth.is_empty() or not Cloth._adj.is_empty() or Cloth._pipe.is_valid() or not Cloth._list.is_empty():
				push_error("Cache de tecidos sobreviveu à saída.")
				get_tree().quit(1)
				return
			a.free()
	print("Tecidos liberados e recriados em Vulkan. 0 falhas")
	get_tree().quit()
