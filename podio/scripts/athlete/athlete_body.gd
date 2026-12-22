class_name AthleteBody
extends RefCounted
## Monta o corpo de um atleta: malha MakeHuman com a forma da pessoa (altura, músculo, gordura,
## etnia, rosto), a casca do uniforme (justa ou solta), cabelo e tênis. O desenho do uniforme é
## feito no shader pela posição de repouso, então a troca de país é só cor.
## Pés em y = 0, frente em +Z, esquerda da pessoa em +X.
##
## `spec`: {sexo, idade, altura, musculo, gordura, etnia, genes, pele, cabelo, cabelo_cor, barba,
##          olhos, folga_cima, folga_baixo, tenis}

const Bn = preload("res://scripts/athlete/bones.gd")
const FMT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
const HAIRS := {
	"curto1": "short01", "curto2": "short02", "curto3": "short03", "curto4": "short04", "baguncado": "curto_baguncado",
	"rabo": "ponytail01", "tranca": "tranca_francesa", "coque": "coque_solto", "afro": "afro01", "chanel": "blunt_bob",
	"chanel2": "bob_curvo", "ondulado": "bob01", "topete": "hair_05",
}

static var _topo: Dictionary = {}
static var _lods: Dictionary = {}
static var _tex: Dictionary = {}
static var _skin_arr: Texture2DArray
static var _glyphs: Texture2D
static var _mutex := Mutex.new()


## Prepara o que é igual para todos (chamar na thread principal).
static func warm_up() -> void:
	if not _topo.is_empty():
		return
	MhBase.available()
	var n := MhBase._base.size()
	var arm := PackedFloat32Array()
	var head := PackedFloat32Array()
	var foot := PackedFloat32Array()
	var hand := PackedFloat32Array()
	for a: PackedFloat32Array in [arm, head, foot, hand]:
		a.resize(n)
	arm.resize(n); head.resize(n); foot.resize(n); hand.resize(n)
	for i in n:
		for k in 4:
			var b := MhBase._bones[i * 4 + k]
			var w := MhBase._weights[i * 4 + k]
			if w <= 0.0:
				continue
			if b in [Bn.BRACO_E, Bn.BRACO_D, Bn.ANTEBRACO_E, Bn.ANTEBRACO_D, Bn.MAO_E, Bn.MAO_D] or b >= Bn.DEDOS_E:
				arm[i] += w
			if b == Bn.MAO_E or b == Bn.MAO_D or b >= Bn.DEDOS_E:
				hand[i] += w
			elif b in [Bn.PE_E, Bn.PE_D, Bn.DEDOS_PE_E, Bn.DEDOS_PE_D]:
				foot[i] += w
			elif b == Bn.CABECA or (b >= Bn.MANDIBULA and b <= Bn.BOCA_D):
				head[i] += w
	_topo = {"arm": arm, "head": head, "foot": foot, "hand": hand}
	for part: String in ["pele", "justa"]:
		var pd: Dictionary = MhBase._parts[part]
		var tri: PackedInt32Array = pd["tri"]
		var ft := PackedInt32Array()
		ft.resize(tri.size())
		for t in range(0, tri.size(), 3):
			ft[t] = tri[t]
			ft[t + 1] = tri[t + 2]
			ft[t + 2] = tri[t + 1]
		pd["idx"] = ft
		var v: PackedInt32Array = pd["v"]
		var bo := PackedInt32Array()
		var we := PackedFloat32Array()
		bo.resize(v.size() * 4)
		we.resize(v.size() * 4)
		for r in v.size():
			for k in 4:
				bo[r * 4 + k] = MhBase._bones[v[r] * 4 + k]
				we[r * 4 + k] = MhBase._weights[v[r] * 4 + k]
		pd["bones"] = bo
		pd["weights"] = we
	# arestas da pele, para medir sulcos e volumes
	var seen := {}
	var ea := PackedInt32Array()
	var eb := PackedInt32Array()
	var cnt := PackedInt32Array()
	cnt.resize(n)
	var sp: Dictionary = MhBase._parts["pele"]
	var sv: PackedInt32Array = sp["v"]
	var st: PackedInt32Array = sp["tri"]
	for t in range(0, st.size(), 3):
		for k in 3:
			var a := sv[st[t + k]]
			var b := sv[st[t + (k + 1) % 3]]
			var key := mini(a, b) * n + maxi(a, b)
			if not seen.has(key):
				seen[key] = true
				ea.append(a)
				eb.append(b)
				cnt[a] += 1
				cnt[b] += 1
	_topo["ea"] = ea
	_topo["eb"] = eb
	_topo["cnt"] = cnt
	skin_detail()
	glyphs()


## Curvatura por vértice, suavizada: + sulco, - saliência.
static func _cavity(P: PackedVector3Array, N: PackedVector3Array) -> PackedFloat32Array:
	var ea: PackedInt32Array = _topo["ea"]
	var eb: PackedInt32Array = _topo["eb"]
	var cnt: PackedInt32Array = _topo["cnt"]
	var c := PackedFloat32Array()
	c.resize(P.size())
	for e in ea.size():
		var a := ea[e]
		var b := eb[e]
		var d := P[b] - P[a]
		var l := maxf(d.length(), 1e-5)
		c[a] += d.dot(N[a]) / l
		c[b] -= d.dot(N[b]) / l
	for i in c.size():
		c[i] /= maxf(cnt[i], 1.0)
	for pass_ in 2:
		var s := c.duplicate()
		for e in ea.size():
			s[ea[e]] += c[eb[e]]
			s[eb[e]] += c[ea[e]]
		for i in c.size():
			c[i] = s[i] / (cnt[i] + 1.0)
	return c


static func skin_detail() -> Texture2DArray:
	if _skin_arr == null:
		var imgs: Array[Image] = []
		for nm: String in ["jovem_f", "jovem_m", "meia_f", "meia_m"]:
			imgs.append(MhBase._image(MhBase.DIR + "pele_%s.png" % nm))
		_skin_arr = Texture2DArray.new()
		_skin_arr.create_from_images(imgs)
	return _skin_arr


static func texture(n: String) -> Texture2D:
	if not _tex.has(n):
		var img := MhBase._image(MhBase.DIR + n + ".png")
		_tex[n] = ImageTexture.create_from_image(img) if img != null else null
	return _tex[n]


## Atlas de letras do uniforme (A-Z e 0-9, 8 colunas por 5 linhas).
static func glyphs() -> Texture2D:
	if _glyphs == null:
		var img: Image = (load("res://assets/ui/letras.png") as Texture2D).get_image() if ResourceLoader.exists("res://assets/ui/letras.png") else null
		if img == null:
			img = Image.create(8, 5, false, Image.FORMAT_R8)
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_R8)
		img.generate_mipmaps()
		_glyphs = ImageTexture.create_from_image(img)
	return _glyphs


static func _normals(P: PackedVector3Array, part: String) -> PackedVector3Array:
	var N := PackedVector3Array()
	N.resize(P.size())
	var pd: Dictionary = MhBase._parts[part]
	var v: PackedInt32Array = pd["v"]
	var tri: PackedInt32Array = pd["tri"]
	for t in range(0, tri.size(), 3):
		var a := v[tri[t]]
		var b := v[tri[t + 1]]
		var c := v[tri[t + 2]]
		var f := (P[b] - P[a]).cross(P[c] - P[a])
		N[a] += f
		N[b] += f
		N[c] += f
	for i in v:
		N[i] = N[i].normalized()
	return N


## Vetores da malha (pode rodar fora da thread principal, depois de warm_up).
static func build(spec: Dictionary) -> Dictionary:
	var fem := 1.0 if str(spec.get("sexo", "m")) == "f" else 0.0
	var H := float(spec.get("altura", 1.75))
	var q := {"fem": fem, "idade": float(spec.get("idade", 25)), "altura": H, "musculo": float(spec.get("musculo", 0.7)),
		"gordura": float(spec.get("gordura", 0.35)), "etnia": spec.get("etnia", {"caucasian": 1.0}), "genes": spec.get("genes", {}),
		"busto": spec.get("busto", -0.35)}
	var P := MhBase.morph(MhBase.target_weights(q))
	var skin: Dictionary = MhBase._parts["pele"]
	var sv: PackedInt32Array = skin["v"]
	var lo := INF
	var hi := -INF
	for i in sv:
		lo = minf(lo, P[i].y)
		hi = maxf(hi, P[i].y)
	var k := H / maxf(hi - lo, 0.1)
	var pelvis := MhBase._joint(P, "pelvis")
	var shift := Vector3(-pelvis.x, -lo, -pelvis.z)
	for i in P.size():
		P[i] = (P[i] + shift) * k
	var J := {}
	for nm: String in MhBase._joints:
		J[nm] = MhBase._joint(P, nm)
	MhBase._repose(P, J)
	var g := MhBase._skeleton(J, P)
	var L := _landmarks(P, J, H)
	var N := _normals(P, "pele")
	var out := {"bones": g, "L": L, "surfaces": []}
	var surf: Array = out["surfaces"]
	surf.append(_skin_surface(P, N, J, L, spec))
	var fc := float(spec.get("folga_cima", 0.0))
	var fb := float(spec.get("folga_baixo", 0.0))
	surf.append(_kit_surface(P, J, L, 0, fc))
	surf.append(_kit_surface(P, J, L, 1, fb))
	surf.append(_eyes(P, J))
	var hair := str(spec.get("cabelo", "curto2"))
	var hc: Color = _c(spec.get("cabelo_cor", "#1a120d"))
	if HAIRS.has(hair) and MhBase._cards.has(HAIRS[hair]):
		surf.append(_proxy(P, J, MhBase._cards[HAIRS[hair]], hc, [], true, "cartao_" + str(HAIRS[hair])))
	var bc := hc.darkened(0.15).lerp(_c(spec.get("pele", "#c98")), 0.12)
	var brow := "sobrancelha_fina" if fem > 0.5 else "sobrancelha"
	surf.append(_proxy(P, J, MhBase._cards[brow], bc, [], true, "cartao_" + brow))
	surf.append(_proxy(P, J, MhBase._cards["cilios"], Color(0.05, 0.04, 0.035), [], true, "cartao_cilios"))
	if bool(spec.get("tenis", true)):
		surf.append(_proxy(P, J, MhBase._clothes["shoes05"], Color.WHITE, [2, 3], false, "tenis"))
	return out


static func _c(v: Variant) -> Color:
	return v if v is Color else Color.html(str(v))


static func _landmarks(P: PackedVector3Array, J: Dictionary, H: float) -> Dictionary:
	var L := {"H": H}
	for s: String in ["l", "r"]:
		L["sh_" + s] = J[s + "-shoulder"]
		L["el_" + s] = J[s + "-elbow"]
		L["wr_" + s] = J[s + "-hand"]
		L["hp_" + s] = J[s + "-upper-leg"]
		L["kn_" + s] = J[s + "-knee"]
		L["an_" + s] = J[s + "-ankle"]
	L["hip"] = (J["l-upper-leg"] as Vector3).y
	L["crotch"] = float(L["hip"]) - 0.045 * H
	L["neck"] = (J["neck"] as Vector3).y
	L["neck_z"] = (J["neck"] as Vector3).z
	L["sh_x"] = absf((J["l-shoulder"] as Vector3).x)
	L["torso"] = float(L["neck"]) - float(L["crotch"])
	L["arm"] = ((J["l-elbow"] as Vector3) - (J["l-shoulder"] as Vector3)).length() + ((J["l-hand"] as Vector3) - (J["l-elbow"] as Vector3)).length()
	L["leg"] = ((J["l-knee"] as Vector3) - (J["l-upper-leg"] as Vector3)).length() + ((J["l-ankle"] as Vector3) - (J["l-knee"] as Vector3)).length()
	L["eye_y"] = (J["l-eye"] as Vector3).y
	L["head"] = J["head"]
	var cl: int = MhBase._vref.get("risorius03.L.tail", -1)
	var cr: int = MhBase._vref.get("risorius03.R.tail", -1)
	L["mouth"] = (P[cl] + P[cr]) * 0.5
	L["ankle"] = (J["l-ankle"] as Vector3).y
	return L


static func _along(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab := b - a
	var bc := c - b
	var t1 := (p - a).dot(ab) / ab.length_squared()
	var t2 := (p - b).dot(bc) / bc.length_squared()
	var l1 := ab.length()
	var l2 := bc.length()
	var d := t1 * l1 if t1 < 1.0 or t2 < 0.0 else l1 + t2 * l2
	return d / (l1 + l2)


## CUSTOM0/1 de um vértice (ver athlete.gdshaderinc).
static func _customs(i: int, p: Vector3, L: Dictionary, c0: PackedFloat32Array, c1: PackedFloat32Array, r: int) -> void:
	var s := "l" if p.x > 0.0 else "r"
	c0[r * 4] = p.x / float(L["sh_x"])
	c0[r * 4 + 1] = p.z - float(L["neck_z"])
	c0[r * 4 + 2] = (_topo["arm"] as PackedFloat32Array)[i]
	c0[r * 4 + 3] = (_topo["head"] as PackedFloat32Array)[i]
	c1[r * 4] = _along(p, L["sh_" + s], L["el_" + s], L["wr_" + s])
	c1[r * 4 + 1] = _along(p, L["hp_" + s], L["kn_" + s], L["an_" + s])
	c1[r * 4 + 2] = (p.y - float(L["crotch"])) / float(L["torso"])
	c1[r * 4 + 3] = (_topo["hand"] as PackedFloat32Array)[i] - (_topo["foot"] as PackedFloat32Array)[i]


static func _arrays(pos: PackedVector3Array, nrm: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, bo: PackedInt32Array, we: PackedFloat32Array) -> Array:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	a[Mesh.ARRAY_BONES] = bo
	a[Mesh.ARRAY_WEIGHTS] = we
	return a


static func _lod(key: String, a: Array) -> Dictionary:
	_mutex.lock()
	var got: Variant = _lods.get(key)
	_mutex.unlock()
	if got != null:
		return got
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", FMT if a[Mesh.ARRAY_CUSTOM0] != null else 0)
	im.generate_lods(60.0, 25.0, [])
	var out := {}
	for l in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, l)
		if idx.size() >= 3 and idx.size() < (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size():
			out[im.get_surface_lod_size(0, l)] = idx
	_mutex.lock()
	_lods[key] = out
	_mutex.unlock()
	return out


static func _skin_surface(P: PackedVector3Array, N: PackedVector3Array, J: Dictionary, L: Dictionary, spec: Dictionary) -> Dictionary:
	var pd: Dictionary = MhBase._parts["pele"]
	var v: PackedInt32Array = pd["v"]
	var n := v.size()
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	pos.resize(n)
	nrm.resize(n)
	col.resize(n)
	c0.resize(n * 4)
	c1.resize(n * 4)
	var mlip: PackedFloat32Array = MhBase._masks["labios"]
	var mnail: PackedFloat32Array = MhBase._masks["unhas"]
	var mear: PackedFloat32Array = MhBase._masks["orelhas"]
	var head: PackedFloat32Array = _topo["head"]
	var eye_y := float(L["eye_y"])
	var hc: Vector3 = L["head"]
	var mo: Vector3 = L["mouth"]
	var u := float(L["H"]) / 1.75
	var cav := _cavity(P, N)
	var u2 := PackedVector2Array()
	u2.resize(n)
	for r in n:
		var i := v[r]
		var p := P[i]
		pos[r] = p
		u2[r] = Vector2(clampf((cav[i] + 0.035) * 9.0, -1.0, 1.0), 0)
		nrm[r] = N[i]
		_customs(i, p, L, c0, c1, r)
		var sc := 0.0
		var be := 0.0
		if head[i] > 0.3:
			# linha do cabelo: testa, têmpora, por cima da orelha e nuca
			var th := atan2(absf(p.x), p.z - hc.z - 0.01)
			var line := eye_y + 0.066 * u
			line = lerpf(line, eye_y + 0.045 * u, smoothstep(0.5, 0.95, th))
			line = lerpf(line, eye_y - 0.005 * u, smoothstep(1.05, 1.35, th))
			line = lerpf(line, mo.y - 0.005 * u, smoothstep(1.75, 2.3, th))
			sc = smoothstep(line - 0.004 * u, line + 0.010 * u, p.y) * (1.0 - smoothstep(0.1, 0.5, mear[r]))
			# barba: costeleta, bochecha baixa, bigode e queixo
			if th < 1.65:
				var hi := lerpf(mo.y + 0.018 * u, eye_y - 0.02 * u, smoothstep(0.75, 1.35, th))
				var lo_y := lerpf(mo.y - 0.075 * u, mo.y - 0.03 * u, smoothstep(0.6, 1.4, th))
				be = (1.0 - smoothstep(hi - 0.012 * u, hi + 0.004 * u, p.y)) * smoothstep(lo_y - 0.012 * u, lo_y + 0.005 * u, p.y)
				be *= (1.0 - smoothstep(1.35, 1.6, th)) * (1.0 - smoothstep(0.05, 0.35, mlip[r])) * (1.0 - smoothstep(0.1, 0.4, mear[r]))
		col[r] = Color(smoothstep(0.15, 0.7, mlip[r]), smoothstep(0.2, 0.7, mnail[r]), sc, be)
	var a := _arrays(pos, nrm, pd["uv"], pd["idx"], pd["bones"], pd["weights"])
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	return {"arrays": a, "lods": _lod("pele", a), "mat": "skin", "fmt": FMT}


## Casca do uniforme sobre a malha justa. part 0 = cima, 1 = baixo. slack 0 = colado; 1 = solto.
static func _kit_surface(P: PackedVector3Array, J: Dictionary, L: Dictionary, part: int, slack: float) -> Dictionary:
	var pd: Dictionary = MhBase._parts["justa"]
	var v: PackedInt32Array = pd["v"]
	var n := v.size()
	var N := _normals(P, "justa")
	var arm: PackedFloat32Array = _topo["arm"]
	var torso := float(L["torso"])
	var crotch := float(L["crotch"])
	var u := float(L["H"]) / 1.75
	var Q := {}
	# perfil do peito por ângulo: a camisa solta cai reta dali
	var bins := PackedFloat32Array()
	bins.resize(24)
	var ref := 0.68 if part == 0 else 0.02
	var cz := 0.0
	var cn := 0
	for i in v:
		if arm[i] < 0.3 and absf((P[i].y - crotch) / torso - ref) < 0.08:
			cz += P[i].z
			cn += 1
	cz /= maxf(cn, 1.0)
	if slack > 0.0 and part == 0:
		for i in v:
			var t := (P[i].y - crotch) / torso
			if arm[i] < 0.3 and absf(t - ref) < 0.09:
				var d := Vector2(P[i].x, P[i].z - cz)
				var b := int(fposmod(atan2(d.y, d.x) / TAU * 24.0, 24.0))
				bins[b] = maxf(bins[b], d.length())
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	pos.resize(n)
	nrm.resize(n)
	uv2.resize(n)
	c0.resize(n * 4)
	c1.resize(n * 4)
	var base_off := (0.0016 if part == 1 else 0.0022) * u
	for r in n:
		var i := v[r]
		var p := P[i]
		_customs(i, p, L, c0, c1, r)
		var o := p + N[i] * (base_off + slack * 0.007 * u)
		if slack > 0.0:
			var s := "l" if p.x > 0.0 else "r"
			var t := c1[r * 4 + 2]
			if arm[i] > 0.5:
				if part == 0:
					var al := c1[r * 4]
					var on := _axis_point(p, L["sh_" + s], L["el_" + s], L["wr_" + s])
					var dv := p - on
					var rr := dv.length()
					var want := lerpf(0.058, 0.066, smoothstep(0.05, 0.35, al)) * u * (0.75 + 0.35 * slack) * (1.0 - 0.18 * smoothstep(0.5, 1.0, al))
					if rr > 1e-4 and rr < want:
						o = on + dv / rr * lerpf(rr + 0.004, want, smoothstep(0.02, 0.2, al))
			elif part == 0:
				if t < ref and bins.size() > 0:
					var d := Vector2(p.x, p.z - cz)
					var f := fposmod(atan2(d.y, d.x) / TAU * 24.0 - 0.5, 24.0)
					var b0 := int(f)
					var rb := lerpf(bins[b0], bins[(b0 + 1) % 24], f - b0)
					var rr2 := d.length()
					var want2 := rb * lerpf(1.0, 0.97, smoothstep(ref, 0.2, t)) + 0.008 * u * slack
					if rr2 > 1e-4 and rr2 < want2:
						var d2 := d / rr2 * lerpf(rr2, want2, smoothstep(ref, ref - 0.18, t) * clampf(slack, 0.0, 1.0) * 0.8)
						o = Vector3(d2.x, p.y, cz + d2.y) + N[i] * 0.006 * u
			if part == 1 and arm[i] < 0.5:
				var al2 := c1[r * 4 + 1]
				if t < 0.06:
					var on2 := _axis_point(p, L["hp_" + s], L["kn_" + s], L["an_" + s])
					var dv2 := p - on2
					dv2.y = 0.0
					var rr3 := dv2.length()
					var want3 := lerpf(0.105, 0.098, smoothstep(0.1, 0.4, al2)) * u * (0.85 + 0.2 * slack)
					if al2 > 0.45:
						want3 = lerpf(want3, 0.082 * u * (0.8 + 0.3 * slack), smoothstep(0.45, 0.95, al2))
					if rr3 > 1e-4 and rr3 < want3:
						var pq := on2 + dv2 / rr3 * lerpf(rr3 + 0.004, want3, smoothstep(0.0, 0.2, al2))
						pq.y = p.y
						# por dentro as duas pernas do calção não se atravessam
						if signf(pq.x) != signf(p.x) or absf(pq.x) < 0.004:
							pq.x = signf(p.x) * 0.004
						o = pq
		Q[i] = o
		pos[r] = o
		uv2[r] = Vector2(part, clampf(slack, 0.0, 1.0))
	# normais da casca
	var P2 := P.duplicate()
	for i: int in Q:
		P2[i] = Q[i]
	var N2 := _normals(P2, "justa")
	for r in n:
		nrm[r] = N2[v[r]]
	var a := _arrays(pos, nrm, pd["uv"], pd["idx"], pd["bones"], pd["weights"])
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	return {"arrays": a, "lods": _lod("justa", a), "mat": "kit", "fmt": FMT}


static func _axis_point(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var bc := c - b
	var t1 := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var t2 := clampf((p - b).dot(bc) / bc.length_squared(), 0.0, 1.0)
	return a + ab * t1 if t2 <= 0.0 else b + bc * t2


static func _eyes(P: PackedVector3Array, _J: Dictionary) -> Dictionary:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	for part: String in ["olho_e", "olho_d", "dentes", "lingua"]:
		var pd: Dictionary = MhBase._parts[part]
		var v: PackedInt32Array = pd["v"]
		var tri: PackedInt32Array = pd["tri"]
		var c := MhBase._centroid(P, v)
		var base := pos.size()
		var eye := part.begins_with("olho")
		for r in v.size():
			var d := P[v[r]] - c
			pos.append(P[v[r]])
			nrm.append(d.normalized())
			uv.append(Vector2.ZERO)
			if eye:
				uv2.append(Vector2(d.x, d.y) * (0.5 / 0.0061) if d.z > 0.0 else Vector2(3, 3))
				bo.append_array([Bn.OLHO_E if part == "olho_e" else Bn.OLHO_D, 0, 0, 0])
				we.append_array([1.0, 0.0, 0.0, 0.0])
			else:
				uv2.append(Vector2(10, 0))
				for k in 4:
					bo.append(MhBase._bones[v[r] * 4 + k])
					we.append(MhBase._weights[v[r] * 4 + k])
			col.append(Color(0.85, 0.83, 0.78) if part == "dentes" else Color(0.5, 0.2, 0.2))
		for t in range(0, tri.size(), 3):
			idx.append_array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])
	var a := _arrays(pos, nrm, uv, idx, bo, we)
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = col
	return {"arrays": a, "lods": {}, "mat": "eye", "fmt": 0}


## Peça presa à malha (cabelo, sobrancelha, tênis), no formato .mhclo.
static func _proxy(P: PackedVector3Array, J: Dictionary, cd: Dictionary, color: Color, parts: Array, round_n: bool, mat: String) -> Dictionary:
	var pk := _packed(cd)
	var refs_i: PackedInt32Array = pk["ri"]
	var refs_w: PackedFloat32Array = pk["rw"]
	var sc: Dictionary = cd["escala"]
	var s := Vector3.ONE
	for ax in 3:
		var nm: String = ["x", "y", "z"][ax]
		if sc.has(nm):
			var e: Array = sc[nm]
			s[ax] = absf((P[int(e[0])] - P[int(e[1])])[ax]) / maxf(float(e[2]), 1e-5)
	var nv := refs_i.size() / 3
	var vp := PackedVector3Array()
	vp.resize(nv)
	for i in nv:
		vp[i] = P[refs_i[i * 3]] * refs_w[i * 6] + P[refs_i[i * 3 + 1]] * refs_w[i * 6 + 1] + P[refs_i[i * 3 + 2]] * refs_w[i * 6 + 2] \
			+ Vector3(refs_w[i * 6 + 3], refs_w[i * 6 + 4], refs_w[i * 6 + 5]) * s
	var pv: PackedInt32Array = pk["pv"]
	var tri: PackedInt32Array = pk["tri"]
	var part_of: PackedInt32Array = pk["parte"]
	var center: Vector3 = (J["head"] as Vector3) + Vector3(0, 0.03, 0)
	var n := pv.size()
	var nrm := PackedVector3Array()
	nrm.resize(n)
	var acc := PackedVector3Array()
	acc.resize(nv)
	for t in range(0, tri.size(), 3):
		var a0 := pv[tri[t]]
		var b0 := pv[tri[t + 1]]
		var c0 := pv[tri[t + 2]]
		var f := (vp[b0] - vp[a0]).cross(vp[c0] - vp[a0])
		if round_n:
			var mid := (vp[a0] + vp[b0] + vp[c0]) / 3.0 - center
			if f.dot(mid) < 0.0:
				f = -f
		acc[a0] += f
		acc[b0] += f
		acc[c0] += f
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var cu := PackedFloat32Array()
	pos.resize(n)
	col.resize(n)
	col.fill(color)
	cu.resize(n * 4)
	for r in n:
		var p := vp[pv[r]]
		pos[r] = p
		var nn := acc[pv[r]].normalized()
		if round_n:
			nn = (nn + (p - center).normalized() * 1.5).normalized()
		nrm[r] = nn
		cu[r * 4] = p.y
	var idx := PackedInt32Array()
	for t in range(0, tri.size(), 3):
		if not parts.is_empty() and not part_of[pv[tri[t]]] in parts:
			continue
		idx.append_array([tri[t], tri[t + 2], tri[t + 1]])
	var a := _arrays(pos, nrm, pk["uv"], idx, pk["bones"], pk["weights"])
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_CUSTOM0] = cu
	return {"arrays": a, "lods": _lod(mat, a), "mat": mat, "fmt": Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT}


static func _packed(cd: Dictionary) -> Dictionary:
	_mutex.lock()
	if not cd.has("_pk"):
		var refs: Array = cd["refs"]
		var nv := refs.size() / 9
		var ri := PackedInt32Array()
		var rw := PackedFloat32Array()
		var vb := PackedInt32Array()
		var vw := PackedFloat32Array()
		for i in nv:
			for c in 3:
				ri.append(int(refs[i * 9 + c]))
			for c in 6:
				rw.append(float(refs[i * 9 + 3 + c]))
			var m := {}
			for c in 3:
				var w := float(refs[i * 9 + 3 + c])
				for q in 4:
					var bw := MhBase._weights[int(refs[i * 9 + c]) * 4 + q] * w
					if bw > 0.0:
						var b := MhBase._bones[int(refs[i * 9 + c]) * 4 + q]
						m[b] = float(m.get(b, 0.0)) + bw
			var lst: Array = []
			for b: int in m:
				lst.append([b, m[b]])
			lst.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
			var tot := 0.0
			for q in mini(4, lst.size()):
				tot += float(lst[q][1])
			for q in 4:
				vb.append(int(lst[q][0]) if q < lst.size() else 0)
				vw.append(float(lst[q][1]) / tot if q < lst.size() else 0.0)
		var pv := PackedInt32Array(cd["pv"])
		var uvf: Array = cd["uv"]
		var uv := PackedVector2Array()
		var bo := PackedInt32Array()
		var we := PackedFloat32Array()
		for r in pv.size():
			uv.append(Vector2(float(uvf[r * 2]), float(uvf[r * 2 + 1])))
			for q in 4:
				bo.append(vb[pv[r] * 4 + q])
				we.append(vw[pv[r] * 4 + q])
		cd["_pk"] = {"ri": ri, "rw": rw, "pv": pv, "uv": uv, "tri": PackedInt32Array(cd["tri"]), "parte": PackedInt32Array(cd["parte"]),
			"bones": bo, "weights": we}
	_mutex.unlock()
	return cd["_pk"]


# ------------------------------------------------------------------ nó pronto

## Monta malha, esqueleto e materiais a partir de build() (thread principal).
static func assemble(r: Dictionary, spec: Dictionary) -> Dictionary:
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	var gp: Array = r["bones"]
	for i in Bn.TOTAL:
		sk.add_bone(Bn.NAMES[i])
		var par: int = Bn.PARENTS[i]
		if par >= 0:
			sk.set_bone_parent(i, par)
		var base: Vector3 = gp[par] if par >= 0 else Vector3.ZERO
		var rest := Transform3D(Basis.IDENTITY, (gp[i] as Vector3) - base)
		sk.set_bone_rest(i, rest)
		sk.set_bone_pose(i, rest)
	var L: Dictionary = r["L"]
	var skin := ShaderMaterial.new()
	skin.shader = load("res://assets/shaders/athlete_skin.gdshader")
	var kit := ShaderMaterial.new()
	kit.shader = load("res://assets/shaders/athlete_kit.gdshader")
	var shoe := ShaderMaterial.new()
	shoe.shader = load("res://assets/shaders/shoe.gdshader")
	shoe.set_shader_parameter("tex", texture("roupa_shoes05"))
	var fem := str(spec.get("sexo", "m")) == "f"
	for m: ShaderMaterial in [skin, kit]:
		m.set_shader_parameter("limbs_m", L["leg"])
		m.set_shader_parameter("torso_m", L["torso"])
		m.set_shader_parameter("arm_m", L["arm"])
		m.set_shader_parameter("glyphs", glyphs())
	kit.set_shader_parameter("dobras", Build.relief("dobras"))
	kit.set_shader_parameter("malha", Build.relief("malha"))
	kit.set_shader_parameter("seed", fmod(float(spec.get("altura", 1.75)) * 37.7, 1.0))
	skin.set_shader_parameter("poros", Build.relief("poros"))
	var sc := _c(spec.get("pele", "#c98f64"))
	skin.set_shader_parameter("skin_col", sc)
	skin.set_shader_parameter("lip_col", sc.darkened(0.2).lerp(Color(0.6, 0.22, 0.22), 0.3 if not fem else 0.45))
	skin.set_shader_parameter("hair_col", _c(spec.get("cabelo_cor", "#1a120d")))
	skin.set_shader_parameter("scalp", float(spec.get("raiz", 0.9)))
	skin.set_shader_parameter("beard", float(spec.get("barba", 0.0)))
	skin.set_shader_parameter("skin_detail", skin_detail())
	skin.set_shader_parameter("skin_layer", (0.0 if int(spec.get("idade", 25)) < 34 else 2.0) + (0.0 if fem else 1.0))
	var mesh := ArrayMesh.new()
	var k := 0
	for sf: Dictionary in r["surfaces"]:
		var a: Array = sf["arrays"]
		if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], sf["lods"], int(sf["fmt"]))
		var m: Material
		match str(sf["mat"]):
			"skin": m = skin
			"kit": m = kit
			"tenis": m = shoe
			"eye":
				var em := ShaderMaterial.new()
				em.shader = load("res://assets/shaders/eye.gdshader")
				em.set_shader_parameter("iris_col", _c(spec.get("olhos", "#4a2c18")))
				m = em
			_: m = _hair_mat(str(sf["mat"]))
		mesh.surface_set_material(k, m)
		k += 1
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	return {"skeleton": sk, "mesh": mi, "skin": skin, "kit": kit, "shoe": shoe, "L": L, "bones": gp}


static func _hair_mat(n: String) -> ShaderMaterial:
	var key := "mat_" + n
	if not _tex.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/hair.gdshader")
		m.set_shader_parameter("tex", texture(n))
		m.set_shader_parameter("alpha_cut", 0.3 if n == "cartao_cilios" else (0.35 if "sobrancelha" in n else 0.48))
		_tex[key] = m
	return _tex[key]


## Aplica um uniforme (parâmetros dos shaders athlete_*).
static func dress(b: Dictionary, kit: Dictionary) -> void:
	for key: String in kit:
		if key.begins_with("shoe_"):
			(b["shoe"] as ShaderMaterial).set_shader_parameter(key.substr(5), kit[key])
			continue
		for m: ShaderMaterial in [b["skin"], b["kit"]]:
			m.set_shader_parameter(key, kit[key])
