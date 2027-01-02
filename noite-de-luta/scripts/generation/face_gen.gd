class_name FaceGen
extends RefCounted
## Traços do rosto de uma pessoa (jogador, técnico, dirigente), derivados da semente do rosto,
## da etnia e da idade — o mesmo jogador tem sempre o mesmo rosto e envelhece com ele.
## A "genética" (barba, calvície, cabelos brancos, textura do cabelo) é fixa pela semente;
## o que ela produz depende da idade: a barba só nasce depois da puberdade e engrossa com os
## anos, as entradas avançam, o cabelo fica grisalho. O visual (penteado e barba) muda de tempos
## em tempos, mas sempre dentro do que aquela pessoa consegue ter.
## O editor pode fixar qualquer traço pelo dicionário `look` ({hs, hc, bd, sk, ey}).

# ---------------------------------------------------------------------------
# Etnias (mesma ordem de nations.json → "ethnicities")
# ---------------------------------------------------------------------------
const E_NOR := 0
const E_EUR := 1
const E_MED := 2
const E_ARB := 3
const E_LAT := 4
const E_AND := 5
const E_MIX := 6
const E_AFR := 7
const E_EAS := 8
const E_SAS := 9
const E_HAE := 10
const E_PAC := 11
const E_SEA := 12
# 13+: populações que antes caíam numa etnia vizinha genérica (russo como "europeu", sérvio
# como "nórdico", irlandês sem ruivos, turco e iraniano como "mediterrâneo/árabe", fula como
# qualquer africano...). Cada uma tem o seu fenótipo médio e a sua variação.
const E_SLV := 13 # eslava e báltica (Rússia, Ucrânia, Polônia, Tchéquia, Bálticos)
const E_BAL := 14 # balcânica / dinárica (Sérvia, Croácia, Bósnia, Montenegro, Albânia)
const E_CEL := 15 # celta / ilhas britânicas (Irlanda, Escócia, País de Gales)
const E_CAU := 16 # Cáucaso, Anatólia e planalto iraniano (Turquia, Geórgia, Irã, curdos)
const E_NAF := 17 # norte-africana / amazigh (Marrocos, Argélia, Tunísia, Líbia)
const E_CAS := 18 # centro-asiática / turco-mongol (Cazaquistão, Uzbequistão, tártaros)
const E_NIL := 19 # nilótica / África Oriental (Sudão do Sul, Quênia, Uganda)
const E_MEL := 20 # melanésia (Papua-Nova Guiné, Ilhas Salomão, Vanuatu, Fiji, Nova Caledônia)
const E_SAH := 21 # saheliana / fula (Senegal, Mali, Guiné, Níger, Mauritânia)
const ETH_COUNT := 22

# ---------------------------------------------------------------------------
# Penteados (os índices antigos continuam valendo nos saves)
# ---------------------------------------------------------------------------
const SHAPED_HAIR := 258
const NEW_HAIR := 416
const SHAPED_BEARD := 169
const NEW_BEARD := 260
## Acabamentos independentes do corte. O índice zero respeita o catálogo
## original, inclusive nos rostos de uma carreira ou de um elenco salvo.
const HAIR_TAPER := ["Original", "Baixo", "Médio", "Alto", "Em arco", "Na pele"]
const HAIR_TINT := ["Original", "Sem luzes", "Mel", "Cobre", "Pérola", "Ameixa", "Vinho"]
const BEARD_EDGE := ["Original", "Natural", "Em arco", "Marcada", "Degradê"]
const BEARD_SILVER := ["Original", "Costeletas", "Queixo", "Sal e pimenta"]
const GROOMING := {"hair_taper": HAIR_TAPER, "hair_tint": HAIR_TINT,
	"beard_edge": BEARD_EDGE, "beard_silver": BEARD_SILVER}
const HAIR_STYLES: Array[String] = [
	"Raspado", "Curto", "Repartido", "Topete", "Degradê", "Cacheado", "Black power", "Dreads",
	"Longo", "Coque", "Moicano", "Careca", "Penteado para trás", "Tranças nagô", "Arrepiado", "Franja",
	"Undercut", "Militar", "Pompadour", "Ondulado médio", "Repartido ao meio", "Mullet", "Rabo de cavalo", "Twists",
	"High top", "Waves", "Crop texturizado", "Surfista", "Tigela", "Box braids", "Afro curto", "Samurai",
	"Cacheado longo", "Degradê com risco", "Ondulado para trás", "Locs curtos", "Burst fade", "Afro com degradê",
	"Flow para trás", "Topete bagunçado", "Máquina com desenho", "Nagô com degradê", "Moicano cacheado", "Liso médio",
	"Franja lateral", "Freeform", "Degradê social", "Cacheado com degradê", "Taper cacheado", "Buzz com degradê",
	"Coque com undercut", "Meio preso", "Mullet com degradê", "Corte Edgar", "Faux hawk", "Nevou (descolorido)",
	"Dreads com degradê", "Franja cacheada", "Para trás com degradê", "Tranças com coque", "Topete com risco",
	"Longo para trás", "Ondulado com franja", "Espetado com gel", "Cachos médios", "Moicano trançado", "Sidecut",
	"Dreads presos", "Moicano de dreads", "Blowout", "Franja texturizada", "Twist out", "Afro puff",
	"Nagô em zigue-zague", "Tranças longas com degradê", "Pompadour com risco", "Longo ondulado",
	"Espetado descolorido", "Máquina com risco", "Esponja", "Coque baixo", "Topete desfiado", "Franja longa de lado",
	"Franja cortina", "Máquina 2", "Degradê navalhado", "Topete alto", "Topete cacheado", "Social com franjinha", "Ivy League", "Molhado para trás", "Burst cacheado", "Black power alto", "Afro com risco", "Twists longos", "Dreads em rabo", "Nagô com rabo", "Coque alto com degradê", "Longo com franja", "Chanel", "Mullet cacheado", "Moicano espetado", "Descolorido com desenho", "Ondulado bagunçado", "Repartido volumoso", "Corte César", "Topete com burst", "Undercut com coque baixo", "Cacheado longo com franja", "Freeform com degradê", "Waves com degradê", "Cachos com luzes", "Dois puffs",
	# 113+
	"Curto texturizado", "Degradê com topete baixo", "Social curto", "Repartido baixo", "Franja curta reta", "Topete com volume", "Cacheado curto", "Cachos com degradê navalhado", "Crespo curto", "Crespo com degradê alto", "Waves com risco", "Twists curtos", "Locs médios", "Ondulado curto", "Ondulado repartido", "Liso médio de lado", "Para trás curto", "Degradê baixo", "Degradê médio", "Máquina 3", "Raspado rente", "Topete bagunçado curto", "Franja desfiada", "Médio desarrumado", "Cacheado volumoso", "Afro médio", "Afro com degradê baixo", "Nagô reto com degradê", "Coque baixo com degradê", "Longo solto repartido", "Médio ondulado para trás", "Topete ondulado", "Crop cacheado", "Social com risco", "Buzz com risco lateral", "Curto com franja lateral", "Espetado curto", "Médio com franja cortina", "Cachos soltos médios", "Esponja com degradê",
	"Topete penteado navalhado", "Social natural", "Crespo baixo com degradê", "Buzz navalhado", "Liso para trás rente", "Moicano desfiado", "Twists caídos com degradê", "Franja bagunçada com degradê", "French crop navalhado", "Franja cacheada navalhada", "Máquina 1 com contorno", "Texturizado de lado com degradê", "Black power redondo", "Afro alto navalhado", "High top navalhado", "Twists médios", "Nagô em zigue-zague com degradê", "Esponja alta", "Locs com degradê navalhado", "Afro puff com degradê", "Waves 360", "Crespo médio com risco", "Frohawk", "Cachos definidos com degradê", "Crespo médio natural",
	# 178+
	"High top cacheado com pontas descoloridas", "Longo liso molhado para trás", "Franja reta curta", "Moicano com pontas descoloridas",
	# 182+
	"Meia-lua na franja", "Topete descolorido com laterais escuras", "Cachinhos descoloridos no alto", "Crespo descolorido no alto", "Tranças nagô descoloridas", "Twists com pontas descoloridas", "Twists tingidos de vermelho", "Topete alto arrepiado com degradê", "Espetado com luzes", "Moicano descolorido", "Moicano com desenhos laterais", "Crista alta", "Afro gigante loiro", "Black power gigante", "Cachos armados gigantes", "Dreads longos volumosos", "Dreads com faixa", "Longo com faixa", "Cacheado longo com faixa", "Preso para trás com mechas soltas", "Rabinho trançado na nuca", "Moicano tingido de azul", "Listra tingida de vermelho no meio", "Undercut para trás com risco", "Esponja descolorida", "Tufinhos trançados tingidos de verde", "Black power com costeletas longas", "Para trás volumoso até a nuca", "Longo ondulado atrás das orelhas",
	# 211+ (entram por sorteio à parte, ver _newer_style)
	"Ondulado com degradê", "Cacheado médio com franja", "Repartido navalhado", "Twists curtos com degradê baixo",
	"Médio penteado de lado", "Cacheado com laterais curtas", "Social com gel", "Curto repartido ao meio",
	"Crespo médio com degradê baixo", "Topete curto natural", "Coque samurai cacheado", "Nagô com risco lateral",
	"Ondulado preso em coque baixo", "Para trás desarrumado com degradê",
	# 225+ (08/10)
	"Wolf cut", "Franja vírgula", "Permanente coreana", "Flat top", "Penteado por cima", "Social clássico",
	"Cortina anos 90", "Liso na altura do ombro", "Cacheado longo com undercut", "Skin fade com topete texturizado",
	"Tranças finas presas",
	"Nagô com coque baixo", "Mullet de cachos curtos", "Topete ondulado com risco", "Twists com faixa",
	# 240+ (1.15)
	"Duas tranças boxeadoras", "Trança única no meio", "Nagô grosso para trás", "Duas tranças com degradê",
	"Trança no meio com coque",
	# 245+ (1.41.0): os cortes de barbearia que mais aparecem no UFC, com degradê navalhado
	"Militar com degradê navalhado", "Topete curto com degradê navalhado", "Franja curta com degradê navalhado",
	"Ondulado para trás com degradê navalhado", "Crespo curto com degradê navalhado e contorno",
	# 250+ (1.48.0): os cortes de barbearia que mais se pedem hoje, com o low taper (degradê baixo só
	# na costeleta e na nuca) no lugar do degradê alto
	"Low taper com franja texturizada", "Cachos no alto com low taper", "Crespo curto com low taper e contorno",
	"Curto para a frente com entradas", "Médio para trás com taper", "Ondulado médio de lado com taper",
	"Crop texturizado com mid fade", "Máquina 2 com low taper",
	# 1.95.0
	"Máquina zero com duas riscas",
	"Crop francês com franja irregular",
	"Topete com onda lateral",
	"Cachos soltos com degradê em arco",
	"Crespo esculpido com duas riscas",
	"Waves com risca em curva",
	"Mullet ondulado com risca dupla",
	"Cortina média com pontas soltas",
	"Twists médios com degradê em arco",
	"Locs altas com laterais raspadas",
	"Moicano de cachos em degradê",
	"Ondulado com franja em S",
	"Três tranças com coque baixo",
	"Nagô com seis linhas curvas",
	"Tranças em zigue-zague com rabo alto",
	"Duas tranças com risca curva",
	"Coque baixo com mechas onduladas",
	"Rabo alto com cachos na testa",
	"Afro puff com tranças na raiz",
	"Locs presas com mechas laterais",
	"Liso longo com risca deslocada",
	"Cacheado longo em camadas",
	"Corte médio com franja partida",
	"Topete baixo com entradas naturais",
	# 1.96.0
	"Raspado com raio lateral",
	"Waves com duas curvas",
	"César com franja curta",
	"Topete alto com risca dupla",
	"Degradê com franja em V",
	"Cachos com têmporas riscadas",
	"Crespo alto com faixa curva",
	"Moicano baixo em V",
	"Ondas para trás com entradas",
	"Corte militar com três riscos",
	"Mullet de cachos soltos",
	"Locs curtas com degradê baixo",
	"Crespo com desenho em X",
	"Risca de navalha com ondas",
	"Degradê com topo em espiral",
	"Franja longa com risco lateral",
	"Coque com laterais riscadas",
	"Pompadour com degradê alto",
	"Afro arredondado com costeletas",
	"Corte médio com mechas claras",
	"Nagô em leque",
	"Tranças em S com rabo alto",
	"Sete tranças com coque",
	"Tranças duplas com mecha clara",
	"Tranças com risca central",
	"Coque com franja lateral",
	"Coque alto com tranças claras",
	"Rabo de cavalo com mechas",
	"Longo ondulado com luzes",
	"Três tranças em S com puff",
	"Militar sombreado com nuca baixa",
	"Degradê baixo com risca fina",
	"Crop curto com pontas acobreadas",
	"Taper de cachos com raiz escura",
	"Crespo esponjado com arco na nuca",
	"Ondas curtas com contorno de navalha",
	"Franja curta em diagonal com taper",
	"Cachos altos com base raspada",
	"Mullet curto com ondas naturais",
	"Topete texturizado de lado",
	"Locs curtas com pontas de mel",
	"Meio repartido úmido",
	"Nagô fino com três linhas largas",
	"Tranças retas com coque rente",
	"Duas tranças boxeadoras até os ombros",
	"Trança lateral com fios soltos",
	"Nagô em leque com rabo cacheado",
	"Três tranças com coque alto trançado",
	"Coque alto liso com risca central",
	"Coque baixo de bailarina",
	"Coque solto com espirais nas têmporas",
	"Dois coques com tranças de raiz",
	"Puff alto com cachos na testa",
	"Rabo alto liso com base enrolada",
	"Rabo baixo ondulado com mechas de mel",
	"Rabo cacheado com laterais trançadas",
	"Longo liso em camadas",
	"Longo ondulado com reflexos cobre",
	"Chanel ondulado repartido de lado",
	"Cachos em camadas com laterais soltas",
	"Pixie assimétrico com nuca baixa",
	"Undercut com tranças e coque lateral",
	"Máquina baixa com têmporas grisalhas",
	"César ondulado com degradê na nuca",
	"Degradê alto com franja quebrada",
	"Afro curto de têmpora baixa",
	"Risca lateral com grisalho nas têmporas",
	"Topete com pontas descoloridas",
	"Cachos médios com têmporas prateadas",
	"Franja de cachos com nuca longa",
	"Moicano curto com textura crespa",
	"Nagô arqueado com degradê baixo",
	"Boxeadoras curvas com fios de cobre",
	"Trança francesa com nós na nuca",
	"Tranças duplas com coque baixo",
	"Nagô em arcos com dois coques",
	"Cinco tranças com coque e linha dourada",
	"Nagô radial com puff alto",
	"Rabo alto com seis tranças curvas",
	"Rabo baixo com quatro tranças e cachos",
	"Rabo de cavalo ruivo com franja partida",
	"Puff duplo com franja de cachos",
	"Coque preso com franja de lado",
	"Ondas longas com mechas cor de mel",
	"Chanel curto com cachos de cobre",
	"Pixie ondulado com têmporas prateadas",
	"Máquina zero com sombra na testa",
	"Militar baixo com contorno natural",
	"Raspado com dupla curva na nuca",
	"Ondas em 360° com degradê baixo",
	"Ondas com arco interrompido",
	"Degradê em U com corte francês",
	"Crop ondulado com franja de mel",
	"Degradê navalhado com topo escovado",
	"Meio americano com divisão discreta",
	"Franja diagonal com mecha platinada",
	"Topete de ondas com têmpora baixa",
	"Topete com degradê e risco em lança",
	"Cortina assimétrica com fundo escuro",
	"Afro esponjado com pontas de canela",
	"Crespo alto com contorno em lança",
	"Crespo baixo com faixa de luz frontal",
	"Cacheado curto com degradê em gota",
	"Cachos médios com divisão de cobre",
	"Mullet de cachos com arco na orelha",
	"Mullet repartido com mechas de sol",
	"Moicano de cachos com pontas claras",
	"Locs com degradê e risca em arco",
	"Locs curtas com pontas vinho",
	"Nagô em S com têmporas livres",
	"Boxeadoras com risca em onda",
	"Boxeadoras com raiz em leque",
	"Duas tranças com fita de ameixa",
	"Trança única com raiz alta e franja",
	"Nagô fino com risca em losango",
	"Nagô com cinco linhas e coque baixo",
	"Tranças alternadas com coque de cobre",
	"Quatro tranças com coque trançado",
	"Duas tranças com rabo alto liso",
	"Tranças em S com rabo baixo ondulado",
	"Nagô com rabo de espirais cor de mel",
	"Duas tranças com puffs laterais",
	"Seis tranças com coques cor de vinho",
	"Coque polido com mechas frontais",
	"Coque alto com franja cacheada",
	"Coque baixo com franja de ondas",
	"Rabo de cavalo com duas mechas claras",
	"Rabo médio com cachos ruivos",
	"Chanel com franja longa e luzes",
	"Cachos longos com mechas na frente",
	"Liso longo com duas mechas gelo",
	"Ondas longas com risca e reflexo vinho",
	"Pixie curto com topo cacheado",
	"Pixie com franja e risca de pérola",
	"Raspado irregular com entradas",
	"Máquina com bico e costeleta em arco",
	"Militar rente com curva na lateral",
	"Ondas baixas com têmpora em gota",
	"Degradê com franja recortada",
	"César irregular com pontas de cobre",
	"Corte francês com mechas para frente",
	"Degradê baixo com risca na diagonal",
	"Topete curto escovado com entradas",
	"Topete repartido com volume lateral",
	"Taper de cachos curtos com entradas",
	"Afro em gota com arco duplo",
	"Afro baixo com degradê nas têmporas",
	"Mullet em camadas com franja quebrada",
	"Locs repartidas com raiz escura",
	"Nagô em meia-lua com degradê",
	"Duas tranças contornando as têmporas",
	"Boxeadoras com raiz ondulada e fita",
	"Nagô curvado com coque baixo",
	"Tranças em leque com coque alto",
	"Tranças em arco com rabo baixo",
	"Trança dupla com rabo de cachos",
	"Nagô fino com rabo de cavalo ondulado",
	"Coques duplos com tranças em V",
	"Coque baixo com mechas de contorno",
	"Rabo alto com mechas de cobre soltas",
	"Coque alto com duas espirais",
	"Chanel reto com mechas assimétricas",
	"Longo em camadas com mechas cor de mel",
	"Cachos longos com risca lateral",
	"Pixie texturizado com franja desigual",
	"Pixie de cachos com nuca baixa",
	# cortes 2026/27: inicio (tools/cortes/gera.py)
	"Crop desfiado com franja em V e degradê baixo",
	"Ondas soltas atrás da orelha com taper",
	"Mullet moderno com burst e franja picotada",
	"Cachos caídos na testa com low taper",
	"Afro redondo com degradê temporal",
	"Nagô de costura em curva até a nuca",
	"Twists de duas pernas na altura da orelha",
	"Bob reto na linha do queixo",
	"Quatro tranças de luta em dois coques baixos",
	"Camadas borboleta com franja cortina",
	"Buzz de 6 mm com degradê em gota",
	"Buzz de 3 mm sem degradê",
	"Buzz platinado com raiz escura crescida",
	"High and tight com 2 cm na frente",
	"Recruta com faixa no alto",
	"Burr com têmporas em arco",
	"Raspado com relâmpago de navalha",
	"Crew cut arrumado de lado",
	"Crew cut com frente levantada",
	"Crop francês de franja reta e cheia",
	"Crop ondulado com burst na orelha",
	"Edgar cheio de franja reta e drop",
	"Edgar ondulado volumoso",
	"César de franja rala na tesoura",
	"Franja de menino até a sobrancelha",
	"Franja pesada com ondas e low taper",
	"Tigela moderna com undercut",
	"Franja aberta em vírgula com two block",
	"Two block repartido com testa à mostra",
	"Franja diagonal picotada com drop",
	"Quiff na tesoura com laterais cheias",
	"Quiff desconectado com lateral zero",
	"Pompadour alongado sem gel",
	"Blowout alto com taper rente",
	"Espetado anos 2000 com pontas claras",
	"Brush up com degradê médio",
	"Herdeiro: lado natural na tesoura",
	"Risca baixa com volume e taper",
	"Risca de navalha com lateral em drop",
	"Para trás molhado com taper baixo",
	"Para trás desconectado de peaky",
	"Para trás solto com mechas na testa",
	"Cortina com degradê baixo",
	"Asa delta: laterais longas em asa",
	"Médio em camadas na altura da orelha",
	"Flow de hóquei virado na nuca",
	"Shag curto com franja picotada",
	"Bob masculino bagunçado no queixo",
	"Ondas até o ombro em camadas",
	"Coque samurai com drop",
	"Meio preso com ondas soltas atrás",
	"Trança viking com laterais zero",
	"Duas tranças embutidas com burst",
	"Mullet de quadra com nuca quadrada",
	"Mullet australiano de lateral zero",
	"Mullet de cachos com franja e burst",
	"Mullet moicano com faixa até os ombros",
	"Mullet em camadas médias",
	"Curto com rabinho fino na nuca",
	"Moicano baixo com burst dos dois lados",
	"Moicano largo de máquina",
	"Crista alta em leque",
	"Crespo em faixa com burst até a nuca",
	"Cachos abertos com drop",
	"Abacaxi: cacho alto e lateral baixa",
	"Cachos repartidos ao meio com taper",
	"Permanente com undercut alto",
	"Cachos molhados para trás",
	"Cachos no queixo em camadas",
	"Cachinho molhado com nuca longa",
	"Cachos curtos penteados com os dedos",
	"Esponja com drop",
	"Coils definidos no dedo com taper",
	"César crespo escuro com linha reta",
	"Ondas 360 com taper temporal",
	"High top inclinado",
	"Afro em cone com nuca fechada",
	"Afro repartido ao meio",
	"Blowout de crespo em nuvem",
	"Crespo natural com burst",
	"Barrel twists do alto à nuca",
	"Mini twists até o queixo",
	"Twists no alto com undercut",
	"Twists com miçangas na ponta",
	"Box braids médias soltas no rosto",
	"Box braids curtas com degradê alto",
	"Nagô com risca no meio e pontas no ombro",
	"Seis nagôs grossos para trás",
	"Nagô fino em teia",
	"Nagô em raio com degradê",
	"Cinco tranças de luta com lateral zero",
	"Nagô com coque samurai e drop",
	"Locs iniciais de pente com taper",
	"Locs na orelha com pontas cacheadas",
	"Locs meio presas no alto",
	"Locs longas até o meio das costas",
	"Wicks: locs grossas espetadas",
	"Locs torcidas em nagô para trás",
	"Freeform curto com burst",
	"Bob francês na boca com franja reta",
	"Bob italiano volumoso de lado",
	"Bob em A com nuca batida",
	"Bob rasgado com pontas separadas",
	"Halo de cachos no queixo",
	"Bob espelhado com ponta virada para fora",
	"Micro bob na altura da orelha",
	"Long bob de ponta reta na clavícula",
	"Long bob desfiado com franja cortina",
	"Bixie anos 90 com mechas separadas",
	"Pixie esculpido com franja varrida",
	"Pixie rente polido",
	"Pixie de franja micro",
	"Pixie com undercut na lateral",
	"Crespo curtinho com contorno",
	"Mixie: pixie com nuca longa",
	"Raspada na máquina 4",
	"Shag moderno com franja cheia",
	"Shag de cachos com franja",
	"Wolf cut longo com pontas ralas",
	"Hime: lateral reta no rosto e longo atrás",
	"Água-viva: bob por cima do longo",
	"Liso comprido com risca no meio",
	"Comprido com franja pesada anos 60",
	"Camadas anos 70 viradas para trás",
	"Pontas em C com camadas invisíveis",
	"Cachos longos em U com risca de lado",
	"Longo de lado com sidecut",
	"Afro redondo grande",
	"Twist out na altura do ombro",
	"Trança central embutida com rabo trançado",
	"Três nagôs e rabo alto liso",
	"Seis nagôs de luta com trança única na nuca",
	"Duas boxeadoras com coque em cada ponta",
	"Espinha de peixe de lado",
	"Coroa de trança em volta da cabeça",
	"Rabo de bolhas",
	"Rabo alto com trança enrolada na base",
	"Rabo baixo com mechas no rosto",
	"Coque alto bagunçado com fios soltos",
	"Coque baixo esticado com risca de lado",
	"Undercut na nuca com coque alto",
	"Meio preso com nó no alto e ondas",
	"Dois coques altos com risca em zigue-zague",
	"Nagô lateral até o ombro",
	"Fulani com trança no meio e contas",
	"Knotless finas até a cintura",
	"Box braids em bob no queixo",
	"Boho braids com cachos soltos",
	"Passion twists na altura do peito",
	"Faux locs com cachos na ponta",
	"Nós bantu",
	"Nagô em coração com puff alto",
	"Oito nagôs de costura em rabo alto",
	"Flat twists com coque baixo",
	"Rabo baixo com laterais em twist",
	"Topo solto com nuca em nagô",
	"Duas tranças com nó torcido na nuca",
	# cortes 2026/27: fim
]
const H_BUZZ := 0
const H_SHORT := 1
const H_PART := 2
const H_QUIFF := 3
const H_FADE := 4
const H_CURLY := 5
const H_AFRO := 6
const H_DREADS := 7
const H_LONG := 8
const H_BUN := 9
const H_MOHAWK := 10
const H_BALD := 11
const H_SLICK := 12
const H_CORNROWS := 13
const H_SPIKY := 14
const H_FRINGE := 15
const H_UNDERCUT := 16
const H_CREW := 17
const H_POMPADOUR := 18
const H_WAVY := 19
const H_MIDPART := 20
const H_MULLET := 21
const H_PONYTAIL := 22
const H_TWISTS := 23
const H_HIGHTOP := 24
const H_WAVES := 25
const H_CROP := 26
const H_SURFER := 27
const H_BOWL := 28
const H_BRAIDS := 29
const H_SHORT_AFRO := 30
const H_TOPKNOT := 31
const H_LONG_CURLY := 32
const H_FADE_PART := 33
const H_WAVY_BACK := 34
const H_SHORT_LOCS := 35
const H_BURST := 36
const H_TAPER_AFRO := 37
const H_FLOW := 38
const H_MESSY := 39
const H_BUZZ_DESIGN := 40
const H_FADE_ROWS := 41
const H_CURLY_MOHAWK := 42
const H_TWO_BLOCK := 43
const H_SIDE_FRINGE := 44
const H_FREEFORM := 45
const H_TAPER := 46
const H_CURLY_FADE := 47
const H_CURLY_TAPER := 48
const H_BUZZ_FADE := 49
const H_BUN_UNDERCUT := 50
const H_HALF_UP := 51
const H_FADE_MULLET := 52
const H_EDGAR := 53
const H_FAUX_HAWK := 54
const H_BLEACHED := 55
const H_LOCS_FADE := 56
const H_CURLY_FRINGE := 57
const H_SLICK_FADE := 58
const H_BRAID_BUN := 59
const H_QUIFF_PART := 60
const H_LONG_BACK := 61
const H_WAVY_FRINGE := 62
const H_GEL_SPIKES := 63
const H_MED_CURLS := 64
const H_BRAID_HAWK := 65
const H_SIDECUT := 66
const H_DREAD_BUN := 67
const H_DREAD_HAWK := 68
const H_BLOWOUT := 69
const H_TEXT_FRINGE := 70
const H_TWIST_OUT := 71
const H_AFRO_PUFF := 72
const H_ZIGZAG_ROWS := 73
const H_LONG_BRAIDS_FADE := 74
const H_POMP_PART := 75
const H_LONG_WAVY := 76
const H_FROSTED := 77
const H_BUZZ_PART := 78
const H_SPONGE := 79
const H_LOW_BUN := 80
const H_TEXT_QUIFF := 81
const H_LONG_SIDE_FRINGE := 82
const H_CURTAIN := 83
const H_BUZZ_HIGH := 84
const H_SKIN_FADE := 85
const H_HIGH_QUIFF := 86
const H_CURLY_QUIFF := 87
const H_FRINGE_CREW := 88
const H_IVY := 89
const H_WET_BACK := 90
const H_CURLY_BURST := 91
const H_BIG_AFRO := 92
const H_AFRO_PART := 93
const H_LONG_TWISTS := 94
const H_DREAD_PONY := 95
const H_ROWS_PONY := 96
const H_TOPKNOT_FADE := 97
const H_LONG_FRINGE := 98
const H_BOB := 99
const H_CURLY_MULLET := 100
const H_SPIKY_HAWK := 101
const H_BLEACH_DESIGN := 102
const H_MESSY_WAVY := 103
const H_BIG_PART := 104
const H_CAESAR := 105
const H_QUIFF_BURST := 106
const H_UNDERCUT_LOWBUN := 107
const H_CURLY_LONG_FRINGE := 108
const H_FREEFORM_FADE := 109
const H_WAVES_FADE := 110
const H_FROSTED_CURLS := 111
const H_TWO_PUFFS := 112
const H_WOLF := 225
const H_COMMA := 226
const H_KPERM := 227
const H_FLAT_TOP := 228
const H_COMB_OVER := 229
const H_CLASSIC := 230
const H_CURTAIN_90 := 231
const H_SHOULDER := 232
const H_CURLY_UNDERCUT := 233
const H_SKIN_QUIFF := 234
const H_THIN_BRAIDS_TIED := 235

## Textura natural do cabelo.
const T_STRAIGHT := 0
const T_WAVY := 1
const T_CURLY := 2
const T_COILY := 3

## Popularidade de cada penteado por textura [liso, ondulado, cacheado, crespo].
const STYLE_TEX_W: Array = [
	[1.0, 1.0, 1.2, 2.6], # raspado
	[3.0, 3.0, 1.2, 0.3], # curto
	[2.4, 2.0, 0.4, 0.0], # repartido
	[1.4, 1.4, 0.4, 0.0], # topete
	[2.0, 2.0, 1.6, 3.2], # degradê
	[0.0, 0.3, 3.0, 0.4], # cacheado
	[0.0, 0.0, 0.2, 1.1], # black power
	[0.0, 0.0, 0.2, 1.4], # dreads
	[0.6, 0.8, 0.4, 0.0], # longo
	[0.4, 0.5, 0.5, 0.2], # coque
	[0.2, 0.2, 0.3, 0.5], # moicano
	[0.3, 0.3, 0.4, 1.0], # careca
	[1.2, 1.2, 0.3, 0.0], # para trás
	[0.0, 0.0, 0.0, 1.2], # nagô
	[1.2, 0.5, 0.0, 0.0], # arrepiado
	[1.2, 0.5, 0.1, 0.0], # franja
	[1.3, 1.1, 0.3, 0.0], # undercut
	[2.0, 2.0, 1.0, 0.6], # militar
	[0.6, 0.6, 0.1, 0.0], # pompadour
	[0.0, 2.0, 0.6, 0.0], # ondulado médio
	[1.0, 1.0, 0.2, 0.0], # repartido ao meio
	[0.3, 0.5, 0.4, 0.0], # mullet
	[0.3, 0.4, 0.3, 0.1], # rabo de cavalo
	[0.0, 0.0, 0.2, 1.4], # twists
	[0.0, 0.0, 0.0, 0.5], # high top
	[0.0, 0.0, 0.0, 1.5], # waves
	[2.0, 1.5, 0.4, 0.0], # crop
	[0.4, 1.0, 0.5, 0.0], # surfista
	[0.5, 0.1, 0.0, 0.0], # tigela
	[0.0, 0.0, 0.0, 0.6], # box braids
	[0.0, 0.0, 0.5, 2.4], # afro curto
	[0.4, 0.4, 0.2, 0.0], # samurai
	[0.0, 0.2, 1.2, 0.2], # cacheado longo
	[0.5, 0.5, 0.6, 1.6], # degradê com risco
	[0.4, 1.2, 0.4, 0.0], # ondulado para trás
	[0.0, 0.0, 0.1, 1.4], # locs curtos
	[1.0, 1.0, 1.6, 2.0], # burst fade
	[0.0, 0.0, 0.3, 1.8], # afro com degradê
	[0.6, 1.3, 0.4, 0.0], # flow para trás
	[1.4, 1.3, 0.5, 0.0], # topete bagunçado
	[0.3, 0.3, 0.4, 1.0], # máquina com desenho
	[0.0, 0.0, 0.0, 0.9], # nagô com degradê
	[0.0, 0.1, 1.1, 0.9], # moicano cacheado
	[1.0, 0.4, 0.0, 0.0], # liso médio
	[1.0, 0.5, 0.1, 0.0], # franja lateral
	[0.0, 0.0, 0.1, 0.9], # freeform
	[1.6, 1.6, 0.8, 0.8], # degradê social
	[0.0, 0.3, 2.4, 0.8], # cacheado com degradê
	[0.0, 0.4, 2.0, 0.6], # taper cacheado
	[1.2, 1.2, 1.2, 2.4], # buzz com degradê
	[0.5, 0.6, 0.5, 0.1], # coque com undercut
	[0.4, 0.6, 0.4, 0.0], # meio preso
	[0.6, 0.8, 0.8, 0.3], # mullet com degradê
	[1.0, 0.7, 0.4, 0.2], # corte Edgar
	[1.0, 0.8, 0.3, 0.1], # faux hawk
	[0.3, 0.3, 0.5, 1.0], # nevou
	[0.0, 0.0, 0.1, 1.0], # dreads com degradê
	[0.0, 0.3, 1.6, 0.3], # franja cacheada
	[1.0, 1.0, 0.2, 0.0], # para trás com degradê
	[0.0, 0.0, 0.1, 0.8], # tranças com coque
	[1.0, 1.0, 0.3, 0.1], # topete com risco
	[0.4, 0.5, 0.1, 0.0], # longo para trás
	[0.4, 1.4, 0.3, 0.0], # ondulado com franja
	[1.0, 0.6, 0.1, 0.0], # espetado com gel
	[0.0, 0.4, 2.0, 0.4], # cachos médios
	[0.0, 0.0, 0.0, 0.6], # moicano trançado
	[1.0, 0.8, 0.2, 0.0], # sidecut
	[0.0, 0.0, 0.1, 0.9], # dreads presos
	[0.0, 0.0, 0.0, 0.5], # moicano de dreads
	[1.2, 1.3, 0.4, 0.0], # blowout
	[1.6, 1.3, 0.3, 0.0], # franja texturizada
	[0.0, 0.2, 1.2, 1.6], # twist out
	[0.0, 0.0, 0.4, 0.9], # afro puff
	[0.0, 0.0, 0.0, 0.7], # nagô em zigue-zague
	[0.0, 0.0, 0.1, 0.8], # tranças longas com degradê
	[0.8, 0.8, 0.1, 0.0], # pompadour com risco
	[0.4, 0.9, 0.3, 0.0], # longo ondulado
	[0.8, 0.5, 0.3, 0.6], # espetado descolorido
	[0.6, 0.6, 0.6, 1.4], # máquina com risco
	[0.0, 0.0, 0.2, 1.8], # esponja
	[0.4, 0.6, 0.5, 0.2], # coque baixo
	[1.4, 1.3, 0.4, 0.0], # topete desfiado
	[0.8, 0.5, 0.1, 0.0], # franja longa de lado
	[1.0, 1.3, 0.3, 0.0], # franja cortina
	[1.4, 1.4, 1.0, 1.6], # máquina 2
	[1.4, 1.4, 1.2, 2.4], # degradê navalhado
	[0.8, 0.8, 0.2, 0.0], # topete alto
	[0.0, 0.3, 1.4, 0.3], # topete cacheado
	[1.4, 1.2, 0.4, 0.1], # social com franjinha
	[1.3, 1.3, 0.3, 0.0], # ivy league
	[0.8, 0.8, 0.2, 0.0], # molhado para trás
	[0.0, 0.2, 1.8, 1.2], # burst cacheado
	[0.0, 0.0, 0.1, 0.6], # black power alto
	[0.0, 0.0, 0.2, 1.3], # afro com risco
	[0.0, 0.0, 0.1, 0.8], # twists longos
	[0.0, 0.0, 0.1, 0.6], # dreads em rabo
	[0.0, 0.0, 0.0, 0.5], # nagô com rabo
	[0.4, 0.5, 0.4, 0.2], # coque alto com degradê
	[0.4, 0.4, 0.1, 0.0], # longo com franja
	[0.3, 0.4, 0.1, 0.0], # chanel
	[0.0, 0.2, 0.8, 0.2], # mullet cacheado
	[0.3, 0.3, 0.1, 0.1], # moicano espetado
	[0.2, 0.2, 0.3, 0.7], # descolorido com desenho
	[0.3, 1.4, 0.4, 0.0], # ondulado bagunçado
	[1.2, 1.2, 0.2, 0.0], # repartido volumoso
	[1.3, 1.1, 0.4, 0.1], # corte césar
	[0.9, 0.9, 0.4, 0.1], # topete com burst
	[0.4, 0.5, 0.4, 0.1], # undercut com coque baixo
	[0.0, 0.1, 0.9, 0.1], # cacheado longo com franja
	[0.0, 0.0, 0.1, 0.8], # freeform com degradê
	[0.0, 0.0, 0.0, 1.3], # waves com degradê
	[0.0, 0.2, 1.0, 0.8], # cachos com luzes
	[0.0, 0.0, 0.2, 0.5], # dois puffs
	[2.4, 2.2, 0.6, 0.1], # curto texturizado
	[1.8, 1.6, 0.4, 0.1], # degradê com topete baixo
	[2.6, 2.4, 0.8, 0.3], # social curto
	[2.0, 1.8, 0.4, 0.1], # repartido baixo
	[1.6, 1.2, 0.3, 0.0], # franja curta reta
	[1.2, 1.2, 0.4, 0.0], # topete com volume
	[0.0, 0.4, 2.6, 0.6], # cacheado curto
	[0.0, 0.3, 2.0, 0.8], # cachos com degradê navalhado
	[0.0, 0.0, 0.4, 2.6], # crespo curto
	[0.0, 0.0, 0.3, 2.4], # crespo com degradê alto
	[0.0, 0.0, 0.0, 0.8], # waves com risco
	[0.0, 0.0, 0.2, 1.2], # twists curtos
	[0.0, 0.0, 0.2, 1.0], # locs médios
	[0.4, 2.4, 0.6, 0.0], # ondulado curto
	[0.3, 1.8, 0.4, 0.0], # ondulado repartido
	[1.4, 0.8, 0.1, 0.0], # liso médio de lado
	[1.6, 1.4, 0.3, 0.0], # para trás curto
	[2.2, 2.0, 1.0, 1.2], # degradê baixo
	[2.0, 1.8, 1.0, 1.6], # degradê médio
	[1.4, 1.4, 1.0, 1.6], # máquina 3
	[0.6, 0.6, 0.6, 1.2], # raspado rente
	[1.4, 1.2, 0.3, 0.0], # topete bagunçado curto
	[1.2, 0.8, 0.1, 0.0], # franja desfiada
	[0.8, 1.2, 0.4, 0.0], # médio desarrumado
	[0.0, 0.1, 1.2, 0.6], # cacheado volumoso
	[0.0, 0.0, 0.2, 1.4], # afro médio
	[0.0, 0.0, 0.2, 1.6], # afro com degradê baixo
	[0.0, 0.0, 0.0, 0.8], # nagô reto com degradê
	[0.4, 0.5, 0.4, 0.1], # coque baixo com degradê
	[0.5, 0.6, 0.2, 0.0], # longo solto repartido
	[0.4, 1.2, 0.3, 0.0], # médio ondulado para trás
	[0.3, 1.4, 0.4, 0.0], # topete ondulado
	[0.0, 0.3, 1.6, 0.3], # crop cacheado
	[1.0, 1.0, 0.3, 0.3], # social com risco
	[0.6, 0.6, 0.6, 1.2], # buzz com risco lateral
	[1.6, 1.0, 0.2, 0.0], # curto com franja lateral
	[1.2, 0.8, 0.1, 0.0], # espetado curto
	[1.0, 1.0, 0.2, 0.0], # médio com franja cortina
	[0.0, 0.4, 1.4, 0.4], # cachos soltos médios
	[0.0, 0.0, 0.2, 1.4], # esponja com degradê
	[1.6, 1.4, 0.3, 0.0], # topete penteado navalhado
	[2.0, 1.8, 0.4, 0.0], # social natural
	[0.0, 0.0, 0.3, 2.6], # crespo baixo com degradê
	[0.8, 0.8, 0.8, 2.0], # buzz navalhado
	[1.2, 0.8, 0.1, 0.0], # liso para trás rente
	[0.3, 0.3, 0.1, 0.0], # moicano desfiado
	[0.0, 0.0, 0.2, 1.3], # twists caídos com degradê
	[1.6, 1.2, 0.2, 0.0], # franja bagunçada com degradê
	[1.8, 1.2, 0.2, 0.0], # french crop navalhado
	[0.0, 0.5, 1.8, 0.4], # franja cacheada navalhada
	[0.8, 0.8, 0.8, 1.8], # máquina 1 com contorno
	[1.6, 1.3, 0.3, 0.0], # texturizado de lado com degradê
	[0.0, 0.0, 0.1, 0.9], # black power redondo
	[0.0, 0.0, 0.1, 1.2], # afro alto navalhado
	[0.0, 0.0, 0.0, 0.4], # high top navalhado
	[0.0, 0.0, 0.2, 1.2], # twists médios
	[0.0, 0.0, 0.0, 0.6], # nagô em zigue-zague com degradê
	[0.0, 0.0, 0.2, 1.4], # esponja alta
	[0.0, 0.0, 0.1, 1.2], # locs com degradê navalhado
	[0.0, 0.0, 0.1, 0.5], # afro puff com degradê
	[0.0, 0.0, 0.0, 1.4], # waves 360
	[0.0, 0.0, 0.2, 1.2], # crespo médio com risco
	[0.0, 0.0, 0.1, 0.5], # frohawk
	[0.0, 0.2, 1.6, 0.8], # cachos definidos com degradê
	[0.0, 0.0, 0.3, 1.6], # crespo médio natural
	[0.0, 0.0, 0.6, 0.8], # high top cacheado com pontas descoloridas
	[0.5, 0.3, 0.0, 0.0], # longo liso molhado para trás
	[1.2, 0.5, 0.0, 0.0], # franja reta curta
	[0.2, 0.3, 0.5, 0.3], # moicano com pontas descoloridas
	[0.3, 0.3, 0.3, 0.3], # meia-lua na franja
	[0.6, 0.6, 0.2, 0.0], # topete descolorido com laterais escuras
	[0.0, 0.2, 0.8, 0.4], # cachinhos descoloridos no alto
	[0.0, 0.0, 0.2, 0.9], # crespo descolorido no alto
	[0.0, 0.0, 0.0, 0.5], # tranças nagô descoloridas
	[0.0, 0.0, 0.2, 0.9], # twists com pontas descoloridas
	[0.0, 0.0, 0.1, 0.5], # twists tingidos de vermelho
	[1.2, 1.1, 0.3, 0.0], # topete alto arrepiado com degradê
	[0.6, 0.4, 0.1, 0.0], # espetado com luzes
	[0.1, 0.1, 0.3, 0.5], # moicano descolorido
	[0.2, 0.2, 0.3, 0.5], # moicano com desenhos laterais
	[0.3, 0.3, 0.1, 0.0], # crista alta
	[0.0, 0.0, 0.4, 0.3], # afro gigante loiro
	[0.0, 0.0, 0.2, 0.4], # black power gigante
	[0.0, 0.1, 0.8, 0.3], # cachos armados gigantes
	[0.0, 0.0, 0.1, 0.7], # dreads longos volumosos
	[0.0, 0.0, 0.1, 0.5], # dreads com faixa
	[0.4, 0.5, 0.2, 0.0], # longo com faixa
	[0.0, 0.2, 0.7, 0.2], # cacheado longo com faixa
	[0.5, 0.6, 0.3, 0.0], # preso para trás com mechas soltas
	[0.3, 0.3, 0.1, 0.0], # rabinho trançado na nuca
	[0.1, 0.1, 0.2, 0.3], # moicano tingido de azul
	[0.3, 0.3, 0.1, 0.0], # listra tingida de vermelho no meio
	[1.0, 1.0, 0.2, 0.0], # undercut para trás com risco
	[0.0, 0.0, 0.1, 0.8], # esponja descolorida
	[0.0, 0.0, 0.0, 0.3], # tufinhos trançados tingidos de verde
	[0.0, 0.0, 0.2, 0.6], # black power com costeletas longas
	[0.8, 1.0, 0.2, 0.0], # para trás volumoso até a nuca
	[0.3, 0.8, 0.2, 0.0], # longo ondulado atrás das orelhas
	[0.3, 1.8, 0.4, 0.0], # ondulado com degradê
	[0.0, 0.3, 1.6, 0.3], # cacheado médio com franja
	[1.4, 1.2, 0.3, 0.0], # repartido navalhado
	[0.0, 0.0, 0.2, 1.2], # twists curtos com degradê baixo
	[1.0, 1.0, 0.2, 0.0], # médio penteado de lado
	[0.0, 0.3, 2.0, 0.6], # cacheado com laterais curtas
	[1.2, 1.0, 0.2, 0.0], # social com gel
	[1.0, 1.2, 0.2, 0.0], # curto repartido ao meio
	[0.0, 0.0, 0.4, 1.8], # crespo médio com degradê baixo
	[1.6, 1.4, 0.4, 0.0], # topete curto natural
	[0.0, 0.1, 0.4, 0.1], # coque samurai cacheado
	[0.0, 0.0, 0.0, 0.5], # nagô com risco lateral
	[0.2, 0.6, 0.3, 0.0], # ondulado preso em coque baixo
	[1.0, 1.0, 0.2, 0.0], # para trás desarrumado com degradê
	[0.4, 0.8, 0.3, 0.0], # wolf cut
	[0.8, 0.3, 0.0, 0.0], # franja vírgula
	[0.5, 0.4, 0.2, 0.0], # permanente coreana
	[0.4, 0.3, 0.1, 0.3], # flat top
	[0.5, 0.4, 0.1, 0.0], # penteado por cima (quem está ficando calvo)
	[0.8, 0.7, 0.2, 0.0], # social clássico
	[0.5, 0.5, 0.1, 0.0], # cortina anos 90
	[0.6, 0.4, 0.0, 0.0], # liso na altura do ombro
	[0.0, 0.2, 1.0, 0.2], # cacheado longo com undercut
	[1.0, 1.0, 0.3, 0.0], # skin fade com topete texturizado
	[0.0, 0.0, 0.1, 0.5], # tranças finas presas
	[0.1, 0.2, 0.6, 1.0], [0.0, 0.4, 1.0, 0.4], [0.6, 1.1, 0.25, 0.0], [0.0, 0.0, 0.45, 0.9],
	# 240+ (1.15): tranças embutidas (raras em homem; nelas o peso vem de FEM_STYLE_W)
	[0.06, 0.06, 0.05, 0.05], [0.04, 0.04, 0.04, 0.04], [0.0, 0.05, 0.35, 1.1], [0.12, 0.12, 0.25, 0.5], [0.03, 0.03, 0.03, 0.03],
	# 245+ (1.41.0)
	[2.6, 2.6, 1.0, 0.6], [2.0, 1.8, 0.4, 0.0], [1.6, 1.6, 0.6, 0.0], [0.6, 2.0, 0.8, 0.0], [0.0, 0.0, 0.6, 3.0],
	# 250+ (1.48.0)
	[2.4, 2.2, 0.6, 0.0], [0.0, 0.8, 2.6, 0.5], [0.0, 0.0, 0.5, 2.8], [1.2, 1.2, 0.5, 0.2],
	[1.0, 1.6, 0.4, 0.0], [0.6, 1.8, 0.5, 0.0], [2.0, 1.8, 0.6, 0.0], [1.8, 1.8, 1.2, 1.6],
	# 1.95.0
	[0.64, 0.65, 0.55, 0.65], # Máquina zero com duas riscas
	[0.84, 0.96, 0.21, 0.0], # Crop francês com franja irregular
	[0.52, 0.91, 0.14, 0.0], # Topete com onda lateral
	[0.0, 0.23, 1.28, 0.45], # Cachos soltos com degradê em arco
	[0.0, 0.0, 0.14, 1.3], # Crespo esculpido com duas riscas
	[0.0, 0.0, 0.1, 1.09], # Waves com risca em curva
	[0.21, 0.35, 0.16, 0.0], # Mullet ondulado com risca dupla
	[0.48, 0.46, 0.17, 0.0], # Cortina média com pontas soltas
	[0.0, 0.0, 0.24, 0.6], # Twists médios com degradê em arco
	[0.0, 0.0, 0.17, 0.59], # Locs altas com laterais raspadas
	[0.0, 0.07, 0.54, 0.45], # Moicano de cachos em degradê
	[0.33, 0.79, 0.18, 0.0], # Ondulado com franja em S
	[0.06, 0.06, 0.1, 0.24], # Três tranças com coque baixo
	[0.0, 0.05, 0.32, 0.86], # Nagô com seis linhas curvas
	[0.02, 0.05, 0.13, 0.34], # Tranças em zigue-zague com rabo alto
	[0.075, 0.055, 0.1, 0.31], # Duas tranças com risca curva
	[0.16, 0.25, 0.14, 0.06], # Coque baixo com mechas onduladas
	[0.025, 0.08, 0.29, 0.2], # Rabo alto com cachos na testa
	[0.0, 0.0, 0.1, 0.32], # Afro puff com tranças na raiz
	[0.0, 0.0, 0.09, 0.42], # Locs presas com mechas laterais
	[0.17, 0.11, 0.0, 0.0], # Liso longo com risca deslocada
	[0.0, 0.08, 0.26, 0.09], # Cacheado longo em camadas
	[0.44, 0.4, 0.05, 0.0], # Corte médio com franja partida
	[0.92, 1.16, 0.28, 0.04], # Topete baixo com entradas naturais
	# 1.96.0
	[0.31, 0.39, 0.35, 0.41], # Raspado com raio lateral
	[0.0, 0.0, 0.13, 0.61], # Waves com duas curvas
	[0.57, 0.72, 0.26, 0.08], # César com franja curta
	[0.33, 0.65, 0.08, 0.0], # Topete alto com risca dupla
	[0.44, 0.54, 0.19, 0.06], # Degradê com franja em V
	[0.0, 0.12, 0.83, 0.17], # Cachos com têmporas riscadas
	[0.0, 0.0, 0.16, 0.69], # Crespo alto com faixa curva
	[0.13, 0.2, 0.16, 0.11], # Moicano baixo em V
	[0.65, 0.71, 0.13, 0.0], # Ondas para trás com entradas
	[0.26, 0.27, 0.19, 0.22], # Corte militar com três riscos
	[0.0, 0.16, 0.48, 0.24], # Mullet de cachos soltos
	[0.0, 0.0, 0.12, 0.59], # Locs curtas com degradê baixo
	[0.0, 0.0, 0.24, 0.51], # Crespo com desenho em X
	[0.38, 0.59, 0.05, 0.0], # Risca de navalha com ondas
	[0.0, 0.08, 0.35, 0.53], # Degradê com topo em espiral
	[0.32, 0.45, 0.12, 0.0], # Franja longa com risco lateral
	[0.18, 0.13, 0.11, 0.11], # Coque com laterais riscadas
	[0.32, 0.38, 0.11, 0.0], # Pompadour com degradê alto
	[0.0, 0.0, 0.13, 0.41], # Afro arredondado com costeletas
	[0.17, 0.18, 0.04, 0.0], # Corte médio com mechas claras
	[0.0, 0.05, 0.13, 0.55], # Nagô em leque
	[0.0, 0.04, 0.22, 0.39], # Tranças em S com rabo alto
	[0.0, 0.04, 0.19, 0.41], # Sete tranças com coque
	[0.035, 0.032, 0.08, 0.23], # Tranças duplas com mecha clara
	[0.04, 0.04, 0.12, 0.41], # Tranças com risca central
	[0.14, 0.14, 0.06, 0.0], # Coque com franja lateral
	[0.025, 0.04, 0.23, 0.41], # Coque alto com tranças claras
	[0.09, 0.08, 0.04, 0.0], # Rabo de cavalo com mechas
	[0.09, 0.1, 0.05, 0.0], # Longo ondulado com luzes
	[0.0, 0.0, 0.15, 0.41], # Três tranças em S com puff
	[0.56, 0.45, 0.23, 0.32], # Militar sombreado com nuca baixa
	[0.55, 0.61, 0.08, 0], # Degradê baixo com risca fina
	[0.24, 0.32, 0.26, 0], # Crop curto com pontas acobreadas
	[0, 0.07, 0.55, 0.24], # Taper de cachos com raiz escura
	[0, 0, 0.22, 0.65], # Crespo esponjado com arco na nuca
	[0, 0, 0.06, 0.53], # Ondas curtas com contorno de navalha
	[0.49, 0.48, 0.07, 0], # Franja curta em diagonal com taper
	[0, 0.04, 0.48, 0.46], # Cachos altos com base raspada
	[0.04, 0.29, 0.24, 0], # Mullet curto com ondas naturais
	[0.49, 0.61, 0.1, 0], # Topete texturizado de lado
	[0, 0, 0.07, 0.38], # Locs curtas com pontas de mel
	[0.28, 0.48, 0.08, 0], # Meio repartido úmido
	[0, 0.04, 0.15, 0.5], # Nagô fino com três linhas largas
	[0.05, 0.04, 0.19, 0.41], # Tranças retas com coque rente
	[0.02, 0.05, 0.14, 0.22], # Duas tranças boxeadoras até os ombros
	[0.025, 0.04, 0.08, 0.11], # Trança lateral com fios soltos
	[0, 0.03, 0.14, 0.21], # Nagô em leque com rabo cacheado
	[0.02, 0.04, 0.11, 0.24], # Três tranças com coque alto trançado
	[0.09, 0.07, 0.02, 0], # Coque alto liso com risca central
	[0.04, 0.03, 0.07, 0.13], # Coque baixo de bailarina
	[0.02, 0.04, 0.12, 0.16], # Coque solto com espirais nas têmporas
	[0, 0, 0.04, 0.12], # Dois coques com tranças de raiz
	[0, 0, 0.08, 0.2], # Puff alto com cachos na testa
	[0.025, 0.03, 0, 0], # Rabo alto liso com base enrolada
	[0.014, 0.045, 0.03, 0], # Rabo baixo ondulado com mechas de mel
	[0, 0.03, 0.13, 0.21], # Rabo cacheado com laterais trançadas
	[0.04, 0.01, 0, 0], # Longo liso em camadas
	[0.018, 0.074, 0.013, 0], # Longo ondulado com reflexos cobre
	[0.01, 0.052, 0.012, 0], # Chanel ondulado repartido de lado
	[0, 0.03, 0.17, 0.19], # Cachos em camadas com laterais soltas
	[0.13, 0.18, 0.027, 0], # Pixie assimétrico com nuca baixa
	[0.12, 0.1, 0.16, 0.31], # Undercut com tranças e coque lateral
	[0.35, 0.35, 0.18, 0.14], # Máquina baixa com têmporas grisalhas
	[0.22, 0.38, 0.12, 0], # César ondulado com degradê na nuca
	[0.44, 0.34, 0.09, 0], # Degradê alto com franja quebrada
	[0, 0, 0.26, 0.49], # Afro curto de têmpora baixa
	[0.28, 0.2, 0.04, 0], # Risca lateral com grisalho nas têmporas
	[0.17, 0.21, 0.05, 0], # Topete com pontas descoloridas
	[0, 0.04, 0.29, 0.21], # Cachos médios com têmporas prateadas
	[0, 0.11, 0.31, 0.13], # Franja de cachos com nuca longa
	[0, 0, 0.13, 0.27], # Moicano curto com textura crespa
	[0, 0.02, 0.09, 0.27], # Nagô arqueado com degradê baixo
	[0.03, 0.02, 0.08, 0.13], # Boxeadoras curvas com fios de cobre
	[0.014, 0.03, 0.03, 0.02], # Trança francesa com nós na nuca
	[0.019, 0.034, 0.085, 0.16], # Tranças duplas com coque baixo
	[0, 0.01, 0.06, 0.14], # Nagô em arcos com dois coques
	[0, 0.018, 0.06, 0.14], # Cinco tranças com coque e linha dourada
	[0, 0, 0.04, 0.11], # Nagô radial com puff alto
	[0, 0.03, 0.07, 0.15], # Rabo alto com seis tranças curvas
	[0, 0.02, 0.09, 0.11], # Rabo baixo com quatro tranças e cachos
	[0.02, 0.035, 0.016, 0], # Rabo de cavalo ruivo com franja partida
	[0, 0, 0.025, 0.055], # Puff duplo com franja de cachos
	[0.021, 0.033, 0.013, 0], # Coque preso com franja de lado
	[0.018, 0.042, 0.013, 0], # Ondas longas com mechas cor de mel
	[0, 0.017, 0.042, 0.02], # Chanel curto com cachos de cobre
	[0.068, 0.087, 0.034, 0], # Pixie ondulado com têmporas prateadas
	[0.34, 0.31, 0.28, 0.32], # Máquina zero com sombra na testa
	[0.51, 0.48, 0.31, 0.17], # Militar baixo com contorno natural
	[0.06, 0.07, 0.11, 0.21], # Raspado com dupla curva na nuca
	[0, 0.02, 0.15, 0.44], # Ondas em 360° com degradê baixo
	[0, 0, 0.09, 0.23], # Ondas com arco interrompido
	[0.33, 0.29, 0.13, 0], # Degradê em U com corte francês
	[0.16, 0.24, 0.089, 0], # Crop ondulado com franja de mel
	[0.32, 0.28, 0.095, 0], # Degradê navalhado com topo escovado
	[0.37, 0.28, 0.065, 0], # Meio americano com divisão discreta
	[0.14, 0.18, 0.086, 0], # Franja diagonal com mecha platinada
	[0.18, 0.32, 0.071, 0], # Topete de ondas com têmpora baixa
	[0.13, 0.14, 0.027, 0], # Topete com degradê e risco em lança
	[0.18, 0.27, 0.042, 0], # Cortina assimétrica com fundo escuro
	[0, 0.016, 0.178, 0.321], # Afro esponjado com pontas de canela
	[0, 0, 0.086, 0.23], # Crespo alto com contorno em lança
	[0, 0, 0.12, 0.26], # Crespo baixo com faixa de luz frontal
	[0, 0.054, 0.366, 0.19], # Cacheado curto com degradê em gota
	[0, 0.056, 0.26, 0.099], # Cachos médios com divisão de cobre
	[0, 0.018, 0.162, 0.13], # Mullet de cachos com arco na orelha
	[0.074, 0.153, 0.03, 0], # Mullet repartido com mechas de sol
	[0, 0.034, 0.16, 0.085], # Moicano de cachos com pontas claras
	[0, 0, 0.087, 0.259], # Locs com degradê e risca em arco
	[0, 0, 0.06, 0.121], # Locs curtas com pontas vinho
	[0.011, 0.026, 0.12, 0.33], # Nagô em S com têmporas livres
	[0.025, 0.019, 0.045, 0.15], # Boxeadoras com risca em onda
	[0.022, 0.024, 0.061, 0.117], # Boxeadoras com raiz em leque
	[0.016, 0.012, 0.047, 0.083], # Duas tranças com fita de ameixa
	[0.01, 0.022, 0.023, 0.018], # Trança única com raiz alta e franja
	[0, 0.014, 0.096, 0.163], # Nagô fino com risca em losango
	[0.014, 0.034, 0.061, 0.149], # Nagô com cinco linhas e coque baixo
	[0.013, 0.019, 0.046, 0.09], # Tranças alternadas com coque de cobre
	[0.017, 0.031, 0.054, 0.128], # Quatro tranças com coque trançado
	[0.013, 0.014, 0.016, 0.017], # Duas tranças com rabo alto liso
	[0.008, 0.016, 0.031, 0.083], # Tranças em S com rabo baixo ondulado
	[0, 0.014, 0.053, 0.072], # Nagô com rabo de espirais cor de mel
	[0, 0.007, 0.024, 0.042], # Duas tranças com puffs laterais
	[0, 0.018, 0.042, 0.071], # Seis tranças com coques cor de vinho
	[0.018, 0.021, 0.008, 0], # Coque polido com mechas frontais
	[0, 0.006, 0.028, 0.034], # Coque alto com franja cacheada
	[0.016, 0.023, 0.019, 0.008], # Coque baixo com franja de ondas
	[0.017, 0.009, 0.008, 0], # Rabo de cavalo com duas mechas claras
	[0, 0.012, 0.024, 0.016], # Rabo médio com cachos ruivos
	[0.014, 0.027, 0.009, 0], # Chanel com franja longa e luzes
	[0, 0.007, 0.046, 0.029], # Cachos longos com mechas na frente
	[0.017, 0.011, 0.004, 0], # Liso longo com duas mechas gelo
	[0.013, 0.017, 0.007, 0], # Ondas longas com risca e reflexo vinho
	[0, 0.05, 0.14, 0.11], # Pixie curto com topo cacheado
	[0.049, 0.034, 0.015, 0], # Pixie com franja e risca de pérola
	[0.28, 0.32, 0.24, 0.3], # Raspado irregular com entradas
	[0.14, 0.15, 0.18, 0.25], # Máquina com bico e costeleta em arco
	[0.23, 0.22, 0.18, 0.24], # Militar rente com curva na lateral
	[0, 0.024, 0.17, 0.34], # Ondas baixas com têmpora em gota
	[0.35, 0.32, 0.04, 0], # Degradê com franja recortada
	[0.14, 0.18, 0.048, 0], # César irregular com pontas de cobre
	[0.26, 0.41, 0.09, 0], # Corte francês com mechas para frente
	[0.35, 0.27, 0.022, 0], # Degradê baixo com risca na diagonal
	[0.29, 0.21, 0.084, 0], # Topete curto escovado com entradas
	[0.2, 0.32, 0.032, 0], # Topete repartido com volume lateral
	[0, 0.08, 0.39, 0.18], # Taper de cachos curtos com entradas
	[0, 0, 0.11, 0.23], # Afro em gota com arco duplo
	[0, 0.001, 0.17, 0.31], # Afro baixo com degradê nas têmporas
	[0.09, 0.15, 0.032, 0], # Mullet em camadas com franja quebrada
	[0, 0, 0.073, 0.19], # Locs repartidas com raiz escura
	[0.018, 0.039, 0.14, 0.26], # Nagô em meia-lua com degradê
	[0.007, 0.021, 0.04, 0.054], # Duas tranças contornando as têmporas
	[0.011, 0.02, 0.027, 0.038], # Boxeadoras com raiz ondulada e fita
	[0.016, 0.026, 0.072, 0.13], # Nagô curvado com coque baixo
	[0.014, 0.021, 0.041, 0.062], # Tranças em leque com coque alto
	[0.006, 0.012, 0.026, 0.043], # Tranças em arco com rabo baixo
	[0.004, 0.01, 0.017, 0.031], # Trança dupla com rabo de cachos
	[0.004, 0.009, 0.022, 0.04], # Nagô fino com rabo de cavalo ondulado
	[0, 0.004, 0.011, 0.017], # Coques duplos com tranças em V
	[0.021, 0.017, 0.011, 0.004], # Coque baixo com mechas de contorno
	[0.002, 0.003, 0, 0], # Rabo alto com mechas de cobre soltas
	[0.002, 0.008, 0.014, 0.031], # Coque alto com duas espirais
	[0.001, 0.006, 0.005, 0], # Chanel reto com mechas assimétricas
	[0.009, 0.017, 0.009, 0], # Longo em camadas com mechas cor de mel
	[0.005, 0.014, 0.024, 0.017], # Cachos longos com risca lateral
	[0.071, 0.092, 0.013, 0], # Pixie texturizado com franja desigual
	[0, 0.037, 0.129, 0.074], # Pixie de cachos com nuca baixa
	# cortes 2026/27: inicio (tools/cortes/gera.py)
	[1.3, 1.1, 0.2, 0.0], # Crop desfiado com franja em V e degradê baixo
	[0.5, 1.4, 0.3, 0.0], # Ondas soltas atrás da orelha com taper
	[0.9, 1.1, 0.3, 0.0], # Mullet moderno com burst e franja picotada
	[0.1, 0.7, 1.8, 0.2], # Cachos caídos na testa com low taper
	[0.0, 0.0, 0.2, 1.3], # Afro redondo com degradê temporal
	[0.0, 0.02, 0.25, 1.0], # Nagô de costura em curva até a nuca
	[0.0, 0.0, 0.25, 1.1], # Twists de duas pernas na altura da orelha
	[0.0, 0.0, 0.0, 0.0], # Bob reto na linha do queixo
	[0.0, 0.0, 0.0, 0.0], # Quatro tranças de luta em dois coques baixos
	[0.0, 0.0, 0.0, 0.0], # Camadas borboleta com franja cortina
	[1.2, 1.2, 0.8, 1.2], # Buzz de 6 mm com degradê em gota
	[1.3, 1.2, 0.8, 0.9], # Buzz de 3 mm sem degradê
	[0.35, 0.3, 0.25, 0.4], # Buzz platinado com raiz escura crescida
	[1.1, 1.0, 0.5, 0.3], # High and tight com 2 cm na frente
	[0.5, 0.5, 0.3, 0.3], # Recruta com faixa no alto
	[0.5, 0.6, 0.9, 1.4], # Burr com têmporas em arco
	[0.2, 0.2, 0.3, 0.4], # Raspado com relâmpago de navalha
	[1.5, 1.3, 0.4, 0.1], # Crew cut arrumado de lado
	[1.4, 1.2, 0.3, 0.0], # Crew cut com frente levantada
	[1.3, 0.9, 0.1, 0.0], # Crop francês de franja reta e cheia
	[0.2, 1.4, 0.6, 0.0], # Crop ondulado com burst na orelha
	[1.0, 0.7, 0.1, 0.0], # Edgar cheio de franja reta e drop
	[0.2, 1.1, 0.6, 0.0], # Edgar ondulado volumoso
	[1.0, 1.0, 0.3, 0.0], # César de franja rala na tesoura
	[1.1, 0.8, 0.1, 0.0], # Franja de menino até a sobrancelha
	[0.5, 1.4, 0.3, 0.0], # Franja pesada com ondas e low taper
	[0.9, 0.3, 0.0, 0.0], # Tigela moderna com undercut
	[1.2, 0.4, 0.0, 0.0], # Franja aberta em vírgula com two block
	[1.1, 0.6, 0.0, 0.0], # Two block repartido com testa à mostra
	[1.1, 0.7, 0.1, 0.0], # Franja diagonal picotada com drop
	[1.0, 1.0, 0.1, 0.0], # Quiff na tesoura com laterais cheias
	[0.8, 0.7, 0.1, 0.0], # Quiff desconectado com lateral zero
	[0.6, 0.6, 0.1, 0.0], # Pompadour alongado sem gel
	[0.6, 0.8, 0.2, 0.0], # Blowout alto com taper rente
	[0.4, 0.2, 0.0, 0.0], # Espetado anos 2000 com pontas claras
	[1.1, 0.9, 0.1, 0.0], # Brush up com degradê médio
	[1.0, 0.9, 0.0, 0.0], # Herdeiro: lado natural na tesoura
	[1.1, 0.9, 0.1, 0.0], # Risca baixa com volume e taper
	[0.9, 0.7, 0.2, 0.0], # Risca de navalha com lateral em drop
	[1.0, 0.9, 0.1, 0.0], # Para trás molhado com taper baixo
	[0.9, 0.5, 0.0, 0.0], # Para trás desconectado de peaky
	[0.7, 1.1, 0.1, 0.0], # Para trás solto com mechas na testa
	[1.2, 1.0, 0.1, 0.0], # Cortina com degradê baixo
	[0.8, 0.8, 0.0, 0.0], # Asa delta: laterais longas em asa
	[0.9, 1.2, 0.3, 0.0], # Médio em camadas na altura da orelha
	[0.8, 1.0, 0.1, 0.0], # Flow de hóquei virado na nuca
	[0.5, 1.1, 0.2, 0.0], # Shag curto com franja picotada
	[0.6, 0.9, 0.1, 0.0], # Bob masculino bagunçado no queixo
	[0.5, 0.9, 0.1, 0.0], # Ondas até o ombro em camadas
	[0.6, 0.5, 0.2, 0.0], # Coque samurai com drop
	[0.4, 0.6, 0.2, 0.0], # Meio preso com ondas soltas atrás
	[0.25, 0.2, 0.05, 0.05], # Trança viking com laterais zero
	[0.12, 0.15, 0.3, 0.5], # Duas tranças embutidas com burst
	[0.7, 0.7, 0.1, 0.0], # Mullet de quadra com nuca quadrada
	[0.45, 0.45, 0.05, 0.0], # Mullet australiano de lateral zero
	[0.0, 0.5, 1.1, 0.1], # Mullet de cachos com franja e burst
	[0.25, 0.3, 0.1, 0.0], # Mullet moicano com faixa até os ombros
	[0.5, 0.8, 0.1, 0.0], # Mullet em camadas médias
	[0.25, 0.2, 0.05, 0.0], # Curto com rabinho fino na nuca
	[0.6, 0.6, 0.2, 0.1], # Moicano baixo com burst dos dois lados
	[0.3, 0.3, 0.2, 0.3], # Moicano largo de máquina
	[0.08, 0.06, 0.02, 0.02], # Crista alta em leque
	[0.0, 0.0, 0.3, 1.2], # Crespo em faixa com burst até a nuca
	[0.0, 0.6, 1.5, 0.3], # Cachos abertos com drop
	[0.0, 0.4, 1.2, 0.6], # Abacaxi: cacho alto e lateral baixa
	[0.0, 0.5, 1.0, 0.1], # Cachos repartidos ao meio com taper
	[0.3, 0.5, 0.7, 0.0], # Permanente com undercut alto
	[0.0, 0.5, 0.9, 0.1], # Cachos molhados para trás
	[0.0, 0.4, 0.9, 0.2], # Cachos no queixo em camadas
	[0.0, 0.1, 0.6, 0.4], # Cachinho molhado com nuca longa
	[0.0, 0.5, 1.3, 0.6], # Cachos curtos penteados com os dedos
	[0.0, 0.0, 0.3, 1.5], # Esponja com drop
	[0.0, 0.0, 0.5, 1.2], # Coils definidos no dedo com taper
	[0.0, 0.0, 0.3, 1.6], # César crespo escuro com linha reta
	[0.0, 0.0, 0.15, 1.4], # Ondas 360 com taper temporal
	[0.0, 0.0, 0.0, 0.3], # High top inclinado
	[0.0, 0.0, 0.1, 0.7], # Afro em cone com nuca fechada
	[0.0, 0.0, 0.2, 0.5], # Afro repartido ao meio
	[0.0, 0.0, 0.3, 0.4], # Blowout de crespo em nuvem
	[0.0, 0.0, 0.3, 1.1], # Crespo natural com burst
	[0.0, 0.0, 0.2, 0.8], # Barrel twists do alto à nuca
	[0.0, 0.0, 0.2, 0.7], # Mini twists até o queixo
	[0.0, 0.0, 0.2, 0.8], # Twists no alto com undercut
	[0.0, 0.0, 0.1, 0.4], # Twists com miçangas na ponta
	[0.0, 0.05, 0.2, 0.8], # Box braids médias soltas no rosto
	[0.0, 0.05, 0.2, 0.7], # Box braids curtas com degradê alto
	[0.0, 0.05, 0.25, 1.0], # Nagô com risca no meio e pontas no ombro
	[0.0, 0.05, 0.25, 1.1], # Seis nagôs grossos para trás
	[0.0, 0.02, 0.15, 0.5], # Nagô fino em teia
	[0.0, 0.02, 0.15, 0.6], # Nagô em raio com degradê
	[0.05, 0.1, 0.3, 1.0], # Cinco tranças de luta com lateral zero
	[0.0, 0.05, 0.2, 0.8], # Nagô com coque samurai e drop
	[0.0, 0.0, 0.1, 0.9], # Locs iniciais de pente com taper
	[0.0, 0.0, 0.1, 0.8], # Locs na orelha com pontas cacheadas
	[0.0, 0.0, 0.05, 0.6], # Locs meio presas no alto
	[0.0, 0.0, 0.05, 0.5], # Locs longas até o meio das costas
	[0.0, 0.0, 0.0, 0.25], # Wicks: locs grossas espetadas
	[0.0, 0.0, 0.05, 0.5], # Locs torcidas em nagô para trás
	[0.0, 0.0, 0.1, 0.7], # Freeform curto com burst
	[0.0, 0.0, 0.0, 0.0], # Bob francês na boca com franja reta
	[0.0, 0.0, 0.0, 0.0], # Bob italiano volumoso de lado
	[0.0, 0.0, 0.0, 0.0], # Bob em A com nuca batida
	[0.0, 0.0, 0.0, 0.0], # Bob rasgado com pontas separadas
	[0.0, 0.0, 0.0, 0.0], # Halo de cachos no queixo
	[0.0, 0.0, 0.0, 0.0], # Bob espelhado com ponta virada para fora
	[0.0, 0.0, 0.0, 0.0], # Micro bob na altura da orelha
	[0.0, 0.0, 0.0, 0.0], # Long bob de ponta reta na clavícula
	[0.0, 0.0, 0.0, 0.0], # Long bob desfiado com franja cortina
	[0.0, 0.0, 0.0, 0.0], # Bixie anos 90 com mechas separadas
	[0.0, 0.0, 0.0, 0.0], # Pixie esculpido com franja varrida
	[0.0, 0.0, 0.0, 0.0], # Pixie rente polido
	[0.0, 0.0, 0.0, 0.0], # Pixie de franja micro
	[0.0, 0.0, 0.0, 0.0], # Pixie com undercut na lateral
	[0.0, 0.0, 0.0, 0.0], # Crespo curtinho com contorno
	[0.0, 0.0, 0.0, 0.0], # Mixie: pixie com nuca longa
	[0.0, 0.0, 0.0, 0.0], # Raspada na máquina 4
	[0.0, 0.0, 0.0, 0.0], # Shag moderno com franja cheia
	[0.0, 0.0, 0.0, 0.0], # Shag de cachos com franja
	[0.0, 0.0, 0.0, 0.0], # Wolf cut longo com pontas ralas
	[0.0, 0.0, 0.0, 0.0], # Hime: lateral reta no rosto e longo atrás
	[0.0, 0.0, 0.0, 0.0], # Água-viva: bob por cima do longo
	[0.0, 0.0, 0.0, 0.0], # Liso comprido com risca no meio
	[0.0, 0.0, 0.0, 0.0], # Comprido com franja pesada anos 60
	[0.0, 0.0, 0.0, 0.0], # Camadas anos 70 viradas para trás
	[0.0, 0.0, 0.0, 0.0], # Pontas em C com camadas invisíveis
	[0.0, 0.0, 0.0, 0.0], # Cachos longos em U com risca de lado
	[0.0, 0.0, 0.0, 0.0], # Longo de lado com sidecut
	[0.0, 0.0, 0.0, 0.0], # Afro redondo grande
	[0.0, 0.0, 0.0, 0.0], # Twist out na altura do ombro
	[0.0, 0.0, 0.0, 0.0], # Trança central embutida com rabo trançado
	[0.0, 0.0, 0.0, 0.0], # Três nagôs e rabo alto liso
	[0.0, 0.0, 0.0, 0.0], # Seis nagôs de luta com trança única na nuca
	[0.0, 0.0, 0.0, 0.0], # Duas boxeadoras com coque em cada ponta
	[0.0, 0.0, 0.0, 0.0], # Espinha de peixe de lado
	[0.0, 0.0, 0.0, 0.0], # Coroa de trança em volta da cabeça
	[0.0, 0.0, 0.0, 0.0], # Rabo de bolhas
	[0.0, 0.0, 0.0, 0.0], # Rabo alto com trança enrolada na base
	[0.0, 0.0, 0.0, 0.0], # Rabo baixo com mechas no rosto
	[0.0, 0.0, 0.0, 0.0], # Coque alto bagunçado com fios soltos
	[0.0, 0.0, 0.0, 0.0], # Coque baixo esticado com risca de lado
	[0.0, 0.0, 0.0, 0.0], # Undercut na nuca com coque alto
	[0.0, 0.0, 0.0, 0.0], # Meio preso com nó no alto e ondas
	[0.0, 0.0, 0.0, 0.0], # Dois coques altos com risca em zigue-zague
	[0.0, 0.0, 0.0, 0.0], # Nagô lateral até o ombro
	[0.0, 0.0, 0.0, 0.0], # Fulani com trança no meio e contas
	[0.0, 0.0, 0.0, 0.0], # Knotless finas até a cintura
	[0.0, 0.0, 0.0, 0.0], # Box braids em bob no queixo
	[0.0, 0.0, 0.0, 0.0], # Boho braids com cachos soltos
	[0.0, 0.0, 0.0, 0.0], # Passion twists na altura do peito
	[0.0, 0.0, 0.0, 0.0], # Faux locs com cachos na ponta
	[0.0, 0.0, 0.0, 0.0], # Nós bantu
	[0.0, 0.0, 0.0, 0.0], # Nagô em coração com puff alto
	[0.0, 0.0, 0.0, 0.0], # Oito nagôs de costura em rabo alto
	[0.0, 0.0, 0.0, 0.0], # Flat twists com coque baixo
	[0.0, 0.0, 0.0, 0.0], # Rabo baixo com laterais em twist
	[0.0, 0.0, 0.0, 0.0], # Topo solto com nuca em nagô
	[0.0, 0.0, 0.0, 0.0], # Duas tranças com nó torcido na nuca
	# cortes 2026/27: fim
]
## Penteados que exigem cabelo (somem com calvície avançada).
const NEEDS_HAIR: Array[int] = [H_QUIFF, H_CURLY, H_AFRO, H_LONG, H_BUN, H_FRINGE, H_POMPADOUR, H_WAVY,
	H_MIDPART, H_MULLET, H_PONYTAIL, H_HIGHTOP, H_SURFER, H_BOWL, H_BRAIDS, H_TOPKNOT, H_LONG_CURLY, H_TWISTS,
	H_TAPER_AFRO, H_FLOW, H_MESSY, H_CURLY_MOHAWK, H_TWO_BLOCK, H_SIDE_FRINGE, H_FREEFORM, H_CURLY_FADE,
	H_CURLY_TAPER, H_BUN_UNDERCUT, H_HALF_UP, H_FADE_MULLET, H_EDGAR, H_FAUX_HAWK, H_LOCS_FADE, H_CURLY_FRINGE,
	H_BRAID_BUN, H_QUIFF_PART, H_LONG_BACK, H_WAVY_FRINGE, H_GEL_SPIKES, H_MED_CURLS, H_SIDECUT,
	H_DREAD_BUN, H_DREAD_HAWK, H_BLOWOUT, H_TEXT_FRINGE, H_TWIST_OUT, H_AFRO_PUFF, H_LONG_BRAIDS_FADE, H_POMP_PART,
	H_LONG_WAVY, H_FROSTED, H_SPONGE, H_LOW_BUN, H_TEXT_QUIFF, H_LONG_SIDE_FRINGE, H_ZIGZAG_ROWS,
	H_CURTAIN, H_HIGH_QUIFF, H_CURLY_QUIFF, H_CURLY_BURST, H_BIG_AFRO, H_AFRO_PART, H_LONG_TWISTS, H_DREAD_PONY,
	H_ROWS_PONY, H_TOPKNOT_FADE, H_LONG_FRINGE, H_BOB, H_CURLY_MULLET, H_SPIKY_HAWK, H_MESSY_WAVY, H_BIG_PART,
	H_QUIFF_BURST, H_UNDERCUT_LOWBUN, H_CURLY_LONG_FRINGE, H_FREEFORM_FADE, H_FROSTED_CURLS, H_TWO_PUFFS,
	113, 114, 116, 117, 118, 119, 120, 124, 125, 126, 127, 128, 134, 135, 136, 137, 138, 139, 141, 142, 143, 144, 145, 146, 148, 150, 151, 152,
	153, 154, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 170, 171, 172, 174, 175, 176, 177, 178, 179, 180, 181,
	182, 183, 184, 185, 186, 187, 188, 189, 190, 191, 192, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 203, 204, 205, 206, 207, 208, 209, 210,
	211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224,
	225, 226, 227, 228, 230, 231, 232, 233, 234, 235, 236, 237, 238, 239, 240, 241, 242, 243, 244,
	259, 260, 261, 262, 264, 265, 266, 267, 268, 269, 270, 271, 272, 273, 274, 275, 276, 277, 278, 279, 280, 281,
	284, 285, 286, 287, 288, 289, 290, 292, 293, 294, 295, 296, 297, 298, 299, 300, 301, 302, 303, 304, 305, 306, 307, 308, 309, 310, 311,
	313, 314, 315, 316, 318, 319, 320, 321, 322, 323, 324, 325, 326, 327, 328, 329, 330, 331, 332, 333, 334, 335, 336, 337, 338, 339, 340, 341, 342, 343,
	345, 346, 347, 348, 349, 350, 351, 352, 353, 354, 355, 356, 357, 358, 359, 360, 361, 362, 363, 364, 365, 366, 367,
	371, 372, 373, 374, 375, 376, 377, 378, 379, 380, 381, 382, 383, 384, 385, 386, 387, 388, 389, 390, 391, 392, 393, 394,
	395, 396, 397, 398, 399, 400, 401, 402, 403, 404, 405, 406, 407, 408, 409, 410, 411, 412, 413, 414, 415,
	419, 420, 421, 422, 423, 424, 425, 426, 427, 428, 429, 430, 431, 432, 433, 434,
	435, 436, 437, 438, 439, 440, 441, 442, 443, 444, 445, 446, 447]

# ---------------------------------------------------------------------------
# Barbas
# ---------------------------------------------------------------------------
const BEARDS: Array[String] = [
	"Sem barba", "Por fazer", "Curta", "Cheia", "Cavanhaque", "Bigode", "Contorno", "Bigode e cavanhaque",
	"Rala", "Longa", "Três dias", "Ferradura", "Mosca", "Costeletas", "Âncora", "Barba sem bigode",
	"Bigode fino", "Desenhada", "Balbo", "Cavanhaque longo", "Buço", "Bigode grosso", "Imperial",
	"Cavanhaque fechado", "Garibaldi", "Barba degradê", "Barba média", "Cerrada", "Lenhador", "Bigode e mosca",
	"Barba quadrada", "Bigode inglês", "Barba com risco", "Bigode fino e cavanhaque", "Hollywood", "Contorno com mosca",
	"Cheia aparada", "Longa pontuda",
	"Bigode guidão", "Fu Manchu", "Bigode morsa", "Barba de uma semana", "Barba Verdi", "Lenhador longa",
	"Cavanhaque com costeletas", "Curta com bigode grosso", "Queixo e bigode fino", "Tufo no queixo",
	"Desenhada grossa", "Âncora longa",
	"Barba arredondada", "Curta marcada", "Penugem", "Bigode fino largo", "Bigode curto",
	"Bigode e queixo", "Cavanhaque largo", "Cavanhaque pontudo", "Sem bigode curta", "Queixo largo",
	"Quadrada longa", "Desgrenhada", "Morsa com barba curta", "Guidão e cavanhaque", "Guidão com barba",
	"Costeletas compridas", "Contorno fino com bigode", "Sombra no queixo", "Degradê comprida", "Média com risco",
	"Ferradura grossa", "Mosca comprida", "Bifurcada", "Longa com guidão", "Bigode fino e mosca",
	"Barba baixa", "Barba alta", "Cavanhaque triangular", "Semana com bigode grosso", "Longa rala",
	# 80+
	"Por fazer leve", "Barba de três dias", "Curta aparada alta", "Curta com contorno baixo", "Média arredondada", "Cheia curta", "Rala desigual", "Cavanhaque curto", "Cavanhaque e bigode fino", "Bigode e mosca curtos", "Contorno fino com cavanhaque", "Queixo e mandíbula", "Cheia com degradê curto", "Barba de dez dias", "Queixo sombreado", "Bigode cheio curto", "Média quadrada", "Longa aparada", "Costeletas e bigode", "Cavanhaque largo curto", "Por fazer marcada", "Curta rala nas bochechas", "Âncora curta", "Cheia densa",
	"Cavanhaque de ponta com bigode", "Círculo aparado", "Bigode fino e mosca", "Contorno fino", "Barba curta com degradê", "Cheia aparada baixa", "Cavanhaque longo pontudo", "Barba de duas semanas", "Bigode e barba no queixo", "Por fazer leve", "Bigode grosso com mosca", "Cheia volumosa", "Barba quadrada curta", "Cavanhaque ralo", "Costeletas longas", "Barba rala com bigode",
	"Cheia longa e volumosa",
	# 121+
	"Cheia cacheada volumosa", "Crespa curta", "Crespa longa", "Cavanhaque crespo", "Crespa com contorno navalhado", "Por fazer com cavanhaque", "Por fazer com bigode e cavanhaque", "Por fazer com bigode grosso", "Por fazer com mosca", "Cavanhaque descolorido", "Curta descolorida", "Bigode e cavanhaque descoloridos", "Barba com dois riscos", "Cavanhaque com risco no meio", "Cavanhaque trançado", "Longa com trança no queixo", "Pontuda desenhada", "Cheia média desalinhada", "Curta com queixo pontudo", "Crespa pontuda",
	# 141+ (entram por sorteio à parte, ver _newer_beard)
	"Curta sem costeletas", "Por fazer no queixo e bigode", "Média com pescoço aparado", "Cheia rala nas bochechas",
	"Cavanhaque com bigode ralo", "Contorno com queixo cheio", "Três dias com contorno", "Média pontuda curta",
	# 149+ (08/10)
	"Cheia curta com bochecha alta", "Longa com laterais curtas", "Cheia com pescoço por aparar", "Falhada de jovem",
	"Bigode grosso com cavanhaque curto", "Bigode caído com barba curta",
	"Bigode fino com mosca", "Barba curta em degradê", "Cavanhaque bifurcado",
	# 158+ (1.15)
	"Cheia com bigode grosso", "Curta com bochecha baixa", "Média com contorno arredondado", "Cavanhaque largo com bigode",
	"Cheia aparada rente",
	# 163+ (1.28.1): a barba do Daguestão e da Chechênia, cheia e escura com o buço raspado
	"Cheia do Cáucaso sem bigode", "Cheia do Cáucaso com bigode aparado",
	# 165+ (1.41.0): as barbas que mais se veem no UFC de hoje
	"Cheia aparada com bigode cheio", "Curta com degradê alto", "Bigode grosso com barba de uma semana",
	"Longa do Cáucaso sem bigode",
	# 1.95.0
	"Sombra com costeletas em degradê",
	"Por fazer com queixo marcado",
	"Bigode largo com pontas baixas",
	"Bigode fino com ponta levantada",
	"Cavanhaque em gota sem bigode",
	"Cavanhaque trançado com bigode",
	"Barba curta com linha curva",
	"Barba curta sem bigode em degradê",
	"Barba curta com dois riscos",
	"Média crespa arredondada",
	"Média quadrada em degradê",
	"Média com bigode separado",
	"Longa afunilada com bigode fino",
	"Longa bifurcada sem bigode",
	"Longa crespa com laterais baixas",
	"Longa arredondada com bigode cheio",
	# 1.96.0
	"Sombra alta com bigode fino",
	"Por fazer com falhas no queixo",
	"Bigode guidão com mosca",
	"Bigode de pontas longas",
	"Bigode cheio grisalho",
	"Cavanhaque curto em V",
	"Cavanhaque largo e quadrado",
	"Cavanhaque estreito grisalho",
	"Cavanhaque duplo trançado",
	"Curta com costeletas em ponta",
	"Curta com mosca destacada",
	"Curta com laterais grisalhas",
	"Curta crespa com risca",
	"Média de ponta quadrada",
	"Média crespa sem bigode",
	"Média em V com bigode fino",
	"Média grisalha e arredondada",
	"Longa quadrada sem bigode",
	"Longa com duas tranças",
	"Longa em V grisalha",
	"Sombra de um dia",
	"Sombra rala com bigode natural",
	"Sombra rente sem bigode",
	"Bigode dividido com pontas cheias",
	"Bigode lápis com mosca estreita",
	"Bigode caído sal e pimenta",
	"Cavanhaque curto com bigode dividido",
	"Âncora com bigode fino e queixo cheio",
	"Cavanhaque crespo sem bigode",
	"Curta marcada com bigode espesso",
	"Curta com costeletas baixas",
	"Curta ruiva com bigode separado",
	"Média com fios brancos no queixo",
	"Média com costeletas raspadas",
	"Média crespa com queixo em V",
	"Longa arredondada sem bigode",
	"Longa esculpida com bigode cheio",
	"Longa ondulada com centro grisalho",
	"Sombra de dois dias com falhas no queixo",
	"Sombra com costeletas grisalhas",
	"Bigode cheio com pontas caídas",
	"Cavanhaque oval com bigode leve",
	"Barba à máquina com queixo claro",
	"Curta com costeletas prateadas",
	"Curta crespa com contorno baixo",
	"Média penteada com têmporas brancas",
	"Média ondulada sem bigode",
	"Barba em V com pontas brancas",
	"Longa em degradê sal e pimenta",
	"Longa crespa com queixo arredondado",
	"Sombra leve no contorno",
	"Sombra com costeleta em degradê",
	"Por fazer com bigode cheio",
	"Sombra de três dias com fios brancos",
	"Bigode fino de pontas altas",
	"Bigode reto com pontas naturais",
	"Bigode de morsa sal e pimenta",
	"Bigode caído e mosca curta",
	"Cavanhaque estreito sem bigode",
	"Cavanhaque quadrado com bigode",
	"Cavanhaque ondulado de pontas claras",
	"Âncora curta com fios de cobre",
	"Curta de bochecha baixa em arco",
	"Curta em caixa com degradê",
	"Curta com bigode e costeleta fina",
	"Curta sem bigode com desenho curvo",
	"Curta crespa com pontas claras",
	"Média com bigode grosso e bochecha alta",
	"Média em arco com centro ruivo",
	"Média de cachos com divisão suave",
	"Média sem bigode com costeleta prateada",
	"Média em ponta sal e pimenta",
	"Longa ondulada com bochecha em arco",
	"Longa esculpida com bigode em V",
	"Longa crespa em ponta grisalha",
	"Sombra de um dia com falhas",
	"Barba por fazer com costeleta fina",
	"Por fazer com cavanhaque definido",
	"Bigode largo com centro aberto",
	"Bigode fino com sombra nos lados",
	"Cavanhaque discreto com bigode baixo",
	"Cavanhaque cheio com ponta dupla",
	"Curta com costeletas altas e ponta baixa",
	"Curta bem rente com contorno limpo",
	"Curta arredondada com bigode separado",
	"Média de queixo quadrado e laterais baixas",
	"Média com arco alto e costeletas ralas",
	"Média com pontas duplas e centro ruivo",
	"Média crespa com bigode estreito",
	"Longa com ponta dupla grisalha",
	"Longa em caixa com laterais em degradê",
	# cortes 2026/27: inicio (tools/cortes/gera.py)
	"Rente desenhada com costeleta em degradê",
	"Bigode cheio com barba por fazer de 2 mm",
	"Cheia em bico com laterais curtas",
	"Cavanhaque solto com bochecha limpa",
	"Sombra de fim de tarde com pescoço limpo",
	"Três milímetros com linha alta em arco",
	"Cinco milímetros natural até o pescoço",
	"Por fazer com degradê na costeleta e linha limpa",
	"Rala de jovem com bigode e queixo crescidos",
	"Falhada na bochecha e cheia na mandíbula",
	"Pescoço e mandíbula por aparar",
	"Curta em caixa de 1 cm",
	"Curta redonda sem linha marcada",
	"Degradê de pele da têmpora ao queixo",
	"Executiva de 2 cm bem penteada",
	"Espartana: lateral curta e queixo em bloco",
	"Italiana densa com bochecha alta",
	"Arranhada com riscos finos de navalha",
	"Contorno em arco com cavanhaque cheio",
	"Rente só na mandíbula com bigode solto",
	"Barba crespa de 6 mm com linha de navalha",
	"Crespa redonda de 2,5 cm",
	"Crespa esculpida em bloco",
	"Em pá de 5 cm com bigode a 1 mm",
	"Longa de 7 cm sem bigode",
	"Um ano sem aparar",
	"Bifurcada de 6 cm",
	"Quadrada longa em ondas",
	"Viking com trança no queixo e laterais curtas",
	"Redonda com bigode guidão encerado",
	"Leque largo de 4 cm",
	"Van Dyke: bigode separado e queixo em ponta",
	"Círculo de 4 mm com bochecha por fazer",
	"Balbo largo sem costeleta",
	"Âncora fina seguindo o queixo",
	"Cavanhaque de bode fino e longo",
	"Tufo no queixo com bigode rente",
	"Cavanhaque crespo fechado de 8 mm",
	"Chevron cheio de rosto limpo",
	"Lápis fino de rosto limpo",
	"Bigode de piloto penteado para os lados",
	"Ferradura até o queixo com 1 mm no rosto",
	"Mexicano cheio com mosca quadrada",
	"Morsa com barba de uma semana",
	"Costeleta larga até o lóbulo",
	"Costeletas ligadas ao bigode",
	"Hollywoodiana: queixo e mandíbula sem costeleta",
	# cortes 2026/27: fim
]
const B_NONE := 0
const B_STUBBLE := 1
const B_SHORT := 2
const B_FULL := 3
const B_GOATEE := 4
const B_MUSTACHE := 5
const B_CHINSTRAP := 6
const B_VANDYKE := 7
const B_PATCHY := 8
const B_LONG := 9
const B_HEAVY_STUBBLE := 10
const B_HORSESHOE := 11
const B_SOUL := 12
const B_MUTTON := 13
const B_ANCHOR := 14
const B_CURTAIN := 15
const B_PENCIL := 16
const B_BOXED := 17
const B_BALBO := 18
const B_LONG_GOATEE := 19
const B_WISPY := 20
const B_CHEVRON := 21
const B_IMPERIAL := 22
const B_CIRCLE := 23
const B_GARIBALDI := 24
const B_FADED := 25
const B_MEDIUM := 26
const B_DENSE_STUBBLE := 27
const B_LUMBERJACK := 28
const B_MUSTACHE_SOUL := 29
const B_SQUARE := 30
const B_ENGLISH := 31
const B_LINE_CUT := 32
const B_PENCIL_GOATEE := 33
const B_HOLLYWOOD := 34
const B_STRAP_SOUL := 35
const B_TRIMMED := 36
const B_POINTED := 37
const B_HANDLEBAR := 38
const B_FU_MANCHU := 39
const B_WALRUS := 40
const B_WEEK := 41
const B_VERDI := 42
const B_BANDHOLZ := 43
const B_GOATEE_SIDES := 44
const B_SHORT_THICK_MU := 45
const B_CHIN_PENCIL := 46
const B_CHIN_PUFF := 47
const B_THICK_LINED := 48
const B_LONG_ANCHOR := 49
const B_ROUNDED := 50
const B_SHORT_SHARP := 51
const B_PEACH := 52
const B_WIDE_PENCIL := 53
const B_SHORT_MU := 54
const B_MU_CHIN := 55
const B_WIDE_GOATEE := 56
const B_POINT_GOATEE := 57
const B_CHIN_CURTAIN_SHORT := 58
const B_WIDE_CHIN := 59
const B_LONG_BOX := 60
const B_SCRUFFY := 61
const B_WALRUS_SHORT := 62
const B_HANDLEBAR_GOATEE := 63
const B_HANDLEBAR_BEARD := 64
const B_LONG_SIDEBURNS := 65
const B_THIN_LINE_MU := 66
const B_CHIN_SHADOW := 67
const B_LONG_FADE := 68
const B_MEDIUM_CUT := 69
const B_THICK_HORSESHOE := 70
const B_LONG_SOUL := 71
const B_FORKED := 72
const B_LONG_HANDLEBAR := 73
const B_PENCIL_SOUL := 74
const B_LOW_LINE := 75
const B_HIGH_LINE := 76
const B_TRIANGLE := 77
const B_WEEK_THICK_MU := 78
const B_LONG_THIN := 79

## Partes de cada barba: ch = bochechas (0 = não, senão a altura da linha: 0.1 alta … 0.5 baixa),
## sd = costeletas, jw = contorno da mandíbula, cn = queixo, mu = bigode (1 normal, 2 fino, 3 ferradura),
## so = mosca, nk = pescoço, ln = comprimento além do rosto, op = opacidade, sh = contorno marcado,
## pt = falhas, tx = textura (0 pontos, 1 fios); cr = fios crespos, ov = outra barba por cima (cheia),
## bl = descolorida, cut 2 = dois riscos, gap = risco no meio do queixo, brd = trança no queixo.
const BEARD_PARTS: Array = [
	{},
	{"ch": 0.3, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.5, "ln": 0.0, "op": 0.3, "sh": 0.0, "pt": 0.15, "tx": 0},
	{"ch": 0.25, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.86, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.14, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.2, "op": 0.95, "sh": 0.1, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 1.5},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.75, "mu": 0, "so": 1.0, "nk": 0.0, "ln": 0.04, "op": 0.9, "sh": 0.5, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.4, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 1.0, "jw": 1.0, "cn": 0.5, "mu": 0, "so": 0.0, "nk": 0.0, "ln": 0.02, "op": 0.9, "sh": 0.7, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.7, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.9, "sh": 0.5, "pt": 0.0, "tx": 1},
	{"ch": 0.3, "sd": 0.8, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.62, "sh": 0.0, "pt": 0.75, "tx": 1, "cl": 1.0},
	{"ch": 0.14, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.55, "op": 0.96, "sh": 0.0, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3},
	{"ch": 0.25, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.52, "sh": 0.15, "pt": 0.08, "tx": 0, "cl": 1.0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 3, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.4, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 0, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.88, "sh": 0.5, "pt": 0.0, "tx": 1},
	{"ch": 0.28, "sd": 1.0, "jw": 0.8, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.04, "op": 0.9, "sh": 0.3, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.35, "cn": 0.9, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.04, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1},
	{"ch": 0.45, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.0, "nk": 0.25, "ln": 0.14, "op": 0.93, "sh": 0.2, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 1.5},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 2, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.9, "sh": 0.8, "pt": 0.0, "tx": 1},
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.06, "op": 0.95, "sh": 1.0, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.3, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.75, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.35, "op": 0.92, "sh": 0.3, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.35, "mu": 1, "so": 0.3, "nk": 0.0, "ln": 0.0, "op": 0.34, "sh": 0.0, "pt": 0.5, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 4, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.95, "sh": 0.3, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.8, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.5, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.8, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.04, "op": 0.92, "sh": 0.5, "pt": 0.0, "tx": 1, "ci": 1.0},
	{"ch": 0.16, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.38, "op": 0.95, "sh": 0.0, "pt": 0.0, "tx": 1, "rd": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 2.3},
	{"ch": 0.22, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.06, "op": 0.93, "sh": 0.6, "pt": 0.0, "tx": 1, "fd": 1.0, "cl": 1.0},
	{"ch": 0.18, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.11, "op": 0.94, "sh": 0.2, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.24, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.015, "op": 0.72, "sh": 0.2, "pt": 0.04, "tx": 1, "cl": 1.0},
	{"ch": 0.1, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 4, "so": 1.0, "nk": 0.25, "ln": 0.48, "op": 0.97, "sh": 0.0, "pt": 0.0, "tx": 1, "rd": 1.3, "cl": 1.0, "hw": 0.9, "cnw": 2.3},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.5, "pt": 0.0, "tx": 1},
	{"ch": 0.13, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.18, "op": 0.96, "sh": 1.0, "pt": 0.0, "tx": 1, "rd": 0.7, "sq": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 1.5},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 5, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.6, "pt": 0.0, "tx": 1},
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.94, "sh": 0.9, "pt": 0.0, "tx": 1, "cut": 1.0, "cl": 1.0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.6, "mu": 2, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.9, "sh": 0.7, "pt": 0.0, "tx": 1},
	{"ch": 0.3, "sd": 0.0, "jw": 0.9, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.06, "op": 0.93, "sh": 0.5, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.0, "sd": 1.0, "jw": 1.0, "cn": 0.4, "mu": 0, "so": 1.0, "nk": 0.0, "ln": 0.02, "op": 0.9, "sh": 0.8, "pt": 0.0, "tx": 1},
	{"ch": 0.3, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.035, "op": 0.9, "sh": 0.9, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.16, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.42, "op": 0.95, "sh": 0.1, "pt": 0.0, "tx": 1, "pp": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 2.3},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 6, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.95, "sh": 0.5, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 7, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.95, "sh": 0.5, "pt": 0.0, "tx": 1},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 8, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.97, "sh": 0.3, "pt": 0.0, "tx": 1},
	{"ch": 0.22, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.02, "op": 0.66, "sh": 0.15, "pt": 0.03, "tx": 0, "cl": 1.0},
	{"ch": 0.15, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 6, "so": 1.0, "nk": 0.25, "ln": 0.3, "op": 0.96, "sh": 0.2, "pt": 0.0, "tx": 1, "rd": 1.25, "cl": 1.0, "hw": 0.9, "cnw": 1.5},
	{"ch": 0.1, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 4, "so": 1.0, "nk": 0.25, "ln": 0.68, "op": 0.97, "sh": 0.0, "pt": 0.0, "tx": 1, "rd": 1.4, "wild": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 2.3},
	{"ch": 0.0, "sd": 1.0, "jw": 0.0, "cn": 0.75, "mu": 0, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1, "sdl": 1.0},
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 4, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.93, "sh": 0.4, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.0, "sd": 1.0, "jw": 0.6, "cn": 0.45, "mu": 2, "so": 0.0, "nk": 0.0, "ln": 0.02, "op": 0.9, "sh": 0.85, "pt": 0.0, "tx": 1, "thin": 1.0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.5, "mu": 0, "so": 0.5, "nk": 0.0, "ln": 0.06, "op": 0.8, "sh": 0.2, "pt": 0.2, "tx": 1},
	{"ch": 0.12, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.09, "op": 0.97, "sh": 1.0, "pt": 0.0, "tx": 1, "cut": 1.0, "sq": 0.6, "cl": 1.0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.35, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.22, "op": 0.94, "sh": 0.5, "pt": 0.0, "tx": 1, "pp": 1.0},
	{"ch": 0.18, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.2, "op": 0.95, "sh": 0.15, "pt": 0.0, "tx": 1, "rd": 1.2, "cl": 1.0, "hw": 0.9, "cnw": 1.5},
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.04, "op": 0.92, "sh": 0.9, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.0, "sd": 0.5, "jw": 0.6, "cn": 0.8, "mu": 1, "so": 0.6, "nk": 0.0, "ln": 0.0, "op": 0.38, "sh": 0.0, "pt": 0.45, "tx": 0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 2, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.8, "pt": 0.0, "tx": 1, "mw": 1.25},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.9, "sh": 0.8, "pt": 0.0, "tx": 1, "mw": 0.82, "mh": 0.8},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.55, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1, "cnw": 0.75},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 0, "so": 1.0, "nk": 0.0, "ln": 0.06, "op": 0.92, "sh": 0.6, "pt": 0.0, "tx": 1, "cnw": 1.3},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.6, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.24, "op": 0.92, "sh": 0.5, "pt": 0.0, "tx": 1, "tri": 1.0, "cnw": 0.8},
	{"ch": 0.4, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.0, "nk": 0.0, "ln": 0.04, "op": 0.92, "sh": 0.6, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.6, "cn": 1.0, "mu": 0, "so": 1.0, "nk": 0.0, "ln": 0.06, "op": 0.92, "sh": 0.6, "pt": 0.0, "tx": 1, "cnw": 1.3},
	{"ch": 0.12, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 4, "so": 1.0, "nk": 0.25, "ln": 0.3, "op": 0.97, "sh": 0.8, "pt": 0.0, "tx": 1, "sq": 0.8, "rd": 0.8, "cl": 1.0, "hw": 0.9, "cnw": 1.5},
	{"ch": 0.14, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.46, "op": 0.95, "sh": 0.0, "pt": 0.05, "tx": 1, "rd": 1.2, "wild": 0.4, "cl": 1.0, "hw": 0.9, "cnw": 2.3},
	{"ch": 0.25, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 8, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.94, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.6, "mu": 6, "so": 1.0, "nk": 0.0, "ln": 0.06, "op": 0.94, "sh": 0.5, "pt": 0.0, "tx": 1},
	{"ch": 0.25, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 6, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.94, "sh": 0.4, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.0, "sd": 1.0, "jw": 0.0, "cn": 0.0, "mu": 0, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1, "sdl": 1.0},
	{"ch": 0.0, "sd": 1.0, "jw": 1.0, "cn": 0.45, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.02, "op": 0.9, "sh": 0.9, "pt": 0.0, "tx": 1, "thin": 1.0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.6, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.3, "ln": 0.0, "op": 0.45, "sh": 0.0, "pt": 0.1, "tx": 0},
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.2, "op": 0.95, "sh": 0.4, "pt": 0.0, "tx": 1, "fd": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 1.5},
	{"ch": 0.18, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.12, "op": 0.95, "sh": 0.7, "pt": 0.0, "tx": 1, "cut": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 1.5},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 3, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.97, "sh": 0.4, "pt": 0.0, "tx": 1, "mw": 1.12, "mh": 1.3},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 0, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.9, "sh": 0.5, "pt": 0.0, "tx": 1, "sl": 2.2},
	{"ch": 0.14, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.5, "op": 0.96, "sh": 0.1, "pt": 0.0, "tx": 1, "rd": 1.1, "fk": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 2.3},
	{"ch": 0.15, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 6, "so": 1.0, "nk": 0.25, "ln": 0.45, "op": 0.96, "sh": 0.1, "pt": 0.0, "tx": 1, "rd": 1.1, "cl": 1.0, "hw": 0.9, "cnw": 2.3},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 2, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.9, "sh": 0.7, "pt": 0.0, "tx": 1},
	{"ch": 0.45, "sd": 0.7, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.93, "sh": 0.5, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.06, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.94, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.9, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.14, "op": 0.93, "sh": 0.6, "pt": 0.0, "tx": 1, "ci": 1.0, "tri": 0.8},
	{"ch": 0.22, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 4, "so": 1.0, "nk": 0.0, "ln": 0.02, "op": 0.64, "sh": 0.15, "pt": 0.03, "tx": 0, "cl": 1.0},
	{"ch": 0.3, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.42, "op": 0.72, "sh": 0.0, "pt": 0.3, "tx": 1, "pp": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 2.3},
	{"ch": 0.3, "sd": 0.8, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.3, "ln": 0.0, "op": 0.22, "sh": 0.0, "pt": 0.2, "tx": 0}, # por fazer leve
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.01, "op": 0.6, "sh": 0.1, "pt": 0.05, "tx": 0, "cl": 1.0}, # barba de três dias
	{"ch": 0.12, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.04, "op": 0.9, "sh": 0.7, "pt": 0.0, "tx": 1, "cl": 1.0}, # curta aparada alta
	{"ch": 0.34, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.04, "op": 0.9, "sh": 0.8, "pt": 0.0, "tx": 1, "cl": 1.0}, # curta com contorno baixo
	{"ch": 0.17, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.14, "op": 0.95, "sh": 0.2, "pt": 0.0, "tx": 1, "rd": 1.1, "cl": 1.0, "hw": 0.9, "cnw": 1.5}, # média arredondada
	{"ch": 0.15, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.08, "op": 0.94, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0}, # cheia curta
	{"ch": 0.3, "sd": 0.6, "jw": 0.9, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.0, "ln": 0.02, "op": 0.5, "sh": 0.0, "pt": 0.55, "tx": 1, "cl": 1.0}, # rala desigual
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.6, "mu": 0, "so": 1.0, "nk": 0.0, "ln": 0.02, "op": 0.85, "sh": 0.5, "pt": 0.0, "tx": 1}, # cavanhaque curto
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.65, "mu": 2, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.88, "sh": 0.6, "pt": 0.0, "tx": 1}, # cavanhaque e bigode fino
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.7, "nk": 0.0, "ln": 0.0, "op": 0.85, "sh": 0.5, "pt": 0.0, "tx": 1}, # bigode e mosca curtos
	{"ch": 0.0, "sd": 1.0, "jw": 1.0, "cn": 0.7, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.9, "sh": 0.85, "pt": 0.0, "tx": 1, "thin": 1.0}, # contorno fino com cavanhaque
	{"ch": 0.0, "sd": 0.0, "jw": 0.8, "cn": 1.0, "mu": 0, "so": 1.0, "nk": 0.1, "ln": 0.04, "op": 0.9, "sh": 0.5, "pt": 0.0, "tx": 1}, # queixo e mandíbula
	{"ch": 0.18, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.06, "op": 0.93, "sh": 0.6, "pt": 0.0, "tx": 1, "fd": 1.0, "cl": 1.0}, # cheia com degradê curto
	{"ch": 0.22, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.02, "op": 0.78, "sh": 0.15, "pt": 0.03, "tx": 1, "cl": 1.0}, # barba de dez dias
	{"ch": 0.0, "sd": 0.0, "jw": 0.4, "cn": 0.8, "mu": 1, "so": 0.8, "nk": 0.0, "ln": 0.0, "op": 0.35, "sh": 0.0, "pt": 0.2, "tx": 0}, # queixo sombreado
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.95, "sh": 0.5, "pt": 0.0, "tx": 1, "mw": 1.08, "mh": 1.15}, # bigode cheio curto
	{"ch": 0.15, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.16, "op": 0.95, "sh": 0.8, "pt": 0.0, "tx": 1, "sq": 0.9, "cl": 1.0, "hw": 0.9, "cnw": 1.5}, # média quadrada
	{"ch": 0.15, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.3, "op": 0.95, "sh": 0.4, "pt": 0.0, "tx": 1, "rd": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 1.5}, # longa aparada
	{"ch": 0.0, "sd": 1.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1, "sdl": 1.0}, # costeletas e bigode
	{"ch": 0.0, "sd": 0.0, "jw": 0.3, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1, "cnw": 1.2}, # cavanhaque largo curto
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.72, "sh": 0.3, "pt": 0.02, "tx": 0, "cl": 1.0}, # por fazer marcada
	{"ch": 0.4, "sd": 0.8, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.04, "op": 0.85, "sh": 0.2, "pt": 0.25, "tx": 1, "cl": 1.0}, # curta rala nas bochechas
	{"ch": 0.0, "sd": 0.0, "jw": 0.25, "cn": 0.85, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.02, "op": 0.9, "sh": 0.7, "pt": 0.0, "tx": 1}, # âncora curta
	{"ch": 0.1, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.22, "op": 0.98, "sh": 0.2, "pt": 0.0, "tx": 1, "rd": 1.15, "cl": 1.0, "hw": 0.9, "cnw": 1.5}, # cheia densa
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.8, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.08, "op": 0.95, "sh": 0.7, "pt": 0.0, "tx": 1, "cnw": 0.8, "mh": 0.8}, # cavanhaque de ponta com bigode
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.7, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.02, "op": 0.92, "sh": 0.8, "pt": 0.0, "tx": 1, "cnw": 0.9}, # círculo aparado
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 2, "so": 0.7, "nk": 0.0, "ln": 0.0, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1}, # bigode fino e mosca
	{"ch": 0.0, "sd": 1.0, "jw": 1.0, "cn": 0.6, "mu": 0, "so": 0.0, "nk": 0.0, "ln": 0.02, "op": 0.88, "sh": 0.9, "pt": 0.0, "tx": 1, "thin": 1.0}, # contorno fino
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1, "fd": 1.0, "cl": 1.0}, # barba curta com degradê
	{"ch": 0.3, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.93, "sh": 0.8, "pt": 0.0, "tx": 1, "cl": 1.0}, # cheia aparada baixa
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.8, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.25, "op": 0.92, "sh": 0.3, "pt": 0.0, "tx": 1, "cnw": 0.95, "tri": 0.6}, # cavanhaque longo pontudo
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.85, "sh": 0.2, "pt": 0.04, "tx": 1, "cl": 1.0}, # barba de duas semanas
	{"ch": 0.0, "sd": 0.0, "jw": 0.5, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.04, "op": 0.9, "sh": 0.5, "pt": 0.0, "tx": 1}, # bigode e barba no queixo
	{"ch": 0.3, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.4, "ln": 0.0, "op": 0.22, "sh": 0.0, "pt": 0.2, "tx": 0}, # por fazer leve
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.95, "sh": 0.5, "pt": 0.0, "tx": 1, "mw": 1.1, "mh": 1.15}, # bigode grosso com mosca
	{"ch": 0.12, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.3, "op": 0.97, "sh": 0.2, "pt": 0.0, "tx": 1, "rd": 1.2, "cl": 1.0, "hw": 0.9, "cnw": 1.5}, # cheia volumosa
	{"ch": 0.18, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.1, "op": 0.95, "sh": 0.8, "pt": 0.0, "tx": 1, "sq": 0.8, "cl": 1.0}, # barba quadrada curta
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.7, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.55, "sh": 0.2, "pt": 0.4, "tx": 1}, # cavanhaque ralo
	{"ch": 0.0, "sd": 1.0, "jw": 0.0, "cn": 0.0, "mu": 0, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1, "sdl": 1.0}, # costeletas longas
	{"ch": 0.35, "sd": 0.7, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.02, "op": 0.6, "sh": 0.5, "pt": 0.45, "tx": 1, "cl": 1.0}, # barba rala com bigode
	{"ch": 0.1, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.32, "op": 0.98, "sh": 0.1, "pt": 0.0, "tx": 1, "rd": 1.35, "cnw": 1.9, "hw": 0.9, "cl": 1.0}, # cheia longa e volumosa
	{"ch": 0.14, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.07, "op": 0.96, "sh": 0.1, "pt": 0.0, "tx": 1, "rd": 1.3, "cr": 1.0, "cnw": 1.6, "hw": 0.9, "cl": 1.0}, # cheia cacheada volumosa
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.94, "sh": 0.3, "pt": 0.0, "tx": 1, "cr": 1.0, "cl": 1.0}, # crespa curta
	{"ch": 0.12, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.16, "op": 0.97, "sh": 0.05, "pt": 0.0, "tx": 1, "rd": 1.25, "cr": 1.0, "cnw": 1.9, "hw": 0.9, "cl": 1.0}, # crespa longa
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.8, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.12, "op": 0.92, "sh": 0.4, "pt": 0.0, "tx": 1, "cr": 1.0}, # cavanhaque crespo
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.08, "op": 0.95, "sh": 1.0, "pt": 0.0, "tx": 1, "cr": 1.0, "cl": 1.0}, # crespa com contorno navalhado
	{"ch": 0.28, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.4, "ln": 0.0, "op": 0.42, "sh": 0.0, "pt": 0.1, "tx": 0, "ov": 4}, # por fazer com cavanhaque
	{"ch": 0.28, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.4, "ln": 0.0, "op": 0.42, "sh": 0.0, "pt": 0.1, "tx": 0, "ov": 7}, # por fazer com bigode e cavanhaque
	{"ch": 0.28, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.4, "ln": 0.0, "op": 0.42, "sh": 0.0, "pt": 0.1, "tx": 0, "ov": 21}, # por fazer com bigode grosso
	{"ch": 0.28, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.4, "ln": 0.0, "op": 0.42, "sh": 0.0, "pt": 0.1, "tx": 0, "ov": 12}, # por fazer com mosca
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.75, "mu": 0, "so": 1.0, "nk": 0.0, "ln": 0.06, "op": 0.92, "sh": 0.5, "pt": 0.0, "tx": 1, "bl": 1.0}, # cavanhaque descolorido
	{"ch": 0.25, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.88, "sh": 0.3, "pt": 0.0, "tx": 1, "bl": 1.0, "cl": 1.0}, # curta descolorida
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.7, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.9, "sh": 0.5, "pt": 0.0, "tx": 1, "bl": 1.0}, # bigode e cavanhaque descoloridos
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.06, "op": 0.95, "sh": 0.9, "pt": 0.0, "tx": 1, "cut": 2.0, "cl": 1.0}, # barba com dois riscos
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.8, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.93, "sh": 0.7, "pt": 0.0, "tx": 1, "ci": 1.0, "gap": 1.0}, # cavanhaque com risco no meio
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.75, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.12, "op": 0.93, "sh": 0.4, "pt": 0.0, "tx": 1, "cnw": 0.85, "brd": 0.25}, # cavanhaque trançado
	{"ch": 0.14, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.35, "op": 0.95, "sh": 0.1, "pt": 0.0, "tx": 1, "pp": 1.0, "brd": 0.3, "cl": 1.0, "hw": 0.9, "cnw": 1.5}, # longa com trança no queixo
	{"ch": 0.14, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.28, "op": 0.96, "sh": 1.0, "pt": 0.0, "tx": 1, "pp": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 1.5}, # pontuda desenhada
	{"ch": 0.16, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.2, "op": 0.94, "sh": 0.0, "pt": 0.04, "tx": 1, "rd": 1.1, "wild": 0.7, "cl": 1.0, "hw": 0.9, "cnw": 1.5}, # cheia média desalinhada
	{"ch": 0.22, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.18, "op": 0.93, "sh": 0.4, "pt": 0.0, "tx": 1, "fd": 1.0, "pp": 1.0, "cl": 1.0, "hw": 0.9, "cnw": 1.5}, # curta com queixo pontudo
	{"ch": 0.16, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.25, "ln": 0.12, "op": 0.95, "sh": 0.1, "pt": 0.0, "tx": 1, "pp": 1.0, "cr": 1.0, "cnw": 1.5, "hw": 0.6, "cl": 1.0}, # crespa pontuda
	{"ch": 0.28, "sd": 0.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.04, "op": 0.86, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0}, # curta sem costeletas
	{"ch": 0.0, "sd": 0.0, "jw": 0.3, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.36, "sh": 0.0, "pt": 0.1, "tx": 0}, # por fazer no queixo e bigode
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.12, "op": 0.93, "sh": 0.6, "pt": 0.0, "tx": 1, "cl": 1.0}, # média com pescoço aparado
	{"ch": 0.36, "sd": 0.9, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.1, "ln": 0.09, "op": 0.8, "sh": 0.1, "pt": 0.35, "tx": 1, "cl": 1.0}, # cheia rala nas bochechas
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.7, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.62, "sh": 0.2, "pt": 0.4, "tx": 1}, # cavanhaque com bigode ralo
	{"ch": 0.0, "sd": 1.0, "jw": 1.0, "cn": 0.85, "mu": 0, "so": 0.6, "nk": 0.0, "ln": 0.04, "op": 0.9, "sh": 0.6, "pt": 0.0, "tx": 1}, # contorno com queixo cheio
	{"ch": 0.22, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.55, "sh": 0.7, "pt": 0.03, "tx": 0, "cl": 1.0}, # três dias com contorno
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.16, "op": 0.94, "sh": 0.3, "pt": 0.0, "tx": 1, "pp": 0.6, "cl": 1.0, "hw": 0.9, "cnw": 1.3}, # média pontuda curta
	{"ch": 0.1, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.1, "ln": 0.07, "op": 0.92, "sh": 0.2, "pt": 0.0, "tx": 1, "cl": 1.0}, # cheia curta com bochecha alta
	{"ch": 0.28, "sd": 0.55, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.15, "ln": 0.34, "op": 0.94, "sh": 0.3, "pt": 0.0, "tx": 1, "fd": 1.0, "pp": 0.8, "cl": 1.0, "hw": 0.7, "cnw": 1.3}, # longa com laterais curtas
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.75, "ln": 0.1, "op": 0.9, "sh": 0.0, "pt": 0.1, "tx": 1, "cl": 1.0}, # cheia com pescoço por aparar
	{"ch": 0.36, "sd": 0.6, "jw": 0.7, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.05, "ln": 0.02, "op": 0.5, "sh": 0.0, "pt": 0.9, "tx": 1}, # falhada de jovem
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.6, "mu": 1, "mw": 1.05, "mh": 1.12, "so": 1.0, "nk": 0.0, "ln": 0.02, "op": 0.84, "sh": 0.15, "pt": 0.05, "tx": 1}, # bigode grosso com cavanhaque curto
	{"ch": 0.24, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "mw": 1.12, "mh": 1.25, "so": 1.0, "nk": 0.0, "ln": 0.05, "op": 0.88, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0}, # bigode caído com barba curta
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "mh": 0.5, "mw": 0.86, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.83, "sh": 0.6, "pt": 0.0, "tx": 1},
	{"ch": 0.24, "sd": 0.45, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.6, "nk": 0.06, "ln": 0.07, "op": 0.87, "sh": 0.65, "pt": 0.0, "tx": 1, "fd": 1.0},
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 0, "so": 0.75, "nk": 0.0, "ln": 0.28, "op": 0.92, "sh": 0.3, "pt": 0.0, "tx": 1, "fk": 1.0, "cnw": 1.45},
	{"ch": 0.32, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "mw": 1.16, "mh": 1.3, "so": 1.0, "nk": 0.1, "ln": 0.1, "op": 0.92, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0}, # cheia com bigode grosso
	{"ch": 0.1, "sd": 0.85, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.05, "ln": 0.04, "op": 0.86, "sh": 0.55, "pt": 0.0, "tx": 1, "cl": 1.0}, # curta com bochecha baixa
	{"ch": 0.3, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.08, "ln": 0.17, "op": 0.9, "sh": 0.2, "pt": 0.0, "tx": 1, "rd": 0.6, "cl": 1.0, "hw": 0.25}, # média arredondada
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 1.0, "ci": 1.0, "cnw": 1.35, "nk": 0.0, "ln": 0.05, "op": 0.88, "sh": 0.5, "pt": 0.0, "tx": 1}, # cavanhaque largo com bigode
	{"ch": 0.22, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.04, "ln": 0.025, "op": 0.8, "sh": 0.7, "pt": 0.0, "tx": 1, "cl": 1.0}, # cheia aparada rente
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 1.0, "nk": 0.2, "ln": 0.11, "op": 0.97, "sh": 0.25, "pt": 0.0, "tx": 1, "cl": 1.0, "rd": 1.0, "hw": 0.9, "cnw": 1.45}, # cáucaso sem bigode
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 5, "so": 1.0, "nk": 0.2, "ln": 0.1, "op": 0.96, "sh": 0.25, "pt": 0.0, "tx": 1, "cl": 1.0, "rd": 1.0, "hw": 0.9, "cnw": 1.45}, # cáucaso com bigode aparado
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.05, "ln": 0.09, "op": 0.96, "sh": 0.45, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.95, "cnw": 1.3}, # cheia aparada com bigode cheio
	{"ch": 0.22, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.04, "op": 0.92, "sh": 0.7, "pt": 0.0, "tx": 1, "fd": 1.0, "cl": 1.0}, # curta com degradê alto
	{"ch": 0.24, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.2, "ln": 0.0, "op": 0.55, "sh": 0.1, "pt": 0.05, "tx": 0, "ov": 21}, # bigode grosso com barba de uma semana
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 1.0, "nk": 0.25, "ln": 0.22, "op": 0.97, "sh": 0.2, "pt": 0.0, "tx": 1, "cl": 1.0, "rd": 1.0, "hw": 0.9, "cnw": 1.5}, # longa do cáucaso sem bigode
	# 1.95.0
	{"kind": 1, "ch": 0.18, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.0, "ln": 0.0, "op": 0.53, "sh": 0.88, "pt": 0.0, "tx": 0, "fd": 1.0, "mh": 0.68}, # Sombra com costeletas em degradê
	{"kind": 1, "ch": 0.35, "sd": 1.0, "jw": 0.8, "cn": 1.0, "mu": 5, "so": 0.8, "nk": 0.025, "ln": 0.015, "op": 0.73, "sh": 0.38, "pt": 0.26, "tx": 0, "cnw": 1.45}, # Por fazer com queixo marcado
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.8, "pt": 0.0, "tx": 1, "mh": 1.44, "mw": 1.28}, # Bigode largo com pontas baixas
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 5, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.7, "pt": 0.0, "tx": 1, "mh": 0.82, "mw": 1.07}, # Bigode fino com ponta levantada
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 0, "so": 0.93, "nk": 0.0, "ln": 0.16, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "cnw": 0.86, "rd": 0.36, "tri": 0.47, "sl": 2.15}, # Cavanhaque em gota sem bigode
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 0.94, "nk": 0.0, "ln": 0.31, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "brd": 0.31, "cnw": 0.98, "sl": 1.8, "tri": 0.36, "mh": 1.12}, # Cavanhaque trançado com bigode
	{"kind": 4, "ch": 0.14, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.075, "ln": 0.048, "op": 0.92, "sh": 0.79, "pt": 0.0, "tx": 1, "rd": 1.0, "cl": 1.0, "fd": 1.0, "cnw": 1.12}, # Barba curta com linha curva
	{"kind": 4, "ch": 0.32, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.42, "nk": 0.075, "ln": 0.05, "op": 0.92, "sh": 0.83, "pt": 0.0, "tx": 1, "fd": 1.0, "hw": 0.9, "cl": 1.0}, # Barba curta sem bigode em degradê
	{"kind": 4, "ch": 0.22, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.075, "ln": 0.07, "op": 0.92, "sh": 0.78, "pt": 0.0, "tx": 1, "cut": 2, "mh": 0.74, "fd": 1.0, "cl": 1.0}, # Barba curta com dois riscos
	{"kind": 5, "ch": 0.27, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.075, "ln": 0.21, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "cr": 1.0, "rd": 1.0, "hw": 0.68, "cnw": 1.38}, # Média crespa arredondada
	{"kind": 5, "ch": 0.15, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 5, "so": 0.8, "nk": 0.075, "ln": 0.175, "op": 0.92, "sh": 0.84, "pt": 0.0, "tx": 1, "cl": 1.0, "fd": 1.0, "hw": 1.0, "cnw": 1.56}, # Média quadrada em degradê
	{"kind": 5, "ch": 0.35, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.37, "nk": 0.075, "ln": 0.18, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "cnw": 1.14, "hw": 0.35, "cl": 1.0, "mw": 0.79, "mh": 1.34}, # Média com bigode separado
	{"kind": 6, "ch": 0.29, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 2, "so": 0.97, "nk": 0.075, "ln": 0.35, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "cnw": 0.82, "cl": 1.0, "fd": 1.0}, # Longa afunilada com bigode fino
	{"kind": 6, "ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.95, "nk": 0.14, "ln": 0.39, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "fk": 1.0, "cnw": 1.39, "hw": 0.66}, # Longa bifurcada sem bigode
	{"kind": 6, "ch": 0.36, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.075, "ln": 0.33, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "cnw": 1.47, "hw": 0.75, "cr": 1.0, "rd": 1.0, "fd": 1.0, "mh": 1.25}, # Longa crespa com laterais baixas
	{"kind": 6, "ch": 0.15, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.18, "ln": 0.38, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "cnw": 1.6, "hw": 0.95, "mw": 1.14, "mh": 1.28, "rd": 1.0}, # Longa arredondada com bigode cheio
	# 1.96.0
	{"kind": 1, "ch": 0.12, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 2, "so": 0.8, "nk": 0.02, "ln": 0.009, "op": 0.45, "sh": 0.69, "pt": 0.09, "tx": 0}, # Sombra alta com bigode fino
	{"kind": 1, "ch": 0.31, "sd": 1.0, "jw": 0.62, "cn": 0.56, "mu": 1, "so": 0.32, "nk": 0.04, "ln": 0.019, "op": 0.65, "sh": 0.38, "pt": 0.46, "tx": 0}, # Por fazer com falhas no queixo
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 6, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "mh": 0.84, "sl": 1.23, "mw": 0.91}, # Bigode guidão com mosca
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 5, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "mh": 1.0, "mw": 1.34}, # Bigode de pontas longas
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "mh": 1.21, "mw": 1.1, "salt": 0.56}, # Bigode cheio grisalho
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 2, "so": 0.8, "nk": 0.0, "ln": 0.11, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "tri": 0.81, "sl": 1.58, "cnw": 1.27, "mh": 0.88}, # Cavanhaque curto em V
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.0, "ln": 0.145, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "sq": 0.91, "sl": 1.56, "cnw": 1.45, "mh": 1.28, "mw": 1.21}, # Cavanhaque largo e quadrado
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 0, "so": 0.8, "nk": 0.0, "ln": 0.205, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "tri": 0.3, "sl": 1.86, "cnw": 0.72, "salt": 0.57}, # Cavanhaque estreito grisalho
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.0, "ln": 0.205, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "brd": 0.24, "twins": 1, "cnw": 1.31, "sl": 1.52, "mw": 0.86}, # Cavanhaque duplo trançado
	{"kind": 4, "ch": 0.4, "sd": 1.0, "jw": 0.91, "cn": 1.0, "mu": 2, "so": 0.8, "nk": 0.075, "ln": 0.039, "op": 0.92, "sh": 0.91, "pt": 0.0, "tx": 1, "fd": 1.0, "tri": 0.46, "mw": 0.91}, # Curta com costeletas em ponta
	{"kind": 4, "ch": 0.21, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 1.0, "nk": 0.075, "ln": 0.054, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "sl": 1.51, "fd": 1.0, "cl": 1.0, "hw": 0.57}, # Curta com mosca destacada
	{"kind": 4, "ch": 0.16, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.075, "ln": 0.069, "op": 0.92, "sh": 0.76, "pt": 0.0, "tx": 1, "salt": 0.49, "fd": 1.0, "cnw": 1.24, "cl": 1.0}, # Curta com laterais grisalhas
	{"kind": 4, "ch": 0.23, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.075, "ln": 0.076, "op": 0.92, "sh": 0.73, "pt": 0.0, "tx": 1, "cut": 1, "cr": 1.0, "cnw": 1.25, "rd": 0.59}, # Curta crespa com risca
	{"kind": 5, "ch": 0.155, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.075, "ln": 0.238, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "sq": 1.0, "cnw": 1.57, "fd": 1.0, "mh": 1.13, "hw": 0.95}, # Média de ponta quadrada
	{"kind": 5, "ch": 0.265, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.39, "nk": 0.075, "ln": 0.183, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "rd": 0.83, "cnw": 1.27, "cr": 1.0, "hw": 0.62}, # Média crespa sem bigode
	{"kind": 5, "ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 2, "so": 0.8, "nk": 0.075, "ln": 0.246, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "tri": 0.79, "cnw": 1.28, "fd": 1.0, "mw": 1.22}, # Média em V com bigode fino
	{"kind": 5, "ch": 0.18, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.075, "ln": 0.219, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "salt": 0.66, "rd": 0.75, "fd": 1.0, "cnw": 1.26, "hw": 0.87}, # Média grisalha e arredondada
	{"kind": 6, "ch": 0.24, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.8, "nk": 0.144, "ln": 0.341, "op": 0.92, "sh": 0.65, "pt": 0.0, "tx": 1, "sq": 1.0, "cnw": 1.64}, # Longa quadrada sem bigode
	{"kind": 6, "ch": 0.19, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.136, "ln": 0.303, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "brd": 0.29, "twins": 1, "cnw": 1.36, "tri": 0.27, "mh": 1.11}, # Longa com duas tranças
	{"kind": 6, "ch": 0.24, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.8, "nk": 0.146, "ln": 0.425, "op": 0.92, "sh": 0.38, "pt": 0.0, "tx": 1, "salt": 0.61, "tri": 0.87, "cnw": 1.39, "mh": 1.15, "hw": 0.96}, # Longa em V grisalha
	{"kind": 1, "ch": 0.32, "sd": 0.7, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.0, "op": 0.5, "sh": 0.16, "pt": 0.09, "tx": 0, "cl": 0.9}, # Sombra de um dia
	{"kind": 1, "ch": 0.23, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.0, "op": 0.6, "sh": 0.55, "pt": 0.13, "tx": 0, "ov": 5, "cl": 1.0, "mw": 0.92}, # Sombra rala com bigode natural
	{"kind": 1, "ch": 0.27, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.0, "nk": 0.07, "ln": 0.011, "op": 0.79, "sh": 0.29, "pt": 0.0, "tx": 0, "fd": 0.78, "cl": 1.0}, # Sombra rente sem bigode
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "mh": 1.24, "mw": 1.23, "split": 0.031, "splay": 0.64}, # Bigode dividido com pontas cheias
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 2, "so": 0.91, "nk": 0.0, "ln": 0.0, "op": 0.91, "sh": 0.79, "pt": 0.0, "tx": 1, "mh": 0.9, "mw": 1.04, "sl": 1.16}, # Bigode lápis com mosca estreita
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 8, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "mh": 1.15, "mw": 1.07, "salt": 0.4, "splay": 0.42}, # Bigode caído sal e pimenta
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.0, "ln": 0.074, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "mw": 1.16, "mh": 1.12, "cnw": 1.15, "sl": 1.6, "rd": 0.52, "split": 0.032}, # Cavanhaque curto com bigode dividido
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.46, "cn": 1.0, "mu": 2, "so": 0.71, "nk": 0.0, "ln": 0.146, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cnw": 1.35, "sl": 1.61, "thin": 1.0, "tri": 0.35}, # Âncora com bigode fino e queixo cheio
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 0, "so": 0.0, "nk": 0.0, "ln": 0.168, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cnw": 1.15, "sl": 1.15, "rd": 0.4, "cr": 1.0}, # Cavanhaque crespo sem bigode
	{"kind": 4, "ch": 0.3, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.059, "op": 0.91, "sh": 0.87, "pt": 0.0, "tx": 1, "mw": 1.15, "mh": 1.33, "fd": 0.75, "splay": 0.37}, # Curta marcada com bigode espesso
	{"kind": 4, "ch": 0.34, "sd": 0.33, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.039, "op": 0.91, "sh": 0.36, "pt": 0.06, "tx": 1, "cl": 1.0, "fd": 1.0}, # Curta com costeletas baixas
	{"kind": 4, "ch": 0.28, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.23, "nk": 0.07, "ln": 0.082, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cl": 1.0, "mw": 0.87, "split": 0.024, "warm": 0.44}, # Curta ruiva com bigode separado
	{"kind": 5, "ch": 0.23, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.204, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.78, "cnw": 1.4, "rd": 0.4, "chin_salt": 0.77}, # Média com fios brancos no queixo
	{"kind": 5, "ch": 0.34, "sd": 0.19, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.184, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cl": 1.0, "fd": 1.0, "mh": 1.31, "rd": 0.67, "cnw": 1.22}, # Média com costeletas raspadas
	{"kind": 5, "ch": 0.23, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.237, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cr": 1.0, "tri": 0.7, "fd": 0.55, "cnw": 1.38, "sl": 1.58, "cl": 1.0}, # Média crespa com queixo em V
	{"kind": 6, "ch": 0.29, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.0, "nk": 0.15, "ln": 0.392, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "rd": 0.91, "cl": 1.0, "cnw": 1.43, "hw": 0.77}, # Longa arredondada sem bigode
	{"kind": 6, "ch": 0.23, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.15, "ln": 0.353, "op": 0.91, "sh": 0.74, "pt": 0.0, "tx": 1, "sq": 0.89, "cl": 1.0, "mw": 1.18, "mh": 1.29, "cnw": 1.56, "hw": 0.81, "fd": 0.8}, # Longa esculpida com bigode cheio
	{"kind": 6, "ch": 0.18, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.14, "ln": 0.434, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "mw": 1.18, "sl": 1.54, "cnw": 1.45, "rd": 0.43, "cl": 1.0, "hw": 0.62, "wave": 0.78, "chin_salt": 0.48}, # Longa ondulada com centro grisalho
	{"kind": 1, "ch": 0.38, "sd": 0.7, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.41, "nk": 0.07, "ln": 0.0, "op": 0.71, "sh": 0.09, "pt": 0.48, "tx": 0, "cl": 0.9}, # Sombra de dois dias com falhas no queixo
	{"kind": 1, "ch": 0.28, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.0, "nk": 0.07, "ln": 0.011, "op": 0.79, "sh": 0.29, "pt": 0.083, "tx": 0, "fd": 0.41, "cl": 1.0, "wing": 0.87}, # Sombra com costeletas grisalhas
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 3, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.91, "sh": 0.49, "pt": 0.0, "tx": 1, "mh": 1.07, "mw": 1.26, "split": 0.011, "splay": 0.82}, # Bigode cheio com pontas caídas
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 2, "so": 0.83, "nk": 0.0, "ln": 0.105, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "mw": 1.06, "mh": 1.21, "cnw": 1.21, "sl": 1.6, "rd": 0.83, "split": 0.008}, # Cavanhaque oval com bigode leve
	{"kind": 4, "ch": 0.3, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.037, "op": 0.91, "sh": 0.39, "pt": 0.15, "tx": 1, "mw": 0.92, "mh": 0.95, "fd": 0.52, "splay": 0.37, "chin_salt": 0.49}, # Barba à máquina com queixo claro
	{"kind": 4, "ch": 0.24, "sd": 0.33, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.079, "op": 0.91, "sh": 0.49, "pt": 0.12, "tx": 1, "cl": 1.0, "fd": 0.22, "wing": 0.99}, # Curta com costeletas prateadas
	{"kind": 4, "ch": 0.36, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.09, "op": 0.91, "sh": 0.61, "pt": 0.0, "tx": 1, "mw": 0.99, "mh": 0.95, "fd": 0.75, "splay": 0.37, "cr": 0.96, "rd": 0.86}, # Curta crespa com contorno baixo
	{"kind": 5, "ch": 0.25, "sd": 0.19, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.181, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cl": 1.0, "fd": 0.27, "mh": 1.14, "rd": 0.67, "cnw": 1.22, "wing": 0.95, "wave": 0.46}, # Média penteada com têmporas brancas
	{"kind": 5, "ch": 0.23, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.11, "nk": 0.07, "ln": 0.196, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.78, "cnw": 1.4, "rd": 0.78, "chin_salt": 0.0, "wave": 0.86, "fd": 0.66}, # Média ondulada sem bigode
	{"kind": 5, "ch": 0.31, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.268, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cr": 0.56, "tri": 0.91, "fd": 0.55, "cnw": 1.38, "sl": 1.58, "cl": 1.0, "chin_salt": 0.89, "wing": 0.71}, # Barba em V com pontas brancas
	{"kind": 6, "ch": 0.255, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.15, "ln": 0.373, "op": 0.91, "sh": 0.74, "pt": 0.09, "tx": 1, "sq": 0.41, "cl": 1.0, "mw": 1.18, "mh": 1.29, "cnw": 1.56, "hw": 0.81, "fd": 0.43, "wing": 0.91, "salt": 0.27, "rd": 0.58}, # Longa em degradê sal e pimenta
	{"kind": 6, "ch": 0.27, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.0, "nk": 0.15, "ln": 0.417, "op": 0.91, "sh": 0.37, "pt": 0.0, "tx": 1, "rd": 0.95, "cl": 1.0, "cnw": 1.43, "hw": 0.77, "mw": 1.16, "mh": 1.21, "cr": 0.96, "wave": 0.69}, # Longa crespa com queixo arredondado
	{"kind": 1, "ch": 0.39, "sd": 0.72, "jw": 0.94, "cn": 1.0, "mu": 1, "so": 0.32, "nk": 0.07, "ln": 0.0, "op": 0.48, "sh": 0.13, "pt": 0.15, "tx": 0, "cl": 0.9, "bend": 0.57}, # Sombra leve no contorno
	{"kind": 1, "ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.41, "nk": 0.07, "ln": 0.011, "op": 0.64, "sh": 0.45, "pt": 0.09, "tx": 0, "fd": 0.97, "cl": 1.0}, # Sombra com costeleta em degradê
	{"kind": 1, "ch": 0.23, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.34, "nk": 0.07, "ln": 0.0, "op": 0.64, "sh": 0.55, "pt": 0.24, "tx": 0, "ov": 208, "cl": 1.0, "mw": 0.92}, # Por fazer com bigode cheio
	{"kind": 1, "ch": 0.23, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.0, "nk": 0.07, "ln": 0.011, "op": 0.78, "sh": 0.29, "pt": 0.054, "tx": 0, "fd": 0.12, "cl": 1.0, "wing": 0.63, "salt": 0.29}, # Sombra de três dias com fios brancos
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 5, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.91, "sh": 0.68, "pt": 0.0, "tx": 1, "mh": 0.94, "mw": 1.19, "sl": 1.16, "split": 0.019}, # Bigode fino de pontas altas
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.85, "sh": 0.24, "pt": 0.0, "tx": 1, "mh": 1.13, "mw": 1.11, "split": 0.018, "splay": 0.24}, # Bigode reto com pontas naturais
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 8, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.91, "sh": 0.4, "pt": 0.0, "tx": 1, "mh": 1.21, "mw": 1.13, "split": 0.013, "splay": 0.72, "salt": 0.41}, # Bigode de morsa sal e pimenta
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 3, "so": 0.71, "nk": 0.0, "ln": 0.0, "op": 0.91, "sh": 0.49, "pt": 0.0, "tx": 1, "mh": 1.16, "mw": 1.17, "split": 0.019, "splay": 0.54, "sl": 0.79}, # Bigode caído e mosca curta
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 0, "so": 0.46, "nk": 0.0, "ln": 0.073, "op": 0.91, "sh": 0.55, "pt": 0.073, "tx": 1, "cnw": 0.85, "sl": 1.15, "rd": 0.39, "cr": 0.0, "tri": 0.26}, # Cavanhaque estreito sem bigode
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.0, "ln": 0.119, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "mw": 1.09, "mh": 1.04, "cnw": 1.18, "sl": 1.6, "rd": 0.22, "split": 0.011, "sq": 0.82}, # Cavanhaque quadrado com bigode
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 0.73, "nk": 0.0, "ln": 0.174, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "mw": 1.08, "mh": 1.21, "cnw": 1.23, "sl": 1.6, "rd": 0.59, "split": 0.008, "chin_salt": 0.67, "wave": 0.8}, # Cavanhaque ondulado de pontas claras
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.46, "cn": 1.0, "mu": 2, "so": 0.64, "nk": 0.0, "ln": 0.076, "op": 0.91, "sh": 0.55, "pt": 0.08, "tx": 1, "cnw": 1.18, "sl": 1.61, "thin": 1.0, "tri": 0.35, "mh": 1.06, "warm": 0.64}, # Âncora curta com fios de cobre
	{"kind": 4, "ch": 0.33, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.046, "op": 0.91, "sh": 0.69, "pt": 0.0, "tx": 1, "mw": 1.09, "mh": 1.02, "fd": 0.75, "splay": 0.37, "bend": 1.0, "rd": 0.76}, # Curta de bochecha baixa em arco
	{"kind": 4, "ch": 0.21, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.079, "op": 0.91, "sh": 0.87, "pt": 0.0, "tx": 1, "mw": 0.98, "mh": 1.06, "fd": 0.86, "splay": 0.37, "bend": -0.41, "sq": 0.91}, # Curta em caixa com degradê
	{"kind": 4, "ch": 0.245, "sd": 0.55, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.058, "op": 0.91, "sh": 0.61, "pt": 0.06, "tx": 1, "cl": 1.0, "fd": 1.0, "bend": 0.56, "mw": 1.29, "mh": 1.28, "split": 0.027}, # Curta com bigode e costeleta fina
	{"kind": 4, "ch": 0.245, "sd": 0.76, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.11, "nk": 0.07, "ln": 0.085, "op": 0.91, "sh": 0.79, "pt": 0.0, "tx": 1, "mw": 1.15, "mh": 1.33, "fd": 0.38, "splay": 0.37, "bend": 0.93, "rd": 0.78}, # Curta sem bigode com desenho curvo
	{"kind": 4, "ch": 0.23, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.084, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "mw": 0.99, "mh": 0.95, "fd": 0.74, "splay": 0.37, "cr": 0.96, "rd": 0.86, "bend": 0.36, "chin_salt": 0.7, "wing": 0.47}, # Curta crespa com pontas claras
	{"kind": 5, "ch": 0.171, "sd": 0.19, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.171, "op": 0.91, "sh": 0.53, "pt": 0.0, "tx": 1, "cl": 1.0, "fd": 0.46, "mh": 1.38, "rd": 0.42, "cnw": 1.22, "bend": -0.81, "mw": 1.21}, # Média com bigode grosso e bochecha alta
	{"kind": 5, "ch": 0.24, "sd": 0.19, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.191, "op": 0.91, "sh": 0.74, "pt": 0.0, "tx": 1, "cl": 1.0, "fd": 0.64, "mh": 1.05, "rd": 0.63, "cnw": 1.22, "bend": 0.91, "warm": 0.61}, # Média em arco com centro ruivo
	{"kind": 5, "ch": 0.28, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.197, "op": 0.91, "sh": 0.55, "pt": 0.09, "tx": 1, "cr": 0.76, "tri": 0.43, "fd": 0.57, "cnw": 1.38, "sl": 1.58, "cl": 1.0, "bend": 0.62, "mw": 1.17, "split": 0.025}, # Média de cachos com divisão suave
	{"kind": 5, "ch": 0.24, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 0.11, "nk": 0.07, "ln": 0.183, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.78, "cnw": 1.4, "rd": 0.63, "chin_salt": 0.0, "wave": 0.86, "fd": 0.29, "bend": 0.49, "wing": 0.82}, # Média sem bigode com costeleta prateada
	{"kind": 5, "ch": 0.29, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.261, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.78, "cnw": 1.4, "rd": 0.4, "chin_salt": 0.57, "bend": 0.68, "tri": 0.81, "salt": 0.33, "wing": 0.68, "wave": 0.44}, # Média em ponta sal e pimenta
	{"kind": 6, "ch": 0.29, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.14, "ln": 0.367, "op": 0.91, "sh": 0.53, "pt": 0.0, "tx": 1, "mw": 1.18, "sl": 1.54, "cnw": 1.45, "rd": 0.51, "cl": 1.0, "hw": 0.62, "wave": 0.85, "chin_salt": 0.07, "bend": 0.82, "fd": 0.56}, # Longa ondulada com bochecha em arco
	{"kind": 6, "ch": 0.224, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.15, "ln": 0.429, "op": 0.91, "sh": 0.84, "pt": 0.0, "tx": 1, "sq": 0.82, "cl": 1.0, "mw": 1.22, "mh": 1.13, "cnw": 1.56, "hw": 0.81, "fd": 0.66, "bend": -0.41, "split": 0.033, "splay": 0.75}, # Longa esculpida com bigode em V
	{"kind": 6, "ch": 0.27, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.0, "nk": 0.15, "ln": 0.391, "op": 0.91, "sh": 0.37, "pt": 0.0, "tx": 1, "rd": 0.34, "cl": 1.0, "cnw": 1.43, "hw": 0.77, "mw": 1.16, "mh": 1.21, "cr": 0.82, "wave": 0.69, "bend": 0.48, "tri": 0.82, "wing": 0.69, "chin_salt": 0.84, "fd": 0.58}, # Longa crespa em ponta grisalha
	{"kind": 1, "ch": 0.274, "sd": 0.72, "jw": 0.94, "cn": 1.0, "mu": 1, "so": 0.32, "nk": 0.07, "ln": 0.0, "op": 0.48, "sh": 0.17, "pt": 0.35, "tx": 0, "cl": 0.9, "bend": 0.21, "fd": 0.53, "grain": 0.29}, # Sombra de um dia com falhas
	{"kind": 1, "ch": 0.32, "sd": 0.45, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.41, "nk": 0.07, "ln": 0.011, "op": 0.71, "sh": 0.27, "pt": 0.09, "tx": 0, "fd": 0.97, "cl": 1.0, "bend": 0.51, "grain": 0.67}, # Barba por fazer com costeleta fina
	{"kind": 1, "ch": 0.29, "sd": 0.72, "jw": 0.94, "cn": 1.0, "mu": 1, "so": 0.32, "nk": 0.07, "ln": 0.0, "op": 0.47, "sh": 0.32, "pt": 0.23, "tx": 0, "cl": 0.9, "bend": 0.48, "ov": 211, "grain": 0.62}, # Por fazer com cavanhaque definido
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.85, "sh": 0.52, "pt": 0.0, "tx": 1, "mh": 1.17, "mw": 1.27, "split": 0.071, "splay": 0.29, "grain": 0.55}, # Bigode largo com centro aberto
	{"kind": 2, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 2, "so": 0.91, "nk": 0.0, "ln": 0.0, "op": 0.91, "sh": 0.76, "pt": 0.0, "tx": 1, "mh": 0.83, "mw": 1.17, "sl": 1.16, "split": 0.017, "ov": 235, "grain": 0.33}, # Bigode fino com sombra nos lados
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 0.42, "nk": 0.0, "ln": 0.037, "op": 0.91, "sh": 0.61, "pt": 0.0, "tx": 1, "mw": 1.09, "mh": 0.93, "cnw": 0.88, "sl": 1.6, "rd": 0.22, "split": 0.021, "sq": 0.82, "grain": 0.48}, # Cavanhaque discreto com bigode baixo
	{"kind": 3, "ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 0.73, "nk": 0.0, "ln": 0.169, "op": 0.91, "sh": 0.55, "pt": 0.0, "tx": 1, "mw": 1.08, "mh": 1.21, "cnw": 1.13, "sl": 1.6, "rd": 0.73, "split": 0.027, "chin_salt": 0.0, "wave": 0.4, "cleft": 0.87, "grain": 0.85}, # Cavanhaque cheio com ponta dupla
	{"kind": 4, "ch": 0.289, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.062, "op": 0.91, "sh": 0.67, "pt": 0.0, "tx": 1, "mw": 1.09, "mh": 1.02, "fd": 0.08, "splay": 0.37, "bend": 0.63, "rd": 0.76, "tri": 0.72, "grain": 0.74}, # Curta com costeletas altas e ponta baixa
	{"kind": 4, "ch": 0.249, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.029, "op": 0.91, "sh": 0.93, "pt": 0.0, "tx": 1, "mw": 0.98, "mh": 1.06, "fd": 0.33, "splay": 0.37, "bend": 0.24, "sq": 0.91, "grain": 0.42}, # Curta bem rente com contorno limpo
	{"kind": 4, "ch": 0.234, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.064, "op": 0.91, "sh": 0.64, "pt": 0.0, "tx": 1, "mw": 0.94, "mh": 1.1, "fd": 0.75, "splay": 0.37, "bend": 0.83, "rd": 0.96, "split": 0.055, "grain": 0.63}, # Curta arredondada com bigode separado
	{"kind": 5, "ch": 0.31, "sd": 0.19, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.171, "op": 0.91, "sh": 0.74, "pt": 0.0, "tx": 1, "cl": 1.0, "fd": 0.46, "mh": 1.02, "rd": 0.11, "cnw": 1.22, "bend": 0.36, "mw": 1.11, "sq": 0.84, "grain": 0.79}, # Média de queixo quadrado e laterais baixas
	{"kind": 5, "ch": 0.154, "sd": 0.47, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.146, "op": 0.91, "sh": 0.53, "pt": 0.0, "tx": 1, "cl": 1.0, "fd": 0.97, "mh": 1.14, "rd": 0.92, "cnw": 1.22, "bend": -0.17, "mw": 1.21, "grain": 0.82}, # Média com arco alto e costeletas ralas
	{"kind": 5, "ch": 0.22, "sd": 0.19, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.07, "ln": 0.24, "op": 0.91, "sh": 0.54, "pt": 0.0, "tx": 1, "cl": 1.0, "fd": 0.64, "mh": 1.05, "rd": 0.63, "cnw": 1.22, "bend": 0.53, "warm": 0.61, "cleft": 0.97, "grain": 0.88}, # Média com pontas duplas e centro ruivo
	{"kind": 5, "ch": 0.27, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 2, "so": 0.71, "nk": 0.07, "ln": 0.197, "op": 0.91, "sh": 0.64, "pt": 0.09, "tx": 1, "cr": 0.91, "tri": 0.43, "fd": 0.83, "cnw": 1.38, "sl": 1.58, "cl": 1.0, "bend": 0.62, "mw": 1.11, "split": 0.036, "mh": 0.94, "grain": 0.97}, # Média crespa com bigode estreito
	{"kind": 6, "ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.14, "ln": 0.361, "op": 0.91, "sh": 0.53, "pt": 0.0, "tx": 1, "mw": 1.18, "sl": 1.54, "cnw": 1.45, "rd": 0.51, "cl": 1.0, "hw": 0.62, "wave": 0.85, "chin_salt": 0.52, "bend": 0.67, "fd": 0.56, "cleft": 1.0, "wing": 0.61, "grain": 0.91}, # Longa com ponta dupla grisalha
	{"kind": 6, "ch": 0.222, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 0.71, "nk": 0.15, "ln": 0.337, "op": 0.91, "sh": 0.63, "pt": 0.0, "tx": 1, "sq": 0.94, "cl": 1.0, "mw": 1.13, "mh": 1.13, "cnw": 1.56, "hw": 0.81, "fd": 0.93, "bend": 0.32, "split": 0.033, "splay": 0.75, "rd": 0.05, "grain": 0.87}, # Longa em caixa com laterais em degradê
	# cortes 2026/27: inicio (tools/cortes/gera.py)
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 0.75, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.048, "op": 0.86, "sh": 0.75, "pt": 0.0, "tx": 1, "cl": 1.0, "sq": 0.9, "rd": 0.6, "fd": 0.95, "real": {"bochecha": 2.5, "costeleta": 1.0, "mandibula": 4.0, "queixo": 5.0, "bigode": 4.0, "mosca": 4.0, "linha_bochecha": "media", "linha_pescoco": "alta", "forma": "quadrada", "bigode_forma": "natural", "nitidez": 0.75, "degrade": 0.95}}, # Rente desenhada com costeleta em degradê
	{"ch": 0.26, "sd": 0.42, "jw": 0.42, "cn": 0.42, "mu": 4, "so": 0.42, "nk": 0.12, "ln": 0.021, "op": 0.92, "sh": 0.15, "pt": 0.0, "tx": 1, "cl": 1.0, "real": {"bochecha": 2.0, "costeleta": 2.0, "mandibula": 2.0, "queixo": 2.2, "bigode": 11.0, "mosca": 2.0, "linha_bochecha": "natural", "linha_pescoco": "media", "forma": "natural", "bigode_forma": "chevron", "nitidez": 0.15}}, # Bigode cheio com barba por fazer de 2 mm
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.524, "op": 0.97, "sh": 0.4, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3, "pp": 1.0, "fd": 0.5, "real": {"bochecha": 9.0, "costeleta": 6.0, "mandibula": 24.0, "queixo": 55.0, "bigode": 12.0, "mosca": 18.0, "linha_bochecha": "media", "linha_pescoco": "media", "forma": "ponta", "bigode_forma": "natural", "nitidez": 0.4, "degrade": 0.5}}, # Cheia em bico com laterais curtas
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.124, "op": 0.97, "sh": 0.35, "pt": 0.0, "tx": 1, "rd": 1.1, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 0.0, "queixo": 13.0, "bigode": 7.0, "mosca": 8.0, "linha_pescoco": "alta", "forma": "redonda", "bigode_forma": "natural", "nitidez": 0.35}}, # Cavanhaque solto com bochecha limpa
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 0.42, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.009, "op": 0.52, "sh": 0.05, "pt": 0.0, "tx": 0, "cl": 1.0, "real": {"bochecha": 0.8, "costeleta": 0.8, "mandibula": 0.8, "queixo": 0.9, "bigode": 0.8, "mosca": 0.7, "linha_bochecha": "natural", "linha_pescoco": "alta", "nitidez": 0.05}}, # Sombra de fim de tarde com pescoço limpo
	{"ch": 0.16, "sd": 1.0, "jw": 1.0, "cn": 0.59, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.029, "op": 0.7, "sh": 0.8, "pt": 0.0, "tx": 1, "cl": 1.0, "bend": 0.7, "real": {"bochecha": 3.0, "costeleta": 3.0, "mandibula": 3.0, "queixo": 3.0, "bigode": 3.0, "mosca": 3.0, "linha_bochecha": "arco", "linha_pescoco": "alta", "nitidez": 0.8}}, # Três milímetros com linha alta em arco
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 0.75, "mu": 1, "so": 1.0, "nk": 0.5, "ln": 0.048, "op": 0.86, "sh": 0.05, "pt": 0.0, "tx": 1, "cl": 1.0, "real": {"bochecha": 5.0, "costeleta": 5.0, "mandibula": 5.0, "queixo": 5.0, "bigode": 5.0, "mosca": 5.0, "linha_bochecha": "natural", "linha_pescoco": "natural", "nitidez": 0.05}}, # Cinco milímetros natural até o pescoço
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 0.61, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.03, "op": 0.71, "sh": 0.6, "pt": 0.0, "tx": 1, "cl": 1.0, "fd": 1.0, "real": {"bochecha": 2.2, "costeleta": 0.5, "mandibula": 3.0, "queixo": 3.2, "bigode": 3.0, "mosca": 2.8, "linha_bochecha": "media", "linha_pescoco": "alta", "nitidez": 0.6, "degrade": 1.0}}, # Por fazer com degradê na costeleta e linha limpa
	{"ch": 0.18, "sd": 1.0, "jw": 1.0, "cn": 0.91, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.067, "op": 0.97, "sh": 0.05, "pt": 0.7, "tx": 1, "cl": 1.0, "real": {"bochecha": 1.0, "costeleta": 0.8, "mandibula": 1.2, "queixo": 7.0, "bigode": 6.0, "mosca": 4.0, "linha_bochecha": "natural", "linha_pescoco": "media", "falhas": 0.7, "nitidez": 0.05}}, # Rala de jovem com bigode e queixo crescidos
	{"ch": 0.12, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.095, "op": 0.97, "sh": 0.1, "pt": 0.5, "tx": 1, "cl": 1.0, "real": {"bochecha": 2.0, "costeleta": 6.0, "mandibula": 9.0, "queixo": 10.0, "bigode": 7.0, "mosca": 5.0, "linha_bochecha": "baixa", "linha_pescoco": "media", "falhas": 0.5, "nitidez": 0.1}}, # Falhada na bochecha e cheia na mandíbula
	{"ch": 0.12, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.8, "ln": 0.095, "op": 0.97, "sh": 0.02, "pt": 0.15, "tx": 1, "cl": 1.0, "real": {"bochecha": 2.0, "costeleta": 3.0, "mandibula": 9.0, "queixo": 10.0, "bigode": 5.0, "mosca": 5.0, "linha_bochecha": "baixa", "linha_pescoco": "natural", "falhas": 0.15, "nitidez": 0.02}}, # Pescoço e mandíbula por aparar
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.124, "op": 0.97, "sh": 0.9, "pt": 0.0, "tx": 1, "cl": 1.0, "sq": 0.9, "rd": 0.6, "real": {"bochecha": 8.0, "costeleta": 6.0, "mandibula": 10.0, "queixo": 13.0, "bigode": 9.0, "mosca": 9.0, "linha_bochecha": "media", "linha_pescoco": "alta", "forma": "quadrada", "nitidez": 0.9}}, # Curta em caixa de 1 cm
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.105, "op": 0.97, "sh": 0.1, "pt": 0.0, "tx": 1, "cl": 1.0, "rd": 1.1, "real": {"bochecha": 8.0, "costeleta": 7.0, "mandibula": 9.0, "queixo": 11.0, "bigode": 8.0, "mosca": 8.0, "linha_bochecha": "natural", "linha_pescoco": "media", "forma": "redonda", "nitidez": 0.1}}, # Curta redonda sem linha marcada
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.133, "op": 0.97, "sh": 0.85, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 1.5, "sq": 0.9, "rd": 0.6, "fd": 1.0, "real": {"bochecha": 5.0, "costeleta": 0.1, "mandibula": 11.0, "queixo": 14.0, "bigode": 9.0, "mosca": 9.0, "linha_bochecha": "media", "linha_pescoco": "alta", "forma": "quadrada", "nitidez": 0.85, "degrade": 1.0}}, # Degradê de pele da têmpora ao queixo
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.229, "op": 0.97, "sh": 0.7, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 1.5, "rd": 1.1, "fd": 0.4, "real": {"bochecha": 14.0, "costeleta": 9.0, "mandibula": 20.0, "queixo": 24.0, "bigode": 12.0, "mosca": 13.0, "linha_bochecha": "media", "linha_pescoco": "alta", "forma": "redonda", "nitidez": 0.7, "degrade": 0.4}}, # Executiva de 2 cm bem penteada
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.305, "op": 0.97, "sh": 0.6, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 1.5, "sq": 0.9, "rd": 0.6, "fd": 0.6, "real": {"bochecha": 8.0, "costeleta": 6.0, "mandibula": 16.0, "queixo": 32.0, "bigode": 10.0, "mosca": 14.0, "linha_bochecha": "media", "linha_pescoco": "media", "forma": "quadrada", "nitidez": 0.6, "degrade": 0.6}}, # Espartana: lateral curta e queixo em bloco
	{"ch": 0.3, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.152, "op": 0.97, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 1.5, "real": {"bochecha": 12.0, "costeleta": 10.0, "mandibula": 14.0, "queixo": 16.0, "bigode": 12.0, "mosca": 12.0, "linha_bochecha": "alta", "linha_pescoco": "media", "forma": "natural", "nitidez": 0.3}}, # Italiana densa com bochecha alta
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.086, "op": 0.97, "sh": 1.0, "pt": 0.0, "tx": 1, "cl": 1.0, "cut": 2.0, "real": {"bochecha": 7.0, "costeleta": 5.0, "mandibula": 8.0, "queixo": 9.0, "bigode": 7.0, "mosca": 7.0, "linha_bochecha": "media", "linha_pescoco": "alta", "nitidez": 1.0}}, # Arranhada com riscos finos de navalha
	{"ch": 0.0, "sd": 1.0, "jw": 0.55, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.095, "op": 0.97, "sh": 0.9, "pt": 0.0, "tx": 1, "rd": 1.1, "real": {"bochecha": 0.0, "costeleta": 3.0, "mandibula": 3.5, "queixo": 10.0, "bigode": 7.0, "mosca": 7.0, "linha_pescoco": "alta", "forma": "redonda", "nitidez": 0.9}}, # Contorno em arco com cavanhaque cheio
	{"ch": 0.0, "sd": 1.0, "jw": 1.0, "cn": 0.83, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.057, "op": 0.95, "sh": 0.8, "pt": 0.0, "tx": 1, "real": {"bochecha": 0.0, "costeleta": 4.0, "mandibula": 4.5, "queixo": 6.0, "bigode": 8.0, "mosca": 0.0, "linha_pescoco": "alta", "bigode_forma": "dividido", "nitidez": 0.8}}, # Rente só na mandíbula com bigode solto
	{"ch": 0.16, "sd": 1.0, "jw": 1.0, "cn": 0.91, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.067, "op": 0.97, "sh": 1.0, "pt": 0.0, "tx": 1, "cl": 1.0, "fd": 0.7, "cr": 1.0, "bend": 0.7, "real": {"bochecha": 6.0, "costeleta": 4.0, "mandibula": 6.5, "queixo": 7.0, "bigode": 5.0, "mosca": 5.0, "linha_bochecha": "arco", "linha_pescoco": "alta", "nitidez": 1.0, "degrade": 0.7, "cacho": 3}}, # Barba crespa de 6 mm com linha de navalha
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.257, "op": 0.97, "sh": 0.7, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 1.5, "rd": 1.1, "cr": 1.0, "real": {"bochecha": 18.0, "costeleta": 12.0, "mandibula": 24.0, "queixo": 27.0, "bigode": 11.0, "mosca": 14.0, "linha_bochecha": "media", "linha_pescoco": "media", "forma": "redonda", "nitidez": 0.7, "cacho": 4}}, # Crespa redonda de 2,5 cm
	{"ch": 0.16, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.362, "op": 0.97, "sh": 0.95, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3, "sq": 0.9, "rd": 0.6, "fd": 0.6, "cr": 1.0, "bend": 0.7, "real": {"bochecha": 16.0, "costeleta": 8.0, "mandibula": 26.0, "queixo": 38.0, "bigode": 10.0, "mosca": 16.0, "linha_bochecha": "arco", "linha_pescoco": "alta", "forma": "quadrada", "nitidez": 0.95, "degrade": 0.6, "cacho": 4}}, # Crespa esculpida em bloco
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.476, "op": 0.97, "sh": 0.35, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3, "sq": 0.9, "rd": 0.6, "real": {"bochecha": 20.0, "costeleta": 12.0, "mandibula": 38.0, "queixo": 50.0, "bigode": 1.0, "mosca": 20.0, "linha_bochecha": "media", "linha_pescoco": "media", "forma": "quadrada", "bigode_forma": "aparado", "nitidez": 0.35}}, # Em pá de 5 cm com bigode a 1 mm
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 0, "so": 1.0, "nk": 0.5, "ln": 0.667, "op": 0.97, "sh": 0.1, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3, "rd": 1.1, "real": {"bochecha": 24.0, "costeleta": 14.0, "mandibula": 50.0, "queixo": 70.0, "bigode": 0.0, "mosca": 20.0, "linha_bochecha": "natural", "linha_pescoco": "natural", "forma": "redonda", "nitidez": 0.1}}, # Longa de 7 cm sem bigode
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 8, "so": 1.0, "nk": 0.5, "ln": 0.72, "op": 0.97, "sh": 0.0, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3, "wild": 0.8, "real": {"bochecha": 34.0, "costeleta": 24.0, "mandibula": 60.0, "queixo": 90.0, "bigode": 26.0, "mosca": 36.0, "linha_bochecha": "natural", "linha_pescoco": "natural", "forma": "natural", "bigode_forma": "morsa"}}, # Um ano sem aparar
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.59, "op": 0.97, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3, "cleft": 0.8, "real": {"bochecha": 18.0, "costeleta": 12.0, "mandibula": 40.0, "queixo": 62.0, "bigode": 16.0, "mosca": 24.0, "linha_bochecha": "media", "linha_pescoco": "media", "forma": "bifurcada", "nitidez": 0.3}}, # Bifurcada de 6 cm
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.714, "op": 0.97, "sh": 0.6, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3, "sq": 0.9, "rd": 0.6, "real": {"bochecha": 24.0, "costeleta": 14.0, "mandibula": 55.0, "queixo": 75.0, "bigode": 16.0, "mosca": 28.0, "linha_bochecha": "media", "linha_pescoco": "media", "forma": "quadrada", "nitidez": 0.6, "cacho": 24}}, # Quadrada longa em ondas
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.12, "ln": 0.72, "op": 0.97, "sh": 0.4, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3, "pp": 1.0, "brd": 1.0, "real": {"bochecha": 9.0, "costeleta": 6.0, "mandibula": 20.0, "queixo": 110.0, "bigode": 16.0, "mosca": 30.0, "linha_bochecha": "media", "linha_pescoco": "media", "forma": "ponta", "nitidez": 0.4}}, # Viking com trança no queixo e laterais curtas
	{"ch": 0.2, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 6, "so": 1.0, "nk": 0.12, "ln": 0.4, "op": 0.97, "sh": 0.6, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3, "rd": 1.1, "real": {"bochecha": 20.0, "costeleta": 10.0, "mandibula": 32.0, "queixo": 42.0, "bigode": 22.0, "mosca": 20.0, "linha_bochecha": "media", "linha_pescoco": "media", "forma": "redonda", "bigode_forma": "guidao", "nitidez": 0.6}}, # Redonda com bigode guidão encerado
	{"ch": 0.3, "sd": 1.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.5, "ln": 0.4, "op": 0.97, "sh": 0.15, "pt": 0.0, "tx": 1, "cl": 1.0, "hw": 0.9, "cnw": 2.3, "rd": 1.4, "real": {"bochecha": 28.0, "costeleta": 18.0, "mandibula": 40.0, "queixo": 42.0, "bigode": 14.0, "mosca": 20.0, "linha_bochecha": "alta", "linha_pescoco": "natural", "forma": "redonda", "nitidez": 0.15}}, # Leque largo de 4 cm
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.21, "op": 0.97, "sh": 0.5, "pt": 0.0, "tx": 1, "hw": 0.9, "cnw": 1.5, "pp": 1.0, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 0.0, "queixo": 22.0, "bigode": 9.0, "mosca": 6.0, "linha_pescoco": "alta", "forma": "ponta", "bigode_forma": "dividido", "nitidez": 0.5}}, # Van Dyke: bigode separado e queixo em ponta
	{"ch": 0.26, "sd": 1.0, "jw": 1.0, "cn": 0.71, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.043, "op": 0.82, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0, "real": {"bochecha": 1.0, "costeleta": 1.0, "mandibula": 1.2, "queixo": 4.5, "bigode": 4.5, "mosca": 4.0, "linha_bochecha": "natural", "linha_pescoco": "alta", "nitidez": 0.3}}, # Círculo de 4 mm com bochecha por fazer
	{"ch": 0.0, "sd": 0.0, "jw": 0.5, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.095, "op": 0.97, "sh": 0.7, "pt": 0.0, "tx": 1, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 6.0, "queixo": 10.0, "bigode": 7.0, "mosca": 7.0, "linha_pescoco": "alta", "bigode_forma": "dividido", "nitidez": 0.7}}, # Balbo largo sem costeleta
	{"ch": 0.0, "sd": 0.0, "jw": 0.3, "cn": 0.83, "mu": 2, "so": 1.0, "nk": 0.0, "ln": 0.057, "op": 0.95, "sh": 0.95, "pt": 0.0, "tx": 1, "thin": 0.6, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 3.0, "queixo": 6.0, "bigode": 3.0, "mosca": 4.0, "linha_pescoco": "alta", "bigode_forma": "lapis", "nitidez": 0.95}}, # Âncora fina seguindo o queixo
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.429, "op": 0.97, "sh": 0.3, "pt": 0.0, "tx": 1, "hw": 0.9, "cnw": 0.7, "pp": 1.0, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 0.0, "queixo": 45.0, "bigode": 6.0, "mosca": 10.0, "linha_pescoco": "alta", "forma": "ponta", "nitidez": 0.3}}, # Cavanhaque de bode fino e longo
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.152, "op": 0.97, "sh": 0.2, "pt": 0.0, "tx": 1, "hw": 0.9, "cnw": 0.6, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 0.0, "queixo": 16.0, "bigode": 2.0, "mosca": 0.0, "linha_pescoco": "alta", "forma": "natural", "nitidez": 0.2}}, # Tufo no queixo com bigode rente
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.086, "op": 0.97, "sh": 0.85, "pt": 0.0, "tx": 1, "cr": 1.0, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 0.0, "queixo": 9.0, "bigode": 7.0, "mosca": 7.0, "linha_pescoco": "alta", "nitidez": 0.85, "cacho": 3}}, # Cavanhaque crespo fechado de 8 mm
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 4, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.4, "pt": 0.0, "tx": 1, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 0.0, "queixo": 0.0, "bigode": 12.0, "mosca": 0.0, "bigode_forma": "chevron", "nitidez": 0.4}}, # Chevron cheio de rosto limpo
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 2, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.95, "pt": 0.0, "tx": 1, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 0.0, "queixo": 0.0, "bigode": 3.0, "mosca": 0.0, "bigode_forma": "lapis", "nitidez": 0.95}}, # Lápis fino de rosto limpo
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 5, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.5, "pt": 0.0, "tx": 1, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 0.0, "queixo": 0.0, "bigode": 14.0, "mosca": 0.0, "bigode_forma": "ingles", "nitidez": 0.5}}, # Bigode de piloto penteado para os lados
	{"ch": 0.26, "sd": 0.28, "jw": 0.28, "cn": 0.28, "mu": 3, "so": 0.28, "nk": 0.12, "ln": 0.01, "op": 0.92, "sh": 0.3, "pt": 0.0, "tx": 1, "cl": 1.0, "real": {"bochecha": 1.0, "costeleta": 1.0, "mandibula": 1.0, "queixo": 1.0, "bigode": 12.0, "mosca": 1.0, "linha_bochecha": "natural", "linha_pescoco": "media", "bigode_forma": "ferradura", "nitidez": 0.3}}, # Ferradura até o queixo com 1 mm no rosto
	{"ch": 0.0, "sd": 0.0, "jw": 0.0, "cn": 0.0, "mu": 3, "so": 1.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.5, "pt": 0.0, "tx": 1, "real": {"bochecha": 0.0, "costeleta": 0.0, "mandibula": 0.0, "queixo": 0.0, "bigode": 13.0, "mosca": 8.0, "bigode_forma": "caido", "nitidez": 0.5}}, # Mexicano cheio com mosca quadrada
	{"ch": 0.26, "sd": 0.5, "jw": 0.5, "cn": 0.5, "mu": 8, "so": 1.0, "nk": 0.12, "ln": 0.057, "op": 0.92, "sh": 0.1, "pt": 0.0, "tx": 1, "cl": 1.0, "real": {"bochecha": 4.0, "costeleta": 3.0, "mandibula": 5.0, "queixo": 6.0, "bigode": 22.0, "mosca": 6.0, "linha_bochecha": "natural", "linha_pescoco": "media", "bigode_forma": "morsa", "nitidez": 0.1}}, # Morsa com barba de uma semana
	{"ch": 0.0, "sd": 1.0, "jw": 0.0, "cn": 0.0, "mu": 0, "so": 0.0, "nk": 0.0, "ln": 0.0, "op": 0.92, "sh": 0.6, "pt": 0.0, "tx": 1, "sdl": 1.0, "real": {"bochecha": 0.0, "costeleta": 8.0, "mandibula": 0.0, "queixo": 0.0, "bigode": 0.0, "mosca": 0.0, "nitidez": 0.6}}, # Costeleta larga até o lóbulo
	{"ch": 0.12, "sd": 1.0, "jw": 1.0, "cn": 0.0, "mu": 1, "so": 0.0, "nk": 0.0, "ln": 0.076, "op": 0.97, "sh": 0.5, "pt": 0.0, "tx": 1, "cl": 1.0, "real": {"bochecha": 7.0, "costeleta": 9.0, "mandibula": 8.0, "queixo": 0.0, "bigode": 9.0, "mosca": 0.0, "linha_bochecha": "baixa", "linha_pescoco": "alta", "nitidez": 0.5}}, # Costeletas ligadas ao bigode
	{"ch": 0.12, "sd": 0.0, "jw": 1.0, "cn": 1.0, "mu": 1, "so": 1.0, "nk": 0.0, "ln": 0.086, "op": 0.97, "sh": 0.75, "pt": 0.0, "tx": 1, "cl": 1.0, "real": {"bochecha": 4.0, "costeleta": 0.0, "mandibula": 7.0, "queixo": 9.0, "bigode": 7.0, "mosca": 7.0, "linha_bochecha": "baixa", "linha_pescoco": "alta", "nitidez": 0.75}}, # Hollywoodiana: queixo e mandíbula sem costeleta
	# cortes 2026/27: fim
]
## Barbas de fio crespo: combinam com cabelo cacheado/crespo.
const CURLY_BEARDS: Array[int] = [121, 122, 123, 124, 125, 140, 178, 183, 197, 199, 213, 219,
	229, 232, 234,
	251, 254, 259,
	273]
## Capacidade de barba mínima para cada estilo (genética × maturidade).
const BEARD_MIN_CAP: Array[float] = [0.0, 0.22, 0.55, 0.72, 0.42, 0.5, 0.55, 0.5, 0.25, 0.82, 0.32, 0.6, 0.3, 0.65, 0.55, 0.62, 0.45, 0.62, 0.55, 0.66, 0.06, 0.55, 0.5, 0.5, 0.8, 0.6, 0.65, 0.42,
	0.88, 0.5, 0.72, 0.55, 0.6, 0.5, 0.6, 0.55, 0.55, 0.8,
	0.6, 0.62, 0.66, 0.4, 0.8, 0.9, 0.58, 0.64, 0.5, 0.3, 0.72, 0.7,
	0.78, 0.6, 0.05, 0.5, 0.45, 0.5, 0.6, 0.62, 0.62, 0.58, 0.88, 0.85, 0.66, 0.6, 0.66, 0.5, 0.55, 0.3, 0.72, 0.64,
	0.6, 0.35, 0.9, 0.85, 0.48, 0.66, 0.7, 0.6, 0.45, 0.7,
	0.15, 0.4, 0.6, 0.55, 0.72, 0.7, 0.2, 0.35, 0.45, 0.45, 0.55, 0.5, 0.62, 0.5, 0.2, 0.5, 0.75, 0.8, 0.55, 0.5, 0.35, 0.45, 0.5, 0.85,
	0.5, 0.5, 0.4, 0.55, 0.6, 0.65, 0.6, 0.55, 0.5, 0.1, 0.55, 0.85, 0.7, 0.25, 0.45, 0.3, 0.9,
	0.8, 0.6, 0.85, 0.45, 0.62, 0.45, 0.5, 0.5, 0.3, 0.42, 0.55, 0.5, 0.6, 0.5, 0.55, 0.85, 0.8, 0.78, 0.65, 0.8,
	0.55, 0.3, 0.62, 0.45, 0.35, 0.55, 0.4, 0.66,
	0.7, 0.82, 0.72, 0.25, 0.55, 0.6, 0.38, 0.55, 0.65, 0.75, 0.6, 0.75, 0.5, 0.6, 0.6, 0.6,
	0.72, 0.55, 0.5, 0.82,
	0.28, 0.33, 0.44, 0.38, 0.48, 0.63, 0.47, 0.52, 0.54, 0.65, 0.66, 0.68, 0.76, 0.78, 0.81, 0.83,
	0.23, 0.36, 0.41, 0.46, 0.58, 0.43, 0.54, 0.61, 0.69, 0.51, 0.54, 0.59, 0.57, 0.66, 0.64, 0.67, 0.69, 0.78, 0.81, 0.81,
	0.25, 0.38, 0.31, 0.43, 0.38, 0.49, 0.48, 0.55, 0.52, 0.58, 0.49, 0.52, 0.63, 0.66, 0.63, 0.79, 0.84, 0.83,
	0.25, 0.34, 0.44, 0.51, 0.49, 0.56, 0.6, 0.63, 0.65, 0.72, 0.81, 0.83,
	0.24, 0.32, 0.34, 0.4, 0.41, 0.42, 0.55, 0.47, 0.43, 0.53, 0.58, 0.5, 0.54, 0.57, 0.54, 0.6, 0.58, 0.67, 0.66, 0.7, 0.63, 0.73, 0.78, 0.84, 0.85,
	0.13, 0.31, 0.43, 0.43, 0.4, 0.44, 0.58, 0.51, 0.47, 0.56, 0.65, 0.58, 0.67, 0.62, 0.8, 0.79,
	# cortes 2026/27: inicio (tools/cortes/gera.py)
	0.6, # Rente desenhada com costeleta em degradê
	0.6, # Bigode cheio com barba por fazer de 2 mm
	0.78, # Cheia em bico com laterais curtas
	0.45, # Cavanhaque solto com bochecha limpa
	0.2, # Sombra de fim de tarde com pescoço limpo
	0.45, # Três milímetros com linha alta em arco
	0.5, # Cinco milímetros natural até o pescoço
	0.45, # Por fazer com degradê na costeleta e linha limpa
	0.25, # Rala de jovem com bigode e queixo crescidos
	0.4, # Falhada na bochecha e cheia na mandíbula
	0.5, # Pescoço e mandíbula por aparar
	0.62, # Curta em caixa de 1 cm
	0.62, # Curta redonda sem linha marcada
	0.62, # Degradê de pele da têmpora ao queixo
	0.7, # Executiva de 2 cm bem penteada
	0.72, # Espartana: lateral curta e queixo em bloco
	0.75, # Italiana densa com bochecha alta
	0.6, # Arranhada com riscos finos de navalha
	0.5, # Contorno em arco com cavanhaque cheio
	0.5, # Rente só na mandíbula com bigode solto
	0.5, # Barba crespa de 6 mm com linha de navalha
	0.68, # Crespa redonda de 2,5 cm
	0.74, # Crespa esculpida em bloco
	0.78, # Em pá de 5 cm com bigode a 1 mm
	0.82, # Longa de 7 cm sem bigode
	0.88, # Um ano sem aparar
	0.84, # Bifurcada de 6 cm
	0.85, # Quadrada longa em ondas
	0.84, # Viking com trança no queixo e laterais curtas
	0.8, # Redonda com bigode guidão encerado
	0.8, # Leque largo de 4 cm
	0.5, # Van Dyke: bigode separado e queixo em ponta
	0.42, # Círculo de 4 mm com bochecha por fazer
	0.55, # Balbo largo sem costeleta
	0.45, # Âncora fina seguindo o queixo
	0.55, # Cavanhaque de bode fino e longo
	0.35, # Tufo no queixo com bigode rente
	0.4, # Cavanhaque crespo fechado de 8 mm
	0.5, # Chevron cheio de rosto limpo
	0.4, # Lápis fino de rosto limpo
	0.55, # Bigode de piloto penteado para os lados
	0.6, # Ferradura até o queixo com 1 mm no rosto
	0.5, # Mexicano cheio com mosca quadrada
	0.68, # Morsa com barba de uma semana
	0.4, # Costeleta larga até o lóbulo
	0.66, # Costeletas ligadas ao bigode
	0.55, # Hollywoodiana: queixo e mandíbula sem costeleta
	# cortes 2026/27: fim
]
## Popularidade dos estilos entre quem pode tê-los.
const BEARD_POP: Array[float] = [5.0, 3.2, 2.4, 1.3, 0.8, 0.35, 0.45, 0.7, 1.0, 0.25, 2.4, 0.12, 0.25, 0.12, 0.3, 0.2, 0.12, 1.2, 0.3, 0.15, 0.8, 0.25, 0.2, 0.7, 0.25, 1.4, 1.6, 1.8,
	0.12, 0.25, 0.45, 0.08, 0.4, 0.3, 0.35, 0.15, 1.0, 0.1,
	0.12, 0.08, 0.1, 1.8, 0.3, 0.08, 0.3, 0.6, 0.35, 0.6, 0.9, 0.2,
	0.5, 1.2, 0.9, 0.12, 0.3, 0.5, 0.35, 0.25, 0.2, 0.3, 0.15, 0.15, 0.1, 0.1, 0.1, 0.15, 0.4, 0.8, 0.35, 0.3,
	0.08, 0.2, 0.06, 0.05, 0.2, 0.5, 0.6, 0.3, 0.5, 0.12,
	2.0, 2.0, 1.2, 1.2, 0.8, 1.0, 0.8, 0.6, 0.4, 0.3, 0.4, 0.3, 1.0, 1.2, 0.8, 0.2, 0.4, 0.25, 0.1, 0.35, 1.4, 0.7, 0.25, 0.5,
	0.9, 0.8, 0.5, 0.5, 1.2, 1.0, 0.2, 1.2, 0.5, 2.0, 0.2, 0.3, 0.6, 0.9, 0.1, 1.0, 0.25,
	0.6, 1.0, 0.25, 0.4, 0.6, 0.5, 0.5, 0.2, 0.3, 0.08, 0.08, 0.06, 0.1, 0.1, 0.05, 0.04, 0.3, 0.3, 0.6, 0.2,
	0.6, 0.5, 0.8, 0.5, 0.4, 0.3, 1.0, 0.4,
	0.6, 0.2, 0.4, 0.8, 0.35, 0.4, 0.4, 0.65, 0.25, 0.7, 1.0, 0.6, 0.5, 1.1, 0.12, 0.12,
	1.5, 1.4, 0.9, 0.4,
	1.25, 0.86, 0.38, 0.26, 0.31, 0.09, 0.91, 0.87, 0.22, 0.73, 0.77, 0.48, 0.31, 0.18, 0.34, 0.25,
	1.2, 0.83, 0.31, 0.26, 0.15, 0.49, 0.47, 0.14, 0.055, 0.68, 0.72, 0.44, 0.29, 0.43, 0.35, 0.47, 0.34, 0.23, 0.054, 0.16,
	0.81, 0.54, 0.51, 0.27, 0.22, 0.19, 0.43, 0.24, 0.31, 0.64, 0.52, 0.26, 0.37, 0.41, 0.4, 0.21, 0.23, 0.16,
	0.61, 0.31, 0.21, 0.31, 0.45, 0.41, 0.47, 0.37, 0.27, 0.18, 0.16, 0.19,
	0.61, 0.54, 0.38, 0.23, 0.11, 0.28, 0.14, 0.18, 0.27, 0.27, 0.15, 0.18, 0.41, 0.47, 0.32, 0.28, 0.29, 0.36, 0.26, 0.29, 0.19, 0.24, 0.17, 0.12, 0.08,
	0.82, 0.65, 0.43, 0.23, 0.16, 0.29, 0.19, 0.56, 0.59, 0.48, 0.41, 0.34, 0.25, 0.31, 0.12, 0.18,
	# cortes 2026/27: inicio (tools/cortes/gera.py)
	1.5, # Rente desenhada com costeleta em degradê
	0.8, # Bigode cheio com barba por fazer de 2 mm
	0.5, # Cheia em bico com laterais curtas
	0.5, # Cavanhaque solto com bochecha limpa
	1.6, # Sombra de fim de tarde com pescoço limpo
	1.1, # Três milímetros com linha alta em arco
	1.3, # Cinco milímetros natural até o pescoço
	1.2, # Por fazer com degradê na costeleta e linha limpa
	0.9, # Rala de jovem com bigode e queixo crescidos
	0.8, # Falhada na bochecha e cheia na mandíbula
	0.35, # Pescoço e mandíbula por aparar
	1.3, # Curta em caixa de 1 cm
	1.1, # Curta redonda sem linha marcada
	1.3, # Degradê de pele da têmpora ao queixo
	0.8, # Executiva de 2 cm bem penteada
	0.6, # Espartana: lateral curta e queixo em bloco
	0.8, # Italiana densa com bochecha alta
	0.18, # Arranhada com riscos finos de navalha
	0.5, # Contorno em arco com cavanhaque cheio
	0.35, # Rente só na mandíbula com bigode solto
	1.1, # Barba crespa de 6 mm com linha de navalha
	0.7, # Crespa redonda de 2,5 cm
	0.4, # Crespa esculpida em bloco
	0.5, # Em pá de 5 cm com bigode a 1 mm
	0.35, # Longa de 7 cm sem bigode
	0.14, # Um ano sem aparar
	0.12, # Bifurcada de 6 cm
	0.12, # Quadrada longa em ondas
	0.1, # Viking com trança no queixo e laterais curtas
	0.14, # Redonda com bigode guidão encerado
	0.25, # Leque largo de 4 cm
	0.3, # Van Dyke: bigode separado e queixo em ponta
	0.8, # Círculo de 4 mm com bochecha por fazer
	0.25, # Balbo largo sem costeleta
	0.22, # Âncora fina seguindo o queixo
	0.1, # Cavanhaque de bode fino e longo
	0.3, # Tufo no queixo com bigode rente
	0.6, # Cavanhaque crespo fechado de 8 mm
	0.3, # Chevron cheio de rosto limpo
	0.22, # Lápis fino de rosto limpo
	0.14, # Bigode de piloto penteado para os lados
	0.12, # Ferradura até o queixo com 1 mm no rosto
	0.22, # Mexicano cheio com mosca quadrada
	0.12, # Morsa com barba de uma semana
	0.25, # Costeleta larga até o lóbulo
	0.07, # Costeletas ligadas ao bigode
	0.22, # Hollywoodiana: queixo e mandíbula sem costeleta
	# cortes 2026/27: fim
]

# ---------------------------------------------------------------------------
# Cores
# ---------------------------------------------------------------------------
const HAIR_COLOR_NAMES: Array[String] = [
	"Preto", "Castanho-escuro", "Castanho", "Castanho-claro", "Loiro-escuro", "Loiro", "Ruivo", "Platinado",
	"Acaju", "Loiro-acinzentado", "Preto-azulado", "Pontas descoloridas", "Loiro mel", "Tingido de vermelho",
	"Café", "Noz", "Avelã", "Loiro areia", "Cobre", "Pérola", "Ameixa", "Vinho",
]
const HC_PLATINUM := 7
const HC_TIPS := 11
const HC_HONEY := 12
const HC_RED_DYE := 13
## Penteados que já vêm com a cor (descoloridos e tingidos): índice do penteado → cor do cabelo.
const STYLE_DYE := {186: HC_PLATINUM, 188: HC_RED_DYE, 191: HC_PLATINUM, 194: HC_PLATINUM, 203: HC_PLATINUM,
	206: HC_PLATINUM, 207: HC_PLATINUM}
## Tintas fora da paleta (a sobrancelha e a barba seguem naturais, como nas outras tintas).
const STYLE_DYE_COLOR := {194: "#C99B4E", 203: "#2C5CC4", 207: "#3A8F4C"}
## Cores que são tinta (a sobrancelha e a barba continuam naturais).
const DYED: Array[int] = [HC_PLATINUM, HC_RED_DYE, 18, 19, 20, 21]
const HAIR_COLORS: Array[Color] = [
	Color("#161211"), Color("#2E1F16"), Color("#4B3122"), Color("#765033"),
	Color("#A1804F"), Color("#D2B57A"), Color("#93401D"), Color("#E6E0D2"),
	Color("#5B2B1E"), Color("#9A8A6E"), Color("#0D0E15"), Color("#1A1411"), Color("#B48748"), Color("#A3262A"),
	Color("#231B19"), Color("#513E34"), Color("#855D41"), Color("#B4A084"),
	Color("#B45E3A"), Color("#D5D1C9"), Color("#5C2C3D"), Color("#7D2538"),
]
## Tons de pele pelo índice contínuo: 0..9 são a escala original; abaixo de 0 (até -1) a pele
## clarinha de porcelana e acima de 9 (até 11) os tons mais retintos.
## (1.53: tons medidos em fotos de pele, menos alaranjados nos médios e menos saturados nos
## escuros; o retinto de antes era quase um marrom-chocolate puro, sem o cinza-avermelhado da pele)
const SKIN_COLORS: Array[Color] = [ # 3.82: mais vermelho, como a pele nas fotos oficiais (a* 16 a 24; o jogo ficava em 11 a 17)
	Color("#FDDCCD"), Color("#F6C9B2"), Color("#ECB495"), Color("#DE9F7F"), Color("#CB8967"),
	Color("#B27354"), Color("#975E45"), Color("#7C4B37"), Color("#623A2B"), Color("#4C2C21"),
	Color("#3D231B"), Color("#2F1C16"),
]
const SKIN_PORCELAIN := Color("#FFF1EA")
const SKIN_MIN := -1.0
const SKIN_MAX := 11.0
const FACE_SHAPES: Array[String] = ["Oval", "Redondo", "Quadrado", "Coração", "Losango", "Alongado", "Triangular", "Retangular",
	"Estreito", "Largo", "Queixo forte", "Queixo recuado",
	"Maçãs altas", "Mandíbula marcada", "Rosto curto", "Oval largo", "Oval estreito", "Pera",
	"Oval de têmporas estreitas", "Mandíbula alta", "Maçãs largas e queixo fino", "Retangular suave",
	"Queixo largo e testa alta", "Oval de queixo curto", "Mandíbula baixa", "Testa larga e lateral reta",
	"Maçãs baixas", "Hexagonal suave", "Alongado de queixo largo", "Redondo de têmporas cheias"]
const EYE_SHAPES: Array[String] = ["Amendoado", "Grande", "Estreito", "Caído", "Puxado", "Fundo", "Afastados", "Próximos",
	"Encapuzado", "Saltado", "Pequenos", "Triste", "Felino", "Semicerrado",
	"Amendoado grande", "Redondo", "Levemente caído", "Estreito e puxado", "Pálpebra pesada", "Fundo e pequeno",
	"Abertos e afastados", "Amendoado fino",
	"Pálpebra dupla marcada", "Prega no canto interno", "Olheira funda", "Branco embaixo", "Cílios marcados",
	"Canto de fora encoberto", "Fundo e marcado", "Amendoado puxado",
	"Amêndoa de arco interno alto", "Amêndoa de arco externo alto", "Pálpebra reta e canto aberto", "Pálpebra arredondada baixa",
	"Olho longo de canto fino", "Olho curto de canto arredondado", "Prega alta com arco baixo", "Prega baixa com arco cheio",
	"Canto interno profundo", "Canto externo alongado", "Pálpebra inferior cheia", "Pálpebra inferior plana",
	"Íris ampla e pálpebra baixa", "Íris pequena e arco aberto", "Prega interna suave", "Olho profundo de arco assimétrico",
	"Amendoado alongado de canto erguido", "Redondo e aberto", "Pálpebra única reta", "Encoberto e fundo", "Canto de fora caído", "Fresta estreita", "Grande de cílios cheios", "Afastado e puxado", "Próximo e fundo", "Arco alto no meio", "Pálpebra de baixo marcada", "Prega interna e canto aberto", "Olho saltado de branco à mostra", "Pequeno e vivo"]
const EYE_SHAPE_W: Array[float] = [4.0, 1.2, 1.2, 0.8, 0.8, 0.8, 0.6, 0.6, 1.0, 0.5, 0.7, 0.5, 0.5, 0.6, 1.4, 0.9, 1.0, 0.8, 1.0, 0.7, 0.7, 1.2]
const NOSE_TYPES: Array[String] = ["Reto", "Arrebitado", "Batatudo", "Aquilino", "Largo", "Fino", "Achatado", "Grego",
	"Adunco", "Quebrado", "Pontudo", "Comprido", "Pequeno", "Narinas largas",
	"Dorso largo", "Ponta caída", "Largo e alto", "Curto e largo", "Romano", "Arrebitado largo", "Estreito e comprido",
	"Ponta redonda", "Asas altas", "Levemente torto",
	"Ponta bulbosa", "Narinas à mostra", "Ponta afilada", "Asas abertas", "Ponte baixa", "Dorso com calombo",
	"De boxeador", "Arrebitado fino",
	"Dorso reto e ponta dividida", "Ponta larga e asas estreitas", "Ponta estreita e asas arredondadas", "Columela aparente",
	"Dorso estreito e base larga", "Dorso largo e ponta fina", "Ponta redonda projetada", "Narinas oblíquas",
	"Asas baixas e ponta alta", "Asas altas e ponta baixa", "Dorso côncavo suave", "Dorso convexo suave",
	"Ponta assimétrica suave", "Base curta arredondada", "Ponte alta e base compacta", "Ponte baixa e asas suaves",
	"Reto de ponta fina", "Batata larga", "Adunco marcado", "Achatado de ponte baixa", "Arrebitado curto", "Comprido de ponta caída", "Quebrado de lutador", "Asas largas e ponta curta", "Dorso alto e fino", "Ponta dupla larga", "Narinas redondas à mostra", "Base estreita e comprida", "Grego reto", "Carnudo de ponta caída"]
const MOUTH_TYPES: Array[String] = ["Comum", "Lábio de cima fino", "Lábios cheios", "Boca larga", "Boca pequena",
	"Lábio de baixo carnudo", "Cantos caídos", "Arco marcado", "Boca fina e reta", "Lábios grossos",
	"Lábio de cima cheio", "Média carnuda", "Coração", "Estreita e cheia", "Larga e fina", "Lábio de baixo fino",
	"Cantos para cima", "Arco suave",
	"Filtro marcado", "Contorno definido", "Beicinho", "Assimétrica", "Larga e cheia", "Pequena e fina",
	"Reta e cheia embaixo", "Cantos marcados",
	"Arco duplo com centro cheio", "Arco largo de filtro suave", "Lábio superior reto e inferior redondo", "Centro estreito e laterais cheias",
	"Arco alto e lábio inferior fino", "Arco baixo e centro proeminente", "Lábios largos de cantos finos", "Lábios curtos arredondados",
	"Superior cheio de arco suave", "Inferior cheio com sulco central", "Lábios de contorno arredondado", "Lábios finos de centro definido",
	"Cantos baixos e arco largo", "Cantos altos e arco estreito", "Centro assimétrico suave", "Arco marcado de lobos separados",
	"Carnuda de arco alto", "Fina e larga", "Superior fino e inferior cheio", "Superior proeminente", "Pequena e redonda", "Cantos para baixo", "Larga de arco plano", "Inferior com sulco", "Coração cheio", "Torta para um lado", "Larga e carnuda", "Filtro fundo", "Linha reta fina", "Lábio de baixo caído"]
const BROW_TYPES: Array[String] = ["Comum", "Reta", "Arqueada", "Grossa", "Fina", "Caída", "Reta e grossa", "Rala",
	"Angulosa", "Baixa e pesada", "Alta", "Desgrenhada",
	"Curva suave", "Grossa arqueada", "Fina e reta", "Curta", "Longa", "Cheia e baixa", "Caída e grossa", "Pico suave",
	"Levantada", "Espessa e irregular"]
const EAR_TYPES: Array[String] = ["Comum", "Pequena e colada", "Grande", "De abano", "Lóbulo preso", "Pontuda", "Couve-flor",
	"Média colada", "Lóbulo grande", "Estreita e comprida", "Arredondada", "Levemente de abano",
	"Hélice larga", "Hélice fina", "Concha profunda", "Concha rasa", "Topo oval alto", "Topo redondo baixo",
	"Lóbulo curto livre", "Lóbulo cheio livre", "Orelha inclinada para trás", "Orelha vertical estreita", "Anti-hélice marcada", "Trago pronunciado"]
const CHIN_TYPES: Array[String] = ["Comum", "Partido", "Recuado", "Proeminente", "Pontudo", "Largo",
	"Partido largo", "Curto e redondo", "Quadrado marcado", "Pontudo e longo", "Recuado suave", "Proeminente e largo"]
const EXPRESSIONS: Array[String] = ["Neutro", "Sorriso leve", "Sorriso aberto", "Sério", "Bravo", "Confiante",
	"Surpreso", "Cansado", "Pensativo", "Desconfiado",
	"Concentrado", "Sorriso de canto", "Respirando fundo", "Olhar de desafio"]
## Grupo de traços por etnia: 0 europeu, 1 mediterrâneo/árabe, 2 latino/mestiço, 3 africano,
## 4 leste/sudeste asiático, 5 sul-asiático, 6 andino, 7 pacífico, 8 eslavo, 9 dinárico e
## Ásia Ocidental, 10 centro-asiático, 11 melanésio.
const ETH_GROUP: Array[int] = [0, 0, 1, 1, 2, 6, 2, 3, 4, 5, 3, 7, 4, 8, 9, 0, 9, 1, 10, 3, 11, 3]
## Pesos dos tipos por grupo (mesma ordem de NOSE_TYPES, EYE_SHAPES, MOUTH_TYPES).
const GROUP_NOSE_W: Array = [
	[4, 1.4, 1.2, 1.0, 0.4, 1.6, 0.1, 1.0, 0.5, 0.5, 1.0, 1.0, 0.8, 0.1, 0.8, 0.6, 0.3, 0.6, 1.0, 0.5, 1.0, 0.8, 0.6, 0.5],
	[4, 0.6, 1.0, 2.2, 0.6, 0.8, 0.1, 1.2, 1.4, 0.5, 0.6, 1.4, 0.4, 0.2, 0.8, 0.8, 0.6, 0.5, 1.4, 0.3, 0.9, 0.7, 0.4, 0.5],
	[4, 1.0, 1.4, 0.8, 1.4, 0.7, 0.6, 0.5, 0.5, 0.5, 0.5, 0.6, 0.8, 0.8, 0.8, 0.7, 0.7, 1.0, 0.6, 0.7, 0.5, 1.0, 0.7, 0.5],
	[3, 0.6, 1.2, 0.1, 2.4, 0.3, 2.0, 0.1, 0.1, 0.5, 0.2, 0.2, 0.5, 2.4, 0.5, 0.3, 1.4, 1.4, 0.1, 1.0, 0.2, 1.0, 1.2, 0.4],
	[4, 1.0, 1.0, 0.1, 1.2, 0.5, 1.6, 0.2, 0.1, 0.3, 0.3, 0.2, 1.6, 0.8, 0.6, 0.3, 0.5, 1.2, 0.1, 0.9, 0.3, 0.9, 0.8, 0.4],
	[4, 0.6, 1.2, 1.4, 1.0, 0.8, 0.3, 0.8, 1.0, 0.4, 0.6, 1.2, 0.5, 0.6, 0.8, 0.8, 0.8, 0.7, 1.0, 0.5, 0.8, 0.8, 0.5, 0.5],
	[4, 0.5, 1.0, 2.0, 1.2, 0.4, 0.4, 0.4, 1.6, 0.4, 0.3, 1.2, 0.4, 0.6, 0.8, 0.9, 0.8, 0.8, 1.2, 0.4, 0.6, 0.8, 0.5, 0.5],
	[3, 0.6, 1.6, 0.2, 2.2, 0.2, 1.6, 0.1, 0.2, 0.5, 0.2, 0.3, 0.4, 1.6, 0.6, 0.4, 1.2, 1.2, 0.2, 0.9, 0.3, 1.0, 1.0, 0.4],
	# eslavo: reto, arrebitado, batatudo e de ponta redonda; pouco aquilino
	[4, 2.0, 1.8, 0.5, 0.7, 1.0, 0.2, 0.6, 0.2, 0.6, 0.6, 0.7, 1.0, 0.15, 1.1, 0.5, 0.4, 1.0, 0.5, 1.2, 0.6, 1.3, 0.6, 0.6],
	# dinárico e Ásia Ocidental: dorso alto, aquilino, romano, comprido, ponta caída
	[3.5, 0.4, 0.9, 2.6, 0.5, 0.7, 0.05, 1.3, 1.6, 0.8, 0.5, 1.8, 0.3, 0.15, 1.2, 1.2, 0.9, 0.4, 1.8, 0.2, 1.0, 0.6, 0.4, 0.6],
	# centro-asiático: entre o leste asiático e o europeu
	[4, 1.4, 1.3, 0.5, 0.95, 0.7, 0.9, 0.4, 0.3, 0.45, 0.4, 0.5, 1.2, 0.5, 0.9, 0.4, 0.5, 1.1, 0.4, 1.0, 0.45, 1.0, 0.7, 0.5],
	# melanésio: largo, de dorso convexo e ponta caída
	[3, 0.4, 1.5, 0.6, 2.0, 0.2, 1.2, 0.1, 0.8, 0.5, 0.2, 0.5, 0.3, 1.6, 0.8, 1.4, 1.4, 1.0, 0.4, 0.5, 0.3, 1.0, 0.9, 0.4],
]
const GROUP_EYE_W: Array = [
	[4, 1.2, 1.2, 0.8, 0.5, 1.0, 0.6, 0.6, 1.2, 0.5, 0.7, 0.6, 0.4, 0.6, 1.4, 0.8, 1.0, 0.3, 1.0, 0.8, 0.7, 1.2],
	[4, 1.4, 0.8, 0.8, 0.6, 1.2, 0.6, 0.6, 1.2, 0.4, 0.5, 0.5, 0.8, 0.6, 1.6, 0.9, 1.0, 0.4, 1.0, 0.8, 0.6, 1.2],
	[4, 1.4, 1.0, 0.8, 0.8, 0.6, 0.6, 0.6, 0.8, 0.5, 0.6, 0.5, 0.6, 0.6, 1.6, 1.0, 1.0, 0.5, 0.9, 0.6, 0.7, 1.2],
	[4, 1.6, 0.8, 0.6, 0.6, 0.4, 0.8, 0.4, 0.6, 0.8, 0.5, 0.4, 0.5, 0.6, 1.6, 1.2, 0.9, 0.4, 0.8, 0.5, 0.8, 1.0],
	[2, 0.4, 2.0, 0.4, 2.4, 0.2, 0.8, 0.3, 1.4, 0.1, 1.2, 0.3, 1.2, 1.0, 0.6, 0.3, 0.6, 2.0, 1.2, 0.6, 0.3, 1.4],
	[4, 1.8, 0.6, 1.0, 0.6, 1.0, 0.5, 0.6, 1.2, 0.4, 0.4, 0.8, 0.6, 0.5, 1.8, 1.0, 1.0, 0.4, 1.0, 0.6, 0.6, 1.2],
	[3, 0.8, 1.4, 0.6, 1.4, 0.6, 0.6, 0.5, 1.2, 0.2, 0.8, 0.5, 0.8, 0.8, 1.2, 0.7, 0.9, 1.0, 1.0, 0.7, 0.5, 1.2],
	[3, 1.0, 1.4, 0.6, 1.2, 0.4, 0.6, 0.4, 1.0, 0.3, 0.8, 0.4, 0.6, 0.8, 1.2, 0.9, 0.9, 0.9, 1.0, 0.6, 0.6, 1.1],
	[4, 0.9, 1.5, 0.7, 0.8, 1.2, 0.6, 0.6, 1.3, 0.4, 0.9, 0.5, 0.6, 0.8, 1.1, 0.6, 0.9, 0.5, 1.2, 1.0, 0.6, 1.2],
	[4, 1.3, 0.8, 1.0, 0.5, 1.6, 0.5, 0.8, 1.4, 0.4, 0.6, 0.7, 0.5, 0.6, 1.6, 0.8, 1.1, 0.3, 1.4, 1.1, 0.6, 1.1],
	[3, 0.6, 1.8, 0.5, 1.7, 0.6, 0.7, 0.4, 1.4, 0.2, 1.0, 0.4, 0.9, 0.9, 0.8, 0.4, 0.7, 1.4, 1.2, 0.8, 0.4, 1.3],
	[4, 1.2, 0.8, 0.6, 0.5, 1.5, 0.7, 0.4, 0.8, 0.5, 0.6, 0.4, 0.4, 0.6, 1.3, 1.0, 0.9, 0.3, 1.1, 1.1, 0.7, 1.0],
]
const GROUP_MOUTH_W: Array = [
	[4, 1.6, 0.6, 0.8, 1.0, 0.8, 0.8, 0.8, 1.0, 0.2, 0.8, 0.8, 0.6, 0.6, 0.8, 0.8, 0.6, 0.8],
	[4, 1.0, 1.0, 0.8, 0.8, 1.0, 0.8, 1.0, 0.6, 0.5, 0.8, 0.8, 0.6, 0.6, 0.8, 0.8, 0.6, 0.8],
	[4, 0.8, 1.4, 1.0, 0.6, 1.2, 0.6, 0.8, 0.5, 0.8, 0.8, 0.8, 0.6, 0.6, 0.8, 0.8, 0.6, 0.8],
	[3, 0.3, 2.0, 1.2, 0.3, 1.4, 0.5, 0.6, 0.2, 2.0, 1.2, 1.4, 0.6, 0.8, 0.3, 0.3, 0.6, 0.6],
	[4, 0.8, 0.8, 0.6, 1.4, 1.0, 0.8, 0.6, 0.8, 0.3, 0.8, 0.8, 0.6, 0.6, 0.8, 0.8, 0.6, 0.8],
	[4, 0.8, 1.2, 1.0, 0.6, 1.2, 0.6, 1.0, 0.5, 0.6, 0.8, 0.8, 0.6, 0.6, 0.8, 0.8, 0.6, 0.8],
	[4, 1.0, 1.0, 1.0, 0.8, 1.0, 1.0, 0.6, 0.8, 0.4, 0.8, 0.8, 0.6, 0.6, 0.8, 0.8, 0.6, 0.8],
	[3, 0.4, 1.8, 1.2, 0.4, 1.4, 0.5, 0.6, 0.3, 1.6, 1.2, 1.4, 0.6, 0.8, 0.3, 0.3, 0.6, 0.6],
	[4, 1.8, 0.5, 0.7, 1.2, 0.9, 0.9, 0.6, 1.2, 0.15, 0.6, 0.7, 0.6, 0.6, 0.9, 0.7, 0.5, 0.9],
	[4, 1.2, 0.9, 0.9, 0.8, 1.1, 1.0, 0.9, 0.8, 0.4, 0.8, 0.9, 0.6, 0.6, 0.8, 0.8, 0.5, 0.8],
	[4, 1.3, 0.65, 0.65, 1.3, 0.95, 0.85, 0.6, 1.0, 0.22, 0.7, 0.75, 0.6, 0.6, 0.85, 0.75, 0.55, 0.85],
	[3, 0.3, 1.8, 1.3, 0.3, 1.4, 0.6, 0.5, 0.2, 1.6, 1.1, 1.5, 0.5, 0.7, 0.4, 0.3, 0.5, 0.6],
]
## Tipos acrescentados depois (olhos 22+, narizes 24+, bocas 18+): pesos por grupo em tabelas à
## parte e sorteio próprio (_newer_pick), para os rostos que ficam com um tipo antigo não mudarem.
const EYE_V1 := 22
const NOSE_V1 := 24
const MOUTH_V1 := 18
const GROUP_EYE_W2: Array = [
	[0.8, 0.05, 0.6, 0.4, 0.5, 0.6, 0.6, 0.4],
	[0.8, 0.05, 0.7, 0.4, 0.9, 0.5, 0.7, 0.6],
	[0.7, 0.15, 0.6, 0.4, 0.7, 0.5, 0.5, 0.6],
	[0.8, 0.05, 0.5, 0.5, 0.6, 0.5, 0.4, 0.5],
	[0.6, 1.6, 0.4, 0.2, 0.3, 0.6, 0.2, 1.2],
	[0.8, 0.1, 0.9, 0.4, 0.9, 0.5, 0.7, 0.5],
	[0.6, 0.5, 0.5, 0.3, 0.5, 0.5, 0.4, 0.8],
	[0.6, 0.3, 0.5, 0.4, 0.5, 0.5, 0.4, 0.6],
	[0.8, 0.12, 0.6, 0.3, 0.4, 0.8, 0.7, 0.6],
	[0.8, 0.05, 0.9, 0.4, 0.8, 0.6, 0.9, 0.5],
	[0.6, 1.0, 0.5, 0.25, 0.35, 0.6, 0.4, 1.0],
	[0.6, 0.1, 0.6, 0.4, 0.5, 0.5, 0.8, 0.5],
]
const GROUP_NOSE_W2: Array = [
	[0.8, 0.4, 0.8, 0.3, 0.2, 0.7, 0.4, 0.6],
	[0.7, 0.3, 0.5, 0.5, 0.2, 1.2, 0.5, 0.3],
	[0.8, 0.5, 0.4, 0.8, 0.5, 0.5, 0.5, 0.4],
	[0.9, 0.6, 0.2, 1.6, 1.0, 0.1, 0.5, 0.2],
	[0.6, 0.7, 0.3, 0.8, 1.6, 0.1, 0.3, 0.3],
	[0.8, 0.4, 0.5, 0.6, 0.3, 0.9, 0.4, 0.3],
	[0.7, 0.4, 0.3, 0.7, 0.6, 1.0, 0.5, 0.2],
	[0.9, 0.5, 0.2, 1.4, 0.9, 0.2, 0.6, 0.2],
	[1.2, 0.6, 0.5, 0.5, 0.4, 0.4, 0.5, 0.9],
	[0.7, 0.2, 0.6, 0.4, 0.1, 1.5, 0.6, 0.2],
	[0.8, 0.6, 0.4, 0.7, 0.9, 0.6, 0.4, 0.4],
	[1.0, 0.5, 0.2, 1.3, 0.7, 0.5, 0.6, 0.1],
]
const GROUP_MOUTH_W2: Array = [
	[0.6, 0.6, 0.4, 0.5, 0.4, 0.6, 0.4, 0.5],
	[0.6, 0.6, 0.6, 0.5, 0.6, 0.4, 0.5, 0.5],
	[0.6, 0.6, 0.7, 0.5, 0.8, 0.4, 0.6, 0.5],
	[0.4, 0.7, 0.9, 0.5, 1.4, 0.1, 0.8, 0.4],
	[0.5, 0.5, 0.5, 0.4, 0.4, 0.7, 0.5, 0.4],
	[0.6, 0.6, 0.7, 0.5, 0.7, 0.4, 0.6, 0.5],
	[0.6, 0.5, 0.5, 0.5, 0.6, 0.5, 0.5, 0.5],
	[0.4, 0.6, 0.8, 0.5, 1.2, 0.2, 0.7, 0.4],
	[0.5, 0.5, 0.3, 0.5, 0.3, 0.9, 0.5, 0.5],
	[0.7, 0.7, 0.5, 0.5, 0.5, 0.5, 0.6, 0.6],
	[0.5, 0.5, 0.4, 0.4, 0.4, 0.8, 0.5, 0.4],
	[0.4, 0.6, 0.8, 0.5, 1.3, 0.1, 0.8, 0.4],
]
## Parâmetros que cada tipo mexe: guardados antes do tipo antigo para o tipo novo partir do zero.
const EYE_KEYS: Array[String] = ["eye_h", "eye_w", "eye_tilt", "deep", "hooded", "eye_dx", "lid", "bulge", "crease2", "epicanthic", "under_line", "scleral", "lash_heavy", "hood_outer"]
const NOSE_KEYS: Array[String] = ["nose_len", "nose_tip", "nose_w", "bridge_w", "bridge", "aquiline", "nose_hook", "nose_dx_t", "nose_up", "nostril", "nose_bulb", "nose_septum", "nose_pinch", "nose_flare", "bridge_low", "nose_bump"]
const MOUTH_KEYS: Array[String] = ["lip_u", "lip_l", "mouth_w", "corner", "bow", "philtrum", "lip_line", "pout", "lip_asym", "corner_lines"]
const FACE_KEYS: Array[String] = ["fw", "fh", "cheek_w", "jaw", "jaw_v", "chin_sq", "forehead", "fat", "cheekbone", "chin_len"]
const EAR_KEYS: Array[String] = ["ear", "ear_out", "lobe", "ear_top", "cauli"]


static func _snapshot(f: Dictionary, keys: Array[String]) -> Dictionary:
	var snap := {}
	for k in keys:
		snap[k] = f.get(k, null)
	return snap


static func _restore(f: Dictionary, snap: Dictionary) -> void:
	for k: String in snap:
		if snap[k] == null:
			f.erase(k)
		else:
			f[k] = snap[k]


## Tipo novo no lugar do sorteado? Com escolha no editor, vale a escolha.
static func _newer_type(seed_h: int, old_w: Array, new_w: Array, first: int, current: int, chosen: bool) -> int:
	if chosen:
		return current
	return _newer_pick(seed_h, old_w + new_w, first, current)


const TATTOOS: Array[String] = ["Sem tatuagem", "Escrita", "Tribal", "Estrela", "Asas", "Rosa", "Cruz", "Coroa", "Números romanos", "Terço", "Ramo de folhas", "Manga no ombro", "Nome do filho"]
const FACE_SHAPE_W: Array[float] = [4.0, 1.8, 2.2, 1.4, 1.1, 1.6, 0.7, 1.4, 1.2, 1.0, 0.9, 0.8, 1.0, 1.1, 0.8, 1.4, 1.3, 0.5]
const EYE_NAMES: Array[String] = ["Castanho-escuro", "Castanho", "Mel", "Verde", "Azul", "Cinza", "Quase preto",
	"Âmbar", "Avelã", "Azul-claro", "Azul-acinzentado", "Verde-acinzentado"]
const EYE_COLORS: Array[Color] = [Color("#2E1C12"), Color("#58381F"), Color("#8A6A36"), Color("#57804D"), Color("#4A7DB4"),
	Color("#7C8B97"), Color("#1B120D"), Color("#9C6620"), Color("#6D6636"), Color("#7AA6CF"), Color("#5E7D93"), Color("#6E8672")]
## Olhos claros costumam ter um anel castanho/âmbar em volta da pupila.
const EYE_LIGHT: Array[int] = [2, 3, 4, 5, 8, 9, 10, 11]

# ---------------------------------------------------------------------------
# Fenótipo por etnia
# nor, eur, med, arb, lat, and, mix, afr, eas, sas, hae, pac, sea,
# slv, bal, cel, cau, naf, cas, nil, mel, sah
# Médias de população (antropometria e genética de pigmentação), nunca o rosto de alguém:
# dentro de cada uma a variação é grande e as faixas se sobrepõem, como na vida real.
# ---------------------------------------------------------------------------
## Faixa de tom de pele (índices contínuos em SKIN_COLORS).
const ETH_SKIN_RANGE: Array = [[0.0, 2.0], [0.4, 3.0], [1.4, 4.0], [2.0, 5.0], [2.0, 6.0], [3.4, 6.4], [3.2, 8.0], [5.8, 9.0], [0.9, 3.3], [3.4, 7.4], [5.4, 8.6], [3.6, 6.4], [2.6, 5.6],
	[0.0, 2.4], [0.6, 3.2], [-0.4, 1.5], [1.2, 4.0], [1.6, 5.8], [1.0, 4.2], [7.4, 10.4], [5.6, 9.4], [4.8, 8.6]]
## Subtom: [rosado, neutro, oliva, dourado].
const ETH_UNDERTONE: Array = [
	[5, 3, 0.3, 0.5], [3, 4, 1, 1], [0.5, 3, 4, 1.5], [0.3, 3, 3, 2], [0.5, 3, 2, 3], [0.2, 2, 1, 4], [0.5, 4, 1, 3],
	[0.5, 5, 0.5, 2], [0.3, 2, 1, 5], [0.2, 3, 2, 3], [0.3, 5, 1, 2], [0.3, 3, 1, 4], [0.2, 2, 2, 5],
	[4, 4, 0.4, 0.6], [1.5, 3.5, 2.5, 1], [6, 2.5, 0.2, 0.3], [0.5, 3, 4, 1.5], [0.4, 3, 3, 2.5], [0.6, 2.5, 1.2, 4],
	[0.2, 5, 0.3, 1.2], [0.3, 4.5, 0.5, 2], [0.3, 4, 0.8, 3],
]
## Pesos das cores de cabelo (0..11).
const ETH_HAIR_COLOR: Array = [
	[0.3, 1.5, 1.6, 1.3, 1.3, 1.3, 0.4, 0.03, 0.2, 0.9, 0.0, 0.0, 0.25, 0.004],
	[0.8, 2.2, 1.7, 0.8, 0.5, 0.3, 0.12, 0.03, 0.25, 0.3, 0.0, 0.01, 0.3, 0.006],
	[2.0, 2.2, 1.0, 0.3, 0.1, 0.05, 0.05, 0.03, 0.15, 0.03, 0.1, 0.02, 0.15, 0.008],
	[3.0, 1.6, 0.4, 0.1, 0.0, 0.0, 0.03, 0.03, 0.1, 0.0, 0.3, 0.02, 0.05, 0.006],
	[2.5, 2.0, 0.6, 0.2, 0.08, 0.04, 0.03, 0.06, 0.12, 0.0, 0.2, 0.08, 0.2, 0.01],
	[4.0, 1.2, 0.2, 0.0, 0.0, 0.0, 0.0, 0.03, 0.0, 0.0, 0.8, 0.02, 0.03, 0.003],
	[3.0, 1.5, 0.4, 0.1, 0.05, 0.0, 0.02, 0.08, 0.05, 0.0, 0.3, 0.2, 0.25, 0.012],
	[5.0, 0.8, 0.1, 0.0, 0.0, 0.0, 0.0, 0.12, 0.0, 0.0, 0.3, 0.25, 0.04, 0.012],
	[3.0, 1.4, 0.3, 0.05, 0.0, 0.0, 0.0, 0.06, 0.1, 0.0, 1.8, 0.05, 0.02, 0.012],
	[3.5, 1.4, 0.2, 0.0, 0.0, 0.0, 0.0, 0.02, 0.1, 0.0, 1.0, 0.02, 0.02, 0.004],
	[4.5, 1.2, 0.1, 0.0, 0.0, 0.0, 0.0, 0.05, 0.0, 0.0, 0.3, 0.1, 0.03, 0.01],
	[3.5, 1.5, 0.3, 0.05, 0.02, 0.0, 0.02, 0.04, 0.05, 0.0, 0.4, 0.1, 0.08, 0.008],
	[3.5, 1.2, 0.2, 0.0, 0.0, 0.0, 0.0, 0.05, 0.05, 0.0, 1.2, 0.05, 0.03, 0.01],
	# eslava: castanho-claro e loiro-escuro acinzentados ("russo") são a regra; preto é raro
	[0.4, 1.7, 2.0, 1.7, 1.4, 0.6, 0.15, 0.04, 0.12, 1.3, 0.0, 0.01, 0.3, 0.006],
	# balcânica: escuro na maioria, com uma parte castanho-clara
	[1.6, 2.6, 1.5, 0.6, 0.3, 0.12, 0.05, 0.04, 0.2, 0.2, 0.05, 0.02, 0.2, 0.008],
	# celta: ~10% ruivos e uns 5% acaju (a maior frequência do mundo)
	[0.4, 2.0, 1.8, 1.2, 0.7, 0.4, 0.8, 0.03, 0.45, 0.4, 0.0, 0.01, 0.25, 0.006],
	[2.8, 2.2, 0.7, 0.15, 0.04, 0.01, 0.03, 0.03, 0.15, 0.02, 0.2, 0.02, 0.06, 0.006],
	# norte-africana: escuro, com castanho-claro e até loiro e ruivo entre os berberes
	[2.8, 1.9, 0.7, 0.25, 0.08, 0.02, 0.05, 0.03, 0.15, 0.0, 0.25, 0.03, 0.08, 0.008],
	[3.5, 1.4, 0.3, 0.05, 0.02, 0.0, 0.01, 0.03, 0.05, 0.0, 1.0, 0.03, 0.02, 0.006],
	[5.0, 0.6, 0.05, 0.0, 0.0, 0.0, 0.0, 0.1, 0.0, 0.0, 0.5, 0.2, 0.03, 0.01],
	# melanésia: crespo loiro natural em parte das ilhas (Salomão, Vanuatu)
	[4.2, 1.0, 0.2, 0.05, 0.1, 0.15, 0.02, 0.05, 0.05, 0.0, 0.3, 0.15, 0.2, 0.01],
	[5.0, 0.8, 0.1, 0.0, 0.0, 0.0, 0.0, 0.1, 0.0, 0.0, 0.3, 0.2, 0.04, 0.01],
]
## Pesos por etnia: [castanho-escuro, castanho, mel, verde, azul, cinza, quase preto, âmbar, avelã,
## azul-claro, azul-acinzentado, verde-acinzentado].
const ETH_EYES: Array = [
	[0.5, 1.0, 0.8, 1.0, 2.2, 1.0, 0.0, 0.1, 0.8, 1.6, 1.4, 0.8],
	[1.5, 2.0, 1.0, 0.8, 1.0, 0.5, 0.1, 0.2, 1.0, 0.5, 0.6, 0.5],
	[2.0, 2.0, 0.9, 0.4, 0.3, 0.1, 0.3, 0.3, 0.8, 0.1, 0.15, 0.2],
	[3.0, 2.0, 0.6, 0.25, 0.05, 0.02, 0.8, 0.3, 0.5, 0.02, 0.05, 0.1],
	[3.0, 2.0, 0.5, 0.15, 0.1, 0.02, 0.6, 0.3, 0.4, 0.03, 0.05, 0.05],
	[5.0, 1.0, 0.05, 0.0, 0.0, 0.0, 1.5, 0.05, 0.02, 0.0, 0.0, 0.0],
	[4.0, 2.0, 0.4, 0.12, 0.05, 0.0, 1.0, 0.25, 0.3, 0.02, 0.03, 0.05],
	[5.0, 1.0, 0.05, 0.0, 0.0, 0.0, 2.5, 0.05, 0.0, 0.0, 0.0, 0.0],
	[5.0, 1.0, 0.05, 0.0, 0.0, 0.0, 2.5, 0.02, 0.0, 0.0, 0.0, 0.0],
	[4.0, 1.6, 0.4, 0.08, 0.0, 0.0, 1.5, 0.2, 0.3, 0.0, 0.0, 0.05],
	[5.0, 1.0, 0.1, 0.0, 0.0, 0.0, 2.0, 0.05, 0.02, 0.0, 0.0, 0.0],
	[5.0, 1.0, 0.05, 0.0, 0.0, 0.0, 2.0, 0.05, 0.0, 0.0, 0.0, 0.0],
	[5.0, 1.0, 0.05, 0.0, 0.0, 0.0, 2.0, 0.05, 0.0, 0.0, 0.0, 0.0],
	# eslava: metade com olho claro (cinza e azul-acinzentado mais que o azul nórdico)
	[0.7, 1.4, 0.7, 0.9, 1.5, 1.4, 0.05, 0.1, 0.9, 0.9, 1.7, 1.0],
	[1.8, 2.0, 1.0, 0.9, 0.8, 0.4, 0.15, 0.3, 1.0, 0.3, 0.5, 0.5],
	# celta: azul-claro e verde mais que em qualquer lugar
	[0.4, 0.9, 0.5, 1.4, 2.2, 0.8, 0.0, 0.05, 0.6, 1.8, 1.2, 0.9],
	[2.6, 2.4, 0.9, 0.35, 0.12, 0.08, 0.4, 0.35, 0.8, 0.04, 0.1, 0.2],
	[3.0, 2.0, 0.7, 0.3, 0.12, 0.05, 0.7, 0.35, 0.6, 0.05, 0.08, 0.15],
	[4.0, 1.6, 0.4, 0.1, 0.03, 0.02, 1.5, 0.2, 0.3, 0.0, 0.02, 0.06],
	[5.0, 0.8, 0.03, 0.0, 0.0, 0.0, 3.0, 0.05, 0.0, 0.0, 0.0, 0.0],
	[5.0, 1.0, 0.05, 0.0, 0.0, 0.0, 2.2, 0.08, 0.0, 0.0, 0.0, 0.0],
	[5.0, 1.2, 0.08, 0.0, 0.0, 0.0, 2.0, 0.15, 0.02, 0.0, 0.0, 0.0],
]
## Textura do cabelo: [liso, ondulado, cacheado, crespo].
const ETH_TEXTURE: Array = [
	[5, 3, 0.8, 0], [5, 4, 1.4, 0], [3, 4, 2.4, 0.1], [2.5, 4, 3, 0.3], [3, 3.5, 2.5, 0.8], [7, 1.5, 0.3, 0],
	[0.8, 2, 3.5, 3], [0, 0, 0.4, 8], [9, 1, 0.2, 0], [4, 4, 2, 0.2], [0, 0.4, 3, 6], [1, 3, 4, 1.5], [7, 2, 0.8, 0],
	[6, 3, 0.5, 0], [4, 4, 1.5, 0.02], [4.5, 3.5, 1.2, 0], [2.8, 4.5, 2.2, 0.05], [1.8, 3.5, 3.5, 1.0], [8, 1.4, 0.3, 0],
	[0, 0, 0.2, 9], [0, 0.3, 2.5, 7], [0, 0.5, 2.5, 6],
]
## Cabelo crespo fora de quem tem ascendência africana é raro: parte de quem sorteou crespo nessas
## etnias fica com cacheado (sorteio à parte). Chance de continuar crespo, por etnia.
const COILY_KEEP: Array[float] = [1.0, 1.0, 0.15, 0.6, 0.5, 1.0, 1.0, 1.0, 1.0, 0.15, 1.0, 1.0, 1.0,
	1.0, 0.2, 1.0, 0.15, 0.5, 1.0, 1.0, 1.0, 1.0]
## Penteados de cabelo crespo (black power, nagô, twists, dreads, esponja...): chance de alguém de
## cada etnia manter um deles quando sorteia; fora da ascendência africana, quase sempre vira um
## corte comum.
const AFRO_STYLE_KEEP: Array[float] = [0.05, 0.06, 0.1, 0.3, 0.45, 0.1, 1.0, 1.0, 0.04, 0.08, 1.0, 0.7, 0.05,
	0.04, 0.05, 0.05, 0.06, 0.35, 0.04, 1.0, 0.8, 1.0]
const AFRO_STYLE_WORDS: Array[String] = ["crespo", "afro", "black power", "esponja", "twist", "locs", "dread", "nagô",
	"trança", "box braids", "waves", "high top", "frohawk", "puff", "freeform", "tufinhos"]
## Médias por etnia: largura do nariz, altura do dorso do nariz, lábios, abertura dos olhos,
## largura do rosto, maçãs do rosto, arco superciliar.
const ETH_NOSE_W: Array[float] = [0.15, 0.155, 0.16, 0.165, 0.17, 0.18, 0.19, 0.225, 0.17, 0.175, 0.18, 0.21, 0.19,
	0.158, 0.158, 0.15, 0.163, 0.168, 0.172, 0.205, 0.228, 0.19]
const ETH_BRIDGE: Array[float] = [0.95, 0.9, 0.95, 1.05, 0.75, 0.85, 0.6, 0.4, 0.35, 0.8, 0.75, 0.5, 0.4,
	0.82, 1.08, 0.88, 1.15, 0.98, 0.6, 0.55, 0.62, 0.68]
const ETH_LIPS: Array[float] = [0.9, 1.0, 1.05, 1.05, 1.1, 1.0, 1.25, 1.4, 1.0, 1.1, 1.2, 1.3, 1.15,
	0.93, 1.0, 0.9, 1.03, 1.12, 1.0, 1.32, 1.3, 1.22]
const ETH_EYE_OPEN: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0, 0.9, 1.0, 1.0, 0.7, 1.0, 1.0, 0.9, 0.82,
	0.95, 1.0, 1.0, 1.0, 1.0, 0.8, 1.0, 0.95, 1.0]
const ETH_FACE_W: Array[float] = [1.0, 1.0, 0.99, 0.98, 1.01, 1.04, 1.0, 1.0, 1.05, 0.98, 0.95, 1.07, 1.03,
	1.035, 0.985, 1.0, 0.97, 0.98, 1.06, 0.94, 1.03, 0.95]
const ETH_CHEEK: Array[float] = [0.9, 0.95, 1.0, 1.0, 1.05, 1.2, 1.05, 1.05, 1.2, 1.0, 1.1, 1.15, 1.15,
	1.1, 1.0, 0.9, 0.98, 1.0, 1.22, 1.1, 1.05, 1.08]
const ETH_RIDGE: Array[float] = [1.0, 0.95, 0.95, 1.05, 0.85, 0.8, 0.8, 0.8, 0.35, 0.9, 0.8, 0.9, 0.5,
	0.95, 1.12, 0.95, 1.1, 1.0, 0.6, 0.85, 1.15, 0.85]
const ETH_MONOLID: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.02, 0.15, 0.03, 0.0, 0.72, 0.0, 0.0, 0.05, 0.35,
	0.03, 0.0, 0.0, 0.0, 0.0, 0.45, 0.0, 0.0, 0.0]
const ETH_AQUILINE: Array[float] = [0.1, 0.12, 0.2, 0.35, 0.08, 0.3, 0.05, 0.02, 0.0, 0.15, 0.18, 0.02, 0.0,
	0.07, 0.3, 0.1, 0.4, 0.25, 0.12, 0.05, 0.2, 0.12]
## Genética de barba (média) e de calvície (média).
const ETH_BEARD_GENE: Array[float] = [0.75, 0.8, 0.9, 0.95, 0.7, 0.35, 0.62, 0.55, 0.16, 0.88, 0.45, 0.55, 0.18,
	0.74, 0.88, 0.72, 0.96, 0.9, 0.38, 0.42, 0.78, 0.5]
const ETH_BALD_GENE: Array[float] = [0.45, 0.45, 0.45, 0.42, 0.35, 0.25, 0.35, 0.32, 0.25, 0.38, 0.3, 0.3, 0.25,
	0.45, 0.47, 0.45, 0.5, 0.42, 0.3, 0.3, 0.35, 0.3]
## Traços das etnias 13+ que as antigas não tinham (nas antigas ficam neutros, para os rostos
## que já existem não mudarem): altura do rosto, espessura da sobrancelha, comprimento do nariz,
## largura da mandíbula e inclinação dos olhos.
const ETH_FACE_H: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0,
	0.985, 1.03, 1.0, 1.02, 1.01, 0.985, 1.035, 0.99, 1.025]
const ETH_BROW_T: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0,
	0.95, 1.08, 0.88, 1.15, 1.05, 0.88, 0.95, 1.0, 0.95]
const ETH_NOSE_LEN: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0,
	0.97, 1.05, 0.98, 1.06, 1.02, 0.96, 1.0, 0.98, 1.02]
const ETH_JAW: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
	0.02, 0.03, 0.0, 0.0, 0.0, 0.02, -0.02, 0.02, -0.02]
const ETH_EYE_TILT: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
	0.006, 0.0, 0.0, 0.0, 0.0, 0.022, 0.0, 0.0, 0.0]
## Etnias de pele e cabelo claros (loiro natural por baixo da tinta, sardas).
const LIGHT_ETH: Array[int] = [E_NOR, E_EUR, E_SLV, E_CEL]


static func style_group(eth: int) -> int:
	if eth in [E_AFR, E_HAE, E_NIL, E_MEL, E_SAH]:
		return 1
	if eth in [E_EAS, E_SEA, E_CAS]:
		return 2
	return 0


## Todos os traços de um rosto. `age` muda barba, cabelos brancos, entradas e rugas.
static func features(seed_value: int, eth: int, age: int, look: Dictionary = {}) -> Dictionary:
	seed_value = int(look.get("semente", seed_value))
	eth = int(look.get("base_visual", eth))
	var f := features_base(seed_value, eth, age, look)
	features_finish(f, seed_value, age, look)
	if look.has("rosto_semente") and int(look.rosto_semente) != seed_value:
		return _other_head(f, int(look.rosto_semente), eth, age, look)
	return f


## O que continua do dono quando a cabeça vem de outra semente.
const BODY_KEYS := ["ink_seed", "texture_seed", "tattoo", "tattoo_seed", "tattoo_side", "body_tat", "ink_options", "ink_free", "chest_hair", "build", "muscle", "body_fat",
	"collar", "neck_w", "trap", "stature_cm", "weight_kg", "heavy", "bust", "waist", "hips", "anatomy"]


## Rosto copiado de outro atleta na Oficina: a cabeça segue a semente de lá; corpo, pelos e tinta seguem os dele.
static func _other_head(own: Dictionary, seed_value: int, eth: int, age: int, look: Dictionary) -> Dictionary:
	var f := features_base(seed_value, eth, age, look)
	features_finish(f, seed_value, age, look)
	for k: String in BODY_KEYS:
		if own.has(k):
			f[k] = own[k]
	return f


## O rosto até antes do genoma visual (`look.dna`): nada aqui lê o genoma. A identidade visual
## sorteia até oito genomas por lutador novo; com esta parte montada uma vez só, cada tentativa
## refaz apenas o final (`features_finish`), e o resultado é o mesmo de `features` (1.64).
static func features_base(seed_value: int, eth: int, age: int, look: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var e := clampi(eth, 0, ETH_COUNT - 1)
	var f := {}
	f["eth"] = e
	f["age"] = age
	f["ink_seed"] = seed_value
	if look.has("chest_hair"):
		f["chest_hair"] = clampf(float(look.chest_hair), 0.0, 1.0)
	if look.has("ink"):
		f["ink_options"] = InkStudio.clean(look.ink)
	if look.has("tinta"):
		f["ink_free"] = InkCatalog.clean(look.tinta)
	var youth := clampf((21.0 - age) / 6.0, 0.0, 1.0) # traços mais suaves no adolescente
	var aging := clampf((age - 28.0) / 20.0, 0.0, 1.0)

	# --- Pele -----------------------------------------------------------------
	var rg: Array = ETH_SKIN_RANGE[e]
	var sk := lerpf(float(rg[0]), float(rg[1]), (rng.randf() + rng.randf()) * 0.5)
	# Extremos da escala (porcelana, retinto) num sorteio à parte: quem já existia não muda de tom
	var skx := RandomNumberGenerator.new()
	skx.seed = hash([seed_value, "pele"])
	var ext_roll := skx.randf()
	var ext_amt := skx.randf()
	if sk <= float(rg[0]) + 0.6 and float(rg[0]) <= 1.0 and ext_roll < 0.35:
		sk -= ext_amt * 1.0 # porcelana (nórdicos, europeus, leste asiático claro)
	elif sk >= 7.6 and ext_roll < 0.45:
		sk += ext_amt * (float(rg[1]) - 7.0) # retinto (África, Pacífico)
	elif ext_roll > 0.9:
		sk += (ext_amt - 0.5) * 0.8 # um pouco fora da faixa típica, para mais variedade
	sk = clampf(sk, SKIN_MIN, SKIN_MAX)
	if look.has("sk"):
		sk = clampf(float(look["sk"]), SKIN_MIN, SKIN_MAX)
	f["skin_i"] = sk
	var under := RngUtil.weighted_index(rng, ETH_UNDERTONE[e])
	f["undertone"] = under
	var skin := skin_at(sk)
	var tint: Color = [Color("#F2B8B0"), skin, Color("#B9A566"), Color("#E8B472")][under]
	skin = skin.lerp(tint, 0.1 if under != 1 else 0.0)
	# 1.53: cada pessoa com o próprio matiz e saturação (sorteio à parte: os outros sorteios não
	# mudam). Duas pessoas do mesmo índice de pele não saem mais exatamente da mesma cor.
	var stn := RandomNumberGenerator.new()
	stn.seed = hash([seed_value, "tom-153"])
	skin = Color.from_hsv(wrapf(skin.h + stn.randfn(0.0, 0.006), 0.0, 1.0), clampf(skin.s * (1.0 + stn.randfn(0.0, 0.06)), 0.05, 0.75), skin.v, skin.a)
	# 3.82: o que falta para a pele da foto de estúdio (claridade, vermelho e amarelo, em Lab).
	var ps: Variant = look.get("ps")
	if ps is Array and (ps as Array).size() == 3 and look.has("sk"):
		skin = toned(skin, ps[0], ps[1], ps[2])
	f["skin"] = skin
	f["rosy"] = rng.randf_range(0.2, 1.0) * (1.0 - clampf(sk / 9.0, 0.0, 0.8)) * (1.3 if under == 0 else 1.0)
	f["blotch_seed"] = rng.randi()

	# --- Formato da cabeça ------------------------------------------------------
	var fwm: float = ETH_FACE_W[e]
	f["fw"] = rng.randf_range(0.2, 0.228) * fwm
	f["fh"] = rng.randf_range(0.28, 0.305)
	f["cheek_w"] = rng.randf_range(0.97, 1.03) # largura nas maçãs (relativa)
	f["jaw"] = rng.randf_range(0.68, 0.9) - youth * 0.04 # largura da mandíbula
	f["jaw_v"] = rng.randf_range(0.45, 0.66) # altura do ângulo da mandíbula
	f["chin_sq"] = rng.randf_range(1.25, 2.0) + (0.35 if rng.randf() < 0.25 else 0.0) # queixo quadrado ↔ fino
	f["chin_cleft"] = rng.randf() < 0.12
	f["forehead"] = rng.randf_range(0.9, 0.98)
	# Atletas: a maioria tem rosto de peso normal (nem chupado nem cheio)
	# (1.64: o jovem ganha 0,04 de bochecha, era 0,1: atleta de 18 a 20 anos saía de rosto redondo)
	f["fat"] = clampf(rng.randf_range(0.05, 0.4) + youth * 0.04 + aging * 0.12, 0.0, 1.0)
	f["cheekbone"] = rng.randf_range(0.6, 1.2) * float(ETH_CHEEK[e])
	f["ridge"] = rng.randf_range(0.6, 1.2) * float(ETH_RIDGE[e]) * (1.0 - youth * 0.4)
	f["ear"] = rng.randf_range(0.88, 1.12) + aging * 0.06
	f["ear_out"] = rng.randf_range(0.0, 1.0) * (1.0 if rng.randf() < 0.35 else 0.4)
	# Beleza: harmonia, simetria e pele. Não depende da etnia; muda proporções mais adiante.
	var brng := RandomNumberGenerator.new()
	brng.seed = hash([seed_value, "beleza"])
	# Pedido do dono (08/10): rostos mais bonitos e humanos. A maioria é de boa aparência, uma
	# parte é bonita de verdade e poucos são comuns; ninguém sai com cara de caricatura.
	var beauty := clampf((brng.randf() + brng.randf() + brng.randf()) / 3.0 * 0.94 + 0.03, 0.0, 1.0)
	var tail := brng.randf()
	if tail < 0.12:
		beauty = brng.randf_range(0.86, 1.0)
	elif tail < 0.15:
		beauty = brng.randf_range(0.32, 0.45)
	if look.has("bt"):
		beauty = clampf(float(look["bt"]), 0.0, 1.0)
	var ugly := 1.0 - beauty
	f["beauty"] = beauty
	f["asym"] = rng.randf_range(-1.0, 1.0) * (0.2 + ugly * 0.8)

	# --- Olhos ------------------------------------------------------------------
	var eye_i := RngUtil.weighted_index(rng, ETH_EYES[e])
	if look.has("ey"):
		eye_i = clampi(int(look["ey"]), 0, EYE_COLORS.size() - 1)
	f["eye_i"] = eye_i
	rng.randf()
	rng.randf() # mantém a sequência do sorteio
	# Cor dos olhos: pequena variação em torno do tom, anel central e, raramente, heterocromia
	var erng := RandomNumberGenerator.new()
	erng.seed = hash([seed_value, "olhos"])
	var ec := EYE_COLORS[eye_i]
	f["eye"] = Color.from_hsv(fposmod(ec.h + erng.randf_range(-0.02, 0.02), 1.0), clampf(ec.s * erng.randf_range(0.85, 1.15), 0.0, 1.0), clampf(ec.v * erng.randf_range(0.88, 1.12), 0.0, 1.0))
	var ring := 0.0
	if eye_i in EYE_LIGHT and erng.randf() < (0.7 if eye_i in [3, 8, 11] else 0.3):
		ring = erng.randf_range(0.35, 0.9)
	f["eye_ring"] = ring
	f["eye_in"] = Color("#8A5A26").lerp(Color("#B98A3A"), erng.randf())
	f["limbal"] = clampf(erng.randf_range(0.4, 1.0) - maxf(0.0, age - 28.0) * 0.02, 0.1, 1.0)
	var het := erng.randf()
	f["hetero"] = 1 if het < 0.004 else (2 if het < 0.014 else 0)
	if look.has("het"):
		f["hetero"] = clampi(int(look["het"]), 0, 2)
	var other := EYE_COLORS[[1, 4, 3, 2][erng.randi_range(0, 3)]]
	if other.is_equal_approx(ec):
		other = EYE_COLORS[1 if eye_i != 1 else 4]
	f["eye_b"] = other
	f["hetero_side"] = -1.0 if erng.randf() < 0.5 else 1.0
	f["hetero_ang"] = erng.randf_range(0.0, TAU)
	var eye_open: float = ETH_EYE_OPEN[e]
	f["eye_w"] = rng.randf_range(0.21, 0.255)
	f["eye_h"] = rng.randf_range(0.095, 0.125) * eye_open * (1.0 - aging * 0.1)
	f["eye_dx"] = rng.randf_range(0.4, 0.47)
	f["eye_y"] = rng.randf_range(-0.06, 0.02)
	f["eye_tilt"] = rng.randf_range(-0.015, 0.035) + (0.03 if e == E_EAS or e == E_SEA else 0.0)
	f["monolid"] = rng.randf() < float(ETH_MONOLID[e])
	f["hooded"] = rng.randf() < 0.25 + aging * 0.3
	f["deep"] = rng.randf_range(0.5, 1.2) * float(ETH_RIDGE[e]) + 0.2
	f["gaze"] = rng.randf_range(-0.15, 0.15)
	f["lashes"] = rng.randf_range(0.5, 1.0)

	# --- Sobrancelhas -----------------------------------------------------------
	f["brow_t"] = rng.randf_range(0.05, 0.085) * (0.8 if e == E_EAS or e == E_SEA else 1.0)
	f["brow_arch"] = rng.randf_range(0.0, 0.06)
	f["brow_tilt"] = rng.randf_range(-0.03, 0.04)
	f["brow_len"] = rng.randf_range(0.4, 0.5)
	f["brow_gap"] = rng.randf_range(0.17, 0.23)
	f["brow_dens"] = rng.randf_range(0.55, 1.0)
	var ub := rng.randf()
	f["unibrow"] = (ub < 0.04 and e in [E_ARB, E_MED, E_SAS, E_BAL, E_NAF]) or (ub < 0.09 and e == E_CAU)

	# --- Nariz ------------------------------------------------------------------
	f["nose_w"] = rng.randf_range(0.85, 1.2) * float(ETH_NOSE_W[e]) + aging * 0.01
	f["nose_len"] = rng.randf_range(0.26, 0.35)
	f["bridge"] = clampf(rng.randf_range(0.7, 1.25) * float(ETH_BRIDGE[e]), 0.2, 1.4)
	f["bridge_w"] = rng.randf_range(0.055, 0.085) * (1.3 if float(ETH_BRIDGE[e]) < 0.6 else 1.0)
	f["aquiline"] = rng.randf() < float(ETH_AQUILINE[e])
	f["nose_tip"] = rng.randf_range(0.8, 1.25)

	# --- Boca -------------------------------------------------------------------
	var lips: float = ETH_LIPS[e]
	f["mouth_w"] = rng.randf_range(0.27, 0.36) * (1.0 + (lips - 1.0) * 0.3)
	f["mouth_y"] = rng.randf_range(0.55, 0.61)
	f["lip_u"] = rng.randf_range(0.032, 0.05) * lips * (1.0 - aging * 0.2)
	f["lip_l"] = rng.randf_range(0.05, 0.075) * lips * (1.0 - aging * 0.15)
	f["bow"] = rng.randf_range(0.2, 1.0)
	f["smile"] = rng.randf_range(-0.35, 0.8)

	# --- Variedade: formato dos olhos e proporções (sorteio próprio) -----------
	var vrng := RandomNumberGenerator.new()
	vrng.seed = hash([seed_value, "variedade"])
	var eye_shape := RngUtil.weighted_index(vrng, GROUP_EYE_W[ETH_GROUP[e]])
	if look.has("es"):
		eye_shape = clampi(int(look["es"]), 0, EYE_SHAPES.size() - 1)
	f["eye_shape"] = eye_shape
	var eye0 := _snapshot(f, EYE_KEYS)
	match eye_shape:
		1:
			f["eye_h"] = float(f["eye_h"]) * 1.2
			f["eye_w"] = float(f["eye_w"]) * 1.05
		2:
			f["eye_h"] = float(f["eye_h"]) * 0.8
			f["eye_w"] = float(f["eye_w"]) * 1.03
		3:
			f["eye_tilt"] = float(f["eye_tilt"]) - 0.035
		4:
			f["eye_tilt"] = float(f["eye_tilt"]) + 0.035
		5:
			f["deep"] = float(f["deep"]) * 1.35
			f["hooded"] = bool(f["hooded"]) or vrng.randf() < 0.5
		6:
			f["eye_dx"] = float(f["eye_dx"]) + 0.035
		7:
			f["eye_dx"] = float(f["eye_dx"]) - 0.03
		8: # encapuzado: a pálpebra de cima desce sobre o olho
			f["hooded"] = true
			f["lid"] = vrng.randf_range(0.25, 0.45)
		9: # saltado: olho grande, aparece branco embaixo
			f["eye_h"] = float(f["eye_h"]) * 1.12
			f["bulge"] = vrng.randf_range(0.5, 1.0)
		10: # pequenos
			f["eye_h"] = float(f["eye_h"]) * 0.82
			f["eye_w"] = float(f["eye_w"]) * 0.88
		11: # triste: canto de fora bem caído
			f["eye_tilt"] = float(f["eye_tilt"]) - 0.06
			f["lid"] = vrng.randf_range(0.1, 0.25)
		12: # felino: alongado e puxado para cima
			f["eye_w"] = float(f["eye_w"]) * 1.08
			f["eye_h"] = float(f["eye_h"]) * 0.86
			f["eye_tilt"] = float(f["eye_tilt"]) + 0.05
		13: # semicerrado
			f["lid"] = vrng.randf_range(0.35, 0.55)
		14: # amendoado grande
			f["eye_h"] = float(f["eye_h"]) * 1.1
			f["eye_w"] = float(f["eye_w"]) * 1.06
			f["eye_tilt"] = float(f["eye_tilt"]) + 0.015
		15: # redondo
			f["eye_h"] = float(f["eye_h"]) * 1.17
			f["eye_w"] = float(f["eye_w"]) * 0.96
		16: # levemente caído
			f["eye_tilt"] = float(f["eye_tilt"]) - 0.025
			f["lid"] = vrng.randf_range(0.06, 0.14)
		17: # estreito e puxado
			f["eye_h"] = float(f["eye_h"]) * 0.82
			f["eye_tilt"] = float(f["eye_tilt"]) + 0.045
		18: # pálpebra pesada
			f["hooded"] = true
			f["lid"] = vrng.randf_range(0.18, 0.3)
			f["eye_h"] = float(f["eye_h"]) * 0.95
		19: # fundo e pequeno
			f["deep"] = float(f["deep"]) * 1.3
			f["eye_h"] = float(f["eye_h"]) * 0.88
			f["eye_w"] = float(f["eye_w"]) * 0.93
		20: # abertos e afastados
			f["eye_dx"] = float(f["eye_dx"]) + 0.025
			f["eye_h"] = float(f["eye_h"]) * 1.07
		21: # amendoado fino
			f["eye_w"] = float(f["eye_w"]) * 1.07
			f["eye_h"] = float(f["eye_h"]) * 0.88
			f["eye_tilt"] = float(f["eye_tilt"]) + 0.02
	var eye2 := _newer_type(hash([seed_value, "es2"]), GROUP_EYE_W[ETH_GROUP[e]], GROUP_EYE_W2[ETH_GROUP[e]], EYE_V1, eye_shape, look.has("es"))
	if eye2 >= EYE_V1:
		_restore(f, eye0)
		f["eye_shape"] = eye2
		_eye_v2(f, eye2)
	var eye4 := _anatomy_type4(hash([seed_value, "es4"]), EYE_V4, ANATOMY_EYES4.size(), int(f["eye_shape"]), look.has("es"))
	# Pálpebra única só no leste e no centro da Ásia (um europeu com ela não parece europeu)
	if eye4 == EYE_V4 + 2 and not look.has("es") and ETH_GROUP[e] not in [4, 10]:
		eye4 = int(f["eye_shape"])
	if eye4 >= EYE_V4:
		_restore(f, eye0)
		f["eye_shape"] = eye4
		_traits(f, ANATOMY_EYES4[eye4 - EYE_V4])
	else:
		var eye3 := _anatomy_type(hash([seed_value, "es3"]), 30, ANATOMY_EYES.size(), int(f["eye_shape"]), look.has("es"))
		if eye3 >= 30:
			_restore(f, eye0)
			f["eye_shape"] = eye3
			_traits(f, ANATOMY_EYES[eye3 - 30])
	f["fw"] = float(f["fw"]) * vrng.randf_range(0.95, 1.06)
	f["fh"] = float(f["fh"]) * vrng.randf_range(0.965, 1.045)
	f["nose_w"] = float(f["nose_w"]) * vrng.randf_range(0.88, 1.16)
	f["nose_len"] = float(f["nose_len"]) * vrng.randf_range(0.92, 1.1)
	f["mouth_w"] = float(f["mouth_w"]) * vrng.randf_range(0.9, 1.1)
	var lipk := vrng.randf_range(0.85, 1.2)
	f["lip_u"] = float(f["lip_u"]) * lipk
	f["lip_l"] = float(f["lip_l"]) * lipk * vrng.randf_range(0.95, 1.08)
	f["brow_t"] = float(f["brow_t"]) * vrng.randf_range(0.82, 1.28)
	f["ear"] = float(f["ear"]) * vrng.randf_range(0.92, 1.1)
	_face_shape(f, seed_value)

	# --- Cabelo -----------------------------------------------------------------
	var hc_i := RngUtil.weighted_index(rng, ETH_HAIR_COLOR[e])
	if hc_i == HC_TIPS and age > 30:
		hc_i = 0
	if hc_i == HC_RED_DYE and age > 28:
		hc_i = 1
	if look.has("hc"):
		hc_i = clampi(int(look["hc"]), 0, HAIR_COLORS.size() - 1)
	f["hair_i"] = hc_i
	var tex := RngUtil.weighted_index(rng, ETH_TEXTURE[e])
	if tex == T_COILY and COILY_KEEP[e] < 1.0:
		var trng := RandomNumberGenerator.new()
		trng.seed = hash([seed_value, "crespo"])
		if trng.randf() >= COILY_KEEP[e]:
			tex = T_CURLY
	f["texture"] = tex
	# Genética de calvície e de cabelos brancos
	var bald_gene := clampf(float(ETH_BALD_GENE[e]) + rng.randf_range(-0.35, 0.45), 0.0, 1.0)
	var rec := clampf((age - 21.0) / 22.0 * bald_gene * 1.5, 0.0, 1.0)
	f["recession"] = rec
	var crown := clampf(maxf(0.0, age - 29.0) / 14.0 * maxf(0.0, bald_gene - 0.55) * 2.6, 0.0, 1.0)
	var gray_start := rng.randf_range(27.0, 45.0)
	var gray := clampf((age - gray_start) / 16.0, 0.0, 0.9)
	f["gray"] = gray
	# Penteado: o "de sempre" e o da fase (muda a cada ~4 anos)
	var sw := _style_weights(e, tex, age)
	# Os novos acabamentos entram depois da anatomia. Trocar o corte
	# antes desse ponto poderia consumir um sorteio de faixa ou tintura
	# e mudar por acidente o rosto de um atleta que já existia.
	var fresh_cut := -1
	if not look.has("hs") and not bool(look.get("fem", false)) and crown < 0.3 and rec < 0.64:
		fresh_cut = _newer_pick(hash([seed_value, "barbearia", int(age / 4)]), sw, HS_V24, -1)
	sw.resize(HS_V24)
	# Os penteados antigos são sorteados como antes (o rosto de quem já existe não muda); os
	# acrescentados depois entram num sorteio à parte, na proporção do peso que têm.
	var sw_old := sw.slice(0, HS_V1)
	var base_style := RngUtil.weighted_index(rng, sw_old)
	var phase_rng := RandomNumberGenerator.new()
	var phase_off := rng.randi_range(0, 3)
	phase_rng.seed = hash([seed_value, int(floor((age + phase_off) / 4.0))])
	var style := base_style
	if phase_rng.randf() < 0.45:
		style = RngUtil.weighted_index(phase_rng, sw_old)
	style = _newer_pick(hash([seed_value, "hs2", int(floor((age + phase_off) / 4.0))]), sw, HS_V1, style)
	if is_afro_style(style) and AFRO_STYLE_KEEP[e] < 1.0:
		var arng := RandomNumberGenerator.new()
		arng.seed = hash([seed_value, "afro", int(floor((age + phase_off) / 4.0))])
		if arng.randf() >= AFRO_STYLE_KEEP[e]:
			var sw_plain := sw.duplicate()
			for i in sw_plain.size():
				if is_afro_style(i):
					sw_plain[i] = 0.0
			var alt := RngUtil.weighted_index(arng, sw_plain)
			if alt >= 0:
				style = alt
	# Calvície avançada: raspa, passa a máquina ou assume a careca
	if (crown > 0.35 or rec > 0.7) and style in NEEDS_HAIR:
		var r := phase_rng.randf()
		style = H_BALD if r < 0.3 else (H_BUZZ if r < 0.65 else H_SHORT)
	# Entradas e coroa já visíveis depois dos 28: boa parte prefere máquina ou careca a esconder.
	# Sorteio à parte, para não mexer no resto do rosto.
	var thin := maxf(crown * 1.6, rec - 0.35)
	if age >= 28 and thin > 0.2 and style not in [H_BALD, H_BUZZ] and not look.has("hs"):
		var crng := RandomNumberGenerator.new()
		crng.seed = hash([seed_value, "calvo"])
		var r2 := crng.randf()
		if r2 < clampf(thin * 0.9, 0.0, 0.7):
			style = H_BALD if r2 < thin * 0.3 else H_BUZZ
	# MMA tem mais cabelo do que o "máquina e pronto" do futebol: parte de quem saiu com corte
	# curto comum troca por um penteado com volume, no mesmo sorteio da fase (sorteio à parte)
	if style in PLAIN_SHORT and rec < 0.45 and crown < 0.3 and age < 36 and not look.has("hs"):
		var volrng := RandomNumberGenerator.new()
		volrng.seed = hash([seed_value, "volume", int(floor((age + phase_off) / 4.0))])
		if volrng.randf() < 0.55: # 1.27: menos máquina e mais penteado (era 0,4)
			var sw_vol := sw.duplicate()
			for i in sw_vol.size():
				if i in PLAIN_SHORT or i == H_BALD or (is_afro_style(i) and AFRO_STYLE_KEEP[e] < 0.5):
					sw_vol[i] = 0.0
			var alt2 := RngUtil.weighted_index(volrng, sw_vol)
			if alt2 >= 0:
				style = alt2
	# 1.41.0: cabeça raspada por escolha, comum no UFC (careca na navalha ou máquina zero), mais entre
	# africanos, caribenhos, eslavos, balcânicos e caucasianos. Sorteio à parte.
	if style != H_BALD and age >= 23 and not look.has("hs"):
		var raspa := RandomNumberGenerator.new()
		raspa.seed = hash([seed_value, "raspa", int(floor((age + phase_off) / 4.0))])
		var pb := 0.07 + 0.04 * clampf((age - 27.0) / 8.0, 0.0, 1.0)
		if e in [E_AFR, E_NIL, E_SAH, E_HAE, E_MIX, E_SLV, E_BAL, E_CAU]:
			pb += 0.06
		elif e in [E_EAS, E_SEA]:
			pb -= 0.05
		if raspa.randf() < pb:
			style = H_BALD if raspa.randf() < 0.6 else 133
	if look.has("hs"):
		style = clampi(int(look["hs"]), 0, HAIR_STYLES.size() - 1)
		crown = minf(crown, 0.3)
	if hc_i == HC_PLATINUM and not look.has("hc") and style in [H_LONG, H_SURFER, H_LONG_CURLY, H_MIDPART, H_PONYTAIL, H_BUN]:
		hc_i = 5 if e in LIGHT_ETH else 1
		f["hair_i"] = hc_i
	if style in [H_BLEACHED, H_BLEACH_DESIGN] and not look.has("hc"):
		hc_i = HC_PLATINUM
		f["hair_i"] = hc_i
	if STYLE_DYE.has(style) and not look.has("hc"):
		hc_i = int(STYLE_DYE[style])
		f["hair_i"] = hc_i
	f["style"] = style
	f["crown"] = crown if style != H_BALD else 0.0
	f["balding"] = crown > 0.25 and style != H_BALD
	f["vol"] = rng.randf_range(0.0, 1.0)
	f["part_side"] = -1.0 if rng.randf() < 0.62 else 1.0
	f["hairline"] = rng.randf_range(-0.6, -0.5) - youth * 0.02
	f["widow"] = rng.randf() < 0.18
	f["lineup"] = tex == T_COILY and rng.randf() < 0.6
	var hair := HAIR_COLORS[hc_i if hc_i != HC_TIPS else 0]
	hair = hair.lerp(Color.from_hsv(rng.randf_range(0.02, 0.1), 0.5, hair.v), rng.randf_range(0.0, 0.12))
	# 1.53: tom contínuo entre as cores da paleta (cada pessoa com o seu castanho, o seu loiro), com
	# sorteio próprio para não mexer nos outros traços: mais claro ou mais escuro e mais dourado ou
	# mais acinzentado. A barba às vezes puxa ao ruivo ou ao loiro mais que o cabelo.
	var trng := RandomNumberGenerator.new()
	trng.seed = hash([seed_value, 1530])
	var tone_l := exp(trng.randfn(0.0, 0.12))
	var tone_w := trng.randfn(0.0, 0.07)
	var beard_warm := trng.randf()
	if not hc_i in DYED and hc_i != 10:
		hair = Color(clampf(hair.r * tone_l * (1.0 + tone_w), 0.0, 1.0), clampf(hair.g * tone_l * (1.0 + tone_w * 0.25), 0.0, 1.0),
			clampf(hair.b * tone_l * (1.0 - tone_w * 0.9), 0.0, 1.0))
	# O loiro acinzentado conserva reflexo de areia. A variação fria
	# podia anular o pigmento antes mesmo do início dos fios brancos.
	if hc_i == 9 and hair.s < 0.23:
		hair = Color.from_hsv(0.102, 0.23, hair.v)
	if not hc_i in DYED:
		hair = hair.lerp(Color("#C8C5C0"), gray * 0.72)
	if STYLE_DYE_COLOR.has(style) and not look.has("hc"):
		hair = Color(String(STYLE_DYE_COLOR[style]))
	f["hair"] = hair
	f["tips"] = hc_i == HC_TIPS
	f["hair_seed"] = rng.randi()
	# Riscos na sobrancelha, tatuagem no pescoço e luzes: sorteio próprio (não mexe no resto)
	var xrng := RandomNumberGenerator.new()
	xrng.seed = hash([seed_value, "estilo"])
	# O risco consome o mesmo sorteio que precede a tatuagem. Congelar
	# as duas decisões impede que ela mude de lado ou suma num aniversário.
	var ink_age := int(look.get("ink_age", age))
	var slit_p := 0.07 * (1.8 if ink_age < 25 else (1.0 if ink_age < 31 else 0.3))
	if e in [E_AFR, E_MIX, E_LAT, E_HAE, E_NIL, E_SAH, E_MEL]:
		slit_p *= 1.6
	elif e in [E_EAS, E_SEA, E_NOR, E_CAS, E_CEL]:
		slit_p *= 0.5
	var slit := 0
	if xrng.randf() < slit_p:
		slit = 1 + RngUtil.weighted_index(xrng, [0.55, 0.35, 0.1]) + 10 * (1 + RngUtil.weighted_index(xrng, [0.45, 0.35, 0.2]))
	if look.has("sl"):
		slit = int(look["sl"])
	f["brow_slit"] = slit
	# Tatuagem visível no pescoço/ombro: comum no futebol de hoje (menos no leste asiático e no mundo árabe)
	var tat_p := 0.13 * (1.4 if ink_age >= 21 and ink_age <= 33 else 0.55)
	if e in [E_LAT, E_MIX, E_AFR, E_HAE, E_EUR, E_NOR, E_MED, E_SLV, E_BAL, E_CEL, E_NIL, E_SAH]:
		tat_p *= 1.3
	elif e in [E_EAS, E_SEA, E_ARB, E_SAS, E_CAS]:
		tat_p *= 0.45
	var tattoo := 1 + RngUtil.weighted_index(xrng, [0.16, 0.12, 0.1, 0.08, 0.1, 0.09, 0.07, 0.07, 0.06, 0.05, 0.06, 0.04]) if xrng.randf() < tat_p else 0
	# 1.41.0: o "tt" do visual é a quantidade de tatuagem no corpo (0 a 3), não o desenho do pescoço;
	# quem tem manga fechada costuma subir a tinta pelo pescoço (sorteio à parte)
	if int(look.get("tt", 0)) >= 3 and tattoo == 0:
		var nrng := RandomNumberGenerator.new()
		nrng.seed = hash([seed_value, "pescoço fechado"])
		if nrng.randf() < 0.35:
			tattoo = 1 + nrng.randi_range(0, TATTOOS.size() - 2)
	# O conjunto "Sem" do editor inclui o pescoço.
	if look.has("tt") and int(look.tt) == 0:
		tattoo = 0
	f["tattoo"] = tattoo
	f["tattoo_side"] = -1.0 if xrng.randf() < 0.5 else 1.0
	f["tattoo_seed"] = xrng.randi()
	var hl_p := 0.05 * (1.5 if age < 27 else 0.6) * (1.4 if e in [E_MIX, E_LAT, E_AFR, E_NIL, E_SAH] else 1.0)
	f["highlights"] = xrng.randf() < hl_p and hc_i in [0, 1, 2, 3, 10, HC_HONEY] and style not in [H_BALD, H_BUZZ, H_CORNROWS, H_WAVES]
	if style == H_FROSTED or style == H_FROSTED_CURLS or style == 178 or style == 181 or style == 187:
		f["tips"] = true
	if style == 190:
		f["highlights"] = true

	# --- Barba ------------------------------------------------------------------
	# Genética × maturidade: começa a nascer entre 15 e 21 anos e engrossa por ~7 anos.
	var gene := clampf(float(ETH_BEARD_GENE[e]) + rng.randf_range(-0.3, 0.25), 0.05, 1.0)
	var onset := rng.randf_range(15.5, 21.0)
	var maturity := clampf((age - onset) / 7.0, 0.0, 1.0)
	var cap := gene * maturity
	f["beard_cap"] = cap
	var pref := rng.randf() # < 0.3 gosta de rosto limpo, > 0.75 gosta de barba
	var bw: Array[float] = []
	for i in BEARDS.size():
		var w: float = BEARD_POP[i] if cap >= BEARD_MIN_CAP[i] else 0.0
		if i == B_NONE:
			w *= 1.8 if pref < 0.3 else (0.4 if pref > 0.75 else 1.0)
			w += (1.0 - cap) * 4.0
		elif i in [B_FULL, B_LONG, B_SHORT, B_BOXED, B_HEAVY_STUBBLE, B_MEDIUM, B_FADED, B_DENSE_STUBBLE, B_GARIBALDI,
				B_LUMBERJACK, B_SQUARE, B_LINE_CUT, B_HOLLYWOOD, B_TRIMMED, B_POINTED, B_WEEK, B_VERDI, B_BANDHOLZ,
				B_SHORT_THICK_MU, B_THICK_LINED, B_LONG_ANCHOR, B_ROUNDED, B_SHORT_SHARP, B_LONG_BOX, B_SCRUFFY,
				B_LONG_FADE, B_MEDIUM_CUT, B_FORKED, B_LONG_HANDLEBAR, B_LOW_LINE, B_HIGH_LINE, B_WEEK_THICK_MU,
				81, 82, 83, 84, 85, 92, 93, 96, 97, 100, 101, 103]:
			w *= 2.0 if pref > 0.75 else (0.4 if pref < 0.3 else 1.0)
		if i == B_PATCHY:
			w *= 3.0 if cap < 0.6 else 0.3
		if i == B_WISPY or i == B_PEACH:
			w *= 3.0 if cap < 0.35 else 0.1
		if (e == E_EAS or e == E_SEA or e == E_CAS) and i in [B_FULL, B_LONG, B_MUTTON, B_VERDI, B_BANDHOLZ, B_WALRUS, B_SCRUFFY, B_FORKED, B_LONG_BOX]:
			w *= 0.3 if e != E_CAS else 0.5
		if i == B_CHIN_PUFF:
			w *= 2.0 if cap < 0.55 else 0.4
		if age >= 30 and i in [B_WALRUS, B_HANDLEBAR, B_VERDI, B_WALRUS_SHORT, B_HANDLEBAR_BEARD, B_FORKED]:
			w *= 1.6
		if e in [E_ARB, E_SAS, E_CAU, E_NAF] and i in [B_FULL, B_SHORT, B_BOXED, B_CURTAIN, B_MEDIUM, B_FADED, B_ROUNDED,
				B_SHORT_SHARP, B_MEDIUM_CUT]:
			w *= 1.8
		if age >= 33 and i in [B_FULL, B_SHORT, B_HEAVY_STUBBLE]:
			w *= 1.4
		w *= _beard_realism()[i]
		if i in CURLY_BEARDS:
			w *= 2.2 if tex >= T_CURLY else 0.08
		if (e == E_EAS or e == E_SEA) and i != B_NONE and i not in [B_WISPY, B_PEACH, B_STUBBLE]:
			w *= 0.4 # leste e sudeste asiático: barba rala e pouco comum no futebol
		elif e == E_CAS and i != B_NONE and i not in [B_WISPY, B_PEACH, B_STUBBLE]:
			w *= 0.65
		bw.append(w)
	var fresh_beard := -1
	if not look.has("bd") and not bool(look.get("fem", false)):
		fresh_beard = _newer_pick(hash([seed_value, "aparador", int(age / 4)]), bw, BD_V24, -1)
	bw.resize(BD_V24)
	var beard := RngUtil.weighted_index(phase_rng, bw.slice(0, BD_V1))
	if beard < 0:
		beard = B_NONE
	beard = _newer_pick(hash([seed_value, "bd2", int(floor((age + phase_off) / 4.0))]), bw, BD_V1, beard)
	# No MMA a barba é mais comum que no futebol: parte de quem saiu de rosto limpo ou barba por
	# fazer, e tem barba para isso, deixa crescer uma barba de verdade (sorteio à parte)
	if beard in BEARD_PLAIN and cap >= 0.45 and not (e == E_EAS or e == E_SEA): # 1.41.0: era 0,55
		var fullrng := RandomNumberGenerator.new()
		fullrng.seed = hash([seed_value, "barba", int(floor((age + phase_off) / 4.0))])
		if fullrng.randf() < 0.62: # 1.41.0: barba de verdade como no UFC (era 0,45)
			var bw_full: Array = bw.duplicate()
			for i in bw_full.size():
				if not i in BEARD_GROWN:
					bw_full[i] = 0.0
			var alt := RngUtil.weighted_index(fullrng, bw_full)
			if alt >= 0:
				beard = alt
	if look.has("bd"):
		beard = clampi(int(look["bd"]), 0, BEARDS.size() - 1)
	f["beard"] = beard
	# Barba rala de verdade quando a genética é fraca
	f["beard_patch"] = clampf(0.75 - cap, 0.0, 0.7) if not look.has("bd") else clampf(0.75 - cap, 0.0, 0.15)
	f["beard_seed"] = rng.randi()
	# Sombra da barba feita (quem tem barba forte e cabelo escuro)
	var dark_hair := 1.0 - clampf(HAIR_COLORS[hc_i if hc_i != HC_TIPS else 0].v * 1.6, 0.0, 0.8)
	f["shadow"] = cap * dark_hair * rng.randf_range(0.25, 0.7) if beard == B_NONE else cap * dark_hair * 0.35
	var natural := hc_i
	if hc_i in DYED:
		natural = 4 if e in LIGHT_ETH and xrng.randf() < 0.3 else 1
	elif hc_i == HC_TIPS:
		natural = 0
	var beard_col := HAIR_COLORS[natural].darkened(0.06)
	if hc_i == 6 or (hc_i >= 4 and rng.randf() < 0.3):
		beard_col = beard_col.lerp(HAIR_COLORS[6], 0.35) # barba puxando ao ruivo
	elif natural in [1, 2, 3] and beard_warm < 0.22 and e in LIGHT_ETH:
		# Castanho com a barba mais avermelhada (muito comum): só uma parte do tom
		beard_col = beard_col.lerp(HAIR_COLORS[6], 0.18 + 0.2 * beard_warm)
	if not hc_i in DYED and hc_i != 10:
		beard_col = Color(clampf(beard_col.r * sqrt(tone_l), 0.0, 1.0), clampf(beard_col.g * sqrt(tone_l), 0.0, 1.0), clampf(beard_col.b * sqrt(tone_l), 0.0, 1.0))
	if float(f["skin_i"]) >= 5.5 and HAIR_COLORS[natural].v > 0.38:
		# Pele escura com pelo natural claro (careca com cor de cabelo sorteada loira): a
		# sobrancelha e a barba loiras pareciam pintadas no rosto
		beard_col = HAIR_COLORS[1].lerp(HAIR_COLORS[natural], 0.15).darkened(0.06)
	f["beard_col"] = beard_col.lerp(Color("#D2CFCA"), clampf(gray * 1.15, 0.0, 0.92))
	# A sobrancelha embranquece bem depois da barba e do cabelo
	f["brow_nat"] = beard_col
	f["brow_col"] = beard_col.lerp(Color("#D2CFCA"), clampf(gray * 0.4 - 0.08, 0.0, 0.4))

	# --- Marcas do tempo e detalhes --------------------------------------------
	f["wrinkles"] = clampf((age - 29) / 14.0, 0.0, 1.0)
	f["aging"] = aging
	f["youth"] = youth
	f["freckles"] = (e == E_NOR or e == E_EUR) and sk < 1.8 and rng.randf() < (0.35 if hc_i == 6 else 0.18)
	if e == E_CEL or e == E_SLV:
		# Sardas: muito comuns na pele celta (e quase certas no ruivo); sorteio à parte
		var frng := RandomNumberGenerator.new()
		frng.seed = hash([seed_value, "sardas"])
		var fp := (0.65 if hc_i in [6, 8] else 0.38) if e == E_CEL else (0.3 if hc_i in [6, 8] else 0.1)
		f["freckles"] = sk < 2.0 and frng.randf() < fp
	f["mole"] = rng.randf() < 0.14
	f["mole_pos"] = Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, 0.7))
	f["scar"] = rng.randf() < 0.05
	f["scar_pos"] = Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.5, 0.3))
	# Cicatriz de lutador (`sc` = 1 ou -1, o lado): corte que atravessa a sobrancelha.
	if look.has("sc"):
		f["scar"] = true
		f["scar_brow"] = 1.0 if float(look["sc"]) >= 0.0 else -1.0
	f["earring"] = rng.randf() < 0.08
	f["headband"] = (style in [H_LONG, H_DREADS, H_CURLY, H_AFRO, H_SURFER, H_LONG_CURLY, H_BRAIDS, H_BIG_AFRO, H_LONG_FRINGE]) and rng.randf() < 0.2
	rng.randi_range(0, 2) # mantém a sequência do sorteio
	# Corpo: pescoço, ombros e gola vêm de um sorteio próprio
	var body_rng := RandomNumberGenerator.new()
	body_rng.seed = hash([seed_value, "corpo"])
	f["build"] = clampf(body_rng.randf_range(0.2, 0.9) + float(f["fat"]) * 0.15 - youth * 0.25, 0.0, 1.0)
	f["neck_w"] = body_rng.randf_range(0.6, 0.76) + float(f["build"]) * 0.06 - youth * 0.05
	f["collar"] = RngUtil.weighted_index(body_rng, [3.0, 4.0, 2.0, 1.0])
	f["texture_seed"] = rng.randi()
	var srng := RandomNumberGenerator.new()
	srng.seed = hash([seed_value, "formato"])
	_apply_shape(f, srng, look)
	_apply_beauty(f, beauty, brng)
	_apply_mass(f, seed_value, age, look)
	_apply_aging(f, seed_value, age)
	_apply_expression(f, seed_value, age, look)
	_anatomy_details(f, seed_value)
	_eth_traits(f)
	_individuality(f, seed_value)
	_pleasant(f)
	_proportion_floor(f)
	_regional(f, seed_value, look)
	f["fem"] = int(look.get("fem", 0)) == 1
	if f["fem"]:
		_apply_female(f, seed_value, age, look)
	# Categoria de peso em `wt` (0 a 1). `bw` já é o tipo de sobrancelha escolhido no editor.
	if look.has("wt"):
		_apply_weight(f, seed_value, clampf(float(look["wt"]), 0.0, 1.0))
	_apply_physique(f, look)
	if f["fem"]:
		_fem_finish(f)
	else:
		if fresh_cut >= HS_V24 and f.style != H_BALD and not STYLE_DYE.has(f.style):
			f.style = fresh_cut
			f.headband = false
		if fresh_beard >= BD_V24 and f.beard != B_NONE:
			f.beard = fresh_beard
	return f


## Os traços sorteados se acomodam nos mesmos planos ósseos. Usa somente
## medidas secundárias, sem alterar o DNA usado para distinguir os atletas.
## A ficha manual (incluindo o ajuste fino) continua tendo precedência.
static func _balance_features(f: Dictionary, look: Dictionary) -> void:
	if int(look.get("rosto", 0)) > 0:
		# No rosto da Oficina toda régua tem valor: ela se acomoda como a de quem nasceu no jogo.
		var chosen := {}
		for k: String in ["es", "bw", "ns", "mt", "ex", "deviation"]:
			if look.has(k):
				chosen[k] = look[k]
		look = chosen
	var fem := bool(f.get("fem", false))
	var mature := clampf(float(f.aging), 0.0, 1.0)
	var lateral := float(f.lid_bias) / 0.041
	if not look.has("an_asym"):
		f.asym = 0.42 * tanh(float(f.asym)) - 0.14 * lateral
	if not look.has("es"):
		# Mantém uma diferença pequena entre pálpebras sem somar uma
		# segunda queda no olho que já tem uma abertura menor.
		f.eye_uneven = float(f.get("eye_uneven", 0.0)) * (0.38 + 0.17 * mature)
		if not look.has("an_slant"):
			f.eye_tilt = lerpf(float(f.eye_tilt), 0.034 if fem else 0.014, 0.29)
		if fem and not look.has("an_lid"):
			f.lid = float(f.get("lid", 0.0)) * (0.82 + 0.18 * mature)
	if not look.has("bw"):
		# O arco acompanha a inclinação do olho, com a cabeça da
		# sobrancelha na crista supraorbital e a cauda descendo de leve.
		var arch := (0.074 if fem else 0.044) + 0.145 * float(f.eye_tilt)
		f.brow_arch = lerpf(float(f.brow_arch), arch, 0.39)
		f.brow_tilt = lerpf(float(f.brow_tilt), 0.52 * float(f.eye_tilt) - 0.009, 0.32)
		if not look.has("an_brow_gap"):
			f.brow_gap = lerpf(float(f.brow_gap), 0.168 if fem else 0.15, 0.33)
	if not look.has("ns") and not look.has("deviation"):
		# Um desvio do septo também acompanha o eixo da ponta. Evita
		# acumular o mesmo desvio pela forma, pela idade e pela simetria.
		var dx := float(f.get("nose_dx", 0.0)) + float(f.get("nose_dx_t", 0.0))
		f.nose_dx = 0.044 * tanh(dx / 0.067)
		f.nose_dx_t = 0.0
		f.nose_asym = float(f.get("nose_asym", 0.0)) * 0.56
	if not look.has("mt"):
		f.lip_asym = float(f.get("lip_asym", 0.0)) * 0.45
		f.lip_center_shift = float(f.get("lip_center_shift", 0.0)) * 0.43
		f.mouth_tilt = float(f.get("mouth_tilt", 0.0)) * 0.38
	# O meio sorriso é um movimento voluntário, separado do repouso.
	if not look.has("ex"):
		f.smirk = float(f.smirk) * 0.68


## O final do rosto, que depende do genoma visual: proporções individuais, morfologia e as pontas.
static func features_finish(f: Dictionary, seed_value: int, age: int, look: Dictionary) -> void:
	VisualIdentity.apply(f, seed_value, age, look)
	_morphology(f, seed_value, look)
	_variety(f, seed_value)
	_population_tails(f)
	_facial_planes(f, seed_value, age)
	_balance_features(f, look)
	# Ajuste fino da ficha (Mundo real, 1.78): {traço: fator}, para o rosto ficar parecido com o
	# de quem existe de verdade (queixo, maçãs, nariz, lábios, olhos).
	if look.has("gr"):
		# Grisalho da ficha: o cabelo e a barba saem da cor natural com esse tanto de branco.
		var g := clampf(float(look["gr"]), 0.0, 0.9)
		f["gray"] = g
		var hi := int(f.get("hair_i", 0))
		if hi not in DYED and hi != HC_TIPS:
			var base := HAIR_COLORS[1 if hi == 3 else hi]
			f["beard_col"] = base.darkened(0.06).lerp(Color("#D2CFCA"), clampf(g * 1.15, 0.0, 0.92))
			if f.get("hair") is Color:
				f["hair"] = base.lerp(Color("#C8C5C0"), g * 0.72)
		elif f.get("brow_nat") is Color:
			f["beard_col"] = (f["brow_nat"] as Color).lerp(Color("#D2CFCA"), clampf(g * 1.15, 0.0, 0.92))
	elif look.has("gris"):
		# Grisalho visto na foto (3.64), no lugar do sorteado. Depois dos 40 os fios brancos vêm com
		# a carreira. Quem pinta o cabelo fica com a barba da cor natural, sem o branco de platinado.
		var g2 := clampf(float(look["gris"]) + maxf(0.0, age - 40.0) * 0.045, 0.0, 0.9)
		f["gray"] = g2
		f["headband"] = false
		var hi2 := int(f.get("hair_i", 0))
		if f.get("brow_nat") is Color:
			f["beard_col"] = (f["brow_nat"] as Color).lerp(Color("#D2CFCA"), clampf(g2 * 1.15, 0.0, 0.92))
		if hi2 not in DYED and hi2 != HC_TIPS and f.get("hair") is Color:
			f["hair"] = HAIR_COLORS[hi2].lerp(Color("#C8C5C0"), g2 * 0.72)
	var fx: Variant = look.get("fx")
	if fx is Dictionary:
		for k: Variant in fx:
			if f.get(k) is float:
				f[k] = float(f[k]) * clampf(float(fx[k]), 0.5, 1.6)
	# 3.23: ajuste fino medido nas fotos (PhotoModel), por cima do ajuste da ficha.
	var fxf: Variant = look.get("fxf")
	if fxf is Dictionary:
		for k: Variant in fxf:
			if f.get(k) is float:
				f[k] = float(f[k]) * clampf(float(fxf[k]), 0.8, 1.25)
	_proportion_guard(f)
	# 3.27: comprimento do queixo medido direto na foto (FaceScan.fit_geo); o resto de `geo`
	# é aplicado no PortraitView.
	var geo: Variant = look.get("geo")
	if geo is Dictionary and geo.has("ch"):
		f["chin_len"] = clampf(float(f.get("chin_len", 0.0)) + clampf(float(geo.ch), -0.15, 0.2), -0.12, 0.3)
	var own_mouth := look.has("an_mouth") and int(look.get("rosto", 0)) == 0
	if not (own_mouth or look.has("mt") or (fx is Dictionary and fx.has("mouth_y"))):
		# A base do nariz e o vermelhão limitam o filtro em conjunto.
		# Comprimentos extremos eram comuns ao combinar um nariz curto
		# com mandíbula longa. Com a idade o lábio ainda pode descer.
		var nose := float(f.eye_y) + (float(f.nose_len) - float(f.eye_y)) * NOSE_SCALE
		var reach := (0.129 if bool(f.get("fem", false)) else 0.144) + 0.029 * clampf(float(f.aging), 0.0, 1.0)
		var excess := maxf(0.0, float(f.mouth_y) - nose - lip_heights(f).x - reach)
		f.mouth_y = float(f.mouth_y) - minf(0.032, excess * 0.51)
	VisualIdentity.details(f, look)
	for key: String in GROOMING:
		if look.has(key):
			f[key] = clampi(int(look[key]), 0, GROOMING[key].size() - 1)
	if int(f.get("hair_tint", 0)) > 0:
		f.highlights = false
	var recipe := beard_parts(f)
	var salt := float(recipe.get("salt", 0.0))
	if recipe.has("warm") and not look.has("stubble_tone"):
		f.beard_col = (f.beard_col as Color).lerp(Color("#954522"), float(recipe.warm))
	if salt > 0.0 and not look.has("stubble_tone"):
		f.beard_col = (f.beard_col as Color).lerp(Color("#B9B5AC"), 0.58 * salt)
	# Preservar no modelo 3D as medidas da foto ou da ficha manual.
	if look.has("tm") or look.has("molde") or fx is Dictionary or fxf is Dictionary or geo is Dictionary or look.has("m3d"):
		f["measured_face"] = true
	if look.has("tm") or look.has("molde"):
		# Quem foi medido na foto não ganha pinta nem monocelha de sorteio.
		f["mole"] = false
		f["unibrow"] = false
	# 3.82: cor do cabelo e da barba medidas na foto, sobre a cor da paleta para a qual foram medidas.
	var pm: Variant = look.get("pm")
	if pm is Array and (pm as Array).size() == 7 and int(pm[0]) == int(f.get("hair_i", -1)) and float(look.get("gr", 0.0)) <= 0.05:
		f["hair"] = toned(f["hair"], pm[1], pm[2], pm[3])
		f["beard_col"] = toned(f["beard_col"], pm[4], pm[5], pm[6])
	if look.has(Sculpt.FACE):
		Sculpt.draw(f, look[Sculpt.FACE])


## Cor com claridade, vermelho e amarelo deslocados em unidades de Lab, as mesmas das medidas nas fotos.
static func toned(c: Color, light: float, red: float, yellow: float = 0.0) -> Color:
	var k := c.srgb_to_linear()
	var f := func(v: float) -> float: return pow(v, 1.0 / 3.0) if v > 0.008856 else 7.787 * v + 0.137931
	var g := func(v: float) -> float: return v * v * v if v > 0.206893 else (v - 0.137931) / 7.787
	var x: float = f.call((0.4124 * k.r + 0.3576 * k.g + 0.1805 * k.b) / 0.9505)
	var y: float = f.call(0.2126 * k.r + 0.7152 * k.g + 0.0722 * k.b)
	var z: float = f.call((0.0193 * k.r + 0.1192 * k.g + 0.9505 * k.b) / 1.089)
	x += light / 116.0 + red / 500.0
	z += light / 116.0 - yellow / 200.0
	y += light / 116.0
	x = g.call(x) * 0.9505
	y = g.call(y)
	z = g.call(z) * 1.089
	var out := Color(3.2406 * x - 1.5372 * y - 0.4986 * z, -0.9689 * x + 1.8758 * y + 0.0415 * z, 0.0557 * x - 0.204 * y + 1.057 * z)
	return Color(out.clamp().linear_to_srgb(), c.a)


## As bases são compartilhadas por todo o elenco. Uma edição precisa de
## uma cópia local para que os retratos seguintes mantenham o desenho.
static func beard_parts(f: Dictionary) -> Dictionary:
	var id := clampi(int(f.get("beard", 0)), 0, BEARD_PARTS.size() - 1)
	var base: Dictionary = BEARD_PARTS[id]
	var edge := int(f.get("beard_edge", 0))
	var gray := int(f.get("beard_silver", 0))
	if id == 0 or (edge == 0 and gray == 0):
		return base
	var p := base.duplicate()
	if edge > 0:
		p.sh = [0.0, 0.13, 0.68, 0.95, 0.38][edge]
		p.fd = 0.94 if edge == 4 else 0.0
		if float(p.get("ch", 0.0)) > 0.0:
			p.bend = [0.0, 0.12, 0.98, -0.48, 0.3][edge]
			p.cl = 1.0 if edge == 3 else 0.0
	if gray > 0:
		p.wing = 0.93 if gray == 1 else 0.0
		p.chin_salt = 0.96 if gray == 2 else 0.0
		p.salt = 0.78 if gray == 3 else 0.0
	return p


## Medidas complementares ligadas aos pontos anatômicos da ficha. A semente é
## independente do sorteio do elenco. Ao envelhecer, a estrutura óssea se mantém
## e o tecido da bochecha desce sem mudar o alinhamento dos olhos.
static func _facial_planes(f: Dictionary, seed_value: int, age: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "planos_faciais"])
	f["cranial_seed"] = hash([seed_value, "cranio"])
	var fem := bool(f.get("fem", false))
	var mature := smoothstep(27.0, 57.0, float(age))
	var young := 1.0 - smoothstep(18.0, 28.0, float(age))
	var bone := clampf(float(f.cheekbone), 0.23, 1.4)
	var fat := clampf(0.55 * float(f.fat) + 0.63 * float(f.get("heavy", 0.0)) - 0.43 * float(f.get("thin", 0.0)), -0.35, 1.0)
	var shelf := clampf(rng.randfn(0.0, 0.51), -1.0, 1.0)
	f["malar_height"] = 0.179 - 0.023 * shelf - 0.017 * bone + (0.0 if fem else 0.014)
	f["malar_width"] = clampf(rng.randfn(1.0 + 0.054 * shelf, 0.055), 0.84, 1.18)
	f["cheek_pad"] = clampf(0.68 + 0.47 * fat + 0.13 * young - 0.2 * mature + (0.22 if fem else 0.0) + rng.randfn(0.0, 0.078), 0.35, 1.52)
	f["cheek_drop"] = 0.038 * mature + 0.015 * fat - 0.011 * young
	f["lip_pigment"] = clampf(rng.randfn(0.63 if fem else 0.48, 0.13) - 0.055 * mature, 0.24, 0.93)
	f["lip_bow_span"] = clampf(rng.randfn(0.135, 0.021), 0.078, 0.198)
	f["lip_seam"] = clampf(rng.randfn(0.83, 0.20), 0.38, 1.29)
	f["alar_slope"] = clampf(0.014 * float(f.get("nose_up", 0.0)) - 0.008 * float(f.get("nose_hook", 0.0)) + rng.randfn(0.0, 0.004), -0.011, 0.015)
	f["skin_gloss"] = clampf(rng.randfn(1.0 + 0.1 * young - 0.17 * mature, 0.158), 0.49, 1.36)
	f["skin_flush"] = clampf(rng.randfn(0.72, 0.18) + 0.1 * young, 0.31, 1.14)
	# Pequenas assimetrias de repouso. O eixo da mandíbula e a pressão
	# dos lábios são independentes do sorriso e não mudam de uma vista à outra.
	var bias := clampf(rng.randfn(0.0, 0.46), -1.0, 1.0)
	var side := clampf(rng.randfn(0.0, 0.47), -1.0, 1.0)
	f["jaw_shift"] = 0.013 * bias
	f["malar_tilt"] = 0.0078 * side
	f["lid_bias"] = 0.041 * side
	f["brow_lift"] = 0.012 * clampf(rng.randfn(side * 0.36, 0.46), -1.0, 1.0)
	f["lip_rest"] = clampf(rng.randfn(0.007 * bias, 0.003), -0.011, 0.011)
	f["lip_roll"] = clampf(rng.randfn(1.0, 0.125), 0.69, 1.31)
	f["chin_advance"] = clampf(rng.randfn(0.008 if not fem else -0.01, 0.034), -0.068, 0.078)
	f["nose_root"] = clampf(rng.randfn(-0.007 if fem else 0.008, 0.019), -0.038, 0.038)
	f["orbital_set"] = clampf(rng.randfn(0.002, 0.026), -0.051, 0.051)
	f["brow_rest"] = clampf(rng.randfn(0.0, 0.054), -0.105, 0.105)
	# A inserção do músculo pertence à pessoa, a contração à fotografia.
	# Este sorteio usa apenas a sequência local dos planos da face.
	var brace := clampf(0.57 * float(f.brow_in) + 0.64 * float(f.squint) - 0.34 * float(f.smile) - float(f.mouth_open), 0.0, 1.0)
	var jaw_width := clampf((float(f.jaw) - 0.8) * 5.1, -1.0, 1.0)
	f["jaw_clench"] = brace
	f["masseter"] = clampf(0.74 + 0.24 * jaw_width + 0.16 * bone - 0.16 * fat + rng.randfn(0.0, 0.14), 0.42, 1.42)
	f["malar_pull"] = clampf(rng.randfn(0.91 - mature * 0.08, 0.12), 0.62, 1.17)
	f["dimple"] = pow(rng.randf(), 2.7) * (1.0 - 0.23 * mature)
	f["gum_line"] = rng.randf_range(-0.045, 0.045)
	f["enamel"] = clampf(0.69 + rng.randf_range(-0.08, 0.08) - mature * 0.081, 0.47, 0.81)
	f["buccal"] = clampf(0.88 + 0.21 * young - 0.13 * mature + 0.41 * fat + rng.randfn(0.0, 0.118), 0.51, 1.47)
	f["chin_pad"] = clampf(0.87 + 1.2 * float(f.chin_advance) + 0.13 * jaw_width + rng.randfn(0.0, 0.14), 0.57, 1.42)
	# Sentido dos fios e pequenas diferenças entre têmporas permanecem
	# quando a pessoa troca de corte, de expressão ou envelhece.
	f["temple_bias"] = clampf(rng.randfn(0.0, 0.021), -0.047, 0.047)
	f["crown_flow"] = clampf(rng.randfn(0.0, 0.034), -0.071, 0.071)
	f["beard_flow"] = clampf(rng.randfn(0.0, 0.29), -0.54, 0.54)
	f["root_tint"] = rng.randf_range(0.08, 0.31)
	# A trama se mantém ao pentear ou raspar. Este gerador é exclusivo do
	# retrato e não interfere no sorteio do elenco ou na carreira.
	f["whorl_angle"] = rng.randf_range(-PI, PI)
	f["fiber_scale"] = clampf(rng.randfn(1.0, 0.155), 0.71, 1.32)
	f["beard_grain"] = rng.randf_range(0.68, 1.38)
	f["arch_relief"] = clampf(0.43 + 0.33 * shelf + rng.randfn(0.0, 0.19), 0.0, 1.0)
	f["jaw_plane"] = clampf(rng.randfn(0.0, 0.48) + 0.13 * bias, -1.0, 1.0)
	f["orbital_axis"] = clampf(rng.randfn(0.0, 0.54), -1.0, 1.0)
	# A arcada superior dá apoio ao nariz, à maçã e ao lábio. Uma arcada
	# larga pode coexistir com um queixo fino e vice-versa. A mesma base
	# óssea acompanha a pessoa quando muda de peso ou de expressão.
	var breadth := clampf(rng.randfn(0.0, 0.61), -1.0, 1.0)
	var depth := clampf(rng.randfn(0.0, 0.57), -1.0, 1.0)
	f["maxilla_span"] = 1.0 + 0.173 * breadth
	f["maxilla_depth"] = 0.051 + 0.032 * depth + 0.009 * breadth
	f["chin_span"] = clampf(rng.randfn(1.0 + breadth * 0.061, 0.132), 0.73, 1.31)
	f["malar_angle"] = clampf(rng.randfn(0.19 - 0.081 * breadth, 0.095), 0.033, 0.392)
	# Microtextura e oleosidade são independentes. A rugosidade aumenta
	# com a idade, mas não muda a cada visita ao editor.
	f["skin_roughness"] = clampf(rng.randfn(0.51 + 0.062 * mature, 0.054), 0.392, 0.655)
	f["skin_transmission"] = clampf(rng.randfn(0.82 + 0.13 * young - 0.08 * mature, 0.175), 0.47, 1.25)
	# O lábio perde um pouco de volume com a idade, sobretudo acima do arco.
	f.lip_u = float(f.lip_u) * (1.0 - mature * 0.096 + young * 0.034)
	f.lip_l = float(f.lip_l) * (1.0 - mature * 0.066 + young * 0.038)


## Medianas do comprimento do nariz e do filtro (base do nariz até a boca) em cada população,
## medidas com `tools/face_proportion_probe.gd` na 1.58 (homens, 400 rostos por etnia).
const ETH_NOSE_MED: Array[float] = [0.295, 0.295, 0.299, 0.299, 0.293, 0.297, 0.29, 0.289, 0.288, 0.297, 0.289,
	0.292, 0.289, 0.28, 0.315, 0.29, 0.318, 0.305, 0.28, 0.29, 0.285, 0.294]
const ETH_PHIL_MED: Array[float] = [0.268, 0.268, 0.262, 0.263, 0.268, 0.266, 0.271, 0.276, 0.274, 0.263, 0.275,
	0.274, 0.275, 0.284, 0.25, 0.273, 0.247, 0.257, 0.284, 0.274, 0.279, 0.269]


## Pontas das proporções (1.58). Os sorteios em cadeia (forma, beleza, massa, idade, etnia,
## individualidade, região, morfologia) somavam desvios e uns 10% dos rostos saíam com o nariz
## curtinho (no piso de 0,22, a cara de bebê que aparecia em parte dos asiáticos e latinos) ou
## com o filtro comprido ou curto demais. Gente de verdade varia uns 7% nisso. O meio continua
## igual; só os extremos são puxados de volta, de leve (tanh), para perto da mediana da população.
static func _population_tails(f: Dictionary) -> void:
	var e := clampi(int(f.get("eth", 0)), 0, ETH_COUNT - 1)
	var fem := bool(f.get("fem", false))
	var nm := ETH_NOSE_MED[e] * (0.97 if fem else 1.0)
	var pm := ETH_PHIL_MED[e]
	var nl := float(f["nose_len"])
	var ph := float(f["mouth_y"]) - nl
	var dn := nl / nm - 1.0
	var dp := ph / pm - 1.0
	nl = nm * (1.0 + 0.13 * tanh(dn / 0.13))
	ph = pm * (1.0 + 0.16 * tanh(dp / 0.16))
	f["nose_len"] = clampf(nl, 0.22, 0.4)
	f["mouth_y"] = clampf(float(f["nose_len"]) + maxf(ph, 0.17), 0.5, 0.68)
	# 1.60: rosto de adulto. A soma de olho miúdo, queixo curto e sobrancelha alta dava cara de
	# criança num lutador de 24 anos; cada extremo é puxado de leve, sem mudar quem está no meio.
	var ew := float(f.get("eye_w", 0.25))
	if ew < 0.24:
		var ew2 := 0.24 - (0.24 - ew) * 0.4
		f["eye_h"] = float(f.get("eye_h", 0.1)) * ew2 / maxf(0.05, ew)
		f["eye_w"] = ew2
	var cl := float(f.get("chin_len", 0.0))
	if cl < -0.035:
		f["chin_len"] = -0.035 + (cl + 0.035) * 0.35
	var bg := float(f.get("brow_gap", 0.19))
	if bg > 0.215:
		f["brow_gap"] = 0.215 + (bg - 0.215) * 0.35
	var ey := float(f.get("eye_y", 0.0))
	if ey > 0.03 and not fem:
		f["eye_y"] = 0.03 + (ey - 0.03) * 0.5


## Traços de origem pela cultura do lutador (`look.cu`), por cima da etnia (1.28.1). A etnia
## "Cáucaso" junta turcos, georgianos, iranianos, daguestaneses e chechenos; quem é do Daguestão e
## da Chechênia tem uma cara própria: cabelo e barba bem escuros, sobrancelha grossa e reta, nariz
## alto e marcado, olho escuro na grande maioria. No leste asiático o cabelo é preto quase sempre,
## a sobrancelha é reta, a pálpebra é lisa na maioria, o nariz é baixo e as maçãs largas.
## Sorteio à parte: o resto do rosto não muda. O que veio do editor (`hc`, `ey`) é respeitado.
const CAUCASUS_CU := ["dag", "chech", "cauc", "az"]
const EAST_ASIA_CU := ["jp", "kr", "cn", "mn"]

static func _regional(f: Dictionary, seed_value: int, look: Dictionary) -> void:
	var cus := String(look.get("cu", "")).split("+")
	var cauc := false
	var asia := false
	for c: String in cus:
		cauc = cauc or c in CAUCASUS_CU
		asia = asia or c in EAST_ASIA_CU
	if look.has("rosto_regiao"):
		# Rosto da Oficina: os traços são de onde a cabeça veio, não da terra do atleta.
		cauc = int(look.rosto_regiao) == 1
		asia = int(look.rosto_regiao) == 2
	if not cauc and not asia:
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "regiao"])
	var fem := int(look.get("fem", 0)) == 1
	var hc: int = f["hair_i"]
	var style: int = f["style"]
	var gray: float = f.get("gray", 0.0)
	var free_hair := not look.has("hc") and not hc in DYED and hc != HC_TIPS and not STYLE_DYE_COLOR.has(style) and not STYLE_DYE.has(style)
	if free_hair:
		var nh: int = RngUtil.weighted_index(r, [6.0, 1.6, 0.15, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.6] if cauc else [6.0, 0.9, 0.15, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2.5])
		if asia and not fem and int(f["age"]) < 30 and r.randf() < 0.08:
			nh = 3 # castanho de tinta, comum entre os jovens no Japão e na Coreia
		f["hair_i"] = nh
		var hair := HAIR_COLORS[nh].lerp(Color.from_hsv(r.randf_range(0.02, 0.08), 0.45, HAIR_COLORS[nh].v), r.randf_range(0.0, 0.1))
		if nh != 10:
			# 1.53: o mesmo tom contínuo do sorteio geral (cada um com o seu preto, o seu castanho)
			var vr := RandomNumberGenerator.new()
			vr.seed = hash([seed_value, 1530])
			var tl := exp(vr.randfn(0.0, 0.12))
			hair = Color(clampf(hair.r * tl, 0.0, 1.0), clampf(hair.g * tl, 0.0, 1.0), clampf(hair.b * tl, 0.0, 1.0))
		f["hair"] = hair.lerp(Color("#C8C5C0"), gray * 0.72)
		var nat := 1 if nh == 3 else nh
		var bc := HAIR_COLORS[nat].darkened(0.06)
		if cauc and r.randf() < 0.07:
			bc = bc.lerp(HAIR_COLORS[6], 0.3) # barba puxando ao ruivo, que aparece por lá
		f["beard_col"] = bc.lerp(Color("#D2CFCA"), clampf(gray * 1.15, 0.0, 0.92))
		f["brow_nat"] = bc
		f["brow_col"] = bc.lerp(Color("#D2CFCA"), clampf(gray * 0.4 - 0.08, 0.0, 0.4))
		f["shadow"] = maxf(float(f["shadow"]), float(f["beard_cap"]) * 0.3) if cauc else float(f["shadow"])
	if not look.has("ey"):
		var light := r.randf() < (0.12 if cauc else 0.0)
		var ei: int = [3, 5, 8, 11][r.randi_range(0, 3)] if light else RngUtil.weighted_index(r, [4.0, 2.0, 0.2, 0, 0, 0, 2.5 if asia else 0.8, 0.0, 0.4])
		var ec := EYE_COLORS[ei]
		f["eye_i"] = ei
		f["eye"] = Color.from_hsv(ec.h, clampf(ec.s * r.randf_range(0.9, 1.1), 0.0, 1.0), clampf(ec.v * r.randf_range(0.9, 1.08), 0.0, 1.0))
		if not light:
			f["eye_ring"] = 0.0
	if cauc:
		# Sobrancelha cheia, baixa e reta; nariz alto e comprido (muitos aquilinos); osso da testa forte
		f["brow_t"] = float(f["brow_t"]) * r.randf_range(1.15, 1.35) * (0.8 if fem else 1.0)
		f["brow_dens"] = maxf(float(f["brow_dens"]), r.randf_range(0.85, 1.0))
		f["brow_bold"] = r.randf_range(0.6, 1.0) * (0.5 if fem else 1.0)
		f["brow_arch"] = float(f["brow_arch"]) * 0.6
		f["brow_gap"] = float(f["brow_gap"]) * 0.88
		f["bridge"] = clampf(float(f["bridge"]) * r.randf_range(1.08, 1.25), 0.2, 1.4)
		f["aquiline"] = bool(f["aquiline"]) or r.randf() < 0.4
		f["nose_len"] = float(f["nose_len"]) * r.randf_range(1.03, 1.1)
		f["ridge"] = float(f["ridge"]) * 1.12
		f["deep"] = float(f["deep"]) * 1.1
	else:
		f["brow_arch"] = float(f["brow_arch"]) * 0.4
		f["brow_bold"] = r.randf_range(0.2, 0.6) * (0.5 if fem else 1.0)
		f["brow_tilt"] = float(f["brow_tilt"]) * 0.6 + 0.008
		if not bool(f["monolid"]) and r.randf() < 0.4:
			f["monolid"] = true
		if r.randf() < 0.65:
			f["epicanthic"] = maxf(float(f.get("epicanthic", 0.0)), r.randf_range(0.45, 0.85))
		f["bridge"] = clampf(float(f["bridge"]) * 0.85, 0.2, 1.4)
		f["cheekbone"] = float(f["cheekbone"]) * 1.06
		f["aquiline"] = false


## Proporção média largura/altura do rosto por origem (1.27): rostos largos e de maçã alta no
## leste e centro da Ásia, Andes e Pacífico; longos e estreitos no Chifre e no Nilo, Sahel e
## Mediterrâneo. As tabelas antigas puxavam quase todo mundo para o mesmo oval estreito.
const ETH_FACE_RATIO: Array[float] = [0.765, 0.775, 0.775, 0.765, 0.8, 0.83, 0.79, 0.79, 0.83, 0.765, 0.785,
	0.85, 0.82, 0.8, 0.77, 0.775, 0.775, 0.765, 0.84, 0.74, 0.8, 0.755]


## Morfologia do rosto (1.27, sorteio próprio): o formato sai de uma distribuição larga em
## torno da média da origem, mais largo e de mandíbula mais forte na categoria pesada, com
## mandíbula de quina (`jaw_box`) nos homens e um em cada cinco com traços bem marcados.
## Edita só formato, mandíbula, queixo, maçãs e pescoço; olhos, boca e cabelo ficam como eram.
static func _morphology(f: Dictionary, seed_value: int, look: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "morfologia-127"])
	var fem: bool = bool(f.get("fem", false))
	var e: int = int(f["eth"])
	var wt := clampf(float(look.get("wt", 0.45)), 0.0, 1.0)
	var fat := float(f.get("fat", 0.2))
	var marked := 1.65 if r.randf() < 0.2 else 1.0
	var g := func(sd: float) -> float: return clampf(r.randfn(0.0, 1.0), -2.2, 2.2) * sd * marked
	# Largura do rosto
	var fh := float(f["fh"])
	var ratio := float(f["fw"]) / fh
	var target: float = ETH_FACE_RATIO[e] + (0.022 if fem else 0.05) * wt + 0.06 * fat - (0.012 if fem else 0.0) + g.call(0.048)
	ratio = clampf(lerpf(ratio, target, 0.75), 0.66 if not fem else 0.68, 0.98 if not fem else 0.92)
	f["fw"] = fh * ratio
	# Mandíbula: largura, altura do ângulo e quina
	var jaw_t: float = (0.74 if fem else 0.84 + 0.06 * wt) + g.call(0.055 if fem else 0.065)
	f["jaw"] = clampf(lerpf(float(f["jaw"]), jaw_t, 0.6), 0.6, 0.9 if fem else 1.0)
	f["jaw_v"] = clampf(float(f["jaw_v"]) + g.call(0.035), 0.44, 0.66 if fem else 0.72)
	var box: float = clampf((0.12 if fem else 0.42 + 0.2 * wt) + g.call(0.08 if fem else 0.2), 0.0, 0.3 if fem else 1.0)
	f["jaw_box"] = box
	f["chin_width"] = clampf(float(f.get("chin_width", 1.0)) + g.call(0.07) + (0.0 if fem else 0.08 * box), 0.74 if fem else 0.8, 1.12 if fem else 1.3)
	f["chin_len"] = clampf(float(f.get("chin_len", 0.0)) + g.call(0.025), -0.1, 0.14)
	if not fem:
		f["chin_sq"] = clampf(float(f["chin_sq"]) + 0.6 * box - 0.2, 1.1, 2.6)
	else:
		# Queixo de mulher arredondado (o "V" fino lia como rosto de desenho)
		f["chin_sq"] = clampf(lerpf(float(f["chin_sq"]), 1.5, 0.6) + g.call(0.12), 1.2, 1.85)
		f["jaw_v"] = clampf(float(f["jaw_v"]), 0.56, 0.66)
		f["jaw"] = maxf(float(f["jaw"]), 0.7)
	f["cheek_w"] = clampf(float(f["cheek_w"]) + g.call(0.03), 0.86, 1.16)
	f["cheekbone"] = clampf(float(f["cheekbone"]) * (1.0 + g.call(0.18)), 0.0, 1.5)
	f["forehead"] = clampf(float(f["forehead"]) + g.call(0.025), 0.84, 1.02)
	f["temple_width"] = clampf(float(f.get("temple_width", 1.0)) + g.call(0.03), 0.86, 1.12)
	# Pescoço de lutador: grosso nos pesados, mais fino nos leves e nas mulheres
	var neck_t: float = (0.6 + 0.07 * wt) if fem else (0.72 + 0.17 * wt)
	f["neck_w"] = clampf(lerpf(float(f["neck_w"]), neck_t + g.call(0.03), 0.65), 0.52 if fem else 0.62, 0.68 if fem else 1.0)
	# 1.28.1: traços com tamanho próprio (antes todo mundo tinha olho, nariz e boca quase do mesmo
	# tamanho e o que mudava era o cabelo) e cabeça de tamanho próprio no quadro. Sorteios depois
	# dos de cima: o que já existia nesta função não muda.
	f["nose_len"] = clampf(float(f["nose_len"]) * (1.0 + g.call(0.07)), 0.22, 0.4)
	f["nose_w"] = float(f["nose_w"]) * clampf(1.0 + g.call(0.09), 0.8, 1.25)
	f["mouth_w"] = float(f["mouth_w"]) * clampf(1.0 + g.call(0.07), 0.84, 1.18)
	f["eye_w"] = float(f["eye_w"]) * clampf(1.0 + g.call(0.05), 0.9, 1.12)
	f["eye_dx"] = clampf(float(f["eye_dx"]) + g.call(0.018), 0.38, 0.5)
	f["brow_gap"] = clampf(float(f["brow_gap"]) + g.call(0.018), 0.14, 0.26)
	f["mouth_y"] = clampf(float(f["mouth_y"]) + g.call(0.014), 0.53, 0.64)
	f["lip_u"] = float(f["lip_u"]) * clampf(1.0 + g.call(0.12), 0.75, 1.3)
	f["lip_l"] = float(f["lip_l"]) * clampf(1.0 + g.call(0.12), 0.75, 1.3)
	f["ear"] = float(f["ear"]) * clampf(1.0 + g.call(0.06), 0.88, 1.14)
	# Cabeça em relação aos ombros: pesado tem cabeça menor no quadro (ombro e pescoço maiores)
	# (variação pequena: com ±7% saíam cabeçudos e cabeças miúdas lado a lado)
	f["head_k"] = clampf(1.0 - 0.025 * wt + g.call(0.015), 0.96, 1.03)
	if fem:
		# Delas: rosto um pouco mais estreito, olho mais aberto e cabeça menor no quadro (o rosto
		# largo de olho miúdo é o que dava o ar de "cabeçuda")
		f["fw"] = float(f["fw"]) * 0.965
		f["eye_h"] = float(f["eye_h"]) * 1.08
		f["head_k"] = float(f["head_k"]) * 0.985
		# Pescoço de atleta (o fino de antes fazia a cabeça parecer grande demais em cima dele)
		f["neck_w"] = clampf(float(f["neck_w"]) + 0.06, 0.6, 0.7)
		# Sobrancelha cheia da cor do cabelo (a fina e acinzentada parecia desenhada), queixo um
		# pouco mais longo e menos bochecha: o rosto de boneca redondo é o que mais lia como "cabeçuda"
		f["brow_bold"] = minf(float(f.get("brow_bold", 0.0)), 0.15)
		f["brow_t"] = clampf(float(f["brow_t"]) * r.randf_range(1.0, 1.15), 0.048, 0.13)
		f["chin_len"] = clampf(float(f.get("chin_len", 0.0)) + r.randf_range(0.01, 0.035), -0.1, 0.14)
		f["cheek_w"] = float(f["cheek_w"]) * 0.97
		f["fat"] = float(f["fat"]) * 0.8
	f["fw"] = maxf(float(f["fw"]), float(f["fh"]) * 0.662)
	f["nose_len"] = minf(float(f["nose_len"]), float(f["mouth_y"]) - 0.16)
	f["eye_w"] = minf(float(f["eye_w"]), float(f["eye_dx"]) - 0.02)


## Formato do rosto, num sorteio próprio (o resto da pessoa não muda): oval, comprido, redondo,
## quadrado, coração, diamante ou retangular de queixo forte. Sem isto todo mundo saía no mesmo
## oval e a variedade ficava só nos traços.
static func _face_shape(f: Dictionary, seed_value: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "formato"])
	var shape := RngUtil.weighted_index(r, [24, 14, 11, 16, 10, 11, 14])
	var k := r.randf_range(0.6, 1.0)
	f["face_shape"] = shape
	match shape:
		1: # comprido
			f["fh"] = float(f["fh"]) * (1.0 + 0.055 * k)
			f["fw"] = float(f["fw"]) * (1.0 - 0.04 * k)
			f["jaw_v"] = minf(0.7, float(f["jaw_v"]) + 0.04 * k)
			f["chin_len"] = float(f.get("chin_len", 0.0)) + 0.03 * k
		2: # redondo
			f["fh"] = float(f["fh"]) * (1.0 - 0.04 * k)
			f["fw"] = float(f["fw"]) * (1.0 + 0.035 * k)
			f["cheek_w"] = float(f["cheek_w"]) * (1.0 + 0.025 * k)
			f["jaw"] = minf(0.92, float(f["jaw"]) + 0.05 * k)
			f["chin_sq"] = maxf(1.25, float(f["chin_sq"]) - 0.3 * k)
		3: # quadrado
			f["jaw"] = clampf(float(f["jaw"]) + 0.1 * k, 0.84, 0.95)
			f["jaw_v"] = clampf(float(f["jaw_v"]) + 0.08 * k, 0.56, 0.7)
			f["chin_sq"] = float(f["chin_sq"]) + 0.5 * k
			f["chin_width"] = 1.0 + 0.14 * k
		4: # coração
			f["forehead"] = minf(1.0, float(f["forehead"]) + 0.04 * k)
			f["jaw"] = maxf(0.62, float(f["jaw"]) - 0.09 * k)
			f["chin_sq"] = maxf(1.2, float(f["chin_sq"]) - 0.35 * k)
			f["chin_width"] = 1.0 - 0.12 * k
		5: # diamante
			f["cheek_w"] = float(f["cheek_w"]) * (1.0 + 0.035 * k)
			f["cheekbone"] = float(f["cheekbone"]) * (1.0 + 0.3 * k)
			f["forehead"] = maxf(0.86, float(f["forehead"]) - 0.05 * k)
			f["jaw"] = maxf(0.64, float(f["jaw"]) - 0.06 * k)
			f["temple_width"] = 1.0 - 0.06 * k
		6: # retangular, queixo forte
			f["fh"] = float(f["fh"]) * (1.0 + 0.03 * k)
			f["jaw"] = clampf(float(f["jaw"]) + 0.06 * k, 0.8, 0.92)
			f["chin_len"] = float(f.get("chin_len", 0.0)) + 0.045 * k
			f["chin_width"] = 1.0 + 0.1 * k
			f["chin_sq"] = float(f["chin_sq"]) + 0.3 * k


## Fecho das lutadoras, depois da categoria e do físico: o pescoço nunca chega perto da largura da
## mandíbula, o rosto não passa de uma proporção oval, a bochecha não incha e o olho não some no
## rosto. Sem isto, a pena de 66 kg (o `wt` mais alto delas) saía com cara e pescoço de peso-pesado.
static func _fem_finish(f: Dictionary) -> void:
	var trap := float(f.get("trap", 0.0))
	var beauty := float(f.get("beauty", 0.6))
	f["fat"] = minf(float(f["fat"]), 0.22 + 0.5 * maxf(0.0, float(f.get("body_fat", 0.15)) - 0.24))
	f["neck_w"] = clampf(float(f["neck_w"]), 0.5, 0.585 + 0.035 * trap)
	f["fw"] = clampf(float(f["fw"]), float(f["fh"]) * 0.64, float(f["fh"]) * 0.94)
	f["jaw"] = clampf(float(f["jaw"]), 0.58, 0.98)
	f["eye_w"] = clampf(float(f["eye_w"]), 0.19, 0.31)
	f["eye_h"] = clampf(float(f["eye_h"]), 0.065, 0.16)
	f["build"] = clampf(float(f.get("build", 0.4)), 0.08, 0.85)


## Físico do lutador (FighterGenerator.physique): músculo, gordura, trapézio e tatuagens do tronco.
static func _apply_physique(f: Dictionary, look: Dictionary) -> void:
	var fem: bool = bool(f.get("fem", false))
	if look.has("ms"):
		f["muscle"] = clampf(float(look["ms"]) * (0.8 if fem else 1.0), 0.0, 1.0)
	if look.has("bf"):
		var bf := float(look["bf"])
		if fem:
			bf = 0.1 + (bf - 0.1) * 0.7 # nelas a gordura vira curva antes de virar barriga
		f["body_fat"] = bf
		f["fat"] = clampf(float(f["fat"]) + maxf(0.0, bf - 0.25) * 0.5, 0.0, 0.8)
	var tr := float(look.get("tr", 0.0))
	f["trap"] = tr * (0.4 if fem else 1.0)
	if tr > 0.0:
		f["build"] = clampf(float(f.get("build", 0.5)) + 0.12 * tr * (0.35 if fem else 1.0), 0.0, 1.0)
		f["neck_w"] = float(f["neck_w"]) + 0.07 * tr * (0.3 if fem else 1.0)
	f["body_tat"] = tattoo_amount(look, int(f.get("tattoo_seed", 0)), int(f.get("eth", 0)), int(f.get("age", 27)))


## Chance a mais de tatuagem para quem saiu sem nenhuma (1.41.0): no UFC a maioria tem pelo menos
## uma. Sorteio à parte; quem pratica o islã (Cáucaso, Ásia Central, mundo árabe) quase não tatua.
const TAT_EXTRA: Array[float] = [0.3, 0.3, 0.25, 0.04, 0.35, 0.25, 0.35, 0.22, 0.1, 0.06, 0.25, 0.6, 0.15, 0.25, 0.2, 0.32, 0.05, 0.05, 0.04, 0.12, 0.45, 0.06]
const NO_INK_CU := ["dag", "chech", "cauc", "az", "afg", "persian", "tj", "maghreb", "uz", "kz"]


static func tattoo_amount(look: Dictionary, seed_value: int, eth: int, age: int) -> int:
	if look.has("tt"):
		return clampi(int(look["tt"]), 0, 3)
	for c: String in String(look.get("cu", "")).split("+"):
		if c in NO_INK_CU:
			return 0
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "mais tinta"])
	var p := TAT_EXTRA[clampi(eth, 0, TAT_EXTRA.size() - 1)]
	if int(look.get("fem", 0)) == 1:
		p *= 0.7
	if age < 22:
		p *= 0.6
	if r.randf() >= p:
		return 0
	return 1 + int(r.randf() < 0.4) + int(r.randf() < 0.18)


## Lutadora: o mesmo sorteio de pele, olhos e etnia, com o rosto de mulher. Mandíbula e queixo
## mais finos, arco superciliar e órbitas suaves, nariz menor, lábios mais cheios, sobrancelhas finas
## e arqueadas, cílios marcados, pele mais lisa, sem barba nem entradas, pescoço e ombros mais
## estreitos e o cabelo preso como se luta (rabo, tranças, coque), salvo escolha no editor.
const FEM_STYLE_W := [
	# liso e ondulado (1.27: mais cabelo curto, undercut, franja e coque com laterais raspadas,
	# como se vê nas lutadoras de verdade)
	{8: 4.0, 142: 4.0, 76: 4.0, 210: 3.0, 98: 2.5, 232: 2.5, 22: 4.0, 201: 3.0, 99: 1.6, 51: 1.5, 80: 1.5, 9: 1.2, 13: 1.0, 59: 1.2, 199: 0.8, 61: 1.0, 223: 1.0, 66: 0.6,
		26: 1.0, 16: 0.8, 44: 1.0, 70: 0.7, 225: 0.9, 83: 0.8, 107: 0.8, 1: 0.5, 240: 1.0, 241: 0.5, 244: 0.5, 270: 1.4, 273: 1.8, 274: 1.5, 278: 1.8, 280: 1.4, 305: 1.1, 307: 1.4, 309: 1.2, 310: 1.7, 301: 0.6,
		312: 0.2, 313: 0.34, 314: 0.27, 318: 0.62, 320: 0.17, 321: 0.48, 323: 0.35, 324: 0.39, 325: 0.87, 326: 2.8,
		327: 1.48, 328: 0.31, 329: 1.22, 330: 2.5, 331: 2.07, 332: 0.44, 333: 1.15, 335: 2.8, 336: 1.97, 337: 0.18,
		338: 2.12, 339: 0.87, 340: 1.37, 342: 0.83, 343: 0.73,
		344: 0.07, 345: 0.21, 346: 0.31, 348: 0.11, 349: 0.15, 353: 0.26, 354: 2.12, 355: 1.82,
		356: 2.43, 357: 0.31, 358: 0.91, 360: 1.69, 361: 0.72, 362: 1.54, 364: 1.86, 365: 0.82,
		366: 0.11, 367: 0.41,
		368: 0.06, 369: 0.11, 370: 0.16, 373: 0.23, 374: 0.17, 375: 0.21, 376: 0.22, 377: 0.5,
		378: 0.21, 379: 0.12, 380: 0.47, 387: 0.27, 391: 0.23, 392: 1.84, 393: 1.65, 394: 1.27,
		395: 0.91, 396: 0.3, 397: 0.95, 398: 0.71, 399: 1.21, 400: 1.71, 401: 0.87, 402: 0.23,
		403: 0.12, 404: 0.26, 405: 1.61, 406: 0.05, 407: 1.32, 408: 1.36, 409: 0.02, 410: 0.72,
		412: 1.17, 413: 0.96, 414: 0.1, 415: 0.61,
		416: 0.01, 417: 0.01, 418: 0.02, 420: 0.22, 421: 0.16, 422: 0.22, 423: 0.25, 424: 0.08,
		425: 0.14, 429: 0.33, 431: 0.19, 432: 1.49, 433: 1.06, 434: 0.48, 435: 1.02, 436: 1.27,
		437: 0.59, 438: 0.34, 439: 0.55, 440: 1.37, 441: 1.02, 442: 0.25, 443: 1.02, 444: 0.98,
		445: 0.062, 446: 0.73, 447: 0.041,
		# cortes 2026/27 (tools/cortes/gera.py)
		455: 1.35, 456: 1.89, 457: 0.65, 547: 1.22, 548: 0.94, 549: 1.22, 550: 0.94, 552: 1.22, 553: 0.81, 554: 1.62, 555: 0.94,
		556: 1.08, 557: 1.22, 558: 0.94, 559: 0.54, 560: 0.81, 562: 0.65, 563: 0.16, 564: 0.5, 566: 0.49, 567: 0.49, 568: 0.2,
		569: 1.05, 570: 0.49, 571: 0.41, 572: 0.73, 574: 0.28, 577: 3.4, 578: 1.89, 579: 1.89, 580: 2.27, 581: 1.7, 582: 1.32,
		583: 1.22, 584: 2.45, 585: 2.14, 586: 1.84, 587: 1.84, 588: 1.22, 589: 1.53, 590: 0.92, 600: 0.19, 602: 0.47, 604: 1.89},
	{76: 5.0, 210: 4.0, 8: 3.0, 142: 3.0, 98: 2.0, 232: 1.5, 22: 4.0, 201: 3.0, 99: 1.3, 51: 1.5, 80: 1.5, 9: 1.2, 13: 1.0, 59: 1.2, 199: 0.8, 61: 1.0, 223: 1.5, 66: 0.6,
		225: 1.0, 83: 1.0, 107: 0.8, 44: 0.8, 26: 0.6, 240: 1.0, 241: 0.5, 244: 0.5, 270: 1.4, 273: 1.6, 274: 2.6, 275: 1.7, 265: 0.7, 303: 0.72, 305: 1.4, 307: 1.3, 309: 1.4, 310: 2.6,
		312: 0.21, 313: 0.31, 314: 0.34, 315: 0.16, 318: 0.74, 319: 0.09, 320: 0.38, 321: 0.54, 323: 0.68, 324: 0.62,
		325: 1.2, 326: 2.55, 327: 1.91, 328: 0.86, 329: 1.39, 330: 1.78, 331: 1.68, 332: 1.21, 333: 1.2, 334: 0.16,
		335: 1.32, 336: 2.62, 337: 0.78, 338: 1.09, 339: 1.84, 340: 1.82, 341: 0.42, 342: 0.97, 343: 0.89,
		344: 0.06, 345: 0.39, 346: 0.23, 348: 0.13, 349: 0.24, 350: 0.04, 351: 0.37, 353: 0.45,
		354: 2.28, 355: 1.69, 356: 2.74, 357: 0.52, 358: 1.32, 359: 0.21, 360: 1.82, 361: 0.95,
		362: 1.87, 363: 0.11, 364: 1.35, 365: 1.7, 366: 0.55, 367: 0.58,
		368: 0.08, 369: 0.13, 370: 0.19, 371: 0.05, 372: 0.03, 373: 0.26, 374: 0.22, 375: 0.22,
		376: 0.18, 377: 0.66, 378: 0.3, 379: 0.11, 380: 0.58, 381: 0.021, 382: 0.04, 383: 0.02,
		384: 0.18, 385: 0.23, 386: 0.17, 387: 0.35, 388: 0.017, 389: 0.026, 390: 0.02, 391: 0.62,
		392: 2.27, 393: 1.98, 394: 1.76, 395: 1.48, 396: 0.68, 397: 1.27, 398: 1.21, 399: 1.27,
		400: 1.42, 401: 1.37, 402: 0.67, 403: 0.49, 404: 0.71, 405: 1.31, 406: 0.71, 407: 1.73,
		408: 1.17, 409: 0.56, 410: 1.12, 411: 0.48, 412: 0.84, 413: 1.28, 414: 0.39, 415: 0.56,
		416: 0.03, 417: 0.08, 418: 0.04, 419: 0.01, 420: 0.15, 421: 0.16, 422: 0.31, 423: 0.13,
		424: 0.09, 425: 0.22, 426: 0.055, 427: 0.01, 428: 0.011, 429: 0.45, 430: 0.02, 431: 0.39,
		432: 1.71, 433: 1.23, 434: 0.84, 435: 1.23, 436: 1.61, 437: 0.95, 438: 0.65, 439: 0.69,
		440: 1.23, 441: 1.31, 442: 0.52, 443: 0.91, 444: 1.21, 445: 0.74, 446: 0.92, 447: 0.37,
		# cortes 2026/27 (tools/cortes/gera.py)
		455: 0.81, 456: 1.89, 457: 0.81, 547: 1.08, 548: 1.08, 549: 0.54, 550: 1.22, 551: 0.27, 552: 0.27, 553: 0.68, 554: 0.94,
		555: 1.49, 556: 1.08, 557: 0.94, 558: 0.81, 559: 0.54, 560: 0.68, 562: 0.86, 563: 0.16, 564: 1.09, 565: 0.4, 566: 0.73,
		567: 0.04, 568: 0.04, 569: 0.24, 570: 0.41, 571: 0.65, 572: 0.57, 573: 0.59, 574: 0.24, 577: 3.02, 578: 1.89, 579: 2.27,
		580: 2.27, 581: 1.51, 582: 1.32, 583: 1.22, 584: 2.14, 585: 2.45, 586: 2.45, 587: 1.53, 588: 1.07, 589: 2.75, 590: 0.92,
		591: 0.19, 592: 0.19, 593: 0.19, 594: 0.19, 595: 0.19, 596: 0.12, 597: 0.04, 600: 0.38, 602: 0.94, 603: 0.38, 604: 1.89},
	# cacheado
	{32: 5.0, 108: 4.0, 64: 2.5, 151: 2.5, 137: 2.5, 76: 1.5, 22: 3.0, 9: 1.5, 80: 1.5, 13: 1.5, 96: 1.2, 59: 1.5, 72: 1.2, 223: 1.0, 29: 1.5, 200: 0.8, 236: 1.3, 237: 0.8,
		212: 1.5, 57: 1.0, 5: 1.0, 240: 0.8, 241: 0.4, 244: 0.4, 270: 1.6, 272: 1.4, 273: 1.2, 275: 2.4, 279: 2.0, 303: 1.4, 304: 1.4, 305: 1.8, 308: 1.4, 311: 1.7,
		312: 0.18, 314: 0.32, 315: 0.39, 316: 0.23, 317: 0.04, 318: 0.19, 319: 0.43, 320: 0.32, 321: 0.12, 322: 0.25,
		323: 0.19, 324: 1.36, 325: 1.51, 326: 2.4, 327: 1.61, 328: 1.97, 329: 1.82, 330: 0.49, 331: 0.96, 332: 2.18,
		333: 1.18, 334: 1.62, 335: 0.21, 336: 1.08, 337: 2.57, 338: 0.24, 339: 0.94, 340: 0.34, 341: 1.77, 342: 0.34,
		343: 1.35,
		345: 0.15, 346: 0.16, 347: 0.61, 349: 0.1, 350: 0.21, 351: 0.57, 352: 0.36, 353: 1.01,
		354: 1.78, 355: 0.91, 356: 1.89, 357: 1.61, 358: 1.47, 359: 1.22, 360: 1.98, 361: 2.15,
		362: 0.83, 363: 1.08, 364: 0.48, 365: 0.73, 366: 1.63, 367: 0.13,
		368: 0.08, 369: 0.21, 370: 0.3, 371: 0.12, 372: 0.15, 373: 0.16, 374: 0.14, 375: 0.12,
		376: 0.07, 377: 0.27, 378: 0.17, 379: 0.03, 380: 0.21, 381: 0.45, 382: 0.37, 383: 0.47,
		384: 0.84, 385: 1.02, 386: 0.37, 387: 0.17, 388: 0.28, 389: 0.37, 390: 0.46, 391: 0.97,
		392: 1.93, 393: 1.67, 394: 1.6, 395: 0.83, 396: 1.59, 397: 1.71, 398: 1.73, 399: 1.52,
		400: 0.78, 401: 1.51, 402: 1.57, 403: 1.19, 404: 1.16, 405: 0.71, 406: 1.68, 407: 0.87,
		408: 0.33, 409: 1.49, 410: 0.43, 411: 1.42, 412: 0.29, 413: 0.61, 414: 0.86, 415: 0.24,
		416: 0.08, 417: 0.05, 418: 0.11, 419: 0.2, 421: 0.07, 422: 0.1, 423: 0.02, 424: 0.015,
		425: 0.019, 426: 0.51, 427: 0.21, 428: 0.3, 429: 0.22, 430: 0.37, 431: 0.72, 432: 1.44,
		433: 1.15, 434: 1.31, 435: 1.49, 436: 1.04, 437: 1.35, 438: 1.29, 439: 0.92, 440: 0.43,
		441: 0.69, 442: 1.25, 443: 0.18, 444: 0.31, 445: 1.29, 446: 0.38, 447: 1.03,
		# cortes 2026/27 (tools/cortes/gera.py)
		454: 0.59, 455: 0.07, 456: 1.89, 457: 0.16, 543: 0.1, 545: 0.1, 547: 0.07, 548: 0.07, 550: 0.07, 551: 1.49, 553: 0.14,
		554: 0.07, 555: 0.14, 556: 0.14, 557: 0.07, 558: 0.4, 559: 0.07, 560: 0.14, 561: 0.27, 562: 0.14, 563: 0.2, 564: 0.2,
		565: 1.09, 566: 0.08, 573: 1.09, 574: 0.08, 575: 0.25, 576: 0.5, 577: 1.51, 578: 1.89, 579: 2.27, 580: 1.51, 581: 0.19,
		582: 0.76, 583: 0.31, 584: 0.61, 585: 0.31, 586: 0.92, 587: 0.61, 588: 0.46, 589: 0.61, 590: 0.61, 591: 1.13, 592: 0.95,
		593: 0.95, 594: 0.76, 595: 1.13, 596: 0.59, 597: 0.3, 598: 0.38, 599: 0.57, 600: 1.32, 601: 0.59, 602: 1.17, 603: 1.51,
		604: 1.13},
	# crespo
	{29: 4.0, 94: 3.0, 6: 2.5, 138: 2.5, 72: 2.5, 32: 2.0, 137: 2.0, 13: 2.5, 96: 2.0, 74: 1.0, 112: 1.5, 30: 1.2, 197: 1.2, 9: 1.2, 71: 1.5, 23: 0.8, 236: 1.5, 239: 1.2,
		37: 0.8, 7: 1.0, 95: 1.2, 67: 1.0, 240: 0.8, 242: 0.6, 244: 0.4, 271: 2.0, 272: 1.6, 273: 1.0, 276: 1.8, 277: 1.7, 302: 1.4, 303: 1.4, 304: 2.1, 306: 1.8, 308: 1.9, 311: 2.4,
		312: 0.31, 315: 0.28, 316: 0.41, 317: 0.37, 319: 0.58, 322: 0.83, 324: 1.73, 325: 1.66, 326: 2.11, 327: 1.15,
		328: 2.1, 329: 1.87, 330: 0.26, 331: 0.77, 332: 1.3, 333: 1.53, 334: 2.15, 335: 0.13, 336: 0.2, 337: 1.89,
		341: 1.29, 342: 0.07, 343: 1.58,
		347: 0.93, 350: 0.27, 351: 0.51, 352: 0.63, 353: 1.18, 354: 1.25, 355: 0.31, 356: 1.56,
		357: 2.01, 358: 1.89, 359: 1.86, 360: 1.57, 361: 1.63, 362: 0.13, 363: 1.61, 364: 0.09,
		365: 0.19, 366: 0.96, 367: 0.06,
		368: 0.13, 369: 0.17, 370: 0.31, 371: 0.34, 372: 0.29, 377: 0.05, 381: 0.84, 382: 0.53,
		383: 0.79, 384: 0.42, 385: 0.51, 386: 0.29, 387: 0.01, 388: 0.19, 389: 0.57, 390: 0.87,
		391: 1.27, 392: 1.62, 393: 1.49, 394: 1.15, 395: 0.35, 396: 1.77, 397: 1.37, 398: 1.54,
		399: 1.49, 400: 0.41, 401: 1.37, 402: 1.35, 403: 1.48, 404: 1.09, 405: 0.27, 406: 1.34,
		407: 0.36, 408: 0.14, 409: 1.18, 410: 0.12, 411: 1.22, 412: 0.13, 413: 0.16, 414: 0.72,
		415: 0.09,
		416: 0.17, 417: 0.16, 418: 0.13, 419: 0.25, 426: 0.26, 427: 0.56, 428: 0.72, 429: 0.028,
		430: 0.66, 431: 0.94, 432: 1.67, 433: 1.34, 434: 1.42, 435: 1.34, 436: 0.87, 437: 1.22,
		438: 1.34, 439: 1.19, 440: 0.15, 441: 0.21, 442: 1.31, 443: 0.04, 444: 0.02, 445: 1.14,
		446: 0.012, 447: 0.83,
		# cortes 2026/27 (tools/cortes/gera.py)
		454: 2.57, 456: 1.89, 543: 0.99, 545: 0.99, 551: 0.54, 558: 0.14, 561: 1.62, 563: 0.47, 565: 0.2, 573: 0.2, 575: 1.01,
		576: 1.01, 577: 0.76, 578: 1.51, 579: 2.65, 580: 1.51, 582: 0.76, 583: 0.31, 584: 0.61, 587: 1.22, 588: 0.31, 590: 0.92,
		591: 3.4, 592: 3.4, 593: 3.78, 594: 2.65, 595: 3.4, 596: 1.64, 597: 1.19, 598: 1.51, 599: 1.89, 600: 3.78, 601: 1.64,
		602: 0.7, 603: 2.27, 604: 0.76},
]
## Batom: 0 é a cor natural do lábio.
const LIP_NAMES: Array[String] = ["Natural", "Rosado", "Nude", "Coral", "Pink", "Vermelho", "Cereja", "Vinho", "Ameixa"]
const LIP_COLORS: Array[Color] = [Color("#B4575C"), Color("#C96A78"), Color("#B9796A"), Color("#DA6A55"), Color("#DB4F86"), Color("#C4202E"), Color("#A3142F"), Color("#7C1A33"), Color("#6E2148")]
## Maquiagem: do rosto lavado à produção de noite de luta (delineado, sombra e cílios).
const MAKEUP_NAMES: Array[String] = ["Sem maquiagem", "Natural", "Marcada", "Noite de gala"]
## Sombra dos olhos: 0 acompanha o tom da pele.
const SHADOW_NAMES: Array[String] = ["Neutra", "Marrom", "Esfumado preto", "Bronze", "Ameixa", "Rosa", "Azul", "Verde"]
const SHADOW_COLORS: Array[Color] = [Color("#6B4A3C"), Color("#5A3A2A"), Color("#1E1A1C"), Color("#9A6A3A"), Color("#5E2F4E"), Color("#B5607A"), Color("#2F4E8A"), Color("#2F6A52")]


static func _apply_female(f: Dictionary, seed_value: int, age: int, look: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "mulher"])
	f["fw"] = float(f["fw"]) * r.randf_range(0.92, 0.96)
	f["fh"] = float(f["fh"]) * r.randf_range(0.95, 0.98)
	# Oval: a mandíbula afina pouco até a boca e fecha num queixo delicado (estreita demais na
	# altura da boca, o rosto vira um triângulo de bochecha funda)
	f["jaw"] = clampf(float(f["jaw"]) * r.randf_range(0.95, 1.0), 0.64, 0.94)
	f["jaw_v"] = clampf(float(f["jaw_v"]) + 0.05, 0.52, 0.64)
	f["chin_sq"] = lerpf(float(f["chin_sq"]), r.randf_range(0.9, 1.3), 0.7)
	f["chin_width"] = float(f.get("chin_width", 1.0)) * r.randf_range(0.82, 0.92)
	f["chin_cleft"] = bool(f["chin_cleft"]) and r.randf() < 0.3
	f["cheekbone"] = float(f["cheekbone"]) * r.randf_range(1.05, 1.2)
	f["ridge"] = float(f["ridge"]) * r.randf_range(0.35, 0.55)
	f["deep"] = float(f["deep"]) * r.randf_range(0.72, 0.85)
	f["forehead"] = minf(float(f["forehead"]) * 1.02, 1.0)
	for k: String in ["nose_w", "bridge_w"]:
		f[k] = float(f[k]) * r.randf_range(0.8, 0.88)
	f["nose_len"] = float(f["nose_len"]) * r.randf_range(0.9, 0.95)
	f["bridge"] = float(f["bridge"]) * r.randf_range(0.82, 0.95)
	f["nose_tip"] = float(f["nose_tip"]) * r.randf_range(0.88, 0.96)
	f["aquiline"] = bool(f["aquiline"]) and r.randf() < 0.35
	for k: String in ["nose_bulb", "nose_bump", "nose_hook"]:
		if f.has(k):
			f[k] = float(f[k]) * 0.755
	f["lip_u"] = float(f["lip_u"]) * r.randf_range(1.22, 1.42)
	f["lip_l"] = float(f["lip_l"]) * r.randf_range(1.12, 1.28)
	f["mouth_w"] = float(f["mouth_w"]) * r.randf_range(0.9, 0.97)
	f["bow"] = clampf(maxf(float(f["bow"]), r.randf_range(0.6, 0.9)), 0.0, 0.95)
	f["eye_w"] = float(f["eye_w"]) * r.randf_range(1.08, 1.15)
	# Olho amendoado: mais largo que alto (redondo demais vira olho de boneca)
	f["eye_h"] = clampf(float(f["eye_h"]) * r.randf_range(1.1, 1.2), float(f["eye_w"]) * 0.27, float(f["eye_w"]) * 0.55)
	f["lashes"] = r.randf_range(1.25, 1.6)
	f["brow_t"] = clampf(float(f["brow_t"]) * r.randf_range(0.95, 1.4), 0.048, 0.125)
	f["brow_arch"] = clampf(float(f["brow_arch"]) + r.randf_range(0.0, 0.025), 0.01, 0.15)
	f["brow_gap"] = float(f["brow_gap"]) * 0.9
	f["brow_dens"] = clampf(float(f["brow_dens"]) * 0.9 + 0.1, 0.5, 1.0)
	f["unibrow"] = false
	if int(f["brow_slit"]) != 0 and r.randf() < 0.7 and not look.has("sl"):
		f["brow_slit"] = 0
	# Mulher não tem barba, nem com "bd" no visual (save antigo ou editado)
	f["beard"] = B_NONE
	f["beard_cap"] = 0.0
	f["beard_patch"] = 0.0
	f["shadow"] = 0.0
	f["recession"] = 0.0
	f["crown"] = 0.0
	f["balding"] = false
	f["neck_w"] = float(f["neck_w"]) * r.randf_range(0.8, 0.86)
	f["build"] = float(f["build"]) * 0.55
	f["fat"] = float(f["fat"]) * 0.85
	for k: String in ["heavy", "jowl"]:
		if f.has(k):
			f[k] = float(f[k]) * 0.78
	f["wrinkles"] = float(f["wrinkles"]) * 0.9
	f["aging"] = float(f["aging"]) * 0.9
	f["skin_clear"] = clampf(float(f.get("skin_clear", 0.0)) + 0.2, 0.0, 1.0)
	f["blemish"] = float(f.get("blemish", 0.0)) * 0.5
	f["rosy"] = float(f["rosy"]) * 1.1
	f["ear"] = float(f["ear"]) * 0.92
	f["ear_out"] = float(f["ear_out"]) * 0.45
	f["earring"] = false
	f["headband"] = false
	# Cabelo branco aparece menos (tintura) e quase ninguém luta de cabelo platinado em tranças
	if int(f["hair_i"]) == HC_PLATINUM and not look.has("hc"):
		f["hair_i"] = 5 if int(f["eth"]) <= E_EUR else 1
		f["hair"] = HAIR_COLORS[int(f["hair_i"])]
	if float(f["gray"]) > 0.0 and not look.has("hc"):
		var natural: Color = HAIR_COLORS[int(f["hair_i"]) if int(f["hair_i"]) != HC_TIPS else 0]
		# (1.28.5: quase todas pintam; o grisalho uniforme virava um cabelo cinza de peruca)
		f["hair"] = (f["hair"] as Color).lerp(natural, 0.65)
		f["gray"] = float(f["gray"]) * 0.4
	# Sobrancelha feita e pintada: não fica grisalha
	f["brow_col"] = f.get("brow_nat", f["beard_col"])
	if not look.has("hs"):
		var tex := clampi(int(f["texture"]), 0, FEM_STYLE_W.size() - 1)
		var table: Dictionary = FEM_STYLE_W[tex]
		var hr := RandomNumberGenerator.new()
		hr.seed = hash([seed_value, "penteado_mulher", int(floor(age / 5.0))])
		# Os cortes de 2026/27 entram num sorteio à parte, na proporção do peso: o resto do elenco não troca de cabelo.
		var old := {}
		var fresh := {}
		var share := Vector2.ZERO
		for id: int in table:
			(old if id < HS_V27 else fresh)[id] = table[id]
			share += Vector2(float(table[id]), float(table[id]) if id >= HS_V27 else 0.0)
		var st: int = int(RngUtil.weighted_key(hr, old))
		hr.seed = hash([seed_value, "salao_mulher", int(floor(age / 5.0))])
		if hr.randf() * share.x < share.y:
			st = int(RngUtil.weighted_key(hr, fresh))
		f["style"] = st
		f["crown"] = 0.0
	f["fw"] = clampf(float(f["fw"]), float(f["fh"]) * 0.68, float(f["fh"]) * 0.91)
	_apply_glam(f, seed_value, age, look)


## Pedido do dono (23/11): mulheres bonitas. Olhar aberto e levemente puxado, cílios, sobrancelha
## desenhada, boca cheia e com cor, pele lisa com blush, e as curvas do corpo (busto, cintura e
## quadril). Tudo sorteado por pessoa e trocável pelo editor de visual:
## `mk` maquiagem (0 a 3), `lp` batom, `sd` sombra, `bu` busto, `ws` cintura, `hp` quadril (0 a 1).
static func _apply_glam(f: Dictionary, seed_value: int, age: int, look: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "glam"])
	# Apresentação esportiva: conservar expressão, idade e assimetria sorteadas.
	# Os sorteios continuam isolados da carreira; maquiagem escolhida no editor prevalece.
	f["eye_tilt"] = float(f["eye_tilt"]) + r.randf_range(-0.003, 0.006)
	f["iris_scale"] = float(f.get("iris_scale", 1.0)) * r.randf_range(0.98, 1.04)
	f["brow_clean"] = r.randf_range(0.15,0.75)
	f["jaw_soft"] = r.randf_range(0.35, 0.75)
	f["soft_light"] = 0.18
	# Maquiagem: a maioria se produz para a foto; depois dos 40 pesa menos
	var mk := int(RngUtil.weighted_index(r, [4.0, 4.0, 1.2, 0.2]))
	var lip_i := int(RngUtil.weighted_index(r, [3.0, 2.5, 2.0, 1.2, 1.0, 1.6, 1.0, 0.9, 0.6]))
	var shadow_i := int(RngUtil.weighted_index(r, [3.0, 3.0, 2.0, 1.5, 1.0, 0.8, 0.4, 0.3]))
	if mk <= 1 and lip_i > 4:
		lip_i = lip_i - 4
	if mk == 0:
		lip_i = 0
	if look.has("mk"):
		mk = clampi(int(look["mk"]), 0, MAKEUP_NAMES.size() - 1)
	if look.has("lp"):
		lip_i = clampi(int(look["lp"]), 0, LIP_COLORS.size() - 1)
	if look.has("sd"):
		shadow_i = clampi(int(look["sd"]), 0, SHADOW_COLORS.size() - 1)
	f["makeup"] = mk
	f["lip_i"] = lip_i
	f["shadow_i"] = shadow_i
	f["lip_tint"] = LIP_COLORS[lip_i]
	f["lip_tint_k"] = [0.0, 0.5, 0.68, 0.82][mk] if lip_i > 0 else [0.22, 0.36, 0.5, 0.55][mk]
	if look.has("lp") and lip_i > 0:
		f["lip_tint_k"] = maxf(float(f["lip_tint_k"]), 0.6)
	f["lip_gloss"] = [0.04, 0.25, 0.7, 1.0][mk]
	f["liner"] = [0.0, 0.25, 0.72, 1.0][mk]
	f["wing"] = [0.0, 0.15, 0.55, 1.0][mk]
	f["shadow_k"] = [0.0, 0.22, 0.5, 0.85][mk]
	f["shadow_col"] = SHADOW_COLORS[shadow_i]
	f["blush"] = [0.0, 0.12, 0.45, 0.7][mk]
	f["lash_heavy"] = maxf(float(f.get("lash_heavy", 0.0)), [0.25, 0.55, 0.85, 1.0][mk])
	f["lashes"] = float(f["lashes"]) * [0.95, 1.1, 1.3, 1.5][mk]
	f["brow_fill"] = [0.0, 0.3, 0.6, 0.85][mk]
	# Corpo: busto, cintura (0 fina) e quadril, cada uma com o seu
	var body := RandomNumberGenerator.new()
	body.seed = hash([seed_value, "curvas"])
	var bust := clampf(body.randfn(0.5, 0.2), 0.12, 0.95)
	var waist := clampf(body.randfn(0.48, 0.24), 0.0, 0.8)
	var hips := clampf(body.randfn(0.5, 0.24), 0.15, 1.0)
	# 1.60 (pedido do dono: "corpos de mulheres mais bonitos, algumas apenas"): como na vida real,
	# uma parte das lutadoras (perto de uma em seis) tem o corpo que chama a atenção: cintura fina,
	# quadril e busto marcados, tudo de atleta. Sorteio próprio, não mexe em mais ninguém; quem já
	# é a mais bonita de rosto tem mais chance.
	var sc := RandomNumberGenerator.new()
	sc.seed = hash([seed_value, "escultural"])
	var sculpt := sc.randf() < (0.34 if float(f.get("beauty", 0.6)) >= 0.86 else 0.13)
	if sculpt:
		waist = sc.randf_range(0.02, 0.2)
		hips = sc.randf_range(0.62, 0.88)
		bust = sc.randf_range(0.58, 0.86)
	f["sculpt"] = 1.0 if sculpt else 0.0
	if look.has("bu"):
		bust = clampf(float(look["bu"]), 0.0, 1.0)
	if look.has("ws"):
		waist = clampf(float(look["ws"]), 0.0, 1.0)
	if look.has("hp"):
		hips = clampf(float(look["hp"]), 0.0, 1.0)
	f["bust"] = bust
	f["waist"] = waist
	f["hips"] = hips


## Físico pela categoria de peso (`wt`: 0 o mais leve, 1 o pesado): ombros, trapézio e pescoço
## crescem com a categoria; nos pesados aparece mais gordura no rosto e no corpo.
static func _apply_weight(f: Dictionary, seed_value: int, bw: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "categoria"])
	var fem: bool = bool(f.get("fem", false))
	if fem:
		bw *= 0.55 # 52 a 66 kg: da mosca à pena dos homens, não do mosca ao pesado
	var base := lerpf(0.15, 0.95, bw) + r.randf_range(-0.12, 0.12)
	f["build"] = clampf(base * (0.7 if fem else 1.0), 0.0, 1.0)
	f["neck_w"] = float(f["neck_w"]) + (0.02 + 0.1 * bw) * (0.5 if fem else 1.0)
	# Corpo seco nas categorias leves (corte de peso), mais macio nos pesados
	var soft := r.randf_range(0.0, 0.25) + (r.randf_range(0.0, 0.5) if bw > 0.8 and r.randf() < 0.45 else 0.0)
	f["body_fat"] = clampf(lerpf(0.08, 0.3, bw) + soft * bw, 0.0, 1.0)
	f["fat"] = clampf(float(f["fat"]) * lerpf(0.7, 1.15, bw) + soft * bw * 0.35, 0.0, 0.8)
	# Músculo aparente (trapézio, deltoide, peitoral)
	f["muscle"] = clampf(r.randf_range(0.55, 1.0) * (0.85 if fem else 1.0), 0.0, 1.0)
## Proporções agradáveis para todo mundo (pedido do dono em 08/10: "mais bonitinhos, alguns não
## parecem humanos"). Puxa cada rosto para a média bonita sem apagar quem ele é: olhos um pouco
## maiores, terço de baixo do rosto mais curto, mandíbula afinando para o queixo, nariz e boca
## proporcionais, sobrancelha mais leve, orelhas e pescoço menores. Escalas, não sorteios: a
## pessoa continua a mesma, só mais bem desenhada.
static func _pleasant(f: Dictionary) -> void:
	f["eye_w"] = float(f["eye_w"]) * 1.05
	f["eye_h"] = float(f["eye_h"]) * 1.08
	f["eye_y"] = float(f["eye_y"]) + 0.01 # olhos perto da metade da cabeça
	f["fh"] = float(f["fh"]) * 0.975
	f["mouth_y"] = float(f["mouth_y"]) - 0.015
	f["chin_len"] = float(f.get("chin_len", 0.0)) - 0.015
	f["jaw"] = float(f["jaw"]) * 0.96
	f["chin_sq"] = maxf(1.05, float(f["chin_sq"]) * 0.92)
	f["nose_w"] = float(f["nose_w"]) * 0.93
	f["nose_len"] = float(f["nose_len"]) * 0.97
	f["lip_l"] = float(f["lip_l"]) * 1.05
	f["brow_t"] = float(f["brow_t"]) * 0.86
	f["brow_tilt"] = float(f["brow_tilt"]) * 0.7
	f["ear"] = float(f["ear"]) * 0.92
	f["ear_out"] = float(f["ear_out"]) * 0.5
	f["neck_w"] = float(f["neck_w"]) * 0.94


## Traços médios das etnias 13+ que as tabelas antigas não tinham (neutros nas antigas).
static func _eth_traits(f: Dictionary) -> void:
	var e: int = f["eth"]
	if e < E_SLV:
		return
	f["fh"] = float(f["fh"]) * ETH_FACE_H[e]
	f["brow_t"] = float(f["brow_t"]) * ETH_BROW_T[e]
	f["nose_len"] = float(f["nose_len"]) * ETH_NOSE_LEN[e]
	f["jaw"] = float(f["jaw"]) + ETH_JAW[e]
	f["eye_tilt"] = float(f["eye_tilt"]) + ETH_EYE_TILT[e]


## Cada pessoa diferente das outras. Num rosto de verdade os traços variam juntos, em poucos
## eixos (é o que mostram os estudos de antropometria facial): robusto ↔ delicado (mandíbula,
## arco da sobrancelha, nariz, lábios), longo ↔ curto (altura do rosto, nariz, testa, queixo),
## meio do rosto largo ↔ estreito (olhos afastados, nariz e boca largos) e cheio ↔ seco (bochechas,
## lábios, maçãs). Cada um ganha uma posição em cada eixo e, por cima, um pouco de variação solta
## em cada traço. Uma parte tem o rosto "comum", outra tem traços bem marcados; a beleza puxa para
## a média sem zerar. Sorteio próprio (os outros traços não mudam) e limites que o desenho aguenta.
static func _individuality(f: Dictionary, seed_value: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "individuo"])
	# Cada um diferente, mas dentro do que um rosto bonito ou comum tem (pedido do dono em 08/10:
	# os traços marcados demais viravam caricatura).
	var d := r.randf_range(0.3, 0.62)
	var roll := r.randf()
	if roll < 0.12:
		d = r.randf_range(0.65, 0.9) # traços marcados
	elif roll < 0.32:
		d = r.randf_range(0.15, 0.3) # rosto comum
	d *= lerpf(1.0, 0.6, smoothstep(0.55, 1.0, float(f["beauty"])))
	f["distinct"] = d
	var rb := clampf(r.randfn(0.0, 1.0), -1.8, 1.8) * d # robusto
	var lg := clampf(r.randfn(0.0, 1.0), -1.8, 1.8) * d # longo
	var wd := clampf(r.randfn(0.0, 1.0), -1.8, 1.8) * d # meio do rosto largo
	var fl := clampf(r.randfn(0.0, 1.0), -1.8, 1.8) * d # cheio
	# Robusto ↔ delicado
	f["jaw"] = float(f["jaw"]) + 0.05 * rb
	f["jaw_v"] = float(f["jaw_v"]) + 0.02 * rb
	f["chin_sq"] = maxf(1.05, float(f["chin_sq"]) + 0.45 * rb)
	f["ridge"] = float(f["ridge"]) * (1.0 + 0.22 * rb)
	f["deep"] = float(f["deep"]) * (1.0 + 0.12 * rb)
	f["nose_w"] = float(f["nose_w"]) * (1.0 + 0.08 * rb)
	f["nose_len"] = float(f["nose_len"]) * (1.0 + 0.04 * rb)
	f["bridge"] = float(f["bridge"]) * (1.0 + 0.14 * rb)
	f["lip_u"] = float(f["lip_u"]) * (1.0 - 0.09 * rb)
	f["eye_h"] = float(f["eye_h"]) * (1.0 - 0.06 * rb)
	f["brow_t"] = float(f["brow_t"]) * (1.0 + 0.18 * rb)
	f["brow_gap"] = float(f["brow_gap"]) - 0.015 * rb
	f["neck_w"] = float(f["neck_w"]) + 0.03 * rb
	# Longo ↔ curto
	f["fh"] = float(f["fh"]) * (1.0 + 0.05 * lg)
	f["fw"] = float(f["fw"]) * (1.0 - 0.02 * lg)
	f["nose_len"] = float(f["nose_len"]) * (1.0 + 0.08 * lg)
	f["mouth_y"] = float(f["mouth_y"]) + 0.015 * lg
	f["chin_len"] = float(f.get("chin_len", 0.0)) + 0.025 * lg
	f["hairline"] = float(f["hairline"]) - 0.03 * lg
	f["eye_y"] = float(f["eye_y"]) - 0.012 * lg
	# Meio do rosto largo ↔ estreito
	f["eye_dx"] = float(f["eye_dx"]) + 0.022 * wd
	f["nose_w"] = float(f["nose_w"]) * (1.0 + 0.07 * wd)
	f["mouth_w"] = float(f["mouth_w"]) * (1.0 + 0.05 * wd)
	f["cheek_w"] = float(f["cheek_w"]) * (1.0 + 0.025 * wd)
	f["fw"] = float(f["fw"]) * (1.0 + 0.03 * wd)
	# Cheio ↔ seco
	f["fat"] = float(f["fat"]) + 0.1 * fl
	f["lip_l"] = float(f["lip_l"]) * (1.0 + 0.1 * fl)
	f["lip_u"] = float(f["lip_u"]) * (1.0 + 0.08 * fl)
	f["cheekbone"] = float(f["cheekbone"]) * (1.0 - 0.1 * fl)
	f["eye_h"] = float(f["eye_h"]) * (1.0 - 0.03 * fl)
	f["nose_tip"] = float(f["nose_tip"]) * (1.0 + 0.1 * fl)
	# Variação solta de cada traço
	var k := d * 0.7
	var gs := func() -> float: return clampf(r.randfn(0.0, 1.0), -1.8, 1.8) * k
	f["eye_w"] = float(f["eye_w"]) * (1.0 + 0.05 * gs.call())
	f["eye_h"] = float(f["eye_h"]) * (1.0 + 0.08 * gs.call())
	f["eye_tilt"] = float(f["eye_tilt"]) + 0.01 * gs.call()
	f["eye_y"] = float(f["eye_y"]) + 0.012 * gs.call()
	f["brow_arch"] = maxf(0.0, float(f["brow_arch"]) + 0.012 * gs.call())
	f["brow_tilt"] = float(f["brow_tilt"]) + 0.01 * gs.call()
	f["brow_len"] = float(f["brow_len"]) * (1.0 + 0.06 * gs.call())
	f["nose_tip"] = float(f["nose_tip"]) * (1.0 + 0.1 * gs.call())
	f["nose_up"] = clampf(float(f.get("nose_up", 0.0)) + 0.12 * gs.call(), 0.0, 0.5)
	f["mouth_w"] = float(f["mouth_w"]) * (1.0 + 0.05 * gs.call())
	f["bow"] = clampf(float(f["bow"]) * (1.0 + 0.15 * gs.call()), 0.1, 1.2)
	f["mouth_y"] = float(f["mouth_y"]) + 0.008 * gs.call()
	f["ear"] = float(f["ear"]) * (1.0 + 0.05 * gs.call())
	f["ear_out"] = clampf(float(f["ear_out"]) + 0.25 * maxf(0.0, gs.call() - 0.4), 0.0, 1.0)
	f["chin_width"] = clampf(float(f.get("chin_width", 1.0)) * (1.0 + 0.08 * gs.call()), 0.75, 1.3)
	f["temple_width"] = clampf(float(f.get("temple_width", 1.0)) * (1.0 + 0.05 * gs.call()), 0.85, 1.12)
	f["hairline"] = float(f["hairline"]) + 0.02 * gs.call()
	# Limites que o desenho aguenta (e que um rosto humano tem)
	f["eye_dx"] = clampf(float(f["eye_dx"]), 0.36, 0.52)
	f["eye_y"] = clampf(float(f["eye_y"]), -0.09, 0.05)
	f["eye_w"] = clampf(float(f["eye_w"]), 0.19, 0.29)
	f["eye_h"] = clampf(float(f["eye_h"]), 0.075, 0.15)
	f["nose_len"] = clampf(float(f["nose_len"]), 0.22, 0.4)
	f["nose_w"] = clampf(float(f["nose_w"]), 0.11, 0.31)
	f["mouth_y"] = clampf(float(f["mouth_y"]), maxf(float(f["nose_len"]) + 0.17, 0.5), 0.66)
	f["mouth_w"] = clampf(float(f["mouth_w"]), 0.22, 0.43)
	f["brow_gap"] = clampf(float(f["brow_gap"]), 0.13, 0.27)
	f["chin_len"] = clampf(float(f["chin_len"]), -0.08, 0.09)
	f["lip_u"] = clampf(float(f["lip_u"]), 0.018, 0.078)
	f["lip_l"] = clampf(float(f["lip_l"]), 0.03, 0.115)
	f["jaw_v"] = clampf(float(f["jaw_v"]), 0.42, 0.72)
	f["hairline"] = clampf(float(f["hairline"]), -0.7, -0.44)
	f["brow_t"] = clampf(float(f["brow_t"]), 0.03, 0.12)


## Mais variação dentro de cada população (1.64, pedido da dona: "ampliar muito a variação"), num
## sorteio próprio, por cima de tudo. O genoma visual (`VisualIdentity`) já espalha largura,
## comprimento, mandíbula, olhos, nariz e boca; o que ficava igual em quase todo mundo era o resto:
## sobrancelha (espessura, altura, arco, inclinação, densidade), olho mais fundo ou mais à flor do
## rosto, arco da testa, inclinação do olho, arco do cupido e orelha. Esses ganham o desvio que se vê
## entre pessoas da mesma origem; olho, nariz e boca só um pouco mais. Uma parte das pessoas tem
## traços bem marcados. Os limites de rosto de gente vêm logo depois, em `_proportion_guard`.
static func _variety(f: Dictionary, seed_value: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "variedade-156"])
	var fem: bool = bool(f.get("fem", false))
	var amp := r.randf_range(0.7, 1.15)
	if r.randf() < 0.18:
		amp = r.randf_range(1.2, 1.6)
	# Os muito bonitos ficam um pouco mais perto da média (beleza também é proporção)
	amp *= lerpf(1.0, 0.82, smoothstep(0.8, 1.0, float(f.get("beauty", 0.6))))
	var g := func(sd: float) -> float: return clampf(r.randfn(0.0, 1.0), -2.0, 2.0) * sd * amp
	# Sobrancelha
	f["brow_t"] = float(f["brow_t"]) * (1.0 + g.call(0.12 if fem else 0.2))
	f["brow_gap"] = float(f["brow_gap"]) + g.call(0.018)
	f["brow_arch"] = maxf(0.0, float(f["brow_arch"]) + g.call(0.016))
	f["brow_tilt"] = float(f["brow_tilt"]) + g.call(0.014)
	f["brow_len"] = float(f["brow_len"]) * (1.0 + g.call(0.06))
	f["brow_dens"] = clampf(float(f["brow_dens"]) + g.call(0.14), 0.35, 1.0)
	# Olho fundo ou à flor do rosto, arco da testa, inclinação e altura do olho
	f["deep"] = float(f["deep"]) * (1.0 + g.call(0.15))
	f["ridge"] = float(f["ridge"]) * (1.0 + g.call(0.15))
	f["eye_tilt"] = float(f["eye_tilt"]) + g.call(0.012)
	f["eye_y"] = float(f["eye_y"]) + g.call(0.01)
	f["forehead"] = clampf(float(f["forehead"]) + g.call(0.015), 0.84, 1.02)
	f["bow"] = clampf(float(f["bow"]) + g.call(0.15), 0.1, 1.2)
	f["ear"] = float(f["ear"]) * (1.0 + g.call(0.05))
	# Olho, nariz, boca e formato: só um pouco além do genoma
	f["eye_w"] = float(f["eye_w"]) * (1.0 + g.call(0.025))
	f["eye_h"] = float(f["eye_h"]) * (1.0 + g.call(0.05))
	f["nose_w"] = float(f["nose_w"]) * (1.0 + g.call(0.035))
	f["nose_len"] = float(f["nose_len"]) * (1.0 + g.call(0.03))
	f["nose_tip"] = float(f["nose_tip"]) * (1.0 + g.call(0.08))
	f["mouth_w"] = float(f["mouth_w"]) * (1.0 + g.call(0.03))
	f["lip_u"] = float(f["lip_u"]) * (1.0 + g.call(0.07))
	f["lip_l"] = float(f["lip_l"]) * (1.0 + g.call(0.07))
	f["cheekbone"] = clampf(float(f["cheekbone"]) * (1.0 + g.call(0.1)), 0.0, 1.5)
	f["cheek_w"] = clampf(float(f["cheek_w"]) + g.call(0.015), 0.86, 1.16)
	f["jaw"] = float(f["jaw"]) + g.call(0.015 if fem else 0.02)
	f["chin_len"] = float(f.get("chin_len", 0.0)) + g.call(0.01)
	f["chin_width"] = float(f.get("chin_width", 1.0)) * (1.0 + g.call(0.03))


## Lábio de cima e de baixo como o `PortraitView._mouth` e o `FaceShade` desenham (em alturas do
## rosto). 1.64: nas populações de lábio cheio o teto sobe (0,09 → 0,105 em cima e 0,125 → 0,145
## embaixo): metade dos rostos africanos batia no teto de cima e quatro em cinco no de baixo, e os
## lábios cheios saíam todos iguais e mais finos que os de verdade. Nas outras fica como era.
const LIP_U_RANGE := Vector2(0.055, 0.09) # 1.63: mínimo 0,055 (era 0,045)
const LIP_L_RANGE := Vector2(0.075, 0.125)
## Filtro mínimo (da base do nariz à borda do lábio de cima), em alturas do rosto: uns 9 mm.
const PHILTRUM_MIN := 0.085
## Conversão das medidas salvas em distâncias frontais. O ajuste de proporções
## e o retrato aplicam os mesmos fatores nos dois sentidos.
const PUPIL_F := 1.0
const PUPIL_M := 1.06
const EYE_F := 0.92
const EYE_M := 0.94
const NOSE_SCALE := 1.22
const ALAR_SCALE := 1.18
const ALAR_BASE := 0.02
const MOUTH_SCALE := 1.135


static func lip_heights(f: Dictionary) -> Vector2:
	var full := clampf((float(ETH_LIPS[clampi(int(f.get("eth", 0)), 0, ETH_COUNT - 1)]) - 1.05) / 0.3, 0.0, 1.0)
	return Vector2(_soft_cap(float(f["lip_u"]) * 1.55, LIP_U_RANGE.x, LIP_U_RANGE.y + 0.015 * full, 0.02),
		_soft_cap(float(f["lip_l"]) * 1.7, LIP_L_RANGE.x, LIP_L_RANGE.y + 0.02 * full, 0.03))


## Teto macio: perto do teto o valor vai encostando nele sem parar de crescer (com o teto duro, um
## terço dos rostos saía com o mesmo lábio, o do teto).
static func _soft_cap(x: float, lo: float, hi: float, knee: float) -> float:
	var k := hi - knee
	if x <= k:
		return maxf(lo, x)
	return k + knee * (1.0 - exp(-(x - k) / knee))


## Limite macio dos dois lados: dentro da faixa não muda nada; perto das pontas o valor é
## comprimido e nunca passa delas. Um corte seco empilhava muita gente no mesmo valor (um em cada oito
## rostos com o mesmo olho no teto) e tirava variação.
static func _soft_range(x: float, lo: float, hi: float, knee: float) -> float:
	if x > hi - knee:
		return hi - knee + knee * (1.0 - exp(-(x - (hi - knee)) / knee))
	if x < lo + knee:
		return lo + knee - knee * (1.0 - exp(-((lo + knee) - x) / knee))
	return x


## Limites de rosto de gente depois de todos os sorteios (1.64). O filtro chegava a ficar negativo
## (o lábio de cima subia por cima da base do nariz) em parte dos rostos de quase todas as
## populações; agora a boca desce, o nariz encurta ou o lábio afina, nessa ordem. Medido como o
## `PortraitView` desenha: nariz em `_E + (nose_len - _E) * 1,22`, boca em `mouth_y`.
static func _proportion_guard(f: Dictionary) -> void:
	# Os fatores livres de um elenco importado também passam aqui.
	f["maxilla_span"] = clampf(float(f.maxilla_span), 0.786, 1.223)
	f["maxilla_depth"] = clampf(float(f.maxilla_depth), 0.008, 0.102)
	f["malar_angle"] = clampf(float(f.malar_angle), 0.03, 0.42)
	f["chin_span"] = clampf(float(f.chin_span), 0.716, 1.35)
	f["eye_dx"] = _soft_range(float(f["eye_dx"]), 0.36, 0.52, 0.02)
	f["eye_w"] = _soft_range(minf(float(f["eye_w"]), float(f["eye_dx"]) - 0.02), 0.18, 0.3, 0.012)
	f["eye_h"] = _soft_range(float(f["eye_h"]), 0.066, 0.18, 0.02)
	f["eye_y"] = clampf(float(f["eye_y"]), -0.09, 0.05)
	f["nose_len"] = _soft_range(float(f["nose_len"]), 0.22, 0.4, 0.02)
	f["nose_w"] = _soft_range(float(f["nose_w"]), 0.1, 0.33, 0.02)
	f["mouth_w"] = clampf(float(f["mouth_w"]), 0.22, 0.43)
	# As larguras sorteadas são independentes. Registrar pupilas, asas e comissuras
	# na mesma referência (a largura das maçãs) evita olhos nas têmporas em
	# rostos estreitos e um nariz menor que a distância entre os cantos internos.
	# O editor continua deslocando cada medida, com transição suave nos extremos.
	var fem := bool(f.get("fem", false))
	var zygoma := clampf(float(f["cheek_w"]) + 0.025 * float(f["cheekbone"]), 0.86, 1.18)
	var pupil_scale := PUPIL_F if fem else PUPIL_M
	var px := float(f["eye_dx"]) * pupil_scale
	px = zygoma * _soft_range(lerpf(px / zygoma, 0.448, 0.34), 0.396, 0.498, 0.026)
	f["eye_dx"] = px / pupil_scale
	var eye_scale := EYE_F if fem else EYE_M
	var ew := float(f["eye_w"]) * eye_scale
	var opening := _soft_range(ew / zygoma, 0.186, 0.231, 0.021) * zygoma
	f["eye_h"] = float(f["eye_h"]) * opening / ew
	f["eye_w"] = opening / eye_scale
	var alar := (float(f["nose_w"]) * ALAR_SCALE + ALAR_BASE) / zygoma
	alar = _soft_range(alar + 0.017, 0.199, 0.312, 0.028)
	f["nose_w"] = (alar * zygoma - ALAR_BASE) / ALAR_SCALE
	var mr := float(f["mouth_w"]) * MOUTH_SCALE / px
	var lip_span := px * _soft_range(mr + 0.022, 0.697, 0.934, 0.054)
	f["mouth_w"] = _soft_range(lip_span / zygoma, 0.33, 0.435, 0.031) * zygoma / MOUTH_SCALE
	f["brow_t"] = _soft_range(float(f["brow_t"]), 0.03, 0.13, 0.012)
	f["brow_gap"] = _soft_range(float(f["brow_gap"]), 0.13, 0.27, 0.02)
	f["lip_u"] = _soft_range(float(f["lip_u"]), 0.018, 0.078, 0.01)
	# (o desenho ainda passa os lábios pelo teto de cada população em `lip_heights`)
	f["lip_l"] = _soft_range(float(f["lip_l"]), 0.028, 0.125, 0.015)
	f["jaw"] = _soft_range(float(f["jaw"]), 0.58, 1.02, 0.04)
	f["chin_len"] = _soft_range(float(f["chin_len"]), -0.1, 0.14, 0.03)
	f["chin_width"] = _soft_range(float(f["chin_width"]), 0.74, 1.3, 0.06)
	f["fw"] = clampf(float(f["fw"]), float(f["fh"]) * 0.64, float(f["fh"]) * 0.98)
	var e := float(f["eye_y"])
	# Alturas no eixo pupila–queixo. A boca desce junto quando a ponta do
	# nariz desce. O filtro mantém espaço sobre o arco do lábio superior.
	var axis := 1.0 + float(f["chin_len"]) - e
	var nose_y := (float(f["nose_len"]) - e) * NOSE_SCALE / axis
	var lip_y := (float(f["mouth_y"]) - e) / axis
	var nose := e + axis * _soft_range(nose_y + 0.044, 0.344, 0.452, 0.029)
	f["nose_len"] = e + (nose - e) / NOSE_SCALE
	f["mouth_y"] = minf(0.665, e + axis * _soft_range(lip_y + 0.047, 0.561, 0.642, 0.025))
	var ul := lip_heights(f).x
	var need := nose + ul + PHILTRUM_MIN
	if float(f["mouth_y"]) < need:
		var m := minf(need, 0.66)
		f["mouth_y"] = m
		var short := need - m
		if short > 0.0:
			var nl := maxf(0.22, float(f["nose_len"]) - short / NOSE_SCALE)
			f["nose_len"] = nl
			nose = e + (nl - e) * NOSE_SCALE
			short = nose + ul + PHILTRUM_MIN - m
			if short > 0.0:
				f["lip_u"] = maxf(0.018, (ul - short) / 1.55)


## Limites de segurança do desenho. Preserva rostos largos, estreitos e cheios.
static func _proportion_floor(f: Dictionary) -> void:
	var fh := float(f["fh"])
	f["fw"] = clampf(float(f["fw"]), fh * 0.64, fh * 0.96)
	f["jaw"] = clampf(float(f["jaw"]), 0.58, 1.02)
	f["fat"] = clampf(float(f["fat"]), 0.0, 0.85)
	f["lip_u"] = minf(float(f["lip_u"]), 0.078)
	f["lip_l"] = minf(float(f["lip_l"]), 0.105)
	f["cheek_w"] = clampf(float(f["cheek_w"]), 0.86, 1.14)


## Corpo: a maioria é atleta, mas há rostos muito finos (chupados, maçãs saltadas) e gordos
## (bochechas cheias, papada, pescoço largo). Com a idade (técnicos, dirigentes) engordar é comum.
static func _apply_mass(f: Dictionary, seed_value: int, age: int, look: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "massa"])
	var older := clampf((age - 28.0) / 24.0, 0.0, 1.0)
	# Rostos normais na grande maioria: magro ou cheio aparece pouco e sem exagero
	var p_thin := 0.18 - older * 0.08
	var p_heavy := 0.14 + older * 0.18
	var roll := r.randf()
	var thin := 0.0
	var heavy := 0.0
	if roll < p_thin:
		thin = r.randf_range(0.25, 0.5)
	elif roll < p_thin + p_heavy:
		heavy = r.randf_range(0.2, 0.55)
	elif r.randf() < 0.35:
		thin = r.randf_range(0.0, 0.18)
	var good := smoothstep(0.55, 1.0, float(f["beauty"]))
	heavy *= 1.0 - good * 0.1
	# `fm` (massa do rosto, -1 chupado a 1 cheio). Antes lia `ms`, que no lutador é o músculo do
	# físico (FighterGenerator.physique): quem era forte saía de rosto gordo e pescoço largo.
	if look.has("fm"):
		var m := clampf(float(look["fm"]), -1.0, 1.0)
		thin = maxf(0.0, -m)
		heavy = maxf(0.0, m)
	f["thin"] = thin
	f["heavy"] = heavy
	f["fat"] = clampf(float(f["fat"]) * (1.0 - thin) + heavy * 0.85, 0.0, 1.0)
	f["fw"] = float(f["fw"]) * (1.0 - thin * 0.07) * (1.0 + heavy * 0.2)
	f["fh"] = float(f["fh"]) * (1.0 + heavy * 0.04) * (1.0 + thin * 0.02)
	f["cheekbone"] = float(f["cheekbone"]) * (1.0 + thin * 0.35) * (1.0 - heavy * 0.4)
	f["jaw"] = lerpf(float(f["jaw"]), 0.96, heavy * 0.6) - thin * 0.04
	f["chin_sq"] = lerpf(float(f["chin_sq"]), 1.3, heavy * 0.5)
	f["jaw_v"] = float(f["jaw_v"]) + heavy * 0.06
	f["eye_h"] = float(f["eye_h"]) * (1.0 - heavy * 0.12)
	f["neck_w"] = float(f["neck_w"]) + heavy * 0.14 - thin * 0.06
	f["build"] = clampf(float(f["build"]) + heavy * 0.3 - thin * 0.3, 0.0, 1.0)


## Envelhecimento: cada pessoa tem uma "genética de pele" (envelhece bem ou mal) e sol na conta.
## Rugas, bolsas sob os olhos, papada lateral (buldogue), têmporas fundas, manchas, nariz e orelhas
## maiores, lábios mais finos e pele menos viçosa.
static func _apply_aging(f: Dictionary, seed_value: int, age: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "velhice"])
	var gene := r.randf_range(0.7, 1.35)
	var sun := r.randf()
	f["age_gene"] = gene
	var onset := 27.0 + (1.35 - gene) * 8.0
	f["wrinkles"] = clampf((age - onset) / 13.0 * gene, 0.0, 1.5)
	f["jowl"] = clampf((age - 38.0) / 16.0 * gene, 0.0, 1.4)
	f["eyebags"] = clampf((age - 30.0) / 16.0 * gene, 0.0, 1.4)
	f["temple"] = clampf((age - 44.0) / 24.0, 0.0, 1.0) * (1.0 - float(f["fat"]) * 0.6)
	f["age_spots"] = clampf((age - 44.0) / 20.0, 0.0, 1.0) * (0.3 + sun * 0.7)
	f["spot_seed"] = r.randi()
	var old := clampf((age - 40.0) / 30.0, 0.0, 1.0)
	f["nose_len"] = float(f["nose_len"]) * (1.0 + old * 0.1)
	f["nose_w"] = float(f["nose_w"]) * (1.0 + old * 0.06)
	f["lip_u"] = float(f["lip_u"]) * (1.0 - old * 0.35)
	f["lip_l"] = float(f["lip_l"]) * (1.0 - old * 0.2)
	# Com a idade o rosto "desce": cantos da boca caem, queixo alonga, olhos ficam menores
	f["corner"] = float(f.get("corner", 0.0)) + old * gene * 0.5
	f["chin_len"] = float(f.get("chin_len", 0.0)) + old * 0.04
	f["eye_h"] = float(f["eye_h"]) * (1.0 - old * 0.12)
	f["brow_dens"] = clampf(float(f["brow_dens"]) + old * 0.15, 0.0, 1.0)
	if age > 52 and r.randf() < 0.45:
		f["brow_messy"] = 1.0
	if old > 0.0:
		var sk: Color = f["skin"]
		f["skin"] = Color.from_hsv(sk.h, sk.s * (1.0 - old * 0.14), sk.v * (1.0 - old * 0.03))
		f["hooded"] = bool(f["hooded"]) or r.randf() < old
		f["lid"] = maxf(float(f.get("lid", 0.0)), old * gene * 0.25)


## Expressão do retrato (de ficha): quase sempre neutra ou um sorriso, às vezes séria, brava,
## confiante… Muda de tempos em tempos, como uma foto nova a cada fase da carreira.
static func _apply_expression(f: Dictionary, seed_value: int, age: int, look: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "expressao", int(age / 3)])
	# Foto de ficha: quase todo mundo neutro, sério ou sorrindo de boca fechada (careta, susto e
	# cara de bravo pareciam caricatura; pedido do dono em 08/10)
	var ex := RngUtil.weighted_index(r, [4.0, 2.8, 0.72, 2.0, 0.08, 0.85, 0.0, 0.13, 0.3, 0.12, 0.85, 0.61, 0.27, 0.19])
	if look.has("ex"):
		ex = clampi(int(look["ex"]), 0, EXPRESSIONS.size() - 1)
	f["expr"] = ex
	var side := -1.0 if r.randf() < 0.5 else 1.0
	var sm: float = f["smile"]
	f["teeth"] = 0.0
	f["brow_raise"] = 0.0
	f["brow_in"] = 0.0
	f["smirk"] = 0.0
	f["squint"] = 0.0
	f["mouth_open"] = 0.0
	f["brow_uneven"] = 0.0
	match ex:
		0:
			f["smile"] = clampf(sm, -0.2, 0.35)
		1:
			f["smile"] = r.randf_range(0.8, 1.05)
			f["squint"] = 0.2
		2:
			# O zigomático ergue o canto e o orbicular comprime a pálpebra
			# inferior. A abertura da mandíbula varia sem esticar os dentes.
			f["smile"] = r.randf_range(0.96, 1.12)
			f["teeth"] = r.randf_range(0.74, 1.0)
			f["mouth_open"] = r.randf_range(0.13, 0.3)
			f["smirk"] = side * r.randf_range(0.04, 0.18)
			f["squint"] = 0.25 + 0.09 * float(f.teeth)
			f["brow_raise"] = 0.14
		3:
			f["smile"] = r.randf_range(-0.4, -0.15)
			f["brow_in"] = 0.35
		4:
			f["smile"] = -0.55
			f["brow_in"] = 1.0
			f["brow_raise"] = -0.5
			f["squint"] = 0.3
		5:
			f["smile"] = 0.35
			f["smirk"] = side * r.randf_range(0.6, 1.0)
			f["squint"] = 0.15
		6:
			f["smile"] = 0.1
			f["brow_raise"] = 0.5
		7:
			f["smile"] = -0.2
			f["lid"] = maxf(float(f.get("lid", 0.0)), 0.4)
			f["brow_in"] = -0.5
			f["dark_circles"] = maxf(float(f.get("dark_circles", 0.0)), 0.6)
		8:
			f["smile"] = 0.1
			f["smirk"] = side * 0.35
			f["brow_in"] = 0.3
			f["gaze"] = side * 0.5
		9:
			f["smile"] = -0.1
			f["squint"] = 0.5
			f["brow_uneven"] = side
			f["smirk"] = -side * 0.3
		10:
			f["smile"] = -0.14
			f["brow_in"] = 0.59
			f["brow_raise"] = -0.21
			f["squint"] = 0.32
			f["gaze"] = 0.0
		11:
			f["smile"] = 0.53
			f["smirk"] = side * 1.04
			f["squint"] = 0.18
			f["brow_uneven"] = -side * 0.57
		12:
			f["smile"] = 0.02
			f["mouth_open"] = r.randf_range(0.24, 0.38)
			f["brow_raise"] = 0.18
			f["gaze"] = side * 0.21
		13:
			f["smile"] = -0.31
			f["smirk"] = -side * 0.46
			f["squint"] = 0.44
			f["brow_in"] = 0.71
			f["brow_uneven"] = side * 0.68
			f["gaze"] = side * 0.34


## Formato do rosto, do nariz, das sobrancelhas e dos lábios: tipos bem distintos por cima das
## medidas contínuas, para que dois jogadores da mesma etnia não pareçam irmãos.
static func _apply_shape(f: Dictionary, r: RandomNumberGenerator, look: Dictionary) -> void:
	var e: int = f["eth"]
	var g: int = ETH_GROUP[e]
	var shape := RngUtil.weighted_index(r, FACE_SHAPE_W)
	if look.has("fs"):
		shape = clampi(int(look["fs"]), 0, FACE_SHAPES.size() - 1)
	f["face_shape"] = shape
	var face0 := _snapshot(f, FACE_KEYS)
	match shape:
		1: # redondo
			f["cheek_w"] = float(f["cheek_w"]) * 1.03
			f["jaw"] = maxf(float(f["jaw"]), 0.84) + r.randf_range(0.02, 0.06)
			f["jaw_v"] = r.randf_range(0.46, 0.54)
			f["chin_sq"] = r.randf_range(1.25, 1.45)
			f["fh"] = float(f["fh"]) * 0.95
			f["fat"] = clampf(float(f["fat"]) + 0.12, 0.0, 1.0)
		2: # quadrado
			f["jaw"] = r.randf_range(0.9, 0.96)
			f["jaw_v"] = r.randf_range(0.6, 0.7)
			f["chin_sq"] = r.randf_range(2.4, 3.2)
			f["forehead"] = r.randf_range(0.96, 1.0)
		3: # coração
			f["forehead"] = r.randf_range(0.99, 1.02)
			f["jaw"] = r.randf_range(0.63, 0.7)
			f["chin_sq"] = r.randf_range(1.15, 1.35)
			f["cheekbone"] = float(f["cheekbone"]) * 1.1
		4: # losango
			f["forehead"] = r.randf_range(0.84, 0.88)
			f["cheek_w"] = float(f["cheek_w"]) * 1.04
			f["jaw"] = r.randf_range(0.67, 0.74)
			f["chin_sq"] = r.randf_range(1.3, 1.5)
			f["cheekbone"] = float(f["cheekbone"]) * 1.25
		5: # alongado
			f["fh"] = float(f["fh"]) * 1.07
			f["fw"] = float(f["fw"]) * 0.95
			f["jaw"] = r.randf_range(0.76, 0.84)
			f["chin_sq"] = r.randf_range(1.6, 2.0)
		6: # triangular
			f["forehead"] = r.randf_range(0.84, 0.88)
			f["jaw"] = r.randf_range(0.92, 0.98)
			f["jaw_v"] = r.randf_range(0.6, 0.66)
		7: # retangular
			f["fh"] = float(f["fh"]) * 1.06
			f["fw"] = float(f["fw"]) * 0.97
			f["jaw"] = r.randf_range(0.88, 0.94)
			f["chin_sq"] = r.randf_range(2.2, 2.8)
			f["forehead"] = r.randf_range(0.96, 0.99)
		8: # estreito
			f["fw"] = float(f["fw"]) * 0.95
			f["fh"] = float(f["fh"]) * 1.03
			f["jaw"] = r.randf_range(0.66, 0.76)
			f["cheek_w"] = float(f["cheek_w"]) * 0.97
		9: # largo
			f["fw"] = float(f["fw"]) * 1.09
			f["fh"] = float(f["fh"]) * 0.97
			f["jaw"] = r.randf_range(0.86, 0.95)
			f["chin_sq"] = r.randf_range(1.6, 2.3)
		10: # queixo forte
			f["chin_len"] = r.randf_range(0.04, 0.07)
			f["chin_sq"] = r.randf_range(2.2, 3.0)
			f["jaw"] = r.randf_range(0.82, 0.92)
		11: # queixo recuado
			f["chin_len"] = -r.randf_range(0.04, 0.07)
			f["chin_sq"] = r.randf_range(1.1, 1.35)
			f["jaw"] = r.randf_range(0.66, 0.74)
		12: # maçãs altas
			f["cheekbone"] = float(f["cheekbone"]) * 1.3
			f["jaw"] = r.randf_range(0.72, 0.8)
		13: # mandíbula marcada
			f["jaw"] = r.randf_range(0.88, 0.95)
			f["jaw_v"] = r.randf_range(0.62, 0.7)
			f["chin_sq"] = r.randf_range(1.9, 2.5)
			f["fat"] = clampf(float(f["fat"]) - 0.08, 0.0, 1.0)
		14: # rosto curto
			f["fh"] = float(f["fh"]) * 0.95
			f["jaw"] = r.randf_range(0.8, 0.88)
		15: # oval largo
			f["fw"] = float(f["fw"]) * 1.04
			f["jaw"] = r.randf_range(0.78, 0.85)
		16: # oval estreito
			f["fw"] = float(f["fw"]) * 0.97
			f["fh"] = float(f["fh"]) * 1.02
			f["jaw"] = r.randf_range(0.72, 0.8)
		17: # pera: testa estreita, mandíbula cheia
			f["forehead"] = r.randf_range(0.86, 0.9)
			f["jaw"] = r.randf_range(0.9, 0.96)
			f["fat"] = clampf(float(f["fat"]) + 0.06, 0.0, 1.0)
	var face3 := _anatomy_type(hash([int(f["texture_seed"]), "fs3"]), 18, ANATOMY_FACES.size(), shape, look.has("fs"))
	if face3 >= 18:
		_restore(f, face0)
		f["face_shape"] = face3
		_traits(f, ANATOMY_FACES[face3 - 18])
	var nose := RngUtil.weighted_index(r, GROUP_NOSE_W[g])
	if look.has("ns"):
		nose = clampi(int(look["ns"]), 0, NOSE_TYPES.size() - 1)
	f["nose_type"] = nose
	var nose0 := _snapshot(f, NOSE_KEYS)
	match nose:
		1: # arrebitado
			f["nose_len"] = float(f["nose_len"]) * 0.88
			f["nose_tip"] = float(f["nose_tip"]) * 0.9
		2: # batatudo
			f["nose_tip"] = float(f["nose_tip"]) * 1.4
			f["nose_w"] = float(f["nose_w"]) * 1.08
		3: # aquilino
			f["aquiline"] = true
			f["nose_len"] = float(f["nose_len"]) * 1.05
		4: # largo
			f["nose_w"] = float(f["nose_w"]) * 1.16
			f["bridge_w"] = float(f["bridge_w"]) * 1.2
		5: # fino
			f["nose_w"] = float(f["nose_w"]) * 0.87
			f["bridge_w"] = float(f["bridge_w"]) * 0.85
			f["bridge"] = float(f["bridge"]) * 1.1
		6: # achatado: dorso baixo e largo, asas abertas
			f["bridge"] = float(f["bridge"]) * 0.55
			f["nose_w"] = float(f["nose_w"]) * 1.14
			f["nose_len"] = float(f["nose_len"]) * 0.92
			f["nostril"] = 1.3
		7: # grego: dorso reto e longo, contínuo com a testa
			f["bridge"] = float(f["bridge"]) * 1.25
			f["nose_len"] = float(f["nose_len"]) * 1.06
			f["bridge_w"] = float(f["bridge_w"]) * 0.9
		8: # adunco: ponta caída e dorso em curva
			f["aquiline"] = true
			f["nose_len"] = float(f["nose_len"]) * 1.1
			f["nose_hook"] = r.randf_range(0.5, 1.0)
		9: # quebrado: torto e com calombo
			f["aquiline"] = true
			f["nose_dx_t"] = r.randf_range(0.04, 0.09) * (1.0 if r.randf() < 0.5 else -1.0)
			f["nose_w"] = float(f["nose_w"]) * 1.06
		10: # pontudo
			f["nose_tip"] = float(f["nose_tip"]) * 0.75
			f["nose_w"] = float(f["nose_w"]) * 0.92
			f["nose_up"] = 0.4
		11: # comprido
			f["nose_len"] = float(f["nose_len"]) * 1.16
		12: # pequeno
			f["nose_len"] = float(f["nose_len"]) * 0.86
			f["nose_w"] = float(f["nose_w"]) * 0.9
			f["nose_tip"] = float(f["nose_tip"]) * 0.9
		13: # narinas largas
			f["nose_w"] = float(f["nose_w"]) * 1.22
			f["nostril"] = 1.5
			f["nose_up"] = 0.3
		14: # dorso largo
			f["bridge_w"] = float(f["bridge_w"]) * 1.3
			f["bridge"] = float(f["bridge"]) * 1.05
			f["nose_w"] = float(f["nose_w"]) * 1.05
		15: # ponta caída
			f["nose_hook"] = r.randf_range(0.25, 0.45)
			f["nose_tip"] = float(f["nose_tip"]) * 1.1
			f["nose_len"] = float(f["nose_len"]) * 1.05
		16: # largo e alto
			f["nose_w"] = float(f["nose_w"]) * 1.15
			f["bridge"] = float(f["bridge"]) * 1.2
			f["nose_len"] = float(f["nose_len"]) * 1.05
		17: # curto e largo
			f["nose_len"] = float(f["nose_len"]) * 0.86
			f["nose_w"] = float(f["nose_w"]) * 1.12
			f["nostril"] = 1.2
		18: # romano: dorso alto com curva suave
			f["aquiline"] = true
			f["bridge"] = float(f["bridge"]) * 1.2
			f["nose_len"] = float(f["nose_len"]) * 1.07
		19: # arrebitado largo
			f["nose_up"] = 0.35
			f["nose_w"] = float(f["nose_w"]) * 1.1
			f["nose_len"] = float(f["nose_len"]) * 0.9
		20: # estreito e comprido
			f["nose_w"] = float(f["nose_w"]) * 0.87
			f["nose_len"] = float(f["nose_len"]) * 1.13
			f["bridge_w"] = float(f["bridge_w"]) * 0.86
		21: # ponta redonda
			f["nose_tip"] = float(f["nose_tip"]) * 1.25
			f["nose_w"] = float(f["nose_w"]) * 0.97
		22: # asas altas
			f["nostril"] = 1.25
			f["nose_up"] = 0.2
			f["nose_tip"] = float(f["nose_tip"]) * 0.9
		23: # levemente torto
			f["nose_dx_t"] = r.randf_range(0.02, 0.04) * (1.0 if r.randf() < 0.5 else -1.0)
	var nose2 := _newer_type(hash([int(f["texture_seed"]), "ns2"]), GROUP_NOSE_W[g], GROUP_NOSE_W2[g], NOSE_V1, nose, look.has("ns"))
	if nose2 >= NOSE_V1:
		_restore(f, nose0)
		f["nose_type"] = nose2
		_nose_v2(f, nose2)
	var nose4 := _anatomy_type4(hash([int(f["texture_seed"]), "ns4"]), NOSE_V4, ANATOMY_NOSES4.size(), int(f["nose_type"]), look.has("ns"))
	if nose4 >= NOSE_V4:
		_restore(f, nose0)
		f["nose_type"] = nose4
		_traits(f, ANATOMY_NOSES4[nose4 - NOSE_V4])
	else:
		var nose3 := _anatomy_type(hash([int(f["texture_seed"]), "ns3"]), 32, ANATOMY_NOSES.size(), int(f["nose_type"]), look.has("ns"))
		if nose3 >= 32:
			_restore(f, nose0)
			f["nose_type"] = nose3
			_traits(f, ANATOMY_NOSES[nose3 - 32])
	var brow := RngUtil.weighted_index(r, [3.0, 2.0, 1.5, 1.2, 0.8, 0.6, 0.9, 0.7, 0.7, 0.7, 0.5, 0.5,
		1.4, 0.9, 0.8, 0.7, 0.7, 0.8, 0.6, 0.8, 0.6, 0.5])
	if look.has("bw"):
		brow = clampi(int(look["bw"]), 0, BROW_TYPES.size() - 1)
	f["brow_type"] = brow
	match brow:
		1: # reta
			f["brow_arch"] = r.randf_range(0.0, 0.01)
			f["brow_tilt"] = r.randf_range(-0.01, 0.01)
		2: # arqueada
			f["brow_arch"] = r.randf_range(0.06, 0.085)
		3: # grossa
			f["brow_t"] = float(f["brow_t"]) * 1.3
			f["brow_dens"] = 1.0
		4: # fina
			f["brow_t"] = float(f["brow_t"]) * 0.75
		5: # caída
			f["brow_tilt"] = -0.04
		6: # reta e grossa
			f["brow_arch"] = r.randf_range(0.0, 0.012)
			f["brow_t"] = float(f["brow_t"]) * 1.35
			f["brow_dens"] = 1.0
		7: # rala
			f["brow_dens"] = r.randf_range(0.3, 0.45)
			f["brow_t"] = float(f["brow_t"]) * 0.85
		8: # angulosa: pico marcado
			f["brow_arch"] = r.randf_range(0.06, 0.09)
			f["brow_peak"] = 1.0
		9: # baixa e pesada
			f["brow_gap"] = float(f["brow_gap"]) - 0.035
			f["brow_t"] = float(f["brow_t"]) * 1.2
			f["deep"] = float(f["deep"]) * 1.2
		10: # alta
			f["brow_gap"] = float(f["brow_gap"]) + 0.04
			f["brow_arch"] = maxf(float(f["brow_arch"]), 0.04)
		11: # desgrenhada
			f["brow_t"] = float(f["brow_t"]) * 1.2
			f["brow_messy"] = 1.0
		12: # curva suave
			f["brow_arch"] = r.randf_range(0.03, 0.045)
		13: # grossa arqueada
			f["brow_t"] = float(f["brow_t"]) * 1.3
			f["brow_arch"] = r.randf_range(0.05, 0.07)
			f["brow_dens"] = 1.0
		14: # fina e reta
			f["brow_t"] = float(f["brow_t"]) * 0.75
			f["brow_arch"] = r.randf_range(0.0, 0.012)
		15: # curta
			f["brow_len"] = r.randf_range(0.36, 0.4)
		16: # longa
			f["brow_len"] = r.randf_range(0.5, 0.55)
		17: # cheia e baixa
			f["brow_gap"] = float(f["brow_gap"]) - 0.02
			f["brow_t"] = float(f["brow_t"]) * 1.15
			f["brow_dens"] = maxf(float(f["brow_dens"]), 0.9)
		18: # caída e grossa
			f["brow_tilt"] = -0.03
			f["brow_t"] = float(f["brow_t"]) * 1.25
		19: # pico suave
			f["brow_arch"] = r.randf_range(0.045, 0.06)
			f["brow_peak"] = 0.5
		20: # levantada
			f["brow_gap"] = float(f["brow_gap"]) + 0.025
			f["brow_tilt"] = float(f["brow_tilt"]) + 0.02
		21: # espessa e irregular
			f["brow_t"] = float(f["brow_t"]) * 1.15
			f["brow_messy"] = 0.5
	var mouth := RngUtil.weighted_index(r, GROUP_MOUTH_W[g])
	if look.has("mt"):
		mouth = clampi(int(look["mt"]), 0, MOUTH_TYPES.size() - 1)
	f["mouth_type"] = mouth
	var mouth0 := _snapshot(f, MOUTH_KEYS)
	match mouth:
		1: # lábio de cima fino
			f["lip_u"] = float(f["lip_u"]) * 0.75
		2: # lábios cheios
			f["lip_u"] = float(f["lip_u"]) * 1.15
			f["lip_l"] = float(f["lip_l"]) * 1.12
		3: # boca larga
			f["mouth_w"] = float(f["mouth_w"]) * 1.1
		4: # boca pequena
			f["mouth_w"] = float(f["mouth_w"]) * 0.86
		5: # lábio de baixo carnudo
			f["lip_l"] = float(f["lip_l"]) * 1.25
		6: # cantos caídos
			f["corner"] = r.randf_range(0.4, 0.8)
		7: # arco marcado
			f["bow"] = r.randf_range(1.3, 1.8)
			f["lip_u"] = float(f["lip_u"]) * 1.08
		8: # boca fina e reta
			f["lip_u"] = float(f["lip_u"]) * 0.7
			f["lip_l"] = float(f["lip_l"]) * 0.75
			f["bow"] = 0.1
		9: # lábios grossos
			f["lip_u"] = float(f["lip_u"]) * 1.25
			f["lip_l"] = float(f["lip_l"]) * 1.2
			f["mouth_w"] = float(f["mouth_w"]) * 1.04
		10: # lábio de cima cheio
			f["lip_u"] = float(f["lip_u"]) * 1.2
		11: # média carnuda
			f["lip_u"] = float(f["lip_u"]) * 1.1
			f["lip_l"] = float(f["lip_l"]) * 1.15
		12: # coração
			f["bow"] = r.randf_range(1.4, 1.9)
			f["mouth_w"] = float(f["mouth_w"]) * 0.93
			f["lip_u"] = float(f["lip_u"]) * 1.1
		13: # estreita e cheia
			f["mouth_w"] = float(f["mouth_w"]) * 0.88
			f["lip_u"] = float(f["lip_u"]) * 1.12
			f["lip_l"] = float(f["lip_l"]) * 1.15
		14: # larga e fina
			f["mouth_w"] = float(f["mouth_w"]) * 1.1
			f["lip_u"] = float(f["lip_u"]) * 0.8
			f["lip_l"] = float(f["lip_l"]) * 0.85
		15: # lábio de baixo fino
			f["lip_l"] = float(f["lip_l"]) * 0.78
		16: # cantos para cima
			f["corner"] = -r.randf_range(0.15, 0.3)
		17: # arco suave
			f["bow"] = r.randf_range(0.3, 0.5)
	var mouth2 := _newer_type(hash([int(f["texture_seed"]), "mt2"]), GROUP_MOUTH_W[g], GROUP_MOUTH_W2[g], MOUTH_V1, mouth, look.has("mt"))
	if mouth2 >= MOUTH_V1:
		_restore(f, mouth0)
		f["mouth_type"] = mouth2
		_mouth_v2(f, mouth2)
	var mouth4 := _anatomy_type4(hash([int(f["texture_seed"]), "mt4"]), MOUTH_V4, ANATOMY_MOUTHS4.size(), int(f["mouth_type"]), look.has("mt"))
	if mouth4 >= MOUTH_V4:
		_restore(f, mouth0)
		f["mouth_type"] = mouth4
		_traits(f, ANATOMY_MOUTHS4[mouth4 - MOUTH_V4])
	else:
		var mouth3 := _anatomy_type(hash([int(f["texture_seed"]), "mt3"]), 26, ANATOMY_MOUTHS.size(), int(f["mouth_type"]), look.has("mt"))
		if mouth3 >= 26:
			_restore(f, mouth0)
			f["mouth_type"] = mouth3
			_traits(f, ANATOMY_MOUTHS[mouth3 - 26])
	# Orelhas
	var ear := RngUtil.weighted_index(r, [5.0, 1.2, 0.8, 0.9, 1.0, 0.4, 0.15, 1.5, 0.8, 0.7, 1.0, 0.8])
	if look.has("er"):
		ear = clampi(int(look["er"]), 0, EAR_TYPES.size() - 1)
	f["ear_type"] = ear
	var ear0 := _snapshot(f, EAR_KEYS)
	match ear:
		1:
			f["ear"] = float(f["ear"]) * 0.86
			f["ear_out"] = 0.0
		2:
			f["ear"] = float(f["ear"]) * 1.15
		3:
			f["ear_out"] = r.randf_range(0.8, 1.2)
		4:
			f["lobe"] = 0.0
		5:
			f["ear_top"] = 1.0
		6:
			f["cauli"] = 1.0
		7: # média colada
			f["ear_out"] = minf(float(f["ear_out"]), 0.1)
		8: # lóbulo grande
			f["lobe"] = 1.35
		9: # estreita e comprida
			f["ear"] = float(f["ear"]) * 1.08
			f["ear_out"] = minf(float(f["ear_out"]), 0.3)
		10: # arredondada
			f["ear"] = float(f["ear"]) * 0.95
		11: # levemente de abano
			f["ear_out"] = r.randf_range(0.45, 0.7)
	var ear3 := _anatomy_type(hash([int(f["texture_seed"]), "er3"]), 12, ANATOMY_EARS.size(), ear, look.has("er"))
	if ear3 >= 12:
		_restore(f, ear0)
		f["ear_type"] = ear3
		_traits(f, ANATOMY_EARS[ear3 - 12])
	# Queixo
	var chin := RngUtil.weighted_index(r, [5.0, 0.8, 0.7, 0.8, 0.6, 0.8, 0.5, 0.8, 0.7, 0.5, 0.8, 0.5])
	if look.has("cn"):
		chin = clampi(int(look["cn"]), 0, CHIN_TYPES.size() - 1)
	f["chin_type"] = chin
	match chin:
		1:
			f["chin_cleft"] = true
		2:
			f["chin_len"] = minf(float(f.get("chin_len", 0.0)), -0.04)
		3:
			f["chin_len"] = maxf(float(f.get("chin_len", 0.0)), 0.045)
		4:
			f["chin_sq"] = 1.1
		5:
			f["chin_sq"] = maxf(float(f["chin_sq"]), 2.6)
		6: # partido largo
			f["chin_cleft"] = true
			f["chin_sq"] = maxf(float(f["chin_sq"]), 2.3)
		7: # curto e redondo
			f["chin_len"] = minf(float(f.get("chin_len", 0.0)), -0.02)
			f["chin_sq"] = r.randf_range(1.2, 1.45)
		8: # quadrado marcado
			f["chin_sq"] = r.randf_range(2.8, 3.3)
			f["chin_len"] = maxf(float(f.get("chin_len", 0.0)), 0.015)
		9: # pontudo e longo
			f["chin_sq"] = 1.05
			f["chin_len"] = maxf(float(f.get("chin_len", 0.0)), 0.04)
		10: # recuado suave
			f["chin_len"] = minf(float(f.get("chin_len", 0.0)), -0.02)
		11: # proeminente e largo
			f["chin_len"] = maxf(float(f.get("chin_len", 0.0)), 0.035)
			f["chin_sq"] = maxf(float(f["chin_sq"]), 2.4)


## Pessoas bonitas: traços harmônicos, simétricos, mandíbula e maçãs marcadas, pele lisa.
## Pessoas feias: assimetria, nariz grande ou torto, olhos pequenos, orelhas de abano,
## queixo fraco ou papada, olheiras e marcas na pele.
## Olhos novos: parâmetros que o PortraitView desenha (prega dupla, prega interna, olheira funda,
## branco embaixo da íris, cílios, pálpebra de fora caída).
## Anatomia adicional: índices só acrescentados ao fim. Valores de medidas já
## existentes são multiplicadores; *_add é deslocamento; novas medidas são diretas.
## Cada perfil altera a curva desenhada, além da largura e altura do traço.
const ANATOMY_EYES: Array = [
	{"eye_upper": 0.62, "eye_lower": 1.2, "eye_h": 1.04, "eye_canthal": 0.12},
	{"eye_upper": 1.18, "eye_lower": 0.95, "eye_h": 0.96, "eye_canthal": 0.2},
	{"eye_upper": 0.9, "eye_lower_depth": 0.38, "eye_h": 0.85, "eye_w": 1.08},
	{"eye_upper": 0.84, "eye_lower": 0.85, "eye_h": 1.08, "eye_w": 0.94},
	{"eye_upper": 0.72, "eye_lower": 1.35, "eye_w": 1.13, "eye_h": 0.88, "eye_canthal": 0.06},
	{"eye_upper": 0.95, "eye_lower": 0.9, "eye_w": 0.88, "eye_canthal": 0.32},
	{"eye_upper": 0.78, "crease2": 0.8, "lid": 0.18, "eye_h": 0.94},
	{"eye_upper": 0.92, "crease2": 0.3, "eye_h": 1.08, "hooded": false},
	{"eye_upper": 0.65, "eye_canthal": 0.08, "deep": 1.22, "eye_tilt_add": 0.015},
	{"eye_upper": 1.12, "eye_w": 1.1, "eye_tilt_add": 0.018, "hood_outer": 0.2},
	{"eye_lower": 0.88, "eye_lower_depth": 0.64, "eye_h": 0.93, "under_line": 0.25},
	{"eye_lower": 1.35, "eye_lower_depth": 0.35, "eye_w": 1.03, "eye_h": 0.96},
	{"iris_scale": 1.08, "eye_upper": 0.88, "lid": 0.2, "eye_h": 0.94},
	{"iris_scale": 0.88, "eye_upper": 0.82, "eye_h": 1.1, "scleral": 0.2},
	{"epicanthic": 0.6, "eye_upper": 0.94, "eye_canthal": 0.04, "eye_h": 0.93},
	{"eye_upper": 0.68, "eye_lower": 1.4, "deep": 1.24, "eye_w": 1.05, "crease2": 0.4},
]
const ANATOMY_NOSES: Array = [
	{"nose_tip_split": 0.8, "nose_tip_width": 1.05, "bridge": 1.1},
	{"nose_tip_width": 1.24, "nose_w": 0.93, "nose_bulb": 0.55},
	{"nose_tip_width": 0.8, "nose_flare": 0.45, "alar_round": 1.2},
	{"nose_columella": 0.85, "nose_septum": 0.45, "nose_up": 0.16},
	{"bridge_w": 0.8, "nose_w": 1.12, "nose_tip_width": 0.9, "nose_flare": 0.4},
	{"bridge_w": 1.2, "nose_tip_width": 0.8, "nose_pinch": 0.35},
	{"nose_tip_width": 1.16, "nose_tip_projection": 1.25, "nose_bulb": 0.5},
	{"nostril_angle": 0.35, "nose_tip_width": 0.95, "nostril": 1.12},
	{"alar_height": 0.025, "nose_up": 0.3, "nose_len": 0.94},
	{"alar_height": -0.02, "nose_hook": 0.2, "nose_len": 1.05},
	{"bridge_low": 0.4, "nose_up": 0.15, "nose_tip_projection": 1.1},
	{"nose_bump": 0.5, "bridge": 1.12, "nose_len": 1.05, "nose_hook": 0.1},
	{"nose_tip_split": 0.3, "nose_asym": 0.22, "nose_dx_t": 0.015},
	{"nose_len": 0.89, "nose_tip_width": 1.12, "alar_round": 1.15},
	{"bridge": 1.2, "bridge_w": 0.88, "nose_w": 0.9, "nose_tip_projection": 1.15},
	{"bridge_low": 0.6, "nose_flare": 0.3, "alar_round": 1.18, "nose_tip_projection": 0.85},
]
const ANATOMY_MOUTHS: Array = [
	{"lip_lobes": 0.55, "lip_tubercle": 0.5, "bow": 1.15},
	{"lip_upper_curve": 0.78, "bow": 0.6, "mouth_w": 1.04},
	{"lip_upper_curve": 1.2, "lip_lower_curve": 0.8, "bow": 0.25, "lip_l": 1.1},
	{"lip_lobes": 0.7, "lip_upper_curve": 0.7, "lip_tubercle": -0.2},
	{"bow": 1.4, "lip_upper_curve": 1.1, "lip_l": 0.8, "lip_lobes": 0.3},
	{"bow": 0.4, "lip_tubercle": 0.65, "lip_u": 1.08},
	{"mouth_w": 1.12, "lip_upper_curve": 1.25, "lip_lower_curve": 1.2},
	{"mouth_w": 0.88, "lip_upper_curve": 0.82, "lip_lower_curve": 0.8, "lip_l": 1.08},
	{"lip_u": 1.2, "bow": 0.7, "lip_tubercle": 0.25},
	{"lip_l": 1.2, "lip_lower_curve": 0.85, "lip_lower_groove": 0.4},
	{"lip_upper_curve": 0.85, "lip_lower_curve": 0.85, "lip_lobes": 0.2},
	{"lip_u": 0.78, "lip_l": 0.85, "bow": 1.25, "lip_tubercle": 0.5},
	{"corner": 0.45, "bow": 0.7, "lip_upper_curve": 0.8},
	{"corner": -0.35, "bow": 1.2, "lip_upper_curve": 1.1, "lip_lobes": 0.35},
	{"lip_asym": 0.3, "lip_center_shift": 0.035, "lip_lobes": 0.35},
	{"bow": 1.45, "lip_lobes": 0.75, "lip_tubercle": 0.2, "philtrum": 0.6},
]
const ANATOMY_EARS: Array = [
	{"ear_helix": 1.3, "ear_width": 1.08, "ear_concha": 0.8},
	{"ear_helix": 0.7, "ear_width": 0.95, "ear_concha": 0.9},
	{"ear_concha": 1.3, "ear_antihelix": 1.15, "ear_width": 1.05},
	{"ear_concha": 0.55, "ear_antihelix": 0.75, "ear_width": 1.08},
	{"ear_height": 1.12, "ear_width": 0.95, "ear_top_full": 0.15},
	{"ear_height": 0.91, "ear_width": 1.1, "ear_top_full": 0.3},
	{"lobe": 0.65, "ear_lobe_width": 0.85, "ear_height": 0.95},
	{"lobe": 1.25, "ear_lobe_width": 1.22, "ear_height": 1.04},
	{"ear_rotate": -0.12, "ear_width": 1.04, "ear_helix": 1.1},
	{"ear_rotate": 0.05, "ear_width": 0.82, "ear_height": 1.1},
	{"ear_antihelix": 1.35, "ear_concha": 1.1, "ear_helix": 0.9},
	{"ear_tragus": 1.4, "ear_concha": 1.1, "ear_width": 1.08},
]
const ANATOMY_FACES: Array = [
	{"temple_width": 0.93, "forehead": 0.98, "jaw": 1.02},
	{"jaw_v": 0.85, "jaw": 1.08, "chin_width": 1.08},
	{"cheek_w": 1.05, "chin_width": 0.82, "cheekbone": 1.18},
	{"jaw": 1.05, "chin_sq": 1.18, "fh": 1.03, "temple_width": 0.98},
	{"forehead": 1.03, "chin_width": 1.15, "chin_sq": 1.2},
	{"fh": 0.96, "chin_len": -0.02, "jaw": 1.02},
	{"jaw_v": 1.1, "jaw": 1.06, "chin_width": 0.95},
	{"forehead": 1.06, "temple_width": 1.04, "jaw": 1.04},
	{"cheekbone": 0.85, "cheek_w": 1.02, "jaw_v": 1.08},
	{"cheek_w": 1.04, "temple_width": 0.95, "jaw": 1.03, "chin_sq": 1.12},
	{"fh": 1.05, "chin_width": 1.12, "jaw": 1.03},
	{"fh": 0.97, "temple_width": 1.05, "cheek_w": 1.03, "fat": 1.08},
]


## 1.28.5: mais olhos, narizes e bocas (índices 46+, 48+ e 42+), com sorteio próprio: quem
## ficou num tipo antigo não muda, e cerca de um rosto em quatro pega um tipo novo.
const EYE_V4 := 46
const NOSE_V4 := 48
const MOUTH_V4 := 42
const ANATOMY_EYES4: Array = [
	{"eye_w": 1.12, "eye_h": 0.86, "eye_tilt_add": 0.03, "eye_upper": 0.7, "eye_canthal": 0.18}, # Amendoado alongado de canto erguido
	{"eye_h": 1.15, "eye_w": 0.95, "eye_upper": 0.98, "eye_lower": 0.9, "scleral": 0.15}, # Redondo e aberto
	{"epicanthic": 0.9, "crease2": 0.0, "eye_h": 0.84, "eye_w": 1.06, "eye_upper": 1.05, "hooded": false}, # Pálpebra única reta
	{"hooded": true, "lid": 0.3, "deep": 1.25, "eye_h": 0.9}, # Encoberto e fundo
	{"eye_tilt_add": -0.035, "hood_outer": 0.32, "eye_upper": 0.85}, # Canto de fora caído
	{"eye_h": 0.76, "eye_w": 1.04, "lid": 0.22, "eye_upper": 0.9}, # Fresta estreita
	{"eye_h": 1.1, "lash_heavy": 0.9, "iris_scale": 1.05, "crease2": 0.6}, # Grande de cílios cheios
	{"eye_dx_add": 0.02, "eye_tilt_add": 0.025, "eye_h": 0.9}, # Afastado e puxado
	{"eye_dx_add": -0.018, "deep": 1.2, "eye_canthal": 0.22}, # Próximo e fundo
	{"eye_upper": 1.25, "eye_lower": 1.25, "eye_h": 1.04}, # Arco alto no meio
	{"under_line": 0.6, "eye_lower_depth": 0.5, "eye_lower": 0.85}, # Pálpebra de baixo marcada
	{"epicanthic": 0.45, "eye_canthal": 0.3, "eye_tilt_add": 0.012, "eye_h": 0.92}, # Prega interna e canto aberto
	{"bulge": 0.8, "scleral": 0.25, "eye_h": 1.08}, # Olho saltado de branco à mostra
	{"eye_w": 0.88, "eye_h": 0.9, "iris_scale": 0.92, "eye_canthal": 0.1}, # Pequeno e vivo
]
const ANATOMY_NOSES4: Array = [
	{"nose_tip_width": 0.78, "bridge_w": 0.85, "nose_w": 0.92, "bridge": 1.1}, # Reto de ponta fina
	{"nose_bulb": 0.8, "nose_tip_width": 1.3, "nose_w": 1.12}, # Batata larga
	{"nose_hook": 0.35, "aquiline": true, "nose_bump": 0.4, "nose_len": 1.08}, # Adunco marcado
	{"bridge_low": 0.8, "nose_w": 1.18, "nose_tip_projection": 0.8, "nose_flare": 0.5}, # Achatado de ponte baixa
	{"nose_up": 0.35, "nose_len": 0.88, "nose_tip_width": 0.95, "nose_columella": 1.0}, # Arrebitado curto
	{"nose_len": 1.1, "nose_w": 0.88, "nose_hook": 0.15, "alar_height": -0.02}, # Comprido de ponta caída
	{"nose_dx_t_add": 0.025, "nose_bump": 0.45, "bridge_w": 1.15, "nose_asym": 0.25}, # Quebrado de lutador
	{"nose_flare": 0.55, "nose_w": 1.15, "nose_len": 0.94, "alar_round": 1.25}, # Asas largas e ponta curta
	{"bridge": 1.3, "bridge_w": 0.82, "nose_tip_projection": 1.2}, # Dorso alto e fino
	{"nose_tip_split": 1.0, "nose_tip_width": 1.2}, # Ponta dupla larga
	{"nostril": 1.3, "nose_up": 0.22, "nostril_angle": 0.25}, # Narinas redondas à mostra
	{"nose_w": 0.85, "nose_len": 1.06, "nose_pinch": 0.45}, # Base estreita e comprida
	{"bridge": 1.15, "bridge_low": 0.0, "nose_bump": 0.0, "nose_tip_projection": 1.05, "nose_len": 1.04}, # Grego reto
	{"nose_bulb": 0.6, "nose_hook": 0.2, "nose_tip_width": 1.15, "alar_height": -0.015}, # Carnudo de ponta caída
]
const ANATOMY_MOUTHS4: Array = [
	{"lip_u": 1.2, "lip_l": 1.2, "bow": 1.3, "lip_tubercle": 0.5}, # Carnuda de arco alto
	{"lip_u": 0.75, "lip_l": 0.8, "mouth_w": 1.1, "bow": 0.4}, # Fina e larga
	{"lip_u": 0.75, "lip_l": 1.3, "lip_lower_curve": 0.8}, # Superior fino e inferior cheio
	{"lip_u": 1.3, "lip_l": 0.9, "lip_tubercle": 0.4}, # Superior proeminente
	{"mouth_w": 0.86, "lip_upper_curve": 0.8, "lip_lower_curve": 0.75, "lip_l": 1.1}, # Pequena e redonda
	{"corner_add": -0.25, "bow": 0.8, "lip_l": 1.05}, # Cantos para baixo
	{"bow": 0.2, "lip_upper_curve": 1.2, "mouth_w": 1.08}, # Larga de arco plano
	{"lip_lower_groove": 0.7, "lip_l": 1.15}, # Inferior com sulco
	{"bow": 1.5, "lip_lobes": 0.8, "lip_tubercle": 0.6, "mouth_w": 0.92}, # Coração cheio
	{"lip_asym": 0.4, "lip_center_shift": 0.04, "corner_add": 0.08}, # Torta para um lado
	{"mouth_w": 1.15, "lip_u": 1.15, "lip_l": 1.2}, # Larga e carnuda
	{"philtrum": 0.9, "bow": 1.2, "lip_u": 0.95}, # Filtro fundo
	{"lip_u": 0.7, "lip_l": 0.75, "bow": 0.15, "lip_lobes": 0.0}, # Linha reta fina
	{"lip_l": 1.25, "lip_lower_curve": 0.7, "corner_add": -0.1}, # Lábio de baixo caído
]


static func _anatomy_type4(seed_h: int, first: int, count: int, current: int, chosen: bool) -> int:
	if chosen:
		return current
	var r := RandomNumberGenerator.new()
	r.seed = seed_h
	return first + r.randi_range(0, count - 1) if r.randf() < 0.25 else current


static func _anatomy_type(seed_h: int, first: int, count: int, current: int, chosen: bool) -> int:
	if chosen:
		return current
	var r := RandomNumberGenerator.new()
	r.seed = seed_h
	# Sorteio separado e mesma chance em todos os grupos; as proporções naturais
	# continuam vindo da pessoa. Não muda cabelo, tom de pele ou expressão.
	return first + r.randi_range(0, count - 1) if r.randf() < 0.32 else current


static func _traits(f: Dictionary, traits: Dictionary) -> void:
	for key: String in traits:
		var value: Variant = traits[key]
		if key.ends_with("_add"):
			var target := key.left(-4)
			f[target] = float(f.get(target, 0.0)) + float(value)
		elif value is bool:
			f[key] = value
		else:
			f[key] = float(f[key]) * float(value) if f.has(key) else value


static func _anatomy_details(f: Dictionary, seed_value: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "anatomia"])
	# Medidas independentes, estáveis durante o envelhecimento. Cada orelha tem
	# cartilagem e cada olho tem um arco próprio, mesmo dentro do mesmo tipo.
	for measure: String in ["eye_upper", "eye_lower", "iris_scale", "ear_width", "ear_height", "ear_helix", "ear_antihelix", "ear_concha", "ear_tragus", "nose_tip_width", "nose_tip_projection", "alar_round", "lip_upper_curve", "lip_lower_curve", "chin_width", "temple_width"]:
		var base := 0.78 if measure == "eye_upper" else (1.15 if measure == "eye_lower" else 1.0)
		f[measure] = float(f.get(measure, base)) * r.randf_range(0.94, 1.06)
	f["ear_rotate"] = float(f.get("ear_rotate", 0.0)) + r.randf_range(-0.045, 0.045)
	f["eye_canthal"] = float(f.get("eye_canthal", 0.12)) * r.randf_range(0.8, 1.2)
	f["nose_asym"] = float(f.get("nose_asym", 0.0)) + r.randf_range(-0.07, 0.07)
	f["lip_lobes"] = float(f.get("lip_lobes", 0.2)) * r.randf_range(0.8, 1.2)


static func _eye_v2(f: Dictionary, t: int) -> void:
	match t:
		22: # pálpebra dupla marcada
			f["crease2"] = 1.0
			f["eye_h"] = float(f["eye_h"]) * 1.05
		23: # prega no canto interno
			f["epicanthic"] = 1.0
			f["eye_h"] = float(f["eye_h"]) * 0.9
			f["eye_tilt"] = float(f["eye_tilt"]) + 0.02
		24: # olheira funda
			f["under_line"] = 1.0
			f["deep"] = float(f["deep"]) * 1.15
		25: # branco embaixo da íris
			f["scleral"] = 1.0
			f["eye_h"] = float(f["eye_h"]) * 1.05
		26: # cílios marcados
			f["lash_heavy"] = 1.0
		27: # canto de fora encoberto
			f["hood_outer"] = 1.0
			f["hooded"] = true
		28: # fundo e marcado
			f["deep"] = float(f["deep"]) * 1.4
			f["under_line"] = 0.6
			f["crease2"] = 0.5
		29: # amendoado puxado
			f["eye_w"] = float(f["eye_w"]) * 1.06
			f["eye_h"] = float(f["eye_h"]) * 0.9
			f["eye_tilt"] = float(f["eye_tilt"]) + 0.03
			f["epicanthic"] = 0.4


## Narizes novos.
static func _nose_v2(f: Dictionary, t: int) -> void:
	match t:
		24: # ponta bulbosa
			f["nose_bulb"] = 0.85
			f["nose_tip"] = float(f["nose_tip"]) * 1.2
		25: # narinas à mostra
			f["nose_septum"] = 1.0
			f["nose_up"] = 0.45
			f["nose_len"] = float(f["nose_len"]) * 0.9
		26: # ponta afilada
			f["nose_pinch"] = 0.9
			f["nose_w"] = float(f["nose_w"]) * 0.9
			f["nose_tip"] = float(f["nose_tip"]) * 0.8
		27: # asas abertas
			f["nose_flare"] = 1.0
			f["nose_w"] = float(f["nose_w"]) * 1.12
			f["nostril"] = 1.25
		28: # ponte baixa
			f["bridge_low"] = 0.9
			f["bridge"] = float(f["bridge"]) * 0.6
			f["nose_w"] = float(f["nose_w"]) * 1.06
		29: # dorso com calombo
			f["nose_bump"] = 1.0
			f["aquiline"] = true
		30: # de boxeador: achatado, largo e um pouco torto
			f["bridge"] = float(f["bridge"]) * 0.6
			f["nose_flare"] = 0.6
			f["nose_bump"] = 0.4
			f["nose_w"] = float(f["nose_w"]) * 1.12
			f["nose_dx_t"] = 0.03 if int(f["texture_seed"]) % 2 == 0 else -0.03
		31: # arrebitado fino
			f["nose_up"] = 0.4
			f["nose_pinch"] = 0.6
			f["nose_w"] = float(f["nose_w"]) * 0.88


## Bocas novas.
static func _mouth_v2(f: Dictionary, t: int) -> void:
	match t:
		18: # filtro marcado
			f["philtrum"] = 1.0
			f["bow"] = maxf(float(f["bow"]), 1.2)
		19: # contorno definido
			f["lip_line"] = 1.0
		20: # beicinho
			f["pout"] = 1.0
			f["lip_l"] = float(f["lip_l"]) * 1.15
		21: # assimétrica
			f["lip_asym"] = 0.7 if int(f["texture_seed"]) % 2 == 0 else -0.7
		22: # larga e cheia
			f["mouth_w"] = float(f["mouth_w"]) * 1.1
			f["lip_u"] = float(f["lip_u"]) * 1.12
			f["lip_l"] = float(f["lip_l"]) * 1.12
		23: # pequena e fina
			f["mouth_w"] = float(f["mouth_w"]) * 0.86
			f["lip_u"] = float(f["lip_u"]) * 0.8
			f["lip_l"] = float(f["lip_l"]) * 0.85
		24: # reta e cheia embaixo
			f["bow"] = 0.15
			f["lip_l"] = float(f["lip_l"]) * 1.2
		25: # cantos marcados
			f["corner_lines"] = 1.0


static func _apply_beauty(f: Dictionary, beauty: float, r: RandomNumberGenerator) -> void:
	var ugly := 1.0 - beauty
	var bad := smoothstep(0.45, 1.0, ugly) # só os realmente feios ganham defeitos marcantes
	var good := smoothstep(0.55, 1.0, beauty)
	f["eye_h"] = float(f["eye_h"]) * lerpf(0.76, 1.0, smoothstep(0.0, 0.5, beauty)) * (1.0 + good * 0.1)
	f["eye_w"] = float(f["eye_w"]) * lerpf(0.88, 1.0, smoothstep(0.0, 0.5, beauty)) * (1.0 + good * 0.04)
	f["eye_dx"] = clampf(float(f["eye_dx"]) + bad * (0.025 if r.randf() < 0.5 else -0.025), 0.38, 0.5)
	f["nose_w"] = float(f["nose_w"]) * (1.0 + bad * 0.22) * (1.0 - good * 0.1)
	f["nose_len"] = float(f["nose_len"]) * (1.0 + bad * 0.07) * (1.0 - good * 0.04)
	f["nose_tip"] = float(f["nose_tip"]) * (1.0 + bad * 0.15)
	f["nose_dx"] = r.randf_range(0.02, 0.05) * bad * (1.0 if r.randf() < 0.5 else -1.0) if r.randf() < 0.6 else 0.0
	f["lip_u"] = float(f["lip_u"]) * (1.0 - bad * 0.15) * (1.0 + good * 0.15)
	f["lip_l"] = float(f["lip_l"]) * (1.0 - bad * 0.12) * (1.0 + good * 0.12)
	f["brow_gap"] = float(f["brow_gap"]) - bad * 0.02 + good * 0.01
	f["mouth_w"] = float(f["mouth_w"]) * lerpf(r.randf_range(0.85, 1.12), 1.0, beauty)
	f["cheekbone"] = float(f["cheekbone"]) * lerpf(0.7, 1.3, beauty)
	f["chin_sq"] = float(f["chin_sq"]) + good * 0.3
	f["jaw_v"] = float(f["jaw_v"]) - beauty * 0.04
	f["jaw"] = float(f["jaw"]) - bad * r.randf_range(0.0, 0.05) if r.randf() < 0.5 else float(f["jaw"])
	f["fat"] = clampf(float(f["fat"]) * (1.0 - good * 0.6) + bad * r.randf_range(0.02, 0.12), 0.0, 1.0)
	f["ear_out"] = clampf(float(f["ear_out"]) * (1.0 - good * 0.7) + bad * r.randf_range(0.1, 0.5), 0.0, 1.0)
	f["ear"] = float(f["ear"]) * lerpf(1.0, 1.06, bad)
	f["brow_dens"] = clampf(float(f["brow_dens"]) * lerpf(0.85, 1.1, beauty), 0.4, 1.0)
	if bad > 0.3 and r.randf() < 0.04:
		f["unibrow"] = true
	f["blemish"] = bad * r.randf_range(0.4, 1.0) if r.randf() < 0.75 else 0.0
	f["dark_circles"] = ugly * r.randf_range(0.1, 0.5) * (1.0 - good)
	f["rosy"] = float(f["rosy"]) * (1.0 + bad * 0.6)
	f["deep"] = float(f["deep"]) * lerpf(1.2, 1.0, beauty)
	# Os muito bonitos: simetria quase perfeita, olhos um pouco puxados para cima, nariz reto,
	# pele limpa. Os muito feios: olhos desiguais, boca torta, queixo fraco ou exagerado.
	f["asym"] = float(f["asym"]) * (1.0 - good * 0.85)
	f["eye_tilt"] = float(f["eye_tilt"]) + good * 0.012
	f["skin_clear"] = good
	if good > 0.3:
		f["nose_dx"] = 0.0
		f["brow_messy"] = 0.0
	f["eye_uneven"] = bad * r.randf_range(0.15, 0.5) if r.randf() < 0.7 else 0.0
	f["mouth_tilt"] = bad * r.randf_range(-0.5, 0.5)
	if bad > 0.3:
		f["chin_len"] = float(f.get("chin_len", 0.0)) + (bad * r.randf_range(-0.035, 0.035))
		f["cheekbone"] = float(f["cheekbone"]) * (1.0 - bad * 0.3)


## Pesos dos penteados para uma pessoa (etnia + textura + idade).
## Frequência real entre jogadores profissionais: cortes chamativos (moicano, descolorido, mullet,
## tigela, desenhos...) são raros (~3-4% no total) e cabelo longo/coque é minoria (~5%).
const FLASHY_STYLE_NAMES := ["Moicano", "Nevou (descolorido)", "Espetado descolorido", "Descolorido com desenho",
	"Moicano espetado", "Moicano trançado", "Moicano de dreads", "Moicano cacheado", "Mullet", "Mullet com degradê",
	"Mullet cacheado", "Tigela", "Samurai", "High top", "Black power alto", "Dois puffs", "Afro puff", "Espetado com gel",
	"Máquina com desenho", "Cachos com luzes", "Chanel", "Faux hawk", "Sidecut", "Nagô em zigue-zague", "Arrepiado",
	"Moicano desfiado", "Black power redondo", "High top navalhado", "Afro puff com degradê", "Frohawk", "Nagô em zigue-zague com degradê",
	"High top cacheado com pontas descoloridas", "Moicano com pontas descoloridas",
	"Meia-lua na franja", "Topete descolorido com laterais escuras", "Cachinhos descoloridos no alto", "Crespo descolorido no alto",
	"Tranças nagô descoloridas", "Twists tingidos de vermelho", "Espetado com luzes", "Moicano descolorido",
	"Moicano com desenhos laterais", "Crista alta", "Afro gigante loiro", "Black power gigante", "Cachos armados gigantes",
	"Rabinho trançado na nuca", "Moicano tingido de azul", "Listra tingida de vermelho no meio", "Esponja descolorida",
	"Tufinhos trançados tingidos de verde", "Black power com costeletas longas", "Dreads com faixa", "Cacheado longo com faixa",
	"Coque samurai cacheado", "Nagô com risco lateral"]
const LONG_STYLE_NAMES := ["Longo", "Coque", "Rabo de cavalo", "Surfista", "Cacheado longo", "Meio preso",
	"Longo para trás", "Longo ondulado", "Coque baixo", "Longo com franja", "Coque com undercut",
	"Undercut com coque baixo", "Coque alto com degradê", "Cacheado longo com franja", "Flow para trás",
	"Coque baixo com degradê", "Longo solto repartido", "Longo liso molhado para trás",
	"Dreads longos volumosos", "Longo com faixa", "Preso para trás com mechas soltas", "Longo ondulado atrás das orelhas",
	"Ondulado preso em coque baixo", "Cortina anos 90", "Liso na altura do ombro"]
static var _afro_flags := PackedByteArray()


## Penteado típico de cabelo crespo (ver AFRO_STYLE_WORDS).
static func is_afro_style(i: int) -> bool:
	if _afro_flags.size() != HAIR_STYLES.size():
		_afro_flags.resize(HAIR_STYLES.size())
		for k in HAIR_STYLES.size():
			var n := HAIR_STYLES[k].to_lower()
			_afro_flags[k] = 0
			for w in AFRO_STYLE_WORDS:
				if n.find(w) >= 0:
					_afro_flags[k] = 1
					break
	return i >= 0 and i < _afro_flags.size() and _afro_flags[i] == 1


static var _style_mult := PackedFloat32Array()
## Quantos penteados e barbas existiam antes do sorteio à parte (não mudar).
const HS_V1 := 211
const BD_V1 := 141
# Limites históricos fixos para preservar o fluxo local mesmo se a vitrine "Novos" avançar.
const HS_V24 := 416
const BD_V24 := 260
## Primeiro corte e primeira barba da leva de 2026/27 (tools/cortes/catalogo.py).
const HS_V27 := 448
const BD_V27 := 276


## Troca a escolha por um estilo acrescentado depois (índice >= first) com a chance que o peso
## deles representa no total. Usa um sorteio próprio para não mexer nos outros traços do rosto.
static func _newer_pick(seed_h: int, weights: Array, first: int, current: int) -> int:
	if weights.size() <= first:
		return current
	var total := 0.0
	var newer := 0.0
	for i in weights.size():
		total += float(weights[i])
		if i >= first:
			newer += float(weights[i])
	if newer <= 0.0 or total <= 0.0:
		return current
	var r := RandomNumberGenerator.new()
	r.seed = seed_h
	if r.randf() >= newer / total:
		return current
	var idx := RngUtil.weighted_index(r, weights.slice(first))
	return current if idx < 0 else first + idx


## 1.48.0: cortes que quase ninguém usa hoje ou que ficam feios no desenho saem quase todo do
## sorteio (continuam no editor de visual e em quem já tinha). Peso multiplicado pelo valor.
const RARE_STYLE_MULT := {
	H_BOWL: 0.15, H_FRINGE: 0.45, H_HIGHTOP: 0.3, 167: 0.3, H_TWO_PUFFS: 0.2, 207: 0.15, 206: 0.25,
	H_FROSTED: 0.35, H_SPIKY_HAWK: 0.35, H_DREAD_HAWK: 0.35, 178: 0.3, H_BOB: 0.35, H_MOHAWK: 0.5,
	H_BRAID_HAWK: 0.4, H_CURLY_MOHAWK: 0.5, 194: 0.4, 195: 0.5, 196: 0.5, 188: 0.4, 203: 0.4,
	H_GEL_SPIKES: 0.5, H_SPIKY: 0.6, H_MULLET: 0.6, H_CURLY_MULLET: 0.6, H_POMPADOUR: 0.6, H_BUZZ_DESIGN: 0.6,
}
## E os cortes de barbearia mais pedidos hoje (com degradê, curtos e texturizados) aparecem mais.
const COMMON_STYLE_MULT := {
	H_CROP: 1.3, H_TEXT_FRINGE: 1.3, H_TEXT_QUIFF: 1.2, H_SKIN_FADE: 1.2, H_FADE_PART: 1.2, H_CURLY_FADE: 1.3,
	H_CURLY_TAPER: 1.3, H_WAVES_FADE: 1.2, 120: 1.2, 130: 1.2, 161: 1.3, 164: 1.2, 213: 1.2, 216: 1.2,
}


static func _style_realism() -> PackedFloat32Array:
	if _style_mult.size() == HAIR_STYLES.size():
		return _style_mult
	var m := PackedFloat32Array()
	m.resize(HAIR_STYLES.size())
	for i in HAIR_STYLES.size():
		var n: String = HAIR_STYLES[i]
		m[i] = 0.3 if n in FLASHY_STYLE_NAMES else (0.6 if n in LONG_STYLE_NAMES else 1.0)
		m[i] *= float(RARE_STYLE_MULT.get(i, 1.0)) * float(COMMON_STYLE_MULT.get(i, 1.0))
	_style_mult = m
	return m


## Cortes curtos comuns (os que mais se repetiam no elenco).
const PLAIN_SHORT := [H_BUZZ, H_SHORT, H_CREW, H_CROP, H_BUZZ_FADE, H_SKIN_FADE, H_TAPER, H_BUZZ_HIGH, H_CAESAR,
	130, 133, 163] # 1.27: degradê baixo, raspado rente e máquina 1 com contorno
## Rosto limpo e barba por fazer; e as barbas de verdade, bem aparadas, que mais se veem no MMA.
const BEARD_PLAIN := [B_NONE, B_STUBBLE, B_WISPY, B_PEACH, B_PATCHY]
const BEARD_GROWN := [B_SHORT, B_FULL, B_BOXED, B_MEDIUM, B_TRIMMED, B_SQUARE, B_ROUNDED, B_SHORT_SHARP, B_LINE_CUT,
	B_HEAVY_STUBBLE, B_DENSE_STUBBLE, B_WEEK, B_FADED, B_GOATEE, B_VANDYKE, B_CHINSTRAP, B_LUMBERJACK, B_HOLLYWOOD, 211, 214, 215, 218, 219, 221, 226, 227, 229, 230, 231, 244, 247, 248, 249, 251, 252, 254]


## Quem usa cada família dos cortes de 2026/27: antes dos 24 anos, até os 31, até os 39 e depois.
const TREND_AGE := {"franja": [1.7, 1.1, 0.3, 0.05], "mullet": [1.6, 1.2, 0.4, 0.15], "moicano": [1.4, 1.1, 0.35, 0.1], "crop": [1.6, 1.3, 0.7, 0.35],
	"cacho": [1.5, 1.2, 0.7, 0.4], "flow": [1.2, 1.1, 0.6, 0.3], "medio": [1.2, 1.1, 0.6, 0.35], "topete": [1.3, 1.2, 0.8, 0.45], "twist": [1.6, 1.2, 0.5, 0.25],
	"tranca": [1.5, 1.3, 0.7, 0.35], "locs": [1.2, 1.2, 0.9, 0.5], "afro": [1.4, 1.2, 0.8, 0.5], "longo": [0.8, 1.0, 0.8, 0.5], "preso": [0.9, 1.1, 0.9, 0.5],
	"repartido": [1.5, 1.1, 0.4, 0.15], "raspado": [1.1, 1.2, 1.4, 1.7], "militar": [1.0, 1.1, 1.3, 1.5], "curto": [0.9, 1.1, 1.5, 1.9],
	"social": [0.8, 1.1, 1.5, 1.9], "para tras": [0.8, 1.1, 1.4, 1.5]}
## Cortes com endereço: palavra do nome, onde ele é comum e o peso fora dali.
const TREND_PLACE := [
	["Edgar", {E_LAT: 3.2, E_AND: 2.2, E_MIX: 1.5}, 0.45],
	["two block", {E_EAS: 4.0, E_SEA: 2.2, E_CAS: 1.3}, 0.25],
	["Two block", {E_EAS: 4.0, E_SEA: 2.2, E_CAS: 1.3}, 0.25],
	["Tigela", {E_EAS: 1.8, E_LAT: 1.3, E_AND: 1.3}, 0.4],
	["Permanente", {E_EAS: 2.6, E_SEA: 1.8, E_LAT: 1.2, E_CEL: 1.3}, 0.5],
	["viking", {E_NOR: 3.0, E_CEL: 2.0, E_SLV: 1.5}, 0.25],
	["australiano", {E_CEL: 1.8, E_NOR: 1.5, E_PAC: 1.6}, 0.8],
	["peaky", {E_CEL: 2.2, E_NOR: 1.4, E_EUR: 1.3}, 0.8],
	["Buzz", {E_SLV: 1.5, E_CAU: 1.6, E_CAS: 1.5, E_BAL: 1.4, E_AFR: 1.3, E_NIL: 1.5}, 1.0],
	["High and tight", {E_SLV: 1.5, E_CAU: 1.4, E_EUR: 1.3}, 0.9],
	["Para trás", {E_ARB: 1.7, E_MED: 1.7, E_CAU: 1.5, E_NAF: 1.4, E_BAL: 1.5, E_SAS: 1.4}, 1.0],
]
static var _trends := {}
static var _trend_lock := Mutex.new()


## Peso de cada corte de 2026/27 para esta gente e esta idade (as famílias são as de GroomCatalog).
static func _trend(e: int, age: int) -> PackedFloat32Array:
	var phase := 0 if age < 24 else (1 if age < 32 else (2 if age < 40 else 3))
	var key := e * 4 + phase
	_trend_lock.lock()
	if not _trends.has(key):
		var m := PackedFloat32Array()
		m.resize(HAIR_STYLES.size() - HS_V27)
		for i in m.size():
			var id := i + HS_V27
			var k := float((TREND_AGE.get(GroomCatalog.hair(id).familia, [1.0, 1.0, 1.0, 1.0]) as Array)[phase])
			for place: Array in TREND_PLACE:
				if HAIR_STYLES[id].contains(place[0]):
					k *= float((place[1] as Dictionary).get(e, place[2]))
					break
			m[i] = 1.35 * k * (AFRO_STYLE_KEEP[e] if is_afro_style(id) and GroomCatalog.hair(id).fio == "crespo" else 1.0)
		_trends[key] = m
	var out: PackedFloat32Array = _trends[key]
	_trend_lock.unlock()
	return out


static var _style_kept := {}


## Pesos do sorteio do cabelo. Só mudam em seis idades: a conta das seiscentas linhas é feita uma vez para cada grupo.
static func _style_weights(e: int, tex: int, age: int) -> Array:
	var phase := int(age >= 22) + int(age >= 24) + int(age >= 30) + int(age >= 32) + int(age >= 40)
	var key := (e * 4 + tex) * 6 + phase
	_trend_lock.lock()
	var kept: Variant = _style_kept.get(key)
	_trend_lock.unlock()
	if kept == null:
		kept = _weigh_styles(e, tex, age)
		_trend_lock.lock()
		_style_kept[key] = kept
		_trend_lock.unlock()
	return (kept as Array).duplicate()


static func _weigh_styles(e: int, tex: int, age: int) -> Array:
	var sw: Array = []
	var real := _style_realism()
	var trend := _trend(e, age)
	for i in HAIR_STYLES.size():
		var w: float = float((STYLE_TEX_W[i] as Array)[tex]) * (real[i] if i < HS_V27 else trend[i - HS_V27])
		sw.append(w)
	if e == E_EAS or e == E_SEA or e == E_CAS:
		for i in [H_FRINGE, H_SPIKY, H_MIDPART, H_BOWL, H_CROP, H_TEXT_FRINGE, H_LONG_SIDE_FRINGE, H_CURTAIN, H_LONG_FRINGE, H_BOB]:
			sw[i] = float(sw[i]) * (2.0 if e != E_CAS else 1.4)
		# Franja vírgula e permanente: cortes do leste asiático
		for i in [H_COMMA, H_KPERM]:
			sw[i] = float(sw[i]) * (3.0 if e == E_EAS else 1.6)
	else:
		for i in [H_COMMA, H_KPERM]:
			sw[i] = float(sw[i]) * 0.35
	if e == E_PAC or e == E_MEL:
		for i in [H_LONG_CURLY, H_BUN, H_TOPKNOT, H_CURLY]:
			sw[i] = float(sw[i]) * 2.0
	if e in [E_ARB, E_MED, E_SAS, E_CAU, E_NAF, E_BAL]:
		for i in [H_SLICK, H_FADE, H_UNDERCUT, H_WAVY_BACK, H_WET_BACK, H_IVY]:
			sw[i] = float(sw[i]) * 1.5
	if e in [E_SLV, E_BAL, E_CAU]:
		# Leste europeu, Bálcãs e Cáucaso: máquina, militar e curto batido são a regra no futebol
		for i in [H_BUZZ, H_CREW, H_SHORT, H_BUZZ_FADE, H_SKIN_FADE, H_CAESAR]:
			sw[i] = float(sw[i]) * 1.4
	if age >= 30:
		sw[253] = float(sw[253]) * 2.2
	else:
		sw[253] = float(sw[253]) * 0.4
	if age >= 32:
		for i in [H_MOHAWK, H_HIGHTOP, H_BRAIDS, H_TWISTS, H_SPIKY, H_BOWL, H_TOPKNOT, H_MULLET, H_EDGAR,
				H_BLEACHED, H_FADE_MULLET, H_FAUX_HAWK, H_CURLY_FRINGE, H_GEL_SPIKES, H_BRAID_HAWK, H_SIDECUT,
				H_DREAD_HAWK, H_FROSTED, H_AFRO_PUFF, H_SPONGE, H_ZIGZAG_ROWS, H_TEXT_FRINGE, H_SPIKY_HAWK, H_BIG_AFRO,
				H_LONG_TWISTS, H_BLEACH_DESIGN, H_TWO_PUFFS, H_CURLY_MULLET]:
			sw[i] = float(sw[i]) * 0.35
		for i in [H_SHORT, H_PART, H_CREW, H_BUZZ, H_BALD, H_IVY, H_CAESAR, H_CLASSIC]:
			sw[i] = float(sw[i]) * 1.5
		sw[H_COMB_OVER] = float(sw[H_COMB_OVER]) * 2.5
	else:
		sw[H_COMB_OVER] = float(sw[H_COMB_OVER]) * 0.15
		sw[H_CLASSIC] = float(sw[H_CLASSIC]) * 0.5
	if age < 24:
		for i in [H_FADE, H_CROP, H_FADE_PART, H_UNDERCUT, H_TWISTS, H_MULLET, H_EDGAR, H_CURLY_FADE, H_FADE_MULLET,
				H_CURLY_FRINGE, H_BLEACHED, H_TEXT_FRINGE, H_FROSTED, H_SPONGE, H_TEXT_QUIFF, H_BLOWOUT, H_TWIST_OUT,
				H_SKIN_FADE, H_CURTAIN, H_BLEACH_DESIGN, H_AFRO_PART, H_FREEFORM_FADE, H_WAVES_FADE, H_QUIFF_BURST,
				H_WOLF, H_SKIN_QUIFF]:
			sw[i] = float(sw[i]) * 1.4
		sw[H_BALD] = float(sw[H_BALD]) * (0.1 if age < 22 else 0.3)
	return sw


## Barbas: no futebol real a maioria tem rosto limpo, barba por fazer ou barba curta/cheia bem
## aparada; bigodão, costeleta, barba longa e desenhos exóticos são raros (<5% somados).
static var _beard_mult := PackedFloat32Array()


static func _beard_realism() -> PackedFloat32Array:
	if _beard_mult.size() == BEARDS.size():
		return _beard_mult
	var m := PackedFloat32Array()
	m.resize(BEARDS.size())
	var plain := [B_NONE, B_WISPY, B_PEACH, B_STUBBLE, B_HEAVY_STUBBLE, B_DENSE_STUBBLE, B_WEEK, B_FADED, B_PATCHY]
	var beards := [B_SHORT, B_FULL, B_BOXED, B_MEDIUM, B_TRIMMED, B_SQUARE, B_ROUNDED, B_SHORT_SHARP, B_LINE_CUT]
	var classic := [B_GOATEE, B_MUSTACHE, B_VANDYKE, B_CHINSTRAP, B_SOUL, B_CIRCLE, B_BALBO, B_ANCHOR]
	plain.append_array([80, 81, 86, 93, 94, 100])
	plain.append_array([111, 113, 117, 119])
	beards.append_array([82, 83, 84, 85, 92, 96, 101, 103])
	beards.append_array([107, 108, 109, 115, 116])
	beards.append_array([120])
	beards.append_array([121, 122, 125, 138, 139])
	classic.append_array([124, 126, 127, 129])
	classic.append_array([87, 88, 89, 90, 99, 102])
	classic.append_array([104, 105, 106, 110, 112, 114, 118])
	plain.append_array([142, 147])
	beards.append_array([141, 143, 144, 148, 156])
	classic.append_array([145, 146])
	plain.append_array([152])
	beards.append_array([149, 151, 154])
	classic.append_array([150, 153, 155, 157])
	beards.append_array([158, 159, 160, 162, 163, 164])
	beards.append_array([165, 166, 168, 175, 176, 178, 179, 180, 181, 183, 184]) # 1.41.0
	plain.append_array([167, 169, 170, 205, 206, 207, 223, 224, 235, 236, 237, 238, 260, 261, 262])
	beards.append_array([214, 215, 216, 217, 218, 219, 220, 221, 222, 227, 228, 229, 230, 231, 232, 233, 234])
	beards.append_array([247, 248, 249, 250, 251, 252, 253, 254, 255, 256, 257, 258, 259, 267, 268, 269, 270, 271, 272, 273, 274, 275])
	classic.append_array([208, 209, 210, 211, 212, 213, 225, 226, 239, 240, 241, 242, 243, 244, 245, 246, 263, 264, 265, 266])
	classic.append_array([161])
	for i in BEARDS.size():
		if i in plain:
			m[i] = 1.0
		elif i in beards:
			m[i] = 1.5
		elif i >= BD_V27:
			m[i] = float({"limpo": 1.0, "por fazer": 1.0, "barba": 1.5, "costeleta": 0.3}.get(GroomCatalog.beard(i).familia, 0.7))
		elif i in classic:
			m[i] = 0.6 # 1.41.0: cavanhaque e bigode sozinhos são minoria no UFC (era 0,9)
		else:
			m[i] = 0.18
		# 1.48.0: ferradura, Fu Manchu, guidão e cavanhaque fechado são raros e ficam duros no desenho
		if i in [B_HORSESHOE, B_FU_MANCHU, B_HANDLEBAR, 70, 39, 63, 64, 73, B_CIRCLE, 23]:
			m[i] *= 0.4
	_beard_mult = m
	return m


static func skin_at(v: float) -> Color:
	if v < 0.0:
		return SKIN_PORCELAIN.lerp(SKIN_COLORS[0], clampf(v + 1.0, 0.0, 1.0))
	var i := clampi(int(floor(v)), 0, SKIN_COLORS.size() - 1)
	var j := mini(i + 1, SKIN_COLORS.size() - 1)
	return SKIN_COLORS[i].lerp(SKIN_COLORS[j], clampf(v - i, 0.0, 1.0))
