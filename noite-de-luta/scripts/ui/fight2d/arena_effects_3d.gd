extends RefCounted
## Camada visual da luta. Recebe os dados do quadro, inclusive ao voltar no
## replay. Não avança relógios nem consome números aleatórios do simulador.
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const WATER_LIMIT := 210
const BLOOD_LIMIT := 110
const FLOOR_LIMIT := 96
## Gotículas que só existem na imagem, por nível de qualidade. Nascem do mesmo leque da pancada.
const HAZE := [0, 16, 30, 44]
## A marca na lona é desenhada pouco maior do que é, para continuar legível no celular. A gota no ar tem
## o tamanho real e nunca fica menor que um pixel. A trajetória e o pouso continuam os da luta.
const DROP_SIZE := .50
const MARK_SIZE := 1.12
const SWEAT_SIZE := 1.4
var _mist: MultiMesh
var _level := Quality.PERFORMANCE
var _water: MultiMesh
var _water_limit := WATER_LIMIT
var _red: MultiMesh
var _floor: MultiMesh
var _gum: MeshInstance3D


## Mesma resposta regional da vista lateral, sem depender do passe do Rig2D.
static func edema(r: Rig2D) -> float:
	var level := AppSettings.damage_scale()
	if r.face_marks.x < 0.0:
		return level*smoothstep(0.14,0.97,r.swelling*0.84)
	var strain := 1.0-(1.0-r.face_marks.x)*(1.0-maxf(0.0,r.face_marks.y)*0.39)
	return level*smoothstep(0.037,0.914,r.swelling*smoothstep(0.0,0.43,strain)+0.315*strain)


static func skin(mat: ShaderMaterial, r: Rig2D) -> void:
	var level := AppSettings.damage_scale()
	var gore := AppSettings.injuries == 0
	var wear := r.wear
	var marks := r.face_marks
	if marks.x < 0.0:
		marks = Vector4(0.8,0.71,0.39,0.26)*r.bruise
	var leg := r.thigh_dmg if r.calf_dmg+r.thigh_dmg > 0.0 else r.leg_dmg
	var lead := r.dir if r.lead() == "n" else -r.dir
	mat.set_shader_parameter("swipe", wear.swipe if gore else Vector4.ZERO)
	mat.set_shader_parameter("swipe_age", wear.swipe_age)
	mat.set_shader_parameter("face_marks",marks*level)
	mat.set_shader_parameter("mature", wear.mature.min(marks) * level)
	mat.set_shader_parameter("body_marks",Vector4(r.body_dmg,leg,r.calf_dmg,r.guard_load)*level)
	var phase := 0.0 if AppSettings.reduce_motion else r.sweat_phase
	mat.set_shader_parameter("wet",Vector4(r.sheen,phase,r.smear if gore else 0.0,edema(r)))
	mat.set_shader_parameter("pose",Vector4(r.dir,lead,r.flash*level,level))
	mat.set_shader_parameter("site_side", sides(r))
	var wounds := Vector4.ZERO
	var up := Vector4.ZERO
	var back := Vector4.ZERO
	var live := Vector4.ZERO
	if r.cut > 0.0 and gore:
		var site := maxi(0, FightDamage.SITES.find(r.wound))
		for i in 4:
			var stream := r.local_flow(i) if not r.sites.is_empty() else (r.bleed if site == i else 0.0)
			wounds[i] = float(r.sites[i]) if i < r.sites.size() else (r.cut if site == i else 0.0)
			# Reprise antiga não guardou o caminho: a frente sai da posição gravada.
			var reach := 0.0 if r.sites.is_empty() and i > 0 else maxf(r.tracks[i].length(), r.traces[i].length()) / 1.16
			if wounds[i] <= 0.0:
				continue
			up[i] = clampf(maxf(wear.film_up[i], reach if wear.film_back[i] <= 0.0 else 0.0), 0.0, 0.97)
			back[i] = clampf(wear.film_back[i], 0.0, 0.97)
			live[i] = maxf(smoothstep(0.012, 0.16, stream), 1.0 - smoothstep(6.0, 70.0, wear.film_age[i])) if wear.film_age[i] > 0.0 or stream > 0.012 else 0.0
	mat.set_shader_parameter("sites",wounds)
	mat.set_shader_parameter("run_up",up)
	mat.set_shader_parameter("run_back",back)
	mat.set_shader_parameter("run_live",live)
	mat.set_shader_parameter("rubbed",(wear.rubbed + Vector2(0.10, 0.06) * r.smear).min(Vector2(0.92, 0.92)) if gore else Vector2.ZERO)


## Lado do rosto de cada lesão. Sem registro, vale o lado voltado para a câmera, como na luta 2D.
static func sides(r: Rig2D) -> Vector4:
	var out := r.wear.sides
	for i in 4:
		if out[i] == 0.0:
			out[i] = r.dir
	return out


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
	_level = Quality.current()
	if _level > Quality.PERFORMANCE:
		var glint := ShaderMaterial.new()
		glint.shader = preload("res://scripts/ui/fight2d/sweat_glint.gdshader")
		var billboard := QuadMesh.new()
		billboard.size = Vector2.ONE
		_mist = _batch(parent,billboard,glint,96)
	_water_limit = [44,96,150,WATER_LIMIT][_level]
	_water = _batch(parent,bead,water,_water_limit)
	var liquid := ShaderMaterial.new()
	liquid.shader = preload("res://scripts/ui/fight2d/blood_drop.gdshader")
	var drop := bead
	if _level >= Quality.HIGH:
		drop = bead.duplicate() as SphereMesh
		drop.radial_segments = 13
		drop.rings = 6
	_red = _batch(parent,drop,liquid,BLOOD_LIMIT + HAZE[_level] * 2)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var stain := ShaderMaterial.new()
	stain.shader = preload("res://scripts/ui/fight2d/stain_3d.gdshader")
	stain.render_priority = 4
	_floor = _batch(parent,plane,stain,FLOOR_LIMIT * 2)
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
	var count := 1 if drip else FightStage2D._drop_count(e)
	var origin := Vector3(float(e.x),float(e.y),-float(e.get("depth",0.0)))
	for i in count:
		if int(e.get("caught",0)) & (1 << i):
			continue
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
		var mass := 0.85 if drip else clampf((1.9-drag)/1.12,0.0,1.0)
		var exposure := 0.0 if AppSettings.reduce_motion else 0.0036 + 0.0016 * mass
		var before := maxf(0.0, t - exposure)
		var tail := FightStage2D._flight(velocity,before,drag)
		var head := origin + Vector3(p.x,-p.y,0)
		var back := origin + Vector3(tail.x,-tail.y,0)
		if not drip:
			head.z = -FightStage2D._spray_depth(e,i,p.x,t)
			back.z = -FightStage2D._spray_depth(e,i,tail.x,before)
		var width := (0.015 + 0.027 * mass) * (0.76 + float(e.pw) * 0.44) * DROP_SIZE * (1.0 + 0.7 * float(e.get("heft",0.0)))
		# O centro ponderado segue a trajetória. O fio é curto quando a gota
		# perde velocidade perto do ápice, e segue a tangente na descida.
		var ink := Color("#A00F18").lerp(Color("#6A060D"), mass)
		_bead(_red,index,head,back,width,ink)
		index += 1
	return index


## Somente as vagas que sobraram após o voo e os rebotes. A película e
## a névoa se desfazem no ar, sem produzir eventos nem pingos extras.
func _fine_blood(e: Dictionary, index: int) -> int:
	var origin := Vector3(float(e.x),float(e.y),0.)
	for i in FightStage2D._drop_count(e):
		if index >= BLOOD_LIMIT:
			break
		var t := float(e.t) - FightStage2D._drop_delay(e,i)
		if t <= .0 or t >= .196 or int(e.get("caught",0)) & (1 << i):
			continue
		var v := FightStage2D._drop_velocity(e,i)
		var drag := FightStage2D._drop_drag(int(e.seed),i)
		var p := FightStage2D._flight(v,t,drag)
		if p.y >= origin.y:
			continue
		var width := (.015 + .027 * (1.9-drag)/1.12) * (.76 + float(e.pw) * .44) * DROP_SIZE
		if i % 2 == 0 and t < .09:
			var pos := Vector3(p.x,p.y,FightStage2D._spray_depth(e,i,p.x,t))
			var link := FightStage2D._film_link(e,i,float(e.t),pos)
			if link.w > .06:
				var end := origin + Vector3(link.x,-link.y,-link.z)
				var start := origin + Vector3(pos.x,-pos.y,-pos.z)
				_bead(_red,index,start,end,width*.32*link.w,Color("#8C0B15"))
				index += 1
		if index >= BLOOD_LIMIT:
			break
		var fine := FightStage2D._fine_drop(e,i,t,v,drag)
		if fine.w > .02:
			var sat := origin + Vector3(fine.x,-fine.y,-fine.z)
			var tail := sat.lerp(origin,.051)
			_bead(_red,index,sat,tail,width*.36*sqrt(fine.w),Color("#B61320"))
			index += 1
	return index


## Névoa do impacto: gotas de décimos de milímetro que saem com o leque, freiam no ar em um palmo e somem.
## Tudo sai da semente e da idade do lance, então a reprise mostra a mesma nuvem nos dois sentidos.
func _haze(e: Dictionary, index: int) -> int:
	var origin := Vector3(float(e.x),float(e.y),0.)
	var seed_v := int(e.seed)
	var count := FightStage2D._drop_count(e)
	var amount := roundi(HAZE[_level] * smoothstep(.04,.62,float(e.pw)))
	for j in amount:
		if index >= _red.instance_count:
			break
		var a := FightStage2D._hash01(seed_v,j+911)
		var b := FightStage2D._hash01(seed_v,j+1303)
		var c := FightStage2D._hash01(seed_v,j+1777)
		var life := lerpf(.10,.34,a*a)
		var t := float(e.t) - .008*b
		if t <= 0. or t >= life:
			continue
		var i := j % count
		var v := FightStage2D._drop_velocity(e,i).rotated((b-.5)*1.05) * lerpf(.40,1.65,c)
		var drag := lerpf(12.,4.2,a)
		var p := FightStage2D._flight(v,t,drag)
		var back := FightStage2D._flight(v,maxf(0.,t-.0052),drag)
		var side := FightStage2D._spray_depth(e,i,p.x,t*.7) + (c-.5)*2.4*(1.-exp(-drag*t))/drag
		if p.y >= origin.y:
			continue
		var head := origin + Vector3(p.x,-p.y,-side)
		var tail := origin + Vector3(back.x,-back.y,-side)
		_bead(_red,index,head,tail,lerpf(.0035,.0088,a*b),Color(.52,.035,.045,(1.-smoothstep(.45*life,life,t))*.92))
		index += 1
	return index


## Partículas de suor com contraluz. Cada par de gotículas compartilha
## impulso e ângulo, mas a menor sofre o arrasto maior.
func _spray(e: Dictionary, index: int) -> int:
	var origin := Vector3(float(e.x),float(e.y),-float(e.get("depth",0.)))
	for i in FightStage2D._spray_count(e,_level):
		if index >= _mist.instance_count:
			break
		var shift := FightStage2D._spray_sample(e,i)
		if shift.w <= 0.:
			continue
		var pos := origin + Vector3(shift.x,-shift.y,-shift.z)
		var size := (.039 + .049*FightStage2D._hash01(int(e.seed),i+2031)) * (1.+.5*float(e.get("heft",0.)))
		# Algumas nuvens difusas entre as gotículas no contraluz.
		if i%9 == 0:
			size = .22 + .39*smoothstep(0.,.21,float(e.t))
			shift.w *= .088
		_mist.set_instance_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),pos))
		_mist.set_instance_color(index,Color(1.,1.,1.,shift.w))
		index += 1
	return index


func _sweat(e: Dictionary, index: int) -> int:
	var wet := float(e.water)
	var seed_v := int(e.seed)
	var blocked := bool(e.get("block",false))
	var origin := Vector3(float(e.x),float(e.y),-float(e.get("depth",0.0)))
	var heft := float(e.get("heft",0.0))
	var count := clampi(roundi(1.0+wet*minf(1.0,float(e.pw))*(78.0+84.0*heft)),2,_water_limit)
	for i in count:
		if index >= _water_limit:
			break
		var group := i >> 1
		var small := i%2 != 0
		var t := float(e.t) - 0.012*FightStage2D._hash01(seed_v,group+38) - (0.009 if small else 0.0)
		var mass := FightStage2D._hash01(seed_v,group+11)*(0.43 if small else 1.0)
		var life := lerpf(0.23,0.64,mass)*(0.64 if blocked else 1.0+0.62*heft)
		if t <= 0.0 or t >= life:
			continue
		var drag := lerpf(7.3,1.8,mass)*(1.0-0.36*heft)
		var flow := FightStage2D._sweat_velocity(e,i,mass)
		var p := origin + FightStage2D._sweat_flight(flow,t,drag)*Vector3(1,-1,-1)
		if p.y < 0.02:
			continue
		var tail := origin + FightStage2D._sweat_flight(flow,maxf(0.0,t-0.0024-0.0015*mass),drag)*Vector3(1,-1,-1)
		var alpha := (0.41+0.48*wet)*(1.0-smoothstep(0.18*life,life,t))
		alpha *= smoothstep(0.0,0.019,t)*(0.84+0.16*cos(48.0*t+seed_v+i*0.83))
		var glint := maxf(0.0,cos(53.0*t+group*1.97))
		alpha *= (0.48+0.58*glint*glint)*(0.77 if small else 1.0)
		_bead(_water,index,p,tail,(0.008+0.019*mass)*SWEAT_SIZE*(1.0+0.75*heft),Color(0.74+0.13*glint,0.86+0.08*glint,1.0,alpha))
		index += 1
	return index


## Pequena coroa no pouso. Cada gotícula volta ao ponto que o shader
## marca na lona. O mesmo lote prioriza o voo original, sem novo emissor.
func _rebound(index: int, spot: Transform3D, age: float, variation: float, force: float) -> int:
	for j in 3:
		if index >= BLOOD_LIMIT:
			break
		var u := age / (0.086 + 0.032 * force + 0.015 * j)
		if u >= 1.0:
			continue
		var a := 5.8 * variation + 2.22 * j
		var end := Vector3(cos(a),0,sin(a)) * (0.41 - 0.029 * j)
		var arc := 0.114 * force * (1.0 - 0.19 * j)
		var v := maxf(0.0,u - 0.057)
		var head := spot * (end * (0.32 + 0.68*u) + Vector3.UP * (4.0*arc*u*(1.0-u)))
		var back := spot * (end * (0.32 + 0.68*v) + Vector3.UP * (4.0*arc*v*(1.0-v)))
		_bead(_red,index,head,back,(0.009 + 0.012 * force) * (1.0 - 0.12 * j),Color("#940A12"))
		index += 1
	return index


func _marks(stains: Array) -> void:
	var count := mini(stains.size(),FLOOR_LIMIT) if AppSettings.injuries == 0 else 0
	var total := count
	var beads := _red.visible_instance_count
	for i in count:
		var m: Dictionary = stains[i]
		var state := FightStage2D._stain_state(m)
		var speed := Vector2(float(m.get("speed", 0.0)), float(m.get("cross", 0.0)))
		var variation := roundf(FightStage2D._hash01(int(m.seed),69) * 255.0) / 255.0
		var direction := speed.angle() if speed.length_squared() > 0.001 else TAU * variation
		var pool := bool(m.get("pool",false))
		var width := float(m.w) * (4.12 if pool else 3.95) * MARK_SIZE * state.x
		var center := Vector3(float(m.x),0.035,-float(m.get("depth",0.0)))
		if m.has("sole"):
			var foot := Vector2(m.sole)
			var size_u := foot.length()
			var sole := Basis(Vector3.UP,foot.angle()).scaled_local(Vector3(2.9,1.,2.6) * size_u)
			_floor.set_instance_transform(i,Transform3D(sole,center))
			# Alfa também codifica a lateralidade na tomada espelhada.
			var heel := .77 if foot.x < 0. else .884
			_floor.set_instance_color(i,Color(state.y,variation,sqrt(float(m.load)),heel))
			continue
		var basis := Basis(Vector3.UP,direction).scaled_local(Vector3(width * state.z,1,width / sqrt(state.z)))
		var spot := Transform3D(basis,center)
		var force := smoothstep(4.0,17.0,float(m.get("fall",0.0))) * smoothstep(0.021,0.073,float(m.w))
		var age := float(m.get("age",0.0))
		if not pool and force > 0.14 and age < 0.15 and not AppSettings.reduce_motion:
			beads = _rebound(beads,spot,maxf(age,0.0),variation,force)
		_floor.set_instance_transform(i,spot)
		_floor.set_instance_color(i,Color(state.y,variation,state.w,1.0 if pool else 0.75 * force))
		if m.has("pull"):
			var path := Vector2(m.pull)
			if path.length_squared() < .0004:
				continue
			var along := path.length() * 1.28
			var across := 2.65 * minf(.178, float(m.w) * 1.31)
			var axis := Basis(Vector3.UP,path.angle()).scaled_local(Vector3(along,1,across))
			var at := center + Vector3(path.x,.002,-path.y) * .5
			_floor.set_instance_transform(total, Transform3D(axis,at))
			# A faixa vazia entre a gota e a poça identifica o arrasto.
			_floor.set_instance_color(total,Color(state.y,variation,clampf(float(m.w)*13.,.3,1.),.83))
			total += 1
	_floor.visible_instance_count = total
	_red.visible_instance_count = beads


func frame(events: Array, stains: Array) -> void:
	var red := 0
	var water := 0
	var mist := 0
	_gum.visible = false
	for e: Dictionary in events:
		match String(e.kind):
			"drip","blood":
				if AppSettings.injuries == 0:
					red = _blood(e,red)
			"sweat":
				if not AppSettings.reduce_motion:
					water = _sweat(e,water)
					if _mist != null:
						mist = _spray(e,mist)
			"mouth":
				var pos := FightStage2D._mouthguard(float(e.y),float(e.t),float(e.v))
				_gum.position = Vector3(float(e.x)+pos.x,float(e.y)-pos.y,-float(e.get("depth",0.0)))
				_gum.rotation = Vector3(pos.z,0,pos.z*0.43)
				_gum.visible = true
	_red.visible_instance_count = red
	_water.visible_instance_count = water
	if _mist != null:
		_mist.visible_instance_count = mist
	_marks(stains)
	if red > 0 and _level >= Quality.BALANCED and not AppSettings.reduce_motion:
		red = _red.visible_instance_count
		for e: Dictionary in events:
			if e.kind == "blood" and float(e.t) < .22 and float(e.pw) > .107 and red < BLOOD_LIMIT:
				red = _fine_blood(e,red)
		for e: Dictionary in events:
			if e.kind == "blood" and float(e.t) < .35:
				red = _haze(e,red)
		_red.visible_instance_count = red
