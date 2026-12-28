class_name SeatExit
extends RefCounted
## Sair de um assento ou da cama. Da cama, o corpo primeiro senta na beirada. o corpo levanta onde estava sentado e dá os passos que faltam até o ponto
## em que a rotina (ou o controle do jogador) continua. Quem usa copia `pos` e `yaw` a cada quadro
## até `step` devolver verdadeiro.

const PACE := 1.35            # m/s nos passos até o ponto de saída
const MAX_GAP := 1.8          # mais longe que isto não é o mesmo assento

var pos: Vector3
var yaw: float
var to: Vector3
var _anim: HumanAnimator
var _t := 0.0
var _up := false
var _from: Vector3
var _bed := false             # ainda virando para a beirada
var _turn := 0.0
var _edge: Vector3
var _edge_yaw := 0.0
var _from_yaw := 0.0


static func fits(from: Vector3, target: Vector3) -> bool:
	return absf(from.y - target.y) < 0.35 and Vector2(from.x - target.x, from.z - target.z).length() < MAX_GAP


## `target` igual ao lugar do assento quer dizer "sai para onde ficar de pé".
func _init(anim: HumanAnimator, from: Vector3, from_yaw: float, target: Vector3) -> void:
	_anim = anim
	pos = from
	_from = from
	yaw = from_yaw
	_from_yaw = from_yaw
	to = target
	if Vector2(from.x - target.x, from.z - target.z).length() < 0.15:
		to = from + _forward(INF)
	anim.speed = 0.0
	if anim.pose in HumanAnimator.BEDS:
		_bed = true
		var side := Vector3(to.x - from.x, 0, to.z - from.z)
		_edge_yaw = atan2(side.x, side.z)
		_edge = from + side.normalized() * maxf(side.length() - 0.42, 0.0)
		_edge.y = to.y
		anim.seat_h = anim.lie_h
		anim.set_pose("sentar_na_cama")
	else:
		anim.set_pose("levantar_assento", 0.2)


func _forward(time: float) -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw)) * _anim.seat_exit_offset(time)


## Quanto a saída inteira leva, em segundos.
func length() -> float:
	return (HumanAnimator.pose_length("sentar_na_cama") if _bed else 0.0) + HumanAnimator.pose_length("levantar_assento") + pos.distance_to(to) / PACE + 0.3


func step(delta: float) -> bool:
	if _bed:
		_turn += delta
		var k := smoothstep(0.0, 1.0, _turn / HumanAnimator.pose_length("sentar_na_cama"))
		pos = _from.lerp(_edge, k)
		yaw = lerp_angle(_from_yaw, _edge_yaw, k)
		if k >= 1.0:
			_bed = false
			_from = _edge
			_anim.set_pose("levantar_assento", 0.2)
		return false
	_t += delta
	if not _up:
		pos = _from + _forward(_t)
		if _t < HumanAnimator.pose_length("levantar_assento"):
			return false
		_up = true
		pos.y = to.y
		_anim.set_pose("em_pe", 0.25)
	var gap := Vector3(to.x - pos.x, 0, to.z - pos.z)
	if gap.length() < 0.06:
		_anim.speed = 0.0
		return true
	_anim.set_pose("andar", 0.25)
	_anim.speed = PACE
	yaw = lerp_angle(yaw, atan2(gap.x, gap.z), clampf(delta * 10.0, 0.0, 1.0))
	pos = pos.move_toward(Vector3(to.x, pos.y, to.z), PACE * delta)
	return false
