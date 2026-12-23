extends Node
## Medidas do corpo de um atleta, para conferir proporções (braço, perna, tronco) contra as de gente de verdade.
const Bn = preload("res://scripts/athlete/bones.gd")
func _ready() -> void:
	AthleteBody.warm_up()
	for sx: String in ["m", "f"]:
		var ev := Roster.event("100m").duplicate()
		ev["sexo"] = sx
		var p: Dictionary = Roster.make(ev, "BRA", 3)[0]
		var a := Cast.make(p, "atletismo")
		add_child(a)
		await get_tree().process_frame
		var g: Array = a.gp
		var H := float(p.get("altura", 1.75))
		var sh: Vector3 = g[Bn.BRACO_E]
		var el: Vector3 = g[Bn.ANTEBRACO_E]
		var wr: Vector3 = g[Bn.MAO_E]
		var tip: Vector3 = g[Bn.finger(1, 2, 2)]
		var hp: Vector3 = g[Bn.COXA_E]
		var kn: Vector3 = g[Bn.CANELA_E]
		var an: Vector3 = g[Bn.PE_E]
		print(sx, " altura ", H, " ombro y ", snappedf(sh.y, 0.001), " x ", snappedf(sh.x, 0.001), " braço ", snappedf((el - sh).length(), 0.001), " antebraço ", snappedf((wr - el).length(), 0.001),
			" mão até a última junta do médio ", snappedf((tip - wr).length(), 0.001), " quadril y ", snappedf(hp.y, 0.001), " x ", snappedf(hp.x, 0.001), " coxa ", snappedf((kn - hp).length(), 0.001), " canela ", snappedf((an - kn).length(), 0.001))
		var sk: Skeleton3D = a.sk
		var w := sk.get_bone_global_pose(Bn.MAO_E).origin
		var s2 := sk.get_bone_global_pose(Bn.BRACO_E).origin
		var e2 := sk.get_bone_global_pose(Bn.ANTEBRACO_E).origin
		print("   em pé: ombro ", s2, " cotovelo ", e2, " punho ", w, " ângulo do cotovelo ", snappedf(rad_to_deg((s2 - e2).angle_to(w - e2)), 0.1))
	OS.kill(OS.get_process_id())
