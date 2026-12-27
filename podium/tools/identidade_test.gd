extends Node
## Joga um pedaço de cada prova com o robô e confere os sons: todo pedido vira gravação que existe, nada fica mudo e os
## laços seguem a prova. bash tools/run.sh identidade_test [--ev=100m,fut_m] [--dur=40]. No fim diz quantos sons próprios
## de cada esporte tocaram.
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var ids: PackedStringArray = str(a.get("ev", "100m,maratona,estrada,keirin,distancia,altura,vara,peso_arr,disco,martelo,dardo,50livre,100peito,plataforma,trampolim3,cama,mesa,solo,trave,barra,fut_m,futsal_m,areia_m,hand_m,hoq_m,polo_m,lax_m,basq_m,volei_m,praia_m,tenis_m,tenis_f,mesa_m,badminton,squash,rug_m,flag_m,beisebol,softbol,cricket_m,boxe_m,tkd_m,judo_m,luta,espada,peso_m,arco,pistola,carabina,skeet,golfe,skate_rua_m,skate_park_m,bmx_free_m,bmx_race_m,mtb_m,hip_saltos,hip_adestramento,hip_cce,esc_vel_m,esc_guia_m,remo,canoagem,slalom_k1_m,vela_bote_m,vela_wind_m,surfe_m,triatlo_m")).split(",")
	var fx := Sfx.new()
	add_child(fx)
	Save.dry = true
	Cast.stub = true
	var falhas := 0
	for id in ids:
		var ev := Roster.event(id)
		if ev.is_empty():
			print("FALHOU sem prova ", id)
			falhas += 1
			continue
		var hud := Hud.new()
		var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
		add_child(s)
		add_child(hud)
		hud.sport = s
		hud.set_process(false)
		Sport.draw_anim = false
		s.setup(ev, Roster.make(ev, "BRA", 1), hud, 78)
		Cast.wait(Cast.start(s.specs()))
		s.build()
		Ctl.clear()
		Ctl.bot_on = true
		var fim := [false]
		s.finished.connect(func(_r: Array) -> void: fim[0] = true)
		Sfx.diario = {}
		var t := 0.0
		while t < float(a.get("dur", 45.0)) and not fim[0]:
			Ctl.poll()
			Sport.draw_anim = false
			s.step(1.0 / 60.0)
			t += 1.0 / 60.0
			fx.relogio += 1.0 / 60.0
			fx.continuo.passo(s, 1.0 / 60.0)
		var falta: Array = Sfx.diario.keys().filter(func(k: String) -> bool: return not ResourceLoader.exists("res://assets/sons/%s.ogg" % k))
		if not falta.is_empty() or Sfx.diario.is_empty():
			print("FALHOU ", id, " sem gravação: ", falta)
			falhas += 1
		print("%-18s %s" % [id, " ".join(Sfx.diario.keys().map(func(k: String) -> String: return "%s:%d" % [k, Sfx.diario[k]]))])
		Ctl.bot_on = false
		s.queue_free()
		hud.queue_free()
		await get_tree().process_frame
	print("Sons por esporte: %d provas, %d falhas" % [ids.size(), falhas])
	get_tree().quit(1 if falhas > 0 else 0)
