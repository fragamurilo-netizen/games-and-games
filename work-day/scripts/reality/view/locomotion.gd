extends RefCounted

const CLEARANCE := 0.115
const GAP := 0.47

static func clear_at(lay: OfficeLayout, p: Vector3) -> bool:
	if p.x < CLEARANCE or p.z < CLEARANCE or p.x >= lay.W - CLEARANCE or p.z >= lay.D - CLEARANCE:
		return false
	for offset: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		if lay.nav.is_point_solid(lay.to_cell(p + offset * CLEARANCE)): return false
	return true


static func slide(lay: OfficeLayout, origin: Vector3, delta: Vector3, crowd: PackedVector3Array) -> Vector3:
	var at := origin
	var steps := maxi(1, ceili(delta.length() / 0.075))
	var step := delta / steps
	for i in steps:
		var d := step
		for other in crowd:
			var away := at - other
			away.y = 0.0
			if away.length_squared() > 0.32 or away.dot(d) >= 0.0: continue
			var distance := away.length()
			if distance < 0.0001: continue
			var normal := away / distance
			var contact := d.dot(normal) + maxf(0.0, distance - GAP)
			if contact < 0.0: d -= normal * contact
		var next := at + d
		if clear_at(lay, next):
			at = next
		elif clear_at(lay, Vector3(next.x, at.y, at.z)):
			at.x = next.x
		elif clear_at(lay, Vector3(at.x, at.y, next.z)):
			at.z = next.z
		elif not clear_at(lay, at):
			var free := lay.cell_pos(lay.free_cell_near(lay.to_cell(at)))
			if next.distance_squared_to(free) < at.distance_squared_to(free): at = next
	return at


static func pass_by(lay: OfficeLayout, pos: Vector3, yaw: float, crowd: PackedVector3Array) -> Vector3:
	var forward := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(-forward.z, 0, forward.x)
	var shift := 0.0
	for other in crowd:
		var offset := other - pos
		if offset.length_squared() > 1.21: continue
		var ahead := offset.dot(forward)
		var side := offset.dot(right)
		if ahead < -0.42 or absf(side) >= GAP: continue
		var amount := (GAP - absf(side)) * (1.0 - smoothstep(0.04, 1.05, absf(ahead)))
		if amount > absf(shift): shift = -amount if side > 0.04 else amount
	if absf(shift) < 0.003: return pos
	var side_step := right * clampf(shift, -0.285, 0.285)
	return slide(lay, pos, side_step, PackedVector3Array())
