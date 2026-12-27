extends Node


const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Body = preload("res://scripts/reality/view/avatar_body.gd")
const B = preload("res://scripts/actors/body/bones.gd")
const STYLES := ["coque", "coque_alto", "dois_coques", "coque_baixo", "samurai", "cacheado", "topete", "franja_cortina"]
var errors := 0


func check(ok: bool, what: String) -> void:
	if ok: return
	if errors < 8: push_error(what)
	errors += 1


func _ready() -> void:
	Wardrobe.data()
	HumanBuilder.warm_up()
	if not Body.available():
		push_error("Dados de MakeHuman indisponíveis")
		get_tree().quit(2)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 441
	var p := Wardrobe.random_looks("f", 37, rng)
	p.cabeca = ""
	p.cabelo_fx = {}
	var lower := 0
	var upper := 0
	var box := AABB(Body._base[Body._lip_indices[0]], Vector3.ZERO)
	for i in Body._lip_indices: box = box.expand(Body._base[i])
	for i in Body._lip_indices:
		var delta: Vector3 = Body._base[i] - box.get_center()
		if absf(delta.x) > 0.005: continue
		if delta.y < -0.001 and Body._lower_lip[i] > 0.48: lower += 1
		if delta.y > 0.003 and Body._lower_lip[i] < 0.01: upper += 1
	check(lower >= 6 and upper >= 6, "lábio inferior acompanha a mandíbula sem arrastar o superior")
	var bounds := []
	for idx in STYLES.size():
		var tag: String = STYLES[idx]
		var gain := -0.67 if idx % 2 == 0 else 0.67
		p.cabelo = tag
		for key: String in ["nariz_ponta", "nariz_larg", "mandibula", "olhos_dist", "queixo"]:
			p.rosto[key] = gain
		for key: String in ["nariz_proj", "assim_olho", "maxilar_ang"]:
			p.formas[key] = gain
		var raw := Body.build_arrays(p)
		var geom: Array = raw.surfaces[0].arrays
		var left: Vector3 = raw.bones[B.OLHO_E]
		var right: Vector3 = raw.bones[B.OLHO_D]
		var center := (left + right) * 0.5
		var ratio: float = (center.y - raw.j.shoulder) / raw.j.H
		check(ratio > 0.092 and ratio < 0.151, "altura relativa do pescoço")
		var nose := 0.0
		var jaw := 0.0
		var uv: PackedVector2Array = geom[Mesh.ARRAY_TEX_UV]
		var points: PackedVector3Array = geom[Mesh.ARRAY_VERTEX]
		var enamel := 0
		var tongue := 0
		for item: Vector2 in uv:
			if item.x == 18.0: enamel += 1
			if item.x == 19.0: tongue += 1
		check(enamel > 40 and tongue > 20, "arcada e língua")
		for i in points.size():
			if int(uv[i].y) & 4096 == 0: continue
			var d := points[i] - center
			if absf(d.x) < 0.019 and absf(d.y + 0.034) < 0.018: nose = maxf(nose, d.z)
			if d.z > -0.042 and absf(d.y + 0.078) < 0.005: jaw = maxf(jaw, absf(d.x))
		var measures := Vector4(jaw * 2.0, nose, left.x - right.x, left.y - right.y)
		bounds.append(measures)
		check(raw.j.guide_vertices > 500, "penteado " + tag)
		var fibers: Array = raw.surfaces[-1].arrays
		var roots: PackedVector3Array = fibers[Mesh.ARRAY_VERTEX]
		for i in int(raw.j.guide_vertices):
			check(roots[i].is_finite() and roots[i].distance_to(center) < 0.6, "posição " + tag)
		print(tag, "  [maxilar, nariz, olhos, desnível] mm ", measures * 1000.0, "  fibras ", raw.j.guide_vertices)
	var difference: Vector4 = bounds[1] - bounds[0]
	check(difference.x > 0.004 and difference.y > 0.001, "resposta do maxilar e da ponta nasal")
	check(difference.z > 0.001 and absf(difference.w) > 0.0005, "distância e inclinação das órbitas")
	_beard(Wardrobe.random_looks("m", 56, rng))
	print("Rosto, pescoço, cabelo e barba. Erros ", errors)
	get_tree().quit(1 if errors else 0)


func _beard(p: Dictionary) -> void:
	p.cabeca = ""
	p.cabelo = "raspado"
	p.barba_comp = 0.0
	var counts := []
	for row: Array in [["nenhuma", 1.0], ["rala", 0.51], ["cheia", 0.24], ["cheia", 0.92], ["bigode", 0.9]]:
		p.barba = row[0]
		p.barba_densidade = row[1]
		var raw := Body.build_arrays(p)
		var amount: int = raw.j.fios_barba
		counts.append(amount)
		var geom: Array = raw.surfaces[0].arrays
		var uv: PackedVector2Array = geom[Mesh.ARRAY_TEX_UV]
		var points: PackedVector3Array = geom[Mesh.ARRAY_VERTEX]
		var weights: PackedFloat32Array = geom[Mesh.ARRAY_WEIGHTS]
		var short := 0
		for i in uv.size():
			if uv[i].x != 9.0: continue
			short += 1
			var total := 0.0
			for k in 4: total += weights[4 * i + k]
			check(points[i].is_finite() and is_equal_approx(total, 1.0), "raiz da barba")
		check(short >= amount * 3, "triângulos da penugem")
		var middle: PackedInt32Array = raw.surfaces[0].lods[0.0028]
		var first := points.size() - int(raw.j.detail_vertices) - 3 * amount
		for vertex in middle:
			if vertex >= first:
				check(false, "penugem ainda visível no modelo de meia distância")
				break
		print("Barba ", row, "   fios curtos adicionais ", amount)
	check(counts[0] == 0 and counts[1] > 0 and counts[4] > 0, "só gera fios nos estilos ativos")
	check(counts[3] > counts[2] and counts[3] > counts[4], "densidade e área de implantação")
