class_name VehicleBuilder
extends RefCounted
## Monta veículos a partir de data/vehicles.json: carroceria pelo perfil lateral (hatch, sedã,
## SUV, picape, táxi, viatura, ônibus), cabine de vidro com colunas e teto, rodas com pneu e
## calota, faróis, lanternas, para-choques, retrovisores, placa Mercosul, maçanetas e frisos.
## Também moto, bicicleta (com pedivela que gira), skate, prancha de surfe e lancha. Frente do veículo = +Z (igual às pessoas).
## Rodas ficam em nós separados (para girar); luzes têm materiais próprios (freio, farol, sirene).

const Equipment = preload("res://scripts/vehicles/equipment.gd")
const GLASS_COL := Color(0.1, 0.13, 0.17)
static var _glass_cache := SharedCache.new()
static var _shape_memo := SharedCache.new()     ## modelo -> buscas da pele já feitas
static var _bumper_memo := SharedCache.new()    ## modelo|ponta -> anéis do para-choque


static func car_glass(tint := Color(0.16, 0.2, 0.24), alpha := 0.48) -> Material:
	## Vidro de veículo: dá para ver quem vai dentro (com insulfilm leve), reflete o céu.
	var key := "%s|%.2f" % [tint.to_html(), alpha]
	return _glass_cache.fetch(key, func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/shaders/vehicle_glass.gdshader")
		m.set_shader_parameter("tint", Color(tint.r, tint.g, tint.b, alpha))
		m.render_priority = 1
		return m)


## Lentes que o VehicleFold acende por instância: seta esquerda (-3), seta direita (-4) e ré (-5).
static var _lamps := SharedCache.new()


static func lamp(code: int) -> StandardMaterial3D:
	return _lamps.fetch(code, func() -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.86, 0.87, 0.87) if code == -5 else Color(0.9, 0.42, 0.08)
		m.roughness = 0.17
		return m)


static func blinker(side: float) -> StandardMaterial3D:
	return lamp(-3 if side > 0.0 else -4)


static func lamp_code(mat: Material) -> float:
	for code: int in [-3, -4, -5]:
		if lamp(code) == mat:
			return float(code)
	return 0.0


static func _seat(p: Parts, pos: Vector3, h: float, pose: String, role: String, yaw := 0.0) -> void:
	p.seats.append({"p": pos, "h": h, "pose": pose, "papel": role, "yaw": yaw})

class Parts:
	var roof_anchor := Vector3.ZERO
	var bed_anchor := Vector3.ZERO
	var root: Node3D
	var body: MeshInstance3D
	var wheels: Array = []        # Node3D (giram no eixo X)
	var front_wheels: Array = []  # esterçam
	var brake_mat: StandardMaterial3D
	var head_mat: StandardMaterial3D
	var siren: Array = []         # [MeshInstance3D vermelha, azul]
	var front_door_hinge := Vector3.ZERO  # eixo esquerdo na base do vidro
	var front_door_rear := 0.0            # coluna B
	var front_door_sill := 0.0
	var front_door_roof := Vector3.ZERO
	var door_cards: Array = []            # forro das portas da frente (abre com elas): [esquerda, direita]
	var cabin := Vector2.ZERO             # trecho aberto da carroceria (z de trás, z da frente)
	var steering: Node3D                  # volante: gira em Z, no eixo da coluna
	var dash := {}                        # onde ficam ponteiros e telas (DashLive)
	var eye := Vector3.ZERO               # olhos de quem dirige (frente = +Z)
	var seat_driver := Vector3.ZERO
	var exit_left := Vector3.ZERO
	var wheel_r := 0.31
	var loose := {}               # peças que soltam numa batida: região -> [Node3D]
	## lugares de quem vai dentro: {p: Vector3 (chão do lugar, local), h: altura do assento acima
	## desse chão (0 = em pé), yaw, pose, papel ("motorista", "passageiro", "cobrador"...)}
	var seats: Array = []
	var crank: Node3D             # bicicleta: pedivela com os pedais (gira com a pedalada)
	var bars: Node3D              # bicicleta e moto: guidão e garfo (esterçam)
	var steer_axis := Vector3.UP  # eixo da direção (inclinado na moto)
	var stand: Node3D             # moto: descanso lateral (baixa quando estacionada)
	var light_nodes: Array = []   # malhas dobradas (VehicleFold) com farol ou lanterna

	## Acende farol e freio deste veículo: nos materiais próprios (peça não dobrada) e nos
	## parâmetros por instância das malhas dobradas.
	func set_lights(head_e: float, brake_e: float) -> void:
		if head_mat:
			head_mat.emission_energy_multiplier = head_e
		if brake_mat:
			brake_mat.emission_energy_multiplier = brake_e
		for n: Variant in light_nodes:
			if is_instance_valid(n):
				(n as GeometryInstance3D).set_instance_shader_parameter("head_energy", head_e)
				(n as GeometryInstance3D).set_instance_shader_parameter("brake_energy", brake_e)

	## Setas (0 ou 1 de cada lado), ré e a defasagem do pisca. O shader pisca sozinho.
	func set_signals(left: float, right: float, reverse: float, phase: float) -> void:
		for n: Variant in light_nodes:
			if is_instance_valid(n):
				(n as GeometryInstance3D).set_instance_shader_parameter("signals", Vector4(left, right, reverse, phase))

	## Pó e barro deste veículo (0 = limpo, 1 = bem sujo): parâmetro por instância do material
	## dobrado em todas as malhas, menos as rodas (que giram).
	func set_dirt(amount: float) -> void:
		var skip := {}
		for w: Node in wheels:
			for c in w.get_children():
				skip[c] = true
		_set_dirt(root, amount, skip)

	func _set_dirt(n: Node, amount: float, skip: Dictionary) -> void:
		if n.has_meta(&"cabine"):
			return
		if n is MeshInstance3D and not skip.has(n):
			(n as MeshInstance3D).set_instance_shader_parameter("dirt", amount)
		for c in n.get_children():
			_set_dirt(c, amount, skip)


static func mount_equipment(p: Parts, mesh: ArrayMesh) -> void:
	var cargo := MeshInstance3D.new()
	cargo.name = "equipamento"
	cargo.mesh = mesh
	p.root.add_child(cargo)


static func build(def: Dictionary, color: Color, extra := {}) -> Parts:
	if def.has("carroceria_base"):
		var base := build(DB.vehicles[def.carroceria_base], color, extra)
		mount_equipment(base, Equipment.build(def.equipamento, base.roof_anchor, base.bed_anchor))
		return base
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
			MotoBuilder.build(p, b, def, color)
		"formula":
			FormulaBuilder.build(p, b, color, extra)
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
	p.body.mesh = b.commit(null, true)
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


## Quanto a linha da cintura sobe em relação ao perfil desenhado (fração da altura): carro atual
## tem porta alta e vidro baixo. Os antigos usam "cintura": 0 na ficha.
const CINTURA := {"sedan": 0.055, "hatch": 0.045, "cupe": 0.045, "suv": 0.025, "picape": 0.015, "perua": 0.045, "minivan": 0.02, "van": 0.0}


static func _raise_belt(pr: Dictionary, up: float) -> Dictionary:
	if up == 0.0:
		return pr
	var out := {"low": [], "cab": []}
	if pr.has("bed"):
		out["bed"] = pr["bed"]
	for q: Array in pr["low"]:
		out["low"].append([q[0], float(q[1]) + up * smoothstep(0.40, 0.57, float(q[1]))])
	for i in 4:
		var q: Array = pr["cab"][i]
		out["cab"].append([q[0], float(q[1]) + (up if i == 0 or i == 3 else 0.0)])
	return out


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

	var _line: PackedFloat32Array = []

	func ytop(z: float) -> float:
		## Linha do capô e da tampa, com os cantos do perfil arredondados (média numa janela que
		## encolhe perto das pontas, para o bico não baixar).
		if _line.is_empty():
			for i in 161:
				var u := lerpf(-0.4999, 0.4999, i / 160.0)
				var w := minf(0.045, 0.5 - absf(u))
				var sum := 0.0
				for q in 9:
					sum += poly_top(low, clampf(u + (q - 4) * 0.25 * w, -0.4999, 0.4999))
				_line.append(sum / 9.0 * H)
		var f := clampf(z / L + 0.5, 0.0, 1.0) * 160.0
		var i0 := mini(int(f), 159)
		return lerpf(_line[i0], _line[i0 + 1], f - i0)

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

	var _plan: PackedVector2Array = []

	func ring_plan() -> PackedVector2Array:
		## Seção da carroceria em (x, altura) de -1 a 1. Os pontos se espalham por igual na lateral e
		## no capô, para a escultura (CarSculpt) ter vértice onde curvar, e se juntam nas quinas.
		if _plan.is_empty():
			var ct := pow(0.5, 1.0 / n_top)
			var cb := pow(0.5, 1.0 / n_bot)
			var right: PackedVector2Array = []
			for k in 10:
				var y := -cb * (1.0 - k / 10.0)
				right.append(Vector2(pow(1.0 - pow(-y, n_bot), 1.0 / n_bot), y))
			for k in 11:
				var y := ct * k / 10.0
				right.append(Vector2(pow(1.0 - pow(y, n_top), 1.0 / n_top), y))
			for k in range(1, 8):
				var x := ct * (1.0 - k / 7.0)
				right.append(Vector2(x, pow(1.0 - pow(x, n_top), 1.0 / n_top)))
			_plan.append_array(right)
			for k in range(right.size() - 2, -1, -1):
				_plan.append(Vector2(-right[k].x, right[k].y))
			for k in range(1, 5):
				var x := lerpf(-cb, cb, k / 5.0)
				_plan.append(Vector2(x, -pow(1.0 - pow(absf(x), n_bot), 1.0 / n_bot)))
		return _plan

	func body_ring(z: float) -> PackedVector3Array:
		var yb := ybot(z)
		var yt := ytop(z)
		var a := hw(z)
		var yc := (yb + yt) * 0.5
		var hh := (yt - yb) * 0.5
		# A nervura do capô se desfaz antes da grelha, das emendas e do
		# para-brisa. Aproveita os vértices da chapa, sem linhas sobrepostas.
		var ridge := 0.0
		if not cab.is_empty() and z > u_cf * L:
			var t := (z - u_cf * L) / maxf(L * (0.5 - u_cf), 0.01)
			ridge = 0.018 * smoothstep(0.06, 0.28, t) * (1.0 - smoothstep(0.66, 0.92, t))
		var out := PackedVector3Array()
		for q in ring_plan():
			var s := q.y
			var u := q.x
			var y := yc + hh * s
			if s > 0.0 and ridge > 0.0:
				y += ridge * (0.65 + absf(u) * 0.55) * (1.0 - smoothstep(0.6, 0.77, absf(u)))
			out.append(Vector3(a * u, y, z))
		return out

	func cab_top(z: float) -> float:
		return poly_top(cab, clampf(z / L, u_cr, u_cf)) * H

	func yroof(z: float) -> float:
		var u := z / L
		var raw := cab_top(z)
		# Para-brisa e teto se encontram numa curva, e o teto arqueia de leve de ponta a ponta.
		var room := minf(u - u_cr, u_cf - u)
		var span := minf(0.032, room * 0.8)
		var sm := 0.0
		for k in 7:
			sm += cab_top(z + (k - 3) * 0.333 * span * L)
		var along := clampf((u - u_cr) / maxf(u_cf - u_cr, 0.01), 0.0, 1.0)
		var bow := 0.016 * H * sin(PI * along) * smoothstep(0.0, 0.1, room)
		return maxf(sm / 7.0 + bow if room > 0.0 else raw, ytop(z) - 0.03)

	func glass_ratio(z: float) -> float:
		# O para-brisa ocupa a largura da base e estreita até a calha.
		var edge := float(cab[1][0]) * L
		var along := clampf((u_cf * L - z) / maxf(u_cf * L - edge, 0.01), 0.0, 1.0)
		return lerpf(1.0, roof_ratio, along)

	func glass_pt(z: float, t: float) -> Vector3:
		## t = PI na borda de baixo do vidro à esquerda, PI/2 no meio do teto, 0 à direita.
		var y0 := ytop(z) - 0.03
		var y1 := yroof(z)
		var gb := side_x(z, y0) - 0.004
		# Vidro quase plano até a calha, chanfro curto e leve coroa no teto.
		var angle := minf(t, PI - t)
		var sign_x := 1.0 if t < PI * 0.5 else -1.0
		var top := gb * glass_ratio(z)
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
		return gb * lerpf(1.0, glass_ratio(z), minf(yf / 0.94, 1.0))


const ROOF_T := 0.694   # ângulo da borda do teto (acima dele é chapa, abaixo é janela)


static func _car(p: Parts, b: MeshBatch, def: Dictionary, prof: String, color: Color, L: float, W: float, H: float, extra: Dictionary) -> void:
	var paint := Mats.car_paint()
	var glass := car_glass(DB.col(def.get("vidro", "#1c242b")), float(def.get("vidro_alfa", 0.60)))
	var black := Mats.painted(Color(0.05, 0.05, 0.06), 0.55)
	var chrome := Mats.painted(Color(0.78, 0.79, 0.8), 0.12, 0.95)
	var plastic := Mats.painted(Color(0.1, 0.1, 0.11), 0.65)
	var under := Color(0.07, 0.07, 0.08)
	var base := "sedan" if prof in ["taxi", "viatura"] else prof
	var pr := _raise_belt(def["lateral"] if def.has("lateral") else _profile(base, L, H), float(def.get("cintura", CINTURA.get(base, 0.05))))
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
	sh.memo = _shape_memo.store(mkey, {})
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
	var four_doors := int(def.get("portas", 2 if base in ["hatch", "picape", "cupe"] else 4)) >= 4
	var z_b := lerpf(z_rf, z_rr, float(def.get("coluna_b", 0.42 if four_doors else 0.62)))
	var c_len := {"sedan": 0.42, "suv": 0.16, "hatch": 0.2, "picape": 0.06}
	var z_c := z_rr + float(def.get("coluna_c", c_len.get(base, 0.2))) * (z_rf - z_rr)
	var rear_door: bool = four_doors and not def.get("painel_traseiro", false)
	var rear_edge := maxf(z_c - 0.04, z_b - 1.22)
	if rear_door and base != "van":
		# A tampa do porta-malas pode começar bem atrás do teto. A porta
		# acompanha a caixa de roda e a divisão entre as duas fileiras.
		rear_edge = maxf(z_cr + 0.12, sh.axles[1] + sh.arch * 0.72)
		if not def.has("coluna_b"):
			z_b = minf(z_rf - 0.085, lerpf(z_cf + 0.06, rear_edge, 0.545))
		z_c = minf(z_c, rear_edge + 0.055)
	if def.get("painel_traseiro", false):
		z_c = z_b + 0.02         # furgão: atrás do motorista é chapa, sem janela
	# As duas portas seguem os vincos do perfil, inclusive nas cabines curtas.
	var hinge_z := z_cf + 0.06
	p.front_door_hinge = Vector3(sh.hw(hinge_z), sh.ytop(z_b) - 0.03, hinge_z)
	p.front_door_rear = z_b
	p.front_door_sill = sh.y_bot0 + 0.05
	p.front_door_roof = sh.glass_pt(z_rf, ROOF_T)
	_cabin(p, sh, def, color, z_cf, z_cr, W, H)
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
	for z: float in [z_cf, z_cr, z_rf, z_rr, z_cf - 0.03, z_cr + 0.03, p.cabin.x, p.cabin.y]:
		zs.append(z)
	zs.sort()
	var st: Array[float] = []
	for z in zs:
		if st.is_empty() or z - st[-1] > 0.006:
			st.append(z)
	# carroceria de baixo (anel fechado por estação; parte de baixo escura)
	var rings: Array = []
	var cols: Array = []
	var cc := PackedColorArray()
	for q in sh.ring_plan():
		cc.append(under if q.y < -0.88 else color)
	for z in st:
		rings.append(sh.body_ring(z))
		cols.append(cc)
	b.loft(rings, paint, true, false, color, cols)
	_open_cabin(b, sh, paint, p.cabin)
	# pontas em anéis até o centro: a chapa acompanha o arco do bico e da traseira
	for e: float in [1.0, -1.0]:
		var rim: PackedVector3Array = rings[-1] if e > 0.0 else rings[0]
		var mid := Vector3(0, (sh.ytop(e * L * 0.5) + sh.ybot(e * L * 0.5)) * 0.5, e * L * 0.5)
		var cap: Array = []
		for f: float in [1.0, 0.9, 0.75, 0.55, 0.3, 0.02]:
			var ring := PackedVector3Array()
			for q in rim:
				ring.append(mid + (q - mid) * f)
			cap.append(ring)
		b.loft(cap, paint, true, false, color, [], Vector3(0, 0, e))
	# cabine de vidro, teto pintado e colunas
	var cab_st: Array[float] = []
	for z in st:
		if z >= z_cr - 1e-4 and z <= z_cf + 1e-4:
			cab_st.append(z)
	var open_top: bool = def.get("conversivel", false)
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
		if open_top and z < z_rf - 0.004:
			continue            # sem capota: só o para-brisa
		var r := PackedVector3Array()
		for angle in glass_angles:
			r.append(sh.glass_pt(z, angle))
		g_rings.append(r)
	b.loft(g_rings, glass, false)
	var roof_rings: Array = []
	for z in cab_st:
		if open_top or z < z_rr - 0.04 or z > z_rf + 0.015:
			continue
		var r := PackedVector3Array()
		# O teto desce um palmo pela lateral: é a calha acima das janelas.
		for i in 13:
			var angle := PI - ROOF_T - (PI - 2.0 * ROOF_T) * clampf((i - 1) / 10.0, 0.0, 1.0)
			if i == 0:
				angle = PI - ROOF_T * 0.86
			elif i == 12:
				angle = ROOF_T * 0.86
			var q := sh.glass_pt(z, angle)
			r.append(Vector3(q.x + signf(q.x) * 0.014, q.y + (0.011 if i > 0 and i < 12 else 0.0), q.z))
		roof_rings.append(r)
	if open_top:
		_open_top(b, sh, def, z_rf, p.cabin.x, z_cr, paint, black, color)
	else:
		b.loft(roof_rings, paint, false, false, DB.col(def.cor_teto) if def.has("cor_teto") else color)
	for side: float in [-1.0, 1.0]:
		var t0 := PI if side < 0.0 else 0.0
		var t1 := PI - ROOF_T if side < 0.0 else ROOF_T
		# coluna A (acompanha a borda do para-brisa)
		var pa := PackedVector3Array()
		var ra := PackedFloat32Array()
		for k in 9:
			var f := k / 8.0
			# A borda já sobe com o perfil do vidro. Interpolar também a
			# altura da seção fazia a coluna descer em arco nas picapes.
			pa.append(_out(sh.glass_pt(lerpf(z_cf, z_rf, f), t1), 0.009))
			ra.append(lerpf(0.031, 0.026, f))
		b.tube(pa, ra, paint, color, 8)
		if not open_top:
			_side_posts(b, sh, def, base, side, [z_b, z_c, rear_edge], cab_st, four_doors, rear_door, paint, black, color)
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
		# portas: vincos e maçanetas na lateral
		var seams: Array[float] = [z_cf + 0.06, z_b]
		if rear_door:
			seams.append(rear_edge)
		for zs_: float in seams:
			var ps := PackedVector3Array()
			var rs := PackedFloat32Array()
			var sill := maxf(zs_, sh.axles[1] + sh.arch + 0.05) if rear_door and zs_ == rear_edge else zs_
			var y0 := sh.ybot(sill) + 0.05
			var y1 := sh.ytop(zs_) - 0.03
			for k in 8:
				var f := k / 7.0
				var y := lerpf(y0, y1, f)
				var z := lerpf(sill, zs_, smoothstep(0.45, 1.0, f))
				ps.append(Vector3(side * (sh.side_x(z, y) + 0.001), y, z))
				rs.append(0.006)
			b.tube(ps, rs, black, Color.WHITE, 4)
		for hz: float in ([z_b + 0.14, rear_edge + 0.14] if rear_door else [z_b + 0.14]):
			var hy := sh.ytop(hz) - 0.11
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(side * (sh.side_x(hz, hy) + 0.008), hy, hz)), Vector3(0.025, 0.03, 0.15), 0.01, chrome)
		# retrovisor (peça separada: solta numa raspada de lado)
		var mz := z_cf - 0.06
		var mg := sh.glass_pt(mz, t0)
		var mb := MeshBatch.new()
		# A haste entra na porta sob o vidro, acompanhando o recuo da cabine.
		# O espelho fica levemente virado para o motorista.
		var w := clampf(W * 0.104, 0.16, 0.21)
		var anchor := Vector3(side * sh.side_x(mz, mg.y), mg.y, mz)
		var stem := Basis(Vector3.BACK, side * 0.35)
		mb.box(Transform3D(stem, anchor + Vector3(side * 0.038, 0.021, 0.012)), Vector3(0.12, 0.036, 0.055), black)
		var turn := Basis(Vector3.UP, side * 0.18)
		var center := anchor + Vector3(side * (w * 0.5 + 0.027), 0.08, 0)
		var shell := Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), center)
		mb.sphere(shell, Vector3(w * 0.5, 0.07, 0.055), paint, color, 4, 12, 0.0, 1.0)
		mb.sphere(shell, Vector3(w * 0.5, 0.015, 0.055), black, Color.WHITE, 2, 12, -1.0, 0.0)
		shell.origin -= turn.z * 0.011
		mb.sphere(shell, Vector3(w * 0.44, 0.007, 0.045), chrome, Color.WHITE, 2, 12, -1.0, 0.0)
		if def.get("led", false):
			var indicator := Transform3D(turn, center + turn * Vector3(side * 0.012, -0.01, 0.061))
			mb.box(indicator, Vector3(w * 0.45, 0.012, 0.015), blinker(side))
		_loose_piece(p, "esquerda" if side > 0.0 else "direita", "retrovisor", mb)
	_bumpers(p, sh, def, color, under)
	_front_rear(p, b, sh, def, base, chrome, black)
	_trim(b, sh, def, base, color, z_cf, z_cr, z_rf, z_rr, chrome, black, plastic)
	if base == "picape" or def.get("cacamba", false):
		var z0 := -L * 0.5 + 0.06
		var z1 := z_cr - 0.06
		var ytp := sh.ytop((z0 + z1) * 0.5)
		p.bed_anchor = Vector3(0, ytp + 0.012, (z0 + z1) * 0.5)
		var bw := sh.side_x((z0 + z1) * 0.5, ytp - 0.03)
		b.box_at(Vector3(0, ytp + 0.006, (z0 + z1) * 0.5), Vector3(bw * 2.0 - 0.12, 0.012, z1 - z0), black)
		for s: float in [-1.0, 1.0]:
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (bw - 0.03), ytp + 0.095, (z0 + z1) * 0.5)), Vector3(0.06, 0.33, z1 - z0), 0.025, paint, color)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, ytp + 0.13, z0)), Vector3(bw * 2.0 - 0.02, 0.26, 0.06), 0.025, paint, color)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, ytp + 0.13, z1)), Vector3(bw * 2.0 - 0.02, 0.26, 0.06), 0.025, paint, color)
	var roof_y := sh.yroof((z_rf + z_rr) * 0.5)
	var roof_z := (z_rf + z_rr) * 0.5
	p.roof_anchor = Vector3(0, roof_y + 0.011, roof_z)
	_dress(b, sh, def, [z_cf, z_cr, z_rf, z_rr, p.cabin.x], paint, black, chrome, color)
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
	_sculpt(p, b, sh, def, base)


## Acessórios de cada modelo: aerofólio, faixas de corrida, tomada de ar, estepe na traseira,
## santantônio, quebra-mato, faróis de milha, para-lama de borracha e escapamentos.
static func _dress(b: MeshBatch, sh: CarShape, def: Dictionary, at: Array, paint: Material, black: Material, chrome: Material, color: Color) -> void:
	var L := sh.L
	var W := sh.W
	var z_cf: float = at[0]
	var z_cr: float = at[1]
	var z_rr: float = at[3]
	var wing: Variant = def.get("aerofolio", false)
	if wing is bool and wing:
		var z := -L * 0.453
		var top := sh.ytop(z)
		for s: float in [-1.0, 1.0]:
			b.box_at(Vector3(s * W * 0.256, top + 0.037, z), Vector3(0.052, 0.206, 0.105), black)
			b.box_at(Vector3(s * W * 0.419, top + 0.155, z), Vector3(0.025, 0.113, 0.245), paint, color)
		b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.09), Vector3(0, top + 0.147, z)), Vector3(W * 0.84, 0.042, 0.202), 0.018, black)
	elif wing is String:
		# "labio": filete na tampa do porta-malas; "teto": aba no fim do teto
		var roof: bool = wing == "teto"
		var rows: Array = []
		for i in 15:
			var u := lerpf(-1.0, 1.0, i / 14.0)
			var edge := 1.0 - 0.6 * pow(absf(u), 6.0)
			if roof:
				var q := sh.glass_pt(z_rr + 0.02, lerpf(PI - ROOF_T, ROOF_T, (u + 1.0) * 0.5))
				rows.append(PackedVector3Array([q + Vector3(0, 0.014, 0.05), q + Vector3(0, 0.026, -0.05), q + Vector3(0, 0.020, -0.05 - 0.17 * edge), q + Vector3(0, -0.004, -0.05 - 0.17 * edge), q + Vector3(0, -0.006, -0.03)]))
			else:
				var z := -L * 0.5 + 0.10 + 0.05 * u * u
				var x := u * sh.side_x(z, sh.ytop(z) - 0.03) * 0.93
				var y := sh.top_y(z, x)
				rows.append(PackedVector3Array([Vector3(x, y - 0.004, z + 0.13), Vector3(x, y + 0.022 * edge, z + 0.05), Vector3(x, y + 0.062 * edge, z - 0.05), Vector3(x, y + 0.050 * edge, z - 0.062), Vector3(x, y - 0.012, z - 0.05)]))
		b.loft(rows, paint if not def.get("aerofolio_preto", false) else black, false, false, color if not def.get("aerofolio_preto", false) else Color.WHITE, [], Vector3(0, 1, -0.4))
	if def.has("faixas"):
		var tape := Mats.painted(DB.col(def["faixas"]), 0.22, 0.05, 0.9)
		var spans: Array = [[z_cf + 0.05, L * 0.5 - 0.09, false], [-L * 0.5 + 0.03, z_cr - 0.05, false]]
		if not def.get("conversivel", false):
			spans.append([z_rr + 0.02, float(at[2]) - 0.01, true])
		for span: Array in spans:
			if float(span[1]) - float(span[0]) < 0.15:
				continue
			for s: float in [-1.0, 1.0]:
				var rows: Array = []
				for i in 17:
					var z := lerpf(span[0], span[1], i / 16.0)
					var row := PackedVector3Array()
					for k in 4:
						var x := s * lerpf(0.045, 0.215, k / 3.0)
						if span[2]:
							var half := absf(sh.glass_pt(z, ROOF_T).x)
							row.append(sh.glass_pt(z, PI * 0.5 - signf(x) * (PI * 0.5 - ROOF_T) * absf(x) / half) + Vector3(0, 0.0145, 0))
						else:
							row.append(Vector3(x, _hood_y(sh, z, x) + 0.0035, z))
					rows.append(row)
				b.loft(rows, tape, false, false, Color.WHITE, [], Vector3.UP)
	if def.get("tomada_ar", false):
		var z := lerpf(z_cf, L * 0.5, 0.42)
		var y := _hood_y(sh, z, 0.0)
		var rows: Array = []
		for q: Array in [[-0.36, 0.10, -0.004], [-0.22, 0.17, 0.030], [0.05, 0.20, 0.058], [0.20, 0.19, 0.060]]:
			var ring := PackedVector3Array()
			var zz := z + float(q[0])
			for k in 9:
				var u := lerpf(-1.0, 1.0, k / 8.0)
				ring.append(Vector3(u * float(q[1]), _hood_y(sh, zz, u * float(q[1])) - 0.004 + maxf(float(q[2]), 0.0) * (1.0 - pow(absf(u), 5.0)), zz))
			rows.append(ring)
		b.loft(rows, paint, false, false, color, [], Vector3.UP)
		b.quad(Vector3(-0.175, y - 0.02, z + 0.195), Vector3(0.175, y - 0.02, z + 0.195), Vector3(0.165, y + 0.044, z + 0.195), Vector3(-0.165, y + 0.044, z + 0.195), Vector3(0, 0, 1), black)
	if def.get("estepe", false):
		var c := Vector3(0, sh.ytop(-L * 0.5 + 0.1) - 0.10, -L * 0.5 - 0.10)
		b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c), sh.wr * 0.96, sh.wr * 0.96, 0.20, Mats.painted(Color(0.07, 0.07, 0.075), 0.9), Color.WHITE, 28)
		b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 0, -0.104)), sh.wr * 0.62, sh.wr * 0.62, 0.012, Mats.painted(DB.col(def.get("cor_estepe", "#2b2d30")), 0.6), Color.WHITE, 24)
		b.box_at(c + Vector3(0, -0.05, 0.11), Vector3(0.22, 0.26, 0.08), black)
	if def.get("santantonio", false):
		var z := z_cr - 0.16
		var y0 := sh.ytop(z) + 0.10
		var y1 := sh.yroof(z_rr) - 0.03
		var hw := sh.side_x(z, sh.ytop(z) - 0.03) - 0.07
		var pts := MotoBuilder._curve([Vector3(-hw, y0, z), Vector3(-hw * 0.93, lerpf(y0, y1, 0.75), z), Vector3(-hw * 0.76, y1, z), Vector3(hw * 0.76, y1, z), Vector3(hw * 0.93, lerpf(y0, y1, 0.75), z), Vector3(hw, y0, z)], 4)
		var rr := PackedFloat32Array()
		rr.resize(pts.size())
		rr.fill(0.032)
		b.tube(pts, rr, black, Color.WHITE, 10)
		for s: float in [-1.0, 1.0]:
			b.tube(PackedVector3Array([Vector3(s * hw * 0.90, lerpf(y0, y1, 0.80), z), Vector3(s * hw, y0 + 0.10, z - 0.55)]), PackedFloat32Array([0.028, 0.028]), black, Color.WHITE, 8)
	if def.get("quebra_mato", false):
		var y0 := sh.ybot(L * 0.5 - 0.05) + 0.02
		var y1 := sh.ytop(L * 0.5 - 0.02) + 0.02
		var z := L * 0.5 + 0.07
		for s: float in [-1.0, 1.0]:
			b.tube(PackedVector3Array([Vector3(s * W * 0.17, y0, z - 0.05), Vector3(s * W * 0.17, lerpf(y0, y1, 0.5), z), Vector3(s * W * 0.15, y1, z - 0.02)]), PackedFloat32Array([0.026, 0.026, 0.024]), black, Color.WHITE, 10)
		for f: float in [0.45, 1.0]:
			b.tube(PackedVector3Array([Vector3(-W * 0.36 if f < 0.9 else -W * 0.15, lerpf(y0, y1, f), z - 0.06 if f < 0.9 else z - 0.02), Vector3(0, lerpf(y0, y1, f), z + 0.01), Vector3(W * 0.36 if f < 0.9 else W * 0.15, lerpf(y0, y1, f), z - 0.06 if f < 0.9 else z - 0.02)]), PackedFloat32Array([0.024, 0.026, 0.024]), black, Color.WHITE, 10)
	if def.get("farois_milha", false):
		var y := sh.yroof(float(at[2])) + 0.07
		for k in 4:
			var c := Vector3((k - 1.5) * 0.25, y, float(at[2]) - 0.02)
			b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c), 0.075, 0.060, 0.07, black, Color.WHITE, 16)
			b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 0, 0.036)), 0.066, 0.066, 0.004, Mats.painted(Color(0.86, 0.88, 0.90), 0.06, 0.4), Color.WHITE, 16)
		b.box_at(Vector3(0, y - 0.065, float(at[2]) - 0.02), Vector3(1.0, 0.03, 0.04), black)
	var pipes := int(def.get("escapes", 0))
	for k in pipes:
		var x := (W * 0.30 + (k / 2) * 0.10) * (1.0 if k % 2 == 0 else -1.0)
		var c := Vector3(x, sh.ybot(-L * 0.5 + 0.03) + 0.045, -L * 0.5 + 0.03)
		b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c), 0.042, 0.042, 0.16, chrome, Color.WHITE, 16)
		b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 0, -0.0805)), 0.034, 0.034, 0.002, black, Color.WHITE, 14)


## Altura da chapa do capô ou da tampa, já com a nervura do centro (body_ring).
static func _hood_y(sh: CarShape, z: float, x: float) -> float:
	var y := sh.top_y(z, x)
	if z > sh.u_cf * sh.L:
		var t := (z - sh.u_cf * sh.L) / maxf(sh.L * (0.5 - sh.u_cf), 0.01)
		var u := absf(x) / maxf(sh.hw(z), 0.01)
		y += 0.018 * smoothstep(0.06, 0.28, t) * (1.0 - smoothstep(0.66, 0.92, t)) * (0.65 + u * 0.55) * (1.0 - smoothstep(0.6, 0.77, u))
	return y


## Colunas B e C, moldura do vidro fixo e travessas das vans.
static func _side_posts(b: MeshBatch, sh: CarShape, def: Dictionary, base: String, side: float, at: Array, cab_st: Array[float], four_doors: bool, rear_door: bool, paint: Material, black: Material, color: Color) -> void:
	var z_b: float = at[0]
	var z_c: float = at[1]
	var rear_edge: float = at[2]
	var t0 := PI if side < 0.0 else 0.0
	var t1 := PI - ROOF_T if side < 0.0 else ROOF_T
	# coluna B
	var pb := PackedVector3Array()
	var rb := PackedFloat32Array()
	for k in 7:
		pb.append(_out(sh.glass_pt(z_b, lerpf(t0, t1, k / 6.0)), 0.01))
		rb.append(0.03)
	b.tube(pb, rb, black if four_doors else paint, Color.WHITE if four_doors else color, 8)
	# A janela de canto das peruas e utilitários fica fixa após a porta.
	if base != "van" and rear_door and rear_edge - z_c > 0.16:
		var fixed := PackedVector3Array()
		for i in 3:
			fixed.append(_out(sh.glass_pt(rear_edge, lerpf(t0, t1, i * 0.5)), 0.008))
		b.tube(fixed, PackedFloat32Array([0.022, 0.023, 0.024]), black, Color.WHITE, 6)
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


## Carro aberto: travessa do para-brisa, capota recolhida atrás dos bancos e arcos de proteção.
static func _open_top(b: MeshBatch, sh: CarShape, def: Dictionary, z_rf: float, z_back: float, z_cr: float, paint: Material, black: Material, color: Color) -> void:
	var bar := PackedVector3Array()
	var thick := PackedFloat32Array()
	for k in 13:
		bar.append(sh.glass_pt(z_rf, lerpf(ROOF_T, PI - ROOF_T, k / 12.0)))
		thick.append(0.024)
	b.tube(bar, thick, paint, color, 8)
	var style := String(def.get("capota", "lona"))
	var metal := Mats.painted(Color(0.70, 0.71, 0.73), 0.22, 0.9)
	var y := sh.ytop(z_back)
	var hw := sh.side_x(z_back, y - 0.03) - 0.10
	if style == "lona":
		# lona dobrada em três pregas e capa por cima
		var cloth := Mats.painted(DB.col(def.get("cor_capota", "#23211f")), 0.95)
		for q: Array in [[-0.05, 0.030, 0.085, 0.050], [-0.17, 0.040, 0.095, 0.058], [-0.29, 0.024, 0.080, 0.044]]:
			var z := z_back + float(q[0])
			var rings: Array = []
			for i in 15:
				var u := lerpf(-1.0, 1.0, i / 14.0)
				var ring := PackedVector3Array()
				var fall := 1.0 - 0.75 * pow(absf(u), 5.0)
				for k in 12:
					var a := TAU * k / 12.0
					ring.append(Vector3(u * hw, y + float(q[1]) * fall + sin(a) * float(q[3]) * fall, z - 0.10 * u * u * u * u * -1.0 + cos(a) * float(q[2]) * fall))
				rings.append(ring)
			b.loft(rings, cloth, true, true)
		for s: float in [-1.0, 1.0]:
			var x := s * sh.W * 0.225
			b.tube(PackedVector3Array([Vector3(x - 0.15, y - 0.02, z_back + 0.05), Vector3(x - 0.13, y + 0.17, z_back + 0.03), Vector3(x - 0.07, y + 0.23, z_back + 0.02), Vector3(x + 0.07, y + 0.23, z_back + 0.02), Vector3(x + 0.13, y + 0.17, z_back + 0.03), Vector3(x + 0.15, y - 0.02, z_back + 0.05)]), PackedFloat32Array([0.019, 0.019, 0.019, 0.019, 0.019, 0.019]), metal, Color.WHITE, 10)
	else:
		# gaiola tubular do bugue: arco atrás dos bancos, barras até o para-brisa e reforços
		var top := sh.yroof(z_rf) + 0.10
		var tube := metal if style == "gaiola_cromada" else black
		var arch := PackedVector3Array([Vector3(-hw, y - 0.05, z_back), Vector3(-hw * 0.94, y + (top - y) * 0.72, z_back + 0.02), Vector3(-hw * 0.76, top, z_back + 0.03), Vector3(hw * 0.76, top, z_back + 0.03), Vector3(hw * 0.94, y + (top - y) * 0.72, z_back + 0.02), Vector3(hw, y - 0.05, z_back)])
		var fine := MotoBuilder._curve(Array(arch), 4)
		var rr := PackedFloat32Array()
		rr.resize(fine.size())
		rr.fill(0.024)
		b.tube(fine, rr, tube, Color.WHITE, 10)
		var foot := maxf(z_back - 0.55, -sh.L * 0.5 + 0.30)
		for s: float in [-1.0, 1.0]:
			var a := Vector3(s * hw * 0.74, top, z_back + 0.03)
			var front := sh.glass_pt(z_rf, ROOF_T if s > 0.0 else PI - ROOF_T)
			b.tube(PackedVector3Array([a, a.lerp(front, 0.5) + Vector3(0, 0.03, 0), front]), PackedFloat32Array([0.022, 0.022, 0.022]), tube, Color.WHITE, 10)
			b.tube(PackedVector3Array([a, Vector3(s * hw * 0.82, sh.ytop(foot) - 0.02, foot)]), PackedFloat32Array([0.020, 0.020]), tube, Color.WHITE, 8)


## Tira a chapa que fecharia a carroceria na altura das janelas: ali é a cabine.
static func _open_cabin(b: MeshBatch, sh: CarShape, paint: Material, span: Vector2) -> void:
	var s: Dictionary = b._surfs[paint]
	var v: PackedVector3Array = s["v"]
	var idx: PackedInt32Array = s["i"]
	var keep := PackedInt32Array()
	for k in range(0, idx.size(), 3):
		var c := (v[idx[k]] + v[idx[k + 1]] + v[idx[k + 2]]) / 3.0
		if c.z > span.x and c.z < span.y and c.y > sh.ytop(c.z) - 0.06 and absf(c.x) < sh.hw(c.z) * 0.915:
			continue
		keep.append(idx[k])
		keep.append(idx[k + 1])
		keep.append(idx[k + 2])
	s["i"] = keep


## Curva a carroceria pronta (CarSculpt): malha principal, peças soltas, letreiros e giroflex.
static func _sculpt(p: Parts, b: MeshBatch, sh: CarShape, def: Dictionary, base: String) -> void:
	var form := CarSculpt.new()
	form.setup(sh, def, base)
	form.batch(b)
	for n: Node in p.root.get_children():
		if n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh:
			var mi := n as MeshInstance3D
			mi.mesh = form.mesh(mi.mesh as ArrayMesh)
			for label: Node in mi.get_children():
				if label is Node3D:
					(label as Node3D).position += form.shift((label as Node3D).position)
		elif n is Label3D:
			(n as Label3D).position += form.shift((n as Label3D).position)
	p.front_door_hinge += form.shift(p.front_door_hinge)
	p.front_door_roof += form.shift(p.front_door_roof)
	for key: String in ["xf", "map"]:
		if p.dash.has(key):
			var at: Transform3D = p.dash[key] if key == "xf" else p.dash[key]["xf"]
			at.origin += form.shift(at.origin)
			if key == "xf":
				p.dash[key] = at
			else:
				p.dash[key]["xf"] = at
	for g: Dictionary in p.dash.get("gauges", []):
		var at: Transform3D = g["xf"]
		at.origin += form.shift(at.origin)
		g["xf"] = at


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
		var memo_rings: Variant = _bumper_memo.read(bkey)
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
		_bumper_memo.store(bkey, rings)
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


static func _lamp_band(b: MeshBatch, sh: CarShape, xa: float, xb: float, y0: float, y1: float, bottom: float, top: float, off: float, mat: Material) -> void:
	# Contorno afunilado nas pontas da caixa óptica. A moldura e o filete
	# de luz diurna usam a mesma curva do refletor.
	var rings := []
	for i in 11:
		var t := i * 0.1
		var x := lerpf(xa, xb, t)
		var low := lerpf(y0, y1, 0.38 * pow(1.0 - t, 4.0) + 0.13 * pow(t, 6.0))
		var high := lerpf(y0, y1, 1.0 - 0.19 * t * t)
		var line := PackedVector3Array()
		for j in 3:
			var y := lerpf(low, high, lerpf(bottom, top, j * 0.5))
			var z := sh.end_z(1.0, x, y)
			line.append(Vector3(x, y, z) + sh.plan_dir(1.0, x, z) * off)
		rings.append(line)
	b.loft(rings, mat, false, false, Color.WHITE, [], Vector3(signf(xa) * 0.35, 0, 1))


static func _projector(b: MeshBatch, sh: CarShape, cx: float, cy: float, r: float, ring: Material, lens: Material) -> void:
	# Aro cônico e lente convexa. Apoiar cada ponto na chapa evita que o
	# conjunto fique enterrado ou flutue na quina curva do para-lama.
	var outer := PackedVector3Array()
	var inner := PackedVector3Array()
	for i in 12:
		var a := TAU * i / 12.0
		for j in 2:
			var rad := r if j == 0 else r * 0.73
			var x := cx + cos(a) * rad
			var y := cy + sin(a) * rad
			var z := sh.end_z(1.0, x, y)
			var point := Vector3(x, y, z) + sh.plan_dir(1.0, x, z) * (0.013 if j == 0 else 0.021)
			if j == 0:
				outer.append(point)
			else:
				inner.append(point)
	var zc := sh.end_z(1.0, cx, cy)
	var normal := sh.plan_dir(1.0, cx, zc)
	var center := Vector3(cx, cy, zc) + normal * 0.029
	b.loft([outer, inner], ring, true, false, Color.WHITE, [], normal)
	for i in 12:
		var a := inner[i]
		var c := inner[(i + 1) % 12]
		var face := (a - center).cross(c - center).normalized()
		b.tri(center, a, c, face if face.dot(normal) > 0 else -face, lens)


## Lanterna de um lado: na quina da caçamba, em faixa, redonda ou a caixa comum.
static func _tail(p: Parts, sh: CarShape, def: Dictionary, base: String, s: float, xa: float, bump_top: float, chrome: Material, gloss: Material) -> void:
	var L := sh.L
	var W := sh.W
	if base == "picape" or def.get("cacamba", false):
		# picape: lanterna em pé na quina da caçamba
		var zb := -L * 0.5 + 0.06
		var ytb := sh.ytop(-L * 0.5 + 0.3)
		var bwb := sh.side_x(-L * 0.5 + 0.3, ytb - 0.03)
		var pb := MeshBatch.new()
		pb.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (bwb - 0.05), ytb + 0.1, zb - 0.034)), Vector3(0.09, 0.26, 0.014), 0.006, gloss)
		pb.box_at(Vector3(s * (bwb - 0.05), ytb + 0.14, zb - 0.042), Vector3(0.07, 0.15, 0.008), p.brake_mat)
		pb.box_at(Vector3(s * (bwb - 0.05), ytb + 0.045, zb - 0.042), Vector3(0.07, 0.034, 0.008), blinker(s))
		pb.box_at(Vector3(s * (bwb - 0.05), ytb + 0.008, zb - 0.042), Vector3(0.07, 0.034, 0.008), lamp(-5))
		_loose_piece(p, "tras", "lanterna", pb)
		return
	var kind := String(def.get("lanternas", "padrao"))
	if kind == "faixa" or kind == "redondas":
		var top := sh.ytop(-L * 0.5 + 0.005) - 0.03
		var rb := MeshBatch.new()
		if kind == "faixa":
			_end_patch(rb, sh, -1.0, xa, 0.0, top - 0.075, top, 0.005, gloss, Color.WHITE, 12, 1)
			_end_patch(rb, sh, -1.0, xa, 0.0, top - 0.030, top - 0.008, 0.012, p.brake_mat, Color.WHITE, 12, 1)
			_end_patch(rb, sh, -1.0, xa, xa - s * 0.20 * W, top - 0.066, top - 0.036, 0.012, p.brake_mat, Color.WHITE, 5, 1)
			_end_patch(rb, sh, -1.0, xa - s * 0.205 * W, xa - s * 0.27 * W, top - 0.066, top - 0.036, 0.012, blinker(s), Color.WHITE, 2, 1)
			_end_patch(rb, sh, -1.0, xa - s * 0.275 * W, xa - s * 0.32 * W, top - 0.066, top - 0.036, 0.012, lamp(-5), Color.WHITE, 2, 1)
		else:
			var radius := float(def.get("lanterna_r", 0.058))
			var mats: Array = [p.brake_mat, blinker(s) if int(def.get("lanterna_n", 2)) > 1 else p.brake_mat, lamp(-5)]
			for k in int(def.get("lanterna_n", 2)):
				var cx := s * (absf(xa) - radius - 0.02 - k * radius * 2.3)
				var cy := top - radius - 0.02
				var c := Vector3(cx, cy, sh.end_z(-1.0, cx, cy))
				var turn := Basis(Vector3.RIGHT, PI * 0.5)
				rb.cyl(Transform3D(turn, c), radius * 1.16, radius * 1.10, 0.030, chrome, Color.WHITE, 22)
				rb.sphere(Transform3D(turn, c + Vector3(0, 0, -0.012)), Vector3(radius, 0.020, radius), mats[k], Color.WHITE, 5, 20)
		_loose_piece(p, "tras", "lanterna", rb)
		return
	# lanterna: caixa, luz de freio e luz de ré branca na ponta de dentro
	var tail_top := sh.ytop(-L * 0.5 + 0.005) - 0.025
	var ty0 := minf(tail_top - 0.055, maxf(tail_top - float(def.get("lanterna_alt", 0.13)), bump_top + 0.01))
	var tw := float(def.get("lanterna_larg", 0.34)) * W / 1.75
	var tb := MeshBatch.new()
	_end_patch(tb, sh, -1.0, xa + s * 0.01, xa - s * (tw + 0.01), ty0 - 0.01, tail_top + 0.01, 0.004, gloss)
	_end_patch(tb, sh, -1.0, xa, xa - s * tw * 0.72, ty0, tail_top, 0.008, p.brake_mat)
	var band := lerpf(ty0, tail_top, 0.69)
	_end_patch(tb, sh, -1.0, xa - s * tw * 0.74, xa - s * tw, ty0, band, 0.008, lamp(-5), Color.WHITE, 3, 2)
	# seta: faixa âmbar na quina, por baixo da luz de freio
	_end_patch(tb, sh, -1.0, xa, xa - s * tw * 0.42, ty0, lerpf(ty0, tail_top, 0.34), 0.013, blinker(s), Color.WHITE, 5, 1)
	_end_patch(tb, sh, -1.0, xa - s * tw * 0.72, xa - s * tw, band + 0.005, tail_top, 0.008, p.brake_mat, Color.WHITE, 3, 1)
	_end_patch(tb, sh, -1.0, xa, xa - s * tw * 0.72, band, band + 0.005, 0.012, gloss, Color.WHITE, 8, 1)
	_loose_piece(p, "tras", "lanterna", tb)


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
	var hy0 := clampf(bump_top + 0.012, hy1 - hl_h, hy1 - 0.06)
	var hl_w := float(def.get("farol_larg", 0.36)) * W / 1.75
	var edge := W * 0.5 - 0.05
	for s: float in [-1.0, 1.0]:
		var xa := s * edge
		var xb := s * (edge - hl_w)
		# Farol com fundo escuro, projetores individuais e assinatura de luz.
		var hb := MeshBatch.new()
		var face := String(def.get("farois", "padrao"))
		var reflector := Mats.painted(Color("42505e"), 0.17, 0.68, 0.85)
		if face == "redondos" or face == "duplos":
			# faróis redondos de aro cromado, um ou dois de cada lado
			var size := minf(float(def.get("farol_r", 0.085)), (hy1 - bump_top) * 0.5)
			var cy := hy1 - size + 0.006
			for k in (2 if face == "duplos" else 1):
				var cx := s * (edge - size - 0.035 - k * size * 2.15)
				_projector(hb, sh, cx, cy, size, chrome, p.head_mat)
			_end_patch(hb, sh, 1.0, s * (edge - 0.03), s * (edge - 0.03 - size * 1.6), cy - size - 0.045, cy - size - 0.015, 0.010, blinker(s), Color.WHITE, 4, 1)
			_loose_piece(p, "frente", "farol", hb)
			_tail(p, sh, def, base, s, xa, bump_top, chrome, gloss)
			continue
		if face == "faixa":
			# filete de luz de ponta a ponta e o farol fino logo abaixo
			_end_patch(hb, sh, 1.0, xa, 0.0, hy1 - 0.020, hy1 - 0.004, 0.012, Mats.emissive(Color(0.82, 0.93, 1.0), 1.4), Color.WHITE, 12, 1)
			_end_patch(hb, sh, 1.0, xa, xb, hy1 - 0.075, hy1 - 0.024, 0.006, gloss, Color.WHITE, 6, 1)
			for f: float in [0.30, 0.55, 0.80]:
				var cx := lerpf(xa, xb, f)
				_end_patch(hb, sh, 1.0, cx - 0.030, cx + 0.030, hy1 - 0.066, hy1 - 0.034, 0.012, p.head_mat, Color.WHITE, 2, 1)
			_end_patch(hb, sh, 1.0, xa, lerpf(xa, xb, 0.18), hy1 - 0.066, hy1 - 0.034, 0.012, blinker(s), Color.WHITE, 2, 1)
			_loose_piece(p, "frente", "farol", hb)
			_tail(p, sh, def, base, s, xa, bump_top, chrome, gloss)
			continue
		_lamp_band(hb, sh, xa + s * 0.01, xb - s * 0.01, hy0 - 0.011, hy1 + 0.009, 0.0, 1.0, 0.005, gloss)
		_lamp_band(hb, sh, xa, xb, hy0, hy1, 0.0, 1.0, 0.009, reflector)
		for f: float in [0.36, 0.72]:
			var cx := lerpf(xa, xb, f)
			var cy := lerpf(hy0, hy1, 0.49 if f < 0.5 else 0.43)
			var radius := minf(minf(0.051, hl_w * 0.155), (hy1 - hy0) * (0.365 if f < 0.5 else 0.32))
			_projector(hb, sh, cx, cy, radius, chrome, p.head_mat)
		_end_patch(hb, sh, 1.0, xa, lerpf(xa, xb, 0.15), lerpf(hy0, hy1, 0.3), lerpf(hy0, hy1, 0.8), 0.016, blinker(s), Color.WHITE, 3, 1)
		var strip := Mats.emissive(Color(0.82, 0.93, 1.0), 1.2) if def.get("led", false) else chrome
		_lamp_band(hb, sh, xa, xb, hy0, hy1, 0.88, 1.0, 0.014, strip)
		_loose_piece(p, "frente", "farol", hb)
		_tail(p, sh, def, base, s, xa, bump_top, chrome, gloss)
	# grade entre os faróis: moldura cromada, fundo preto e frisos
	var gx := edge - hl_w - 0.03
	var gy0 := bump_top + 0.008
	var gy1 := hy1 - 0.005
	if String(def.get("farois", "")) == "duplos":
		gx = edge - minf(float(def.get("farol_r", 0.085)), (hy1 - bump_top) * 0.5) * 4.4 - 0.05
	if String(def.get("grade", "")) == "fechada":
		# elétrico: só a entrada de ar baixa e o emblema
		_end_patch(b, sh, 1.0, -W * 0.27, W * 0.27, bump_top - 0.10, bump_top - 0.035, 0.030, black, Color.WHITE, 8, 1)
		var cy := lerpf(gy0, gy1, 0.45)
		b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, cy, sh.end_z(1.0, 0.0, cy) + 0.004)), Vector3(0.042, 0.024, 0.008), chrome, Color.WHITE, 4, 12)
	elif gx > 0.12 and gy1 - gy0 > 0.04:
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
	if inner > 0.15 and String(def.get("lanternas", "")) != "faixa":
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
	for k in 2:
		# Cada haste parte da grelha e prende a palheta no meio. Ambas ficam
		# entre as colunas, mesmo nos compactos de para-brisa estreito.
		var x0 := hwc * (-0.025 + k * 0.72)
		var hinge := Vector3(x0, sh.top_y(zc, x0) + 0.014, zc)
		var blade := PackedVector3Array()
		var widths := PackedFloat32Array()
		for i in 5:
			var f := i * 0.25
			var x := x0 - hwc * (0.02 + 0.66 * f)
			var z := lerpf(z_cf, z_rf, 0.075 + 0.045 * f)
			var u := clampf(1.0 - absf(x) / (sh.side_x(z, sh.ytop(z) - 0.03) * sh.glass_ratio(z)), 0.0, 1.0)
			var q := sh.glass_pt(z, lerpf(ROOF_T, PI * 0.5, u))
			blade.append(Vector3(x, q.y + 0.009, z + 0.007))
			widths.append(0.006 + 0.004 * sin(PI * f))
		b.tube(blade, widths, black, Color.WHITE, 5)
		b.tube(PackedVector3Array([hinge, blade[2] + Vector3.UP * 0.01]), PackedFloat32Array([0.012, 0.008]), black, Color.WHITE, 5)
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
	elif base in ["sedan", "hatch"] and not def.get("conversivel", false):
		# antena tubarão no fim do teto
		var q := sh.glass_pt(z_rr + 0.08, PI * 0.5)
		b.sphere(Transform3D(Basis.IDENTITY, q + Vector3(0, 0.02, 0)), Vector3(0.03, 0.035, 0.08), Mats.car_paint(), color, 4, 10, 0.0, 1.0)
	# para-barro atrás das rodas de trás
	if sh.axles.size() > 1 and base != "moto":
		var za: float = sh.axles[1] - sh.wr * 0.2
		for sd: float in [-1.0, 1.0]:
			var xm := sd * sh.hw(za) * 0.62
			b.box_at(Vector3(xm, sh.wr * 0.42, za - sh.wr * 0.95), Vector3(sh.wr * 0.7, sh.wr * 0.55, 0.012), plastic)


static func _cabin(p: Parts, sh: CarShape, def: Dictionary, color: Color, z_cf: float, z_cr: float, W: float, H: float) -> void:
	## Onde ficam os lugares, o painel e o volante (as medidas que o corpo de quem senta usa). As
	## peças da cabine são do CabinBuilder.
	var belt := -INF
	for k in 11:
		belt = maxf(belt, sh.ytop(lerpf(z_cr, z_cf, k / 10.0)))
	var deck := belt + 0.006
	# acima da chapa side_x devolve 0: em teto muito baixo o meio da cabine fica abaixo do ombro
	var z_m := (z_cf + z_cr) * 0.5
	var hw_in := sh.side_x(z_m, minf(belt, sh.ytop(z_m)) - 0.03) - 0.05
	# Referência em metros a partir do solo. Não elevar o banco de um cupê até a linha da janela.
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
	var room := CabinBuilder.Room.new()
	room.sh = sh
	room.floor_y = footwell
	room.belt = belt
	room.z_cf = z_cf
	room.z_cr = z_cr
	room.x_d = x_d
	room.z_d = z_d
	room.half = hw_in
	room.door_z0 = p.front_door_rear
	room.door_z1 = z_cf + 0.06
	var z := z_d
	var row := 0
	while row < rows and z - 0.3 > z_cr - 0.02:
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
		if def.get("conversivel", false):
			ceiling = maxf(ceiling, footwell + 1.45)      # sem teto
		var seat_y := maxf(footwell + 0.13, minf(cushion, ceiling - 0.93))
		for x: float in xs:
			var role := "motorista" if row == 0 and x > 0.0 else "passageiro"
			_seat(p, Vector3(x, footwell, z), seat_y - footwell, "dirigir" if role == "motorista" else "sentado", role)
			p.seats[-1]["ceiling"] = ceiling - footwell
			p.seats[-1]["foot_z"] = 0.59 if row == 0 else pitch - 0.22
		room.rows.append({"z": z, "xs": xs, "seat_y": seat_y, "count": count})
		z -= pitch
		row += 1
	room.seat_y = room.rows[0]["seat_y"]
	room.z_back = maxf(z_cr + 0.045, float(room.rows[-1]["z"]) - 0.47)
	var driver: Dictionary = p.seats[0]
	var wc := Vector3(x_d, minf(deck + 0.085, footwell + float(driver["h"]) + 0.52), z_d + 0.37)
	driver["wheel_center"] = wc - (driver["p"] as Vector3)
	# O volante fica livre na frente do painel: onde a cintura é alta (vans), o painel recua.
	room.top = minf(belt + 0.015, wc.y + 0.17)
	room.face_z = z_d + 0.485 + clampf((room.top - wc.y) * 0.45, 0.0, 0.08)
	room.top = minf(room.top, sh.yroof(room.face_z + 0.10) - 0.13)
	driver["wheel_r"] = float((CabinBuilder.recipe(String(def.get("id", "")))["volante"] as Dictionary)["r"])
	p.eye = Vector3(x_d, footwell + minf(float(driver["h"]) + 0.77, float(driver["ceiling"]) - 0.09), z_d - 0.02)
	p.cabin = Vector2(room.z_back, z_cf - 0.02)
	CabinBuilder.build(p, room, def, color)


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
	mi.mesh = batch.commit(null, true)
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


static var _wheel_cache := SharedCache.new()


static func _xcyl(b: MeshBatch, xa: float, xb: float, ra: float, rb: float, mat: Material, segs := 24, caps := false, col := Color.WHITE) -> void:
	## Cilindro deitado no eixo X, de xa (raio ra) até xb (raio rb), com xa > xb.
	b.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(xa, 0, 0)), ra, rb, xa - xb, mat, col, segs, caps)


## O mesmo cilindro deitado em qualquer lugar: p e q são (x, raio), com p.x > q.x.
static func _xcyl_at(b: MeshBatch, c: Vector3, p: Vector2, q: Vector2, mat: Material, segs := 24, inward := false) -> void:
	var ra: PackedVector3Array = []
	var rb: PackedVector3Array = []
	for i in segs:
		var a := TAU * i / segs
		var d := Vector3(0, cos(a), sin(a))
		ra.append(c + Vector3(p.x, 0, 0) + d * p.y)
		rb.append(c + Vector3(q.x, 0, 0) + d * q.y)
	if not inward:
		b.loft([ra, rb], mat, true)
		return
	for i in segs:
		var j := (i + 1) % segs
		var a := TAU * (i + 0.5) / segs
		b.quad(ra[i], ra[j], rb[j], rb[i], -Vector3(0, cos(a), sin(a)), mat)


static func _spoke(b: MeshBatch, angle: float, hw: float, hub: float, rr: float, width: float, metal: Material, simple: bool) -> void:
	# As faces chanfradas do raio saem do cubo e abrem em leque até o aro.
	var radial := Vector3(0, cos(angle), sin(angle))
	var tangent := Vector3.RIGHT.cross(radial)
	var inner := Vector3.RIGHT * (hw + 0.003) + radial * hub * 0.6
	var outer := Vector3.RIGHT * (hw - 0.008) + radial * rr * 1.03
	var short := tangent * width * 0.32
	var wide := tangent * width * 0.51
	var normal := (Vector3.RIGHT + radial * 0.07).normalized()
	b.quad(inner - short, inner + short, outer + wide, outer - wide, normal, metal)
	if simple:
		return
	var depth := -Vector3.RIGHT * 0.016
	for side: float in [-1.0, 1.0]:
		var a := inner + short * side
		var c := outer + wide * side
		var bevel := tangent * side * 0.004 - Vector3.RIGHT * 0.007
		b.quad(a, c, c + bevel, a + bevel, (normal + tangent * side).normalized(), metal)
		b.quad(a + bevel, c + bevel, c + depth, a + depth, tangent * side, metal)
	b.quad(inner - short + depth, inner + short + depth, outer + wide + depth, outer - wide + depth, -normal, metal)


static func _wheel_lod(r: float, hw: float, rr: float, style: int, rim_mat: Material, tire: Material, disc: Material) -> ArrayMesh:
	# Preserva diâmetro, desenho e rotação. Sulcos, porcas e frisos já ficam
	# menores que um pixel quando a roda passa a usar esta versão.
	var b := MeshBatch.new()
	_xcyl(b, hw - 0.018, -hw, r, r, tire, 16, true)
	_xcyl(b, hw, hw - 0.018, rr * 1.04, r, tire, 16)
	_xcyl(b, hw + 0.002, hw - 0.011, rr * 0.94, rr * 1.06, rim_mat, 16)
	if style % 4 == 3:
		_xcyl(b, hw - 0.002, hw - 0.009, rr, rr, rim_mat, 16, true)
	else:
		_xcyl(b, hw - 0.012, hw - 0.016, rr * 0.8, rr * 0.8, disc, 12, true)
		_xcyl(b, hw + 0.006, hw - 0.006, r * 0.15, r * 0.17, rim_mat, 8, true)
		_spokes(b, style, hw, r * 0.17, rr, rim_mat, true)
	return b.commit(null, true)


static func _spokes(b: MeshBatch, style: int, hw: float, hub: float, rr: float, rim_mat: Material, simple: bool) -> void:
	var cnt: int = [5, 6, 10][style % 4]
	var width: float = [0.029, 0.07, 0.028][style % 4]
	for k in cnt:
		for d: float in ([-0.14, 0.14] if style % 4 == 0 else [0.0]):
			_spoke(b, TAU * k / cnt + d, hw, hub, rr, width, rim_mat, simple)


static func _wheel(r: float, width: float, rim_mat: Material, style := 0) -> Node3D:
	## Roda com pneu de verdade (banda, ombro e flanco), aro com borda, raios que ficam dentro
	## do aro, cubo com porcas e disco de freio aparecendo entre os raios. O lado de fora é +X.
	## Quatro desenhos: 5 raios duplos, 6 raios largos, 10 raios finos e roda de ferro com calota.
	var n := Node3D.new()
	var key := "%.3f|%.3f|%d|%d" % [r, width, style, rim_mat.get_instance_id()]
	var mesh: ArrayMesh = _wheel_cache.read(key)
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
		_xcyl(b, -hw + sh, -hw + sh * 0.38, r, r * 0.964, tire, 28)
		_xcyl(b, -hw + sh * 0.38, -hw, r * 0.964, rr * 1.07, side, 28, true)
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
		# Flanco levemente abaulado até o talão, sem vão entre banda e aro.
		_xcyl(b, hw + 0.003, hw - sh * 0.36, r * 0.87, r * 0.964, side, 28)
		_xcyl(b, hw - sh * 0.36, hw - sh, r * 0.964, r, tire, 28)
		# O raio volta a diminuir na face externa. A normal deve apontar para +X.
		var bead := []
		for pair: Vector2 in [Vector2(hw - 0.004, rr * 1.03), Vector2(hw + 0.003, r * 0.87)]:
			var section := PackedVector3Array()
			for i in 28:
				var a := TAU * i / 28.0
				section.append(Vector3(pair.x, pair.y * cos(a), pair.y * sin(a)))
			bead.append(section)
		b.loft(bead, side, true, false, Color.WHITE, [], Vector3.RIGHT)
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
				_spokes(b, style, hw, hub, rr, rim_mat, false)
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
		mesh = b.commit(null, true)
		mesh.set_meta(VehicleFold.WHEEL_LOD, _wheel_lod(r, hw, rr, style, rim_mat, tire, disc))
		mesh = _wheel_cache.store(key, mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	n.add_child(mi)
	return n


# ------------------------------------------------------------------ caminhões

## Cabine reta de caminhão com as mesmas perguntas que o CabinBuilder faz ao carro: paredes de pé,
## para-brisa vertical e teto plano.
class BoxCab extends CarShape:
	var zf := 1.0
	var zc := -1.0
	var bottom := 1.0
	var sill := 1.7
	var head := 2.6

	func setup(length: float, width: float, height: float, front: float, rear: float, floor_y: float, belt: float, roof: float) -> void:
		L = length
		W = width
		H = height
		zf = front
		zc = rear
		bottom = floor_y
		sill = belt
		head = roof
		u_cf = zf / L
		u_cr = zc / L
		cab = [[u_cf, sill / H], [(zf - 0.14) / L, head / H], [(zc + 0.10) / L, head / H], [u_cr, sill / H]]

	func ytop(_z: float) -> float:
		return sill + 0.02

	func ybot(_z: float) -> float:
		return bottom - 0.035

	func side_x(_z: float, _y: float) -> float:
		return W * 0.5 - 0.03

	func yroof(_z: float) -> float:
		return head

	func glass_pt(z: float, t: float) -> Vector3:
		var angle := minf(t, PI - t)
		var side := 1.0 if t < PI * 0.5 else -1.0
		var half := W * 0.5 - 0.05
		if angle <= ROOF_T:
			return Vector3(side * half, lerpf(sill, head, angle / ROOF_T), z)
		return Vector3(side * half * (1.0 - (angle - ROOF_T) / (PI * 0.5 - ROOF_T)), head, z)


## Volta da cabine do caminhão em planta: retângulo de quinas redondas com a lateral subdividida,
## para o recorte da roda acompanhar a chapa. (x, z) a partir do meio da cabine.
static func _cab_plan(W: float, length: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var hx := W * 0.5
	var hz := length * 0.5
	for q in 4:
		var c := Vector2([hx - r, -hx + r, -hx + r, hx - r][q], [hz - r, hz - r, -hz + r, -hz + r][q])
		for k in 7:
			var a := PI * 0.5 * (q + k / 6.0)
			out.append(c + Vector2(cos(a), sin(a)) * r)
		if q == 1 or q == 3:
			var far := (hz - r) * (-1.0 if q == 1 else 1.0)
			for k in range(1, 28):
				out.append(Vector2(out[-1].x, lerpf(c.y, far, k / 28.0)))
	return out


static func _cab_row(plan: PackedVector2Array, zm: float, inset: float, lean: float, y: Callable) -> PackedVector3Array:
	## Uma altura da cabine: encolhe `inset` por igual e recua a frente `lean`.
	var hx := 0.0
	var hz := 0.0
	for q in plan:
		hx = maxf(hx, q.x)
		hz = maxf(hz, q.y)
	var out := PackedVector3Array()
	for q in plan:
		var z := q.y * (hz - inset) / hz
		z -= lean * smoothstep(-hz, hz, q.y)
		out.append(Vector3(q.x * (hx - inset) / hx, y.call(zm + q.y), zm + z))
	return out


static func _truck_cab(p: Parts, b: MeshBatch, def: Dictionary, color: Color, L: float, W: float, cab_h: float, cab_l: float, wr: float, sill: float, head: float, axle: float, classic: bool) -> void:
	## Cabine por fora: chapa com a caixa de roda recortada, para-brisa inclinado, colunas de quina
	## redonda, teto abaulado, frente (grade, faróis, para-choque), degraus, retrovisores e portas.
	var paint := Mats.car_paint()
	var glass := car_glass(DB.col(def.get("vidro", "#26313b")), 0.42)
	var black := Mats.painted(Color(0.05, 0.05, 0.06), 0.6)
	var dark := Mats.painted(Color(0.13, 0.13, 0.14), 0.7)
	var steel := Mats.painted(Color(0.62, 0.63, 0.65), 0.35, 0.8)
	var chrome := Mats.painted(Color(0.75, 0.76, 0.78), 0.15, 0.9)
	var zf := L * 0.5
	var zc := zf - cab_l
	var zm := zf - cab_l * 0.5
	var y0 := wr + 0.16
	var arch := wr + 0.10
	var plan := _cab_plan(W, cab_l, 0.17)
	var lean := 0.13
	var cut := func(z: float) -> float:
		var dz := z - axle
		return maxf(y0, wr + sqrt(arch * arch - dz * dz)) if absf(dz) < arch else y0
	var hull: Array = []
	for q: Vector2 in [Vector2(0.0, 0.04), Vector2(0.03, 0.006), Vector2(0.10, 0.0), Vector2(0.35, -0.012), Vector2(0.62, -0.012), Vector2(0.90, 0.0), Vector2(0.97, 0.008), Vector2(1.0, 0.03)]:
		hull.append(_cab_row(plan, zm, q.y, 0.0, func(z: float) -> float: return lerpf(cut.call(z), sill, q.x)))
	hull.append(_cab_row(plan, zm, 0.07, 0.0, func(_z: float) -> float: return sill - 0.012))
	b.loft(hull, paint, true, false, color)
	# teto
	var roof: Array = []
	for q: Vector2 in [Vector2(head - 0.02, 0.05), Vector2(head, 0.022), Vector2(cab_h - 0.12, 0.015), Vector2(cab_h - 0.05, 0.045), Vector2(cab_h - 0.012, 0.12), Vector2(cab_h, 0.30)]:
		roof.append(_cab_row(plan, zm, q.y, lean, func(_z: float) -> float: return q.x))
	b.loft(roof, paint, true, true, color)
	# colunas e vidros entre a chapa e o teto
	var low := _cab_row(plan, zm, 0.03, 0.0, func(_z: float) -> float: return sill - 0.01)
	var high := _cab_row(plan, zm, 0.03, lean, func(_z: float) -> float: return head + 0.01)
	var n := plan.size()
	var strip := func(from: int, to: int, mat: Material, col: Color, inset: float) -> void:
		var lo := PackedVector3Array()
		var hi := PackedVector3Array()
		for k in range(from, to + 1):
			var a := low[k % n]
			var c := high[k % n]
			lo.append(Vector3(a.x * (1.0 - inset), a.y, zm + (a.z - zm) * (1.0 - inset)))
			hi.append(Vector3(c.x * (1.0 - inset), c.y, zm + (c.z - zm) * (1.0 - inset)))
		var mid := (lo[0] + lo[-1]) * 0.5
		b.loft([lo, hi], mat, false, false, col, [], Vector3(mid.x, 0, mid.z - zm))
	# índices do plano: quina 0 em 0..6, quina 1 em 7..13, lateral direita 14..40, quina 2 em 41..47,
	# quina 3 em 48..54, lateral esquerda 55..81
	strip.call(0, 5, paint, color, 0.0)
	strip.call(8, 13, paint, color, 0.0)
	strip.call(33, 48, paint, color, 0.0) if def.get("carga", "") == "forte" else strip.call(33, 46, paint, color, 0.0)
	strip.call(49, 62, paint, color, 0.0)
	strip.call(5, 8, glass, Color.WHITE, 0.004)
	strip.call(13, 33, glass, Color.WHITE, 0.004)
	strip.call(62, 82, glass, Color.WHITE, 0.004)
	strip.call(46, 49, glass, Color.WHITE, 0.004)
	var hx := W * 0.5
	var z1 := zf - 0.21              # porta: dobradiça e batente
	var z0 := zf - cab_l * 0.80
	for s: float in [-1.0, 1.0]:
		# moldura do vidro da porta e vigia
		b.box_at(Vector3(s * (hx - 0.032), (sill + head) * 0.5, z0 + 0.03), Vector3(0.02, head - sill, 0.06), black)
		b.box_at(Vector3(s * (hx - 0.030), sill + 0.012, (z0 + z1) * 0.5), Vector3(0.03, 0.03, z1 - z0), black)
		# frestas, maçaneta e friso
		for z: float in [z0, z1]:
			var foot: float = maxf(cut.call(z), y0) + 0.05
			b.box_at(Vector3(s * (hx + 0.009), (foot + sill) * 0.5, z), Vector3(0.010, sill - foot, 0.008), black)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (hx + 0.028), sill - 0.14, z0 + 0.14)), Vector3(0.028, 0.038, 0.17), 0.012, black if not classic else chrome)
		if classic:
			b.box_at(Vector3(s * (hx + 0.013), sill - 0.26, zm), Vector3(0.010, 0.035, cab_l - 0.45), chrome)
		# arco da roda
		var ring := PackedVector3Array()
		var rr := PackedFloat32Array()
		for k in 19:
			var a := lerpf(0.06, PI - 0.06, k / 18.0)
			ring.append(Vector3(s * (hx + 0.004), wr + sin(a) * arch, axle + cos(a) * arch))
			rr.append(0.030)
		b.tube(ring, rr, black, Color.WHITE, 8)
		# degraus atrás da roda, com piso de chapa
		for k in 2:
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (hx - 0.10), wr - 0.02 + k * 0.30, axle - arch - 0.20)), Vector3(0.24, 0.05, 0.36), 0.015, dark)
			b.box_at(Vector3(s * (hx - 0.10), wr + 0.008 + k * 0.30, axle - arch - 0.20), Vector3(0.20, 0.008, 0.32), steel)
		# alça atrás da porta
		b.tube(PackedVector3Array([Vector3(s * hx, sill - 0.5, z0 - 0.09), Vector3(s * (hx + 0.055), sill - 0.46, z0 - 0.09), Vector3(s * (hx + 0.055), head - 0.25, z0 - 0.09), Vector3(s * (hx - 0.02), head - 0.21, z0 - 0.09)]), PackedFloat32Array([0.014, 0.014, 0.014, 0.014]), black if not classic else chrome, Color.WHITE, 7)
		# retrovisores: o grande, o de ângulo aberto embaixo e o braço
		var mx := s * (hx + 0.24)
		b.tube(PackedVector3Array([Vector3(s * (hx - 0.03), head - 0.06, zf - 0.20), Vector3(mx, head - 0.05, zf - 0.02), Vector3(mx, sill + 0.05, zf - 0.02), Vector3(s * (hx - 0.01), sill - 0.02, zf - 0.17)]), PackedFloat32Array([0.013, 0.013, 0.013, 0.013]), black, Color.WHITE, 7)
		b.rbox(Transform3D(Basis(Vector3.UP, s * 0.16), Vector3(mx, head - 0.27, zf - 0.03)), Vector3(0.21, 0.34, 0.085), 0.035, black)
		b.box(Transform3D(Basis(Vector3.UP, s * 0.16), Vector3(mx, head - 0.27, zf - 0.03)).translated_local(Vector3(0, 0, -0.0435)), Vector3(0.17, 0.30, 0.002), Mats.painted(Color(0.50, 0.56, 0.62), 0.03, 0.95))
		b.rbox(Transform3D(Basis(Vector3.UP, s * 0.16), Vector3(mx, sill + 0.13, zf - 0.03)), Vector3(0.20, 0.17, 0.08), 0.03, black)
	# frente: grade e faróis em dois desenhos
	var gy := y0 + (sill - y0) * 0.56
	if classic:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, gy, zf + 0.012)), Vector3(W * 0.60, 0.42, 0.05), 0.02, chrome)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, gy, zf + 0.024)), Vector3(W * 0.57, 0.37, 0.05), 0.015, black)
		for k in 6:
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, gy - 0.15 + k * 0.06, zf + 0.050)), Vector3(W * 0.56, 0.018, 0.018), 0.006, chrome)
	else:
		# painel preto único, mais largo embaixo, com filetes
		var face := PackedVector2Array([Vector2(-W * 0.40, gy - 0.30), Vector2(W * 0.40, gy - 0.30), Vector2(W * 0.33, gy + 0.26), Vector2(-W * 0.33, gy + 0.26)])
		b.extrude(Transform3D(Basis.IDENTITY, Vector3(0, 0, zf + 0.012)), face, 0.045, black, Color.WHITE, 0.012)
		for k in 5:
			var hw := lerpf(W * 0.385, W * 0.335, k / 4.0)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, gy - 0.23 + k * 0.105, zf + 0.040)), Vector3(hw * 2.0, 0.030, 0.022), 0.009, dark)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, gy + 0.255, zf + 0.040)), Vector3(W * 0.62, 0.020, 0.022), 0.007, chrome)
	# emblema
	b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, gy + 0.125, zf + 0.060)), Vector3(0.075, 0.045, 0.012), chrome, Color.WHITE, 8, 18)
	# para-choque com vão de ar, neblina e placa
	var by := wr + 0.05
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, by, zf + 0.015)), Vector3(W + 0.01, 0.32, 0.22), 0.07, chrome if classic else paint, Color.WHITE if classic else color)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, by - 0.03, zf + 0.112)), Vector3(W * 0.42, 0.15, 0.04), 0.02, black)
	b.box_at(Vector3(0, by - 0.20, zf - 0.02), Vector3(W * 0.86, 0.12, 0.10), dark)
	for s: float in [-1.0, 1.0]:
		b.sphere(Transform3D(Basis.IDENTITY, Vector3(s * W * 0.31, by - 0.02, zf + 0.122)), Vector3(0.055, 0.055, 0.018), Mats.painted(Color(0.86, 0.88, 0.9), 0.08, 0.3), Color.WHITE, 6, 14)
		b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * W * 0.31, by - 0.02, zf + 0.108)), 0.072, 0.072, 0.022, black, Color.WHITE, 16)
		var at := Vector3(s * (hx - 0.24), y0 + 0.20, zf + 0.018)
		var fl := MeshInstance3D.new()
		if classic:
			# farol redondo em moldura cromada
			b.rbox(Transform3D(Basis.IDENTITY, at), Vector3(0.40, 0.23, 0.05), 0.02, chrome)
			b.rbox(Transform3D(Basis.IDENTITY, at + Vector3(0, 0, 0.012)), Vector3(0.375, 0.205, 0.05), 0.015, black)
			var sm := SphereMesh.new()
			sm.radius = 0.085
			sm.height = 0.17
			sm.radial_segments = 20
			sm.rings = 8
			fl.mesh = sm
			fl.scale = Vector3(1, 1, 0.35)
			fl.position = at + Vector3(-s * 0.075, 0, 0.030)
		else:
			b.rbox(Transform3D(Basis(Vector3.BACK, s * 0.14), at), Vector3(0.42, 0.21, 0.06), 0.045, black)
			var bm := BoxMesh.new()
			bm.size = Vector3(0.29, 0.085, 0.03)
			fl.mesh = bm
			fl.position = at + Vector3(-s * 0.045, 0.010, 0.026)
			fl.rotation.z = s * 0.14
		fl.material_override = p.head_mat
		p.root.add_child(fl)
		b.box_at(at + Vector3(s * 0.145, 0.015, 0.024), Vector3(0.075, 0.11, 0.030), blinker(s))
		# luz de seta na lateral
		b.box_at(Vector3(s * (hx + 0.014), sill - 0.30, z1 + 0.06), Vector3(0.016, 0.05, 0.085), blinker(s))
	# limpadores, quebra-sol e lanternas do teto
	for x: float in [-W * 0.18, W * 0.10, W * 0.38]:
		var foot := Vector3(x, sill + 0.015, zf + 0.012)
		b.tube(PackedVector3Array([foot, foot + Vector3(-0.16, 0.035, 0.004), foot + Vector3(-0.34, 0.060, 0.0)]), PackedFloat32Array([0.010, 0.008, 0.006]), black, Color.WHITE, 6)
		b.box(Transform3D(Basis(Vector3.BACK, -0.05), foot + Vector3(-0.30, 0.050, -0.006)), Vector3(0.50, 0.014, 0.014), black)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0, head + 0.015, zf - 0.03)), Vector3(W * 0.88, 0.016, 0.22), 0.006, Mats.painted(Color(0.03, 0.035, 0.04), 0.15))
	for x: float in [-W * 0.38, 0.0, W * 0.38]:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(x, cab_h - 0.045, zf - 0.17)), Vector3(0.13, 0.035, 0.05), 0.012, Mats.painted(Color(0.95, 0.55, 0.12), 0.2))
	if def.get("defletor", false):
		var fair: Array = []
		for k in 9:
			var f := k / 8.0
			var line := PackedVector3Array()
			var half := W * 0.5 - 0.08
			for q in 13:
				var u := lerpf(-1.0, 1.0, q / 12.0)
				var edge := pow(absf(u), 5.0)
				line.append(Vector3(u * half, cab_h - 0.03 + (0.66 * sin(f * PI * 0.5)) * (1.0 - edge * 0.9), lerpf(zf - 0.42, zc + 0.10, f) - 0.10 * edge * (1.0 - f)))
			fair.append(line)
		b.loft(fair, paint, false, false, color, [], Vector3(0, 1, 0.3))
		for s: float in [-1.0, 1.0]:
			b.tri(Vector3(s * (W * 0.5 - 0.08), cab_h - 0.03, zf - 0.52), Vector3(s * (W * 0.5 - 0.08), cab_h - 0.03, zc + 0.10), Vector3(s * (W * 0.5 - 0.10), cab_h + 0.60, zc + 0.10), Vector3(s, 0, 0), paint, color)


static func _ring_z(b: MeshBatch, at: Vector3, r: float, mat: Material) -> void:
	## Cinta em volta do tanque.
	var ring := PackedVector3Array()
	var rad := PackedFloat32Array()
	for k in 33:
		ring.append(at + Vector3(cos(TAU * k / 32.0), sin(TAU * k / 32.0), 0) * r)
		rad.append(0.014)
	b.tube(ring, rad, mat, Color.WHITE, 5)


static func _truck_rear(p: Parts, b: MeshBatch, L: float, W: float, wr: float, zc: float, rear: float, last: float, carga: String) -> void:
	## O que fica embaixo e atrás: proteção lateral, para-barro, barra traseira com lanternas e placa,
	## e as faixas refletivas da lateral.
	var dark := Mats.painted(Color(0.13, 0.13, 0.14), 0.7)
	var steel := Mats.painted(Color(0.62, 0.63, 0.65), 0.35, 0.8)
	var red := Mats.painted(Color(0.78, 0.07, 0.06), 0.35)
	var white := Mats.painted(Color(0.92, 0.92, 0.90), 0.35)
	var hx := W * 0.5
	var ze := -L * 0.5
	var za := zc - 1.15
	var zb := rear + wr + 0.16
	for s: float in [-1.0, 1.0]:
		if za - zb > 0.5:
			for y: float in [wr - 0.02, wr + 0.24]:
				b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (hx - 0.05), y, (za + zb) * 0.5)), Vector3(0.035, 0.10, za - zb), 0.012, steel)
			for z: float in [zb + 0.12, za - 0.12]:
				b.box_at(Vector3(s * (hx - 0.09), wr + 0.14, z), Vector3(0.04, 0.42, 0.05), dark)
		b.box_at(Vector3(s * (hx - 0.28), wr * 0.80, last - wr - 0.12), Vector3(0.5, wr * 1.05, 0.015), dark)
		var tl := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.22, 0.12, 0.03)
		tl.mesh = tm
		tl.material_override = p.brake_mat
		tl.position = Vector3(s * (hx - 0.36), wr + 0.12, ze - 0.030)
		p.root.add_child(tl)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * (hx - 0.27), wr + 0.12, ze - 0.005)), Vector3(0.48, 0.17, 0.05), 0.015, dark)
		b.box_at(Vector3(s * (hx - 0.18), wr + 0.12, ze - 0.030), Vector3(0.10, 0.12, 0.03), blinker(s))
		b.box_at(Vector3(s * (hx - 0.085), wr + 0.12, ze - 0.030), Vector3(0.07, 0.12, 0.03), lamp(-5))
		b.box_at(Vector3(s * 0.45, wr + 0.01, ze + 0.13), Vector3(0.10, 0.36, 0.26), dark)
	# barra contra colisão, zebrada
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, wr - 0.13, ze + 0.02)), Vector3(W - 0.06, 0.13, 0.07), 0.015, white)
	var n := 6
	for k in n:
		b.box_at(Vector3(lerpf(-hx + 0.15, hx - 0.15, k / float(n - 1)), wr - 0.13, ze - 0.017), Vector3(0.17, 0.118, 0.004), red)
	if carga in ["bau", "frigorifico", "carroceria", "tanque", "cacamba"]:
		var y := wr * 2.0 + 0.20
		var z := zc - 0.35
		var k := 0
		while z > ze + 0.2:
			for s: float in [-1.0, 1.0]:
				b.box_at(Vector3(s * (hx + (0.045 if carga in ["bau", "frigorifico"] else 0.012)), y, z), Vector3(0.006, 0.05, 0.26), red if k % 2 == 0 else white)
			z -= 0.52
			k += 1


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
	var floor_y := wr * 2.0 + 0.04
	var sill := floor_y + 0.76
	var head := cab_h - 0.20
	var axle_f := zf - 0.95
	var classic: bool = def.get("frente", "") == "classica"
	# chassi: longarinas, tanque, caixa de bateria
	for s: float in [-1.0, 1.0]:
		b.box_at(Vector3(s * 0.45, wr + 0.08, -0.1), Vector3(0.12, 0.26, L - 0.6), dark)
	b.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(W * 0.5 - 0.15, wr + 0.12, zc - 0.7)), 0.27, 0.27, 0.62, steel, Color.WHITE, 14)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(-(W * 0.5 - 0.3), wr + 0.12, zc - 0.6)), Vector3(0.5, 0.4, 0.6), 0.03, black)
	_truck_cab(p, b, def, color, L, W, cab_h, cab_l, wr, sill, head, axle_f, classic)
	# interior: o mesmo construtor dos carros, numa cabine reta, alta e larga
	var sh := BoxCab.new()
	sh.setup(L, W, cab_h, zf, zc, floor_y, sill, head)
	var xd := W * 0.27
	var room := CabinBuilder.Room.new()
	room.sh = sh
	room.floor_y = floor_y
	room.belt = sill
	room.z_cf = zf - 0.07
	room.z_cr = zc + 0.05
	room.z_back = zc + 0.07
	room.x_d = xd
	room.z_d = zf - 1.15
	room.half = W * 0.5 - 0.09
	room.door_z0 = zf - cab_l * 0.80
	room.door_z1 = zf - 0.12
	var xs: Array = def.get("bancos_cabine", [xd, -xd] if W < 2.3 else [xd, 0.0, -xd])
	for x: float in xs:
		_seat(p, Vector3(x, floor_y, room.z_d), 0.48, "dirigir" if x > 0.2 else "sentado", "motorista" if x > 0.2 else "passageiro")
		p.seats[-1]["ceiling"] = head - floor_y
		p.seats[-1]["foot_z"] = 0.59
	room.seat_y = floor_y + 0.48
	room.rows.append({"z": room.z_d, "xs": xs, "seat_y": room.seat_y, "count": 2 if xs.size() == 2 else 3})
	var driver: Dictionary = p.seats[0]
	var wc := Vector3(xd, floor_y + 0.92, room.z_d + 0.40)
	driver["wheel_center"] = wc - (driver["p"] as Vector3)
	room.top = sill + 0.12
	room.face_z = room.z_d + 0.60
	driver["wheel_r"] = float((CabinBuilder.recipe(String(def.get("id", "")))["volante"] as Dictionary)["r"])
	p.eye = Vector3(xd, floor_y + 0.48 + 0.77, room.z_d - 0.02)
	p.cabin = Vector2(room.z_back, room.z_cf)
	p.front_door_rear = room.door_z0
	CabinBuilder.build(p, room, def, color)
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
			b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, bed + r, cz0 + 0.1)), r, r, cl - 0.2, bpaint, body_col, 28, false)
			for e: float in [cz0 + 0.1, cz1 - 0.1]:
				b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, bed + r, e)), Vector3(r, r, 0.16), bpaint, body_col, 12, 28)
			for k in 4:
				_ring_z(b, Vector3(0, bed + r, lerpf(cz0 + 0.35, cz1 - 0.35, k / 3.0)), r + 0.006, steel)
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
	var axles: Array = [axle_f]
	var rear := float(def.get("eixo_tras", -L * 0.5 + 1.6))
	axles.append(rear)
	if def.get("truck", false):
		axles.append(rear - 1.35)
	for wz: float in axles:
		for s: float in [-1.0, 1.0]:
			var w := _wheel(wr, 0.28 if wz == axles[0] else 0.5, chrome, 3)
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
	_truck_rear(p, b, L, W, wr, zc, rear, axles[-1], String(def.get("carga", "bau")))
	p.seat_driver = Vector3(xd, floor_y + 0.48, room.z_d)
	p.exit_left = Vector3(W * 0.5 + 0.9, 0.0, room.z_d)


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
	var under := Color(0.08, 0.08, 0.09)
	var cc := PackedColorArray()
	for q in lo.ring_plan():
		cc.append(under if q.y < -0.80 else color)
	for z in st:
		rings.append(lo.body_ring(z))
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
	_box_lamps(b, fw * 0.5 - 0.1, Vector2(0.98, zf + 0.012), Vector2(1.2, zr - 0.012), Vector3(0.14, 0.09, 0.05))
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
		mi.mesh = wb.commit(null, true)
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
	gmi.mesh = gb.commit(null, true)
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
	cmi.mesh = cb.commit(null, true)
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
	dmi.mesh = db.commit(null, true)
	deck.add_child(dmi)
	p.wheel_r = wr
	for wz: float in [L * 0.27, -L * 0.27]:
		for s: float in [-1.0, 1.0]:
			var w := Node3D.new()
			var wb := MeshBatch.new()
			wb.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), wr, wr, 0.035, Mats.painted(Color(0.95, 0.9, 0.7), 0.5), Color.WHITE, 12)
			var mi := MeshInstance3D.new()
			mi.mesh = wb.commit(null, true)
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


## Setas e luz de ré em caixinhas, para ônibus, caminhão e moto. Frente e trás no mesmo lado.
static func _box_lamps(b: MeshBatch, x: float, front: Vector2, back: Vector2, size: Vector3, reverse := true) -> void:
	for s: float in [-1.0, 1.0]:
		b.box_at(Vector3(s * x, front.x, front.y), size, blinker(s))
		b.box_at(Vector3(s * x, back.x, back.y), size, blinker(s))
		if reverse:
			b.box_at(Vector3(s * (x - size.x - 0.03), back.x, back.y), size, lamp(-5))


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
