extends SceneTree
## Cobre a composição em ambos os sexos, a normalização da câmera,
## a localização do impulso e a avaliação sem memória temporal.
const Build := preload("res://scripts/ui/fight2d/athlete_build.gd")
const Tissue := preload("res://scripts/ui/fight2d/tissue_response.gd")
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const TYPES := ["seco","atletico","forte","pesado","longilineo","compacto"]
var checks := 0
var errors := 0


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(msg)


func _types(r: Rig2D) -> void:
	var keep := r.face
	r.face = keep.duplicate(true)
	var scale := .8 if r.fem else 1.
	var h := 165. if r.fem else 181.
	for line: Array in [["seco",0.,-.5,.62,.07], ["atletico",0.,0.,.47,.16],
			["forte",0.,1.8,.97,.15], ["pesado",0.,9.,.44,.38],
			["longilineo",15.,-3.,.55,.16], ["compacto",-15.,3.,.46,.16]]:
		var cm: float = h + line[1]
		r.face.stature_cm = cm
		r.face.weight_kg = ((22.5 if r.fem else 25.) + line[2]) * pow(cm*.01,2.)
		r.face.muscle = line[3]*scale
		r.face.body_fat = line[4] + (.026 if r.fem else 0.)
		var b := Build.profile(r)
		var best := 0.
		var total := 0.
		for k: String in TYPES:
			total += float(b[k])
			best = maxf(best, b[k])
		_check(is_equal_approx(total,1.) and best == b[line[0]], "Tipo " + line[0] + " " + r.division_id)
		_check(is_equal_approx(b.relief.dot(Vector3.ONE), 1.),"Mistura de relevos")
		if line[0] == "pesado":
			# Só o peso-pesado entra na jaula com a gordura toda; abaixo dele a variação cai pela metade.
			_check(b.core < .05 and b.cut < .25, "Abdome ainda definido com gordura alta")
		if line[0] == "seco":
			_check(b.core > .75 and b.cut > .55, "Definição do abdome seco")
	r.face = keep


func _contour(r: Rig2D, d: HumanData) -> void:
	var keep := r.face
	r.face = keep.duplicate(true)
	r.face.anatomy = r.face.get("anatomy", {})
	var thin := d.pos.duplicate()
	var broad := d.pos.duplicate()
	r.face.anatomy.lats = .83
	r.face.anatomy.quads = .83
	HumanShape.sculpt(r,d,thin)
	r.face.anatomy.lats = 1.17
	r.face.anatomy.quads = 1.17
	HumanShape.sculpt(r,d,broad)
	r.face = keep
	var back := 0.
	var leg := 0.
	var head := 0.
	for i in d.pos.size():
		var delta := thin[i].distance_to(broad[i])
		if d.pos[i].y > 6.4:
			head = maxf(head, delta)
		elif d.pos[i].y > 2.:
			back = maxf(back, delta)
		elif d.pos[i].y < -.2:
			leg = maxf(leg, delta)
	_check(back > .005 and back < .22, "Dorsal sem resposta ou deformado " + r.division_id)
	_check(leg > .005 and leg < .22, "Coxa sem resposta ou deformada " + r.division_id)
	_check(head == 0., "Porte alterou a identidade do rosto")


func _reaction(body: Human3D, r: Rig2D) -> void:
	Studio._stand(body, r)
	var middle := body.at(Human3D.B_HEAD, (body.rest_pos[Human3D.B_EYE] as Vector3).lerp(body.rest_pos[Human3D.B_EYE+1], .5))
	body.settle(Vector3.INF, middle)
	var left := body.skel.get_bone_pose_rotation(Human3D.B_EYE)
	var right := body.skel.get_bone_pose_rotation(Human3D.B_EYE+1)
	_check(left.angle_to(right) < .35, "Olhos cruzados de perto")
	body.mood(1.,.0,.0,.0,.0,.0)
	_check(body.eye_mat.get_shader_parameter("lids") == Vector2.ONE, "Piscar não chegou ao globo ocular")
	var old := r.sheen
	for wet: float in [0.,.75,0.]:
		r.sheen = wet
		body.damage([],0)
		_check(body.cloth_mat.get_shader_parameter("sweat") == wet, "Umidade da roupa")
		_check(body.glove_mat.get_shader_parameter("sweat") == wet, "Umidade da luva")
	r.sheen = old


func _camera(w: GameWorld, div: String) -> void:
	var f := FighterGenerator.make(w,div,72.,29,false,"BRA")
	var saved := f.to_dict().duplicate(true)
	var state := w.rng.state
	var r := Rig2D.from_fighter(w,f,1.)
	if div in ["F57","M77"]:
		_types(r)
	var d := HumanData.get_one()
	var height := r.height_k
	r.height_k = 1.
	var holder := Node3D.new()
	var preview := Human3D.make(r,holder)
	r.height_k = height
	var live := Human3D.make(r,holder)
	if div in ["M77","F57"]:
		_contour(r,d)
		_reaction(live,r)
	var kg := HumanFrame.kilos(r,d,live.shape_pos,live.H)
	_check(absf(kg/r.face.weight_kg-1.) < .08, "Volume após abrir a prévia " + div)
	var deviation := 0.
	for id: int in d.tris.body:
		var v := d.rpos[id]
		deviation = maxf(deviation, (preview.shape_pos[v]*height).distance_to(live.shape_pos[v]))
	_check(deviation < .00001, "Câmera alterou a forma " + div)
	_check(live.surface.get_shader_parameter("profiles").get_width() == 512, "Atlas compacto")
	_check(live.surface.get_shader_parameter("relief_weights").is_equal_approx(Build.profile(r).relief), "Mistura não aplicada")
	var hit := {"kind":"hit","side":0,"z":"body","t":.012,"pw":.9,"local":Vector2(.49,.13)}
	var pressure := live._press_point([hit],0)
	_check(pressure.w > .0 and pressure.x > 1., "Compressão no alvo")
	_check(live._press_point([hit],1) == Vector4.ZERO and live._wave == Vector4.ZERO, "Contaminação do rival")
	_check(live._press_point([hit],0) == pressure, "Reprise de impacto")
	_check(live._press_point([],0) == Vector4.ZERO and live._wave == Vector4.ZERO,"Resíduo")
	_check(saved == f.to_dict() and state == w.rng.state, "Alterou a ficha ou o sorteio " + div)
	holder.free()


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 21
	for div: String in ["M77","F57","M120","M61","F52","F66","M93","M57"]:
		_camera(w,div)
	for zone: String in ["body","leg","calf"]:
		var soft := Tissue.pulse(zone,0.,1.,1.,.45)
		var firm := Tissue.pulse(zone,0.,1.,0.,.88)
		_check(soft.x > firm.x and soft.y < firm.y, "Distribuição " + zone)
		_check(Tissue.pulse(zone,.08,1.,1.,.45).x < 0., "Retorno " + zone)
		_check(Tissue.pulse(zone,.18,1.,1.,.45) == Vector4.ZERO,"Repouso " + zone)
		for hz in [30,60,120]:
			for i in range(ceil(.18*hz)):
				var pulse := Tissue.pulse(zone,float(i)/hz,1.37,1.,.45)
				_check(pulse.is_finite() and absf(pulse.x) < .21 and absf(pulse.z) < .10,"Pico " + zone)
	print("Corpos 3D · %d verificações · %d falhas" % [checks, errors])
	quit(int(errors > 0))
