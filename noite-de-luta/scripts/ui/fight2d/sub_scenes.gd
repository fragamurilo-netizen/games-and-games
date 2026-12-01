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
	"base_meia": {"g": "meia", "att": "T",
		"T": [[0.0, {"px": 0.75, "torso": 85.0, "head": 14.0, "zz": 0.3, "nl_h": -56.0, "nl_k": 26.0, "fl_h": -62.0, "fl_k": 40.0}]],
		"B": [[0.0, {"nl_h": 58.0, "nl_k": 100.0, "fl_h": 40.0, "fl_k": 70.0}]],
		"grab": [["T", "na", "B", "nape", -0.35, -0.1, -1.0, 0.0], ["T", "fa", "mat", "sh", -0.5, 0.0, -1.0, 0.0],
			["B", "na", "T", "back", 0.1, 0.1, -1.0, 0.0], ["B", "fa", "T", "chin", 0.1, -0.1, -1.0, 0.0],
			["B", "nl", "T", "nl_kn", 0.35, 0.42, 1.0, 0.0], ["B", "fl", "T", "nl_kn", -0.1, -0.1, 1.0, 0.0]],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
	# Cem quilos: sentado de lado junto às costelas, peso no peito, um braço laça a cabeça e o outro
	# prende o braço de perto; pernas abertas para não ser virado.
	"base_lateral": {"g": "lateral", "att": "T",
		"T": [[0.0, {"px": -0.75, "sit": 1.0, "torso": 56.0, "head": 14.0, "zz": 0.6, "nl_h": 112.0, "nl_k": 64.0, "fl_h": -74.0, "fl_k": 12.0}]],
		"B": [[0.0, {"nl_h": 52.0, "nl_k": 100.0, "fl_h": 36.0, "fl_k": 80.0, "na_s": 100.0, "na_e": 40.0}]],
		"grab": [["T", "na", "B", "crown", -0.2, -0.2, -1.0, 0.0], ["T", "fa", "B", "hip", 0.1, 0.35, -1.0, 0.0],
			["B", "na", "T", "back", 0.0, 0.0, -1.0, 0.0], ["B", "fa", "T", "chin", 0.0, -0.2, -1.0, 0.0]],
		"draw": [["B", 1], ["T", 0], ["B", 3]]},
	# Montada: sentado na barriga, joelhos apertando as costelas, mãos pesando no peito; o de baixo
	# empurra o quadril de quem está em cima e planta os pés para fazer a ponte.
	"base_montada": {"g": "montada", "att": "T",
		"T": [[0.0, {"torso": 24.0, "head": 10.0}]],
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
	"mata_leao": {"g": "costas", "att": "T",
		"T": [[0.25, {"px": -0.8, "sit": 1.0, "rot": 30.0, "torso": 0.0, "head": 24.0, "na_s": 74.0, "na_e": 130.0, "fa_s": 62.0, "fa_e": 118.0,
				"nl_h": 62.0, "nl_k": 48.0, "fl_h": 72.0, "fl_k": 30.0}],
			[0.55, {"rot": 42.0, "px": -0.9, "nl_h": 52.0, "fl_h": 62.0}]],
		"B": [[0.25, {"sit": 1.0, "rot": 26.0, "torso": 0.0, "head": -8.0, "na_s": 28.0, "na_e": 132.0, "fa_s": 20.0, "fa_e": 135.0,
				"nl_h": 52.0, "nl_k": 36.0, "fl_h": 40.0, "fl_k": 14.0}],
			[0.55, {"rot": 48.0, "head": -16.0, "nl_h": 30.0, "nl_k": 50.0, "fl_h": 20.0}]],
		"grab": [["T", "na", "B", "nape", -0.25, -0.1, -1.0, 0.12], ["T", "fa", "B", "crown", -0.25, -0.25, 1.0, 0.2],
			["B", "na", "T", "na_el", -0.35, 0.25, -1.0, 0.2], ["B", "fa", "T", "na_el", -0.55, 0.15, -1.0, 0.25]],
		"sq": {"A": {"rot": 4.0}, "D": {"head": -5.0}},
		"tap": ["fa", "T", "nl_kn", -0.3, 0.25],
		"draw": [["T", 5], ["B", 0], ["T", 2]]},
	# Torção de pescoço pelas costas: a mão no queixo puxa a cabeça para trás e para o lado.
	"neck_crank_c": {"g": "costas", "att": "T",
		"T": [[0.25, {"px": -1.15, "sit": 1.0, "rot": 28.0, "torso": 0.0, "head": 10.0, "na_s": 74.0, "na_e": 130.0, "fa_s": 62.0, "fa_e": 118.0,
				"nl_h": 62.0, "nl_k": 48.0, "fl_h": 72.0, "fl_k": 30.0}],
			[0.55, {"rot": 44.0, "nl_h": 50.0, "fl_h": 58.0}]],
		"B": [[0.25, {"sit": 1.0, "rot": 22.0, "torso": -6.0, "head": -30.0, "na_s": 28.0, "na_e": 132.0, "fa_s": 20.0, "fa_e": 135.0,
				"nl_h": 56.0, "nl_k": 40.0, "fl_h": 44.0, "fl_k": 18.0}],
			[0.55, {"rot": 38.0, "torso": -12.0, "head": -46.0}]],
		"grab": [["T", "na", "B", "chin", 0.15, 0.1, 1.0, 0.12], ["T", "fa", "B", "crown", 0.1, 0.0, 1.0, 0.2],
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
	"twister": {"g": "costas", "att": "T",
		"T": [[0.25, {"px": -1.1, "sit": 1.0, "rot": 50.0, "torso": 0.0, "head": 12.0, "nl_h": 40.0, "nl_k": 80.0, "fl_h": 50.0, "fl_k": 95.0}],
			[0.55, {"rot": 70.0, "nl_h": 20.0, "fl_h": 30.0}]],
		"B": [[0.25, {"px": 0.1, "sit": 1.0, "rot": 46.0, "torso": -12.0, "head": -30.0, "na_s": 150.0, "na_e": 50.0, "fa_s": 30.0, "fa_e": 100.0,
				"nl_h": 30.0, "nl_k": 120.0, "fl_h": 64.0, "fl_k": 40.0}],
			[0.55, {"rot": 62.0, "torso": -22.0, "head": -44.0, "nl_h": 18.0, "nl_k": 130.0}]],
		"grab": [["T", "na", "B", "crown", 0.1, 0.0, 1.0, 0.15], ["T", "fa", "B", "chin", 0.1, 0.1, 1.0, 0.15],
			["T", "nl", "B", "nl_kn", 0.1, -0.1, 1.0, 0.2], ["B", "fa", "T", "na_wr", 0.0, 0.0, -1.0, 0.3]],
		"sq": {"A": {"rot": 3.0}, "D": {"torso": -5.0}},
		"tap": ["fa", "mat", "hip", 0.9, 0.0],
		"draw": [["T", 5], ["B", 0], ["T", 2]]},
	# Chave de braço por cima: gira, senta no ombro e deita para trás com o braço esticado entre as pernas.
	"armbar_t": {"g": "montada", "att": "T",
		"T": [[0.14, {"px": -1.9, "sit": 1.0, "rot": 0.0, "torso": 8.0, "head": 10.0, "na_s": 40.0, "na_e": 100.0, "fa_s": 50.0, "fa_e": 90.0,
				"nl_h": 80.0, "nl_k": 150.0, "fl_h": 70.0, "fl_k": 140.0, "zz": 0.0}],
			[0.18, {"f": 1.0, "px": -3.9, "y": 0.0, "rot": 14.0, "torso": 0.0, "head": 8.0, "na_s": 62.0, "na_e": 60.0, "fa_s": 72.0, "fa_e": 50.0,
				"nl_h": 112.0, "nl_k": 70.0, "fl_h": 100.0, "fl_k": 90.0}],
			[0.5, {"rot": 50.0, "nl_h": 70.0, "nl_k": 84.0, "fl_h": 64.0, "head": 18.0}],
			[0.75, {"rot": 66.0, "nl_h": 54.0, "fl_h": 46.0}]],
		"B": [[0.14, {"na_s": 120.0, "na_e": 30.0}],
			[0.3, {"rot": 88.0, "head": 16.0, "na_s": 150.0, "na_e": 14.0, "fa_s": 120.0, "fa_e": 80.0, "nl_h": 50.0, "nl_k": 95.0, "fl_h": 35.0, "fl_k": 80.0}],
			[0.6, {"rot": 84.0, "nl_h": 62.0, "fl_h": 20.0, "fl_k": 30.0}]],
		"grab": [["B", "na", "T", "chest", 0.0, 0.0, 1.0, 0.2], ["T", "na", "B", "na_wr", 0.0, 0.0, -1.0, 0.03], ["T", "fa", "B", "na_wr", 0.3, -0.1, -1.0, 0.03],
			["B", "fa", "T", "nl_kn", -0.3, 0.2, 1.0, 0.3]],
		"sq": {"A": {"rot": 5.0}, "D": {"nl_h": 8.0}},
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
	"triangulo_t": {"g": "montada", "att": "T",
		"T": [[0.25, {"px": -1.7, "sit": 1.0, "y": 0.0, "torso": -4.0, "head": 20.0, "nl_h": 62.0, "nl_k": 150.0, "fl_h": 56.0, "fl_k": 146.0}],
			[0.55, {"torso": -16.0}]],
		"B": [[0.25, {"head": 60.0, "na_s": 150.0, "na_e": 40.0, "fa_s": 70.0, "fa_e": 60.0, "nl_h": 60.0, "nl_k": 100.0, "fl_h": 30.0, "fl_k": 70.0}]],
		"grab": [["T", "na", "B", "crown", -0.1, -0.1, 1.0, 0.2], ["T", "fa", "B", "nape", -0.1, 0.0, 1.0, 0.2],
			["B", "fa", "T", "belly", 0.0, 0.0, 1.0, 0.25]],
		"sq": {"A": {"torso": -4.0}, "D": {"head": 6.0}},
		"tap": ["fa", "T", "nl_kn", 0.3, 0.2],
		"draw": [["B", 1], ["T", 5], ["B", 3], ["T", 2]]},
	# Guilhotina da guarda: cabeça por baixo da axila, braço fechado no pescoço, guarda fechada e arqueia.
	"guilhotina_b": {"g": "guarda", "att": "B",
		"B": [[0.25, {"rot": 62.0, "torso": 0.0, "head": 28.0, "nl_h": 52.0, "nl_k": 55.0, "fl_h": 44.0, "fl_k": 48.0}],
			[0.55, {"rot": 78.0}]],
		"T": [[0.25, {"px": 1.25, "torso": 84.0, "head": 30.0, "na_s": 20.0, "na_e": 30.0, "fa_s": 30.0, "fa_e": 40.0, "nl_h": 62.0, "nl_k": 150.0, "fl_h": 50.0, "fl_k": 140.0}]],
		"grab": [["B", "na", "T", "chin", 0.0, -0.1, 1.0, 0.15], ["B", "fa", "T", "chin", -0.2, 0.0, 1.0, 0.2],
			["B", "nl", "T", "hip", 0.2, 0.55, 1.0, 0.1], ["B", "fl", "T", "hip", 0.45, 0.6, 1.0, 0.1],
			["T", "na", "B", "belly", 0.2, 0.2, 1.0, 0.25]],
		"sq": {"A": {"rot": 5.0}, "D": {"torso": 3.0}},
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
	"kimura_t": {"g": "lateral", "att": "T",
		"T": [[0.25, {"torso": 62.0, "head": 16.0}], [0.55, {"torso": 54.0}]],
		"B": [[0.25, {"rot": 84.0, "head": 28.0, "fa_s": 30.0, "fa_e": 70.0, "nl_h": 58.0, "nl_k": 100.0, "fl_h": 30.0, "fl_k": 70.0}], [0.55, {"rot": 78.0}]],
		"grab": [["B", "na", "B", "belly", -0.1, 0.75, 1.0, 0.12], ["T", "na", "B", "na_wr", 0.0, 0.0, 1.0, 0.2], ["T", "fa", "B", "na_wr", -0.2, 0.1, 1.0, 0.2]],
		"sq": {"A": {"torso": -6.0}, "D": {"nl_h": 8.0}},
		"tap": ["fa", "mat", "hip", -0.7, 0.0],
		"draw": [["B", 1], ["T", 1], ["B", 3], ["T", 3]]},
	# Kimura da guarda: senta de lado, trava o braço dele em L e roda para trás das costas.
	"kimura_b": {"g": "guarda", "att": "B",
		"B": [[0.25, {"rot": 58.0, "torso": 6.0, "head": 20.0, "nl_h": 50.0, "nl_k": 50.0, "fl_h": 40.0, "fl_k": 44.0}], [0.55, {"rot": 66.0}]],
		"T": [[0.25, {"px": 1.3, "torso": 70.0, "head": 24.0, "fa_s": 46.0, "fa_e": 60.0, "nl_h": 45.0, "nl_k": 135.0, "fl_h": 30.0, "fl_k": 120.0}], [0.55, {"torso": 80.0}]],
		"grab": [["T", "na", "T", "back", 0.25, 0.4, -1.0, 0.15], ["B", "na", "T", "na_wr", 0.0, 0.0, 1.0, 0.22], ["B", "fa", "T", "na_el", 0.0, 0.1, 1.0, 0.22],
			["B", "nl", "T", "hip", 0.2, 0.55, 1.0, 0.1], ["B", "fl", "T", "hip", 0.45, 0.6, 1.0, 0.1]],
		"sq": {"A": {"rot": 4.0}, "D": {"torso": 4.0}},
		"tap": ["fa", "mat", "sh", -0.2, 0.0],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
	# Americana: braço dele dobrado em L com a mão na lona ao lado da cabeça, cotovelo arrastado para o quadril.
	"americana": {"g": "lateral", "att": "T",
		"T": [[0.25, {"torso": 76.0, "head": 14.0}]],
		"B": [[0.25, {"rot": 88.0, "head": 12.0, "fa_s": 40.0, "fa_e": 70.0, "nl_h": 58.0, "nl_k": 100.0, "fl_h": 30.0, "fl_k": 70.0}]],
		"grab": [["B", "na", "B", "crown", -0.55, -0.1, -1.0, 0.12], ["T", "na", "B", "na_wr", 0.0, 0.0, 1.0, 0.2], ["T", "fa", "B", "na_el", 0.0, -0.1, 1.0, 0.2],
			["B", "fa", "T", "chin", 0.1, 0.0, 1.0, 0.25]],
		"sq": {"A": {"torso": 3.0}, "D": {"nl_h": 8.0}},
		"tap": ["fa", "T", "back", 0.0, 0.1],
		"draw": [["B", 1], ["T", 1], ["B", 3], ["T", 3]]},
	# Katagatame: o braço dele atravessado no próprio pescoço, cabeça na lona ao lado e o peso todo no ombro.
	"katagatame": {"g": "lateral", "att": "T",
		"T": [[0.25, {"px": 0.3, "sit": 0.0, "y": 0.0, "torso": 84.0, "head": 4.0, "nl_h": -62.0, "nl_k": 8.0, "fl_h": -40.0, "fl_k": 60.0, "zz": 0.8}]],
		"B": [[0.25, {"rot": 90.0, "head": -6.0, "na_s": 168.0, "na_e": 36.0, "fa_s": 50.0, "fa_e": 60.0, "nl_h": 55.0, "nl_k": 100.0, "fl_h": 30.0, "fl_k": 70.0}]],
		"grab": [["T", "na", "B", "nape", -0.3, -0.1, 1.0, 0.15], ["T", "fa", "B", "crown", -0.3, -0.2, 1.0, 0.15], ["B", "fa", "T", "belly", 0.0, 0.0, 1.0, 0.25]],
		"sq": {"A": {"torso": 3.0}, "D": {"nl_h": 8.0}},
		"tap": ["fa", "T", "back", 0.0, 0.1],
		"draw": [["B", 0], ["T", 0]]},
	# D'arce no chão: ele de lado, o braço entra por baixo da axila e fecha no pescoço com o braço dele dentro.
	"darce": {"g": "meia", "att": "T",
		"T": [[0.25, {"px": 1.0, "sit": 0.0, "torso": 76.0, "head": 6.0, "nl_h": -58.0, "nl_k": 10.0, "fl_h": -36.0, "fl_k": 50.0, "zz": -0.4}]],
		"B": [[0.25, {"rot": 72.0, "torso": 16.0, "head": 50.0, "na_s": 122.0, "na_e": 64.0, "fa_s": 50.0, "fa_e": 70.0, "nl_h": 60.0, "nl_k": 90.0, "fl_h": 40.0, "fl_k": 80.0}]],
		"grab": [["T", "na", "B", "nape", -0.3, -0.15, -1.0, 0.15], ["T", "fa", "T", "na_wr", -0.1, 0.1, 1.0, 0.2], ["B", "fa", "T", "hip", 0.0, 0.2, 1.0, 0.25]],
		"sq": {"A": {"torso": 4.0}, "D": {"head": 6.0}},
		"tap": ["fa", "T", "back", 0.0, 0.1],
		"draw": [["T", 1], ["B", 0], ["T", 3]]},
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
			[0.62, {"px": 3.3, "sit": 1.0, "rot": -80.0, "torso": 0.0, "head": 20.0, "nl_h": 56.0, "nl_k": 76.0, "fl_h": 30.0, "fl_k": 44.0}]],
		"B": [[0.3, {"px": -1.5, "sit": 0.0, "rot": 0.0, "torso": 84.0, "head": 34.0, "na_s": 30.0, "na_e": 40.0, "fa_s": 10.0, "fa_e": 20.0,
				"nl_h": 52.0, "nl_k": 142.0, "fl_h": 40.0, "fl_k": 130.0}],
			[0.62, {"px": -1.6, "sit": 1.0, "rot": -82.0, "torso": 0.0, "head": 30.0, "na_s": 176.0, "na_e": 4.0, "fa_s": 168.0, "fa_e": 24.0, "nl_h": 30.0, "nl_k": 60.0, "fl_h": 8.0, "fl_k": 20.0}]],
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
		"T": [[0.3, {"px": 1.35, "x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "rot": 46.0, "torso": 0.0, "head": 20.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0,
				"na_s": 30.0, "na_e": 80.0, "fa_s": 40.0, "fa_e": 70.0, "nl_h": 60.0, "nl_k": 70.0, "fl_h": 30.0, "fl_k": 40.0}],
			[0.6, {"rot": 58.0, "tw": 30.0}]],
		"B": [[0.3, {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "rot": 34.0, "torso": 0.0, "head": 24.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0,
				"na_s": 60.0, "na_e": 30.0, "fa_s": -20.0, "fa_e": 20.0, "nl_h": 70.0, "nl_k": 70.0, "fl_h": 100.0, "fl_k": 100.0}],
			[0.6, {"rot": 26.0}]],
		"grab": [["B", "nl", "T", "belly", 0.25, 0.1, -1.0, 0.15], ["T", "na", "B", "nl_an", 0.0, 0.1, 1.0, 0.22], ["T", "fa", "B", "nl_an", 0.1, -0.1, 1.0, 0.22],
			["T", "nl", "B", "belly", 0.1, 0.3, -1.0, 0.2], ["T", "fl", "B", "hip", -0.5, 0.0, -1.0, 0.2], ["B", "na", "T", "na_wr", 0.0, 0.1, 1.0, 0.3]],
		"sq": {"A": {"rot": 4.0, "tw": 12.0}, "D": {"rot": -4.0}},
		"tap": ["fa", "mat", "hip", -0.8, 0.0],
		"draw": [["B", 5], ["T", 5], ["B", 4], ["T", 2], ["B", 3]]},
	# Chave de joelho: abraça a perna inteira no peito, quadril em cima do joelho, e arqueia.
	"knee_t": {"g": "meia", "att": "T", "mirror": "knee_b",
		"T": [[0.3, {"px": 1.55, "x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "rot": 66.0, "torso": 0.0, "head": 24.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0,
				"na_s": 30.0, "na_e": 80.0, "fa_s": 40.0, "fa_e": 70.0, "nl_h": 40.0, "nl_k": 60.0, "fl_h": 20.0, "fl_k": 50.0}],
			[0.6, {"rot": 88.0}]],
		"B": [[0.3, {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "rot": 40.0, "torso": 0.0, "head": 24.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0,
				"na_s": 70.0, "na_e": 20.0, "fa_s": -20.0, "fa_e": 20.0, "nl_h": 70.0, "nl_k": 10.0, "fl_h": 96.0, "fl_k": 100.0}],
			[0.6, {"rot": 30.0}]],
		"grab": [["B", "nl", "T", "sh", 0.2, 0.25, -1.0, 0.15], ["T", "na", "B", "nl_an", -0.5, 0.0, 1.0, 0.22], ["T", "fa", "B", "nl_an", -0.2, 0.1, 1.0, 0.22],
			["T", "nl", "B", "hip", -0.1, 0.55, -1.0, 0.2], ["T", "fl", "B", "hip", -0.5, 0.05, -1.0, 0.2], ["B", "na", "T", "nl_kn", 0.0, 0.2, 1.0, 0.3]],
		"sq": {"A": {"rot": 6.0}, "D": {"rot": -4.0}},
		"tap": ["fa", "mat", "hip", -0.8, 0.0],
		"draw": [["B", 5], ["T", 5], ["B", 4], ["T", 2], ["B", 3]]},
	# Botinha: o pé dele na axila, antebraço por baixo do tendão, e deita para trás esticando o quadril.
	"foot_t": {"g": "meia", "att": "T", "mirror": "foot_b",
		"T": [[0.3, {"px": 2.0, "x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "rot": 50.0, "torso": 0.0, "head": 24.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0,
				"na_s": 30.0, "na_e": 80.0, "fa_s": 40.0, "fa_e": 70.0, "nl_h": 60.0, "nl_k": 50.0, "fl_h": 30.0, "fl_k": 40.0}],
			[0.6, {"rot": 82.0}]],
		"B": [[0.3, {"x": 0.0, "y": 0.0, "crouch": 0.0, "sit": 1.0, "rot": 30.0, "torso": 0.0, "head": 24.0, "tw": 0.0, "zz": 0.0, "lz": 0.0, "az": 0.0,
				"na_s": 80.0, "na_e": 20.0, "fa_s": -20.0, "fa_e": 20.0, "nl_h": 70.0, "nl_k": 10.0, "fl_h": 104.0, "fl_k": 100.0}],
			[0.6, {"rot": 20.0}]],
		"grab": [["B", "nl", "T", "sh", 0.05, -0.3, -1.0, 0.15], ["T", "na", "B", "nl_an", -0.1, -0.15, 1.0, 0.22], ["T", "fa", "B", "nl_an", -0.25, 0.0, 1.0, 0.22],
			["T", "nl", "B", "belly", 0.0, 0.35, -1.0, 0.2], ["T", "fl", "B", "hip", -0.3, 0.0, -1.0, 0.2], ["B", "na", "T", "nl_kn", 0.2, 0.2, 1.0, 0.3]],
		"sq": {"A": {"rot": 6.0}, "D": {"rot": -4.0}},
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
	"ezekiel_t": {"g": "montada", "att": "T",
		"T": [[0.25, {"px": -0.9, "torso": 58.0, "head": 18.0}], [0.55, {"torso": 66.0}]],
		"B": [[0.25, {"head": 4.0, "nl_h": 60.0, "nl_k": 100.0, "fl_h": 34.0, "fl_k": 70.0}]],
		"grab": [["T", "fa", "B", "nape", -0.1, -0.1, 1.0, 0.15], ["T", "na", "B", "chin", 0.1, -0.05, 1.0, 0.15], ["B", "na", "T", "na_el", 0.0, 0.0, -1.0, 0.25], ["B", "fa", "T", "belly", 0.0, 0.0, -1.0, 0.25]],
		"sq": {"A": {"torso": 4.0}, "D": {"nl_h": 10.0}},
		"tap": ["fa", "T", "back", 0.0, 0.1],
		"draw": [["B", 1], ["T", 0], ["B", 3]]},
	# Ezequiel da guarda: quebra a postura, um braço na nuca e o outro punho na garganta.
	"ezekiel_b": {"g": "guarda", "att": "B",
		"B": [[0.25, {"rot": 84.0, "head": 34.0, "nl_h": 50.0, "nl_k": 50.0, "fl_h": 40.0, "fl_k": 44.0}]],
		"T": [[0.25, {"px": 1.5, "torso": 80.0, "head": 20.0, "na_s": 20.0, "na_e": 30.0, "fa_s": 30.0, "fa_e": 40.0, "nl_h": 55.0, "nl_k": 145.0, "fl_h": 40.0, "fl_k": 130.0}]],
		"grab": [["B", "fa", "T", "nape", 0.0, 0.1, 1.0, 0.15], ["B", "na", "T", "chin", 0.0, 0.0, 1.0, 0.15],
			["B", "nl", "T", "hip", 0.2, 0.55, 1.0, 0.1], ["B", "fl", "T", "hip", 0.45, 0.6, 1.0, 0.1], ["T", "na", "B", "belly", 0.2, 0.2, 1.0, 0.25]],
		"sq": {"A": {"head": 4.0}, "D": {"torso": 3.0}},
		"tap": ["fa", "mat", "sh", -0.3, 0.0],
		"draw": [["B", 5], ["T", 0], ["B", 2]]},
}


static var _all := {}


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


## A cena no instante `p` (0 a 1): poses completas de T e B (com "px" e "f") e a ordem do desenho.
## `g` é a posição de chão de onde ela parte. `lock`: encaixou (fica até o fim); sem encaixar, ela
## desfaz no final.
static func eval(key: String, p: float, g: String, lock: bool) -> Dictionary:
	var sc: Dictionary = all()[key]
	var pair := FightStage2D.ground_pair(g)
	var out := {"draw": sc["draw"], "grab": sc.get("grab", []), "att": sc["att"], "sq": sc.get("sq", {}), "tap": sc.get("tap", [])}
	for role: String in ["T", "B"]:
		var base: Dictionary = (pair[role] as Dictionary).duplicate()
		base["px"] = float(pair["off"]) if role == "T" else 0.0
		base["f"] = float(pair["tf"]) if role == "T" else 1.0
		var prev := base
		var prev_t := 0.0
		var cur := base
		for kf: Array in sc[role]:
			var nxt := prev.duplicate()
			nxt.merge(kf[1] as Dictionary, true)
			var t := float(kf[0])
			if p < t:
				if is_equal_approx(float(prev["f"]), float(nxt["f"])):
					var u := smoothstep(0.0, 1.0, clampf((p - prev_t) / maxf(0.001, t - prev_t), 0.0, 1.0))
					cur = {}
					for k: String in nxt:
						cur[k] = lerpf(float(prev.get(k, nxt[k])), float(nxt[k]), u)
					cur["f"] = prev["f"]
				else:
					cur = prev
				break
			prev = nxt
			prev_t = t
			cur = nxt
		out[role] = cur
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
static func apply_grab(who: Dictionary, gr: Array, e: float, k: float) -> void:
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
	if String(gr[2]) == "mat":
		# Na lona, na altura da junta dele mesmo.
		P = Vector2((jr[String(gr[3])] as Vector2).x + float(gr[4]) * e, -float(gr[5]) - 0.12)
	else:
		P = (joints_of(who[String(gr[2])])[String(gr[3])] as Vector2) + Vector2(float(gr[4]) * e, -float(gr[5]))
	var R: Vector2 = jr["sh"] if arm else jr["hip"]
	var l1 := (Rig2D.L_UARM if arm else Rig2D.L_THIGH) * Uh
	var l2 := (Rig2D.L_FARM if arm else Rig2D.L_SHIN) * Uh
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
