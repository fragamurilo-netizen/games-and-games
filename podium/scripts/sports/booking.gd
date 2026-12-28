extends RefCounted
## A decisão usa o contato original, mesmo que o cartão saia minutos depois.
## A opção de arbitragem continua soberana.
const RATES := [[0.22, 0.65], [0.10, 0.45], [0.0, 0.30], [0.0, 0.0]]
const DURATION := 1.85

static func severity(offender: Mover, victim: Mover) -> float:
	var axis := (victim.p - offender.p).slide(Vector3.UP).normalized()
	var behind := maxf(0.0, Vector3(sin(victim.yaw), 0, cos(victim.yaw)).dot(axis))
	var impact := smoothstep(1.0, 7.0, (offender.v - victim.v).dot(axis))
	return 0.52 * impact + 0.30 * behind + 0.18 * smoothstep(2.6, 6.2, victim.v.length())


static func probability(mode: int, hard: bool, force: float, count: int) -> float:
	var base := float(RATES[clampi(mode, 0, 3)][1 if hard else 0])
	if base <= 0.0:
		return 0.0
	var repeat := clampf(float(count - 1) * 0.12, 0.0, 0.36)
	return clampf(base * (0.57 + force * 1.10) + repeat, 0.0, 1.0)


## A placa só é criada em uma partida desenhada, na primeira advertência.
## O mesmo objeto acompanha a mão já resolvida pela animação.
static func show_card(s: TeamSport) -> void:
	var elapsed := s.t - float(s.booking.get("at", -100.0))
	var show := s.st == "parada" and elapsed >= 0.14 and elapsed < DURATION - 0.16 and is_instance_valid(s.official)
	if not show:
		if is_instance_valid(s.card_prop):
			s.card_prop.visible = false
		return
	if not is_instance_valid(s.card_prop):
		s.card_prop = MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.086, 0.123, 0.005)
		s.card_prop.mesh = mesh
		s.card_prop.material_override = StandardMaterial3D.new()
		s.card_prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(s.card_prop)
	var red := bool(s.booking.red) and elapsed > 0.72
	var material := s.card_prop.material_override as StandardMaterial3D
	material.albedo_color = Color("#ff1826") if red else Color("#ffde03")
	material.emission_enabled = true
	material.emission = material.albedo_color
	material.emission_energy_multiplier = 0.62
	s.card_prop.visible = true
	var ref: Athlete = s.official
	s.card_prop.global_transform = Transform3D(Basis(Vector3.UP, ref.global_rotation.y), ref.palm(1) + Vector3.UP * 0.093 + ref.global_basis.z * 0.053)
