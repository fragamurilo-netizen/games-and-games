extends Node
## Mede quanto a tela para ao abrir cada prova, por etapa, em ms. bash tools/run.sh load_cost --ids=100m,basquete
## roteiro = carregar o script; elenco = corpos, que já correm em paralelo; cena = montar arena e atletas na linha principal.


func _ready() -> void:
	var ids := "100m,basquete,vela,tkd"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ids="):
			ids = a.trim_prefix("--ids=")
	Save.read()
	AthleteBody.warm_up()
	Clips.load_all()
	var hud := Hud.new()
	add_child(hud)
	print("%-14s %8s %8s %8s %8s %8s" % ["prova", "roteiro", "preparo", "elenco", "cena", "1o quadro"])
	for id in ids.split(","):
		var ev := Roster.event(id)
		if ev.is_empty():
			continue
		var people := Roster.make(ev, "BRA", 5)
		var t0 := Time.get_ticks_usec()
		var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
		var t1 := Time.get_ticks_usec()
		add_child(s)
		s.setup(ev, people, hud)
		var t2 := Time.get_ticks_usec()
		var job := Cast.start(s.specs())
		while not Cast.ready(job):
			await get_tree().process_frame
		Cast.wait(job)
		var t3 := Time.get_ticks_usec()
		s.build()
		var t4 := Time.get_ticks_usec()
		await get_tree().process_frame
		await get_tree().process_frame
		var t5 := Time.get_ticks_usec()
		print("%-14s %8.0f %8.0f %8.0f %8.0f %8.0f" % [id, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (t4 - t3) / 1000.0, (t5 - t4) / 1000.0])
		s.queue_free()
		await get_tree().process_frame
	get_tree().quit()
