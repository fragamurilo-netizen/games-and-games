class_name PickUp
extends RefCounted
## O jogador pega um objeto: chega perto, abaixa (ou estende a mão, se estiver em cima de algo) e
## o objeto só sai do lugar quando as mãos chegam nele.

const B = preload("res://scripts/actors/human_builder.gd")
const LOW := {"grab": 0.47, "end": 1.2}
const HIGH := {"grab": 0.38, "end": 0.8}
const PACE := 1.7

var prop: PhysProp
var _pl: Player
var _low := true
var _walk := 0.0
var _t := -1.0                # tempo desde que começou a abaixar; negativo = ainda chegando
var _from: Transform3D


func _init(player: Player, object: PhysProp) -> void:
	_pl = player
	prop = object
	_from = object.global_transform
	_low = object.global_position.y - player.global_position.y < 0.45


func step(delta: float) -> bool:
	if not is_instance_valid(prop):
		return true
	var d := _from.origin - _pl.global_position
	d.y = 0.0
	if d.length() > 0.05 and not _grabbed():
		_pl.rotation.y = lerp_angle(_pl.rotation.y, atan2(d.x, d.z), clampf(delta * 12.0, 0.0, 1.0))
	_pl.velocity = Vector3(0, -2.0, 0)
	if _t < 0.0:
		_walk += delta
		if d.length() > 0.42 + prop.size.z * 0.5 and _walk < 0.8:
			_pl.velocity += d.normalized() * PACE
			_pl.anim.set_pose("andar", 0.2)
			_pl.anim.speed = PACE
		else:
			_t = 0.0
			_pl.anim.speed = 0.0
			_pl.anim.set_pose("pegar_chao" if _low else "em_pe", 0.2)
			if not _low:
				_pl.anim.play_action("apanhar")
	else:
		_t += delta
	_pl.move_and_slide()
	return _t >= float((LOW if _low else HIGH)["end"])


func _grabbed() -> bool:
	return _t >= float((LOW if _low else HIGH)["grab"])


## Onde o objeto fica agora. `hold` é o lugar dele depois, nas mãos de quem anda.
func place(hold: Transform3D) -> Transform3D:
	if not _grabbed():
		return _from
	var times := LOW if _low else HIGH
	var sk := _pl.anim.sk
	var hands := sk.global_transform * ((sk.get_bone_global_pose(B.MAO_E).origin + sk.get_bone_global_pose(B.MAO_D).origin) * 0.5)
	var at := hands + _pl.global_transform.basis.z * prop.size.z * 0.35 - Vector3(0, prop.size.y * 0.5, 0)
	at.y = maxf(at.y, _from.origin.y)
	var xf := Transform3D(hold.basis, at)
	xf = _from.interpolate_with(xf, smoothstep(0.0, 0.16, _t - float(times["grab"])))
	return xf.interpolate_with(hold, smoothstep(float(times["end"]) - 0.4, float(times["end"]), _t))
