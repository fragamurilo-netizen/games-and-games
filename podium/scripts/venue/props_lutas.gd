class_name PropsLutas
extends RefCounted
## Cenário comum das lutas (judô, luta livre, taekwondo, boxe e esgrima): plataforma elevada com saia e degraus,
## entorno com mesa de oficiais, placares físicos, técnicos, fotógrafos e entrada de atletas, e o árbitro central
## (um Athlete de uniforme "arbitro" que anda perto do combate e sinaliza com os braços).


## Plataforma elevada: caixa com saia, faixa na borda de cima e degraus.
## o: {"col": saia, "edge": faixa, "txt": texto na saia, "steps": [[Vector3 no pé da plataforma, giro em graus], ...]}
static func platform(parent: Node3D, hw: float, hd: float, h: float, o: Dictionary = {}) -> void:
	var b := Build.new()
	var col: Color = o.get("col", Props.NAVY)
	b.color(col, 0.85).mat("lona")
	b.box(Vector3(0, h * 0.5 - 0.004, 0), Vector3(hw * 2.0, h - 0.008, hd * 2.0), Basis.IDENTITY, 0.02)
	# rodapé e faixa de cima
	b.color(col.darkened(0.35), 0.8).mat("borracha")
	b.box(Vector3(0, 0.04, 0), Vector3(hw * 2.0 + 0.06, 0.08, hd * 2.0 + 0.06))
	b.color(o.get("edge", Props.GOLD), 0.6).mat("lona")
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, h - 0.05, s * (hd + 0.006)), Vector3(hw * 2.0 + 0.02, 0.06, 0.012))
		b.box(Vector3(s * (hw + 0.006), h - 0.05, 0), Vector3(0.012, 0.06, hd * 2.0 + 0.02))
	for st: Array in o.get("steps", []):
		Props.steps(b, Props.xf(st[0], float(st[1])), float(st[2]) if st.size() > 2 else 1.6, h, maxi(2, int(round(h / 0.17))))
	parent.add_child(b.node())
	var txt := str(o.get("txt", "JOGOS MUNDIAIS 2028"))
	if txt != "" and h > 0.3:
		var sz := minf(h * 0.46, 0.34)
		for s: float in [-1.0, 1.0]:
			for x: float in [-hw * 0.5, hw * 0.5]:
				Stage.label(parent, txt, Vector3(x * s, h * 0.47, s * (hd + 0.012)), sz, Color(1, 1, 1, 0.85), Vector3(0, 0.0 if s > 0 else 180.0, 0))


## Entorno de uma plataforma: mesa de oficiais atrás, dois placares, técnicos nos lados, fotógrafos, entrada com
## cordões, bolsas e caixa térmica. Devolve {"boards": [placares]}.
## o: {"title": título dos placares, "ca": cor do canto da esquerda, "cb": cor do da direita, "mesa": largura,
##     "juizes": [Vector3...] cadeiras de juízes de canto, "placar": false para não criar}
static func surround(parent: Node3D, hw: float, hd: float, o: Dictionary = {}) -> Dictionary:
	var ca: Color = o.get("ca", Color("#d8303a"))
	var cb: Color = o.get("cb", Color("#2a5ad0"))
	var zt := -(hd + 1.7)
	Props.officials(parent, Props.xf(Vector3(0, 0, zt)), float(o.get("mesa", 4.4)), {"mon": 3, "txt": str(o.get("mesa_txt", "OFICIAIS"))})
	var b := Build.new()
	var seats: Array = []
	# técnicos: uma cadeira de cada lado, viradas para o centro, com bolsa e caixa térmica
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * (hw + 1.25), 0, hd * 0.45)
		seats.append(Props.chair(b, Props.facing(p, Vector3(0, 0, 0)), ca if s < 0 else cb))
		var p2 := Vector3(s * (hw + 1.25), 0, hd * 0.45 + 0.8)
		seats.append(Props.chair(b, Props.facing(p2, Vector3(0, 0, 0)), ca if s < 0 else cb))
		Props.bag(b, Props.xf(Vector3(s * (hw + 1.9), 0, hd * 0.45 + 1.7), 25.0 * s), ca if s < 0 else cb)
		Props.cooler(b, Props.xf(Vector3(s * (hw + 2.1), 0, hd * 0.45 - 1.2), -90.0 * s))
	# juízes de canto (taekwondo, boxe)
	for j: Vector3 in o.get("juizes", []):
		seats.append(Props.chair(b, Props.facing(j, Vector3.ZERO), Props.NAVY))
	# médico e reserva atrás, ao lado da mesa
	for x: float in [-1.0, 1.0]:
		var pm := Vector3(x * (float(o.get("mesa", 4.4)) * 0.5 + 1.2), 0, zt)
		seats.append(Props.chair(b, Props.xf(pm), Color("#f4f4f4")))
	# fotógrafos nos dois lados, sentados no chão
	var ph: Array = []
	for s: float in [-1.0, 1.0]:
		ph.append_array(Props.photo_row(b, Vector3(s * (hw + 0.8), 0, -hd * 0.8), Vector3(s * (hw + 0.8), 0, -hd * 0.1), 4, Vector3(0, 0, 0)))
	# entrada dos atletas: corredor de cordões saindo do fundo, um de cada lado
	for s: float in [-1.0, 1.0]:
		var x0 := s * (hw + 2.9)
		var pa: Array = []
		var pb: Array = []
		for k in 4:
			pa.append(Vector3(x0 - 0.8, 0, zt - 1.2 - k * 1.5))
			pb.append(Vector3(x0 + 0.8, 0, zt - 1.2 - k * 1.5))
		Props.rope_posts(b, pa, ca if s < 0 else cb)
		Props.rope_posts(b, pb, ca if s < 0 else cb)
	parent.add_child(b.node())
	Props.people(parent, seats, true, 31)
	Props.people(parent, ph, true, 12)
	var out := {"boards": []}
	if bool(o.get("placar", true)):
		for s: float in [-1.0, 1.0]:
			var p := Vector3(s * (hw + 2.2), 0, zt - 1.6)
			out["boards"].append(Props.scoreboard(parent, Props.facing(p, Vector3(0, 0, hd * 0.5)), 3.4, 1.7, 1.5, str(o.get("title", ""))))
	return out


## Escreve o placar vivo nos placares físicos e no telão: nomes (código do país), pontos, relógio e uma linha livre.
static func score(boards: Array, faces: Array, na: String, sa: String, nb: String, sb: String, clock: String, sub := "", ca := Color("#ff6a5e"), cb := Color("#6aa0ff")) -> void:
	for d: Dictionary in boards + faces:
		var y := -0.04
		Props.board_text(d, "na", na, Vector2(-0.33, 0.14), 0.15, ca)
		Props.board_text(d, "nb", nb, Vector2(0.33, 0.14), 0.15, cb)
		Props.board_text(d, "sa", sa, Vector2(-0.33, y - 0.12), 0.34, Color.WHITE)
		Props.board_text(d, "sb", sb, Vector2(0.33, y - 0.12), 0.34, Color.WHITE)
		Props.board_text(d, "t", clock, Vector2(0, 0.10), 0.2, Props.GOLD)
		Props.board_text(d, "s", sub, Vector2(0, -0.36), 0.11, Color("#c9d3e0"))


# ------------------------------------------------------------------ árbitro

## Estado do árbitro: guarde o dicionário e chame ref_step a cada quadro.
static func ref_new(r: Athlete, pos: Vector3) -> Dictionary:
	r.position = pos
	r.play("parado", {"blend": 0.0})
	return {"g": "", "gt": 0.0, "gl": 1.0, "walk": false}


## Gesto: "alto_e"/"alto_d" (braço para cima), "lado_e"/"lado_d" (braço estendido para o lado),
## "frente" (braço à frente, parar), "baixo_e"/"baixo_d" (aponta para o tapete), "cruz" (braços cruzados no alto), "dupla" (os dois braços erguidos).
static func ref_sign(st: Dictionary, g: String, dur := 1.4) -> void:
	st["g"] = g
	st["gt"] = dur
	st["gl"] = dur


static func ref_step(r: Athlete, st: Dictionary, dt: float, goal: Vector3, look: Vector3, vmax := 1.5) -> void:
	var d := goal - r.position
	d.y = 0
	var L := d.length()
	var walk: bool = L > (0.18 if bool(st["walk"]) else 0.45)
	if walk:
		var v := minf(vmax, L * 2.2 + 0.3)
		r.position += d / L * minf(v * dt, L)
		r.locomote("andar", clampf(v / 1.25, 0.5, 1.5))
		var fy := atan2(d.x, d.z)
		var ly := atan2(look.x - r.position.x, look.z - r.position.z)
		# anda de lado ou de costas olhando o combate quando o passo é curto
		r.rotation.y = lerp_angle(r.rotation.y, ly if L < 1.2 else lerp_angle(fy, ly, 0.5), 1.0 - exp(-dt * 6.0))
	else:
		if bool(st["walk"]):
			r.play("parado", {"blend": 0.3})
		r.rotation.y = lerp_angle(r.rotation.y, atan2(look.x - r.position.x, look.z - r.position.z), 1.0 - exp(-dt * 5.0))
	st["walk"] = walk
	r.position.y = goal.y
	var gt := float(st["gt"])
	if gt > 0.0:
		st["gt"] = gt - dt
		var gl := float(st["gl"])
		var w := smoothstep(0.0, 0.22, gl - gt) * smoothstep(0.0, 0.25, gt)
		var k := r.hip_h / 0.95
		var ik := {}
		var g := str(st["g"])
		var s := 1.0 if g.ends_with("_e") else -1.0
		var hand := "mao_e" if s > 0 else "mao_d"
		if g.begins_with("alto"):
			ik[hand] = {"pos": Vector3(s * 0.26, 2.08, 0.08) * k, "w": w}
		elif g.begins_with("lado"):
			ik[hand] = {"pos": Vector3(s * 0.86, 1.46, 0.10) * k, "w": w}
		elif g.begins_with("baixo"):
			ik[hand] = {"pos": Vector3(s * 0.55, 0.95, 0.45) * k, "w": w}
		elif g == "frente":
			ik["mao_d"] = {"pos": Vector3(-0.16, 1.42, 0.72) * k, "w": w}
		elif g == "dupla":
			# toque dos dois: antebraços em pé dos dois lados, palmas para a frente
			ik["mao_e"] = {"pos": Vector3(0.36, 1.76, 0.16) * k, "w": w}
			ik["mao_d"] = {"pos": Vector3(-0.36, 1.76, 0.16) * k, "w": w}
		elif g == "cruz":
			ik["mao_e"] = {"pos": Vector3(-0.10, 1.92, 0.20) * k, "w": w}
			ik["mao_d"] = {"pos": Vector3(0.10, 1.92, 0.20) * k, "w": w}
		r.ik = ik
	elif not r.ik.is_empty():
		r.ik = {}


## Pessoa do árbitro (sempre a mesma para a mesma semente, sem gastar o sorteio da prova).
static func ref_person(sd: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 9000 + sd
	var p := Person.create(["FRA", "JPN", "ITA", "KOR"][sd % 4], "m" if sd % 2 == 0 else "f", "tecnico", r)
	p["num"] = 1
	p["eu"] = false
	return p
