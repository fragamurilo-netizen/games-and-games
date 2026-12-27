extends "res://scripts/reality/game.gd"
## Entrada do jogo: abre o menu, ou vai direto para uma temporada com --modo=espectador|participante|diretor --seed=N.


func _ready() -> void:
	super()
	get_window().title = "Vigiados"      # o nome do projeto fica como está: dele sai a pasta onde moram os salvamentos
	var a := {}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.get_slice("=", 0).substr(2)] = x.get_slice("=", 1)
	if a.has("modo"):
		begin({"modo": a["modo"], "seed": int(a.get("seed", "7")), "regras": {"participantes": clampi(int(a.get("part", "20")), 12, 30), "dias": clampi(int(a.get("dias", "90")), 21, 120)}, "jogador": 0 if a["modo"] == "participante" else -1})
	else:
		open_menu()
