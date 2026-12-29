extends Sport
## Corridas com curva: 200 m, 400 m, 400 m com barreiras e 4x400 m. É a base de race_track.gd, que cuida da largada, da
## reta e do 4x100 m; quando `lap` é verdadeiro, quem corre é a conta daqui.
##
## Corpo: velocidade máxima, constante de aceleração, reserva anaeróbia, fatia aeróbia que demora a ligar, tensão e
## perda na curva (a perna carrega o peso e a força centrípeta: raia de dentro, raio menor, menos velocidade). O jogador
## e os rivais usam a mesma conta (`Corpo.passo`) e os mesmos comandos: esforço, soltar, atacar, linha da raia.
## O tempo-alvo de cada um vem da força; os atributos mudam o jeito de chegar nele (quem tem reserva, quem tem ponta).
## Rival melhor na dificuldade alta é o que erra menos o ritmo e a barreira. Não há velocidade a mais.
##
## p = {"dist": 200 | 400, "barreiras": 10, "revezamento": true (dist 1600), "faixa": [pior, melhor] em segundos}.

const Cena = preload("res://scripts/venue/props_fundo.gd")
const H_TAKE := 2.10               # distância ideal de impulso antes da barreira
const H_LAND := 1.45
const LAP_LANES := [[4, 5, 6, 7], [3, 8], [1, 2]]          # sorteio oficial dos 400 m por ranking
const LAP_LANES_200 := [[5, 6, 7], [3, 4, 8], [1, 2]]      # e o dos 200 m
const U_MIN := 0.74
const PLAN_200 := [["CURVA A FUNDO", "tudo na curva, segura a reta como der", 0.03], ["EQUILIBRADO", "curva solta, estilingue na saída, reta alta", 0.0],
	["RETA FORTE", "guarda um pouco na curva para passar no fim", -0.03]]
const PLAN_400 := [["SAÍDA FORTE", "abre os 200 m meio segundo mais rápido e aguenta", 0.03], ["EQUILIBRADO", "cruzeiro na reta oposta, ataque na curva final", 0.0],
	["FINAL FORTE", "guarda reserva e ataca a reta", -0.03]]

# comum às provas de pista
var dist := 100.0
var hurdles := 0
var relay := false
var run: Array = []                # estado de cada corredor (pessoa)
var gun := -1.0
var state := "ajuste"              # ajuste, marcas, prontos, corrida, volta (queima), dq
var st_t := 0.0
var leg_people: Array = []         # revezamento: 4 atletas por país
var batons: Array = []
var bars: Array = []
var react := 0.0
var fem := false
var blk := 1                       # ajuste dos blocos do jogador
var wind := 0.0
var h_first := 13.72               # 110 m; nos 100 m femininos são 13,00 e 8,50
var h_gap := 9.14
var pick := 1
var clock: Array[PainelLed] = []   # as duas faces do relógio da chegada
var pf_t := 0.0
var ordem: Array = []              # ordem das pernas: ordem[i][perna] = quem do time
var split_step := 10               # metros entre as parciais guardadas

var lap := false
var leg_m := 400.0                 # comprimento de cada perna
var quebra := 0.0                  # 4x400: distância em que acaba a raia
var lap_w := Vector3.ZERO          # vento na altura do corredor
var lap_menu_i := 0
var lap_plan := 1                  # plano escolhido (menu)
var lap_n := [13, 13, 13, 13, 13, 13, 13, 13, 13, 13]      # passadas planejadas até cada barreira
var lap_seen: Array = []           # rivais à vista nas raias de fora
var lap_rows: Array = []           # classificação da última parcial
var lap_parc: Array = []           # parciais do jogador: [nome, tempo, trecho, posição, contra o plano]
var lap_alvo: Array = []           # parciais do plano
var lap_step_t := 0.0
var lap_foot := 0
var lap_shot := ""
var lap_cur := 0                   # cursor da ordem da equipe
var lap_out: Array = []            # quem já passou o bastão: [atleta, s, y, v, tempo]
var wind_n := 0
var wind_sum := 0.0
var wind_t := -1.0                 # 200 m: o anemômetro lê 10 s desde que o líder entra na reta
var lb := {}                       # memória do robô


# ------------------------------------------------------------------ a escrever em race_track.gd

func runner(i: int, _leg := -1) -> Athlete:
	return ath[i]


func _crossed(_i: int) -> void:
	pass


func _knock(_i: int, _k: int) -> void:
	pass


func _call_marks() -> void:
	pass


func _reblock() -> void:
	pass


# ------------------------------------------------------------------ corpo

class Corpo:
	extends RefCounted
	var V := 11.2                  # velocidade máxima em reta (escala 1)
	var tau := 1.12
	var E0 := 2750.0
	var kap := 1.0                 # quanto a curva custa
	var rel := 1.0                 # quanto a tensão sai ao soltar
	var eco := 1.0                 # custo da passada
	var ac := 1.0                  # ajuste dos blocos
	var k := 1.0                   # escala da velocidade: leva ao tempo da força do atleta
	var n := 0.0                   # velocidade na escala 1
	var E := 1.0
	var T := 0.0
	var tt := 0.0

	func zera(v0 := 0.0) -> void:
		n = v0
		E = 1.0
		T = 0.0
		tt = 0.0

	func copia() -> Corpo:
		var c := Corpo.new()
		c.V = V
		c.tau = tau
		c.E0 = E0
		c.kap = kap
		c.rel = rel
		c.eco = eco
		c.ac = ac
		c.k = k
		return c

	## u: esforço 0,7 a 1; r: raio (0 na reta); w: vento a favor; vac: arrasto (1 livre, 0,6 colado atrás);
	## perda: fração de força jogada fora (passada fora da medida).
	func passo(dt: float, u: float, r: float, w: float, vac: float, atk: bool, sol: bool, perda := 0.0) -> void:
		var kd := 0.0034 * vac
		var F := V / tau + 0.0034 * V * V
		var cr := 1.0
		if r > 0.0:
			var g := n * n * k * k / (9.81 * r)
			cr = pow(1.0 + g * g, 0.5 * kap)
		var x := 1.0 - E
		var h := 1.0 - 0.40 * pow(x, 1.83) - 1.53 * maxf(0.0, x - 0.85)
		var uu := 1.04 if atk else u
		if sol:
			uu = minf(uu, 1.0) * 0.955
		var f := minf(uu * F, F * h * (1.04 if atk else 1.0)) * (1.0 - 0.06 * T) / cr * (ac if tt < 4.0 else 1.0)
		var dv := n - w / k
		n = maxf(0.3, n + (f * (1.0 - perda) - n / tau - kd * dv * absf(dv)) * dt)
		tt += dt
		var pw := f * maxf(n, 2.0) * cr * (1.0 + 0.22 * T) * eco
		var sg := 36.0 * (0.35 + 0.65 * (1.0 - exp(-tt / 22.0)))
		E = maxf(0.0, E - maxf(0.0, pw - sg) / E0 * dt)
		T = clampf(T + dt * (0.45 * maxf(0.0, uu - 0.90) + 0.05 * x * x - (0.42 * rel if sol else 0.02)), 0.0, 1.0)


func lap_corpo(p: Dictionary, f: float) -> Corpo:
	var c := Corpo.new()
	var b := float(p["forca"])
	var z := func(q: String) -> float: return clampf(Atributos.v(p, q) - b, -0.3, 0.3)
	c.V = 11.2 * (1.0 + 0.07 * float(z.call("vel_max")))
	c.tau = 1.12 * (1.0 - 0.28 * float(z.call("aceleracao")))
	c.E0 = 2750.0 * (1.0 + 0.40 * float(z.call("resist_vel")))
	c.kap = clampf(1.75 - 1.0 * Atributos.v(p, "curva"), 0.6, 1.5)
	c.rel = 0.8 + 0.5 * Atributos.v(p, "passada" if (p.get("atr", {}) as Dictionary).has("passada") else "frieza")
	c.eco = 1.0 - 0.04 * float(z.call("ritmo"))
	var fm := str(p.get("sexo", "m")) == "f"
	var fx: Array = lap_faixa(fm)
	var alvo := lerpf(float(fx[0]), float(fx[1]), clampf((f - 0.35) / 0.65, 0.0, 1.05))
	c.k = lerpf(0.9, 1.0, 0.0 if fm else 1.0)
	for _j in 2:
		c.k *= float(lap_seca(c, 1.0 if leg_m < 300.0 else 0.88)[0]) / alvo
	var best := lap_melhor(c)
	c.k *= float(best[0]) / alvo
	best[0] = alvo
	c.set_meta("best", best)
	return c


## Tempo de um atleta de força 0,35 e de um de força 1 correndo bem. p["faixa"] troca os dois.
func lap_faixa(fm: bool) -> Array:
	if ev["p"].has("faixa"):
		return ev["p"]["faixa"]
	if hurdles > 0:
		return [55.6, 51.4] if fm else [49.3, 46.3]
	if leg_m < 300.0:
		return [22.95, 21.55] if fm else [20.60, 19.45]
	if str(ev["sexo"]) == "x":
		return [52.0, 48.9] if fm else [46.0, 43.9]
	return [51.3, 48.2] if fm else [45.4, 43.3]


## Tempo provável de quem ainda corre quando a prova é encerrada (o jogador saiu dela): o ritmo do próprio corpo.
func lap_eta(i: int) -> float:
	var r: Dictionary = run[i]
	var s := float(r["s"])
	var leg := int(r["leg"]) if relay else 0
	var tt := maxf(0.0, gun)
	for k in range(leg, 4 if relay else 1):
		var c: Corpo = r["cs"][int(ordem[i][k]) if relay else 0]
		var falta := leg_m - maxf(0.0, s - k * leg_m)
		tt += lap_tempo(c) * falta / leg_m * (1.03 if falta < leg_m else 1.0) + (float(r["react"]) if s <= 0.0 and k == 0 else 0.0)
	return tt + rng.randf_range(0.0, 0.35)


## Prova corrida a seco, na raia do meio e sem vento, com o esforço u no cruzeiro. Devolve [tempo, parciais].
func lap_seca(c0: Corpo, u: float) -> Array:
	var c := c0.copia()
	c.n = 1.2
	var s := 0.0
	var tt := 0.15
	var pl := lap_pilot(u)
	var st := 50.0 if leg_m < 300.0 else 100.0
	var sp: Array = []
	var fim := leg_m
	var h := 0
	var ar := 0.0
	while s < fim and tt < 140.0:
		var cv := s < fim - 284.39 or (s > fim - 200.0 and s < fim - 84.39)
		var o := lap_piloto(pl, s, c, false)
		if ar > 0.0:
			ar -= 0.1
			c.n = maxf(1.0, c.n - 0.06)
		else:
			c.passo(0.1, o[0], 41.5 if cv else 0.0, 0.0, 1.0, o[1], o[2])
		var v := c.n * c.k
		s += v * 0.1
		tt += 0.1
		if hurdles > 0 and h < hurdles and s > h_first + h_gap * h - H_TAKE:
			h += 1
			c.n -= 0.58 / c.k
			ar = (H_TAKE + H_LAND) / v
		if s >= st * (sp.size() + 1):
			sp.append(tt - (s - st * (sp.size() + 1)) / v)
	return [tt - (s - fim) / maxf(1.0, c.n * c.k), sp]


## O melhor cruzeiro para este corpo: [tempo, parciais, esforço].
func lap_melhor(c: Corpo) -> Array:
	var best := [999.0, [], 0.9]
	for u: float in ([0.94, 0.97, 1.0] if leg_m < 300.0 else [0.84, 0.87, 0.90, 0.93]):
		var r := lap_seca(c, u)
		if float(r[0]) < float(best[0]):
			best = [r[0], r[1], u]
	return best


# ------------------------------------------------------------------ geometria

## Raio da linha em que a raia é medida: 30 cm da borda na raia 1, 20 cm da linha nas outras.
static func lap_rm(L: int) -> float:
	return Venues.TR + L * Venues.LANE + (0.30 if L == 0 else 0.20)


func lap_q(rm: float, d: float) -> float:
	return (PI * rm + d - quebra) if relay else (TAU * rm + 4.0 * Venues.TL - dist + d)


static func lap_bend(rm: float, q: float) -> bool:
	var c := PI * rm
	q = fposmod(q, 2.0 * c + 4.0 * Venues.TL)
	return q < c or (q >= c + 2.0 * Venues.TL and q < 2.0 * (c + Venues.TL))


## Lugar de quem correu d metros, y metros para fora da linha de medida (da raia, ou da raia 1 depois da quebra).
func lap_at(i: int, d: float, y: float) -> Transform3D:
	var r: Dictionary = run[i]
	return lap_xf(lap_rm(0 if bool(r.get("livre", false)) else int(r["lane"])), d, y)


func lap_xf(rm: float, d: float, y: float) -> Transform3D:
	var t := Venues.oval_point(lap_q(rm, d), Venues.TL, rm)
	t.origin -= t.basis.x * y
	return t


## Largada na curva: os blocos ficam na metade de fora da raia, apontados para a tangente da linha de dentro.
const LAP_Y0 := 0.62
func lap_start(i: int) -> Transform3D:
	var rm := lap_rm(int(run[i]["lane"]))
	var t := lap_at(i, 0.0, LAP_Y0)
	return Transform3D(t.basis * Basis(Vector3.UP, sqrt(2.0 * (LAP_Y0 - 0.1) / rm)), t.origin)


## Sorteio das raias pelo ranking: os melhores no meio, os piores nas raias 1 e 2.
func lap_draw() -> void:
	var idx := range(people.size())
	idx.sort_custom(func(a: int, b: int) -> bool: return float(people[a]["forca"]) > float(people[b]["forca"]))
	var g: Array = LAP_LANES if leg_m > 300.0 else LAP_LANES_200
	var k := 0
	for grupo: Array in g:
		var l: Array = grupo.duplicate()
		for a in range(l.size() - 1, 0, -1):
			var b := rng.randi() % (a + 1)
			var tmp: int = l[a]
			l[a] = l[b]
			l[b] = tmp
		for raia: int in l:
			if k < idx.size():
				run[idx[k]]["lane"] = raia - 1
			k += 1


# ------------------------------------------------------------------ montagem

func lap_config() -> void:
	leg_m = dist / 4.0 if relay else dist
	quebra = 400.0 + PI * lap_rm(0) if relay else 0.0
	split_step = 200 if relay else (50 if dist < 300.0 else 100)
	if hurdles > 0:
		h_first = 45.0
		h_gap = 35.0


func lap_setup() -> void:
	lap_draw()
	for i in people.size():
		var r: Dictionary = run[i]
		var pp: Dictionary = people[i]
		var f := float(pp["forca"])
		if i == me:
			f = lerpf(f, 0.85 if not relay else 0.79, 0.5)            # o corpo do jogador fica perto do nível da final; o resto é decisão
		var cs: Array = []
		if relay:
			for k in 4:
				var q: Dictionary = leg_people[i][k]
				var d := 0.5 * (Atributos.v(q, "vel_max") + Atributos.v(q, "resist_vel")) - float(q["forca"])
				cs.append(lap_corpo(q, f + 0.55 * d))
		else:
			cs.append(lap_corpo(pp, f))
		var pe := int(pp.get("semente", i)) % 2
		r.merge({"cs": cs, "y": LAP_Y0, "vy": 0.0, "u": 1.0, "atk": false, "sol": false, "vac": 1.0, "livre": false, "linha": 0, "lean": 0.0,
			"preso": 0.0, "perda": 0.0, "sling": 0.0, "slot": 0, "parc": [], "N": 13, "ls": 2.4, "d0": 0.0, "pe": pe, "boa": pe, "ep": 0.0, "ar": 0.0,
			"ry": 0.35, "ex": 0.0, "ey": 0.35, "eg": 0.0, "mao": 0.0, "guia": -1.0, "leg_t": 0.0, "u_err": 0.0, "bate": 0.0}, true)
		r["rm"] = lerpf(0.178, 0.132, clampf(Atributos.v(pp, "largada"), 0.0, 1.0))
		lap_leg(i, 0)
	if relay:
		for i in people.size():
			lap_order(i)
			lap_leg(i, 0)
	lap_plan = clampi(1 - int(signf(game_plan)), 0, 2)
	lap_goal()


## Prepara a perna k do corredor i: corpo novo e plano de corrida (o do rival tem erro de ritmo).
func lap_leg(i: int, k: int) -> void:
	var r: Dictionary = run[i]
	var c: Corpo = r["cs"][int(ordem[i][k]) if relay else 0]
	c.zera()
	r["c"] = c
	r["atk"] = false
	r["kick"] = false
	r["sol"] = false
	r["u"] = 1.0
	r["sling"] = 0.0
	var p: Dictionary = leg_people[i][int(ordem[i][k])] if relay else people[i]
	var best: Array = c.get_meta("best")
	var rit := Atributos.v(p, "ritmo" if (p.get("atr", {}) as Dictionary).has("ritmo") else "frieza")
	var sd := byd(0.050, 0.032, 0.014) * (1.25 - 0.6 * rit) * (0.6 if leg_m < 300.0 or relay else 1.0)
	var est := athlete_plan(i) * 0.02
	r["pl"] = lap_pilot(clampf(float(best[2]) + est + rng.randfn(0.0, sd), U_MIN, 1.0))
	r["pl"]["best"] = best
	r["pl"]["atk"] = float(r["pl"]["atk"]) + rng.randfn(0.0, byd(26.0, 15.0, 7.0)) * leg_m / 400.0
	r["rit"] = rit


## Metas do jogador: esforço do plano escolhido e parciais que ele deveria dar.
func lap_goal() -> void:
	var r: Dictionary = run[me]
	var c: Corpo = r["c"]
	var best: Array = r["pl"]["best"]
	var u := clampf(float(best[2]) + float((PLAN_200 if leg_m < 300.0 else PLAN_400)[lap_plan][2]), U_MIN, 1.0)
	var guia := lap_pilot(u)
	guia["best"] = best
	r["pl"] = guia
	lap_alvo = lap_seca(c, u)[1]
	if hurdles > 0:
		var a: Array = lap_strides(fem)[lap_plan]
		for k in 10:
			lap_n[k] = int(a[2]) if k <= 4 else (int(a[3]) if k <= 7 else int(a[4]))


static func lap_strides(f: bool) -> Array:
	if f:
		return [["15 ATÉ O FIM", "passada longa: rápida enquanto a perna aguenta", 15, 15, 16], ["15, DEPOIS 16 E 17", "encurta com o cansaço, troca a perna uma vez", 15, 16, 17],
			["17 DESDE O COMEÇO", "sempre a perna boa, passada curta", 17, 17, 17]]
	return [["13 ATÉ O FIM", "passada longa: rápida enquanto a perna aguenta", 13, 13, 14], ["13, DEPOIS 14 E 15", "encurta com o cansaço, troca a perna uma vez", 13, 14, 15],
		["15 DESDE O COMEÇO", "sempre a perna boa, passada curta", 15, 15, 15]]


## Ordem dos rivais: o melhor fecha, o segundo abre, os outros no meio. No misto, homem, mulher, homem, mulher.
func lap_order(i: int) -> void:
	var idx := [0, 1, 2, 3]
	idx.sort_custom(func(a: int, b: int) -> bool: return lap_tempo(run[i]["cs"][a]) < lap_tempo(run[i]["cs"][b]))
	if str(ev["sexo"]) == "x":
		var h: Array = idx.filter(func(k: int) -> bool: return str(leg_people[i][k]["sexo"]) != "f")
		var m: Array = idx.filter(func(k: int) -> bool: return str(leg_people[i][k]["sexo"]) == "f")
		ordem[i] = [h[1], m[1], h[0], m[0]]
	else:
		ordem[i] = [idx[1], idx[3], idx[2], idx[0]]


# ------------------------------------------------------------------ piloto: o plano que o robô, os rivais e a meta seguem

func lap_pilot(u: float) -> Dictionary:
	if leg_m < 300.0:
		return {"arr": 45.0, "u": u, "curva": u, "atk": leg_m - 84.0, "sol": [[48.0, 53.0], [88.0, 94.0], [140.0, 147.0]]}
	return {"arr": 42.0, "u": u, "curva": minf(1.0, u + 0.01), "atk": leg_m - 92.0, "sol": [[62.0, 70.0], [135.0, 150.0], [205.0, 216.0], [262.0, 270.0]]}


## [esforço, ataca, solta] a d metros da perna.
func lap_piloto(pl: Dictionary, d: float, c: Corpo, lancado: bool) -> Array:
	var u := 1.0
	if d > float(pl["arr"]) * (0.45 if lancado else 1.0):
		u = float(pl["u"]) if d < leg_m - 200.0 else float(pl["curva"])
	var atk := d > float(pl["atk"])
	var sol := false
	for w: Array in pl["sol"]:
		if d > float(w[0]) and d < float(w[1]):
			sol = true
	if atk and c.T > 0.8 and fposmod(d, 24.0) < 4.0:
		sol = true
	return [u, atk, sol]


# ------------------------------------------------------------------ escolhas antes da largada

func lap_list() -> Array:
	if hurdles > 0:
		return lap_strides(fem)
	return PLAN_200 if leg_m < 300.0 else PLAN_400


func lap_menu() -> void:
	hype = 0.02
	if relay:
		_lap_team()
		return
	if Ctl.hit("up"):
		pick = maxi(0, pick - 1)
		Sfx.play("bipe_fino", 0.4)
	if Ctl.hit("down"):
		pick = mini(2, pick + 1)
		Sfx.play("bipe_fino", 0.4)
	if not Ctl.hit("a") or st_t < 0.3:
		return
	Sfx.play("ok", 0.5)
	st_t = 0.0
	if lap_menu_i == 0:
		blk = pick
		(run[me]["c"] as Corpo).ac = [0.985, 1.0, 1.012][blk]
		_reblock()
		lap_menu_i = 1
		pick = lap_plan
		return
	lap_plan = pick
	lap_goal()
	note("plano %d" % pick)
	_call_marks()


## Ordem da equipe: {up}{down} escolhe a perna, {left}{right} troca o atleta de lugar.
func _lap_team() -> void:
	var o: Array = ordem[me]
	if Ctl.hit("up"):
		lap_cur = maxi(0, lap_cur - 1)
		Sfx.play("bipe_fino", 0.4)
	if Ctl.hit("down"):
		lap_cur = mini(3, lap_cur + 1)
		Sfx.play("bipe_fino", 0.4)
	var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	if d != 0:
		var passo := 2 if str(ev["sexo"]) == "x" else 1     # no misto só troca homem com homem e mulher com mulher
		var b := lap_cur + d * passo
		if b >= 0 and b <= 3:
			var tmp: int = o[lap_cur]
			o[lap_cur] = o[b]
			o[b] = tmp
			lap_cur = b
			Sfx.play("ui_move", 0.6)
	if Ctl.hit("a") and st_t > 0.3:
		Sfx.play("ok", 0.5)
		for k in 4:
			lap_park(me, k)
			runner(me, k).grip[1] = 0.3
		var bn: Node3D = batons[me]
		if bn.get_parent() != null:
			bn.get_parent().remove_child(bn)
		runner(me, 0).hold(1, bn)
		runner(me, 0).grip[1] = 1.0
		lap_leg(me, 0)
		lap_goal()
		note("ordem %s" % str(o))
		_call_marks()


## Onde cada um da equipe espera antes da própria perna.
func lap_park(i: int, k: int) -> void:
	var a := runner(i, k)
	if k == 0:
		a.transform = lap_start(i)
		a.position -= a.basis.z * 0.45
	elif k == 1:
		a.transform = lap_at(i, 400.0 - 8.0, 0.35)
	else:
		var e := lap_banco(i, k)
		var t := lap_xf(lap_rm(0), 400.0 * k + e.x, e.y)
		a.transform = Transform3D(t.basis * Basis(Vector3.UP, -PI * 0.5), t.origin)


## Onde a perna k espera sentir a corrida chegar: no gramado, metros até a chegada e distância da borda.
func lap_banco(i: int, k: int) -> Vector2:
	return Vector2(-10.0 - 1.15 * i, -2.4 - 1.3 * (k - 2))


# ------------------------------------------------------------------ corrida

func lap_tick(dt: float) -> void:
	lap_w = Ar.vento(Vector3(0, 1.3, 0), t) * 0.8
	var prog := clampf(float(run[me]["s"]) / dist, 0.0, 1.0)
	decisivo = smoothstep(0.7, 1.0, prog)
	if relay:
		_lap_pack(dt)
	for i in people.size():
		var r: Dictionary = run[i]
		if bool(r["dq"]):
			continue
		var s0 := float(r["s"])
		if i == me:
			_lap_me(dt)
			_lap_splits(s0, dt)
		else:
			_lap_rival(i, dt)
		if bool(r["dq"]):
			continue
		_lap_parcial(i, s0, dt)
		_fad[i] = clampf((1.0 - (r["c"] as Corpo).E) * 0.8, 0.0, 1.0)
		lap_anim(i, dt)
	_lap_leaving(dt)
	_lap_wind(dt)
	_lap_sight()


func _lap_splits(before: float, dt: float) -> void:
	var now := float(run[me]["s"])
	var m := (attempt_splits.size() + 1) * float(split_step)
	while m < dist and before < m and now >= m:
		attempt_splits.append(gun - dt * (now - m) / maxf(now - before, 0.001))
		m += split_step


## Parcial de cada corredor em cada trecho; a do jogador vai para a tela com a posição e a diferença para o plano.
func _lap_parcial(i: int, before: float, dt: float) -> void:
	var r: Dictionary = run[i]
	var st := 50.0 if dist < 300.0 else 100.0
	var pc: Array = r["parc"]
	var m := (pc.size() + 1) * st
	var now := float(r["s"])
	if m > dist or before >= m or now < m:
		return
	pc.append(gun - dt * (now - m) / maxf(now - before, 0.001))
	if i != me:
		return
	var n := pc.size()
	var pos := 1
	for q: Dictionary in run:
		if q != r and not bool(q["dq"]) and (q["parc"] as Array).size() >= n:
			pos += 1
	var tr := float(pc[-1]) - (float(pc[-2]) if n > 1 else 0.0)
	var plano := 0.0
	if not relay and n <= lap_alvo.size():
		plano = float(pc[-1]) - float(lap_alvo[n - 1])
	lap_parc.append(["%d m" % int(m), float(pc[-1]), tr, pos, plano])
	Sfx.play("bipe_fino", 0.35)
	note("%d m em %.2f, trecho %.2f, %dº, E=%.2f T=%.2f" % [int(m), float(pc[-1]), tr, pos, (r["c"] as Corpo).E, (r["c"] as Corpo).T])


func _lap_wind(dt: float) -> void:
	if relay or dist > 300.0:
		return
	if wind_t < 0.0:
		for r: Dictionary in run:
			if float(r["s"]) >= dist - 2.0 * Venues.TL:
				wind_t = 0.0
		return
	if wind_t < 10.0:
		wind_t += dt
		wind_sum += lap_w.x
		wind_n += 1
		wind = ceilf(wind_sum / wind_n * 10.0) / 10.0       # a regra arredonda para cima


## Quem está no campo de visão: só quem corre à frente, na pista de verdade. Na raia de fora não aparece ninguém.
func _lap_sight() -> void:
	lap_seen.clear()
	var r: Dictionary = run[me]
	if float(r["done"]) > 0.0:
		return
	var c := lap_at(me, float(r["s"]), float(r["y"]))
	for i in people.size():
		if i == me or bool(run[i]["dq"]) or float(run[i]["done"]) > 0.0:
			continue
		var o := lap_at(i, float(run[i]["s"]), float(run[i]["y"])).origin - c.origin
		var fr := o.dot(c.basis.z)
		if fr > 0.5 and fr < 45.0 and absf(o.dot(c.basis.x)) < fr * 1.1 + 1.0:
			lap_seen.append([i, float(run[i]["s"]) - float(r["s"])])
	lap_seen.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))


## Conta comum a todos: um passo do corpo, o avanço na raia e a linha.
func _lap_move(i: int, dt: float, u: float, atk: bool, sol: bool) -> void:
	var r: Dictionary = run[i]
	var c: Corpo = r["c"]
	var livre := bool(r["livre"])
	var rm := lap_rm(0 if livre else int(r["lane"]))
	var s := float(r["s"])
	var y := float(r["y"])
	var q := lap_q(rm, s)
	var cv := lap_bend(rm, q)
	r["cv"] = cv
	r["u"] = u
	r["sol"] = sol
	r["atk"] = atk
	r["sling"] = maxf(0.0, float(r["sling"]) - dt)
	r["bate"] = maxf(0.0, float(r["bate"]) - dt)
	var tg := Venues.oval_point(q, Venues.TL, rm).basis.z
	if float(r["ar"]) > 0.0:
		r["ar"] = float(r["ar"]) - dt
		c.n = maxf(1.0, c.n - 0.6 * dt)
	else:
		var perda := float(r["perda"]) - (0.05 if float(r["sling"]) > 0.0 else 0.0) + (0.30 if float(r["bate"]) > 0.0 else 0.0)
		c.passo(dt, u, rm + y if cv else 0.0, lap_w.dot(tg), float(r["vac"]), atk, sol, perda)
	var v := c.n * c.k
	if float(r["preso"]) > 0.0 and v > float(r["vmax"]):
		v = maxf(float(r["vmax"]), v - 9.0 * dt)
		c.n = v / c.k
	r["preso"] = maxf(0.0, float(r["preso"]) - dt)
	r["v"] = v
	var vy := float(r["vy"])
	r["s"] = s + sqrt(maxf(0.01, v * v - vy * vy)) * dt * (rm / (rm + y) if cv else 1.0)
	r["y"] = y + vy * dt
	if relay and not livre and float(r["s"]) >= quebra:
		# fim da raia: a posição passa a ser medida da raia 1
		r["livre"] = true
		r["y"] = float(r["y"]) + rm - lap_rm(0)
		if i == me:
			hud.say("RAIA LIVRE", "Corte para dentro em diagonal", Hud.TEAL, 1.6)
			note("quebra")


## Linha da raia: a curva empurra para fora, quem inclina segura. cmd > 0 puxa para dentro. Pisar na linha de dentro na
## curva: uma vez passa (regra 17.4), a segunda desclassifica.
func _lap_line(i: int, dt: float, cmd: float) -> void:
	var r: Dictionary = run[i]
	var y := float(r["y"])
	var s := float(r["s"])
	if s < 7.0:
		# saída reta até a tangente da linha de dentro
		var u := 1.0 - s / 7.0
		r["vy"] = -2.0 * (LAP_Y0 - 0.1) * u / 7.0 * float(r["v"])
		return
	var des := 0.0
	if bool(r.get("cv", false)):
		var c: Corpo = r["c"]
		var g := float(r["v"]) * float(r["v"]) / (9.81 * (lap_rm(int(r["lane"])) + y))
		des = 0.62 * g * (0.55 + 0.6 * c.kap) + 0.12 * c.T
	else:
		des = (0.25 - y) * 0.5
	r["vy"] = lerpf(float(r["vy"]), clampf(des - 0.62 * cmd, -0.8, 0.8), 1.0 - exp(-dt * 6.0))
	if y > 0.86 and float(r["vy"]) > 0.0:
		r["vy"] = 0.0                      # a linha de fora: dali não passa sem atrapalhar o vizinho
	if y < -0.14 and bool(r.get("cv", false)):
		r["y"] = 0.12
		r["vy"] = 0.15
		r["linha"] = int(r["linha"]) + 1
		(r["c"] as Corpo).T = minf(1.0, (r["c"] as Corpo).T + 0.12)
		if i == me:
			Sfx.play("erro", 0.6)
			if int(r["linha"]) >= 2:
				r["dq"] = true
				Sfx.aww(0.9)
				hud.say("DESCLASSIFICADO" if not fem else "DESCLASSIFICADA", "Pisou na linha de dentro pela segunda vez", Hud.CORAL, 2.6)
			else:
				hud.say("PISOU NA LINHA", "Uma vez passa. A segunda desclassifica", Hud.GOLD, 2.0)
			note("linha %d" % int(r["linha"]))


func _lap_slow(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var stop := dist + 16.0 + 2.2 * float((i * 5) % 7)
	r["v"] = maxf(1.5 if float(r["s"]) < stop else 0.0, float(r["v"]) - dt * 2.6)
	r["vy"] = 0.0
	r["s"] = float(r["s"]) + float(r["v"]) * dt


func _lap_line_cross(i: int) -> void:
	var r: Dictionary = run[i]
	if float(r["s"]) >= dist:
		r["done"] = gun - (float(r["s"]) - dist) / maxf(float(r["v"]), 1.0) - float(r.get("dip", 0.0))
		_crossed(i)


# ------------------------------------------------------------------ jogador

func _lap_me(dt: float) -> void:
	var r: Dictionary = run[me]
	if float(r["done"]) > 0.0:
		_lap_slow(me, dt)
		return
	var c: Corpo = r["c"]
	if float(r["pow"]) == 0.0:
		if Ctl.hit("a") or gun > 1.0:
			react = gun
			r["pow"] = 1.0
			c.n = [1.7, 1.35, 1.05][blk] * (1.0 if react < 0.3 else 0.6)
			if react >= 0.1:
				hud.pop("REAÇÃO %s s" % Sport.num(react, 3), Hud.TEAL if react < 0.16 else (Hud.GOLD if react < 0.25 else Hud.CORAL))
			Sfx.play("passo")
			gesto_em(me, "largada", 0.9)
			note("reação %.3f" % react)
		return
	if float(r["fall"]) > 0.0:
		_lap_down(me, dt)
		return
	if relay and _lap_change(me, dt):
		return
	var d := float(r["s"]) - (int(r["leg"]) * leg_m if relay else 0.0)
	var u := clampf(float(r["u"]) + Ctl.dir.y * 0.20 * dt, U_MIN, 1.0)
	var sol := Ctl.held("x")
	var atk := bool(r["kick"])
	var left := dist - float(r["s"])
	if hurdles > 0 and int(r["h"]) < hurdles:
		_lap_hurdle_me(r, dt)
		_lap_line(me, dt, _lap_hold(r))        # nas barreiras a mão está ocupada: o corpo segura a linha pela habilidade
	else:
		if Ctl.hit("a") and left > 4.5:
			_lap_attack(r, c, d)
			atk = bool(r["kick"])
		if float(r["guia"]) > t:
			pass
		elif bool(r["livre"]):
			r["vy"] = lerpf(float(r["vy"]), Ctl.dir.x * 1.25, 1.0 - exp(-dt * 7.0))
			if float(r["y"]) <= 0.0 and float(r["vy"]) < 0.0:
				r["vy"] = 0.0
			if float(r["y"]) > 8.4 and float(r["vy"]) > 0.0:
				r["vy"] = 0.0
		else:
			_lap_line(me, dt, _lap_hold(r) if hurdles > 0 else -Ctl.dir.x)
	if bool(r["dq"]):
		return
	if left < 4.0 and left > 0.0 and Ctl.hit("a") and not r.has("dip"):
		var g := 1.0 - absf(left - 1.0) / 2.2
		r["dip"] = 0.045 * clampf(g, 0.0, 1.0) - (0.02 if left > 2.8 else 0.0)
		hud.pop("PEITO!" if g > 0.6 else ("CEDO" if left > 2.0 else "PEITO"), Hud.GOLD if g > 0.6 else Hud.WHITE)
	_lap_move(me, dt, u, atk and not sol, sol)
	_lap_feet(r, dt)
	_lap_line_cross(me)


## Ataque: abre os últimos 4% da força, cobra caro em reserva e tensão. Nos 200 m, a hora é a saída da curva: o
## corpo solta a inclinação e a força vira velocidade (estilingue).
func _lap_attack(r: Dictionary, c: Corpo, d: float) -> void:
	if bool(r["kick"]) or d < 50.0:
		return
	var saida := leg_m - 2.0 * Venues.TL
	if leg_m < 300.0:
		if d < saida - 14.0:
			if c.T < 0.95:
				c.T = minf(1.0, c.T + 0.10)
				hud.pop("CEDO: AINDA É CURVA", Hud.CORAL)
			return
		var q := lap_sling(d - saida)
		r["sling"] = 1.6 * q
		c.T = maxf(0.0, c.T - 0.15 * q)
		hud.pop("ESTILINGUE PERFEITO" if q > 0.75 else ("BOA SAÍDA DE CURVA" if q > 0.35 else "SAIU TARDE"), Hud.TEAL if q > 0.35 else Hud.GOLD)
		Sfx.play("perfeito" if q > 0.75 else "ok", 0.6)
		note("estilingue %.2f" % q)
	else:
		hud.pop("ATAQUE!", Hud.CORAL)
		Sfx.play("ok", 0.6)
		note("ataque a %d m do fim da perna" % int(leg_m - d))
	r["kick"] = true
	gesto_em(me, "apoio", 0.9)


static func lap_sling(err: float) -> float:
	return clampf(1.0 - absf(err - 1.5) / (9.0 * Sport.ease_k()), 0.0, 1.0)


func _lap_feet(r: Dictionary, dt: float) -> void:
	lap_step_t += dt * clampf(1.9 + 0.26 * float(r["v"]), 2.0, 4.6)
	if lap_step_t >= 1.0:
		lap_step_t -= 1.0
		lap_foot = 1 - lap_foot
		if float(r["ar"]) <= 0.0:
			Sfx.play("passo", 0.45, 0.95 + 0.1 * lap_foot)


## Quanto o corpo segura a linha sozinho (0 a 1), para rivais e barreiras.
func _lap_hold(r: Dictionary) -> float:
	var alvo := 0.10 + 0.05 * float(int(r["lane"]) % 3)
	return clampf((float(r["y"]) - alvo) * 3.0 + (0.45 if bool(r.get("cv", false)) else 0.0), -0.6, 1.0)


# ------------------------------------------------------------------ barreiras

func lap_nat(r: Dictionary) -> float:
	# passada que cabe na velocidade: a frequência de quem salta barreiras fica perto de 3,8 por segundo
	return maxf(3.0, float(r["v"])) / (3.70 if fem else 3.82)


func lap_side(e: int) -> String:
	return "ESQUERDA" if e == 0 else "DIREITA"


## Pousou (ou largou): conta as passadas até a próxima barreira.
func _lap_plan_strides(i: int, n: int) -> void:
	var r: Dictionary = run[i]
	var k := int(r["h"])
	if k >= hurdles:
		r["perda"] = 0.0
		return
	var hs := h_first + h_gap * k
	r["d0"] = float(r["s"])
	r["N"] = n
	r["ls"] = (hs - H_TAKE - float(r["d0"])) / n
	if k > 0 and n % 2 == 0:
		r["pe"] = 1 - int(r["pe"])          # número par de passadas troca a perna de ataque
	r["ep"] = rng.randfn(0.0, 0.05 + 0.12 * (r["c"] as Corpo).T)


func _lap_stride_cost(r: Dictionary) -> void:
	if int(r["h"]) == 0 or int(r["h"]) >= hurdles:
		r["perda"] = 0.0
		return
	var q := float(r["ls"]) / lap_nat({"v": maxf(float(r["v"]), float(r.get("vi", 0.0)) * 0.98)})
	r["fit"] = q
	var e := 0.0
	if q > 1.025:
		e = minf(0.10, (q - 1.025) * 1.0)
		(r["c"] as Corpo).T = minf(1.0, (r["c"] as Corpo).T + e * 0.02)
	elif q < 0.965:
		e = minf(0.09, (0.965 - q) * 0.75)
	r["perda"] = e


func _lap_hurdle_me(r: Dictionary, _dt: float) -> void:
	var k := int(r["h"])
	if float(r["d0"]) == 0.0 and k == 0 and float(r["ls"]) == 2.4:
		_lap_plan_strides(me, 23 if fem else 21)
	if float(r["ar"]) > 0.0:
		return
	_lap_stride_cost(r)
	# mais ou menos passadas no próximo intervalo
	var dn := int(Ctl.hit("left")) - int(Ctl.hit("right"))
	if dn != 0:
		var b := clampi(lap_n[mini(9, k + 1 if k < 9 else 9)] + dn, 14 if fem else 12, 19 if fem else 17)
		for j in range(mini(9, k + 1), 10):
			lap_n[j] = b
		Sfx.play("ui_move", 0.5)
	var gap := h_first + h_gap * k - float(r["s"])
	var tp := (gap - H_TAKE) / maxf(3.0, float(r["v"]))
	if Ctl.hit("a") and not r.has("arm_t"):
		if tp > 0.46:
			if tp < 1.4:
				hud.pop("CEDO", Hud.CORAL)
				r["ep"] = float(r["ep"]) + 0.12
		else:
			r["arm_t"] = tp
	if r.has("arm_t") and tp <= 0.0:
		var e := (float(r["arm_t"]) - 0.07) * 2.4 / Sport.ease_k()
		r.erase("arm_t")
		_lap_jump(me, e + float(r["ep"]) + _lap_reach(r), Ctl.held("a"), false)
	elif tp < -0.10 * Sport.ease_k():
		_lap_jump(me, 1.0, false, true)


## Passada esticada demais chega longe da barreira; picada demais chega em cima.
func _lap_reach(r: Dictionary) -> float:
	var q := float(r.get("fit", 1.0))
	return maxf(0.0, q - 1.05) * 3.0 - maxf(0.0, 0.93 - q) * 2.0


func _lap_jump(i: int, e: float, alto: bool, forced: bool) -> void:
	var r: Dictionary = run[i]
	var c: Corpo = r["c"]
	var k := int(r["h"])
	var p := people[i] as Dictionary
	var fraca := int(r["pe"]) != int(r["boa"])
	var atq := Atributos.v(p, "ataque_barreira")
	var ae := absf(e)
	var perde := 0.42 + 0.55 * minf(ae, 1.0) + (0.32 * (1.25 - atq) if fraca else 0.0) + (0.22 if alto else 0.0)
	var pb := smoothstep(0.30, 0.95, ae) * (0.4 if alto else 1.0) * (1.15 - 0.3 * atq) + (0.05 if fraca else 0.0)
	if forced:
		pb = 1.0
	var bateu := rng.randf() < pb
	var forte := bateu and (forced or ae > 0.8 or rng.randf() < 0.25)
	r["bump"] = 0
	if bateu:
		perde += 1.3 if forte else 0.35
		r["bump"] = 2 if forte else 1
		c.T = minf(1.0, c.T + (0.15 if forte else 0.05))
	r["vi"] = c.n * c.k                    # velocidade do intervalo, antes do voo: é ela que diz quantas passadas cabem
	c.n = maxf(1.5, c.n - perde / c.k)
	r["v"] = c.n * c.k
	r["ar"] = (H_TAKE + H_LAND) / maxf(4.0, float(r["v"]))
	r["ar0"] = r["ar"]
	r["tk"] = clampf(h_first + h_gap * k - float(r["s"]), 0.9, 3.0)      # de onde saiu: a pose passa a perna sobre a travessa dali
	r["alto"] = alto
	# na curva para a esquerda, atacar com a direita obriga a passar mais por fora da raia
	if bool(r.get("cv", false)) and int(r["pe"]) == 1:
		r["y"] = minf(0.85, float(r["y"]) + 0.16)
	r["jump"] = 0.0
	if i == me:
		var pf := "PERNA %s · " % lap_side(int(r["pe"])) if fraca else ""
		if bateu:
			cam.shake = 0.5 if forte else 0.2
			hud.pop(pf + ("SEM ATAQUE · " if forced else "") + ("BATEU FORTE" if forte else "TOCOU A BARREIRA"), Hud.CORAL if forte else Hud.WHITE)
		else:
			hud.pop(pf + ("PASSAGEM ALTA" if alto else ("RASANTE" if ae < 0.22 else ("LONGE" if e > 0.0 else "EM CIMA"))), Hud.TEAL if ae < 0.22 and not alto else Hud.GOLD)
			Sfx.play("perfeito" if ae < 0.22 else "ok", 0.5)
		note("barreira %d e=%.2f passadas %d fit=%.2f perna %d v=%.2f" % [k + 1, e, int(r["N"]), float(r.get("fit", 1.0)), int(r["pe"]), float(r["v"])])
	r["queda"] = forte and bool(r["hard"])
	r["hard"] = forte
	r["h"] = k + 1
	gesto_em(i, "salto", 0.7)


## Voo: derruba a barreira ao passar, pousa e planeja o intervalo seguinte. Verdadeiro quando caiu.
func _lap_flight(i: int, n: int) -> void:
	var r: Dictionary = run[i]
	if float(r["jump"]) < 0.0:
		return
	if int(r.get("bump", 0)) > 0 and float(r["s"]) >= h_first + h_gap * (int(r["h"]) - 1):
		_knock(i, int(r["h"]) - 1)
		r["bump"] = 0
	if float(r["ar"]) > 0.0:
		return
	r["jump"] = -1.0
	if bool(r.get("queda", false)):
		r["queda"] = false
		r["hard"] = false
		r["fall"] = 2.1
		runner(i).play("queda", {"blend": 0.08, "loop": false})
		if i == me:
			cam.shake = 0.8
			Sfx.play("queda", 0.8)
			Sfx.aww(0.8)
			hud.say("QUEDA", "Duas batidas fortes seguidas", Hud.CORAL, 1.6)
			note("queda")
	_lap_plan_strides(i, n)


func _lap_down(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	r["fall"] = float(r["fall"]) - dt
	r["v"] = move_toward(float(r["v"]), 0.0, dt * 14.0)
	r["s"] = float(r["s"]) + float(r["v"]) * dt
	if float(r["fall"]) < 1.2 and runner(i).fallen():
		runner(i).rise(1.15)
	if float(r["fall"]) <= 0.0:
		(r["c"] as Corpo).n = 0.8
		runner(i).play("corrida", {"blend": 0.3})
		if int(r["h"]) < hurdles:
			_lap_plan_strides(i, 16)


# ------------------------------------------------------------------ rivais

func _lap_rival(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	if float(r["done"]) > 0.0:
		_lap_slow(i, dt)
		return
	if gun < float(r["react"]):
		return
	var c: Corpo = r["c"]
	if float(r["pow"]) == 0.0:
		r["pow"] = 1.0
		c.n = 1.35
	if float(r["fall"]) > 0.0:
		_lap_down(i, dt)
		return
	if relay and _lap_change(i, dt):
		return
	var leg := int(r["leg"]) if relay else 0
	var d := float(r["s"]) - leg * leg_m
	var o := lap_piloto(r["pl"], d, c, leg > 0)
	var u := float(o[0])
	if hurdles > 0 and int(r["h"]) < hurdles:
		_lap_hurdle_ai(i, r, c)
	if float(r["guia"]) > t:
		pass
	elif bool(r["livre"]):
		u = _lap_tactic(i, r, dt, u)
	else:
		_lap_line(i, dt, _lap_hold(r))
	if leg_m < 300.0 and bool(o[1]) and not bool(r["kick"]):
		r["kick"] = true
		r["sling"] = 1.6 * lap_sling(1.5 + rng.randfn(0.0, byd(6.0, 4.0, 2.0)) * (1.3 - 0.6 * Atributos.v(people[i], "curva")))
	_lap_move(i, dt, u, bool(o[1]), bool(o[2]) and float(r["ar"]) <= 0.0)
	_lap_line_cross(i)


func _lap_hurdle_ai(i: int, r: Dictionary, _c: Corpo) -> void:
	if float(r["d0"]) == 0.0 and int(r["h"]) == 0 and float(r["ls"]) == 2.4:
		_lap_plan_strides(i, 23 if fem else 21)
	if float(r["ar"]) > 0.0:
		return
	_lap_stride_cost(r)
	var gap := h_first + h_gap * int(r["h"]) - float(r["s"])
	if gap <= H_TAKE:
		var rb := Atributos.v(people[i], "ritmo_barreira")
		var e := rng.randfn(0.0, byd(0.34, 0.24, 0.15) * (1.35 - 0.6 * rb)) + float(r["ep"]) + _lap_reach(r)
		_lap_jump(i, e, rng.randf() < 0.05, false)


## Quantas passadas um bom corredor escolhe agora: a conta que cabe na velocidade, sem trocar de perna à toa.
func lap_best_n(r: Dictionary) -> int:
	var hs := h_first + h_gap * int(r["h"])
	var run_m := hs - H_TAKE - float(r["s"])
	var best := 15
	var cost := 99.0
	var nat := lap_nat({"v": float(r.get("vi", r["v"])) * 0.985})
	for n in range(12, 20):
		var q := run_m / n / nat
		var e := maxf(0.0, q - 1.025) + maxf(0.0, 0.965 - q) * 0.75
		var pe := int(r["pe"]) if n % 2 == 1 else 1 - int(r["pe"])
		if pe != int(r["boa"]):
			e += 0.018
		if e < cost:
			cost = e
			best = n
	return best


# ------------------------------------------------------------------ 4x400: pelotão

## Contato, caixote e vácuo entre quem já saiu das raias.
func _lap_pack(dt: float) -> void:
	for r: Dictionary in run:
		r["vac"] = 1.0
	for i in people.size():
		var a: Dictionary = run[i]
		if not bool(a["livre"]) or float(a["done"]) > 0.0 or bool(a["dq"]):
			continue
		for j in people.size():
			if j == i:
				continue
			var b: Dictionary = run[j]
			if not bool(b["livre"]) or float(b["done"]) > 0.0 or bool(b["dq"]):
				continue
			var dd := float(b["s"]) - float(a["s"])
			var dy := float(b["y"]) - float(a["y"])
			if dd > 0.0 and dd < 1.25 and absf(dy) < 0.52:
				a["preso"] = 0.12
				a["vmax"] = float(b["v"]) - (0.4 if dd < 0.8 else 0.0)
			if dd > 0.7 and dd < 3.4 and absf(dy) < 0.6:
				a["vac"] = minf(float(a["vac"]), lerpf(0.55, 0.85, (dd - 0.7) / 2.7))
			if absf(dd) < 0.7 and absf(dy) < 0.62:
				# ombro com ombro: os dois abrem e perdem um pouco
				var sg := -1.0 if dy > 0.0 or (dy == 0.0 and i < j) else 1.0
				a["y"] = maxf(0.0, float(a["y"]) + sg * dt * 0.9)
				if i == me and float(a.get("toque", 0.0)) <= t:
					a["toque"] = t + 1.2
					(a["c"] as Corpo).n *= 0.985
					hud.pop("CONTATO", Hud.WHITE)
					cam.shake = 0.15


## Rival em raia livre: vai para a borda, cola em quem está à frente e sai para passar quando sobra velocidade.
func _lap_tactic(i: int, r: Dictionary, dt: float, u: float) -> float:
	var y := float(r["y"])
	var s := float(r["s"])
	var alvo := 0.10
	var rm := lap_rm(0)
	var frente := 99.0
	var fj := -1
	for j in people.size():
		if j == i or not bool(run[j]["livre"]) or bool(run[j]["dq"]):
			continue
		var dd := float(run[j]["s"]) - s
		var yj := float(run[j]["y"])
		if dd > 0.0 and dd < frente and yj < 1.0 + y and absf(yj - alvo) < 1.6:
			frente = dd
			fj = j
	var c: Corpo = r["c"]
	var livre_v := c.k * c.n
	if fj >= 0 and frente < 4.5:
		var o: Dictionary = run[fj]
		var sobra := livre_v - float(o["v"]) + (0.35 if bool(r["atk"]) or float(r["preso"]) > 0.0 else 0.0)
		var reta := not bool(r.get("cv", false))
		if bool(r.get("passa", false)):
			alvo = float(o["y"]) + 0.95
			if frente > 4.0:
				r["passa"] = false
		elif sobra > (0.12 if reta else 0.45) and frente < 3.0:
			r["passa"] = true
		else:
			alvo = clampf(float(o["y"]), 0.0, 1.2)
			u = maxf(u - 0.02, U_MIN)      # no vácuo dá para segurar
	else:
		r["passa"] = false
	# não corta para dentro em cima de ninguém
	for j in people.size():
		if j != i and bool(run[j]["livre"]) and absf(float(run[j]["s"]) - s) < 1.5:
			var yj := float(run[j]["y"])
			if yj < y and yj > alvo - 0.7:
				alvo = maxf(alvo, yj + 0.85)
	for o: Dictionary in lap_out:
		if bool(o["livre"]) and not bool(o["fim"]) and float(o["s"]) - s > -0.8 and float(o["s"]) - s < 9.0:
			var yo := float(o["y"])
			if yo < y and yo > alvo - 0.7:
				alvo = maxf(alvo, yo + 0.95)
	var resta := 0.0
	var q := fposmod(lap_q(rm, s), TAU * rm + 4.0 * Venues.TL)
	if y > 1.6 and q > PI * rm and q < PI * rm + 2.0 * Venues.TL:
		resta = maxf(12.0, PI * rm + 2.0 * Venues.TL - q)
		r["vy"] = clampf((alvo - y) * float(r["v"]) / resta, -1.2, 1.2)
	else:
		r["vy"] = lerpf(float(r["vy"]), clampf((alvo - y) * 1.6, -1.1, 1.1), 1.0 - exp(-dt * 5.0))
	return u


# ------------------------------------------------------------------ 4x400: passagem

func lap_zone(k: int) -> Vector2:
	return Vector2(400.0 * k - 10.0, 400.0 * k + 10.0)


## Cuida da passagem do corredor i. Verdadeiro quando o quadro já foi resolvido aqui (bastão no chão).
func _lap_change(i: int, dt: float) -> bool:
	var r: Dictionary = run[i]
	var leg := int(r["leg"])
	if leg >= 3:
		return false
	var k := leg + 1
	var z := lap_zone(k)
	var s := float(r["s"])
	var w := z.x + 2.0
	if s < 400.0 * k - 200.0:
		return false
	var nx := runner(i, k)
	if int(r["slot"]) == 0:
		# a 200 m da passagem o fiscal alinha quem espera na ordem da corrida, de dentro para fora
		var pos := 1
		for j in people.size():
			if j != i and not bool(run[j]["dq"]) and (int(run[j]["leg"]) >= k or (int(run[j]["leg"]) == k - 1 and int(run[j]["slot"]) > 0)):
				pos += 1
		r["slot"] = pos
		r["ry"] = 0.35 if k == 1 else 0.35 + 1.05 * (pos - 1)
		r["rs"] = w
		r["rv"] = 0.0
		r["rgo"] = false
		var e := lap_banco(i, k) if k > 1 else Vector2(-8.0, 0.35)
		r["ex"] = 400.0 * k + e.x
		r["ey"] = e.y
		r["eg"] = -PI * 0.5 if k > 1 else 0.0
		if i == me:
			note("chama perna %d no lugar %d" % [k + 1, pos])
	if not bool(r["rgo"]):
		_lap_espera(i, k, nx, w, dt)
	if float(r["drop"]) >= 0.0:
		r["v"] = move_toward(float(r["v"]), 0.0, dt * 10.0)
		r["s"] = minf(s + float(r["v"]) * dt, maxf(s, float(r["rs"]) - 0.5))
		r["drop"] = float(r["drop"]) + dt
		nx.run_at(0.0)
		runner(i).run_at(0.0)
		apanha_bastao(i, runner(i), float(r["drop"]) / 0.9)
		if float(r["drop"]) > (1.1 if i != me else 2.4) or (i == me and Ctl.hit("a") and float(r["drop"]) > 0.35):
			r["drop"] = -1.0
			(r["c"] as Corpo).n = 1.0
			r["rs"] = maxf(float(r["rs"]), float(r["s"]) + 0.4)
			r["rv"] = 1.0
			_lap_pass(i, k)
			if i == me:
				hud.pop("APANHOU", Hud.WHITE)
		return true
	var gap := float(r["rs"]) - s
	if bool(r["livre"]) and gap < 26.0 + 5.0 * absf(float(r["y"]) - float(r["ry"])):
		# procura o companheiro na raia em que ele espera
		var dy := float(r["ry"]) - float(r["y"])
		r["vy"] = clampf(dy * 2.2, -1.7, 1.7)
		r["guia"] = t + 0.05
	var vi := float(r["v"])
	if i == me:
		if not bool(r["rgo"]):
			if (Ctl.hit("a") and gap < 16.0) or gap < 2.2:
				r["rgo"] = true
				hud.pop(("SAIU CEDO" if gap > vi * 1.34 else ("BOA SAÍDA" if gap > vi * 0.98 else "SAIU TARDE")), Hud.TEAL if gap > vi * 0.98 and gap <= vi * 1.34 else Hud.GOLD)
				note("saída da perna %d a %.1f m, chegando a %.1f m/s" % [k + 1, gap, vi])
				Sfx.play("ok", 0.4)
				return false
	elif not bool(r["rgo"]):
		if not r.has("g0"):
			var bs := Atributos.v(people[i], "bastao")
			r["g0"] = clampf(1.12 + rng.randfn(0.0, byd(0.22, 0.15, 0.07) * (1.3 - 0.6 * bs)), 0.6, 1.36)
		if gap < float(r["g0"]) * vi:
			r["rgo"] = true
	if bool(r["rgo"]):
		var nc: Corpo = r["cs"][int(ordem[i][k])]
		var top := minf(nc.V * nc.k * 0.90, vi * 0.93)      # sai olhando: ajusta a velocidade a quem chega
		if float(r["rs"]) > z.y - 6.0:
			top = vi * 0.55                      # o fim da zona está perto: espera quem chega
		r["rv"] = lerpf(float(r["rv"]), top, 1.0 - exp(-dt / (1.15 if top > float(r["rv"]) else 0.5)))
		r["rs"] = float(r["rs"]) + float(r["rv"]) * dt
		r["eg"] = lerpf(float(r["eg"]), 0.0, 1.0 - exp(-dt * 7.0))
		var tz := lap_at(i, float(r["rs"]), float(r["ry"]))
		nx.transform = Transform3D(tz.basis * Basis(Vector3.UP, float(r["eg"])), tz.origin)
		nx.run_at(float(r["rv"]))
	gap = float(r["rs"]) - float(r["s"])
	_lap_hands(i, k, gap)
	if float(r["s"]) + 0.5 > z.y:
		r["dq"] = true
		if i == me:
			Sfx.aww(0.9)
			hud.say("FORA DA ZONA", "O bastão passou dos 20 m: equipe desclassificada", Hud.CORAL, 2.6)
			note("dq fora da zona")
		else:
			hud.pop("%s: PASSAGEM FORA DA ZONA" % people[i]["pais"], Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.3), 0.9)
			for q in 4:
				runner(i, q).visible = false
		return true
	if not bool(r["rgo"]):
		return false
	if i == me:
		r["cool"] = maxf(0.0, float(r["cool"]) - dt)
		if Ctl.hit("a") and float(r["cool"]) <= 0.0:
			if gap > 1.75:
				hud.pop("AINDA LONGE", Hud.CORAL)
				r["cool"] = 0.35
				return false
			var dvv := vi - float(r["rv"])
			var risco := smoothstep(1.3, 1.75, gap) * 0.5 + smoothstep(3.0, 6.0, dvv) * 0.25
			if rng.randf() < risco:
				_lap_dropped(i)
				return true
			hud.pop("PASSAGEM PERFEITA" if dvv < 1.8 and gap > 0.6 else ("PASSOU, MAS PARADO" if dvv > 3.5 else "PASSOU"), Hud.TEAL if dvv < 1.8 else Hud.GOLD)
			Sfx.play("perfeito" if dvv < 1.8 else "ok", 0.6)
			_lap_pass(i, k)
		elif gap < 0.35:
			hud.pop("EM CIMA: PERDEU EMBALO", Hud.CORAL)
			r["rv"] = float(r["rv"]) * 0.8
			_lap_pass(i, k)
		return false
	if gap < 1.1:
		if rng.randf() < 0.011 * (1.35 - Atributos.v(people[i], "bastao")):
			_lap_dropped(i)
			return true
		_lap_pass(i, k)
	return false


func _lap_dropped(i: int) -> void:
	run[i]["drop"] = 0.0
	bastao_no_chao(i, runner(i), runner(i, int(run[i]["leg"]) + 1))
	Sfx.play("barra", 0.5, 1.6)
	Sfx.aww(0.7)
	if i == me:
		hud.say("BASTÃO NO CHÃO", "{a} apanha", Hud.CORAL, 1.6)
		note("bastão caiu")
	else:
		hud.pop("%s: BASTÃO NO CHÃO" % people[i]["pais"], Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.3), 0.9)


## O bastão cai rolando à frente de quem entregava.
func bastao_no_chao(i: int, old: Athlete, nw: Athlete) -> void:
	var bn: Node3D = batons[i]
	if not Sport.draw_anim or bn.get_parent() == self:
		return
	bn.get_parent().remove_child(bn)
	add_child(bn)
	troca_maos(old, nw, 0.0, 1.0)
	var fr := old.basis.z
	var p0 := old.position + fr * 0.6 + Vector3(0, 1.0, 0)
	var p1 := old.position + fr * 1.9 + old.basis.x * 0.25 + Vector3(0, 0.03, 0)
	bn.transform = Transform3D(old.basis * Basis(Vector3.RIGHT, 1.4), p0)
	var tw := create_tween()
	tw.tween_property(bn, "position", p1.lerp(p0, 0.0), 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(bn, "rotation", Vector3(PI * 0.5, old.rotation.y + 1.2, 0), 0.4)


## Quem deixou cair se abaixa até o bastão; u vai de 0 a 1.
func apanha_bastao(i: int, a: Athlete, u: float) -> void:
	if not Sport.draw_anim:
		return
	var w := smoothstep(0.0, 0.8, u)
	a.hip_offset = Vector3(0, -0.34 * w, -0.10 * w)
	a.layers[1] = Vector3(52.0 * w, 0, 0)
	a.ik["mao_d"] = {"pos": a.transform.affine_inverse() * (batons[i] as Node3D).position, "w": w}


func _lap_pass(i: int, k: int) -> void:
	var r: Dictionary = run[i]
	var old := runner(i, k - 1)
	var nw := runner(i, k)
	old.grip[1] = 0.3
	old.held[1] = false
	old.hip_offset = Vector3.ZERO
	lap_out.append({"a": old, "nw": nw, "i": i, "k": k, "s": float(r["s"]), "y": float(r["y"]), "v": float(r["v"]), "t": 0.0, "fim": false, "g": 0.0, "slot": int(r["slot"]),
		"livre": bool(r["livre"]), "rm": lap_rm(0 if bool(r["livre"]) else int(r["lane"]))})
	nw.look = null
	var rv := maxf(1.0, float(r["rv"]))
	r["leg"] = k
	_lap_baton(i, 0)
	r["mao"] = 1.1
	r["s"] = maxf(float(r["s"]), float(r["rs"]))
	r["y"] = float(r["ry"])
	r["vy"] = 0.0
	r["slot"] = 0
	r["rgo"] = false
	r["drop"] = -1.0
	r["passa"] = false
	r.erase("g0")
	lap_leg(i, k)
	(r["c"] as Corpo).n = rv / (r["c"] as Corpo).k
	r["v"] = rv
	gesto_em(i, "encaixe", 0.6)
	if i == me:
		var pos := 1
		var lider := 0.0
		for j in people.size():
			if j != i and not bool(run[j]["dq"]):
				var dd := float(run[j]["s"]) - float(r["s"])
				lider = maxf(lider, dd)
				if dd > 0.0:
					pos += 1
		var q: Dictionary = leg_people[i][int(ordem[i][k])]
		hud.say("%dª PERNA: %s" % [k + 1, str(q["sobrenome"]).to_upper()], ("Na frente: controle o ritmo" if pos == 1 else "Recebe em %dº, a %s m do líder" % [pos, Sport.num(lider, 1)]), Hud.WHITE, 2.4)
		var guia := lap_pilot(float(r["pl"]["best"][2]))
		guia["best"] = r["pl"]["best"]
		r["pl"] = guia
		note("perna %d em %dº" % [k + 1, pos])


## Quem espera a passagem: caminha do gramado até o lugar que o fiscal deu, para de lado e olha quem vem.
func _lap_espera(i: int, k: int, nx: Athlete, w: float, dt: float) -> void:
	var r: Dictionary = run[i]
	var x := float(r["ex"])
	var y := float(r["ey"])
	var ry := float(r["ry"])
	# primeiro a raia, um passo atrás da marca; depois a marca
	var alvo := Vector2(w - 1.6, ry) if absf(y - ry) > 0.05 else Vector2(w, ry)
	var falta := alvo - Vector2(x, y)
	var v := 0.0
	var g := 0.9 if falta.length() < 0.05 else -atan2(falta.y, falta.x)
	if falta.length() > 0.02:
		v = minf(1.7, falta.length() * 2.5 + 0.3)
	for j in people.size():
		var q: Dictionary = run[j]
		if v > 0.0 and j != i and int(q["leg"]) == k - 1 and int(q["slot"]) > 0 and int(q["slot"]) < int(r["slot"]) and Vector2(float(q["ex"]), float(q["ey"])).distance_to(Vector2(x, y)) < 0.9:
			v = 0.0                        # dá a vez a quem foi chamado antes
	if falta.length() > 0.02:
		var p := Vector2(x, y).move_toward(alvo, v * dt)
		if v > 0.6 and falta.length() > 0.8:
			p += lap_afasta(nx, lap_at(i, x, y).basis) * dt
		r["ex"] = p.x
		r["ey"] = p.y
	r["eg"] = lerp_angle(float(r["eg"]), g, 1.0 - exp(-dt * 6.0))
	var t0 := lap_at(i, float(r["ex"]), float(r["ey"]))
	nx.transform = Transform3D(t0.basis * Basis(Vector3.UP, float(r["eg"])), t0.origin)
	if not Sport.draw_anim:
		return
	nx.run_at(v if v > 0.3 else 0.0)
	nx.look = runner(i).position + Vector3(0, 1.45, 0) if k > 0 and float(r["s"]) > w - 90.0 else null


## Quem caminha contorna os outros: velocidade de desvio na raia (para a frente, para fora).
func lap_afasta(a: Athlete, pista: Basis) -> Vector2:
	var out := Vector2.ZERO
	for b in ath:
		if b == a or not b.visible:
			continue
		var d := a.position - b.position
		var l := d.length()
		if l < 0.95 and l > 0.001:
			d = d / l * (0.95 - l) * 5.0
			# passa sempre pelo mesmo lado, para não travar de frente
			d += d.cross(Vector3.UP) * 0.8
			out += Vector2(d.dot(pista.z), -d.dot(pista.x))
	return out.limit_length(1.6)


## As mãos na passagem: quem chega estende a direita, quem sai abre a esquerda para trás e olha o bastão.
func _lap_hands(i: int, k: int, gap: float) -> void:
	if not Sport.draw_anim:
		return
	var r: Dictionary = run[i]
	var old := runner(i, k - 1)
	var nw := runner(i, k)
	var u := smoothstep(2.6, 1.5, gap) if bool(r["rgo"]) else 0.0
	troca_maos(old, nw, u, 1.16)
	nw.look = old.position + Vector3(0, 1.3, 0) if gap > 0.9 else null


## Aproxima a mão direita de quem entrega e a esquerda de quem recebe do mesmo ponto, à altura h.
func troca_maos(old: Athlete, nw: Athlete, u: float, h: float, mo := 1, mn := 0) -> void:
	var nm := ["mao_e", "mao_d"]
	if u <= 0.01:
		old.ik.erase(nm[mo])
		nw.ik.erase(nm[mn])
		return
	var to := old.transform
	var tn := nw.transform
	var d := tn.origin - to.origin
	# o ponto de encontro fica a meio caminho, limitado pelo braço de cada um
	var lado := old.basis.x * (-0.10 if mo == 1 else 0.10)
	var pm := to.origin + d * 0.54 + Vector3(0, h, 0) + lado * 0.5
	var frente := d.normalized() if d.length() > 0.1 else old.basis.z
	var po := pm - frente * 0.10
	var pn := pm + frente * 0.06
	var so := -1.0 if mo == 1 else 1.0
	var sn := -1.0 if mn == 1 else 1.0
	old.ik[nm[mo]] = {"pos": to.affine_inverse() * po, "w": u, "polo": Vector3(0.5 * so, -0.8, -0.3)}
	nw.ik[nm[mn]] = {"pos": tn.affine_inverse() * pn, "w": u, "polo": Vector3(0.7 * sn, 0.3, -0.5)}


## Quem entregou desacelera na própria linha, dá passagem a quem vem atrás e sai para o gramado quando a zona esvazia.
func _lap_leaving(dt: float) -> void:
	for o: Dictionary in lap_out:
		var a: Athlete = o["a"]
		if not a.visible or bool(o["fim"]):
			continue
		var tt := float(o["t"]) + dt
		o["t"] = tt
		var i := int(o["i"])
		var k := int(o["k"])
		var rm := float(o["rm"])
		var s := float(o["s"])
		var y := float(o["y"])
		if tt < 0.45 and o.has("nw"):
			troca_maos(a, o["nw"], 1.0 - smoothstep(0.05, 0.4, tt), 1.16)
		elif o.has("nw"):
			troca_maos(a, o["nw"], 0.0, 1.16)
			o.erase("nw")
		var v := maxf(0.8, float(o["v"]) - dt * 3.6)
		o["v"] = v
		# espera todo mundo passar antes de cruzar a pista
		var falta := 0
		for j in people.size():
			if not bool(run[j]["dq"]) and int(run[j]["leg"]) < k:
				falta += 1
		var ga := INF
		if ((falta == 0 and tt > 2.5) or tt > 11.0) and v < 2.0:
			# quem chegou primeiro está mais à frente e por dentro: todos cruzam em diagonais que não se encontram
			if not o.has("alvo"):
				o["alvo"] = Vector2(maxf(s + 1.0, 400.0 * k + 14.0 + 1.35 * (8 - int(o["slot"]))) if bool(o["livre"]) else s + 3.0, -(rm - lap_rm(0)) - 2.4 - 1.3 * (3 - k))
			var f: Vector2 = (o["alvo"] as Vector2) - Vector2(s, y)
			v = minf(1.6, f.length() * 2.0 + 0.2)
			ga = atan2(-f.y, f.x)
			for o2: Dictionary in lap_out:
				if o2 != o and int(o2["k"]) == k and not bool(o2["fim"]) and int(o2["slot"]) < int(o["slot"]) and (o2["a"] as Athlete).position.distance_to(a.position) < 0.85:
					v = 0.0
			var p := Vector2(s, y).move_toward(o["alvo"], v * dt) + lap_afasta(a, lap_xf(rm, s, y).basis) * dt
			o["fim"] = f.length() < 0.25
			o["s"] = p.x
			o["y"] = p.y
		var vy := 0.0
		if ga == INF:
			for j in people.size():
				var q: Dictionary = run[j]
				if bool(q["dq"]) or float(q["v"]) < 3.0 or (int(q["leg"]) == k - 1 and j == i):
					continue
				if lap_rm(0 if bool(q["livre"]) else int(q["lane"])) != rm:
					continue
				var ds := s - float(q["s"])
				if ds > -0.8 and ds < 7.0 and absf(float(q["y"]) - y) < 0.95:
					vy = 1.3 if y >= float(q["y"]) else -1.3
			o["s"] = s + v * dt
			o["y"] = y + vy * dt
			ga = atan2(-vy, maxf(0.6, v))
		o["g"] = lerp_angle(float(o["g"]), -PI * 0.5 if bool(o["fim"]) else ga, 1.0 - exp(-dt * 5.0)) if not bool(o["fim"]) else -PI * 0.5
		var tr := lap_xf(rm, float(o["s"]), float(o["y"]))
		a.transform = Transform3D(tr.basis * Basis(Vector3.UP, float(o["g"])), tr.origin)
		a.layers.erase(1)
		a.hip_turn = Quaternion.IDENTITY
		a.look = null
		a.run_at(v if not bool(o["fim"]) else 0.0)
	# o bastão vem na mão esquerda e troca para a direita na primeira reta de passadas
	for i in (people.size() if relay else 0):
		if float(run[i]["mao"]) > 0.0:
			run[i]["mao"] = float(run[i]["mao"]) - dt
			if float(run[i]["mao"]) <= 0.0:
				_lap_baton(i, 1)


## Põe o bastão do corredor i na mão pedida (0 esquerda, 1 direita).
func _lap_baton(i: int, mao: int) -> void:
	var bn: Node3D = batons[i]
	var a := runner(i)
	if bn.get_parent() != null:
		bn.get_parent().remove_child(bn)
	a.hold(mao, bn)
	a.grip[mao] = 1.0
	a.grip[1 - mao] = 0.35
	a.held[1 - mao] = false


# ------------------------------------------------------------------ corpo em cena

func lap_anim(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	if hurdles > 0 and float(r["done"]) < 0.0 and float(r["fall"]) <= 0.0:
		_lap_flight(i, lap_n[mini(9, int(r["h"]))] if i == me else lap_best_n(r))
	if not Sport.draw_anim and i != me:
		return
	if float(r["pow"]) == 0.0:
		return
	var a := runner(i)
	var v := float(r["v"])
	var y := float(r["y"])
	var tr := lap_at(i, float(r["s"]), y)
	var alvo := 0.0
	if bool(r.get("cv", false)) and float(r["done"]) < 0.0:
		alvo = atan(v * v / (9.81 * (lap_rm(int(r["lane"])) + y))) * 0.95
	r["lean"] = lerpf(float(r["lean"]), alvo, 1.0 - exp(-dt * 5.0))
	var yaw := atan2(-float(r["vy"]), maxf(v, 2.0))
	a.transform = Transform3D(tr.basis * Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -float(r["lean"])), tr.origin)
	if float(r["fall"]) > 0.0 or float(r["drop"]) >= 0.0:
		return
	if float(r["ar"]) > 0.0 and float(r["jump"]) >= 0.0:
		var tk := float(r.get("tk", H_TAKE))
		_sobre(a, float(r["s"]) - (h_first + h_gap * (int(r["h"]) - 1)), tk, H_TAKE + H_LAND - tk, int(r["pe"]) == 0, 0.7 if bool(r.get("alto", false)) else 0.0)
		return
	_pousou(a)
	a.run_at(v)
	var c: Corpo = r["c"]
	var d := float(r["s"]) - (int(r["leg"]) * leg_m if relay else 0.0)
	var ini := 40.0 if not relay or int(r["leg"]) == 0 else 12.0
	var lean := ini * (1.0 - smoothstep(0.0, 28.0, d)) + 3.0
	var dip := 0.0
	var falta := dist - float(r["s"])
	if float(r["done"]) < 0.0:
		if falta < 1.6:
			dip = (18.0 if r.has("dip") else 0.0) if i == me else 16.0 * smoothstep(1.6, 0.4, falta)
		# lactato: o tronco abre para trás e os ombros sobem
		if d > leg_m * 0.6:
			lean -= 7.0 * smoothstep(0.35, 0.0, c.E) * smoothstep(0.3, 1.0, c.T)
	else:
		lean = 0.0
	var tilt: Vector3 = a.layers.get(1, Vector3(lean * 0.35, 0, 0))
	a.layers[1] = tilt.lerp(Vector3(lean * 0.35 + dip, 0, 0), 1.0 - exp(-dt * 12.0))
	a.hip_turn = Quaternion(Vector3.RIGHT, deg_to_rad(maxf(-4.0, lean) * 0.65))
	var punho := lerpf(0.35, 0.95, c.T)
	if not relay or float(r["mao"]) <= 0.0:
		a.grip[0] = punho
	if not relay or float(r["mao"]) > 0.0:
		a.grip[1] = punho


## No ar sobre a barreira: z metros depois da travessa, take de impulso, land de queda.
func _sobre(a: Athlete, z: float, take: float, land: float, esq: bool, solto: float) -> void:
	var hh := (0.914 if not fem else 0.762) if lap else (1.067 if not fem else 0.838)
	a.set_rig(Cena.barreirista(z, take, land, a.hip_h, hh, esq, solto), 0.06)
	a.hip_turn = Quaternion.IDENTITY
	a.layers[1] = Vector3.ZERO
	a.set_meta("voo", 1 if esq else 0)


## De volta à corrida: o ciclo recomeça com o pé de ataque no chão e o outro joelho já à frente (LEFT_SWING é o joelho direito à frente).
func _pousou(a: Athlete) -> void:
	if not a.has_meta("voo"):
		return
	var ph := float(Manner.LEFT_SWING["corrida"]) + 0.25 + 0.5 * int(a.get_meta("voo"))
	a.remove_meta("voo")
	if a.mode == 1:
		a.play("corrida", {"blend": 0.10, "from": fposmod(ph, 1.0) * Clips.length("corrida")})


# ------------------------------------------------------------------ câmeras

func lap_cams(_dt: float) -> void:
	var r: Dictionary = run[me]
	var s := float(r["s"])
	var c := lap_at(me, s, float(r["y"]))
	var f := c.basis.z
	var side := c.basis.x
	var out_y := (0.0 if bool(r["livre"]) else lap_rm(int(r["lane"])) - lap_rm(0)) + float(r["y"])
	var resta := dist - s
	if float(r["done"]) > 0.0:
		cam.tripod = false
		cam.tele = 2.4
		cam.to(c.origin + f * 6.5 + side * (out_y + 2.2) + Vector3(0, 1.75, 0), c.origin + Vector3(0, 1.15, 0), 34, 4.0)
		return
	if TvCam.mode != 0:
		cam.to(c.origin - f * 6.4 - side * 2.2 + Vector3(0, 3.2, 0), c.origin + f * 7.0 + side * 0.6 + Vector3(0, 0.8, 0), 52, 6.0)
		return
	var shot := "volta"
	var volta := fposmod(-resta, 2.0 * PI * lap_rm(0) + 4.0 * Venues.TL)     # metros desde a última passagem na chegada
	var total := 2.0 * PI * lap_rm(0) + 4.0 * Venues.TL
	var reta := total - 2.0 * Venues.TL
	if relay and int(r["leg"]) < 3 and absf(fposmod(s + 200.0, 400.0) - 200.0) < 24.0 and s > 100.0:
		shot = "passagem"
	elif volta > reta - 52.0 and volta < reta + 14.0:
		shot = "curva"                     # do gramado, com a curva inteira e a reta que vem
	elif volta >= reta + 14.0 and resta < 90.0:
		shot = "reta"
	if shot != lap_shot and s > 3.0:
		lap_shot = shot
		cam.set_meta("corta", true)
	var corta: bool = cam.has_meta("corta")
	if corta:
		cam.remove_meta("corta")
	var p: Vector3
	var alvo := c.origin + Vector3(0, 0.95, 0)
	var z := 40.0
	match shot:
		"curva":
			cam.tele = 1.0
			cam.tripod = false
			p = Vector3(-Venues.TL + 24.0, 5.2, Venues.TR - 7.0)
			alvo += f * 2.0
			z = clampf(rad_to_deg(2.0 * atan(4.4 / p.distance_to(alvo))), 10.0, 40.0)
		"reta":
			cam.tele = 1.0
			cam.tripod = false
			p = Vector3(Venues.TL + 27.0, 4.4, Venues.TR + 0.6)      # de frente, por cima da raia 1: o poste do foto-finish fica de lado
			alvo += f * 1.0
			z = clampf(rad_to_deg(2.0 * atan(3.3 / p.distance_to(alvo))), 5.0, 34.0)
		"passagem":
			cam.tele = 1.6
			cam.tripod = false
			var lead := 4.0
			if bool(r["rgo"]):
				lead = clampf((float(r["rs"]) - s) * 0.5, 0.8, 5.0)
			# entre a pista e a arquibancada dos juízes, que ficava na frente da troca
			p = c.origin + f * (lead + 2.0) + side * (out_y + 5.4) + Vector3(0, 2.7, 0)
			alvo = c.origin + f * lead + Vector3(0, 0.85, 0)
			z = 48.0
		_:
			cam.tele = 2.2
			cam.tripod = true
			var u := smoothstep(0.0, 14.0, s)
			p = c.origin + f * lerpf(4.6, 6.6, u) + side * 7.0 + Vector3(0, lerpf(1.7, 2.8, u), 0)
			alvo += f * 1.4 * u - side * 0.5
			z = 41.0
	if corta:
		cam.cut(p, alvo, z)
	else:
		cam.to(p, alvo, z, 6.0)


# ------------------------------------------------------------------ na tela

func lap_menu_hud(h: Hud) -> void:
	var w := 720.0
	var r0 := Rect2(h.W * 0.5 - w * 0.5, h.H * 0.5 - 170, w, 350)
	if relay:
		h.rect(r0, Color(Hud.NAVY, 0.92), 12)
		h.text(Vector2(h.W * 0.5, r0.position.y + 32), "ORDEM DA EQUIPE", 28, Hud.GOLD, "destaque", 0, 5)
		var papel := ["larga nos blocos e corre em raia", "corta para dentro depois da curva", "disputa a posição no pelotão", "fecha a prova"]
		for k in 4:
			var y := r0.position.y + 84 + k * 62
			var q: Dictionary = leg_people[me][int(ordem[me][k])]
			var cc: Corpo = run[me]["cs"][int(ordem[me][k])]
			var on := k == lap_cur
			if on:
				h.slab(Rect2(r0.position.x + 20, y - 24, w - 40, 54), Color(Hud.TEAL, 0.35), 10)
			h.text(Vector2(r0.position.x + 44, y + 4), str(k + 1), 34, Hud.GOLD, "numero")
			h.text(Vector2(r0.position.x + 74, y - 7), str(q["sobrenome"]), 25, Hud.WHITE, "texto_forte", -1, 4)
			h.text(Vector2(r0.position.x + 74, y + 16), papel[k], 17, Color(1, 1, 1, 0.7), "texto", -1, 3)
			var ex: Array = lap_forte(q)
			h.text(Vector2(r0.end.x - 40, y - 7), "400 m em %s" % Sport.fmt_time(lap_tempo(cc), 1), 23, Hud.WHITE, "numero", 1)
			h.text(Vector2(r0.end.x - 40, y + 16), str(ex[0]), 17, Hud.TEAL, "texto_forte", 1, 3)
		h.hint("{up}{down} escolhe a perna  ·  {left}{right} troca o atleta de lugar  ·  {a} confirma", h.H - 50, 24)
		return
	h.rect(r0, Color(Hud.NAVY, 0.92), 12)
	var tit := "AJUSTE DOS BLOCOS" if lap_menu_i == 0 else ("PASSADAS ENTRE BARREIRAS" if hurdles > 0 else "PLANO DE CORRIDA")
	h.text(Vector2(h.W * 0.5, r0.position.y + 34), "RAIA %d  ·  %s" % [int(run[me]["lane"]) + 1, tit], 28, Hud.GOLD, "destaque", 0, 5)
	var l: Array = [["AGRUPADO", "sai mais rápido, acelera menos"], ["MÉDIO", "equilíbrio entre saída e aceleração"], ["ALONGADO", "sai mais lento, acelera mais"]] if lap_menu_i == 0 else lap_list()
	for k in 3:
		var y := r0.position.y + 92 + k * 62
		var on := k == pick
		if on:
			h.slab(Rect2(r0.position.x + 30, y - 26, w - 60, 54), Color(Hud.TEAL, 0.35), 10)
		h.text(Vector2(r0.position.x + 60, y - 8), str(l[k][0]), 26, Hud.WHITE if on else Color(1, 1, 1, 0.6), "texto_forte", -1, 4)
		h.text(Vector2(r0.position.x + 60, y + 15), str(l[k][1]), 18, Hud.WHITE if on else Color(1, 1, 1, 0.5), "texto", -1, 3)
	var ln := int(run[me]["lane"])
	var dica := "Raia de dentro: curva fechada, mas você vê todo mundo à frente." if ln < 3 else ("Raia de fora: curva aberta, mas você não vê quase ninguém." if ln > 5 else "Raia do meio: referência dos dois lados.")
	h.text(Vector2(h.W * 0.5, r0.end.y - 58), dica, 19, Hud.WHITE, "texto", 0, 3)
	h.text(Vector2(h.W * 0.5, r0.end.y - 28), "Seu ponto forte: %s" % str(lap_forte(P())[0]).to_lower(), 19, Hud.TEAL, "texto_forte", 0, 3)
	h.hint("{up}{down} escolhe  ·  {a} confirma", h.H - 50, 26)


func lap_forte(p: Dictionary) -> Array:
	var best := ""
	var bv := -9.0
	for k: String in ["largada", "aceleracao", "vel_max", "resist_vel", "curva", "ataque_barreira", "ritmo_barreira"]:
		if (p.get("atr", {}) as Dictionary).has(k) and Atributos.v(p, k) > bv:
			bv = Atributos.v(p, k)
			best = k
	return [Atributos.rotulo(best) if best != "" else "", best]


func lap_tempo(c: Corpo) -> float:
	return float(c.get_meta("best")[0])


func lap_phase(d: float) -> String:
	if d < 40.0:
		return "SAÍDA"
	var fim := leg_m - 2.0 * Venues.TL
	if d > fim:
		return "RETA FINAL"
	if leg_m < 300.0:
		return "CURVA" if d < fim - 16.0 else "SAÍDA DA CURVA"
	if d < 115.0:
		return "PRIMEIRA CURVA"
	if d < 200.0:
		return "RETA OPOSTA"
	return "CURVA FINAL"


func lap_hud(h: Hud) -> void:
	var r: Dictionary = run[me]
	var c: Corpo = r["c"]
	var d := float(r["s"]) - (int(r["leg"]) * leg_m if relay else 0.0)
	h.bar(Rect2(h.W - 348, 178, 300, 10), clampf(float(r["s"]) / dist, 0, 1), Hud.CORAL)
	_lap_partials(h)
	if float(r["done"]) > 0.0 or bool(r["dq"]):
		return
	if float(r["pow"]) == 0.0:
		h.hint("{a} LARGAR!", -1, 44)
		return
	if float(r["drop"]) >= 0.0:
		h.hint("{a} apanha o bastão!", h.H - 50, 30)
		return
	if relay and int(r["leg"]) < 3 and int(r["slot"]) > 0 and float(r["rs"]) - float(r["s"]) < 34.0:
		_lap_change_hud(h, r)
		return
	# painel do corpo: esforço com a faixa do plano, reserva, tensão
	var x0 := h.W * 0.5 - 330.0
	var y0 := h.H - 214.0
	var pl: Dictionary = r["pl"]
	var o := lap_piloto(pl, d, c, relay and int(r["leg"]) > 0)
	var span := 1.0 - U_MIN
	var g := (float(o[0]) - U_MIN) / span
	var titulo := lap_phase(d)
	if relay:
		titulo = "%dª PERNA · %s" % [int(r["leg"]) + 1, titulo]
	h.slab(Rect2(x0 - 24, y0 - 78, 712, 158), Color(Hud.NAVY, 0.62), 12)
	h.text(Vector2(h.W * 0.5, y0 - 52), titulo, 22, Hud.WHITE, "destaque", 0, 6)
	h.bar(Rect2(x0, y0, 400, 18), (float(r["u"]) - U_MIN) / span, Hud.CORAL, Vector2(g - 0.11, g + 0.11), Vector2(g - 0.045, g + 0.045), "ESFORÇO")
	h.text(Vector2(x0 + 400, y0 - 20), "SOLTO" if bool(r["sol"]) else ("ATAQUE" if bool(r["kick"]) else "%d%%" % roundi(float(r["u"]) * 100.0)), 21, Hud.CORAL if bool(r["atk"]) else (Hud.TEAL if bool(r["sol"]) else Hud.WHITE), "destaque", 1, 5)
	var ce := Hud.TEAL if c.E > 0.45 else (Hud.GOLD if c.E > 0.18 else Hud.CORAL)
	h.bar(Rect2(x0, y0 + 52, 188, 14), c.E, ce, Vector2(-1, -1), Vector2(-1, -1), "RESERVA")
	var ct := Hud.TEAL if c.T < 0.35 else (Hud.GOLD if c.T < 0.7 else Hud.CORAL)
	h.bar(Rect2(x0 + 212, y0 + 52, 188, 14), c.T, ct, Vector2(-1, -1), Vector2(-1, -1), "TENSÃO")
	if hurdles > 0 and int(r["h"]) < hurdles:
		_lap_hurdle_hud(h, r, x0 + 440.0, y0)
		h.hint("{up}{down} esforço  ·  {left} mais passadas {right} menos  ·  {a} ataca a barreira na hora do anel  ·  {x} solta", h.H - 50, 21)
		return
	if bool(r["livre"]):
		_lap_pack_hud(h, r, x0 + 440.0, y0)
		h.hint("{left}{right} muda de linha  ·  {up}{down} esforço  ·  {x} solta  ·  {a} " + ("projeta o peito a 1 m" if dist - float(r["s"]) < 14.0 else "ataca"), h.H - 50, 23)
		return
	_lap_lane_hud(h, r, x0 + 440.0, y0)
	if dist - float(r["s"]) < 14.0:
		h.hint("{a} projeta o peito a 1 m da linha", h.H - 50, 26)
	elif leg_m < 300.0 and not bool(r["kick"]):
		h.hint("{left} inclina para dentro  ·  {x} solta os ombros  ·  {a} na saída da curva: estilingue", h.H - 50, 23)
	elif not bool(r["kick"]):
		h.hint("{left} inclina para dentro  ·  {up}{down} esforço  ·  {x} solta os ombros  ·  {a} ataca, uma vez só", h.H - 50, 23)
	else:
		h.hint("{x} solta os ombros quando a tensão subir  ·  {a} projeta o peito a 1 m da linha", h.H - 50, 23)


## A raia vista de cima: a linha de dentro em vermelho, o pé do atleta, a faixa boa.
func _lap_lane_hud(h: Hud, r: Dictionary, x: float, y: float) -> void:
	var cv := bool(r.get("cv", false))
	var rc := Rect2(x, y, 220, 18)
	h.rect(rc.grow(5), Color(Hud.NAVY, 0.88), 5)
	h.text(Vector2(x, y - 20), "LINHA DA RAIA %d" % (int(r["lane"]) + 1), 21, Hud.WHITE, "texto_forte", -1, 5)
	var X := func(v: float) -> float: return x + 220.0 * clampf((v + 0.24) / 1.2, 0.0, 1.0)
	h.draw_rect(Rect2(x, y, float(X.call(-0.14)) - x, 18), Color(Hud.CORAL, 0.9))
	h.draw_rect(Rect2(float(X.call(-0.02)), y, float(X.call(0.22)) - float(X.call(-0.02)), 18), Color(Hud.TEAL, 0.75 if cv else 0.25))
	h.draw_rect(Rect2(float(X.call(float(r["y"]))) - 3, y - 6, 6, 30), Color.WHITE)
	var txt := ""
	if lap_seen.is_empty():
		txt = "Você não vê ninguém à frente"
	else:
		var a: Array = lap_seen[0]
		var dd := float(a[1])
		txt = "À vista: %s, %s" % [people[int(a[0])]["pais"], ("%s m à frente" % Sport.num(dd, 1)) if dd > 0.0 else ("você ganha por %s m" % Sport.num(-dd, 1))]
	h.text(Vector2(x, y + 56), txt, 19, Hud.WHITE, "texto_forte", -1, 4)


func _lap_hurdle_hud(h: Hud, r: Dictionary, x: float, y: float) -> void:
	var k := int(r["h"])
	h.text(Vector2(x, y - 20), "BARREIRA %d DE %d" % [k + 1, hurdles], 21, Hud.WHITE, "texto_forte", -1, 5)
	var q := float(r.get("fit", 1.0)) if k > 0 else 1.0
	var st := "cabe na passada" if q <= 1.035 and q >= 0.95 else ("esticando: ponha mais passadas" if q > 1.0 else "picando: tire passadas")
	h.text(Vector2(x, y + 10), "%d passadas" % int(r["N"]), 26, Hud.TEAL if st.begins_with("cabe") else Hud.GOLD, "destaque", -1, 5)
	h.text(Vector2(x, y + 36), st, 18, Hud.WHITE, "texto_forte", -1, 4)
	if k < 9:
		var nx: int = lap_n[k + 1]
		var troca := nx % 2 == 0
		h.text(Vector2(x, y + 60), "Próximo intervalo: %d%s" % [nx, "  (troca a perna)" if troca else ""], 18, Hud.GOLD if troca else Hud.WHITE, "texto_forte", -1, 4)
	if int(r["pe"]) != int(r["boa"]):
		h.text(Vector2(x, y + 82), "Ataque com a perna fraca (%s)" % lap_side(int(r["pe"])).to_lower(), 18, Hud.CORAL, "texto_forte", -1, 4)
	if float(r["ar"]) <= 0.0:
		var tp := (h_first + h_gap * k - H_TAKE - float(r["s"])) / maxf(3.0, float(r["v"]))
		if tp < 1.1:
			h.ring(clampf(1.0 - (tp - 0.07) / 1.0, 0.0, 1.2), tp < 0.24, "a", "", Vector2(h.W * 0.5, h.H * 0.40))


func _lap_pack_hud(h: Hud, r: Dictionary, x: float, y: float) -> void:
	# pelotão visto de cima: 14 m para a frente, 6 m para trás, as três primeiras raias
	var rc := Rect2(x, y - 34, 230, 104)
	h.rect(rc.grow(5), Color(Hud.NAVY, 0.88), 6)
	for k in 4:
		var yy := rc.position.y + 100.0 - k * 32.0
		h.draw_rect(Rect2(rc.position.x, yy, rc.size.x, 1.5), Color(1, 1, 1, 0.35))
	for i in people.size():
		if bool(run[i]["dq"]) or not bool(run[i]["livre"]) or float(run[i]["done"]) > 0.0:
			continue
		var dd := float(run[i]["s"]) - float(r["s"])
		if dd < -6.0 or dd > 14.0:
			continue
		var p := Vector2(rc.position.x + rc.size.x * (dd + 6.0) / 20.0, rc.position.y + 100.0 - 32.0 * clampf(float(run[i]["y"]) / 1.22 + 0.3, 0.0, 3.1))
		h.draw_circle(p, 8.0 if i == me else 6.5, Hud.CORAL if i == me else Color.WHITE, true, -1, true)
		if i != me:
			h.text(p + Vector2(0, -13), str(people[i]["pais"]), 13, Hud.WHITE, "texto_forte", 0, 3)
	var txt := ""
	if float(r["preso"]) > 0.0:
		txt = "PRESO: saia para fora"
	elif float(r["vac"]) < 0.9:
		txt = "No vácuo"
	elif bool(r.get("cv", false)) and float(r["y"]) > 0.7:
		txt = "Por fora na curva: corre mais metros"
	h.text(Vector2(x, y + 88), txt, 19, Hud.CORAL if txt.begins_with("PRESO") else Hud.TEAL, "texto_forte", -1, 4)


func _lap_change_hud(h: Hud, r: Dictionary) -> void:
	var gap := float(r["rs"]) - float(r["s"])
	var z := lap_zone(int(r["leg"]) + 1)
	var rc := Rect2(h.W * 0.5 - 330, h.H - 232, 660, 40)
	var a0 := z.x - 24.0
	var X := func(p: float) -> float: return rc.position.x + rc.size.x * clampf((p - a0) / (z.y + 2.0 - a0), 0.0, 1.0)
	h.slab(Rect2(rc.position.x - 20, rc.position.y - 76, rc.size.x + 40, 136), Color(Hud.NAVY, 0.72), 12)
	h.rect(rc.grow(5), Color(Hud.NAVY, 0.88), 10)
	var x0: float = X.call(z.x)
	var x1: float = X.call(z.y)
	h.draw_rect(Rect2(x0, rc.position.y, x1 - x0, rc.size.y), Color(Hud.GOLD, 0.35))
	h.text(Vector2((x0 + x1) * 0.5, rc.position.y - 16), "ZONA DE PASSAGEM (20 m)", 16, Hud.WHITE, "texto_forte", 0, 4)
	h.draw_circle(Vector2(float(X.call(float(r["s"]) + 0.5)), rc.position.y + 20), 9, Hud.CORAL, true, -1, true)
	h.draw_circle(Vector2(float(X.call(float(r["rs"]))), rc.position.y + 20), 9, Hud.TEAL, true, -1, true)
	var ok := false
	if bool(r["rgo"]):
		ok = gap <= 1.4
		h.text(Vector2(h.W * 0.5, h.H - 280), "DISTÂNCIA %s m" % Sport.num(gap, 1), 24, Hud.TEAL if ok else Hud.WHITE, "destaque", 0, 5)
		h.hint("{a} entrega o bastão com menos de 1,4 m", h.H - 50, 26)
	else:
		ok = gap < float(r["v"]) * 1.34 and gap > float(r["v"]) * 0.98
		h.text(Vector2(h.W * 0.5, h.H - 280), "CHEGA A %s km/h  ·  %s m" % [Sport.num(float(r["v"]) * 3.6, 0), Sport.num(gap, 1)], 24, Hud.TEAL if ok else Hud.WHITE, "destaque", 0, 5)
		h.hint("{a} faz o próximo sair: quem chega cansado pede saída mais tarde", h.H - 50, 26)


func _lap_partials(h: Hud) -> void:
	if lap_parc.is_empty():
		return
	var n := mini(5, lap_parc.size())
	var x := h.W - 348.0
	var y := 300.0
	h.rect(Rect2(x, y, 300, 34 + n * 30), Color(Hud.NAVY, 0.84), 8)
	h.text(Vector2(x + 14, y + 18), "PARCIAL", 17, Hud.GOLD, "texto_forte", -1)
	h.text(Vector2(x + 190, y + 18), "TRECHO", 17, Hud.GOLD, "texto_forte", 1)
	h.text(Vector2(x + 286, y + 18), "PLANO" if not relay else "LUGAR", 17, Hud.GOLD, "texto_forte", 1)
	for k in n:
		var l: Array = lap_parc[lap_parc.size() - n + k]
		var yy := y + 46 + k * 30
		h.text(Vector2(x + 14, yy), str(l[0]), 19, Hud.WHITE, "texto_forte", -1)
		h.text(Vector2(x + 190, yy), Sport.num(l[2], 2), 21, Hud.WHITE, "numero", 1)
		var df := float(l[4])
		if relay:
			h.text(Vector2(x + 286, yy), "%dº" % int(l[3]), 21, Hud.TEAL if int(l[3]) <= 3 else Hud.WHITE, "numero", 1)
		else:
			h.text(Vector2(x + 286, yy), "%s%s" % ["+" if df >= 0.0 else "-", Sport.num(absf(df), 2)], 21, Hud.TEAL if df <= 0.0 else Hud.GOLD, "numero", 1)


# ------------------------------------------------------------------ robô

func lap_bot(_dt: float) -> void:
	var r: Dictionary = run[me]
	var tick := int(t * 10.0) % 2 == 0
	if state == "ajuste":
		if st_t < 0.6:
			return
		if relay:
			if not lb.has("trocas"):
				lb["trocas"] = rng.randi() % 3
			if int(lb["trocas"]) > 0 and lap_cur < 2:
				if tick:
					Ctl.bot_dir.x = 1.0
					if not bool(lb.get("on", false)):
						lb["trocas"] = int(lb["trocas"]) - 1
				lb["on"] = tick
			else:
				Ctl.bot_btn["a"] = tick
			return
		var key := "p%d" % lap_menu_i
		if not lb.has(key):
			lb[key] = rng.randi() % 3
		if pick != int(lb[key]):
			Ctl.bot_dir.y = ((1.0 if pick > int(lb[key]) else -1.0) if tick else 0.0)
		else:
			Ctl.bot_btn["a"] = tick
		return
	if state != "corrida" or float(r["done"]) > 0.0 or bool(r["dq"]):
		return
	if float(r["pow"]) == 0.0:
		return
	if float(r["fall"]) > 0.0:
		return
	var c: Corpo = r["c"]
	var leg := int(r["leg"]) if relay else 0
	var d := float(r["s"]) - leg * leg_m
	if int(lb.get("leg", -1)) != leg:
		lb["leg"] = leg
		lb["du"] = rng.randfn(0.0, 0.032)
		lb["da"] = rng.randfn(0.0, 12.0) * leg_m / 400.0
		lb["g"] = rng.randfn(0.0, 0.9)
		lb["ps"] = rng.randf_range(0.75, 1.25)
	var o := lap_piloto(r["pl"], d, c, leg > 0)
	var u := clampf(float(o[0]) + (float(lb["du"]) if float(o[0]) < 1.0 else 0.0), U_MIN, 1.0)
	if absf(u - float(r["u"])) > 0.008:
		Ctl.bot_dir.y = signf(u - float(r["u"]))
	Ctl.bot_btn["x"] = bool(o[2]) or (c.T > 0.75 and fposmod(t, 1.6) < 0.35 and dist - float(r["s"]) > 12.0)
	# passagem
	if relay and leg < 3 and int(r["slot"]) > 0:
		var gap := float(r["rs"]) - float(r["s"])
		if float(r["drop"]) >= 0.0:
			Ctl.bot_btn["a"] = float(r["drop"]) > 0.6 and tick
			return
		if bool(r["rgo"]):
			Ctl.bot_btn["a"] = gap < float(lb["ps"]) and tick
			return
		if gap < 26.0:
			Ctl.bot_btn["a"] = gap < float(r["v"]) * 1.14 + float(lb["g"])
			return
	if hurdles > 0 and int(r["h"]) < hurdles:
		var k := int(r["h"])
		if int(lb.get("h", -1)) != k:
			lb["h"] = k
			lb["tp"] = clampf(rng.randfn(0.09, 0.055), 0.0, 0.3)
			lb["ajusta"] = 0
			lb["viu"] = false
		var tp := (h_first + h_gap * k - H_TAKE - float(r["s"])) / maxf(3.0, float(r["v"]))
		Ctl.bot_btn["a"] = tp < float(lb["tp"]) and not r.has("arm_t") and float(r["ar"]) <= 0.0
		if not bool(lb["viu"]) and tp < 2.0 and k < 9:
			lb["viu"] = true               # decide no meio do intervalo, já na velocidade de cruzeiro
			lb["ajusta"] = lap_n[k + 1] - lap_best_bot(r)
		if int(lb["ajusta"]) != 0 and k > 0 and k < 9 and float(r["ar"]) <= 0.0 and tick and not bool(lb.get("on", false)):
			Ctl.bot_dir.x = 1.0 if int(lb["ajusta"]) > 0 else -1.0
			lb["ajusta"] = int(lb["ajusta"]) - signi(int(lb["ajusta"]))
			lb["on"] = true
		elif not tick:
			lb["on"] = false
		return
	var left := dist - float(r["s"])
	if left < 4.5:
		if not lb.has("dip"):
			lb["dip"] = rng.randfn(1.05, 0.25)
		Ctl.bot_btn["a"] = left < float(lb["dip"])
	elif not bool(r["kick"]):
		Ctl.bot_btn["a"] = d > float(r["pl"]["atk"]) + float(lb["da"]) and tick
	if bool(r["livre"]):
		var q := {"y": r["y"], "s": r["s"], "vy": 0.0, "c": c, "atk": r["atk"], "preso": r["preso"], "cv": r.get("cv", false), "v": r["v"], "passa": lb.get("passa", false)}
		_lap_tactic(me, q, 1.0, u)
		lb["passa"] = q["passa"]
		var vy := float(q["vy"])
		if absf(vy) > 0.22:
			Ctl.bot_dir.x = clampf(vy / 1.25, -1.0, 1.0)
	elif bool(r.get("cv", false)) and float(r["y"]) > 0.14 + 0.05 * sin(t * 0.9 + float(lb["da"])):
		Ctl.bot_dir.x = -1.0


func lap_best_bot(r: Dictionary) -> int:
	var q := r.duplicate()
	q["s"] = h_first + h_gap * mini(9, int(r["h"])) + H_LAND
	q["h"] = mini(9, int(r["h"]) + 1)
	q["vi"] = float(r["v"]) * (1.0 if float(r["ar"]) <= 0.0 else 1.04)
	return lap_best_n(q)
