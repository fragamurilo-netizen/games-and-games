class_name UIColors
extends RefCounted
## Paleta do jogo. Desde a 1.35 os menus são claros, como o site de uma liga grande: papel
## branco sobre cinza bem claro, tinta quase preta, um vermelho só para ação e destaque e faixas
## pretas onde a tela quer peso (a próxima luta, o cartaz). As telas de noite (luta, gala,
## transmissão, abertura) seguem no escuro: `set_dark(true)` troca a paleta inteira enquanto uma
## delas é montada e está à vista (UIManager cuida disso).
## Vermelho e azul dos corners (CORNER_RED / CORNER_BLUE) marcam os dois lados de uma luta. As
## cores da equipe do jogador aparecem no escudo e nos retratos da casa. Telas não escrevem cor
## solta.

## Escuro neutro desde a 1.68 (preto e grafite sem puxar para o marrom, como o preto do site).
const D_BG := Color("#0A0A0A")
const D_SURFACE := Color("#171717")
const D_SURFACE_2 := Color("#212121")
const D_SURFACE_3 := Color("#2E2E2E")
const D_LINE := Color("#3A3A3A")
const D_TEXT := Color("#F4F4F4")
const D_MUTED := Color("#B5B5B5")
const D_DIM := Color("#A0A0A0")
const D_GOLD := Color("#FFCF0D")
const D_GOLD_DARK := Color("#C99B00")
const D_GREEN := Color("#3FC380")
const D_RED := Color("#FF6B72")
const D_BLUE := Color("#5B9BF0")
const D_ORANGE := Color("#F5A342")

## Vermelho de ação no escuro: mais claro que o dos menus, para o texto ler no preto com 4,5:1
## (as chapas com letra branca, como o botão principal, usam L_RED nos dois modos).
const D_ACCENT := Color("#FF5A5A")

## Modo claro (menus): papel, tinta e o vermelho de ação.
const L_BG := Color("#EFEFEF")
const L_SURFACE := Color("#FFFFFF")
const L_SURFACE_2 := Color("#F5F5F5")
const L_SURFACE_3 := Color("#E4E4E4")
const L_LINE := Color("#D6D6D6")
const L_TEXT := Color("#111111")
const L_MUTED := Color("#4A4A4A")
const L_DIM := Color("#5C5C5C")
const L_RED := Color("#C40A0A")
const L_RED_DARK := Color("#9E0707")
const L_GREEN := Color("#0E6B30")
const L_LOSS := Color("#A3101A")
const L_BLUE := Color("#1A55AD")
const L_ORANGE := Color("#934A00")
## Faixa preta (cabeçalho de destaque, cartão da próxima luta) e o texto dela.
const INK := Color("#111111")
const INK_2 := Color("#1E1E1E")
const ON_INK := Color("#FFFFFF")
## Desde a 1.67 a barra de cima e a navegação são pretas em todas as telas, como o cabeçalho de
## um site de liga: o texto apagado, o filete, o vermelho e as cores de ganho e perda que leem no
## preto (o vermelho de ação dos menus, L_RED, fica escuro demais para letra no preto).
const ON_INK_MUTED := Color("#B4B4B4")
const INK_LINE := Color("#343434")
const INK_ACCENT := Color("#FF4A4A")
const INK_GAIN := Color("#3FC380")
const INK_LOSS := Color("#FF6B72")

# Começa no claro (menus); UIManager troca para o escuro nas telas de noite.
static var BG := L_BG
static var SURFACE := L_SURFACE
static var SURFACE_2 := L_SURFACE_2
static var SURFACE_3 := L_SURFACE_3
static var LINE := L_LINE
static var TEXT := L_TEXT
static var MUTED := L_MUTED
static var DIM := L_DIM
static var GOLD := L_RED
static var GOLD_DARK := L_RED_DARK
static var ON_GOLD := Color.WHITE
static var GREEN := L_GREEN
static var RED := L_LOSS
static var BLUE := L_BLUE
static var ORANGE := L_ORANGE
## Fundo neutro dos retratos (o quadro em degradê do Portrait).
static var PORTRAIT := Color("#3A3A3A")
## Verdadeiro nos menus (paleta clara); falso nas telas de noite.
static var light := true

## Corners da luta: vermelho (esquerda) e azul (direita).
const CORNER_RED := Color("#C42B35")
const CORNER_BLUE := Color("#2F68C4")

## Destaque da interface: o dourado da marca, em todas as telas.
static var ACCENT := L_RED
static var ACCENT_DARK := L_RED_DARK
static var ON_ACCENT := Color.WHITE
## Cores da equipe (escudo, retratos da casa); transparentes fora de uma carreira.
static var TEAM_1 := Color(0, 0, 0, 0)
static var TEAM_2 := Color(0, 0, 0, 0)
## Tom da equipe para fundos de retrato e faixas: a mais viva das duas cores, visível no escuro.
static var TEAM_TONE := PORTRAIT


## Troca a paleta inteira: claro (menus) ou escuro (luta, gala, transmissão, abertura).
static func set_dark(dark: bool) -> void:
	light = not dark
	if dark:
		BG = D_BG; SURFACE = D_SURFACE; SURFACE_2 = D_SURFACE_2; SURFACE_3 = D_SURFACE_3
		LINE = D_LINE; TEXT = D_TEXT; MUTED = D_MUTED; DIM = D_DIM
		# Desde a 1.35 a noite também usa o vermelho da marca (o amarelo ficou só nos cinturões).
		GOLD = D_ACCENT; GOLD_DARK = L_RED_DARK; ON_GOLD = Color.WHITE
		GREEN = D_GREEN; RED = D_RED; BLUE = D_BLUE; ORANGE = D_ORANGE
		ACCENT = D_ACCENT; ACCENT_DARK = L_RED_DARK; ON_ACCENT = Color.WHITE
		PORTRAIT = Color("#464646")
	else:
		BG = L_BG; SURFACE = L_SURFACE; SURFACE_2 = L_SURFACE_2; SURFACE_3 = L_SURFACE_3
		LINE = L_LINE; TEXT = L_TEXT; MUTED = L_MUTED; DIM = L_DIM
		GOLD = L_RED; GOLD_DARK = L_RED_DARK; ON_GOLD = Color.WHITE
		GREEN = L_GREEN; RED = L_LOSS; BLUE = L_BLUE; ORANGE = L_ORANGE
		ACCENT = L_RED; ACCENT_DARK = L_RED_DARK; ON_ACCENT = Color.WHITE
		PORTRAIT = Color("#3A3A3A")
	if TEAM_1.a > 0.0:
		TEAM_TONE = team_accent(TEAM_1, TEAM_2)
	else:
		TEAM_TONE = PORTRAIT


## Guarda as cores da equipe do jogador (c1 nulo = fora de uma carreira). O destaque da interface
## não muda mais com a equipe: é sempre o dourado da marca.
static func apply_colors(c1: Variant, c2: Variant) -> void:
	if c1 == null:
		TEAM_1 = Color(0, 0, 0, 0)
		TEAM_2 = Color(0, 0, 0, 0)
		TEAM_TONE = PORTRAIT
	else:
		TEAM_1 = c1
		TEAM_2 = c2
		TEAM_TONE = team_accent(c1, c2)


## A mais viva das duas cores, clareada (no escuro) ou escurecida (no claro) até aparecer bem.
static func team_accent(c1: Color, c2: Color) -> Color:
	var best := ACCENT
	var best_score := -1.0
	for c: Color in [c1, c2]:
		var col := c
		for _i in 10:
			if light:
				if col.get_luminance() <= 0.42:
					break
				col = col.darkened(0.14)
			else:
				if col.get_luminance() >= 0.34:
					break
				col = col.lightened(0.14)
		var score := col.s * 1.4 + (0.35 if c.get_luminance() > 0.12 else 0.0) - absf(col.get_luminance() - 0.55) * 0.5
		if c.get_luminance() > 0.93 and c.s < 0.08:
			score = 0.25
		if score > best_score:
			best_score = score
			best = col
	return best


## Mantido para o código vindo do MUR: no modo escuro a cor fica como está.
static func themed(orig: Color) -> Color:
	return orig


static func touch_only() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


static func _same_rgb(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


## Resultado de luta: V (vitória), D (derrota), E (empate) ou SR (sem resultado).
static func result_color(r: String) -> Color:
	match r:
		"V":
			return GREEN
		"D":
			return RED
		"E":
			return ORANGE
	return DIM


## Cor usada como texto sobre o fundo da interface.
static func ink(c: Color) -> Color:
	return readable_on(c, [SURFACE, SURFACE_2], 4.5)


static func on_color(bg: Color) -> Color:
	var dark := Color("#111111")
	return dark if contrast(dark, bg) >= contrast(Color.WHITE, bg) else Color.WHITE


static func rel_luminance(c: Color) -> float:
	var col := c
	if col.a < 1.0:
		col = BG.lerp(Color(col.r, col.g, col.b), col.a)
	var l := col.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


static func contrast(a: Color, b: Color) -> float:
	var la := rel_luminance(a)
	var lb := rel_luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## A mesma cor, clareada ou escurecida só o necessário para ter `ratio` de contraste com
## todos os fundos de `bgs` (mantém o matiz).
static func readable_on(c: Color, bgs: Array, ratio: float = 4.5) -> Color:
	if _min_contrast(c, bgs) >= ratio:
		return c
	var bg_l := 0.0
	for bg: Color in bgs:
		bg_l += rel_luminance(bg)
	var to_dark := bg_l / maxf(1.0, bgs.size()) > 0.18
	var col := Color(c, 1.0)
	for i in 40:
		if to_dark:
			col.v = maxf(0.0, col.v - 0.04)
		elif col.v < 1.0:
			col.v = minf(1.0, col.v + 0.04)
		else:
			col.s = maxf(0.0, col.s - 0.05)
		if _min_contrast(col, bgs) >= ratio:
			break
	col.a = c.a
	return col


static func _min_contrast(c: Color, bgs: Array) -> float:
	var m := 99.0
	for bg: Color in bgs:
		m = minf(m, contrast(c, bg))
	return m


## Tom de identidade a partir das duas cores de uma equipe: a mais saturada.
static func tone_of(a: Color, b: Color) -> Color:
	if a.s < 0.2 and b.s >= 0.2:
		return b
	if b.s > a.s + 0.25:
		return b
	if a.s < 0.2 and b.s < 0.2:
		return a if a.get_luminance() < b.get_luminance() else b
	return a


## Escala de atributos e notas: verde, lima, dourado, laranja, vermelho.
static func attr_color(v: float) -> Color:
	if light:
		if v >= 80.0:
			return Color("#0E6B30")
		if v >= 70.0:
			return Color("#3A6A0E")
		if v >= 60.0:
			return Color("#7E5600")
		if v >= 50.0:
			return Color("#A04400")
		return Color("#A3101A")
	if v >= 80.0:
		return Color("#3FC380")
	if v >= 70.0:
		return Color("#9CCB52")
	if v >= 60.0:
		return Color("#F2C14E")
	if v >= 50.0:
		return Color("#F5A342")
	return Color("#F0555D")


## A cor `c` como fundo de etiqueta ou faixa: o mesmo matiz, escuro o bastante para texto claro.
static func tinted(c: Color, amount: float = 0.18) -> Color:
	return SURFACE.lerp(Color(c, 1.0), amount)
