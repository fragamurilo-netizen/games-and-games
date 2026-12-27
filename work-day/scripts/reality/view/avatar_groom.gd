extends RefCounted
## Cabelo, sobrancelha, cílio e barba feitos de mechas: fitas finas com dezenas de fios desenhados
## (assets/reality/fios/fios.png), cada uma com o seu caminho no crânio, no lugar da casca lisa.
## Algumas centenas de fios-guia são simulados (raiz, queda, choque com cabeça, pescoço e ombro) e as
## milhares de mechas seguem a guia mais próxima. Roda fora da thread principal.
##
## Saída: uma superfície com o cartão "fios" (material em avatar_skin.gd, assets/shaders/reality_fios.gdshader).
## Vértice: COLOR = cor + oclusão no alfa; UV2 = atlas; TANGENT = direção do fio; CUSTOM0 = (sorteio, ao longo, meia largura, tipo).

const Bn = preload("res://scripts/actors/body/bones.gd")
const Hair = preload("res://scripts/reality/view/avatar_hair.gd")
const TILES := 8.0
const AZ := 48
const EL := 24
const TX := 10
const TY := 22
const CELL := 0.022

## Penteados. modo: "curto" (acompanha o crânio), "queda" (cai com o peso), "armado" (crespo em volume), "preso" (vai até o elástico).
## topo, lado, nuca, comp = comprimento em metros; sobe = quanto sai do crânio (0..1); vol = folga entre as camadas;
## corte = altura do corte reto, em relação à boca; onda e cacho = amplitude; larg = largura da mecha; n = quantas.
const GROOMS := {
	"raspado": [{"modo": "curto", "fluxo": "coroa", "topo": 0.0042, "lado": 0.0036, "nuca": 0.0032, "sobe": 0.55, "n": 4200, "larg": 0.0034, "vol": 0.0}],
	"militar": [{"modo": "curto", "fluxo": "coroa", "topo": 0.014, "lado": 0.006, "nuca": 0.005, "sobe": 0.42, "n": 4600, "larg": 0.0034, "vol": 0.001}],
	"degrade": [{"modo": "curto", "fluxo": "lado", "topo": 0.036, "lado": 0.0045, "nuca": 0.0035, "sobe": 0.42, "n": 3600, "larg": 0.0036, "vol": 0.003, "fade": 1.0}],
	"curto": [{"modo": "curto", "fluxo": "coroa", "topo": 0.040, "lado": 0.017, "nuca": 0.012, "sobe": 0.3, "n": 2700, "larg": 0.0040, "vol": 0.004}],
	"curto_fino": [{"modo": "curto", "fluxo": "lado", "topo": 0.048, "lado": 0.016, "nuca": 0.011, "sobe": 0.20, "n": 2600, "larg": 0.0041, "vol": 0.003}],
	"curto_cheio": [{"modo": "curto", "fluxo": "coroa", "topo": 0.055, "lado": 0.030, "nuca": 0.020, "sobe": 0.34, "n": 2700, "larg": 0.0043, "vol": 0.008}],
	"curto_solto": [{"modo": "curto", "fluxo": "lado", "topo": 0.066, "lado": 0.034, "nuca": 0.024, "sobe": 0.26, "n": 2600, "larg": 0.0043, "vol": 0.007, "solto": 0.2}],
	"social": [{"modo": "curto", "fluxo": "lado", "topo": 0.062, "lado": 0.016, "nuca": 0.010, "sobe": 0.20, "n": 2600, "larg": 0.0041, "vol": 0.004}],
	"risca_lateral": [{"modo": "curto", "fluxo": "lado", "topo": 0.078, "lado": 0.020, "nuca": 0.012, "sobe": 0.24, "n": 2700, "larg": 0.0042, "vol": 0.006, "risca": 1.0}],
	"topete": [{"modo": "curto", "fluxo": "topete", "topo": 0.066, "lado": 0.012, "nuca": 0.009, "sobe": 0.34, "n": 2800, "larg": 0.0042, "vol": 0.006}],
	"topete_alto": [{"modo": "curto", "fluxo": "topete", "topo": 0.08, "lado": 0.010, "nuca": 0.008, "sobe": 0.4, "n": 2900, "larg": 0.0043, "vol": 0.008}],
	"onda_moderna": [{"modo": "curto", "fluxo": "topete", "topo": 0.092, "lado": 0.014, "nuca": 0.010, "sobe": 0.3, "n": 2700, "larg": 0.0044, "vol": 0.007, "onda": 0.005}],
	"baguncado": [{"modo": "curto", "fluxo": "coroa", "topo": 0.060, "lado": 0.032, "nuca": 0.022, "sobe": 0.38, "n": 2500, "larg": 0.0041, "vol": 0.008, "solto": 0.35}],
	"pixie": [{"modo": "curto", "fluxo": "franja_lado", "topo": 0.082, "lado": 0.044, "nuca": 0.026, "sobe": 0.24, "n": 2700, "larg": 0.0043, "vol": 0.006, "solto": 0.12}],
	"undercut": [{"modo": "curto", "fluxo": "tras", "topo": 0.105, "lado": 0.004, "nuca": 0.004, "sobe": 0.14, "n": 2800, "larg": 0.0044, "vol": 0.007}],
	"moicano": [{"modo": "curto", "fluxo": "crista", "topo": 0.06, "lado": 0.004, "nuca": 0.004, "sobe": 0.9, "n": 2600, "larg": 0.0041, "vol": 0.0}],
	"mullet": [{"modo": "curto", "fluxo": "coroa", "topo": 0.050, "lado": 0.024, "nuca": 0.020, "sobe": 0.36, "n": 2100, "larg": 0.0043, "vol": 0.005},
		{"modo": "queda", "so": "nuca", "comp": 0.15, "sobe": 0.18, "n": 620, "larg": 0.0048, "vol": 0.008, "camadas": 0.3}],
	"medio": [{"modo": "queda", "comp": 0.27, "corte": -0.035, "risca": 0.030, "sobe": 0.17, "n": 1900, "larg": 0.0051, "vol": 0.008, "camadas": 0.12}],
	"medio_curvo": [{"modo": "queda", "comp": 0.28, "corte": -0.040, "risca": 0.030, "sobe": 0.17, "n": 1900, "larg": 0.0051, "vol": 0.009, "camadas": 0.08, "vira": -0.022}],
	"medio_bico": [{"modo": "queda", "comp": 0.30, "corte": -0.030, "risca": 0.030, "sobe": 0.16, "n": 1900, "larg": 0.0051, "vol": 0.008, "camadas": 0.04, "bico": 0.050}],
	"medio_reto": [{"modo": "queda", "comp": 0.30, "corte": -0.030, "risca": 0.0, "sobe": 0.13, "n": 1900, "larg": 0.0051, "vol": 0.007, "camadas": 0.02}],
	"chanel": [{"modo": "queda", "comp": 0.28, "corte": -0.022, "risca": 0.0, "sobe": 0.16, "n": 2300, "larg": 0.0050, "vol": 0.008, "camadas": 0.03, "franja": 1.0, "vira": -0.012}],
	"franja": [{"modo": "queda", "comp": 0.34, "corte": -0.095, "risca": 0.0, "sobe": 0.15, "n": 2300, "larg": 0.0051, "vol": 0.008, "camadas": 0.06, "franja": 1.0}],
	"repicado": [{"modo": "queda", "comp": 0.30, "corte": -0.085, "risca": 0.026, "sobe": 0.24, "n": 1900, "larg": 0.0050, "vol": 0.011, "camadas": 0.45, "vira": 0.020, "solto": 0.1}],
	"longo": [{"modo": "queda", "comp": 0.43, "risca": 0.016, "sobe": 0.16, "n": 1800, "larg": 0.0055, "vol": 0.009, "camadas": 0.22}],
	"ondulado": [{"modo": "queda", "comp": 0.42, "risca": 0.026, "sobe": 0.24, "n": 1800, "larg": 0.0055, "vol": 0.013, "camadas": 0.25, "onda": 0.013}],
	"cacheado": [{"modo": "queda", "comp": 0.25, "risca": 0.030, "sobe": 0.42, "n": 640, "larg": 0.0085, "vol": 0.02, "camadas": 0.35, "cacho": 0.0085}],
	"cacheado_curto": [{"modo": "queda", "comp": 0.105, "risca": 0.030, "sobe": 0.80, "n": 760, "larg": 0.007, "vol": 0.022, "camadas": 0.40, "cacho": 0.0070}],
	"cachos_definidos": [{"modo": "queda", "comp": 0.17, "risca": 0.026, "sobe": 0.5, "n": 700, "larg": 0.0085, "vol": 0.02, "camadas": 0.35, "cacho": 0.0088}],
	"cachos_longos": [{"modo": "queda", "comp": 0.34, "risca": 0.026, "sobe": 0.36, "n": 600, "larg": 0.0095, "vol": 0.02, "camadas": 0.30, "cacho": 0.0100}],
	"black_baixo": [{"modo": "armado", "raio": 0.007, "n": 5200, "larg": 0.005}],
	"black": [{"modo": "armado", "raio": 0.040, "n": 5600, "larg": 0.0075}],
	"black_power": [{"modo": "armado", "raio": 0.085, "n": 7200, "larg": 0.009}],
	"black_quadrado": [{"modo": "armado", "raio": 0.055, "n": 6000, "larg": 0.0075, "quadrado": 1.0}],
	"moicano_crespo": [{"modo": "armado", "raio": 0.060, "n": 5000, "larg": 0.0075}],
	"crespo_definido": [{"modo": "armado", "raio": 0.050, "n": 1500, "larg": 0.005, "mola": 0.0045}],
	"puxado": [{"modo": "preso", "n": 1500, "larg": 0.0051, "vol": 0.004}],
}


## Tudo que a geração sabe da cabeça desta pessoa.
class Head extends RefCounted:
	var c := Vector3.ZERO
	var eye := Vector3.ZERO
	var mouth := Vector3.ZERO
	var neck_y := 0.0
	var ear := Vector3.ZERO                    # centro da orelha (lado positivo) e meia medida em z e y
	var ear_r := Vector2.ZERO
	var grid := PackedFloat32Array()
	var s: Object                              # Hair.Scalp: medidas do pescoço e do tronco
	var rng := RandomNumberGenerator.new()
	var part := 1.0
	var zf := PackedFloat32Array()             # frente e costas do pescoço e do tronco, em casas de CELL metros
	var zb := PackedFloat32Array()

	## Relevo do pescoço, do ombro e do peito: é nele que o cabelo comprido se apoia.
	func fill_trunk(P: PackedVector3Array, ids: PackedInt32Array, dist: PackedFloat32Array) -> void:
		zf.resize(TX * TY)
		zf.fill(-9.0)
		zb.resize(TX * TY)
		zb.fill(9.0)
		for i in ids.size():
			if dist[i] > -0.99:
				continue                   # queixo e rosto ficam com a grade da cabeça
			var p := P[ids[i]]
			var v := roundi((neck_y + 0.10 - p.y) / CELL)
			var u := roundi(absf(p.x) / CELL)
			if v < 0 or v >= TY or u >= TX:
				continue
			zf[v * TX + u] = maxf(zf[v * TX + u], p.z)
			zb[v * TX + u] = minf(zb[v * TX + u], p.z)
		# casas sem vértice entre duas cheias
		for turn in 2:
			for y in TY:
				for x in TX:
					var k := y * TX + x
					if zf[k] > -8.0:
						continue
					for q: Array in [[k - 1, k + 1, x > 0 and x < TX - 1], [k - TX, k + TX, y > 0 and y < TY - 1]]:
						if q[2] and zf[q[0]] > -8.0 and zf[q[1]] > -8.0:
							zf[k] = (zf[q[0]] + zf[q[1]]) * 0.5
							zb[k] = (zb[q[0]] + zb[q[1]]) * 0.5
							break

	## [frente, costas] do corpo naquele x e y; frente < costas quando ali não há corpo.
	func trunk(p: Vector3) -> Vector2:
		var v := (neck_y + 0.10 - p.y) / CELL
		var u := absf(p.x) / CELL
		if v < 0.0 or v >= TY - 1 or u >= TX - 1 or zf.is_empty():
			return Vector2(-9.0, 9.0)
		var f := 0.0
		var b := 0.0
		var w := 0.0
		for y in 2:
			for x in 2:
				var k := (int(v) + y) * TX + int(u) + x
				var q := absf(1.0 - y - (v - floorf(v))) * absf(1.0 - x - (u - floorf(u)))
				if zf[k] > -8.0:
					f += zf[k] * q
					b += zb[k] * q
					w += q
		return Vector2(f, b) / w if w > 0.35 else Vector2(-9.0, 9.0)

	func fill(P: PackedVector3Array, ids: PackedInt32Array, dist: PackedFloat32Array, ears: PackedFloat32Array, flat: bool) -> void:
		## flat: cabelo preso, a grade ignora a orelha (o fio passa em volta dela, não por cima).
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for i in mini(ids.size(), ears.size()):
			if ears[i] > 0.5 and P[ids[i]].x > 0.0:
				lo = lo.min(P[ids[i]])
				hi = hi.max(P[ids[i]])
		if hi.x > lo.x:
			ear = (lo + hi) * 0.5
			ear_r = Vector2(hi.z - lo.z, hi.y - lo.y) * 0.5
		grid.resize(AZ * EL)
		grid.fill(0.0)
		for i in ids.size():
			if dist[i] <= -0.99 and P[ids[i]].y < neck_y + 0.02:
				continue
			if flat and i < ears.size() and ears[i] > 0.25:
				continue
			var d := P[ids[i]] - c
			var l := d.length()
			if l > 0.17 or l < 0.02:
				continue
			var u := (atan2(d.x, d.z) / TAU + 0.5) * AZ
			var v := (asin(clampf(d.y / l, -1.0, 1.0)) / PI + 0.5) * (EL - 1)
			for a in 2:
				for b in 2:
					var k := mini(int(v) + b, EL - 1) * AZ + (int(u) + a) % AZ
					grid[k] = maxf(grid[k], l)
		for turn in 6:
			var old := grid.duplicate()
			for b in EL:
				for a in AZ:
					if old[b * AZ + a] > 0.0:
						continue
					var t := 0.0
					var w := 0.0
					for q: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var r := old[clampi(b + q.y, 0, EL - 1) * AZ + posmod(a + q.x, AZ)]
						if r > 0.0:
							t += r
							w += 1.0
					if w > 0.0:
						grid[b * AZ + a] = t / w

	## O ponto está na frente do rosto?
	func on_face(p: Vector3) -> bool:
		return p.z > c.z + 0.030 and absf(p.x) < 0.060 and p.y < eye.y + 0.036 and p.y > neck_y + 0.02

	## Contorna a orelha: por cima quando a raiz está na frente ou acima dela, por baixo quando vem da nuca.
	func around_ear(p: Vector3, above: bool) -> Vector3:
		if ear_r.x <= 0.0 or absf(p.x) < ear.x - 0.022:
			return p
		var e := Vector2((p.z - ear.z) / (ear_r.x + 0.003), (p.y - ear.y) / (ear_r.y + 0.003))
		var l := e.length()
		if l >= 1.0:
			return p
		var y := sqrt(maxf(0.0, 1.0 - e.x * e.x)) * (ear_r.y + 0.003)
		p.y = lerpf(p.y, ear.y + (y if above else -y), smoothstep(0.0, 0.5, 1.0 - l) * 0.5 + 0.5)
		return p

	func radius(n: Vector3) -> float:
		var u := (atan2(n.x, n.z) / TAU + 0.5) * AZ
		var v := (asin(clampf(n.y, -1.0, 1.0)) / PI + 0.5) * (EL - 1)
		var a := int(u) % AZ
		var a1 := (a + 1) % AZ
		var b := mini(int(v), EL - 2)
		var fu := u - floorf(u)
		var fv := v - b
		b *= AZ
		return lerpf(lerpf(grid[b + a], grid[b + a1], fu), lerpf(grid[b + AZ + a], grid[b + AZ + a1], fu), fv)

	## Empurra um ponto para fora da cabeça, do pescoço e do tronco, com folga.
	func push(p: Vector3, pad: float, behind: bool) -> Vector3:
		var d := p - c
		var l := d.length()
		if l < 0.18 and l > 0.001:
			var n := d / l
			if n.y > -0.80:
				var r := radius(n) + pad
				if l < r:
					p = c + n * r
		if p.y < neck_y + 0.10:
			var q := trunk(p)
			var room := pad + 0.012 * smoothstep(neck_y + 0.01, neck_y - 0.04, p.y)       # a roupa
			if q.x > q.y and p.z > q.y - room and p.z < q.x + room:
				p.z = q.y - room if behind else q.x + room
		return p


## Uma penca de fitas prontas para virar superfície.
class Strips extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var cu := PackedFloat32Array()
	var bn := PackedInt32Array()
	var wt := PackedFloat32Array()
	var idx := PackedInt32Array()
	var l1 := PackedInt32Array()
	var l2 := PackedInt32Array()
	var count := 0
	## tiras de pelo do rosto: [primeiro vértice, quantos, raiz]; ganham a linha da expressão em avatar_body
	var face: Array = []

	## pts: linha da mecha. out: para onde é "fora" em cada ponto. kind: 0 cabelo, 0,25 crespo (fosco), 1 sobrancelha e barba, 2 cílio.
	func strip(pts: PackedVector3Array, out: PackedVector3Array, w0: float, twist: float, tile: int, root: Color, tip: Color, ao0: float, ao1: float, kind: float, rnd: float, bones: PackedInt32Array, ws: PackedFloat32Array, eye_y := 0.0, taper := 0.30) -> void:
		var k := pts.size()
		if k < 2:
			return
		var base := v.size()
		if kind > 0.5:
			face.append([base, k * 2, pts[0]])
		var u0 := (tile + 0.03) / TILES
		var u1 := (tile + 0.97) / TILES
		if rnd * 7.0 - floorf(rnd * 7.0) > 0.5:
			var tmp := u0
			u0 = u1
			u1 = tmp
		var lean := (rnd * 13.0 - floorf(rnd * 13.0) - 0.5) * 0.55 if kind < 0.5 else 0.0
		# nos fios compridos a raiz desbotada do atlas viraria uma falha de centímetros no couro cabeludo
		var long := pts[0].distance_to(pts[k >> 1]) * 2.0
		var v0 := 0.055 * smoothstep(0.02, 0.07, long) + 0.004 if kind < 0.5 else 0.004
		var root_w := 0.10 if kind > 0.01 and kind < 0.1 else 0.42      # mecha de beirada nasce em ponta
		var run := 0.0
		var ct := cos(twist)
		var st := sin(twist)
		for i in k:
			var d := (pts[mini(i + 1, k - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var o := out[i]
			var side := d.cross(o)
			var sl := side.length()
			side = side / sl if sl > 0.05 else d.cross(Vector3(0.31, 0.2, 0.93)).normalized()
			var up := side.cross(d)
			side = side * ct + up * st
			var f := float(i) / (k - 1)
			if i > 0:
				run += pts[i].distance_to(pts[i - 1])
			# a mecha abre em poucos milímetros: medida em fração do comprimento, a raiz do cabelo longo virava um pente
			var hw := w0 * 0.5 * (lerpf(root_w, 1.0, minf(1.0, run / 0.009)) if kind < 0.5 else 1.0) * lerpf(1.0, taper, f * f)
			var col := Color(lerpf(root.r, tip.r, f), lerpf(root.g, tip.g, f), lerpf(root.b, tip.b, f), lerpf(ao0, ao1, f))
			v.append(pts[i] - side * hw)
			v.append(pts[i] + side * hw)
			var nn := (o + side * lean).normalized()       # cada mecha pega a luz num ângulo um pouco diferente
			for q in 2:
				n.append(nn)
				t.append(d.x)
				t.append(d.y)
				t.append(d.z)
				t.append(1.0)
				c.append(col)
				uv.append(Vector2(pts[i].x, pts[i].y - eye_y))
				cu.append(rnd)
				cu.append(f)
				cu.append(hw)
				cu.append(kind)
				bn.append_array(bones)
				wt.append_array(ws)
			uv2.append(Vector2(u0, lerpf(v0, 0.99, f)))
			uv2.append(Vector2(u1, lerpf(v0, 0.99, f)))
		for i in k - 1:
			var a := base + i * 2
			var q := PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
			idx.append_array(q)
		var half := count % 2 == 0
		var few := count % 5 == 0 or kind == 1.0 and count % 3 == 0
		if half or few:
			var i := 0
			while i < k - 1:
				var j := mini(i + 2, k - 1)
				var a := base + i * 2
				var b := base + j * 2
				var q := PackedInt32Array([a, a + 1, b, a + 1, b + 1, b])
				if half:
					l1.append_array(q)
				if few:
					l2.append_array(q)
				i = j
		count += 1

	func surface() -> Dictionary:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TANGENT] = t
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_CUSTOM0] = cu
		arr[Mesh.ARRAY_BONES] = bn
		arr[Mesh.ARRAY_WEIGHTS] = wt
		arr[Mesh.ARRAY_INDEX] = idx
		var lods := {}
		if l1.size() > 2:
			lods[0.0032] = l1
		if l2.size() > 2:
			lods[0.0110] = l2
		# repouso das direções (CUSTOM1 = tangente, CUSTOM2 = normal + linha da expressão)
		var c2 := PackedFloat32Array()
		c2.resize(v.size() * 4)
		for q: Array in face:
			for i in range(int(q[0]), int(q[0]) + int(q[1])):
				c2[i * 4] = n[i].x
				c2[i * 4 + 1] = n[i].y
				c2[i * 4 + 2] = n[i].z
				c2[i * 4 + 3] = q[3] if q.size() > 3 else 0
		arr[Mesh.ARRAY_CUSTOM1] = t.duplicate()
		arr[Mesh.ARRAY_CUSTOM2] = c2
		var f := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
		return {"arrays": arr, "lods": lods, "wear": true, "card": "fios", "fmt": f << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | f << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | f << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT}


static func has(fx: Dictionary) -> bool:
	return not recipe(fx).is_empty()


## Camadas do penteado: pelo id do catálogo e, se não tiver, pelo penteado de base.
static func recipe(fx: Dictionary) -> Array:
	var id := str(fx["id"])
	if GROOMS.has(id):
		return GROOMS[id]
	var gen := str(fx["gen"]).get_slice(":", 0)
	if gen in ["nago", "boxeadora"]:
		return [{"modo": "rente", "n": 1500, "larg": 0.0030}]
	if gen in ["trancinha", "dread", "presas"]:
		return []
	return GROOMS.get(str(fx["base"]), [])


# ------------------------------------------------------------------ raízes

## Raízes espalhadas pela área do couro cabeludo: [ponto, normal, distância até a linha do cabelo].
static func roots(h: Head, n: int, P: PackedVector3Array, N: PackedVector3Array, ids: PackedInt32Array, tri: PackedInt32Array, dist: PackedFloat32Array, edge: PackedInt32Array) -> Array:
	var out: Array = []
	var area := PackedFloat32Array()
	var tot := 0.0
	for t in edge:
		var a := P[ids[tri[t]]]
		tot += (P[ids[tri[t + 1]]] - a).cross(P[ids[tri[t + 2]]] - a).length()
		area.append(tot)
	if tot <= 0.0:
		return out
	var off := h.rng.randf()
	var done := 0
	for e in edge.size():
		var goal := int(off + area[e] * n / tot)
		var t := edge[e]
		while done < goal:
			done += 1
			var u := h.rng.randf()
			var w := h.rng.randf()
			if u + w > 1.0:
				u = 1.0 - u
				w = 1.0 - w
			var i := tri[t]
			var j := tri[t + 1]
			var k := tri[t + 2]
			var d := dist[i] * (1.0 - u - w) + dist[j] * u + dist[k] * w
			if d < 0.0:
				continue
			var p := P[ids[i]] * (1.0 - u - w) + P[ids[j]] * u + P[ids[k]] * w
			out.append([p, (N[ids[i]] * (1.0 - u - w) + N[ids[j]] * u + N[ids[k]] * w).normalized(), d])
	return out


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for k in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var t: Variant = a[k]
		a[k] = a[j]
		a[j] = t


# ------------------------------------------------------------------ cabelo

static func grow(o: Strips, h: Head, fx: Dictionary, lk: Dictionary, J: Dictionary, P: PackedVector3Array, N: PackedVector3Array, ids: PackedInt32Array, tri: PackedInt32Array, dist: PackedFloat32Array) -> void:
	var edge := PackedInt32Array()
	for t in range(0, tri.size(), 3):
		if maxf(dist[tri[t]], maxf(dist[tri[t + 1]], dist[tri[t + 2]])) > 0.0 and minf(dist[tri[t]], minf(dist[tri[t + 1]], dist[tri[t + 2]])) > -0.5:
			edge.append(t)
	for g: Dictionary in recipe(fx):
		if float(fx["onda"]) > 0.0 and str(g["modo"]) in ["curto", "queda"]:
			g = g.duplicate()
			g["onda"] = float(g.get("onda", 0.0)) + 0.012 * float(fx["onda"])
		var dense := lerpf(0.72, 1.28, float(fx["densidade"])) * (1.3 if str(g["modo"]) == "curto" and float(g["topo"]) > 0.02 else 1.0)
		var rs := roots(h, int(float(g["n"]) * dense), P, N, ids, tri, dist, edge)
		_shuffle(rs, h.rng)
		match str(g["modo"]):
			"curto": _short(o, h, g, fx, lk, J, rs)
			"queda": _falling(o, h, g, fx, lk, J, rs)
			"armado": _afro(o, h, g, fx, lk, J, rs)
			"preso", "rente": _pulled(o, h, g, fx, lk, J, rs)


## Cor da raiz e da ponta de uma mecha.
static func _tone(h: Head, fx: Dictionary, lk: Dictionary, J: Dictionary, p: Vector3) -> Array:
	var col: Color = lk["hair"]
	var streak: Color = lk["streaks"]
	var a := col
	var b := col
	if streak != col:
		match str(fx["tinta"]):
			"luzes":
				if h.rng.randf() < 0.30:
					a = col.lerp(streak, 0.55)
					b = streak
			"pontas": b = streak
			"raiz": a = streak
			_:
				a = Hair.tint(col, streak, fx, p, J)
				b = a
	var white := h.rng.randf()
	a = Hair.grey(a, fx, white)
	b = Hair.grey(b, fx, white)
	var v := h.rng.randf_range(0.90, 1.10)
	var warm := h.rng.randf_range(-0.02, 0.02)
	a = Color(a.r * v + warm, a.g * v, a.b * v - warm)
	b = Color(b.r * v + warm, b.g * v, b.b * v - warm)
	return [a, b.lightened(0.03)]


static func _only(p: Vector3, h: Head, where: String) -> bool:
	return where != "nuca" or p.z < h.c.z - 0.015 and p.y < h.eye.y + 0.020


static func _short(o: Strips, h: Head, g: Dictionary, fx: Dictionary, lk: Dictionary, J: Dictionary, rs: Array) -> void:
	var r := h.rng
	var scale := 1.0 + float(fx["comp"]) * 0.6
	var vol := maxf(0.0, float(g["vol"]) + 0.012 * float(fx["volume"]))
	var top_len := float(g["topo"]) * scale * (1.0 + 0.45 * float(fx["topo"]))
	var side_len := float(g["lado"]) * scale
	var nape := float(g["nuca"]) * scale
	var up := clampf(float(g["sobe"]) + 0.16 * float(fx["topo"]) + 0.10 * float(fx["volume"]), 0.05, 1.0)
	var loose := float(g.get("solto", 0.06)) + 0.25 * maxf(0.0, float(fx["frizz"]))
	var wave := float(g.get("onda", 0.0))
	var flow := str(g["fluxo"])
	var bones := PackedInt32Array([Bn.CABECA, 0, 0, 0])
	var ws := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	var side_x := h.part * 0.030
	# tufos: vizinhos dividem o mesmo desvio, senão o cabelo parece grama
	var tufts: Array = []
	for i in 90:
		tufts.append(Vector3(r.randfn(), r.randfn() * 0.5, r.randfn()))
	for q: Array in rs:
		var p: Vector3 = q[0]
		var n: Vector3 = q[1]
		var d := float(q[2])
		var hi := p.y - h.eye.y
		var top := smoothstep(0.034, 0.072, hi)
		var back := smoothstep(-0.02, -0.07, p.z - h.c.z)
		var len := lerpf(lerpf(side_len, nape, back * (1.0 - smoothstep(0.0, 0.05, hi))), top_len, top)
		var fade := float(g.get("fade", 0.0))
		if fade > 0.0:
			len = lerpf(len, len * lerpf(0.35, 1.0, smoothstep(0.0, 0.055, hi)), fade)
		var cut := Hair.shaved(p, J, fx)
		if cut > 0.5:
			len = 0.0036
		# na linha do cabelo o fio é curto e ralo
		var rim := smoothstep(0.0, 0.007, d)
		if rim < 0.6 and r.randf() > 0.45 + rim:
			continue
		# do lado e na nuca o corte afina até a pele, como a máquina deixa: sem ponta espetada na orelha
		var trim := lerpf(smoothstep(-0.004, 0.044, d), 1.0, top)
		if back > 0.3 and top < 0.3:      # a tesoura para na linha da nuca
			len = minf(len, maxf(0.005, p.y - h.mouth.y + 0.001))
		len *= lerpf(0.45, 1.0, rim) * lerpf(0.30, 1.0, trim) * r.randf_range(0.82, 1.14)
		var tuft: Vector3 = tufts[(int(floor(p.x * 95.0)) * 7 + int(floor(p.z * 95.0)) * 13 + int(floor(p.y * 95.0)) * 29) % 90]
		# para onde o fio penteia, já no plano da pele
		var dir := Vector3(0, -1.0, -0.35)
		var lift := lerpf(up * lerpf(0.12, 0.34, trim), up, top)
		match flow:
			"coroa":
				var from := Vector3(h.part * 0.012, 0, h.c.z - 0.030)
				var o2 := Vector3(p.x - from.x, 0, p.z - from.z).normalized()
				dir = dir.lerp(Vector3(o2.x * 0.55 + o2.z * 0.35 * h.part, 0.0, o2.z), top)
			"lado":
				var over := -h.part if p.x * h.part < absf(side_x) else h.part
				dir = dir.lerp(Vector3(over * 0.95, 0.05, 0.10 - 0.35 * back), top)
			"franja_lado":
				var over := -h.part
				dir = Vector3(0, -1.0, 0.25).lerp(Vector3(over * 0.8, 0.0, 0.55 - 1.1 * back), top)
			"tras":
				dir = Vector3(0, -0.45, -1.0).lerp(Vector3(-h.part * 0.12, 0.05, -1.0), top)
			"topete":
				var front := smoothstep(0.005, 0.060, p.z - h.c.z)
				dir = dir.lerp(Vector3(-h.part * 0.40, 0.10, lerpf(-0.9, -0.55, front)), top)
				lift = lerpf(lift, minf(1.0, up + 0.35 * front), top)
				len *= 1.0 + 0.25 * front * top
			"crista":
				dir = Vector3(-signf(p.x) * 0.5, 0.4, -0.35)
				lift = 0.96
		var tidy := lerpf(0.35, 1.0, maxf(top, trim))
		dir += (tuft * loose * lerpf(0.35, 0.6, top) + Vector3(r.randfn(), r.randfn() * 0.6, r.randfn()) * (0.10 + loose * 0.35)) * tidy
		dir = (dir - n * dir.dot(n)).normalized()
		var rows := 3 if len < 0.012 else (5 if len < 0.045 else 7)
		var lay := r.randf()
		var pts := PackedVector3Array()
		var outs := PackedVector3Array()
		var at := p - n * 0.0012
		pts.append(at)
		outs.append(n)
		var step := len / (rows - 1)
		var go := (dir * (1.0 - lift) + n * lift).normalized()
		for k in range(1, rows):
			var t := float(k) / (rows - 1)
			at += go * step
			var m := (at - h.c).normalized()
			if len > 0.010:
				at = h.push(at, 0.0015 + vol * lay * minf(1.0, t * 2.0) * lerpf(0.55, 1.0, top), true)
				# o peso e o pente deitam o fio depois que ele sai da raiz
				var lay_down := dir - m * dir.dot(m)
				go = go.lerp((lay_down.normalized() + Vector3(0, -0.25 * t, 0)).normalized(), 0.42 if flow != "crista" else 0.04).normalized()
			if wave > 0.0:
				at += m.cross(go) * wave * 0.5 * sin(t * 6.0 + p.x * 40.0)
			pts.append(at)
			outs.append(m)
		var c: Array = _tone(h, fx, lk, J, p)
		if cut > 0.5:
			c = [lk["hair"], lk["hair"]]
		var tile: int = [0, 1, 2, 3][r.randi_range(0, 3)] if rim > 0.5 else [3, 4, 5][r.randi_range(0, 2)]
		var dark := lerpf(0.42, 0.80, lay)
		o.strip(pts, outs, float(g["larg"]) * r.randf_range(0.65, 1.15) * lerpf(0.55, 1.0, minf(rim, 0.4 + trim)), r.randf_range(-0.5, 0.5), tile, c[0], c[1], dark, minf(1.0, dark + 0.35), 0.0, r.randf(), bones, ws, h.eye.y)
		if d < 0.014 and cut < 0.5:
			_under(o, h, pts, outs, 3, clampf(len * 0.75, 0.005, 0.020), 0.0032, 0.0021, c, dark, bones, ws)
		if r.randf() < (0.03 + 0.10 * loose) * top:
			_stray(o, h, pts, outs, c, bones, ws)


## Raiz cheia: mechas finas e curtas em volta da principal, no mesmo rumo. Sem elas a linha do cabelo acaba num
## degrau e a risca aparece como dentes de pente. `frac` = parte do comprimento, `far` = distância em metros.
static func _under(o: Strips, h: Head, pts: PackedVector3Array, outs: PackedVector3Array, many: int, reach: float, far: float, w: float, c: Array, dark: float, bones: PackedInt32Array, ws: PackedFloat32Array) -> void:
	var r := h.rng
	var n := outs[0]
	var x := n.cross(Vector3(0.3, 1.0, 0.2)).normalized()
	var y := x.cross(n)
	for i in many:
		var off := (x * r.randfn() + y * r.randfn()) * far * 0.6
		off = off.limit_length(far * 1.4)
		var want := reach * r.randf_range(0.6, 1.15)
		var a := PackedVector3Array([h.push(pts[0] + off, -0.0012, true)])
		var oo := PackedVector3Array([n])
		var run := 0.0
		var sway := (x * r.randfn() + y * r.randfn()) * 0.10
		for k in range(1, pts.size()):
			var step := pts[k] - pts[k - 1]
			var l := step.length()
			var cut := minf(1.0, (want - run) / maxf(l, 0.0001))
			# passos curtos perto da raiz: a mecha curta também precisa curvar
			var parts := 2 if l > 0.008 else 1
			for q in parts:
				a.append(h.push(a[-1] + (step + sway * l) * cut / parts, 0.0008 + 0.0006 * k, true))
				oo.append(outs[k])
			run += l
			if run >= want:
				break
		if a.size() < 3 or h.on_face(a[-1]):
			continue
		o.strip(a, oo, w * r.randf_range(0.7, 1.3), r.randf_range(-0.3, 0.3), [1, 3, 3, 4][r.randi_range(0, 3)], c[0], c[1], dark, minf(1.0, dark + 0.2), 0.02, r.randf(), bones, ws, h.eye.y, 0.18)


## Fio solto que foge do penteado: é ele que quebra a silhueta lisa.
static func _stray(o: Strips, h: Head, pts: PackedVector3Array, outs: PackedVector3Array, c: Array, bones: PackedInt32Array, ws: PackedFloat32Array) -> void:
	var a := pts.duplicate()
	var j := Vector3(h.rng.randfn(), h.rng.randfn(), h.rng.randfn()) * 0.06
	for k in range(1, a.size()):
		if h.on_face(a[k]):
			return
		var t := float(k) / (a.size() - 1)
		a[k] += (outs[k] * 0.14 + j) * t * t * clampf(pts[0].distance_to(pts[-1]), 0.02, 0.12)
	o.strip(a, outs, 0.0075, h.rng.randf_range(-1.2, 1.2), 5, c[0], c[1], 0.9, 1.0, 0.0, h.rng.randf(), bones, ws, h.eye.y)


## Queda de um fio-guia: sai da raiz, escorre pelo crânio e desce. `fr` = fio da franja.
static func _guide(h: Head, p: Vector3, n: Vector3, len: float, rows: int, lift: float, pad: float, px: float, fr: bool, loose: float, cling := 0.0) -> PackedVector3Array:
	var r := h.rng
	var side := signf(p.x - px) if absf(p.x - px) > 0.0015 else (1.0 if r.randf() < 0.5 else -1.0)
	var back := smoothstep(0.012, -0.035, p.z - h.c.z)
	var behind := goes_back(h, p)
	var first := Vector3(side * 0.9 * (1.0 - 0.9 * back), 0.15, lerpf(-0.45, -0.8, back))
	if fr:
		first = Vector3(p.x * 4.0, 0.1, 1.0)
	first = (first - n * first.dot(n)).normalized()
	var dir := (first * (1.0 - lift) + n * lift).normalized()
	var step := len / (rows - 1)
	var out := PackedVector3Array([p - n * 0.0015])
	var at := out[0]
	var jit := Vector3(r.randfn(), 0, r.randfn()) * (0.05 + loose * 0.5)
	var run := 0.0
	for k in range(1, rows):
		var m := (at - h.c).normalized()
		var near := (at - h.c).length() < h.radius(m) + pad + 0.010 and m.y > -0.35
		var want := Vector3(0, -1, 0) + jit
		if fr:
			want += Vector3(0, 0, 0.55 * smoothstep(-0.2, 0.7, m.y))
		else:
			var face := smoothstep(0.0, 0.055, at.z - h.c.z) * (1.0 - smoothstep(0.054, 0.072, absf(at.x)))
			want += Vector3(side * (0.55 * maxf(0.0, m.y) * (1.0 - back) + 1.5 * face), 0.35 * face, -0.45 * back * maxf(0.0, m.y) - 0.45 * face)
			# o cabelo se reparte aos poucos entre o peito e as costas antes de chegar no ombro
			want.z += (-0.34 if behind else 0.10) * smoothstep(h.eye.y - 0.05, h.neck_y + 0.02, at.y)
			# abaixo da orelha o peso traz o cabelo para perto do pescoço, até o ombro
			want.x -= signf(at.x) * 0.5 * smoothstep(0.066, 0.092, absf(at.x)) * smoothstep(h.eye.y - 0.03, h.eye.y - 0.09, at.y)
		if near:
			want -= m * minf(0.0, want.dot(m))
		want = want.normalized()
		dir = dir.lerp(want, clampf(0.16 + run * 9.0, 0.16, 0.62)).normalized()
		at += dir * step
		if cling > 0.0 and not fr:
			# o peso deita o fio no crânio: sem isto ele sai reto da risca e vira um capacete
			var d := at - h.c
			var l := d.length()
			var u := d / l
			var gap := l - h.radius(u) - pad - lift * 0.034 * smoothstep(0.0, 0.03, run)
			if gap > 0.0 and gap < 0.05:
				at -= u * gap * cling * 0.8 * smoothstep(-0.62, -0.30, u.y)
		at = h.push(at, pad, behind)
		if not fr and at.z > h.c.z + 0.035 and at.y < h.eye.y + 0.050 and absf(at.x) < 0.064:
			at.x = side * lerpf(absf(at.x), 0.067, 0.5)       # nada cai na frente dos olhos
		out.append(at)
		run += step
	return out


## Da metade de trás da cabeça o cabelo cai nas costas; da frente, no peito.
static func goes_back(h: Head, p: Vector3) -> bool:
	return p.z < h.c.z + 0.022


## Na beirada da testa e na risca o fio nasce deitado; o volume só aparece mais para dentro.
static func _flat(h: Head, p: Vector3, px: float, rim: float) -> float:
	var top := smoothstep(0.045, 0.075, p.y - h.eye.y) * smoothstep(-0.04, 0.0, p.z - h.c.z)
	return lerpf(0.25, 1.0, smoothstep(0.0, 0.035, rim)) * lerpf(1.0, lerpf(0.2, 1.0, smoothstep(0.0, 0.035, absf(p.x - px))), top)


static func _falling(o: Strips, h: Head, g: Dictionary, fx: Dictionary, lk: Dictionary, J: Dictionary, rs: Array) -> void:
	var r := h.rng
	var comp := float(fx["comp"])
	var len := float(g["comp"]) * (1.0 + comp * (0.72 if comp < 0.0 else 0.85))
	var vol := maxf(0.002, float(g["vol"]) + 0.020 * float(fx["volume"]))
	var lift := clampf(float(g["sobe"]) + 0.20 * float(fx["volume"]) + 0.12 * float(fx["topo"]), 0.05, 0.95)
	var layered := float(g.get("camadas", 0.1))
	var wave := float(g.get("onda", 0.0))
	var curl := float(g.get("cacho", 0.0))
	var loose := float(g.get("solto", 0.0)) + 0.22 * maxf(0.0, float(fx["frizz"]))
	var px := float(g.get("risca", 0.0)) * h.part + 0.012 * float(fx["lado"])
	var cut := h.mouth.y + float(g["corte"]) - 0.11 * maxf(0.0, comp) if g.has("corte") else -9.0
	if g.has("corte") and comp < 0.0:
		cut += 0.05 * -comp
	var fringe := float(g.get("franja", 0.0)) > 0.0
	var where := str(g.get("so", ""))
	var rows := clampi(int(len / 0.016) + 3, 6, 26)
	var bones := PackedInt32Array([Bn.CABECA, 0, 0, 0])
	var ws := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	var keep: Array = []
	for q: Array in rs:
		if Hair.shaved(q[0], J, fx) > 0.5:
			_fuzz(o, h, q, lk, bones, ws)
		elif _only(q[0], h, where):
			keep.append(q)
	# guias
	var ng := mini(keep.size(), 230 if curl <= 0.0 else 150)
	var gp: Array = []
	var gf: Array = []
	var root := PackedVector3Array()
	for i in ng:
		var q: Array = keep[i]
		var p: Vector3 = q[0]
		var fr := fringe and p.z > h.c.z + 0.030 and absf(p.x) < 0.058
		var l := 0.115 if fr else len
		gp.append(_guide(h, p, q[1], l, rows, lift * (_flat(h, p, px, float(q[2])) if curl <= 0.0 else 1.0), 0.003, px, fr, loose, 1.0 if curl <= 0.0 else 0.0))
		gf.append(fr)
		root.append(p)
	if ng == 0:
		return
	for q: Array in keep:
		var p: Vector3 = q[0]
		var n: Vector3 = q[1]
		var rim := smoothstep(0.0, 0.010, float(q[2]))
		if rim < 0.5 and r.randf() > 0.5 + rim:
			continue
		var fr := fringe and p.z > h.c.z + 0.030 and absf(p.x) < 0.058
		# guia mais próxima do mesmo lado da risca; uma segunda guia tira o ar de pente
		var b1 := -1
		var b2 := -1
		var d1 := 9.0
		var d2 := 9.0
		for i in ng:
			if gf[i] != fr or not fr and (root[i].x - px) * (p.x - px) < 0.0 and p.z > h.c.z - 0.05:
				continue
			var dd := root[i].distance_squared_to(p)
			if dd < d1:
				d2 = d1
				b2 = b1
				d1 = dd
				b1 = i
			elif dd < d2:
				d2 = dd
				b2 = i
		if b1 < 0:
			continue
		var ga: PackedVector3Array = gp[b1]
		var gb: PackedVector3Array = gp[b2] if b2 >= 0 else ga
		var mixk := clampf(d1 / maxf(d1 + d2, 1e-9), 0.0, 0.5)
		if goes_back(h, root[b1]) != goes_back(h, root[maxi(b2, 0)]) or ga[-1].distance_to(gb[-1]) > 0.075 or ga[rows >> 1].distance_to(gb[rows >> 1]) > 0.06:
			mixk = 0.0                     # guias de lados diferentes: a média passaria no meio do rosto
		var lay := r.randf()
		var off := p - ga[0].lerp(gb[0], mixk)
		var tuck := r.randf_range(0.35, 0.75)
		var part := 1.0 - layered * pow(r.randf(), 0.8) * (1.0 - 0.35 * lay)
		var behind := goes_back(h, root[b1])
		var puff := vol * (_flat(h, p, px, float(q[2])) if curl <= 0.0 else 1.0)
		var pts := PackedVector3Array()
		var outs := PackedVector3Array()
		var stop := h.eye.y + r.randf_range(0.010, 0.019) if fr else cut + r.randf_range(-0.006, 0.006) - layered * 0.02 * r.randf()
		if not fr and g.has("bico"):
			stop -= float(g["bico"]) * smoothstep(-0.05, 0.06, p.z - h.c.z)
		var bend := Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.004 * (0.4 + loose * 3.0)
		for k in rows:
			var t := float(k) / (rows - 1)
			var s := t * part * (rows - 1)
			var i0 := mini(int(s), rows - 2)
			var a := ga[i0].lerp(ga[i0 + 1], s - i0)
			var b := gb[i0].lerp(gb[i0 + 1], s - i0)
			var at := a.lerp(b, mixk) + off * lerpf(1.0, 1.0 - tuck, smoothstep(0.0, 0.7, t)) + bend * t
			var m := (at - h.c)
			if at.y < h.eye.y - 0.06:
				m.y *= 0.25
			m = m.normalized()
			at += m * puff * lay * smoothstep(0.0, 0.18, t)
			if wave > 0.0:
				var ph := (at.y - h.eye.y) * 52.0 + b1 * 0.7
				at += (m * sin(ph) + m.cross(Vector3.UP) * cos(ph) * 0.8) * wave * smoothstep(0.10, 0.5, t)
			at = h.push(at, 0.003 + 0.4 * puff * lay, behind)
			if not fr and h.on_face(at):
				pts.clear()
				break
			if at.y < stop and k > 0:
				var prev := pts[-1]
				at = prev.lerp(at, clampf((prev.y - stop) / maxf(prev.y - at.y, 0.0001), 0.02, 1.0))
				pts.append(at)
				outs.append(m)
				break
			pts.append(at)
			outs.append(m)
		if pts.size() < 3:
			continue
		var turn := float(g.get("vira", 0.0))
		if turn != 0.0 and not fr:
			var last := pts.size() - 1
			for k in range(1, last + 1):
				var e := smoothstep(0.62, 1.0, float(k) / last)
				var flat := Vector3(outs[k].x, 0, outs[k].z).normalized()
				pts[k] += flat * turn * e * e
		var c: Array = _tone(h, fx, lk, J, p)
		# no fio claro a sombra entre as mechas é rala: escura demais, vira sulco de pente
		var pale := smoothstep(0.35, 0.75, (c[0] as Color).get_luminance())
		var dark := lerpf(lerpf(0.36, 0.72, pale), lerpf(0.78, 0.86, pale), lay)
		if curl > 0.0:
			_ringlet(o, h, pts, outs, curl * (1.0 + 0.3 * float(fx["volume"])) * r.randf_range(0.75, 1.2), float(g["larg"]), c, dark, bones, ws)
			continue
		var rim2 := smoothstep(0.0, 0.016, float(q[2]))
		var tile: int = [0, 1, 2, 3][r.randi_range(0, 3)] if rim2 > 0.7 else [3, 4][r.randi_range(0, 1)]
		if lay > 0.86:
			tile = [3, 4][r.randi_range(0, 1)]
		var split := absf(p.x - px) if p.z > h.c.z - 0.05 and p.y > h.eye.y + 0.045 else 1.0
		if split < 0.026 or float(q[2]) < 0.014:
			_under(o, h, pts, outs, 5 if split < 0.012 else 4, 0.034 if split < 0.026 else 0.024, 0.0050, 0.0024 if split < 0.026 else 0.0015, c, dark, bones, ws)
		o.strip(pts, outs, float(g["larg"]) * r.randf_range(0.75, 1.3) * lerpf(0.4, 1.0, rim2), r.randf_range(-0.45, 0.45), tile, c[0], c[1], dark, minf(1.0, dark + 0.30), 0.02 if rim2 < 0.7 else 0.0, r.randf(), bones, ws, h.eye.y, 0.35)
		if r.randf() < 0.045 + 0.2 * loose:
			_stray(o, h, pts, outs, c, bones, ws)


## Cacho: duas fitas enroladas na mesma linha, com os fios correndo ao longo da espiral.
static func _ringlet(o: Strips, h: Head, line: PackedVector3Array, outs: PackedVector3Array, amp: float, w: float, c: Array, dark: float, bones: PackedInt32Array, ws: PackedFloat32Array) -> void:
	var r := h.rng
	var tot := 0.0
	for k in range(1, line.size()):
		tot += line[k].distance_to(line[k - 1])
	var pitch := amp * r.randf_range(3.6, 5.6)
	var n := clampi(int(tot / pitch * 7.0), 8, 90)
	var wob := r.randf_range(3.0, 7.0)
	var ph := r.randf() * TAU
	var sgn := 1.0 if r.randf() < 0.5 else -1.0
	for ply in 4:
		var pts := PackedVector3Array()
		var oo := PackedVector3Array()
		for i in n:
			var t := float(i) / (n - 1)
			var s := t * (line.size() - 1)
			var i0 := mini(int(s), line.size() - 2)
			var at := line[i0].lerp(line[i0 + 1], s - i0)
			var d := (line[i0 + 1] - line[i0]).normalized()
			var x := d.cross(outs[i0]).normalized()
			var y := x.cross(d)
			var a := ph + sgn * t * tot / pitch * TAU + ply * 0.42 + 0.7 * sin(t * wob + ph)
			var g: float = amp * [1.0, 0.80, 1.16, 0.92][ply] * smoothstep(0.0, 0.12, t) * (1.0 - 0.30 * t) * (1.0 + 0.30 * sin(t * wob * 1.7 + ph * 2.0))
			var out := x * cos(a) + y * sin(a)
			pts.append(at + out * g)
			oo.append((out * 0.65 + outs[i0] * 0.8).normalized())
		o.strip(pts, oo, w * r.randf_range(0.36, 0.54), r.randf_range(-0.25, 0.25), [1, 3, 4][r.randi_range(0, 2)], c[0], c[1], dark, minf(1.0, dark + 0.30), 0.0, r.randf(), bones, ws, h.eye.y, 0.55)


static func _fuzz(o: Strips, h: Head, q: Array, lk: Dictionary, bones: PackedInt32Array, ws: PackedFloat32Array) -> void:
	var r := h.rng
	var n: Vector3 = q[1]
	var p: Vector3 = q[0]
	for i in 4:
		var d := Vector3(r.randfn() * 0.3, -1, -0.3 + r.randfn() * 0.3)
		d = ((d - n * d.dot(n)).normalized() * 0.55 + n * 0.6).normalized()
		var at := p + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.003
		o.strip(PackedVector3Array([at - n * 0.001, at + d * 0.0018, at + d * 0.0038]), PackedVector3Array([n, n, n]), 0.0026, r.randf_range(-0.5, 0.5), 2, lk["hair"], lk["hair"], 0.7, 0.9, 0.0, r.randf(), bones, ws, h.eye.y)


## Crespo em volume: mechinhas saindo para todo lado, com o contorno definido pela forma do corte.
static func _afro(o: Strips, h: Head, g: Dictionary, fx: Dictionary, lk: Dictionary, J: Dictionary, rs: Array) -> void:
	var r := h.rng
	var size := float(g["raio"]) * (1.0 + 0.5 * float(fx["volume"]) + 0.5 * float(fx["comp"]))
	var spring := float(g.get("mola", 0.0))
	var bones := PackedInt32Array([Bn.CABECA, 0, 0, 0])
	var ws := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	for q: Array in rs:
		var p: Vector3 = q[0]
		var n: Vector3 = q[1]
		if Hair.shaved(p, J, fx) > 0.5:
			_fuzz(o, h, q, lk, bones, ws)
			continue
		var m := (p - h.c).normalized()
		var rim := smoothstep(0.0, 0.020, float(q[2]))
		var top := smoothstep(0.0, 0.8, m.y)
		var len := size * lerpf(0.72, 1.05 + 0.4 * float(fx["topo"]), top) * lerpf(0.30, 1.0, rim)
		if float(g.get("quadrado", 0.0)) > 0.0:
			# topo reto: o fio vai até o plano do corte
			var up := (m * 0.35 + Vector3.UP).normalized()
			len = clampf((h.c.y + h.radius(Vector3.UP) + size - p.y) / up.y, 0.006, size * 1.9) if m.y > 0.30 else size * 0.20
			if m.y > 0.30:
				_coil(o, h, p, up, len, float(g["larg"]), _tone(h, fx, lk, J, p), bones, ws)
				continue
		var c: Array = _tone(h, fx, lk, J, p)
		if spring > 0.0:
			var d := (n * 0.45 + m * 0.75 + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.24).normalized()
			var pts := PackedVector3Array()
			var outs := PackedVector3Array()
			var at := p - n * 0.001
			len *= r.randf_range(0.55, 1.0)
			for k in 6:
				pts.append(at)
				outs.append((m * 0.85 + d * 0.3).normalized())
				at += d * len / 5.0 + Vector3.DOWN * 0.0012 * k * len / 0.05
			_ringlet(o, h, pts, outs, spring * r.randf_range(0.8, 1.2), float(g["larg"]), c, 0.30 + 0.25 * r.randf(), bones, ws)
			continue
		_coil(o, h, p, (n * 0.35 + m * 0.65).normalized(), len, float(g["larg"]), c, bones, ws)


## Uma molinha de cabelo crespo perto da superfície do volume: `out` é para fora, `len` a altura do volume aqui.
static func _coil(o: Strips, h: Head, p: Vector3, out: Vector3, len: float, w: float, c: Array, bones: PackedInt32Array, ws: PackedFloat32Array) -> void:
	var r := h.rng
	var deep := (pow(r.randf(), 0.42) if r.randf() < 0.72 else r.randf()) if len > 0.012 else r.randf_range(0.0, 0.5)
	var spin := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
	var side := out.cross(spin).normalized()
	var d := (side + out * r.randf_range(-0.1, 0.9)).normalized()
	var turn := d.cross(out if r.randf() < 0.5 else spin).normalized()
	var size := clampf(len * 0.55, 0.0055, 0.017) * r.randf_range(0.7, 1.25)
	var at := p + out * maxf(len * deep - size * 0.35, -0.0005)
	var pts := PackedVector3Array()
	var outs := PackedVector3Array()
	var bend := r.randf_range(1.2, 3.6)
	for k in 6:
		var a := k / 5.0 * bend
		pts.append(at)
		outs.append((out * 0.9 + d * 0.2).normalized())
		at += (d * cos(a) + turn * sin(a) + out * 0.25).normalized() * size * 0.28
	var lit := lerpf(0.22, 1.0, pow(deep, 2.2)) if len > 0.012 else r.randf_range(0.6, 1.0)
	o.strip(pts, outs, w * r.randf_range(0.7, 1.3), r.randf() * PI, 6, c[0], c[1], lit * 0.85, lit, 0.25, r.randf(), bones, ws, h.eye.y, 0.8)


# ------------------------------------------------------------------ preso

static func tie_of(h: Head, s: Object, fx: Dictionary) -> Array:
	## [ponto do elástico, direção de saída, dois lados?]
	var a := str(fx["gen"]).split(":")
	var up: float = s.r.y
	var bk: float = s.r.z
	match a[0]:
		"rabo", "tranca", "presas":
			match a[1] if a.size() > 1 else "alto":
				"alto": return [h.c + Vector3(0, up * 0.74, -bk * 0.72 - 0.006), Vector3(0, 0.45, -0.9).normalized(), false]
				"lado": return [h.c + Vector3(s.r.x * 0.78, -0.028, -bk * 0.55), Vector3(0.6, -0.1, -0.5).normalized(), false]
				"meio": return [h.c + Vector3(0, 0.010, -bk - 0.003), Vector3(0, 0.05, -1.0).normalized(), false]
			return [h.c + Vector3(0, -0.040, -bk - 0.004), Vector3(0, -0.25, -0.95).normalized(), false]
		"chiquinha": return [h.c + Vector3(s.r.x + 0.002, 0.018, -bk * 0.38), Vector3(0.9, 0.25, -0.35).normalized(), true]
		"puffs": return [h.c + Vector3(s.r.x * 0.70, up * 0.72, -0.012), Vector3(0.72, 0.68, -0.08).normalized(), true]
		"abacaxi":
			return [h.c + Vector3(0, up + 0.002, 0.008), Vector3.UP, false]
		"coque":
			match a[1]:
				"alto": return [h.c + Vector3(0, up + 0.004, -0.018), Vector3.UP, false]
				"samurai": return [h.c + Vector3(0, up * 0.72, -bk * 0.72), Vector3(0, 0.6, -0.7).normalized(), false]
				"dois": return [h.c + Vector3(s.r.x * 0.72, up * 0.78, -0.012), Vector3(0.6, 0.7, 0).normalized(), true]
			return [h.c + Vector3(0, -0.042, -bk - 0.004), Vector3(0, -0.2, -0.95).normalized(), false]
	return [h.c + Vector3(0, -0.030, -bk - 0.004), Vector3(0, -0.2, -0.95).normalized(), false]


static func _pulled(o: Strips, h: Head, g: Dictionary, fx: Dictionary, lk: Dictionary, J: Dictionary, rs: Array) -> void:
	var r := h.rng
	var s: Object = h.s
	var tie := tie_of(h, s, fx)
	var bones := PackedInt32Array([Bn.CABECA, 0, 0, 0])
	var ws := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	var puff := maxf(0.0, float(g.get("vol", 0.0)) + 0.010 * float(fx["volume"]))
	var rows_x: Array = []             # tranças rentes: o fio vai da raiz até a trança mais próxima
	if str(g["modo"]) == "rente":
		puff = 0.0
		if str(fx["gen"]) == "boxeadora":
			rows_x = [-0.030, 0.030]
		else:
			for k in 9:
				rows_x.append((k - 4) / 4.0 * s.r.x * 0.93)
	const ROWS := 9
	for q: Array in rs:
		var p: Vector3 = q[0]
		if Hair.shaved(p, J, fx) > 0.5:
			_fuzz(o, h, q, lk, bones, ws)
			continue
		var goal: Vector3 = tie[0]
		if tie[2] and p.x < 0.0:
			goal.x = -goal.x
		if not rows_x.is_empty():
			var e: Vector3 = (p - h.c) / s.r
			var turn := atan2(e.y, e.z)
			if turn < -PI * 0.5:
				turn += TAU
			turn = clampf(turn, 0.62, PI + 0.20) + 0.40
			var near := 9.0
			for x0: float in rows_x:
				var x := clampf(x0 / s.r.x, -0.96, 0.96)
				if rows_x.size() == 2:
					x += 0.072 * signf(x0) * (turn - 0.62) / (PI - 0.20)
				if absf(e.x - x) < near:
					near = absf(e.x - x)
					var ring := sqrt(maxf(0.05, 1.0 - x * x))
					goal = h.c + Vector3(x * s.r.x, sin(turn) * ring * s.r.y, cos(turn) * ring * s.r.z) * 1.004
		var rim := smoothstep(0.0, 0.010, float(q[2]))
		if rim < 0.5 and r.randf() > 0.55 + rim:
			continue
		# junto da orelha o fio é penugem: puxado daqui ele daria a volta nela
		if absf(p.x) > h.ear.x - 0.024 and absf(p.z - h.ear.z) < h.ear_r.x + 0.010 and p.y < h.ear.y + h.ear_r.y * 0.6:
			continue
		var a := (p - h.c).normalized()
		var b := (goal - h.c).normalized()
		var ang := a.angle_to(b)
		# da testa até a nuca o caminho mais curto passaria pelo rosto ou por dentro: sobe pelo lado da cabeça
		var mid := a.slerp(b, 0.5) if ang < 3.0 else Vector3(a.x, 0.6, 0.0).normalized()
		var hop := Vector3(a.x * 1.05 + b.x * 0.2, maxf(0.20 if a.z > -0.35 else -0.6, 0.5 * (a.y + b.y) + 0.20), (a.z + b.z) * 0.5).normalized()
		mid = mid.lerp(hop, smoothstep(0.7, 1.5, ang)).normalized()
		var above := p.z > h.ear.z - 0.006 or p.y > h.ear.y
		var lay := r.randf()
		var pts := PackedVector3Array()
		var outs := PackedVector3Array()
		var reach := 1.0 if r.randf() < 0.8 else r.randf_range(0.45, 0.9)
		var spread := Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.0035
		for k in ROWS:
			var t := float(k) / (ROWS - 1) * reach
			var m := a.slerp(mid, t).slerp(mid.slerp(b, t), t) if ang > 0.01 else a
			var rad := h.radius(m) + 0.0012 + puff * lay * sin(PI * minf(t * 1.1, 1.0)) + 0.0035 * lay
			var at := h.c + m * rad
			at = h.around_ear(at.lerp(goal + spread, smoothstep(0.82, 1.0, t)), above)
			if k == 0:
				at = p - (q[1] as Vector3) * 0.0012
			elif h.on_face(at):
				break
			pts.append(at)
			outs.append(m)
		if pts.size() < 3 or _kinked(pts):
			continue
		var c: Array = _tone(h, fx, lk, J, p)
		var dark := lerpf(0.45, 0.85, lay)
		o.strip(pts, outs, float(g["larg"]) * r.randf_range(0.8, 1.25), r.randf_range(-0.22, 0.22), [0, 1, 2, 2][r.randi_range(0, 3)] if rim > 0.5 else 3, c[0], c[1], dark, minf(dark + 0.1, 0.8), 0.0, r.randf(), bones, ws, h.eye.y, 0.9)
		if float(q[2]) < 0.012:
			_under(o, h, pts, outs, 2, 0.022, 0.0036, 0.0020, c, dark, bones, ws)
		if r.randf() < 0.05 + 0.2 * maxf(0.0, float(fx["frizz"])):
			_stray(o, h, pts, outs, c, bones, ws)


## Fio que dobra em quina não é cabelo: acontece com raiz da nuca que daria a volta na orelha.
static func _kinked(pts: PackedVector3Array) -> bool:
	for i in range(1, pts.size() - 1):
		var a := pts[i] - pts[i - 1]
		var b := pts[i + 1] - pts[i]
		if a.length() > 0.004 and b.length() > 0.004 and a.angle_to(b) > 1.05:
			return true
	return false


## O que sai do elástico: rabo liso ou cacheado, coque enrolado, puff.
static func tail(o: Strips, h: Head, fx: Dictionary, lk: Dictionary, J: Dictionary) -> bool:
	var a := str(fx["gen"]).split(":")
	if not a[0] in ["rabo", "chiquinha", "coque", "abacaxi", "puffs"] or a[0] == "chiquinha" and a.size() > 1:
		return false
	var s: Object = h.s
	var r := h.rng
	var tie := tie_of(h, s, fx)
	var scale := 1.0 + float(fx["comp"]) * 0.6
	var fat := 1.0 + float(fx["volume"]) * 0.35
	var bones := PackedInt32Array([Bn.CABECA, 0, 0, 0])
	var ws := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	for sd: float in ([1.0, -1.0] if tie[2] else [1.0]):
		var at: Vector3 = tie[0]
		var dir: Vector3 = tie[1]
		if tie[2]:
			at.x *= sd
			dir.x *= sd
		match a[0]:
			"rabo", "chiquinha":
				var len := (float(a[2]) if a.size() > 2 else 0.26) * scale
				var fatr := (0.022 if a[0] == "rabo" else 0.017) * fat
				var curly := a.size() > 3
				var x := dir.cross(Vector3.UP).normalized()
				var y := x.cross(dir)
				for i in (330 if not curly else 90) if a[0] == "rabo" else 210:
					var ang := r.randf() * TAU
					var rad := sqrt(r.randf())
					var off := x * cos(ang) + y * sin(ang)
					var rows := clampi(int(len / 0.022) + 3, 7, 20)
					var l := len * r.randf_range(0.72, 1.04)
					var pt := at + off * 0.0045 * rad
					var go := (dir + off * 0.40 * rad).normalized()
					var pts := PackedVector3Array()
					var outs := PackedVector3Array()
					var step := l / (rows - 1)
					var sway := Vector3(r.randfn(), 0, r.randfn()) * 0.05
					for k in rows:
						var t := float(k) / (rows - 1)
						pts.append(pt + off * rad * fatr * sin(PI * minf(1.0, t * 1.05 + 0.02)) * 0.95)
						outs.append((off + dir * 0.1).normalized())
						go = go.lerp((Vector3.DOWN + sway).normalized(), clampf(0.10 + t * 0.9, 0.0, 0.55)).normalized()
						pt = h.push(pt + go * step, 0.012, true)
					var c: Array = _tone(h, fx, lk, J, at)
					var dark := lerpf(0.35, 0.85, rad)
					if curly:
						_ringlet(o, h, pts, outs, 0.0085, 0.0075, c, dark, bones, ws)
					else:
						o.strip(pts, outs, 0.0088 * r.randf_range(0.8, 1.25), r.randf_range(-0.6, 0.6), [0, 1, 2, 3][r.randi_range(0, 3)] if rad < 0.9 else 4, c[0], c[1], dark, minf(1.0, dark + 0.2), 0.0, r.randf(), bones, ws, h.eye.y)
			"coque":
				var br: float = {"alto": 0.036, "samurai": 0.025, "dois": 0.026}.get(a[1], 0.035) * fat
				var up := dir
				var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.UP).normalized()
				var y := up.cross(x)
				var mid := at + up * br * 0.55
				for i in 420:
					var pts := PackedVector3Array()
					var outs := PackedVector3Array()
					var ph := r.randf() * TAU
					var lay := r.randf()
					var lat0 := r.randf_range(-0.9, 0.9)
					var lat1 := clampf(lat0 + r.randf_range(-0.25, 0.65), -1.0, 1.25)
					var rr := br * (0.86 + 0.16 * lay)
					var groove := 0.055 * sin(ph * 3.0 + lat0 * 7.0)
					for k in 11:
						var t := k / 10.0
						var w := ph + t * 2.7
						var lat := lerpf(lat0, lat1, t)
						var n := (x * cos(w) + y * sin(w)) * cos(lat) + up * sin(lat) * 0.80
						pts.append(mid + n * rr * (1.0 + groove + 0.05 * sin(w * 3.0 - lat * 6.0)))
						outs.append(n.normalized())
					var c: Array = _tone(h, fx, lk, J, at)
					var dark := lerpf(0.40, 0.88, lay)
					o.strip(pts, outs, 0.0085 * r.randf_range(0.8, 1.2), r.randf_range(-0.35, 0.35), [0, 1, 2, 3][r.randi_range(0, 3)], c[0], c[1], dark, dark, 0.0, r.randf(), bones, ws, h.eye.y, 0.9)
				for i in 26:
					var ang := r.randf() * TAU
					var n := (x * cos(ang) + y * sin(ang) + up * r.randf_range(-0.3, 0.9)).normalized()
					var tg := (x * -sin(ang) + y * cos(ang) + up * r.randf_range(-0.3, 0.7)).normalized()
					var q0 := mid + n * br * 0.95
					var c: Array = _tone(h, fx, lk, J, at)
					o.strip(PackedVector3Array([q0, q0 + tg * 0.010 + n * 0.004, q0 + tg * 0.019 + n * 0.011, q0 + tg * 0.026 + n * 0.018]), PackedVector3Array([n, n, n, n]), 0.007, r.randf(), 5, c[0], c[1], 0.9, 1.0, 0.0, r.randf(), bones, ws, h.eye.y)
			_:
				var br := (0.060 if a[0] == "abacaxi" else 0.046) * fat * lerpf(1.0, scale, 0.6)
				var mid := at + dir * br * 0.62
				for i in 2600 if a[0] == "abacaxi" else 1700:
					var n := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
					if n.dot(dir) < -0.55:
						n = n.bounce(dir)
					_coil(o, h, mid, n, br * r.randf_range(0.92, 1.03), 0.0075, _tone(h, fx, lk, J, at), bones, ws)
	return true


# ------------------------------------------------------------------ rosto

static var _json: Dictionary = {}
static var _lock := Mutex.new()


static func _data() -> Dictionary:
	_lock.lock()
	if _json.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/reality/fios.json"))
		if d is Dictionary:
			_json = d
	_lock.unlock()
	return _json


## Ponto de uma coluna da lâmina do cílio, da raiz (0) até a ponta (4). Os cantos têm uma linha a menos.
static func _lash_at(pos: PackedVector3Array, col: Array, s: float) -> Vector3:
	s *= (col.size() - 1) / 4.0
	var r := mini(int(s), col.size() - 2)
	return pos[int(col[r])].lerp(pos[int(col[r + 1])], s - r)


## Cílios um a um, pela lâmina do MakeHuman: pos e pesos já deformados por esta pessoa.
static func lashes(o: Strips, rng: RandomNumberGenerator, pos: PackedVector3Array, bw: Array, col: Color, size: float) -> void:
	var grid: Dictionary = _data().get("cilios", {})
	for name: String in grid:
		var g: Array = grid[name]
		var upper := name.begins_with("cima")
		var count := 105 if upper else 52
		var tuft := 0.0
		for i in count:
			var u := (i + rng.randf_range(0.1, 0.9)) / count * (g.size() - 1)
			if i % 3 == 0:
				tuft = u + rng.randf_range(0.05, 0.35)
			var a := mini(int(u), g.size() - 2)
			var f := u - a
			var tu := clampf(lerpf(u, tuft, 0.55), 0.0, g.size() - 1.001)
			var ta := int(tu)
			var tf := tu - ta
			var len := size * (0.80 if upper else 0.62) * rng.randf_range(0.62, 1.05)
			var pts := PackedVector3Array()
			var outs := PackedVector3Array()
			var root := pos[int(g[a][0])].lerp(pos[int(g[a + 1][0])], f)
			for k in 5:
				var t := k / 4.0
				var s := t * 4.0 * len
				var p := _lash_at(pos, g[a], s).lerp(_lash_at(pos, g[a + 1], s), f)
				var q := _lash_at(pos, g[ta], s).lerp(_lash_at(pos, g[ta + 1], s), tf)
				p = p.lerp(q, t * t)
				if k == 0:
					p = root
				pts.append(p)
				outs.append(Vector3(0, 0.25 if upper else -0.25, 0.97))
			var near := _near(bw[int(g[a][0])])
			o.strip(pts, outs, 0.00042 if upper else 0.00030, rng.randf_range(-0.4, 0.4), 7, col, col, 1.0, 1.0, 2.0, rng.randf(), near[0], near[1], 0.0, 0.8)


## Sobrancelha fio a fio: as raízes vêm do desenho do MakeHuman (data/reality/fios.json), já deformadas por esta pessoa.
static func brows(o: Strips, rng: RandomNumberGenerator, kind: String, pos: PackedVector3Array, bw: Array, col: Color, thick: float) -> void:
	for q: Array in _data().get(kind, []):
		if rng.randf() > 0.82 + 0.3 * thick:
			continue
		var a := pos[int(q[0])]
		var b := pos[int(q[1])]
		var c := pos[int(q[2])]
		var n := (b - a).cross(c - a).normalized()
		if n.z < 0.0:
			n = -n
		var p := a + (b - a) * float(q[3]) + (c - a) * float(q[4])
		var u := float(q[5])
		var hi := float(q[6])
		p.y += hi * thick * 0.0022
		# em repouso ela arqueia de leve e a cauda desce; reta e baixa no canto do nariz, todo mundo parecia bravo
		p.y += 0.0016 * (1.0 - smoothstep(0.0, 0.30, u)) + 0.0024 * sin(PI * pow(u, 0.8)) - 0.0010 * smoothstep(0.75, 1.0, u)
		if u < 0.14 and rng.randf() > 0.35 + 4.0 * u:
			continue                       # a cabeça da sobrancelha nasce rala, sem começo quadrado
		var side := signf(p.x)
		# no canto do nariz o fio sobe; no meio deita para fora; por cima ele desce e por baixo ele sobe
		var ang := lerpf(1.12, -0.08, smoothstep(0.0, 0.36, u)) - 0.34 * hi * smoothstep(0.05, 0.30, u) - 0.22 * smoothstep(0.55, 1.0, u) + rng.randfn() * 0.10
		var d := Vector3(side * cos(ang), sin(ang), 0.0)
		d = (d - n * d.dot(n)).normalized()
		var len := rng.randf_range(0.0042, 0.0070) * lerpf(1.0, 0.70, smoothstep(0.55, 1.0, u)) * lerpf(0.75, 1.0, smoothstep(0.0, 0.12, u)) * (1.0 + 0.25 * thick)
		var bow := Vector3(side * 0.30, -0.40, 0.0) * len
		var pts := PackedVector3Array()
		for k in 4:
			var t := k / 3.0
			pts.append(p + d * len * t + bow * t * t * 0.5 + n * (0.0003 + 0.0008 * sin(PI * t * 0.8)))
		var v := rng.randf_range(0.75, 1.18)
		var root: Array = _near(bw[int(q[0])])
		var c2 := Color(col.r * v, col.g * v, col.b * v)
		o.strip(pts, PackedVector3Array([n, n, n, n]), rng.randf_range(0.00030, 0.00050), rng.randf_range(-0.3, 0.3), 7, c2, c2, 0.8, 1.0, 1.0, rng.randf(), root[0], root[1], 0.0, 0.9)


## Lista [[osso, peso]] nos dois vetores de quatro que a malha usa.
static func _near(l: Array) -> Array:
	var bones := PackedInt32Array([0, 0, 0, 0])
	var ws := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var tot := 0.0
	for k in mini(l.size(), 4):
		bones[k] = l[k][0]
		ws[k] = l[k][1]
		tot += ws[k]
	for k in 4:
		ws[k] /= maxf(tot, 0.0001)
	return [bones, ws]


## Barba: mechinhas ralas na borda e cheias no meio, descendo pelo maxilar.
static func beard(o: Strips, rng: RandomNumberGenerator, rs: Array, mouth: Vector3, col: Color, growth: float) -> void:
	for q: Array in rs:
		var p: Vector3 = q[0]
		var n: Vector3 = q[1]
		var k0 := float(q[2])
		var rel := p - mouth
		var lip := rel.y > -0.002 and absf(rel.x) < 0.034
		var side := signf(rel.x) if absf(rel.x) > 0.001 else 1.0
		var d := Vector3(side * (0.75 if lip else 0.10) + rng.randfn() * 0.16, -1.0, 0.10 if lip else -0.05)
		d = (d - n * d.dot(n) * 0.85).normalized()
		var len := (minf(growth * 0.9 + 0.0030, 0.0095) if lip else growth * 1.55 + 0.0034) * rng.randf_range(0.65, 1.2) * lerpf(0.55, 1.0, k0)
		var chin := smoothstep(0.012, 0.045, -rel.y) * (1.0 - smoothstep(0.010, 0.045, absf(rel.x)))
		if not lip:
			len *= 1.0 + 0.55 * chin
		var go := (d + n * 0.42).normalized()
		var pts := PackedVector3Array([p - n * 0.0006])
		var outs := PackedVector3Array([n])
		for k in 3:
			pts.append(pts[-1] + go * len / 3.0)
			outs.append((n + Vector3(0, -0.15 * k, 0)).normalized())
			go = go.lerp((Vector3(side * 0.05, -1, 0.05) + n * 0.12).normalized(), 0.35).normalized()
		var v := rng.randf_range(0.80, 1.18)
		var c := Color(col.r * v, col.g * v, col.b * v)
		var thick := k0 > 0.55 and growth > 0.003
		if thick:
			o.strip(pts, outs, rng.randf_range(0.0026, 0.0040), rng.randf_range(-0.7, 0.7), [3, 4, 4][rng.randi_range(0, 2)], c, c.lightened(0.05), 0.45, 0.95, 1.0, rng.randf(), q[3], q[4], 0.0, 0.8)
		else:
			o.strip(pts, outs, rng.randf_range(0.00030, 0.00050), rng.randf_range(-0.7, 0.7), 7, c, c, 0.8, 1.0, 1.0, rng.randf(), q[3], q[4], 0.0, 0.9)


## Fios que escapam de tranças e dreads: sem eles o tubo parece plástico. `lines`: [pontos, raio, cor, solto].
static func escape(o: Strips, h: Head, lines: Array) -> void:
	var r := h.rng
	for q: Array in lines:
		var pts: PackedVector3Array = q[0]
		var rad := float(q[1])
		var c: Color = q[2]
		var loose := float(q[3])
		if pts.size() < 3:
			continue
		var tot := 0.0
		for k in range(1, pts.size()):
			tot += pts[k].distance_to(pts[k - 1])
		for i in clampi(int(tot / (0.0085 if loose > 0.5 else 0.013)), 3, 60):
			var at := r.randf_range(minf(2.5, pts.size() * 0.4), pts.size() - 1.001)
			var k := int(at)
			var p := pts[k].lerp(pts[k + 1], at - k)
			var d := (pts[k + 1] - pts[k]).normalized()
			var x := d.cross(Vector3(r.randfn(), r.randfn(), r.randfn())).normalized()
			var len := r.randf_range(0.010, 0.024) if loose > 0.5 else r.randf_range(0.012, 0.030)
			var a := p + x * rad * 0.80
			var line := PackedVector3Array([a, a + (d * 0.8 + x * 0.35) * len * 0.35, a + (d * 1.5 + x * (0.4 + 0.5 * loose)) * len * 0.45, a + (d * 2.0 + x * (0.1 + 0.9 * loose * r.randf())) * len * 0.5])
			var w := _near(Hair.bones_at(a.y, h.s))
			o.strip(line, PackedVector3Array([x, x, x, x]), 0.0050, r.randf_range(-0.8, 0.8), [3, 4, 5][r.randi_range(0, 2)], c, c.lightened(0.05), 0.9, 1.0, 0.0, r.randf(), w[0], w[1], h.eye.y, 0.4)

