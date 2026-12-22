class_name StreetDressing
extends RefCounted
## Acabamento das calçadas à brasileira, montado depois dos prédios e da arborização (regras e
## pisos em data/rua.json):
## - cada lote calça o seu trecho de calçada, com junta escura onde um piso encontra o outro;
##   calçada verde, faixa de serviço de cimento junto ao meio-fio, piso tátil nos prédios públicos;
## - meio-fio com quina chanfrada: granito na avenida, caiado ou de concreto nas ruas, amarelo de
##   "proibido parar" nas esquinas e na frente dos prédios públicos;
## - rampa rebaixada com abas inclinadas e piso tátil de alerta em toda ponta de faixa de pedestre
##   (com colisão inclinada, para quem anda descer a rampa de verdade);
## - boca de lobo no meio-fio, com grelha na sarjeta e tampa de concreto na calçada;
## - gola de terra nas árvores da calçada, parte delas com o tronco caiado, e folhas secas (ou
##   flores de ipê) debaixo das copas e acumuladas na sarjeta.

const H := CityBuilder.CURB_H
const K := 0.15            # largura da pedra do meio-fio
const CHAMFER := 0.025     # quina do meio-fio
const RAMP_HALF := 0.95    # meia largura da rampa
const RAMP_WING := 0.4     # abas laterais inclinadas
const RAMP_DEPTH := 0.85   # quanto a rampa entra na calçada
const ALERT_DEPTH := 0.4   # faixa de piso tátil de alerta no alto da rampa
const RAMP_LIP := 0.02     # degrauzinho que sobra no pé da rampa
const BOCA_HALF := 0.5     # meia largura da boca de lobo
const BOCA_H := 0.11
const BOCA_DEPTH := 0.1


class CurbSide:
	## Um lado de quadra: u corre ao longo do meio-fio, v entra na calçada a partir dele.
	var id := ""
	var qi := -1
	var base := Vector2.ZERO
	var a := Vector2(1, 0)
	var n := Vector2(0, 1)
	var u0 := 0.0
	var u1 := 0.0
	var cw := 0.0          # largura da calçada deste lado
	var su0 := 0.0         # trecho da faixa de calçada que é deste lado (as quinas ficam com N e S)
	var su1 := 0.0
	var tu0 := 0.0         # trecho da pedra de cima do meio-fio
	var tu1 := 0.0
	var ramps: Array = []  # u do centro de cada rampa
	var segs: Array = []   # trechos calçados: {u0, u1, ve, style, mat, owner}

	func p(u: float, v: float) -> Vector2:
		return base + a * u + n * v

	func p3(u: float, v: float, y: float) -> Vector3:
		var q := p(u, v)
		return Vector3(q.x, y, q.y)

	func rect(ua: float, ub: float, va: float, vb: float) -> Rect2:
		return Rect2(p(ua, va), Vector2.ZERO).expand(p(ub, vb))

	func n3() -> Vector3:
		return Vector3(n.x, 0.0, n.y)

	func a3() -> Vector3:
		return Vector3(a.x, 0.0, a.y)

	func uv_of(w: Vector2) -> Vector2:
		var rel := w - base
		return Vector2(rel.dot(a), rel.dot(n))


# ------------------------------------------------------------------ preparo (antes da colisão)

static func prepare(r: CityBuilder.Result) -> void:
	## Lados de cada quadra e rampas nas pontas das faixas. Roda antes da colisão das quadras,
	## porque a rampa abre um buraco no bloco da calçada.
	r.curb_sides.clear()
	for qi in r.quadras.size():
		for s: CurbSide in _sides_of(r.quadras[qi], qi):
			r.curb_sides.append(s)
	for rp: Vector2 in r.ramp_points:
		for s: CurbSide in r.curb_sides:
			var w := s.uv_of(rp)
			if absf(w.y) > 0.05 or w.x < s.u0 + 0.5 or w.x > s.u1 - 0.5:
				continue
			if s.cw >= RAMP_DEPTH + ALERT_DEPTH + 0.3:
				s.ramps.append(w.x)
			break


static func _sides_of(q: Dictionary, qi: int) -> Array:
	var rect: Rect2 = q["rect"]
	var c: Dictionary = q["def"].get("calcada", {})
	var cn := float(c.get("N", 0))
	var cs := float(c.get("S", 0))
	var ce := float(c.get("E", 0))
	var cw := float(c.get("W", 0))
	var x0 := rect.position.x
	var z0 := rect.position.y
	var x1 := rect.end.x
	var z1 := rect.end.y
	var iz0 := z0 + maxf(cn, K)
	var iz1 := z1 - maxf(cs, K)
	return [
		_side("N", qi, Vector2(0, z0), Vector2(1, 0), Vector2(0, 1), x0, x1, cn, x0 + K, x1 - K, x0, x1),
		_side("S", qi, Vector2(0, z1), Vector2(1, 0), Vector2(0, -1), x0, x1, cs, x0 + K, x1 - K, x0, x1),
		_side("W", qi, Vector2(x0, 0), Vector2(0, 1), Vector2(1, 0), z0, z1, cw, iz0, iz1, z0 + K, z1 - K),
		_side("E", qi, Vector2(x1, 0), Vector2(0, 1), Vector2(-1, 0), z0, z1, ce, iz0, iz1, z0 + K, z1 - K),
	]


static func _side(id: String, qi: int, base: Vector2, a: Vector2, n: Vector2, u0: float, u1: float, cw: float, su0: float, su1: float, tu0: float, tu1: float) -> CurbSide:
	var s := CurbSide.new()
	s.id = id
	s.qi = qi
	s.base = base
	s.a = a
	s.n = n
	s.u0 = u0
	s.u1 = u1
	s.cw = cw
	s.su0 = su0
	s.su1 = su1
	s.tu0 = tu0
	s.tu1 = tu1
	return s


static func ramp_hole(s: CurbSide, u: float) -> Rect2:
	return s.rect(u - RAMP_HALF - RAMP_WING, u + RAMP_HALF + RAMP_WING, 0.0, RAMP_DEPTH)


static func quadra_collision(r: CityBuilder.Result, body: StaticBody3D, qi: int) -> void:
	## Bloco da quadra sem os vãos das rampas, e uma placa inclinada em cada rampa.
	var rect: Rect2 = r.quadras[qi]["rect"]
	var holes: Array = []
	for s: CurbSide in r.curb_sides:
		if s.qi != qi:
			continue
		for u: float in s.ramps:
			holes.append(ramp_hole(s, u))
			var f3 := s.n3() * RAMP_DEPTH + Vector3.UP * (H - RAMP_LIP)
			var slope_len := f3.length()
			var z := f3 / slope_len
			var x := s.a3()
			var y := z.cross(x)
			if y.y < 0.0:
				x = -x
				y = -y
			var thick := 0.2
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3((RAMP_HALF + RAMP_WING) * 2.0, thick, slope_len)
			cs.shape = bs
			var mid := s.p3(u, RAMP_DEPTH * 0.5, (H + RAMP_LIP) * 0.5)
			cs.transform = Transform3D(Basis(x, y, z), mid - y * thick * 0.5)
			body.add_child(cs)
	for part: Rect2 in subtract([rect], holes):
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(part.size.x, H, part.size.y)
		cs.shape = bs
		cs.position = Vector3(part.get_center().x, H * 0.5, part.get_center().y)
		body.add_child(cs)


static func subtract(rects: Array, holes: Array) -> Array:
	## Retângulos menos os buracos (cada corte vira até quatro pedaços).
	var cur := rects
	for h: Rect2 in holes:
		var nxt: Array = []
		for rr: Rect2 in cur:
			var i := rr.intersection(h)
			if i.size.x <= 0.001 or i.size.y <= 0.001:
				nxt.append(rr)
				continue
			if i.position.y > rr.position.y + 0.001:
				nxt.append(Rect2(rr.position.x, rr.position.y, rr.size.x, i.position.y - rr.position.y))
			if i.end.y < rr.end.y - 0.001:
				nxt.append(Rect2(rr.position.x, i.end.y, rr.size.x, rr.end.y - i.end.y))
			if i.position.x > rr.position.x + 0.001:
				nxt.append(Rect2(rr.position.x, i.position.y, i.position.x - rr.position.x, i.size.y))
			if i.end.x < rr.end.x - 0.001:
				nxt.append(Rect2(i.end.x, i.position.y, rr.end.x - i.end.x, i.size.y))
		cur = nxt
	return cur


# ------------------------------------------------------------------ montagem

static func build(r: CityBuilder.Result) -> void:
	var st: Dictionary = DB.street
	var solid := MeshBatch.new()     # meio-fio, rampas, golas: fazem sombra
	var decal := MeshBatch.new()     # juntas, piso tátil, folhas, grelhas: rente ao chão
	var grass_rects: Array = []
	var holes_q := {}
	for s: CurbSide in r.curb_sides:
		if not holes_q.has(s.qi):
			holes_q[s.qi] = []
		for u: float in s.ramps:
			holes_q[s.qi].append(ramp_hole(s, u))
			holes_q[s.qi].append(s.rect(u - RAMP_HALF, u + RAMP_HALF, RAMP_DEPTH, RAMP_DEPTH + ALERT_DEPTH))
	var styles := _building_styles(r, st)
	for s: CurbSide in r.curb_sides:
		_pave_side(r, st, s, styles, holes_q.get(s.qi, []), solid, decal, grass_rects)
	for s: CurbSide in r.curb_sides:
		var bocas := _bocas_for(r, st, s)
		_curb_side(r, st, s, bocas, solid, decal)
		for u: float in s.ramps:
			_ramp(r, st, s, u, solid)
	_trees(r, st, solid, decal, grass_rects, holes_q)
	_weeds(r, st)
	var mi := MeshInstance3D.new()
	mi.name = "calcadas"
	mi.mesh = solid.commit()
	r.root.add_child(mi)
	var md := MeshInstance3D.new()
	md.name = "calcadas_detalhes"
	md.mesh = decal.commit()
	md.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.root.add_child(md)


static func _hash01(key: String) -> float:
	return float(absi(hash(key)) % 100003) / 100003.0


static func _pick(list: Array, roll: float) -> String:
	var total := 0.0
	for e: Array in list:
		total += float(e[1])
	var acc := 0.0
	for e: Array in list:
		acc += float(e[1]) / maxf(total, 0.0001)
		if roll <= acc:
			return str(e[0])
	return str(list[-1][0]) if not list.is_empty() else "calcada"


static func _building_styles(r: CityBuilder.Result, st: Dictionary) -> Dictionary:
	var cal: Dictionary = st.get("calcada", {})
	var por: Dictionary = cal.get("por_tipo", {})
	var out := {}
	for b: Building in r.buildings:
		var list: Array = por.get(b.kind, por.get("residencia", []))
		var key := "%s|%s|%s" % [r.def.get("id", ""), b.bid, b.lot.get("pos", [])]
		out[b.bid] = _pick(list, _hash01(key)) if not list.is_empty() else str(cal.get("sem_dono", "calcada"))
	return out


static func _side_default(r: CityBuilder.Result, st: Dictionary, s: CurbSide) -> String:
	var cal: Dictionary = st.get("calcada", {})
	var qd: Dictionary = r.quadras[s.qi]["def"]
	if qd.has("piso_calcada"):
		return str(qd["piso_calcada"])
	if qd.has("praca"):
		return str(cal.get("praca", "intertravado_vermelho"))
	return str(cal.get("sem_dono", "calcada"))


static func _pave_side(r: CityBuilder.Result, st: Dictionary, s: CurbSide, styles: Dictionary, holes: Array, solid: MeshBatch, decal: MeshBatch, grass_rects: Array) -> void:
	if s.cw <= K + 0.05 or s.su1 - s.su0 < 0.2:
		return
	var cal: Dictionary = st.get("calcada", {})
	var tatil_kinds: Array = cal.get("tatil", [])
	var qrect: Rect2 = r.quadras[s.qi]["rect"]
	var qd: Dictionary = r.quadras[s.qi]["def"]
	var deflt := _side_default(r, st, s)
	# quem é dono de cada trecho: o prédio logo atrás da calçada
	var owners: Array = []
	for b: Building in r.buildings:
		var c3 := b.world_xf().origin
		if not qrect.has_point(Vector2(c3.x, c3.z)):
			continue
		var xf := b.world_xf()
		var hw := b.plan.w * 0.5
		var hd := b.plan.d * 0.5
		var umin := INF
		var umax := -INF
		var vmin := INF
		for corner: Vector3 in [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]:
			var w := xf * corner
			var uv := s.uv_of(Vector2(w.x, w.z))
			umin = minf(umin, uv.x)
			umax = maxf(umax, uv.x)
			vmin = minf(vmin, uv.y)
		if vmin < s.cw - 0.3 or vmin > s.cw + 2.5:
			continue
		umin = maxf(umin, s.su0)
		umax = minf(umax, s.su1)
		if umax - umin < 1.0:
			continue
		owners.append({"u0": umin, "u1": umax, "ve": vmin if vmin - s.cw < 1.0 else s.cw, "b": b})
	owners.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["u0"]) < float(y["u0"]))
	var praca_tatil: bool = qd.has("praca") and not qd.has("piso_calcada")
	var cursor := s.su0
	for o: Dictionary in owners:
		var ou0 := maxf(float(o["u0"]), cursor)
		var ou1 := float(o["u1"])
		if ou1 - ou0 < 0.5:
			continue
		if ou0 - cursor > 0.05:
			s.segs.append({"u0": cursor, "u1": ou0, "ve": s.cw, "style": deflt, "owner": null, "tatil": praca_tatil})
		var b: Building = o["b"]
		s.segs.append({"u0": ou0, "u1": ou1, "ve": float(o["ve"]), "style": styles.get(b.bid, deflt), "owner": b, "tatil": b.kind in tatil_kinds})
		cursor = ou1
	if s.su1 - cursor > 0.05:
		s.segs.append({"u0": cursor, "u1": s.su1, "ve": s.cw, "style": deflt, "owner": null, "tatil": praca_tatil})
	var m_joint := Mats.surface(str(cal.get("junta", "#3b3935")))
	var prev_style := ""
	for sg: Dictionary in s.segs:
		var ua := float(sg["u0"])
		var ub := float(sg["u1"])
		var ve := float(sg["ve"])
		for band: Array in _bands(cal, str(sg["style"]), ve):
			var m := Mats.surface(str(band[2]))
			for part: Rect2 in subtract([s.rect(ua, ub, float(band[0]), float(band[1]))], holes):
				CityBuilder._rect_quad(solid, part, H, m)
				if str(band[2]) == str(cal.get("verde_grama", "grama_aparada")):
					grass_rects.append(part)
		# junta entre o piso de um lote e o do vizinho
		if prev_style != "" and prev_style != str(sg["style"]):
			for part: Rect2 in subtract([s.rect(ua - 0.012, ua + 0.012, K, maxf(ve, s.cw))], holes):
				CityBuilder._rect_quad(decal, part, H + 0.002, m_joint)
		prev_style = str(sg["style"])
		if bool(sg["tatil"]):
			_tactile(cal, s, sg, holes, decal)


static func _bands(cal: Dictionary, style: String, ve: float) -> Array:
	## Faixas da calçada (de v0 a v1, a partir do meio-fio) e o piso de cada uma.
	if style == "@verde":
		var grass := str(cal.get("verde_grama", "grama_aparada"))
		var livre := str(cal.get("verde_faixa_livre", "calcada_cimento_velho"))
		var g1 := K + float(cal.get("faixa_servico_largura", 0.7)) + 0.1
		var l1 := g1 + float(cal.get("verde_faixa_livre_largura", 1.3))
		if ve - l1 > 0.4:
			return [[K, g1, grass], [g1, l1, livre], [l1, ve, grass]]
		return [[K, g1, grass], [g1, ve, livre]]
	if style.begins_with("@servico:"):
		var piso := style.get_slice(":", 1)
		var fs := K + float(cal.get("faixa_servico_largura", 0.7))
		if ve - fs > 0.8:
			return [[K, fs, str(cal.get("faixa_servico", "calcada_cimento_velho"))], [fs, ve, piso]]
		return [[K, ve, piso]]
	return [[K, ve, style]]


static func _tactile(cal: Dictionary, s: CurbSide, sg: Dictionary, holes: Array, decal: MeshBatch) -> void:
	## Linha de piso tátil direcional no meio da faixa livre; no prédio público, um ramal até a
	## porta com alerta na mudança de direção e na frente da entrada.
	var t := float(cal.get("tatil_distancia_meio_fio", 1.45))
	var ve := float(sg["ve"])
	if ve - t < 0.8:
		return
	var along_x := absf(s.a.x) > 0.5
	var m_line := Mats.surface(str(cal.get("tatil_direcional_x" if along_x else "tatil_direcional_z", "piso_tatil_direcional_x")))
	var m_cross := Mats.surface(str(cal.get("tatil_direcional_z" if along_x else "tatil_direcional_x", "piso_tatil_direcional_z")))
	var m_alert := Mats.surface(str(cal.get("tatil_alerta", "piso_tatil_alerta")))
	var ua := float(sg["u0"]) + 0.3
	var ub := float(sg["u1"]) - 0.3
	if ub - ua < 1.0:
		return
	for part: Rect2 in subtract([s.rect(ua, ub, t, t + 0.25)], holes):
		CityBuilder._rect_quad(decal, part, H + 0.002, m_line)
	var b: Building = sg["owner"]
	if b == null:
		return
	var e := s.uv_of(Vector2(b.entrance_world.x, b.entrance_world.z))
	if e.x < ua + 0.4 or e.x > ub - 0.4 or e.y > ve + 3.0:
		return
	CityBuilder._rect_quad(decal, s.rect(e.x - 0.375, e.x + 0.375, t - 0.25, t + 0.5), H + 0.003, m_alert)
	if ve - 0.5 > t + 0.6:
		CityBuilder._rect_quad(decal, s.rect(e.x - 0.125, e.x + 0.125, t + 0.5, ve - 0.5), H + 0.002, m_cross)
		CityBuilder._rect_quad(decal, s.rect(e.x - 0.375, e.x + 0.375, ve - 0.5, ve), H + 0.003, m_alert)


# ------------------------------------------------------------------ meio-fio, rampas e bocas de lobo

static func _road_at(r: CityBuilder.Result, p: Vector2) -> RoadNet.Road:
	for rd: RoadNet.Road in r.net.roads.values():
		if r.net.road_rect(rd).has_point(p):
			return rd
	return null


static func _curb_base(r: CityBuilder.Result, st: Dictionary, s: CurbSide) -> String:
	var mf: Dictionary = st.get("meio_fio", {})
	var rd := _road_at(r, s.p((s.u0 + s.u1) * 0.5, -1.0))
	if rd == null:
		return str(mf.get("sem_rua", "meio_fio"))
	if rd.prio >= 3:
		return str(mf.get("avenida", "meio_fio_granito"))
	var list: Array = mf.get("rua", [["meio_fio", 1]])
	return _pick(list, _hash01("%s|%s|%s" % [r.def.get("id", ""), r.quadras[s.qi]["id"], s.id]))


static func _bocas_for(r: CityBuilder.Result, st: Dictionary, s: CurbSide) -> Array:
	## Bocas de lobo: perto das esquinas (onde a água corre) e a cada tanto ao longo da quadra,
	## longe das rampas, das árvores, dos postes e das portas.
	var out: Array = []
	var length := s.u1 - s.u0
	if s.cw < 1.5 or length < 16.0:
		return out
	var every := float(st.get("boca_lobo_cada", 38.0))
	var corner := float(st.get("boca_lobo_esquina", 9.0))
	var cands: Array = [s.u0 + corner, s.u1 - corner]
	var inner := length - corner * 2.0
	var n := int(floor(inner / every))
	for i in n:
		cands.append(s.u0 + corner + inner * float(i + 1) / float(n + 1))
	var items: Array = []
	for k: String in r.street_items:
		items.append_array(r.street_items[k])
	items.append_array(r.hydrant_spots)
	for u: float in cands:
		if not r.net.on_road(s.p3(u, -1.0, 0.0)):
			continue
		var ok := true
		for ru: float in s.ramps:
			if absf(u - ru) < RAMP_HALF + RAMP_WING + BOCA_HALF + 1.0:
				ok = false
		var p := s.p(u, 0.6)
		for xf: Transform3D in items:
			if Vector2(xf.origin.x, xf.origin.z).distance_to(p) < 1.6:
				ok = false
		for b: Building in r.buildings:
			if Vector2(b.entrance_world.x, b.entrance_world.z).distance_to(p) < 2.0:
				ok = false
		if ok:
			out.append(u)
	return out


static func _curb_side(r: CityBuilder.Result, st: Dictionary, s: CurbSide, bocas: Array, solid: MeshBatch, decal: MeshBatch) -> void:
	var mf: Dictionary = st.get("meio_fio", {})
	var esquina := float(mf.get("esquina", 5.5))
	var base_id := _curb_base(r, st, s)
	var m_yellow := Mats.surface(str(mf.get("proibido", "meio_fio_amarelo")))
	var m_free := Mats.surface(str(mf.get("sem_rua", "meio_fio")))
	var m_base := Mats.surface(base_id)
	var m_dark := Mats.surface(str(st.get("breu", "#0c0c0b")))
	# zonas de "proibido parar": esquinas e frente de prédio público
	var zones: Array = []
	var cuts: Array = [s.u0, s.u1, s.u0 + esquina, s.u1 - esquina]
	for sg: Dictionary in s.segs:
		var b: Building = sg["owner"]
		if b != null and b.kind == "publico":
			zones.append([float(sg["u0"]), float(sg["u1"])])
			cuts.append_array([float(sg["u0"]), float(sg["u1"])])
	var ramp_iv: Array = []
	for u: float in s.ramps:
		ramp_iv.append([u - RAMP_HALF - RAMP_WING, u + RAMP_HALF + RAMP_WING])
		cuts.append_array([u - RAMP_HALF - RAMP_WING, u + RAMP_HALF + RAMP_WING])
	var boca_iv: Array = []
	for u: float in bocas:
		boca_iv.append([u - BOCA_HALF, u + BOCA_HALF])
		cuts.append_array([u - BOCA_HALF, u + BOCA_HALF])
	cuts.sort()
	var face_n := -s.n3()
	for i in cuts.size() - 1:
		var ua: float = maxf(float(cuts[i]), s.u0)
		var ub: float = minf(float(cuts[i + 1]), s.u1)
		if ub - ua < 0.005:
			continue
		var mid := (ua + ub) * 0.5
		if _inside(ramp_iv, mid):
			continue
		var m := m_base
		if not r.net.on_road(s.p3(mid, -1.0, 0.0)):
			m = m_free
		elif mid - s.u0 < esquina or s.u1 - mid < esquina or _inside(zones, mid):
			m = m_yellow
		var y_face := 0.0
		if _inside(boca_iv, mid):
			y_face = BOCA_H
			# vão escuro da boca de lobo
			solid.quad(s.p3(ua, BOCA_DEPTH, 0.0), s.p3(ub, BOCA_DEPTH, 0.0), s.p3(ub, BOCA_DEPTH, BOCA_H), s.p3(ua, BOCA_DEPTH, BOCA_H), face_n, m_dark)
			solid.quad(s.p3(ua, 0.0, 0.0), s.p3(ua, BOCA_DEPTH, 0.0), s.p3(ua, BOCA_DEPTH, BOCA_H), s.p3(ua, 0.0, BOCA_H), s.a3(), m_dark)
			solid.quad(s.p3(ub, 0.0, 0.0), s.p3(ub, BOCA_DEPTH, 0.0), s.p3(ub, BOCA_DEPTH, BOCA_H), s.p3(ub, 0.0, BOCA_H), -s.a3(), m_dark)
			solid.quad(s.p3(ua, 0.0, BOCA_H), s.p3(ub, 0.0, BOCA_H), s.p3(ub, BOCA_DEPTH, BOCA_H), s.p3(ua, BOCA_DEPTH, BOCA_H), Vector3.DOWN, m)
		# face, quina chanfrada e pedra de cima
		solid.quad(s.p3(ua, 0.0, y_face), s.p3(ub, 0.0, y_face), s.p3(ub, 0.0, H - CHAMFER), s.p3(ua, 0.0, H - CHAMFER), face_n, m)
		solid.quad(s.p3(ua, 0.0, H - CHAMFER), s.p3(ub, 0.0, H - CHAMFER), s.p3(ub, CHAMFER, H), s.p3(ua, CHAMFER, H), (face_n + Vector3.UP).normalized(), m)
		var ta := maxf(ua, s.tu0)
		var tb := minf(ub, s.tu1)
		if tb > ta:
			solid.quad(s.p3(ta, CHAMFER, H), s.p3(tb, CHAMFER, H), s.p3(tb, K, H), s.p3(ta, K, H), Vector3.UP, m)
	for u: float in bocas:
		_boca(st, s, u, decal)
		r.occupied.append(s.p(u, K + 0.38))


static func _inside(ivs: Array, x: float) -> bool:
	for iv: Array in ivs:
		if x > float(iv[0]) and x < float(iv[1]):
			return true
	return false


static func _boca(st: Dictionary, s: CurbSide, u: float, decal: MeshBatch) -> void:
	## Grelha na sarjeta em frente à boca e tampa de concreto na calçada, com os furos de içar.
	var m_dark := Mats.surface(str(st.get("breu", "#0c0c0b")))
	var m_grate := Mats.surface(str(st.get("grelha", "metal_escuro")))
	var m_lid := Mats.surface(str(st.get("boca_lobo_tampa", "calcada_queimado")))
	var y := 0.004
	CityBuilder._rect_quad(decal, s.rect(u - 0.45, u + 0.45, -0.42, -0.02), y, m_dark)
	var yaw := atan2(s.n.x, s.n.y)
	for i in 9:
		var uu := u - 0.4 + 0.1 * i
		var c := s.p3(uu, -0.22, y + 0.006)
		decal.box_at(c, Vector3(0.03, 0.012, 0.4), m_grate, Color.WHITE, yaw)
	for vv: float in [-0.41, -0.03]:
		var c2 := s.p3(u, vv, y + 0.006)
		decal.box_at(c2, Vector3(0.9, 0.012, 0.03), m_grate, Color.WHITE, yaw)
	CityBuilder._rect_quad(decal, s.rect(u - 0.55, u + 0.55, K + 0.03, K + 0.73), H + 0.003, m_lid)
	for du: float in [-0.3, 0.3]:
		CityBuilder._rect_quad(decal, s.rect(u + du - 0.05, u + du + 0.05, K + 0.36, K + 0.4), H + 0.004, m_dark)


static func _ramp(r: CityBuilder.Result, st: Dictionary, s: CurbSide, u: float, solid: MeshBatch) -> void:
	## Rebaixamento: rampa no meio, duas abas inclinadas, o resto do vão plano e o alerta no alto.
	var rp: Dictionary = st.get("rampa", {})
	var m_ramp := Mats.surface(str(rp.get("piso", "calcada_queimado")))
	var m_alert := Mats.surface(str(rp.get("alerta", "piso_tatil_alerta")))
	var m_flat := Mats.surface(_side_default(r, st, s))
	var mf: Dictionary = st.get("meio_fio", {})
	var m_curb := Mats.surface(str(mf.get("proibido", "meio_fio_amarelo")))
	var face_n := -s.n3()
	var u_l := u - RAMP_HALF
	var u_r := u + RAMP_HALF
	var w_l := u_l - RAMP_WING
	var w_r := u_r + RAMP_WING
	var d := RAMP_DEPTH
	var slope_n := (Vector3.UP * d + face_n * (H - RAMP_LIP)).normalized()
	# pé da rampa (degrauzinho) e rampa
	solid.quad(s.p3(u_l, 0.0, 0.0), s.p3(u_r, 0.0, 0.0), s.p3(u_r, 0.0, RAMP_LIP), s.p3(u_l, 0.0, RAMP_LIP), face_n, m_curb)
	solid.quad(s.p3(u_l, 0.0, RAMP_LIP), s.p3(u_r, 0.0, RAMP_LIP), s.p3(u_r, d, H), s.p3(u_l, d, H), slope_n, m_ramp)
	# abas: a face do meio-fio desce até o pé da rampa
	for side: int in [-1, 1]:
		var outer := w_l if side < 0 else w_r
		var inner := u_l if side < 0 else u_r
		var a0 := s.p3(outer, 0.0, H)
		var a1 := s.p3(inner, 0.0, RAMP_LIP)
		var a2 := s.p3(inner, d, H)
		var wn := (a1 - a0).cross(a2 - a0).normalized()
		if wn.y < 0.0:
			wn = -wn
		solid.tri(a0, a1, a2, wn, m_ramp)
		solid.tri(a0, a2, s.p3(outer, d, H), Vector3.UP, m_flat)
		solid.quad(s.p3(outer, 0.0, 0.0), s.p3(inner, 0.0, 0.0), s.p3(inner, 0.0, RAMP_LIP), s.p3(outer, 0.0, H), face_n, m_curb)
	CityBuilder._rect_quad(solid, s.rect(u_l, u_r, d, d + ALERT_DEPTH), H + 0.001, m_alert)


# ------------------------------------------------------------------ árvores da calçada

static func _trees(r: CityBuilder.Result, st: Dictionary, solid: MeshBatch, decal: MeshBatch, grass_rects: Array, holes_q: Dictionary) -> void:
	var gola: Dictionary = st.get("gola", {})
	var cai: Dictionary = st.get("caiacao", {})
	var fol: Dictionary = st.get("folhas", {})
	var leaf_of: Dictionary = fol.get("arvores", {})
	var m_dirt := Mats.surface(str(gola.get("terra", "terra_gola")))
	var m_rim := Mats.surface(str(gola.get("borda", "meio_fio")))
	var m_lime := Mats.surface({"p": "reboco", "a": str(cai.get("cor", "#ebe9e1")), "r": 0.95, "s": 0.5})
	var side := float(gola.get("lado", 1.1))
	var radius := float(fol.get("raio", 2.2))
	var gutter := float(fol.get("sarjeta", 0.4))
	for obj: String in leaf_of:
		var m_leaf := Mats.surface(str(leaf_of[obj]))
		for xf: Transform3D in r.street_items.get(obj, []):
			var p := Vector2(xf.origin.x, xf.origin.z)
			var key := "%s|%.1f|%.1f" % [obj, p.x, p.y]
			var in_grass := false
			for gr: Rect2 in grass_rects:
				if gr.has_point(p):
					in_grass = true
					break
			if not in_grass:
				var hs := side * 0.5
				CityBuilder._rect_quad(solid, Rect2(p - Vector2(hs, hs), Vector2(side, side)), H + 0.003, m_dirt)
				var t := 0.06
				for e: Array in [[0.0, -hs + t * 0.5, side, t], [0.0, hs - t * 0.5, side, t], [-hs + t * 0.5, 0.0, t, side - 2 * t], [hs - t * 0.5, 0.0, t, side - 2 * t]]:
					solid.box_at(Vector3(p.x + e[0], H + 0.025, p.y + e[1]), Vector3(e[2], 0.05, e[3]), m_rim)
			# tronco caiado até a altura do joelho e um pouco mais
			if _hash01(key + "cal") < float(cai.get("chance", 0.45)):
				var top := xf * Vector3(0.037, 1.1, 0.015) if obj == "arvore_copa" else xf * Vector3(0.06, 1.1, 0.0)
				var r0 := 0.235 if obj == "arvore_copa" else 0.195
				var r1 := 0.2 if obj == "arvore_copa" else 0.16
				solid.tube(PackedVector3Array([xf.origin + Vector3(0, 0.02, 0), top]), PackedFloat32Array([r0, r1]), m_lime, Color.WHITE, 10)
			# folhas no chão debaixo da copa (só na calçada) e um monte junto ao meio-fio
			var off := Vector2(_hash01(key + "x") - 0.5, _hash01(key + "z") - 0.5) * 1.2
			var full := Rect2(p + off - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
			for qi in r.quadras.size():
				var qr: Rect2 = r.quadras[qi]["rect"]
				if not qr.intersects(full):
					continue
				for part: Rect2 in subtract([qr.intersection(full)], holes_q.get(qi, [])):
					if part.size.x > 0.1 and part.size.y > 0.1:
						_uv_quad(decal, part, full, H + 0.005, m_leaf)
			for s: CurbSide in r.curb_sides:
				var w := s.uv_of(p)
				if w.y < 0.0 or w.y > minf(s.cw, 2.0) or w.x < s.u0 or w.x > s.u1:
					continue
				if not r.net.on_road(s.p3(w.x, -1.0, 0.0)):
					break
				var ua := w.x - 2.6 + off.x
				var ub := w.x + 2.6 + off.x
				var gr2 := s.rect(ua, ub, -gutter, 0.0)
				_uv_quad(decal, gr2, gr2, 0.01, m_leaf)
				break


static func _uv_quad(b: MeshBatch, part: Rect2, full: Rect2, y: float, mat: Material) -> void:
	## Quadrado com UV relativo ao retângulo inteiro (as folhas rareiam para a borda dele).
	var a := part.position
	var c := part.end
	var pts := [Vector2(a.x, a.y), Vector2(c.x, a.y), Vector2(c.x, c.y), Vector2(a.x, c.y)]
	var uvs := PackedVector2Array()
	for q: Vector2 in pts:
		uvs.append((q - full.position) / full.size)
	b.quad(Vector3(pts[0].x, y, pts[0].y), Vector3(pts[1].x, y, pts[1].y), Vector3(pts[2].x, y, pts[2].y), Vector3(pts[3].x, y, pts[3].y), Vector3.UP, mat, Color.WHITE, uvs)


# ------------------------------------------------------------------ mato

static func _weeds(r: CityBuilder.Result, st: Dictionary) -> void:
	## Touceiras de capim onde o concreto encontra outra coisa: pé do meio-fio (rua velha tem
	## mais), junta da calçada com o muro dos lotes, pé dos postes e das gola das árvores.
	var cfg: Dictionary = st.get("mato", {})
	if cfg.is_empty():
		return
	var mats := [
		Mats.foliage(DB.col(cfg.get("verde_a", "#3d5a22")), DB.col(cfg.get("verde_b", "#8fa24a")), 3),
		Mats.foliage(DB.col(cfg.get("seco_a", "#6d6a36")), DB.col(cfg.get("seco_b", "#b8a75c")), 3),
	]
	var gutter_step: Array = cfg.get("sarjeta_passo", [0.6, 3.2])
	var wall_step: Array = cfg.get("muro_passo", [0.8, 4.0])
	var wall_chance := float(cfg.get("muro_chance", 0.55))
	var b := MeshBatch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(r.def.get("id", "")) + "|mato")
	for s: CurbSide in r.curb_sides:
		var rd := _road_at(r, s.p((s.u0 + s.u1) * 0.5, -1.0))
		if rd != null:
			var dens := 0.35 + RoadSurface.road_age(rd)
			var ramp_iv: Array = []
			for ru: float in s.ramps:
				ramp_iv.append([ru - RAMP_HALF - RAMP_WING - 0.2, ru + RAMP_HALF + RAMP_WING + 0.2])
			var u := s.u0 + rng.randf_range(0.5, 3.0)
			while u < s.u1 - 0.5:
				if not _inside(ramp_iv, u) and r.net.on_road(s.p3(u, -1.0, 0.0)):
					_tuft(b, mats[rng.randi() % 2], s.p3(u, -0.06 - rng.randf() * 0.06, 0.0), rng, 1.0)
				u += rng.randf_range(float(gutter_step[0]), float(gutter_step[1])) / dens
		for sg: Dictionary in s.segs:
			if sg["owner"] == null:
				continue
			var ve := float(sg["ve"])
			var u2 := float(sg["u0"]) + rng.randf_range(0.3, 2.0)
			while u2 < float(sg["u1"]) - 0.3:
				if rng.randf() < wall_chance:
					_tuft(b, mats[rng.randi() % 2], s.p3(u2, ve + 0.3, H), rng, 0.85)
				u2 += rng.randf_range(float(wall_step[0]), float(wall_step[1]))
	var per_pole := int(cfg.get("pe_de_poste", 2))
	for k: String in r.street_items:
		if not (k.begins_with("poste") or k.begins_with("arvore")):
			continue
		for xf: Transform3D in r.street_items[k]:
			for i in rng.randi_range(0, per_pole):
				var ang := rng.randf() * TAU
				var rad := rng.randf_range(0.22, 0.42)
				_tuft(b, mats[rng.randi() % 2], xf.origin + Vector3(cos(ang) * rad, 0.004, sin(ang) * rad), rng, 0.8)
	if b.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "mato"
	mi.mesh = b.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.root.add_child(mi)


static func _tuft(b: MeshBatch, mat: Material, p: Vector3, rng: RandomNumberGenerator, scale: float) -> void:
	## Folhas finas abertas em leque, cada uma dobrada para fora e afinando até a ponta.
	var tall := rng.randf_range(0.14, 0.32) * scale
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.55), Vector2(0, 0.55)])
	var tip_uvs := PackedVector2Array([Vector2(0, 0.55), Vector2(1, 0.55), Vector2(0.5, 1), Vector2(0.5, 1)])
	var start := rng.randf() * TAU
	for k in 11:
		var ang := start + k * TreeMesh.GOLDEN
		var out := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-out.z, 0, out.x) * rng.randf_range(0.004, 0.008)
		var h := tall * rng.randf_range(0.55, 1.1)
		var root := p + out * rng.randf_range(0.0, 0.05) * scale
		var bend := root + out * h * 0.22 + Vector3.UP * h * 0.6
		var tip := root + out * h * rng.randf_range(0.5, 0.95) + Vector3.UP * h
		var shade := rng.randf()
		var low := Color(shade, 0.35, 0, 0)
		var half := Color(shade, 0.8, 0, 0.45)
		var top := Color(shade, 1, 0, 1)
		var n := (Vector3.UP + out * 0.4).normalized()
		b.quad_cols(root - side, root + side, bend + side * 0.85, bend - side * 0.85, n, mat, PackedColorArray([low, low, half, half]), uvs)
		b.quad_cols(bend - side * 0.85, bend + side * 0.85, tip + side * 0.1, tip - side * 0.1, n, mat, PackedColorArray([half, half, top, top]), tip_uvs)
