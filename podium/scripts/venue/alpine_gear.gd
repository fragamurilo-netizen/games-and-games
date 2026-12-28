extends RefCounted
## Pés e fixações seguem a mesma matriz de apoio. Bastões acompanham a palma
## já solucionada pela IK e a ponta respeita a altura da neve sob cada mão.
const Rider = preload("res://scripts/sports/winter_edge.gd")
const RUBBER := Color("#18202d")
const BRIGHT := Color("#ffae32")
const TRACK_COUNT := 108
var ski: Array[Node3D] = []
var sticks: Array[Node3D] = []
var boot: Array[Transform3D] = []
var body: Athlete
var board := false
var k := 1.0
var spray: GPUParticles3D
var spray_time := 0.0
var tracks: MultiMesh
var last_s := -1.0
var prior := Vector3.ZERO
var track := 0


func build(w: Node3D, a: Athlete, snowboard: bool) -> void:
	body = a
	board = snowboard
	k = a.hip_h / 0.95
	var tint: Color = a.kit.get("top_col", Color.WHITE)
	var accent: Color = a.kit.get("trim_col", BRIGHT)
	var slalom := not board and str(a.info.get("prova_id", "")) in ["ski_m", "ski_f"]
	Gear.helmet(a, "skate", tint)
	_visor(a,accent)
	for i in (1 if board else 2):
		var blade := Build.new()
		_shape(blade, tint, accent)
		var n := blade.node()
		a.add_child(n)
		ski.append(n)
	for i in 2:
		var dir := 1.0 if i == 0 else -1.0
		var stance := Transform3D.IDENTITY
		stance.origin.y = 0.028
		if board:
			stance.basis = Basis(Vector3.UP, deg_to_rad(81.0 if i == 0 else 64.0))
			stance.origin += Vector3(-0.051,0,-0.274*dir) * k
		boot.append(stance)
		var bk := Build.new()
		_binding(bk,accent)
		var foot := bk.node()
		foot.transform = stance.scaled_local(Vector3.ONE*k)
		ski[0 if board else i].add_child(foot)
		if not board:
			var pole := Build.new()
			pole.color(RUBBER).cyl(Vector3.UP*0.065, Vector3.DOWN*0.094, 0.016, 12)
			pole.color(tint,0.31).cyl(Vector3.DOWN*0.09,Vector3.DOWN*1.125,0.008,8)
			pole.color(BRIGHT,0.24).cyl(Vector3.DOWN*0.98,Vector3.DOWN*1.125,0.0085,8)
			pole.color(RUBBER).cyl(Vector3.DOWN*1.12,Vector3.DOWN*1.153,0.004,8)
			pole.ring(Vector3.DOWN*1.08,0.029,0.005,Vector3.UP,12,5)
			pole.cyl(Vector3.DOWN*1.08,Vector3.DOWN*1.083,0.029,12)
			if slalom:
				_slalom_guard(pole, i, accent)
			var stick := pole.node()
			a.add_child(stick)
			sticks.append(stick)
	spray = Fx.burst(w, "agua", 24)
	spray.lifetime = 0.36
	(spray.process_material as ParticleProcessMaterial).spread = 31.0
	_tracks(w)


## No slalom a mão e a canela desviam a baliza. A concha fecha por
## fora da luva e fica alinhada ao cabo durante a plantada do bastão.
func _slalom_guard(pole: Build, side: int, accent: Color) -> void:
	var edge := 1.0 if side == 0 else -1.0
	var shield := Color("#d1ee36") if accent.get_luminance() < 0.36 else accent
	pole.color(shield, 0.28)
	Protecao._bloco(pole, [
		[Vector3(0, 0.079, 0), 0.022, 0.021],
		[Vector3(edge*0.012, 0.065, 0.043), 0.047, 0.032],
		[Vector3(edge*0.024, 0.036, 0.074), 0.057, 0.017],
		[Vector3(edge*0.024, -0.042, 0.082), 0.055, 0.015],
		[Vector3(edge*0.018, -0.080, 0.067), 0.046, 0.015],
		[Vector3(0, -0.118, 0.016), 0.022, 0.032],
		[Vector3(0, -0.134, 0), 0.015, 0.017]], 0.75, 12)
	pole.color(RUBBER).ring(Vector3.DOWN*0.132, 0.015, 0.004, Vector3.UP, 12, 5)
	# A placa acompanha o segmento real entre o joelho e a bota.
	var shin := Athlete.Bn.CANELA_E if side == 0 else Athlete.Bn.CANELA_D
	var ankle := (body.gp[shin+1] as Vector3) - (body.gp[shin] as Vector3)
	var plate := Build.new()
	var base := Vector3(0, 0.016, 0.061) * k
	var tip := ankle * 0.81 + Vector3(0, 0, 0.094) * k
	plate.color(shield, 0.30)
	Protecao._almofada(plate, base, tip, 0.069*k, 0.051*k, 0.018*k, 0.011*k, 0.72)
	plate.color(RUBBER, 0.48)
	for t: float in [0.16, 0.55]:
		plate.ring(ankle*t, 0.071*k, 0.006*k, ankle.normalized(), 16, 5)
	# Nervuras em relevo sobre a face que encontra a baliza.
	for s: float in [-1.0, 1.0]:
		plate.tube([base.lerp(tip, 0.08) + Vector3(s*0.036, 0, 0.014)*k,
			base.lerp(tip, 0.38) + Vector3(s*0.025, 0, 0.014)*k,
			base.lerp(tip, 0.89) + Vector3(s*0.022, 0, 0.010)*k], 0.0035*k, 6)
	body.attach(shin, plate.node())


func _visor(a: Athlete, tint: Color) -> void:
	var eye := (a.gp[20] as Vector3) - (a.gp[4] as Vector3)
	var scale := absf(eye.x) / 0.032
	var b := Build.new()
	var top: Array = []
	var rim: Array = []
	for j in 19:
		var u := (j-9)/9.0
		var low := Vector3(u*0.083, -0.028 + 0.018*exp(-u*u*19.0), 0.033-u*u*0.061)
		var high := Vector3(u*0.086, 0.036-u*u*0.004, 0.031-u*u*0.058)
		top.append(high)
		rim.append(low)
		if j:
			b.color(Color("#159eb3").lerp(Color("#181f42"),absf(u)),0.08).mat("metal_escovado")
			b.quad(rim[j-1],top[j-1],high,low)
			b.quad(low,high,top[j-1],rim[j-1])
	b.color(RUBBER).tube(top,0.005,7)
	b.tube(rim,0.0055,7)
	for side: float in [-1.0,1.0]:
		var edge := 0 if side < 0 else 18
		b.tube([rim[edge],top[edge]],0.006,7)
		b.color(RUBBER).beam(Vector3(side*0.084,0.004,-0.025),Vector3(side*0.098,0.031,-0.138),0.009,0.035)
		b.color(tint).beam(Vector3(side*0.087,0.004,-0.026),Vector3(side*0.101,0.031,-0.138),0.005,0.011)
	a.attach(4,b.node(),Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),Vector3(0,eye.y,eye.z)))


func _shape(b: Build, tint: Color, accent: Color) -> void:
	# Espátula progressiva, linha de cotas estreita sob a bota e lâmina de aço.
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var down := Vector3.DOWN*0.018
	for i in 49:
		var u := float(i-24)/24.0
		var tip := maxf(0, absf(u)-0.79)/0.21
		var w := (0.126 if board else 0.038) + 0.019*u*u - 0.026*pow(tip,4.0)
		var rise := tip*tip*(0.066 if u > 0 or board else 0.026)
		var z := u*(0.815 if board else 0.829)
		var left := Vector3(-w,0.021+rise,z)
		var right := Vector3(w,0.021+rise,z)
		if i:
			b.color(tint if i%22 < 16 else (accent if i%22 < 19 else RUBBER),0.36)
			b.quad(prev_l,prev_r,right,left)
			b.color(RUBBER).quad(prev_l+down,left+down,right+down,prev_r+down)
			b.color("#71808b",0.26).mat("metal_escovado")
			b.quad(prev_l,left,left+down,prev_l+down)
			b.quad(prev_r,prev_r+down,right+down,right)
		if i == 0 or i == 48:
			b.color(RUBBER).quad(left,right,right+down,left+down)
			b.quad(left,left+down,right+down,right)
		prev_l = left
		prev_r = right


func _binding(b: Build, accent: Color) -> void:
	b.color(RUBBER,0.67).rbox(Vector3(0,0.011,0.065),Vector3(0.135,0.032,0.324),0.014)
	b.color("#30394b",0.43).rbox(Vector3(0,0.064,0.057),Vector3(0.127,0.105,0.307),0.037)
	b.color("#242e40",0.55).lathe(Vector3.ZERO,[[0.061,0.065],[0.077,0.16],[0.076,0.225],[0.069,0.247]],16,Vector3(1,1,1.13))
	for j in 3:
		b.color(accent if j == 2 else RUBBER).lathe(Vector3.ZERO,[[0.078,0.126+j*0.04],[0.079,0.144+j*0.04]],14,Vector3(1,1,1.16))
		b.color("#b6bac0",0.25).rbox(Vector3(0.018,0.136+j*0.04,0.092),Vector3(0.04,0.019,0.014),0.003)
	b.color(accent).tube([Vector3(-0.062,0.035,0.133),Vector3(-0.055,0.101,0.125),Vector3(0.055,0.101,0.125),Vector3(0.062,0.035,0.133)],0.012,8)


## A troca de borda começa nos tornozelos. A inclinação do corpo
## acompanha a força lateral já filtrada pelo movimento do atleta.
static func ski_roll(u: Rider, side: float) -> float:
	var turn := 0.24 * u.edge + 0.16 * u.lean
	var load := clampf(side * turn * 2.5,-1.0,1.0)
	var grip := 1.0 - 0.61 * smoothstep(0.05,0.70,u.slip)
	var platform := clampf(u.pressure,0.65,1.30)
	return turn * grip * (1.0 + 0.14 * load * platform) * (1.0 - 0.38 * u.brake)


func stance(r: Dictionary, u: Rider) -> void:
	for j in ski.size():
		var side := 0.0 if board else (1.0 if j == 0 else -1.0)
		var roll := u.lean * 0.34 if board else ski_roll(u,side)
		var angle := Basis(Vector3.UP,-side*u.brake*0.14)
		var origin := Vector3(side*(0.165+0.049*u.brake)*k,absf(sin(roll))*(0.127 if board else 0.045), side*u.lean*0.06)
		ski[j].transform = Transform3D(angle * Basis(Vector3.BACK,roll),origin)
	for j in 2:
		var f := "fl" if j == 0 else "fr"
		var xf := ski[0 if board else j].transform * boot[j]
		r[f] = xf.origin + xf.basis.y * ((body.gp[Athlete.Bn.PE_E] as Vector3).y + 0.018)
		r[f+"f"] = xf.basis.z
		var knee := 0.12 if j == 0 else -0.12
		if not board:
			knee += xf.basis.y.x * 0.88
		r[f+"p"] = xf.basis.z + Vector3(knee, 0, 0.23)
		# A orientação solicitada pela IK é a da sola, em direção à fixação.
		r[f+"n"] = -xf.basis.y


func update(u: Rider, dt: float) -> void:
	for j in sticks.size():
		var hand := body.to_local(body.palm(j))
		var reach := 1.153*k
		var plant := clampf(hand.y/reach-0.018,0.38,0.998)
		var side := 1.0 if j == 0 else -1.0
		var y := minf(plant, 0.91 - u.tuck*0.62 - side*u.lean*0.13)
		var direction := Vector3(side*0.095,-y,-sqrt(1.0-y*y)).normalized()
		sticks[j].transform = Transform3D(Basis(Quaternion(Vector3.DOWN,direction)).scaled(Vector3.ONE*k), hand)
	if u.s < last_s:
		tracks.visible_instance_count = 0
		last_s = -1.0
		track = 0
	if u.speed < 1.0:
		return
	spray_time -= dt
	var load := clampf(maxf(u.grip_ratio,maxf(u.brake,u.slip)) * u.pressure + 0.35 * u.powder,0.0,1.0)
	if spray_time <= 0 and load > 0.42:
		spray_time = 0.23 - 0.1 * load
		var dir := -signf(u.lean)
		spray.amount_ratio = clampf(0.20 + 0.45 * load + 0.35 * u.powder, 0.0, 1.0)
		Fx.at(spray,body.global_position+Vector3(dir*0.14,0.065,0.12),Vector3(dir*1.7,1.35,0.73).normalized())
	if u.s - last_s >= 0.35:
		var contact := u.course.point(u.s, u.lane+u.x, 0.016)
		# Na descida a 20 Hz o esqui pode cruzar mais de 1,4 m entre
		# amostras. Aceitar o passo físico sem ligar reposições distantes.
		if last_s >= 0.0 and u.s - last_s < maxf(1.4, u.speed * dt * 1.2 + 0.40):
			var forward := (contact-prior).normalized()
			var right := forward.cross(Vector3.UP).normalized()
			var basis := Basis(right,right.cross(forward),-forward)
			var size := Vector3(1.0 + 0.19 * load,1,contact.distance_to(prior)+0.012)
			tracks.set_instance_color(track%TRACK_COUNT,Color(0.68,0.78,0.89,0.24 + 0.35 * load + 0.12 * u.powder).srgb_to_linear())
			tracks.set_instance_transform(track%TRACK_COUNT,Transform3D(basis.scaled_local(size),contact.lerp(prior,0.5)))
			track += 1
			tracks.visible_instance_count = mini(track,TRACK_COUNT)
		prior = contact
		last_s = u.s


func _tracks(w: Node3D) -> void:
	tracks = MultiMesh.new()
	tracks.transform_format = MultiMesh.TRANSFORM_3D
	tracks.use_colors = true
	var mark := Build.new()
	mark.color(Color.WHITE,1.0)
	if board:
		mark.box(Vector3.ZERO,Vector3(0.104,0.003,1),Basis.IDENTITY,0)
	else:
		for side: float in [-1.0,1.0]:
			mark.box(Vector3(side*0.165*k,0,0),Vector3(0.028,0.003,1),Basis.IDENTITY,0)
	tracks.mesh = mark.mesh()
	tracks.instance_count = TRACK_COUNT
	tracks.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = tracks
	var snow := StandardMaterial3D.new()
	snow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	snow.vertex_color_use_as_albedo = true
	snow.roughness = 0.74
	node.material_override = snow
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(node)
