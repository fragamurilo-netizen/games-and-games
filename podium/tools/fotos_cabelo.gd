extends Node
## Retratos que a grade do editor mostra em cada corte e em cada barba: mesma pessoa, mesma luz, só muda o cabelo.
## bash tools/run.sh --foto fotos_cabelo [--so=cortes|barbas] [--ids=afro,coque] [--sexo=m|f] [--refaz]
## Grava assets/ui/cortes/<sexo>_<corte>.jpg e barba_<tipo>.jpg. Pula o que já existe, para poder continuar de onde parou.
const LADO := 288
const DIR := "res://assets/ui/cortes/"
# presos e longos se escolhem pelo perfil; o resto, quase de frente
const PERFIL := ["rabo", "rabo_alto", "coque", "coque2", "tranca", "tranca2", "nago_longo", "mullet", "burst", "degrade", "crespo_fade", "moicano", "coque_no", "taper_baixo", "cachos_moicano"]
const CRESPOS := ["crespo_curto", "crespo_alto", "afro", "crespo_fade", "halo", "nago", "nago_longo", "franja_cacheada", "cacheado", "topo_plano", "afro_lateral", "cachos_laterais", "afro_taper", "cachos_moicano"]


func _ready() -> void:
	var a := {"so": "", "ids": "", "sexo": "", "max": "999"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.substr(s.find("=") + 1)
	var refaz := "--refaz" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var pedidos: Array = []
	if a["so"] != "barbas":
		for id: String in AthleteEditor.CUTS:
			for sexo in ["m", "f"]:
				if a["sexo"] in ["", sexo]:
					pedidos.append([sexo + "_" + id, sexo, id, ""])
	if a["so"] != "cortes":
		for id: String in AthleteEditor.BEARDS:
			pedidos.append(["barba_" + (id if id != "" else "sem"), "m", "curto2", id])
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	# retrato pequeno e parado: o que é caro e não aparece em 288 pontos fica desligado
	for e: WorldEnvironment in w.find_children("*", "WorldEnvironment", true, false):
		e.environment.ssil_enabled = false
		e.environment.glow_enabled = false
		e.environment.ssao_enabled = false
		e.environment.ssr_enabled = false
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 13.0
	cam.make_current()
	var feitas := 0
	var guarda: Athlete = null
	for q: Array in pedidos:
		var destino := ProjectSettings.globalize_path(DIR + str(q[0]) + ".jpg")
		if a["ids"] != "" and not str(q[2] if q[3] == "" and not str(q[0]).begins_with("barba") else q[3]) in str(a["ids"]).split(","):
			continue
		if (not refaz and FileAccess.file_exists(destino)) or feitas >= int(a["max"]):
			continue
		var crespo := str(q[2]) in CRESPOS
		var ev := Roster.event("volei_f" if q[1] == "f" else "volei_m")
		var p: Dictionary = Roster.person(ev, "BRA", 5 if q[1] == "f" else 11)
		var sp: Dictionary = (p["spec"] as Dictionary).duplicate(true)
		sp.merge({"cabelo": q[2], "cabelo_cor": "#1b1613" if crespo else "#402a20", "luzes": "", "headwear": 0, "idade": 25,
			"pele": "#754836" if crespo else ("#d69d7a" if q[1] == "f" else "#c88e69"), "sardas": 0.0, "cicatriz": 0.0,
			"genes": {}, "barba": 0.9 if q[3] != "" else 0.0, "barba_tipo": q[3], "barba_rala": 0.0, "barba_cor": "#26180f"}, true)
		sp["barba_comp"] = {"por_fazer": 0.0018, "curta": 0.005, "longa": 0.034, "cheia": 0.016}.get(q[3], 0.008)
		if Person.BEARD_LENGTHS.has(q[3]):
			sp["barba_comp"] = Person.BEARD_LENGTHS[q[3]]
		p["spec"] = sp
		var t0 := Time.get_ticks_msec()
		var r := Cast.make(p, "volei", false)
		w.add_child(r)
		r.set_process(false)
		for i in 30:
			r.tick(1.0 / 60.0)
		r.expr = {"sorriso": 0.24}
		for i in 20:
			r.tick(1.0 / 30.0)
		# ninguém sai piscando na foto
		for i in 40:
			if r.face.val[FaceRig.PISCAR_E] < 0.12:
				break
			r.tick(1.0 / 60.0)
		var t1 := Time.get_ticks_msec()
		var long_tail := HairCards.LONG_TAILS.has(q[2])
		var perfil := str(q[2]) in PERFIL
		var giro := deg_to_rad(-72.0 if perfil else (-24.0 if q[3] == "" else -14.0))
		if long_tail:
			giro = deg_to_rad(-105.0)
		var olhos := r.global_position + Vector3(0, r.height() * 0.928, 0.02)
		var wide: bool = q[2] in ["quiff", "topo_plano", "afro_lateral", "cachos_laterais", "camadas", "afro_taper", "cachos_moicano"]
		var front := 0.012 if wide and q[2] != "camadas" else -0.012
		if q[2] == "coque_no":
			front = 0.043
		if long_tail:
			olhos += Vector3(0,-0.188,-0.054)
		cam.look_at_from_position(olhos + Vector3(sin(giro), 0.06, cos(giro)) * (3.41 if long_tail else (2.0 if wide else 1.62)), olhos + Vector3(0, front, 0))
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var h := im.get_height()
		im = im.get_region(Rect2i((im.get_width() - h) / 2, 0, h, h))
		im.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
		im.save_jpg(destino, 0.88)
		feitas += 1
		print("foto %s montagem %d ms, desenho %d ms" % [q[0], t1 - t0, Time.get_ticks_msec() - t1])
		# o primeiro fica escondido: enquanto alguém usa os materiais, o motor não os compila de novo a cada retrato
		if guarda == null:
			guarda = r
			r.visible = false
		else:
			r.free()
	print("OK ", feitas)
	OS.kill(OS.get_process_id())
