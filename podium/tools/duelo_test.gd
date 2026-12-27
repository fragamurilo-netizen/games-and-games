extends Node
## Mede saltos entre quadros no quadril real, inclusive nas trocas de estado.
## bash tools/run.sh duelo_test --ev=judo_m,boxe_m,tenis_m --max=90
## A troca de adversário entre partidas recebe um corte de TV próprio.
const LIMITE := 0.25
var falhou := false


func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	for id: String in str(a.get("ev", "judo_m,boxe_m,tenis_m")).split(","):
		await _run(id, a)
	get_tree().quit(int(falhou))


func _run(id: String, a: Dictionary) -> void:
	seed(int(a.get("sd", 1)))
	var ev := Roster.event(id)
	Sport.draw_anim = true
	Cast.stub = true
	var hud := Hud.new()
	var s: Duel = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	Athlete.lod = OS.has_environment("LOD")      # LOD=1: como no jogo; sem ele mede todos os quadros
	hud.set_process(false)
	var ps := Roster.make(ev, "BRA", int(a.get("sd", 1)))
	s.setup(ev, ps, hud, int(a.get("sd", 1)) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var end := [false]
	s.finished.connect(func(_r: Array) -> void: end[0] = true)
	var mx := float(a.get("max", 90))
	var dt := 1.0 / 60.0
	var mem := {}
	var oponente := s.away[0].get_instance_id()
	var trocas := 0
	var transicoes := 0
	var n := 0
	var worst := 0.0
	var tt := 0.0
	while tt < mx and not end[0]:
		Ctl.poll()
		s.visible = true
		s.step(dt)
		tt += dt
		var label := "%s/%s" % [s.phase, s.get("st")]
		if oponente != s.away[0].get_instance_id():
			oponente = s.away[0].get_instance_id()
			trocas += 1
			mem.clear()
		for i in 2:
			var at: Athlete = s.ath[i]
			if not is_instance_valid(at) or not at.visible:
				mem.erase(i)
				continue
			var pos := at.bone_pos(Athlete.Bn.RAIZ)
			if not pos.is_finite():
				push_error("%s: quadril inválido" % id)
				falhou = true
			if mem.has(i):
				if i == 0 and mem[i][1] != label:
					transicoes += 1
				var dist := pos.distance_to(mem[i][0])
				worst = maxf(worst, dist)
				if dist > LIMITE:
					n += 1
					print("%s %.2f %d %s > %s %.3f m %s -> %s" % [id, tt, i, mem[i][1], label, dist, mem[i][0], pos])
			mem[i] = [pos, label]
	falhou = falhou or n > 0 or transicoes == 0
	print("%s %.2f s · %d transições · %d trocas de rival · %d saltos acima de %.2f m · pior %.3f m" % [id, tt, transicoes, trocas, n, LIMITE, worst])
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame
