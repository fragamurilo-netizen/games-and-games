extends RefCounted
## As finalizações em volume, no mesmo quadro e com a mesma escrita de `mat_positions.gd`: `T` é quem
## está por cima na posição e `B` quem está por baixo, e quem está por cima ataca do lado direito (Z
## negativo). A chave é o nome da cena de `sub_scenes.gd`.
##   pre   por onde o corpo passa antes de encaixar (a perna que sobe, o joelho que entra);
##   lock  encaixada;
##   pull  o que muda no aperto máximo: hip soma ao quadril; pel e che giram o tronco para trás (+) ou
##         para a frente (-), em radianos; arm0, arm1, leg0 e leg1 somam ao alvo da mão ou do pé;
##   tap   como quem está preso bate: [mão, onde, para onde o cotovelo abre];
##   turn  escrita com os papéis trocados: gira meia volta e anda esse tanto em X.

const V := {
	"mata_leao": {
		# Ambos apoiados no mesmo lado. A ficha marca os apoios na lona.
		# O encaixe das mãos e dos ganchos acompanha os ossos do adversário.
		"lock": {
			"B": {"hip": Vector3(0, 0.75, 0.47), "pel": [Vector3(0.18, 0.10, 1), Vector3(1, 0.12, -0.18)], "che": [Vector3(-0.07, 0.21, 1), Vector3(1, 0.16, 0.04)], "head": Vector3(0.94, -0.21, 0.28), "look": Vector3(-0.32, 0.30, 1),
				"arm": [[["F.el0", Vector3(-0.2, -0.2, 0.20)], Vector3(-1, 0.2, 0.5), 0.27], [["F.wr0", Vector3(-0.2, 0.16, 0.22)], Vector3(-1, -0.2, 0.4), 0.31]],
				"leg": [[Vector3(-2.35, 0.75, 1.46), Vector3(0.1, 0.42, 1), Vector3(-0.38, -0.45, 0.80)], [Vector3(-2.90, 0.21, 0.80), Vector3(0, -0.13, 1), Vector3(-0.38, -0.1, 0.95)]]},
			"T": {"hip": Vector3(0.09, 0.82, -0.49), "pel": [Vector3(0.13, 0.12, 1), Vector3(1, 0.17, -0.13)], "che": [Vector3(-0.04, 0.16, 1), Vector3(1, 0.21, 0.06)], "head": Vector3(0.75, 0.61, 0.31), "look": Vector3(-0.15, -0.24, 1),
				"arm": [[["F.che", Vector3(0.43, 0.04, -0.72)], Vector3(0.18, 0.58, 1), 0.17], [["F.head", Vector3(-0.47, 0.08, -0.12)], Vector3(-0.17, -0.4, 1), 0.45]],
				"leg": [[["F.pel", Vector3(0.90, -1.10, 0.14)], Vector3(-0.93, 0.56, 0.16), Vector3(-0.54, -0.65, 0.44)], [["F.pel", Vector3(0.87, -1.28, -0.08)], Vector3(-1, -0.24, 0.08), Vector3(-0.42, 0.53, 0.63)]]}},
		"pull": {"T": {"che": -0.04, "arm0": Vector3(0.05, 0, -0.04)}, "B": {"hip": Vector3(-0.07, 0.07, 0), "che": 0.05}},
		"tap": [1, ["F.kn1", Vector3(0.0, 0.22, 0.05)], Vector3(0, 0, 1)]},
	"neck_crank_c": {
		"lock": {
			"B": {"hip": Vector3(0, 0.45, 0), "pel": [Vector3(-0.80, 0.60, 0), Vector3(0.60, 0.80, 0)], "che": [Vector3(-0.90, 0.35, 0.20), Vector3(0.38, 0.92, 0)], "head": Vector3(0.42, 0.75, 0.50), "look": Vector3(-0.60, 0.35, 0.70),
				"arm": [[["M.che", Vector3(0.80, 0.30, 0.25)], Vector3(-0.3, -0.7, -0.7), 0.2], [["M.che", Vector3(0.75, 0.42, -0.40)], Vector3(-0.3, -0.7, 0.7), 0.2]],
				"leg": [[Vector3(-1.75, 0.15, -0.70), Vector3(-0.2, 1, -0.3), Vector3(-1, 0.1, -0.1)], [Vector3(-2.65, 0.15, 0.60), Vector3(-0.3, 1, 0.3), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(0.84, 0.44, 0), "pel": [Vector3(-0.90, 0.44, 0), Vector3(0.44, 0.90, 0)], "che": [Vector3(-0.98, 0.10, 0.10), Vector3(0.10, 0.99, 0)], "head": Vector3(-0.10, 0.85, -0.50),
				"arm": [[["F.head", Vector3(0.30, -0.12, -0.52)], Vector3(-1, 0.2, -0.5), 0.15], [["M.wr0", Vector3(0.10, -0.10, 0.12)], Vector3(-0.3, -0.3, 1), 0.2]],
				"leg": [[["F.pel", Vector3(0.95, -0.30, -0.20)], Vector3(-0.2, 0.6, -1), Vector3(-0.7, -0.1, 0.7)], [["F.pel", Vector3(0.95, -0.55, 0.25)], Vector3(-0.2, 0.7, 1), Vector3(-0.8, -0.1, -0.5)]]}},
		"pull": {"T": {"che": 0.12, "arm0": Vector3(0, 0, -0.16)}, "B": {"che": 0.10}},
		"tap": [1, ["F.kn1", Vector3(0.0, 0.22, 0.05)], Vector3(0, 0, 1)]},
	"twister": {
		"lock": {
			"B": {"hip": Vector3(0, 0.50, 0.05), "pel": [Vector3(-0.20, -0.45, 0.87), Vector3(0.95, 0.20, 0.25)], "che": [Vector3(-0.45, 0.80, 0.40), Vector3(0.88, 0.45, -0.05)], "head": Vector3(0.60, 0.55, 0.58), "look": Vector3(-0.50, 0.60, 0.62),
				"arm": [[["F.el0", Vector3(-0.10, 0.18, 0)], Vector3(-0.5, 0.2, -0.8), 0.3], [Vector3(1.10, 0.17, 1.90), Vector3(-0.3, 0.2, 1), 0.8]],
				"leg": [[Vector3(-2.30, 0.30, 0.75), Vector3(-0.2, 0.8, 0.5), Vector3(-1, 0, 0.3)], [Vector3(-1.65, 0.15, 1.15), Vector3(-0.2, 0.3, 1), Vector3(-1, -0.1, 0.3)]]},
			"T": {"hip": Vector3(0.62, 0.46, -0.72), "pel": [Vector3(-0.45, 0.55, 0.70), Vector3(0.84, 0.50, 0.15)], "che": [Vector3(-0.60, 0.50, 0.62), Vector3(0.68, 0.72, 0.08)], "head": Vector3(0.40, 0.90, 0.10),
				"arm": [[["F.head", Vector3(0.12, 0.44, 0.10)], Vector3(-0.8, 0.6, 0.2), 0.3], [["F.head", Vector3(-0.20, 0.42, -0.15)], Vector3(0.6, 0.1, 0.8), 0.3]],
				"leg": [[Vector3(-1.45, 0.95, 0.60), Vector3(-0.2, 1, -0.4), Vector3(-0.6, -0.2, 0.8)], [Vector3(-1.45, 0.30, 0.45), Vector3(-0.3, -0.2, 0.6), Vector3(-0.8, 0, 0.5)]]}},
		"pull": {"T": {"che": 0.24, "hip": Vector3(0.06, 0.05, -0.05)}, "B": {"che": 0.10}},
		"tap": [1, Vector3(1.10, 0.17, 1.90), Vector3(-0.3, 0.2, 1)]},
	"armbar_t": {
		"pre": {
			"B": {"hip": Vector3(0, 0.43, 0), "pel": [Vector3(0.05, 0.99, 0.10), Vector3(1, -0.05, 0)], "che": [Vector3(-0.05, 0.98, 0.18), Vector3(0.99, 0.08, 0)], "head": Vector3(0.90, 0.42, 0.05),
				"arm": [[["F.che", Vector3(0.45, -0.70, 0.05)], Vector3(0.2, 0.2, -1), 0.3], [["M.wr0", Vector3(-0.05, 0.05, 0.14)], Vector3(-0.3, 0.2, 1), 0.3]],
				"leg": [[Vector3(-1.35, 0.15, -0.55), Vector3(-0.3, 1, -0.2), Vector3(-1, -0.1, -0.1)], [Vector3(-1.55, 0.15, 0.55), Vector3(-0.3, 1, 0.2), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(2.05, 1.15, -0.80), "pel": [Vector3(-0.10, 0.05, 1), Vector3(0, 1, -0.05)], "che": [Vector3(-0.10, -0.40, 0.92), Vector3(0, 0.92, 0.40)], "head": Vector3(0, 0.95, 0.30),
				"arm": [[["F.wr0", Vector3(-0.05, 0.06, 0.10)], Vector3(-1, -0.2, -0.3), 0.2], [["F.el0", Vector3(0.05, 0.02, 0.14)], Vector3(1, -0.2, -0.3), 0.2]],
				"leg": [[Vector3(1.15, 0.35, 1.05), Vector3(-0.3, 1, 0.4), Vector3(-0.2, 0, 1)], [Vector3(3.25, 0.18, 0.85), Vector3(0.4, 1, 0.4), Vector3(0.1, 0, 1)]]}},
		"lock": {
			"B": {"hip": Vector3(0, 0.46, 0.05), "pel": [Vector3(0.05, 0.98, -0.12), Vector3(1, -0.05, 0)], "che": [Vector3(-0.05, 0.96, -0.24), Vector3(0.99, 0.05, -0.05)], "head": Vector3(0.95, 0.25, 0.10), "look": Vector3(-0.2, 0.95, -0.25),
				"arm": [[["F.che", Vector3(0.40, -0.40, 0.02)], Vector3(0.1, -1, 0.1), 0.45], [["F.kn0", Vector3(-0.10, 0.18, -0.25)], Vector3(-0.4, 0.4, 1), 0.4]],
				"leg": [[Vector3(-1.35, 0.15, -0.50), Vector3(-0.3, 1, -0.2), Vector3(-1, -0.1, -0.1)], [Vector3(-1.75, 0.15, 0.60), Vector3(-0.3, 1, 0.2), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(2.25, 0.50, -1.42), "pel": [Vector3(0, 0.99, 0.10), Vector3(0, 0.10, -0.99)], "che": [Vector3(0, 0.95, 0.30), Vector3(0, 0.30, -0.95)], "head": Vector3(0, 0.62, -0.78), "look": Vector3(0, 0.75, 0.66),
				"arm": [[["F.wr0", Vector3(-0.08, 0.06, 0.16)], Vector3(-1, 0.1, -0.4), 0.15], [["F.wr0", Vector3(0.08, 0.10, 0.0)], Vector3(1, 0.1, -0.4), 0.15]],
				"leg": [[Vector3(1.30, 0.34, 1.52), Vector3(-0.1, 1, 0.3), Vector3(0, 0.85, 0.55)], [Vector3(2.92, 0.34, 1.50), Vector3(0.1, 1, 0.3), Vector3(0, 0.85, 0.55)]]}},
		"pull": {"T": {"hip": Vector3(0, 0.34, 0.05), "pel": 0.12, "che": 0.24}, "B": {"che": 0.05, "hip": Vector3(0.05, 0.14, 0)}},
		"tap": [1, ["F.kn0", Vector3(-0.05, 0.22, -0.30)], Vector3(-0.4, 0.4, 1)]},
	"armbar_b": {
		"pre": {
			"B": {"hip": Vector3(0.30, 0.85, 0.15), "pel": [Vector3(-0.10, 0.97, -0.15), Vector3(0.70, -0.15, -0.70)], "che": [Vector3(-0.20, 0.95, 0.05), Vector3(0.72, 0.18, -0.66)], "head": Vector3(0.65, 0.55, -0.50),
				"arm": [[["F.wr0", Vector3(-0.05, 0.05, -0.12)], Vector3(-0.6, 0.1, -0.8), 0.2], [["F.el0", Vector3(0.05, 0.10, 0)], Vector3(0.6, 0.1, 0.5), 0.3]],
				"leg": [[["F.pel", Vector3(-0.55, 1.10, 0.10)], Vector3(-0.6, 0.7, -0.6), Vector3(-0.3, 0.2, 1)], [Vector3(-0.10, 2.10, 1.60), Vector3(0.6, 0.6, 1), Vector3(-0.3, 0.9, 0.2)]]},
			"T": {"hip": Vector3(-1.42, 1.20, 0), "pel": [Vector3(0.45, -0.90, 0), Vector3(0.90, 0.45, 0)], "che": [Vector3(0.38, -0.92, 0), Vector3(0.92, 0.38, 0)], "head": Vector3(0.85, 0.50, 0),
				"arm": [[["F.che", Vector3(0.45, -0.35, 0)], Vector3(-0.2, 0.3, 1), 0.4], [Vector3(0.60, 0.17, -1.30), Vector3(-0.5, 0.3, -1), 0.9]],
				"leg": [[Vector3(-2.50, 0.15, 0.80), Vector3(1, -0.3, 0.45), Vector3(-1, -0.2, 0)], [Vector3(-2.50, 0.15, -0.80), Vector3(1, -0.3, -0.45), Vector3(-1, -0.2, 0)]]}},
		"lock": {
			"B": {"hip": Vector3(0.72, 0.95, 0.42), "pel": [Vector3(-0.05, 0.97, -0.25), Vector3(0.05, -0.25, -0.97)], "che": [Vector3(0, 0.99, 0.10), Vector3(0.05, 0.10, -0.99)], "head": Vector3(0, 0.55, -0.83), "look": Vector3(0.05, 0.75, 0.65),
				"arm": [[["F.wr0", Vector3(-0.10, 0.08, 0.10)], Vector3(-1, 0.1, -0.3), 0.15], [["F.wr0", Vector3(0.08, 0.10, -0.02)], Vector3(1, 0.1, -0.3), 0.15]],
				"leg": [[Vector3(0.00, 2.42, -0.10), Vector3(-0.3, 0.8, 1), Vector3(0, 0.6, -0.8)], [Vector3(1.28, 2.50, -0.18), Vector3(0.3, 0.9, 1), Vector3(0, 0.6, -0.8)]]},
			"T": {"hip": Vector3(-1.35, 1.18, 0), "pel": [Vector3(0.40, -0.92, 0), Vector3(0.92, 0.40, 0)], "che": [Vector3(0.28, -0.96, 0.05), Vector3(0.96, 0.28, 0)], "head": Vector3(0.95, 0.15, -0.10), "look": Vector3(0.25, -0.90, -0.35),
				"arm": [[["F.che", Vector3(0.42, -0.12, 0)], Vector3(0.1, 1, 0.1), 0.45], [["M.wr0", Vector3(-0.10, 0.12, 0.40)], Vector3(-0.4, 0.1, -1), 0.4]],
				"leg": [[Vector3(-2.45, 0.15, 0.85), Vector3(1, -0.3, 0.45), Vector3(-1, -0.2, 0)], [Vector3(-2.45, 0.15, -0.85), Vector3(1, -0.3, -0.45), Vector3(-1, -0.2, 0)]]}},
		"pull": {"B": {"hip": Vector3(0, 0.26, 0.04), "pel": 0.14, "che": 0.12}, "T": {"che": -0.12, "hip": Vector3(0.05, -0.05, 0)}},
		"tap": [1, ["F.kn0", Vector3(0.0, 0.20, -0.15)], Vector3(-0.4, 0.4, -1)]},
	"triangulo_b": {
		"pre": {
			"B": {"hip": Vector3(0.30, 0.72, 0), "pel": [Vector3(0.05, 0.99, 0), Vector3(0.98, -0.15, 0)], "che": [Vector3(-0.25, 0.96, 0), Vector3(0.96, 0.25, 0)], "head": Vector3(0.80, 0.60, 0),
				"arm": [[["F.head", Vector3(-0.40, 0.05, -0.12)], Vector3(0.3, 0.1, -1), 0.4], [["F.wr0", Vector3(0.0, 0.06, 0.10)], Vector3(0.2, -0.1, 1), 0.2]],
				"leg": [[Vector3(-0.60, 2.55, -0.60), Vector3(-0.4, 0.6, -1), Vector3(-0.4, 0.8, 0.4)], [["F.pel", Vector3(0.45, 0.25, 0.55)], Vector3(0.1, 1, 0.8), Vector3(-0.5, 0.8, 0.2)]]},
			"T": {"hip": Vector3(-1.52, 1.18, 0), "pel": [Vector3(0.48, -0.88, 0), Vector3(0.88, 0.48, 0)], "che": [Vector3(0.36, -0.93, 0), Vector3(0.93, 0.36, 0)], "head": Vector3(0.88, 0.42, 0),
				"arm": [[["F.che", Vector3(0.45, -0.60, -0.10)], Vector3(-0.2, 0.3, 1), 0.4], [Vector3(0.10, 0.20, -1.25), Vector3(-0.5, 0.3, -1), 0.8]],
				"leg": [[Vector3(-2.60, 0.15, 0.80), Vector3(1, -0.3, 0.45), Vector3(-1, -0.2, 0)], [Vector3(-2.60, 0.15, -0.80), Vector3(1, -0.3, -0.45), Vector3(-1, -0.2, 0)]]}},
		"lock": {
			"B": {"hip": Vector3(0.62, 0.84, 0.05), "pel": [Vector3(0.22, 0.97, 0.05), Vector3(0.93, -0.22, -0.28)], "che": [Vector3(-0.14, 0.98, 0.05), Vector3(0.93, 0.12, -0.32)], "head": Vector3(0.74, 0.60, -0.25),
				"arm": [[["F.head", Vector3(-0.25, 0.42, -0.10)], Vector3(0.4, 0.1, -1), 0.35], [["F.head", Vector3(-0.25, 0.42, 0.12)], Vector3(0.4, 0.1, 1), 0.35]],
				"leg": [[Vector3(-0.22, 2.12, 0.72), Vector3(-0.2, 1, -0.8), Vector3(-0.5, 0.6, 0.6)], [Vector3(-1.50, 1.45, 0.98), Vector3(-0.2, 1, 0.55), Vector3(-0.4, 0.4, -0.8)]]},
			"T": {"hip": Vector3(-1.62, 1.10, 0), "pel": [Vector3(0.25, -0.97, 0), Vector3(0.97, 0.25, 0)], "che": [Vector3(0.22, -0.97, 0), Vector3(0.97, 0.22, 0)], "head": Vector3(0.98, 0.02, -0.05), "look": Vector3(0.10, -0.99, 0),
				"arm": [[["F.pel", Vector3(0.52, 0.95, 0.42)], Vector3(0.1, 0.5, 1), 0.4], [Vector3(0.35, 0.20, -1.35), Vector3(-0.5, 0.4, -1), 0.85]],
				"leg": [[Vector3(-2.85, 0.15, 0.85), Vector3(1, -0.3, 0.45), Vector3(-1, -0.2, 0)], [Vector3(-2.95, 0.15, -0.80), Vector3(1, -0.3, -0.45), Vector3(-1, -0.2, 0)]]}},
		"pull": {"B": {"hip": Vector3(-0.03, 0.12, 0), "pel": 0.12, "che": -0.10}, "T": {"che": -0.10, "hip": Vector3(0.04, -0.06, 0)}},
		"tap": [1, Vector3(0.35, 0.18, -1.35), Vector3(-0.5, 0.4, -1)]},
	"triangulo_t": {
		"lock": {
			"B": {"hip": Vector3(0, 0.45, 0), "pel": [Vector3(0.05, 0.99, 0), Vector3(1, -0.05, 0)], "che": [Vector3(-0.25, 0.96, 0), Vector3(0.95, 0.26, 0)], "head": Vector3(0.72, 0.68, 0), "look": Vector3(-0.60, 0.75, 0),
				"arm": [[["F.pel", Vector3(0.50, 0.70, 0.10)], Vector3(-0.2, 0.3, -1), 0.4], [["F.pel", Vector3(0.10, 0.20, -0.62)], Vector3(-0.3, -0.2, 1), 0.5]],
				"leg": [[Vector3(-1.35, 0.15, -0.55), Vector3(-0.3, 1, -0.2), Vector3(-1, -0.1, -0.1)], [Vector3(-1.60, 0.15, 0.55), Vector3(-0.3, 1, 0.2), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(2.75, 1.42, 0), "pel": [Vector3(0.45, -0.89, 0), Vector3(0.89, 0.45, 0)], "che": [Vector3(0.20, -0.98, 0), Vector3(0.98, 0.20, 0)], "head": Vector3(0.85, 0.10, 0), "look": Vector3(-0.55, -0.80, 0),
				"arm": [[Vector3(5.10, 0.17, 1.05), Vector3(-0.2, 0.4, 1), 0.95], [Vector3(5.10, 0.17, -1.05), Vector3(-0.2, 0.4, -1), 0.95]],
				"leg": [[Vector3(2.05, 0.42, -0.72), Vector3(-0.6, -0.4, 1), Vector3(-0.6, -0.1, -0.8)], [Vector3(0.95, 0.45, -0.20), Vector3(-0.6, -0.4, -1), Vector3(-0.6, -0.2, 0.7)]]}},
		"pull": {"T": {"hip": Vector3(-0.05, -0.12, 0), "che": -0.10}, "B": {"che": -0.12}},
		"tap": [1, ["F.kn1", Vector3(-0.10, 0.16, 0.05)], Vector3(-0.3, 0.2, 1)]},
	"guilhotina_b": {
		"lock": {
			"B": {"hip": Vector3(0, 0.50, 0), "pel": [Vector3(-0.22, 0.97, 0), Vector3(0.97, 0.22, 0)], "che": [Vector3(-0.42, 0.90, -0.10), Vector3(0.90, 0.42, 0.05)], "head": Vector3(0.80, 0.58, 0.15), "look": Vector3(-0.60, 0.70, -0.45),
				"arm": [[["M.che", Vector3(0.62, -0.72, 0.12)], Vector3(-0.6, 0.35, -1), 0.15], [["M.wr0", Vector3(0.02, 0.12, 0.10)], Vector3(-0.2, 0.0, 1), 0.2]],
				"leg": [[["F.pel", Vector3(-0.66, 0.40, 0.10)], Vector3(-0.5, 0.5, -1), Vector3(-0.35, 0.25, 1)], [["F.pel", Vector3(-0.68, 0.12, -0.12)], Vector3(-0.5, 0.5, 1), Vector3(-0.35, 0.25, -1)]]},
			"T": {"hip": Vector3(-1.30, 1.22, -0.08), "pel": [Vector3(0.18, -0.98, 0), Vector3(0.98, 0.18, -0.10)], "che": [Vector3(0.02, -0.99, 0), Vector3(0.98, 0.02, -0.18)], "head": Vector3(0.90, -0.30, -0.25), "look": Vector3(-0.30, -0.95, 0.10),
				"arm": [[["F.che", Vector3(0.55, -1.30, -0.55)], Vector3(-0.3, 0.3, 1), 0.5], [Vector3(0.95, 0.20, -1.85), Vector3(-0.4, 0.4, -1), 0.9]],
				"leg": [[Vector3(-2.60, 0.15, 0.85), Vector3(1, -0.3, 0.45), Vector3(-1, -0.2, 0)], [Vector3(-3.10, 0.15, -0.80), Vector3(1, -0.3, -0.35), Vector3(-1, -0.2, 0)]]}},
		"pull": {"B": {"hip": Vector3(-0.12, 0.16, 0), "pel": 0.10, "che": 0.26}, "T": {"che": -0.08}},
		"tap": [0, ["F.pel", Vector3(0.10, 0.35, -0.55)], Vector3(-0.3, 0.3, 1)]},
	"guilhotina_t": {
		"lock": {
			"B": {"hip": Vector3(-0.20, 0.45, -0.10), "pel": [Vector3(-0.15, 0.98, 0), Vector3(0.95, 0.20, 0.15)], "che": [Vector3(-0.62, 0.76, -0.15), Vector3(0.74, 0.64, 0.24)], "head": Vector3(0.10, 0.98, 0.15), "look": Vector3(-0.95, 0.10, 0.10),
				"arm": [[["F.wr0", Vector3(-0.05, -0.08, -0.12)], Vector3(-0.2, -0.5, -1), 0.3], [["F.el0", Vector3(0.0, -0.10, 0.10)], Vector3(-0.2, -0.4, 1), 0.3]],
				"leg": [[Vector3(-1.75, 0.15, -0.60), Vector3(-0.3, 1, -0.2), Vector3(-1, -0.1, -0.1)], [Vector3(-2.05, 0.15, 0.50), Vector3(-0.3, 1, 0.2), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(0.10, 1.22, -0.10), "pel": [Vector3(0.93, -0.36, 0), Vector3(0.36, 0.93, 0)], "che": [Vector3(0.70, -0.70, 0.10), Vector3(0.70, 0.70, 0)], "head": Vector3(0.62, 0.78, -0.10), "look": Vector3(0.70, -0.70, 0.20),
				"arm": [[["M.che", Vector3(0.62, -0.95, 0.02)], Vector3(0.5, -0.2, 1), 0.15], [["M.wr0", Vector3(0.05, 0.08, -0.12)], Vector3(-0.2, -0.2, -1), 0.2]],
				"leg": [[Vector3(-0.60, 0.15, 1.05), Vector3(1, -0.4, 0.6), Vector3(-1, -0.2, -0.2)], [Vector3(-0.60, 0.15, -1.20), Vector3(1, -0.4, -0.6), Vector3(-1, -0.2, 0.2)]]}},
		"pull": {"T": {"che": 0.24, "pel": 0.12}, "B": {"che": -0.10}},
		"tap": [1, ["F.kn0", Vector3(0.0, 0.20, 0.08)], Vector3(-0.2, 0.1, 1)]},
	"kimura_t": {
		"lock": {
			"B": {"hip": Vector3(0, 0.43, 0), "pel": [Vector3(0.05, 0.94, -0.34), Vector3(1, -0.03, 0)], "che": [Vector3(-0.05, 0.86, -0.50), Vector3(0.99, 0.05, 0)], "head": Vector3(0.92, 0.35, -0.10), "look": Vector3(-0.10, 0.90, 0.40),
				"arm": [[["F.pel", Vector3(0.30, 0.45, 0.30)], Vector3(-0.3, 0.3, -1), 0.6], [Vector3(1.05, 0.62, 1.75), Vector3(0.35, 0.25, 1), 0.2]],
				"leg": [[Vector3(-1.45, 0.15, -0.45), Vector3(-0.3, 1, -0.2), Vector3(-1, -0.1, -0.1)], [Vector3(-1.95, 0.15, 0.55), Vector3(-0.3, 1, 0.25), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(1.40, 1.02, -1.62), "pel": [Vector3(0, -0.94, 0.34), Vector3(0.12, 0.34, 0.93)], "che": [Vector3(0, -0.92, 0.38), Vector3(0.16, 0.38, 0.91)], "head": Vector3(0.05, 0.55, 0.83), "look": Vector3(-0.15, -0.85, 0.50),
				"arm": [[["F.wr1", Vector3(-0.04, 0.12, -0.06)], Vector3(-1, 0.3, 0.1), 0.15], [["M.wr0", Vector3(0.16, -0.08, 0.10)], Vector3(1, -0.5, 0.7), 0.15]],
				"leg": [[Vector3(0.35, 0.15, -2.75), Vector3(-0.35, -0.3, 1), Vector3(-0.2, -0.5, -0.8)], [Vector3(2.75, 0.15, -2.85), Vector3(0.35, -0.3, 1), Vector3(0.2, -0.5, -0.8)]]}},
		"pull": {"T": {"hip": Vector3(0.05, 0.14, 0.05), "che": 0.16}, "B": {"arm1": Vector3(0.10, 0.62, -0.22), "che": 0.05, "hip": Vector3(0, 0.12, 0)}},
		"tap": [0, ["F.pel", Vector3(0.10, 0.55, 0.52)], Vector3(-0.3, 0.3, -1)]},
	"americana": {
		"lock": {
			"B": {"hip": Vector3(0, 0.43, 0), "pel": [Vector3(0.05, 0.99, -0.12), Vector3(1, -0.03, 0)], "che": [Vector3(-0.05, 0.99, -0.08), Vector3(0.99, 0.05, 0)], "head": Vector3(0.92, 0.35, -0.12), "look": Vector3(-0.15, 0.90, 0.40),
				"arm": [[["F.pel", Vector3(0.30, 0.45, 0.30)], Vector3(-0.3, 0.3, -1), 0.6], [Vector3(3.15, 0.20, 1.95), Vector3(-0.5, 0.15, 1), 0.3]],
				"leg": [[Vector3(-1.45, 0.15, -0.45), Vector3(-0.3, 1, -0.2), Vector3(-1, -0.1, -0.1)], [Vector3(-1.75, 0.15, 0.55), Vector3(-0.3, 1, 0.25), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(1.25, 0.80, -1.50), "pel": [Vector3(0, -0.96, 0.26), Vector3(0.22, 0.26, 0.94)], "che": [Vector3(0.05, -0.95, 0.30), Vector3(0.32, 0.30, 0.90)], "head": Vector3(0.45, 0.45, 0.78), "look": Vector3(0.35, -0.75, 0.50),
				"arm": [[["M.wr1", Vector3(-0.22, 0.0, 0.10)], Vector3(-0.8, -0.3, 1), 0.15], [["F.wr1", Vector3(0.02, 0.10, -0.04)], Vector3(1, 0.2, -0.3), 0.15]],
				"leg": [[Vector3(-0.05, 0.15, -2.55), Vector3(-0.35, -0.25, 1), Vector3(-0.2, -0.5, -0.8)], [Vector3(1.55, 0.15, -4.75), Vector3(0.2, -1, 0), Vector3(0, -0.8, -0.6)]]}},
		"montada": {
			"T": {"hip": Vector3(0.30, 1.12, 0), "pel": [Vector3(0.28, -0.96, 0), Vector3(0.96, 0.28, 0.05)], "che": [Vector3(0.12, -0.99, 0.05), Vector3(0.97, 0.12, 0.20)], "head": Vector3(0.80, 0.35, 0.40), "look": Vector3(0.40, -0.75, 0.50),
				"leg": [[Vector3(-0.65, 0.15, 1.00), Vector3(1, -0.4, 0.7), Vector3(-1, -0.2, -0.3)], [Vector3(-0.65, 0.15, -1.05), Vector3(1, -0.4, -0.7), Vector3(-1, -0.2, 0.3)]]}},
		"pull": {"T": {"hip": Vector3(0, 0.05, 0.05)}, "B": {"arm1": Vector3(-0.85, 0.02, 0.10), "che": 0.04, "hip": Vector3(0, 0.12, 0)}},
		"tap": [0, ["F.pel", Vector3(0.10, 0.45, 0.52)], Vector3(-0.3, 0.3, -1)]},
	"kimura_b": {
		"lock": {
			"B": {"hip": Vector3(0.20, 0.50, 0.30), "pel": [Vector3(-0.35, 0.90, -0.25), Vector3(0.85, 0.40, 0.25)], "che": [Vector3(-0.68, 0.70, 0.10), Vector3(0.62, 0.62, 0.48)], "head": Vector3(0.45, 0.80, 0.35), "look": Vector3(-0.90, 0.0, 0.40),
				"arm": [[["M.wr1", Vector3(-0.06, 0.02, -0.16)], Vector3(-0.4, 1, 0.1), 0.15], [["F.wr0", Vector3(0.08, 0.08, 0.06)], Vector3(0.5, -0.3, 1), 0.15]],
				"leg": [[["F.pel", Vector3(-0.60, 0.65, 0.05)], Vector3(-0.3, 0.6, -1), Vector3(-0.35, 0.2, 1)], [["F.pel", Vector3(-0.66, 0.15, -0.15)], Vector3(-0.5, 0.4, 1), Vector3(-0.35, 0.2, -1)]]},
			"T": {"hip": Vector3(-1.40, 1.18, -0.10), "pel": [Vector3(0.42, -0.90, 0), Vector3(0.90, 0.42, 0)], "che": [Vector3(0.20, -0.97, 0.10), Vector3(0.97, 0.20, 0.02)], "head": Vector3(0.88, 0.25, -0.35), "look": Vector3(0.40, -0.85, 0.30),
				"arm": [[Vector3(-0.35, 0.95, 1.85), Vector3(0.45, -0.2, 1), 0.2], [Vector3(1.35, 0.17, -1.20), Vector3(-0.5, 0.3, -1), 0.9]],
				"leg": [[Vector3(-2.50, 0.15, 0.75), Vector3(1, -0.3, 0.45), Vector3(-1, -0.2, 0)], [Vector3(-2.55, 0.15, -0.80), Vector3(1, -0.3, -0.45), Vector3(-1, -0.2, 0)]]}},
		"pull": {"B": {"che": 0.10, "hip": Vector3(0.05, 0.05, 0.12)}, "T": {"arm0": Vector3(-0.35, 0.85, -0.35), "che": -0.12}},
		"tap": [1, Vector3(1.35, 0.17, -1.20), Vector3(-0.5, 0.3, -1)]},
	"katagatame": {
		"lock": {
			"B": {"hip": Vector3(0, 0.44, 0), "pel": [Vector3(0.05, 0.99, 0.08), Vector3(1, -0.05, 0)], "che": [Vector3(-0.05, 0.98, 0.15), Vector3(0.99, 0.06, 0)], "head": Vector3(0.93, 0.35, 0.08), "look": Vector3(-0.15, 0.95, 0.25),
				"arm": [[Vector3(3.10, 1.25, 0.80), Vector3(0.7, 1, -0.3), 0.4], [["M.wr0", Vector3(-0.05, -0.02, 0.12)], Vector3(-0.2, 0.2, 1), 0.3]],
				"leg": [[Vector3(-1.35, 0.15, -0.55), Vector3(-0.3, 1, -0.2), Vector3(-1, -0.1, -0.1)], [Vector3(-1.75, 0.15, 0.55), Vector3(-0.3, 1, 0.25), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(0.12, 0.80, -1.95), "pel": [Vector3(0.05, -0.99, 0.10), Vector3(0.84, 0.08, 0.54)], "che": [Vector3(0, -0.99, 0.05), Vector3(0.87, 0.0, 0.50)], "head": Vector3(0.93, -0.25, -0.05), "look": Vector3(0.20, -0.85, -0.50),
				"arm": [[Vector3(2.80, 0.22, -0.62), Vector3(0.7, -0.35, 1), 0.2], [Vector3(3.25, 0.50, -0.95), Vector3(0.2, -0.3, -1), 0.4]],
				"leg": [[Vector3(-1.75, 0.15, -1.75), Vector3(0.2, -0.4, 1), Vector3(-0.7, -0.6, -0.4)], [Vector3(-2.45, 0.15, -3.95), Vector3(0.1, -1, -0.2), Vector3(-0.6, -0.7, -0.4)]]}},
		"montada": {
			"T": {"hip": Vector3(0.05, 1.05, -0.35), "pel": [Vector3(0.10, -0.99, 0), Vector3(0.97, 0.10, 0.12)], "che": [Vector3(0, -0.99, 0.05), Vector3(0.97, -0.05, 0.12)],
				"leg": [[Vector3(-0.95, 0.15, 1.00), Vector3(1, -0.4, 0.8), Vector3(-1, -0.2, -0.3)], [Vector3(-0.95, 0.15, -1.40), Vector3(1, -0.4, -0.7), Vector3(-1, -0.2, 0.3)]]}},
		"pull": {"T": {"hip": Vector3(0.08, -0.06, 0.05), "che": -0.08}, "B": {"hip": Vector3(0, 0.22, 0)}},
		"tap": [1, ["F.che", Vector3(-0.42, -0.80, 0.15)], Vector3(-0.2, 0.5, 1)]},
	"darce": {
		"lock": {
			"B": {"hip": Vector3(0, 0.52, 0.10), "pel": [Vector3(-0.05, 0.40, -0.92), Vector3(1, 0, 0)], "che": [Vector3(-0.10, 0.35, -0.93), Vector3(0.98, 0.10, -0.12)], "head": Vector3(0.80, 0.10, -0.58), "look": Vector3(-0.45, 0.10, -0.88),
				"arm": [[["F.che", Vector3(0.40, -0.90, 0.55)], Vector3(-0.3, -0.2, -1), 0.5], [Vector3(2.80, 0.95, -1.25), Vector3(0.3, 1, -0.2), 0.4]],
				"leg": [[Vector3(-1.10, 0.15, -1.30), Vector3(0.4, 0.2, -1), Vector3(-0.9, 0, -0.3)], [Vector3(-1.60, 0.15, 0.25), Vector3(-0.1, 1, -0.3), Vector3(-1, -0.1, -0.2)]]},
			"T": {"hip": Vector3(0.95, 0.90, -2.75), "pel": [Vector3(0.05, -0.97, 0.24), Vector3(0.28, 0.24, 0.93)], "che": [Vector3(0.05, -0.97, 0.20), Vector3(0.45, 0.20, 0.87)], "head": Vector3(0.65, 0.15, 0.75), "look": Vector3(-0.40, -0.80, 0.30),
				"arm": [[Vector3(3.05, 0.70, -0.55), Vector3(-0.4, -0.5, 1), 0.2], [["F.head", Vector3(-0.35, 0.35, -0.05)], Vector3(1, 0.1, 0.2), 0.3]],
				"leg": [[Vector3(-0.70, 0.15, -5.40), Vector3(-0.2, -1, 0.2), Vector3(-0.2, -0.8, -0.6)], [Vector3(1.55, 0.15, -4.25), Vector3(0.5, -0.4, 1), Vector3(0, -0.7, -0.7)]]}},
		"pull": {"T": {"hip": Vector3(0, -0.10, 0.10), "che": -0.14}, "B": {"che": -0.10}},
		"tap": [0, ["F.che", Vector3(0.10, -0.95, 0.62)], Vector3(-0.3, 0.2, -1)]},
	"frontal": {
		"lock": {
			"B": {"hip": Vector3(0, 1.28, 0), "pel": [Vector3(-0.05, -0.99, 0), Vector3(0.99, -0.05, 0)], "che": [Vector3(-0.10, -0.99, 0), Vector3(0.99, -0.10, 0)], "head": Vector3(0.85, -0.45, 0.10), "look": Vector3(-0.45, -0.85, 0),
				"arm": [[["F.wr0", Vector3(-0.10, 0.02, 0.12)], Vector3(-0.3, -0.5, 1), 0.3], [Vector3(2.25, 0.17, -0.95), Vector3(-0.6, 0.1, -0.6), 0.85]],
				"leg": [[Vector3(-1.45, 0.15, 0.60), Vector3(1, -0.4, 0.2), Vector3(-1, -0.3, 0)], [Vector3(-1.45, 0.15, -0.60), Vector3(1, -0.4, -0.2), Vector3(-1, -0.3, 0)]]},
			"T": {"hip": Vector3(3.95, 1.05, 0.10), "pel": [Vector3(-0.25, -0.97, 0), Vector3(-0.96, 0.25, 0)], "che": [Vector3(-0.12, -0.99, 0), Vector3(-0.99, 0.12, -0.05)], "head": Vector3(-0.90, 0.15, 0.30), "look": Vector3(-0.35, -0.90, -0.10),
				"arm": [[["F.che", Vector3(0.62, 0.10, 0.35)], Vector3(-0.2, -0.3, -1), 0.15], [["M.wr0", Vector3(0.05, -0.08, 0.16)], Vector3(-0.1, -0.3, 1), 0.2]],
				"leg": [[Vector3(6.75, 0.15, -0.95), Vector3(0.1, -1, -0.2), Vector3(0.6, -0.8, 0)], [Vector3(6.35, 0.15, 1.10), Vector3(0.1, -1, 0.3), Vector3(0.6, -0.8, 0)]]}},
		"pull": {"T": {"hip": Vector3(-0.05, -0.12, 0), "che": -0.12}, "B": {"che": -0.10, "hip": Vector3(0.05, -0.10, 0)}},
		"tap": [1, ["F.pel", Vector3(0.10, 0.70, 0.60)], Vector3(-0.2, 0.5, -1)]},
	"omoplata": {
		"pre": {
			"B": {"hip": Vector3(0.35, 0.72, 0.55), "pel": [Vector3(-0.10, 0.97, -0.10), Vector3(0.75, 0.05, 0.62)], "che": [Vector3(-0.30, 0.92, -0.20), Vector3(0.78, 0.35, 0.48)], "head": Vector3(0.65, 0.65, 0.30),
				"arm": [[["F.pel", Vector3(-0.40, 0.50, 0.40)], Vector3(0.2, 0.6, -0.6), 0.5], [["F.wr0", Vector3(0.0, 0.08, 0.10)], Vector3(0.2, -0.1, 1), 0.2]],
				"leg": [[["F.pel", Vector3(0.40, 0.20, -0.30)], Vector3(0.2, 0.8, -0.8), Vector3(-0.4, 0.8, 0)], [Vector3(0.55, 2.25, -0.15), Vector3(-0.3, 1, 0.6), Vector3(0.1, 0.5, -0.8)]]},
			"T": {"hip": Vector3(-1.75, 1.10, 0), "pel": [Vector3(0.25, -0.97, 0), Vector3(0.97, 0.25, 0)], "che": [Vector3(0.10, -0.99, 0), Vector3(0.99, 0.10, 0)], "head": Vector3(0.95, 0.05, -0.20), "look": Vector3(0.30, -0.95, 0),
				"arm": [[["F.pel", Vector3(0.48, 0.60, -0.10)], Vector3(-0.4, 0.2, 1), 0.3], [Vector3(0.75, 0.17, -1.25), Vector3(-0.5, 0.3, -1), 0.9]],
				"leg": [[Vector3(-2.90, 0.15, 0.75), Vector3(1, -0.3, 0.45), Vector3(-1, -0.2, 0)], [Vector3(-2.95, 0.15, -0.80), Vector3(1, -0.3, -0.45), Vector3(-1, -0.2, 0)]]}},
		"lock": {
			"B": {"hip": Vector3(0.10, 0.48, 1.55), "pel": [Vector3(0.93, 0.25, -0.26), Vector3(-0.22, 0.97, 0)], "che": [Vector3(0.90, -0.25, -0.35), Vector3(0.18, 0.96, -0.20)], "head": Vector3(0.30, 0.94, -0.15), "look": Vector3(0.10, -0.45, -0.85),
				"arm": [[["F.wr0", Vector3(0.0, 0.10, 0.06)], Vector3(-0.4, -0.2, 1), 0.2], [["F.pel", Vector3(-0.48, 0.35, 0.05)], Vector3(-0.6, 0.3, -0.5), 0.6]],
				"leg": [[Vector3(-0.15, 0.20, 2.75), Vector3(1, 0.3, 0.6), Vector3(-0.8, 0, 0.6)], [Vector3(1.35, 0.32, -0.95), Vector3(0.4, 1, -0.2), Vector3(0.4, 0.3, -0.85)]]},
			"T": {"hip": Vector3(-2.35, 0.85, -0.10), "pel": [Vector3(-0.10, -0.99, 0), Vector3(0.99, -0.10, 0.02)], "che": [Vector3(-0.08, -0.99, -0.12), Vector3(0.99, -0.08, 0.04)], "head": Vector3(0.90, -0.05, -0.42), "look": Vector3(0.40, -0.45, -0.80),
				"arm": [[["F.pel", Vector3(0.42, 0.72, 0.15)], Vector3(-0.8, 0.2, 0.7), 0.3], [Vector3(1.20, 0.17, -1.55), Vector3(-0.4, 0.3, -1), 0.9]],
				"leg": [[Vector3(-3.95, 0.15, 0.60), Vector3(0.7, -0.6, 0.5), Vector3(-0.8, -0.5, 0)], [Vector3(-4.10, 0.15, -0.70), Vector3(0.7, -0.6, -0.5), Vector3(-0.8, -0.5, 0)]]}},
		"pull": {"B": {"che": -0.34, "hip": Vector3(0.10, 0.05, 0)}, "T": {"arm0": Vector3(0.15, 0.20, 0.05), "hip": Vector3(0, -0.10, 0)}},
		"tap": [1, Vector3(1.20, 0.17, -1.55), Vector3(-0.4, 0.3, -1)]},
	"heel_t": {
		"pre": {
			"B": {"hip": Vector3(0, 0.46, 0), "pel": [Vector3(-0.15, 0.98, 0), Vector3(0.98, 0.15, 0)], "che": [Vector3(-0.35, 0.93, 0), Vector3(0.93, 0.35, 0)], "head": Vector3(0.75, 0.65, 0),
				"arm": [[Vector3(1.20, 0.17, -1.40), Vector3(0.3, 0.2, -1), 0.9], [["F.kn1", Vector3(0.05, 0.22, 0.0)], Vector3(-0.1, 0, 1), 0.5]],
				"leg": [[["F.che", Vector3(0.45, -1.05, -0.70)], Vector3(0, 1, -0.3), Vector3(-0.3, 1, -0.2)], [["F.pel", Vector3(0.50, 0.30, 0.35)], Vector3(0.1, 1, 0.7), Vector3(-0.4, 0.9, 0.2)]]},
			"T": {"hip": Vector3(-1.10, 0.62, 0.05), "pel": [Vector3(0.75, 0.66, 0), Vector3(-0.66, 0.75, 0)], "che": [Vector3(0.90, 0.35, 0), Vector3(-0.35, 0.93, 0)], "head": Vector3(-0.10, 0.99, 0),
				"arm": [[["F.an0", Vector3(0.10, 0.12, 0.14)], Vector3(-0.3, -0.4, 1), 0.3], [["F.an0", Vector3(0.20, -0.12, -0.10)], Vector3(-0.3, -0.4, -1), 0.2]],
				"leg": [[["F.pel", Vector3(-0.05, 0.10, -0.40)], Vector3(0.1, 1, 0.4), Vector3(0.8, 0.5, 0)], [Vector3(-0.20, 0.17, -1.30), Vector3(0.1, 1, -0.4), Vector3(0.9, 0.1, 0.2)]]}},
		"lock": {
			"B": {"hip": Vector3(0, 0.46, 0.05), "pel": [Vector3(-0.15, 0.94, 0.30), Vector3(0.98, 0.15, 0)], "che": [Vector3(-0.45, 0.85, 0.28), Vector3(0.88, 0.48, 0.05)], "head": Vector3(0.62, 0.78, 0),
				"arm": [[Vector3(1.30, 0.17, -1.35), Vector3(0.4, 0.2, -1), 0.9], [["F.kn1", Vector3(0.05, 0.20, 0.05)], Vector3(-0.1, 0, 1), 0.5]],
				"leg": [[["F.che", Vector3(0.42, -0.78, -0.72)], Vector3(0.1, 0.8, -0.6), Vector3(-0.35, 0.60, 0.72)], [["F.pel", Vector3(0.50, 0.25, 0.42)], Vector3(0.1, 1, 0.7), Vector3(-0.4, 0.9, 0.2)]]},
			"T": {"hip": Vector3(-1.32, 0.42, 0.12), "pel": [Vector3(0.10, 0.96, -0.26), Vector3(-0.99, 0.10, 0)], "che": [Vector3(0.38, 0.88, -0.28), Vector3(-0.92, 0.40, 0)], "head": Vector3(-0.70, 0.72, 0),
				"arm": [[["F.an0", Vector3(0.20, -0.02, 0.22)], Vector3(0.2, -0.3, 1), 0.2], [["F.an0", Vector3(0.24, -0.16, 0.05)], Vector3(0.2, -0.5, -1), 0.15]],
				"leg": [[Vector3(0.10, 0.90, -0.75), Vector3(0.3, 0.6, 1), Vector3(0.4, 0.5, -0.7)], [Vector3(0.42, 0.92, 0.10), Vector3(0.1, 1, -0.7), Vector3(0.4, 0.2, 0.8)]]}},
		"pull": {"T": {"che": 0.16, "hip": Vector3(0, 0.10, 0), "arm0": Vector3(0, 0.08, 0.10)}, "B": {"che": -0.10, "hip": Vector3(0, 0.05, 0.10)}},
		"tap": [1, ["F.kn1", Vector3(0.05, 0.20, 0.05)], Vector3(-0.1, 0, 1)]},
	"knee_t": {
		"lock": {
			"B": {"hip": Vector3(0, 0.46, 0.05), "pel": [Vector3(-0.10, 0.85, 0.50), Vector3(0.99, 0.10, 0)], "che": [Vector3(-0.40, 0.80, 0.42), Vector3(0.90, 0.42, 0.05)], "head": Vector3(0.65, 0.75, 0),
				"arm": [[Vector3(1.30, 0.17, -1.35), Vector3(0.4, 0.2, -1), 0.9], [["F.kn1", Vector3(0.05, 0.20, 0.05)], Vector3(-0.1, 0, 1), 0.5]],
				"leg": [[["F.che", Vector3(0.40, 0.02, 0.05)], Vector3(0.05, -1, -0.2), Vector3(-0.30, 0.95, 0)], [["F.pel", Vector3(-0.10, 0.50, 0.45)], Vector3(0.1, 1, 0.7), Vector3(-0.6, 0.7, 0)]]},
			"T": {"hip": Vector3(-1.35, 0.55, 0.20), "pel": [Vector3(0.05, 0.42, -0.90), Vector3(-0.99, 0.02, -0.05)], "che": [Vector3(0.12, 0.45, -0.88), Vector3(-0.97, 0.22, -0.02)], "head": Vector3(-0.85, 0.50, 0),
				"arm": [[["F.an0", Vector3(0.08, 0.14, 0.02)], Vector3(0.2, 0.9, 0.4), 0.2], [["F.an0", Vector3(0.16, -0.12, 0.04)], Vector3(0.3, -0.6, -0.6), 0.2]],
				"leg": [[Vector3(0.35, 0.95, -0.25), Vector3(0.2, 1, -0.5), Vector3(0.5, 0.2, 0.8)], [Vector3(0.20, 0.25, -1.10), Vector3(0.2, 0.2, -1), Vector3(0.7, 0.3, 0.6)]]}},
		"pull": {"T": {"che": 0.24, "pel": 0.14, "hip": Vector3(0, 0.05, -0.12)}, "B": {"che": -0.10}},
		"tap": [1, ["F.kn0", Vector3(0.05, 0.20, 0.05)], Vector3(-0.1, 0, 1)]},
	"foot_t": {
		"lock": {
			"B": {"hip": Vector3(0, 0.46, 0), "pel": [Vector3(-0.20, 0.97, 0.05), Vector3(0.97, 0.20, 0)], "che": [Vector3(-0.50, 0.86, 0.05), Vector3(0.86, 0.50, 0)], "head": Vector3(0.60, 0.80, 0),
				"arm": [[Vector3(1.25, 0.17, -1.35), Vector3(0.4, 0.2, -1), 0.9], [["F.an0", Vector3(0.10, 0.10, 0.05)], Vector3(-0.1, 0.1, 1), 0.5]],
				"leg": [[["F.che", Vector3(0.30, -0.70, -0.85)], Vector3(0.05, 1, -0.2), Vector3(-0.72, 0.70, 0)], [["F.pel", Vector3(0.50, 0.55, 0.40)], Vector3(0.1, 1, 0.7), Vector3(-0.4, 0.9, 0.2)]]},
			"T": {"hip": Vector3(-1.62, 0.42, 0.18), "pel": [Vector3(0.10, 0.99, 0), Vector3(-0.99, 0.10, 0)], "che": [Vector3(0.18, 0.98, -0.08), Vector3(-0.98, 0.18, 0)], "head": Vector3(-0.90, 0.40, 0),
				"arm": [[["M.wr1", Vector3(0.02, 0.08, 0.12)], Vector3(0.3, -0.1, 1), 0.2], [["F.an0", Vector3(0.22, -0.02, 0.20)], Vector3(0.3, -0.7, -0.8), 0.15]],
				"leg": [[["F.pel", Vector3(0.45, 0.10, -0.25)], Vector3(0.1, 1, 0.6), Vector3(0.4, 0.9, 0)], [Vector3(-0.10, 0.85, -1.05), Vector3(0.1, 1, -0.7), Vector3(0.7, 0.4, 0.5)]]}},
		"pull": {"T": {"che": 0.30, "pel": 0.14, "hip": Vector3(0, 0.22, 0)}, "B": {"che": -0.12}},
		"tap": [1, ["F.an0", Vector3(0.0, 0.18, 0.10)], Vector3(-0.1, 0.1, 1)]},
	"norte_sul": {
		"lock": {
			"B": {"hip": Vector3(0, 0.43, 0), "pel": [Vector3(0.05, 0.99, 0), Vector3(1, -0.05, 0)], "che": [Vector3(-0.05, 0.99, 0), Vector3(1, 0.05, 0)], "head": Vector3(0.96, 0.22, -0.05), "look": Vector3(-0.15, 0.98, -0.10),
				"arm": [[["F.pel", Vector3(-0.15, 0.95, 0.62)], Vector3(-0.2, 0.3, -1), 0.5], [["F.che", Vector3(-0.30, -0.95, -0.45)], Vector3(-0.2, 0.4, 1), 0.5]],
				"leg": [[Vector3(-1.35, 0.15, -0.55), Vector3(-0.3, 1, -0.2), Vector3(-1, -0.1, -0.1)], [Vector3(-1.65, 0.15, 0.55), Vector3(-0.3, 1, 0.2), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(4.15, 1.10, 0.35), "pel": [Vector3(-0.10, -0.99, 0), Vector3(-0.99, 0.10, 0)], "che": [Vector3(0, -0.99, 0.08), Vector3(-0.99, 0, -0.05)], "head": Vector3(-0.90, -0.10, 0.40), "look": Vector3(-0.30, -0.90, 0.30),
				"arm": [[Vector3(2.35, 0.30, 0.72), Vector3(-0.6, -0.4, -1), 0.15], [["M.wr0", Vector3(0.10, 0.02, 0.14)], Vector3(0.2, -0.2, 1), 0.2]],
				"leg": [[Vector3(6.55, 0.15, -0.95), Vector3(-0.2, -0.7, -0.8), Vector3(0.7, -0.6, 0)], [Vector3(6.90, 0.15, 1.10), Vector3(0.1, -1, 0.3), Vector3(0.6, -0.8, 0)]]}},
		"pull": {"T": {"hip": Vector3(0.12, -0.14, 0), "che": -0.05}, "B": {"hip": Vector3(0, 0.18, 0)}},
		"tap": [0, ["F.pel", Vector3(-0.15, 0.95, 0.62)], Vector3(-0.2, 0.3, -1)]},
	"neck_crank_l": {
		"lock": {
			"B": {"hip": Vector3(0, 0.43, 0), "pel": [Vector3(0.05, 0.98, -0.15), Vector3(1, -0.03, 0)], "che": [Vector3(-0.28, 0.95, -0.10), Vector3(0.95, 0.28, 0)], "head": Vector3(0.35, 0.92, 0.10), "look": Vector3(-0.95, 0.20, 0.10),
				"arm": [[["F.pel", Vector3(0.30, 0.45, 0.30)], Vector3(-0.3, 0.3, -1), 0.6], [["F.wr0", Vector3(-0.10, 0.02, 0.10)], Vector3(-0.2, 0.2, 1), 0.3]],
				"leg": [[Vector3(-1.45, 0.15, -0.45), Vector3(-0.3, 1, -0.2), Vector3(-1, -0.1, -0.1)], [Vector3(-1.75, 0.15, 0.55), Vector3(-0.3, 1, 0.25), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(2.10, 0.62, -1.75), "pel": [Vector3(-0.30, -0.35, 0.89), Vector3(0.10, 0.92, 0.38)], "che": [Vector3(-0.25, -0.55, 0.80), Vector3(0.18, 0.80, 0.57)], "head": Vector3(0.10, 0.95, 0.30),
				"arm": [[["F.head", Vector3(-0.42, 0.05, 0.05)], Vector3(-0.8, -0.3, 0.6), 0.3], [["F.head", Vector3(-0.46, 0.15, 0.12)], Vector3(1, -0.2, 0.5), 0.3]],
				"leg": [[Vector3(0.75, 0.15, -0.95), Vector3(-0.4, 0.9, 0.3), Vector3(-0.7, 0, 0.7)], [Vector3(2.60, 0.18, -3.75), Vector3(1, 0.2, -0.4), Vector3(0.3, -0.2, -0.9)]]}},
		"pull": {"T": {"che": 0.16}, "B": {"che": -0.14}},
		"tap": [1, ["F.che", Vector3(0.20, -0.40, 0.62)], Vector3(-0.2, 0.3, 1)]},
	"ezekiel_t": {
		"lock": {
			"B": {"hip": Vector3(0, 0.43, 0), "pel": [Vector3(0.05, 1, 0), Vector3(1, -0.05, 0)], "che": [Vector3(-0.05, 1, 0.05), Vector3(1, 0.05, 0)], "head": Vector3(0.95, 0.28, 0.05), "look": Vector3(-0.10, 0.98, 0.10),
				"arm": [[["F.el0", Vector3(-0.10, 0.12, 0)], Vector3(-0.2, 0.2, -1), 0.4], [["F.wr1", Vector3(-0.14, 0.05, 0.10)], Vector3(-0.2, 0.2, 1), 0.4]],
				"leg": [[Vector3(-1.35, 0.15, -0.55), Vector3(-0.3, 1, -0.2), Vector3(-1, -0.1, -0.1)], [Vector3(-1.75, 0.15, 0.50), Vector3(-0.3, 1, 0.2), Vector3(-1, -0.1, 0.1)]]},
			"T": {"hip": Vector3(0.20, 1.18, 0), "pel": [Vector3(0.30, -0.95, 0), Vector3(0.95, 0.30, 0)], "che": [Vector3(0.10, -0.99, 0), Vector3(0.99, 0.10, 0)], "head": Vector3(0.85, 0.30, -0.45), "look": Vector3(0.35, -0.85, 0.30),
				"arm": [[["F.head", Vector3(-0.42, -0.10, 0.45)], Vector3(0.6, -0.5, 1), 0.3], [["F.head", Vector3(0.32, -0.48, 0.05)], Vector3(0.5, 0.3, -1), 0.0]],
				"leg": [[Vector3(-0.75, 0.15, 1.00), Vector3(1, -0.4, 0.7), Vector3(-1, -0.2, -0.3)], [Vector3(-0.75, 0.15, -1.00), Vector3(1, -0.4, -0.7), Vector3(-1, -0.2, 0.3)]]}},
		"pull": {"T": {"hip": Vector3(0.05, -0.05, 0), "che": -0.10}, "B": {"hip": Vector3(0, 0.22, 0)}},
		"tap": [1, ["F.che", Vector3(-0.42, -0.90, 0.15)], Vector3(-0.2, 0.5, 1)]},
	"ezekiel_b": {
		"lock": {
			"B": {"hip": Vector3(0, 0.50, 0), "pel": [Vector3(0.15, 0.98, 0), Vector3(0.98, -0.12, 0)], "che": [Vector3(-0.32, 0.94, 0), Vector3(0.94, 0.32, 0)], "head": Vector3(0.78, 0.62, 0),
				"arm": [[["F.head", Vector3(-0.44, -0.12, 0.10)], Vector3(0.3, 0.1, -1), 0.3], [["F.head", Vector3(0.34, -0.42, -0.05)], Vector3(0.4, -0.2, 1), 0.0]],
				"leg": [[["F.pel", Vector3(-0.62, 0.42, 0.10)], Vector3(-0.5, 0.5, -1), Vector3(-0.35, 0.25, 1)], [["F.pel", Vector3(-0.66, 0.12, -0.12)], Vector3(-0.5, 0.5, 1), Vector3(-0.35, 0.25, -1)]]},
			"T": {"hip": Vector3(-1.45, 1.15, 0), "pel": [Vector3(0.38, -0.92, 0), Vector3(0.92, 0.38, 0)], "che": [Vector3(0.14, -0.99, 0), Vector3(0.99, 0.14, 0)], "head": Vector3(0.92, 0.35, 0.10), "look": Vector3(0.60, -0.80, 0),
				"arm": [[Vector3(1.35, 0.17, 1.30), Vector3(-0.5, 0.3, 1), 0.9], [["F.wr1", Vector3(-0.12, 0.0, -0.10)], Vector3(-0.4, 0.1, -1), 0.4]],
				"leg": [[Vector3(-2.55, 0.15, 0.75), Vector3(1, -0.3, 0.45), Vector3(-1, -0.2, 0)], [Vector3(-2.55, 0.15, -0.75), Vector3(1, -0.3, -0.45), Vector3(-1, -0.2, 0)]]}},
		"pull": {"B": {"che": -0.12}, "T": {"che": -0.05}},
		"tap": [0, Vector3(1.35, 0.17, 1.30), Vector3(-0.5, 0.3, 1)]},
	"heel_b": {"turn": "heel_t", "x": -1.25},
	"knee_b": {"turn": "knee_t", "x": -1.35},
	"foot_b": {"turn": "foot_t", "x": -1.55},
}

static var _made := {}


## A ficha da cena `key`, com a variação da posição `g` quando ela existe.
static func sheet(key: String, g: String) -> Dictionary:
	var id := key + ":" + g
	if _made.has(id):
		return _made[id]
	var raw: Dictionary = V.get(key, {})
	var out := raw
	if raw.has("turn"):
		out = _turned(V[raw.turn], float(raw.x))
	elif raw.has(g):
		out = raw.duplicate(true)
		for who: String in raw[g]:
			(out.lock[who] as Dictionary).merge(raw[g][who], true)
	_made[id] = out
	return out


## Troca quem ataca: gira a ficha meia volta em torno da vertical e anda `x`.
static func _turned(from: Dictionary, x: float) -> Dictionary:
	var out := {}
	for stage: String in ["pre", "lock"]:
		if from.has(stage):
			out[stage] = {"T": _spun(from[stage].B, x), "B": _spun(from[stage].T, x)}
	var pull := {}
	for who: String in from.pull:
		var part := {}
		for what: String in from.pull[who]:
			var v: Variant = from.pull[who][what]
			part[what] = _half(v) if v is Vector3 else v
		pull["B" if who == "T" else "T"] = part
	out.pull = pull
	var tap: Array = from.tap
	out.tap = [tap[0], _spot(tap[1], x), _half(tap[2])]
	return out


static func _half(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, -v.z)


static func _spot(at: Variant, x: float) -> Variant:
	if at is Vector3:
		return _half(at) + Vector3(x, 0, 0)
	return [at[0], at[1] if String(at[0]).substr(2) in ["che", "pel", "head"] else _half(at[1])]


static func _spun(body: Dictionary, x: float) -> Dictionary:
	var out := {"hip": _half(body.hip) + Vector3(x, 0, 0), "pel": [_half(body.pel[0]), _half(body.pel[1])], "che": [_half(body.che[0]), _half(body.che[1])], "head": _half(body.head)}
	if body.has("look"):
		out.look = _half(body.look)
	for limb: String in ["arm", "leg"]:
		var set_of := []
		for ask: Array in body[limb]:
			set_of.append([_spot(ask[0], x), _half(ask[1]), ask[2] if limb == "arm" else _half(ask[2])])
		out[limb] = set_of
	return out
