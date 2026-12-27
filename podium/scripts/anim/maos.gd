class_name Maos
extends RefCounted
## O que os dedos fazem além de abrir e fechar: o formato de cada gesto (positivo, V, concha, pinça), a mão de quem corre
## (lâmina, solta ou de punho leve), o repouso que é só daquela pessoa e a vida própria de uma mão parada: os dedos chegam
## um depois do outro, tremem de leve com o impacto e, de vez em quando, tamborilam, esfregam ou se esticam.
## Não mexe em quem segura alguma coisa. Os ângulos das falanges somam da palma para a ponta, em graus.

## forma: [indicador, médio, anular, mínimo] com (falange 1, 2, 3, leque), depois as três direções do polegar
## (x: para a palma, −y: para a ponta dos dedos, z: para o lado do indicador).
const FORMAS := {
	"legal": [Vector4(80, 160, 208, -10), Vector4(82, 166, 214, -1), Vector4(83, 163, 208, 5), Vector4(84, 158, 196, 13),
		Vector3(5, -8, 31), Vector3(0, -3, 34), Vector3(-5, 3, 26)],
	"paz": [Vector4(1, 3, 5, 12), Vector4(1, 3, 5, -10), Vector4(76, 154, 200, 4), Vector4(80, 154, 190, 12),
		Vector3(30, -18, 8), Vector3(20, -31, -16), Vector3(-2, -14, -26)],
	"um": [Vector4(1, 3, 6, 0), Vector4(74, 152, 200, 0), Vector4(79, 156, 202, 5), Vector4(82, 154, 190, 13),
		Vector3(28, -19, 10), Vector3(20, -32, -10), Vector3(-2, -18, -24)],
	"tres": [Vector4(1, 3, 5, 13), Vector4(1, 3, 5, 0), Vector4(1, 4, 7, -12), Vector4(74, 150, 188, 10),
		Vector3(32, -20, -1), Vector3(18, -26, -24), Vector3(-2, -10, -26)],
	"shaka": [Vector4(74, 152, 200, -8), Vector4(80, 162, 210, 0), Vector4(76, 150, 196, 2), Vector4(2, 5, 9, -25),
		Vector3(6, -14, 30), Vector3(0, -17, 31), Vector3(-6, -11, 23)],
	"rock": [Vector4(2, 5, 8, 7), Vector4(80, 160, 208, 0), Vector4(80, 156, 202, 2), Vector4(3, 7, 11, -16),
		Vector3(30, -19, 6), Vector3(21, -31, -13), Vector3(-2, -15, -25)],
	"ok": [Vector4(47, 101, 132, 3), Vector4(17, 32, 42, 3), Vector4(9, 20, 28, -8), Vector4(3, 10, 16, -20),
		Vector3(29, -20, 15), Vector3(20, -33, 6), Vector3(2, -28, 3)],
	"concha": [Vector4(20, 41, 54, -7), Vector4(23, 45, 59, -1), Vector4(26, 48, 62, 4), Vector4(30, 51, 64, 11),
		Vector3(26, -21, 12), Vector3(14, -34, -1), Vector3(2, -29, -5)],
	"pinca": [Vector4(42, 87, 110, -6), Vector4(45, 90, 113, 0), Vector4(50, 94, 116, 6), Vector4(56, 96, 114, 14),
		Vector3(31, -20, 9), Vector3(20, -34, -2), Vector3(3, -30, -4)],
	"garra": [Vector4(4, 46, 74, 12), Vector4(6, 50, 80, 0), Vector4(8, 52, 80, -10), Vector4(12, 54, 78, -22),
		Vector3(15, -11, 28), Vector3(12, -27, 20), Vector3(12, -26, 3)],
	"lamina": [Vector4(4, 8, 12, -8), Vector4(3, 8, 12, -1), Vector4(5, 10, 15, 4), Vector4(8, 13, 18, 11),
		Vector3(19, -22, 17), Vector3(7, -36, 1), Vector3(0, -29, -3)],
	"leve": [Vector4(47, 111, 148, -8), Vector4(53, 121, 160, -1), Vector4(58, 126, 164, 5), Vector4(62, 126, 160, 13),
		Vector3(26, -22, 13), Vector3(18, -33, -3), Vector3(1, -26, -13)],
	"coracao": [Vector4(30, 74, 104, -6), Vector4(33, 78, 108, 0), Vector4(37, 82, 112, 5), Vector4(42, 84, 110, 12),
		Vector3(27, -9, 11), Vector3(28, -4, 3), Vector3(25, 3, 0)],
}
const NOMES := ["", "legal", "paz", "um", "tres", "shaka", "rock", "ok", "concha", "pinca", "garra", "lamina", "leve", "coracao"]
## Quem fica mexendo os dedos: traço -> segundos médios entre um mexido e outro.
const INQUIETO := {"calmo": 7.5, "explosivo": 3.4, "showman": 4.6, "timido": 3.2, "focado": 5.0, "brincalhao": 4.0, "frio": 10.0, "emotivo": 3.8}
const DELAY := [18.0, 24.0, 20.0, 16.0, 13.0]        # resposta de cada dedo (1/s): o mínimo chega por último

var forma: Array[String] = ["", ""]
var peso := Vector2.ZERO
var vivo := PackedFloat32Array()        # flexão somada a cada dedo (graus), cinco por mão, o polegar primeiro
var mudou := false                      # os dedos precisam ser refeitos neste quadro

var _estilo := PackedFloat32Array()
var _corre := "leve"                    # como esta pessoa leva a mão no tiro
var _x := PackedFloat32Array()
var _v := PackedFloat32Array()
var _t := Athlete.rv.randf() * 40.0
var _espera := Athlete.rv.randf_range(1.0, 6.0)
var _mexe := ""
var _mexe_t := 0.0
var _mexe_s := 0
var _calmo := 6.0
var _lido := false


func _init() -> void:
	for l: PackedFloat32Array in [vivo, _estilo, _x, _v]:
		l.resize(10)


func le(info: Dictionary) -> void:
	_lido = true
	if info.is_empty():
		return
	var rg := RandomNumberGenerator.new()
	rg.seed = int(info.get("visual", info.get("semente", 7))) + 5501
	var aperto := rg.randfn(0.0, 6.5)
	for f in 5:
		var e := clampf(aperto * (0.7 + 0.12 * f) + rg.randfn(0.0, 3.6), -15.0, 17.0)
		_estilo[f] = e * (0.4 if f == 0 else 1.0)
		_estilo[f + 5] = clampf(_estilo[f] + rg.randfn(0.0, 2.4), -16.0, 18.0)
	var q := rg.randf()
	_corre = "lamina" if q < 0.42 else ("leve" if q < 0.76 else "")
	_calmo = float(INQUIETO.get(str(info.get("traco", "calmo")), 6.0)) * rg.randf_range(0.8, 1.3)


## livre: qual mão está solta; perto: a câmera vê os dedos.
func passo(a: Athlete, livre: Array, dt: float, perto: bool) -> void:
	if not _lido and not a.info.is_empty():
		le(a.info)
	mudou = false
	var corre := a.mode == 0 and a.clip in ["corrida", "corrida_leve"] or a.mode == 3 and a._straight
	var v := a._stride_speed() if corre else 0.0
	var parado := a.mode == 0 and Athlete.STAND.has(a.clip) and a.emo_w < 0.2 and a.overlay == ""
	_t += dt
	_mexidos(parado and perto, dt)
	for s in 2:
		var quer := ""
		var w := 0.0
		if livre[s]:
			if a.emo_w > 0.0 and a.emo_forma[s] != "":
				quer = a.emo_forma[s]
				w = a.emo_forca[s] * smoothstep(0.0, 0.8, a.emo_w)
			elif corre and v > 2.4 and a._emo_grip[s] < 0.0:
				quer = _corre if v > 7.4 else "leve"
				w = 0.86 * smoothstep(2.4, 4.6, v) if quer != "" else 0.0
				w *= 1.0 - 0.55 * a.cansaco
		var antes := peso[s]
		if quer != "" and quer == forma[s]:
			peso[s] = move_toward(peso[s], w, dt * 5.5)
		else:
			peso[s] = move_toward(peso[s], 0.0, dt * 8.0)
			if peso[s] <= 0.0:
				forma[s] = quer
		if absf(peso[s] - antes) > 0.001:
			mudou = true
		if not perto:
			continue
		for f in 5:
			var i := s * 5 + f
			var alvo := 0.0
			if livre[s]:
				var solta := 1.0 - 0.75 * peso[s]
				# o punho que balança leva os dedos junto, cada um no seu tempo
				alvo = (_estilo[i] + a.acabamento.dedos[s] * 62.0 * (0.6 + 0.16 * f)) * solta
				alvo += solta * 2.2 * sin(_t * (0.53 + 0.07 * f) + f * 1.7 + s * 2.9)
				if s == _mexe_s and _mexe != "":
					alvo += _dedo(f) * solta
			# mola quase amortecida, resolvida no tempo: não depende da taxa de quadros
			var y: float = DELAY[f]
			var d := _x[i] - alvo
			var j := _v[i] + y * d
			var e := exp(-y * dt)
			_x[i] = alvo + (d + j * dt) * e
			_v[i] = (_v[i] - j * y * dt) * e
			if absf(_x[i] - vivo[i]) > 0.25:
				vivo[i] = _x[i]
				mudou = true


func _mexidos(pode: bool, dt: float) -> void:
	if not pode:
		_mexe = ""
		return
	if _mexe != "":
		_mexe_t += dt
		if _mexe_t > 2.0:
			_mexe = ""
			_espera = _calmo * Athlete.rv.randf_range(0.5, 1.6)
		return
	_espera -= dt
	if _espera <= 0.0:
		_mexe = ["dedilha", "esfrega", "estica", "fecha", "dedilha", "esfrega"][Athlete.rv.randi() % 6]
		_mexe_t = 0.0
		_mexe_s = Athlete.rv.randi() % 2


## Quanto este dedo se dobra (+) ou estica (−) no mexido de agora.
func _dedo(f: int) -> float:
	var t := _mexe_t
	var fim := 1.0 - smoothstep(1.6, 2.0, t)
	match _mexe:
		"dedilha":
			# do mínimo ao indicador, duas passadas
			if f == 0:
				return 0.0
			var c := fposmod(t, 0.8) - (4 - f) * 0.10
			return 24.0 * sin(PI * clampf(c / 0.24, 0.0, 1.0)) * fim
		"esfrega":
			var vai := sin(t * 7.5) * smoothstep(0.0, 0.25, t) * fim
			return 11.0 * vai if f == 0 else ((13.0 - 7.0 * vai) * smoothstep(0.0, 0.3, t) * fim if f == 1 else 5.0 * fim * smoothstep(0.0, 0.3, t))
		"estica":
			return -34.0 * sin(PI * clampf(t / 1.3, 0.0, 1.0)) * (0.5 if f == 0 else 1.0)
		"fecha":
			return 46.0 * sin(PI * clampf((t - f * 0.03) / 1.0, 0.0, 1.0)) * (0.4 if f == 0 else 1.0)
	return 0.0
