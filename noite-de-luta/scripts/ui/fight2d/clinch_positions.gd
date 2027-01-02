extends RefCounted
## As pegadas do clinch em pé, no mesmo formato das fichas do chão (`mat_positions.gd`): X vai de quem manda (`T`) para
## quem está preso (`B`), Y sobe e Z é a direita de quem manda. As distâncias saem da altura de cada um: quem é mais
## alto dobra mais os joelhos para o ombro ficar na linha da pegada.
## Uma esgrima é o braço por baixo da axila do outro; um gancho por cima é o braço que passa por fora e prende.

## Altura do tornozelo com a sola na lona.
const ANKLE := 0.07

## Qual pegada cabe na situação. `grip` vem do motor; `mine` e `foe` são as escolas.
static func options(grip: String, wall: bool, mine: String, foe: String) -> Array:
	var grapples := mine in ["wrestler", "greco", "judo", "sambo", "sumo", "bjj"]
	if wall:
		return ["grade_dupla", "grade_perna", "grade_cabeca"] if grapples else ["grade_cabeca", "grade_quadro", "grade_dupla"]
	match grip:
		"nuca":
			return ["nuca", "colar"]
		"cintura":
			return ["cintura", "cabeca_braco"] if mine in ["judo", "greco", "sumo", "sambo"] else ["cintura", "dividida"]
	return ["dividida", "colar"] if grapples or foe in ["wrestler", "greco", "judo", "sambo"] else ["colar", "dividida"]


## Um corpo de pé. `x` é o lugar do quadril na linha da dupla, `z` para o lado, `low` a altura dele em pernas, `lean` a
## inclinação do tronco para a frente e `bow` quanto o peito curva além da bacia, em graus. `face` é 1 para `T`, -1 para
## `B`. `twist` gira o tronco para a direita do próprio atleta.
static func _body(x: float, z: float, low: float, legs: float, lean: float, bow: float, face: float, twist := 0.0) -> Dictionary:
	var f := Vector3(face, 0, 0).rotated(Vector3.UP, -deg_to_rad(twist))
	var tip := func(deg: float) -> Array:
		var a := deg_to_rad(deg)
		return [f * cos(a) - Vector3.UP * sin(a), f * sin(a) + Vector3.UP * cos(a)]
	return {"hip": Vector3(x, low * legs + ANKLE, z), "pel": tip.call(lean), "che": tip.call(lean + bow)}


## Os dois pés: à frente e atrás do quadril e abertos para o lado. `lead` 0 põe o direito na frente; `inner` é a abertura
## do da frente, que nas prensas entra entre as pernas do outro.
static func _feet(b: Dictionary, face: float, ahead: float, behind: float, wide: float, lead: int, heel := 0.0, inner := -1.0) -> Array:
	var hip: Vector3 = b.hip
	var out := []
	# Base de quem disputa: um pé bem atrás do outro, que é de onde sai a força.
	ahead += 0.16
	behind += 0.30 if behind > 0.0 else 0.0
	wide += 0.08
	for n in 2:
		var side := (1.0 if n == 0 else -1.0) * face
		var front := n == lead
		var toe := Vector3(face, 0.0 if front else -heel, side * (0.22 if front else 0.50)).normalized()
		out.append([Vector3(hip.x + face * (ahead if front else -behind), 0.0, hip.z + side * (inner if front and inner >= 0.0 else wide)), Vector3(face, 0.05, side * 0.26), toe])
	return out


static func sheet(name: String, t: Vector2, b: Vector2) -> Dictionary:
	# Diferença de altura do ombro com os dois na mesma base: o mais alto desce metade.
	var gap := (t.x * 0.9 + t.y) - (b.x * 0.9 + b.y)
	var dt := clampf(gap * 0.5, 0.0, 0.42) / t.x
	var db := clampf(-gap * 0.5, 0.0, 0.42) / b.x
	var T := {}
	var B := {}
	# As cabeças ficam sempre em lados opostos, orelha com orelha, e os troncos um pouco fora do centro um do outro.
	match name:
		"cintura":
			# Cinturada: as duas mãos por baixo dos braços, trancadas na lombar, quadril mais baixo e a orelha no peito.
			T = _body(-0.98, 0.16, 0.897 - dt, t.x, 9.0, 6.0, 1.0, 8.0)
			B = _body(0.76, -0.10, 0.947 - db, b.x, 0.0, 4.0, -1.0, 5.0)
			T.head = Vector3(0.30, 0.84, 0.46)
			T.look = Vector3(0.75, -0.10, 0.65)
			B.head = Vector3(-0.22, 0.95, -0.24)
			B.look = Vector3(-0.9, -0.35, -0.3)
			T.arm = [[["F.pel", Vector3(-0.58, 1.18, -0.34)], Vector3(-0.1, -0.35, 1), 0.45], [["F.pel", Vector3(-0.66, 1.02, 0.30)], Vector3(-0.1, -0.35, -1), 0.45]]
			B.arm = [[["F.che", Vector3(-0.60, -0.46, -0.30)], Vector3(0.0, 0.15, -1), 0.55], [["F.che", Vector3(-0.46, -0.10, 0.62)], Vector3(0.0, -0.1, 1), 0.55]]
			T.leg = _feet(T, 1.0, 0.60, 0.88, 0.46, 0, 0.2, 0.30)
			B.leg = _feet(B, -1.0, 0.34, 0.86, 0.60, 0)
		"cabeca_braco":
			# Cabeça e braço: um braço em volta do pescoço, o outro puxa o cotovelo, e o quadril já entra de lado.
			T = _body(-1.02, -0.16, 0.902 - dt, t.x, 9.0, 6.0, 1.0, -22.0)
			B = _body(1.02, 0.14, 0.922 - db, b.x, 14.0, 9.0, -1.0, -8.0)
			T.head = Vector3(0.26, 0.92, -0.34)
			T.look = Vector3(0.95, -0.25, 0.1)
			B.head = Vector3(-0.44, 0.82, 0.40)
			B.look = Vector3(-0.8, -0.55, 0.1)
			T.arm = [[["F.che", Vector3(-0.40, 0.22, 0.16)], Vector3(0.1, 0.0, 1), 0.40], [["F.el0", Vector3(0.10, 0.04, -0.20)], Vector3(-0.3, -0.8, -0.6), 0.25]]
			# A mão presa faz quadro no alto do quadril, sem perder a
			# dobra do cotovelo. A outra fecha o abraço na lombar.
			B.arm = [[["F.pel", Vector3(0.26, 1.03, -0.66)], Vector3(0.3, -0.7, -0.8), 0.6], [["F.pel", Vector3(-0.42, 1.25, 0.60)], Vector3(0.1, -0.4, 1), 0.6]]
			T.leg = _feet(T, 1.0, 0.62, 0.82, 0.44, 0, 0.2, 0.34)
			B.leg = _feet(B, -1.0, 0.36, 0.94, 0.56, 0)
		"nuca":
			# Nuca com as duas mãos: cotovelos fechados na clavícula do outro, quadril longe para o joelho caber.
			T = _body(-1.34, 0.0, 0.967 - dt * 0.5, t.x, 5.0, 5.0, 1.0)
			B = _body(1.42, 0.0, 0.912 - db, b.x, 26.0, 14.0, -1.0)
			T.head = Vector3(0.14, 0.98, -0.14)
			B.head = Vector3(-0.74, 0.64, 0.14)
			B.look = Vector3(-0.72, -0.66, 0.0)
			T.arm = [[["F.head", Vector3(-0.20, -0.32, -0.52)], Vector3(0.2, -1, 0.22), 0.35], [["F.head", Vector3(-0.26, -0.16, 0.54)], Vector3(0.2, -1, -0.22), 0.35]]
			B.arm = [[["F.pel", Vector3(0.34, 0.60, -0.56)], Vector3(0.4, -0.3, -1), 0.75], [["F.che", Vector3(0.54, -0.80, 0.40)], Vector3(0.4, -0.7, 0.7), 0.75]]
			T.leg = _feet(T, 1.0, 0.44, 0.76, 0.40, 1, 0.15)
			B.leg = _feet(B, -1.0, 0.36, 0.92, 0.50, 1)
		"colar":
			# Colar simples: uma mão na nuca com o cotovelo no peito, a outra controla o bíceps. Testa com testa.
			T = _body(-1.52, -0.18, 0.937 - dt, t.x, 16.0, 9.0, 1.0, 6.0)
			B = _body(1.52, 0.18, 0.932 - db, b.x, 17.0, 9.0, -1.0, 6.0)
			T.head = Vector3(0.40, 0.86, -0.30)
			B.head = Vector3(-0.40, 0.86, 0.30)
			T.arm = [[["F.head", Vector3(-0.16, -0.50, -0.50)], Vector3(0.1, -1, 0.35), 0.30], [["F.el0", Vector3(-0.10, 0.16, -0.22)], Vector3(-0.2, -0.8, -0.6), 0.45]]
			B.arm = [[["F.head", Vector3(-0.16, -0.50, -0.50)], Vector3(-0.1, -1, -0.35), 0.30], [["F.el0", Vector3(0.10, 0.16, 0.22)], Vector3(0.2, -0.8, 0.6), 0.45]]
			T.leg = _feet(T, 1.0, 0.56, 0.86, 0.42, 1, 0.15)
			B.leg = _feet(B, -1.0, 0.54, 0.88, 0.44, 1, 0.1)
		"grade_dupla":
			# Prensa com as duas esgrimas: peito no peito, a cabeça embaixo do queixo, a perna de trás empurra.
			T = _body(-1.12, 0.14, 0.882 - dt, t.x, 15.0, 5.0, 1.0, 5.0)
			B = _body(0.72, -0.06, 0.942 - db, b.x, -3.0, -1.0, -1.0, 4.0)
			T.head = Vector3(0.34, 0.82, 0.46)
			T.look = Vector3(0.7, 0.0, 0.7)
			B.head = Vector3(-0.16, 0.96, -0.24)
			B.look = Vector3(-0.9, -0.3, -0.3)
			T.arm = [[["F.pel", Vector3(-0.30, 0.98, -0.66)], Vector3(-0.2, -0.4, 1), 0.45], [["F.pel", Vector3(-0.26, 1.10, 0.66)], Vector3(-0.2, -0.4, -1), 0.45]]
			B.arm = [[["F.che", Vector3(-0.52, -0.62, -0.12)], Vector3(0.1, -0.35, -1), 0.4], [["F.che", Vector3(-0.50, 0.02, 0.30)], Vector3(0.1, -0.5, 1), 0.4]]
			T.leg = _feet(T, 1.0, 0.66, 1.18, 0.42, 0, 0.45, 0.10)
			B.leg = _feet(B, -1.0, 0.66, -0.34, 0.62, 0)
		"grade_cabeca":
			# Prensa com uma esgrima e a mão no pulso: a testa empurra o queixo e o ombro segura o peito.
			T = _body(-1.22, -0.14, 0.892 - dt, t.x, 17.0, 6.0, 1.0, -8.0)
			B = _body(0.72, 0.08, 0.947 - db, b.x, -2.0, -1.0, -1.0, -4.0)
			T.head = Vector3(0.34, 0.86, -0.38)
			T.look = Vector3(0.9, 0.05, -0.35)
			B.head = Vector3(-0.14, 0.96, 0.26)
			B.look = Vector3(-0.9, -0.3, 0.3)
			T.arm = [[["F.che", Vector3(-0.34, -0.95, -0.62)], Vector3(-0.2, -0.4, 1), 0.5], [["F.wr0", Vector3(-0.12, 0.10, -0.14)], Vector3(-0.3, -0.8, -0.6), 0.25]]
			B.arm = [[["M.che", Vector3(0.70, -1.05, 0.62)], Vector3(0.2, -0.7, -0.7), 0.35], [["F.che", Vector3(-0.52, -0.56, 0.20)], Vector3(0.1, -0.35, 1), 0.4]]
			T.leg = _feet(T, 1.0, 0.68, 1.16, 0.42, 1, 0.45, 0.12)
			B.leg = _feet(B, -1.0, 0.64, -0.32, 0.60, 1)
		"grade_perna":
			# Queda travada na tela: cabeça na costela, mãos trancadas atrás das coxas e a perna de trás empurrando. Quem
			# está preso abre a base, prende um braço por cima e empurra a cabeça para baixo.
			T = _body(-1.72, 0.10, 0.765 - dt * 0.5, t.x, 34.0, 10.0, 1.0, 4.0)
			B = _body(0.66, -0.04, 0.902 - db, b.x, 9.0, 6.0, -1.0, 3.0)
			T.head = Vector3(0.52, 0.70, 0.50)
			T.look = Vector3(0.75, -0.05, 0.65)
			B.head = Vector3(-0.06, 0.96, -0.16)
			B.look = Vector3(-0.62, -0.80, -0.2)
			T.arm = [[["F.pel", Vector3(-0.50, -0.34, -0.40)], Vector3(-0.2, -0.5, 1), 0.35], [["F.pel", Vector3(-0.50, -0.28, 0.40)], Vector3(-0.2, -0.5, -1), 0.35]]
			B.arm = [[["F.che", Vector3(-0.44, -0.72, -0.24)], Vector3(0.1, 0.1, -1), 0.45], [["F.head", Vector3(-0.30, 0.34, 0.12)], Vector3(0.4, -0.3, 1), 0.7]]
			T.leg = _feet(T, 1.0, 0.72, 1.00, 0.46, 0, 0.5, 0.16)
			B.leg = _feet(B, -1.0, 0.50, -0.20, 0.84, 0)
		"grade_quadro":
			# O preso faz quadro: antebraço no queixo, a outra mão no bíceps, e o quadril escapa para abrir espaço.
			T = _body(-1.46, -0.16, 0.902 - dt, t.x, 16.0, 7.0, 1.0, -6.0)
			B = _body(0.70, 0.16, 0.922 - db, b.x, 2.0, 2.0, -1.0, -14.0)
			T.head = Vector3(0.22, 0.90, -0.36)
			T.look = Vector3(0.95, 0.0, -0.25)
			B.head = Vector3(0.06, 0.98, 0.20)
			B.look = Vector3(-0.90, -0.48, 0.1)
			T.arm = [[["F.che", Vector3(-0.22, -0.95, -0.62)], Vector3(-0.2, -0.4, 1), 0.5], [["F.pel", Vector3(0.34, 0.42, 0.58)], Vector3(-0.3, -0.5, -0.9), 0.6]]
			B.arm = [[["F.head", Vector3(0.26, -0.42, -0.30)], Vector3(0.3, -0.5, -0.9), 0.55], [["F.el0", Vector3(0.12, 0.30, -0.14)], Vector3(0.2, -0.8, 0.6), 0.5]]
			T.leg = _feet(T, 1.0, 0.62, 1.06, 0.44, 1, 0.45, 0.18)
			B.leg = _feet(B, -1.0, 0.60, -0.28, 0.62, 1)
		_:
			# Esgrima dividida: cada um com um braço por dentro e um por fora, orelha com orelha.
			T = _body(-1.12, -0.20, 0.922 - dt, t.x, 11.0, 6.0, 1.0, 8.0)
			B = _body(1.12, 0.20, 0.927 - db, b.x, 11.0, 6.0, -1.0, 8.0)
			T.head = Vector3(0.24, 0.92, -0.32)
			T.look = Vector3(0.9, -0.25, 0.25)
			B.head = Vector3(-0.24, 0.92, 0.32)
			B.look = Vector3(-0.9, -0.25, -0.25)
			T.arm = [[["F.che", Vector3(-0.42, -0.78, -0.62)], Vector3(-0.1, -0.55, 1), 0.60], [["F.che", Vector3(-0.44, -0.20, 0.60)], Vector3(0.0, 0.15, -1), 0.55]]
			B.arm = [[["F.che", Vector3(-0.42, -0.78, -0.62)], Vector3(0.1, -0.55, -1), 0.60], [["F.che", Vector3(-0.30, -0.20, 0.66)], Vector3(0.0, 0.15, 1), 0.55]]
			T.leg = _feet(T, 1.0, 0.54, 0.90, 0.44, 1, 0.2)
			B.leg = _feet(B, -1.0, 0.52, 0.92, 0.46, 1, 0.15)
	return {"T": T, "B": B}
