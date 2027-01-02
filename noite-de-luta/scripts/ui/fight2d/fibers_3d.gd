extends RefCounted
const SHADER := preload("res://scripts/ui/fight2d/loose_fibers.gdshader")


static func _direction(bend: float, twist: float, down: Vector3, free: float) -> Vector3:
	var axis := Vector3(sin(bend)*cos(twist),-cos(bend)*cos(twist),sin(twist))
	return axis.lerp(down,free).normalized()


## Três tangentes unitárias. A origem segue o osso da cabeça e a
## gravidade atua no espaço da luta, inclusive quando o corpo cai.
static func update(mesh: MeshInstance3D, r: Rig2D, hr: float, head: Vector3, fw: Vector3, up: Vector3,
		neck: Vector3, waist: Vector3, tail: bool, laid := false) -> void:
	var back := clampf(float(r.hair_shape.back),0.2,1.0)
	var p: Dictionary = r.pose
	var basis := Basis(fw,up,fw.cross(up).normalized())
	var pin := head + (up*0.166-fw*0.404)*hr if tail else head
	var down := basis.transposed()*Vector3.DOWN
	var flexibility := (0.95 if tail else 0.19+0.48*back) * (1.0-0.22*r._braid_tension)
	var reach := 0.66 if tail else 0.38+back*0.79
	var span := reach*(1.17+0.31*back) if tail else reach
	var flare := float(p.get("tail_whip",0.0))
	var drift := float(p.get("tail_split",0.0))
	var wind := float(p.get("lock_yaw",0.0))
	var lag := float(p.get("lock_follow",0.0))
	var root := clampf(float(p.get("tail_root",0.0))*flexibility,-0.88,0.88)
	var mid := clampf(float(p.get("tail_tip",0.0))*flexibility+0.24*flare,-1.24,1.24)
	var tip := clampf(float(p.get("tail_end",0.0))*flexibility+0.67*flare,mid-0.76,mid+0.76)
	var first := _direction(0.47*root,wind*0.45,down,flexibility*0.094)
	var second := _direction(mid,0.82*wind+0.18*lag,down,flexibility*0.176)
	var third := _direction(tip,lag+drift*0.32,down,flexibility*0.213)
	var mat: ShaderMaterial = mesh.material_override
	mesh.transform = Transform3D(basis.scaled(Vector3.ONE*hr),pin)
	mat.set_shader_parameter("own",mesh.transform)
	mat.set_shader_parameter("damp_k",clampf(r.sheen,0.0,1.0)*0.8)
	mat.set_shader_parameter("fiber_info",Vector4(-0.02 if tail else 0.185,reach,span,flexibility))
	mat.set_shader_parameter("start_dir",Vector4(first.x,first.y,first.z,flare))
	mat.set_shader_parameter("center_dir",Vector4(second.x,second.y,second.z,r.sheen))
	mat.set_shader_parameter("end_dir",Vector4(third.x,third.y,third.z,drift+lag*0.32))
	mat.set_shader_parameter("scale_ref",hr)
	mat.set_shader_parameter("skull",Vector4(head.x,head.y,head.z,0.397*hr))
	mat.set_shader_parameter("collar",Vector4(neck.x,neck.y,neck.z,(0.25 if laid else 0.337)*hr))
	# A mecha de `hair_fall.gd` já foi medida contra o tronco do atleta: as esferas só seguram o que balança para dentro.
	var shoulder := neck.lerp(waist,0.24)
	mat.set_shader_parameter("trap",Vector4(shoulder.x,shoulder.y,shoulder.z,(0.36 if laid else 0.516)*hr))
	if tail:
		# A trança sai sempre pela nuca. A curva das costas é calculada
		# no referencial do tronco para continuar valendo na queda.
		var rear := basis.z.cross(neck - waist).normalized()
		if rear.is_zero_approx():
			rear = -fw
		mat.set_shader_parameter("back_plane",Vector4(rear.x,rear.y,rear.z,(pin-neck).dot(rear)))


static func knot(mesh: MeshInstance3D, r: Rig2D, head: Vector3, fw: Vector3, up: Vector3, hr: float,
		rest: Vector3, radius: float, sign_: float = 1.0) -> void:
	var lateral := fw.cross(up).normalized()
	var spin := float(r.pose.get("knot_roll",0.0))
	var drift := float(r.pose.get("lock_yaw",0.0))
	var lift := float(r.pose.get("knot_lift",0.0))
	var roll := clampf(spin+float(r.pose.get("tail_root",0.0))*0.119,-0.319,0.319)
	var x := fw.rotated(lateral,roll)
	var y := up.rotated(lateral,roll)
	var lag := (fw*spin*0.38+up*lift*0.39+lateral*drift*0.215)*sign_
	var anchor := head+(rest+lag)*hr
	var compression := smoothstep(0.0,0.71*radius*hr,maxf(0.0,radius*hr-anchor.y))
	var squash := clampf(lift-0.47*compression,-0.51,0.11)
	anchor.y = maxf(anchor.y,radius*hr*(1.0+squash)*0.88)
	var scale := Vector3(1.0-0.31*squash,1.0+squash,1.0-0.39*squash)*hr*radius
	mesh.transform = Transform3D(Basis(x*scale.x,y*scale.y,lateral*scale.z),anchor)
