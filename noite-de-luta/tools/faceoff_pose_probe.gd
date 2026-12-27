extends SceneTree
## godot --headless --script res://tools/faceoff_pose_probe.gd
## Atletas fictícios, dos dois lados do cartaz. A mudança de guarda
## deve preservar os comprimentos e manter a pose frontal independente.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Guard := preload("res://scripts/ui/fight2d/faceoff_pose_3d.gd")
var errors := 0
var length_error := 0.0
var ground_error := 0.0

func _test(r: Rig2D) -> void:
	var actor := Node3D.new()
	var b := Human3D.make(r, actor)
	var lengths := [r.upper_arm, r.forearm, r.thigh_length, r.shin_length]
	for side in 2:
		Guard.pose(b, r, null, side)
		var chest: Transform3D = b._world[Body3D.B_CHEST]
		var head: Transform3D = b._world[Body3D.B_HEAD]
		var lens := 1.0 if side == 0 else -1.0
		if head.basis.x.x < 0.97 or chest.basis.x.z * lens < 0.32:
			errors += 1
		for s in 2:
			for part in lengths.size():
				var link: Array = b._limb[Body3D.side_bone(s, part)]
				var dist := Vector3(link[0]).distance_to(link[1])
				length_error = maxf(length_error, absf(dist - float(lengths[part])))
			var foot: Array = b._limb[Body3D.side_bone(s, Body3D.P_FOOT)]
			ground_error = maxf(ground_error, maxf(absf(foot[0].y), absf(foot[1].y)))
			var wrist: Vector3 = b._limb[Body3D.side_bone(s, Body3D.P_FARM)][1]
			var elbow: Vector3 = b._limb[Body3D.side_bone(s, Body3D.P_FARM)][0]
			if wrist.y - elbow.y < 0.61 or wrist.y < chest.origin.y - 0.46 or wrist.distance_to(head.origin) < 0.8:
				errors += 1
			if b._hand[s][1] > 0.0:
				errors += 1
	Studio._stand(b, r)
	for s in 2:
		if b._limb[Body3D.side_bone(s, Body3D.P_FARM)][1].y >= b._world[Body3D.B_CHEST].origin.y - 1.5:
			errors += 1
	actor.free()


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 408
	for division: String in ["M61", "F57", "M120", "F66"]:
		var f := FighterGenerator.make(w, division, 76, 28, false, "BRA")
		f.reach_cm = f.height_cm + (14 if division in ["F66", "M120"] else -7)
		var state := w.rng.state
		var rig := Studio._studio_rig(w, f)
		if division in ["M61", "F66"]:
			rig.equip_boxer(f, false)
		_test(rig)
		if state != w.rng.state:
			errors += 1
	print("Encarada 3D · 8 poses · erro no comprimento ", length_error, " · erro de apoio ", ground_error, " · falhas ", errors)
	quit(int(errors > 0 or length_error > 0.001 or ground_error > 0.001))
