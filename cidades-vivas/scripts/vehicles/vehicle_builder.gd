class_name VehicleBuilder
extends RefCounted
## Monta veículos a partir de data/vehicles.json: carroceria pelo perfil lateral (hatch, sedã,
## SUV, picape, táxi, viatura, ônibus), cabine de vidro com colunas e teto, rodas com pneu e
## calota, faróis, lanternas, para-choques, retrovisores, placa Mercosul, maçanetas e frisos.
## Também moto, bicicleta, skate e lancha. Frente do veículo = +Z (igual às pessoas).
## Rodas ficam em nós separados (para girar); luzes têm materiais próprios (freio, farol, sirene).

const GLASS_COL := Color(0.1, 0.13, 0.17)
static var _glass_cache: Dictionary = {}


static func car_glass(tint := Color(0.16, 0.2, 0.24), alpha := 0.48) -> Material:
	## Vidro de veículo: dá para ver quem vai dentro (com insulfilm leve), reflete o céu.
	var key := "%s|%.2f" % [tint.to_html(), alpha]
	if _glass_cache.has(key):
		return _glass_cache[key]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
	m.roughness = 0.04
	m.metallic = 0.25
	m.metallic_specular = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 1
	_glass_cache[key] = m
	return m


static func _seat(p: Parts, pos: Vector3, h: float, pose: String, role: String, yaw := 0.0) -> void:
	p.seats.append({"p": pos, "h": h, "pose": pose, "papel": role, "yaw": yaw})

class Parts:
	var root: Node3D
	var body: MeshInstance3D
	var wheels: Array = []        # Node3D (giram no eixo X)
	var front_wheels: Array = []  # esterçam
	var brake_mat: StandardMaterial3D
	var head_mat: StandardMaterial3D
	var siren: Array = []         # [MeshInstance3D vermelha, azul]
	var seat_driver := Vector3.ZERO
	var exit_left := Vector3.ZERO
	var wheel_r := 0.31
	var loose := {}               # peças que soltam numa batida: região -> [Node3D]
	## lugares de quem vai dentro: {p: Vector3 (chão do lugar, local), h: altura do assento acima
	## desse chão (0 = em pé), yaw, pose, papel ("motorista", "passageiro", "cobrador"...)}
	var seats: Array = []


static func build(def: Dictionary, color: Color, extra := {}) -> Parts:
	var p := Parts.new()
	p.root = Node3D.new()
	p.root.name = "visual"
	var prof: String = def.get("perfil", def.get("classe", "sedan"))
	if def.get("id", "") in ["taxi", "viatura"]:
		prof = def["id"]
	var b := MeshBatch.new()
	var L := float(def.get("comp", 4.3))
	var W := float(def.get("larg", 1.75))
	var H := float(def.get("alt", 1.45))
	p.brake_mat = StandardMaterial3D.new()
	p.brake_mat.albedo_color = Color(0.45, 0.04, 0.04)
	p.brake_mat.emission_enabled = true
	p.brake_mat.emission = Color(1.0, 0.08, 0.05)
	p.brake_mat.emission_energy_multiplier = 0.3
	p.brake_mat.roughness = 0.2
	p.head_mat = StandardMaterial3D.new()
	p.head_mat.albedo_color = Color(0.85, 0.88, 0.9)
	p.head_mat.emission_enabled = true
	p.head_mat.emission = Color(1.0, 0.93, 0.8)
	p.head_mat.emission_energy_multiplier = 0.0
	p.head_mat.roughness = 0.05
	p.head_mat.metallic = 0.3
	match prof:
		"onibus":
			_bus(p, b, def, color, L, W, H, extra)
		"caminhao":
			_truck(p, b, def, color, L, W, H)
		"moto":
			_moto(p, b, def, color, L, W, H)
		"bicicleta":
			_bike(p, b, color, L)
		"skate":
			_skate(p, b, color, L, W)
		"lancha":
			_boat(p, b, color, L, W, H)
		_:
			_car(p, b, def, prof, color, L, W, H, extra)
	p.body = MeshInstance3D.new()
	p.body.name = "carroceria"
	p.body.mesh = b.commit()
	p.root.add_child(p.body)
	return p


# ------------------------------------------------------------------ carros

static func _profile(prof: String, L: float, H: float) -> Dictionary:
	## Perfis em frações (z ao longo do carro, -0.5 traseira a 0.5 frente; y em fração da altura).
	var d := {}
	match prof:
		"hatch":
			d["low"] = [[-0.5, 0.2], [0.5, 0.2], [0.5, 0.36], [0.485, 0.47], [0.44, 0.53], [0.2, 0.585], [-0.38, 0.6], [-0.49, 0.58], [-0.5, 0.45]]
			d["cab"] = [[0.2, 0.585], [0.0, 1.0], [-0.36, 0.99], [-0.47, 0.6]]
		"suv":
			d["low"] = [[-0.5, 0.24], [0.5, 0.24], [0.5, 0.4], [0.49, 0.52], [0.45, 0.6], [0.24, 0.64], [-0.44, 0.65], [-0.5, 0.62], [-0.5, 0.42]]
			d["cab"] = [[0.24, 0.64], [0.07, 1.0], [-0.44, 1.0], [-0.49, 0.64]]
		"picape":
			d["low"] = [[-0.5, 0.24], [0.5, 0.24], [0.5, 0.4], [0.49, 0.52], [0.45, 0.6], [0.24, 0.64], [-0.5, 0.65], [-0.5, 0.42]]
			d["cab"] = [[0.24, 0.64], [0.08, 1.0], [-0.1, 1.0], [-0.12, 0.64]]
			d["bed"] = [-0.49, -0.13]
		_:
			d["low"] = [[-0.5, 0.2], [0.5, 0.2], [0.5, 0.34], [0.485, 0.45], [0.44, 0.5], [0.2, 0.55], [-0.27, 0.57], [-0.45, 0.55], [-0.5, 0.48], [-0.5, 0.36]]
			d["cab"] = [[0.2, 0.55], [0.02, 1.0], [-0.2, 1.0], [-0.33, 0.57]]
	return d


static func _poly(pts: Array, L: float, H: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in pts:
		out.append(Vector2(float(q[0]) * L, float(q[1]) * H))
	return out


class CarShape:
	## Forma do carro em funções contínuas: planta com cantos arredondados, perfil lateral
	## (capô, porta-malas), caixas de roda recortadas e cabine com caída lateral (tumblehome).
	var L := 4.3
	var W := 1.75
	var H := 1.45
	var low: Array = []
	var cab: Array = []
	var rc := 0.4
	var wr := 0.31
	var arch := 0.38
	var axles: Array[float] = []
	var y_bot0 := 0.29
	var n_top := 4.5
	var n_bot := 9.0
	var ng := 4.0
	var u_cf := 0.2
	var u_cr := -0.33

	static func se(c: float, e: float) -> float:
		return signf(c) * pow(absf(c), e)

	static func poly_top(pts: Array, u: float) -> float:
		var best := -1.0
		var n := pts.size()
		for i in n:
			var a: Array = pts[i]
			var c: Array = pts[(i + 1) % n]
			var ax := float(a[0])
			var cx := float(c[0])
			if absf(cx - ax) < 1e-5:
				continue
			if u < minf(ax, cx) - 1e-6 or u > maxf(ax, cx) + 1e-6:
				continue
			best = maxf(best, lerpf(float(a[1]), float(c[1]), (u - ax) / (cx - ax)))
		return best

	func hw(z: float) -> float:
		var dz := maxf(0.0, absf(z) - (L * 0.5 - rc))
		return W * 0.5 - rc + sqrt(maxf(rc * rc - dz * dz, 0.0))

	func ytop(z: float) -> float:
		return poly_top(low, clampf(z / L, -0.4999, 0.4999)) * H

	func ybot(z: float) -> float:
		var y := y_bot0 + 0.05 * H * smoothstep(L * 0.5 - 0.4, L * 0.5, absf(z))
		for az: float in axles:
			var dz := z - az
			if absf(dz) < arch:
				y = maxf(y, wr + sqrt(arch * arch - dz * dz))
		return minf(y, ytop(z) - 0.06)

	func side_x(z: float, y: float) -> float:
		var yb := ybot(z)
		var yt := ytop(z)
		var hh := maxf((yt - yb) * 0.5, 0.01)
		var r := clampf((y - (yb + yt) * 0.5) / hh, -1.0, 1.0)
		var n := n_top if r >= 0.0 else n_bot
		return hw(z) * pow(maxf(1.0 - pow(absf(r), n), 0.0), 1.0 / n)

	func body_ring(z: float, m: int) -> PackedVector3Array:
		var yb := ybot(z)
		var yt := ytop(z)
		var a := hw(z)
		var yc := (yb + yt) * 0.5
		var hh := (yt - yb) * 0.5
		var out := PackedVector3Array()
		for i in m:
			var t := TAU * i / m
			var s := sin(t)
			var n := n_top if s >= 0.0 else n_bot
			out.append(Vector3(a * se(cos(t), 2.0 / n), yc + hh * se(s, 2.0 / n), z))
		return out

	func cab_top(z: float) -> float:
		return poly_top(cab, clampf(z / L, u_cr, u_cf)) * H

	func yroof(z: float) -> float:
		var u := z / L
		var raw := cab_top(z)
		var sm := 0.0
		for k in 5:
			sm += cab_top(z + (k - 2) * 0.014 * L)
		var w := smoothstep(0.0, 0.05, minf(u - u_cr, u_cf - u))
		return maxf(lerpf(raw, sm / 5.0, w), ytop(z) - 0.03)

	func glass_pt(z: float, t: float) -> Vector3:
		## t = PI na borda de baixo do vidro à esquerda, PI/2 no meio do teto, 0 à direita.
		var y0 := ytop(z) - 0.03
		var y1 := yroof(z)
		var gb := side_x(z, y0) - 0.004
		var gt := gb * 0.8
		var yf := pow(maxf(sin(t), 0.0), 2.0 / ng)
		return Vector3(se(cos(t), 2.0 / ng) * lerpf(gb, gt, yf), y0 + (y1 - y0) * yf, z)


const ROOF_T := 0.694   # ângulo da borda do teto (acima dele é chapa, abaixo é janela)


static func _car(p: Parts, b: MeshBatch, def: Dictionary, prof: String, color: Color, L: float, W: float, H: float, extra: Dictionary) -> void:
	var paint := Mats.car_paint()
	var glass := car_glass(DB.col(def.get("vidro", "#29333d")), float(def.get("vidro_alfa", 0.48)))
	var black := Mats.painted(Color(0.05, 0.05, 0.06), 0.55)
	var chrome := Mats.painted(Color(0.78, 0.79, 0.8), 0.12, 0.95)
	var plastic := Mats.painted(Color(0.1, 0.1, 0.11), 0.65)
	var under := Color(0.07, 0.07, 0.08)
	var base := "sedan" if prof in ["taxi", "viatura"] else prof
	var pr: Dictionary = def["lateral"] if def.has("lateral") else _profile(base, L, H)
	var sh := CarShape.new()
	sh.L = L
	sh.W = W
	sh.H = H
	sh.low = pr["low"]
	sh.cab = pr["cab"]
	sh.rc = minf(0.42, W * 0.24)
	p.wheel_r = float(def.get("roda", 0.31 if base != "suv" and base != "picape" else 0.36))
	sh.wr = p.wheel_r
	sh.arch = p.wheel_r + 0.075
	var ax := float(def.get("eixos", 0.33 if base == "hatch" else 0.32))
	sh.axles = [L * ax, -L * ax] as Array[float]
	sh.y_bot0 = float(sh.low[0][1]) * H
	sh.u_cf = float(sh.cab[0][0])
	sh.u_cr = float(sh.cab[3][0])
	var z_cf := sh.u_cf * L
	var z_cr := sh.u_cr * L
	var z_rf := float(sh.cab[1][0]) * L
	var z_rr := float(sh.cab[2][0]) * L
	# estações ao longo do carro: uniformes + densas nas caixas de roda, pontas e cabine
	var zs: Array[float] = []
	for i in 37:
		zs.append(-L * 0.5 + L * i / 36.0)
	for az: float in sh.axles:
		for f: float in [-1.0, -0.985, -0.94, -0.85, -0.7, -0.5, -0.25, 0.0, 0.25, 0.5, 0.7, 0.85, 0.94, 0.985, 1.0]:
			zs.append(az + f * sh.arch)
	for e: float in [-1.0, 1.0]:
		for f: float in [0.0, 0.01, 0.03, 0.07, 0.13, 0.22, 0.34, 0.5, 0.7, 0.9]:
			zs.append(e * (L * 0.5 - sh.rc * f))
	for z: float in [z_cf, z_cr, z_rf, z_rr, z_cf - 0.03, z_cr + 0.03]:
		zs.append(z)
	zs.sort()
	var st: Array[float] = []
	for z in zs:
		if st.is_empty() or z - st[-1] > 0.006:
			st.append(z)
	# carroceria de baixo (anel fechado por estação; parte de baixo escura)
	var M := 30
	var rings: Array = []
	var cols: Array = []
	for z in st:
		var r := sh.body_ring(z, M)
		rings.append(r)
		var cc := PackedColorArray()
		for i in M:
			cc.append(under if sin(TAU * i / M) < -0.4 else color)
		cols.append(cc)
	b.loft(rings, paint, true, true, color, cols)
	# cabine de vidro, teto pintado e colunas
	var cab_st: Array[float] = []
	for z in st:
		if z >= z_cr - 1e-4 and z <= z_cf + 1e-4:
			cab_st.append(z)
	var G := 17
	var g_rings: Array = []
	for z in cab_st:
		var r := PackedVector3Array()
		for i in G:
			r.append(sh.glass_pt(z, PI - PI * i / (G - 1)))
		g_rings.append(r)
	b.loft(g_rings, glass, false)
	var roof_rings: Array = []
	for z in cab_st:
		if z < z_rr - 0.04 or z > z_rf + 0.015:
			continue
		var r := PackedVector3Array()
		for i in 11:
			var q := sh.glass_pt(z, PI - ROOF_T - (PI - 2.0 * ROOF_T) * i / 10.0)
			r.append(Vector3(q.x * 1.018, q.y + 0.011, q.z))
		roof_rings.append(r)
	b.loft(roof_rings, paint, false, false, color)
	var four_doors := int(def.get("portas", 2 if base in ["hatch", "picape", "cupe"] else 4)) >= 4
	var z_b := lerpf(z_rf, z_rr, float(def.get("coluna_b", 0.42 if four_doors else 0.62)))
	var c_len := {"sedan": 0.42, "suv": 0.16, "hatch": 0.2, "picape": 0.06}
	var z_c := z_rr + float(def.get("coluna_c", c_len.get(base, 0.2))) * (z_rf - z_rr)
	if def.get("painel_traseiro", false):
		z_c = z_b + 0.02         # furgão: atrás do motorista é chapa, sem janela
	for side: float in [-1.0, 1.0]:
		var t0 := PI if side < 0.0 else 0.0
		var t1 := PI - ROOF_T if side < 0.0 else ROOF_T
		# coluna A (acompanha a borda do para-brisa)
		var pa := PackedVector3Array()
		var ra := PackedFloat32Array()
		for k in 9:
			var f := k / 8.0
			pa.append(_out(sh.glass_pt(lerpf(z_cf, z_rf, f), lerpf(t0, t1, f)), 0.012))
			ra.append(0.034)
		b.tube(pa, ra, paint, color, 8)
		# coluna B
		var pb := PackedVector3Array()
		var rb := PackedFloat32Array()
		for k in 7:
			pb.append(_out(sh.glass_pt(z_b, lerpf(t0, t1, k / 6.0)), 0.01))
			rb.append(0.03)
		b.tube(pb, rb, black if four_doors else paint, color, 8)
		# coluna C: chapa larga entre a janela de trás e o vidro traseiro
		var c_rings: Array = []
		for z in cab_st:
			if z > z_c:
				continue
			var r := PackedVector3Array()
			for k in 7:
				r.append(_out(sh.glass_pt(z, lerpf(t0, t1, k / 6.0)), 0.007))
			c_rings.append(r)
		var zc_end := PackedVector3Array()
		for k in 7:
			zc_end.append(_out(sh.glass_pt(z_c, lerpf(t0, t1, k / 6.0)), 0.007))
		c_rings.append(zc_end)
		b.loft(c_rings, paint, false, false, color, [], Vector3(side, 0.35, 0))
		# friso preto na linha da cintura
		var pt := PackedVector3Array()
		var rt := PackedFloat32Array()
		for z in cab_st:
			pt.append(_out(sh.glass_pt(z, t0), 0.004))
			rt.append(0.011)
		b.tube(pt, rt, black, Color.WHITE, 6)
		# portas: vincos e maçanetas na lateral
		var seams: Array[float] = [z_cf + 0.06, z_b]
		if four_doors:
			seams.append(z_c - 0.04)
		for zs_: float in seams:
			var ps := PackedVector3Array()
			var rs := PackedFloat32Array()
			var y0 := sh.ybot(zs_) + 0.05
			var y1 := sh.ytop(zs_) - 0.03
			for k in 6:
				var y := lerpf(y0, y1, k / 5.0)
				ps.append(Vector3(side * (sh.side_x(zs_, y) + 0.001), y, zs_))
				rs.append(0.006)
			b.tube(ps, rs, black, Color.WHITE, 4)
		for hz: float in ([z_b + 0.14, z_c + 0.1] if four_doors else [z_b + 0.14]):
			var hy := sh.ytop(hz) - 0.11
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(side * (sh.side_x(hz, hy) + 0.008), hy, hz)), Vector3(0.025, 0.03, 0.15), 0.01, chrome)
		# retrovisor (peça separada: solta numa raspada de lado)
		var mz := z_cf - 0.06
		var mg := sh.glass_pt(mz, t0)
		var mb := MeshBatch.new()
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(side * (absf(mg.x) + 0.11), mg.y + 0.07, mz)), Vector3(0.13, 0.1, 0.08), 0.03, paint, color)
		mb.box_at(Vector3(side * (absf(mg.x) + 0.04), mg.y + 0.05, mz + 0.01), Vector3(0.08, 0.025, 0.04), black)
		_loose_piece(p, "esquerda" if side > 0.0 else "direita", "retrovisor", mb)
	# para-choques que contornam a frente e a traseira (cor do carro + friso preto)
	for e: float in [1.0, -1.0]:
		var yb_end := sh.ybot(e * (L * 0.5 - 0.02))
		var by := yb_end + 0.07
		var pts := _plan_arc(sh, e, -0.015)
		var rr := PackedFloat32Array()
		var rl := PackedFloat32Array()
		var low_pts := PackedVector3Array()
		for q in pts:
			rr.append(0.075)
			rl.append(0.04)
		var up := PackedVector3Array()
		for q in pts:
			up.append(Vector3(q.x, by, q.y))
			low_pts.append(Vector3(q.x, by - 0.075, q.y + 0.0))
		# para-choque e placa numa peça só (solta numa batida forte de frente ou de trás)
		var bb := MeshBatch.new()
		bb.tube(up, rr, paint, color, 10)
		bb.tube(low_pts, rl, plastic, Color.WHITE, 8)
		# placa Mercosul sobre o para-choque
		var pz := e * (L * 0.5 + 0.05)
		bb.box_at(Vector3(0, by + 0.005, pz), Vector3(0.4, 0.13, 0.012), Mats.painted(Color(0.95, 0.95, 0.95), 0.4))
		bb.box_at(Vector3(0, by + 0.055, pz + e * 0.007), Vector3(0.4, 0.03, 0.004), Mats.painted(Color(0.1, 0.25, 0.6), 0.4))
		_loose_piece(p, "frente" if e > 0.0 else "tras", "para_choque", bb)
	# grade e faróis (no bico inclinado), lanternas atrás
	var f_y := (sh.ytop(L * 0.5 - 0.005) + sh.ytop(L * 0.5 - sh.rc * 0.3)) * 0.5
	var nose_w := W - sh.rc * 2.0
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, f_y - 0.02, L * 0.5 - 0.02)), Vector3(nose_w * 0.75, 0.1, 0.06), 0.03, black)
	for k in 3:
		b.box_at(Vector3(0, f_y - 0.045 + k * 0.025, L * 0.5 + 0.012), Vector3(nose_w * 0.7, 0.008, 0.01), chrome)
	var r_y := sh.ytop(-L * 0.5 + 0.005) - 0.085
	for s: float in [-1.0, 1.0]:
		var fl := MeshInstance3D.new()
		fl.name = "farol"
		var fm := BoxMesh.new()
		fm.size = Vector3(0.3, 0.085, 0.07)
		fl.mesh = fm
		fl.material_override = p.head_mat
		fl.position = Vector3(s * (W * 0.5 - sh.rc * 0.62), f_y, L * 0.5 - sh.rc * 0.12)
		fl.rotation.y = s * 0.32
		p.root.add_child(fl)
		_loose_add(p, "frente", fl)
		var tl := MeshInstance3D.new()
		tl.name = "lanterna"
		var tm := BoxMesh.new()
		tm.size = Vector3(0.32, 0.1, 0.07)
		tl.mesh = tm
		tl.material_override = p.brake_mat
		tl.position = Vector3(s * (W * 0.5 - sh.rc * 0.62), r_y, -L * 0.5 + sh.rc * 0.12)
		tl.rotation.y = -s * 0.32
		p.root.add_child(tl)
		_loose_add(p, "tras", tl)
		b.box_at(Vector3(s * (W * 0.5 - sh.rc * 0.3), f_y - 0.005, L * 0.5 - sh.rc * 0.38), Vector3(0.06, 0.04, 0.08), Mats.emissive(Color(1.0, 0.55, 0.1), 0.6), Color.WHITE, s * 0.9)
	if base == "picape" or def.get("cacamba", false):
		var z0 := -L * 0.5 + 0.06
		var z1 := z_cr - 0.06
		var ytp := sh.ytop((z0 + z1) * 0.5)
		var bw := sh.side_x((z0 + z1) * 0.5, ytp - 0.03)
		b.box_at(Vector3(0, ytp + 0.006, (z0 + z1) * 0.5), Vector3(bw * 2.0 - 0.12, 0.012, z1 - z0), black)
		for s: float in [-1.0, 1.0]:
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (bw - 0.03), ytp + 0.13, (z0 + z1) * 0.5)), Vector3(0.06, 0.26, z1 - z0), 0.025, paint, color)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, ytp + 0.13, z0)), Vector3(bw * 2.0 - 0.02, 0.26, 0.06), 0.025, paint, color)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, ytp + 0.13, z1)), Vector3(bw * 2.0 - 0.02, 0.26, 0.06), 0.025, paint, color)
	var roof_y := sh.yroof((z_rf + z_rr) * 0.5)
	var roof_z := (z_rf + z_rr) * 0.5
	_cabin(p, b, sh, def, z_cf, z_cr, W, H)
	if def.has("pintura"):
		_livery(p, b, sh, def["pintura"], roof_y, roof_z, W, H, L)
	if prof == "taxi":
		_side_band(b, sh, 0.37 * H, 0.41 * H, L * 0.4, Mats.painted(Color(0.75, 0.1, 0.1), 0.35))
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, roof_y + 0.09, roof_z)), Vector3(0.55, 0.16, 0.22), 0.04, Mats.emissive(Color(1.0, 0.95, 0.75), 0.8))
		for zz: float in [0.112, -0.112]:
			var lbl := Label3D.new()
			lbl.text = "TÁXI"
			lbl.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
			lbl.font_size = 48
			lbl.pixel_size = 0.0035
			lbl.modulate = Color(0.1, 0.1, 0.1)
			lbl.outline_size = 0
			lbl.position = Vector3(0, roof_y + 0.09, roof_z + zz)
			lbl.rotation.y = 0.0 if zz > 0 else PI
			p.root.add_child(lbl)
	elif prof == "viatura":
		_side_band(b, sh, 0.3 * H, 0.46 * H, L * 0.42, Mats.painted(Color(0.08, 0.14, 0.32), 0.3, 0.3, 0.6))
		for s: float in [-1.0, 1.0]:
			var tx := Label3D.new()
			tx.text = "POLÍCIA"
			tx.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
			tx.font_size = 64
			tx.pixel_size = 0.004
			tx.modulate = Color(1, 1, 1)
			tx.outline_size = 0
			tx.position = Vector3(s * (sh.side_x(0.0, 0.38 * H) + 0.012), 0.38 * H, -0.1)
			tx.rotation.y = PI * 0.5 * s
			p.root.add_child(tx)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, roof_y + 0.035, roof_z + 0.1)), Vector3(W * 0.66, 0.06, 0.26), 0.025, black)
		for k in 2:
			var sm := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(W * 0.3, 0.09, 0.22)
			sm.mesh = bm
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.6, 0.05, 0.05) if k == 0 else Color(0.05, 0.1, 0.6)
			mat.emission_enabled = true
			mat.emission = Color(1, 0.1, 0.1) if k == 0 else Color(0.15, 0.3, 1.0)
			mat.emission_energy_multiplier = 0.0
			sm.material_override = mat
			sm.position = Vector3((-1 if k == 0 else 1) * W * 0.165, roof_y + 0.1, roof_z + 0.1)
			p.root.add_child(sm)
			p.siren.append(sm)
	# rodas
	for wz: float in sh.axles:
		for s: float in [-1.0, 1.0]:
			var w := _wheel(p.wheel_r, 0.21, chrome)
			if s < 0:
				w.rotation.y = PI
			var holder := Node3D.new()
			holder.position = Vector3(s * (W * 0.5 - 0.13), p.wheel_r, wz)
			holder.add_child(w)
			p.root.add_child(holder)
			p.wheels.append(w)
			if wz > 0:
				p.front_wheels.append(holder)
	p.seat_driver = Vector3(W * 0.2, 0.45, 0.0)
	if not p.seats.is_empty():
		var s0: Dictionary = p.seats[0]
		p.seat_driver = (s0["p"] as Vector3) + Vector3(0, float(s0["h"]), 0)
	p.exit_left = Vector3(W * 0.5 + 0.8, 0.0, 0.1)


static func _cabin(p: Parts, b: MeshBatch, sh: CarShape, def: Dictionary, z_cf: float, z_cr: float, W: float, H: float) -> void:
	## Interior: forração, bancos com encosto de cabeça (fileiras até onde a cabine deixa),
	## painel com instrumentos e central, volante, câmbio e retrovisor. Registra os lugares.
	var tc := DB.col(def.get("interior", "#2b2d31"))
	var fabric := Mats.painted(tc, 0.92)
	var fabric2 := Mats.painted(tc.lightened(0.1), 0.88)
	var dash := Mats.painted(Color(0.08, 0.08, 0.09), 0.72)
	var gloss := Mats.painted(Color(0.02, 0.025, 0.03), 0.08, 0.2)
	var alu := Mats.painted(Color(0.6, 0.61, 0.63), 0.3, 0.85)
	var belt := -INF
	for k in 11:
		belt = maxf(belt, sh.ytop(lerpf(z_cr, z_cf, k / 10.0)))
	var deck := belt + 0.006
	# forração (piso visto por cima, na altura da cintura), em pedaços que seguem a largura
	var nseg := 6
	for k in nseg:
		var za := lerpf(z_cr + 0.05, z_cf - 0.03, k / float(nseg))
		var zb := lerpf(z_cr + 0.05, z_cf - 0.03, (k + 1) / float(nseg))
		var hw := minf(sh.side_x(za, sh.ytop(za) - 0.03), sh.side_x(zb, sh.ytop(zb) - 0.03)) - 0.035
		b.box_at(Vector3(0, deck, (za + zb) * 0.5), Vector3(hw * 2.0, 0.012, zb - za + 0.002), fabric)
	var hw_in := sh.side_x((z_cf + z_cr) * 0.5, belt - 0.03) - 0.05
	var seat_y := clampf(deck - 0.36, 0.38, deck - 0.18)
	var x_d := minf(W * 0.21, hw_in - 0.26)
	var z_d := maxf(z_cf - float(def.get("banco_frente", 0.86)), z_cr + 0.42)
	var rows := int(def.get("fileiras", 9))
	var pitch := float(def.get("passo_fileira", 0.86))
	var z := z_d
	var row := 0
	while row < rows and z - 0.3 > z_cr - 0.02:
		var room := sh.yroof(z - 0.28) - deck
		var back_h := clampf(room - 0.32, 0.18, 0.44)
		var xs: Array = [x_d, -x_d] if row == 0 else ([x_d, 0.0, -x_d] if hw_in > 0.72 else [x_d, -x_d])
		if row == 0:
			for x: float in xs:
				var bk := Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(x, deck + back_h * 0.5 - 0.04, z - 0.27))
				b.rbox(bk, Vector3(0.48, back_h + 0.08, 0.11), 0.04, fabric2)
				b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(x, deck + back_h - 0.02, z - 0.3)), Vector3(0.5, 0.05, 0.13), 0.02, fabric)
		else:
			var bw := hw_in * 2.0 - 0.06
			b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, deck + back_h * 0.5 - 0.04, z - 0.27)), Vector3(bw, back_h + 0.08, 0.11), 0.04, fabric2)
			for k in xs.size() - 1:
				var xm := lerpf(xs[k], xs[k + 1], 0.5)
				b.box_at(Vector3(xm, deck + back_h * 0.5, z - 0.215), Vector3(0.012, back_h * 0.9, 0.01), fabric)
		var hr_y := minf(deck + back_h + 0.1, sh.yroof(z - 0.3) - 0.09)
		for x: float in xs:
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(x, hr_y, z - 0.31)), Vector3(0.26, 0.15, 0.09), 0.035, fabric2)
			if row == 0:
				for s: float in [-1.0, 1.0]:
					b.cyl(Transform3D(Basis.IDENTITY, Vector3(x + s * 0.07, hr_y - 0.12, z - 0.31)), 0.008, 0.008, 0.06, alu, Color.WHITE, 5)
			var role := "motorista" if row == 0 and x > 0.0 else "passageiro"
			_seat(p, Vector3(x, 0.0, z), seat_y, "dirigir" if role == "motorista" else "sentado", role)
		z -= pitch
		row += 1
	# painel, instrumentos e central multimídia
	# o painel fica atrás do para-brisa inclinado: a frente dele começa onde o vidro já passa
	# da altura do painel
	var zd0 := z_cf - 0.04
	while zd0 > z_d + 0.6 and sh.yroof(zd0) - 0.035 < deck + 0.15:
		zd0 -= 0.02
	var zd1 := maxf(z_d + 0.5, zd0 - 0.38)
	var dw := minf(sh.side_x(zd1, sh.ytop(zd1) - 0.03), sh.side_x(zd0, sh.ytop(zd0) - 0.03)) * 2.0 - 0.08
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0, deck + 0.07, (zd0 + zd1) * 0.5)), Vector3(dw, 0.13, zd0 - zd1), 0.05, dash)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(x_d, deck + 0.15, zd1 + 0.07)), Vector3(0.36, 0.07, 0.15), 0.03, dash)
	b.box_at(Vector3(x_d, deck + 0.14, zd1 + 0.0), Vector3(0.28, 0.06, 0.012), gloss)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, deck + 0.17, zd1 + 0.02)), Vector3(0.22, 0.13, 0.03), 0.012, gloss)
	for s: float in [-1.0, 1.0]:
		b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * (dw * 0.5 - 0.09), deck + 0.12, zd1 - 0.005)), 0.035, 0.035, 0.02, alu, Color.WHITE, 10)
	# volante (aro, cubo e coluna) inclinado para o motorista
	var wc := Vector3(x_d, deck + 0.13, z_d + 0.43)
	var n := Vector3(0, 0.5, -0.866)
	var u := Vector3.RIGHT
	var v := n.cross(u).normalized()
	var ring := PackedVector3Array()
	var rr := PackedFloat32Array()
	for k in 25:
		var a := TAU * k / 24.0
		ring.append(wc + (u * cos(a) + v * sin(a)) * 0.185)
		rr.append(0.018)
	b.tube(ring, rr, dash, Color.WHITE, 6)
	b.cyl(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.52), wc), 0.06, 0.05, 0.05, dash, Color.WHITE, 12)
	for a: float in [0.0, PI, -PI * 0.5]:
		b.tube(PackedVector3Array([wc, wc + (u * cos(a) + v * sin(a)) * 0.17]), PackedFloat32Array([0.016, 0.012]), dash, Color.WHITE, 5)
	b.tube(PackedVector3Array([wc - n * 0.02, wc - n * 0.02 + Vector3(0, -0.06, 0.2)]), PackedFloat32Array([0.035, 0.04]), dash, Color.WHITE, 8)
	# console, câmbio e freio de mão
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, deck + 0.05, z_d + 0.08)), Vector3(0.2, 0.1, 0.62), 0.035, dash)
	b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, deck + 0.08, z_d + 0.26)), 0.008, 0.01, 0.09, alu, Color.WHITE, 6)
	b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, deck + 0.18, z_d + 0.26)), Vector3(0.025, 0.025, 0.025), dash, Color.WHITE, 5, 8)
	# retrovisor interno, colado no alto do para-brisa
	var zm := z_cf - 0.02
	for k in 30:
		var zt := lerpf(z_cf, z_d, k / 29.0)
		if sh.yroof(zt) - sh.ytop(zt) > 0.3 and sh.cab_top(zt) >= sh.yroof(z_d) - 0.04:
			zm = zt
			break
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, sh.yroof(zm) - 0.1, zm - 0.04)), Vector3(0.24, 0.065, 0.03), 0.015, dash)
	b.box_at(Vector3(0, sh.yroof(zm) - 0.1, zm - 0.057), Vector3(0.21, 0.045, 0.004), alu)


static func _livery(p: Parts, b: MeshBatch, sh: CarShape, pt: Dictionary, roof_y: float, roof_z: float, W: float, H: float, L: float) -> void:
	## Pintura de serviço tirada dos dados: faixa lateral, letreiro na lateral e no capô,
	## giroflex e luminoso de táxi.
	if pt.has("faixa"):
		var fy: Array = pt.get("faixa_y", [0.3, 0.42])
		_side_band(b, sh, float(fy[0]) * H, float(fy[1]) * H, L * 0.44, Mats.painted(DB.col(pt["faixa"]), 0.35, 0.2, 0.6))
	if pt.has("faixa2"):
		var fy2: Array = pt.get("faixa2_y", [0.45, 0.48])
		_side_band(b, sh, float(fy2[0]) * H, float(fy2[1]) * H, L * 0.44, Mats.painted(DB.col(pt["faixa2"]), 0.35, 0.2, 0.6))
	if pt.has("texto"):
		var ty := float(pt.get("texto_y", 0.37)) * H
		for s: float in [-1.0, 1.0]:
			var tx := Label3D.new()
			tx.text = String(pt["texto"])
			tx.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
			tx.font_size = 64
			tx.pixel_size = float(pt.get("texto_tam", 0.004))
			tx.modulate = DB.col(pt.get("texto_cor", "#ffffff"))
			tx.outline_size = 0
			tx.position = Vector3(s * (sh.side_x(-0.1, ty) + 0.014), ty, float(pt.get("texto_z", -0.1)))
			tx.rotation.y = PI * 0.5 * s
			p.root.add_child(tx)
	if pt.get("sirene", false):
		var black := Mats.painted(Color(0.05, 0.05, 0.06), 0.55)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, roof_y + 0.035, roof_z + 0.1)), Vector3(W * 0.66, 0.06, 0.26), 0.025, black)
		var cols: Array = pt.get("sirene_cores", ["#ff1a1a", "#2650ff"])
		for k in 2:
			var sm := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(W * 0.3, 0.09, 0.22)
			sm.mesh = bm
			var c := DB.col(cols[k % cols.size()])
			var mat := StandardMaterial3D.new()
			mat.albedo_color = c.darkened(0.4)
			mat.emission_enabled = true
			mat.emission = c
			mat.emission_energy_multiplier = 0.0
			sm.material_override = mat
			sm.position = Vector3((-1 if k == 0 else 1) * W * 0.165, roof_y + 0.1, roof_z + 0.1)
			p.root.add_child(sm)
			p.siren.append(sm)
	if pt.has("luminoso"):
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, roof_y + 0.09, roof_z)), Vector3(0.55, 0.16, 0.22), 0.04, Mats.emissive(DB.col(pt.get("luminoso_cor", "#fff2bf")), 0.8))
		for zz: float in [0.112, -0.112]:
			var lbl := Label3D.new()
			lbl.text = String(pt["luminoso"])
			lbl.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
			lbl.font_size = 48
			lbl.pixel_size = 0.0035
			lbl.modulate = Color(0.1, 0.1, 0.1)
			lbl.outline_size = 0
			lbl.position = Vector3(0, roof_y + 0.09, roof_z + zz)
			lbl.rotation.y = 0.0 if zz > 0 else PI
			p.root.add_child(lbl)


## Peça separada (para-choque, retrovisor): malha própria, presa no visual e registrada
## na região do carro de onde ela solta numa batida forte.
static func _loose_piece(p: Parts, region: String, nm: String, batch: MeshBatch) -> void:
	if batch.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = batch.commit()
	p.root.add_child(mi)
	_loose_add(p, region, mi)


static func _loose_add(p: Parts, region: String, n: Node3D) -> void:
	if not p.loose.has(region):
		p.loose[region] = []
	(p.loose[region] as Array).append(n)


static func _out(q: Vector3, d: float) -> Vector3:
	## Empurra um ponto da cabine um pouco para fora (para frisos e colunas não sumirem no vidro).
	return q + Vector3(signf(q.x) * d, d * 0.6, 0.0)


static func _plan_arc(sh: CarShape, e: float, inset: float) -> PackedVector2Array:
	## Contorno da planta (x, z) na frente (e=1) ou atrás (e=-1), de lateral a lateral.
	var out := PackedVector2Array()
	var r := sh.rc - inset
	var cz := e * (sh.L * 0.5 - sh.rc)
	var cx := sh.W * 0.5 - sh.rc
	out.append(Vector2(-(cx + r), cz - e * 0.25))
	for k in 7:
		var a := PI - (PI * 0.5) * k / 6.0
		out.append(Vector2(-cx + cos(a) * r, cz + e * sin(a) * r))
	for k in 7:
		var a := PI * 0.5 - (PI * 0.5) * k / 6.0
		out.append(Vector2(cx + cos(a) * r, cz + e * sin(a) * r))
	out.append(Vector2(cx + r, cz - e * 0.25))
	return out


static func _side_band(b: MeshBatch, sh: CarShape, y0: float, y1: float, half_len: float, mat: Material) -> void:
	## Faixa pintada que acompanha a curva da lateral (táxi, viatura).
	for side: float in [-1.0, 1.0]:
		var rings: Array = []
		var n := 24
		for k in n + 1:
			var z := lerpf(-half_len, half_len, k / float(n))
			var r := PackedVector3Array()
			for j in 4:
				var y := lerpf(y0, y1, j / 3.0)
				y = clampf(y, sh.ybot(z) + 0.02, sh.ytop(z) - 0.02)
				r.append(Vector3(side * (sh.side_x(z, y) + 0.003), y, z))
			rings.append(r)
		b.loft(rings, mat, false, false, Color.WHITE, [], Vector3(side, 0, 0))


static func _beam(b: MeshBatch, a: Vector3, c: Vector3, w: float, mat: Material) -> void:
	var mid := (a + c) * 0.5
	var dir := c - a
	var len := dir.length()
	if len < 0.01:
		return
	var y := dir.normalized()
	var x := Vector3.RIGHT
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	b.box(Transform3D(Basis(x, y, z), mid), Vector3(0.05, len, w), mat)


static func _wheel(r: float, width: float, rim_mat: Material) -> Node3D:
	var n := Node3D.new()
	var b := MeshBatch.new()
	var tire := Mats.painted(Color(0.07, 0.07, 0.07), 0.85)
	var xf := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(width * 0.5, 0, 0))
	b.cyl(xf, r, r, width, tire, Color.WHITE, 18)
	b.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(width * 0.5 + 0.004, 0, 0)), r * 0.62, r * 0.55, 0.02, rim_mat, Color.WHITE, 14)
	for k in 5:
		var a := TAU * k / 5.0
		b.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(width * 0.5 + 0.02, 0, 0)), Vector3(0.012, r * 1.05, 0.05), Mats.painted(Color(0.3, 0.3, 0.32), 0.3, 0.8))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	n.add_child(mi)
	return n


# ------------------------------------------------------------------ caminhões

static func _truck(p: Parts, b: MeshBatch, def: Dictionary, color: Color, L: float, W: float, H: float) -> void:
	## Caminhão de cabine avançada (o comum no Brasil): cabine com vidro, bancos, painel e volante
	## por dentro; chassi, tanque de diesel, para-lamas; e a carga por tipo (baú, carroceria de
	## madeira, tanque, caçamba, coletor de lixo, plataforma de guincho, auto-bomba, carro-forte).
	var paint := Mats.car_paint()
	var glass := car_glass(DB.col(def.get("vidro", "#26313b")), 0.42)
	var black := Mats.painted(Color(0.05, 0.05, 0.06), 0.6)
	var dark := Mats.painted(Color(0.13, 0.13, 0.14), 0.7)
	var steel := Mats.painted(Color(0.62, 0.63, 0.65), 0.35, 0.8)
	var chrome := Mats.painted(Color(0.75, 0.76, 0.78), 0.15, 0.9)
	var body_col := DB.col(def.get("cor_carga", "#e8e8e4"))
	var cab_h := float(def.get("alt_cabine", minf(H, 3.0)))
	var cab_l := float(def.get("comp_cabine", 2.0))
	var wr := float(def.get("roda", 0.5))
	p.wheel_r = wr
	var zf := L * 0.5
	var zc := zf - cab_l           # traseira da cabine
	var floor_y := wr * 2.0 + 0.25
	var sill := floor_y + 0.75
	var head := cab_h - 0.28
	# chassi: longarinas, tanque, caixa de bateria
	for s: float in [-1.0, 1.0]:
		b.box_at(Vector3(s * 0.45, wr + 0.08, -0.1), Vector3(0.12, 0.26, L - 0.6), dark)
	b.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(W * 0.5 - 0.15, wr + 0.12, zc - 0.7)), 0.27, 0.27, 0.62, steel, Color.WHITE, 14)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(-(W * 0.5 - 0.3), wr + 0.12, zc - 0.6)), Vector3(0.5, 0.4, 0.6), 0.03, black)
	# cabine: caixa arredondada até o peitoril, vidro em volta, teto e defletor
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, (wr + 0.25 + sill) * 0.5, zf - cab_l * 0.5)), Vector3(W, sill - wr - 0.25, cab_l), 0.12, paint, color)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, head + (cab_h - head) * 0.5, zf - cab_l * 0.5 - 0.02)), Vector3(W - 0.02, cab_h - head, cab_l - 0.04), 0.1, paint, color)
	for s: float in [-1.0, 1.0]:
		b.box_at(Vector3(s * (W * 0.5 - 0.01), (sill + head) * 0.5, zf - cab_l * 0.5 - 0.15), Vector3(0.012, head - sill, cab_l - 0.6), glass)
		# colunas da frente e de trás
		b.box_at(Vector3(s * (W * 0.5 - 0.05), (sill + head) * 0.5, zf - 0.08), Vector3(0.1, head - sill + 0.04, 0.12), paint, color)
		b.box_at(Vector3(s * (W * 0.5 - 0.05), (sill + head) * 0.5, zc + 0.08), Vector3(0.1, head - sill + 0.04, 0.16), paint, color)
		b.box_at(Vector3(s * (W * 0.5 - 0.05), (sill + head) * 0.5, zf - cab_l * 0.42), Vector3(0.1, head - sill + 0.04, 0.08), paint, color)
		# retrovisor grande
		b.tube(PackedVector3Array([Vector3(s * (W * 0.5), head - 0.15, zf - 0.2), Vector3(s * (W * 0.5 + 0.25), head - 0.05, zf - 0.1), Vector3(s * (W * 0.5 + 0.3), head - 0.3, zf - 0.08)]), PackedFloat32Array([0.022, 0.022, 0.022]), black, Color.WHITE, 6)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (W * 0.5 + 0.3), head - 0.55, zf - 0.08)), Vector3(0.07, 0.42, 0.2), 0.03, black)
		# degraus
		for k in 2:
			b.box_at(Vector3(s * (W * 0.5 - 0.08), wr + 0.3 + k * 0.38, zf - cab_l * 0.62), Vector3(0.18, 0.04, 0.45), steel)
	b.box_at(Vector3(0, (sill + head) * 0.5, zf + 0.005), Vector3(W - 0.18, head - sill, 0.012), glass)
	b.box_at(Vector3(0, (sill + head) * 0.5, zc + 0.005), Vector3(W - 0.3, (head - sill) * 0.55, 0.012), glass)
	if def.get("defletor", false):
		b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, cab_h + 0.35, zf - cab_l * 0.55)), Vector3(W - 0.2, 0.7, 0.9), 0.08, paint, color)
	# grade, para-choque, faróis e lanternas
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, wr + 0.75, zf + 0.02)), Vector3(W * 0.62, 0.5, 0.06), 0.03, black)
	for k in 5:
		b.box_at(Vector3(0, wr + 0.56 + k * 0.09, zf + 0.055), Vector3(W * 0.58, 0.02, 0.01), chrome)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, wr + 0.18, zf + 0.06)), Vector3(W + 0.02, 0.3, 0.2), 0.05, dark)
	for s: float in [-1.0, 1.0]:
		var fl := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.36, 0.16, 0.05)
		fl.mesh = fm
		fl.material_override = p.head_mat
		fl.position = Vector3(s * (W * 0.5 - 0.3), wr + 0.42, zf + 0.04)
		p.root.add_child(fl)
		var tl := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.28, 0.14, 0.04)
		tl.mesh = tm
		tl.material_override = p.brake_mat
		tl.position = Vector3(s * (W * 0.5 - 0.25), wr + 0.25, -L * 0.5 - 0.01)
		p.root.add_child(tl)
		# para-lama da frente
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (W * 0.5 - 0.15), wr * 2.0 + 0.06, zf - 0.9)), Vector3(0.36, 0.06, wr * 2.4), 0.03, black)
	# interior da cabine
	var tc := Mats.painted(DB.col(def.get("interior", "#3a3c40")), 0.9)
	b.box_at(Vector3(0, sill + 0.005, zf - cab_l * 0.5), Vector3(W - 0.2, 0.012, cab_l - 0.25), Mats.painted(Color(0.18, 0.18, 0.19), 0.95))
	var xd := W * 0.27
	var zd := zf - 1.15
	var xs: Array = def.get("bancos_cabine", [xd, -xd] if W < 2.3 else [xd, 0.0, -xd])
	for x: float in xs:
		b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(x, sill + 0.28, zd - 0.32)), Vector3(0.5 if absf(x) > 0.1 else 0.4, 0.68, 0.12), 0.04, tc)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(x, sill + 0.7, zd - 0.38)), Vector3(0.28, 0.17, 0.1), 0.04, tc)
		_seat(p, Vector3(x, floor_y, zd), 0.48, "dirigir" if x > 0.2 else "sentado", "motorista" if x > 0.2 else "passageiro")
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, sill + 0.1, zf - 0.32)), Vector3(W - 0.24, 0.24, 0.48), 0.06, black)
	var wc := Vector3(xd, sill + 0.24, zd + 0.48)
	var n := Vector3(0, 0.77, -0.64)
	var v := n.cross(Vector3.RIGHT).normalized()
	var ring := PackedVector3Array()
	var rr := PackedFloat32Array()
	for k in 25:
		var a := TAU * k / 24.0
		ring.append(wc + (Vector3.RIGHT * cos(a) + v * sin(a)) * 0.23)
		rr.append(0.02)
	b.tube(ring, rr, black, Color.WHITE, 6)
	b.cyl(Transform3D(Basis.IDENTITY, wc - Vector3(0, 0.32, -0.08)), 0.04, 0.04, 0.32, black, Color.WHITE, 8)
	# carga
	var cz1 := zc - 0.12
	var cz0 := -L * 0.5 + 0.05
	var cl := cz1 - cz0
	var cm := (cz0 + cz1) * 0.5
	var bed := wr * 2.0 + 0.18
	var carga := String(def.get("carga", "bau"))
	var bpaint := Mats.painted(body_col, 0.45, 0.1, 0.3)
	match carga:
		"bau", "forte", "frigorifico":
			var bh := H - bed
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, bed + bh * 0.5, cm)), Vector3(W + 0.04, bh, cl), 0.05, bpaint, body_col)
			var k := cz0 + 0.5
			while k < cz1 - 0.3:
				for s: float in [-1.0, 1.0]:
					b.box_at(Vector3(s * (W * 0.5 + 0.03), bed + bh * 0.5, k), Vector3(0.02, bh - 0.08, 0.05), steel)
				k += 0.6
			b.box_at(Vector3(0, bed + bh * 0.5, cz0 - 0.01), Vector3(0.03, bh - 0.12, 0.02), steel)
			for s: float in [-1.0, 1.0]:
				b.box_at(Vector3(s * 0.4, bed + bh * 0.5, cz0 - 0.025), Vector3(0.025, bh - 0.3, 0.03), chrome)
			if carga == "frigorifico":
				b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, H - 0.35, cz1 + 0.12)), Vector3(W * 0.6, 0.55, 0.3), 0.05, Mats.painted(Color(0.9, 0.9, 0.9), 0.4))
		"carroceria":
			var wood := Mats.surface("madeira_ripada")
			b.box_at(Vector3(0, bed, cm), Vector3(W, 0.1, cl), wood)
			for s: float in [-1.0, 1.0]:
				for k in 4:
					b.box_at(Vector3(s * (W * 0.5 - 0.03), bed + 0.15 + k * 0.2, cm), Vector3(0.05, 0.15, cl), wood)
				var kk := cz0 + 0.1
				while kk < cz1:
					b.box_at(Vector3(s * (W * 0.5 - 0.02), bed + 0.42, kk), Vector3(0.07, 0.8, 0.07), steel)
					kk += cl / 4.0
			for e: float in [cz0 + 0.03, cz1 - 0.03]:
				for k in 4:
					b.box_at(Vector3(0, bed + 0.15 + k * 0.2, e), Vector3(W, 0.15, 0.05), wood)
		"tanque":
			var r := minf(W * 0.5, (H - bed) * 0.5) - 0.02
			b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, bed + r, cz0 + 0.1)), r, r, cl - 0.2, bpaint, body_col, 20)
			for k in 3:
				b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, bed + r * 2.0 - 0.05, cm + (k - 1) * cl * 0.3)), 0.22, 0.22, 0.12, steel, Color.WHITE, 12)
			b.box_at(Vector3(0, bed + r * 2.0 + 0.02, cm), Vector3(0.5, 0.04, cl - 0.4), steel)
		"cacamba":
			var bh2 := minf(1.1, H - bed)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, bed + 0.05, cm)), Vector3(W - 0.04, 0.1, cl), 0.02, bpaint, body_col)
			for s: float in [-1.0, 1.0]:
				b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (W * 0.5 - 0.06), bed + bh2 * 0.5, cm)), Vector3(0.1, bh2, cl), 0.03, bpaint, body_col)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, bed + bh2 * 0.5, cz1)), Vector3(W, bh2 + 0.2, 0.1), 0.03, bpaint, body_col)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, bed + bh2 * 0.5, cz0)), Vector3(W, bh2, 0.1), 0.03, bpaint, body_col)
			b.box_at(Vector3(0, bed + 0.3, cm), Vector3(W - 0.3, 0.4, cl - 0.3), Mats.painted(Color(0.52, 0.42, 0.3), 0.95))
		"lixo":
			var bh3 := H - bed
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, bed + bh3 * 0.5, cm + 0.4)), Vector3(W, bh3, cl - 0.8), 0.35, bpaint, body_col)
			b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, bed + bh3 * 0.45, cz0 + 0.45)), Vector3(W + 0.02, bh3 * 0.95, 0.95), 0.2, paint, color)
			b.box_at(Vector3(0, bed + 0.1, cz0 - 0.05), Vector3(W - 0.3, 0.2, 0.3), dark)
			for s: float in [-1.0, 1.0]:
				b.box_at(Vector3(s * (W * 0.5 - 0.15), bed + 0.05, cz0 - 0.25), Vector3(0.3, 0.05, 0.4), steel)
			b.box_at(Vector3(0, bed - 0.1, cz0 - 0.15), Vector3(W - 0.2, 0.08, 0.5), dark)
		"plataforma":
			b.box_at(Vector3(0, bed + 0.1, cm), Vector3(W + 0.1, 0.12, cl), steel)
			for s: float in [-1.0, 1.0]:
				b.box_at(Vector3(s * (W * 0.5 + 0.02), bed + 0.2, cm), Vector3(0.06, 0.1, cl), Mats.painted(Color(0.95, 0.75, 0.1), 0.4))
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, bed + 0.45, cz1 - 0.3)), Vector3(0.5, 0.6, 0.4), 0.05, dark)
		"bombeiro":
			var bh4 := H - bed - 0.2
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, bed + bh4 * 0.5, cm)), Vector3(W + 0.02, bh4, cl), 0.06, paint, color)
			for s: float in [-1.0, 1.0]:
				var k2 := cz0 + 0.2
				while k2 < cz1 - 0.6:
					b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (W * 0.5 + 0.02), bed + bh4 * 0.5, k2 + 0.45)), Vector3(0.02, bh4 - 0.2, 0.85), 0.02, steel)
					k2 += 1.0
			# escada no teto
			for s: float in [-1.0, 1.0]:
				b.box_at(Vector3(s * 0.32, bed + bh4 + 0.18, cm + 0.5), Vector3(0.06, 0.08, cl + 1.6), steel)
			var kk2 := cm - cl * 0.5 - 0.3
			while kk2 < cm + cl * 0.5 + 1.2:
				b.box_at(Vector3(0, bed + bh4 + 0.18, kk2), Vector3(0.64, 0.03, 0.04), steel)
				kk2 += 0.32
			b.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(W * 0.5 + 0.02, bed + 0.5, cz1 - 0.5)), 0.3, 0.3, 0.06, Mats.painted(Color(0.9, 0.9, 0.9), 0.4), Color.WHITE, 16)
	# pintura de serviço (faixa, letreiro, giroflex no teto da cabine)
	if def.has("pintura"):
		var pt: Dictionary = def["pintura"]
		if pt.has("faixa"):
			for s: float in [-1.0, 1.0]:
				b.box_at(Vector3(s * (W * 0.5 + 0.025), float(pt.get("faixa_y_m", wr * 2.0 + 0.6)), -0.2), Vector3(0.01, 0.22, L - 0.6), Mats.painted(DB.col(pt["faixa"]), 0.35))
		if pt.has("texto"):
			for s: float in [-1.0, 1.0]:
				var tx := Label3D.new()
				tx.text = String(pt["texto"])
				tx.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
				tx.font_size = 64
				tx.pixel_size = float(pt.get("texto_tam", 0.008))
				tx.modulate = DB.col(pt.get("texto_cor", "#1c1c1c"))
				tx.outline_size = 0
				tx.position = Vector3(s * (W * 0.5 + 0.04), bed + (H - bed) * 0.55, cm)
				tx.rotation.y = PI * 0.5 * s
				p.root.add_child(tx)
		if pt.get("sirene", false):
			var cols: Array = pt.get("sirene_cores", ["#ff1a1a", "#ff1a1a"])
			for k in 2:
				var sm := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(W * 0.32, 0.12, 0.25)
				sm.mesh = bm
				var c := DB.col(cols[k % cols.size()])
				var mat := StandardMaterial3D.new()
				mat.albedo_color = c.darkened(0.4)
				mat.emission_enabled = true
				mat.emission = c
				mat.emission_energy_multiplier = 0.0
				sm.material_override = mat
				sm.position = Vector3((-1 if k == 0 else 1) * W * 0.18, cab_h + 0.08, zf - 0.35)
				p.root.add_child(sm)
				p.siren.append(sm)
	# rodas: dianteira simples, traseira dupla; truck tem dois eixos atrás
	var axles: Array = [zf - 0.95]
	var rear := float(def.get("eixo_tras", -L * 0.5 + 1.6))
	axles.append(rear)
	if def.get("truck", false):
		axles.append(rear - 1.35)
	for wz: float in axles:
		for s: float in [-1.0, 1.0]:
			var w := _wheel(wr, 0.28 if wz == axles[0] else 0.5, chrome)
			var holder := Node3D.new()
			holder.position = Vector3(s * (W * 0.5 - (0.17 if wz == axles[0] else 0.28)), wr, wz)
			if s < 0:
				w.rotation.y = PI
			holder.add_child(w)
			p.root.add_child(holder)
			p.wheels.append(w)
			if wz == axles[0]:
				p.front_wheels.append(holder)
			elif carga != "bombeiro":
				b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (W * 0.5 - 0.28), wr * 2.0 + 0.08, wz)), Vector3(0.6, 0.05, wr * 2.3), 0.02, black)
	p.seat_driver = Vector3(xd, floor_y + 0.48, zd)
	p.exit_left = Vector3(W * 0.5 + 0.9, 0.0, zd)


# ------------------------------------------------------------------ ônibus

static func _bus(p: Parts, b: MeshBatch, def: Dictionary, color: Color, L: float, W: float, H: float, extra: Dictionary) -> void:
	## Ônibus urbano, micro, rodoviário e escolar: casco com saia, janelas de vidro de verdade,
	## salão com bancos em fileiras, balaústres e corrimão, posto do motorista, catraca e
	## cobrador (urbano). Medidas e arranjo vêm dos dados (piso, janela, portas, bancos).
	var paint := Mats.car_paint()
	var stripe := Mats.painted(DB.col(def.get("faixa", "#1d3557")), 0.35, 0.2, 0.6)
	var glass := car_glass(DB.col(def.get("vidro", "#26313b")), float(def.get("vidro_alfa", 0.42)))
	var black := Mats.painted(Color(0.05, 0.05, 0.06), 0.6)
	var white := Mats.painted(Color(0.93, 0.93, 0.92), 0.4)
	var floor_y := float(def.get("piso", 0.9))
	var win: Array = def.get("janela", [floor_y + 0.48, H - 0.48])
	var sill := float(win[0])
	var head := float(win[1])
	var tipo := String(def.get("tipo_onibus", "urbano"))
	var sh := CarShape.new()
	sh.L = L
	sh.W = W
	sh.H = H
	var yb := 0.36 / H
	sh.low = [[-0.5, yb], [0.5, yb], [0.5, 1.0], [-0.5, 1.0]]
	sh.rc = 0.32 if L > 9.0 else 0.26
	sh.n_top = 7.0
	sh.n_bot = 14.0
	var wr := float(def.get("roda", 0.5))
	p.wheel_r = wr
	sh.wr = wr
	sh.arch = wr + 0.1
	sh.axles = [L * 0.5 - float(def.get("eixo_frente", 2.6)), -L * 0.5 + float(def.get("eixo_tras", 3.1))] as Array[float]
	sh.y_bot0 = 0.36
	# casco de baixo (até a janela) com as caixas de roda; em cima só vidro, colunas e teto
	var lo := CarShape.new()
	lo.L = L
	lo.W = W
	lo.H = H
	lo.low = [[-0.5, yb], [0.5, yb], [0.5, sill / H], [-0.5, sill / H]]
	lo.rc = sh.rc
	lo.n_top = 3.0
	lo.n_bot = 14.0
	lo.wr = wr
	lo.arch = sh.arch
	lo.axles = sh.axles
	lo.y_bot0 = 0.36
	var zs: Array[float] = []
	for i in 41:
		zs.append(-L * 0.5 + L * i / 40.0)
	for az: float in sh.axles:
		for f: float in [-1.0, -0.985, -0.94, -0.85, -0.7, -0.5, -0.25, 0.0, 0.25, 0.5, 0.7, 0.85, 0.94, 0.985, 1.0]:
			zs.append(az + f * sh.arch)
	for e: float in [-1.0, 1.0]:
		for f: float in [0.0, 0.01, 0.03, 0.07, 0.13, 0.22, 0.34, 0.5, 0.7, 0.9]:
			zs.append(e * (L * 0.5 - sh.rc * f))
	zs.sort()
	var st: Array[float] = []
	for z in zs:
		if st.is_empty() or z - st[-1] > 0.006:
			st.append(z)
	var rings: Array = []
	var cols: Array = []
	var M := 34
	var under := Color(0.08, 0.08, 0.09)
	for z in st:
		rings.append(lo.body_ring(z, M))
		var cc := PackedColorArray()
		for i in M:
			cc.append(under if sin(TAU * i / M) < -0.3 else color)
		cols.append(cc)
	b.loft(rings, paint, true, true, color, cols)
	# teto: da verga da janela até o alto, aberto embaixo (o salão fica oco)
	var roof_rings: Array = []
	var J := 7
	for z in st:
		var r := PackedVector3Array()
		var yt := sh.ytop(z)
		for k in J + 1:
			var y := head + (yt - head) * sin(k / float(J) * PI * 0.5)
			r.append(Vector3(sh.side_x(z, minf(y, yt - 0.001)) if k < J else 0.0, y, z))
		for k in range(J - 1, -1, -1):
			var y := head + (yt - head) * sin(k / float(J) * PI * 0.5)
			r.append(Vector3(-sh.side_x(z, minf(y, yt - 0.001)), y, z))
		roof_rings.append(r)
	b.loft(roof_rings, paint, false, true, color)
	# forro do teto por dentro
	b.box_at(Vector3(0, head + 0.02, 0), Vector3(W - 0.3, 0.02, L - 0.5), Mats.painted(Color(0.86, 0.86, 0.84), 0.8))
	var zf := L * 0.5
	var zr := -L * 0.5
	var front_door := tipo != "rodoviario"
	var doors: Array = def.get("portas", [zf - 1.05, -0.4] if tipo == "urbano" else ([zf - 1.0] if tipo != "rodoviario" else [zf - 1.1]))
	# janelas: vidro contínuo dos dois lados; colunas pintadas entre elas
	for side: float in [-1.0, 1.0]:
		_band(b, sh, side, zr + 0.35, zf - 0.04, sill, head, 0.004, glass)
		_band(b, sh, side, zr + 0.1, zf - 0.05, sill - 0.36, sill - 0.2, 0.004, stripe)
		_band(b, sh, side, zr, zf, 0.4, 0.62, 0.004, black)
		_band(b, sh, side, zr + 0.05, zr + 0.36, sill, head, 0.006, paint, color)
		var z := zr + 0.35
		while z < zf - 2.2:
			_band(b, sh, side, z - 0.05, z + 0.05, sill - 0.02, head + 0.02, 0.008, paint, color)
			z += float(def.get("passo_janela", 1.45))
	# portas do lado direito (-x): vidro até embaixo, com friso preto
	for dz: float in doors:
		_band(b, sh, -1.0, dz - 0.55, dz + 0.55, 0.62, sill, 0.009, glass)
		_band(b, sh, -1.0, dz - 0.02, dz + 0.02, 0.62, head, 0.012, black)
		_band(b, sh, -1.0, dz - 0.58, dz - 0.54, 0.62, head, 0.012, black)
		_band(b, sh, -1.0, dz + 0.54, dz + 0.58, 0.62, head, 0.012, black)
	# para-brisa (desce até o painel), vidro traseiro e letreiro
	var fw := W - sh.rc * 2.0
	b.box_at(Vector3(0, (floor_y + 0.55 + head) * 0.5, zf + 0.006), Vector3(fw, head - floor_y - 0.55, 0.012), glass)
	b.box_at(Vector3(0, floor_y + 0.28, zf + 0.004), Vector3(fw, 0.56, 0.012), paint, color)
	b.box_at(Vector3(0, (sill + head) * 0.5 + 0.1, zr - 0.006), Vector3(fw * 0.92, (head - sill) * 0.7, 0.012), glass)
	b.box_at(Vector3(0, H - 0.27, zf + 0.012), Vector3(fw * 0.92, 0.3, 0.012), black)
	var lbl := Label3D.new()
	lbl.text = str(extra.get("letreiro", def.get("letreiro", "12  ORLA")))
	lbl.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	lbl.font_size = 64
	lbl.pixel_size = 0.004
	lbl.modulate = Color(1.0, 0.65, 0.15)
	lbl.outline_size = 0
	lbl.position = Vector3(0, H - 0.27, zf + 0.025)
	p.root.add_child(lbl)
	if def.has("pintura"):
		var pt: Dictionary = def["pintura"]
		if pt.has("texto"):
			for s2: float in [-1.0, 1.0]:
				var tx := Label3D.new()
				tx.text = String(pt["texto"])
				tx.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
				tx.font_size = 64
				tx.pixel_size = float(pt.get("texto_tam", 0.006))
				tx.modulate = DB.col(pt.get("texto_cor", "#1c1c1c"))
				tx.outline_size = 0
				tx.position = Vector3(s2 * (W * 0.5 + 0.02), sill - 0.6, 0.0)
				tx.rotation.y = PI * 0.5 * s2
				p.root.add_child(tx)
	# para-choques que contornam as pontas
	for e: float in [1.0, -1.0]:
		var pts := _plan_arc(sh, e, -0.03)
		var up := PackedVector3Array()
		var rr := PackedFloat32Array()
		for q in pts:
			up.append(Vector3(q.x, 0.56, q.y))
			rr.append(0.13)
		b.tube(up, rr, black, Color.WHITE, 10)
	# ar-condicionado, retrovisores
	if def.get("ar", true):
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, H + 0.1, -1.0)), Vector3(W * 0.7, 0.24, minf(2.6, L * 0.25)), 0.1, white)
	for s: float in [-1.0, 1.0]:
		b.tube(PackedVector3Array([Vector3(s * (W * 0.5 - 0.05), head - 0.2, zf - 0.1), Vector3(s * (W * 0.5 + 0.1), head - 0.05, zf + 0.25), Vector3(s * (W * 0.5 + 0.14), head - 0.3, zf + 0.32)]), PackedFloat32Array([0.025, 0.025, 0.025]), black, Color.WHITE, 6)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (W * 0.5 + 0.14), head - 0.5, zf + 0.32)), Vector3(0.08, 0.4, 0.2), 0.03, black)
	for s: float in [-1.0, 1.0]:
		var fl := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.34, 0.14, 0.04)
		fl.mesh = fm
		fl.material_override = p.head_mat
		fl.position = Vector3(s * (fw * 0.5 - 0.22), 0.82, zf + 0.01)
		p.root.add_child(fl)
		var tl := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.24, 0.32, 0.04)
		tl.mesh = tm
		tl.material_override = p.brake_mat
		tl.position = Vector3(s * (fw * 0.5 - 0.16), 0.95, zr - 0.01)
		p.root.add_child(tl)
	var chrome := Mats.painted(Color(0.7, 0.7, 0.72), 0.2, 0.8)
	for wz: float in sh.axles:
		for s: float in [-1.0, 1.0]:
			var w := _wheel(wr, 0.3, chrome)
			var holder := Node3D.new()
			holder.position = Vector3(s * (W * 0.5 - 0.2), wr, wz)
			if s < 0:
				w.rotation.y = PI
			holder.add_child(w)
			p.root.add_child(holder)
			p.wheels.append(w)
			if wz > 0:
				p.front_wheels.append(holder)
	_bus_salon(p, b, def, W, L, floor_y, sill, head, doors, tipo)
	p.seat_driver = Vector3(W * 0.25, floor_y + 0.45, zf - 1.0)
	p.exit_left = Vector3(-(W * 0.5 + 0.9), 0.0, (doors[0] if not doors.is_empty() else zf - 1.05))


static func _bus_salon(p: Parts, b: MeshBatch, def: Dictionary, W: float, L: float, fy: float, sill: float, head: float, doors: Array, tipo: String) -> void:
	## Salão: piso, posto do motorista (banco, painel, volante grande), catraca e cobrador no
	## urbano, fileiras de bancos 2 + 2 com corredor, balaústres e corrimão no teto.
	var seat_col := DB.col(def.get("banco_cor", "#2f4f7a" if tipo != "rodoviario" else "#3a3f47"))
	var fabric := Mats.painted(seat_col, 0.85)
	var shell := Mats.painted(Color(0.2, 0.21, 0.23), 0.5)
	var floor_m := Mats.painted(Color(0.24, 0.25, 0.26), 0.95)
	var steel := Mats.painted(Color(0.78, 0.8, 0.82), 0.25, 0.9)
	var yellow := Mats.painted(Color(0.95, 0.75, 0.15), 0.4)
	var dash := Mats.painted(Color(0.08, 0.08, 0.09), 0.7)
	var zf := L * 0.5
	var zr := -L * 0.5
	var hw := W * 0.5 - 0.12
	# piso visto por cima: na altura do peitoril (o casco de baixo é cheio)
	b.box_at(Vector3(0, sill + 0.004, -0.0), Vector3(hw * 2.0, 0.01, L - 0.4), floor_m)
	# motorista: banco, painel em volta, volante quase deitado
	var zd := zf - 1.0
	var xd := W * 0.25
	b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(xd, sill + 0.25, zd - 0.3)), Vector3(0.52, 0.66, 0.12), 0.04, Mats.painted(Color(0.12, 0.12, 0.13), 0.85))
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(xd, sill + 0.68, zd - 0.36)), Vector3(0.3, 0.18, 0.1), 0.04, Mats.painted(Color(0.12, 0.12, 0.13), 0.85))
	_seat(p, Vector3(xd, fy, zd), 0.47, "dirigir", "motorista")
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(xd * 0.6, sill + 0.1, zf - 0.3)), Vector3(W * 0.62, 0.22, 0.44), 0.06, dash)
	var wc := Vector3(xd, sill + 0.2, zd + 0.45)
	var n := Vector3(0, 0.82, -0.57)
	var u := Vector3.RIGHT
	var v := n.cross(u).normalized()
	var ring := PackedVector3Array()
	var rr := PackedFloat32Array()
	for k in 25:
		var a := TAU * k / 24.0
		ring.append(wc + (u * cos(a) + v * sin(a)) * 0.24)
		rr.append(0.02)
	b.tube(ring, rr, dash, Color.WHITE, 6)
	b.cyl(Transform3D(Basis.IDENTITY, wc - Vector3(0, 0.3, -0.05)), 0.04, 0.04, 0.3, dash, Color.WHITE, 8)
	# divisória atrás do motorista
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(xd, sill + 0.45, zd - 0.55)), Vector3(0.9, 0.9, 0.04), 0.02, shell)
	var z0 := zd - 0.9
	if tipo == "urbano":
		# catraca e cobrador logo depois da porta da frente
		var zc := zd - 1.6
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(-0.15, sill + 0.15, zc)), Vector3(0.3, 0.32, 0.4), 0.05, steel)
		for k in 3:
			var a := TAU * k / 3.0
			b.tube(PackedVector3Array([Vector3(-0.15, sill + 0.28, zc), Vector3(-0.15 + cos(a) * 0.32, sill + 0.28 + sin(a) * 0.05, zc + sin(a) * 0.08)]), PackedFloat32Array([0.018, 0.018]), steel, Color.WHITE, 6)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(-hw + 0.3, sill + 0.15, zc + 0.15)), Vector3(0.45, 0.3, 0.55), 0.04, shell)
		b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(-hw + 0.08, sill + 0.3, zc + 0.15)), Vector3(0.1, 0.6, 0.45), 0.03, fabric)
		_seat(p, Vector3(-hw + 0.32, fy, zc + 0.15), 0.47, "sentado", "cobrador", -PI * 0.5)
		z0 = zc - 0.8
	# bancos em fileiras (pula as portas do meio)
	var pitch := float(def.get("passo_banco", 0.8 if tipo != "rodoviario" else 0.95))
	var xs := [hw - 0.28, hw - 0.74, -(hw - 0.74), -(hw - 0.28)]
	var z := z0
	var rows := 0
	while z > zr + 0.7:
		var at_door := false
		for dz: float in doors:
			if absf(z - float(dz)) < 0.75 and float(dz) < zd - 1.0:
				at_door = true
		for k in xs.size():
			var x: float = xs[k]
			if at_door and x < 0.0:
				continue
			# assento escondido no casco; encosto e alça aparecem pelas janelas
			b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(x, sill + 0.22, z - 0.26)), Vector3(0.43, 0.6 if tipo != "rodoviario" else 0.78, 0.1), 0.035, fabric)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(x, sill + (0.54 if tipo != "rodoviario" else 0.66), z - 0.32)), Vector3(0.43, 0.06, 0.12), 0.025, shell if tipo != "rodoviario" else fabric)
			if k == 1 or k == 2:
				b.cyl(Transform3D(Basis.IDENTITY, Vector3(x + (0.24 if x < 0.0 else -0.24), sill + 0.52, z - 0.32)), 0.014, 0.014, 0.1, steel, Color.WHITE, 6)
			_seat(p, Vector3(x, fy, z), 0.46, "sentado", "passageiro")
		# balaústre no corredor a cada duas fileiras (urbano e micro)
		if tipo != "rodoviario" and rows % 2 == 0:
			for x: float in [0.32, -0.32]:
				b.cyl(Transform3D(Basis.IDENTITY, Vector3(x, sill, z - 0.3)), 0.02, 0.02, head - sill, yellow, Color.WHITE, 8)
		z -= pitch
		rows += 1
	# corrimão no teto dos dois lados do corredor; quem vai em pé fica embaixo dele
	if tipo != "rodoviario":
		for x: float in [0.34, -0.34]:
			b.tube(PackedVector3Array([Vector3(x, head - 0.12, zd - 0.9), Vector3(x, head - 0.12, zr + 0.6)]), PackedFloat32Array([0.016, 0.016]), steel, Color.WHITE, 6)
		var zs := zd - 2.2
		while zs > zr + 1.2:
			_seat(p, Vector3(0.0, fy, zs), 0.0, "em_pe", "em_pe", PI * 0.5 if int(zs * 3) % 2 == 0 else -PI * 0.5)
			zs -= 1.1


static func _band(b: MeshBatch, sh: CarShape, side: float, z0: float, z1: float, y0: float, y1: float, off: float, mat: Material, col := Color.WHITE) -> void:
	## Faixa colada na lateral curva (janelas, frisos, saias, colunas).
	var rings: Array = []
	var n := maxi(int((z1 - z0) / 0.25), 2)
	for k in n + 1:
		var z := lerpf(z0, z1, k / float(n))
		var r := PackedVector3Array()
		for j in 5:
			var y := clampf(lerpf(y0, y1, j / 4.0), sh.ybot(z) + 0.01, sh.ytop(z) - 0.01)
			r.append(Vector3(side * (sh.side_x(z, y) + off), y, z))
		rings.append(r)
	b.loft(rings, mat, false, false, col, [], Vector3(side, 0, 0))


# ------------------------------------------------------------------ duas rodas, skate, barco

static func _moto(p: Parts, b: MeshBatch, def: Dictionary, color: Color, L: float, W: float, H: float) -> void:
	var paint := Mats.painted(color, 0.25, 0.4, 0.8)
	var black := Mats.painted(Color(0.06, 0.06, 0.07), 0.6)
	var chrome := Mats.painted(Color(0.75, 0.76, 0.78), 0.15, 0.9)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.82, 0.25)), Vector3(0.3, 0.22, 0.55), 0.08, paint)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.82, -0.28)), Vector3(0.28, 0.1, 0.6), 0.04, black)
	b.box_at(Vector3(0, 0.55, 0.0), Vector3(0.22, 0.32, 0.55), Mats.painted(Color(0.2, 0.2, 0.22), 0.4, 0.6))
	b.cyl(Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.35, 0.72)), 0.025, 0.025, 0.75, chrome, Color.WHITE, 8)
	b.box_at(Vector3(0, 1.08, 0.58), Vector3(0.7, 0.03, 0.03), black)
	b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.14, 0.42, -0.2)), 0.045, 0.045, 0.6, chrome, Color.WHITE, 8)
	var fl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.12
	fl.mesh = sm
	fl.material_override = p.head_mat
	fl.position = Vector3(0, 0.98, 0.72)
	p.root.add_child(fl)
	var tl := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.12, 0.05, 0.03)
	tl.mesh = tm
	tl.material_override = p.brake_mat
	tl.position = Vector3(0, 0.8, -0.6)
	p.root.add_child(tl)
	p.wheel_r = 0.3
	for wz: float in [0.68, -0.62]:
		var w := _wheel(0.3, 0.1, chrome)
		var holder := Node3D.new()
		holder.position = Vector3(-0.05, 0.3, wz)
		holder.add_child(w)
		p.root.add_child(holder)
		p.wheels.append(w)
		if wz > 0:
			p.front_wheels.append(holder)
	var estilo := String(def.get("estilo", "rua"))
	match estilo:
		"scooter":
			# escudo da frente e assoalho de pôr os pés
			b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.62, 0.5)), Vector3(0.42, 0.62, 0.1), 0.06, paint)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.36, 0.12)), Vector3(0.36, 0.06, 0.55), 0.03, black)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.62, -0.38)), Vector3(0.36, 0.34, 0.55), 0.1, paint)
		"trail":
			b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.72, 0.82)), Vector3(0.16, 0.03, 0.42), 0.015, paint)
			b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0, 0.95, -0.62)), Vector3(0.18, 0.03, 0.5), 0.015, paint)
			b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.13, 0.5, -0.45)), 0.04, 0.035, 0.5, black, Color.WHITE, 8)
		"entrega":
			var box_c := DB.col(def.get("cor_bau", "#c0392b"))
			b.box_at(Vector3(0, 0.88, -0.52), Vector3(0.36, 0.04, 0.34), black)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 1.1, -0.52)), Vector3(0.46, 0.42, 0.44), 0.04, Mats.painted(box_c, 0.45), box_c)
			b.box_at(Vector3(0, 1.1, -0.745), Vector3(0.3, 0.12, 0.01), Mats.painted(Color(0.95, 0.95, 0.95), 0.4))
		"policia":
			for k in 2:
				var smi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.08, 0.06, 0.06)
				smi.mesh = bm
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.6, 0.05, 0.05) if k == 0 else Color(0.05, 0.1, 0.6)
				mat.emission_enabled = true
				mat.emission = Color(1, 0.1, 0.1) if k == 0 else Color(0.15, 0.3, 1.0)
				mat.emission_energy_multiplier = 0.0
				smi.material_override = mat
				smi.position = Vector3((-1 if k == 0 else 1) * 0.16, 1.12, 0.58)
				p.root.add_child(smi)
				p.siren.append(smi)
			for s2: float in [-1.0, 1.0]:
				b.rbox(Transform3D(Basis.IDENTITY, Vector3(s2 * 0.24, 0.62, -0.38)), Vector3(0.16, 0.3, 0.42), 0.05, Mats.painted(Color(0.95, 0.95, 0.95), 0.35))
	p.seat_driver = Vector3(0, 0.82, -0.2)
	p.exit_left = Vector3(0.8, 0, 0)
	_seat(p, Vector3(0, 0, -0.15), 0.8, "dirigir", "motorista")
	if estilo != "entrega" and int(def.get("assentos", 2)) >= 2:
		_seat(p, Vector3(0, 0, -0.45), 0.86, "sentado", "passageiro")


static func _bike(p: Parts, b: MeshBatch, color: Color, L: float) -> void:
	var paint := Mats.painted(color, 0.3, 0.5)
	var black := Mats.painted(Color(0.06, 0.06, 0.07), 0.6)
	var pts := [Vector3(0, 0.34, -0.5), Vector3(0, 0.75, -0.18), Vector3(0, 0.78, 0.38), Vector3(0, 0.34, 0.52)]
	b.tube(PackedVector3Array([pts[0], pts[1]]), PackedFloat32Array([0.018, 0.018]), paint, Color.WHITE, 6)
	b.tube(PackedVector3Array([pts[1], pts[2]]), PackedFloat32Array([0.02, 0.02]), paint, Color.WHITE, 6)
	b.tube(PackedVector3Array([Vector3(0, 0.36, -0.05), pts[1]]), PackedFloat32Array([0.02, 0.02]), paint, Color.WHITE, 6)
	b.tube(PackedVector3Array([Vector3(0, 0.36, -0.05), pts[2]]), PackedFloat32Array([0.02, 0.02]), paint, Color.WHITE, 6)
	b.tube(PackedVector3Array([pts[2], pts[3]]), PackedFloat32Array([0.016, 0.016]), paint, Color.WHITE, 6)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.86, -0.2)), Vector3(0.12, 0.05, 0.24), 0.02, black)
	b.box_at(Vector3(0, 0.98, 0.36), Vector3(0.55, 0.025, 0.025), black)
	p.wheel_r = 0.34
	for wz: float in [0.52, -0.5]:
		var w := Node3D.new()
		var wb := MeshBatch.new()
		var segs := 20
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			var q0 := Vector3(0, sin(a0), cos(a0)) * 0.34
			var q1 := Vector3(0, sin(a1), cos(a1)) * 0.34
			wb.tube(PackedVector3Array([q0, q1]), PackedFloat32Array([0.018, 0.018]), black, Color.WHITE, 5)
		for k in 8:
			var a := TAU * k / 8.0
			wb.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, sin(a), cos(a)) * 0.33]), PackedFloat32Array([0.003, 0.003]), Mats.painted(Color(0.7, 0.7, 0.7), 0.3, 0.8), Color.WHITE, 3)
		var mi := MeshInstance3D.new()
		mi.mesh = wb.commit()
		w.add_child(mi)
		var holder := Node3D.new()
		holder.position = Vector3(0, 0.34, wz)
		holder.add_child(w)
		p.root.add_child(holder)
		p.wheels.append(w)
		if wz > 0:
			p.front_wheels.append(holder)
	p.seat_driver = Vector3(0, 0.86, -0.2)
	p.exit_left = Vector3(0.7, 0, 0)
	_seat(p, Vector3(0, 0, -0.15), 0.84, "dirigir", "motorista")


static func _skate(p: Parts, b: MeshBatch, color: Color, L: float, W: float) -> void:
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)), Vector3(0.21, 0.02, 0.8), 0.01, Mats.painted(color, 0.5))
	b.box_at(Vector3(0, 0.112, 0), Vector3(0.2, 0.004, 0.78), Mats.painted(Color(0.08, 0.08, 0.08), 0.95))
	p.wheel_r = 0.03
	for wz: float in [0.28, -0.28]:
		for s: float in [-1.0, 1.0]:
			var w := Node3D.new()
			var wb := MeshBatch.new()
			wb.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0, 0)), 0.03, 0.03, 0.03, Mats.painted(Color(0.95, 0.9, 0.7), 0.5), Color.WHITE, 10)
			var mi := MeshInstance3D.new()
			mi.mesh = wb.commit()
			w.add_child(mi)
			w.position = Vector3(s * 0.08, 0.03, wz)
			p.root.add_child(w)
			p.wheels.append(w)
	p.seat_driver = Vector3(0, 0.12, 0)
	p.exit_left = Vector3(0.5, 0, 0)
	_seat(p, Vector3(0, 0.12, 0), 0.0, "em_pe", "motorista")


static func _boat(p: Parts, b: MeshBatch, color: Color, L: float, W: float, H: float) -> void:
	var hull := PackedVector2Array([Vector2(-W * 0.5, 0.7), Vector2(-W * 0.42, 0.25), Vector2(0, 0.0), Vector2(W * 0.42, 0.25), Vector2(W * 0.5, 0.7)])
	b.extrude(Transform3D(Basis.IDENTITY, Vector3(0, 0, -L * 0.05)), hull, L * 0.9, Mats.painted(Color(0.95, 0.95, 0.93), 0.3, 0.1, 0.8), Color.WHITE, 0.05)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 0.5, L * 0.42)), Vector3(W * 0.6, 0.5, 0.9), 0.2, Mats.painted(Color(0.95, 0.95, 0.93), 0.3))
	b.box_at(Vector3(0, 0.71, 0), Vector3(W * 0.95, 0.03, L * 0.85), Mats.surface("madeira_clara"))
	b.box_at(Vector3(0, 0.55, 0), Vector3(W * 1.0, 0.1, L * 0.88), Mats.painted(color, 0.35))
	b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0, 1.0, 0.4)), Vector3(W * 0.8, 0.4, 0.04), 0.02, Mats.painted(GLASS_COL, 0.05, 0.4))
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.95, -L * 0.48)), Vector3(0.4, 0.6, 0.4), 0.06, Mats.painted(Color(0.1, 0.1, 0.11), 0.4))
	p.wheel_r = 0.0
	p.seat_driver = Vector3(0.3, 0.75, 0.0)
	p.exit_left = Vector3(W * 0.5 + 0.9, 0, 0)
	_seat(p, Vector3(0.3, 0.72, 0.0), 0.0, "em_pe", "motorista")
	for k in 4:
		_seat(p, Vector3((W * 0.3) * (1.0 if k % 2 == 0 else -1.0), 0.72, -0.6 - (k / 2) * 0.8), 0.32, "sentado", "passageiro", PI * 0.5 * (-1.0 if k % 2 == 0 else 1.0))
