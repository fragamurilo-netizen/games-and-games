class_name FestaLivre
extends RefCounted
## Depois de vencer, o atleta fica na mão de quem joga: corre pelo local, escolhe a comemoração em cada botão e os
## companheiros vão atrás. A transmissão acompanha. Sem comando nenhum, a festa segue sozinha como sempre.

const BOTOES := {"x": "joelhos", "y": "ceu", "b": "coracao", "l": "frio", "m": "soco"}
const DICA := "{dir} corre  ·  {x} joelhos  {y} para o céu  {b} coração  {l} braços cruzados  {m} soco no ar  ·  {a} segue"
## Até onde ele pode ir, em metros, conforme o lugar da prova. Fora da lista não há chão para correr.
const RAIO := {
	"team": 16.0, "rugby": 16.0, "flag": 14.0, "basket": 8.0, "volley": 4.6, "racket": 5.0, "fencing": 4.0, "fight": 1.9,
	"grapple": 3.2, "race_track": 9.0, "field_jump": 6.0, "field_throw": 3.0, "race_pace": 6.0, "archery": 3.0, "laser_run": 5.0,
	"lifting": 1.6, "routine": 3.0, "gym_geral": 3.0, "obstacle": 4.0, "pentathlon": 4.0, "baseball": 10.0, "cricket": 10.0, "golf": 5.0, "climb_speed": 3.0, "climb": 3.0,
}
const LIMITE := 22.0
const DURO := ["basket", "volley", "racket", "fencing", "fight", "lifting", "archery", "race_track", "race_pace", "laser_run", "obstacle", "climb", "climb_speed"]

var a: Athlete
var ativo := false
var t := 0.0                       # tempo desde que quem joga assumiu
var _sport: Sport
var _script := ""
var _base := Vector3.ZERO
var _v := Vector3.ZERO
var _yaw := 0.0
var _parou := 0.0                  # segundos sem comando
var _pose := ""
var _pt := 0.0
var _dur := 0.0
var _desliza := 0.0
var _cam := Vector3.ZERO           # de onde a câmera olha, no plano
var _p := Vector3.ZERO
var _m := Vector3.ZERO
var _atras: Array[Athlete] = []


## Vale para este vencedor? Só o atleta (ou o time) de quem joga, em pé e com chão em volta.
static func cabe(s: Sport, w: Athlete, lugar: int) -> bool:
	if w == null or lugar > 3 or Ctl.bot_on or not RAIO.has(str(s.ev.get("script", ""))) or str(s.ev.get("kit", "")) == "polo":
		return false
	if s is Duel:
		return (s as Duel).home.has(w) and lugar == 1
	return s.athlete_of(s.me) == w


func begin(s: Sport, w: Athlete) -> void:
	_sport = s
	a = w
	_script = str(s.ev.get("script", ""))


## Lê o comando. Verdadeiro enquanto o atleta está na mão de quem joga.
func step(cam: TvCam, dt: float) -> bool:
	if not is_instance_valid(a):
		return false
	var d := Ctl.dir
	var quer := ""
	for b: String in BOTOES:
		if Ctl.hit(b):
			quer = BOTOES[b]
	if not ativo:
		if d.length() < 0.4 and quer == "" or a.mode == 4 or a.fallen():
			return false
		_assume(cam)
	t += dt
	_parou = 0.0 if d.length() > 0.2 or quer != "" else _parou + dt
	if _pose != "":
		_pt += dt
		if _pt > 0.9 and (quer != "" or d.length() > 0.5) or _pt >= _dur:
			_pose = ""
			a.play("parado", {"blend": 0.25})
	var frente := Vector3(_m.x - _p.x, 0, _m.z - _p.z).normalized()
	var quero := (frente * d.y - Vector3.UP.cross(frente) * d.x) * (6.4 if Ctl.held("r") else 5.0)
	if _pose != "":
		quero = Vector3.ZERO
		if _pose == "joelhos":
			_desliza = maxf(0.0, _desliza - dt * 4.6)
			quero = Vector3(sin(_yaw), 0, cos(_yaw)) * _desliza
			_v = quero
	_v = _v.move_toward(quero, dt * 13.0)
	var p := a.global_position + _v * dt
	var fora := Vector3(p.x - _base.x, 0, p.z - _base.z)
	var raio: float = RAIO[_script]
	if fora.length() > raio:
		p = Vector3(_base.x, p.y, _base.z) + fora.normalized() * raio
	if _script in ["volley", "racket"]:
		# a rede fica no meio: ele não passa para o outro lado
		p.z = signf(_base.z if absf(_base.z) > 0.1 else 1.0) * maxf(absf(p.z), 1.1) if signf(p.z) == signf(_base.z) else signf(_base.z) * 1.1
	a.global_position = Vector3(p.x, _base.y, p.z)
	if _pose == "":
		var sp := _v.length()
		if sp > 0.4:
			_yaw = lerp_angle(_yaw, atan2(_v.x, _v.z), 1.0 - exp(-dt * 10.0))
			a.run_at(maxf(sp, 0.9))
			if sp > 3.4 and not a.reacting():
				a.emote_seq([["bracos", 1.8], ["torcida", 1.4]])
		elif a.clip != "parado" or a.mode != 0:
			a.play("parado", {"blend": 0.25})
	a.global_rotation = Vector3(0, _yaw, 0)
	if quer != "" and _pose == "":
		_faz(quer, cam)
	_seguem(dt)
	return true


func fim() -> bool:
	return ativo and (t > LIMITE or _parou > 4.5)


func _assume(cam: TvCam) -> void:
	ativo = true
	t = 0.0
	_base = a.global_position
	_yaw = a.global_rotation.y
	a.emote_stop()
	a.stop_overlay()
	a.ik.clear()
	a.look = null
	a.feel("euforia", 1.0, 20.0)
	# a câmera fica do lado em que já estava: a alavanca não muda de sentido no meio da festa
	var v := cam.global_position - _base
	v.y = 0.0
	_cam = v.normalized() if v.length() > 0.5 else Vector3(0, 0, 1)
	_p = cam.global_position
	_m = _base + Vector3.UP * 1.1
	if _sport is Duel:
		for q: Athlete in (_sport as Duel).home:
			if q != a and is_instance_valid(q) and q.is_visible_in_tree() and str(q.info.get("tipo", "")) != "tecnico" and _atras.size() < 6:
				_atras.append(q)


func _faz(n: String, cam: TvCam) -> void:
	if n == "joelhos" and (_script in DURO or _v.length() < 1.5):
		n = "soco"
	_pose = n
	_pt = 0.0
	var k: Array = Comemora.FESTAS[n]
	_dur = float(k[-1][0]) + 0.2
	_desliza = clampf(_v.length() + 0.4, 2.0, 5.0)
	if n != "joelhos":
		var f := cam.global_position - a.global_position
		_yaw = atan2(f.x, f.z)
		_v = Vector3.ZERO
	a.emote_stop()
	a.play_keys(k, {"blend": 0.18})


## Os companheiros correm atrás e, quando ele para, fecham em volta e pulam.
func _seguem(dt: float) -> void:
	for i in _atras.size():
		var q := _atras[i]
		if not is_instance_valid(q):
			continue
		var g := _yaw + PI + (float(i) - (_atras.size() - 1) * 0.5) * 0.62
		var alvo := a.global_position + Vector3(sin(g), 0, cos(g)) * (1.7 if _pose != "" else 2.2)
		var v := alvo - q.global_position
		v.y = 0.0
		var L := v.length()
		if L > 0.35:
			var sp := clampf(L * 2.2, 0.8, 5.2)
			q.global_position += v / L * minf(L, sp * dt)
			q.global_rotation = Vector3(0, lerp_angle(q.global_rotation.y, atan2(v.x, v.z), 1.0 - exp(-dt * 8.0)), 0)
			if sp > 1.2:
				q.ik.clear()
				q.run_at(sp)
		else:
			var f := a.global_position - q.global_position
			q.global_rotation = Vector3(0, lerp_angle(q.global_rotation.y, atan2(f.x, f.z), 1.0 - exp(-dt * 8.0)), 0)
			if q.clip != "parado" or q.mode != 0:
				q.play("parado", {"blend": 0.25})
				q.emote_seq([[["pulinhos", "bracos", "aplauso", "punho"][i % 4], 2.0], ["pulinhos", 2.0]], true)


func camera(cam: TvCam, dt: float) -> void:
	var perto := _pose != "" and _pose != "joelhos"
	var raio: float = RAIO[_script]
	var L := minf(4.0 if perto else 6.4, 3.0 + raio)
	var m := a.global_position + Vector3.UP * 1.12
	var p := m + _cam * L + Vector3.UP * (0.25 if perto else 0.95)
	var k := 1.0 - exp(-dt * 3.2)
	_p = _p.lerp(p, k)
	_m = _m.lerp(m, 1.0 - exp(-dt * 6.0))
	cam.foco = _p.distance_to(_m)
	cam.abertura = 1.0
	cam.mao = 0.0 if Hud.calm else 1.2
	cam.place(_p, _m, 36.0, dt)
