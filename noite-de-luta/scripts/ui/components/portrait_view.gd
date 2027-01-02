@tool
class_name PortraitView
extends Control
## Retrato 2D procedural do lutador, iluminado como no octógono (ver LIGHT). Cada parte grande (fundo, pele, orelhas, pescoço,
## camisa, cabelo, barba, olhos) é uma malha com cor por vértice calculada por uma função de luz:
## luz principal vindo de cima à esquerda, sombras quentes, brilho especular, órbitas, dorso do
## nariz, maçãs, sombra sob o lábio e o queixo. Cabelo, sobrancelhas e barba ganham fios por cima.
## Os traços vêm de FaceGen (semente + etnia + idade); uma foto importada no editor substitui tudo.
## O retrato pronto (malhas e traços) fica num cache global de comandos de desenho.

@export var face_seed: int = 12345:
	set(v):
		face_seed = v
		_dirty = true
		_invalidate()
@export var eth: int = 1:
	set(v):
		eth = v
		_dirty = true
		_invalidate()
@export var age: int = 25:
	set(v):
		age = v
		_dirty = true
		_invalidate()
@export var shirt_color: Color = Color("#1B3A8C"):
	set(v):
		shirt_color = v
		_invalidate()
@export var trim_color: Color = Color("#FFFFFF"):
	set(v):
		trim_color = v
		_invalidate()
@export var bg_color: Color = Color("#1C1D21"):
	set(v):
		bg_color = v
		_invalidate()
## Roupa de treinador/dirigente (terno) em vez da camisa do clube.
@export var suit: bool = false:
	set(v):
		suit = v
		_invalidate()
## Gola e padrão do uniforme do clube ("round", "v", "polo"; padrões do KitView). Vazio = sorteado.
@export var kit_collar: String = "":
	set(v):
		kit_collar = v
		_invalidate()
@export var kit_pattern: String = "":
	set(v):
		kit_pattern = v
		_invalidate()
## Uniforme do clube, no mesmo formato do KitView (pattern, c1, c2, c3, collar, sleeve, sp, sup).
## Tem prioridade sobre shirt_color/trim_color/kit_collar/kit_pattern.
var kit: Dictionary = {}:
	set(v):
		kit = v
		_invalidate()

## Escudo do clube (dicionário do CrestView), impresso no peito da camisa.
var crest: Dictionary = {}:
	set(v):
		crest = v
		_invalidate()

var look: Dictionary = {}:
	set(v):
		look = v
		_dirty = true
		_invalidate()
var photo: Texture2D = null:
	set(v):
		photo = v
		queue_redraw()
## Recorte para fotos (apresentação, notícias): sem o fundo redondo nem a borda, só o jogador.
var cutout: bool = false:
	set(v):
		cutout = v
		queue_redraw()

## Quais camadas desenhar (bits: 1 fundo e cabelo de trás, 2 corpo, 4 rosto e cabelo da frente).
## O BodyView usa dois retratos: o cabelo de trás atrás do corpo e a cabeça por cima.
var layers: int = 7:
	set(v):
		layers = v
		queue_redraw()

## Só a cabeça (cabelo, rosto, orelhas), sem pescoço nem corpo: para o BodyView, que desenha o
## corpo inteiro por baixo. Usa o enquadramento clássico e fundo transparente.
var head_only: bool = false:
	set(v):
		head_only = v
		_dirty = true
		queue_redraw()

## Corpo de lutador: tronco nu nos homens e top esportivo nas mulheres (como na pesagem e na
## entrada no cage). Desligado, veste a camisa (`kit`); `suit` veste o terno dos dirigentes.
var fight_body: bool = true:
	set(v):
		fight_body = v
		queue_redraw()
## Cor do top esportivo (mulheres) e do friso dele.
var gear_color: Color = Color("#16161A"):
	set(v):
		gear_color = v
		queue_redraw()
var gear_trim: Color = Color("#C8102E"):
	set(v):
		gear_trim = v
		queue_redraw()
## Fundo de arena (escuro, véu do refletor, grade do octógono desfocada). Desligado, o fundo fica
## transparente e quem usa o retrato desenha o quadro.
var stage: bool = true:
	set(v):
		stage = v
		queue_redraw()

## Enquadramento: clássico (busto dentro do círculo), recorte FM (cabeça grande, ombros cortados
## embaixo) ou lutador (cabeça mais alta no quadro, trapézio, ombros e peito à mostra).
var _sclera_lift := 1.0
## Luz e traços da ficha desenhada e da pesagem. As matrizes de
## calibração fotográfica mantêm as coordenadas originais.
var _drawn_card := false
const FRAME_CLASSIC := 0
const FRAME_FM := 1
const FRAME_FIGHTER := 2
## -1 em `framing`: lutador em todos os tamanhos (1.75). Até a 1.74 os retratos abaixo de 96 px
## (linhas de lista) usavam o recorte FM, de rosto bem maior: o mesmo lutador aparecia com dois
## enquadramentos, e ao abrir a ficha o retrato pulava de um para o outro.
static var default_framing := -1
## -1 = segue o padrão.
var framing: int = -1:
	set(v):
		framing = v
		queue_redraw()
## Teste da luz por malha no rosto (FaceShade, a mesma técnica dos uniformes). -1 = segue o padrão.
static var mesh_light_default := true
var mesh_light: int = -1:
	set(v):
		mesh_light = v
		queue_redraw()
## No recorte FM a cabeça é desenhada como num busto deste tamanho relativo, com os olhos a 47%
## da altura do quadro (medidas tiradas de cutouts de 250 px).
const FM_ZOOM := 1.42
const FM_EYE_Y := 0.47
## Retratos bem pequenos (até 56 px): o rosto ocupa mais do quadro.
const FM_ZOOM_SMALL := 1.75
const FM_EYE_Y_SMALL := 0.5
## Enquadramento pela altura do crânio. Reserva espaço para o cabelo no alto
## e ainda deixa a base do pescoço e as clavículas visíveis na foto quadrada.
const FIGHT_HEAD := 0.586
const FIGHT_CHIN_Y := 0.707
const FIGHT_ZOOM := 1.1
const FIGHT_ZOOM_MIN := 0.95
const FIGHT_ZOOM_MAX := 1.43
## Retrato de estúdio (3.35.0): do crânio ao queixo e altura do queixo, medidos nas fotos oficiais
## da lista do elenco (crânio a 9% do quadro, olhos a 38%, queixo a 68%). Com cabelo alto
## (coque, black power) a cabeça encolhe um pouco para o cabelo caber.
const STUDIO_HEAD := 0.585
const STUDIO_HEAD_TALL := 0.544
const STUDIO_CHIN_Y := 0.677
const STUDIO_CHIN_Y_TALL := 0.694

## Parâmetros de cada penteado: tp/sd = volume no alto/nas laterais, hl = franja (desce a linha do
## cabelo), sb = até onde descem as laterais, fd = degradê (1 leve, 2 alto, 3 lateral raspada),
## tx = textura forçada, sp = silhueta (1 reto no alto, 2 espetado, 3 cacheado, 4 crista),
## lu = contorno marcado (line-up), bk = parte de trás, fr = peça da frente, fl = direção dos fios (0 para trás, 1 de lado, 2 para
## baixo, 3 repartido ao meio), op = opacidade, gl = brilho extra, lk = comprimento das mechas,
## dz = parte tingida (1 só o alto, 2 listra no meio) na cor dc, hh = altura da crista do moicano,
## sa = quanto sobra nas laterais raspadas (fd 3 e crista), mk = crista estreita de moicano mesmo sem fd 3.
const STYLE_P: Array = [
	{"tp": 0.02, "sd": 0.0, "tx": "dots", "op": 0.6}, # raspado
	{"tp": 0.09, "sd": 0.05, "fd": 1, "fl": 1}, # curto
	{"tp": 0.13, "sd": 0.06, "fl": 1, "fr": "part"}, # repartido
	{"tp": 0.1, "sd": 0.04, "fd": 1, "fr": "quiff"}, # topete
	{"tp": 0.1, "sd": 0.0, "fd": 2}, # degradê
	{"tp": 0.24, "sd": 0.16, "sp": 3, "tx": "curl", "sb": 0.05}, # cacheado
	{"tp": 0.5, "sd": 0.42, "sp": 3, "tx": "coil", "bk": "afro"}, # black power
	{"tp": 0.12, "sd": 0.1, "tx": "locs", "bk": "dreads", "sb": 0.1}, # dreads
	{"tp": 0.1, "sd": 0.1, "sb": 0.25, "bk": "long", "fr": "locks", "lk": 1.3, "fl": 1}, # longo
	{"tp": 0.05, "sd": 0.03, "bk": "bun", "gl": 0.15}, # coque
	{"tp": 0.0, "sd": 0.0, "fd": 3, "sp": 4}, # moicano
	{}, # careca
	{"tp": 0.1, "sd": 0.04, "fd": 1, "gl": 0.3}, # para trás
	{"tp": 0.03, "sd": 0.02, "tx": "braid", "op": 0.75}, # nagô
	{"tp": 0.14, "sd": 0.05, "sp": 2, "fd": 1}, # arrepiado
	{"tp": 0.12, "sd": 0.08, "hl": 0.27, "fr": "fringe", "fl": 2, "sb": 0.05}, # franja
	{"tp": 0.15, "sd": 0.0, "fd": 3, "fl": 1, "gl": 0.15}, # undercut
	{"tp": 0.05, "sd": 0.02, "fd": 1, "op": 0.85}, # militar
	{"tp": 0.12, "sd": 0.0, "fd": 2, "fr": "pomp", "gl": 0.3}, # pompadour
	{"tp": 0.17, "sd": 0.15, "sb": 0.2, "tx": "wavy", "fr": "locks", "lk": 0.45, "fl": 1}, # ondulado médio
	{"tp": 0.12, "sd": 0.1, "sb": 0.22, "fl": 3, "fr": "locks", "lk": 0.4}, # repartido ao meio
	{"tp": 0.1, "sd": 0.05, "fd": 1, "bk": "mullet"}, # mullet
	{"tp": 0.03, "sd": 0.02, "bk": "pony", "gl": 0.25}, # rabo de cavalo
	{"tp": 0.2, "sd": 0.0, "fd": 2, "tx": "coil", "fr": "twists"}, # twists
	{"tp": 0.55, "sd": 0.02, "fd": 2, "sp": 1, "tx": "coil"}, # high top
	{"tp": 0.03, "sd": 0.02, "tx": "waves", "op": 0.9}, # waves
	{"tp": 0.08, "sd": 0.0, "hl": 0.14, "fd": 2, "fr": "crop", "fl": 2}, # crop
	{"tp": 0.14, "sd": 0.14, "sb": 0.3, "tx": "wavy", "bk": "long_short", "fr": "locks", "lk": 0.8, "fl": 1}, # surfista
	{"tp": 0.12, "sd": 0.11, "hl": 0.3, "fr": "fringe", "fl": 2, "sb": 0.08}, # tigela
	{"tp": 0.05, "sd": 0.03, "tx": "braid", "bk": "braids", "fr": "braid_locks", "lk": 1.3}, # box braids
	{"tp": 0.2, "sd": 0.15, "sp": 3, "tx": "coil"}, # afro curto
	{"tp": 0.03, "sd": 0.0, "fd": 3, "bk": "knot", "gl": 0.2}, # samurai
	{"tp": 0.3, "sd": 0.3, "sp": 3, "tx": "curl", "sb": 0.3, "bk": "curly_long"}, # cacheado longo
	{"tp": 0.08, "sd": 0.0, "fd": 2, "fr": "shaved_part"}, # degradê com risco
	{"tp": 0.14, "sd": 0.06, "tx": "wavy", "gl": 0.2}, # ondulado para trás
	{"tp": 0.2, "sd": 0.05, "fd": 1, "tx": "coil", "fr": "locs_top"}, # locs curtos
	{"tp": 0.16, "sd": 0.0, "fd": 4}, # burst fade
	{"tp": 0.36, "sd": 0.0, "fd": 2, "sp": 3, "tx": "coil"}, # afro com degradê
	{"tp": 0.16, "sd": 0.12, "sb": 0.18, "gl": 0.25, "tx": "wavy", "fr": "locks", "lk": 0.32}, # flow para trás
	{"tp": 0.16, "sd": 0.03, "fd": 1, "sp": 5, "fl": 1}, # topete bagunçado
	{"tp": 0.02, "sd": 0.0, "tx": "dots", "op": 0.62, "fr": "design"}, # máquina com desenho
	{"tp": 0.04, "sd": 0.0, "fd": 2, "tx": "braid", "op": 0.8}, # nagô com degradê
	{"tp": 0.0, "sd": 0.0, "fd": 3, "sp": 4, "tx": "curl"}, # moicano cacheado
	{"tp": 0.14, "sd": 0.1, "hl": 0.2, "fd": 1, "fr": "fringe", "fl": 2, "sb": 0.05}, # liso médio
	{"tp": 0.14, "sd": 0.05, "hl": 0.1, "fd": 2, "fr": "side_fringe", "fl": 1}, # franja lateral
	{"tp": 0.2, "sd": 0.1, "tx": "locs", "fr": "locs_top", "sb": 0.05}, # freeform
	{"tp": 0.07, "sd": 0.02, "fd": 1, "fl": 1, "fr": "part", "op": 0.95}, # degradê social
	{"tp": 0.26, "sd": 0.0, "fd": 2, "sp": 3, "tx": "curl"}, # cacheado com degradê
	{"tp": 0.22, "sd": 0.06, "fd": 1, "sp": 3, "tx": "curl", "sb": 0.02}, # taper cacheado
	{"tp": 0.03, "sd": 0.0, "fd": 2, "tx": "dots", "op": 0.72}, # buzz com degradê
	{"tp": 0.05, "sd": 0.0, "fd": 3, "bk": "bun", "gl": 0.2}, # coque com undercut
	{"tp": 0.1, "sd": 0.1, "sb": 0.28, "bk": "long", "fr": "locks", "lk": 1.1, "fl": 1, "gl": 0.1, "fr2": "top_knot"}, # meio preso
	{"tp": 0.12, "sd": 0.0, "fd": 4, "bk": "mullet", "sp": 5, "fl": 1}, # mullet com degradê
	{"tp": 0.08, "sd": 0.0, "hl": 0.2, "fd": 2, "fr": "edgar", "fl": 2}, # corte Edgar
	{"tp": 0.06, "sd": 0.0, "fd": 2, "sp": 4, "gl": 0.15}, # faux hawk
	{"tp": 0.03, "sd": 0.0, "tx": "dots", "op": 0.8, "fd": 1}, # nevou
	{"tp": 0.14, "sd": 0.0, "fd": 2, "tx": "locs", "bk": "dreads"}, # dreads com degradê
	{"tp": 0.24, "sd": 0.05, "hl": 0.12, "fd": 2, "sp": 3, "tx": "curl", "fr": "curl_fringe"}, # franja cacheada
	{"tp": 0.08, "sd": 0.0, "fd": 2, "gl": 0.25, "tx": "str"}, # para trás com degradê
	{"tp": 0.04, "sd": 0.02, "tx": "braid", "bk": "bun", "op": 0.8}, # tranças com coque
	{"tp": 0.1, "sd": 0.0, "fd": 2, "fr": "quiff", "fr2": "shaved_part"}, # topete com risco
	{"tp": 0.1, "sd": 0.06, "sb": 0.2, "bk": "long", "gl": 0.35}, # longo para trás
	{"tp": 0.16, "sd": 0.1, "hl": 0.2, "tx": "wavy", "fr": "fringe", "fl": 2, "sb": 0.08}, # ondulado com franja
	{"tp": 0.12, "sd": 0.03, "sp": 2, "fd": 2, "gl": 0.45}, # espetado com gel
	{"tp": 0.32, "sd": 0.24, "sp": 3, "tx": "curl", "sb": 0.15}, # cachos médios
	{"tp": 0.02, "sd": 0.0, "fd": 3, "tx": "braid", "op": 0.85}, # moicano trançado
	{"tp": 0.14, "sd": 0.0, "fd": 3, "fr": "side_fringe", "fl": 1}, # sidecut
	{"tp": 0.1, "sd": 0.02, "tx": "locs", "bk": "dread_bun", "fd": 1}, # dreads presos
	{"tp": 0.0, "sd": 0.0, "fd": 3, "sp": 4, "tx": "locs", "ck": "locs"}, # moicano de dreads
	{"tp": 0.2, "sd": 0.03, "fd": 2, "sp": 5, "fl": 0, "gl": 0.2}, # blowout
	{"tp": 0.1, "sd": 0.02, "hl": 0.16, "fd": 2, "fr": "crop", "sp": 5, "fl": 2}, # franja texturizada
	{"tp": 0.3, "sd": 0.24, "sp": 3, "tx": "curl", "sb": 0.1, "bc": 1}, # twist out
	{"tp": 0.04, "sd": 0.0, "fd": 2, "tx": "coil", "bk": "puff"}, # afro puff
	{"tp": 0.03, "sd": 0.02, "tx": "braid_zig", "op": 0.75}, # nagô em zigue-zague
	{"tp": 0.05, "sd": 0.0, "fd": 2, "tx": "braid", "bk": "braids", "fr": "braid_locks", "lk": 1.2}, # tranças longas com degradê
	{"tp": 0.12, "sd": 0.0, "fd": 2, "fr": "pomp", "fr2": "shaved_part", "gl": 0.35}, # pompadour com risco
	{"tp": 0.14, "sd": 0.14, "sb": 0.3, "tx": "wavy", "bk": "long", "fr": "locks", "lk": 1.5, "fl": 3}, # longo ondulado
	{"tp": 0.12, "sd": 0.03, "sp": 2, "fd": 2, "gl": 0.3}, # espetado descolorido
	{"tp": 0.02, "sd": 0.0, "tx": "dots", "op": 0.65, "fr": "shaved_part"}, # máquina com risco
	{"tp": 0.14, "sd": 0.05, "fd": 2, "tx": "coil", "fr": "sponge"}, # esponja
	{"tp": 0.04, "sd": 0.02, "bk": "bun_low", "gl": 0.3, "fl": 0}, # coque baixo
	{"tp": 0.12, "sd": 0.02, "fd": 2, "fr": "quiff", "sp": 5, "fl": 1}, # topete desfiado
	{"tp": 0.14, "sd": 0.06, "hl": 0.14, "fd": 3, "fr": "side_fringe_long", "fl": 1}, # franja longa de lado
	{"tp": 0.13, "sd": 0.1, "sb": 0.12, "fl": 3, "fr": "curtain", "tx": "wavy"}, # franja cortina
	{"tp": 0.04, "sd": 0.01, "tx": "dots", "op": 0.82, "fd": 1}, # máquina 2
	{"tp": 0.1, "sd": 0.0, "fd": 5, "fl": 1}, # degradê navalhado
	{"tp": 0.14, "sd": 0.0, "fd": 3, "fr": "pomp", "gl": 0.35, "ph": 1.35}, # topete alto
	{"tp": 0.2, "sd": 0.0, "fd": 2, "sp": 3, "tx": "curl", "fr": "quiff"}, # topete cacheado
	{"tp": 0.07, "sd": 0.02, "hl": 0.09, "fd": 1, "fr": "crop", "fl": 2, "fc": 0.7}, # social com franjinha
	{"tp": 0.08, "sd": 0.02, "fd": 1, "fl": 1, "fr": "part", "gl": 0.2}, # ivy league
	{"tp": 0.1, "sd": 0.04, "fd": 1, "gl": 0.6, "fl": 0}, # molhado para trás
	{"tp": 0.28, "sd": 0.0, "fd": 4, "sp": 3, "tx": "curl"}, # burst cacheado
	{"tp": 0.5, "sd": 0.42, "sp": 3, "tx": "coil", "bk": "afro", "ar": 1.22}, # black power alto
	{"tp": 0.34, "sd": 0.0, "fd": 2, "sp": 3, "tx": "coil", "fr": "shaved_part"}, # afro com risco
	{"tp": 0.2, "sd": 0.08, "tx": "coil", "fr": "twists", "bk": "braids", "sb": 0.05}, # twists longos
	{"tp": 0.1, "sd": 0.04, "tx": "locs", "bk": "pony", "fl": 0}, # dreads em rabo
	{"tp": 0.03, "sd": 0.02, "tx": "braid", "op": 0.78, "bk": "pony"}, # nagô com rabo
	{"tp": 0.04, "sd": 0.0, "fd": 2, "bk": "knot", "gl": 0.25}, # coque alto com degradê
	{"tp": 0.1, "sd": 0.1, "sb": 0.3, "hl": 0.22, "bk": "long", "fr": "fringe", "fr2": "locks", "lk": 1.3, "fl": 2}, # longo com franja
	{"tp": 0.12, "sd": 0.12, "sb": 0.3, "bk": "long_short", "fr": "locks", "lk": 0.65, "fl": 3, "gl": 0.2}, # chanel
	{"tp": 0.2, "sd": 0.08, "sp": 3, "tx": "curl", "bk": "mullet", "fd": 1}, # mullet cacheado
	{"tp": 0.0, "sd": 0.0, "fd": 3, "sp": 4, "ck": "spikes"}, # moicano espetado
	{"tp": 0.02, "sd": 0.0, "tx": "dots", "op": 0.75, "fr": "design", "fd": 1}, # descolorido com desenho
	{"tp": 0.18, "sd": 0.1, "sb": 0.08, "tx": "wavy", "sp": 5, "fl": 1}, # ondulado bagunçado
	{"tp": 0.19, "sd": 0.08, "fl": 1, "fr": "part", "gl": 0.15}, # repartido volumoso
	{"tp": 0.07, "sd": 0.02, "hl": 0.12, "fd": 1, "fr": "crop", "fl": 2, "fc": 0.55}, # corte césar
	{"tp": 0.1, "sd": 0.0, "fd": 4, "fr": "quiff"}, # topete com burst
	{"tp": 0.12, "sd": 0.0, "fd": 3, "bk": "bun_low", "gl": 0.3, "fl": 0}, # undercut com coque baixo
	{"tp": 0.3, "sd": 0.3, "sp": 3, "tx": "curl", "sb": 0.3, "bk": "curly_long", "hl": 0.12, "fr": "curl_fringe"}, # cacheado longo com franja
	{"tp": 0.18, "sd": 0.0, "fd": 2, "tx": "locs", "fr": "locs_top"}, # freeform com degradê
	{"tp": 0.03, "sd": 0.0, "fd": 2, "tx": "waves", "op": 0.9}, # waves com degradê
	{"tp": 0.24, "sd": 0.02, "fd": 2, "sp": 3, "tx": "curl"}, # cachos com luzes
	{"tp": 0.04, "sd": 0.0, "fd": 1, "tx": "coil", "bk": "puffs2", "fl": 3}, # dois puffs
	{"tp": 0.11, "sd": 0.04, "fd": 1, "sp": 5, "fl": 1}, # curto texturizado
	{"tp": 0.1, "sd": 0.0, "fd": 2, "fr": "quiff", "ph": 0.8}, # degradê com topete baixo
	{"tp": 0.07, "sd": 0.03, "fd": 1, "fl": 1, "op": 0.95}, # social curto
	{"tp": 0.1, "sd": 0.03, "fd": 2, "fl": 1, "fr": "part"}, # repartido baixo
	{"tp": 0.09, "sd": 0.05, "hl": 0.12, "fd": 1, "fr": "crop", "fl": 2, "fc": 0.8}, # franja curta reta
	{"tp": 0.18, "sd": 0.04, "fd": 1, "fr": "quiff", "ph": 1.15, "gl": 0.2}, # topete com volume
	{"tp": 0.18, "sd": 0.1, "sp": 3, "tx": "curl", "sb": 0.03}, # cacheado curto
	{"tp": 0.22, "sd": 0.0, "fd": 5, "sp": 3, "tx": "curl"}, # cachos com degradê navalhado
	{"tp": 0.1, "sd": 0.06, "sp": 3, "tx": "coil", "fd": 1}, # crespo curto
	{"tp": 0.12, "sd": 0.0, "fd": 5, "tx": "coil", "sp": 3}, # crespo com degradê alto
	{"tp": 0.03, "sd": 0.0, "fd": 2, "tx": "waves", "op": 0.9, "fr": "shaved_part"}, # waves com risco
	{"tp": 0.14, "sd": 0.03, "fd": 2, "tx": "coil", "fr": "twists"}, # twists curtos
	{"tp": 0.14, "sd": 0.1, "tx": "locs", "bk": "dreads", "sb": 0.12, "fd": 1}, # locs médios
	{"tp": 0.13, "sd": 0.07, "tx": "wavy", "fd": 1, "fl": 1}, # ondulado curto
	{"tp": 0.15, "sd": 0.08, "tx": "wavy", "fl": 1, "fr": "part"}, # ondulado repartido
	{"tp": 0.15, "sd": 0.08, "sb": 0.12, "fl": 1, "fr": "side_fringe"}, # liso médio de lado
	{"tp": 0.08, "sd": 0.03, "fd": 1, "gl": 0.25, "fl": 0}, # para trás curto
	{"tp": 0.08, "sd": 0.02, "fd": 1, "fl": 1}, # degradê baixo
	{"tp": 0.09, "sd": 0.0, "fd": 2, "fl": 1}, # degradê médio
	{"tp": 0.05, "sd": 0.02, "tx": "dots", "op": 0.9, "fd": 1}, # máquina 3
	{"tp": 0.004, "sd": 0.0, "tx": "dots", "op": 0.28, "stubble": true}, # raspado rente
	{"tp": 0.13, "sd": 0.02, "fd": 2, "sp": 5, "fl": 0}, # topete bagunçado curto
	{"tp": 0.11, "sd": 0.05, "hl": 0.18, "fd": 1, "fr": "fringe", "fl": 2, "sp": 5}, # franja desfiada
	{"tp": 0.17, "sd": 0.12, "sb": 0.14, "sp": 5, "fl": 1, "fr": "locks", "lk": 0.35}, # médio desarrumado
	{"tp": 0.36, "sd": 0.3, "sp": 3, "tx": "curl", "sb": 0.12}, # cacheado volumoso
	{"tp": 0.34, "sd": 0.28, "sp": 3, "tx": "coil"}, # afro médio
	{"tp": 0.3, "sd": 0.1, "fd": 1, "sp": 3, "tx": "coil"}, # afro com degradê baixo
	{"tp": 0.035, "sd": 0.0, "fd": 1, "tx": "braid", "op": 0.8}, # nagô reto com degradê
	{"tp": 0.05, "sd": 0.0, "fd": 2, "bk": "bun_low", "gl": 0.25, "fl": 0}, # coque baixo com degradê
	{"tp": 0.04, "sd": 0.073, "sb": 0.22, "bk": "long", "fr": "locks", "lk": 1.17, "fl": 3, "part_at": 0.012, "tx": "str"}, # longo solto repartido
	{"tp": 0.15, "sd": 0.1, "sb": 0.14, "tx": "wavy", "gl": 0.2, "fr": "locks", "lk": 0.25, "fl": 0}, # médio ondulado para trás
	{"tp": 0.16, "sd": 0.03, "fd": 2, "tx": "wavy", "fr": "quiff"}, # topete ondulado
	{"tp": 0.16, "sd": 0.0, "hl": 0.12, "fd": 2, "sp": 3, "tx": "curl", "fr": "curl_fringe"}, # crop cacheado
	{"tp": 0.08, "sd": 0.02, "fd": 1, "fl": 1, "fr": "part", "fr2": "shaved_part"}, # social com risco
	{"tp": 0.03, "sd": 0.0, "fd": 2, "tx": "dots", "op": 0.75, "fr": "shaved_part"}, # buzz com risco lateral
	{"tp": 0.1, "sd": 0.03, "hl": 0.08, "fd": 2, "fr": "side_fringe", "fl": 1}, # curto com franja lateral
	{"tp": 0.1, "sd": 0.03, "sp": 2, "fd": 1, "gl": 0.2}, # espetado curto
	{"tp": 0.14, "sd": 0.1, "sb": 0.16, "fl": 3, "fr": "curtain"}, # médio com franja cortina
	{"tp": 0.26, "sd": 0.2, "sp": 3, "tx": "curl", "sb": 0.18, "bc": 1}, # cachos soltos médios
	{"tp": 0.12, "sd": 0.0, "fd": 5, "tx": "coil", "fr": "sponge"}, # esponja com degradê
	{"tp": 0.17, "sd": 0.0, "fd": 5, "fr": "quiff", "ph": 1.1, "gl": 0.3, "fl": 0, "lu": 1}, # topete penteado navalhado
	{"tp": 0.12, "sd": 0.07, "fl": 1, "sb": 0.06}, # social natural
	{"tp": 0.07, "sd": 0.0, "fd": 2, "tx": "coil", "lu": 1}, # crespo baixo com degradê
	{"tp": 0.035, "sd": 0.0, "fd": 5, "tx": "dots", "op": 0.95, "lu": 1}, # buzz navalhado
	{"tp": 0.07, "sd": 0.02, "fd": 1, "gl": 0.35, "fl": 0, "sb": 0.05}, # liso para trás rente
	{"tp": 0.0, "sd": 0.0, "fd": 3, "sp": 4, "gl": 0.1}, # moicano desfiado
	{"tp": 0.26, "sd": 0.0, "fd": 5, "tx": "locs", "fr": "locs_top", "sp": 3, "lu": 1}, # twists caídos com degradê
	{"tp": 0.14, "sd": 0.02, "hl": 0.14, "fd": 2, "fr": "fringe", "fl": 2, "sp": 5}, # franja bagunçada com degradê
	{"tp": 0.1, "sd": 0.0, "hl": 0.14, "fd": 5, "fr": "crop", "fl": 2, "fc": 0.9}, # french crop navalhado
	{"tp": 0.2, "sd": 0.0, "hl": 0.2, "fd": 5, "sp": 3, "tx": "curl"}, # franja cacheada navalhada
	{"tp": 0.02, "sd": 0.0, "tx": "dots", "op": 0.7, "lu": 1}, # máquina 1 com contorno
	{"tp": 0.15, "sd": 0.0, "hl": 0.04, "fd": 2, "sp": 5, "fl": 1}, # texturizado de lado com degradê
	{"tp": 0.56, "sd": 0.5, "sp": 3, "tx": "coil", "bk": "afro", "lu": 1}, # black power redondo
	{"tp": 0.4, "sd": 0.0, "fd": 5, "sp": 3, "tx": "coil", "lu": 1}, # afro alto navalhado
	{"tp": 0.5, "sd": 0.0, "fd": 5, "sp": 1, "tx": "coil", "lu": 1}, # high top navalhado
	{"tp": 0.22, "sd": 0.12, "tx": "coil", "fr": "twists", "sb": 0.1}, # twists médios
	{"tp": 0.03, "sd": 0.0, "fd": 2, "tx": "braid_zig", "op": 0.8}, # nagô em zigue-zague com degradê
	{"tp": 0.2, "sd": 0.0, "fd": 2, "tx": "coil", "fr": "sponge", "lu": 1}, # esponja alta
	{"tp": 0.16, "sd": 0.02, "fd": 5, "tx": "locs", "bk": "dreads", "sb": 0.08}, # locs com degradê navalhado
	{"tp": 0.05, "sd": 0.0, "fd": 5, "tx": "coil", "bk": "puff", "lu": 1}, # afro puff com degradê
	{"tp": 0.025, "sd": 0.0, "fd": 1, "tx": "waves", "op": 0.9}, # waves 360
	{"tp": 0.24, "sd": 0.14, "sp": 3, "tx": "coil", "fr": "shaved_part", "lu": 1}, # crespo médio com risco
	{"tp": 0.3, "sd": 0.0, "fd": 3, "sp": 4, "tx": "coil", "lu": 1}, # frohawk
	{"tp": 0.28, "sd": 0.0, "fd": 2, "sp": 3, "tx": "curl", "lu": 1}, # cachos definidos com degradê
	{"tp": 0.26, "sd": 0.2, "sp": 3, "tx": "coil", "sb": 0.06}, # crespo médio natural
	{"tp": 0.34, "sd": 0.0, "fd": 4, "sp": 3, "tx": "curl", "lu": 1}, # high top cacheado com pontas descoloridas
	{"tp": 0.08, "sd": 0.03, "sb": 0.18, "bk": "long", "gl": 0.65, "fl": 0}, # longo liso molhado para trás
	{"tp": 0.1, "sd": 0.07, "hl": 0.16, "fd": 0, "fr": "crop", "fl": 1, "fc": 1.0, "lu": 1}, # franja reta curta
	{"tp": 0.0, "sd": 0.0, "fd": 3, "sp": 4, "ck": "spikes"}, # moicano com pontas descoloridas
	{"tp": 0.02, "sd": 0.0, "tx": "dots", "op": 0.5, "fr": "halfmoon"}, # meia-lua na franja
	{"tp": 0.14, "sd": 0.0, "fd": 2, "fr": "quiff", "ph": 1.1, "gl": 0.2, "dz": 1}, # topete descolorido com laterais escuras
	{"tp": 0.24, "sd": 0.0, "fd": 2, "sp": 3, "tx": "curl", "dz": 1}, # cachinhos descoloridos no alto
	{"tp": 0.2, "sd": 0.0, "fd": 5, "sp": 3, "tx": "coil", "dz": 1, "lu": 1}, # crespo descolorido no alto
	{"tp": 0.03, "sd": 0.0, "fd": 1, "tx": "braid", "op": 0.82}, # tranças nagô descoloridas
	{"tp": 0.2, "sd": 0.04, "fd": 2, "tx": "coil", "fr": "twists"}, # twists com pontas descoloridas
	{"tp": 0.22, "sd": 0.06, "fd": 1, "tx": "coil", "fr": "twists"}, # twists tingidos de vermelho
	{"tp": 0.16, "sd": 0.0, "fd": 5, "fr": "quiff", "ph": 1.3, "sp": 2, "gl": 0.3, "lu": 1}, # topete alto arrepiado com degradê
	{"tp": 0.13, "sd": 0.03, "sp": 2, "fd": 1, "gl": 0.2}, # espetado com luzes
	{"tp": 0.04, "sd": 0.0, "fd": 3, "sp": 4, "tx": "coil", "hh": 0.8}, # moicano descolorido
	{"tp": 0.03, "sd": 0.0, "fd": 1, "sp": 4, "mk": 1, "fr": "design_both", "tx": "dots", "op": 0.9, "sa": 0.85}, # moicano com desenhos laterais
	{"tp": 0.0, "sd": 0.0, "fd": 3, "sp": 4, "hh": 1.9, "gl": 0.35}, # crista alta
	{"tp": 0.5, "sd": 0.45, "sp": 3, "tx": "curl", "bk": "afro_curl", "ar": 1.3, "fr": "curl_fringe", "hl": 0.06, "bc": 1}, # afro gigante loiro
	{"tp": 0.55, "sd": 0.5, "sp": 3, "tx": "coil", "bk": "afro", "ar": 1.45}, # black power gigante
	{"tp": 0.42, "sd": 0.4, "sp": 3, "tx": "curl", "bk": "afro_curl", "ar": 1.02, "bc": 1, "hl": 0.1}, # cachos armados gigantes
	{"tp": 0.16, "sd": 0.14, "tx": "locs", "bk": "dreads", "fr": "braid_locks", "lk": 1.1, "sb": 0.2}, # dreads longos volumosos
	{"tp": 0.12, "sd": 0.1, "tx": "locs", "bk": "dreads", "sb": 0.1, "fr": "band"}, # dreads com faixa
	{"tp": 0.1, "sd": 0.1, "sb": 0.25, "bk": "long", "fr": "locks", "lk": 1.2, "fl": 3, "fr2": "band"}, # longo com faixa
	{"tp": 0.26, "sd": 0.26, "sp": 3, "tx": "curl", "sb": 0.3, "bk": "curly_long", "fr": "band"}, # cacheado longo com faixa
	{"tp": 0.06, "sd": 0.04, "bk": "pony", "gl": 0.2, "fr": "locks", "lk": 0.3, "fl": 3, "sb": 0.1}, # preso para trás com mechas soltas
	{"tp": 0.08, "sd": 0.04, "fd": 1, "fl": 1, "bk": "rattail"}, # rabinho trançado na nuca
	{"tp": 0.0, "sd": 0.0, "fd": 3, "sp": 4, "ck": "spikes"}, # moicano tingido de azul
	{"tp": 0.1, "sd": 0.03, "fd": 1, "sp": 5, "fl": 1, "dz": 2, "dc": "#B8222C"}, # listra tingida de vermelho no meio
	{"tp": 0.14, "sd": 0.0, "fd": 3, "gl": 0.5, "fl": 0, "fr": "shaved_part"}, # undercut para trás com risco
	{"tp": 0.14, "sd": 0.0, "fd": 5, "tx": "coil", "fr": "sponge", "lu": 1}, # esponja descolorida
	{"tp": 0.05, "sd": 0.02, "fd": 1, "tx": "braid", "op": 0.8, "fr": "bunches"}, # tufinhos trançados tingidos de verde
	{"tp": 0.36, "sd": 0.28, "sp": 3, "tx": "coil", "sb": 0.42}, # black power com costeletas longas
	{"tp": 0.16, "sd": 0.06, "gl": 0.55, "fl": 0, "bk": "mullet", "sb": 0.1}, # para trás volumoso até a nuca
	{"tp": 0.12, "sd": 0.05, "sb": 0.05, "tx": "wavy", "bk": "long", "fl": 1, "fr": "part", "gl": 0.15}, # longo ondulado atrás das orelhas
	{"tp": 0.14, "sd": 0.0, "fd": 2, "tx": "wavy", "fl": 1}, # ondulado com degradê
	{"tp": 0.26, "sd": 0.16, "sp": 3, "tx": "curl", "sb": 0.06, "hl": 0.12, "fr": "curl_fringe"}, # cacheado médio com franja
	{"tp": 0.1, "sd": 0.0, "fd": 5, "fl": 1, "fr": "part", "lu": 1, "gl": 0.15}, # repartido navalhado
	{"tp": 0.16, "sd": 0.03, "fd": 1, "tx": "coil", "fr": "twists"}, # twists curtos com degradê baixo
	{"tp": 0.15, "sd": 0.08, "sb": 0.1, "fl": 1, "fr": "side_fringe", "gl": 0.2}, # médio penteado de lado
	{"tp": 0.3, "sd": 0.04, "fd": 1, "sp": 3, "tx": "curl"}, # cacheado com laterais curtas
	{"tp": 0.08, "sd": 0.02, "fd": 1, "fl": 1, "fr": "part", "gl": 0.5}, # social com gel
	{"tp": 0.11, "sd": 0.06, "sb": 0.06, "fl": 3, "fr": "curtain"}, # curto repartido ao meio
	{"tp": 0.22, "sd": 0.06, "fd": 1, "sp": 3, "tx": "coil", "lu": 1}, # crespo médio com degradê baixo
	{"tp": 0.12, "sd": 0.04, "fd": 1, "fr": "quiff", "ph": 0.75}, # topete curto natural
	{"tp": 0.03, "sd": 0.0, "fd": 3, "bk": "knot", "tx": "curl", "gl": 0.1}, # coque samurai cacheado
	{"tp": 0.03, "sd": 0.0, "fd": 2, "tx": "braid", "op": 0.8, "fr": "shaved_part"}, # nagô com risco lateral
	{"tp": 0.08, "sd": 0.04, "tx": "wavy", "bk": "bun_low", "fl": 0, "gl": 0.15}, # ondulado preso em coque baixo
	{"tp": 0.16, "sd": 0.0, "fd": 2, "fl": 0, "gl": 0.25, "sp": 5}, # para trás desarrumado com degradê
	{"tp": 0.2, "sd": 0.12, "sb": 0.16, "sp": 5, "tx": "wavy", "bk": "long_short", "hl": 0.08, "fr": "curtain", "fl": 2}, # wolf cut
	{"tp": 0.14, "sd": 0.07, "sb": 0.08, "fl": 2, "hl": 0.14, "fr": "side_fringe_long", "gl": 0.3}, # franja vírgula
	{"tp": 0.2, "sd": 0.1, "sb": 0.08, "sp": 3, "tx": "wavy", "hl": 0.1, "fr": "curtain", "fl": 2, "gl": 0.1}, # permanente coreana
	{"tp": 0.17, "sd": 0.0, "fd": 2, "sp": 1, "fl": 0, "lu": 1}, # flat top
	{"tp": 0.06, "sd": 0.03, "fl": 1, "fr": "part", "gl": 0.35, "op": 0.82}, # penteado por cima
	{"tp": 0.09, "sd": 0.05, "sb": 0.05, "fd": 1, "fl": 1, "fr": "part", "gl": 0.15}, # social clássico
	{"tp": 0.13, "sd": 0.09, "sb": 0.18, "fl": 3, "fr": "curtain", "bk": "long_short", "hl": 0.08}, # cortina anos 90
	{"tp": 0.12, "sd": 0.1, "sb": 0.2, "fl": 1, "bk": "long_short", "fr": "side_fringe", "gl": 0.25}, # liso na altura do ombro
	{"tp": 0.32, "sd": 0.0, "fd": 3, "sp": 3, "tx": "curl", "hl": 0.05, "sa": 0.12}, # cacheado longo com undercut
	{"tp": 0.17, "sd": 0.0, "fd": 5, "fr": "quiff", "sp": 5, "ph": 0.9, "lu": 1}, # skin fade com topete texturizado
	{"tp": 0.04, "sd": 0.02, "tx": "braid", "op": 0.85, "bk": "pony", "lu": 1}, # tranças finas presas
	{"tp": 0.045, "sd": 0.025, "tx": "braid_zig", "bk": "bun_low", "lu": 1},
	{"tp": 0.17, "sd": 0.06, "sp": 3, "fd": 4, "tx": "curl", "bk": "mullet", "hl": 0.06},
	{"tp": 0.2, "sd": 0.025, "fd": 2, "fl": 1, "tx": "wavy", "fr": "quiff", "fr2": "shaved_part"},
	{"tp": 0.17, "sd": 0.08, "tx": "locs", "fr": "braid_locks", "lk": 0.45, "fr2": "band"},
	# 240+ (1.15)
	{"tp": 0.06, "sd": 0.03, "fl": 3, "gl": 0.15, "fr": "dutch", "bn": 2}, # duas tranças boxeadoras
	{"tp": 0.06, "sd": 0.03, "fl": 0, "gl": 0.15, "fr": "dutch", "bn": 1}, # trança única no meio
	{"tp": 0.03, "sd": 0.0, "fd": 2, "fr": "dutch", "bn": 4, "lu": 1}, # nagô grosso para trás
	{"tp": 0.03, "sd": 0.0, "fd": 2, "fr": "dutch", "bn": 2, "tl": 0.0}, # duas tranças com degradê
	{"tp": 0.06, "sd": 0.03, "fl": 0, "gl": 0.2, "fr": "dutch", "bn": 1, "bk": "bun_low"}, # trança no meio com coque
	# 245+ (1.41.0): barbearia de lutador, laterais na navalha
	{"tp": 0.06, "sd": 0.0, "fd": 5, "fl": 1, "op": 0.95}, # militar com degradê navalhado
	{"tp": 0.1, "sd": 0.0, "fd": 5, "fr": "quiff", "fl": 0, "gl": 0.1}, # topete curto com degradê navalhado
	{"tp": 0.08, "sd": 0.0, "fd": 5, "hl": 0.14, "fr": "fringe", "fl": 2}, # franja curta com degradê navalhado
	{"tp": 0.11, "sd": 0.0, "fd": 5, "tx": "wavy", "fl": 0, "gl": 0.15}, # ondulado para trás com degradê navalhado
	{"tp": 0.06, "sd": 0.0, "fd": 5, "tx": "coil", "lu": 1, "op": 0.95}, # crespo curto com degradê navalhado e contorno
	# 250+ (1.48.0): low taper (degradê só na costeleta e na nuca) e cortes de barbearia de hoje
	{"tp": 0.12, "sd": 0.04, "fd": 1, "hl": 0.13, "fr": "fringe", "fl": 2, "sp": 5}, # low taper com franja texturizada
	{"tp": 0.26, "sd": 0.04, "fd": 1, "sp": 3, "tx": "curl", "hl": 0.07, "fr": "curl_fringe"}, # cachos no alto com low taper
	{"tp": 0.13, "sd": 0.04, "fd": 1, "sp": 3, "tx": "coil", "lu": 1}, # crespo curto com low taper e contorno
	{"tp": 0.07, "sd": 0.03, "fd": 1, "fl": 2, "hl": 0.06, "fr": "crop", "fc": 0.55, "op": 0.95}, # curto para a frente com entradas
	{"tp": 0.15, "sd": 0.05, "fd": 1, "sb": 0.06, "fl": 0, "gl": 0.25, "tx": "wavy"}, # médio para trás com taper
	{"tp": 0.17, "sd": 0.07, "fd": 1, "sb": 0.06, "tx": "wavy", "fr": "side_fringe", "fl": 1}, # ondulado médio de lado com taper
	{"tp": 0.11, "sd": 0.0, "fd": 2, "hl": 0.13, "fr": "crop", "fl": 2, "sp": 5, "fc": 0.8}, # crop texturizado com mid fade
	{"tp": 0.04, "sd": 0.01, "fd": 1, "tx": "dots", "op": 0.9}, # máquina 2 com low taper
	# 1.95.0
	{"tp": 0.018, "sd": 0.0, "fd": 5, "sa": 0.06, "tx": "dots", "op": 0.74, "lu": 1, "slashes": 2}, # Máquina zero com duas riscas
	{"tp": 0.108, "sd": 0.012, "fd": 2, "fl": 2, "hl": 0.12, "fr": "crop", "fc": 0.68, "sp": 5, "locks": 1}, # Crop francês com franja irregular
	{"tp": 0.18, "sd": 0.04, "fd": 1, "tx": "wavy", "fl": 1, "fr": "quiff", "ph": 1.14, "gl": 0.22, "locks": -1}, # Topete com onda lateral
	{"tp": 0.25, "sd": 0.067, "fd": 4, "sp": 3, "tx": "curl", "fr": "curl_fringe", "hl": 0.095, "locks": 1}, # Cachos soltos com degradê em arco
	{"tp": 0.21, "sd": 0.056, "fd": 2, "sp": 3, "tx": "coil", "lu": 1, "slashes": 2}, # Crespo esculpido com duas riscas
	{"tp": 0.047, "sd": 0.015, "fd": 1, "tx": "waves", "lu": 1, "arc": 1}, # Waves com risca em curva
	{"tp": 0.156, "sd": 0.01, "bk": "mullet", "fd": 4, "tx": "wavy", "fr": "fringe", "hl": 0.085, "slashes": 2}, # Mullet ondulado com risca dupla
	{"tp": 0.17, "sd": 0.122, "tx": "wavy", "fl": 3, "bk": "long_short", "fr": "curtain", "hl": 0.12, "locks": 2}, # Cortina média com pontas soltas
	{"tp": 0.23, "sd": 0.05, "fd": 4, "fr": "twists", "tx": "coil", "lu": 1}, # Twists médios com degradê em arco
	{"tp": 0.27, "sd": 0.0, "fd": 3, "fr": "locs_top", "tx": "locs", "slashes": 1}, # Locs altas com laterais raspadas
	{"tp": 0.27, "sd": 0.016, "fd": 4, "tx": "curl", "fr": "curl_fringe", "hl": 0.055, "bk": "mullet", "sp": 3}, # Moicano de cachos em degradê
	{"tp": 0.14, "sd": 0.066, "fd": 1, "tx": "wavy", "fr": "side_fringe", "hl": 0.11, "fl": 1, "locks": -1}, # Ondulado com franja em S
	{"tp": 0.048, "sd": 0.026, "fl": 0, "fr": "dutch", "bn": 3, "bk": "bun_low", "sweep": 0.075}, # Três tranças com coque baixo
	{"tp": 0.042, "sd": 0.018, "fd": 2, "fr": "dutch", "bn": 6, "lu": 1, "sweep": 0.135}, # Nagô com seis linhas curvas
	{"tp": 0.065, "sd": 0.054, "tx": "braid_zig", "bk": "pony", "lu": 1, "gl": 0.18}, # Tranças em zigue-zague com rabo alto
	{"tp": 0.06, "sd": 0.042, "fl": 3, "fr": "dutch", "bn": 2, "sweep": 0.11, "fr2": "part"}, # Duas tranças com risca curva
	{"tp": 0.087, "sd": 0.07, "fl": 0, "bk": "bun_low", "fr": "locks", "lk": 0.54, "tx": "wavy", "gl": 0.12}, # Coque baixo com mechas onduladas
	{"tp": 0.15, "sd": 0.064, "fl": 0, "bk": "pony", "fr": "curl_fringe", "hl": 0.042, "tx": "curl", "sp": 3}, # Rabo alto com cachos na testa
	{"tp": 0.075, "sd": 0.05, "tx": "braid", "fr": "dutch", "bn": 5, "bk": "puff", "sweep": 0.025}, # Afro puff com tranças na raiz
	{"tp": 0.16, "sd": 0.082, "tx": "locs", "bk": "dread_bun", "fr": "braid_locks", "lk": 0.52}, # Locs presas com mechas laterais
	{"tp": 0.125, "sd": 0.088, "sb": 0.18, "fl": 1, "tx": "str", "fr": "locks", "lk": 1.17, "fr2": "part", "bk": "long", "gl": 0.18}, # Liso longo com risca deslocada
	{"tp": 0.21, "sd": 0.19, "sb": 0.24, "sp": 3, "tx": "curl", "bk": "curly_long", "fr": "curl_fringe", "hl": 0.11, "locks": 1}, # Cacheado longo em camadas
	{"tp": 0.152, "sd": 0.082, "hl": 0.08, "fr": "curtain", "fl": 3, "locks": 2}, # Corte médio com franja partida
	{"tp": 0.08, "sd": 0.041, "fd": 1, "fl": 0, "fr": "quiff", "ph": 0.59, "fc": 0.75, "gl": 0.1, "locks": 1}, # Topete baixo com entradas naturais
	# 1.96.0
	{"tp": 0.034, "sd": 0.005, "fd": 2, "sa": 0.25, "tx": "dots", "op": 0.89, "lu": 1, "razor": "raio"}, # Raspado com raio lateral
	{"tp": 0.054, "sd": 0.013, "fd": 1, "tx": "waves", "lu": 1, "razor": "arcos"}, # Waves com duas curvas
	{"tp": 0.068, "sd": 0.035, "fr": "edgar", "hl": 0.036, "fd": 1, "fc": 0.54, "fl": 2}, # César com franja curta
	{"tp": 0.224, "sd": 0.037, "fr": "quiff", "ph": 1.34, "tx": "wavy", "fl": 1, "gl": 0.16, "razor": "par"}, # Topete alto com risca dupla
	{"tp": 0.108, "sd": 0.017, "fd": 3, "fr": "crop", "fc": 0.59, "hl": 0.085, "locks": 2, "peak": 0.11}, # Degradê com franja em V
	{"tp": 0.184, "sd": 0.063, "fd": 2, "tx": "curl", "fr": "curl_fringe", "hl": 0.072, "sp": 3, "razor": "raio"}, # Cachos com têmporas riscadas
	{"tp": 0.317, "sd": 0.084, "fd": 2, "lu": 1, "tx": "coil", "sp": 3, "razor": "arcos"}, # Crespo alto com faixa curva
	{"tp": 0.176, "sd": 0.014, "fd": 3, "bk": "mullet", "fr": "fringe", "hl": 0.036, "peak": 0.14, "sp": 3}, # Moicano baixo em V
	{"tp": 0.136, "sd": 0.048, "tx": "wavy", "fl": 0, "gl": 0.25, "fr": "part", "locks": -1, "fd": 1}, # Ondas para trás com entradas
	{"tp": 0.065, "sd": 0.006, "fd": 4, "lu": 1, "tx": "dots", "slashes": 3}, # Corte militar com três riscos
	{"tp": 0.219, "sd": 0.087, "fr": "curl_fringe", "tx": "curl", "bk": "mullet", "hl": 0.125, "sp": 3}, # Mullet de cachos soltos
	{"tp": 0.157, "sd": 0.045, "fd": 1, "lu": 1, "fr": "locs_top", "tx": "locs"}, # Locs curtas com degradê baixo
	{"tp": 0.153, "sd": 0.037, "fd": 2, "tx": "coil", "lu": 1, "razor": "cruz"}, # Crespo com desenho em X
	{"tp": 0.135, "sd": 0.028, "fl": 1, "tx": "wavy", "fr": "shaved_part", "gl": 0.22, "locks": 1, "fd": 2}, # Risca de navalha com ondas
	{"tp": 0.151, "sd": 0.025, "fr": "twists", "fd": 2, "tx": "coil", "arc": 1, "sp": 3}, # Degradê com topo em espiral
	{"tp": 0.171, "sd": 0.046, "fr": "side_fringe_long", "tx": "wavy", "fl": 1, "fd": 4, "slashes": 1}, # Franja longa com risco lateral
	{"tp": 0.072, "sd": 0.011, "fd": 3, "fl": 0, "bk": "dread_bun", "razor": "par", "gl": 0.16}, # Coque com laterais riscadas
	{"tp": 0.29, "sd": 0.012, "fr": "quiff", "ph": 1.46, "fl": 0, "fd": 5, "gl": 0.34, "locks": -1}, # Pompadour com degradê alto
	{"tp": 0.327, "sd": 0.201, "tx": "coil", "sp": 3, "sb": 0.21, "fr": "sponge"}, # Afro arredondado com costeletas
	{"tp": 0.162, "sd": 0.078, "fr": "curtain", "tx": "wavy", "fl": 3, "locks": 2, "hl": 0.071, "streak": 0.64}, # Corte médio com mechas claras
	{"tp": 0.058, "sd": 0.023, "fr": "dutch", "bn": 5, "fan": 0.49, "fd": 1}, # Nagô em leque
	{"tp": 0.06, "sd": 0.024, "fr": "dutch", "bn": 4, "sweep": 0.09, "wave": 2, "bk": "pony"}, # Tranças em S com rabo alto
	{"tp": 0.051, "sd": 0.024, "fr": "dutch", "bn": 7, "sweep": -0.046, "bk": "bun_low"}, # Sete tranças com coque
	{"tp": 0.074, "sd": 0.06, "fr": "dutch", "bn": 2, "sweep": -0.065, "twine": 1}, # Tranças duplas com mecha clara
	{"tp": 0.05, "sd": 0.033, "fr": "dutch", "bn": 6, "fan": 0.34, "gap": 0.065, "fd": 2, "lu": 1}, # Tranças com risca central
	{"tp": 0.125, "sd": 0.052, "fl": 1, "fr": "side_fringe", "hl": 0.094, "bk": "bun_low", "locks": -1}, # Coque com franja lateral
	{"tp": 0.072, "sd": 0.042, "fr": "dutch", "bn": 5, "sweep": -0.083, "bk": "puff", "twine": 2}, # Coque alto com tranças claras
	{"tp": 0.096, "sd": 0.068, "fl": 0, "fr": "locks", "lk": 0.66, "bk": "pony", "gl": 0.19, "streak": 0.83}, # Rabo de cavalo com mechas
	{"tp": 0.151, "sd": 0.126, "tx": "wavy", "fl": 1, "fr": "locks", "lk": 1.1, "bk": "long", "locks": 1, "streak": 0.73}, # Longo ondulado com luzes
	{"tp": 0.075, "sd": 0.055, "tx": "braid", "fr": "dutch", "bn": 3, "bk": "puff", "sweep": 0.109, "wave": 2}, # Três tranças em S com puff
	{"tp": 0.038, "sd": 0.019, "tx": "dots", "fd": 1, "op": 0.82, "fc": 0.72}, # Militar sombreado com nuca baixa
	{"tp": 0.116, "sd": 0.053, "tx": "str", "fd": 1, "fl": 1, "fr": "shaved_part", "gl": 0.16, "locks": -1}, # Degradê baixo com risca fina
	{"tp": 0.147, "sd": 0.035, "tx": "wavy", "fd": 2, "fr": "crop", "fc": 0.72, "hl": 0.061, "streak": 0.61, "tone": "#B46D48"}, # Crop curto com pontas acobreadas
	{"tp": 0.207, "sd": 0.109, "fd": 1, "tx": "curl", "dz": 1, "dc": "#B48C64", "fr": "curl_fringe", "hl": 0.019, "sp": 3}, # Taper de cachos com raiz escura
	{"tp": 0.198, "sd": 0.118, "fr": "sponge", "tx": "coil", "fd": 4, "lu": 1}, # Crespo esponjado com arco na nuca
	{"tp": 0.054, "sd": 0.008, "fd": 5, "tx": "waves", "lu": 1, "slashes": 1}, # Ondas curtas com contorno de navalha
	{"tp": 0.127, "sd": 0.062, "tx": "str", "fr": "side_fringe", "fl": 1, "fd": 1, "locks": 1, "hl": 0.05}, # Franja curta em diagonal com taper
	{"tp": 0.293, "sd": 0.021, "fr": "curl_fringe", "tx": "curl", "hl": 0.024, "sp": 3, "fd": 3, "sa": 0.04}, # Cachos altos com base raspada
	{"tp": 0.137, "sd": 0.107, "tx": "wavy", "bk": "mullet", "fr": "fringe", "hl": 0.053, "fd": 4, "fc": 0.67}, # Mullet curto com ondas naturais
	{"tp": 0.173, "sd": 0.068, "tx": "wavy", "fr": "quiff", "ph": 0.93, "fl": 1, "fd": 1, "fr2": "part", "part_at": 0.117}, # Topete texturizado de lado
	{"tp": 0.22, "sd": 0.041, "tx": "locs", "fr": "locs_top", "fd": 2, "streak": 0.61, "tone": "#D49D62"}, # Locs curtas com pontas de mel
	{"tp": 0.157, "sd": 0.119, "fr": "curtain", "tx": "wavy", "fl": 3, "fr2": "part", "part_at": 0.029, "hl": 0.073, "gl": 0.28}, # Meio repartido úmido
	{"tp": 0.044, "sd": 0.021, "tx": "str", "fr": "dutch", "bn": 7, "fan": 0.26, "fd": 1, "feed": 1, "sweep": 0.051}, # Nagô fino com três linhas largas
	{"tp": 0.052, "sd": 0.038, "tx": "str", "fr": "dutch", "bn": 8, "bk": "bun_low", "feed": 2, "lu": 1}, # Tranças retas com coque rente
	{"tp": 0.062, "sd": 0.049, "tx": "str", "fr": "dutch", "bn": 2, "gap": 0.027, "fan": 0.08, "fl": 3, "tl": 1.22, "wisp": 0.38}, # Duas tranças boxeadoras até os ombros
	{"tp": 0.083, "sd": 0.084, "fr": "dutch", "tx": "wavy", "bn": 1, "sweep": 0.16, "tl": 1.25, "wisp": 0.75, "fl": 1}, # Trança lateral com fios soltos
	{"tp": 0.066, "sd": 0.057, "fr": "dutch", "tx": "str", "bn": 7, "bk": "pony", "feed": 1, "fan": 0.51, "tail": "curl", "height": 0.72, "wisp": 0.36}, # Nagô em leque com rabo cacheado
	{"tp": 0.068, "sd": 0.041, "fr": "dutch", "tx": "str", "bn": 3, "fan": 0.18, "bk": "bun", "knot": "woven", "twine": 1}, # Três tranças com coque alto trançado
	{"tp": 0.088, "sd": 0.049, "fl": 3, "bk": "bun", "tx": "str", "fr": "part", "part_at": 0.0, "knot": "sleek", "gl": 0.22, "wisp": 0.23}, # Coque alto liso com risca central
	{"tp": 0.071, "sd": 0.058, "fl": 1, "tx": "str", "bk": "bun_low", "fr": "part", "part_at": 0.116, "knot": "sleek", "gl": 0.19}, # Coque baixo de bailarina
	{"tp": 0.158, "sd": 0.132, "fl": 0, "bk": "bun", "tx": "curl", "wisp": 1.16, "knot": "loose"}, # Coque solto com espirais nas têmporas
	{"tp": 0.072, "sd": 0.051, "fr": "dutch", "bn": 6, "gap": 0.041, "tx": "str", "bk": "puffs2", "knot": "woven", "fan": 0.25}, # Dois coques com tranças de raiz
	{"tp": 0.119, "sd": 0.085, "fr": "curl_fringe", "tx": "coil", "bk": "puff", "hl": 0.057, "wisp": 0.59}, # Puff alto com cachos na testa
	{"tp": 0.081, "sd": 0.069, "tx": "str", "fl": 0, "bk": "pony", "tail": "str", "height": 0.93, "wisp": 0.33, "gl": 0.22}, # Rabo alto liso com base enrolada
	{"tp": 0.095, "sd": 0.093, "fr": "part", "part_at": 0.083, "tx": "wavy", "bk": "pony", "tail": "wavy", "height": 0.22, "streak": 0.65, "wisp": 0.89}, # Rabo baixo ondulado com mechas de mel
	{"tp": 0.091, "sd": 0.051, "tx": "str", "fr": "dutch", "bn": 4, "fan": 0.03, "bk": "pony", "tail": "curl", "height": 0.62, "feed": 2, "wisp": 0.86}, # Rabo cacheado com laterais trançadas
	{"tp": 0.127, "sd": 0.158, "fr": "locks", "fr2": "part", "part_at": 0.036, "lk": 1.32, "tx": "str", "bk": "long", "gl": 0.18, "fl": 3, "wisp": 0.36}, # Longo liso em camadas
	{"tp": 0.174, "sd": 0.162, "fr": "locks", "fr2": "part", "part_at": 0.101, "lk": 1.36, "tx": "wavy", "bk": "long", "fl": 1, "streak": 0.76, "tone": "#BC7251"}, # Longo ondulado com reflexos cobre
	{"tp": 0.151, "sd": 0.156, "fr": "locks", "fr2": "side_fringe", "lk": 0.96, "tx": "wavy", "bk": "long_short", "fl": 1, "hl": 0.061}, # Chanel ondulado repartido de lado
	{"tp": 0.236, "sd": 0.196, "fr": "locks", "fr2": "part", "part_at": 0.046, "lk": 1.17, "tx": "curl", "bk": "curly_long", "wisp": 0.93, "sp": 3}, # Cachos em camadas com laterais soltas
	{"tp": 0.197, "sd": 0.088, "fr": "side_fringe_long", "tx": "wavy", "fl": 1, "fd": 1, "locks": -1, "hl": 0.085}, # Pixie assimétrico com nuca baixa
	{"tp": 0.064, "sd": 0.019, "fr": "dutch", "bn": 5, "feed": 2, "sweep": -0.095, "tx": "str", "bk": "bun_low", "knot": "woven", "fd": 3, "sa": 0.05, "slashes": 2}, # Undercut com tranças e coque lateral
	{"tp": 0.044, "sd": 0.017, "tx": "dots", "fd": 1, "op": 0.86, "wing": 0.85}, # Máquina baixa com têmporas grisalhas
	{"tp": 0.118, "sd": 0.046, "tx": "wavy", "fd": 1, "fr": "crop", "hl": 0.074, "fc": 0.53, "locks": 1}, # César ondulado com degradê na nuca
	{"tp": 0.153, "sd": 0.018, "tx": "str", "fd": 3, "sa": 0.06, "fr": "fringe", "hl": 0.102, "fl": 1, "locks": -1}, # Degradê alto com franja quebrada
	{"tp": 0.197, "sd": 0.151, "tx": "coil", "fd": 1, "sp": 5, "lu": 1}, # Afro curto de têmpora baixa
	{"tp": 0.151, "sd": 0.112, "tx": "str", "fl": 1, "fr": "part", "part_at": 0.178, "gl": 0.11, "locks": 1, "wing": 0.93}, # Risca lateral com grisalho nas têmporas
	{"tp": 0.203, "sd": 0.046, "tx": "wavy", "fr": "quiff", "ph": 0.94, "fd": 2, "fl": 0, "streak": 0.94, "tone": "#DAC391"}, # Topete com pontas descoloridas
	{"tp": 0.246, "sd": 0.136, "tx": "curl", "fd": 1, "sp": 3, "wing": 0.88, "fr": "curl_fringe", "hl": 0.052}, # Cachos médios com têmporas prateadas
	{"tp": 0.212, "sd": 0.117, "tx": "curl", "fd": 4, "fr": "curl_fringe", "bk": "mullet", "hl": 0.108, "sp": 5}, # Franja de cachos com nuca longa
	{"tp": 0.178, "sd": 0.013, "tx": "coil", "sp": 4, "fd": 4, "sa": 0.12}, # Moicano curto com textura crespa
	{"tp": 0.07, "sd": 0.022, "tx": "str", "fr": "dutch", "bn": 6, "feed": 1, "fan": 0.17, "hook": 0.142, "fd": 1}, # Nagô arqueado com degradê baixo
	{"tp": 0.079, "sd": 0.051, "tx": "str", "fr": "dutch", "bn": 2, "gap": 0.046, "fan": 0.19, "hook": 0.124, "twine": 2, "tone": "#BC784D", "fl": 3, "tl": 1.16, "wisp": 0.61}, # Boxeadoras curvas com fios de cobre
	{"tp": 0.101, "sd": 0.088, "tx": "wavy", "fr": "dutch", "bn": 1, "tl": 1.13, "wisp": 0.99, "sweep": -0.062, "fl": 3}, # Trança francesa com nós na nuca
	{"tp": 0.082, "sd": 0.048, "tx": "str", "fr": "dutch", "bn": 2, "gap": 0.026, "hook": 0.074, "fl": 3, "bk": "bun_low", "knot": "woven", "wisp": 0.52}, # Tranças duplas com coque baixo
	{"tp": 0.081, "sd": 0.057, "tx": "str", "fr": "dutch", "bn": 8, "feed": 1, "gap": 0.022, "fan": 0.17, "hook": 0.155, "bk": "puffs2", "knot": "woven", "wisp": 0.28}, # Nagô em arcos com dois coques
	{"tp": 0.073, "sd": 0.045, "tx": "str", "fr": "dutch", "bn": 5, "feed": 2, "twine": 2, "tone": "#D8A762", "sweep": 0.061, "wave": 2, "bk": "bun", "knot": "woven"}, # Cinco tranças com coque e linha dourada
	{"tp": 0.085, "sd": 0.078, "tx": "str", "fr": "dutch", "bn": 9, "fan": 0.34, "hook": -0.058, "feed": 2, "bk": "puff", "wisp": 0.69}, # Nagô radial com puff alto
	{"tp": 0.089, "sd": 0.065, "tx": "str", "fr": "dutch", "bn": 6, "fan": 0.23, "hook": 0.156, "bk": "pony", "height": 0.96, "tail": "wavy", "wisp": 0.64}, # Rabo alto com seis tranças curvas
	{"tp": 0.093, "sd": 0.068, "tx": "str", "fr": "dutch", "bn": 4, "feed": 1, "fan": 0.17, "sweep": 0.088, "bk": "pony", "height": 0.21, "tail": "curl", "wisp": 1.09}, # Rabo baixo com quatro tranças e cachos
	{"tp": 0.132, "sd": 0.106, "tx": "wavy", "fr": "curtain", "fr2": "part", "part_at": 0.035, "fl": 3, "hl": 0.074, "bk": "pony", "height": 0.64, "tail": "wavy", "streak": 0.88, "tone": "#BC5936", "wisp": 0.76}, # Rabo de cavalo ruivo com franja partida
	{"tp": 0.157, "sd": 0.12, "tx": "coil", "fr": "curl_fringe", "bk": "puffs2", "wisp": 0.72, "hl": 0.088, "sp": 3}, # Puff duplo com franja de cachos
	{"tp": 0.122, "sd": 0.097, "tx": "str", "fr": "side_fringe", "fr2": "part", "part_at": 0.141, "fl": 1, "bk": "bun", "knot": "sleek", "hl": 0.062, "wisp": 0.51}, # Coque preso com franja de lado
	{"tp": 0.164, "sd": 0.181, "tx": "wavy", "fr": "locks", "fr2": "part", "part_at": 0.012, "fl": 3, "lk": 1.48, "bk": "long", "streak": 0.89, "tone": "#CB935A", "wisp": 0.64}, # Ondas longas com mechas cor de mel
	{"tp": 0.216, "sd": 0.183, "tx": "curl", "fr": "locks", "fr2": "curl_fringe", "hl": 0.038, "lk": 0.92, "bk": "long_short", "sp": 3, "streak": 0.58, "tone": "#AF6138"}, # Chanel curto com cachos de cobre
	{"tp": 0.167, "sd": 0.091, "tx": "wavy", "fr": "side_fringe", "fd": 1, "fl": 1, "locks": -1, "hl": 0.099, "wing": 0.74}, # Pixie ondulado com têmporas prateadas
	{"tx": "dots", "tp": 0.012, "sd": 0.008, "fd": 5, "op": 0.54, "fc": 0.27}, # Máquina zero com sombra na testa
	{"tx": "dots", "tp": 0.041, "sd": 0.024, "fd": 1, "op": 0.84, "sb": 0.063}, # Militar baixo com contorno natural
	{"tx": "dots", "tp": 0.04, "sd": 0.026, "fd": 2, "op": 0.9, "lu": 1, "razor": "swell"}, # Raspado com dupla curva na nuca
	{"tx": "waves", "tp": 0.071, "sd": 0.036, "fd": 1, "lu": 1, "gl": 0.09}, # Ondas em 360° com degradê baixo
	{"tx": "waves", "tp": 0.08, "sd": 0.021, "fd": 2, "lu": 1, "razor": "dash"}, # Ondas com arco interrompido
	{"tx": "str", "tp": 0.138, "sd": 0.052, "fd": 4, "fr": "crop", "fc": 0.88, "hl": 0.068, "locks": 1}, # Degradê em U com corte francês
	{"tx": "wavy", "tp": 0.165, "sd": 0.069, "fd": 2, "fr": "fringe", "hl": 0.094, "locks": -1, "streak": 0.83, "tone": "#C49551", "ribbon": 0.25}, # Crop ondulado com franja de mel
	{"tx": "str", "tp": 0.169, "sd": 0.017, "fd": 5, "fl": 0, "fr": "quiff", "ph": 0.54, "gl": 0.14}, # Degradê navalhado com topo escovado
	{"tx": "str", "tp": 0.13, "sd": 0.073, "fd": 1, "fl": 1, "fr": "part", "part_at": 0.19, "locks": 1, "gl": 0.11}, # Meio americano com divisão discreta
	{"tx": "wavy", "tp": 0.151, "sd": 0.089, "fd": 1, "fl": 1, "fr": "side_fringe", "hl": 0.073, "locks": 1, "streak": 0.93, "tone": "#DBCDB7", "ribbon": 0.36}, # Franja diagonal com mecha platinada
	{"tx": "wavy", "tp": 0.172, "sd": 0.092, "fd": 1, "fl": 0, "fr": "quiff", "ph": 1.17, "gl": 0.11}, # Topete de ondas com têmpora baixa
	{"tx": "str", "tp": 0.187, "sd": 0.031, "fd": 3, "sa": 0.115, "fl": 1, "fr": "quiff", "ph": 1.06, "razor": "spear"}, # Topete com degradê e risco em lança
	{"tx": "wavy", "tp": 0.169, "sd": 0.146, "fl": 3, "fr": "curtain", "fr2": "part", "part_at": 0.074, "hl": 0.091, "ribbon": 0.26, "streak": 0.52, "tone": "#98684A"}, # Cortina assimétrica com fundo escuro
	{"tx": "coil", "tp": 0.22, "sd": 0.112, "fd": 1, "fr": "sponge", "streak": 0.77, "tone": "#A56444", "gl": 0.074}, # Afro esponjado com pontas de canela
	{"tx": "coil", "tp": 0.361, "sd": 0.061, "fd": 4, "sp": 5, "lu": 1, "razor": "spear"}, # Crespo alto com contorno em lança
	{"tx": "coil", "tp": 0.127, "sd": 0.079, "fd": 1, "lu": 1, "streak": 0.88, "tone": "#DBAD77", "ribbon": 0.17}, # Crespo baixo com faixa de luz frontal
	{"tx": "curl", "tp": 0.176, "sd": 0.083, "fd": 4, "fr": "curl_fringe", "hl": 0.025, "sp": 3, "fc": 0.73}, # Cacheado curto com degradê em gota
	{"tx": "curl", "tp": 0.228, "sd": 0.152, "fr": "curl_fringe", "hl": 0.054, "sp": 3, "streak": 0.91, "tone": "#B46440", "ribbon": 0.25}, # Cachos médios com divisão de cobre
	{"tx": "curl", "tp": 0.185, "sd": 0.075, "fr": "curl_fringe", "bk": "mullet", "hl": 0.069, "sp": 3, "fd": 4, "razor": "swell"}, # Mullet de cachos com arco na orelha
	{"tx": "wavy", "tp": 0.139, "sd": 0.082, "fr": "curtain", "fl": 3, "bk": "mullet", "hl": 0.065, "fd": 1, "tone": "#C68954", "streak": 0.71}, # Mullet repartido com mechas de sol
	{"tx": "curl", "tp": 0.243, "sd": 0.02, "fr": "curl_fringe", "sp": 4, "fd": 4, "sa": 0.084, "hl": 0.025, "streak": 0.81, "tone": "#C7A678"}, # Moicano de cachos com pontas claras
	{"tx": "locs", "tp": 0.236, "sd": 0.074, "fr": "locs_top", "fd": 2, "razor": "dash"}, # Locs com degradê e risca em arco
	{"tx": "locs", "tp": 0.213, "sd": 0.108, "fr": "locs_top", "fd": 1, "streak": 0.87, "tone": "#A94251"}, # Locs curtas com pontas vinho
	{"tx": "str", "fr": "dutch", "tp": 0.054, "sd": 0.019, "bn": 7, "fd": 3, "sa": 0.097, "sweep": 0.069, "wave": 2, "fan": 0.17, "feed": 2}, # Nagô em S com têmporas livres
	{"tx": "str", "tp": 0.076, "sd": 0.055, "fr": "dutch", "bn": 2, "gap": 0.031, "sweep": 0.083, "wave": 2, "fl": 3, "tl": 1.09, "wisp": 0.5}, # Boxeadoras com risca em onda
	{"tx": "str", "tp": 0.071, "sd": 0.047, "fr": "dutch", "bn": 2, "fan": 0.39, "hook": 0.099, "gap": 0.018, "tl": 1.26, "fl": 3, "wisp": 0.68}, # Boxeadoras com raiz em leque
	{"tx": "str", "tp": 0.079, "sd": 0.073, "fr": "dutch", "bn": 2, "fan": 0.12, "hook": -0.093, "gap": 0.035, "tl": 1.19, "fl": 3, "twine": 2, "tone": "#AB536C", "wisp": 0.45}, # Duas tranças com fita de ameixa
	{"tx": "wavy", "tp": 0.106, "sd": 0.095, "fr": "dutch", "fr2": "side_fringe", "bn": 1, "tl": 1.22, "sweep": 0.074, "wisp": 0.96, "hl": 0.032, "fl": 1}, # Trança única com raiz alta e franja
	{"tx": "str", "tp": 0.066, "sd": 0.062, "fr": "dutch", "bn": 8, "hook": 0.19, "gap": 0.047, "bk": "bun_low", "feed": 1, "knot": "woven", "wisp": 0.31}, # Nagô fino com risca em losango
	{"tx": "str", "tp": 0.077, "sd": 0.061, "fr": "dutch", "bn": 5, "fan": 0.32, "sweep": 0.044, "bk": "bun_low", "feed": 2, "knot": "woven"}, # Nagô com cinco linhas e coque baixo
	{"tx": "str", "tp": 0.073, "sd": 0.057, "fr": "dutch", "bn": 7, "fan": 0.21, "sweep": -0.064, "bk": "bun", "feed": 1, "twine": 2, "tone": "#AC6043", "knot": "woven"}, # Tranças alternadas com coque de cobre
	{"tx": "str", "tp": 0.081, "sd": 0.073, "fr": "dutch", "bn": 4, "hook": 0.11, "gap": 0.038, "fl": 3, "bk": "bun", "knot": "woven", "wisp": 0.47}, # Quatro tranças com coque trançado
	{"tx": "str", "tp": 0.086, "sd": 0.079, "fr": "dutch", "bn": 2, "hook": 0.121, "gap": 0.017, "fan": 0.12, "fl": 3, "bk": "pony", "tail": "str", "height": 0.98, "wisp": 0.41}, # Duas tranças com rabo alto liso
	{"tx": "str", "tp": 0.089, "sd": 0.079, "fr": "dutch", "bn": 6, "gap": 0.027, "sweep": 0.071, "wave": 2, "bk": "pony", "tail": "wavy", "height": 0.21, "feed": 2, "wisp": 0.87}, # Tranças em S com rabo baixo ondulado
	{"tx": "str", "tp": 0.083, "sd": 0.068, "fr": "dutch", "bn": 7, "fan": 0.24, "hook": 0.068, "bk": "pony", "tail": "curl", "height": 0.74, "twine": 1, "streak": 0.57, "tone": "#CF945F", "wisp": 0.93}, # Nagô com rabo de espirais cor de mel
	{"tx": "str", "tp": 0.109, "sd": 0.061, "fr": "dutch", "bn": 2, "gap": 0.036, "fan": 0.18, "fl": 3, "bk": "puffs2", "wisp": 0.89}, # Duas tranças com puffs laterais
	{"tx": "str", "tp": 0.085, "sd": 0.073, "fr": "dutch", "bn": 6, "hook": 0.119, "feed": 1, "twine": 2, "tone": "#AB4562", "knot": "woven", "bk": "puffs2"}, # Seis tranças com coques cor de vinho
	{"tx": "str", "tp": 0.103, "sd": 0.074, "fr": "part", "part_at": 0.012, "fl": 3, "bk": "bun", "knot": "sleek", "ribbon": 0.23, "tone": "#CE9964", "streak": 0.84, "wisp": 0.28}, # Coque polido com mechas frontais
	{"tx": "curl", "tp": 0.167, "sd": 0.116, "fr": "curl_fringe", "hl": 0.089, "sp": 3, "bk": "bun", "knot": "loose", "wisp": 1.14}, # Coque alto com franja cacheada
	{"tx": "wavy", "tp": 0.157, "sd": 0.107, "fr": "side_fringe", "hl": 0.075, "fl": 1, "bk": "bun_low", "knot": "loose", "wisp": 0.71}, # Coque baixo com franja de ondas
	{"tx": "str", "tp": 0.099, "sd": 0.085, "fr": "part", "part_at": 0.015, "fl": 3, "bk": "pony", "tail": "str", "height": 0.74, "ribbon": 0.33, "streak": 0.93, "tone": "#D2B788", "wisp": 0.67}, # Rabo de cavalo com duas mechas claras
	{"tx": "curl", "tp": 0.151, "sd": 0.144, "fr": "curl_fringe", "hl": 0.061, "sp": 3, "bk": "pony", "tail": "curl", "height": 0.57, "streak": 0.8, "tone": "#B95639", "wisp": 0.99}, # Rabo médio com cachos ruivos
	{"tx": "wavy", "tp": 0.167, "sd": 0.151, "fr": "locks", "fr2": "side_fringe_long", "bk": "long_short", "lk": 1.07, "fl": 1, "hl": 0.09, "streak": 0.62, "tone": "#AE7648"}, # Chanel com franja longa e luzes
	{"tx": "curl", "tp": 0.217, "sd": 0.21, "fr": "locks", "fr2": "part", "part_at": 0.037, "lk": 1.32, "bk": "curly_long", "sp": 3, "wisp": 1.12, "ribbon": 0.34, "streak": 0.78, "tone": "#B67D58"}, # Cachos longos com mechas na frente
	{"tx": "str", "tp": 0.139, "sd": 0.168, "fr": "locks", "fr2": "part", "part_at": 0.015, "lk": 1.47, "bk": "long", "fl": 3, "gl": 0.12, "ribbon": 0.27, "streak": 0.91, "tone": "#C5BBB0"}, # Liso longo com duas mechas gelo
	{"tx": "wavy", "tp": 0.157, "sd": 0.17, "fr": "locks", "fr2": "part", "part_at": 0.112, "lk": 1.33, "bk": "long", "fl": 1, "gl": 0.11, "streak": 0.77, "tone": "#9C3F52"}, # Ondas longas com risca e reflexo vinho
	{"tx": "curl", "tp": 0.158, "sd": 0.073, "fr": "curl_fringe", "fd": 1, "hl": 0.052, "sp": 3, "wisp": 0.32}, # Pixie curto com topo cacheado
	{"tx": "str", "tp": 0.146, "sd": 0.054, "fr": "side_fringe", "fl": 1, "hl": 0.113, "fd": 2, "ribbon": 0.26, "streak": 0.89, "tone": "#D9CEBD"}, # Pixie com franja e risca de pérola
	{"tx": "dots", "tp": 0.01, "sd": 0.002, "fd": 1, "op": 0.58, "hl": -0.026, "temple": 0.125}, # Raspado irregular com entradas
	{"tx": "dots", "tp": 0.043, "sd": 0.018, "op": 0.84, "fd": 4, "lu": 1, "peak": 0.069, "temple": 0.046}, # Máquina com bico e costeleta em arco
	{"tx": "dots", "tp": 0.051, "sd": 0.017, "fd": 2, "lu": 1, "razor": "onda", "hl": 0.021, "op": 0.91}, # Militar rente com curva na lateral
	{"tx": "waves", "tp": 0.068, "sd": 0.015, "fd": 4, "lu": 1, "temple": 0.032, "peak": 0.033}, # Ondas baixas com têmpora em gota
	{"tx": "str", "tp": 0.131, "sd": 0.041, "fd": 2, "fr": "crop", "hl": 0.058, "fc": 0.86, "shards": 0.8}, # Degradê com franja recortada
	{"tx": "wavy", "tp": 0.148, "sd": 0.068, "fd": 1, "fr": "fringe", "hl": 0.062, "fc": 0.96, "shards": 1.0, "streak": 0.72, "tone": "#A26141"}, # César irregular com pontas de cobre
	{"tx": "wavy", "tp": 0.183, "sd": 0.054, "fd": 3, "fr": "crop", "hl": 0.089, "fc": 0.96, "shards": 1.2, "locks": -1}, # Corte francês com mechas para frente
	{"tx": "str", "tp": 0.117, "sd": 0.076, "fd": 1, "fr": "shaved_part", "fl": 1, "locks": -1, "temple": 0.055}, # Degradê baixo com risca na diagonal
	{"tx": "str", "tp": 0.14, "sd": 0.064, "fd": 1, "fr": "quiff", "ph": 0.81, "fl": 0, "temple": 0.106}, # Topete curto escovado com entradas
	{"tx": "wavy", "tp": 0.172, "sd": 0.124, "fr": "quiff", "fr2": "part", "part_at": 0.12, "ph": 0.9, "fl": 1, "locks": 1}, # Topete repartido com volume lateral
	{"tx": "curl", "tp": 0.155, "sd": 0.094, "fd": 1, "sp": 3, "temple": 0.114, "fc": 0.73}, # Taper de cachos curtos com entradas
	{"tx": "coil", "tp": 0.271, "sd": 0.103, "fd": 4, "sp": 3, "lu": 1, "razor": "folha", "temple": 0.038}, # Afro em gota com arco duplo
	{"tx": "coil", "tp": 0.09, "sd": 0.053, "fd": 1, "lu": 1, "peak": 0.016, "temple": 0.079}, # Afro baixo com degradê nas têmporas
	{"tx": "wavy", "tp": 0.176, "sd": 0.11, "fd": 4, "fr": "fringe", "hl": 0.036, "fc": 0.83, "shards": 1.1, "bk": "mullet", "locks": 1}, # Mullet em camadas com franja quebrada
	{"tx": "locs", "tp": 0.235, "sd": 0.127, "fr": "locs_top", "fd": 1, "fl": 3, "streak": 0.76, "tone": "#815539", "ribbon": 0.32}, # Locs repartidas com raiz escura
	{"tx": "str", "tp": 0.066, "sd": 0.023, "fr": "dutch", "bn": 6, "fd": 3, "sa": 0.13, "fan": 0.15, "sweep": 0.051, "loop": 0.082, "gap": 0.026}, # Nagô em meia-lua com degradê
	{"tx": "str", "tp": 0.061, "sd": 0.044, "fr": "dutch", "bn": 2, "fl": 3, "tl": 1.08, "loop": 0.177, "fan": 0.22, "gap": 0.021, "wisp": 0.68}, # Duas tranças contornando as têmporas
	{"tx": "str", "tp": 0.071, "sd": 0.052, "fr": "dutch", "bn": 2, "fl": 3, "tl": 1.17, "loop": -0.117, "sweep": 0.093, "wave": 2, "twine": 1, "tone": "#B78054", "gap": 0.044, "wisp": 0.59}, # Boxeadoras com raiz ondulada e fita
	{"tx": "str", "tp": 0.058, "sd": 0.048, "fr": "dutch", "bn": 8, "loop": 0.113, "bk": "bun_low", "knot": "woven", "feed": 1, "fan": 0.13}, # Nagô curvado com coque baixo
	{"tx": "str", "tp": 0.074, "sd": 0.067, "fr": "dutch", "bn": 5, "loop": 0.093, "bk": "bun", "knot": "woven", "fan": 0.41, "wisp": 0.5}, # Tranças em leque com coque alto
	{"tx": "str", "tp": 0.067, "sd": 0.054, "fr": "dutch", "bn": 4, "loop": 0.137, "gap": 0.036, "bk": "pony", "tail": "str", "height": 0.22, "wisp": 0.71}, # Tranças em arco com rabo baixo
	{"tx": "str", "tp": 0.088, "sd": 0.06, "fr": "dutch", "bn": 2, "loop": 0.129, "fan": 0.18, "bk": "pony", "tail": "curl", "height": 0.91, "twine": 1, "tone": "#B46F3C", "wisp": 0.96}, # Trança dupla com rabo de cachos
	{"tx": "str", "tp": 0.076, "sd": 0.063, "fr": "dutch", "bn": 9, "loop": 0.1, "fan": 0.19, "bk": "pony", "tail": "wavy", "height": 0.83, "feed": 2, "wisp": 0.63}, # Nagô fino com rabo de cavalo ondulado
	{"tx": "str", "tp": 0.084, "sd": 0.072, "fr": "dutch", "bn": 4, "fan": 0.36, "loop": -0.137, "bk": "puffs2", "knot": "woven", "wisp": 0.68}, # Coques duplos com tranças em V
	{"tx": "str", "tp": 0.098, "sd": 0.084, "fr": "locks", "fr2": "part", "fl": 3, "bk": "bun_low", "lk": 0.59, "wisp": 0.78, "part_at": 0.007, "frame": 0.81}, # Coque baixo com mechas de contorno
	{"tx": "wavy", "tp": 0.101, "sd": 0.088, "fr": "locks", "fl": 1, "lk": 0.67, "bk": "pony", "tail": "wavy", "height": 0.88, "wisp": 1.02, "frame": 0.98, "streak": 0.81, "tone": "#BB7047"}, # Rabo alto com mechas de cobre soltas
	{"tx": "curl", "tp": 0.114, "sd": 0.097, "fr": "locks", "lk": 0.74, "bk": "bun", "knot": "loose", "frame": 1.0, "wisp": 0.89}, # Coque alto com duas espirais
	{"tx": "str", "tp": 0.118, "sd": 0.128, "fr": "locks", "fr2": "part", "part_at": 0.12, "fl": 1, "bk": "long_short", "lk": 0.91, "frame": 1.2}, # Chanel reto com mechas assimétricas
	{"tx": "wavy", "tp": 0.15, "sd": 0.144, "fr": "locks", "fl": 3, "bk": "long", "lk": 1.56, "frame": 0.78, "wisp": 0.91, "streak": 0.71, "tone": "#BE9259", "ribbon": 0.28}, # Longo em camadas com mechas cor de mel
	{"tx": "curl", "tp": 0.208, "sd": 0.166, "fr": "locks", "fr2": "part", "part_at": 0.17, "fl": 1, "bk": "curly_long", "lk": 1.43, "frame": 1.17, "wisp": 0.88}, # Cachos longos com risca lateral
	{"tx": "wavy", "tp": 0.141, "sd": 0.093, "fr": "fringe", "fc": 0.84, "hl": 0.08, "fd": 1, "shards": 0.95, "wisp": 0.39}, # Pixie texturizado com franja desigual
	{"tx": "curl", "tp": 0.198, "sd": 0.096, "fr": "curl_fringe", "hl": 0.054, "fd": 1, "sp": 3, "temple": 0.035, "streak": 0.52, "tone": "#865C46", "ribbon": 0.35}, # Pixie de cachos com nuca baixa
	# cortes 2026/27: inicio (tools/cortes/gera.py)
	{"tx": "str", "tp": 0.169, "sd": 0.0, "fd": 1, "fr": "crop", "hl": 0.077, "fl": 2, "shards": 1.04, "real": {"alto": [4.5, 4.0, 3.0], "lado": 1.4, "nuca": 0.6, "degrade": {"tipo": "baixo", "pente": 1.0}, "franja": {"tipo": "V", "cm": 3.5}, "sentido": "frente", "cacho": 0.0, "mecha": 7.0, "desalinho": 0.55, "volume": 2.0}}, # Crop desfiado com franja em V e degradê baixo
	{"tx": "wavy", "tp": 0.292, "sd": 0.11, "fd": 1, "fl": 0, "real": {"alto": [12.0, 11.0, 9.0], "lado": 6.0, "nuca": 4.5, "degrade": {"tipo": "taper", "pente": 4.0}, "sentido": "tras", "cacho": 38.0, "mecha": 12.0, "desalinho": 0.45, "volume": 3.2, "volume_lado": 1.3, "orelha": "atras"}}, # Ondas soltas atrás da orelha com taper
	{"tx": "str", "tp": 0.231, "sd": 0.0, "fd": 4, "fr": "crop", "hl": 0.099, "fl": 2, "shards": 1.08, "sp": 5, "bk": "mullet", "real": {"alto": [5.5, 5.0, 6.0], "lado": 0.9, "nuca": 11.0, "degrade": {"tipo": "burst", "pente": 0.5}, "franja": {"tipo": "texturizada", "cm": 4.5}, "sentido": "frente", "cacho": 0.0, "mecha": 8.0, "desalinho": 0.6, "volume": 2.6, "mullet": true}}, # Mullet moderno com burst e franja picotada
	{"tx": "curl", "tp": 0.394, "sd": 0.067, "fd": 1, "fr": "curl_fringe", "hl": 0.143, "fl": 2, "shards": 0.92, "sp": 3, "real": {"alto": [9.0, 8.0, 6.0], "lado": 2.2, "nuca": 0.6, "degrade": {"tipo": "taper", "pente": 1.5}, "franja": {"tipo": "texturizada", "cm": 6.5}, "sentido": "frente", "cacho": 14.0, "mecha": 14.0, "desalinho": 0.4, "volume": 4.2, "volume_lado": 0.9}}, # Cachos caídos na testa com low taper
	{"tx": "coil", "tp": 0.456, "sd": 0.295, "fd": 1, "lu": 1, "fl": 1, "sp": 3, "real": {"alto": [5.5, 6.0, 5.5], "lado": 4.0, "nuca": 2.0, "degrade": {"tipo": "temporal", "pente": 0.5}, "sentido": "natural", "cacho": 4.0, "mecha": 4.0, "desalinho": 0.15, "volume": 4.8, "volume_lado": 3.0, "contorno": true}}, # Afro redondo com degradê temporal
	{"tx": "str", "tp": 0.045, "sd": 0.027, "fd": 1, "lu": 1, "fl": 1, "fr": "dutch", "bn": 8, "fan": 0.1, "gap": 0.024, "loop": 0.12, "tl": 0.45, "real": {"alto": [1.2, 1.2, 1.2], "lado": 1.0, "nuca": 1.0, "degrade": {"tipo": "taper", "pente": 1.0}, "tranca": {"tipo": "costura", "fileiras": 8, "mm": 10.0, "vao": 3.0, "desenho": "curva", "cm": 9.0, "presa": "nuca"}, "sentido": "natural", "cacho": 4.0, "mecha": 10.0, "desalinho": 0.0, "contorno": true}}, # Nagô de costura em curva até a nuca
	{"tx": "coil", "tp": 0.272, "sd": 0.03, "fd": 2, "lu": 1, "fl": 3, "fr": "twists", "bk": "braids", "lk": 0.65, "real": {"alto": [11.0, 11.0, 11.0], "lado": 1.0, "nuca": 1.0, "degrade": {"tipo": "medio", "pente": 0.8}, "tranca": {"tipo": "twist", "fileiras": 0, "mm": 7.0, "vao": 2.0, "desenho": "quadrado", "cm": 11.0, "presa": "solta"}, "sentido": "cai", "cacho": 4.0, "mecha": 7.0, "desalinho": 0.25, "volume": 3.0, "contorno": true}}, # Twists de duas pernas na altura da orelha
	{"tx": "str", "tp": 0.108, "sd": 0.164, "part_at": 0.01, "fr": "part", "fl": 3, "bk": "long", "lk": 0.81, "real": {"alto": [25.0, 24.0, 22.0], "lado": 19.0, "nuca": 11.0, "risca": {"lado": "meio", "navalha": false}, "sentido": "cai", "cacho": 0.0, "mecha": 6.0, "desalinho": 0.05, "volume": 1.4, "volume_lado": 1.8, "ponta": "reta"}}, # Bob reto na linha do queixo
	{"tx": "str", "tp": 0.081, "sd": 0.057, "fl": 1, "fr": "dutch", "bn": 4, "fan": 0.1, "gap": 0.032, "bk": "bun_low", "knot": "woven", "real": {"alto": [40.0, 40.0, 40.0], "lado": 40.0, "nuca": 40.0, "tranca": {"tipo": "embutida", "fileiras": 4, "mm": 18.0, "vao": 4.0, "desenho": "reto", "cm": 42.0, "presa": "dois coques baixos"}, "sentido": "natural", "cacho": 0.0, "mecha": 18.0, "desalinho": 0.1, "preso": "coque baixo", "no": "trancado"}}, # Quatro tranças de luta em dois coques baixos
	{"tx": "wavy", "tp": 0.21, "sd": 0.208, "fr": "curtain", "hl": 0.3, "fl": 3, "bk": "long", "lk": 1.7, "real": {"alto": [24.0, 38.0, 46.0], "lado": 34.0, "nuca": 48.0, "franja": {"tipo": "cortina", "cm": 14}, "sentido": "cai", "cacho": 55.0, "mecha": 16.0, "desalinho": 0.2, "volume": 2.4, "volume_lado": 2.2, "camadas": [24, 34, 48], "ponta": "camadas"}}, # Camadas borboleta com franja cortina
	{"tx": "dots", "tp": 0.047, "sd": 0.021, "op": 0.79, "fd": 5, "lu": 1, "fl": 1, "real": {"alto": [0.6, 0.6, 0.6], "lado": 0.4, "nuca": 0.1, "degrade": {"tipo": "drop", "pente": 0.1}, "sentido": "natural", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.2, "contorno": true}}, # Buzz de 6 mm com degradê em gota
	{"tx": "dots", "tp": 0.023, "sd": 0.016, "op": 0.61, "fl": 1, "real": {"alto": [0.3, 0.3, 0.3], "lado": 0.3, "nuca": 0.3, "sentido": "natural", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.2}}, # Buzz de 3 mm sem degradê
	{"tx": "str", "tp": 0.078, "sd": 0.031, "op": 0.97, "fd": 1, "fl": 1, "tone": "#E9DFC4", "streak": 1.0, "ribbon": 0.3, "real": {"alto": [1.0, 1.0, 0.9], "lado": 0.6, "nuca": 0.3, "degrade": {"tipo": "baixo", "pente": 0.8}, "cor": {"raiz": "#2A201A", "ponta": "#E9DFC4", "quanto": 1.0}, "sentido": "natural", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.2}}, # Buzz platinado com raiz escura crescida
	{"tx": "str", "tp": 0.139, "sd": 0.0, "fd": 5, "fl": 1, "real": {"alto": [2.2, 1.6, 0.9], "lado": 0.1, "nuca": 0.1, "degrade": {"tipo": "alto", "pente": 0.1}, "sentido": "cima", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.1, "volume": 1.7}}, # High and tight com 2 cm na frente
	{"tx": "str", "tp": 0.086, "sd": 0.005, "op": 0.97, "fd": 3, "sa": 0.05, "fl": 1, "real": {"alto": [1.1, 1.0, 0.5], "lado": 0.1, "nuca": 0.1, "degrade": {"tipo": "undercut", "pente": 0.1}, "sentido": "natural", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.2}}, # Recruta com faixa no alto
	{"tx": "dots", "tp": 0.035, "sd": 0.016, "op": 0.7, "fd": 1, "lu": 1, "fl": 1, "real": {"alto": [0.45, 0.45, 0.4], "lado": 0.3, "nuca": 0.1, "degrade": {"tipo": "temporal", "pente": 0.1}, "sentido": "natural", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.2, "contorno": true}}, # Burr com têmporas em arco
	{"tx": "dots", "tp": 0.039, "sd": 0.01, "op": 0.73, "fd": 5, "lu": 1, "fl": 1, "razor": "raio", "real": {"alto": [0.5, 0.5, 0.5], "lado": 0.2, "nuca": 0.1, "degrade": {"tipo": "medio", "pente": 0.1}, "sentido": "natural", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.2, "contorno": true, "desenho": "raio"}}, # Raspado com relâmpago de navalha
	{"tx": "str", "tp": 0.118, "sd": 0.0, "fd": 1, "fl": 1, "real": {"alto": [3.2, 2.2, 1.4], "lado": 0.8, "nuca": 0.4, "degrade": {"tipo": "baixo", "pente": 1.5}, "sentido": "lado", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.1, "volume": 1.5}}, # Crew cut arrumado de lado
	{"tx": "str", "tp": 0.19, "sd": 0.0, "fd": 2, "fr": "quiff", "ph": 0.7, "fl": 0, "real": {"alto": [3.6, 2.4, 1.5], "lado": 0.5, "nuca": 0.2, "degrade": {"tipo": "medio", "pente": 0.8}, "sentido": "topete", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.2, "volume": 2.2}}, # Crew cut com frente levantada
	{"tx": "str", "tp": 0.108, "sd": 0.0, "fd": 2, "fr": "fringe", "hl": 0.079, "fl": 2, "real": {"alto": [4.0, 3.2, 2.4], "lado": 0.6, "nuca": 0.2, "degrade": {"tipo": "medio", "pente": 0.5}, "franja": {"tipo": "reta", "cm": 3.6}, "sentido": "frente", "cacho": 0.0, "mecha": 4.0, "desalinho": 0.1, "volume": 1.4}}, # Crop francês de franja reta e cheia
	{"tx": "wavy", "tp": 0.231, "sd": 0.0, "fd": 4, "fr": "crop", "hl": 0.099, "fl": 2, "shards": 1.0, "real": {"alto": [5.5, 5.0, 4.0], "lado": 0.8, "nuca": 1.6, "degrade": {"tipo": "burst", "pente": 0.3}, "franja": {"tipo": "texturizada", "cm": 4.5}, "sentido": "frente", "cacho": 26.0, "mecha": 9.0, "desalinho": 0.5, "volume": 2.6}}, # Crop ondulado com burst na orelha
	{"tx": "str", "tp": 0.159, "sd": 0.0, "fd": 5, "lu": 1, "fr": "edgar", "hl": 0.11, "fl": 2, "real": {"alto": [6.0, 5.5, 4.5], "lado": 0.3, "nuca": 0.1, "degrade": {"tipo": "drop", "pente": 0.1}, "franja": {"tipo": "edgar", "cm": 5.0}, "sentido": "frente", "cacho": 0.0, "mecha": 4.0, "desalinho": 0.1, "volume": 1.9, "contorno": true}}, # Edgar cheio de franja reta e drop
	{"tx": "wavy", "tp": 0.313, "sd": 0.0, "fd": 5, "fr": "edgar", "hl": 0.132, "fl": 2, "real": {"alto": [7.5, 7.0, 5.5], "lado": 0.3, "nuca": 0.1, "degrade": {"tipo": "alto", "pente": 0.1}, "franja": {"tipo": "edgar", "cm": 6.0}, "sentido": "frente", "cacho": 24.0, "mecha": 10.0, "desalinho": 0.35, "volume": 3.4}}, # Edgar ondulado volumoso
	{"tx": "str", "tp": 0.077, "sd": 0.008, "fr": "crop", "hl": 0.053, "fl": 2, "shards": 0.96, "real": {"alto": [3.2, 2.8, 2.4], "lado": 1.8, "nuca": 1.2, "franja": {"tipo": "texturizada", "cm": 2.4}, "sentido": "frente", "cacho": 0.0, "mecha": 6.0, "desalinho": 0.45, "volume": 1.1}}, # César de franja rala na tesoura
	{"tx": "str", "tp": 0.128, "sd": 0.056, "fd": 1, "fr": "fringe", "hl": 0.165, "fl": 2, "real": {"alto": [8.0, 7.5, 6.5], "lado": 4.0, "nuca": 3.0, "degrade": {"tipo": "taper", "pente": 5.0}, "franja": {"tipo": "reta", "cm": 7.5}, "sentido": "frente", "cacho": 0.0, "mecha": 8.0, "desalinho": 0.3, "volume": 1.6}}, # Franja de menino até a sobrancelha
	{"tx": "wavy", "tp": 0.272, "sd": 0.042, "fd": 1, "fr": "crop", "hl": 0.176, "fl": 2, "shards": 1.0, "real": {"alto": [9.5, 8.5, 7.0], "lado": 2.4, "nuca": 0.8, "degrade": {"tipo": "taper", "pente": 1.2}, "franja": {"tipo": "texturizada", "cm": 8.0}, "sentido": "frente", "cacho": 32.0, "mecha": 13.0, "desalinho": 0.5, "volume": 3.0}}, # Franja pesada com ondas e low taper
	{"tx": "str", "tp": 0.108, "sd": 0.03, "fd": 3, "sa": 0.05, "fr": "fringe", "hl": 0.154, "fl": 2, "real": {"alto": [9.0, 9.0, 8.5], "lado": 7.5, "nuca": 0.2, "degrade": {"tipo": "undercut", "pente": 0.8}, "franja": {"tipo": "reta", "cm": 7.0}, "sentido": "cai", "cacho": 0.0, "mecha": 4.0, "desalinho": 0.05, "volume": 1.4}}, # Tigela moderna com undercut
	{"tx": "str", "tp": 0.231, "sd": 0.0, "fd": 3, "sa": 0.3, "fr": "side_fringe_long", "hl": 0.209, "fl": 1, "part_at": 0.12, "fr2": "part", "real": {"alto": [11.0, 10.0, 8.0], "lado": 1.2, "nuca": 0.9, "degrade": {"tipo": "undercut", "pente": 9.0}, "franja": {"tipo": "lateral", "cm": 9.5}, "risca": {"lado": "esquerda", "navalha": false}, "sentido": "lado", "cacho": 0.0, "mecha": 10.0, "desalinho": 0.15, "volume": 2.6}}, # Franja aberta em vírgula com two block
	{"tx": "str", "tp": 0.272, "sd": 0.0, "fd": 3, "sa": 0.3, "fr": "curtain", "hl": 0.264, "fl": 3, "part_at": 0.01, "fr2": "part", "real": {"alto": [13.0, 11.0, 8.0], "lado": 1.2, "nuca": 0.9, "degrade": {"tipo": "undercut", "pente": 9.0}, "franja": {"tipo": "cortina", "cm": 12.0}, "risca": {"lado": "meio", "navalha": false}, "sentido": "cai", "cacho": 0.0, "mecha": 11.0, "desalinho": 0.15, "volume": 3.0}}, # Two block repartido com testa à mostra
	{"tx": "str", "tp": 0.149, "sd": 0.0, "fd": 2, "fr": "side_fringe", "hl": 0.154, "fl": 1, "real": {"alto": [7.0, 5.0, 3.0], "lado": 0.5, "nuca": 0.1, "degrade": {"tipo": "drop", "pente": 0.3}, "franja": {"tipo": "lateral", "cm": 7.0}, "sentido": "lado", "cacho": 0.0, "mecha": 7.0, "desalinho": 0.55, "volume": 1.8}}, # Franja diagonal picotada com drop
	{"tx": "str", "tp": 0.394, "sd": 0.056, "fr": "quiff", "ph": 1.24, "fl": 0, "real": {"alto": [8.0, 6.0, 4.5], "lado": 3.2, "nuca": 2.0, "sentido": "topete", "cacho": 0.0, "mecha": 11.0, "desalinho": 0.4, "volume": 4.2, "volume_lado": 0.8}}, # Quiff na tesoura com laterais cheias
	{"tx": "str", "tp": 0.435, "sd": 0.0, "fd": 3, "sa": 0.05, "fr": "quiff", "ph": 1.35, "fl": 0, "real": {"alto": [9.0, 7.0, 5.0], "lado": 0.1, "nuca": 0.1, "degrade": {"tipo": "undercut", "pente": 0.1}, "sentido": "topete", "cacho": 0.0, "mecha": 10.0, "desalinho": 0.3, "volume": 4.6}}, # Quiff desconectado com lateral zero
	{"tx": "str", "tp": 0.538, "sd": 0.077, "fd": 1, "fr": "pomp", "ph": 1.6, "fl": 0, "real": {"alto": [12.0, 9.0, 7.0], "lado": 4.0, "nuca": 3.0, "degrade": {"tipo": "taper", "pente": 5.0}, "sentido": "topete", "cacho": 0.0, "mecha": 14.0, "desalinho": 0.25, "volume": 5.6, "volume_lado": 1.0}}, # Pompadour alongado sem gel
	{"tx": "str", "tp": 0.435, "sd": 0.0, "fd": 1, "fl": 1, "real": {"alto": [6.0, 6.0, 5.5], "lado": 1.2, "nuca": 0.2, "degrade": {"tipo": "taper", "pente": 0.2}, "sentido": "cima", "cacho": 0.0, "mecha": 6.0, "desalinho": 0.35, "volume": 4.6}}, # Blowout alto com taper rente
	{"tx": "str", "tp": 0.333, "sd": 0.0, "fd": 1, "fl": 1, "sp": 5, "gl": 0.4, "tone": "#D9B678", "streak": 0.9, "ribbon": 0.3, "real": {"alto": [4.5, 4.2, 3.5], "lado": 1.4, "nuca": 0.8, "degrade": {"tipo": "baixo", "pente": 2.0}, "cor": {"raiz": "#3A2A1E", "ponta": "#D9B678", "quanto": 0.9}, "sentido": "cima", "cacho": 0.0, "mecha": 12.0, "desalinho": 0.7, "volume": 3.6, "gel": 0.8}}, # Espetado anos 2000 com pontas claras
	{"tx": "str", "tp": 0.292, "sd": 0.0, "fd": 2, "fl": 1, "real": {"alto": [5.0, 4.0, 3.0], "lado": 0.5, "nuca": 0.1, "degrade": {"tipo": "medio", "pente": 0.2}, "sentido": "cima", "cacho": 0.0, "mecha": 8.0, "desalinho": 0.45, "volume": 3.2}}, # Brush up com degradê médio
	{"tx": "str", "tp": 0.21, "sd": 0.099, "part_at": 0.12, "fr": "part", "fl": 1, "real": {"alto": [11.0, 9.0, 7.0], "lado": 5.0, "nuca": 3.0, "risca": {"lado": "esquerda", "navalha": false}, "sentido": "lado", "cacho": 0.0, "mecha": 12.0, "desalinho": 0.12, "volume": 2.4, "volume_lado": 1.2}}, # Herdeiro: lado natural na tesoura
	{"tx": "str", "tp": 0.251, "sd": 0.008, "fd": 1, "part_at": 0.17, "fr": "part", "fl": 1, "real": {"alto": [8.0, 6.5, 5.0], "lado": 1.8, "nuca": 0.6, "degrade": {"tipo": "taper", "pente": 1.5}, "risca": {"lado": "baixa", "navalha": false}, "sentido": "lado", "cacho": 0.0, "mecha": 9.0, "desalinho": 0.1, "volume": 2.8}}, # Risca baixa com volume e taper
	{"tx": "str", "tp": 0.169, "sd": 0.0, "fd": 5, "part_at": 0.12, "fr": "shaved_part", "fl": 1, "gl": 0.2, "real": {"alto": [6.0, 5.0, 3.5], "lado": 0.4, "nuca": 0.1, "degrade": {"tipo": "drop", "pente": 0.1}, "risca": {"lado": "esquerda", "navalha": true}, "sentido": "lado", "cacho": 0.0, "mecha": 7.0, "desalinho": 0.05, "volume": 2.0, "gel": 0.4}}, # Risca de navalha com lateral em drop
	{"tx": "str", "tp": 0.087, "sd": 0.023, "fd": 1, "fl": 0, "gl": 0.5, "real": {"alto": [11.0, 10.0, 8.0], "lado": 2.5, "nuca": 1.0, "degrade": {"tipo": "taper", "pente": 1.5}, "sentido": "tras", "cacho": 0.0, "mecha": 8.0, "desalinho": 0.02, "volume": 1.2, "gel": 1.0}}, # Para trás molhado com taper baixo
	{"tx": "str", "tp": 0.169, "sd": 0.0, "fd": 3, "sa": 0.05, "fl": 0, "gl": 0.25, "real": {"alto": [12.0, 10.0, 7.0], "lado": 0.1, "nuca": 0.1, "degrade": {"tipo": "undercut", "pente": 0.1}, "sentido": "tras", "cacho": 0.0, "mecha": 9.0, "desalinho": 0.1, "volume": 2.0, "gel": 0.5}}, # Para trás desconectado de peaky
	{"tx": "wavy", "tp": 0.272, "sd": 0.121, "fl": 0, "sb": 0.12, "frame": 0.6, "wisp": 0.8, "real": {"alto": [13.0, 11.0, 9.0], "lado": 5.0, "nuca": 4.0, "sentido": "tras", "cacho": 45.0, "mecha": 14.0, "desalinho": 0.55, "volume": 3.0, "mechas_soltas": 0.6}}, # Para trás solto com mechas na testa
	{"tx": "str", "tp": 0.231, "sd": 0.004, "fd": 1, "fr": "curtain", "hl": 0.264, "fl": 3, "part_at": 0.01, "fr2": "part", "real": {"alto": [13.0, 11.0, 7.0], "lado": 1.6, "nuca": 0.4, "degrade": {"tipo": "baixo", "pente": 0.8}, "franja": {"tipo": "cortina", "cm": 12.0}, "risca": {"lado": "meio", "navalha": false}, "sentido": "cai", "cacho": 0.0, "mecha": 12.0, "desalinho": 0.2, "volume": 2.6}}, # Cortina com degradê baixo
	{"tx": "wavy", "tp": 0.21, "sd": 0.23, "part_at": 0.01, "fr": "part", "fl": 3, "sb": 0.21, "real": {"alto": [13.0, 12.0, 10.0], "lado": 9.0, "nuca": 7.0, "risca": {"lado": "meio", "navalha": false}, "sentido": "lado", "cacho": 50.0, "mecha": 15.0, "desalinho": 0.2, "volume": 2.4, "volume_lado": 2.4, "ponta": "camadas", "orelha": "cobre"}}, # Asa delta: laterais longas em asa
	{"tx": "wavy", "tp": 0.21, "sd": 0.143, "fr": "side_fringe_long", "hl": 0.22, "fl": 1, "sb": 0.18, "real": {"alto": [12.0, 11.0, 10.0], "lado": 8.0, "nuca": 6.0, "franja": {"tipo": "lateral", "cm": 10.0}, "sentido": "natural", "cacho": 40.0, "mecha": 12.0, "desalinho": 0.45, "volume": 2.4, "volume_lado": 1.6, "camadas": [8, 10, 12], "ponta": "camadas", "orelha": "cobre"}}, # Médio em camadas na altura da orelha
	{"tx": "wavy", "tp": 0.19, "sd": 0.132, "fl": 0, "sb": 0.27, "real": {"alto": [12.0, 12.0, 11.0], "lado": 9.0, "nuca": 9.0, "sentido": "tras", "cacho": 45.0, "mecha": 15.0, "desalinho": 0.3, "volume": 2.2, "volume_lado": 1.5, "orelha": "atras"}}, # Flow de hóquei virado na nuca
	{"tx": "wavy", "tp": 0.272, "sd": 0.164, "fr": "crop", "hl": 0.198, "fl": 2, "shards": 1.16, "sp": 5, "sb": 0.27, "real": {"alto": [10.0, 10.0, 11.0], "lado": 8.0, "nuca": 9.0, "franja": {"tipo": "texturizada", "cm": 9.0}, "sentido": "natural", "cacho": 36.0, "mecha": 13.0, "desalinho": 0.7, "volume": 3.0, "volume_lado": 1.8, "camadas": [6, 9, 12], "ponta": "camadas"}}, # Shag curto com franja picotada
	{"tx": "wavy", "tp": 0.19, "sd": 0.186, "part_at": 0.12, "fr": "part", "fl": 1, "bk": "long_short", "lk": 0.67, "real": {"alto": [20.0, 20.0, 18.0], "lado": 17.0, "nuca": 12.0, "risca": {"lado": "esquerda", "navalha": false}, "sentido": "cai", "cacho": 42.0, "mecha": 15.0, "desalinho": 0.5, "volume": 2.2, "volume_lado": 2.0}}, # Bob masculino bagunçado no queixo
	{"tx": "wavy", "tp": 0.231, "sd": 0.208, "part_at": 0.01, "fr": "part", "fl": 3, "bk": "long", "lk": 1.04, "real": {"alto": [24.0, 26.0, 28.0], "lado": 24.0, "nuca": 26.0, "risca": {"lado": "meio", "navalha": false}, "sentido": "cai", "cacho": 40.0, "mecha": 16.0, "desalinho": 0.35, "volume": 2.6, "volume_lado": 2.2, "camadas": [18, 23, 28], "ponta": "camadas"}}, # Ondas até o ombro em camadas
	{"tx": "str", "tp": 0.11, "sd": 0.0, "fd": 2, "fl": 1, "bk": "knot", "knot": "loose", "real": {"alto": [24.0, 24.0, 24.0], "lado": 0.4, "nuca": 0.1, "degrade": {"tipo": "drop", "pente": 0.2}, "sentido": "natural", "cacho": 0.0, "mecha": 10.0, "desalinho": 0.2, "preso": "samurai", "no": "solto"}}, # Coque samurai com drop
	{"tx": "wavy", "tp": 0.108, "sd": 0.09, "fl": 0, "bk": "knot", "knot": "loose", "frame": 0.3, "wisp": 0.65, "real": {"alto": [28.0, 30.0, 30.0], "lado": 26.0, "nuca": 28.0, "sentido": "tras", "cacho": 42.0, "mecha": 14.0, "desalinho": 0.35, "volume": 1.4, "preso": "samurai", "no": "solto", "mechas_soltas": 0.3}}, # Meio preso com ondas soltas atrás
	{"tx": "str", "tp": 0.11, "sd": 0.04, "fd": 3, "sa": 0.05, "fl": 1, "sp": 4, "fr": "dutch", "bn": 1, "fan": 0.1, "gap": 0.0, "tl": 1.3, "real": {"alto": [30.0, 32.0, 32.0], "lado": 0.1, "nuca": 0.1, "degrade": {"tipo": "undercut", "pente": 0.1}, "tranca": {"tipo": "embutida", "fileiras": 1, "mm": 34.0, "vao": 0.0, "desenho": "reto", "cm": 26.0, "presa": "solta"}, "sentido": "natural", "cacho": 0.0, "mecha": 20.0, "desalinho": 0.15, "crista": true}}, # Trança viking com laterais zero
	{"tx": "str", "tp": 0.09, "sd": 0.04, "fd": 4, "lu": 1, "fl": 1, "fr": "dutch", "bn": 2, "fan": 0.1, "gap": 0.048, "tl": 0.45, "real": {"alto": [18.0, 18.0, 18.0], "lado": 0.2, "nuca": 0.1, "degrade": {"tipo": "burst", "pente": 0.1}, "tranca": {"tipo": "embutida", "fileiras": 2, "mm": 20.0, "vao": 6.0, "desenho": "reto", "cm": 9.0, "presa": "solta"}, "sentido": "natural", "cacho": 0.0, "mecha": 14.0, "desalinho": 0.05, "contorno": true}}, # Duas tranças embutidas com burst
	{"tx": "str", "tp": 0.149, "sd": 0.0, "fd": 1, "fl": 2, "bk": "mullet", "real": {"alto": [4.0, 3.5, 4.0], "lado": 1.0, "nuca": 6.0, "degrade": {"tipo": "taper", "pente": 1.0}, "sentido": "frente", "cacho": 0.0, "mecha": 7.0, "desalinho": 0.3, "volume": 1.8, "mullet": true, "ponta": "reta"}}, # Mullet de quadra com nuca quadrada
	{"tx": "str", "tp": 0.128, "sd": 0.0, "fd": 3, "sa": 0.05, "fl": 2, "bk": "mullet", "real": {"alto": [3.0, 3.0, 5.0], "lado": 0.1, "nuca": 15.0, "degrade": {"tipo": "undercut", "pente": 0.1}, "sentido": "frente", "cacho": 0.0, "mecha": 9.0, "desalinho": 0.5, "volume": 1.6, "mullet": true}}, # Mullet australiano de lateral zero
	{"tx": "curl", "tp": 0.394, "sd": 0.0, "fd": 4, "fr": "curl_fringe", "hl": 0.143, "fl": 2, "shards": 0.96, "sp": 3, "bk": "mullet", "real": {"alto": [8.0, 8.0, 9.0], "lado": 0.4, "nuca": 13.0, "degrade": {"tipo": "burst", "pente": 0.2}, "franja": {"tipo": "texturizada", "cm": 6.5}, "sentido": "frente", "cacho": 15.0, "mecha": 14.0, "desalinho": 0.45, "volume": 4.2, "mullet": true}}, # Mullet de cachos com franja e burst
	{"tx": "str", "tp": 0.374, "sd": 0.0, "fd": 3, "sa": 0.05, "fl": 1, "sp": 4, "bk": "mullet", "real": {"alto": [6.0, 6.5, 8.0], "lado": 0.1, "nuca": 18.0, "degrade": {"tipo": "undercut", "pente": 0.1}, "sentido": "cima", "cacho": 0.0, "mecha": 12.0, "desalinho": 0.45, "volume": 4.0, "mullet": true, "crista": true}}, # Mullet moicano com faixa até os ombros
	{"tx": "wavy", "tp": 0.231, "sd": 0.11, "fr": "curtain", "hl": 0.198, "fl": 3, "bk": "mullet", "real": {"alto": [9.0, 9.0, 11.0], "lado": 6.0, "nuca": 15.0, "franja": {"tipo": "cortina", "cm": 9.0}, "sentido": "natural", "cacho": 38.0, "mecha": 13.0, "desalinho": 0.55, "volume": 2.6, "volume_lado": 1.3, "camadas": [7, 10, 15], "mullet": true, "ponta": "camadas"}}, # Mullet em camadas médias
	{"tx": "str", "tp": 0.118, "sd": 0.0, "fd": 2, "fl": 2, "bk": "rattail", "real": {"alto": [4.0, 3.2, 2.5], "lado": 0.6, "nuca": 12.0, "degrade": {"tipo": "medio", "pente": 0.5}, "sentido": "frente", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.2, "volume": 1.5, "mullet": true}}, # Curto com rabinho fino na nuca
	{"tx": "str", "tp": 0.231, "sd": 0.0, "fd": 4, "fl": 1, "sp": 4, "real": {"alto": [4.0, 4.0, 4.0], "lado": 0.1, "nuca": 3.5, "degrade": {"tipo": "burst", "pente": 0.1}, "sentido": "cima", "cacho": 0.0, "mecha": 7.0, "desalinho": 0.35, "volume": 2.6, "crista": true}}, # Moicano baixo com burst dos dois lados
	{"tx": "str", "tp": 0.108, "sd": 0.0, "fd": 3, "sa": 0.05, "fl": 1, "sp": 4, "real": {"alto": [1.4, 1.4, 1.4], "lado": 0.1, "nuca": 1.2, "degrade": {"tipo": "undercut", "pente": 0.1}, "sentido": "cima", "cacho": 0.0, "mecha": 3.0, "desalinho": 0.05, "volume": 1.4, "crista": true}}, # Moicano largo de máquina
	{"tx": "str", "tp": 0.62, "sd": 0.0, "fd": 3, "sa": 0.05, "fl": 1, "sp": 4, "gl": 0.45, "real": {"alto": [9.0, 10.0, 9.0], "lado": 0.1, "nuca": 8.0, "degrade": {"tipo": "undercut", "pente": 0.1}, "sentido": "cima", "cacho": 0.0, "mecha": 9.0, "desalinho": 0.2, "volume": 8.0, "gel": 0.9, "crista": true}}, # Crista alta em leque
	{"tx": "coil", "tp": 0.292, "sd": 0.0, "fd": 4, "lu": 1, "fl": 1, "sp": 4, "real": {"alto": [3.5, 3.8, 3.5], "lado": 0.1, "nuca": 3.0, "degrade": {"tipo": "burst", "pente": 0.1}, "sentido": "cima", "cacho": 4.0, "mecha": 5.0, "desalinho": 0.1, "volume": 3.2, "crista": true, "contorno": true}}, # Crespo em faixa com burst até a nuca
	{"tx": "curl", "tp": 0.374, "sd": 0.0, "fd": 5, "fl": 1, "sp": 3, "real": {"alto": [7.0, 7.0, 6.0], "lado": 0.4, "nuca": 0.1, "degrade": {"tipo": "drop", "pente": 0.1}, "sentido": "natural", "cacho": 18.0, "mecha": 15.0, "desalinho": 0.4, "volume": 4.0}}, # Cachos abertos com drop
	{"tx": "curl", "tp": 0.62, "sd": 0.023, "fd": 1, "fl": 1, "sp": 3, "real": {"alto": [10.0, 11.0, 9.0], "lado": 1.2, "nuca": 0.6, "degrade": {"tipo": "baixo", "pente": 1.0}, "sentido": "cima", "cacho": 12.0, "mecha": 13.0, "desalinho": 0.45, "volume": 7.0, "volume_lado": 0.5}}, # Abacaxi: cacho alto e lateral baixa
	{"tx": "curl", "tp": 0.313, "sd": 0.143, "fd": 1, "part_at": 0.01, "fr": "part", "fl": 3, "sp": 3, "real": {"alto": [11.0, 10.0, 8.0], "lado": 4.0, "nuca": 1.0, "degrade": {"tipo": "taper", "pente": 1.0}, "risca": {"lado": "meio", "navalha": false}, "sentido": "cai", "cacho": 17.0, "mecha": 15.0, "desalinho": 0.35, "volume": 3.4, "volume_lado": 1.6}}, # Cachos repartidos ao meio com taper
	{"tx": "curl", "tp": 0.415, "sd": 0.0, "fd": 3, "sa": 0.05, "fr": "curl_fringe", "hl": 0.154, "fl": 2, "shards": 1.0, "sp": 3, "real": {"alto": [8.0, 8.0, 6.0], "lado": 0.3, "nuca": 0.1, "degrade": {"tipo": "undercut", "pente": 0.3}, "franja": {"tipo": "texturizada", "cm": 7.0}, "sentido": "frente", "cacho": 16.0, "mecha": 14.0, "desalinho": 0.5, "volume": 4.4}}, # Permanente com undercut alto
	{"tx": "curl", "tp": 0.19, "sd": 0.077, "fl": 0, "sp": 3, "gl": 0.45, "sb": 0.12, "real": {"alto": [12.0, 12.0, 10.0], "lado": 5.0, "nuca": 4.0, "sentido": "tras", "cacho": 16.0, "mecha": 12.0, "desalinho": 0.15, "volume": 2.2, "volume_lado": 1.0, "gel": 0.9}}, # Cachos molhados para trás
	{"tx": "curl", "tp": 0.374, "sd": 0.36, "fl": 1, "sp": 3, "bk": "long_short", "lk": 0.72, "fr": "locks", "real": {"alto": [17.0, 17.0, 17.0], "lado": 15.0, "nuca": 13.0, "sentido": "natural", "cacho": 18.0, "mecha": 17.0, "desalinho": 0.4, "volume": 4.0, "volume_lado": 3.6, "camadas": [11, 14, 17], "ponta": "camadas"}}, # Cachos no queixo em camadas
	{"tx": "curl", "tp": 0.272, "sd": 0.106, "fd": 1, "fl": 1, "sp": 3, "gl": 0.35, "bk": "mullet", "real": {"alto": [9.0, 9.0, 10.0], "lado": 3.0, "nuca": 14.0, "degrade": {"tipo": "temporal", "pente": 0.5}, "sentido": "natural", "cacho": 9.0, "mecha": 9.0, "desalinho": 0.2, "volume": 3.0, "gel": 0.7, "mullet": true}}, # Cachinho molhado com nuca longa
	{"tx": "curl", "tp": 0.19, "sd": 0.077, "fd": 1, "fl": 1, "sp": 3, "real": {"alto": [4.0, 4.0, 3.5], "lado": 2.0, "nuca": 1.0, "degrade": {"tipo": "taper", "pente": 1.5}, "sentido": "natural", "cacho": 11.0, "mecha": 9.0, "desalinho": 0.3, "volume": 2.2, "volume_lado": 1.0}}, # Cachos curtos penteados com os dedos
	{"tx": "coil", "tp": 0.2, "sd": 0.0, "fd": 5, "lu": 1, "fl": 1, "sp": 3, "real": {"alto": [2.6, 2.8, 2.5], "lado": 0.1, "nuca": 0.1, "degrade": {"tipo": "drop", "pente": 0.1}, "sentido": "natural", "cacho": 5.0, "mecha": 8.0, "desalinho": 0.3, "volume": 2.3, "contorno": true}}, # Esponja com drop
	{"tx": "coil", "tp": 0.251, "sd": 0.088, "fd": 1, "lu": 1, "fl": 1, "sp": 3, "real": {"alto": [4.0, 4.0, 3.5], "lado": 1.6, "nuca": 0.4, "degrade": {"tipo": "taper", "pente": 0.4}, "sentido": "natural", "cacho": 7.0, "mecha": 6.0, "desalinho": 0.1, "volume": 2.8, "volume_lado": 1.1, "contorno": true}}, # Coils definidos no dedo com taper
	{"tx": "coil", "tp": 0.078, "sd": 0.047, "op": 0.97, "fd": 1, "lu": 1, "fl": 1, "sp": 3, "real": {"alto": [1.0, 1.0, 1.0], "lado": 0.9, "nuca": 0.5, "degrade": {"tipo": "taper", "pente": 0.5}, "sentido": "natural", "cacho": 3.0, "mecha": 3.0, "desalinho": 0.0, "contorno": true}}, # César crespo escuro com linha reta
	{"tx": "waves", "tp": 0.078, "sd": 0.037, "op": 0.97, "fd": 1, "lu": 1, "fl": 1, "sp": 3, "real": {"alto": [1.0, 1.0, 1.0], "lado": 0.7, "nuca": 0.3, "degrade": {"tipo": "temporal", "pente": 0.1}, "sentido": "natural", "cacho": 3.0, "mecha": 5.0, "desalinho": 0.0, "contorno": true, "ondas360": true}}, # Ondas 360 com taper temporal
	{"tx": "coil", "tp": 0.62, "sd": 0.0, "fd": 5, "lu": 1, "fl": 1, "sp": 1, "real": {"alto": [5.5, 7.5, 8.0], "lado": 0.1, "nuca": 0.1, "degrade": {"tipo": "alto", "pente": 0.1}, "sentido": "cima", "cacho": 3.0, "mecha": 3.0, "desalinho": 0.0, "volume": 7.0, "contorno": true}}, # High top inclinado
	{"tx": "coil", "tp": 0.62, "sd": 0.208, "fd": 1, "fl": 1, "sp": 3, "real": {"alto": [7.0, 9.0, 7.5], "lado": 3.0, "nuca": 0.8, "degrade": {"tipo": "taper", "pente": 0.5}, "sentido": "natural", "cacho": 4.0, "mecha": 4.0, "desalinho": 0.15, "volume": 7.2, "volume_lado": 2.2}}, # Afro em cone com nuca fechada
	{"tx": "coil", "tp": 0.579, "sd": 0.5, "part_at": 0.01, "fr": "part", "fl": 3, "sp": 3, "sb": 0.21, "real": {"alto": [10.0, 10.0, 10.0], "lado": 9.0, "nuca": 7.0, "risca": {"lado": "meio", "navalha": false}, "sentido": "cai", "cacho": 5.0, "mecha": 6.0, "desalinho": 0.2, "volume": 6.0, "volume_lado": 6.0}}, # Afro repartido ao meio
	{"tx": "coil", "tp": 0.62, "sd": 0.5, "fl": 1, "sp": 3, "sb": 0.27, "real": {"alto": [12.0, 13.0, 12.0], "lado": 11.0, "nuca": 9.0, "sentido": "natural", "cacho": 6.0, "mecha": 5.0, "desalinho": 0.35, "volume": 9.5, "volume_lado": 8.5}}, # Blowout de crespo em nuvem
	{"tx": "coil", "tp": 0.333, "sd": 0.0, "fd": 4, "fl": 1, "sp": 3, "real": {"alto": [4.0, 4.5, 4.0], "lado": 0.3, "nuca": 1.5, "degrade": {"tipo": "burst", "pente": 0.1}, "sentido": "natural", "cacho": 5.0, "mecha": 6.0, "desalinho": 0.45, "volume": 3.6}}, # Crespo natural com burst
	{"tx": "str", "tp": 0.09, "sd": 0.063, "lu": 1, "fl": 1, "fr": "dutch", "bn": 6, "fan": 0.1, "gap": 0.016, "tl": 0.3, "real": {"alto": [1.6, 1.6, 1.6], "lado": 1.4, "nuca": 1.2, "tranca": {"tipo": "nago", "fileiras": 6, "mm": 20.0, "vao": 2.0, "desenho": "reto", "cm": 6.0, "presa": "nuca"}, "sentido": "natural", "cacho": 4.0, "mecha": 20.0, "desalinho": 0.0, "contorno": true}}, # Barrel twists do alto à nuca
	{"tx": "coil", "tp": 0.231, "sd": 0.5, "fl": 3, "fr": "twists", "bk": "braids", "lk": 1.0, "real": {"alto": [17.0, 17.0, 17.0], "lado": 16.0, "nuca": 14.0, "tranca": {"tipo": "twist", "fileiras": 0, "mm": 4.0, "vao": 1.5, "desenho": "quadrado", "cm": 17.0, "presa": "solta"}, "sentido": "cai", "cacho": 4.0, "mecha": 4.0, "desalinho": 0.2, "volume": 2.6}}, # Mini twists até o queixo
	{"tx": "coil", "tp": 0.313, "sd": 0.0, "fd": 3, "sa": 0.05, "lu": 1, "fl": 3, "fr": "twists", "real": {"alto": [9.0, 9.0, 9.0], "lado": 0.1, "nuca": 0.1, "degrade": {"tipo": "undercut", "pente": 0.1}, "tranca": {"tipo": "twist", "fileiras": 0, "mm": 8.0, "vao": 2.0, "desenho": "quadrado", "cm": 9.0, "presa": "solta"}, "sentido": "cai", "cacho": 4.0, "mecha": 8.0, "desalinho": 0.35, "volume": 3.4, "contorno": true}}, # Twists no alto com undercut
	{"tx": "coil", "tp": 0.231, "sd": 0.5, "fl": 3, "fr": "twists", "bk": "braids", "lk": 0.76, "tone": "#E8E2D2", "streak": 0.5, "ribbon": 0.3, "beads": 1, "real": {"alto": [13.0, 13.0, 13.0], "lado": 12.0, "nuca": 11.0, "tranca": {"tipo": "twist", "fileiras": 0, "mm": 8.0, "vao": 2.0, "desenho": "triangulo", "cm": 13.0, "presa": "solta"}, "cor": {"mechas": "#E8E2D2", "quanto": 0.5}, "sentido": "cai", "cacho": 4.0, "mecha": 8.0, "desalinho": 0.1, "volume": 2.6}}, # Twists com miçangas na ponta
	{"tx": "braid", "tp": 0.06, "sd": 0.04, "fl": 3, "bk": "braids", "fr": "braid_locks", "lk": 1.06, "real": {"alto": [18.0, 18.0, 18.0], "lado": 17.0, "nuca": 16.0, "tranca": {"tipo": "box", "fileiras": 0, "mm": 8.0, "vao": 2.0, "desenho": "quadrado", "cm": 18.0, "presa": "solta"}, "sentido": "cai", "cacho": 0.0, "mecha": 8.0, "desalinho": 0.1}}, # Box braids médias soltas no rosto
	{"tx": "braid", "tp": 0.06, "sd": 0.0, "fd": 5, "lu": 1, "fl": 3, "bk": "braids", "fr": "braid_locks", "lk": 0.65, "real": {"alto": [11.0, 11.0, 11.0], "lado": 0.1, "nuca": 0.1, "degrade": {"tipo": "alto", "pente": 0.1}, "tranca": {"tipo": "box", "fileiras": 0, "mm": 9.0, "vao": 2.0, "desenho": "quadrado", "cm": 11.0, "presa": "solta"}, "sentido": "cai", "cacho": 0.0, "mecha": 9.0, "desalinho": 0.15, "contorno": true}}, # Box braids curtas com degradê alto
	{"tx": "str", "tp": 0.063, "sd": 0.044, "lu": 1, "part_at": 0.01, "fr": "dutch", "fl": 3, "bn": 8, "fan": 0.1, "gap": 0.032, "loop": 0.12, "tl": 1.2, "real": {"alto": [1.2, 1.2, 1.2], "lado": 1.0, "nuca": 1.0, "risca": {"lado": "meio", "navalha": false}, "tranca": {"tipo": "nago", "fileiras": 8, "mm": 14.0, "vao": 4.0, "desenho": "curva", "cm": 24.0, "presa": "solta"}, "sentido": "natural", "cacho": 0.0, "mecha": 14.0, "desalinho": 0.0, "contorno": true}}, # Nagô com risca no meio e pontas no ombro
	{"tx": "str", "tp": 0.081, "sd": 0.057, "lu": 1, "fl": 1, "fr": "dutch", "bn": 6, "fan": 0.1, "gap": 0.032, "tl": 0.4, "real": {"alto": [1.3, 1.3, 1.3], "lado": 1.1, "nuca": 1.0, "tranca": {"tipo": "nago", "fileiras": 6, "mm": 18.0, "vao": 4.0, "desenho": "reto", "cm": 8.0, "presa": "nuca"}, "sentido": "natural", "cacho": 0.0, "mecha": 18.0, "desalinho": 0.0, "contorno": true}}, # Seis nagôs grossos para trás
	{"tx": "str", "tp": 0.032, "sd": 0.022, "lu": 1, "fl": 1, "fr": "dutch", "bn": 10, "fan": 0.1, "gap": 0.024, "sweep": 0.06, "wave": 2, "loop": 0.07, "tl": 0.35, "real": {"alto": [0.9, 0.9, 0.9], "lado": 0.8, "nuca": 0.8, "tranca": {"tipo": "nago", "fileiras": 10, "mm": 7.0, "vao": 3.0, "desenho": "losango", "cm": 7.0, "presa": "nuca"}, "sentido": "natural", "cacho": 0.0, "mecha": 7.0, "desalinho": 0.0, "contorno": true}}, # Nagô fino em teia
	{"tx": "braid_zig", "tp": 0.049, "sd": 0.029, "fd": 5, "lu": 1, "fl": 1, "fr": "dutch", "bn": 6, "fan": 0.1, "gap": 0.032, "tl": 0.45, "real": {"alto": [1.1, 1.1, 1.1], "lado": 0.2, "nuca": 0.1, "degrade": {"tipo": "medio", "pente": 0.1}, "tranca": {"tipo": "costura", "fileiras": 6, "mm": 11.0, "vao": 4.0, "desenho": "zigue-zague", "cm": 9.0, "presa": "nuca"}, "sentido": "natural", "cacho": 0.0, "mecha": 11.0, "desalinho": 0.0, "contorno": true}}, # Nagô em raio com degradê
	{"tx": "str", "tp": 0.067, "sd": 0.04, "fd": 5, "lu": 1, "fl": 1, "fr": "dutch", "bn": 5, "fan": 0.1, "gap": 0.024, "tl": 0.5, "real": {"alto": [1.3, 1.3, 1.3], "lado": 0.1, "nuca": 0.1, "degrade": {"tipo": "alto", "pente": 0.1}, "tranca": {"tipo": "nago", "fileiras": 5, "mm": 15.0, "vao": 3.0, "desenho": "reto", "cm": 10.0, "presa": "nuca"}, "sentido": "natural", "cacho": 0.0, "mecha": 15.0, "desalinho": 0.0, "contorno": true}}, # Cinco tranças de luta com lateral zero
	{"tx": "str", "tp": 0.058, "sd": 0.035, "fd": 5, "lu": 1, "fl": 1, "fr": "dutch", "bn": 6, "fan": 0.1, "gap": 0.024, "bk": "knot", "knot": "woven", "real": {"alto": [1.2, 1.2, 1.2], "lado": 0.2, "nuca": 0.1, "degrade": {"tipo": "drop", "pente": 0.1}, "tranca": {"tipo": "costura", "fileiras": 6, "mm": 13.0, "vao": 3.0, "desenho": "reto", "cm": 16.0, "presa": "coque alto"}, "sentido": "natural", "cacho": 0.0, "mecha": 13.0, "desalinho": 0.0, "preso": "samurai", "no": "trancado", "contorno": true}}, # Nagô com coque samurai e drop
	{"tx": "locs", "tp": 0.231, "sd": 0.018, "fd": 1, "lu": 1, "fl": 1, "fr": "locs_top", "real": {"alto": [3.5, 3.5, 3.5], "lado": 1.5, "nuca": 0.4, "degrade": {"tipo": "taper", "pente": 0.4}, "sentido": "natural", "cacho": 5.0, "mecha": 6.0, "desalinho": 0.15, "volume": 2.6, "contorno": true, "locs": true}}, # Locs iniciais de pente com taper
	{"tx": "locs", "tp": 0.231, "sd": 0.327, "fl": 3, "fr": "locs_top", "bk": "dreads", "lk": 0.71, "sb": 0.1, "frame": 0.4, "wisp": 0.7, "real": {"alto": [12.0, 12.0, 12.0], "lado": 11.0, "nuca": 10.0, "sentido": "cai", "cacho": 5.0, "mecha": 8.0, "desalinho": 0.35, "volume": 2.6, "mechas_soltas": 0.4, "locs": true}}, # Locs na orelha com pontas cacheadas
	{"tx": "locs", "tp": 0.11, "sd": 0.09, "fl": 0, "fr": "locs_top", "bk": "dread_bun", "lk": 1.41, "sb": 0.1, "knot": "loose", "real": {"alto": [24.0, 24.0, 24.0], "lado": 22.0, "nuca": 22.0, "sentido": "tras", "cacho": 4.0, "mecha": 8.0, "desalinho": 0.2, "volume": 1.6, "preso": "samurai", "no": "solto", "locs": true}}, # Locs meio presas no alto
	{"tx": "locs", "tp": 0.169, "sd": 0.425, "fl": 3, "fr": "locs_top", "bk": "dreads", "lk": 1.6, "sb": 0.1, "real": {"alto": [48.0, 48.0, 50.0], "lado": 46.0, "nuca": 48.0, "sentido": "cai", "cacho": 4.0, "mecha": 9.0, "desalinho": 0.15, "volume": 2.0, "locs": true}}, # Locs longas até o meio das costas
	{"tx": "locs", "tp": 0.62, "sd": 0.5, "fl": 1, "fr": "locs_top", "real": {"alto": [8.0, 8.0, 8.0], "lado": 6.0, "nuca": 5.0, "sentido": "cima", "cacho": 4.0, "mecha": 30.0, "desalinho": 0.3, "volume": 7.0, "volume_lado": 5.0, "locs": true}}, # Wicks: locs grossas espetadas
	{"tx": "str", "tp": 0.081, "sd": 0.057, "fl": 1, "fr": "dutch", "bn": 5, "fan": 0.1, "gap": 0.024, "tl": 1.1, "real": {"alto": [2.0, 2.0, 2.0], "lado": 1.6, "nuca": 1.6, "tranca": {"tipo": "nago", "fileiras": 5, "mm": 18.0, "vao": 3.0, "desenho": "reto", "cm": 22.0, "presa": "nuca"}, "sentido": "natural", "cacho": 4.0, "mecha": 18.0, "desalinho": 0.05, "locs": true}}, # Locs torcidas em nagô para trás
	{"tx": "locs", "tp": 0.374, "sd": 0.0, "fd": 4, "fl": 1, "sp": 5, "fr": "locs_top", "real": {"alto": [6.0, 6.5, 6.0], "lado": 0.2, "nuca": 2.5, "degrade": {"tipo": "burst", "pente": 0.1}, "sentido": "natural", "cacho": 4.0, "mecha": 12.0, "desalinho": 0.7, "volume": 4.0, "locs": true}}, # Freeform curto com burst
	{"tx": "wavy", "tp": 0.128, "sd": 0.186, "fr": "fringe", "hl": 0.165, "fl": 2, "sb": 0.24, "real": {"alto": [20.0, 19.0, 17.0], "lado": 14.0, "nuca": 8.0, "franja": {"tipo": "reta", "cm": 7.5}, "sentido": "cai", "cacho": 48.0, "mecha": 7.0, "desalinho": 0.15, "volume": 1.6, "volume_lado": 2.0, "ponta": "reta"}}, # Bob francês na boca com franja reta
	{"tx": "wavy", "tp": 0.313, "sd": 0.295, "part_at": 0.17, "fr": "part", "fl": 1, "bk": "long", "lk": 0.81, "real": {"alto": [26.0, 25.0, 22.0], "lado": 20.0, "nuca": 12.0, "risca": {"lado": "baixa", "navalha": false}, "sentido": "lado", "cacho": 55.0, "mecha": 12.0, "desalinho": 0.15, "volume": 3.4, "volume_lado": 3.0, "ponta": "reta"}}, # Bob italiano volumoso de lado
	{"tx": "str", "tp": 0.231, "sd": 0.186, "part_at": 0.12, "fr": "part", "fl": 1, "real": {"alto": [24.0, 18.0, 9.0], "lado": 18.0, "nuca": 3.0, "risca": {"lado": "esquerda", "navalha": false}, "sentido": "cai", "cacho": 0.0, "mecha": 6.0, "desalinho": 0.05, "volume": 2.6, "volume_lado": 2.0, "camadas": [3, 9, 18], "ponta": "reta"}}, # Bob em A com nuca batida
	{"tx": "wavy", "tp": 0.169, "sd": 0.208, "part_at": 0.12, "fr": "part", "fl": 1, "sp": 5, "bk": "long", "lk": 0.8, "real": {"alto": [23.0, 22.0, 20.0], "lado": 17.0, "nuca": 11.0, "risca": {"lado": "esquerda", "navalha": false}, "sentido": "cai", "cacho": 46.0, "mecha": 15.0, "desalinho": 0.65, "volume": 2.0, "volume_lado": 2.2, "ponta": "camadas"}}, # Bob rasgado com pontas separadas
	{"tx": "curl", "tp": 0.476, "sd": 0.5, "fl": 1, "sp": 3, "bk": "long_short", "lk": 0.72, "fr": "locks", "real": {"alto": [20.0, 20.0, 19.0], "lado": 18.0, "nuca": 13.0, "sentido": "natural", "cacho": 15.0, "mecha": 15.0, "desalinho": 0.25, "volume": 5.0, "volume_lado": 6.0, "ponta": "camadas"}}, # Halo de cachos no queixo
	{"tx": "str", "tp": 0.128, "sd": 0.23, "part_at": 0.01, "fr": "part", "fl": 3, "gl": 0.1, "bk": "long", "lk": 0.85, "real": {"alto": [26.0, 25.0, 23.0], "lado": 20.0, "nuca": 12.0, "risca": {"lado": "meio", "navalha": false}, "sentido": "cai", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.0, "volume": 1.6, "volume_lado": 2.4, "gel": 0.2, "ponta": "virada"}}, # Bob espelhado com ponta virada para fora
	{"tx": "str", "tp": 0.149, "sd": 0.23, "fr": "fringe", "hl": 0.143, "fl": 2, "sb": 0.15, "real": {"alto": [17.0, 16.0, 14.0], "lado": 10.0, "nuca": 5.0, "franja": {"tipo": "reta", "cm": 6.5}, "sentido": "cai", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.05, "volume": 1.8, "volume_lado": 2.4, "ponta": "reta"}}, # Micro bob na altura da orelha
	{"tx": "str", "tp": 0.108, "sd": 0.143, "part_at": 0.01, "fr": "part", "fl": 3, "bk": "long", "lk": 1.15, "real": {"alto": [34.0, 33.0, 31.0], "lado": 29.0, "nuca": 22.0, "risca": {"lado": "meio", "navalha": false}, "sentido": "cai", "cacho": 0.0, "mecha": 6.0, "desalinho": 0.05, "volume": 1.4, "volume_lado": 1.6, "ponta": "reta"}}, # Long bob de ponta reta na clavícula
	{"tx": "wavy", "tp": 0.19, "sd": 0.208, "fr": "curtain", "hl": 0.286, "fl": 3, "bk": "long", "lk": 1.11, "real": {"alto": [16.0, 30.0, 30.0], "lado": 26.0, "nuca": 21.0, "franja": {"tipo": "cortina", "cm": 13.0}, "sentido": "cai", "cacho": 46.0, "mecha": 14.0, "desalinho": 0.5, "volume": 2.2, "volume_lado": 2.2, "ponta": "camadas"}}, # Long bob desfiado com franja cortina
	{"tx": "wavy", "tp": 0.21, "sd": 0.099, "fr": "side_fringe_long", "hl": 0.22, "fl": 1, "sb": 0.15, "real": {"alto": [12.0, 11.0, 8.0], "lado": 8.0, "nuca": 5.0, "franja": {"tipo": "lateral", "cm": 10.0}, "sentido": "lado", "cacho": 50.0, "mecha": 11.0, "desalinho": 0.5, "volume": 2.4, "volume_lado": 1.2, "camadas": [5, 8, 12], "ponta": "camadas"}}, # Bixie anos 90 com mechas separadas
	{"tx": "str", "tp": 0.251, "sd": 0.045, "fr": "side_fringe_long", "hl": 0.231, "fl": 1, "real": {"alto": [11.0, 8.0, 5.0], "lado": 3.0, "nuca": 2.0, "franja": {"tipo": "lateral", "cm": 10.5}, "sentido": "lado", "cacho": 0.0, "mecha": 9.0, "desalinho": 0.2, "volume": 2.8, "volume_lado": 0.7}}, # Pixie esculpido com franja varrida
	{"tx": "str", "tp": 0.057, "sd": 0.012, "fl": 1, "real": {"alto": [4.0, 3.5, 3.0], "lado": 1.8, "nuca": 1.0, "sentido": "lado", "cacho": 0.0, "mecha": 4.0, "desalinho": 0.05, "volume": 0.9, "volume_lado": 0.4}}, # Pixie rente polido
	{"tx": "str", "tp": 0.128, "sd": 0.034, "fr": "fringe", "hl": 0.057, "fl": 2, "real": {"alto": [4.0, 5.0, 5.0], "lado": 3.0, "nuca": 2.0, "franja": {"tipo": "reta", "cm": 2.6}, "sentido": "frente", "cacho": 0.0, "mecha": 6.0, "desalinho": 0.3, "volume": 1.6}}, # Pixie de franja micro
	{"tx": "str", "tp": 0.231, "sd": 0.0, "fd": 3, "sa": 0.1, "fr": "side_fringe_long", "hl": 0.264, "fl": 1, "real": {"alto": [13.0, 11.0, 7.0], "lado": 0.3, "nuca": 0.2, "degrade": {"tipo": "undercut", "pente": 2.0}, "franja": {"tipo": "lateral", "cm": 12.0}, "sentido": "lado", "cacho": 0.0, "mecha": 10.0, "desalinho": 0.35, "volume": 2.6}}, # Pixie com undercut na lateral
	{"tx": "coil", "tp": 0.159, "sd": 0.11, "fd": 1, "lu": 1, "fl": 1, "sp": 3, "real": {"alto": [2.2, 2.4, 2.2], "lado": 1.6, "nuca": 0.8, "degrade": {"tipo": "taper", "pente": 1.0}, "sentido": "natural", "cacho": 5.0, "mecha": 5.0, "desalinho": 0.15, "volume": 1.9, "volume_lado": 1.3, "contorno": true}}, # Crespo curtinho com contorno
	{"tx": "wavy", "tp": 0.231, "sd": 0.06, "fr": "crop", "hl": 0.132, "fl": 2, "shards": 1.04, "bk": "mullet", "real": {"alto": [7.0, 7.0, 7.0], "lado": 3.0, "nuca": 10.0, "franja": {"tipo": "texturizada", "cm": 6.0}, "sentido": "frente", "cacho": 44.0, "mecha": 10.0, "desalinho": 0.55, "volume": 2.6, "mullet": true, "ponta": "camadas"}}, # Mixie: pixie com nuca longa
	{"tx": "str", "tp": 0.094, "sd": 0.052, "op": 0.97, "fl": 1, "real": {"alto": [1.2, 1.2, 1.2], "lado": 1.0, "nuca": 0.8, "sentido": "natural", "cacho": 0.0, "mecha": 3.0, "desalinho": 0.0}}, # Raspada na máquina 4
	{"tx": "wavy", "tp": 0.333, "sd": 0.23, "fr": "curtain", "hl": 0.22, "fl": 3, "sp": 5, "bk": "long", "lk": 1.11, "real": {"alto": [12.0, 22.0, 30.0], "lado": 24.0, "nuca": 30.0, "franja": {"tipo": "cortina", "cm": 10.0}, "sentido": "natural", "cacho": 42.0, "mecha": 14.0, "desalinho": 0.6, "volume": 3.6, "volume_lado": 2.4, "camadas": [10, 18, 30], "ponta": "camadas"}}, # Shag moderno com franja cheia
	{"tx": "curl", "tp": 0.476, "sd": 0.425, "fr": "curl_fringe", "hl": 0.22, "fl": 2, "shards": 0.96, "sp": 3, "bk": "curly_long", "lk": 0.96, "real": {"alto": [12.0, 20.0, 26.0], "lado": 22.0, "nuca": 26.0, "franja": {"tipo": "texturizada", "cm": 10.0}, "sentido": "natural", "cacho": 18.0, "mecha": 17.0, "desalinho": 0.45, "volume": 5.0, "volume_lado": 4.2, "camadas": [10, 18, 26], "ponta": "camadas"}}, # Shag de cachos com franja
	{"tx": "wavy", "tp": 0.374, "sd": 0.164, "fr": "curtain", "hl": 0.242, "fl": 3, "sp": 5, "bk": "long", "lk": 1.5, "fr2": "locks", "real": {"alto": [11.0, 20.0, 36.0], "lado": 24.0, "nuca": 40.0, "franja": {"tipo": "cortina", "cm": 11.0}, "sentido": "natural", "cacho": 50.0, "mecha": 13.0, "desalinho": 0.6, "volume": 4.0, "volume_lado": 1.8, "camadas": [9, 18, 40], "mullet": true, "ponta": "camadas"}}, # Wolf cut longo com pontas ralas
	{"tx": "str", "tp": 0.098, "sd": 0.143, "fr": "fringe", "hl": 0.165, "fl": 2, "bk": "long", "lk": 1.7, "real": {"alto": [24.0, 44.0, 52.0], "lado": 20.0, "nuca": 54.0, "franja": {"tipo": "reta", "cm": 7.5}, "sentido": "cai", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.0, "volume": 1.3, "volume_lado": 1.6, "camadas": [20, 54], "ponta": "reta"}}, # Hime: lateral reta no rosto e longo atrás
	{"tx": "str", "tp": 0.169, "sd": 0.251, "part_at": 0.01, "fr": "part", "fl": 3, "bk": "long", "lk": 1.5, "real": {"alto": [22.0, 22.0, 20.0], "lado": 18.0, "nuca": 50.0, "risca": {"lado": "meio", "navalha": false}, "sentido": "cai", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.05, "volume": 2.0, "volume_lado": 2.6, "camadas": [18, 50], "ponta": "reta"}}, # Água-viva: bob por cima do longo
	{"tx": "str", "tp": 0.067, "sd": 0.088, "part_at": 0.01, "fr": "part", "fl": 3, "bk": "long", "lk": 1.7, "real": {"alto": [55.0, 55.0, 55.0], "lado": 52.0, "nuca": 52.0, "risca": {"lado": "meio", "navalha": false}, "sentido": "cai", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.0, "volume": 1.0, "volume_lado": 1.1, "ponta": "reta"}}, # Liso comprido com risca no meio
	{"tx": "wavy", "tp": 0.333, "sd": 0.164, "fr": "fringe", "hl": 0.209, "fl": 2, "bk": "long", "lk": 1.7, "real": {"alto": [20.0, 40.0, 46.0], "lado": 42.0, "nuca": 46.0, "franja": {"tipo": "reta", "cm": 9.5}, "sentido": "cai", "cacho": 55.0, "mecha": 8.0, "desalinho": 0.1, "volume": 3.6, "volume_lado": 1.8}}, # Comprido com franja pesada anos 60
	{"tx": "wavy", "tp": 0.292, "sd": 0.338, "fr": "curtain", "hl": 0.3, "fl": 3, "bk": "long", "lk": 1.63, "real": {"alto": [18.0, 32.0, 44.0], "lado": 30.0, "nuca": 44.0, "franja": {"tipo": "cortina", "cm": 16.0}, "sentido": "tras", "cacho": 60.0, "mecha": 18.0, "desalinho": 0.2, "volume": 3.2, "volume_lado": 3.4, "camadas": [16, 28, 44], "ponta": "virada"}}, # Camadas anos 70 viradas para trás
	{"tx": "wavy", "tp": 0.19, "sd": 0.23, "part_at": 0.12, "fr": "part", "fl": 1, "bk": "long", "lk": 1.63, "real": {"alto": [36.0, 42.0, 44.0], "lado": 40.0, "nuca": 42.0, "risca": {"lado": "esquerda", "navalha": false}, "sentido": "cai", "cacho": 70.0, "mecha": 14.0, "desalinho": 0.05, "volume": 2.2, "volume_lado": 2.4, "camadas": [34, 40, 44], "ponta": "enrolada"}}, # Pontas em C com camadas invisíveis
	{"tx": "curl", "tp": 0.374, "sd": 0.447, "part_at": 0.12, "fr": "part", "fl": 1, "sp": 3, "bk": "curly_long", "lk": 1.48, "real": {"alto": [30.0, 36.0, 40.0], "lado": 34.0, "nuca": 40.0, "risca": {"lado": "esquerda", "navalha": false}, "sentido": "cai", "cacho": 20.0, "mecha": 18.0, "desalinho": 0.3, "volume": 4.0, "volume_lado": 4.4, "camadas": [26, 34, 40], "ponta": "camadas"}}, # Cachos longos em U com risca de lado
	{"tx": "wavy", "tp": 0.21, "sd": 0.0, "fd": 3, "sa": 0.15, "part_at": 0.17, "fr": "part", "fl": 1, "bk": "long", "lk": 1.48, "real": {"alto": [34.0, 38.0, 40.0], "lado": 0.3, "nuca": 38.0, "degrade": {"tipo": "undercut", "pente": 3.0}, "risca": {"lado": "baixa", "navalha": false}, "sentido": "lado", "cacho": 50.0, "mecha": 13.0, "desalinho": 0.25, "volume": 2.4}}, # Longo de lado com sidecut
	{"tx": "coil", "tp": 0.62, "sd": 0.5, "fl": 1, "sp": 3, "bk": "long_short", "lk": 0.72, "fr": "locks", "real": {"alto": [15.0, 16.0, 15.0], "lado": 15.0, "nuca": 13.0, "sentido": "natural", "cacho": 5.0, "mecha": 5.0, "desalinho": 0.2, "volume": 12.0, "volume_lado": 12.0}}, # Afro redondo grande
	{"tx": "curl", "tp": 0.527, "sd": 0.5, "part_at": 0.12, "fr": "part", "fl": 1, "sp": 3, "bk": "curly_long", "lk": 0.8, "real": {"alto": [20.0, 21.0, 21.0], "lado": 20.0, "nuca": 20.0, "risca": {"lado": "esquerda", "navalha": false}, "sentido": "cai", "cacho": 10.0, "mecha": 12.0, "desalinho": 0.3, "volume": 5.5, "volume_lado": 7.0}}, # Twist out na altura do ombro
	{"tx": "str", "tp": 0.11, "sd": 0.077, "fl": 1, "fr": "dutch", "bn": 1, "fan": 0.1, "gap": 0.0, "tl": 1.5, "real": {"alto": [40.0, 40.0, 40.0], "lado": 38.0, "nuca": 38.0, "tranca": {"tipo": "embutida", "fileiras": 1, "mm": 34.0, "vao": 0.0, "desenho": "reto", "cm": 34.0, "presa": "solta"}, "sentido": "natural", "cacho": 0.0, "mecha": 22.0, "desalinho": 0.12}}, # Trança central embutida com rabo trançado
	{"tx": "str", "tp": 0.072, "sd": 0.05, "fl": 1, "fr": "dutch", "bn": 3, "fan": 0.1, "gap": 0.032, "bk": "pony", "height": 0.88, "tail": "str", "real": {"alto": [42.0, 42.0, 42.0], "lado": 40.0, "nuca": 40.0, "tranca": {"tipo": "embutida", "fileiras": 3, "mm": 16.0, "vao": 4.0, "desenho": "reto", "cm": 40.0, "presa": "rabo alto"}, "sentido": "natural", "cacho": 0.0, "mecha": 16.0, "desalinho": 0.05, "preso": "rabo", "altura": "alto"}}, # Três nagôs e rabo alto liso
	{"tx": "str", "tp": 0.058, "sd": 0.041, "fl": 1, "fr": "dutch", "bn": 6, "fan": 0.1, "gap": 0.024, "tl": 1.5, "real": {"alto": [40.0, 40.0, 40.0], "lado": 38.0, "nuca": 38.0, "tranca": {"tipo": "nago", "fileiras": 6, "mm": 13.0, "vao": 3.0, "desenho": "reto", "cm": 30.0, "presa": "solta"}, "sentido": "natural", "cacho": 0.0, "mecha": 13.0, "desalinho": 0.05}}, # Seis nagôs de luta com trança única na nuca
	{"tx": "str", "tp": 0.11, "sd": 0.077, "fl": 1, "fr": "dutch", "bn": 2, "fan": 0.1, "gap": 0.048, "bk": "puffs2", "knot": "woven", "real": {"alto": [40.0, 40.0, 40.0], "lado": 38.0, "nuca": 38.0, "tranca": {"tipo": "embutida", "fileiras": 2, "mm": 26.0, "vao": 6.0, "desenho": "reto", "cm": 36.0, "presa": "dois coques baixos"}, "sentido": "natural", "cacho": 0.0, "mecha": 20.0, "desalinho": 0.1, "preso": "dois coques", "no": "trancado"}}, # Duas boxeadoras com coque em cada ponta
	{"tx": "str", "tp": 0.11, "sd": 0.077, "part_at": 0.17, "fr": "dutch", "fl": 1, "bn": 1, "fan": 0.1, "gap": 0.0, "hook": 0.16, "tl": 1.5, "frame": 0.5, "wisp": 0.75, "real": {"alto": [40.0, 42.0, 42.0], "lado": 40.0, "nuca": 40.0, "risca": {"lado": "baixa", "navalha": false}, "tranca": {"tipo": "embutida", "fileiras": 1, "mm": 38.0, "vao": 0.0, "desenho": "lateral", "cm": 36.0, "presa": "solta"}, "sentido": "natural", "cacho": 0.0, "mecha": 6.0, "desalinho": 0.35, "mechas_soltas": 0.5}}, # Espinha de peixe de lado
	{"tx": "str", "tp": 0.108, "sd": 0.076, "part_at": 0.01, "fr": "dutch", "fl": 3, "bn": 2, "fan": 0.1, "gap": 0.0, "loop": 0.18, "bk": "bun_low", "knot": "woven", "real": {"alto": [40.0, 40.0, 40.0], "lado": 40.0, "nuca": 40.0, "risca": {"lado": "meio", "navalha": false}, "tranca": {"tipo": "embutida", "fileiras": 2, "mm": 24.0, "vao": 0.0, "desenho": "coroa", "cm": 44.0, "presa": "coroa"}, "sentido": "natural", "cacho": 0.0, "mecha": 18.0, "desalinho": 0.15}}, # Coroa de trança em volta da cabeça
	{"tx": "str", "tp": 0.047, "sd": 0.09, "fl": 0, "gl": 0.15, "bk": "pony", "height": 0.88, "tail": "bubble", "real": {"alto": [44.0, 44.0, 44.0], "lado": 42.0, "nuca": 42.0, "sentido": "tras", "cacho": 0.0, "mecha": 16.0, "desalinho": 0.0, "volume": 0.8, "gel": 0.3, "preso": "rabo", "altura": "alto"}}, # Rabo de bolhas
	{"tx": "str", "tp": 0.036, "sd": 0.09, "fl": 0, "gl": 0.25, "bk": "pony", "height": 0.88, "tail": "str", "knot": "woven", "real": {"alto": [46.0, 46.0, 46.0], "lado": 44.0, "nuca": 44.0, "sentido": "tras", "cacho": 0.0, "mecha": 8.0, "desalinho": 0.0, "volume": 0.7, "gel": 0.5, "preso": "rabo", "altura": "alto", "no": "trancado"}}, # Rabo alto com trança enrolada na base
	{"tx": "wavy", "tp": 0.087, "sd": 0.09, "part_at": 0.01, "fr": "part", "fl": 3, "bk": "pony", "height": 0.2, "tail": "wavy", "frame": 0.9, "wisp": 0.95, "real": {"alto": [38.0, 40.0, 40.0], "lado": 38.0, "nuca": 38.0, "risca": {"lado": "meio", "navalha": false}, "sentido": "tras", "cacho": 60.0, "mecha": 12.0, "desalinho": 0.25, "volume": 1.2, "preso": "rabo", "altura": "baixo", "mechas_soltas": 0.9}}, # Rabo baixo com mechas no rosto
	{"tx": "wavy", "tp": 0.098, "sd": 0.09, "fl": 0, "sp": 5, "bk": "bun", "knot": "loose", "frame": 0.8, "wisp": 0.9, "real": {"alto": [36.0, 38.0, 38.0], "lado": 36.0, "nuca": 36.0, "sentido": "tras", "cacho": 50.0, "mecha": 14.0, "desalinho": 0.7, "volume": 1.3, "preso": "coque alto", "no": "solto", "mechas_soltas": 0.8}}, # Coque alto bagunçado com fios soltos
	{"tx": "str", "tp": 0.03, "sd": 0.09, "part_at": 0.12, "fr": "part", "fl": 1, "gl": 0.45, "bk": "bun_low", "knot": "polished", "real": {"alto": [38.0, 38.0, 38.0], "lado": 36.0, "nuca": 36.0, "risca": {"lado": "esquerda", "navalha": false}, "sentido": "lado", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.0, "volume": 0.5, "gel": 0.9, "preso": "coque baixo", "no": "liso"}}, # Coque baixo esticado com risca de lado
	{"tx": "str", "tp": 0.057, "sd": 0.03, "fd": 1, "sa": 0.1, "fl": 0, "bk": "bun", "knot": "loose", "real": {"alto": [30.0, 32.0, 32.0], "lado": 28.0, "nuca": 0.3, "degrade": {"tipo": "undercut", "pente": 2.0}, "sentido": "tras", "cacho": 0.0, "mecha": 12.0, "desalinho": 0.3, "volume": 0.9, "preso": "coque alto", "no": "solto"}}, # Undercut na nuca com coque alto
	{"tx": "wavy", "tp": 0.11, "sd": 0.09, "fl": 3, "bk": "long", "knot": "loose", "lk": 1.5, "fr": "locks", "fr2": "top_knot", "real": {"alto": [38.0, 42.0, 44.0], "lado": 40.0, "nuca": 42.0, "sentido": "cai", "cacho": 40.0, "mecha": 16.0, "desalinho": 0.35, "volume": 1.6, "volume_lado": 2.2, "preso": "coque alto", "no": "solto"}}, # Meio preso com nó no alto e ondas
	{"tx": "str", "tp": 0.036, "sd": 0.09, "part_at": 0.01, "fr": "part", "fl": 3, "bk": "puffs2", "knot": "loose", "frame": 0.3, "wisp": 0.65, "real": {"alto": [30.0, 30.0, 30.0], "lado": 28.0, "nuca": 28.0, "risca": {"lado": "meio", "navalha": false}, "sentido": "tras", "cacho": 0.0, "mecha": 10.0, "desalinho": 0.15, "volume": 0.7, "preso": "puffs", "no": "solto", "mechas_soltas": 0.3}}, # Dois coques altos com risca em zigue-zague
	{"tx": "str", "tp": 0.049, "sd": 0.034, "fl": 1, "fr": "dutch", "bn": 9, "fan": 0.1, "gap": 0.024, "hook": 0.16, "tl": 1.5, "real": {"alto": [1.2, 1.2, 1.2], "lado": 1.1, "nuca": 1.0, "tranca": {"tipo": "nago", "fileiras": 9, "mm": 11.0, "vao": 3.0, "desenho": "lateral", "cm": 34.0, "presa": "solta"}, "sentido": "natural", "cacho": 0.0, "mecha": 11.0, "desalinho": 0.0}}, # Nagô lateral até o ombro
	{"tx": "str", "tp": 0.045, "sd": 0.032, "fl": 1, "fr": "dutch", "bn": 7, "fan": 0.22, "gap": 0.03, "tl": 1.5, "tone": "#D8A24A", "streak": 0.5, "ribbon": 0.3, "twine": 1, "real": {"alto": [1.1, 1.1, 1.1], "lado": 1.0, "nuca": 1.0, "tranca": {"tipo": "nago", "fileiras": 7, "mm": 10.0, "vao": 3.0, "desenho": "fulani", "cm": 38.0, "presa": "solta"}, "cor": {"mechas": "#D8A24A", "quanto": 0.5}, "sentido": "natural", "cacho": 0.0, "mecha": 10.0, "desalinho": 0.0}}, # Fulani com trança no meio e contas
	{"tx": "braid", "tp": 0.06, "sd": 0.04, "part_at": 0.01, "fr": "braid_locks", "fl": 3, "bk": "braids", "lk": 1.7, "real": {"alto": [52.0, 52.0, 52.0], "lado": 52.0, "nuca": 52.0, "risca": {"lado": "meio", "navalha": false}, "tranca": {"tipo": "box", "fileiras": 0, "mm": 5.0, "vao": 1.5, "desenho": "quadrado", "cm": 52.0, "presa": "solta"}, "sentido": "cai", "cacho": 0.0, "mecha": 5.0, "desalinho": 0.05}}, # Knotless finas até a cintura
	{"tx": "braid", "tp": 0.06, "sd": 0.04, "part_at": 0.12, "fr": "braid_locks", "fl": 1, "bk": "braids", "lk": 1.18, "real": {"alto": [22.0, 22.0, 21.0], "lado": 20.0, "nuca": 17.0, "risca": {"lado": "esquerda", "navalha": false}, "tranca": {"tipo": "box", "fileiras": 0, "mm": 8.0, "vao": 2.0, "desenho": "quadrado", "cm": 20.0, "presa": "solta"}, "sentido": "cai", "cacho": 0.0, "mecha": 8.0, "desalinho": 0.05, "ponta": "reta"}}, # Box braids em bob no queixo
	{"tx": "braid", "tp": 0.06, "sd": 0.04, "fl": 3, "bk": "braids", "fr": "braid_locks", "lk": 1.7, "frame": 1.0, "wisp": 1.0, "real": {"alto": [44.0, 44.0, 44.0], "lado": 44.0, "nuca": 44.0, "tranca": {"tipo": "box", "fileiras": 0, "mm": 6.0, "vao": 2.0, "desenho": "quadrado", "cm": 44.0, "presa": "solta"}, "sentido": "cai", "cacho": 16.0, "mecha": 6.0, "desalinho": 0.55, "mechas_soltas": 1.0}}, # Boho braids com cachos soltos
	{"tx": "coil", "tp": 0.169, "sd": 0.5, "fl": 3, "fr": "twists", "bk": "braids", "lk": 1.6, "real": {"alto": [38.0, 38.0, 38.0], "lado": 38.0, "nuca": 38.0, "tranca": {"tipo": "twist", "fileiras": 0, "mm": 8.0, "vao": 2.0, "desenho": "quadrado", "cm": 38.0, "presa": "solta"}, "sentido": "cai", "cacho": 12.0, "mecha": 9.0, "desalinho": 0.35, "volume": 2.0}}, # Passion twists na altura do peito
	{"tx": "locs", "tp": 0.169, "sd": 0.425, "fl": 3, "fr": "locs_top", "bk": "dreads", "lk": 1.6, "sb": 0.1, "frame": 0.8, "wisp": 0.9, "real": {"alto": [40.0, 40.0, 40.0], "lado": 40.0, "nuca": 40.0, "sentido": "cai", "cacho": 12.0, "mecha": 9.0, "desalinho": 0.4, "volume": 2.0, "mechas_soltas": 0.8, "locs": true}}, # Faux locs com cachos na ponta
	{"tx": "str", "tp": 0.11, "sd": 0.077, "fl": 1, "fr": "dutch", "bn": 5, "fan": 0.1, "gap": 0.048, "sweep": 0.06, "wave": 2, "loop": 0.07, "bk": "puffs2", "knot": "woven", "real": {"alto": [3.0, 3.0, 3.0], "lado": 2.6, "nuca": 2.6, "tranca": {"tipo": "nago", "fileiras": 5, "mm": 30.0, "vao": 6.0, "desenho": "losango", "cm": 0.0, "presa": "nos"}, "sentido": "natural", "cacho": 4.0, "mecha": 30.0, "desalinho": 0.0, "volume": 3.0}}, # Nós bantu
	{"tx": "str", "tp": 0.049, "sd": 0.034, "fl": 1, "fr": "dutch", "bn": 6, "fan": 0.1, "gap": 0.024, "loop": 0.18, "hook": 0.05, "bk": "puff", "real": {"alto": [1.2, 1.2, 1.2], "lado": 1.0, "nuca": 1.0, "tranca": {"tipo": "costura", "fileiras": 6, "mm": 11.0, "vao": 3.0, "desenho": "coracao", "cm": 14.0, "presa": "puff"}, "sentido": "natural", "cacho": 5.0, "mecha": 11.0, "desalinho": 0.0, "preso": "puff"}}, # Nagô em coração com puff alto
	{"tx": "str", "tp": 0.049, "sd": 0.034, "fl": 1, "fr": "dutch", "bn": 8, "fan": 0.1, "gap": 0.016, "bk": "pony", "height": 0.88, "tail": "str", "real": {"alto": [1.2, 1.2, 1.2], "lado": 1.1, "nuca": 1.1, "tranca": {"tipo": "costura", "fileiras": 8, "mm": 11.0, "vao": 2.0, "desenho": "reto", "cm": 46.0, "presa": "rabo alto"}, "sentido": "natural", "cacho": 0.0, "mecha": 11.0, "desalinho": 0.0, "preso": "rabo", "altura": "alto"}}, # Oito nagôs de costura em rabo alto
	{"tx": "str", "tp": 0.076, "sd": 0.053, "fl": 1, "fr": "dutch", "bn": 6, "fan": 0.1, "gap": 0.024, "sweep": 0.09, "wave": 2, "bk": "bun_low", "knot": "woven", "real": {"alto": [1.6, 1.6, 1.6], "lado": 1.4, "nuca": 1.4, "tranca": {"tipo": "nago", "fileiras": 6, "mm": 17.0, "vao": 3.0, "desenho": "s", "cm": 20.0, "presa": "coque baixo"}, "sentido": "natural", "cacho": 5.0, "mecha": 17.0, "desalinho": 0.05, "preso": "coque baixo", "no": "trancado"}}, # Flat twists com coque baixo
	{"tx": "str", "tp": 0.081, "sd": 0.057, "fl": 1, "fr": "dutch", "bn": 2, "fan": 0.1, "gap": 0.024, "loop": 0.12, "bk": "pony", "height": 0.2, "tail": "wavy", "real": {"alto": [30.0, 32.0, 32.0], "lado": 28.0, "nuca": 28.0, "tranca": {"tipo": "embutida", "fileiras": 2, "mm": 18.0, "vao": 3.0, "desenho": "curva", "cm": 28.0, "presa": "rabo baixo"}, "sentido": "natural", "cacho": 22.0, "mecha": 16.0, "desalinho": 0.15, "preso": "rabo", "altura": "baixo"}}, # Rabo baixo com laterais em twist
	{"tx": "str", "tp": 0.049, "sd": 0.034, "fl": 1, "fr": "dutch", "bn": 6, "fan": 0.1, "gap": 0.024, "tl": 0.2, "fr2": "curl_fringe", "real": {"alto": [22.0, 22.0, 4.0], "lado": 1.0, "nuca": 1.0, "tranca": {"tipo": "nago", "fileiras": 6, "mm": 11.0, "vao": 3.0, "desenho": "reto", "cm": 4.0, "presa": "nuca"}, "sentido": "natural", "cacho": 14.0, "mecha": 14.0, "desalinho": 0.35, "volume": 4.0}}, # Topo solto com nuca em nagô
	{"tx": "str", "tp": 0.099, "sd": 0.069, "fl": 1, "fr": "dutch", "bn": 2, "fan": 0.1, "gap": 0.032, "loop": 0.12, "bk": "bun_low", "knot": "woven", "frame": 0.4, "wisp": 0.7, "real": {"alto": [38.0, 38.0, 38.0], "lado": 36.0, "nuca": 36.0, "tranca": {"tipo": "embutida", "fileiras": 2, "mm": 22.0, "vao": 4.0, "desenho": "curva", "cm": 30.0, "presa": "coque baixo"}, "sentido": "natural", "cacho": 0.0, "mecha": 18.0, "desalinho": 0.2, "preso": "coque baixo", "no": "trancado", "mechas_soltas": 0.4}}, # Duas tranças com nó torcido na nuca
	# cortes 2026/27: fim
]

## Luz de octógono (o clima das fotos oficiais e da entrada no cage): os refletores ficam logo
## acima da grade, então a luz principal cai quase de cima. Testa, dorso do nariz, maçãs, trapézio e
## ombros acendem; órbitas, embaixo do nariz, do queixo e do peitoral caem no escuro. Pouco
## rebatedor (contraste alto) e duas luzes de recorte nas cores dos corners, vermelho de um lado e
## azul do outro. A pele brilha mais que numa foto de estúdio (suor e vaselina sob o refletor).
const LIGHT := Vector3(-0.2, -0.8, 0.57)
const AMBIENT := 0.4
const KEY := 0.74
## Luzes de recorte dos corners: tom de foto (antes saturadas, pintavam cabelo e pescoço de vermelho e azul)
## Luzes de recorte (1.37.0: quase brancas, como as barras de estúdio das fotos oficiais; antes uma
## vermelha e uma azul de cartaz)
const RIM_RED := Color(0.9, 0.84, 0.78)
const RIM_BLUE := Color(0.8, 0.86, 0.94)
const SHEEN := 1.8
## Quanto as sombras de cima (órbitas, embaixo do nariz, do lábio e do queixo) pesam a mais que
## na luz de estúdio.
const OVERHEAD := 1.5


## Luz de recorte dos corners somada a uma cor (mistura de tela: clareia sem estourar).
## `side` < 0 = lado esquerdo do quadro (corner vermelho), > 0 = direito (azul).
static func _rim_add(col: Color, side: float, amount: float) -> Color:
	if amount <= 0.0:
		return col
	var rim: Color = RIM_RED if side < 0.0 else RIM_BLUE
	var a := clampf(amount, 0.0, 1.0)
	return Color(col.r + (1.0 - col.r) * rim.r * a, col.g + (1.0 - col.g) * rim.g * a, col.b + (1.0 - col.b) * rim.b * a, col.a)
const HEAD_SCALE := 0.8
## Rosto um pouco mais estreito que o gerado: a proporção largura/altura fica mais perto da de
## uma cabeça real e o retrato perde o ar "inchado".
const HEAD_W := 0.93


## No retrato e na cabeça do BodyView, compensa a soma dos sorteios
## independentes de altura, largura e maçãs. Distribui a correção pelos dois
## eixos para preservar o porte da cabeça em relação aos ombros.
static func face_aspect(f: Dictionary) -> Vector2:
	var fem := bool(f.get("fem", false))
	var base := Vector2(0.98, 1.02) if fem else Vector2(0.989, 1.021)
	var width := float(f["fw"]) * base.x * HEAD_W * (float(f["cheek_w"]) + 0.025 * float(f["cheekbone"]))
	var ratio := float(f["fh"]) * base.y / maxf(width, 0.01)
	var ref := 1.47 if fem else 1.39
	# Preserva o contraste entre um crânio longo e um largo, mas
	# comprime os extremos de largura e altura sorteados juntos.
	var target := (1.405 if fem else 1.365) + 0.152 * tanh((ratio - ref) / 0.263)
	var k := sqrt(clampf(target / ratio, 0.79, 1.27))
	return base * Vector2(1.0 / k, k)


var _f: Dictionary = {}
var _brow_k := 1.0
var _brow_paths := [PackedVector2Array(), PackedVector2Array()]
# Lesão, fase da recuperação e lado. A ficha recebe uma cópia imutável.
enum Recovery { NONE, BROW, NOSE, ORBIT }
var recovery := Vector3i.ZERO
var _dirty := true
# Geometria do retrato atual (em pixels)
var _s := 0.0
var _c := Vector2.ZERO
var _hc := Vector2.ZERO
var _fw := 0.0
# Medidas lidas uma vez. A malha da barba consulta o contorno milhares de vezes.
var athlete_portrait := false
var _arch_relief := 0.4
var _jaw_plane := 0.0
var _jaw_load := 0.0
var _orbital_axis := 0.0
# Cada retrato pode ser preparado numa thread diferente. As mechas de uma
# mesma foto reaproveitam os índices sem uma tabela global compartilhada.
var _bundle_indices: Dictionary = {}
var _turn := 0.0
var _roll := 0.0
var _projecting := false
var _projection := PackedVector2Array()
const PROJ_COLS := 39
const PROJ_ROWS := 43
var _fh := 0.0
var _geo: Dictionary = {}
var _geo_v := PackedFloat32Array()
var _geo_k := PackedFloat32Array()
var _R := 0.0
var _fm := false
var _ff := false
var _ml := false
var _rect := Rect2()
var _det := 1.0
var _light := Vector3.ZERO
## Luz de beleza (rostos femininos): refletor mais de frente, sombras macias.
var _soft := 0.0
# Traços em coordenadas normalizadas do rosto (u = x/fw, v = y/fh a partir do centro da cabeça)
var _E := 0.0
var _X := 0.0
var _N := 0.0
var _M := 0.0
var _NW := 0.0
## Meia largura do olho em meias larguras do rosto (o eye_w do gerador ajustado à medida de gente)
var _EW := 0.2
var _BW := 0.0
var _MW := 0.0
## Linha da boca e lábio de baixo do último _mouth() (para o reforço dos retratos pequenos).
var _mouth_line := PackedVector2Array()
var _mouth_top := PackedVector2Array()
var _mouth_upper_edge := PackedVector2Array()
var _mouth_lo := PackedVector2Array()
## Olhos do último _eyes() (branco, íris, linha de cima): o acabamento vai por cima da luz por malha.
var _eye_fin: Array = []
## Abertura do olho do último _eyes() em meias larguras do rosto (1.56): do centro à borda da
## pálpebra de cima e à de baixo. A luz por malha (FaceShade) esculpe as pálpebras em volta dela.
var _eye_up_u := 0.085
var _eye_lo_u := 0.055
var _ND := 0.0
var _skin := Color.WHITE
## Ombro da luz na pele: acima de _lum_knee a luminância se aproxima de _lum_top sem passar.
var _lum_knee := 9.0
var _lum_top := 10.0
var _beard_p: Dictionary = {}
var _shadow_p: Dictionary = {}
var _blotches: Array = []
var _k := PackedFloat32Array()
var _half := Vector3.ZERO
var _shadow_col := Color.BLACK
var _beard_data: Array = []
# Gravação dos comandos de desenho: o retrato pronto fica num cache global e é só reproduzido
# quando a tela o recria (listas de elenco, mercado, etc.).
var _rec: Array = []
var _recording := false
## Grava os comandos sem desenhar (o retrato está fora da árvore, em outra thread).
var _silent := false
static var _cmd_cache: Dictionary = {}
static var _cmd_cache_order: Array = []
## 3.45: cada camada pesa ~0,5 MB; 720 chegavam a ~340 MB no PC. O celular corta mais (main.gd).
const CMD_CACHE_MAX := 240
# Contexto da malha que está sendo gerada
var _mesh_c := Vector2.ZERO
var _mesh_b := PackedVector2Array()
var _blob_c := Vector2.ZERO
var _blob_r := 1.0
var _blob_m: Array = [] # malha do último _blob (para a textura de fios)
var _hair_style: Dictionary = {}
## Cor da barba já com a tinta do estilo (descolorida), sem mexer na sobrancelha.
var _bcol := Color.BLACK
var _cap_in := PackedVector2Array()
var _cap_out := PackedVector2Array()
# Estampas prontas para imprimir no peito (texturas do DecalCache)
var _crest_tex: Texture2D = null
var _sponsor_tex: Texture2D = null


## Rosto pela semente, etnia, idade e ajustes do editor (`look`).
func set_face(seed_value: int, eth_: int, age_: int, look_: Dictionary = {}) -> void:
	face_seed = seed_value
	eth = eth_
	age = age_
	look = look_
	queue_redraw()


## Retratos sendo montados em outra thread por `set_face_async` (as capturas esperam zerar).
static var async_pending := 0
## Números dessas tarefas no WorkerThreadPool, para `drain_async` encerrar ao fechar o jogo.
static var _async_tasks: Array[int] = []
var _async_want := 0
## Não desenha nada (o retrato ainda não tem rosto: o primeiro vem por `set_face_async`).
var blank := false:
	set(v):
		blank = v
		queue_redraw()


## Troca o rosto sem travar a tela: as camadas são montadas em outra thread, num retrato solto
## igual a este, e só então o rosto novo aparece (até lá fica o anterior). É o que o editor de
## visual usa: cada ajuste custava a montagem inteira na thread principal.
func set_face_async(seed_value: int, eth_: int, age_: int, look_: Dictionary = {}) -> void:
	# Antes do primeiro quadro o tamanho ainda não chegou: vale o mínimo pedido (é o que o
	# retrato sem expansão recebe). Se o tamanho final for outro, o `_draw` monta de novo.
	var sz := size
	if minf(sz.x, sz.y) <= 4.0:
		sz = custom_minimum_size
	if minf(sz.x, sz.y) <= 4.0 or photo != null:
		blank = false
		set_face(seed_value, eth_, age_, look_)
		return
	var want := hash([seed_value, eth_, age_, look_, sz, athlete_portrait])
	if want == _async_want:
		return
	_async_want = want
	var twin := PortraitView.new()
	for prop: StringName in [&"shirt_color", &"trim_color", &"bg_color", &"suit", &"kit_collar", &"kit_pattern", &"kit", &"crest",
			&"cutout", &"layers", &"head_only", &"fight_body", &"gear_color", &"gear_trim", &"stage", &"framing", &"mesh_light", &"athlete_portrait"]:
		twin.set(prop, get(prop))
	twin.size = sz
	twin.set_face(seed_value, eth_, age_, look_.duplicate(true))
	var id := get_instance_id()
	var face: Array = [seed_value, eth_, age_, look_]
	# O número da tarefa vai numa caixa: quem recebe o resultado precisa dele para encerrá-la.
	var task: Array = [-1]
	async_pending += 1
	task[0] = WorkerThreadPool.add_task(func() -> void:
		var out := twin.build_layers()
		PortraitView._async_done.call_deferred(id, want, out, twin, task, face), false, "retrato do editor")
	_async_tasks.append(int(task[0]))


static func _async_done(id: int, want: int, pairs: Array, twin: PortraitView, task: Array, face: Array) -> void:
	# Se `drain_async` já encerrou esta tarefa (o jogo fechando), não encerra de novo.
	var tid := int(task[0])
	if tid >= 0 and _async_tasks.has(tid):
		WorkerThreadPool.wait_for_task_completion(tid)
		_async_tasks.erase(tid)
	async_pending = maxi(0, async_pending - 1)
	cache_store(pairs)
	twin.free()
	var pv := instance_from_id(id) as PortraitView
	if pv != null and is_instance_valid(pv) and pv._async_want == want:
		pv.blank = false
		pv.set_face(int(face[0]), int(face[1]), int(face[2]), face[3])


## Encerra os retratos de `set_face_async` ainda em montagem. Chamado ao fechar o jogo
## (`Portraits._exit_tree`), como `BodyView.drain`: tarefa sem encerrar trava a saída.
static func drain_async() -> void:
	for tid: int in _async_tasks:
		preload("res://scripts/core/back_tasks.gd").settle(tid)
	_async_tasks.clear()


## Retrato da comissão, com terno como padrão para os dirigentes.
func set_person(seed_value: int, eth_: int, age_: int, accent: Color, look_: Dictionary = {}) -> void:
	face_seed = seed_value
	eth = eth_
	age = age_
	look = look_
	# O cargo faz parte do look em memória e da chave do cache, sem alterar a ficha.
	var job := String(look.get("staff_role", ""))
	var health := job in ["fisio", "nutri"]
	suit = not health and job not in ["striking", "wrestling", "jiujitsu", "muaythai", "boxe", "fisico"]
	fight_body = false
	trim_color = accent
	kit = {}
	if not suit:
		shirt_color = Color("#347680") if health else accent
		trim_color = Color("#E4EDF0") if shirt_color.get_luminance() < 0.52 else Color("#192237")
		kit = {"collar":"v" if health else ("zip" if job == "fisico" else "polo"),
			"sleeve":"shoulder_stripe" if health else "stripes", "pattern":"plain"}
	bg_color = accent.darkened(0.6)
	queue_redraw()


func _init() -> void:
	# O recorte FM passa das bordas do quadro (ombros, cabelo alto): o próprio Control corta.
	clip_contents = true


func _invalidate() -> void:
	queue_redraw()


## Enquadramento valendo para este tamanho.
func frame_mode() -> int:
	var fr := framing if framing >= 0 else default_framing
	if fr < 0:
		fr = FRAME_FIGHTER
	return fr


## Quadro retangular sem círculo (recorte FM ou lutador)? As fotos de apresentação (cutout)
## precisam do busto inteiro.
func is_fm() -> bool:
	if cutout:
		return false
	return frame_mode() != FRAME_CLASSIC


func is_fighter_frame() -> bool:
	return not cutout and frame_mode() == FRAME_FIGHTER


# ---------------------------------------------------------------------------
# Desenho
# ---------------------------------------------------------------------------

func _draw() -> void:
	_paint(false)


## Monta as três camadas do retrato sem desenhar nada e devolve [[chave, comandos], ...]. É o que
## o PortraitCache usa: o retrato fica fora da árvore, com `size` já posto, e esta conta roda em
## outra thread (tudo aqui é do próprio objeto; as tabelas compartilhadas têm trava).
func build_layers() -> Array:
	_silent = true
	var out := _paint(true)
	_silent = false
	return out


## Guarda camadas montadas por `build_layers()` (em outra thread) no cache de comandos, para o
## próximo `_draw` de um retrato igual só repetir. Chamar na thread principal.
static func cache_store(pairs: Array) -> void:
	for p: Array in pairs:
		var key: int = p[0]
		if not _cmd_cache.has(key):
			_cmd_cache_order.append(key)
		_cmd_cache[key] = p[1]
	while _cmd_cache_order.size() > CMD_CACHE_MAX:
		_cmd_cache.erase(_cmd_cache_order.pop_front())


static func calibrated_look(data: Dictionary) -> bool:
	return data.has("scan") or data.has("scanb") or data.has("geo") or data.has("fxf")


## Antes da pesagem o atleta fecha a boca e firma o olhar. A expressão
## escolhida continua aparecendo no retrato e no editor de rosto.
func _weigh_in_stance() -> void:
	var focus := clampf(float(_f.brow_in), 0.0, 1.0)
	_f.smile = clampf(float(_f.smile) * 0.29 - 0.147, -0.35, 0.06)
	_f.teeth = 0.0
	_f.mouth_open = 0.0
	_f.smirk = float(_f.smirk) * 0.28
	_f.brow_in = 0.266 + 0.62 * focus
	_f.brow_raise = float(_f.brow_raise) * 0.446 - 0.11
	_f.squint = clampf(float(_f.squint) * 0.46 + 0.114, 0.1, 0.383)
	_f.jaw_clench = maxf(0.44, float(_f.get("jaw_clench", 0.0)))


func _paint(collect: bool) -> Array:
	var out: Array = []
	var s := minf(size.x, size.y)
	if s <= 4.0 or (blank and not collect):
		return out
	var o := Vector2((size.x - s) * 0.5, (size.y - s) * 0.5)
	var c := o + Vector2(s * 0.5, s * 0.5)
	_fm = is_fm()
	_ff = is_fighter_frame()
	_ml = mesh_light == 1 or (mesh_light < 0 and mesh_light_default)
	_rect = Rect2(o, Vector2(s, s))
	if photo != null:
		if not collect:
			_draw_photo(c, s)
		return out
	var studio := bool(look.get("studio_pose", false))
	var drawn := athlete_portrait and not suit and (head_only or studio) and not calibrated_look(look)
	if _drawn_card != drawn:
		_drawn_card = drawn
		_dirty = true
	if _dirty or _f.is_empty():
		_f = FaceGen.features(face_seed, eth, age, look)
		if studio or drawn:
			_f = _f.duplicate()
			_f.gaze = 0.0
			_f.portrait_turn = 0.0
			_f.portrait_pitch = 0.0
			_f.portrait_roll = 0.0
			if _drawn_card and head_only:
				_weigh_in_stance()
			elif _drawn_card:
				# Ensaio de frente, com um pequeno desvio de postura individual.
				# A projeção e a luz recebem a mesma pose, sem tocar no DNA.
				var attitude := int(_f.texture_seed)
				var lateral := float(attitude & 255) / 127.5 - 1.0
				var balance := float((attitude >> 8) & 255) / 127.5 - 1.0
				var lift := float((attitude >> 16) & 255) / 127.5 - 1.0
				_f.portrait_turn = 0.199 * lateral
				_f.portrait_pitch = 0.15 * lift + 0.138 * float(_f.brow_in) - 0.112 * float(_f.smile)
				_f.portrait_roll = 0.293 * balance + 0.131 * float(_f.smirk)
		_dirty = false
	_prepare_decals(s)
	# Três camadas com cache próprio: fundo + cabelo de trás, corpo + roupa, rosto + cabelo.
	# Trocar o uniforme ou a estampa ficar pronta só redesenha a camada do corpo.
	if head_only:
		_fm = false
		_ff = false
	var face_key := hash([face_seed, eth, age, look, size, bg_color, cutout, _fm, _ff, stage, head_only, recovery, athlete_portrait, _drawn_card])
	var k_back := hash(["back", face_key])
	var k_body := hash(["body", face_key, shirt_color, trim_color, suit, kit_collar, kit_pattern, kit, crest, fight_body, gear_color, gear_trim,
		_crest_tex != null, _sponsor_tex != null])
	var k_front := hash(["front", face_key, _ml])
	var ready := false
	for pair: Array in [[k_back, 0], [k_body, 1], [k_front, 2]]:
		if (layers >> int(pair[1])) & 1 == 0:
			continue
		var key: int = pair[0]
		if not collect and _cmd_cache.has(key):
			_replay(_cmd_cache[key])
			continue
		if not ready:
			_place(o, c, s)
			_build_projection()
			ready = true
		_rec = []
		_recording = true
		match int(pair[1]):
			0:
				_layer_back()
			1:
				if head_only:
					_body_setup()
				else:
					_body()
			2:
				_layer_front()
		_recording = false
		if collect:
			out.append([key, _rec])
		else:
			_cmd_cache[key] = _rec
			_cmd_cache_order.append(key)
			if _cmd_cache_order.size() > CMD_CACHE_MAX:
				_cmd_cache.erase(_cmd_cache_order.pop_front())
		_rec = []
	return out


## Posição e escala da cabeça no quadro de lado `s` (canto `o`, centro `c`), conforme o enquadramento.
func _place(o: Vector2, c: Vector2, s: float) -> void:
	if _ff:
		# Lutador: a cabeça do mesmo tamanho para todos (do crânio ao queixo, `FIGHT_HEAD`),
		# com o queixo na mesma altura; trapézio e ombros embaixo.
		var hk := float(_f.get("head_k", 1.0))
		var unit := float(_f["fh"]) * HEAD_SCALE * hk * face_aspect(_f).y * (2.0 + float(_f.get("chin_len", 0.0)))
		# Abre espaço para o pescoço, os ombros e o alto do tórax nas fotos
		# grandes. As miniaturas continuam centradas nos olhos.
		var wide := smoothstep(98.0, 220.0, s) if fight_body and not suit else 0.0
		# Margem para cachos e coques. Nos cortes rentes a foto pode
		# chegar mais perto sem esconder a testa ou cortar o queixo.
		var cut := HairShape.cut_for(_f)
		var crown := maxf(float(cut.get("tp", 0.0)), 0.45 if cut.get("bk", "") in ["bun", "puff", "dread_bun", "afro", "afro_curl"] else 0.0)
		var frame := lerpf(0.59, 0.515, smoothstep(0.07, 0.36, crown))
		if look.get("studio_pose", false) and fight_body and not suit:
			# Pose de estúdio: o mesmo quadro das fotos oficiais guardadas (`RealPhotos.normalize_square`)
			# em qualquer tamanho. Cabeça grande, alto do crânio perto da borda, queixo a três
			# quartos do quadro e só o começo dos ombros nos cantos de baixo.
			var tall := smoothstep(0.07, 0.36, crown)
			# A curva do cabelo avança além do crânio. Conservar a
			# altura do queixo e abrir só o espaço ocupado pelos fios.
			var high := crown * float(_f.get("hair_volume", 1.0))
			var margin := 0.033 * smoothstep(0.014,0.108,high)
			if int(_f.style) == FaceGen.H_BALD or cut.get("tx","") == "dots":
				margin = 0.0
			var sp := s * clampf((lerpf(STUDIO_HEAD, STUDIO_HEAD_TALL, tall)-margin) / maxf(unit, 0.01), 0.8, 2.0)
			var low := float(_f["fh"]) * sp * HEAD_SCALE * hk * face_aspect(_f).y * (1.0 + float(_f.get("chin_len", 0.0)))
			_setup(Vector2(c.x, o.y + s * lerpf(STUDIO_CHIN_Y, STUDIO_CHIN_Y_TALL, tall) - low + sp * 0.085), sp)
			return
		var sf := s * clampf(lerpf(FIGHT_HEAD, frame, wide) / maxf(unit, 0.01), FIGHT_ZOOM_MIN - 0.11 * wide, FIGHT_ZOOM_MAX)
		var below := float(_f["fh"]) * sf * HEAD_SCALE * hk * face_aspect(_f).y * (1.0 + float(_f.get("chin_len", 0.0)))
		_setup(Vector2(c.x, o.y + s * (FIGHT_CHIN_Y - 0.009 * wide) - below + sf * 0.085), sf)
	elif _fm:
		# Busto maior que o quadro, com os olhos na altura dos cutouts do FM; o que passa
		# das bordas é cortado (ombros embaixo, cabelo muito alto em cima).
		# Quanto menor o quadro, mais perto do rosto (nas listas de 48–72 px o busto inteiro
		# deixava nariz e boca com poucos pixels).
		var tight := clampf((96.0 - s) / 40.0, 0.0, 1.0)
		var sv := s * lerpf(FM_ZOOM, FM_ZOOM_SMALL, tight)
		_setup(Vector2(c.x, o.y + s * lerpf(FM_EYE_Y, FM_EYE_Y_SMALL, tight) + sv * 0.105), sv)
	else:
		_setup(c, s)



## Onde a cabeça fica no quadro, em frações do lado (para as sondas compararem com as fotos):
## alto do crânio, linha das pupilas, queixo e largura do rosto nas maçãs.
func head_metrics() -> Dictionary:
	var s := minf(size.x, size.y)
	if s <= 4.0:
		return {}
	var o := Vector2((size.x - s) * 0.5, (size.y - s) * 0.5)
	_f = FaceGen.features(face_seed, eth, age, look)
	if look.get("studio_pose", false):
		_f = _f.duplicate()
		_f.portrait_turn = 0.0
	_fm = is_fm()
	_ff = is_fighter_frame()
	_place(o, o + Vector2(s, s) * 0.5, s)
	_dirty = true
	var chin := _hc.y + _fh * (1.0 + float(_f.get("chin_len", 0.0)))
	return {"topo": snappedf((_hc.y - _fh - o.y) / s, 0.001), "olhos": snappedf((_hc.y + _E * _fh - o.y) / s, 0.001),
		"queixo": snappedf((chin - o.y) / s, 0.001), "rosto": snappedf(2.0 * _fw * float(_f.get("cheek_w", 1.0)) / s, 0.001),
		"cabeca": snappedf(2.0 * _fw / s, 0.001)}

func _layer_back() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_f["texture_seed"])
	if not cutout and not _fm:
		_background()
		_backdrop_depth()
	elif _fm and stage:
		_stage_background()
	_projecting = true
	if not _scan_hair(false):
		_back_hair(rng)
	_projecting = false


const FIBERS := preload("res://assets/anatomy/fibers.png")
const BODY_PLATE := preload("res://assets/anatomy/body.png")


func _layer_front() -> void:
	var f := _f
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f["texture_seed"]) + 7
	var style: int = f["style"]
	var hair: Color = f["hair"]
	if fight_body and not suit and not head_only and _s >= 100.0:
		_neck_light()
	_projecting = true
	_ears()
	# Rosto
	var head := _head_contour(_contour_k())
	if _s >= 50.0 and not head_only:
		_jaw_shadow(head)
	# De perto, o dorso do nariz e os sulcos precisam de amostras menores que a íris.
	# A malha continua radial e entra no mesmo cache; miniaturas mantêm o custo anterior.
	var face := _radial(_hc, head, _rings(20 if _s >= 140.0 else 11), _skin_px)
	# Com a luz por malha a borda chapada do rosto ficava clara por fora da sombra (rosto de máscara)
	# (1.64: com a luz por malha a borda é refeita depois da luz, na cor já iluminada: a borda crua,
	# clara, sobrava como um fio claro em volta do rosto, o contorno da "máscara")
	if not (_ml and _s >= 50.0):
		_rim(face, head.size())
	if _s >= DETAIL_MIN:
		# Pele: manchas, granulado e poros (mais marcados com a idade, menos na pele lisa)
		var ka := 0.141 + 0.043 * float(f["aging"]) - 0.03 * float(f.get("skin_clear", 0.0))
		# 1.64: mais leve (era ka × 0,9 entre 0,05 e 0,15): de perto a pele lia como couro
		_detail(face, _planar_uvs(face[1], "skin_pores", DETAIL_DENS, _detail_off(2)), "skin_pores", clampf(ka * 0.6, 0.04, 0.1))
	_age_lines()
	_marks(rng)
	# Barba (malha com densidade suave), depois os traços por cima
	if int(f["beard"]) != FaceGen.B_NONE:
		_beard_mesh()
	_eyes()
	_brows(rng)
	_nose()
	_mouth()
	var lit_beard := _ml and _s >= 50.0
	if not lit_beard:
		_scan_skin()
	if int(f["beard"]) != FaceGen.B_NONE and not lit_beard:
		_beard_hairs(rng)
	if lit_beard:
		# Luz por malha por cima de pele, olhos, boca e da massa da barba: tudo no mesmo volume
		var fs := FaceShade.paint(self)
		var fcols: PackedColorArray = face[2]
		var lcols := PackedColorArray()
		lcols.resize(fcols.size())
		for i in fcols.size():
			lcols[i] = fs.lit(fcols[i], (face[1][i] - _hc) / _fw)
		var lit_face := [face[0], face[1], lcols]
		if _s >= DETAIL_MIN:
			# 1.28.4: poros e granulado também por cima da luz (embaixo dela a pele saía lisa de
			# plástico nas partes claras do rosto)
			# (1.28.5: fora da barba; por cima dela o granulado cor de pele deixava a barba cinza de poeira)
			# 1.64: na cor da pele já iluminada (com a cor crua, a sombra ganhava pontinhos claros e o
			# rosto virava uma máscara de lixa sobre o pescoço liso)
			var pa := PackedFloat32Array()
			pa.resize(fcols.size())
			for i in fcols.size():
				var q := _uv(face[1][i])
				var zone := 0.68 + 0.42 * _g2(absf(q.x) - 0.43, q.y - 0.17, 0.31, 0.20) + 0.38 * _g2(q.x, q.y - _N, 0.24, 0.24)
				var lid := _g2(absf(q.x) - _X, q.y - _E, _EW * 1.5, 0.09)
				pa[i] = zone * (1.0 - 0.88 * lid) * fcols[i].a * (1.0 - _beard_cover(face[1][i]))
			# (1.64: base 0,045, era 0,08: pele de couro de perto; a idade continua marcando)
			_detail(lit_face, _planar_uvs(face[1], "skin_pores", DETAIL_DENS * 1.3, _detail_off(9)), "skin_pores", 0.069 + 0.046 * float(f["aging"]), pa)
		# Borda antisserrilhada do rosto na cor iluminada (a barba por cima cobre a dela)
		_rim(lit_face, head.size(), 0.6)
		_skin_finish(fs)
		_lower_fill()
		_eyes_finish()
		_nose_finish()
		_mouth_finish()
		# 1.28.1: a luz clareava a sobrancelha escura até um cinza (parecia desenhada a lápis);
		# uma segunda passada leve, com sorteio próprio, devolve a cor do pelo
		var brng := RandomNumberGenerator.new()
		brng.seed = int(_f.ink_seed) + 7177
		_brow_k = (0.302 if bool(f.get("fem", false)) else 0.366) * _brow_seen()
		_brows(brng)
		_brow_k = 1.0
		_scan_skin()
		# Os fios da barba vêm depois da luz: com o brilho da pele por cima, a barba virava uma
		# mancha marrom pontilhada (cara de sujeira) em vez de pelo
		if int(f["beard"]) != FaceGen.B_NONE:
			# Um véu leve da cor da barba por cima da luz: o brilho do queixo e da bochecha clareava a
			# barba escura até virar um bege acinzentado
			if _beard_data.size() >= 3:
				var bc: PackedColorArray = (_beard_data[2] as PackedColorArray).duplicate()
				var veil := 0.23 if int(_beard_p["tx"]) == 0 else 0.68
				if _drawn_card and head_only:
					veil = 0.88
				# 1.53: a luz do rosto só vale dentro do contorno da cabeça; a barba que passa dele
				# (embaixo do queixo, nas laterais) ficava sem luz e o contorno da mandíbula aparecia
				# como um risco atravessando a barba. Perto e fora do contorno o véu cobre quase tudo
				# e os pelos são desenhados de novo por cima.
				var bpts: PackedVector2Array = _beard_data[1]
				var outk := PackedFloat32Array()
				outk.resize(bc.size())
				var full := 0.9 if int(_beard_p["tx"]) != 0 else 0.45
				if _drawn_card and head_only:
					full = 0.94
				for i in bc.size():
					var qb := _uv(bpts[i])
					var o := smoothstep(0.9, 1.02, _th(qb.x, qb.y))
					outk[i] = o
					bc[i] = Color(bc[i], bc[i].a * lerpf(veil, full, o))
				_emit([_beard_data[0], _beard_data[1], bc])
				if _s >= DETAIL_MIN:
					_beard_detail(_beard_p, float(_beard_p["op"]), outk)
			_beard_hairs(rng)
	_small_cues()
	_brow_scar()
	if recovery.x != Recovery.NONE:
		_recovery_marks()
	# Cabelo da frente (3.28: o cabelo escaneado da foto, quando há, no lugar do corte desenhado)
	if _scan_hair(true):
		pass
	elif style != FaceGen.H_BALD:
		_front_hair(rng, hair)
	else:
		_scalp_shine()
	_accessories()
	_projecting = false
	_light_pass()
	if cutout or _fm:
		return
	# Borda
	_r_arc(_c, _R - 1.0, 0.0, TAU, 64, Color(bg_color.lightened(0.25), 0.6), maxf(1.0, _s * 0.012), true)


## Rosto escaneado (3.27, `FaceScan`): a pele tirada da foto do atleta, já no espaço do rosto,
## por cima dos traços desenhados e por baixo da barba e do cabelo. Segue a projeção da cabeça.
func _scan_skin() -> void:
	var tag := String(look.get("scan", ""))
	if tag == "":
		return
	var tex := FaceScan.texture(tag)
	if tex == null:
		return
	var nx := 20
	var ny := 25
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for j in ny + 1:
		var tv := float(j) / ny
		for i in nx + 1:
			var tu := float(i) / nx
			pts.append(_px(lerpf(FaceScan.U0, FaceScan.U1, tu), lerpf(FaceScan.V0, FaceScan.V1, tv)))
			uvs.append(Vector2(tu, tv))
			cols.append(Color.WHITE)
	var idx := PackedInt32Array()
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			idx.append_array(PackedInt32Array([a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1]))
	_r_tex_tri(idx, pts, cols, uvs, tex)


## Cabelo escaneado (3.28, `FaceScan.build_hair`): o cabelo da foto, com transparência fio a fio,
## na janela larga do rosto e seguindo a projeção da cabeça. Abaixo do queixo vai na camada de trás
## (o corpo cobre o que cai atrás dos ombros); em cima, na da frente, por cima do rosto. Falso quando
## o visual não tem cabelo escaneado: aí vale o corte desenhado.
func _scan_hair(front: bool) -> bool:
	var tag := String(look.get("scanh", ""))
	if tag == "":
		return false
	var tex := FaceScan.texture(tag)
	if tex == null:
		return false
	var nx := 24
	var ny := 30
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for j in ny + 1:
		var tv := float(j) / ny
		var v := lerpf(FaceScan.HV0, FaceScan.HV1, tv)
		var low := smoothstep(FaceScan.HAIR_BACK_V.x, FaceScan.HAIR_BACK_V.y, v)
		var alpha := 1.0 - low if front else low
		for i in nx + 1:
			var tu := float(i) / nx
			pts.append(_px(lerpf(FaceScan.HU0, FaceScan.HU1, tu), v))
			uvs.append(Vector2(tu, tv))
			cols.append(Color(1, 1, 1, alpha))
	var idx := PackedInt32Array()
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			idx.append_array(PackedInt32Array([a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1]))
	_r_tex_tri(idx, pts, cols, uvs, tex)
	return true


## Sob a mandíbula, o tendão e a laringe ocupam poucos pontos da malha
## do tronco. Esta faixa fica no pescoço e segue a rotação da cabeça.
func _neck_light() -> void:
	var width := _fw * _neck_half() * 0.859
	var chin := _hc.y + _fh * (1.0 + float(_f.get("chin_len", 0.0)))
	var fem := bool(_f.get("fem", false))
	var strength := (0.66 if fem else 0.94) * (1.0 - 0.8 * float(_f.fat))
	if look.get("studio_pose", false):
		strength *= 0.78 if _drawn_card else 0.65
	var dark := _skin.darkened(0.671)
	var lit := _skin.lightened(0.378)
	for sx: float in [-1.0, 1.0]:
		var inside := PackedVector2Array()
		var outside := PackedVector2Array()
		for j in 13:
			var t := j / 12.0
			var x := _hc.x + width * sx * lerpf(0.89, 0.26, pow(t, 1.4))
			var y := chin + _s * lerpf(-0.081, 0.102, t)
			# A inserção sob a orelha gira com o rosto. A outra ponta
			# permanece presa ao esterno, que acompanha o tronco.
			if _drawn_card:
				x += sin(_turn) * width * 0.42 * (1.0 - t)
				y += _roll * width * sx * (1.0 - t)
			var section := Vector2(width * sx * (0.097 + 0.235 * sin(PI * t)), 0)
			inside.append(Vector2(x, y) - section)
			outside.append(Vector2(x, y) + section)
		_strip(inside, outside, 8, func(_p: Vector2, t: float, w: float) -> Color:
			var k := strength * sin(PI * t) * sin(PI * w) * (1.0 - 0.23 * sx)
			return Color(dark, k * 0.448 * _g(w - 0.27, 0.17)))
		_strip(inside, outside, 8, func(_p: Vector2, t: float, w: float) -> Color:
			var k := strength * sin(PI * t) * sin(PI * w) * (1.0 - 0.32 * sx)
			return Color(lit, k * 0.287 * _g(w - 0.66, 0.19)))
	var throat := Vector2(_hc.x + sin(_turn) * width * 0.19, chin + _s * 0.033)
	_soft_spot(throat, width * 0.24, _s * 0.026, Color(lit, strength * 0.145))
	_soft_spot(throat + Vector2(0.0, _s * 0.019), width * 0.26, _s * 0.014, Color(dark, strength * 0.206))


## Sombra do queixo e da mandíbula no pescoço (a luz vem de cima): sem ela o rosto parecia uma
## máscara colada num pescoço claro e chapado.
func _jaw_shadow(head: PackedVector2Array) -> void:
	# Só a parte do contorno que fica sobre o pescoço (fora dele a sombra sujava o fundo)
	var nh := _neck_half() * _fw * 0.98
	var jaw := PackedVector2Array()
	for p in head:
		if p.y > _hc.y + _fh * 0.3 and absf(p.x - _hc.x) < nh:
			jaw.append(p)
	if jaw.size() < 3:
		return
	var out := PackedVector2Array()
	# Pose de estúdio: com o painel quase de frente e acima, o pescoço fica na sombra do queixo,
	# mais funda e mais comprida (é o que dá volume à cabeça nas fotos oficiais).
	var studio := bool(look.get("studio_pose", false))
	for p in jaw:
		var shift := Vector2(_fw * 0.043, _fh * 0.354) if _drawn_card else Vector2(0, _fh * (0.31 if studio else 0.23))
		out.append(p + shift)
	# Mais forte que antes: com o pescoço claro logo abaixo, a parte de baixo do queixo (que já
	# vira para baixo e fica escura) parecia um traço de contorno desenhado
	var col := _shade(_skin, 0.4).lerp(Color(0.35, 0.12, 0.08), 0.15)
	var k := (0.60 - 0.15 * _soft) * (1.25 if studio else 1.0)
	_strip(jaw, out, 5 if _drawn_card else 3, func(_p: Vector2, t: float, w: float) -> Color:
		return Color(col, k * pow(1.0 - w, 1.6) * pow(sin(PI * clampf(t, 0.0, 1.0)), 0.6)))


## Luz de octógono sobre o recorte inteiro: o refletor de cima acende o alto da cabeça e apaga o
## queixo e o peito, e as luzes de recorte dos corners (vermelho à esquerda, azul à direita)
## desenham a borda da cabeça, do pescoço e dos ombros.
func _light_pass() -> void:
	if _s < 50.0:
		return
	var top := _hc + Vector2(-_fw * 0.25, -_fh * 1.15)
	var light := func(p: Vector2, _t: float, _i: int) -> Color:
		var d := (p - top) / (_s * 0.85)
		var fall := clampf(d.length(), 0.0, 1.4)
		var hot := Color(1.0, 0.94, 0.84, 0.13 * (1.0 - smoothstep(0.0, 0.55, fall)))
		var shade := 0.2 * smoothstep(0.75, 1.35, fall) * (1.0 - 0.45 * _soft)
		if shade > hot.a:
			return Color(0.02, 0.02, 0.05, shade)
		return hot
	var head := _head_contour(_contour_k())
	if cutout or _fm:
		# Sem fundo: a luz vai só sobre o rosto (no círculo inteiro ela tingia o fundo transparente),
		# sumindo antes do contorno da cabeça: com a borda dura, o black power e o cabelo comprido
		# ficavam com um "capacete" mais claro no formato do crânio
		_radial(_hc, head, 4 if _s < 90.0 else 6, func(p: Vector2, t: float, i: int) -> Color:
			var c: Color = light.call(p, t, i)
			return Color(c, c.a * (1.0 - smoothstep(0.5, 0.95, t))))
	else:
		var circle := _ellipse(_c, _R, _R, 24 if _s < 90.0 else 36)
		_radial(_c, circle, 4 if _s < 90.0 else 6, light)


## Pede ao DecalCache o escudo e o patrocínio em textura; só usa quando já foram desenhados.
func _prepare_decals(_s_px: float) -> void:
	# Sem escudo e sem patrocinador estampado: lutador não veste uniforme de clube.
	_crest_tex = null
	_sponsor_tex = null


func _setup(c: Vector2, s: float) -> void:
	var f := _f
	_s = s
	_c = c
	_R = s * 0.5
	# Cabeça um pouco menor e mais alta, para caber pescoço e ombros como numa foto de ficha
	var hk := float(f.get("head_k", 1.0))
	var asp := face_aspect(f)
	_fw = float(f["fw"]) * s * HEAD_SCALE * HEAD_W * hk * asp.x
	_fh = float(f["fh"]) * s * HEAD_SCALE * hk * asp.y
	# Um pouco mais de altura em rostos largos, sem estreitar os já longos.
	if athlete_portrait:
		_fw *= lerpf(1.0, 0.95, smoothstep(0.66, 0.78, _fw / maxf(0.01, _fh)))
	_arch_relief = float(f.get("arch_relief", 0.4))
	_jaw_plane = float(f.get("jaw_plane", 0.0))
	_jaw_load = 0.032 * float(f.get("jaw_clench", 0.0)) - 0.021 * float(f.get("mouth_open", 0.0))
	_orbital_axis = float(f.get("orbital_axis", 0.0))
	_hc = c + Vector2(0, -s * 0.085)
	_det = clampf(s / 140.0, 0.3, 2.0)
	_soft = float(f.get("soft_light", 0.0))
	_light = LIGHT.lerp(Vector3(-0.16, -0.46, 0.87), _soft * 0.75).normalized()
	# 1.53: olhos, nariz e boca nas medidas de gente (Farkas; em meias larguras das maçãs): olho
	# com meia largura de ~0,21 e centro a ~0,45 do meio (o gerado dava olhos 11% maiores nos homens
	# e 20% nas mulheres, quase encostando no nariz), nariz até ~0,4 do caminho da pupila ao queixo
	# (era 0,31: nariz curto e lábio de cima comprido) e com as asas a ~0,25 do meio (era 0,15,
	# nariz de boneco), boca a ~0,39. A variação de cada pessoa continua a do gerador.
	var fem_f := bool(f.get("fem", false))
	_E = float(f["eye_y"])
	_X = float(f["eye_dx"]) * (FaceGen.PUPIL_F if fem_f else FaceGen.PUPIL_M)
	_EW = float(f["eye_w"]) * (FaceGen.EYE_F if fem_f else FaceGen.EYE_M)
	# O espaçamento das órbitas acompanha a largura óssea da face.
	# O efeito cresce nas combinações de olhos largos com rosto fino.
	var breadth := float(f.cheek_w) + 0.025 * float(f.cheekbone)
	var spacing := _X / breadth
	_X = breadth * (0.437 + 0.048 * tanh((spacing - 0.449) / 0.053))
	_EW = breadth * (0.196 + 0.021 * tanh((_EW / breadth - 0.214) / 0.025))
	_N = _E + (float(f["nose_len"]) - _E) * FaceGen.NOSE_SCALE
	_M = float(f["mouth_y"])
	_NW = clampf(float(f["nose_w"]) * FaceGen.ALAR_SCALE + FaceGen.ALAR_BASE, 0.165, 0.325)
	_BW = float(f["bridge_w"]) * 1.12
	# As comissuras ficam para dentro das pupilas na maioria dos rostos.
	_MW = clampf(float(f["mouth_w"]) * FaceGen.MOUTH_SCALE, 0.292, minf(0.48, _X + 0.05))
	if athlete_portrait:
		# Arco dentário e base nasal acompanham a largura do terço médio.
		_MW = clampf(lerpf(_MW, 0.393 * breadth, 0.35), 0.30, _X + 0.04)
		_NW = lerpf(_NW, 0.265 * breadth, 0.23)
		_EW *= 1.014 if look.get("studio_pose", false) else 0.962
	# 3.27: medidas diretas da foto (`look.geo`, FaceScan.fit_geo) por cima dos traços sorteados.
	_geo = look.get("geo", {}) if look.get("geo") is Dictionary else {}
	_geo_v = PackedFloat32Array(_geo.get("hv", []))
	_geo_k = PackedFloat32Array(_geo.get("hk", []))
	if _geo_k.size() != _geo_v.size():
		_geo_v = PackedFloat32Array()
		_geo_k = PackedFloat32Array()
	if not _geo.is_empty():
		_E += clampf(float(_geo.get("e", 0.0)), -0.12, 0.12)
		_X = clampf(_X * clampf(float(_geo.get("x", 1.0)), 0.8, 1.25), 0.3, 0.56)
		_EW = clampf(_EW * clampf(float(_geo.get("ew", 1.0)), 0.75, 1.3), 0.13, 0.3)
		_N = clampf(_N + clampf(float(_geo.get("n", 0.0)), -0.15, 0.15), _E + 0.2, _E + 0.75)
		_M = clampf(_M + clampf(float(_geo.get("m", 0.0)), -0.15, 0.15), _N + 0.1, 0.9)
		_NW = clampf(_NW * clampf(float(_geo.get("nw", 1.0)), 0.7, 1.4), 0.14, 0.4)
		_MW = clampf(_MW * clampf(float(_geo.get("mw", 1.0)), 0.7, 1.4), 0.24, 0.6)
	_skin = exposed_skin(f["skin"])
	# Luminância em que o canal mais claro da pele chega a 0,97 (com as curvas de _shade)
	var lum_max := minf(pow(0.97 / maxf(_skin.r, 0.01), 1.0 / 0.82), minf(0.97 / maxf(_skin.g, 0.01), pow(0.97 / maxf(_skin.b, 0.01), 1.0 / 1.12)))
	_lum_top = maxf(lum_max, 1.05)
	_lum_knee = maxf(0.92, _lum_top - 0.2)
	# Índice fora da tabela (save antigo, catálogo novo) cai no último item em vez de travar o
	# _setup no meio: com o _setup interrompido a pele do rosto saía toda preta.
	_beard_p = FaceGen.beard_parts(f)
	_shadow_p = FaceGen.BEARD_PARTS[FaceGen.B_STUBBLE]
	_hair_style = HairShape.cut_for(f)
	_bcol = (f["beard_col"] as Color).lerp(Color("#E4D6AE"), float(_beard_p.get("bl", 0.0)))
	_half = (_light + Vector3(0, 0, 1)).normalized()
	_shadow_col = Color(0.2, 0.22, 0.28).lerp(_skin.darkened(0.5), 0.5)
	var ag: float = f["aging"]
	var shadow: float = f["shadow"] if int(f["beard"]) != FaceGen.B_STUBBLE else 0.0
	_k = PackedFloat32Array([
		float(f["deep"]) * (1.0 - 0.35 * _soft), float(f["ridge"]), 1.0 if bool(f["aquiline"]) else 0.0, float(f["bridge"]),
		float(f["nose_tip"]), (0.025 + 0.09 * ag + 0.04 * maxf(0.0, float(f["smile"]))) * (1.0 - 0.55 * _soft), float(f["cheekbone"]),
		(0.07 * float(f["cheekbone"]) * (1.0 - float(f["fat"])) + 0.06 * float(f.get("thin", 0.0))) * (1.0 - 0.7 * _soft) * (0.55 if bool(f.get("fem", false)) else 1.0), float(f["lip_l"]), 1.0 if bool(f["chin_cleft"]) else 0.0,
		ag, float(f["rosy"]), shadow, 0.05 + clampf(float(f["skin_i"]) / 9.0, 0.0, 1.0) * 0.1,
		float(f.get("dark_circles", 0.0)), float(f.get("thin", 0.0)), float(f.get("jowl", 0.0)),
		float(f.get("eyebags", 0.0)), float(f.get("temple", 0.0)), clampf(float(f["smile"]) - 0.5, 0.0, 1.0) + float(f.get("squint", 0.0)) * 0.3,
		float(f.get("heavy", 0.0)), float(f.get("skin_clear", 0.0)),
		float(f.get("nose_bulb", 0.0)), float(f.get("nose_pinch", 0.0)), float(f.get("nose_flare", 0.0)),
		float(f.get("bridge_low", 0.0)), float(f.get("nose_bump", 0.0)), float(f.get("philtrum", 0.0)),
		float(f.get("under_line", 0.0)), float(f.get("pout", 0.0)), float(f.get("blush", 0.0)), _soft])
	_ND = float(f.get("nose_dx", 0.0)) + float(f.get("nose_dx_t", 0.0))
	_blotches.clear()
	var br := RandomNumberGenerator.new()
	br.seed = int(f["blotch_seed"])
	for i in 5:
		_blotches.append([br.randf_range(-0.8, 0.8), br.randf_range(-0.8, 0.9), br.randf_range(0.15, 0.35), br.randf_range(-0.035, 0.03)])


func _contour_k() -> int:
	return clampi(int(24 * _det), 10, 30)


func _rings(n: int) -> int:
	return maxi(3, int(round(n * clampf(_det, 0.4, 1.2))))


static var _alpha_cache: Dictionary = {}


## Foto com fundo transparente (recorte de verdade)? Conferido uma vez por textura.
static func _has_alpha(t: Texture2D) -> bool:
	var id := t.get_instance_id()
	if not _alpha_cache.has(id):
		var img := t.get_image()
		_alpha_cache[id] = img != null and img.detect_alpha() != Image.ALPHA_NONE
	return _alpha_cache[id]


func _draw_photo(c: Vector2, s: float) -> void:
	var ts := photo.get_size()
	if _fm:
		# Recorte FM: a foto no quadro, sem círculo (PNG transparente inteiro; foto comum cortada
		# em quadrado a partir do alto)
		if _has_alpha(photo):
			var kf := minf(size.x / ts.x, size.y / ts.y)
			var szf := ts * kf
			draw_texture_rect(photo, Rect2(Vector2((size.x - szf.x) * 0.5, size.y - szf.y), szf), false)
		else:
			var sd := minf(ts.x, ts.y)
			draw_texture_rect_region(photo, Rect2(_rect.position, _rect.size), Rect2(Vector2((ts.x - sd) * 0.5, 0.0), Vector2(sd, sd)))
		return
	if cutout and _has_alpha(photo):
		# Recorte (apresentação, notícias): a imagem inteira, apoiada embaixo, sem o círculo.
		var k := minf(size.x / ts.x, size.y / ts.y)
		var sz := ts * k
		draw_texture_rect(photo, Rect2(Vector2((size.x - sz.x) * 0.5, size.y - sz.y), sz), false)
		return
	var pts := _ellipse(c, s * 0.5, s * 0.5, 48)
	# Fundo do círculo: recortes em PNG transparente ficam sobre a cor do clube.
	draw_colored_polygon(pts, bg_color)
	# Quadrado do tamanho do lado menor, centrado na largura e apoiado no alto (rosto em cima).
	var side := minf(ts.x, ts.y)
	var top := Vector2((ts.x - side) * 0.5, 0.0)
	var uvs := PackedVector2Array()
	for p in pts:
		var rel := (p - c) / s + Vector2(0.5, 0.5) # 0..1
		var px := top + rel * side
		uvs.append(Vector2(px.x / ts.x, px.y / ts.y))
	_fill(pts, Color.WHITE, uvs, photo)
	_r_arc(c, s * 0.5 - 1.0, 0.0, TAU, 48, Color(bg_color.lightened(0.25), 0.6), maxf(1.0, s * 0.012), true)


# ---------------------------------------------------------------------------
# Malhas com cor por vértice
# ---------------------------------------------------------------------------

## Malha radial de `center` até o contorno `boundary` (precisa ser "estrelado" a partir do centro).
## `shader(p, t, i)` recebe o ponto, a fração do raio (0 centro … 1 borda) e o índice no contorno.
func _radial(center: Vector2, boundary: PackedVector2Array, rings: int, shader: Callable) -> Array:
	var n := boundary.size()
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	if n < 3:
		return [idx, pts, cols]
	_mesh_c = center
	_mesh_b = boundary
	pts.append(_cl(center))
	cols.append(shader.call(center, 0.0, 0))
	for r in range(1, rings + 1):
		var t := float(r) / rings
		for i in n:
			var p := center + (boundary[i] - center) * t
			pts.append(_cl(p))
			cols.append(shader.call(p, t, i))
	for i in n:
		idx.append_array([0, 1 + i, 1 + (i + 1) % n])
	for r in range(1, rings):
		var b0 := 1 + (r - 1) * n
		var b1 := 1 + r * n
		for i in n:
			var j := (i + 1) % n
			idx.append_array([b0 + i, b1 + i, b1 + j, b0 + i, b1 + j, b0 + j])
	var m := [idx, pts, cols]
	_emit(m)
	return m


## Faixa entre duas linhas com o mesmo número de pontos; `shader(p, t, w)` recebe a posição ao
## longo da faixa (t) e a fração entre a linha de dentro (w = 0) e a de fora (w = 1).
func _strip(inner: PackedVector2Array, outer: PackedVector2Array, layers: int, shader: Callable, emit: bool = true) -> Array:
	var n := mini(inner.size(), outer.size())
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for l in layers + 1:
		var w := float(l) / layers
		for i in n:
			var p := inner[i].lerp(outer[i], w)
			pts.append(_cl(p))
			cols.append(shader.call(p, float(i) / maxf(1.0, n - 1.0), w))
	for l in layers:
		var b0 := l * n
		var b1 := (l + 1) * n
		for i in n - 1:
			idx.append_array([b0 + i, b1 + i, b1 + i + 1, b0 + i, b1 + i + 1, b0 + i + 1])
	var m := [idx, pts, cols]
	if emit:
		_emit(m)
	return m


func _emit(m: Array) -> void:
	var idx: PackedInt32Array = m[0]
	if idx.is_empty():
		return
	_r_tri(idx, m[1], m[2])


# ---------------------------------------------------------------------------
# Texturas de detalhe (fios, pelos, pele, íris)
# ---------------------------------------------------------------------------

## Abaixo deste tamanho (lado virtual do retrato) as texturas não aparecem: viram a cor média.
const DETAIL_MIN := 64.0
## Escala das texturas: texels por meia largura de rosto (_fw).
const DETAIL_DENS := 256.0
const BEARD_DENS := 320.0

## Texturas de assets/portrait (tools/portrait_textures/gen.py): cinza = tom (média 0,5), alfa =
## cobertura. Repetem sem costura e têm mipmaps: nítidas de perto, sem chuvisco no retrato
## pequeno. Carregadas uma vez.
static var _detail_cache: Dictionary = {}


static var _detail_lock := Mutex.new()


static func _detail_tex(name: String) -> CanvasTexture:
	_detail_lock.lock()
	if not _detail_cache.has(name):
		var path := "res://assets/portrait/%s.png" % name
		var ct: CanvasTexture = null
		if ResourceLoader.exists(path):
			ct = CanvasTexture.new()
			ct.diffuse_texture = load(path)
			ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			ct.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_detail_cache[name] = ct
	var out: CanvasTexture = _detail_cache[name]
	_detail_lock.unlock()
	return out


## Repete a malha `m` ([idx, pts, cols]) com a textura `name` por cima. A cor de cada vértice
## (já iluminada) vai em dobro porque a textura tem tom médio 0,5: na média a peça fica com a cor
## de antes, e os fios clareiam e escurecem em volta dela. A opacidade é a do vértice vezes
## `alpha`; com `alphas`, é a de `alphas` (uma por vértice) vezes `alpha`.
func _detail(m: Array, uvs: PackedVector2Array, name: String, alpha: float = 1.0, alphas: PackedFloat32Array = PackedFloat32Array()) -> void:
	var idx: PackedInt32Array = m[0]
	if idx.is_empty() or _s < DETAIL_MIN:
		return
	var tex := _detail_tex(name)
	if tex == null:
		return
	var cols: PackedColorArray = m[2]
	var tc := PackedColorArray()
	tc.resize(cols.size())
	var own := alphas.size() == cols.size()
	var skin_tex := name.begins_with("skin")
	for i in cols.size():
		var c := cols[i]
		# Cor clara em dobro estoura no branco: no loiro e no platinado os fios viravam papel
		# laminado dourado. Nas cores claras a textura entra mais fraca.
		var clip := 1.0 if skin_tex else 1.0 - 0.6 * smoothstep(0.3, 0.62, maxf(c.r, maxf(c.g, c.b)))
		tc[i] = Color(c.r * 2.0, c.g * 2.0, c.b * 2.0, (alphas[i] if own else c.a) * alpha * clip)
	_r_tex_tri(idx, m[1], tc, uvs, tex)


## UVs planas (no plano do rosto, mesma escala nos dois eixos) para os pontos `pts`.
func _planar_uvs(pts: PackedVector2Array, name: String, dens: float, off: Vector2) -> PackedVector2Array:
	var uvs := PackedVector2Array()
	var tex := _detail_tex(name)
	if tex == null:
		return uvs
	var ts := tex.diffuse_texture.get_size()
	var k := Vector2(dens / (_fw * ts.x), dens / (_fw * ts.y))
	uvs.resize(pts.size())
	for i in pts.size():
		uvs[i] = off + (pts[i] - _hc) * k
	return uvs


## Desloca a textura de cada rosto (os fios não caem no mesmo lugar em todo mundo).
func _detail_off(salt: int) -> Vector2:
	var h := hash([int(_f["hair_seed"]), salt])
	return Vector2(float(h % 1000) / 1000.0, float((h / 1000) % 1000) / 1000.0)


## UVs de uma faixa (`_strip`) para a textura `name`: u segue o comprimento da faixa e v a
## espessura, na mesma escala do começo ao fim (os fios não esticam onde a faixa afina). Na ordem
## dos vértices de `_strip` (camada a camada).
func _strip_uvs(inner: PackedVector2Array, outer: PackedVector2Array, layers: int, name: String, salt: int) -> PackedVector2Array:
	var uvs := PackedVector2Array()
	var tex := _detail_tex(name)
	var n := mini(inner.size(), outer.size())
	if tex == null or n < 2:
		return uvs
	var ts := tex.diffuse_texture.get_size()
	var acc := PackedFloat32Array()
	acc.resize(n)
	acc[0] = 0.0
	for i in range(1, n):
		var a := (inner[i - 1] + outer[i - 1]) * 0.5
		var b := (inner[i] + outer[i]) * 0.5
		acc[i] = acc[i - 1] + a.distance_to(b) / _fw
	var off := _detail_off(salt)
	for l in layers + 1:
		var w := float(l) / layers
		for i in n:
			var th := inner[i].distance_to(outer[i]) / _fw
			uvs.append(off + Vector2(acc[i] * DETAIL_DENS / ts.x, w * th * DETAIL_DENS / ts.y))
	return uvs


## Borda crespa: uma faixa de `inner` a `outer` feita só de fios soltos (textura rala), que
## somem aos poucos para fora. A silhueta de cachos e crespos termina em fios, não em bolinhas.
func _fuzz(inner: PackedVector2Array, outer: PackedVector2Array, color_at: Callable) -> void:
	if _s < DETAIL_MIN:
		return
	var m := _strip(inner, outer, 3, func(p: Vector2, _t: float, w: float) -> Color:
		var c: Color = color_at.call(p)
		return Color(c, c.a * (1.0 - w * w)), false)
	# inteira, a franja virava purpurina cinza (no cabelo escuro, mais fraca ainda)
	var hk := lerpf(0.55, 1.0, clampf((_f["hair"] as Color).get_luminance() * 3.0, 0.0, 1.0))
	_detail(m, _strip_uvs(inner, outer, 3, "hair_fuzz", 7), "hair_fuzz", 0.6 * hk)


## Borda crespa em volta de um contorno fechado (bola de cabelo).
func _fuzz_ring(center: Vector2, outline: PackedVector2Array, inset: float, outset: float, color_at: Callable) -> void:
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for i in outline.size() + 1:
		var p := outline[i % outline.size()]
		inner.append(_cl(center + (p - center) * (1.0 - inset)))
		outer.append(_cl(center + (p - center) * (1.0 + outset)))
	_fuzz(inner, outer, color_at)


## Mantém os pontos dentro do círculo do retrato (recorte barato das malhas).
func _cl(p: Vector2) -> Vector2:
	if _fm:
		return p # o Control corta (clip_contents); prender na borda criava faixas no rodapé
	var d := p - _c
	var r := _R - 0.5
	if d.length_squared() > r * r:
		return _c + d.normalized() * r
	return p


## Ponto dentro do retrato (círculo ou quadro do recorte FM), com folga `margin`.
func _inside(p: Vector2, margin: float = 1.0) -> bool:
	if _fm:
		return _rect.grow(-margin).has_point(p)
	return (p - _c).length() < _R - margin


## Contorno do retrato como polígono, para recortar malhas.
func _clip_poly() -> PackedVector2Array:
	if _fm:
		var r := _rect
		return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var disc := PackedVector2Array()
	for i in 64:
		disc.append(_c + Vector2.from_angle(TAU * i / 64.0) * _R * 0.995)
	return disc


func _aa_outline(poly: PackedVector2Array, col: Color, alpha: float) -> void:
	var pts := PackedVector2Array(poly)
	pts.append(poly[0])
	for i in pts.size():
		pts[i] = _cl(pts[i])
	_r_polyline(pts, Color(col, alpha * 0.55), maxf(0.8, _s * 0.006), true)


## Borda suave numa silhueta aberta: o GLES3 não faz MSAA em 2D, então as bordas das malhas
## contra o fundo ganham uma linha antisserrilhada na própria cor de cada ponto.
func _aa_edge(pts: PackedVector2Array, color_at: Callable, alpha: float = 1.0) -> void:
	if pts.size() < 2:
		return
	var line := PackedVector2Array()
	var cols := PackedColorArray()
	for p in pts:
		# O busto recortado tem ombros fora do círculo do avatar.
		var q := p if cutout else _cl(p)
		line.append(q)
		var c: Color = color_at.call(q)
		cols.append(Color(c, c.a * alpha))
	_r_polyline_colors(line, cols, maxf(1.0, _s * 0.005), true)


static func _g(x: float, sd: float) -> float:
	return exp(-(x * x) / (sd * sd))


static func _g2(x: float, y: float, sx: float, sy: float) -> float:
	return exp(-(x * x) / (sx * sx) - (y * y) / (sy * sy))


func _uv(p: Vector2) -> Vector2:
	return Vector2((p.x - _hc.x) / _fw, (p.y - _hc.y) / _fh)


func _px(u: float, v: float) -> Vector2:
	return _hc + Vector2(u * _fw, v * _fh)


## Ponto do nariz (acompanha o desvio de um nariz torto).
func _pxn(u: float, v: float) -> Vector2:
	return _px(u + _ND * smoothstep(_E - 0.05, _N, v), v)


## A câmera expõe rosto e corpo juntos. A luz conserva a relação entre
## os canais nos tons mais escuros sem elevar a cor das sombras ao branco.
static func exposed_skin(base: Color) -> Color:
	var lum := base.get_luminance()
	if lum >= 0.24:
		return base
	var lift := 1.0 + minf(0.5, (0.24 - lum) * 3.2)
	return Color(minf(1.0, base.r * lift), minf(1.0, base.g * lift), minf(1.0, base.b * lift), base.a)


## Aplica luminância com sombras mais quentes (o vermelho some por último).
static func _shade(base: Color, lum: float) -> Color:
	var l := maxf(lum, 0.0)
	return Color(minf(base.r * pow(l, 0.82), 1.0), minf(base.g * l, 1.0), minf(base.b * pow(l, 1.12), 1.0), base.a)


# ---------------------------------------------------------------------------
# Formato da cabeça
# ---------------------------------------------------------------------------

## Meia largura do rosto (em fw) na altura v (0 = centro da cabeça, 1 = queixo).
func _hw(v: float) -> float:
	var f := _f
	var cw: float = f["cheek_w"]
	var jaw: float = f["jaw"]
	var jv := lerpf(float(f["jaw_v"]), 0.583, 0.19) + 0.035 * _jaw_plane
	var sq: float = float(f["chin_sq"]) + 0.218 * _jaw_plane
	# 1.53: mandíbula estreita demais (heart/diamante + sorteio) virava rosto de lâmpada; os extremos
	# chegam mais perto da média de gente, sem trocar a ordem (quem tinha a mais larga continua)
	jaw = lerpf(jaw, 0.76, 0.2) if bool(f.get("fem", false)) else lerpf(jaw, 0.86, 0.3)
	# A posição do ângulo mandibular também altera a largura do ramo.
	jaw *= 0.953 + 0.049 * _jaw_plane
	var w: float
	if v <= jv:
		# Começa a afinar já abaixo das maçãs, sem a lateral reta de "caixa". Mandíbula de quina
		# (`jaw_box`, 1.27): a lateral desce mais reta e só fecha perto do ângulo.
		var box := float(f.get("jaw_box", 0.0))
		# 1.53: da maçã ao ângulo da mandíbula numa linha que afina aos poucos e chega ao ângulo
		# ainda descendo (o smoothstep fechava rápido no meio da bochecha e o rosto virava uma
		# lâmpada: maçã estufada e mandíbula estreita)
		var v0 := lerpf(-0.08, 0.1, box)
		var tj := clampf((v - v0) / maxf(0.1, jv - v0), 0.0, 1.0)
		w = lerpf(cw, jaw, tj * tj * (1.7 - 0.7 * tj))
	else:
		# Da mandíbula ao queixo em linha quase reta, com a ponta arredondada: o queixo tem
		# largura própria (mais largo no queixo quadrado) em vez de um "U" cheio
		var q := clampf((v - jv) / (1.0 - jv), 0.0, 1.0)
		# Homem: queixo um pouco mais largo (o mínimo de antes dava queixos em "V" bem pontudos)
		# (1.28.1: homem com queixo mais largo; a ponta fina era a cara de "boneco" mais comum)
		# (1.53: queixo um pouco mais largo nos dois: com o rosto mais estreito o "V" voltava)
		var chin := jaw * lerpf(0.58 if bool(f.get("fem", false)) else 0.67, 0.76, clampf((sq - 1.25) / 1.6, 0.0, 1.0))
		chin *= lerpf(1.0, float(f.get("chin_width", 1.0)), 0.28)
		var e := (1.65 if bool(f.get("fem", false)) else 1.81) + 0.25 * clampf(sq, 1.20, 2.8)
		# A curva sai do ângulo da mandíbula já inclinada e achata
		# perto da base óssea do queixo.
		var chin_t := q * (1.14 - 0.14 * q)
		w = lerpf(jaw, chin, chin_t) * pow(maxf(0.0, 1.0 - pow(q, e)), 1.0 / e)
	# Arredonda a mudança de direção entre o masseter e o queixo.
	# Mantém a diferença entre mandíbulas sem o canto vivo na altura do lábio.
	var oval: float = lerpf(0.136, 0.91, clampf(float(f.get("jaw_soft", 0.0)) - 0.14 * _jaw_plane, 0.0, 1.0))
	if oval > 0.0 and v > 0.0:
		# Rosto oval (mulheres): a lateral desce numa curva só até o queixo, sem a quina da mandíbula
		# Expoente maior que a elipse (1.27): a elipse pura fechava num "V" logo abaixo da boca
		var on := 2.04 + 0.34 * clampf(sq - 1.2, 0.0, 1.0)
		var ov := cw * pow(maxf(0.0, 1.0 - pow(minf(v, 1.0), on)), 1.0 / on)
		w = lerpf(w, ov, oval * smoothstep(0.0, 0.25, v))
	# A maçã alta fecha mais cedo, com transição contínua para a têmpora.
	w += (0.013 + 0.033 * _arch_relief) * float(f["cheekbone"]) * _g(v - 0.141 + 0.038 * _arch_relief, 0.185)
	w *= 1.0 + (float(f["fat"]) * 0.08 + 0.012 - 0.029 * _arch_relief) * _g(v - 0.39, 0.226)
	# Gordo: bochecha e mandíbula cheias; fino: afunda logo abaixo das maçãs
	w *= 1.0 + float(f.get("heavy", 0.0)) * 0.088 * _g(v - 0.62, 0.23)
	w *= 1.0 - float(f.get("thin", 0.0)) * 0.062 * _g(v - 0.42, 0.21)
	# Buldogue: a pele desce e alarga a linha da mandíbula perto do queixo
	w *= 1.0 + float(f.get("jowl", 0.0)) * 0.071 * _g(v - 0.72, 0.136)
	# A inserção do masseter ganha largura e o queixo fecha abaixo das comissuras.
	var fem := bool(f.get("fem", false))
	# A faixa logo abaixo do zigoma fica entre o músculo da
	# mastigação e a almofada bucal. O volume do músculo alarga o
	# ângulo da mandíbula, sem alterar o diâmetro do crânio.
	var masseter := clampf(float(f.get("masseter", 0.8)), 0.42, 1.42)
	var hollow := clampf(1.12 - float(f.get("buccal", 1.0)), 0.0, 0.64)
	var angle := (-0.009 if fem else 0.044) + _jaw_load + 0.026 * _jaw_plane + 0.133 * (masseter - 0.777)
	var breadth := float(f.get("maxilla_span", 1.0)) - 1.0
	w *= 1.0 + 0.208 * breadth * _g(v - 0.189, 0.232)
	w *= 1.0 - (0.021 * _arch_relief + 0.029 * hollow) * _g(v - 0.334, 0.171)
	if athlete_portrait:
		# O arco zigomático projeta-se acima do sulco bucal. O masseter
		# alarga o ângulo mais baixo, deixando o queixo com contorno próprio.
		w *= 1.0 + 0.029 * _arch_relief * _g(v - 0.125, 0.112)
		w *= 1.0 - (0.023 + 0.041 * hollow) * _g(v - 0.361, 0.146)
		w *= 1.0 + (0.018 if fem else 0.035) * masseter * _g(v - 0.579, 0.155)
		w *= 1.0 - 0.019 * _g(v - 0.799, 0.13)
	# O ramo mandibular fecha progressivamente até o mento. O tecido
	# sobre o ângulo suaviza a transição, sobretudo nos rostos ovais.
	w *= 1.0 + angle * _g(v - 0.54, 0.223) - (0.04 if fem else 0.023) * smoothstep(0.54, 0.81, v) + 0.09 * smoothstep(0.84, 0.99, v)
	w *= lerpf(1.0, float(f.get("chin_width", 1.0)), 0.46 * smoothstep(0.56, 0.9, v))
	w *= lerpf(1.0, float(f.get("chin_span", 1.0)), 0.413 * smoothstep(0.59, 0.946, v))
	# 1.60: a parte de baixo do rosto não passa das maçãs (mandíbula larga + rosto pesado somavam e
	# a cabeça virava um bloco mais largo embaixo do que em cima). O excesso entra só em parte, para
	# o rosto cheio continuar cheio e a ordem entre as pessoas não mudar.
	if v > 0.1:
		var lim := (cw + 0.03 * float(f["cheekbone"])) * lerpf(1.0, 0.856 if not fem else 0.8, smoothstep(0.1, 0.62, v))
		if w > lim:
			w = lim + (w - lim) * 0.35
	return w * _geo_width(v)


## Multiplicador da meia largura na altura `v` pelas medidas da foto (1 sem elas).
func _geo_width(v: float) -> float:
	var n := _geo_v.size()
	if n == 0:
		return 1.0
	if v <= _geo_v[0]:
		return _geo_k[0]
	for i in range(1, n):
		if v <= _geo_v[i]:
			return lerpf(_geo_k[i - 1], _geo_k[i], (v - _geo_v[i - 1]) / maxf(1e-4, _geo_v[i] - _geo_v[i - 1]))
	return _geo_k[n - 1]


## Queixo mais comprido (proeminente) ou mais curto (recuado): desloca só a ponta do rosto.
func _chin_v(v: float) -> float:
	return v + float(_f.get("chin_len", 0.0)) * smoothstep(0.7, 1.0, v)


## Expoente do crânio visto de frente: um pouco "quadrado" (superelipse), largo nas têmporas e
## arredondado no alto — uma elipse pura deixa a cabeça careca em forma de cone.
const SKULL_N := 2.35


## Meia largura do crânio (em fw) na altura `up` (0 = meio da cabeça, 1 = topo): a testa só
## estreita perto do alto, como num crânio real.
func _skull_rx(up: float) -> float:
	var cranial := lerpf(float(_f["cheek_w"]), float(_f["forehead"]), 0.38)
	var width := lerpf(float(_f["cheek_w"]), cranial, pow(clampf(up, 0.0, 1.0), 1.6))
	return width * lerpf(1.0, float(_f.get("temple_width", 1.0)), _g(up - 0.48, 0.28)) * lerpf(_geo_width(-up), 1.0, smoothstep(0.25, 0.7, up))


## Ponto do alto da cabeça no ângulo `a` (de -PI a 0), em unidades do rosto.
func _skull_pt(a: float, grow_x: float = 0.0, grow_y: float = 0.0) -> Vector2:
	var e := 2.0 / SKULL_N
	var cx := signf(cos(a)) * pow(absf(cos(a)), e)
	var sy := signf(sin(a)) * pow(absf(sin(a)), e)
	return Vector2(cx * (_skull_rx(-sy) + grow_x), sy * (1.02 + grow_y))


## Contorno da cabeça (sentido horário a partir do alto).
func _head_contour(k: int) -> PackedVector2Array:
	var right := PackedVector2Array()
	for i in k:
		var a := -PI * 0.5 + PI * 0.5 * float(i) / k
		right.append(_skull_pt(a))
	for i in k + 1:
		var q := float(i) / k
		var v := sin(q * PI * 0.5)
		right.append(Vector2(_hw(v), _chin_v(v)))
	var pts := PackedVector2Array()
	for p in right:
		pts.append(_px(p.x, p.y))
	for i in range(right.size() - 2, 0, -1):
		pts.append(_px(-right[i].x, right[i].y))
	return pts


## "Distância" normalizada até o contorno do rosto: < 1 dentro, 1 na borda, > 1 fora.
func _th(u: float, v: float) -> float:
	if v >= 0.0:
		# Perto do queixo a largura tende a zero; um piso evita uma "agulha" de barba no pescoço
		var hw := maxf(_hw(minf(v, 1.0)), maxf(0.001, 0.32 * smoothstep(0.8, 1.0, v)))
		return maxf(absf(u) / hw, v / (1.0 + float(_f.get("chin_len", 0.0)) * smoothstep(0.7, 1.0, v)))
	var rx := _skull_rx(-v / 1.02)
	return pow(pow(absf(u / rx), SKULL_N) + pow(absf(v / 1.02), SKULL_N), 1.0 / SKULL_N)


# ---------------------------------------------------------------------------
# Pele
# ---------------------------------------------------------------------------

func _skin_px(p: Vector2, t: float, i: int) -> Color:
	var u := (p.x - _hc.x) / _fw
	var v := (p.y - _hc.y) / _fh
	if _ml and _s >= 50.0:
		return _skin_flat(u, v)
	var au := absf(u)
	# Normal de uma "cúpula" com o formato do rosto
	var dx := 0.0
	var dy := 0.0
	if t > 0.0 and i < _mesh_b.size():
		var d := (_mesh_b[i] - _mesh_c).normalized()
		dx = d.x
		dy = d.y
	var tilt := pow(t, 1.8 + 1.3 * _soft)
	var nx := dx * tilt
	var ny := dy * tilt
	var nz := sqrt(maxf(0.0, 1.0 - tilt * tilt))
	# O nariz participa da luz da pele. Antes só havia manchas pintadas sobre a
	# cúpula da cabeça, deixando o dorso plano mesmo quando a ponte era alta.
	var nu := u - _ND * smoothstep(_E - 0.05, _N, v)
	var bridge_mask := smoothstep(_E - 0.06, _E + 0.1, v) * (1.0 - smoothstep(_N - 0.1, _N + 0.02, v))
	var bridge_x := nu / (_BW * 1.45)
	var tip_x := nu / (_NW * 0.65 * float(_f.get("nose_tip_width", 1.0)))
	var tip_y := (v - (_N - 0.055)) / 0.07
	var tip_shape := exp(-tip_x * tip_x - tip_y * tip_y)
	var tip_projection := float(_f.get("nose_tip_projection", 1.0))
	nx += 0.9 * _k[3] * bridge_x * exp(-bridge_x * bridge_x) * bridge_mask + 0.55 * tip_x * tip_shape * tip_projection
	ny += 0.45 * tip_y * tip_shape * tip_projection
	nx -= float(_f.get("nose_tip_split", 0.0)) * 0.18 * tip_x * exp(-tip_x * tip_x * 8.0 - tip_y * tip_y)
	# Órbitas côncavas, maçãs convexas e volume do queixo sob a mesma luz.
	# A simetria usa as medidas de cada pessoa, sem trocar o formato salvo.
	var orbit_x := (au - _X) / 0.25
	var orbit_y := (v - (_E + 0.015)) / 0.12
	var orbit := exp(-orbit_x * orbit_x - orbit_y * orbit_y) * _k[0]
	nx -= signf(u) * 0.22 * orbit_x * orbit
	ny -= 0.3 * orbit_y * orbit
	var cheek_x := (au - 0.5) / 0.32
	var cheek_y := (v - 0.16) / 0.25
	var cheek := exp(-cheek_x * cheek_x - cheek_y * cheek_y) * _k[6]
	nx += signf(u) * 0.3 * cheek_x * cheek
	ny += 0.32 * cheek_y * cheek
	var chin_x := u / 0.3
	var chin_y := (v - 0.82) / 0.16
	var chin := exp(-chin_x * chin_x - chin_y * chin_y)
	nx += 0.16 * chin_x * chin
	ny += 0.22 * chin_y * chin
	var normal := Vector3(nx, ny, nz).normalized()
	nx = normal.x
	ny = normal.y
	nz = normal.z
	# Luz "enrolada": a pele espalha a luz por dentro, então a passagem para a sombra é gradual
	var diff := clampf((nx * _light.x + ny * _light.y + nz * _light.z + 0.3) / 1.3, 0.0, 1.0)
	# Luz principal suave e um rebatedor na frente: a sombra fica macia, sem "meia cara escura"
	var lum := AMBIENT + KEY * diff
	# Oclusão onde a cabeça vira para longe da câmera e luz de rebote no lado da sombra, que separa
	# o rosto do fundo como numa foto
	lum -= 0.06 * smoothstep(0.78, 1.0, t)
	lum += 0.07 * smoothstep(0.86, 1.0, t) * maxf(0.0, dx) * (1.0 - smoothstep(0.3, 0.9, -dy))
	var E := _E
	var X := _X
	var N := _N
	var M := _M
	var BW := _BW
	var NW := _NW
	var MW := _MW
	var k := _k
	var a := 0.0
	var b := 0.0
	# Órbitas e arco superciliar
	var ey := v - E + 0.01
	a = (u - X) / 0.27
	b = (u + X) / 0.27
	var ey2 := ey * ey / 0.0121
	var oh := OVERHEAD * (1.0 - 0.3 * k[31])
	lum -= 0.13 * oh * k[0] * (exp(-a * a - ey2) + exp(-b * b - ey2))
	a = (au - 0.2) / 0.08
	b = (v - E) / 0.08
	lum -= 0.05 * exp(-a * a - b * b)
	b = (v - E + 0.19) / 0.05
	var bb := b * b
	a = (u + X * 0.95) / 0.26
	var a2 := (u - X * 0.95) / 0.26
	lum += 0.07 * k[1] * (exp(-a * a - bb) * 1.2 + exp(-a2 * a2 - bb) * 0.6)
	# Testa e têmporas
	a = (u + 0.2) / 0.38
	b = (v + 0.55) / 0.2
	var fore := exp(-a * a - b * b)
	lum += 0.1 * fore
	a = (au - 0.92) / 0.14
	b = (v + 0.28) / 0.22
	lum -= 0.05 * exp(-a * a - b * b)
	# Nariz: dorso claro, lateral direita na sombra, ponta, asas e sombra embaixo
	var un := u - _ND * smoothstep(E - 0.05, N, v)
	var wv := smoothstep(E - 0.06, E + 0.1, v) * (1.0 - smoothstep(N - 0.1, N - 0.01, v))
	var ridge_hl := 0.0
	if wv > 0.0:
		a = (un + 0.03) / BW
		ridge_hl = exp(-a * a) * wv
		var hump := 0.0
		if k[2] > 0.0:
			b = (v - (E + N) * 0.5) / 0.06
			hump = (0.05 + 0.07 * k[26]) * exp(-b * b)
		# Ponte baixa: o dorso só ganha luz da metade do nariz para baixo
		var low := 1.0 - k[25] * (1.0 - smoothstep(E + 0.04, E + 0.22, v))
		lum += (0.06 * k[3] * low + hump) * ridge_hl
		if k[26] > 0.0:
			# Calombo: sombra logo abaixo do ressalto
			a = (un - BW * 0.4) / (BW * 1.4)
			b = (v - ((E + N) * 0.5 + 0.075)) / 0.035
			lum -= 0.06 * k[26] * exp(-a * a - b * b) * wv
		a = (un - BW * 1.7) / (BW * 0.9)
		lum -= 0.12 * k[3] * exp(-a * a) * wv
		a = (un + BW * 1.9) / (BW * 0.9)
		lum -= 0.05 * k[3] * exp(-a * a) * wv
	if v > N - 0.25 and v < N + 0.12:
		a = (un + 0.02) / (NW * 0.45 * k[4] * (1.0 - 0.35 * k[23]))
		b = (v - (N - 0.07)) / 0.05
		lum += 0.09 * exp(-a * a - b * b)
		if k[22] > 0.0:
			# Ponta bulbosa: bola de luz maior e sombra em volta, embaixo à direita
			a = (un + 0.02) / (NW * 0.62)
			b = (v - (N - 0.06)) / 0.075
			lum += 0.06 * k[22] * exp(-a * a - b * b)
			lum -= 0.07 * k[22] * _g2(un - NW * 0.32, v - (N + 0.004), NW * 0.36, 0.026)
		b = (v - (N - 0.035)) / 0.055
		bb = b * b
		var wing := NW * (0.85 + 0.18 * k[24])
		a = (un - wing) / (NW * 0.3)
		a2 = (un + wing) / (NW * 0.3)
		lum -= 0.14 * (1.0 + 0.6 * k[23]) * (exp(-a * a - bb) + exp(-a2 * a2 - bb) * 0.6)
		a = (un - 0.02) / (NW * 0.8)
		b = (v - (N + 0.035)) / 0.034
		lum -= 0.2 * oh * exp(-a * a - b * b)
	# Sulco nasolabial (mais marcado com a idade e o sorriso)
	if v > N - 0.1 and v < M + 0.15:
		var nl_d := _seg_dist(Vector2(au, v), Vector2(NW * 1.25, N - 0.02), Vector2(MW * 1.12, M + 0.04)) / 0.045
		lum -= k[5] * (1.0 if u > 0.0 else 0.55) * exp(-nl_d * nl_d)
	# Maçãs do rosto e bochechas
	b = (v - 0.1) / 0.1
	a = (u + 0.5) / 0.25
	a2 = (u - 0.5) / 0.25
	lum += k[6] * (0.07 * exp(-a * a - b * b) + 0.03 * exp(-a2 * a2 - b * b))
	a = (au - 0.64) / 0.17
	b = (v - 0.4) / 0.13
	lum -= k[7] * exp(-a * a - b * b)
	# Boca e queixo
	if v > M - 0.15:
		a = u / (MW * 0.55)
		b = (v - (M + k[8] * 2.0 + 0.06)) / 0.035
		lum -= 0.11 * (1.0 + 0.7 * k[29]) * exp(-a * a - b * b)
		a = (au - MW * 1.05) / 0.05
		b = (v - M) / 0.04
		lum -= 0.08 * exp(-a * a - b * b)
		a = (u + 0.06) / 0.2
		b = (v - 0.86) / 0.07
		lum += 0.07 * exp(-a * a - b * b)
		if k[9] > 0.0:
			a = u / 0.025
			b = (v - 0.9) / 0.06
			lum -= 0.08 * exp(-a * a - b * b)
	a = (u + 0.04) / 0.04
	b = (v - (N + M) * 0.5) / 0.05
	lum += 0.03 * exp(-a * a - b * b)
	if k[27] > 0.0 and v > N and v < M:
		# Filtro marcado: duas colunas claras e o sulco no meio, entre o nariz e o lábio
		var wv2 := _g(v - (N + M) * 0.5, 0.045)
		lum += 0.05 * k[27] * (_g(u - 0.055, 0.02) + _g(u + 0.055, 0.02) * 0.6) * wv2
		lum -= 0.04 * k[27] * _g(u + 0.005, 0.022) * wv2
	if k[28] > 0.0:
		# Olheira funda: o sulco sob a pálpebra e a luz no alto da maçã logo abaixo
		lum -= 0.08 * k[28] * _g2(au - X * 0.78, v - (E + 0.16), 0.13, 0.02)
		lum += 0.035 * k[28] * _g2(au - X * 0.85, v - (E + 0.22), 0.14, 0.03)
	# Olheiras e flacidez com a idade
	if k[10] > 0.0:
		a = (au - X) / 0.18
		b = (v - (E + 0.13)) / 0.035
		lum -= 0.07 * k[10] * exp(-a * a - b * b)
		a = (au - MW * 1.3) / 0.12
		b = (v - 0.8) / 0.1
		lum -= 0.05 * k[10] * exp(-a * a - b * b)
	if k[14] > 0.05:
		a = (au - X * 0.9) / 0.2
		b = (v - (E + 0.11)) / 0.045
		lum -= 0.09 * k[14] * exp(-a * a - b * b)
	# Rosto fino: maçãs saltadas e bochecha funda
	if k[15] > 0.01:
		lum -= 0.12 * k[15] * _g2(au - 0.6, v - 0.43, 0.13, 0.13)
		lum += 0.07 * k[15] * _g2(au - 0.58, v - 0.12, 0.16, 0.06)
		lum -= 0.05 * k[15] * _g2(au - 0.88, v + 0.28, 0.1, 0.14)
	# Idade: papada lateral, bolsas sob os olhos e têmporas fundas
	if k[16] > 0.01:
		lum -= 0.1 * k[16] * _g2(au - MW * 1.55, v - 0.84, 0.09, 0.07)
		lum += 0.03 * k[16] * _g2(au - MW * 1.8, v - 0.72, 0.1, 0.06)
	if k[17] > 0.01:
		lum -= 0.07 * k[17] * _g2(au - X, v - (E + 0.17), 0.12, 0.022)
		lum += 0.04 * k[17] * _g2(au - X, v - (E + 0.12), 0.12, 0.03)
	if k[18] > 0.01:
		lum -= 0.06 * k[18] * _g2(au - 0.86, v + 0.3, 0.1, 0.15)
	# Sorriso: as maçãs sobem e ganham luz
	if k[19] > 0.01:
		lum += 0.06 * k[19] * _g2(au - 0.45, v - 0.2, 0.14, 0.08)
		lum -= 0.03 * k[19] * _g2(au - 0.45, v - 0.32, 0.14, 0.04)
	# Gordo: bochechas cheias e dobra do queixo duplo
	if k[20] > 0.01:
		lum += 0.05 * k[20] * _g2(au - 0.55, v - 0.45, 0.2, 0.15)
		lum -= 0.1 * k[20] * _g2(u, v - 1.0, 0.36, 0.04)
		lum -= 0.05 * k[20] * _g2(au - 0.8, v - 0.75, 0.12, 0.15)
	# Manchas de tom (pele não é uniforme); pele bonita é mais uniforme
	for bl: Array in _blotches:
		a = (u - float(bl[0])) / float(bl[2])
		b = (v - float(bl[1])) / float(bl[2])
		lum += float(bl[3]) * exp(-a * a - b * b) * (1.0 - k[21] * 0.7)
	# Pele muito clara não estoura no branco: a luz forte entra num "ombro" suave, como numa foto
	if lum > _lum_knee:
		var room := _lum_top - _lum_knee
		lum = _lum_knee + room * (1.0 - exp(-(lum - _lum_knee) / room))
	var col := _shade(_skin, lum)
	# Pele translúcida: na passagem da luz para a sombra o tom esquenta um pouco (sangue sob a pele)
	var term := 4.0 * diff * (1.0 - diff)
	col = col.lerp(Color(0.78, 0.36, 0.28), 0.07 * term)
	# Rubor nas bochechas, nariz e queixo
	a = (au - 0.52) / 0.22
	b = (v - 0.25) / 0.13
	var blush := 0.55 * exp(-a * a - b * b)
	a = u / NW
	b = (v - (N - 0.05)) / 0.06
	blush += 0.35 * exp(-a * a - b * b)
	a = u / 0.2
	b = (v - 0.9) / 0.08
	blush += 0.2 * exp(-a * a - b * b)
	# 1.28.1: rubor mais contido (ficava com cara de blush nos homens de pele clara)
	col = col.lerp(Color(0.8, 0.36, 0.32), clampf(blush * k[11] * (0.15 if bool(_f.get("fem", false)) else 0.1), 0.0, 0.2))
	if k[30] > 0.0:
		# Blush de maquiagem: na maçã do rosto, subindo na diagonal para a têmpora
		a = ((au - 0.57) * 0.83 - (v - 0.2) * 0.55) / 0.21
		b = ((au - 0.57) * 0.55 + (v - 0.2) * 0.83) / 0.09
		col = col.lerp(Color(0.93, 0.4, 0.42), clampf(0.3 * k[30] * exp(-a * a - b * b), 0.0, 0.32))
	# Sombra da barba feita (zona da barba, bem suave)
	if k[12] > 0.02 and v > N - 0.05:
		# A linha desce na frente da bochecha e sobe para a costeleta; a passagem é larga (a faixa
		# estreita marcava um degrau na altura do nariz, com a testa parecendo mais branca)
		var line := lerpf(N + 0.02, (N + M) * 0.5 + 0.04, smoothstep(MW * 0.8, MW * 1.5, au)) - 0.3 * smoothstep(0.6, 1.0, au)
		var dens := smoothstep(line - 0.12, line + 0.14, v)
		a = u / MW
		b = (v - M) / (k[8] * 2.2 + 0.03)
		dens *= smoothstep(0.8, 1.1, sqrt(a * a + b * b))
		col = col.lerp(_shadow_col, dens * k[12] * 0.24)
	# Brilho especular (mais visível em pele escura)
	var hx := _half.x
	var hy := _half.y
	var hz := _half.z
	var spec := pow(maxf(0.0, nx * hx + ny * hy + nz * hz), 26.0)
	a = (u + 0.5) / 0.2
	b = (v - 0.08) / 0.1
	spec *= k[13] * SHEEN * (0.6 + 0.8 * (fore * 0.9 + ridge_hl + exp(-a * a - b * b)))
	col = Color(minf(col.r + spec, 1.0), minf(col.g + spec * 0.97, 1.0), minf(col.b + spec * 0.93, 1.0))
	# Recorte dos corners na borda do rosto (só nas laterais, sumindo no queixo e na testa)
	if t > 0.72 and absf(dx) > 0.3:
		var ra := 0.42 * smoothstep(0.72, 1.0, t) * smoothstep(0.3, 0.85, absf(dx)) * (1.0 - smoothstep(0.45, 0.95, v)) * smoothstep(-0.95, -0.5, v)
		col = _rim_add(col, dx, ra)
	return col


## Pele sem luz (só o tom, as manchas, o rubor e a sombra da barba): com a luz por malha
## (FaceShade) a forma do rosto vem toda da camada de luz por cima.
func _skin_flat(u: float, v: float) -> Color:
	var au := absf(u)
	var k := _k
	var a := 0.0
	var b := 0.0
	var lum := FaceShade.BASE
	# Altas luzes mantêm a cor no rosto mais claro. O lábio e a órbita
	# refletem menos luz que a testa, mesmo com o refletor de frente.
	lum -= 0.073 * smoothstep(0.65, 0.89, _skin.get_luminance())
	lum -= (0.081 + 0.061 * k[0]) * _g2(au - _X, v - (_E - 0.055), 0.30, 0.112)
	lum -= 0.033 * _g2(au - 0.58, v - 0.439, 0.23, 0.184)
	# Pigmento, não volume: olheiras escuras e o tom que muda com a idade embaixo dos olhos
	if k[14] > 0.05:
		lum -= 0.08 * k[14] * _g2(au - _X * 0.9, v - (_E + 0.11), 0.2, 0.045)
	if k[10] > 0.0:
		lum -= 0.04 * k[10] * _g2(au - _X, v - (_E + 0.13), 0.18, 0.035)
	for bl: Array in _blotches:
		a = (u - float(bl[0])) / float(bl[2])
		b = (v - float(bl[1])) / float(bl[2])
		lum += float(bl[3]) * exp(-a * a - b * b) * (1.0 - k[21] * 0.7)
	if lum > _lum_knee:
		var room := _lum_top - _lum_knee
		lum = _lum_knee + room * (1.0 - exp(-(lum - _lum_knee) / room))
	# Pele de verdade (1.27): manchas médias de tom (a pele não é lisa como plástico), mais
	# fortes com a idade e mais leves em quem tem pele limpa
	var sd := float(int(_f["blotch_seed"]) % 997)
	var mott := _vnoise(u * 7.0 + sd * 0.31, v * 7.0 - sd * 0.17) - 0.5
	mott += 0.6 * (_vnoise(u * 17.0 - sd * 0.7, v * 17.0 + sd * 0.4) - 0.5)
	# A pigmentação muda por pequenos grupos, com menos contraste
	# sob o olho e perto dos lábios. Escala maior que a dos poros.
	var blush_mask := _g2(au - 0.504, v - _E - 0.21, 0.359, 0.171)
	var pigmentation := _vnoise(11.7 * u + sd, 8.9 * v + sd * 0.52) - 0.5
	mott += pigmentation * (0.31 + 0.57 * blush_mask)
	lum += mott * (0.053 + 0.035 * k[10]) * (1.0 - 0.41 * k[21])
	var col := _shade(_skin, lum)
	var dark := clampf(float(_f["skin_i"]) / 9.0, 0.0, 1.0)
	# Zonas de cor do rosto: testa mais amarelada, meio do rosto (maçãs, nariz e orelhas) mais
	# vermelho, em volta dos olhos um pouco mais escuro e frio, e a boca mais escura na pele negra
	a = (u + 0.05) / 0.55
	b = (v + 0.5) / 0.25
	col = col.lerp(Color(col.r * 1.02, col.g * 1.0, col.b * 0.9), 0.5 * exp(-a * a - b * b))
	a = (au - 0.42) / 0.3
	b = (v - 0.12) / 0.2
	col = col.lerp(Color(col.r * 1.03, col.g * 0.95, col.b * 0.92), (0.32 - 0.18 * dark) * exp(-a * a - b * b))
	a = (au - _X) / 0.22
	b = (v - (_E + 0.06)) / 0.1
	col = col.lerp(Color(col.r * 0.9, col.g * 0.88, col.b * 0.92), 0.45 * exp(-a * a - b * b))
	a = u / (_MW * 1.25)
	b = (v - _M) / 0.14
	col = col.lerp(col.darkened(0.14), dark * 0.55 * exp(-a * a - b * b))
	# Rubor nas bochechas, nariz e queixo
	a = (au - 0.52) / 0.22
	b = (v - 0.25) / 0.13
	var blush := 0.55 * exp(-a * a - b * b)
	a = u / _NW
	b = (v - (_N - 0.05)) / 0.06
	blush += 0.35 * exp(-a * a - b * b)
	a = u / 0.2
	b = (v - 0.9) / 0.08
	blush += 0.2 * exp(-a * a - b * b)
	# 1.58: um fundo de sangue sob a pele em todo mundo (nariz, maçãs e queixo mais quentes), mesmo
	# sem rubor sorteado; menor na pele escura, onde vira só um tom mais quente
	# (1.64: o rubor sorteado mais leve nos homens: nariz e bochechas vermelhos são a "cara de palhaço")
	col = col.lerp(Color(0.85, 0.32, 0.3), clampf(blush * (k[11] * (0.18 if bool(_f.get("fem", false)) else 0.11) + 0.07 - 0.04 * dark), 0.0, 0.3))
	if k[30] > 0.0:
		# Blush de maquiagem: na maçã do rosto, subindo na diagonal para a têmpora
		a = ((au - 0.57) * 0.83 - (v - 0.2) * 0.55) / 0.21
		b = ((au - 0.57) * 0.55 + (v - 0.2) * 0.83) / 0.09
		col = col.lerp(Color(0.93, 0.4, 0.42), clampf(0.3 * k[30] * exp(-a * a - b * b), 0.0, 0.32))
	if k[12] > 0.02 and v > _N - 0.05:
		var line := lerpf(_N + 0.02, (_N + _M) * 0.5 + 0.04, smoothstep(_MW * 0.8, _MW * 1.5, au)) - 0.3 * smoothstep(0.6, 1.0, au)
		var dens := smoothstep(line - 0.12, line + 0.14, v)
		a = u / _MW
		b = (v - _M) / (k[8] * 2.2 + 0.03)
		dens *= smoothstep(0.8, 1.1, sqrt(a * a + b * b))
		col = col.lerp(_shadow_col, dens * k[12] * 0.24)
	# 1.53: o rosto no mesmo tom do pescoço e do peito (um pouco mais quente e saturado, um pouco
	# mais baixo). Mais claro e amarelado que o corpo, ele parecia uma máscara colada.
	# (1.64: com a luz nova o puxão de 1.53 deixava o rosto mais amarelado e saturado que o pescoço
	# e o peito; medido na folha por população, este fica no tom do corpo)
	# Mais sangue nas maçãs, têmporas ligeiramente frias. Variação
	# localizada para não alterar a cor de pele escolhida no editor.
	var warm := _g2(au - 0.46, v - 0.2, 0.33, 0.16) + 0.63 * _g2(u - _ND, v - _N, _NW, 0.115)
	var cool := _g2(au - 0.68, v - 0.51, 0.19, 0.34) + 0.72 * _g2(au - _X, v - _E, _EW, 0.113)
	var hue := (warm * (0.034 + 0.061 * mott) - cool * 0.028) * (1.0 - dark * 0.39)
	hue += (0.047 * blush_mask + 0.031) * pigmentation
	col = Color(col.r * (0.992 + hue), col.g * (0.975 - hue * 0.8), col.b * (0.968 - hue * 0.45), col.a)
	return col


static func _hash2(x: int, y: int) -> float:
	var h := (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


## Ruído suave (0..1) para manchas e falhas com aparência natural.
static func _vnoise(x: float, y: float) -> float:
	var ix := floori(x)
	var iy := floori(y)
	var fx := x - ix
	var fy := y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := lerpf(_hash2(ix, iy), _hash2(ix + 1, iy), fx)
	var b := lerpf(_hash2(ix, iy + 1), _hash2(ix + 1, iy + 1), fx)
	return lerpf(a, b, fy)


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _age_lines() -> void:
	var f := _f
	var wr: float = f["wrinkles"]
	_age_spots()
	if wr <= 0.0:
		return
	var lw := maxf(0.7, _s * 0.005)
	var dark := Color(_skin.darkened(0.36), 0.1 + minf(wr, 1.4) * 0.2)
	var light := Color(_skin.lightened(0.18), 0.035 + minf(wr, 1.2) * 0.06)
	var lr := RandomNumberGenerator.new()
	lr.seed = int(f["blotch_seed"]) + 3
	# Testa: linhas horizontais que não atravessam a testa inteira e se quebram no meio
	var lines := 1 + int(wr * 3.0)
	var raise: float = float(f.get("brow_raise", 0.0))
	for k in lines:
		var y := -0.361 - k * 0.072 + _E
		var span := lerpf(0.34, 0.5, lr.randf()) * (1.0 - k * 0.08)
		var a0 := lr.randf_range(-0.08, 0.05)
		for part in 2:
			var pts := PackedVector2Array()
			var u0 := a0 - span if part == 0 else a0 + lr.randf_range(0.02, 0.08)
			var u1 := a0 - lr.randf_range(0.02, 0.08) if part == 0 else a0 + span
			for i in 8:
				var t := float(i) / 7.0
				var u := lerpf(u0, u1, t)
				pts.append(_px(u, y - 0.03 * cos(u * 2.2) + 0.008 * sin(t * 9.0 + k) - raise * 0.01))
			var al := (0.6 + raise * 0.4) * (1.0 - k * 0.12)
			_r_polyline(pts, Color(dark, dark.a * al), lw, true)
			var hl := PackedVector2Array()
			for p in pts:
				hl.append(p + Vector2(0, lw * 1.2))
			_r_polyline(hl, Color(light, light.a * al), lw, true)
	# Linhas entre as sobrancelhas (quem franze a testa)
	var knit: float = maxf(float(f.get("brow_in", 0.0)), 0.0) + wr * 0.4
	if knit > 0.3:
		for sx: float in [-1.0, 1.0]:
			_r_line(_px(sx * 0.05, _E - float(f["brow_gap"]) + 0.02), _px(sx * 0.07, _E - float(f["brow_gap"]) - 0.1), Color(dark, dark.a * minf(1.0, knit) * 0.8), lw * 0.9, true)
	if wr > 0.3:
		# Pés de galinha: leque de rugas curvas no canto de fora dos olhos
		for sx: float in [-1.0, 1.0]:
			var ox := sx * (_X + _EW + 0.04)
			for k in 2 + int(wr * 2.0):
				var ang := lerpf(-0.5, 0.55, float(k) / (1.0 + int(wr * 2.0)))
				var a := _px(ox, _E + ang * 0.05)
				var dir := Vector2(sx * cos(ang), sin(ang) * 0.9)
				var mid := a + Vector2(dir.x * _fw, dir.y * _fh) * 0.06
				var b := a + Vector2(dir.x * _fw, dir.y * _fh) * (0.1 + wr * 0.03) + Vector2(0, _fh * 0.01)
				_r_polyline(PackedVector2Array([a, mid, b]), Color(dark, dark.a * 0.7), lw * 0.8, true)
	if wr > 0.2:
		# Sulco nasolabial e linha de marionete
		for sx: float in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			for i in 7:
				var t := float(i) / 6.0
				var u := sx * lerpf(_NW * 1.25, _MW * 1.12, t) + sx * 0.04 * sin(PI * t)
				pts.append(_px(u, lerpf(_N - 0.03, _M + 0.05, t)))
			_r_polyline(pts, Color(dark, dark.a * (0.85 if sx > 0 else 0.55)), lw * 1.2, true)
	if wr > 0.6:
		for sx: float in [-1.0, 1.0]:
			_r_polyline(PackedVector2Array([_px(sx * _MW * 1.05, _M + 0.05), _px(sx * _MW * 1.12, _M + 0.14), _px(sx * _MW * 1.18, _M + 0.24)]), Color(dark, dark.a * 0.55), lw, true)
		# Rugas finas sob os olhos
		for sx: float in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			for i in 6:
				var t := float(i) / 5.0
				pts.append(_px(sx * (_X - 0.1 + t * 0.2), _E + 0.12 + 0.02 * sin(PI * t)))
			_r_polyline(pts, Color(dark, dark.a * 0.45), lw * 0.7, true)
	if wr > 0.85:
		# Lábio de cima com rugas verticais (código de barras)
		for i in 5:
			var u := lerpf(-_MW * 0.6, _MW * 0.6, i / 4.0)
			_r_line(_px(u, _M - float(f["lip_u"]) * 1.55 - 0.02), _px(u * 1.05, _M - float(f["lip_u"]) * 1.55 - 0.055), Color(dark, dark.a * 0.35), lw * 0.6, true)


## Manchas de sol e da idade na testa, têmporas e maçãs.
func _age_spots() -> void:
	var sp: float = float(_f.get("age_spots", 0.0))
	if sp <= 0.05 or _s < 70.0:
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(_f.get("spot_seed", 1))
	for i in int(14 * sp):
		var u := r.randf_range(-0.8, 0.8)
		var v := r.randf_range(-0.75, 0.3)
		if absf(u) < 0.5 and v > -0.2:
			u = signf(u) * r.randf_range(0.5, 0.8)
		var rr := _fw * r.randf_range(0.02, 0.05)
		_fill(_ellipse(_px(u, v), rr, rr * r.randf_range(0.7, 1.0), 10), Color(_skin.darkened(0.25).lerp(Color("#7A4A2A"), 0.3), r.randf_range(0.12, 0.28) * sp))


func _marks(rng: RandomNumberGenerator) -> void:
	var f := _f
	if bool(f["freckles"]):
		var n := int(40 * clampf(_det, 0.5, 1.5))
		for i in n:
			var sx := -1.0 if i % 2 == 0 else 1.0
			var u := sx * rng.randf_range(0.0, 0.62)
			var v := rng.randf_range(-0.05, 0.3) - (0.12 if absf(u) < 0.2 else 0.0)
			_r_circle(_px(u, v), maxf(0.5, _s * rng.randf_range(0.0015, 0.0032)), Color(_skin.darkened(0.3).lerp(Color("#8A4A2A"), 0.3), rng.randf_range(0.16, 0.36)))
	# Marcas de acne e poros abertos
	var bl: float = float(f.get("blemish", 0.0))
	if bl > 0.05:
		for i in int(30 * bl * clampf(_det, 0.4, 1.5)):
			var u := rng.randf_range(-0.75, 0.75)
			var v := rng.randf_range(-0.6, 0.75)
			if absf(u) < 0.45 and v > -0.1 and v < 0.25:
				u = signf(u) * rng.randf_range(0.45, 0.75)
			var p := _px(u, v)
			var r := maxf(0.5, _s * rng.randf_range(0.003, 0.006))
			# 1.63 (do commit 16b38779 da lhakn5): marca macia no tom da pele; o ponto vermelho vivo parecia
			# tinta, sobretudo na pele escura, onde a marca de acne é mais escura que a pele e não vermelha
			var red := _skin.lerp(Color(0.62, 0.24, 0.2), 0.45).darkened(0.1) if _skin.get_luminance() > 0.45 else _skin.darkened(0.28).lerp(Color(0.3, 0.12, 0.08), 0.2)
			if rng.randf() < 0.5:
				_soft_spot(p, r * 1.3, r * 1.3, Color(red, rng.randf_range(0.14, 0.26)))
			else:
				_soft_spot(p, r * 1.1, r * 1.1, Color(_skin.darkened(0.25), 0.22))
	# Papada
	var fat: float = f["fat"]
	if fat > 0.62:
		var amt := (fat - 0.62) / 0.38
		var pts := PackedVector2Array()
		for i in 11:
			var t := float(i) / 10.0
			pts.append(_px(lerpf(-0.5, 0.5, t), 1.02 + 0.07 * sin(PI * t)))
		_r_polyline(pts, Color(_skin.darkened(0.4), 0.3 * amt), maxf(0.8, _s * 0.007), true)
	var mp: Vector2 = f.get("mole_pos", Vector2.ZERO)
	# Pinta só dentro do rosto (no rosto fino ela ficava solta no fundo, ao lado do pescoço)
	if bool(f["mole"]) and _th(mp.x, mp.y) < 0.9:
		_r_circle(_px(mp.x, mp.y), maxf(0.7, _s * 0.005), _skin.darkened(0.5))
	if bool(f["scar"]) and not f.has("scar_brow"):
		var sp: Vector2 = f["scar_pos"]
		var a := _px(sp.x, sp.y)
		var b := a + Vector2(_fw * 0.136, _fh * 0.072)
		_scar_relief(a, a.lerp(b, 0.56) + Vector2(0, -_fw * 0.017), b, 0.78)


## Tecido cicatrizado com centro mais pálido e uma borda em relevo.
func _scar_relief(a: Vector2, mid: Vector2, b: Vector2, strength: float) -> void:
	var seam := _bez(a, mid, b, 10)
	var edge := PackedVector2Array()
	var width := maxf(0.36, _fw * 0.012)
	var side := (b - a).orthogonal().normalized()
	var phase := float(int(_f.texture_seed) % 17)
	for i in seam.size():
		var t := i / float(seam.size() - 1)
		seam[i] += side * width * 0.27 * sin(phase + t * 12.3)
		edge.append(seam[i] + side * width * 0.91)
	var tint := _skin.lerp(Color("#A9594D"), 0.31)
	_skin_band(seam, width * 2.15, Color(tint.darkened(0.17), 0.44 * strength))
	_fade_line(edge, Color(_skin.darkened(0.57), 0.48 * strength), width * 0.73)
	_fade_line(seam, Color(tint.lightened(0.28), 0.73 * strength), width * 1.16)


## O centro do corte fica na curva que os pelos formaram nesta expressão.
func _brow_scar() -> void:
	if not _f.has("scar_brow") or _s < 40.0:
		return
	var sx := float(_f.scar_brow)
	var brow: PackedVector2Array = _brow_paths[0 if sx < 0.0 else 1]
	if brow.size() < 8:
		return
	var mid := brow[6].lerp(brow[7], 0.44)
	var lean := sin(float(int(_f.texture_seed) % 27)) * 0.036
	var a := mid + Vector2(sx * _fw * (0.054 + lean), -_fh * 0.068)
	var b := mid + Vector2(-sx * _fw * (0.028 + lean * 0.67), _fh * 0.055)
	var gap := _bez(a.lerp(mid, 0.41), mid, mid.lerp(b, 0.75), 8)
	_skin_band(gap, maxf(0.94, _fw * 0.038), Color(_skin.darkened(0.19), 0.96))
	_scar_relief(a, mid + Vector2(-sx * _fw * 0.01, 0), b, 1.0)


func _recovery_strength() -> float:
	return 1.0 if recovery.y == 1 else (0.59 if recovery.y == 2 else 0.24)


## A coloração acompanha a órbita e a raiz do nariz. O edema diminui
## antes de desaparecer a pigmentação sob a pálpebra.
func _recovery_marks() -> void:
	if _s < 47.0 or _eye_fin.size() != 2:
		return
	var sx := float(recovery.z)
	var fresh := recovery.y == 1
	var strength := _recovery_strength()
	var red := _skin.lerp(Color("#79292B"), 0.72).darkened(0.26)
	var healed := _skin.lerp(Color("#BC8140"), 0.54).darkened(0.19)
	var purple := _skin.lerp(Color("#4D2842"), 0.71).darkened(0.24)
	var dark := purple.lerp(healed, 0.11 if fresh else 0.45)
	if recovery.x == Recovery.BROW:
		var path: PackedVector2Array = _brow_paths[0 if sx < 0.0 else 1]
		if path.size() < 11:
			return
		var center := path[8]
		var begin := path[6] + Vector2(0, -_fw * 0.061)
		var end := path[10] + Vector2(0, _fw * 0.043)
		var cut := _bez(begin, center, end, 10)
		_soft_spot(center, _fw * 0.244, _fw * 0.149, Color(dark, 0.61 * strength))
		_skin_band(cut, _fw * 0.095, Color(red, 0.69 * strength))
		_soft_spot(center + Vector2(sx * _fw * 0.047, _fw * 0.064), _fw * 0.179, _fw * 0.102, Color(red, strength * 0.44))
		_fade_line(cut, Color(red.darkened(0.49), 0.96 * strength), maxf(0.61, _fw * 0.036))
		_scar_relief(begin, center, end, 0.62 - 0.36 * strength)
		return
	var nose := recovery.x == Recovery.NOSE
	if nose:
		var root := _pxn(0.0, _E + 0.042)
		var bridge := _pxn(sx * 0.034, lerpf(_E, _N, 0.51))
		var tip := _pxn(0, _N - 0.031)
		var dorsum := _bez(root, bridge, tip, 11)
		_skin_band(dorsum, _fw * 0.158, Color(red, 0.71 * strength))
		_soft_spot(bridge, _fw * 0.187, _fh * 0.174, Color(dark, 0.41 * strength))
		_soft_spot(tip + Vector2(sx * _fw * 0.057, 0.0), _fw * 0.162, _fh * 0.087, Color(red, 0.42 * strength))
	for i in 2:
		var side := i * 2.0 - 1.0
		if side != sx and not nose:
			continue
		var eye: Dictionary = _eye_fin[i]
		var lower: PackedVector2Array = eye.lower
		var upper: PackedVector2Array = eye.upper
		var k := strength * ((0.72 if side == sx else 0.47) if nose else 1.0)
		var under := PackedVector2Array()
		var crest := PackedVector2Array()
		var high := PackedVector2Array()
		for j in lower.size():
			var t := j / float(lower.size() - 1)
			var belly := sin(t * PI)
			var medial := (1.0 - smoothstep(0.31, 0.82, t)) if nose else 1.0
			var shift := Vector2(-side * 0.023, 0.067 + 0.046 * belly + 0.018 * medial + 0.012 * sin(8.7 * t + side)) * _fw
			under.append(lower[j] + shift)
			crest.append(lower[j] + shift * 0.57)
			high.append(upper[j] - Vector2(0, _fw * (0.027 + 0.041 * belly)))
		if nose:
			under.resize(10)
			crest.resize(10)
			high.resize(8)
		_skin_band(under, _fw * 0.185, Color(healed if not fresh else red, k * 0.54))
		_skin_band(under, _fw * 0.134, Color(dark, k * 0.48))
		_skin_band(high, _fw * 0.098, Color(dark, k * 0.73))
		_skin_band(crest, _fw * 0.045, Color(_skin.lerp(Color("#A55E50"), 0.54).lightened(0.058), k * 0.24))
		var focus := under[3] if nose else under[9]
		_soft_spot(focus, _fw * 0.168, _fw * 0.127, Color(dark.darkened(0.21), k * 0.46))
		if not nose:
			var outer: Vector2 = lower[13] + Vector2(side * _fw * 0.023, _fw * 0.039)
			_soft_spot(outer, _fw * 0.146, _fw * 0.173, Color(red, k * 0.43))
			_soft_spot(high[11], _fw * 0.159, _fw * 0.132, Color(purple, k * 0.58))
		_soft_spot(under[6] + Vector2(side * _fw * 0.044, _fw * 0.047), _fw * 0.13, _fw * 0.101, Color(red, k * 0.34))


func _background() -> void:
	var circle := _ellipse(_c, _R, _R, 24 if _s < 90.0 else 40)
	_radial(_c, circle, 3 if _s < 90.0 else 5, func(p: Vector2, t: float, _i: int) -> Color:
		var d := (p - _c) / _R
		var lum := 1.12 - 0.3 * t * t + 0.1 * (-d.x * 0.5 - d.y * 0.8)
		return Color(minf(bg_color.r * lum, 1.0), minf(bg_color.g * lum, 1.0), minf(bg_color.b * lum, 1.0)))


## Profundidade atrás do jogador: um halo claro do lado da luz e a sombra que cabeça e ombros
## projetam no fundo, para o busto "descolar" do fundo como num recorte de foto.
func _backdrop_depth() -> void:
	if _s < 60.0:
		return
	var glow := _hc + Vector2(-_fw * 0.35, -_fh * 0.25)
	var halo := _ellipse(glow, _fw * 2.1, _fh * 1.9, 32)
	_radial(glow, halo, 4, func(_p: Vector2, t: float, _i: int) -> Color:
		return Color(1, 1, 1, 0.07 * (1.0 - smoothstep(0.0, 1.0, t))))
	var sc := _hc + Vector2(_fw * 0.22, _fh * 0.4)
	var shade := _ellipse(sc, _fw * 1.45, _fh * 1.35, 32)
	_radial(sc, shade, 4, func(_p: Vector2, t: float, _i: int) -> Color:
		return Color(0, 0, 0, 0.2 * (1.0 - smoothstep(0.35, 1.0, t))))
	var bc := Vector2(_hc.x + _s * 0.03, _c.y + _s * 0.4)
	var body := _ellipse(bc, _s * 0.52, _s * 0.22, 32)
	_radial(bc, body, 4, func(_p: Vector2, t: float, _i: int) -> Color:
		return Color(0, 0, 0, 0.22 * (1.0 - smoothstep(0.3, 1.0, t))))


## Geometria do tronco: pescoço que se abre no trapézio, ombros arredondados e golas que
## abraçam o pescoço. Tudo em pixels, calculado a partir do tamanho do rosto.
var _nwt := 0.0 # meia largura do pescoço
var _ynb := 0.0 # base do pescoço (onde o trapézio começa)
var _ynotch := 0.0 # fúrcula (entre as clavículas)
var _sw := 0.0 # meia largura dos ombros
var _ysp := 0.0 # altura do ombro
var _chin_y := 0.0


func _body_setup() -> void:
	var f := _f
	var s := _s
	var build: float = f.get("build", 0.5)
	_chin_y = _hc.y + _fh * (1.0 + float(f.get("chin_len", 0.0)))
	# (1.53: na largura do rosto de antes do face_aspect: o pescoço de lutador não afina junto)
	var fw0 := _fw / face_aspect(f).x
	_nwt = fw0 * float(f.get("neck_w", 0.68)) * (1.0 + 0.1 * float(f["fat"]))
	# Pescoço de atleta: nunca um "palito" embaixo de um rosto fino, mas também nunca mais largo que
	# a mandíbula (aí vira uma "coluna")
	_nwt = minf(maxf(_nwt, fw0 * 0.6), _fw * _neck_jaw() * 1.025 * _neck_cap())
	var length := float(f.anatomy.neck)
	_ynb = _chin_y + s * (0.048 + 0.01 * build) * length
	_ynotch = _chin_y + s * (0.088 + 0.01 * build) * length
	_sw = s * (0.41 + 0.07 * build)
	if bool(f.get("fem", false)):
		_sw = maxf(_sw, s * 0.44) # ombro de atleta: a cabeça não fica grande em cima de ombro estreito
	_ysp = _ynb + s * (0.085 - 0.02 * build)


static func _bez(a: Vector2, c: Vector2, b: Vector2, n: int, from_t: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var t := lerpf(from_t, 1.0, float(i) / n)
		out.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	return out


## Lado direito do tronco, de dentro (pescoço ou gola) para fora (braço). `t0` corta o começo
## do trapézio (a gola cobre essa parte); com `neck` inclui a lateral do pescoço.
func _torso_side(t0: float, neck: bool) -> PackedVector2Array:
	var s := _s
	var x0 := _hc.x
	var n := 4 if _s < 90.0 else 12
	var out := PackedVector2Array()
	var r1 := Vector2(x0 + _nwt * 1.03, _ynb - s * 0.022)
	if neck:
		for i in 4:
			var q := float(i) / 3.0
			out.append(Vector2(x0 + _nwt * (0.92 + 0.08 * q * q), lerpf(_hc.y + _fh * 0.35, r1.y - s * 0.012, q)))
	var rise := 0.006
	var muscle := float(_f.get("muscle", 0.6))
	if fight_body and not suit:
		rise += (float(_f.anatomy.delts) - 1.0) * 0.11 + 0.016 * AthleteAnatomy.definition(_f)
	var shoulder := 0.72
	if fight_body and not suit:
		shoulder = clampf(0.661 - 0.035 * muscle - 0.13 * (float(_f.anatomy.delts) - 1.0), 0.575, 0.69)
		rise += 0.012
	var r2 := Vector2(x0 + _sw * shoulder, _ysp - s * rise)
	# Trapézio alto: a curva do pescoço ao ombro estufa para cima.
	var trap: float = float(_f.get("trap", 0.0)) if fight_body and not suit else 0.0
	if fight_body and not suit:
		# 1.28.5: no corpo de lutador o trapézio sai do pescoço numa curva côncava e depois estufa
		# antes do ombro (em S). A reta inclinada de antes fazia o tronco parecer um triângulo.
		# O pescoço desce primeiro até o tendão. Depois o contorno
		# inclina até o acrômio. A ordem horizontal nunca se inverte.
		var span := maxf(0.0, r2.x - r1.x)
		var c1 := Vector2(r1.x + span * 0.088, r1.y + s * (0.041 - 0.014 * trap))
		var c2 := Vector2(r1.x + span * 0.709, r2.y - s * (0.005 + 0.044 * trap))
		c2.y -= s * 0.014 * muscle
		for i in n + 1:
			var t := lerpf(t0, 1.0, float(i) / n)
			var a1 := r1.lerp(c1, t).lerp(c1.lerp(c2, t), t)
			var a2 := c1.lerp(c2, t).lerp(c2.lerp(r2, t), t)
			out.append(a1.lerp(a2, t))
	else:
		out.append_array(_bez(r1, Vector2(x0 + _nwt * 1.1 + s * (0.025 + 0.03 * trap), _ynb + s * (0.004 - 0.03 * trap)), r2, n, t0))
	if fight_body and not suit:
		# O perfil do deltoide chega à borda externa com tangente
		# vertical, antes de descer até a parte longa do braço.
		var cap := 0.078 + 0.026 * muscle + 0.098 * (float(_f.anatomy.delts) - 1.0)
		var start := Vector2(x0 + _sw * 0.853, r2.y + s * (0.012 - 0.012 * muscle))
		var end := Vector2(x0 + _sw * 1.042, _ysp + s * (cap - 0.05))
		var outer := Vector2(x0 + _sw * 1.05, _ysp + s * cap)
		for i in range(1, n + 1):
			var q := float(i) / n
			var from := r2.lerp(start, q).lerp(start.lerp(end, q), q)
			var to := start.lerp(end, q).lerp(end.lerp(outer, q), q)
			out.append(from.lerp(to, q))
	else:
		var sh := _bez(r2, Vector2(x0 + _sw * 0.99, _ysp), Vector2(x0 + _sw * 1.05, _ysp + s * 0.085), n)
		sh.remove_at(0)
		out.append_array(sh)
	out.append(Vector2(x0 + _sw * 1.08, _c.y + s * 0.56))
	return out


static func _mirror(pts: PackedVector2Array, cx: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(pts.size() - 1, -1, -1):
		out.append(Vector2(2.0 * cx - pts[i].x, pts[i].y))
	return out


## Linha de cima de uma peça: lado esquerdo (de fora para dentro) + meio + lado direito.
func _torso_top(t0: float, neck: bool, middle: PackedVector2Array) -> PackedVector2Array:
	var right := _torso_side(t0, neck)
	var top := _mirror(right, _hc.x)
	# No pescoço de quem veste camisa os dois extremos sozinhos formavam
	# um único quadrilátero. Amostras internas deixam a garganta receber luz.
	if neck and middle.is_empty() and _s >= 60.0:
		var count := 18 if _s >= 140.0 else 10
		var start := top[-1]
		for i in range(1, count):
			top.append(start.lerp(right[0], float(i) / count))
	top.append_array(middle)
	top.append_array(right)
	return top


## Malha entre uma linha de cima e o fundo do retrato (pontos intermediários para a luz).
func _drape(top: PackedVector2Array, layers: int, shader: Callable) -> void:
	var bottom := PackedVector2Array()
	var yb := _c.y + _s * 0.56
	for p in top:
		bottom.append(Vector2(p.x, maxf(yb, p.y)))
	_strip(top, bottom, layers, shader)


## Decote: arco (gola redonda), V (fundo `depth`) ou V curto da polo, de N_E para N_D.
func _neckline(kind: int) -> PackedVector2Array:
	var s := _s
	var x0 := _hc.x
	var n := 8 if _s < 90.0 else 16
	var out := PackedVector2Array()
	var y0 := _ynb - s * 0.022
	var rx := _nwt * 1.03
	match kind:
		0, 2: # V (camisa) e V curto (polo)
			var bot := Vector2(x0, _ynotch + s * (0.075 if kind == 0 else 0.03))
			var half := n / 2
			for i in half + 1:
				var q := float(i) / half
				out.append(Vector2(x0 - rx * (1.0 - q), lerpf(y0, bot.y, pow(q, 1.25))) + Vector2(0, -s * 0.012 * sin(q * PI)))
			for i in range(1, half + 1):
				var q := 1.0 - float(i) / half
				out.append(Vector2(x0 + rx * (1.0 - q), lerpf(y0, bot.y, pow(q, 1.25))) + Vector2(0, -s * 0.012 * sin(q * PI)))
		3: # gola alta: acompanha o pescoço mais em cima
			for i in n + 1:
				var a := PI - PI * float(i) / n
				out.append(Vector2(x0 + rx * cos(a), y0 - s * 0.03 + (_ynotch - y0 - s * 0.02) * sin(a)))
		4: # careca larga
			for i in n + 1:
				var a := PI - PI * float(i) / n
				out.append(Vector2(x0 + rx * 1.12 * cos(a), y0 + (_ynotch - y0 + s * 0.02) * sin(a)))
		_: # redonda
			for i in n + 1:
				var a := PI - PI * float(i) / n
				out.append(Vector2(x0 + rx * cos(a), y0 + (_ynotch - y0 + s * 0.004) * sin(a)))
	return out


## Faixa (ribana) ao longo de uma linha, para fora (para baixo) com espessura `th`.
func _band(line: PackedVector2Array, th: float, col: Color, up: bool = false) -> void:
	var outer := PackedVector2Array()
	for i in line.size():
		var a := line[maxi(0, i - 1)]
		var b := line[mini(line.size() - 1, i + 1)]
		var nrm := Vector2(-(b - a).y, (b - a).x).normalized()
		if (nrm.y < 0.0) != up:
			nrm = -nrm
		outer.append(line[i] + nrm * th)
	var x0 := _hc.x
	var sw := _sw
	_strip(line, outer, 2, func(p: Vector2, _t: float, w: float) -> Color:
		var lum := 1.0 - 0.22 * (p.x - x0) / sw - 0.2 * (1.0 - w if not up else w) + 0.08 * sin(w * PI)
		return _shade(col, lum))
	if _s >= 100.0:
		var step := maxi(2, int(line.size() / 10.0))
		for i in range(0, line.size(), step):
			_r_line(_cl(line[i].lerp(outer[i], 0.15)), _cl(line[i].lerp(outer[i], 0.9)), Color(0, 0, 0, 0.08), maxf(0.5, _s * 0.003), true)


func _skin_torso_col(p: Vector2) -> Color:
	var f := _f
	var s := _s
	var x := p.x - _hc.x
	var y := p.y
	var fat: float = f["fat"]
	var dx := x / _nwt
	var dx_chest := x / _sw
	var side := absf(dx)
	var cyl := 0.837 - 0.195 * dx - 0.201 * smoothstep(0.58, 1.05, side)
	var chest := 0.9 - 0.16 * dx_chest - 0.12 * smoothstep(0.3, 1.0, absf(dx_chest))
	var lum := lerpf(cyl, chest, smoothstep(_ynb - 0.035 * s, _ynb + 0.045 * s, y))
	# Sombra do queixo e da mandíbula sobre o pescoço (1.64: mais larga e macia, como a de um
	# refletor grande em cima: some aos poucos até a base do pescoço)
	var nx := clampf(x / (_fw * 0.9), -1.0, 1.0)
	var sh_y := _chin_y + s * (0.018 + 0.009 * fat) - s * 0.058 * nx * nx
	sh_y += x * sin(_roll) + _fw * sin(_turn) * nx * 0.18
	lum -= 0.31 * (1.0 - smoothstep(sh_y - s * 0.026, sh_y + s * 0.058, y))
	# Oclusão junto à mandíbula. A posição acompanha a rotação do rosto.
	lum -= 0.137 * (1.0 - smoothstep(sh_y - s * 0.018, sh_y + s * 0.02, y))
	lum -= 0.1 * (1.0 - smoothstep(sh_y, _ynotch, y))
	lum -= 0.06 * (1.0 - smoothstep(_chin_y, _ynb, y)) * smoothstep(0.3, 1.0, absf(x) / _nwt)
	# Trapézio
	lum += 0.05 * _g2((absf(x) - _nwt * 1.5) / (s * 0.05), (y - _ynb - s * 0.02) / (s * 0.02), 1.0, 1.0)
	# As duas cabeças do esternocleidomastoide abrem na clavícula.
	# O lado oposto à rotação da cabeça tensiona mais. A garganta fica
	# entre as cristas, com a proeminência laríngea à frente.
	if y < _ynotch + s * 0.04 and side < 1.48:
		var fem := bool(f.get("fem", false))
		var depth := (1.0 - fat * 0.79) * (0.84 if fem else 1.0)
		var side_turn := signf(dx) * sin(_turn)
		var t := clampf((y - _chin_y + s * 0.068) / maxf(s * 0.09, _ynotch - _chin_y + s * 0.068), 0.0, 1.0)
		var root := lerpf(0.97 + side_turn * 0.24, 0.18, pow(t, 1.37))
		var d := side - root
		var tendon := (0.287 + 0.137 * float(f.get("muscle", 0.6))) * depth * (1.0 - side_turn)
		if look.get("studio_pose", false):
			tendon *= 0.97 if _drawn_card else 0.73
		tendon *= 1.0 - smoothstep(_ynotch - s * 0.006, _ynotch + s * 0.028, y)
		lum += tendon * (0.96 * _g(d, 0.173) - 0.78 * _g(d + 0.206, 0.174)) * (1.0 if dx < 0 else 0.81)
		lum += tendon * (0.32 * _g(d - 0.38 * t, 0.19) - 0.45 * _g(d - 0.61 * t, 0.134))
		var throat := dx - sin(_turn) * 0.22 * (1.0 - t)
		var prominence := depth * (0.42 if fem else 1.0)
		lum -= 0.073 * depth * _g(throat, 0.25)
		lum += 0.198 * prominence * _g2(throat + 0.04, t - 0.705, 0.167, 0.133)
		lum -= 0.146 * prominence * _g2(throat, t - 0.82, 0.146, 0.081)
		if _drawn_card:
			# Reentrância entre as clavículas e luz refletida no contorno do pescoço.
			lum -= 0.112 * _g2(throat, t - 0.97, 0.183, 0.084)
			lum += 0.037 * _g2(throat - 0.721, t - 0.62, 0.137, 0.32)
	# Fúrcula e clavículas
	lum -= 0.13 * _g2(x / (s * 0.022), (y - _ynotch) / (s * 0.014), 1.0, 1.0)
	var ax := absf(x)
	if ax > s * 0.015 and ax < _sw * 0.8:
		var cy := _ynotch - s * 0.004 + (ax - s * 0.015) * 0.12 - s * 0.012 * sin(clampf(ax / (_sw * 0.8), 0.0, 1.0) * PI)
		var dd := y - cy
		var fade := smoothstep(_sw * 0.8, _sw * 0.55, ax)
		if not (fight_body and not suit):
			lum += (0.07 * _g(dd, s * 0.008) - 0.08 * _g(dd - s * 0.017, s * 0.01)) * fade * (1.0 - fat * 0.6)
	if fight_body and not suit:
		lum *= 0.95 # 1.53: era 0,9 (o pescoço bem mais escuro que o rosto)
	var c := _shade(_skin, lum * (0.97 - 0.04 * smoothstep(0.68, 0.9, _skin.get_luminance())))
	c = c.lerp(Color(0.8, 0.35, 0.3), 0.03 + 0.03 * float(f["rosy"]))
	if fight_body:
		var edge := 1.0 - smoothstep(_ynb - s * 0.036, _ynb + s * 0.035, y)
		var spill := smoothstep(0.764, 1.032, side) * edge
		# O painel de recorte atravessa a lateral do pescoço. A fossa
		# ao lado da garganta recebe menos luz que o tendão.
		c = c.lerp(Color("#A3C9EF") if dx > 0.0 else Color("#FFDABA"), spill * (0.267 if dx > 0.0 else 0.169))
	return c


## Bordas suaves do pescoço e do colo contra o fundo.
func _skin_edges() -> void:
	var side := _torso_side(0.0, true)
	for pts: PackedVector2Array in [side, _mirror(side, _hc.x)]:
		_aa_edge(pts, _skin_torso_col)


## Bordas suaves dos ombros da roupa contra o fundo.
func _cloth_edges(t0: float, color_at: Callable) -> void:
	var side := _torso_side(t0, false)
	for pts: PackedVector2Array in [side, _mirror(side, _hc.x)]:
		_aa_edge(pts, color_at)


func _cloth_lum(p: Vector2, neck_low: float) -> float:
	var s := _s
	var X := (p.x - _hc.x) / _sw
	var Y := (p.y - _ysp) / (s * 0.2)
	var lum := 1.0 - 0.2 * X - 0.1 * Y
	lum -= 0.28 * smoothstep(0.78, 1.04, absf(X)) * smoothstep(-0.4, 0.3, Y)
	lum += 0.07 * _g2(absf(X) - 0.72, Y + 0.25, 0.18, 0.2) * (1.0 if X < 0 else 0.4)
	# Sombra embaixo da gola e do queixo
	lum -= 0.16 * _g2((p.x - _hc.x) / (_nwt * 1.5), (p.y - neck_low - s * 0.012) / (s * 0.035), 1.0, 1.0)
	# Dobras do tecido perto das axilas
	lum += 0.035 * sin(X * 11.0 + Y * 6.0) * smoothstep(0.4, 0.85, absf(X)) * smoothstep(0.0, 0.6, Y)
	lum -= 0.04 * _g(X, 0.04) * smoothstep(0.1, 0.5, Y) * 0.5
	return lum * 0.97


## Leva um ponto "plano" do tecido (x = distância pelo peito a partir do meio) para a tela,
## vestido num tronco cilíndrico: o que está no meio fica igual, o que vai para os lados encolhe
## e sobe um pouco — listras verticais afinam nas laterais e faixas horizontais fazem curva.
func _wrap(flat: Vector2) -> Vector2:
	var r := _sw * 0.92
	var a := clampf((flat.x - _hc.x) / r, -1.52, 1.52)
	return Vector2(_hc.x + r * sin(a), flat.y - _s * 0.028 * (1.0 - cos(a)))


## Coordenadas do KitView (0.25..0.75 = frente da camisa) para o plano do tecido no retrato.
func _kit_flat(q: Vector2) -> Vector2:
	return Vector2(_hc.x + (q.x - 0.5) / 0.25 * _sw * 1.12, _ynotch + (q.y - 0.12) * _s * 0.75)


## Parte da camisa do KitView que aparece no retrato (peito e ombros). As faixas são recortadas
## nela antes de vestir o tronco: pontos muito fora dela se amontoariam na curva das laterais e
## a faixa (diagonais, aspas) sumiria.
const KIT_WINDOW := [Vector2(0.2, 0.0), Vector2(0.8, 0.0), Vector2(0.8, 0.75), Vector2(0.2, 0.75)]


func _kit_band_pts(pattern: String, third: bool = false) -> Array:
	# Faixas do uniforme (coordenadas do KitView) vestidas no tronco do retrato
	var out: Array = []
	var bands: Array = KitPattern.pattern_bands3(pattern) if third else KitPattern.pattern_bands(pattern)
	for raw: PackedVector2Array in bands:
		for band in Geometry2D.intersect_polygons(raw, PackedVector2Array(KIT_WINDOW)):
			if band.size() < 3:
				continue
			var pts := PackedVector2Array()
			var n := band.size()
			for i in n:
				var a := band[i]
				var b := band[(i + 1) % n]
				for k in 12:
					pts.append(_wrap(_kit_flat(a.lerp(b, k / 12.0))))
			out.append(pts)
	return out


## Cor do uniforme (c1 principal, c2 secundária, c3 detalhes), com as cores do retrato como reserva.
func _kit_col(key: String, fallback: Color) -> Color:
	var v: Variant = kit.get(key, "")
	if v is Color:
		return v
	if String(v) != "":
		return Color(String(v))
	return fallback


func _body() -> void:
	var f := _f
	var s := _s
	_body_setup()
	if fight_body and not suit and Wardrobe.outfit(look) == 0:
		_fight_body()
		return
	var layers := 4 if s < 90.0 else 7
	# Gola: a do uniforme do clube (mesmas chaves do KitView) ou a sorteada
	var collar := int(f["collar"])
	var henley := false
	var ck := String(kit.get("collar", kit_collar))
	if Wardrobe.outfit(look) > 0:
		ck = "zip" if Wardrobe.outfit(look) in [4, 5] else ("polo" if Wardrobe.outfit(look) == 6 else "round")
	var ringer := false
	var zip := false
	match ck:
		"v", "crossover":
			collar = 0
		"round":
			collar = 1
		"ringer":
			collar = 1
			ringer = true
		"wide":
			collar = 4
		"henley", "laced":
			collar = 1
			henley = true
		"polo", "retro":
			collar = 2
		"mandarin":
			collar = 3
		"zip":
			collar = 3
			zip = true
	if Wardrobe.outfit(look) in [4,5]:
		collar = 1
	if suit:
		_suit_body(layers)
		return
	var line := _neckline(collar)
	var neck_low := line[line.size() / 2].y
	var body_col := Wardrobe.color(look) if Wardrobe.outfit(look) > 0 else _kit_col("c1", shirt_color)
	var c2 := _kit_col("c2", trim_color)
	var trim := _kit_col("c3", c2)
	if Wardrobe.outfit(look) > 0:
		c2 = body_col.lightened(0.12)
		trim = c2
	if trim.is_equal_approx(body_col):
		trim = body_col.darkened(0.35)
	var pattern := String(kit.get("pattern", kit_pattern))
	var sleeve := String(kit.get("sleeve", ""))
	var kit_trim := String(kit.get("trim", "none"))
	# Estampa tom sobre tom: tons da própria cor principal, como no KitView
	var pat_col := c2
	var pat_col3 := trim
	if bool(kit.get("tonal", false)):
		pat_col = KitPattern.tone_of(body_col)
		pat_col3 = pat_col.lerp(body_col, 0.5)
	# Parte de dentro da gola, atrás do pescoço
	if collar == 2 or collar == 3:
		var back := PackedVector2Array()
		var rx := _nwt * 1.08
		var hgt := s * (0.055 if collar == 2 else 0.04)
		for i in 13:
			var a := PI + PI * i / 12.0
			back.append(Vector2(_hc.x + rx * cos(a), _ynb - s * 0.02 + hgt * sin(a)))
		back.append(Vector2(_hc.x + rx, _ynb + s * 0.01))
		back.append(Vector2(_hc.x - rx, _ynb + s * 0.01))
		_fill(back, (trim if collar == 2 else body_col).darkened(0.45))
	else:
		var back := PackedVector2Array()
		for i in 13:
			var a := PI + PI * i / 12.0
			back.append(Vector2(_hc.x + _nwt * 1.06 * cos(a), _ynb - s * 0.024 + s * 0.02 * sin(a)))
		_r_polyline(back, trim.darkened(0.4), maxf(1.0, s * 0.02), true)
	# Pescoço e colo
	_drape(_torso_top(0.0, true, PackedVector2Array()), layers, func(p: Vector2, _t: float, _w: float) -> Color:
		return _skin_torso_col(p))
	_skin_edges()
	_neck_tattoo()
	# Camisa
	var t0 := 0.06
	_drape(_torso_top(t0, false, line), layers, func(p: Vector2, _t: float, _w: float) -> Color:
		return _shade(body_col, _cloth_lum(p, neck_low)))
	_cloth_edges(t0, func(p: Vector2) -> Color:
		return _shade(body_col, _cloth_lum(p, neck_low)))
	var shirt := _torso_top(t0, false, line)
	shirt.append(Vector2(_hc.x + _sw * 1.1, _c.y + s * 0.6))
	shirt.append(Vector2(_hc.x - _sw * 1.1, _c.y + s * 0.6))
	var panels: Array = []
	var panels3: Array = []
	if pattern != "" and pattern != "plain":
		panels.append_array(_kit_band_pts(pattern))
		panels3.append_array(_kit_band_pts(pattern, true))
	var sleeve_panels: Array = []
	# Mangas de outra cor: raglan (costura do pescoço à axila) ou manga contrastante no ombro
	if sleeve == "contrast" or sleeve == "raglan":
		for sx: float in [-1.0, 1.0]:
			var sp := PackedVector2Array()
			# x relativo ao centro, y absoluto
			if sleeve == "raglan":
				sp = PackedVector2Array([Vector2(_nwt * 1.2, _ynb - s * 0.03), Vector2(_sw * 1.3, _ynb - s * 0.05), Vector2(_sw * 1.3, _c.y + s * 0.6), Vector2(_sw * 0.86, _c.y + s * 0.6)])
			else:
				sp = PackedVector2Array([Vector2(_sw * 0.8, _ysp - s * 0.06), Vector2(_sw * 1.3, _ysp - s * 0.06), Vector2(_sw * 1.3, _c.y + s * 0.6), Vector2(_sw * 0.9, _c.y + s * 0.6)])
			var poly := PackedVector2Array()
			var n := sp.size()
			for i in n:
				for k in 6:
					var q := sp[i].lerp(sp[(i + 1) % n], k / 6.0)
					poly.append(Vector2(_hc.x + sx * q.x, q.y))
			sleeve_panels.append(poly)
	# Recorte pelo círculo do retrato como polígono (prender ponto a ponto na borda cruzava o
	# contorno das faixas largas, e a faixa não era desenhada).
	var disc := _clip_poly()
	for layer in [[panels, pat_col], [panels3, pat_col3], [sleeve_panels, c2]]:
		var col: Color = layer[1]
		for band: PackedVector2Array in layer[0]:
			for part in Geometry2D.intersect_polygons(band, shirt):
				for piece in Geometry2D.intersect_polygons(part, disc):
					var cols := PackedColorArray()
					for i in piece.size():
						cols.append(_shade(col, _cloth_lum(piece[i], neck_low)))
					if not Geometry2D.triangulate_polygon(piece).is_empty():
						_r_polygon(piece, cols)
	# Costura do ombro (ou as três listras da manga)
	for sx: float in [-1.0, 1.0]:
		var a := Vector2(_hc.x + sx * _nwt * 1.25, _ynb - s * 0.004)
		var b := Vector2(_hc.x + sx * _sw * 0.92, _ysp + s * 0.012)
		if sleeve == "stripes":
			for k in 3:
				var d := Vector2(0, s * 0.012 * (k - 1))
				_r_line(_cl(a.lerp(b, 0.35) + d), _cl(b + Vector2(sx * _sw * 0.12, s * 0.02) + d), trim, maxf(0.8, s * 0.007), true)
		elif sleeve == "shoulder_stripe" or kit_trim in ["shoulders", "both"]:
			# Friso ou vivo no ombro, na cor dos detalhes
			var w := s * (0.016 if sleeve == "shoulder_stripe" else 0.009)
			_r_line(_cl(a), _cl(b + Vector2(sx * _sw * 0.1, s * 0.015)), _shade(trim, _cloth_lum(a.lerp(b, 0.5), neck_low)), maxf(1.0, w), true)
		else:
			_r_line(_cl(a), _cl(b), Color(0, 0, 0, 0.1), maxf(0.6, s * 0.004), true)
	# Escudo, fornecedor e patrocinador no peito
	_chest_marks(body_col, c2, trim, neck_low)
	# Gola
	var lw := s * 0.02
	match collar:
		0, 1, 4:
			_band(line, lw * (1.1 if collar == 0 else (1.35 if collar == 4 else 1.0)), trim)
			if zip:
				var at := line[line.size()/2]
				_r_line(at,at+Vector2(0,s*0.12),trim,maxf(0.8,s*0.004),true)
			if ringer:
				# Friso duplo: segunda linha fina logo abaixo da gola
				var low := PackedVector2Array()
				for p in line:
					low.append(p + Vector2(0, lw * 1.6))
				_band(low, lw * 0.45, trim)
			if henley:
				_placket(line[line.size() / 2], trim, body_col, 3)
		3:
			_band(line, s * 0.035, trim, true)
			var bx := _hc.x
			if zip:
				_r_line(_cl(Vector2(bx, neck_low - s * 0.03)), _cl(Vector2(bx, neck_low + s * 0.07)), trim.darkened(0.25), maxf(1.0, s * 0.008), true)
			_r_circle(Vector2(bx, neck_low - s * 0.012), maxf(0.8, s * 0.007), trim.darkened(0.35))
		2:
			_polo_collar(line, trim, body_col)


## Escudo do clube (lado do coração), marca de material e patrocinador master (se houver),
## impressos no tecido: seguem a curvatura do peito e recebem a mesma luz e as mesmas dobras.
func _chest_marks(body_col: Color, c2: Color, trim: Color, neck_low: float) -> void:
	var s := _s
	if s < 70.0:
		return
	var y := _ynotch + s * 0.085
	# Escudo
	var cflat := Vector2(_hc.x + _sw * 0.36, y)
	var cs := s * 0.078
	if _crest_tex != null:
		_decal(_crest_tex, cflat, Vector2(cs, cs), Color(0.97, 0.97, 0.97), neck_low)
	else:
		var ec := _wrap(cflat)
		var r := s * 0.028
		if _inside(ec, r * 1.5):
			var edge := c2 if absf(c2.get_luminance() - body_col.get_luminance()) > 0.2 else trim
			var lum := _cloth_lum(ec, neck_low)
			var shield := PackedVector2Array([ec + Vector2(-r, -r), ec + Vector2(r, -r), ec + Vector2(r, r * 0.25), ec + Vector2(0, r * 1.25), ec + Vector2(-r, r * 0.25)])
			_fill(shield, _shade(edge, lum))
			var inner := PackedVector2Array()
			for p in shield:
				inner.append(ec + (p - ec) * 0.72)
			_fill(inner, _shade(body_col.lerp(edge, 0.35), lum))
			_r_line(ec + Vector2(-r * 0.5, -r * 0.2), ec + Vector2(r * 0.5, -r * 0.2), Color(_shade(edge, lum), 0.9), maxf(0.6, s * 0.004), true)
	# Fornecedor: logo pequeno do outro lado
	var sup: Dictionary = kit.get("sup", {}) if kit.get("sup") is Dictionary else {}
	if not sup.is_empty():
		var sc := _wrap(Vector2(_hc.x - _sw * 0.36, y - s * 0.004))
		if _inside(sc, s * 0.04):
			var ink := _shade(Color(String(kit["supc"])) if String(kit.get("supc", "")) != "" else _ink_on(sup, body_col), _cloth_lum(sc, neck_low))
			_supplier_logo(sc, s * 0.022, String(sup.get("logo", "")), String(sup.get("n", "")), ink)
	# Patrocinador master no peito (o que couber no retrato)
	var sp: Dictionary = kit.get("sp", {}) if kit.get("sp") is Dictionary else {}
	var name := String(sp.get("n", "")).to_upper()
	if name == "" or s < 90.0:
		return
	var ink_sp := Color(String(kit["spc"])) if String(kit.get("spc", "")) != "" else _ink_on(sp, body_col)
	var sy := _ynotch + s * 0.19
	if _sponsor_tex != null:
		var aspect := float(_sponsor_tex.get_width()) / maxf(1.0, float(_sponsor_tex.get_height()))
		var h := s * 0.058
		var w := minf(_sw * 1.05, h * aspect)
		h = w / maxf(aspect, 0.1)
		_decal(_sponsor_tex, Vector2(_hc.x, sy), Vector2(w, h), ink_sp, neck_low)
		return
	var font := get_theme_font(&"font", &"Big")
	if font == null:
		font = ThemeDB.fallback_font
	var fs := int(s * 0.05)
	var tw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var maxw := _sw * 1.0
	if tw > maxw:
		fs = int(fs * maxw / tw)
		tw = font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(_hc.x - tw * 0.5, _ynotch + s * 0.2)
	if fs >= 6 and _inside(Vector2(_hc.x, pos.y), 0.0) and pos.y < _c.y + _R * 0.95:
		var lum := _cloth_lum(Vector2(_hc.x, sy), neck_low)
		_r_string(font, pos, name, fs, Color(_shade(ink_sp, lum), 0.92))


## Estampa (textura) impressa no tecido: malha que acompanha o peito, com a luz do tecido por vértice.
func _decal(tex: Texture2D, center: Vector2, sz: Vector2, tint: Color, neck_low: float) -> void:
	var nx := 8
	var ny := 3
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in ny + 1:
		for i in nx + 1:
			var uv := Vector2(float(i) / nx, float(j) / ny)
			var p := _wrap(center + (uv - Vector2(0.5, 0.5)) * sz)
			if not _inside(p):
				p = _cl(p)
			pts.append(p)
			uvs.append(uv)
			var lum := _cloth_lum(p, neck_low) * 1.02
			cols.append(Color(minf(tint.r * lum, 1.0), minf(tint.g * lum, 1.0), minf(tint.b * lum, 1.0), tint.a))
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			idx.append_array([a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1])
	_r_tex_tri(idx, pts, cols, uvs, tex)


## Logos genéricos de material esportivo (as mesmas formas do KitView), já sombreados.
func _supplier_logo(c: Vector2, u: float, logo: String, name: String, col: Color) -> void:
	var P := func(x: float, y: float) -> Vector2: return _cl(c + Vector2(x, y) * u)
	match logo:
		"curva":
			_fill(PackedVector2Array([P.call(-1.0, 0.1), P.call(-0.6, 0.6), P.call(0.2, 0.4), P.call(1.1, -0.5), P.call(0.1, 0.1), P.call(-0.55, 0.3)]), col)
		"barras":
			for i in 3:
				var x := -0.8 + i * 0.6
				var hh := 0.5 + i * 0.35
				_fill(PackedVector2Array([P.call(x, 0.6), P.call(x + 0.35, 0.6), P.call(x + 0.35 + hh * 0.5, 0.6 - hh), P.call(x + hh * 0.5, 0.6 - hh)]), col)
		"triangulo":
			for i in 3:
				var yy := 0.6 - i * 0.45
				var hw := 1.0 - i * 0.33
				_fill(PackedVector2Array([P.call(-hw, yy), P.call(hw, yy), P.call(hw * 0.8, yy - 0.3), P.call(-hw * 0.8, yy - 0.3)]), col)
		"raio":
			_fill(PackedVector2Array([P.call(0.3, -0.9), P.call(-0.6, 0.15), P.call(-0.05, 0.15), P.call(-0.3, 0.9), P.call(0.6, -0.2), P.call(0.05, -0.2)]), col)
		"asas":
			_fill(PackedVector2Array([P.call(-1.0, -0.5), P.call(0.0, 0.1), P.call(1.0, -0.5), P.call(0.0, 0.6)]), col)
		"diamante":
			_r_polyline(PackedVector2Array([P.call(0, -0.8), P.call(0.7, 0), P.call(0, 0.8), P.call(-0.7, 0), P.call(0, -0.8)]), col, maxf(0.8, u * 0.25), true)
		"trevo":
			for a in [-PI / 2.0, PI / 6.0, PI * 5.0 / 6.0]:
				_r_circle(c + Vector2(cos(a), sin(a)) * u * 0.42, u * 0.38, col)
		"estrela":
			var pts := PackedVector2Array()
			for i in 10:
				var rr := 0.9 if i % 2 == 0 else 0.38
				var a := -PI / 2.0 + i * PI / 5.0
				pts.append(_cl(c + Vector2(cos(a), sin(a)) * u * rr))
			_fill(pts, col)
		"chevron":
			for i in 2:
				var yy := -0.3 + i * 0.55
				_r_polyline(PackedVector2Array([P.call(-0.8, yy), P.call(0, yy + 0.45), P.call(0.8, yy)]), col, maxf(0.8, u * 0.28), true)
		_:
			_r_arc(c, u * 0.75, PI * 0.15, PI * 1.15, 10, col, maxf(0.8, _s * 0.006), true)
			_r_circle(c + Vector2(u * 0.25, -u * 0.1), maxf(0.6, u * 0.22), col)


## Tatuagem na lateral do pescoço (escrita, tribal, estrela ou asas).
func _neck_tattoo() -> void:
	if _s < 60.0:
		return
	for pc: Dictionary in _ink_pieces():
		if String(pc["z"]) == "neck":
			_ink_piece(pc)


## Peças de tatuagem do lutador (InkArt), as mesmas da figura da luta.
func _ink_pieces() -> Array:
	return RigInk.for_face(_f)


## Onde a peça fica no corpo: centro, escala (meia altura em px), giro e o tipo de curvatura.
func _ink_frame(pc: Dictionary) -> Dictionary:
	var s := _s
	var sx: float = float(pc.get("sx", 1.0))
	match String(pc["z"]):
		"neck":
			var top := _chin_y + s * 0.03
			if pc.m == "neck_rosary":
				return {"c": Vector2(_hc.x + sx * _nwt * 0.46, lerpf(top, _ynb, 0.61)), "h": maxf(s * 0.052, (_ynb - top) * 0.64), "rot": -sx * 0.12, "cyl": _nwt * 1.05}
			return {"c": Vector2(_hc.x + sx * _nwt * 0.4, lerpf(top, _ynb, 0.56)), "h": maxf(4.0, (_ynb - top) * 0.5), "rot": -sx * 0.12, "cyl": _nwt * 1.05}
		"delt":
			return {"c": Vector2(_hc.x + sx * _sw * 0.8, _ysp + s * 0.06), "h": s * 0.092, "rot": sx * 0.15, "bulge": true}
		"sleeve":
			return {"c": Vector2(_hc.x + sx * _sw * 0.84, _ysp + s * 0.12), "h": s * 0.14, "rot": sx * 0.12, "bulge": true}
		"pec":
			return {"c": Vector2(_hc.x + sx * _sw * 0.42, _ynotch + s * (0.083 if pc.m in ["red_bolt","storm_dragon"] else 0.13)), "h": s * 0.091, "rot": 0.0, "cyl": _sw * 1.1}
		"chest":
			var h := s * 0.07
			return {"c": Vector2(_hc.x, _ynotch + s * (0.079 if pc.m == "pine_wings" else 0.11)), "h": h, "rot": 0.0, "cyl": _sw * 1.1, "asp": _sw * 0.8 / h}
		"sternum":
			return {"c": Vector2(_hc.x, _ynotch + s * (0.081 if pc.m == "crowned_t" else 0.15)), "h": s * 0.085, "rot": 0.0, "cyl": _sw * 1.1}
		_: # clavícula
			var h := s * 0.019
			return {"c": Vector2(_hc.x + sx * _sw * 0.38, _ynotch + s * 0.05), "h": h, "rot": sx * 0.13, "cyl": _sw * 1.1, "asp": _sw * 0.26 / h}


## Desenha uma peça: a tinta multiplica a pele já iluminada (o brilho e a sombra do corpo passam
## por ela), espalha um pouco embaixo da pele, desbota e azula com os anos.
func _ink_piece(pc: Dictionary) -> void:
	if pc.has("cm"):
		return  # a gravura do catálogo só existe no retrato de estúdio e no corpo 3D
	var fr := _ink_frame(pc)
	var c: Vector2 = fr["c"]
	var h: float = fr["h"] * float(pc.get("scale", 1.0))
	if h * 2.0 < 7.0:
		return
	var rot: float = fr["rot"]
	var zone := String(pc["z"])
	var asp: float = float(InkArt.ZONE_ASP.get(zone, 1.0))
	var piece := pc.duplicate()
	if fr.has("asp"):
		# A largura real do lugar manda no desenho (o peito largo de um pesado cabe mais letras)
		asp = clampf(float(fr["asp"]), 1.0, 8.0)
		piece["asp"] = asp
	var items := InkArt.motif(piece)
	var fade: float = float(pc.get("fade", 0.2))
	var dark := clampf(float(_f.get("skin_i", 3.0)) / 9.0, 0.0, 1.0)
	var strength := (0.88 - 0.28 * fade) * (1.0 - 0.18 * dark)
	var proj := func(v: Vector2) -> Vector2:
		var q := v * h
		if fr.has("bulge"):
			var vv := v / maxf(1.0, asp)
			q *= 1.0 - 0.16 * minf(vv.length_squared(), 1.6)
		var p := c + q.rotated(rot)
		if fr.has("cyl"):
			var R: float = fr["cyl"]
			var cx := _hc.x
			var ax := clampf((p.x - cx) / R, -1.45, 1.45)
			p.x = cx + R * sin(ax)
		return p
	var mask := func(p: Vector2) -> float:
		if not cutout and not _inside(p, 1.0):
			return 0.0
		if zone == "neck":
			return (1.0 - smoothstep(_nwt * 0.8, _nwt * 0.98, absf(p.x - _hc.x))) * smoothstep(_chin_y, _chin_y + _s * 0.02, p.y) * (1.0 - smoothstep(_ynb, _ynb + _s * 0.03, p.y))
		var ax := absf(p.x - _hc.x)
		var x_max := _tside[_tside.size() - 1].x - _hc.x
		return smoothstep(0.0, _s * 0.012, p.y - _torso_top_y(ax)) * (1.0 - smoothstep(x_max - _s * 0.02, x_max, ax))
	var inkcol := func(p: Vector2, ink: int, a: float) -> Color:
		var m := InkArt.pigment(ink, fade)
		var sk := _bare_col(p)
		return Color(sk.r * m.r, sk.g * m.g, sk.b * m.b, clampf(a, 0.0, 1.0) * float(mask.call(p)))
	for it: Dictionary in items:
		match int(it["k"]):
			InkArt.BLOB:
				var o: Vector2 = it["o"]
				var rr: Vector2 = it["r"]
				var a := float(it["a"]) * 0.95 * strength
				var pts := PackedVector2Array([proj.call(o)])
				var cols := PackedColorArray([inkcol.call(pts[0], int(it["c"]), a)])
				var idx := PackedInt32Array()
				for i in 14:
					var ang := TAU * i / 14.0
					var q: Vector2 = proj.call(o + Vector2(cos(ang) * rr.x, sin(ang) * rr.y))
					pts.append(q)
					cols.append(Color(inkcol.call(q, int(it["c"]), 0.0)))
					idx.append_array([0, 1 + i, 1 + (i + 1) % 14])
				_r_tri(idx, pts, cols)
			InkArt.FILL:
				var src: PackedVector2Array = it["p"]
				var pts := PackedVector2Array()
				for v in src:
					pts.append(proj.call(v))
				var tri := Geometry2D.triangulate_polygon(pts)
				if tri.is_empty():
					continue
				var a := float(it["a"]) * 0.88 * strength
				if a <= 0.01:
					continue
				var cols := PackedColorArray()
				for i in pts.size():
					cols.append(inkcol.call(pts[i], int(it["c"]), a * InkArt.density(src[i])))
				_r_tri(tri, pts, cols)
				var ring := pts.duplicate()
				ring.append(pts[0])
				var ws := PackedFloat32Array()
				ws.resize(ring.size())
				ws.fill(0.0)
				_ink_ribbon(ring, ws, inkcol, int(it["c"]), a)
			_:
				var src: PackedVector2Array = it["p"]
				var pts := PackedVector2Array()
				for v in src:
					pts.append(proj.call(v))
				var ws: PackedFloat32Array = (it["w"] as PackedFloat32Array).duplicate()
				for i in ws.size():
					ws[i] *= h
				# Tinta que espalha um pouco embaixo da pele (mais nas antigas)
				var wide := ws.duplicate()
				for i in wide.size():
					wide[i] = wide[i] * 2.2 + 1.2
				_ink_ribbon(pts, wide, inkcol, int(it["c"]), (0.09 + 0.10 * fade) * strength)
				_ink_ribbon(pts, ws, inkcol, int(it["c"]), 0.83 * strength)


## Traço de largura variável como faixa de triângulos com 0,8 px de borda suave (o GLES3 não faz
## antisserrilhado em 2D). Abaixo de 0,8 px o traço afina na transparência, não na largura.
func _ink_ribbon(pts: PackedVector2Array, ws: PackedFloat32Array, inkcol: Callable, ink: int, a: float) -> void:
	var n := pts.size()
	if n < 2 or a <= 0.005:
		return
	var vs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in n:
		var d := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		if d.length_squared() < 0.0001:
			d = Vector2.RIGHT
		var nn := Vector2(-d.y, d.x).normalized()
		var w := ws[i] * 0.5
		var ai := a
		if w < 0.4:
			ai *= maxf(0.15, w / 0.4)
			w = 0.4
		var core: Color = inkcol.call(pts[i], ink, ai)
		var edge := Color(core, 0.0)
		vs.append_array([pts[i] + nn * (w + 0.8), pts[i] + nn * w, pts[i] - nn * w, pts[i] - nn * (w + 0.8)])
		cols.append_array([edge, core, core, edge])
		if i > 0:
			var b := (i - 1) * 4
			var q := i * 4
			for k in 3:
				idx.append_array([b + k, q + k, q + k + 1, b + k, q + k + 1, b + k + 1])
	_r_tri(idx, vs, cols)


static func _ink_on(sp: Dictionary, bg: Color) -> Color:
	for key in ["t", "c"]:
		var c := Color(String(sp.get(key, "#FFFFFF")))
		if absf(c.get_luminance() - bg.get_luminance()) > 0.35:
			return c
	return Color.WHITE if bg.get_luminance() < 0.55 else Color("#15171B")


func _placket(bot: Vector2, trim: Color, body_col: Color, buttons: int) -> void:
	var s := _s
	var pw := s * 0.016
	var plk := PackedVector2Array([bot + Vector2(-pw, -s * 0.004), bot + Vector2(pw, -s * 0.004), bot + Vector2(pw, s * 0.08), bot + Vector2(-pw, s * 0.08)])
	var pc := PackedColorArray()
	for i in plk.size():
		pc.append(_shade(trim, _cloth_lum(plk[i], bot.y)))
		plk[i] = _cl(plk[i])
	_r_polygon(plk, pc)
	for k in buttons:
		var bp := bot + Vector2(0, s * (0.015 + 0.025 * k))
		if _inside(bp, 2.0):
			_r_circle(bp, maxf(0.6, s * 0.005), body_col.lightened(0.25))


func _polo_collar(line: PackedVector2Array, trim: Color, body_col: Color) -> void:
	var s := _s
	var x0 := _hc.x
	var bot := line[line.size() / 2]
	# Carcela com botões
	var pw := s * 0.018
	var plk := PackedVector2Array([bot + Vector2(-pw, -s * 0.004), bot + Vector2(pw, -s * 0.004), bot + Vector2(pw, s * 0.1), bot + Vector2(-pw, s * 0.1)])
	var pc := PackedColorArray()
	for i in plk.size():
		pc.append(_shade(body_col, _cloth_lum(plk[i], bot.y) + 0.04))
		plk[i] = _cl(plk[i])
	_r_polygon(plk, pc)
	_r_line(_cl(bot + Vector2(pw, 0)), _cl(bot + Vector2(pw, s * 0.1)), Color(0, 0, 0, 0.18), maxf(0.6, s * 0.004), true)
	for k in 2:
		var bp := bot + Vector2(0, s * (0.03 + 0.045 * k))
		if _inside(bp, 2.0):
			_r_circle(bp, maxf(0.7, s * 0.006), trim.lightened(0.3))
	# Abas da gola dobradas sobre os ombros
	for sx: float in [-1.0, 1.0]:
		var a := Vector2(x0 + sx * _nwt * 0.97, _ynb - s * 0.05)
		var b := Vector2(x0 + sx * s * 0.004, bot.y + s * 0.004)
		var c := Vector2(x0 + sx * _nwt * 0.7, bot.y + s * 0.045)
		var d := Vector2(x0 + sx * _nwt * 1.5, _ynb + s * 0.012)
		var flap := PackedVector2Array([a, b.lerp(a, 0.02), b, c, d])
		var shadow := PackedVector2Array()
		for p in flap:
			shadow.append(_cl(p + Vector2(s * 0.004, s * 0.008)))
		_fill(shadow, Color(0, 0, 0, 0.22))
		var cols := PackedColorArray()
		for i in flap.size():
			flap[i] = _cl(flap[i])
			var lum := 1.02 - 0.2 * (flap[i].x - x0) / _sw - (0.12 if i == 0 else 0.0) + (0.05 if i == 3 else 0.0)
			cols.append(_shade(trim, lum))
		_r_polygon(flap, cols)
		var edge := PackedVector2Array([flap[2], flap[3], flap[4]])
		_r_polyline(edge, Color(trim.darkened(0.45), 0.7), maxf(0.6, s * 0.005), true)


# ---------------------------------------------------------------------------
# Lutador: fundo de arena, tronco nu e top esportivo
# ---------------------------------------------------------------------------

## Fundo de arena: preto quente embaixo, o véu do refletor no alto atrás da cabeça, um resto das
## cores dos corners nas laterais e a grade do octógono desfocada ao fundo.
func _stage_background() -> void:
	var r := _rect
	var spot := Vector2(_hc.x - _fw * 0.2, r.position.y)
	var shader := func(p: Vector2) -> Color:
		var u := (p.x - r.position.x) / r.size.x
		var v := (p.y - r.position.y) / r.size.y
		# Fundo de estúdio (1.37.0): quase preto e neutro, com um halo cinza atrás da cabeça e os
		# cantos caindo no preto (o azulado de antes parecia ilustração)
		var col := Color(0.035, 0.035, 0.04)
		var du := (p.x - spot.x + r.size.x * 0.22) / (r.size.x * 0.6)
		var haze := 0.3 * exp(-du * du * 1.4) * pow(clampf(1.0 - v, 0.0, 1.0), 1.2)
		col = col.lerp(Color(0.36, 0.37, 0.4), haze)
		var cu := (u - 0.5) * 2.0
		return col.darkened(0.3 * smoothstep(0.55, 1.0, v) + 0.25 * smoothstep(0.5, 1.0, absf(cu)))
	_rect_mesh(r, 8 if _s < 120.0 else 14, 8 if _s < 120.0 else 14, shader)
	if _s < 70.0:
		return
	# Brilho do refletor atrás da cabeça
	var glow := _hc + Vector2(-_fw * 0.1, -_fh * 0.55)
	_radial(glow, _ellipse(glow, _fw * 2.3, _fh * 1.7, 28), 4, func(_p: Vector2, t: float, _i: int) -> Color:
		return Color(0.95, 0.95, 1.0, 0.07 * (1.0 - smoothstep(0.0, 1.0, t))))


## Malha retangular com cor por vértice.
func _rect_mesh(r: Rect2, nu: int, nv: int, shader: Callable) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for j in nv + 1:
		for i in nu + 1:
			var p := r.position + Vector2(r.size.x * i / nu, r.size.y * j / nv)
			pts.append(p)
			cols.append(shader.call(p))
	var row := nu + 1
	for j in nv:
		for i in nu:
			var a := j * row + i
			idx.append_array([a, a + row, a + row + 1, a, a + row + 1, a + 1])
	_r_tri(idx, pts, cols)


## Segmento a-b recortado pelo retângulo (Liang–Barsky); vazio se ficar todo fora.
static func _clip_segment(a: Vector2, b: Vector2, r: Rect2) -> PackedVector2Array:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for pq: Array in [[-d.x, a.x - r.position.x], [d.x, r.end.x - a.x], [-d.y, a.y - r.position.y], [d.y, r.end.y - a.y]]:
		var pp: float = pq[0]
		var qq: float = pq[1]
		if absf(pp) < 0.000001:
			if qq < 0.0:
				return PackedVector2Array()
			continue
		var t := qq / pp
		if pp < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
		if t0 > t1:
			return PackedVector2Array()
	return PackedVector2Array([a + d * t0, a + d * t1])


var _tside := PackedVector2Array() # lado direito do tronco (pescoço → ombro → braço)
var _tbot := 0.0 # base do retrato


## Altura da borda de cima do tronco na distância `ax` do meio (a partir do contorno lateral).
func _torso_top_y(ax: float) -> float:
	var x := _hc.x + ax
	if x <= _tside[0].x:
		return _tside[0].y
	for i in range(1, _tside.size()):
		var a := _tside[i - 1]
		var b := _tside[i]
		if x <= b.x:
			if b.x - a.x < 0.0001:
				return a.y
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return _tside[_tside.size() - 1].y


## Malha do tronco em colunas: cada coluna vai da borda de cima do tronco até a base do retrato,
## com colunas extras nos pontos do contorno (o pescoço e o ombro ficam com a borda certa).
## `x_max` limita a largura (o top cobre só a frente); `top_fn(ax)` pode trocar a borda de cima.
func _column_mesh(x_max: float, nu: int, nv: int, top_fn: Callable, shader: Callable) -> Array:
	var xs := PackedFloat32Array()
	for i in nu + 1:
		xs.append(-x_max + 2.0 * x_max * i / nu)
	for q in _tside:
		var ax := q.x - _hc.x
		if ax < x_max and ax > 0.0:
			xs.append(ax)
			xs.append(-ax)
	xs.sort()
	var cols_x := PackedFloat32Array()
	for x in xs:
		if cols_x.is_empty() or x - cols_x[cols_x.size() - 1] > 0.25:
			cols_x.append(x)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var row := nv + 1
	for x in cols_x:
		var y0: float = top_fn.call(absf(x))
		for j in row:
			var p := Vector2(_hc.x + x, lerpf(y0, _tbot, float(j) / nv))
			pts.append(p)
			cols.append(shader.call(p))
	for i in cols_x.size() - 1:
		for j in nv:
			var a := i * row + j
			var b := (i + 1) * row + j
			if cols[a].a + cols[a + 1].a + cols[b].a + cols[b + 1].a < 0.004:
				continue
			idx.append_array([a, b, b + 1, a, b + 1, a + 1])
	var m := [idx, pts, cols]
	_emit(m)
	return m


## Inclinação de um volume (músculo) em forma de gota: devolve o quanto a normal vira em x e y.
## `c` e `r` em pixels; `amp` é a inclinação nas encostas (0 plano, ~0,6 bem marcado).
static func _bump(q: Vector2, c: Vector2, r: Vector2, amp: float) -> Vector2:
	var d := Vector2((q.x - c.x) / r.x, (q.y - c.y) / r.y)
	var e := exp(-d.dot(d))
	return Vector2(d.x, d.y) * 2.0 * amp * e


## Geometria do corpo de lutador sobre a do busto: trapézio mais alto e ombros mais largos com o
## músculo, ombros estreitos e sem trapézio saltado nas mulheres.
func _fight_body_setup() -> void:
	var f := _f
	var s := _s
	var mus: float = float(f.get("muscle", 0.6))
	var build: float = float(f.get("build", 0.5))
	# O trapézio desce do pescoço até o ombro (nos pesados e musculosos ele sobe mais)
	# 1.75: ombros das fotos de rosto do UFC. De um deltoide ao outro dá perto de 3,3 larguras do
	# rosto nos homens e 2,8 nelas (eram 2,4 e 2,2: busto de ombro estreito, todo dentro do quadro,
	# com o peito inteiro embaixo); os ombros saem pelos cantos de baixo e o trapézio desce mais
	# até eles, em pirâmide.
	if bool(f.get("fem", false)):
		_ynb -= s * 0.022
		_ynotch -= s * 0.018
		_sw = s * (0.419 + 0.082 * build + 0.027 * mus)
		_ysp = _ynb + s * 0.12
	else:
		# Mosca seco e estreito até o pesado de ombro largo; o trapézio de wrestler sobe o ombro.
		var trap: float = float(f.get("trap", 0.0))
		var bf: float = float(f.get("body_fat", 0.15))
		_sw = s * (0.5 + 0.14 * build + 0.045 * mus + 0.02 * trap + 0.03 * maxf(0.0, bf - 0.25)) # 1.60: ombro de atleta (o mais estreito parecia ombro caído)
		_ysp = _ynb + s * (0.125 - 0.03 * build * mus - 0.028 * trap)
	# A base do pescoço alarga antes do trapézio, em especial nos pesos pesados.
	_ynb -= s * 0.015
	_ynotch -= s * 0.006
	_ysp -= s * (0.029 + 0.018 * mus)
	# A fúrcula fica acima do começo do peitoral mesmo no corte
	# curto da ficha. Já o deltoide sobe com a massa de cada atleta.
	_ynotch -= s * (0.012 + 0.006 * mus)
	_sw *= 0.978 + 0.048 * (build - 0.5)
	_ysp += s * float(f.anatomy.slope) * 0.34
	_sw *= 0.91 if not bool(f.get("fem", false)) else 0.97
	_sw *= float(f.anatomy.shoulders) * (0.67 + 0.19 * float(f.anatomy.delts) + 0.14 * float(f.anatomy.lats))
	if cutout:
		# Na imagem recortada o contorno externo do deltoide precisa caber
		# inteiro. A foto retangular pode avançar para fora do quadro.
		_sw = s * clampf(0.392 + 0.589 * (_sw / s - 0.5), 0.337, 0.456)
	_tside = _torso_side(0.0, true)
	_tbot = _c.y + s * 0.56


## Tronco nu (homens) ou colo, ombros e braços com o top esportivo (mulheres).
func _fight_body() -> void:
	var s := _s
	_fight_body_setup()
	var big := s >= 90.0
	var x_max := _tside[_tside.size() - 1].x - _hc.x
	# Linhas bastantes para as clavículas e a base do pescoço saírem iguais em todas as colunas
	# (com poucas, as colunas do pescoço, mais compridas, desenhavam um retângulo no colo)
	var m := _column_mesh(x_max, (52 if s >= 140.0 else 40) if big else 18, (48 if s >= 140.0 else 30) if big else 14, _torso_top_y, _bare_col)
	var fem: bool = bool(_f.get("fem", false))
	var uv := PackedVector2Array()
	var tints := PackedColorArray()
	var body_row := Rig2D.physique_row(_f)
	for p: Vector2 in m[1]:
		var side := (p.x - _hc.x) / maxf(1.0, _sw)
		var v := (p.y - _ynotch) / (_s * 0.65)
		uv.append(Vector2((0.5 + 127.0 * clampf(side * 0.48 + 0.5, 0, 1)) / 896.0,
			(0.5 + 192.0 * body_row + 191.0 * clampf(v + 0.14, 0, 1)) / BODY_PLATE.get_height()))
		var alpha := smoothstep(-0.13, 0.06, v) * (1.0 - smoothstep(0.78, 1.08, absf(side)))
		var exposure := minf(1.21, 0.94 / maxf(0.01, _skin.r))
		# Placa de anatomia mais leve (1.28.5): forte, as dobras dela viravam faixas retas no peito
		tints.append(Color(_skin.r * exposure, _skin.g * exposure, _skin.b * exposure, alpha * 0.092))
	_r_tex_tri(m[0], m[1], tints, uv, BODY_PLATE)
	if _s >= DETAIL_MIN:
		_detail(m, _planar_uvs(m[1], "skin_pores", DETAIL_DENS * 0.91, _detail_off(33)), "skin_pores", 0.121)
		if s >= 174.0:
			_shoulder_detail()
	if not fem:
		_chest_hair(m)
	_aa_edge(_tside, _bare_col)
	_aa_edge(_mirror(_tside, _hc.x), _bare_col)
	_clavicles()
	_neck_tattoo()
	_body_tattoos()
	if fem:
		_sports_bra()
	elif s >= 70.0:
		_nipples()


## O painel reflete em pontos na pele do ombro, interrompido pelos
## poros e por pequenas variações de pigmentação. Tudo na mesma malha.
func _shoulder_detail() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f.ink_seed), "pele do ombro"])
	var gloss := clampf(float(_f.get("skin_gloss", 1.0)), 0.49, 1.36)
	var bright := Color("#FFF1E4")
	var pigment := _skin.darkened(0.68)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	for sx: float in [-1.0, 1.0]:
		for i in 173:
			var u := rng.randf_range(0.046, 1.0)
			var top := _torso_top_y(_sw * u) + 0.006 * _s
			var low := minf(_tbot, _ynotch + _s * 0.225)
			if top >= low:
				continue
			var p := Vector2(_hc.x + sx * _sw * u, lerpf(top, low, rng.randf()))
			var v := (p.y - _ynotch) / _s
			var lit := _g2(u - 0.786, v - 0.036, 0.257, 0.081) + 0.633 * _g2(u - 0.39, v - 0.074 + 0.036 * u, 0.196, 0.063)
			var light := i % 3 != 0
			var alpha := rng.randf_range(0.06, 0.239) * (lit * gloss if light else 0.713)
			if alpha < 0.026:
				continue
			var tint := bright if light else pigment
			var r := _s * rng.randf_range(0.0017, 0.0042)
			var axis := Vector2(1.0, sx * (0.5 * u - 0.183)) * r
			var up := axis.orthogonal() * rng.randf_range(0.481, 0.94)
			var n := pts.size()
			pts.append_array([p + axis, p + up, p - axis, p - up, p])
			var clear := Color(tint, 0.0)
			cols.append_array([clear, clear, clear, clear, Color(tint, alpha)])
			indices.append_array([n, n+1, n+4, n+1, n+2, n+4, n+2, n+3, n+4, n+3, n, n+4])
	if not indices.is_empty():
		_r_tri(indices, pts, cols)


## Clavículas por cima da pele do tronco: o osso pega a luz de cima e faz sombra logo abaixo.
## Somem com a gordura e ficam mais leves nas mulheres.
func _clavicles() -> void:
	var s := _s
	if s < 70.0:
		return
	var bf: float = float(_f.get("body_fat", 0.15))
	var k := clampf(1.0 - bf * 1.91, 0.15, 1.0) * (0.81 + 0.66 * AthleteAnatomy.definition(_f)) * (0.795 if bool(_f.get("fem", false)) else 1.0)
	var lightc := _shade(_skin, 1.29).lerp(Color("#FFEDDE"), 0.169)
	var darkc := _shade(_skin, 0.32)
	# 1.28.5: a clavícula sobe um pouco para fora (em S suave) e a sombra fica em cima dela, na
	# cavidade entre o osso e o trapézio; embaixo só um toque perto do esterno. A faixa escura reta
	# por baixo atravessava o peito de um lado ao outro.
	for sx: float in [-1.0, 1.0]:
		var hol := PackedVector2Array()
		var top := PackedVector2Array()
		var mid := PackedVector2Array()
		var bot := PackedVector2Array()
		for i in 13:
			var u := float(i) / 12.0
			var ax := lerpf(s * 0.025, _sw * 0.74, u)
			var cy := _ynotch - s * 0.002 - s * 0.039 * u + s * 0.012 * sin(u * TAU)
			if _drawn_card:
				cy -= s * (0.014 * u + 0.006 * sin(u * PI))
			cy += s * u * (0.27 * float(_f.anatomy.slope) + sx * float(_f.get("asym", 0.0)) * 0.01)
			# perto do ombro o osso acompanha o alto do tronco (não sai para o fundo)
			cy = maxf(cy, _torso_top_y(ax) + s * 0.06 * smoothstep(0.3, 1.0, u))
			var x := _hc.x + sx * ax
			hol.append(Vector2(x, cy - s * 0.048))
			top.append(Vector2(x, cy - s * 0.012))
			mid.append(Vector2(x, cy + s * 0.01))
			bot.append(Vector2(x, cy + s * 0.034))
		var lit := 1.0 if sx < 0.0 else 0.75
		if _drawn_card:
			lit *= 0.68
		# cavidade acima da clavícula, mais funda no terço do meio (só dentro do tronco)
		_strip(hol, top, 4, func(p: Vector2, t: float, w: float) -> Color:
			var ty := _torso_top_y(absf(p.x - _hc.x))
			var inside := smoothstep(ty + s * 0.008, ty + s * 0.035, p.y)
			return Color(darkc, 0.363 * k * inside * sin(PI * w) * smoothstep(0.15, 0.4, t) * (1.0 - smoothstep(0.6, 0.9, t))))
		_strip(top, mid, 4, func(p: Vector2, t: float, w: float) -> Color:
			var inside := smoothstep(_torso_top_y(absf(p.x - _hc.x)) + s * 0.008, _torso_top_y(absf(p.x - _hc.x)) + s * 0.035, p.y)
			return Color(lightc, inside * 0.426 * k * lit * sin(PI * w) * smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.7, 1.0, t))))
		_strip(mid, bot, 4, func(p: Vector2, t: float, w: float) -> Color:
			var inside := smoothstep(_torso_top_y(absf(p.x - _hc.x)) + s * 0.008, _torso_top_y(absf(p.x - _hc.x)) + s * 0.035, p.y)
			return Color(darkc, inside * 0.202 * k * sin(PI * w) * smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.2, 0.5, t))))


## Pele do tronco sob a luz de cima: cilindro do tronco, trapézio voltado para cima, deltoides,
## peitorais com a dobra de baixo marcada, esterno, clavículas e a dobra da axila separando o braço.
## A definição cai com a gordura corporal (pesados mais lisos, leves secos do corte de peso).
func _bare_col(p: Vector2) -> Color:
	var f := _f
	var s := _s
	var x := p.x - _hc.x
	var ax := absf(x)
	var sx := 1.0 if x >= 0.0 else -1.0
	var y := p.y
	var neck := _skin_torso_col(p)
	# Passagem larga do pescoço para o colo (estreita, marcava uma faixa reta na base do pescoço)
	var join := _ynb + s * (0.001 - 0.089 * smoothstep(_nwt * 0.21, _nwt * 1.47, ax))
	var w_body := smoothstep(join - s * 0.065, join + s * 0.091, y)
	if w_body <= 0.0:
		return neck
	var fem: bool = bool(f.get("fem", false))
	var mus: float = float(f.get("muscle", 0.6))
	var bf: float = float(f.get("body_fat", 0.15))
	var defn := clampf(0.085 + AthleteAnatomy.definition(f) * 0.886, 0.12, 1.0) * (0.681 if fem else 1.0)
	var X := x / _sw
	var aX := absf(X)
	var Y := (y - _ynotch) / s
	var q := Vector2(x, y)
	# Normal: cilindro achatado (as laterais viram para fora)
	var nx := clampf(X, -1.1, 1.1) * 0.7
	var ny := 0.04
	# Trapézio: rampa do pescoço até o ombro, voltada para cima
	var trap := (1.0 - smoothstep(_ynb - s * 0.02, _ysp + s * 0.05, y)) * smoothstep(_nwt * 0.55, _nwt * 1.7, ax) * (1.0 - smoothstep(_sw * 0.62, _sw * 0.92, ax))
	ny -= (0.809 if not fem else 0.648) * trap * (0.7 + 0.3 * mus)
	nx += sx * 0.18 * trap
	# Deltoides
	var dc := Vector2(sx * _sw * 0.869, _ysp + s * (0.043 + 0.015 * mus))
	# (1.53: deltoide e peitoral com um pouco mais de volume nos secos e musculosos)
	var dg := _bump(q, dc, Vector2(_sw * 0.213, s * 0.109) * (0.93 + 0.17 * mus), (0.892 if not fem else 0.734) * (0.58 + 0.48 * mus) * float(f.anatomy.delts))
	nx += dg.x
	ny += dg.y
	# Peitorais (homens) ou o volume do busto por baixo do top (mulheres: só a parte de cima aparece)
	# A fibra clavicular converge para a cabeça do úmero. Aproximar
	# sua inserção do ombro evita duas saliências circulares no peito.
	var fan := smoothstep(0.219, 0.758, aX)
	var pc := Vector2(sx * _sw * 0.374, _ynotch + s * ((0.171 + 0.061 * bf if not fem else 0.239) - 0.087 * fan))
	var bust: float = float(f.get("bust", 0.5))
	var strength := 0.698 * float(f.anatomy.pecs) * (0.331 + 0.742 * defn) if not fem else 0.108 + 0.108 * bust
	var pg := _bump(q, pc, Vector2(_sw * 0.441, s * (0.166 if not fem else 0.146)), strength)
	nx += pg.x
	ny += pg.y * (1.045 if not fem else 0.74)
	# Braço: cilindro próprio além da axila
	var apex := float(f.anatomy.get("bicep_peak", 0.0))
	var biceps := float(f.anatomy.biceps)
	var arm_x := _sw * (0.86 + 0.05 * clampf(Y / 0.3, 0.0, 1.0))
	# A curva externa do deltoide converge para a porção longa do
	# bíceps. Os volumes têm a mesma inserção da ficha e da luta.
	var cap_line := _ysp + s * (0.127 - apex * 0.10)
	var arm_cap := _bump(q, Vector2(sx * _sw * 0.828, cap_line), Vector2(_sw * 0.116, s * 0.068), 0.45 * biceps * defn)
	nx += arm_cap.x
	ny += arm_cap.y
	var arm := smoothstep(arm_x - s * 0.045, arm_x + s * 0.035, ax) * smoothstep(_ysp, _ysp + s * 0.08, y)
	nx = lerpf(nx, sx * clampf((ax - arm_x) / (_sw * 0.24), -0.2, 1.0) * 0.95, arm * 0.8)
	var nrm := Vector3(nx, ny, 1.0).normalized()
	var l := LIGHT.normalized()
	var diff := clampf((nrm.dot(l) + 0.25) / 1.25, 0.0, 1.0)
	var lum := AMBIENT + KEY * diff
	# O refletor fica em cima: o peito escurece para baixo
	lum -= 0.1 * smoothstep(0.0, 0.4, Y) # 1.41.0: era 0,3 (o peito ficava bem mais escuro que o rosto); 1.75: 0,1, luz de estúdio por igual como nas fotos do UFC
	# 1.37.0: luz de foto oficial, da frente: o tronco cai para os lados antes do recorte (chapado,
	# o peito ficava mais claro que o rosto)
	lum *= 0.946 - 0.231 * smoothstep(0.449, 1.072, aX)
	# Alto do trapézio e do peitoral pegam a luz
	lum += 0.15 * trap * mus
	# O pescoço projeta sombra junto ao trapézio e o esterno fica
	# entre as duas inserções musculares na base da clavícula.
	var hollow := _g2(aX - 0.297, Y + 0.055 * aX - 0.014 * sin(9.7 * aX), 0.164, 0.063)
	lum -= (0.053 + 0.096 * defn) * hollow
	lum += (0.018 + 0.042 * defn) * _g2(aX - 0.27, Y - 0.047 + 0.04 * aX - 0.009 * sin(aX * 9.1), 0.155, 0.021)
	lum -= (0.09 + 0.18 * defn) * _g2(aX, Y - 0.02, 0.056, 0.041)
	# Sulco entre peitoral e ombro, com a luz da clavícula no lado interno.
	var groove := aX - (0.578 + 0.203 * smoothstep(-0.02, 0.216, Y) + 0.11 * (float(f.anatomy.pecs) - 1.0))
	var insertion := smoothstep(-0.034, 0.063, Y) * (1.0 - smoothstep(0.19, 0.32, Y))
	lum += (0.285 + 0.755 * defn) * insertion * (0.108 * _g(groove + 0.078, 0.073) - 0.244 * _g(groove, 0.044))
	# O feixe superior segue a inclinação da clavícula. A direção
	# muda perto do ombro e sobe até a inserção distal no úmero.
	var band := Y - 0.116 + 0.095 * fan
	var fibres := _g2(aX - 0.371, band, 0.271, 0.064)
	lum += (0.074 + 0.071 * defn) * fibres
	lum -= 0.043 * defn * _g2(aX - 0.404, band + 0.06 + 0.013 * cos(7.0 * aX), 0.186, 0.035)
	lum += 0.085 * defn * _g2(aX - 0.854, Y - 0.073 - 0.286 * (aX - 0.837), 0.072, 0.069)
	lum += 0.09 * smoothstep(0.73, 0.95, aX) * (1.0 - smoothstep(0.08, 0.28, Y))
	# 1.58: o vinco onde o trapézio encontra o pescoço (a sombra do lado do pescoço desce até o ombro)
	lum -= 0.1 * defn * _g(ax - _nwt * 1.05, s * 0.018) * (1.0 - smoothstep(_ynb - s * 0.03, _ynb + s * 0.06, y))
	# 1.58: a bola do deltoide pega a luz em cima e faz sombra embaixo, separando o ombro do braço
	lum += 0.08 * defn * _g2(ax - _sw * 0.88, y - (_ysp + s * 0.01), _sw * 0.11, s * 0.04)
	lum -= 0.08 * defn * _g2(ax - _sw * 0.92, y - (_ysp + s * 0.14), _sw * 0.12, s * 0.035)
	if not fem:
		# 1.60: a parte de cima do peitoral acende em leque a partir da clavícula e o feixe de fora
		# (perto da axila) fecha, que é o que mostra o peito num busto cortado alto
		lum += 0.091 * defn * _g2(absf(x) - _sw * 0.36, y - (_ynotch + s * 0.1), _sw * 0.24, s * 0.055)
		lum -= 0.07 * defn * _g2(absf(x) - _sw * 0.66, y - (_ynotch + s * 0.2), _sw * 0.09, s * 0.07)
	# Sombra da cabeça e do queixo no colo
	lum -= 0.1 * _g2(x / (s * 0.18), (y - _ynb) / (s * 0.05), 1.0, 1.0)
	# Fúrcula
	lum -= 0.12 * _g2(x / (s * 0.022), (y - _ynotch) / (s * 0.014), 1.0, 1.0)
	if not fem:
		# Dobra de baixo do peitoral (no pé do retrato; fora do quadro no enquadramento padrão)
		var t := clampf(aX / 0.82, 0.0, 1.0)
		var yl := _ynotch + s * (0.34 + 0.03 * bf + 0.05 * sin(t * PI * 0.9) - 0.08 * smoothstep(0.7, 1.0, t))
		var under := _g(y - yl - s * 0.02, s * (0.03 + 0.015 * bf)) * smoothstep(0.03, 0.12, aX) * (1.0 - smoothstep(0.8, 0.95, aX))
		lum -= 0.107 * defn * under
		# Sulco do esterno, entre os peitorais
		lum -= 0.111 * defn * _g(x, s * 0.016) * smoothstep(_ynotch + s * 0.04, _ynotch + s * 0.12, y)
	# Axila: o braço se separa do tronco
	var crease := _g(ax - arm_x + s * 0.023, s * 0.019) * smoothstep(_ysp + s * 0.056, _ysp + s * 0.147, y)
	lum -= 0.099 * crease
	lum += 0.102 * _g2(aX - 0.82, Y - 0.154, 0.184, 0.086)
	# Brilho de suor no alto dos ombros, do trapézio e dos peitorais
	var h := (l + Vector3(0, 0, 1)).normalized()
	var broad := pow(maxf(0.0, nrm.dot(h)), 17.0)
	var gloss := float(f.get("skin_gloss", 1.0))
	var spec := (broad * 0.061 + broad * broad * broad * 0.078 * gloss) * SHEEN * (0.5 + 0.5 * mus) * (1.0 - bf * 0.6)
	if lum > _lum_knee:
		var room := _lum_top - _lum_knee
		lum = _lum_knee + room * (1.0 - exp(-(lum - _lum_knee) / room))
	# O refletor lateral atravessa o trapézio e termina na inserção do braço.
	var slope := Y - 0.046 * aX
	var shoulder_light := _g2(aX - 0.73, slope - 0.008, 0.275, 0.054)
	var cleft := _g(aX, 0.049) * smoothstep(0.025, 0.175, Y)
	lum *= 1.047 - 0.348 * smoothstep(-0.51, 0.72, X) - (0.047 if fem else 0.097) * cleft * defn
	spec += (0.059 + 0.088 * defn) * shoulder_light
	spec += 0.169 * gloss * _g2(aX - 0.786, slope - 0.004, 0.107, 0.029)
	spec += 0.063 * gloss * fibres * (1.0 - smoothstep(-0.186, 0.24, X))
	var col := _shade(_skin, lum * 1.02) # 1.41.0: era 0,92 (tronco mais apagado que o rosto); 1.53: 0,98
	col = col.lerp(Color(0.8, 0.35, 0.3), 0.03 + 0.03 * float(f["rosy"]))
	col = col.lerp(Color("#FFE3CB"), minf(0.386, 1.493 * spec))
	# Recorte dos corners nas laterais dos ombros e dos braços
	# (1.58: era 0,72: o contorno claro dos ombros parecia um brilho de vidro em volta do busto)
	var rim := smoothstep(0.895, 1.053, aX) * (1.0 - smoothstep(0.045, 0.316, Y) * 0.674)
	col = _rim_add(col, sx, 0.456 * rim)
	col = col.lerp(Color("#B7D2F1") if sx > 0.0 else Color("#FFE1C3"), rim * rim * (0.25 if sx > 0.0 else 0.12))
	return neck.lerp(col, w_body)


## Tatuagens do tronco (`body_tat` 1 a 3: um ombro; ombro e peito; manga fechada), com os desenhos
## do InkArt espalhados por ombro, peitoral, peito, esterno e clavícula (ver InkArt.pieces).
func _body_tattoos() -> void:
	if _s < 50.0:
		return
	for pc: Dictionary in _ink_pieces():
		if String(pc["z"]) in ["clav", "pec", "chest", "sternum", "delt", "sleeve"]:
			_ink_piece(pc)


## Pelos do peito (genética da barba): densos no meio do peito e entre os peitorais.
func _chest_hair(m: Array) -> void:
	var f := _f
	var amount := AthleteAnatomy.chest_hair(f) * 0.63
	if amount <= 0.05 or _s < DETAIL_MIN:
		return
	var pts: PackedVector2Array = m[1]
	var alphas := PackedFloat32Array()
	alphas.resize(pts.size())
	for i in pts.size():
		var p := pts[i]
		var x := (p.x - _hc.x) / _sw
		var yy := (p.y - _ynotch) / _s
		var center := _g(x, 0.22) * smoothstep(0.08, 0.2, yy)
		var upper := _g2(absf(x) - 0.3, yy - 0.24, 0.22, 0.08) * 0.5
		alphas[i] = clampf((center + upper) * amount * 1.4, 0.0, 0.45)
	var col := (f["beard_col"] as Color).darkened(0.1)
	var tint := PackedColorArray()
	tint.resize(pts.size())
	for i in pts.size():
		tint[i] = Color(col, 1.0)
	var hm := [m[0], pts, tint]
	_detail(hm, _planar_uvs(pts, "beard_stubble", BEARD_DENS * 0.8, _detail_off(11)), "beard_stubble", 0.9, alphas)


## Mamilos: um pouco acima da dobra do peitoral, mais escuros que a pele.
func _nipples() -> void:
	var s := _s
	var bf: float = float(_f.get("body_fat", 0.15))
	var y := _ynotch + s * (0.31 + 0.03 * bf)
	if y + s * 0.03 > _rect.end.y and _fm:
		return
	var col := _skin.darkened(0.28).lerp(Color(0.55, 0.3, 0.26), 0.25)
	for sx: float in [-1.0, 1.0]:
		var c := Vector2(_hc.x + sx * _sw * 0.47, y)
		_soft_spot(c, s * 0.017, s * 0.014, Color(col, 0.55))
		_soft_spot(c, s * 0.006, s * 0.006, Color(col.darkened(0.2), 0.5))


## Top esportivo: decote em U, alças largas por cima do trapézio, o volume do busto na luz de cima
## e um friso na cor da organização na borda.
func _sports_bra() -> void:
	var s := _s
	var bust: float = float(_f.get("bust", 0.5))
	var x_max := _sw * 0.86
	var top_fn := func(ax: float) -> float:
		var X := ax / _sw
		# Uma peça contínua do recorte frontal até a cava. As alças
		# acompanham a curva do trapézio, mesmo em ombros mais baixos.
		var collar := 0.13 + 0.012 * bust
		var yt := _ynotch + s * (collar - 0.103 * pow(minf(X / 0.437, 1.0), 2.1))
		if X >= 0.436:
			yt = _ynotch + s * (collar - 0.103 + 0.239 * pow(maxf(0.0, (X - 0.551) / 0.309), 1.41))
		return maxf(yt, _torso_top_y(ax))
	var shade := func(p: Vector2) -> Color:
		var x := p.x - _hc.x
		# A mesma faixa de compressão da ficha. Tecido sob tensão
		# recebe um reflexo amplo de uma alça à outra.
		var nx := clampf(x / _sw, -1.0, 1.0) * 0.671
		var pg := _bump(Vector2(x, p.y), Vector2(0, _ynotch + s * 0.252), Vector2(_sw * 0.86, s * 0.154), 0.216 + 0.086 * bust)
		var nrm := Vector3(nx + pg.x, pg.y, 1.0).normalized()
		var diff := clampf((nrm.dot(LIGHT.normalized()) + 0.25) / 1.25, 0.0, 1.0)
		var lum := 0.45 + 0.7 * diff - 0.166 * smoothstep(0.08, 0.4, (p.y - _ynotch) / s)
		var u := absf(x) / _sw
		var seam := u - 0.557 + 0.444 * ((p.y - _ynotch) / s - 0.045)
		var c := _shade(gear_color.lightened(0.057), lum)
		c = c.lerp(Color("#0B0E18"), smoothstep(0.026, 0.129, seam) * 0.52)
		var sheen := pow(maxf(0.0, nrm.dot((LIGHT.normalized() + Vector3(0, 0, 1)).normalized())), 13.0) * 0.149
		var tuck := (p.y - _ynotch) / s + 0.284 * u - 0.296
		var pull := _g(tuck, 0.021) * _g(u - 0.462, 0.147)
		c = c.darkened(0.291 * _g(seam + 0.024, 0.014) + 0.225 * pull)
		return c.lerp(Color("#E1E9F7"), sheen + 0.069 * _g(seam, 0.02) + 0.057 * _g(tuck - 0.026, 0.018) * _g(u - 0.462, 0.133))
	# Encaixe da alça por baixo do painel de compressão.
	for sx: float in [-1.0, 1.0]:
		var inner := PackedVector2Array()
		var outer := PackedVector2Array()
		for k in 8:
			var t := k / 7.0
			var ax := _sw * lerpf(0.368, 0.583, t)
			var high := _torso_top_y(ax) - s * 0.001
			inner.append(Vector2(_hc.x + sx * ax, high))
			var low_x := _sw * lerpf(0.394, 0.611, t)
			outer.append(Vector2(_hc.x + sx * low_x, top_fn.call(low_x) + s * 0.015))
		_strip(inner, outer, 4, func(p: Vector2, t: float, w: float) -> Color:
			var glint := (1.0 - w) * (0.101 * sin(PI * t) - 0.034)
			var fabric: Color = shade.call(p)
			return fabric.lightened(maxf(0.0, glint)))
	_column_mesh(x_max, 36 if s >= 90.0 else 18, 18 if s >= 90.0 else 8, top_fn, shade)
	var edge := PackedVector2Array()
	for k in 33:
		var ax := _sw * lerpf(-0.409, 0.409, k / 32.0)
		edge.append(Vector2(_hc.x + ax, top_fn.call(absf(ax)) + s * 0.004))
	_r_polyline(edge, Color("#090D16", 0.57), maxf(1.5, s * 0.013), true)
	_r_polyline(edge, Color(gear_trim, 0.81), maxf(1.0, s * 0.006), true)


func _suit_body(layers: int) -> void:
	var s := _s
	var x0 := _hc.x
	var jacket := Color("#262A31")
	var shirt := Color("#E4E8EE")
	# Pescoço e colo
	_drape(_torso_top(0.0, true, PackedVector2Array()), layers, func(p: Vector2, _t: float, _w: float) -> Color:
		return _skin_torso_col(p))
	_skin_edges()
	# Camisa social (gola alta em volta do pescoço)
	var line := _neckline(3)
	var neck_low := line[line.size() / 2].y
	_drape(_torso_top(0.04, false, line), layers, func(p: Vector2, _t: float, _w: float) -> Color:
		return _shade(shirt, _cloth_lum(p, neck_low) + 0.06))
	# Gravata: nó e lâmina
	var ky := neck_low - s * 0.004
	var knot := PackedVector2Array([Vector2(x0 - s * 0.024, ky - s * 0.012), Vector2(x0 + s * 0.024, ky - s * 0.012), Vector2(x0 + s * 0.014, ky + s * 0.028), Vector2(x0 - s * 0.014, ky + s * 0.028)])
	var blade := PackedVector2Array([Vector2(x0 - s * 0.016, ky + s * 0.024), Vector2(x0 + s * 0.016, ky + s * 0.024), Vector2(x0 + s * 0.034, _c.y + s * 0.44), Vector2(x0, _c.y + s * 0.47), Vector2(x0 - s * 0.034, _c.y + s * 0.44)])
	var tie := trim_color.darkened(0.1)
	for k in 2:
		var poly: PackedVector2Array = blade if k == 0 else knot
		var cols := PackedColorArray()
		for i in poly.size():
			poly[i] = _cl(poly[i])
			cols.append(_shade(tie, 1.05 - 0.09 * (poly[i].x - x0) / (s * 0.03) - (0.15 if k == 0 and i < 2 else 0.0)))
		_r_polygon(poly, cols)
	_r_line(_cl(Vector2(x0 - s * 0.006, ky + s * 0.04)), _cl(Vector2(x0 + s * 0.004, _c.y + s * 0.42)), Color(1, 1, 1, 0.12), maxf(0.8, s * 0.006), true)
	# Pontas da gola da camisa
	for sx: float in [-1.0, 1.0]:
		var pt := PackedVector2Array([Vector2(x0 + sx * _nwt * 1.0, _ynb - s * 0.05), Vector2(x0 + sx * s * 0.022, ky + s * 0.008), Vector2(x0 + sx * _nwt * 0.55, ky + s * 0.05), Vector2(x0 + sx * _nwt * 1.28, _ynb + s * 0.0)])
		var sh := PackedVector2Array()
		for p in pt:
			sh.append(_cl(p + Vector2(s * 0.003, s * 0.007)))
		_fill(sh, Color(0, 0, 0, 0.18))
		var cols := PackedColorArray()
		for i in pt.size():
			pt[i] = _cl(pt[i])
			cols.append(_shade(shirt, 1.0 - 0.18 * (pt[i].x - x0) / _sw - (0.1 if i == 0 else 0.0)))
		_r_polygon(pt, cols)
		_r_polyline(PackedVector2Array([pt[1], pt[2], pt[3]]), Color(0.55, 0.58, 0.64, 0.6), maxf(0.6, s * 0.004), true)
	# Paletó: duas metades que deixam o V da camisa e da gravata
	var yb := _c.y + s * 0.56
	for sx: float in [-1.0, 1.0]:
		var side := _torso_side(0.3, false)
		var top := PackedVector2Array()
		var nv := 6
		var start := Vector2(x0 + _nwt * 1.12, _ynb + s * 0.002)
		for i in nv + 1:
			var q := float(i) / nv
			top.append(Vector2(lerpf(x0 + s * 0.05, start.x, pow(q, 0.8)), lerpf(yb - s * 0.08, start.y, q)))
		top.reverse()
		var half := PackedVector2Array()
		for i in range(top.size() - 1, -1, -1):
			half.append(top[i])
		half.append_array(side)
		if sx < 0:
			half = _mirror(half, x0)
		_drape(half, layers, func(p: Vector2, _t: float, _w: float) -> Color:
			return _shade(jacket, _cloth_lum(p, neck_low) + 0.05))
		_aa_edge(side if sx > 0 else _mirror(side, x0), func(p: Vector2) -> Color:
			return _shade(jacket, _cloth_lum(p, neck_low) + 0.05))
		# Lapela
		var lap := PackedVector2Array([
			Vector2(x0 + sx * _nwt * 1.12, _ynb + s * 0.002), Vector2(x0 + sx * s * 0.05, yb - s * 0.08),
			Vector2(x0 + sx * s * 0.1, yb - s * 0.12), Vector2(x0 + sx * _sw * 0.42, _ynb + s * 0.075),
			Vector2(x0 + sx * _sw * 0.36, _ynb + s * 0.055), Vector2(x0 + sx * _nwt * 1.55, _ynb + s * 0.012)])
		var cols := PackedColorArray()
		for i in lap.size():
			lap[i] = _cl(lap[i])
			cols.append(_shade(jacket, 1.1 - 0.25 * (lap[i].x - x0) / _sw))
		_r_polygon(lap, cols)
		_r_polyline(PackedVector2Array([lap[0], lap[1]]), Color(0, 0, 0, 0.35), maxf(0.7, s * 0.005), true)
		_r_polyline(PackedVector2Array([lap[2], lap[3], lap[4]]), Color(0, 0, 0, 0.3), maxf(0.6, s * 0.004), true)


func _ears() -> void:
	var f := _f
	var er: float = f["ear"]
	var out: float = f["ear_out"]
	var lobe: float = float(f.get("lobe", 1.0))
	var pointy: float = float(f.get("ear_top", 0.0))
	var swelling := clampf(float(f.get("cauli", 0.0)), 0.0, 1.0)
	var asym: float = float(f["asym"])
	for sx: float in [-1.0, 1.0]:
		var ek := er * (1.0 + sx * asym * 0.03)
		var cauli := swelling * (0.81 + 0.19 * sx * sin(float(int(f.texture_seed) % 53)))
		# O topo da hélice se alinha à sobrancelha e o lóbulo termina
		# próximo da base do nariz, inclusive em rostos compridos.
		var upper := _E - 0.155
		var ec := _px(sx * (float(f["cheek_w"]) * 0.972 + out * 0.061), (upper + _N) * 0.42)
		var ew := _fw * (0.149 + out * 0.04) * lerpf(1.0, ek, 0.78) * lerpf(1.0, float(f.get("ear_width", 1.0)), 0.72) * (1.0 + cauli * 0.12)
		var eh := _fh * clampf((_N - upper) * 0.46, 0.219, 0.27) * lerpf(1.0, ek, 0.46) * lerpf(1.0, float(f.get("ear_height", 1.0)), 0.64) * (1.0 - cauli * 0.1)
		var rotation := float(f.get("ear_rotate", 0.0)) * sx
		var ep := func(x: float, y: float) -> Vector2:
			return ec + Vector2(x * ew * sx, y * eh).rotated(rotation)
		var pts := PackedVector2Array()
		var en := 20 if _s < 90.0 else 32
		for i in en:
			var a := TAU * i / en
			var y := sin(a)
			# Lóbulo solto (arredondado) ou preso (afina e cola no rosto)
			var bottom := lerpf(0.45, 0.7, lobe)
			var x := cos(a) * (0.8 if y > 0.2 else 1.0) * lerpf(1.0, bottom, clampf(y, 0.0, 1.0))
			x *= lerpf(1.0, float(f.get("ear_lobe_width", 1.0)), smoothstep(0.25, 0.9, y))
			x *= 1.0 + float(f.get("ear_top_full", 0.0)) * _g(y + 0.65, 0.35)
			if y > 0.4 and lobe < 0.5:
				y = lerpf(y, 0.4 + (y - 0.4) * 0.6, 1.0 - lobe)
			# Ponta no alto da orelha
			if pointy > 0.0 and y < -0.5 and cos(a) * sx > -0.2:
				y -= pointy * 0.06 * smoothstep(-0.5, -1.0, y)
			var bump := 1.0 + cauli * (0.04 * sin(a * 5.0 + 1.0) + 0.018 * sin(a * 9.0 + sx))
			x += sx * cauli * (0.163 * _g(y + 0.48, 0.31) + 0.061 * _g(y - 0.15, 0.24))
			pts.append(ec + Vector2(x * ew * bump, y * eh * bump).rotated(rotation))
		pts = _chaikin(pts,1)
		var lit := -sx
		var em := _radial(ec, pts, _rings(5 if _s >= 140.0 else 3), func(p: Vector2, t: float, _i: int) -> Color:
			var d := (p - ec).rotated(-rotation) / Vector2(ew, eh)
			# Com a luz por malha o rosto vira para a sombra na borda: a orelha, mais atrás, acompanha
			# 1.63 (do commit 16b38779 da lhakn5): um pouco mais baixa e escurecendo junto da cabeça (a
			# orelha clara e chapada ao lado da borda do rosto era metade da "cara de máscara")
			var lum := (0.66 if _ml and _s >= 50.0 else 0.8) + (0.08 if _ml and _s >= 50.0 else 0.1) * lit
			if _ml and _s >= 50.0:
				lum -= 0.12 * smoothstep(0.15, -0.75, d.x * sx)
			lum -= 0.22 * _g2(d.x + sx * 0.15, d.y + 0.05, 0.4, 0.45)
			lum += 0.19 * smoothstep(0.62, 0.94, t) * (1.0 if d.y < 0.3 else 0.3)
			# Orelha de lutador: cartilagem inchada, com caroços e sombras
			lum += cauli * (0.16 * sin(d.x * 9.0 + d.y * 7.0) + 0.1 * sin(d.y * 13.0 - d.x * 5.0)) * (1.0 - t * 0.6)
			var c := _shade(_skin, lum)
			var edge := smoothstep(0.24, 0.93, d.x * sx) * (1.0 - smoothstep(0.09, 0.79, d.y))
			c = c.lerp(Color("#FFE4BF") if sx < 0.0 else Color("#C3D5EF"), edge * (0.11 if sx < 0.0 else 0.25))
			return c.lerp(Color(0.85, 0.35, 0.3), 0.08 + 0.05 * float(f["rosy"])))
		_rim(em, pts.size())
		var lw := maxf(0.55, _s * 0.0025)
		if _s >= 115.0:
			# A concha visível de frente é estreita. A anti-hélice
			# esconde parte da abertura e recebe um reflexo do painel.
			var cavity := float(f.get("ear_concha", 1.0)) * (1.0 - 0.76 * cauli)
			var red := _skin.lerp(Color("#873A27"), 0.49)
			_soft_spot(ep.call(0.319, 0.077), ew * 0.45, eh * 0.383, Color(red.darkened(0.58), 0.55 * cavity))
			_soft_spot(ep.call(0.208, 0.141), ew * 0.235, eh * 0.201, Color(red.darkened(0.69), 0.77 * cavity))
			var roll := _bez(ep.call(0.237, 0.514), ep.call(0.806, 0.15), ep.call(0.335, -0.373), 11)
			_skin_band(roll, ew * 0.145, Color(_skin.lightened(0.24), 0.34 * cavity))
			var tragus := float(f.get("ear_tragus", 1.0))
			_soft_spot(ep.call(0.151, 0.213), ew * 0.247 * tragus, eh * 0.124, Color(_skin.lightened(0.22), 0.65 * cavity))
			_soft_spot(ep.call(0.344, 0.676), ew * 0.31, eh * 0.226, Color(_skin.lerp(Color("#FFD9B1"), 0.22), 0.36))
		if cauli > 0.0 and _s >= 60.0:
			# Na vista frontal só a borda externa do pavilhão aparece.
			# A cartilagem engrossa principalmente no terço superior.
			var fold := PackedVector2Array()
			var rim := PackedVector2Array()
			for i in 14:
				var a := lerpf(-1.33, 0.97, i / 13.0)
				var x := 0.785 * cos(a) + cauli * (0.06 * sin(a * 7.0 + sx) - 0.068) - 0.165 * smoothstep(0.09, 0.82, a)
				fold.append(ep.call(x, 0.84 * sin(a)))
				rim.append(ep.call(x + 0.102, 0.89 * sin(a)))
			var blush := _skin.lerp(Color("#994534"), 0.38)
			_skin_band(fold, ew * 0.34, Color(blush.darkened(0.49), 0.53))
			_fade_line(rim, Color(_skin.lightened(0.19), 0.47), maxf(lw, ew * 0.11))
			for q: Vector3 in [Vector3(0.39, -0.51, 0.37), Vector3(0.53, -0.21, 0.34), Vector3(0.31, 0.01, 0.26), Vector3(0.42, 0.285, 0.19)]:
				var center: Vector2 = ep.call(q.x + sx * 0.053, q.y)
				_soft_spot(center + Vector2(ew * 0.061, eh * 0.113), ew * q.z, eh * q.z * 0.73, Color(blush.darkened(0.54), cauli * 0.79))
				_soft_spot(center, ew * q.z, eh * q.z * 0.69, Color(blush.lightened(0.28), cauli * 0.86))
			_soft_spot(ep.call(0.304, 0.157), ew * 0.18, eh * 0.109, Color(_skin.darkened(0.66), 0.51))
		elif _s >= 140.0:
			# Concha, hélice, anti-hélice em Y e trago têm profundidades próprias.
			var concha := float(f.get("ear_concha", 1.0))
			_soft_spot(ep.call(-0.05, 0.12), ew * 0.45, eh * 0.42, Color(_skin.darkened(0.5), 0.28 * concha))
			_soft_spot(ep.call(-0.3, 0.19), ew * 0.2, eh * 0.19, Color(_skin.darkened(0.65), 0.32 * concha))
			var helix := PackedVector2Array()
			var helix_colors := PackedColorArray()
			for i in 17:
				var t := float(i) / 16.0
				var a := lerpf(-PI * 0.8, PI * 0.65, t)
				helix.append(ep.call(cos(a) * 0.73, sin(a) * 0.79))
				helix_colors.append(Color(_skin.darkened(0.55), sin(PI * t) * 0.46))
			_r_polyline_colors(helix, helix_colors, lw * 1.47 * float(f.get("ear_helix", 1.0)), true)
			var stem := PackedVector2Array([ep.call(0.15, 0.55), ep.call(0.35, 0.22), ep.call(0.26, -0.12), ep.call(0.02, -0.48)])
			var fork := PackedVector2Array([ep.call(0.26, -0.12), ep.call(0.42, -0.36), ep.call(0.38, -0.58)])
			var anti := float(f.get("ear_antihelix", 1.0))
			_r_polyline(stem, Color(_skin.darkened(0.35), 0.26 * anti), lw * 1.1, true)
			_r_polyline(fork, Color(_skin.darkened(0.3), 0.22 * anti), lw, true)
			for i in stem.size():
				stem[i] += Vector2(-lw * 0.7, 0)
			_r_polyline(stem, Color(_skin.lightened(0.15), 0.3), lw * 0.75, true)
			_soft_spot(ep.call(-0.4, 0.24), ew * 0.23 * float(f.get("ear_tragus", 1.0)), eh * 0.2, Color(_skin.lightened(0.12), 0.45))
		else:
			var a0 := -PI * 0.5 if sx > 0 else PI * 0.5
			_r_arc(ec + Vector2(sx * ew * 0.1, -eh * 0.05), ew * 0.55, a0, a0 + PI, 10, Color(_skin.darkened(0.35), 0.45), lw, true)
		if bool(f["earring"]) and sx < 0:
			var er_col := Color("#F2D16B") if int(f["texture_seed"]) % 2 == 0 else Color("#E6E9EE")
			_r_circle(ec + Vector2(0, eh * 0.78), maxf(1.2, _s * 0.012), er_col)
			_r_circle(ec + Vector2(-_s * 0.004, eh * 0.75), maxf(0.5, _s * 0.004), Color(1, 1, 1, 0.8))


# ---------------------------------------------------------------------------
# Olhos, sobrancelhas, nariz, boca
# ---------------------------------------------------------------------------

## Órbita e arco supraciliar repousam no mesmo osso. Inclinar a
## sobrancelha no sentido contrário ao olho duplicava a assimetria.
func _orbit_y(sx: float) -> float:
	var cant := 0.007 * float(_f.asym) + 0.003 * float(_f.get("eye_uneven", 0.0))
	return _hc.y + (_E + sx * cant) * _fh


func _eye_tilt() -> float:
	# Inclinação relativa à largura do olho. Um mesmo desnível em
	# pixels inclinava muito mais os cantos dos olhos estreitos.
	var slope := (float(_f.eye_tilt) * 0.52 + 0.008 * _orbital_axis) / _EW
	return _EW * (0.007 + 0.112 * tanh((slope - 0.007) / 0.184))


## O zigomático desloca junto a comissura, a asa do nariz e a pálpebra
## inferior. A diferença entre os dois lados é própria de cada atleta.
func _malar_lift(side: float) -> float:
	var bias := side * clampf(float(_f.get("malar_tilt", 0.0)) * 16.0, -0.14, 0.14)
	var pull := float(_f.smile) + side * float(_f.smirk) * 0.53
	return clampf(pull * (float(_f.get("malar_pull", 1.0)) + bias), 0.0, 1.0)


## Os dois arcos compartilham a abscissa dos vértices, da carúncula
## até a têmpora. Amostra a altura de ambos no mesmo plano vertical.
static func _lid_limits(upper: PackedVector2Array, lower: PackedVector2Array, x: float) -> Vector2:
	var last := upper.size() - 1
	var cursor := clampf(inverse_lerp(upper[0].x, upper[last].x, x), 0.0, 1.0) * last
	var i := mini(floori(cursor), last - 1)
	return Vector2(lerpf(upper[i].y, upper[i + 1].y, cursor - i), lerpf(lower[i].y, lower[i + 1].y, cursor - i))


func _iris_radius() -> float:
	var iris := 0.086 * clampf(float(_f.get("iris_scale", 1.0)), 0.91, 1.10)
	return _fw * clampf(lerpf(iris, 0.417 * _EW, 0.44), 0.381 * _EW, 0.453 * _EW)


## Um único alvo para os dois olhos. A rotação do globo compensa a
## da cabeça. O desvio voluntário de olhar se soma ao movimento e
## o ângulo de convergência depende da distância entre as órbitas.
func _gaze_vector() -> Vector2:
	var aside := float(_f.gaze)
	var pitch := 0.0 if head_only else float(_f.portrait_pitch)
	var target := Vector2(aside * (0.21 + 0.721 * absf(aside)), -0.045 * float(_f.brow_in))
	if int(_f.expr) == 7:
		target.y = 0.18
	elif int(_f.expr) == 8:
		target.y = -0.104
	target = target.rotated(-_roll)
	var yaw := -sin(_turn) * clampf(0.166 / _EW, 0.69, 0.88)
	return Vector2(clampf(target.x + yaw, -0.419, 0.419), target.y - 0.216 * pitch)


## A mesma dobra limita o volume do tarso e o sombreado da pele.
func _lid_arch(upper: PackedVector2Array, ir: float) -> PackedVector2Array:
	var hood := clampf(float(_f.get("lid", 0.0)) + 0.42 * float(_f.get("hood_outer", 0.0)) + (0.28 if bool(_f.hooded) else 0.0), 0.0, 1.0)
	var side := signf(upper[-1].x - upper[0].x)
	var orbit := clampf(float(_f.get("orbital_set", 0.0)) * 2.5, -0.127, 0.127)
	var pressure := clampf(float(_f.brow_in) + side * float(_f.get("lid_bias", 0.0)), 0.0, 1.0)
	var profile := ir * (0.731 - 0.317 * hood + orbit) * (0.48 if bool(_f.monolid) else 1.0)
	var age_fold := clampf(float(_f.aging) * 0.27 + float(_f.get("crease2", 0.0)) * 0.12, 0.0, 0.33)
	var arch := PackedVector2Array()
	for j in upper.size():
		var t := float(j) / (upper.size() - 1)
		var spread := (0.59 + 0.567 * t) * (0.318 + 0.874 * sin(PI * t))
		spread *= 1.0 - age_fold * smoothstep(0.43, 0.946, t)
		spread *= 1.0 - 0.24 * pressure * (1.0 - t) - 0.35 * hood * t * t
		arch.append(upper[j] - Vector2(0.0, profile * spread))
	return arch


func _eyes() -> void:
	var f := _f
	var ew := _fw * _EW
	# (1.53: a altura acompanha a largura nova, para o olho não ficar mais redondo)
	var eh := _fw * float(f["eye_h"]) * 0.967 * _EW / maxf(float(f["eye_w"]), 0.05) # 1.28.2: olho um pouco mais aberto (era 0,85, olhar miúdo)
	var tilt := _fw * _eye_tilt()
	var iris_main := _iris_natural(f["eye"])
	# Anel central fraco e em castanho: amarelo forte em volta da pupila dava olho de réptil
	var ring: float = float(f.get("eye_ring", 0.0)) * 0.25
	var ring_col := _iris_natural(f.get("eye_in", Color("#8A5A26"))).lerp(Color("#5E4128"), 0.5)
	var limbal: float = f.get("limbal", 0.7)
	var het: int = f.get("hetero", 0)
	var het_side: float = f.get("hetero_side", 1.0)
	var het_ang: float = f.get("hetero_ang", 0.0)
	var eye_b := _iris_natural(f.get("eye_b", f.eye))
	var lw := maxf(0.65, _s * 0.0055)
	var mono: bool = f["monolid"]
	var hooded: bool = f["hooded"]
	var lid: float = clampf(float(f.get("lid", 0.0)), 0.0, 0.7)
	var squint: float = float(f.get("squint", 0.0))
	var bulge: float = float(f.get("bulge", 0.0))
	var uneven: float = float(f.get("eye_uneven", 0.0))
	var crease2: float = float(f.get("crease2", 0.0))
	var epi: float = float(f.get("epicanthic", 0.0))
	var under: float = float(f.get("under_line", 0.0))
	var scleral: float = float(f.get("scleral", 0.0))
	var lash_k: float = float(f.get("lash_heavy", 0.0))
	var hood_o: float = float(f.get("hood_outer", 0.0))
	var fem: bool = bool(f.get("fem", false))
	var liner: float = float(f.get("liner", 0.0))
	var wing: float = float(f.get("wing", 0.0))
	var shadow_k: float = float(f.get("shadow_k", 0.0))
	# A íris tem variação própria, menor que a largura da fenda
	# palpebral. Vincular seu diâmetro diretamente aos cantos do
	# olho ampliava as pupilas nos olhos largos.
	var iris_radius := _iris_radius()
	var target := _gaze_vector()
	var convergence := clampf(0.014 * _X / _EW, 0.014, 0.031)
	var eh0 := eh
	_eye_fin = []
	_eye_up_u = 0.0
	_eye_lo_u = 0.0
	for sx: float in [-1.0, 1.0]:
		# A assimetria de abertura se divide entre as duas pálpebras.
		eh = eh0 * (1.0 - sx * uneven * 0.088)
		var cx := _hc.x + sx * _X * _fw
		var cy := _orbit_y(sx)
		# Pálpebra de cima baixa (encapuzado, cansado, semicerrado) e de baixo subindo no sorriso
		var knit := clampf(float(f.get("brow_in", 0.0)), 0.0, 1.0)
		var alert := clampf(float(f.get("brow_raise", 0.0)), -0.5, 0.7)
		var up_k := (1.0 - lid * 0.362) * (1.0 - squint * 0.253 - 0.127 * knit + alert * 0.103)
		var side_smile := _malar_lift(sx)
		var cheek_lift := side_smile * (0.47 + 0.53 * side_smile)
		cy -= eh * 0.137 * cheek_lift
		var lo_k := (1.0 + bulge * 0.262 + scleral * 0.19) * (1.0 - squint * 0.36 - 0.239 * cheek_lift)
		var inner := Vector2(cx - sx * ew, cy + tilt * 0.35 + iris_radius * (0.135 if mono else 0.095))
		var outer := Vector2(cx + sx * ew, cy - tilt + iris_radius * (0.047 - 0.049 * cheek_lift))
		# A pálpebra cobre o polo superior da íris; a abertura não cresce como um círculo.
		# Olho de gente: a pálpebra de cima arqueia bem mais que a de baixo e as duas cobrem só a
		# beirada da íris (com as duas rasas e iguais o olho virava uma fenda de desenho animado).
		var upper_open := clampf(eh * (1.024 if fem else 0.927), iris_radius * (0.644 if fem else 0.612), iris_radius * 0.892)
		var visible := 1.0 + sx * (1.41 * float(f.get("lid_bias", 0.0)) + float(f.get("brow_uneven", 0.0)) * 0.073)
		var upper_height := upper_open * up_k * visible * (1.0 - 0.136 * cheek_lift)
		# O canto mais alto acompanha uma dobra oblíqua. A parte visível da
		# íris varia com o tarso sem alterar o centro das pupilas.
		upper_height *= clampf(1.039 - 0.114 * _orbital_axis - 0.076 * (float(f.deep) - 0.68), 0.87, 1.16)
		var lower_height := clampf(eh * float(f.get("eye_lower_depth", 0.52)) * 1.474, iris_radius * (0.622 if fem else 0.564), iris_radius * 0.849) * lo_k
		var tired := int(f.expr) == 7
		if tired:
			upper_height *= 0.79
			lower_height *= 0.92
		elif int(f.expr) == 11:
			# A bochecha elevada pelo meio sorriso comprime o olho do
			# mesmo lado, e o outro supercílio permanece mais alto.
			var pull := maxf(0.0, sx * float(f.smirk))
			upper_height *= 1.0 - 0.071 * pull
			lower_height *= 1.0 - 0.14 * pull
		# O músculo orbicular comprime as duas margens juntas. Ao sorrir,
		# a inferior sobe mais. O olhar cansado baixa a superior.
		var tone := 0.5 * squint + 0.247 * cheek_lift + 0.209 * knit
		var aperture := (upper_height + lower_height) / iris_radius
		var rest := (1.552 if fem else 1.468) - 0.499 * tone - 0.118 * lid + 0.154 * alert
		if tired:
			rest -= 0.176
		var calibrated := rest + 0.177 * tanh((aperture - rest) * 1.88)
		var balance := upper_height / maxf(0.01, iris_radius * aperture)
		var fraction := lerpf(0.438 + 0.119 * cheek_lift, balance, 0.53)
		if _drawn_card:
			# O limite antigo aproximava todas as fendas do mesmo formato.
			# Devolve parte da abertura natural e a pressão de cada orbicular.
			var set_back := clampf(float(f.get("orbital_set", 0.0)) * 3.0, -0.12, 0.12)
			var press := clampf(knit * 0.61 + squint * 0.47 + cheek_lift * 0.23, 0.0, 1.0)
			var fold := clampf(0.36 * lid + 0.48 * hood_o + (0.15 if hooded else 0.0), 0.0, 0.63)
			calibrated = clampf(lerpf(calibrated, aperture, 0.22) + set_back - press * 0.154 - fold * 0.131, 0.865, 1.648)
			fraction = clampf(fraction + 0.037 * cheek_lift - 0.066 * fold - 0.033 * knit, 0.311, 0.618)
		upper_height = iris_radius * calibrated * fraction
		lower_height = iris_radius * calibrated * (1.0 - fraction)
		# A margem superior acompanha o olhar vertical mais do que a
		# inferior. O ápice se desloca sobre a córnea quando se olha de lado.
		var gaze := target.x - sx * convergence
		upper_height = maxf(0.29 * iris_radius, upper_height - target.y * iris_radius * 0.55)
		lower_height = maxf(0.19 * iris_radius, lower_height + target.y * iris_radius * 0.236)
		var gaze_y := 0.183 * (lower_height - upper_height) + iris_radius * (target.y - 0.024 + 0.034 * cheek_lift) - tilt * 0.28
		# O inchaço acompanha as pálpebras. O centro da íris e o olho
		# oposto permanecem na mesma posição da foto normal.
		if recovery.x == Recovery.ORBIT and recovery.z == sx:
			var pressure := _recovery_strength()
			upper_height *= 1.0 - 0.34 * pressure
			lower_height *= 1.0 - 0.24 * pressure
		var upper := PackedVector2Array()
		var lower := PackedVector2Array()
		for i in 15:
			var t := float(i) / 14.0
			var base := inner.lerp(outer, t)
			# A margem superior atinge o ápice perto da pupila. A inferior
			# recua no canto interno e faz uma curva ampla sob a íris.
			var peak := pow(t, clampf(lerpf(float(f.get("eye_upper", 0.78)), 0.871, 0.49) + 0.049 * _orbital_axis + 0.278 * sx * gaze, 0.72, 1.137))
			# Canto de fora encoberto: a pele da pálpebra desce sobre o terço de fora do olho
			var hood := 1.0 - 0.35 * hood_o * smoothstep(0.5, 0.95, t)
			var canthal := 1.0 - float(f.get("eye_canthal", 0.0)) * exp(-pow((t - 0.12) / 0.12, 2.0))
			# O canto interno entra sob a prega. Ao franzir o cenho,
			# a parte medial começa a fechar antes da metade externa.
			var medial := exp(-pow((t - 0.241) / 0.256, 2))
			var lid_weight := 1.0 - medial * (0.178 * knit + 0.077 * epi)
			# O ponto lacrimal forma um pequeno degrau. A fenda abre
			# primeiro por cima e fecha em cunha no canto externo.
			var duct := exp(-pow((t - 0.088) / 0.077, 2.0))
			var roof := pow(maxf(0.0, sin(PI * peak)), 0.786 - 0.074 * _orbital_axis) * lid_weight
			# O tarso é mais horizontal no terço central e acompanha a
			# curvatura da lente ao aproximar-se do canto lateral.
			roof *= 1.0 - 0.386 * duct - (0.056 + 0.158 * squint) * smoothstep(0.578, 0.931, t)
			roof = lerpf(roof, minf(1.0, roof * 1.26), 0.397 * absf(2.0 * t - 1.0))
			var floor_k := pow(maxf(0.0, sin(PI * pow(t, lerpf(float(f.get("eye_lower", 1.15)), 1.13, 0.56)))), 0.687 + 0.072 * _orbital_axis)
			upper.append(base + Vector2(0, -roof * upper_height * (0.94 if mono else 1.0) * hood * canthal))
			floor_k = lerpf(floor_k, 0.86 * pow(maxf(0.0, sin(PI * t)), 0.56), cheek_lift)
			# A pálpebra inferior acompanha o volume da córnea.
			var dome := _g((2.0 * t - 1.0) - sx * gaze, 0.451)
			var lift := 0.971 + 0.306 * duct - (0.195 * cheek_lift + 0.157 * squint) * smoothstep(0.27, 0.81, t)
			lift *= 0.989 + 0.066 * dome * (1.0 - cheek_lift)
			lower.append(base + Vector2(0, floor_k * lower_height * canthal * lift))
		var sclera := PackedVector2Array(upper)
		for i in range(lower.size() - 2, 0, -1):
			sclera.append(lower[i])
		var ecen := Vector2(cx, cy)
		# O arco da sobrancelha faz sombra sobre a órbita, mais funda junto ao nariz.
		var shade := clampf(float(f.get("deep", 0.65)) + 0.206 * knit, 0.25, 1.35)
		_soft_spot(ecen - Vector2(sx * ew * 0.16, eh * 0.62), ew * 1.62, eh * 2.2, Color(_shade(_skin, 0.35), 0.2 + 0.2 * shade))
		_soft_spot(ecen + Vector2(0, eh * 0.95), ew * 1.25, eh * 0.89, Color(_shade(_skin, 0.54), 0.15 * shade))
		# Pele com espessura em volta do globo ocular, com bordas transparentes.
		# A pálpebra se integra à pele já iluminada, em vez de virar outro contorno.
		if _s >= 140.0:
			var lid_outer := PackedVector2Array()
			for i in upper.size():
				lid_outer.append(upper[i] + Vector2(0, -eh * 0.85 * sin(PI * float(i) / 14.0)))
			_strip(upper, lid_outer, 3, func(_p: Vector2, t: float, w: float) -> Color:
				return Color(_skin.darkened(0.22 * (1.0 - w)), sin(PI * t) * sin(PI * w) * 0.42))
			lid_outer = PackedVector2Array()
			for i in lower.size():
				lid_outer.append(lower[i] + Vector2(0, eh * 0.6 * sin(PI * float(i) / 14.0)))
			_strip(lower, lid_outer, 3, func(_p: Vector2, t: float, w: float) -> Color:
				return Color(_skin.lightened(0.1), sin(PI * t) * sin(PI * w) * 0.28))
		if shadow_k > 0.0 and _s >= 56.0:
			# Sombra de maquiagem: da linha dos cílios para cima, mais alta e mais forte no canto de fora
			var sh_out := PackedVector2Array()
			for i in upper.size():
				var t := float(i) / 14.0
				var lift := eh * (0.4 + 0.45 * shadow_k) * (0.4 + 0.6 * sin(PI * minf(1.0, t * 0.6 + 0.28))) * (0.6 + 0.55 * t)
				sh_out.append(upper[i] + Vector2(sx * ew * 0.2 * shadow_k * t * t, -lift))
			var shc: Color = (f.get("shadow_col", Color("#5A3A2A")) as Color).lerp(_skin.darkened(0.45), 0.25)
			_strip(upper, sh_out, 3, func(_p: Vector2, t: float, w: float) -> Color:
				return Color(shc, shadow_k * 0.42 * pow(1.0 - w, 1.4) * (0.35 + 0.65 * t) * smoothstep(0.0, 0.14, t)))
		# 1.60: em pele escura e no retrato pequeno o branco do olho saltava (olho arregalado): ele
		# recebe mais da cor da pele em volta, como numa foto (o branco nunca é branco de papel)
		var sc_dark := clampf(float(f.get("skin_i", 3)) / 9.0, 0.0, 1.0)
		var sc_base := Color("#CBC8C6").lerp(_skin, 0.089 + 0.122 * sc_dark + (0.139 if _s < 140.0 else 0.0)).lightened(0.042 * _soft)
		# 1.75: no retrato pequeno (lista e ficha) o branco ainda acendia como dois pontos no rosto,
		# olho de boneco. Numa foto desse tamanho o branco fica na sombra da pálpebra e da órbita.
		var small_k := 1.0 - smoothstep(64.0, 150.0, _s)
		sc_base = sc_base.lerp(_shade(_skin, 0.9), 0.24 * small_k).darkened(0.1 * small_k)
		sc_base = sc_base.lerp(_shade(_skin, 0.86), 0.12 + 0.09 * smoothstep(4.0, 9.0, float(f.skin_i)))
		if _drawn_card:
			# A sombra do teto da órbita deixa a esclera mais discreta.
			sc_base = sc_base.darkened(0.067 + 0.052 * shade + 0.026 * sc_dark)
		var sc_pink := Color(0.74, 0.44, 0.41)
		# A esclera acompanha o globo. Medir a distância às duas
		# margens evita clarear os cantos de um olho semicerrado.
		var panel := FaceShade.studio_basis(self) * FaceShade.studio_key(_soft, bool(look.get("studio_pose", false)), _drawn_card)
		_strip(upper, lower, 3 if _s < 90.0 else 6, func(p: Vector2, t: float, w: float) -> Color:
			var tx := 2.0 * t - 1.0
			var xy := (p - ecen) / ew
			var norm := Vector3(xy.x, xy.y, sqrt(maxf(0.13, 1.0 - xy.length_squared()))).normalized()
			var lum := 0.864 + 0.194 * norm.dot(panel) - 0.217 * tx * tx
			lum -= (0.307 + 0.088 * shade) * pow(1.0 - w, 2.243) + 0.147 * w * w
			var pink := 0.521 * smoothstep(0.55, 0.97, absf(tx)) * (1.0 if tx < 0.0 else 0.49)
			return _shade(sc_base.lerp(sc_pink, pink), lum))
		# Íris com anel escuro, centro claro e sombra da pálpebra
		var iris_col := eye_b if het == 1 and sx == het_side else iris_main
		var sector := het == 2 and sx == het_side
		# No olho semicerrado o eixo visual continua passando entre as
		# duas margens. É o limite local, após inclinação e edema.
		var gaze_x := cx + gaze * ew
		var aperture_at_lens := _lid_limits(upper, lower, gaze_x)
		var pupil_y := clampf(cy + gaze_y - bulge * eh * 0.08 - scleral * eh * 0.1,
			lerpf(aperture_at_lens.x, aperture_at_lens.y, 0.31), lerpf(aperture_at_lens.x, aperture_at_lens.y, 0.726))
		var ic := Vector2(gaze_x, pupil_y)
		var ir := iris_radius
		var cornea := 1.0 - 0.414 * gaze * gaze
		for piece in Geometry2D.intersect_polygons(_ellipse(ic, ir * cornea, ir, 14 if _s < 90.0 else 28), sclera):
			if not Geometry2D.is_point_in_polygon(ic, piece):
				_fill(piece, iris_col.darkened(0.3))
				continue
			# O limbo, o colarete e as fibras dividem a mesma projeção
			# elíptica da pupila. A borda da pálpebra projeta sombra e
			# a luz atravessa a íris no lado oposto ao painel.
			var pupil := _pupil_ratio()
			var phase := float(int(f.texture_seed) % 193) * 0.34 + sx * 0.973
			var brown := 1.0 - smoothstep(0.25, 0.57, iris_col.v)
			var gold := ring_col.lerp(Color("#9F683A"), brown * 0.61)
			var im := _radial(ic, piece, 3 if _s < 90.0 else 8, func(p: Vector2, _t: float, _i: int) -> Color:
				var d := (p - ic) / Vector2(ir * cornea, ir)
				var radius := d.length()
				var ang := atan2(d.y, d.x)
				var transmitted := smoothstep(-0.193, 0.563, -Vector2(panel.x, panel.y).dot(d))
				var fibers := sin(ang * 11.0 + phase) * 0.59 + sin(ang * 23.0 - radius * 4.36 + phase * 1.19) * 0.41
				var rim := smoothstep(0.752, 0.957, radius + 0.026 * fibers)
				var collar := _g(radius - pupil - 0.162 + fibers * 0.066, 0.119)
				var base := iris_col
				if sector:
					var window := 1.0 - smoothstep(0.35, 0.65, absf(angle_difference(ang, het_ang)))
					base = base.lerp(eye_b, window * smoothstep(0.3, 0.45, radius))
				base = base.lerp(gold, (ring + 0.13 * brown) * collar)
				base = base.lerp(Color("#8A5530"), 0.15 * transmitted * brown)
				var lum := 0.829 + 0.447 * transmitted + 0.134 * fibers + 0.107 * collar
				lum *= 1.0 - (0.348 + 0.198 * limbal) * rim
				lum *= 0.51 + 0.49 * smoothstep(pupil - 0.056, pupil + 0.097, radius)
				var boundary := _lid_limits(upper, lower, p.x)
				lum *= 0.69 + 0.31 * smoothstep(0.0, 0.61 * ir, p.y - boundary.x)
				# A transição do limbo para o branco é difusa. Trabalhar
				# no raio evita esmaecer a íris onde a pálpebra a recorta.
				var edge := 1.0 - 0.587 * smoothstep(0.884, 1.003, radius)
				return Color(_shade(base, lum), edge))
			if _s >= DETAIL_MIN * 1.5:
				var ipts: PackedVector2Array = im[1]
				var iuv := PackedVector2Array()
				for q in ipts:
					iuv.append((q - ic) / Vector2(ir * 2.0 * cornea, ir * 2.0) + Vector2(0.5, 0.5))
				_detail(im, iuv, "iris", 0.63)
		if not (_ml and _s >= 50.0):
			_pupil(ic, ir, sclera, cornea)
		_eye_fin.append({"cornea": cornea, "sclera": sclera, "ic": ic, "ir": ir, "c": ecen, "upper": upper, "lower": lower,
			"arch": _lid_arch(upper, ir), "iris": iris_col, "lw": lw, "fem": fem, "aperture": Vector2(upper_height, lower_height) / _fw})
		# O relevo usa a média bilateral. Antes recebia só o último olho.
		_eye_up_u += 0.5 * upper_height / _fw
		_eye_lo_u += 0.5 * lower_height / _fw
		var glint_center := _corneal_glint(_eye_fin[-1]) if not (_ml and _s >= 50.0) else Vector2.ZERO
		if _ml and _s >= 50.0:
			pass # O reflexo entra uma única vez, depois da iluminação da pele.
		elif _s >= 140.0:
			var glint := _ellipse(glint_center, maxf(0.35, ir * (0.085 + 0.04 * _soft)), maxf(0.25, ir * (0.065 + 0.035 * _soft)), 8)
			for piece in Geometry2D.intersect_polygons(glint, sclera):
				_fill(piece, Color(1, 0.98, 0.94, 0.7 + 0.2 * _soft))
			if _soft > 0.0:
				# Segundo reflexo, pequeno, do outro lado: dá vida ao olhar
				for piece in Geometry2D.intersect_polygons(_ellipse(ic + Vector2(ir * 0.34, ir * 0.3), maxf(0.3, ir * 0.07), maxf(0.3, ir * 0.07), 6), sclera):
					_fill(piece, Color(1, 0.98, 0.94, 0.35))
		elif Geometry2D.is_point_in_polygon(glint_center, sclera):
			_r_circle(glint_center, maxf(0.25, ir * 0.1), Color(1, 0.98, 0.94, 0.65))
		# Sombra da pálpebra de cima no globo: é ela que afunda o olho na órbita
		var lid_sh := PackedVector2Array()
		for i in upper.size():
			lid_sh.append(upper[i] + Vector2(0, iris_radius * (0.42 + 0.3 * lid) * (1.0 + 0.3 * small_k) * sin(PI * float(i) / 14.0) + lw * 0.4))
		_strip(upper, lid_sh, 2, func(_p: Vector2, t: float, w: float) -> Color:
			return Color(0.16, 0.08, 0.05, minf(0.75, (0.34 + 0.2 * lid) * (1.0 + 0.35 * small_k)) * pow(1.0 - w, 1.5) * smoothstep(0.0, 0.2, t) * smoothstep(1.0, 0.8, t)))
		# Carúncula (a prega do canto interno cobre)
		_r_circle(inner + Vector2(sx * ew * 0.1, eh * 0.05), maxf(0.6, eh * 0.18), Color(0.85, 0.5, 0.5, 0.55 * (1.0 - 0.8 * epi)))
		# Linha dos cílios (mais grossa por fora) e cílios
		var lash := Color("#2B1D15").lerp(_skin.darkened(0.7), 0.25)
		var ln := float(f["lashes"]) * (0.589 + 0.289 * lash_k)
		if fem:
			# Delineado: fino no canto de dentro, grosso no de fora, com o "gatinho" na maquiagem forte
			lash = lash.lerp(Color("#0E0A0A"), 0.45 + 0.5 * liner)
			var thk := lw * (0.16 + 0.51 * liner)
			var ltop := PackedVector2Array()
			for i in upper.size():
				var t := float(i) / 14.0
				ltop.append(upper[i] + Vector2(0, -thk * (0.2 + 0.8 * smoothstep(0.08, 0.85, t))))
			_strip(upper, ltop, 1, func(_p: Vector2, t: float, _w: float) -> Color:
				return Color(lash, minf(1.0, 0.61 + 0.31 * liner) * smoothstep(0.12, 0.42, t)))
			# (1.53: mais fina e menos opaca: sem maquiagem forte o olho delas parecia desenhado)
			_r_polyline(upper, Color(lash, minf(1.0, 0.427 + 0.34 * lash_k + 0.27 * liner)), lw * (0.41 + 0.23 * lash_k + 0.23 * liner), true)
			var tip := outer + Vector2(sx * ew * (0.058 + 0.132 * wing), -eh * (0.06 + 0.29 * wing) - tilt * 0.08)
			if wing > 0.0 and _s >= 56.0:
				_fill(PackedVector2Array([ltop[12], tip, outer]), Color(lash, 0.42 + 0.44 * wing))
			# Cílios: poucos, no terço de fora, curvos e de tamanhos diferentes (em fileira reta e
			# igual viravam um pente)
			if _s >= 84.0:
				var lr2 := RandomNumberGenerator.new()
				lr2.seed = int(f["texture_seed"]) + 211 + int(sx > 0.0)
				# (1.15: franja de muitos cílios curtos e finos; os poucos e longos de antes pareciam
				# patas de aranha saindo do olho)
				var nl := 13 + int(round(5.0 * lash_k))
				for k in nl:
					var t := lerpf(0.4, 1.0, (float(k) + lr2.randf_range(-0.3, 0.3)) / float(nl - 1))
					var fi := clampf(t, 0.0, 1.0) * 14.0
					var i0 := mini(int(fi), 13)
					var p0: Vector2 = ltop[i0].lerp(ltop[i0 + 1], fi - i0) + Vector2(0, thk * 0.3)
					var dir := Vector2(sx * lerpf(0.5, 1.6, smoothstep(0.5, 1.0, t)), -1.0).normalized()
					var len := minf(eh, iris_radius * 1.24) * lerpf(0.16, 0.321, smoothstep(0.5, 0.95, t)) * ln * lr2.randf_range(0.55, 0.9)
					var mid := p0 + dir * len * 0.57
					var end := mid + dir.rotated(-sx * 0.52) * len * 0.59
					_r_polyline_colors(PackedVector2Array([p0, mid, end]), PackedColorArray([Color(lash, 0.62), Color(lash, 0.37), Color(lash, 0.02)]), lw * 0.31, true)
			_r_polyline(lower.slice(8), Color(lash, 0.05 + 0.2 * liner), lw * (0.5 + 0.3 * liner), true)
			_r_polyline(lower, Color(_skin.darkened(0.6), 0.2), lw * 0.55, true)
		else:
			# 1.53: linha dos cílios que afina no canto de dentro e engrossa no terço de fora, macia
			# por cima (as duas linhas pretas grossas de antes pareciam delineador), e uma franja de
			# cílios finos e curtos (os 3 a 5 riscos grossos pareciam espinhos)
			var thk_m := lw * (0.517 + 0.325 * lash_k)
			var ltop_m := PackedVector2Array()
			for i in upper.size():
				var t := float(i) / 14.0
				ltop_m.append(upper[i] + Vector2(0, -thk_m * (0.2 + 0.8 * smoothstep(0.05, 0.7, t)) * (1.0 - 0.3 * smoothstep(0.88, 1.0, t))))
			_strip(upper, ltop_m, 2, func(_p: Vector2, t: float, w: float) -> Color:
				return Color(lash, (0.467 + 0.25 * lash_k) * smoothstep(0.0, 0.217, t) * (1.0 - 0.6 * w * w)))
			_r_polyline(upper, Color(lash, 0.244 + 0.147 * lash_k), lw * 0.437, true)
			if _s >= 84.0:
				var lr3 := RandomNumberGenerator.new()
				lr3.seed = int(f["texture_seed"]) + 223 + int(sx > 0.0)
				var nl := 12 + int(round(6.0 * lash_k))
				for k in nl:
					var t := lerpf(0.18, 0.97, (float(k) + lr3.randf_range(-0.35, 0.35)) / float(nl - 1))
					var fi := clampf(t, 0.0, 1.0) * 14.0
					var i0 := mini(int(fi), 13)
					var p0: Vector2 = ltop_m[i0].lerp(ltop_m[i0 + 1], fi - i0) + Vector2(0, thk_m * 0.4)
					var dir := Vector2(sx * lerpf(0.25, 1.2, smoothstep(0.3, 1.0, t)), -1.0).normalized()
					var len := eh * lerpf(0.1, 0.24, smoothstep(0.2, 0.85, t)) * ln * lr3.randf_range(0.65, 1.0)
					var mid := p0 + dir * len * 0.6
					_r_line(p0, mid, Color(lash, 0.42), lw * 0.3, true)
					_r_line(mid, mid + dir.rotated(-sx * 0.5) * len * 0.45, Color(lash, 0.24), lw * 0.2, true)
			# Pálpebra de baixo: só a borda úmida, no tom da pele (a linha escura inteira desenhava o olho)
			_r_polyline(lower, Color(lash.lerp(_skin.darkened(0.5), 0.55), 0.1 + 0.08 * lash_k), lw * 0.6, true)
		if epi > 0.0:
			# Prega no canto interno: a pele da pálpebra de cima desce e cobre o canto
			var fold := PackedVector2Array([upper[4] + Vector2(0, -eh * 0.22), inner + Vector2(-sx * ew * 0.02, -eh * 0.16), inner + Vector2(sx * ew * 0.03, eh * 0.12)])
			_r_polyline(fold, Color(_skin.darkened(0.35), 0.32 * epi), lw * 0.8, true)
		if under > 0.0:
			# Sulco da olheira, embaixo da pálpebra de baixo
			var ul := PackedVector2Array()
			for p in lower.slice(1, 12):
				ul.append(p + Vector2(sx * ew * 0.04, eh * 0.55))
			_r_polyline(ul, Color(_skin.darkened(0.38), 0.2 * under), lw * 0.8, true)
		if hood_o > 0.0:
			# Dobra da pele que cai sobre o canto de fora
			var hd := PackedVector2Array()
			for p in upper.slice(6, 15):
				hd.append(p + Vector2(sx * ew * 0.03, -eh * 0.16))
			_r_polyline(hd, Color(_skin.darkened(0.35), 0.3 * hood_o), lw, true)
		var wl := PackedVector2Array()
		for p in lower.slice(2, 13):
			wl.append(p + Vector2(0, lw * 0.6))
		_fade_line(wl, Color(_skin.lightened(0.209), 0.197), lw * 0.516)
		# Dobra da pálpebra
		# Sombra da pálpebra pesada sobre a íris
		if lid > 0.15:
			var ls := PackedVector2Array()
			for p in upper.slice(2, 13):
				ls.append(p + Vector2(0, lw * 0.9))
			_r_polyline(ls, Color(0, 0, 0, 0.18 * lid), lw * 1.6, true)
		if squint > 0.2:
			var sq := PackedVector2Array()
			for p in lower.slice(3, 12):
				sq.append(p + Vector2(0, eh * 0.28))
			_r_polyline(sq, Color(_skin.darkened(0.35), 0.25 * squint), lw * 0.8, true)
		if not mono:
			var crease := PackedVector2Array()
			if _ml and _s >= 50.0:
				# A dobra pintada e sua sombra partem da mesma curva.
				var ridge: PackedVector2Array = _eye_fin[-1].arch
				crease = ridge.slice(2, 13)
			else:
				var off := eh * ((0.38 if hooded else 0.62) + 0.18 * crease2) * (1.0 - lid * 0.4)
				for p in upper.slice(2, 13):
					crease.append(p + Vector2(0, -off))
			var cc := Color(_skin.darkened(0.4), (0.38 + 0.22 * crease2) * (0.46 if _ml and _s >= 50.0 else 1.0)) # 1.63: com a luz por malha o relevo já afunda a dobra
			if _s >= 140.0:
				# De perto a dobra é uma sombra macia que some nas pontas, com um vinco fino no meio
				_fade_line(crease, Color(cc, cc.a * 0.3), lw * 2.4)
				_fade_line(crease, cc, lw * (0.55 + 0.2 * crease2))
			else:
				_r_polyline(crease, cc, lw * (0.8 + 0.2 * crease2), true)
			if crease2 > 0.3:
				# Pálpebra dupla marcada: uma segunda dobra, fraca, acima da primeira
				var c2 := PackedVector2Array()
				for p in crease.slice(1, 10):
					c2.append(p + Vector2(0, -eh * 0.2))
				_r_polyline(c2, Color(_skin.darkened(0.3), 0.14 * crease2), lw * 0.7, true)
			var hl := PackedVector2Array()
			for p in crease.slice(2, 9):
				hl.append(p + Vector2(0, -lw * 1.2))
			_r_polyline(hl, Color(_skin.lightened(0.3), 0.12), lw, true)
		else:
			var fold := PackedVector2Array()
			for p in upper.slice(0, 7):
				fold.append(p + Vector2(0, -eh * 0.12))
			_r_polyline(fold, Color(_skin.darkened(0.3), 0.3), lw * 0.8, true)


## A faixa acompanha o relevo da pele do centro até ambas as margens.
## A curva controla a direção da luz e desaparece nas extremidades.
func _skin_band(path: PackedVector2Array, radius: float, tint: Color) -> void:
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i in path.size():
		var tangent := path[mini(i + 1, path.size() - 1)] - path[maxi(0, i - 1)]
		var normal := tangent.orthogonal().normalized() * radius
		a.append(path[i] - normal)
		b.append(path[i] + normal)
	_strip(a, b, 4, func(_p: Vector2, t: float, w: float) -> Color:
		var edge := sin(PI * w)
		return Color(tint, tint.a * edge * edge * sin(PI * t)))


## A gordura do terço médio sobe com o sorriso. Abaixo dela a luz
## separa o masseter da comissura e revela uma curva distinta em cada lado.
func _midface(sx: float, apex: Vector2, eye: Vector2) -> void:
	var f := _f
	var smile := _malar_lift(sx) + minf(0.0, float(f.smile) + float(f.smirk) * sx * 0.48)
	var fullness := clampf(float(f.get("cheek_pad", 0.8)), 0.36, 1.48)
	var deep := _skin.darkened(0.61).lerp(Color("#59302A"), 0.19)
	var light := _skin.lightened(0.39)
	var key := 1.0 if sx < 0.0 else 0.81
	var wing := _pxn(sx * _NW * 0.98, _N - 0.023)
	var corner := _mouth_line[0 if sx < 0.0 else 14]
	var bone := _px(sx * 0.784, _E + 0.056)
	var pad := apex + Vector2(-sx * _fw * 0.122, _fh * (0.132 - 0.069 * smile))
	# Ao levantar o canto do lábio, o tecido da bochecha comprime
	# contra a órbita. A covinha acompanha o lado ativo do sorriso.
	if smile > 0.13:
		var dip := corner + Vector2(sx * _fw * 0.078, -_fh * 0.006)
		var gather := _bez(dip + Vector2(sx * _fw * 0.027, _fh * 0.068), dip, dip + Vector2(-sx * _fw * 0.044, -_fh * 0.086), 7)
		var depth := float(f.get("dimple", 0.0)) * smile
		_skin_band(gather, _fw * 0.05, Color(deep, (0.069 * smile + 0.26 * depth) * (1.0 - _beard_cover(dip))))
		_soft_spot(dip + Vector2(sx * _fw * 0.064, -_fh * 0.069), _fw * 0.124, _fh * 0.074, Color(light, 0.125 * key * smile))
	var cheek := _bez(wing, pad + Vector2(sx * _fw * 0.025, _fh * 0.068), bone, 11)
	# Arco zigomático, cavidade abaixo da maçã e ramo do masseter.
	# A luz segue o contorno de cada um, inclusive nas mandíbulas estreitas.
	var relief := clampf(_arch_relief + 0.22 * (1.0 - fullness), 0.05, 1.0)
	var hollow := _px(sx * 0.571, _M - 0.099 - smile * 0.046)
	var hinge := _px(sx * (_hw(0.364) - 0.095), 0.364)
	var cheek_edge := _bez(apex + Vector2(-sx * _fw * 0.115, _fh * 0.159), hollow, hinge, 11)
	var exposed := 1.0 - _beard_cover(hollow)
	_skin_band(cheek_edge, _fw * 0.16, Color(deep, (0.053 + 0.172 * relief) * exposed))
	var ridge := _bez(eye + Vector2(sx * _fw * 0.141, _fh * 0.074), apex + Vector2(0, _fh * 0.115), bone, 11)
	_skin_band(ridge, _fw * 0.105, Color(light, (0.058 + 0.162 * relief) * key))
	var jaw_end := _px(sx * (_hw(0.693) - 0.094), 0.693)
	var ramus := _bez(hinge, _px(sx * (_hw(0.54) - 0.128), 0.54), jaw_end, 10)
	var muscle := clampf(0.58 + 0.43 * _jaw_plane + 0.16 * float(f.brow_in), 0.12, 1.0)
	_skin_band(ramus, _fw * 0.104, Color(light, 0.24 * key * exposed * muscle))
	var brow_plane := _bez(_px(sx * 0.108, _E - 0.131), _px(sx * _X, _E - 0.342), _px(sx * 0.741, _E - 0.19), 11)
	_skin_band(brow_plane, _fw * 0.113, Color(light, (0.086 + 0.137 * muscle) * key))
	_skin_band(cheek, _fw * 0.17, Color(light, 0.136 * key * fullness))
	var furrow := _bez(wing, corner + Vector2(sx * _fw * 0.08, -_fh * 0.161), corner + Vector2(sx * _fw * 0.076, _fh * 0.057), 10)
	_skin_band(furrow, _fw * 0.073, Color(deep, 0.124 + 0.079 * float(f.aging) + 0.145 * smile))
	var brow := _px(sx * _X * 0.94, _E - 0.178)
	var temple := _px(sx * 0.779, _E - 0.051)
	var root := _px(sx * 0.123, _E - 0.081)
	var orbit := _bez(root, brow - Vector2(0, _fh * 0.055), temple, 11)
	_skin_band(orbit, _fw * 0.127, Color(deep, 0.131 + 0.085 * _k[0]))
	var knit := clampf(float(f.brow_in), 0.0, 1.0)
	if knit > 0.108:
		var corrugator := _bez(root, _px(sx * 0.072, _E - 0.153), _px(sx * (0.108 + 0.033 * knit), _E - 0.28), 7)
		_skin_band(corrugator, _fw * 0.039, Color(deep, 0.311 * knit))
		_fade_line(corrugator, Color(deep, 0.193 * knit), maxf(0.34, _fw * 0.012))
	_skin_band(_bez(eye, eye.lerp(apex, 0.54) + Vector2(-sx * _fw * 0.09, _fh * 0.031), apex, 9),
		_fw * 0.052, Color(deep, 0.094 + 0.076 * float(f.aging)))
	var peak := _mouth_top[5 if sx < 0.0 else 9]
	var philtrum := _bez(_pxn(sx * 0.027, _N + 0.017), peak.lerp(wing, 0.18), peak, 7)
	_skin_band(philtrum, _fw * 0.061, Color(light, key * 0.262))
	# Lado do pescoço mais escuro que a borda da mandíbula.
	var edge := PackedVector2Array()
	for j in 10:
		var v := lerpf(0.343, 0.958, j / 9.0)
		edge.append(_px(sx * (_hw(v) - 0.087), _chin_v(v)))
	var beard_free := 1.0 - _beard_cover(edge[5])
	_skin_band(edge, _fw * 0.083, Color(deep, (0.102 + 0.137 * (1.0 - key)) * beard_free))


## Reflexos descontínuos sobre as áreas convexas da pele. Amostras
## em coordenadas do rosto para não deslocar os detalhes ao mudar a foto.
func _skin_finish(fs: FaceShade) -> void:
	if _s < 85.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_f.blotch_seed) + 311
	var warmth := _skin.lerp(Color("#AE4738"), 0.542)
	var shine := Color("#FFE9DA")
	for side in [-1.0, 1.0]:
		var apex_x := _X + 0.57 * _EW * float(_f.get("malar_width", 1.0))
		var apex_y := _E + float(_f.get("malar_height", 0.16))
		var cheek := _px(side * (apex_x - 0.076), apex_y + 0.074 + float(_f.get("cheek_drop", 0.0)))
		var effort := maxf(float(_f.brow_in), float(_f.smile) * 0.82 + side * float(_f.smirk) * 0.23)
		# Na pose de estúdio a revelação já aquece a pele: o rubor fica contido (senão vira blush).
		var flush_k := 0.5 if look.get("studio_pose", false) else 1.0
		_soft_spot(cheek, _fw * 0.349, _fh * 0.192, Color(warmth, (0.168 + 0.149 * effort) * float(_f.get("skin_flush", 0.75)) * flush_k))
		if _s >= 148.0:
			# Subtom quente junto às asas do nariz e reflexo difuso
			# sob a têmpora. As marcas acompanham a face ao girar.
			var flush := _skin.lerp(Color("#B64636"), 0.51)
			_soft_spot(_pxn(side * _NW * 0.936, _N - 0.052), _fw * 0.157, _fh * 0.089, Color(flush, 0.178 + 0.111 * effort))
			var temple := _bez(_px(side * 0.798, _E - 0.197), _px(side * 0.958, _E + 0.063), _px(side * 0.817, _E + 0.373), 9)
			# (3.82: o azul da têmpora direita lia como mancha de sujeira na pele)
			var edge_color := Color("#FFDCC2") if side < 0.0 else Color("#F3E3DA")
			_skin_band(temple, _fw * 0.078, Color(edge_color, 0.08))
		var cheekbone := _px(side * apex_x, apex_y)
		if _s >= 108.0 and _mouth_line.size() >= 15:
			_midface(float(side), cheekbone, _px(side * (_X - _EW * 0.9), _E + 0.045))
		# A luz da maçã segue a normal da pele. Abaixo dela a sombra
		# se aprofunda conforme diminui o volume da bochecha.
		var hollow := clampf(1.38 - float(_f.get("buccal", 1.0)), 0.0, 1.0)
		_soft_spot(_px(side * 0.716, _M - 0.014), _fw * 0.186, _fh * 0.24, Color(_skin.darkened(0.48), 0.14 * hollow))
		var crease := PackedVector2Array()
		for j in 10:
			var t := j / 9.0
			crease.append(_px(side * (_NW * 0.89 + (_MW * 1.19 - _NW * 0.89) * pow(t, 0.65)), lerpf(_N - 0.022, _M + 0.04, t)))
		_fade_line(crease, Color(_skin.darkened(0.55), 0.044 + 0.092 * float(_f.aging)), _fw * 0.036)
	if _s < 135.0:
		return
	# Pigmentação discreta e granulação com a semente do atleta.
	# As duas maçãs e a ponte do nariz são amostradas separadamente.
	var clear := clampf(float(_f.get("skin_clear", 0)), 0.0, 1.0)
	var panel := FaceShade.studio_basis(self) * FaceShade.studio_key(_soft, bool(look.get("studio_pose", false)), _drawn_card)
	var incidence := Vector2(panel.x, panel.y).normalized()
	for side in [-1.0, 1.0]:
		for j in 42:
			var ofs := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf())
			var xy := _px(side * (0.49 + ofs.x * 0.265), _E + 0.211 + ofs.y * 0.106 - 0.031 * ofs.x)
			var tint := fs.lit(_skin, (xy - _hc) / _fw)
			var pigment := tint.lerp(Color("#793826"), 0.21).darkened(0.384)
			var alpha := (1.0 - 0.51 * clear) * rng.randf_range(0.084, 0.243)
			# A parede iluminada do poro fica em oposição à margem escura.
			var radius := _fw * rng.randf_range(0.0036, 0.0084)
			_r_circle(xy, radius, Color(pigment, alpha))
			_r_circle(xy - incidence * radius * 1.26, radius * 0.78, Color(tint.lerp(shine, 0.45), alpha * 0.7))
	_skin_grain(clear, fs, incidence)
	_vellus(fs, clear, incidence)
	var spec := (0.236 + 0.122 * clampf(float(_f.get("skin_i", 3)) / 9.0, 0.0, 1.0)) * float(_f.get("skin_gloss", 1.0))
	for patch: Vector4 in [Vector4(-0.20, -0.38, 0.29, 0.089), Vector4(-0.53, _E + 0.14, 0.19, 0.064), Vector4(0.51, _E + 0.14, 0.133, 0.052), Vector4(_ND - 0.025, _N - 0.06, 0.084, 0.045)]:
		for j in 31:
			var ofs := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf())
			var pt := _px(patch.x + ofs.x * patch.z, patch.y + ofs.y * patch.w)
			if _beard_cover(pt) < 0.12:
				var exposure := fs.gloss((pt - _hc) / _fw)
				var shine_k := spec * (0.264 + 1.554 * exposure) * (1.0 - 0.8 * ofs.length_squared())
				if _drawn_card:
					shine_k *= 0.83
				_r_circle(pt, maxf(0.19, _fw * rng.randf_range(0.002, 0.007)), Color(shine, shine_k))


## 3.82: nas fotos de estúdio o queixo e o buço recebem luz rebatida. No desenho saíam bem mais escuros.
func _lower_fill() -> void:
	var tone := FaceGen.toned(_skin, 4.0, 0.0)
	_soft_spot(_px(0.0, 0.97), _fw * 0.62, _fh * 0.24, Color(tone, 0.42 if bool(_f.get("fem", false)) else 0.24))
	_soft_spot(_px(0.0, lerpf(_N, _M, 0.55)), _fw * 0.36, _fh * 0.09, Color(tone, 0.3))


## Penugem curta visível contra o painel de recorte. Cada triângulo
## afina na ponta, com a raiz apoiada no plano lateral da face. Uma
## única malha acompanha a projeção e fica atrás da barba e do cabelo.
func _vellus(fs: FaceShade, clear: float, light: Vector2) -> void:
	# (3.82: abaixo disso cada pelo cabia em um pixel e virava ponto branco no contorno)
	if _s < 300.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_f.blotch_seed) + 11021
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for side: float in [-1.0, 1.0]:
		var panel := Color("#FFE6C8") if side < 0.0 else Color("#D9E8FC")
		for i in 92:
			var v := rng.randf_range(0.06, 0.805)
			var inward := lerpf(0.007, 0.23, rng.randf() ** 2)
			var pos := _px(side * (_hw(v) - inward), _chin_v(v))
			var tangent := (_px(side * (_hw(v + 0.024) - inward), _chin_v(v + 0.024)) - pos).normalized()
			var shaft := tangent.rotated(-side * rng.randf_range(0.021, 0.72))
			var length := _fw * rng.randf_range(0.012, 0.035)
			var half_width := _fw * rng.randf_range(0.0012, 0.0031) * shaft.orthogonal()
			var mask := 1.0 - smoothstep(0.04, 0.44, _beard_cover(pos))
			if mask <= 0.0:
				continue
			var q := (pos - _hc) / _fw
			var fresnel := 1.0 - smoothstep(0.016, 0.23, inward)
			var glint := (0.21 + 0.57 * fresnel + 0.25 * fs.gloss(q)) * (0.59 + 0.4 * absf(light.dot(shaft)))
			var tint := fs.lit(_skin, q).lerp(panel, clampf(glint, 0.0, 1.0))
			var a := mask * (1.0 - 0.37 * clear) * (0.15 + 0.19 * fresnel)
			var n := pts.size()
			pts.append(pos - half_width)
			pts.append(pos + half_width)
			pts.append(pos + shaft * length)
			colors.append(Color(tint, a))
			colors.append(Color(tint, a))
			colors.append(Color(tint, 0))
			indices.append_array([n, n + 1, n + 2])
	if not indices.is_empty():
		_r_tri(indices, pts, colors)


## Uma malha de pequenos poros, cada um com uma borda de luz e uma
## depressão. A posição depende só do atleta e acompanha a projeção da pele.
func _skin_grain(clear: float, fs: FaceShade, incidence: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_f.blotch_seed) + 47
	var centers := [Vector4(-0.227, -0.389, 0.342, 0.157), Vector4(0.196, -0.371, 0.311, 0.139),
		Vector4(-0.477, _E + 0.248, 0.315, 0.143), Vector4(0.477, _E + 0.248, 0.315, 0.143),
		Vector4(_ND, _N - 0.097, _NW * 0.76, 0.084),
		Vector4(-0.709, _E + 0.14, 0.136, 0.092), Vector4(0.709, _E + 0.14, 0.136, 0.092),
		Vector4(_ND * 0.6, _E + 0.091, _BW * 1.28, 0.127)]
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var ids := PackedInt32Array()
	var pressure := (0.44 + 0.163 * float(_f.aging)) * (1.0 - 0.47 * clear)
	var cross_light := incidence.orthogonal()
	var rough := clampf(float(_f.get("skin_roughness", 0.51)), 0.39, 0.66)
	# Pequenos grupos de pigmento na linha das maçãs e na testa.
	# Os locais não são sorteados de novo ao mudar de expressão.
	var sun := RandomNumberGenerator.new()
	sun.seed = int(_f.get("cranial_seed", _f.texture_seed)) ^ 0xa208
	var depth := sun.randf_range(0.038, 0.24) * (1.0 - clear * 0.56 + float(_f.aging) * 0.54)
	for patch: Vector4 in centers:
		if patch.z > 0.27:
			for cluster in 4:
				var loc := Vector2.from_angle(sun.randf() * TAU) * sqrt(sun.randf()) * 0.86
				var color := _skin.lerp(Color("#853C21"), sun.randf_range(0.22, 0.54)).darkened(0.41)
				for i in 4:
					var pos := loc + Vector2.from_angle(sun.randf() * TAU) * sun.randf_range(0.03, 0.196)
					var pt := _px(patch.x + pos.x * patch.z, patch.y + pos.y * patch.w)
					var ra := _fw * sun.randf_range(0.008, 0.031)
					var size_x := Vector2(ra, 0.0)
					var size_y := Vector2(0.0, ra * sun.randf_range(0.42, 0.94))
					var k := points.size()
					points.append_array([pt - size_x, pt + size_y, pt + size_x, pt - size_y, pt])
					for edge in 4:
						colors.append(Color(color, 0.0))
						ids.append_array([k + edge, k + ((edge + 1) % 4), k + 4])
					colors.append(Color(color, depth * sun.randf_range(0.41, 1.0)))
		for j in (68 if patch.z > 0.27 else 31):
			var d := Vector2.from_angle(TAU * rng.randf()) * sqrt(rng.randf())
			var center := _px(patch.x + patch.z * d.x, patch.y + patch.w * d.y)
			var q := (center - _hc) / _fw
			var base := fs.lit(_skin, q)
			var exposure := fs.gloss(q)
			var low := base.darkened(0.58)
			var high := base.lerp(Color("#FFEFE5"), 0.254 + 0.689 * exposure)
			var width := _fw * rng.randf_range(0.0055, 0.012)
			# Os poros aparentam ser menores de perfil e se distendem
			# perto da boca ao sorrir. Não muda o sorteio da textura.
			var across := cross_light * width * (0.98 + rough * 0.36 - 0.67 * q.x * q.x)
			var stretch := 1.0 + float(_f.smile) * 0.41 * smoothstep(_E, _M, patch.y)
			var along := incidence * width * stretch * (0.56 + 0.76 * rough)
			var a := pressure * rng.randf_range(0.22, 0.61) * (1.0 - 0.61 * d.length_squared())
			var n := points.size()
			points.append(center - across)
			points.append(center + along)
			points.append(center + across)
			points.append(center - along)
			points.append(center)
			colors.append(Color(low, 0))
			colors.append(Color(low, a * 0.16))
			colors.append(Color(high, 0))
			colors.append(Color(high, a * (0.38 + exposure)))
			colors.append(Color(low, a))
			ids.append_array([n, n+1, n+4, n+1, n+2, n+4, n+2, n+3, n+4, n+3, n, n+4])
	_r_tri(ids, points, colors)


func _pupil_ratio() -> float:
	return (0.365 if _drawn_card else 0.321) + float(int(_f.texture_seed) & 15) * 0.0053 + 0.019 * _soft


func _pupil(ic: Vector2, ir: float, sclera: PackedVector2Array, cornea: float) -> void:
	var radius := ir * _pupil_ratio()
	for piece in Geometry2D.intersect_polygons(_ellipse(ic, radius * cornea, radius, 16), sclera):
		_fill(piece, Color("#100E0F"))


## A maior curvatura da córnea desloca a imagem do painel para
## junto da pupila. A ligação ao globo faz o reflexo se deslocar
## menos que a íris ao olhar de lado. Ambos os olhos veem o mesmo painel.
func _corneal_glint(e: Dictionary) -> Vector2:
	var basis := FaceShade.studio_basis(self)
	var bisector := (basis * (FaceShade.studio_key(_soft, bool(look.get("studio_pose", false)), _drawn_card) + Vector3.BACK)).normalized()
	var radius: float = e.ir
	var aim: Vector2 = e.ic - e.c
	var offset := Vector2(bisector.x, bisector.y) - 0.52 * aim / radius
	return e.ic + offset.limit_length(0.63) * radius * 0.923


## A oclusão da pálpebra corta também o halo, sobretudo após lesão.
func _panel_glint(center: Vector2, extent: Vector2, sclera: PackedVector2Array, color: Color) -> void:
	for piece in Geometry2D.intersect_polygons(_ellipse(center, extent.x, extent.y, 12), sclera):
		_radial(_centroid(piece), piece, 2, func(p: Vector2, _t: float, _i: int) -> Color:
			var d := ((p - center) / extent).length_squared()
			return Color(color, color.a * (1.0 - smoothstep(0.142, 1.0, d))))


## O menisco lacrimal se acumula junto ao ponto lacrimal e afina nas
## extremidades. A altura é limitada pela abertura em cada trecho do olho.
func _tear_film(e: Dictionary, glint: Vector2) -> void:
	var lower: PackedVector2Array = e.lower
	var upper: PackedVector2Array = e.upper
	var ir: float = e.ir
	var side := signf(lower[-1].x - lower[0].x)
	var lens := clampf(inverse_lerp(lower[0].x, lower[-1].x, glint.x), 0.19, 0.81)
	var wet := 0.52 + 0.23 * _soft + 0.12 * float(_f.squint)
	var peak := PackedVector2Array()
	var light := PackedColorArray()
	var fluid := PackedVector2Array()
	var phase := (int(_f.texture_seed) & 63) * 0.32 + side * 2.79
	for i in lower.size():
		var t := float(i) / (lower.size() - 1)
		var depth := minf(ir * (0.085 + 0.081 * _g(t - 0.114, 0.163)), (lower[i].y - upper[i].y) * 0.27)
		fluid.append(lower[i] - Vector2(0.0, depth))
		peak.append(lower[i] - Vector2(0.0, depth * 0.56))
		var reflections := 0.72 * _g(t - lens, 0.086) + 0.43 * _g(t - 0.14, 0.043) + 0.22 * _g(t - 0.76, 0.087)
		var breakup := 0.86 + 0.139 * sin(i * 3.72 + phase)
		light.append(Color("#FFF6E9", wet * reflections * breakup))
	_strip(fluid, lower, 2, func(_p: Vector2, t: float, w: float) -> Color:
		var pink := _g(t - 0.092, 0.094)
		var tone := Color("#F4EBDF").lerp(Color("#D07972"), pink)
		return Color(tone, (0.14 + 0.143 * pink) * sin(PI * w) * sin(PI * t)))
	_r_polyline_colors(peak, light, maxf(0.274, ir * 0.077), true)
	var caruncle := lower[1].lerp(upper[1], 0.31)
	var visible := 1.0 - 0.73 * float(_f.get("epicanthic", 0.0))
	_soft_spot(caruncle, ir * 0.39, ir * 0.231, Color("#A15346", 0.365 * visible))
	_soft_spot(caruncle + Vector2(side * ir * 0.082, 0), ir * 0.108, ir * 0.073, Color("#FFDCD0", 0.369 * visible))


## Os cílios nascem em pequenos grupos, com os fios laterais mais
## compridos. As pontas voltam para cima, as raízes acompanham a curva
## da pálpebra em vez de formar uma linha escura de espessura constante.
func _lash_tips(e: Dictionary) -> void:
	var upper: PackedVector2Array = e.upper
	var lower: PackedVector2Array = e.lower
	var ir: float = e.ir
	var side := signf(upper[-1].x - upper[0].x)
	var density := clampf(0.47 + 0.36 * float(_f.get("lash_heavy", 0.0)) + 0.18 * float(_f.get("liner", 0.0)), 0.39, 1.0)
	var dye := _skin.darkened(0.779).lerp(Color("#180F0D"), 0.45)
	var r := RandomNumberGenerator.new()
	r.seed = int(_f.texture_seed) * 19 + 403 + int(side)
	var count := 9 + int(6.0 * density)
	for j in count:
		var u := (j + r.randf_range(0.1, 0.9)) / count
		var x := 3.54 + u * 10.13
		var k := int(x)
		var a := upper[k].lerp(upper[k+1], x - k)
		var fraction := smoothstep(0.0, 0.72, u)
		var len := ir * (0.17 + 0.39 * fraction) * r.randf_range(0.56, 1.0) * (0.75 + 0.57 * density)
		var angle := lerpf(0.08, 1.17, u) + r.randf_range(-0.21, 0.21)
		var d := Vector2(sin(angle) * side, -cos(angle))
		var end := a + d * len
		var bend := a.lerp(end, 0.49) + Vector2(side, 1.0) * len * 0.153
		var weight := (0.36 + 0.39 * fraction) * density * r.randf_range(0.76, 1.25)
		var colors := PackedColorArray([Color(dye, weight), Color(dye, weight * 0.73), Color(dye, 0.0)])
		_r_polyline_colors(PackedVector2Array([a, bend, end]), colors, ir * 0.108, true)
		if j % 3 != 0:
			_r_polyline_colors(PackedVector2Array([a + Vector2(ir * 0.091 * side, 0.0), bend, end + Vector2(ir * 0.118 * side, 0.0)]), colors, ir * 0.071, true)
		if j % 2 == 0:
			var low := lower[k].lerp(lower[k+1], x - k) + Vector2(0, ir * 0.143)
			var tip := low + Vector2(side * u, 0.87) * len * 0.497
			_r_polyline_colors(PackedVector2Array([low, tip]), PackedColorArray([Color(dye, 0.54 * weight), Color(dye, 0)]), ir * 0.063, true)


## Acabamento dos olhos por cima da luz por malha: a sombra da órbita apaga o branco e a íris, e
## olho apagado é rosto sem vida. Devolve um pouco de luz ao branco, acende a metade de baixo da
## íris (a luz atravessa a córnea e sai do outro lado), refaz o reflexo e a linha dos cílios.
## Contato do osso orbital com a pálpebra e o sulco lacrimal. Cada faixa
## segue o traçado daquele olho, inclusive após inchaço ou semicerramento.
func _card_orbit(e: Dictionary) -> void:
	var upper: PackedVector2Array = e.upper
	var lower: PackedVector2Array = e.lower
	var arch: PackedVector2Array = e.arch
	var ir: float = e.ir
	var side := signf(upper[-1].x - upper[0].x)
	var knit := clampf(float(_f.brow_in), 0.0, 1.0)
	var lift := _malar_lift(side)
	var socket := _skin.darkened(0.64).lerp(Color("#381C21"), 0.28)
	var return_light := _skin.lerp(Color("#F8DFC4"), 0.37)
	var orbital := PackedVector2Array()
	var lid := PackedVector2Array()
	for j in arch.size():
		var t := float(j) / (arch.size() - 1)
		orbital.append(arch[j] - Vector2(0, ir * (0.53 + sin(PI*t) * 1.426)))
		lid.append(lower[j] + Vector2(-side * ir * (1.0 - t) * 0.314, ir * (0.264 + 1.32 * sin(t*PI)) * (1.0 - 0.283 * lift)))
	_strip(orbital, arch, 4, func(_p: Vector2, t: float, w: float) -> Color:
		var weight := _g(t - 0.351, 0.394) * (0.72 + 0.36 * knit)
		return Color(socket, weight * (0.284 + 0.076 * side) * sin(w*PI)))
	_strip(lower, lid, 4, func(_p: Vector2, t: float, w: float) -> Color:
		var scale := _g(t - 0.402, 0.365) * (0.68 + 0.31 * _k[14] + 0.28 * lift)
		var half := _g(w - 0.327, 0.241)
		return Color(socket.lerp(return_light, half), scale * sin(w*PI) * (0.268 - 0.082 * side)))
	_strip(upper, lower, 3, func(_p: Vector2, t: float, w: float) -> Color:
		var taper := sin(t*PI)
		return Color(Color("#231719"), taper * (0.286 + knit * 0.12) * pow(1.0 - w, 2.8)))


func _eyes_finish() -> void:
	_sclera_lift = (1.0 - 0.6 * clampf(float(_f.get("skin_i", 3)) / 9.0, 0.0, 1.0)) * (0.6 if _s < 140.0 else 1.0) * (0.5 + 0.5 * smoothstep(64.0, 150.0, _s))
	for e: Dictionary in _eye_fin:
		var sclera: PackedVector2Array = e["sclera"]
		var ic: Vector2 = e["ic"]
		var ir: float = e["ir"]
		var cen: Vector2 = e["c"]
		var lw: float = e["lw"]
		var iris: Color = e["iris"]
		var gc := _corneal_glint(e)
		if _drawn_card:
			_card_orbit(e)
		_radial(cen, sclera, 4 if _s >= 140.0 else 3, func(p: Vector2, t: float, _i: int) -> Color:
			# Só o branco: a íris e a pupila ficam como estão
			return Color(0.918, 0.93, 0.96, (0.058 + 0.029 * _soft) * _sclera_lift * (1.0 - t * t) * smoothstep(ir * 0.92, ir * 1.2, p.distance_to(ic))))
		if _s >= 90.0:
			# A luz atravessa a córnea. O fundo da íris recebe o
			# reflexo oposto à fonte, inclusive sob a pálpebra baixa.
			var reflected := ic - gc
			var at := ic + Vector2(reflected.x * 0.56, ir * 0.493)
			_panel_glint(at, Vector2(ir * 0.725, ir * 0.384), sclera, Color(iris.lightened(0.237), 0.204 * smoothstep(0.15, 0.6, iris.v)))
		# Linha úmida, carúncula e sombra fina do tarso no globo.
		if _s >= 110.0:
			var lower: PackedVector2Array = e.lower
			var upper: PackedVector2Array = e.upper
			# A faixa de sombra da pálpebra superior ancora a íris. A
			# umidade na pálpebra inferior só reflete no centro.
			# Espessura móvel da pálpebra. A prega dobra sobre o globo com
			# sombra na dobra, luz na borda e o canto lateral mais fechado.
			var arch: PackedVector2Array = e.arch
			var hood := clampf(float(_f.get("lid", 0.0)) + 0.42 * float(_f.get("hood_outer", 0.0)) + (0.28 if bool(_f.hooded) else 0.0), 0.0, 1.0)
			var mono := bool(_f.monolid)
			var socket := _skin.darkened(0.59).lerp(Color("#321F1B"), 0.22)
			# A margem da pálpebra projeta sombra sobre o terço superior
			# da íris, com a maior profundidade junto ao tarso.
			var shade_band := PackedVector2Array()
			for j in upper.size():
				shade_band.append(upper[j].lerp(lower[j], 0.39))
			_strip(upper, shade_band, 3, func(_p: Vector2, t: float, w: float) -> Color:
				return Color(socket.darkened(0.28), (0.437 + 0.13 * hood) * pow(1.0 - w, 1.7) * sin(PI * t)))
			# Na transição da pálpebra para o globo, a sombra
			# envolve a esclera e se dissipa no canto externo.
			var lens := clampf(inverse_lerp(upper[0].x, upper[-1].x, ic.x), 0.0, 1.0)
			_strip(upper, lower, 5, func(_p: Vector2, t: float, w: float) -> Color:
				var loss := _g(t, 0.236) + _g(t - 1.0, 0.239)
				var depth := loss * (0.146 + 0.124 * w)
				return Color(socket.lerp(Color("#8D5349"), 0.376), depth))
			_strip(arch, upper, 5, func(_p: Vector2, t: float, w: float) -> Color:
				var dome := exp(-pow((t - lens) / 0.281, 2.0))
				var weight := sin(PI * t) * (0.58 if mono else 0.9)
				var shade := _g(w - 0.63, 0.25) * (0.47 + 0.529 * dome)
				var lid_tone := socket.lerp(_skin.lightened(0.144), shade)
				return Color(lid_tone, weight * 0.592 * sin(PI * w)))
			if not mono:
				_skin_band(arch, ir * 0.433, Color(socket, 0.262 + hood * 0.139))
				_fade_line(arch, Color(socket, 0.223), lw * 0.338)
			_fade_line(upper, Color(_skin.darkened(0.62), 0.129), lw * 2.23)
			_fade_line(upper, Color(_skin.darkened(0.68), 0.359), lw * 0.71)
			if look.get("studio_pose", false):
				# Foto oficial: com o painel acima da lente, a órbita entre a sobrancelha e a
				# prega fica na sombra e a linha dos cílios de cima lê escura. É o que tira o
				# olhar de boneco (olho claro "colado" na pele lisa).
				_soft_spot(arch[arch.size() / 2] - Vector2(0, ir * 0.3), ir * 3.1, ir * 1.45, Color(socket, 0.24 + 0.06 * hood))
				_fade_line(upper, Color(Color("#1C1311"), 0.46), lw * 1.3)
			_fade_line(lower, Color(_skin.lerp(Color("#AF6151"), 0.38), 0.413), lw * 0.584)
			if int(_f.expr) == 7 or _k[14] > 0.41:
				var bag := _bez(lower[1] + Vector2(0, ir * 0.29), lower[6] + Vector2(0, ir * 1.14), lower[13] + Vector2(0, ir * 0.26), 10)
				var cool := _skin.lerp(Color("#5A3445"), 0.53).darkened(0.19)
				var weight := 0.47 if int(_f.expr) == 7 else 0.22 * _k[14]
				_skin_band(bag, ir * 1.07, Color(cool, weight))
				_fade_line(bag, Color(cool, weight * 0.49), ir * 0.16)
			# O tarso inferior forma uma faixa de pele curva sob os cílios.
			# O bordo perde espessura ao chegar ao canto interno.
			var lid_edge := PackedVector2Array()
			for j in lower.size():
				var t := j / float(lower.size() - 1)
				lid_edge.append(lower[j] + Vector2(0, ir * (0.064 + (0.33 + 0.21 * t) * sin(PI * t))))
			_strip(lower, lid_edge, 3, func(_p: Vector2, t: float, w: float) -> Color:
				var band := sin(PI * t)
				var top := _skin.lightened(0.143).lerp(Color("#B5746A"), 0.117)
				return Color(top.lerp(socket, w * w), band * (0.347 - 0.198 * w)))
			var fold := PackedVector2Array()
			var sign_x := signf(cen.x - _hc.x)
			for j in range(1, 13):
				var t := j / 14.0
				fold.append(lower[j] + Vector2(-sign_x * ir * (0.36 - 0.23 * t), ir * (0.214 + 0.399 * sin(PI * t) + 0.161 * t)))
			_skin_band(fold, ir * 0.353, Color(socket, 0.126 + 0.094 * _k[10]))
			_fade_line(fold, Color(socket, 0.112 + 0.092 * _k[10]), lw * 0.632)
			# Abaixo da pálpebra, o sulco lacrimal começa junto à raiz do
			# nariz e desaparece onde a bochecha começa a ganhar volume.
			var trough := _bez(lower[1], lower[2] + Vector2(-sign_x * ir * 0.6, ir * 1.02), lower[9] + Vector2(0, ir * 1.21), 9)
			_fade_line(trough, Color(socket, 0.096 + 0.09 * _k[14] + 0.08 * _k[10]), lw * 1.55)
			_soft_spot(upper[0] - Vector2(sign_x * ir * 0.41, ir * 0.48), ir * 0.81, ir * 1.13, Color(socket, 0.126))
			var canthus := upper[-1]
			_soft_spot(canthus + Vector2(sign_x * ir * 0.28, 0), ir * 0.94, ir * 0.74, Color(socket, 0.17))
			# O feixe externo do orbicular comprime a pele junto à têmpora
			# quando o sorriso chega aos olhos. No repouso fica só o sulco úmido.
			var pull := clampf(float(_f.squint) + 0.61 * _malar_lift(sign_x) + 0.47 * float(_f.aging), 0.0, 1.0)
			if pull > 0.16 and _s >= 135.0:
				for j in 2:
					var rise := -0.214 if j == 0 else 0.357
					var a := canthus + Vector2(sign_x * ir * 0.107, ir * rise * 0.41)
					var mid := a + Vector2(sign_x * ir * 0.507, ir * rise * 0.2)
					var end := a + Vector2(sign_x * ir * (0.627 + 0.487 * pull), ir * rise)
					var line := _bez(a, mid, end, 6)
					_skin_band(line, lw * 1.04, Color(socket, pull * 0.395))
					for k in line.size():
						line[k].y += ir * 0.103
					_fade_line(line, Color(_skin.lightened(0.33), 0.179 * pull), lw * 0.62)
		_pupil(ic, ir, sclera, e.cornea)
		# Reflexo lateral do painel de luz, sempre recortado na córnea.
		if _s >= 140.0:
			var rim_light := ic + Vector2(ir * 0.58, -ir * 0.18)
			_panel_glint(rim_light, Vector2(ir * 0.144, ir * 0.309), sclera, Color(0.76, 0.84, 0.94, 0.234))
		if _s >= 110.0:
			var size_px := Vector2(maxf(0.384, ir * 0.168), maxf(0.291, ir * 0.127))
			if _drawn_card:
				size_px *= Vector2(0.93, 0.72)
			_panel_glint(gc, size_px * 2.54, sclera, Color(0.82, 0.91, 1.0, 0.197))
			_panel_glint(gc, size_px, sclera, Color(1.0, 0.99, 0.96, 0.877))
			_tear_film(e, gc)
		elif Geometry2D.is_point_in_polygon(gc, sclera):
			# Uma única amostra pequena, macia e limitada à pálpebra.
			# O círculo de raio fixo desaparecia em algumas posições subpixel.
			var extent := maxf(0.59, ir * 0.219)
			_panel_glint(gc, Vector2(extent, extent * 0.836), sclera, Color(1.0, 0.99, 0.96, 0.692))
		if not bool(e["fem"]):
			# Linha dos cílios de cima: firme de novo depois da sombra (fina: grossa virava delineador)
			_fade_line(e["upper"], Color(0.1, 0.07, 0.06, 0.19), lw * 0.49)
		if _s >= 150.0:
			_lash_tips(e)


## Força da sobrancelha do atleta na foto, sobre a do desenho (1 = igual).
func _brow_seen() -> float:
	return clampf(float((look.get("tm", [100, 0, 0]) as Array)[0]) * 0.01, 0.15, 2.2)


## Íris com cor de gente: amarelos e oliva muito vivos (que davam cara de réptil) puxam para um
## castanho esverdeado, e nenhuma íris fica saturada demais.
static func _iris_natural(c: Color) -> Color:
	var yellow := smoothstep(0.05, 0.1, c.h) * (1.0 - smoothstep(0.2, 0.26, c.h))
	# Amarelo e oliva puxam para o mel/castanho-esverdeado (amarelo vivo é olho de réptil)
	var h := lerpf(c.h, 0.075 if c.h < 0.15 else 0.27, 0.5 * yellow)
	# A íris clara recebe o azul do painel de luz. Compensa o excesso
	# de saturação e preserva a separação entre pupila e íris escura.
	var light := smoothstep(0.37, 0.84, c.v)
	# 3.82: o castanho-escuro continua castanho. O teto de saturação valia para todos e todo olho saía cinza-claro.
	var deep := 1.0 - smoothstep(0.2, 0.5, c.v)
	var sat := minf(c.s * (1.0 - 0.45 * yellow * (1.0 - deep)), lerpf(0.412 - 0.172 * light, 0.62, deep))
	var value := c.v * (1.0 - 0.17 * yellow - 0.181 * light) + 0.041 * (1.0 - light)
	return Color.from_hsv(h, sat, value, c.a)


func _brows(rng: RandomNumberGenerator) -> void:
	var f := _f
	var col: Color = (f.get("brow_col", f["beard_col"]) as Color).darkened(0.12)
	if int(f["hair_i"]) in [4, 5, 9, FaceGen.HC_HONEY]: # loiros naturais: sobrancelha no tom do cabelo; tinta não muda a sobrancelha
		col = (f["hair"] as Color).darkened(0.35)
		# 1.60: o loiro escurecido caía num verde-oliva; sobrancelha loira de verdade é castanho-clara
		col = col.lerp(Color("#7A5A40"), 0.65)
	elif int(f["hair_i"]) in [6, 8]:
		# 1.64: ruivo e acaju naturais têm sobrancelha acobreada, mais clara e menos viva que o cabelo
		# (a conta de baixo puxava o azul para metade do vermelho e a sobrancelha ruiva saía rosa)
		col = (f["hair"] as Color).darkened(0.15).lerp(Color("#7A4E36") if int(f["hair_i"]) == 6 else Color("#3E2A21"), 0.55)
	if _skin.get_luminance() < 0.5 and col.get_luminance() > _skin.get_luminance() * 0.8:
		# Em pele morena e negra a sobrancelha é escura mesmo com o cabelo descolorido
		col = Color("#2E2018")
	col.g = minf(col.g, col.r * 0.84)
	# 1.64: o azul sobe só até perto do verde (acima dele a cor vira rosa ou roxa)
	col.b = maxf(col.b, minf(col.r * 0.5, col.g * 0.88))
	col = col.lerp(_skin, 0.139).darkened(0.145 * smoothstep(0.28, 0.66, col.v))
	var ew := _fw * _EW
	# Homens: sobrancelha mais cheia (fina como a feita delas ficava com cara de depilada)
	var th := _fw * clampf(float(f["brow_t"]) * 1.123, 0.059, 0.123) * (1.23 if bool(f.get("fem", false)) else 1.5)
	var arch := _fw * lerpf(float(f["brow_arch"]), 0.046 if bool(f.get("fem", false)) else 0.033, 0.356)
	var tilt := _fw * clampf(float(f["brow_tilt"]) * 0.666 + 0.233 * float(f.get("brow_rest", 0.0)), -0.073, 0.085)
	# 1.60: a cauda não passa do canto do olho até a têmpora (virava um risco comprido)
	# A cauda não invade a costeleta nos crânios estreitos.
	if _drawn_card:
		th *= 0.912 + 0.093 * _arch_relief
		arch *= 0.712 + 0.221 * float(f.get("brow_peak", 0.0))
		tilt += _fw * 0.137 * float(f.get("brow_rest", 0.0))
	var limit := (_skull_rx(0.17) * 0.817 - _X) * _fw + ew * 1.05
	var blen := minf(limit, ew * 2.45 * clampf(float(f["brow_len"]) / 0.45, 0.926, 1.112))
	var dens: float = f["brow_dens"]
	# De perto os pelos ficam finos e em maior número (sorteio próprio para os extras)
	var fine := _s >= 140.0
	var wline := maxf(0.327, _s * 0.00168) if fine else maxf(0.6, _s * 0.0034)
	var xr := RandomNumberGenerator.new()
	xr.seed = int(f["texture_seed"]) + 53
	var peak: float = float(f.get("brow_peak", 0.0))
	var messy: float = float(f.get("brow_messy", 0.0))
	var raise: float = float(f.get("brow_raise", 0.0))
	var knit: float = float(f.get("brow_in", 0.0))
	var uneven: float = float(f.get("brow_uneven", 0.0))
	var slit: int = int(f.get("brow_slit", 0))
	# Sobrancelha feita (mulheres): formato limpo, cauda fina, pelos alinhados e preenchida de lápis
	var clean: float = float(f.get("brow_clean", 0.0))
	var bfill: float = float(f.get("brow_fill", 0.0))
	col = col.darkened(0.12 * bfill + 0.2 * float(f.get("brow_bold", 0.0)))
	var slit_n := slit % 10
	var slit_side := slit / 10
	for sx: float in [-1.0, 1.0]:
		var cx := _hc.x + sx * _X * _fw
		var tension := maxf(0.0, knit) * (1.0 - 0.186 * sx * uneven)
		var lift := _malar_lift(sx)
		var brow_shape := 0.5 + 0.5 * sin(float(int(f.texture_seed) % 3517) * 1.67 + sx * 0.513)
		# 1.60: nos homens a sobrancelha fica mais perto do olho (o vão alto dava cara de espanto)
		var rest := lerpf(float(f["brow_gap"]), 0.168 if bool(f.get("fem", false)) else 0.15, 0.23)
		var by := _orbit_y(sx) - rest * (0.816 if bool(f.get("fem", false)) else 0.739) * _fh
		by -= sx * _fh * (float(f.get("brow_lift", 0.0)) + 0.011 * float(f.smirk))
		# Expressão: sobrancelhas sobem (surpresa), descem e se juntam (bravo), uma sobe (desconfiado)
		by -= _fh * (raise * 0.063 + 0.055 * maxf(0.0, uneven * sx) - 0.016 * lift)
		var x0 := cx - sx * ew * (1.063 + 0.171 * knit + 0.074 * brow_shape)
		var path := PackedVector2Array()
		var thick := PackedFloat32Array()
		for i in 12:
			var t := float(i) / 11.0
			var x := x0 + sx * blen * t
			var high := 0.587 + _orbital_axis * 0.054 + 0.119 * brow_shape
			var y := by - arch * sin(PI * minf(t / high, 1.0) * 0.5) * (1.0 - 0.83 * smoothstep(high, 1.079, t)) - tilt * t
			if peak > 0.0:
				# Angulosa: sobe reto até o pico e cai reto
				var pointed := by - arch * (t / high if t < high else 1.0 - (t - high) * 2.2) - tilt * t
				y = lerpf(y, pointed, clampf(peak, 0.25, 0.61))
			y += knit * _fh * 0.062 * pow(1.0 - t, 1.3) - tension * _fh * 0.032 * t
			y -= _fw * (0.027 * lift * t + 0.021 * brow_shape * sin(t * PI))
			y += _fw * (0.012 * (1.0 - t) - 0.021 * _orbital_axis * t + 0.033 * smoothstep(0.62, 1.0, t))
			# Mesmo franzindo o cenho, a cabeça da sobrancelha fica sobre a
			# dobra, sem cortar a pálpebra. A cauda termina antes da têmpora.
			if _drawn_card:
				var medial := 1.0 - smoothstep(0.07, 0.68, t)
				var tail := smoothstep(0.59, 1.0, t)
				var stress := clampf(0.59 * tension + 0.52 * float(f.squint), 0.0, 1.0)
				y += _fw * (0.039 * stress * medial + 0.024 * tail - 0.026 * lift * tail)
				y -= _fw * (0.054 * sx * uneven + 0.025 * sx * float(f.smirk)) * (1.0 - 0.43 * tail)
				x += sx * _fw * (0.034 * t - 0.023 * stress * medial)
			var baseline := _orbit_y(sx) - _fw * (0.064 + 0.047 * sin(PI * t)) - th * 0.48
			if _eye_fin.size() == 2:
				var ridge: PackedVector2Array = _eye_fin[0 if sx < 0.0 else 1].arch
				baseline = minf(baseline, _lid_limits(ridge, ridge, x).x - th * 0.384)
			if _drawn_card:
				# Rampa suave até o limite da pálpebra, sem a quina do mínimo.
				var gap := _fw * 0.059
				y = minf(y, baseline) - gap * 0.25 * pow(maxf(0.0, 1.0 - absf(y - baseline) / gap), 2)
			else:
				y = minf(y, baseline)
			path.append(Vector2(x, y))
			thick.append(th * (0.66 + 0.34 * smoothstep(0.0, 0.23, t)) * lerpf(lerpf(1.15, 1.0, clean), lerpf(0.35, 0.2, clean), pow(t, lerpf(1.4, 2.2, clean))) * lerpf(1.0, smoothstep(-0.2, 0.12, t), clean))
		if _drawn_card:
			var original := path.duplicate()
			for j in range(1, path.size() - 1):
				path[j].y = lerpf(original[j].y, 0.5 * (original[j - 1].y + original[j + 1].y), 0.41)
				var u := j / 11.0
				thick[j] *= 0.912 + 0.169 * _g(u - 0.51, 0.27) + 0.094 * sin(17.0 * u + sx * 0.44 + 5.0 * brow_shape)
		_brow_paths[0 if sx < 0.0 else 1] = path
		if fine and _brow_k < 0.8:
			var shade := PackedVector2Array()
			for j in path.size():
				shade.append(path[j] + Vector2(0, thick[j] * 0.64))
			_skin_band(shade, th * 1.16, Color(_skin.lerp(Color("#261316"), 0.84), 0.263 + 0.143 * tension))
		# Riscos (falhas raspadas): intervalos em t sem pelos
		var gaps: Array = []
		var here := slit_n > 0 and (slit_side == 3 or (slit_side == 1 and sx < 0.0) or (slit_side == 2 and sx > 0.0))
		if here:
			for k in slit_n:
				var tk := 0.66 + (float(k) - (slit_n - 1) * 0.5) * 0.11
				gaps.append(Vector2(tk - 0.035, tk + 0.035))
		var cuts: Array = [0.0]
		for g: Vector2 in gaps:
			cuts.append(g.x)
			cuts.append(g.y)
		cuts.append(1.0)
		var base_a := 0.397 + (0.3 if _s < 90.0 else 0.0) + 0.19 * bfill + 0.046 * clean + (0.0 if bool(f.get("fem", false)) else 0.08) + 0.25 * float(f.get("brow_bold", 0.0))
		for c in range(0, cuts.size(), 2):
			var ta: float = cuts[c]
			var tb: float = cuts[c + 1]
			if tb - ta < 0.02:
				continue
			var top := PackedVector2Array()
			var bot := PackedVector2Array()
			var steps := maxi(2, int((tb - ta) * 14.0) + 1)
			# De perto o miolo da sobrancelha tem borda macia (a faixa chapada virava um bloco)
			var spread := lerpf(0.834, 0.664, clean) if fine else 0.5
			for j in steps + 1:
				var t := lerpf(ta, tb, float(j) / steps)
				var fi := t * 11.0
				var i0 := mini(int(fi), 10)
				var lt := fi - i0
				var p := path[i0].lerp(path[i0 + 1], lt)
				var tk := lerpf(thick[i0], thick[i0 + 1], lt)
				# O risco corta na diagonal (o pelo de cima inclina para fora)
				if not fine:
					# 1.60: no retrato pequeno a sobrancelha tem corpo (com menos de 1 px de altura ela
					# virava um risco preto tracejado)
					tk = maxf(tk, _s * 0.0125 * lerpf(1.0, 0.45, smoothstep(0.55, 1.0, t)))
				top.append(p + Vector2(0, -tk * spread))
				bot.append(p + Vector2(0, tk * spread))
			if not fine and _s >= 40.0:
				var bs := (base_a * dens + 0.1) * _brow_k * 0.92
				_strip(top, bot, 3, func(_p: Vector2, u: float, w: float) -> Color:
					var t := lerpf(ta, tb, u)
					var across := 1.0 - pow(absf(w * 2.0 - 1.0), 2.2)
					var along := lerpf(0.6, 1.0, smoothstep(0.0, 0.18, t)) * (1.0 - 0.45 * smoothstep(0.7, 1.0, t))
					return Color(col, minf(0.9, bs * 1.25) * across * along))
				continue
			if fine:
				# 1.58: o miolo mais leve e mais pelos por cima: a sobrancelha é feita de fios
				var ba := (base_a * dens + 0.119) * _brow_k * lerpf(0.458, 0.71, bfill)
				_strip(top, bot, 4, func(_p: Vector2, u: float, w: float) -> Color:
					var t := lerpf(ta, tb, u)
					var across := 1.0 - pow(absf(w * 2.0 - 1.0), 1.7 + 2.6 * clean)
					var along := lerpf(0.34, 1.0, smoothstep(0.0, 0.26, t)) * (1.0 - 0.54 * smoothstep(0.73, 1.0, t))
					return Color(col, ba * across * along))
				continue
			bot.reverse()
			var poly := PackedVector2Array(top)
			poly.append_array(bot)
			_fill(poly, Color(col, (base_a * dens + 0.1) * _brow_k))
		var hair_at := func(r: RandomNumberGenerator) -> void:
			var t := pow(r.randf(), 0.986)
			for g: Vector2 in gaps:
				if t > g.x - 0.012 and t < g.y + 0.012:
					return
			var i := mini(int(t * 11.0), 10)
			var lt := t * 11.0 - i
			var p: Vector2 = path[i].lerp(path[i + 1], lt)
			var tk := lerpf(thick[i], thick[i + 1], lt)
			# Na glabela os fios crescem de baixo para cima. O arco
			# acompanha o rebordo orbital e converge em duas fileiras.
			var fan := 1.0 - smoothstep(0.032, 0.339, t)
			var root := r.randf_range(-0.547, 0.547) * (1.0 - 0.28 * clean)
			var tangent := (path[i + 1] - path[i]).normalized()
			p.y += (root * (1.0 - 0.38 * fan) + fan * 0.232) * tk
			var flow := 0.119 * sin(21.0 * t + 2.7 * brow_shape + sx * 0.41)
			var dir := tangent + Vector2(0.0, -root * 1.123 + flow)
			dir = dir.lerp(Vector2(sx * (0.167 + 2.72 * t), -0.928), fan)
			dir = dir.rotated(xr.randf_range(-0.119, 0.119) * (1.0 - 0.6 * clean))
			var ln := (tk * r.randf_range(0.486, 1.229) + _s * 0.002) * (1.076 - 0.483 * fan) * (1.0 - 0.179 * clean)
			if messy > 0.0 and r.randf() < 0.25:
				dir = dir.rotated(r.randf_range(-0.411, 0.411))
				ln *= r.randf_range(1.1, 1.46)
			var hc := col.darkened(r.randf_range(-0.21, 0.274))
			var ha := r.randf_range(0.127, 0.47) * _brow_k * (0.954 if fine else 0.54)
			ha *= lerpf(0.166, 1.0, smoothstep(0.0, 0.197, t)) * (1.0 - 0.713 * smoothstep(0.72, 1.0, t))
			if _drawn_card:
				ha *= 0.737 + 0.101 * sin(37.0 * t + brow_shape)
				dir.y -= 0.28 * root * smoothstep(0.25, 0.81, t)
			var e := p + dir.normalized() * ln
			var bend := Vector2(-sx * 0.081 * fan, -0.093 - 0.067 * fan + root * 0.12) * ln
			_r_polyline_colors(PackedVector2Array([p, p.lerp(e, 0.55) + bend, e]), PackedColorArray([Color(hc, ha * 0.482), Color(hc, ha), Color(hc.lerp(_skin, 0.35), ha * 0.026)]), wline, true)
		var n := int(110 * dens * clampf(_det, 0.4, 1.6))
		for k in n:
			hair_at.call(rng)
		if fine:
			for k in int(n * 1.5):
				hair_at.call(xr)
	if bool(f["unibrow"]):
		for k in int(10 * clampf(_det, 0.5, 1.5)):
			var p := Vector2(_hc.x + rng.randf_range(-0.13, 0.13) * _fw, 0.5 * (_brow_paths[0][0].y + _brow_paths[1][0].y) + rng.randf_range(-0.02, 0.02) * _fh)
			# Pelos do meio abrem para os lados, cada um num ângulo
			var d := Vector2((p.x - _hc.x) / maxf(1.0, _fw * 0.15) * 0.35, -1.0).rotated(xr.randf_range(-0.25, 0.25))
			_r_line(p, p + d.normalized() * _s * 0.008 * xr.randf_range(0.6, 1.0), Color(col, 0.4), wline, true)


func _nose() -> void:
	# No rosto grande o relevo já modela a base, as abas e os flancos. Pintar
	# duas vezes a mesma sombra fechava a columela numa mancha escura.
	if _ml and _s >= 70.0:
		return
	var f := _f
	var lw := maxf(0.55, _s * 0.0035)
	var dark := _skin.darkened(0.62)
	var nostril: float = float(f.get("nostril", 1.0))
	var nup: float = float(f.get("nose_up", 0.0))
	var hook: float = float(f.get("nose_hook", 0.0))
	var septum: float = maxf(float(f.get("nose_septum", 0.0)), float(f.get("nose_columella", 0.0)))
	var flare: float = float(f.get("nose_flare", 0.0))
	var slope := float(f.get("alar_slope", 0.0))
	var pinch: float = float(f.get("nose_pinch", 0.0))
	var bulb: float = float(f.get("nose_bulb", 0.0))
	var bump: float = float(f.get("nose_bump", 0.0))
	if hook > 0.0:
		# Ponta caída: a ponta desce sobre as narinas e faz sombra
		_fill(_ellipse(_pxn(0.0, _N + 0.012), _NW * _fw * 0.42, _fh * 0.03 * hook, 12), Color(_skin.darkened(0.15), 0.6))
	for sx: float in [-1.0, 1.0]:
		# Narinas à mostra: mais altas que largas, mais perto do meio e mais escuras
		var nc := _pxn(sx * _NW * (0.45 - 0.07 * septum + 0.08 * flare), _N + 0.004 - nup * 0.012 + hook * 0.012 + septum * 0.004 + float(f.get("alar_height", 0.0)) - slope)
		var rx := _NW * _fw * 0.2 * nostril * (1.0 + 0.08 * septum) * (1.0 + sx * float(f.get("nose_asym", 0.0)))
		var ry := _fh * 0.02 * (1.0 + nup * 0.6) * (1.0 - hook * 0.4) * (1.0 + 0.4 * septum)
		if _s >= 140.0:
			# De perto: sombra macia em volta e o furo mais escuro no fundo
			# 1.53: narina em gota deitada (a ponta de dentro sobe para a ponta do nariz), com a borda
			# macia e o fundo escuro; a mancha em volta mais leve (era uma bola escura sob o nariz)
			_soft_spot(nc, rx * 1.9, ry * 1.7, Color(dark, 0.15))
			var opening := _ellipse(nc + Vector2(sx * rx * 0.1, 0), rx * 1.05, ry * 0.72, 16)
			for i in opening.size():
				var d := opening[i] - nc
				# a metade de dentro afina e sobe
				var inner_k := smoothstep(0.0, rx, -d.x * sx)
				d.y *= 1.0 - 0.35 * inner_k
				d.y -= ry * 0.25 * inner_k
				opening[i] = nc + d.rotated(sx * (0.22 + float(f.get("nostril_angle", 0.0))))
			# 1.60: a narina é um furo de verdade (com 0,38 de tinta ela sumia na sombra embaixo do nariz
			# e o nariz acabava num borrão sem asas)
			_fill(opening, Color(dark.darkened(0.25), 0.62 + 0.1 * septum))
			_r_polyline(opening + PackedVector2Array([opening[0]]), Color(dark, 0.22), lw * 0.7, true)
			_soft_spot(nc + Vector2(sx * rx * 0.2, ry * 0.12), rx * 0.7, ry * 0.58, Color(dark.darkened(0.5), 0.7 + 0.1 * septum))
			# Asa: a bola da cartilagem acende em cima e fecha por baixo, em volta da narina
			var wc := _pxn(sx * _NW * (0.8 + 0.1 * flare), _N - 0.03)
			_soft_spot(wc + Vector2(-_NW * _fw * 0.06, -_fh * 0.008), _NW * _fw * 0.2, _fh * 0.024, Color(_skin.lightened(0.2), 0.13 if sx < 0.0 else 0.07))
			var under_w := PackedVector2Array()
			for i in 7:
				var t := float(i) / 6.0
				under_w.append(_pxn(sx * _NW * lerpf(0.22, 1.0 + 0.1 * flare, t), _N + 0.012 + 0.014 * sin(PI * t) - 0.03 * t * t))
			_fade_line(under_w, Color(dark, 0.3), lw * 1.1)
		else:
			_fill(_ellipse(nc, rx * 1.6, ry * 1.6, 12), Color(dark, 0.14))
			# (1.75: no retrato pequeno a narina cheia virava dois furos, focinho)
			_fill(_ellipse(nc + Vector2(sx * rx * 0.1, 0), rx, ry * 0.9, 12), Color(dark, 0.36 + 0.1 * septum))
		# Asa do nariz (aberta, ou presa num sulco fundo na ponta afilada)
		var crease := PackedVector2Array()
		for i in 9:
			var t := i/8.0
			var u := sx*_NW*(0.76+0.16*flare+0.22*sin(PI*t))
			crease.append(_pxn(u,_N-0.055+0.088*t))
		_fade_line(crease,Color(_skin.darkened(0.42),(0.3+0.07*pinch)*(0.85 if _ml else 1.0)),lw*0.9)
		if _s >= 140.0:
			# Asa do nariz pega luz em cima da dobra (volume da cartilagem)
			var wing_hl := PackedVector2Array()
			for p in crease.slice(1, 7):
				wing_hl.append(p + Vector2(-sx * _NW * _fw * 0.12, -_fh * 0.004))
			_fade_line(wing_hl, Color(_skin.lightened(0.18), 0.12 * (1.0 if sx < 0.0 else 0.6)), lw * 1.2)
	if septum > 0.0:
		# Columela: a pele clara entre as narinas
		_fill(_ellipse(_pxn(0.0, _N + 0.008), _NW * _fw * 0.09, _fh * 0.022, 10), Color(_skin.lightened(0.06), 0.35 * septum))
	var side := PackedVector2Array([_pxn(_BW * 1.1, _E + 0.1), _pxn(_BW * 1.3, (_E + _N) * 0.5), _pxn(_NW * 0.75, _N - 0.07)])
	if bump > 0.0:
		# Calombo no dorso: a linha do lado da sombra se abre num morro suave no meio
		side = PackedVector2Array()
		for i in 9:
			var t := float(i) / 8.0
			var u := lerpf(_BW * 1.1, _NW * 0.75, t * t) + _BW * 0.2 * sin(PI * t)
			u += _BW * 0.45 * bump * exp(-pow((t - 0.42) / 0.13, 2.0))
			side.append(_pxn(u, lerpf(_E + 0.1, _N - 0.07, t)))
	# 1.58: com a luz por malha o relevo já faz o lado do nariz, a asa e a ponta: os traços ficam leves
	var drawn := 0.5 if _ml else 1.0
	_fade_line(side, Color(_skin.darkened(0.45), (0.16 + 0.06 * bump) * drawn), lw * 1.3)
	var tip := PackedVector2Array()
	var tw := _NW * 0.35 * (1.0 - 0.3 * pinch + 0.25 * bulb) * float(f.get("nose_tip_width", 1.0))
	for i in 9:
		var t := float(i) / 8.0
		tip.append(_pxn(lerpf(-tw, tw, t), _N + 0.018 + sin(PI * t) * (0.012 + 0.01 * bulb)))
	# 1.53: embaixo da ponta só uma sombra macia da columela (a linha escura desenhava um anel
	# em volta do fundo do nariz)
	_fade_line(tip, Color(_skin.darkened(0.42), 0.12 * drawn), lw * 1.1)
	if _s >= 90.0:
		_soft_spot(_pxn(0.0, _N + 0.022), _NW * _fw * 0.32, _fh * 0.016, Color(_skin.darkened(0.5), 0.16))
		# 1.60: planos do nariz. O dorso pega um filete de luz da raiz à ponta, o flanco do lado da
		# sombra escurece e a ponta ganha a bola de luz: com a luz de frente o nariz sumia no rosto.
		var ridge := PackedVector2Array([_pxn(-_BW * 0.18, _E + 0.06), _pxn(-_BW * 0.16 + _BW * 0.2 * bump, (_E + _N) * 0.5), _pxn(-_NW * 0.1, _N - 0.085)])
		_fade_line(ridge, Color(_skin.lightened(0.3), 0.15), lw * 2.4)
		var flank := PackedVector2Array([_pxn(_BW * 1.25, _E + 0.08), _pxn(_BW * 1.5, (_E + _N) * 0.5), _pxn(_NW * 0.62, _N - 0.1)])
		_fade_line(flank, Color(_skin.darkened(0.4), 0.13), lw * 4.0)
		var flank_l := PackedVector2Array([_pxn(-_BW * 1.5, _E + 0.1), _pxn(-_BW * 1.7, (_E + _N) * 0.5), _pxn(-_NW * 0.7, _N - 0.1)])
		_fade_line(flank_l, Color(_skin.darkened(0.35), 0.06), lw * 3.0)
		_soft_spot(_pxn(-_NW * 0.1, _N - 0.062), _NW * _fw * (0.2 + 0.06 * bulb), _fh * 0.022, Color(_skin.lightened(0.32), 0.2))



## As bordas dos dois lábios são também o limite da cavidade. A luz
## termina antes das comissuras e as coroas laterais se afastam da câmera.
## Nas miniaturas basta o volume comum, sem linhas pretas entre os dentes.
func _inner_mouth(upper: PackedVector2Array, lower: PackedVector2Array, teeth: float) -> void:
	var enamel := float(_f.get("enamel", 0.68))
	var center := float(_f.get("gum_line", 0.0))
	_strip(upper, lower, 3, func(_p: Vector2, t: float, w: float) -> Color:
		var mid := sin(t * PI)
		return Color("#341A1B").lerp(Color("#7D3F3A"), mid * (0.16 + 0.55 * w * w)))
	if teeth <= 0.0:
		return
	# O centro da arcada coincide com os dois incisivos e pode
	# divergir alguns milímetros do centro dos lábios. As coroas têm
	# largura própria, relevo e cantos arredondados na borda livre.
	var arc := PackedFloat32Array([0.0, 0.294, 0.541, 0.749, 0.914])
	var axis := 7.0 + clampf(center, -0.05, 0.05) * 9.34
	var ivory := Color("#B29A81").lerp(Color("#FAF5E8"), enamel)
	var relief := _s >= 140.0
	var n := 10 if relief else 4
	var irregular := (int(_f.texture_seed) % 19) * 0.174
	var height := lerpf(upper[7].y, lower[7].y, 0.614 + 0.097 * teeth)
	for side: float in [-1.0, 1.0]:
		for tooth in 4:
			var top := PackedVector2Array()
			var bottom := PackedVector2Array()
			var lateral := tooth == 1
			var canine := tooth == 2
			var lean := sin(5.78 * tooth + 1.351 * side + irregular)
			for i in n + 1:
				var t := float(i) / n
				var x := lerpf(arc[tooth], arc[tooth + 1], t)
				var q := axis + side * x * 6.45
				var j := int(q)
				var a := upper[j].lerp(upper[j + 1], q - j)
				var b := lower[j].lerp(lower[j + 1], q - j)
				var cusp := pow(absf(2.0 * t - 1.0), 1.46 if canine else 5.62)
				var roundness := (0.148 if canine else 0.038 + 0.044 * t) * cusp
				var cut := 0.062 if lateral else 0.0
				var length := 0.708 + 0.057 * teeth - 0.181 * x * x - cut
				var y := lerpf(lerpf(a.y, b.y, length), height, 0.764 * _g(x, 0.364))
				var edge := y + (b.y - a.y) * (0.032 * lean * t - roundness)
				top.append(a)
				bottom.append(Vector2(a.x, clampf(edge, a.y, b.y)))
			_strip(top, bottom, 5 if relief else 2, func(_p: Vector2, t: float, w: float) -> Color:
				var x := lerpf(arc[tooth], arc[tooth + 1], t)
				var seam := pow(absf(2.0 * t - 1.0), 5.0) if relief else 0.0
				var occlusion := 0.394 * pow(1.0 - w, 2.3) + 0.446 * x * x
				var enamel_glint := _g(w - 0.584, 0.197) * _g(t - 0.504 + side * 0.123, 0.342)
				var tone := ivory.darkened(occlusion + 0.075 * seam + 0.029 * lean)
				tone = tone.lightened(0.133 * enamel_glint).lerp(Color("#BDC4CA"), 0.169 * w * w)
				return Color(tone, (0.945 - 0.096 * x) * (1.0 - smoothstep(0.597, 0.918, x)) * (1.0 - 0.226 * pow(w, 7.0))))


func _mouth() -> void:
	var f := _f
	var smile := clampf(float(f.smile) * 0.91, -0.474, 0.961)
	var stretch := maxf(0.0, smile)
	var brace := float(f.get("jaw_clench", 0.0))
	var mw := _MW * _fw * (1.015 + stretch * 0.092 + float(f.teeth) * 0.037 - 0.041 * brace)
	var mouth_y := _hc.y + (_M - float(f.teeth) * 0.028) * _fh
	# 1.53: lábio com espessura mínima de gente (uns 5 mm em cima e 8 mm embaixo): os mais finos
	# sumiam e a boca virava um risco
	# (e no máximo os lábios mais cheios de gente, uns 10 mm em cima e 14 mm embaixo: acima disso
	# o lábio de baixo descia como um triângulo até o queixo)
	# (1.64: limites em FaceGen.lip_heights, com o teto mais alto e macio para os lábios cheios de verdade)
	var lh := FaceGen.lip_heights(f)
	var roll_k := lerpf(1.064, float(f.get("lip_roll", 1.0)), 0.48)
	var ul := _fh * lh.x * roll_k * (1.082 if bool(f.get("fem", false)) else 1.029)
	var ll := _fh * lh.y * (1.0 - stretch * 0.129 - brace * 0.092) * lerpf(1.08, roll_k, 0.39)
	ul *= 1.0 - 0.133 * stretch - 0.213 * brace
	var darkness := clampf(float(f["skin_i"]) / 9.0, 0.0, 1.0)
	# O lábio parte da pele já sombreada em volta da boca (a pele "crua" é mais clara que a região
	# da boca e deixava o lábio parecendo aceso) e puxa o tom para o vermelho sem mudar o brilho
	var sk := _shade(_skin, 0.86 if bool(f.get("fem", false)) else 0.8)
	var pigment := clampf(float(f.get("lip_pigment", 0.48)), 0.18, 1.0)
	var peaks := clampf(float(f.get("lip_bow_span", 0.135)), 0.079, 0.19)
	var seam_k := clampf(float(f.get("lip_seam", 0.85)), 0.26, 1.48)
	var red := Color("#AA5D56").lerp(Color("#924E4D"), darkness)
	var rr := sk.get_luminance() / maxf(0.05, red.get_luminance())
	# Homens: lábio mais perto do tom da pele (rosa vivo em homem parece batom)
	var lip := sk.lerp(Color(minf(1.0, red.r * rr), minf(1.0, red.g * rr), minf(1.0, red.b * rr)), pigment * (0.93 - darkness * 0.21)).darkened(0.038 + darkness * 0.038)
	# 3.82: claridade e vermelho do lábio medidos nas fotos (mediana do elenco e o desvio do atleta em `tm`).
	var tm: Array = look.get("tm", [100, 0, 0])
	lip = FaceGen.toned(lip, (13.0 if bool(f.get("fem", false)) else 22.0) + 0.1 * float(tm[1]), 20.0 + 0.1 * float(tm[2]), 8.0)
	var lip_up := lip.darkened((0.088 if bool(f.get("fem", false)) else 0.136) + darkness * 0.07)
	# Em pele escura o lábio de baixo puxa para o rosado, mas no mesmo brilho do lábio (clarear
	# demais parece boca aberta)
	var rose := Color("#9C5852")
	var rk := lip.get_luminance() / maxf(0.05, rose.get_luminance())
	var lip_lo := lip.lerp(Color(minf(1.0, rose.r * rk), minf(1.0, rose.g * rk), minf(1.0, rose.b * rk)), darkness * 0.3)
	var tint_k: float = float(f.get("lip_tint_k", 0.0))
	var lip_gloss: float = float(f.get("lip_gloss", 0.0))
	if tint_k > 0.0:
		# Batom: cobre a cor do lábio (em pele escura segura um pouco o brilho da tinta)
		var tc: Color = _shade(f.get("lip_tint", red) as Color, 0.94 - darkness * 0.14)
		lip = lip.lerp(tc, tint_k)
		lip_up = lip.darkened(0.13)
		lip_lo = lip.lightened(0.03)
	var corner_y := mouth_y - smile * _fh * (0.043 + 0.011 * stretch - 0.027 * float(f.teeth)) + float(f.get("corner", 0.0)) * _fh * 0.016 - _fh * 0.003
	var bow: float = f["bow"]
	# Canto de um lado mais alto (sorriso de canto) ou boca torta
	var smirk := clampf(float(f.get("smirk", 0.0)) + float(f.get("mouth_tilt", 0.0)) * 0.42 + 11.6 * float(f.get("lip_rest", 0.0)), -1.076, 1.076)
	var teeth: float = float(f.get("teeth", 0.0))
	var mopen: float = float(f.get("mouth_open", 0.0))
	if int(f.expr) == 7:
		mopen = maxf(mopen, 0.144)
	var asym: float = float(f.get("lip_asym", 0.0))
	var pout: float = float(f.get("pout", 0.0))
	var gap_curve := lerpf(0.952, 0.865, teeth)
	var gap := _fh * (teeth * 0.084 + mopen * 0.096) * smoothstep(40.0, 98.0, _s)
	gap = minf(gap, _fh * 0.116)
	if gap <= 0.5:
		gap = 0.0
	var line := PackedVector2Array()
	var bot := PackedVector2Array()
	var up := PackedVector2Array()
	var lo := PackedVector2Array()
	var left_pull := _malar_lift(-1.0)
	var right_pull := _malar_lift(1.0)
	for i in 15:
		var t := float(i) / 14.0
		var x := _hc.x + lerpf(-mw, mw, t)
		var side := (t - 0.5) * 2.0
		var lift := lerpf(left_pull, right_pull, t)
		var cy := corner_y - smirk * _fh * 0.026 * side - (lift - stretch) * _fh * 0.035
		if _drawn_card:
			# A tensão muda primeiro nas comissuras, sem mover o filtro.
			cy -= _fh * (0.016 * smile + 0.013 * smirk * side) * side * side
			x += _fw * side * (stretch * 0.032 - brace * 0.014) * absf(side)
		# O canto ativo puxa a outra comissura muito menos. A boca
		# permanece centrada sob a ponta nasal durante o meio sorriso.
		if int(f.expr) == 11:
			cy += _fh * (0.013 - 0.009 * smirk * side)
			x += _fw * 0.021 * smirk * smoothstep(0.0, 1.0, smirk * side)
		elif int(f.expr) == 7:
			cy += _fh * 0.014 * side * side
		# O tubérculo central faz uma curva entre os dois lobos do lábio inferior.
		var shift := float(f.get("lip_center_shift", 0.0))
		var pos := absf(t - 0.5 - shift)
		var wave := seam_k * (0.0113 * _g(pos, 0.091) - 0.0065 * _g(pos - peaks, 0.094)) * (1.0 - 0.82 * stretch)
		wave += (0.0068 - 0.0057 * lift) * _g(pos - 0.373, 0.088)
		var amplitude := maxf(0.0, sin(PI * t))
		# O músculo zigomático puxa mais os cantos que o arco central.
		var opening := pow(amplitude, 0.853 + 0.174 * lift)
		var baseline := lerpf(cy, mouth_y, lerpf(opening, 1.0 - pow(absf(side), 1.914), stretch))
		# A tração sobe a comissura, mas o centro continua na altura
		# dos incisivos. O arco superior permanece legível no sorriso.
		var yb := baseline + _fh * (wave + 0.0062 * float(f.get("lip_tubercle", 0.0)) * _g(t - 0.5, 0.1) + smile * 0.004 * amplitude)
		line.append(Vector2(x, yb))
		bot.append(Vector2(x, yb + gap * pow(amplitude, gap_curve)))
		var cupid := ul * (0.124 + 0.172 * bow) * _g(pos, peaks * 0.685) * (1.0 - 0.27 * stretch)
		var lobes := 0.971 + (0.152 + float(f.get("lip_lobes", 0.0)) * 0.132) * _g(pos - peaks, 0.092)
		# Assimétrica: um lado do lábio de cima mais cheio que o outro
		var ua := 1.0 + asym * 0.3 * (t - 0.5) * 2.0
		var contour := baseline - pow(amplitude, float(f.get("lip_upper_curve", 1.0))) * ul * ua * lobes + cupid
		up.append(Vector2(x, minf(contour, yb - ul * 0.322 * amplitude) if i > 0 and i < 14 else yb))
	for i in 15:
		var t := float(i) / 14.0
		var x := _hc.x + lerpf(-mw * 0.9, mw * 0.9, t)
		# A pele que delimita o lábio inferior começa um pouco depois
		# de cada canto. Siga a curva já deslocada pelo sorriso.
		var u := lerpf(0.7, 13.3, t)
		var j := int(u)
		var base := lerpf(bot[j].y, bot[j+1].y, u - j)
		var amplitude := maxf(0.0, sin(PI * t))
		var la := 1.0 - asym * 0.22 * (t - 0.5) * 2.0
		# (1.53: curva limitada: acima de ~1,3 o lábio de baixo virava um "V" pontudo)
		# (1.64: lábio de baixo cheio com a borda de baixo mais redonda e larga, sem a ponta em "V")
		var lower_volume := pow(amplitude, clampf(float(f.get("lip_lower_curve", 1.0)), 0.6, 1.26) * lerpf(0.95, 0.75, smoothstep(0.11, 0.145, lh.y)))
		lower_volume *= 0.965 + 0.062 * _g(absf(t - 0.5) - 0.14, 0.147) - float(f.get("lip_lower_groove", 0.0)) * 0.106 * _g(t - 0.5, 0.12)
		var level := lerpf(base, mouth_y + gap, 0.626 * amplitude)
		lo.append(Vector2(x, maxf(level + lower_volume * ll * la, bot[i].y + ll * 0.39 * amplitude)))
	if gap > 0.5:
		_inner_mouth(line, bot, teeth)
	# Faixas seguem a anatomia em vez de triangular um polígono inteiro: os
	# triângulos grandes cruzavam o lábio e formavam placas planas de cor.
	# O vermelhão muda de cor e espessura em direção à pele. A parte
	# úmida recebe reflexo, a pele do lábio superior se volta para baixo.
	_strip(up, line, 5 if _s >= 140.0 else 2, func(_p: Vector2, t: float, w: float) -> Color:
		var x := absf(t - 0.5)
		var edge := smoothstep(0.0, 0.43, w) * smoothstep(0.5, 0.337, x)
		var lobe := _g(x - peaks, 0.124) * _g(w - 0.255, 0.24)
		var volume := lip_up.lightened(0.146 * lobe).darkened(0.221 * w * w)
		return Color(volume, 0.113 + 0.86 * edge))
	_strip(bot, lo, 5 if _s >= 140.0 else 2, func(_p: Vector2, t: float, w: float) -> Color:
		var x := absf(t - 0.5)
		var cushions := _g(x - 0.129, 0.137) * _g(w - 0.397, 0.247)
		var base := lip_lo.lightened(0.116 * cushions).darkened(0.276 * _g(w, 0.219) + 0.119 * w * w)
		var edge := smoothstep(0.489, 0.299, x) * (1.0 - smoothstep(0.52, 1.0, w))
		return Color(base.lerp(sk, 0.43 * smoothstep(0.5, 1.0, w)), 0.1 + 0.9 * edge))
	# Brilho do lábio de baixo: mancha macia (a elipse chapada parecia dente de perto)
	var gloss := Color(1, 1, 1, (0.07 if bool(f.get("fem", false)) else 0.045) + darkness * 0.03 + 0.07 * pout * (1.0 - _soft) + 0.05 * lip_gloss)
	var gc := Vector2(_hc.x - mw * 0.14, mouth_y + ll * 0.48 + gap)
	if _s >= 90.0:
		_soft_spot(gc, mw * (0.3 + 0.1 * pout), ll * (0.24 + 0.07 * pout), Color(gloss, gloss.a * (1.5 - 0.7 * _soft)))
		if lip_gloss > 0.3:
			# Gloss: um brilho menor e mais vivo no lábio de baixo e o toque de luz no arco do cupido
			_soft_spot(gc + Vector2(mw * 0.04, -ll * 0.06), mw * 0.13, ll * 0.1, Color(1, 1, 1, 0.26 * lip_gloss))
			_soft_spot(Vector2(_hc.x - mw * 0.05, mouth_y - ul * 0.62), mw * 0.1, ul * 0.14, Color(1, 1, 1, 0.14 * lip_gloss))
	else:
		_fill(_ellipse(gc, mw * (0.22 + 0.08 * pout), ll * (0.14 + 0.05 * pout), 12), gloss)
	var lw := maxf(0.8, _s * 0.007)
	if _s >= 140.0 and not _ml:
		# Vincos verticais dos lábios (só de perto)
		var lr := RandomNumberGenerator.new()
		lr.seed = int(f["texture_seed"]) + 77
		var vc := Color(lip_lo.darkened(0.25), 0.082)
		for i in 12:
			var t := 0.18 + 0.64 * (float(i) + lr.randf_range(-0.3, 0.3)) / 11.0
			var j := clampi(int(round(t * 14.0)), 1, 13)
			var a := bot[j].lerp(lo[j], 0.15)
			var b := bot[j].lerp(lo[j], lr.randf_range(0.5, 0.85))
			_r_line(a, b + Vector2(lr.randf_range(-1.0, 1.0) * lw * 0.3, 0), vc, maxf(0.5, lw * 0.22), true)
		for i in 7:
			var t := 0.25 + 0.5 * (float(i) + lr.randf_range(-0.3, 0.3)) / 6.0
			var j := clampi(int(round(t * 14.0)), 1, 13)
			_r_line(line[j].lerp(up[j], 0.1), line[j].lerp(up[j], lr.randf_range(0.45, 0.75)), Color(lip_up.darkened(0.3), 0.1), maxf(0.5, lw * 0.22), true)
	# Contornos suaves
	var lip_line: float = float(f.get("lip_line", 0.0))
	var ol := PackedVector2Array(up)
	# 1.53: borda de cima macia (meio tom entre o lábio e a pele) e um traço fino só no meio;
	# a borda dura serrilhada parecia um adesivo de boca
	_r_polyline(ol, Color(lip_up.lerp(sk, 0.57), 0.17 if _ml else 0.51), lw * 1.3, true) # 1.58: o relevo faz a borda
	_fade_line(ol, Color(lip_up.darkened(0.1), 0.14 + 0.2 * lip_line), lw * 0.7)
	if lip_line > 0.0:
		# Contorno definido: a borda clara da pele logo acima do lábio de cima
		var roll := PackedVector2Array()
		for i in range(1, 14):
			roll.append(up[i] + Vector2(0, -lw * 0.75))
		_r_polyline(roll, Color(_skin.lightened(0.2), 0.28 * lip_line), lw * 0.7, true)
	var olo := PackedVector2Array(lo)
	_r_polyline(olo, Color(lip_lo.lerp(sk, 0.4), 0.1), lw * 0.8, true)
	_mouth_top = up
	_mouth_upper_edge = line
	_mouth_line = line if gap <= 0.5 else bot
	_mouth_lo = lo
	var lc := PackedColorArray()
	for i in line.size():
		var t := float(i) / 14.0
		lc.append(Color("#422421", 0.09 + 0.24 * sin(PI * t)))
	if gap <= 0.5:
		_r_polyline_colors(line, lc, lw * 0.55, true)
	var cl: float = float(f.get("corner_lines", 0.0))
	for sx: float in [-1.0, 1.0]:
		var cp0 := line[0 if sx < 0.0 else 14]
		_soft_spot(cp0, lw * 0.84, lw * 0.64, Color(0.1, 0.05, 0.05, 0.106))
		if cl > 0.0:
			# Cantos marcados: o vinco desce do canto da boca
			var cv := PackedVector2Array([cp0 + Vector2(sx * mw * 0.02, 0), cp0 + Vector2(sx * mw * 0.08, _fh * 0.035), cp0 + Vector2(sx * mw * 0.1, _fh * 0.075)])
			_fade_line(cv, Color(_skin.darkened(0.4), 0.32 * cl), lw * 0.9)
	# Covinhas/sulcos de sorriso nos cantos
	if smile > 0.7:
		for sx: float in [-1.0, 1.0]:
			var cp := line[0 if sx < 0.0 else 14]
			_r_arc(cp + Vector2(sx * mw * 0.12, -_fh * 0.01), _fh * 0.035, PI * 0.5 - sx * 1.2, PI * 0.5 + sx * 0.2, 6, Color(_skin.darkened(0.35), 0.22 * (smile - 0.6)), lw * 0.8, true)


## A ponta tem dois domos de cartilagem que recebem a mesma luz de
## estúdio, separados por um sulco raso nos narizes com ponta bífida.
## Na face inferior, uma faixa une os domos à columela e às asas.
func _nasal_planes(lift: float, hook: float, bulb: float, nup: float) -> void:
	var split := clampf(float(_f.get("nose_tip_split", 0.0)), 0.0, 1.0)
	var breadth := clampf(float(_f.get("nose_tip_width", 1.0)), 0.73, 1.37)
	var projection := clampf(float(_f.get("nose_tip_projection", 1.0)), 0.69, 1.31)
	var height := _N - 0.059 + hook * 0.017 - nup * 0.021 - lift * 0.006
	var width := _NW * _fw
	var target := FaceShade.studio_basis(self) * FaceShade.studio_key(_soft, bool(look.get("studio_pose", false)), _drawn_card)
	var tone := _skin.darkened(0.714).lerp(Color("#472124"), 0.173)
	var tip := _pxn(0.0, height)
	var ledge := _bez(tip + Vector2(-width * 0.543, _fh * 0.019), tip + Vector2(0, _fh * 0.108), tip + Vector2(width * 0.543, _fh * 0.019), 8)
	_skin_band(ledge, _fh * 0.046, Color(tone, 0.213 * projection))
	var edge := width * (0.428 + 0.064 * bulb) * breadth
	var radius := _fh * (0.047 + 0.012 * bulb)
	var highlight := _skin.lightened(0.456)
	for sx: float in [-1.0, 1.0]:
		var light := clampf(0.533 + target.x * sx, 0.11, 1.0)
		var center := tip + Vector2(sx * edge * (0.218 + 0.084 * split), -radius * 0.104)
		_soft_spot(center, edge, radius * 1.02, Color(_skin.lightened(0.194), 0.102 + 0.075 * light))
		var spec := center + Vector2(target.x * edge * 0.174, target.y * radius * 0.387)
		_soft_spot(spec, edge * 0.662, radius * 0.617, Color(highlight, light * 0.192 * projection))
		var flank := _bez(center + Vector2(sx * edge * 0.76, -0.48 * radius), center + Vector2(sx * edge * 1.341, 0.52 * radius), ledge[4 + 2 * int(sx)], 7)
		_skin_band(flank, edge * 0.363, Color(tone, (0.176 - light * 0.067) * breadth))
	if split > 0.0:
		_soft_spot(tip, edge * 0.294, radius * 0.763, Color(tone, 0.154 * split))


## 1.60: nariz depois da luz. A malha de luz passa por cima do que o `_nose` desenhou e lava as
## narinas e as asas (o nariz acabava num borrão). Aqui voltam, nítidos: o furo das narinas, a
## borda de baixo das asas, o filete de luz do dorso, o flanco do lado da sombra e a bola da ponta.
func _nose_finish() -> void:
	if _s < 70.0:
		return
	var f := _f
	var lw := maxf(0.55, _s * 0.0035)
	var dark := _skin.darkened(0.7)
	var nostril: float = float(f.get("nostril", 1.0))
	var nup: float = float(f.get("nose_up", 0.0))
	var hook: float = float(f.get("nose_hook", 0.0))
	var septum: float = maxf(float(f.get("nose_septum", 0.0)), float(f.get("nose_columella", 0.0)))
	var flare: float = float(f.get("nose_flare", 0.0))
	var bulb: float = float(f.get("nose_bulb", 0.0))
	var bump: float = float(f.get("nose_bump", 0.0))
	var big := _s >= 140.0
	var slope := float(f.get("alar_slope", 0.0))
	var roundness := clampf(float(f.get("alar_round", 1.0)), 0.67, 1.36)
	var root := clampf(float(f.get("nose_root", 0)), -0.038, 0.038)
	var width := _NW * _fw
	var lift := 0.5 * (_malar_lift(-1.0) + _malar_lift(1.0))
	var breath := clampf(float(f.mouth_open) * 1.17, 0.0, 0.61)
	# O lábio superior traciona a base das asas no sorriso. Durante
	# a inspiração, a abertura se amplia sem mover o dorso.
	flare = clampf(flare + lift * 0.19 + breath * 0.197, 0.0, 1.18)
	nostril *= 1.0 + 0.152 * breath
	var pitch := 0.0 if head_only else float(f.portrait_pitch)
	for sx: float in [-1.0, 1.0]:
		var pull := _malar_lift(sx)
		var asym := float(f.get("nose_asym", 0.0)) * sx
		var base := _N + float(f.get("alar_height", 0.0)) - slope - 0.013 * pull - 0.011 * asym
		var nc := _pxn(sx * _NW * (0.484 - 0.044 * septum + 0.096 * flare), base + 0.004 - nup * 0.012 + hook * 0.012 + septum * 0.004)
		var rx := width * clampf(0.201 * nostril * (1.0 + 0.051 * septum + 0.067 * pull) * (1.0 + asym), 0.152, 0.287)
		var ry := _fh * 0.0203 * (1.0 + nup * 0.53) * (1.0 - hook * 0.39) * (1.0 + 0.26 * septum) * roundness
		ry *= clampf(1.0 - 0.287 * pitch + 0.142 * breath - 0.152 * pull, 0.58, 1.33)
		# A asa projeta sombra sobre o vestíbulo. A abertura é afilada
		# junto à columela e a borda inferior recebe luz rebatida.
		var angle := sx * (0.184 + 0.816 * float(f.get("nostril_angle", 0.0)) - 0.071 * pull)
		var vault := PackedVector2Array()
		var rim := PackedVector2Array()
		var n := 14 if big else 7
		for i in n + 1:
			var u := float(i) / n
			var x := 2.0 * u - 1.0
			var arch := pow(maxf(0.0, sin(u * PI)), 0.664 - 0.264 * u) * (0.84 + 0.21 * u)
			var depth := ry * arch
			var offset := Vector2(sx * rx * (0.081 + 1.074 * x), ry * (0.027 - 0.108 * x * x - 0.115 * x))
			vault.append(nc + (offset - Vector2(0.0, depth * (0.978 - 0.167 * x))).rotated(angle))
			rim.append(nc + (offset + Vector2(0.0, depth * 0.533)).rotated(angle))
		_soft_spot(nc, rx * 1.984, ry * 2.261, Color(dark, 0.236 if sx > 0.0 else 0.182))
		if big:
			_skin_band(vault, ry * 0.617, Color(dark, 0.32))
			_skin_band(rim, ry * 0.81, Color(_skin.lerp(Color("#D88A73"), 0.146), 0.32))
		_strip(vault, rim, 5 if big else 2, func(_p: Vector2, t: float, w: float) -> Color:
			var width_fade := pow(maxf(0.0, sin(PI * t)), 0.508)
			var cavity := _g(w - 0.381, 0.512)
			var tone := dark.darkened(0.441 * cavity).lerp(_skin, 0.194 * w * w)
			var opacity := (0.226 + 0.533 * cavity + 0.036 * septum) * width_fade
			return Color(tone, opacity * (1.0 if big else 0.786)))
		# Borda de baixo da asa, da columela até o vinco, e a luz na bola da cartilagem
		var under_w := PackedVector2Array()
		for i in 7:
			var t := float(i) / 6.0
			under_w.append(_pxn(sx * _NW * lerpf(0.2, 1.0 + 0.1 * flare, t), base + 0.014 + 0.012 * sin(PI * t) - 0.034 * t * t))
		_fade_line(under_w, Color(dark, 0.242), lw * 1.04)
		var crease := PackedVector2Array()
		for i in 7:
			var t := float(i) / 6.0
			crease.append(_pxn(sx * _NW * (0.78 + 0.14 * flare + 0.25 * sin(PI * t)), base - 0.063 + 0.083 * t))
		if big:
			# O sulco arredondado entre cartilagem e bochecha recua no
			# lado em sombra e se perde gradualmente na raiz do nariz.
			_skin_band(crease, width * 0.155, Color(dark, 0.271 if sx > 0.0 else 0.154))
			var sidewall := _bez(_pxn(sx * _BW * (1.45 + 3.7 * root), _E + 0.094), _pxn(sx * _BW * 1.29, _N - 0.146), crease[1], 8)
			_skin_band(sidewall, width * 0.452, Color(_skin.darkened(0.428), 0.213 if sx > 0.0 else 0.104))
		_fade_line(crease, Color(_skin.darkened(0.57), 0.201 if sx > 0.0 else 0.139), lw * 0.83)
		var wing := _pxn(sx * _NW * (0.802 + 0.11 * flare), base - 0.025)
		_soft_spot(wing, width * 0.359, _fh * 0.051, Color(_skin.lightened(0.02), 0.171 if sx < 0.0 else 0.114))
		if big:
			var ridge_light := _bez(wing + Vector2(-sx * width * 0.179, _fh * 0.007), wing - Vector2(0.0, _fh * 0.029), wing + Vector2(sx * width * 0.123, _fh * 0.007), 5)
			_skin_band(ridge_light, width * 0.108, Color(_skin.lightened(0.371), 0.104 if sx < 0.0 else 0.053))
		_soft_spot(nc + Vector2(0, ry * 1.14), rx * 1.24, ry * 0.65, Color(_skin, 0.234))
		var wing_base := _bez(under_w[3], under_w[6] + Vector2(sx * width * 0.136, _fh * 0.015), crease[3], 7)
		_skin_band(wing_base, width * 0.107, Color(dark, 0.242 if sx > 0.0 else 0.159))
	# Columela arredondada com rebote de luz, separada do filtro.
	_soft_spot(_pxn(0.0, _N + 0.007), _NW * _fw * 0.364, _fh * 0.055, Color(_shade(_skin, 0.774), 0.31 + 0.088 * septum))
	_soft_spot(_pxn(-_NW * 0.1, _N + 0.019), _NW * _fw * 0.103, _fh * 0.021, Color(_skin, 0.32))
	var septal := _bez(_pxn(-_NW * 0.27, _N + 0.019), _pxn(_NW * 0.016, _N + 0.054), _pxn(_NW * 0.27, _N + 0.019), 8)
	_fade_line(septal, Color(_skin.darkened(0.66), 0.165), lw * 1.32)
	_soft_spot(_pxn(0.0, _N + 0.055), _NW * _fw * 0.47, _fh * 0.026, Color(_skin.darkened(0.5), 0.17))
	# Planos: dorso, flancos e ponta
	var ridge := PackedVector2Array([_pxn(-_BW * 0.2, _E + 0.07), _pxn(-_BW * 0.16 + _BW * 0.25 * bump, (_E + _N) * 0.5), _pxn(-_NW * 0.1, _N - 0.09)])
	if big:
		_skin_band(ridge, width * 0.301, Color(_skin.lightened(0.35), 0.124))
		var base_shadow := _bez(_pxn(-_NW * 0.463, _N + 0.013), _pxn(0, _N + 0.066 + 0.014 * hook), _pxn(_NW * 0.617, _N + 0.016), 8)
		_skin_band(base_shadow, _fh * 0.024, Color(dark, 0.179))
	_fade_line(ridge, Color(_skin.lightened(0.35), 0.143), lw * 1.61)
	var flank := PackedVector2Array([_pxn(_BW * 1.3, _E + 0.09), _pxn(_BW * 1.55, (_E + _N) * 0.5), _pxn(_NW * 0.62, _N - 0.1)])
	_fade_line(flank, Color(_skin.darkened(0.45), 0.15), lw * 4.2)
	var flank_l := PackedVector2Array([_pxn(-_BW * 1.55, _E + 0.11), _pxn(-_BW * 1.75, (_E + _N) * 0.5), _pxn(-_NW * 0.72, _N - 0.1)])
	_fade_line(flank_l, Color(_skin.darkened(0.4), 0.07), lw * 3.2)
	if big:
		_nasal_planes(lift, hook, bulb, nup)
	else:
		_soft_spot(_pxn(-_NW * 0.1, _N - 0.064), width * (0.2 + 0.06 * bulb), _fh * 0.022, Color(_skin.lightened(0.4), 0.17))


## 1.60: boca depois da luz: a cor do lábio volta (a luz deixava o lábio da cor da pele e a boca
## virava um risco) e a linha entre os lábios fica firme, com os cantos fundos.
func _mouth_finish() -> void:
	if _mouth_line.size() < 15 or _mouth_lo.size() < 15 or _s < 70.0:
		return
	var f := _f
	var fem := bool(f.get("fem", false))
	var darkness := clampf(float(f["skin_i"]) / 9.0, 0.0, 1.0)
	var tint := Color("#AC5C56").lerp(Color("#773D3F"), darkness)
	var tm: Array = look.get("tm", [100, 0, 0])
	tint = FaceGen.toned(tint, (13.0 if fem else 16.0) + 0.1 * float(tm[1]), 20.0 + 0.1 * float(tm[2]), 8.0)
	var cosmetic := clampf(float(f.get("lip_tint_k", 0.0)), 0.0, 1.0)
	if cosmetic > 0.0:
		tint = tint.lerp(f.get("lip_tint", tint), cosmetic * 0.84)
	if _s >= 112.0:
		# O sulco mentolabial acompanha o centro do lábio inferior, e o
		# relevo do queixo fica abaixo dele, interrompido pela barba.
		var mid := _mouth_lo[7]
		var lower := mid.lerp(_px(0.0, _chin_v(0.945)), 0.58)
		var k_chin := (1.0 - _beard_cover(lower)) * float(f.get("chin_pad", 0.92))
		var fold := _bez(_mouth_lo[2], mid.lerp(lower, 0.72), _mouth_lo[12], 10)
		_skin_band(fold, 0.068 * _fw, Color(_skin.darkened(0.67), 0.15 * k_chin))
		_soft_spot(lower + Vector2(-0.029 * _fw, 0.0), _fw * (0.224 + 0.054 * _jaw_plane), 0.093 * _fh, Color(_skin.lightened(0.37), 0.21 * k_chin))
	var k := (0.21 if fem else 0.17) + 0.157 * float(f.get("lip_pigment", 0.51)) - 0.037 * darkness
	# Usa o contorno real do arco do cupido. O espaço entre os dois
	# lábios permanece sem pigmento quando a boca está entreaberta.
	var detail := _s >= 140.0
	var crease := float(f.get("lip_lower_groove", 0.0))
	var peaks := float(f.get("lip_bow_span", 0.13))
	var gloss := clampf(0.64 + 0.28 * float(f.get("lip_gloss", 0.0)) - 0.285 * float(f.get("jaw_clench", 0.0)), 0.24, 1.0)
	var key := (FaceShade.studio_basis(self) * FaceShade.studio_key(_soft, bool(look.get("studio_pose", false)), _drawn_card)).x * 0.137
	_strip(_mouth_top, _mouth_upper_edge, 5 if detail else 3, func(_p: Vector2, t: float, w: float) -> Color:
		var lobe := _g(absf(t - 0.5) - peaks, 0.126) * _g(w - 0.276, 0.234)
		var tubercle := _g(t - 0.5, 0.085) * _g(w - 0.547, 0.41)
		var tone := tint.darkened(0.197 + 0.346 * w * w).lightened(0.329 * lobe + 0.143 * tubercle)
		var pigment := k * 1.2 * smoothstep(0.0, 0.373, w)
		return Color(tone, (pigment + 0.119 * w * w) * sin(PI * t)))
	_strip(_mouth_line, _mouth_lo, 6 if detail else 3, func(_p: Vector2, t: float, w: float) -> Color:
		var x := t - 0.5
		var side := _g(x - key, 0.281)
		var volume := _g(absf(x) - 0.117, 0.118) * _g(w - 0.438, 0.187)
		var line := _g(w - 0.344 - x * 0.082, 0.112) * (1.0 - 0.73 * crease * _g(x, 0.06))
		var bounce := _g(w, 0.192) + 0.47 * smoothstep(0.38, 0.92, w)
		var color := tint.darkened(0.418 * bounce).lightened(0.187 * volume + 0.304 * side * line * gloss)
		return Color(color, (k + 0.14 * line + 0.104 * volume) * sin(PI * t) * smoothstep(0.954, 0.487, w)))
	# O contato entre os lábios tem espessura desigual. A linha realça
	# as reentrâncias ao lado do tubérculo e afina no centro e nas pontas.
	var lw := maxf(0.55, _s * 0.0051)
	var seam := PackedVector2Array()
	for i in 15:
		var x := absf(float(i) / 7.0 - 1.0)
		var drop := 0.189 + 0.69 * _g(x - 2.0 * peaks, 0.15) + 0.427 * _g(x - 0.84, 0.13)
		seam.append(_mouth_line[i] + Vector2(0, lw * drop))
	if _mouth_line == _mouth_upper_edge:
		_strip(_mouth_line, seam, 2, func(_p: Vector2, t: float, w: float) -> Color:
			return Color("#311416", (0.164 + 0.281 * sin(PI * t)) * (1.0 - w * w)))
	for i in [0, 14]:
		_soft_spot(_mouth_line[i], lw * 2.34, lw * 1.64, Color(0.15, 0.06, 0.05, 0.186))
		_soft_spot(_mouth_line[i], lw * 0.753, lw * 0.572, Color("#43171B", 0.286))
	if _s >= 110.0:
		# A crista clara do lábio acompanha as duas colunas do filtro.
		# Suaviza as comissuras com a própria pigmentação de cada pele.
		var pressure := float(f.get("jaw_clench", 0.0))
		for side: float in [-1.0, 1.0]:
			var corner := _mouth_line[0 if side < 0.0 else 14]
			var crest := _mouth_top[5 if side < 0.0 else 9]
			var base := _pxn(side * _NW * 0.177, _N + 0.052)
			var column := _bez(base, base.lerp(crest, 0.67) + Vector2(-side * lw, 0.0), crest, 7)
			var clean := 1.0 - _beard_cover(column[4])
			_skin_band(column, _fw * 0.024, Color(_skin.lightened(0.29), (0.165 + 0.043 * pressure) * clean))
			var curl := _bez(corner + Vector2(side * lw * 1.78, -lw * 2.34), corner, corner + Vector2(side * lw * 1.4, lw * 2.69), 6)
			_skin_band(curl, lw * 1.476, Color(_skin.darkened(0.69), 0.201 + 0.075 * pressure))
		var lower := _mouth_lo[7]
		_soft_spot(lower + Vector2(0, _fh * 0.029), _fw * _MW * 0.68, _fh * 0.04, Color(_skin.darkened(0.61), 0.17))
		var rng := RandomNumberGenerator.new()
		rng.seed = int(f.texture_seed) + 217
		# Os sulcos atravessam a luz na direção da mucosa, com espessura
		# irregular e uma pequena crista de brilho de um dos lados.
		var count := 28 if detail else 15
		for i in count:
			var s := 2.12 + 9.76 * (i + rng.randf_range(-0.363, 0.363)) / (count - 1)
			var j := int(s)
			var a := _mouth_line[j].lerp(_mouth_line[j + 1], s - j)
			var b := _mouth_lo[j].lerp(_mouth_lo[j + 1], s - j)
			var offset := Vector2(lw * rng.randf_range(0.184, 0.362), 0.0)
			var u := (s - 7.0) / 5.1
			var roll := a.lerp(b, rng.randf_range(0.296, 0.554)) + offset * (u * 1.37 + 0.63 * sin(3.72 * s))
			var tail := a.lerp(b, rng.randf_range(0.54, 0.86))
			var strength := maxf(0.0, 1.0 - u * u) * rng.randf_range(0.062, 0.386) * (1.0 - 0.52 * float(f.teeth))
			_fade_line(PackedVector2Array([a.lerp(b, 0.114), roll, tail]), Color(tint.darkened(0.66), 0.339 * strength), lw * 0.31)
			var sheen := (0.094 + gloss * 0.174) * strength * _g(u - key, 0.728)
			_r_line(roll - offset, roll.lerp(tail, 0.386) - offset, Color("#FFE3D3", sheen), lw * rng.randf_range(0.176, 0.44), true)
			if detail and i % 2 == 1:
				var cusp := _mouth_top[j].lerp(_mouth_top[j+1], s - j)
				var edge := _mouth_upper_edge[j].lerp(_mouth_upper_edge[j+1], s - j)
				var center := cusp.lerp(edge, 0.513) + offset * u
				var path := PackedVector2Array([cusp.lerp(edge, 0.118), center, cusp.lerp(edge, 0.93)])
				_fade_line(path, Color(tint.darkened(0.718), 0.215 * strength), lw * 0.297)
				_r_line(center - offset, center.lerp(cusp, 0.524) - offset, Color("#FFD8C3", sheen * 0.618), lw * 0.281, true)
		for i in [5, 9]:
			var roll := _mouth_top[i] - Vector2(0, lw * 0.15)
			_soft_spot(roll, _fw * _MW * 0.254, lw * 1.07, Color(_skin.lightened(0.35), 0.212 if i == 5 else 0.114))


## Retratos pequenos (listas, cards): a luz suave apaga nariz e boca. Abaixo de ~165 px entram as
## pistas que o olho usa de longe: sombra embaixo do nariz, narinas e lado do nariz mais escuros,
## brilho na ponta, linha da boca mais firme e a sombra sob o lábio de baixo.
func _small_cues() -> void:
	var k := clampf((165.0 - _s) / 85.0, 0.0, 1.0)
	if k <= 0.0 or _mouth_line.size() < 15:
		return
	var dark := _skin.darkened(0.55)
	var nw := _NW * _fw
	# Nariz: sombra projetada logo abaixo da ponta (luz de cima) e o lado na sombra.
	_soft_spot(_pxn(0.01, _N + 0.03), nw * 0.75, _fh * 0.028, Color(dark, 0.42 * k))
	_soft_spot(_pxn(_NW * 0.55, _N - 0.07), nw * 0.3, _fh * 0.075, Color(dark, 0.2 * k))
	for sx: float in [-1.0, 1.0]:
		_fill(_ellipse(_pxn(sx * _NW * 0.42, _N + 0.006), nw * 0.17, _fh * 0.016, 10), Color(dark.darkened(0.3), 0.45 * k))
	_soft_spot(_pxn(-0.012, _N - 0.012), nw * 0.3, _fh * 0.02, Color(_skin.lightened(0.35), 0.2 * k))
	# Em miniatura uma linha escura do mesmo peso em toda a boca cobre
	# o lábio inferior. Respeite a espessura de cada rosto e o sorriso.
	var width := _mouth_lo[7].y - _mouth_line[7].y
	var lw := clampf(width * 0.385, 0.52, _s * 0.0118 + 0.17)
	var cols := PackedColorArray()
	for i in _mouth_line.size():
		var t := float(i) / float(_mouth_line.size() - 1)
		cols.append(Color("#351A19", (0.158 + 0.326 * sin(PI * t)) * k))
	_r_polyline_colors(_mouth_line, cols, lw, true)
	var lo_mid := _mouth_lo[_mouth_lo.size() / 2]
	var mw := _MW * _fw
	_soft_spot(lo_mid + Vector2(0, _fh * 0.03), mw * 0.55, _fh * 0.025, Color(dark, 0.32 * k))
	# Lábio de baixo um pouco mais rosado e claro no meio (o volume que dá para ver de longe).
	_soft_spot(lo_mid.lerp(_mouth_line[7], 0.38), mw * 0.478, width * 0.428, Color(_skin.lerp(Color("#C07070"), 0.308).lightened(0.129), 0.312 * k))


## Linha que some nas duas pontas (dobras e vincos da pele).
func _fade_line(pts: PackedVector2Array, col: Color, w: float) -> void:
	var cols := PackedColorArray()
	var n := pts.size()
	for i in n:
		var t := float(i) / maxf(1.0, n - 1.0)
		cols.append(Color(col, col.a * pow(sin(PI * lerpf(0.06, 0.94, t)), 0.7)))
	_r_polyline_colors(pts, cols, w, true)


## Mancha suave (brilho ou sombra): a cor no centro some até a borda da elipse.
func _soft_spot(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var a := col.a
	_radial(c, _ellipse(c, rx, ry, 18), 3, func(_p: Vector2, t: float, _i: int) -> Color:
		var k := 1.0 - t * t
		return Color(col, a * k * k))


func _poly_colors(pts: PackedVector2Array, cols: PackedColorArray) -> void:
	if pts.size() < 3:
		return
	if not Geometry2D.triangulate_polygon(pts).is_empty():
		_r_polygon(pts, cols)
		_feather(pts, cols)
	else:
		_fill(pts, cols[0])


# ---------------------------------------------------------------------------
# Barba
# ---------------------------------------------------------------------------

## Densidade (0..1) de pelos da barba `P` no ponto (u, v) do rosto. Sem `patches`, ignora as falhas
## (a malha usa a versão contínua; as falhas ficam nos fios, que têm resolução para desenhá-las).
## Cobertura da barba num ponto (0 a 1). A luz do rosto (FaceShade) pinta tons de pele por
## cima de tudo: sem isso, a barba escura no lado da luz virava uma mancha clara de pele e, na
## sombra, uma máscara marrom.
func _beard_cover(p: Vector2) -> float:
	if int(_f["beard"]) == FaceGen.B_NONE or _beard_p.is_empty():
		return 0.0
	var q := _uv(p)
	var d := _beard_dens(q.x, q.y, _beard_p, false) * float(_beard_p["op"])
	if _beard_p.has("ov"):
		var P2: Dictionary = FaceGen.BEARD_PARTS[int(_beard_p["ov"])]
		d = maxf(d, _beard_dens(q.x, q.y, P2, false) * float(P2["op"]))
	return clampf(d * (0.75 if int(_beard_p["tx"]) == 0 else 1.0), 0.0, 1.0)


## Distância para fora de um queixo redondo (círculo encostado na ponta do queixo, da largura da
## parte de baixo do rosto). Medida a partir de um piso reto de largura, a barba que passa do
## contorno virava um bloco de fundo reto pendurado sob o queixo.
func _chin_round_out(au: float, v: float, cl_v: float) -> float:
	if v < 0.7:
		return 99.0
	var r := clampf(_hw(0.86) * 0.92, 0.14, 0.42)
	return maxf(0.0, Vector2(au, v - (cl_v - r)).length() - r)


func _beard_dens(u: float, v: float, P: Dictionary, patches: bool = true) -> float:
	if P.is_empty():
		return 0.0
	var f := _f
	var au := absf(u)
	var th := _th(u, v)
	var sharp: float = P["sh"]
	var soft := lerpf(0.097, 0.039, sharp)
	if int(P["tx"]) == 0:
		soft *= 1.6 # barba por fazer não tem borda: some aos poucos na bochecha
	var ln: float = P["ln"]
	var lip_u: float = f["lip_u"] * 2.0
	var lip_l: float = f["lip_l"] * 2.0
	var d := 0.0
	var d_chin := 0.0
	# Bochechas
	var ch: float = P["ch"]
	var cn: float = P["cn"]
	if ch > 0.0:
		# (1.53: a linha só sobe para a costeleta perto da orelha; subindo desde a metade da
		# bochecha, a barba cheia virava uma balaclava até a altura dos olhos)
		var line := lerpf(_M - 0.015, 0.025 + ch * 0.85, smoothstep(_MW * 0.74, _MW * 2.45, au)) - 0.135 * smoothstep(0.72, 1.0, au)
		var soft_c := soft
		if float(P.get("cl", 0.0)) > 0.0:
			# Linha da bochecha natural: desce em diagonal do canto do nariz até a costeleta, sem o
			# degrau reto ao lado do bigode, e a borda de cima se desfaz aos poucos
			var t := smoothstep(_MW * 0.9, _MW * 2.6, au)
			line = lerpf(_M - 0.005, 0.108 + ch * 0.79, lerpf(t, sqrt(t), 0.42)) - 0.185 * smoothstep(0.72, 1.0, au)
			soft_c = soft * 1.6
		# Borda de cima irregular (pelo nasce em tufos): a linha reta de régua parecia máscara
		# A concavidade e as entradas da barba são diferentes dos dois
		# lados. Só o queixo conserva a densidade de uma barba inteira.
		var seed_offset := float(int(f.beard_seed) % 307)
		var lane := smoothstep(_MW * 0.74, _MW * 1.58, au)
		var growth := _vnoise(u * 11.0 + seed_offset, v * 4.1) - 0.5
		var arch := _g(au - 0.57 + 0.037 * sin(seed_offset), 0.191)
		var fall := 0.012 + 0.048 * cos(seed_offset + 0.81*u)
		line += lane * (-0.054 * smoothstep(0.014, 0.132, ln) + (0.078 - 0.03 * sharp) * growth + arch * fall + 0.043 * u * sin(seed_offset))
		soft_c *= 1.31 + 0.44 * growth
		if P.has("bend"):
			line += float(P.bend) * _g(au - 0.59, 0.185) * 0.111
		var dc := smoothstep(line - soft_c * 1.35, line + soft_c * 1.35, v)
		# 1.53: logo abaixo da linha da bochecha a barba é mais rala e vai enchendo até a mandíbula
		# (barba de verdade não tem a mesma densidade da maçã ao queixo); barba aparada à máquina
		# (borda marcada) quase não tem essa passagem
		dc *= lerpf(lerpf(0.37, 0.66, sharp), 1.0, smoothstep(line, line + 0.233, v))
		if cn > 0.0 and int(P.mu) > 0 and int(P.tx) != 0:
			# Faixa de pelo que fecha o canto da boca nas barbas cheias.
			# A concavidade logo abaixo do lábio permanece descoberta.
			var flank := clampf((v - _M + 0.071) / 0.278, 0.0, 1.0)
			var arch_x := _MW * (0.915 + 0.281 * sin(PI * flank))
			var join := _g2(au - arch_x, v - _M - 0.041, 0.129 + 0.076 * flank, 0.196)
			dc = maxf(dc, join * lerpf(0.58, 0.97, smoothstep(0.024, 0.168, ln)))
		var socket := _g2(au - 0.46 - 0.15*v, v - line - 0.096, 0.20, 0.21)
		dc *= 1.0 - lane * socket * (0.22 - 0.31 * growth) * (1.0 - sharp * 0.54)
		if cn <= 0.0:
			dc *= smoothstep(_MW * 1.15, _MW * 1.5, au)
		d = maxf(d, dc)
	# Costeletas
	var sd: float = P["sd"]
	if sd > 0.0:
		var sd_end := 0.62 if float(P.get("sdl", 0.0)) > 0.0 else 0.45
		# Sem cabelo na têmpora a costeleta começa fina, abaixo do olho.
		var bald := int(f.style) == FaceGen.H_BALD
		var start := smoothstep(-0.092, 0.182, v) if bald else smoothstep(-0.305, -0.073, v)
		if not bald:
			var shaved := 1.0 - _fade_k(Vector2(u, -0.135))
			# O arco da máquina também afina o começo da barba. Na
			# pele raspada a ligação se forma mais abaixo, perto da orelha.
			start *= 1.0 - shaved * (1.0 - smoothstep(-0.067, 0.236, v))
		var taper := 0.11 * (1.0 - start) + 0.015 * sin(u * 16.0 + v * 9.0)
		d = maxf(d, sd * smoothstep(0.78 + taper, 0.924 + taper, th) * start * (1.0 - smoothstep(sd_end - 0.15, sd_end, v) * (1.0 if ch <= 0.0 and float(P["jw"]) <= 0.0 else 0.0)))
	# Contorno da mandíbula
	var jw: float = P["jw"]
	if jw > 0.0:
		# A costeleta entra na barba por baixo da maçã. O contorno da
		# mandíbula só ganha densidade de fato a partir da bochecha.
		var band := smoothstep(0.82 - soft, 0.88, th) * smoothstep(0.06, 0.37, v)
		if float(P.get("thin", 0.0)) > 0.0:
			band = smoothstep(0.9, 0.93, th) * smoothstep(-0.05, 0.12, v)
		if jw < 0.8:
			band *= 1.0 - smoothstep(jw * 1.3, jw * 1.3 + 0.12, au)
		d = maxf(d, band)
	# Queixo
	if cn > 0.0:
		var top := _M + lip_l + 0.05
		if int(P.get("kind", 0)) == HairShape.BD_GOATEE:
			top -= 0.043
		var bottom := 1.02 + ln * 0.9
		var cy := (top + bottom) * 0.5
		var ry := (bottom - top) * 0.5 + 0.02
		var rx := _MW * (0.45 + cn * 0.6) * (1.0 + float(P.get("rd", 0.0)) * 0.45) * float(P.get("cnw", 1.0))
		# Cavanhaque triangular: afina em direção à ponta
		rx *= lerpf(1.0, 0.35, clampf((v - cy) / ry, 0.0, 1.0) * float(P.get("tri", 0.0)))
		var ke := 2.0 + 2.5 * float(P.get("sq", 0.0)) * float(v > cy)
		var e := pow(pow(absf(u / rx), ke) + pow(absf((v - cy) / ry), ke), 1.0 / ke)
		# No cavanhaque a raiz é esparsa sob o lábio inferior. Mais abaixo
		# a barba acompanha o arredondado do queixo, sem uma borda oval rígida.
		if ch <= 0.0 and jw < 0.5:
			var rise := smoothstep(top - 0.012, top + 0.102, v)
			e += (1.0 - rise) * (0.065 + 0.089 * _g(au - _MW * 0.56, 0.117))
			e += 0.032 * sin(au * 36.0 + 2.0 * sin(17.0 * v))
			d_chin = (1.0 - smoothstep(1.0 - soft * 4.9, 1.0 + soft * 1.65, e)) * (0.68 + 0.32 * rise)
		else:
			d_chin = 1.0 - smoothstep(1.0 - soft * 3.0, 1.0 + soft, e)
		d = maxf(d, d_chin)
	# Bigode
	var mu: int = int(P["mu"])
	if mu > 0:
		var top_y := _N + 0.045
		var bot_y := _M - lip_u * 0.55
		if mu == 2 or mu == 5:
			top_y = _M - lip_u - (0.045 if mu == 2 else 0.055)
			bot_y = _M - lip_u * (0.6 if mu == 2 else 0.45)
		elif mu == 4:
			top_y = _N + 0.025
			bot_y = _M - lip_u * 0.15
		if mu == 6:
			top_y = _N + 0.05
			bot_y = _M - lip_u * 0.45
		elif mu == 7:
			top_y = _M - lip_u - 0.04
			bot_y = _M - lip_u * 0.55
		elif mu == 8:
			top_y = _N + 0.02
			bot_y = _M + lip_l * 0.25
		# 1.48: o bigode termina perto do canto da boca (passava bem dele e acabava num bloco reto)
		var wx := _MW * (0.95 if mu == 2 else (1.07 if mu == 4 else (1.22 if mu == 5 else (1.3 if mu == 8 else (1.0 if mu == 7 else 1.07))))) * float(P.get("mw", 1.0))
		top_y -= (bot_y - top_y) * (float(P.get("mh", 1.0)) - 1.0)
		if mu in [1, 4, 6]:
			# O filtro abre uma separação suave no meio do bigode cheio.
			top_y += 0.012 * _g(au, 0.05)
		# 1.28.5: o bigode afina para os lados (a borda de cima desce) e as pontas são arredondadas;
		# o retângulo de antes parecia uma peça colada sobre o lábio
		var side_k := pow(smoothstep(wx * 0.4, wx, au), 1.6)
		# 1.48: afina mais para os lados e a borda de cima nasce aos poucos embaixo do nariz (o
		# bigode grosso era um bloco de pelo de bordas retas colado no lábio)
		var top_e := top_y + (bot_y - top_y) * 0.42 * side_k
		var bot_e := bot_y + (0.041 + 0.038 * float(P.get("splay", 0.0))) * side_k
		if mu in [1, 4, 6, 8]:
			# Duas asas do bigode acompanham os arcos do lábio superior.
			var phase := float(int(f.beard_seed) % 127)
			var split_axis := u - 0.013 * sin(phase)
			top_e += 0.018 * _g(split_axis, 0.065) + 0.012 * side_k
			bot_e -= 0.023 * _g(split_axis, 0.041)
			# A ponta acompanha o canto da boca. A largura da raiz
			# diminui sob a narina e cresce onde se une à barba.
			bot_e += 0.009 * sin(17.0*u + phase) + 0.016 * u * cos(phase)
			bot_e += side_k * (0.039 - 0.038 * maxf(0.0, float(f.smile)))
			top_e -= 0.023 * _g(au - _NW * 0.83, 0.117)
		# 1.53: a borda macia de cima era maior que o próprio bigode (o miolo nunca enchia e ficava
		# uma mancha clara entre o nariz e a boca). Agora ela é uma fração da altura do bigode, e o
		# bigode cheio nasce logo embaixo do nariz.
		var soft_top := minf(soft * 1.7, maxf(0.012, (bot_e - top_e) * 0.32))
		top_e -= soft_top * 0.6
		var yr := smoothstep(top_e - soft_top, top_e + soft_top, v) * (1.0 - smoothstep(bot_e - soft * 0.5, bot_e + soft * 0.5, v + au * 0.1))
		var mid := (top_e + bot_e) * 0.5
		var half := maxf(0.01, (bot_e - top_e) * 0.5)
		var wx_e := wx * (1.0 - 0.12 * pow(clampf((v - mid) / half, -1.0, 1.0), 2.0))
		var xr := 1.0 - smoothstep(wx_e - soft * 1.7, wx_e + soft, au)
		var dm := yr * xr
		if mu == 2 or mu == 5:
			dm *= lerpf(0.55, 1.0, smoothstep(0.0, 0.035, au))
		# Pontas do bigode descendo nos cantos: afinam e somem embaixo (não uma coluna reta)
		# 1.48: pontas curtas e em cunha (as colunas até o queixo fechavam um retângulo com o bigode)
		var tip_v := smoothstep(_N + 0.07, _N + 0.11, v) * (1.0 - smoothstep(_M - 0.03, _M + 0.025, v))
		var tip_w := 0.034 * (1.0 - 0.75 * smoothstep(_M - 0.06, _M + 0.02, v))
		# (a largura da queda era tip_w + 1,5 × soft: com a borda macia virava um bloco de cada lado)
		# Só desce abaixo da borda de baixo do bigode (por cima dela, com a ponta afinada, a queda
		# ficava de pé como um toco)
		tip_v *= smoothstep(bot_e - 0.02, bot_e + 0.01, v)
		dm = maxf(dm, 0.55 * (1.0 - smoothstep(tip_w, tip_w + 0.035, absf(au - _MW * 0.98))) * tip_v * (0.0 if mu in [2, 4, 5] else 1.0))
		if mu == 5:
			# Bigode inglês: pontas finas que sobem para os lados
			var k := clampf((au - _MW * 1.1) / (_MW * 0.45), 0.0, 1.0)
			var vc := bot_y - 0.02 - k * k * 0.12
			var tip := (1.0 - smoothstep(0.014, 0.014 + soft, absf(v - vc))) * smoothstep(_MW * 1.05, _MW * 1.15, au) * (1.0 - smoothstep(_MW * 1.5, _MW * 1.6, au))
			dm = maxf(dm, tip * (1.0 - k * 0.3))
		if mu == 3:
			var drop := smoothstep(_M - 0.034, _M + 0.24, v)
			var width := 0.069 - 0.043 * drop
			var offset := _MW * 1.09 + sin(drop * PI) * 0.024 - 0.008 * drop
			var bar := (1.0 - smoothstep(width * 0.72, width + soft * 0.63, absf(au - offset))) * smoothstep(_M - 0.105, _M - 0.035, v) * (1.0 - smoothstep(0.89, 0.98, th))
			bar *= 1.0 - smoothstep(_M + 0.062, _M + 0.195, v)
			dm = maxf(dm, bar)
		if mu == 6:
			# Guidão: pontas grossas que viram para cima
			var k6 := clampf((au - _MW) / (_MW * 0.75), 0.0, 1.0)
			var vc6 := bot_y - 0.01 - k6 * k6 * 0.22
			var th6 := 0.034 * (1.0 - k6 * 0.5)
			dm = maxf(dm, (1.0 - smoothstep(th6, th6 + soft * 0.6, absf(v - vc6))) * smoothstep(_MW * 0.9, _MW * 1.0, au) * (1.0 - smoothstep(_MW * 1.72, _MW * 1.8, au)))
		if mu == 7:
			# Fu Manchu: fios finos e compridos descendo dos cantos da boca
			var hw7 := lerpf(0.026, 0.01, clampf((v - _M) / 0.6, 0.0, 1.0))
			var hang := (1.0 - smoothstep(hw7, hw7 + soft, absf(au - _MW * 1.07 - (v - _M) * 0.08))) * smoothstep(_M - 0.05, _M - 0.01, v) * (1.0 - smoothstep(1.25, 1.33, v))
			dm = maxf(dm, hang)
		if mu == 8:
			# Morsa. O arco central sobe sobre o filtro, os cantos pesam.
			var k8 := au / wx
			var arch := _g(k8 - 0.41, 0.39)
			var top8 := top_y + 0.052 * (1.0 - arch) + 0.045 * k8 * k8
			var edge8 := _M - 0.027 + 0.064 * smoothstep(0.14, 0.93, k8)
			dm = (1.0 - smoothstep(0.73, 1.11, k8)) * smoothstep(top8 - 0.041, top8 + 0.03, v)
			dm *= 1.0 - smoothstep(edge8 - 0.027, edge8 + 0.038, v)
		if P.has("split"):
			var part := float(P.split) * (1.2 - 0.36 * smoothstep(top_y, bot_y, v))
			dm *= smoothstep(part * 0.17, part * 1.21, au)
		d = maxf(d, dm)
	# Cavanhaque fechado: ligação dos cantos da boca ao queixo
	if float(P.get("ci", 0.0)) > 0.0:
		var ring := (1.0 - smoothstep(0.05, 0.05 + soft, absf(au - _MW * 1.04))) * smoothstep(_M - 0.06, _M - 0.02, v) * (1.0 - smoothstep(_M + lip_l + 0.1, _M + lip_l + 0.16, v))
		d = maxf(d, ring)
	# Mosca
	var so: float = P["so"]
	if so > 0.0:
		var sl := float(P.get("sl", 1.0))
		var sy := _M + lip_l + 0.06 + 0.05 * (sl - 1.0)
		d = maxf(d, so * (1.0 - smoothstep(0.7, 1.1, sqrt(pow(u / (0.07 - 0.015 * (sl - 1.0) * float(v > sy)), 2.0) + pow((v - sy) / (0.05 * sl), 2.0)))))
	# Pescoço
	var nk: float = P["nk"]
	# "hw": barba cheia que desce larga (da largura da mandíbula), em vez de uma faixa da largura do pescoço
	var neck_half := _neck_half() * (1.0 + float(P.get("hw", 0.0)))
	var over_neck := smoothstep(0.62, 0.9, v) * (1.0 - smoothstep(neck_half * 0.45, neck_half * 1.05, au))
	# 1.53: distância para fora do rosto com os cantos arredondados (o "piso" de largura do queixo no
	# _th tem quinas: a barba que passava do contorno virava um retângulo pendurado sob o queixo)
	var out_r := 0.0
	# (o piso de largura do queixo no _th deixa "dentro" uma faixa abaixo do queixo fino: sem
	# medir de novo ali, a barba enchia essa faixa e virava um bloco de lados e fundo retos)
	if v > 0.7 or (th > 1.0 and v > 0.0):
		var cl_v := 1.0 + float(f.get("chin_len", 0.0)) * smoothstep(0.7, 1.0, v)
		# Em unidades do rosto (não relativas à largura): perto do queixo fino a largura tende a zero
		# e a conta relativa cortava a barba da diagonal da mandíbula, sobrando uma caixa embaixo
		out_r = Vector2(maxf(0.0, au - _hw(minf(v, 1.0))), maxf(0.0, v - cl_v)).length()
		out_r = minf(out_r, _chin_round_out(au, v, cl_v))
	elif th > 1.0:
		out_r = th - 1.0
	var neck_d := 0.0
	if nk > 0.0 and v > 0.6:
		# Barba no pescoço: um "U" macio embaixo da mandíbula que some pescoço abaixo (antes era uma
		# faixa de lados retos que terminava numa linha reta)
		# (o fundo é uma elipse da largura do pescoço: medido do contorno com o piso de largura
		# do queixo, saía um bloco de fundo reto e lados retos pendurado sob o queixo)
		var nr := (0.08 + 0.07 * nk + ln * 0.25) * (1.0 - 0.6 * smoothstep(0.1, 0.18, ln) * float(P.get("cl", 0.0)))
		var n_bot := 1.0 + float(f.get("chin_len", 0.0)) + nr
		var nx := au / maxf(neck_half * 1.05, 0.05)
		var ny := maxf(0.0, (v - 0.6) / maxf(n_bot - 0.6, 0.05))
		var ne := pow(nx, 2.4) + pow(ny, 2.2)
		neck_d = nk * smoothstep(0.55, 0.9, v) * (1.0 - smoothstep(0.62, 1.05, ne)) * smoothstep(0.98, 1.03, th)
	# Fora do rosto: a barba tem espessura própria e some aos poucos a partir do contorno. Nas
	# laterais da mandíbula (fundo atrás) quase não passa da pele; embaixo do queixo, sobre o
	# pescoço, a barba comprida desce
	if th > 1.0 or out_r > 0.0:
		# (3.82: nas fotos a barba comprida quase não passa da bochecha: o volume fica embaixo do queixo)
		var reach := lerpf(0.012 + ln * 0.15, (0.03 + ln * 0.9) / 0.6, over_neck)
		if float(P.get("cl", 0.0)) > 0.0:
			# Embaixo do queixo a barba desce em toda a largura do queixo (não numa faixa da largura
			# do pescoço) e, se for curta, só arredonda o contorno
			reach = lerpf(0.012 + ln * 0.15, 0.015 + ln * 1.3, smoothstep(0.62, 0.9, v))
			# Abaixo da ponta do queixo vale só o formato do queixo (arredondado), nunca um bloco reto
			if v > 0.62 and ln >= 0.3 and cn > 0.0:
				# Barba comprida: embaixo do queixo continua da largura da mandíbula e só afina
				# perto da ponta (formato de U/V), em vez de pendurar uma faixa estreita
				var bot := 1.02 + ln * 0.9
				var w0 := _hw(0.72) * (1.02 + 0.08 * float(P.get("rd", 0.0)))
				# 1.53: contorno em "U" (ou "V" na pontuda) da mandíbula até a ponta da barba; o
				# retângulo de antes pendurava um bloco de lados retos e fundo reto sob o queixo
				var pp := float(P.get("pp", 0.0))
				var hx := au / maxf(w0, 0.05)
				var hy := maxf(0.0, (v - 0.7) / maxf(bot - 0.7, 0.05))
				var he := pow(hx, lerpf(2.96, 1.35, pp)) + pow(hy, lerpf(2.98, 1.8, pp) + float(P.get("sq", 0.0)) * 2.0)
				var hang := 1.0 - smoothstep(1.0 - soft * 2.5, 1.0 + soft * 0.8, he)
				var d_cut := d * (1.0 - smoothstep(reach * 0.2, reach, out_r))
				d = lerpf(d_cut, maxf(hang, d_cut), smoothstep(0.62, 0.86, v))
				reach = 99.0 # já recortado acima
			elif v > 0.96:
				d = minf(d, lerpf(d, d_chin, smoothstep(0.96, 1.02, v)))
		d *= 1.0 - smoothstep(reach * 0.2, reach, out_r)
	d = maxf(d, neck_d)
	# Risco raspado na bochecha
	if float(P.get("cut", 0.0)) > 0.0:
		var start := 0.13 + maxf(ch, 0.16) * 0.35
		var cd := _seg_dist(Vector2(au, v), Vector2(0.85, start), Vector2(0.56, start + 0.36))
		d *= smoothstep(0.012, 0.028, cd)
		if float(P["cut"]) >= 2.0:
			# Dois riscos paralelos
			d *= smoothstep(0.012, 0.028, _seg_dist(Vector2(au, v), Vector2(0.89, start + 0.086), Vector2(0.65, start + 0.39)))
	# Risco raspado no meio do cavanhaque
	if float(P.get("gap", 0.0)) > 0.0:
		d *= lerpf(1.0, smoothstep(0.012, 0.026, au), smoothstep(_M + lip_l * 0.6, _M + lip_l + 0.05, v))
	# Barba bifurcada: abre no meio, abaixo do queixo
	if P.has("cleft") and v > 0.82:
		# Os dois feixes separam-se gradualmente sob o queixo. Não
		# se abre uma fenda na pele ou na borda inferior da boca.
		var split := smoothstep(0.968, 1.02 + ln * 0.84, v)
		var space := _g(u + 0.014 * sin(8.3 * v), 0.021 + 0.061 * split)
		d *= 1.0 - float(P.cleft) * space * split
	var fk := float(P.get("fk", 0.0))
	if fk > 0.0:
		d *= 1.0 - fk * _g(u, 0.06) * smoothstep(1.02, 1.12, v)
	# Barba degradê: afina em direção às costeletas
	var fdb: float = float(P.get("fd", 0.0))
	if fdb > 0.0:
		d *= lerpf(1.0, 0.2, fdb * (1.0 - smoothstep(0.05, 0.4, v)) * smoothstep(0.55, 0.85, au))
	# Nunca sobre os lábios (o bigode morsa cobre o lábio de cima de propósito)
	# Recorte justo no formato da boca: em cima o bigode cobre o terço de cima do lábio (como na
	# vida real) e embaixo a barba começa logo abaixo do lábio. A elipse larga de antes deixava um
	# anel de pele clara em volta da boca, a "boca colada" das barbas cheias.
	var ry_m := lip_u * 0.5 * 1.55 * 0.72 if v < _M else lip_l * 0.5 * 1.7 * 1.12 + 0.012
	var range_m := _MW * 1.02
	var lip_y := _M
	if v > _M - 0.23 and v < _M + 0.32 and au < _MW * 1.3:
		# As fibras respeitam o movimento do lábio e o canto do sorriso.
		var expr := maxf(0.0, float(f.smile))
		range_m *= 1.0 + 0.122 * expr + 0.046 * float(f.teeth)
		lip_y -= 0.057 * expr * minf(1.0, au / _MW) + 0.022 * float(f.smirk) * u / _MW
		if v > lip_y:
			ry_m += 0.044 * float(f.teeth) + 0.092 * float(f.mouth_open)
	var le := sqrt(pow(u / range_m, 2.0) + pow((v - lip_y) / maxf(ry_m, 0.01), 2.0))
	var over_lip := d * (1.0 - smoothstep(lip_y, lip_y + 0.052, v)) if mu == 8 else 0.0
	d *= smoothstep(0.82, 1.0, le)
	d = maxf(d, over_lip)
	# Nunca acima da linha das maçãs
	# (1.53: passagem macia para as costeletas; o corte em |u| = 0,8 deixava uma quina vertical)
	d *= lerpf(smoothstep(_E + 0.08, _E + 0.2, v), 1.0, smoothstep(0.72, 0.9, au))
	# Falhas
	var pt := _beard_patchiness(P)
	if pt > 0.01 and patches:
		var sd2 := float(int(f["beard_seed"]) % 1000)
		var nz := _vnoise(u * 6.5 + sd2 * 0.37, v * 6.5 - sd2 * 0.21) * 0.62 + _vnoise(u * 15.0 - sd2, v * 13.0 + sd2 * 0.5) * 0.38
		var on_cheek := smoothstep(0.15, 0.45, au) * (1.0 - smoothstep(0.8, 1.0, v))
		d *= lerpf(1.0, smoothstep(pt - 0.12, pt + 0.1, nz), on_cheek * minf(1.0, pt * 1.6))
	return clampf(d * float(f.get("beard_density", 1.0)), 0.0, 1.0)


## Meia largura do pescoço em unidades do rosto (mesma conta do corpo, sem depender dele).
func _neck_half() -> float:
	var f := _f
	var nw := float(f.get("neck_w", 0.68)) * (1.0 + 0.1 * float(f["fat"]))
	return minf(maxf(nw, 0.6), _neck_jaw() * 0.95 * _neck_cap())


## Largura da mandíbula que segura o pescoço. Nos homens é a do contorno desenhado (`_hw` no ângulo
## da mandíbula), não o número cru: o cru é até 10% mais largo, e com o teto de `_neck_cap` o
## pescoço passava da mandíbula e a cabeça virava uma coluna (1.60). Nelas fica como estava.
func _neck_jaw() -> float:
	if bool(_f.get("fem", false)):
		return float(_f["jaw"])
	return maxf(_hw(float(_f["jaw_v"])), float(_f["jaw"]) * 0.86)


## Até onde o pescoço chega perto da mandíbula: nos pesados e de trapézio alto ele quase a alcança.
func _neck_cap() -> float:
	if bool(_f.get("fem", false)):
		return 1.0
	return minf(1.06, 0.92 + 0.12 * smoothstep(0.75, 0.98, float(_f.get("neck_w", 0.7))) + 0.16 * float(_f.get("trap", 0.0)))


func _beard_patchiness(P: Dictionary) -> float:
	return maxf(float(P["pt"]), float(_f["beard_patch"]) if P != _shadow_p else 0.0)


func _beard_mesh() -> void:
	var f := _f
	var P := _beard_p
	var ln: float = P["ln"]
	var op: float = P["op"]
	var col: Color = _bcol
	var gray := clampf(maxf(float(f["gray"]) * 1.6, float(_beard_p.get("salt", 0.0))), 0.0, 0.8)
	var short := int(P["tx"]) == 0
	# Barba rala: a malha é só uma sombra leve e contínua; quem desenha as falhas são os fios.
	var patchy := minf(1.0, _beard_patchiness(P) * 1.6)
	var head := _head_contour(_contour_k())
	var grown := PackedVector2Array()
	for p in head:
		var q := _uv(p)
		# Folga mínima além da linha de densidade para a borda sempre terminar em degradê.
		var ext := 0.035 * smoothstep(-0.45, -0.2, q.y)
		if q.y > 0.0:
			ext += (0.07 + ln * 1.3 * pow(q.y, 1.5)) * smoothstep(0.0, 0.4, q.y)
			# Barba no pescoço: a grade desce até o fundo dela (o fim da grade cortava em linha reta)
			ext += 0.09 * float(P["nk"]) * smoothstep(0.6, 0.95, q.y)
			ext *= 1.0 + float(P.get("sq", 0.0)) * (0.9 * smoothstep(0.15, 0.55, absf(q.x)) - 0.25 * (1.0 - smoothstep(0.0, 0.2, absf(q.x))))
			ext *= 1.0 - float(P.get("pp", 0.0)) * 0.65 * smoothstep(0.05, 0.45, absf(q.x))
			ext *= 1.0 + float(P.get("wild", 0.0)) * (0.18 * sin(q.x * 23.0 + 1.3) + 0.12 * sin(q.x * 41.0))
		# Bifurcada: duas pontas, com o meio mais curto.
		ext *= 1.0 - float(P.get("fk", 0.0)) * (0.55 * _g(q.x, 0.1) - 0.2 * _g(absf(q.x) - 0.22, 0.1))
		var dir := (p - _hc).normalized()
		# O queixo desce em curva (um degrau aqui virava um bloco quadrado de barba sob o queixo)
		var gp := p + Vector2(dir.x * _fw, dir.y * _fh) * ext + Vector2(0, _fh * ext * 0.6 * smoothstep(0.3, 0.75, q.y))
		if float(P.get("cl", 0.0)) > 0.0 and ln >= 0.12:
			# Barba comprida e cheia: a área desenhável desce reta a partir da mandíbula
			gp.y += _fh * (ln * 0.95 + 0.04) * smoothstep(0.5, 0.85, q.y) * (1.0 - smoothstep(0.85, 1.0, q.y) * 0.5)
		grown.append(gp)
	# Grade fina na metade de baixo do rosto (a malha radial era grossa demais perto da boca e
	# picotava bigodes finos e contornos em pontinhos). O contorno "crescido" dá a forma de fora.
	var bound := _angle_radius_table(_hc, grown, 128)
	var vmax := -0.4
	for p in grown:
		vmax = maxf(vmax, _uv(p).y)
	# Quanto a barba pode passar do contorno do rosto (embaixo do queixo e para fora da mandíbula):
	# a barba curta acompanha o queixo; só a comprida pende abaixo dele
	# (1.53: folga maior; quem desenha o contorno de fora agora é a densidade, com cantos redondos)
	var allow := 0.1 + ln * 2.2 + (ln * 1.6 if float(P.get("cl", 0.0)) > 0.0 else 0.0)
	var chin_v := 1.0 + float(f.get("chin_len", 0.0))
	var shade := func(p: Vector2) -> Color:
		var edge := _inside_star(_hc, bound, p)
		var qq := _uv(p)
		# Some antes do fim da grade (a borda de baixo virava um retângulo no pescoço)
		edge *= 1.0 - smoothstep(vmax - 0.1, vmax + 0.03, qq.y)
		if qq.y > 0.3:
			# Distância para fora do rosto: o "piso" de largura do queixo no _th deixava um bloco
			# quadrado de barba pendurado sob queixos finos
			# (1.53: com um queixo redondo de piso; sem piso nenhum a malha comia a ponta do queixo
			# e a pele aparecia numa meia-lua clara embaixo da barba)
			var out := Vector2(maxf(0.0, absf(qq.x) - _hw(minf(qq.y, 1.0))), maxf(0.0, qq.y - chin_v)).length()
			out = minf(out, _chin_round_out(absf(qq.x), qq.y, chin_v))
			edge *= 1.0 - smoothstep(allow * 0.45, allow, out)
		if edge <= 0.0:
			return Color(col, 0.0)
		var px: Color = _beard_px(p, P, col, gray, short, patchy, op)
		return Color(px, px.a * edge)
	# 1.53: grade mais fina no retrato grande (a borda de baixo da barba saía em degraus)
	var gk := clampf(_det, 0.35, 1.3) * (1.0 + 0.45 * smoothstep(140.0, 220.0, _s))
	_beard_data = _grid(-1.4, 1.4, -0.42, vmax + 0.04, int(54 * gk), int(60 * gk), shade)
	if _s >= DETAIL_MIN:
		_beard_detail(P, op)


## Pelos de verdade sobre a malha da barba: uma camada rala na barba toda (as bordas e as falhas
## terminam em fios soltos, não num degradê) e outra densa no miolo.
func _beard_detail(P: Dictionary, op: float, only: PackedFloat32Array = PackedFloat32Array()) -> void:
	var m := _beard_data
	var cols: PackedColorArray = m[2]
	if only.size() == cols.size():
		# Só uma parte da barba (peso por vértice em `only`): repete a malha com a cor apagada fora dela
		cols = cols.duplicate()
		for i in cols.size():
			cols[i] = Color(cols[i], cols[i].a * only[i])
		m = [m[0], m[1], cols]
	var kind := "short"
	if int(P["tx"]) == 0:
		kind = "stubble"
	elif float(P.get("cr", 0.0)) > 0.0:
		kind = "curly"
	elif float(P["ln"]) >= 0.12:
		kind = "long"
	# Barba rala ou falhada: a textura de fios vira um véu bege sobre a pele; quase some
	var thin_k := 1.0 - 0.8 * minf(1.0, _beard_patchiness(P) * 1.6)
	var tile := int({"stubble": 5, "short": 0, "curly": 3, "long": 1}[kind])
	_fiber_surface(m, tile, _bcol, (0.42 if kind == "stubble" else 0.584) * thin_k, true)
	var sparse := PackedFloat32Array()
	var dense := PackedFloat32Array()
	sparse.resize(cols.size())
	dense.resize(cols.size())
	for i in cols.size():
		var d := cols[i].a / maxf(op, 0.05)
		sparse[i] = smoothstep(0.02, 0.3, d)
		dense[i] = smoothstep(0.3, 0.8, d)
	if kind == "stubble":
		_detail(m, _planar_uvs(m[1], "beard_stubble", BEARD_DENS, _detail_off(3)), "beard_stubble", (0.126 + op * 0.2) * thin_k, sparse)
		return
	var a := "beard_%s_a" % kind
	var b := "beard_%s_b" % kind
	var density := BEARD_DENS * (1.45 if kind == "curly" else 1.15)
	_detail(m, _planar_uvs(m[1], a, density, _detail_off(3)), a, 0.5 * thin_k, sparse)
	_detail(m, _planar_uvs(m[1], b, density, _detail_off(4)), b, op * 0.5 * thin_k, dense)


## Cor da barba num ponto da malha (densidade no alfa).
func _beard_px(p: Vector2, P: Dictionary, col: Color, gray: float, short: bool, patchy: float, op: float) -> Color:
	var q := _uv(p)
	var dens := _beard_dens(q.x, q.y, P, false)
	# Estilo por cima (por fazer com cavanhaque): a outra barba entra cheia sobre a sombra
	var d2 := 0.0
	if P.has("ov"):
		var P2: Dictionary = FaceGen.BEARD_PARTS[int(P["ov"])]
		d2 = _beard_dens(q.x, q.y, P2, false) * float(P2["op"])
	if dens <= 0.0 and d2 <= 0.0:
		return Color(col, 0.0)
	dens *= 1.0 - 0.5 * patchy * smoothstep(0.15, 0.45, absf(q.x))
	var lum := 0.95 - 0.22 * clampf(q.x, -1.0, 1.0) - 0.2 * smoothstep(0.6, 1.3, q.y) + 0.12 * _g2(q.x + 0.3, q.y - 0.5, 0.3, 0.2)
	lum += 0.05 * sin(q.x * 23.0 + q.y * 7.0) * sin(q.y * 19.0 - q.x * 5.0)
	var c := col.lerp(Color.BLACK, (1.0 - lum) * 0.6) if lum < 1.0 else col.lerp(col.lightened(0.3), lum - 1.0)
	# Pontas mais claras e mais quentes no queixo e nas bochechas
	c = c.lerp(col.lightened(0.18).lerp(Color("#8A5A3A"), 0.15), 0.25 * smoothstep(0.7, 1.2, q.y) + 0.1 * smoothstep(0.4, 0.8, absf(q.x)))
	# Os primeiros fios brancos aparecem nos cantos do queixo
	c = c.lerp(Color("#D9D6D0"), gray * _g2(absf(q.x) - 0.3, q.y - 0.95, 0.16, 0.22))
	# 1.53: volume da barba fora do rosto. Embaixo do queixo ela vira para baixo (sombra) e nas
	# laterais vira para longe da luz; sem isso a parte pendurada era uma placa chapada e clara
	var thq := _th(q.x, q.y)
	if thq > 0.9:
		var down := smoothstep(0.55, 1.05, q.y)
		var occ := smoothstep(0.9, 1.3, thq)
		c = c.lerp(c.darkened(0.5), occ * lerpf(0.2, 0.55, down))
	var k2 := clampf(d2 / maxf(dens * op + d2, 0.001), 0.0, 1.0) if d2 > 0.0 else 0.0
	if short:
		# Barba por fazer vista de longe é uma sombra fria na pele, não uma mancha marrom
		c = c.lerp(_shadow_col, 0.3 * (1.0 - k2))
	# 1.28.5: a massa nunca fica bem mais clara que o próprio pelo (na pele escura, a barba preta
	# puxada para o marrom quente e para a sombra fria virava uma máscara mais clara que o rosto)
	var cap := col.get_luminance() * 1.3 + 0.03
	var cl := c.get_luminance()
	if cl > cap:
		c = Color(c.r * cap / cl, c.g * cap / cl, c.b * cap / cl)
	# A massa dá profundidade, os pelos dão a cobertura. Uma base opaca transformava
	# bigode, barba branca e barba curta em peças coladas sobre a pele; fraca demais, a pele
	# aparecia entre os pontos e a barba parecia sujeira.
	# Barba rala: menos véu (virava uma mancha marrom-acinzentada); os fios fazem a barba
	# Barba curta cheia (não a por fazer): o meio da densidade pesa mais, senão a barba escura na
	# pele clara virava um cinza de poeira
	var dd := maxf(dens * op, d2)
	var seed_offset := float(int(_f["beard_seed"]) % 151)
	var direction := q.x * (1.0 + q.y * 0.47) + sin(q.y * 9 + seed_offset) * 0.02
	# As mechas abrem a partir do filtro, na direção dos cantos da boca.
	var upper := _g2(q.x, q.y - (_M + _N) * 0.5, _MW * 1.32, 0.092)
	direction += upper * tanh(q.x * 8.0) * (_M - q.y) * 0.95
	var long := smoothstep(0.075, 0.31, float(P["ln"]))
	# A sombra sob o lábio separa o volume da mosca. Ao descer
	# sobre o pescoço a barba cheia recebe menos luz e esconde a pele.
	var lip := _g2(q.x, q.y - _M - 0.1, 0.24, 0.058)
	var below := smoothstep(0.75, 1.055, q.y)
	c = c.darkened(0.22 * lip + below * (0.2 + 0.14 * long))
	var clump := float(P.get("grain", 0.57))
	var grain := float(_f.get("beard_grain", 1.0))
	var texture := 0.084 * sin(12.0 * q.y + 2.4 * q.x) * float(_f.get("beard_flow", 0.0))
	texture += 0.021 * sin(10.0 * q.y + direction * 12.4) * grain
	var bundle := _vnoise((direction + texture) * (27.5 - 10.2 * clump) + seed_offset, q.y * (9.4 - 4.7 * clump))
	var jaw := smoothstep(0.28, 0.85, q.y)
	var bright := 0.031 + 0.079 * jaw - 0.067 * below
	var ridge := _g(absf(q.x) - 0.33 + 0.15 * q.y, 0.226)
	var light_arc := ridge * _g(q.y - 0.81, 0.225) * (0.57 - q.x * 0.39)
	c = c.lightened(light_arc * (0.11 + 0.08 * bundle) + upper * 0.063 * bundle)
	# A faixa clara acompanha a curva da mandíbula e o bigode fica
	# mais escuro na base. Os sulcos continuam até a ponta das mechas.
	var furrow := 0.5 + 0.5 * sin((direction + texture) * 34.0 / grain + 3.2 * bundle)
	var ripple := bundle * 0.59 + furrow * 0.41
	# A barba acompanha a rotação do queixo. Sob o lábio e junto à
	# gola a luz cai mais rápido que no alto das mechas da mandíbula.
	var flood := _g(q.x + 0.4 + _turn * 0.69, 0.419)
	var crest := _g(q.y - 0.88 + 0.47 * absf(q.x) - 0.044 * bundle, 0.198)
	var reflected := smoothstep(0.5, 0.89, q.x) * (1.0 - below)
	var raised := smoothstep(0.18, 0.79, ripple) * (0.47 if short else 1.0)
	var key := (0.13 + 0.12 * long) * flood * (0.19 + 0.81 * crest)
	c = c.lerp(Color("#F2D9BE"), key * raised)
	c = c.lerp(Color("#ACCAE7"), 0.333 * raised * reflected)
	c = c.darkened(0.218 * smoothstep(-0.21, 0.49, q.x) + below * (0.067 + 0.069 * long))
	c = c.darkened(0.31 * (1.0 - ripple) + 0.16 * upper * smoothstep(_N, _M, q.y))
	c = c.lightened(pow(ripple, 2.0) * bright * 1.27)
	c = c.darkened(0.13 * smoothstep(0.67, 0.99, absf(q.x)) + 0.16 * _g(q.x, 0.095) * below * float(P.get("cleft", 0.0)))
	var roots := (0.61 + 0.39 * smoothstep(0.0, 0.69, dd)) * (0.735 + bundle * 0.265)
	if not short:
		# A faixa que faz a curva de cada lado do queixo recebe luz
		# só no dorso. Os sulcos prolongam a divisão debaixo da boca.
		var lower := _g2(absf(q.x) - 0.246, q.y - 0.861 + 0.126 * absf(q.x), 0.274, 0.122)
		var rake := smoothstep(0.21, 0.83, ripple)
		var facing := clampf(0.63 - q.x * 0.56 - 0.23 * _turn, 0.17, 1.0)
		var halo := lower * facing + 0.71 * upper * (1.0 - smoothstep(_N + 0.049, _M, q.y))
		c = c.darkened((1.0 - rake) * (0.17 + 0.21 * long) + below * 0.087)
		c = c.lerp(Color("#F2D8B6"), halo * (0.061 + 0.191 * rake))
		if q.y < 0.308 and int(_f.style) != FaceGen.H_BALD:
			var temple := smoothstep(0.731, 0.97, absf(q.x)) * (1.0 - smoothstep(-0.12, 0.308, q.y))
			c = c.lerp((_f.hair as Color).darkened(0.21), temple * _fade_k(q) * 0.62)
	if P.has("wing"):
		var wing := _sideburn_silver(q.x, q.y) * float(P.wing)
		c = c.lerp(Color("#C4BFB5"), wing * (0.105 + 0.42 * bundle))
	# A luz chega à pele entre os feixes do rosto. Nas mechas
	# pendentes só há o reflexo nos fios voltados para a lâmpada.
	var skin_window := (1.0 - smoothstep(0.55,0.873,q.y)) * smoothstep(0.26,0.53,absf(q.x))
	var furrow_shade := _vnoise(7.2*direction + seed_offset, 3.66*q.y)
	c = c.lerp(_skin, skin_window * (0.076 + 0.115 * (1.0 - bundle)))
	var arc := _g(q.y + 0.36 * absf(q.x) - 0.943 - furrow_shade * 0.09,0.138)
	# Os mesmos grupos de pigmento continuam na face profunda e
	# no perfil. O queixo ilumina só os fios acima da curvatura.
	var shadow_k := smoothstep(0.68,1.03,q.y+0.307*absf(q.x))
	var crest_k := 0.5 + 0.5*cos(direction*19.0+seed_offset*0.29+0.86*furrow_shade)
	c = c.darkened((0.142 * shadow_k + 0.119 * (1.0-crest_k)) * (0.58 if short else 1.0))
	c = c.lerp(Color("#E4C39E"),arc*(0.073 + 0.145*ripple + 0.131*crest_k)*(1.0-below*0.66))
	var coverage := dd * 0.752 if short else pow(dd, 0.616) * 0.985
	coverage *= 1.0 - skin_window * (0.283 - 0.276 * furrow_shade)
	coverage *= roots * (1.0 - 0.316 * patchy)
	if not short:
		coverage *= 1.0 - upper * 0.32
	if long > 0.0:
		coverage = lerpf(coverage, 0.986, long * smoothstep(0.24, 0.78, dd) * (0.11 + 0.89 * below))
	if P.has("chin_salt"):
		var streak := _g(q.x + (bundle - 0.5) * 0.115, 0.31)
		var amount := smoothstep(_M + 0.12, 1.04, q.y) * float(P.chin_salt)
		c = c.lerp(Color("#BEBAAF"), streak * amount * (0.19 + 0.43 * bundle))
	if _drawn_card and head_only and short:
		# Na pesagem a mandíbula ocupa poucos pixels. Reunir os fios
		# subpixel na mesma máscara sem apagar o desenho do bigode.
		var close := smoothstep(128.0, 266.0, _s)
		var contrast := 1.0 - smoothstep(0.144, 0.571, _skin.get_luminance())
		var volume := 0.71 + 0.215 * contrast + 0.115 * below - 0.182 * patchy
		coverage = lerpf(coverage, minf(0.94, sqrt(dd) * volume), 0.92 - 0.316 * close)
		c = c.darkened((0.27 + 0.237 * contrast) * (1.0 - close * 0.46))
	return Color(c.darkened(0.08), coverage)


## Tabela raio-por-ângulo de um contorno "estrelado" a partir de `center`.
func _angle_radius_table(center: Vector2, contour: PackedVector2Array, bins: int) -> PackedFloat32Array:
	var tab := PackedFloat32Array()
	tab.resize(bins)
	tab.fill(0.0)
	var n := contour.size()
	for i in n:
		var a := contour[i] - center
		var b := contour[(i + 1) % n] - center
		for k in 9:
			var d := a.lerp(b, k / 8.0)
			var bi := int(floor(fposmod(d.angle(), TAU) / TAU * bins)) % bins
			tab[bi] = maxf(tab[bi], d.length())
	# Preenche buracos com o vizinho
	for pass_i in 2:
		for i in bins:
			if tab[i] <= 0.0:
				tab[i] = maxf(tab[(i + bins - 1) % bins], tab[(i + 1) % bins])
	return tab


## 1 bem dentro do contorno, 0 fora, com uma borda macia.
func _inside_star(center: Vector2, tab: PackedFloat32Array, p: Vector2) -> float:
	var d := p - center
	var bins := tab.size()
	var x := fposmod(d.angle(), TAU) / TAU * bins
	var i := int(floor(x)) % bins
	var r := lerpf(tab[i], tab[(i + 1) % bins], x - floor(x))
	if r <= 0.0:
		return 0.0
	return 1.0 - smoothstep(0.86, 1.0, d.length() / r)


## Grade retangular (em coordenadas do rosto) com cor por vértice; só emite as células com algo visível.
func _grid(u0: float, u1: float, v0: float, v1: float, nu: int, nv: int, shader: Callable) -> Array:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for j in nv + 1:
		for i in nu + 1:
			var p := _px(lerpf(u0, u1, float(i) / nu), lerpf(v0, v1, float(j) / nv))
			pts.append(_cl(p))
			cols.append(shader.call(p))
	var row := nu + 1
	for j in nv:
		for i in nu:
			var a := j * row + i
			if cols[a].a + cols[a + 1].a + cols[a + row].a + cols[a + row + 1].a < 0.004:
				continue
			idx.append_array([a, a + row, a + row + 1, a, a + row + 1, a + 1])
	var m := [idx, pts, cols]
	_emit(m)
	return m


func _beard_hairs(rng: RandomNumberGenerator) -> void:
	if _beard_data.size() < 3:
		return
	if float(_beard_p.get("wild", 0.0)) > 0.0:
		var wc: Color = _bcol
		for i in int(40 * clampf(_det, 0.4, 1.6)):
			var a := rng.randf_range(0.15, PI - 0.15)
			var r := rng.randf_range(0.85, 1.35)
			var p := _px(cos(a) * float(_f["cheek_w"]) * r * 0.9, 0.55 + sin(a) * (0.55 + float(_beard_p["ln"])) * r)
			# Fio rebelde só na borda da barba (não solto sobre a camisa)
			var qw := _uv(p)
			if _beard_dens(qw.x, qw.y, _beard_p, false) < 0.25:
				continue
			var dir := Vector2(cos(a), sin(a) * 1.2).normalized()
			_r_line(_cl(p), _cl(p + dir * _s * rng.randf_range(0.015, 0.035)), Color(wc.lightened(rng.randf_range(0.0, 0.2)), 0.35), maxf(0.6, _s * 0.003), true)
	_beard_strands(rng, _beard_p)
	_beard_locks()
	var m := _beard_p
	if _beard_p.has("ov"):
		var over: Dictionary = FaceGen.BEARD_PARTS[int(_beard_p.ov)]
		if int(over.mu) > 0:
			m = over
		_beard_strands(rng, over)
	if int(m.mu) > 0 and int(m.tx) != 0:
		_moustache_fibres(m)
	if float(_beard_p.get("brd", 0.0)) > 0.0:
		if _beard_p.has("twins"):
			_beard_braid(float(_beard_p.brd), -0.107)
			_beard_braid(float(_beard_p.brd), 0.107)
		else:
			_beard_braid(float(_beard_p.brd))


## Pequenos feixes seguem o crescimento da barba, chegando até a
## parte que passa do queixo. A malha já recorta boca, falhas e degradê.
static func _sideburn_silver(u: float, v: float) -> float:
	var bend := u + sin(v * 12.0) * 0.018
	return smoothstep(0.42, 0.79, absf(bend) + 0.22 * v) * (1.0 - smoothstep(0.06, 0.7, v))


## As fibras usam a mesma projeção da pele. Cada faixa tem ponta
## fina e um reflexo localizado. O lote inteiro usa uma única malha.
func _beard_ribbon(ids: PackedInt32Array, pts: PackedVector2Array, cols: PackedColorArray,
		a: Vector2, b: Vector2, bend: float, width: float, tint: Color, shine: float, curl: float = 0.0) -> void:
	var normal := (b - a).normalized().orthogonal()
	var dark := tint.darkened(0.32)
	var lit := tint.lightened(shine)
	for j in 5:
		var t := j * 0.25
		var h := 0.0 if j == 0 or j == 4 else (1.0 if j == 2 else 0.707)
		var center := a.lerp(b, t) + normal * h * (bend + (2.0 * t - 1.0) * curl)
		var offset := normal * width * (1.0 - t) * (0.38 + 1.15 * h)
		var c := dark.lerp(lit, h * (1.15 - 0.45 * t))
		var index := pts.size()
		pts.append(_cl(center - offset))
		pts.append(_cl(center + offset))
		cols.append(Color(c, tint.a * h))
		cols.append(Color(c.darkened(0.18), tint.a * h * 0.73))
		if j > 0:
			ids.append(index - 2)
			ids.append(index - 1)
			ids.append(index)
			ids.append(index)
			ids.append(index - 1)
			ids.append(index + 1)


## A direção emerge do filtro e se abre em leque. A ponta é calculada
## sobre o lábio desenhado, inclusive no sorriso e na boca aberta.
func _moustache_fibres(m: Dictionary) -> void:
	if _mouth_top.size() < 15 or _s < 56.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f.beard_seed), "bigode"])
	var mu := int(m.mu)
	var thick := mu in [4, 8]
	var thin := mu in [2, 5, 7]
	var split := float(m.get("split", 0.0))
	var width := float(m.get("mw", 1.0)) * (1.16 if mu == 8 else (0.91 if thin else 1.0))
	var height := float(m.get("mh", 1.0)) * (0.049 if thin else (0.142 if thick else 0.102))
	var amount := clampf(float(_f.get("beard_density", 1.0)), 0.35, 1.0) * float(m.op)
	var gray := maxf(float(_f.get("gray", 0.0)), float(m.get("salt", 0.0)))
	var n := int(61 * clampf(_s / 141.0, 0.43, 1.68))
	var pts := PackedVector2Array()
	var ids := PackedInt32Array()
	var cols := PackedColorArray()
	for side: float in [-1.0, 1.0]:
		for i in n:
			var u := (i + rng.randf()) / n
			var f := minf(1.0, u * width)
			var q := 7.0 + side * 7.0 * f
			var j := mini(13, int(q))
			var lip := _mouth_top[j].lerp(_mouth_top[j + 1], q - j)
			var seam := _mouth_upper_edge[j].lerp(_mouth_upper_edge[j + 1], q - j)
			var flank := smoothstep(0.27, 1.0, u)
			var roll := sin(PI * u)
			var a := lip - Vector2(0.0, height * _fh * (0.49 + 0.51 * roll))
			a.y = maxf(a.y, _px(0.0, _N + 0.019).y)
			a.x -= side * _fw * (0.071 * f + 0.036 * roll)
			a.y += rng.randf_range(-0.016, 0.026) * _fh
			var b := lip.lerp(seam, 0.92 if mu == 8 else (0.48 if thick else 0.19))
			b.x += side * _fw * flank * (0.047 + 0.055 * float(m.get("splay", 0.0)))
			b.y += _fh * (rng.randf_range(-0.018, 0.014) + flank * (0.039 if thick else 0.019))
			if absf(a.x - _hc.x) < split * _fw:
				continue
			var density := amount * (0.46 + 0.54 * smoothstep(0.008, 0.25, u)) * (1.0 - smoothstep(0.72, 1.14, u))
			var tone := _bcol.darkened(rng.randf_range(0.13, 0.48))
			if rng.randf() < gray * 0.49:
				tone = _bcol.lerp(Color("#CDC2B1"), 0.62)
			var light := rng.randf_range(0.153, 0.329) * (0.85 - 0.28 * side) if i % 3 == 0 else 0.029
			var bend := side * _fw * (0.004 + 0.018 * roll + rng.randf_range(-0.012, 0.012))
			var span := maxf(0.44, _fw * rng.randf_range(0.0067, 0.015))
			_beard_ribbon(ids, pts, cols, a, b, bend, span, Color(tone, density * 0.92), light)
	if not ids.is_empty():
		_r_tri(ids, pts, cols)


func _beard_locks() -> void:
	var length := float(_beard_p.get("ln", 0.0))
	if _s < 85.0 or int(_beard_p.tx) == 0 or _beard_p.has("brd"):
		return
	var points: PackedVector2Array = _beard_data[1]
	var shades: PackedColorArray = _beard_data[2]
	var cand := PackedInt32Array()
	for i in points.size():
		if shades[i].a < 0.157:
			continue
		var q := _uv(points[i])
		if q.y < _M + 0.084 and absf(q.x) < _MW * 1.21:
			continue
		cand.append(i)
	if cand.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f.beard_seed), "mechas"])
	var silver := maxf(float(_f.get("gray", 0.0)), float(_beard_p.get("salt", 0.0)))
	var chin_salt := float(_beard_p.get("chin_salt", 0.0))
	var wing := float(_beard_p.get("wing", 0.0))
	var wave := float(_beard_p.get("wave", 0.0)) + float(_beard_p.get("cr", 0.0))
	var nat: Color = _f.get("brow_nat", _bcol)
	var pts := PackedVector2Array()
	var ids := PackedInt32Array()
	var cols := PackedColorArray()
	var n := mini(cand.size(), int((164.0 + length * 190.0) * minf(_s / 153.0, 1.35)))
	for i in n:
		var idx := cand[mini(cand.size() - 1, int((i + rng.randf()) * cand.size() / n))]
		var q := _uv(points[idx])
		var density := pow(clampf(shades[idx].a, 0.0, 1.0), 0.81)
		var drop := smoothstep(0.78, 1.13, q.y)
		var flank := smoothstep(0.37, 0.89, absf(q.x))
		var phase := float(int(_f.beard_seed) % 83) + q.y * 5.3 + q.x * 12.9
		var fork := tanh(q.x * 7.0) * float(_beard_p.get("cleft", 0.0))
		var drift := -q.x * (0.41 + 0.29 * drop + 0.49 * flank) + fork * 0.33 * drop + sin(phase) * 0.29
		# O fio ganha peso ao passar a linha do maxilar. As pontas de
		# uma barba longa voltam a cair soltas abaixo do queixo.
		drift *= 1.0 - drop * 0.71
		var axis := Vector2(drift, 1.0).normalized()
		var span := _fw * (0.164 + length * 0.36) * rng.randf_range(0.72, 1.32) * (0.45 + 0.55 * density)
		span *= lerpf(0.42, 1.0, smoothstep(0.3, 0.88, q.y))
		var bend := span * (sin(phase * 1.8) * 0.179 + rng.randf_range(-0.09, 0.09))
		bend += span * (0.046 * float(_f.get("beard_flow",0.0)) - 0.105 * q.x * flank)
		var glint := clampf(0.68 - q.x * 0.43 - 0.41 * drop + 0.21 * cos(phase), 0.11, 1.0)
		var pale := maxf(silver * (0.58 + flank * 0.43), chin_salt * _g(q.x, 0.31) * smoothstep(_M, 1.02, q.y))
		pale = maxf(pale, wing * _sideburn_silver(q.x, q.y))
		var dark := _bcol.lerp(nat, 0.48).darkened(0.44)
		for k in 3:
			var offset := Vector2(0.0 if k == 0 else (0.014 if k == 1 else -0.018), 0.0) * _fw
			var a := points[idx] + offset - axis * span * (0.39 + 0.23 * drop)
			var b := a + axis * span * rng.randf_range(0.92, 1.11)
			b.x += _fw * rng.randf_range(-0.017, 0.017)
			var width := maxf(0.42, _fw * rng.randf_range(0.005, 0.011))
			var c := dark if k != 1 else _bcol
			if k == 0:
				width *= 1.9
			elif rng.randf() < pale:
				c = _bcol.lerp(Color("#E1DBD1"), rng.randf_range(0.34, 0.72)).darkened(0.31 * drop)
			var hue := Color(c, density * (0.5 if k == 0 else 0.62))
			var shine := glint * (0.247 if k == 1 else 0.036)
			_beard_ribbon(ids, pts, cols, a, b, bend, width, hue, shine, wave * span * 0.311)
	_r_tri(ids, pts, cols)


## Fios da barba `P` sobre a malha já montada.
func _beard_strands(rng: RandomNumberGenerator, P: Dictionary) -> void:
	var f := _f
	var col: Color = _bcol
	var ln: float = P["ln"]
	var op: float = P["op"]
	var tx: int = int(P["tx"])
	# Os fios nascem nos vértices da malha da barba (a densidade já está no alfa)
	var pts: PackedVector2Array = _beard_data[1]
	var cols: PackedColorArray = _beard_data[2]
	var cand := PackedInt32Array()
	for i in cols.size():
		if cols[i].a > 0.12 * op:
			cand.append(i)
	if cand.is_empty():
		return
	var patchy := minf(1.0, _beard_patchiness(P) * 1.6)
	# Muitos fios finos: poucos e grossos davam barba de pontinhos
	# (1.37.0: mais fios e mais finos, cada um sumindo na ponta: de longe a barba vira massa de pelo,
	# de perto cada fio aparece, como numa foto; antes eram tracinhos de tinta iguais)
	var n := int((1700 if tx == 0 else 1500 + ln * 1300.0) * clampf(_det, 0.35, 1.8) * (0.6 + op * 0.6) * (1.0 + patchy * 0.4))
	# Tufos pequenos recebem menos fios. Usar a mesma quantidade
	# sobre um bigode e uma barba inteira deixava o bigode opaco.
	if tx != 0 and float(P.ch) == 0.0 and float(P.jw) == 0.0 and float(P.sd) == 0.0:
		n = int(n * (0.31 if float(P.cn) > 0.0 else (0.22 if int(P.mu) in [3, 5, 6, 7] else 0.076)))
	var w := maxf(0.4, _s * 0.0016)
	var dark_b := 1.0 - clampf(col.get_luminance() * 4.0, 0.0, 1.0)
	var gray_b := clampf(maxf(float(P.get("salt", 0.0)), float(f.get("gray", 0.0)) * 1.15), 0.0, 0.92)
	var nat_b: Color = f.get("brow_nat", col)
	var chin_salt := float(P.get("chin_salt", 0.0))
	var wing := float(P.get("wing", 0.0))
	var sweep := float(P.get("splay", 0.0))
	var grain := float(f.get("beard_grain", 1.0))
	var coils := float(P.get("cr", 0.0))
	var wave := float(P.get("wave", 0.0))
	# Estilos de contorno marcado espalham menos: o fio não "vaza" para fora do desenho
	var jit := _fw * lerpf(0.034, 0.015, float(P["sh"]))
	for k in n:
		var i := cand[rng.randi() % cand.size()]
		var dens := cols[i].a / maxf(op, 0.01)
		if rng.randf() > dens:
			continue
		var p := pts[i] + Vector2(rng.randf_range(-jit, jit), rng.randf_range(-jit, jit))
		if not _inside(p):
			continue
		# Cada fio confere a densidade no ponto exato onde nasce (e as falhas, se houver)
		var qp := _uv(p)
		var dp := _beard_dens(qp.x, qp.y, P, patchy > 0.01)
		if rng.randf() > dp:
			continue
		if tx == 0:
			# Pelos curtos: tracinhos finos e claros, não pontos grossos
			var direction := -qp.x * 0.84 + float(f.get("beard_flow", 0.0)) * sin(qp.y * 11.5 + qp.x)
			if qp.y < _M and absf(qp.x) < _MW * 1.1:
				direction = tanh(qp.x * 7.5)
			var dd := Vector2(rng.randf_range(-0.33, 0.33) + direction, 1.0).normalized() * _s * rng.randf_range(0.0027, 0.0067) * grain
			var sa := rng.randf_range(0.159, 0.348) * (0.49 + op)
			if _drawn_card:
				sa *= 0.68
			var sc := col.darkened(0.22)
			if wing > 0.0 and rng.randf() < wing * _sideburn_silver(qp.x, qp.y):
				sc = Color("#B0A697")
			_r_polyline_colors(PackedVector2Array([p, p + dd * 0.5, p + dd]), PackedColorArray([Color(sc, sa), Color(sc, sa * 0.8), Color(sc, 0.0)]), maxf(0.4, _s * 0.0015), true)
			continue
		var u := qp.x
		var v := qp.y
		# Os pelos descem pelas bochechas e, perto da borda, acompanham a mandíbula até o queixo
		# (fio reto para baixo na lateral "sai" do rosto e deixa a barba com borda de recorte)
		var vv := clampf(v, 0.0, 0.98)
		var slope := (_hw(vv + 0.02) - _hw(vv - 0.02)) / 0.04 * _fw / _fh
		var edge := smoothstep(0.35, 0.95, absf(u) / maxf(0.05, _hw(vv)))
		# A direção muda quando termina a mandíbula. Seguir a tangente
		# do queixo nessa região produzia riscos horizontais na ponta.
		var hanging := smoothstep(0.72, 1.01, v) * smoothstep(0.018, 0.19, ln)
		slope = lerpf(slope, -0.46 * absf(u), hanging)
		var whorl := float(f.get("beard_flow", 0.0)) * cos(v * 8.4 - 2.8 * u) * (1.0 - edge)
		whorl += sin(float(int(f.beard_seed)%83) + v*5.3 + u*9.1) * (0.21 - 0.13 * hanging)
		var split_dir := float(P.get("cleft", 0.0)) * tanh(8.0 * u) * smoothstep(0.81, 1.12, v)
		var dir := Vector2(signf(u) * slope * edge + u * 0.12 * (1.0 - edge) + whorl + split_dir * 0.43, 1.0).normalized()
		if absf(v - (_N + _M) * 0.5) < 0.08 and absf(u) < _MW * 1.1:
			dir = Vector2(tanh(u * 6.4) * (0.95 + sweep * 1.15), 1.0).normalized()
		# Os fios vizinhos acompanham a mesma ondulação local.
		var lock := sin(26.0 * u / grain + 2.2 * sin((7.0 + 4.0 * wave) * v) + float(int(f["beard_seed"]) % 31))
		var chin := smoothstep(_M, 0.97, v) * (1.0 - edge)
		var length := _s * (0.0092 + ln * 0.041) * rng.randf_range(0.48, 1.47) * lerpf(0.55, 1.0, smoothstep(0.21, 0.7, dens))
		length *= (0.92 + 0.2 * chin + 0.08 * lock) * (0.86 + 0.31 * float(P.get("grain", 0.57)))
		var bend := dir.orthogonal() * length * (rng.randf_range(-0.15, 0.15) + lock * (0.14 + 0.12 * ln))
		var tip := p + dir * length + bend * 0.4
		var qt := _uv(tip)
		var dt := _beard_dens(qt.x, qt.y, P, false)
		var edge_out := smoothstep(0.96, 1.04, _th(u, v)) * smoothstep(0.35, 0.6, v)
		if dt < 0.2 and edge_out < 0.5:
			# A ponta sairia da barba: fio curto e fraco, que só suaviza a borda
			length *= 0.4
			bend *= 0.4
			tip = p + dir * length + bend * 0.4
		elif dt < 0.2:
			# 1.53: na silhueta (mandíbula e embaixo do queixo) o fio passa da borda: a barba
			# termina em pelos soltos contra o fundo, não num degradê liso
			length *= 0.85
			tip = p + dir * length + bend * 0.6
		# 1.53: fios claros só onde a luz bate (bochecha do lado da luz, alto da barba); espalhados
		# por igual eles viravam grãos de arroz sobre um feltro
		var p_light := 0.14 + 0.3 * clampf(-u + 0.2, 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.15, v))
		var light := rng.randf() < p_light
		var c := _hl(col, rng.randf_range(0.04, 0.15)) if light else col.darkened(rng.randf_range(0.08, 0.32))
		if light and dark_b > 0.0:
			# Barba preta: o fio que pega luz fica cinza-azulado (clarear o preto não aparece)
			c = c.lerp(Color(0.46, 0.44, 0.43), 0.3 * dark_b)
		if gray_b > 0.04 or chin_salt > 0.0 or wing > 0.0:
			# Grisalha: cada fio é branco ou da cor natural (sal e pimenta), não um cinza por igual
			var silver := gray_b * (0.66 + 0.48 * edge + 0.12 * lock + 0.12 * chin)
			silver = maxf(silver, chin_salt * chin * _g(u + lock * 0.046, 0.33) * 0.65)
			silver = maxf(silver, wing * _sideburn_silver(u, v))
			var band := 0.83 + 0.21 * sin(31.0 * u / grain + lock + 1.8 * v)
			c = Color(0.8, 0.79, 0.76).darkened(rng.randf_range(0.0, 0.18)) if rng.randf() < silver * band else nat_b.darkened(rng.randf_range(0.0, 0.2)).lerp(col, 0.3)
			c = c.darkened(hanging * (0.18 + 0.08 * u))
		# o lado da luz (esquerda) brilha um pouco mais
		c = c.lerp(_hl(col, 0.3), 0.25 * clampf(-u, 0.0, 1.0))
		var mid := p + dir * length * 0.5 + bend
		var a := rng.randf_range(0.36, 0.71) * op * (0.45 + 0.55 * minf(dp, maxf(dt, 0.2))) * (1.0 - 0.3 * gray_b)
		var rim := smoothstep(0.39, 0.86, u) * (1.0 - smoothstep(0.665, 1.057, v))
		var panel := _g(u + 0.43 + _turn, 0.439) * _g(v - 0.853 + 0.51 * absf(u), 0.241)
		var crest := 0.5 + 0.5 * cos(8.8 * v + 2.5 * lock)
		var lobe := (0.27 + 0.73 * crest) * ((0.27 if light else 0.076) * panel + (0.529 if light else 0.161) * rim)
		c = c.lerp(Color("#DFE5F0") if rim > 0.39 else Color("#FFEBCC"), lobe)
		c = c.darkened(0.32 * hanging + 0.23 * smoothstep(-0.11, 0.58, u) * (1.0 - rim))
		if coils > 0.0:
			# O fio enrola sobre si, acompanhando a direção do vizinho.
			# Reduz o raio nas falhas e perto do contorno dos lábios.
			var amplitude := rng.randf_range(0.31, 0.65) * (0.44 + 0.56 * dp)
			length *= 1.19 + 0.29 * dp
			var angle := rng.randf_range(-0.57, 0.57) + lock * 1.7
			var curve := PackedVector2Array()
			var hues := PackedColorArray()
			for j in 6:
				var t := j * 0.2
				var shift := angle + t * 4.23
				var side := dir.orthogonal() * (sin(shift) - sin(angle)) * amplitude
				var fall := dir * (t + 0.21 * (cos(shift) - cos(angle)))
				curve.append(_cl(p + (fall + side) * length))
				hues.append(Color(c.lightened(0.049 * maxf(0.0, sin(shift))), a * (0.54 + 0.45 * sin(t * PI)) * (1.0 - smoothstep(0.6, 1.0, t))))
			_r_polyline_colors(curve, hues, w * 0.94, true)
			continue
		_r_polyline_colors(PackedVector2Array([p, mid, tip]), PackedColorArray([Color(c, a * 0.7), Color(c, a), Color(c, a * 0.1)]), w * 0.85, true)


## Trança pendurada no queixo (cavanhaque ou barba longa trançada).
func _beard_braid(extra: float, offset: float = 0.0) -> void:
	var ln: float = float(_beard_p["ln"])
	var col := _bcol
	var top := _px(offset, 1.0 + ln * 0.55)
	var bot := _px(0.03 + offset * 1.42, 1.08 + ln * 0.9 + extra)
	var hw := _fw * (0.08 if offset == 0.0 else 0.06)
	var w := maxf(0.4, _s * 0.0024)
	_braid(PackedVector2Array([top, top.lerp(bot, 0.53) + Vector2(offset * _fw * 0.11, 0.0), bot]), hw, col, true, true)
	for i in 5:
		var x := lerpf(-0.5, 0.5, i / 4.0) * hw
		_r_line(_cl(bot + Vector2(x * 0.6, 0)), _cl(bot + Vector2(x, _fh * 0.06)), Color(col.darkened(0.1), 0.7), w * 1.2, true)


# ---------------------------------------------------------------------------
# Cabelo
# ---------------------------------------------------------------------------

## Reflexo do cabelo: no cabelo escuro clareia bem menos (o clarear direto virava riscos e argolas
## cinza sobre o cabelo preto).
static func _hl(c: Color, amt: float) -> Color:
	return c.lerp(c.lightened(amt), 0.4 + 0.6 * clampf(c.get_luminance() * 2.4, 0.0, 1.0))


func _hs(key: String, def: Variant) -> Variant:
	return _hair_style.get(key, def)


## Cor do cabelo em um ponto: luz de cima à esquerda, raiz mais escura, faixa de brilho.
func _hair_col(p: Vector2, w: float, t: float, gloss: float) -> Color:
	var f := _f
	var hair: Color = f["hair"]
	var q := _uv(p)
	var dn := Vector2(q.x, q.y * 0.9).normalized() if q.length() > 0.001 else Vector2(0, -1)
	var lum := 0.66 + 0.4 * dn.dot(Vector2(-0.24, -0.97))
	# A luz depende da posição na cabeça, igual na calota e nas mechas.
	# O parâmetro local w continua reservado à tinta nas pontas.
	var c := hair.lerp(Color.BLACK, clampf((1.0 - lum) * 0.75, 0.0, 0.9))
	# A faixa de crescimento tem pigmento da raiz. Em tinturas claras
	# ela permanece mais escura e varia com o agrupamento das mechas.
	var spiral := float(f.get("whorl_angle", 0.0))
	var lane := t * 28.0 + spiral + 0.81 * sin(t * 15.0 + w * 1.8)
	var root := 1.0 - smoothstep(0.047, 0.419 + 0.112 * sin(lane) + 0.078 * cos(3.5 * lane), w)
	if f.style == FaceGen.H_BLEACHED:
		root *= 0.45
	var pigment_k := float(f.get("root_tint", 0.12)) * root
	# O couro e a raiz absorvem a luz que atravessa as mechas.
	# No cabelo claro a raiz é mais quente e escura que a ponta.
	var hair_luma := hair.get_luminance()
	if int(f.hair_i) in [4, 5, 9, FaceGen.HC_HONEY]:
		var warmth := smoothstep(0.227, 0.554, hair_luma)
		c = c.lerp(Color("#9D6540"), warmth * (0.209 + 0.237 * root))
	c = c.darkened(pigment_k + root * (0.115 + 0.186 * hair_luma))
	if int(f.hair_i) in FaceGen.DYED:
		c = c.lerp((f.get("brow_nat", hair) as Color).darkened(0.15), 0.46 * root)
	var grain := float(int(f["hair_seed"]) % 811) + t * 79.0 + 1.45 * sin(w * 3.0 + t * 24.0)
	var occlusion := 0.5 * sin(grain) + 0.5 * sin(2.8 * grain + w * 7.0)
	c = c.darkened((0.08 + 0.13 * maxf(0.0, occlusion)) * (1.0 - smoothstep(0.07, 0.5, w)))
	var tex: int = int(f["texture"])
	var gl: float = float([0.5, 0.36, 0.2, 0.1][tex]) + gloss
	var ang := atan2(q.y, q.x)
	var sheen := _g(ang + PI * 0.62, 0.5) * _g(q.y + 0.9, 0.38)
	# Um tufo recebe luz no dorso e projeta sombra na base do vizinho.
	var cluster := 0.5 + 0.5 * cos(lane * 2.5 + sin(lane * 0.73) + w * 0.9)
	sheen *= (0.45 + 0.55 * cluster) * (1.0 - 0.69 * root)
	c = c.darkened(0.16 * pow(1.0 - cluster, 2) + 0.084 * smoothstep(0.69, 1.0, w))
	sheen *= 0.78 + 0.22 * sin(t * 97.0 + float(int(f["hair_seed"]) % 100)) * sin(t * 41.0 + 1.3)
	var crown := _g(w - 0.59 - 0.12 * sin(t * 10.0), 0.19)
	var glint := clampf(0.4 + 0.43 * occlusion + 0.17 * sin(t * 71.0), 0.0, 1.0)
	c = c.lerp(_hl(hair, 0.52), clampf(sheen * gl * 0.57 + crown * (0.09 + gl * 0.75) * glint, 0.0, 0.56))
	if bool(f["tips"]):
		c = c.lerp(Color("#E2C98C"), smoothstep(0.35, 0.95, w) * 0.85)
	var gray := maxf(float(f.get("gray", 0.0)), float(_hs("wing", 0.0)))
	if gray > 0.05 and int(f["hair_i"]) not in FaceGen.DYED:
		# 1.53: o grisalho começa nas têmporas e nas costeletas (cinza por igual parecia peruca)
		c = c.lerp(Color("#CFCCC6"), clampf(gray * 0.55, 0.0, 0.5) * smoothstep(0.55, 0.92, absf(q.x)) * (1.0 - smoothstep(0.55, 0.85, -q.y)))
	var span := float(_hs("ribbon", 0.0))
	if span > 0.0:
		var pigment := Color(String(_hs("tone", "#DBBC86")))
		var strength := HairShape.ribbon_mask(q.x, w, span) * float(_hs("streak", 0.0))
		c = c.lerp(pigment.darkened(0.12 - 0.12 * occlusion), 0.79 * strength)
	# Recorte frio mais fraco no cabelo claro (no loiro volumoso metade do afro ficava cinza-branca)
	var rim_k := 1.0 - 0.7 * smoothstep(0.25, 0.6, hair.get_luminance())
	# 1.48: o recorte é uma faixa junto da cabeça; num black power ele pintava toda a lateral da
	# bola de cinza (a "nuvem" dos dois lados do rosto)
	rim_k *= 1.0 - smoothstep(1.18, 1.4, absf(q.x))
	c = _rim_add(c, q.x, 0.2 * rim_k * smoothstep(0.82, 1.12, absf(q.x)) * (1.0 - smoothstep(0.1, 0.9, q.y)))
	var dz := int(_hs("dz", 0))
	# Luz refletida nas curvas dos feixes. As pontas da coroa e a faixa
	# na raiz recebem menos luz do que o topo arqueado de cada mecha.
	var drift := w * (0.21 + 0.54 * sin(9.0 * t)) + grain * 0.26
	var hit := _g(w - 0.49 + 0.135 * sin(t * 12.5 + 0.71), 0.174)
	var shine := hit * (0.26 + 0.74 * pow(sin(drift), 2.0))
	c = c.darkened(0.15 * (1.0 - hit) * (1.0 - w)).lightened(shine * (0.082 + 0.057 * gl))
	# Luz do estúdio acompanha o volume arredondado do corte. A
	# reflexão na curva do fio varia com a inclinação da cabeça.
	var x := q.x + 0.53 * _turn
	var crown_lobe := _g2(x + 0.43, q.y + 0.92, 0.498, 0.242)
	var glancing := _g(w - 0.88 + 0.043 * sin(lane), 0.21)
	var exposure := smoothstep(0.067, 0.51, w) * (0.53 + 0.47 * cluster)
	var key_lobe := crown_lobe * (0.62 + 0.38 * glint) * (0.76 + 0.21 * gl)
	var back_lobe := glancing * smoothstep(0.07, 0.723, x) * (1.0 - smoothstep(-0.73, -0.16, q.y))
	c = c.darkened(0.21 * smoothstep(-0.14, 0.68, x) + 0.11 * (1.0 - exposure))
	# A luz cruza uma mecha de cada vez. O reflexo muda de altura
	# conforme a inclinação da raiz e a orientação da risca.
	var ink := 1.0 - smoothstep(0.18, 0.67, hair_luma)
	var roll := _g(w - 0.543 - 0.198 * sin(t * 9.3 + spiral), 0.172)
	var curve := (0.16 + 0.84 * cluster) * roll
	c = c.darkened(0.34 * (1.0 - cluster) * (1.0 - glancing) + 0.113 * root)
	# Mechas escuras continuam com pigmento mesmo no centro do reflexo.
	# O brilho de superfície aparece em fios isolados, acima desta camada.
	var moisture := 0.61 + 0.31 * float((_hs("growth", Vector4.ZERO) as Vector4).w)
	c = c.lerp(Color("#F8E5D4"), moisture * (exposure * key_lobe * (0.223 - 0.087 * hair_luma) + curve * (0.064 + 0.106 * ink) * (1.0 - back_lobe)))
	c = c.lerp(Color("#ADCAEC"), back_lobe * (0.06 + 0.166 * exposure))
	if _drawn_card:
		# Reflexo ao longo da mecha, quebrado pelo redemoinho do corte.
		var wave := sin(18.0 * t + float(f.whorl_angle) + 0.72 * sin(11.0 * t))
		var lobe := _g(w - 0.53 - 0.126 * wave, 0.094) * exposure * cluster
		var break_up := 0.53 + 0.47 * sin(87.0 * t + 8.0 * w + spiral)
		c = c.darkened(0.127 * (1.0 - cluster) + 0.126 * root)
		c = c.lerp(Color("#E9DCCD"), lobe * (0.041 + 0.23 * break_up) * (1.0 - 0.58 * hair_luma))
	var glaze := (0.41 + 0.36 * root) * (0.83 + 0.17 * sin(spiral + 53.0 * t))
	c = c.lerp(hair.darkened(0.23 + 0.26 * root), glaze * (0.86 if int(f.hair_i) in FaceGen.DYED else 0.65))
	if dz > 0:
		# Parte tingida: 1 = só o alto (laterais escuras), 2 = uma listra no meio da cabeça
		var hq := -q.y
		var k := smoothstep(0.4, 0.72, hq) if dz == 1 else (1.0 - smoothstep(0.13, 0.19, absf(q.x))) * smoothstep(0.3, 0.45, hq)
		if k > 0.0:
			var dcol := Color(String(_hs("dc", "#E4D6AE")))
			var dy := dcol.lerp(Color.BLACK, clampf((1.0 - lum) * 0.6, 0.0, 0.8)).lerp(dcol.lightened(0.35), clampf(sheen * 0.6, 0.0, 0.5))
			# raiz um pouco escura e fios descoloridos com textura (não um triângulo de papel)
			var streak := 0.91 + 0.09 * sin(q.x * 61.0 + q.y * 9.0) * sin(q.x * 23.0 - q.y * 17.0)
			var roots := 0.36 + 0.62 * smoothstep(0.02, 0.48 + occlusion * 0.18, w)
			c = c.lerp(Color(dy.r * streak, dy.g * streak, dy.b * streak), k * roots)
	return c


## Opacidade do cabelo da calota (degradê, linha do cabelo suave, coroa rala).
func _cap_alpha(p: Vector2, w: float) -> float:
	var f := _f
	var q := _uv(p)
	var h := -q.y
	var a: float = float(_hs("op", 1.0))
	if String(_hs("tx", "")) == "dots" and a < 0.95:
		# Máquina em cabelo preto: o pelo curto e grosso cobre mais o couro (no claro a mistura
		# com a pele dava cabeça castanha em quem tem cabelo preto)
		var density := 0.07 if _hs("stubble", false) else 0.3
		a = minf(0.95, a + density * (1.0 - clampf((_f["hair"] as Color).v * 2.0, 0.0, 1.0)))
	a *= _fade_k(q)
	var crown: float = f["crown"]
	if crown > 0.0:
		# De frente a coroa quase não aparece: só o alto da cabeça fica um pouco mais ralo (forte,
		# virava uma oval de couro cabeludo no meio do cabelo)
		a *= 1.0 - minf(0.45, crown * 0.5) * _g(q.x, 0.5) * smoothstep(0.7, 0.95, h) * smoothstep(0.05, 0.4, w)
	var sharp: bool = bool(f["lineup"]) or int(_hs("lu", 0)) == 1
	var scalp := String(_hs("tx", "")) in ["dots", "waves", "braid", "braid_zig"]
	if scalp:
		a *= 1.0 - 0.23 * smoothstep(0.48, 0.87, absf(q.x)) * (1.0 - smoothstep(0.0, 0.93, -q.y))
	# Linha do cabelo: o cabelo nasce ralo e vai enchendo (sem a "tarja" de borda dura na testa).
	# A faixa rala tem largura parecida em qualquer volume: num black power (calota grossa) 30% da
	# calota virava um véu translúcido enorme sobre a testa.
	var ramp := 0.184 * clampf(0.15 / (maxf(float(_hs("tp", 0.1)), float(_hs("sd", 0.0))) + 0.05), 0.36, 1.0)
	if not sharp and not scalp:
		var lane := q.x * 36.0 + 2.43 * sin(q.y * 6.7 + float(f.get("whorl_angle", 0.0)))
		ramp *= 1.05 + 0.25 * sin(lane) + 0.087 * cos(lane * 2.71)
	# 1.48: na têmpora o cabelo curto nasce mais ralo (a borda dura recortava a testa como máscara)
	var temple := smoothstep(0.62, 0.86, absf(q.x)) * smoothstep(-0.62, -0.3, q.y) * (1.0 - smoothstep(0.08, 0.2, float(_hs("sb", 0.0))))
	if scalp:
		# O pelo curto perde densidade na linha frontal e revela a pele
		# entre os grupos de folículos, mesmo com a navalha bem marcada.
		# Varie a implantação por pequenos grupos. A continuidade da
		# função mantém os folículos no mesmo lugar em cada escala.
		var root := sin(37.0 * q.x + 18.0 * q.y + float(int(f.hair_seed) % 53))
		a *= smoothstep(0.0, (0.204 if sharp else 0.303) + temple * 0.14 + root * 0.026, w)
	elif sharp:
		# Contorno de navalha: nítido na testa, mas com meio-tom (não um degrau de régua)
		a *= lerpf(lerpf(0.21, 0.0, temple), 1.0, smoothstep(0.0, lerpf(0.106, ramp * 1.8, temple), w))
		# 1.53: a borda da navalha nunca começa em meio-tom (sem MSAA, a aresta da malha serrilhava)
		a *= smoothstep(0.0, 0.012, w)
	else:
		# 1.53: passagem mais larga e que começa devagar (quem desenha a borda são os fios da linha
		# do cabelo, por cima); antes era uma tarja de borda dura na testa
		a *= pow(smoothstep(0.0, ramp * 1.9 * (1.0 + 1.2 * temple), w), 1.25)
	# Costeletas afinam até sumir. Em line-up/tranças/waves a ponta fica um pouco mais marcada.
	var sb: float = float(_hs("sb", 0.0))
	if absf(q.x) > 0.5:
		a *= 1.0 - 0.85 * smoothstep(sb - 0.16, sb + 0.02, q.y)
	return a


## Quanto do cabelo fica num ponto da calota depois do degradê (1 = cheio, perto de 0 = raspado).
func _fade_k(q: Vector2) -> float:
	# A máquina acompanha o arco da orelha e perde altura na têmpora.
	var temple := smoothstep(0.49, 0.94, absf(q.x))
	var h := -q.y + 0.075 * (1.0 - temple) - 0.037 * temple
	h += temple * 0.039 * sin(6.2 * absf(q.x) + q.y * 4.1)
	var a := 1.0
	match int(_hs("fd", 0)):
		1:
			a *= lerpf(0.21, 1.0, smoothstep(-0.045, 0.39, h))
		2:
			a *= lerpf(0.072, 1.0, smoothstep(0.24, 0.75, h))
		3:
			a *= lerpf(float(_hs("sa", 0.16)), 1.0, smoothstep(0.44, 0.77, h))
		4: # burst: raspado em volta da orelha, cheio no alto e na nuca
			a *= lerpf(0.1, 1.0, maxf(smoothstep(0.3, 0.55, h), 1.0 - smoothstep(0.55, 0.8, absf(q.x))))
		5: # navalhado: pele lisa nas laterais e transição curta
			a *= lerpf(0.02, 1.0, smoothstep(0.41, 0.69, h))
	if int(_hs("sp", 0)) == 4:
		# A crista cresce no centro do crânio. Fora dela o raspado deve
		# desaparecer na pele antes de alcançar o contorno do crânio.
		var half_width := 0.34 if _hs("tx", "") in ["coil", "curl"] else 0.216
		var width := half_width + 0.027 * sin(q.y * 13.0 + 0.24)
		var clip := float(_hs("sa", 0.14)) * (1.0 - smoothstep(0.9, 1.0, q.length()))
		a *= lerpf(clip, 1.0, 1.0 - smoothstep(width - 0.04, width + 0.13, absf(q.x)))
	return a


## Degradê de verdade (1.53): onde a máquina deixou o pelo curto aparecem os pelinhos saindo do couro,
## em vez de um véu translúcido da cor do cabelo sobre a pele (que lia como tinta cinza).
func _fade_follicles(cap: Array, hair: Color) -> void:
	if _s < DETAIL_MIN:
		return
	var pts: PackedVector2Array = cap[1]
	var cols := PackedColorArray()
	cols.resize(pts.size())
	var cover: PackedColorArray = cap[2]
	var dots := hair.darkened(0.25).lerp(_shadow_col, 0.15)
	var any := false
	for i in pts.size():
		var q := _uv(pts[i])
		var fk := _fade_k(q)
		# Mais visível no meio do degradê; na pele lisa (navalha) quase nada
		var k := smoothstep(0.04, 0.35, fk) * (1.0 - smoothstep(0.7, 0.98, fk))
		# A máquina acompanha a implantação do cabelo. A malha também
		# inclui os vértices transparentes sobre a testa e a têmpora.
		k *= smoothstep(0.0, 0.42, cover[i].a)
		cols[i] = Color(dots, k * 0.64)
		any = any or k > 0.02
	if not any:
		return
	var m := [cap[0], pts, cols]
	# (3.82: pelo mais miúdo e mais junto; no tamanho antigo o degradê parecia respingo de tinta)
	var uv := _planar_uvs(pts, "hair_buzz", DETAIL_DENS * 3.1, _detail_off(13))
	_detail(m, uv, "hair_buzz", 0.75)
	_detail(m, _planar_uvs(pts, "hair_buzz", DETAIL_DENS * 4.0, _detail_off(14)), "hair_buzz", 0.75)


## Brilho fio a fio (1.53): os pedaços de fio que pegam a luz do refletor, mais densos na faixa de
## brilho do alto da cabeça. No cabelo preto é o que mostra a textura (a textura em dobro não clareia
## o preto, e a calota virava uma massa chapada).
func _hair_sheen(cap: Array, tex: String, hair: Color, layers: int) -> void:
	if _s < DETAIL_MIN or tex in ["braid", "braid_zig", "locs"]:
		return
	var coil := tex in ["coil", "curl", "dots", "waves"]
	var name := "hair_sheen_coil" if coil else "hair_sheen"
	var dark := 1.0 - clampf(hair.get_luminance() * 3.0, 0.0, 1.0)
	var sc := _hl(hair, 0.3).lerp(Color(0.42, 0.4, 0.4), 0.3 * dark)
	# Grisalho: fios brancos soltos no meio dos escuros (sal e pimenta)
	var gray := float(_f.get("gray", 0.0)) if int(_f["hair_i"]) not in FaceGen.DYED else 0.0
	sc = sc.lerp(Color(0.88, 0.87, 0.85), clampf(gray * 1.4, 0.0, 0.85))
	var pts: PackedVector2Array = cap[1]
	var src: PackedColorArray = cap[2]
	var cols := PackedColorArray()
	cols.resize(pts.size())
	var gl := float([0.5, 0.36, 0.2, 0.1][int(_f["texture"])]) + float(_hs("gl", 0.0))
	for i in pts.size():
		var q := _uv(pts[i])
		var ang := atan2(q.y, q.x)
		var band := _g(ang + PI * 0.62, 0.55) * _g(q.y + 0.9, 0.42)
		var k := (0.2 + 0.8 * band) * (0.5 + 0.7 * gl) * (0.4 + 0.35 * dark) + gray * 0.9
		cols[i] = Color(sc, src[i].a * clampf(k, 0.0, 1.0))
	var m := [cap[0], pts, cols]
	if coil:
		_detail(m, _planar_uvs(pts, name, DETAIL_DENS * 1.2, _detail_off(15)), name, 0.9)
	else:
		_detail(m, _strip_uvs(_cap_in, _cap_out, layers, name, 16), name, 0.9)


## Monta a calota: linha de fora (silhueta) e de dentro (linha do cabelo), da esquerda para a direita.
func _build_cap() -> void:
	var f := _f
	var vol: float = f["vol"] * float(f.get("hair_volume", 1.0))
	var crown_flow := float(f.get("crown_flow", 0.0))
	var texture_kind := String(_hs("tx", ["str", "wavy", "curl", "coil"][int(f.texture)]))
	var bound := int(_hs("bn", 0)) > 0 or String(_hs("bk", "")) in ["pony", "bun", "bun_low", "braids"]
	var thin: bool = texture_kind in ["dots", "braid", "braid_zig", "waves"] or int(_hs("bn", 0)) > 0
	var clipped := int(_hs("fd", 0)) >= 2
	var bounce := float({"str": 0.06, "wavy": 0.091, "curl": 0.112, "coil": 0.093, "locs": 0.054}.get(texture_kind, 0.0))
	var growth: Vector4 = _hs("growth", Vector4.ZERO)
	var slack_k := float(_hs("slack",0.0))
	var tp: float = (float(_hs("tp", 0.08)) + (0.0 if thin else 0.07)) * (0.85 + vol * 0.3)
	var sd: float = (float(_hs("sd", 0.04)) + (0.0 if thin or clipped else 0.035)) * (0.85 + vol * 0.3)
	# A altura livre depende do tipo de fio e da tração de um preso.
	# A máquina abaixa só o contorno da orelha, preservando o topo.
	if not thin:
		var slack := (0.48 + vol * 0.74) * (0.34 if bound else 1.0)
		tp += 0.72 * bounce * (1.0 - smoothstep(0.18, 0.355, tp)) * slack
		sd += bounce * slack * (0.067 if clipped else 0.31)
		# Um corte com o mesmo número de máquina muda de silhueta
		# conforme os fios assentam, se projetam ou se enrolam no topo.
		tp *= 1.0 + slack_k * (0.24 * growth.y + 0.087 * growth.z)
		sd *= 1.0 + slack_k * (0.19 * growth.y + 0.084 * absf(growth.x))
	var sb: float = float(_hs("sb", 0.0))
	var sp: int = int(_hs("sp", 0))
	var cw: float = f["cheek_w"]
	var fore: float = f["forehead"]
	var seed := float(int(f["hair_seed"]) % 1000)
	var n := clampi(int(51 * _det), 18, 66)
	var round_top := sp == 3 and float(_hs("tp", 0.08)) >= 0.28
	var whorl := float(f.get("whorl_angle", 0.0))
	var soft_cut := not thin and sp == 0
	var part := 0.5 + float(f["part_side"]) * float(_hs("part_at", 0.17))
	var locks := int(_hs("locks", 0))
	var fringe_kind := String(_hs("fr", ""))
	var split := int(_hs("fl", 0)) in [1, 3] or fringe_kind in ["part", "shaved_part"]
	var crest := 0.5 - float(f["part_side"]) * 0.084 + 0.059 * sin(whorl)
	crest += growth.x * 0.072 * slack_k
	if locks != 0:
		crest = 0.5 + 0.071 * signf(locks)
	var outer := PackedVector2Array()
	var d0 := asin(clampf(sb, 0.0, 0.9))
	for i in n:
		var a := PI - d0 + (PI + 2.0 * d0) * float(i) / (n - 1)
		var up := maxf(0.0, -sin(a))
		# O volume de cima cobre toda a coroa (não só o ponto mais alto, que vira um "cone")
		var ext := lerpf(sd, tp, smoothstep(0.05, 0.8, up)) * float(f.get("hair_volume", 1.0))
		# O redemoinho desloca discretamente o ponto de maior volume,
		# mas não empurra para fora a linha aparada na têmpora.
		ext *= 1.0 + crown_flow * cos(a) * up * 3.2
		if soft_cut:
			# O alto do corte se eleva do lado em que os fios se acumulam.
			# A abertura da risca reduz o volume somente perto da raiz.
			var across := i / float(n - 1)
			var lift := _g(across - crest, 0.103) - 0.45 * _g(across - 1.0 + crest, 0.092)
			var rise := 0.437 * lift + 0.076 * sin(a * 10.0 + whorl) + 0.042 * sin(a * 19.0 - whorl)
			rise += growth.x * cos(a) * 0.42 + growth.z * 0.105 * cos(a * 27.5 - whorl)
			if split:
				rise += 0.18 * _g(absf(across - part) - 0.08, 0.062) - 0.25 * _g(across - part, 0.035)
			ext *= 1.0 + rise * smoothstep(0.33, 0.82, up) * (0.52 if bound else 1.0)
			# Arredonda o volume da franja à altura disponível sem
			# achatar o cocuruto contra o limite do enquadramento.
			if ext > 0.277 and float(_hs("tp", 0.08)) <= 0.21:
				ext = 0.277 + (ext - 0.277) * 0.28
		if sp == 4:
			var taper := 1.0 - smoothstep(0.19, 0.49, absf(cos(a)))
			var peak := maxf(tp, 0.18) if _hs("tx", "") in ["coil", "curl"] else tp
			ext = lerpf(0.006, peak * (0.98 + 0.067 * sin(a * 18.0 + seed)), taper)
		if sp == 3:
			ext += 0.038 * sin(a * 11.0 + seed) + 0.027 * sin(a * 17.0 + seed * 1.7)
			ext += 0.014 * sin(a * 36.0 - seed) * smoothstep(0.39, 0.82, up)
		var q: Vector2
		if round_top and sin(a) < 0.0:
			# Black power e cacheado volumoso: domo redondo (a superelipse do crânio crescida virava
			# um balde de lados retos)
			q = Vector2(cos(a) * (cw * 1.035 + lerpf(sd, tp, up) * 0.9), sin(a) * (1.03 + ext))
		elif sin(a) < 0.0:
			# Alto da cabeça: mesma superelipse do crânio, crescida pelo volume do cabelo
			q = _skull_pt(a, 0.035 + ext * 0.9, 0.01 + ext)
		else:
			q = Vector2(cos(a) * (cw * 1.035 + ext * 0.9), sin(a) * (1.03 + ext))
		if sp == 1:
			if sin(a) < 0.0:
				q.y = -pow(up, 0.22) * (1.03 + tp)
			q.x = cos(a) * (lerpf(cw, fore, up) * 1.035 + 0.04)
		outer.append(q)
	if soft_cut or sp == 3:
		# Suaviza quinas da malha antes de soltar cachos e pontas.
		# Extremidades livres nas costeletas. Só a vizinhança
		# da mesma mecha participa da curva de cada ponta.
		var smooth := outer.duplicate()
		for i in range(1, outer.size() - 1):
			smooth[i] = outer[i] * 0.55 + (outer[i - 1] + outer[i + 1]) * 0.225
		outer = smooth
	# Linha do cabelo
	var rec := minf(float(f["recession"]), 0.51 if thin else 0.71)
	var temple := float(_hs("temple", 0.0))
	var bias := float(f.get("temple_bias", 0.0))
	var hl: float = float(f["hairline"]) + float(_hs("hl", 0.0))
	var fringe := float(_hs("hl", 0.0)) > 0.1 or String(_hs("fr", "")) in ["fringe", "crop"]
	var inner_raw := PackedVector2Array()
	# 1.48: no cabelo curto a têmpora recua e a costeleta fica fina, rente à orelha (antes a calota
	# descia como a aba de um capacete até a altura dos olhos). Cabelo comprido mantém o desenho.
	var short_k := 1.0 - smoothstep(0.08, 0.2, sb)
	var lined := bool(f["lineup"]) or int(_hs("lu", 0)) == 1
	var tx_side := lerpf(0.89, 0.935, short_k)
	var ty_side := lerpf(-0.12, -0.2, short_k)
	var tcorner := Vector2(lerpf(0.8, 0.83, short_k), hl * 0.62 - rec * 0.25 - (0.05 if lined else 0.0) * short_k)
	inner_raw.append(Vector2(-cw * lerpf(0.96, 0.985, short_k), sb))
	inner_raw.append(Vector2(-cw * tx_side, ty_side))
	inner_raw.append(Vector2(-tcorner.x, tcorner.y))
	# O pico e as duas entradas têm larguras independentes. Mesmo uma
	# linha aparada ainda acompanha os planos da testa em cada lado.
	var part_x := (part - 0.5) * 2.35
	var widow_x := 0.119 * growth.x
	var relief := (0.43 + 0.67 * growth.w) * (0.32 if lined else 1.0)
	for i in 25:
		var t := float(i) / 24.0
		var u := lerpf(-0.66, 0.66, t)
		var y := hl - 0.018 * sin(PI * t)
		var forehead := _g(u - widow_x, 0.234 + 0.119 * growth.z)
		var entry := _g(absf(u) - (0.509 + 0.049 * signf(u) * growth.y), 0.156)
		y += relief * (0.042 * forehead - 0.048 * entry + 0.063 * u * growth.x)
		y += relief * (0.014 * sin(t * 16.8 + whorl) + 0.007 * sin(t * 49.7 + seed))
		if split and not thin:
			y -= 0.042 * _g(u - part_x, 0.089)
		if fringe:
			y += 0.012 * sin(whorl + t * 22.0) + 0.014 * cos(whorl + t * 13.0)
		if not fringe:
			y -= rec * 0.12 + rec * 0.3 * smoothstep(0.15, 0.66, absf(u))
			if bool(f["widow"]):
				y += 0.052 * _g(u - widow_x, 0.103)
			if not bool(f["lineup"]) and int(_hs("lu", 0)) != 1:
				y += 0.012 * sin(t * 23.0 + seed) + 0.008 * sin(t * 41.0 + seed * 0.7)
		if int(_hs("fl", 0)) == 3 and int(_hs("bn", 0)) == 0:
			# Repartido ao meio: o cabelo cai para os lados e deixa um "V" de testa no centro
			y = hl + 0.2 - 0.1 * absf(u) / 0.66 - 0.2 * _g(u, 0.16) + 0.08 * smoothstep(0.3, 0.66, absf(u))
		# A linha recua gradualmente nas têmporas. O mesmo cabelo acompanha
		# a curvatura do crânio até quando as entradas são bem acentuadas.
		if not fringe:
			y -= 0.021 * smoothstep(0.34, 0.7, absf(u))
			y += (0.008 if lined else 0.013) * sin(12.0 * u + seed) * smoothstep(0.18, 0.49, absf(u))
		var flank := smoothstep(0.12, 0.63, absf(u))
		y -= flank * (temple + signf(u) * bias * (0.58 if lined else 1.0))
		if temple > 0.0:
			y += 0.28 * temple * _g(u, 0.15)
		var limit := -pow(maxf(0.0, 1.0 - pow(absf(u) / _skull_rx(0.85), SKULL_N)), 1.0 / SKULL_N)
		y = maxf(y, limit + 0.087)
		inner_raw.append(Vector2(u, y + float(_hs("peak", 0.0)) * (1.0 - smoothstep(0.0, 0.55, absf(u)))))
	inner_raw.append(Vector2(tcorner.x, tcorner.y))
	inner_raw.append(Vector2(cw * tx_side, ty_side))
	inner_raw.append(Vector2(cw * lerpf(0.96, 0.985, short_k), sb))
	var inner := _resample(inner_raw, n)
	_cap_in = PackedVector2Array()
	_cap_out = PackedVector2Array()
	for i in n:
		# As pontas da calota (costeletas) afinam até quase nada: sem o "bloco" reto ao lado dos olhos
		var e := minf(float(i), float(n - 1 - i)) / float(n - 1)
		var o := inner[i].lerp(outer[i], lerpf(0.5, 1.0, smoothstep(0.0, 0.3, e)) if round_top else lerpf(0.12, 1.0, smoothstep(0.0, 0.2, e)))
		_cap_in.append(_px(inner[i].x, inner[i].y))
		_cap_out.append(_px(o.x, o.y))


static func _resample(pts: PackedVector2Array, n: int) -> PackedVector2Array:
	var lens := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		lens.append(lens[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total := lens[lens.size() - 1]
	var out := PackedVector2Array()
	var j := 0
	for k in n:
		var target := total * float(k) / (n - 1)
		while j < pts.size() - 2 and lens[j + 1] < target:
			j += 1
		var seg := maxf(lens[j + 1] - lens[j], 1e-6)
		out.append(pts[j].lerp(pts[j + 1], clampf((target - lens[j]) / seg, 0.0, 1.0)))
	return out


## Suaviza um polígono fechado cortando os cantos (Chaikin).
static func _chaikin(pts: PackedVector2Array, iters: int) -> PackedVector2Array:
	var cur := pts
	for it in iters:
		var nxt := PackedVector2Array()
		var n := cur.size()
		for i in n:
			var a := cur[i]
			var b := cur[(i + 1) % n]
			nxt.append(a.lerp(b, 0.25))
			nxt.append(a.lerp(b, 0.75))
		cur = nxt
	return cur


func _cap_pt(t: float, w: float) -> Vector2:
	var n := _cap_in.size()
	var x := clampf(t, 0.0, 1.0) * (n - 1)
	var i := mini(int(x), n - 2)
	var lt := x - i
	var a := _cap_in[i].lerp(_cap_in[i + 1], lt)
	var b := _cap_out[i].lerp(_cap_out[i + 1], lt)
	return a.lerp(b, w)


## O material acompanha a testa e as têmporas. A mesma cor salva serve para
## cabelo preto, grisalho, descolorido e tingido; os reflexos retêm luz ambiente.
func _fiber_surface(m: Array, tile: int, dye: Color, strength: float, beard_area := false) -> void:
	var uv := PackedVector2Array()
	var cols := PackedColorArray()
	var base := dye.lightened(0.035 + 0.025 * dye.get_luminance())
	var seed_key := int(_f.beard_seed) if beard_area else int(_f.hair_seed)
	var offset := fposmod(float(seed_key % 991) / 991.0, 1.0) * 0.15
	var part := float(_f.part_side) * float(_hs("part_at", 0.18))
	var flow := int(_hs("fl", 0))
	for i in (m[1] as PackedVector2Array).size():
		var q := _uv(m[1][i])
		# Coordenada constante ao longo do fio: a trama acompanha a
		# risca, a curva da bochecha e a abertura do bigode no filtro.
		var across := q.x
		if beard_area:
			var lip := _g2(q.x, q.y - (_M + _N) * 0.5, _MW * 1.38, 0.12)
			across *= 1.0 + 0.35 * (minf(1.02, q.y) - 0.55)
			across += 1.33 * lip * tanh(q.x * 7.8) * (_M - q.y)
			across += 0.024 * sin(q.y * 10.7 + q.x * 6.4 + offset * 31.0)
		elif tile <= 1:
			var depth := clampf(-q.y - 0.343, 0.0, 0.98)
			var split := tanh((q.x - part * 2.1) * 4.31) if flow == 1 else q.x
			across -= depth * (0.39 * split + float(_f.get("crown_flow", 0.0)))
			across += sin(depth * 5.33 + q.x * 6.2) * (0.058 if tile == 1 else 0.021)
		var s := clampf(0.48 + across * 0.391, 0.01, 0.99)
		var t := clampf(((q.y - 0.12) * 0.73 if beard_area else (q.y + 1.62) * 0.48) + offset + 0.05 * q.x * q.x, 0.01, 0.99)
		uv.append(Vector2((float(tile % 3) + s) / 3.0, (float(tile / 3) + t) * 0.5))
		var key := 1.18 - 0.34 * smoothstep(-0.45, 1.0, q.x)
		var col: Color = m[2][i]
		# A trama segue a cor local. O cabelo clareado nas pontas preserva
		# a raiz e o reflexo, inclusive por baixo das mechas soltas.
		var local := base.lerp(col, 0.62 if beard_area else 0.82)
		cols.append(Color(local.r * key, local.g * key, local.b * key, col.a * strength))
	_r_tex_tri(m[0], m[1], cols, uv, FIBERS)


func _front_hair(rng: RandomNumberGenerator, hair: Color) -> void:
	var f := _f
	_build_cap()
	var gloss: float = float(_hs("gl", 0.0))
	_hair_shadow()
	var cap_layers := _rings(11 if int(_hs("fd", 0)) > 0 else 10)
	var cap := _strip(_cap_in, _cap_out, cap_layers, func(p: Vector2, t: float, w: float) -> Color:
		var c := _hair_col(p, w, t, gloss)
		return Color(c, _cap_alpha(p, w)))
	var tex := String(_hs("tx", ["str", "wavy", "curl", "coil"][int(f["texture"])]))
	if _s >= DETAIL_MIN:
		var tname := String({"str": "hair_str", "wavy": "hair_wavy", "curl": "hair_curl", "dots": "hair_buzz"}.get(tex, "hair_coil"))
		var strength := float({"braid": 0.5, "braid_zig": 0.5, "waves": 0.6, "locs": 0.6}.get(tex, 1.0))
		_detail(cap, _strip_uvs(_cap_in, _cap_out, cap_layers, tname, 1), tname, strength * 0.42)
	var fiber_tile: int = {"str": 0, "wavy": 1, "waves": 1, "curl": 2, "coil": 3, "braid": 4, "braid_zig": 4, "locs": 4, "dots": 5}.get(tex, 2)
	_fiber_surface(cap, fiber_tile, hair, 0.48 if fiber_tile <= 1 else 0.34)
	_fade_follicles(cap, hair)
	_hair_sheen(cap, tex, hair, cap_layers)
	var nc := _cap_out.size()
	_aa_edge(_cap_out, func(p: Vector2) -> Color:
		var i := 0
		var best := INF
		for k in nc:
			var d := _cap_out[k].distance_squared_to(p)
			if d < best:
				best = d
				i = k
		var t := float(i) / maxf(1.0, nc - 1.0)
		return Color(_hair_col(p, 1.0, t, gloss), _cap_alpha(p, 1.0)))
	if tex in ["str", "wavy", "curl", "coil"]:
		if tex in ["curl", "coil"]:
			if int(_hs("sp", 0)) != 4:
				_curl_bundles(tex == "coil")
		else:
			_hair_clumps(tex, hair)
		# Os fios finos de superfície quebram as cristas de luz das
		# mechas largas. A implantação segue a mesma curva da raiz.
		_follicle_groom(rng, tex, hair)
	else:
		_cap_texture(rng, tex, hair)
	var wr := RandomNumberGenerator.new()
	wr.seed = int(f["texture_seed"]) + 31 # gerador próprio: não mexe nos sorteios das outras peças
	_hairline_wisps(wr, tex, hair)
	_front_piece(rng, String(_hs("fr", "")), hair, gloss)
	_front_piece(rng, String(_hs("fr2", "")), hair, gloss)
	_barber_finish(hair, tex)
	_crown_fibers(cap, cap_layers, tex)
	_surface_hair(hair, tex)
	_crown_breaks(hair, tex)
	_temple_curls(hair)
	# Silhueta espetada / crista
	match int(_hs("sp", 0)):
		5 when tex in ["coil", "curl"]:
			# 1.53: crespo e cacheado bagunçado: a silhueta se desfaz em fios frisados, não em espinhos
			_cap_fuzz(0.05)
		5:
			# Bagunçado: muitas mechas pequenas quebrando a silhueta (poucas e grandes viram chifres)
			for i in 26:
				var t := 0.1 + 0.8 * i / 25.0 + rng.randf_range(-0.012, 0.012)
				var base := _cap_pt(t, 0.8)
				var tip := _cap_pt(t + rng.randf_range(-0.03, 0.03), 1.0)
				tip += (tip - _hc).normalized().rotated(rng.randf_range(-0.45, 0.45)) * _fw * rng.randf_range(0.03, 0.085)
				# (1.53: no tom do miolo, sem o recorte frio da borda: na cor da silhueta viravam
				# espinhos cinza em volta da cabeça)
				var tc := _hair_col(base, 0.7, t, 0.1).darkened(0.08)
				_tuft(base, tip, _fw * rng.randf_range(0.03, 0.05), rng.randf_range(-0.3, 0.3), tc, true)
		2:
			# Espetado: pontas curtas no alto, puxadas para cima (não raios saindo da cabeça toda)
			for row in 2:
				var cnt := 15 - row * 4
				for i in cnt:
					var t := 0.2 + 0.6 * (float(i) + 0.5 * row) / float(cnt)
					var base := _cap_pt(t, 0.72 - row * 0.12)
					var edge := _cap_pt(t, 1.0)
					var outd := (edge - _hc).normalized().lerp(Vector2(0, -1), 0.45).normalized()
					var tip := edge + outd.rotated(rng.randf_range(-0.25, 0.25)) * _fw * rng.randf_range(0.05, 0.11) * (1.0 - row * 0.4)
					var tc := _hair_col(edge, 0.9, t, 0.1).lightened(0.04 * row)
					_tuft(base, tip, _fw * rng.randf_range(0.06, 0.08), rng.randf_range(-0.25, 0.25), tc)
		4 when tex in ["coil", "curl"]:
			# A própria calota dá o volume do moicano cacheado. A franja e
			# as espiras ficam visíveis, inclusive na vista de três quartos.
			_curl_bundles(tex == "coil")
		4:
			var hl0: float = float(f["hairline"])
			var faux := int(_hs("fd", 0)) != 3 and int(_hs("mk", 0)) == 0
			var h := (0.16 + float(f["vol"]) * 0.12) * (0.55 if faux else 1.0) * float(_hs("hh", 1.0))
			var cw := 1.7 if faux else 1.0
			var shape := [Vector2(-0.2 * cw, hl0 + 0.02), Vector2(-0.25 * cw, -0.75), Vector2(-0.22 * cw, -1.05 - h * 0.6), Vector2(-0.1, -1.05 - h), Vector2(0.1, -1.05 - h), Vector2(0.22 * cw, -1.05 - h * 0.6), Vector2(0.25 * cw, -0.75), Vector2(0.2 * cw, hl0 + 0.02)]
			if faux:
				# Faux hawk: volume arredondado que sobe até uma ponta no meio
				shape = [Vector2(-0.34, hl0 + 0.02), Vector2(-0.42, -0.75), Vector2(-0.36, -1.0 - h * 0.5), Vector2(-0.18, -1.04 - h * 0.95),
					Vector2(0.02, -1.05 - h * 1.35), Vector2(0.2, -1.04 - h * 0.9), Vector2(0.36, -1.0 - h * 0.45), Vector2(0.42, -0.75), Vector2(0.34, hl0 + 0.02)]
			# Contorno arredondado (cantos suavizados) e sombreado como volume, não um tijolo chapado
			var rough := PackedVector2Array()
			for q: Vector2 in shape:
				rough.append(q)
			rough = _chaikin(rough, 3)
			var crest := PackedVector2Array()
			for q in rough:
				crest.append(_cl(_px(q.x, q.y)))
			var ccen := _px(0.0, -0.95 - h * 0.35)
			_radial(ccen, crest, _rings(5), func(p: Vector2, t: float, _i: int) -> Color:
				var q := _uv(p)
				var up := clampf(-(q.y + 0.6) / (0.5 + h), 0.0, 1.0)
				var c := _hair_col(p, 0.35 + 0.6 * up, float(_i) / 40.0, 0.2).darkened(0.1 * smoothstep(0.0, 0.3, q.x))
				return Color(c, 1.0 - smoothstep(0.85, 1.0, t) * 0.35 * float(q.y > hl0 - 0.1)))
			if faux:
				for i in 7:
					var ux := lerpf(-0.3, 0.3, i / 6.0)
					var base := _px(ux, -1.0 - h * 0.6)
					var tip := _px(ux * 0.8 + 0.02, -1.05 - h * (1.35 - absf(ux) * 1.3) - 0.03)
					var tc := _hair_col(tip, 0.95, float(i) / 6.0, 0.15)
					_tuft(base, tip, _fw * 0.07, rng.randf_range(-0.2, 0.2), tc)
			if String(_hs("ck", "")) == "spikes":
				# Crista espetada: pontas finas saindo do alto do moicano
				for i in 9:
					var ux := lerpf(-0.13, 0.13, i / 8.0)
					var vy := -1.05 - h * (0.95 - absf(ux) * 1.5)
					var base := _px(ux * 0.9, vy + 0.12)
					var tip := _px(ux * 1.6 + rng.randf_range(-0.03, 0.03), vy - rng.randf_range(0.12, 0.2))
					_tuft(base, tip, _fw * 0.06, rng.randf_range(-0.2, 0.2), _hair_col(tip, 0.95, float(i) / 8.0, 0.2))
			elif String(_hs("ck", "")) == "locs":
				for i in 7:
					var ux := lerpf(-0.14, 0.14, i / 6.0)
					var pts := PackedVector2Array()
					for j in 6:
						var q := float(j) / 5.0
						pts.append(_cl(_px(ux * (1.0 + q * 0.6) + 0.05 * sin(q * 3.0 + i), lerpf(hl0 + 0.02, -1.05 - h * 0.9, pow(q, 0.8)))))
					var lc := hair.darkened(rng.randf_range(0.1, 0.3))
					_r_polyline(pts, lc, _fw * 0.075, true)
					_r_polyline(pts, Color(_hl(hair, 0.2), 0.35), _fw * 0.022, true)
					_r_circle(pts[5], _fw * 0.037, lc)
			else:
				_strands_in_poly(rng, crest, hair, Vector2(0, -1), 24)
	if bool(f["balding"]) or float(f["recession"]) > 0.5:
		_scalp_shine()


## Pequenos feixes na contraluz e na linha frontal. A tinta das
## pontas vem da própria mecha, assim uma faixa tingida continua
## visível sob a luz lateral. As tranças têm as próprias direções.
func _crown_fibers(cap: Array, layers: int, tex: String) -> void:
	if _s < 80.0 or _cap_in.size() < 3:
		return
	# O recorte da coroa vem de trás, depois de pentear. Usar a
	# mesma malha impede que o brilho vaze pela risca ou pelo degradê.
	var colors := PackedColorArray()
	var pts: PackedVector2Array = cap[1]
	var cover: PackedColorArray = cap[2]
	var width_count := _cap_in.size()
	var short_k := 0.46 if tex in ["dots", "waves", "braid", "braid_zig"] else 0.84
	var seed_phase := float(int(_f.hair_seed) % 271)
	var lit := Color("#FFDCB3")
	# As mechas próximas da raiz bloqueiam a luz da testa. Variar a
	# profundidade por mecha preserva a risca e as laterais raspadas.
	var undercoat := (_f.hair as Color).darkened(0.62).lerp(_shadow_col, 0.22)
	var cool := Color("#B0D2FD")
	colors.resize(pts.size())
	for j in pts.size():
		var q := _uv(pts[j])
		var across := float(j % width_count) / (width_count - 1)
		var depth := float(j / width_count) / layers
		var lane := across * 58.0 + 1.7 * sin(depth * 3.8) + seed_phase
		if _drawn_card:
			# Separação irregular das mechas desde a raiz até a ponta.
			lane += depth * 2.62 * sin(across * 24.0 + seed_phase)
		var edge := smoothstep(0.34, 0.998, depth)
		var spec := _g(depth - 0.55 - 0.118 * sin(lane * 0.37), 0.137)
		var coat := _g2(q.x + 0.394 + _turn, q.y + 0.859, 0.49, 0.307)
		var band := 0.64 + 0.208 * cos(lane) + 0.151 * sin(3.48 * lane)
		var back := smoothstep(0.147, 0.804, q.x + 0.337 * _turn) * edge * (1.0 - smoothstep(-0.608, -0.089, q.y))
		var key := coat * (0.053 + 0.224 * spec) + 0.094 * edge * edge * (1.0 - smoothstep(-0.73, -0.32, q.y))
		var t := smoothstep(-0.11, 0.667, q.x)
		var roots := 1.0 - smoothstep(0.041, 0.45 + 0.12 * cos(lane), depth)
		var shadow := (0.166 + 0.34 * t) * roots * (1.0 - 0.45 * band)
		var shine := band * (key * 0.97 + back * 0.483)
		if _drawn_card:
			shine *= 0.82 + 0.22 * cos(lane * 0.54)
			shadow += 0.052 * roots * (1.0 - band)
		var tone := undercoat.lerp(lit.lerp(cool, t), shine / maxf(0.001, shine + shadow))
		colors[j] = Color(tone, cover[j].a * short_k * (shine + shadow))
	_r_tri(cap[0], pts, colors)
	if _s < 144.0 or tex in ["braid", "braid_zig", "locs"] or int(_hs("bn", 0)) > 0:
		return
	var cropped := tex in ["dots", "waves"]
	var curl := 1.0 if tex in ["coil", "curl"] else (0.47 if tex == "wavy" else 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_f.hair_seed) ^ 0x4932b
	var flow := int(_hs("fl", 0))
	var part := 0.5 + float(_f.part_side) * float(_hs("part_at", 0.18))
	var whorl := float(_f.get("whorl_angle", 0.0))
	var count := 56
	for i in count:
		var lane := lerpf(0.093, 0.907, (i + rng.randf()) / count)
		var phase := lane * 15.7 + whorl
		var k := 0.34 + 0.108 * sin(phase)
		var sweep := clampf(_comb_flow(lane, flow, part), -0.07, 0.07)
		var bend := 0.006 * sin(phase * 2.3) + 0.011 * curl
		var cold := smoothstep(0.538, 0.883, lane)
		var width := maxf(0.277, _fw * rng.randf_range(0.0041, 0.0089))
		var start := rng.randf_range(0.18, 0.543) if i % 3 else rng.randf_range(-0.031, 0.046)
		var end := minf(1.046, start + rng.randf_range(0.423, 0.877))
		if cropped:
			start *= 0.71
			end *= 0.63
		var shift := 0.011 * sin(phase) if cropped else sweep
		var strand_scale := 0.128 if cropped else (0.54 - 0.38 * curl)
		if _cap_alpha(_cap_pt(lane, k), k) < 0.24:
			continue
		var local := _hair_col(_cap_pt(lane, k), k, lane, 0.1)
		var tint := local.lerp(Color("#ADCDEF") if cold > 0.13 else Color("#FAD5AA"), 0.43 + 0.147 * cold)
		var weight := 0.29 + 0.52 * cold + 0.281 * _g(lane - 0.34, 0.21)
		# Um fio fica na sombra do vizinho. As duas trajetórias se
		# tocam perto da raiz, depois se separam perto da ponta.
		for j in 2:
			var strand := PackedVector2Array()
			var cols := PackedColorArray()
			for m in 8:
				var t := m / 7.0
				var w := lerpf(start, end, t)
				var a := lane + shift * sin(PI * w * 0.67) + bend * t * sin(phase + t * (3.6 + curl * 7.1))
				a += 0.0037 * (j - 0.5) * (1.0 + 1.5 * t)
				var point := _cap_pt(a, w)
				var alpha := _cap_alpha(point, maxf(w, 0.081)) * maxf(0.0, sin(PI * t))
				var spec := _g(w - (0.425 + 0.35 * cold + 0.134 * sin(phase)), 0.19)
				var dye := local.darkened(0.367) if j == 0 else tint
				strand.append(_cl(point))
				var opacity := alpha * strand_scale * (0.383 if j == 0 else weight * (0.154 + 0.761 * spec))
				cols.append(Color(dye, opacity))
			_r_polyline_colors(strand, cols, width * (0.761 if j == 1 else 1.14), true)


## Uma fita esfumada, mais larga que a linha central do fio. O tom das
## bordas acompanha o centro e cai em opacidade, mesmo em miniaturas.
func _lock_strip(batch: Array, path: PackedVector2Array, shades: PackedColorArray, radius: float) -> void:
	var vertices: PackedVector2Array = batch[1]
	var colors: PackedColorArray = batch[2]
	var indices: PackedInt32Array = batch[0]
	for i in path.size():
		var p := path[i]
		var tangent := path[mini(path.size()-1,i+1)] - path[maxi(0,i-1)]
		var half := tangent.normalized().orthogonal() * radius
		var k := vertices.size()
		vertices.append(p-half)
		vertices.append(p)
		vertices.append(p+half)
		var shade := shades[i]
		colors.append(Color(shade,0.0))
		colors.append(shade)
		colors.append(Color(shade,0.0))
		if i > 0:
			indices.append_array([k-3,k-2,k,k,k-2,k+1,k-2,k-1,k+1,k+1,k-1,k+2])


## A direção das fibras acompanha a calota. Cada pequena mecha muda
## a orientação aos poucos, do folículo à ponta, com um reflexo curto.
func _surface_hair(hair: Color, tex: String) -> void:
	if _s < 83.0 or _cap_in.size() < 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f.hair_seed), "pente"])
	var growth: Vector4 = _hs("growth",Vector4.ZERO)
	var braid := tex in ["braid", "braid_zig", "locs"] or int(_hs("bn",0)) > 0
	var buzz := tex in ["dots","waves"]
	var tied := braid or String(_hs("bk","")) in ["pony","bun","bun_low","braids"]
	var curl := tex in ["curl","coil"]
	var lined := bool(_f.lineup) or int(_hs("lu",0)) == 1
	var flow := int(_hs("fl",0))
	var part := 0.5 + float(_f.part_side) * float(_hs("part_at",0.18))
	var phase := float(_f.get("whorl_angle",0.0))
	var dark := hair.darkened(0.49).lerp((_f.get("brow_nat",hair) as Color).darkened(0.18),0.26)
	var density := clampf(float(_f.get("hair_density",0.85)),0.43,1.0)
	# Os últimos fios ao redor da testa nascem em pequenos grupos.
	# O cabelo curto acompanha a linha da máquina. Nos presos há
	# fios pequenos dobrados em direção à orelha, longe da trança.
	var n := roundi(clampf(_s*0.41,44,104) * density)
	var batch := [PackedInt32Array(),PackedVector2Array(),PackedColorArray()]
	for i in n:
		var lane := lerpf(0.07,0.93,(i + rng.randf()) / n)
		var cluster := sin(phase + lane * 39.5) * cos(lane*16.0)
		var root := _cap_pt(lane,0.0)
		var taper := _fade_k(_uv(root))
		if taper < 0.14:
			continue
		var tangent := (_cap_pt(lane+0.006,0.0) - _cap_pt(lane-0.006,0.0)).normalized()
		var deep := _cap_pt(lane,1.0) - root
		if deep.length_squared() < 1.0:
			continue
		var outward := tangent.orthogonal()
		if outward.dot(deep) > 0.0:
			outward = -outward
		var reach := _fw * (0.025 if buzz else (0.043 if tied else 0.068)) * (0.77 + 0.31 * cluster)
		var side := smoothstep(0.13,0.37,absf(lane-0.5))
		# A calota pode ser translúcida até bem acima da linha
		# geométrica nos cachos. Prenda as raízes à camada realmente
		# visível, senão os fios curtos aparecem soltos sobre a testa.
		var contact := 0.062
		while contact < 0.37 and _cap_alpha(root + deep * contact,contact) < 0.39:
			contact += 0.044
		var span := minf(0.56*deep.length(),maxf(reach*(1.5+0.4*side),deep.length()*(0.33+contact)))
		var axis := deep.normalized()
		var bend := clampf(_comb_flow(lane,flow,part)*6.0,-0.62,0.62)
		var direction := lerpf(bend,signf(lane-0.5)*0.84,side) + cluster * 0.29
		var length := reach * (0.20 if lined else 0.44) * (0.45 + 0.51 * growth.w)
		var center := root + deep * (contact * rng.randf_range(0.54,1.05)) + outward * (length * rng.randf_range(0.06,0.98))
		var pigment := dark.lerp(_skin,0.16 + rng.randf_range(0,0.12))
		for j in (2 if buzz else 3):
			var start := center + tangent * (j - 1) * reach * 0.21
			var tip := root + (axis + tangent * direction) * span * rng.randf_range(0.84,1.35)
			var arch := tangent * (0.27 * direction - 0.09 * j + (0.39 if curl else 0.0)) * reach
			var opacity := taper * rng.randf_range(0.143,0.35) * (0.62 if j == 0 else 1.0)
			var pts := PackedVector2Array([_cl(start),_cl(start.lerp(tip,0.28)+arch),_cl(start.lerp(tip,0.66)+arch*0.74),_cl(tip)])
			var colors := PackedColorArray([Color(pigment,0.0),Color(pigment,opacity*0.69),Color(dark,opacity),Color(dark,0.0)])
			_lock_strip(batch,pts,colors,maxf(0.47,_fw * (0.016 if j == 1 else 0.01)))
	if buzz or braid or _s < 104.0:
		if not batch[0].is_empty():
			_r_tri(batch[0], batch[1], batch[2])
		return
	# Grupos de fios dividem a direção, mas cruzam a luz em pontos
	# diferentes. Os mais externos podem perder contato com a coroa
	# por um trecho curto e voltar à superfície sem formar espinhos.
	var groups := roundi(clampf(_s * 0.24, 24, 68) * (0.46 if curl else 1.0))
	for i in groups:
		var lane := lerpf(0.088,0.912,(i+rng.randf()) / groups)
		var side := smoothstep(0.036,0.237,minf(lane,1.0-lane))
		var depth := rng.randf_range(0.21,0.638) if curl else rng.randf_range(0.043,0.293)
		var tip := rng.randf_range(0.89,1.124 if not tied else 1.05)
		var center := _cap_pt(lane,0.59)
		if _cap_alpha(center,0.59) < 0.38:
			continue
		var drift := _comb_flow(lane,flow,part)
		var ripple := phase + lane * 24.0 + 3.1 * growth.w
		var light := _g(lane - 0.379,0.227)
		var glow := (0.19 + 0.32 * light) * rng.randf_range(0.48, 0.94)
		var pigment := _hair_col(center,0.5,lane,0.0)
		var accent := pigment.lerp(Color("#F5D5B1") if lane < 0.59 else Color("#ACD1FC"),glow)
		var path := PackedVector2Array()
		var frequency := 6.6 if curl else (4.3 if tex == "wavy" else 2.9)
		var radius := (0.019 + 0.016 * growth.z) * (1.13 if curl else (0.37 if tied else 0.66))
		for k in 10:
			var t := k/9.0
			var d := lerpf(depth,tip,t)
			var turn := ripple + t*frequency
			var u := lane + side * (drift*sin(d*PI*0.66) + radius*sin(turn))
			if curl:
				d += cos(turn)*0.153 * sin(PI*t)
			path.append(_cl(_cap_pt(u,d)))
		var roll := 0.492 + 0.15 * sin(ripple * 0.68)
		for j in 3:
			var strip := PackedVector2Array()
			var dyes := PackedColorArray()
			var shade := accent if j == 2 else dark
			for k in 10:
				var t := k/9.0
				var axis := (path[mini(9,k+1)]-path[maxi(0,k-1)]).normalized()
				var gap := _fw * (0.017 + 0.012 * sin(ripple + t * 4.9))
				var pt := path[k] + axis.orthogonal() * gap * (j - 1)
				var strength := maxf(0.0, sin(t * PI)) * side
				var spec := HairShape.strand_gloss(axis, Vector2(-0.76, -0.65), 0.21 * sin(ripple))
				var highlight := _g(t - roll, 0.21) * (0.39 + 0.61 * spec)
				var opacity := 0.61 if j == 0 else (0.22 if j == 1 else 0.053 + 0.81 * highlight)
				strip.append(_cl(pt))
				dyes.append(Color(shade,strength*opacity))
			_lock_strip(batch, strip, dyes, maxf(0.42, _fw * (0.051 if j == 0 else (0.012 if j == 1 else 0.026))))
	if not batch[0].is_empty():
		_r_tri(batch[0], batch[1], batch[2])


## A luz descontínua de cada grupo de fios segue o penteado, inclusive
## na cabeça pequena da pesagem. Cada fita nasce dentro da calota e
## termina nela, exceto o fio solto que sai da crista e volta ao volume.
func _crown_breaks(hair: Color, tex: String) -> void:
	if _s < 78.0 or _cap_in.size() < 4 or tex not in ["str","wavy","coil","curl"]:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f.hair_seed), "linhas de luz"])
	var curl := tex in ["curl","coil"]
	var coil := tex == "coil"
	var tied := int(_hs("rows",0)) > 0 or String(_hs("bk","")) in ["bun","ponytail","knot"]
	var flow := int(_hs("fl",0))
	var part := 0.5 + float(_f.part_side) * float(_hs("part_at",0.18))
	var count := 24 if curl else 17
	var batch := [PackedInt32Array(),PackedVector2Array(),PackedColorArray()]
	for i in count:
		var u := (i + rng.randf_range(0.14,0.83)) / count
		var root := _cap_pt(u,0.0)
		var high := _cap_pt(u,1.0)
		var height := (high-root).length()
		if height < _fw*0.116 or _cap_alpha(_cap_pt(u,0.57),0.57) < 0.55:
			continue
		var phase := rng.randf() * TAU
		var bend := _comb_flow(u,flow,part)
		var step := rng.randf_range(0.011,0.027) * (0.37 if tied else 1.0)
		var roll := (0.51 if curl else 0.44) + 0.117 * cos(phase)
		var curl_size := 0.126 if coil else 0.196
		var upper := 1.0 + (rng.randf_range(0.021,0.123) if not tied else 0.03)
		var light := _g(u-0.287,0.278)
		var dye := _hair_col(_cap_pt(u,0.51),0.51,u,0.0)
		var color := dye.lerp(Color("#FFDCB7") if u < 0.57 else Color("#B5D3F4"),0.25 + light*0.183)
		var dark := hair.darkened(0.68)
		for strand in 3:
			var points := PackedVector2Array()
			var tones := PackedColorArray()
			for j in 13:
				var t := j/12.0
				var weight := maxf(0.0,sin(PI*t))
				var d := lerpf(0.33 if curl else 0.018,upper,t)
				var arc := t * (10.91 if coil else (7.08 if curl else 3.3)) + phase
				var lane := u + step * sin(arc) * (1.0 if curl else 0.56)
				lane += bend*sin(PI*d*0.62) + (strand-1) * step * (0.56 + 0.26*cos(arc))
				if curl:
					d += curl_size * weight * cos(arc)
				var point := _cap_pt(lane,d)
				var a := clampf(_cap_alpha(point,d),0.0,1.0) * weight
				var crest := _g(t-roll,0.158) + 0.51 * _g(t-0.813,0.073)
				var col := dark if strand == 0 else color
				points.append(_cl(point))
				tones.append(Color(col, a * (0.71 if strand == 0 else crest * (0.85 if strand == 1 else 0.45))))
			var spread := 0.078 if strand == 0 else (0.033 if strand == 1 else 0.013)
			_lock_strip(batch,points,tones,maxf(0.38,_fw * spread))
	if not batch[0].is_empty():
		_r_tri(batch[0],batch[1],batch[2])


func _barber_finish(hair: Color, tex: String) -> void:
	if _cap_in.size() < 2:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f["texture_seed"]), "fios da coroa"])
	var comb := int(_hs("locks", 0))
	var dark := hair.darkened(0.58)
	if _s >= 100 and tex in ["str", "curl", "wavy", "coil"] and int(_hs("bn", 0)) == 0:
		var curled := tex == "curl" or tex == "coil"
		var count := 33 if _s >= 180.0 else 17
		var sweep := int(_hs("fl", 0))
		var part := 0.5 + float(_f.part_side) * float(_hs("part_at", 0.18))
		var whorl := float(_f.get("whorl_angle", 0.0))
		var pulled := String(_hs("bk", "")) in ["pony", "bun", "bun_low"]
		for k in count:
			var t := 0.154 + 0.692 * (k + rng.randf()) / count
			var flow := _comb_flow(t, sweep, part)
			if comb != 0:
				flow += (0.066 * signf(t - 0.5) if comb == 2 else 0.047 * comb)
			if pulled:
				flow = lerpf(flow, (0.5 - t) * 0.274, 0.81)
			var bend := rng.randf_range(0.008, 0.022) * (0.467 if pulled else 1.0)
			var root := rng.randf_range(0.027, 0.624 if curled else 0.171)
			var tip := minf(1.023, root + rng.randf_range(0.167, 0.395)) if curled else rng.randf_range(0.842, 1.041)
			var phase := 17.3 * t + whorl + rng.randf_range(-0.299, 0.299)
			var points := PackedVector2Array()
			var cover := 1.0
			for m in 10:
				var u := m / 9.0
				var depth := lerpf(root, tip, u)
				var arc := phase + (5.64 if curled else (5.21 if tex == "wavy" else 2.57)) * u
				var tt := t + flow * sin(depth * PI * 0.64) + bend * sin(arc) * sin(u * PI)
				var pt := _cap_pt(tt, depth)
				if curled:
					pt += Vector2(cos(arc), sin(arc)) * _fw * (0.029 if tex == "coil" else 0.059)
				if m in [2, 5, 8]:
					cover = minf(cover, _cap_alpha(pt, depth))
				points.append(_cl(pt))
			if cover < 0.17:
				continue
			var local := _hair_col(points[4], lerpf(root, tip, 0.49), t, 0.16)
			var arc_light := _g(t - 0.346, 0.237) * (0.52 + 0.48 * cos(phase * 2.11))
			var dye := local.lerp(hair, 0.32).lerp(Color("#EAD5BE"), arc_light * 0.086).darkened((1.0 - arc_light) * 0.21)
			var width := _fw * (0.041 if curled else 0.048) * (1.0 + 0.43 * sin(phase * 4.41))
			_hair_bundle(points, width, dye, phase, cover * (0.662 if curled else 0.717), false, true)
	var silver := maxf(float(_hs("wing", 0.0)), float(_f.get("gray", 0.0)) * 0.78)
	if silver > 0.08 and _s >= 100.0 and int(_f["hair_i"]) not in FaceGen.DYED:
		for side: float in [-1.0, 1.0]:
			for i in 54:
				var root := 0.5 + side * rng.randf_range(0.24, 0.46)
				var end := rng.randf_range(0.42, 0.91)
				var route := PackedVector2Array()
				for j in 6:
					var u := j * 0.2
					var pull := (0.021 * sin(PI * u) + 0.033 * u) * side
					route.append(_cl(_cap_pt(root - pull, lerpf(0.022, end, u))))
				var mid := _uv(route[2])
				var strength := silver * _fade_k(mid) * rng.randf_range(0.19, 0.48) * (0.39 if tex == "dots" else 1.0)
				var tint := Color("#C3BCB1") if i % 3 != 0 else dark
				_fade_line(route, Color(tint, strength), maxf(0.32, _fw * 0.008))
	var streak := float(_hs("streak", 0.0))
	if streak > 0.0:
		# As luzes misturam fios escuros e claros com a raiz natural.
		var pigment := Color(String(_hs("tone", "#D4A472")))
		var span := float(_hs("ribbon", 0.0))
		for group in (2 if span > 0.0 else 7):
			var center := 0.19 + 0.093 * group + rng.randf_range(-0.024, 0.024)
			if span > 0.0:
				center = 0.5 + span * (-0.35 if group == 0 else 0.35)
			for i in 11:
				var pts := PackedVector2Array()
				var width := rng.randf_range(0.004, 0.012)
				var shift := rng.randf_range(-0.038, 0.038)
				var depth := rng.randf_range(0.04, 0.36)
				var lean := (center - 0.5) * 0.22
				var finish := rng.randf_range(0.72, 1.01)
				var curl := tex in ["curl", "coil"]
				var phase := rng.randf() * 2.4
				for j in 11:
					var q := lerpf(depth, finish, j * 0.1)
					var wave := 0.015 * sin((15.7 if curl else 6.6) * q + 1.2 * group + phase) * (0.42 if tex == "str" else 1.0)
					var flow := lerpf(center, 0.5, 0.54 * q) if span > 0.0 else center
					pts.append(_cl(_cap_pt(flow + shift * (0.76 + 0.42 * q) + lean * sin(q * PI) + wave, q)))
				var tone := hair.lerp(pigment, rng.randf_range(0.16, 0.63))
				var strength := _cap_alpha(pts[5], 0.65) * (0.68 if curl else 1.0)
				if strength > 0.12:
					_fade_line(pts, Color(tone, strength * streak * rng.randf_range(0.25, 0.68)), maxf(0.43, _fw * width))
	# Cada risco acompanha a curvatura da têmpora. A corda reta entre dois
	# pontos da calota podia sair do cabelo em crânios estreitos.
	for path: Array in HairShape.RAZOR.get(String(_hs("razor", "")), []):
		var line := PackedVector2Array()
		for i in range(1, path.size()):
			var a: Vector2 = path[i - 1]
			var b: Vector2 = path[i]
			for k in range(0 if i == 1 else 1, 9):
				var q := a.lerp(b, k / 8.0)
				line.append(_cap_pt(0.195 + 0.136 * q.x, 0.22 + 0.52 * q.y))
		_fade_line(line, Color(_skin, 0.91), maxf(_fw * 0.034, 0.65))
	if int(_hs("arc", 0)) == 1:
		var arc := PackedVector2Array()
		for k in 18:
			var u := k / 17.0
			arc.append(_cap_pt(0.16 + 0.28 * u, 0.56 - 0.38 * sin(PI * u)))
		_fade_line(arc, Color(_skin.lightened(0.07), 0.97), maxf(0.84, _fw * 0.046))
	# Riscos na têmpora, cada um com um limite de sombra no lado do cabelo.
	for j in int(_hs("slashes", 0)):
		var line := PackedVector2Array()
		var shadow := PackedVector2Array()
		for k in 8:
			var q := k / 7.0
			var pt := _cap_pt(0.127 - j * 0.032 + 0.052 * q, 0.04 + q * 0.9)
			line.append(pt)
			shadow.append(pt + Vector2(0, _fw * 0.014))
		_fade_line(shadow, Color(dark, 0.85), _fw * 0.034)
		_fade_line(line, Color(_skin.lightened(0.08), 0.97), _fw * 0.031)


## Altura da linha frontal na coluna `u` da calota.
func _hairline_v(u: float) -> float:
	var best := INF
	var v := float(_f["hairline"])
	for p in _cap_in:
		var q := _uv(p)
		if q.y > -0.15:
			continue # laterais
		var d := absf(q.x - u)
		if d < best:
			best = d
			v = q.y
	return v


## Fios finos e curtos que atravessam a linha do cabelo (testa e têmporas): ligam o cabelo à pele
## como numa foto, em vez de uma borda recortada. Cortes marcados (lineup, tranças) ficam limpos.
func _hairline_wisps(rng: RandomNumberGenerator, tex: String, hair: Color) -> void:
	if _s < 80.0 or bool(_f["lineup"]) or int(_hs("lu", 0)) == 1 or tex in ["braid", "braid_zig", "waves", "locs"]:
		return
	var w := maxf(0.313, _s * 0.00125)
	var kinky := tex == "coil" or tex == "curl"
	# 1.53: muito mais fios e na direção certa. Sem franja, o fio nasce na pele, logo na linha do
	# cabelo, e sobe para dentro da calota (penteado para cima ou para trás); com franja ele cai
	# sobre a testa. Os primeiros fios são finos e ralos (penugem), e a densidade cresce para dentro.
	var fringe := float(_hs("hl", 0.0)) > 0.1 or String(_hs("fr", "")) in ["fringe", "locks", "swoop", "curtain", "bangs"]
	var n := int((230 if not kinky else 150) * clampf(_det, 0.5, 1.7) * (0.45 if fringe else 1.0))
	var dye := hair.darkened(0.12)
	for i in n:
		var t := rng.randf_range(0.03, 0.97)
		var r0 := rng.randf()
		var root_w := lerpf(0.055, 0.244, pow(r0, 1.21))
		var root := _cap_pt(t, root_w)
		var qr := _uv(root)
		var fk := _fade_k(qr)
		if fk < 0.35:
			continue # lateral raspada: ali quem desenha são os pelinhos do degradê
		var thin := 1.0 - smoothstep(-0.05, 0.12, root_w) # penugem da borda
		var c := dye.darkened(rng.randf_range(0.0, 0.2)).lerp(_skin, 0.18 * thin)
		var a := rng.randf_range(0.183, 0.431) * lerpf(1.0, 0.2, thin) * fk
		if kinky:
			# Crespos e cachos: voltinhas miúdas e pontinhos, mais densos para dentro
			var cp := _cl(root)
			var r := maxf(0.45, _s * rng.randf_range(0.0016, 0.0034))
			if rng.randf() < 0.55:
				_r_circle(cp, r * 0.7, Color(c, a * 0.5))
			else:
				var a0 := rng.randf() * TAU
				_r_arc(cp, r * 1.4, a0, a0 + PI * 1.3, 5, Color(c, a * 0.65), w, true)
			continue
		var tip: Vector2
		if fringe:
			# Franja: pontas curtas que passam um pouco da borda (compridas viravam uma cortina de riscos)
			tip = _cap_pt(t + rng.randf_range(-0.012, 0.012), root_w - rng.randf_range(0.031, 0.071))
		else:
			tip = _cap_pt(t + rng.randf_range(-0.009, 0.009) + (t - 0.5) * 0.012, root_w + rng.randf_range(0.193, 0.342))
		var bend := (tip - root).orthogonal() * rng.randf_range(-0.183, 0.183)
		var mid := root.lerp(tip, 0.5) + bend
		_r_polyline_colors(PackedVector2Array([_cl(root), _cl(mid), _cl(tip)]),
			PackedColorArray([Color(c, a * 0.85), Color(c, a), Color(c, 0.0)]), w * lerpf(1.0, 0.7, thin), true)


## Feixe de fios ao longo de uma curva. A secção transversal arredondada
## perde opacidade nas bordas, com o reflexo deslocado para a luz da cena.
## A franja prolonga apenas alguns fios além da massa principal.
func _hair_bundle(path: PackedVector2Array, half_w: float, col: Color, phase: float, opacity: float, fringe: bool, blend: bool) -> void:
	var end := path.size() - 1
	if end < 2 or half_w < 0.1:
		return
	var verts := PackedVector2Array()
	var tones := PackedColorArray()
	if not _bundle_indices.has(end):
		var indices := PackedInt32Array()
		for i in range(1, end + 1):
			for j in range(1, 5):
				var n := i * 5 + j
				indices.append_array([n - 6, n - 1, n, n - 6, n, n - 5])
		_bundle_indices[end] = indices
	var deep := col.darkened(0.67 - 0.18 * smoothstep(0.09, 0.43, col.get_luminance()))
	var silk := col.lerp(Color("#F9E5D0"), 0.257 + 0.079 * sin(phase))
	var towards := Vector2(_light.x, _light.y)
	var base_axis := (path[end] - path[0]).normalized()
	var side := 1.0 if base_axis.orthogonal().dot(towards) > 0.0 else -1.0
	var fibers := 3 if fringe and _s > 140 else 2
	for i in end + 1:
		var t := float(i) / end
		var across := (path[mini(i + 1, end)] - path[maxi(0, i - 1)]).normalized().orthogonal() * side
		var belly := maxf(0.0, sin(t * PI))
		var span := pow(1.0 - t, 0.57) * (1.0 + 0.28 * belly) if fringe else pow(belly, 0.56)
		var m := half_w * span
		var alpha := opacity * (smoothstep(0.0, 0.27, t) if blend else 1.0)
		alpha *= (1.0 - smoothstep(0.53, 1.0, t)) if fringe else (1.0 - smoothstep(0.71, 1.0, t))
		var glint := _g(t - 0.487 - 0.147 * sin(phase), 0.151)
		var sheen := col.lerp(silk, 0.08 + 0.85 * glint)
		var row := [deep, deep.lerp(col, 0.24), col, sheen, col.darkened(0.17)]
		for j in 5:
			verts.append(_cl(path[i] + across * (j - 2) * m * 0.59))
			tones.append(Color(row[j], 0.0 if j == 0 or j == 4 else alpha))
	_r_tri(_bundle_indices[end], verts, tones)
	if _s < 82.0:
		return
	for j in fibers:
		var strand := PackedVector2Array()
		var dye := PackedColorArray()
		var wave := phase + j * 2.396
		var tint := deep if j % 2 == 0 else silk
		for i in end + 1:
			var t := float(i) / end
			var point := verts[i*5].lerp(verts[i*5+4], 0.5 + 0.38 * sin(wave + t * 1.1))
			if fringe:
				point += (base_axis * sin(wave * 2.2) + base_axis.orthogonal() * cos(wave)) * half_w * (0.73 * t * t)
			strand.append(_cl(point))
			var k := smoothstep(0.0, 0.23, t) * (1.0 - smoothstep(0.70, 1.0, t))
			dye.append(Color(tint, k * opacity * (0.84 if j % 2 == 0 else 0.45)))
		_r_polyline_colors(strand, dye, maxf(0.37, _s * 0.00167), true)


func _tuft(base: Vector2, tip: Vector2, half_w: float, bend: float, col: Color, merge_root: bool = false) -> void:
	var axis := tip - base
	var phase := (base.x - _hc.x) / _fw * 22.0 + bend * 3.0
	var path := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		var curve := bend * 0.53 * sin(PI * t) + 0.032 * sin(phase) * sin(TAU * t)
		path.append(base + axis * t + axis.orthogonal() * curve)
	_hair_bundle(path, half_w * 1.24, col, phase, 1.0, true, merge_root)


## Sombra suave que o cabelo projeta na testa e nas têmporas (integra a calota ao rosto).
func _hair_shadow() -> void:
	var n := _cap_in.size()
	if n < 3:
		return
	var thin: bool = _hs("tx", "") == "dots"
	var strength := (0.151 if thin else 0.348) * float(_hs("op", 1.0))
	var depth := (0.071 if _s < 140.0 else 0.111) + 0.139 * float(_hs("tp", 0.0))
	if _drawn_card:
		strength *= 0.78 if thin else 1.21
		depth *= 0.66 if thin else 0.89
	var whorl := float(_f.get("whorl_angle", 0.0))
	var lower := PackedVector2Array()
	var a := PackedFloat32Array()
	for i in n:
		var p := _cap_in[i]
		var q := _uv(p)
		# Mais forte no meio da testa; nas laterais, onde a linha desce, some aos poucos
		var k := strength * (1.0 - smoothstep(0.25, 0.9, q.y + 0.6)) * _cap_alpha(p, 0.23)
		a.append(k)
		# De perto a sombra desce mais pela testa (o cabelo tapa a luz de cima)
		var reach := depth * (0.97 + 0.18 * sin(q.x * 14.0 + whorl) + 0.055 * cos(q.x * 31.0))
		lower.append(p + Vector2(_fw * 0.044, _fh * reach))
	_strip(_cap_in, lower, 3, func(p: Vector2, t: float, w: float) -> Color:
		var i := clampi(int(round(t * (n - 1))), 0, n - 1)
		return Color(_shadow_col.darkened(0.3), a[i] * pow(1.0 - w, 1.7)))
	# A pele embaixo dos fios ralos da linha do cabelo fica na sombra do próprio cabelo (sem isso a
	# testa clara aparecia através dos fios como um brilho)
	var up := PackedVector2Array()
	for i in n:
		up.append(_cap_in[i].lerp(_cap_out[i], 0.32))
	_strip(up, _cap_in, 2, func(_p: Vector2, t: float, w: float) -> Color:
		var i := clampi(int(round(t * (n - 1))), 0, n - 1)
		return Color(_shadow_col.darkened(0.3), a[i] * lerpf(2.2, 1.0, w)))


## Textura do cabelo sobre a calota. Com a textura de fios (retrato grande), os cachos, as
## bolinhas e o contorno em contas dão lugar a ela e a uma borda de fios soltos.
func _cap_texture(rng: RandomNumberGenerator, tex: String, hair: Color) -> void:
	var f := _f
	var w := maxf(0.6, _s * 0.0036)
	var k := clampf(_det * _det, 0.1, 2.0)
	var textured := _s >= DETAIL_MIN
	var flow := int(_hs("fl", 0))
	var part := 0.5 + float(f["part_side"]) * 0.19
	if _s >= 140.0 and tex in ["str", "wavy"]:
		_cap_flyaways(hair)
	match tex:
		"str", "wavy":
			var n := int(200 * k)
			w = maxf(0.4, _s * 0.0018)
			var hl_on: bool = bool(f.get("highlights", false))
			var hl_col := Color("#D8B46A").lerp(hair, 0.35)
			var streaks: Array = []
			if hl_on:
				for i in 5:
					streaks.append(rng.randf())
			for i in n:
				var t0 := rng.randf()
				var streak := false
				if hl_on and rng.randf() < 0.45:
					t0 = clampf(float(streaks[rng.randi() % streaks.size()]) + rng.randf_range(-0.035, 0.035), 0.0, 1.0)
					streak = true
				var w0 := rng.randf_range(0.0, 0.25)
				var w1 := rng.randf_range(0.65, 1.0)
				var pts := PackedVector2Array()
				var ok := true
				for j in 7:
					var ww := lerpf(w0, w1, float(j) / 6.0)
					var tt := t0
					if flow == 1:
						tt += (t0 - part) * 0.08 * ww
					elif flow == 3:
						tt += (t0 - 0.5) * 0.12 * ww
					if tex == "wavy":
						tt += 0.006 * sin(ww * 7.0 + t0 * 23.0)
					var p := _cap_pt(tt, ww)
					# Só pula a área raspada (degradê); a borda rala da linha do cabelo recebe fios
					if _cap_alpha(p, maxf(ww, 0.3)) < 0.5:
						ok = false
						break
					pts.append(_cl(p))
				if not ok:
					continue
				var roll := rng.randf()
				var c: Color
				if streak:
					c = hl_col.lerp(hair, rng.randf_range(0.0, 0.3))
				elif roll < 0.45:
					c = _hair_col(pts[3], 0.6, t0, 0.3).lerp(_hl(hair, 0.28), 0.12)
				elif roll < 0.55:
					c = _hl(hair, 0.16)
				else:
					c = hair.darkened(rng.randf_range(0.2, 0.45))
				var a := rng.randf_range(0.2, 0.45) if not streak else rng.randf_range(0.25, 0.42)
				if roll >= 0.45 and roll < 0.55 and not streak:
					a *= 0.6
				# Os fios se perdem na raiz e na ponta, em vez de riscar a calota
				# inteira com linhas claras de espessura constante.
				if _s >= 140.0:
					var strand_colors := PackedColorArray()
					for j in pts.size():
						var t := float(j) / (pts.size() - 1.0)
						strand_colors.append(Color(c, a * smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.72, 1.0, t))))
					_r_polyline_colors(pts, strand_colors, w, true)
				else:
					_r_polyline(pts, Color(c, a), w, true)
			if int(f["hair_i"]) not in FaceGen.DYED and float(f["gray"]) > 0.15:
				for i in int(55 * k * float(f["gray"])):
					var t0 := rng.randf()
					var a := _cap_pt(t0, rng.randf_range(0.1, 0.4))
					var b := _cap_pt(t0 + rng.randf_range(-0.01, 0.01), rng.randf_range(0.6, 0.95))
					if _cap_alpha(a, 0.3) < 0.5 or _cap_alpha(b, 0.8) < 0.5:
						continue
					_r_line(_cl(a), _cl(b), Color(0.86, 0.86, 0.84, 0.4), w, true)
		"curl":
			var big := int(_hs("bc", 0)) == 1
			var hl_on: bool = bool(f.get("highlights", false))
			if textured:
				_cap_fuzz(0.09 if not big else 0.12)
				return
			for i in int((75 if not big else 60) * k):
				var p := _cap_pt(rng.randf(), rng.randf_range(0.12, 0.97))
				if _cap_alpha(p, 0.5) < 0.5:
					continue
				var r := _fw * rng.randf_range(0.035, 0.06) * (1.3 if big else 1.0)
				var a0 := rng.randf() * TAU
				# Cada cacho é um tufo cheio: sombra embaixo, corpo na cor do cabelo e um reflexo em
				# meia-lua do lado da luz (argolas soltas pareciam rabiscos)
				var bc := _hair_col(p, 0.7, 0.5, 0.0)
				var lit := _hl(bc, 0.22)
				if hl_on and rng.randf() < 0.3:
					lit = Color("#D8B46A").lerp(bc, 0.3)
				_fill(_ellipse(_cl(p + Vector2(r * 0.15, r * 0.3)), r, r * 0.85, 10), Color(hair.darkened(0.5), 0.22))
				_fill(_ellipse(_cl(p), r * 0.92, r * 0.8, 10), Color(bc.darkened(0.06), 0.9))
				_r_arc(_cl(p), r * 0.6, PI * 1.05 + a0 * 0.2, PI * 1.75 + a0 * 0.2, 6, Color(lit, 0.38), w * 1.1, true)
				if rng.randf() < 0.4:
					_r_arc(_cl(p), r * 0.3, a0, a0 + PI, 5, Color(hair.darkened(0.35), 0.4), w, true)
			_outline_bumps(rng, hair, 0.075 if not big else 0.095, 26)
		"coil":
			if textured:
				_cap_fuzz(0.05)
				return
			for i in int(420 * k):
				var ww := rng.randf_range(0.05, 1.0)
				var tt := rng.randf()
				var p := _cap_pt(tt, ww)
				if _cap_alpha(p, ww) < 0.3:
					continue
				var base := _hair_col(p, ww, tt, 0.0)
				var light := rng.randf() < 0.45
				var c := base.lerp(_hl(hair, 0.35), 0.35) if light else base.darkened(0.3)
				if bool(f.get("highlights", false)) and rng.randf() < 0.18:
					c = Color("#C9A25E")
				_r_circle(_cl(p), maxf(0.45, _s * rng.randf_range(0.0022, 0.0042)), Color(c, rng.randf_range(0.25, 0.5)))
			_outline_bumps(rng, hair, 0.028, 56)
		"dots":
			if textured:
				return
			for i in int(170 * k):
				var ww := rng.randf_range(0.0, 1.0)
				var p := _cap_pt(rng.randf(), ww)
				# (3.82: o ponto some junto com o degradê; antes ficava solto na têmpora raspada)
				var seen := _cap_alpha(p, ww) * smoothstep(0.35, 0.9, _fade_k(_uv(p)))
				if seen < 0.1:
					continue
				_r_circle(_cl(p), maxf(0.4, _s * 0.0028), Color(hair.darkened(0.2), rng.randf_range(0.25, 0.5) * seen))
		"braid", "braid_zig":
			if String(_hs("fr", "")) != "dutch":
				_cornrows(4 if tex == "braid_zig" else 8, hair)
		"waves":
			# O relevo acompanha a calota. Cada onda curta escurece a
			# raiz da seguinte, e o reflexo quebra conforme a curvatura.
			for row in 6:
				var wave := PackedVector2Array()
				var light := PackedColorArray()
				var shade := PackedColorArray()
				for i in 53:
					var a := i / 52.0
					var depth := 0.092 + 0.148 * row + 0.049 * cos(a * 9.0 + row * 0.18)
					depth += 0.029 * sin(a * 27.0 + row * 0.43) + 0.011 * cos(a * 49.3 + row * 0.61)
					var p := _cap_pt(a, depth)
					var k0 := _cap_alpha(p, depth) * (0.661 + 0.31 * sin(a * 26.0 + row * 2.2))
					wave.append(_cl(p))
					light.append(Color(_hl(hair, 0.28), k0 * 0.41))
					shade.append(Color(hair.darkened(0.81), k0 * 0.678))
				_r_polyline_colors(wave, shade, _fh * 0.036, true)
				for i in wave.size():
					wave[i] = _cl(wave[i].lerp(_cap_out[roundi(i * (_cap_out.size() - 1) / 52.0)], 0.063))
				_r_polyline_colors(wave, light, _fh * 0.016, true)
			for i in int(120 * k):
				var ww := rng.randf_range(0.0, 1.0)
				var p := _cap_pt(rng.randf(), ww)
				# (3.82: o ponto some junto com o degradê; antes ficava solto na têmpora raspada)
				var seen := _cap_alpha(p, ww) * smoothstep(0.35, 0.9, _fade_k(_uv(p)))
				if seen < 0.1:
					continue
				_r_circle(_cl(p), maxf(0.4, _s * 0.0028), Color(hair.darkened(0.3), 0.35 * seen))
		"locs":
			for i in 13:
				var t0 := 0.07 + 0.86 * i / 12.0
				var pts := PackedVector2Array()
				for j in 7:
					pts.append(_cl(_cap_pt(t0 + 0.01 * sin(j * 1.7 + i), 0.08 + 0.9 * j / 6.0)))
				var lc := hair.darkened(rng.randf_range(0.15, 0.35))
				_r_polyline(pts, Color(lc, 0.75), _fw * 0.085, true)
				_r_polyline(pts, Color(_hl(hair, 0.22), 0.3), _fw * 0.025, true)
				# Gomos das dreads
				for j in 6:
					var a := pts[j]
					var b := pts[j + 1]
					var side := (b - a).orthogonal().normalized() * _fw * 0.04
					var m := a.lerp(b, 0.5)
					_r_line(m - side, m + side, Color(lc.darkened(0.35), 0.45), w, true)


## Camadas de cachos. A volta distante escurece e a crista recebe luz
## num arco mais curto. Os vizinhos têm o mesmo sentido de enrolamento.
func _curl_bundles(tight: bool) -> void:
	if _s < 78.0 or _cap_in.size() < 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f["texture_seed"]), "espiras"])
	var scale := clampf(_det, 0.43, 1.12)
	var count := roundi((165 if tight else 106) * scale)
	var radius := _fw * (0.069 if tight else 0.116) * float(_f.get("fiber_scale", 1.0))
	var phase := rng.randf_range(0.0, TAU)
	var peak := int(_hs("sp", 0)) == 4
	var g: Vector4 = _hs("growth", Vector4.ZERO)
	var batch := [PackedInt32Array(), PackedVector2Array(), PackedColorArray()]
	# Os cachos atrás dão a silhueta. Os da frente se sobrepõem em
	# famílias com o mesmo caimento, mas raios e inclinações distintos.
	for i in count:
		var across := fposmod(0.618034 * i + phase, 1.0)
		if peak:
			across = 0.5 + (across - 0.5) * 0.26
		var depth := lerpf(1.0, 0.067, float(i) / count) + rng.randf_range(-0.049, 0.045)
		var center := _cap_pt(across, depth)
		var coverage := _cap_alpha(center, depth)
		if coverage < 0.34:
			continue
		var r := minf(radius * rng.randf_range(0.67, 1.29), center.distance_to(_cap_pt(across, -0.058)))
		if r < 0.72:
			continue
		var roll := sin(phase + across * 14.4 + depth * 2.3)
		var sweep := (1.0 if roll > 0.0 else -1.0) * rng.randf_range(2.46, 4.68)
		var start := phase + 8.37 * across + 2.17 * depth + rng.randf_range(-1.3, 1.3)
		var twist := 2.15 * (across - 0.5) + 0.87 * roll + g.x
		var path := PackedVector2Array()
		for j in 11:
			var t := j * 0.1
			var a := start + sweep * t
			var q := Vector2(cos(a) * (1.14 - 0.36 * t), sin(a) * (0.57 + g.z * 0.27) + (t - 0.5) * 1.22)
			path.append(center + q.rotated(twist) * r)
		var key := _g(across - 0.37, 0.249)
		var rim := smoothstep(0.58, 0.79, across) * smoothstep(0.48, 0.95, depth)
		var pigment := _hair_col(center, depth, across, 0.0).darkened(rng.randf_range(0.029, 0.27))
		var root := pigment.darkened(0.69)
		var light := Color("#FFE2C4").lerp(Color("#A5C5EB"), rim)
		var gleam := (0.102 + 0.155 * key + 0.193 * rim) * rng.randf_range(0.55, 1.12)
		# Um sulco largo e dois feixes do mesmo cacho. O reflexo
		# viaja na dobra voltada à luz, nunca na volta inteira.
		var shaft := PackedVector2Array()
		var shine := PackedVector2Array()
		var shadow := PackedColorArray()
		var tones := PackedColorArray()
		var gloss := PackedColorArray()
		for j in 11:
			var t := j * 0.1
			var tangent := (path[mini(10, j+1)] - path[maxi(0, j-1)]).normalized()
			var offset := tangent.orthogonal() * r * signf(sweep)
			var bend := 0.17 * sin(start + t * 4.16)
			var lobe := HairShape.strand_gloss(tangent, Vector2(-0.43, -0.90), bend)
			var fall := maxf(0.0, sin(PI * t)) * coverage
			var exposure := clampf(0.61 + 0.48 * (center.y - path[j].y) / r, 0.1, 1.0)
			var tint := root.lerp(pigment, exposure)
			var lit := tint.lerp(light, gleam * exposure * (0.18 + 0.82 * lobe))
			shaft.append(_cl(path[j] + offset * (0.18 + bend)))
			shine.append(_cl(path[j] + offset * (0.39 + 1.42 * bend)))
			path[j] = _cl(path[j])
			shadow.append(Color(root, fall))
			tones.append(Color(lit, fall * 0.96))
			gloss.append(Color(lit.lerp(light, 0.23 * lobe), fall * (0.19 + 0.56 * lobe)))
		_lock_strip(batch, path, shadow, r * 0.95)
		_lock_strip(batch, shaft, tones, r * 0.64)
		if _s > 121.0:
			_lock_strip(batch, shine, gloss, maxf(0.41, r * 0.109))
	if not batch[0].is_empty():
		_r_tri(batch[0], batch[1], batch[2])


## A implantação e o caimento da mecha são os mesmos dos fios finos.
func _comb_flow(across: float, flow: int, part: float) -> float:
	var whorl := float(_f.get("whorl_angle", 0.0))
	var drift := 0.026 * sin(across * 11.0 + whorl) + float(_f.get("crown_flow", 0.0)) * sin(PI * across)
	var g: Vector4 = _hs("growth", Vector4.ZERO)
	drift += (0.087 * g.x + 0.017 * sin(24.0 * across + 3.2 * g.z)) * sin(PI * across)
	if flow == 1:
		drift += tanh((across - part) * 12.0) * 0.092 * sin(PI * across)
	elif flow == 3:
		drift += tanh((across - 0.5) * 10.0) * 0.137 * sin(PI * across)
	elif String(_hs("bk", "")) in ["pony", "bun", "bun_low"]:
		drift = lerpf(drift, (0.5 - across) * 0.234, 0.84)
	return drift


func _hair_clumps(texture_kind: String, hair: Color) -> void:
	if _s < 90.0 or _cap_in.size() < 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_f["hair_seed"]) + 4409
	var flow := int(_hs("fl", 0))
	var part := 0.5 + float(_f["part_side"]) * float(_hs("part_at", 0.18))
	var wave := 0.029 if texture_kind == "wavy" else 0.0093
	var swept := float(_hs("locks", 0))
	if swept == 0 and String(_hs("fr", "")) in ["quiff", "pomp", "side_fringe"]:
		swept = -float(_f.part_side)
	var braided := int(_hs("bn", 0)) > 0
	var scale := float(_f.get("fiber_scale", 1.0))
	var count := int(clampf(28.0 * _det / scale, 17.0, 44.0))
	var width := _fw * (0.077 if texture_kind == "str" else 0.094) * scale
	for i in count:
		var u := (float(i) + rng.randf_range(0.15, 0.85)) / count
		# Nas têmporas o espaço entre a raiz e a silhueta é estreito.
		# Reduzimos largura e curva antes de encostar na costeleta.
		var temple := smoothstep(0.05, 0.244, minf(u, 1.0 - u))
		var start := rng.randf_range(0.025, 0.15)
		var end := rng.randf_range(0.92, 1.074)
		var drift := _comb_flow(u, flow, part)
		if not braided:
			var sweep := 0.078 * swept * _g(u - 0.51, 0.28)
			drift += sweep + 0.016 * sin(18.6 * u + _turn)
		var phase := u * 23.0 + float(_f.get("whorl_angle", 0.0))
		var path := PackedVector2Array()
		var opacity := 1.0
		for k in 10:
			var depth := lerpf(start, end, k / 9.0)
			var a := u + temple * (drift * sin(PI * 0.65 * depth) + wave * sin(depth * 7.0 + phase))
			var point := _cap_pt(a, depth)
			path.append(point)
			if k in [2, 5, 7]:
				opacity = minf(opacity, _cap_alpha(point, depth))
		if opacity < 0.33:
			continue
		var base := _hair_col(path[4], 0.41, u, 0.0).lerp(hair, 0.17)
		var lobe := _g(u - 0.414, 0.187)
		base = base.lerp(Color("#D9E2F0"), lobe * (0.06 + 0.053 * sin(phase)))
		var coverage := opacity * (0.42 if braided else 0.78) * (0.41 + 0.59 * temple)
		var radius := width * rng.randf_range(0.64, 1.29) * (0.21 + 0.79 * temple)
		_hair_bundle(path, radius, base, phase, coverage, false, true)


## Poucos fios finos quebram a borda perfeita dos cabelos lisos. O sorteio é
## separado: acrescentar esse acabamento não muda os fios nem a identidade.
func _cap_flyaways(hair: Color) -> void:
	if _cap_out.size() < 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_f["hair_seed"]) + 191
	for i in 18:
		var j := rng.randi_range(1, _cap_out.size() - 2)
		var p := _cap_out[j]
		if _uv(p).y > -0.6 or _cap_alpha(p, 0.95) < 0.7:
			continue
		var outward := (p - _hc).normalized()
		var along := (_cap_out[j + 1] - _cap_out[j - 1]).normalized()
		var length := _fw * rng.randf_range(0.025, 0.055)
		var strand := PackedVector2Array([_cl(p - outward * length * 0.5), _cl(p + outward * length * 0.45), _cl(p + outward * length + along * length * 0.75)])
		var ink := _hl(hair, 0.12)
		_r_polyline_colors(strand, PackedColorArray([Color(ink, 0.2), Color(ink, 0.35), Color(ink, 0)]), maxf(0.35, _s * 0.0014), true)


## Borda de fios soltos por fora da silhueta da calota (cachos e crespos), afinando nas costeletas.
func _cap_fuzz(out: float) -> void:
	var n := _cap_out.size()
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for i in n:
		var p := _cap_out[i]
		var d := (p - _hc).normalized()
		var e := smoothstep(0.0, 0.15, minf(float(i), float(n - 1 - i)) / float(n - 1))
		inner.append(_cl(p - d * _fw * 0.04 * e))
		outer.append(_cl(p + d * _fw * out * e))
	var nc := n
	_fuzz(inner, outer, func(p: Vector2) -> Color:
		var best := INF
		var i := 0
		for j in nc:
			var dd := _cap_out[j].distance_squared_to(p)
			if dd < best:
				best = dd
				i = j
		var t := float(i) / maxf(1.0, nc - 1.0)
		return Color(_hair_col(p, 0.95, t, 0.0), _cap_alpha(_cap_out[i], 1.0)))


## Bolinhas na silhueta (cachos e crespos).
func _outline_bumps(rng: RandomNumberGenerator, hair: Color, r: float, n: int) -> void:
	for i in n:
		var t := float(i) / (n - 1)
		var p := _cap_pt(t, 0.97)
		if _cap_alpha(p, 0.9) < 0.5:
			continue
		var rr := _fw * r * rng.randf_range(0.7, 1.2)
		_r_circle(_cl(p), rr, _hair_col(p, 0.9, t, 0.0))


func _strands_in_poly(rng: RandomNumberGenerator, poly: PackedVector2Array, hair: Color, dir: Vector2, n: int) -> void:
	var r := _bounds(poly)
	var w := maxf(0.6, _s * 0.0036)
	var drawn := 0
	var tries := 0
	var cnt := int(n * clampf(_det, 0.4, 1.6))
	while drawn < cnt and tries < cnt * 5:
		tries += 1
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		if not Geometry2D.is_point_in_polygon(p, poly):
			continue
		var q := p + (dir.normalized() + Vector2(rng.randf_range(-0.2, 0.2), 0)) * _fh * rng.randf_range(0.08, 0.16)
		if not Geometry2D.is_point_in_polygon(q, poly):
			continue
		# 1.28.5: fio curvo que some na raiz e na ponta, no tom do cabelo naquele ponto (retas claras
		# de largura igual viravam riscos cinza sobre o cabelo preto)
		var light := rng.randf() < 0.45
		var base := _hair_col(p, 0.5, 0.5, 0.0)
		var dark_k := 1.0 - clampf(hair.get_luminance() * 2.5, 0.0, 1.0)
		var c := base.lightened(lerpf(0.2, 0.1, dark_k)) if light else base.darkened(0.35)
		var bend := (q - p).orthogonal() * rng.randf_range(-0.12, 0.12)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for j in 5:
			var t := float(j) / 4.0
			pts.append(p.lerp(q, t) + bend * sin(PI * t))
			cols.append(Color(c, (0.32 if light else 0.4) * sin(PI * minf(1.0, t * 1.15 + 0.05))))
		_r_polyline_colors(pts, cols, w * rng.randf_range(0.7, 1.0), true)
		drawn += 1


## Bola de cabelo (afro, coque, puff). `soft`: com a textura de fios, a borda some aos poucos
## para a franja de fios soltos (_fuzz_ring) fazer a silhueta.
func _blob(center: Vector2, rx: float, ry: float, gloss: float, lumpy: float, seed: float, soft: bool = false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var fade := soft and _s >= DETAIL_MIN
	var nb := 72 if fade and _s >= 140.0 else 36
	for i in nb:
		var a := TAU * i / nb
		var k := 1.0 + lumpy * (0.06 * sin(a * 9.0 + seed) + 0.04 * sin(a * 14.0 + seed * 2.0))
		pts.append(_cl(center + Vector2(cos(a) * rx, sin(a) * ry) * k))
	_blob_c = center
	_blob_r = maxf(rx, ry)
	_blob_m = _radial(center, pts, _rings(6), func(p: Vector2, t: float, _i: int) -> Color:
		var c := _hair_col(p, clampf(0.35 + t * 0.55, 0.0, 1.0), float(_i) / nb, gloss)
		return Color(c, 1.0 - 0.65 * smoothstep(0.84, 1.0, t)) if fade else c)
	if not fade:
		_rim(_blob_m, pts.size())
	return pts


## Textura de fios planos sobre a última bola de cabelo (_blob).
func _blob_detail(name: String, alpha: float = 1.0) -> void:
	if _s >= DETAIL_MIN and _blob_m.size() == 3:
		# Cabelo escuro: textura mais fraca (com o recorte claro da borda, virava purpurina cinza)
		var hk := lerpf(0.5, 1.0, clampf((_f["hair"] as Color).get_luminance() * 3.0, 0.0, 1.0))
		_detail(_blob_m, _planar_uvs(_blob_m[1], name, DETAIL_DENS, _detail_off(5)), name, alpha * hk)


func _front_piece(rng: RandomNumberGenerator, kind: String, hair: Color, gloss: float) -> void:
	var f := _f
	var hl: float = float(f["hairline"]) + float(_hs("hl", 0.0))
	var w := maxf(0.6, _s * 0.0036)
	match kind:
		"quiff", "pomp":
			# Volume que nasce na linha do cabelo e sobe para trás, puxado para o lado do risco
			var big := kind == "pomp"
			var sx := float(f["part_side"])
			var hh := (0.4 if big else 0.3) * float(_hs("ph", 1.0))
			var hl0 := float(f["hairline"])
			var pts := PackedVector2Array()
			# A base acompanha a linha do cabelo (um pouco para dentro dela), não uma régua na testa
			for i in 15:
				var t := float(i) / 14.0
				var u := lerpf(-0.64, 0.64, t)
				pts.append(_px(u, _hairline_v(u) - 0.11))
			# 1.48: volume largo e arredondado (o pico estreito virava uma barbatana clara e lisa)
			for i in 17:
				var t := float(i) / 16.0
				var u := lerpf(0.66, -0.66, t)
				var peak := 0.55 * _g(u + sx * 0.12, 0.62 * float(_hs("ph", 1.0))) + 0.45 * pow(sin(PI * t), 0.7)
				# (1.53: as pontas de cima nunca descem abaixo da base: dobrado, o polígono deixava uma
				# aresta reta e opaca atravessando a testa)
				var ty := minf(hl0 - 0.06 - hh * peak - 0.1 * sin(PI * t), _hairline_v(u) - 0.14)
				pts.append(_px(u * (1.0 + 0.04 * sin(PI * t)), ty))
			var clean := PackedVector2Array()
			for p in pts:
				clean.append(_cl(p))
			var cen := _px(-sx * 0.1, hl0 - 0.12 - hh * 0.4)
			var qm := _radial(cen, clean, _rings(5), func(p: Vector2, t: float, _i: int) -> Color:
				var q := _uv(p)
				var up := clampf((hl0 - q.y) / (hh + 0.2), 0.0, 1.0)
				var c := _hair_col(p, 0.35 + up * 0.6, float(_i) / 32.0, gloss + 0.06)
				# Borda some em toda a volta: a mecha se funde com a calota em vez de ter contorno
				# (1.53: a base, junto da testa, some mais cedo: com a linha do cabelo macia ela virava
				# uma prateleira reta por cima da calota)
				return Color(c, 1.0 - smoothstep(0.55 if _i >= 15 else 0.12, 1.0, t)))
			if _s >= DETAIL_MIN:
				_detail(qm, _planar_uvs(qm[1], "hair_str", DETAIL_DENS, _detail_off(11)), "hair_str", 0.42)
			_fiber_surface(qm, 0, hair, 0.34)
			_strands_in_poly(rng, clean, hair, Vector2(-sx * 0.25, -1.0), 44 if big else 36)
		"fringe", "crop":
			# Mechas que caem sobre a testa: duas fileiras de tufos curvos que se sobrepõem (a de trás
			# mais escura), pontas desencontradas e sombra suave embaixo (não um serrote de triângulos)
			var crop := kind == "crop"
			var shards := float(_hs("shards", 0.0))
			var top_y := hl - (0.287 if not crop else 0.213) * float(_hs("fc", 1.0))
			var sx := float(f["part_side"])
			# Sombra da franja na testa: degradê macio logo abaixo das pontas, sumindo nas bordas
			# (um traço grosso só virava uma faixa reta pintada na testa)
			for layer in 4:
				var sh := PackedVector2Array()
				var shc := PackedColorArray()
				for i in 14:
					var t := float(i) / 13.0
					sh.append(_px(lerpf(-0.62, 0.62, t), hl - 0.005 + layer * 0.012 + 0.02 * sin(PI * t)))
					shc.append(Color(0, 0, 0, 0.045 * (1.0 - layer * 0.22) * pow(sin(PI * t), 0.6)))
				_r_polyline_colors(sh, shc, _fh * 0.016, true)
			for row in 3:
				# 1.53: mais mechas e mais finas, em três fileiras (nove pontas largas pareciam vassoura)
				var tuft_count := (15 if not crop else 18) - row * 2
				for i in tuft_count:
					var t := (float(i) + 0.5 * row) / float(tuft_count - 1 + row)
					var u := lerpf(-0.648, 0.648, t) + rng.randf_range(-0.017, 0.017)
					var edge := pow(absf(u) / 0.72, 2.0)
					var group := sin(t * 17.0 + sx * 1.8)
					var tip_y := hl + rng.randf_range(-0.024, 0.025) - edge * 0.07 - row * 0.03 + (0.0 if crop else 0.044 * sin(PI * t)) + group * 0.028
					var clump := 0.59 * sin(21.0 * t + sx) + 0.41 * sin(39.0 * t + row * 0.4)
					tip_y += shards * (0.065 * clump + 0.019 * sin(83.0 * t)) * (1.0 - edge)
					var base := _px(u * 0.961, top_y - row * 0.046 + edge * 0.088 + 0.025 * sin(t * 13.0 + row))
					var sweep := (sx * (0.046 + 0.069 * shards * clump) + 0.021 * group) * (1.0 - 0.65 * edge)
					var tip := _px(u + sweep + rng.randf_range(-0.026, 0.026), tip_y)
					var tc := _hair_col(base.lerp(tip, 0.4), 0.8, t, gloss)
					tc = tc.darkened(0.06 * (2 - row))
					_tuft(base, tip, _fw * rng.randf_range(0.045, 0.065) * (0.85 if crop else 1.0), rng.randf_range(-0.2, 0.2) + sx * 0.08, tc, true)
		"locks", "braid_locks":
			_face_layers(hair, kind == "braid_locks")
		"part":
			# Risco de lado: abertura fina que segue a curva da cabeça, some para trás, com a sombra
			# do cabelo penteado por cima de um dos lados (antes era uma reta clara, parecia um fio solto)
			var pt := 0.5 + float(f["part_side"]) * float(_hs("part_at", 0.17))
			var gap := PackedVector2Array()
			var gapc := PackedColorArray()
			var shade := PackedVector2Array()
			var shadec := PackedColorArray()
			for i in 9:
				var t := float(i) / 8.0
				var ww := lerpf(0.06, 0.72, t)
				var a := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.45, 1.0, t))
				gap.append(_cl(_cap_pt(pt, ww)))
				gapc.append(Color(_skin.darkened(0.18).lerp(hair, 0.3), 0.42 * a))
				shade.append(_cl(_cap_pt(pt - float(f["part_side"]) * 0.012, ww)))
				shadec.append(Color(hair.darkened(0.45), 0.4 * a))
			_r_polyline_colors(shade, shadec, maxf(0.8, _s * 0.007), true)
			_r_polyline_colors(gap, gapc, maxf(0.5, _s * 0.0028), true)
		"design":
			var sx := float(f["part_side"])
			var lw := maxf(0.8, _s * 0.006)
			# Dois riscos ondulados na lateral, presos à calota (nunca fora do cabelo)
			for k in 2:
				var pts := PackedVector2Array()
				for i in 9:
					var t := float(i) / 8.0
					var tc := 0.14 + 0.14 * t
					pts.append(_cl(_cap_pt(tc if sx < 0.0 else 1.0 - tc, 0.3 + k * 0.24 + 0.1 * sin(PI * t * 2.0))))
				_r_polyline(pts, Color(_skin.lightened(0.05), 0.85), lw, true)
		"curtain":
			# Franja cortina: risco no meio e as duas metades abrindo para os lados
			for cs: float in [-1.0, 1.0]:
				_swoop(rng, hair, gloss, hl, false, cs)
		"side_fringe":
			_swoop(rng, hair, gloss, hl, false)
		"curtain":
			# Franja cortina: risco no meio e as duas metades abrindo para os lados
			for sx: float in [-1.0, 1.0]:
				_swoop(rng, hair, gloss, hl, false, sx)
		"edgar":
			# Franja reta e cortada rente, bem marcada na testa
			var lower := PackedVector2Array()
			var upper := PackedVector2Array()
			for i in 14:
				var t := float(i) / 13.0
				var u := lerpf(-0.74, 0.74, t)
				var vl := hl + 0.01 - 0.06 * pow(absf(u) / 0.74, 3.0) + 0.008 * sin(t * 40.0)
				lower.append(_px(u, vl))
				upper.append(_px(u * 1.02, vl - 0.24))
			_strip(lower, upper, 3, func(p: Vector2, t: float, ww: float) -> Color:
				var ec := _hair_col(p, 0.5 + ww * 0.45, t, gloss + 0.1)
				return Color(ec.darkened(0.06 * (1.0 - ww)), (0.55 + 0.45 * smoothstep(0.0, 0.25, ww)) * (1.0 - smoothstep(0.7, 1.0, ww) * 0.5 - smoothstep(0.85, 1.0, absf(t - 0.5) * 2.0) * 0.6)))
			for j in int(26 * clampf(_det, 0.3, 1.6)):
				var t := rng.randf()
				var i0 := mini(int(t * 13.0), 12)
				var a := lower[i0].lerp(lower[i0 + 1], t * 13.0 - i0)
				var b := upper[i0].lerp(upper[i0 + 1], t * 13.0 - i0)
				_r_line(_cl(a.lerp(b, rng.randf_range(0.0, 0.1))), _cl(a.lerp(b, rng.randf_range(0.6, 1.0))), Color(_hl(hair, 0.2) if j % 2 == 0 else hair.darkened(0.35), 0.35), w, true)
			_r_polyline(lower, Color(hair.darkened(0.3), 0.18), w, true)
			var sheen := PackedVector2Array()
			for i in range(2, 12):
				sheen.append(lower[i].lerp(upper[i], 0.62))
			_r_polyline(sheen, Color(_hl(hair, 0.45), 0.18), _fh * 0.03, true)
		"curl_fringe":
			# 1.48: cachos que caem na testa como molas soltas, de comprimentos desencontrados (as duas
			# fileiras de bolinhas iguais pareciam contas enfileiradas na testa)
			var cnt := int(clampf(14.0 * _det, 9.0, 18.0))
			var items: Array = []
			for i in cnt:
				items.append([(float(i) + rng.randf_range(0.1, 0.9)) / cnt, rng.randf(), rng.randf(), rng.randf() * TAU])
			# os mais curtos (de trás) primeiro, os compridos por cima
			items.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) < float(y[1]))
			for it: Array in items:
				var t := float(it[0])
				var fringe_width := 0.31 if int(_hs("sp", 0)) == 4 else 0.62
				var u := lerpf(-fringe_width, fringe_width, t)
				var edge := pow(absf(u) / fringe_width, 2.0)
				var v0 := _hairline_v(u) - 0.13
				var v1 := hl + lerpf(-0.067, 0.074, float(it[1])) - edge * 0.07 + 0.048 * sin(t * 15.0)
				var amp := _fw * lerpf(0.035, 0.068, float(it[2]))
				var path := PackedVector2Array()
				for j in 10:
					var k := float(j) / 9.0
					var sway := amp * sin(k * TAU * (0.94 + 0.38 * t) + float(it[3])) * minf(1.0, k * 1.6)
					path.append(_cl(_px(u + 0.03 * sin(k * 2.0 + float(it[3])), lerpf(v0, v1, k)) + Vector2(sway, 0.0)))
				var cc := _hair_col(path[5], 0.8, t, gloss)
				var shadow := PackedVector2Array()
				for q in path:
					shadow.append(q + Vector2(_fw * 0.012, _fh * 0.02))
				_r_polyline(shadow, Color(0, 0, 0, 0.1), _fw * 0.08, true)
				_loc_tube(path, _fw * lerpf(0.025, 0.045, float(it[2])), cc.darkened(0.04), false, float(it[3]), true)
		"top_knot":
			var bc := _px(0.05, -1.24 - float(_hs("tp", 0.1)) * 0.5)
			var br := _fw * 0.24
			var bp := _blob(bc, br, br * 0.85, 0.2, 0.2, 7.0)
			_strands_in_poly(rng, bp, hair, Vector2(0.4, -1), 8)
			_r_line(bc + Vector2(-br * 0.8, br * 0.75), bc + Vector2(br * 0.8, br * 0.8), Color(hair.darkened(0.5), 0.6), maxf(0.8, _s * 0.006), true)
		"shaved_part":
			# A navalha segue o couro sem ultrapassar a linha da testa.
			var side := float(f["part_side"])
			var razor := PackedVector2Array()
			for j in 11:
				var t := j * 0.1
				razor.append(_cl(_cap_pt(0.5 + side * (0.154 - 0.034 * t), lerpf(0.05, 0.82, t))))
			_fade_line(razor, Color(hair.darkened(0.51), 0.56), maxf(0.8, _fw * 0.065))
			_fade_line(razor, Color(_skin.lerp(hair, 0.14), 0.9), maxf(0.62, _fw * 0.032))
		"sponge":
			# Esponja: nozinhos crespos pequenos cobrindo o alto
			var n := int(46 * clampf(_det, 0.5, 1.5))
			for i in n:
				var t := rng.randf_range(0.1, 0.9)
				var ww := rng.randf_range(0.4, 0.98)
				var p := _cap_pt(t, ww)
				if _cap_alpha(p, ww) < 0.55:
					continue
				var r := _fw * rng.randf_range(0.035, 0.055)
				var bc := _hair_col(p, ww, t, 0.0)
				_r_circle(_cl(p + Vector2(r * 0.15, r * 0.25)), r, Color(hair.darkened(0.45), 0.7))
				_r_circle(_cl(p), r * 0.9, bc.darkened(0.08))
				_r_arc(_cl(p), r * 0.55, PI * 1.05, PI * 1.85, 6, Color(_hl(bc, 0.28), 0.6), maxf(0.6, _s * 0.0035), true)
		"side_fringe_long":
			_swoop(rng, hair, gloss, hl, true)
		"design_both":
			# Desenhos raspados nas duas laterais: três riscos em zigue-zague de cada lado
			var lw := maxf(1.0, _s * 0.008)
			for side: float in [-1.0, 1.0]:
				for k in 3:
					var pts := PackedVector2Array()
					for i in 9:
						var t := float(i) / 8.0
						var tc := 0.1 + 0.2 * t
						var ww := 0.28 + k * 0.2 + 0.07 * (1.0 if i % 2 == 0 else -1.0) * float(k != 1) + 0.05 * sin(PI * t * 2.0) * float(k == 1)
						pts.append(_cl(_cap_pt(tc if side < 0.0 else 1.0 - tc, ww)))
					_r_polyline(pts, Color(_skin.lightened(0.08), 0.9), lw, true)
		"halfmoon":
			# Tufo em meia-lua na frente, com o resto da cabeça raspado
			var hl0 := float(f["hairline"])
			var pts := PackedVector2Array()
			for i in 9:
				var u := lerpf(-0.3, 0.3, float(i) / 8.0)
				pts.append(_cl(_px(u, hl0 + 0.03 + 0.02 * sin(PI * float(i) / 8.0))))
			for i in 15:
				var a := float(i) / 14.0 * PI
				pts.append(_cl(_px(0.31 * cos(a), hl0 - 0.03 - 0.36 * pow(sin(a), 0.8))))
			var cen := _px(0.0, hl0 - 0.12)
			_rim(_radial(cen, pts, _rings(4), func(p: Vector2, t: float, _i: int) -> Color:
				var q := _uv(p)
				var up := clampf((hl0 - q.y) / 0.36, 0.0, 1.0)
				return Color(_hair_col(p, 0.3 + up * 0.55, float(_i) / 24.0, gloss + 0.1), 1.0 - smoothstep(0.8, 1.0, t) * 0.5)), pts.size(), 0.6)
			_strands_in_poly(rng, pts, hair, Vector2(0.0, -1.0), 26)
		"band":
			# Faixa de cabelo (elástico) atravessando o alto da cabeça, um pouco atrás da linha do cabelo
			var bcols := [Color("#EDEDED"), Color("#1B1B20"), Color("#B8202A"), Color("#2449A8")]
			var bc: Color = bcols[int(f["hair_seed"]) % bcols.size()]
			var lo := PackedVector2Array()
			var hi := PackedVector2Array()
			for i in 21:
				var t := lerpf(0.06, 0.94, float(i) / 20.0)
				lo.append(_cap_pt(t, 0.26))
				hi.append(_cap_pt(t, 0.46))
			_strip(lo, hi, 3, func(p: Vector2, t: float, ww: float) -> Color:
				var q := _uv(p)
				var lum := 0.8 + 0.25 * Vector2(q.x, q.y).normalized().dot(Vector2(-0.55, -0.83)) - 0.15 * absf(ww - 0.5)
				return Color(bc.lerp(Color.BLACK, clampf(1.0 - lum, 0.0, 0.6)) if lum < 1.0 else _hl(bc, lum - 1.0), 0.97 * smoothstep(0.0, 0.04, t) * (1.0 - smoothstep(0.96, 1.0, t))))
			_r_polyline(lo, Color(bc.darkened(0.45), 0.5), w, true)
			_r_polyline(hi, Color(bc.darkened(0.3), 0.4), w, true)
		"bunches":
			# Tufinhos trançados espetados, presos com elástico na base
			var hn := 6
			for i in hn:
				var t := lerpf(0.16, 0.84, float(i) / (hn - 1)) + rng.randf_range(-0.015, 0.015)
				var base := _cap_pt(t, 0.8)
				var out := (_cap_pt(t, 1.0) - _px(0.0, -0.2)).normalized()
				var ln := _fw * rng.randf_range(0.2, 0.28)
				var tip := base + out * ln
				var th := _fw * 0.09
				var bc := _hair_col(base, 0.8, t, 0.1)
				var segs := 4
				for k in segs:
					var a := base.lerp(tip, float(k) / segs)
					var b := base.lerp(tip, float(k + 1) / segs)
					var m := a.lerp(b, 0.5)
					var sz := th * lerpf(1.0, 0.6, float(k) / segs)
					_fill(_ellipse(_cl(m), sz, (b - a).length() * 0.6, 8), bc.darkened(0.1 + 0.1 * float(k % 2)))
					var side := (b - a).orthogonal().normalized() * sz * 0.7
					_r_line(_cl(a - side), _cl(b + side * 0.3), Color(_hl(bc, 0.3), 0.5), w, true)
				_r_circle(_cl(tip + out * th * 0.3), th * 0.45, bc.darkened(0.15))
				_r_line(_cl(base - out.orthogonal() * th * 0.9), _cl(base + out.orthogonal() * th * 0.9), Color("#1A1A1E"), maxf(1.0, _s * 0.008), true)
		"dutch":
			_cornrows(int(_hs("bn", 2)), hair)
		"twists", "locs_top":
			# Mechas curtas torcidas, caindo a partir do alto da cabeça
			# 1.48: mais mechas, mais finas e curtas, desenhadas de trás para a frente e caindo para a
			# testa e para os lados (as 34 compridas apontando para fora pareciam patas de aranha)
			var n := int(64 * clampf(_det, 0.5, 1.4))
			var th := _fw * (0.085 if kind == "twists" else 0.075)
			var items: Array = []
			for i in n:
				items.append([rng.randf_range(0.05, 0.95), rng.randf_range(0.35, 0.97), rng.randf(), rng.randf_range(-0.15, 0.15), rng.randf() * TAU])
			items.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) > float(y[1]))
			var hl_v := float(f["hairline"]) + 0.1
			for it: Array in items:
				var t := float(it[0])
				var ww := float(it[1])
				var base := _cap_pt(t, ww)
				var q := _uv(base)
				if _cap_alpha(base, ww) < 0.37:
					continue
				var side := smoothstep(0.35, 0.95, absf(q.x))
				var out := (base - _px(0.0, -0.3)).normalized()
				var dir := out.lerp(Vector2(0, 1), lerpf(0.77, 0.69, side)).normalized()
				var tip := base + dir * _fw * lerpf(0.132, 0.263, float(it[2])) * lerpf(1.0, 0.81, side)
				var tq := _uv(tip)
				if absf(tq.x) < 0.75 and tq.y > hl_v:
					tip = _px(tq.x, hl_v + (tq.y - hl_v) * 0.25)
				var bc := _hair_col(base, ww, t, 0.05)
				# 1.28.5: mecha torcida com volume e gomos em diagonal (antes um retângulo com riscos
				# claros por cima, que parecia hachura)
				var bend := (tip - base).orthogonal() * float(it[3])
				var path := PackedVector2Array()
				for j in 7:
					var u := float(j) / 6.0
					path.append(base.lerp(tip, u) + bend * sin(PI * u))
				if _hs("streak", 0.0) > 0.0 and float(it[2]) > 0.53:
					var tip_color := Color(String(_hs("tone", "#D4A472")))
					bc = bc.lerp(tip_color, float(_hs("streak", 0.0)) * 0.29)
				_loc_tube(path, th * 0.5, bc.darkened(0.1), kind == "twists", float(it[4]), true)


## Franja jogada de lado: nasce no risco (dentro do cabelo), cruza a testa numa curva e afina até a
## ponta; a longa desce até a sobrancelha do outro lado.
func _swoop(rng: RandomNumberGenerator, hair: Color, gloss: float, hl: float, long: bool, curtain: float = 0.0) -> void:
	# Mecha penteada de lado (ou as duas metades da franja cortina). Até a 1.23 era uma lâmina lisa,
	# mais brilhante e escura que o resto do cabelo, terminando em ponta: parecia uma folha colada
	# na testa. Agora tem a cor e o brilho da calota, fios por cima, a raiz some dentro do cabelo e
	# a ponta abre em tufos desencontrados.
	var sx := float(_f["part_side"])
	var w := maxf(0.6, _s * 0.0036)
	var p0 := Vector2(sx * 0.5, hl - 0.3)
	var p1 := Vector2(-sx * 0.1, hl - (0.16 if long else 0.15))
	var p2 := Vector2(-sx * (0.84 if long else 0.78), hl + (0.2 if long else 0.06))
	if curtain != 0.0:
		p0 = Vector2(curtain * 0.03, hl - 0.3)
		p1 = Vector2(curtain * 0.3, hl - 0.1)
		p2 = Vector2(curtain * 0.86, hl + 0.14)
	var n := 16
	var lower := PackedVector2Array()
	var upper := PackedVector2Array()
	var dirs := PackedVector2Array()
	for i in n:
		var t := float(i) / (n - 1)
		var c := p0.lerp(p1, t).lerp(p1.lerp(p2, t), t)
		var sweep := 0.058 if curtain == 0.0 else 0.047
		c.y += sin(PI * t) * (sweep + 0.024 * sin(TAU * t - 1.1))
		var d := (p1 - p0).lerp(p2 - p1, t).normalized()
		var nrm := Vector2(-d.y, d.x)
		if nrm.y < 0.0:
			nrm = -nrm
		# Afina menos: a ponta fica com corpo para abrir nos tufos.
		# 1.60: mecha larga na raiz, que sobe para dentro da calota (a tira estreita parecia uma
		# lâmina atravessada na testa)
		var th := lerpf(0.24 if long else 0.22, 0.06, pow(t, 1.2))
		lower.append(_px(c.x + nrm.x * th * 0.6, c.y + nrm.y * th * 0.6))
		upper.append(_px(c.x - nrm.x * th * 2.3, c.y - nrm.y * th * 2.3))
		dirs.append(d)
	# Sombra na testa, logo abaixo da mecha
	var sh := PackedVector2Array()
	for k in range(3, n - 1):
		sh.append(_cl(lower[k] + Vector2(0, _fh * 0.03)))
	_fade_line(sh, Color(0, 0, 0, 0.1), _fh * 0.045)
	# Mecha com volume (não uma placa brilhante): escura embaixo, brilho só numa faixa estreita e
	# borda de baixo que se desfaz na testa, sem a quina dura de "papel alumínio"
	_strip(lower, upper, 6, func(p: Vector2, t: float, ww: float) -> Color:
		var c := _hair_col(p, 0.8 + ww * 0.2, t, gloss * 0.5)
		var band := (0.066 + 0.038 * sin(ww * 23.0)) * _g(t - 0.58 + ww * 0.3, 0.17)
		c = c.darkened(0.16 * (1.0 - ww) * (1.0 - ww)).lightened(band)
		return Color(c, smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.82, 1.0, t) * 0.65) * lerpf(0.35, 1.0, smoothstep(0.0, 0.3, ww)) * (1.0 - smoothstep(0.6, 1.0, ww))))
	# A borda de baixo termina em pontas de mechas (fios agrupados), não numa curva lisa
	var tips := 7 if _s >= 90.0 else 4
	for j in tips:
		var k := clampi(int(lerpf(4.0, n - 2.0, (float(j) + rng.randf_range(0.1, 0.9)) / tips)), 1, n - 2)
		var base := lower[k].lerp(upper[k], 0.35)
		var dir := (lower[mini(k + 2, n - 1)] - lower[k]).normalized().lerp(Vector2(0, 1), 0.55).normalized()
		var tip := lower[k] + dir * _fh * rng.randf_range(0.035, 0.075)
		_tuft(base, tip, _fw * rng.randf_range(0.03, 0.05), rng.randf_range(-0.3, 0.3), _hair_col(tip, 0.8, float(k) / n, 0.0), true)
	for j in int(46 * clampf(_det, 0.3, 1.6)):
		var ww := rng.randf_range(0.04, 0.96)
		var pts := PackedVector2Array()
		var end := n - rng.randi_range(0, 4)
		for k in range(rng.randi_range(1, 4), end):
			var drift := (0.04 * sin(k * 0.55 + j) + 0.082 * sin(ww * 13.0 + k * 0.42)) * sin(PI * k / (n - 1.0))
			pts.append(_cl(lower[k].lerp(upper[k], ww + drift)))
		if pts.size() < 2:
			continue
		var lit := j % 4 == 0
		var c := _hl(hair, 0.22) if lit else hair.darkened(0.35)
		_fade_line(pts, Color(c, 0.36 if lit else 0.47), w * (0.57 if lit else 0.78))


## As tranças embutidas convergem para a coroa e deixam faixas finas
## de couro cabeludo entre elas. A cauda aparece atrás das orelhas.
func _cornrows(rows: int, hair: Color) -> void:
	var pitch := minf(0.78, 1.66 / rows)
	var feed := int(_hs("feed", 0))
	var fan := float(_hs("fan", 0.0))
	var gap := float(_hs("gap", 0.0))
	var dye := hair.lerp(_hair_col(_cap_pt(0.48, 0.42), 0.42, 0.48, 0.1), 0.47)
	var section := _fw * pitch
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f["hair_seed"]), "divisões"])
	for idx in rows * 2 - 1:
		var seam := idx % 2 == 1
		var width := _fw * minf(0.112, pitch * 0.398)
		if feed > 0:
			width *= 0.51 if (idx / 2 + feed) % 2 == 1 else 1.2
		# Fileiras da têmpora se estreitam em projeção frontal.
		var lane := (idx - rows + 1) * pitch * 0.5
		width *= 1.0 - 0.38 * lane * lane
		var x0 := clampf(lane * (1.0 - fan) + signf(lane) * gap, -0.837, 0.837)
		var y0 := _hairline_v(x0) + 0.005
		var path := PackedVector2Array()
		for j in 25:
			var t := j / 24.0
			# A mecha abre no alto do crânio e vira na direção da nuca.
			var u := lerpf(x0, lane * 1.057, t) + lane * sin(PI * t) * (0.22 if rows == 2 else 0.087)
			u += HairShape.lane_shift(_hair_style, t, lane) * (0.51 if rows == 2 else 0.91)
			u += 0.011 * sin(6.4 * t + lane * 2.3) * sin(PI * t)
			u = clampf(u, -0.922, 0.922)
			var top := -pow(maxf(0.0, 1.0 - pow(absf(u) / _skull_rx(0.85), SKULL_N)), 1.0 / SKULL_N)
			path.append(_cl(_px(u, lerpf(y0, top - 0.039, lerpf(sin(t * 1.38),t,0.57)))))
		if seam:
			var split := absf(lane) < 0.001 and (gap > 0.0 or rows == 2)
			var seam_w := maxf(0.51, _fw * (0.021 if split else 0.015))
			_fade_line(path, Color(dye.darkened(0.32), 0.29), seam_w * 2.31)
			_fade_line(path, Color(_skin.lerp(dye, 0.23), 0.61 if split else 0.49), seam_w)
			continue
		# As laterais do cabelo entram no trançado em pequenos feixes.
		# A origem de cada feixe fica junto ao couro, dentro da sua faixa.
		var depth := clampf(0.94 - 0.55 * fan, 0.55, 0.94)
		for dir: float in [-1.0, 1.0]:
			for k in (23 if rows <= 3 else 9):
				var ft := rng.randf_range(0.044, 0.961)
				var span := section * dir * rng.randf_range(0.14, 0.39)
				var pts := PackedVector2Array()
				var begin := clampi(int(ft * 17.0), 0, 17)
				for s in 7:
					var t := s / 6.0
					var point := path[begin + s]
					point.x += span * (1.0 - smoothstep(0.0, 1.0, t)) * depth
					pts.append(_cl(point))
				var strand := dye.lightened(0.22) if k % 3 == 0 else dye.darkened(0.33)
				_fade_line(pts, Color(strand, 0.32), maxf(0.37, _fw * rng.randf_range(0.006, 0.011)))
		_fade_line(path, Color(dye.darkened(0.49), 0.46), width * 2.17)
		_braid(path, width, dye)


## A cor é a mesma da raiz. A torção surge no reflexo e no sulco de
## cada mecha, sem recortar a silhueta em pontas a cada cruzamento.
func _braid(path: PackedVector2Array, half_w: float, dye: Color, taper: bool = false, chin: bool = false) -> void:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	var turns := clampi(roundi(total / maxf(1.0, half_w * 1.169)), 4, 28)
	var thread := Color(String(_hs("tone", "#D6A86A")))
	var n := turns * 9
	var pts := _resample(path, n + 1)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var twine := 0 if chin else int(_hs("twine", 0))
	for k in n + 1:
		var t := float(k) / n
		var dir := (pts[mini(n, k + 1)] - pts[maxi(k - 1, 0)]).normalized()
		var side := dir.orthogonal()
		var hw := half_w * (1.0 - 0.62 * smoothstep(0.2, 1.0, t) if taper else 0.2 + 0.78 * smoothstep(0.0, 0.56, t))
		if not taper:
			# O trançado rente é comprimido ao contornar a coroa. A
			# largura local fica abaixo do raio de curvatura da mecha.
			hw *= 1.0 - 0.39 * smoothstep(0.57,1.0,t)
			if k > 0 and k < n:
				var a := pts[k]-pts[k-1]
				var b := pts[k+1]-pts[k]
				var bend := a.normalized().distance_to(b.normalized())
				hw = minf(hw, 0.84 * a.length() / maxf(0.001,bend))
		var crease := 0.119 * cos(t * turns * TAU)
		left.append(pts[k] - side * hw * (0.88 + crease))
		right.append(pts[k] + side * hw * (0.88 - crease))
	var ink := dye.darkened(0.46 if taper else 0.46 - 0.187 * smoothstep(0.24,0.66,dye.get_luminance()))
	var gloss_col := dye.lightened(0.176 if dye.v < 0.38 else 0.249)
	_strip(left, right, 12 if half_w > 6.0 else 8, func(_p: Vector2, t: float, w: float) -> Color:
		var x := (w - 0.5) * 2.0
		var turn := t * turns + 0.062 * sin(t * 7.1) + 0.018 * sin(t * 19.0)
		var under := smoothstep(-0.16, 0.16, x + 0.14 * sin(TAU * turn))
		var phase := turn + 0.652 * absf(x) + 0.476 * under
		var band := 0.5 + 0.5 * cos(TAU * phase)
		# Fibras paralelas na crista e um sulco curto onde a mecha vira.
		band = clampf(band + 0.095 * sin(phase * TAU * 3.0 + x), 0.0, 1.0)
		var crest := 1.0 - 0.566 * pow(absf(x), 1.79)
		var light := (0.084 + pow(band, 1.71) * 0.916) * crest * (0.91 - x * 0.14)
		light *= 1.0 - 0.35 * _g(x + 0.13 * sin(turn * TAU), 0.11)
		# Os três feixes se cruzam. Dentro de cada um há uma
		# sequência de fios, com uma sombra estreita na costura.
		var strand := pow(absf(cos(TAU * phase * 1.97 + 0.53 * sin(TAU * turn))), 3.0)
		light *= 0.793 + 0.337 * strand
		var fiber := ink.lerp(gloss_col, light)
		# Ziguezague do trançado em volta do eixo de cada mecha. O
		# gomo de baixo escurece no cruzamento das três seções.
		var q := _uv(_p)
		var across := q.x + _turn * 0.54
		var shine := _g2(across + 0.379, q.y + 0.91, 0.473, 0.29)
		var lateral := smoothstep(0.43, 0.927, across) * (1.0 - smoothstep(-0.4, 0.8, q.y))
		fiber = fiber.darkened(0.183 * smoothstep(-0.02, 0.689, across) + 0.156 * (1.0 - crest))
		fiber = fiber.lerp(Color("#FFE4CC"), shine * light * 0.28)
		fiber = fiber.lerp(Color("#BAD6F3"), lateral * light * 0.278)
		if twine > 0 and x < 0.0:
			# A fita fina desaparece por baixo da trança e reaparece
			# junto à crista em vez de pintar um gomo inteiro.
			var ribbon := _g(x + 0.45 + 0.18 * sin(turn * TAU), 0.21)
			fiber = fiber.lerp(thread, ribbon * (0.23 + band * 0.56) * (0.51 if twine == 1 else 0.76))
		fiber.a = 1.0 if taper else (1.0 - 0.26 * x * x) * smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.78, 1.0, t))
		return fiber)
	if taper:
		var e := pts[n]
		var tip := (e - pts[n - 1]).normalized()
		_r_line(_cl(e - tip.orthogonal() * half_w * 0.4), _cl(e + tip.orthogonal() * half_w * 0.4), Color("#252427"), maxf(0.77, _s * 0.005), true)
		_tuft(e, e + tip * half_w * 1.4, half_w * 0.4, 0.1, dye)


## Um dread (ou trança) com volume: tubo com luz de cima à esquerda, bordas escuras, gomos ao longo
## e a ponta arredondada. `path` em pixels, `hw` é a meia largura.
func _loc_tube(path: PackedVector2Array, hw: float, col: Color, braided: bool, phase: float, loose: bool = false) -> void:
	var n := path.size()
	if n < 2:
		return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var total := 0.0
	for i in range(1, n):
		total += path[i].distance_to(path[i - 1])
	for i in n:
		var d := (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		var nrm := d.orthogonal()
		var t := float(i) / (n - 1)
		var w := hw * (1.0 + (0.0 if braided else 0.14 * sin(t * total / hw * 0.9 + phase) + 0.06 * sin(t * total / hw * 2.3 + phase * 2.0))) * lerpf(1.0, 0.75, smoothstep(0.6, 1.0, t))
		if loose:
			w *= 1.0 - 0.88 * smoothstep(0.43, 1.0, t)
		left.append(path[i] - nrm * w)
		right.append(path[i] + nrm * w)
	# Cabelo escuro clareia pouco (um cinza claro virava cano de plástico)
	var lite := col.lightened(0.07 + 0.2 * clampf(col.get_luminance() * 2.0, 0.0, 1.0))
	var dark := col.darkened(0.5)
	var bands := total / maxf(1.0, hw) * (0.75 if braided else 0.55)
	_strip(left, right, 4, func(_p: Vector2, t: float, w: float) -> Color:
		# luz vinda da esquerda: o lado esquerdo do tubo acende
		var cyl := 1.0 - pow(absf(w - 0.42) * 1.9, 2.0)
		var band := 0.5 + 0.5 * sin(t * bands * TAU + phase + (w - 0.5) * (2.4 if braided else 0.0))
		var c := dark.lerp(lite, clampf(cyl, 0.0, 1.0) * (0.75 + 0.25 * band))
		c = c.darkened((0.22 if braided else 0.12) * (1.0 - band))
		return Color(c, 0.97 * smoothstep(0.0, 0.3, t) if loose else 0.97))
	if loose:
		_fade_line(left, Color(lite, 0.33), maxf(0.44, hw * 0.24))
		return
	# Ponta arredondada
	var e := path[n - 1]
	_fill(_ellipse(_cl(e), hw * 0.72, hw * 0.72, 10), Color(col.darkened(0.2), 0.95))


## Bola de cabelo crespo (afro puff).
func _puff(rng: RandomNumberGenerator, hair: Color, cen: Vector2, r: float) -> void:
	var pts := _blob(cen, _fw * r, _fw * r * 0.82, 0.0, 1.0, float(int(_f["hair_seed"]) % 100), true)
	if _s >= DETAIL_MIN:
		_blob_detail("hair_afro")
		_fuzz_ring(cen, pts, 0.05, 0.09, func(p: Vector2) -> Color: return _hair_col(p, 0.9, 0.5, 0.0))
		return
	for i in int(220 * clampf(_det, 0.4, 1.6)):
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * _fw * r
		var p := cen + Vector2(cos(a), sin(a) * 0.82) * rr
		_r_circle(_cl(p), maxf(0.5, _s * rng.randf_range(0.003, 0.0055)), Color(_hl(hair, 0.2) if rng.randf() < 0.4 else hair.darkened(0.35), rng.randf_range(0.3, 0.6)))
	for i in 36:
		var a := TAU * i / 36.0
		var p := cen + Vector2(cos(a), sin(a) * 0.82) * _fw * r * 0.97
		_r_circle(_cl(p), _fw * r * 0.08, _hair_col(p, 0.9, float(i) / 36.0, 0.0))


## Uma risca cria comprimentos diferentes de cada lado. Na altura
## da bochecha a mecha sai do rosto e passa a cair junto ao pescoço.
func _face_layers(hair: Color, braid: bool) -> void:
	var length := float(_hs("lk", 1.0))
	var style := String(_hs("tx", "str"))
	var curly := style in ["curl", "coil"]
	var short := String(_hs("bk", "")) in ["pony", "bun", "bun_low", "dread_bun"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f["hair_seed"]), "camadas"])
	var count := 2 if braid else (4 if short or _s < 105.0 else 9)
	var streak := float(_hs("streak", 0.0))
	var color := Color(String(_hs("tone", "#D4A472")))
	for sx: float in [-1.0, 1.0]:
		var phase := rng.randf_range(-0.82, 0.82)
		var sweep := float(_f["part_side"]) * sx
		for i in count:
			var lane := (i + 0.5) / count
			var amp := (0.111 if curly else (0.096 if style == "wavy" else 0.041))
			var frame := float(_hs("frame", 0.0))
			var end := length * rng.randf_range(0.67, 1.27) + 0.091 * sweep
			if frame > 0.0:
				end *= 0.72 + lane * 0.35
				end += 0.092 * sweep * (1.0 - lane)
			var path := PackedVector2Array()
			var source := 0.53 + 0.073 * sweep + lane * 0.15
			var strands := 0.194 if short else 0.29
			var wave_phase := lane * 3.61 + phase
			for j in 25:
				var t := j / 24.0
				var v := lerpf(-0.91, end, t)
				var middle := smoothstep(-0.93, -0.25, v)
				var base := lerpf(source, 0.906 + 0.032 * sweep, middle)
				# Na altura dos olhos os fios se abrem em direção à orelha.
				base += _g(v, 0.34) * (0.06 if short else 0.087)
				var wave := amp * sin(wave_phase + t * (19.3 if curly else 9.72)) * middle
				wave += 0.035 * sin(t * 15.5 + phase + 2.1 * lane) * smoothstep(0.37, 0.93, t)
				var fan := (lane - 0.24) * strands * sin(t * 2.45)
				# A frente repousa na maçã e desce em direção à mandíbula.
				# A segunda camada cai por fora, seguindo a orelha.
				var drape := (0.094 + 0.136 * frame) * (1.0 - 0.7 * lane)
				var x := base + wave + fan - drape * smoothstep(0.12, 0.97, v) - 0.066 * sin(t * PI) * (1.0 - lane)
				x -= frame * 0.064 * (1.0 - lane) * sin(t * 7.6 + phase)
				x += 0.038 * sin(t * 5.7 + wave_phase) * middle
				path.append(_px(sx * x, v))
			var tone := hair.darkened(0.06 + 0.23 * lane)
			if braid:
				_braid(path, _fw * (0.071 if i == 0 else 0.055), tone, true)
			else:
				var edge := smoothstep(0.22, 1.0, lane)
				var panel := Color("#B6CDE7") if sx > 0.0 else Color("#FCE1C3")
				var light := hair.lerp(panel, rng.randf_range(0.14, 0.31) * (0.81 + 0.45 * edge))
				if i % 3 == 1:
					light = light.lerp(color, streak * 0.86)
					tone = tone.lerp(color, streak * 0.26)
				var radius := _fw * rng.randf_range(0.064, 0.139) * (0.51 if short else 1.0) * (1.0 - 0.18 * frame * lane)
				_flow_lock(path, radius, tone, light, wave_phase, i == 0)


## Fita curvada com raiz esfumada e ponta fina. As fibras seguem o eixo
## da mecha e as luzes interrompidas ficam no lado que recebe o refletor.
func _flow_lock(path: PackedVector2Array, radius: float, tint: Color, light: Color, phase: float, face_side: bool) -> void:
	var n := path.size()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var shadow := PackedVector2Array()
	for j in n:
		var t := float(j) / (n - 1)
		var d := (path[mini(n - 1, j + 1)] - path[maxi(0, j - 1)]).normalized()
		var normal := d.orthogonal()
		var profile := (0.68 + 0.33 * sin(t * 4.45 + 0.4)) * (1.0 - smoothstep(0.64, 1.0, t))
		var w := radius * (profile * (0.93 + 0.07 * sin(phase + t * 12.0)) + 0.032)
		left.append(_cl(path[j] - normal * w))
		right.append(_cl(path[j] + normal * w))
		if face_side:
			shadow.append(_cl(path[j] + Vector2(_fw * 0.016, _fh * 0.022)))
	if face_side:
		_fade_line(shadow, Color(_shadow_col, 0.21), maxf(0.55, radius * 1.3))
	var high := tint.lerp(light, 0.81)
	_strip(left, right, 5, func(_p: Vector2, t: float, w: float) -> Color:
		var line := w - 0.34 + 0.093 * sin(phase + t * 5.0)
		var m := 0.5 + 0.5 * cos(t * 14.0 + phase + w * 2.7)
		var c := tint.darkened(0.47 * (1.0 - m)).lerp(high, _g(line, 0.24) * (0.13 + 0.78 * m))
		var a := smoothstep(0.0, 0.29, t) * (1.0 - smoothstep(0.68, 1.0, t))
		c = c.lightened(0.043 * m * _g(w - 0.42, 0.24)).darkened(0.14 * (1.0 - smoothstep(0.0, 0.27, t)))
		return Color(c, a * (1.0 - 0.81 * pow(absf(w * 2.0 - 1.0), 3))))
	if _s < 106.0:
		return
	var strands := clampi(roundi(radius * 1.4), 2, 9)
	for k in strands:
		var stroke := PackedVector2Array()
		var ww := (k + 0.37) / strands
		for j in n:
			var t := float(j) / (n - 1)
			var noise := sin(phase + k * 5.2 + t * 7.0) * (0.055 + t * 0.16)
			var fray := Vector2(sin(phase + k) * 0.034, 0.055 * cos(k * 3.11 + phase)) * _fw
			stroke.append(_cl(left[j].lerp(right[j], ww + noise) + fray * t * t))
		var lit := k % 3 == 0
		# Reflexos interrompidos: só o trecho que faz a curva para o
		# refletor recebe luz; as pontas perdem o brilho gradualmente.
		var colors := PackedColorArray()
		for j in n:
			var t := float(j) / (n - 1)
			var band := 0.45 + 0.55 * pow(sin(phase + t * 6.7 + k * 0.13), 4.0)
			var opacity := smoothstep(0.015, 0.19, t) * (1.0 - smoothstep(0.52 + 0.1 * sin(k), 1.0, t))
			colors.append(Color(light if lit else tint.darkened(0.5), (0.59 * band if lit else 0.59) * opacity))
		_r_polyline_colors(stroke, colors, maxf(0.32, _fw * (0.007 if lit else 0.01)), true)


## Mechas curtas destacadas ao prender o cabelo. Nascem na têmpora e
## passam ao lado dos olhos, com o lado do risco um pouco mais solto.
func _temple_curls(hair: Color) -> void:
	var length := float(_hs("wisp", 0.0))
	if length <= 0.0 or _s < 64.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f["hair_seed"]), "têmporas"])
	var curl := String(_hs("tail", _hs("tx", ""))) in ["curl", "coil"]
	for sx: float in [-1.0, 1.0]:
		var edge := 0.78 + rng.randf_range(-0.036, 0.016)
		var start := _hairline_v(sx * edge) - 0.086
		var phase := rng.randf() * TAU
		for i in (3 if length > 0.66 else 2):
			var path := PackedVector2Array()
			var fall := length * rng.randf_range(0.58, 1.12) * (1.0 if i == 0 else 0.71)
			var amplitude := (0.067 if curl else 0.04) * sqrt(length)
			for j in 21:
				var t := j / 20.0
				var wave := sin(t * (15.0 if curl else 6.5) + phase + i * 0.69) * t
				var side := edge + i * 0.049 + 0.081 * sin(PI * t) + amplitude * wave
				path.append(_px(sx * side, start + fall * t))
			_flow_lock(path, _fw * (0.031 if i == 0 else 0.015), hair.darkened(0.08), _hl(hair, 0.32), phase + i, true)


## Fios da nuca sobem juntos até a amarração, depois abrem e voltam
## a se juntar pela gravidade. A massa fica atrás do pescoço.
func _ponytail(hair: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f["hair_seed"]), "rabo"])
	var kind := String(_hs("tail", _hs("tx", "wavy")))
	var curly := kind in ["curl", "coil"]
	var height := float(_hs("height", 0.58))
	var sx := -float(_f["part_side"])
	var dye := Color(String(_hs("tone", "#D59D62")))
	var count := 17 if curly else 13
	for i in count:
		var lane := (i + 0.5) / count
		var phase := lane * 5.2 + rng.randf_range(-0.56, 0.56)
		var hw := _fw * rng.randf_range(0.064, 0.123)
		var shade := hair.darkened(rng.randf_range(0.06, 0.37))
		var light := _hl(shade, 0.26)
		if i % 4 == 1:
			light = light.lerp(dye, float(_hs("streak", 0.0)) * 0.74)
		var bottom := 1.61 - 0.21 * height - rng.randf_range(0.0, 0.28)
		var path := PackedVector2Array()
		for j in 21:
			var t := j / 20.0
			var spread := smoothstep(0.0, 0.46, t)
			var wave := sin(t * (17.0 if curly else 7.8) + phase)
			var amp := 0.093 if curly else (0.015 if kind == "str" else 0.053)
			var center := 0.41 + 0.58 * spread + 0.18 * sin(PI * t) - 0.061 * t * t
			var g: Vector4 = _hs("growth",Vector4.ZERO)
			center += spread * (g.y * 0.11 * sin(t * PI) + 0.12 * g.x * t * t)
			var across := (lane - 0.5) * (0.49 if curly else 0.395)
			path.append(_px(sx * (center + (across + wave * amp) * spread), lerpf(-0.06 - height * 0.74, bottom, t)))
		_flow_lock(path, hw, shade, light, phase, false)


## A mecha enrolada cruza o coque por cima e volta por baixo.
func _rolled_bun(center: Vector2, radius: float, hair: Color, phase: float) -> void:
	var kind := String(_hs("knot", "sleek"))
	var spread := 0.23 if kind == "loose" else 0.09
	_blob(center, radius, radius * 0.83, 0.19, spread, phase)
	for i in 11:
		var arc := PackedVector2Array()
		var turn := (i + 0.5) / 11.0
		var ang := turn * TAU + phase
		for j in 13:
			var t := j / 12.0
			var a := ang + t * 2.43
			var r := (0.39 + 0.565 * sin(PI * t)) * radius
			if kind == "loose":
				r *= 1.0 + 0.16 * sin(t * 8.0 + ang)
			arc.append(center + Vector2(cos(a), sin(a) * 0.83) * r)
		var tint := hair.darkened(0.16 + 0.12 * cos(ang))
		if kind == "woven" and i % 3 == 0:
			_braid(arc, radius * 0.162, tint)
		else:
			_flow_lock(arc, radius * 0.19, tint, _hl(hair, 0.34), ang, false)


func _back_hair(rng: RandomNumberGenerator) -> void:
	var f := _f
	if int(f["style"]) == FaceGen.H_BALD:
		return
	var hair: Color = f["hair"]
	var gloss: float = float(_hs("gl", 0.0))
	var back_dark := hair.darkened(0.25)
	# As pontas das boxeadoras começam sob as orelhas, atrás da cabeça.
	# Da frente só aparecem quando a mandíbula deixa a trança à vista.
	var rows := int(_hs("bn", 0))
	if rows in [1, 2] and String(_hs("bk", "")) == "" and float(_hs("tl", 1.0)) > 0.0:
		for i in rows:
			var sx := -1.0 if i == 0 else 1.0
			var tail := PackedVector2Array()
			for j in 17:
				var q := j / 16.0
				var root := 0.48 + 0.35 * smoothstep(0.0, 0.5, q)
				var x := root + 0.101 * sin(PI * q * 1.55 + sx * 0.48)
				tail.append(_px(sx * x, lerpf(-0.21, 1.53 * float(_hs("tl", 1.0)), q)))
			_braid(tail, _fw * (0.139 if rows == 1 else 0.102), hair.darkened(0.09), true)
	match String(_hs("bk", "")):
		"long", "long_short", "curly_long", "mullet":
			var kind := String(_hs("bk", ""))
			var bottom := 1.3 if kind == "long" else (0.85 if kind == "long_short" else (1.35 if kind == "curly_long" else 1.1))
			var width: float = (1.16 if kind != "curly_long" else 1.42) * float(f.get("hair_volume", 1.0)) * float(f["forehead"])
			width = maxf(width, float(f["cheek_w"]) * 1.08)
			if kind == "mullet":
				# Mullet: de frente só aparece atrás do pescoço e abaixo das orelhas, não em volta
				# do rosto inteiro como um capuz
				width = 0.98
			var pts := PackedVector2Array()
			for i in 30:
				var a := PI + PI * i / 29.0
				# A nuca fica sob a mesma coroa da frente, sem segunda cúpula.
				var crown := 1.01+(float(_hs("tp",0.08))+0.07)*(0.85+float(f["vol"])*0.3)
				pts.append(_px(cos(a)*width,sin(a)*(crown-0.22)-0.22))
			var curls: bool = kind == "curly_long" or (kind == "mullet" and _hs("tx", "") == "curl")
			var lumpy := 1.0 if curls else 0.0
			var xb := width * (0.76 if kind == "mullet" else 0.78)
			for i in 12:
				var t := float(i + 1) / 12.0
				var v := lerpf(-0.3, bottom, t)
				var wd := width * (1.0 + 0.07 * sin(PI * t)) - (width - xb) * t * t + lumpy * 0.06 * sin(t * 12.0)
				pts.append(_px(wd, v))
			for i in 9:
				var t := float(i + 1) / 10.0
				pts.append(_px(lerpf(xb, -xb, t), bottom + 0.07 * sin(PI * t) + rng.randf_range(-0.03, 0.03)))
			for i in 12:
				var t := 1.0 - float(i) / 12.0
				var v := lerpf(-0.3, bottom, t)
				var wd := width * (1.0 + 0.07 * sin(PI * t)) - (width - xb) * t * t + lumpy * 0.06 * sin(t * 12.0 + 1.0)
				pts.append(_px(-wd, v))
			var clean := PackedVector2Array()
			for p in pts:
				clean.append(_cl(p))
			var lm := _radial(_hc + Vector2(0, _fh * 0.4), clean, _rings(6), func(p: Vector2, t: float, i: int) -> Color:
				var c := _hair_col(p, 0.6, float(i) / 60.0, gloss).darkened(0.25)
				return c.darkened(0.15 * t))
			_rim(lm, clean.size())
			if _s >= DETAIL_MIN:
				var ln_tex := "hair_ringlets" if curls else "hair_long"
				_detail(lm, _planar_uvs(lm[1], ln_tex, DETAIL_DENS, _detail_off(6)), ln_tex, 0.32)
				_fiber_surface(lm, 2 if curls else 1, hair, 0.4)
			# Mechas compartilham fluxo, mas diferem na curvatura e no afunilamento.
			for strand_id in 34:
				var u := lerpf(-width,width,(float(strand_id)+0.5)/34.0)
				var start := rng.randf_range(-0.32,0.08)
				var end := bottom-rng.randf_range(0.015,0.16)
				var lock := PackedVector2Array()
				var tones := PackedColorArray()
				var phase := float(strand_id)*0.7
				for knot in 15:
					var t := float(knot)/14.0
					var wave := (0.055 if curls else 0.018)*sin(t*9.0+phase)*sin(PI*t)
					var x := u*(1.0-0.16*t*t)+wave
					lock.append(_cl(_px(x,lerpf(start,end,t))))
					var shine := sin(PI*t)*sin(PI*t)*0.065
					tones.append(Color(_hl(hair, shine).darkened(0.06),0.3*sin(PI*t)))
				_r_polyline_colors(lock,tones,maxf(0.65,_fw*0.025),true)
			if kind == "curly_long":
				# 1.53: cachos só dentro da massa de cabelo, com sombra embaixo e brilho em cima
				# (antes eram argolas claras soltas, inclusive fora do cabelo, perto do pescoço).
				for i in int(90 * clampf(_det, 0.4, 1.6)):
					var p := _cl(_px(rng.randf_range(-width, width) * 0.94, rng.randf_range(-0.2, bottom - 0.08)))
					var r := _fw * rng.randf_range(0.035, 0.06)
					if not Geometry2D.is_point_in_polygon(p, clean):
						continue
					var a0 := PI * 0.85 + rng.randf_range(-0.5, 0.5)
					var wl := maxf(0.6, _s * 0.0035)
					_r_arc(p + Vector2(0, r * 0.25), r, a0 - PI * 0.9, a0, 7, Color(hair.darkened(0.45), 0.3), wl * 1.3, true)
					_r_arc(p, r * 0.9, a0, a0 + PI * 0.8, 7, Color(_hl(hair, 0.14), 0.24), wl, true)
			else:
				for i in int(50 * clampf(_det, 0.4, 1.6)):
					var x := rng.randf_range(-width, width)
					var a := _px(x, rng.randf_range(-0.1, 0.4))
					var b := _px(x * 1.05 + rng.randf_range(-0.05, 0.05), bottom - rng.randf_range(0.0, 0.2))
					var strand := PackedVector2Array()
					for knot in 9:
						var t := float(knot) / 8.0
						strand.append(_cl(a.lerp(b, t) + Vector2(_fw * 0.025 * sin(t * 5.0 + x) * t, 0)))
					_r_polyline(strand, Color(_hl(hair, 0.1) if rng.randf() < 0.5 else back_dark.darkened(0.12), 0.23), maxf(0.5, _s * 0.0022), true)
		"afro":
			var r := (1.5 + float(f["vol"]) * 0.2) * float(_hs("ar", 1.0))
			# 1.48: a bola cobre a calota inteira (antes a calota passava por cima dela como um balde)
			var vk := 0.85 + float(f["vol"]) * 0.3
			var top_v := 1.03 + (float(_hs("tp", 0.5)) + 0.07) * vk * float(f.get("hair_volume", 1.0)) * float(_hs("ar", 1.0))
			var side_u := float(f["cheek_w"]) * 1.035 + (float(_hs("sd", 0.4)) + 0.035) * vk * 0.9
			r = maxf(r, side_u * 1.08)
			var ry_v := (top_v * 1.02 + 0.3) * 0.5
			var cen := _px(0.0, 0.3 - ry_v)
			var pts := _blob(cen, _fw * r, _fh * ry_v, 0.0, 1.0, float(int(f["hair_seed"]) % 100), true)
			if _s >= DETAIL_MIN:
				_blob_detail("hair_afro")
				_fuzz_ring(cen, pts, 0.04, 0.07, func(p: Vector2) -> Color: return _hair_col(p, 0.9, 0.5, 0.0))
				return
			for i in int(300 * clampf(_det, 0.4, 1.6)):
				var a := rng.randf() * TAU
				var rr := sqrt(rng.randf()) * _fw * r
				var p := cen + Vector2(cos(a), sin(a) * 0.95) * rr
				_r_circle(_cl(p), maxf(0.5, _s * rng.randf_range(0.003, 0.006)), Color(_hl(hair, 0.2) if rng.randf() < 0.4 else hair.darkened(0.35), rng.randf_range(0.3, 0.6)))
			for i in 48:
				var a := TAU * i / 48.0
				var p := cen + Vector2(cos(a), sin(a) * 0.95) * _fw * r * 0.98
				_r_circle(_cl(p), _fw * r * 0.07, _hair_col(p, 0.9, float(i) / 48.0, 0.0))
		"afro_curl":
			# Cabeleira cacheada gigante: bola de cachos grandes que desce até a altura do queixo
			var r := (1.4 + float(f["vol"]) * 0.15) * float(_hs("ar", 1.0))
			var cen := _px(0.0, -0.2)
			var ry := r * 1.0
			var cpts := _blob(cen, _fw * r, _fw * ry, 0.0, 0.5, float(int(f["hair_seed"]) % 100), true)
			_blob_detail("hair_ringlets")
			if _s >= DETAIL_MIN:
				_fuzz_ring(cen, cpts, 0.04, 0.08, func(p: Vector2) -> Color: return _hair_col(p, 0.9, 0.5, 0.0).darkened(0.1))
			for i in int(160 * clampf(_det, 0.4, 1.6)):
				var a := rng.randf() * TAU
				var rr := sqrt(rng.randf()) * 0.97
				var p := cen + Vector2(cos(a) * _fw * r, sin(a) * _fw * ry) * rr
				var cr := _fw * rng.randf_range(0.07, 0.11)
				var bc := _hair_col(p, 0.35 + 0.6 * rr, float(i) / 160.0, 0.0).darkened(0.18)
				_fill(_ellipse(_cl(p + Vector2(cr * 0.15, cr * 0.3)), cr, cr * 0.85, 10), Color(hair.darkened(0.55), 0.25))
				_fill(_ellipse(_cl(p), cr * 0.92, cr * 0.8, 10), Color(bc, 0.92))
				var a0 := rng.randf() * TAU
				_r_arc(_cl(p), cr * 0.58, PI * 1.05 + a0 * 0.2, PI * 1.8 + a0 * 0.2, 6, Color(_hl(bc, 0.28), 0.45), maxf(0.7, _s * 0.004), true)
				if rng.randf() < 0.5:
					_r_arc(_cl(p), cr * 0.3, a0, a0 + PI, 5, Color(hair.darkened(0.4), 0.4), maxf(0.6, _s * 0.0035), true)
			for i in 44:
				var a := TAU * i / 44.0
				var p := cen + Vector2(cos(a) * _fw * r, sin(a) * _fw * ry) * 0.97
				var cr := _fw * rng.randf_range(0.08, 0.12)
				var bc := _hair_col(p, 0.9, float(i) / 44.0, 0.0).darkened(0.2)
				_fill(_ellipse(_cl(p), cr, cr * 0.85, 10), bc)
				_r_arc(_cl(p), cr * 0.55, PI * 1.1, PI * 1.8, 6, Color(_hl(bc, 0.25), 0.45), maxf(0.7, _s * 0.004), true)
		"rattail":
			# Rabinho trançado fino que desce da nuca por cima do ombro
			var pts := PackedVector2Array()
			for i in 9:
				var t := float(i) / 8.0
				pts.append(_px(0.62 + 0.3 * t + 0.04 * sin(t * PI), 0.35 + 0.85 * t))
			var th := _fw * 0.07
			var w := maxf(0.7, _s * 0.004)
			for k in 8:
				var a := pts[k]
				var b := pts[k + 1]
				var m := a.lerp(b, 0.5)
				var sz := th * lerpf(1.0, 0.65, float(k) / 8.0)
				var bc := _hair_col(m, 0.6, float(k) / 8.0, gloss).darkened(0.15 + 0.1 * float(k % 2))
				_fill(_ellipse(_cl(m), sz, (b - a).length() * 0.62, 8), bc)
				var side := (b - a).orthogonal().normalized() * sz * 0.7 * (1.0 if k % 2 == 0 else -1.0)
				_r_line(_cl(a - side), _cl(b + side * 0.3), Color(_hl(bc, 0.3), 0.5), w, true)
			var end := pts[8]
			_r_line(_cl(end + Vector2(-th * 0.6, 0)), _cl(end + Vector2(th * 0.6, 0)), Color("#1A1A1E"), maxf(1.0, _s * 0.008), true)
			for i in 4:
				var x := lerpf(-0.5, 0.5, i / 3.0) * th
				_r_line(_cl(end), _cl(end + Vector2(x, _fh * 0.07)), Color(hair.darkened(0.1), 0.7), w, true)
		"dreads", "braids":
			# 1.28.5: dreads e tranças com volume (antes eram bastões retos e iguais, cortados no
			# queixo). Cada uma sai da lateral da cabeça, cai em curva até os ombros e tem gomos.
			var braids := String(_hs("bk", "")) == "braids"
			var n := 16 if braids else 13
			for i in n:
				var a := (float(i) + rng.randf_range(-0.3, 0.3)) / (n - 1)
				var sx := -1.0 if a < 0.5 else 1.0
				var k := absf(a - 0.5) * 2.0
				var p0 := _px(sx * (0.35 + 0.55 * k), -0.92 + 0.5 * k)
				var p1 := _px(sx * (0.98 + 0.12 * k), -0.1 + 0.15 * k)
				var p2 := _px(sx * (1.08 + 0.2 * k) + rng.randf_range(-0.06, 0.06), 0.8)
				var p3 := _px(sx * (1.2 + 0.4 * k) + rng.randf_range(-0.1, 0.1), rng.randf_range(1.35, 1.9))
				var path := PackedVector2Array()
				for j in 13:
					var u := float(j) / 12.0
					var a1 := p0.lerp(p1, u).lerp(p1.lerp(p2, u), u)
					var a2 := p1.lerp(p2, u).lerp(p2.lerp(p3, u), u)
					path.append(a1.lerp(a2, u))
				var lc := back_dark.darkened(rng.randf_range(0.0, 0.15)).lerp(hair, 0.35)
				_loc_tube(path, _fw * (0.065 if braids else 0.085) * rng.randf_range(0.85, 1.15), lc, braids, rng.randf() * TAU)
		"dread_bun":
			# Dreads presas num coque grande no alto
			var bc := _px(0.02, -1.2)
			var br := _fw * 0.46
			var bp := _blob(bc, br, br * 0.78, 0.1, 0.5, 9.0)
			for i in 10:
				var a0 := rng.randf() * TAU
				var rr := br * rng.randf_range(0.3, 0.85)
				var pts := PackedVector2Array()
				for j in 7:
					var a := a0 + j * 0.35
					pts.append(_cl(bc + Vector2(cos(a) * rr, sin(a) * rr * 0.75)))
				_r_polyline(pts, Color(hair.darkened(rng.randf_range(0.1, 0.35)), 0.8), _fw * 0.07, true)
				_r_polyline(pts, Color(_hl(hair, 0.2), 0.3), _fw * 0.02, true)
			# pontas soltas caindo atrás
			for i in 6:
				var x := lerpf(-0.5, 0.5, i / 5.0)
				_r_line(_cl(_px(x, -1.05)), _cl(_px(x * 1.5, -0.55 + rng.randf_range(0.0, 0.2))), back_dark, _fw * 0.075, true)
		"puff", "puffs2":
			# Afro puff: bola de cabelo crespo no alto, atrás (ou duas, uma de cada lado)
			var two := String(_hs("bk", "")) == "puffs2"
			for side: float in ([-1.0, 1.0] if two else [0.0]):
				if String(_hs("knot", "")) == "woven":
					_rolled_bun(_px(side * 0.65, -0.96), 0.33 * _fw, hair, side)
				else:
					_puff(rng, hair, _px(side * 0.78, -1.02 if two else -1.18), (0.44 if two else 0.62) + float(f["vol"]) * 0.08)
		"bun_low":
			_rolled_bun(_px(-float(f["part_side"]) * 0.65, 0.65), _fw * 0.34, hair, 0.4)
		"bun", "knot":
			var knot := String(_hs("bk", "")) == "knot"
			var big := String(_hs("knot", "")) == "loose"
			var radius := _fw * (0.28 if knot else (0.49 if big else 0.398))
			_rolled_bun(_px(0.032 * float(f["part_side"]), -1.15), radius, hair, 0.61)
		"pony":
			_ponytail(hair)


func _scalp_shine() -> void:
	# Brilho macio do couro cabeludo: duas elipses chapadas viravam um adesivo oval no alto da cabeça
	var p := _px(-0.22, -0.78)
	var dk := clampf(float(_f["skin_i"]) / 9.0, 0.0, 1.0)
	_soft_spot(p, _fw * 0.42, _fh * 0.17, Color(1, 0.97, 0.92, 0.09 + 0.05 * dk))
	_soft_spot(p + Vector2(-_fw * 0.03, -_fh * 0.01), _fw * 0.16, _fh * 0.06, Color(1, 1, 1, 0.07 + 0.04 * dk))


func _accessories() -> void:
	var f := _f
	if bool(f["headband"]):
		var hy := float(f["hairline"]) - 0.02
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		# 1.60: elástico fino e escuro, que some para trás da cabeça (a barra branca de ponta reta
		# parecia um esparadrapo na testa)
		var hb := Color("#1B1B20").lerp(trim_color, 0.3)
		for i in 13:
			var t := float(i) / 12.0
			var u := lerpf(-1.04, 1.04, t)
			pts.append(_cl(_px(u, hy - 0.03 - 0.06 * sin(PI * t))))
			cols.append(Color(hb.lightened(0.16 * sin(PI * t) * (1.0 - t)), pow(sin(PI * t), 0.25)))
		for i in range(12, -1, -1):
			var t := float(i) / 12.0
			var u := lerpf(-1.04, 1.04, t)
			pts.append(_cl(_px(u, hy + 0.035 - 0.06 * sin(PI * t))))
			cols.append(Color(hb.darkened(0.2 + 0.15 * t), pow(sin(PI * t), 0.25)))
		_poly_colors(pts, cols)


# ---------------------------------------------------------------------------
# Desenho gravado
# ---------------------------------------------------------------------------

## Projeção da cabeça ao redor da cervical. Orelhas recuam, o nariz avança e o
## olho do lado distante encurta. O mapa é montado uma vez, antes de gravar as camadas.
func _build_projection() -> void:
	# Uma pequena rotação destaca o perfil na foto de ficha. Os
	# extremos manuais permanecem em ±16,1 graus. No BodyView
	# a rotação é feita pelo corpo, portanto a cabeça sai neutra.
	var turn := float(_f.portrait_turn)
	_turn = deg_to_rad(16.1 * turn * (1.0 + 0.368 * (1.0 - turn * turn))) if not head_only else 0.0
	_roll = deg_to_rad(3.62 * float(_f.portrait_roll)) if not head_only else 0.0
	var pitch := deg_to_rad(7.0 * float(_f.portrait_pitch)) if not head_only else 0.0
	var nod := sin(pitch)
	var smile := clampf(float(_f.smile), -0.6, 1.0)
	var smirk := float(_f.get("smirk", 0.0))
	var lateral := float(_f.get("jaw_shift", 0.0))
	var malar := float(_f.get("malar_tilt", 0.0))
	var chin := float(_f.get("chin_advance", 0.0))
	var root := float(_f.get("nose_root", 0.0))
	var set_back := float(_f.get("orbital_set", 0.0))
	_projection.resize(PROJ_COLS * PROJ_ROWS)
	var cs := cos(_turn)
	var sn := sin(_turn)
	# 3.82: o molde medido na foto do atleta entra antes de girar a cabeça.
	var mould := String(look.get("molde", ""))
	if not FaceMould.has(mould):
		mould = ""
	for j in PROJ_ROWS:
		var v := lerpf(-1.8, 1.7, float(j) / (PROJ_ROWS - 1))
		var hw := _hw(clampf(v, 0, 1)) if v > 0.0 else _skull_rx(clampf(-v, 0, 1))
		for i in PROJ_COLS:
			var u := lerpf(-1.7, 1.7, float(i) / (PROJ_COLS - 1))
			var side := u / maxf(0.6, hw)
			# A face anterior da órbita é quase plana. Rodar os olhos
			# sobre a elipse do crânio alargava um deles e afinava o outro.
			# A profundidade volta à curva da têmpora depois do canto externo.
			var depth := exp(-0.718 * side * side - 0.326 * v * v)
			var orbit := 1.0 - smoothstep(_EW * 0.88, _EW + 0.18, absf(absf(u) - _X))
			orbit *= 1.0 - smoothstep(0.07, 0.275, absf(v - _E))
			var plane := 0.816 + set_back - 0.147 * (absf(u) - _X)
			depth = lerpf(depth, plane, 0.89 * orbit)
			depth += (0.16 + 0.184 * float(_f["nose_tip"])) * _g2(u - _ND, v - _N + 0.04, _NW * 1.23, 0.214)
			depth += 0.079 * _g2(u, v - _M, _MW * 1.46, 0.165)
			depth += root * _g2(u, v - _E, 0.185, 0.145)
			depth += (0.141 + chin) * _g2(u, v - 0.878, 0.319, 0.174)
			var source := Vector2(u * _fw, v * _fh)
			# A maçã sobe com o canto da boca e comprime a pálpebra inferior.
			# A projeção desloca mais a ponta do nariz que as órbitas e orelhas.
			var cheek := _g2(absf(u) - 0.49, v - (_E + float(_f.get("malar_height", 0.16)) + 0.085), 0.29, 0.205)
			depth += 0.072 * float(_f.get("cheek_pad", 1.0)) * cheek
			var lift := (smile + smirk * signf(u) * 0.55) * cheek
			var z := (depth - 0.36) * cs - u * sn
			# A mandíbula pode fechar levemente fora do eixo. A mesma
			# projeção move a textura da pele, os pelos e as sombras.
			var shift := lateral * smoothstep(0.29, 0.925, v) * (1.0 - smoothstep(0.96, 1.29, absf(side)))
			var elevate := (0.046 * lift + malar * signf(u) * cheek) * (1.0 - 0.77 * orbit)
			var posed := Vector2((u * cs + sn * (depth - 0.36) + u * 0.047 * lift + shift) * _fw,
				(v * cos(pitch) - elevate) * _fh + nod * z * _fw).rotated(_roll)
			if mould != "":
				var off := FaceMould.shift(mould, u, v)
				posed += Vector2(off.x * cs * _fw, off.y * _fh).rotated(_roll)
			_projection[j * PROJ_COLS + i] = posed - source


func _project_head(p: Vector2) -> Vector2:
	var q := _uv(p)
	var x := clampf((q.x + 1.7) * ((PROJ_COLS - 1) / 3.4), 0.0, PROJ_COLS - 1.001)
	var y := clampf((q.y + 1.8) * ((PROJ_ROWS - 1) / 3.5), 0.0, PROJ_ROWS - 1.001)
	var ix := int(x)
	var iy := int(y)
	var i := iy * PROJ_COLS + ix
	return p + _projection[i].lerp(_projection[i+1], x-ix).lerp(_projection[i+PROJ_COLS].lerp(_projection[i+PROJ_COLS+1], x-ix), y-iy)


func _project_points(points: PackedVector2Array) -> PackedVector2Array:
	if not _projecting:
		return points
	var result := PackedVector2Array()
	result.resize(points.size())
	for i in points.size():
		result[i] = _project_head(points[i])
	return result


func _r_line(a: Vector2, b: Vector2, col: Color, w: float = -1.0, aa: bool = false) -> void:
	if _projecting:
		a = _project_head(a)
		b = _project_head(b)
	if not _silent:
		draw_line(a, b, col, w, aa)
	if _recording:
		_rec.append([0, a, b, col, w, aa])


func _r_polyline(pts: PackedVector2Array, col: Color, w: float = -1.0, aa: bool = false) -> void:
	pts = _project_points(pts)
	if not _silent:
		draw_polyline(pts, col, w, aa)
	if _recording:
		_rec.append([1, pts, col, w, aa])


func _r_polyline_colors(pts: PackedVector2Array, cols: PackedColorArray, w: float = -1.0, aa: bool = false) -> void:
	pts = _project_points(pts)
	if not _silent:
		draw_polyline_colors(pts, cols, w, aa)
	if _recording:
		_rec.append([2, pts, cols, w, aa])


func _r_circle(p: Vector2, r: float, col: Color) -> void:
	if _projecting:
		p = _project_head(p)
	if not _silent:
		draw_circle(p, r, col, true, -1.0, true)
	if _recording:
		_rec.append([3, p, r, col])


func _r_arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w: float = -1.0, aa: bool = false) -> void:
	if _projecting:
		c = _project_head(c)
	if not _silent:
		draw_arc(c, r, a0, a1, n, col, w, aa)
	if _recording:
		_rec.append([4, c, r, a0, a1, n, col, w, aa])


func _r_polygon(pts: PackedVector2Array, cols: PackedColorArray) -> void:
	pts = _project_points(pts)
	if not _silent:
		draw_polygon(pts, cols)
	if _recording:
		_rec.append([5, pts, cols])


func _r_colored_polygon(pts: PackedVector2Array, col: Color, uvs: PackedVector2Array = PackedVector2Array(), tex: Texture2D = null) -> void:
	pts = _project_points(pts)
	if not _silent:
		draw_colored_polygon(pts, col, uvs, tex)
	if _recording:
		_rec.append([6, pts, col, uvs, tex])


func _r_string(font: Font, pos: Vector2, text: String, fs: int, col: Color) -> void:
	if not _silent:
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	if _recording:
		_rec.append([8, font, pos, text, fs, col])


func _r_tri(idx: PackedInt32Array, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	pts = _project_points(pts)
	if not _silent:
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)
	if _recording:
		_rec.append([7, idx, pts, cols])


func _r_tex_tri(idx: PackedInt32Array, pts: PackedVector2Array, cols: PackedColorArray, uvs: PackedVector2Array, tex: Texture2D) -> void:
	pts = _project_points(pts)
	if not _silent:
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())
	if _recording:
		_rec.append([9, idx, pts, cols, uvs, tex])


func _replay(cmds: Array) -> void:
	replay_to(self, cmds)


## Repete comandos gravados em outro item (o PortraitCache desenha o retrato numa textura).
## Só vale dentro do `_draw` de `item`.
static func replay_to(item: CanvasItem, cmds: Array) -> void:
	var ci := item.get_canvas_item()
	for c: Array in cmds:
		match int(c[0]):
			0:
				item.draw_line(c[1], c[2], c[3], c[4], c[5])
			1:
				item.draw_polyline(c[1], c[2], c[3], c[4])
			2:
				item.draw_polyline_colors(c[1], c[2], c[3], c[4])
			3:
				item.draw_circle(c[1], c[2], c[3], true, -1.0, true)
			4:
				item.draw_arc(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8])
			5:
				item.draw_polygon(c[1], c[2])
			6:
				item.draw_colored_polygon(c[1], c[2], c[3], c[4])
			7:
				RenderingServer.canvas_item_add_triangle_array(ci, c[1], c[2], c[3])
			8:
				item.draw_string(c[1], c[2], c[3], HORIZONTAL_ALIGNMENT_LEFT, -1, c[4], c[5])
			9:
				var tex: Texture2D = c[5]
				if tex != null:
					RenderingServer.canvas_item_add_triangle_array(ci, c[1], c[2], c[3], c[4], PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


# ---------------------------------------------------------------------------
# Geometria auxiliar
# ---------------------------------------------------------------------------

## Preenche um polígono; se ele se cruzar (traços extremos), limpa o contorno antes.
func _fill(pts: PackedVector2Array, col: Color, uvs: PackedVector2Array = PackedVector2Array(), tex: Texture2D = null) -> void:
	if pts.size() < 3:
		return
	var triangles := Geometry2D.triangulate_polygon(pts)
	if not triangles.is_empty():
		if tex != null:
			_r_colored_polygon(pts, col, uvs, tex)
		else:
			_fill_flat(pts, triangles, col)
		return
	for piece in Geometry2D.offset_polygon(pts, 0.05):
		triangles = Geometry2D.triangulate_polygon(piece)
		if not triangles.is_empty():
			_fill_flat(piece, triangles, col)


# Reaproveita os triângulos calculados antes da projeção. Um reflexo recortado
# pela pálpebra pode ficar estreito demais para triangular depois da rotação.
func _fill_flat(pts: PackedVector2Array, triangles: PackedInt32Array, col: Color) -> void:
	var colors := PackedColorArray()
	colors.resize(pts.size())
	colors.fill(col)
	_r_tri(triangles, pts, colors)
	_feather(pts, PackedColorArray([col]))


## Franja de ~1 px que vai da cor da borda ao transparente em volta de um polígono preenchido: o
## GLES3 não faz MSAA em 2D, e sem isso toda borda de polígono fica serrilhada. `cols` tem uma cor
## por ponto ou uma só para todos.
func _feather(pts: PackedVector2Array, cols: PackedColorArray, w: float = 0.9) -> void:
	var n := pts.size()
	if n < 3 or cols.is_empty():
		return
	var area := 0.0
	for i in n:
		area += pts[i].cross(pts[(i + 1) % n])
	if absf(area) < 1.0:
		return
	var sgn := 1.0 if area > 0.0 else -1.0
	var verts := PackedVector2Array(pts)
	var vcols := PackedColorArray()
	vcols.resize(n * 2)
	for i in n:
		var a := pts[(i - 1 + n) % n]
		var b := pts[i]
		var c := pts[(i + 1) % n]
		var nm := (b - a).orthogonal().normalized() + (c - b).orthogonal().normalized()
		nm = nm.normalized() if nm.length_squared() > 1e-4 else (c - b).orthogonal().normalized()
		verts.append(b + nm * sgn * w)
		var col: Color = cols[i] if cols.size() == n else cols[0]
		vcols[i] = col
		vcols[n + i] = Color(col, 0.0)
	var idx := PackedInt32Array()
	for i in n:
		var j := (i + 1) % n
		idx.append_array([i, n + i, n + j, i, n + j, j])
	_r_tri(idx, verts, vcols)


## Borda de uma malha radial com as cores do próprio último anel: a silhueta fica suave e no tom
## da pele (sem o contorno escuro de desenho animado).
func _rim(m: Array, n: int, alpha: float = 1.0, w: float = -1.0) -> void:
	var pts: PackedVector2Array = m[1]
	var cols: PackedColorArray = m[2]
	if n < 3 or pts.size() < n + 1:
		return
	var start := pts.size() - n
	var line := pts.slice(start)
	line.append(pts[start])
	var lc := cols.slice(start)
	lc.append(cols[start])
	for i in lc.size():
		lc[i] = Color(lc[i], lc[i].a * alpha)
	_r_polyline_colors(line, lc, w if w > 0.0 else maxf(1.0, _s * 0.004), true)


static func _centroid(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p in poly:
		c += p
	return c / maxf(1.0, poly.size())


static func _bounds(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r


static func _ellipse(c: Vector2, rx: float, ry: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## Fibras enraizadas na superfície do crânio, agrupadas em mechas com penteado comum.
## Curvatura, espessura e cor variam por folículo; a ponta afina por transparência.
func _follicle_groom(rng: RandomNumberGenerator, texture_kind: String, hair: Color) -> void:
	var density := float(_f.get("hair_density", 0.9))
	var count := int(183 * clampf(_det, 0.4, 1.65) * density)
	var curl := float({"str": 0.0, "wavy": 0.3, "curl": 0.65, "coil": 1.0}.get(texture_kind, 0.0))
	var part := 0.5 + float(_f["part_side"]) * float(_hs("part_at", 0.18))
	var flow := int(_hs("fl", 0))
	var seed_phase := rng.randf() * TAU
	for index in count:
		var across := (float(index) + rng.randf()) / maxf(1, count)
		var root_depth := rng.randf_range(0.01, 0.65)
		var tip_depth := minf(1.035, root_depth + rng.randf_range(0.25, 0.65))
		var phase := across * 32.0 + seed_phase
		var lateral := smoothstep(0.015, 0.18, minf(across, 1.0 - across))
		var group_flow := _comb_flow(across, flow, part) * lateral
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		var center := (root_depth + tip_depth) * 0.5
		var tone := _hair_col(_cap_pt(across, center), center, across, 0.0)
		var pigment := tone.darkened(rng.randf_range(0.0, 0.32))
		var gleam := 0.5 + 0.5 * cos(phase * 2.9 + float(index % 3) * 1.3)
		if rng.randf() < float(_f.get("gray", 0.0)) * 0.45:
			pigment = pigment.lerp(Color("d4d0c6"), 0.35)
		var width := maxf(0.318, _s * rng.randf_range(0.00101, 0.00231))
		for step in 10:
			var t := float(step) / 9.0
			var depth := lerpf(root_depth, tip_depth, t)
			var a := clampf(across + group_flow * sin(depth * PI * 0.65) + lateral * curl * 0.009 * sin(t * (8 + curl * 12) + phase), 0.0, 1.0)
			var p := _cap_pt(a, depth)
			if curl > 0.5:
				p += Vector2(cos(t * 15 + phase), sin(t * 15 + phase)) * _fw * curl * 0.016 * sin(PI * t)
			var opacity := _cap_alpha(p, depth) * (1.0 - 0.38 * curl) * smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.68, 1.0, t))
			var tangent := (_cap_pt(a, depth + 0.015) - p).normalized()
			var lobe := _g(depth - 0.52 - 0.11 * sin(phase), 0.176)
			var sheen := pow(maxf(0, 1.0 - absf(tangent.dot(Vector2(-0.6, -0.8)))), 3) * 0.067
			sheen += lobe * pow(gleam, 2.0) * (0.29 - 0.076 * curl)
			points.append(_cl(p))
			var roots := 1.0 - smoothstep(0.0, 0.31, depth)
			var tip := smoothstep(0.32, 1.0, depth)
			var strand := pigment.lerp(hair.darkened(0.29), roots * 0.73)
			if bool(_f["tips"]) or int(_hs("dz", 0)) != 0:
				strand = strand.lerp(_hair_col(p, depth, a, 0.1), tip * 0.85)
			colors.append(Color(strand.lightened(sheen), opacity * 0.76))
		_r_polyline_colors(points, colors, width, true)
	if _s >= 100:
		_cap_flyaways(hair)
