extends SceneTree
## godot --headless --path . --script res://tools/tecido_dinamico_probe.gd
## A mesma pose com deslocamento relativo, pernas alternadas e cortes distintos.
const Drape := Rig2D.DrapeMotion
var _checks := 0
var _errors := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		if _errors < 8:
			push_error(label)


func _rig(cut: String, cloth := 1) -> Rig2D:
	var r := Rig2D.new()
	r.kit_cut = cut
	r.kit_fabric = cloth
	return r


## Coxa próxima rente ao piso e a outra levantada. Verificar se a
## inversão do arrasto acompanha a lona até sob uma câmera espelhada.
func _drag(hz: int, cut: String, travel: float, facing: float) -> Vector2:
	var dt := 1.0 / hz
	var r := _rig(cut)
	r.dir = facing
	for i in 2 * hz:
		r.pose = {"nl_h":90., "fl_h":130., "sit":1.}
		r.px = i * dt * travel * facing
		r.secondary(dt)
	var p := r.pose
	var grounded := Drape.strips(p, "nl")
	var lifted := Drape.strips(p, "fl")
	_check(grounded.y < grounded.x and lifted.y > 0., "Contato no painel incorreto")
	var slip := Vector2(p.front_slip_nl, p.back_slip_nl)
	_check(slip.y * travel < 0. and absf(slip.y) > 2. * absf(slip.x), "Atrito na barra")
	_check(grounded == Drape.strips(Rig2D.swap_sides(p), "fl"), "Contato perdido na outra câmera")
	return slip


## Com quadril e tronco imóveis, só a flexão de um joelho pode puxar
## o cós. A outra costura reage pelo tecido que liga as duas pernas.
func _bend(hz: int, cut: String, near: bool) -> Vector3:
	var dt := 1.0 / hz
	var r := _rig(cut)
	for i in 2 * hz:
		r.pose = {"nl_h":0., "fl_h":0., "nl_k":119. if near else 0., "fl_k":0. if near else 119.}
		r.secondary(dt)
	var held := r.pose.duplicate()
	var bias := Vector3(held.seam_nl, held.seam_fl, held.band_lag)
	_check(bias.x * bias.y < 0. and bias.z > 0., "Tração assimétrica nas costuras")
	r.pose = {"nl_h":0., "fl_h":0.}
	r.secondary(dt)
	_check(r.pose.band_lag > 0.36 * bias.z, "Soltou o cós sem inércia")
	for i in 2 * hz:
		r.secondary(dt)
	_check(absf(r.pose.band_lag) < .0001 and absf(r.pose.seam_fl) < .0001, "Cós preso em repouso")
	var mid := Rig2D.blend(held, r.pose, .5)
	_check(is_equal_approx(mid.band_lag, (held.band_lag + r.pose.band_lag) * .5), "Reprise do elástico")
	return bias


func _landing(cut: String, cloth: int) -> void:
	var r := _rig(cut, cloth)
	r.sheen = .94
	for tick in 96:
		var t := tick / 60.
		var seat := smoothstep(.1,.36,t) * (1. - smoothstep(.58,.78,t))
		r.pose = {"nl_h":90.*seat, "fl_h":100.*seat, "sit":seat, "tw":36.*seat}
		if tick == 20:
			r.secondary_impact(1.4,"mat")
		r.secondary(1./60.)
		var a := Drape.strips(r.pose,"nl")
		var b := Drape.panel(r.pose,"nl")
		_check(a.is_finite() and b.is_finite() and absf(r.pose.band_lag) <= .0621, "Estado inválido em " + cut)
		if tick == 95:
			_check(absf(r.pose.band_lag) < .001 and a.length() < .002, "A roupa não assentou em " + cut)


func _initialize() -> void:
	# O tecido passo a passo é do nível alto: no médio ele anda a 30 por segundo (GraphicsOptions, "pano").
	AppSettings.fight_quality = 3
	var reference := _drag(120,"board",2.,1.)
	for hz: int in [30,60,120]:
		var forward := _drag(hz,"board",2.,1.)
		var reverse := _drag(hz,"board",-2.,-1.)
		var tight := _drag(hz,"vale",2.,1.)
		_check(forward.distance_to(reference) < .002 and (forward + reverse).length() < .004, "Arrasto dependente da cadência ou do sentido")
		_check(absf(forward.y) > .035 and absf(forward.y) > 3.*absf(tight.y), "Bermuda e compressão com a mesma folga")
		var right := _bend(hz,"board",true)
		var left := _bend(hz,"board",false)
		var fitted := _bend(hz,"vale",true)
		_check(right.distance_to(Vector3(left.y,left.x,left.z)) < .0004, "Assimetria na troca das pernas")
		_check(right.z > .019 and right.z > 4.*fitted.z, "Calção solto sem tração no cós")
		print("%d Hz · deslizamento livre e apoiado %s U · compressão %s U · costuras e cós %s" % [hz,forward,tight,right])
	for cut: String in Wardrobe.CUT_IDS:
		for cloth in Wardrobe.FABRICS.size():
			_landing(cut, cloth)
	print("Tecido dinâmico · %d cortes · %d materiais · %d verificações · %d falhas" % [Wardrobe.CUT_IDS.size(), Wardrobe.FABRICS.size(), _checks, _errors])
	quit(int(_errors > 0))
