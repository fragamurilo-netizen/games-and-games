class_name NadoFis
extends RefCounted
## Física do nado, uma só para o jogador e para os rivais. Tudo por unidade de arrasto do crawl: a água segura com
## C·v², a braçada empurra com potência útil / v, e a massa (com a água que vai junto) vale M metros.
## A potência vem de um motor aeróbio (potência crítica, que demora uns 20 s para acordar) e de um tanque anaeróbio:
## acima da crítica o tanque esvazia e o lactato sobe; vazio, a braçada encolhe e o quadril afunda.
## Unidades: potência em "críticas" do atleta (1 = potência crítica), tanque em segundos de potência crítica.

const M := 3.4                     # massa com água arrastada / coeficiente de arrasto do crawl (m)
const CP0 := 4.95                  # potência crítica de referência (m³/s³)
const TANQUE := 60.0
const LISO := 0.11                 # quanto a braçada escorrega a mais quando a frequência sobe
const ESTILO := {"livre": 1.0, "costas": 0.765, "peito": 0.525, "borboleta": 0.90}      # potência que vira avanço em cada nado
const PERNA := [0.05, 0.13, 0.25]  # custo da pernada: duas, quatro e seis batidas por ciclo
const PERNA_K := 0.44              # quanto desse custo vira avanço
const PERNA_C := [1.022, 1.0, 0.984]                                                     # pernas altas arrastam menos água
const SUB_C := 0.60                # corpo em flecha debaixo d'água
const SUB_K := {"livre": 1.0, "costas": 1.0, "peito": 0.0, "borboleta": 1.04}
const MAROLA := [1.012, 1.005, 1.0, 1.0, 1.0, 1.0, 1.005, 1.012]                         # a borda devolve onda nas raias de fora
const T_FLIP := 0.62
const T_OPEN := 0.95
const VOO := 0.62
const FEM := {"livre": 0.727, "costas": 0.737, "peito": 0.70, "borboleta": 0.755}        # potência feminina / masculina (recordes)

var nados: Array = []              # nado de cada 50 m
var laps := 2
var total := 100.0
var leg_laps := 0                  # voltas de cada perna do revezamento (0 = prova individual)
var limite := 15.0                 # metros submersos
var pw := 1.0                      # nível da prova, acertado em calibra()
var a_ref := 1.4                   # potência média de quem cumpre a prova em ritmo constante
var curva := PackedFloat32Array()  # distância do nadador de referência a cada 0,25 s
var curva_t := 100.0
var sexos: Array = ["m"]           # sexo de cada perna
var curva_w := PackedFloat32Array()  # tanque da referência a cada 2,5% da prova: a régua do lactato


func _init(p_nados: Array, p_leg := 0, p_sexos: Array = ["m"]) -> void:
	nados = p_nados
	laps = nados.size()
	total = laps * 50.0
	leg_laps = p_leg
	sexos = p_sexos


func fim_da_perna(lap: int) -> bool:
	return leg_laps > 0 and (lap + 1) % leg_laps == 0 and lap + 1 < laps


func perna(lap: int) -> int:
	return lap / leg_laps if leg_laps > 0 else 0


## Virada aberta (duas mãos) depois de peito e borboleta, e na troca de costas para peito.
func aberta(lap: int) -> bool:
	return nados[lap] in ["peito", "borboleta"] or (nados[lap] == "costas" and lap + 1 < laps and nados[lap + 1] != "costas")


func duas_maos(lap: int) -> bool:
	return nados[lap] in ["peito", "borboleta"]


# ------------------------------------------------------------------ o corpo de cada um

## Domínio comprimido: quem chega à final tem nível de finalista. A conta é a mesma para todos.
static func _x(v: float) -> float:
	return 0.6 * (v - 0.76)


## Capacidades a partir dos atributos (função que lê um atributo de 0 a 1) e da aptidão por nado.
static func corpo(v: Callable, fem_k: float, esp := {}) -> Dictionary:
	var nado := _x(v.call("nado"))
	var lact := _x(v.call("lactato"))
	var perna_v := _x(v.call("pernada"))
	var bl := _x(v.call("bloco"))
	return {
		"eta": 1.0 + 0.17 * nado, "cp": fem_k * (1.0 + 0.12 * lact), "w0": TANQUE * (1.0 + 0.40 * lact),
		"teto": 3.25 * (1.0 + 0.14 * (0.4 * bl + 0.6 * perna_v)), "kick": 1.0 + 0.9 * perna_v, "sub": 1.0 + 0.42 * _x(v.call("submerso")),
		"bloco": 1.0 + 0.30 * bl, "vira": 1.0 + 0.22 * _x(v.call("virada")), "ar": 1.0 + 0.7 * _x(v.call("respiracao")), "esp": esp, "v3": pow(fem_k, 1.0 / 3.0),
	}


## Corpo do nadador de referência: todos os atributos no nível médio de uma final.
static func corpo_ref(fem_k: float) -> Dictionary:
	return corpo(func(_k: String) -> float: return 0.76, fem_k)


## Estado novo de um nadador (dicionário porque a transmissão lê run[i]).
static func novo(c: Dictionary) -> Dictionary:
	return {"s": 0.0, "v": 0.0, "done": -1.0, "mode": "bloco", "mt": 0.0, "lap": 0, "leg": 0, "clock": 0.0, "ph": 0.0, "c": c,
		"arm": 1.0, "kick": 1, "q": 0.8, "W": 1.0, "ox": 0.35, "B": 1.0, "bt": 0.0, "resp": 1, "sr": 0.8, "side": 0,
		"tq": 0.75, "tp": 0.75, "kp": 0.8, "dive": 0.8, "sub_at": 8.0, "q1": 0.75, "q2": 0.75, "pull": -1.0, "alvo_t": 1.0,
		"esteira": 0.0, "marola": 0.0, "lane": 3, "react": 0.68, "sp": [], "rt": 0.2, "v_med": 1.5, "a_eff": 1.0, "breath_n": 2, "conta": 0, "sai": 0.0}


# ------------------------------------------------------------------ contas

## Teto de potência: cai quando o tanque esvazia ou falta ar.
func teto(r: Dictionary) -> float:
	var w := clampf(float(r["W"]) / 0.42, 0.0, 1.0)
	return (0.90 + (float(r["c"]["teto"]) - 0.90) * pow(w, 0.65)) * (0.90 + 0.10 * smoothstep(0.0, 0.3, float(r["B"])))


## Potência útil de uma potência gasta: quem gira mais depressa escorrega mais.
static func util(a: float) -> float:
	return a - LISO * a * a


## Arrasto do momento: nado, postura (cansaço, pernada e técnica), respiração, raia, esteira e marola.
func arrasto(r: Dictionary) -> float:
	var c := 1.0 + 0.10 * smoothstep(0.70, 1.0, 1.0 - float(r["W"])) + 0.05 * (1.0 - float(r["q"]))
	var st: String = nados[int(r["lap"])]
	if st in ["livre", "costas"]:
		c *= PERNA_C[int(r["kick"])]
	if float(r["bt"]) > 0.0:
		c *= 1.0 + 0.07 / float(r["c"]["ar"])
	return c * float(MAROLA[int(r["lane"])]) * (1.0 - 0.030 * float(r["esteira"])) * (1.0 + 0.016 * float(r["marola"]))


## Empurrão dentro do ciclo (média 1). O peito e a borboleta andam aos trancos; o crawl quase não oscila.
static func forma(st: String, u: float, act := 0.75) -> float:
	match st:
		"livre": return 1.0 + 0.16 * sin(2.0 * TAU * u)
		"costas": return 1.0 + 0.14 * sin(2.0 * TAU * u)
		"peito":
			# puxada, pernada e deslize: a parte ativa ocupa `act` do ciclo
			var w := u / act
			return 0.10 + (1.45 * exp(-pow((w - 0.24) / 0.14, 2.0)) + 2.75 * exp(-pow((w - 0.72) / 0.13, 2.0))) * 1.0 / act * 0.92
		_: return 0.33 + 1.65 * exp(-pow((u - 0.40) / 0.17, 2.0)) + 1.5 * (exp(-pow((u - 0.04) / 0.08, 2.0)) + exp(-pow((u - 1.04) / 0.08, 2.0)))


## Parte do ciclo do peito que é movimento; o resto é deslize. Com frequência baixa o deslize cresce.
static func ativo(sr: float) -> float:
	return clampf(0.80 * sr, 0.46, 0.84)


## Frequência da braçada (ciclos por segundo). Sobe com a potência e cai com o cansaço, que encurta e atrasa o ciclo.
func frequencia(r: Dictionary, plano := 0.0) -> float:
	var st: String = nados[int(r["lap"])]
	var a := clampf(float(r["a_eff"]), 0.5, 3.4)
	var base: float = {"livre": 0.615, "costas": 0.565, "peito": 0.52, "borboleta": 0.66}[st]
	var exp_: float = {"livre": 0.46, "costas": 0.44, "peito": 0.62, "borboleta": 0.34}[st]
	return base * pow(a, exp_) * (1.0 + 0.05 * plano) * (1.0 - 0.06 * smoothstep(0.75, 1.0, 1.0 - float(r["W"]))) / float(r["c"]["v3"]) ** 0.35


## Um passo de nado na superfície.
func nada(r: Dictionary, dt: float, plano := 0.0) -> void:
	var c: Dictionary = r["c"]
	var st: String = nados[int(r["lap"])]
	var k := int(r["kick"]) if st in ["livre", "costas"] else 1
	# deslize escolhido no peito: soma à técnica do plano (menos ciclos e mais metros, ou mais ciclos)
	plano += float(r.get("cic", 0.0)) if st == "peito" else 0.0
	var a := minf(float(r["arm"]), teto(r))
	r["a_eff"] = lerpf(float(r["a_eff"]), a, 1.0 - exp(-dt * 3.0))
	r["sr"] = lerpf(float(r["sr"]), frequencia(r, plano), 1.0 - exp(-dt * 2.5))
	gasta(r, a + float(PERNA[k]), dt)
	var q := 0.80 + 0.20 * float(r["q"])
	# deslize rende mais metros por ciclo em ritmo baixo; tração segura a água quando a potência é alta
	var u := util(a) * (1.0 + 0.012 * plano * clampf(a - 1.5, -0.6, 0.9))
	var useful := q * float(c["eta"]) * float(ESTILO[st]) * float((c["esp"] as Dictionary).get(st, 1.0)) * u + float(PERNA[k]) * PERNA_K * float(c["kick"]) * float(ESTILO[st])
	var v := float(r["v"])
	var T := pw * CP0 * float(c["cp"]) * useful / maxf(v, 0.9) * forma(st, fposmod(float(r["ph"]), 1.0), ativo(float(r["sr"])))
	v += (T - arrasto(r) * v * v) / M * dt
	r["v"] = maxf(v, 0.4)
	r["v_med"] = lerpf(float(r["v_med"]), v, 1.0 - exp(-dt * 0.9))
	r["s"] = float(r["s"]) + v * dt


## Motor: a potência crítica acorda aos poucos; o que passa dela sai do tanque, o que sobra volta devagar.
func gasta(r: Dictionary, a: float, dt: float) -> void:
	r["ox"] = 1.0 - (1.0 - float(r["ox"])) * exp(-dt / 22.0)
	var cr := float(r["ox"]) * (0.86 + 0.14 * smoothstep(0.0, 0.35, float(r["B"])))
	var d := a - cr
	r["W"] = clampf(float(r["W"]) - (d if d > 0.0 else 0.45 * d) * dt / float(r["c"]["w0"]), 0.0, 1.0)


## Fôlego: no crawl depende de quando se respira; na borboleta, de respirar a cada uma ou duas braçadas.
func ar(r: Dictionary, dt: float) -> void:
	r["bt"] = maxf(0.0, float(r["bt"]) - dt)
	var st: String = nados[int(r["lap"])]
	match st:
		"livre": r["B"] = maxf(0.0, float(r["B"]) - dt * (0.085 + 0.022 * float(r["a_eff"])) / float(r["c"]["ar"]))
		"borboleta": r["B"] = maxf(0.0, float(r["B"]) - dt * (0.055 + 0.02 * float(r["a_eff"])) / float(r["c"]["ar"]))
		_: r["B"] = minf(1.0, float(r["B"]) + dt * 0.3)


## Uma tomada de ar.
static func respira(r: Dictionary, k := 1.0) -> void:
	r["B"] = minf(1.0, float(r["B"]) + 0.42 * k)
	r["bt"] = 0.42


## Debaixo d'água: em flecha, com a ondulação do atleta (kp 0 a 1).
func submerso(r: Dictionary, dt: float) -> void:
	var c: Dictionary = r["c"]
	var st: String = nados[int(r["lap"])]
	var kp := float(r["kp"])
	r["B"] = maxf(0.0, float(r["B"]) - dt * (0.075 + 0.05 * kp) / float(c["ar"]))
	var v := float(r["v"])
	var T := 0.0
	if st != "peito":
		var a := minf(1.75, teto(r)) * kp
		gasta(r, a + 0.2, dt)
		T = pw * CP0 * float(c["cp"]) * float(c["sub"]) * float(SUB_K[st]) * 0.82 * a / maxf(v, 1.0)
	else:
		gasta(r, 0.5, dt)
	v += (T - SUB_C * v * v) / M * dt
	r["v"] = maxf(v, 0.5)
	r["s"] = float(r["s"]) + v * dt


## Velocidade de nado esperada agora, para decidir a hora de subir.
func v_nado(r: Dictionary) -> float:
	var st: String = nados[int(r["lap"])]
	var c: Dictionary = r["c"]
	var u := (0.80 + 0.20 * float(r["q"])) * float(c["eta"]) * float(ESTILO[st]) * float((c["esp"] as Dictionary).get(st, 1.0)) * util(minf(float(r["arm"]), teto(r))) + 0.05
	return pow(maxf(0.05, pw * CP0 * float(c["cp"]) * u), 1.0 / 3.0)


## Tempo até a velocidade cair de v0 a v1 só deslizando.
static func t_desliza(v0: float, v1: float) -> float:
	return clampf((v0 / maxf(v1, 0.2) - 1.0) * M / (SUB_C * maxf(v0, 0.3)), 0.25, 2.4)


func solta_bloco(r: Dictionary) -> float:
	var st: String = nados[int(r["lap"])]
	var lv := pow(pw, 1.0 / 3.0) * float(r["c"]["v3"])
	return (3.35 if st == "costas" else 4.55) * lv * (0.94 + 0.06 * float(r["dive"])) * (0.5 + 0.5 * float(r["c"]["bloco"]))


func alcance_voo(r: Dictionary) -> float:
	return (2.5 if nados[int(r["lap"])] == "costas" else 3.2) * (0.6 + 0.4 * float(r["c"]["bloco"]))


func tempo_virada(r: Dictionary, lap: int) -> float:
	return ((T_OPEN if aberta(lap) else T_FLIP) + (0.75 - float(r["tq"])) * 0.26) / float(r["c"]["vira"])


func impulso(r: Dictionary) -> float:
	return 2.85 * pow(pw, 1.0 / 3.0) * float(r["c"]["v3"]) * (0.80 + 0.14 * float(r["tp"]) + 0.12 * float(r["tq"])) * (0.5 + 0.5 * float(r["c"]["vira"]))


## Começo do submerso no peito: o tempo certo da braçada é quando o embalo cai perto da velocidade de nado.
func marca_filipina(r: Dictionary) -> void:
	r["alvo_t"] = t_desliza(float(r["v"]), v_nado(r) * 1.28)


func puxada_filipina(r: Dictionary) -> void:
	var lv := pow(pw, 2.0 / 3.0) * float(r["c"]["v3"]) ** 2
	r["v"] = sqrt(float(r["v"]) ** 2 + 2.1 * lv * (0.35 + 0.65 * float(r["q1"])) * float(r["c"]["sub"]))
	r["pull"] = float(r["mt"])
	r["alvo_t"] = t_desliza(float(r["v"]), v_nado(r) * 1.12)


func pernada_filipina(r: Dictionary) -> void:
	var lv := pow(pw, 2.0 / 3.0) * float(r["c"]["v3"]) ** 2
	r["v"] = sqrt(float(r["v"]) ** 2 + 0.75 * lv * (0.35 + 0.65 * float(r["q2"])))
	r["mode"] = "nado"


# ------------------------------------------------------------------ andamento automático (rivais, referência e voltas aceleradas)

## Um passo de quem não está nas mãos do jogador. O comando (arm, kick, q, sub_at) já vem decidido.
func anda(r: Dictionary, dt: float, plano := 0.0) -> void:
	r["mt"] = float(r["mt"]) + dt
	var lap := int(r["lap"])
	match str(r["mode"]):
		"voo":
			r["s"] = lap * 50.0 + alcance_voo(r) * minf(float(r["mt"]) / VOO, 1.0)
			r["v"] = alcance_voo(r) / VOO
			if float(r["mt"]) >= VOO:
				entra(r)
		"vira":
			r["v"] = 0.0
			r["ox"] = 1.0 - (1.0 - float(r["ox"])) * exp(-dt / 22.0)
			if float(r["mt"]) >= tempo_virada(r, lap - 1):
				empurra(r)
		"sub":
			submerso(r, dt)
			var d := float(r["s"]) - lap * 50.0
			if nados[lap] == "peito":
				if float(r["pull"]) < 0.0:
					if float(r["mt"]) >= float(r["alvo_t"]):
						puxada_filipina(r)
				elif float(r["mt"]) - float(r["pull"]) >= float(r["alvo_t"]) or d > 14.0:
					pernada_filipina(r)
			elif d >= float(r["sub_at"]) or (d > 5.0 and float(r["v"]) < v_nado(r) * 0.97):
				r["mode"] = "nado"
			parede(r)
		"nado":
			var n0 := floorf(float(r["ph"]))
			var st: String = nados[lap]
			ar(r, dt)
			if st == "livre":
				var falta := (lap + 1) * 50.0 - float(r["s"])
				var chega := falta / maxf(1.0, float(r["v_med"])) * 0.12
				if float(r["B"]) < 0.42 and float(r["bt"]) <= 0.0 and falta > 3.5 and not (total - float(r["s"]) < 26.0 and float(r["B"]) > chega + 0.10):
					respira(r)
			nada(r, dt, plano)
			r["ph"] = float(r["ph"]) + float(r["sr"]) * dt
			if st == "borboleta" and floorf(float(r["ph"])) > n0 and int(r["ph"]) % maxi(1, int(r["breath_n"])) == 0:
				respira(r)
			parede(r)


func entra(r: Dictionary) -> void:
	r["mode"] = "sub"
	r["mt"] = 0.0
	r["pull"] = -1.0
	r["v"] = solta_bloco(r)
	if nados[int(r["lap"])] == "peito":
		marca_filipina(r)


func empurra(r: Dictionary) -> void:
	r["mode"] = "sub"
	r["mt"] = 0.0
	r["pull"] = -1.0
	r["v"] = impulso(r)
	if nados[int(r["lap"])] == "peito":
		marca_filipina(r)


## Parede: virada, fim de perna do revezamento ("troca") ou toque final. Guarda a parcial.
func parede(r: Dictionary) -> void:
	var lap := int(r["lap"])
	var d := float(r["s"]) - lap * 50.0
	var solto := lap == laps - 1 or fim_da_perna(lap)
	if d < (50.0 if solto else 49.75):
		return
	var tt := float(r["clock"]) - (d - 50.0) / maxf(1.0, float(r["v"]))
	(r["sp"] as Array).append(tt)
	r["bt"] = 0.0
	if lap == laps - 1:
		r["done"] = tt
		r["mode"] = "fim"
	elif solto:
		r["mode"] = "troca"
		r["mt"] = 0.0
		r["s"] = (lap + 1) * 50.0
		r["toque_t"] = tt
	else:
		r["lap"] = lap + 1
		r["s"] = (lap + 1) * 50.0 + 0.3
		r["mode"] = "vira"
		r["mt"] = 0.0


## Quem espera no bloco assume a prova: corpo novo, tanque cheio. rt = atraso dos pés em relação ao toque.
func assume(r: Dictionary, c: Dictionary) -> void:
	var lap := int(r["lap"]) + 1
	r["lap"] = lap
	r["leg"] = perna(lap)
	r["c"] = c
	r["s"] = lap * 50.0
	r["mode"] = "voo"
	r["mt"] = 0.0
	r["W"] = 1.0
	r["ox"] = 0.35
	r["B"] = 1.0
	r["ph"] = 0.0
	r["esteira"] = 0.0
	r["marola"] = 0.0


# ------------------------------------------------------------------ ritmo

## Potência que esvazia o tanque exatamente no fim, no que falta para este nadador (prova inteira ou só a sua perna).
func orcamento(r: Dictionary, guarda := 0.02) -> float:
	var fim_s := float(perna(int(r["lap"])) + 1) * leg_laps * 50.0 if leg_laps > 0 else total
	var falta := maxf(1.0, fim_s - float(r["s"]))
	var tt := falta / maxf(1.0, float(r["v_med"]))
	# a parte aeróbia ainda está acordando: a média de ox no tempo que falta
	var ox := 1.0 - (1.0 - float(r["ox"])) * 22.0 / tt * (1.0 - exp(-tt / 22.0))
	# cada parede custa: a ondulação submersa gasta acima da crítica, a virada devolve um pouco
	var voltas := falta / 50.0
	var subs := float(r["sub_at"]) / 2.1 * maxf(0.0, 1.75 * float(r["kp"]) + 0.2 - ox) if nados[int(r["lap"])] != "peito" else 0.0
	return ox + (maxf(0.0, float(r["W"]) - guarda) * float(r["c"]["w0"]) - voltas * (subs - 0.25)) / tt - custo_perna(r)


## Ondulação de cada distância: quem nada muito poupa a perna debaixo d'água.
func kp_prova() -> float:
	var d := (leg_laps if leg_laps > 0 else laps) * 50.0
	return 1.0 if d <= 200.0 else (0.78 if d <= 400.0 else 0.55)


## Custo da pernada de agora: no peito e na borboleta ela faz parte do ciclo e não se escolhe.
func custo_perna(r: Dictionary) -> float:
	return float(PERNA[int(r["kick"]) if nados[int(r["lap"])] in ["livre", "costas"] else 1])


## Até onde o tanque dura no ritmo de agora (metros). Maior que a distância que falta = sobra.
func autonomia(r: Dictionary) -> float:
	var d := float(r["a_eff"]) + custo_perna(r) - (1.0 - (1.0 - float(r["ox"])) * 0.5)
	if d <= 0.01:
		return 9999.0
	return float(r["W"]) * float(r["c"]["w0"]) / d * maxf(1.0, float(r["v_med"]))


## Distância submersa que vale a pena em cada prova e nado.
func plano_sub(lap: int, sk: float) -> float:
	var saida := lap == 0 or fim_da_perna(lap - 1)
	var curta := (leg_laps if leg_laps > 0 else laps) * 50.0
	match str(nados[lap]):
		"livre":
			var b := 10.5 if curta <= 50.0 else (10.0 if curta <= 100.0 else (8.0 if curta <= 200.0 else 6.2))
			return (b + 1.5 if saida else b - 1.5) + 3.0 * (sk - 0.7)
		"peito": return 0.0
		_:
			var b := 13.4 if curta <= 100.0 else (11.5 if curta <= 200.0 else 9.0)
			return minf(limite - 0.5, (b + 0.6 if saida else b - 1.4) + 4.0 * (sk - 0.7))


## Nada a prova inteira com o corpo de referência (ritmo constante) e devolve o tempo. guarda: anota a curva.
func _simula(cs: Array, guarda_curva: bool) -> float:
	var r := novo(cs[0])
	r["q"] = 0.80
	r["kick"] = 1 if total / maxf(1.0, (laps / leg_laps) if leg_laps > 0 else 1.0) > 250.0 else 2
	var tt := 0.68
	var dt := 1.0 / 30.0
	r["mode"] = "voo"
	r["kp"] = 0.8 * kp_prova()
	r["sub_at"] = plano_sub(0, 0.76)
	r["v_med"] = 1.7 * pow(pw, 1.0 / 3.0)
	var soma := 0.0
	var n := 0
	var prox := 0.0
	var tick := 0
	if guarda_curva:
		curva.clear()
		curva_w.clear()
	while str(r["mode"]) != "fim" and tt < 1500.0:
		tt += dt
		r["clock"] = tt
		if tick % 15 == 0:
			r["arm"] = maxf(0.6, orcamento(r))
		tick += 1
		var lap0 := int(r["lap"])
		anda(r, dt)
		if str(r["mode"]) == "troca":
			assume(r, cs[perna(lap0 + 1)])
			r["mt"] = -0.20
		if int(r["lap"]) != lap0:
			r["sub_at"] = plano_sub(int(r["lap"]), 0.76)
		if str(r["mode"]) == "nado":
			soma += float(r["a_eff"])
			n += 1
		if guarda_curva and tt >= prox:
			curva.append(float(r["s"]))
			prox += 0.25
		if guarda_curva and float(r["s"]) >= total * curva_w.size() / 40.0:
			curva_w.append(float(r["W"]))
	if guarda_curva:
		curva_t = float(r["done"])
		a_ref = soma / maxf(1.0, n)
	return float(r["done"])


## Ensaio de um plano de ritmo com o corpo c: devolve as passagens de cada 50 m. frente: 1 sai forte, -1 cresce.
func ensaia(c: Dictionary, frente: float, q := 0.86) -> Array:
	var r := novo(c)
	r["q"] = q
	r["tq"] = 0.82
	r["tp"] = 0.82
	r["kick"] = 1 if total <= 400.0 else 0
	r["kp"] = 0.8 * kp_prova()
	r["sub_at"] = plano_sub(0, 0.76)
	r["v_med"] = total / curva_t
	r["mode"] = "voo"
	var tt := 0.68
	var dt := 1.0 / 20.0
	var base := 0.0
	while str(r["mode"]) != "fim" and tt < 1500.0:
		tt += dt
		r["clock"] = tt
		if base <= 0.0 and str(r["mode"]) == "nado":
			base = clampf(orcamento(r, 0.03), 0.6, 0.90 * teto(r))
		r["arm"] = maxf(0.6, base) * curva_plano(frente, float(r["s"]) / total)
		var lap0 := int(r["lap"])
		anda(r, dt)
		if int(r["lap"]) != lap0:
			r["sub_at"] = plano_sub(int(r["lap"]), 0.76)
			if float(r["s"]) > total - 101.0:
				r["kick"] = 2
	return (r["sp"] as Array).duplicate()


## Quanto da potência de cruzeiro se gasta em cada ponto da prova (média 1).
static func curva_plano(frente: float, u: float) -> float:
	return 1.0 + 0.075 * frente * (1.0 - 2.0 * clampf(u, 0.0, 1.0))


static var _feitas := {}           # a mesma prova não se acerta duas vezes

## Acerta o nível da prova: a referência, em ritmo constante, faz o tempo alvo.
func calibra(alvo: float) -> void:
	var cs: Array = []
	for i in maxi(1, laps / leg_laps if leg_laps > 0 else 1):
		var st: String = nados[i * leg_laps]
		var fem := str(sexos[mini(i, sexos.size() - 1)]) == "f"
		cs.append(corpo_ref(float(FEM[st]) if fem else 1.0))
	var id := hash([nados, leg_laps, sexos, alvo])
	if _feitas.has(id):
		var f: Array = _feitas[id]
		pw = f[0]
		a_ref = f[1]
		curva = (f[2] as PackedFloat32Array).duplicate()
		curva_t = f[3]
		curva_w = (f[4] as PackedFloat32Array).duplicate()
		return
	pw = 1.0
	for k in 4:
		var tt := _simula(cs, k == 3)
		if k < 3:
			pw *= pow(tt / alvo, 3.0)
	_feitas[id] = [pw, a_ref, curva.duplicate(), curva_t, curva_w.duplicate()]


## Tanque que a referência tem neste ponto da prova: quem está abaixo gastou demais.
func w_em(s: float) -> float:
	if curva_w.is_empty():
		return 1.0 - s / total
	var u := clampf(s / total, 0.0, 1.0) * 40.0
	var i := mini(int(u), curva_w.size() - 1)
	return lerpf(curva_w[i], curva_w[mini(i + 1, curva_w.size() - 1)], u - int(u))


## Instante em que a referência passa pela distância d.
func tempo_em(d: float) -> float:
	for i in range(1, curva.size()):
		if curva[i] >= d:
			return 0.71 + 0.25 * (i - 1 + (d - curva[i - 1]) / maxf(0.001, curva[i] - curva[i - 1]))
	return curva_t


## Potência média que um corpo sustenta neste nado, em relação à referência. Serve para estimar tempos.
static func nivel(c: Dictionary, st: String) -> float:
	return float(c["eta"]) * float((c["esp"] as Dictionary).get(st, 1.0)) * pow(float(c["cp"]), 0.55) * pow(float(c["w0"]) / TANQUE, 0.20) * pow(float(c["teto"]) / 3.25, 0.25) * pow(float(c["sub"]), 0.15) * pow(float(c["vira"]), 0.12)


## Onde estaria o recorde mundial no instante t: a curva de referência esticada para o tempo do recorde.
func recorde_em(t: float, rm: float) -> float:
	if curva.is_empty() or rm <= 0.0 or t >= rm:
		return total
	var u := (t * curva_t / rm - 0.71) / 0.25
	if u <= 0.0:
		return 0.0
	var i := int(u)
	if i + 1 >= curva.size():
		return total
	return lerpf(curva[i], curva[i + 1], u - i)
