class_name Marksman
extends RefCounted
## Corpo de quem mira: o mesmo modelo para o jogador, para os rivais e para o robô. Tudo em miliradianos (mrad), o
## ângulo do cano; quem chama converte para milímetros no alvo pela distância.
##
## O cano se move por seis coisas que se leem na tela: o balanço da postura, a respiração (com a pausa natural depois de
## soltar o ar), o coração (um tranco por batida, maior e mais frequente com pressão), o tremor do braço cansado, o
## gatilho (puxado aos poucos sai limpo, de tranco desvia) e o que o atirador faz nos centésimos depois do disparo.
##
## Uso:  m = Marksman.new("pistola", pessoa, rng)
##       m.tick(dt, ajuste_da_mira, prende_ar, dedo, arma_no_alto)     dedo: 0 solto, 1 aperta aos poucos, 2 tranco
##       if m.fired: ... m.shot é o ângulo do tiro (sem mira torta nem vento)

## balanço, respiração, batida, tremor (mrad), fôlego da postura (s), subida da arma (s), gatilho (s do muro ao tiro)
const POST := {
	"pistola": [0.50, 0.95, 0.30, 0.085, 8.0, 0.75, 0.85],
	"carabina": [0.135, 0.42, 0.075, 0.018, 13.0, 0.9, 0.75],
	"em_pe": [0.125, 0.40, 0.070, 0.017, 13.0, 0.9, 0.75],
	"joelho": [0.066, 0.22, 0.062, 0.010, 24.0, 0.9, 0.75],
	"deitado": [0.034, 0.16, 0.040, 0.005, 45.0, 0.9, 0.75],
	"arco": [0.62, 0.70, 0.22, 0.12, 3.2, 1.0, 0.50],
}

var kind := "pistola"
var P := {}
var mind: Mente                    # traços e nervos da pessoa (frieza)
var rng: RandomNumberGenerator
var steady := 1.0                  # firmeza da ficha: igual para todos, não muda com a dificuldade
var lefty := false
# comando e pose
var up := 0.0                      # 0 arma baixa .. 1 apontada
var up_t := 0.0                    # segundos com a arma apontada
var aim := Vector2.ZERO            # para onde o atirador leva o cano
var npa := Vector2.ZERO            # ponto natural: para onde o corpo relaxado aponta
# balanço
var sway := Vector2.ZERO
var _sv := Vector2.ZERO
var trem := Vector2.ZERO
var _tp := 0.0
var _kick := Vector2.ZERO
var _kv := Vector2.ZERO
# respiração
var br := 0.0                      # 0 ar solto (pausa) .. 1 pulmão cheio
var br_ph := 0.0                   # fase do ciclo, 0..1
var holding := false
var held_t := 0.0
var air := 1.0
var gasp := 0.0
# coração
var bpm := 66.0
var rest_bpm := 64.0
var stress := 0.0                  # 0..1, quem escreve é a prova
var effort := 0.0                  # 0..1 cansaço de corrida (pentatlo)
var beat_t := 0.0
var beat := 0.0                    # valor da batida agora, para o traçado
var _side := 1.0
# braço
var arm := 1.0
# gatilho
var trig := 0.0                    # 0..1 (0,45 é o muro do segundo estágio)
var brk := 1.0                     # em que pressão o tiro sai
var yank := 0.0                    # quanto do gatilho foi vencido no tranco no último tiro
# tiro
var fired := false                 # verdadeiro no passo em que o tiro saiu do cano (depois do follow-through)
var shot := Vector2.ZERO
var call := Vector2.ZERO           # onde a mira estava quando o gatilho cedeu
var _lock := -1.0
var _jerk := Vector2.ZERO
var loose := 0.0                   # movimento do cano nos centésimos do disparo (mrad)
var _p0 := Vector2.ZERO
var trace: PackedVector2Array = PackedVector2Array()     # último 1,6 s de mira
var plan := 0.0                    # -1 apoio firme .. 1 mira solta
var ease := 1.0                    # ajuda de acessibilidade do jogador (1 = nenhuma)


func _init(k: String, p: Dictionary, m: Mente, r: RandomNumberGenerator) -> void:
	mind = m
	rng = r
	var f := float(p.get("forca", 0.6))
	var spec: Dictionary = p.get("spec", {})
	var fit := Person.Physique.fitness(spec)
	steady = lerpf(1.30, 0.86, clampf((f - 0.4) / 0.6, 0.0, 1.0)) / float(fit["balance"])
	rest_bpm = lerpf(71.0, 57.0, clampf((f - 0.4) / 0.6, 0.0, 1.0)) / float(fit["endurance"])
	lefty = str(p.get("mao", "D")) == "E"
	bpm = rest_bpm
	pose(k)
	br_ph = rng.randf()
	_tp = rng.randf() * 90.0


## Troca de postura (três posições) sem perder pulso e cansaço.
func pose(k: String) -> void:
	kind = k
	var a: Array = POST[k]
	P = {"sway": a[0], "breath": a[1], "beat": a[2], "trem": a[3], "hold": a[4], "rise": a[5], "squeeze": a[6]}
	up = 0.0
	up_t = 0.0


## Começa um tiro: arma baixa, gatilho solto, mira onde o corpo relaxado aponta.
func ready(scatter := 1.0) -> void:
	up = 0.0
	up_t = 0.0
	trig = 0.0
	fired = false
	_lock = -1.0
	holding = false
	gasp = 0.0
	brk = rng.randf_range(0.95, 1.05)
	var s := float(P["sway"]) * 2.6 * scatter
	aim = npa + Vector2(rng.randfn(0.0, s), rng.randfn(0.0, s))
	trace.clear()


func off() -> Vector2:
	return aim + sway + trem + _kick + Vector2(0.10, 1.0) * br * float(P["breath"]) * (1.0 + 0.5 * gasp) * up + _pulse()


## A batida do coração chega ao cano como um solavanco curto, para cima e um pouco de lado.
func _pulse() -> Vector2:
	return Vector2(0.30 * _side, 1.0) * beat * float(P["beat"]) * (1.0 + maxf(0.0, bpm - 65.0) / 45.0)


## Aperto na mão, já com a frieza da pessoa.
func nerves() -> float:
	return clampf(stress, 0.0, 1.0) * (1.0 - 0.70 * mind.trait_of("frieza"))


func ready_beat() -> bool:
	return beat_t > 0.30


## Um passo. want: ajuste da mira neste passo (mrad); breath: prende o ar; finger: 0, 1 ou 2; raise: arma no alto.
func tick(dt: float, want: Vector2, breath: bool, finger: int, raise: bool) -> void:
	fired = false
	var nv := nerves()
	# pose
	up = move_toward(up, 1.0 if raise else 0.0, dt / float(P["rise"]) * (1.0 if raise else 1.6))
	if up >= 1.0:
		up_t += dt
	elif not raise:
		up_t = 0.0
	# coração: sobe com a pressão, com o ar preso demais e com a corrida
	var goal := rest_bpm + 52.0 * nv + 62.0 * effort + maxf(0.0, held_t - 4.0) * 3.0 + 4.0 * up
	bpm = lerpf(bpm, goal, 1.0 - exp(-dt * (0.35 if goal > bpm else 0.16)))
	beat_t += dt
	if beat_t > 60.0 / bpm:
		beat_t = 0.0
		_side = -_side
	beat = exp(-beat_t * 9.0) * sin(beat_t * 22.0) * 1.7
	# respiração: puxa, solta e descansa (a pausa natural é quando o cano volta ao lugar)
	if holding and (not breath or air <= 0.0):
		holding = false
		gasp = clampf(held_t / 9.0, 0.0, 1.0) if air > 0.0 else 1.0
		held_t = 0.0
	elif not holding and breath and air > 0.25 and up > 0.5:
		holding = true
	if holding:
		held_t += dt
		air = maxf(0.0, air - dt / 9.5)
	else:
		air = minf(1.0, air + dt * 0.20)
		gasp = maxf(0.0, gasp - dt * 0.35)
		br_ph = fposmod(br_ph + dt / (4.4 - 1.5 * gasp - 1.2 * effort - 0.7 * nv), 1.0)
		br = _lung(br_ph)
	# balanço: ruído filtrado pelo corpo (mola amortecida), não uma onda que se decora
	var tired := maxf(0.0, up_t - float(P["hold"]) * (0.6 + 0.4 * arm)) * 0.14
	var settle := 1.0 + 1.5 * exp(-up_t / 0.75)
	var full := 0.55 * br * float(holding)                # prender o ar de pulmão cheio enrijece o peito
	var off_npa := (aim - npa).length() / (float(P["sway"]) * 9.0)
	var A := float(P["sway"]) * steady * settle * (1.0 + tired + full + 0.55 * nv + 0.25 * (1.0 - arm) + 0.5 * minf(off_npa, 1.0) + 1.3 * effort) * (1.0 + 0.16 * plan) / ease
	if holding and br < 0.12:
		A *= 0.72
	var w0 := 2.4
	var z := 0.42
	var q := sqrt(4.0 * z * w0 * w0 * w0 * dt) * A
	_sv += (-w0 * w0 * sway - 2.0 * z * w0 * _sv) * dt + Vector2(rng.randfn(0.0, q), rng.randfn(0.0, q))
	sway += _sv * dt
	_tp += dt
	var T := float(P["trem"]) * steady * (1.0 + 2.2 * tired + 1.4 * nv + 0.9 * (1.0 - arm) + (0.8 if held_t > 6.0 else 0.0) + 1.6 * effort)
	trem = Vector2(sin(_tp * 53.0) + 0.6 * sin(_tp * 61.0 + 1.0), sin(_tp * 57.0 + 2.0) + 0.6 * sin(_tp * 47.0)) * T
	# o braço cansa apontado e se recupera baixo
	arm = clampf(arm + dt * (-0.022 if up > 0.9 else 0.075), 0.15, 1.0)
	aim += want * (1.0 + 0.30 * plan)
	# recuo da arma
	_kv += (-_kick * 90.0 - _kv * 15.0) * dt
	_kick += _kv * dt
	_trigger(dt, finger)
	if up > 0.95:
		trace.append(off())
		if trace.size() > 96:
			trace.remove_at(0)


static func _lung(ph: float) -> float:
	if ph < 0.30:
		return smoothstep(0.0, 0.30, ph)
	return 1.0 - smoothstep(0.30, 0.62, ph)


func resting_breath() -> bool:
	return br < 0.06


func _trigger(dt: float, finger: int) -> void:
	if _lock >= 0.0:
		# o tiro já cedeu: o que o cano faz agora ainda conta (follow-through)
		_lock -= dt
		if _lock < 0.0:
			var now := off()
			loose = (now - call).length()
			shot = call + (now - call) * 0.55 + _jerk
			fired = true
			trig = 0.0
			brk = rng.randf_range(0.95, 1.05)
			_kv += Vector2(rng.randf_range(-0.3, 0.3), 1.0) * 26.0 * float(P["sway"])
		return
	if up < 0.95:
		trig = 0.0
		return
	match finger:
		0:
			trig = maxf(0.0, trig - dt * 3.0)
		1:
			trig += dt * ((7.5 if P.has("quick") else 2.6) if trig < 0.45 else 0.50 / float(P["squeeze"]))
			if trig >= brk:
				_break(0.0)
		2:
			_break(maxf(0.0, brk - maxf(trig, 0.0)))


## O gatilho cedeu. rest: quanto faltava vencer (0 = apertado até o fim, sem tranco).
func _break(rest: float) -> void:
	yank = rest
	call = off()
	# o tranco puxa para baixo e para o lado do dedo
	var s := 1.0 if lefty else -1.0
	var d := Vector2(s * rng.randf_range(0.35, 0.9), -rng.randf_range(0.6, 1.0)).normalized()
	_jerk = d * float(P["sway"]) * 6.0 * rest * rest * rng.randf_range(0.75, 1.15)
	_lock = 0.045 if P.has("quick") else 0.10


## Volta rápida para um novo tiro sem baixar a arma (séries de tiro rápido).
func next_shot() -> void:
	trig = 0.0
	brk = rng.randf_range(0.95, 1.05)
	_lock = -1.0


# ------------------------------------------------------------------ quem puxa o gatilho pelos rivais e pelo robô

## A mão de um atirador que não é o jogador. Enxerga a mira com atraso, corrige com erro de mão e decide quando apertar.
## A dificuldade muda só o atraso, o erro e a decisão (Mente); o corpo é o Marksman de cada um.
class Brain extends RefCounted:
	var m: Marksman
	var R: Mente
	var hist: Array = []
	var lag := 13
	var tol := 1.0                 # até onde aceita soltar o tiro, em desvios do próprio balanço
	var want := Vector2.ZERO
	var breath := false
	var finger := 0
	var raise := true
	var tries := 0
	var err := Vector2.ZERO        # onde ele acha que é o centro
	var clock := 0.0              # tempo desde o começo deste tiro
	var _slow := Vector2.ZERO

	func _init(mm: Marksman, r: Mente) -> void:
		m = mm
		R = r
		lag = maxi(6, int(R.react(0.19) * 60.0))

	## Novo tiro. hold: quanto o tempo aperta (0 folgado .. 1 último segundo). off: correção por mira torta ou vento.
	func start(aim_at := Vector2.ZERO) -> void:
		hist.clear()
		_slow = Vector2.ZERO
		clock = 0.0
		tries = 0
		finger = 0
		breath = false
		raise = true
		var s := float(m.P["sway"])
		err = aim_at + Vector2(R.rng.randfn(0.0, 1.0), R.rng.randfn(0.0, 1.0)) * R.sigma(0.16) * s
		tol = lerpf(1.45, 0.85, R.trait_of("paciencia")) * lerpf(1.35, 0.92, R.level)

	func step(dt: float, rush := 0.0) -> void:
		var s := float(m.P["sway"])
		clock += dt
		hist.append(m.off())
		if hist.size() > lag:
			hist.remove_at(0)
		var seen: Vector2 = (hist[0] as Vector2) - err
		_slow = _slow.lerp(seen, 1.0 - exp(-dt * 5.0))
		var gain := lerpf(1.1, 1.9, R.level)
		want = -_slow * gain * dt + Vector2(R.rng.randfn(0.0, 1.0), R.rng.randfn(0.0, 1.0)) * R.sigma(0.010) * s
		want = want.limit_length(s * 7.0 * dt)
		if not raise and m.up <= 0.05 and m.air > 0.8:
			raise = true
		if m.up < 1.0 or not raise:
			finger = 0
			breath = false
			return
		# prende o ar na pausa natural
		if not breath and m.up_t > 0.7 and (m.resting_breath() or rush > 0.8) and m.air > 0.45:
			breath = true
		elif breath and m.air < 0.12:
			breath = false
		var k := seen.length() / (s * m.steady)
		# quem espera demais aceita um pouco mais de erro, antes que o braço vá embora
		var lim := tol * (1.0 + 1.6 * rush) * (1.0 + 0.055 * maxf(0.0, clock - lerpf(4.0, 9.0, R.trait_of("paciencia"))))
		if finger == 0:
			if m.up_t > lerpf(1.5, 0.8, rush) and k < lim * 1.25 and (breath or rush > 0.7):
				finger = 1
		else:
			# desiste do gatilho se a mira fugiu; quem julga mal solta assim mesmo
			if m.trig > 0.45 and k > lim * lerpf(2.4, 1.55, R.level) and rush < 0.6:
				finger = 0
		# passou do ponto: baixa a arma e recomeça, se ainda há tempo
		if m.up_t > float(m.P["hold"]) * lerpf(1.5, 1.0, R.trait_of("paciencia")) and finger == 0 and rush < 0.4 and tries < 2:
			tries += 1
			raise = false
			breath = false
