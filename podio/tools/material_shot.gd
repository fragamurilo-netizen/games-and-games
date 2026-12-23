extends Node
## Foto de perto dos materiais e do acabamento das peças do cenário, num estúdio.
## bash tools/run.sh --foto material_shot --o=amostras     (sai em /tmp/mat_<o><n>.jpg e imprime ms por quadro)
## --o=amostras (uma caixa, uma esfera e um tubo de cada classe de material), moveis (mobília de Props de perto),
##     perfis (perfis e miudezas do Build), pisos (faixas de cada piso com linhas pintadas), aparelhos (ginástica,
##     natação e raquetes), campo (atletismo de campo), cesta (cesta de basquete e postes de vôlei)
## --q=0|1|2 qualidade   --x --h --z posição da câmera   --lx --ly --lz para onde olha   --ceu=dia|interno   --n=sufixo
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var what := str(a.get("o", "amostras"))
	Stage.quality = int(a.get("q", 2))
	var w := Node3D.new()
	add_child(w)
	Sport.draw_anim = true
	Stage.sky(w, str(a.get("ceu", "dia")), 30.0)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = float(a.get("fov", 40))
	var pos := Vector3(0, 1.5, 4.0)
	var look := Vector3(0, 0.5, 0)
	match what:
		"amostras":
			Stage.ground(w, "concreto", Vector2(30, 20))
			var names: Array = Build.MATS.keys()
			names.erase("auto")
			var cols := {"pintura": "#c43c3c", "metal_pintado": "#f2f3f6", "metal_escovado": "#8b93ad", "cromado": "#d0d4dc", "plastico": "#17C3B2",
				"borracha": "#1a1a1c", "madeira": "#b98a54", "vinil": "#2a55c0", "couro": "#7a4a2a", "tecido": "#FF5A4E", "lona": "#e8e8e2",
				"concreto": "#b0b0aa", "vidro": "#cfe6f4", "acrilico": "#bfe0f6", "led": "#2a7cff", "polido": "#d8202c", "carpete": "#34508a",
				"espuma": "#e8c23a", "galvanizado": "#9aa0a8", "ferro": "#2a2c30", "tela": "#0a0c12"}
			var b := Build.new()
			for i in names.size():
				var nm: String = names[i]
				var x := (i % 7 - 3) * 1.0
				var z := -(i / 7) * 1.25
				b.color(Color.html(str(cols.get(nm, "#888888"))), 0.5 if nm != "polido" else 0.15).mat(nm)
				if nm == "led":
					b.glow = 1.2
				b.box(Vector3(x - 0.2, 0.18, z), Vector3(0.36, 0.36, 0.36), Basis(Vector3.UP, 0.5))
				b.ball(Vector3(x + 0.22, 0.17, z + 0.05), 0.17)
				b.tube([Vector3(x - 0.42, 0.02, z + 0.36), Vector3(x - 0.42, 0.5, z + 0.36), Vector3(x + 0.42, 0.5, z + 0.36), Vector3(x + 0.42, 0.02, z + 0.36)], 0.02)
				b.glow = 0.0
				Stage.label(w, nm, Vector3(x, 0.01, z + 0.52), 0.07, Color.BLACK, Vector3(-90, 0, 0))
			w.add_child(b.node())
			pos = Vector3(0, 2.6, 3.6)
			look = Vector3(0, 0.1, -1.0)
		"moveis":
			Stage.ground(w, str(a.get("piso", "madeira")), Vector2(30, 20))
			var b := Build.new()
			Props.people(w, Props.table(b, Props.xf(Vector3(-2.6, 0, 0)), 2.4), true)
			Props.people(w, Props.bench(b, Props.xf(Vector3(0.7, 0, 0)), 2.2, Props.TEAL, true), true, 3)
			Props.stool(b, Props.xf(Vector3(2.5, 0, 0.6)))
			Props.bucket(b, Props.xf(Vector3(3.0, 0, 0.7)))
			Props.cooler(b, Props.xf(Vector3(3.9, 0, 0)))
			Props.bag(b, Props.xf(Vector3(2.8, 0, 1.5), 30))
			Props.steps(b, Props.xf(Vector3(5.6, 0, -0.5)), 1.4, 0.9)
			Props.barrier(b, Vector3(-4.5, 0, 2.2), Vector3(-0.1, 0, 2.2))
			Props.rope_posts(b, [Vector3(0.8, 0, 2.2), Vector3(2.4, 0, 2.2)])
			Props.people(w, [Props.tv_cam(b, Props.xf(Vector3(-4.6, 0, 0.6), 25))], false, 2)
			Props.people(w, Props.photo_row(b, Vector3(3.6, 0, 2.6), Vector3(5.6, 0, 2.6), 2, Vector3(4.6, 0, 12)), true, 8)
			w.add_child(b.node())
			var sb := Props.scoreboard(w, Props.xf(Vector3(-1.2, 0, -2.2)), 2.6, 1.3, 1.2, "LUTA LIVRE · 86 KG")
			Props.board_text(sb, "a", "BRA  4", Vector2(-0.24, -0.02), 0.3, Props.CORAL)
			Props.board_text(sb, "b", "2  USA", Vector2(0.24, -0.02), 0.3, Color("#58a6ff"))
			pos = Vector3(0.2, 1.7, 5.6)
			look = Vector3(0.2, 0.7, 0)
		"perfis":
			Stage.ground(w, "concreto", Vector2(30, 20))
			var b := Build.new()
			b.color("#8b93ad", 0.4).mat("metal_escovado")
			b.beam(Vector3(-1.6, 0.03, 0), Vector3(-0.6, 0.03, 0), 0.06, 0.04)
			b.color("#30364f", 0.5).mat("metal_pintado")
			b.angle(Vector3(-0.4, 0.0, 0), Vector3(0.5, 0.0, 0), 0.05, 0.005)
			b.sheet(PackedVector2Array([Vector2(0.7, 0.0), Vector2(0.7, 0.16), Vector2(0.86, 0.22), Vector2(1.1, 0.22)]), -0.2, 0.2, 0.006)
			b.color("#b98a54", 0.5).mat("madeira")
			b.box(Vector3(-1.1, 0.12, -0.6), Vector3(0.9, 0.04, 0.3))
			for x: float in [-1.45, -0.75]:
				b.bolt(Vector3(x, 0.14, -0.6))
				b.rivet(Vector3(x, 0.14, -0.5))
			b.color("#2a55c0", 0.55).mat("vinil")
			b.rbox(Vector3(0.2, 0.13, -0.7), Vector3(1.0, 0.24, 0.6), 0.06)
			b.color("#f4f4f0", 0.9)
			b.seam([Vector3(-0.26, 0.252, -0.45), Vector3(0.66, 0.252, -0.45)])
			b.seam([Vector3(-0.26, 0.252, -0.95), Vector3(0.66, 0.252, -0.95)])
			b.color("#8b93ad", 0.35).mat("cromado")
			b.tube([Vector3(1.4, 0.03, -0.3), Vector3(1.4, 0.5, -0.3), Vector3(1.9, 0.5, -0.3), Vector3(1.9, 0.03, -0.3)], 0.016)
			b.foot(Vector3(1.4, 0, -0.3), 0.016)
			b.foot(Vector3(1.9, 0, -0.3), 0.016)
			b.color("#cfe6f4", 0.1).mat("vidro")
			b.box(Vector3(1.65, 0.3, -0.9), Vector3(0.8, 0.6, 0.012))
			w.add_child(b.node())
			pos = Vector3(0.1, 0.9, 1.9)
			look = Vector3(0.1, 0.1, -0.4)
		"aparelhos":
			Stage.ground(w, "lona", Vector2(30, 20))
			var b := Build.new()
			PropsGinastica.beam(b, Props.xf(Vector3(-3.2, 0, 0), 90.0))
			PropsGinastica.mat(b, Vector3(-3.2, 0, 1.6), 3.0, 2.0, 0.2)
			PropsGinastica.pommel(b, Props.xf(Vector3(1.0, 0, -0.5)))
			PropsGinastica.springboard(b, Props.xf(Vector3(3.6, 0, 1.2), 200.0))
			PropsRaias.start_block(b, Props.xf(Vector3(-0.6, 0, 2.2), 160.0))
			PropsRaias.basket(b, Props.xf(Vector3(0.4, 0, 2.4), 20.0))
			PropsRaquetes.towel_box(b, Props.xf(Vector3(1.3, 0, 2.5), -15.0))
			PropsGinastica.deck_speaker(b, Props.xf(Vector3(4.4, 0, -0.6), -20.0))
			w.add_child(b.node())
			PropsSaltos.vault_table(w, -2.6)
			pos = Vector3(0.3, 1.9, 6.2)
			look = Vector3(0.3, 0.6, 0)
		"campo":
			Stage.ground(w, "grama", Vector2(30, 20))
			var b := Build.new()
			Props.people(w, PropsCampo.athletes_area(b, Props.xf(Vector3(-2.6, 0, -0.5)), 3.0), true, 5)
			PropsCampo.rack(b, Props.xf(Vector3(1.2, 0, 0.6)), "peso")
			PropsCampo.rack(b, Props.xf(Vector3(1.4, 0, -1.2)), "martelo")
			PropsCampo.edm(b, Props.xf(Vector3(2.9, 0, 0.9), -20.0))
			PropsCampo.chalk(b, Props.xf(Vector3(0.0, 0, 1.4)))
			PropsCampo.cone(b, Vector3(-0.6, 0, 1.8))
			PropsCampo.mat(b, Vector3(5.6, 0, -1.0), 3.0, 4.0, 0.7)
			PropsCampo.standards(b, Vector3(3.9, 0, -1.0), 2.0, 2.4)
			Props.people(w, [PropsRaias.high_chair(b, Props.xf(Vector3(-5.4, 0, 0.4), 30.0))], true, 9)
			w.add_child(b.node())
			PropsCampo.circle(w, Vector3(-0.2, 0, 3.4), 1.0675, true)
			pos = Vector3(0.6, 1.9, 6.8)
			look = Vector3(0.6, 0.8, 0)
		"cesta":
			Stage.ground(w, "madeira", Vector2(30, 20))
			PropsJogo.hoop(w, -1.0, 4.0, 3.05)
			PropsJogo.volley_posts(w, 2.0, 2.6, 2.43, Color("#2a55c0"))
			pos = Vector3(2.6, 2.6, 2.2)
			look = Vector3(0.0, 2.6, -3.2)
		"pisos":
			var kinds: Array = str(a.get("k", "madeira,tartan,tatame,lona,concreto,asfalto,terra,areia,quadra_azul,grama")).split(",")
			for i in kinds.size():
				var x := (i - (kinds.size() - 1) * 0.5) * 2.0
				Stage.ground(w, str(kinds[i]), Vector2(2.0, 8.0), Vector3(x, 0, 0))
				Stage.lines(w, [["l", x - 0.6, -4.0, x - 0.6, 4.0], ["c", x + 0.3, 1.2, 0.5, 0.0, 360.0]], 0.05, Color.WHITE, 0.004)
				Stage.label(w, str(kinds[i]), Vector3(x, 0.02, 3.6), 0.12, Color.BLACK, Vector3(-90, 0, 0))
			var b := Build.new()
			b.color("#d8202c", 0.5)
			b.ball(Vector3(0, 0.11, 2.0), 0.11)
			w.add_child(b.node())
			pos = Vector3(0, 2.2, 6.5)
			look = Vector3(0, 0, 1.0)
	cam.position = Vector3(float(a.get("x", pos.x)), float(a.get("h", pos.y)), float(a.get("z", pos.z)))
	cam.look_at(Vector3(float(a.get("lx", look.x)), float(a.get("ly", look.y)), float(a.get("lz", look.z))))
	for i in 14:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for i in 12:
		await RenderingServer.frame_post_draw
	print("%s q%d: %.0f ms por quadro" % [what, Stage.quality, (Time.get_ticks_usec() - t0) / 12000.0])
	get_viewport().get_texture().get_image().save_jpg("/tmp/mat_%s%s.jpg" % [what, str(a.get("n", ""))], 0.92)
	OS.kill(OS.get_process_id())
