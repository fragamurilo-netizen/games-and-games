extends Node
## Passeia pelos menus e fotografa cada tela. --telas=inicio,picos,... --pico=
func _ready() -> void:
	var a := {"telas": "inicio,picos,preparar,circuito,surfistas,criador,rosto,quiver,shaper,ajustes,controles", "out": "/tmp/m", "pico": "pipeline", "avanca": "10"}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	var j := Jogo.new()
	add_child(j)
	j.pico_menu = a["pico"]
	Perfil.d["dinheiro"] = 48250
	await j.abrir_menu(true)
	var m := j.menu
	for t: String in str(a["telas"]).split(","):
		match t:
			"inicio":
				j.vitrine(false)
				m.trocar(j.telas.inicio())
			"medidor":
				j.vitrine(false)
				m.trocar(j.telas.inicio())
				j.medidor.visible = true
			"picos":
				m.trocar(j.telas.picos("livre"))
			"preparar":
				m.trocar(j.telas.preparar("bateria", Dados.pico(a["pico"])))
			"circuito":
				Circuito.nova("medina")
				m.trocar(j.telas.circuito())
			"calendario":
				Circuito.nova("medina")
				m.trocar(j.telas.circuito())
				m.tela()["painel"] = j.telas._p_calendario
			"ranking":
				Circuito.nova("medina")
				m.trocar(j.telas.ranking())
			"surfistas":
				m.pilha.clear()
				j.telas._abre_surfistas()
			"criador":
				m.pilha.clear()
				j.telas._abre_criador({})
				m.abrir(j.telas._cr_corpo())
			"rosto":
				j.telas._ve("rosto")
				m.abrir(j.telas._cr_rosto())
			"quiver":
				m.pilha.clear()
				j.telas._abre_quiver()
			"modelos":
				m.abrir(j.telas.modelos())
			"shaper":
				j.vitrine(true)
				m.trocar(j.telas.modelos())
				j.telas.m.tela()["itens"][1]["f"].call()
			"ajustes":
				j.vitrine(false)
				m.trocar(j.telas.ajustes())
			"caderno":
				m.trocar(j.telas.caderno())
			"controles":
				m.trocar(j.telas.controles())
		for i in 7:
			await get_tree().process_frame
		for i in 60:              # espera a abertura clarear
			if m.preto < 0.01:
				break
			await get_tree().process_frame
		m._entra = 1.0
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [a["out"], t], 0.9)
		print("foto ", t, " ", snappedf(Time.get_ticks_msec() / 1000.0, 0.1))
	get_tree().quit()
