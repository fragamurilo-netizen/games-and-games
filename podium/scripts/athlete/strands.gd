class_name Strands
extends RefCounted
## Barba e cabelo de máquina fio por fio. Os fios vêm em tufos de quatro, recortados numa lâmina de dois
## triângulos presa a um vértice da cabeça subdividida; o CPU só copia esse vértice quatro vezes (com ossos e a linha da textura das expressões), e quem dá
## comprimento, queda e curva é assets/shaders/barba.gdshader. Assim o fio anda junto com a boca e a bochecha.

const BARBA := 6800                    # tufos possíveis em cada região; a máscara de cada pessoa escolhe os seus
const COURO := 9000
const OFF := [0, 1, 2, 1, 3, 2]        # raiz esquerda, raiz direita, ponta esquerda, ponta direita

static var _roots: Dictionary = {}     # região -> {ix, c0, n}
static var _tri: Dictionary = {}


## Sorteia as raízes uma vez, por área, num corpo de referência (linha principal, depois de FineHead.warm_up).
static func warm_up(P: PackedVector3Array, J: Dictionary, H: float) -> void:
	var u := H / 1.75
	var n := FineHead.n
	var pos := PackedVector3Array()
	pos.resize(n)
	for i in n:
		var p := Vector3.ZERO
		for k in range(FineHead.ini[i], FineHead.ini[i + 1]):
			p += P[FineHead.ref[k]] * FineHead.wgt[k]
		pos[i] = p
	var eye := (J["l-eye"] as Vector3).y
	var hd: Vector3 = J["head"]
	var c := hd + Vector3(0, 0.05 * u, 0)
	var ear: PackedFloat32Array = MhBase._masks["orelhas"]
	var lip: PackedFloat32Array = MhBase._masks["labios"]
	var tri := FineHead.tri
	var my := P[int(FineHead.mouth["labio"])].y
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for zone: String in ["barba", "couro"]:
		var beard := zone == "barba"
		var ts := PackedInt32Array()
		var acc := PackedFloat32Array()
		var sum := 0.0
		for t in range(0, tri.size(), 3):
			var a := pos[tri[t]]
			var r := FineHead.par[tri[t] * 4]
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
			sum += f.length() * (2.6 if beard and th < 0.75 and m.y > my else 1.0)
			ts.append(t)
			acc.append(sum)
		var want := BARBA if beard else COURO
		var ix := PackedInt32Array()
		var c0 := PackedFloat32Array()
		ix.resize(want * 4)
		c0.resize(want * 16)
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
			var tg := FineHead.tangent(f)
			var p := pos[i0] + d
			var th := atan2(absf(p.x), p.z - hd.z - 0.01)
			var chin := (1.0 - smoothstep(0.35, 1.0, th)) * (1.0 - smoothstep(-0.035, 0.0, (p.y - my) / u))
			var r := (rng.randi() % 4000 + 20) / 4096.0
			for q in 4:
				ix[s * 4 + q] = i0
				var o := (s * 4 + q) * 4
				c0[o] = q + r
				c0[o + 1] = d.dot(tg) / H
				c0[o + 2] = d.dot(f.cross(tg)) / H
				c0[o + 3] = (1.0 + chin) if beard else 0.0
		# a ordem embaralhada deixa cortar a lista em qualquer ponto para longe
		_roots[zone] = {"ix": ix, "c0": c0, "n": want}
	var order := PackedInt32Array()
	for n_: int in [BARBA, COURO, BARBA + COURO]:
		order.clear()
		for step in 4:
			for s in range([0, 2, 1, 3][step], n_, 4):
				order.append(s)
		var tr := PackedInt32Array()
		tr.resize(n_ * 6)
		for s in n_:
			for q in 6:
				tr[s * 6 + q] = order[s] * 4 + int(OFF[q])
		_tri[n_] = tr


## Superfície dos fios. a: superfície da pele com a cabeça fina e as expressões ligadas.
static func build(a: Array, beard: bool, scalp: bool) -> Dictionary:
	if not beard and not scalp:
		return {}
	var ix := PackedInt32Array()
	var c0 := PackedFloat32Array()
	for z: Array in [["barba", beard], ["couro", scalp]]:
		if z[1]:
			ix.append_array(_roots[z[0]]["ix"])
			c0.append_array(_roots[z[0]]["c0"])
	var nb := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() - FineHead.n
	var h: Array = []
	h.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
		h[k] = a[k].slice(nb)
	for k: int in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		h[k] = a[k].slice(nb * 4)
	h[Mesh.ARRAY_INDEX] = ix
	var st := SurfaceTool.new()            # a cópia por índice é feita pela engine, muito mais rápida que aqui
	st.create_from_arrays(h)
	st.deindex()
	var o := st.commit_to_arrays()
	o[Mesh.ARRAY_CUSTOM0] = c0
	var full: PackedInt32Array = _tri[ix.size() / 4]
	var half := full.slice(0, full.size() / 12 * 6)
	var few := full.slice(0, full.size() / 24 * 6)
	var top: PackedInt32Array = Gfx.pick([half, half, full])
	o[Mesh.ARRAY_INDEX] = top
	var lods := {}
	for q: Array in [[0.006, half], [0.016, few]]:
		if (q[1] as PackedInt32Array).size() < top.size():
			lods[q[0]] = q[1]
	var f := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
	return {"arrays": o, "lods": lods, "mat": "pelo", "fmt": (f << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (f << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)}
