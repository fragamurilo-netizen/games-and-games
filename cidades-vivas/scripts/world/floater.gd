class_name Floater
extends Node
## Empuxo de Arquimedes para um RigidBody3D (pai). O `Ocean` (e o `WaterBody`) põe um em todo corpo rígido que
## entra na água; dá para pôr à mão também. Pontos de amostra nos cantos de baixo da caixa do
## corpo + centro: cada um recebe a força da água deslocada naquele pedaço, então o objeto
## tomba, balança na onda e desvira sozinho. Arrasto na água (linear e angular), corrente e o vai
## e vem da onda levam o objeto. Densidade: meta "tipo_fisico" (madeira, metal…), meta
## "densidade" (kg/m³) ou massa / volume da caixa.

var body: RigidBody3D
var volume := 0.0                   # m³ da caixa
var density := 0.0                  # kg/m³
var points: Array = []              # Vector3 local
var half := Vector3.ONE * 0.25
var submerged := 0.0                # 0..1 (última medida)
var _was_wet := false


func _ready() -> void:
	body = get_parent() as RigidBody3D
	if body == null:
		queue_free()
		return
	var aabb := _shape_aabb()
	half = aabb.size * 0.5
	volume = maxf(aabb.size.x * aabb.size.y * aabb.size.z, 0.0005)
	var dens: Dictionary = {}
	dens = Water.cfg().get("densidades", {})
	if body.has_meta("densidade"):
		density = float(body.get_meta("densidade"))
	elif body.has_meta("tipo_fisico") and dens.has(str(body.get_meta("tipo_fisico"))):
		density = float(dens[str(body.get_meta("tipo_fisico"))])
	else:
		density = body.mass / volume
	var c := aabb.get_center()
	var lo := c.y - half.y * 0.8
	points = [Vector3(c.x - half.x * 0.8, lo, c.z - half.z * 0.8), Vector3(c.x + half.x * 0.8, lo, c.z - half.z * 0.8),
		Vector3(c.x - half.x * 0.8, lo, c.z + half.z * 0.8), Vector3(c.x + half.x * 0.8, lo, c.z + half.z * 0.8), c]


func _shape_aabb() -> AABB:
	var out := AABB()
	var first := true
	for ch in body.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape:
			var cs := ch as CollisionShape3D
			var dbg := cs.shape.get_debug_mesh()
			var a := cs.transform * (dbg.get_aabb() if dbg else AABB(Vector3(-0.25, -0.25, -0.25), Vector3(0.5, 0.5, 0.5)))
			out = a if first else out.merge(a)
			first = false
	if first:
		out = AABB(Vector3(-0.25, -0.25, -0.25), Vector3(0.5, 0.5, 0.5))
	return out


func _physics_process(delta: float) -> void:
	if body == null or body.freeze:
		return
	var xf := body.global_transform
	# mar, rio, lago ou piscina: a mesma conta (Water)
	var oc: Object = Water.at(xf.origin.x, xf.origin.z)
	if oc == null:
		_was_wet = false
		return
	var n := points.size()
	var share := volume / float(n)
	var span := half.y * 2.0
	var wet := 0.0
	# a gravidade do projeto é 19,6 (queda mais "pesada"): o empuxo usa a mesma, senão nada boia
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.81)) * body.gravity_scale
	for lp: Vector3 in points:
		var wp := xf * lp
		var surf: float = oc.height_at(wp.x, wp.z)
		var depth := surf - (wp.y - half.y * 0.2)
		if depth <= 0.0:
			continue
		var f := clampf(depth / maxf(span, 0.05), 0.0, 1.0)
		wet += f / float(n)
		var up := Vector3.UP * (Ocean.RHO * g * share * f)
		var flow: Vector3 = oc.velocity_at(wp.x, wp.z)
		var pv := body.linear_velocity + body.angular_velocity.cross(wp - xf.origin)
		var rel := flow - pv
		var drag := rel * (Ocean.RHO * share * f * 2.2) / maxf(span, 0.1)
		drag.y *= 1.6
		body.apply_force(up + drag, wp - xf.origin)
	submerged = wet
	if wet > 0.0:
		body.angular_velocity *= pow(0.25, delta * wet)
		if not _was_wet and body.linear_velocity.length() > 2.0:
			oc.splash(body.global_position, clampf(body.mass / 40.0, 0.4, 2.0) * clampf(body.linear_velocity.length() / 6.0, 0.4, 1.6))
	_was_wet = wet > 0.05
