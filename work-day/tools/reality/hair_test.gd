extends Node


const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Body = preload("res://scripts/reality/view/avatar_body.gd")
const Hair = preload("res://scripts/reality/view/avatar_hair.gd")
const Anim = preload("res://scripts/reality/view/avatar_animator.gd")
const B = preload("res://scripts/actors/body/bones.gd")
const CUTS := ["escova_longa", "pixie_lateral", "slick_back", "crop_reto", "bro_flow", "bob_frances", "wolf_cut", "franja_cortina", "butterfly", "shag_cacheado", "taper_cacheado", "high_top", "black_redondo", "burst_fade"]
var errors := 0


func check(ok: bool, msg: String) -> void:
	if ok: return
	if errors < 10: push_error(msg)
	errors += 1


func _ready() -> void:
	Wardrobe.data()
	HumanBuilder.warm_up()
	if not Body.available():
		push_error("Dados do MakeHuman indisponíveis")
		get_tree().quit(1)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7208
	var faces := []
	for i in CUTS.size():
		var id: String = CUTS[i]
		var p := Wardrobe.random_looks("f" if i % 2 == 0 else "m", 22 + (i * 11) % 57, rng)
		p.cabeca = ""
		p.cabelo = id
		p.cabelo_fx = {"brilho": 0.72, "espessura": 0.53, "tinta": "balayage" if i % 2 == 0 else "contorno"}
		var raw := Body.build_arrays(p)
		check(raw.j.guide_vertices > 1600, "curvas ausentes em " + id)
		check(raw.j.cabelo_fx.id == id and Hair.TINTS.has(raw.j.cabelo_fx.tinta), "catálogo de " + id)
		check(raw.extra_bones.size() == 8, "juntas de " + id)
		var surface: Dictionary = raw.surfaces[-1]
		check(surface.get("card", "") == "fios", "material de " + id)
		var a: Array = surface.arrays
		var n: int = a[Mesh.ARRAY_VERTEX].size()
		var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var params: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
		var locks := 0
		for v in n:
			var k := v * 4
			var w := 0.0
			for q in 4:
				check(bs[k + q] < B.TOTAL + 8 and bs[k + q] >= 0, "índice de " + id)
				w += ws[k + q]
				if bs[k + q] >= B.TOTAL and ws[k + q] > 0.0: locks += 1
			check(absf(w - 1.0) < 0.00001 and (a[Mesh.ARRAY_VERTEX][v] as Vector3).is_finite(), "pesos de " + id)
			check(is_equal_approx(params[k], 0.72) and is_equal_approx(params[k + 1], 0.53), "material de " + id)
		check(locks > 100, "mechas móveis de " + id)
		var lods: Array = surface.lods.values()
		var cost := Vector3i(a[Mesh.ARRAY_INDEX].size() / 3, lods[0].size() / 3, lods[1].size() / 3)
		check(cost.x > cost.y and cost.y > cost.z and cost.z > 0, "LOD de " + id)
		print(id, "   vértices ", n, "   triângulos nos 3 níveis ", cost)
		faces.append(cost.x)
		if i == 0:
			var built := HumanBuilder.finish(raw, Body.card_material)
			var model := HumanBuilder.assemble(built)
			add_child(model)
			var dry := _move(model, 1.0, 0.0)
			var wet := _move(model, 1.0, 1.0)
			var still := _move(model, 0.0, 0.0)
			print("Picos de rotação em radianos [mecha, ponta, franja]  seco ", dry, "  molhado ", wet, "  travado ", still)
			check(dry.x > 0.01 and dry.y > 0.01 and dry.z > 0.01 and dry.y != dry.x, "atraso e deslocamento")
			check(wet.length() < dry.length() and still.length() < 0.0001, "amortecimento e controle")
			model.free()
	print(CUTS.size(), " cortes. Lote de fibras ", faces.min(), " a ", faces.max(), " triângulos. Erros ", errors)
	get_tree().quit(1 if errors else 0)


func _move(model: Node3D, balance: float, wet: float) -> Vector3:
	var sk: Skeleton3D = model.get_node("esqueleto")
	var j: Dictionary = model.get_meta("j")
	j.cabelo_fx.balanco = balance
	var an := Anim.new()
	an.setup(sk, j, 876)
	model.position = Vector3.ZERO
	model.rotation.y = 0
	var peak := Vector3.ZERO
	for i in 96:
		model.rotation.y = 1.2 * smoothstep(0.0, 26.0, i)
		model.position.x = 0.11 * sin(minf(1.0, i / 37.0) * PI)
		an.hair_step(1.0 / 60.0, wet)
		for k in 3:
			var q := sk.get_bone_pose_rotation(B.TOTAL + k * 3)
			check(q.is_finite() and q.is_normalized(), "rotação da mecha")
			peak[k] = maxf(peak[k], q.get_angle())
	model.position.x += 2.0
	an.hair_step(1.0 / 60.0, wet)
	for i in 8:
		check(sk.get_bone_pose(B.TOTAL + i).is_equal_approx(sk.get_bone_rest(B.TOTAL + i)), "teletransporte")
	an.lod = 3
	an.hair_step(0.4, wet)
	return peak
