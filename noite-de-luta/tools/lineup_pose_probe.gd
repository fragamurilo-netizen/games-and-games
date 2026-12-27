extends SceneTree
## Os dois modos frontais usam a mesma anatomia da luta e uma linha de chão comum.
const Portrait3D := preload("res://scripts/ui/components/lineup_portrait.gd")
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")

var bad := 0
var length_error := 0.0
var floor_error := 0.0
var poses := 0


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 221
	for division: String in ["M61","M77","M120","F52","F66"]:
		for southpaw: bool in [false,true]:
			var f := FighterGenerator.make(w,division,77,28,false,"BRA")
			f.southpaw = southpaw
			f.reach_cm = f.height_cm + (13 if southpaw else -8)
			var state := w.rng.state
			var r := Studio._studio_rig(w,f)
			var root3d := Node3D.new()
			var b := Human3D.make(r,root3d)
			var lengths := [r.upper_arm,r.forearm,r.thigh_length,r.shin_length]
			for guard: bool in [false,true]:
				var top := Portrait3D._pose(b,r,null,guard,int(southpaw))
				poses += 1
				var neck: Transform3D = b._world[Body3D.B_CHEST]
				for s in 2:
					for part in lengths.size():
						var limb: Array = b._limb[Body3D.side_bone(s,part)]
						length_error = maxf(length_error, absf(limb[0].distance_to(limb[1]) - lengths[part]))
					var foot: Array = b._limb[Body3D.side_bone(s,Body3D.P_FOOT)]
					floor_error = maxf(floor_error, absf(foot[1].y))
					var arm: Array = b._limb[Body3D.side_bone(s, Body3D.P_FARM)]
					if (arm[1].y > arm[0].y) != guard or top <= neck.origin.y or w.rng.state != state:
						bad += 1
			root3d.free()
	if length_error > 0.0001 or floor_error > 0.0001:
		bad += 1
	print("Pesagem e guarda · %d poses · erro máximo de segmento %.7f · chão %.6f · falhas %d" % [poses, length_error, floor_error,bad])
	quit(1 if bad else 0)
