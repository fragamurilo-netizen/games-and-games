extends Node
## Ninguém corre pela casa sem motivo: mede a velocidade de quem anda em 1x, sem tela.
##   bash tools/reality/nuvem.sh passo cego 110 passo_test --fixed-fps 30 -- --part=14 --dia=4.55 --seg=90
const Game = preload("res://scripts/reality/game.gd")
var g: Node


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func _ready() -> void:
	g = Game.new()
	add_child(g)
	g.skip_budget = 400000
	g.begin({"modo": "espectador", "seed": int(arg("seed", "5")), "regras": {"participantes": int(arg("part", "14")), "dias": 90}, "jogador": -1})
	while not g.avatars.values().all(func(a: Node3D) -> bool: return a.ready_body()):
		await get_tree().process_frame
	g.skip_to = float(arg("dia", "4.55")) * 1440.0
	while g.skip_to > 0.0 or not g.s.prompt.is_empty() or g.hud.cer.visible:
		if g.hud.cer.visible:
			g.hud.cer._end()
		await get_tree().process_frame
	g.speed = 1
	var hist := PackedInt32Array()
	hist.resize(9)
	var walk := 0
	var why := {}
	var last := {}
	var jumps := {}                # a simulação trocou a pessoa de lugar de um quadro para o outro
	var t := 0.0
	while t < float(arg("seg", "90")):
		await get_tree().process_frame
		t += get_process_delta_time()
		for p: RefCounted in g.s.cast:
			var a: Node3D = g.avatars[p.id]
			if p.in_house():
				var at: Vector3 = g.stage.travel(p)[0]
				var tag := "%s/%s" % [p.act.get("id", "?"), g.s.convs[p.conv]["inter"] if g.s.convs.has(p.conv) else "-"]
				if last.has(p.id) and at.distance_to(last[p.id][0]) > 0.9:
					var k := "%s -> %s" % [last[p.id][1], tag]
					if not jumps.has(k):
						jumps[k] = [0, 0.0]
					jumps[k][0] += 1
					jumps[k][1] = maxf(jumps[k][1], at.distance_to(last[p.id][0]))
				last[p.id] = [at, tag]
			if not p.in_house() or not a.visible or a.anim.pose != "andar":
				continue
			walk += 1
			hist[mini(8, int(a._speed / 0.4))] += 1
			if a._speed > 2.3:
				var k := "%s %s %s" % [p.act.get("id", "?"), p.act.get("cena", ""), "viagem" if not p.trip.is_empty() and g.s.now < float(p.trip["t1"]) else "ajuste"]
				if not why.has(k):
					why[k] = [0, 0.0]
				why[k][0] += 1
				why[k][1] = maxf(why[k][1], a._speed)
	print("quadros andando: ", walk)
	for i in 9:
		print("  %.1f a %.1f m/s: %5.1f%%" % [i * 0.4, i * 0.4 + 0.4, 100.0 * hist[i] / maxi(walk, 1)])
	print("rápido demais: ", why)
	print("pulos da simulação: ", jumps)
	var fast := 100.0 * (hist[6] + hist[7] + hist[8]) / maxi(walk, 1)
	print("OK" if fast < 3.0 else "CORRENDO %.1f%%" % fast)
	get_tree().quit()
