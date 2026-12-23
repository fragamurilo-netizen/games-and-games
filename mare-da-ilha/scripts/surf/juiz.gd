class_name Juiz
extends RefCounted
## Lê o que a prancha fez, reconhece as manobras e dá nota de 0 a 10 como na competição: cinco
## juízes, cai a maior e a menor, média das três. Pesa compromisso e dificuldade, inovação, combinação
## de manobras grandes, variedade, e velocidade, força e fluidez.

signal manobra(m: Dictionary)

var s: Surfista
var onda_id := -1
var lista: Array = []
var ativa := false
var t := 0.0
var altura := 0.0
var vel_max := 0.0
var vel_soma := 0.0
var vel_n := 0
var dist := 0.0
var _rumo := 0.0
var _curva := 0.0             # radianos virados na curva atual (com sinal)
var _curva_t := 0.0
var _h0 := 0.0
var _hmax := 0.0
var _v0 := 0.0
var _forca := 0.0
var _des := 0.0
var _linha := 0.0             # direção ao longo da onda no começo da curva
var _fl_t := 0.0
var _ult := {}
var rng := RandomNumberGenerator.new()


func ligar(sf: Surfista) -> void:
	s = sf
	s.evento.connect(_evento)


func _evento(n: String, d: Dictionary) -> void:
	match n:
		"em_pe":
			comecar()
			var est := s.est
			if est != null and est.p > 0.05 and est.H > 1.5:
				_add("drop no crítico", 0.9 + est.H * 0.12, {})
		"tubo_sai":
			var tp := float(d["tempo"])
			if tp > 0.35:
				_add("tubo profundo" if tp > 2.4 else "tubo", clampf(1.6 + tp * 1.75, 0.0, 8.2) * (0.72 + 0.10 * altura), {"tempo": tp})
		"aereo":
			var g := absf(float(d["giro"]))
			var nome := "aéreo"
			var v := 1.5 + float(d["tempo"]) * 2.1
			if g > 500.0:
				nome = "aéreo 540"; v += 4.4
			elif g > 290.0:
				nome = "aéreo 360"; v += 3.0
			elif g > 140.0:
				nome = "aéreo reverse"; v += 1.7
			if d["agarrou"]:
				nome += " com grab"; v += 0.6
			if float(d["tempo"]) > 0.35:
				_add(nome, v, d)
		"caiu":
			if ativa:
				ativa = false
		"fim":
			ativa = false


func comecar() -> void:
	ativa = true
	lista = []
	t = 0.0
	vel_max = 0.0; vel_soma = 0.0; vel_n = 0; dist = 0.0
	altura = s.est.H if s.est != null else 1.0
	onda_id = s.onda.id if s.onda != null else -1
	_zera()


func _zera() -> void:
	_curva = 0.0; _curva_t = 0.0; _forca = 0.0; _des = 0.0
	_h0 = s.altura_parede; _hmax = _h0; _v0 = s.vel_rel
	_linha = s.frente.x * s.mar.lado


func passo(dt: float) -> void:
	if not ativa or s.estado != Surfista.SURFANDO:
		return
	t += dt
	dist += s.vel.length() * dt
	vel_max = maxf(vel_max, s.vel_rel)
	vel_soma += s.vel_rel; vel_n += 1
	altura = maxf(altura, s.est.H if s.est != null else 0.0)
	var f := s.frente
	var rumo := atan2(f.x, f.z)
	var d := wrapf(rumo - _rumo, -PI, PI)
	_rumo = rumo
	if t < 0.2:
		return
	var w := d / dt
	if absf(w) > 0.55 and (_curva == 0.0 or signf(d) == signf(_curva)):
		if _curva == 0.0:
			_zera()
		_curva += d
		_curva_t += dt
		_hmax = maxf(_hmax, s.altura_parede)
		_forca = maxf(_forca, s.leque())
		_des = maxf(_des, absf(s.deslize))
	elif _curva != 0.0 and (absf(w) < 0.3 or signf(d) != signf(_curva)):
		_fecha()
	# floater: anda por cima do lábio quebrado
	if s.onda != null and s.est.p > 0.5 and s.col < Perfis.C_A + 3.0 and s.col > Perfis.C_A - 26.0:
		_fl_t += dt
	elif _fl_t > 0.0:
		if _fl_t > 0.45 and s.est != null:
			_add("floater", 1.0 + _fl_t * 1.3, {"tempo": _fl_t})
		_fl_t = 0.0


func _fecha() -> void:
	var g := absf(rad_to_deg(_curva))
	var fim := s.frente.x * s.mar.lado
	var pot := clampf(_forca / 6.0, 0.0, 1.6)
	var alto := _hmax
	if g > 34.0 and _curva_t > 0.12:
		if _h0 < 0.38 and alto < 0.62 and s.frente.z < 0.45 and fim > 0.05:
			_add("cavada", 0.35 + 0.5 * pot, {"graus": g})
		elif alto > 0.60 and g > 60.0:
			var v := 0.9 + pot * 1.5 + clampf((g - 70.0) / 90.0, 0.0, 1.0) * 1.2
			var nome := "rasgada"
			if _des > 2.6:
				nome = "rabeta solta"; v += 0.7
			elif alto > 0.88 and s.est != null and s.est.p > -0.1:
				nome = "batida no lábio"; v += 0.9
			elif g > 130.0 and fim < -0.2:
				nome = "cutback"; v += 0.3
			_add(nome, v, {"graus": g, "leque": _forca})
		elif g > 105.0 and _linha > 0.3 and fim < 0.0:
			_add("cutback", 1.0 + pot * 1.2 + clampf((g - 105.0) / 90.0, 0.0, 1.0), {"graus": g})
	_curva = 0.0


func _add(nome: String, valor: float, d: Dictionary) -> void:
	if not ativa and not nome.begins_with("tubo"):
		return
	var rep := 0
	for m: Dictionary in lista:
		if m["nome"] == nome:
			rep += 1
	var m := {"nome": nome, "valor": valor * pow(0.80, rep) * s.merito, "t": t, "onda": onda_id, "pos": s.pos}
	m.merge(d)
	lista.append(m)
	manobra.emit(m)


## Nota bruta 0..10 até agora.
func nota_bruta(completou := true) -> float:
	if t < 0.6:
		return 0.2
	var val: Array = []
	var nomes := {}
	for m: Dictionary in lista:
		val.append(float(m["valor"]))
		nomes[m["nome"]] = true
	val.sort()
	val.reverse()
	var soma := 0.0
	var k := 1.0
	for v: float in val:
		soma += v * k
		k *= 0.80
	soma += clampf(nomes.size() - 2, 0, 4) * 0.35            # variedade
	soma += clampf((vel_soma / maxf(vel_n, 1.0) - 5.0) * 0.18, 0.0, 0.8)
	soma *= clampf(0.70 + 0.12 * altura, 0.72, 1.18)          # tamanho da onda da série
	soma += clampf(t / 12.0, 0.0, 1.0) * 0.5
	if not completou:
		soma *= 0.80
	return clampf(10.0 * (1.0 - exp(-soma / 6.4)), 0.1, 10.0)


## Cinco juízes com pequenas diferenças; descarta a maior e a menor.
func nota_final(completou := true) -> Dictionary:
	var b := nota_bruta(completou)
	var js: Array = []
	for i in 5:
		js.append(snappedf(clampf(b + rng.randfn(0.0, 0.22), 0.1, 10.0), 0.1))
	var o := js.duplicate()
	o.sort()
	return {"juizes": js, "nota": snappedf((float(o[1]) + float(o[2]) + float(o[3])) / 3.0, 0.01), "manobras": lista.duplicate(), "tempo": t, "vel": vel_max * 3.6, "dist": dist}
