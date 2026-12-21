extends RefCounted
## HM08 com a topologia do jogo. O arquivo CC0 contém deltas sobre uma pessoa neutra,
## medidos em frações da altura do corpo ou da cabeça. Ver tools/content/makehuman.py.
const TARGETS := preload("res://assets/characters/makehuman.tres")


## Os quatro perfis se misturam com o crescimento, sem troca brusca de malha.
static func _profiles(j: Dictionary) -> Dictionary:
	if j.has("_hm08"):
		return j["_hm08"]
	if j.get("reference", false):
		return {}
	var age: float = j["age"]
	var sex := "f_" if j["fem"] > 0.5 else "m_"
	var child := smoothstep(1.0, 9.0, age)
	var adult := smoothstep(10.0, 20.0, age)
	var elder := smoothstep(50.0, 75.0, age)
	var weights := [1.0 - child, child - adult, adult - elder, elder]
	var stages := ["baby", "child", "young", "old"]
	var out := {}
	for i in stages.size():
		if weights[i] > 0.0:
			# Conserva o efeito da gordura nos casos mais distantes da referência.
			out[sex + stages[i]] = weights[i] * (0.65 - 0.18 * absf(float(j["wt"]) - 0.3))
	j["_hm08"] = out
	return out


## Mesma deformação na pele e nas peças vestidas antes da subdivisão.
static func body(points: PackedVector3Array, j: Dictionary) -> void:
	var profiles := _profiles(j)
	for key: String in profiles:
		var delta: PackedVector3Array = TARGETS.get_meta("body_" + key)
		assert(points.size() == delta.size())
		var amount: float = profiles[key] * j["H"]
		for i in delta.size():
			points[i] += delta[i] * amount


## O relevo entra antes do encaixe das pálpebras e da montagem do cabelo.
static func face(points: PackedVector3Array, j: Dictionary) -> void:
	var profiles := _profiles(j)
	for key: String in profiles:
		var ids: PackedInt32Array = TARGETS.get_meta("ids_" + key)
		var delta: PackedFloat32Array = TARGETS.get_meta("face_" + key)
		var amount: float = profiles[key]
		for i in ids.size():
			var k := ids[i]
			points[k].z += delta[i] * amount
