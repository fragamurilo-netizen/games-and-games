class_name RiderHelmet
## Capacete de quem anda de moto: casco liso com queixeira e viseira, preso ao osso da cabeça.
## `aberto` = sem queixeira, de scooter. A malha é uma por modelo e cor; o tamanho segue a cabeça.

const COLORS := ["#101114", "#101114", "#e9eaea", "#9d1f24", "#5b6067", "#1f3f73", "#c9ccd0"]

static var _meshes: Dictionary = {}


## Põe (ou mantém) o capacete neste corpo. `seed_v` escolhe a cor da pessoa.
static func put_on(body: Node3D, seed_v: int, open := false, color := "") -> void:
	var sk := body.get_node_or_null("esqueleto") as Skeleton3D
	if sk == null or sk.has_node("capacete") or not body.has_meta("j"):
		return
	var j: Dictionary = body.get_meta("j")
	var tint := color if color != "" else String(COLORS[absi(seed_v) % COLORS.size()])
	var att := BoneAttachment3D.new()
	att.name = "capacete"
	att.bone_idx = HumanBuilder.CABECA
	sk.add_child(att)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(Color(tint), open)
	var hh := float(j.get("head_h", 0.23))
	mi.scale = Vector3.ONE * hh
	mi.position = HumanBuilder.head_center(j) - sk.get_bone_global_rest(HumanBuilder.CABECA).origin
	att.add_child(mi)


static func take_off(body: Node3D) -> void:
	var sk := body.get_node_or_null("esqueleto") as Skeleton3D
	var att := sk.get_node_or_null("capacete") if sk else null
	if att:
		sk.remove_child(att)
		att.queue_free()


## Medidas em alturas de cabeça, com a origem no centro da cabeça.
static func _mesh(color: Color, open: bool) -> ArrayMesh:
	var key := "%s|%s" % [color.to_html(), open]
	if _meshes.has(key):
		return _meshes[key]
	var b := MeshBatch.new()
	var paint := Mats.painted(color, 0.22, 0.1, 0.9)
	var trim := Mats.painted(Color(0.03, 0.03, 0.033), 0.7)
	var visor := Mats.painted(Color(0.025, 0.03, 0.036), 0.05, 0.35)
	var cols := 48
	var rows := 26
	# grade em volta da cabeça: azimute (0 = frente) e altura; a abertura do rosto fica sem casco
	for r in rows:
		for c in cols:
			var a0 := TAU * c / cols
			var a1 := TAU * (c + 1) / cols
			var e0 := lerpf(-0.98, PI * 0.5, r / float(rows))
			var e1 := lerpf(-0.98, PI * 0.5, (r + 1) / float(rows))
			if _hole((a0 + a1) * 0.5, (e0 + e1) * 0.5, open):
				continue
			_patch(b, a0, a1, e0, e1, 1.0, paint)
			_patch(b, a0, a1, e0, e1, 0.93, trim, true)
	var lo := -0.30 if not open else -0.10
	var hi := 0.42
	for r in 8:
		for c in 20:
			var a0 := lerpf(-1.22, 1.22, c / 20.0)
			var a1 := lerpf(-1.22, 1.22, (c + 1) / 20.0)
			if not open:
				_patch(b, a0, a1, lerpf(lo, hi, r / 8.0), lerpf(lo, hi, (r + 1) / 8.0), 1.012, visor)
	# borracha da base, pivôs da viseira e entradas de ar
	var ring := PackedVector3Array()
	var rad := PackedFloat32Array()
	for c in 49:
		ring.append(_at(TAU * c / 48.0, -0.98, 0.985))
		rad.append(0.030)
	if not open:
		b.tube(ring, rad, trim, Color.WHITE, 6)
		b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.35), _at(0.0, -0.62, 1.0)), Vector3(0.22, 0.05, 0.03), 0.012, trim)
	for s: float in [-1.0, 1.0]:
		b.sphere(Transform3D(Basis.IDENTITY, _at(s * 1.30, 0.06, 1.0)), Vector3(0.035, 0.085, 0.085), trim, Color.WHITE, 6, 14)
		b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.75), _at(s * 0.32, 0.88, 1.0)), Vector3(0.10, 0.03, 0.16), 0.014, trim)
	if open:
		# pala curta
		for c in 14:
			var a0 := lerpf(-0.95, 0.95, c / 14.0)
			var a1 := lerpf(-0.95, 0.95, (c + 1) / 14.0)
			var p0 := _at(a0, 0.50, 1.0)
			var p1 := _at(a1, 0.50, 1.0)
			var o0 := p0 + Vector3(sin(a0) * 0.05, 0.015, 0.22 * cos(a0))
			var o1 := p1 + Vector3(sin(a1) * 0.05, 0.015, 0.22 * cos(a1))
			b.quad(p0, p1, o1, o0, Vector3.UP, trim)
			b.quad(p0 - Vector3(0, 0.015, 0), p1 - Vector3(0, 0.015, 0), o1, o0, Vector3.DOWN, trim)
	var mesh := b.commit()
	_meshes[key] = mesh
	return mesh


static func _hole(a: float, e: float, open: bool) -> bool:
	var az := absf(wrapf(a, -PI, PI))
	if open:
		return az < 1.15 and e < 0.46
	return az < 1.15 and e > -0.24 and e < 0.38


## Ponto do casco: mais comprido para trás, queixeira saliente na frente e embaixo.
static func _at(a: float, e: float, k: float) -> Vector3:
	var az := absf(wrapf(a, -PI, PI))
	var front := cos(az)
	var chin := smoothstep(0.0, -0.75, e) * smoothstep(0.35, 1.0, front)
	var rx := 0.585
	var rz := 0.660 if front > 0.0 else 0.690
	var ry := 0.660
	var tuck := 1.0 - 0.16 * smoothstep(-0.35, -0.98, e)
	var ce := pow(maxf(cos(e), 0.0), 0.86)
	return Vector3(sin(a) * rx * ce * tuck, sin(e) * ry + 0.02, cos(a) * rz * ce * tuck * (1.0 + 0.22 * chin)) * k


static func _patch(b: MeshBatch, a0: float, a1: float, e0: float, e1: float, k: float, mat: Material, inner := false) -> void:
	var ring0 := PackedVector3Array([_at(a0, e0, k), _at(a1, e0, k)])
	var ring1 := PackedVector3Array([_at(a0, e1, k), _at(a1, e1, k)])
	var s := b._s(mat)
	var idx: Array[int] = []
	for q: Vector2 in [Vector2(a0, e0), Vector2(a1, e0), Vector2(a1, e1), Vector2(a0, e1)]:
		var h := 0.004
		var du := _at(q.x + h, q.y, k) - _at(q.x - h, q.y, k)
		var dv := _at(q.x, minf(q.y + h, 1.565), k) - _at(q.x, q.y - h, k)
		var n := du.cross(dv)
		var pt := _at(q.x, q.y, k)
		n = pt.normalized() if n.length_squared() < 1e-12 else n.normalized()
		if n.dot(pt) < 0.0:
			n = -n
		idx.append(b._vert(s, pt, -n if inner else n, Color.WHITE))
	var face := ((ring0[1] - ring0[0]).cross(ring1[0] - ring0[0]))
	if face.length_squared() < 1e-14:
		face = ring0[0]
	if face.dot(ring0[0]) < 0.0:
		face = -face
	if inner:
		face = -face
	b._tri_idx(s, idx[0], idx[1], idx[2], face)
	b._tri_idx(s, idx[0], idx[2], idx[3], face)
