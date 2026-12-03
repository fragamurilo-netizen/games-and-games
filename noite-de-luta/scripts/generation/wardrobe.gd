class_name Wardrobe
extends RefCounted
## Roupa de apresentação. O combate sempre conserva o equipamento regulamentar.
const NAMES := ["Luta", "Camiseta de treino", "Regata", "Manga longa", "Moletom", "Agasalho", "Casual"]
const COLORS := [Color("171b24"), Color("ebe8df"), Color("203c68"), Color("942e3c"), Color("306048"), Color("b68b36"), Color("614a78"), Color("487d85")]
const COLOR_NAMES := ["Preto", "Branco", "Azul", "Vermelho", "Verde", "Dourado", "Roxo", "Turquesa"]
const CUTS := ["Médio", "Curto", "Compressão"]

static func outfit(look: Dictionary) -> int:
	return clampi(int(look.get("outfit", 0)), 0, NAMES.size() - 1)

static func color(look: Dictionary) -> Color:
	return COLORS[clampi(int(look.get("kit_color", 0)), 0, COLORS.size() - 1)]
