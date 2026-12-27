extends SceneTree
## godot --headless --script res://tools/muscle_light_probe.gd
## A flexão aparente e o suor vêm da pose final, também na reprise.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _pose(body: Human3D, channel: int, angle: float) -> Vector4:
	var side := channel % 2
	var arm := channel < 2
	var bone := Body3D.side_bone(side, Body3D.P_UARM if arm else Body3D.P_THIGH)
	var start: Vector3 = body._limb[bone][0]
	var joint: Vector3 = body._limb[bone][1]
	var axis := start.direction_to(joint)
	var turn := axis.cross(Vector3.RIGHT if arm else Vector3.LEFT).normalized()
	var length := body.rig.forearm if arm else body.rig.shin_length
	var end := joint + axis.rotated(turn, angle) * length
	body.pose_limb(bone + 1, joint, end, Vector3.RIGHT)
	if not arm:
		body.pose_limb(bone + 2, end, end + Vector3.RIGHT * 0.55, Vector3.UP)
	body.settle(Vector3.INF, Vector3(25, 6, 0))
	return body.surface.get_shader_parameter("contraction")


func _run(w: GameWorld, div: String, boxing: bool) -> void:
	var f := FighterGenerator.make(w, div, 74.0, 28, false, "BRA")
	if boxing:
		f.look.bx_div = 2
	var rig := Rig2D.from_fighter(w, f, 1.0)
	var holder := Node3D.new()
	var body := Human3D.make(rig, holder)
	Studio._stand(body, rig)
	_check(rig.boxing == boxing, "Modalidade " + div)
	for channel in 4:
		var straight := _pose(body, channel, 0.)
		var bent := _pose(body, channel, 1.3)
		var closed := _pose(body, channel, 2.36)
		_check(straight[channel] < .01 and bent[channel] > .20 and bent[channel] < .83 and closed[channel] > .99, "Contração gradual " + str(channel))
		closed[channel] = straight[channel]
		_check(closed.is_equal_approx(straight), "Flexão alterou outro membro " + str(channel))
		_check(_pose(body, channel, 1.3).is_equal_approx(bent), "Flexão mudou na mesma pose")
	var pose: Vector4 = body.surface.get_shader_parameter("contraction")
	var tone: Color = body.surface.get_shader_parameter("tone")
	for sheen: float in [0.0, 0.8, 0.0]:
		rig.sheen = sheen
		body.damage([], 0)
		var film: Vector4 = body.surface.get_shader_parameter("wet")
		_check(is_equal_approx(film.x, sheen), "Suor na pele " + div)
		_check(body.surface.get_shader_parameter("tone") == tone, "Mudou a cor da ficha")
		_check(body.surface.get_shader_parameter("contraction") == pose, "Suor alterou a pose")
	holder.free()


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 5
	for div: String in ["M77", "F57"]:
		for boxing: bool in [false, true]:
			_run(w, div, boxing)
	print("Pele em movimento · %d verificações · %d falhas" % [checks, failures])
	quit(int(failures > 0))
