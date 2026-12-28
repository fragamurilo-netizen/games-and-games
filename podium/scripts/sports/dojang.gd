class_name Dojang
extends RefCounted
## O que só o taekwondo tem: esgrima de pernas. Distância em três zonas, chute de corte com a perna da frente, borda do octógono como arma e
## a cabeça de quem a máquina joga. A força do colete é a mesma para os dois; a dificuldade só muda leitura e escolha.

const ESTILO := {
	"pressao": {"n": "EMPURRA PARA A BORDA", "colete": 0.12, "cabeca": 0.02, "giro": 0.0, "soco": 0.10, "corte": 0.10, "borda": 0.9, "espera": 0.1},
	"contra": {"n": "CONTRA-ATACANTE", "colete": 0.04, "cabeca": 0.08, "giro": 0.10, "soco": -0.05, "corte": 0.30, "borda": 0.3, "espera": 0.8},
	"tecnico": {"n": "PERNA DA FRENTE", "colete": 0.08, "cabeca": 0.12, "giro": 0.02, "soco": 0.0, "corte": 0.40, "borda": 0.5, "espera": 0.4},
	"explosivo": {"n": "GIRADOR", "colete": 0.0, "cabeca": 0.10, "giro": 0.22, "soco": -0.05, "corte": 0.05, "borda": 0.3, "espera": 0.2},
	"muralha": {"n": "FECHA E SOCA", "colete": 0.06, "cabeca": -0.05, "giro": -0.05, "soco": 0.24, "corte": 0.25, "borda": 0.6, "espera": 0.5},
	"estrategista": {"n": "ESTRATEGISTA", "colete": 0.08, "cabeca": 0.10, "giro": 0.06, "soco": 0.05, "corte": 0.25, "borda": 0.8, "espera": 0.5},
	"instavel": {"n": "IMPREVISÍVEL", "colete": 0.0, "cabeca": 0.12, "giro": 0.18, "soco": 0.08, "corte": 0.15, "borda": 0.4, "espera": 0.3},
}

var g                               # a prova (fight.gd)
var E: Dictionary


func _init(game: Object) -> void:
	g = game
	E = ESTILO.get(g.reader.key, ESTILO["tecnico"])


func ficha(i: int) -> Dictionary:
	return g.P() if i == 0 else g.foe_p()


func pernas(i: int) -> float:
	return Atributos.k(ficha(i), "deslocamento", 0.08)


func passa(_dt: float) -> void:
	pass


## Escolhe o que fazer nesta leitura. Devolve verdadeiro quando já decidiu.
func pensa(L: float) -> bool:
	var f: Dictionary = g.F[1]
	var o: Dictionary = g.F[0]
	var rd: Rival = g.reader
	var fp: Vector3 = f["pos"]
	var op: Vector3 = o["pos"]
	var d := fp.distance_to(op)
	var sta := float(f["sta"])
	var lim: float = g.lim
	# perto da própria borda: sai girando antes de levar gam-jeom
	if Vector2(fp.x, fp.z).length() > lim - 0.8:
		return false
	if sta < 34.0:
		f["mv"] = Vector2(-0.8, 0.5 if int(g.t * 0.6) % 2 == 0 else -0.5)      # respira fora do alcance
		return true
	# ganhando no fim do round: dá distância; perdendo: vai para o golpe de mais pontos
	var saldo := int(g.pts[1]) - int(g.pts[0])
	var fim := clampf(1.0 - float(g.clock) / 9.0, 0.0, 1.0)
	if saldo > 0 and fim > 0.3 and d < 1.7 and g.rng.randf() < 0.6 * L:
		f["mv"] = Vector2(-1.0, 0.7 if int(g.t) % 2 == 0 else -0.7)
		return true
	var op2 := {}
	var risco := {}
	var borda := Vector2(op.x, op.z).length() > lim - 1.0
	for k: String in g.AT:
		var m: Dictionary = g.AT[k]
		if d > float(m["reach"]) + 0.16:
			continue
		for up: bool in ([false, true] if k == "x" else [false]):
			var v: float = 0.19 * (float(m["pts"]) + (1.0 if up else 0.0)) + float(E[{"a": "colete", "b": "cabeca", "x": "giro", "y": "soco"}[k]])
			# sem perna o colete não marca e a guarda abre: guarda fôlego para voltar inteiro
			var sobra := sta - float(m["sta"]) * 1.5
			if sobra < 14.0:
				continue
			v -= 0.55 * clampf(1.0 - sobra / 70.0, 0.0, 1.0) * lerpf(0.5, 1.1, L)
			if o["gd"]:
				v -= 0.28 if float(f["contra"]) <= 0.0 else 0.0
			if o["st"] == "golpe":
				v += 0.30 if o["hit"] else (0.06 if k == "a" else -0.38)          # corta com a perna da frente antes de o outro soltar
			if float(f["contra"]) > 0.0:
				v += 0.10 * float(m["pts"])
			if borda and k in ["a", "x"]:
				v += 0.22 * float(E["borda"])
			v += 0.10 * fim * float(m["pts"]) * (1.0 if saldo < 0 else -0.6)
			v += 0.30 * rd.expects("recuo", "dodge") * (1.0 if k == "x" and d < 1.35 else -0.5)
			var id := k + ("^" if up else "")
			op2[id] = v
			risco[id] = {"a": 0.1, "b": 0.5, "x": 0.8, "y": 0.0}[k] + (0.2 if up else 0.0)
	if op2.is_empty():
		return false
	op2["espera"] = 0.16 + 0.24 * float(E["espera"]) - 0.20 * L
	var q := rd.choose(op2, risco)
	if q == "espera":
		return false
	if not g._start(1, q.left(1), false, q.ends_with("^")):
		return false
	# quem recua a cada ombro que mexe leva a finta e o segundo chute
	if float(f["contra"]) <= 0.0 and g.rng.randf() < (0.08 + 0.75 * rd.expects("recuo", "dodge")) * (0.3 + 0.8 * L):
		f["finta"] = 1
	return true
