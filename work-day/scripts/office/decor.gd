class_name Decor
extends RefCounted
## O que faz o escritório parecer usado de verdade e não só mobiliado: quadros, relógios, ar-
## condicionado, tomadas e interruptores, placas com o nome das salas, extintores, a placa de SAÍDA,
## o mural de cortiça da copa, cabideiro e porta-guarda-chuva na recepção e, do lado de fora da
## porta de entrada, o hall dos elevadores. Tudo é posto nas paredes livres: longe das portas e
## dos móveis altos encostados.

const WALL_T := 0.12
## Móveis que sobem pela parede e não deixam pendurar nada na frente.
const TALL := ["estante", "tv_parede", "quadro_parede", "logo_parede", "quadro_branco", "quadro_branco_pe",
	"geladeira", "rack_servidor", "cabine", "bancada_pia", "bancada_copa", "planta", "arquivo", "coluna"]
const WALL_W := {"tv_parede": 1.7, "quadro_parede": 1.3, "logo_parede": 2.6, "quadro_branco": 1.9}
## Salas que não ganham quadro nem relógio.
const BARE := ["Banheiro", "Banheiros", "Servidor"]

static var _font: Font


static func build(b: OfficeBuilder) -> void:
	var l: OfficeLayout = b.layout
	var mb := MeshBatch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(b.ctx.get("empresa_nome", "")) + "decor")
	var faces := _faces(l)
	var by_room := {}
	for f: Dictionary in faces:
		if not by_room.has(f["room"]):
			by_room[f["room"]] = []
		(by_room[f["room"]] as Array).append(f)
	var h := l.height
	for room: String in by_room:
		var name := l.room_name(room)
		var list: Array = by_room[room]
		list.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return _longest(a) > _longest(c))
		_outlets(mb, list)
		if name in BARE or name.begins_with("Banheiro"):
			continue
		# ar-condicionado no alto da parede mais comprida (mais de um no salão)
		var n_ac := clampi(int(_longest(list[0]) / 9.0) + 1, 1, 3) if room == "O" else 1
		_ac(b, mb, list[0], n_ac, h)
		# relógio, mural (copa) e quadros
		var is_copa := name.contains("Copa") or name.contains("Refeit")
		var clock_done := false
		var n_art := 4 if room == "O" else 2
		for f: Dictionary in list:
			for iv: Vector2 in f["free"]:
				var length := iv.y - iv.x
				if length < 1.3:
					continue
				if not clock_done and length >= 1.0:
					_clock(mb, f, iv.x + length * (0.5 if length < 3.0 else 0.25), 2.2)
					clock_done = true
				if is_copa:
					_cork(mb, f, (iv.x + iv.y) * 0.5, rng)
					is_copa = false
					n_art -= 1
					continue
				var k := 0
				var slots := 1 if length < 5.0 else 2
				while k < slots and n_art > 0:
					var t := (k + 1.0) / (slots + 1.0)
					var at := iv.x + length * t
					_art(mb, f, at, 1.55, minf(length * 0.6, 1.2 if room == "O" else 1.0), rng)
					n_art -= 1
					k += 1
			if n_art <= 0 and clock_done:
				break
	_doors(b, mb, l)
	preload("res://scripts/office/office_identity.gd").new().build(l, mb, b.ctx.identity)
	_entrance(b, mb, l, by_room, rng)
	b._mi(mb.commit(), "Detalhes", true)


static func _longest(f: Dictionary) -> float:
	var best := 0.0
	for iv: Vector2 in f["free"]:
		best = maxf(best, iv.y - iv.x)
	return best


# ------------------------------------------------------------------ paredes livres

static func _faces(l: OfficeLayout) -> Array:
	## Uma face por lado de parede cega: sala, linha, eixo, normal para dentro da sala e os
	## trechos livres (sem porta nem móvel alto na frente), em metros ao longo da face.
	var out: Array = []
	for w: Dictionary in l.walls:
		if not w["kind"] in ["parede", "fachada_cega"]:
			continue
		var a: Vector2 = w["a"]
		var bb: Vector2 = w["b"]
		var horiz := absf(a.y - bb.y) < 0.01
		for side: int in [-1, 1]:
			var room: String = w["left"] if side < 0 else w["right"]
			if room == "":
				continue
			var f := {"room": room, "horiz": horiz, "line": a.y if horiz else a.x,
				"from": minf(a.x, bb.x) if horiz else minf(a.y, bb.y), "to": maxf(a.x, bb.x) if horiz else maxf(a.y, bb.y),
				"n": float(side)}
			f["free"] = _free(l, f)
			out.append(f)
	return out


static func point(f: Dictionary, along: float, y: float, out := 0.0) -> Vector3:
	## Ponto na face da parede (out = quanto sai da parede para dentro da sala).
	var d := float(f["line"]) + float(f["n"]) * (WALL_T * 0.5 + out)
	return Vector3(along, y, d) if f["horiz"] else Vector3(d, y, along)


static func basis(f: Dictionary) -> Basis:
	## Frente (+z local) virada para dentro da sala.
	var n := Vector3(0, 0, f["n"]) if f["horiz"] else Vector3(f["n"], 0, 0)
	return Basis(Vector3.UP, atan2(n.x, n.z))


static func _free(l: OfficeLayout, f: Dictionary) -> Array:
	var blocks: Array = []
	var line: float = f["line"]
	var horiz: bool = f["horiz"]
	for d: Dictionary in l.doors:
		var a: Vector2 = d["a"]
		var b: Vector2 = d["b"]
		var dh := absf(a.y - b.y) < 0.01
		if dh != horiz:
			# porta na parede de lado: tira a ponta perto dela
			var dl := a.x if not dh else a.y
			var da := a.y if not dh else a.x
			if absf(da - line) < 1.2 and dl >= f["from"] - 0.1 and dl <= f["to"] + 0.1:
				blocks.append(Vector2(dl - 0.5, dl + 0.5))
			continue
		if absf((a.y if horiz else a.x) - line) > 0.05:
			continue
		var s := minf(a.x, b.x) if horiz else minf(a.y, b.y)
		var e := maxf(a.x, b.x) if horiz else maxf(a.y, b.y)
		blocks.append(Vector2(s - 0.55, e + 0.55))
	for fu: Dictionary in l.furniture:
		if not fu["forma"] in TALL:
			continue
		var r := _rect(fu)
		var near := r.position.y if horiz else r.position.x
		var far := r.end.y if horiz else r.end.x
		var side_dist := minf(absf(near - line), absf(far - line))
		if near <= line and far >= line:
			side_dist = 0.0
		if side_dist > 0.7:
			continue
		var s0 := r.position.x if horiz else r.position.y
		var s1 := r.end.x if horiz else r.end.y
		blocks.append(Vector2(s0 - 0.3, s1 + 0.3))
	blocks.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	var free: Array = []
	var cur := float(f["from"]) + 0.35
	var end := float(f["to"]) - 0.35
	for bl: Vector2 in blocks:
		if bl.y <= cur or bl.x >= end:
			continue
		if bl.x > cur:
			free.append(Vector2(cur, bl.x))
		cur = maxf(cur, bl.y)
	if end > cur:
		free.append(Vector2(cur, end))
	return free


static func _rect(fu: Dictionary) -> Rect2:
	## Pegada do móvel no chão, no mundo.
	var xf: Transform3D = fu["xf"]
	var bl: Array = (fu["def"] as Dictionary).get("bloqueia", [])
	var loc := Rect2()
	if not bl.is_empty():
		var q: Array = bl[0]
		loc = Rect2(Vector2(float(q[0]), float(q[1])), Vector2(float(q[2]) - float(q[0]), float(q[3]) - float(q[1])))
	else:
		var w: float = WALL_W.get(fu["forma"], 1.0)
		if float(fu.get("larg", 0.0)) > 0.0:
			w = float(fu["larg"])
		loc = Rect2(Vector2(-w * 0.5, -0.1), Vector2(w, 0.2))
	var r := Rect2()
	var first := true
	for p: Vector2 in [loc.position, Vector2(loc.end.x, loc.position.y), loc.end, Vector2(loc.position.x, loc.end.y)]:
		var wp := xf * Vector3(p.x, 0, p.y)
		if first:
			r = Rect2(Vector2(wp.x, wp.z), Vector2.ZERO)
			first = false
		else:
			r = r.expand(Vector2(wp.x, wp.z))
	return r


# ------------------------------------------------------------------ peças

static func _m(spec: Variant) -> Material:
	return Mats.surface(spec, 1)


static func _art(mb: MeshBatch, f: Dictionary, along: float, y: float, w: float, rng: RandomNumberGenerator) -> void:
	## Quadro com moldura e uma pintura abstrata (manchas de cor sobre fundo claro).
	var hgt := w * rng.randf_range(0.62, 0.78)
	var xf := Transform3D(basis(f), point(f, along, y, 0.02))
	var frame := _m("moldura_preta") if rng.randf() < 0.6 else _m("nogueira_movel")
	mb.box(xf, Vector3(w, hgt, 0.035), frame)
	var bg := Color.from_hsv(rng.randf(), rng.randf_range(0.03, 0.12), rng.randf_range(0.86, 0.96))
	var canvas := _m({"p": "tecido", "a": "#ffffff", "b": "#eeeeee", "s": 6.0, "r": 0.9})
	mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.018)), Vector3(w - 0.08, hgt - 0.08, 0.004), canvas, bg)
	var paint := _m({"p": "liso", "a": "#ffffff", "r": 0.7})
	var hue := rng.randf()
	for k in rng.randi_range(3, 5):
		var pw := rng.randf_range(0.12, 0.45) * w
		var ph := rng.randf_range(0.08, 0.4) * hgt
		var px := rng.randf_range(-0.5, 0.5) * (w - 0.1 - pw)
		var py := rng.randf_range(-0.5, 0.5) * (hgt - 0.1 - ph)
		var col := Color.from_hsv(fmod(hue + rng.randf_range(-0.12, 0.12) + (0.5 if k == 0 else 0.0), 1.0), rng.randf_range(0.35, 0.8), rng.randf_range(0.35, 0.85))
		mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(px, py, 0.021 + k * 0.0006)), Vector3(pw, ph, 0.002), paint, col)


static func _clock(mb: MeshBatch, f: Dictionary, along: float, y: float) -> void:
	var xf := Transform3D(basis(f), point(f, along, y, 0.0))
	var rot := xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.0))
	mb.cyl(rot, 0.17, 0.17, 0.04, _m("metal_preto"), Color.WHITE, 24)
	mb.cyl(rot * Transform3D(Basis.IDENTITY, Vector3(0, 0.04, 0)), 0.155, 0.155, 0.002, _m("plastico_branco"), Color.WHITE, 24)
	var dark := _m({"p": "liso", "a": "#1a1a1a", "r": 0.5})
	for k in 12:
		var a := TAU * k / 12.0
		var ln := 0.03 if k % 3 == 0 else 0.015
		mb.box(xf * Transform3D(Basis(Vector3.BACK, a), Vector3(sin(a) * 0.13, cos(a) * 0.13, 0.044)), Vector3(0.008, ln, 0.002), dark)
	# 10h10, a hora das vitrines
	mb.box(xf * Transform3D(Basis(Vector3.BACK, deg_to_rad(55)), Vector3(-0.034, 0.024, 0.047)), Vector3(0.012, 0.08, 0.002), dark)
	mb.box(xf * Transform3D(Basis(Vector3.BACK, deg_to_rad(-60)), Vector3(0.048, 0.028, 0.048)), Vector3(0.009, 0.115, 0.002), dark)
	mb.box(xf * Transform3D(Basis(Vector3.BACK, deg_to_rad(160)), Vector3(0.01, -0.05, 0.049)), Vector3(0.004, 0.12, 0.001), _m({"p": "liso", "a": "#c0392b"}))
	mb.cyl(rot * Transform3D(Basis.IDENTITY, Vector3(0, 0.042, 0)), 0.012, 0.012, 0.01, dark, Color.WHITE, 10)


static func _ac(b: OfficeBuilder, mb: MeshBatch, f: Dictionary, n: int, h: float) -> void:
	## Split de parede: corpo branco, aleta embaixo e o dreno descendo pela parede.
	var length := _longest(f)
	if length < 1.2:
		return
	var iv: Vector2 = f["free"][0]
	for fr: Vector2 in f["free"]:
		if fr.y - fr.x >= iv.y - iv.x:
			iv = fr
	var white := _m({"p": "liso", "a": "#f4f5f4", "r": 0.35})
	for k in n:
		var at := iv.x + (iv.y - iv.x) * (k + 1.0) / (n + 1.0)
		var xf := Transform3D(basis(f), point(f, at, h - 0.42, 0.11))
		mb.rbox(xf, Vector3(0.95, 0.3, 0.22), 0.05, white)
		mb.box(xf.translated_local(Vector3(0, -0.108, 0.104)), Vector3(0.81, 0.056, 0.012), _m({"p":"liso", "a":"#273339"}))
		# A aleta fecha a saída e o LED apaga quando a sala perde refrigeração.
		var vane := MeshBatch.new()
		vane.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.033, 0)), Vector3(0.83, 0.066, 0.011), white)
		var flap := b._mi(vane.commit(), "Aleta", true)
		flap.transform = xf.translated_local(Vector3(0, -0.14, 0.118))
		var led := MeshBatch.new()
		led.box(Transform3D(Basis.IDENTITY, Vector3(0.3, 0.06, 0.112)), Vector3(0.055, 0.014, 0.004), _m({"p":"liso", "a":"#2ecc71", "e":1.0, "ec":"#2ecc71"}))
		var lamp := b._mi(led.commit(), "IndicadorAr", true)
		lamp.transform = xf
		b.objects.register_ac(xf, f.room, flap, lamp)
		mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.32, -0.5, -0.07)), Vector3(0.05, 0.75, 0.04), white)


static func _cork(mb: MeshBatch, f: Dictionary, along: float, rng: RandomNumberGenerator) -> void:
	## Mural de cortiça com avisos, cardápio e foto do aniversariante.
	var xf := Transform3D(basis(f), point(f, along, 1.5, 0.015))
	mb.box(xf, Vector3(1.2, 0.8, 0.03), _m("nogueira_movel"))
	mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.016)), Vector3(1.12, 0.72, 0.004), _m({"p": "granito", "a": "#b98b5a", "b": "#8f6a43", "s": 30.0, "r": 0.95}))
	var paper := _m({"p": "liso", "a": "#ffffff", "r": 0.8})
	for k in 7:
		var pw := rng.randf_range(0.12, 0.24)
		var ph := rng.randf_range(0.1, 0.3)
		var pos := Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.22, 0.22), 0.02 + k * 0.0008)
		var cols := [Color(0.98, 0.98, 0.96), Color(1, 0.93, 0.4), Color(0.7, 0.88, 1.0), Color(1.0, 0.72, 0.8)]
		mb.box(xf * Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.1, 0.1)), pos), Vector3(pw, ph, 0.002), paper, cols[rng.randi() % cols.size()])
		mb.sphere(xf * Transform3D(Basis.IDENTITY, pos + Vector3(0, ph * 0.4, 0.006)), Vector3(0.008, 0.008, 0.008), paper, Color.from_hsv(rng.randf(), 0.8, 0.9), 4, 6)


static func _outlets(mb: MeshBatch, list: Array) -> void:
	var plate := _m("plastico_branco")
	for f: Dictionary in list:
		for iv: Vector2 in f["free"]:
			var at := iv.x + 0.4
			while at < iv.y - 0.2:
				var xf := Transform3D(basis(f), point(f, at, 0.3, 0.004))
				mb.box(xf, Vector3(0.08, 0.12, 0.008), plate)
				for s: float in [-1.0, 1.0]:
					mb.cyl(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, s * 0.026, 0.0)), 0.016, 0.016, 0.006, _m({"p": "liso", "a": "#dcdcdc"}), Color.WHITE, 10)
				at += 3.0


# ------------------------------------------------------------------ portas: placas e interruptores

static func _doors(b: OfficeBuilder, mb: MeshBatch, l: OfficeLayout) -> void:
	var plate := _m({"p": "liso", "a": "#2b2f33", "r": 0.35, "m": 0.4})
	var sw := _m("plastico_branco")
	for d: Dictionary in l.doors:
		if d["entrada"]:
			continue
		var a: Vector2 = d["a"]
		var c: Vector2 = d["b"]
		var horiz := absf(a.y - c.y) < 0.01
		var line := a.y if horiz else a.x
		var s := minf(a.x, c.x) if horiz else minf(a.y, c.y)
		var e := maxf(a.x, c.x) if horiz else maxf(a.y, c.y)
		var glass: bool = d["kind"] == "vidro"
		for side: int in [-1, 1]:
			var room: String = d["left"] if side < 0 else d["right"]
			var other: String = d["right"] if side < 0 else d["left"]
			if room == "" or other == "":
				continue
			var f := {"horiz": horiz, "line": line, "n": float(side)}
			# interruptor do lado de dentro de cada sala, junto ao batente
			if not glass:
				var sx := Transform3D(basis(f), point(f, e + 0.22, 1.1, 0.005))
				mb.box(sx, Vector3(0.08, 0.12, 0.01), sw)
				mb.box(sx * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.007)), Vector3(0.025, 0.04, 0.006), sw, Color(0.92, 0.92, 0.92))
			# placa com o nome da sala do outro lado, vista de quem está no salão
			if room == "O" or (other != "O" and side > 0):
				var name := l.room_name(other)
				var px := Transform3D(basis(f), point(f, s - 0.32 if not glass else s + 0.0, 1.55 if not glass else 1.62, 0.006 if not glass else 0.03))
				if glass:
					px = Transform3D(basis(f), point(f, (s + e) * 0.5, 2.28, 0.03))
				mb.box(px, Vector3(0.36 if not glass else 0.5, 0.11, 0.01), plate)
				var lbl := Label3D.new()
				lbl.text = name
				lbl.font_size = 44
				var width := ThemeDB.fallback_font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.font_size).x
				lbl.pixel_size = minf(0.0018, (0.46 if glass else 0.32) / maxf(1.0, width))
				lbl.outline_size = 0
				lbl.modulate = Color(0.93, 0.93, 0.9)
				lbl.shaded = false
				lbl.double_sided = false
				lbl.transform = px * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.007))
				b.add_child(lbl)
				b.cut_labels.append(lbl)


# ------------------------------------------------------------------ entrada e hall dos elevadores

static func _entrance(b: OfficeBuilder, mb: MeshBatch, l: OfficeLayout, by_room: Dictionary, rng: RandomNumberGenerator) -> void:
	for d: Dictionary in l.doors:
		if not d["entrada"]:
			continue
		var a: Vector2 = d["a"]
		var c: Vector2 = d["b"]
		if absf(a.y - c.y) > 0.01:
			continue   # as plantas têm a entrada na fachada sul
		var s := minf(a.x, c.x)
		var e := maxf(a.x, c.x)
		var line := a.y
		var inside := -1.0 if d["right"] == "" else 1.0
		var fin := {"horiz": true, "line": line, "n": inside}
		var fout := {"horiz": true, "line": line, "n": -inside}
		# SAÍDA acesa em cima da porta, por dentro
		var sx := Transform3D(basis(fin), point(fin, (s + e) * 0.5, 2.38, 0.05))
		mb.rbox(sx, Vector3(0.42, 0.16, 0.08), 0.01, _m({"p": "liso", "a": "#f2f2f2", "r": 0.4}))
		mb.box(sx * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.041)), Vector3(0.38, 0.12, 0.002), _m({"p": "liso", "a": "#1e9e4a", "e": 1.4, "ec": "#22c55e"}))
		_label(b, sx * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.044)), "SAÍDA", 64, 0.0019, Color(1, 1, 1))
		# extintor perto da porta, por dentro, com a placa vermelha em cima
		_extinguisher(b, mb, fin, s - 0.75)
		# cabideiro e porta-guarda-chuva na recepção, junto da fachada
		var coat := point(fin, e + 0.65, 0.0, 0.35)
		_coat_rack(mb, coat, rng)
		var umb := point(fin, e + 1.25, 0.0, 0.22)
		_umbrella_stand(mb, umb, rng)
		# um extintor no salão também
		if by_room.has("O"):
			for f: Dictionary in by_room["O"]:
				var done := false
				for iv: Vector2 in f["free"]:
					if iv.y - iv.x > 1.6:
						_extinguisher(b, mb, f, iv.y - 0.4)
						done = true
						break
				if done:
					break
		_lobby(b, mb, l, s, e, line, -inside, rng)
		return


static func _extinguisher(b: OfficeBuilder, mb: MeshBatch, f: Dictionary, along: float) -> void:
	var base := point(f, along, 0.0, 0.12)
	var bs := basis(f)
	var red := _m({"p": "liso", "a": "#c0271d", "r": 0.3, "m": 0.2})
	var dark := _m("metal_preto")
	mb.box(Transform3D(bs, point(f, along, 0.62, 0.015)), Vector3(0.12, 0.08, 0.03), dark)   # suporte
	mb.cyl(Transform3D(bs, base + Vector3(0, 0.12, 0)), 0.075, 0.075, 0.5, red, Color.WHITE, 16)
	mb.sphere(Transform3D(bs, base + Vector3(0, 0.62, 0)), Vector3(0.075, 0.05, 0.075), red, Color.WHITE, 6, 16, 0.0, 1.0)
	mb.cyl(Transform3D(bs, base + Vector3(0, 0.66, 0)), 0.02, 0.02, 0.06, dark, Color.WHITE, 8)
	mb.box(Transform3D(bs, base + Vector3(0, 0.74, 0.0) + bs * Vector3(0.03, 0, 0)), Vector3(0.12, 0.02, 0.03), dark)
	mb.tube(PackedVector3Array([base + Vector3(0, 0.68, 0) + bs * Vector3(-0.03, 0, 0.02), base + Vector3(0, 0.5, 0) + bs * Vector3(-0.09, 0, 0.06), base + Vector3(0, 0.3, 0) + bs * Vector3(-0.08, 0, 0.07)]), PackedFloat32Array([0.012, 0.012, 0.012]), dark, Color.WHITE, 6)
	mb.box(Transform3D(bs, base + Vector3(0, 0.4, 0) + bs * Vector3(0, 0, 0.074)), Vector3(0.09, 0.12, 0.004), _m({"p": "liso", "a": "#f5f5f5"}))
	# placa de sinalização acima e o quadrado vermelho no chão
	var sign_xf := Transform3D(bs, point(f, along, 1.75, 0.006))
	mb.box(sign_xf, Vector3(0.22, 0.3, 0.006), red)
	_label(b, sign_xf * Transform3D(Basis.IDENTITY, Vector3(0, -0.05, 0.005)), "EXTINTOR", 30, 0.0015, Color(1, 1, 1))
	mb.box(Transform3D(bs, point(f, along, 0.002, 0.35)), Vector3(0.7, 0.004, 0.7), _m({"p": "liso", "a": "#c0271d", "r": 0.6}))
	mb.box(Transform3D(bs, point(f, along, 0.003, 0.35)), Vector3(0.6, 0.004, 0.6), _m({"p": "liso", "a": "#e8d6a0", "r": 0.6}), Color(0.9, 0.9, 0.9))


static func _coat_rack(mb: MeshBatch, p: Vector3, rng: RandomNumberGenerator) -> void:
	var wood := _m("nogueira_movel")
	mb.cyl(Transform3D(Basis.IDENTITY, p), 0.2, 0.22, 0.03, wood, Color.WHITE, 16)
	mb.cyl(Transform3D(Basis.IDENTITY, p), 0.025, 0.02, 1.78, wood, Color.WHITE, 10)
	for k in 6:
		var a := TAU * k / 6.0
		var dir := Vector3(cos(a), 0, sin(a))
		mb.tube(PackedVector3Array([p + Vector3(0, 1.62, 0), p + Vector3(0, 1.7, 0) + dir * 0.1, p + Vector3(0, 1.76, 0) + dir * 0.15]), PackedFloat32Array([0.012, 0.01, 0.008]), wood, Color.WHITE, 5)
	# um casaco e uma bolsa pendurados
	var coat_col: Color = [Color(0.18, 0.2, 0.26), Color(0.35, 0.25, 0.18), Color(0.15, 0.15, 0.15)][rng.randi() % 3]
	var fab := _m({"p": "tecido", "a": "#ffffff", "b": "#dddddd", "s": 10.0})
	mb.rbox(Transform3D(Basis.IDENTITY, p + Vector3(0.14, 1.25, 0.0)), Vector3(0.12, 0.85, 0.42), 0.06, fab, coat_col)
	mb.rbox(Transform3D(Basis(Vector3.UP, 0.8), p + Vector3(-0.1, 1.38, -0.1)), Vector3(0.28, 0.22, 0.1), 0.03, _m("couro_marrom"))


static func _umbrella_stand(mb: MeshBatch, p: Vector3, rng: RandomNumberGenerator) -> void:
	mb.cyl(Transform3D(Basis.IDENTITY, p), 0.13, 0.13, 0.5, _m({"p": "liso", "a": "#3a3f44", "r": 0.3, "m": 0.6}), Color.WHITE, 16, false)
	for k in 2:
		var col := Color.from_hsv(rng.randf(), 0.6, 0.6)
		var a := TAU * k / 2.0 + 0.5
		var off := Vector3(cos(a), 0, sin(a)) * 0.05
		var top := p + off * 2.2 + Vector3(0, 0.88, 0)
		mb.tube(PackedVector3Array([p + off + Vector3(0, 0.05, 0), p + off * 1.6 + Vector3(0, 0.45, 0), top]), PackedFloat32Array([0.035, 0.03, 0.008]), _m({"p": "tecido", "a": "#ffffff", "s": 8.0}), col, 8)
		mb.tube(PackedVector3Array([top, top + Vector3(0, 0.06, 0), top + Vector3(0.05, 0.08, 0)]), PackedFloat32Array([0.01, 0.01, 0.01]), _m("metal_preto"), Color.WHITE, 5)


static func _lobby(b: OfficeBuilder, mb: MeshBatch, l: OfficeLayout, s: float, e: float, line: float, out: float, rng: RandomNumberGenerator) -> void:
	## Hall dos elevadores do lado de fora da entrada: piso de pedra, duas portas de inox com
	## botoeira e o número do andar, banco, planta e a placa da empresa ao lado da porta.
	var depth := 4.2
	var x0 := s - 2.2
	var x1 := e + 2.2
	var z_far := line + out * depth
	var zc := line + out * depth * 0.5
	var h := l.height
	var floor_m := _m({"p": "granito", "a": "#8d8a86", "b": "#5f5c58", "s": 3.0, "r": 0.25})
	var wall := _m({"p": "liso", "a": "#d9d4cc", "r": 0.7})
	var stone := _m("marmore_travertino")
	mb.box(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, -0.03, zc)), Vector3(x1 - x0, 0.06, depth), floor_m)
	# o miolo do prédio continua embaixo do hall
	var andar := int(b.ctx.get("andar", 10))
	var drop := andar * 3.4 + 0.6
	mb.box(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, -drop * 0.5 - 0.6, zc)), Vector3(x1 - x0 + 0.4, drop, depth), _m({"p": "concreto", "a": "#8e959c", "b": "#7a8188", "s": 0.4}))
	# paredes: laterais e fundo, revestidas de pedra até 1,2 m
	for side: float in [x0, x1]:
		mb.box(Transform3D(Basis.IDENTITY, Vector3(side, h * 0.5, zc)), Vector3(WALL_T, h, depth), wall)
		mb.box(Transform3D(Basis.IDENTITY, Vector3(side + (0.07 if side == x0 else -0.07), 0.6, zc)), Vector3(0.02, 1.2, depth), stone)
	# A cabine esquerda agora abre de verdade: vão na geometria que antes era uma parede toda.
	var actual := (x0 + x1) * 0.5 - 1.15
	for side: Vector2 in [Vector2(x0 - WALL_T * 0.5,actual - 0.57), Vector2(actual + 0.57,x1 + WALL_T * 0.5)]:
		mb.box(Transform3D(Basis.IDENTITY, Vector3((side.x + side.y) * 0.5, h * 0.5, z_far)), Vector3(side.y - side.x, h, WALL_T), wall)
	mb.box(Transform3D(Basis.IDENTITY, Vector3(actual,(h+2.15)*0.5,z_far)),Vector3(1.14,h-2.15,WALL_T),wall)
	# elevadores na parede do fundo, virados para a porta da empresa
	var f := {"horiz": true, "line": z_far, "n": -out}
	var inox := _m("inox")
	var frame := _m({"p": "liso", "a": "#7d8085", "r": 0.25, "m": 0.8})
	var mid := (x0 + x1) * 0.5
	var andar_txt := str(andar)
	for k in range(1, 2):
		var cx := mid + (k - 0.5) * 2.3
		var xf := Transform3D(basis(f), point(f, cx, 1.1, 0.0))
		mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0.02)), Vector3(1.25, 2.4, 0.04), frame)
		for s2: float in [-1.0, 1.0]:
			mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(s2 * 0.26, 0.0, 0.045)), Vector3(0.5, 2.15, 0.02), inox)
		mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0.056)), Vector3(0.006, 2.15, 0.004), _m("metal_preto"))
		# visor com o andar
		var vis := xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.38, 0.045))
		mb.box(vis, Vector3(0.3, 0.12, 0.01), _m({"p": "liso", "a": "#101010", "r": 0.2}))
		_label(b, vis * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.007)), (andar_txt if k == 0 else str(maxi(1, andar - 7 - rng.randi() % 5))), 48, 0.0018, Color(1.0, 0.55, 0.15))
		# botoeira entre as portas
		if k == 0:
			var bt := Transform3D(basis(f), point(f, mid, 1.15, 0.01))
			mb.rbox(bt, Vector3(0.1, 0.22, 0.015), 0.004, inox)
			for s3: float in [-1.0, 1.0]:
				mb.cyl(bt * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, s3 * 0.045, 0.0)), 0.022, 0.022, 0.014, _m({"p": "liso", "a": "#e9e9e9", "e": 0.6 if s3 > 0 else 0.0, "ec": "#ffcc66"}), Color.WHITE, 12)
	# banco, planta e a placa da empresa ao lado da porta (por fora)
	var bench_p := Vector3(x0 + 0.35, 0.0, zc)
	mb.rbox(Transform3D(Basis.IDENTITY, bench_p + Vector3(0, 0.44, 0)), Vector3(0.45, 0.06, 1.5), 0.02, _m("nogueira_movel"))
	for dz: float in [-0.6, 0.6]:
		mb.box(Transform3D(Basis.IDENTITY, bench_p + Vector3(0, 0.21, dz)), Vector3(0.4, 0.42, 0.05), _m("metal_preto"))
	var pot := Vector3(x1 - 0.45, 0, line + out * 0.5)
	mb.cyl(Transform3D(Basis.IDENTITY, pot), 0.24, 0.2, 0.55, _m("vaso_ceramica"), Color(0.25, 0.25, 0.27), 16)
	mb.cyl(Transform3D(Basis.IDENTITY, pot + Vector3(0, 0.52, 0)), 0.22, 0.22, 0.02, _m("terra_vaso_escura"), Color.WHITE, 12)
	var leaf := _m({"p": "liso", "a": "#ffffff", "r": 0.55})
	for k in 14:
		var a := rng.randf() * TAU
		var ln := rng.randf_range(0.6, 1.1)
		var dir := Vector3(cos(a), 0, sin(a))
		var pts := PackedVector3Array([pot + Vector3(0, 0.5, 0), pot + Vector3(0, 0.5 + ln * 0.6, 0) + dir * ln * 0.2, pot + Vector3(0, 0.5 + ln, 0) + dir * ln * 0.45])
		mb.tube(pts, PackedFloat32Array([0.03, 0.05, 0.005]), leaf, Color(0.2, 0.42, 0.16).lerp(Color(0.38, 0.6, 0.24), rng.randf()), 4)
	var fo := {"horiz": true, "line": line, "n": out}
	var plq := Transform3D(basis(fo), point(fo, s - 0.75, 1.6, 0.012))
	mb.box(plq, Vector3(0.9, 0.42, 0.02), _m({"p": "liso", "a": "#b08d57", "r": 0.25, "m": 0.85}))
	_label(b, plq * Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.012)), str(b.ctx.get("empresa_nome", "")), 52, 0.0016, Color(0.15, 0.12, 0.08))
	_label(b, plq * Transform3D(Basis.IDENTITY, Vector3(0, -0.12, 0.012)), "%dº andar" % andar, 32, 0.0013, Color(0.2, 0.16, 0.1))
	# luz do hall
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(mid, h - 0.3, zc)
	lamp.omni_range = 5.0
	lamp.light_energy = 0.9
	lamp.light_color = Color(1.0, 0.9, 0.78)
	b.add_child(lamp)
	b.lights.append(lamp)


static func _label(b: OfficeBuilder, xf: Transform3D, text: String, size: int, px: float, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = size
	lbl.pixel_size = px
	lbl.outline_size = 0
	lbl.modulate = col
	lbl.shaded = false
	lbl.double_sided = false
	lbl.transform = xf
	b.add_child(lbl)
	b.cut_labels.append(lbl)
