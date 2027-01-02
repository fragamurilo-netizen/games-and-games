extends SceneTree
## godot --headless --path . --script res://tools/corpos_diversos_probe.gd
## Compara a malha vestida do mesmo atleta ao trocar de físico e reabrir
## a ficha. Altura, peso, envergadura e atributos de luta são fixos.
var _checks := 0
var _errors := 0
var _worst := 0.0
var _total := 0.0
var _samples := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		if _errors < 20:
			printerr(label)


func _read(w: GameWorld, f: Fighter, kind: int) -> Dictionary:
	f.look["physique"] = kind
	var fighter := Fighter.from_dict(f.to_dict())
	var kept := fighter.to_dict().duplicate(true)
	var before := w.rng.state
	var r := Rig2D.from_fighter(w,fighter,1.)
	var group := Node3D.new()
	var body := Human3D.make(r,group)
	var d := HumanData.get_one()
	var label := "%s %s" % [f.division,AthleteAnatomy.PHYSIQUES[kind]]
	var got := HumanFrame.read(r,d,body.shape_pos,body.shape_joints,body.H)
	var kg := HumanFrame.kilos(r,d,body.shape_pos,body.H)
	var mass := absf(kg/float(r.face.weight_kg)-1.)
	_worst = maxf(_worst,mass)
	_total += mass
	_samples += 1
	_check(mass < .09,"%s · erro de massa %.2f%%" % [label,100.*mass])
	_check(got.forearm < got.arm and got.calf < got.thigh, label + " · diâmetros")
	_check(body.cloth_mesh.mesh.get_surface_count()>0,label + " · uniforme")
	var finite := true
	for v: Vector3 in body.shape_pos:
		if not v.is_finite():
			finite = false
			break
	_check(finite,label + " · coordenadas")
	var measure := AthleteAnatomy.measure(r.face,f.height_cm,f.reach_cm)
	var reach := (float(measure.socket_span)+2.*(r.upper_arm+r.forearm+float(measure.hand)))*float(measure.unit_cm)
	_check(absf(reach - f.reach_cm) < .1,label + " · alcance")
	var stature := (r.thigh_length+r.shin_length+r.torso_length+float(AthleteAnatomy.CROWN[1 if r.fem else 0]))*r.height_k*AthleteAnatomy.CM
	_check(absf(stature-f.height_cm) < .01,label + " · altura")
	_check(kept == fighter.to_dict() and w.rng.state == before,label + " · ficha ou sorteio alterado")
	got["leg"] = (r.thigh_length+r.shin_length)*HumanFrame.centimeters(r)
	got["definition"] = AthleteAnatomy.definition(r.face)
	group.free()
	return got


func _compare(w: GameWorld, division: String) -> void:
	var f := FighterGenerator.make(w,division,74.,28,false,"BRA","boxe")
	var forms := []
	for kind in AthleteAnatomy.PHYSIQUES.size():
		var form := _read(w,f,kind)
		forms.append(form)
		if "--ver" in OS.get_cmdline_user_args():
			print(division," ",kind," · ombro %.1f · braço %.1f · cintura %.1f · coxa %.1f · perna %.1f" % [form.shoulder,form.arm,form.waist,form.thigh,form.leg])
	_check(forms[0] == _read(w,f,0),division+" · automático não voltou à forma original")
	_check(forms[1].leg > forms[2].leg + 3.,division+" · diferença no comprimento das pernas")
	_check(forms[2].neck > forms[1].neck * 1.08,division+" · pescoço")
	_check(forms[3].shoulder > forms[4].shoulder * 1.07,division+" · ombros")
	_check(forms[4].thigh > forms[3].thigh * 1.065,division+" · coxas")
	_check(forms[5].waist > forms[6].waist * 1.11,division+" · cintura")
	_check(forms[6].definition > forms[5].definition,division+" · definição")
	print("%s · mesma ficha · ombros %+.1f cm · coxa %+.1f cm · cintura %+.1f cm · perna %+.1f cm" % [division,forms[3].shoulder-forms[4].shoulder,forms[4].thigh-forms[3].thigh,forms[5].waist-forms[6].waist,forms[1].leg-forms[2].leg])


func _edits() -> void:
	var row := [10,10,5,5,5,10,0,-10,10,10]
	for look: Dictionary in [{"mc":row},{"an_torso":.2,"an_forearms":.1,"an_calf_height":.1,"an_waist":.35}]:
		look["physique"] = 3
		var fixed := FaceGen.features(245,1,28,look)
		var before := fixed.duplicate(true)
		AthleteAnatomy.apply_physique(fixed,look)
		_check(fixed == before,"Alterou corpo medido ou modelo editado")
	var manual := {"an_upper":-.64,"an_shoulders":-.5,"physique":3}
	var one := FaceGen.features(111,1,28,manual)
	var old: Dictionary = one.anatomy.duplicate()
	AthleteAnatomy.apply_physique(one,manual)
	_check(one.anatomy.shoulders == old.shoulders and one.anatomy.upper == old.upper,"Alterou um eixo manual")
	_check(one.anatomy.ribs != old.ribs,"Eixo livre não recebeu a forma")


## A mesma categoria, altura, envergadura, treino, peso e musculatura.
## Varia apenas a semente do desenho. A dispersão é medida depois de
## vestir a malha final, já na escala em centímetros da transmissão.
func _automatic(w: GameWorld, division: String) -> void:
	var f := FighterGenerator.make(w,division,74.,28,false,"BRA","boxe")
	var minimum := {"shoulder":.90,"chest":.55,"neck":.28,"waist":.65,"arm":.45,"thigh":1.1,"leg":1.2}
	var totals := {}
	var squares := {}
	var count := 18
	for i in count:
		f.look["semente"] = 125 + 6397*i
		var body := _read(w,f,0)
		for key: String in minimum:
			var v := float(body[key])
			totals[key] = float(totals.get(key,0.)) + v
			squares[key] = float(squares.get(key,0.)) + v*v
	var parts := PackedStringArray()
	for key: String in minimum:
		var mean := float(totals[key])/count
		var deviation := sqrt(maxf(.0,float(squares[key])/count - mean*mean))
		_check(deviation >= float(minimum[key]),division + " · sem variação em " + key)
		parts.append("%s %.2f" % [key,deviation])
	print("%s · %d sementes em automático · desvio em cm · %s" % [division,count,", ".join(parts)])


func _initialize() -> void:
	_edits()
	var w := GameWorld.new()
	w.rng.seed = 88
	for div: String in ["M77","F57","M120","F66"]:
		_compare(w,div)
	w.rng.seed = 88
	for div: String in ["M77","F57"]:
		_automatic(w,div)
	print("Físicos · %d malhas · massa média %.2f%% de erro · pior %.2f%% · %d verificações · %d falhas" % [_samples,_total/_samples*100.,_worst*100.,_checks,_errors])
	quit(int(_errors > 0))
