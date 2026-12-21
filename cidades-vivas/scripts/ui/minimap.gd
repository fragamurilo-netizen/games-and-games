extends Control
## Minimapa que gira com a câmera. Por baixo, o mapa do estado com as ruas, calçadas, prédios,
## praças e matas desenhadas de perto (StateMap); por cima, carros, ônibus, polícia, ícones dos
## serviços (hospital, delegacia, escola, mercado, hotel, bombeiros), nomes das ruas, rota do
## GPS e marcas na borda para o destino e a casa quando ficam fora do quadro. Afasta o zoom
## dirigindo rápido.

const ROUTE := Color("ff5d8f")
const ZOOM_FOOT := 2.1
const ZOOM_FAST := 1.0
const POI := {
	"hospital": ["saude", Color("d64545")], "upa": ["saude", Color("d64545")], "posto_saude": ["saude", Color("e06767")],
	"delegacia": ["policia", Color("2f5fb3")], "batalhao": ["policia", Color("2f5fb3")], "base_policia": ["policia", Color("3d6fc4")],
	"bombeiros": ["fogo", Color("e0612f")], "escola": ["escola", Color("d39a22")], "creche": ["escola", Color("d39a22")],
	"faculdade": ["escola", Color("b9861c")], "hotel": ["cama", Color("8a5fb0")], "pousada": ["cama", Color("8a5fb0")],
	"supermercado": ["carrinho", Color("2e9e6a")], "atacarejo": ["carrinho", Color("2e9e6a")],
}
var game: Node
var tex: ImageTexture
var origin := Vector2.ZERO
var scale_px := ZOOM_FOOT
var taxi: Vehicle
var _cells: Dictionary = {}       # Vector2i -> {"names": [[nome, a, b]], "pois": [[uso, pos]]}

func build_image() -> void:
	var nav: Nav = game.nav
	var city: CityBuilder.Result = game.city
	var img := Image.create(nav.size.x, nav.size.y, false, Image.FORMAT_RGBA8)
	origin = nav.origin
	# O terreno estadual continua por baixo da faixa inicial, inclusive a
	# vegetação. A planta baixa dos vizinhos não deve vazar pelo minimapa.
	var detailed := game.get("costa") != null
	var c_land := Color.TRANSPARENT if detailed else Color("d2cabc")
	var c_hill := Color(0.45, 0.56, 0.34, 0.32) if detailed else Color("819365")
	var c_sand := Color("ebd5a1")
	var c_water := Color("90d4de")
	var c_block := StateMap.SIDEWALK
	var c_road: Color = StateMap.ASPHALT[0]
	var c_cross := Color("faf7ed")
	var roofs: Array[Color] = []
	for b: Building in city.buildings:
		roofs.append(StateMap.CIVIC_ROOF.get(b.kind, StateMap.ROOF.get(b.kind, Color("979b9e"))))
	var tr := city.terrain
	for z in nav.size.y:
		for x in nav.size.x:
			var cc := Vector2i(x, z)
			var wp := nav.cell_pos(cc)
			var col := c_land
			var h := tr.height(wp.x, wp.z)
			if h < tr.sea_level - 0.05:
				col = c_water.lerp(Color("5daed5"), clampf((tr.sea_level - h) / 6.0, 0.0, 1.0))
			elif wp.z > tr.sand_z - 1.0:
				col = c_sand
			elif h > 2.5:
				col = c_hill
			if detailed and col.a > 0:
				var edge := mini(mini(x, nav.size.x - 1 - x), mini(z, nav.size.y - 1 - z))
				col.a *= smoothstep(0.0, 30.0, float(edge))
			var bid := nav.bid_map[z * nav.size.x + x]
			if bid >= 0:
				col = roofs[bid] if bid < roofs.size() else Color("9aa6a7")
				if x == 0 or z == 0 or nav.bid_map[z * nav.size.x + x - 1] != bid or nav.bid_map[(z - 1) * nav.size.x + x] != bid:
					col = col.darkened(0.27)
			img.set_pixel(x, z, col)
	for q in city.quadras:
		var rc: Rect2 = q["rect"]
		for z in range(int(rc.position.y - origin.y), int(rc.end.y - origin.y)):
			for x in range(int(rc.position.x - origin.x), int(rc.end.x - origin.x)):
				if x >= 0 and z >= 0 and x < nav.size.x and z < nav.size.y and nav.bid_map[z * nav.size.x + x] < 0:
					img.set_pixel(x, z, c_block)
	# O custo de navegação cai no trecho inteiro da travessia. Recupere
	# a base do asfalto antes de pintar as listras e os canteiros da avenida.
	var bounds := Rect2i(Vector2i.ZERO, nav.size)
	for rd: RoadNet.Road in city.net.roads.values():
		var rc := city.net.road_rect(rd)
		var start := Vector2i((rc.position - origin).floor())
		var stop := Vector2i((rc.end - origin).floor()) + Vector2i.ONE
		img.fill_rect(Rect2i(start, stop - start).intersection(bounds), c_road)
		for sg: Dictionary in CityBuilder._segments(city.net, rd):
			var margin := CityBuilder.CROSS_W + 1.6
			var a := float(sg.t0) + (margin if int(sg.i0) >= 0 else 0.0)
			var b := float(sg.t1) - (margin if int(sg.i1) >= 0 else 0.0)
			if b <= a:
				continue
			if rd.median > 0.0:
				var edge := CityBuilder._road_pt(rd, a, -rd.median * 0.5)
				var end := CityBuilder._road_pt(rd, b, rd.median * 0.5)
				var median := Rect2i(Vector2i((edge - origin).round()), Vector2i((end - edge).round())).abs()
				img.fill_rect(median.intersection(bounds), Color("869664"))
			elif rd.fwd > 0 and rd.back > 0:
				for t in range(ceili(a), floori(b), 4):
					var pt := Vector2i((CityBuilder._road_pt(rd, t, 0.0) - origin).floor())
					if bounds.has_point(pt):
						img.set_pixelv(pt, Color("d7b974"))
	for cw: Rect2 in city.crosswalks:
		var rect := Rect2i(Vector2i((cw.position - origin).round()), Vector2i(cw.size.round())).intersection(bounds)
		for z in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var stripe := x if cw.size.x > cw.size.y else z
				if stripe % 2 == 0 and city.net.on_road(nav.cell_pos(Vector2i(x, z))):
					img.set_pixel(x, z, c_cross)
	img.generate_mipmaps()
	tex = ImageTexture.create_from_image(img)

func _to_map(p: Vector3) -> Vector2:
	return Vector2(p.x - origin.x, p.z - origin.y)

## Nomes de rua (trechos retos compridos) e serviços de uma célula do mapa grande; guardado.
func _cell_info(cv: CostaVerde, k: Vector2i) -> Dictionary:
	if _cells.has(k):
		return _cells[k]
	var names: Array = []
	# As sete ruas de Porto Aurora são modeladas na cena e não estão em vias.dat.
	if k.x in [-1, 0] and k.y in [-1, 0]:
		for r: Dictionary in game.city.def.get("ruas", []):
			var ra := Vector2(r.de[0], r.de[1])
			var rb := Vector2(r.ate[0], r.ate[1])
			if Rect2(Vector2(k) * WorldData.CELL, Vector2.ONE * WorldData.CELL).intersects(Rect2(ra, rb-ra).abs().grow(1)):
				names.append([r.nome, ra, rb])
	for rd: Dictionary in cv.data.roads_in_cell(k.x, k.y):
		var nm := String(rd["name"])
		if nm == "":
			continue
		var pts: PackedVector3Array = rd["pts"]
		var fl: PackedByteArray = rd["flags"]
		# junta pontos seguidos enquanto a via segue quase reta
		var i := 0
		while i < pts.size() - 1:
			if (fl[i] & fl[i + 1] & WorldData.V_TUNNEL) != 0:
				i += 1
				continue
			var a := Vector2(pts[i].x, pts[i].z)
			var j := i + 1
			var dir := (Vector2(pts[j].x, pts[j].z) - a).normalized()
			while j + 1 < pts.size():
				var nd := (Vector2(pts[j + 1].x, pts[j + 1].z) - Vector2(pts[j].x, pts[j].z)).normalized()
				if nd.dot(dir) < 0.985:
					break
				j += 1
			var b := Vector2(pts[j].x, pts[j].z)
			if a.distance_to(b) > 24.0:
				names.append([nm, a, b])
			i = j
	var pois: Array = []
	var civic: CivicPlan = CivicPlan._shared if CivicPlan._shared_for == cv.data else null
	if civic:
		for bd: Dictionary in cv.data.buildings_in_cell(k.x, k.y):
			var uso := String(civic.info(int(bd["id"])).get("uso", ""))
			if POI.has(uso):
				pois.append([uso, Vector2(float(bd["x"]), float(bd["z"]))])
	var info := {"names": names, "pois": pois}
	_cells[k] = info
	if _cells.size() > 80:
		_cells.erase(_cells.keys()[0])
	return info

func _draw() -> void:
	if tex == null or game.player == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("1b2026"))
	var cam: CameraRig = game.camera
	var f := cam.forward_flat()
	var ang := -PI * 0.5 - atan2(f.z, f.x)
	# zoom abre com a velocidade (dirigindo rápido dá para ver o próximo cruzamento)
	var kmh := 0.0
	var my_car: Vehicle = null
	if game.player.mode == Player.DRIVE and is_instance_valid(game.player.vehicle):
		my_car = game.player.vehicle
		kmh = absf(my_car.speed) * 3.6
	var zt := lerpf(ZOOM_FOOT, ZOOM_FAST, clampf((kmh - 25.0) / 70.0, 0.0, 1.0))
	scale_px = lerpf(scale_px, zt, 0.04)
	var c := size * 0.5 + Vector2(0, 26)
	var ppos: Vector3 = game.player.global_position
	var pp: Vector2 = _to_map(ppos)
	draw_set_transform(c, ang, Vector2(scale_px, scale_px))
	# o estado inteiro por baixo (mapa de Costa Verde + ruas, prédios e matas das células de perto)
	var costa: CostaVerde = game.get("costa")
	if costa:
		StateMap.draw_world(self, costa, Vector2(ppos.x, ppos.z), ppos)
	draw_texture(tex, -pp)
	# carros (na cor de cada um), estacionados e andando
	_draw_cars(pp, ppos, my_car)
	# pontos de ônibus
	for st: Dictionary in game.city.bus_stops:
		var sp := _to_map(st["pos"]) - pp
		draw_circle(sp, 2.4, Color(0, 0, 0, 0.45))
		draw_circle(sp, 1.8, Color("3cc8c0"))
	# polícia
	for car: Vehicle in game.crime.cars:
		if is_instance_valid(car):
			draw_circle(_to_map(car.global_position) - pp, 3.0, Color("2e86ff") if Engine.get_process_frames() % 30 < 15 else Color("ff4d5a"))
	for cop in game.crime.cops:
		if is_instance_valid(cop) and cop.alive():
			draw_circle(_to_map(cop.global_position) - pp, 1.8, Color("4d8dff"))
	if is_instance_valid(taxi):
		draw_circle(_to_map(taxi.global_position) - pp, 3.2, Color("f4d03f"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var to_screen := func(w: Vector2) -> Vector2: return c + (w - Vector2(ppos.x, ppos.z)).rotated(ang) * scale_px
	game.hud.gps.draw_path(self, to_screen, true)
	# nomes de rua e ícones dos serviços (sempre em pé, na tela)
	if costa and costa.ready_ok:
		_draw_street_names(costa, ppos, to_screen)
	_draw_pois(costa, ppos, to_screen)
	# casa e destino: no mapa ou presos na borda apontando para onde estão
	var home: Building = game.city.index.building(int(game.sim.player_home.get("bid", -1)))
	if home:
		_edge_marker(to_screen.call(Vector2(home.entrance_world.x, home.entrance_world.z)), "casa", Color("ff6b4a"))
	var dq: Vector3 = game.hud.gps_target()
	if dq.is_finite():
		_edge_marker(to_screen.call(Vector2(dq.x, dq.z)), "destino", ROUTE)
	# jogador: seta na direção em que olha
	var yaw: float = game.player.rotation.y
	if my_car:
		yaw = my_car.rotation.y
	var wd := Vector2(sin(yaw), cos(yaw)).rotated(ang)
	var side := Vector2(-wd.y, wd.x)
	var tip := c + wd * 11.0
	var pts := PackedVector2Array([tip, c - wd * 7.0 + side * 7.0, c - wd * 3.0, c - wd * 7.0 - side * 7.0])
	draw_circle(c, 15.0, Color(1, 1, 1, 0.10))
	draw_colored_polygon(pts, Color.WHITE)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0, 0, 0, 0.6), 1.5, true)
	# Norte fixo no canto com agulha giratória. Deixa livres as
	# quatro bordas para os destinos, mesmo com a rota ativa.
	var font: Font = game.hud.f_cond
	var north := Vector2(size.x - 27, 29)
	var n := Vector2.UP.rotated(ang)
	var e := Vector2(-n.y, n.x)
	draw_circle(north, 19, Color("0a1422e5"))
	draw_arc(north, 18, 0, TAU, 32, Color("7491a4"), 1.2, true)
	draw_colored_polygon(PackedVector2Array([north+n*15, north-e*5, north+e*5]), Color("ff805d"))
	draw_colored_polygon(PackedVector2Array([north-n*13, north-e*5, north+e*5]), Color("c6d4de"))
	draw_circle(north, 7, Color("101e2e"))
	draw_string(font, north + Vector2(-5, 5), "N", HORIZONTAL_ALIGNMENT_CENTER, 10, 14, Color.WHITE)
	# escala
	var m := 25.0 if scale_px > 1.5 else 50.0
	var bar := m * scale_px
	var b0 := Vector2(size.x - 18.0 - bar, size.y - 14.0)
	draw_line(b0, b0 + Vector2(bar, 0), Color(0, 0, 0, 0.5), 4.0)
	draw_line(b0, b0 + Vector2(bar, 0), Color(1, 1, 1, 0.85), 2.0)
	draw_line(b0 + Vector2(0, -4), b0 + Vector2(0, 2), Color(1, 1, 1, 0.85), 2.0)
	draw_line(b0 + Vector2(bar, -4), b0 + Vector2(bar, 2), Color(1, 1, 1, 0.85), 2.0)
	var mt := "%d m" % int(m)
	var mw := font.get_string_size(mt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string_outline(font, b0 + Vector2(bar - mw, -6), mt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.6))
	draw_string(font, b0 + Vector2(bar - mw, -6), mt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.9))

func _car_poly(v: Vehicle, pp: Vector2, grow: float) -> PackedVector2Array:
	var p := _to_map(v.global_position) - pp
	var bz := v.global_transform.basis.z
	var fw := Vector2(bz.x, bz.z).normalized()
	var sd := Vector2(-fw.y, fw.x)
	var hl := v.length * 0.5 + grow
	var hw := v.width * 0.5 + grow
	return PackedVector2Array([p + fw * hl + sd * hw, p + fw * hl - sd * hw, p - fw * hl - sd * hw, p - fw * hl + sd * hw])

func _draw_cars(pp: Vector2, ppos: Vector3, mine: Vehicle) -> void:
	var list: Array = []
	var tr: Traffic = game.get("traffic")
	if tr:
		for v: Vehicle in tr.parked:
			list.append(v)
		for cr: Traffic.Car in tr.cars:
			list.append(cr.v)
	var rt: RegionTraffic = game.get("region_traffic")
	if rt:
		for rc: RegionTraffic.RCar in rt.cars:
			list.append(rc.v)
	var reach := 260.0 / scale_px * 2.1
	for v: Vehicle in list:
		if not is_instance_valid(v) or v == mine or v.is_police or v == taxi:
			continue
		var gp := v.global_position
		if absf(gp.x - ppos.x) > reach or absf(gp.z - ppos.z) > reach:
			continue
		draw_colored_polygon(_car_poly(v, pp, 0.35), Color(0, 0, 0, 0.5))
		var col := v.color
		if v.is_bus:
			col = Color("2f9e8f")
		elif v.is_taxi:
			col = Color("f4d03f")
		draw_colored_polygon(_car_poly(v, pp, 0.0), col)

func _draw_street_names(cv: CostaVerde, ppos: Vector3, to_screen: Callable) -> void:
	var k0 := CostaVerde.cell_of(ppos)
	var here := Vector2(ppos.x, ppos.z)
	var cands: Array = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for e: Array in _cell_info(cv, k0 + Vector2i(dx, dz))["names"]:
				var a: Vector2 = e[1]
				var b: Vector2 = e[2]
				var q := Geometry2D.get_closest_point_to_segment(here, a, b)
				if q.distance_squared_to(here) < 260.0 * 260.0 / (scale_px * scale_px):
					cands.append([q.distance_to(here), e[0], a, b])
	cands.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var font: Font = game.hud.f_med
	var used := {}
	var placed: Array = []
	var view := Rect2(Vector2(18, 49), size - Vector2(36, 74))
	for cd: Array in cands:
		if used.size() >= 4:
			break
		var nm: String = cd[1]
		if used.has(nm):
			continue
		var sa: Vector2 = to_screen.call(cd[2])
		var sb: Vector2 = to_screen.call(cd[3])
		# o pedaço do trecho que aparece no quadro
		var cut := _clip(sa, sb, view)
		if cut.is_empty():
			continue
		sa = cut[0]
		sb = cut[1]
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		if sa.distance_to(sb) < w + 12.0:
			continue
		var mid := (sa + sb) * 0.5
		var clash := false
		for pq: Vector2 in placed:
			if pq.distance_to(mid) < 60.0:
				clash = true
				break
		if clash or mid.distance_to(size * 0.5 + Vector2(0, 26)) < 22.0:
			continue
		var a := (sb - sa).angle()
		if a > PI * 0.5:
			a -= PI
		elif a < -PI * 0.5:
			a += PI
		draw_set_transform(mid, a, Vector2.ONE)
		draw_string_outline(font, Vector2(-w * 0.5, 5), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0.05, 0.06, 0.08, 0.75))
		draw_string(font, Vector2(-w * 0.5, 5), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.95))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		used[nm] = true
		placed.append(mid)

static func _clip(a: Vector2, b: Vector2, r: Rect2) -> PackedVector2Array:
	## Recorta o segmento a-b no retângulo r (Liang-Barsky); vazio se fica todo fora.
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	var p := [-d.x, d.x, -d.y, d.y]
	var q := [a.x - r.position.x, r.end.x - a.x, a.y - r.position.y, r.end.y - a.y]
	for i in 4:
		if absf(p[i]) < 1e-6:
			if q[i] < 0.0:
				return PackedVector2Array()
			continue
		var t: float = q[i] / p[i]
		if p[i] < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
	if t0 > t1:
		return PackedVector2Array()
	return PackedVector2Array([a + d * t0, a + d * t1])

func _draw_pois(_cv: CostaVerde, ppos: Vector3, to_screen: Callable) -> void:
	## Ícones dos lugares de verdade (MapPlaces): os de mais prioridade ganham quando encostam.
	var mp := MapPlaces.of(game)
	var view := Rect2(Vector2(10, 10), size - Vector2(20, 20))
	var reach := size.length() * 0.6 / maxf(scale_px, 0.1)
	var taken: Array[Rect2] = []
	var shown := 0
	for pl: Dictionary in mp.in_rect(Rect2(Vector2(ppos.x, ppos.z) - Vector2(reach, reach), Vector2(reach, reach) * 2.0)):
		var c: Dictionary = mp.cat_by_id[pl["cat"]]
		if not c.get("mini", true) or scale_px < float(c.get("mini_zoom", 0.0)):
			continue
		var sp: Vector2 = to_screen.call(pl["pos"])
		if not view.has_point(sp):
			continue
		var box := Rect2(sp - Vector2(9, 9), Vector2(18, 18))
		var clash := false
		for t in taken:
			if t.intersects(box):
				clash = true
				break
		if clash:
			continue
		taken.append(box)
		MapPlaces.draw_icon(self, sp, c, 7.5, mp.is_open(pl) == 0)
		shown += 1
		if shown >= 40:
			break
	_draw_focus_place(ppos, to_screen)


## O lugar mais perto do jogador (a menos de 25 m) ganha o nome embaixo do minimapa.
func _draw_focus_place(ppos: Vector3, to_screen: Callable) -> void:
	var mp := MapPlaces.of(game)
	var best: Dictionary = {}
	var bd := 25.0
	for pl: Dictionary in mp.in_rect(Rect2(Vector2(ppos.x, ppos.z) - Vector2(25, 25), Vector2(50, 50))):
		var d: float = (pl["pos"] as Vector2).distance_to(Vector2(ppos.x, ppos.z))
		if d < bd and pl["cat"] != "onibus":
			bd = d
			best = pl
	if best.is_empty():
		return
	var font: Font = game.hud.f_cond
	var sp: Vector2 = to_screen.call(best["pos"])
	var txt := "%s  ·  %s" % [best["nome"], mp.status(best)]
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var at := Vector2(clampf(sp.x - w * 0.5, 8.0, size.x - w - 8.0), clampf(sp.y + 22.0, 20.0, size.y - 8.0))
	draw_rect(Rect2(at + Vector2(-6, -14), Vector2(w + 12, 19)), Color(0.04, 0.06, 0.09, 0.82))
	draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.95))


func _clamp_to_frame(sp: Vector2, inset: float) -> Vector2:
	var ctr := size * 0.5
	var d := sp - ctr
	var half := ctr - Vector2(inset, inset)
	var t := 1.0
	if absf(d.x) > 0.001:
		t = minf(t, half.x / absf(d.x))
	if absf(d.y) > 0.001:
		t = minf(t, half.y / absf(d.y))
	return ctr + d * t

func _edge_marker(sp: Vector2, kind: String, col: Color) -> void:
	## Dentro do quadro: o alfinete (destino) ou a casinha (casa). Fora: preso na borda, com
	## uma ponta virada para onde está.
	var inside := Rect2(Vector2(12, 12), size - Vector2(24, 24)).has_point(sp)
	var at := sp if inside else _clamp_to_frame(sp, 16.0)
	if game.hud.lbl_dist.visible and at.y < 55 and at.x < game.hud.lbl_dist.size.x + 20:
		at.y = 55
		inside = false
	if at.y < 55 and at.x > size.x - 56:
		at.y = 55
		inside = false
	if not inside:
		var dir := (sp - at).normalized()
		var sd := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([at + dir * 13.0, at + dir * 5.0 + sd * 6.0, at + dir * 5.0 - sd * 6.0]), col)
	if kind == "destino":
		if inside:
			draw_colored_polygon(PackedVector2Array([at, at + Vector2(-5, -9), at + Vector2(5, -9)]), col)
			at += Vector2(0, -12)
		draw_circle(at, 7.6, Color(0, 0, 0, 0.5))
		draw_circle(at, 6.4, col)
		draw_circle(at, 2.4, Color.WHITE)
	else:
		draw_circle(at, 7.6, Color(0, 0, 0, 0.5))
		draw_circle(at, 6.6, col)
		var wc := Color(1, 1, 1, 0.96)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4.4), at + Vector2(4.4, -0.4), at + Vector2(-4.4, -0.4)]), wc)
		draw_rect(Rect2(at + Vector2(-3.0, -0.6), Vector2(6.0, 4.2)), wc)
