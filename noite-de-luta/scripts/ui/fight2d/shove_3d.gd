extends RefCounted
## O empurrão que separa a dupla: as duas mãos no peito do outro, o quadril atrás delas, e quem recebe abre o peito, joga a
## cabeça para a frente e procura a base. O quanto os dois se afastam é do palco; aqui se vê de onde veio a força.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Reel := preload("res://scripts/ui/fight2d/reel_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
## Segundos: as mãos chegam ao peito, os braços estendem, a guarda volta.
const SET := 0.11
const OUT := 0.25
const DONE := 0.58

static var _still: Reel.Body = Reel.Body.new()
var _act := -1
var _who := -1
var _force := 0.0
var _t := 9.0
var _clock := -1.0
## Onde as mãos tocaram: depois disso elas seguem em linha reta, e não atrás de quem já se foi.
var _spot := Vector3.ZERO


func clear() -> void:
	_who = -1
	_t = 9.0


func busy() -> bool:
	return _who >= 0 and _t < DONE


## Uma vez por quadro, com o relógio da luta.
func tick(brain: FightStage2D, dt: float) -> void:
	_t += clampf(brain._time - _clock, 0.0, dt) if _clock >= 0.0 and brain._time >= _clock else dt
	_clock = brain._time
	if String(brain._act.get("type", "")) != "solta" or _act == brain._act_n:
		return
	_act = brain._act_n
	var b: Dictionary = brain._act.b
	if not pushes(b):
		return
	_who = clampi(int(brain._act.side), 0, 1)
	_force = clampf(float(b.get("force", 0.50)), 0.25, 1.0)
	_t = 0.0
	_spot = Vector3.ZERO


## Quem sai da pegada empurrando. O giro sai pelo lado, e o árbitro separa com as próprias mãos.
static func pushes(b: Dictionary) -> bool:
	return bool(b.get("push", false)) or String(b.get("exit", "")) == "quadro" and not bool(b.get("referee", false))


## A pose do atleta `i` por cima de `out` (vazio na guarda) ou de `goal`.
func over(i: int, r: Rig2D, out: Dictionary, goal: PackedVector3Array, line: Array, foe: PackedVector3Array, u: float) -> Dictionary:
	if not busy() or foe.is_empty():
		return out
	var g: PackedVector3Array = out.points if out.has("points") else goal
	var ups: Array = out.spine if out.has("spine") else line
	var way := (foe[HIP] - g[HIP]) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 * u else Vector3(r.dir, 0, 0)
	var left := Vector3.UP.cross(way)
	var p := g.duplicate()
	var axis := Vector3.UP.cross(way)
	var tilt := 0.0
	var nod := 0.0
	if i == _who:
		var drive := smoothstep(0.02, OUT, _t) * (1.0 - smoothstep(OUT + 0.06, DONE, _t))
		tilt = 0.30 * drive * (0.6 + 0.4 * _force)
		p[HIP] += (way * 0.34 - Vector3.UP * 0.14) * drive * u
	else:
		# O peito vai primeiro; a cabeça e os braços ficam, e chegam depois.
		var hit := smoothstep(SET - 0.02, SET + 0.10, _t) * (1.0 - smoothstep(SET + 0.16, DONE, _t))
		# `way` aponta para quem empurrou: tombar para trás é o giro contrário ao de se inclinar para ele.
		axis = -axis
		tilt = 0.36 * hit * _force
		nod = 0.34 * _force * smoothstep(SET - 0.02, SET + 0.05, _t) * (1.0 - smoothstep(SET + 0.08, SET + 0.26, _t))
		p[HIP] += (-way * 0.30 - Vector3.UP * 0.20) * hit * _force * u
	var trunk := Quaternion(axis, tilt)
	p[NECK] = p[HIP] + trunk * (g[NECK] - g[HIP])
	p[HEAD] = p[NECK] + Quaternion(Vector3.UP.cross(way), nod) * (Quaternion.IDENTITY.slerp(trunk, 0.5) * (g[HEAD] - g[NECK]))
	for s in 2:
		p[HP + s] = p[HIP] + Quaternion.IDENTITY.slerp(trunk, 0.35) * (g[HP + s] - g[HIP])
		p[SH + s] = p[NECK] + trunk * (g[SH + s] - g[NECK])
	Reel._legs(_still, r, p, g, u, Vector2(-1, 0))
	var chest := foe[NECK].lerp(foe[HIP], 0.24) - way * 0.58 * u
	if i == _who:
		# Enquanto os braços estendem a mão vai com o peito dele.
		if _t <= OUT or _spot == Vector3.ZERO:
			_spot = chest
	for s in 2:
		var aside := left * (-1.0 if s == 0 else 1.0)
		var hand := p[NECK] + trunk * (g[WR + s] - g[NECK])
		var guide := trunk * (g[EL + s] - (g[SH + s] + g[WR + s]) * 0.5)
		if i == _who:
			var on := smoothstep(0.0, SET, _t) * (1.0 - smoothstep(OUT + 0.04, DONE - 0.06, _t))
			hand = hand.lerp(_spot + aside * 0.34 * u, on)
			guide = guide.lerp((Vector3.DOWN * 0.6 + aside * 0.5) * u, on)
		else:
			# Os braços abrem com o tranco, um de cada lado, e voltam para a guarda.
			var fly := smoothstep(SET, SET + 0.12, _t) * (1.0 - smoothstep(SET + 0.18, DONE, _t)) * _force
			hand += (way * 0.35 + aside * 0.45 - Vector3.UP * 0.35) * fly * u
		var arm := Motion.solve(p[SH + s], p[SH + s] + trunk * (g[EL + s] - g[SH + s]), hand, guide, g[SH + s].distance_to(g[EL + s]), g[EL + s].distance_to(g[WR + s]), 0.1, 0.985)
		p[EL + s] = arm[0]
		p[WR + s] = arm[1]
	var given := out.duplicate()
	given.points = p
	given.spine = [Quaternion.IDENTITY.slerp(trunk, 0.35) * (ups[0] as Vector3), trunk * (ups[1] as Vector3)]
	if not out.has("points"):
		given.merge({"roll": 0.0, "gaze": Vector3.ZERO, "palms": Vector3.ZERO, "w": 0.0, "air": float(line[2])}, true)
	return given
