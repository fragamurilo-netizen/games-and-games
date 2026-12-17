class_name VehicleBuilder
extends RefCounted
## Monta veículos a partir de data/vehicles.json: carroceria pelo perfil lateral (hatch, sedã,
## SUV, picape, táxi, viatura, ônibus), cabine de vidro com colunas e teto, rodas com pneu e
## calota, faróis, lanternas, para-choques, retrovisores, placa Mercosul, maçanetas e frisos.
## Também moto, bicicleta (com pedivela que gira), skate, prancha de surfe e lancha. Frente do veículo = +Z (igual às pessoas).
## Rodas ficam em nós separados (para girar); luzes têm materiais próprios (freio, farol, sirene).

const GLASS_COL := Color(0.1, 0.13, 0.17)
static var _glass_cache: Dictionary = {}
static var _shape_memo: Dictionary = {}     ## modelo -> buscas da pele já feitas
static var _bumper_memo: Dictionary = {}    ## modelo|ponta -> anéis do para-choque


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
	var crank: Node3D             # bicicleta: pedivela com os pedais (gira com a pedalada)
	var bars: Node3D              # bicicleta: guidão e garfo (esterçam)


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
			_bike(p, b, color, L, String(def.get("estilo", "")))
		"skate":
			_skate(p, b, color, L, W, float(def.get("rodinha_r", 0.03)))
		"prancha":
			_surfboard(p, b, color, L, W, float(def.get("alt", 0.07)))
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


## Raio dos cantos em planta e largura do teto em relação à cintura.
static func _section(profile: String) -> Vector2:
	match profile:
		"van": return Vector2(0.14, 0.94)
		"picape": return Vector2(0.17, 0.87)
		"suv": return Vector2(0.19, 0.86)
		"minivan", "perua": return Vector2(0.21, 0.83)
		"cupe": return Vector2(0.26, 0.72)
		"hatch": return Vector2(0.24, 0.8)
		_: return Vector2(0.22, 0.78)


## Casco convexo com quinas chanfradas e teto recuado conforme o perfil da cabine.
static func car_hull(def: Dictionary, size: Vector3, bottom: float) -> ConvexPolygonShape3D:
	var profile: Dictionary = def["lateral"] if def.has("lateral") else _profile(def.get("perfil", "sedan"), size.z, size.y)
	var cab: Array = profile["cab"]
	var pts := PackedVector3Array()
	var x := size.x * 0.49
	var z := size.z * 0.49
	var section := _section(def.get("perfil", "sedan"))
	var bevel := section.x * 0.65
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			for y: float in [bottom, size.y * 0.5]:
				pts.append(Vector3(side * x, y, end * (z - bevel)))
				pts.append(Vector3(side * (x - bevel), y, end * z))
		for i in 4:
			var w := x if i == 0 or i == 3 else x * section.y
			pts.append(Vector3(side * w, size.y * float(cab[i][1]), size.z * float(cab[i][0])))
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	hull.margin = 0.01
	return hull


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
	var roof_ratio := 0.8
	var u_cf := 0.2
	var u_cr := -0.33

	static func se(c: float, e: float) -> float:
		return 0.0 if absf(c) < 1e-6 else signf(c) * pow(absf(c), e)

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
			sm += cab_top(z + (k - 2) * 0.006 * L)
		var w := smoothstep(0.0, 0.05, minf(u - u_cr, u_cf - u))
		return maxf(lerpf(raw, sm / 5.0, w), ytop(z) - 0.03)

	func glass_pt(z: float, t: float) -> Vector3:
		## t = PI na borda de baixo do vidro à esquerda, PI/2 no meio do teto, 0 à direita.
		var y0 := ytop(z) - 0.03
		var y1 := yroof(z)
		var gb := side_x(z, y0) - 0.004
		# Vidro quase plano até a calha, chanfro curto e leve coroa no teto.
		var angle := minf(t, PI - t)
		var sign_x := 1.0 if t < PI * 0.5 else -1.0
		var top := gb * roof_ratio
		if angle <= ROOF_T:
			var u := angle / ROOF_T
			return Vector3(sign_x * lerpf(gb, top, u), lerpf(y0, y1, u * 0.94), z)
		var f := (angle - ROOF_T) / (PI * 0.5 - ROOF_T)
		var crown := 0.94 + 0.038 * minf(f * 10.0, 1.0) + 0.022 * f * (2.0 - f)
		return Vector3(sign_x * top * (1.0 - f), lerpf(y0, y1, crown), z)


	func top_y(z: float, x: float) -> float:
		## Altura da chapa de cima (capô, tampa do porta-malas) no afastamento x.
		var yb := ybot(z)
		var yt := ytop(z)
		var a := hw(z)
		var hh := (yt - yb) * 0.5
		var f := pow(maxf(1.0 - pow(minf(absf(x) / maxf(a, 0.01), 1.0), n_top), 0.0), 1.0 / n_top)
		return (yb + yt) * 0.5 + hh * f

	var memo: Dictionary = {}       ## resultados de end_z, guardados por modelo (a forma não muda com a cor)

	func end_z(e: float, x: float, y: float) -> float:
		## z da superfície na frente (e=1) ou na traseira (e=-1), na altura y e afastamento x.
		var key := Vector3(e, x, y)
		var hit: Variant = memo.get(key)
		if hit != null:
			return hit
		var z := _end_z(e, x, y)
		memo[key] = z
		return z

	func _end_z(e: float, x: float, y: float) -> float:
		var ax := absf(x)
		if _in(e * (L * 0.5 - 0.0005), y, ax):
			return e * L * 0.5
		# anda da ponta para dentro até entrar na pele (o bico é baixo: acima dele não há
		# carro, então a busca tem de ser em passos e só depois refinar)
		var lo := 0.0
		var hi := -1.0
		var m0 := 0.0
		while m0 < rc + 0.9:
			m0 += 0.035
			if _in(e * (L * 0.5 - m0), y, ax):
				hi = m0
				lo = m0 - 0.035
				break
		if hi < 0.0:
			return e * (L * 0.5 - rc - 0.9)
		for i in 9:
			var m := (lo + hi) * 0.5
			if _in(e * (L * 0.5 - m), y, ax):
				hi = m
			else:
				lo = m
		return e * (L * 0.5 - hi)

	var _qcache: Dictionary = {}

	func _q(z: float) -> Vector2:
		## ytop/ybot em z arredondado a 2 mm, guardados: a busca da pele chama isso milhares de vezes.
		var k := int(roundf(z * 500.0))
		var v: Variant = _qcache.get(k)
		if v == null:
			var zq := k / 500.0
			v = Vector2(ytop(zq), ybot(zq))
			_qcache[k] = v
		return v

	func _in(z: float, y: float, ax: float) -> bool:
		var q := _q(z)
		if y > q.x or y < q.y:
			return false
		var hh := maxf((q.x - q.y) * 0.5, 0.01)
		var r := clampf((y - (q.x + q.y) * 0.5) / hh, -1.0, 1.0)
		var n := n_top if r >= 0.0 else n_bot
		return hw(z) * pow(maxf(1.0 - pow(absf(r), n), 0.0), 1.0 / n) >= ax

	func plan_dir(e: float, x: float, z: float) -> Vector3:
		## Para fora, na planta, num ponto da ponta do carro.
		var cx := W * 0.5 - rc
		var czz := e * (L * 0.5 - rc)
		if e * z <= e * czz:
			return Vector3(signf(x), 0, 0)
		if absf(x) > cx:
			return Vector3(x - signf(x) * cx, 0, z - czz).normalized()
		return Vector3(0, 0, e)

	func outer_x(z: float, y: float) -> float:
		## Afastamento da pele do carro (chapa ou vidro) na altura y: onde vai um letreiro.
		if y <= ytop(z) - 0.01:
			return side_x(z, y)
		var y0 := ytop(z) - 0.03
		var y1 := yroof(z)
		if y >= y1:
			return 0.0
		var yf := clampf((y - y0) / maxf(y1 - y0, 0.01), 0.0, 1.0)
		var gb := side_x(z, y0) - 0.004
		return gb * lerpf(1.0, roof_ratio, minf(yf / 0.94, 1.0))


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
	var section := _section(base)
	sh.rc = section.x
	sh.roof_ratio = section.y
	sh.n_top = 9.0 if base in ["van", "picape", "suv"] else 7.0
	sh.n_bot = 11.0
	var mkey := "%s|%.3f|%.3f|%.3f" % [def.get("id", prof), L, W, H]
	if not _shape_memo.has(mkey):
		_shape_memo[mkey] = {}
	sh.memo = _shape_memo[mkey]
	p.wheel_r = float(def.get("roda", 0.31 if base != "suv" and base != "picape" else 0.36))
	sh.wr = p.wheel_r
	sh.arch = p.wheel_r + 0.06
	var half_base := float(def.get("entre_eixos", L * 2.0 * float(def.get("eixos", 0.32)))) * 0.5
	sh.axles = [half_base, -half_base] as Array[float]
	# a saia da carroceria desce até perto do chão (carro de verdade não mostra meia roda)
	var tall := base in ["suv", "picape", "van"] or H > 1.62
	sh.y_bot0 = minf(float(sh.low[0][1]) * H, p.wheel_r * (0.78 if tall else 0.6))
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
	var M := 36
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
	# Os anéis do vidro e das colunas coincidem nos dois lados da calha.
	var glass_angles: Array[float] = []
	for k in 6:
		glass_angles.append(PI - ROOF_T * k / 6.0)
	for k in 11:
		glass_angles.append(PI - ROOF_T - (PI - 2.0 * ROOF_T) * k / 10.0)
	for k in 6:
		glass_angles.append(ROOF_T * (5 - k) / 6.0)
	var g_rings: Array = []
	for z in cab_st:
		var r := PackedVector3Array()
		for angle in glass_angles:
			r.append(sh.glass_pt(z, angle))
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
	_roof(b, roof_rings, def, color)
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
			ra.append(0.042)
		b.tube(pa, ra, paint, color, 8)
		# coluna B
		var pb := PackedVector3Array()
		var rb := PackedFloat32Array()
		for k in 7:
			pb.append(_out(sh.glass_pt(z_b, lerpf(t0, t1, k / 6.0)), 0.01))
			rb.append(0.03)
		b.tube(pb, rb, black if four_doors else paint, Color.WHITE if four_doors else color, 8)
		# Travessas entre os vidros laterais das vans de passageiros.
		if base == "van" and not def.get("painel_traseiro", false):
			for k in [1, 2]:
				var post_z := lerpf(z_b, z_c, k / 3.0)
				var post := PackedVector3Array()
				for i in 3:
					post.append(_out(sh.glass_pt(post_z, lerpf(t0, t1, i * 0.5)), 0.008))
				b.tube(post, PackedFloat32Array([0.031, 0.031, 0.031]), black, Color.WHITE, 6)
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
		# Moldura acompanha a curva real do para-lama, inclusive junto à soleira.
		for axle: float in sh.axles:
			var lip := PackedVector3Array()
			var radii := PackedFloat32Array()
			for k in 21:
				var angle := PI * k / 20.0
				var z := axle + cos(angle) * sh.arch
				var y := sh.ybot(z) + 0.022
				lip.append(Vector3(side * (sh.side_x(z, y) + 0.002), y, z))
				radii.append(0.019 if tall else 0.009)
			b.tube(lip, radii, plastic if tall else paint, Color.WHITE if tall else color, 6)
		# Vinco de ombro começa na caixa traseira e sobe até a dianteira.
		var crease := PackedVector3Array()
		var widths := PackedFloat32Array()
		for i in 17:
			var f := i / 16.0
			var z := lerpf(sh.axles[1] + sh.arch, sh.axles[0] - sh.arch, f)
			var y := sh.ytop(z) - lerpf(0.17, 0.145, f)
			crease.append(Vector3(side * sh.side_x(z, y), y, z))
			widths.append(0.002 + sin(PI * f) * 0.009)
		b.tube(crease, widths, paint, color, 4)
		# portas: vincos e maçanetas na lateral
		var seams: Array[float] = [z_cf + 0.06, z_b]
		var rear_door: bool = four_doors and not def.get("painel_traseiro", false)
		var rear_edge := maxf(z_c - 0.04, z_b - 1.22) if base == "van" else z_c - 0.04
		if rear_door:
			seams.append(rear_edge)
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
		for hz: float in ([z_b + 0.14, rear_edge + 0.14] if rear_door else [z_b + 0.14]):
			var hy := sh.ytop(hz) - 0.11
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(side * (sh.side_x(hz, hy) + 0.008), hy, hz)), Vector3(0.025, 0.03, 0.15), 0.01, chrome)
		# retrovisor (peça separada: solta numa raspada de lado)
		var mz := z_cf - 0.06
		var mg := sh.glass_pt(mz, t0)
		var mb := MeshBatch.new()
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(side * (absf(mg.x) + 0.11), mg.y + 0.07, mz)), Vector3(0.13, 0.1, 0.08), 0.03, paint, color)
		mb.box_at(Vector3(side * (absf(mg.x) + 0.04), mg.y + 0.05, mz + 0.01), Vector3(0.08, 0.025, 0.04), black)
		_loose_piece(p, "esquerda" if side > 0.0 else "direita", "retrovisor", mb)
	_bumpers(p, sh, def, color, under)
	_front_rear(p, b, sh, def, base, chrome, black)
	_trim(b, sh, def, base, color, z_cf, z_cr, z_rf, z_rr, chrome, black, plastic)
	_accessories(p, b, sh, def, color, z_rf, z_rr, z_cr, chrome, black)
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
			tx.position = Vector3(s * (sh.outer_x(-0.1, 0.38 * H) + 0.012), 0.38 * H, -0.1)
			tx.rotation.y = PI * 0.5 * s
			tx.double_sided = false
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
			var w := _wheel(p.wheel_r, 0.21 + maxf(p.wheel_r - 0.31, 0.0) * 0.5, chrome, int(def.get("aro", absi(hash(String(def.get("id", "")))) % 4)))
			if s < 0:
				w.rotation.y = PI
			var holder := Node3D.new()
			holder.position = Vector3(s * (W * 0.5 - 0.135), p.wheel_r, wz)
			holder.add_child(w)
			p.root.add_child(holder)
			p.wheels.append(w)
			if wz > 0:
				p.front_wheels.append(holder)
	p.seat_driver = Vector3(W * 0.2, 0.45, 0.0)
	if not p.seats.is_empty():
		var s0: Dictionary = p.seats[0]
		p.seat_driver = (s0["p"] as Vector3) + Vector3(0, float(s0["h"]), 0)
	p.exit_left = Vector3(W * 0.5 + 0.65, 0.0, p.seat_driver.z + 0.12)


static func _bumpers(p: Parts, sh: CarShape, def: Dictionary, color: Color, under: Color) -> void:
	## Para-choques moldados na pele do carro: contornam a ponta até antes da caixa de roda,
	## com a parte de baixo em plástico escuro, e a placa Mercosul. Cada um é peça solta.
	var L := sh.L
	var paint := Mats.car_paint()
	var bh := float(def.get("para_choque_alt", 0.16))
	# perfil (fração da altura, quanto sai da pele, escuro?)
	var prof := [[0.0, -0.012, true], [0.03, 0.018, true], [0.2, 0.032, true], [0.27, 0.036, false], [0.6, 0.042, false], [0.86, 0.036, false], [0.97, 0.016, false], [1.0, -0.012, false]]
	for e: float in [1.0, -1.0]:
		var y0 := sh.ybot(e * (L * 0.5 - 0.02)) - 0.02
		var y1 := y0 + bh
		var az: float = sh.axles[0] if e > 0.0 else sh.axles[1]
		var z_lim := az + e * (sh.arch + 0.025)
		var arc := _plan_arc(sh, e, -0.01)
		var rings: Array = []
		var cols: Array = []
		var bkey := "%s|%.0f|%.3f|%.3f|%.3f|%.3f" % [def.get("id", ""), e, sh.L, sh.W, sh.H, bh]
		var memo_rings: Variant = _bumper_memo.get(bkey)
		if memo_rings != null:
			rings = memo_rings
			arc = PackedVector2Array()
			for r: PackedVector3Array in rings:
				var cc := PackedColorArray()
				for pr: Array in prof:
					cc.append(under.lightened(0.04) if pr[2] else color)
				cols.append(cc)
		for q in arc:
			if e * q.y < e * z_lim:
				continue
			var d := sh.plan_dir(e, q.x, q.y)
			var ring := PackedVector3Array()
			var cc := PackedColorArray()
			for pr: Array in prof:
				var y := lerpf(y0, y1, float(pr[0]))
				var z_here := sh.end_z(e, q.x, clampf(y, sh.ybot(q.y) + 0.03, sh.ytop(q.y) - 0.03)) if absf(q.x) < sh.W * 0.5 - sh.rc else q.y
				var base := Vector3(q.x, y, z_here)
				if absf(q.x) >= sh.W * 0.5 - sh.rc:
					# no canto: anda para dentro até achar a pele
					var ys := clampf(y, sh.ybot(q.y) + 0.03, sh.ytop(q.y) - 0.03)
					var lo := -0.05
					var hi := 0.5
					for it in 18:
						var m := (lo + hi) * 0.5
						var c := Vector3(q.x, ys, q.y) - d * m
						if absf(c.z) <= L * 0.5 and absf(c.x) <= sh.side_x(c.z, ys):
							hi = m
						else:
							lo = m
					base = Vector3(q.x, y, q.y) - d * hi
				ring.append(base + d * float(pr[1]))
				cc.append(under.lightened(0.04) if pr[2] else color)
			rings.append(ring)
			cols.append(cc)
		_bumper_memo[bkey] = rings
		var bb := MeshBatch.new()
		if rings.size() >= 2:
			bb.loft(rings, paint, false, false, color, cols)
		var fz := e * (L * 0.5 + 0.045)
		var py := lerpf(y0, y1, 0.55)
		var white := Mats.painted(Color(0.95, 0.95, 0.95), 0.4)
		bb.box_at(Vector3(0, py, fz), Vector3(0.4, 0.13, 0.012), white)
		bb.box_at(Vector3(0, py + 0.05, fz + e * 0.007), Vector3(0.4, 0.03, 0.004), Mats.painted(Color(0.1, 0.25, 0.6), 0.4))
		for side: float in [-1.0, 1.0]:
			bb.box_at(Vector3(side * 0.185, py, fz + e * 0.008), Vector3(0.009, 0.009, 0.004), Mats.painted(Color.DIM_GRAY, 0.4))
		var plastic := Mats.painted(Color(0.06, 0.06, 0.065), 0.7)
		if e > 0.0:
			# tomada de ar e faróis de neblina no para-choque da frente
			var nose := sh.W * 0.5 - sh.rc
			# Entradas laterais deixam a placa livre no centro.
			for side: float in [-1.0, 1.0]:
				var span := nose - 0.245
				var mid := Vector3(side * (0.225 + span * 0.5), py - 0.012, fz - 0.006)
				bb.rbox(Transform3D(Basis.IDENTITY, mid), Vector3(span, bh * 0.48, 0.023), 0.012, plastic)
				for dy: float in [-0.014, 0.014]:
					bb.box_at(mid + Vector3(0, dy, 0.013), Vector3(span * 0.88, 0.006, 0.007), Mats.painted(Color(0.22, 0.23, 0.24), 0.45, 0.5))
			for s: float in [-1.0, 1.0]:
				bb.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * nose * 1.05, lerpf(y0, y1, 0.3), fz - 0.03)), 0.035, 0.035, 0.02, Mats.painted(Color(0.85, 0.87, 0.9), 0.1, 0.6), Color.WHITE, 12)
		else:
			# escapamento saindo debaixo do para-choque, do lado direito
			var chrome := Mats.painted(Color(0.7, 0.71, 0.72), 0.2, 0.9)
			var ex := Vector3(-sh.W * 0.27, y0 + 0.035, -L * 0.5 + 0.1)
			bb.cyl(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), ex), 0.032, 0.032, 0.14, chrome, Color.WHITE, 12, false)
			bb.cyl(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), ex + Vector3(0, 0, -0.005)), 0.024, 0.024, 0.14, plastic, Color.WHITE, 10, true)
		var region := "frente" if e > 0.0 else "tras"
		_loose_piece(p, region, "para_choque", bb)
		var bumper: Node3D = p.loose[region].back()
		# A inscrição acompanha a peça mesmo quando o para-choque se solta.
		for header in [false, true]:
			var label := Label3D.new()
			label.name = "pais" if header else "placa"
			label.font = preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
			label.font_size = 80
			label.outline_size = 0
			label.text = "BRASIL" if header else ""
			label.modulate = Color.WHITE if header else Color(0.035, 0.04, 0.055)
			label.pixel_size = 0.00035 if header else 0.00125
			label.position = Vector3(0, py + (0.05 if header else -0.013), fz + e * 0.012)
			label.rotation.y = 0.0 if e > 0 else PI
			label.double_sided = false
			label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			label.visibility_range_end = 140.0
			bumper.add_child(label)


static func _end_patch(b: MeshBatch, sh: CarShape, e: float, x0: float, x1: float, y0: float, y1: float, off: float, mat: Material, col := Color.WHITE, nx := 8, ny := 3) -> void:
	## Peça fina colada na pele da ponta do carro (farol, lanterna, grade), seguindo a curva.
	var rings: Array = []
	for i in nx + 1:
		var x := lerpf(x0, x1, i / float(nx))
		var r := PackedVector3Array()
		for j in ny + 1:
			var y := lerpf(y0, y1, j / float(ny))
			var z := sh.end_z(e, x, y)
			r.append(Vector3(x, y, z) + sh.plan_dir(e, x, z) * off)
		rings.append(r)
	b.loft(rings, mat, false, false, col, [], Vector3(signf(x0 + x1) * 0.3, 0, e))


static func _front_rear(p: Parts, b: MeshBatch, sh: CarShape, def: Dictionary, base: String, chrome: Material, black: Material) -> void:
	## Faróis e lanternas que dobram a quina, grade com moldura e frisos, pisca, ré e emblema.
	var L := sh.L
	var W := sh.W
	var gloss := Mats.painted(Color(0.02, 0.02, 0.025), 0.1, 0.3)
	var bh := float(def.get("para_choque_alt", 0.16))
	var bump_top := sh.ybot(L * 0.5 - 0.02) - 0.02 + bh
	var nose_top := sh.ytop(L * 0.5 - 0.005)
	var hl_h := clampf(float(def.get("farol_alt", 0.11)), 0.06, 0.2)
	# o farol sobe pela curva do bico até perto da linha do capô
	var hy1 := maxf(nose_top, sh.ytop(L * 0.5 - 0.07) - 0.035) - 0.02
	var hy0 := maxf(hy1 - hl_h, bump_top + 0.012)
	var hl_w := float(def.get("farol_larg", 0.36)) * W / 1.75
	var edge := W * 0.5 - 0.05
	for s: float in [-1.0, 1.0]:
		var xa := s * edge
		var xb := s * (edge - hl_w)
		# Farol com fundo escuro, projetores individuais e assinatura de luz.
		var hb := MeshBatch.new()
		_end_patch(hb, sh, 1.0, xa + s * 0.012, xb - s * 0.012, hy0 - 0.012, hy1 + 0.01, 0.004, gloss)
		_end_patch(hb, sh, 1.0, xa, xb, hy0, hy1, 0.008, chrome)
		for f: float in [0.36, 0.72]:
			var cx := lerpf(xa, xb, f)
			var cy := lerpf(hy0, hy1, 0.46)
			var radius := minf(0.051, (hy1 - hy0) * 0.39)
			var center := Vector3(cx, cy, sh.end_z(1.0, cx, cy) + 0.012)
			var axis := Basis(Vector3.RIGHT, PI * 0.5)
			hb.cyl(Transform3D(axis, center), radius, radius, 0.006, gloss, Color.WHITE, 12, true)
			hb.cyl(Transform3D(axis, center + Vector3.BACK * 0.006), radius * 0.72, radius * 0.62, 0.006, p.head_mat, Color.WHITE, 12, true)
		_end_patch(hb, sh, 1.0, xa, lerpf(xa, xb, 0.18), hy0 - 0.03, hy0 - 0.014, 0.007, Mats.emissive(Color(1.0, 0.55, 0.1), 0.5), Color.WHITE, 3, 1)
		if def.get("led", false):
			_end_patch(hb, sh, 1.0, xa, xb, hy1 - 0.016, hy1 - 0.003, 0.015, Mats.emissive(Color(0.82, 0.93, 1.0), 1.2))
		_loose_piece(p, "frente", "farol", hb)
		if base == "picape" or def.get("cacamba", false):
			# picape: lanterna em pé na quina da caçamba
			var zb := -L * 0.5 + 0.06
			var ytb := sh.ytop(-L * 0.5 + 0.3)
			var bwb := sh.side_x(-L * 0.5 + 0.3, ytb - 0.03)
			var pb := MeshBatch.new()
			pb.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (bwb - 0.05), ytb + 0.1, zb - 0.034)), Vector3(0.09, 0.26, 0.014), 0.006, gloss)
			pb.box_at(Vector3(s * (bwb - 0.05), ytb + 0.14, zb - 0.042), Vector3(0.07, 0.15, 0.008), p.brake_mat)
			pb.box_at(Vector3(s * (bwb - 0.05), ytb + 0.03, zb - 0.042), Vector3(0.07, 0.06, 0.008), Mats.painted(Color(0.92, 0.92, 0.9), 0.1, 0.2))
			_loose_piece(p, "tras", "lanterna", pb)
			continue
		# lanterna: caixa, luz de freio e luz de ré branca na ponta de dentro
		var tail_top := sh.ytop(-L * 0.5 + 0.005) - 0.025
		var ty0 := maxf(tail_top - float(def.get("lanterna_alt", 0.13)), bump_top + 0.01)
		var tw := float(def.get("lanterna_larg", 0.34)) * W / 1.75
		var tb := MeshBatch.new()
		_end_patch(tb, sh, -1.0, xa + s * 0.01, xa - s * (tw + 0.01), ty0 - 0.01, tail_top + 0.01, 0.004, gloss)
		_end_patch(tb, sh, -1.0, xa, xa - s * tw * 0.72, ty0, tail_top, 0.008, p.brake_mat)
		_end_patch(tb, sh, -1.0, xa - s * tw * 0.74, xa - s * tw, ty0, tail_top, 0.008, Mats.painted(Color(0.92, 0.92, 0.9), 0.1, 0.2), Color.WHITE, 3, 2)
		_loose_piece(p, "tras", "lanterna", tb)
	# grade entre os faróis: moldura cromada, fundo preto e frisos
	var gx := edge - hl_w - 0.03
	var gy0 := bump_top + 0.008
	var gy1 := hy1 - 0.005
	if gx > 0.12 and gy1 - gy0 > 0.04:
		_end_patch(b, sh, 1.0, -gx - 0.012, gx + 0.012, gy0 - 0.01, gy1 + 0.01, 0.004, chrome, Color.WHITE, 8, 2)
		_end_patch(b, sh, 1.0, -gx, gx, gy0, gy1, 0.007, black, Color.WHITE, 8, 2)
		var grille := String(def.get("grade", "cromada"))
		if grille == "vertical":
			for k in 11:
				var x := lerpf(-gx * 0.9, gx * 0.9, k / 10.0)
				_end_patch(b, sh, 1.0, x - 0.008, x + 0.008, gy0, gy1, 0.013, chrome, Color.WHITE, 1, 4)
		else:
			var n_sl := 2 if grille == "simples" else clampi(int((gy1 - gy0) / 0.03), 1, 5)
			var finish := chrome if grille == "cromada" else Mats.painted(Color(0.19, 0.2, 0.22), 0.36, 0.5)
			for k in n_sl:
				var yk := lerpf(gy0, gy1, (k + 1.0) / (n_sl + 1.0))
				_end_patch(b, sh, 1.0, -gx * 0.96, gx * 0.96, yk - 0.006, yk + 0.006, 0.012, finish, Color.WHITE, 6, 1)
		# emblema (original, sem marca): oval cromado
		var ez := sh.end_z(1.0, 0.0, (gy0 + gy1) * 0.5)
		b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, (gy0 + gy1) * 0.5, ez + 0.014)), Vector3(0.05, 0.028, 0.008), chrome, Color.WHITE, 4, 12)
	# atrás: friso cromado entre as lanternas (sedã e perua) e emblema
	var tt := sh.ytop(-L * 0.5 + 0.005) - 0.06
	var inner := edge - float(def.get("lanterna_larg", 0.34)) * W / 1.75
	if inner > 0.15:
		_end_patch(b, sh, -1.0, -inner, inner, tt - 0.012, tt + 0.012, 0.007, chrome if base in ["sedan", "perua"] else gloss, Color.WHITE, 6, 1)
	b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, tt + 0.05, sh.end_z(-1.0, 0.0, tt + 0.05) - 0.01)), Vector3(0.045, 0.025, 0.008), chrome, Color.WHITE, 4, 12)


static func _trim(b: MeshBatch, sh: CarShape, def: Dictionary, base: String, color: Color, z_cf: float, z_cr: float, z_rf: float, z_rr: float, chrome: Material, black: Material, plastic: Material) -> void:
	## Acabamento: vinco do capô e do porta-malas, grelha do para-brisa e palhetas, soleira
	## escura entre as rodas, rack de teto (SUV, perua) e antena.
	var L := sh.L
	var seam := Mats.painted(Color(0.03, 0.03, 0.035), 0.6)
	# grelha do para-brisa (onde ficam as palhetas)
	var cw := PackedVector3Array()
	var cr := PackedFloat32Array()
	var zc := z_cf + 0.035
	var hwc := sh.side_x(zc, sh.ytop(zc) - 0.01)
	for k in 13:
		var x := lerpf(-hwc * 0.88, hwc * 0.88, k / 12.0)
		cw.append(Vector3(x, sh.top_y(zc, x) + 0.004, zc))
		cr.append(0.012)
	b.tube(cw, cr, plastic, Color.WHITE, 5)
	# palhetas deitadas no para-brisa
	var y_cf := sh.ytop(z_cf)
	var y_rf := sh.yroof(z_rf)
	for k in 2:
		var x0 := 0.1 + k * hwc * 0.85 - hwc * 0.62
		var f0 := 0.05
		var f1 := 0.11
		var a := Vector3(x0, lerpf(y_cf, y_rf, f0) + 0.02, lerpf(z_cf, z_rf, f0))
		var c := Vector3(x0 - hwc * 0.7, lerpf(y_cf, y_rf, f1) + 0.02, lerpf(z_cf, z_rf, f1))
		b.tube(PackedVector3Array([a, c]), PackedFloat32Array([0.008, 0.006]), black, Color.WHITE, 5)
	# vincos do capô (laterais e frente) e da tampa traseira
	var hood_len := L * 0.5 - z_cf
	for sd: float in [-1.0, 1.0]:
		var pl := PackedVector3Array()
		var rl := PackedFloat32Array()
		for k in 9:
			var z := lerpf(zc + 0.01, L * 0.5 - sh.rc * 0.6, k / 8.0)
			var x := sd * sh.hw(z) * 0.8
			pl.append(Vector3(x, sh.top_y(z, x) + 0.0015, z))
			rl.append(0.004)
		if hood_len > 0.35:
			b.tube(pl, rl, seam, Color.WHITE, 4)
	var trunk_len := z_cr + L * 0.5
	if trunk_len > 0.45 and base in ["sedan", "cupe"]:
		for sd: float in [-1.0, 1.0]:
			var pt := PackedVector3Array()
			var rt := PackedFloat32Array()
			for k in 7:
				var z := lerpf(z_cr - 0.05, -L * 0.5 + sh.rc * 0.5, k / 6.0)
				var x := sd * sh.hw(z) * 0.78
				pt.append(Vector3(x, sh.top_y(z, x) + 0.0015, z))
				rt.append(0.004)
			b.tube(pt, rt, seam, Color.WHITE, 4)
		var tl := PackedVector3Array()
		var trr := PackedFloat32Array()
		var zt := z_cr - 0.05
		for k in 9:
			var x := lerpf(-sh.hw(zt) * 0.78, sh.hw(zt) * 0.78, k / 8.0)
			tl.append(Vector3(x, sh.top_y(zt, x) + 0.0015, zt))
			trr.append(0.004)
		b.tube(tl, trr, seam, Color.WHITE, 4)
	# soleira escura entre as caixas de roda
	var front_arch: float = sh.axles[0] - sh.arch
	var rear_arch: float = sh.axles[1] + sh.arch
	for sd: float in [-1.0, 1.0]:
		var rings: Array = []
		for k in 13:
			var z := lerpf(rear_arch + 0.02, front_arch - 0.02, k / 12.0)
			var r := PackedVector3Array()
			for j in 4:
				var y := sh.ybot(z) + 0.012 + 0.065 * j / 3.0
				r.append(Vector3(sd * (sh.side_x(z, y) + 0.003), y, z))
			rings.append(r)
		b.loft(rings, plastic, false, false, Color.WHITE, [], Vector3(sd, 0, 0))
	# rack de teto
	if def.get("rack", base == "suv" or String(def.get("perfil", "")) == "perua"):
		for sd: float in [-1.0, 1.0]:
			var t := PI - ROOF_T - 0.06 if sd > 0.0 else ROOF_T + 0.06
			var pr := PackedVector3Array()
			var rr := PackedFloat32Array()
			var za := z_rr + 0.06
			var zb := z_rf - 0.12
			for k in 9:
				var q := sh.glass_pt(lerpf(za, zb, k / 8.0), t)
				pr.append(q + Vector3(0, 0.055, 0))
				rr.append(0.014)
			b.tube(pr, rr, Mats.painted(Color(0.12, 0.12, 0.13), 0.4, 0.6), Color.WHITE, 6)
			for zz: float in [za + 0.03, zb - 0.03]:
				var q := sh.glass_pt(zz, t)
				b.rbox(Transform3D(Basis.IDENTITY, q + Vector3(0, 0.03, 0)), Vector3(0.04, 0.06, 0.08), 0.012, plastic)
	elif base in ["sedan", "hatch"]:
		# antena tubarão no fim do teto
		var q := sh.glass_pt(z_rr + 0.08, PI * 0.5)
		b.sphere(Transform3D(Basis.IDENTITY, q + Vector3(0, 0.02, 0)), Vector3(0.03, 0.035, 0.08), Mats.car_paint(), color, 4, 10, 0.0, 1.0)


## O teto panorâmico substitui a chapa central; o vidro já existe embaixo do teto.
## Mantém a curvatura da cabine nas duas longarinas e travessas.
static func _roof(b: MeshBatch, rings: Array, def: Dictionary, color: Color) -> void:
	var enamel := Mats.car_paint()
	var finish := DB.col(def["teto_contraste"]) if def.has("teto_contraste") else color
	# A tinta é opaca; o canal alfa identifica o teto sem separar outra superfície.
	finish.a = 0.75
	if not def.get("panoramico", false) or rings.size() < 6:
		b.loft(rings, enamel, false, false, finish)
		return
	var start := maxi(1, roundi(rings.size() * 0.13))
	var end := rings.size() - 1 - start
	b.loft(rings.slice(0, start + 1), enamel, false, false, finish)
	b.loft(rings.slice(end), enamel, false, false, finish)
	for i: int in [0, 8]:
		var strip := []
		for j in range(start, end + 1):
			strip.append((rings[j] as PackedVector3Array).slice(i, i + 3))
		b.loft(strip, enamel, false, false, finish)
	# Vedação em torno do vidro, sem cortar o vão central.
	var seal := Mats.painted(Color(0.04, 0.05, 0.06), 0.65)
	for j: int in [start, end]:
		var arc := (rings[j] as PackedVector3Array).slice(2, 9)
		b.tube(arc, PackedFloat32Array([0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011]), seal)


static func _accessories(p: Parts, b: MeshBatch, sh: CarShape, def: Dictionary, color: Color, z_rf: float, z_rr: float, z_cr: float, chrome: Material, black: Material) -> void:
	if def.get("aerofolio", false):
		var wing := MeshBatch.new()
		var on_roof: bool = def.perfil == "hatch"
		var z := z_rr + 0.045 if on_roof else -sh.L * 0.5 + 0.18
		var y := sh.yroof(z) if on_roof else sh.ytop(z)
		var half := sh.W * (0.34 if on_roof else 0.41)
		var rise := 0.06 if on_roof else 0.136
		for s: float in [-1.0, 1.0]:
			wing.rbox(Transform3D(Basis(Vector3.RIGHT, -0.26), Vector3(s * half * 0.68, y + rise * 0.4, z)), Vector3(0.046, rise + 0.076, 0.099), 0.017, black)
		wing.rbox(Transform3D(Basis(Vector3.RIGHT, 0.11), Vector3(0, y + rise, z - 0.045)), Vector3(half * 2.0, 0.056, 0.19), 0.026, Mats.car_paint(), color)
		_loose_piece(p, "tras", "aerofolio", wing)
	if def.get("santo_antonio", false):
		var z := z_cr - 0.2
		var x := sh.W * 0.395
		var y := sh.ytop(z)
		var top := sh.H - 0.02
		b.tube(PackedVector3Array([Vector3(-x, y, z), Vector3(-x, top - 0.09, z), Vector3(0.1-x, top, z), Vector3(x-0.1, top, z), Vector3(x, top-0.09, z), Vector3(x, y, z)]), PackedFloat32Array([0.04, 0.04, 0.04, 0.04, 0.04, 0.04]), chrome)
		for s: float in [-1.0, 1.0]:
			b.tube(PackedVector3Array([Vector3(x * s, y, z - 0.58), Vector3(x * s, top - 0.12, z)]), PackedFloat32Array([0.032, 0.032]), chrome)
	if def.get("bagageiro", false):
		var z := (z_rf + z_rr) * 0.5
		var y := sh.yroof(z)
		for side: float in [-1.0, 1.0]:
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, y + 0.06, z + side * 0.446)), Vector3(sh.W * 0.78, 0.044, 0.07), 0.018, black)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, y + 0.187, z)), Vector3(0.823, 0.236, 1.504), 0.112, black)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, y + 0.229, z)), Vector3(0.847, 0.185, 1.54), 0.09, Mats.painted(Color(0.26, 0.29, 0.32), 0.33, 0.34))


## Trama sarjada em coordenadas locais: acompanha o banco e não cintila ao afastar.
static var _trim_fabric: Dictionary = {}
static var _twill: Texture2D


static func _upholstery(tint: Color) -> Material:
	if _trim_fabric.has(tint):
		return _trim_fabric[tint]
	if not _twill:
		var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
		for j in 64:
			for i in 64:
				var weft := ((i / 4 + j / 4) % 4) < 2
				var strand := (j if weft else i) % 4
				var value := (0.96 if weft else 0.91) if strand in [1, 2] else 0.785
				image.set_pixel(i, j, Color(value, value, value))
		image.generate_mipmaps()
		_twill = ImageTexture.create_from_image(image)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _twill
	mat.albedo_color = tint
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 10.0
	mat.roughness = 0.88
	_trim_fabric[tint] = mat
	return mat


static func _cabin(p: Parts, b: MeshBatch, sh: CarShape, def: Dictionary, z_cf: float, z_cr: float, W: float, H: float) -> void:
	## Interior: forração, bancos com encosto de cabeça (fileiras até onde a cabine deixa),
	## painel com instrumentos e central, volante, câmbio e retrovisor. Registra os lugares.
	var tc := DB.col(def.get("interior", "#2b2d31"))
	var fabric := _upholstery(tc)
	var carpet := Mats.painted(tc.darkened(0.45), 0.95)
	var fabric2 := _upholstery(tc.lightened(0.1))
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
		b.box_at(Vector3(0, deck, (za + zb) * 0.5), Vector3(hw * 2.0, 0.012, zb - za + 0.002), carpet)
	var hw_in := sh.side_x((z_cf + z_cr) * 0.5, belt - 0.03) - 0.05
	# Referência em metros a partir do solo. O piso físico fica sob a forração
	# visual da cintura. Não elevar o banco de um cupê até a linha da janela.
	var footwell := clampf(sh.y_bot0 - (0.045 if H < 1.42 else 0.0), 0.14, 0.34)
	var cushion := clampf(H - 1.01, footwell + 0.15, footwell + 0.39)
	var x_d := minf(W * 0.225, hw_in - 0.23)
	var z_d := maxf(z_cf - float(def.get("banco_frente", 0.86)), z_cr + 0.42)
	var places := int(def.get("assentos", 5))
	var bench := places in [3, 15] and W >= 1.95
	if bench:
		x_d = minf(hw_in - 0.23, 0.53)
	var rows := int(def.get("fileiras", 3 if places > 5 else 2))
	var layout: Array = def.get("lugares_por_fileira", [])
	var pitch := float(def.get("passo_fileira", 0.82))
	if rows > 1:
		pitch = clampf((z_d - z_cr - 0.35) / (rows - 1), 0.71, pitch)
	var z := z_d
	var row := 0
	while row < rows and z - 0.3 > z_cr - 0.02:
		var room := sh.yroof(z - 0.28) - deck
		var back_h := clampf(room - 0.32, 0.18, 0.44)
		var count := (3 if bench else 2) if row == 0 else mini(3, places - p.seats.size())
		if row < layout.size():
			count = int(layout[row])
		if count <= 0:
			break
		var spread := minf(hw_in - 0.22, 0.47) if count == 3 else x_d
		if row == 0:
			spread = x_d
		var xs: Array = [spread, 0.0, -spread] if count == 3 else [spread, -spread]
		if count == 1:
			xs = [-spread]
		# No vidro inclinado a altura disponível muda com a fileira.
		var ceiling := minf(sh.yroof(z - 0.14), sh.yroof(z + 0.05)) - 0.055
		var seat_y := maxf(footwell + 0.13, minf(cushion, ceiling - 0.93))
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
			_seat(p, Vector3(x, footwell, z), seat_y - footwell, "dirigir" if role == "motorista" else "sentado", role)
			p.seats[-1]["ceiling"] = ceiling - footwell
			p.seats[-1]["foot_z"] = 0.59 if row == 0 else pitch - 0.22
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
	var driver: Dictionary = p.seats[0]
	var wc := Vector3(x_d, minf(deck + 0.085, footwell + float(driver["h"]) + 0.52), z_d + 0.37)
	driver["wheel_center"] = wc - (driver["p"] as Vector3)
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
	if not bench:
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
			var tz := float(pt.get("texto_z", -0.1))
			tx.position = Vector3(s * (sh.outer_x(tz, ty) + 0.02), ty, tz)
			tx.rotation.y = PI * 0.5 * s
			tx.double_sided = false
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


static var _wheel_cache: Dictionary = {}


static func _xcyl(b: MeshBatch, xa: float, xb: float, ra: float, rb: float, mat: Material, segs := 24, caps := false, col := Color.WHITE) -> void:
	## Cilindro deitado no eixo X, de xa (raio ra) até xb (raio rb), com xa > xb.
	b.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(xa, 0, 0)), ra, rb, xa - xb, mat, col, segs, caps)


static func _wheel(r: float, width: float, rim_mat: Material, style := 0) -> Node3D:
	## Roda com pneu de verdade (banda, ombro e flanco), aro com borda, raios que ficam dentro
	## do aro, cubo com porcas e disco de freio aparecendo entre os raios. O lado de fora é +X.
	## Quatro desenhos: 5 raios duplos, 6 raios largos, 10 raios finos e roda de ferro com calota.
	var n := Node3D.new()
	var key := "%.3f|%.3f|%d|%d" % [r, width, style, rim_mat.get_instance_id()]
	var mesh: ArrayMesh = _wheel_cache.get(key)
	if mesh == null:
		var b := MeshBatch.new()
		var tire := Mats.painted(Color(0.075, 0.075, 0.08), 0.88)
		var side := Mats.painted(Color(0.1, 0.1, 0.105), 0.8)
		var well := Mats.painted(Color(0.03, 0.03, 0.035), 0.9)
		var disc := Mats.painted(Color(0.42, 0.42, 0.43), 0.45, 0.8)
		var hw := width * 0.5
		var sh := minf(0.035, width * 0.16)
		var rr := r * (0.64 if r < 0.4 else 0.6)
		# pneu: flanco de dentro (fechado), banda e flanco de fora
		_xcyl(b, -hw + sh, -hw, r * 0.985, rr * 1.12, side, 28, true)
		# Três sulcos circunferenciais com ombros inclinados e fundo rebaixado.
		var edge := hw - sh
		var groove := edge * 0.075
		var start := edge
		for offset: float in [0.5, 0.0, -0.5]:
			var center := edge * offset
			_xcyl(b, start, center + groove, r, r, tire, 28)
			_xcyl(b, center + groove, center, r, r - 0.006, well, 28)
			_xcyl(b, center, center - groove, r - 0.006, r, well, 28)
			start = center - groove
		_xcyl(b, start, -edge, r, r, tire, 28)
		_xcyl(b, hw, hw - sh, rr * 1.1, r * 0.985, side, 28)
		# fundo do aro (escuro) e disco de freio
		_xcyl(b, hw - 0.06, hw - 0.07, rr * 0.98, rr * 0.98, well, 20, true)
		_xcyl(b, hw - 0.035, hw - 0.05, rr * 0.78, rr * 0.78, disc, 20, true)
		_xcyl(b, hw + 0.002, hw - 0.06, rr * 1.0, rr * 0.98, rim_mat, 24)
		# borda do aro
		var ring := PackedVector3Array()
		var rad := PackedFloat32Array()
		for k in 29:
			var a := TAU * k / 28.0
			ring.append(Vector3(hw - 0.004, cos(a) * rr * 1.03, sin(a) * rr * 1.03))
			rad.append(0.013)
		b.tube(ring, rad, rim_mat, Color.WHITE, 6)
		var hub := r * 0.17
		match style % 4:
			0, 1, 2:
				var cnt: int = [5, 6, 10][style % 4]
				var wd: float = [0.045, 0.07, 0.026][style % 4]
				var dbl := style % 4 == 0
				for k in cnt:
					for d: float in ([-0.13, 0.13] if dbl else [0.0]):
						var a := TAU * k / cnt + d
						var dirv := Vector3(0, cos(a), sin(a))
						var r0 := hub * 0.9
						var r1 := rr * 1.0
						var mid := dirv * (r0 + r1) * 0.5
						var bas := Basis(Vector3.RIGHT, a)
						# o raio sai do cubo (mais para fora) e entra no aro (mais para dentro)
						var tilt := Basis(Vector3.BACK.rotated(Vector3.RIGHT, a), -0.12)
						b.box(Transform3D(tilt * bas, Vector3(hw - 0.012, 0, 0) + mid), Vector3(0.02, r1 - r0, wd * (0.7 if dbl else 1.0)), rim_mat)
			3:
				# roda de ferro pintada com calota de plástico e furos
				var cap := Mats.painted(Color(0.72, 0.73, 0.75), 0.35, 0.4)
				_xcyl(b, hw - 0.002, hw - 0.014, rr * 0.96, rr * 0.96, cap, 24, true)
				for k in 8:
					var a := TAU * k / 8.0
					var c := Vector3(hw + 0.0, cos(a) * rr * 0.62, sin(a) * rr * 0.62)
					b.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), c), 0.022, 0.022, 0.004, well, Color.WHITE, 8)
		# cubo, porcas e emblema
		_xcyl(b, hw + 0.006, hw - 0.04, hub * 0.75, hub, rim_mat, 16, true)
		if style % 4 != 3:
			for k in 5:
				var a := TAU * k / 5.0
				var c := Vector3(hw + 0.012, cos(a) * hub * 0.55, sin(a) * hub * 0.55)
				b.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), c), 0.009, 0.009, 0.012, disc, Color.WHITE, 6)
		_xcyl(b, hw + 0.014, hw + 0.004, hub * 0.32, hub * 0.38, well, 12, true)
		mesh = b.commit()
		_wheel_cache[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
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

## Ao contrário da roda do carro, os dois lados são visíveis. Banda arredondada,
## sulcos, aros, raios, disco e cubo numa malha compartilhada pelo par raio/largura.
static func moto_spokes(def: Dictionary) -> int:
	var style := String(def.get("estilo", "rua"))
	if style in ["classica", "scrambler", "trail", "custom"] or def.get("retro", false):
		return 24
	return 6 if style in ["scooter", "ciclomotor"] else 9


static func _moto_wheel(r: float, width: float, spokes: int) -> Node3D:
	var key := "m|%.3f|%.3f|%d" % [r, width, spokes]
	var mesh: ArrayMesh = _wheel_cache.get(key)
	if not mesh:
		var b := MeshBatch.new()
		var rubber := Mats.painted(Color("#171719"), 0.84)
		var rim := Mats.painted(Color("#737881"), 0.31, 0.84)
		var dark := Mats.painted(Color("#2f3338"), 0.45, 0.63)
		var hw := width * 0.5
		var inner := r * 0.71
		_xcyl(b, hw * 0.3, -hw * 0.3, r, r, rubber, 32)
		for s: float in [-1.0, 1.0]:
			var profile := [Vector2(0.3, r), Vector2(0.35, r - 0.005), Vector2(0.395, r - 0.002), Vector2(0.69, r - 0.009), Vector2(0.92, r - 0.024), Vector2(1, r - 0.043), Vector2(0.87, inner)]
			for i in range(1, profile.size()):
				var a: Vector2 = profile[i] if s > 0 else profile[i - 1]
				var c: Vector2 = profile[i - 1] if s > 0 else profile[i]
				_xcyl(b, s * a.x * hw, s * c.x * hw, a.y, c.y, rubber, 32)
			var lip := PackedVector3Array()
			var rad := PackedFloat32Array()
			for j in 33:
				var angle := j * TAU / 32.0
				lip.append(Vector3(s * hw * 0.84, cos(angle) * inner, sin(angle) * inner))
				rad.append(0.011)
			b.tube(lip, rad, rim, Color.WHITE, 6)
		_xcyl(b, hw * 0.86, -hw * 0.86, inner, inner, dark, 32)
		_xcyl(b, hw, -hw, 0.043, 0.043, dark, 16, true)
		_xcyl(b, hw * 0.65, hw * 0.55, r * 0.42, r * 0.42, rim, 24, true)
		_xcyl(b, hw * 0.72, hw * 0.66, r * 0.24, r * 0.24, dark, 16, true)
		for i in spokes:
			var a := i * TAU / spokes
			var start := Vector3(0, 0.028 * cos(a), 0.028 * sin(a))
			var end := Vector3(0, inner * cos(a + 0.13), inner * sin(a + 0.13))
			var radii := PackedFloat32Array([0.004, 0.003]) if spokes > 10 else PackedFloat32Array([0.021, 0.011])
			b.tube(PackedVector3Array([start, end]), radii, rim, Color.WHITE, 5)
		mesh = b.commit()
		_wheel_cache[key] = mesh
	var wheel := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	wheel.add_child(mi)
	return wheel


## Garfo, paralama, farol, pisca e manoplas esterçam no suporte da roda, sem
## girar com o pneu. Origem local no eixo dianteiro; +Z aponta para a rua.
static func _moto_fork(p: Parts, holder: Node3D, def: Dictionary, tint: Color, rake: float, bars_y: float, width: float) -> void:
	var fork := MeshBatch.new()
	var style := String(def.get("estilo", "rua"))
	var sport := style == "esportiva"
	var split := sport or bool(def.get("farol_duplo", false))
	var rubber := Mats.painted(Color("#232529"), 0.68)
	var alloy := Mats.painted(Color("#b1b2b3"), 0.23, 0.86)
	var signal_mat := Mats.painted(Color("#f5a438"), 0.19)
	var r := p.wheel_r
	var y := bars_y - r
	var lamp_y := maxf(y - 0.1, r + 0.129)
	var high := bool(def.get("paralama_alto", style == "trail"))
	var fender := []
	for i in 15:
		var arc := lerpf(-0.9, 0.92, i / 14.0)
		var section := PackedVector3Array()
		for j in 7:
			var a := j * PI / 6
			var ry := r + 0.022 + 0.033 * sin(a) + (0.074 if high else 0.0)
			section.append(Vector3(0.081 * cos(a), ry * cos(arc), ry * sin(arc)))
		fender.append(section)
	fork.loft(fender, Mats.car_paint(), false, false, tint, [], Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.092
		var crown := Vector3(x, y, -rake)
		fork.tube(PackedVector3Array([Vector3(x, 0, 0), crown * 0.5 + Vector3(0.5 * x, 0, 0), crown]), PackedFloat32Array([0.029, 0.027, 0.02]), alloy)
		fork.tube(PackedVector3Array([crown, Vector3(side * width * 0.35, y + 0.042, -rake - 0.055)]), PackedFloat32Array([0.014, 0.014]), alloy)
		fork.box_at(Vector3(side * width * 0.422, y + 0.042, -rake - 0.055), Vector3(width * 0.17, 0.036, 0.038), rubber)
		fork.sphere(Transform3D(Basis.IDENTITY, Vector3(side * 0.148, lamp_y - 0.04, 0.012 - rake * 0.78)), Vector3(0.032, 0.018, 0.028), signal_mat, Color.WHITE, 4, 8)
		if split:
			fork.rbox(Transform3D(Basis(Vector3.BACK, side * 0.18), Vector3(side * 0.08, lamp_y, -rake * 0.78 + 0.074)), Vector3(0.142, 0.061, 0.077), 0.025, p.head_mat)
	fork.rbox(Transform3D(Basis.IDENTITY, Vector3(0, lamp_y, -rake * 0.78)), Vector3(0.35 if split else 0.237, 0.194, 0.164), 0.068, Mats.car_paint(), tint)
	if not split:
		fork.sphere(Transform3D(Basis.IDENTITY, Vector3(0, lamp_y, 0.081 - rake * 0.78)), Vector3(0.084, 0.084, 0.039), p.head_mat)
	var mi := MeshInstance3D.new()
	mi.name = "garfo"
	mi.mesh = fork.commit()
	holder.add_child(mi)
	_loose_add(p, "frente", mi)


static func _moto(p: Parts, b: MeshBatch, def: Dictionary, color: Color, L: float, W: float, H: float) -> void:
	var style := String(def.get("estilo", "rua"))
	var scooter := style in ["scooter", "ciclomotor"]
	var sportive := style == "esportiva"
	var cruiser := style == "custom"
	var road := style in ["classica", "scrambler", "trail", "custom"] or bool(def.get("retro", false))
	var paint := Mats.car_paint()
	var black := Mats.painted(Color("#1a1d22"), 0.64)
	var metal := Mats.painted(Color("#555860"), 0.38, 0.74)
	var chrome := Mats.painted(Color("#bec3c7"), 0.17, 0.92)
	var leather := _upholstery(DB.col(def.get("banco", "#282627")))
	p.wheel_r = float(def.get("roda", 0.27 if scooter else 0.30))
	var r := p.wheel_r
	var axle := float(def.get("entre_eixos", L * 0.65)) * 0.5
	var seat := float(def.get("altura_banco", 0.81 if not scooter else 0.765))
	var rear := -axle
	var driver := -L * (0.092 if cruiser else 0.06)
	var passenger := driver - 0.329
	var seats := int(def.get("assentos", 2))
	var rake := axle * (0.34 if cruiser else 0.196)
	var bars_y := minf(H - 0.045, seat + (0.204 if sportive else 0.336))
	var neck := Vector3(0, bars_y - 0.12, axle - rake)
	var spokes := moto_spokes(def)
	for front: bool in [true, false]:
		var tire_w := 0.104 if front else (0.184 if cruiser or sportive else 0.135)
		var w := _moto_wheel(r, tire_w, spokes)
		var holder := Node3D.new()
		holder.position = Vector3(0, r, axle if front else rear)
		holder.add_child(w)
		p.root.add_child(holder)
		p.wheels.append(w)
		if front:
			p.front_wheels.append(holder)
			_moto_fork(p, holder, def, color, rake, bars_y, W)
	# Selim, banco da garupa e suporte traseiro. O baú nunca toma o lugar de um passageiro.
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, seat - 0.045, driver)), Vector3(0.315, 0.094, 0.43), 0.046, leather)
	var passenger_h := maxf(seat + (0.108 if sportive else 0.053), 2.0 * r + 0.119)
	if seats == 2:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, passenger_h - 0.05, passenger)), Vector3(0.275, 0.099, 0.33), 0.045, leather)
	var tail_y := maxf(r * 2.0 + 0.092, passenger_h - 0.086)
	var tail_z := rear + 0.041
	# Cauda afilada abaixo dos dois bancos. Nas custom, o selim é mais baixo
	# que o topo do pneu; a chapa sobe só atrás, sem atravessar o piloto.
	var cowl := []
	for k in 12:
		var f := k / 11.0
		var z := lerpf(tail_z - 0.02, driver + 0.112, f)
		var top := lerpf(tail_y, seat - 0.052, smoothstep(0.21, 0.73, f))
		var half := 0.094 + 0.057 * sin(f * PI * 0.82)
		var depth := 0.042 + 0.065 * smoothstep(0.18, 0.89, f)
		var ring := PackedVector3Array()
		for j in 12:
			var angle := j * TAU / 12.0
			ring.append(Vector3(half * cos(angle), top - depth + sin(angle) * depth, z))
		cowl.append(ring)
	b.loft(cowl, paint, true, true, color)
	var tail := MeshBatch.new()
	tail.rbox(Transform3D(Basis.IDENTITY, Vector3(0, tail_y, tail_z - 0.042)), Vector3(0.18, 0.056, 0.067), 0.024, p.brake_mat)
	tail.box_at(Vector3(0, tail_y - 0.041, tail_z - 0.022), Vector3(0.231, 0.04, 0.052), black)
	_loose_piece(p, "tras", "lanterna", tail)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.117
		# Balança, quadro, amortecedores, pedaleiras e retrovisores.
		b.tube(PackedVector3Array([Vector3(x, r, rear), Vector3(x, r + 0.05, driver), Vector3(x, seat - 0.093, driver), Vector3(x, tail_y - 0.06, tail_z)]), PackedFloat32Array([0.026, 0.029, 0.022, 0.016]), metal)
		b.tube(PackedVector3Array([Vector3(x, r, rear), Vector3(x, tail_y - 0.082, rear + 0.182)]), PackedFloat32Array([0.025, 0.017]), chrome)
		b.box_at(Vector3(0.155 * side, r + 0.031, driver + 0.144), Vector3(0.115, 0.026, 0.05), black)
		var mirror := MeshBatch.new()
		var mount := Vector3(side * W * 0.316, bars_y + 0.025, axle - rake - 0.056)
		var tip := Vector3(side * W * 0.421, bars_y + 0.151, axle - rake - 0.008)
		mirror.tube(PackedVector3Array([mount, tip]), PackedFloat32Array([0.009, 0.008]), metal)
		mirror.sphere(Transform3D(Basis.IDENTITY, tip), Vector3(0.066, 0.042, 0.024), black, Color.WHITE, 5, 10)
		mirror.sphere(Transform3D(Basis.IDENTITY, tip - Vector3(0, 0, 0.016)), Vector3(0.058, 0.034, 0.013), chrome, Color.WHITE, 4, 10)
		_loose_piece(p, "esquerda" if side > 0 else "direita", "retrovisor", mirror)
	if scooter:
		var deck := r + 0.051
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, deck, 0.121)), Vector3(0.337, 0.066, 0.589), 0.026, black)
		b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.205), Vector3(0, (deck + neck.y) * 0.5, neck.z - 0.11)), Vector3(0.393, neck.y - deck + 0.07, 0.137), 0.061, paint, color)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, (deck + seat) * 0.5, driver - 0.115)), Vector3(0.36, seat - deck, 0.441), 0.094, paint, color)
		if def.get("cesta", false):
			var box := Vector3(0, bars_y - 0.289, axle + 0.071)
			for k in 5:
				b.box_at(box + Vector3(0, 0.042 * k - 0.086, 0.091), Vector3(0.285, 0.009, 0.009), black)
			for s: float in [-1.0, 1.0]:
				for j in 5:
					b.box_at(box + Vector3(s * 0.139, 0, j * 0.044 - 0.088), Vector3(0.009, 0.181, 0.009), black)
				b.box_at(box + Vector3(s * 0.139, 0.086, 0), Vector3(0.012, 0.011, 0.186), black)
				b.tube(PackedVector3Array([box + Vector3(s * 0.106, -0.083, -0.051), neck]), PackedFloat32Array([0.01, 0.009]), metal)
			b.box_at(box - Vector3(0, 0.09, 0), Vector3(0.289, 0.011, 0.186), black)
	else:
		var engine_y := (seat + r) * 0.5 - 0.027
		b.tube(PackedVector3Array([Vector3(0, seat - 0.083, driver), neck, Vector3(0, r + 0.032, 0.255), Vector3(0, r + 0.05, driver)]), PackedFloat32Array([0.049, 0.059, 0.035, 0.035]), metal)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, engine_y, 0.037)), Vector3(0.274, 0.307, 0.367), 0.077, metal)
		for i in 6:
			b.box_at(Vector3(0, engine_y + 0.024 * i, 0.067), Vector3(0.292, 0.009, 0.235), chrome if road else black)
		var tank := Vector3(0, seat + 0.024, neck.z * 0.469)
		b.sphere(Transform3D(Basis(Vector3.RIGHT, -0.107), tank), Vector3(0.182, 0.145, neck.z * 0.547), paint, color, 9, 18)
		b.cyl(Transform3D(Basis.IDENTITY, tank + Vector3(0, 0.137, 0)), 0.046, 0.04, 0.014, chrome)
		if sportive or style == "turismo":
			for s: float in [-1.0, 1.0]:
				var wing := Vector3(s * 0.166, engine_y + 0.077, 0.176)
				b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.409), wing), Vector3(0.054, 0.456, 0.377), 0.026, paint, color)
				for i in 3:
					b.box(Transform3D(Basis(Vector3.RIGHT, 0.31), wing + Vector3(0.028 * s, 0.038 * i, 0.012)), Vector3(0.009, 0.014, 0.172), black)
		if style == "trail" or style == "scrambler":
			b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, engine_y - 0.159, 0.085)), Vector3(0.326, 0.059, 0.371), 0.023, metal)
	# Escapamento e ponteira, elevados na scrambler e na trail.
	var high := style in ["trail", "scrambler"]
	var exhaust := Vector3(-0.192, r + (0.274 if high else 0.087), rear + 0.04)
	b.tube(PackedVector3Array([Vector3(-0.125, seat - 0.229, 0.161), Vector3(-0.159, r - 0.009, 0.214), Vector3(-0.179, r + 0.011, driver), exhaust]), PackedFloat32Array([0.026, 0.02, 0.031, 0.063]), chrome if road else metal)
	b.cyl(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), exhaust), 0.058, 0.049, 0.012, black)
	if def.get("bolha", false):
		# Bolha curvada, estreita no topo, com a borda inferior atrás do farol.
		var screen := []
		for i in 7:
			var f := i / 6.0
			var arc := PackedVector3Array()
			for j in 11:
				var u := (j - 5) * 0.2
				var y := lerpf(bars_y - 0.078, H - 0.055 * u * u, f)
				var z := neck.z + 0.078 - (y - bars_y) * 0.48 - 0.088 * u * u
				arc.append(Vector3(u * lerpf(0.177, 0.122, f), y, z))
			screen.append(arc)
		b.loft(screen, car_glass(Color(0.16, 0.24, 0.3), 0.44), false, false, Color.WHITE, [], Vector3.BACK)
	if def.get("malas", false) or style == "policia":
		for s: float in [-1.0, 1.0]:
			var bag := Vector3(s * 0.264, tail_y - 0.112, rear + 0.087)
			b.rbox(Transform3D(Basis.IDENTITY, bag), Vector3(0.19, 0.291, 0.456), 0.051, paint, color)
			b.rbox(Transform3D(Basis.IDENTITY, bag + Vector3(0, 0.083, 0)), Vector3(0.195, 0.025, 0.461), 0.012, black)
	if style == "entrega":
		var cargo := MeshBatch.new()
		var pos := Vector3(0, tail_y + 0.201, rear + 0.071)
		cargo.rbox(Transform3D(Basis.IDENTITY, pos), Vector3(0.49, 0.407, 0.456), 0.036, Mats.painted(DB.col(def.get("cor_bau", "#c0392b")), 0.45))
		cargo.box_at(pos - Vector3(0, 0, 0.229), Vector3(0.358, 0.083, 0.009), Mats.painted(Color.WHITE, 0.34))
		cargo.rbox(Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.137, 0)), Vector3(0.505, 0.025, 0.476), 0.012, black)
		_loose_piece(p, "tras", "bau", cargo)
	if style == "policia":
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
			smi.position = Vector3((-1 if k == 0 else 1) * 0.16, bars_y + 0.03, neck.z)
			p.root.add_child(smi)
			p.siren.append(smi)
	p.seat_driver = Vector3(0, seat, driver)
	p.exit_left = Vector3(W * 0.5 + 0.46, 0, driver)
	_seat(p, Vector3(0, 0, driver), seat, "dirigir", "motorista")
	if seats == 2:
		_seat(p, Vector3(0, 0, passenger), passenger_h, "sentado", "passageiro")


static func _bike(p: Parts, b: MeshBatch, color: Color, L: float, estilo := "") -> void:
	## Quadro diamante com tubos de verdade (superior, inferior, selim, garfo, balancins), selim,
	## guidão reto (urbana: com cesto e para-lamas; speed: guidão curvo e pneu fino) e pedivela
	## separado que gira com a pedalada.
	var paint := Mats.painted(color, 0.3, 0.5)
	var black := Mats.painted(Color(0.06, 0.06, 0.07), 0.6)
	var alu := Mats.painted(Color(0.72, 0.73, 0.75), 0.3, 0.8)
	var R := 0.34
	var thin := 0.012 if estilo == "speed" else 0.018
	var bb := Vector3(0, 0.3, -0.05)          # movimento central
	var seat_top := Vector3(0, 0.78, -0.2)
	var head_top := Vector3(0, 0.8, 0.36)
	var head_bot := Vector3(0, 0.62, 0.42)
	var rear := Vector3(0, R, -0.5)
	var front := Vector3(0, R, 0.52)
	var tb := func(a: Vector3, c: Vector3, r: float, m: Material) -> void:
		b.tube(PackedVector3Array([a, c]), PackedFloat32Array([r, r]), m, Color.WHITE, 8)
	tb.call(bb, seat_top, 0.019, paint)                       # tubo do selim
	tb.call(seat_top + Vector3(0, -0.03, 0.02), head_top, 0.017 if estilo != "urbana" else 0.0, paint)
	if estilo == "urbana":
		tb.call(bb + Vector3(0, 0.02, 0.04), head_bot + Vector3(0, 0.06, 0), 0.026, paint)   # quadro baixo
	tb.call(bb, head_bot, 0.022, paint)                       # tubo inferior
	tb.call(head_top, head_bot, 0.024, paint)                 # caixa de direção
	for sx: float in [-0.05, 0.05]:
		tb.call(bb + Vector3(sx, 0, 0), rear + Vector3(sx, 0, 0), 0.011, paint)           # balancim baixo
		tb.call(seat_top + Vector3(sx * 0.4, -0.04, 0), rear + Vector3(sx, 0, 0), 0.01, paint)   # balancim alto
	# selim e canote
	tb.call(seat_top, seat_top + Vector3(0, 0.08, 0.0), 0.013, alu)
	b.rbox(Transform3D(Basis.IDENTITY, seat_top + Vector3(0, 0.1, 0.02)), Vector3(0.14 if estilo != "speed" else 0.1, 0.045, 0.26), 0.02, black)
	# raios e aros
	p.wheel_r = R
	for wz: float in [front.z, rear.z]:
		var w := Node3D.new()
		var wb := MeshBatch.new()
		var segs := 24
		var tire := 0.014 if estilo == "speed" else 0.022
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			wb.tube(PackedVector3Array([Vector3(0, sin(a0), cos(a0)) * R, Vector3(0, sin(a1), cos(a1)) * R]), PackedFloat32Array([tire, tire]), black, Color.WHITE, 6)
			wb.tube(PackedVector3Array([Vector3(0, sin(a0), cos(a0)) * (R - 0.03), Vector3(0, sin(a1), cos(a1)) * (R - 0.03)]), PackedFloat32Array([0.007, 0.007]), alu, Color.WHITE, 4)
		for k in 16:
			var a := TAU * k / 16.0
			var hub := Vector3(0.025 * (1.0 if k % 2 == 0 else -1.0), 0, 0)
			wb.tube(PackedVector3Array([hub, Vector3(0, sin(a), cos(a)) * (R - 0.03)]), PackedFloat32Array([0.0018, 0.0018]), alu, Color.WHITE, 3)
		wb.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), 0.022, 0.022, 0.07, alu, Color.WHITE, 10)
		var mi := MeshInstance3D.new()
		mi.mesh = wb.commit()
		w.add_child(mi)
		var holder := Node3D.new()
		holder.position = Vector3(0, R, wz)
		holder.add_child(w)
		p.root.add_child(holder)
		p.wheels.append(w)
		if wz > 0:
			p.front_wheels.append(holder)
	# guidão e garfo: giram juntos em volta da caixa de direção
	var bars := Node3D.new()
	bars.name = "guidao"
	bars.position = head_top
	var gb := MeshBatch.new()
	var fk := front - head_top
	for sx: float in [-0.045, 0.045]:
		gb.tube(PackedVector3Array([head_bot - head_top + Vector3(sx * 0.5, 0, 0), fk + Vector3(sx, 0, 0)]), PackedFloat32Array([0.013, 0.01]), paint, Color.WHITE, 6)
	gb.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 0.12, -0.02), Vector3(0, 0.14, 0.06)]), PackedFloat32Array([0.014, 0.014, 0.014]), alu, Color.WHITE, 6)
	var hb := Vector3(0, 0.14, 0.06)
	if estilo == "speed":
		for sx: float in [-1.0, 1.0]:
			gb.tube(PackedVector3Array([hb, hb + Vector3(sx * 0.2, 0, 0), hb + Vector3(sx * 0.21, -0.02, 0.08), hb + Vector3(sx * 0.2, -0.12, 0.06), hb + Vector3(sx * 0.2, -0.14, -0.04)]), PackedFloat32Array([0.012, 0.012, 0.012, 0.012, 0.012]), black, Color.WHITE, 6)
	else:
		gb.tube(PackedVector3Array([hb + Vector3(-0.29, 0.0, -0.04), hb + Vector3(-0.1, 0, 0), hb + Vector3(0.1, 0, 0), hb + Vector3(0.29, 0.0, -0.04)]), PackedFloat32Array([0.012, 0.012, 0.012, 0.012]), alu, Color.WHITE, 6)
		for sx: float in [-1.0, 1.0]:
			gb.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), hb + Vector3(sx * 0.25, 0, -0.03)), 0.017, 0.017, 0.1, black, Color.WHITE, 8)
	if estilo == "urbana":
		# cesto na frente e para-lamas
		gb.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.2)), Vector3(0.34, 0.2, 0.26), 0.02, Mats.painted(Color(0.12, 0.12, 0.13), 0.5, 0.6))
		var fender := PackedVector3Array()
		var fr := PackedFloat32Array()
		for k in 9:
			var a := lerpf(0.3, 2.2, k / 8.0)
			fender.append(fk + Vector3(0, sin(a), cos(a)) * (R + 0.04))
			fr.append(0.02)
		gb.tube(fender, fr, paint, Color.WHITE, 6)
	var gmi := MeshInstance3D.new()
	gmi.mesh = gb.commit()
	bars.add_child(gmi)
	p.root.add_child(bars)
	p.bars = bars
	if estilo == "urbana":
		var rf := PackedVector3Array()
		var rr := PackedFloat32Array()
		for k in 9:
			var a := lerpf(PI - 0.2, PI + 1.7, k / 8.0)
			rf.append(rear + Vector3(0, -sin(a) * (R + 0.04), cos(a) * (R + 0.04)))
			rr.append(0.02)
		b.tube(rf, rr, paint, Color.WHITE, 6)
		b.rbox(Transform3D(Basis.IDENTITY, rear + Vector3(0, R + 0.08, 0.04)), Vector3(0.14, 0.015, 0.34), 0.008, alu)   # bagageiro
	# pedivela, coroa e pedais
	var crank := Node3D.new()
	crank.name = "pedivela"
	crank.position = bb
	var cb := MeshBatch.new()
	cb.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.06, 0, 0)), 0.09, 0.09, 0.006, alu, Color.WHITE, 18)
	for side: float in [1.0, -1.0]:
		var arm_end := Vector3(side * 0.085, 0, 0)
		var tip := Vector3(side * 0.085, -0.17 * side, 0)
		cb.tube(PackedVector3Array([arm_end, tip]), PackedFloat32Array([0.011, 0.009]), alu, Color.WHITE, 6)
		cb.rbox(Transform3D(Basis.IDENTITY, tip + Vector3(side * 0.05, 0, 0)), Vector3(0.09, 0.018, 0.07), 0.006, black)
	var cmi := MeshInstance3D.new()
	cmi.mesh = cb.commit()
	crank.add_child(cmi)
	p.root.add_child(crank)
	p.crank = crank
	p.seat_driver = seat_top + Vector3(0, 0.12, 0)
	p.exit_left = Vector3(0.7, 0, 0)
	_seat(p, Vector3(0, 0, -0.2), seat_top.y + 0.12, "pedalar", "motorista")


static func _skate(p: Parts, b: MeshBatch, color: Color, L: float, W: float, wr := 0.03) -> void:
	## Shape com nose e tail levantados, lixa por cima, trucks e rodinhas. Tudo fica num nó só
	## ("shape") para o kickflip girar a peça inteira debaixo do skatista.
	var deck := Node3D.new()
	deck.name = "shape"
	p.root.add_child(deck)
	var db := MeshBatch.new()
	var ply := Mats.painted(color, 0.5)
	var grip := Mats.painted(Color(0.08, 0.08, 0.08), 0.95)
	var metal := Mats.painted(Color(0.7, 0.71, 0.72), 0.3, 0.85)
	var y0 := wr * 2.0 + 0.055
	var flat := L * 0.62
	db.rbox(Transform3D(Basis.IDENTITY, Vector3(0, y0, 0)), Vector3(W, 0.014, flat), 0.007, ply)
	db.box_at(Vector3(0, y0 + 0.0075, 0), Vector3(W - 0.01, 0.002, flat - 0.01), grip)
	for s: float in [1.0, -1.0]:
		var kick := Transform3D(Basis(Vector3.RIGHT, -s * 0.32), Vector3(0, y0 + 0.028, s * (flat * 0.5 + L * 0.085)))
		db.rbox(kick, Vector3(W * 0.96, 0.014, L * 0.19), 0.03, ply)
		db.box(kick.translated_local(Vector3(0, 0.0075, 0)), Vector3(W * 0.9, 0.002, L * 0.18), grip)
		# truck
		var tz := s * L * 0.27
		db.rbox(Transform3D(Basis.IDENTITY, Vector3(0, y0 - 0.02, tz)), Vector3(0.06, 0.02, 0.07), 0.006, metal)
		db.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, wr, tz)), 0.009, 0.009, W * 0.92, metal, Color.WHITE, 8)
		db.tube(PackedVector3Array([Vector3(0, y0 - 0.02, tz), Vector3(0, wr + 0.01, tz)]), PackedFloat32Array([0.014, 0.012]), metal, Color.WHITE, 6)
	var dmi := MeshInstance3D.new()
	dmi.mesh = db.commit()
	deck.add_child(dmi)
	p.wheel_r = wr
	for wz: float in [L * 0.27, -L * 0.27]:
		for s: float in [-1.0, 1.0]:
			var w := Node3D.new()
			var wb := MeshBatch.new()
			wb.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), wr, wr, 0.035, Mats.painted(Color(0.95, 0.9, 0.7), 0.5), Color.WHITE, 12)
			var mi := MeshInstance3D.new()
			mi.mesh = wb.commit()
			w.add_child(mi)
			var holder := Node3D.new()
			holder.position = Vector3(s * (W * 0.46), wr, wz)
			holder.add_child(w)
			deck.add_child(holder)
			p.wheels.append(w)
			if wz > 0.0:
				p.front_wheels.append(holder)
	# a carroceria (lote comum) fica vazia; um sinal de "pé" ajuda a achar o skate no chão
	b.box_at(Vector3(0, 0.002, 0), Vector3(0.001, 0.001, 0.001), grip)
	p.seat_driver = Vector3(0, y0 + 0.01, 0)
	p.exit_left = Vector3(0.5, 0, 0)
	_seat(p, Vector3(0, y0 + 0.01, 0), 0.0, "skate", "motorista", -PI * 0.5)


static func _surfboard(p: Parts, b: MeshBatch, color: Color, L: float, W: float, T: float) -> void:
	## Prancha de surfe: contorno de verdade (bico fino na curta, redondo no pranchão), bordas
	## arredondadas, longarina, deck com parafina, três quilhas e o leash.
	var long := L > 2.5
	var poly := PackedVector2Array()
	var n := 28
	var pts_r: Array = []
	for k in n + 1:
		var u := float(k) / n              # 0 = rabeta, 1 = bico
		var wide := sin(PI * clampf(u * 0.9 + 0.06, 0.0, 1.0))
		var w := W * 0.5 * pow(wide, 0.55 if long else 0.75)
		if u < 0.08:
			w = maxf(w, W * 0.5 * (0.62 if long else 0.48) * (0.85 + u))
		if u > 0.97:
			w *= (1.0 - u) / 0.03 * (0.4 if not long else 0.8) + (0.0 if not long else 0.15)
		pts_r.append(Vector2(w, (u - 0.5) * L))
	for v: Vector2 in pts_r:
		poly.append(v)
	for k in range(pts_r.size() - 1, -1, -1):
		var v: Vector2 = pts_r[k]
		if v.x > 0.001:
			poly.append(Vector2(-v.x, v.y))
	var foam := Mats.painted(color, 0.25, 0.0, 0.6)
	var xf := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, T * 0.5 + 0.01, 0))
	b.extrude(xf, poly, T, foam, Color.WHITE, T * 0.45)
	# longarina e deck
	b.box_at(Vector3(0, T + 0.011, 0), Vector3(0.006, 0.002, L * 0.9), Mats.painted(Color(0.55, 0.42, 0.28), 0.6))
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, T + 0.012, -L * 0.36)), Vector3(W * 0.55, 0.008, L * 0.16), 0.004, Mats.painted(Color(0.1, 0.1, 0.11), 0.95))
	# quilhas (triquilha; pranchão: uma grande)
	var fin_m := Mats.painted(Color(0.12, 0.13, 0.15), 0.4)
	var fins: Array = [[0.0, 0.12, 0.16]] if long else [[0.0, 0.07, 0.11], [0.15, 0.1, 0.1], [-0.15, 0.1, 0.1]]
	for f: Array in fins:
		var fx := float(f[0]) * W
		var fz := -L * 0.5 + float(f[1]) * L * 0.5
		var hgt := float(f[2])
		var fp := PackedVector2Array([Vector2(-0.05, 0.0), Vector2(0.06, 0.0), Vector2(-0.03, -hgt), Vector2(-0.06, -hgt * 0.9)])
		var fxf := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(fx, 0.012, fz))
		b.extrude(fxf, fp, 0.008, fin_m, Color.WHITE, 0.002)
	# leash enrolado na rabeta
	b.tube(PackedVector3Array([Vector3(0, T + 0.015, -L * 0.48), Vector3(0.05, T + 0.02, -L * 0.52), Vector3(0.12, 0.02, -L * 0.5), Vector3(0.18, 0.012, -L * 0.42)]), PackedFloat32Array([0.006, 0.006, 0.006, 0.006]), Mats.painted(Color(0.08, 0.08, 0.1), 0.6), Color.WHITE, 5)
	p.wheel_r = 0.0
	p.seat_driver = Vector3(0, T + 0.02, 0)
	p.exit_left = Vector3(0.7, 0, 0)
	_seat(p, Vector3(0, T + 0.02, 0), 0.0, "surf_em_pe", "motorista", -PI * 0.5)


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
