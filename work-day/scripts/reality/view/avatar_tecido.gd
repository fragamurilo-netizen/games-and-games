extends RefCounted
## Molde das roupas soltas: a casca do corpo (parte "justa" do MakeHuman) subdividida uma vez, com caimento de pano de
## verdade: a camisa desce reta do peito, a manga abre, a calça cai do joelho e o pano franze onde dobra. O que é igual
## para todo mundo fica pronto em warm_up(); build() só muda posições e pode rodar fora da linha principal.
## Cada vértice também sai como partícula para a física na placa de vídeo (avatar_pano.gd).

const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Bn = preload("res://scripts/actors/body/bones.gd")
const Wear = preload("res://scripts/actors/body/wear.gd")
const SECTORS := 32

static var _cage := PackedInt32Array()      # vértice do MakeHuman de cada ponto da gaiola
static var _start := PackedInt32Array()     # mistura fixa da gaiola para a malha lisa
static var _ri := PackedInt32Array()
static var _rw := PackedFloat32Array()
static var _fine := PackedInt32Array()      # ponto liso de cada vértice desenhado (as costuras de UV repetem pontos)
static var _uv := PackedVector2Array()
static var _tri := PackedInt32Array()
static var _bones := PackedInt32Array()
static var _weights := PackedFloat32Array()
static var _limb := PackedByteArray()       # 0 tronco, 1 braço, 2 perna, 3 cabeça, 4 pé


static func warm_up(part: Dictionary, bones: PackedInt32Array, weights: PackedFloat32Array, regions: PackedByteArray) -> void:
	if not _cage.is_empty():
		return
	var v: PackedInt32Array = part["v"]
	var uv: PackedVector2Array = part["uv"]
	var tri: PackedInt32Array = part["tri"]
	var id := {}
	var w := PackedInt32Array()
	for i in v:
		if not id.has(i):
			id[i] = _cage.size()
			_cage.append(i)
		w.append(int(id[i]))
	var nc := _cage.size()
	# arestas da gaiola (soldada) e das costuras
	var opp := {}
	var nb: Array = []
	var bnb: Array = []
	for i in nc:
		nb.append([])
		bnb.append([])
	for t in range(0, tri.size(), 3):
		for k in 3:
			var a := w[tri[t + k]]
			var b := w[tri[t + (k + 1) % 3]]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not opp.has(key):
				opp[key] = []
			(opp[key] as Array).append(w[tri[t + (k + 2) % 3]])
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
	_start.append(0)
	for i in nc:
		var n := (nb[i] as Array).size()
		if (bnb[i] as Array).size() == 2:
			_ri.append_array([i, bnb[i][0], bnb[i][1]])
			_rw.append_array([0.75, 0.125, 0.125])
		elif not (bnb[i] as Array).is_empty() or n < 3:
			_ri.append(i)
			_rw.append(1.0)
		else:
			var be := 3.0 / 16.0 if n == 3 else 3.0 / (8.0 * n)
			_ri.append(i)
			_rw.append(1.0 - be * n)
			for q: int in nb[i]:
				_ri.append(q)
				_rw.append(be)
		_start.append(_ri.size())
	for e: Vector2i in opp:
		var o: Array = opp[e]
		if o.size() == 2:
			_ri.append_array([e.x, e.y, o[0], o[1]])
			_rw.append_array([0.375, 0.375, 0.125, 0.125])
		else:
			_ri.append_array([e.x, e.y])
			_rw.append_array([0.5, 0.5])
		_start.append(_ri.size())
	# vértices desenhados: os da casca e um por aresta de UV
	_fine.append_array(w)
	_uv.append_array(uv)
	var mids := {}
	for t in range(0, tri.size(), 3):
		var m := PackedInt32Array()
		for k in 3:
			var a := tri[t + k]
			var b := tri[t + (k + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not mids.has(key):
				mids[key] = _fine.size()
				_fine.append(int(eid[Vector2i(mini(w[a], w[b]), maxi(w[a], w[b]))]))
				_uv.append((uv[a] + uv[b]) * 0.5)
			m.append(int(mids[key]))
		_tri.append_array([tri[t], m[0], m[2], m[0], tri[t + 1], m[1], m[2], m[1], tri[t + 2], m[0], m[1], m[2]])
	for i in nc:
		_limb.append(regions[_cage[i]])
	for i in ne:
		var acc := {}
		for r in range(_start[i], _start[i + 1]):
			var c := _cage[_ri[r]]
			for k in 4:
				var x := weights[c * 4 + k] * _rw[r]
				if x > 0.0:
					var b := bones[c * 4 + k]
					while b >= Bn.MAIN:
						b = int(Bn.PARENTS[b])
					acc[b] = float(acc.get(b, 0.0)) + x
		var ks := acc.keys()
		ks.sort_custom(func(x: int, y: int) -> bool: return acc[x] > acc[y])
		var tot := 0.0
		for k in mini(4, ks.size()):
			tot += float(acc[ks[k]])
		for k in 4:
			_bones.append(int(ks[k]) if k < ks.size() else 0)
			_weights.append(float(acc[ks[k]]) / tot if k < ks.size() else 0.0)


## Contorno do tronco por ângulo, na altura do peito.
static func _chest(P: PackedVector3Array, crotch: float, torso: float, cz: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(SECTORS)
	for c in _cage.size():
		var p := P[_cage[c]]
		var t := (p.y - crotch) / torso
		if _limb[c] == 0 and t > 0.60 and t < 0.78:
			var k := int(fposmod(atan2(p.z - cz, p.x) / TAU * SECTORS, SECTORS))
			b[k] = maxf(b[k], Vector2(p.x, p.z - cz).length())
	for z in 3:
		var s := b.duplicate()
		for k in SECTORS:
			var side := 0.5 * (b[(k + SECTORS - 1) % SECTORS] + b[(k + 1) % SECTORS])
			s[k] = maxf(b[k], side) * 0.5 + side * 0.5
		b = s
	return b


static func _radius(b: PackedFloat32Array, th: float) -> float:
	var f := fposmod(th / TAU * SECTORS - 0.5, SECTORS)
	var k := int(f)
	return lerpf(b[k % SECTORS], b[(k + 1) % SECTORS], f - k)


## Ponto do eixo do membro mais perto de p e quanto dele já passou (0 raiz, 1 junta do meio, 2 ponta).
static func _axis(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Array:
	var ab := b - a
	var bc := c - b
	var t1 := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var t2 := clampf((p - b).dot(bc) / bc.length_squared(), 0.0, 1.0)
	var on1 := a + ab * t1
	var on2 := b + bc * t2
	return [on1, t1] if p.distance_squared_to(on1) <= p.distance_squared_to(on2) else [on2, 1.0 + t2]


## Uma peça. dist: distância até a borda por vértice do MakeHuman (positiva = coberto).
## s: {cima, solto 0..1, folga m, col, col2, mat, padrao, escala, acab, cinto, cos (altura) ou INF, corte, recorte (Callable),
##     manga m, perna m, dentro, grosso}
static func build(P: PackedVector3Array, N: PackedVector3Array, J: Dictionary, j: Dictionary, dist: PackedFloat32Array, s: Dictionary) -> Dictionary:
	var top: bool = s["cima"]
	var loose := clampf(float(s["solto"]), 0.0, 1.0)
	var H := float(j["H"])
	var u := H / 1.75
	var crotch := float(j["crotch"])
	var torso := float(j["shoulder"]) - crotch
	var waist := float(s.get("cos", INF))
	var tucked := bool(s.get("dentro", false))
	var thick := float(s.get("grosso", 0.0))
	var pinch := float(s.get("aperta", INF))
	var stretch := bool(s.get("colante", false))
	var off := 0.0030 * u + float(s["folga"]) * 0.45 + thick
	var nc := _cage.size()
	var cz := 0.0
	var cn := 0
	for c in nc:
		if _limb[c] == 0:
			cz += P[_cage[c]].z
			cn += 1
	cz /= maxf(cn, 1.0)
	var tube := _chest(P, crotch, torso, cz) if top and loose > 0.0 else PackedFloat32Array()
	var C := PackedVector3Array()
	var D := PackedFloat32Array()
	var F := PackedVector2Array()        # quanto o pano balança, folga até a pele
	C.resize(nc)
	D.resize(nc)
	F.resize(nc)
	for c in nc:
		var i := _cage[c]
		var d := dist[i]
		D[c] = d
		var p := P[i]
		var n := N[i]
		if d < -0.12:
			C[c] = p + n * off
			continue
		var q := p + n * off
		var free := 0.0
		var limb := _limb[c]
		var t := (p.y - crotch) / torso
		var side := "l" if p.x > 0.0 else "r"
		var rim := 1.0 - smoothstep(0.0, 0.028, absf(d - 0.004))       # borda costurada: pano dobrado
		if stretch:
			C[c] = q + n * rim * 0.0008
			continue
		if top and limb == 1:
			var ax := _axis(p, J[side + "-shoulder"], J[side + "-elbow"], J[side + "-hand"])
			var dv := p - (ax[0] as Vector3)
			var rr := dv.length()
			var al: float = float(ax[1])
			var room := smoothstep(0.10, 0.75, al)
			# manga curta abre como um cone; a comprida sobra no antebraço e fecha no punho
			var open := (0.004 + 0.024 * loose) * room
			var wrist := smoothstep(1.55, 1.9, al)
			var want := maxf(rr + open * u, (0.043 + 0.014 * loose + thick) * u * room * smoothstep(0.6, 1.2, al) * (1.0 - 0.75 * wrist))
			if bool(s.get("punho", false)):
				want = lerpf(want, rr + (0.004 + 0.010 * smoothstep(0.02, 0.06, d)) * u, smoothstep(0.10, 0.0, d) * smoothstep(1.2, 1.6, al))
			if rr > 1e-4:
				q += dv / rr * (want - rr)
			# o peso puxa o pano para baixo do braço; em cima ele assenta
			q -= n * maxf(0.0, n.y) * open * 0.55 * u
			var th := atan2(dv.z, dv.y)
			var elbow := exp(-pow((al - 1.0) / 0.22, 2.0))
			var cuff := exp(-pow((al - 1.72) / 0.16, 2.0))
			var fold := sin(al * 34.0 + 1.7 * sin(th + al * 3.0)) * 0.62 + sin(al * 57.0 - 2.0 * th) * 0.38
			q += n * u * fold * (0.0014 + 0.0080 * loose * maxf(elbow, cuff)) * room
			free = room * (0.004 + 0.022 * loose)
			free *= 1.0 - 0.7 * smoothstep(1.5, 1.85, al)
		elif top:
			var dir := Vector2(p.x, p.z - cz)
			var rr := dir.length()
			var th := atan2(dir.y, dir.x)
			if t < 0.70 and rr > 1e-4:
				# do peito para baixo a peça larga vira um tubo; a justa acompanha a cintura
				var drape := rr + (0.004 + 0.016 * loose) * u + thick
				var straight := _radius(tube, th) * lerpf(1.0, 0.97, smoothstep(0.7, 0.2, t)) + 0.004 * u
				var want := lerpf(drape, maxf(straight, drape), clampf(loose * 1.05, 0.0, 0.88))
				if tucked:
					# por dentro da calça: o pano sobra acima do cós e entra
					want = lerpf(rr + 0.004 * u, want + 0.004 * u * sin(th * 13.0) * loose, smoothstep(0.0, 0.10, p.y - waist))
				if not tucked:
					want = maxf(want, rr + (0.004 + 0.010 * minf(1.0, loose * 2.0)) * u * (1.0 - smoothstep(0.22, 0.45, t)))
				var k := smoothstep(0.70, 0.50, t)
				var full := Vector3(dir.x / rr * want, p.y, cz + dir.y / rr * want)
				q = q.lerp(full, k * clampf(loose * 4.0, 0.0, 1.0))
				# pregas: verticais na lateral, em V do peito, e a ruga cruzada da cintura
				var flank := smoothstep(0.03, 0.13, absf(p.x) / u)
				var mid := smoothstep(0.10, 0.34, t) * (1.0 - smoothstep(0.52, 0.72, t))
				var line := th * 19.0 + t * 5.0 * signf(p.x) + 0.9 * sin(t * 15.0 + th * 3.0)
				q += n * u * loose * 0.0085 * mid * flank * (0.62 * sin(line) + 0.38 * sin(line * 1.7 + 1.0))
				q += n * u * loose * 0.0062 * (1.0 - smoothstep(0.10, 0.34, t)) * sin(th * 7.0 + 0.6)
				free = (1.0 - smoothstep(0.35, 0.80, t)) * (0.005 + 0.030 * loose)
			# axila: sobra de pano puxada em direção ao ombro
			var pit := smoothstep(0.10, 0.16, absf(p.x) / u) * smoothstep(0.55, 0.72, t) * (1.0 - smoothstep(0.80, 0.95, t))
			q += n * u * loose * pit * 0.0062 * sin((p.y + absf(p.x) * 0.7) / u * 190.0)
			free += 0.004 * loose * (1.0 - smoothstep(0.80, 0.95, t))
			if tucked:
				free *= smoothstep(0.02, 0.12, p.y - waist)
		else:
			var ax := _axis(p, J[side + "-upper-leg"], J[side + "-knee"], J[side + "-ankle"])
			var on: Vector3 = ax[0]
			var al: float = float(ax[1])
			var dv := p - on
			dv.y = 0.0
			var rr := dv.length()
			var leg := smoothstep(0.03, -0.10, t)
			if rr > 1e-4 and leg > 0.0:
				# a perna cai reta da coxa: quanto mais larga a peça, menos ela volta para o joelho
				var hip := 0.088 * u
				var line := lerpf(hip, 0.060 * u, smoothstep(0.7, 2.0, al)) if loose < 0.8 else hip * 0.98
				var ease := (0.004 + 0.012 * loose) * u + thick
				var want := maxf(rr + ease, lerpf(rr + ease, line + 0.008 * loose * u, smoothstep(0.15, 0.95, al) * loose))
				if bool(s.get("elastico", false)):
					want = lerpf(want, rr + 0.004 * u, smoothstep(0.05, 0.0, d) * smoothstep(1.4, 1.8, al))
				var pq := on + dv / rr * want
				pq.y = p.y
				if signf(pq.x) != signf(p.x) or absf(pq.x) < 0.003:
					pq.x = signf(p.x) * 0.003
				q = q.lerp(pq, leg)
				var th := atan2(dv.z, dv.x * signf(p.x))
				var knee := exp(-pow((al - 1.02) / 0.14, 2.0)) * smoothstep(0.2, -0.7, sin(th))
				var foot := smoothstep(1.62, 1.95, al)
				var rug := sin(al * 46.0 + 2.2 * sin(th)) * 0.6 + sin(al * 71.0 - 1.5 * th) * 0.4
				q += n * u * rug * (0.0024 * loose + 0.0052 * knee + 0.0075 * foot * minf(1.0, loose * 1.6)) * leg
				free = leg * smoothstep(0.1, 1.0, al) * (0.002 + 0.020 * loose)
				# vinco que sai da virilha para o quadril
			var groin := exp(-pow((t + 0.02) / 0.07, 2.0)) * smoothstep(0.0, 0.05, p.z / u)
			q += n * u * 0.0040 * groin * sin((p.y - absf(p.x) * 0.55) / u * 150.0)
			# a frente fecha o vão entre as coxas, como o gancho costurado
			var center := (1.0 - smoothstep(0.0, 0.075, absf(p.x) / u)) * exp(-pow((t + 0.03) / 0.10, 2.0))
			q.y -= center * u * 0.018 * loose
			if is_finite(pinch):
				# cós por baixo da camiseta solta encosta no corpo
				var under := smoothstep(pinch - 0.09, pinch - 0.02, p.y)
				q = q.lerp(p + n * 0.0022, under)
				free *= 1.0 - under
		q += n * rim * (0.0010 + 0.35 * thick) * u
		free *= 1.0 - 0.45 * rim
		var gap := (q - p).dot(n)
		var least := minf(off * 0.8, 0.0022) if is_finite(pinch) and not top else off * 0.8
		if gap < least:
			q += n * (least - gap)
			gap = least
		C[c] = q
		F[c] = Vector2(free * u, maxf(0.0, gap - 0.0028 * u))
	# da gaiola para a malha lisa
	var nf := _start.size() - 1
	var pos := PackedVector3Array()
	var dd := PackedFloat32Array()
	var ff := PackedVector2Array()
	var rest := PackedVector3Array()
	pos.resize(nf)
	dd.resize(nf)
	ff.resize(nf)
	rest.resize(nf)
	var cut: Dictionary = s.get("corte", {})
	var recorte: Callable = s.get("recorte", Callable())
	var along := PackedFloat32Array()
	along.resize(nc)
	for c in nc:
		var p := P[_cage[c]]
		var side := "l" if p.x > 0.0 else "r"
		if _limb[c] == 1:
			along[c] = _axis(p, J[side + "-shoulder"], J[side + "-elbow"], J[side + "-hand"])[1]
		elif not top and (_limb[c] == 2 or _limb[c] == 4):
			along[c] = _axis(p, J[side + "-upper-leg"], J[side + "-knee"], J[side + "-ankle"])[1]
		else:
			along[c] = 0.0 if not top else -0.5
	var molde := PackedVector4Array()
	molde.resize(nf)
	for i in nf:
		var w := 0.0
		var p := Vector3.ZERO
		var b := Vector3.ZERO
		var d := 0.0
		var f := Vector2.ZERO
		var arm := 0.0
		for r in range(_start[i], _start[i + 1]):
			var x := _rw[r]
			var c := _ri[r]
			p += C[c] * x
			b += P[_cage[c]] * x
			d += D[c] * x
			f += F[c] * x
			arm += x if _limb[c] == 1 else 0.0
			w += along[c] * x
		pos[i] = p
		rest[i] = b
		var axis_z := (J["l-shoulder"] as Vector3).z if top and arm > 0.5 else (cz if top else lerpf(cz, (J["l-knee"] as Vector3).z, smoothstep(0.1, 0.9, w)))
		molde[i] = Vector4(b.x / u, b.y / u, (b.z - axis_z) / u, w)
		if recorte.is_valid() and d > -0.09:
			var side_arm := arm > 0.5
			var e: float = recorte.call(b, side_arm)
			d = e if not side_arm or b.y > float(cut["sh_y"]) - 0.045 * H else -0.05
		dd[i] = d
		ff[i] = f
	# só o que aparece
	var map := PackedInt32Array()
	map.resize(_fine.size())
	map.fill(-1)
	var o := MO.new()
	var tris := PackedInt32Array()
	var code := float(512 + int(s.get("padrao", 0)) + (Wear.FINISH if float(s.get("acab", 0.0)) > 0.0 else 0))
	if bool(s.get("cinto", false)):
		code += 8192.0
	var finish := float(s.get("acab", 0.0))
	var col: Color = s["col"]
	var col2: Color = s["col2"]
	var mat := int(s["mat"])
	var first := {}                      # ponto liso -> primeiro vértice desenhado
	var fid := PackedInt32Array()
	var acc := {}
	for t in range(0, _tri.size(), 3):
		if maxf(dd[_fine[_tri[t]]], maxf(dd[_fine[_tri[t + 1]]], dd[_fine[_tri[t + 2]]])) < 0.0:
			continue
		for k: int in [0, 2, 1]:
			var r := _tri[t + k]
			if map[r] < 0:
				var f := _fine[r]
				var bw: Array = []
				for q in 4:
					if _weights[f * 4 + q] > 0.0:
						bw.append([_bones[f * 4 + q], _weights[f * 4 + q]])
				map[r] = o.add(pos[f], Vector3.UP, col, mat, _uv[r] * 1.9, bw)
				o.uvs[map[r]] = Vector2(mat, code)
				fid.append(f)
				if not first.has(f):
					first[f] = map[r]
			tris.append(map[r])
	for t in range(0, tris.size(), 3):
		var a := tris[t]
		var b := tris[t + 1]
		var c := tris[t + 2]
		var fn := (o.verts[c] - o.verts[a]).cross(o.verts[b] - o.verts[a])
		for x: int in [fid[a], fid[b], fid[c]]:
			acc[x] = (acc.get(x, Vector3.ZERO) as Vector3) + fn
	for r in o.verts.size():
		var f := fid[r]
		var n := (acc[f] as Vector3).normalized()
		o.norms[r] = n
		var p := o.verts[r]
		var crease := p.x
		var front := n.z
		if finish == 1.0:
			crease -= signf(p.x) * float(j["hip_x"])
			front *= 1.0 - smoothstep(0.42, 0.51, p.y / H)
		o.set_custom(r, Color(col2.r, col2.g, col2.b, dd[f]), Color(float(s.get("escala", 1.0)), finish, crease, front))
	o.add_tris(tris, tris, tris)
	return {"o": o, "fid": fid, "first": first, "free": ff, "n": o.verts.size(), "molde": molde,
		"medida": Vector4(waist / u if is_finite(waist) else 0.0, crotch / u, float(s.get("barra", crotch)) / u, float(j["shoulder"]) / u), "eixo": float(j["hip_x"]) / u}


## CUSTOM2 da superfície: o ponto do molde de cada vértice. Gola e botão ficam fora do desenho (y muito alto).
static func pattern_points(g: Dictionary) -> PackedFloat32Array:
	var fid: PackedInt32Array = g["fid"]
	var molde: PackedVector4Array = g["molde"]
	var out := PackedVector4Array()
	out.resize((g["o"] as MO).verts.size())
	out.fill(Vector4(9.0, 9.0, -9.0, 0.0))
	for r in fid.size():
		out[r] = molde[fid[r]]
	return out.to_byte_array().to_float32_array()


## Blusa por fora da calça ou da saia: onde as duas se encontram, a de cima passa por cima com uma folga pequena, e a
## física não a deixa entrar na de baixo. `cz` é a fundura do eixo do tronco.
static func over(top: Dictionary, bottom: Dictionary, crotch: float, cz: float, u: float) -> void:
	const A := 40
	var step := 0.014 * u
	var b: MO = bottom["o"]
	var hi := -INF
	for i in int(bottom["n"]):
		hi = maxf(hi, b.verts[i].y)
	var rows := maxi(2, int(ceil((hi - crotch) / step)) + 1)
	var wide := PackedFloat32Array()
	wide.resize(A * rows)
	var cells: Array = []                    # pontos da peça de baixo em cada casa: a blusa segue os ossos do mais perto
	cells.resize(A * rows)
	for i in int(bottom["n"]):
		var p := b.verts[i]
		if p.y < crotch - step:
			continue
		var c := posmod(int(floor(atan2(p.x, p.z - cz) / TAU * A)), A) + A * clampi(int((p.y - crotch) / step), 0, rows - 1)
		wide[c] = maxf(wide[c], Vector2(p.x, p.z - cz).length())
		if cells[c] == null:
			cells[c] = PackedInt32Array()
		(cells[c] as PackedInt32Array).append(i)
	var o: MO = top["o"]
	var fid: PackedInt32Array = top["fid"]
	var free: PackedVector2Array = top["free"]
	for i in o.verts.size():
		var p := o.verts[i]
		if p.y > hi + 0.05 * u or p.y < crotch - 0.06 * u:
			continue
		var d := Vector2(p.x, p.z - cz)
		var r := d.length()
		var a := int(floor(atan2(p.x, p.z - cz) / TAU * A))
		var y := int((p.y - crotch) / step)
		var need := 0.0
		for q in range(-1, 2):
			for k in range(-1, 2):
				need = maxf(need, wide[posmod(a + q, A) + A * clampi(y + k, 0, rows - 1)])
		if need <= 0.0 or r < 0.01 or r > need * 1.35:
			continue                             # manga ou mão ao lado do quadril: não é com ela
		var near := -1
		var best := INF
		for q in range(-1, 2):
			for k in range(-1, 2):
				var list: Variant = cells[posmod(a + q, A) + A * clampi(y + k, 0, rows - 1)]
				if list != null:
					for x: int in list:
						var dq := b.verts[x].distance_squared_to(p)
						if dq < best:
							best = dq
							near = x
		if near >= 0:
			_follow(o, i, b, near, 1.0 - smoothstep(hi, hi + 0.05 * u, p.y))
		if p.y > hi + step:
			continue
		need += 0.0065 * u
		if r < need:
			d *= need / r
			o.verts[i] = Vector3(d.x, p.y, d.y + cz)
			r = need
		if i < fid.size():
			free[fid[i]].y = minf(free[fid[i]].y, maxf(0.0, r - need + 0.0015 * u))
	top["free"] = free


## Aproxima os ossos do ponto i de `o` dos ossos do ponto k de `b`. w = 1 copia: as duas peças mexem juntas no quadril.
static func _follow(o: MO, i: int, b: MO, k: int, w: float) -> void:
	if w <= 0.0:
		return
	var sum := {}
	for q in 4:
		var x := int(o.bones[i * 4 + q])
		sum[x] = float(sum.get(x, 0.0)) + o.weights[i * 4 + q] * (1.0 - w)
		x = int(b.bones[k * 4 + q])
		sum[x] = float(sum.get(x, 0.0)) + b.weights[k * 4 + q] * w
	var ids := sum.keys()
	ids.sort_custom(func(m: int, n: int) -> bool: return sum[m] > sum[n])
	var tot := 0.0
	for q in mini(4, ids.size()):
		tot += sum[ids[q]]
	for q in 4:
		o.bones[i * 4 + q] = ids[q] if q < ids.size() else 0
		o.weights[i * 4 + q] = float(sum[ids[q]]) / maxf(tot, 1e-6) if q < ids.size() else 0.0


## Fecha a peça depois que gola e botões entraram na malha: vizinhos, ossos e folgas de cada partícula.
static func particles(g: Dictionary, top: bool, J: Dictionary, j: Dictionary) -> Dictionary:
	var o: MO = g["o"]
	var n := o.verts.size()
	var base := int(g["n"])
	var fid: PackedInt32Array = g["fid"]
	var first: Dictionary = g["first"]
	var ff: PackedVector2Array = g["free"]
	var crotch := float(j["crotch"])
	var u := float(j["H"]) / 1.75
	var adj := PackedInt32Array()
	adj.resize(n * 16)
	adj.fill(-1)
	var cnt := PackedByteArray()
	cnt.resize(n)
	var near := {}                       # ponto liso -> triângulos, para as costuras verem os dois lados
	for t in range(0, o.idx.size(), 3):
		if o.idx[t] >= base:
			continue
		var tri := [first[fid[o.idx[t]]], first[fid[o.idx[t + 1]]], first[fid[o.idx[t + 2]]]]
		for k in 3:
			var a: int = tri[k]
			if cnt[a] < 8:
				adj[a * 16 + cnt[a] * 2] = tri[(k + 1) % 3]
				adj[a * 16 + cnt[a] * 2 + 1] = tri[(k + 2) % 3]
				cnt[a] += 1
	var sim := PackedVector4Array()
	sim.resize(n * 2)
	var skin := PackedByteArray()
	skin.resize(n * 8)
	for r in n:
		var free := 0.0
		var tail := 0.5
		if r < base:
			var a: int = first[fid[r]]
			if a != r:
				for k in 16:
					adj[r * 16 + k] = adj[a * 16 + k]
			var f := ff[fid[r]]
			free = f.x if f.x > 0.0006 else 0.0
			var push := 0.0
			if top:
				push = 0.92 * smoothstep(0.16, 0.02, (o.verts[r].y - crotch) / u)       # a barriga da camisa sobe com a coxa
			tail = floorf(push * 64.0) + minf(f.y * 4.0, 0.98)
		else:
			# gola, botão e punho vão com o ponto do pano mais perto
			var best := INF
			var at := -1
			for i in range(0, base, 3):
				var d := o.verts[i].distance_squared_to(o.verts[r])
				if d < best:
					best = d
					at = i
			free = -float(at + 1)
		var p := o.verts[r]
		var m := o.norms[r]
		sim[r * 2] = Vector4(p.x, p.y, p.z, free)
		sim[r * 2 + 1] = Vector4(m.x, m.y, m.z, tail)
		for k in 4:
			skin[r * 8 + k] = o.bones[r * 4 + k]
			skin[r * 8 + 4 + k] = int(round(o.weights[r * 4 + k] * 255.0))
	# raio das coxas com a calça, para a camisa passar por cima delas
	var hip: Vector3 = J["l-upper-leg"]
	var knee: Vector3 = J["l-knee"]
	return {"n": n, "sim": sim.to_byte_array(), "skin": skin, "adj": adj.to_byte_array(), "cima": top,
		"crotch": crotch, "torso": float(j["shoulder"]) - crotch, "u": u, "coxa": clampf(0.080 * hip.distance_to(knee) / 0.42, 0.06, 0.11)}
