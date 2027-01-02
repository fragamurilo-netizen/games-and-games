extends RefCounted
## Camada visual da luta. Recebe os dados do quadro, inclusive ao voltar no
## replay. Não avança relógios nem consome números aleatórios do simulador.
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const SweatBurst := preload("res://scripts/ui/fight2d/sweat_burst.gd")
const BLOOD_LIMIT := 110
const FLOOR_LIMIT := 96
## A marca na lona é desenhada pouco maior do que é, para continuar legível no celular. A gota no ar tem
## o tamanho real e nunca fica menor que um pixel. A trajetória e o pouso continuam os da luta.
const DROP_SIZE := .35 # a maior gota tem uns 5 mm; o volume do sangue vem da névoa (sweat_burst.gdshader)
const MARK_SIZE := 1.12
var _level := Quality.PERFORMANCE
var _air := SweatBurst.new()
var _red: MultiMesh
var _floor: MultiMesh
var _gum: MeshInstance3D
## Lona molhada: cada pancada em pele suada deixa um leque de pingos, que seca em `WET_LIFE` segundos de luta.
const WET_LIFE := 16.0
const WET_LIMIT := 14
var _wet: MultiMesh
var _wet_marks: Array[Dictionary] = []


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
	var leg := r.thigh_dmg if r.calf_dmg+r.thigh_dmg > 0.0 else r.leg_dmg
	var lead := r.dir if r.lead() == "n" else -r.dir
	mat.set_shader_parameter("swipe", wear.swipe if gore else Vector4.ZERO)
	mat.set_shader_parameter("swipe_age", wear.swipe_age)
	mat.set_shader_parameter("body_marks",Vector4(r.body_dmg,leg,r.calf_dmg,r.guard_load)*level)
	var phase := 0.0 if AppSettings.reduce_motion else r.sweat_phase
	mat.set_shader_parameter("wet",Vector4(r.sheen,phase,r.smear if gore else 0.0,edema(r)))
	mat.set_shader_parameter("care_cold", r.care_cold)
	mat.set_shader_parameter("care_gel", r.care_gel)
	mat.set_shader_parameter("care_press", r.care_press if gore else Vector4.ZERO)
	mat.set_shader_parameter("pose",Vector4(r.dir,lead,r.flash*level,level))
	mat.set_shader_parameter("site_side", sides(r))
	mat.set_shader_parameter("rubbed",(wear.rubbed + Vector2(0.10, 0.06) * r.smear).min(Vector2(0.92, 0.92)) if gore else Vector2.ZERO)
	_harm(mat, r, level, gore)


## Caminho assado de cada ponto do rosto, na ordem de `Wounds`: sobrancelha, embaixo do olho, maçã, mandíbula, testa, nariz,
## boca e queixo. O corte sem caminho próprio usa o do vizinho, puxado até ele (`face_harm.gdshaderinc`).
const PATHS: Array[int] = [0, 1, 1, 1, 0, 2, 3, 3]
## Onde cada caminho nasce no molde: lado, altura e quanto a pele avança ali.
const SPRING: Array[Vector3] = [Vector3(.40, 7.50, 1.38), Vector3(.46, 7.09, 1.36), Vector3(.072, 6.965, 1.50), Vector3(.17, 6.55, 1.45)]


## O rosto que a pele desenha. Na luta é o do motor; no retrato antigo e nas folhas de prova ele sai dos quatro números de sempre.
static func face_of(r: Rig2D) -> Rig2D.Wounds:
	# Cena e folha de prova que só escrevem os números antigos deixam o rosto ponto por ponto limpo: aí valem os números.
	if r.harm != null and not (r.cut + maxf(0.0, r.swelling) > 0.02 and r.harm.clean()):
		return r.harm
	var marks := r.face_marks
	if marks.x < 0.0:
		marks = Vector4(0.8,0.71,0.39,0.26)*r.bruise
	if r.cut <= 0.0 and r.swelling <= 0.0 and marks == Vector4.ZERO and r.sites.is_empty():
		return null
	var key := [r.cut, r.bleed, r.wound, r.sites, r.flows, marks, r.swelling, r.wear.film_up, r.wear.film_back, r.wear.mature, sides(r)]
	if r.has_meta("old_face") and (r.get_meta("old_face") as Array)[0] == key:
		return r.get_meta("old_face")[1]
	var w := Rig2D.Wounds.new("boxe" if r.boxing else "mma", 7)
	var site := maxi(0, FightDamage.SITES.find(r.wound))
	var deep := [0.0, 0.0, 0.0, 0.0]
	var flow := [0.0, 0.0, 0.0, 0.0]
	for i in 4:
		deep[i] = float(r.sites[i]) if i < r.sites.size() else (r.cut if site == i else 0.0)
		flow[i] = float(r.flows[i]) if i < r.flows.size() else (r.bleed if site == i else 0.0)
	# Sem marca perto do olho o inchaço é do nariz ou da boca: a pálpebra não fecha.
	var near_eye := 1.0 - (1.0 - marks.x) * (1.0 - 0.39 * marks.y)
	w.adopt({"sites": deep, "flows": flow, "marks": [marks.x, marks.y, marks.z, marks.w], "swell": r.swelling * smoothstep(0.0, 0.30, near_eye)}, 0)
	var own := sides(r)
	for row: PackedVector4Array in [w.swell, w.bruise]:
		for k in 3:
			var keep := 0 if own[0 if k < 2 or row == w.swell else 1] > 0.0 else 1
			row[keep][k] = maxf(row[0][k], row[1][k])
			row[1 - keep][k] = 0.0
	for k in 3:
		var part := [marks.x, marks.x, marks.y][k] as float
		var aged := minf(1.0, [r.wear.mature.x, r.wear.mature.x, r.wear.mature.y][k] / maxf(0.02, part))
		w.ripe[0][k] = aged
		w.ripe[1][k] = aged
	w.ripe[2].y = minf(1.0, r.wear.mature.z / maxf(0.02, marks.z))
	w.ripe[2].z = minf(1.0, r.wear.mature.w / maxf(0.02, marks.w))
	for i in Rig2D.Wounds.CUTS:
		if w.has_cut(i):
			var k := Rig2D.Wounds.OLD[int(w.cut_body[i].z)]
			w.cut_past[i].x = 1.0 - exp(-2.2 * maxf(r.wear.film_up[k], r.wear.film_back[k]))
			w.cut_past[i].y = 0.0 if flow[k] > 0.0 else 1.0
			w.cut_now[i].z = flow[k]
			w.cut_at[i].x = absf(w.cut_at[i].x) * (sides(r)[k])
	w.nose_past = Vector4(r.wear.film_up[2] if sides(r).z > 0.0 else 0.0, r.wear.film_up[2] if sides(r).z < 0.0 else 0.0, r.wear.film_up[3], 0.0 if r.bleed > 0.0 else 1.0)
	r.set_meta("old_face", [key, w])
	return w


## Quanto do caminho o sangue já fez: a primeira gota desce depressa, o filete comprido leva minutos.
static func _reach(spent: float) -> float:
	return minf(0.97, 1.05 * pow(clampf(spent, 0.0, 1.0), 0.58))


static func _harm(mat: ShaderMaterial, r: Rig2D, level: float, gore: bool) -> void:
	var w := face_of(r)
	var mark: Array = [-1, -1, level, gore] if w == null else [w.get_instance_id(), w.rev, level, gore]
	if level <= 0.0 and not gore or w != null and w.clean() and r.body_dmg + r.leg_dmg + r.guard_load <= 0.0:
		mark = [-1, -1, level, gore]
	# A ferida muda devagar: entre um golpe e outro basta acertar a pele a cada poucos quadros.
	if mat.has_meta("harm"):
		var last: Array = mat.get_meta("harm")
		if last == mark:
			return
		if mark[0] != -1 and last[0] == mark[0] and last[2] == level and last[3] == gore and last[5] == w.news and absi(int(mark[1]) - int(last[1])) < 6:
			return
	mark.append(0)
	mark.append(w.news if w != null else -1)
	mat.set_meta("harm", mark)
	if mark[0] == -1:
		mat.set_shader_parameter("harmed", 0.0)
		mat.set_shader_parameter("cut_count", 0)
		mat.set_shader_parameter("eye_puff", Vector2.ZERO)
		var none := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
		for key: StringName in [&"puffs", &"bruises", &"ripes", &"raws"]:
			mat.set_shader_parameter(key, none)
		mat.set_shader_parameter("nose_now", Vector4.ZERO)
		mat.set_shader_parameter("nose_run", Vector4.ZERO)
		mat.set_shader_parameter("limbs", none)
		return
	var at := PackedVector4Array()
	var now := PackedVector4Array()
	var run := PackedVector4Array()
	var warp := PackedVector4Array()
	if gore:
		for i in Rig2D.Wounds.CUTS:
			if not w.has_cut(i):
				continue
			var c := w.cut_at[i]
			var n := w.cut_now[i]
			var p := w.cut_past[i]
			var part := int(w.cut_body[i].z)
			var k := PATHS[part]
			var spot := Vector2(c.x / 1.10, 7.21 + c.y / 1.07)
			at.append(Vector4(spot.x, spot.y, c.z, c.w * 0.5))
			var kind := int(w.cut_kind[i])
			now.append(Vector4((0.030 + 0.42 * n.y * sqrt(n.x)) * (0.8 if kind == 1 else 1.0), n.x, float(kind), p.z))
			var lying := 0.0
			var old: int = Rig2D.Wounds.OLD[part]
			var both := r.wear.film_up[old] + r.wear.film_back[old]
			if both > 0.0:
				lying = r.wear.film_back[old] / both
			var full := _reach(p.x)
			var left := full * (1.0 - 0.94 * p.z)
			run.append(Vector4(left * minf(1.0, 2.0 * (1.0 - lying)), left * minf(1.0, 2.0 * lying), maxf(smoothstep(0.01, 0.15, n.z), 1.0 - p.y), full))
			# Ângulo do corte em volta do eixo da cabeça; a pele recua para os lados.
			var turn := atan2(absf(spot.x), 1.47 - 0.42 * spot.x * spot.x - 0.45)
			var spring := SPRING[k]
			var pull := Vector2(-(atan2(spring.x, spring.z - 0.45) - turn) / 3.5, -(spring.y - spot.y) / 2.5)
			warp.append(Vector4(pull.x, pull.y, turn, float(k)))
	var count := at.size()
	for list: PackedVector4Array in [at, now, run, warp]:
		list.resize(Rig2D.Wounds.CUTS)
	mat.set_shader_parameter("cut_count", count)
	mat.set_shader_parameter("cut_at", at)
	mat.set_shader_parameter("cut_now", now)
	mat.set_shader_parameter("cut_run", run)
	mat.set_shader_parameter("cut_warp", warp)
	var puffs := w.swell.duplicate()
	var bruises := w.bruise.duplicate()
	var raws := w.raw.duplicate()
	for i in 3:
		puffs[i] *= level
		bruises[i] *= level
		raws[i] *= level
	mat.set_shader_parameter("puffs", puffs)
	mat.set_shader_parameter("bruises", bruises)
	mat.set_shader_parameter("ripes", w.ripe)
	mat.set_shader_parameter("raws", raws)
	mat.set_shader_parameter("eye_puff", puffed(r))
	mat.set_shader_parameter("nose_now", Vector4(w.nose.x * level, w.nose.y * level, w.mouth.y if gore else 0.0, w.mouth.x if gore else 0.0))
	var spilt := w.nose_past if gore else Vector4.ZERO
	var laid := r.wear.film_up.z + r.wear.film_back.z
	mat.set_shader_parameter("nose_run", Vector4(_reach(spilt.x), _reach(spilt.y), _reach(spilt.z), r.wear.film_back.z / laid if laid > 0.0 else 0.0))
	mat.set_shader_parameter("nose_live", maxf(smoothstep(0.01, 0.15, w.nose.z + w.nose.w), 1.0 - spilt.w))
	var legs := PackedVector4Array([w.limbs[0] * level, w.limbs[1] * level])
	# Na folha de prova sem rosto próprio a perna da frente leva tudo.
	if r.harm == null:
		var front := 0 if (r.dir if r.lead() == "n" else -r.dir) > 0.0 else 1
		legs[front] = Vector4(r.thigh_dmg if r.calf_dmg + r.thigh_dmg > 0.0 else r.leg_dmg, r.calf_dmg, r.body_dmg, r.guard_load) * level
	mat.set_shader_parameter("limbs", legs)
	mat.set_shader_parameter("harmed", 1.0)


## Volume em volta de cada olho, direito e esquerdo, de 0 a 1.
static func puffed(r: Rig2D) -> Vector2:
	var level := AppSettings.damage_scale()
	var w := face_of(r)
	if w == null:
		return Vector2.ZERO
	return Vector2(smoothstep(0.06, 0.80, w.bulk(0)), smoothstep(0.06, 0.80, w.bulk(1))) * level


## Quanto cada pálpebra já não abre.
static func lids(r: Rig2D) -> Vector2:
	var w := face_of(r)
	if w == null:
		return Vector2.ZERO
	var level := AppSettings.damage_scale()
	var e := puffed(r)
	return Vector2(clampf((0.12 * e.x + w.shut(0) * level) * level, 0.0, 1.0), clampf((0.12 * e.y + w.shut(1) * level) * level, 0.0, 1.0))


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
	_level = Quality.of("efeitos")
	_air.setup(parent, _level)
	var liquid := ShaderMaterial.new()
	liquid.shader = preload("res://scripts/ui/fight2d/blood_drop.gdshader")
	var drop := bead
	if _level >= Quality.HIGH:
		drop = bead.duplicate() as SphereMesh
		drop.radial_segments = 13
		drop.rings = 6
	_red = _batch(parent,drop,liquid,BLOOD_LIMIT)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var stain := ShaderMaterial.new()
	stain.shader = preload("res://scripts/ui/fight2d/stain_3d.gdshader")
	stain.render_priority = 4
	_floor = _batch(parent,plane,stain,FLOOR_LIMIT * 2)
	var damp := ShaderMaterial.new()
	damp.shader = preload("res://scripts/ui/fight2d/mat_wet.gdshader")
	damp.render_priority = 3
	_wet = _batch(parent, plane, damp, WET_LIMIT)
	var gum := TorusMesh.new()
	gum.inner_radius = 0.091
	gum.outer_radius = 0.19
	gum.rings = 12
	gum.ring_segments = 6
	_gum = MeshInstance3D.new()
	_gum.mesh = gum
	_gum.visible = false
	parent.add_child(_gum)


## Troca a quantidade de gotas com a luta aberta.
func tune(level: int) -> void:
	if level != _level:
		_level = level
		_air.resize(level)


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
		var exposure := 0.0 if AppSettings.reduce_motion else 0.0070 + 0.0020 * mass
		var before := maxf(0.0, t - exposure)
		var tail := FightStage2D._flight(velocity,before,drag)
		var head := origin + Vector3(p.x,-p.y,0)
		var back := origin + Vector3(tail.x,-tail.y,0)
		if not drip:
			head.z = -FightStage2D._spray_depth(e,i,p.x,t)
			back.z = -FightStage2D._spray_depth(e,i,tail.x,before)
		var width := (0.015 + 0.027 * mass) * (0.76 + float(e.pw) * 0.44) * DROP_SIZE * (1.0 + 0.35 * float(e.get("heft",0.0)))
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


## Quantas marcas da lona aparecem, da mais nova para trás (`GraphicsOptions`, marcas).
var keep := 1 << 20


func _marks(stains: Array) -> void:
	stains = stains.slice(maxi(0,stains.size()-keep)) if stains.size() > keep else stains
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


func _dampen(events: Array, dt: float) -> void:
	for m in _wet_marks:
		m.age += maxf(0.0, dt)
	_wet_marks = _wet_marks.filter(func(m: Dictionary) -> bool: return m.age < WET_LIFE)
	for e: Dictionary in events:
		if e.kind != "sweat" or e.has("landed") or float(e.t) < 0.34:
			continue
		# A marca é do lance: a reprise, que copia os lances já marcados, não molha a lona outra vez.
		e["landed"] = true
		var power := clampf(float(e.pw), 0.0, 1.0) * clampf(float(e.water), 0.0, 1.0)
		if power < 0.16 or e.get("spit", false) or e.get("mat", false):
			continue
		var touch := Vector3(float(e.x), 0.0, -float(e.get("depth", 0.0)))
		var way := Vector2(float(e.v), 0.0)
		if e.has("core"):
			var core: Vector3 = e.core
			way = (way * 0.5 + Vector2(core.x - touch.x, core.z - touch.z).normalized()).normalized()
		_wet_marks.append({"age": 0.0, "at": touch, "way": way.angle(), "size": 2.6 + 4.6 * power, "power": smoothstep(0.1, 0.8, power), "luck": float(int(e.seed) % 97) / 97.0})
		if _wet_marks.size() > WET_LIMIT:
			_wet_marks.pop_front()
	for i in _wet_marks.size():
		var m: Dictionary = _wet_marks[i]
		var turn := Basis(Vector3.UP, -float(m.way))
		var size := float(m.size)
		_wet.set_instance_transform(i, Transform3D(turn.scaled_local(Vector3(size, 1.0, size * 0.92)), (m.at as Vector3) + turn * Vector3(size * 0.5, 0.0, 0.0) + Vector3.UP * 0.031))
		_wet.set_instance_color(i, Color(float(m.power) * smoothstep(0.0, 0.25, float(m.age)) * (1.0 - smoothstep(WET_LIFE * 0.35, WET_LIFE, float(m.age))), float(m.luck), 0.8, 1.0))
	_wet.visible_instance_count = _wet_marks.size()


## `dt` é quanto de luta passou neste quadro; na reprise lenta ele encolhe e a gota deixa de riscar.
func frame(events: Array, stains: Array, dt := 1.0 / 60.0) -> void:
	var red := 0
	_gum.visible = false
	_air.frame(events, dt)
	_dampen(events, dt)
	for e: Dictionary in events:
		match String(e.kind):
			"drip","blood":
				if AppSettings.injuries == 0:
					red = _blood(e,red)
			"mouth":
				var pos := FightStage2D._mouthguard(float(e.y),float(e.t),float(e.v))
				_gum.position = Vector3(float(e.x)+pos.x,float(e.y)-pos.y,-float(e.get("depth",0.0)))
				_gum.rotation = Vector3(pos.z,0,pos.z*0.43)
				_gum.visible = true
	_red.visible_instance_count = red
	_marks(stains)
	if red > 0 and _level >= Quality.BALANCED and not AppSettings.reduce_motion:
		red = _red.visible_instance_count
		for e: Dictionary in events:
			if e.kind == "blood" and float(e.t) < .22 and float(e.pw) > .107 and red < BLOOD_LIMIT:
				red = _fine_blood(e,red)
		_red.visible_instance_count = red
