extends Node
## Pancadas no chão (Impacto): cada modalidade tem o seu piso, a queda solta pedaços uma vez só, tudo volta ao chão e
## nada entra na conta da prova. Com --ev=fut_m joga 60 s com os corpos animados e conta as pancadas; --out=ARQ fotografa a maior.
const DT := 1.0 / 60.0
var bad := 0
var checks := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHA ", message)


func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	Save.dry = true
	if a.has("ev"):
		await _joga(str(a["ev"]), a)
		return
	for par: Array in [["fut_m", "grama"], ["futsal_m", "quadra"], ["areia_m", "areia"], ["hoq_m", "sintetico"], ["beisebol", "terra"],
			["basq_m", "quadra"], ["volei_m", "quadra"], ["100m", "borracha"], ["praia_m", ""], ["skate_rua_m", ""], ["judo_m", ""], ["100livre", ""]]:
		check(Impacto.piso_de(Roster.event(par[0])) == par[1], "piso de %s: %s" % [par[0], Impacto.piso_de(Roster.event(par[0]))])
	Sport.draw_anim = true
	Gfx.level = Gfx.ALTA
	AthleteBody.warm_up()
	for id: String in ["fut_m", "basq_m", "areia_m"]:
		var campo := Sport.new()
		add_child(campo)
		campo.ev = Roster.event(id)
		var p := Roster.person(campo.ev, "BRA", 6)
		var gente := Cast.make(p, str(campo.ev["kit"]), false, 6)
		campo.add_child(gente)
		gente.set_process(false)
		campo.ath.append(gente)
		var chao := Impacto.new()
		campo.add_child(chao)
		chao.monta(Impacto.piso_de(campo.ev))
		gente.play("parado", {"blend": 0.0})
		for i in 40:
			gente.tick(DT)
			chao.passo(campo, DT)
		check(chao._p.is_empty(), id + ": parado não solta nada")
		gente.tumble(Vector3(2.4, 0.4, 1.0), 0.2)
		var maior := 0
		var solto := 0
		for i in 150:
			var antes := chao._p.size()
			gente.tick(DT)
			chao.passo(campo, DT)
			solto += int(chao._p.size() > antes)
			maior = maxi(maior, chao._p.size())
		check(maior > 2 and maior <= Impacto.LIMITE, "%s: a queda soltou %d pedaços" % [id, maior])
		check(solto <= 12, "%s: %d quadros soltando pedaços na mesma queda" % [id, solto])
		for i in 150:
			chao._voa(DT)
		check(chao._p.is_empty() and chao._v.size() + chao._s.size() + chao._g.size() == 0 and chao._n.is_empty(), id + ": sobrou pedaço no ar")
		check(chao._mm.visible_instance_count == 0, id + ": pedaço parado na tela")
		for i in 60:
			chao.solta(Vector3.ZERO, Vector3(5, 0, 0), 1.0)
		check(chao._p.size() <= Impacto.LIMITE and chao._n.size() <= Impacto.NUVENS, id + ": passou do limite")
		campo.queue_free()
	print("Pancadas no chão · %d verificações · %d falhas" % [checks, bad])
	get_tree().quit(bad)


func _joga(id: String, a: Dictionary) -> void:
	var ev := Roster.event(id)
	var sd := int(a.get("sd", "1"))
	Sport.draw_anim = true
	Cast.stub = not a.has("out")
	if a.has("out"):
		RenderingServer.render_loop_enabled = false
		Gfx.apply(Gfx.ALTA)
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", sd), hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var chao := s.impacto
	var tempo := 0.0
	var antes := 0
	var maior := 0
	var pancadas := 0
	while tempo < float(a.get("max", "60")):
		Ctl.poll()
		s.step(DT)
		tempo += DT
		var n := chao._p.size()
		if n > antes + 7:
			pancadas += 1
			print("  t=%.1f soltou %d, %d nuvens em %s" % [s.t, n - antes, chao._n.size(), chao._p.back()])
			if a.has("out") and n - antes > maior and n - antes > int(a.get("min", "12")):
				maior = n - antes
				var alvo: Vector3 = chao._p.back()
				for i in 7:
					s.step(DT)
				var cam := Camera3D.new()
				add_child(cam)
				cam.fov = 40.0
				cam.global_position = alvo + Vector3(2.6, 1.3, 3.4)
				cam.look_at(alvo + Vector3.UP * 0.4)
				cam.current = true
				hud.visible = false
				if OS.has_environment("SEM_TORCIDA"):
					for mi in s.find_children("*", "MultiMeshInstance3D", true, false):
						var cm := (mi as MultiMeshInstance3D).material_override as ShaderMaterial
						if cm != null and cm.shader != null and "crowd" in cm.shader.resource_path:
							(mi as Node3D).visible = false
				RenderingServer.render_loop_enabled = true
				for i in 3:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(str(a["out"]), 0.92)
				print("OK foto da pancada de ", maior)
				OS.kill(OS.get_process_id())
		antes = n
	print("%s: %d pancadas em %.0f s" % [id, pancadas, tempo])
	get_tree().quit()
