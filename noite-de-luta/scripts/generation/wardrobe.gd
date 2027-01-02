class_name Wardrobe
extends RefCounted
## Roupa de apresentação. O combate sempre conserva o equipamento regulamentar.
const NAMES := ["Luta", "Camiseta de treino", "Regata", "Manga longa", "Moletom", "Agasalho", "Casual"]
const COLORS := [Color("171b24"), Color("ebe8df"), Color("203c68"), Color("942e3c"), Color("306048"), Color("b68b36"), Color("614a78"), Color("487d85")]
const COLOR_NAMES := ["Preto", "Branco", "Azul", "Vermelho", "Verde", "Dourado", "Roxo", "Turquesa"]
## Índices 0, 1 e 2 continuam sendo os três cortes dos saves anteriores.
const CUTS := ["Médio", "Curto", "Compressão", "Bermuda", "Tailandês", "Duplo", "Vale-tudo", "Fenda alta"]
const CUT_IDS := ["medio", "curto", "sunga", "board", "thai", "duplo", "vale", "fenda"]
const CUT_INFO := [
	"Corte reto, com abertura curta na lateral.",
	"Barra alta e solta para chutar.",
	"Ajustado à coxa, sem abertura lateral.",
	"Perna longa com recorte lateral e costura reforçada.",
	"Cós largo canelado, prega frontal e barra arredondada.",
	"Malha justa por baixo e painéis soltos por cima.",
	"Compressão longa com costura anatômica.",
	"Painéis sobrepostos que se separam ao levantar o joelho."]
# Comprimento até a barra na luta, fração da coxa na vista frontal,
# folga na boca da perna e altura da fenda lateral em repouso.
const BLOCKS := [
	Vector4(0.98,0.52,0.13,0.051), Vector4(0.68,0.38,0.22,0.074),
	Vector4(0.54,0.28,0.035,0.0), Vector4(1.39,0.76,0.235,0.085),
	Vector4(0.73,0.345,0.39,0.148), Vector4(0.81,0.425,0.255,0.156),
	Vector4(0.86,0.47,0.019,0.0), Vector4(1.04,0.535,0.29,0.275)]
const MOBILITY := [0.83, 1.0, 0.24, 0.94, 1.07, 0.81, 0.204, 1.04]
const LINER_END := 1.145
const LINER_FRONT := 0.624


static func block(cut: int, fem: bool) -> Vector4:
	var shape: Vector4 = BLOCKS[cut]
	if fem:
		# Os três modelos antigos são mais justos nas lutadoras.
		if cut < 3:
			shape.x = [0.78,0.68,0.54][cut]
			shape.y = [0.40,0.32,0.24][cut]
			shape.z = [0.078,0.10,0.035][cut]
		else:
			shape.z *= 0.9
	return shape


## O escudo bordado no uniforme é o mesmo de frente e de perfil.
## As linhas internas formam um pulso ou, no campeão, a coroa.
static var BADGE := PackedVector2Array([
	Vector2(-0.914, -0.79), Vector2(0.914, -0.79), Vector2(0.831, 0.247),
	Vector2(0.594, 0.628), Vector2(0.0, 0.991), Vector2(-0.594, 0.628),
	Vector2(-0.831, 0.247)])
static var PULSE := PackedVector2Array([
	Vector2(-0.678, 0), Vector2(-0.388, 0), Vector2(-0.154, -0.384),
	Vector2(0.085, 0.357), Vector2(0.316, 0), Vector2(0.632, 0)])
static var CROWN := PackedVector2Array([
	Vector2(-0.52, -0.237), Vector2(-0.448, 0.147), Vector2(0.448, 0.147),
	Vector2(0.52, -0.237), Vector2(0.22, -0.053), Vector2(0.0, -0.392),
	Vector2(-0.22, -0.053), Vector2(-0.52, -0.237)])


static func badge_ink(base: Color, champion: bool) -> Color:
	if champion:
		return Color("#F3C86F")
	return Color("#0B1220") if base.get_luminance() > 0.57 else Color("#F3F5F7")


## Tinta da estampa tom sobre tom.
static func tonal(base: Color) -> Color:
	return base.darkened(0.2) if base.get_luminance() > 0.4 else base.lightened(0.17)


static func lining(base: Color) -> Color:
	return Color("#10121a").lerp(base,0.21)


## Os três tons que acompanham a cor do pano nas estampas de corpo inteiro. Pano escuro ganha tons mais
## claros, pano claro ganha tons mais escuros, e a cor do atleta continua mandando.
static func tones(base: Color, ink: Color, pattern: int) -> Array[Color]:
	var light := base.get_luminance()
	if pattern == ALL_OVER + 3:
		return [ink, ink.lerp(base.inverted() if light > 0.5 else Color.WHITE, 0.45), base]
	var gray := Color(light, light, light)
	if light < 0.12:
		return [base.lightened(0.10), base.lightened(0.21), base.lightened(0.34) if pattern != ALL_OVER + 2 else ink.lerp(base, 0.25)]
	if light > 0.72:
		return [base.darkened(0.16), base.darkened(0.34), base.darkened(0.64)]
	return [base.darkened(0.34), base.lightened(0.24).lerp(gray.lightened(0.2), 0.35), base.darkened(0.68)]


const WALK := ["Automática", "Camiseta", "Moletom", "Capuz erguido"]
const PRINTS := ["Liso", "V duplo", "Velocidade", "Losangos", "Raios", "Escamas", "Asa", "Pulso", "Ondas", "Labirinto", "Octógono", "Raio partido",
	"Maré", "Lótus", "Corte diagonal", "Flecha", "Garras", "Malha", "Horizonte", "Vértice", "Camuflado", "Camuflado digital", "Tigrado", "Respingo"]
## Daqui em diante a estampa cobre o pano inteiro. O sorteio antigo continua entre as anteriores: aumentar o
## intervalo trocaria o calção de todo mundo nos saves.
const ALL_OVER := 20
const FABRICS := ["Fosco", "Cetim", "Ripstop", "Malha elástica", "Microfibra", "Sarja", "Perfuração a laser", "Jacquard", "Stretch 4 vias"]
# Propriedades relativas de cada tecido. X é a folga, Y a massa, Z o
# amortecimento e W o atrito na lona. A ordem é a dos índices salvos.
const MATERIALS := [
	Vector4(1.0, 1.0, 0.49, 0.54), Vector4(1.16, 0.84, 0.46, 0.49),
	Vector4(0.74, 1.08, 0.70, 0.61), Vector4(0.42, 0.89, 0.92, 0.59),
	Vector4(1.08, 0.72, 0.58, 0.51), Vector4(0.79, 1.37, 0.76, 0.63),
	Vector4(1.04, 0.67, 0.62, 0.43), Vector4(0.86, 1.19, 0.73, 0.58),
	Vector4(0.60, 0.82, 0.88, 0.48),
]
# Rigidez à flexão, brilho, densidade das pregas e resistência à passagem
# do ar. Separadas da massa: o cetim leve infla, a microfibra respira.
const WEAVE := [
	Vector4(0.94, 0.14, 1.04, 0.90), Vector4(0.72, 0.95, 1.24, 1.12),
	Vector4(1.26, 0.32, 0.86, 0.97), Vector4(1.38, 0.41, 1.30, 0.35),
	Vector4(0.88, 0.24, 1.17, 0.65), Vector4(1.14, 0.09, 0.76, 0.85),
	Vector4(0.85, 0.21, 1.14, 0.44), Vector4(1.13, 0.55, 0.93, 0.94),
	Vector4(1.19, 0.26, 1.34, 0.50),
]
const TITLE_KITS := ["Preto e ouro", "Branco e ouro", "Meu conjunto"]

# Segmentos em coordenadas da malha da coxa. A mesma arte acompanha o corte e a dobra nos dois desenhos.
const PANELS := [
	[],
	[Vector4(.12,.32,.49,.68), Vector4(.49,.68,.88,.32), Vector4(.15,.5,.49,.83), Vector4(.49,.83,.85,.5)],
	[Vector4(.16,.84,.56,.24), Vector4(.3,.86,.68,.29), Vector4(.44,.84,.72,.43)],
	[Vector4(.22,.55,.48,.24), Vector4(.48,.24,.74,.55), Vector4(.74,.55,.48,.86), Vector4(.48,.86,.22,.55), Vector4(.33,.55,.48,.36), Vector4(.48,.36,.63,.55), Vector4(.63,.55,.48,.74), Vector4(.48,.74,.33,.55)],
	[Vector4(.14,.78,.29,.17), Vector4(.14,.78,.47,.21), Vector4(.14,.78,.65,.31), Vector4(.14,.78,.76,.49), Vector4(.14,.78,.79,.66), Vector4(.14,.78,.74,.81)],
	[Vector4(.14,.44,.34,.3), Vector4(.34,.3,.54,.44), Vector4(.54,.44,.74,.3), Vector4(.14,.62,.34,.48), Vector4(.34,.48,.54,.62), Vector4(.54,.62,.74,.48), Vector4(.14,.8,.34,.66), Vector4(.34,.66,.54,.8), Vector4(.54,.8,.74,.66)],
	[Vector4(0.15,0.38,0.35,0.68), Vector4(0.35,0.68,0.84,0.17), Vector4(0.15,0.47,0.35,0.75), Vector4(0.35,0.75,0.84,0.26),
		Vector4(0.15,0.56,0.35,0.82), Vector4(0.35,0.82,0.84,0.35)],
	[Vector4(0.15,0.86,0.15,0.6), Vector4(0.27,0.86,0.27,0.284), Vector4(0.39,0.86,0.39,0.778), Vector4(0.51,0.86,0.51,0.273),
		Vector4(0.63,0.86,0.63,0.659), Vector4(0.75,0.86,0.75,0.325), Vector4(0.87,0.86,0.87,0.494)],
	[Vector4(0.1,0.62,0.2,0.584), Vector4(0.2,0.584,0.3,0.495), Vector4(0.3,0.495,0.4,0.399), Vector4(0.4,0.399,0.5,0.343),
		Vector4(0.5,0.343,0.6,0.358), Vector4(0.6,0.358,0.7,0.434), Vector4(0.7,0.434,0.8,0.534), Vector4(0.8,0.534,0.9,0.606),
		Vector4(0.1,0.75,0.2,0.714), Vector4(0.2,0.714,0.3,0.625), Vector4(0.3,0.625,0.4,0.529), Vector4(0.4,0.529,0.5,0.473),
		Vector4(0.5,0.473,0.6,0.488), Vector4(0.6,0.488,0.7,0.564), Vector4(0.7,0.564,0.8,0.664), Vector4(0.8,0.664,0.9,0.736)],
	[Vector4(0.13,0.15,0.13,0.8), Vector4(0.13,0.8,0.35,0.8), Vector4(0.35,0.8,0.35,0.39), Vector4(0.35,0.39,0.66,0.39),
		Vector4(0.66,0.39,0.66,0.6), Vector4(0.66,0.6,0.51,0.6), Vector4(0.88,0.89,0.88,0.22), Vector4(0.88,0.22,0.49,0.22),
		Vector4(0.49,0.22,0.49,0.32), Vector4(0.51,0.74,0.76,0.74), Vector4(0.76,0.74,0.76,0.11)],
	[Vector4(0.79,0.56,0.696,0.758), Vector4(0.696,0.758,0.47,0.84), Vector4(0.47,0.84,0.244,0.758), Vector4(0.244,0.758,0.15,0.56),
		Vector4(0.15,0.56,0.244,0.362), Vector4(0.244,0.362,0.47,0.28), Vector4(0.47,0.28,0.696,0.362), Vector4(0.696,0.362,0.79,0.56),
		Vector4(0.26,0.66,0.41,0.43), Vector4(0.41,0.43,0.5,0.56), Vector4(0.5,0.56,0.59,0.43), Vector4(0.59,0.43,0.71,0.66)],
	[Vector4(0.17,0.18,0.74,0.79), Vector4(0.74,0.79,0.81,0.53), Vector4(0.26,0.34,0.51,0.31), Vector4(0.51,0.31,0.33,0.51),
		Vector4(0.33,0.51,0.55,0.53), Vector4(0.55,0.53,0.42,0.71), Vector4(0.42,0.71,0.71,0.78), Vector4(0.13,0.3,0.18,0.73),
		Vector4(0.18,0.73,0.29,0.79)],
	[Vector4(.05,.54,.28,.32),Vector4(.28,.32,.55,.32),Vector4(.55,.32,.82,.59),Vector4(.82,.59,.96,.61)],
	[Vector4(.5,.86,.25,.66),Vector4(.25,.66,.11,.39),Vector4(.5,.86,.75,.66),Vector4(.75,.66,.89,.39)],
	[Vector4(.05,.54,.88,.06),Vector4(.12,.93,.96,.45)],
	[Vector4(.08,.37,.45,.72),Vector4(.45,.72,.92,.14),Vector4(.17,.61,.46,.86),Vector4(.46,.86,.86,.37)],
	[Vector4(.08,.9,.34,.67),Vector4(.34,.67,.75,.09),Vector4(.61,.81,.95,.15)],
	[Vector4(.12,.35,.49,.19),Vector4(.49,.19,.89,.35),Vector4(.12,.67,.49,.84),Vector4(.49,.84,.89,.67)],
	[Vector4(.03,.63,.96,.63),Vector4(.03,.73,.96,.73),Vector4(.04,.84,.96,.84)],
	[Vector4(.07,.18,.45,.53),Vector4(.45,.53,.07,.9),Vector4(.93,.18,.55,.53),Vector4(.55,.53,.93,.9)],
	[], [], [], []
]

## Sublimação por faixas de vértices. Cada Vector4 define os dois lados
## de uma fileira (u,v). A ficha e a luta leem a mesma matriz. Cada ilha
## começa com a cobertura de pigmento, seguida de duas ou mais fileiras.
const INLAYS := {
	12: [
		[.83,Vector4(.035,.59,.035,.92),Vector4(.24,.38,.24,.6),Vector4(.44,.35,.44,.47),Vector4(.65,.47,.65,.54),Vector4(.85,.67,.85,.69)],
		[.48,Vector4(.31,.68,.31,.70),Vector4(.52,.55,.52,.64),Vector4(.79,.73,.79,.89),Vector4(.955,.72,.955,.91)]],
	13: [
		[.86,Vector4(.49,.11,.51,.11),Vector4(.36,.37,.64,.37),Vector4(.43,.59,.57,.59),Vector4(.498,.77,.502,.77)],
		[.66,Vector4(.15,.23,.16,.23),Vector4(.21,.50,.33,.42),Vector4(.46,.74,.47,.73)],
		[.66,Vector4(.84,.23,.85,.23),Vector4(.67,.42,.79,.50),Vector4(.53,.73,.54,.74)]],
	14: [
		[.9,Vector4(.04,.60,.04,.89),Vector4(.32,.44,.32,.73),Vector4(.66,.245,.66,.534),Vector4(.96,.073,.96,.362)],
		[.38,Vector4(.04,.23,.04,.46),Vector4(.71,.066,.71,.075)]],
	15: [
		[.87,Vector4(.06,.16,.06,.31),Vector4(.44,.42,.44,.655),Vector4(.92,.036,.92,.086)],
		[.47,Vector4(.27,.72,.29,.72),Vector4(.45,.76,.45,.80),Vector4(.89,.28,.89,.3)]],
	16: [
		[.94,Vector4(.09,.82,.11,.8),Vector4(.23,.43,.35,.40),Vector4(.49,.07,.50,.07)],
		[.84,Vector4(.23,.93,.25,.92),Vector4(.44,.54,.56,.48),Vector4(.73,.17,.74,.17)],
		[.63,Vector4(.45,.94,.46,.94),Vector4(.63,.55,.75,.51),Vector4(.91,.19,.92,.19)]],
	17: [
		[.71,Vector4(.1,.39,.11,.39),Vector4(.11,.39,.32,.32),Vector4(.11,.62,.32,.69),Vector4(.43,.74,.44,.749)],
		[.52,Vector4(.56,.25,.57,.25),Vector4(.68,.31,.89,.39),Vector4(.68,.69,.89,.62),Vector4(.89,.62,.9,.62)],
		[.97,Vector4(.49,.29,.51,.29),Vector4(.37,.52,.62,.52),Vector4(.49,.73,.51,.73)]],
	18: [
		[.88,Vector4(.13,.58,.87,.58),Vector4(.15,.48,.85,.48),Vector4(.24,.36,.76,.36),Vector4(.33,.29,.67,.29),Vector4(.44,.26,.56,.26)],
		[.60,Vector4(.13,.68,.85,.68),Vector4(.32,.8,.67,.8)]],
	19: [
		[.87,Vector4(.05,.29,.065,.3),Vector4(.05,.51,.35,.52),Vector4(.05,.78,.065,.77)],
		[.68,Vector4(.935,.3,.95,.29),Vector4(.65,.52,.95,.51),Vector4(.935,.78,.95,.78)],
		[.44,Vector4(.29,.08,.7,.08),Vector4(.49,.34,.51,.34)]],
	20: [
		[.85,Vector4(.140,.063,.164,.063),Vector4(.020,.099,.347,.099),Vector4(.020,.136,.357,.136),Vector4(.020,.173,.300,.173),Vector4(.184,.209,.208,.209)],
		[.85,Vector4(.496,.067,.520,.067),Vector4(.433,.103,.618,.103),Vector4(.392,.140,.627,.140),Vector4(.397,.176,.606,.176),Vector4(.509,.212,.533,.212)],
		[.85,Vector4(.878,.057,.902,.057),Vector4(.755,.094,.980,.094),Vector4(.655,.132,.980,.132),Vector4(.776,.169,.980,.169),Vector4(.844,.207,.868,.207)],
		[.34,Vector4(.193,.236,.217,.236),Vector4(.104,.269,.257,.269),Vector4(.046,.301,.334,.301),Vector4(.069,.333,.306,.333),Vector4(.184,.365,.208,.365)],
		[.55,Vector4(.524,.250,.548,.250),Vector4(.449,.284,.621,.284),Vector4(.465,.317,.657,.317),Vector4(.470,.350,.635,.350),Vector4(.526,.384,.550,.384)],
		[.55,Vector4(.822,.247,.846,.247),Vector4(.730,.275,.980,.275),Vector4(.712,.303,.980,.303),Vector4(.739,.331,.950,.331),Vector4(.855,.359,.879,.359)],
		[.34,Vector4(.175,.432,.199,.432),Vector4(.085,.468,.268,.468),Vector4(.095,.504,.299,.504),Vector4(.109,.540,.287,.540),Vector4(.180,.576,.204,.576)],
		[.34,Vector4(.561,.455,.585,.455),Vector4(.474,.502,.703,.502),Vector4(.384,.548,.745,.548),Vector4(.447,.595,.724,.595),Vector4(.565,.642,.589,.642)],
		[.85,Vector4(.795,.452,.819,.452),Vector4(.706,.480,.910,.480),Vector4(.687,.508,.954,.508),Vector4(.720,.536,.890,.536),Vector4(.789,.563,.813,.563)],
		[.55,Vector4(.145,.685,.169,.685),Vector4(.020,.726,.272,.726),Vector4(.020,.766,.296,.766),Vector4(.020,.806,.237,.806),Vector4(.148,.847,.172,.847)],
		[.85,Vector4(.419,.657,.443,.657),Vector4(.302,.691,.506,.691),Vector4(.328,.724,.565,.724),Vector4(.316,.757,.582,.757),Vector4(.421,.790,.445,.790)],
		[.34,Vector4(.799,.683,.823,.683),Vector4(.747,.733,.926,.733),Vector4(.644,.783,.956,.783),Vector4(.674,.833,.946,.833),Vector4(.804,.883,.828,.883)],
		[.55,Vector4(.100,.904,.124,.904),Vector4(.020,.930,.258,.930),Vector4(.020,.956,.284,.956),Vector4(.020,.981,.303,.981),Vector4(.107,.998,.131,.998)],
		[.85,Vector4(.481,.871,.505,.871),Vector4(.382,.907,.588,.907),Vector4(.303,.944,.628,.944),Vector4(.337,.980,.623,.980),Vector4(.490,.998,.514,.998)],
		[.34,Vector4(.775,.787,.799,.787),Vector4(.692,.829,.899,.829),Vector4(.626,.871,.904,.871),Vector4(.658,.913,.872,.913),Vector4(.778,.955,.802,.955)]],
	21: [
		[.34,Vector4(.094,.062,.281,.062),Vector4(.094,.188,.281,.188)],
		[.34,Vector4(.281,.094,.344,.094),Vector4(.281,.156,.344,.156)],
		[.55,Vector4(.625,.062,.750,.062),Vector4(.625,.188,.750,.188)],
		[.34,Vector4(.781,.062,.969,.062),Vector4(.781,.188,.969,.188)],
		[.85,Vector4(.031,.250,.219,.250),Vector4(.031,.375,.219,.375)],
		[.55,Vector4(.219,.219,.406,.219),Vector4(.219,.281,.406,.281)],
		[.85,Vector4(.562,.281,.688,.281),Vector4(.562,.344,.688,.344)],
		[.85,Vector4(.781,.250,.844,.250),Vector4(.781,.375,.844,.375)],
		[.34,Vector4(.094,.469,.281,.469),Vector4(.094,.531,.281,.531)],
		[.55,Vector4(.219,.375,.406,.375),Vector4(.219,.500,.406,.500)],
		[.34,Vector4(.562,.375,.688,.375),Vector4(.562,.500,.688,.500)],
		[.34,Vector4(.781,.469,.969,.469),Vector4(.781,.531,.969,.531)],
		[.34,Vector4(.031,.594,.219,.594),Vector4(.031,.656,.219,.656)],
		[.55,Vector4(.406,.594,.469,.594),Vector4(.406,.656,.469,.656)],
		[.55,Vector4(.656,.562,.719,.562),Vector4(.656,.688,.719,.688)],
		[.55,Vector4(.781,.562,.844,.562),Vector4(.781,.688,.844,.688)],
		[.85,Vector4(.062,.750,.188,.750),Vector4(.062,.875,.188,.875)],
		[.55,Vector4(.281,.781,.469,.781),Vector4(.281,.844,.469,.844)],
		[.34,Vector4(.531,.750,.594,.750),Vector4(.531,.875,.594,.875)],
		[.85,Vector4(.875,.781,.998,.781),Vector4(.875,.844,.998,.844)],
		[.55,Vector4(.062,.812,.188,.812),Vector4(.062,.938,.188,.938)],
		[.55,Vector4(.344,.812,.406,.812),Vector4(.344,.938,.406,.938)],
		[.34,Vector4(.531,.875,.594,.875),Vector4(.531,.998,.594,.998)],
		[.34,Vector4(.844,.875,.998,.875),Vector4(.844,.998,.998,.998)]],
	22: [
		[.88,Vector4(.040,.052,.041,.108),Vector4(.287,.079,.288,.116),Vector4(.534,.107,.535,.123),Vector4(.745,.130,.746,.130)],
		[.88,Vector4(.960,.157,.961,.213),Vector4(.756,.184,.757,.221),Vector4(.552,.212,.553,.228),Vector4(.377,.235,.378,.235)],
		[.88,Vector4(.040,.262,.041,.318),Vector4(.287,.289,.288,.326),Vector4(.534,.317,.535,.333),Vector4(.746,.340,.747,.340)],
		[.88,Vector4(.960,.367,.961,.423),Vector4(.794,.394,.795,.431),Vector4(.629,.422,.630,.438),Vector4(.487,.445,.488,.445)],
		[.88,Vector4(.040,.472,.041,.528),Vector4(.218,.499,.219,.536),Vector4(.397,.527,.398,.543),Vector4(.550,.550,.551,.550)],
		[.88,Vector4(.960,.577,.961,.633),Vector4(.753,.604,.754,.641),Vector4(.545,.632,.546,.648),Vector4(.368,.655,.369,.655)],
		[.88,Vector4(.040,.682,.041,.738),Vector4(.225,.709,.226,.746),Vector4(.410,.737,.411,.753),Vector4(.568,.760,.569,.760)],
		[.88,Vector4(.960,.787,.961,.843),Vector4(.734,.814,.735,.851),Vector4(.507,.842,.508,.858),Vector4(.313,.865,.314,.865)],
		[.88,Vector4(.040,.892,.041,.948),Vector4(.258,.919,.259,.956),Vector4(.476,.947,.477,.963),Vector4(.662,.970,.663,.970)]],
	23: [
		[.92,Vector4(.543,.600,.567,.600),Vector4(.496,.629,.610,.629),Vector4(.505,.658,.597,.658),Vector4(.540,.687,.564,.687)],
		[.60,Vector4(.147,.598,.171,.598),Vector4(.120,.616,.201,.616),Vector4(.127,.634,.195,.634),Vector4(.149,.652,.173,.652)],
		[.92,Vector4(.522,.746,.546,.746),Vector4(.510,.756,.558,.756),Vector4(.509,.766,.558,.766),Vector4(.523,.776,.547,.776)],
		[.92,Vector4(.145,.867,.169,.867),Vector4(.119,.891,.195,.891),Vector4(.118,.916,.191,.916),Vector4(.144,.940,.168,.940)],
		[.60,Vector4(.594,.459,.618,.459),Vector4(.571,.474,.640,.474),Vector4(.573,.489,.639,.489),Vector4(.592,.503,.616,.503)],
		[.60,Vector4(.590,.677,.614,.677),Vector4(.555,.707,.646,.707),Vector4(.550,.737,.654,.737),Vector4(.592,.767,.616,.767)],
		[.92,Vector4(.207,.693,.231,.693),Vector4(.181,.710,.256,.710),Vector4(.191,.727,.250,.727),Vector4(.206,.744,.230,.744)],
		[.60,Vector4(.877,.512,.901,.512),Vector4(.849,.530,.925,.530),Vector4(.853,.547,.923,.547),Vector4(.876,.564,.900,.564)],
		[.60,Vector4(.350,.732,.374,.732),Vector4(.326,.757,.401,.757),Vector4(.316,.783,.411,.783),Vector4(.349,.809,.373,.809)],
		[.92,Vector4(.187,.246,.211,.246),Vector4(.179,.255,.221,.255),Vector4(.176,.264,.223,.264),Vector4(.187,.273,.211,.273)],
		[.60,Vector4(.576,.611,.600,.611),Vector4(.556,.629,.621,.629),Vector4(.554,.647,.623,.647),Vector4(.577,.666,.601,.666)],
		[.60,Vector4(.333,.201,.357,.201),Vector4(.302,.221,.388,.221),Vector4(.308,.241,.382,.241),Vector4(.334,.261,.358,.261)],
		[.60,Vector4(.850,.810,.874,.810),Vector4(.826,.826,.899,.826),Vector4(.828,.842,.897,.842),Vector4(.850,.858,.874,.858)],
		[.92,Vector4(.349,.767,.373,.767),Vector4(.333,.777,.390,.777),Vector4(.338,.787,.382,.787),Vector4(.348,.797,.372,.797)],
		[.60,Vector4(.209,.357,.233,.357),Vector4(.188,.372,.253,.372),Vector4(.188,.386,.255,.386),Vector4(.208,.401,.232,.401)],
		[.60,Vector4(.402,.769,.426,.769),Vector4(.386,.785,.440,.785),Vector4(.383,.800,.443,.800),Vector4(.401,.815,.425,.815)],
		[.92,Vector4(.134,.599,.158,.599),Vector4(.097,.628,.200,.628),Vector4(.108,.657,.191,.657),Vector4(.136,.686,.160,.686)],
		[.60,Vector4(.586,.303,.610,.303),Vector4(.567,.319,.628,.319),Vector4(.567,.335,.629,.335),Vector4(.585,.351,.609,.351)],
		[.60,Vector4(.705,.866,.729,.866),Vector4(.676,.895,.757,.895),Vector4(.663,.924,.772,.924),Vector4(.707,.952,.731,.952)],
		[.60,Vector4(.878,.124,.902,.124),Vector4(.846,.147,.934,.147),Vector4(.845,.169,.934,.169),Vector4(.880,.191,.904,.191)],
		[.60,Vector4(.892,.878,.916,.878),Vector4(.875,.891,.935,.891),Vector4(.878,.904,.930,.904),Vector4(.892,.917,.916,.917)],
		[.92,Vector4(.449,.547,.473,.547),Vector4(.421,.571,.502,.571),Vector4(.412,.595,.507,.595),Vector4(.448,.618,.472,.618)],
		[.92,Vector4(.320,.583,.344,.583),Vector4(.291,.603,.373,.603),Vector4(.297,.622,.365,.622),Vector4(.321,.642,.345,.642)],
		[.60,Vector4(.219,.593,.243,.593),Vector4(.191,.616,.270,.616),Vector4(.196,.640,.267,.640),Vector4(.221,.664,.245,.664)],
		[.92,Vector4(.254,.879,.278,.879),Vector4(.238,.893,.295,.893),Vector4(.241,.906,.294,.906),Vector4(.254,.920,.278,.920)],
		[.92,Vector4(.724,.795,.748,.795),Vector4(.675,.828,.797,.828),Vector4(.681,.861,.797,.861),Vector4(.725,.894,.749,.894)]]
}

static var _islands := {}


## Ilhas da estampa no traço escolhido (0.65, 1.0 ou 1.82). A estampa que cobre o pano não tem linha:
## nela o traço muda o tamanho da mancha.
static func inlays(pattern: int, width: float) -> Array:
	var whole: Array = INLAYS.get(pattern, [])
	if pattern < ALL_OVER or whole.is_empty() or (width >= 0.8 and width <= 1.25):
		return whole
	var grow := 0.80 if width < 0.8 else 1.24
	var key := pattern * 2 + int(grow > 1.0)
	if not _islands.has(key):
		var out := []
		for strip: Array in whole:
			var mid := Vector2.ZERO
			for i in range(1, strip.size()):
				var row: Vector4 = strip[i]
				mid += Vector2(row.x + row.z, row.y + row.w) / (2.0 * (strip.size() - 1))
			var at := Vector4(mid.x, mid.y, mid.x, mid.y)
			var island := [strip[0]]
			for i in range(1, strip.size()):
				island.append((at + ((strip[i] as Vector4) - at) * grow).clamp(Vector4.ZERO, Vector4.ONE))
			out.append(island)
		_islands[key] = out
	return _islands[key]


const COLLECTION := {
	"Noturno":[0,9,1,3,10,1,3], "Costa":[21,16,0,1,8,4,1],
	"Raiz":[7,18,1,2,9,2,1], "Arena":[5,1,2,1,11,3,2],
	"Gelo":[17,2,0,3,6,5,3], "Pulso":[6,20,1,3,7,0,2],
	"Praia":[2,1,3,3,12,6,1], "Sião":[5,9,4,3,13,1,2],
	"Fusão":[0,18,5,1,14,8,2], "Tatame":[20,0,6,1,15,3,1],
	"Gume":[21,16,7,1,16,4,1], "Corrente":[1,2,5,1,17,8,1],
	"Fronteira":[7,9,4,3,18,7,3], "Carbono":[0,1,6,1,19,8,1]}
const KIT_KEYS := ["sh_c","sh_t","kit_cut","sh_d","sh_print","sh_fabric","sh_walk"]
## Costuras em coordenadas da peça. Da cintura à barra, ambas as
## representações 2D consultam o mesmo molde.
const SEAMS := [[],
	[Vector4(0.09,0.28,0.84,0.84)],
	[Vector4(0.18,0.18,0.13,0.88),Vector4(0.28,0.18,0.23,0.88)],
	[Vector4(0.06,0.33,0.45,0.445),Vector4(0.45,0.445,0.89,0.33),
	 Vector4(0.06,0.506,0.45,0.621),Vector4(0.45,0.621,0.89,0.506),
	 Vector4(0.06,0.682,0.45,0.797),Vector4(0.45,0.797,0.89,0.682)]]
const PANELLING := ["Clássico","Diagonal","Duplo","Espinha"]
const PIPING := ["Padrão","Detalhe","Marfim","Dourado"]
const PATCH := ["Padrão","Nome e país","Sem etiqueta"]
const SIZE_LIMITS := {"sh_length":Vector2(0.82,1.12), "sh_fit":Vector2(0.65,1.30)}
const DETAILS := {"sh_length":1.0,"sh_fit":1.0,"sh_panel":0, "sh_edge":0, "sh_patch":0, "sh_boot":-1, "sh_glove":-1}
const STORED := ["sh_c","sh_t","kit_cut","sh_d","sh_print","sh_fabric","sh_walk","outfit","kit_color","sh_title","sh_thread","sh_ink","sh_panel","sh_edge","sh_patch","sh_boot","sh_glove","sh_length","sh_fit"]
const WEIGHTS := ["Fino", "Regular", "Largo"]


static func collection_kit(label: String) -> Dictionary:
	var out := {"sh_title":2,"sh_thread":1,"sh_ink":-1}
	for i in KIT_KEYS.size():
		out[KIT_KEYS[i]] = COLLECTION[label][i]
	return out


static func snapshot(look: Dictionary, kit: Dictionary) -> Dictionary:
	var d := {"sh_c": -1,"sh_t": -1, "kit_cut":int(kit.cut), "sh_d":int(kit.stripe)+2*int(kit.band),
		"sh_print":int(kit.pattern),"sh_fabric":int(kit.fabric),"sh_walk":0,"outfit":0,"kit_color":-1,"sh_title":0,"sh_thread":1,"sh_ink":-1}
	d.merge(DETAILS)
	for key: String in STORED:
		if look.has(key):
			d[key] = look[key]
	# Legado com a cor da camiseta também no calção. Guardar a intenção, não uma cor aproximada.
	if not look.has("sh_c") and look.has("kit_color"):
		d.sh_c = -2
	return d


static func material(index: int) -> Vector4:
	return MATERIALS[clampi(index, 0, MATERIALS.size() - 1)]


static func weave(index: int) -> Vector4:
	return WEAVE[clampi(index, 0, WEAVE.size() - 1)]


static func surface_friction(index: int) -> float:
	return material(index).w


static func outfit(look: Dictionary) -> int:
	return clampi(int(look.get("outfit", 0)), 0, NAMES.size() - 1)

static func color(look: Dictionary) -> Color:
	return COLORS[clampi(int(look.get("kit_color", 0)), 0, COLORS.size() - 1)]


## Calção de luta personalizado (1.25): cor, detalhe, desenho e corte escolhidos no Visual.
## Sem escolha, o calção é o da equipe (ou o sorteado de quem treina sozinho).
const SHORTS_COLORS := [Color("16171b"), Color("f1f0ec"), Color("1f3a6e"), Color("2b4ba8"), Color("6fa8dc"),
	Color("b3262e"), Color("6e1e2c"), Color("1e6b45"), Color("6b7a3a"), Color("d9a521"), Color("d8641f"),
	Color("5b2a86"), Color("c2417a"), Color("157a7a"), Color("6b6e78"), Color("604735"), Color("d7cdc0"), Color("bfcbe5"), Color("bdde3d"), Color("902247"), Color("a67c46"), Color("0b4e55"), Color("102116")]
const SHORTS_COLOR_NAMES := ["Preto", "Branco", "Marinho", "Azul", "Celeste", "Vermelho", "Vinho", "Verde",
	"Oliva", "Dourado", "Laranja", "Roxo", "Rosa", "Turquesa", "Cinza", "Café", "Areia", "Gelo", "Lima", "Amora", "Bronze", "Petróleo", "Mata"]
const DESIGNS := ["Liso", "Faixa lateral", "Cós", "Faixa e cós", "Bandeira"]


## Cores do calção na bandeira do país: a de fundo e a que mais contrasta com ela.
static func flag_colors(nation: String) -> Array:
	var spec: Dictionary = DataDB.nation(nation).get("flag", {})
	var cols: Array = []
	for c in spec.get("c", []):
		cols.append(Color(String(c)))
	for k in ["k", "e"]:
		var extra: Dictionary = spec.get(k, {})
		if extra.has("c"):
			cols.append(Color(String(extra["c"])))
	if cols.is_empty():
		return [Color("16171b"), Color("f1f0ec")]
	# Fundo branco vira detalhe: o calção fica na cor forte da bandeira.
	var main: Color = cols[0]
	if main.get_luminance() > 0.85:
		for c: Color in cols:
			if c.get_luminance() < 0.7:
				main = c
				break
	var best: Color = main
	var gap := -1.0
	for c: Color in cols:
		var d := absf(c.get_luminance() - main.get_luminance()) + 0.6 * absf(c.h - main.h) + 0.3 * absf(c.s - main.s)
		if d > gap:
			gap = d
			best = c
	if gap < 0.15:
		best = Color("f1f0ec") if main.get_luminance() < 0.5 else Color("16171b")
	return [main, best]


## Pano e detalhe de um calção de MMA. Na vida real ele é quase sempre preto, grafite ou branco, com a cor
## da equipe no detalhe; só parte dos atletas luta com a cor no pano inteiro, e ela é mais fechada que a do
## escudo. `roll` vai de 0 a 99.
static func ring_tones(one: Color, two: Color, roll: int) -> Array[Color]:
	var vivid := one if one.s * one.v >= two.s * two.v else two
	var plain := vivid.s * vivid.v < 0.16
	var dye := Color.from_hsv(vivid.h, vivid.s * 0.86, vivid.v * 0.90)
	var black := Color("141519")
	var bone := Color("d9d7d1")
	if roll < 44:
		return [black, bone if plain else dye]
	if roll < 58:
		return [Color("2d3036") if roll % 2 == 0 else Color("454850"), black if plain else dye]
	if roll < 68:
		return [Color("e2e0da"), black if plain or dye.get_luminance() > 0.45 else dye]
	if plain:
		return [black, bone]
	if roll < 82:
		var deep := Color.from_hsv(vivid.h, minf(vivid.s, 0.78), minf(vivid.v * 0.52, 0.40))
		return [deep, bone if roll % 2 == 0 else dye.lightened(0.25)]
	return [dye, black if dye.get_luminance() > 0.10 else bone]


## A mesma escolha já usada no combate, compartilhada com ficha e retrato.
static func fight_kit(w: GameWorld, f: Fighter, regular: bool = false) -> Dictionary:
	const Fightwear := preload("res://scripts/generation/ufc_fightwear.gd")
	var official := Fightwear.profile(w, f)
	# Os sorteios saem do nome de origem: trocar o nome do atleta não troca o calção dele.
	var root := f.root_name()
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id,root[0],root[1],"kit"])
	var t := w.team(f.team_id) if w != null else null
	var main := Color("16171b")
	var accent := Color("c8102e")
	if t != null:
		main = t.color1
		accent = t.color2 if not t.color2.is_equal_approx(main) else main.lightened(0.4)
	else:
		var a := r.randi()%Rig2D.KIT_COLORS.size()
		var b := (a+1+r.randi()%(Rig2D.KIT_COLORS.size()-1))%Rig2D.KIT_COLORS.size()
		main = Color(Rig2D.KIT_COLORS[a])
		accent = Color(Rig2D.KIT_COLORS[b])
		if absf(main.get_luminance()-accent.get_luminance())<0.18:
			accent = Color("f1f0ec") if main.get_luminance()<0.5 else Color("16171b")
	var stripe := r.randf()<0.6
	var band := r.randf()<0.65
	if not official.is_empty():
		main = Color(String(official.cor))
		accent = Color(String(official.detalhe))
		stripe = false
		band = true
	elif not f.look.has("bx_div"):
		# Rolagem própria, para não mexer na sequência que decide corte, estampa e tecido.
		var wear := absi(hash([f.id, root[0], root[1], "paleta"]))
		var tones_of := ring_tones(main, accent, wear % 100)
		main = tones_of[0]
		accent = tones_of[1]
		stripe = stripe and floori(wear / 100.0) % 100 < 64
		band = band and floori(wear / 10000.0) % 100 < 38
	var lk := f.look if official.is_empty() else Fightwear.overrides(f)
	var sc := int(lk.get("sh_c", -1))
	var st := int(lk.get("sh_t", -1))
	var design := int(lk.get("sh_d", -1))
	if sc >= 0:
		main = SHORTS_COLORS[clampi(sc, 0, SHORTS_COLORS.size() - 1)]
	elif (sc == -2 or not lk.has("sh_c")) and lk.has("kit_color"):
		main = color(lk) # saves de antes de 1.25: a cor da roupa valia para o calção
	if st >= 0:
		accent = SHORTS_COLORS[clampi(st, 0, SHORTS_COLORS.size() - 1)]
	elif sc >= 0 and absf(main.get_luminance() - accent.get_luminance()) < 0.18:
		accent = Color("f1f0ec") if main.get_luminance() < 0.5 else Color("16171b")
	if design == 4:
		var fc := flag_colors(f.nation)
		main = fc[0]
		accent = fc[1]
		stripe = true
		band = true
	elif design >= 0:
		stripe = design in [1, 3]
		band = design in [2, 3]
	# O atleta escolhe pelo estilo e pela identidade. Não consome a sequência da simulação.
	var cut := r.randi_range(0, 2)
	if r.randf() < 0.69:
		if f.base in ["muay_thai", "muaythai", "kickboxing", "taekwondo"]:
			cut = 1
		elif f.base in ["wrestling", "sambo", "judo", "greco", "jiu_jitsu", "bjj"]:
			cut = 2
		else:
			cut = 0
	# Segunda seleção local para os novos moldes. Personalizações e
	# conjuntos gravados têm prioridade e o RNG da carreira é intocado.
	var gear := RandomNumberGenerator.new()
	gear.seed = hash([f.id,root[0],root[1],"fardamento"])
	var options := [0,1,2,3,5,7]
	match f.base:
		"muay_thai","muaythai": options = [1,1,4,4,4,7]
		"kickboxing","taekwondo","karate": options = [0,1,4,5,7,7]
		"wrestling","sambo","judo","greco","jiu_jitsu","bjj": options = [2,2,5,5,6,6]
		"boxe": options = [0,0,1,3,3,5]
	if gear.randf() < 0.72:
		cut = options[gear.randi() % options.size()]
	var pattern := clampi(int(lk.get("sh_print", r.randi_range(0, ALL_OVER - 1))), 0, PRINTS.size()-1)
	if not official.is_empty():
		cut = int(official.corte)
		if not lk.has("sh_print"):
			pattern = int(official.estampa)
	cut = clampi(int(lk.get("kit_cut", cut)), 0, CUTS.size() - 1)
	# Camuflado, tigrado e respingo saem de um sorteio à parte, quase só nas bermudas soltas.
	var art := absi(hash([f.id, root[0], root[1], "estampa"]))
	if official.is_empty() and not lk.has("sh_print") and not f.look.has("bx_div") and art % 100 < (34 if cut in [0, 3, 7] else 12):
		pattern = ALL_OVER + [0, 0, 0, 1, 1, 2, 2, 3][floori(art / 100.0) % 8]
	var fabric := r.randi_range(0, 2)
	if r.randf() < 0.43:
		# A malha acompanha a compressão. Nos cortes soltos há opções
		# de pano bem leve e de trama mais pesada e resistente.
		fabric = 3 if cut == 2 else (4 if cut == 1 or r.randf() < 0.54 else 5)
	if cut >= 3 or gear.randf() < 0.46:
		var fabrics: Array = [[0,2,4,6],[0,1,4,7],[3,8,3,8],[2,4,5,6],[1,1,7,1],[4,6,8,6],[3,8,8,3],[4,6,8,4]][cut]
		fabric = fabrics[gear.randi() % fabrics.size()]
	if not official.is_empty():
		fabric = Fightwear.fabric(cut)
	fabric = clampi(int(lk.get("sh_fabric", fabric)), 0, FABRICS.size() - 1)
	var title := not regular and w != null and f.id >= 0 and int(w.champions.get(f.division, -1)) == f.id
	var mode := clampi(int(lk.get("sh_title", 0)), 0, TITLE_KITS.size()-1)
	# Respeitar também os visuais importados antes de existir sh_title.
	if not official.is_empty() and not lk.has("sh_title") and (sc >= 0 or st >= 0 or design >= 0 or int(lk.get("sh_ink",-1)) >= 0):
		mode = 2
	if title and mode < 2:
		main = Color("151620") if mode == 0 else Color("F3EFE4")
		accent = Color("E2B558") if mode == 0 else Color("B18434")
		stripe = true
		band = true
		if not official.is_empty() and not lk.has("sh_title") and official.has("titulo"):
			main = Color(String(official.titulo))
		if not lk.has("sh_print") and official.is_empty():
			pattern = 3
	var index := clampi(int(lk.get("sh_ink",-1)),-1,SHORTS_COLORS.size()-1)
	var thread: Color = accent if index < 0 or (title and mode < 2) else SHORTS_COLORS[index]
	if not official.is_empty() and not (title and mode < 2) and index < 0 and sc < 0 and st < 0 and design < 0 and not lk.has("kit_color"):
		thread = Color(String(official.tinta))
		# No UFC o calção é de uma cor só e o desenho sai tom sobre tom. Só as peças de coleção com o
		# nome do atleta usam a estampa forte.
		if not official.has("colecao") and not lk.has("sh_print"):
			thread = tonal(main)
	var show_name: bool = not official.is_empty() or f.promo.get("org", "") == "ufc"
	match int(f.look.get("sh_patch",0)):
		1: show_name = true
		2: show_name = false
	# O molde do ringue é diferente do calção de MMA. O corte e o cetim
	# passam a ser os mesmos no provador, na pesagem e nos dois palcos.
	if f.look.has("bx_div"):
		cut = 3
		fabric = clampi(int(f.look.get("sh_fabric",1)),0,FABRICS.size()-1)
		if not lk.has("sh_d"):
			band = true
			stripe = true
		if not lk.has("sh_t") and main.get_luminance() < 0.23 and accent.get_luminance() < 0.23:
			accent = Color("#E2C47A")
	var stroke := clampi(int(lk.get("sh_thread",1)),0,2)
	var kit := {"color":main, "trim":accent, "cut":cut, "thread":thread, "width":[0.65,1.0,1.82][stroke],
		"stripe":stripe, "band":band, "pattern":pattern, "fabric":fabric, "title":title,
		"label":KitLabel.text_of(f) if show_name else ""}
	# Calção feito na Oficina: vale no lugar do conjunto, menos o que a roupa de boxe não deixa trocar.
	var own := ShortsDesign.of(f.look)
	return ShortsDesign.dress(own, kit, w, f) if not own.is_empty() else kit


## A cor da roupa de apresentação também acompanha a entrada. A versão de
## título tem prioridade enquanto o atleta não escolher o conjunto pessoal.
static func walk_colors(w: GameWorld, f: Fighter, rig: Rig2D) -> Array[Color]:
	var own := NightDesign.cloth(f)
	if not own.is_empty():
		return own
	var team := w.team(f.team_id) if w != null and f.team_id >= 0 else null
	var shirt := team.color1 if team != null else rig.shorts.darkened(0.2)
	var trim := team.color2 if team != null else rig.corner
	if rig.kit_title and int(f.look.get("sh_title", 0)) != 2:
		shirt = rig.shorts
		trim = rig.trim
	elif f.look.has("kit_color"):
		shirt = color(f.look)
	if absf(shirt.get_luminance() - trim.get_luminance()) < 0.12:
		trim = Color("#F1F0EC") if shirt.get_luminance() < 0.5 else Color("#16171B")
	return [shirt, trim]


## Índice do desenho atual (o sorteado quando o jogador ainda não escolheu).
static func design_of(w: GameWorld, f: Fighter) -> int:
	if f.look.has("sh_d"):
		return clampi(int(f.look["sh_d"]), 0, DESIGNS.size() - 1)
	var k := fight_kit(w, f, true)
	return (1 if k.stripe else 0) + (2 if k.band else 0)
