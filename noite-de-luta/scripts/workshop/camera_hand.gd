class_name CameraHand
extends RefCounted
## A câmera da Oficina numa luta aberta. A direção (fight_view_3d.gd) pergunta aqui quais planos pode usar e
## por quanto tempo; depois que ela escolhe o quadro, `shape` põe a lente. Sem câmera escolhida, tudo passa reto.

const REACH_MIN := 5.0
const NEUTRAL := Vector4(1.0, 0.0, 0.0, 0.0)

var look := {}
## A ordem dos cortes em pé e no chão.
var tour: Array
var ground: Array
var _base: Array
var _rev := -1
## A abertura que a direção pediu: ela continua dessa, sem a lente daqui.
var _fov := 0.0
var _lens := NEUTRAL
var _late := Vector3.ZERO
var _was := Vector3.INF
var _push := 0.0


func _init(rotation: Array) -> void:
	_base = rotation
	tour = rotation
	ground = CameraKit.GROUND


func refresh(league: Dictionary) -> void:
	if _rev == Workshop.rev:
		return
	_rev = Workshop.rev
	look = CameraKit.look(league)
	tour = CameraKit.tour(look, _base)
	ground = CameraKit.ground(look)


func allow(plan: String) -> bool:
	return look.is_empty() or plan in (look.planos as Array)


## O plano que a direção pediu no chão ou, se ele estiver fora da lista, o primeiro dela.
func mat(plan: String) -> String:
	return plan if look.is_empty() or plan in (look.chao as Array) else String(ground[0])


## Com a dupla colada, de trás do ombro um tapa o outro: entra a principal ou a primeira que sobrar.
func instead(now: String) -> String:
	for plan: String in ["aberto", "lateral"] + tour:
		if plan != now and plan != "ombro" and allow(plan):
			return plan
	return "aberto"


func hold(seconds: float) -> float:
	return seconds if look.is_empty() else seconds / float(look.ritmo)


## A câmera principal fica no tripé. Passando do meio da régua, ela também sai dele.
func sway(hand: float) -> float:
	return hand if look.is_empty() else hand * float(look.mao) + maxf(0.0, float(look.mao) - 1.0) * 0.45


func shake() -> float:
	return 1.0 if look.is_empty() else float(look.tremor)


## Antes de a direção trabalhar: a câmera volta a ter a abertura que ela deixou.
func give_back(cam: Camera3D) -> void:
	if _fov > 0.0:
		cam.fov = _fov
		_fov = 0.0


## Depois da direção: [de onde se filma, para onde se olha]. `part` é "j" jogando, "t" assistindo, "c" no chão e
## "" nos planos que não mudam (reprise, entrada, cerimônia).
func shape(cam: Camera3D, eye: Vector3, aim: Vector3, part: String, cut: bool, delta: float, punch: float) -> Array:
	var goal := NEUTRAL if part == "" or look.is_empty() else CameraKit.lens(look, part)
	_lens = goal if cut else _lens.lerp(goal, 1.0 - exp(-4.2 * delta))
	var calm := AppSettings.reduce_motion or part == "" or look.is_empty()
	var drag := 0.0 if calm else float(look.atraso)
	if cut or drag <= 0.0 or _was == Vector3.INF:
		_late = Vector3.ZERO
	else:
		_late = ((_late + _was - aim) * exp(-delta * lerpf(9.0, 1.6, drag))).limit_length(2.6)
	_was = aim
	_push = 0.0 if calm else lerpf(_push, punch * float(look.empurra), 1.0 - exp(-20.0 * delta))
	if _lens.is_equal_approx(NEUTRAL) and _late == Vector3.ZERO and _push < 0.001:
		return [eye, aim]
	_fov = cam.fov
	var got := CameraKit.place(_lens, eye, aim, cam.fov)
	cam.fov = float(got[1]) * (1.0 - 0.17 * _push)
	return [Vector3(got[0]) + _late, aim + _late]


## O horizonte torto entra por último, com a câmera já apontada.
func tip(cam: Camera3D, part: String) -> void:
	if part != "" and not look.is_empty() and float(look.inclina) != 0.0 and not AppSettings.reduce_motion:
		cam.rotate_object_local(Vector3.BACK, deg_to_rad(float(look.inclina)))
