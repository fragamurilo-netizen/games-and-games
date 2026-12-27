extends Node
## Todos os cortes do catálogo montam no corpo, e os cortes vindos da linha 0.14 não repetem a mesma silhueta.


const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Body = preload("res://scripts/reality/view/avatar_body.gd")
const Hair = preload("res://scripts/reality/view/avatar_hair.gd")
const Fitas = preload("res://scripts/reality/view/avatar_fitas.gd")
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
	var novos: Array = []
	for by_sex: Dictionary in Wardrobe.CUTS.values():
		for cuts: Array in by_sex.values():
			for id: String in cuts:
				if id not in novos: novos.append(id)
	for id: String in novos:
		check(Hair.STYLES.has(id), "corte fora do catálogo: " + id)
		check(Fitas.CUTS.has(id) and Fitas.FIOS.has(str(Fitas.CUTS.get(id, ""))), "corte sem fios: " + id)
	var p := Wardrobe.random_looks("f", 29, rng)
	p.cabeca = ""
	p.erase("mechas_cor")
	var seen := {}
	for id: String in novos:
		p.cabelo = id
		p.cabelo_fx = {"tinta": "balayage"}
		var box := _hair(p)
		check(box.size.length() > 0.12 and box.size.length() < 1.6, "tamanho de " + id)
		for other: String in seen:
			check((seen[other] as AABB).size.distance_to(box.size) > 0.0004, "%s igual a %s" % [id, other])
		seen[id] = box
	p.cabelo = "longo"
	p.cabelo_fx = {"grisalho": 0.0}
	var dark := _light(p)
	p.cabelo_fx = {"grisalho": 1.0}
	check(_light(p) > dark + 0.1, "grisalhos clareiam o cabelo")
	print(novos.size(), " cortes. Erros ", errors)
	get_tree().quit(1 if errors else 0)


func _fibers(p: Dictionary) -> Array:
	var raw := Body.build_arrays(p)
	var best: Array = []
	for s: Dictionary in raw.surfaces:
		if str(s.get("card", "")).begins_with("fio") or str(s.get("card", "")).begins_with("cabelo") or str(s.get("card", "")).begins_with("fita"):
			if best.is_empty() or s.arrays[Mesh.ARRAY_VERTEX].size() > best[Mesh.ARRAY_VERTEX].size():
				best = s.arrays
	check(not best.is_empty(), "sem fios em " + str(p.cabelo))
	return best


func _hair(p: Dictionary) -> AABB:
	var a := _fibers(p)
	if a.is_empty(): return AABB()
	var box := AABB(a[Mesh.ARRAY_VERTEX][0], Vector3.ZERO)
	for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
		check(v.is_finite(), "ponto inválido em " + str(p.cabelo))
		box = box.expand(v)
	return box


func _light(p: Dictionary) -> float:
	var a := _fibers(p)
	if a.is_empty() or a[Mesh.ARRAY_COLOR] == null: return 0.0
	var sum := 0.0
	for c: Color in a[Mesh.ARRAY_COLOR]: sum += c.get_luminance()
	return sum / a[Mesh.ARRAY_COLOR].size()
