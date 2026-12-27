extends Node
## Passa por todas as cartelas de uma temporada inteira, sem tela: nenhuma pode quebrar e a câmera tem de voltar ao jogador.
##   godot --headless --path . --fixed-fps 30 -- --tool=reality/apresentacao_test [--modo=participante] [--dias=30]
const Game = preload("res://scripts/reality/game.gd")
var seen := {}


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func _ready() -> void:
	var g: Node = Game.new()
	add_child(g)
	g.skip_budget = 400000
	var m := arg("modo", "espectador")
	g.begin({"modo": m, "seed": 7, "regras": {"participantes": 8, "dias": int(arg("dias", "30"))}, "jogador": 0 if m == "participante" else -1})
	var modo: int = g.cam.mode
	var bad := 0
	g.hud.cer.entrance()
	var guard := 0
	while not g.s.finished and guard < 40000 or g.hud.cer.visible:
		guard += 1
		var c: Control = g.hud.cer
		if c.visible:
			var k: String = c._kind
			while c.visible:
				if g.replay != null:          # a reprise cobre a tela até terminar
					await get_tree().process_frame
					continue
				seen[k] = int(seen.get(k, 0)) + 1
				if g.cam.mode != 0 or g.cam.tv.show.is_empty() or c._box.get_child_count() == 0:
					bad += 1
					print("cartela sem câmera ou vazia: ", k, " ", c.i)
				await get_tree().process_frame
				c._advance()
			if g.cam.mode != modo or g.hold or not g.cam.tv.show.is_empty():
				bad += 1
				print("a câmera não voltou depois de ", k)
		elif not g.s.prompt.is_empty():
			var pr: Dictionary = g.s.prompt
			if g.hud.me != null and g.hud.me._ask != null:
				g.hud.me._ask.queue_free()
				g.hud.me._ask = null
			g.hold = false
			if pr["tipo"] == "prova": g.s.answer(0.6)
			elif pr.has("n"): g.s.answer([pr["opcoes"][0]["id"], pr["opcoes"][1]["id"]])
			else: g.s.answer(pr["opcoes"][0]["id"])
		elif g.skip_to < 0.0:
			if m != "participante" and g.s.day() % 7 == 1 and not seen.has("m%d" % g.s.day()):
				seen["m%d" % g.s.day()] = 1
				g.hud.cer._week()
				continue
			g.skip_to = g.s.now + 1440.0
		await get_tree().process_frame
	print("cartelas vistas: ", seen, ", temporada no fim: ", g.s.finished)
	print("OK" if bad == 0 and g.s.finished else "FALHA (%d)" % bad)
	preload("res://scripts/reality/leave.gd").close(get_tree())
