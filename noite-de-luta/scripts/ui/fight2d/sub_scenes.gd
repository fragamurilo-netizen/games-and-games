class_name SubScenes
extends RefCounted
## Cenas de finalização da luta 2D. Cada finalização é a cena inteira dos dois corpos (quem aperta,
## quem está preso, onde cada um fica e quem passa por cima de quem no desenho), não um ajuste de
## braço em cima da posição de chão.
##
## Referencial: B é quem está por baixo na posição do motor, T quem está por cima. O eixo aponta
## para onde vão as pernas de B deitado; "px" é a distância em U ao quadril de B e "f" para onde o
## lutador olha (1 = a favor do eixo). Cada papel tem quadros [instante, pose]; cada quadro herda o
## anterior, e o primeiro herda a posição de chão. Corpo deitado de costas (rot 90): ângulo 0 aponta
## para os pés, 90 para cima, 180 para trás da cabeça. Sentado ou ajoelhado (rot 0): 0 para baixo,
## 90 para a frente, 180 para cima.
##
## "att": quem ataca (T ou B). "sq": o que soma no aperto (A = quem ataca, D = quem defende).
## "tap": quem está preso bate: [braço, em quem ("T", "B" ou "mat" = lona), junta, dx, dy]. "grab":
## as pegadas (ver apply_grabs). "draw": a ordem do desenho, [papel, camada] (camadas do Rig2D.draw).
## "mirror": a mesma cena com os papéis trocados (quem ataca está por baixo) ganha esse nome.

const SCENES := {
	# --- Posições de base: a pose parada de cada posição de chão, com as pegadas. ---
	# Guarda fechada: quem está por cima senta nos calcanhares, braços esticados na cintura do outro
	# para manter a postura; o de baixo segura os punhos e fecha as pernas nas costas dele.
	"base_guarda": {"g": "guarda", "att": "T",
		"T": [[0.0, {"px": 1.85, "torso": 32.0, "head": 4.0, "nl_h": 58.0, "nl_k": 146.0, "fl_h": 50.0, "fl_k": 138.0, "na_s": 30.0, "na_e": 20.0, "fa_s": 20.0, "fa_e": 20.0}]],
		"B": [[0.0, {"head": 34.0, "na_s": 60.0, "na_e": 80.0, "fa_s": 70.0, "fa_e": 70.0}]],
		"grab": [["T", "na", "B", "belly", 0.25, 0.05, -1.0, 0.0], ["T", "fa", "B", "belly", -0.3, 0.05, -1.0, 0.0],
			["B", "na", "T", "na_wr", 0.1, 0.2, -1.0, 0.0], ["B", "fa", "T", "fa_el", 0.0, 0.1, -1.0, 0.0],
			["B", "nl", "T", "hip", 0.45, 0.5, 1.0, 0.0], ["B", "fl", "T", "hip", 0.7, 0.8, 1.0, 0.0]],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
	# Meia-guarda: peito com peito, antebraço cruzado no rosto; o de baixo prende uma perna entre as
	# suas e busca a esgrima por baixo do braço.
	"base_meia": {"g": "meia", "att": "T", "on": ["T", "k"], "lean": ["T"],
		"T": [[0.0, {"px": 0.75, "torso": 85.0, "head": 14.0, "zz": 0.3, "nl_h": -56.0, "nl_k": 26.0, "fl_h": -62.0, "fl_k": 40.0}]],
		"B": [[0.0, {"nl_h": 58.0, "nl_k": 100.0, "fl_h": 40.0, "fl_k": 70.0}]],
		"grab": [["T", "na", "B", "nape", -0.35, -0.1, -1.0, 0.0], ["T", "fa", "mat", "sh", -0.5, 0.0, -1.0, 0.0],
			["B", "na", "T", "back", 0.1, 0.1, -1.0, 0.0], ["B", "fa", "T", "chin", 0.1, -0.1, -1.0, 0.0],
			["B", "nl", "T", "nl_kn", 0.35, 0.42, 1.0, 0.0], ["B", "fl", "T", "nl_kn", -0.1, -0.1, 1.0, 0.0]],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
	# Cem quilos: sentado de lado junto às costelas, peso no peito, um braço laça a cabeça e o outro
	# prende o braço de perto; pernas abertas para não ser virado.
	"base_lateral": {"g": "lateral", "att": "T", "lean": ["T"],
		"T": [[0.0, {"px": -0.75, "sit": 1.0, "torso": 62.0, "head": 14.0, "zz": 0.6, "nl_h": 112.0, "nl_k": 64.0, "fl_h": -74.0, "fl_k": 12.0}]],
		"B": [[0.0, {"nl_h": 52.0, "nl_k": 100.0, "fl_h": 36.0, "fl_k": 80.0, "na_s": 100.0, "na_e": 40.0}]],
		"grab": [["T", "na", "B", "crown", -0.2, -0.2, -1.0, 0.0], ["T", "fa", "B", "hip", 0.1, 0.35, -1.0, 0.0],
			["B", "na", "T", "back", 0.0, 0.0, -1.0, 0.0], ["B", "fa", "T", "chin", 0.0, -0.2, -1.0, 0.0]],
		"draw": [["B", 1], ["T", 0], ["B", 3]]},
	# Montada: sentado na barriga, joelhos apertando as costelas, mãos pesando no peito; o de baixo
	# empurra o quadril de quem está em cima e planta os pés para fazer a ponte.
	"base_montada": {"g": "montada", "att": "T", "on": ["T", "k"], "lean": ["T"],
		"T": [[0.0, {"y": 0.0, "torso": 24.0, "head": 10.0}]],
		"B": [[0.0, {"nl_h": 50.0, "nl_k": 100.0, "fl_h": 38.0, "fl_k": 88.0}]],
		"grab": [["T", "na", "B", "chest", 0.1, 0.05, -1.0, 0.0], ["T", "fa", "B", "chest", -0.35, 0.05, -1.0, 0.0],
			["B", "na", "T", "hip", -0.15, 0.45, -1.0, 0.0], ["B", "fa", "T", "belly", 0.0, 0.0, -1.0, 0.0]],
		"draw": [["B", 1], ["T", 0], ["B", 3]]},
	# Costas: cinto de segurança (um braço por cima do ombro, outro por baixo da axila, mãos fechadas
	# no peito) e os dois ganchos por dentro das coxas; o da frente briga com as mãos.
	"base_costas": {"g": "costas", "att": "T",
		"T": [[0.0, {}]],
		"B": [[0.0, {}]],
		"grab": [["T", "na", "B", "chest", 0.15, 0.1, -1.0, 0.0], ["T", "fa", "B", "chest", 0.1, -0.25, -1.0, 0.0],
			["T", "nl", "B", "nl_kn", -0.55, 0.3, 1.0, 0.0], ["T", "fl", "B", "fl_kn", -0.7, 0.35, 1.0, 0.0],
			["B", "na", "T", "na_wr", -0.05, 0.05, -1.0, 0.0], ["B", "fa", "T", "na_wr", 0.1, -0.15, -1.0, 0.0]],
		"draw": [["T", 5], ["B", 1], ["T", 2], ["B", 3]]},
	# Mata-leão: os dois caem para trás, antebraço por baixo do queixo, ganchos por dentro das coxas.
	"mata_leao": {"g": "costas", "att": "T", "on": ["B"],
		"T": [[0.3, {"px": -1.45, "sit": 1.0, "rot": 46.0, "torso": 0.0, "head": 24.0, "na_s": 74.0, "na_e": 130.0, "fa_s": 62.0, "fa_e": 118.0,
				"nl_h": 62.0, "nl_k": 48.0, "fl_h": 72.0, "fl_k": 30.0}],
			[0.55, {"px": -1.3, "rot": 86.0, "head": 34.0, "nl_h": 40.0, "nl_k": 70.0, "fl_h": 52.0, "fl_k": 60.0}]],
		"B": [[0.3, {"px": -0.4, "sit": 1.0, "rot": 40.0, "torso": 0.0, "head": -8.0, "na_s": 28.0, "na_e": 132.0, "fa_s": 20.0, "fa_e": 135.0,
				"nl_h": 52.0, "nl_k": 60.0, "fl_h": 40.0, "fl_k": 40.0}],
			[0.55, {"px": -0.85, "rot": 82.0, "head": -14.0, "nl_h": 48.0, "nl_k": 100.0, "fl_h": 34.0, "fl_k": 80.0}]],
		"grab": [["T", "na", "B", "nape", -0.25, -0.1, -1.0, 0.12], ["T", "fa", "B", "crown", -0.25, -0.25, 1.0, 0.2],
			["T", "nl", "B", "nl_kn", -0.6, 0.25, 1.0, 0.0], ["T", "fl", "B", "fl_kn", -0.75, 0.3, 1.0, 0.0],
			["B", "na", "T", "na_el", -0.35, 0.25, -1.0, 0.2], ["B", "fa", "T", "na_el", -0.55, 0.15, -1.0, 0.25]],
		"sq": {"A": {"rot": 3.0}, "D": {"head": -5.0}},
		"tap": ["fa", "T", "nl_kn", -0.3, 0.25],
		"draw": [["T", 5], ["B", 0], ["T", 2]]},
	# Torção de pescoço pelas costas: a mão no queixo puxa a cabeça para trás e para o lado.
	"neck_crank_c": {"g": "costas", "att": "T", "on": ["B"],
		"T": [[0.3, {"px": -1.45, "sit": 1.0, "rot": 44.0, "torso": 0.0, "head": 10.0, "na_s": 74.0, "na_e": 130.0, "fa_s": 62.0, "fa_e": 118.0,
				"nl_h": 62.0, "nl_k": 48.0, "fl_h": 72.0, "fl_k": 30.0}],
			[0.55, {"px": -1.3, "rot": 86.0, "head": 30.0, "nl_h": 40.0, "nl_k": 70.0, "fl_h": 52.0, "fl_k": 60.0}]],
		"B": [[0.3, {"px": -0.4, "sit": 1.0, "rot": 38.0, "torso": -6.0, "head": -30.0, "na_s": 28.0, "na_e": 132.0, "fa_s": 20.0, "fa_e": 135.0,
				"nl_h": 56.0, "nl_k": 60.0, "fl_h": 44.0, "fl_k": 40.0}],
			[0.55, {"px": -0.85, "rot": 82.0, "torso": -8.0, "head": -46.0, "nl_h": 48.0, "nl_k": 100.0, "fl_h": 34.0, "fl_k": 80.0}]],
		"grab": [["T", "na", "B", "chin", 0.15, 0.1, 1.0, 0.12], ["T", "fa", "B", "crown", 0.1, 0.0, 1.0, 0.2],
			["T", "nl", "B", "nl_kn", -0.6, 0.25, 1.0, 0.0], ["T", "fl", "B", "fl_kn", -0.75, 0.3, 1.0, 0.0],
			["B", "na", "T", "na_wr", -0.1, -0.1, -1.0, 0.25], ["B", "fa", "T", "na_el", 0.0, 0.0, -1.0, 0.25]],
		"sq": {"A": {"rot": 3.0}, "D": {"head": -8.0}},
		"tap": ["fa", "T", "nl_kn", -0.3, 0.25],
		"draw": [["T", 5], ["B", 0], ["T", 2]]},
	# Torção de pescoço dos cem quilos: as duas mãos atrás da cabeça puxam o queixo para o peito.
	"neck_crank_l": {"g": "lateral", "att": "T",
		"T": [[0.25, {"px": 0.5, "torso": 56.0, "head": 14.0}], [0.55, {"torso": 46.0}]],
		"B": [[0.25, {"rot": 80.0, "head": 50.0, "na_s": 70.0, "na_e": 40.0, "fa_s": 60.0, "fa_e": 60.0, "nl_h": 55.0, "nl_k": 100.0, "fl_h": 30.0, "fl_k": 60.0}],
			[0.55, {"rot": 72.0, "head": 70.0}]],
		"grab": [["T", "na", "B", "crown", -0.1, -0.15, 1.0, 0.15], ["T", "fa", "B", "nape", -0.1, 0.0, 1.0, 0.15],
			["B", "na", "T", "belly", 0.0, 0.0, 1.0, 0.25]],
		"sq": {"A": {"torso": -5.0}, "D": {"head": 8.0}},
		"tap": ["fa", "T", "back", 0.0, 0.1],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
	# Twister: deitado atrás, prende uma perna com as dele e torce o tronco puxando a cabeça.
	"twister": {"g": "costas", "att": "T", "on": ["B"],
		"T": [[0.3, {"px": -1.4, "sit": 1.0, "rot": 50.0, "torso": 0.0, "head": 12.0, "nl_h": 40.0, "nl_k": 80.0, "fl_h": 50.0, "fl_k": 95.0}],
			[0.55, {"px": -1.2, "rot": 86.0, "head": 26.0, "nl_h": 30.0, "fl_h": 40.0}]],
		"B": [[0.3, {"px": -0.3, "sit": 1.0, "rot": 46.0, "torso": -12.0, "head": -30.0, "na_s": 150.0, "na_e": 50.0, "fa_s": 30.0, "fa_e": 100.0,
				"nl_h": 30.0, "nl_k": 120.0, "fl_h": 64.0, "fl_k": 40.0}],
			[0.55, {"px": -0.6, "rot": 78.0, "torso": -24.0, "head": -44.0, "nl_h": 18.0, "nl_k": 130.0, "fl_h": 50.0, "fl_k": 96.0}]],
		"grab": [["T", "na", "B", "crown", 0.1, 0.0, 1.0, 0.15], ["T", "fa", "B", "chin", 0.1, 0.1, 1.0, 0.15],
			["T", "nl", "B", "nl_kn", 0.1, -0.1, 1.0, 0.2], ["T", "fl", "B", "nl_an", -0.2, 0.2, 1.0, 0.2], ["B", "fa", "T", "na_wr", 0.0, 0.0, -1.0, 0.3]],
		"sq": {"A": {"rot": 3.0}, "D": {"torso": -5.0}},
		"tap": ["fa", "mat", "hip", 0.9, 0.0],
		"draw": [["T", 5], ["B", 0], ["T", 2]]},
	# Chave de braço por cima: gira, senta no ombro e deita para trás com o braço esticado entre as pernas.
	"armbar_t": {"g": "montada", "att": "T", "on": ["T", "k"],
		"T": [[0.14, {"px": -1.9, "sit": 1.0, "rot": 0.0, "torso": 8.0, "head": 10.0, "na_s": 40.0, "na_e": 100.0, "fa_s": 50.0, "fa_e": 90.0,
				"nl_h": 80.0, "nl_k": 150.0, "fl_h": 70.0, "fl_k": 140.0, "zz": 0.0}],
			[0.18, {"f": 1.0, "px": -3.9, "y": 0.0, "rot": 14.0, "torso": 0.0, "head": 8.0, "na_s": 62.0, "na_e": 60.0, "fa_s": 72.0, "fa_e": 50.0,
				"nl_h": 112.0, "nl_k": 70.0, "fl_h": 100.0, "fl_k": 90.0}],
			[0.5, {"rot": 60.0, "nl_h": 60.0, "nl_k": 84.0, "fl_h": 54.0, "head": 18.0}],
			[0.72, {"rot": 88.0, "nl_h": 44.0, "fl_h": 36.0, "head": 26.0}]],
		"B": [[0.14, {"na_s": 120.0, "na_e": 30.0}],
			[0.3, {"rot": 88.0, "head": 16.0, "na_s": 150.0, "na_e": 14.0, "fa_s": 120.0, "fa_e": 80.0, "nl_h": 50.0, "nl_k": 95.0, "fl_h": 35.0, "fl_k": 80.0}],
			[0.6, {"rot": 86.0, "nl_h": 62.0, "fl_h": 30.0, "fl_k": 60.0}]],
		"grab": [["B", "na", "T", "chest", 0.0, 0.0, 1.0, 0.2], ["T", "na", "B", "na_wr", 0.0, 0.0, -1.0, 0.03], ["T", "fa", "B", "na_wr", 0.3, -0.1, -1.0, 0.03],
			["T", "nl", "B", "chest", 0.55, 0.25, 1.0, 0.22], ["T", "fl", "B", "chin", 0.25, 0.3, 1.0, 0.22],
			["B", "fa", "T", "nl_kn", -0.3, 0.2, 1.0, 0.3]],
		"sq": {"A": {"rot": 4.0}, "D": {"nl_h": 8.0}},
		"tap": ["fa", "T", "nl_kn", 0.2, 0.05],
		"draw": [["B", 1], ["T", 5], ["B", 3], ["T", 2]]},
	# Chave de braço da guarda: quadril sobe, uma perna passa por cima do rosto, o braço estica no peito.
	"armbar_b": {"g": "guarda", "att": "B",
		"B": [[0.25, {"rot": 100.0, "head": 24.0, "nl_h": 78.0, "nl_k": 85.0, "fl_h": 62.0, "fl_k": 70.0}], [0.55, {"rot": 108.0}]],
		"T": [[0.25, {"px": 1.7, "torso": 66.0, "head": 16.0, "nl_h": 40.0, "nl_k": 130.0, "fl_h": 25.0, "fl_k": 115.0, "fa_s": 20.0, "fa_e": 30.0}],
			[0.55, {"torso": 74.0}]],
		"grab": [["B", "nl", "T", "chin", -0.35, -0.2, 1.0, 0.15], ["B", "fl", "T", "back", 0.3, 0.3, 1.0, 0.15],
			["T", "na", "B", "chest", -0.2, 0.1, 1.0, 0.15], ["B", "na", "T", "na_wr", 0.0, 0.0, 1.0, 0.25], ["B", "fa", "T", "na_wr", 0.25, 0.1, 1.0, 0.25],
			["T", "fa", "B", "belly", 0.4, 0.1, 1.0, 0.3]],
		"sq": {"A": {"rot": 4.0}, "D": {"torso": 3.0}},
		"tap": ["fa", "mat", "sh", -0.2, 0.0],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
	# Triângulo da guarda: quadril alto, as pernas fecham atrás do pescoço com um braço dentro.
	"triangulo_b": {"g": "guarda", "att": "B",
		"B": [[0.25, {"rot": 104.0, "head": 30.0, "nl_h": 70.0, "nl_k": 100.0, "fl_h": 80.0, "fl_k": 150.0, "na_s": 70.0, "na_e": 80.0, "fa_s": 80.0, "fa_e": 70.0}],
			[0.55, {"rot": 112.0}]],
		"T": [[0.25, {"px": 2.5, "torso": 100.0, "head": 30.0, "nl_h": 40.0, "nl_k": 130.0, "fl_h": 22.0, "fl_k": 112.0, "na_s": 100.0, "na_e": 10.0, "fa_s": 10.0, "fa_e": 20.0}]],
		"grab": [["B", "nl", "T", "nape", 0.5, 0.25, 1.0, 0.15], ["B", "fl", "T", "nape", 0.9, 0.5, 1.0, 0.2],
			["B", "na", "T", "crown", 0.1, 0.1, 1.0, 0.25], ["B", "fa", "T", "crown", 0.3, 0.0, 1.0, 0.25],
			["T", "na", "B", "chest", -0.5, 0.2, 1.0, 0.2], ["T", "fa", "B", "belly", 0.3, 0.1, 1.0, 0.2]],
		"sq": {"A": {"rot": 4.0}, "D": {"torso": 4.0}},
		"tap": ["fa", "mat", "sh", 0.1, 0.0],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
	# Triângulo montado: senta alto no peito, as pernas fecham na cabeça e as mãos puxam a nuca.
	"triangulo_t": {"g": "montada", "att": "T", "on": ["T", "k"],
		"T": [[0.25, {"px": -1.7, "sit": 1.0, "y": 0.0, "torso": -4.0, "head": 20.0, "nl_h": 62.0, "nl_k": 150.0, "fl_h": 56.0, "fl_k": 146.0}],
			[0.55, {"torso": -14.0}]],
		"B": [[0.25, {"head": 60.0, "na_s": 150.0, "na_e": 40.0, "fa_s": 70.0, "fa_e": 60.0, "nl_h": 60.0, "nl_k": 100.0, "fl_h": 30.0, "fl_k": 70.0}]],
		"grab": [["T", "na", "B", "crown", -0.1, -0.1, 1.0, 0.2], ["T", "fa", "B", "nape", -0.1, 0.0, 1.0, 0.2],
			["B", "fa", "T", "belly", 0.0, 0.0, 1.0, 0.25]],
		"sq": {"A": {"torso": -4.0}, "D": {"head": 6.0}},
		"tap": ["fa", "T", "nl_kn", 0.3, 0.2],
		"draw": [["B", 1], ["T", 5], ["B", 3], ["T", 2]]},
	# Guilhotina da guarda: cabeça por baixo da axila, braço fechado no pescoço, guarda fechada e arqueia.
	"guilhotina_b": {"g": "guarda", "att": "B", "lean": ["T"],
		"B": [[0.25, {"rot": 70.0, "torso": 0.0, "head": 28.0, "nl_h": 52.0, "nl_k": 55.0, "fl_h": 44.0, "fl_k": 48.0}],
			[0.55, {"rot": 86.0, "head": 34.0}]],
		"T": [[0.25, {"px": 1.25, "torso": 84.0, "head": 30.0, "na_s": 20.0, "na_e": 30.0, "fa_s": 30.0, "fa_e": 40.0, "nl_h": 62.0, "nl_k": 150.0, "fl_h": 50.0, "fl_k": 140.0}],
			[0.55, {"torso": 96.0}]],
		"grab": [["B", "na", "T", "chin", 0.0, -0.1, 1.0, 0.15], ["B", "fa", "T", "chin", -0.2, 0.0, 1.0, 0.2],
			["B", "nl", "T", "hip", 0.2, 0.55, 1.0, 0.1], ["B", "fl", "T", "hip", 0.45, 0.6, 1.0, 0.1],
			["T", "na", "B", "belly", 0.2, 0.2, 1.0, 0.25], ["T", "fa", "mat", "sh", 0.5, 0.0, 1.0, 0.2]],
		"sq": {"A": {"rot": 3.0}, "D": {"torso": 3.0}},
		"tap": ["na", "B", "belly", 0.3, 0.25],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
	# Guilhotina por cima: ele senta para buscar a perna, o pescoço fica debaixo da axila e o peso vai para trás.
	"guilhotina_t": {"g": "meia", "att": "T",
		"T": [[0.25, {"px": 2.5, "torso": 40.0, "head": 12.0, "nl_h": 12.0, "nl_k": 100.0, "fl_h": -18.0, "fl_k": 80.0, "zz": 0.0}], [0.55, {"torso": 30.0, "px": 2.6}]],
		"B": [[0.25, {"sit": 1.0, "rot": -4.0, "torso": 34.0, "head": 44.0, "nl_h": 104.0, "nl_k": 30.0, "fl_h": 124.0, "fl_k": 70.0}], [0.55, {"torso": 28.0, "head": 54.0}]],
		"grab": [["T", "na", "B", "chin", 0.1, -0.25, -1.0, 0.15], ["T", "fa", "T", "na_wr", 0.1, 0.1, 1.0, 0.2],
			["B", "na", "T", "hip", 0.3, 0.2, 1.0, 0.25], ["B", "fa", "T", "nl_kn", 0.2, 0.3, 1.0, 0.25]],
		"sq": {"A": {"torso": -5.0}, "D": {"head": 5.0}},
		"tap": ["na", "T", "hip", 0.3, 0.25],
		"draw": [["T", 5], ["B", 1], ["T", 2], ["B", 3]]},
	# Kimura por cima: braço dele dobrado em L com a mão para o quadril, alavanca levantando o cotovelo.
	"kimura_t": {"g": "lateral", "att": "T", "lean": ["T"],
		"T": [[0.25, {"torso": 66.0, "head": 16.0}], [0.55, {"torso": 58.0}]],
		"B": [[0.25, {"rot": 88.0, "head": 28.0, "fa_s": 30.0, "fa_e": 70.0, "nl_h": 58.0, "nl_k": 100.0, "fl_h": 30.0, "fl_k": 70.0}]],
		"grab": [["B", "na", "B", "belly", -0.1, 0.75, 1.0, 0.12], ["T", "na", "B", "na_wr", 0.0, 0.0, 1.0, 0.2], ["T", "fa", "B", "na_wr", -0.2, 0.1, 1.0, 0.2]],
		"sq": {"A": {"torso": -6.0}, "D": {"nl_h": 8.0}},
		"tap": ["fa", "mat", "hip", -0.7, 0.0],
		"draw": [["B", 1], ["T", 1], ["B", 3], ["T", 3]]},
	# Kimura da guarda: senta de lado, trava o braço dele em L e roda para trás das costas.
	"kimura_b": {"g": "guarda", "att": "B", "lean": ["T"],
		"B": [[0.25, {"rot": 64.0, "torso": 6.0, "head": 20.0, "nl_h": 50.0, "nl_k": 50.0, "fl_h": 40.0, "fl_k": 44.0}], [0.55, {"rot": 86.0, "torso": 0.0, "head": 30.0}]],
		"T": [[0.25, {"px": 1.3, "torso": 70.0, "head": 24.0, "fa_s": 46.0, "fa_e": 60.0, "nl_h": 45.0, "nl_k": 135.0, "fl_h": 30.0, "fl_k": 120.0}], [0.55, {"torso": 92.0}]],
		"grab": [["T", "na", "T", "back", 0.25, 0.4, -1.0, 0.15], ["B", "na", "T", "na_wr", 0.0, 0.0, 1.0, 0.22], ["B", "fa", "T", "na_el", 0.0, 0.1, 1.0, 0.22],
			["B", "nl", "T", "hip", 0.2, 0.55, 1.0, 0.1], ["B", "fl", "T", "hip", 0.45, 0.6, 1.0, 0.1]],
		"sq": {"A": {"rot": 3.0}, "D": {"torso": 4.0}},
		"tap": ["fa", "mat", "sh", -0.2, 0.0],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
	# Americana: braço dele dobrado em L com a mão na lona ao lado da cabeça, cotovelo arrastado para o quadril.
	"americana": {"g": "lateral", "att": "T", "lean": ["T"],
		"T": [[0.25, {"torso": 76.0, "head": 14.0}]],
		"B": [[0.25, {"rot": 88.0, "head": 12.0, "fa_s": 40.0, "fa_e": 70.0, "nl_h": 58.0, "nl_k": 100.0, "fl_h": 30.0, "fl_k": 70.0}]],
		"grab": [["B", "na", "B", "crown", -0.55, -0.1, -1.0, 0.12], ["T", "na", "B", "na_wr", 0.0, 0.0, 1.0, 0.2], ["T", "fa", "B", "na_el", 0.0, -0.1, 1.0, 0.2],
			["B", "fa", "T", "chin", 0.1, 0.0, 1.0, 0.25]],
		"sq": {"A": {"torso": 3.0}, "D": {"nl_h": 8.0}},
		"tap": ["fa", "T", "back", 0.0, 0.1],
		"draw": [["B", 1], ["T", 1], ["B", 3], ["T", 3]]},
	# Katagatame: o braço dele atravessado no próprio pescoço, cabeça na lona ao lado e o peso todo no ombro.
	"katagatame": {"g": "lateral", "att": "T", "lean": ["T"],
		"T": [[0.25, {"px": 0.3, "sit": 0.0, "y": 0.0, "torso": 88.0, "head": 4.0, "nl_h": -78.0, "nl_k": 6.0, "fl_h": -62.0, "fl_k": 30.0, "zz": 0.8}]],
		"B": [[0.25, {"rot": 90.0, "head": -6.0, "na_s": 168.0, "na_e": 36.0, "fa_s": 50.0, "fa_e": 60.0, "nl_h": 55.0, "nl_k": 100.0, "fl_h": 30.0, "fl_k": 70.0}]],
		"grab": [["T", "na", "B", "nape", -0.3, -0.1, 1.0, 0.15], ["T", "fa", "B", "crown", -0.3, -0.2, 1.0, 0.15], ["B", "fa", "T", "belly", 0.0, 0.0, 1.0, 0.25]],
		"sq": {"A": {"torso": 3.0}, "D": {"nl_h": 8.0}},
		"tap": ["fa", "T", "back", 0.0, 0.1],
		"draw": [["B", 0], ["T", 0]]},
	# D'arce no chão: ele de lado, o braço entra por baixo da axila e fecha no pescoço com o braço dele dentro.
	"darce": {"g": "meia", "att": "T", "lean": ["T"],
		"T": [[0.25, {"px": 1.0, "sit": 0.0, "torso": 84.0, "head": 6.0, "nl_h": -76.0, "nl_k": 8.0, "fl_h": -60.0, "fl_k": 34.0, "zz": 0.5}]],
		"B": [[0.25, {"rot": 86.0, "torso": 6.0, "head": 44.0, "na_s": 122.0, "na_e": 64.0, "fa_s": 50.0, "fa_e": 70.0, "nl_h": 60.0, "nl_k": 90.0, "fl_h": 40.0, "fl_k": 80.0}]],
		"grab": [["T", "na", "B", "nape", -0.3, -0.15, -1.0, 0.15], ["T", "fa", "T", "na_wr", -0.1, 0.1, 1.0, 0.2], ["B", "fa", "T", "hip", 0.0, 0.2, 1.0, 0.25]],
		"sq": {"A": {"torso": 4.0}, "D": {"head": 6.0}},
		"tap": ["fa", "T", "back", 0.0, 0.1],
		"draw": [["B", 0], ["T", 0]]},
	# Estrangulamento de frente depois do sprawl: ele de quatro, o peito em cima da nuca, braços fechados por baixo.
	"darce_s": {"g": "meia", "att": "T",
		"T": [[0.3, {"px": 3.3, "sit": 0.0, "torso": 52.0, "head": 16.0, "nl_h": -72.0, "nl_k": 6.0, "fl_h": -60.0, "fl_k": 18.0, "zz": 0.0}],
			[0.6, {"px": 3.0, "torso": 60.0}]],
		"B": [[0.3, {"px": -1.5, "sit": 0.0, "rot": 0.0, "torso": 84.0, "head": 34.0, "na_s": 30.0, "na_e": 40.0, "fa_s": 10.0, "fa_e": 20.0,
				"nl_h": 52.0, "nl_k": 142.0, "fl_h": 40.0, "fl_k": 130.0}]],
		"grab": [["T", "na", "B", "chin", -0.2, -0.25, -1.0, 0.2], ["T", "fa", "B", "chest", 0.2, -0.2, 1.0, 0.2]],
		"sq": {"A": {"torso": 5.0}, "D": {"head": 6.0}},
		"tap": ["na", "mat", "sh", 0.6, 0.0],
		"draw": [["B", 0], ["T", 0]]},
	# Anaconda: fecha por baixo do pescoço e da axila, cai de lado e anda com o quadril enrolando na cabeça dele.
	"anaconda": {"g": "meia", "att": "T",
		"T": [[0.3, {"px": 3.3, "sit": 0.0, "torso": 52.0, "head": 16.0, "nl_h": -72.0, "nl_k": 6.0, "fl_h": -60.0, "fl_k": 18.0, "zz": 0.0}],
			[0.62, {"px": 3.5, "sit": 1.0, "rot": -74.0, "torso": 0.0, "head": 20.0, "nl_h": -12.0, "nl_k": 30.0, "fl_h": -20.0, "fl_k": 8.0}]],
		"B": [[0.3, {"px": -1.5, "sit": 0.0, "rot": 0.0, "torso": 84.0, "head": 34.0, "na_s": 30.0, "na_e": 40.0, "fa_s": 10.0, "fa_e": 20.0,
				"nl_h": 52.0, "nl_k": 142.0, "fl_h": 40.0, "fl_k": 130.0}],
			[0.62, {"px": -1.6, "sit": 1.0, "rot": -88.0, "torso": 0.0, "head": 30.0, "na_s": 176.0, "na_e": 4.0, "fa_s": 168.0, "fa_e": 24.0, "nl_h": 0.0, "nl_k": 12.0, "fl_h": -6.0, "fl_k": 24.0}]],
		"grab": [["T", "na", "B", "chin", -0.2, -0.2, -1.0, 0.2], ["T", "fa", "B", "chest", 0.2, -0.15, 1.0, 0.2]],
		"sq": {"A": {"nl_h": 8.0}, "D": {"head": 6.0}},
		"tap": ["na", "mat", "sh", 0.6, 0.0],
		"draw": [["B", 0], ["T", 0]]},
	# Omoplata: a perna passa por cima do ombro, ele senta ao lado e o outro achata de bruços com o braço dobrado nas costas.
	"omoplata": {"g": "guarda", "att": "B",
		"B": [[0.16, {"rot": 100.0, "nl_h": 84.0, "nl_k": 100.0, "fl_h": 70.0, "fl_k": 60.0}],
			[0.2, {"f": -1.0, "px": 0.3, "sit": 1.0, "rot": 0.0, "torso": 20.0, "head": 10.0, "na_s": 60.0, "na_e": 30.0, "fa_s": 50.0, "fa_e": 40.0,
				"nl_h": 86.0, "nl_k": 96.0, "fl_h": 98.0, "fl_k": 40.0, "zz": 0.5}],
			[0.55, {"torso": 42.0, "head": 16.0}]],
		"T": [[0.16, {"torso": 60.0, "head": 20.0}],
			[0.4, {"px": 2.1, "sit": 1.0, "rot": -90.0, "torso": 0.0, "head": -24.0, "fa_s": 150.0, "fa_e": 40.0, "nl_h": 4.0, "nl_k": 12.0, "fl_h": -6.0, "fl_k": 30.0}]],
		"grab": [["T", "na", "B", "belly", 0.1, 0.3, 1.0, 0.24], ["B", "na", "T", "hip", 0.1, 0.5, 1.0, 0.3], ["B", "fa", "T", "back", 0.0, 0.2, 1.0, 0.3]],
		"sq": {"A": {"torso": 6.0}, "D": {"head": -6.0}},
		"tap": ["fa", "mat", "sh", -0.9, 0.0],
		"draw": [["T", 1], ["B", 5], ["T", 3], ["B", 2]]},
	# Chave de calcanhar: senta para trás com a perna dele presa entre as suas, calcanhar na dobra do braço, e torce.
	"heel_t": {"g": "meia", "att": "T", "mirror": "heel_b",
		"T": [[0.3, {"px": 1.35, "x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0, "torso": 0.0, "rot": 44.0, "head": 20.0,
				"na_s": 30.0, "na_e": 80.0, "fa_s": 40.0, "fa_e": 70.0, "nl_h": 60.0, "nl_k": 70.0, "fl_h": 30.0, "fl_k": 40.0}],
			[0.6, {"rot": 86.0, "head": 30.0, "tw": 30.0}]],
		"B": [[0.3, {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0, "torso": 0.0, "rot": 22.0, "head": 24.0,
				"na_s": 60.0, "na_e": 30.0, "fa_s": -40.0, "fa_e": 20.0, "nl_h": 70.0, "nl_k": 70.0, "fl_h": 112.0, "fl_k": 116.0}],
			[0.6, {"rot": 14.0, "torso": 8.0}]],
		"grab": [["B", "nl", "T", "belly", 0.25, 0.1, -1.0, 0.15], ["T", "na", "B", "nl_an", 0.0, 0.1, 1.0, 0.22], ["T", "fa", "B", "nl_an", 0.1, -0.1, 1.0, 0.22],
			["T", "nl", "B", "belly", 0.1, 0.3, -1.0, 0.2], ["T", "fl", "B", "hip", -0.5, 0.0, -1.0, 0.2], ["B", "na", "T", "na_wr", 0.0, 0.1, 1.0, 0.3],
			["B", "fa", "mat", "hip", -1.0, 0.0, -1.0, 0.2]],
		"sq": {"A": {"rot": 3.0, "tw": 12.0}, "D": {"rot": -3.0}},
		"tap": ["fa", "mat", "hip", -0.8, 0.0],
		"draw": [["B", 5], ["T", 5], ["B", 4], ["T", 2], ["B", 3]]},
	# Chave de joelho: abraça a perna inteira no peito, quadril em cima do joelho, e arqueia.
	"knee_t": {"g": "meia", "att": "T", "mirror": "knee_b",
		"T": [[0.3, {"px": 1.55, "x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0, "torso": 0.0, "rot": 60.0, "head": 24.0,
				"na_s": 30.0, "na_e": 80.0, "fa_s": 40.0, "fa_e": 70.0, "nl_h": 40.0, "nl_k": 60.0, "fl_h": 20.0, "fl_k": 50.0}],
			[0.6, {"rot": 88.0, "head": 30.0}]],
		"B": [[0.3, {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0, "torso": 0.0, "rot": 24.0, "head": 24.0,
				"na_s": 70.0, "na_e": 20.0, "fa_s": -40.0, "fa_e": 20.0, "nl_h": 70.0, "nl_k": 10.0, "fl_h": 112.0, "fl_k": 116.0}],
			[0.6, {"rot": 14.0, "torso": 8.0}]],
		"grab": [["B", "nl", "T", "sh", 0.2, 0.25, -1.0, 0.15], ["T", "na", "B", "nl_an", -0.5, 0.0, 1.0, 0.22], ["T", "fa", "B", "nl_an", -0.2, 0.1, 1.0, 0.22],
			["T", "nl", "B", "hip", -0.1, 0.55, -1.0, 0.2], ["T", "fl", "B", "hip", -0.5, 0.05, -1.0, 0.2], ["B", "na", "T", "nl_kn", 0.0, 0.2, 1.0, 0.3],
			["B", "fa", "mat", "hip", -1.0, 0.0, -1.0, 0.2]],
		"sq": {"A": {"rot": 4.0}, "D": {"rot": -3.0}},
		"tap": ["fa", "mat", "hip", -0.8, 0.0],
		"draw": [["B", 5], ["T", 5], ["B", 4], ["T", 2], ["B", 3]]},
	# Botinha: o pé dele na axila, antebraço por baixo do tendão, e deita para trás esticando o quadril.
	"foot_t": {"g": "meia", "att": "T", "mirror": "foot_b",
		"T": [[0.3, {"px": 2.0, "x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0, "torso": 0.0, "rot": 50.0, "head": 24.0,
				"na_s": 30.0, "na_e": 80.0, "fa_s": 40.0, "fa_e": 70.0, "nl_h": 60.0, "nl_k": 50.0, "fl_h": 30.0, "fl_k": 40.0}],
			[0.6, {"rot": 86.0, "head": 30.0}]],
		"B": [[0.3, {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0, "torso": 0.0, "rot": 22.0, "head": 24.0,
				"na_s": 80.0, "na_e": 20.0, "fa_s": -40.0, "fa_e": 20.0, "nl_h": 70.0, "nl_k": 10.0, "fl_h": 112.0, "fl_k": 116.0}],
			[0.6, {"rot": 12.0, "torso": 8.0}]],
		"grab": [["B", "nl", "T", "sh", 0.05, -0.3, -1.0, 0.15], ["T", "na", "B", "nl_an", -0.1, -0.15, 1.0, 0.22], ["T", "fa", "B", "nl_an", -0.25, 0.0, 1.0, 0.22],
			["T", "nl", "B", "belly", 0.0, 0.35, -1.0, 0.2], ["T", "fl", "B", "hip", -0.3, 0.0, -1.0, 0.2], ["B", "na", "T", "nl_kn", 0.2, 0.2, 1.0, 0.3],
			["B", "fa", "mat", "hip", -1.0, 0.0, -1.0, 0.2]],
		"sq": {"A": {"rot": 4.0}, "D": {"rot": -3.0}},
		"tap": ["fa", "mat", "hip", -0.8, 0.0],
		"draw": [["B", 5], ["T", 5], ["B", 4], ["T", 2], ["B", 3]]},
	# Norte-sul: vai para o lado da cabeça, peito em cima do rosto, braço por baixo da nuca e o peso desce.
	"norte_sul": {"g": "lateral", "att": "T",
		"T": [[0.14, {"px": -0.8, "torso": 60.0, "head": 14.0}],
			[0.18, {"f": 1.0, "px": -5.0, "sit": 0.0, "y": 0.0, "torso": 78.0, "head": 10.0, "na_s": 30.0, "na_e": 40.0, "fa_s": 20.0, "fa_e": 30.0,
				"nl_h": -70.0, "nl_k": 6.0, "fl_h": -56.0, "fl_k": 30.0, "zz": 0.5}],
			[0.5, {"px": -4.8, "torso": 84.0}]],
		"B": [[0.3, {"rot": 90.0, "head": 6.0, "na_s": 100.0, "na_e": 40.0, "fa_s": 80.0, "fa_e": 60.0, "nl_h": 60.0, "nl_k": 100.0, "fl_h": 34.0, "fl_k": 70.0}]],
		"grab": [["T", "na", "B", "nape", 0.2, -0.05, 1.0, 0.24], ["T", "fa", "B", "sh", 0.4, 0.0, 1.0, 0.24], ["B", "na", "T", "belly", 0.0, 0.0, 1.0, 0.3], ["B", "fa", "T", "hip", 0.3, 0.0, 1.0, 0.3]],
		"sq": {"A": {"torso": 3.0}, "D": {"nl_h": 10.0}},
		"tap": ["na", "T", "hip", 0.3, 0.3],
		"draw": [["B", 0], ["T", 0]]},
	# Ezequiel montado: um braço por trás da cabeça, o punho do outro atravessa a garganta.
	"ezekiel_t": {"g": "montada", "att": "T", "on": ["T", "k"], "lean": ["T"],
		"T": [[0.25, {"px": -0.9, "y": 0.0, "torso": 62.0, "head": 18.0}], [0.55, {"torso": 80.0}]],
		"B": [[0.25, {"head": 4.0, "nl_h": 60.0, "nl_k": 100.0, "fl_h": 34.0, "fl_k": 70.0}]],
		"grab": [["T", "fa", "B", "nape", -0.1, -0.1, 1.0, 0.15], ["T", "na", "B", "chin", 0.1, -0.05, 1.0, 0.15], ["B", "na", "T", "na_el", 0.0, 0.0, -1.0, 0.25], ["B", "fa", "T", "belly", 0.0, 0.0, -1.0, 0.25]],
		"sq": {"A": {"torso": 4.0}, "D": {"nl_h": 10.0}},
		"tap": ["fa", "T", "back", 0.0, 0.1],
		"draw": [["B", 1], ["T", 0], ["B", 3]]},
	# Ezequiel da guarda: quebra a postura, um braço na nuca e o outro punho na garganta.
	"ezekiel_b": {"g": "guarda", "att": "B", "lean": ["T"],
		"B": [[0.25, {"rot": 86.0, "head": 34.0, "nl_h": 50.0, "nl_k": 50.0, "fl_h": 40.0, "fl_k": 44.0}]],
		"T": [[0.25, {"px": 1.5, "torso": 92.0, "head": 20.0, "na_s": 20.0, "na_e": 30.0, "fa_s": 30.0, "fa_e": 40.0, "nl_h": 55.0, "nl_k": 145.0, "fl_h": 40.0, "fl_k": 130.0}]],
		"grab": [["B", "fa", "T", "nape", 0.0, 0.1, 1.0, 0.15], ["B", "na", "T", "chin", 0.0, 0.0, 1.0, 0.15],
			["B", "nl", "T", "hip", 0.2, 0.55, 1.0, 0.1], ["B", "fl", "T", "hip", 0.45, 0.6, 1.0, 0.1], ["T", "na", "B", "belly", 0.2, 0.2, 1.0, 0.25],
			["T", "fa", "mat", "sh", 0.5, 0.0, 1.0, 0.2]],
		"sq": {"A": {"head": 4.0}, "D": {"torso": 3.0}},
		"tap": ["fa", "mat", "sh", -0.3, 0.0],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
}


static var _all := {}
static var _bases := {}


## Todas as cenas, com as espelhadas (chaves de perna de quem está por baixo).
static func all() -> Dictionary:
	if _all.is_empty():
		_all = SCENES.duplicate(true)
		for k: String in SCENES:
			var sc: Dictionary = SCENES[k]
			if sc.has("mirror"):
				_all[String(sc["mirror"])] = _mirror(sc)
	return _all


## Troca os papéis de uma cena simétrica (os dois sentados de frente um para o outro): quem estava
## por cima passa a ser quem está por baixo, à mesma distância.
static func _mirror(sc: Dictionary) -> Dictionary:
	var o := sc.duplicate(true)
	var sw := {"T": "B", "B": "T", "mat": "mat"}
	o.erase("mirror")
	o["att"] = sw[String(sc["att"])]
	o["g"] = "guarda"
	var nt: Array = []
	var nb: Array = []
	var tk: Array = sc["T"]
	var bk: Array = sc["B"]
	for i in tk.size():
		var tp: Dictionary = (tk[i][1] as Dictionary).duplicate()
		var bp: Dictionary = (bk[i][1] as Dictionary).duplicate()
		if tp.has("px"):
			bp["px"] = tp["px"]
			tp.erase("px")
		nb.append([tk[i][0], tp])
		nt.append([bk[i][0], bp])
	o["T"] = nt
	o["B"] = nb
	var gs: Array = []
	for gr: Array in sc.get("grab", []):
		var g2 := gr.duplicate()
		g2[0] = sw[String(gr[0])]
		g2[2] = sw[String(gr[2])]
		g2[4] = -float(gr[4])
		gs.append(g2)
	o["grab"] = gs
	var tap: Array = (sc.get("tap", []) as Array).duplicate()
	if tap.size() >= 5:
		tap[1] = sw[String(tap[1])]
		tap[3] = -float(tap[3])
	o["tap"] = tap
	var dr: Array = []
	for st: Array in sc["draw"]:
		dr.append([sw[String(st[0])], st[1]])
	o["draw"] = dr
	var sq: Dictionary = sc.get("sq", {})
	o["sq"] = sq
	return o


## Qual cena mostra a finalização `sub` do motor: `a_top` = quem ataca está por cima; `g` = posição
## de chão; `sprawl` = veio de pegar o pescoço na entrada de queda.
static func key_for(sub: String, a_top: bool, g: String, sprawl: bool = false) -> String:
	match sub:
		"mata_leao":
			return "mata_leao"
		"neck_crank":
			return "neck_crank_c" if g == "costas" else "neck_crank_l"
		"twister":
			return "twister"
		"chave_braco":
			return "armbar_t" if a_top else "armbar_b"
		"triangulo":
			return "triangulo_t" if a_top else "triangulo_b"
		"guilhotina":
			return "guilhotina_t" if a_top else "guilhotina_b"
		"kimura":
			return "kimura_t" if a_top else "kimura_b"
		"americana":
			return "americana" if a_top else "kimura_b"
		"katagatame":
			return "katagatame" if a_top else "guilhotina_b"
		"darce":
			return ("darce_s" if sprawl else "darce") if a_top else "guilhotina_b"
		"anaconda":
			return ("anaconda" if sprawl else "darce") if a_top else "guilhotina_b"
		"omoplata":
			return "omoplata" if not a_top else "kimura_t"
		"chave_calcanhar":
			return "heel_t" if a_top else "heel_b"
		"chave_joelho":
			return "knee_t" if a_top else "knee_b"
		"botinha":
			return "foot_t" if a_top else "foot_b"
		"norte_sul":
			return "norte_sul" if a_top else "guilhotina_b"
		"ezekiel":
			return "ezekiel_t" if a_top else "ezekiel_b"
	return "katagatame" if a_top else "triangulo_b"


## Pose inteira de cada papel na posição de chão `g`: a do motor com o acerto fino da cena de base,
## mais "px" e "f". Devolve o que está guardado: quem usa copia antes de mexer.
static func base_pose(g: String) -> Dictionary:
	if _bases.has(g):
		return _bases[g]
	var pair := FightStage2D.ground_pair(g)
	var sc: Dictionary = SCENES.get("base_" + g, {})
	var out := {}
	for role: String in ["T", "B"]:
		var bp: Dictionary = (pair[role] as Dictionary).duplicate()
		bp["px"] = float(pair["off"]) if role == "T" else 0.0
		bp["f"] = float(pair["tf"]) if role == "T" else 1.0
		if not sc.is_empty():
			bp.merge(((sc[role] as Array)[0] as Array)[1] as Dictionary, true)
		out[role] = bp
	_bases[g] = out
	return out


## A cena no instante `p` (0 a 1): poses completas de T e B (com "px" e "f"), a ordem do desenho,
## as pegadas e os apoios. `g` é a posição de chão em que a luta está: a cena parte dela, mas as
## poses são sempre as da posição em que a cena foi escrita (sc["g"]), venha de onde vier.
## `lock`: encaixou (fica até o fim); sem encaixar, ela desfaz no final.
static func eval(key: String, p: float, g: String, _lock: bool) -> Dictionary:
	var sc: Dictionary = all()[key]
	var from := base_pose(g)
	var own := base_pose(String(sc["g"]))
	var out := {"draw": sc["draw"], "grab": sc.get("grab", []), "att": sc["att"], "sq": sc.get("sq", {}), "tap": sc.get("tap", []),
		"on": sc.get("on", []), "lean": sc.get("lean", [])}
	for role: String in ["T", "B"]:
		var prev: Dictionary = from[role]
		var prev_t := 0.0
		var acc: Dictionary = own[role]
		var cur := prev
		for kf: Array in sc[role]:
			var nxt := acc.duplicate()
			nxt.merge(kf[1] as Dictionary, true)
			acc = nxt
			var t := float(kf[0])
			if p < t:
				if is_equal_approx(float(prev["f"]), float(nxt["f"])):
					var lin := clampf((p - prev_t) / maxf(0.001, t - prev_t), 0.0, 1.0)
					var u := smoothstep(0.0, 1.0, lin)
					cur = {}
					for k: String in nxt:
						cur[k] = lerpf(float(prev.get(k, nxt[k])), float(nxt[k]), u)
					cur["f"] = prev["f"]
					# Perna que troca de lado neste trecho: enquanto passa, não segura o corpo (Rig2D.swing).
					for sd: String in ["nl", "fl"]:
						var trav := absf(wrapf(float(nxt.get(sd + "_h", 0.0)) + float(nxt.get("rot", 0.0)) - float(prev.get(sd + "_h", 0.0)) - float(prev.get("rot", 0.0)), -180.0, 180.0))
						cur["sw_" + sd] = smoothstep(50.0, 80.0, trav) * smoothstep(0.0, 0.1, lin) * (1.0 - smoothstep(0.7, 1.0, lin))
				else:
					cur = prev
				break
			prev = nxt
			prev_t = t
			cur = nxt
		out[role] = cur.duplicate()
	return out


## Juntas de um corpo no espaço da cena (U, y para baixo, lona em 0), com as de apoio para as
## pegadas: "chest" e "belly" no tronco, "nape" atrás do pescoço, "chin" na frente.
static func joints_of(r: Rig2D) -> Dictionary:
	var j := r.joints(0.0, 0.0, 1.0)
	var zz := Vector2(0.0, float(r.pose.get("zz", 0.0)) * 0.35)
	for k: String in j:
		if j[k] is Vector2:
			j[k] = (j[k] as Vector2) + zz
	var hip: Vector2 = j["hip"]
	var neck: Vector2 = j["neck"]
	var up := (neck - hip).normalized()
	var front := Vector2(-up.y, up.x) * r.dir
	var Uh: float = j["U"]
	j["mat"] = zz.y
	j["chest"] = hip.lerp(neck, 0.74) + front * 0.3 * Uh
	j["belly"] = hip.lerp(neck, 0.34) + front * 0.3 * Uh
	j["back"] = hip.lerp(neck, 0.6) - front * 0.36 * Uh
	j["nape"] = neck - front * 0.26 * Uh + up * 0.1 * Uh
	j["chin"] = neck + front * 0.3 * Uh + up * 0.22 * Uh
	j["crown"] = (j["head"] as Vector2) + up * 0.45 * Uh
	return j


## Pegadas: a mão (ou o pé) vai de verdade até a junta do outro, com o cotovelo (ou o joelho)
## resolvido por geometria. Cada uma: [quem, membro, em quem, junta, dx, dy, dobra, desde], com
## dx no eixo da cena e dy para cima, em U; `dobra` escolhe o lado do cotovelo (1 ou -1) e `desde`
## o instante em que ela fecha. `who` = {"T": rig, "B": rig}; `e` = eixo; `w` = peso da cena.
static func apply_grabs(who: Dictionary, grabs: Array, p: float, e: float, w: float) -> void:
	for gr: Array in grabs:
		var t0 := float(gr[7]) if gr.size() > 7 else 0.2
		apply_grab(who, gr, e, w * smoothstep(t0, t0 + 0.12, p))


## Uma pegada, com peso `k` (0 = a pose como está, 1 = a mão na junta).
static func apply_grab(who: Dictionary, gr: Array, e: float, k: float, tip: float = 0.0, anchor: Vector2 = Vector2.INF) -> void:
	if k <= 0.0:
		return
	var r: Rig2D = who[String(gr[0])]
	var jr := joints_of(r)
	var limb := String(gr[1])
	# "nk"/"fk": só o joelho vai ao alvo (joelhada); "ne"/"fe": só o cotovelo (cotovelada).
	var single := limb.ends_with("k") or limb.ends_with("e")
	if single:
		limb = limb.substr(0, 1) + ("l" if limb.ends_with("k") else "a")
	var arm := limb.ends_with("a")
	var Uh: float = jr["U"]
	var P := Vector2.ZERO
	if anchor.is_finite():
		P = anchor
	elif String(gr[2]) == "mat":
		# Na lona, na altura da junta dele mesmo.
		P = Vector2((jr[String(gr[3])] as Vector2).x + float(gr[4]) * e, float(jr["mat"]) - float(gr[5]) - 0.12)
	else:
		P = (joints_of(who[String(gr[2])])[String(gr[3])] as Vector2) + Vector2(float(gr[4]) * e, -float(gr[5]))
	if not arm and String(gr[2]) != "mat":
		# Perna presa no outro: não procura a lona.
		r.hold[limb] = maxf(float(r.hold[limb]), k)
	var R: Vector2 = jr[limb + "_sh"] if arm else jr["hip"]
	var l1 := (r.upper_arm * r.reach_k if arm else r.thigh_length) * Uh
	# A luva acompanha o eixo do antebraço. Resolver o triângulo até a
	# espuma mantém o pulso no fim do osso, mesmo com o cotovelo fletido.
	var l2 := (r.forearm * r.reach_k if arm else r.shin_length) * Uh + tip
	var v := P - R
	if single:
		var k0 := limb + ("_s" if arm else "_h")
		var c0 := float(r.pose.get(k0, 0.0))
		var w0 := rad_to_deg(atan2(v.x * r.dir, v.y)) - float(r.pose.get("rot", 0.0))
		if not arm:
			var o0 := "fl" if limb == "nl" else "nl"
			w0 -= float(r.pose.get("crouch", 0.0)) * (28.0 if c0 >= float(r.pose.get(o0 + "_h", 0.0)) else 8.0)
		r.pose[k0] = c0 + wrapf(w0 - c0, -180.0, 180.0) * k
		return
	var d := clampf(v.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.005)
	var to := rad_to_deg(atan2(v.x * r.dir, v.y))
	var A := rad_to_deg(acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)))
	var a1 := to + A * float(gr[6])
	var el := R + Vector2(sin(deg_to_rad(a1)) * r.dir, cos(deg_to_rad(a1))) * l1
	if el.y > float(jr["mat"]) - 0.12 * Uh:
		# O cotovelo (ou o joelho) não entra na lona: dobra para o outro lado se lá couber.
		var a1b := to - A * float(gr[6])
		var elb := R + Vector2(sin(deg_to_rad(a1b)) * r.dir, cos(deg_to_rad(a1b))) * l1
		if elb.y < el.y:
			a1 = a1b
			el = elb
	var v2 := R + v.normalized() * d - el
	var a2 := rad_to_deg(atan2(v2.x * r.dir, v2.y))
	var rot := float(r.pose.get("rot", 0.0))
	var k1 := limb + ("_s" if arm else "_h")
	var k2 := limb + ("_e" if arm else "_k")
	var cur1 := float(r.pose.get(k1, 0.0))
	var cur2 := float(r.pose.get(k2, 0.0))
	var want1 := a1 - rot
	var want2 := (a2 - a1) if arm else (a1 - a2)
	if not arm:
		# A pose dobra os joelhos sozinha no agachamento: desconta, para o pé chegar onde foi pedido.
		var cr := float(r.pose.get("crouch", 0.0))
		var other := "fl" if limb == "nl" else "nl"
		var front := cur1 >= float(r.pose.get(other + "_h", 0.0))
		want1 -= cr * (28.0 if front else 8.0)
		want2 -= cr * (55.0 if front else 40.0)
	r.pose[k1] = cur1 + wrapf(want1 - cur1, -180.0, 180.0) * k
	r.pose[k2] = cur2 + wrapf(want2 - cur2, -180.0, 180.0) * k


# --- Apoio de corpo em corpo ---------------------------------------------------------------
# Cada boneco se apoia sozinho na lona; quem está em cima do outro precisa de mais: sentar ou
# deitar na altura do corpo de baixo ("on") e encostar o peito nele sem atravessar ("lean").
# Sem isso o de cima afunda no de baixo ou fica inclinado no ar.

## O que a pose pedia antes do apoio (o apoio nunca desce abaixo disso nem inclina mais que isso).
static func support_ref(who: Dictionary) -> Dictionary:
	var ref := {}
	for role: String in who:
		var r: Rig2D = who[role]
		ref[role] = {"y": float(r.pose.get("y", 0.0)), "torso": float(r.pose.get("torso", 0.0)),
			"nl_h": float(r.pose.get("nl_h", 0.0)), "nl_k": float(r.pose.get("nl_k", 0.0)),
			"fl_h": float(r.pose.get("fl_h", 0.0)), "fl_k": float(r.pose.get("fl_k", 0.0))}
	return ref


## Folga (U; negativa = dentro) entre um ponto de raio `rr` e o corpo `jo` por baixo dele: o
## tronco e, conforme `parts`, a cabeça ("h") e as coxas ("l"). INF se não está em cima de nada.
static func _clear(sp: Vector2, rr: float, jo: Dictionary, parts: String) -> float:
	var Uo: float = jo["U"]
	var segs: Array = [[jo["hip"], jo["neck"], 0.4 * Uo]]
	if parts.contains("h"):
		segs.append([jo["head"], jo["head"], 0.46 * Uo])
	if parts.contains("l"):
		segs.append([jo["hip"], jo["nl_kn"], 0.3 * Uo])
		segs.append([jo["hip"], jo["fl_kn"], 0.3 * Uo])
	var best := INF
	for sg: Array in segs:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var R := rr + float(sg[2])
		for i in 7:
			var c := a.lerp(b, float(i) / 6.0)
			var dx := absf(c.x - sp.x)
			if dx < R:
				best = minf(best, c.y - sqrt(R * R - dx * dx) - sp.y)
	return best


## Apoios da cena, com peso `w`. `on` = [papel, modo, partes]: o papel apoia no outro. Modo "k":
## montado, as coxas abrem até o quadril sentar no outro com os joelhos na lona; modo "": deitado
## em cima, o corpo sobe até encostar. `lean` = [papel, partes]: o tronco do papel deita no outro
## até encostar (no máximo o que a pose pedia) e, se a cabeça chegou na lona antes do joelho,
## levanta até o joelho apoiar. `ref` vem de support_ref, tirado antes da primeira passada.
static func support(who: Dictionary, on: Array, lean: Array, ref: Dictionary, w: float = 1.0) -> void:
	if w <= 0.0:
		return
	if on.size() >= 1:
		var role := String(on[0])
		var mode := String(on[1]) if on.size() > 1 else ""
		var parts := String(on[2]) if on.size() > 2 else ""
		var r: Rig2D = who[role]
		var jo := joints_of(who["B" if role == "T" else "T"])
		var y0 := float(ref[role]["y"])
		if mode == "k":
			for sd: String in ["nl", "fl"]:
				r.pose[sd + "_h"] = ref[role][sd + "_h"]
				r.pose[sd + "_k"] = ref[role][sd + "_k"]
			r.pose["y"] = y0
			var jr := joints_of(r)
			var Ur: float = jr["U"]
			var hip: Vector2 = jr["hip"]
			var gap := _clear(hip, 0.36 * Ur, jo, parts)
			if gap < INF:
				var H := float(jr["mat"]) - hip.y - gap
				var th := rad_to_deg(acos(clampf((H - Rig2D.KNEE_R * Ur) / (r.thigh_length * Ur), 0.0, 1.0)))
				var rot := float(r.pose.get("rot", 0.0))
				for sd: String in ["nl", "fl"]:
					var cur := wrapf(float(r.pose.get(sd + "_h", 0.0)) + rot, -180.0, 180.0)
					var d := ((th if cur >= 0.0 else -th) - cur) * w
					r.pose[sd + "_h"] = float(r.pose[sd + "_h"]) + d
					r.pose[sd + "_k"] = float(r.pose[sd + "_k"]) + d
		r.pose["y"] = y0
		var jr2 := joints_of(r)
		var Ur2: float = jr2["U"]
		var gap2 := INF
		for f: float in ([0.0] if mode == "k" else [0.0, 0.3, 0.6, 0.9]):
			gap2 = minf(gap2, _clear((jr2["hip"] as Vector2).lerp(jr2["neck"], f), 0.36 * Ur2, jo, parts))
		if gap2 < 0.0:
			r.pose["y"] = y0 - gap2 * w
	if lean.size() >= 1:
		var role2 := String(lean[0])
		var parts2 := String(lean[1]) if lean.size() > 1 else "h"
		var r2: Rig2D = who[role2]
		var jo2 := joints_of(who["B" if role2 == "T" else "T"])
		var t0 := float(ref[role2]["torso"])
		var sit := float(r2.pose.get("sit", 0.0)) > 0.5
		var lifted := float(r2.pose.get("y", 0.0)) > 0.02
		for it in 2:
			var j2 := joints_of(r2)
			var U2: float = j2["U"]
			var hip2: Vector2 = j2["hip"]
			var neck2: Vector2 = j2["neck"]
			var best := INF
			for f: float in [0.5, 0.75, 0.98]:
				var sp := hip2.lerp(neck2, f)
				var c := _clear(sp, 0.36 * U2, jo2, parts2)
				if c < INF:
					best = minf(best, c / maxf(0.4 * U2, absf(sp.x - hip2.x)))
			if not lifted:
				# A cabeça ou o ombro chegaram na lona antes do joelho (ou do quadril de quem senta):
				# o tronco levanta até a parte de baixo apoiar.
				var mat := float(j2["mat"])
				var low := mat - hip2.y - 0.35 * U2
				for sd: String in ["nl", "fl"]:
					low = minf(low, mat - (j2[sd + "_kn"] as Vector2).y - Rig2D.KNEE_R * U2)
					if not sit:
						low = minf(low, mat - (j2[sd + "_an"] as Vector2).y)
				if low > 0.02:
					best = minf(best, -low / maxf(0.6 * U2, absf((j2["head"] as Vector2).x - hip2.x)))
			var cur2 := float(r2.pose.get("torso", 0.0))
			var want := t0 if best == INF else minf(t0, cur2 + rad_to_deg(best) * 0.9)
			r2.pose["torso"] = lerpf(cur2, want, w)

