class_name Garment
extends RefCounted
## Malha das roupas. Sai do molde justo do MakeHuman, recortado por peça, com a barra puxada para
## baixo (camisa por fora, quimono, saia) e uma subdivisão lisa. O que é igual para todo mundo
## (triângulos, pesos, vizinhos) fica pronto em _topo; build() só muda posições.
##
## Peças: "cima_j" e "baixo_j" coladas, "cima_s" e "baixo_s" soltas, "saia".

const GiBelt := preload("res://scripts/athlete/gi_belt.gd")
const RINGS := 7
const REGATA := "_regata"
static var _topo: Dictionary = {}
static var _mutex := Mutex.new()


## Prepara as peças a partir de um corpo de referência (t e arm por índice do molde).
static func warm_up(tq: PackedFloat32Array, arm: PackedFloat32Array, head: PackedFloat32Array, foot: PackedFloat32Array, xs: PackedFloat32Array, ref := PackedVector3Array()) -> void:
	if not ref.is_empty():
		_liga(ref, arm)
	var pd: Dictionary = MhBase._parts["justa"]
	var v: PackedInt32Array = pd["v"]
	var idx: PackedInt32Array = pd["idx"]
	for kind: String in ["cima_j", "cima_s", "baixo_j", "baixo_s", "saia"]:
		var tris := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var keep := true
			for k in 3:
				var i := v[idx[t + k]]
				var limb := arm[i] > 0.5
				match kind:
					"cima_j": keep = keep and head[i] < 0.6 and (limb or tq[i] > -0.42)
					"cima_s": keep = keep and head[i] < 0.6 and (limb or tq[i] > 0.10)
					"saia": keep = keep and not limb and tq[i] > 0.27 and tq[i] < 0.52
					_: keep = keep and not limb and tq[i] < 0.66 and foot[i] < 0.6
			if keep:
				tris.append_array([v[idx[t]], v[idx[t + 1]], v[idx[t + 2]]])
		_topo[kind] = _make(tris, tq, arm, xs, kind == "cima_s" or kind == "saia", kind == "saia")
		if kind.begins_with("cima"):
			_topo[kind + REGATA] = _solta_axila(_topo[kind], tq)
	_topo[GiBelt.TAG] = GiBelt.topology(_topo["cima_s"], RINGS)


# O molde justo do MakeHuman foi feito para vestir por cima: passa 5 a 13 mm fora da pele, e toda roupa nascia sobrevoando.
# Cada ponto dele guarda os três pontos da pele mais próximos, medidos uma vez no corpo de referência.
static var _perto := PackedInt32Array()
static var _peso := PackedFloat32Array()


static func _liga(P: PackedVector3Array, arm: PackedFloat32Array) -> void:
	const LADO := 0.035
	var celas := {}
	for i in (MhBase._parts["pele"]["v"] as PackedInt32Array):
		var c := Vector3i((P[i] / LADO).floor())
		if not celas.has(c):
			celas[c] = PackedInt32Array()
		celas[c].append(i)
	var jv: PackedInt32Array = MhBase._parts["justa"]["v"]
	_perto.resize(jv.size() * 3)
	_peso.resize(jv.size() * 3)
	_perto.fill(-1)
	for k in jv.size():
		var i := jv[k]
		var c := Vector3i((P[i] / LADO).floor())
		var ds := Vector3(9, 9, 9)
		var quem := Vector3i(-1, -1, -1)
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					for j: int in celas.get(c + Vector3i(x, y, z), PackedInt32Array()):
						if (arm[j] > 0.5) != (arm[i] > 0.5):
							continue
						var d := P[i].distance_squared_to(P[j])
						if d < ds.x:
							ds = Vector3(d, ds.x, ds.y)
							quem = Vector3i(j, quem.x, quem.y)
						elif d < ds.y:
							ds = Vector3(ds.x, d, ds.y)
							quem = Vector3i(quem.x, j, quem.y)
						elif d < ds.z:
							ds.z = d
							quem.z = j
		var soma := 0.0
		for e in 3:
			if quem[e] >= 0:
				_perto[k * 3 + e] = quem[e]
				_peso[k * 3 + e] = 1.0 / (ds[e] + 2e-5)
				soma += _peso[k * 3 + e]
		for e in 3:
			_peso[k * 3 + e] /= maxf(soma, 1e-6)


## O molde encostado na pele desta pessoa. Onde o pano faz ponte (entre os seios, na virilha, na axila) ele continua esticado.
static func encosta(P: PackedVector3Array, N_pele: PackedVector3Array, N_molde: PackedVector3Array) -> PackedVector3Array:
	var out := P.duplicate()
	if _perto.is_empty():
		return out
	var jv: PackedInt32Array = MhBase._parts["justa"]["v"]
	for k in jv.size():
		var i := jv[k]
		var d := 0.0
		var n := Vector3.ZERO
		for e in 3:
			var j := _perto[k * 3 + e]
			if j >= 0:
				d += (P[i] - P[j]).dot(N_pele[j]) * _peso[k * 3 + e]
				n += N_pele[j] * _peso[k * 3 + e]
		if d > 0.0:
			out[i] = P[i] - n * minf(d, 0.016) * smoothstep(0.50, 0.88, n.dot(N_molde[i]))
	return out


## A mesma peça sem manga. O corpo prende o pano da axila até dois terços ao braço; numa regata isso abria uma aba do lado
## do peito quando o cotovelo ia para trás. Aqui a lateral fica com o tórax e só a alça, no alto, acompanha o ombro.
static func _solta_axila(tp: Dictionary, tq: PackedFloat32Array) -> Dictionary:
	var out := tp.duplicate()
	var bo: PackedInt32Array = (tp["bones"] as PackedInt32Array).duplicate()
	var we: PackedFloat32Array = (tp["weights"] as PackedFloat32Array).duplicate()
	var sk: PackedByteArray = (tp["skin"] as PackedByteArray).duplicate()
	var cage: PackedInt32Array = tp["cage"]
	var ri: PackedInt32Array = tp["ri"]
	var rw: PackedFloat32Array = tp["rw"]
	var start: PackedInt32Array = tp["start"]
	var bracos: Array = []
	for b: int in [AthleteBody.Bn.BRACO_E, AthleteBody.Bn.BRACO_D]:
		bracos.append_array([b, b + 1, b + 2])
	for i in int(tp["n"]):
		var t := 0.0
		for r in range(start[i], start[i + 1]):
			t += tq[cage[ri[r]]] * rw[r]
		var fica := lerpf(0.16, 1.0, smoothstep(0.72, 0.95, t))
		var sobra := 0.0
		var peito := -1
		for k in 4:
			var j := i * 4 + k
			if bo[j] in bracos and we[j] > 0.0:
				sobra += we[j] * (1.0 - fica)
				we[j] *= fica
			elif bo[j] == AthleteBody.Bn.PEITO and we[j] > 0.0:
				peito = j
		if sobra <= 0.0:
			continue
		if peito < 0:
			# sem o tórax entre os quatro ossos: ele entra no lugar do mais leve
			peito = i * 4
			for k in 4:
				if we[i * 4 + k] < we[peito]:
					peito = i * 4 + k
			sobra += we[peito]
			bo[peito] = AthleteBody.Bn.PEITO
			we[peito] = 0.0
		we[peito] += sobra
		for k in 4:
			sk[i * 8 + k] = bo[i * 4 + k]
			sk[i * 8 + 4 + k] = int(round(we[i * 4 + k] * 255.0))
	out["bones"] = bo
	out["weights"] = we
	out["skin"] = sk
	return out


static func _make(tris: PackedInt32Array, tq: PackedFloat32Array, arm: PackedFloat32Array, xs: PackedFloat32Array, extrude: bool, saia := false) -> Dictionary:
	# gaiola: vértices do molde usados e, se for o caso, anéis abaixo da borda
	var id := {}
	var cage := PackedInt32Array()       # índice no molde
	var ring := PackedInt32Array()       # 0 no molde, 1..RINGS puxados
	var T := PackedInt32Array()
	for i in tris:
		if not id.has(i):
			id[i] = cage.size()
			cage.append(i)
			ring.append(0)
		T.append(int(id[i]))
	if extrude:
		var seen := {}
		for t in range(0, T.size(), 3):
			for k in 3:
				seen[Vector2i(T[t + k], T[t + (k + 1) % 3])] = true
		var low := {}
		var mid := 0.40                  # a borda de cima da saia não desce
		var edges: Array = []
		for e: Vector2i in seen:
			if not seen.has(Vector2i(e.y, e.x)) and arm[cage[e.x]] < 0.5 and arm[cage[e.y]] < 0.5 and tq[cage[e.x]] < mid and tq[cage[e.y]] < mid:
				edges.append(e)
				low[e.x] = 0
				low[e.y] = 0
		var at := {}
		for a: int in low:
			at[Vector2i(a, 0)] = a
			for r in RINGS:
				at[Vector2i(a, r + 1)] = cage.size()
				cage.append(cage[a])
				ring.append(r + 1)
		for e: Vector2i in edges:
			for r in RINGS:
				var a0: int = at[Vector2i(e.x, r)]
				var b0: int = at[Vector2i(e.y, r)]
				var a1: int = at[Vector2i(e.x, r + 1)]
				var b1: int = at[Vector2i(e.y, r + 1)]
				T.append_array([b0, a0, a1, b0, a1, b1])
	# subdivisão de Loop: cada vértice novo é uma mistura fixa dos da gaiola
	var nc := cage.size()
	var opp := {}
	for t in range(0, T.size(), 3):
		for k in 3:
			var a := T[t + k]
			var b := T[t + (k + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not opp.has(key):
				opp[key] = []
			(opp[key] as Array).append(T[t + (k + 2) % 3])
	var nb: Array = []
	var bnb: Array = []
	for i in nc:
		nb.append([])
		bnb.append([])
	var eid := {}
	var ne := nc
	for e: Vector2i in opp:
		(nb[e.x] as Array).append(e.y)
		(nb[e.y] as Array).append(e.x)
		if (opp[e] as Array).size() == 1:
			(bnb[e.x] as Array).append(e.y)
			(bnb[e.y] as Array).append(e.x)
		eid[e] = ne
		ne += 1
	var start := PackedInt32Array([0])
	var ri := PackedInt32Array()
	var rw := PackedFloat32Array()
	for i in nc:
		if (bnb[i] as Array).size() == 2:
			ri.append_array([i, bnb[i][0], bnb[i][1]])
			rw.append_array([0.75, 0.125, 0.125])
		elif not (bnb[i] as Array).is_empty() or (nb[i] as Array).size() < 3:
			ri.append(i)
			rw.append(1.0)
		else:
			var n := (nb[i] as Array).size()
			var be := 3.0 / 16.0 if n == 3 else 3.0 / (8.0 * n)
			ri.append(i)
			rw.append(1.0 - be * n)
			for j: int in nb[i]:
				ri.append(j)
				rw.append(be)
		start.append(ri.size())
	for e: Vector2i in opp:
		var o: Array = opp[e]
		if o.size() == 2:
			ri.append_array([e.x, e.y, o[0], o[1]])
			rw.append_array([0.375, 0.375, 0.125, 0.125])
		else:
			ri.append_array([e.x, e.y])
			rw.append_array([0.5, 0.5])
		start.append(ri.size())
	var F := PackedInt32Array()
	for t in range(0, T.size(), 3):
		var m: Array = []
		for k in 3:
			var a := T[t + k]
			var b := T[t + (k + 1) % 3]
			m.append(eid[Vector2i(mini(a, b), maxi(a, b))])
		F.append_array([T[t], m[0], m[2], m[0], T[t + 1], m[1], m[2], m[1], T[t + 2], m[0], m[1], m[2]])
	# A saia acompanha metade do giro da coxa. A barra da camisa só um pouco: presa à perna, ela subia de lado como uma aba.
	var coxa := 0.50 if saia else 0.24
	# ossos e pesos, vizinhos em bytes para a placa de vídeo
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var sk := PackedByteArray()
	sk.resize(ne * 8)
	for i in ne:
		var acc := {}
		for r in range(start[i], start[i + 1]):
			var c := cage[ri[r]]
			# a barra puxada acompanha um pouco a coxa do seu lado
			var side := 0.0
			if ring[ri[r]] > 0:
				side = coxa * smoothstep(0.0, 1.0, float(ring[ri[r]]) / RINGS) * smoothstep(0.02, 0.12, absf(xs[c]))
				var th := AthleteBody.Bn.COXA_E if xs[c] > 0.0 else AthleteBody.Bn.COXA_D
				acc[th] = float(acc.get(th, 0.0)) + side * rw[r]
			for k in 4:
				var w := MhBase._weights[c * 4 + k] * rw[r] * (1.0 - side)
				if w > 0.0:
					var b := MhBase._bones[c * 4 + k]
					while b >= 19:
						b = int(AthleteBody.Bn.PARENTS[b])
					acc[b] = float(acc.get(b, 0.0)) + w
		var ks := acc.keys()
		ks.sort_custom(func(x: int, y: int) -> bool: return acc[x] > acc[y])
		var tot := 0.0
		for k in mini(4, ks.size()):
			tot += float(acc[ks[k]])
		for k in 4:
			var b := int(ks[k]) if k < ks.size() else 0
			var w := float(acc[b]) / tot if k < ks.size() else 0.0
			bo.append(b)
			we.append(w)
			sk[i * 8 + k] = b
			sk[i * 8 + 4 + k] = int(round(w * 255.0))
	var adj := PackedInt32Array()
	adj.resize(ne * 16)
	adj.fill(-1)
	var cnt := PackedInt32Array()
	cnt.resize(ne)
	for t in range(0, F.size(), 3):
		for k in 3:
			var a := F[t + k]
			if cnt[a] < 8:
				adj[a * 16 + cnt[a] * 2] = F[t + (k + 1) % 3]
				adj[a * 16 + cnt[a] * 2 + 1] = F[t + (k + 2) % 3]
				cnt[a] += 1
	return {"cage": cage, "ring": ring, "start": start, "ri": ri, "rw": rw, "idx": F, "bones": bo, "weights": we, "n": ne,
		"skin": sk, "adj": adj.to_byte_array()}


## Perfil frontal do manequim em seções de 1/24 do tronco. Nas peças
## soltas o tecido passa sobre os volumes vizinhos, em vez de entrar nos
## sulcos da pele. O mesmo perfil veste qualquer proporção de corpo.
static func _front(P: PackedVector3Array, arm: PackedFloat32Array, cage: PackedInt32Array, crotch: float, torso: float, u: float) -> PackedFloat32Array:
	var depth := PackedFloat32Array()
	depth.resize(32)
	for i in cage:
		var row := roundi((P[i].y - crotch) * 24.0 / torso) + 6
		if row >= 0 and row < depth.size() and arm[i] < 0.35 and absf(P[i].x) < 0.135 * u:
			depth[row] = maxf(depth[row], P[i].z)
	# Entre duas fileiras do molde o tecido continua apoiado na fileira
	# superior. No peito a descida é mais gradual que na braguilha.
	for i in range(depth.size() - 2, 0, -1):
		var pitch := 0.009 if i > 14 else 0.016
		depth[i] = maxf(depth[i], depth[i + 1] - pitch * u)
	var smooth := depth.duplicate()
	for i in range(1, depth.size() - 1):
		smooth[i] = 0.25 * (depth[i - 1] + depth[i + 1]) + 0.5 * depth[i]
	return smooth


## Profundidade do corpo logo abaixo e logo acima da virilha: a reta que a frente de uma peça colada segue.
static func _reta_da_frente(P: PackedVector3Array, arm: PackedFloat32Array, cage: PackedInt32Array, crotch: float, torso: float, u: float) -> Vector2:
	var r := Vector2.ZERO
	for i in cage:
		if arm[i] > 0.35 or absf(P[i].x) > 0.115 * u:
			continue
		var t := (P[i].y - crotch) / torso
		if absf(t + 0.21) < 0.035:
			r.x = maxf(r.x, P[i].z)
		elif absf(t - 0.21) < 0.035:
			r.y = maxf(r.y, P[i].z)
	return r if r.x > 0.0 and r.y > 0.0 else Vector2.ZERO


## Maior raio medido no braço ou na coxa, no meio do segmento.
## A folga segue a circunferência do atleta mesmo em braços curtos e largos.
static func _girth(P: PackedVector3Array, arm: PackedFloat32Array, cage: PackedInt32Array, L: Dictionary, upper: bool, u: float) -> float:
	var a: Vector3 = L["sh_l" if upper else "hp_l"]
	var b: Vector3 = L["el_l" if upper else "kn_l"]
	var axis := b - a
	var longest := 0.0
	var sq := axis.length_squared()
	for i in cage:
		if P[i].x <= 0.0 or (arm[i] > 0.5) != upper:
			continue
		var offset := P[i] - a
		var along := offset.dot(axis) / sq
		if along > 0.36 and along < 0.64:
			longest = maxf(longest, (offset - along * axis).length_squared())
	return clampf(sqrt(longest) / u, 0.042 if upper else 0.075, 0.079 if upper else 0.135)


## Centro e raio da copa do boné. A altura do atleta sozinha não
## determina a largura da testa nem a distância da testa à nuca.
static func _crown(P: PackedVector3Array, L: Dictionary) -> Vector3:
	var hd: Vector3 = L["head"]
	var eye := float(L["eye_y"]) - hd.y
	var top := float(L["H"]) - hd.y
	var size := float(L["H"]) / 1.75
	var origin := Vector3(0, eye + 0.030 * size, 0.0)
	var crown := PackedVector3Array()
	var back := 0.0
	var front := 0.0
	for i in (MhBase._parts["pele"]["v"] as PackedInt32Array):
		var q := P[i] - hd
		if q.y > eye + 0.010 * size:
			crown.append(q)
			back = minf(back, q.z)
			front = maxf(front, q.z)
	origin.z = (back + front) * 0.5
	var radius := top * 0.475
	for q in crown:
		var d := (q - origin) / Vector3(1.09, 1.11, 1.38)
		radius = maxf(radius, d.length() + 0.005 * size)
	return Vector3(radius, origin.y, origin.z)


## Uma peça vestida em alguém. P e N: molde do corpo e normais. o: folga, barra, manga, perna, cinto.
static func build(kind: String, P: PackedVector3Array, N: PackedVector3Array, L: Dictionary, o: Dictionary) -> Dictionary:
	var tp: Dictionary = _topo[kind]
	var cage: PackedInt32Array = tp["cage"]
	var ring: PackedInt32Array = tp["ring"]
	var nc := cage.size()
	var slack := float(o.get("folga", 0.0))
	var hem := float(o.get("barra", 0.0))
	var sleeve := float(o.get("manga", 0.3))
	var leg := float(o.get("perna", 0.3))
	var belt := bool(o.get("cinto", false))
	var part := 0 if kind.begins_with("cima") else (1 if kind.begins_with("baixo") else 2)
	if part == 0 and bool(o.get("casco", false)):
		L["copa"] = _crown(P, L)
	var arm: PackedFloat32Array = AthleteBody._topo["arm"]
	var torso := float(L["torso"])
	var crotch := float(L["crotch"])
	var u := float(L["H"]) / 1.75
	var pr := _profile(P, L, cage, ring) if slack > 0.0 and part != 1 else {}
	var cz := float(pr.get("cz", 0.0))
	var front := _front(P, arm, cage, crotch, torso, u) if slack > 0.0 and part != 2 else PackedFloat32Array()
	var liso := _reta_da_frente(P, arm, cage, crotch, torso, u) if slack <= 0.0 and part != 2 else Vector2.ZERO
	var fabric: Vector3 = o.get("tecido", Vector3(1.0, 1.0, 0.69))
	var tucked := bool(o.get("por_dentro", false))
	var waist := float(o.get("cintura", 0.3))
	var fit := clampf(float(o.get("caimento", 0.0)), -1.0, 1.0)
	var neck: Vector4 = o.get("decote", Vector4(0.11, 0, 0.42, 0.72))
	var gi := belt and part == 0 and sleeve > 0.0 and slack > 0.0
	var style := int(o.get("street_style", 0))
	var keeper := part == 0 and bool(o.get("cotoveleiras", false))
	var satin := bool(o.get("cetim", false))
	var short_leg := leg < 0.60 and not satin and style == 0
	var winter := int(o.get("winter_cut",0))
	var snowboard := winter == 2
	var bonded := fabric.z <= 0.001 and slack <= 0.0
	var under_shirt := part == 1 and slack > 0.0 and not tucked and not belt and bool(o.get("tem_cima", true)) and float(o.get("folga_cima", 0.0)) > 0.0
	var curve := float(o.get("recorte_perna", 0.0))
	var canvas := gi and not bool(o.get("dobok", false))
	var gi_pants := belt and part == 1 and sleeve > 0.0 and not bool(o.get("dobok", false))
	var broad := gi or style in [1, 2, 3]
	var cz_cintura := float((L["hp_l"] as Vector3).z)
	var size := _girth(P, arm, cage, L, part == 0, u) if slack > 0.0 and part != 2 else 0.0
	var C := PackedVector3Array()
	var c0 := PackedVector4Array()
	var c1 := PackedVector4Array()
	var ex := PackedVector2Array()       # distância livre, folga até a pele
	C.resize(nc)
	c0.resize(nc)
	c1.resize(nc)
	ex.resize(nc)
	var off := (0.0026 if part == 1 else (0.0034 if part == 0 else 0.004)) * u
	if slack == 0.0:
		if not bonded:
			off = (0.0016 if part == 1 else 0.0019) * u      # malha colada encosta na pele; a pele já recua debaixo dela
		off += (0.0028 if fit > 0 else 0.0004) * fit * u
	# Distância extra à pele, em milímetros. Não muda a largura do
	# decote, o comprimento da peça nem a amplitude da simulação.
	var extra := clampf(float(o.get("afastamento_mm", 0.0)), 0.0, 6.0) * 0.001
	var hem_y := crotch + (minf(hem, 0.06) - (0.0 if gi else 0.03)) * torso
	if gi_pants:
		# Raio da coxa no molde individual, com as duas camadas da
		# calça por baixo da aba. É usado também durante a flexão.
		var hip: Vector3 = L["hp_l"]
		var thigh: Vector3 = L["kn_l"] - hip
		var radii := PackedFloat32Array()
		for index in cage:
			var local := P[index] - hip
			var along := local.dot(thigh) / thigh.length_squared()
			if P[index].x > 0.0 and along > 0.27 and along < 0.49:
				radii.append((local - thigh * along).length() / u)
		radii.sort()
		# O máximo isolado inclui a dobra da virilha e afasta a aba.
		var radius := radii[int(radii.size() * 0.41)] if not radii.is_empty() else size
		L["gi_support"] = clampf(radius + 0.006, 0.094, 0.111)
	for r in nc:
		var i := cage[r]
		var p := P[i]
		if ring[r] > 0:
			# anel puxado: desce reto da borda, seguindo o contorno do quadril, um pouco aberto
			var k := float(ring[r]) / RINGS
			var y := lerpf(p.y, hem_y, k)
			var d := Vector2(p.x, p.z - cz)
			var th := atan2(d.y, d.x)
			var body := _radius(pr["quadril"], th)
			# A saia usa uma pala firme. Na camisa a projeção do quadril
			# só entra perto da barra, sem formar abas laterais.
			var hips := lerpf(_radius(pr["borda"], th), body, smoothstep(0.0, 0.8, k))
			# o primeiro anel continua de onde o corte da camisa deixou a borda, sem degrau para fora
			var tb := (p.y - crotch) / torso
			var tube0 := _radius(pr["peito"], th) * lerpf(1.0, 0.985, smoothstep(0.68, 0.2, tb)) + 0.006 * u * slack
			var fit0 := d.length() + (0.007 + 0.011 * slack) * u
			var edge := lerpf(d.length(), lerpf(fit0, maxf(tube0, fit0), clampf(0.10 + 0.30 * (slack - 0.4), 0.06, 0.75)), 0.9 * clampf(slack, 0.0, 1.0)) + 0.004 * u
			var rad := maxf(lerpf(edge, hips + (0.007 + 0.008 * slack) * u, smoothstep(0.0, 0.95, k)), d.length() * (1.0 - k) + 0.003) + 0.003 * u * slack * k
			if part == 2:
				# Pregas prensadas. A bainha abre em leque, presa no quadril.
				var pleat := th * 11.0 + 0.18 * k
				var rib := sin(pleat) + 0.28 * sin(pleat * 2.0 - 0.7)
				rad = hips + (0.007 + (0.044 + fit * 0.015) * k + 0.020 * rib * smoothstep(0.06, 0.75, k)) * u
				y += (0.003 * rib - 0.007 * sin(th)) * k * u
			elif belt:
				# Duas abas do judogi caem sobrepostas. A costura lateral
				# encurta perto da coxa e a dobra da frente segue a lapela.
				var fold := smoothstep(0.0, 0.6, k) * cos(8.0 * th + 0.18)
				rad = maxf(d.length() + 0.008, hips + 0.010) + ((0.016 + 0.007 * fit) * k + 0.005 * fold) * u
				y += (0.019 * pow(absf(cos(th)), 8.0) - 0.006 * sin(th)) * k * u
				if canvas:
					# Folga na lateral da aba para cobrir a calça no quadril.
					var opening := smoothstep(0.18, 0.90, k)
					var side := pow(absf(cos(th)), 3.0)
					var flare := 0.007 + 0.003 * fit + 0.027 * side + 0.002 * sin(13.0 * th)
					rad = hips + u * (0.012 + flare * opening + 0.003 * fold)
					# A lapela esquerda continua até a barra e dobra sobre
					# a aba direita. A fenda lateral termina acima da coxa.
					var overlap := d.x / u + 0.099 - 0.064 * (y - crotch) / torso
					var lap := 1.0 - smoothstep(0.0, 0.029, absf(overlap - 0.009))
					rad += lap * 0.006 * u * smoothstep(0.0, 0.08, d.y)
					y += 0.012 * pow(absf(cos(th)), 18.0) * opening * u
			else:
				# Pequenas ondulações que continuam até a barra livre.
				rad += 0.005 * u * slack * sin(th * 9.0 + k) * smoothstep(0.0, 0.75, k)
				y -= (0.010 - 0.007 * sin(th)) * k * u
				# A barra dianteira cobre o volume da segunda camada na passada.
				rad += 0.006 * u * slack * k * maxf(0.0, sin(th))
				# As costas são mais compridas, com fendas laterais mais curtas.
				y += (0.008 * pow(absf(cos(th)), 8.0) - 0.010 * maxf(0.0, -sin(th))) * k * u
			rad += extra
			C[r] = Vector3(cos(th) * rad, y, cz + sin(th) * rad)
			# As estampas partem do mesmo ponto na fileira original e na aba.
			c0[r] = Vector4(p.x / float(L["sh_x"]), p.z - float(L["neck_z"]), 0, 0)
			c1[r] = Vector4(0, 0, maxf(hem + 0.001, (y - crotch) / torso) if gi else (y - crotch) / torso, 0)
			var movement := 0.018 + k * (0.058 if part == 2 or belt else 0.027) * clampf(slack, 0.5, 1.4)
			if canvas:
				movement = 0.009 + 0.037 * k * slack * (1.0 - 0.49 * absf(cos(th)))
			ex[r] = Vector2(movement * u, 1.0 + 8.0 * k)
			continue
		var cc := AthleteBody.customs(i, p, L)
		c0[r] = cc[0]
		c1[r] = cc[1]
		var t: float = c1[r].z
		var s := "l" if p.x > 0.0 else "r"
		# por baixo da camisa o calção fica rente à pele, para não furá-la
		var q := p + N[i] * (off + slack * 0.007 * u * (smoothstep(0.24, 0.07, t) if part == 1 else 1.0))
		var free := 0.0
		if slack > 0.0 or part == 2:
			if arm[i] > 0.5:
				var al: float = c1[r].x
				var on := AthleteBody._axis_point(p, L["sh_" + s], L["el_" + s], L["wr_" + s])
				var dv := p - on
				var rr := dv.length()
				# manga: abre até a boca; as compridas afinam até o punho, menos as de quimono
				var taper := lerpf(0.44, 0.10, smoothstep(1.2, 1.6, slack))
				var opening := smoothstep(0.02, maxf(minf(sleeve, 0.5), 0.1), al)
				# A manga acompanha a seção local. Usar só o maior raio do braço
				# fazia a boca das camisas abrir em cone, sobretudo nos atletas fortes.
				var cut := lerpf(size * 0.93, size * 0.80, opening) + (0.015 if belt else 0.005) * slack
				if style in [1, 2]:
					cut += 0.010 * opening
				cut = minf(cut, (rr / u) + (0.035 if belt else (0.020 if broad else 0.012)) * slack + 0.005)
				var want := (cut + 0.004 * fit + 0.002) * u * (1.0 - taper * smoothstep(0.5, 1.0, al))
				if rr > 1e-4:
					var ease := (0.0045 + 0.006 * slack) * u
					q = q.lerp(on + dv / rr * maxf(rr + ease, want), smoothstep(0.0, 0.16, al))
				free = smoothstep(0.0, maxf(minf(sleeve, 0.7), 0.12), al) * (0.012 + 0.026 * slack)
				# Punho duplo. Nas mangas longas a costura fecha o corte.
				var cuff := 1.0 - smoothstep(0.0, 0.044, absf(sleeve - al))
				q += N[i] * cuff * 0.0032 * u
				if not broad and sleeve <= 0.48:
					# O punho assenta no lado externo do braço. As duas
					# dobras junto à costura cedem no sentido da cava.
					var support := smoothstep(-0.013, 0.039, signf(p.x) * dv.x / u)
					var edge := 1.0 - smoothstep(0.0, 0.15, absf(al - sleeve))
					var seam := sin(atan2(dv.z, dv.x) * 4.0 + 6.0 * al)
					q += N[i] * u * edge * (0.0018 * seam - 0.0021 - 0.0051 * support)
					free *= 1.0 - 0.17 * edge * support
				if broad:
					q.y -= opening * (0.009 if gi else 0.014) * u
					q += N[i] * u * 0.004 * sin(47.0 * al + p.z * 12.0) * opening * (1.0 - cuff)
				free *= (1.0 - 0.68 * cuff) / maxf(fabric.x, 1.0)
				# O cotovelo dobra dentro da manga. A manga longa tem
				# margem para fechar, sem prender a boca do quimono.
				var elbow := 1.0 - smoothstep(0.015, 0.107, absf(al - 0.5))
				q += N[i] * (0.003 * u * elbow)
				free *= 1.0 - 0.32 * elbow
				if canvas:
					# Pano denso no lado de fora do cotovelo. As pregas
					# longitudinais sobram entre punho e antebraço.
					var angle := atan2(dv.z, dv.x)
					var flutes := sin(7.0 * angle + 4.1 * al) + 0.53 * cos(11.0 * angle - 6.2 * al)
					var forearm := smoothstep(0.32, 0.66, al) * (1.0 - 0.72 * cuff)
					q += N[i] * u * ((0.0041 * forearm + 0.0011) * flutes - 0.0026 * cuff)
					free *= 1.0 - 0.20 * forearm
				if winter > 0:
					# A jaqueta fecha no punho mas tem reserva de volume
					# sobre a dobra do cotovelo. O macacão acompanha o braço.
					var outer_arm := 1.0 - smoothstep(-0.019,0.015,dv.z/u)
					var forearm := 1.0 - smoothstep(0.098,0.162,absf(al-0.60))
					var wrist_lock := smoothstep(0.79,0.95,al)
					var padding := outer_arm * forearm
					var room := 0.0046*opening + 0.0034*elbow if snowboard else 0.0047*padding
					q += N[i]*u*room*(1.0-wrist_lock)
					free *= (1.0-0.62*wrist_lock)*(0.76 if snowboard else 0.32)
				if keeper:
					# A espuma segue a face de fora do cotovelo sem repuxar
					# a parte interna. O punho estreito entra sob a luva.
					var shell := 1.0 - smoothstep(0.073, 0.144, absf(al - 0.535))
					var outer := 1.0 - smoothstep(-0.016, 0.032, dv.z / u)
					var wrist := smoothstep(0.63, 0.92, al)
					q += N[i] * (0.0065 * shell * outer - 0.003 * wrist) * u
					free *= 1.0 - 0.53 * maxf(shell, wrist)
			elif part == 0:
				var d := Vector2(p.x, p.z - cz)
				var rr2 := d.length()
				var th := atan2(d.y, d.x)
				if t < 0.68 and rr2 > 1e-4:
					# corte da camisa: entre o corpo com folga e o tubo reto que desce do peito.
					# Quanto mais larga a peça, mais perto do tubo; as justas acompanham a cintura.
					var tube := _radius(pr["peito"], th) * lerpf(1.0, 0.985, smoothstep(0.68, 0.2, t)) + 0.006 * u * slack
					var drape := rr2 + (0.007 + 0.012 * slack) * u
					var want2 := lerpf(drape, maxf(tube, drape), clampf(0.12 + 0.52 * (slack - 0.4), 0.06, 0.80))
					want2 = maxf(want2, rr2 + 0.004)
					if belt:
						want2 = lerpf(rr2 + 0.006, want2, smoothstep(0.02, 0.22, absf(t - 0.24)))
					q = q.lerp(Vector3(d.x / rr2 * want2, p.y, cz + d.y / rr2 * want2), smoothstep(0.68, 0.50, t) * clampf(slack, 0.0, 1.0) * 0.9)
				# A barra solta balança de 4 a 6 cm na corrida. No peito e nas costas o pano só desliza.
				free = smoothstep(0.80, 0.25, t) * (0.010 + 0.022 * slack) + 0.004 * smoothstep(0.95, 0.8, t)
				if not broad and winter == 0:
					free += 0.024 * slack * smoothstep(0.46, 0.10, t)
				if not belt:
					# O recorte das costas cai desde as escápulas.
					# Pequenas pregas verticais encontram a costura da
					# lateral antes de se abrirem na cintura.
					var side_panel := smoothstep(0.035, 0.130, absf(p.x) / u)
					var mid := smoothstep(0.16, 0.39, t) * (1.0 - smoothstep(0.58, 0.79, t))
					var line := 24.0 * th + 3.4 * t + 0.73 * sin(16.0 * t + 4.0 * th)
					var folds := 0.58 * sin(line) + 0.33 * sin(1.75 * line)
					q += N[i] * (0.0032 * u * slack / fabric.x) * mid * (side_panel * folds + maxf(0.0, -sin(th)))
					free *= 1.0 - 0.27 * side_panel * smoothstep(0.54, 0.76, t)
				if winter > 0:
					# A vista é pouco elástica em relação à malha. Diminui
					# a oscilação perto do fecho sem prender a lateral.
					var zipper := (1.0-smoothstep(0.010,0.039,absf(p.x)/u))*smoothstep(0.02,0.08,p.z/u)
					var shoulder := smoothstep(0.58,0.87,t)
					q += N[i]*u*(0.0026*zipper + (0.0038*shoulder if snowboard else 0.0))
					free *= (1.0-0.68*zipper)*(0.74 if snowboard else 0.27)
				if canvas:
					var under := smoothstep(0.23, 0.39, t) * (1.0 - smoothstep(0.54, 0.74, t))
					var ripple := sin(21.0 * th + 9.0 * t) + 0.55 * cos(29.0 * th - 11.0 * t)
					q += N[i] * u * under * (0.0039 * ripple + 0.003)
				if belt:
					free *= smoothstep(0.03, 0.20, absf(t - 0.24))
					# Faixa amarrada. O pano engrossa no nó e afunda no cós.
					var knot := (1.0 - smoothstep(0.018, 0.054, absf(p.x) / u)) * smoothstep(0.025, 0.070, p.z / u)
					q += N[i] * u * (0.007 + knot * 0.003) * (1.0 - smoothstep(0.035, 0.071, absf(t - 0.24)))
					# A amarração franze o tecido acima e abaixo das voltas da faixa.
					var gather := exp(-pow((absf(t - 0.24) - 0.096) / 0.062, 2.0))
					q += N[i] * u * (0.007 + 0.004 * sin(th * 19.0 + t * 10.0)) * gather
				if o.get("colete", false):
					# o colete aperta o pano contra o tronco, da faixa ao peito
					var preso := smoothstep(0.24, 0.31, t) * (1.0 - smoothstep(0.80, 0.90, t))
					q = q.lerp(p + N[i] * 0.005 * u, preso)
					free *= 1.0 - 0.96 * preso
				elif tucked:
					var anchor := 1.0 - smoothstep(0.0, 0.090, t - waist)
					var gather := exp(-pow((t - waist - 0.075) / 0.045, 2.0))
					var pleats := sin(17.0 * th + t * 9.0) + 0.42 * sin(23.0 * th - t * 4.0)
					q += N[i] * ((0.009 + 0.004 * pleats) * slack * u * gather)
					q = q.lerp(p + N[i] * (0.005 * u), anchor)
					free *= 1.0 - anchor
			elif part == 2:
				free = smoothstep(0.36, 0.27, t) * 0.03
			else:
				var al2: float = c1[r].y
				if t < 0.06:
					var on2 := AthleteBody._axis_point(p, L["hp_" + s], L["kn_" + s], L["an_" + s])
					var dv2 := p - on2
					dv2.y = 0.0
					var rr3 := dv2.length()
					var open := smoothstep(0.05, clampf(leg, 0.2, 0.5), al2)
					var ease := (0.004 + 0.008 * slack) * u
					var want3 := (size * lerpf(0.97, 0.86, open) + 0.017 * slack + 0.006 * fit) * u
					if leg >= 0.6:
						# calça comprida: acompanha a perna, afina no joelho e fecha na canela;
						# só as de quimono e as bem largas descem retas
						var wide := smoothstep(0.55, 1.3, slack)
						want3 = lerpf(want3, lerpf(0.069, 0.082, wide) * u, smoothstep(0.26, 0.52, al2))
						want3 = lerpf(want3, lerpf(0.053, 0.080, wide) * u, smoothstep(0.55, 0.95, al2))
					elif al2 > 0.45:
						want3 = lerpf(want3, 0.076 * u * (0.82 + 0.16 * slack), smoothstep(0.45, 0.85, al2))
					if short_leg:
						# O maior raio da coxa não dita a boca do calção.
						# Na regata por dentro a perna é um pouco mais larga.
						# A peça acompanha a seção real sem colar no joelho.
						# Distribui a folga pelo contorno da perna. A frente
						# repousa no quadríceps e a traseira fica mais livre.
						var front_panel := smoothstep(-0.040, 0.077, dv2.z / u)
						# Boca medida em calções de jogo: 5 a 8 cm a mais que a coxa no futebol,
						# 14 a 18 cm no basquete. A sobra cai para trás e para o lado de fora.
						var room := 0.006 + 0.010 * slack + 0.021 * slack * slack + 0.006 * fit + (0.004 if tucked else 0.0)
						room *= 1.0 - 0.34 * front_panel
						ease *= 1.0 - 0.26 * front_panel
						var lower := smoothstep(0.08, maxf(0.15, leg * 0.88), al2)
						want3 = lerpf(want3, minf(want3, rr3 + room * u), lower)
					if winter > 0:
						# Reserva de tecido na patela e no tornozelo da
						# calça de neve. No esqui o tecido entra na bota.
						var front_knee := smoothstep(-0.008,0.034,dv2.z/u)
						var knee_patch := 1.0-smoothstep(0.072,0.165,absf(al2-0.495))
						if snowboard:
							var boot := smoothstep(0.68,0.93,al2)
							want3 = maxf(want3, (0.078 + 0.005*fit + 0.006*boot)*u)
							want3 += (0.005 + 0.005*front_knee)*knee_patch*u
						else:
							want3 = rr3 + (0.0048 + 0.0057*front_knee*knee_patch)*u
					if style > 0:
						# Sarja de skate e de freestyle, mais reta sobre o
						# tornozelo. Na pista o punho fecha longe da corrente.
						var ankle := smoothstep(0.62, 0.94, al2)
						if style == 4:
							want3 = lerpf(want3, 0.043 * u, ankle)
						else:
							want3 = maxf(want3, u * lerpf(0.083, 0.071 if style == 3 else 0.081, ankle))
							want3 += 0.004 * u * ankle * sin(al2 * 80.0 + 23.0 * p.z)
					if rr3 > 1e-4:
						var pq := on2 + dv2 / rr3 * lerpf(rr3 + ease, maxf(rr3 + ease, want3), open)
						pq.y = p.y
						# por dentro as duas pernas do calção não se atravessam
						if signf(pq.x) != signf(p.x) or absf(pq.x) < 0.004:
							pq.x = signf(p.x) * 0.004
						q = q.lerp(pq, smoothstep(0.06, -0.02, t))
				# O elástico fecha na cintura: o cós encosta na regata presa, ou na pele, e o pano franzido abre dali para baixo
				# até reencontrar o volume do quadril. Sem isso o calção virava um aro rígido em volta do tronco.
				if slack > 0.0 and not satin and not gi_pants and winter == 0:
					var abaixo := (waist - t) * torso / u
					var cos_ := 1.0 - smoothstep(0.034, 0.115, abaixo)
					var franze := smoothstep(0.030, 0.055, abaixo) * (1.0 - smoothstep(0.070, 0.150, abaixo))
					var roda := atan2(p.z - cz_cintura, p.x)
					q = q.lerp(p + N[i] * ((0.0088 if tucked else 0.0056) * u), cos_)
					q += N[i] * u * slack * franze * (0.0024 + 0.0030 * sin(roda * 17.0) + 0.0016 * sin(roda * 29.0 + 1.3))
				if satin:
					# O elástico largo prende a cintura. O cetim abre em
					# pregas sob o cós e forma uma bainha arredondada.
					var wd := (waist - t) * torso / u
					var band := 1.0 - smoothstep(0.062, 0.081, wd)
					var pleat := sin(156.0 * p.x + 94.0 * p.z + 7.0 * t)
					var pinch := smoothstep(0.059, 0.091, wd) * (1.0 - smoothstep(0.15, 0.35, wd))
					q += N[i] * u * (0.004 * band + (0.004 * pleat + 0.005) * pinch)
				var cuff := 1.0 - smoothstep(0.0, 0.035, absf(leg - al2))
				q += N[i] * ((0.002 if short_leg else 0.004) * u) * cuff
				# Leve rebaixo da entreperna, sem esticar o cós para baixo.
				var rise := (1.0 - smoothstep(0.0, 0.106, absf(p.x) / u)) * (1.0 - smoothstep(0.0, 0.18, absf(t)))
				# O gancho do calção de jogo fica 4 a 6 cm abaixo da virilha.
				q.y -= rise * u * (0.026 + 0.030 * smoothstep(0.45, 1.0, slack) * float(short_leg)) * slack
				if leg < 0.60:
					# Vincos sob o cós acompanham o quadríceps e
					# desaparecem antes da bainha reforçada.
					var tube := smoothstep(0.025, 0.14, al2) * (1.0 - smoothstep(0.52, 0.92, al2 / maxf(leg, 0.1)))
					var ribs := sin(20.0 * al2 + 89.0 * absf(p.x) / u + 12.0 * p.z / u)
					q += N[i] * 0.0047 * u * slack * tube * ribs
				free = smoothstep(0.0, clampf(leg, 0.15, 0.6), al2) * (0.018 + 0.034 * slack) * (1.0 if leg < 0.6 else 0.55) + 0.006 * smoothstep(0.16, 0.0, t)
				if slack > 0.0 and not satin and not gi_pants and winter == 0:
					free *= smoothstep(0.034, 0.120, (waist - t) * torso / u)
				# No calção, a bainha é dupla mas acompanha a passada.
				# A costura interna recebe menos vento e permanece junto da perna.
				var edge := 1.0 - smoothstep(0.03, 0.16, absf(leg - al2))
				var hem_flex := smoothstep(0.015, 0.104, absf(p.x) / u)
				if winter > 0:
					var knee_patch := 1.0 - smoothstep(0.032,0.18,absf(al2-0.495))
					free *= (0.77 if snowboard else 0.24)*(1.0-0.47*knee_patch)
					if snowboard:
						var ankle := smoothstep(0.72,0.87,al2)*(1.0-cuff)
						var fold := sin(71.0*al2+18.0*p.z/u+9.0*p.x/u)
						q += N[i]*0.0036*u*ankle*fold
				if short_leg:
					# A costura lateral encurta. Duas pregas suaves quebram
					# o aro rígido da bainha e se perdem ao subir pela coxa.
					var side := smoothstep(0.12, 0.21, absf(p.x) / u)
					var fold := sin(81.0 * p.x / u + 27.0 * al2) + 0.55 * sin(73.0 * p.z / u - 19.0 * al2)
					var rolled := edge * u * slack * hem_flex
					# A prega da frente começa na lateral do quadríceps
					# e se perde junto à costura interna, antes da virilha.
					var lateral := absf(p.x) / u - 0.144 - 0.078 * (al2 - leg)
					var press := exp(-pow(lateral / 0.021, 2.0)) - 0.54 * exp(-pow((lateral + 0.026) / 0.013, 2.0))
					var flap := smoothstep(0.024, 0.071, p.z / u) * press
					q += N[i] * rolled * (0.0034 * fold + 0.0044 * flap)
					q.y += (0.011 * side + 0.002 * fold) * rolled
					free *= 1.0 - edge * (0.14 if tucked else 0.24)
				free *= 1.0 - (0.70 if leg >= 0.60 else 0.61 - 0.36 * hem_flex) * edge
		if not front.is_empty() and arm[i] < 0.35 and p.z > 0.0:
			var v := clampf(t * 24.0 + 6.0, 0.0, 30.9)
			var depth := lerpf(front[int(v)], front[int(v) + 1], fmod(v, 1.0))
			var weight := smoothstep(0.010, 0.070, p.z / u) * (1.0 - smoothstep(0.065, 0.147, absf(p.x) / u))
			if part == 1:
				# A frente do calção solto cobre o vão entre as coxas.
				if short_leg:
					# Pano solto não desenha o corpo: do cós ao gancho a frente é uma superfície só.
					weight = smoothstep(-0.004, 0.034, p.z / u) * (1.0 - smoothstep(0.085, 0.172, absf(p.x) / u))
					weight *= smoothstep(-0.26, -0.09, t) * (1.0 - smoothstep(0.16, 0.30, t))
					# entre as coxas a frente recua: esticado de uma perna à outra, o pano não guarda volume no meio
					depth += 0.004 * u * smoothstep(0.4, 1.0, slack) - 0.017 * u * exp(-pow(p.x / (0.052 * u), 2.0)) * smoothstep(0.14, 0.02, t)
				else:
					weight *= smoothstep(-0.18, -0.015, t) * (1.0 - smoothstep(0.06, 0.23, t))
			else:
				weight *= smoothstep(0.30, 0.54, t) * (1.0 - smoothstep(0.76, 0.93, t))
				depth -= (0.012 if broad else 0.022) * u * pow(p.x / (0.142 * u), 2.0)
			q.z += weight * smoothstep(0.0, 0.46, slack) * clampf(depth + 0.012 * u - q.z, 0.0, (0.085 if part == 1 and short_leg else 0.055) * u)
		# Forro da peça colada: do baixo-ventre à coxa a frente é uma superfície lisa, como no uniforme de prova.
		if liso.x > 0.0 and arm[i] < 0.35 and p.z > 0.0 and absf(t) < 0.24:
			var teto := lerpf(liso.x, liso.y, (t + 0.21) / 0.42) - 0.024 * u * cos(clampf(t / 0.21, -1.0, 1.0) * PI * 0.5)
			var meio := (1.0 - smoothstep(0.062, 0.110, absf(p.x) / u)) * (1.0 - smoothstep(0.17, 0.24, absf(t)))
			q.z = lerpf(q.z, minf(q.z, teto), meio)
		# a camisa colada passa por cima do cós
		if part == 0 and slack <= 0.0 and not bonded and arm[i] < 0.35:
			q += N[i] * u * 0.0021 * (1.0 - smoothstep(waist - 0.02, waist + 0.07, t)) * float(bool(o.get("tem_baixo", true)))
		# Gola, debrum da alça e punho ganham espessura mesmo com a
		# física desligada. As mesmas medidas orientam o corte no shader.
		if part == 0 and arm[i] < 0.5 and t > 0.46:
			var ax := absf(c0[r].x)
			var f := clampf(ax / neck.z, 0.0, 1.0)
			var deep := lerpf(0.25 * minf(neck.x, 0.08), neck.x, smoothstep(-0.03, 0.03, c0[r].y))
			var topo := 0.985 if neck.y > 0.999 else 1.040         # como em cover_top()
			var border := (topo - (deep + topo - 0.985) * lerpf(1.0 - f * f, 1.0 - f, neck.y) - t) * torso
			var roll := (1.0 - smoothstep(0.0, 0.029, absf(border - 0.005))) * (1.0 - smoothstep(neck.z, neck.z + 0.14, ax))
			if sleeve < 0.0:
				var strap := lerpf(1.18, neck.w, smoothstep(0.622, 0.842, t)) - c0[r].z * 0.16
				roll = maxf(roll, 1.0 - smoothstep(0.0, 0.09, absf(ax - strap)))
			# A costura da gola puxa a malha até a base do pescoço.
			var collar := smoothstep(0.875, 0.982, t) * (1.0 - smoothstep(0.45, 0.68, ax))
			q = q.lerp(p + N[i] * (0.0032 * u), collar)
			q += N[i] * roll * (0.008 if belt else (0.0012 if bonded else 0.003)) * u
			free *= (1.0 - 0.7 * roll) * (1.0 - collar)
		elif curve > 0.0 and slack == 0.0 and arm[i] < 0.5 and t < 0.42:
			# O debrum acompanha a linha arqueada do recorte do shader.
			# Espessura dupla na borda, sem a barra reta sobre a coxa.
			var line := curve * smoothstep(0.12, 0.95, absf(c0[r].x)) - 0.03
			var depth := (t - line) * torso / u
			var trim := 1.0 - smoothstep(0.003, 0.024, absf(depth - 0.005))
			var liner := 1.0 - smoothstep(0.014, 0.047, absf(depth - 0.025))
			q += N[i] * u * (0.0009 * trim + 0.0006 * liner)
			if part == 1:
				q += N[i] * u * 0.0003 * (1.0 - smoothstep(0.010, 0.042, absf(t - waist + 0.016)))
		elif part == 1 and slack == 0.0:
			var band := 1.0 - smoothstep(0.010, 0.042, absf(t - waist + 0.016))
			var cuff := 1.0 - smoothstep(0.0, 0.032, absf(c1[r].y - leg))
			var grip := 1.0 - smoothstep(0.0, 0.038, absf(c1[r].y - leg + 0.030))
			var trim := 0.0003 * band + 0.0010 * cuff + 0.0006 * grip
			q += N[i] * trim * (0.48 if bonded else 1.0) * u
		# A lapela acolchoada acompanha o decote e engrossa onde a
		# esquerda cruza por cima da direita. O dobok fecha num V simples.
		if gi and arm[i] < 0.35 and p.z > 0.0 and t > 0.22:
			var dobok := bool(o.get("dobok", false))
			var depth := 0.205 if dobok else 0.308
			var slope := 0.19 * neck.z / depth
			var line := (t - 0.985 + depth) * slope
			var x := c0[r].x * 0.19
			var gap := absf(x) - line if dobok or t > 0.985 - depth else x - line
			var pad := 1.0 - smoothstep(0.012, 0.027, absf(gap - 0.020))
			pad *= smoothstep(0.24, 0.33, t) * (1.0 - smoothstep(0.956, 1.016, t))
			q += N[i] * u * pad * (0.006 if dobok else 0.008)
			if not dobok:
				var overlap := smoothstep(0.32,0.55,t) * (1.0 - smoothstep(0.69,0.78,t))
				var edge := 1.0 - smoothstep(0.0, 0.024, absf(gap - 0.004))
				q += Vector3.BACK * u * (0.002 * edge + 0.002 * pad * overlap)
			free *= 1.0 - 0.65 * pad
		# Folga reunida perto da cintura, manga e coxa. A ondulação entra
		# na forma de repouso da simulação, inclusive quando a física desliga.
		if free > 0.0 and part != 2:
			var amplitude := minf(free * 0.27, 0.0057) * u / maxf(0.94, fabric.x)
			var phase := 0.0
			if part == 1 or arm[i] > 0.5:
				var level := c1[r].y if part == 1 else c1[r].x
				phase = level * 43.0 + (p.z * 22.0 + p.x * 7.0) / u
				amplitude *= 0.73
			else:
				phase = 33.0 * t + (p.x * 13.0 - p.z * 4.0) / u
				amplitude *= smoothstep(0.12, 0.28, t) * (1.0 - smoothstep(0.48, 0.70, t))
			var crease := 0.69 * sin(phase) + 0.31 * sin(phase * 1.73 + 0.7)
			var room := maxf((q - p).dot(N[i]) - 0.004 * u, 0.0)
			q += N[i] * maxf(-room, amplitude * crease)
		if under_shirt:
			# O primeiro trecho do calção está sob a camisa. A costura
			# não levanta a barra ao fechar o quadril na corrida.
			var under := smoothstep(hem - 0.105, hem + 0.008, t) * smoothstep(0.006, 0.069, p.z / u)
			q = q.lerp(p + N[i] * (0.005 * u), 0.76 * under)
			free *= 1.0 - 0.88 * under
		if gi_pants:
			# Dupla camada na frente, sem engrossar a dobra de trás.
			var knee := 1.0-smoothstep(0.155,0.204,absf(c1[r].y-0.515)*float(L["leg"]))
			var front_knee := smoothstep(-0.024,0.029,(p.z-(L["kn_"+s] as Vector3).z)/u)
			q += N[i]*u*0.0023*knee*front_knee
			free *= 1.0-0.41*knee*front_knee
			# A aba cobre o alto da calça. A perna volta à largura de
			# competição antes do reforço do joelho, sem uma quina na lateral.
			var covered := smoothstep(hem - 0.29, hem - 0.015, t)
			var outer := smoothstep(0.038, 0.123, absf(p.x) / u)
			var under := covered * (0.72 + 0.23 * outer)
			q = q.lerp(p + N[i] * (0.008 * u), under)
			free *= 1.0 - 0.96 * under
		if canvas:
			# Ajuste local de repouso: o algodão se apoia no acrômio e
			# no peito. O punho segue a medida do próprio antebraço.
			# Não usar o raio máximo do bíceps na terminação da manga.
			var gap := (q - p).dot(N[i]) / u
			var limit: float
			if arm[i] > 0.5:
				var al: float = c1[r].x
				var cap := smoothstep(0.015, 0.31, al)
				var elbow := 1.0 - smoothstep(0.035, 0.17, absf(al - 0.515))
				var wrist := smoothstep(0.61, 0.90, al)
				var crease := 0.0026 * sin(59.0 * al + 52.0 * p.z / u)
				limit = 0.007 + cap * (0.010 + 0.005 * fit + 0.005 * elbow + 0.012 * wrist + crease)
				free = minf(free, 0.004 + 0.020 * cap)
			else:
				# A faixa comprime a cintura. O cruzamento da lapela
				# conserva a espessura das duas camadas na frente.
				var cinch := 1.0 - smoothstep(0.030, 0.108, absf(t - 0.24))
				var support := smoothstep(0.67, 0.93, t)
				var center := 1.0 - smoothstep(0.05, 0.155, absf(p.x) / u)
				var overlap := center * smoothstep(0.0, 0.067, p.z / u)
				var ease := 0.016 + 0.005 * fit + 0.0024 * sin(57.0 * t + p.x * 45.0 / u)
				limit = lerpf(ease, 0.0065, support) + overlap * (0.010 - 0.004 * support)
				limit = lerpf(limit, 0.009 + 0.002 * overlap, cinch)
				free = minf(free, (0.016 - 0.012 * support) * (1.0 - 0.96 * cinch))
			# Transição contínua para preservar as pregas menores.
			if gap > limit * 0.7:
				q -= N[i] * u * (gap - limit * 0.7) * smoothstep(0.7 * limit, 1.6 * limit, gap) * 0.81
		# O peso do pano fica nos ombros. Camisa e regata encostam no trapézio, na clavícula, no alto do peito e nas
		# escápulas, e só se afastam do corpo daí para baixo, onde ele deixa de sustentá-las.
		var pousa := 0.0
		if part == 0 and slack > 0.0 and not canvas and winter == 0:
			if arm[i] > 0.5:
				pousa = (1.0 - smoothstep(0.10, 0.42, c1[r].x)) * smoothstep(-0.25, 0.35, N[i].y)
			else:
				pousa = maxf(smoothstep(0.66, 0.82, t), smoothstep(0.50, 0.62, t) * smoothstep(0.10, 0.50, N[i].y))
			var gap := (q - p).dot(N[i])
			var resta := (0.0030 + 0.0022 * slack * (1.0 - smoothstep(0.80, 0.93, t))) * u
			q -= N[i] * maxf(gap - resta, 0.0) * pousa
			free *= 1.0 - 0.90 * pousa
		# Margem de contato calculada na normal do corpo, inclusive
		# quando a curva da peça aponta em outra direção. A bainha
		# justa continua apoiada e o tecido solto mantém seu volume.
		var safety := 0.0027 if slack == 0.0 else 0.0040
		if arm[i] > 0.5:
			safety += 0.0017 + 0.0023 * (1.0 - smoothstep(0.0, 0.12, absf(c1[r].x - sleeve)))
		elif part == 0 and sleeve < 0.0:
			var armhole := smoothstep(0.46, 0.75, absf(c0[r].x)) * smoothstep(0.59, 0.77, t)
			safety += 0.0043 * armhole * (1.0 - pousa)
			free *= 1.0 - 0.67 * armhole
		elif part == 1:
			safety += 0.0021 * (1.0 - smoothstep(0.0, 0.16, absf(c1[r].y - 0.495)))
		safety = lerpf(safety, 0.0030, pousa)
		var base := (q - p).dot(N[i])
		q += N[i] * (maxf(0.0, safety * u - base) + extra)
		C[r] = q
		# a camisa para um pouco antes da pele na altura do calção, que passa por baixo
		var keep := lerpf(0.010, 0.003, smoothstep(0.20, 0.35, t)) if part == 0 and arm[i] < 0.5 else 0.003
		if part == 1 and slack > 0.0:
			keep += 0.012 * (1.0 - smoothstep(0.030, 0.14, absf(leg - c1[r].y)))
		keep = maxf(keep, safety) * u + extra
		ex[r] = Vector2(free * u, maxf((q - p).dot(N[i]) - keep, 0.0))
	# mistura fixa: gaiola para malha lisa
	var n: int = tp["n"]
	var start: PackedInt32Array = tp["start"]
	var ri: PackedInt32Array = tp["ri"]
	var rw: PackedFloat32Array = tp["rw"]
	var idx: PackedInt32Array = tp["idx"]
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var a0 := PackedVector4Array()
	var a1 := PackedVector4Array()
	pos.resize(n)
	nrm.resize(n)
	uv2.resize(n)
	uv2.fill(Vector2(part, clampf(slack, 0.0, 1.0) if part != 2 else 1.0))
	a0.resize(n)
	a1.resize(n)
	var sim := PackedVector4Array()
	sim.resize(n * 2)
	for i in n:
		var p := Vector3.ZERO
		var q0 := Vector4.ZERO
		var q1 := Vector4.ZERO
		var e := Vector2.ZERO
		for r in range(start[i], start[i + 1]):
			var w := rw[r]
			var c := ri[r]
			p += C[c] * w
			q0 += c0[c] * w
			q1 += c1[c] * w
			e += ex[c] * w
		pos[i] = p
		a0[i] = q0
		a1[i] = q1
		sim[i * 2] = Vector4(p.x, p.y, p.z, e.x)
		# parte inteira (0 a 64): quanto a coxa empurra este ponto; fração: folga até a pele (até 25 cm; quase 1 = sem pele)
		var push := lerpf(0.72, 1.0, smoothstep(1.0, 5.0, e.y)) if e.y >= 1.0 else 0.0
		if part == 0 and q0.z < 0.5:
			push = maxf(push, 0.92 * smoothstep(0.14, 0.03, (p.y - float(L["hip"])) / u))   # a barriga da camisa sobe com a coxa erguida
		sim[i * 2 + 1] = Vector4(0, 0, 0, floorf(push * 64.0) + (minf(e.y * 4.0, 0.98) if e.y < 1.0 else 0.99))
	if part == 1 and short_leg and slack > 0.3:
		_smooth_rise(pos, sim, idx, crotch, torso, u)
	var uv := PackedVector2Array()
	uv.resize(n)
	if gi:
		kind = GiBelt.TAG
		tp = _topo[kind]
		if not o.get("dobok", false):
			_grip_points(L, pos, a0, a1, u)
		GiBelt.sew(pos, uv, uv2, a0, a1, sim, L, tp.hem)
		n = tp["n"]
		idx = tp["idx"]
		nrm.resize(n)
	elif part == 0 and sleeve < 0.0 and _topo.has(kind + REGATA):
		kind += REGATA
		tp = _topo[kind]
	for t in range(0, idx.size(), 3):
		var f := (pos[idx[t + 2]] - pos[idx[t]]).cross(pos[idx[t + 1]] - pos[idx[t]])
		nrm[idx[t]] += f
		nrm[idx[t + 1]] += f
		nrm[idx[t + 2]] += f
	for i in n:
		var m := nrm[i].normalized()
		nrm[i] = m
		sim[i * 2 + 1] = Vector4(m.x, m.y, m.z, sim[i * 2 + 1].w)
	var a := AthleteBody._arrays(pos, nrm, uv, idx, tp["bones"], tp["weights"])
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = a0.to_byte_array().to_float32_array()
	a[Mesh.ARRAY_CUSTOM1] = a1.to_byte_array().to_float32_array()
	return {"arrays": a, "lods": AthleteBody._lod(kind, a), "mat": "kit%d" % part, "fmt": AthleteBody.FMT,
		"sim": sim.to_byte_array() if slack > 0.0 or part == 2 else PackedByteArray(), "topo": kind}


## O encontro das duas pernas do calção junta dobras do molde que o pano de verdade não tem. Alisa só o gancho,
## com passagem gradual, e leva o mesmo deslocamento para o repouso da simulação.
static func _smooth_rise(pos: PackedVector3Array, sim: PackedVector4Array, idx: PackedInt32Array, crotch: float, torso: float, u: float) -> void:
	var weight := PackedFloat32Array()
	weight.resize(pos.size())
	for i in pos.size():
		var p := pos[i]
		var t := (p.y - crotch) / torso
		weight[i] = (1.0 - smoothstep(0.075, 0.150, absf(p.x) / u)) * smoothstep(-0.36, -0.20, t) * (1.0 - smoothstep(0.08, 0.22, t))
		weight[i] *= smoothstep(0.03, 0.0, -p.z / u)
	var tris := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if weight[idx[t]] > 0.0 or weight[idx[t + 1]] > 0.0 or weight[idx[t + 2]] > 0.0:
			tris.append_array([idx[t], idx[t + 1], idx[t + 2]])
	# A bainha é uma borda aberta: sem os vizinhos do outro lado, a média a puxaria para dentro.
	for pass_i in 14:
		var sum := {}
		var count := {}
		for t in range(0, tris.size(), 3):
			for k in 3:
				var a := tris[t + k]
				var b := tris[t + (k + 1) % 3]
				var c := tris[t + (k + 2) % 3]
				sum[a] = (sum.get(a, Vector3.ZERO) as Vector3) + pos[b] + pos[c]
				count[a] = int(count.get(a, 0)) + 2
		for a: int in sum:
			if weight[a] > 0.0:
				pos[a] = pos[a].lerp((sum[a] as Vector3) / float(count[a]), 0.55 * weight[a])
	for i in pos.size():
		if weight[i] > 0.0:
			sim[i * 2] = Vector4(pos[i].x, pos[i].y, pos[i].z, sim[i * 2].w)


## Pontos de pega do próprio casaco. O índice serve tanto para o
## posicionamento dos dedos como para a restrição na simulação.
static func _grip_points(L: Dictionary, pos: PackedVector3Array, c0: PackedVector4Array, c1: PackedVector4Array, u: float) -> void:
	var lapel := -1
	var sleeve := -1
	var dl := INF
	var ds := INF
	var arm := (L["el_r"] as Vector3).lerp(L["wr_r"], 0.30)
	var outer := arm + Vector3(-0.045, 0.0, 0.066) * u
	for i in pos.size():
		if c0[i].z > 0.67 and pos[i].x < 0.0:
			var dist := pos[i].distance_squared_to(outer)
			if dist < ds:
				sleeve = i
				ds = dist
		elif c0[i].z < 0.20 and c0[i].y > 0.04 and c0[i].x > 0.0:
			var v := (c1[i].z - 0.677) * (0.19 * 0.46 / 0.308)
			var dist := Vector2(c0[i].x * 0.19 - v - 0.022, (c1[i].z - 0.791) * float(L["torso"])).length_squared()
			if dist < dl:
				lapel = i
				dl = dist
	if lapel >= 0 and sleeve >= 0:
		L["gi_lapel"] = lapel
		L["gi_sleeve"] = sleeve
		L["gi_lapel_rest"] = pos[lapel]
		L["gi_sleeve_rest"] = pos[sleeve]


## Contorno do tronco por ângulo: no peito, na borda do recorte e no quadril (com as pernas).
static func _profile(P: PackedVector3Array, L: Dictionary, _cage: PackedInt32Array, _ring: PackedInt32Array) -> Dictionary:
	var arm: PackedFloat32Array = AthleteBody._topo["arm"]
	var v: PackedInt32Array = MhBase._parts["justa"]["v"]
	var crotch := float(L["crotch"])
	var torso := float(L["torso"])
	var cz := 0.0
	var cn := 0
	for i in v:
		if arm[i] < 0.3 and absf((P[i].y - crotch) / torso - 0.45) < 0.3:
			cz += P[i].z
			cn += 1
	cz /= maxf(cn, 1.0)
	var out := {"cz": cz}
	for q: Array in [["peito", 0.62, 0.78], ["borda", 0.10, 0.22], ["quadril", 0.03, 0.22]]:
		var b := PackedFloat32Array()
		b.resize(32)
		for i in v:
			var t := (P[i].y - crotch) / torso
			if arm[i] < 0.3 and t > float(q[1]) and t < float(q[2]):
				var d := Vector2(P[i].x, P[i].z - cz)
				var k := int(fposmod(atan2(d.y, d.x) / TAU * 32.0, 32.0))
				b[k] = maxf(b[k], d.length())
		for z in 2:                         # fecha buracos e alisa
			var s := b.duplicate()
			for k in 32:
				var m := maxf(b[k], 0.5 * (b[(k + 31) % 32] + b[(k + 1) % 32]))
				s[k] = m * 0.5 + 0.25 * (b[(k + 31) % 32] + b[(k + 1) % 32]) if b[k] > 0.0 else maxf(b[(k + 31) % 32], b[(k + 1) % 32])
			b = s
		out[q[0]] = b
	return out


static func _radius(b: PackedFloat32Array, th: float) -> float:
	var f := fposmod(th / TAU * 32.0 - 0.5, 32.0)
	var k := int(f)
	return lerpf(b[k % 32], b[(k + 1) % 32], f - k)
