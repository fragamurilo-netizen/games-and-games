extends RefCounted
## Camada visual da luta. Recebe os dados do quadro, inclusive ao voltar no
## replay. Não avança relógios nem consome números aleatórios do simulador.
const SKIN := preload("res://scripts/ui/fight2d/contact_skin.gdshader")
const EDGE := preload("res://scripts/ui/fight2d/athlete_edge.gdshader")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const WATER_LIMIT := 96
const BLOOD_LIMIT := 38
const FLOOR_LIMIT := 48
var _water: MultiMesh
var _water_limit := WATER_LIMIT
static var _print_cache: Texture2D
var _red: MultiMesh
var _floor: MultiMesh
var _gum: MeshInstance3D


## Uma instância do material por corpo. As mesmas coordenadas de referência
## servem para a cabeça de cada atleta mesmo com proporções diferentes.
static func dress(body: Body3D, r: Rig2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SKIN
	mat.set_shader_parameter("detail", body.mat.albedo_texture)
	mat.set_shader_parameter("title",r.kit_title)
	var print_map := preload("res://scripts/ui/fight2d/kit_print.gd").get_pattern(r.kit_pattern,r.kit_width)
	if print_map != null:
		mat.set_shader_parameter("print_map",print_map)
		mat.set_shader_parameter("print_width",body.hw*2.19/body.H)
		mat.set_shader_parameter("print_length",float(Rig2D.DrapeMotion.PANEL_LENGTH.get(r.kit_cut,1.04)))
		mat.set_shader_parameter("thread",r.kit_thread if r.kit_thread.a > 0.0 else r.trim)
	mat.set_shader_parameter("embroidery",Wardrobe.badge_ink(r.shorts,r.kit_title))
	var h: Vector3 = body.rest_pos[Body3D.B_HEAD]
	mat.set_shader_parameter("size_ref", Vector4(body.H, h.y/body.H, -r.thigh_length, -r.thigh_length-r.shin_length))
	var mouth := clampf(float(r.face.get("mouth_y",0.575))*0.494,0.266,0.314)
	mat.set_shader_parameter("features",Vector4(body.eyes,body.skull,body.nose.y,-mouth))
	var shoulder: Vector3 = body.rest_pos[Body3D.side_bone(0,Body3D.P_UARM)]
	mat.set_shader_parameter("arm_axis",absf(shoulder.z/body.H))
	mat.set_shader_parameter("skin_phase",float(int(r.face.get("texture_seed",0))%89)/89.0)
	if not body.studio:
		# Traço preso à pele, inclusive no extremo do perfil.
		var pigment: Color = r.face.get("brow_col",r.hair)
		var span := clampf(float(r.face.get("brow_len",.46))*.258,.093,.12)
		var rise := clampf(float(r.face.get("brow_arch",.028))*.429,.008,.027)
		var slope := clampf(float(r.face.get("brow_tilt",.014))*.33,-.011,.017)
		var width := clampf(float(r.face.get("brow_t",.062))*.237,.012,.022)*(.796 if r.fem else 1.)
		var gap := clampf((float(r.face.get("brow_gap",.192))-.192)*.186,-.009,.011)
		var slit := int(r.face.get("brow_slit",0))
		mat.set_shader_parameter("brow_style",Vector4(span,rise,.009+.006*float(r.fem)+slope,width))
		mat.set_shader_parameter("brow_trim",Vector3(gap,float(slit%10>0),float(slit>=10)))
		mat.set_shader_parameter("brow_ink",pigment.darkened(.23).lerp(Color("#25191C"),.364))
	# Sem passagem adicional para aparelhos modestos. O próprio
	# material dá contraste ao perfil também com MSAA desativado.
	var level := Quality.current()
	var staff := r.outfit in ["ref","polo","suit","ring"]
	mat.set_shader_parameter("staff",staff)
	mat.set_shader_parameter("fine_skin",level >= Quality.HIGH and not staff and not body.studio)
	mat.set_shader_parameter("eye_dx",clampf(float(r.face.get("eye_dx",0.434))*0.355,0.137,0.176))
	mat.set_shader_parameter("spare",level == Quality.PERFORMANCE or staff)
	if not staff and (level >= Quality.HIGH or (body.studio and not OS.has_feature("mobile") and AppSettings.fight_quality == Quality.AUTO)):
		var ink := ShaderMaterial.new()
		ink.shader = EDGE
		ink.set_shader_parameter("stroke",1.29 if body.studio else 1.09)
		mat.next_pass = ink
		mat.set_shader_parameter("outline_pass",true)
	mat.set_shader_parameter("studio",body.studio)
	body.mesh_i.material_override = mat
	body.mesh_i.layers = 2
	return mat


## O motor só emite "hit" quando houve contato geométrico com a pele.
## Os deslocamentos são medidos no mesmo referencial de _skin_frame.
static func _pressure(r: Rig2D, events: Array, index: int, lead: float) -> Vector4:
	if index < 0 or AppSettings.reduce_motion:
		return Vector4.ZERO
	for k in range(events.size()-1,-1,-1):
		var hit: Dictionary = events[k]
		if hit.kind != "hit" or int(hit.get("side",-1)) != index or not hit.has("local"):
			continue
		var pt: Vector2 = hit.local
		var depth := r.dir * 0.138
		match String(hit.get("z","")):
			"head":
				pt.y += r.torso_length + r.neck_length + Rig2D.R_HEAD
			"body":
				pt.y += r.torso_length * 0.55
			"leg":
				pt.y -= r.thigh_length * 0.7
				depth = lead*0.36
			"calf":
				pt.y -= r.thigh_length + r.shin_length * 0.5
				depth = lead*0.36
			_:
				continue
		var power := clampf(float(hit.pw),0.0,1.37)
		var t := float(hit.t)
		# Compressão curta seguida por uma recuperação menor em sentido oposto.
		var response := (1.0-smoothstep(0.007,0.071,t))-0.21*exp(-pow((t-0.078)/0.024,2))
		return Vector4(pt.x,pt.y,depth,power*response)
	return Vector4.ZERO


## Mesma resposta regional da vista lateral, sem depender do passe do Rig2D.
static func edema(r: Rig2D) -> float:
	var level := AppSettings.damage_scale()
	if r.face_marks.x < 0.0:
		return level*smoothstep(0.14,0.97,r.swelling*0.84)
	var strain := 1.0-(1.0-r.face_marks.x)*(1.0-maxf(0.0,r.face_marks.y)*0.39)
	return level*smoothstep(0.037,0.914,r.swelling*smoothstep(0.0,0.43,strain)+0.315*strain)


static func skin(mat: ShaderMaterial, r: Rig2D, events: Array, index: int) -> void:
	var level := AppSettings.damage_scale()
	var marks := r.face_marks
	if marks.x < 0.0:
		marks = Vector4(0.8,0.71,0.39,0.26)*r.bruise
	var leg := r.thigh_dmg if r.calf_dmg+r.thigh_dmg > 0.0 else r.leg_dmg
	var lead := r.dir if r.lead() == "n" else -r.dir
	var transfer := r.smear if AppSettings.injuries == 0 else 0.0
	mat.set_shader_parameter("pressure_at",_pressure(r,events,index,lead))
	mat.set_shader_parameter("face_marks",marks*level)
	mat.set_shader_parameter("body_marks",Vector4(r.body_dmg,leg,r.calf_dmg,r.guard_load)*level)
	var phase := 0.0 if AppSettings.reduce_motion else r.sweat_phase
	mat.set_shader_parameter("wet",Vector4(r.sheen,phase,transfer,edema(r)))
	mat.set_shader_parameter("pose",Vector4(r.dir,lead,r.flash*level,level))
	var wounds := Vector4.ZERO
	var running := Vector4.ZERO
	if r.cut > 0.0 and AppSettings.injuries == 0:
		var trails := PackedVector4Array()
		var site := FightDamage.SITES.find(r.wound)
		for i in 4:
			var local := maxi(0,site) == i
			wounds[i] = float(r.sites[i]) if i < r.sites.size() else (r.cut if local else 0.0)
			running[i] = r.local_flow(i) if not r.sites.is_empty() else (r.bleed if local else 0.0)
			var track := r.tracks[0 if r.sites.is_empty() else i]
			var old := r.traces[0 if r.sites.is_empty() else i]
			trails.append(Vector4(track.x,track.y,old.x,old.y))
		mat.set_shader_parameter("trace",trails)
	mat.set_shader_parameter("sites",wounds)
	mat.set_shader_parameter("flow",running)


static func _batch(parent: Node, mesh: Mesh, material: Material, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-24,-1,-24), Vector3(48,18,48))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return mm


## Bordas irregulares, núcleo escuro e alguns respingos satélites por marca.
static func _imprint() -> Texture2D:
	if _print_cache != null:
		return _print_cache
	var img := Image.create(96,96,true,Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	for y in 96:
		for x in 96:
			var p := Vector2(x-47.5,y-47.5)/48.0
			# A parte densa desacelera no tecido. A cauda fina acompanha
			# a velocidade horizontal da gota em _marks.
			var grain := FightStage2D._hash01(x+1707,y)
			var wave := sin(13.0*p.y+1.4*cos(p.x*21.0))
			var core := Vector2((p.x+0.062)*1.14,p.y+wave*0.017)
			var r := core.length()+0.013*wave+(grain-0.5)*0.068
			var tail := Vector2((p.x-0.274)*0.51,p.y+0.064*sin(p.x*10.0)).length()
			r = minf(r,tail+0.283+0.132*p.x+grain*0.047)
			var opacity := 1.0-smoothstep(0.376,0.487,r)
			var bright := 0.684+grain*0.146+0.15*smoothstep(0.268,0.423,r)
			if opacity > 0.0:
				img.set_pixel(x,y,Color(bright,bright,bright,opacity))
	for k in 21:
		var pt := Vector2.from_angle(k*2.39)*(22.0+FightStage2D._hash01(98,k)*20.0)+Vector2(49,48)
		var radius := 0.84+2.54*pow(FightStage2D._hash01(931,k),2)
		for y in range(-4,5):
			for x in range(-4,5):
				var d := Vector2(x*0.91,y).length()
				if d < radius:
					img.set_pixel(int(pt.x)+x,int(pt.y)+y,Color(0.79,0.79,0.79,minf(0.97,radius-d)))
	img.generate_mipmaps()
	_print_cache = ImageTexture.create_from_image(img)
	return _print_cache


func setup(parent: Node) -> void:
	var bead := SphereMesh.new()
	bead.radius = 0.5
	bead.height = 1.0
	bead.radial_segments = 7
	bead.rings = 3
	var water := StandardMaterial3D.new()
	water.vertex_color_use_as_albedo = true
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_water_limit = [26,56,82,WATER_LIMIT][Quality.current()]
	_water = _batch(parent,bead,water,_water_limit)
	var liquid := StandardMaterial3D.new()
	liquid.vertex_color_use_as_albedo = true
	liquid.roughness = 0.28
	liquid.metallic_specular = 0.36
	_red = _batch(parent,bead,liquid,BLOOD_LIMIT)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var stain := StandardMaterial3D.new()
	stain.vertex_color_use_as_albedo = true
	stain.albedo_texture = _imprint()
	stain.roughness = 0.74
	stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stain.render_priority = 4
	_floor = _batch(parent,plane,stain,FLOOR_LIMIT)
	var gum := TorusMesh.new()
	gum.inner_radius = 0.091
	gum.outer_radius = 0.19
	gum.rings = 12
	gum.ring_segments = 6
	_gum = MeshInstance3D.new()
	_gum.mesh = gum
	_gum.visible = false
	parent.add_child(_gum)


static func _bead(batch: MultiMesh, index: int, point: Vector3, tail: Vector3, width: float, ink: Color) -> void:
	var diff := point-tail
	var length := diff.length()
	var axis := Basis(Quaternion(Vector3.UP, diff/length)) if length > 0.0001 else Basis.IDENTITY
	var shape := axis.scaled_local(Vector3(width, length+width, width))
	batch.set_instance_transform(index,Transform3D(shape,point.lerp(tail,0.5)))
	batch.set_instance_color(index,ink)


## A gota da simulação usa o mesmo arrasto e a mesma velocidade de
## partida da mancha. Ela toca a lona no local registrado pelo replay.
func _blood(e: Dictionary, index: int) -> int:
	var drip: bool = e.kind == "drip"
	var count := 1 if drip else 2+floori(5.0*float(e.pw))
	var origin := Vector3(float(e.x),float(e.y),-float(e.get("depth",0.0)))
	for i in count:
		if index >= BLOOD_LIMIT:
			break
		var t := float(e.t) - FightStage2D._drop_delay(e,i)
		if t <= 0.0:
			continue
		var velocity := Vector2(float(e.vx),float(e.get("vy",0.0))) if drip else FightStage2D._drop_velocity(e,i)
		var drag := 0.83 if drip else FightStage2D._drop_drag(int(e.seed),i)
		var p := FightStage2D._flight(velocity,t,drag)
		if p.y >= origin.y:
			continue
		var tail := FightStage2D._flight(velocity,maxf(0.0,t-0.007),drag)
		var head := origin + Vector3(p.x,-p.y,0)
		var back := origin + Vector3(tail.x,-tail.y,0)
		if not drip:
			head.z = -FightStage2D._spray_depth(e,i,p.x)
			back.z = -FightStage2D._spray_depth(e,i,tail.x)
		var mass := 0.85 if drip else clampf((1.9-drag)/1.12,0.0,1.0)
		var width := (0.013+0.021*mass)*(0.84+float(e.pw)*0.36)
		_bead(_red,index,head,back,width,Color("#680A12").lerp(Color("#AD1119"),mass))
		index += 1
	return index


## Partículas de suor com contraluz. Cada par de gotículas compartilha
## impulso e ângulo, mas a menor sofre o arrasto maior.
func _sweat(e: Dictionary, index: int) -> int:
	var wet := float(e.water)
	var seed_v := int(e.seed)
	var blocked := bool(e.get("block",false))
	var floor_spray := bool(e.get("mat",false))
	var origin := Vector3(float(e.x),float(e.y),-float(e.get("depth",0.0)))
	var count := clampi(roundi(1.0+wet*minf(1.0,float(e.pw))*78.0),2,_water_limit)
	var angle := float(e.get("angle",0.0))
	for i in count:
		if index >= _water_limit:
			break
		var group := i >> 1
		var small := i%2 != 0
		var t := float(e.t) - 0.012*FightStage2D._hash01(seed_v,group+38) - (0.009 if small else 0.0)
		var mass := FightStage2D._hash01(seed_v,group+11)*(0.43 if small else 1.0)
		var life := lerpf(0.23,0.64,mass)*(0.64 if blocked else 1.0)
		if t <= 0.0 or t >= life:
			continue
		var drag := lerpf(7.3,1.8,mass)
		var spread := FightStage2D._hash01(seed_v,group+29)-0.5
		if small:
			spread += 0.11*(FightStage2D._hash01(seed_v,i+137)-0.5)
		var theta := angle + spread*(1.74-mass*0.44)-0.31*cos(angle)
		if blocked:
			theta += 1.17 if group%2 == 0 else -1.17
		if floor_spray:
			theta = -0.54+spread*0.7
			if group%2 == 1:
				theta = -PI-theta
		var speed := (9.2+9.3*FightStage2D._hash01(seed_v,group+55))*float(e.pw)*(1.0-mass*0.47)
		var dz := (0.12+0.45*FightStage2D._hash01(seed_v,i+89))*(1.0 if i%3 == 1 else -1.0)
		var flow := Vector3(float(e.v)*cos(theta),sin(theta),dz)*speed
		flow.x += float(e.get("drift",0.0))
		var p := origin + FightStage2D._sweat_flight(flow,t,drag)*Vector3(1,-1,-1)
		if p.y < 0.02:
			continue
		var tail := origin + FightStage2D._sweat_flight(flow,maxf(0.0,t-0.0027),drag)*Vector3(1,-1,-1)
		var alpha := (0.41+0.48*wet)*(1.0-smoothstep(0.18*life,life,t))
		alpha *= smoothstep(0.0,0.019,t)*(0.84+0.16*cos(48.0*t+seed_v+i*0.83))
		var glint := maxf(0.0,cos(53.0*t+group*1.97))
		alpha *= (0.48+0.58*glint*glint)*(0.77 if small else 1.0)
		_bead(_water,index,p,tail,0.008+0.019*mass,Color(0.74+0.13*glint,0.86+0.08*glint,1.0,alpha))
		index += 1
	return index


func _marks(stains: Array) -> void:
	var count := mini(stains.size(),FLOOR_LIMIT) if AppSettings.injuries == 0 else 0
	_floor.visible_instance_count = count
	for i in count:
		var m: Dictionary = stains[i]
		var age := float(m.get("age",0.0))
		var velocity := float(m.get("speed",0.0))
		var jitter := FightStage2D._hash01(int(m.seed),69)-0.5
		var direction := atan2(jitter,velocity)+jitter*lerpf(3.5,0.54,smoothstep(0.0,2.7,absf(velocity)))
		var width := float(m.w)*3.95*lerpf(0.55,1.0,smoothstep(0.0,0.074,age))
		var center := Vector3(float(m.x),0.040+0.00019*i,-float(m.get("depth",0.0)))
		var stretch := 1.0+0.91*smoothstep(0.18,3.7,absf(velocity))
		var basis := Basis(Vector3.UP,direction).scaled_local(Vector3(width*stretch,1,width/sqrt(stretch)))
		var ink := Color("#8E0B16").lerp(Color("#461118"),smoothstep(0.54,23.0,age))
		_floor.set_instance_transform(i,Transform3D(basis,center))
		_floor.set_instance_color(i,ink)


func frame(events: Array, stains: Array) -> void:
	var red := 0
	var water := 0
	_gum.visible = false
	for e: Dictionary in events:
		match String(e.kind):
			"drip","blood":
				if AppSettings.injuries == 0:
					red = _blood(e,red)
			"sweat":
				if not AppSettings.reduce_motion:
					water = _sweat(e,water)
			"mouth":
				var pos := FightStage2D._mouthguard(float(e.y),float(e.t),float(e.v))
				_gum.position = Vector3(float(e.x)+pos.x,float(e.y)-pos.y,-float(e.get("depth",0.0)))
				_gum.rotation = Vector3(pos.z,0,pos.z*0.43)
				_gum.visible = true
	_red.visible_instance_count = red
	_water.visible_instance_count = water
	_marks(stains)
