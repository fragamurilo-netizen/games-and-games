class_name Continuo
extends RefCounted
## Sons que não param: pneu, corrente e vento no rosto do ciclista, roda e trilho do skate, pano da vela, tubo da onda,
## bolhas debaixo d'água, deslizada no saibro. O volume e o tom saem da velocidade e do piso de verdade, a cada passo.

const SUAVE := 9.0
var _v := {}                       # laço -> volume agora
var _alvo := {}                    # laço -> [volume, tom]
var _antes := Vector3.ZERO
var _freio := 0.0
var _hora := 0.0
var _vez := {}                     # som solto -> hora da próxima vez


func limpa() -> void:
	_v.clear()
	_alvo.clear()
	_antes = Vector3.ZERO
	_vez.clear()
	_hora = 0.0
	Mesa.submersa = false


## Som solto que volta de tempos em tempos. O intervalo sai de um hash da hora: não toca no sorteio da prova.
func _de_vez(n: String, cada: float, folga: float, vol: float, pos: Variant = null) -> void:
	if not _vez.has(n):
		_vez[n] = _hora + cada * 0.6
	if _hora < float(_vez[n]):
		return
	var h := float(absi(hash([n, roundi(_hora * 10.0)])) % 1000) / 1000.0
	_vez[n] = _hora + cada + folga * h
	if pos is Vector3:
		Sfx.em(n, pos, vol, 0.93 + 0.14 * h)
	else:
		Sfx.play(n, vol, 0.93 + 0.14 * h)


func _q(n: String, vol: float, tom := 1.0) -> void:
	_alvo[n] = [maxf(vol, 0.0), tom]


func passo(s: Sport, dt: float) -> void:
	if dt <= 0.0:
		return
	_alvo.clear()
	_hora += dt
	var perto := 1.35 if s.cam.subjective else 1.0          # nos olhos do atleta o vento enche o ouvido
	match str(s.ev["script"]):
		"race_pace": _pace(s, perto)
		"dirt": _dirt(s, perto)
		"skate": _skate(s, perto)
		"surf": _surf(s)
		"sail": _sail(s, perto)
		"boat_race", "slalom": _barco(s, perto)
		"winter": _q("vento_rosto", 0.45 * perto)
		"racket": _saibro(s, dt)
		"golf": _q("mata", 0.30)
		"equestrian":
			var c := s.athlete_of(s.me)
			if c != null:
				_de_vez("bufa", 7.0, 9.0, 0.34, c.global_position)
		"swim":
			var r := _meu(s)
			if str(s.get("state")) == "prova" and float(r.get("done", -1.0)) <= 0.0 and not Mesa.submersa:
				_de_vez("golfada", 2.2, 0.8, 0.26)
	if s.rain > 0.8:
		_de_vez("trovao", 34.0, 40.0, 0.42)
	_agua(s)
	for n: String in _alvo:
		var a := lerpf(float(_v.get(n, 0.0)), float(_alvo[n][0]), 1.0 - exp(-SUAVE * dt))
		_v[n] = a
		Sfx._loop(n, a if a > 0.004 else 0.0, float(_alvo[n][1]))
	for n: String in _v.keys():
		if not _alvo.has(n):
			_v[n] = float(_v[n]) * exp(-SUAVE * dt)
			Sfx._loop(n, float(_v[n]) if float(_v[n]) > 0.004 else 0.0)
			if float(_v[n]) <= 0.004:
				_v.erase(n)


func _meu(s: Sport) -> Dictionary:
	var run: Variant = s.get("run")
	return run[s.me] if run is Array and s.me < (run as Array).size() and run[s.me] is Dictionary else {}


## Bicicleta: borracha no piso, corrente quando pedala, catraca quando solta, ar no capacete.
func _bici(v: float, pneu: String, pedala: bool, perto: float, chao := true) -> void:
	_q(pneu, (0.10 + 0.024 * v) if chao and v > 0.4 else 0.0, 0.62 + 0.034 * v)
	_q("corrente", (0.05 + 0.010 * v) if pedala and v > 1.0 else 0.0, clampf(0.6 + 0.03 * v, 0.5, 1.5))
	_q("roda_livre", 0.20 * perto if not pedala and v > 2.5 else 0.0, clampf(0.5 + 0.05 * v, 0.5, 1.9))
	_q("vento_rosto", clampf(pow(v / 19.0, 1.7), 0.0, 1.0) * 0.62 * perto, 0.72 + 0.022 * v)


func _pace(s: Sport, perto: float) -> void:
	var r := _meu(s)
	var st: Array = s.get("stages")
	if r.is_empty() or st.is_empty():
		return
	var modo := str((st[clampi(int(r.get("st", 0)), 0, st.size() - 1)] as Dictionary)["modo"])
	var v := float(r.get("v", 0.0))
	if modo == "bike":
		var acaba := float(r.get("done", -1.0)) > 0.0
		_bici(v, "pneu_madeira" if (st[0] as Dictionary).has("velo") else "pneu_asfalto", not acaba and v > 3.0, perto)
	elif modo == "swim":
		_q("bolhas_nado", 0.16)
	else:
		_q("brisa", clampf(float(Clima.hoje["vento"]) * 0.05, 0.0, 0.25))


func _dirt(s: Sport, perto: float) -> void:
	var r := _meu(s)
	if r.is_empty():
		return
	var v := float(r.get("v", 0.0))
	var ar: bool = r.get("ar", false) == true
	_bici(v, "pneu_terra", not ar and v < float(s.get("vmax")) * 0.96, perto, not ar)
	if str(s.get("tipo")) != "bmx":
		_q("mata", 0.34)


func _skate(s: Sport, perto: float) -> void:
	var vv: Vector3 = s.get("v")
	var v := vv.length()
	var modo := str(s.get("mode"))
	var chao := modo in ["chao", "fim"] and v > 0.5
	if s.get("bmx") == true:
		_bici(v, "pneu_madeira", chao and v < 5.0, perto, chao)
	else:
		# concreto liso canta mais agudo com a velocidade; derrapada raspa a borracha dura de lado
		_q("roda_concreto", (0.10 + 0.075 * v) if chao else 0.0, 0.66 + 0.055 * v)
		var rev: Dictionary = s.get("rev")
		_q("deslize_shape", 0.5 if not rev.is_empty() and chao else 0.0, 0.9 + 0.03 * v)
		_q("vento_rosto", clampf(pow(v / 16.0, 2.0), 0.0, 0.5) * perto, 0.8 + 0.02 * v)
	_q("trilho", 0.75 if modo == "trilho" else 0.0, 0.82 + 0.035 * v)


func _surf(s: Sport) -> void:
	var modo := str(s.get("mode"))
	var tubo := float(s.get("tube_now"))
	var vx := absf(float(s.get("vx")))
	_q("onda_quebra", 0.55 if modo == "onda" else 0.22)
	_q("prancha_agua", clampf(0.10 + vx * 0.045, 0.0, 0.7) if modo == "onda" else 0.0, 0.7 + 0.035 * vx)
	_q("tubo", clampf(tubo * 1.6, 0.0, 0.95))


func _sail(s: Sport, perto: float) -> void:
	var r := _meu(s)
	if r.is_empty():
		return
	var v := float(r.get("v", 0.0))
	# pano solto bate; pano cheio só vibra. O acerto da vela, quando a prova informa, manda no barulho.
	var solto := clampf(1.0 - float(r.get("ef", 1.0 - float(r.get("slack", 0.0)))), 0.0, 1.0)
	_q("vela_pano", 0.10 + 0.75 * solto, 0.85 + 0.05 * float(Clima.hoje["vento"]))
	_q("vento_rosto", clampf(0.04 * v * perto, 0.0, 0.4), 0.85)


func _barco(s: Sport, perto: float) -> void:
	var r := _meu(s)
	_q("vento_rosto", clampf(float(r.get("v", 0.0)) * 0.022 * perto, 0.0, 0.25), 0.8)


## Tênis no saibro: o pé que freia arrasta a terra.
func _saibro(s: Sport, dt: float) -> void:
	if str(s.get("kind")) != "tenis" or not ("piso" in s) or str(s.get("piso")) == "dura":
		return
	var a := s.athlete_of(s.me)
	if a == null:
		return
	var p := a.global_position
	var v := (p - _antes) / dt
	v.y = 0.0
	_antes = p
	if v.length() > 14.0:
		return
	var cai := maxf(0.0, _freio - v.length()) / dt
	_freio = lerpf(_freio, v.length(), 1.0 - exp(-10.0 * dt))
	_q("deslize_saibro", clampf((cai - 3.0) * 0.012, 0.0, 0.7) if v.length() > 1.6 else 0.0)


## Câmera debaixo d'água nas piscinas: ronco, bolhas e tudo de cima abafado. Fora, a marola na borda.
func _agua(s: Sport) -> void:
	var w: Variant = s.get("water")
	if not (w is AguaPiscina):
		w = s.get("pool") if "pool" in s else null
	var sub := false
	if w is AguaPiscina and is_instance_valid(w):
		sub = (w as AguaPiscina)._sub
		_q("piscina_borda", 0.0 if sub else 0.20)
		_q("submerso", 0.85 if sub else 0.0)
		_q("bolhas_nado", 0.45 if sub else 0.0)
	Mesa.submersa = sub
