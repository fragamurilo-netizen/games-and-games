extends RefCounted
## Um surfista da bateria. A mesma física e os mesmos comandos servem a quem joga, ao rival e às outras baterias.
##
## Na parede tudo é medido no referencial da onda: `v` é a velocidade da prancha, `psi` o rumo dela (0 corre para o ombro,
## +90° sobe, -90° desce, ±180° volta para a espuma) e `col` a altura no perfil. A gravidade puxa parede abaixo, a água que
## sobe empurra o trilho para a frente, a curva gasta, e estender as pernas quando a parede aperta (N alto) devolve velocidade.

const G := 9.81
const Praia := preload("res://scripts/sports/surf_mar.gd")
static var TRACO := OS.has_environment("TRACO")
const POP := -0.12                 # fase da onda em que ficar de pé rende mais

var g: Object                      # a prova (Surfing)
var i := 0
var s: AguaSurf
var mar: AguaMar
var par: RefCounted                # o outro da bateria
var rng := RandomNumberGenerator.new()
var modo := "senta"                # senta, entra, onda, ar, caldo, volta
var mt := 0.0
var d := 1.0                       # lado para onde a onda corre
var o: AguaMar.Onda
var passou := {}
var x := 0.0
var z := -150.0
var remo := 0.0                    # força da remada na onda (0..1)
var inp := {"dir": Vector2.ZERO, "a": false, "b": false, "x": false}
var _antes := {"a": false, "x": false}
# na onda
var col := 140.0
var v := 0.0
var psi := 0.0
var om := 0.0
var perna := 0.0                   # 0 estendida, 1 encolhida
var bal := 1.0
var ride := 0.0
var p := -1.0                      # fase da onda no lugar dele
var alto := 0.5                    # 0 base, 1 lábio
var topo := 90.0
var face := 2.0                    # altura da onda ali (m)
var gap := 6.0                     # metros à frente do lugar em que o lábio toca a água
var xq := 0.0
var estouro := 0.0
var est_dir := 0.0
var carga := 0.0
var na_boca := 0.0                 # tempo por cima do lábio sem cair
var flo := -1.0                    # floater em curso (s) e duração
var flo_dur := 1.0
var tubo := 0.0
var tubo_fundo := 0.0
var tubo_total := 0.0
var moves: Array = []
var vmax := 0.0
var soma_v := 0.0
var lento := 0.0
var critico := false               # descida já no limite
var drop_q := 0.0
# giro em curso
var gi_ang := 0.0
var gi_v := 0.0
var gi_alto := 0.0
var gi_gap := 99.0
var gi_a := false
var gi_n := 0.0
var gi_p := -1.0
var cavada := 0.0                  # qualidade da última curva de base
var volta_t := -9.0                # quando fez o último cutback
# aéreo
var h := 0.0
var vh := 0.0
var rot := 0.0
var vrot := 0.0
var ar_t := 0.0
var ar_dur := 1.0
var ar_col := 100.0
var garra := 0.0
var ar_v := 0.0
# regras
var pen := false                   # interferência nesta onda
var sai_t := -1.0                  # tempo que tem para sair da onda do outro
var fora_t := 0.0                  # quanto falta para voltar ao pico
var ultima := 0.0
var fim_txt := ""
# robô
var alvo: AguaMar.Onda
var pensa := 0.0
var ex := 0.0
var ez := 0.0
var ep := 0.0
var fase := "desce"
var vai_tubo := false
var mira := 0.85
var foge := false
var quer := ""
var palpite := {}
# atributos lidos uma vez
var kr := 1.0
var kv := 1.0
var km := 1.0
var ka := 1.0
var kt := 1.0
var kf := 1.0
var plano := 0.0


func nasce(jogo: Object, idx: int, mar_: AguaSurf, sd: int) -> void:
	g = jogo
	i = idx
	s = mar_
	mar = s.mar
	d = mar.lado
	rng.seed = sd * 977 + idx * 131
	kr = g.dom(i, "remada_surfe")
	kv = g.dom(i, "velocidade_onda")
	km = g.dom(i, "manobras")
	ka = g.dom(i, "aereos")
	kt = g.dom(i, "tubo")
	kf = g.dom(i, "fluidez")
	plano = g.athlete_plan(i)
	x = rng.randf_range(-8.0, 8.0)
	z = mar.z_pico + rng.randf_range(-6.0, 2.0)
	no_pico()


## Chegou (ou voltou) à espera: o que já passou dali não conta.
func no_pico() -> void:
	modo = "senta"
	mt = 0.0
	remo = 0.0
	o = null
	alvo = null
	pensa = 0.0
	sai_t = -1.0
	pen = false
	for w in mar.ondas:
		if w.zc > z - 9.0:
			passou[w.id] = true


func na_onda() -> bool:
	return modo == "onda" or modo == "ar"


func passo(dt: float) -> void:
	mt += dt
	var bate_a: bool = bool(inp["a"]) and not bool(_antes["a"])
	var bate_x: bool = bool(inp["x"]) and not bool(_antes["x"])
	var solta_a: bool = not bool(inp["a"]) and bool(_antes["a"])
	match modo:
		"senta": _agua(dt)
		"entra": _entra(dt, bate_a)
		"onda": _onda(dt, bate_a, solta_a, bate_x)
		"ar": _ar(dt)
		"caldo", "volta":
			fora_t -= dt
			z += (2.2 if mt < 2.0 else 0.4) * dt
			if fora_t <= 0.0:
				x = clampf(rng.randf_range(-6.0, 6.0), -20.0, 20.0)
				z = mar.z_pico + rng.randf_range(-5.0, 3.0)
				no_pico()
				g.voltou(self)
	_antes["a"] = inp["a"]
	_antes["x"] = inp["x"]


# ------------------------------------------------------------------ na espera

func _agua(dt: float) -> void:
	var dr: Vector2 = inp["dir"]
	var vm := 2.3 + 1.1 * kr
	if bool(inp["a"]):
		remo = move_toward(remo, 1.0, dt / lerpf(1.55, 0.95, kr))
		x += dr.x * 0.9 * dt
		z += remo * 2.1 * dt
	else:
		remo = move_toward(remo, 0.0, dt * 1.6)
		x += dr.x * vm * dt
		z += (-dr.y * vm + 0.12) * dt
	x = clampf(x, -44.0, 44.0)
	z = clampf(z, mar.z_pico - 34.0, mar.z_pico + 30.0)
	for k in mini(mar.ondas.size(), 5):
		var w := mar.ondas[k]
		if passou.has(w.id):
			continue
		if w.zc < z - 30.0:
			break
		var e := mar.estado(w, x)
		var q := AguaPerfis.ponto(e.cam, e.p, 150.0)
		if w.zc + q.x * e.H * e.st >= z:
			passou[w.id] = true
			_chegou(w, e)
			break


func _chegou(w: AguaMar.Onda, e: AguaMar.Est) -> void:
	if e.p > 0.62 and e.H * e.A > 0.8:
		# já quebrou por fora dele: joelhinho passa por baixo, senão leva o caldo
		if bool(inp["b"]):
			z += 4.0
			g.aviso(self, "JOELHINHO", 0)
		else:
			z += 9.0
			remo = 0.0
			_antes["a"] = true
			g.aviso(self, "TOMOU A SÉRIE NA CABEÇA", 2)
			modo = "caldo"
			mt = 0.0
			fora_t = 3.2
		return
	if remo < 0.28:
		return
	var precisa := lerpf(0.26, 1.02, smoothstep(-0.10, -1.15, e.p))
	if remo * (0.86 + 0.30 * kr) < precisa or e.H * e.A < 0.7:
		remo *= 0.4
		g.perdeu_remada(self)
		return
	o = w
	modo = "entra"
	mt = 0.0
	col = 150.0
	d = mar.lado
	psi = -0.4
	v = 3.0
	xq = Praia.pico_de(o)
	gap = 6.0
	p = e.p
	g.pegou(self)


# ------------------------------------------------------------------ descida

func _entra(dt: float, bate_a: bool) -> void:
	var e := mar.estado(o, x)
	p = e.p
	topo = s.topo(e)
	face = e.H * e.A
	col = move_toward(col, topo + 24.0, dt * 60.0)
	x += d * 1.7 * dt
	if bate_a and mt > 0.10:
		var jan: float = 0.36 * g.ease_k()
		drop_q = clampf(1.0 - absf(p - POP) / jan, 0.0, 1.0)
		var dr: Vector2 = inp["dir"]
		var anda := dr.x * d
		modo = "onda"
		mt = 0.0
		ride = 0.0
		moves = []
		tubo = 0.0
		tubo_total = 0.0
		tubo_fundo = 0.0
		vmax = 0.0
		soma_v = 0.0
		lento = 0.0
		estouro = 0.0
		flo = -1.0
		gi_ang = 0.0
		cavada = 0.0
		om = 0.0
		pen = false
		critico = p > 0.0
		# cedo demais a prancha ainda não anda; tarde demais a parede já caiu
		v = lerpf(3.6, 6.0, clampf((p + 0.75) / 0.6, 0.0, 1.0)) + 0.5 * drop_q
		bal = clampf(0.55 + 0.45 * drop_q - 0.5 * maxf(p - 0.12, 0.0) / 0.3 * (1.2 - 0.5 * kf), 0.12, 1.0)
		psi = -0.55 if anda > 0.35 else -1.05
		perna = 0.9
		g.ficou_de_pe(self)
	elif p > 0.36:
		cai("FOI JUNTO COM O LÁBIO")


# ------------------------------------------------------------------ na parede

func _onda(dt: float, bate_a: bool, solta_a: bool, bate_x: bool) -> void:
	ride += dt
	var e := mar.estado(o, x)
	p = e.p
	face = e.H * e.A
	topo = s.topo(e)
	_acha_quebra()
	var sx := e.H * e.st
	var sy := e.H * e.A
	var c0 := AguaPerfis.ponto(e.cam, e.p, col)
	var c1 := AguaPerfis.ponto(e.cam, e.p, maxf(col - 5.0, 80.0))
	var c2 := AguaPerfis.ponto(e.cam, e.p, col + 5.0)
	var a1 := Vector2((c0.x - c1.x) * sx, (c1.y - c0.y) * sy)      # para cima da parede
	var a2 := Vector2((c2.x - c0.x) * sx, (c0.y - c2.y) * sy)
	var ds := maxf(a1.length() + a2.length(), 0.05)
	var mcol := ds / 10.0
	var seno := clampf((a1.y + a2.y) / ds, -0.4, 1.0)
	var curva := wrapf(a1.angle() - a2.angle(), -PI, PI) / (ds * 0.5)
	alto = clampf((200.0 - col) / maxf(200.0 - topo, 10.0), 0.0, 1.15)
	var dr: Vector2 = inp["dir"]
	var w := clampf(dr.x * d, -1.0, 1.0)      # peso: + pé da frente, - pé de trás
	var r := clampf(dr.y, -1.0, 1.0)          # trilho: + para dentro da parede
	var ba := bool(inp["a"])
	var bb := bool(inp["b"])
	if flo >= 0.0:
		_floater(dt)
		return
	# pernas: encolher guarda, estender contra a parede que aperta devolve velocidade
	var np := clampf(perna + (4.6 if ba or bb else -7.5) * dt, 0.0, 1.0)
	var dp := np - perna
	perna = np
	var vs := v * sin(psi)
	var n := clampf(G * sqrt(maxf(1.0 - seno * seno, 0.02)) + vs * vs * curva, 0.0, 34.0)
	carga = lerpf(carga, Vector2(n, v * om).length(), 1.0 - exp(-dt * 14.0))
	if dp < 0.0 and alto < 0.72 and estouro <= 0.0:
		v += carga * 0.34 * -dp * lerpf(0.75, 1.15, kv) / maxf(v, 4.0)
	elif dp > 0.0:
		v -= n * 0.07 * dp / maxf(v, 4.0)
	# rumo pedido pelo trilho e pelo peso
	var alvo_psi := 0.0
	if estouro > 0.0:
		estouro -= dt
		alvo_psi = est_dir
	elif absf(r) > 0.25:
		var k := lerpf(1.38, 0.66, clampf(w, 0.0, 1.0)) if w > 0.0 else lerpf(1.38, 2.65, clampf(-w, 0.0, 1.0))
		alvo_psi = signf(r) * k * minf(absf(r) * 1.15, 1.0)
	elif alto > 0.90:
		alvo_psi = -0.25                    # perto do lábio a prancha pede para descer
	var agil := (0.90 + 0.20 * km) * (1.0 - 0.10 * plano)
	var alat := G * (2.25 + 0.55 * maxf(-w, 0.0) - 0.45 * maxf(w, 0.0)) * agil * (1.75 if estouro > 0.0 else 1.0)
	var wmax := minf(alat / maxf(v, 3.0), 7.0)
	om = move_toward(om, clampf((alvo_psi - psi) * 7.0, -wmax, wmax), wmax * dt * 9.0)
	psi = clampf(psi + om * dt, -2.85, 2.5)
	# forças ao longo da prancha
	var cp := cos(psi)
	var acc := -G * seno * sin(psi) * (0.52 if psi > 0.0 else 1.0)
	acc += G * (0.52 + 0.05 * plano) * maxf(seno, 0.0) * cp * cp * (1.0 if cp > 0.0 else 0.3)
	acc += 1.3 * maxf(w, 0.0) - 2.4 * maxf(-w, 0.0) * (1.0 if absf(r) < 0.3 else 0.35)
	acc -= 0.12 * v + 0.0335 * (1.0 - 0.05 * plano) * v * v
	acc -= absf(om) * v * 0.075 * (1.25 - 0.35 * kf)
	if bb:
		acc -= 4.6 if psi < 0.5 else 2.0      # mão na parede: freia para o tubo
	if p > 1.8:
		acc -= 3.0
	v = clampf(v + acc * dt, 0.6, 13.5)
	vmax = maxf(vmax, v)
	soma_v += v * dt
	# anda; devagar, a água que sobe leva a prancha para cima
	x += v * cp * d * dt
	var leva := 1.5 * clampf(1.0 - v / 6.0, 0.0, 1.0) * maxf(seno, 0.0)
	col -= (v * sin(psi) + leva) * dt / maxf(mcol, 0.012)
	if col > 211.0:
		col = 211.0
		if psi < 0.0:
			psi = move_toward(psi, 0.0, dt * 3.0)
			v -= 2.0 * dt
	_giro(dt)
	# comandos de manobra
	var topo_ok := alto > 0.62 and psi > 0.12
	if estouro <= 0.0:
		if bate_x or (bool(inp["x"]) and topo_ok):
			if alto > 0.74 and psi > 0.45 and v > 6.4 and p < 0.75:
				_decola(w)
				return
			elif bate_x:
				g.dica(self, "O AÉREO PEDE VELOCIDADE E O LÁBIO")
		if topo_ok and (bate_a or (solta_a and perna > 0.45)):
			if w > 0.35 and (p > 0.05 or _seca_a_frente()) and alto > 0.7:
				flo = 0.0
				flo_dur = lerpf(0.75, 1.25, clampf((v - 6.0) / 4.5, 0.0, 1.0))
				gi_ang = 0.0
				g.efeito(self, 0.5)
				return
			gi_a = true
			estouro = 0.55
			est_dir = -2.6 if w < -0.35 else -1.25
			perna = maxf(perna, 0.55)
			g.efeito(self, 0.7 + 0.5 * clampf((v - 6.0) / 4.0, 0.0, 1.0))
	# o alto da parede
	if col < topo + 1.0:
		if p > 0.22:
			na_boca += dt
			bal -= dt * 1.7
			col = topo + 1.0
			if na_boca > 0.55:
				cai("O LÁBIO JOGOU VOCÊ")
				return
		elif psi > 0.9 and r > 0.5 and estouro <= 0.0:
			na_boca += dt
			col = topo + 1.0
			if na_boca > 0.16:
				acaba("Saiu por cima")
				return
		else:
			col = topo + 1.0
			if psi > 0.0:
				psi = move_toward(psi, -0.15, dt * 5.0)
				v -= 2.5 * dt
	else:
		na_boca = maxf(0.0, na_boca - dt * 2.0)
	if TRACO and i == g.me and int(ride / 0.15) != int((ride - dt) / 0.15):
		print("   r %.2f gap %5.1f alto %.2f psi %4.0f v %4.1f p %5.2f cam %.1f perna %.1f bal %.2f dir (%.1f,%.1f) %s%s%s %s/%s N %.0f s %.2f" % [ride, gap, alto, rad_to_deg(psi), v, p, e.cam, perna, bal, w, r, "a" if ba else "-", "b" if bb else "-", "x" if bool(inp["x"]) else "-", fase, quer, carga, seno])
	_tubo(dt, e, w, bb)
	# equilíbrio
	var maral := maxf(-mar.vento, 0.0)
	var perde := maral * 0.011 * v * (1.15 - 0.4 * kf)
	if p > 1.72 and gap < 0.0:
		perde += 1.5
	elif gap < -1.0 and tubo <= 0.0:
		perde += 0.8
	if v < 3.2:
		perde += 0.35
	if estouro > 0.0 and gap < 1.5 and p > 0.1:
		perde += 0.5
	bal = minf(1.0, bal + (0.20 + 0.12 * kf + 0.10 * Ctl.aid(Ctl.Aid.BALANCE) * float(i == g.me) - perde / g.ease_k()) * dt)
	if bal <= 0.0:
		cai("ENGOLIDO PELA ESPUMA" if p > 1.0 else "PERDEU O TRILHO")
		return
	# fim da onda
	lento = lento + dt if v < 2.6 else 0.0
	if sai_t >= 0.0:
		sai_t -= dt
		if sai_t < 0.0 and not pen:
			g.interferencia(self)
		elif r > 0.4 or bb and r >= 0.0 and ride > 0.6:
			acaba("Largou a onda do outro")
			return
	if face < 0.78 or absf(x) > 118.0 or ride > 26.0 or lento > 1.1 or gap > 36.0:
		acaba("Onda completa" if lento <= 1.1 else "Perdeu a onda")


## Avança a marca do ponto em que o lábio toca a água (nunca volta, então custa pouco).
func _acha_quebra() -> void:
	for k in 40:
		if mar.estado(o, xq).p < 1.0 or absf(xq) > 150.0:
			break
		xq += d * 0.5
	gap = (x - xq) * d


## A seção logo à frente já está caindo?
func _seca_a_frente() -> bool:
	return mar.estado(o, x + d * 6.0).p > 0.15


## Acompanha a curva em curso e, quando ela acaba, diz o que foi.
func _giro(dt: float) -> void:
	if absf(om) > 0.35 and (gi_ang == 0.0 or signf(om) == signf(gi_ang)):
		if gi_ang == 0.0:
			gi_v = v
			gi_alto = alto
			gi_gap = gap
			gi_n = 0.0
			gi_p = p
		gi_ang += om * dt
		gi_alto = maxf(gi_alto, alto)
		gi_gap = minf(gi_gap, gap)
		gi_n = maxf(gi_n, carga)
		gi_p = maxf(gi_p, p)
		return
	if gi_ang == 0.0:
		return
	var ang := rad_to_deg(gi_ang)
	var com_a := gi_a
	gi_ang = 0.0
	if ang > 60.0:
		# curva de base: prepara a próxima; vinda de um cutback, é a volta na espuma
		cavada = clampf((gi_v - 5.5) / 5.0, 0.0, 1.0) * clampf(ang / 115.0, 0.3, 1.0)
		if ride - volta_t < 1.6 and gi_gap < 4.5 and not moves.is_empty() and moves[-1]["nome"] == "Cutback":
			moves[-1]["nota"] = minf(float(moves[-1]["nota"]) + 1.3, 9.0)
			moves[-1]["nome"] = "Cutback com volta na espuma"
			g.manobra(self, moves[-1])
			volta_t = -9.0
		return
	gi_a = false
	if ang > -62.0 or gi_alto < 0.42:
		return
	var vel := clampf((gi_v - 4.8) / 5.6, 0.0, 1.1)
	var pocket := clampf(1.0 - (gi_gap - 3.0) / 11.0, 0.0, 1.0)      # perto do lábio vale mais
	var raio := clampf((gi_n - 14.0) / 22.0, 0.0, 1.0)                # curva apertada e com força
	var tam := clampf(face / mar.altura, 0.5, 1.1)
	if ang < -118.0 and pocket < 0.75:
		var q := 0.40 * vel + 0.30 * clampf(-ang / 180.0, 0.0, 1.0) + 0.30 * raio
		volta_t = ride
		_marca("Cutback", (2.4 + 4.6 * q) * tam)
	elif com_a and gi_alto > 0.80:
		var q := 0.36 * vel + 0.26 * pocket + 0.20 * raio + 0.18 * cavada
		if gi_p > 0.0:
			q += 0.10
		_marca("Batida" if -ang > 105.0 or pocket > 0.6 else "Rasgada", (2.6 + 6.0 * q) * tam)
	else:
		var q := 0.42 * vel + 0.18 * pocket + 0.25 * raio + 0.15 * cavada
		_marca("Rasgada" if gi_alto > 0.6 else "Curva de trilho", (1.6 + 5.0 * q) * tam * (1.0 if gi_alto > 0.6 else 0.72))
	cavada = 0.0


func _marca(nome: String, nota: float) -> void:
	var rep := 0
	for m: Dictionary in moves:
		if str(m["nome"]).begins_with(nome):
			rep += 1
	nota *= pow(0.80, rep)          # variedade: repetir vale menos
	var m := {"nome": nome, "nota": clampf(nota, 0.5, 10.0), "t": ride}
	moves.append(m)
	g.manobra(self, m)


# ------------------------------------------------------------------ floater, tubo, aéreo

## Por cima da seção que fecha: a prancha anda no teto do lábio e cai com ele.
func _floater(dt: float) -> void:
	flo += dt
	x += v * 0.92 * d * dt
	v = maxf(v - 1.5 * dt, 3.0)
	om = 0.0
	psi = move_toward(psi, -0.1, dt * 3.0)
	alto = 1.0
	col = move_toward(col, 74.0, dt * 90.0)
	if flo < flo_dur:
		return
	# pouso junto com a espuma: pernas encolhidas seguram
	var solta := float(flo)
	flo = -1.0
	var e := mar.estado(o, x)
	topo = s.topo(e)
	col = topo + 26.0
	psi = -0.9
	var macio := perna > 0.5 or bool(inp["b"]) or bool(inp["a"])
	bal -= (0.24 if macio else 0.62) * (1.2 - 0.4 * kf) / g.ease_k()
	perna = 1.0
	v += 1.2
	var secao := clampf(e.p / 0.8 + 0.35, 0.0, 1.0)
	g.efeito(self, 0.9)
	if bal <= 0.0:
		cai("CAIU COM A SEÇÃO")
		return
	_marca("Floater", (1.8 + 2.4 * secao + 1.6 * clampf((solta - 0.7) / 0.5, 0.0, 1.0)) * clampf(face / mar.altura, 0.5, 1.1))


## Tubo: o lábio já passou por cima e ainda não fechou. Freia com a mão, acelera com o pé da frente.
func _tubo(dt: float, e: AguaMar.Est, _w: float, _bb: bool) -> void:
	var dentro := p > 0.42 and p < 1.88 and e.cam > 1.35 and col > topo + 4.0 and col < 190.0
	if dentro:
		if tubo <= 0.0:
			tubo_fundo = 0.0
			g.entrou_no_tubo(self)
		tubo += dt if p > 0.72 else dt * 0.25        # coberto de verdade só depois da boca
		tubo_fundo = maxf(tubo_fundo, p)
		if perna < 0.35:
			bal -= dt * 0.9 / g.ease_k()          # de pé, o teto bate na cabeça
		if p > 1.5:
			bal -= dt * lerpf(0.75, 0.40, kt) / g.ease_k()      # espuma que persegue
	elif tubo > 0.0:
		if p <= 0.42:
			_fecha_tubo(true)
		elif p >= 1.88:
			tubo_total += tubo
			var t0 := tubo
			tubo = 0.0
			if t0 > 0.3:
				cai("O TUBO FECHOU")


func _fecha_tubo(saiu: bool) -> void:
	var t0 := tubo
	tubo = 0.0
	if t0 < 0.45:
		return
	tubo_total += t0
	var cam := clampf((mar.estado(o, x).cam - 1.3) / 1.4, 0.0, 1.0)
	var q := 1.6 + 2.2 * minf(t0, 1.5) + 0.95 * clampf(t0 - 1.5, 0.0, 2.5) + 1.3 * clampf(tubo_fundo - 0.7, 0.0, 0.9) + 0.5 * cam
	if saiu:
		_marca("Tubo", minf(q * clampf(face / mar.altura, 0.6, 1.08), 10.0))


func _decola(w: float) -> void:
	modo = "ar"
	ar_t = 0.0
	h = 0.05
	ar_v = v
	var ajuda := 1.0 + clampf(-mar.vento, -3.0, 4.0) * 0.03      # vento maral segura a prancha no pé
	vh = clampf(v * sin(psi) * 0.56 * (0.86 + 0.24 * ka) * ajuda * (1.0 + 0.10 * perna), 2.4, 6.4)
	ar_dur = 2.0 * vh / G
	ar_col = maxf(col, topo)
	rot = 0.0
	vrot = 0.0
	garra = 0.0
	gi_ang = 0.0
	estouro = 0.0
	est_dir = signf(w) if absf(w) > 0.3 else 0.0
	perna = 0.2
	g.decolou(self)


func _ar(dt: float) -> void:
	ride += dt
	ar_t += dt
	vh -= G * dt
	h += vh * dt
	x += ar_v * 0.62 * d * dt
	var dr: Vector2 = inp["dir"]
	# o corpo comanda o giro: a alavanca torce, soltar trava
	var quer_v := clampf(dr.x * d, -1.0, 1.0) * lerpf(330.0, 455.0, ka)
	vrot = move_toward(vrot, quer_v, dt * lerpf(1500.0, 2300.0, ka))
	rot += vrot * dt
	if bool(inp["b"]):
		garra += dt
	perna = move_toward(perna, 1.0, dt * 3.0)
	var e := mar.estado(o, x)
	p = e.p
	face = e.H * e.A
	topo = s.topo(e)
	_acha_quebra()
	alto = 1.0
	if h > 0.0:
		return
	# pouso
	h = 0.0
	modo = "onda"
	var volta := absf(rot)
	var certo := roundf(volta / 180.0) * 180.0
	var erro := absf(volta - certo)
	var reverso := int(roundf(volta / 180.0)) % 2 == 1
	var alto_m := ar_dur * ar_dur * G / 8.0
	var macio := bool(inp["a"]) or bool(inp["b"])
	bal -= (erro / 62.0 + 0.12 * alto_m + (0.0 if macio else 0.26) + (0.14 if reverso else 0.0) + (0.4 if p > 0.7 else 0.0)) * (1.15 - 0.45 * ka) / g.ease_k()
	col = topo + 20.0
	psi = -0.75
	v = ar_v * 0.86
	om = 0.0
	g.efeito(self, 1.0)
	if erro > 62.0 or bal <= 0.0:
		cai("CAIU NA VOLTA")
		return
	var graus := int(certo)
	var nome := "Aéreo" if graus == 0 else ("Aéreo reverso" if graus == 180 else "Aéreo %d" % graus)
	var q := 4.6 + 1.5 * clampf(alto_m, 0.0, 2.2) + float({0: 0.0, 180: 0.8, 360: 2.3, 540: 3.4}.get(mini(graus, 540), 3.4)) - 1.6 * erro / 62.0
	if garra > 0.25:
		q += 0.5
		nome += " com pegada"
	_marca(nome, q * clampf(face / mar.altura + 0.1, 0.7, 1.08))


# ------------------------------------------------------------------ fim da onda e nota

func acaba(txt: String) -> void:
	if tubo > 0.0:
		_fecha_tubo(p < 1.2)
	fim_txt = txt
	modo = "volta"
	mt = 0.0
	fora_t = 4.6 + (absf(x) + maxf(zc_dist(), 0.0)) * lerpf(0.035, 0.022, kr)
	z = o.zc + 1.0
	g.terminou(self, true)


func cai(txt: String) -> void:
	fim_txt = txt
	modo = "caldo"
	mt = 0.0
	fora_t = 5.6 + 0.9 * face + (absf(x) + maxf(zc_dist(), 0.0)) * lerpf(0.035, 0.022, kr)
	z = o.zc + 1.5
	flo = -1.0
	g.terminou(self, false)


func zc_dist() -> float:
	return o.zc - mar.z_pico if o != null else 0.0


## Nota da onda antes dos juízes: a manobra mais difícil pesa mais; tamanho, variedade, velocidade e completar também contam.
func nota_crua(inteira: bool) -> float:
	if moves.is_empty():
		return clampf(0.3 + 0.09 * ride, 0.1, 1.8) * (1.0 if inteira else 0.6)
	var l: Array = moves.map(func(m: Dictionary) -> float: return float(m["nota"]))
	l.sort()
	l.reverse()
	var pesos := [0.66, 0.20, 0.12, 0.07, 0.04, 0.03]
	var n := 0.0
	for k in mini(l.size(), 6):
		n += float(l[k]) * float(pesos[k])
	var tipos := {}
	for m: Dictionary in moves:
		tipos[str(m["nome"]).get_slice(" ", 0)] = true
	n += 0.16 * (tipos.size() - 1)
	n += 0.25 * drop_q * (1.6 if critico else 1.0)
	n += clampf((soma_v / maxf(ride, 1.0) - 7.0) * 0.15, -0.4, 0.4)
	n *= lerpf(0.86, 1.05, clampf((mar.altura * o.forca - 1.3) / 1.8, 0.0, 1.0))
	return clampf(n if inteira else n * 0.74, 0.1, 10.0)


# ------------------------------------------------------------------ cabeça do robô (rivais e teste)

func pensa_e_joga(dt: float) -> void:
	inp["dir"] = Vector2.ZERO
	inp["a"] = false
	inp["b"] = false
	inp["x"] = false
	match modo:
		"senta": _ia_espera(dt)
		"entra":
			inp["a"] = p > POP + ep and mt > 0.14
			inp["dir"] = Vector2(d if Praia.tipo_de(o) != "cava" or i % 2 == 0 else 0.0, 0)
		"onda": _ia_onda(dt)
		"ar":
			var falta := vh / G + sqrt(maxf(vh * vh + 2.0 * G * h, 0.0)) / G
			var meta := 360.0 if quer == "360" else (180.0 if quer == "180" else 0.0)
			if absf(rot) + absf(vrot) * 0.10 < meta and falta > 0.08:
				inp["dir"] = Vector2(d, 0)
			inp["b"] = true


func habil() -> float:
	return clampf(0.5 * km + 0.3 * kf + 0.2 * kv, 0.05, 1.05)


func _ia_espera(dt: float) -> void:
	pensa -= dt
	var firme := alvo != null and not passou.has(alvo.id) and mar.quando(alvo, x, -0.52) - mar.t < 3.2
	if pensa <= 0.0 and not firme:
		pensa = 0.45
		var nova := _ia_escolhe()
		if nova != alvo:
			alvo = nova
			var ler: float = g.dom(i, "onda")
			var sol := 1.15 - ler
			ex = rng.randfn(0.0, 3.6 * sol)
			ez = rng.randfn(0.0, 2.6 * sol)
			ep = rng.randfn(0.0, 0.20 * (1.2 - habil())) * float(g.byd(1.25, 1.0, 0.8))
	var tx := 0.0
	var tz := mar.z_pico - 3.0
	var eta := 99.0
	if alvo != null:
		tx = Praia.pico_de(alvo) + d * Praia.ENTRADA + ex
		tz = s.espera_z(alvo, tx) + ez
		eta = mar.quando(alvo, x, -0.52) - mar.t
	inp["dir"] = Vector2(clampf((tx - x) * 0.8, -1, 1), clampf((z - tz) * 0.8, -1, 1))
	if alvo != null and eta < lerpf(1.95, 1.45, kr) and eta > -1.2:
		# quem não tem a preferência desiste se o dono da vez remou na mesma onda
		var pref: int = g.preferencia(self)
		var pk := Praia.pico_de(alvo)
		var por_dentro: bool = absf(par.x - pk) < absf(x - pk)
		if par.modo == "senta" and par.remo > 0.12 and (pref == 2 or (pref == 0 and por_dentro and remo < par.remo + 0.1)):
			alvo = null
			pensa = 1.2
			return
		inp["a"] = true
	for k in mini(mar.ondas.size(), 3):
		var w := mar.ondas[k]
		if not passou.has(w.id) and w.zc > z - 9.0 and mar.estado(w, x).p > 0.5:
			inp["b"] = true


## Escolhe a onda como um surfista: promessa que enxerga, tempo que resta, quem tem a preferência e o que vem atrás.
func _ia_escolhe() -> AguaMar.Onda:
	var ler: float = g.dom(i, "onda")
	var resta: float = g.resta()
	var feitas: int = g.marks[i].size()
	var melhor: AguaMar.Onda = null
	var mv := -9.0
	var limiar := 0.74 - 0.10 * float(feitas == 0) - 0.42 * clampf(1.0 - resta / 0.30, 0.0, 1.0) * float(feitas < 2) - 0.12 * float(feitas < 2)
	var pref: int = g.preferencia(self)
	for k in mini(mar.ondas.size(), 6):
		var w := mar.ondas[k]
		if passou.has(w.id):
			continue
		var eta := mar.quando(w, x, -0.52) - mar.t
		if eta < 1.6 or eta > 26.0:
			continue
		if not palpite.has(w.id):
			palpite[w.id] = rng.randfn(0.0, 0.34 * (1.1 - ler)) * float(g.byd(1.2, 1.0, 0.7))
		var val := float(s.promessa(w)) + float(palpite[w.id])
		if absf(Praia.pico_de(w) - x) > eta * 3.4:
			val -= 0.4
		if pref == 2 and par.modo == "senta" and float(s.promessa(w)) > 0.72:
			val -= 0.30            # essa o outro vai querer
		if val < limiar:
			continue
		val -= eta * 0.012
		if val > mv:
			mv = val
			melhor = w
	return melhor


func _ia_onda(_dt: float) -> void:
	var hb := habil()
	var r := 0.0
	var w := 0.0
	if ride < 0.05:
		fase = "desce"
		quer = ""
	# largar a onda do outro
	if sai_t >= 0.0 and ride > 0.4:
		inp["dir"] = Vector2(0, 1)
		return
	var tipo := Praia.tipo_de(o)
	# seção alcançando: linha alta, peso à frente, e foge
	if ride < 0.05:
		foge = false
	foge = p > (-0.25 if foge else 0.32)
	if foge and tubo <= 0.0 and not (vai_tubo and quer in ["", "tubo"]) and flo < 0.0 and estouro <= 0.0 and ride > 1.0:
		r = clampf((0.55 - alto) * 3.0, -1.0, 1.0)
		inp["a"] = fposmod(ride, 0.8) < 0.45 and alto < 0.55
		inp["dir"] = Vector2(d, r if absf(r) > 0.3 else 0.0)
		return
	var cam := mar.estado(o, x + d * 3.0).cam
	if ride < 0.05:
		vai_tubo = rng.randf() < (0.95 if tipo == "cava" else 0.45) * lerpf(0.45, 1.15, kt)
	var gosta := cam > 1.75 and face > 1.2 and vai_tubo
	# tubo: espera a boca chegar, freia no fundo, solta para sair
	if gosta and tubo_total < 0.4 and ride > 0.7 and gap < 13.0 and (quer == "" or quer == "tubo"):
		quer = "tubo"
		var meio := 0.46
		r = clampf((meio - alto) * 4.0, -1.0, 1.0)
		if absf(r) < 0.26:
			r = 0.0
		var fundo := lerpf(0.82, 1.18, kt) + ep
		if p < 0.45:
			inp["b"] = gap > 4.0
			w = 0.0
		elif tubo > lerpf(0.8, 2.4, kt) or p > fundo + 0.12:
			w = 1.0
			inp["a"] = perna < 0.9
		elif p < fundo - 0.15:
			inp["b"] = true
		else:
			inp["a"] = true
		if absf(r) > 0.0:
			w = maxf(w, 0.6)
		inp["dir"] = Vector2(w * d, r)
		if ride > 9.0:
			quer = "x"
		return
	match fase:
		"desce":
			r = -1.0
			w = 0.6 if p > 0.2 else (0.25 if gap < 10.0 else 0.0)
			inp["a"] = alto < 0.5
			if alto < lerpf(0.42, 0.34, hb):
				fase = "sobe"
				var adiante := mar.estado(o, x + d * 9.0).p
				quer = "batida"
				mira = clampf(rng.randfn(lerpf(0.76, 0.92, hb), 0.07 * (1.3 - hb)), 0.66, 0.97)
				var ja := 0
				for m: Dictionary in moves:
					ja += int(m["nome"] == "Floater")
				if adiante > maxf(p + 0.05, 0.05) and gap < 9.0 and ja == 0:
					quer = "floater"
				elif gap > 12.0:
					quer = "volta"
				elif v > lerpf(9.0, 7.6, ka) and rng.randf() < 0.10 + 0.42 * ka and face > 1.2:
					quer = "360" if rng.randf() < 0.25 + 0.5 * ka else "180"
		"sobe":
			r = 1.0
			w = 0.8 if p > 0.45 or quer == "floater" else (0.45 if p > 0.1 else (0.0 if gap < 11.0 else -0.15))
			inp["a"] = alto < 0.34 or (alto > 0.55 and alto < 0.74)
			if quer in ["360", "180"] and alto > 0.72:
				inp["dir"] = Vector2(d * 0.5, 1)
				inp["x"] = true
				if alto > 0.97:
					quer = "batida"
				return
			if alto > mira or (alto > 0.6 and psi < 0.2 and ride > 1.0):
				if quer == "volta":
					fase = "volta"
				else:
					fase = "topo"
					inp["a"] = true
					w = 1.0 if quer == "floater" else 0.0
		"topo":
			w = 1.0 if quer == "floater" else 0.0
			r = -1.0 if estouro > 0.0 or psi < 0.1 else 0.6
			inp["a"] = not bool(_antes["a"]) if estouro <= 0.0 and psi > 0.12 else flo >= 0.0
			if psi < -0.6 or alto < 0.55:
				fase = "desce"
				quer = ""
		"volta":
			r = -1.0
			w = -1.0
			if psi < -2.2 and gap < 7.0 or gap < 3.0 or v < 4.2:
				fase = "sobe"
				quer = "batida"
	if flo >= 0.0:
		inp["a"] = flo > flo_dur - 0.35
	inp["dir"] = Vector2(clampf(w, -1, 1) * d, r)
