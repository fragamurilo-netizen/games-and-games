extends RefCounted
## O contato é lido depois da pose, inclusive no mergulho do goleiro.
## As quatro faces de cada peça acumulam terra separadamente. As gotas
## têm vida curta e usam uma única malha para a partida inteira.
const Bones = preload("res://scripts/athlete/bones.gd")
const LIMIT := 192
var tracks := {}
var spray: MultiMesh
var drops: Array[Vector3] = []
var speeds: Array[Vector3] = []
var random := RandomNumberGenerator.new()


static func applies(ev: Dictionary) -> bool:
	return str(ev.get("forte","")) in ["futebol","rugby","flag","lacrosse","hoquei","beisebol","softbol","cricket"] and not ev.get("p",{}).has("modalidade")


## Frente, costas e as duas laterais no referencial do osso.
static func stain(old: Vector4, frame: Basis, pressure: float) -> Vector4:
	var local := frame.orthonormalized().transposed() * Vector3.DOWN
	var areas := Vector4(maxf(local.z,0.0),maxf(-local.z,0.0),maxf(local.x,0.0),maxf(-local.x,0.0))
	var gain := areas * (1.0-exp(-maxf(pressure,0.0)))
	return old + (Vector4.ONE-old)*gain


func _pool(parent: Node3D) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.009
	mesh.height = 0.034
	mesh.radial_segments = 5
	mesh.rings = 2
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.74,0.84,0.86,0.58)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.1
	mesh.material = water
	spray = MultiMesh.new()
	spray.mesh = mesh
	spray.transform_format = MultiMesh.TRANSFORM_3D
	spray.instance_count = LIMIT
	spray.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = "Respingos"
	node.multimesh = spray
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	node.set_meta("sem_replay",true)
	parent.add_child(node)


func _burst(parent: Node3D, foot: Vector3, v: Vector3, force: float, amount: float) -> void:
	if spray == null:
		_pool(parent)
	var count := mini(LIMIT-drops.size(),roundi((2.0 + 10.0 * force)*amount))
	for i in count:
		var ray := Vector3.FORWARD.rotated(Vector3.UP,random.randf()*TAU)
		drops.append(Vector3(foot.x,0.014,foot.z)+ray*0.065)
		speeds.append(ray*random.randf_range(0.3,1.8)+Vector3.UP*random.randf_range(0.48,1.1+1.55*force)-v.limit_length(9.0)*0.14)


func _integrate(dt: float) -> void:
	for i in range(drops.size()-1,-1,-1):
		var v := speeds[i]
		drops[i] += v*dt + Vector3.DOWN*(4.905*dt*dt)
		speeds[i] = (v+Vector3.DOWN*(9.81*dt))*exp(-dt*1.25)
		if drops[i].y <= 0.0:
			drops[i] = drops.back()
			speeds[i] = speeds.back()
			drops.pop_back()
			speeds.pop_back()
	if spray == null:
		return
	for i in drops.size():
		var axis := Basis(Quaternion(Vector3.UP,speeds[i].normalized()))
		spray.set_instance_transform(i,Transform3D(axis,drops[i]))
	spray.visible_instance_count = drops.size()


## O elenco da casa é reaproveitado no torneio. A sujeira permanece
## no intervalo, mas cada nova partida começa com outro uniforme.
func new_match(sport: Sport) -> void:
	if not tracks.is_empty():
		for player: Athlete in sport.ath:
			if is_instance_valid(player) and tracks.has(player.get_instance_id()):
				for mat: ShaderMaterial in player.body.get("kits",[]):
					mat.set_shader_parameter("pitch_top",Vector4.ZERO)
					mat.set_shader_parameter("pitch_shorts",Vector4.ZERO)
					mat.set_shader_parameter("pitch_spray",0.0)
		tracks.clear()
	drops.clear()
	speeds.clear()
	if spray != null:
		spray.visible_instance_count = 0


func sample(sport: Sport, dt: float) -> void:
	if dt <= 0.0:
		return
	_integrate(dt)
	for a: Athlete in sport.ath:
		if not is_instance_valid(a) or a.sk == null or not a.is_visible_in_tree() or a.body.get("kits",[]).is_empty():
			continue
		var hip := a.bone_xf(Bones.RAIZ)
		var chest := a.bone_xf(Bones.PEITO)
		var id := a.get_instance_id()
		if not tracks.has(id):
			tracks[id] = {"hip":hip.origin,"chest":chest.origin,"top":Vector4.ZERO,"shorts":Vector4.ZERO,
				"feet":[false,false],"wet":0.0}
			continue
		var t: Dictionary = tracks[id]
		var delta: Vector3 = hip.origin - t.hip
		var upper: Vector3 = chest.origin - t.chest
		t.hip = hip.origin
		t.chest = chest.origin
		if delta.length() > 0.8 or upper.length() > 0.95:
			t.feet = [false,false]
			continue
		var v := Vector3(delta.x,0.0,delta.z)/dt
		var speed := minf(12.0,v.length())
		var saturation := sport.rain
		var changed := false
		if hip.origin.y < 0.33 or chest.origin.y < 0.30:
			var amount := 0.67 + saturation*1.4
			var load := (1.0-smoothstep(0.16,0.33,hip.origin.y))*amount
			var drag := speed*dt*1.3 + maxf(0.0,-delta.y)*3.0
			var press := (1.0-smoothstep(0.14,0.30,chest.origin.y))*amount
			t.shorts = stain(t.shorts,hip.basis,load*drag)
			t.top = stain(t.top,chest.basis,press*(upper.length()+maxf(-upper.y,0.0)*2.4))
			changed = true
		if saturation > 0.0:
			for leg in 2:
				var foot := a.bone_pos(Bones.PE_E if leg==0 else Bones.PE_D)
				var down := foot.y < (0.154 if t.feet[leg] else 0.116)
				if down and not t.feet[leg] and speed > 1.35:
					var force := smoothstep(1.35,9.0,speed)
					t.wet = minf(1.0,float(t.wet)+saturation*force*0.014)
					if Gfx.level >= 1 and not Hud.calm:
						_burst(sport,foot,v,force,saturation)
					changed = true
				t.feet[leg] = down
		if changed:
			for mat: ShaderMaterial in a.body["kits"]:
				mat.set_shader_parameter("pitch_top",t.top)
				mat.set_shader_parameter("pitch_shorts",t.shorts)
				mat.set_shader_parameter("pitch_spray",t.wet)
