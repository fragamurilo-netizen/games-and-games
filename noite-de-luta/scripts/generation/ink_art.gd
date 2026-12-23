class_name InkArt
extends RefCounted
## Tatuagens de verdade (1.41.0): motivos de estúdio (rosa, leão, caveira, asas, letras góticas,
## escrita cursiva, tribal polinésio, mandala, relógio, andorinha, ondas japonesas...) desenhados
## como traço com pressão, preenchimento sólido, sombreado preto e cinza e um pouco de cor.
## Coordenadas: y de -1 a 1 (para baixo), x de -asp a asp. Quem desenha projeta no corpo e
## multiplica a tinta pela pele (a luz e a sombra do corpo passam por cima da tinta).
## Tudo sai da semente: o mesmo lutador tem as mesmas tatuagens no retrato e na luta.

const STROKE := 0
const FILL := 1
const BLOB := 2

## Tintas: 0 preto, 1 vermelho, 2 verde, 3 amarelo, 4 azul.
const INK_MULT: Array[Color] = [Color(0.17, 0.23, 0.28), Color(0.65, 0.23, 0.25), Color(0.29, 0.49, 0.42),
	Color(0.84, 0.64, 0.32), Color(0.28, 0.39, 0.54), Color(0.46, 0.24, 0.54), Color(0.32, 0.35, 0.39)]

## Lugares no corpo: pescoço, ombro (deltoide), manga fechada no ombro, peitoral, peito de lado a
## lado, esterno, clavícula.
const ZONES := ["neck", "delt", "sleeve", "pec", "chest", "sternum", "clav"]
const ZONE_ASP := {"neck": 0.75, "delt": 0.95, "sleeve": 1.0, "pec": 1.0, "chest": 4.2, "sternum": 0.55, "clav": 5.5}

const MOTIF_W := {
	"delt": {"tribal": 2.4, "mandala": 1.5, "rose": 1.5, "lion": 1.2, "skull": 1.0, "clock": 1.0, "barbed": 0.5, "star": 0.5, "compass": 0.8, "heart": 0.5,
		"sun": 1.0, "web": 0.8, "geo": 1.0, "snake": 0.9, "anchor": 0.6, "dagger": 0.6},
	"sleeve": {"tribal": 2.0, "waves": 2.0, "mandala": 1.0, "geo": 1.0},
	"pec": {"rose": 2.0, "clock": 1.3, "lion": 1.5, "skull": 1.0, "swallow": 1.2, "star": 0.6, "mandala": 1.0, "heart": 0.9, "script": 1.5, "compass": 0.8, "crown": 0.5,
		"snake": 1.1, "dagger": 1.0, "anchor": 0.8, "sun": 0.7, "geo": 0.8},
	# 1.64: letra gótica era 2,5 (lia como código de barras no peito, agora 0,35); asas e águia (o mesmo par
	# de asas) eram 3,5 de 5,7 e o peito com a fileira de penas aparecia em um de cada três lutadores
	"chest": {"wings": 1.0, "eagle": 0.9, "blackletter": 0.35, "script": 1.8},
	"sternum": {"cross": 2.0, "mandala": 1.0, "rosary": 0.6, "compass": 0.5, "dagger": 1.2, "geo": 0.8, "sun": 0.5},
	"clav": {"script": 3.0, "roman": 1.0},
}
## Tatuagem do pescoço (FaceGen.TATTOOS) → motivo.
const NECK_MOTIF := ["", "script", "tribal", "star", "wings", "rose", "cross", "crown", "roman", "rosary", "leaves", "tribal", "script"]
const COLOR_OK := ["rose", "swallow", "heart", "star"]


## As peças de um lutador. `amount` 1 a 3 (um ombro, ombro e peito, manga fechada); `neck_kind` a
## tatuagem do pescoço (0 nenhuma); `pac` para polinésios e melanésios (tribal de verdade).
static func pieces(seed_value: int, amount: int, neck_kind: int, fem: bool, age: int, pac: bool = false) -> Array:
	var out: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "tinta", amount])
	var first := side(seed_value)
	var aging := clampf((age - 24.0) / 26.0, 0.0, 0.6)
	var add := func(zone: String, sx: float) -> void:
		var w: Dictionary = (MOTIF_W[zone] as Dictionary).duplicate()
		if pac and w.has("tribal"):
			w["tribal"] = float(w["tribal"]) * 5.0
		var m := _pick(r, w)
		out.append({"z": zone, "m": m, "sx": sx, "sd": r.randi(), "fade": clampf(r.randf() * 0.4 + aging, 0.0, 0.8),
			"col": m in COLOR_OK and r.randf() < 0.22})
	if amount >= 1:
		if fem:
			var zf := _pick(r, {"delt": 3.0, "clav": 3.0, "chest": 0.8})
			add.call(zf, first)
			if amount >= 2:
				add.call("clav" if zf != "clav" else "delt", -first if zf == "clav" else first)
			if amount >= 3:
				add.call("sleeve", first)
		elif amount == 1:
			add.call(_pick(r, {"delt": 4.0, "pec": 2.5, "clav": 1.5, "chest": 1.5, "sternum": 0.6}), first)
		else:
			var main := _pick(r, {"chest": 1.3, "pec": 3.0, "sternum": 0.9}) # 1.64: peito inteiro era 2,0
			if amount >= 3:
				add.call("sleeve", first)
			else:
				add.call("delt", first)
			add.call(main, -first)
			var pec2 := main == "pec" and r.randf() < 0.45
			if pec2:
				add.call("pec", first)
			if r.randf() < (0.35 if amount == 2 else 0.5):
				add.call("delt", -first)
			# Escrita na clavícula só onde o peito está livre
			if main == "sternum" and r.randf() < 0.4:
				add.call("clav", first)
			elif main == "pec" and not pec2 and r.randf() < (0.3 if amount == 2 else 0.45):
				add.call("clav", first)
	if neck_kind > 0 and neck_kind < NECK_MOTIF.size():
		var nr := RandomNumberGenerator.new()
		nr.seed = hash([seed_value, "pescoço"])
		out.append({"z": "neck", "m": NECK_MOTIF[neck_kind], "sx": -first, "sd": nr.randi(), "fade": clampf(nr.randf() * 0.3 + aging, 0.0, 0.7),
			"col": NECK_MOTIF[neck_kind] in COLOR_OK and nr.randf() < 0.2})
	return out


static func side(seed_value: int) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "tatuagem"])
	return -1.0 if r.randf() < 0.5 else 1.0


static func _pick(r: RandomNumberGenerator, w: Dictionary) -> String:
	var keys := w.keys()
	var total := 0.0
	for k in keys:
		total += float(w[k])
	var x := r.randf() * total
	for k in keys:
		x -= float(w[k])
		if x <= 0.0:
			return String(k)
	return String(keys[keys.size() - 1])


## O pigmento cicatrizado perde saturação. A variação de depósito é fixa na
## superfície do desenho, inclusive com zoom e giro do braço.
static func pigment(ink: int, fade: float) -> Color:
	var healed := Color(0.30, 0.39, 0.43) if ink == 0 else Color(0.5, 0.5, 0.49)
	return INK_MULT[ink].lerp(healed, fade * 0.64)


static func density(v: Vector2) -> float:
	return clampf(0.86 + 0.085 * v.y + 0.084 * sin(7.8 * v.x + 4.7 * v.y)
		+ 0.062 * sin(22.2 * v.y - 13.6 * v.x), 0.62, 1.0)


## O desenho de uma peça: lista de {k, p, w|a, c} (ver STROKE, FILL, BLOB).
static func motif(piece: Dictionary) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = int(piece.get("sd", 1))
	var zone := String(piece.get("z", "pec"))
	var asp: float = float(piece.get("asp", ZONE_ASP.get(zone, 1.0)))
	var colored: bool = bool(piece.get("col", false))
	var o: Array = []
	match String(piece.get("m", "rose")):
		"mural", "muralc":
			_mural(o, r, asp, piece.get("m") == "muralc", zone)
		"polinesio":
			_polynesian(o, asp, zone)
		"portrait", "virgin":
			_holy_face(o, r, piece.get("m") == "virgin")
		"band":
			_band(o, r, asp)
		"crowned_t":
			_crowned_t(o)
		"pine_wings":
			_pine_wings(o, asp)
		"red_bolt":
			_red_bolt(o)
		"storm_dragon":
			_storm_dragon(o)
		"warrior_crest":
			_warrior_crest(o)
		"neck_rosary":
			_neck_rosary(o)
		"fox":
			_flash_fox(o)
		"scarab":
			_flash_scarab(o)
		"sunflower":
			_flash_sunflower(o)
		"orca":
			_flash_orca(o)
		"hourglass":
			_flash_hourglass(o)
		"ginkgo":
			_flash_ginkgo(o)
		"lighthouse":
			_flash_lighthouse(o)
		"balloon":
			_flash_balloon(o)
		"cards":
			_flash_cards(o)
		"crescent":
			_flash_crescent(o)
		"pulse":
			_flash_pulse(o, asp)
		"orbit":
			_flash_orbit(o, asp)
		"iris":
			_flash_eye(o, r, colored)
		"botan":
			_flash_peony(o, r, colored)
		"tiger":
			_flash_tiger(o, r, colored)
		"raven":
			_flash_raven(o, r, colored)
		"sierra":
			_sierra(o, r, asp, colored)
		"prism":
			_prism(o, colored)
		"kraken":
			_kraken(o, colored)
		"nautilus":
			_nautilus(o, colored)
		"script":
			_script(o, r, asp, 1 if asp > 3.0 else (2 if zone == "neck" else r.randi_range(2, 3)), zone == "chest")
		"rose":
			_rose(o, r, colored)
		"blackletter":
			_blackletter(o, r, asp)
		"wings":
			_wings(o, r, asp, r.randi_range(0, 3))
		"eagle":
			_wings(o, r, asp, 4)
		"skull":
			_skull(o, r)
		"lion":
			_lion(o, r)
		"tribal":
			_tribal(o, r, asp, zone == "sleeve")
		"mandala":
			_mandala(o, r)
		"clock":
			_clock(o, r)
		"compass":
			_compass(o, r)
		"swallow":
			_swallow(o, r, -1.0 if float(piece.get("sx", 1.0)) > 0.0 else 1.0, colored)
		"star":
			_star(o, r, colored)
		"cross":
			_cross(o, r, true)
		"waves":
			_waves(o, r, asp)
		"barbed":
			_barbed(o, r, asp)
		"heart":
			_heart(o, r, colored)
		"crown":
			_crown(o, r)
		"leaves":
			_leaves(o, r)
		"roman":
			_roman(o, r, asp)
		"rosary":
			_rosary(o, r)
		"dagger":
			_dagger(o, r)
		"anchor":
			_anchor(o, r)
		"snake":
			_snake(o, r)
		"sun":
			_sun(o, r)
		"geo":
			_geo(o, r)
		"web":
			_web(o, r)
		_:
			_studio(o, String(piece.get("m", "")), r, asp)
	# Aguada sob o traço. A pele ainda aparece entre as mechas, folhas e penas.
	# Mantém letras e desenhos geométricos sem fundo para preservar a leitura.
	var wash := []
	match String(piece.get("m", "")):
		"lion", "wolf", "skull":
			for side: float in [-1.0, 1.0]:
				_bl(wash, Vector2(0.43 * side, -0.23), Vector2(0.51,0.71), 0.62)
				_bl(wash, Vector2(0.51 * side, 0.35), Vector2(0.34,0.56), 0.51)
			_bl(wash, Vector2(0.04,0.66), Vector2(0.5,0.28), 0.64)
		"peony", "lotus", "rose":
			var color_ink := 1 if colored else 0
			_bl(wash, Vector2(-0.08,0.06), Vector2(0.94,0.78), 0.60, color_ink)
			_bl(wash, Vector2(-0.29,0.16), Vector2(0.51,0.42), 0.48)
			_bl(wash, Vector2(0.37,-0.21), Vector2(0.36,0.38), 0.57, color_ink)
		"wings", "eagle":
			for side: float in [-1.0, 1.0]:
				var x := side * minf(3.6, asp * 0.95)
				_bl(wash, Vector2(x * 0.53,-0.16), Vector2(absf(x) * 0.55,0.66), 0.56)
				_bl(wash, Vector2(x * 0.24,0.29), Vector2(absf(x) * 0.28,0.49), 0.69)
		"waves", "scales", "tribal":
			for i in 5:
				var x := asp * (0.38 if i % 2 else -0.38)
				_bl(wash, Vector2(x, -0.76+0.38*i), Vector2(asp*0.89,0.43), 0.54)
	if not wash.is_empty():
		wash.append_array(o)
		o = wash
	var finish := int(piece.get("finish", 0))
	if finish in [1, 2, 3]:
		_finish(o, finish)
	# A projeção no braço vem depois do giro. Ajustar o raio à caixa
	# original deixa a tinta da clavícula e do pescoço dentro da pele.
	if piece.get("flip", false):
		for item: Dictionary in o:
			if item.k == BLOB:
				item.o.x = -item.o.x
			else:
				item.p = _mirror_x(item.p)
	var angle := float(piece.get("angle", 0.0))
	if absf(angle) > 0.001:
		var scale_k := 1.0 / (cos(angle) + absf(sin(angle)) * maxf(1.0, asp * 0.61))
		var affine := Transform2D(angle, Vector2.ZERO).scaled(Vector2.ONE * scale_k)
		for item: Dictionary in o:
			if item.k == BLOB:
				item.o = affine * (item.o as Vector2)
				item.r *= scale_k
			else:
				item.p = affine * (item.p as PackedVector2Array)
	var tone := int(piece.get("tone", 0))
	if tone > 0:
		for item: Dictionary in o:
			item.c = tone - 1
	return o


## Só o traço (polilinhas), para a figura da luta, que é pequena e desenha com linhas.
static func outlines(items: Array) -> Array:
	var out: Array = []
	for it: Dictionary in items:
		var k := int(it["k"])
		if k == STROKE:
			out.append(it["p"])
		elif k == FILL and float(it.get("a", 1.0)) >= 0.7:
			var p: PackedVector2Array = (it["p"] as PackedVector2Array).duplicate()
			p.append(p[0])
			out.append(p)
	return out


# --- Primitivas --------------------------------------------------------------------------------

## Traço com afinamento nas pontas e pressão (mais grosso nas descidas, como na escrita à mão).
static func _st(o: Array, pts: PackedVector2Array, w: float, taper := true, pressure := false, ink := 0) -> void:
	if pts.size() < 2:
		return
	var ws := PackedFloat32Array()
	ws.resize(pts.size())
	var n := pts.size()
	for i in n:
		var t := float(i) / float(n - 1)
		var k := 1.0
		if taper:
			k *= lerpf(0.3, 1.0, smoothstep(0.0, 0.18, t)) * lerpf(0.3, 1.0, smoothstep(1.0, 0.82, t))
		if pressure:
			var d := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
			k *= 0.5 + 0.9 * clampf(d.y, 0.0, 1.0)
		# A agulha deixa finas passagens de tinta onde a mão alivia a pressão.
		ws[i] = w * k * (0.31 + 0.69 * density(pts[i]))
	o.append({"k": STROKE, "p": pts, "w": ws, "c": ink})


static func _fl(o: Array, pts: PackedVector2Array, a := 1.0, ink := 0) -> void:
	if pts.size() >= 3:
		o.append({"k": FILL, "p": pts, "a": a, "c": ink})


static func _bl(o: Array, c: Vector2, rad: Vector2, a: float, ink := 0) -> void:
	o.append({"k": BLOB, "o": c, "r": rad, "a": a, "c": ink})


## Catmull-Rom pelos pontos de controle.
static func _spline(ctrl: PackedVector2Array, per := 6, closed := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := ctrl.size()
	if n < 2:
		return ctrl
	var segs := n if closed else n - 1
	for i in segs:
		var p0 := ctrl[(i - 1 + n) % n] if closed else ctrl[maxi(i - 1, 0)]
		var p1 := ctrl[i]
		var p2 := ctrl[(i + 1) % n]
		var p3 := ctrl[(i + 2) % n] if closed else ctrl[mini(i + 2, n - 1)]
		for j in per:
			var t := float(j) / per
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(ctrl[0] if closed else ctrl[n - 1])
	return out


static func _ellipse(c: Vector2, rad: Vector2, n := 20, rot := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y).rotated(rot))
	return out


static func _arc_pts(c: Vector2, rad: Vector2, a0: float, a1: float, n := 14) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		out.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	return out


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.append(p[0])
	return q


static func _mirror_x(p: PackedVector2Array) -> PackedVector2Array:
	var q := PackedVector2Array()
	for v in p:
		q.append(Vector2(-v.x, v.y))
	return q


# --- Motivos -----------------------------------------------------------------------------------

## Escrita cursiva: laços altos e baixos, descendentes, maiúscula com floreio e pressão na pena.
static func _script(o: Array, r: RandomNumberGenerator, asp: float, lines: int, arched: bool) -> void:
	var lh := 2.0 / lines
	var h := lh * 0.26
	var all_lines: Array = []
	var max_w := 0.0
	for j in lines:
		var strokes: Array = []
		var x := 0.0
		var b := 0.0
		var words := r.randi_range(1, 2) if asp < 3.0 else r.randi_range(1, 3)
		for wi in words:
			var ctrl := PackedVector2Array()
			if wi == 0 and r.randf() < 0.75:
				# Maiúscula com laço grande e floreio
				ctrl.append(Vector2(x - 0.3 * h, b - 0.5 * h))
				ctrl.append(Vector2(x + 0.6 * h, b - 3.0 * h))
				ctrl.append(Vector2(x + 0.15 * h, b - 2.8 * h))
				ctrl.append(Vector2(x + 0.35 * h, b + 0.15 * h))
				x += 0.9 * h
			ctrl.append(Vector2(x, b))
			var nlet := r.randi_range(3, 7)
			for li in nlet:
				var a := h * r.randf_range(0.75, 1.1)
				var kind := r.randf()
				if kind < 0.22: # laço alto (l, h, b)
					ctrl.append(Vector2(x + 0.6 * a, b - 2.3 * h))
					ctrl.append(Vector2(x + 0.3 * a, b - 2.1 * h))
					ctrl.append(Vector2(x + 0.45 * a, b))
				elif kind < 0.34: # descendente (g, j, y)
					ctrl.append(Vector2(x + 0.5 * a, b - h))
					ctrl.append(Vector2(x + 0.45 * a, b + 1.5 * h))
					ctrl.append(Vector2(x + 0.15 * a, b + 1.2 * h))
					ctrl.append(Vector2(x + 0.65 * a, b))
				elif kind < 0.62: # corcova (n, m)
					ctrl.append(Vector2(x + 0.25 * a, b - h))
					ctrl.append(Vector2(x + 0.55 * a, b))
				else: # laço baixo (e, o)
					ctrl.append(Vector2(x + 0.6 * a, b - h))
					ctrl.append(Vector2(x + 0.3 * a, b - 0.85 * h))
					ctrl.append(Vector2(x + 0.5 * a, b))
				x += a
			ctrl.append(Vector2(x + 0.35 * h, b - 0.45 * h))
			# Inclinação da letra
			for i in ctrl.size():
				ctrl[i].x += 0.32 * (b - ctrl[i].y)
			strokes.append(_spline(ctrl, 5))
			x += h * 1.1
		max_w = maxf(max_w, x - h * 1.1)
		all_lines.append(strokes)
	var k := minf((2.0 * asp * 0.92) / maxf(0.01, max_w), 1.0 / (h * 3.6) * (lh * 0.95))
	for j in lines:
		var by := -1.0 + lh * (j + 0.68)
		for st: PackedVector2Array in all_lines[j]:
			var q := PackedVector2Array()
			for p in st:
				var v := Vector2(-max_w * 0.5 * k + p.x * k, by + p.y * k)
				if arched:
					v.y += 0.45 * pow(v.x / asp, 2.0) - 0.2
				q.append(v)
			_st(o, q, 0.06 * k * h * 4.0, true, true)


## Rosa: botão em espiral, pétalas em concha, folhas com nervura e sombreado no miolo.
static func _rose(o: Array, r: RandomNumberGenerator, colored: bool) -> void:
	var c := Vector2(r.randf_range(-0.05, 0.05), -0.18)
	if colored:
		_bl(o, c + Vector2(0, 0.05), Vector2(0.62, 0.5), 0.55, 1)
	_bl(o, c, Vector2(0.2, 0.15), 0.75)
	var sp := PackedVector2Array()
	for i in 34:
		var t := float(i) / 33.0
		var a := t * TAU * 2.1 + 0.4
		sp.append(c + Vector2(cos(a), sin(a) * 0.75) * (0.04 + 0.26 * t))
	_st(o, sp, 0.035)
	var n := r.randi_range(4, 6)
	for k in n:
		var a := -PI * 0.5 + TAU * k / n + r.randf_range(-0.2, 0.2)
		var d := Vector2(cos(a), sin(a) * 0.8)
		var pc := c + d * 0.26
		var arc := _arc_pts(pc, Vector2(0.3, 0.26), a - 1.15, a + 1.15, 12)
		_st(o, arc, 0.043)
		var rim := _arc_pts(c + d * 0.42, Vector2(0.34, 0.3), a - 1.35, a + 1.35, 13)
		_fl(o, rim, 0.39, 1 if colored else 0)
		var outer := _arc_pts(c+d*0.58, Vector2(0.265,0.22), a-1.52, a+1.52, 14)
		var fold := outer.duplicate()
		fold.append(c+d*0.49)
		_fl(o, fold, 0.45, 1 if colored else 0)
		_st(o,outer,0.043)
		_bl(o,c+d*0.59,Vector2(0.27,0.22),0.76)
		_st(o, rim, 0.036)
		_bl(o, c + d * 0.46, Vector2(0.21, 0.18), 0.51)
		_bl(o, c + d * 0.24, Vector2(0.11, 0.08), 0.4)
		for j in 3:
			var u := d.rotated(0.16 * j - 0.23)
			_st(o, _spline([c + u * 0.37, c + u.rotated(0.1) * 0.45, c + u.rotated(0.04) * (0.61 - 0.04 * j)], 3), 0.018)
	_st(o, _arc_pts(c + Vector2(0, -0.05), Vector2(0.62, 0.52), 0.2 * PI, 0.8 * PI, 16), 0.045)
	_bl(o, c + Vector2(0, 0.4), Vector2(0.36, 0.1), 0.35)
	for sgn: float in [-1.0, 1.0]:
		var base := c + Vector2(sgn * 0.38, 0.42)
		var tip := base + Vector2(sgn * 0.5, 0.32).rotated(sgn * r.randf_range(-0.2, 0.25))
		var d := (tip - base)
		var nn := Vector2(-d.y, d.x).normalized()
		var mid := base + d * 0.5
		var leaf := _spline(PackedVector2Array([base, mid + nn * 0.17, tip, mid - nn * 0.17]), 6, true)
		if colored:
			_fl(o, leaf, 0.45, 2)
		_st(o, leaf, 0.03, false)
		_st(o, PackedVector2Array([base, mid + nn * 0.02, tip]), 0.018)
		_bl(o, mid - nn * 0.07, Vector2(0.14, 0.07), 0.46)
		for j in 3:
			var vein := base.lerp(tip, 0.2 + j * 0.18)
			for side: float in [-1.0, 1.0]:
				_st(o, [vein, vein + d * 0.18 + nn * side * 0.13], 0.024, false)
	if r.randf() < 0.6:
		_st(o, _spline(PackedVector2Array([c + Vector2(0, 0.5), c + Vector2(0.06, 0.8), c + Vector2(0.02, 1.08)])), 0.035)


## Letras góticas: hastes grossas com pontas em losango, finos ligando em cima e embaixo.
static func _blackletter(o: Array, r: RandomNumberGenerator, asp: float) -> void:
	var n := r.randi_range(5, 9)
	var stems: Array = [] # [x, larg, topo, base]
	var x := 0.0
	var t := 0.17
	for i in n:
		var cap := i == 0
		var count := 2 if r.randf() < 0.55 else (1 if r.randf() < 0.6 else 3)
		var top := -0.5 - (0.35 if cap or r.randf() < 0.18 else 0.0)
		var bot := 0.5 + (0.3 if r.randf() < 0.1 else 0.0)
		for s in count:
			stems.append([x, t * (1.25 if cap else 1.0), top, bot, s == 0])
			x += t * 1.9
		x += t * 1.2
	var total := x - t * 1.2
	var k := minf(2.0 * asp * 0.92 / total, 1.35)
	var off := -total * 0.5
	var bend := func(v: Vector2) -> Vector2:
		var q := Vector2((v.x + off) * k, v.y * k)
		q.y += 0.38 * pow(q.x / asp, 2.0) - 0.15
		return q
	for i in stems.size():
		var s: Array = stems[i]
		var sx := float(s[0])
		var sw := float(s[1])
		var top := float(s[2])
		var bot := float(s[3])
		var poly := PackedVector2Array([Vector2(sx, top + 0.08), Vector2(sx + sw * 0.55, top - 0.06), Vector2(sx + sw, top + 0.04),
			Vector2(sx + sw, bot - 0.06), Vector2(sx + sw * 0.45, bot + 0.08), Vector2(sx, bot - 0.02)])
		var q := PackedVector2Array()
		for v in poly:
			q.append(bend.call(v))
		_fl(o, q, 1.0)
		if i + 1 < stems.size() and not bool((stems[i + 1] as Array)[4]):
			var nx := float((stems[i + 1] as Array)[0])
			_st(o, PackedVector2Array([bend.call(Vector2(sx + sw, top + 0.06)), bend.call(Vector2(nx, top + 0.14))]), 0.07 * k, false)
			_st(o, PackedVector2Array([bend.call(Vector2(sx + sw, bot - 0.05)), bend.call(Vector2(nx + sw * 0.3, bot - 0.02))]), 0.03 * k, false)
	# Floreio da maiúscula
	var s0: Array = stems[0]
	_st(o, _spline(PackedVector2Array([bend.call(Vector2(float(s0[0]), float(s0[2]) + 0.3)), bend.call(Vector2(float(s0[0]) - 0.35, float(s0[2]) + 0.1)),
		bend.call(Vector2(float(s0[0]) - 0.25, 0.35)), bend.call(Vector2(float(s0[0]) + 0.1, 0.55))])), 0.035 * k)


## Asas abertas de penas em três fileiras; no meio uma cruz, um coração, um relógio, nada ou a águia.
static func _wings(o: Array, r: RandomNumberGenerator, asp: float, center: int) -> void:
	# 1.70: asa cheia, em preto e cinza, como as asas de peito de estúdio. Cada asa sobe do esterno
	# até a ponta, no ombro, e as penas pendem dela em três camadas: as longas (primárias) atrás,
	# abrindo em leque na metade de fora, as médias (secundárias) por toda a asa e as curtas, em
	# escama, junto à borda de cima. Pena é preenchida, com contorno e haste; onde as camadas se
	# cobrem a tinta soma e escurece. Antes era só a borda e penas de traço fino pendurados nela:
	# no peito lia como uma costura.
	var span := minf(asp * 0.95, 3.6)
	var top := _spline(PackedVector2Array([Vector2(0.2, 0.05), Vector2(span * 0.28, -0.42), Vector2(span * 0.62, -0.8), Vector2(span, -0.88)]), 14)
	var at := func(u: float) -> Vector2:
		return top[clampi(int(round(u * (top.size() - 1))), 0, top.size() - 1)]
	var feather := func(base: Vector2, d: Vector2, ln: float, wd: float) -> PackedVector2Array:
		var n := Vector2(-d.y, d.x)
		return _spline(PackedVector2Array([base - n * wd * 0.45, base + d * ln * 0.3 - n * wd * 0.55, base + d * ln * 0.78 - n * wd * 0.34, base + d * ln,
			base + d * ln * 0.78 + n * wd * 0.34, base + d * ln * 0.3 + n * wd * 0.55, base + n * wd * 0.45]), 3, true)
	for sgn: float in [-1.0, 1.0]:
		var f := func(v: Vector2) -> Vector2:
			return Vector2(v.x * sgn, v.y)
		var put := func(pts: PackedVector2Array, a: float, line: float) -> void:
			var q := PackedVector2Array()
			for v in pts:
				q.append(f.call(v))
			_fl(o, q, a)
			_st(o, _closed(q), line, false)
		# Primárias: da metade de fora até a ponta, longas, em leque para fora e para baixo.
		var np := 8
		for i in np:
			var k := float(i) / (np - 1)
			var u := lerpf(0.42, 1.0, k)
			var th := lerpf(1.42, 0.5, k) + r.randf_range(-0.03, 0.03)
			var d := Vector2(cos(th), sin(th))
			var b: Vector2 = at.call(u) + Vector2(0, 0.26)
			var ln := lerpf(1.2, 1.55, k) * (1.0 - 0.25 * k * k)
			put.call(feather.call(b, d, ln, 0.42), 0.48, 0.022)
			_st(o, PackedVector2Array([f.call(b + d * 0.08), f.call(b + d * ln * 0.88)]), 0.012)
		# Secundárias: a asa toda, médias, quase retas para baixo, encostadas umas nas outras.
		var ns := 12
		for i in ns:
			var k := float(i) / (ns - 1)
			var u := lerpf(0.04, 0.8, k)
			var th := lerpf(1.62, 1.15, k) + r.randf_range(-0.03, 0.03)
			var d := Vector2(cos(th), sin(th))
			var b: Vector2 = at.call(u) + Vector2(0, 0.14)
			var ln := lerpf(0.8, 1.05, k)
			put.call(feather.call(b, d, ln, 0.4), 0.4, 0.02)
			_st(o, PackedVector2Array([f.call(b + d * 0.06), f.call(b + d * ln * 0.85)]), 0.01)
		# O braço da asa, sombreado: a faixa entre a borda de cima e as penas.
		var band := PackedVector2Array()
		for v in top:
			band.append(f.call(v + Vector2(0, 0.02)))
		for j in range(top.size() - 1, -1, -1):
			band.append(f.call(top[j] + Vector2(0, 0.34 - 0.1 * float(j) / (top.size() - 1))))
		_fl(o, band, 0.32)
		# Coberteiras: escamas junto à borda de cima, duas fileiras.
		for row in 2:
			var cnt := 10 - row * 2
			for i in cnt:
				var u := (float(i) + 0.5) / cnt * (0.96 - 0.12 * row)
				var c: Vector2 = at.call(u) + Vector2(0, 0.08 + 0.14 * row)
				var rad := 0.13 - 0.02 * row
				var sc := PackedVector2Array()
				for k in 11:
					var t := PI * 0.05 + PI * 0.9 * float(k) / 10.0
					sc.append(c + Vector2(cos(t) * rad, sin(t) * rad * 1.25))
				sc.append(c + Vector2(-rad * 0.95, -rad * 0.2))
				sc.append(c + Vector2(rad * 0.95, -rad * 0.2))
				put.call(sc, 0.3, 0.018)
		# A borda de cima, grossa, por cima de tudo.
		var tq := PackedVector2Array()
		for v in top:
			tq.append(f.call(v))
		_st(o, tq, 0.06)
	match center:
		0:
			_cross(o, r, false, Vector2(0, -0.05), 0.55)
		1:
			_heart(o, r, false, Vector2(0, -0.1), 0.45)
		2:
			_clock(o, r, Vector2(0, -0.1), 0.42)
		4: # cabeça da águia de perfil e a cauda em leque
			var head := _spline(PackedVector2Array([Vector2(-0.16, 0.05), Vector2(-0.14, -0.4), Vector2(0.05, -0.62), Vector2(0.28, -0.56), Vector2(0.44, -0.42),
				Vector2(0.3, -0.36), Vector2(0.16, -0.2), Vector2(0.14, 0.05)]), 4, true)
			_st(o, head, 0.047, false)
			for side: float in [-1.0, 1.0]:
				var breast := _spline([Vector2(side * 0.14,-0.12), Vector2(side * 0.36,0.08),
					Vector2(side * 0.18,0.55), Vector2(0.0,0.73), Vector2(0.0,0.13)], 4, true)
				_fl(o, breast, 0.47)
				_st(o, breast, 0.032)
				for j in 4:
					_st(o, _arc_pts(Vector2(side * 0.14,0.04 + 0.12 * j), Vector2(0.13,0.085), 0.0, PI, 8), 0.031)
			_bl(o, Vector2(-0.09,0.25), Vector2(0.22,0.5), 0.74)
			_fl(o, PackedVector2Array([Vector2(0.3, -0.52), Vector2(0.5, -0.42), Vector2(0.44, -0.3), Vector2(0.34, -0.38)]), 0.95)
			_fl(o, _ellipse(Vector2(0.12, -0.46), Vector2(0.045, 0.03), 8), 1.0)
			_st(o, _spline(PackedVector2Array([Vector2(0.0, -0.52), Vector2(0.16, -0.5), Vector2(0.24, -0.44)])), 0.025)
			for k in 4:
				_st(o, _spline(PackedVector2Array([Vector2(-0.1 + 0.07 * k, -0.25 + 0.04 * k), Vector2(-0.05 + 0.07 * k, -0.05 + 0.04 * k)])), 0.016)
			_bl(o, Vector2(-0.02, -0.2), Vector2(0.12, 0.2), 0.3)
			for k in 5:
				var th := lerpf(1.25, 1.9, float(k) / 4.0)
				var d := Vector2(cos(th), sin(th))
				_st(o, _closed(PackedVector2Array([Vector2(0, 0.12) - Vector2(-d.y, d.x) * 0.05, Vector2(0, 0.12) + d * 0.7, Vector2(0, 0.12) + Vector2(-d.y, d.x) * 0.05])), 0.02, false)


static func _skull(o: Array, r: RandomNumberGenerator) -> void:
	var half := PackedVector2Array([Vector2(0, -0.95), Vector2(0.55, -0.82), Vector2(0.78, -0.3), Vector2(0.66, 0.12), Vector2(0.48, 0.3),
		Vector2(0.44, 0.55), Vector2(0.3, 0.84), Vector2(0.0, 0.92)])
	var outline := half.duplicate()
	var m := _mirror_x(half)
	for i in range(m.size() - 2, 0, -1):
		outline.append(m[i])
	_st(o, _spline(outline, 4, true), 0.04, false)
	for sgn: float in [-1.0, 1.0]:
		var eye := _spline([Vector2(sgn * 0.09,-0.16), Vector2(sgn * 0.44,-0.27),
			Vector2(sgn * 0.53,-0.05), Vector2(sgn * 0.34,0.13), Vector2(sgn * 0.1,0.07)], 4, true)
		_fl(o, eye)
		_bl(o, Vector2(sgn * 0.29, -0.05), Vector2(0.39, 0.35), 0.73)
		_st(o, _spline([Vector2(sgn * 0.02,-0.23), Vector2(sgn * 0.35,-0.36), Vector2(sgn * 0.62,-0.24)]), 0.055)
		_st(o, _spline([Vector2(sgn * 0.62,0.08), Vector2(sgn * 0.45,0.21),
			Vector2(sgn * 0.27,0.32), Vector2(sgn * 0.33,0.47)]), 0.05)
		_fl(o, [Vector2(sgn*0.68,0.09),Vector2(sgn*0.46,0.31),Vector2(sgn*0.36,0.49),Vector2(sgn*0.33,0.32)], 0.57)
		_bl(o, Vector2(sgn * 0.37, 0.41), Vector2(0.19, 0.26), 0.83)
		for j in 5:
			var p := Vector2(sgn * (0.45 + j * 0.043), -0.61 + j * 0.042)
			_st(o, [p, p + Vector2(-sgn * 0.09, 0.16)], 0.024, false)
		_bl(o, Vector2(sgn * 0.56, -0.35), Vector2(0.16, 0.3), 0.42)
		_bl(o, Vector2(sgn * 0.42, 0.34), Vector2(0.12, 0.12), 0.45)
	_fl(o, PackedVector2Array([Vector2(0, 0.1), Vector2(0.1, 0.3), Vector2(0.03, 0.34), Vector2(0, 0.3), Vector2(-0.03, 0.34), Vector2(-0.1, 0.3)]), 1.0)
	_st(o, PackedVector2Array([Vector2(-0.32, 0.56), Vector2(0.32, 0.56)]), 0.025, false)
	for i in 7:
		var x := -0.3 + 0.1 * i
		_st(o, _spline([Vector2(x,0.44), Vector2(x * 1.08, 0.57), Vector2(x * 0.93, 0.73)]), 0.031)
		_bl(o, Vector2(x,0.55),Vector2(0.082,0.1),0.46)
	_bl(o, Vector2(0,0.8),Vector2(0.37,0.13),0.58)
	if r.randf() < 0.5:
		_st(o, PackedVector2Array([Vector2(0.1, -0.92), Vector2(0.18, -0.72), Vector2(0.1, -0.6), Vector2(0.22, -0.45)]), 0.018)
	_bl(o, Vector2(0, -0.55), Vector2(0.35, 0.15), 0.2)


static func _lion(o: Array, r: RandomNumberGenerator) -> void:
	# Juba em mechas: cada uma sai rente ao rosto e ondula para fora em S, afinando na ponta
	var n := 26
	for layer in 2:
		for i in n:
			var a := TAU * (i + 0.5 * layer) / n + r.randf_range(-0.05, 0.05)
			var d := Vector2(cos(a), sin(a))
			var r0 := 0.44 + 0.08 * layer
			var r1 := (0.98 if layer == 0 else 0.78) + r.randf_range(-0.07, 0.05) - 0.12 * maxf(0.0, d.y)
			var ctrl := PackedVector2Array([d * r0, d.rotated(0.22) * lerpf(r0, r1, 0.4), d.rotated(-0.05) * lerpf(r0, r1, 0.75), d.rotated(0.18) * r1])
			_st(o, _spline(ctrl, 4), 0.064 if layer == 0 else 0.039)
			if layer == 0 and i % 2 == 0:
				_fl(o, [ctrl[0], ctrl[1], ctrl[2], ctrl[3], ctrl[2].rotated(0.12), ctrl[1].rotated(0.15)], 0.52)
				_bl(o, ctrl[0]*1.17, Vector2(0.23,0.25), 0.52)
	_bl(o, Vector2.ZERO, Vector2(0.75, 0.75), 0.22)
	var face := _spline(PackedVector2Array([Vector2(-0.4, -0.3), Vector2(-0.36, 0.2), Vector2(-0.18, 0.55), Vector2(0, 0.62), Vector2(0.18, 0.55), Vector2(0.36, 0.2), Vector2(0.4, -0.3)]), 5)
	_st(o, face, 0.03)
	for sgn: float in [-1.0, 1.0]:
		_st(o, _arc_pts(Vector2(sgn * 0.33, -0.45), Vector2(0.09, 0.08), PI, TAU, 8), 0.03)
		_fl(o, _spline(PackedVector2Array([Vector2(sgn * 0.08, -0.04), Vector2(sgn * 0.18, -0.1), Vector2(sgn * 0.3, -0.06), Vector2(sgn * 0.18, -0.01)]), 3, true), 1.0)
		_st(o, _spline(PackedVector2Array([Vector2(sgn * 0.06, -0.15), Vector2(sgn * 0.2, -0.2), Vector2(sgn * 0.34, -0.14)])), 0.035)
		_st(o, PackedVector2Array([Vector2(sgn * 0.07, -0.02), Vector2(sgn * 0.1, 0.14)]), 0.022)
		_st(o, _spline(PackedVector2Array([Vector2(0, 0.38), Vector2(sgn * 0.1, 0.44), Vector2(sgn * 0.22, 0.42)])), 0.026)
		_bl(o, Vector2(sgn * 0.26, 0.16), Vector2(0.14, 0.23), 0.52)
		for j in 3:
			var p := Vector2(sgn*0.14,0.31+j*0.048)
			_st(o, _spline([p,p+Vector2(sgn*0.14,-0.04),p+Vector2(sgn*0.3,0.05)], 3), 0.019)
		_bl(o, Vector2(sgn * 0.19, -0.08), Vector2(0.12, 0.07), 0.4)
	_fl(o, _spline(PackedVector2Array([Vector2(-0.14, 0.14), Vector2(0.14, 0.14), Vector2(0.08, 0.3), Vector2(0, 0.33), Vector2(-0.08, 0.3)]), 3, true), 0.95)
	_st(o, PackedVector2Array([Vector2(0, 0.33), Vector2(0, 0.4)]), 0.025)
	_bl(o, Vector2(0, -0.28), Vector2(0.06, 0.16), 0.35)


## Tribal polinésio: faixas, dentes de tubarão, lanças e ganchos em preto sólido.
static func _tribal(o: Array, r: RandomNumberGenerator, asp: float, dense: bool) -> void:
	var w := asp * 1.05
	var band := func(y: float, th: float) -> void:
		var top := PackedVector2Array()
		var bot := PackedVector2Array()
		for i in 13:
			var x := lerpf(-w, w, float(i) / 12.0)
			var yy := y + 0.15 * pow(x / w, 2.0)
			top.append(Vector2(x, yy))
			bot.append(Vector2(x, yy + th))
		bot.reverse()
		top.append_array(bot)
		_fl(o, top, 1.0)
	var teeth := func(y: float, hgt: float, count: int, down: bool) -> void:
		for i in count:
			var x0 := lerpf(-w, w, float(i) / count)
			var x1 := lerpf(-w, w, float(i + 1) / count)
			var yy := y + 0.15 * pow((x0 + x1) * 0.5 / w, 2.0)
			if down:
				_fl(o, PackedVector2Array([Vector2(x0, yy), Vector2(x1, yy), Vector2((x0 + x1) * 0.5, yy + hgt)]), 1.0)
			else:
				_fl(o, PackedVector2Array([Vector2(x0, yy + hgt), Vector2((x0 + x1) * 0.5, yy), Vector2(x1, yy + hgt)]), 1.0)
	band.call(-0.78, 0.12)
	teeth.call(-0.66, 0.22, 9, true)
	band.call(-0.38, 0.05)
	for i in 6:
		var x := lerpf(-w * 0.85, w * 0.85, float(i) / 5.0)
		var y := -0.12 + 0.15 * pow(x / w, 2.0)
		_fl(o, PackedVector2Array([Vector2(x, y), Vector2(x + 0.12, y + 0.14), Vector2(x, y + 0.28), Vector2(x - 0.12, y + 0.14)]), 1.0 if i % 2 == 0 else 0.0)
		_st(o, _closed(PackedVector2Array([Vector2(x, y), Vector2(x + 0.12, y + 0.14), Vector2(x, y + 0.28), Vector2(x - 0.12, y + 0.14)])), 0.025, false)
	band.call(0.22, 0.05)
	teeth.call(0.3, 0.2, 7, false)
	band.call(0.52, 0.1)
	if dense:
		for i in 4:
			var x := lerpf(-w * 0.75, w * 0.75, float(i) / 3.0)
			var y := 0.7 + 0.15 * pow(x / w, 2.0)
			var hook := _spline(PackedVector2Array([Vector2(x - 0.2, y), Vector2(x + 0.05, y + 0.08), Vector2(x + 0.18, y + 0.25), Vector2(x + 0.02, y + 0.3),
				Vector2(x + 0.05, y + 0.18), Vector2(x - 0.12, y + 0.08)]), 3, true)
			_fl(o, hook, 1.0)
		teeth.call(-1.0, 0.16, 11, true)


static func _mandala(o: Array, r: RandomNumberGenerator) -> void:
	_st(o, _closed(_ellipse(Vector2.ZERO, Vector2(0.95, 0.95), 40)), 0.02, false)
	_st(o, _closed(_ellipse(Vector2.ZERO, Vector2(0.84, 0.84), 40)), 0.03, false)
	var n: int = [10, 12, 14][r.randi_range(0, 2)]
	for k in n:
		var a := TAU * k / n
		var d := Vector2(cos(a), sin(a))
		var nn := Vector2(-d.y, d.x)
		var pet := _spline(PackedVector2Array([d * 0.48 - nn * 0.13, d * 0.68 - nn * 0.1, d * 0.84, d * 0.68 + nn * 0.1, d * 0.48 + nn * 0.13]), 4)
		_st(o, pet, 0.025, false)
		_st(o, PackedVector2Array([d * 0.52, d * 0.72]), 0.014)
		_bl(o, d * 0.54, Vector2(0.06, 0.06), 0.4)
	for k in n * 2:
		var a := TAU * (k + 0.5) / (n * 2)
		_bl(o, Vector2(cos(a), sin(a)) * 0.9, Vector2(0.028, 0.028), 0.95)
	_st(o, _closed(_ellipse(Vector2.ZERO, Vector2(0.45, 0.45), 30)), 0.025, false)
	for k in 8:
		var a := TAU * k / 8.0
		var d := Vector2(cos(a), sin(a))
		var nn := Vector2(-d.y, d.x)
		_fl(o, _spline(PackedVector2Array([d * 0.12, d * 0.25 + nn * 0.09, d * 0.4, d * 0.25 - nn * 0.09]), 3, true), 0.55 if k % 2 == 0 else 0.9)
	_bl(o, Vector2.ZERO, Vector2(0.1, 0.1), 0.9)
	_bl(o, Vector2.ZERO, Vector2(0.5, 0.5), 0.15)


static func _clock(o: Array, r: RandomNumberGenerator, c := Vector2.ZERO, s := 1.0) -> void:
	_st(o, _closed(_ellipse(c, Vector2(0.85, 0.85) * s, 36)), 0.05 * s, false)
	_st(o, _closed(_ellipse(c, Vector2(0.76, 0.76) * s, 36)), 0.018 * s, false)
	for k in 12:
		var a := TAU * k / 12.0
		var d := Vector2(cos(a), sin(a))
		var marks := 1 + (k % 3)
		for m in marks:
			var off := Vector2(-d.y, d.x) * (float(m) - (marks - 1) * 0.5) * 0.045 * s
			_st(o, PackedVector2Array([c + d * 0.58 * s + off, c + d * 0.7 * s + off]), 0.02 * s, false)
	var ha := r.randf() * TAU
	var ma := r.randf() * TAU
	_st(o, PackedVector2Array([c, c + Vector2(cos(ha), sin(ha)) * 0.32 * s]), 0.05 * s)
	_st(o, PackedVector2Array([c, c + Vector2(cos(ma), sin(ma)) * 0.52 * s]), 0.035 * s)
	_bl(o, c, Vector2(0.05, 0.05) * s, 1.0)
	_bl(o, c + Vector2(0.25, 0.3) * s, Vector2(0.5, 0.42) * s, 0.25)
	_bl(o, c + Vector2(-0.3, -0.3) * s, Vector2(0.3, 0.2) * s, 0.12)


static func _compass(o: Array, r: RandomNumberGenerator) -> void:
	_st(o, _closed(_ellipse(Vector2.ZERO, Vector2(0.62, 0.62), 32)), 0.03, false)
	for k in 8:
		var a := -PI * 0.5 + TAU * k / 8.0
		var d := Vector2(cos(a), sin(a))
		var nn := Vector2(-d.y, d.x)
		var ln := 0.95 if k % 2 == 0 else 0.55
		var tip := d * ln
		_st(o, _closed(PackedVector2Array([nn * 0.1, tip, -nn * 0.1])), 0.022, false)
		_fl(o, PackedVector2Array([Vector2.ZERO, tip, nn * 0.1]), 0.95)
	for k in 32:
		var a := TAU * k / 32.0
		var d := Vector2(cos(a), sin(a))
		_st(o, PackedVector2Array([d * 0.62, d * (0.68 if k % 4 == 0 else 0.65)]), 0.015, false)
	_bl(o, Vector2.ZERO, Vector2(0.7, 0.7), 0.12)


static func _swallow(o: Array, r: RandomNumberGenerator, face: float, colored: bool) -> void:
	var f := func(v: Vector2) -> Vector2:
		return Vector2(v.x * face, v.y)
	var body := PackedVector2Array()
	for v in [Vector2(0.78, -0.32), Vector2(0.55, -0.42), Vector2(0.38, -0.32), Vector2(0.0, -0.14), Vector2(-0.45, 0.0), Vector2(-0.85, -0.1),
			Vector2(-0.55, 0.1), Vector2(-0.88, 0.32), Vector2(-0.35, 0.18), Vector2(0.15, 0.14), Vector2(0.45, -0.18)]:
		body.append(f.call(v))
	var wing := PackedVector2Array()
	for v in [Vector2(0.18, -0.2), Vector2(-0.1, -0.6), Vector2(-0.38, -0.92), Vector2(-0.05, -0.82), Vector2(0.38, -0.3)]:
		wing.append(f.call(v))
	_fl(o, _spline(body, 3, true), 0.95, 4 if colored else 0)
	_fl(o, _spline(wing, 3, true), 1.0, 4 if colored else 0)
	if colored:
		_bl(o, f.call(Vector2(0.45, -0.2)), Vector2(0.1, 0.08), 0.8, 1)
	_st(o, _closed(_spline(body, 3, true)), 0.02, false)
	_st(o, _closed(_spline(wing, 3, true)), 0.02, false)
	_bl(o, f.call(Vector2(0.52, -0.33)), Vector2(0.03, 0.03), 1.0)


static func _star(o: Array, r: RandomNumberGenerator, colored: bool) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for k in 5:
		var a := -PI * 0.5 + TAU * k / 5.0
		outer.append(Vector2(cos(a), sin(a)) * 0.92)
		inner.append(Vector2(cos(a + PI / 5.0), sin(a + PI / 5.0)) * 0.38)
	var star := PackedVector2Array()
	for k in 5:
		star.append(outer[k])
		star.append(inner[k])
		_fl(o, PackedVector2Array([Vector2.ZERO, outer[k], inner[k]]), 0.95, 1 if colored else 0)
	_st(o, _closed(star), 0.035, false)
	for k in 5:
		_st(o, PackedVector2Array([Vector2.ZERO, outer[k]]), 0.015, false)


static func _cross(o: Array, r: RandomNumberGenerator, rays: bool, c := Vector2.ZERO, s := 1.0) -> void:
	var w := 0.13
	var pts := PackedVector2Array([Vector2(-w, -0.95), Vector2(w, -0.95), Vector2(w, -0.52), Vector2(0.55, -0.52), Vector2(0.55, -0.28), Vector2(w, -0.28),
		Vector2(w, 0.95), Vector2(-w, 0.95), Vector2(-w, -0.28), Vector2(-0.55, -0.28), Vector2(-0.55, -0.52), Vector2(-w, -0.52)])
	for i in pts.size():
		pts[i] = c + pts[i] * s
	if rays:
		for k in 18:
			var a := TAU * k / 18.0
			var d := Vector2(cos(a), sin(a))
			_st(o, PackedVector2Array([c + Vector2(0, -0.4) * s + d * 0.62 * s, c + Vector2(0, -0.4) * s + d * (0.82 + 0.12 * (k % 2)) * s]), 0.012 * s)
	_st(o, _closed(pts), 0.04 * s, false)
	_bl(o, c + Vector2(0.05, 0.25) * s, Vector2(0.07, 0.55) * s, 0.45)
	_bl(o, c + Vector2(0.22, -0.4) * s, Vector2(0.25, 0.07) * s, 0.4)
	if rays and r.randf() < 0.5:
		_fl(o, pts, 0.85)


static func _waves(o: Array, r: RandomNumberGenerator, asp: float) -> void:
	# Espuma em negativo acima da crista. Ondas menores acompanham o mesmo fluxo.
	var w := minf(1.0, asp)
	var flip := 1.0 if r.randf() < 0.5 else -1.0
	for row in 3:
		var y := -0.68 + row * 0.65
		var side := w * flip * (-1.0 if row == 1 else 1.0)
		var c := Vector2(side*0.13, y)
		var crest := _spline([Vector2(-side, y+0.26),Vector2(-side*0.76,y-0.12),
			c+Vector2(-side*0.16,-0.33),c+Vector2(side*0.43,-0.21),c+Vector2(side*0.29,0.016),
			c+Vector2(side*0.08,-0.066),c+Vector2(side*0.19,-0.13)], 5)
		_st(o,crest,0.053)
		for j in 3:
			var spray := c + Vector2(side * (0.39 - j * 0.27),-0.19 + 0.024*j)
			_st(o, _arc_pts(spray,Vector2(side*0.31,0.17),PI,TAU+1.31,10),0.06,true,true)
		for j in 5:
			var mid := c + Vector2(side*(-0.59+j*0.28),0.27)
			_st(o, _arc_pts(mid, Vector2(side*0.19,0.099),PI,TAU,9),0.022,false)
			_bl(o,mid,Vector2(absf(side)*0.17,0.12),0.46)
		_bl(o,c+Vector2(-side*0.42,-0.07), Vector2(w*0.54,0.3),0.73)
		for j in 4:
			var offset := 0.069*j
			var flow := _spline([Vector2(-side,y+0.37+offset),Vector2(-side*0.7,y+0.26+offset*0.58),
				c+Vector2(-side*0.42,-0.1+offset),c+Vector2(side*0.04,0.08+offset),
				Vector2(side*0.69,y+0.021+offset),Vector2(side,y-0.07+offset)], 4)
			_st(o,flow,0.043 if j%2 else 0.029,true,true)
		for j in 5:
			var dot := c + Vector2(side*r.randf_range(0.48,0.89), r.randf_range(-0.32,-0.082))
			_bl(o,dot, Vector2.ONE*r.randf_range(0.038,0.092),0.84)


static func _barbed(o: Array, r: RandomNumberGenerator, asp: float) -> void:
	var y0 := 0.55
	for ph: float in [0.0, PI]:
		var line := PackedVector2Array()
		for i in 40:
			var x := lerpf(-asp, asp, float(i) / 39.0)
			line.append(Vector2(x, y0 + 0.1 * pow(x / asp, 2.0) + 0.07 * sin(x * 9.0 + ph)))
		_st(o, line, 0.035, false)
	var x := -asp * 0.85
	while x < asp * 0.85:
		var c := Vector2(x, y0 + 0.1 * pow(x / asp, 2.0))
		_st(o, PackedVector2Array([c + Vector2(-0.07, -0.1), c + Vector2(0.07, 0.1)]), 0.025, false)
		_st(o, PackedVector2Array([c + Vector2(0.07, -0.1), c + Vector2(-0.07, 0.1)]), 0.025, false)
		x += 0.35


static func _heart(o: Array, r: RandomNumberGenerator, colored: bool, c := Vector2(0, 0.1), s := 1.0) -> void:
	var h := PackedVector2Array()
	for i in 40:
		var t := TAU * i / 40.0
		var v := Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) / 17.0
		h.append(c + v * 0.75 * s)
	if colored:
		_fl(o, h, 0.6, 1)
	_st(o, _closed(h), 0.045 * s, false)
	_bl(o, c + Vector2(0.2, 0.2) * s, Vector2(0.3, 0.3) * s, 0.35)
	for k in 3:
		var x := (-0.2 + 0.2 * k) * s
		_st(o, _spline(PackedVector2Array([c + Vector2(x, -0.42 * s), c + Vector2(x + 0.08 * s, -0.62 * s), c + Vector2(x - 0.04 * s, -0.82 * s), c + Vector2(x + 0.03 * s, -0.98 * s)])), 0.04 * s)


static func _crown(o: Array, r: RandomNumberGenerator) -> void:
	var pts := PackedVector2Array([Vector2(-0.8, 0.45), Vector2(-0.9, -0.35), Vector2(-0.45, 0.05), Vector2(0, -0.6), Vector2(0.45, 0.05), Vector2(0.9, -0.35), Vector2(0.8, 0.45)])
	_st(o, _closed(pts), 0.045, false)
	_fl(o, PackedVector2Array([Vector2(-0.8, 0.3), Vector2(0.8, 0.3), Vector2(0.8, 0.6), Vector2(-0.8, 0.6)]), 0.9)
	for p in [Vector2(-0.9, -0.45), Vector2(0, -0.72), Vector2(0.9, -0.45)]:
		_bl(o, p, Vector2(0.07, 0.07), 1.0)
	_bl(o, Vector2(0.2, 0.0), Vector2(0.3, 0.2), 0.3)


static func _leaves(o: Array, r: RandomNumberGenerator) -> void:
	var stem := _spline(PackedVector2Array([Vector2(0, 0.95), Vector2(0.15, 0.3), Vector2(-0.1, -0.3), Vector2(0.05, -0.95)]), 6)
	_st(o, stem, 0.03)
	for i in 6:
		var q := stem[3 + i * 3]
		var sg := 1.0 if i % 2 == 0 else -1.0
		var tip := q + Vector2(sg * 0.42, -0.22)
		var nn := Vector2(0.1, sg * 0.2).normalized() * 0.08
		_fl(o, _spline(PackedVector2Array([q, (q + tip) * 0.5 + nn, tip, (q + tip) * 0.5 - nn]), 3, true), 0.85)


static func _roman(o: Array, r: RandomNumberGenerator, asp: float) -> void:
	var glyphs := "XIIVMDIXVII"
	var n := r.randi_range(6, 10)
	var cw := minf(2.0 * asp * 0.9 / (n + 2), 0.9)
	var x := -cw * (n + 2) * 0.5
	var hgt := minf(0.85, cw * 1.6)
	for i in n:
		if i == 2 or i == 5:
			_bl(o, Vector2(x + cw * 0.3, hgt * 0.5), Vector2(0.04, 0.04), 1.0)
			x += cw * 0.7
		var g := glyphs[r.randi_range(0, glyphs.length() - 1)]
		var t := -hgt
		var b := hgt
		match g:
			"I":
				_st(o, PackedVector2Array([Vector2(x + cw * 0.3, t), Vector2(x + cw * 0.3, b)]), 0.14 * cw, false)
				x += cw * 0.6
			"V":
				_st(o, PackedVector2Array([Vector2(x, t), Vector2(x + cw * 0.4, b), Vector2(x + cw * 0.8, t)]), 0.12 * cw, false)
				x += cw * 1.0
			"X":
				_st(o, PackedVector2Array([Vector2(x, t), Vector2(x + cw * 0.8, b)]), 0.12 * cw, false)
				_st(o, PackedVector2Array([Vector2(x + cw * 0.8, t), Vector2(x, b)]), 0.12 * cw, false)
				x += cw * 1.0
			_:
				_st(o, PackedVector2Array([Vector2(x, b), Vector2(x, t), Vector2(x + cw * 0.45, b * 0.4), Vector2(x + cw * 0.9, t), Vector2(x + cw * 0.9, b)]), 0.12 * cw, false)
				x += cw * 1.2


static func _rosary(o: Array, r: RandomNumberGenerator) -> void:
	var path := _spline(PackedVector2Array([Vector2(-0.55, -0.95), Vector2(-0.35, -0.1), Vector2(0, 0.35), Vector2(0.35, -0.1), Vector2(0.55, -0.95)]), 8)
	for i in range(0, path.size(), 2):
		_st(o, _closed(_ellipse(path[i], Vector2(0.05, 0.05), 8)), 0.022, false)
		_bl(o, path[i] + Vector2(0.015, 0.015), Vector2(0.035, 0.035), 0.4)
	_st(o, PackedVector2Array([Vector2(0, 0.35), Vector2(0, 0.5)]), 0.02, false)
	_cross(o, r, false, Vector2(0, 0.78), 0.28)


# --- 1.60: motivos novos de estúdio ---------------------------------------------------------------

## Adaga tradicional: lâmina com fio e canal, guarda curva, cabo enrolado e pomo.
static func _dagger(o: Array, r: RandomNumberGenerator) -> void:
	var blade := PackedVector2Array([Vector2(0, 0.96), Vector2(-0.13, 0.1), Vector2(-0.12, -0.3), Vector2(0.12, -0.3), Vector2(0.13, 0.1)])
	_fl(o, PackedVector2Array([Vector2(0, 0.96), Vector2(0.13, 0.1), Vector2(0.12, -0.3), Vector2(0, -0.3)]), 0.55)
	_st(o, _closed(blade), 0.035, false)
	_st(o, PackedVector2Array([Vector2(0, -0.28), Vector2(0, 0.86)]), 0.014)
	var guard := _spline(PackedVector2Array([Vector2(-0.46, -0.22), Vector2(-0.3, -0.34), Vector2(0, -0.31), Vector2(0.3, -0.34), Vector2(0.46, -0.22)]), 5)
	_st(o, guard, 0.06, true)
	_bl(o, Vector2(-0.46, -0.22), Vector2(0.06, 0.06), 0.9)
	_bl(o, Vector2(0.46, -0.22), Vector2(0.06, 0.06), 0.9)
	_st(o, _closed(PackedVector2Array([Vector2(-0.075, -0.36), Vector2(0.075, -0.36), Vector2(0.065, -0.78), Vector2(-0.065, -0.78)])), 0.03, false)
	for k in 5:
		var y := -0.42 - 0.075 * k
		_st(o, PackedVector2Array([Vector2(-0.07, y), Vector2(0.07, y - 0.045)]), 0.02, false)
	_st(o, _ellipse(Vector2(0, -0.87), Vector2(0.1, 0.09), 14), 0.035, false)
	_bl(o, Vector2(0.02, -0.86), Vector2(0.05, 0.045), 0.7)
	if r.randf() < 0.6:
		# Gotas na ponta ou uma faixa cruzando a lâmina.
		for k in 2:
			_bl(o, Vector2(0.05 - 0.1 * k, 1.0 + 0.06 * k) * Vector2(1, 0.98), Vector2(0.03, 0.05), 0.8)
	else:
		var band := _spline(PackedVector2Array([Vector2(-0.7, 0.25), Vector2(-0.3, 0.02), Vector2(0.3, 0.3), Vector2(0.7, 0.08)]), 6)
		_st(o, band, 0.03, true)
		var band2 := PackedVector2Array()
		for q in band:
			band2.append(q + Vector2(0, 0.17))
		_st(o, band2, 0.03, true)


## Âncora de marinheiro com corda.
static func _anchor(o: Array, r: RandomNumberGenerator) -> void:
	_st(o, _ellipse(Vector2(0, -0.78), Vector2(0.14, 0.14), 16), 0.04, false)
	_st(o, PackedVector2Array([Vector2(-0.055, -0.64), Vector2(-0.055, 0.7)]), 0.035, false)
	_st(o, PackedVector2Array([Vector2(0.055, -0.64), Vector2(0.055, 0.7)]), 0.035, false)
	_bl(o, Vector2(0.03, 0.0), Vector2(0.035, 0.6), 0.5)
	_st(o, _closed(PackedVector2Array([Vector2(-0.42, -0.5), Vector2(0.42, -0.5), Vector2(0.42, -0.4), Vector2(-0.42, -0.4)])), 0.03, false)
	for sx: float in [-1.0, 1.0]:
		var arm := _spline(PackedVector2Array([Vector2(0, 0.86), Vector2(sx * 0.4, 0.78), Vector2(sx * 0.68, 0.45), Vector2(sx * 0.7, 0.2)]), 6)
		_st(o, arm, 0.075, false)
		_fl(o, PackedVector2Array([Vector2(sx * 0.86, 0.3), Vector2(sx * 0.7, 0.05), Vector2(sx * 0.52, 0.32)]), 0.95)
	# Corda: um S em volta da haste.
	var rope := PackedVector2Array()
	for i in 40:
		var t := float(i) / 39.0
		rope.append(Vector2(sin(t * TAU * 1.5 + r.randf() * 0.05) * 0.3, lerpf(-0.6, 0.62, t)))
	_st(o, rope, 0.028, true)


## Cobra enrolada em S, com escamas no dorso, cabeça de lado e língua.
static func _snake(o: Array, r: RandomNumberGenerator) -> void:
	var flip := -1.0 if r.randf() < 0.5 else 1.0
	var spine := _spline(PackedVector2Array([Vector2(0.1 * flip, -0.72), Vector2(0.62 * flip, -0.5), Vector2(0.3 * flip, -0.1), Vector2(-0.55 * flip, -0.12),
		Vector2(-0.66 * flip, 0.32), Vector2(0.0, 0.42), Vector2(0.6 * flip, 0.5), Vector2(0.45 * flip, 0.86), Vector2(-0.1 * flip, 0.92)]), 8)
	var n := spine.size()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n:
		var t := float(i) / float(n - 1)
		var d := (spine[mini(i + 1, n - 1)] - spine[maxi(i - 1, 0)]).normalized()
		var nn := Vector2(-d.y, d.x)
		var w := 0.105 * lerpf(1.0, 0.12, pow(t, 2.2)) * lerpf(0.75, 1.0, smoothstep(0.0, 0.08, t))
		left.append(spine[i] + nn * w)
		right.append(spine[i] - nn * w)
		if i % 3 == 1 and t < 0.92:
			# Escamas: losangos no dorso e a barriga riscada.
			_fl(o,[spine[i]-d*w*0.7,spine[i]+nn*w*0.65,spine[i]+d*w*0.62,spine[i]-nn*w*0.65],0.73)
			_bl(o,spine[i]+nn*w*0.56,Vector2.ONE*w*1.38,0.76)
			_st(o, PackedVector2Array([spine[i] + nn * w * 0.9, spine[i] + d * w * 0.8, spine[i] - nn * w * 0.9]), 0.012, false)
	_st(o, left, 0.03, false)
	_st(o, right, 0.03, false)
	var body := left.duplicate()
	for i in n:
		body.append(right[n - 1 - i])
	_fl(o, body, 0.3)
	# Cabeça em losango, olho e língua bifurcada.
	var h := spine[0]
	var hd := (spine[0] - spine[2]).normalized()
	var hn := Vector2(-hd.y, hd.x)
	var head := PackedVector2Array([h - hd * 0.04 + hn * 0.1, h + hd * 0.1 + hn * 0.16, h + hd * 0.34, h + hd * 0.1 - hn * 0.16, h - hd * 0.04 - hn * 0.1])
	_fl(o, head, 0.75)
	_st(o, _closed(head), 0.03, false)
	_bl(o, h + hd * 0.14 + hn * 0.07, Vector2(0.025, 0.025), 1.0)
	_st(o, PackedVector2Array([h + hd * 0.34, h + hd * 0.48, h + hd * 0.58 + hn * 0.06]), 0.014, false)
	_st(o, PackedVector2Array([h + hd * 0.48, h + hd * 0.58 - hn * 0.06]), 0.014, false)


## Sol de traço fino: disco, raios retos e ondulados alternados.
static func _sun(o: Array, r: RandomNumberGenerator) -> void:
	var rays := 12 + 4 * r.randi_range(0, 1)
	_st(o, _ellipse(Vector2.ZERO, Vector2(0.36, 0.36), 28), 0.04, false)
	_st(o, _ellipse(Vector2.ZERO, Vector2(0.28, 0.28), 24), 0.014, false)
	for k in rays:
		var a := TAU * k / float(rays)
		var d := Vector2(cos(a), sin(a))
		var nn := Vector2(-d.y, d.x)
		if k % 2 == 0:
			_fl(o, PackedVector2Array([d * 0.43 + nn * 0.075, d * 0.95, d * 0.43 - nn * 0.075]), 0.9)
		else:
			var wav := PackedVector2Array()
			for i in 9:
				var t := float(i) / 8.0
				wav.append(d * lerpf(0.44, 0.8, t) + nn * sin(t * TAU) * 0.05 * (1.0 - t * 0.5))
			_st(o, wav, 0.03, true)
	# Rosto simples dentro do disco, como nas gravuras antigas.
	if r.randf() < 0.5:
		_st(o, _arc_pts(Vector2(-0.11, -0.06), Vector2(0.07, 0.045), PI, TAU, 8), 0.018, false)
		_st(o, _arc_pts(Vector2(0.11, -0.06), Vector2(0.07, 0.045), PI, TAU, 8), 0.018, false)
		_st(o, _arc_pts(Vector2(0, 0.08), Vector2(0.11, 0.07), 0.15, PI - 0.15, 8), 0.018, false)
	else:
		_bl(o, Vector2(0.05, 0.05), Vector2(0.2, 0.2), 0.45)


## Geométrica: triângulos encaixados, círculo, linhas de prumo e pontilhado.
static func _geo(o: Array, r: RandomNumberGenerator) -> void:
	var kind := r.randi_range(0, 2)
	var tri := func(c: Vector2, rad: float, up: bool) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for k in 3:
			var a := (-PI * 0.5 if up else PI * 0.5) + TAU * k / 3.0
			pts.append(c + Vector2(cos(a), sin(a)) * rad)
		return pts
	_st(o, _closed(tri.call(Vector2(0, 0.08), 0.8, true)), 0.035, false)
	if kind != 1:
		# Losango fino por trás do triângulo.
		_st(o, _closed(PackedVector2Array([Vector2(0, -0.6), Vector2(0.56, 0.05), Vector2(0, 0.7), Vector2(-0.56, 0.05)])), 0.02, false)
	_st(o, _ellipse(Vector2.ZERO, Vector2(0.4, 0.4), 28), 0.028, false)
	if kind == 0:
		_fl(o, tri.call(Vector2(0, 0.02), 0.26, true), 0.9)
	elif kind == 1:
		# Montanha dentro do círculo, metade cheia.
		_fl(o, PackedVector2Array([Vector2(-0.34, 0.2), Vector2(-0.08, -0.22), Vector2(0.06, 0.0), Vector2(0.18, -0.12), Vector2(0.34, 0.2)]), 0.85)
		_st(o, _arc_pts(Vector2(0.14, -0.2), Vector2(0.07, 0.07), 0.0, TAU, 12), 0.016, false)
	else:
		for k in 6:
			var a := TAU * k / 6.0
			_st(o, PackedVector2Array([Vector2.ZERO, Vector2(cos(a), sin(a)) * 0.4]), 0.014, false)
		_st(o, _ellipse(Vector2.ZERO, Vector2(0.2, 0.2), 6), 0.018, false)
	_st(o, PackedVector2Array([Vector2(0, -0.98), Vector2(0, -0.76)]), 0.02)
	_st(o, PackedVector2Array([Vector2(0, 0.56), Vector2(0, 1.0)]), 0.02)
	for k in 5:
		_bl(o, Vector2(0, 0.62 + 0.09 * k) + Vector2(0.12, 0), Vector2(0.014, 0.014), 0.9)
		_bl(o, Vector2(0, 0.62 + 0.09 * k) - Vector2(0.12, 0), Vector2(0.014, 0.014), 0.9)


## Teia de aranha (clássica de cotovelo e ombro).
static func _web(o: Array, r: RandomNumberGenerator) -> void:
	var spokes := 9
	var rot := r.randf() * 0.4
	var ends: Array = []
	for k in spokes:
		var a := rot + TAU * k / float(spokes)
		var d := Vector2(cos(a), sin(a))
		ends.append(d)
		_st(o, PackedVector2Array([d * 0.05, d * 0.96]), 0.02, false)
	for ring in 5:
		var rad := 0.2 + 0.17 * ring
		for k in spokes:
			var a0: Vector2 = ends[k]
			var a1: Vector2 = ends[(k + 1) % spokes]
			# O fio cede para o centro entre dois raios.
			var mid := (a0 + a1).normalized() * rad * 0.8
			_st(o, _spline(PackedVector2Array([a0 * rad, mid, a1 * rad]), 4), 0.016, false)
	_bl(o, Vector2.ZERO, Vector2(0.06, 0.06), 0.9)


## Motivos de estúdio. Silhueta e espaços negativos legíveis também em escala de luta.
static func _studio(o: Array, m: String, r: RandomNumberGenerator, asp: float) -> void:
	var phase := r.randf_range(-0.12, 0.12)
	match m:
		"owl", "panther":
			_wildcat_or_owl(o, m == "owl")
		"crane":
			var head := Vector2(-0.57, -0.32)
			var heart := Vector2(-0.12, 0.18)
			var tail := Vector2(0.94, -0.44)
			var hinge := Vector2(0.41, 0.28)
			for fold: Array in [
				[Vector2(-0.97,-0.18), head, Vector2(-0.71,-0.10)],
				[head, Vector2(-0.66, -0.11), Vector2(-0.44, 0.41), heart],
				[Vector2(-0.41, 0.32), Vector2(0.12,-0.97), Vector2(0.29,0.02)],
				[heart, Vector2(0.78,-0.82), Vector2(0.32,0.14)],
				[Vector2(0.08,0.24), tail, hinge], [Vector2(-0.44,0.41), heart, hinge, Vector2(0.04,0.54)],
				[heart, Vector2(0.32,0.14), Vector2(-0.34,0.94)]]:
				var tri := PackedVector2Array(fold)
				_fl(o, tri, r.randf_range(0.19, 0.64), 1)
				_st(o, _closed(tri), 0.05, false)
			_st(o, [Vector2(0.32,0.14), Vector2(-0.09,0.48), Vector2(-0.34,0.91)],0.035)
		"sakura", "bamboo", "plume":
			_branch_art(o, m, phase)
		"moons":
			for i in 7:
				var x := (i - 3) * asp * 0.29
				var radius := minf(0.86, asp * 0.13)
				var center := Vector2(x, 0.21 * cos(i * PI / 3.0))
				_st(o, _closed(_ellipse(center, Vector2.ONE * radius)), 0.057, false)
				var disc := _arc_pts(center, Vector2.ONE * radius, -PI * 0.5, PI * 0.5)
				disc.append_array(_arc_pts(center, Vector2(cos(PI * i / 6.0), 1.0) * radius, PI * 0.5, -PI * 0.5))
				if i > 0:
					_fl(o, disc, 0.92)
		"eclipse":
			_fl(o, _ellipse(Vector2.ZERO, Vector2.ONE * 0.55, 28), 0.98)
			for i in 32:
				var along := Vector2.from_angle(PI * i / 16.0)
				var tip := 0.74 + 0.16 * float(i % 2) + 0.08 * cos(PI * i * 0.5)
				_st(o, [along*0.63, along * tip], 0.038, false, false, 0 if i % 2 == 0 else 3)
			_st(o, _arc_pts(Vector2.ZERO, Vector2.ONE * 0.595, 0.3, 3.7, 23), 0.062, true, true, 3)
		"pine", "sunburst":
			var radius := minf(asp * 0.63, 0.84)
			_fl(o, _ellipse(Vector2(0,-0.17), Vector2.ONE * radius * 0.76, 20), 0.88, 1 if m == "pine" else 3)
			if m == "pine":
				for i in 9:
					var h := r.randf_range(0.41, 1.48)
					var x := (i - 4) * asp * 0.211
					for j in 4:
						var reach := (1.0 + j * 0.31) * asp * 0.069
						var base := Vector2(x, 0.88 - h * (0.56 - j * 0.18))
						_fl(o, [base - Vector2(0.0,h * 0.48), base + Vector2(reach,0), base - Vector2(reach,0)])
			else:
				for i in 15:
					var angle := PI * (i + 0.5) / 15.0
					var ray := Vector2(asp * cos(angle), -sin(angle))
					var start := Vector2(0,0.2)
					_st(o, [start + ray * 0.35, start + ray * 0.93], 0.094, false)
				for i in 4:
					var line := PackedVector2Array()
					for j in 13:
						line.append(Vector2((j - 6) * asp * 0.16, 0.26 + i * 0.18 + sin(j + i) * 0.087))
					_st(o, _spline(line, 2), 0.079)
		"honeycomb":
			var width := minf(0.36, asp * 0.58)
			for j in 5:
				for i in 3:
					var center := Vector2((i - 1.25 + (j % 2) * 0.5) * width * 1.73, (j - 2) * 0.4)
					var cell := _ellipse(center, Vector2.ONE * 0.241, 6, PI / 6.0)
					for k in cell.size():
						cell[k].x = center.x + (cell[k].x - center.x) * width / 0.267
					_st(o, _closed(cell), 0.04, false)
					if (i + 2 * j) % 4 == 2:
						_fl(o, cell, 0.64)
		"tide":
			for i in 5:
				var y := i * 0.37 - 0.72
				for j in 3:
					var d := Vector2(asp * (j - 1) * 0.64, y + 0.09 * cos(j * PI))
					var a := _arc_pts(d, Vector2(asp * 0.33, 0.25), -PI, 0.0, 9)
					_st(o, a, 0.061, false)
					_st(o, _arc_pts(d, Vector2(asp * 0.18, 0.13), -PI, 0.0, 7), 0.036, false, false, 4)
		"koi":
			var spine := _spline([Vector2(-0.26,-0.52), Vector2(-0.02,-0.31), Vector2(0.24,0.08), Vector2(0.18,0.31), Vector2(-0.12,0.62)])
			_fl(o, _spline([Vector2(-0.12,0.53), Vector2(-0.61,0.62), Vector2(-0.71,0.98), Vector2(-0.19,0.74), Vector2(0.18,1), Vector2(0.12,0.73)], 4, true))
			for sx: float in [-1.0,1.0]:
				var p := spine[7]
				_fl(o, [p, p+Vector2(sx*0.66,-0.15), p+Vector2(sx*0.55,0.18), p+Vector2(sx*0.22,0.44)], 0.86, 1)
				var edge := PackedVector2Array()
				for i in spine.size():
					var t := float(i) / (spine.size()-1)
					edge.append(spine[i]+Vector2(sx*(0.34-0.28*t*t),0))
				_st(o, edge, 0.075, false)
			for k in 7:
				var p := spine[k*3]
				var rad := Vector2(0.29-0.028*k,0.17)
				_bl(o,p+Vector2(0,0.07),rad,0.45,1 if k%2 else 0)
				_st(o,_arc_pts(p,rad,0,PI,9),0.052,false,true)
				for j in 2:
					_st(o,_arc_pts(p + Vector2(rad.x*(j-0.5),0.024),rad*0.45,0,PI,6),0.027,false)
			_fl(o, _ellipse(spine[0], Vector2(0.35,0.36)), 0.72, 1)
			_st(o, _closed(_ellipse(spine[0], Vector2(0.35,0.36))), 0.076, false)
			for sx: float in [-1.0,1.0]:
				_fl(o, _ellipse(spine[0]+Vector2(0.215*sx,-0.1),Vector2(0.065,0.08)))
				_st(o, _spline([Vector2(-0.24,-0.83),Vector2(-0.29+sx*0.36,-0.98),Vector2(-0.15+sx*0.6,-0.66)]),0.044)
		"lotus", "peony":
			var radial := m == "peony"
			for row in 3:
				var n := 9-row if radial else 7-2*row
				var length := 0.96-row*0.25
				for j in n:
					var a := (TAU*j/n+phase+row*0.36) if radial else lerpf(-1.78,1.78,float(j)/(n-1)) + phase
					var p := Vector2.ZERO if radial else Vector2(0,0.43-row*0.075)
					var d := Vector2.UP.rotated(a)*length
					var w := d.orthogonal()*(0.38 if radial else 0.32)
					var petal := _spline([p,p+d*0.58+w,p+d,p+d*0.58-w],4,true)
					_fl(o,petal,0.48 if radial else 0.39,1 if radial else 4)
					_st(o,_closed(petal),0.049,true,true)
					_bl(o, p+d*0.59, Vector2.ONE * length * 0.21, 0.58)
					_st(o,_spline([p+d*0.21,p+d*0.48+w*0.59,p+d*0.84],3),0.048)
					_st(o,_spline([p+d*0.21,p+d*0.39-w*0.41,p+d*0.62],3),0.027)
			if not radial:
				for k in 3:
					_st(o,_arc_pts(Vector2(0,0.39+k*0.15),Vector2(0.95-k*0.22,0.17),0,PI),0.073)
			else:
				_fl(o,_ellipse(Vector2.ZERO,Vector2(0.13,0.13)))
		"wolf", "moth":
			for s: float in [-1.0,1.0]:
				if m == "wolf":
					var ear := _spline([Vector2(s*0.15,-0.57),Vector2(s*0.49,-0.57),Vector2(s*0.86,-0.98),
						Vector2(s*0.83,-0.46),Vector2(s*0.71,-0.09),Vector2(s*0.4,-0.28)], 4, true)
					_fl(o, ear, 0.48)
					_st(o, ear, 0.061, false)
					_fl(o, [Vector2(s*0.53,-0.49), Vector2(s*0.79,-0.83), Vector2(s*0.72,-0.29)], 0.68)
					_bl(o, Vector2(s*0.25,-0.32), Vector2(0.36,0.49), 0.67)
					_bl(o, Vector2(s*0.6,0.17), Vector2(0.29,0.43), 0.72)
					# Pelagem em mechas. A pele clara aparece entre a sobrancelha e o olho.
					for j in 7:
						var b := Vector2(s*(0.36+0.16*sin(j*0.54)), -0.41+j*0.16)
						var tip := b + Vector2(s*(0.46-j*0.025),0.11+0.051*j)
						var tuft := _spline([b,b+Vector2(s*0.21,-0.04),tip,b+Vector2(s*0.18,0.16)], 3, true)
						_fl(o,tuft,0.52+j*0.055)
						_st(o,[b+Vector2(0,0.09),tip+Vector2(s*0.035,0.1)],0.034,false)
					for j in 5:
						var b := Vector2(s*(0.018+0.068*j),-0.19+j*0.025)
						_st(o,_spline([b,b+Vector2(-0.054*s,-0.2),b+Vector2(s*0.11,-0.39)],3),0.087-j*0.011)
					_st(o,_spline([Vector2(s*0.042,0.12), Vector2(s*0.19,-0.09), Vector2(s*0.62,-0.18)]),0.081)
					var eye := _spline([Vector2(s*0.14,0.079), Vector2(s*0.51,-0.043),Vector2(s*0.31,0.136)],4,true)
					_st(o,_closed(eye),0.041,false)
					_fl(o,_ellipse(Vector2(s*0.31,0.068),Vector2(0.055,0.075),9))
					_st(o,_spline([Vector2(s*0.48,0.1),Vector2(s*0.21,0.24),Vector2(s*0.15,0.46)]),0.068)
					_bl(o,Vector2(s*0.25,0.32),Vector2(0.16,0.25),0.41)
					_st(o,_spline([Vector2(s*0.28,0.41), Vector2(s*0.31,0.76),Vector2(0,0.96)]),0.066,false)
					_st(o,_spline([Vector2(0,0.66),Vector2(s*0.13,0.79),Vector2(s*0.28,0.71)]),0.046)
					for j in 3:
						var p := Vector2(s*0.21,0.54+0.051*j)
						_st(o, [p,p+Vector2(s*0.25,-0.085+j*0.063)],0.023,false)
				else:
					_st(o,_spline([Vector2(0,-0.28),Vector2(s*0.09,-0.67),Vector2(s*0.32,-0.98)]),0.06)
					for k in 2:
						var p := Vector2(0,-0.15+0.39*k)
						var v := Vector2(s*(0.98-0.27*k),-0.57+1.1*k+phase)
						var wing := _spline([p,p+v,p+v*0.76+Vector2(0,0.5-0.35*k),p+Vector2(0.16*s,0.22)],5,true)
						_fl(o,wing,0.73,4 if k else 1)
						_st(o,_closed(wing),0.08,false)
						_fl(o,_ellipse(p+v*0.61+Vector2(0,0.18-0.1*k),Vector2(0.115,0.13)))
			if m == "wolf":
				_fl(o,_spline([Vector2(-0.18,0.54),Vector2(0,0.48),Vector2(0.18,0.54),Vector2(0,0.71)],4,true))
			else:
				_fl(o,_ellipse(Vector2(0,0.07),Vector2(0.11,0.48)))
		"fern", "palm":
			var palm := m == "palm"
			var c := Vector2(phase,-0.46)
			_st(o,_spline([Vector2(-0.38,1),Vector2(0.02,0.39),c,Vector2(0.06,-0.93) if not palm else c]),0.105,true,true)
			for s: float in [-1.0,1.0]:
				for i in (4 if palm else 9):
					var p := c if palm else Vector2(0.04-i*0.014,-0.61+i*0.159)
					var d := Vector2(s*(0.53+phase),-0.36)*(0.55+0.52*sin(PI*i/9.0))
					if palm:
						d = Vector2(s*(0.48+0.44*sin(PI*i/4.0)),-0.49+i*0.38)
					_fl(o, _spline([p,p+d*0.46+Vector2(0,-0.18 if palm else -0.067),p+d,p+d*0.48+Vector2(0,0.07)],4,true),0.93,2 if i%3==1 else 0)
		"mountain":
			var w := minf(asp,4.0)
			_fl(o,_ellipse(Vector2(0.32*w,-0.43),Vector2(0.39,0.39)),0.94,1)
			for i in 3:
				var p := Vector2((i-1)*w*0.55,-0.82+absf(i-1)*0.39+phase)
				_fl(o,[Vector2(p.x-w*0.5,0.53),p,Vector2(p.x+w*0.52,0.53),p+Vector2(0.02,0.26),p+Vector2(-w*0.1,0.53)])
			for i in 4:
				var x := (0.96-0.18*i)*w
				_st(o,[Vector2(-x,0.59+0.1*i),Vector2(x,0.59+0.1*i)],0.06,false)
		"scales", "meander":
			var w := minf(4.0,asp)
			var n := maxi(2,roundi(w*3.0))
			var size := w / n
			for j in range(4 if m == "scales" else 3):
				for i in n:
					var p := Vector2(-w+(2*i+1)*size,-0.91+j*(0.45 if m == "scales" else 0.69))
					if m == "scales":
						for k in 2:
							_st(o,_arc_pts(p,Vector2(size,0.45)*(1.0-k*0.34),0,PI,10),0.068,false,false,k*4)
					else:
						var d := Vector2(size*0.88,0)
						_st(o,[p-d+Vector2(0,0.45),p-d,p+d,p+d+Vector2(0,0.43),p+Vector2(0,0.43),p+Vector2(0,0.22)],0.09,false)


## Duas máscaras de traço simétrico. Os vazios formam os olhos e o focinho.
static func _wildcat_or_owl(o: Array, owl: bool) -> void:
	for side: float in [-1.0, 1.0]:
		var eye := Vector2(side * 0.389, -0.118)
		var line := Vector2(side, 1.0)
		var lobe := _spline([Vector2(0.03,0.03), Vector2(0.28,-0.48), Vector2(0.87,-0.82),
			Vector2(0.81,-0.23),Vector2(0.86,0.10),Vector2(0.55,0.46), Vector2(0.18,0.75)], 4)
		for k in lobe.size():
			lobe[k] *= line
		_st(o, lobe, 0.097)
		_bl(o, eye, Vector2(0.482,0.47), 0.67)
		_fl(o, [line * Vector2(0.035,-0.165),line * Vector2(0.755,-0.62),line * Vector2(0.62,-0.315),
			line * Vector2(0.04,-0.025)], 0.94)
		if owl:
			_st(o, _arc_pts(eye, Vector2.ONE * 0.299, -0.24, 3.49, 16), 0.09)
			_fl(o, _ellipse(eye, Vector2.ONE * 0.188), 1.0, 3)
			_fl(o, _ellipse(eye, Vector2.ONE * 0.104), 1.0)
			for k in 4:
				var p := Vector2(0.23 + k * 0.099, 0.51 - k * 0.059) * line
				_st(o, [p - line * Vector2(0.09,0.14), p, p + line * Vector2(0.13,-0.22)], 0.077)
		else:
			_fl(o, _ellipse(eye, Vector2(0.16,0.076), 14, -side * 0.38), 1.0, 2)
			_fl(o, _ellipse(eye, Vector2(0.042,0.079), 12))
			_st(o, _spline([eye + line * Vector2(-0.21,0.07), eye + line * Vector2(-0.17,0.27), line*Vector2(0.18,0.39)]), 0.08)
			_st(o, _spline([Vector2(0,0.46),line*Vector2(0.27,0.56),line*Vector2(0.45,0.33)]), 0.079)
			for k in 3:
				var root := line * Vector2(0.23,0.34 + k * 0.054)
				_st(o, [root,root + line * Vector2(0.61, k * 0.072 - 0.14)], 0.032)
	_fl(o, [Vector2(-0.16,0.28), Vector2(0.16,0.28), Vector2(0,0.58 if owl else 0.475)])
	_st(o, [Vector2(-0.26,0.72), Vector2(0,0.88), Vector2(0.26,0.72)], 0.088)


static func _branch_art(o: Array, kind: String, phase: float) -> void:
	var axis := _spline([Vector2(-0.34,0.98), Vector2(-0.12,0.32), Vector2(0.25, -0.18), Vector2(0.31 + phase,-0.92)])
	_st(o, axis, 0.122 if kind == "bamboo" else 0.066)
	if kind == "sakura":
		for i in 4:
			var side := -1.0 if i % 2 else 1.0
			var p := axis[4 + i * 4]
			var center := p + Vector2(side * 0.33, -0.119)
			_st(o, [p, center], 0.055)
			_bl(o, center, Vector2.ONE * 0.327, 0.43, 1)
			for k in 5:
				var n := Vector2.from_angle(k * TAU / 5.0 + i)
				var petal := _ellipse(center + n * 0.155, Vector2(0.16,0.109), 11, n.angle())
				_fl(o, petal, 0.83, 1)
				_st(o, petal, 0.031)
			_fl(o, _ellipse(center, Vector2.ONE * 0.061, 8))
		return
	for i in range(3, 17, 1 if kind == "plume" else 4):
		var p := axis[i]
		for sign_x: float in [-1.0, 1.0]:
			var radius := sin(PI * (i - 2.0) / 16.0) * (0.48 if kind == "plume" else 0.56)
			var edge := p + Vector2(sign_x * radius, -0.35 + phase + sign_x * 0.091)
			if kind == "plume":
				_st(o, _spline([p, p.lerp(edge,0.62) + Vector2(0,0.052),edge],3), 0.077, true, true)
			else:
				var center := p.lerp(edge,0.54)
				_fl(o, [p,center-Vector2(0,0.089),edge,center+Vector2(0,0.081)], 0.95, 2)
				_st(o, [p, edge], 0.048)

## Contornos do desenho de estúdio em pares x,y. A lateral oposta usa o
## mesmo molde, com variação só nas marcas, nas penas e nos pelos.
static func _flash_curve(xy: Array, side := 1.0, loop := false) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		line.append(Vector2(float(xy[i]) * side, float(xy[i + 1])))
	var smooth := _spline(line, 3, loop)
	if loop:
		smooth.resize(smooth.size() - 1)
	return smooth


## A luz é pele reservada entre os traços de tinta. A reentrância aberta
## dispensa buraco no polígono e conserva o reflexo em qualquer tom.
static func _flash_pupil(o: Array, c: Vector2, radius: float) -> void:
	var ray := -2.27
	var p := _arc_pts(c, Vector2.ONE * radius, ray + 0.223, ray + TAU - 0.223, 18)
	var glint := c + Vector2.from_angle(ray) * radius * 0.73
	p.append_array(_arc_pts(glint, Vector2.ONE * radius * 0.288, ray - 1.18, ray - TAU + 1.18, 9))
	_fl(o, p)


## Tigre frontal. Faixas interrompidas nas têmporas e nos coxins
## dos bigodes deixam o olhar legível quando o desenho encolhe.
static func _flash_tiger(o: Array, r: RandomNumberGenerator, colored: bool) -> void:
	var ochre := 3 if colored else 0
	var stripe := r.randf_range(0.91, 1.08)
	_bl(o, Vector2(0.0, -0.46), Vector2(0.66, 0.39), 0.43, ochre)
	_bl(o, Vector2(0.0, 0.18), Vector2(0.228, 0.36), 0.5, ochre)
	_st(o, _flash_curve([-0.59,-0.63,-0.33,-0.79,0,-0.841,0.33,-0.79,0.59,-0.63]), 0.045)
	_fl(o, _flash_curve([-0.041,-0.82,0,-0.85,0.055,-0.784,0.015,-0.574,0.032,-0.475,0,-0.327,-0.039,-0.52], 1.0, true), 0.94)
	for s: float in [-1.0, 1.0]:
		var side := Vector2(s, 1.0)
		var ear := _flash_curve([0.432,-0.696,0.611,-0.878,0.827,-0.917,0.91,-0.766,0.877,-0.57,0.779,-0.434], s)
		_st(o, ear, 0.067)
		_fl(o, _flash_curve([0.525,-0.689,0.71,-0.827,0.822,-0.774,0.804,-0.577,0.767,-0.67,0.719,-0.619,0.731,-0.702,0.639,-0.656], s, true), 0.88)
		_st(o, _flash_curve([0.56,-0.655,0.747,-0.507,0.866,-0.258,0.895,0.012,0.807,0.331,0.57,0.599,0.415,0.683], s), 0.052, true, true)
		_bl(o, side * Vector2(0.663, -0.081), Vector2(0.219, 0.465), 0.58, ochre)
		_bl(o, side * Vector2(0.52, 0.385), Vector2(0.178, 0.27), 0.54)
		# A coroa abre para as têmporas com três faixas irregulares.
		for j in 3:
			var y := -0.765 + 0.142 * j
			var origin := side * Vector2(0.027 + 0.026 * j, y + 0.197)
			var reach := (0.27 + 0.117 * j) * stripe
			var edge := origin + side * Vector2(reach, -0.204 + 0.023 * j)
			var mid := origin.lerp(edge, 0.49) + Vector2(0.0, r.randf_range(-0.077, -0.043))
			_fl(o, [origin, mid, edge, mid + Vector2(0.0, 0.079 - 0.013 * j)], 0.98)
		# A linha escura do canto interno segue pelo flanco do nariz.
		_st(o, _flash_curve([0.127,0.279,0.159,0.043,0.222,-0.066,0.385,-0.149,0.573,-0.169,0.694,-0.275], s), 0.067)
		_st(o, _flash_curve([0.203,-0.075,0.348,0.019,0.494,-0.036,0.569,-0.167], s), 0.042)
		_st(o, _flash_curve([0.185,-0.151,0.335,-0.229,0.516,-0.238], s), 0.032)
		var eye := side * Vector2(0.377, -0.071)
		_fl(o, _ellipse(eye, Vector2(0.098, 0.079), 16, -s * 0.18), 0.82 if colored else 0.2, ochre)
		_flash_pupil(o, eye, 0.061)
		_st(o, _flash_curve([0.22,0.047,0.37,0.109,0.504,0.044,0.637,-0.101], s), 0.032)
		# Cada listra acompanha a direção do pelo, mudando de inclinação
		# ao cruzar o arco zigomático.
		for j in 4:
			var z := 0.25 * j
			var root := side * Vector2(0.814 + 0.068 * sin(PI * z * 2.0), -0.326 + 0.198 * j)
			var tip := side * Vector2(r.randf_range(0.433, 0.504) + 0.114 * absf(j - 1.75), root.y + 0.233 - 0.137 * z)
			var bend := root.lerp(tip, 0.43) - Vector2(0, 0.054)
			var offset := side * Vector2(0.031, 0.091)
			_fl(o, [root, bend, tip, bend + offset * 0.74, root + offset], 0.92)
			_st(o, _spline([root + offset, bend + offset, tip + Vector2(0.0, 0.034)], 3), 0.023)
		_st(o, _flash_curve([0,0.544,0.123,0.606,0.283,0.638,0.485,0.513,0.453,0.347,0.323,0.243], s), 0.044)
		_fl(o, _flash_curve([0.025,0.57,0.224,0.659,0.412,0.604,0.308,0.73,0.102,0.695], s, true), 0.85)
		for j in 3:
			var base := side * Vector2(0.199 + 0.023 * j, 0.38 + j * 0.06)
			_fl(o, _ellipse(base, Vector2(0.024, 0.016), 7))
			_st(o, _spline([base + side * Vector2(0.077, -0.006), side * Vector2(0.59, 0.37 + j * 0.093), side * Vector2(0.946 - 0.064 * j, 0.505 + 0.118 * j)], 4), 0.019)
		_st(o, _flash_curve([0.458,0.62,0.342,0.773,0.17,0.869,0.0,0.885], s), 0.051)
	_bl(o, Vector2(0, 0.75), Vector2(0.281, 0.134), 0.42)
	_fl(o, _flash_curve([-0.209,0.267,-0.117,0.248,0,0.273,0.115,0.248,0.209,0.267,0.171,0.351,0,0.475,-0.171,0.351], 1.0, true), 0.76, 1 if colored else 0)
	_st(o, _flash_curve([-0.212,0.276,-0.168,0.354,0,0.462,0.168,0.354,0.212,0.276]), 0.067)
	_st(o, [Vector2(0, 0.45), Vector2(0, 0.56)], 0.046, false)


## Olho de frente com arco supraciliar, dois planos da pálpebra e
## íris em negativo. Os cílios se abrem em leque no canto externo.
static func _flash_eye(o: Array, r: RandomNumberGenerator, colored: bool) -> void:
	var iris := (4 if r.randf() < 0.52 else 2) if colored else 0
	var c := Vector2(r.randf_range(-0.052, 0.052), 0.009)
	var upper := _flash_curve([-0.915,0.127,-0.709,-0.09,-0.427,-0.278,-0.068,-0.352,0.292,-0.303,0.617,-0.207,0.918,0.021])
	var lower := _flash_curve([-0.913,0.134,-0.771,0.188,-0.492,0.298,-0.073,0.366,0.318,0.302,0.66,0.142,0.923,0.019])
	_bl(o, Vector2(-0.24, -0.526), Vector2(0.577, 0.233), 0.57)
	_bl(o, Vector2(0.598, -0.272), Vector2(0.299, 0.232), 0.51)
	_bl(o, Vector2(-0.631, 0.246), Vector2(0.26, 0.19), 0.24)
	_bl(o, Vector2(0.141, 0.532), Vector2(0.656, 0.204), 0.41)
	_st(o, _flash_curve([-0.889,-0.369,-0.562,-0.584,-0.078,-0.717,0.368,-0.751,0.688,-0.689,0.94,-0.46]), 0.118)
	for j in 8:
		var start := Vector2(-0.842 + 0.143 * j, -0.295 - 0.393 * sin(0.237 * j))
		_st(o, _spline([start, start + Vector2(0.086, -0.129), start + Vector2(0.204, -0.17 + j * 0.011)], 3), 0.025)
	_st(o, _flash_curve([-0.81,0.014,-0.554,-0.266,-0.193,-0.476,0.195,-0.481,0.518,-0.402,0.854,-0.151]), 0.037)
	_st(o, _flash_curve([-0.634,0.306,-0.28,0.46,0.196,0.447,0.611,0.231]), 0.031)
	_st(o, _flash_curve([-0.821,0.256,-0.574,0.539,-0.176,0.662,0.254,0.603,0.613,0.397]), 0.029)
	_st(o, _flash_curve([-0.866,0.125,-0.762,0.074,-0.683,0.188]), 0.032)
	_fl(o, _ellipse(c, Vector2.ONE * 0.308, 32), 0.57 if colored else 0.12, iris)
	_st(o, _closed(_ellipse(c, Vector2.ONE * 0.312, 32)), 0.043, false)
	for j in 25:
		var ang := TAU * j / 25.0
		var d := Vector2.from_angle(ang)
		var inner := c + d * r.randf_range(0.143, 0.21)
		_st(o, [inner, c + d.rotated(0.081) * 0.237, c + d * 0.297], r.randf_range(0.015, 0.034), true, false, iris if j % 3 == 0 else 0)
	_flash_pupil(o, c, 0.151)
	_st(o, _arc_pts(c, Vector2.ONE * 0.258, -2.85, -0.585, 16), 0.056)
	_st(o, upper, 0.082)
	_st(o, lower, 0.043)
	for j in 14:
		var p := upper[j + 4]
		var spread := minf(0.959 - p.x, (j / 13.0 - 0.39) * 0.312)
		var height := r.randf_range(0.092, 0.187) * (0.61 + j * 0.039)
		_st(o, _spline([p, p + Vector2(0.042 + spread * 0.45, -height * 0.33), p + Vector2(spread, -height)], 3), 0.022 + 0.013 * j / 13.0)
	for j in 6:
		var p := lower[11 + j]
		_st(o, [p, p + Vector2(0.058, 0.051), p + Vector2(0.094, 0.085 + 0.013 * j)], 0.019)


## Peônia aberta. A posição das nervuras acompanha cada pétala e as
## dobras de tecido sombreiam apenas a base da coroa seguinte.
static func _flash_peony(o: Array, r: RandomNumberGenerator, colored: bool) -> void:
	var petal_ink := (1 if r.randf() < 0.78 else 5) if colored else 0
	var leaf_ink := 2 if colored else 0
	var center := Vector2(r.randf_range(-0.046, 0.046), -0.065)
	var phase := r.randf_range(-0.33, 0.33)
	for s: float in [-1.0, 1.0]:
		for k in 2:
			var root := Vector2(s * 0.239, 0.366 - k * 0.528)
			var tip := Vector2(s * (0.856 + 0.033 * k), 0.905 - 1.482 * k)
			var d := tip - root
			var n := Vector2(-d.y, d.x).normalized() * (0.173 if k == 0 else 0.132)
			var leaf := _spline([root, root + d * 0.32 + n, root + d * 0.72 + n * 0.59, tip, root + d * 0.61 - n * 0.78, root + d * 0.39 - n], 3, true)
			_fl(o, leaf.slice(0, leaf.size() - 1), 0.531 if colored else 0.223, leaf_ink)
			_st(o, leaf, 0.043, false)
			_st(o, _spline([root, root + d * 0.43 - n * 0.16, tip], 4), 0.029)
			for j in 3:
				var vein := root + d * (0.34 + j * 0.136)
				_st(o, _spline([vein - n * 0.1, vein + d * 0.08 + n * 0.27, vein + d * 0.12 + n * (0.759 - j * 0.14)], 3), 0.022, true, false, leaf_ink)
	# Três coroas alternadas. Duas bordas arredondadas e uma reentrância
	# formam o recorte exterior, sem desenhar círculos por cima das pétalas.
	for layer in 3:
		var count := 7 - layer
		var extent := 0.81 - 0.227 * layer
		var inset := 0.495 - 0.192 * layer
		for i in count:
			var a := phase + TAU * (i + 0.391 * layer) / count + r.randf_range(-0.057, 0.057)
			var radius := extent * r.randf_range(0.946, 1.058)
			var arc := PI / count
			var base := center + Vector2.from_angle(a - 0.046) * inset
			var rim := PackedVector2Array()
			for point: Vector2 in [Vector2(-1.06,0.06), Vector2(-1.09,0.46), Vector2(-0.84,0.88),
					Vector2(-0.441,0.98), Vector2(-0.12,0.878), Vector2(0.18,1.01), Vector2(0.68,0.94),
					Vector2(0.924,0.683), Vector2(0.923,0.279), Vector2(0.76,0.069)]:
				var angle := a + arc * (point.x + 0.104 * point.y)
				var reach := lerpf(inset, radius, point.y)
				rim.append(center + Vector2.from_angle(angle) * reach)
			var edge := _spline(rim, 3)
			var field := edge.duplicate()
			field.append(base)
			_fl(o, field, (0.239 if colored else 0.048) + layer * 0.041, petal_ink)
			_st(o, edge, 0.042 - 0.005 * layer, true, true)
			var cup := _spline([rim[1], rim[0], base, rim[9], rim[8]], 3)
			_st(o, cup, 0.025)
			_fl(o, cup, 0.384 if colored else 0.237, petal_ink)
			_bl(o, base, Vector2.ONE * (0.145 - 0.024 * layer), 0.371)
			for j in 2:
				var fold := rim[2 + 4 * j]
				var start := base.lerp(rim[9 * j], 0.42)
				var mid := start.lerp(fold, 0.45) + Vector2.from_angle(a + PI * 0.5) * 0.039
				_st(o, _spline([start, mid, fold.lerp(mid, 0.28)], 3), 0.022, true, false, petal_ink)
	# Estames em torno do pistilo, com espaços de pele entre as anteras.
	_bl(o, center, Vector2(0.155, 0.137), 0.547)
	for i in 9:
		var d := Vector2.from_angle(phase + TAU * i / 9.0)
		var bud := center + d * r.randf_range(0.086, 0.144)
		_st(o, [center + d * 0.017, bud], 0.017, false)
		_fl(o, _ellipse(bud, Vector2(0.034, 0.021), 8, d.angle()), 0.926, 3 if colored else 0)


## Corvo de perfil. O bico é separado em maxila e mandíbula. As
## barbas das penas acompanham o eixo curvo da garganta até a nuca.
static func _flash_raven(o: Array, r: RandomNumberGenerator, colored: bool) -> void:
	var sheen := (4 if r.randf() < 0.78 else 5) if colored else 0
	var crown := _flash_curve([-0.883,0.203,-0.792,-0.073,-0.751,-0.451,-0.523,-0.702,-0.204,-0.813,0.079,-0.761,0.313,-0.592,0.422,-0.462])
	_st(o, crown, 0.062)
	var cap := crown.duplicate()
	cap.append_array(PackedVector2Array([Vector2(0.023,-0.494), Vector2(-0.293,-0.402), Vector2(-0.61,-0.134)]))
	_fl(o, cap, 0.34, sheen)
	_bl(o, Vector2(-0.418,-0.218), Vector2(0.39,0.49), 0.71, sheen)
	_bl(o, Vector2(-0.012,0.178), Vector2(0.319,0.381), 0.57)
	# Bico comprimido na base, com cúlmen arqueado e ponta em gancho.
	var beak := _flash_curve([0.284,-0.478,0.456,-0.447,0.746,-0.327,0.886,-0.185,0.962,0.064,0.807,-0.031,0.503,-0.089,0.25,-0.133,0.156,-0.207], 1.0, true)
	_fl(o, beak, 0.371)
	_st(o, _closed(beak), 0.045, false)
	_fl(o, _flash_curve([0.207,-0.226,0.449,-0.189,0.739,-0.135,0.95,0.045,0.729,-0.043,0.42,-0.093,0.216,-0.154], 1.0, true), 0.85)
	_st(o, _flash_curve([0.402,-0.402,0.643,-0.327,0.802,-0.198]), 0.026)
	_fl(o, _ellipse(Vector2(0.421,-0.319), Vector2(0.073,0.027), 12, 0.126), 0.96)
	_fl(o, _flash_curve([0.153,-0.153,0.418,-0.06,0.82,-0.011,0.617,0.026,0.34,0.024,0.178,-0.026], 1.0, true), 0.78, sheen)
	_st(o, _flash_curve([0.171,-0.124,0.34,0.034,0.684,0.019,0.849,-0.006]), 0.033)
	# A máscara deixa o anel orbital claro entre a sobrancelha e a face.
	_fl(o, _flash_curve([-0.593,-0.28,-0.384,-0.446,-0.11,-0.558,0.095,-0.525,0.345,-0.402,0.154,-0.421,-0.071,-0.467,-0.323,-0.347], 1.0, true), 0.915)
	var eye := Vector2(0.006, -0.327)
	_fl(o, _ellipse(eye, Vector2(0.106, 0.098), 19), 0.82 if colored else 0.14, 3 if colored else 0)
	_st(o, _flash_curve([-0.207,-0.316,-0.069,-0.421,0.081,-0.416,0.174,-0.309]), 0.043)
	_st(o, _flash_curve([-0.177,-0.319,-0.059,-0.226,0.066,-0.222,0.158,-0.303]), 0.039)
	_flash_pupil(o, eye, 0.077)
	_st(o, _flash_curve([-0.427,-0.249,-0.165,-0.18,0.05,-0.143,0.154,-0.237]), 0.041)
	# Fileiras de penas sobrepostas. O filete negativo junto à ráquis
	# dá brilho ao lado oposto da borda carregada de tinta.
	for layer in 2:
		var count := 7 - layer
		for i in count:
			var t := float(i) / (count - 1)
			var root := Vector2(0.259 - 0.927 * t, 0.024 - 0.215 * t + 0.266 * layer)
			var tip := root + Vector2(0.084 - 0.324 * t - 0.077 * layer, 0.38 + 0.25 * sin(PI * t) + r.randf_range(-0.046,0.042))
			var d := tip - root
			var n := Vector2(-d.y, d.x).normalized() * (0.117 - 0.018 * layer)
			var mid := root + d * 0.51 - n * 0.281
			var plume := _spline([root, mid + n * 0.61, tip, mid - n * 0.77], 4, true)
			_fl(o, plume.slice(0, plume.size() - 1), r.randf_range(0.374, 0.682), sheen if i % 2 == 0 else 0)
			_st(o, _spline([root, mid - n * 0.77, tip], 4), 0.044)
			_st(o, _spline([root + n * 0.46, mid + n * 0.16, tip], 4), 0.024)
			for j in 2:
				var p := mid + d * (0.09 - 0.191 * j)
				_st(o, [p - n * 0.55, p - n * 0.31 + d * 0.077, p + d * 0.17], 0.018)
	# As pequenas penas da testa seguem a abóbada craniana.
	for i in 7:
		var p := crown[4 + i * 2]
		var offset := Vector2(-0.114, 0.108 + 0.069 * r.randf())
		_st(o, _spline([p, p + offset * 0.57 - Vector2(0.031, 0.0), p + offset], 3), 0.025, true, false, sheen)
	_st(o, _flash_curve([-0.693,-0.372,-0.551,-0.506,-0.343,-0.577,-0.137,-0.59]), 0.036)
	_st(o, _flash_curve([-0.711,-0.156,-0.532,-0.219,-0.321,-0.154,-0.064,-0.054]), 0.041)

## As passagens secundárias ficam na malha estática e seguem a mesma
## deformação que o traço. O limite é por peça, inclusive nas mangas.
static func _finish(o: Array, finish: int) -> void:
	var detail := []
	for item: Dictionary in o:
		if item.k != STROKE:
			if finish == 3:
				item.a = minf(1.0, item.a * 1.32)
			continue
		var pts: PackedVector2Array = item.p
		var widths: PackedFloat32Array = item.w
		var next := 0.03
		for i in pts.size():
			widths[i] *= 1.42 if finish == 3 else (0.88 if finish == 2 else 0.95)
			if i == 0 or finish == 3 or detail.size() >= 72:
				continue
			var d := pts[i] - pts[i-1]
			var length := d.length()
			if length <= 0.0001:
				continue
			while next < length and detail.size() < 72:
				var p := pts[i-1] + d * (next / length)
				var n := d.orthogonal() / length
				if p.dot(n) > 0:
					n = -n
				var reach := clampf(widths[i] * 2.2, 0.045, 0.14)
				if finish == 1:
					var angle := (n + d * 0.55 / length).normalized()
					_st(detail, [p, p+angle*reach*0.45, p+angle*reach], 0.014, true, false, item.c)
				else:
					var q := p + n * (widths[i] * 0.6 + 0.036)
					_fl(detail, _ellipse(q, Vector2.ONE * (0.011 + 0.007 * density(q)), 7), 0.84, item.c)
				next += 0.068 if finish == 1 else 0.056
			next -= length
		item.w = widths
	o.append_array(detail)


static func _sierra(o: Array, r: RandomNumberGenerator, asp: float, colored: bool) -> void:
	var x := clampf(asp, 0.84, 3.6)
	var moon := Vector2(0.25*x, -0.49)
	var vermilion := 1 if colored else 0
	_bl(o, moon, Vector2(0.53,0.52), 0.51, vermilion)
	_fl(o, _ellipse(moon, Vector2.ONE*0.33, 42), 0.83, vermilion)
	_st(o, _arc_pts(moon,Vector2.ONE*0.39,PI*1.06,PI*1.93,32), 0.019)
	for layer in 3:
		var line := PackedVector2Array()
		var count := int(24*x)
		for i in count + 1:
			var u := 2.0*i/count - 1.0
			var y := 0.045 + 0.23*layer - 0.57*maxf(0, 1.0-absf(u+0.27-0.4*layer)*1.84)
			y += 0.09*sin(u*12.8+2.1*layer) + r.randf_range(-0.057,0.056)
			line.append(Vector2(x*u, y))
		_st(o,line,0.034)
		var shade := line.duplicate()
		for i in range(count,-1,-1):
			shade.append(Vector2(line[i].x, line[i].y + 0.33*(0.58+0.42*cos(2.6*line[i].x/x))))
		_fl(o,shade,0.22+0.19*layer,6 if colored else 0)
		for j in range(1,count,2):
			var p := line[j]
			_st(o,[p, p+Vector2(-0.031,0.06), p+Vector2(-0.089,r.randf_range(0.12,0.22))],0.022)
	for i in int(x*10):
		var u := r.randf_range(-0.94,0.94)
		var root := Vector2(u*x,0.56+0.18*cos(u*3.1))
		var h := r.randf_range(0.22,0.78)*(0.72+absf(u)*0.31)
		_st(o,[root,root-Vector2(0,h*0.35),root-Vector2(0,h)],0.032)
		for j in 4:
			var apex := root - Vector2(0,h*(1.0-0.17*j))
			var w := h*(0.08+j*0.044)
			_fl(o, [apex,apex+Vector2(w,h*0.39),apex+Vector2(0,h*0.3),apex+Vector2(-w,h*0.39)],0.97)
	for i in 7:
		var knot := Vector2(r.randf_range(-0.42,0.42)*x, 0.61+i*0.047)
		_st(o,[knot-Vector2(0.37*x,0),knot,knot+Vector2(0.28*x,0)],0.021)


static func _prism(o: Array, colored: bool) -> void:
	var ink := 4 if colored else 0
	_bl(o, Vector2(0,0.14), Vector2(0.78,0.69), 0.54, ink)
	var peak := Vector2(0,0.75)
	for sign_x: float in [-1.0,1.0]:
		var a := Vector2(0,-0.55)
		var b := Vector2(0.44*sign_x,-0.55)
		var c := Vector2(0.76*sign_x,-0.17)
		var d := Vector2(0.33*sign_x,-0.17)
		var e := Vector2(0,-0.17)
		var f := Vector2(sign_x*0.16,-0.55)
		_fl(o,[a,e,d],0.34,ink)
		_fl(o,[f,b,d],0.73)
		_fl(o,[c,d,peak],0.54,ink)
		_fl(o,[b,c,d],0.20)
		_fl(o,[e,d,peak],0.38 if sign_x<0 else 0.13)
		_st(o,[a,b,c,peak],0.047,false)
		_st(o,[a,d,b,c,e,peak,d,f],0.028,false)
		for j in range(1,7):
			_st(o,[c.lerp(peak, j/7.0),d.lerp(peak,(j+0.4)/7.0)],0.018,false)
		for j in 8:
			var angle := -PI*0.5 + sign_x*PI*(j+0.5)/9.0
			var ray := Vector2.from_angle(angle)
			var near := 0.71 + cos(angle)*sign_x*0.09
			_st(o,[ray*near,ray*(near+0.05),ray*(near+0.14-0.046*(j%2))],0.028)
			_fl(o,_ellipse(ray*(near+0.18),Vector2.ONE*0.019,8),0.9)


static func _nautilus(o: Array, colored: bool) -> void:
	var ink := 2 if colored else 0
	var spine := PackedVector2Array()
	var outer := PackedVector2Array()
	for i in 145:
		var t := i/144.0
		var a := -2.68 + TAU * 2.12 * t
		var u := Vector2.from_angle(a)
		var c := Vector2(0.075,-0.075)
		var radius := 0.069 * exp(2.65*t)
		var p := c + u * radius
		outer.append(p)
		if i % 4 == 0 and i > 56:
			var from := c + u * (radius * 0.295)
			var rib := _spline([from, from.lerp(p,0.28)+u.orthogonal()*radius*0.21,from.lerp(p,0.76)+u.orthogonal()*radius*0.13,p])
			_st(o,rib,0.041)
			var border := rib.duplicate()
			for j in range(rib.size()-1,-1,-1):
				border.append(rib[j] - u.orthogonal() * radius * (0.017+0.06*sin(PI*j/(rib.size()-1))))
			_fl(o,border,0.48,ink)
			for j in range(4,15,3):
				_fl(o, _ellipse(rib[j]+u.orthogonal()*radius*0.055,Vector2.ONE*0.018*radius,7),0.96)
		spine.append(c+u*(radius-0.035))
	_bl(o,Vector2(0.04,0),Vector2(0.86,0.79),0.59,ink)
	_st(o,spine,0.019)
	_st(o,outer,0.052,false)
	for x: float in [-1.0,1.0]:
		for j in 5:
			var p := Vector2(x*(0.49+0.09*j),-0.64+0.062*j)
			_fl(o,_ellipse(p,Vector2.ONE*0.032,10),0.9)


static func _kraken(o: Array, colored: bool) -> void:
	var ink := 5 if colored else 0
	var c := Vector2(0,-0.5)
	var hood := _spline([Vector2(-0.28,-0.19),Vector2(-0.41,-0.65),Vector2(-0.14,-0.96),
		Vector2(0.27,-0.91),Vector2(0.4,-0.65),Vector2(0.28,-0.2),Vector2(0,0.12)],7,true)
	_fl(o,hood,0.37,ink)
	_st(o,_closed(hood),0.048,false)
	_bl(o,c,Vector2(0.42,0.47),0.6,ink)
	var curls := [
		[Vector2(0.24,-0.06),Vector2(0.59,-0.13),Vector2(0.71,-0.53), Vector2(0.94,-0.43),Vector2(0.82,-0.32)],
		[Vector2(0.19,0.03),Vector2(0.58,0.18),Vector2(0.91,0.0), Vector2(0.91,0.37),Vector2(0.78,0.27)],
		[Vector2(0.12,0.08),Vector2(0.45,0.34),Vector2(0.69,0.51), Vector2(0.51,0.8),Vector2(0.47,0.64)],
		[Vector2(0.03,0.05),Vector2(0.11,0.35),Vector2(0.24,0.58),Vector2(0.11,0.91),Vector2(0.30,0.9)]]
	for sx: float in [-1.0,1.0]:
		var eye := Vector2(0.227*sx,-0.194)
		_fl(o,_ellipse(eye,Vector2(0.13,0.087),18,-sx*0.34))
		_st(o,_arc_pts(eye,Vector2(0.174,0.14),PI*0.89,PI*2.1),0.076)
		for j in 5:
			_st(o,_arc_pts(c,Vector2(0.22+0.028*j,0.25+0.032*j), -1.44-sx*0.17,-1.44+sx*1.38),0.019)
		for arm: Array in curls:
			var mid := _spline(arm)
			var edge := PackedVector2Array()
			var belly := PackedVector2Array()
			for i in mid.size():
				var u := float(i)/(mid.size()-1)
				var h := (1.0-u)*0.093+0.008
				var p := mid[i]
				p.y += sx*0.05*sin(9.0*u)*u
				var n := (mid[mini(mid.size()-1,i+1)]-mid[maxi(0,i-1)]).normalized().orthogonal()
				var mirror := Vector2(sx,1)
				edge.append((p+n*h)*mirror)
				belly.append((p-n*h)*mirror)
				if i%3==0 and u<0.81:
					var sucker := (p-n*1.12*h)*mirror
					_st(o,_closed(_ellipse(sucker,Vector2.ONE*0.49*h,10)),0.014,false)
			_st(o,edge,0.043)
			_st(o,belly,0.022)
			belly.reverse()
			_fl(o,edge+belly,0.65,ink)


# Flash do estúdio. Áreas de respiro entre os blocos de tinta preservam
# detalhes quando a arte é assada para a tela de luta.
static func _flash_fox(o: Array) -> void:
	for s: float in [-1.0, 1.0]:
		var half := _flash_curve([0,-0.4, 0.32,-0.33, 0.78,-0.88, 0.78,-0.19, 0.69,0.02, 0.89,0.29, 0.5,0.3, 0.12,0.68, 0,0.72], s)
		_fl(o, half, 0.84, 1)
		_st(o, half, 0.069)
		_fl(o, _flash_curve([0.42,-0.25, 0.72,-0.72, 0.7,-0.26, 0.58,-0.09], s, true))
		_fl(o, _flash_curve([0.08,0.48, 0.31,0.1, 0.71,0.15, 0.48,0.32],s,true), 0.7,3)
		_st(o, _flash_curve([0.12,0.26, 0.26,0.1, 0.53,0, 0.39,0.21, 0.19,0.22],s), 0.065)
		_flash_pupil(o, Vector2(0.326*s,0.144),0.078)
		_st(o,_flash_curve([0.84,0.34, 0.64,0.39, 0.68,0.45, 0.43,0.52, 0,0.87], s),0.063)
		for j in 3:
			_st(o,[Vector2(0.14*s,0.6+0.058*j), Vector2(0.5*s,0.56+0.1*j)],0.026)
	_fl(o,_flash_curve([-0.14,0.61,0,0.56,0.14,0.61,0,0.77],1.0,true))


static func _flash_scarab(o: Array) -> void:
	_fl(o, _ellipse(Vector2(0,-0.72), Vector2.ONE*0.195), 1.0, 3)
	_st(o, _closed(_ellipse(Vector2(0,-0.72), Vector2.ONE*0.21)), 0.046, false)
	_fl(o, _ellipse(Vector2(0,-0.28), Vector2(0.25,0.18)))
	for s: float in [-1.0,1.0]:
		_st(o,_flash_curve([0.15,-0.27,0.32,-0.53,0.23,-0.81],s),0.077)
		var wing := _flash_curve([0.03,-0.03,0.26,-0.13,0.37,0.12,0.27,0.61,0.05,0.86],s,true)
		_fl(o,wing,0.91,2)
		_st(o,_closed(wing),0.049,false)
		for i in 5:
			_st(o,_flash_curve([0.28,0.02+i*0.1,0.13,0.23+i*0.1,0.09,0.26+i*0.1],s),0.03)
		for i in 6:
			var p := Vector2((0.89-0.041*i)*s,-0.47+i*0.205)
			var a := Vector2(0.39*s,0.04+i*0.085)
			var edge := _spline([a,p+Vector2(0.03*s,-0.116),p,a+Vector2(0,0.081)],3,true)
			_fl(o,edge,0.85,4 if i%2 else 3)
			_st(o,edge,0.034,false)


static func _flash_sunflower(o: Array) -> void:
	for i in 26:
		var a := i*TAU/26.0
		var ray := Vector2.from_angle(a)
		var t := ray.orthogonal()
		var length := 0.92 if i%2 else 0.78
		var leaf := _spline([ray*0.31, ray*0.6+t*0.101, ray*length+t*0.04, ray*0.6-t*0.09], 4,true)
		_fl(o,leaf,0.71 if i%2 else 0.96,3)
		_st(o,leaf,0.036,false)
		_st(o,[ray*0.34, ray*0.72],0.028)
	_fl(o,_ellipse(Vector2.ZERO,Vector2.ONE*0.358),0.7)
	_st(o,_closed(_ellipse(Vector2.ZERO,Vector2.ONE*0.35)),0.045,false)
	for i in 42:
		var c := Vector2.from_angle(i*2.4)*sqrt(i*0.00225)
		_fl(o, _ellipse(c,Vector2.ONE*0.031,6))


static func _flash_orca(o: Array) -> void:
	_fl(o,_ellipse(Vector2(0.34,-0.41),Vector2.ONE*0.46),0.72,1)
	_fl(o,_flash_curve([-0.65,0.45,-0.59,0.06,-0.3,-0.35,-0.32,-0.82,0.06,-0.52,0.51,-0.44,0.89,-0.1,0.51,-0.01,0.12,-0.11,-0.13,-0.02,-0.42,0.23],1.0,true))
	_st(o,_flash_curve([0.89,-0.08,0.63,0.14,0.17,0.24,-0.13,0.27,-0.62,0.52]),0.061)
	_fl(o,_flash_curve([-0.05,0.06,0.22,0.17,0.31,0.55,-0.01,0.36],1.0,true))
	_fl(o,_flash_curve([-0.64,0.43,-0.9,0.43,-0.77,0.66,-0.64,0.68,-0.52,0.88,-0.35,0.71],1.0,true))
	for j in 3:
		_st(o,_flash_curve([-0.25,0.63+0.08*j,0.22,0.7+0.08*j,0.67,0.52+0.1*j,0.93,0.61+0.08*j]),0.059,true,false,4)


static func _flash_hourglass(o: Array) -> void:
	for s: float in [-1.0,1.0]:
		_st(o,_flash_curve([0.48,-0.72,0.41,-0.34,0.06,0,0.41,0.34,0.48,0.72],s),0.057)
		_st(o,[Vector2(0.61*s,-0.8),Vector2(0.61*s,0.8)],0.082,false)
		_st(o,[Vector2(-0.71,0.8*s),Vector2(0.71,0.8*s)],0.14,false)
		_st(o,[Vector2(-0.57,0.91*s),Vector2(0.57,0.91*s)],0.045,false)
	_fl(o,_flash_curve([-0.35,-0.39,0.33,-0.39,0,-0.04],1.0,true),1.0,3)
	_fl(o,_flash_curve([-0.39,0.64,0,0.39,0.39,0.64],1.0,true),1.0,3)
	for i in 5:
		_fl(o,_ellipse(Vector2(0,0.08*i), Vector2.ONE*0.031,7))


static func _flash_ginkgo(o: Array) -> void:
	var base := Vector2(0,0.38)
	for s: float in [-1.0,1.0]:
		var leaf := _flash_curve([0,0.38,0.55,0.14,0.91,-0.19,0.83,-0.53,0.58,-0.51,0.51,-0.77,0.16,-0.84,0,-0.23],s)
		_fl(o,leaf,0.69,2)
		_st(o,leaf,0.049)
		for i in 9:
			var ray := leaf[5+i*2]
			_st(o,_spline([base,base.lerp(ray,0.52)+Vector2(s*0.072,-0.045),ray],4),0.025)
	_st(o,_flash_curve([0,0.13,0,0.46,-0.18,0.87]),0.071)


static func _flash_lighthouse(o: Array) -> void:
	_fl(o,_ellipse(Vector2(0.21,-0.24),Vector2.ONE*0.55),0.54,3)
	_fl(o,[Vector2(0,-0.94),Vector2(0.35,-0.65),Vector2(-0.35,-0.65)])
	for s: float in [-1.0,1.0]:
		_st(o,[Vector2(0.19*s,-0.64),Vector2(0.19*s,-0.37),Vector2(0.35*s,0.64)],0.063,false)
		_fl(o,[Vector2(0.21*s,-0.51), Vector2(0.94*s,-0.67),Vector2(0.94*s,-0.36)],0.87,3)
	_st(o,[Vector2(-0.38,-0.37),Vector2(0.38,-0.37)],0.088,false)
	for i in 3:
		var y := -0.01+0.32*i
		var x := 0.24+i*0.05
		_fl(o,[Vector2(-x,y-0.13),Vector2(x-0.04,y-0.29),Vector2(x,y-0.11),Vector2(-x,y+0.04)],1.0,1)
	for i in 3:
		var y := 0.59+0.13*i
		_st(o,_flash_curve([-0.9,y,-0.52,y-0.08,-0.04,y+0.04,0.46,y-0.04,0.91,y+0.03]),0.082,true,false,4)


static func _flash_balloon(o: Array) -> void:
	var bulb := _flash_curve([0,-0.92,0.52,-0.74,0.71,-0.29,0.57,0.12,0.19,0.51,-0.19,0.51,-0.57,0.12,-0.71,-0.29,-0.52,-0.74],1.0,true)
	_st(o,_closed(bulb),0.058,false)
	for s: float in [-1.0,1.0]:
		var arc := _flash_curve([0,-0.92,0.36,-0.73,0.45,-0.2,0.14,0.51],s)
		var stripe := arc.duplicate()
		stripe.append_array(_flash_curve([0.06,0.51,0.15,-0.24,0,-0.92],s))
		_fl(o,stripe,0.94,1)
		_st(o,arc,0.044)
		_st(o,[Vector2(0.2*s,0.49),Vector2(0.12*s,0.79)],0.041,false)
	_fl(o,[Vector2(-0.18,0.68),Vector2(0.18,0.68),Vector2(0.13,0.91),Vector2(-0.13,0.91)])


static func _flash_cards(o: Array) -> void:
	var origin := Vector2(0,0.74)
	for i in 2:
		var angle := -0.39 if i == 0 else 0.35
		var tr := Transform2D(angle,origin+Vector2(0,-0.76).rotated(angle))
		var rim := tr * PackedVector2Array([Vector2(-0.44,-0.72),Vector2(0.44,-0.72),Vector2(0.44,0.72),Vector2(-0.44,0.72)])
		_st(o,_closed(rim),0.065,false)
		if i:
			_fl(o,tr*_flash_curve([0,-0.35,0.26,-0.05,0.17,0.16,0.035,0.11,0.14,0.3,-0.14,0.3,-0.035,0.11,-0.17,0.16,-0.26,-0.05],1.0,true))
		else:
			_fl(o,tr*_flash_curve([0,-0.19,0.19,-0.31,0.26,-0.04,0,0.22,-0.26,-0.04,-0.19,-0.31],1.0,true),1.0,1)
		_st(o,tr * PackedVector2Array([Vector2(-0.37,-0.42),Vector2(-0.28,-0.61),Vector2(-0.19,-0.42)]),0.043,false,false,i^1)


static func _flash_crescent(o: Array) -> void:
	_fl(o,_flash_curve([0.38,-0.84,-0.19,-0.89,-0.72,-0.49,-0.72,0.17,-0.29,0.54,0.44,0.49,0.03,0.33,-0.25,-0.09,-0.08,-0.59],1.0,true),0.98,4)
	_st(o,_flash_curve([-0.6,-0.76,-0.86,-0.17,-0.63,0.42,-0.14,0.65]),0.035)
	for i in 4:
		var c := [Vector2(0.32,-0.21),Vector2(0.67,-0.57),Vector2(0.74,0.13),Vector2(0.13,0.8)][i] as Vector2
		var star := PackedVector2Array()
		for j in 8:
			star.append(c+Vector2.from_angle(PI*0.25*j)*(0.29 if i==0 else 0.134)*(0.3 if j%2 else 1.0))
		_fl(o,star,1.0,3)


static func _flash_pulse(o: Array, asp: float) -> void:
	var w := maxf(1.0,asp)
	var line := PackedVector2Array()
	for p: Vector2 in [Vector2(-0.98,0),Vector2(-0.68,0),Vector2(-0.55,-0.22),Vector2(-0.4,0.06),Vector2(-0.26,0),Vector2(-0.17,0.39),Vector2(0,-0.93),Vector2(0.18,0.86),Vector2(0.32,0),Vector2(0.46,0),Vector2(0.59,-0.29),Vector2(0.72,0),Vector2(0.98,0)]:
		line.append(Vector2(p.x*w,p.y))
	_st(o,line,0.098,true,false,1)
	for s: float in [-1.0,1.0]:
		_fl(o,_ellipse(Vector2(s*w*0.93,0),Vector2.ONE*0.073,10))


static func _flash_orbit(o: Array, asp: float) -> void:
	var w := maxf(1.0,asp)
	for i in 3:
		var line := PackedVector2Array()
		for p: Vector2 in _ellipse(Vector2.ZERO,Vector2(0.96,0.33),32,i*PI/3.0):
			line.append(Vector2(p.x*w,p.y))
		_st(o,_closed(line),0.053,false)
		_fl(o,_ellipse(line[3+i*7],Vector2.ONE*0.105,10),1.0,4)
	_fl(o,_ellipse(Vector2.ZERO,Vector2.ONE*0.19),0.95,1)


## Peças editáveis. A cor interna da tinta respeita o acabamento e a
## projeção usa as mesmas coordenadas no retrato, na ficha e no palco.
static func _corners(xy: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		pts.append(Vector2(xy[i], xy[i+1]))
	return pts


static func _crowned_t(o: Array) -> void:
	_fl(o, _corners([-0.33,-0.95, -0.13,-0.81, 0,-0.99, 0.13,-0.81, 0.33,-0.95, 0.24,-0.62, -0.24,-0.62]))
	_st(o, _corners([-0.22,-0.56,0.22,-0.56]), 0.055, false)
	for s: float in [-1.0,1.0]:
		_st(o, _flash_curve([0,-0.46, 0.36,-0.41, 0.52,-0.24, 0.49,0.28, 0.34,0.51, 0,0.67],s),0.053,false)
		_st(o, _flash_curve([0.11,0.93, 0.26,0.72, 0.41,0.64, 0.49,0.43],s),0.068)
	_fl(o, _corners([-0.35,-0.3,0.35,-0.3,0.35,-0.09,0.26,-0.18,0.07,-0.18,0.07,0.31,0.18,0.39,-0.18,0.39,-0.07,0.31,-0.07,-0.18,-0.26,-0.18,-0.35,-0.09]))


static func _pine_wings(o: Array, asp: float) -> void:
	# O canal no centro deixa espaço livre para a peça do esterno.
	for s: float in [-1.0,1.0]:
		var a := asp * s
		_bl(o, Vector2(0.6*a,0.12),Vector2(asp*0.37,0.74),0.59)
		for i in 5:
			var d := 0.19 * i
			var x := a * (0.46 - 0.06*i)
			_st(o,_flash_curve([0.14*a,0.66-d, x,0.35-d, x*1.32,0.21-d, x*1.88,-0.16-d]),0.093,true,true)
			_st(o,_flash_curve([x,0.35-d, x*1.23,0.11-d, x*1.5,0.08-d]),0.058)
		for i in 5:
			var x := a * (0.51 + i*0.113)
			var y: float = [-0.42,-0.83,-0.26,-0.56,-0.17][i]
			var half := 0.1 * asp
			_st(o, _corners([x,y, x,0.88]), 0.067, false)
			for j in 5:
				var h := lerpf(y,0.68,j/5.0)
				var r := half*(0.32+0.17*j)
				_fl(o,_corners([x-r,h+0.35, x,h, x+r,h+0.35,x,h+0.23]),0.82)


static func _red_bolt(o: Array) -> void:
	var tail := _corners([-0.92,-0.97,-0.56,-0.76,-0.7,-0.5,-0.49,-0.24,-0.56,0.01,-0.22,0.12,
		-0.07,-0.25,0.03,-0.06,0.85,-0.32,0.21,0.1,0.92,0.21,0.35,0.29,0.62,0.74,0.03,0.33,
		-0.03,0.51,-0.29,0.25,-0.73,0.08,-0.87,-0.38,-0.76,-0.58])
	_fl(o,tail,0.85,1)
	_st(o,_closed(tail),0.039,false)
	_st(o,_flash_curve([-0.84,-0.84,-0.68,-0.77,-0.78,-0.38,-0.65,0.02,-0.29,0.18,0.09,0.16,0.58,0.21]),0.067,true,true,1)
	_st(o,_corners([-0.68,0.03,-0.13,0.14,0.02,0.07,0.61,-0.21]),0.036)
	_st(o,_corners([0.05,0.22,0.37,0.37,0.67,0.95]),0.053,true,true,1)


static func _storm_dragon(o: Array) -> void:
	_bl(o,Vector2(0.11,-0.1),Vector2(0.79,0.9),0.49)
	_st(o,_flash_curve([-0.64,0.56,-0.84,0.41,-0.71,0.19,-0.45,0.15,-0.34,-0.13,-0.21,-0.45,0.12,-0.56,0.41,-0.3,0.31,0.02,0.07,0.23,-0.32,0.36]),0.055,true,true)
	for i in 6:
		var x := -0.2 + 0.104 * i
		var h := -0.33 + i * 0.095
		_st(o,_flash_curve([x,h, x+0.24,h-0.14, x+0.29,h-0.38, x+0.46,h-0.58, x+0.43,h-0.3]),0.056,true,true)
		_st(o,_flash_curve([-0.12 + i*0.077,0.18, -0.14+i*0.097,0.46, -0.39+i*0.15,0.74, -0.22+i*0.14,0.94]),0.065,true,true)
	_st(o,_corners([-0.18,-0.22,-0.49,-0.86,-0.12,-0.58,-0.15,-0.95,0.25,-0.46]),0.051)
	_st(o,_flash_curve([-0.93,-0.29,-0.67,0.03,-0.35,0.04,-0.19,-0.1,0.17,-0.12,0.38,-0.3]),0.071,true,true)
	_fl(o,_flash_curve([-0.38,0.02,-0.21,-0.04,-0.02,-0.05,-0.21,0.09],1.0,true))
	_fl(o,_ellipse(Vector2(-0.71,0.31),Vector2(0.066,0.054)))
	_st(o,_flash_curve([-0.97,0.39,-0.58,0.49,-0.12,0.33,-0.24,0.58,-0.67,0.68,-0.49,0.91]),0.072,true,true)
	_st(o,_corners([-0.69,0.5,-0.54,0.66,-0.51,0.48,-0.42,0.57,-0.31,0.42]),0.046)


static func _warrior_crest(o: Array) -> void:
	_st(o, _flash_curve([-0.49,-0.35,-0.52,0.06,-0.37,0.53,0.03,0.88,0.44,0.57,0.54,-0.21]),0.065,false)
	_st(o, _flash_curve([-0.48,0.4,-0.39,0.64,0,0.98,0.41,0.68,0.53,0.33]),0.047)
	_fl(o,_ellipse(Vector2(-0.08,-0.62), Vector2(0.12,0.16)))
	_st(o,_flash_curve([-0.29,-0.59,-0.25,-0.86,-0.09,-0.93,0.13,-0.87,0.14,-0.67]),0.069)
	_fl(o,_corners([-0.22,-0.45,0.12,-0.49,0.07,-0.17,0.29,0.26,-0.32,0.23,-0.13,-0.16]))
	_st(o,_flash_curve([-0.16,-0.44,-0.37,-0.2,-0.21,0.04,0.21,-0.06,0.37,-0.35]),0.086)
	_st(o,_flash_curve([0.04,-0.39,0.21,-0.23,0.42,-0.53,0.29,-0.83]),0.082)
	for s: float in [-1.0,1.0]:
		_st(o,_flash_curve([0.08,0.21, 0.15,0.42,0.08,0.57,0.13,0.69],s),0.1,true,true)
		_st(o,_flash_curve([0.4,-0.55,0.54,-0.43,0.47,-0.17,0.39,-0.22],s),0.052)
	_fl(o,_ellipse(Vector2(0.26,0.28),Vector2(0.14,0.16)),0.75,1)


static func _neck_rosary(o: Array) -> void:
	for side: float in [-1.0,1.0]:
		_bl(o,Vector2(side*0.41,-0.11),Vector2(0.33,0.68),0.57)
		var strand := _flash_curve([0.68,-0.93,0.58,-0.38,0.32,-0.04,0,0.27],side)
		_st(o,strand,0.044,false)
		for i in 7:
			var p := strand[roundi(i * (strand.size()-1)/6.0)]
			_fl(o,_ellipse(p,Vector2(0.069,0.072),9),0.94)
		for j in 3:
			var d := 0.37*j
			_st(o,_flash_curve([0.59,0.78-d,0.68,0.42-d,0.45,0.26-d,0.31,0.46-d,0.48,0.52-d,0.48,0.39-d],side),0.072,true,true)
			_st(o,_flash_curve([0,0.17-d,0.18,-0.06-d,0.21,-0.22-d,0.07,-0.15-d],side),0.078,true,true)
	_st(o,_corners([0,0.24,0,0.96]),0.109,false)
	_st(o,_corners([-0.23,0.47,0.23,0.47]),0.097,false)


# --- Tatuagem fechada (3.64.0) -------------------------------------------------------------------

## Assuntos que os estúdios juntam na mesma manga. O acabamento é preto e cinza, com fumaça e
## folhagem entre as peças grandes, como nas mangas de verdade.
const MURAL_THEMES := [
	["lion", "clock", "rose", "skull", "compass", "raven"],
	["rose", "dagger", "skull", "snake", "lion", "clock"],
	["snake", "botan", "tiger", "rose", "raven", "sun"],
	["mandala", "geo", "lotus", "compass", "rose", "mandala"],
	["wolf", "tiger", "raven", "clock", "rose", "lion"],
	["cross", "rose", "clock", "virgin", "skull", "compass"],
]
## Folhas, ondas e raios que fecham o fundo entre os assuntos.
const MURAL_FILL := ["leaf", "wave", "dot", "smoke", "leaf", "scale"]


## Manga ou peito fechado: fundo esfumado, dois a cinco assuntos grandes encostados e o miolo
## entre eles preenchido. Cobre o lugar inteiro, com a borda irregular (tinta de verdade não
## acaba em retângulo).
static func _mural(o: Array, r: RandomNumberGenerator, asp: float, colored: bool, zone: String) -> void:
	var theme: Array = (MURAL_THEMES[r.randi() % MURAL_THEMES.size()] as Array).duplicate()
	var fill: String = MURAL_FILL[r.randi() % MURAL_FILL.size()]
	var w := asp * 0.97
	# Fundo: o cinza das áreas cheias, mais escuro no miolo e vazado nas pontas.
	var cols := clampi(roundi(asp * 2.0), 2, 7)
	for i in cols:
		for j in 4:
			var c := Vector2(lerpf(-w, w, (i + 0.5) / cols), lerpf(-0.84, 0.84, j / 3.0))
			c += Vector2(r.randf_range(-0.09, 0.09), r.randf_range(-0.08, 0.08))
			var ink := 6
			if colored and r.randf() < 0.55:
				ink = [1, 2, 4, 3, 4, 1][r.randi() % 6]
			_bl(o, c, Vector2(w / cols * 1.75, 0.45), r.randf_range(0.34, 0.6), ink)
	# Onde os assuntos ficam: empilhados na manga, lado a lado no peito.
	var spots: Array = []
	if asp >= 1.5:
		var n := clampi(roundi(asp * 1.15), 2, 5)
		for i in n:
			var x := lerpf(-w, w, (i + 0.5) / n)
			spots.append([Vector2(x, r.randf_range(-0.12, 0.12)), minf(0.95, w / n * 1.18)])
	elif asp >= 0.8:
		spots = [[Vector2(-0.12 * asp, -0.3), 0.74], [Vector2(0.42 * asp, 0.52), 0.5], [Vector2(-0.55 * asp, 0.62), 0.41]]
	else:
		var n := 3 if asp < 0.52 else 2
		for i in n:
			spots.append([Vector2(r.randf_range(-0.16, 0.16) * asp, lerpf(-1.0, 1.0, (i + 0.5) / n)), 1.12 / n])
	for spot: Array in spots:
		if theme.is_empty():
			break
		var name: String = theme.pop_at(r.randi() % theme.size())
		var art := motif({"m": name, "z": "pec", "asp": 1.0, "sd": r.randi(), "sx": 1.0, "col": colored})
		_place(o, art, spot[0], spot[1], r.randf_range(-0.28, 0.28), r.randf() < 0.5, 1.22)
	# O fundo entre os assuntos.
	var tries := roundi(34.0 + 24.0 * asp)
	for i in tries:
		var c := Vector2(r.randf_range(-w, w), r.randf_range(-0.97, 0.97))
		var free := 9.0
		for spot: Array in spots:
			free = minf(free, (c.distance_to(spot[0]) - float(spot[1]) * 0.74))
		if free < 0.0:
			continue
		var ink := 6
		if colored and r.randf() < 0.6:
			ink = [2, 1, 4, 3][r.randi() % 4]
		var a := r.randf() * TAU
		var d := Vector2(cos(a), sin(a))
		match fill:
			"leaf":
				var tip := c + d * r.randf_range(0.16, 0.27)
				var side := d.orthogonal() * 0.075
				_fl(o, _spline([c, c.lerp(tip, 0.4) + side, tip, c.lerp(tip, 0.4) - side], 4, true), 0.72, ink)
				_st(o, [c, tip], 0.02)
			"wave":
				_st(o, _arc_pts(c, Vector2(0.19, 0.13), PI, TAU, 9), 0.05, true, false, ink)
				_st(o, _arc_pts(c, Vector2(0.11, 0.07), PI, TAU, 7), 0.036, true, false, ink)
			"dot":
				_fl(o, _ellipse(c, Vector2.ONE * r.randf_range(0.02, 0.055), 8), 0.86, ink)
			"scale":
				_st(o, _arc_pts(c, Vector2(0.12, 0.12), 0.0, PI, 9), 0.042, false, false, ink)
				_bl(o, c, Vector2(0.11, 0.09), 0.55, ink)
			_:
				_bl(o, c, Vector2(0.17, 0.13), 0.74, ink)
	# Contorno sólido em pedaços: é o que faz a peça ler como fechada de longe.
	if zone in ["sleeve", "forearm", "delt"] or asp < 0.8:
		for i in 7:
			var y := lerpf(-0.93, 0.93, i / 6.0) + r.randf_range(-0.06, 0.06)
			var sx := -1.0 if i % 2 else 1.0
			_fl(o, _spline([Vector2(sx * w, y - 0.17), Vector2(sx * w * r.randf_range(0.52, 0.72), y - 0.02), Vector2(sx * w, y + 0.16)], 4, true), 0.6, 6)
	# A tinta acaba na beira do lugar: o que passaria dela é aparado, e o preto e cinza não leva
	# a cor que alguns assuntos trazem.
	for item: Dictionary in o:
		if not colored and int(item.c) != 6:
			item.c = 0 if int(item.k) == STROKE else 6
		if int(item.k) == BLOB:
			var rad: Vector2 = item.r
			rad = Vector2(minf(rad.x, asp), minf(rad.y, 1.0))
			item.r = rad
			item.o = Vector2(clampf(item.o.x, rad.x - asp, asp - rad.x), clampf(item.o.y, rad.y - 1.0, 1.0 - rad.y))
			continue
		var pts: PackedVector2Array = item.p
		for i in pts.size():
			pts[i] = Vector2(clampf(pts[i].x, -asp, asp), clampf(pts[i].y, -1.0, 1.0))
		item.p = pts


## Tatuagem polinésia fechada: anéis que nascem do ombro (no peito) ou faixas em volta do braço, com
## dentes de tubarão, pontas de lança, figuras e barras cheias. O desenho é a pele que sobra entre
## as áreas pretas, por isso quase tudo aqui é preenchimento.
static func _polynesian(o: Array, asp: float, zone: String) -> void:
	if zone == "chest":
		for sx: float in [-1.0, 1.0]:
			var c := Vector2(sx * asp * 0.98, -0.34)
			var far := asp * 0.90
			var rings := [[0.10, 0.27, "barra"], [0.30, 0.44, "dente"], [0.47, 0.57, "lanca"], [0.59, 0.66, "barra"], [0.68, 0.83, "dente"], [0.85, 0.96, "figura"]]
			for ring: Array in rings:
				var at := func(u: float, v: float) -> Vector2:
					var ang := lerpf(PI * 0.96, PI * 0.30, u)
					var rad := lerpf(ring[0], ring[1], v)
					return Vector2(clampf(c.x - sx * absf(cos(ang)) * signf(-cos(ang)) * rad * far, -asp, asp), clampf(c.y + sin(ang) * rad * 1.45 - 0.42 * (1.0 - sin(ang)) * rad, -1.0, 1.0))
				_carve(o, at, ring[2], clampi(roundi(5.0 + float(ring[1]) * 9.0), 5, 14))
		return
	var w := asp * 0.98
	var rows := [[-0.99, -0.72, "barra"], [-0.68, -0.44, "dente"], [-0.40, -0.18, "lanca"], [-0.14, -0.03, "barra"], [0.01, 0.27, "figura"], [0.31, 0.53, "dente"], [0.57, 0.68, "barra"], [0.72, 0.98, "lanca"]]
	for row: Array in rows:
		var at := func(u: float, v: float) -> Vector2:
			return Vector2(lerpf(-w, w, u), clampf(lerpf(row[0], row[1], v) + 0.07 * cos((u - 0.5) * PI), -1.0, 1.0))
		_carve(o, at, row[2], clampi(roundi(asp * 6.0), 4, 8))


## Uma faixa do desenho polinésio. `at` leva (ao longo, através) ao lugar dela na pele.
static func _carve(o: Array, at: Callable, kind: String, n: int) -> void:
	var cell := func(k: int, pts: Array, alpha: float) -> void:
		var out := PackedVector2Array()
		for p: Vector2 in pts:
			out.append(at.call((k + p.x) / n, p.y))
		_fl(o, out, alpha)
	for k in n:
		match kind:
			"barra":
				cell.call(k, [Vector2(0.0, 0), Vector2(0.5, 0), Vector2(1.02, 0), Vector2(1.02, 1), Vector2(0.5, 1), Vector2(0.0, 1)], 0.95)
			"dente":
				cell.call(k, [Vector2(0.03, 0), Vector2(0.97, 0), Vector2(0.5, 0.86)], 0.97)
				cell.call(k, [Vector2(0.62, 1), Vector2(1.38, 1), Vector2(1.0, 0.34)], 0.9)
			"lanca":
				cell.call(k, [Vector2(0.06, 0.05), Vector2(0.55, 0.05), Vector2(0.94, 0.5), Vector2(0.55, 0.95), Vector2(0.06, 0.95), Vector2(0.42, 0.5)], 0.96)
			_:
				# Enata: a figura humana estilizada, repetida lado a lado.
				cell.call(k, [Vector2(0.38, 0.0), Vector2(0.62, 0.0), Vector2(0.62, 0.24), Vector2(0.38, 0.24)], 0.96)
				cell.call(k, [Vector2(0.06, 0.32), Vector2(0.94, 0.32), Vector2(0.72, 0.62), Vector2(0.94, 1.0), Vector2(0.60, 1.0), Vector2(0.5, 0.78), Vector2(0.40, 1.0), Vector2(0.06, 1.0), Vector2(0.28, 0.62)], 0.96)


## Junta o desenho de um assunto no lugar dele, com o traço um pouco mais grosso para não sumir.
static func _place(o: Array, art: Array, c: Vector2, k: float, rot: float, flip: bool, heavy: float) -> void:
	var xf := Transform2D(rot, Vector2(-k if flip else k, k), 0.0, c)
	for item: Dictionary in art:
		if int(item.k) == BLOB:
			item.o = xf * (item.o as Vector2)
			item.r = (item.r as Vector2) * k
		else:
			item.p = xf * (item.p as PackedVector2Array)
			if int(item.k) == STROKE:
				var ws: PackedFloat32Array = item.w
				for i in ws.size():
					ws[i] *= k * heavy
				item.w = ws
		o.append(item)


## Rosto de santa com o véu (as Nossas Senhoras e os retratos de família que muitos carregam).
static func _holy_face(o: Array, r: RandomNumberGenerator, halo: bool) -> void:
	if halo:
		for i in 19:
			var a := lerpf(PI * 0.96, TAU + PI * 0.04, i / 18.0)
			var d := Vector2(cos(a), sin(a))
			_st(o, [Vector2(0, -0.24) + d * 0.66, Vector2(0, -0.24) + d * (0.76 if i % 2 else 0.87)], 0.045)
	# Véu ou cabelo: cheio dos lados, abrindo no ombro.
	for s: float in [-1.0, 1.0]:
		_fl(o, _spline([Vector2(0, -0.86), Vector2(0.4 * s, -0.72), Vector2(0.55 * s, -0.24), Vector2(0.68 * s, 0.42), Vector2(0.62 * s, 0.93),
			Vector2(0.33 * s, 0.86), Vector2(0.38 * s, 0.22), Vector2(0.31 * s, -0.36), Vector2(0, -0.6)], 5, true), 0.78)
		_st(o, _spline([Vector2(0.09 * s, -0.8), Vector2(0.44 * s, -0.45), Vector2(0.5 * s, 0.14), Vector2(0.55 * s, 0.83)], 6), 0.03)
		# Sobrancelha, olho e a sombra da maçã.
		_st(o, _arc_pts(Vector2(0.135 * s, -0.27), Vector2(0.1, 0.05), PI * 1.1, PI * 1.9, 7), 0.032)
		_st(o, _arc_pts(Vector2(0.135 * s, -0.2), Vector2(0.075, 0.034), PI, TAU, 7), 0.038)
		_fl(o, _ellipse(Vector2(0.135 * s, -0.196), Vector2(0.027, 0.027), 8), 0.95)
		_bl(o, Vector2(0.22 * s, -0.03), Vector2(0.11, 0.2), 0.5)
	_st(o, _spline([Vector2(-0.3, -0.36), Vector2(-0.27, -0.02), Vector2(-0.13, 0.22), Vector2(0, 0.27), Vector2(0.13, 0.22), Vector2(0.27, -0.02), Vector2(0.3, -0.36)], 6), 0.034)
	_st(o, [Vector2(0.03, -0.22), Vector2(0.045, -0.06), Vector2(-0.02, -0.035)], 0.026)
	_st(o, _arc_pts(Vector2(0, 0.075), Vector2(0.085, 0.026), 0.0, PI, 7), 0.036)
	_bl(o, Vector2(0, 0.4), Vector2(0.26, 0.16), 0.7)
	# As mãos postas ou a gola.
	if halo:
		_fl(o, _spline([Vector2(-0.1, 0.94), Vector2(-0.07, 0.62), Vector2(0, 0.46), Vector2(0.07, 0.62), Vector2(0.1, 0.94)], 4, true), 0.3)
		_st(o, [Vector2(0, 0.48), Vector2(0, 0.93)], 0.03)
	else:
		for i in 4:
			_st(o, _arc_pts(Vector2(0, 0.44 + 0.12 * i), Vector2(0.3, 0.1), 0.1, PI - 0.1, 9), 0.026)
	_bl(o, Vector2(r.randf_range(-0.05, 0.05), 0.72), Vector2(0.5, 0.26), 0.44)


## Faixa preta cheia em volta do braço, com um filete em cima e outro embaixo.
static func _band(o: Array, r: RandomNumberGenerator, asp: float) -> void:
	var h := r.randf_range(0.26, 0.4)
	_fl(o, [Vector2(-asp, -h), Vector2(asp, -h), Vector2(asp, h), Vector2(-asp, h)], 1.0)
	for s: float in [-1.0, 1.0]:
		_st(o, [Vector2(-asp, s * (h + 0.14)), Vector2(asp, s * (h + 0.14))], 0.05, false)
	# A caixa inteira guarda a medida: a faixa não estica para a altura toda do braço.
	for s: float in [-1.0, 1.0]:
		_bl(o, Vector2(0, s * 0.96), Vector2(0.04, 0.04), 0.02)
