extends "res://tools/reality/game_shot.gd"

func _r_rotina() -> void:
	g.speed = 0
	g.hud.me._activities()
	await wait(1)
	await shot("acoes")
	g.hud.me.close()
	g.hud.panels.person(0)
	g.hud.panels._view = "rotina"
	g.hud.panels._refill()
	await wait(1)
	await shot("rotina")
	g.hud.panels.close()
	await skip_to(1440.0 * 2.0 + 840.0)
	g.speed = 0
	g.hud.panels.person(0)
	g.hud.panels._view = "rotina"
	g.hud.panels._refill()
	await wait(1)
	await shot("diario")
	get_tree().quit()
