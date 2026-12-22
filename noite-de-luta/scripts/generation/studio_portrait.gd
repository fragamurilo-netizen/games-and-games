extends RefCounted
## Retrato de mídia esportiva. Cada parte usa o seu próprio sistema local de
## coordenadas. O genoma define a forma, além das regiões selecionadas nas fotos.
## Os dados de cada atleta são calculados só quando entra na fila de Portraits.

const SHADER := preload("res://assets/portrait/studio/composite.gdshader")
# Escala em relação às medidas da cabeça e margem superior no quadrado.
# O estúdio usa a transformação inversa para compor com o corpo inteiro.
const FRAMING := Vector2(0.827, 0.049)
const TORSO := "res://assets/portrait/poses/athletic.png"
# As pranchas por sexo dividem uma de anatomia com níveis de detalhe.
static func texture_bytes(pages: int) -> int:
	if pages <= 0:
		return 0
	return 1254 * 1254 * 4 * pages + ceili(1254 * 1254 * 16.0 / 3.0)

const PAGES := [
	["res://assets/portrait/studio/m1.png", "res://assets/portrait/studio/m2.png", "res://assets/portrait/studio/m3.png", "res://assets/portrait/studio/m4.png", "res://assets/portrait/studio/m5.png", "res://assets/portrait/studio/m6.png", "res://assets/portrait/studio/m7.png"],
	["res://assets/portrait/studio/w1.png", "res://assets/portrait/studio/w2.png", "res://assets/portrait/studio/w3.png", "res://assets/portrait/studio/w4.png", "res://assets/portrait/studio/w5.png", "res://assets/portrait/studio/w6.png", "res://assets/portrait/studio/w7.png"],
]
# A posição no catálogo é permanente. IDs 0–35 continuam a apontar
# para as mesmas peças em saves anteriores ao terceiro par de pranchas.
const CLASSIC := [
	[0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17],
	[18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35],
]
const SOURCES := [
	CLASSIC[0] + [
		36, 37, 38, 39, 40, 41, 42, 43, 44,
		54, 55, 56, 57, 58, 59, 60, 61, 62,
		72, 73, 74, 75, 76, 77, 78, 79, 80,
		90, 91, 92, 93, 94, 95, 96, 97, 98,
		108, 109, 110, 111, 112, 113, 114, 115, 116,
	],
	CLASSIC[1] + [
		45, 46, 47, 48, 49, 50, 51, 52, 53,
		63, 64, 65, 66, 67, 68, 69, 70, 71,
		81, 82, 83, 84, 85, 86, 87, 88, 89,
		99, 100, 101, 102, 103, 104, 105, 106, 107,
		117, 118, 119, 120, 121, 122, 123, 124, 125,
	],
]


static func sources(fem: bool, expanded := true) -> Array:
	return SOURCES[int(fem)] if expanded else CLASSIC[int(fem)]


static func _page(i: int) -> int:
	return 2 + (i - 36) / 18 if i >= 36 else (i % 18) / 9


# Centro dos olhos x/y, meia distância interpupilar, alturas do nariz,
# boca e queixo, pigmentação, barba, cabelo, linha do cabelo, cor média
# das bochechas, topo e base do recorte e as duas larguras da testa
# 47 pixels acima das pupilas. Tudo em pixels na prancha de origem.
const LANDMARKS := [
	# Atletas masculinos
	[206, 161, 43, 220, 255, 324, 2, 0, 2, 68, "c89481", 5, 415, 109, 104],
	[628, 170, 41, 225, 260, 327, 3, 0, 1, 84, "d09c89", 5, 415, 123, 116],
	[1047, 155, 44, 211, 251, 322, 8, 1, 0, 0, "825b50", 16, 415, 101, 97],
	[208, 577, 44, 626, 667, 746, 4, 1, 3, 488, "c78d77", 421, 832, 123, 120],
	[630, 580, 44, 631, 667, 739, 5, 0, 3, 511, "c58d74", 422, 831, 129, 119],
	[1046, 578, 43, 632, 668, 746, 1, 2, 5, 492, "d29d8a", 422, 831, 119, 114],
	[210, 993, 45, 1049, 1087, 1195, 1, 2, 0, 0, "d29e94", 843, 1252, 115, 110],
	[623, 999, 46, 1049, 1091, 1184, 7, 1, 3, 902, "976758", 835, 1252, 128, 127],
	[1047, 993, 46, 1056, 1094, 1175, 3, 1, 1, 902, "cfa08e", 839, 1252, 125, 117],
	[217, 156, 40, 211, 247, 310, 1, 0, 5, 69, "cb978c", 9, 414, 98, 89],
	[630, 133, 41, 179, 217, 331, 3, 2, 0, 0, "cf9886", 19, 414, 96, 85],
	[1044, 150, 43, 199, 239, 322, 8, 2, 4, 50, "906050", 7, 414, 109, 102],
	[213, 578, 39, 630, 668, 747, 5, 0, 3, 490, "c38c79", 428, 832, 116, 110],
	[634, 587, 44, 641, 677, 746, 2, 1, 2, 519, "cb9a8e", 420, 832, 134, 127],
	[1054, 584, 42, 641, 677, 753, 3, 1, 1, 536, "d19f91", 422, 832, 124, 107],
	[221, 997, 44, 1051, 1091, 1166, 4, 0, 3, 900, "d29d8c", 848, 1253, 112, 108],
	[634, 987, 43, 1038, 1073, 1158, 2, 2, 0, 0, "cd9b8f", 852, 1253, 114, 98],
	[1049, 993, 43, 1044, 1077, 1168, 4, 1, 3, 902, "cf998a", 847, 1253, 115, 111],
	# Atletas femininas
	[214, 177, 42, 236, 270, 327, 2, 0, 2, 78, "c89580", 3, 408, 103, 104],
	[634, 175, 42, 237, 272, 329, 3, 0, 1, 127, "ca9a83", 10, 408, 111, 105],
	[1044, 174, 43, 228, 269, 326, 8, 0, 4, 77, "9a6b5b", 12, 408, 112, 105],
	[209, 594, 41, 645, 683, 743, 4, 0, 3, 505, "bd866d", 417, 826, 113, 108],
	[631, 593, 43, 650, 684, 741, 5, 0, 2, 507, "c6917a", 427, 826, 114, 112],
	[1047, 584, 41, 641, 677, 740, 1, 0, 5, 484, "d0a390", 418, 826, 109, 109],
	[217, 992, 42, 1046, 1081, 1150, 2, 0, 5, 900, "cc978b", 844, 1251, 116, 117],
	[629, 1014, 44, 1062, 1099, 1160, 6, 0, 3, 914, "be876b", 835, 1251, 153, 149],
	[1048, 992, 43, 1057, 1096, 1150, 3, 0, 4, 899, "d2a394", 844, 1250, 121, 115],
	[212, 161, 42, 221, 255, 316, 1, 0, 5, 63, "c48f76", 4, 414, 103, 100],
	[627, 167, 42, 225, 257, 317, 3, 0, 2, 71, "c4947e", 2, 413, 110, 107],
	[1049, 172, 42, 220, 259, 323, 8, 0, 3, 72, "986b5f", 1, 412, 132, 133],
	[222, 579, 41, 636, 670, 734, 5, 0, 4, 484, "bc8874", 429, 831, 117, 111],
	[631, 583, 43, 639, 673, 733, 2, 0, 1, 518, "cca090", 420, 831, 118, 116],
	[1045, 577, 42, 635, 671, 733, 3, 0, 1, 529, "c79a88", 424, 830, 131, 135],
	[218, 1011, 42, 1068, 1103, 1166, 4, 0, 3, 915, "c5937c", 845, 1252, 117, 126],
	[632, 1008, 42, 1064, 1100, 1155, 1, 0, 5, 914, "c6998a", 845, 1253, 114, 109],
	[1048, 1001, 41, 1056, 1092, 1156, 4, 0, 2, 915, "c49581", 841, 1252, 110, 109],
	# m3.png
	[211, 154, 43, 202, 241, 319, 9, 0, 0, 0, "96695a", 18, 414, 107, 102],
	[629, 141, 44, 197, 239, 313, 6, 0, 0, 0, "b37d65", 12, 414, 102, 96],
	[1045, 140, 45, 189, 230, 311, 8, 1, 0, 0, "a37461", 16, 414, 105, 99],
	[216, 583, 45, 635, 675, 748, 9, 0, 3, 492, "866055", 423, 832, 116, 110],
	[631, 580, 44, 632, 670, 751, 6, 2, 3, 488, "b47f68", 421, 832, 126, 120],
	[1048, 571, 44, 632, 671, 744, 3, 0, 1, 477, "c99887", 424, 832, 113, 108],
	[219, 999, 43, 1053, 1089, 1180, 6, 2, 2, 910, "bd856d", 839, 1253, 131, 116],
	[630, 995, 44, 1048, 1085, 1162, 1, 1, 5, 913, "c58f7e", 844, 1253, 112, 109],
	[1054, 993, 44, 1054, 1093, 1173, 4, 1, 2, 899, "c6937e", 837, 1253, 126, 119],
	# w3.png
	[221, 170, 46, 225, 265, 331, 8, 0, 4, 47, "a26e5b", 2, 415, 114, 107],
	[628, 170, 45, 232, 270, 331, 1, 0, 5, 46, "c2907f", 2, 415, 112, 109],
	[1044, 172, 42, 237, 274, 336, 3, 0, 2, 56, "bf907a", 1, 415, 115, 110],
	[218, 584, 42, 652, 683, 743, 5, 0, 2, 497, "b47e65", 419, 833, 114, 108],
	[634, 589, 46, 645, 686, 746, 7, 0, 3, 466, "9f6952", 417, 833, 116, 115],
	[1049, 582, 45, 641, 677, 745, 1, 0, 4, 476, "c79888", 419, 833, 116, 112],
	[219, 1001, 44, 1058, 1099, 1168, 4, 0, 2, 889, "ba856c", 837, 1253, 118, 114],
	[633, 1003, 43, 1064, 1105, 1172, 3, 0, 2, 893, "c38d78", 837, 1253, 121, 109],
	[1051, 1000, 48, 1052, 1092, 1163, 8, 0, 4, 878, "9a6c5e", 836, 1253, 132, 124],
	# m4.png
	[213, 169, 43, 221, 259, 336, 2, 1, 1, 68, "c49081", 19, 414, 110, 104],
	[630, 163, 43, 226, 261, 329, 3, 0, 2, 80, "c18c77", 7, 414, 125, 121],
	[1048, 151, 47, 200, 243, 343, 9, 2, 1, 51, "996c5e", 20, 414, 109, 103],
	[212, 577, 45, 636, 673, 751, 1, 0, 0, 0, "c28f83", 432, 832, 111, 104],
	[629, 575, 46, 624, 666, 755, 5, 1, 3, 486, "b7816a", 430, 832, 118, 110],
	[1053, 576, 45, 630, 670, 751, 3, 1, 1, 489, "cea193", 426, 832, 122, 113],
	[216, 1004, 46, 1061, 1096, 1173, 5, 1, 2, 912, "b7836e", 843, 1253, 127, 123],
	[629, 990, 46, 1050, 1087, 1183, 4, 2, 0, 0, "c48d81", 854, 1253, 118, 112],
	[1051, 1008, 45, 1069, 1107, 1182, 3, 1, 1, 918, "c08f7d", 847, 1253, 117, 109],
	# w4.png
	[214, 166, 43, 226, 264, 339, 4, 0, 4, 50, "ba856f", 2, 415, 123, 119],
	[630, 164, 47, 224, 264, 334, 2, 0, 4, 48, "c6998a", 3, 415, 118, 115],
	[1047, 169, 46, 236, 271, 331, 7, 0, 4, 42, "a6745f", 5, 414, 119, 118],
	[218, 584, 47, 651, 686, 754, 3, 0, 4, 475, "bd8b79", 419, 832, 130, 122],
	[628, 593, 46, 658, 698, 770, 2, 0, 2, 478, "c69c8f", 418, 832, 125, 125],
	[1048, 591, 50, 654, 696, 773, 7, 0, 3, 467, "9e6b59", 418, 832, 131, 127],
	[218, 1013, 47, 1075, 1113, 1179, 1, 0, 5, 894, "bf9485", 838, 1253, 133, 122],
	[631, 1007, 48, 1066, 1107, 1185, 4, 0, 2, 886, "b27b67", 836, 1253, 130, 124],
	[1048, 1009, 49, 1089, 1123, 1188, 3, 0, 4, 888, "bf9184", 837, 1253, 132, 127],
	# m5.png
	[213, 170, 44, 223, 261, 329, 9, 1, 3, 72, "8b6457", 8, 414, 108, 103],
	[627, 167, 44, 220, 258, 332, 1, 0, 5, 81, "c68e7e", 13, 414, 114, 111],
	[1049, 145, 46, 208, 248, 335, 4, 1, 0, 0, "c69687", 17, 414, 109, 105],
	[217, 583, 45, 648, 679, 775, 6, 2, 2, 498, "aa7b67", 423, 832, 121, 112],
	[629, 583, 46, 633, 675, 756, 5, 0, 1, 500, "be8771", 425, 832, 116, 108],
	[1049, 573, 46, 642, 679, 751, 4, 2, 0, 0, "c08f7c", 428, 832, 110, 103],
	[216, 1001, 45, 1064, 1101, 1172, 4, 1, 1, 911, "c89680", 844, 1253, 116, 115],
	[627, 999, 46, 1061, 1099, 1166, 7, 0, 4, 889, "a5725b", 840, 1253, 116, 113],
	[1052, 995, 45, 1052, 1088, 1189, 2, 2, 5, 905, "c59386", 841, 1253, 123, 117],
	# w5.png
	[223, 164, 42, 228, 268, 329, 3, 0, 4, 51, "bc907b", 7, 415, 117, 116],
	[629, 166, 48, 217, 259, 331, 9, 0, 3, 48, "7c5b54", 4, 414, 121, 119],
	[1046, 163, 42, 235, 266, 327, 2, 0, 4, 50, "bd8c79", 2, 413, 116, 114],
	[223, 579, 45, 641, 680, 751, 5, 0, 2, 479, "bc8775", 421, 831, 124, 117],
	[631, 576, 46, 634, 671, 740, 1, 0, 4, 470, "c5998c", 421, 831, 118, 116],
	[1050, 574, 44, 647, 675, 735, 5, 0, 4, 481, "a2735f", 419, 831, 111, 115],
	[226, 998, 47, 1060, 1100, 1160, 6, 0, 4, 869, "ac7a62", 836, 1253, 119, 111],
	[632, 997, 48, 1073, 1105, 1171, 2, 0, 5, 884, "bc8d7d", 839, 1253, 114, 113],
	[1050, 994, 45, 1060, 1097, 1169, 4, 0, 4, 879, "be8c7b", 836, 1253, 119, 113],
	# m6.png
	[211, 160, 43, 211, 249, 344, 5, 1, 1, 61, "b77f6a", 19, 414, 112, 107],
	[630, 165, 43, 225, 262, 337, 4, 2, 1, 68, "bc8771", 18, 414, 117, 106],
	[1049, 156, 44, 209, 248, 326, 1, 0, 5, 58, "c49183", 10, 414, 111, 106],
	[214, 567, 47, 635, 675, 758, 4, 0, 0, 0, "c38e79", 426, 832, 112, 104],
	[629, 579, 48, 632, 675, 761, 8, 1, 1, 481, "976655", 427, 832, 114, 108],
	[1049, 575, 46, 637, 671, 771, 3, 2, 3, 502, "c69384", 421, 832, 125, 121],
	[215, 1000, 47, 1059, 1098, 1176, 3, 1, 3, 907, "c58d7b", 843, 1253, 120, 111],
	[628, 991, 47, 1053, 1095, 1167, 9, 1, 0, 0, "8d6255", 844, 1253, 112, 108],
	[1057, 1003, 44, 1058, 1097, 1172, 5, 0, 2, 902, "c7917b", 839, 1253, 132, 117],
	# w6.png
	[215, 165, 45, 238, 271, 333, 3, 0, 4, 47, "bc8b74", 4, 416, 117, 117],
	[628, 171, 46, 235, 273, 336, 5, 0, 4, 52, "bc8671", 0, 416, 119, 117],
	[1049, 171, 47, 237, 269, 337, 2, 0, 2, 60, "b98978", 4, 416, 121, 118],
	[215, 589, 49, 657, 692, 756, 9, 0, 1, 468, "885e4f", 420, 832, 122, 117],
	[628, 577, 45, 638, 680, 755, 4, 0, 2, 477, "bf8772", 423, 832, 122, 122],
	[1052, 585, 47, 658, 692, 758, 1, 0, 4, 458, "bc8c7b", 419, 832, 122, 117],
	[219, 1013, 44, 1088, 1121, 1180, 3, 0, 2, 885, "c6937e", 836, 1253, 122, 114],
	[630, 1006, 48, 1069, 1109, 1180, 5, 0, 4, 882, "ae7863", 836, 1253, 119, 118],
	[1052, 1002, 46, 1075, 1109, 1177, 3, 0, 2, 888, "ba8773", 835, 1253, 124, 123],
	# m7.png
	[216, 157, 46, 206, 249, 341, 7, 2, 4, 54, "a17061", 14, 414, 114, 107],
	[628, 150, 46, 210, 243, 346, 2, 2, 0, 0, "c39081", 18, 414, 105, 101],
	[1048, 164, 44, 222, 257, 330, 4, 0, 2, 82, "c89582", 5, 414, 120, 117],
	[218, 579, 45, 642, 680, 751, 3, 1, 1, 480, "c59383", 426, 832, 112, 106],
	[629, 579, 45, 635, 673, 751, 2, 1, 5, 489, "c28c7a", 423, 832, 115, 111],
	[1049, 577, 50, 632, 677, 749, 9, 0, 0, 0, "81625c", 425, 832, 118, 110],
	[218, 998, 45, 1061, 1097, 1190, 4, 2, 3, 898, "c5917d", 839, 1253, 122, 120],
	[629, 995, 49, 1046, 1090, 1171, 5, 1, 3, 902, "b8836f", 839, 1253, 118, 114],
	[1047, 994, 49, 1053, 1093, 1180, 2, 1, 1, 899, "c18f83", 841, 1253, 121, 112],
	# w7.png
	[214, 172, 45, 233, 268, 329, 1, 0, 5, 67, "c59381", 5, 416, 110, 105],
	[628, 164, 43, 228, 259, 336, 5, 0, 4, 50, "be866f", 6, 415, 121, 121],
	[1048, 165, 46, 226, 267, 326, 7, 0, 4, 45, "95644e", 2, 415, 115, 110],
	[220, 582, 43, 653, 686, 744, 6, 0, 2, 487, "a56f53", 421, 833, 115, 106],
	[630, 576, 47, 645, 677, 746, 2, 0, 5, 479, "c59583", 419, 832, 116, 111],
	[1048, 582, 44, 642, 680, 744, 3, 0, 4, 461, "c9967f", 419, 832, 123, 119],
	[216, 1002, 47, 1058, 1102, 1174, 9, 0, 1, 887, "7b5547", 838, 1253, 117, 111],
	[627, 1004, 45, 1066, 1106, 1170, 2, 0, 2, 892, "bb8a77", 837, 1253, 115, 113],
	[1047, 996, 46, 1064, 1103, 1177, 3, 0, 2, 884, "cc9e91", 837, 1253, 119, 116],
]

# Meia largura em pixels na base do maxilar. Tranças e mechas que
# passam à frente do pescoço não entram na medida.
const NECK_HALF := [
	89, 92, 88, 103, 94, 94, 105, 109, 102,
	82, 99, 93, 104, 97, 97, 92, 103, 99,
	83, 77, 80, 82, 80, 79, 83, 84, 80,
	80, 79, 80, 85, 81, 81, 80, 79, 81,
	100, 90, 98, 95, 98, 98, 96, 98, 93,
	86, 78, 76, 74, 79, 87, 83, 90, 87,
	102, 92, 103, 103, 103, 102, 98, 106, 100,
	91, 88, 74, 101, 90, 107, 86, 94, 93,
	95, 96, 104, 100, 104, 98, 96, 95, 107,
	81, 95, 78, 88, 92, 82, 80, 91, 104,
	110, 98, 102, 102, 104, 105, 97, 97, 99,
	77, 84, 88, 74, 97, 85, 81, 91, 89,
	106, 104, 94, 99, 102, 99, 104, 100, 109,
	79, 97, 74, 77, 90, 80, 101, 80, 97,
]

# Medidas no centro da garganta, 22 a 42 px abaixo da ponta do
# queixo. A pele do ombro usa o mesmo balanço de branco da garganta.
const THROAT := [
	"936e5e","8f6852","42281d","986952","845943","af877e","8b6a5f","5e3c29","97725a",
	"a27d6d","9f7860","4f3125","8a5f49","926955","9a735d","996e59","9a7566","9c735f",
	"8f6e59","936f55","4f3220","916a50","886349","9f7d70","a27a68","815a41","805d45",
	"8b6a52","967053","4d3325","886148","9b7864","946e53","946f56","947566","89654d",
	"4c3226", "76503b", "583b2d", "473026", "6c4734", "966e58", "78513b", "9d786f", "926d58",
	"633d28", "9d7562", "90694d", "895939", "72482a", "9d745e", "8f6141", "9e7154", "623e2c",
	"8a6757", "86614b", "563a2c", "997467", "825a41", "997563", "7f5741", "87604c", "936e5b",
	"9b6f53", "906e5d", "775038", "86634b", "a07a60", "6f4933", "987563", "946a4f", "8f6b56",
	"513729", "a67d6f", "8f6950", "6f4b33", "8f654c", "96715c", "96715a", "754f3a", "9c796e",
	"a27d64", "3c2820", "96725c", "8a5e41", "9b7a6b", "886146", "825a3e", "997664", "875f45",
	"6e4c36", "805b46", "957061", "956b55", "613f2d", "906d5c", "8c644e", "614133", "94684f",
	"99735b", "8a5d42", "926f5b", "56392a", "916348", "977361", "a27a61", "8b5d42", "9a745f",
	"614131", "8b695b", "8c6755", "936c57", "9e766a", "47332b", "9b725c", "875f48", "906c60",
	"997864", "8c6143", "5e3d27", "825738", "a47c62", "a37657", "4d3325", "94705a", "986f54",
]
# Tranças que passam sobre o trapézio. Início à esquerda e à direita,
# distância ao eixo na base da ficha e meia largura do feixe.
const BRAIDS := {
	24: Vector4(105, 106, 122, 13),
	26: Vector4(106, 104, 126, 19),
	30: Vector4(110, 105, 121, 16),
	34: Vector4(104, 103, 121, 15),
}

enum { CX, EYE_Y, IPD, NOSE, MOUTH, CHIN, SKIN, BEARD, HAIR, HAIRLINE, CHEEK, TOP, BOTTOM, TEMPLE_L, TEMPLE_R }
enum { SHAVED, SHORT, BRUSHED, CURLY, BRAIDED, FAIR }


## A foto salva tem prioridade na ficha. Sem foto, a origem do
## atleta não deve impor uma cabeça desenhada ao corpo do estúdio.
static func eligible(f: Fighter, look: Dictionary, real: bool) -> bool:
	if look.get("drawn_portrait", 0) == 1:
		return false
	# Os perfis do elenco podem incluir medidas e a marca de edição
	# de fábrica. Usar os dados do rosto como entrada do modo Realista.
	if real:
		return true
	if look.has("geo") or look.has("scan") or look.has("scanb") or look.has("scanh"):
		return false
	if not look.has("ed"):
		return true
	if f.look0.is_empty() or f.look0.has("ed"):
		return false
	# Não trocar de identidade quando só se editou a roupa ou o corpo.
	for key in ["hs", "hc", "bd", "sk", "ey", "gr", "bt", "er", "sc", "marks", "fx", "dna", "semente",
			"base_visual", "hair_taper", "hair_tint", "beard_edge", "beard_silver", "stubble_tone",
			"cauliflower", "fm", "deviation", "fs", "es", "ns", "mt", "cn", "ex", "bw", "lp", "sd", "mk",
			"freckle", "het", "portrait_turn", "portrait_pitch", "portrait_roll", "drawn_portrait"]:
		if look.get(key) != f.look0.get(key):
			return false
	# As medidas contínuas são lidas do genoma pelo próprio estúdio.
	# Só opções exclusivas do desenho pedem a troca de renderizador.
	for axis: String in ["density", "volume", "growth", "brow", "brow_gap", "orbit"]:
		if look.get("an_" + axis) != f.look0.get("an_" + axis):
			return false
	return true


static func _hair(f: Dictionary) -> int:
	var style := int(f.style)
	var cut: Dictionary = PortraitView.STYLE_P[style]
	if style in [FaceGen.H_BALD, FaceGen.H_BUZZ, 133] or cut.get("tx", "") == "dots":
		return SHAVED
	if cut.get("tx") in ["braid", "braid_zig", "locs"] or cut.get("bk") in ["braids", "dreads"]:
		return BRAIDED
	if cut.get("tx") in ["curl", "coil"]:
		return CURLY
	if float(f.hair.v) > 0.48:
		return FAIR
	return SHORT if cut.get("fd", 0) > 0 or cut.get("tp", 0.0) < 0.1 else BRUSHED


# Cobertura dos pelos em cada recorte, na ordem das pranchas.
# Mesmo vocabulário da pesagem e do octógono. O bigode isolado não substitui
# um rosto raspado, e as barbas cerradas preservam o volume na mandíbula.
const GROOM := [HairShape.BD_NONE, HairShape.BD_NONE, HairShape.BD_MUSTACHE,
	HairShape.BD_STUBBLE, HairShape.BD_NONE, HairShape.BD_MEDIUM,
	HairShape.BD_LONG, HairShape.BD_GOATEE, HairShape.BD_GOATEE,
	HairShape.BD_NONE, HairShape.BD_LONG, HairShape.BD_MEDIUM,
	HairShape.BD_NONE, HairShape.BD_MUSTACHE, HairShape.BD_STUBBLE,
	HairShape.BD_NONE, HairShape.BD_SHORT, HairShape.BD_GOATEE,
	# IDs 18 a 35 são das pranchas femininas originais.
	0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
	HairShape.BD_NONE, HairShape.BD_NONE, HairShape.BD_STUBBLE,
	HairShape.BD_NONE, HairShape.BD_SHORT, HairShape.BD_NONE,
	HairShape.BD_MEDIUM, HairShape.BD_SHORT, HairShape.BD_GOATEE,
	0,0,0,0,0,0,0,0,0,
	HairShape.BD_MUSTACHE, HairShape.BD_NONE, HairShape.BD_LONG,
	HairShape.BD_NONE, HairShape.BD_GOATEE, HairShape.BD_STUBBLE,
	HairShape.BD_MUSTACHE, HairShape.BD_SHORT, HairShape.BD_STUBBLE,
	0,0,0,0,0,0,0,0,0,
	HairShape.BD_MUSTACHE, HairShape.BD_NONE, HairShape.BD_GOATEE,
	HairShape.BD_LONG, HairShape.BD_NONE, HairShape.BD_SHORT,
	HairShape.BD_MUSTACHE, HairShape.BD_NONE, HairShape.BD_MEDIUM,
	0,0,0,0,0,0,0,0,0,
	HairShape.BD_GOATEE, HairShape.BD_SHORT, HairShape.BD_NONE,
	HairShape.BD_NONE, HairShape.BD_GOATEE, HairShape.BD_LONG,
	HairShape.BD_STUBBLE, HairShape.BD_MUSTACHE, HairShape.BD_NONE,
	0,0,0,0,0,0,0,0,0,
	HairShape.BD_MEDIUM, HairShape.BD_LONG, HairShape.BD_NONE,
	HairShape.BD_STUBBLE, HairShape.BD_MUSTACHE, HairShape.BD_NONE,
	HairShape.BD_MEDIUM, HairShape.BD_GOATEE, HairShape.BD_STUBBLE,
	0,0,0,0,0,0,0,0,0,
]


static func _beard_cost(target: int, crop: int) -> float:
	if target == crop:
		return 0.0
	if target <= HairShape.BD_STUBBLE:
		return 1.37 if crop <= HairShape.BD_STUBBLE else 12.0
	if target >= HairShape.BD_SHORT:
		if crop < HairShape.BD_SHORT:
			return 12.0
		# Uma barba média escura mantém mais volume numa foto de barba
		# longa do que ao baixar para o recorte rente à mandíbula.
		return 5.2 * (target - crop) if target > crop else 1.8 * (crop - target)
	if crop in [HairShape.BD_GOATEE, HairShape.BD_MUSTACHE]:
		return 3.6
	return 12.0


## Cada região tem um sorteio independente. Pele e pelos aproximam o
## contorno. Olhos e nariz continuam os mesmos ao trocar corte ou barba.
static func _parts(person: int, f: Dictionary, expanded := false) -> Vector4i:
	var fem := bool(f.fem)
	var ids := sources(fem,expanded)
	var family := _hair(f)
	var beard := HairShape.beard_profile(int(f.beard)) if not fem else HairShape.BD_NONE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "estudio"])
	var first := int(ids[0])
	var best := INF
	for i: int in ids:
		var r: Array = LANDMARKS[i]
		var diff := absf(float(r[SKIN]) - f.skin_i)
		var score := rng.randf() * 3.7 + diff * 0.59
		if expanded:
			score += maxf(0.0, diff - 1.4) * 0.55
		if not fem:
			score += _beard_cost(beard, GROOM[i])
			if i in [5, 6, 43] and float(f.beard_col.v) < 0.36:
				score += 4.1
		if i == 46 and not f.get("freckles",false):
			score += 2.15
		if r[HAIR] == FAIR and float(f.hair.v) < 0.34:
			score += 0.83
		if r[HAIR] == family:
			score -= 0.67
		if i in [13, 14, 19, 31, 32] and family == SHAVED:
			score += 12.0 # Franja cobre as sobrancelhas.
		if family == SHAVED and fem and i not in [18, 20, 28]:
			score += 10.0
		if score < best:
			best = score
			first = i
	var eye := _donor(ids, f.skin_i, rng)
	# Escolher a pálpebra pelo formato gerado e não pelo país. Nas
	# fotos de origem com a dobra menos exposta a luz é mais plana.
	if expanded and (f.get("monolid",false) or float(f.get("epicanthic",0.0)) > 0.55) and rng.randf() < 0.79:
		var lids := [23,32,47,52,67,71,81,100,105,122,125] if fem else [4,14,41,44,59,74,78,111]
		eye = _donor(lids, f.skin_i, rng)
	var nose := _donor(ids, f.skin_i, rng)
	var lips := _donor(ids, f.skin_i, rng)
	if not fem:
		# O bigode precisa permanecer contínuo sobre os cantos da boca.
		if LANDMARKS[first][BEARD] > 0:
			lips = first
		elif expanded:
			lips = _donor([0,1,4,9,12,15,36,37,39,41,55,57,73,76,79,92,93,98,110,113], f.skin_i, rng)
		else:
			lips = [0, 1, 4, 9, 12, 15][lips % 6]
	return Vector4i(first, eye, nose, lips)


## A luz de cílios e nariz tem grande contraste. Misturar fontes de
## exposição próxima evita saturar o brilho mesmo nos extremos da paleta.
static func _donor(ids: Array, shade: float, rng: RandomNumberGenerator) -> int:
	var index := 0
	for i in 12:
		index = ids[rng.randi_range(0, ids.size() - 1)]
		if absf(float(LANDMARKS[index][SKIN]) - clampf(shade, 1.0, 8.0)) < 3.4:
			break
	return index


## A trança de boxeadora tem cabelo liso na base. Ler só a textura
## descartava o penteado da testa e os dois feixes que saem da nuca.
static func _plaits(f: Dictionary) -> int:
	if not f.fem:
		return 0
	var cut: Dictionary = PortraitView.STYLE_P[int(f.style)]
	if cut.get("fr") == "dutch":
		return 1
	if cut.get("fr") == "braid_locks" or cut.get("bk") in ["braids", "dreads"]:
		return 2
	return 0


## Encaixe na testa. Manter o corte inteiro quando uma franja cobre as
## sobrancelhas ou tranças e cachos descem até os ombros.
static func _scalp(person: int, first: int, f: Dictionary, expanded := false) -> int:
	const JOINED := [2, 5, 6, 9, 10, 11, 13, 14, 16, 19, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34]
	var family := _hair(f)
	var plaits := _plaits(f)
	if plaits > 0:
		if float(f.hair.v) > 0.49:
			return 24 if plaits == 1 else 34
		return 30 if plaits == 1 else (20 if f.skin_i >= 6.5 else 26)
	# O corte da ficha prevalece sobre os pelos da base do rosto.
	# A testa de cabelo raspado mantém os fios curtos distintos da calvície.
	if family == SHAVED:
		if f.style != FaceGen.H_BALD and f.style != 133:
			return 41 if expanded and person % 2 == 0 else 8
		if LANDMARKS[first][HAIR] == SHAVED and (not expanded or first not in [8,41]):
			return first
		if expanded and f.skin_i >= 4.4:
			return 37 if f.skin_i < 6.2 else [2,36,38][person%3]
		return 2 if f.skin_i >= 5.5 else (6 if f.skin_i < 2.5 else 16)
	# Um topo raspado aceita cabelo curto com degradê. No sentido
	# inverso sobrariam mechas soltas nas laterais da cabeça.
	if first in JOINED and LANDMARKS[first][HAIR] != SHAVED and (f.fem or first in [13, 14] or LANDMARKS[first][HAIR] == family):
		return first
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "corte"])
	var ids := sources(bool(f.fem),expanded)
	var face: Array = LANDMARKS[first]
	if not f.fem and family == BRAIDED:
		return [11,79,108][person % 3] if expanded else 11
	var choice := first if face[HAIR] != SHAVED else 0
	var best := INF
	for i: int in ids:
		var r: Array = LANDMARKS[i]
		if i in JOINED or r[HAIR] == SHAVED or (i >= 54 and r[HAIR] == BRAIDED and family != BRAIDED):
			continue
		var delta := absf(float(r[SKIN]) - f.skin_i)
		if delta > 3.9 or absf(float(face[SKIN]) - r[SKIN]) > 3.0:
			continue
		var width := absi(r[TEMPLE_L] + r[TEMPLE_R] - face[TEMPLE_L] - face[TEMPLE_R])
		var score := rng.randf() * 3.1 + delta * 0.3 + width * 0.018
		if r[HAIR] == family:
			score -= 3.2
		elif r[HAIR] == FAIR:
			score += 1.0
		if score < best:
			best = score
			choice = i
	return choice


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


static func _patch(index: int, axis: int) -> Vector4:
	var r: Array = LANDMARKS[index]
	return Vector4(r[CX], r[axis], r[IPD], _page(index))


## O marcador distingue os quatro índices de sete bits das reservas
## antigas de seis bits, mesmo se a receita usar só peças das primeiras páginas.
const EXTENDED := 1 << 28


static func pack_parts(parts: Vector4i) -> int:
	return EXTENDED | parts.x | (parts.y << 7) | (parts.z << 14) | (parts.w << 21)


static func stored_parts(look: Dictionary, fem: bool) -> Vector4i:
	var code := int(look.get("studio_cast",-1))
	var invalid := Vector4i(-1,-1,-1,-1)
	if code < 0 or code >= EXTENDED * 2 or (code >= 1 << 24 and code < EXTENDED):
		return invalid
	var bits := 7 if code & EXTENDED else 6
	var mask := (1 << bits) - 1
	var p := Vector4i.ZERO
	var ids := sources(fem)
	for i in 4:
		p[i] = (code >> (i * bits)) & mask
		if p[i] not in ids or (bits == 6 and p[i] >= 54):
			return invalid
	return p


# Cada medida é contínua. As caudas se aproximam de ±1 suavemente
# para não produzir um grupo de pessoas no mesmo limite artificial.
static func _scale(value: float, pivot: float, spread: float) -> float:
	return tanh((value - pivot) / spread)


## Medidas individuais da ficha, em coordenadas do retrato. A distância
## entre os olhos, a raiz do nariz e a altura dos lábios têm pontos de
## apoio separados. Não há tabela de rostos por país ou etnia.
static func _anatomy(f: Dictionary, dna: Dictionary, chin: float) -> Dictionary:
	var orbital := _scale(f.orbital_set, 0.0, 0.033)
	var eye_y := 0.377 + 0.013 * _scale(f.eye_y, -0.02, 0.037) + 0.006 * orbital
	var nasal := _scale(f.nose_len, 0.297, 0.037)
	var nose_y := 0.506 + 0.012 * float(dna.bridge) + 0.015 * nasal + 0.26 * (eye_y - 0.377)
	nose_y = clampf(nose_y, eye_y + 0.106, eye_y + 0.156)
	var philtrum := _scale(float(f.mouth_y) - float(f.nose_len), 0.271, 0.043)
	var lip_y := nose_y + 0.091 + 0.009 * float(dna.chin) + 0.013 * philtrum - 0.005 * nasal
	lip_y = clampf(lip_y, maxf(0.565, nose_y + 0.074), minf(0.634, nose_y + 0.111))
	chin += 0.24 * (lip_y - 0.596) + 0.009 * _scale(f.get("chin_len", 0.0), 0.0, 0.069)
	chin = clampf(chin, maxf(lip_y + 0.118, 0.711), 0.804)
	return {
		"landmarks": Vector4(eye_y, nose_y, lip_y, chin),
		"socket": Vector4(_scale(f.eye_w, 0.252, 0.041), _scale(f.eye_h, 0.109, 0.032),
			_scale(f.eye_dx, 0.438, 0.052), _scale(f.eye_tilt, 0.012, 0.050)),
		"canthus": Vector4(f.orbital_axis, f.lid_bias, _scale(f.deep, 1.0, 0.39), f.brow_lift),
		"arches": Vector4(_scale(f.brow_arch, 0.027, 0.025), _scale(f.brow_t, 0.066, 0.022),
			_scale(f.brow_gap, 0.19, 0.037), _scale(f.brow_tilt, 0.006, 0.035)),
		"septum": Vector4(_scale(f.bridge_w, 0.071, 0.022), _scale(f.nose_w, 1.0, 0.302),
			_scale(f.nose_tip, 1.0, 0.281), f.alar_slope),
		"nasal_root": Vector4(f.nose_root, _scale(f.bridge, 0.97, 0.38),
			_scale(f.maxilla_span, 1.0, 0.141), _scale(f.maxilla_depth, 0.051, 0.031)),
		"vermilion": Vector4(_scale(f.mouth_w, 0.319, 0.072), _scale(f.lip_u, 0.044, 0.021),
			_scale(f.lip_l, 0.065, 0.026), _scale(f.lip_bow_span, 0.135, 0.027)),
		"lip_form": Vector4(f.lip_rest, _scale(f.lip_roll, 1.0, 0.186), _scale(f.bow, 0.6, 0.37), f.dimple),
		"mandible": Vector4(_scale(f.jaw, 0.792, 0.137), _scale(f.jaw_v, 0.555, 0.142),
			_scale(f.chin_span, 1.0, 0.166), _scale(f.chin_sq, 1.64, 0.49)),
		"jaw_plane": Vector4(f.jaw_shift, f.jaw_plane, _scale(f.chin_advance, 0.0, 0.051), float(f.chin_cleft)),
		"temples": Vector4(_scale(float(f.fw) / maxf(0.16, f.fh), 0.73, 0.082), f.temple_bias,
			_scale(f.ear, 1.0, 0.163), _scale(f.ear_out, 0.31, 0.38)),
		"cheekbone": Vector4(_scale(f.malar_height, 0.171, 0.024), _scale(f.malar_width, 1.0, 0.078),
			f.malar_tilt, _scale(f.malar_angle, 0.19, 0.125)),
	}


## Só números e cores. Executado no mesmo trabalhador da montagem clássica.
static func recipe(spec: Dictionary, current: Dictionary = {}) -> Dictionary:
	var look: Dictionary = spec.look
	var person := int(look.get("semente", spec.seed))
	var age := int(spec.age)
	# A escolha de fontes é fixa na idade adulta. O envelhecimento muda
	# pele e fios sem sortear uma mandíbula nova no aniversário.
	var f := current if age == 28 and not current.is_empty() else FaceGen.features(person, int(spec.eth), 28, look)
	var dna: Dictionary = f.dna
	var parts := stored_parts(look,bool(f.fem))
	var roster := bool(spec.get("roster", false))
	if parts.x < 0:
		parts = _parts(person, f, roster)
	var r: Array = LANDMARKS[parts.x]
	# Atualizar corte, cor dos fios e calvície na idade da ficha sem
	# substituir o contorno, os olhos ou o nariz ao fazer aniversário.
	var grooming := current if not current.is_empty() else (f if age == 28 else FaceGen.features(person, int(spec.eth), age, look))
	var cap_id := _scalp(person, parts.x, grooming, roster or int(look.get("studio_cast", -1)) >= 0)
	var cap: Array = LANDMARKS[cap_id]
	var style: Dictionary = PortraitView.STYLE_P[int(grooming.style)]
	var plaits := _plaits(grooming)
	# O recorte 20 mostra as raízes da trança nagô. O feixe abaixo da
	# orelha tem um mapa próprio e continua sobre o uniforme do atleta.
	var tail_id := 26 if cap_id == 20 and plaits > 0 else cap_id
	var tail: Array = LANDMARKS[tail_id]
	var braid: Vector4 = BRAIDS.get(tail_id, Vector4.ZERO)
	var streak := _rgb(Color(style.get("tone", "#000000"))) if style.has("twine") else Vector3.ZERO
	var lip_color := _rgb(grooming.get("lip_tint", Color.BLACK))
	var length := clampf(float(style.get("tl", style.get("lk", 0.92))), 0.71, 1.38)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "luz"])
	var mature := clampf((age - 30.0) / 22.0, 0.0, 1.0)
	# A altura do terço inferior acompanha o crânio. Barba e queixo não
	# alongam o pescoço. Os limites deixam espaço para ambos na foto.
	var chin := 0.749 + 0.021 * float(dna.length) + 0.013 * float(dna.chin) + 0.006 * mature
	if r[BEARD] == 2:
		chin += 0.027
	chin = clampf(chin, 0.716, 0.797)
	var fem := bool(f.fem)
	var trap := clampf(float(f.get("trap", 0.0)), 0.0, 1.0)
	# O peso altera tecidos moles e a inserção dos trapézios, mantendo
	# o crânio e as partes da face. A escala delas vai de palha a pena.
	var kg := float(look.get("body_kg", 60.0 if fem else 79.0))
	var by_mass := inverse_lerp(51.0, 73.0, kg) if fem else inverse_lerp(60.0, 117.0, kg)
	var division := clampf(float(look.get("wt", by_mass)), 0.0, 1.0)
	var mass := lerpf(division, clampf(by_mass, 0.0, 1.0), 0.29) if look.has("body_kg") else division
	var muscle := clampf(float(f.get("muscle", 0.55)) + 0.12 * dna.delts, 0.0, 1.0)
	var half_neck: float = (0.146 if fem else 0.178) * (1.0 + 0.038 * dna.neck + 0.050 * dna.neck_width
		+ 0.038 * dna.width + 0.034 * trap + (mass - 0.44) * (0.116 if fem else 0.174))
	var stretch := clampf(half_neck * 418.0 / float(NECK_HALF[parts.x]), 0.60, 1.075)
	var neck_profile := Vector4(stretch, stretch * NECK_HALF[parts.x] / 418.0, float(fem), trap)
	var recovery: Vector3i = spec.get("recovery", Vector3i.ZERO)
	# Pigmento de FaceGen convertido à exposição e ao balanço de branco do estúdio.
	var skin := _rgb(PortraitView.exposed_skin(grooming.skin))
	skin = skin * Vector3(0.969, 0.944, 0.947) + Vector3(0.024, 0.021, 0.016)
	skin = skin.lerp(_rgb(Color(r[CHEEK])), 0.067)
	# Os extremos da escala recebem o mesmo preenchimento neutro.
	skin = skin.lerp(Vector3(0.808, 0.612, 0.554), 0.503 * smoothstep(0.821, 0.928, skin.x))
	skin += Vector3(0.044, 0.032, 0.027) * (1.0 - smoothstep(0.315, 0.509, skin.x))
	# A forma do crânio é estável. Tecidos moles respondem ao porte
	# e à maturidade. Os pontos individuais não mudam entre as poses.
	var tissue := Vector4(
		clampf(float(f.get("masseter", 0.74)) - 0.74, -0.39, 0.51),
		clampf(float(f.get("buccal", 0.9)) - 0.90, -0.5, 0.63),
		clampf(float(f.get("cheek_pad", 0.78)) - 0.78, -0.4, 0.72),
		float(f.get("cheek_drop", 0.0)) + mature * 0.029)
	var mole: Vector2 = f.get("mole_pos", Vector2.ZERO)
	var complexion := Vector4(float(hash([person, "pele"]) % 3979) / 3979.0, float(bool(f.get("freckles", false))),
		mole.x * 0.267, 0.437 + 0.196 * mole.y if f.get("mole", false) else -1.0)
	var frame := Vector4(float(f.get("waist", 0.5)), float(f.get("hips", 0.5)),
		float(f.get("bust", 0.5)), AthleteAnatomy.chest_hair(grooming))
	var crop := 0 if fem else int(GROOM[parts.x])
	var beard := _rgb(grooming.beard_col)
	var follicle := HairShape.growth(int(grooming.get("hair_seed", person)))
	var morphology := _anatomy(f, dna, chin)
	# A direção do septo, as cicatrizes e o lado da sobrancelha são os
	# do desenho da ficha. A marca de lesão recente tem outra duração.
	var scar := Vector4.ZERO
	if f.get("scar",false):
		var point: Vector2 = f.get("scar_pos",Vector2.ZERO)
		scar = Vector4(float(f.get("scar_brow",0.0)),point.x*.232,point.y*.21,1.0)
	var deviation := float(f.get("nose_dx",0.0))+float(f.get("nose_dx_t",0.0))
	var warmth := (complexion.x - 0.5) * 0.042
	skin += Vector3(warmth, -0.27 * warmth, -0.43 * warmth)
	# Saturação, subtom e reflexão de luz são independentes da forma.
	var hues := HairShape.growth(hash([person, "subtom"]))
	var luma := skin.dot(Vector3(0.299, 0.587, 0.114))
	skin = Vector3.ONE * luma + (skin - Vector3.ONE * luma) * (1.0 + 0.091 * hues.x)
	skin += Vector3(-0.004, 0.005, -0.008) * hues.y
	# O balanço do iluminador não deve somar amarelo ao subtom da
	# ficha. Suavizar o excesso de verde conservando a luminância.
	var yellow := smoothstep(0.065, 0.162, skin.y - skin.z) * (1.0 - smoothstep(0.088, 0.188, skin.x - skin.y))
	skin += Vector3(0.043, -0.033, 0.057) * yellow
	var brow_tone := _rgb(grooming.brow_col)
	var stature := clampf((float(look.get("body_h", 164 if fem else 178)) - (164.0 if fem else 178.0)) / 18.0, -1.0, 1.0)
	var ink := {}
	for k in ["fem", "eth", "ink_seed", "body_tat", "tattoo", "age", "skin_i", "ink_options"]:
		if grooming.has(k):
			ink[k] = grooming[k]
	var params := {
		"ink": ink,
		"structure": Vector4(stature, dna.delts, dna.pecs, dna.arms),
		"base": _patch(parts.x, EYE_Y),
		"scar_track": scar,
		"ear_detail": Vector4(clampf(float(f.get("cauli",0.0)),0.0,1.0),sin(float(int(f.texture_seed)%53)),
			_scale(f.get("ear_width",1.0),1.0,.16),_scale(f.get("lobe",1.0),.85,.54)),
		"under_lid": Vector4(float(bool(f.get("monolid",false))),clampf(f.get("epicanthic",0.0),0.0,1.0),
			clampf(float(f.get("lid",0.0)),0.0,.65),clampf(float(f.get("under_line",0.0)),0.0,1.0)),
		"nasal_axis": Vector4(clampf(deviation,-.088,.088),clampf(float(f.get("nose_bump",0.0)),0.0,1.0),
			clampf(float(f.get("nose_flare",0.0)),-.52,.59),clampf(float(f.get("bridge_low",0.0)),0.0,1.0)),
		"crown": _patch(cap_id, EYE_Y),
		"shaved": _hair(grooming) == SHAVED,
		"clear_fringe": parts.x != cap_id and parts.x in [13, 14, 19, 31, 32],
		"helix": float({3: 0.416, 4: 0.404, 5: 0.405, 6: 0.394, 7: 0.428, 10: 0.412, 14: 0.401}.get(parts.x, 0.374)),
		"expression": Vector4(grooming.smile, grooming.smirk, grooming.squint, grooming.brow_raise - grooming.brow_in),
		"roots": follicle, "beard": Vector4(beard.x, beard.y, beard.z, crop),
		"hair_cut": Vector4(cap[TOP], cap[HAIRLINE], float(cap[TEMPLE_L]) / r[TEMPLE_L], float(cap[TEMPLE_R]) / r[TEMPLE_R]),
		"tint_hair": _rgb(Color(cap[CHEEK])),
		"orbit": _patch(parts.y, EYE_Y),
		"alar": _patch(parts.z, NOSE),
		"lips": _patch(parts.w, MOUTH),
		"tint_base": _rgb(Color(r[CHEEK])),
		"tint_eyes": _rgb(Color(LANDMARKS[parts.y][CHEEK])),
		"tint_nose": _rgb(Color(LANDMARKS[parts.z][CHEEK])),
		"tint_lips": _rgb(Color(LANDMARKS[parts.w][CHEEK])),
		"bounds": Vector4(r[TOP], r[BOTTOM] - 1, (parts.x % 3) * 418 + 7, (parts.x % 3 + 1) * 418 - 7),
		"profile": Vector3(r[NOSE], r[MOUTH], r[CHIN]),
		"skin_optics": Vector4(grooming.skin_gloss, grooming.skin_flush, grooming.skin_roughness, grooming.skin_transmission),
		"hues": hues, "brow_tone": Vector4(brow_tone.x, brow_tone.y, brow_tone.z, grooming.brow_dens),
		"neck_profile": neck_profile, "tissue": tissue, "complexion": complexion, "frame": frame,
		"physique": Vector4(mass, muscle, dna.cuts, float(f.get("body_fat", 0.16))),
		"garment": _rgb(spec.get("gear", Color("16161a"))),
		"trim": _rgb(spec.get("trim", Color("b52735"))),
		"surface": Vector4(dna.density, dna.volume, dna.growth, rng.randf()),
		"throat_color": _rgb(Color(THROAT[parts.x])),
		"braids": braid,
		"plait_root": Vector4(tail[CX], tail[CHIN], tail[BOTTOM] - 2, _page(tail_id)),
		"plait_trim": Vector4(streak.x, streak.y, streak.z, length),
		"lip_color": Vector4(lip_color.x, lip_color.y, lip_color.z, grooming.get("lip_tint_k", 0.0)),
		"collar_lift": float({3: 0.021, 6: 0.069, 7: 0.03, 12: 0.015}.get(parts.x, 0.0)),
		"sculpt": Vector4(dna.brow, dna.brow_gap, dna.orbit, float(f.get("cheekbone",0.0))),
		"skull": Vector4(dna.width, dna.jaw, dna.cheek, dna.ears),
		"gaze": Vector4(dna.eyes, dna.lid, dna.spacing, dna.slant),
		"features": Vector4(dna.nose, dna.tip, dna.mouth, dna.lips),
		"build": Vector4(dna.neck, dna.shoulders, dna.slope, dna.asym),
		"light": Vector4(rng.randf_range(-0.16, 0.16), rng.randf_range(0.83, 1.24), mature, clampf(float(f.gray) + 0.4 * mature, 0, 1)),
		"pigment": skin, "iris": _rgb(f.eye), "hair": _rgb(grooming.hair),
		"healing": Vector3(recovery),
	}
	params.merge(morphology)
	return params


## Na fila do jogo, abre só os recortes usados. Sem parâmetros, as
## ferramentas recebem a série completa para poder comparar os rostos.
## A placa de anatomia continua no índice 2. A exceção do couro raspado
## feminino, com a testa de uma prancha masculina, ocupa o índice 8.
static func load_pages(fem: bool, params: Dictionary = {}, reserve: Callable = Callable()) -> Array:
	var paths: Array = PAGES[int(fem)]
	var shaved: bool = not params.is_empty() and fem and params.shaved
	var requested := {}
	if params.is_empty():
		for page in mini(7, paths.size()):
			requested[page] = true
	else:
		for key in ["base", "orbit", "alar", "lips"]:
			requested[int(params[key].w)] = true
		if not shaved:
			requested[int(params.crown.w)] = true
		if params.braids.w > 0.0:
			requested[int(params.plait_root.w)] = true
	var slots := {}
	for page: int in requested:
		var available := page
		if page > 1 and (page >= paths.size() or not ResourceLoader.exists(paths[page])):
			available = 1
		slots[page if page < 2 else page + 1] = paths[available]
	if shaved:
		var page := mini(int(params.crown.w), PAGES[0].size() - 1)
		if page > 1 and not ResourceLoader.exists(PAGES[0][page]):
			page = 1
		slots[8] = PAGES[0][page]
	if reserve.is_valid():
		reserve.call(slots.values())
	var result := []
	result.resize(9 if shaved else 8)
	# Um mesmo objeto atende aos canais não lidos. Sem abrir páginas
	# extras e sem depender da textura branca padrão do driver.
	var first := true
	for i: int in slots:
		var texture := load(slots[i])
		if first:
			result.fill(texture)
			first = false
		result[i] = texture
	result[2] = load(TORSO)
	return result


static func ink_for(params: Dictionary) -> Image:
	return preload("res://scripts/ui/components/studio_ink.gd").raster_image(params.ink, 1, false, 1.0, true)


static func draw_at(px: int, params: Dictionary, pages: Array) -> ColorRect:
	var view := ColorRect.new()
	view.size = Vector2(px, px)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	const INPUTS := [&"sheet_a", &"sheet_b", &"torso_map", &"sheet_c", &"sheet_d", &"sheet_e", &"sheet_f", &"sheet_g"]
	for i in INPUTS.size():
		m.set_shader_parameter(INPUTS[i], pages[i if i < pages.size() else 1])
	if params.shaved and params.neck_profile.z > 0.5:
		if pages.size() > 8:
			m.set_shader_parameter(&"shaved_map", pages[8])
		else:
			# Só a ferramenta de galeria pede todas as bases sem receita.
			var page := mini(int(params.crown.w), PAGES[0].size() - 1)
			if page > 1 and not ResourceLoader.exists(PAGES[0][page]):
				page = 1
			m.set_shader_parameter(&"shaved_map", load(PAGES[0][page]))
	# Integra a área de cada pixel antes de formar o cache pequeno.
	m.set_shader_parameter(&"framing", FRAMING)
	var shrink := 418.0 / (FRAMING.x * maxf(1.0, px))
	m.set_shader_parameter(&"sample_radius", 0.27 * sqrt(maxf(0.0, shrink * shrink - 1.0)))
	var ink: Image = params.ink_mask if params.has("ink_mask") else ink_for(params)
	m.set_shader_parameter(&"has_ink", ink != null)
	if ink != null:
		m.set_shader_parameter(&"body_ink", ImageTexture.create_from_image(ink))
	for key: String in params:
		if key != "ink" and key != "ink_mask":
			m.set_shader_parameter(key, params[key])
	view.material = m
	return view
