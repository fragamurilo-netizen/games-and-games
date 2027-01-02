extends MultiMeshInstance3D
## Projeção das fontes largas da treliça e da luz difusa do teto.
## Recebe a pose final em coordenadas do atleta, inclusive na reprise.
## Uma chamada por atleta. Não há novas luzes nem um mapa de sombras por fonte.
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const MAT := preload("res://scripts/ui/fight2d/canvas_shadows.gdshader")
# Extremidades, largura anatômica, contribuição. As mãos cobrem a luva.
const BONES := [
	[J.HIP, J.NECK, .67, .99], [J.NECK, J.HEAD, .47, .84],
	[J.SH, J.SH+1, .39, .63],
	[J.SH, J.EL, .29, .65], [J.SH+1, J.EL+1, .29, .65],
	[J.EL, J.WR, .23, .74], [J.EL+1, J.WR+1, .23, .74],
	[J.WR, J.WR, .30, .66], [J.WR+1, J.WR+1, .30, .66],
	[J.HP, J.KN, .39, .86], [J.HP+1, J.KN+1, .39, .86],
	[J.KN, J.AN, .26, .80], [J.KN+1, J.AN+1, .26, .80],
	[J.AN, J.TO, .19, .94], [J.AN+1, J.TO+1, .19, .94]]
## O miolo do contato, só debaixo da sola: é ele que prende o pé no chão agora que a sombra do corpo inteiro é fraca.
const SOLES := [[J.AN, J.TO, .115, .97], [J.AN+1, J.TO+1, .115, .97]]
const CONTACT := BONES + SOLES
# Mesma inclinação da luz que produz a silhueta no mapa do Godot.
const KEY_ANGLES := Vector3(-60.0, 21.0, 0.0)
const SIDE_LAMP := Vector3(-14.0, 26.0, 4.5)
var _key_ray: Vector3
var _taper := .5
## Projeções em uso: 0 contato, 1 painel principal, 2 e 3 as duas lâmpadas laterais da treliça.
var _plan := PackedInt32Array([0])
var _key_gain := 1.0
var _used := 0


## Só com `full`, o desenho de sempre: contato, e no Alto também o painel e uma lâmpada lateral.
## Com `level` (0 a 3), as sombras da lona da 4.39: no Desempenho, onde não há mapa de sombra, o
## painel desenha sozinho a sombra do corpo; no Equilibrado o mapa faz o painel e as duas laterais
## cruzam as sombras em estrela; no Alto e no Ultra entram as quatro.
func setup(full: bool, level := -1) -> void:
	_plan = PackedInt32Array([0, 1, 2] if full else [0])
	_key_gain = 1.0
	if level == 0:
		_plan = PackedInt32Array([0, 1])
		_key_gain = 1.8
	elif level == 1:
		_plan = PackedInt32Array([0, 2, 3])
	elif level >= 2:
		_plan = PackedInt32Array([0, 1, 2, 3])
	var axis := Basis.from_euler(KEY_ANGLES * (PI/180.0)).z
	_key_ray = -Vector3(axis.x,0,axis.z) / axis.y
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0,2.0)
	var mat := ShaderMaterial.new()
	mat.shader = MAT
	mat.render_priority = 1
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = _plan.size() * BONES.size() + SOLES.size()
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Largura e opacidade em cada extremidade. A oclusão de contato
## depende da distância à pele, a penumbra da abertura de cada painel.
static func _end(bank: int, height: float, radius: float) -> Vector2:
	var h := maxf(0.,height-radius)
	if bank == 0:
		return Vector2(1.61*radius + .53*h, .30*radius/(radius+.54*h))
	var main := bank == 1
	var spread := (.184 if main else .24)*h
	var alpha := (.195 if main else .151)*smoothstep(.0,1.08,h/radius)
	return Vector2(1.56*radius + spread, alpha*radius/(radius+.61*spread))


func project_pose(points: PackedVector3Array, unit: float, actor_basis: Basis, origin := Vector3.ZERO) -> void:
	_used = 0
	if points.size() == J.COUNT and unit > 0.0:
		var local := actor_basis.transposed()
		var key := local * _key_ray
		var side := local * (SIDE_LAMP - origin)
		var side_b := local * (SIDE_LAMP * Vector3(-1.0, 1.0, 1.0) - origin)
		for bank in _plan:
			for bone: Array in (CONTACT if bank == 0 else BONES):
				var a := points[bone[0]]
				var b := points[bone[1]]
				var radius: float = bone[2] * unit
				if bank == 0 and minf(a.y,b.y) > radius*12.:
					continue
				var ea := _end(bank,a.y,radius)
				var eb := _end(bank,b.y,radius)
				if maxf(ea.y,eb.y) < .008:
					continue
				var density := Vector2(maxf(.0001,ea.y),maxf(.0001,eb.y))*float(bone[3])
				if bank == 1:
					density *= _key_gain
					a += key*maxf(0.,a.y)
					b += key*maxf(0.,b.y)
				elif bank >= 2:
					# As pontas ficam na mesma reta da lâmpada até a lona,
					# inclusive com o atleta de costas e longe do centro.
					var lamp := side if bank == 2 else side_b
					a += (a-lamp)*(maxf(0.,a.y)/maxf(1.,lamp.y-a.y))
					b += (b-lamp)*(maxf(0.,b.y)/maxf(1.,lamp.y-b.y))
				# Uma cápsula quase vertical tem as duas pontas no mesmo
				# pixel. Evitar que o eixo residual crie uma costura no meio.
				var span := Vector2(a.x-b.x,a.z-b.z).length()
				var width := maxf(ea.x,eb.x)
				var resolve := smoothstep(.0,.69*width,span)
				var core := maxf(density.x,density.y)
				density = Vector2(core,core).lerp(density,resolve)
				_taper = .5+.5*resolve*(eb.x-ea.x)/width
				if bank == 0:
					width = lerpf(minf(ea.x,eb.x),width,resolve)
				_capsule(a,b,width,density)
	multimesh.visible_instance_count = _used


func _capsule(a: Vector3, b: Vector3, radius: float, density: Vector2) -> void:
	var center := (a+b) * .5
	center.y = .036
	var axis := Vector3(b.x-a.x, 0, b.z-a.z)
	var length := .5 * axis.length()
	axis = axis.normalized() if length > .0001 else Vector3.RIGHT
	var size := length + radius
	var frame := Basis(axis * size, axis.cross(Vector3.UP) * radius, Vector3.DOWN)
	multimesh.set_instance_transform(_used, Transform3D(frame,center))
	multimesh.set_instance_custom_data(_used,Color(length / size,density.x,density.y,_taper))
	_used += 1
