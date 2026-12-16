class_name Dismember
extends RefCounted
## Desmembramento de verdade (GDD cap. 4.3): a malha do corpo (pele e roupa) é cortada no ponto
## de corte, o toco ganha uma tampa interna (pele, carne, gordura e osso) e a parte separada vira
## um objeto físico com a mesma tampa, posado exatamente como estava no instante do corte.
##
## Como corta: cada triângulo vai para o lado do osso que mais pesa nos três vértices (o peso dos
## ossos da parte separada passa de 0,5 = vai embora). No corpo, o peso desses ossos passa para o
## osso pai, então o toco fica firme e acompanha a animação e o ragdoll. A borda entre os dois
## lados vira a tampa: anéis da borda para o centro (pele, carne, osso), com o centro um pouco
## para fora (o osso aparece).
##
## Só é chamado por `Wounds`, que já passou pelo ActionGate (adulto e violência ligada).

const Bn = preload("res://scripts/actors/body/bones.gd")
const LAYER_PIECE := 128          # a mesma camada do ragdoll: bate no mundo e em outros corpos

## massa relativa (ao peso da pessoa) de cada parte separada
const MASS := {
	Bn.CABECA: 0.075, Bn.BRACO_E: 0.05, Bn.BRACO_D: 0.05, Bn.ANTEBRACO_E: 0.022, Bn.ANTEBRACO_D: 0.022,
	Bn.MAO_E: 0.007, Bn.MAO_D: 0.007, Bn.COXA_E: 0.16, Bn.COXA_D: 0.16, Bn.CANELA_E: 0.06,
	Bn.CANELA_D: 0.06, Bn.PE_E: 0.015, Bn.PE_D: 0.015,
}

const SKIN_EDGE := Color(0.42, 0.06, 0.05)
const MEAT := Color(0.55, 0.07, 0.07)
const FAT := Color(0.85, 0.72, 0.52)
const BONE := Color(0.9, 0.86, 0.76)
const MARROW := Color(0.5, 0.12, 0.1)

static var _flesh: StandardMaterial3D
static var pieces: Array = []      # partes soltas no mundo (as mais velhas somem quando passa do limite)
const MAX_PIECES := 60


static func flesh_material() -> StandardMaterial3D:
	if _flesh == null:
		_flesh = StandardMaterial3D.new()
		_flesh.vertex_color_use_as_albedo = true
		_flesh.roughness = 0.28
		_flesh.metallic_specular = 0.6
		_flesh.cull_mode = BaseMaterial3D.CULL_DISABLED
		_flesh.rim_enabled = true
		_flesh.rim = 0.15
	return _flesh


## Corta o corpo `nb` no osso `cut`. Devolve a parte solta (RigidBody3D), ou null se só o corpo
## foi refeito (ao reaparecer na tela já sem o membro, `spawn_piece` = false).
static func cut(nb: Node3D, cut_bone: int, impulse := Vector3.ZERO, spawn_piece := true) -> RigidBody3D:
	var body: Node3D = nb.get("body")
	if body == null:
		return null
	var sk: Skeleton3D = body.get_node_or_null("esqueleto")
	var mi: MeshInstance3D = sk.get_node_or_null("malha") if sk else null
	if mi == null or mi.mesh == null:
		return null
	var sub := Wounds.subtree(cut_bone)
	var parent: int = Bn.PARENTS[cut_bone]
	var res := split_mesh(mi.mesh as ArrayMesh, sub, parent, sk)
	mi.mesh = res["keep"]
	# o ragdoll (se houver) para de colidir com a parte que saiu
	var rd = nb.get("ragdoll")
	if rd:
		for bi: int in (rd as Ragdoll).bones:
			if bi in sub:
				var pb: PhysicalBone3D = (rd as Ragdoll).bones[bi]
				pb.collision_layer = 0
				pb.collision_mask = 0
	if not spawn_piece:
		return null
	var arrs: Array = res["piece"]
	if arrs.is_empty():
		return null
	var kg := 70.0
	var p: Person = nb.get("person")
	if p:
		kg = Anatomy.kg(p.looks)
	var piece := _make_piece(arrs, sk, mi.mesh as ArrayMesh, res["materials"], kg * float(MASS.get(cut_bone, 0.03)))
	var holder: Node = GoreFx.current if GoreFx.current else nb.get_parent()
	holder.add_child(piece)
	piece.global_transform = Transform3D(Basis.IDENTITY, piece.get_meta("centro"))
	piece.linear_velocity = impulse / maxf(piece.mass, 0.5) * 0.35 + Vector3(randf_range(-0.6, 0.6), 1.2, randf_range(-0.6, 0.6))
	piece.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	pieces.append(piece)
	while pieces.size() > MAX_PIECES:
		var old: Node = pieces.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	if GoreFx.current:
		GoreFx.current.stump_jet(piece, piece.get_meta("tampa_local"), 2.5)
		GoreFx.current.stump_jet(nb, Vector3.ZERO, 7.0, sk, parent, cut_bone)
	return piece


## Divide a malha. Devolve {keep: ArrayMesh (corpo com tampa, com pele), piece: [arrays por
## superfície + tampa, já posados no mundo], materials}.
static func split_mesh(mesh: ArrayMesh, sub: Array, parent: int, sk: Skeleton3D) -> Dictionary:
	var keep := ArrayMesh.new()
	var piece_surfs: Array = []
	var mats: Array = []
	var sub_set := {}
	for b: int in sub:
		sub_set[b] = true
	# borda (de todas as superfícies) para montar a tampa
	var rim_pos := PackedVector3Array()           # posição de descanso
	var rim_nrm := PackedVector3Array()
	var rim_edges: Array = []                     # pares de índices em rim_*
	var rim_bw_body: Array = []                   # [ossos, pesos] no corpo (já reponderado)
	var rim_bw_orig: Array = []
	var cap_surface_i := -1
	for s in mesh.get_surface_count():
		var fmt := mesh.surface_get_format(s)
		var a := mesh.surface_get_arrays(s)
		var mat := mesh.surface_get_material(s)
		if mesh.surface_get_name(s) == "tampa":
			cap_surface_i = s
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var Bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var nv := V.size()
		if nv == 0 or Bo.size() == 0:
			keep.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, _flags(fmt))
			keep.surface_set_material(keep.get_surface_count() - 1, mat)
			keep.surface_set_name(keep.get_surface_count() - 1, mesh.surface_get_name(s))
			continue
		var per := Bo.size() / nv
		var ws := PackedFloat32Array()
		ws.resize(nv)
		for v in nv:
			var acc := 0.0
			for k in per:
				if sub_set.has(Bo[v * per + k]):
					acc += W[v * per + k]
			ws[v] = acc
		var ik := PackedInt32Array()
		var ip := PackedInt32Array()
		var tri_side := PackedByteArray()
		var nt := I.size() / 3
		tri_side.resize(nt)
		for t in nt:
			var a0 := I[t * 3]
			var a1 := I[t * 3 + 1]
			var a2 := I[t * 3 + 2]
			var go := (ws[a0] + ws[a1] + ws[a2]) / 3.0 > 0.5
			tri_side[t] = 1 if go else 0
			if go:
				ip.append_array([a0, a1, a2])
			else:
				ik.append_array([a0, a1, a2])
		# borda: aresta de um triângulo que fica com outro que sai
		var edge_side := {}
		for t in nt:
			for e in 3:
				var u := I[t * 3 + e]
				var w := I[t * 3 + (e + 1) % 3]
				var key := Vector2i(mini(u, w), maxi(u, w))
				var m: int = edge_side.get(key, 0)
				edge_side[key] = m | (1 << tri_side[t])
		# vértices iguais em posição (costuras de UV) também contam como a mesma aresta
		var local_map := {}
		for t in nt:
			if tri_side[t] != 0:
				continue
			for e in 3:
				var u := I[t * 3 + e]
				var w := I[t * 3 + (e + 1) % 3]
				if int(edge_side.get(Vector2i(mini(u, w), maxi(u, w)), 0)) == 3:
					var ru := _rim_vertex(local_map, u, V, a[Mesh.ARRAY_NORMAL], Bo, W, per, sub_set, parent, rim_pos, rim_nrm, rim_bw_body, rim_bw_orig)
					var rw := _rim_vertex(local_map, w, V, a[Mesh.ARRAY_NORMAL], Bo, W, per, sub_set, parent, rim_pos, rim_nrm, rim_bw_body, rim_bw_orig)
					rim_edges.append(Vector2i(ru, rw))
		# a parte que sai (pesos originais, para posar como estava)
		if ip.size() > 0:
			piece_surfs.append({"V": V, "N": a[Mesh.ARRAY_NORMAL], "C": a[Mesh.ARRAY_COLOR], "B": Bo, "W": W, "per": per, "I": ip, "mat": mat, "arrays": a, "fmt": fmt})
		# o corpo: tira os triângulos e passa o peso da parte para o osso pai
		var Bk := Bo.duplicate()
		var Wk := W.duplicate()
		for v in nv:
			if ws[v] <= 0.0:
				continue
			var moved := 0.0
			var slot_parent := -1
			for k in per:
				var bi := Bk[v * per + k]
				if sub_set.has(bi):
					moved += Wk[v * per + k]
					Wk[v * per + k] = 0.0
					Bk[v * per + k] = 0
				elif bi == parent and Wk[v * per + k] > 0.0:
					slot_parent = k
			if slot_parent < 0:
				for k in per:
					if Wk[v * per + k] == 0.0:
						slot_parent = k
						Bk[v * per + k] = parent
						break
			if slot_parent >= 0:
				Wk[v * per + slot_parent] += moved
		var ak := a.duplicate()
		ak[Mesh.ARRAY_BONES] = Bk
		ak[Mesh.ARRAY_WEIGHTS] = Wk
		ak[Mesh.ARRAY_INDEX] = ik
		if ik.size() > 0:
			keep.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ak, [], {}, _flags(fmt))
			keep.surface_set_material(keep.get_surface_count() - 1, mat)
			keep.surface_set_name(keep.get_surface_count() - 1, mesh.surface_get_name(s))
		mats.append(mat)
	# tampa do toco (no corpo, com pele de ossos) e da parte (posada)
	var cap_c := Vector3.ZERO
	for pp in rim_pos:
		cap_c += pp
	if rim_pos.size() > 0:
		cap_c /= float(rim_pos.size())
	var out_dir := (sk.get_bone_global_rest(sub[0]).origin - sk.get_bone_global_rest(parent).origin).normalized()
	if rim_edges.size() > 0:
		var cap := _cap_arrays(rim_pos, rim_nrm, rim_edges, rim_bw_body, cap_c, out_dir, parent, true)
		keep.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cap, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if (rim_bw_body[0][0] as PackedInt32Array).size() == 8 else 0)
		keep.surface_set_material(keep.get_surface_count() - 1, flesh_material())
		keep.surface_set_name(keep.get_surface_count() - 1, "tampa")
	var piece: Array = []
	if piece_surfs.size() > 0:
		piece = _pose_piece(piece_surfs, sk)
		if rim_edges.size() > 0:
			var capp := _cap_arrays(rim_pos, rim_nrm, rim_edges, rim_bw_orig, cap_c, -out_dir, sub[0], false)
			piece.append(_pose_arrays(capp, sk, flesh_material()))
	return {"keep": keep, "piece": piece, "materials": mats}


static func _flags(fmt: int) -> int:
	var keep_bits := (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
			| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
			| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) \
			| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT) \
			| Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	return fmt & keep_bits


static func _rim_vertex(map: Dictionary, v: int, V: PackedVector3Array, N: PackedVector3Array, Bo: PackedInt32Array, W: PackedFloat32Array,
		per: int, sub_set: Dictionary, parent: int, rim_pos: PackedVector3Array, rim_nrm: PackedVector3Array, bw_body: Array, bw_orig: Array) -> int:
	if map.has(v):
		return map[v]
	var i := rim_pos.size()
	map[v] = i
	rim_pos.append(V[v])
	rim_nrm.append(N[v] if v < N.size() else Vector3.UP)
	var bo := PackedInt32Array()
	var wo := PackedFloat32Array()
	var bb := PackedInt32Array()
	var wb := PackedFloat32Array()
	bo.resize(per)
	wo.resize(per)
	bb.resize(per)
	wb.resize(per)
	var moved := 0.0
	for k in per:
		bo[k] = Bo[v * per + k]
		wo[k] = W[v * per + k]
		if sub_set.has(Bo[v * per + k]):
			moved += W[v * per + k]
		else:
			bb[k] = Bo[v * per + k]
			wb[k] = W[v * per + k]
	# no corpo, o peso da parte vai para o pai
	var put := false
	for k in per:
		if bb[k] == parent and wb[k] > 0.0:
			wb[k] += moved
			put = true
			break
	if not put:
		for k in per:
			if wb[k] == 0.0:
				bb[k] = parent
				wb[k] = moved
				break
	bw_body.append([bb, wb])
	bw_orig.append([bo, wo])
	return i


## Tampa em anéis: borda (pele ensanguentada), carne, gordura fina, osso e medula no centro.
static func _cap_arrays(rp: PackedVector3Array, rn: PackedVector3Array, edges: Array, bw: Array, c: Vector3, out_dir: Vector3, center_bone: int, body_side: bool) -> Array:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	var per: int = (bw[0][0] as PackedInt32Array).size()
	# raio médio da borda (para o tamanho do osso)
	var rad := 0.0
	for p in rp:
		rad += (p - c).length()
	rad /= maxf(float(rp.size()), 1.0)
	var rings := [[0.0, SKIN_EDGE, 0.0], [0.12, MEAT, -0.04], [0.55, MEAT.darkened(0.15), 0.02], [0.72, FAT, 0.05], [0.78, BONE, 0.12], [0.93, MARROW, 0.1]]
	var nr := rings.size()
	var base := []
	for i in rp.size():
		var row := []
		for r: Array in rings:
			var k: float = r[0]
			var p := rp[i].lerp(c, k)
			if k >= 0.72:
				# o osso é redondo e menor que a carne: puxa para um círculo em volta do centro
				var dv := p - c
				var bone_r := rad * 0.24 * (1.0 - (k - 0.72) / 0.28 * 0.6)
				p = c + dv.normalized() * minf(dv.length(), bone_r) if dv.length() > 0.0001 else c
			p += out_dir * rad * float(r[2])
			row.append(V.size())
			V.append(p)
			N.append(out_dir)
			C.append(r[1])
			_bw(B, W, per, bw[i] if k < 0.5 else [], center_bone)
		base.append(row)
	var ci := V.size()
	V.append(c + out_dir * rad * 0.08)
	N.append(out_dir)
	C.append(MARROW.darkened(0.3))
	_bw(B, W, per, [], center_bone)
	for e: Vector2i in edges:
		var ra: Array = base[e.x]
		var rb: Array = base[e.y]
		for k in nr - 1:
			I.append_array([ra[k], rb[k], ra[k + 1]])
			I.append_array([rb[k], rb[k + 1], ra[k + 1]])
		I.append_array([ra[nr - 1], rb[nr - 1], ci])
	if not body_side:
		pass
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_BONES] = B
	arr[Mesh.ARRAY_WEIGHTS] = W
	arr[Mesh.ARRAY_INDEX] = I
	return arr


static func _bw(B: PackedInt32Array, W: PackedFloat32Array, per: int, src: Array, bone: int) -> void:
	if src.is_empty():
		B.append(bone)
		W.append(1.0)
		for k in per - 1:
			B.append(0)
			W.append(0.0)
	else:
		B.append_array(src[0])
		W.append_array(src[1])


## Posa a parte que saiu como ela estava (pele de ossos calculada uma vez, na CPU).
static func _pose_piece(surfs: Array, sk: Skeleton3D) -> Array:
	var out: Array = []
	for sf: Dictionary in surfs:
		var a: Array = (sf["arrays"] as Array).duplicate()
		a[Mesh.ARRAY_INDEX] = sf["I"]
		out.append(_pose_arrays(a, sk, sf["mat"], _flags(int(sf["fmt"]))))
	return out


static func _pose_arrays(a: Array, sk: Skeleton3D, mat: Material, fmt := 0) -> Dictionary:
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var Bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var nv := V.size()
	var per := Bo.size() / maxi(nv, 1)
	var M: Array = []
	for b in sk.get_bone_count():
		M.append(sk.global_transform * sk.get_bone_global_pose(b) * sk.get_bone_global_rest(b).affine_inverse())
	var PV := PackedVector3Array()
	var PN := PackedVector3Array()
	PV.resize(nv)
	PN.resize(nv)
	# só os vértices usados
	var used := PackedByteArray()
	used.resize(nv)
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in I:
		used[i] = 1
	for v in nv:
		if used[v] == 0:
			continue
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		var tw := 0.0
		for k in per:
			var w := W[v * per + k]
			if w <= 0.0:
				continue
			var m: Transform3D = M[Bo[v * per + k]]
			p += (m * V[v]) * w
			n += (m.basis * N[v]) * w
			tw += w
		if tw > 0.0:
			PV[v] = p / tw
			PN[v] = n.normalized()
	var out := a.duplicate()
	out[Mesh.ARRAY_VERTEX] = PV
	out[Mesh.ARRAY_NORMAL] = PN
	out[Mesh.ARRAY_BONES] = null
	out[Mesh.ARRAY_WEIGHTS] = null
	return {"arrays": _compact(out, used), "mat": mat, "fmt": fmt & ~Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS}


## Tira os vértices que nenhum triângulo usa (a parte solta fica só com o que é dela).
static func _compact(a: Array, used: PackedByteArray) -> Array:
	var nv := used.size()
	var remap := PackedInt32Array()
	remap.resize(nv)
	var n := 0
	for v in nv:
		remap[v] = n if used[v] else -1
		if used[v]:
			n += 1
	var out := a.duplicate()
	for k in Mesh.ARRAY_MAX:
		if k == Mesh.ARRAY_INDEX or a[k] == null:
			continue
		var src = a[k]
		var size: int = src.size()
		if size == 0 or size % nv != 0:
			continue
		var per := size / nv
		var dst = src.duplicate()
		dst.resize(n * per)
		var w := 0
		for v in nv:
			if used[v]:
				for c in per:
					dst[w * per + c] = src[v * per + c]
				w += 1
		out[k] = dst
	var I: PackedInt32Array = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
	for i in I.size():
		I[i] = remap[I[i]]
	out[Mesh.ARRAY_INDEX] = I
	return out


static func _make_piece(surfs: Array, sk: Skeleton3D, _mesh: ArrayMesh, _mats: Array, kg: float) -> RigidBody3D:
	# centro de massa = média dos vértices usados (no mundo)
	var c := Vector3.ZERO
	var n := 0
	var pts := PackedVector3Array()
	for sf: Dictionary in surfs:
		var a: Array = sf["arrays"]
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var step := maxi(I.size() / 90, 1)
		for k in range(0, I.size(), 1):
			c += V[I[k]]
			n += 1
			if k % step == 0:
				pts.append(V[I[k]])
	c /= maxf(float(n), 1.0)
	var mesh := ArrayMesh.new()
	var cap_local := Vector3.ZERO
	for sf: Dictionary in surfs:
		var a: Array = (sf["arrays"] as Array).duplicate()
		var V: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		for i in V.size():
			V[i] -= c
		a[Mesh.ARRAY_VERTEX] = V
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, int(sf["fmt"]))
		mesh.surface_set_material(mesh.get_surface_count() - 1, sf["mat"])
		if sf["mat"] == flesh_material():
			var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if I.size() > 0:
				cap_local = V[I[I.size() - 1]]
	var rb := RigidBody3D.new()
	rb.name = "parte_solta"
	rb.mass = maxf(kg, 0.3)
	rb.collision_layer = LAYER_PIECE
	rb.collision_mask = 1 | 64 | LAYER_PIECE
	rb.linear_damp = 0.05
	rb.angular_damp = 0.6
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.08
	rb.physics_material_override = pm
	rb.continuous_cd = true
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = "malha"
	mi.layers = HumanBuilder.BODY_LAYER
	rb.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	var lp := PackedVector3Array()
	for p in pts:
		lp.append(p - c)
	sh.points = lp
	cs.shape = sh
	rb.add_child(cs)
	rb.set_meta("centro", c)
	rb.set_meta("tampa_local", cap_local)
	rb.add_to_group("partes_soltas")
	return rb
