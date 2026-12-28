extends RefCounted
## Lugares grandes do mapa (tools/world/lugares.py): autódromo, aeroporto, zoológico e campings.
## As áreas pequenas de dentro de cada lugar (arquibancada, paddock, pátio dos aviões, recinto,
## barracas) são desenhadas pela célula onde fica o centro delas; a área grande do lugar só
## carrega o nome e a lista de prédios (para os interiores). As pistas são vias da classe
## PISTA_AVIAO: aqui entram zebra, brita e guard-rail do autódromo e a pintura da pista de pouso.

## áreas que tiram a vegetação de cima delas (ocupação da célula)
const OCUPA := {"arquibancada": 1, "paddock": 1, "largada": 1, "patio_aviao": 1, "estacionamento": 1, "camping": 1}
const TRACK_MAX_HW := 9.0          # pista de corrida e dos boxes; mais larga é de avião
const KERB_TURN := 0.011           # rad por metro (raio menor que ~90 m): curva com zebra
const RED := Color("#c3242b")
const WHITE := Color("#f2f1ec")
const YELLOW := Color("#e3b52a")
const ASPHALT := Color("#3c3e42")
const CONCRETE := Color("#b9b7b0")
const GRAVEL := Color("#c8b48f")


## Desenha a área se ela for de um lugar. Devolve false para as áreas comuns (praça, campo...).
static func area(c: WorldCell, a: Dictionary) -> bool:
	var tipo := String(a["tipo"])
	var x: float = a["x"]
	var z: float = a["z"]
	var w: float = a["w"]
	var d: float = a["d"]
	var basis := Basis(Vector3.UP, float(a["rot"]))
	var gy := c._ground(x, z)
	var xf := Transform3D(basis, Vector3(x, gy, z))
	var seed_v := fmod(float(int(a["id"])) * 0.6180339, 1.0) * 0.98
	match tipo:
		"autodromo", "aeroporto":
			return true            # o lugar todo: só dados (as partes vêm em áreas próprias)
		"zoologico":
			_zoo(c, xf, w, d, seed_v)
		"arquibancada":
			_stand(c, xf, w, d, seed_v, bool(a.get("coberta", false)))
		"paddock":
			_slab(c, xf, w, d, ASPHALT, seed_v)
			var r := RandomNumberGenerator.new()
			r.seed = int(a["id"]) * 7919
			var cols := [Color("#b31b1b"), Color("#1d3f8f"), Color("#e8e8e8"), Color("#1b1b1f"), Color("#f2a900"), Color("#2b7a3d")]
			for k in 10:
				var lx := -w * 0.5 + 30.0 + k * (w - 60.0) / 9.0
				var col: Color = cols[k % cols.size()]
				var tp := xf * Vector3(lx, 0, -d * 0.15)
				var txf := Transform3D(basis * Basis(Vector3.UP, PI * 0.5), Vector3(tp.x, gy + 2.1, tp.z))
				c.facades.box(txf, Vector3(2.6, 3.8, 15.5), col, WorldCell.S_METAL, WorldCell.S_PLAIN, seed_v, gy)
				c.facades.box(txf * Transform3D(Basis.IDENTITY, Vector3(0, -0.3, 9.6)), Vector3(2.5, 3.2, 3.4), col.darkened(0.25), WorldCell.S_METAL, WorldCell.S_PLAIN, seed_v, gy)
				c.boxes.append([txf, Vector3(2.6, 3.8, 15.5)])
				if r.randf() < 0.8:
					# tenda da equipe ao lado da carreta
					var ep := xf * Vector3(lx + 9.0, 0, -d * 0.15)
					c.facades.gable(Transform3D(basis, Vector3(ep.x, gy + 2.6, ep.z)), 6.0, 6.0, 1.0, 0.1, col.lightened(0.3), WorldCell.S_PLAIN, seed_v)
		"largada":
			_start_line(c, xf, w, d, seed_v)
		"patio_aviao":
			_slab(c, xf, w, d, CONCRETE, seed_v)
			# linha amarela de táxi até cada posição e os aviões estacionados
			for k in 4:
				var lz := -d * 0.5 + 70.0 + k * (d - 140.0) / 3.0
				c._strip(xf * Vector3(-w * 0.5 + 4.0, 0, lz), xf * Vector3(w * 0.5 - 40.0, 0, lz), 0.3, YELLOW, WorldCell.S_PLAIN, seed_v, 0.14)
				_plane(c, Transform3D(basis * Basis(Vector3.UP, -PI * 0.5), xf * Vector3(w * 0.5 - 62.0, 0, lz)), seed_v, k)
				# ponte de embarque até o terminal
				var bp := xf * Vector3(w * 0.5 - 18.0, 0, lz + 7.0)
				c.facades.box(Transform3D(basis, Vector3(bp.x, gy + 5.2, bp.z)), Vector3(30.0, 3.0, 3.2), Color("#d3d6d9"), WorldCell.S_METAL, WorldCell.S_METAL, seed_v, gy)
				c.structs.cyl(Vector3(bp.x, gy, bp.z), 0.5, 3.7, 8, Color("#8f959b"), Vector2(WorldCell.S_PLAIN, 30.0 + seed_v), false)
		"estacionamento":
			_slab(c, xf, w, d, ASPHALT, seed_v)
			var nz := int(d / 5.5)
			for k in nz:
				var lz := -d * 0.5 + 2.75 + k * 5.5
				for s: float in [-1.0, 1.0]:
					var a0 := xf * Vector3(s * (w * 0.5 - 1.0), 0, lz)
					var a1 := xf * Vector3(s * (w * 0.5 - 5.5), 0, lz)
					c._strip(a0, a1, 0.14, WHITE, WorldCell.S_PLAIN, seed_v, 0.14)
		"recinto":
			_enclosure(c, a, xf, w, d, seed_v)
		"camping":
			_camping(c, a, xf, w, d, seed_v)
		_:
			return false
	return true


## Placa (piso) nivelada na altura do centro, com borda que entra no chão.
static func _slab(c: WorldCell, xf: Transform3D, w: float, d: float, col: Color, seed_v: float) -> void:
	## Piso em faixas de 10 m que acompanham o chão (uma placa só ficava enterrada aos pedaços).
	var n := maxi(1, int(ceil(w / 10.0)))
	var sw := w / n
	for i in n:
		var lx := -w * 0.5 + (i + 0.5) * sw
		c._strip(xf * Vector3(lx, 0, -d * 0.5), xf * Vector3(lx, 0, d * 0.5), sw + 0.05, col, WorldCell.S_PLAIN, seed_v, 0.15)


static func _stand(c: WorldCell, xf: Transform3D, w: float, d: float, seed_v: float, roof: bool) -> void:
	## Arquibancada: degraus subindo para trás (frente baixa em +Z local), escada nas pontas e
	## cobertura de metal na principal.
	var gy := xf.origin.y
	var n := int(clampf(d / 1.6, 6.0, 22.0))
	var step := d / n
	var seat_cols := [Color("#c62f2f"), Color("#d6d6d6"), Color("#2b4fa3")]
	for k in n:
		var lz := d * 0.5 - (k + 0.5) * step
		var top := 0.6 + k * 0.55
		var col: Color = seat_cols[(k / 4) % seat_cols.size()]
		c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, top * 0.5, lz)), Vector3(w, top, step + 0.02), col, WorldCell.S_PLAIN, WorldCell.S_SEATS, seed_v, gy)
	var back_h := 0.6 + n * 0.55
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, back_h * 0.5 + 0.6, -d * 0.5 - 0.3)), Vector3(w, back_h + 1.2, 0.6), Color("#b4b0a8"), WorldCell.S_PLAIN, WorldCell.S_LAJE, seed_v, gy)
	c.boxes.append([xf * Transform3D(Basis.IDENTITY, Vector3(0, back_h * 0.5, 0)), Vector3(w, back_h, d)])
	if roof:
		var rh := back_h + 6.0
		c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, rh, -1.0)), Vector3(w + 4.0, 0.5, d + 6.0), Color("#e1e4e6"), WorldCell.S_METAL, WorldCell.S_ZINCO, seed_v, gy)
		var cols := int(w / 18.0)
		for k in cols + 1:
			var p := xf * Vector3(-w * 0.5 + k * w / cols, 0, -d * 0.5 - 0.6)
			c.structs.cyl(Vector3(p.x, gy, p.z), 0.35, rh, 8, Color("#8b9096"), Vector2(WorldCell.S_PLAIN, 30.0 + seed_v), false)


static func _start_line(c: WorldCell, xf: Transform3D, w: float, d: float, seed_v: float) -> void:
	## Linha de chegada quadriculada atravessando a pista e o pórtico das luzes de largada.
	var gy := xf.origin.y
	var sq := 1.0
	var nz := int(d / sq)
	for i in nz:
		for j in 2:
			var col := WHITE if (i + j) % 2 == 0 else Color("#141414")
			var p := xf * Vector3((j - 0.5) * sq, 0, -d * 0.5 + (i + 0.5) * sq)
			c.facades.box(Transform3D(xf.basis, Vector3(p.x, c._ground(p.x, p.z) + 0.04, p.z)), Vector3(sq, 0.03, sq), col, WorldCell.S_PLAIN, WorldCell.S_PLAIN, seed_v)
	var span := d + 4.0
	for s: float in [-1.0, 1.0]:
		var p := xf * Vector3(0, 0, s * span * 0.5)
		c.facades.box(Transform3D(xf.basis, Vector3(p.x, gy + 4.0, p.z)), Vector3(0.8, 8.0, 0.8), Color("#3a3d42"), WorldCell.S_METAL, WorldCell.S_PLAIN, seed_v, gy)
		c.boxes.append([Transform3D(xf.basis, Vector3(p.x, gy + 4.0, p.z)), Vector3(0.8, 8.0, 0.8)])
	var beam := xf * Transform3D(Basis.IDENTITY, Vector3(0, 7.6, 0))
	c.facades.box(beam, Vector3(1.2, 1.4, span), Color("#24262a"), WorldCell.S_METAL, WorldCell.S_METAL, seed_v, gy)
	for k in 5:
		var lp := xf * Vector3(0.65, 7.6, -2.0 + k)
		c.facades.box(Transform3D(xf.basis, lp), Vector3(0.1, 0.45, 0.45), Color("#ff2a1a"), WorldCell.S_GLOW, WorldCell.S_GLOW, seed_v)


static func _plane(c: WorldCell, xf: Transform3D, seed_v: float, k: int) -> void:
	## Jato de passageiros parado (frente em +Z local): fuselagem, asas, motores e deriva.
	var liveries := [Color("#1f4e9c"), Color("#c0392b"), Color("#0f7a5c"), Color("#f39c12")]
	var tail: Color = liveries[k % liveries.size()]
	var gy := xf.origin.y
	var body := Color("#f3f4f6")
	var f := Transform3D(xf.basis, Vector3(xf.origin.x, gy, xf.origin.z))
	c.facades.box(f * Transform3D(Basis.IDENTITY, Vector3(0, 3.6, 0)), Vector3(3.9, 4.0, 36.0), body, WorldCell.S_METAL, WorldCell.S_METAL, seed_v, gy)
	c.facades.box(f * Transform3D(Basis.IDENTITY, Vector3(0, 3.4, 19.2)), Vector3(3.2, 3.0, 2.8), body, WorldCell.S_METAL, WorldCell.S_METAL, seed_v, gy)
	c.facades.box(f * Transform3D(Basis.IDENTITY, Vector3(0, 2.7, 0.0)), Vector3(34.0, 0.45, 5.5), Color("#dfe2e6"), WorldCell.S_METAL, WorldCell.S_METAL, seed_v, gy)
	for s: float in [-1.0, 1.0]:
		c.facades.box(f * Transform3D(Basis.IDENTITY, Vector3(s * 6.0, 1.8, 2.0)), Vector3(2.0, 2.0, 4.0), Color("#b8bcc2"), WorldCell.S_METAL, WorldCell.S_METAL, seed_v, gy)
	c.facades.box(f * Transform3D(Basis.IDENTITY, Vector3(0, 8.2, -16.0)), Vector3(0.5, 6.0, 5.0), tail, WorldCell.S_METAL, WorldCell.S_METAL, seed_v, gy)
	c.facades.box(f * Transform3D(Basis.IDENTITY, Vector3(0, 5.6, -16.5)), Vector3(12.0, 0.35, 3.0), body, WorldCell.S_METAL, WorldCell.S_METAL, seed_v, gy)
	c.facades.box(f * Transform3D(Basis.IDENTITY, Vector3(0, 3.0, 0.0)), Vector3(3.95, 0.35, 36.2), tail, WorldCell.S_METAL, WorldCell.S_METAL, seed_v, gy)
	c.boxes.append([f * Transform3D(Basis.IDENTITY, Vector3(0, 3.6, 0)), Vector3(3.9, 4.0, 36.0)])
	c.boxes.append([f * Transform3D(Basis.IDENTITY, Vector3(0, 2.7, 0.0)), Vector3(34.0, 0.45, 5.5)])


static func _zoo(c: WorldCell, xf: Transform3D, w: float, d: float, seed_v: float) -> void:
	## Muro do zoológico com portal na frente (+Z) e as alamedas entre os recintos.
	var wall := Color("#d9cfb8")
	var hw := w * 0.5
	var hd := d * 0.5
	var cs := [xf * Vector3(-hw, 0, -hd), xf * Vector3(hw, 0, -hd), xf * Vector3(hw, 0, hd), xf * Vector3(-hw, 0, hd)]
	for k in 4:
		var p0: Vector3 = cs[k]
		var p1: Vector3 = cs[(k + 1) % 4]
		if k == 2:
			var m := (p0 + p1) * 0.5
			var dir := (p1 - p0).normalized()
			c._fence(p0, m - dir * 6.0, 2.6, 0.35, wall, WorldCell.S_MURO, seed_v)
			c._fence(m + dir * 6.0, p1, 2.6, 0.35, wall, WorldCell.S_MURO, seed_v)
			var gy := c._ground(m.x, m.z)
			var gate := Transform3D(xf.basis, Vector3(m.x, gy, m.z))
			for s: float in [-1.0, 1.0]:
				c.facades.box(gate * Transform3D(Basis.IDENTITY, Vector3(s * 6.5, 3.0, 0)), Vector3(1.6, 6.0, 1.6), Color("#7a5a3c"), WorldCell.S_WOOD, WorldCell.S_PLAIN, seed_v, gy)
			c.facades.gable(gate * Transform3D(Basis.IDENTITY, Vector3(0, 6.0, 0)), 15.0, 3.0, 1.4, 0.3, Color("#6b4a2c"), WorldCell.S_PALHA, seed_v)
		else:
			c._fence(p0, p1, 2.6, 0.35, wall, WorldCell.S_MURO, seed_v)
	var path := Color("#cdbf9f")
	c._strip(xf * Vector3(0, 0, hd), xf * Vector3(0, 0, -hd + 6.0), 6.0, path, WorldCell.S_PLAIN, seed_v)
	c._strip(xf * Vector3(-hw + 6.0, 0, 0), xf * Vector3(hw - 6.0, 0, 0), 6.0, path, WorldCell.S_PLAIN, seed_v)
	for s: float in [-1.0, 1.0]:
		c._strip(xf * Vector3(-hw + 6.0, 0, s * (hd - 12.0)), xf * Vector3(hw - 6.0, 0, s * (hd - 12.0)), 4.0, path, WorldCell.S_PLAIN, seed_v)


static func _enclosure(c: WorldCell, a: Dictionary, xf: Transform3D, w: float, d: float, seed_v: float) -> void:
	## Recinto: alambrado alto com mureta, gramado, abrigo, pedras, lago (quando o bicho é de
	## água) e a placa com o nome da espécie do lado do caminho (+Z local).
	var hw := w * 0.5
	var hd := d * 0.5
	var gy := xf.origin.y
	var cs := [xf * Vector3(-hw, 0, -hd), xf * Vector3(hw, 0, -hd), xf * Vector3(hw, 0, hd), xf * Vector3(-hw, 0, hd)]
	for k in 4:
		c._fence(cs[k], cs[(k + 1) % 4], 0.7, 0.3, Color("#a59d8c"), WorldCell.S_STONE, seed_v)
		c._fence(cs[k], cs[(k + 1) % 4], 3.2, 0.08, Color("#5d6166"), WorldCell.S_GRID, seed_v)
	var r := RandomNumberGenerator.new()
	r.seed = int(a["id"]) * 104729
	if a.get("lago", false):
		var lp := xf * Vector3(hw * 0.3, 0, -hd * 0.25)
		var ld := xf.basis * Vector3(0, 0, d * 0.17)
		c._strip(lp - ld, lp + ld, w * 0.45, Color("#3d6b78"), WorldCell.S_POOL, seed_v, 0.1)
	var sp := xf * Vector3(-hw * 0.55, 0, -hd * 0.6)
	var sxf := Transform3D(xf.basis, Vector3(sp.x, gy, sp.z))
	c.facades.box(sxf * Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0)), Vector3(8.0, 2.8, 5.0), Color("#8a6a45"), WorldCell.S_WOOD, WorldCell.S_PLAIN, seed_v, gy)
	c.facades.gable(sxf * Transform3D(Basis.IDENTITY, Vector3(0, 2.8, 0)), 8.0, 5.0, 1.2, 0.5, Color("#9c8a5a"), WorldCell.S_PALHA, seed_v)
	c.boxes.append([sxf * Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0)), Vector3(8.0, 2.8, 5.0)])
	for k in 5:
		var rp := xf * Vector3(r.randf_range(-hw + 6.0, hw - 6.0), 0, r.randf_range(-hd + 6.0, hd - 6.0))
		var s := r.randf_range(1.2, 3.2)
		var rxf := Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(rp.x, c._ground(rp.x, rp.z) + s * 0.3, rp.z))
		c.facades.box(rxf, Vector3(s * 1.4, s * 0.9, s), Color("#8e8b84"), WorldCell.S_STONE, WorldCell.S_STONE, seed_v)
		c.boxes.append([rxf, Vector3(s * 1.4, s * 0.9, s)])
	for k in 3:
		var tp := xf * Vector3(r.randf_range(-hw + 8.0, hw - 8.0), 0, r.randf_range(-hd + 8.0, hd - 8.0))
		c._plant("arvore_rua", Vector3(tp.x, c._ground(tp.x, tp.z), tp.z), r.randf_range(1.0, 1.5))
	# placa do lado do caminho
	var pp := xf * Vector3(0, 0, hd + 2.0)
	c.facades.box(Transform3D(xf.basis, Vector3(pp.x, c._ground(pp.x, pp.z) + 1.3, pp.z)), Vector3(2.4, 1.2, 0.1), Color("#2f5d3a"), WorldCell.S_PLAIN, WorldCell.S_PLAIN, seed_v)


static func _camping(c: WorldCell, a: Dictionary, xf: Transform3D, w: float, d: float, seed_v: float) -> void:
	## Lotes de camping: barraca colorida, mesa de madeira e fogueira com pedras; poste de luz.
	var r := RandomNumberGenerator.new()
	r.seed = int(a["id"]) * 15485863
	var tents := [Color("#d35400"), Color("#2e86c1"), Color("#27ae60"), Color("#f1c40f"), Color("#8e44ad"), Color("#c0392b")]
	var nx := int(w / 18.0)
	var nz := int(d / 18.0)
	for i in nx:
		for j in nz:
			if r.randf() < 0.25:
				continue
			var lp := Vector3(-w * 0.5 + (i + 0.5) * w / nx + r.randf_range(-2, 2), 0, -d * 0.5 + (j + 0.5) * d / nz + r.randf_range(-2, 2))
			var p := xf * lp
			var gy := c._ground(p.x, p.z)
			var rot := Basis(Vector3.UP, float(a["rot"]) + r.randf_range(-0.4, 0.4))
			var col: Color = tents[r.randi() % tents.size()]
			c.facades.gable(Transform3D(rot, Vector3(p.x, gy + 0.05, p.z)), 2.6, 3.2, 1.5, 0.05, col, WorldCell.S_PLAIN, seed_v)
			var tp := Transform3D(rot, Vector3(p.x, gy, p.z)) * Vector3(3.6, 0, 0.5)
			c.facades.box(Transform3D(rot, Vector3(tp.x, gy + 0.75, tp.z)), Vector3(1.8, 0.08, 0.8), Color("#8a6a45"), WorldCell.S_WOOD, WorldCell.S_WOOD, seed_v)
			c.facades.box(Transform3D(rot, Vector3(tp.x, gy + 0.37, tp.z)), Vector3(1.6, 0.74, 0.1), Color("#6e5236"), WorldCell.S_WOOD, WorldCell.S_WOOD, seed_v)
			var fp := Transform3D(rot, Vector3(p.x, gy, p.z)) * Vector3(0, 0, 4.2)
			for k in 6:
				var ang := k * TAU / 6.0
				var sp := fp + Vector3(cos(ang) * 0.6, 0, sin(ang) * 0.6)
				c.facades.box(Transform3D(Basis.IDENTITY, Vector3(sp.x, gy + 0.1, sp.z)), Vector3(0.3, 0.22, 0.3), Color("#7d7a74"), WorldCell.S_STONE, WorldCell.S_STONE, seed_v)
			c.boxes.append([Transform3D(rot, Vector3(p.x, gy + 0.75, p.z)), Vector3(2.6, 1.5, 3.2)])
	for k in 4:
		var lp := xf * Vector3((k % 2 - 0.5) * w * 0.8, 0, (k / 2 - 0.5) * d * 0.8)
		var ly := c._ground(lp.x, lp.z)
		c.lamps.append(Transform3D(Basis(Vector3.UP, float(a["rot"])), Vector3(lp.x, ly + 0.1, lp.z)))
		c.lights.append(Vector3(lp.x, ly + 6.4, lp.z))
		c.glows.append(Vector3(lp.x, ly, lp.z))


## Pista do autódromo e dos boxes: zebra vermelha e branca na beira das curvas, caixa de brita do
## lado de fora e guard-rail; na pista de pouso, faixa central tracejada e cabeceiras.
static func pista(c: WorldCell, rd: Dictionary, pts: PackedVector3Array, fl: PackedByteArray) -> void:
	var hw: float = rd["hw"]
	var np := pts.size()
	if np < 3:
		return
	var seed_v := fmod(float(int(rd["id"])) * 0.37, 1.0) * 0.98
	if hw > TRACK_MAX_HW:
		_runway_paint(c, pts, hw, seed_v)
		return
	var race := hw > 6.5         # pista de corrida tem 14 m; a dos boxes, 12 m (sem zebra)
	for i in np - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var mid := p0.lerp(p1, 0.5)
		if not c._owns(mid):
			continue
		var d := Vector3(p1.x - p0.x, 0, p1.z - p0.z)
		var ln := d.length()
		if ln < 0.5:
			continue
		var dn := d / ln
		var nn := Vector3(-dn.z, 0, dn.x)
		# curvatura pelo ponto seguinte
		var turn := 0.0
		if i + 2 < np:
			var d2 := Vector3(pts[i + 2].x - p1.x, 0, pts[i + 2].z - p1.z).normalized()
			turn = (dn.x * d2.z - dn.z * d2.x) / maxf(ln, 1.0)
		var curve := race and absf(turn) > KERB_TURN
		for s: float in [-1.0, 1.0]:
			if curve:
				# zebra: blocos de 2 m alternados, rente ao chão (o carro passa por cima)
				var nb := maxi(1, int(ln / 2.0))
				for k in nb:
					var q := p0.lerp(p1, (k + 0.5) / nb) + nn * s * (hw + 0.6)
					var col := RED if (i * 7 + k) % 2 == 0 else WHITE
					c.facades.box(Transform3D(Basis(Vector3.UP, atan2(dn.x, dn.z)), Vector3(q.x, q.y + 0.03, q.z)), Vector3(1.2, 0.06, ln / nb), col, WorldCell.S_PLAIN, WorldCell.S_PLAIN, seed_v)
				# brita do lado de fora da curva
				var outside := -signf(turn)
				if s == outside:
					var g0 := p0 + nn * s * (hw + 8.0)
					var g1 := p1 + nn * s * (hw + 8.0)
					c._strip(g0, g1, 12.0, GRAVEL, WorldCell.S_PLAIN, seed_v, 0.05)
			# guard-rail (com colisão) longe da beira; abre onde a pista dos boxes encosta
			if race:
				var off := hw + (16.0 if curve and s == -signf(turn) else 6.0)
				var r0 := p0 + nn * s * off
				var r1 := p1 + nn * s * off
				if not c._other_road_near(r0, r1, int(rd["id"]), 1.0):
					_rail(c, r0, r1, seed_v)


static func _runway_paint(c: WorldCell, pts: PackedVector3Array, hw: float, seed_v: float) -> void:
	var np := pts.size()
	var total := 0.0
	for i in np - 1:
		total += Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z).length()
	var runway := hw > 18.0
	var arc := 0.0
	for i in np - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var ln := Vector2(p1.x - p0.x, p1.z - p0.z).length()
		var mid := p0.lerp(p1, 0.5)
		if ln < 0.5 or not c._owns(mid):
			arc += ln
			continue
		var dn := Vector3(p1.x - p0.x, 0, p1.z - p0.z) / ln
		var nn := Vector3(-dn.z, 0, dn.x)
		var basis := Basis(Vector3.UP, atan2(dn.x, dn.z))
		if runway:
			# eixo tracejado (30 m de faixa a cada 50 m) e as bordas contínuas
			var k0 := int(ceil(arc / 50.0))
			while k0 * 50.0 < arc + ln:
				var t := (k0 * 50.0 - arc) / ln
				var q := p0.lerp(p1, clampf(t, 0.0, 1.0))
				c.facades.box(Transform3D(basis, Vector3(q.x, q.y + 0.05, q.z)), Vector3(0.9, 0.04, 30.0), WHITE, WorldCell.S_PLAIN, WorldCell.S_PLAIN, seed_v)
				k0 += 1
			for s: float in [-1.0, 1.0]:
				var e := mid + nn * s * (hw - 1.0)
				c.facades.box(Transform3D(basis, Vector3(e.x, mid.y + 0.05, e.z)), Vector3(0.9, 0.04, ln), WHITE, WorldCell.S_PLAIN, WorldCell.S_PLAIN, seed_v)
			# cabeceiras: as "teclas de piano" nos primeiros e últimos 40 m
			if arc < 40.0 or arc + ln > total - 40.0:
				for k in 8:
					for s: float in [-1.0, 1.0]:
						var off := s * (3.5 + k * 2.6)
						var e := mid + nn * off
						c.facades.box(Transform3D(basis, Vector3(e.x, mid.y + 0.05, e.z)), Vector3(1.6, 0.04, ln * 0.9), WHITE, WorldCell.S_PLAIN, WorldCell.S_PLAIN, seed_v)
		else:
			c.facades.box(Transform3D(basis, Vector3(mid.x, mid.y + 0.05, mid.z)), Vector3(0.35, 0.04, ln), YELLOW, WorldCell.S_PLAIN, WorldCell.S_PLAIN, seed_v)
		arc += ln


static func _rail(c: WorldCell, a: Vector3, b: Vector3, seed_v: float) -> void:
	## Guard-rail de lâmina dupla em postes, com colisão (o carro raspa e volta para a pista).
	var ga := c._ground(a.x, a.z)
	var gb := c._ground(b.x, b.z)
	var m := Vector3((a.x + b.x) * 0.5, (ga + gb) * 0.5, (a.z + b.z) * 0.5)
	var ln := Vector2(b.x - a.x, b.z - a.z).length()
	var basis := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z))
	c.facades.box(Transform3D(basis, m + Vector3(0, 0.62, 0)), Vector3(0.12, 0.34, ln + 0.05), Color("#c3c8cd"), WorldCell.S_METAL, WorldCell.S_METAL, seed_v, m.y)
	c.structs.cyl(Vector3(a.x, ga, a.z), 0.06, 0.8, 6, Color("#7d8389"), Vector2(WorldCell.S_PLAIN, 30.0 + seed_v), false)
	c.boxes.append([Transform3D(basis, m + Vector3(0, 0.5, 0)), Vector3(0.3, 1.0, ln + 0.05)])
