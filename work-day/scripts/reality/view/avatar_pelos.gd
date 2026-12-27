extends RefCounted
## Barba em lâminas articuladas, com duas seções entre a raiz e a ponta.
## Na máquina e nos fios da testa basta uma lâmina reta. Cada ponto usa
## os mesmos ossos e a mesma expressão da pele em que nasceu.

const Fine = preload("res://scripts/reality/view/avatar_head.gd")

const BARBA := 9800                    # tufos possíveis em cada região; a máscara de cada pessoa escolhe os seus
const COURO := 11500
const OFF := [0, 1, 2, 1, 3, 2]        # raiz esquerda, raiz direita, ponta esquerda, ponta direita

const BEARD_STEPS := 8
const ARC := [0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4, 4, 5, 6, 5, 7, 6]

static var _roots: Dictionary = {}     # região -> {ix, c0, n}
static var _tri: Dictionary = {}


## Sorteia as raízes uma vez, por área, num corpo de referência (linha principal, depois de Fine.warm_up).
static func warm_up(P: PackedVector3Array, J: Dictionary, H: float) -> void:
	var u := H / 1.75
	var n := Fine.n
	var pos := PackedVector3Array()
	pos.resize(n)
	for i in n:
		var p := Vector3.ZERO
		for k in range(Fine.ini[i], Fine.ini[i + 1]):
			p += P[Fine.ref[k]] * Fine.wgt[k]
		pos[i] = p
	var eye := (J["l-eye"] as Vector3).y
	var hd: Vector3 = J["head"]
	var c := hd + Vector3(0, 0.05 * u, 0)
	var ear: PackedFloat32Array = MhBody._masks["orelhas"]
	var lip: PackedFloat32Array = MhBody._masks["labios"]
	var tri := Fine.tri
	var my := P[int(Fine.mouth["labio"])].y
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for zone: String in ["barba", "couro"]:
		var beard := zone == "barba"
		var ts := PackedInt32Array()
		var acc := PackedFloat32Array()
		var sum := 0.0
		for t in range(0, tri.size(), 3):
			var a := pos[tri[t]]
			var r := Fine.par[tri[t] * 4]
			if ear[r] > 0.3 or (beard and lip[r] > 0.4):
				continue
			var m := (a + pos[tri[t + 1]] + pos[tri[t + 2]]) / 3.0
			var th := atan2(absf(m.x), m.z - hd.z - 0.01)
			if beard:
				if m.y > eye - 0.010 * u or m.y < eye - 0.165 * u or th > 1.65:
					continue
			elif m.y < eye - 0.085 * u or (th < 0.95 and m.y < eye + 0.050 * u):
				continue
			var f := (pos[tri[t + 2]] - a).cross(pos[tri[t + 1]] - a)
			if f.dot(m - c) <= 0.0:
				continue                     # lado de dentro (boca, narina)
			# o bigode é a parte mais vista e a mais estreita: leva mais fios
			sum += f.length() * (3.6 if beard and th < 0.56 and m.y > my - 0.004 * u else 1.0)
			ts.append(t)
			acc.append(sum)
		var want := BARBA if beard else COURO
		var section := BEARD_STEPS if beard else 4
		var uv := PackedVector2Array()
		uv.resize(want * section)
		var ix := PackedInt32Array()
		var c0 := PackedFloat32Array()
		ix.resize(want * section)
		c0.resize(want * section * 4)
		for s in want:
			# um tufo em cada fatia igual de área: espalha sem moita nem falha
			var at := acc.bsearch(sum * (s + rng.randf()) / want)
			var t := ts[mini(at, ts.size() - 1)]
			var k := rng.randi() % 3
			var i0 := tri[t + k]
			var w1 := rng.randf()
			var w2 := rng.randf()
			if w1 + w2 > 1.0:
				w1 = 1.0 - w1
				w2 = 1.0 - w2
			var d := (pos[tri[t + (k + 1) % 3]] - pos[i0]) * w1 + (pos[tri[t + (k + 2) % 3]] - pos[i0]) * w2
			var f := (pos[tri[t + 2]] - pos[tri[t]]).cross(pos[tri[t + 1]] - pos[tri[t]]).normalized()
			var tg := Fine.tangent(f)
			var p := pos[i0] + d
			var th := atan2(absf(p.x), p.z - hd.z - 0.01)
			var chin := (1.0 - smoothstep(0.35, 1.0, th)) * (1.0 - smoothstep(-0.035, 0.0, (p.y - my) / u))
			var r := (rng.randi() % 4000 + 20) / 4096.0
			var loc := Vector2(p.x, p.y - my) / u if beard else Vector2(th, (p.y - eye) / u)
			for q in section:
				ix[s * section + q] = i0
				uv[s * section + q] = loc
				var o := (s * section + q) * 4
				c0[o] = q + r
				c0[o + 1] = d.dot(tg) / H
				c0[o + 2] = d.dot(f.cross(tg)) / H
				c0[o + 3] = (1.0 + chin) if beard else 0.0
		_roots[zone] = {"ix": ix, "c0": c0, "uv": uv, "n": want}
		if not beard:
			# Penteados compridos só precisam dos fios finos do contorno.
			# Separa-os uma vez para não desenhar o couro inteiro por baixo.
			var rim_ix := PackedInt32Array()
			var rim_c0 := PackedFloat32Array()
			var rim_uv := PackedVector2Array()
			for id in range(0, uv.size(), 4):
				var angle := uv[id].x
				var height := uv[id].y
				var edge := lerpf(0.063, -0.002, smoothstep(0.84, 1.2, angle))
				if angle < 1.60 and absf(height - edge) < (0.020 if angle < 0.84 else 0.034):
					rim_ix.append_array(ix.slice(id, id + 4))
					rim_c0.append_array(c0.slice(id * 4, id * 4 + 16))
					rim_uv.append_array(uv.slice(id, id + 4))
			_roots["borda"] = {"ix": rim_ix, "c0": rim_c0, "uv": rim_uv, "n": rim_ix.size() / 4}
	# Intercala regiões em cada nível de detalhe. A meia distância o
	# bigode e a nuca conservam a mesma fração de fios que a bochecha.
	for beard_count: int in [0, BARBA]:
		for scalp_count: int in [0, COURO, int(_roots["borda"]["n"])]:
			if beard_count + scalp_count == 0:
				continue
			var tr := PackedInt32Array()
			for step: int in [0, 2, 1, 3]:
				for s in range(step, beard_count, 4):
					for q in ARC:
						tr.append(s * BEARD_STEPS + q)
				for s in range(step, scalp_count, 4):
					for q in OFF:
						tr.append(beard_count * BEARD_STEPS + s * 4 + q)
			_tri[beard_count * BEARD_STEPS + scalp_count * 4] = tr


## Superfície dos fios. a: superfície da pele com a cabeça fina e as expressões ligadas.
## A cor dela traz em `mask` o couro (b) e a barba (a) de cada vértice da pele.
static func build(a: Array, mask: PackedColorArray, beard: bool, scalp: bool, rim_only := false) -> Dictionary:
	if not beard and not scalp:
		return {}
	var ix := PackedInt32Array()
	var c0 := PackedFloat32Array()
	var uv := PackedVector2Array()
	for z: Array in [["barba", beard], ["borda" if rim_only else "couro", scalp]]:
		if z[1]:
			ix.append_array(_roots[z[0]]["ix"])
			c0.append_array(_roots[z[0]]["c0"])
			uv.append_array(_roots[z[0]]["uv"])
	var nb: int = (MhBody._parts["pele"]["v"] as PackedInt32Array).size()
	var end := nb + Fine.n
	var h: Array = []
	h.resize(Mesh.ARRAY_MAX)
	h[Mesh.ARRAY_COLOR] = mask.slice(nb, end)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		h[k] = a[k].slice(nb, end)
	for k: int in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		h[k] = a[k].slice(nb * 4, end * 4)
	h[Mesh.ARRAY_INDEX] = ix
	var st := SurfaceTool.new()            # a cópia por índice é feita pela engine, muito mais rápida que aqui
	st.create_from_arrays(h)
	st.deindex()
	var o := st.commit_to_arrays()
	o[Mesh.ARRAY_CUSTOM0] = c0
	o[Mesh.ARRAY_TEX_UV] = uv
	var full: PackedInt32Array = _tri[ix.size()]
	var half := full.slice(0, full.size() / 12 * 6)
	var few := full.slice(0, full.size() / 24 * 6)
	var top: PackedInt32Array = full
	o[Mesh.ARRAY_INDEX] = top
	var lods := {}
	for q: Array in [[0.006, half], [0.016, few]]:
		if (q[1] as PackedInt32Array).size() < top.size():
			lods[q[0]] = q[1]
	var f := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
	return {"arrays": o, "lods": lods, "wear": true, "card": "pelos", "fmt": (f << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (f << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)}
