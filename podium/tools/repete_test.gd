extends Node
## A mesma prova com a mesma semente tem de sair igual, corpo por corpo: joga cada uma duas vezes no mesmo processo e
## compara a soma dos lugares e das poses a cada segundo.
## bash tools/run.sh repete_test [--ev=fut_m,basq_m] [--max=20 segundos]


func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	Save.dry = true
	TvCam.mode = 0
	add_child(Sfx.new())
	var bad := 0
	var ids := str(a.get("ev", "fut_m,basq_m,volei_m,tenis_m")).split(",")
	for id in ids:
		var uma := await _joga(id, float(a.get("max", "20")))
		var outra := await _joga(id, float(a.get("max", "20")))
		var k := 0
		while k < uma.size() and k < outra.size() and is_equal_approx(uma[k], outra[k]):
			k += 1
		var ok := k == uma.size() and k == outra.size() and k > 0
		bad += int(not ok)
		print("%s %s · %d amostras%s" % ["OK    " if ok else "FALHOU", id, uma.size(), "" if ok else ", separa na %d" % k])
	print("Repetição · %d provas · %d falhas" % [ids.size(), bad])
	get_tree().quit(bad)


func _joga(id: String, dura: float) -> PackedFloat64Array:
	var ev := Roster.event(id)
	Sport.draw_anim = true
	Diretor.force = false
	Cast.stub = true
	seed(1)
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.dif = 1
	s.setup(ev, Roster.make(ev, "BRA", 1), hud, 78)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var out := PackedFloat64Array()
	for i in roundi(dura * 60.0):
		Ctl.poll()
		s.step(1.0 / 60.0)
		if i % 60 != 59:
			continue
		var soma := 0.0
		for at: Athlete in s.ath:
			if is_instance_valid(at):
				soma += at.global_position.x * 1.7 + at.global_position.z * 3.1 + at.pose.hip.y + at.pose.q[7].x * 0.3
		out.append(soma)
	s.queue_free()
	hud.queue_free()
	await get_tree().process_frame
	return out
