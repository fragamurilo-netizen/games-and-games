extends RefCounted


const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Hair = preload("res://scripts/reality/view/avatar_hair.gd")
const B = preload("res://scripts/actors/body/bones.gd")
const LONG := ["longo", "ondulado", "medio", "chanel", "repicado", "franja"]
const CURL := ["cacheado", "cacheado_curto", "black", "afro"]
const SHORT := ["social", "risca_lateral", "degrade", "topete", "curto", "militar", "pixie", "baguncado"]
const HEAD := [[B.CABECA, 1.0]]
var rng := RandomNumberGenerator.new()
var c: Vector3
var r: Vector3
var scalp: Hair.Scalp
var fx: Dictionary
var output: MO
var base: Color
var silver: float
var part: float
var puff: float
var body: Dictionary
var style: String
var curl: float
var soft: float
var highlights: Color
var hairline := PackedVector3Array()


static func supported(style_id: String) -> bool:
	return style_id in LONG or style_id in SHORT or style_id in CURL or style_id == "puxado"


static func fit(p: Vector3, s: Hair.Scalp, settings: Dictionary) -> Vector3:
	var style_id: String = settings.base
	var q := p - s.c
	if q.y < -0.064: return p
	var d := q.normalized()
	var shell := s.radius(d)
	var cap := 0.004 if style_id in SHORT else 0.007
	if style_id in CURL: cap = 0.016
	var height := cap + 0.017 * float(settings.volume) + 0.016 * float(settings.topo)
	var allowed := maxf(0.004, height)
	var near := smoothstep(-0.064, 0.005, q.y)
	var radius := q.length()
	var clamped := clampf(radius, shell + 0.0014, shell + allowed)
	return p + d * (clamped - radius) * near * 0.97


func dress(dst: MO, j: Dictionary, look: Dictionary) -> int:
	fx = j.hair_fx
	style = j.hair_style
	if not supported(style) or not j.has("scalp") or fx.chapeu != "": return 0
	scalp = j.scalp
	if scalp.roots.size() < 20: return 0
	c = scalp.c
	r = scalp.r
	rng.seed = hash([int(look.badge_code), fx.id, "mechas"])
	output = dst
	body = j
	base = look.hair
	highlights = look.streaks
	silver = fx.grisalho
	puff = clampf(float(fx.volume) * 0.016 + float(fx.topo) * 0.012, -0.012, 0.026)
	curl = fx.onda
	soft = fx.soltura
	part = 0.22 * float(body.part_side) if style == "risca_lateral" else 0.0
	part += 0.39 * float(fx.lado) + rng.randf_range(-0.09, 0.09)
	if style in SHORT or style in LONG or style in CURL or style == "puxado":
		hairline = j.get("front_roots", PackedVector3Array())
	var before := dst.verts.size()
	if style == "puxado":
		if str(fx.gen).begins_with("coque:"):
			_knot()
			_hairline()
		return dst.verts.size() - before
	var locks := roundi(lerpf(149.0, 258.0, fx.densidade))
	if style in CURL: locks += 225
	if fx.id in ["high_top", "taper_cacheado", "burst_fade"]: locks += 95
	var bangs := 0
	if fx.id in ["pixie_lateral", "wolf_cut", "franja_cortina", "bob_frances", "crop_reto", "butterfly"] or style == "franja":
		bangs = roundi(lerpf(92.0, 139.0, fx.densidade))
	for i in locks + bangs:
		var f := (i + rng.randf()) / locks
		var guide: PackedVector3Array
		if i >= locks:
			guide = _fringe((i - locks + rng.randf()) / bangs)
		elif style in CURL:
			guide = _ringlet(f, i)
		elif style in LONG:
			guide = _parted(f * 2.0 if f < 0.5 else (f - 0.5) * 2.0, 1.0 if f < 0.5 else -1.0)
		else:
			guide = _swept(f)
		if guide.size() < 3: continue
		if style not in CURL:
			for k in guide.size():
				var top := smoothstep(0.0, 0.072, guide[k].y - c.y)
				var gap := 0.001 + top * (0.005 + 0.006 * curl) + 0.0015 * sin(f * 55.0)
				guide[k] = scalp.above(guide[k], gap)
		var shade := base.darkened(rng.randf_range(0.0, 0.08)).lightened(0.048)
		if i % 5 == 0: shade = base.lightened(rng.randf_range(0.024, 0.099))
		if rng.randf() < silver * 0.78:
			shade = base.lerp(Color("bdb9ad"), rng.randf_range(0.39, 0.83))
		if str(fx.tinta) == "luzes" and highlights != base and i % 4 == 0:
			shade = shade.lerp(highlights, 0.74)
		var span := rng.randf_range(0.00091, 0.00261) if style not in CURL else rng.randf_range(0.00104, 0.00308)
		span *= lerpf(0.68, 1.29, fx.espessura)
		var lod := 3 if i % 6 == 0 else (1 if i % 2 == 0 else 0)
		if style in CURL:
			var inner := guide.duplicate()
			for k in inner.size():
				var d := (inner[k] - c).normalized()
				inner[k] -= d * 0.008 * sin(PI * k / (inner.size() - 1))
				inner[k].x += 0.0022 * sin(float(i) + 0.32 * k)
			_ribbon(inner, span * 1.48, shade.darkened(0.2), lod, false)
			_ribbon(guide, span, shade.darkened(0.058), lod, false)
		else:
			_ribbon(guide, span, shade, lod, false)
		if i % 2 == 0 or rng.randf() < soft or style in SHORT:
			_ribbon(guide, rng.randf_range(0.000082, 0.00026), shade.lightened(0.05), 0, true)
	if style in LONG or style in SHORT or style in CURL:
		_hairline()
	if style in SHORT and fx.raspa != "moicano":
		_temples()
	return dst.verts.size() - before


func _hairline() -> void:
	if hairline.size() < 4: return
	var count := mini(roundi(lerpf(132.0, 246.0, fx.densidade)), hairline.size() * 3)
	for i in count:
		var anchor := hairline[i % hairline.size()]
		if anchor.y < c.y - 0.028 or Hair.shaved(anchor, body, fx) > 0.38: continue
		var n := (anchor - c).normalized()
		var side := signf(anchor.x - 0.056 * part)
		var tilt := 0.31 * sin(anchor.x * 107.0 + 0.72)
		var sweep := 0.09 * side + tilt + 0.11 * part
		if style in LONG: sweep += side * 0.78
		var delta := Vector3(sweep, 1.0, -0.48).slide(n).normalized()
		var across := n.cross(delta)
		var length := rng.randf_range(0.027, 0.066)
		var lift := rng.randf_range(0.003, 0.01)
		if style in CURL: length *= 0.56
		anchor += across * rng.randf_range(-0.0022, 0.0022)
		var curve := PackedVector3Array()
		var shade := base.lightened(rng.randf_range(0.014, 0.072))
		if rng.randf() < silver: shade = shade.lerp(Color("b8b5a8"), 0.68)
		for k in 10:
			var t := k / 9.0
			var dir := (anchor - c + delta * t * length).normalized()
			var gap := 0.002 + lift * sin(t * PI)
			var pt := c + dir * (scalp.radius(dir) + gap)
			if style in CURL:
				pt += 0.0028 * t * (across * sin(t * 9.5) + n * cos(t * 9.5))
			curve.append(anchor.lerp(pt, smoothstep(0.0, 0.19, t)))
		_ribbon(curve, rng.randf_range(0.00062, 0.00168), shade, 1 if i % 4 == 0 else 0, false)
		if i % 3 == 0 or rng.randf() < soft * 0.64:
			_ribbon(curve, rng.randf_range(0.00008000000000000001, 0.00016), shade.lightened(0.036), 0, true)


func _knot() -> void:
	var sites := Hair.knot_sites(scalp, fx)
	for site: Array in sites:
		var at: Vector3 = site[0]
		var radius: float = site[1]
		var axis := (at - c).normalized()
		var right := axis.cross(Vector3.BACK if absf(axis.z) < 0.86 else Vector3.UP).normalized()
		var top := axis.cross(right).normalized()
		var count := roundi(216.0 + fx.densidade * 103.0)
		for i in count:
			var root: Vector3
			if i % 3 != 0 and not hairline.is_empty():
				root = hairline[rng.randi_range(0, hairline.size() - 1)]
			else:
				root = scalp.roots[rng.randi_range(0, scalp.roots.size() - 1)][0]
			if sites.size() > 1 and signf(root.x) != signf(at.x): continue
			if Hair.shaved(root, body, fx) > 0.4: continue
			var n := (root - c).normalized()
			if n.dot(axis) > 0.93: continue
			var curve := PackedVector3Array()
			var phase := rng.randf() * TAU
			var lift := rng.randf_range(0.003, 0.009)
			var shade := base.darkened(rng.randf_range(0.02, 0.18)).lightened(rng.randf_range(0.036, 0.092))
			if rng.randf() < silver: shade = shade.lerp(Color("d5d3c9"), 0.51)
			if i % 5 == 0 and fx.tinta == "luzes": shade = shade.lerp(highlights, 0.6)
			for k in 16:
				var t := k / 15.0
				var dir := n.slerp(axis, t).normalized()
				dir = dir.rotated(axis, (0.17 + 0.055 * sin(phase)) * sin(t * PI))
				var gap := 0.0034 + lift * sin(PI * t) + 0.024 * pow(t, 7)
				var pt := c + dir * (scalp.radius(dir) + gap)
				pt = root.lerp(pt, smoothstep(0.0, 0.11, t))
				curve.append(pt)
			_ribbon(curve, 0.00194, shade, 3 if i % 5 == 0 else 1 if i % 2 == 0 else 0, false)
			if i % 2 == 0: _ribbon(curve, 0.00019, shade.lightened(0.08), 0, true)
		for i in 94:
			var phase := TAU * (i + rng.randf()) / 94.0
			var gap := rng.randf_range(0.91, 1.17) * radius
			var curve := PackedVector3Array()
			var shade := base.darkened(0.12).lightened(rng.randf_range(0.005, 0.086))
			if i % 7 == 0 and fx.tinta == "luzes": shade = shade.lerp(highlights, 0.6)
			for k in 24:
				var t := k / 23.0
				var ang := phase + 4.9 * t + 0.32 * sin(4.8 * t + phase)
				var lat := lerpf(-1.22, 1.49, t)
				var surface := (right * cos(ang) + top * sin(ang)) * cos(lat) + axis * sin(lat) * 0.88
				curve.append(at + surface * gap + axis * 0.0031 * sin(2.0 * ang + phase))
			_ribbon(curve, 0.0027, shade, 3 if i % 5 == 0 else 1, false)
			if i % 2 == 0: _ribbon(curve, 0.00016, shade.lightened(0.045), 0, true)


func _temples() -> void:
	var stride := maxi(1, scalp.roots.size() / 760)
	for i in range(0, scalp.roots.size(), stride):
		var row: Array = scalp.roots[i]
		var root: Vector3 = row[0]
		var n: Vector3 = row[1]
		var side := signf(root.x)
		if n.x * side < 0.44 or n.y < -0.28 or root.y > c.y + 0.066: continue
		var fade := Hair.shaved(root, body, fx)
		var direction := Vector3(0, -0.42, -1.0).slide(n).normalized()
		if direction.length_squared() < 0.75: continue
		var length := lerpf(0.031, 0.006, fade) * rng.randf_range(0.72, 1.21)
		var lift := (0.0045 + 0.5 * puff) * rng.randf_range(0.6, 1.3) * (1.0 - 0.82 * fade)
		var shade := base.darkened(0.07).lightened(0.032)
		if rng.randf() < silver * 0.72: shade = shade.lerp(Color("bdb9ad"), 0.62)
		var guide := PackedVector3Array()
		for q in 7:
			var t := q / 6.0
			var d := root + direction * length * t
			var offset := 0.0017 + lift * sin(t * PI) - length * length * 5.6 * t * t
			guide.append(d + n * offset)
		_ribbon(guide, lerpf(0.0016, 0.00036, fade), shade, 1 if i % 3 == 0 else 0, false)
		if i % 2 == 0: _ribbon(guide, 0.00018, shade.lightened(0.08), 0, true)


func _fringe(u: float) -> PackedVector3Array:
	var side := -1.0 if u < 0.5 else 1.0
	var x := u * 2.0 - 1.0
	var edge := absf(x)
	var dx := rng.randf_range(-0.005, 0.006) + 0.0035 * sin(31.0 * u)
	var eye: Vector3 = body.eye_center
	var arc := rng.randf_range(0.0, 0.009)
	var sy := 0.037 + dx + 0.003 * sin(u * 29.0)
	var ex := x * 0.067
	var rx := x * 0.048
	var lift := 0.0
	match fx.id:
		"bob_frances":
			sy = 0.022 + dx + 0.003 * cos(u * 20.0) - 0.033 * pow(edge, 8.0)
			rx *= 0.69
		"pixie_lateral":
			ex = lerpf(-0.036, 0.077, u)
			rx = lerpf(-0.053, 0.024, u)
			sy = 0.055 - 0.038 * u + dx - 0.037 * pow(u, 8.0)
			lift = 0.009
		"wolf_cut", "franja_cortina", "butterfly":
			rx = x * 0.023 + 0.015 * part
			var spread := 0.026 if fx.id == "butterfly" else 0.007 if fx.id == "franja_cortina" else 0.001
			ex = side * lerpf(spread, 0.089, pow(edge, 0.79))
			sy = 0.04 + dx - 0.092 * pow(edge, 1.64)
			lift = 0.012
	var width := 1.0 - smoothstep(0.046, 0.073, absf(ex))
	var root := c + Vector3(rx, r.y * sqrt(maxf(0.08, 0.97 - pow(rx / r.x, 2.0))), r.z * 0.2)
	if absf(ex) < 0.048: sy = maxf(sy, 0.017 + dx)
	var tip := eye + Vector3(ex, sy, 0.017 + arc - 0.031 * (1.0 - width))
	if fx.id in ["wolf_cut", "franja_cortina", "butterfly"]:
		tip.x += 0.009 * side * sin(TAU * edge)
		tip.z += 0.007 * sin(PI * edge)
	var a := Vector3(rx, c.y + r.y + 0.016 + lift + arc, eye.z + 0.009)
	var b := Vector3(ex * 0.86, eye.y + 0.08 + lift, eye.z + 0.036 + arc - 0.011 * (1.0 - width))
	var guide := PackedVector3Array()
	for i in 17:
		var t := i / 16.0
		var v := root.bezier_interpolate(a, b, tip, t)
		v.x += dx * sin(PI * t) + 0.004 * curl * sin(7.0 * t + 11.0 * u)
		v.z += 0.003 * sin(33.0 * u + 6.0 * t)
		if fx.id == "pixie_lateral":
			v.x -= 0.019 * sin(PI * t)
		elif fx.id in ["wolf_cut", "franja_cortina", "butterfly"]:
			v.x -= 0.003 * side * sin(PI * t)
			v.z += 0.008 * sin(PI * t)
			if edge < 0.23:
				var cross := 1.0 - smoothstep(0.0, 0.23, edge)
				v.x -= cross * side * 0.006 * sin(PI * t)
				v.y += cross * 0.003 * sin(PI * t)
		v.x += dx * 0.65 * sin(3.5 * t + u * 21.0)
		v.y += t * dx * 0.35
		guide.append(v)
	return guide


func _parted(u: float, side: float) -> PackedVector3Array:
	var guide := PackedVector3Array()
	var phase := 17.0 * u + rng.randf_range(-0.34, 0.34)
	var split := part + 0.023 * sin(phase) - side * rng.randf_range(0.038, 0.123)
	var angle := lerpf(0.36, 2.59, pow(u, 1.29))
	if fx.id in ["bob_frances", "wolf_cut", "franja_cortina", "butterfly"]:
		angle += (0.29 if fx.id == "bob_frances" else 0.062) * (1.0 - smoothstep(0.0, 0.28, u))
	var lift := maxf(0.005, 0.016 + puff + rng.randf_range(-0.003, 0.007))
	var bias := sin(phase) * 0.08
	var tail := 0.29 if style in ["longo", "ondulado"] else 0.135
	tail *= clampf(1.0 + float(fx.comp) * 0.74, 0.32, 1.48) * rng.randf_range(0.74, 1.05)
	if fx.id == "bob_frances": tail = 0.104 + 0.012 * (1.0 - u) + 0.005 * sin(phase)
	if fx.id == "butterfly": tail *= 0.56 + 0.4 * smoothstep(0.01, 0.43, u) + 0.09 * sin(29.0 * u)
	if fx.id == "wolf_cut": tail *= 0.78 + 0.21 * sin(38.0 * u) + 0.26 * u
	if u < 0.078 and fx.id != "bob_frances" and style not in ["chanel", "franja"]:
		tail *= rng.randf_range(0.43, 0.92)
	if fx.raspa in ["esq", "lados"] and side > 0 or fx.raspa in ["dir", "lados"] and side < 0:
		return guide
	for q in 10:
		var t := q / 9.0
		var turn := lerpf(split, side * (PI * 0.5 + bias), t)
		var a := lerpf(angle, lerpf(0.84, 2.93, pow(u, 1.05)), smoothstep(0.0, 0.99, t))
		if u < 0.2: a += 0.035 * sin(t * PI)
		var n := Vector3(sin(turn) * sin(a), cos(turn) * sin(a), cos(a))
		var loft := lift * (0.22 + 0.78 * smoothstep(0.0, 0.25, t) + 0.2 * sin(PI * t))
		loft += sin(5.0 * t + phase) * 0.004 * curl
		var p := c + r * n + n * loft
		p.z += (0.011 + 0.009 * sin(PI * t)) * maxf(0.0, n.z)
		guide.append(p)
	var edge := guide[-1]
	for q in range(1, 14):
		var t := q / 13.0
		var p := edge + Vector3(side * 0.004 * t, -tail * t, -0.014 * t)
		var k := smoothstep(0.0, 0.25, t)
		p.x += side * k * (0.003 + 0.014 * curl) * sin(phase * 0.31 + tail * t * 43.0)
		p.z += k * (0.004 + 0.01 * curl) * cos(phase * 0.24 + tail * t * 38.0)
		var front := u < (0.16 if fx.id in ["wolf_cut", "butterfly"] else 0.13)
		if fx.id == "bob_frances":
			p.x -= 0.017 * side * smoothstep(0.57, 1.0, t)
			p.z += 0.015 * smoothstep(0.56, 1.0, t)
		elif front:
			p.z = lerpf(p.z, 0.104, smoothstep(0.09, 0.211, tail * t))
			p.x = lerpf(p.x, side * (0.084 + 0.01 * sin(phase)), smoothstep(0.086, 0.21, tail * t))
			if fx.id in ["wolf_cut", "butterfly", "escova_longa"]:
				p.x += side * (0.009 + 0.012 * curl) * sin(36.0 * tail * t + phase * 0.42) * smoothstep(0.013, 0.095, tail * t)
		else:
			p.z = lerpf(p.z, minf(-0.127, p.z - 0.018), smoothstep(0.032, 0.186, tail * t))
			p.x *= 1.0 - 0.12 * smoothstep(0.03, 0.17, tail * t)
			if fx.id in ["wolf_cut", "butterfly", "escova_longa"]:
				p.x *= 1.0 + 0.18 * smoothstep(0.03, 0.17, tail * t)
		if fx.id == "escova_longa": p.x -= side * 0.021 * smoothstep(0.77, 1.0, t)
		guide.append(p)
	return guide


func _swept(u: float) -> PackedVector3Array:
	var guide := PackedVector3Array()
	var side := u * 2.0 - 1.0
	var peak := style == "topete"
	var brush := 0.38 if style == "risca_lateral" else (0.23 if peak else 0.14)
	if fx.id == "slick_back": brush = 0.01
	if fx.raspa == "moicano": side *= 0.32
	elif fx.raspa == "lados": side *= 0.71
	var start := 0.23 - 0.34 * pow(absf(side), 3) + rng.randf_range(-0.055, 0.074)
	var height := maxf(0.004, (0.025 if peak else 0.012) + puff + rng.randf_range(-0.004, 0.009))
	var x0 := asin(side * 0.964)
	var stop := rng.randf_range(1.59, 2.87)
	if fx.id == "bro_flow": stop = 2.89 + 0.66 * absf(side)
	if fx.id == "slick_back": stop = 2.83 + 0.19 * sin(u * 6.0)
	var lock := rng.randf_range(-0.056, 0.054)
	var anchor := c + r * Vector3(sin(x0), sin(start) * cos(x0), cos(start) * cos(x0))
	var sum := Vector3.ZERO
	var weight := 0.0
	for entry in hairline:
		var d := (entry - anchor) * Vector3(1.2, 0.27, 0.4)
		if d.length_squared() > 0.00066: continue
		var w := 1.0 / pow(0.000017 + d.length_squared(), 1.6)
		sum += entry * w
		weight += w
	if weight > 0.0:
		var line := sum / weight
		anchor = Vector3(lerpf(line.x, anchor.x, 0.43), line.y, line.z)
		anchor.y += rng.randf_range(-0.005, 0.002)
		anchor += (anchor - c).normalized() * 0.00035
	for q in 17:
		var t := pow(q / 16.0, 1.36)
		var a := lerpf(start, stop, t)
		var sweep := sin(PI * pow(t, 0.77))
		var x := x0 + sweep * (float(body.part_side) * brush + part + lock) * (1.0 - 0.72 * absf(side))
		var n := Vector3(sin(x), sin(a) * cos(x), cos(a) * cos(x))
		var raised := height * smoothstep(0.0, 0.3, t) * (1.0 - 0.76 * smoothstep(0.47, 1.0, t))
		raised *= 1.0 - 0.36 * absf(side)
		var bed := lerpf(-0.005, 0.004, smoothstep(0.0, 0.19, t))
		var p := c + r * n + n * (bed + raised)
		p.z += 0.009 * sin(PI * minf(1.0, 3.0 * t)) * cos(x)
		p.z += 0.003 * cos(a) * cos(x)
		p.x += 0.005 * curl * sin(11.0 * t + 22.0 * u)
		p.x += 0.0025 * sin(43.0 * u + 7.0 * t)
		var entry := anchor + Vector3(0.012 * float(body.part_side) * t, 0.18 * t, 0.033 * t)
		var q0 := entry.lerp(p, smoothstep(0.03, 0.21, t))
		q0.y = lerpf(maxf(q0.y, anchor.y + 0.071 * t), q0.y, smoothstep(0.07, 0.32, t))
		if fx.id == "bro_flow":
			q0.y -= smoothstep(0.5, 1.0, t) * (0.024 + 0.053 * absf(side))
			q0.x += side * 0.015 * sin(9.7 * t + u * 4.0) * smoothstep(0.45, 0.78, t)
		guide.append(q0)
	return guide


func _ringlet(u: float, i: int) -> PackedVector3Array:
	var guide := PackedVector3Array()
	var a := float(i) * 2.399963
	var y := u * 1.23 - 0.23
	var w := sqrt(1.0 - y * y)
	var dir := Vector3(w * cos(a), y, w * sin(a))
	var threshold := smoothstep(0.0, 0.85, dir.z) * 0.37 - 0.07
	if fx.id == "high_top": threshold = maxf(0.14, threshold - 0.024)
	if y < threshold: return guide
	if Hair.shaved(c + dir * r, body, fx) > 0.5: return guide
	var fall := Vector3.DOWN.slide(dir)
	if fall.length_squared() < 0.03: fall = Vector3.FORWARD.slide(dir)
	fall = fall.normalized()
	var lateral := fall.cross(dir).normalized()
	var phase := rng.randf() * TAU
	var wind := rng.randf_range(0.93, 1.49) + 0.42 * curl
	var scale := maxf(0.68, 1.0 + float(fx.volume) * 0.32)
	var length := maxf(0.019 * scale, 0.025 + puff * 0.55) * rng.randf_range(0.81, 1.19)
	var width := rng.randf_range(0.0032, 0.0055) * scale
	var tip := rng.randf_range(0.018, 0.036) * scale
	if fx.id == "high_top":
		wind *= 1.54
		width *= 0.91
		tip *= 0.69
	if fx.id == "shag_cacheado":
		tip += 0.095 * (1.0 - smoothstep(0.0, 0.67, dir.z)) * (1.0 - smoothstep(0.2, 0.82, y))
		wind += 20.0 * tip
		width *= 1.34
	if fx.id == "taper_cacheado": length *= 0.52 + 0.87 * smoothstep(0.24, 0.91, y)
	if fx.id == "black_redondo":
		length += 0.019 + 0.029 * (1.0 - y)
		tip *= 1.42
	var bed := c + dir * r
	var clearance := 0.0
	var anchor := bed
	var nearest := INF
	for root: Array in scalp.roots:
		var delta := (root[0] as Vector3) - bed
		var dd := delta.length_squared()
		if dd < nearest:
			nearest = dd
			anchor = root[0]
		if dd > 0.0019: continue
		clearance = maxf(clearance, delta.dot(dir) - 16.0 * delta.slide(dir).length_squared())
	bed += dir * minf(clearance, 0.019)
	var front := smoothstep(0.24, 0.76, dir.z)
	var lift := front * smoothstep(0.17, 0.49, y)
	bed += dir * lift * 0.008
	var cap := smoothstep(0.32, 0.69, y) * smoothstep(-0.4, 0.55, dir.z)
	bed += dir * cap * 0.012
	for q in 20:
		var t := q / 19.0
		var angle := phase + t * TAU * wind + 0.28 * sin(t * 7.8)
		var blend := smoothstep(0.0, 0.24, t)
		var crown := 0.0016 + length * (0.85 - 0.15 * front) * sin(t * 2.64)
		var p := bed + dir * crown + fall * tip * t * (1.0 - front * 0.23)
		p += width * blend * (lateral * sin(angle) + dir * cos(angle))
		p += lateral * sin(phase) * 0.01 * t
		var forehead := front * (1.0 - smoothstep(0.36, 0.69, y))
		p.y += forehead * (0.018 - 0.012 * smoothstep(0.3, 1.0, t))
		if fx.id == "high_top":
			var high := c.y + r.y + 0.018 + 0.008 * sin(phase)
			var level := smoothstep(0.0, 0.58, t) * smoothstep(0.16, 0.68, y)
			p.y = lerpf(p.y, high, level) + sin(angle) * 0.006 * level
			p.x *= 1.0 - 0.086 * blend
			p.z = lerpf(p.z, c.z + (p.z - c.z) * 0.92, blend)
			p.x += 0.004 * sin(angle + 0.5) * blend
			p.z += 0.003 * cos(angle * 0.7) * blend
		var strand := anchor - dir * 0.0008 + dir * t * 0.112
		p = strand.lerp(p, smoothstep(0.0, 0.25, t))
		guide.append(p)
	return guide


func _ribbon(guide: PackedVector3Array, radius: float, tone: Color, lod: int, fine: bool) -> void:
	var start := output.verts.size()
	var distance := 0.0
	var across := Vector3.ZERO
	var coord := rng.randf()
	var scatter := rng.randf_range(-0.006, 0.006) if fine else 0.0
	var n := guide.size()
	var phase := rng.randf() * TAU
	var tip := tone.lightened(rng.randf_range(0.015, 0.068))
	for i in n:
		var u := float(i) / (n - 1)
		var p := guide[i]
		var tangent := (guide[mini(i + 1, n - 1)] - guide[maxi(0, i - 1)]).normalized()
		if i > 0: distance += p.distance_to(guide[i - 1])
		var normal := (p - c).normalized()
		if p.y < c.y: normal = Vector3(p.x, 0.0, p.z - c.z).normalized()
		var width := normal.cross(tangent)
		if width.length_squared() < 0.02: width = across.slide(tangent)
		if width.length_squared() < 0.001: width = Vector3.RIGHT
		width = width.normalized()
		if width.dot(across) < 0.0: width = -width
		if i > 0: width = width.lerp(across, 0.58).normalized()
		across = width
		var color := tone.lerp(tip, u)
		if fx.tinta != "luzes": color = Hair.tint(color, highlights, fx, p, body, u)
		color = color.darkened(0.19 * (1.0 - smoothstep(0.0, 0.32, u)))
		if fine:
			var lift := 0.0011 + soft * 0.0023 + 0.0006 * cos(phase + u * 5.0)
			var wave := scatter + 0.0016 * sin(6.1 * u + phase)
			p += (normal * lift + width * wave) * sin(u * PI)
		var root_end := 0.29 if style in SHORT else 0.14
		var profile := (0.037 + 0.963 * smoothstep(0.0, root_end, u)) * (1.0 - 0.98 * smoothstep(0.58 if style in CURL else 0.68, 1.0, u))
		if fine: profile = 0.78 + 0.12 * sin(phase + u * PI) - 0.64 * smoothstep(0.65, 1.0, u)
		var rib := radius * profile * (0.84 if style in CURL and not fine else 1.0)
		rib *= 1.0 + 0.09 * sin(15.0 * u + phase) + 0.063 * sin(23.0 * u + phase * 0.74)
		for side: float in [-1.0, 1.0]:
			var point := p + width * side * rib
			var norm := (normal + width * (0.41 * side + 0.155 * sin(phase + u * 6.0))).normalized()
			var idx := output.add(point, norm, color, Hair.M_HAIR, Vector2(coord + side * radius, distance), HEAD)
			output.uvs[idx].y = 16384.0
			output.set_custom(idx, Color(side, u, 1.0 if fine else 0.0, phase), Color(fx.brilho, fx.espessura, 0, 0))
		if i == 0: continue
		var k := start + 2 * i - 2
		output.tri_n(k, k + 1, k + 2, normal, lod)
		output.tri_n(k + 1, k + 3, k + 2, normal, lod)
