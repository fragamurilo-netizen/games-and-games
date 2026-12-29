class_name MaoNoArremesso
extends RefCounted
## O arremesso como se ensina: a bola sobe pela frente do rosto até a testa, a mão do arremesso fica atrás e por baixo com
## o punho dobrado e o cotovelo embaixo dela, a outra só ampara pelo lado e abre antes da soltura. Depois da soltura o
## braço fica esticado e a mão cai na direção do aro. No passe, os dois braços terminam esticados com as palmas para fora.
## O corpo continua sendo o da captura: aqui só se acerta o caminho da bola e das mãos, a partir dos ombros do gesto.

const GESTOS := ["arremesso", "arremesso_b", "suspensao", "livre"]
const R := 0.12
const PREPARA := -0.40             # segundos antes da soltura em que a bola começa a subir para a testa
const TESTA := -0.13               # daí em diante o braço estica
const SEGURA := 0.42               # quanto a mão fica no alto depois da soltura


static func vale(m: Mover) -> bool:
	return m.lance != null and m.lance.nome in GESTOS and not m.lance.tronco and str(m.data.get("gather", "")) in ["suspensao", "livre"]


static func _lado(m: Mover) -> float:
	return 1.0 if m.lance.mirror else -1.0


## Meio dos ombros no espaço do atleta, tirado do quadril do gesto (não depende de ossos nem de desenho).
static func _ombros(m: Mover) -> Vector3:
	var q := Lance.ponto(m.lance.nome, m.lance.t, 0, m.lance.mirror) * m.a.hip_h
	return q + Vector3(0, 0.300 * m.a.height(), 0.02)


static func _braco(m: Mover) -> float:
	return 0.325 * m.a.height()


static func _na_testa(m: Mover) -> Vector3:
	return _ombros(m) + Vector3(_lado(m) * 0.075, 0.185 * m.a.height(), 0.235)


static func _no_alto(m: Mover, u: float) -> Vector3:
	var g := deg_to_rad(58.0 + 4.0 * clampf(u / 0.2, 0.0, 1.0))
	return _ombros(m) + Vector3(_lado(m) * 0.095, sin(g) * _braco(m), cos(g) * _braco(m))


## Dobra do punho (rad): palma para cima e para trás na testa, quase de frente na soltura, caída depois.
static func _punho(u: float) -> float:
	if u < 0.0:
		return lerpf(1.10, 0.45, clampf((u - TESTA) / -TESTA, 0.0, 1.0))
	return lerpf(0.45, -1.15, smoothstep(0.0, 0.11, u))


## Centro da bola no espaço do atleta; veio é onde a captura a punha.
static func bola(m: Mover, veio: Vector3) -> Vector3:
	var u := m.lance.t - m.lance.marco
	var sobe := smoothstep(PREPARA, TESTA - 0.03, u)
	if sobe <= 0.0:
		return veio
	# sobe em arco pela frente do peito, sem passar por dentro do queixo
	var testa := _na_testa(m)
	var c := veio.lerp(testa, sobe) + Vector3(0, 0, 0.10 * sin(PI * sobe))
	var e := clampf((u - TESTA) / -TESTA, 0.0, 1.0)
	var n := _punho(0.0)
	var alto := _no_alto(m, 0.0) + Vector3(0, sin(n), cos(n)) * R
	return c.lerp(alto, e * e)


## Alvos das duas mãos. Chamado depois de _corpos, com a bola já no lugar do quadro.
static func maos(m: Mover) -> void:
	var u := m.lance.t - m.lance.marco
	var fim := minf(0.80, m.lance.ate - m.lance.marco)
	var w := smoothstep(PREPARA, PREPARA + 0.16, u) * (1.0 - smoothstep(minf(SEGURA, fim * 0.55), fim, u))
	if w <= 0.01:
		return
	var sx := _lado(m)
	var f := _punho(u)
	var n := Vector3(-sx * 0.10, sin(f), cos(f)).normalized()
	var dedos := Vector3(0, cos(f), -sin(f))
	var c := bola(m, m.lance.bola(m.lance.t)) if u < 0.0 else Vector3.ZERO
	var palma := c - n * R if u < 0.0 else _no_alto(m, u)
	m.a.ik["mao_d" if sx < 0.0 else "mao_e"] = {"pos": palma, "w": w, "polo": Vector3(sx * 0.30, -0.75, 0.65), "dedos": dedos, "palma": n}
	# a mão de apoio fica do lado da bola e abre pouco antes da soltura
	var solta := smoothstep(-0.05, 0.10, u)
	var lado := (c if u < 0.0 else _no_alto(m, 0.0) + Vector3(0, 0.05, 0.10)) + Vector3(-sx * (R + 0.004 + 0.06 * solta), -0.02 - 0.05 * smoothstep(0.0, 0.3, u), -0.01)
	m.a.ik["mao_e" if sx < 0.0 else "mao_d"] = {"pos": lado, "w": smoothstep(PREPARA, PREPARA + 0.16, u) * (1.0 - smoothstep(0.08, minf(0.42, fim), u)),
		"polo": Vector3(-sx * 0.75, -0.7, 0.15), "dedos": Vector3(0, 0.92, 0.38), "palma": Vector3(sx, 0.0, 0.08 + 0.25 * solta)}


## Passe com as duas mãos: depois da soltura os braços terminam de esticar para quem vai receber, polegares para baixo.
static func passe(m: Mover) -> void:
	if m.lance == null or not m.lance.nome.begins_with("passe_") or m.lance.ate - m.lance.marco < 0.1:
		return
	var u := (m.lance.t - m.lance.marco) / maxf(m.lance.ritmo2, 0.1)
	# O alvo só existe depois que a bola saiu. Partir de zero na
	# soltura evita um salto do cotovelo no primeiro quadro de voo.
	var w := smoothstep(0.0, 0.115, u) * (1.0 - smoothstep(0.14, 0.28, u))
	if w <= 0.01:
		return
	var alto := m.lance.nome == "passe_alto"
	var k := m.a.height()
	var o := Vector3(0, (0.86 if alto else 0.74) * k, 0.30 * k)
	for s in 2:
		var x := 1.0 if s == 0 else -1.0
		m.a.ik["mao_e" if s == 0 else "mao_d"] = {"pos": o + Vector3(x * 0.115, 0, 0), "w": w * 0.9, "alcance": true, "polo": Vector3(x, -0.35, -0.2),
			"dedos": Vector3(x * 0.10, -0.10 if not alto else -0.35, 1.0), "palma": Vector3(x * 0.85, -0.50, 0.0)}
