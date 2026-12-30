extends RefCounted
## Uma equipe na pista: quatro na perseguição, três na velocidade por equipes. Só a conta, sem desenho, para que a mesma corrida
## sirva a quem joga, ao rival em cena e às séries que correm fora da tela. Cada ciclista tem as próprias pernas (Ciclo).
const Ciclo = preload("res://scripts/sports/ciclo.gd")
const VOLTA := Ciclo.VOLTA
const RODA := 1.98                 # entre os eixos de quem anda colado

var esc := 1.0                     # prova encurtada: depois da arrancada, cada segundo gasta por vários
var velocidade := false            # velocidade por equipes: um a um, cada um puxa uma volta
var s0 := 0.0                      # a linha desta equipe
var dist := 2000.0
var gente: Array = []
var dote: Array = []               # atributos de cada um: puxa, resiste, larga, roda, ritmo, frio
var c: Array = []                  # Ciclo de cada um
var fila: Array = []               # quem está na linha, a ponta primeiro
var fora := -1                     # quem saiu da ponta e volta para o fim (ou vai embora)
var fora_t := 0.0
var descendo := false
var embora: Array = []             # quem já largou a equipe
var gasto_de: Array = []           # metros puxados por cada um
var t := 0.0
var solta := 0.0                   # quando o ciclista da frente saiu do bloco
var alvo := 17.0                   # m/s que a ponta procura
var tudo := true                   # arrancada
var chega: Array = []              # hora de cada um na linha
var tempo := -1.0
var parciais: Array = []           # tempo da equipe a cada meia volta
var recuo := 2.6                   # velocidade: distância que o de trás deixa da roda
var ataque := false                # velocidade: o de trás já arrancou
var saidas: Array = []             # velocidade: metros depois da linha em que cada um abriu
var infracao := false
var trocas: Array = []             # nota de cada troca (0 a 1)
var avisos: Array = []             # o que aconteceu neste passo, para a tela
var ultima := -1                   # quem dá a última puxada e sai
var puxada := 0.0                  # metros desta vez na ponta
# cabeça da equipe
var plano: Array = []              # meias voltas que cada um puxa
var erro: Array = []               # descuidos sorteados
var base := 17.0
var sorte: RandomNumberGenerator
var _dn := 1.55
var jeito := -1.0                  # quem comanda de fora (o jogador) não usa os descuidos dos atributos


func _h(k: int, qual: String) -> float:
	return jeito if jeito >= 0.0 else float(dote[k][qual])


## O corpo pesa menos que a execução: numa final as equipes chegam em um segundo.
static func _fis(x: float) -> float:
	return 0.70 + (x - 0.70) * 0.36


## cansa: quanto as corridas anteriores do dia tiraram do tanque (0 a 1). marcha: multiplicador da relação.
func monta(p_gente: Array, p_dote: Array, fem: bool, vel: bool, linha: float, metros: float, escala: float, semente: int, cansa := 0.0, marcha := 1.0, p_jeito := -1.0) -> void:
	jeito = p_jeito
	velocidade = vel
	esc = escala
	s0 = linha
	dist = metros
	gente = p_gente
	dote = p_dote
	sorte = RandomNumberGenerator.new()
	sorte.seed = semente
	for k in gente.size():
		var d: Dictionary = dote[k]
		var b := Ciclo.new()
		b.corpo("velocista" if vel else "perseguidor", fem, _fis(d["puxa"]), _fis(d["resiste"]), _fis(d["larga"]))
		if vel:
			# a primeira sai do bloco com marcha leve e apaga cedo; as outras vêm sugadas e guardam para a sua volta
			b.dev *= [0.865, 0.925, 0.95][k]
			b.pmax *= [1.07, 1.06, 1.06][k]
			b.w1 *= [1.05, 1.32, 1.50][k]
		else:
			b.pmax *= 1.12
			b.cp *= 1.09
		b.dev *= marcha
		b.w1 *= 1.0 - cansa * (1.30 - float(d["resiste"]))
		b.w = b.w1
		c.append(b)
		chega.append(-1.0)
		gasto_de.append(0.0)
		fila.append(k)
		erro.append(sorte.randfn(0.0, 1.0))
	alinha()
	if not vel:
		base = ritmo_ideal(c.size())
		base *= 1.0 + sorte.randfn(0.0, 0.026) * (1.20 - _h(0, "ritmo"))
		alvo = base
		_reparte()


func alinha() -> void:
	for k in c.size():
		var b: Ciclo = c[k]
		b.s = s0 - 0.92 - (0.0 if velocidade else k * 0.95)
		b.x = 0.45 + k * (1.5 if velocidade else 1.0)
		b.v = 0.0
		b.lado = 0.0
		b.abrigo = 0.0


## Velocidade que esvazia as pernas da equipe exatamente na linha, com a ponta dividida por igual.
func ritmo_ideal(n: int) -> float:
	var v := 14.0
	while v < 21.0:
		var gasto := 0.0
		var tanque := 0.0
		var dur := dist / v
		for k in n:
			var b: Ciclo = c[k]
			var pot := 0.0
			for pos in n:
				b.abrigo = puxada_de_ar(pos)
				pot += b.pede(v)
			b.abrigo = 0.0
			gasto += maxf(0.0, pot / n * 1.03 - b.cp) * dur * esc
			tanque += b.w1 * 0.92 - 10500.0 * (b.m / 87.0)
		if gasto > tanque:
			break
		v += 0.02
	return v


static func puxada_de_ar(pos: int) -> float:
	return [0.0, 0.31, 0.375, 0.39][clampi(pos, 0, 3)]


## Quem tem mais motor puxa mais: de meia a uma volta e meia.
func _reparte() -> void:
	plano.clear()
	var media := 0.0
	for d: Dictionary in dote:
		media += (float(d["puxa"]) + float(d["resiste"])) / dote.size()
	for d: Dictionary in dote:
		var f := float(d["puxa"]) + float(d["resiste"]) - media
		plano.append(clampi(roundi(2.6 + f * 5.0), 1, 4))


func feito(k: int) -> float:
	return (c[k] as Ciclo).s - s0


## Metros da equipe: o terceiro ciclista (o último, na velocidade) é quem conta.
func metros() -> float:
	var l: Array = []
	for k in c.size():
		if not k in embora:
			l.append(feito(k))
	l.sort()
	l.reverse()
	if velocidade:
		return float(l[0]) if not l.is_empty() else dist
	return float(l[mini(2, l.size() - 1)])


func ponta() -> int:
	return int(fila[0])


func acabou() -> bool:
	return tempo >= 0.0


func folego_medio() -> float:
	var f := 0.0
	for k: int in fila:
		f += (c[k] as Ciclo).folego() / fila.size()
	return f


# ------------------------------------------------------------------ um passo

## cmd: solta (o bloco abriu e o ciclista foi), tudo, senta, troca, desce, ultima, lado, ataca, abre
func passo(dt: float, cmd: Dictionary) -> void:
	avisos.clear()
	t += dt
	if solta <= 0.0:
		return
	if not velocidade:
		for b: Ciclo in c:
			b.escala = 1.0 if tudo else esc
	if velocidade:
		_passo_vel(dt, cmd)
	else:
		_passo_pers(dt, cmd)
	var m0 := metros()
	while (parciais.size() + 1) * VOLTA * 0.5 <= m0 + 0.001 and parciais.size() < int(dist / VOLTA * 2.0 + 0.5):
		parciais.append(t - (m0 - (parciais.size() + 1) * VOLTA * 0.5) / 16.0)
	for k in c.size():
		if float(chega[k]) < 0.0 and feito(k) >= dist and not k in embora:
			chega[k] = t - (feito(k) - dist) / maxf((c[k] as Ciclo).v, 1.0)
	if tempo < 0.0:
		var l: Array = chega.filter(func(x: float) -> bool: return x >= 0.0)
		l.sort()
		if velocidade and float(chega[2]) >= 0.0:
			tempo = chega[2]
		elif not velocidade and l.size() >= 3:
			tempo = l[2]


## Segue a roda de quem está na frente, com a força que for preciso.
func _segue(k: int, na_frente: int, pos: int, dt: float, gap := RODA, pressa := 1.2) -> void:
	var b: Ciclo = c[k]
	var o: Ciclo = c[na_frente]
	var d := o.s - o.v * dt - b.s              # quem vai na frente já andou neste passo
	var tec := float(dote[k]["roda"])
	b.abrigo = Ciclo.roda(d, absf(o.x - b.x)) * [1.0, 0.76, 0.90, 0.94][clampi(pos, 0, 3)] * (0.93 + 0.10 * tec) * smoothstep(3.0, 9.0, o.v)
	var vt := maxf(0.0, o.v + clampf((d - gap) * pressa, -1.6, 2.4))
	var quer := maxf(0.0, b.pede(vt) + b.m * (vt - b.v) * 1.5 * maxf(b.v, 1.0))
	var freia := 0.0
	if b.v > vt + 0.10:
		quer = 0.0
		freia = clampf((b.v - vt) * 260.0, 0.0, 420.0)
	var mx := clampf(0.35 + 0.21 * b.v, 0.4, 2.6)
	b.lado = lerpf(b.lado, clampf((o.x - b.x) * 2.2, -mx, mx) if d > 1.3 else 0.0, minf(1.0, dt * 9.0))
	b.em_pe = 1.0 if tudo and b.v < 11.0 else 0.0
	b.anda(dt, 99999.0 if tudo and d > gap + 0.25 else quer, freia)


## A curva empurra a ponta para fora; quem cede para dentro da linha branca anda na faixa azul, que é lisa e mais lenta.
func _linha(f: Ciclo, dt: float, lado: float) -> void:
	f.lado = lerpf(f.lado, lado + 0.20 * Ciclo.curva(f.s) * smoothstep(8.0, 16.0, f.v), minf(1.0, dt * 8.0))
	if f.x < 0.06:
		f.x = maxf(f.x, -0.25)
		f.v = maxf(0.0, f.v - 1.1 * dt)
		avisos.append("azul")
	elif f.x > 3.2:
		f.lado = minf(f.lado, 0.0)


func _passo_pers(dt: float, cmd: Dictionary) -> void:
	var p := ponta()
	var f: Ciclo = c[p]
	tudo = tudo and bool(cmd.get("tudo", false)) and f.v < alvo
	f.abrigo = 0.0
	f.em_pe = 1.0 if tudo and f.v < 12.0 else 0.0
	_linha(f, dt, float(cmd.get("lado", 0.0)))
	var quer := 99999.0 if tudo else maxf(0.0, f.pede(alvo) + f.m * clampf(alvo - f.v, -1.0, 1.0) * 0.55 * maxf(f.v, 1.0))
	f.anda(dt, quer, clampf((f.v - alvo - 0.4) * 60.0, 0.0, 90.0))
	puxada += f.v * dt
	gasto_de[p] = float(gasto_de[p]) + f.v * dt
	for i in range(1, fila.size()):
		_segue(fila[i], fila[i - 1], i, dt)
	# as rodas não se atravessam
	for i in range(1, fila.size()):
		var a: Ciclo = c[fila[i - 1]]
		var b: Ciclo = c[fila[i]]
		if a.s - b.s < 1.86 and absf(a.x - b.x) < 0.4 and a.s > b.s:
			b.s = a.s - 1.86
			b.v = minf(b.v, a.v)
	if bool(cmd.get("ultima", false)) and fila.size() == 4 and ultima < 0 and fora < 0:
		ultima = p
		avisos.append("ultima")
	if bool(cmd.get("troca", false)) and fora < 0 and fila.size() > (3 if ultima == p else 2) and f.v > 9.0:
		_abre()
	if fora >= 0:
		_volta(dt, bool(cmd.get("desce", false)))


func _abre() -> void:
	fora = ponta()
	fora_t = 0.0
	descendo = false
	fila.pop_front()
	puxada = 0.0
	avisos.append("troca")


## Quem puxou sobe a curva, perde velocidade na altura e desce atrás do último.
func _volta(dt: float, desce: bool) -> void:
	fora_t += dt
	var b: Ciclo = c[fora]
	var u: Ciclo = c[fila[fila.size() - 1]]
	var d := u.s - b.s                                  # > 0: já ficou para trás do último
	b.abrigo = 0.0
	if ultima == fora:
		b.lado = lerpf(b.lado, clampf((4.6 - b.x) * 1.2, -1.0, 2.2), minf(1.0, dt * 6.0))
		b.anda(dt, 0.0, 15.0)
		if d > 14.0:
			embora.append(fora)
			fora = -1
			ultima = -2
		return
	if not descendo and desce and fora_t > 0.5:
		if d > 0.2:
			descendo = true
			var nota := clampf(1.0 - absf(d - 1.55) / 2.4, 0.0, 1.0)
			trocas.append(nota)
			avisos.append("cedo" if d < 0.75 else ("boa" if d < 2.7 else "tarde"))
			if d < 0.75:
				# desceu em cima da roda do último: precisa frear e fechar o buraco depois
				b.v -= 1.3
	if descendo:
		_segue(fora, fila[fila.size() - 1], fila.size(), dt, RODA, 1.0)
		if absf(b.x - u.x) < 0.30:
			fila.append(fora)
			fora = -1
		return
	b.lado = lerpf(b.lado, clampf((u.x + 2.7 - b.x) * 1.9, -2.4, 2.4), minf(1.0, dt * 6.0))
	b.anda(dt, b.pede(maxf(b.v, 5.0)) * 0.42)


# ------------------------------------------------------------------ velocidade por equipes

func _passo_vel(dt: float, cmd: Dictionary) -> void:
	var p := ponta()
	var f: Ciclo = c[p]
	var linha := (p + 1) * VOLTA
	f.abrigo = 0.0
	if p == 0:
		f.em_pe = 1.0 if bool(cmd.get("tudo", false)) else 0.0
	else:
		f.em_pe = 0.0
	_linha(f, dt, float(cmd.get("lado", 0.0)))
	if float(chega[2]) < 0.0:
		f.anda(dt, 99999.0)
	else:
		f.anda(dt, 0.0, 10.0)
	recuo = clampf(float(cmd.get("recuo", recuo)), RODA, 5.4)
	if bool(cmd.get("ataca", false)) and not ataque and fila.size() > 1:
		ataque = true
		avisos.append("ataca")
	for i in range(1, fila.size()):
		var k: int = fila[i]
		var b: Ciclo = c[k]
		var o: Ciclo = c[fila[i - 1]]
		var d := o.s - o.v * dt - b.s
		if i == 1 and ataque:
			# já vai a tudo, sugado pela roda; se encostar antes de o da frente abrir, tem de aliviar
			b.abrigo = Ciclo.roda(d, absf(o.x - b.x)) * (0.93 + 0.10 * float(dote[k]["roda"]))
			b.em_pe = 0.0
			b.lado = lerpf(b.lado, clampf((o.x - b.x) * 2.0, -1.5, 1.5), minf(1.0, dt * 8.0))
			var preso := d < 2.02 and absf(o.x - b.x) < 0.45
			b.anda(dt, b.pede(o.v) * 0.8 if preso else 99999.0, clampf((b.v - o.v) * 420.0, 0.0, 800.0) if preso else 0.0)
			if preso and b.v > o.v + 0.05:
				b.v = o.v
				if not "encosta" in avisos and feito(p) < linha:
					avisos.append("encosta")
		else:
			var g := recuo if i == 1 else 2.15
			_segue(k, fila[i - 1], i, dt, lerpf(0.4, g, smoothstep(1.5, 8.0, b.v)), 1.4)
	if fora >= 0:
		var b: Ciclo = c[fora]
		b.lado = lerpf(b.lado, clampf((3.8 - b.x) * 1.6, -1.0, 2.6), minf(1.0, dt * 9.0))
		b.anda(dt, 0.0, 8.0)
	if fila.size() > 1:
		var m := feito(p) - linha
		if bool(cmd.get("abre", false)) and m >= 0.0 or m > 17.0:
			_passa(m)


func _passa(m: float) -> void:
	saidas.append(m)
	if m > 15.0:
		infracao = true
		avisos.append("infracao")
	else:
		avisos.append("abre")
	if fora >= 0:
		embora.append(fora)
	fora = ponta()
	fila.pop_front()
	ataque = false


# ------------------------------------------------------------------ a cabeça da equipe

func pensa(dt: float) -> Dictionary:
	return _pensa_vel() if velocidade else _pensa_pers(dt)


func _pensa_pers(dt: float) -> Dictionary:
	var out := {}
	var p := ponta()
	var f: Ciclo = c[p]
	var resta := dist - metros()
	var frac := clampf(resta / dist, 0.0, 1.0)
	var habil := _h(p, "ritmo")
	out["tudo"] = f.v < alvo - 0.2
	# segue o plano; corrige pelo que sobra nas pernas de quem ainda está na fila
	var sobra := folego_medio() - (0.16 + 0.80 * frac)
	var meta := base * (1.0 + clampf(sobra * 0.10 * smoothstep(0.92, 0.75, frac), -0.05, 0.05))
	if resta < 260.0:
		meta = base * (1.0 + clampf(0.02 + 0.28 * (folego_medio() - 0.08), -0.02, 0.10))
	alvo = move_toward(alvo, meta, dt * 0.35)
	out["lado"] = clampf((0.26 + 0.14 * (1.2 - habil) * sin(t * 0.7 + float(erro[p])) - f.x) * 1.6, -1.2, 1.0)
	# troca na entrada da curva, quando já fez a sua parte
	var u := fposmod(f.s, VOLTA * 0.5)
	var meias := puxada / (VOLTA * 0.5)
	var devo := float(plano[p]) - 0.35
	if f.folego() < 0.16:
		devo = 0.4
	if meias >= devo and u > 3.0 + 5.0 * absf(float(erro[p])) * (1.2 - habil) and u < 45.0 and resta > 210.0 and f.v > alvo - 1.2:
		out["troca"] = true
	if fila.size() == 4 and ultima < 0 and fora < 0 and resta < dist * 0.42 and resta > 350.0 and _mais_fraco() == p and f.folego() < 0.30 + 0.2 * frac:
		out["ultima"] = true
	if fora >= 0 and not descendo:
		if fora_t < dt * 1.5:
			_dn = 1.50 + sorte.randfn(0.0, 0.85) * (1.20 - _h(fora, "roda"))
		out["desce"] = (c[fila[fila.size() - 1]] as Ciclo).s - (c[fora] as Ciclo).s >= _dn
	return out


func _mais_fraco() -> int:
	var pior := 0
	for k in c.size():
		if (c[k] as Ciclo).folego() < (c[pior] as Ciclo).folego():
			pior = k
	return pior


func _pensa_vel() -> Dictionary:
	var out := {}
	var p := ponta()
	var f: Ciclo = c[p]
	var falta := (p + 1) * VOLTA - feito(p)
	out["lado"] = clampf((0.28 + 0.14 * (1.2 - _h(p, "frio")) * sin(t * 0.9 + float(erro[p])) - f.x) * 1.6, -1.5, 1.0)
	out["tudo"] = p == 0 and f.v < 15.2 + float(erro[0]) * 2.4 * (1.2 - _h(0, "frio"))
	if fila.size() > 1:
		var k: int = fila[1]
		out["recuo"] = clampf(3.5 + float(erro[k]) * 0.75 * (1.35 - _h(k, "ritmo")), 2.0, 4.9) if falta < 150.0 else RODA + 0.1
		var arranque := 58.0 + 14.0 * (float(out["recuo"]) - 3.0) + float(erro[k]) * 30.0 * (1.20 - _h(k, "roda"))
		out["ataca"] = falta < arranque
		out["abre"] = falta < -(2.0 + 5.0 * absf(float(erro[p])) * (1.25 - _h(p, "frio")))
	return out


## A corrida inteira fora da tela, com a mesma conta e um passo maior.
func corre(reacao: float) -> float:
	solta = reacao
	t = reacao
	var dt := 1.0 / 20.0
	while tempo < 0.0 and t < 260.0:
		passo(dt, pensa(dt))
	return tempo
