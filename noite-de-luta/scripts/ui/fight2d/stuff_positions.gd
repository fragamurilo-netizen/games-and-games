extends RefCounted
## As defesas de queda em volume, no formato das pegadas do clinch (`clinch_positions.gd`): `T` é quem entrou na queda,
## `B` quem defende. X vai de quem entrou para quem defende, Y sobe e Z é a direita de quem entrou. O canhoto espelha.
## `kneel` diz quanto cada perna está de joelho na lona (direita e esquerda); `lay` marca o corpo de quem não pisa de
## sola: a perna usa as regras do chão.
const Grips := preload("res://scripts/ui/fight2d/clinch_positions.gd")

## Cada defesa em etapas: [em que fração do lance começa, ficha, segundos da passagem].
const PLAN := {
	# A entrada baixa encontra o quadril fugindo: as pernas voam para trás e o peito cai nas costas de quem entrou.
	"sprawl": [[0.0, "entrada", 0.30], [0.27, "sprawl", 0.34], [0.66, "sprawl_sobe", 0.42]],
	# Uma perna presa: o braço passa por cima do dele, a outra mão empurra a cabeça, e a perna desce para trás.
	"whizzer": [[0.0, "entrada_uma", 0.30], [0.25, "whizzer", 0.34], [0.62, "whizzer_solta", 0.40]],
	# De costas na tela: base larga, quadril para a frente e a cabeça dele empurrada para baixo.
	"grade": [[0.0, "entrada", 0.30], [0.27, "tela", 0.34], [0.68, "tela_sobe", 0.42]],
	# A cinturada perde a trava quando o quadril recua e os dois braços entram por baixo.
	"esgrima": [[0.0, "trava", 0.30], [0.34, "esgrima", 0.44]],
	# O giro do arremesso bate no quadril que desce antes.
	"quadril": [[0.0, "giro", 0.36], [0.36, "quadril", 0.42], [0.70, "esgrima", 0.44]],
	# As saídas do clinch: quem sai (`B`) empurra, faz a moldura ou gira por fora. Na do árbitro os dois abrem as mãos.
	"sai_passo": [[0.0, "empurra", 0.24]],
	"sai_quadro": [[0.0, "moldura", 0.24], [0.36, "empurra", 0.20]],
	"sai_giro": [[0.0, "vira", 0.34], [0.44, "empurra", 0.22]],
	"sai_arbitro": [[0.0, "abre", 0.26]],
}


## Que defesa mostrar quando o lance não diz (fita e luta antiga).
static func plan(how: String, kind: String, fence: bool) -> String:
	if PLAN.has(how):
		return how
	if fence and kind in ["double", "single"]:
		return "grade"
	return {"double": "sprawl", "single": "whizzer", "throw": "quadril"}.get(kind, "esgrima")


static func _lean(spec: Dictionary, head: Vector3, look := Vector3.ZERO) -> void:
	spec.head = head
	if look != Vector3.ZERO:
		spec.look = look


static func sheet(name: String, t: Vector2, b: Vector2) -> Dictionary:
	var T := {}
	var B := {}
	match name:
		"entrada", "entrada_uma":
			# O passo de penetração: o joelho da frente na lona entre os pés do outro, a cabeça por fora do quadril e as
			# duas mãos atrás das coxas. Quem defende já baixa o peito e tira o quadril.
			var one := name == "entrada_uma"
			T = Grips._body(-1.55, 0.18 if one else 0.05, 0.44, t.x, 43.0, 5.0, 1.0)
			B = Grips._body(1.05, -0.05, 0.86, b.x, 27.0, 12.0, -1.0)
			_lean(T, Vector3(0.70, 0.66, 0.42 if not one else -0.38), Vector3(0.85, 0.05, 0.30 if not one else -0.3))
			_lean(B, Vector3(-0.45, 0.85, 0.20), Vector3(-0.45, -0.85, 0.0))
			var other := "F.kn1" if one else "F.kn0"
			T.arm = [[["F.kn1", Vector3(0.26, 0.42, 0.10)], Vector3(-0.1, -0.5, 1), 0.35], [[other, Vector3(0.28, 0.40 if not one else 0.05, -0.10)], Vector3(-0.1, -0.5, -1), 0.35]]
			T.leg = [[Vector3(-3.95, 0.34, 0.52), Vector3(0.4, -1, 0.3), Vector3(0.62, -0.78, 0.1)], [Vector3(-2.35, 0.15, -0.36), Vector3(1.0, -0.4, -0.12), Vector3(-0.35, -0.9, 0)]]
			T.kneel = Vector2(0.0, 1.0)
			T.lay = true
			B.arm = [[["F.che", Vector3(-0.58, -0.25, -0.36)], Vector3(0.3, 0.2, -1), 0.7], [["F.che", Vector3(-0.52, 0.10, 0.62)], Vector3(0.3, 0.2, 1), 0.7]]
			B.leg = Grips._feet(B, -1.0, 0.30, 0.78, 0.52, 1)
		"sprawl":
			# Achatado: quem entrou fica de joelhos e mãos estendidas, com o peito do outro pesando entre as escápulas. O
			# quadril de quem defende passa da linha da cabeça dele, as pernas esticadas e só a ponta dos pés na lona.
			T = {"hip": Vector3(-2.15, 1.36, 0.05), "pel": [Vector3(0.22, -0.97, 0), Vector3(0.97, 0.22, 0)], "che": [Vector3(-0.10, -0.99, 0), Vector3(0.99, -0.10, 0)]}
			_lean(T, Vector3(0.78, -0.12, 0.60), Vector3(0.35, -0.90, 0.25))
			T.arm = [[["F.kn1", Vector3(0.05, 0.70, 0.30)], Vector3(-0.2, -0.3, 1), 0.6], [["F.kn0", Vector3(0.05, 0.70, -0.30)], Vector3(-0.2, -0.3, -1), 0.6]]
			T.leg = [[Vector3(-3.05, 0.15, 0.62), Vector3(1.0, -0.6, 0.35), Vector3(-0.35, -0.9, 0)], [Vector3(-3.15, 0.15, -0.55), Vector3(1.0, -0.6, -0.30), Vector3(-0.35, -0.9, 0)]]
			T.kneel = Vector2(1.0, 1.0)
			T.lay = true
			B = {"hip": Vector3(2.02, 1.30, -0.18), "pel": [Vector3(-0.42, -0.90, 0), Vector3(-0.90, 0.42, 0)], "che": [Vector3(-0.50, -0.86, 0), Vector3(-0.86, 0.50, 0)]}
			_lean(B, Vector3(-0.72, 0.60, -0.30), Vector3(-0.85, -0.50, 0.0))
			# Um braço por baixo do pescoço, o outro por cima do ombro e por dentro da axila.
			B.arm = [[["F.che", Vector3(0.28, -0.62, -0.72)], Vector3(0.5, 0.2, -1), 0.4], [["F.che", Vector3(0.32, 0.06, 0.52)], Vector3(0.4, -0.2, 1), 0.4]]
			B.leg = [[Vector3(5.02, 0.44, -0.86), Vector3(-0.2, -1, -0.15), Vector3(-0.42, -0.90, 0)], [Vector3(4.90, 0.44, 0.78), Vector3(-0.2, -1, 0.15), Vector3(-0.42, -0.90, 0)]]
			B.lay = true
		"sprawl_sobe":
			# Os dois sobem: ele planta um pé e quem defendeu ainda empurra a cabeça para baixo antes de sair.
			T = Grips._body(-1.70, 0.10, 0.60, t.x, 52.0, 10.0, 1.0)
			_lean(T, Vector3(0.86, 0.30, 0.38), Vector3(0.75, -0.60, 0.2))
			T.arm = [[["F.pel", Vector3(0.35, 0.35, 0.62)], Vector3(-0.1, -0.6, 1), 0.7], [["F.pel", Vector3(0.35, 0.20, -0.62)], Vector3(-0.1, -0.6, -1), 0.7]]
			T.leg = [[Vector3(-0.95, 0.10, 0.55), Vector3(1, 0.3, 0.3), Vector3(1, -0.1, 0.2)], [Vector3(-3.30, 0.34, -0.42), Vector3(0.4, -1, -0.2), Vector3(0.62, -0.78, 0)]]
			T.lay = true
			B = Grips._body(1.72, -0.12, 0.72, b.x, 48.0, 8.0, -1.0)
			_lean(B, Vector3(-0.62, 0.76, -0.12), Vector3(-0.80, -0.60, 0.0))
			B.arm = [[["F.che", Vector3(-0.30, -0.10, -0.62)], Vector3(0.3, 0.0, -1), 0.7], [["F.head", Vector3(-0.44, 0.12, 0.10)], Vector3(0.3, 0.2, 1), 0.8]]
			B.leg = Grips._feet(B, -1.0, 0.34, 1.10, 0.58, 1, 0.35)
		"whizzer":
			# A perna da frente no alto, presa entre as coxas dele. O gancho por cima do braço pesa para baixo e a mão de
			# dentro empurra a cabeça para o outro lado.
			T = Grips._body(-1.28, 0.42, 0.72, t.x, 36.0, 8.0, 1.0, 14.0)
			_lean(T, Vector3(0.62, 0.70, -0.42), Vector3(0.75, -0.40, -0.45))
			T.arm = [[["F.kn1", Vector3(0.20, -0.10, 0.22)], Vector3(-0.2, -0.7, 1), 0.3], [["F.kn1", Vector3(0.16, -0.36, -0.20)], Vector3(-0.2, -0.7, -1), 0.3]]
			T.leg = Grips._feet(T, 1.0, 0.52, 0.84, 0.50, 1, 0.3)
			B = Grips._body(1.22, -0.30, 0.92, b.x, 24.0, 10.0, -1.0, -10.0)
			_lean(B, Vector3(-0.30, 0.94, 0.12), Vector3(-0.75, -0.62, 0.2))
			B.arm = [[["F.head", Vector3(-0.10, 0.20, -0.46)], Vector3(0.3, -0.4, -1), 0.75], [["F.che", Vector3(0.10, -0.62, 0.84)], Vector3(0.1, 0.5, 1), 0.35]]
			B.leg = [[Vector3(1.75, 0.07, -0.52), Vector3(-1, 0.1, -0.2), Vector3(-1, -0.02, -0.3)], [Vector3(-0.72, 1.30, 0.62), Vector3(-0.8, 0.8, 0.35), Vector3(-0.55, -0.80, 0.1)]]
		"whizzer_solta":
			# O pé volta para a lona atrás, o gancho continua e o quadril dele fica virado para fora.
			T = Grips._body(-1.42, 0.40, 0.74, t.x, 40.0, 8.0, 1.0, 18.0)
			_lean(T, Vector3(0.74, 0.60, -0.28), Vector3(0.8, -0.5, -0.2))
			T.arm = [[["F.pel", Vector3(0.10, 0.10, 0.62)], Vector3(-0.2, -0.6, 1), 0.7], [["F.pel", Vector3(0.42, 0.40, 0.10)], Vector3(-0.2, -0.7, -1), 0.7]]
			T.leg = Grips._feet(T, 1.0, 0.56, 0.90, 0.48, 1, 0.3)
			B = Grips._body(1.55, -0.24, 0.82, b.x, 34.0, 10.0, -1.0, -6.0)
			_lean(B, Vector3(-0.42, 0.90, -0.05), Vector3(-0.85, -0.50, 0.1))
			B.arm = [[["F.head", Vector3(-0.05, 0.25, -0.48)], Vector3(0.3, -0.4, -1), 0.85], [["F.che", Vector3(-0.20, -0.70, 0.80)], Vector3(0.1, 0.4, 1), 0.4]]
			B.leg = Grips._feet(B, -1.0, 0.34, 1.04, 0.56, 0, 0.3)
		"tela":
			# As costas na tela seguram o peso: pés bem abertos, quadril à frente, uma mão na nuca e a outra por baixo da axila.
			T = Grips._body(-1.55, 0.08, 0.46, t.x, 38.0, 4.0, 1.0)
			_lean(T, Vector3(0.66, 0.60, 0.46), Vector3(0.70, -0.45, 0.35))
			T.arm = [[["F.kn1", Vector3(0.22, 0.50, 0.14)], Vector3(-0.1, -0.5, 1), 0.35], [["F.kn0", Vector3(0.22, 0.50, -0.14)], Vector3(-0.1, -0.5, -1), 0.35]]
			T.leg = [[Vector3(-3.90, 0.34, 0.56), Vector3(0.4, -1, 0.3), Vector3(0.62, -0.78, 0.1)], [Vector3(-2.38, 0.15, -0.36), Vector3(1.0, -0.4, -0.12), Vector3(-0.35, -0.9, 0)]]
			T.kneel = Vector2(0.0, 1.0)
			T.lay = true
			B = Grips._body(0.72, -0.04, 0.83, b.x, 9.0, 12.0, -1.0)
			_lean(B, Vector3(-0.35, 0.92, -0.10), Vector3(-0.55, -0.80, 0.1))
			B.arm = [[["F.che", Vector3(0.10, -0.62, -0.80)], Vector3(0.4, -0.2, -1), 0.4], [["F.head", Vector3(-0.42, 0.10, 0.12)], Vector3(0.2, 0.3, 1), 0.75]]
			B.leg = Grips._feet(B, -1.0, 0.62, -0.10, 0.98, 1)
		"tela_sobe":
			# Ele desiste das pernas e sobe na prensa. Quem defendeu já tem um braço por dentro.
			T = Grips._body(-1.26, 0.12, 0.74, t.x, 28.0, 6.0, 1.0)
			_lean(T, Vector3(0.50, 0.78, 0.44), Vector3(0.75, -0.2, 0.5))
			T.arm = [[["F.pel", Vector3(0.02, 0.45, 0.78)], Vector3(-0.2, -0.4, 1), 0.5], [["F.pel", Vector3(-0.10, 0.75, -0.72)], Vector3(-0.2, -0.4, -1), 0.5]]
			T.leg = Grips._feet(T, 1.0, 0.60, 1.10, 0.44, 0, 0.45, 0.10)
			B = Grips._body(0.72, -0.04, 0.90, b.x, 2.0, 6.0, -1.0)
			_lean(B, Vector3(-0.20, 0.96, -0.20), Vector3(-0.80, -0.45, -0.1))
			B.arm = [[["F.che", Vector3(-0.36, -0.92, -0.62)], Vector3(0.2, -0.5, -1), 0.5], [["F.head", Vector3(-0.30, 0.0, 0.42)], Vector3(0.2, 0.0, 1), 0.6]]
			B.leg = Grips._feet(B, -1.0, 0.60, -0.20, 0.82, 1)
		"trava":
			# A cinturada fechada: as mãos dele trancadas na lombar e o quadril entrando por baixo.
			T = Grips._body(-1.00, 0.14, 0.80, t.x, 14.0, 6.0, 1.0, 6.0)
			_lean(T, Vector3(0.34, 0.84, 0.44), Vector3(0.75, -0.10, 0.6))
			T.arm = [[["F.pel", Vector3(-0.58, 1.05, -0.30)], Vector3(-0.1, -0.35, 1), 0.4], [["F.pel", Vector3(-0.64, 0.90, 0.28)], Vector3(-0.1, -0.35, -1), 0.4]]
			T.leg = Grips._feet(T, 1.0, 0.62, 0.86, 0.46, 0, 0.3, 0.30)
			B = Grips._body(0.90, -0.10, 0.86, b.x, 14.0, 8.0, -1.0, 4.0)
			_lean(B, Vector3(-0.32, 0.92, -0.26), Vector3(-0.85, -0.45, -0.2))
			B.arm = [[["F.che", Vector3(-0.56, -0.40, -0.40)], Vector3(0.1, 0.1, -1), 0.5], [["F.che", Vector3(0.10, -0.70, 0.84)], Vector3(0.1, 0.2, 1), 0.5]]
			B.leg = Grips._feet(B, -1.0, 0.34, 0.96, 0.62, 0)
		"giro":
			# O arremesso entra de lado: a bacia dele cruza na frente e o braço puxa a nuca. O quadril do outro já desce.
			T = Grips._body(-0.92, 0.24, 0.80, t.x, 14.0, 8.0, 1.0, -52.0)
			_lean(T, Vector3(0.20, 0.96, -0.10), Vector3(0.35, -0.15, -0.9))
			T.arm = [[["F.che", Vector3(-0.42, 0.18, 0.20)], Vector3(0.1, 0.1, 1), 0.4], [["F.el0", Vector3(0.08, 0.06, -0.20)], Vector3(-0.3, -0.7, -0.6), 0.3]]
			T.leg = Grips._feet(T, 1.0, 0.52, 0.50, 0.42, 0, 0.3, 0.24)
			B = Grips._body(1.10, -0.10, 0.84, b.x, 10.0, 6.0, -1.0, -4.0)
			_lean(B, Vector3(-0.22, 0.95, 0.18), Vector3(-0.85, -0.4, 0.1))
			B.arm = [[["F.pel", Vector3(-0.44, 0.50, -0.30)], Vector3(0.3, -0.5, -1), 0.6], [["F.che", Vector3(-0.50, -0.60, 0.40)], Vector3(0.1, -0.2, 1), 0.6]]
			B.leg = Grips._feet(B, -1.0, 0.36, 0.92, 0.62, 0)
		"quadril":
			# O bloqueio de quadril: a bacia baixa e à frente trava o giro, um braço em volta da cintura e a mão no osso.
			T = Grips._body(-1.02, 0.20, 0.84, t.x, 10.0, 8.0, 1.0, -34.0)
			_lean(T, Vector3(0.22, 0.95, -0.12), Vector3(0.55, -0.2, -0.7))
			T.arm = [[["F.che", Vector3(-0.30, 0.10, 0.44)], Vector3(0.1, 0.0, 1), 0.5], [["F.el0", Vector3(0.08, 0.06, -0.20)], Vector3(-0.3, -0.7, -0.6), 0.4]]
			T.leg = Grips._feet(T, 1.0, 0.50, 0.66, 0.44, 0, 0.2, 0.30)
			B = Grips._body(1.02, -0.12, 0.76, b.x, 16.0, 8.0, -1.0, -6.0)
			_lean(B, Vector3(-0.30, 0.92, 0.22), Vector3(-0.9, -0.3, 0.1))
			B.arm = [[["F.pel", Vector3(0.20, 0.28, -0.64)], Vector3(0.3, -0.5, -1), 0.7], [["F.pel", Vector3(-0.52, 0.80, 0.20)], Vector3(0.1, -0.3, 1), 0.45]]
			B.leg = Grips._feet(B, -1.0, 0.46, 1.00, 0.70, 0)
		"empurra":
			# As duas palmas no peito do outro e o quadril já indo embora: quem é empurrado endireita e recolhe as mãos.
			T = Grips._body(-1.66, 0.06, 0.90, t.x, -3.0, 5.0, 1.0)
			_lean(T, Vector3(0.10, 0.99, -0.05), Vector3(0.95, -0.10, 0.0))
			T.arm = [[["M.che", Vector3(1.05, -0.05, 0.46)], Vector3(0.1, -0.8, 0.6), 0.8], [["M.che", Vector3(1.20, -0.20, -0.42)], Vector3(0.1, -0.8, -0.6), 0.8]]
			T.leg = Grips._feet(T, 1.0, 0.42, 0.92, 0.48, 1, 0.1)
			B = Grips._body(1.72, -0.06, 0.87, b.x, 17.0, 8.0, -1.0)
			_lean(B, Vector3(-0.30, 0.94, 0.05), Vector3(-0.95, -0.15, 0.0))
			B.arm = [[["F.che", Vector3(0.52, -0.45, -0.38)], Vector3(0.1, -0.7, -0.7), 0.85], [["F.che", Vector3(0.52, -0.45, 0.38)], Vector3(0.1, -0.7, 0.7), 0.85]]
			B.leg = Grips._feet(B, -1.0, 0.40, 1.00, 0.50, 1, 0.2)
		"moldura":
			# O antebraço na clavícula e a outra mão no osso do quadril abrem o vão antes de sair.
			T = Grips._body(-1.36, 0.10, 0.88, t.x, 9.0, 6.0, 1.0, 4.0)
			_lean(T, Vector3(0.10, 0.97, 0.30), Vector3(0.90, -0.10, 0.3))
			T.arm = [[["F.che", Vector3(0.10, -0.30, -0.66)], Vector3(0.0, -0.4, 1), 0.6], [["F.el0", Vector3(0.05, 0.10, -0.20)], Vector3(-0.1, -0.7, -0.6), 0.6]]
			T.leg = Grips._feet(T, 1.0, 0.56, 0.90, 0.46, 0, 0.2)
			B = Grips._body(1.34, -0.08, 0.87, b.x, 12.0, 8.0, -1.0, 12.0)
			_lean(B, Vector3(-0.20, 0.97, -0.10), Vector3(-0.92, -0.20, -0.1))
			B.arm = [[["F.che", Vector3(0.44, 0.02, 0.14)], Vector3(-0.1, -0.5, -0.9), 0.6], [["F.pel", Vector3(0.44, 0.50, 0.42)], Vector3(0.3, -0.5, 0.8), 0.85]]
			B.leg = Grips._feet(B, -1.0, 0.40, 1.00, 0.56, 1, 0.2)
		"vira":
			# Uma esgrima levanta o braço dele, a outra mão empurra o ombro, e o passo por fora tira as costas da tela.
			T = Grips._body(-1.20, 0.34, 0.88, t.x, 12.0, 6.0, 1.0, -14.0)
			_lean(T, Vector3(0.30, 0.90, 0.30), Vector3(0.90, -0.15, -0.3))
			T.arm = [[["F.pel", Vector3(0.10, 0.90, -0.62)], Vector3(-0.1, -0.4, 1), 0.6], [["F.che", Vector3(0.20, -0.60, 0.60)], Vector3(-0.1, -0.4, -1), 0.6]]
			T.leg = Grips._feet(T, 1.0, 0.50, 0.96, 0.48, 0, 0.25)
			B = Grips._body(1.16, -0.62, 0.84, b.x, 15.0, 8.0, -1.0, 30.0)
			_lean(B, Vector3(-0.24, 0.95, -0.22), Vector3(-0.85, -0.10, 0.45))
			B.arm = [[["F.che", Vector3(-0.30, -0.80, -0.62)], Vector3(0.1, -0.5, -1), 0.55], [["F.che", Vector3(0.44, -0.10, 0.52)], Vector3(0.2, -0.5, 0.9), 0.85]]
			B.leg = Grips._feet(B, -1.0, 0.56, 0.92, 0.58, 1, 0.25)
		"abre":
			# O árbitro mandou soltar: os dois abrem as mãos na altura do peito e dão um passo para trás.
			T = Grips._body(-1.70, 0.04, 0.93, t.x, 1.0, 5.0, 1.0)
			_lean(T, Vector3(0.08, 1.0, 0.0), Vector3(1.0, -0.05, 0.0))
			T.arm = [[["M.che", Vector3(1.05, 0.05, 0.62)], Vector3(0.0, -0.9, 0.5), 1.0], [["M.che", Vector3(1.05, 0.05, -0.62)], Vector3(0.0, -0.9, -0.5), 1.0]]
			T.leg = Grips._feet(T, 1.0, 0.40, 0.84, 0.46, 1, 0.1)
			B = Grips._body(1.70, -0.04, 0.93, b.x, 1.0, 5.0, -1.0)
			_lean(B, Vector3(-0.08, 1.0, 0.0), Vector3(-1.0, -0.05, 0.0))
			B.arm = [[["M.che", Vector3(1.05, 0.05, 0.62)], Vector3(0.0, -0.9, -0.5), 1.0], [["M.che", Vector3(1.05, 0.05, -0.62)], Vector3(0.0, -0.9, 0.5), 1.0]]
			B.leg = Grips._feet(B, -1.0, 0.40, 0.84, 0.46, 1, 0.1)
		_:
			# Esgrima dupla: o quadril longe, os dois braços por baixo das axilas dele e a testa no peito.
			T = Grips._body(-1.30, 0.12, 0.88, t.x, 20.0, 8.0, 1.0, 5.0)
			_lean(T, Vector3(0.40, 0.86, 0.34), Vector3(0.85, -0.30, 0.2))
			T.arm = [[["F.che", Vector3(-0.50, -0.20, -0.44)], Vector3(0.0, 0.1, 1), 0.55], [["F.che", Vector3(-0.46, -0.10, 0.56)], Vector3(0.0, 0.1, -1), 0.55]]
			T.leg = Grips._feet(T, 1.0, 0.52, 0.86, 0.46, 0, 0.2)
			B = Grips._body(1.62, -0.12, 0.83, b.x, 32.0, 10.0, -1.0, 4.0)
			_lean(B, Vector3(-0.44, 0.86, -0.36), Vector3(-0.85, -0.35, -0.2))
			B.arm = [[["F.che", Vector3(-0.38, -0.90, -0.60)], Vector3(0.1, -0.6, -1), 0.5], [["F.che", Vector3(-0.38, -0.80, 0.62)], Vector3(0.1, -0.6, 1), 0.5]]
			B.leg = Grips._feet(B, -1.0, 0.44, 1.02, 0.56, 0, 0.25)
	return {"T": T, "B": B}
