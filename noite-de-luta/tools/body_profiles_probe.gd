extends SceneTree
## Cobre a composição em ambos os sexos, a normalização da câmera,
## a localização do impulso e a avaliação sem memória temporal.
const Build := preload("res://scripts/ui/fight2d/athlete_build.gd")
const Tissue := preload("res://scripts/ui/fight2d/tissue_response.gd")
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
