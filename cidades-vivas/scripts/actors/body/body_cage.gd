extends RefCounted
## Corpo contínuo: tronco, pescoço, braços e pernas numa malha só, sem emenda nos ombros nem no
## quadril. Uma "gaiola" de ~500 pontos de controle segue a anatomia (cortes do tronco em 11
## alturas com músculos, gordura por região, busto, glúteos, clavícula, axila; 8 anéis por braço e
## por perna) e é subdividida duas vezes por Catmull-Clark (como se esculpe gente no Blender).
## A topologia é a mesma para todo mundo: os pesos dos ossos, os índices e os LODs são calculados
## uma vez só; por pessoa só mudam as posições, as cores e a roupa.
##
## Os braços saem de um "buraco" de 2 x 2 quadrados do lado do tronco (axila embaixo, acrômio em
## cima) e as pernas se dividem no gancho: cada perna pega meio anel do quadril e o ponto do períneo.

const Bn = preload("res://scripts/actors/body/bones.gd")
const MakeHuman = preload("res://scripts/actors/body/makehuman.gd")
const Rig = preload("res://scripts/actors/body/rig.gd")

const K := 16      # pontos por anel do tronco e do pescoço
const KA := 8      # por anel do braço
const KL := 10     # por anel da perna
const NT := 11     # anéis do tronco: gancho, quadril, ilíaco, cintura, costelas, sob o busto, peito, axila, meio do ombro, topo do ombro, base do pescoço
const NA := 8
const NL := 8
const FAM_T := 0
const FAM_A := 1
const FAM_L := 2

# ângulo anatômico dos pontos da perna (0 frente, PI/2 de fora, PI atrás, 3PI/2 de dentro): o
# primeiro anel herda meio anel do quadril, então o lado de dentro tem só dois vãos
const LEG_PHI := [-0.62, -0.1, 0.45, 1.0, 1.57, 2.14, 2.69, 3.24, 3.76, 4.71]

static var _topo: Dictionary = {}
static var _mutex := Mutex.new()


# ------------------------------------------------------------------ topologia (uma vez)

static func topo() -> Dictionary:
	_mutex.lock()
	if _topo.is_empty():
		_topo = _build_topo()
	_mutex.unlock()
	return _topo


static func _build_topo() -> Dictionary:
	var bw: Array = []          # por vértice: {osso: peso}
	var fam: Array = []         # por vértice: [[m, s, ângulo] x 3]
	var ids := {}
	var vtx := func(w: Dictionary, f: Array) -> int:
		bw.append(w)
		fam.append(f)
		return bw.size() - 1
	var NONE := [0.0, 0.0, 0.0]
	# tronco
	var T: Array = []
	for r in NT:
		var row := PackedInt32Array()
		row.resize(K)
		for k in K:
			if r == 8 and (k == 4 or k == 12):
				row[k] = -1
				continue
			var th := TAU * float(k) / K
			var side := 1 if (k > 0 and k < 8) else (-1 if k > 8 else 0)
			var fl: Array = [[1.0, float(r), th], NONE, NONE]
			if r == 0:
				fl[FAM_L] = [1.0, 0.0, LEG_PHI[k if k <= 8 else 16 - k]]
			row[k] = vtx.call(_torso_w(r, k, side), fl)
		T.append(row)
	# buracos dos braços: pontos do tronco que também são o começo do braço
	var hole := [[], []]
	for si in 2:
		var s := 1 if si == 0 else -1
		var kk := func(k: int) -> int: return k if s == 1 else (16 - k) % 16
		var loop := [[8, 3], [9, 3], [9, 4], [9, 5], [8, 5], [7, 5], [7, 4], [7, 3]]
		var ids_h := PackedInt32Array()
		for m in KA:
			var rk: Array = loop[m]
			var vid: int = (T[rk[0]] as PackedInt32Array)[kk.call(rk[1])]
			ids_h.append(vid)
			(fam[vid] as Array)[FAM_A] = [1.0, 0.0, TAU * float(m) / KA]
		hole[si] = ids_h
	# pescoço
	var N: Array = []
	for r in 2:
		var row := PackedInt32Array()
		for k in K:
			var w := {Bn.PESCOCO: 1.0} if r == 0 else {Bn.PESCOCO: 0.4, Bn.CABECA: 0.6}
			row.append(vtx.call(w, [[1.0, float(NT + r), TAU * float(k) / K], NONE, NONE]))
		N.append(row)
	# períneo
	var pc: int = vtx.call({Bn.RAIZ: 0.6, Bn.COXA_E: 0.2, Bn.COXA_D: 0.2}, [NONE, NONE, [1.0, 0.0, LEG_PHI[9]]])
	# braços
	var A := [[], []]
	for si in 2:
		var s := 1 if si == 0 else -1
		var b0 := Bn.BRACO_E if s == 1 else Bn.BRACO_D
		var ob := Bn.OMBRO_E if s == 1 else Bn.OMBRO_D
		for r in NA:
			var w := {}
			match r:
				0: w = {b0: 0.65, ob: 0.35}
				4: w = {b0: 0.5, b0 + 1: 0.5}
				7: w = {b0 + 1: 0.6, b0 + 2: 0.4}
				_: w = {b0 if r < 4 else b0 + 1: 1.0}
			var row := PackedInt32Array()
			for m in KA:
				row.append(vtx.call(w, [NONE, [1.0, float(r + 1), TAU * float(m) / KA], NONE]))
			(A[si] as Array).append(row)
	# pernas
	var L := [[], []]
	var loops := [PackedInt32Array(), PackedInt32Array()]
	for si in 2:
		var s := 1 if si == 0 else -1
		var c0 := Bn.COXA_E if s == 1 else Bn.COXA_D
		var lp := PackedInt32Array()
		for jj in 9:
			var k := jj if s == 1 else (16 - jj) % 16
			lp.append((T[0] as PackedInt32Array)[k])
		lp.append(pc)
		loops[si] = lp
		for r in NL:
			var w := {}
			match r:
				0: w = {c0: 0.8, Bn.RAIZ: 0.2}
				3: w = {c0: 0.5, c0 + 1: 0.5}
				7: w = {c0 + 1: 0.75, c0 + 2: 0.25}
				_: w = {c0 if r < 3 else c0 + 1: 1.0}
			var row := PackedInt32Array()
			for jj in KL:
				row.append(vtx.call(w, [NONE, NONE, [1.0, float(r + 1), LEG_PHI[jj]]]))
			(L[si] as Array).append(row)
	ids = {"T": T, "N": N, "A": A, "L": L, "hole": hole, "loops": loops, "pc": pc}
	var nv := bw.size()
	# faces (quadrados) com a parte de cada uma para acertar o lado de fora
	var faces: Array = []
	var fpart: Array = []
	var quad := func(a: int, b: int, c: int, d: int, part: int) -> void:
		faces.append(PackedInt32Array([a, b, c, d]))
		fpart.append(part)
	for r in NT - 1:
		var ra: PackedInt32Array = T[r]
		var rb: PackedInt32Array = T[r + 1]
		for k in K:
			if (r == 7 or r == 8) and (k == 3 or k == 4 or k == 11 or k == 12):
				continue
			quad.call(ra[k], ra[(k + 1) % K], rb[(k + 1) % K], rb[k], 0)
	var rows_n := [T[NT - 1], N[0], N[1]]
	for r in 2:
		var ra: PackedInt32Array = rows_n[r]
		var rb: PackedInt32Array = rows_n[r + 1]
		for k in K:
			quad.call(ra[k], ra[(k + 1) % K], rb[(k + 1) % K], rb[k], 1)
	for si in 2:
		var prev: PackedInt32Array = hole[si]
		for r in NA:
			var cur: PackedInt32Array = (A[si] as Array)[r]
			for m in KA:
				quad.call(prev[m], prev[(m + 1) % KA], cur[(m + 1) % KA], cur[m], 2 + si)
			prev = cur
		prev = loops[si]
		for r in NL:
			var cur: PackedInt32Array = (L[si] as Array)[r]
			for m in KL:
				quad.call(prev[m], prev[(m + 1) % KL], cur[(m + 1) % KL], cur[m], 4 + si)
			prev = cur
	# corpo de referência para orientar as faces (normal para fora)
	var ref := {"sexo": "m", "idade": 30, "altura": 1.73, "peso": 0.35, "musculo": 0.4, "nome": "_referencia"}
	var j := Rig.proportions(ref)
	var g := Rig.joint_positions(j)
	var P := _targets(ids, nv, j, g, {})
	for fi in faces.size():
		var f: PackedInt32Array = faces[fi]
		var c := (P[f[0]] + P[f[1]] + P[f[2]] + P[f[3]]) * 0.25
		var n := (P[f[1]] - P[f[0]]).cross(P[f[3]] - P[f[0]]) + (P[f[3]] - P[f[2]]).cross(P[f[1]] - P[f[2]])
		var inside := Vector3(0, c.y, -0.01)
		match int(fpart[fi]):
			2, 3:
				var sgi := Bn.BRACO_E if fpart[fi] == 2 else Bn.BRACO_D
				inside = _closest_on_chain(c, [g[sgi] + Vector3(-0.02 * signf(g[sgi].x), 0, 0), g[sgi + 1], g[sgi + 2]])
			4, 5:
				var lgi := Bn.COXA_E if fpart[fi] == 4 else Bn.COXA_D
				inside = _closest_on_chain(c, [g[lgi] + Vector3(0, 0.1, 0), g[lgi], g[lgi + 1], g[lgi + 2]])
		if n.dot(c - inside) < 0.0:
			faces[fi] = PackedInt32Array([f[0], f[3], f[2], f[1]])
	# subdivisão (só topologia: estênceis)
	var lim := _limit_stencil(nv, faces)
	var s1 := _subdiv(nv, faces)
	var s2 := _subdiv(int(s1["nv"]), s1["faces"])
	var nv2 := int(s2["nv"])
	# atributos fixos no nível final: pesos dos ossos, famílias (parte, s, ângulo)
	var NB := Bn.MAIN
	var dense := PackedFloat32Array()
	dense.resize(nv * NB)
	for i in nv:
		var w: Dictionary = bw[i]
		var tot := 0.0
		for bk in w:
			tot += float(w[bk])
		for bk in w:
			dense[i * NB + int(bk)] = float(w[bk]) / tot
	var d1 := _apply_f(s1, dense, NB)
	var d2 := _apply_f(s2, d1, NB)
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(nv2 * 4)
	weights.resize(nv2 * 4)
	for i in nv2:
		var best: Array = []
		for bk in NB:
			var wv := d2[i * NB + bk]
			if wv > 0.004:
				best.append([wv, bk])
		best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var tot := 0.0
		for q in mini(best.size(), 4):
			tot += float(best[q][0])
		for q in 4:
			if q < best.size():
				bones[i * 4 + q] = int(best[q][1])
				weights[i * 4 + q] = float(best[q][0]) / tot
			else:
				bones[i * 4 + q] = 0
				weights[i * 4 + q] = 0.0
	var famf := PackedFloat32Array()
	famf.resize(nv * 12)
	for i in nv:
		var fl: Array = fam[i]
		for q in 3:
			var e: Array = fl[q]
			var m := float(e[0])
			famf[i * 12 + q * 4] = m
			famf[i * 12 + q * 4 + 1] = float(e[1]) * m
			famf[i * 12 + q * 4 + 2] = cos(float(e[2])) * m
			famf[i * 12 + q * 4 + 3] = sin(float(e[2])) * m
	var f1 := _apply_f(s1, famf, 12)
	var f2 := _apply_f(s2, f1, 12)
	var famv := PackedFloat32Array()   # por vértice final: m, s, ângulo para T, A, L
	famv.resize(nv2 * 9)
	for i in nv2:
		for q in 3:
			var m := f2[i * 12 + q * 4]
			famv[i * 9 + q * 3] = m
			if m > 0.0001:
				famv[i * 9 + q * 3 + 1] = f2[i * 12 + q * 4 + 1] / m
				famv[i * 9 + q * 3 + 2] = atan2(f2[i * 12 + q * 4 + 3], f2[i * 12 + q * 4 + 2])
	# índices (frente horária vista de fora) e LODs pelos níveis da subdivisão
	var tri := func(fl: Array) -> PackedInt32Array:
		var out := PackedInt32Array()
		for f: PackedInt32Array in fl:
			out.append_array([f[0], f[2], f[1], f[0], f[3], f[2]])
		return out
	var ref_pos := _apply_v(s2, _apply_v(s1, _fit(lim, P)))
	var topo_d := {
		"ids": ids, "nv": nv, "nv2": nv2, "lim": lim, "s1": s1, "s2": s2, "faces2": s2["faces"],
		"idx": tri.call(s2["faces"]), "lod1": tri.call(s1["faces"]), "lod2": tri.call(faces),
		"bones": bones, "weights": weights, "fam": famv, "ref": ref_pos,
	}
	topo_d["rows"] = _rows(topo_d)
	# listas planas para as contas por pessoa: quadrados de cada nível, vértices por família
	# (tronco, braço, perna) e o fator do UV do tecido
	topo_d["quads"] = _flat(s2["faces"])
	topo_d["quads1"] = _flat(s1["faces"])
	topo_d["quads0"] = _flat(faces)
	var vt := PackedInt32Array()
	var va := PackedInt32Array()
	var vl := PackedInt32Array()
	var uvk := PackedFloat32Array()
	uvk.resize(nv2)
	# Coordenadas das costuras, compartilhadas por todas as roupas e LODs.
	# Ângulo desde a frente, anel do molde, peso do braço (+) ou da perna (-).
	var cut := PackedVector3Array()
	cut.resize(nv2)
	for i in nv2:
		if famv[i * 9] > 0.001:
			vt.append(i)
		if famv[i * 9 + 3] > 0.001:
			va.append(i)
		if famv[i * 9 + 6] > 0.001:
			vl.append(i)
		if famv[i * 9 + 3] >= 0.5:
			uvk[i] = absf(famv[i * 9 + 5]) * 0.03
		elif famv[i * 9 + 6] >= 0.5:
			uvk[i] = absf(wrapf(famv[i * 9 + 8] - 1.57, -PI, PI)) * 0.05
		else:
			uvk[i] = absf(famv[i * 9 + 2]) * 0.09
		var k := i * 9
		var arm := famv[k + 3]
		var leg := famv[k + 6]
		var angle := lerpf(absf(famv[k + 2]), absf(famv[k + 8]), leg)
		var ring := lerpf(famv[k + 1], -famv[k + 7], leg)
		cut[i] = Vector3(lerpf(angle, absf(famv[k + 5]), arm), lerpf(ring, famv[k + 4], arm), arm - leg)
	topo_d["cut"] = cut
	var vtop := PackedInt32Array()
	var vbot := PackedInt32Array()
	for i in nv2:
		if famv[i * 9] > 0.001 or famv[i * 9 + 3] > 0.001:
			vtop.append(i)
		if famv[i * 9] > 0.001 or famv[i * 9 + 6] > 0.001:
			vbot.append(i)
	topo_d["v_top"] = vtop
	topo_d["v_bot"] = vbot
	topo_d["v_torso"] = vt
	topo_d["v_arm"] = va
	topo_d["v_leg"] = vl
	topo_d["uvk"] = uvk
	return topo_d


static func _flat(faces: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(faces.size() * 4)
	for i in faces.size():
		var f: PackedInt32Array = faces[i]
		out[i * 4] = f[0]
		out[i * 4 + 1] = f[1]
		out[i * 4 + 2] = f[2]
		out[i * 4 + 3] = f[3]
	return out


static func _torso_w(r: int, k: int, side: int) -> Dictionary:
	var coxa := Bn.COXA_E if side == 1 else Bn.COXA_D
	var ombro := Bn.OMBRO_E if side == 1 else Bn.OMBRO_D
	var braco := Bn.BRACO_E if side == 1 else Bn.BRACO_D
	var ka := k if k <= 8 else 16 - k     # 0 frente ... 8 costas, igual dos dois lados
	match r:
		0:
			return {Bn.RAIZ: 1.0} if side == 0 else {Bn.RAIZ: 0.62, coxa: 0.38}
		1:
			return {Bn.RAIZ: 1.0} if side == 0 else {Bn.RAIZ: 0.86, coxa: 0.14}
		2:
			return {Bn.RAIZ: 1.0}
		3:
			return {Bn.RAIZ: 0.5, Bn.COLUNA: 0.5}
		4:
			return {Bn.COLUNA: 1.0}
		5:
			return {Bn.COLUNA: 0.45, Bn.PEITO: 0.55}
		6:
			return {Bn.PEITO: 1.0}
		7:
			if ka >= 3 and ka <= 5:
				return {Bn.PEITO: 0.62, braco: 0.22, ombro: 0.16}
			return {Bn.PEITO: 1.0}
		8:
			if ka == 3 or ka == 5:
				return {Bn.PEITO: 0.32, ombro: 0.43, braco: 0.25}
			if ka == 2 or ka == 6:
				return {Bn.PEITO: 0.82, ombro: 0.18}
			return {Bn.PEITO: 1.0}
		9:
			match ka:
				0, 8: return {Bn.PEITO: 1.0}
				1, 7: return {Bn.PEITO: 0.8, ombro: 0.2}
				2, 6: return {Bn.PEITO: 0.5, ombro: 0.5}
				4: return {ombro: 0.45, braco: 0.55}
				_: return {ombro: 0.55, braco: 0.45}
		_:
			if ka >= 3 and ka <= 5:
				return {Bn.PEITO: 0.58, ombro: 0.24, Bn.PESCOCO: 0.18}
			return {Bn.PEITO: 0.6, Bn.PESCOCO: 0.4}


static func _closest_on_chain(p: Vector3, pts: Array) -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-8), 0.0, 1.0)
		var q := a + ab * t
		var dd := (p - q).length_squared()
		if dd < bd:
			bd = dd
			best = q
	return best


# ------------------------------------------------------------------ Catmull-Clark

static func _subdiv(nv: int, faces: Array) -> Dictionary:
	## Um nível: vértices novos = [pontos de vértice (mesmos ids)] + [pontos de face] + [pontos de aresta].
	var nf := faces.size()
	var emap := {}
	var ev := PackedInt32Array()
	var ef: Array = []
	var fe: Array = []
	var vf: Array = []
	var ve: Array = []
	vf.resize(nv)
	ve.resize(nv)
	for i in nv:
		vf[i] = []
		ve[i] = []
	for fi in nf:
		var f: PackedInt32Array = faces[fi]
		var fes := PackedInt32Array()
		for i in 4:
			var a := f[i]
			var b := f[(i + 1) % 4]
			var key := mini(a, b) * 1000003 + maxi(a, b)
			var e: int = emap.get(key, -1)
			if e < 0:
				e = ev.size() / 2
				emap[key] = e
				ev.append_array([a, b])
				ef.append([])
				(ve[a] as Array).append(e)
				(ve[b] as Array).append(e)
			(ef[e] as Array).append(fi)
			fes.append(e)
			(vf[a] as Array).append(fi)
		fe.append(fes)
	var ne := ev.size() / 2
	var sts: Array = []
	sts.resize(nv + nf + ne)
	# pontos de vértice
	for v in nv:
		var st := {}
		var es: Array = ve[v]
		var bnd: Array = []
		for e: int in es:
			if (ef[e] as Array).size() == 1:
				bnd.append(ev[e * 2] if ev[e * 2] != v else ev[e * 2 + 1])
		if bnd.size() >= 2:
			st[v] = 0.75
			st[bnd[0]] = float(st.get(bnd[0], 0.0)) + 0.125
			st[bnd[1]] = float(st.get(bnd[1], 0.0)) + 0.125
		else:
			var fs: Array = vf[v]
			var n := float(es.size())
			for fi: int in fs:
				for u in (faces[fi] as PackedInt32Array):
					st[u] = float(st.get(u, 0.0)) + 0.25 / (n * n)
			for e: int in es:
				var u := ev[e * 2] if ev[e * 2] != v else ev[e * 2 + 1]
				st[v] = float(st.get(v, 0.0)) + 1.0 / (n * n)
				st[u] = float(st.get(u, 0.0)) + 1.0 / (n * n)
			st[v] = float(st.get(v, 0.0)) + (n - 3.0) / n
		sts[v] = st
	# pontos de face
	for fi in nf:
		var st := {}
		for u in (faces[fi] as PackedInt32Array):
			st[u] = 0.25
		sts[nv + fi] = st
	# pontos de aresta
	for e in ne:
		var a := ev[e * 2]
		var b := ev[e * 2 + 1]
		var st := {}
		var fs: Array = ef[e]
		if fs.size() == 2:
			st[a] = 0.25
			st[b] = 0.25
			for fi: int in fs:
				for u in (faces[fi] as PackedInt32Array):
					st[u] = float(st.get(u, 0.0)) + 0.0625
		else:
			st[a] = 0.5
			st[b] = 0.5
		sts[nv + nf + e] = st
	# faces novas
	var nfaces: Array = []
	for fi in nf:
		var f: PackedInt32Array = faces[fi]
		var fes: PackedInt32Array = fe[fi]
		for i in 4:
			nfaces.append(PackedInt32Array([f[i], nv + nf + fes[i], nv + fi, nv + nf + fes[(i + 3) % 4]]))
	var out := _flatten(sts)
	out["nv"] = nv + nf + ne
	out["faces"] = nfaces
	return out


static func _limit_stencil(nv: int, faces: Array) -> Dictionary:
	## Onde cada ponto de controle vai parar na superfície-limite (para ajustar a gaiola).
	var vnb: Array = []
	vnb.resize(nv)
	for i in nv:
		vnb[i] = {"e": {}, "f": {}, "nf": 0}
	var ecount := {}
	for f: PackedInt32Array in faces:
		for i in 4:
			var a := f[i]
			var b := f[(i + 1) % 4]
			var key := mini(a, b) * 1000003 + maxi(a, b)
			ecount[key] = int(ecount.get(key, 0)) + 1
	for f: PackedInt32Array in faces:
		for i in 4:
			var v := f[i]
			var d: Dictionary = vnb[v]
			d["nf"] = int(d["nf"]) + 1
			(d["e"] as Dictionary)[f[(i + 1) % 4]] = true
			(d["e"] as Dictionary)[f[(i + 3) % 4]] = true
			(d["f"] as Dictionary)[f[(i + 2) % 4]] = float((d["f"] as Dictionary).get(f[(i + 2) % 4], 0.0)) + 1.0
	var sts: Array = []
	sts.resize(nv)
	for v in nv:
		var d: Dictionary = vnb[v]
		var es: Dictionary = d["e"]
		var bnd: Array = []
		for u in es:
			var key := mini(v, u) * 1000003 + maxi(v, u)
			if int(ecount.get(key, 0)) == 1:
				bnd.append(u)
		var st := {}
		if bnd.size() >= 2:
			st[v] = 4.0 / 6.0
			st[bnd[0]] = 1.0 / 6.0
			st[bnd[1]] = 1.0 / 6.0
		else:
			var n := float(es.size())
			var den := n * (n + 5.0)
			st[v] = n * n / den
			for u in es:
				st[u] = float(st.get(u, 0.0)) + 4.0 / den
			var fd: Dictionary = d["f"]
			for u in fd:
				st[u] = float(st.get(u, 0.0)) + float(fd[u]) / den
		sts[v] = st
	return _flatten(sts)


static func _flatten(sts: Array) -> Dictionary:
	var off := PackedInt32Array()
	var idx := PackedInt32Array()
	var w := PackedFloat32Array()
	off.append(0)
	for st: Dictionary in sts:
		for u in st:
			idx.append(int(u))
			w.append(float(st[u]))
		off.append(idx.size())
	return {"off": off, "idx": idx, "w": w}


static func _apply_v(st: Dictionary, src: PackedVector3Array) -> PackedVector3Array:
	var off: PackedInt32Array = st["off"]
	var id: PackedInt32Array = st["idx"]
	var w: PackedFloat32Array = st["w"]
	var n := off.size() - 1
	var out := PackedVector3Array()
	out.resize(n)
	for i in n:
		var acc := Vector3.ZERO
		for e in range(off[i], off[i + 1]):
			acc += src[id[e]] * w[e]
		out[i] = acc
	return out


static func _apply_f(st: Dictionary, src: PackedFloat32Array, ch: int) -> PackedFloat32Array:
	var off: PackedInt32Array = st["off"]
	var id: PackedInt32Array = st["idx"]
	var w: PackedFloat32Array = st["w"]
	var n := off.size() - 1
	var out := PackedFloat32Array()
	out.resize(n * ch)
	for i in n:
		for e in range(off[i], off[i + 1]):
			var s := id[e] * ch
			var ww := w[e]
			for c in ch:
				out[i * ch + c] += src[s + c] * ww
	return out


static func _fit(lim: Dictionary, P: PackedVector3Array) -> PackedVector3Array:
	## Gaiola cuja superfície-limite passa pelos pontos anatômicos (3 passos de Jacobi).
	var C := P.duplicate()
	for it in 3:
		var Lc := _apply_v(lim, C)
		for i in C.size():
			C[i] += (P[i] - Lc[i]) * 0.9
	return C


## Fileiras do nível final (bainhas, emendas da mão, do pé e da cabeça), ordenadas pela volta.
static func _rows(T: Dictionary) -> Dictionary:
	var fam: PackedFloat32Array = T["fam"]
	var ref: PackedVector3Array = T["ref"]
	var nv2: int = T["nv2"]
	var groups := {}
	for i in nv2:
		for q in 3:
			var m := fam[i * 9 + q * 3]
			if m < 0.5:
				continue
			var s := fam[i * 9 + q * 3 + 1]
			var s4 := roundf(s * 4.0)
			if absf(s * 4.0 - s4) > 0.04:
				continue
			var side := 0
			if q != FAM_T:
				side = 1 if ref[i].x > 0.0 else -1
			var key := "%d_%d_%d" % [q, side, int(s4)]
			if not groups.has(key):
				groups[key] = []
			(groups[key] as Array).append([fam[i * 9 + q * 3 + 2], i])
	var out := {}
	for key: String in groups:
		var arr: Array = groups[key]
		arr.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var ids := PackedInt32Array()
		for e: Array in arr:
			ids.append(int(e[1]))
		out[key] = ids
	return out


static func row(fam_i: int, side: int, s: float) -> PackedInt32Array:
	var T := topo()
	return (T["rows"] as Dictionary).get("%d_%d_%d" % [fam_i, side, int(roundf(s * 4.0))], PackedInt32Array())


# ------------------------------------------------------------------ forma do corpo (por pessoa)

## Dimensões base dos anéis T0..T6 em frações da altura: [meia largura, frente, costas, centro z, expoente]
const AM := [[0.094, 0.047, 0.062, -0.004, 2.3], [0.1, 0.054, 0.072, -0.006, 2.4], [0.093, 0.058, 0.056, -0.002, 2.5],
	[0.086, 0.06, 0.052, 0.002, 2.5], [0.088, 0.06, 0.058, 0.0, 2.6], [0.092, 0.062, 0.062, -0.002, 2.6], [0.096, 0.066, 0.062, -0.004, 2.7]]
const AF := [[0.098, 0.044, 0.064, -0.006, 2.3], [0.111, 0.052, 0.078, -0.008, 2.4], [0.097, 0.056, 0.058, -0.002, 2.5],
	[0.079, 0.054, 0.05, 0.002, 2.4], [0.081, 0.055, 0.054, 0.0, 2.5], [0.083, 0.057, 0.058, -0.002, 2.5], [0.087, 0.059, 0.058, -0.004, 2.6]]
const CH := [[0.09, 0.048, 0.055, -0.002, 2.2], [0.093, 0.054, 0.06, -0.003, 2.2], [0.09, 0.062, 0.055, 0.0, 2.2],
	[0.089, 0.066, 0.052, 0.004, 2.2], [0.09, 0.064, 0.057, 0.002, 2.3], [0.091, 0.06, 0.06, 0.0, 2.3], [0.093, 0.058, 0.06, -0.002, 2.4]]

## Braço: [anel, segmento (0 braço, 1 antebraço), t no osso, deslocamento de fora, de frente, raios frente/fora/trás/dentro]
const ARM := [[1, 0, 0.3, 0.004, 0.0, [0.029, 0.031, 0.03, 0.026]], [2, 0, 0.58, 0.002, 0.001, [0.03, 0.026, 0.03, 0.025]],
	[3, 0, 0.86, 0.0, -0.001, [0.024, 0.026, 0.026, 0.026]], [4, 0, 1.0, 0.0, -0.003, [0.021, 0.025, 0.024, 0.026]],
	[5, 1, 0.2, 0.001, 0.002, [0.026, 0.027, 0.022, 0.024]], [6, 1, 0.6, 0.0, 0.001, [0.02, 0.017, 0.019, 0.016]],
	[7, 1, 0.97, 0.0, 0.0, [0.0165, 0.0105, 0.016, 0.0105]]]
## Perna: [segmento (0 coxa, 1 canela), t, deslocamento de fora, de frente, raios frente/fora/trás/dentro]
const LEG := [[0, -1.0, 0.004, 0.002, [0.05, 0.054, 0.054, 0.046]], [0, 0.42, 0.002, 0.0, [0.046, 0.046, 0.045, 0.042]],
	[0, 0.78, 0.0, 0.003, [0.039, 0.036, 0.034, 0.039]], [0, 1.0, 0.0, 0.004, [0.035, 0.033, 0.031, 0.035]],
	[1, 0.12, 0.0, 0.0, [0.033, 0.032, 0.034, 0.032]], [1, 0.32, 0.0, -0.006, [0.027, 0.031, 0.04, 0.034]],
	[1, 0.66, 0.0, -0.002, [0.022, 0.024, 0.026, 0.023]], [1, 0.95, 0.0, 0.0, [0.021, 0.019, 0.021, 0.02]]]


static func targets(j: Dictionary, g: Array, fit: Dictionary) -> PackedVector3Array:
	var T := topo()
	return _targets(T["ids"], int(T["nv"]), j, g, fit)


static func _row_dims(j: Dictionary, r: int) -> Array:
	var dev: float = j["dev"]
	var fem: float = j["fem"]
	var out: Array = []
	for c in 5:
		var adult := lerpf(float(AM[r][c]), float(AF[r][c]), fem)
		out.append(lerpf(float(CH[r][c]), adult, dev))
	var baby: float = j["baby"]
	if baby > 0.0:
		var bb := [[0.004, 0.0, 0.0], [0.004, 0.002, 0.0], [0.006, 0.01, 0.0], [0.007, 0.014, 0.0], [0.005, 0.01, 0.0], [0.003, 0.004, 0.0], [0.002, 0.0, 0.0]]
		for c in 3:
			out[c] = float(out[c]) + float(bb[r][c]) * baby
	return out


static func _targets(ids: Dictionary, nv: int, j: Dictionary, g: Array, fit: Dictionary) -> PackedVector3Array:
	var P := PackedVector3Array()
	P.resize(nv)
	var H: float = j["H"]
	var b: Dictionary = j["b"]
	var fdev: float = j["fdev"]
	var mdev: float = j["mdev"]
	var dev: float = j["dev"]
	var gf: float = j["wt"]
	var andr := float(b["androide"])
	var kyph: float = j["kyph"]
	var mu_ref := lerpf(0.12, lerpf(0.44, 0.3, float(j["fem"])), dev)
	var mr: float = float(j["mu"]) - mu_ref
	# O desvio regional soma volume dos dois lados do valor de referência.
	# Multiplicar pelo desvio geral invertia o sentido do controle nos corpos
	# menos musculosos e anulava os oito ajustes no corpo de referência.
	var volume := dev * (0.19 + 0.12 * float(j["mu"]))
	var chest := mr + volume * float(b["m_peito"])
	var back := mr + volume * float(b["m_costas"])
	var arms := mr + volume * float(b["m_bracos"])
	var thighs := mr + volume * float(b["m_coxas"])
	var calves := mr + volume * float(b["m_panturrilhas"])
	var glutes := mr + volume * float(b["m_gluteos"])
	var abs_volume := mr + volume * float(b["m_abdomen"])
	var fat := func(mult: float) -> float: return Rig.fat(H, gf, mult)
	var ease_top := float(fit.get("ease_top", 0.0)) * H
	var drape := float(fit.get("drape", 0.0))
	var top_lo := float(fit.get("top_lo", 99.0))
	var top_hi := float(fit.get("top_hi", -1.0))
	var supported := bool(fit.get("sutia", true))
	# calça/bermuda: a mesma folga da perna sobe pelo quadril até o cós (senão faz degrau na virilha)
	var ease_bot := float(fit.get("ease_leg", 0.0)) * H if float(fit.get("leg", -1.0)) > 0.0 else 0.0
	# --- tronco T0..T6
	var TT: Array = ids["T"]
	var ylev := [float(j["crotch"]) + 0.03 * H, j["hip"], j["iliac"], j["waist"], j["ribs"], j["underbust"], j["chest"]]
	var dims: Array = []
	for r in 7:
		var dm := _row_dims(j, r)
		# ossatura
		if r <= 1:
			dm[0] = float(dm[0]) * (1.0 + 0.06 * float(b["quadril"]))
		if r >= 4:
			for c in 3:
				dm[c] = float(dm[c]) * (1.0 + 0.045 * float(b["caixa"]))
		if r == 3:
			dm[0] = float(dm[0]) * (1.0 - 0.045 * float(b["cintura"]))
		dims.append(dm)
	# o peito sob a camiseta larga: a roupa cai reta do peito para baixo
	var chest_front: float = float(dims[6][1]) * H
	var chest_w: float = float(dims[6][0]) * H
	# busto
	var bust_amp: float = fdev * H * 0.03 * (1.0 + 0.55 * float(b["busto"])) * (0.6 + 1.0 * gf)
	var sag := clampf(float(j["old"]) * 0.5 + gf * 0.25 + float(b["busto"]) * 0.12 - (0.15 if supported else 0.0), 0.0, 0.8)
	var preg := float(b.get("gravidez", 0.0)) * 0.075 * H
	for r in 7:
		var dm: Array = dims[r]
		var y: float = ylev[r]
		var w: float = float(dm[0]) * H
		var df: float = float(dm[1]) * H
		var db: float = float(dm[2]) * H
		var zc: float = float(dm[3]) * H + kyph * H * [0.0, 0.0, 0.0, 0.002, 0.004, 0.007, 0.01][r]
		var n: float = dm[4]
		var row: PackedInt32Array = TT[r]
		for k in K:
			var th := TAU * float(k) / K
			var sn := sin(th)
			var cs := cos(th)
			var x := w * signf(sn) * pow(absf(sn), 2.0 / n)
			var z := (df if cs >= 0.0 else db) * signf(cs) * pow(absf(cs), 2.0 / n)
			var dirv := Vector3(x / maxf(w * w, 1e-6), 0, z / maxf((df if cs >= 0.0 else db) ** 2, 1e-6)).normalized()
			var wf := maxf(cs, 0.0) ** 2
			var wb := maxf(-cs, 0.0) ** 2
			var ws := sn * sn
			var tot := wf + wb + ws
			# gordura por região
			var mf := 0.0
			var mb := 0.0
			var ms := 0.0
			match r:
				0:
					mf = 0.45
					ms = 0.45 + 0.85 * (1.0 - andr)
					mb = 0.55 + 0.8 * (1.0 - andr)
				1:
					mf = 0.6 + 0.5 * andr
					ms = 0.45 + 0.95 * (1.0 - andr)
					mb = 0.55 + 0.85 * (1.0 - andr)
				2:
					mf = 0.8 + 1.5 * andr + 0.3 * (1.0 - andr) + 0.4 * float(b["barriga"])
					ms = 0.7 + 0.6 * andr
					mb = 0.45 + 0.2 * andr
				3:
					mf = 0.9 + 1.9 * andr + 0.5 * float(b["barriga"])
					ms = 0.7 + 0.8 * andr
					mb = 0.45 + 0.25 * andr
				4:
					mf = 0.7 + 1.4 * andr + 0.3 * float(b["barriga"])
					ms = 0.6 + 0.5 * andr
					mb = 0.45
				5:
					mf = 0.45 + 0.6 * andr
					ms = 0.5
					mb = 0.42
				6:
					mf = 0.45 + 0.35 * andr
					ms = 0.45
					mb = 0.4
			var off: float = fat.call((wf * mf + wb * mb + ws * ms) / tot)
			# músculo: glúteo, abdômen, peitoral, dorsal
			if r <= 1:
				off += wb * glutes * 0.014 * H
			if r >= 3 and r <= 4:
				off += wf * abs_volume * 0.004 * H
			if r >= 5:
				var pec := exp(-pow((absf(wrapf(th, -PI, PI)) - 0.5) / 0.4, 2.0)) * (1.0 - fdev * 0.6)
				off += pec * chest * (0.012 if r == 5 else 0.022) * H
				var lat := exp(-pow((absf(wrapf(th, -PI, PI)) - 1.95) / 0.45, 2.0))
				off += lat * back * 0.016 * H
			if ease_bot > 0.0 and r <= 2:
				off += ease_bot * [1.0, 0.85, 0.4][r]
			var p := Vector3(x, y, z + zc) + dirv * off
			# glúteos (dois lóbulos, sulco no meio) e coluna
			var ab := absf(wrapf(th, -PI, PI))
			if r <= 1:
				var lobe := exp(-pow((ab - (PI - 0.6)) / 0.38, 2.0))
				p.z -= lobe * H * (0.006 + 0.004 * float(b["gluteo"]) + 0.004 * fdev) * (1.0 + maxf(gf - 0.3, 0.0))
				if k == 8:
					p.z += 0.006 * H
				if r == 0 and cs < 0.0:
					p.y -= 0.016 * H * (-cs)
			elif k == 8:
				p.z += 0.003 * H * (1.0 + maxf(mr, 0.0) * 2.0)
			# busto e gravidez
			if bust_amp > 0.0 and r >= 5:
				var lb := exp(-pow((ab - 0.44) / 0.3, 2.0))
				if supported:
					lb = maxf(lb, 0.55 * exp(-pow(ab / 0.5, 2.0)))
				var rw: float = (0.38 + sag * 0.4) if r == 5 else (1.0 - sag * 0.25)
				p += Vector3(signf(sn) * 0.25, 0.0, 1.0) * bust_amp * lb * rw
			if preg > 0.0 and r >= 2 and r <= 5:
				var rp: float = [0.0, 0.0, 0.65, 1.0, 0.85, 0.35][r]
				p.z += preg * rp * exp(-pow(ab / 0.95, 2.0))
				p.x += signf(sn) * preg * 0.15 * rp * exp(-pow((ab - 1.2) / 0.6, 2.0))
			# roupa: folga e caimento (a camiseta cai reta do peito)
			if float(r) >= top_lo and float(r) <= top_hi:
				var rad := Vector2(p.x, p.z - zc)
				var drop := Vector2(signf(sn) * chest_w * absf(sn) * 0.96, (chest_front if cs > 0.0 else db) * cs)
				if cs > 0.0 and drop.length() > rad.length():
					rad = rad.lerp(drop, drape * wf)
				if absf(sn) > 0.5 and absf(drop.x) > absf(rad.x):
					rad.x = lerpf(rad.x, drop.x, drape * 0.5)
				rad += rad.normalized() * ease_top
				p.x = rad.x
				p.z = rad.y + zc
			P[row[k]] = p
	# --- ombros e base do pescoço (pontos de referência do lado esquerdo, espelhados)
	var ac: float = float(j["acromion"]) / H
	var df6: float = float(dims[6][1]) + Rig.fat(H, gf, 0.45) / H
	var db6: float = float(dims[6][2]) + Rig.fat(H, gf, 0.4) / H + kyph * 0.01
	var wsc: float = float(dims[6][0]) / 0.096
	var fat_sh: float = Rig.fat(H, gf, 0.35) / H
	var delt: float = (maxf(mr, -0.2) + volume * float(b["m_ombros"])) * 0.014
	var trap: float = (maxf(mr, -0.1) + volume * float(b["m_costas"])) * 0.012
	var pec7: float = chest * 0.014 * (1.0 - fdev * 0.6)
	var lat7: float = back * 0.014
	var bust7: float = bust_amp / H * maxf(0.32 - sag * 0.2, 0.05)
	var shoulder_rows := {
		7: [j["armpit"], [[0, 0, df6 * 0.93 + bust7 * 0.3], [0.042 * wsc, 0, df6 * 0.9 + pec7 + bust7], [0.074 * wsc, 0.002, df6 * 0.72 + pec7 * 0.6 + bust7 * 0.6],
			[0.094 * wsc + fat_sh * 0.5, 0.01, 0.028 + pec7 * 0.5], [0.084 * wsc + fat_sh * 0.8, -0.004, -0.006], [0.092 * wsc + fat_sh * 0.6 + lat7, 0.008, -0.04],
			[0.078 * wsc + lat7, 0.004, -db6 * 0.92], [0.04 * wsc, 0.002, -db6], [0, 0.002, -db6 * 0.96]]],
		8: [(float(j["armpit"]) + float(j["shoulder"])) * 0.5, [[0, 0, df6 * 0.82], [0.04 * wsc, 0, df6 * 0.8 + pec7 * 0.6], [0.074 * wsc, 0.003, df6 * 0.62 + pec7 * 0.4],
			[ac - 0.01 + delt * 0.6 + fat_sh * 0.4, 0.004, 0.03 + delt * 0.4], [0, 0, 0], [ac - 0.014 + delt * 0.6 + fat_sh * 0.4, 0.004, -0.044 - delt * 0.3],
			[0.074 * wsc, 0.004, -db6 * 0.98], [0.038 * wsc, 0.004, -db6 * 1.04], [0, 0.004, -db6]]],
		9: [j["shoulder"], [[0, 0.004, 0.034 + fat_sh * 0.5], [0.034, 0.002, 0.038 + fat_sh * 0.5], [0.068 * (0.5 + 0.5 * wsc), -0.002, 0.034 + fat_sh * 0.4],
			[ac - 0.014 + delt * 0.4, -0.004 + delt * 0.2, 0.018], [ac + delt * 0.5 + fat_sh * 0.3, -0.007 + delt * 0.4, -0.006], [ac - 0.016 + delt * 0.4, -0.004 + delt * 0.2, -0.032],
			[0.07 * (0.5 + 0.5 * wsc), 0.006 + trap * 0.5, -0.05 - fat_sh * 0.4 - kyph * 0.01], [0.034, 0.01 + trap * 0.3, -0.056 - fat_sh * 0.4 - kyph * 0.012], [0, 0.012, -0.056 - fat_sh * 0.4 - kyph * 0.012]]],
		10: [j["neck"], [[0, -0.004, 0.028 + fat_sh * 0.6], [0.025, -0.003, 0.028 + fat_sh * 0.6], [0.044 + fat_sh * 0.4, -0.001, 0.02 + fat_sh * 0.4],
			[0.056 + trap * 0.4 + fat_sh * 0.5, 0.0015 + trap * 0.4, 0.006], [0.06 + trap * 0.5 + fat_sh * 0.5, 0.003 + trap * 0.7, -0.012], [0.054 + trap * 0.4 + fat_sh * 0.4, 0.005 + trap * 0.7, -0.03 - fat_sh * 0.3],
			[0.043, 0.007 + trap * 0.5, -0.041 - fat_sh * 0.4], [0.024, 0.009, -0.047 - fat_sh * 0.4], [0, 0.01, -0.048 - fat_sh * 0.4]]],
	}
	var kid: float = j["kid"]
	for r: int in shoulder_rows:
		var spec: Array = shoulder_rows[r]
		var y0: float = spec[0]
		var pts: Array = spec[1]
		var zsh: float = kyph * H * float([0.014, 0.018, 0.024, 0.03][r - 7])
		var row: PackedInt32Array = TT[r]
		for k in K:
			if row[k] < 0:
				continue
			var ka := k if k <= 8 else 16 - k
			var s := 1.0 if k <= 8 else -1.0
			var e: Array = pts[ka]
			var p := Vector3(float(e[0]) * s * H, y0 + float(e[1]) * H, float(e[2]) * H + zsh)
			if kid > 0.0 and r == 10:
				p.x *= 1.0 + 0.08 * kid
			if float(r) >= top_lo and float(r) <= top_hi:
				var rad := Vector2(p.x, p.z)
				p.x += signf(rad.x) * ease_top * absf(rad.normalized().x)
				p.z += signf(rad.y) * ease_top * absf(rad.normalized().y)
			P[row[k]] = p
	# --- pescoço
	var NN: Array = ids["N"]
	var neck_r: float = 0.033 * H * (1.0 + mr * 0.25 + maxf(gf - 0.3, 0.0) * 0.6) * lerpf(1.0, 0.87, fdev) * (1.0 + 0.06 * kid)
	var neck_top: float = 0.033 * H * (1.0 + maxf(gf - 0.3, 0.0) * 0.25) * lerpf(1.0, 0.87, fdev) * (1.0 + 0.06 * kid)
	var nz := kyph * H * 0.034
	var chin: float = j["chin"]
	var neck_y: float = j["neck"]
	for r in 2:
		var row: PackedInt32Array = NN[r]
		for k in K:
			var th := TAU * float(k) / K
			var sn := sin(th)
			var cs := cos(th)
			# o topo do pescoço (embaixo do maxilar) engrossa menos com músculo e gordura que a base
			var rr := neck_r if r == 0 else lerpf(neck_r, neck_top, 0.65) * 0.97
			var p: Vector3
			if r == 0:
				p = Vector3(sn * rr, (neck_y + chin) * 0.5 + 0.004 * H - cs * 0.006 * H, -0.006 * H + nz + cs * rr * (1.0 if cs > 0.0 else 1.04))
				if k == 0:
					p.z += 0.005 * H * mdev
			else:
				# topo do pescoço: na frente fica embaixo do queixo (a cabeça emenda aqui)
				var yf := chin - 0.008 * H
				var yb := chin + 0.042 * H
				p = Vector3(sn * rr * 0.96, lerpf(yb, yf, cs * 0.5 + 0.5), -0.002 * H + nz * 1.15 + cs * rr * (1.05 if cs > 0.0 else 1.0))
			P[row[k]] = p
	# --- períneo
	P[int(ids["pc"])] = Vector3(0, float(j["crotch"]) - 0.002 * H, -0.006 * H)
	# --- braços
	var AA: Array = ids["A"]
	var sleeve_s := float(fit.get("sleeve", -1.0))
	var ease_arm := float(fit.get("ease_arm", 0.0)) * H
	var arm_k: float = 1.0
	var arm_fat := func(mult: float) -> float: return Rig.fat(H, gf, mult)
	for si in 2:
		var s := 1.0 if si == 0 else -1.0
		var bi := Bn.BRACO_E if si == 0 else Bn.BRACO_D
		var S: Vector3 = g[bi]
		var E: Vector3 = g[bi + 1]
		var W: Vector3 = g[bi + 2]
		var rows: Array = AA[si]
		# deltoide (anel 1, inclinado para fora e para baixo)
		var a1 := [[0.012, -0.018, 0.034], [0.026, -0.012, 0.024], [0.03, -0.014, 0.0], [0.025, -0.012, -0.026],
			[0.01, -0.02, -0.036], [-0.003, -0.034, -0.025], [-0.006, -0.042, -0.002], [-0.002, -0.034, 0.022]]
		var dsc := 1.0 + delt * 18.0 + maxf(gf - 0.3, 0.0) * 0.22
		var cen := S + Vector3(0.012 * s, -0.026, 0.0) * H
		for m in KA:
			var e: Array = a1[m]
			var p := S + Vector3(float(e[0]) * s, float(e[1]), float(e[2])) * H
			p = cen + (p - cen) * dsc
			if sleeve_s >= 1.0:
				p += (p - cen).normalized() * ease_arm
			P[(rows[0] as PackedInt32Array)[m]] = p
		for spec: Array in ARM:
			var ri: int = spec[0]
			var a := S if int(spec[1]) == 0 else E
			var bpt := E if int(spec[1]) == 0 else W
			var d := (bpt - a).normalized()
			var c := a.lerp(bpt, spec[2])
			var f := (Vector3.BACK - d * Vector3.BACK.dot(d)).normalized()
			var l := f.cross(d).normalized() * s
			var rads: Array = spec[5]
			var rF := float(rads[0]) * H
			var rL := float(rads[1]) * H
			var rB := float(rads[2]) * H
			var rM := float(rads[3]) * H
			# músculo e gordura do braço
			var up := int(spec[1]) == 0
			if ri <= 3:
				var bic := arms * (1.0 - fdev * 0.4)
				rF += bic * 0.012 * H * (1.0 if ri == 2 else 0.5)
				rB += bic * 0.009 * H
				rL += (delt * H * 0.8 if ri == 1 else bic * 0.004 * H)
				var fa: float = arm_fat.call(0.3 + 0.25 * (1.0 - andr))
				rF += fa * 0.85
				rL += fa
				rM += fa * 1.1
				rB += fa * 1.3
			elif ri == 4:
				var fa: float = arm_fat.call(0.3)
				rF += fa
				rL += fa
				rB += fa
				rM += fa
			else:
				var fo: float = arm_fat.call(0.28 if ri < 7 else 0.14)
				var fm := arms * (0.006 if ri == 5 else 0.003) * H
				rF += fo + fm
				rL += fo + fm
				rB += fo + fm * 0.6
				rM += fo + fm * 0.6
			c += l * float(spec[3]) * H + f * float(spec[4]) * H
			var ease := ease_arm * (1.0 if float(ri + 1) <= sleeve_s + 0.01 else 0.0)
			if ease > 0.0 and ri <= 2 and sleeve_s < 4.0:
				ease *= 1.25    # manga curta é larga
			var row: PackedInt32Array = rows[ri]
			for m in KA:
				var ps := TAU * float(m) / KA
				var cp := cos(ps)
				var sp := sin(ps)
				var p := c + f * cp * ((rF if cp >= 0.0 else rB) + ease) + l * sp * ((rL if sp >= 0.0 else rM) + ease)
				P[row[m]] = p
	# --- pernas
	var LL: Array = ids["L"]
	var leg_s := float(fit.get("leg", -1.0))
	var ease_leg := float(fit.get("ease_leg", 0.0)) * H
	var straight := float(fit.get("straight", 0.0))
	var knee_r := 0.0
	for si in 2:
		var s := 1.0 if si == 0 else -1.0
		var ci := Bn.COXA_E if si == 0 else Bn.COXA_D
		var Hj: Vector3 = g[ci]
		var Kn: Vector3 = g[ci + 1]
		var An: Vector3 = g[ci + 2]
		var rows: Array = LL[si]
		for ri in NL:
			var spec: Array = LEG[ri]
			var a := Hj if int(spec[0]) == 0 else Kn
			var bpt := Kn if int(spec[0]) == 0 else An
			var t := float(spec[1])
			if t < 0.0:
				t = (Hj.y - (float(j["crotch"]) - 0.025 * H)) / maxf(Hj.y - Kn.y, 0.01)
			var d := (bpt - a).normalized()
			var c := a.lerp(bpt, t)
			var f := (Vector3.BACK - d * Vector3.BACK.dot(d)).normalized()
			var l := f.cross(d).normalized() * s
			var rads: Array = spec[4]
			var rF := float(rads[0]) * H
			var rL := float(rads[1]) * H
			var rB := float(rads[2]) * H
			var rM := float(rads[3]) * H
			if ri <= 2:
				var fem_th := 1.0 + 0.07 * fdev
				rF *= fem_th
				rL *= fem_th
				rB *= fem_th
				rM *= fem_th
				var ft: float = fat.call(0.42 + 0.62 * (1.0 - andr))
				rF += ft
				rL += ft
				rB += ft * 1.15
				rM += ft * 1.25
				var q := thighs
				rF += q * 0.014 * H
				rL += q * 0.012 * H
				rB += q * 0.008 * H
				rM += q * (0.006 if ri < 2 else 0.01) * H
			elif ri == 3:
				var fk: float = fat.call(0.5)
				rF += fk
				rL += fk
				rB += fk
				rM += fk * 1.3
			else:
				var fc: float = fat.call(0.4 if ri < 7 else 0.16)
				var cv := calves * (0.01 if ri == 5 else 0.004) * H
				rF += fc
				rL += fc + cv * 0.5
				rB += fc + cv
				rM += fc + cv * 0.8
			c += l * float(spec[2]) * H + f * float(spec[3]) * H
			if ri == 3:
				knee_r = (rF + rB + rL + rM) * 0.25
			var row: PackedInt32Array = rows[ri]
			var covered := float(ri + 1) <= leg_s + 0.01
			for m in KL:
				var ph: float = LEG_PHI[m]
				var cp := cos(ph)
				var sp := sin(ph)
				var rf2 := rF if cp >= 0.0 else rB
				var rl2 := rL if sp >= 0.0 else rM
				if covered:
					rf2 += ease_leg
					rl2 += ease_leg
					if ri >= 4 and straight > 0.0:
						# calça reta: do joelho para baixo o pano não segue a panturrilha
						rf2 = maxf(rf2, lerpf(rf2, knee_r * 1.02 + ease_leg, straight))
						rl2 = maxf(rl2, lerpf(rl2, knee_r * 0.98 + ease_leg, straight))
				var p := c + f * cp * rf2 + l * sp * rl2
				if ri <= 2:
					p.x = s * maxf(p.x * s, 0.006 * H)
				P[row[m]] = p
	MakeHuman.body(P, j)
	if leg_s >= 1.0:
		_drape_thighs(P, TT, LL, leg_s)
	return P


## Na passagem do tronco para as duas pernas o molde muda de eixo.
## O tecido acompanha o volume da coxa desde o quadril, sem um ressalto
## no primeiro anel. Mantém o gancho central e a abertura dos shorts.
static func _drape_thighs(points: PackedVector3Array, torso: Array, legs: Array, hem: float) -> void:
	var cover := smoothstep(1.0, 2.5, hem)
	for side in 2:
		var rows: Array = legs[side]
		for k in range(1, 8):
			var col := k if side == 0 else K - k
			var id: int = torso[0][col]
			var hip := points[torso[1][col]]
			var upper := points[rows[0][k]].lerp(points[rows[1][k]], 0.2)
			var seat := points[id]
			var curve := hip.lerp(upper, 0.72)
			curve.y = seat.y
			seat = seat.lerp(curve, 0.89)
			points[id] = seat
			var thigh := points[rows[2][k]]
			for r in 2:
				var vi: int = rows[r][k]
				var p := points[vi]
				var t := (seat.y - p.y) / maxf(seat.y - thigh.y, 0.001)
				var draped := seat.lerp(thigh, smoothstep(0.0, 1.13, t))
				draped.y = p.y
				points[vi] = p.lerp(draped, 0.94 * cover)


# ------------------------------------------------------------------ montagem por pessoa

## Superfície do corpo de uma pessoa no nível final: posições e normais. `fit` vazio = corpo nu;
## com folgas (ver HumanBuilder / Wear) = a superfície por onde passa a roupa.
static func surface(j: Dictionary, g: Array, fit: Dictionary) -> Dictionary:
	var V := positions(j, g, fit)
	return {"pos": V, "nrm": normals(V)}


## O molde que controla a pele HM08 precisa só das posições. A casca das
## roupas também pede normais, que são calculadas por surface.
static func positions(j: Dictionary, g: Array, fit: Dictionary) -> PackedVector3Array:
	var T := topo()
	var P := _targets(T["ids"], int(T["nv"]), j, g, fit)
	var C := _fit(T["lim"], P)
	return _apply_v(T["s2"], _apply_v(T["s1"], C))


## Normais do nível final pelas faces (quadrados).
static func normals(V: PackedVector3Array) -> PackedVector3Array:
	var T := topo()
	var q: PackedInt32Array = T["quads"]
	var nrm := PackedVector3Array()
	nrm.resize(V.size())
	var nq := q.size() / 4
	for f in nq:
		var a := q[f * 4]
		var b := q[f * 4 + 1]
		var c := q[f * 4 + 2]
		var d := q[f * 4 + 3]
		var n := (V[c] - V[a]).cross(V[d] - V[b])
		nrm[a] += n
		nrm[b] += n
		nrm[c] += n
		nrm[d] += n
	for i in nrm.size():
		nrm[i] = nrm[i].normalized()
	return nrm


## Triângulos (frente horária vista de fora) dos quadrados em que `keep` deixa passar.
## `keep` tem um byte por vértice; `mode` 0 = fica se algum canto tem 1 (peça de roupa),
## 1 = fica se algum canto tem 0 (corpo: some o que está todo coberto). `remap` troca os índices.
static func tris(level: int, keep: PackedByteArray, mode: int, remap: PackedInt32Array = PackedInt32Array()) -> PackedInt32Array:
	var T := topo()
	var q: PackedInt32Array = T["quads" if level == 0 else ("quads1" if level == 1 else "quads0")]
	var out := PackedInt32Array()
	var nq := q.size() / 4
	var use_map := remap.size() > 0
	for f in nq:
		var a := q[f * 4]
		var b := q[f * 4 + 1]
		var c := q[f * 4 + 2]
		var d := q[f * 4 + 3]
		var sum := keep[a] + keep[b] + keep[c] + keep[d]
		if (mode == 0 and sum == 0) or (mode == 1 and sum == 4):
			continue
		if use_map:
			a = remap[a]
			b = remap[b]
			c = remap[c]
			d = remap[d]
		out.append_array([a, c, b, a, d, c])
	return out
