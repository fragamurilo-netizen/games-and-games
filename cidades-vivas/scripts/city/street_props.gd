class_name StreetProps
extends RefCounted
## Mobiliário e fiação da rua (data/rua.json, "mobiliario"), montados por último, quando já se
## sabe onde ficam postes, árvores, bocas de lobo, vagas, lombadas e a calçada de cada lote:
## - fiação de média e baixa tensão entre os postes de concreto, cabos de telefonia mais baixos
##   e com mais barriga, bobina de cabo enrolada em alguns postes;
## - em cada casa e loja, o padrão de energia com o ramal vindo do poste, e a lixeira de grade;
## - orelhão perto do comércio e dos prédios públicos, frades na frente das lojas, banca de
##   jornal na praça e no calçadão;
## - placas de velocidade depois dos cruzamentos, de proibido estacionar nos prédios públicos e
##   de lombada e de escola antes da lombada; caçamba de entulho numa vaga de rua residencial.

const H := CityBuilder.CURB_H


static func build(r: CityBuilder.Result) -> void:
	var mob: Dictionary = DB.street.get("mobiliario", {})
	var placed := {}
	var body := StaticBody3D.new()
	body.name = "mobiliario_colisao"
	body.collision_layer = 1
	body.collision_mask = 0
	r.root.add_child(body)
	var occ: Array = r.occupied.duplicate()
	for k: String in r.street_items:
		for xf: Transform3D in r.street_items[k]:
			occ.append(Vector2(xf.origin.x, xf.origin.z))
	for xf: Transform3D in r.hydrant_spots:
		occ.append(Vector2(xf.origin.x, xf.origin.z))
	for b: Building in r.buildings:
		occ.append(Vector2(b.entrance_world.x, b.entrance_world.z))
	var wires := MeshBatch.new()
	_pole_wires(r, mob, wires)
	_lots(r, mob, placed, occ, body, wires)
	_bancas(r, mob, placed, occ, body)
	_signs(r, mob, placed, occ, body)
	_dumpsters(r, mob, placed, body)
	for key: String in placed:
		var obj := key.get_slice("#", 0)
		var vi := int(key.get_slice("#", 1))
		CityBuilder._multimesh(r.root, "mob_" + key.replace("#", "_"), ObjectBuilder.mesh_for(obj, vi), placed[key])
	if not wires.is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "fiacao"
		mi.mesh = wires.commit()
		# fio fino demais para o mapa de sombra: a sombra sai pontilhada, então fica sem
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.root.add_child(mi)


static func _h01(key: String) -> float:
	return float(absi(hash(key)) % 100003) / 100003.0


static func _free(occ: Array, p: Vector2, radius: float) -> bool:
	for q: Vector2 in occ:
		if q.distance_to(p) < radius:
			return false
	return true


static func _put(r: CityBuilder.Result, placed: Dictionary, body: StaticBody3D, obj: String, xf: Transform3D, vi := 0) -> bool:
	var def: Dictionary = DB.objects.get(obj, {})
	if def.is_empty():
		return false
	vi = vi % ObjectBuilder.variant_count(def)
	var key := "%s#%d" % [obj, vi]
	if not placed.has(key):
		placed[key] = []
	placed[key].append(xf)
	var tam: Array = def.get("tam", [0.5, 0.5, 1.0])
	var cs := CollisionShape3D.new()
	var tags: Array = def.get("tags", [])
	var hgt := minf(float(tam[2]) if tam.size() > 2 else 1.0, 2.2)
	if "placa" in tags or "padrao_energia" in tags:
		var cy := CylinderShape3D.new()
		cy.radius = 0.06
		cy.height = 2.2
		cs.shape = cy
		hgt = 2.2
	else:
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(tam[0]) * 0.9, hgt, float(tam[1]) * 0.9)
		cs.shape = bs
	cs.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, hgt * 0.5, 0))
	body.add_child(cs)
	return true


# ------------------------------------------------------------------ fiação

static func _catenary(b: MeshBatch, a: Vector3, c: Vector3, sag: float, radius: float, mat: Material, n := 10) -> void:
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	for i in n + 1:
		var s := float(i) / n
		pts.append(a.lerp(c, s) - Vector3(0, sag * 4.0 * s * (1.0 - s), 0))
		rs.append(radius)
	b.tube(pts, rs, mat, Color.WHITE, 4)


static func _pole_wires(r: CityBuilder.Result, mob: Dictionary, b: MeshBatch) -> void:
	var span_max := float(mob.get("vao_maximo", 56.0))
	var m_wire := Mats.surface({"p": "liso", "a": str(mob.get("cor_fio", "#1f1f20")), "r": 0.45})
	var m_cable := Mats.surface({"p": "liso", "a": str(mob.get("cor_cabo", "#121213")), "r": 0.7})
	var mv: Array = mob.get("fios_media", [])
	var lv: Array = mob.get("fios_baixa", [])
	var tel: Array = mob.get("fios_telefonia", [])
	var coil_chance := float(mob.get("bobina_chance", 0.3))
	for line: Array in r.pole_lines:
		for i in line.size() - 1:
			var pa: Transform3D = line[i]
			var pb: Transform3D = line[i + 1]
			var span := pa.origin.distance_to(pb.origin)
			if span > span_max:
				continue
			for q: Array in mv:
				_catenary(b, pa * DB.v3(q), pb * DB.v3(q), 0.011 * span, 0.011, m_wire)
			for q: Array in lv:
				_catenary(b, pa * DB.v3(q), pb * DB.v3(q), 0.017 * span, 0.013, m_wire)
			var key := "%.1f|%.1f" % [pa.origin.x, pa.origin.z]
			var n_tel := 2 + int(_h01(key + "tel") * 2.0)
			for k in mini(n_tel, tel.size()):
				var q: Array = tel[k]
				var sag := (0.022 + 0.02 * _h01(key + str(k))) * span
				_catenary(b, pa * DB.v3(q), pb * DB.v3(q), sag, 0.02, m_cable, 12)
			# bobina de cabo de reserva enrolada perto do poste
			if _h01(key + "bob") < coil_chance and tel.size() > 0:
				var dir := (pb.origin - pa.origin).normalized()
				var c := pa * DB.v3(tel[0]) + dir * 0.9 - Vector3(0, 0.45, 0)
				var pts := PackedVector3Array()
				var rs := PackedFloat32Array()
				for j in 17:
					var ang := TAU * j / 16.0
					pts.append(c + dir * cos(ang) * 0.32 + Vector3.UP * sin(ang) * 0.32)
					rs.append(0.035)
				b.tube(pts, rs, m_cable, Color.WHITE, 5)


static func _nearest_pole(r: CityBuilder.Result, p: Vector2, max_d: float) -> Variant:
	var best: Variant = null
	var best_d := max_d
	for line: Array in r.pole_lines:
		for xf: Transform3D in line:
			var d := Vector2(xf.origin.x, xf.origin.z).distance_to(p)
			if d < best_d:
				best_d = d
				best = xf
	return best


# ------------------------------------------------------------------ lotes: padrão, lixeira, orelhão, frades

static func _lots(r: CityBuilder.Result, mob: Dictionary, placed: Dictionary, occ: Array, body: StaticBody3D, wires: MeshBatch) -> void:
	var padrao_kinds: Array = mob.get("padrao_tipos", ["residencia", "comercio"])
	var orelhao_kinds: Array = mob.get("orelhao_tipos", ["comercio", "publico"])
	var frade_kinds: Array = mob.get("frade_tipos", ["comercio"])
	var m_wire := Mats.surface({"p": "liso", "a": str(mob.get("cor_fio", "#1f1f20")), "r": 0.45})
	var ramal_from := DB.v3(mob.get("ramal_de", [0, 8.5, 0.26]))
	var tip := DB.v3(mob.get("padrao_ponta", [0, 5.1, 0.25]))
	var done := {}
	for s: StreetDressing.CurbSide in r.curb_sides:
		for sg: Dictionary in s.segs:
			var b: Building = sg["owner"]
			if b == null or done.has(b.bid):
				continue
			var e := s.uv_of(Vector2(b.entrance_world.x, b.entrance_world.z))
			var ua := float(sg["u0"])
			var ub := float(sg["u1"])
			var ve := float(sg["ve"])
			if e.x < ua or e.x > ub or e.y > ve + 3.0:
				continue
			done[b.bid] = true
			var key := "%s|%d" % [r.def.get("id", ""), b.bid]
			var to_street := atan2(-s.n.x, -s.n.y)
			var to_lot := atan2(s.n.x, s.n.y)
			# padrão de energia junto ao muro, ao lado do portão, com o ramal do poste
			if b.kind in padrao_kinds:
				for du: float in [1.4, -1.4, 2.4, -2.4]:
					var u := e.x + du
					if u < ua + 0.4 or u > ub - 0.4:
						continue
					var p := s.p(u, ve + 0.22)
					if not _free(occ, p, 0.7):
						continue
					var xf := Transform3D(Basis(Vector3.UP, to_street), Vector3(p.x, H, p.y))
					_put(r, placed, body, str(mob.get("padrao", "padrao_energia")), xf)
					occ.append(p)
					var pole: Variant = _nearest_pole(r, p, 34.0)
					if pole != null:
						var pxf: Transform3D = pole
						_catenary(wires, pxf * ramal_from, xf * tip, 0.35, 0.011, m_wire, 10)
					break
			elif b.kind == "apartamentos":
				# prédio: o ramal chega direto na fachada
				var pf := s.p(e.x + 2.0, ve + 0.55)
				var pole2: Variant = _nearest_pole(r, pf, 34.0)
				if pole2 != null:
					var pxf2: Transform3D = pole2
					_catenary(wires, pxf2 * ramal_from, Vector3(pf.x, H + 3.4, pf.y), 0.4, 0.011, m_wire, 10)
			# lixeira de grade na frente da casa
			if b.kind == "residencia":
				for du: float in [-1.8, 1.9, -2.8, 2.9]:
					var u := e.x + du
					if u < ua + 0.4 or u > ub - 0.4:
						continue
					var p := s.p(u, s.cw - 0.32)
					if not _free(occ, p, 0.9):
						continue
					_put(r, placed, body, str(mob.get("lixeira_casa", "lixeira_gaiola")), Transform3D(Basis(Vector3.UP, to_street), Vector3(p.x, H, p.y)))
					occ.append(p)
					break
			# orelhão na faixa de serviço, com a concha virada para a calçada
			if b.kind in orelhao_kinds:
				for du: float in [4.0, -4.0, 6.0, -6.0]:
					var u := e.x + du
					if u < s.u0 + 6.0 or u > s.u1 - 6.0:
						continue
					var p := s.p(u, 1.05)
					if not _free(occ, p, 1.4):
						continue
					_put(r, placed, body, str(mob.get("orelhao", "orelhao")), Transform3D(Basis(Vector3.UP, to_lot), Vector3(p.x, H, p.y)), int(_h01(key + "or") * 3.0))
					occ.append(p)
					break
			# frades na beira da calçada, para carro não subir na frente da loja
			if b.kind in frade_kinds:
				var step := float(mob.get("frade_cada", 2.0))
				var u := ua + 0.8
				while u < ub - 0.8:
					var p := s.p(u, 0.32)
					if absf(u - e.x) > 2.2 and _free(occ, p, 0.9):
						_put(r, placed, body, str(mob.get("frade", "frade")), Transform3D(Basis.IDENTITY, Vector3(p.x, H, p.y)))
						occ.append(p)
					u += step


# ------------------------------------------------------------------ bancas de jornal

static func _bancas(r: CityBuilder.Result, mob: Dictionary, placed: Dictionary, occ: Array, body: StaticBody3D) -> void:
	var banca := str(mob.get("banca", "banca_jornal"))
	var objs: Array = []
	for o in r.def.get("objetos", []):
		objs.append(Vector2(float(o["at"][0]), float(o["at"][1])))
	for s: StreetDressing.CurbSide in r.curb_sides:
		var qd: Dictionary = r.quadras[s.qi]["def"]
		# calçadão largo: uma banca perto de cada ponto de ônibus
		if s.cw >= 6.0:
			for stop: Dictionary in r.bus_stops:
				var sp: Vector3 = stop["pos"]
				var e := s.uv_of(Vector2(sp.x, sp.z))
				if e.x < s.u0 or e.x > s.u1 or e.y < 0.0 or e.y > s.cw:
					continue
				for du: float in [9.0, -9.0, 13.0, -13.0]:
					var p := s.p(e.x + du, s.cw - 3.2)
					if _free(occ, p, 2.6):
						_put(r, placed, body, banca, Transform3D(Basis(Vector3.UP, atan2(-s.n.x, -s.n.y)), Vector3(p.x, H, p.y)))
						occ.append(p)
						break
		# praça: uma banca no canto, de frente para a rua do lado norte
		if qd.has("praca") and s.id == "N":
			var rect: Rect2 = r.quadras[s.qi]["rect"]
			var c: Dictionary = qd.get("calcada", {})
			for corner: Vector2 in [Vector2(rect.position.x + float(c.get("W", 3)) + 2.6, rect.position.y + s.cw + 1.6), Vector2(rect.end.x - float(c.get("E", 3)) - 2.6, rect.position.y + s.cw + 1.6)]:
				if _free(occ, corner, 3.0) and _free(objs, corner, 3.0):
					_put(r, placed, body, banca, Transform3D(Basis(Vector3.UP, PI), Vector3(corner.x, H, corner.y)))
					occ.append(corner)
					break


# ------------------------------------------------------------------ placas

static func _right_curb(r: CityBuilder.Result, rd: RoadNet.Road, t: float, direction: int, v: float) -> Vector2:
	return CityBuilder._road_pt(rd, t, (rd.half + v) * float(direction))


static func _sign_at(r: CityBuilder.Result, placed: Dictionary, occ: Array, body: StaticBody3D, obj: String, rd: RoadNet.Road, t: float, direction: int) -> void:
	## Placa na calçada à direita de quem vem, virada para o motorista.
	for dt: float in [0.0, -3.0, 3.0, -6.0]:
		var p := _right_curb(r, rd, t + dt, direction, 0.45)
		if not CityBuilder._inside_any_quadra(r, p) or not _free(occ, p, 0.9):
			continue
		var f := rd.dir() * float(direction)
		_put(r, placed, body, obj, Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.y)), Vector3(p.x, H, p.y)))
		occ.append(p)
		return


static func _signs(r: CityBuilder.Result, mob: Dictionary, placed: Dictionary, occ: Array, body: StaticBody3D) -> void:
	var speeds: Dictionary = mob.get("placas_velocidade", {})
	var cross_w := CityBuilder.CROSS_W
	for rd: RoadNet.Road in r.net.roads.values():
		# velocidade máxima: depois de cada cruzamento, nos trechos compridos
		var kmh := rd.speed * 3.6
		var best := ""
		var best_d := 1e9
		for k: String in speeds:
			if absf(float(k) - kmh) < best_d:
				best_d = absf(float(k) - kmh)
				best = str(speeds[k])
		for sg in CityBuilder._segments(r.net, rd):
			var t0: float = sg["t0"]
			var t1: float = sg["t1"]
			if t1 - t0 < 45.0 or best == "":
				continue
			for direction: int in [1, -1]:
				if (rd.fwd if direction > 0 else rd.back) <= 0:
					continue
				var start := t0 if direction > 0 else t1
				_sign_at(r, placed, occ, body, best, rd, start + float(direction) * (cross_w + 10.0), direction)
	# lombada e escola, nos dois sentidos, antes da lombada
	for hp: Dictionary in r.humps:
		var rd: RoadNet.Road = r.net.roads[hp["road"]]
		var t := float(hp["t"])
		for direction: int in [1, -1]:
			if (rd.fwd if direction > 0 else rd.back) <= 0:
				continue
			_sign_at(r, placed, occ, body, str(mob.get("placa_lombada", "placa_lombada")), rd, t - float(direction) * 22.0, direction)
			_sign_at(r, placed, occ, body, str(mob.get("placa_escola", "placa_escola")), rd, t - float(direction) * 38.0, direction)
	# proibido estacionar na frente dos prédios públicos
	for s: StreetDressing.CurbSide in r.curb_sides:
		for sg: Dictionary in s.segs:
			var b: Building = sg["owner"]
			if b == null or b.kind != "publico":
				continue
			var u := (float(sg["u0"]) + float(sg["u1"])) * 0.5
			for du: float in [-4.0, 4.0, -7.0, 7.0]:
				var p := s.p(u + du, 0.45)
				if not _free(occ, p, 0.9):
					continue
				var f := Vector2(-s.n.y, s.n.x)
				_put(r, placed, body, str(mob.get("placa_proibido", "placa_proibido_estacionar")), Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.y)), Vector3(p.x, H, p.y)))
				occ.append(p)
				break


# ------------------------------------------------------------------ caçamba

static func _dumpsters(r: CityBuilder.Result, mob: Dictionary, placed: Dictionary, body: StaticBody3D) -> void:
	## Caçamba de entulho numa vaga de rua residencial (a vaga sai da lista, para não nascer carro ali).
	var n := int(mob.get("cacambas", 1))
	if n <= 0 or r.parking.is_empty():
		return
	var cands: Array = []
	for i in r.parking.size():
		var slot: Dictionary = r.parking[i]
		var rd: RoadNet.Road = r.net.roads.get(slot["road"], null)
		if rd == null or rd.prio > 1:
			continue
		cands.append([_h01("%s|%d|cacamba" % [r.def.get("id", ""), i]), i])
	cands.sort()
	var take: Array = []
	for c: Array in cands.slice(0, n):
		take.append(int(c[1]))
	take.sort()
	take.reverse()
	for i: int in take:
		var slot: Dictionary = r.parking[i]
		var pos: Vector3 = slot["pos"]
		var xf := Transform3D(Basis(Vector3.UP, float(slot["yaw"]) + PI * 0.5), Vector3(pos.x, 0.0, pos.z))
		_put(r, placed, body, str(mob.get("cacamba", "cacamba_entulho")), xf)
		r.parking.remove_at(i)
