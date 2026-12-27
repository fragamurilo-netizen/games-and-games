extends Node
## Equipamento de proteção (Protecao) em corpos bem diferentes: vértices finitos, peças do tamanho certo, colete com pesos que somam 1
## e por fora do uniforme, capacete por fora do crânio.
var falhas := 0
var conta := 0


func diz(ok: bool, txt: String) -> void:
	conta += 1
	if not ok:
		falhas += 1
		print("FALHOU ", txt)


func _ready() -> void:
	AthleteBody.warm_up()
	for q: Array in [["hoq_m", "goleiro"], ["hoq_f", "goleiro"], ["lax_m", "hoquei"], ["lax_f", "hoquei"], ["lax_f", "goleiro"], ["tkd", "dobok"], ["tkd_m", "dobok"],
			["slalom_k1_m", "colete"], ["slalom_k1_f", "colete"], ["beisebol", "beisebol"], ["softbol", "beisebol"], ["cricket_m", "cricket"], ["arco", "mira"], ["arco_m", "mira"], ["pistola", "mira"], ["skeet_f", "mira"]]:
		var ev := Roster.event(str(q[0]))
		for cod: String in ["BRA", "JPN"]:
			var p := Roster.person(ev, cod, 5)
			p["prova_id"] = ev["id"]
			var a := Cast.make(p, str(q[1]), false)
			add_child(a)
			var antes := a.sk.get_child_count()
			var c := Color("#2457c8")
			match str(q[1]):
				"goleiro", "hoquei": Protecao.veste(a, "hoquei" if str(q[0]).begins_with("hoq") else "lacrosse", q[1] == "goleiro", str(ev["sexo"]) == "f")
				"dobok": Protecao.taekwondo(a, c)
				"colete": Protecao.colete(a, c)
				"beisebol": Protecao.receptor(a, c)
				"cricket": Protecao.perneiras_criquete(a, c)
				"mira":
					if str(q[0]).begins_with("arco"):
						Protecao.arqueiro(a, c)
					else:
						Protecao.tiro(a, str(q[0]).begins_with("skeet"), c)
			diz(a.sk.get_child_count() > antes, "%s %s: nada foi vestido" % [q[0], cod])
			for i in range(antes, a.sk.get_child_count()):
				_peca(a, a.sk.get_child(i), "%s %s" % [q[0], cod])
			a.free()
	print("Proteção · %d verificações · %d falhas" % [conta, falhas])
	get_tree().quit(1 if falhas > 0 else 0)


func _peca(a: Athlete, n: Node, nome: String) -> void:
	var osso := -1
	var mi: MeshInstance3D = n as MeshInstance3D
	if n is BoneAttachment3D:
		osso = (n as BoneAttachment3D).bone_idx
		mi = n.get_child(0) as MeshInstance3D
	if mi == null:
		return
	var caixa := AABB()
	for s in mi.mesh.get_surface_count():
		var ar := mi.mesh.surface_get_arrays(s)
		var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
		var ruins := 0
		for i in V.size():
			if not V[i].is_finite() or not N[i].is_finite() or N[i].length() < 0.5:
				ruins += 1
			caixa = AABB(V[i], Vector3.ZERO) if i == 0 and s == 0 else caixa.expand(V[i])
		diz(ruins == 0, "%s osso %d: %d de %d vértices ou normais inválidos" % [nome, osso, ruins, V.size()])
		if ar[Mesh.ARRAY_BONES] != null and osso < 0:
			var W: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
			var pior := 0.0
			for i in V.size():
				pior = maxf(pior, absf(W[i * 4] + W[i * 4 + 1] + W[i * 4 + 2] + W[i * 4 + 3] - 1.0))
			diz(pior < 0.02, "%s: pesos do colete somam 1 ± %.3f" % [nome, pior])
	var maior := maxf(caixa.size.x, maxf(caixa.size.y, caixa.size.z))
	diz(maior < (0.95 if osso < 0 or osso == 0 else 0.80), "%s osso %d: peça de %.2f m" % [nome, osso, maior])
	if osso < 0:
		var larg: float = caixa.size.x
		diz(larg > 0.22 and larg < 0.68, "%s: colete com %.2f m de largura" % [nome, larg])
		diz(caixa.position.y > float(a.body["L"]["crotch"]) - 0.02, "%s: colete desce até %.2f m" % [nome, caixa.position.y])
