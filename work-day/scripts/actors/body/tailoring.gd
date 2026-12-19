extends RefCounted
## Acabamentos do MakeHuman. Mede a peça já vestida, para não depender de uma
## tabela de tamanhos e para manter o encaixe quando a pessoa muda no editor.

const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Bn = preload("res://scripts/actors/body/bones.gd")
const Wear = preload("res://scripts/actors/body/wear.gd")


static func shirt(o: MO, start: int, j: Dictionary, neck: Vector3, piece: Dictionary, style: Dictionary, tie: bool) -> void:
	if not piece.get("colarinho", false):
		return
	var h := float(j["H"])
	var polo := str(piece.get("gola", "")) == "polo"
	var col: Color = style["col"]
	var mat: int = style["mat"]
	var front := PackedInt32Array()
	for i in range(start, o.verts.size()):
		var p := o.verts[i]
		if absf(p.x) < h * 0.06 and p.z > neck.z and o.norms[i].z > 0.15:
			front.append(i)
	# A dobra acompanha o pescoço. As pontas assentam no tecido à frente do peito.
	var radius := clampf(float(j["sh_x"]) * 0.38, h * 0.034, h * 0.047)
	var rows := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for k in 37:
		var angle := lerpf(0.24, TAU - 0.24, k / 36.0)
		var outward := Vector3(sin(angle), 0, cos(angle))
		var f := smoothstep(0.0, 1.0, outward.z)
		var y := neck.y + h * (0.023 - f * 0.032)
		var fold := Vector3(0, y, neck.z) + outward * radius
		var tip := fold + outward * h * (0.009 + 0.009 * f)
		tip.y -= h * (0.023 + f * (0.012 if polo else 0.023))
		tip.x += signf(outward.x) * f * h * 0.016
		if f > 0.1:
			var chest := HumanBuilder._front_at(o.verts, front, tip.y, tip.x, h)
			if chest.is_finite():
				tip.z = lerpf(tip.z, chest.z + 0.004 * h, smoothstep(0.1, 0.7, f))
			var throat := HumanBuilder._front_at(o.verts, front, y - 0.012 * h, fold.x, h)
			if throat.is_finite():
				fold.z = lerpf(fold.z, throat.z + 0.003 * h, f)
		var bw := [[Bn.PEITO, 0.65], [Bn.PESCOCO, 0.35]]
		var u := angle * radius
		rows[0].append(o.add(fold - h * (outward * 0.005 + Vector3.UP * 0.024), outward, col.darkened(0.13), mat, Vector2(u, -0.03), bw))
		rows[1].append(o.add(fold, outward + Vector3.UP, col.lightened(0.05), mat, Vector2(u, 0), bw))
		rows[2].append(o.add(tip, outward + Vector3.UP * 0.38, col, mat, Vector2(u, 0.05), [[Bn.PEITO, 1.0]]))
	o.grid(rows, false, false)
	if tie:
		return
	var count := int(piece.get("botoes", 0))
	var waist := float(j["waist"])
	var last := neck.y - 0.095 * h if polo else waist + 0.016 * h
	for b in count:
		var y := lerpf(neck.y - h * 0.051, last, float(b) / maxi(1, count - 1))
		var point := HumanBuilder._front_at(o.verts, front, y, 0, h)
		if not point.is_finite():
			continue
		var blend := smoothstep(waist, float(j["chest"]), y)
		var bw := [[Bn.COLUNA, 1.0 - blend], [Bn.PEITO, blend]]
		HumanBuilder._blob(o, Vector3(0, y, point.z + h * 0.001), h * Vector3(0.0035, 0.0035, 0.0014), col.lerp(Color.IVORY, 0.68), Wear.M_RUBBER, bw, 3, 8)


## O couro segue a própria calça no shader, sem atravessá-la ao sentar.
static func buckle_on(o: MO, start: int, y: float, h: float, metal: Color) -> void:
	var front := PackedInt32Array()
	for i in range(start, o.verts.size()):
		if o.norms[i].z > 0.25:
			front.append(i)
	var point := HumanBuilder._front_at(o.verts, front, y, 0.0, h)
	if not point.is_finite():
		return
	var buckle := point + Vector3.BACK * h * 0.003
	var bw := [[Bn.RAIZ, 0.65], [Bn.COLUNA, 0.35]]
	var size := Vector3(0.016, 0.011, 0.002) * h
	for s: int in [-1, 1]:
		HumanBuilder._blob(o, buckle + Vector3.UP * s * size.y, Vector3(size.x, size.z, size.z), metal, Wear.M_METAL, bw, 3, 8)
		HumanBuilder._blob(o, buckle + Vector3.RIGHT * s * size.x, Vector3(size.z, size.y, size.z), metal, Wear.M_METAL, bw, 3, 8)
