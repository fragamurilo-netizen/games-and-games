class_name ShortHair
extends RefCounted
## Fios curtos de verdade na barba e nas laterais do cabelo: fitas estreitas plantadas na pele, deitadas no sentido em
## que o pelo cresce, sobre a pele já pintada da cor do pelo. Seguem as expressões do rosto (fios_rosto.gdshader).

const DENS := 30.0e4               # fitas por metro quadrado


## skin: superfície da pele; ln: comprimento do fio em cada ponto; kd: 1 barba, 0 cabelo. Vazio quando não há o que plantar.
static func build(skin: Array, idx: PackedInt32Array, ln: PackedFloat32Array, kd: PackedFloat32Array, hair: Color, beard: Color, dens: float, u: float, sem: int) -> Dictionary:
	var limit: int = Gfx.pick([0, 2600, 4600])   # nos níveis baixos ficam as camadas de pelo.gdshader
	if limit == 0:
		return {}
	var P: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = skin[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = skin[Mesh.ARRAY_COLOR]
	var bo: PackedInt32Array = skin[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = skin[Mesh.ARRAY_WEIGHTS]
	var nb := bo.size() / P.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = sem
	# barba clara é cor de palha escura, nunca creme como o cabelo descolorido
	var lb := beard.srgb_to_linear().get_luminance()
	beard = (beard.srgb_to_linear() * minf(1.0, 0.17 / maxf(lb, 0.001))).linear_to_srgb()
	beard.a = 1.0
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var cor := PackedColorArray()
	var fio := PackedFloat32Array()
	var along := PackedFloat32Array()
	var ob := PackedInt32Array()
	var ow := PackedFloat32Array()
	var src := PackedInt32Array()
	# área de cada triângulo que ganha fios; numa barba grande com lateral, a densidade cai para caber no limite
	var tri := PackedInt32Array()
	var area := PackedFloat32Array()
	var tudo := 0.0
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var c := idx[t + 2]
		if maxf(ln[a], maxf(ln[b], ln[c])) < 0.0010:
			continue
		if kd[a] < 0.5 and N[a].y > 0.62:
			continue                          # o alto da cabeça já tem o penteado
		var m := maxf(col[a].a, maxf(col[b].a, col[c].a)) if kd[a] > 0.5 else maxf(col[a].b, maxf(col[b].b, col[c].b))
		tri.append(t)
		area.append((P[b] - P[a]).cross(P[c] - P[a]).length() * 0.5 * smoothstep(0.0, 0.5, m) / (u * u))
		tudo += area[-1]
	var por := minf(DENS, limit / maxf(tudo, 1e-6))
	var wider := clampf(sqrt(DENS / por), 1.0, 1.9)
	# na borda o fio rareia, mas não encolhe até virar ponto
	var least := 0.0
	for i in ln.size():
		least = maxf(least, ln[i] * kd[i])
	least = minf(0.0048, least * 0.8)
	var sobra := 0.0
	var many := 0
	for j in tri.size():
		var a := idx[tri[j]]
		var b := idx[tri[j] + 1]
		var c := idx[tri[j] + 2]
		sobra += area[j] * por
		while sobra >= 1.0:
			sobra -= 1.0
			var r1 := sqrt(rng.randf())
			var r2 := rng.randf()
			var w := Vector3(1.0 - r1, r1 * (1.0 - r2), r1 * r2)
			var l := ln[a] * w.x + ln[b] * w.y + ln[c] * w.z
			var near := a if w.x >= w.y and w.x >= w.z else (b if w.y >= w.z else c)
			var barba := kd[near] > 0.5
			var m := (col[a].a * w.x + col[b].a * w.y + col[c].a * w.z) * dens if barba else col[a].b * w.x + col[b].b * w.y + col[c].b * w.z
			if l < (0.0010 if barba else 0.0025) or rng.randf() > smoothstep(0.02, 0.28, m):
				continue
			many += 1
			var n := (N[a] * w.x + N[b] * w.y + N[c] * w.z).normalized()
			var p := P[a] * w.x + P[b] * w.y + P[c] * w.z
			# para onde o pelo cresce: barba para baixo e para o queixo, cabelo para baixo e para trás
			var grow := Vector3(-signf(p.x) * 0.25, -1.0, 0.25) if barba else Vector3(0, -0.8, -0.75)
			grow += Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * (0.26 if barba else 0.16)
			grow = (grow - n * grow.dot(n)).normalized()
			var up := rng.randf_range(0.30, 0.75) if barba else rng.randf_range(0.22, 0.50)
			var d := (grow + n * up).normalized()
			var comp := maxf(l, least) * rng.randf_range(0.75, 1.30)
			var wide := (rng.randf_range(0.0024, 0.0036) + comp * 0.10) * u * wider
			var side := d.cross(n).normalized().rotated(d, rng.randf_range(-0.7, 0.7))
			var rf := rng.randf()
			var tone := beard if barba else hair
			var qb := bo.slice(near * nb, near * nb + nb)
			var qw := we.slice(near * nb, near * nb + nb)
			for s in 2:
				var h := float(s)
				var q := p + n * 0.0002 + d * comp * h + (grow * 0.25 - n * 0.22) * comp * h * h
				var tg := (d + (grow * 0.5 - n * 0.44) * h).normalized()
				for e in 2:
					pos.append(q + side * wide * (e - 0.5) * (1.0 - 0.45 * h))
					nrm.append(n)
					uv.append(Vector2(e, h))
					cor.append(tone)
					fio.append_array([rf, h, 0.35 + 0.65 * h, 0.0])
					along.append_array([tg.x, tg.y, tg.z, 0.0])
					src.append(near)
					ob.append_array(qb)
					ow.append_array(qw)
	if many < 20:
		return {}
	var ids := {}
	for step: int in [1, 2, 4]:
		var out := PackedInt32Array()
		for i in range(0, many, step):
			var o := i * 4
			out.append_array([o, o + 1, o + 3, o, o + 3, o + 2])
		ids[step] = out
	var arr := AthleteBody._arrays(pos, nrm, uv, ids[1], ob, ow)
	arr[Mesh.ARRAY_COLOR] = cor
	arr[Mesh.ARRAY_CUSTOM0] = fio
	arr[Mesh.ARRAY_CUSTOM1] = along
	var sid: PackedInt32Array = FineHead.ids["pele"]
	var fid := PackedInt32Array()
	fid.resize(src.size())
	for i in src.size():
		fid[i] = sid[src[i]]
	var fmt := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return {"arrays": arr, "lods": {0.004: ids[2], 0.012: ids[4]}, "mat": "fios_rosto", "fmt": fmt | FineHead.attach(arr, fid)}
