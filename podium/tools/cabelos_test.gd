extends Node
## Monta todos os penteados em homem e mulher e confere a frente da cabeça. bash tools/run.sh cabelos_test [--so=rabo,coque]
## No cabelo preso: quanto do couro acima da testa fica sem fio (o rabo e a trança tinham uma falha careca no meio) e quanto
## do fio some dentro do crânio. Nos outros, só o fio muito fundo reprova: cacho e franja se apoiam na pele.
const LIMITE := 12.0          # % dos trechos mais de 1,5 mm abaixo da pele
const SEM_FIO := 9.0          # % do couro da frente a mais de 1 cm de um fio visível, no cabelo preso
const SUMIDO := 4.0           # % dos trechos abaixo da pele, no cabelo preso
const PRESOS := ["rabo", "rabo_alto", "tranca", "coque", "coque_baixo"]

func _ready() -> void:
	AthleteBody.warm_up()
	var so := PackedStringArray()
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--so="):
			so = q.substr(5).split(",")
	var falhas := 0
	for sexo: String in ["m", "f"]:
		var q := {"fem": 1.0 if sexo == "f" else 0.0, "idade": 25.0, "altura": 1.75, "musculo": 0.7, "gordura": 0.3, "etnia": {"caucasian": 1.0}, "genes": {}}
		var P := MhBase.morph(MhBase.target_weights(q))
		var J := {}
		for nome: String in MhBase._joints:
			J[nome] = MhBase._joint(P, nome)
		var eye := (J["l-eye"] as Vector3).y
		# couro da frente e do topo, com a normal de cada ponto
		var ids: PackedInt32Array = MhBase._parts["pele"]["v"]
		var tri: PackedInt32Array = MhBase._parts["pele"]["tri"]
		var alto := -1e9
		var baixo := 1e9
		var nrm := {}
		var meios: Array = []
		for i in range(0, tri.size(), 3):
			var a := ids[tri[i]]
			var b := ids[tri[i + 1]]
			var c := ids[tri[i + 2]]
			for v: int in [a, b, c]:
				alto = maxf(alto, P[v].y)
				baixo = minf(baixo, P[v].y)
			if P[a].y < eye + 0.035 or P[a].z < (J["head"] as Vector3).z - 0.02:
				continue
			var f := (P[b] - P[a]).cross(P[c] - P[a])
			for v: int in [a, b, c]:
				nrm[v] = (nrm.get(v, Vector3.ZERO) as Vector3) + f
			meios.append([(P[a] + P[b] + P[c]) / 3.0, f.normalized()])
		var H := alto - baixo
		var centro := (J["head"] as Vector3) + Vector3(0, 0.03, 0)
		var pts := PackedVector3Array()
		var ns := PackedVector3Array()
		for v: int in nrm:
			var n := (nrm[v] as Vector3).normalized()
			pts.append(P[v])
			ns.append(n if n.dot(P[v] - centro) > 0.0 else -n)
		for m: Array in meios:
			pts.append(m[0])
			ns.append(m[1] if (m[1] as Vector3).dot((m[0] as Vector3) - centro) > 0.0 else -(m[1] as Vector3))
		for estilo: String in AthleteBody.FIOS:
			if not so.is_empty() and not estilo in so:
				continue
			var spec := {"sexo": sexo, "cabelo": estilo, "altura": H, "retrato": {"fase": 1.0, "volume": 0.2, "onda": 0.3, "risca": 0.2}}
			var r := HairCards.build(AthleteBody.FIOS[estilo], P, J, H, Color(0.1, 0.07, 0.05), 0.0, spec)
			var pos: PackedVector3Array = r["arrays"][Mesh.ARRAY_VERTEX]
			var cu: PackedFloat32Array = r["arrays"][Mesh.ARRAY_CUSTOM0]
			var ruim := 0 if _valid_lods(r, pos.size()) else 1
			if ruim > 0:
				print("FALHA no nível de detalhe de ", estilo)
			for p in pos:
				if not p.is_finite():
					ruim += 1
			var conta := 0
			var some := 0                                  # trecho abaixo da pele, mesmo que por pouco: não se vê
			var coberto := PackedByteArray()
			coberto.resize(pts.size())
			var dentro := 0
			# a cobertura só vale com todos os trechos; nos outros penteados uma amostra basta
			var preso: bool = AthleteBody.FIOS[estilo] in PRESOS
			var passo := 1 if preso else maxi(1, pos.size() / 2 / 5000)
			for k in range(0, pos.size() / 2 - 1, passo):
				var i := k * 2
				# só trechos da mesma fita, já fora da raiz
				if cu[i * 4] != cu[(i + 2) * 4] or cu[i * 4 + 1] < 0.06 or cu[(i + 2) * 4 + 1] <= cu[i * 4 + 1]:
					continue
				var m := (pos[i] + pos[i + 1] + pos[i + 2] + pos[i + 3]) * 0.25
				if m.y < eye + 0.06 or m.z < centro.z + 0.02:
					continue
				var melhor := 0.0009
				var h := 9.0
				var perto := PackedInt32Array()
				for j in pts.size():
					var d := pts[j].distance_squared_to(m)
					if d < 0.0001:
						perto.append(j)
					if d < melhor:
						melhor = d
						h = (m - pts[j]).dot(ns[j])
				if h < 9.0:
					conta += 1
					dentro += 1 if h < -0.0015 else 0
					some += 1 if h < -0.0002 else 0
				if h > -0.0002:
					for j in perto:
						coberto[j] = 1
			var pc := 100.0 * dentro / maxf(conta, 1)
			var couro := 0
			var nu := 0
			for j in pts.size():
				var az := absf(atan2(pts[j].x, pts[j].z - centro.z))
				if pts[j].y > eye + 0.075 and az < 0.5:
					couro += 1
					nu += 1 - coberto[j]
			var falta := 100.0 * nu / maxf(couro, 1)
			var fundo := 100.0 * some / maxf(conta, 1)
			var mal := ruim > 0 or pc > LIMITE or (preso and (falta > SEM_FIO or fundo > SUMIDO))
			falhas += 1 if mal else 0
			print("%s %-14s %6d pontos  %4.1f%% fundo, %4.1f%% sob a pele%s%s" % [sexo, estilo, pos.size(), pc, fundo, ", %4.1f%% do couro da frente sem fio" % falta if preso else "", "  FALHA" if mal else ""])
	print("cabelos: %d falhas" % falhas)      # o CI procura " 0 falhas"
	get_tree().quit(1 if falhas > 0 else 0)


## A silhueta usa os mesmos vértices em todos os níveis. O índice
## da camada distante precisa referenciar a malha deformada do corte.
func _valid_lods(surface: Dictionary, count: int) -> bool:
	var indices: PackedInt32Array = surface["arrays"][Mesh.ARRAY_INDEX]
	var last := indices.size()
	if last == 0 or last % 3 != 0:
		return false
	var levels: Dictionary = surface["lods"]
	for size: float in levels:
		var lighter: PackedInt32Array = levels[size]
		if lighter.is_empty() or lighter.size() % 3 != 0 or lighter.size() >= last:
			return false
		for i in lighter:
			if i < 0 or i >= count:
				return false
		last = lighter.size()
	return true
