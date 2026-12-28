class_name AthleteEditor
extends RefCounted
## As fichas ficam em PlayerLooks. O estúdio só vê cópias fechadas do rascunho
## para que os controles não alterem uma malha em montagem na outra thread.
const CUTS := {
	"raspado":"Raspado", "maquina":"Máquina", "degrade":"Degradê", "curto1":"Curto", "curto2":"Social",
	"curto3":"Franja", "cortina":"Franja cortina", "moicano":"Moicano", "curto4":"Curto alto", "topete":"Topete", "pixie":"Pixie", "baguncado":"Desfiado",
	"ondulado":"Ondulado", "mullet":"Mullet", "repicado":"Wolf cut", "surf":"Ondas de praia", "cacheado":"Cacheado", "crespo_curto":"Crespo curto", "crespo_alto":"Crespo alto",
	"afro":"Afro", "crespo_fade":"Crespo degradê", "halo":"Afro arredondado", "nago":"Nagô", "nago_longo":"Nagô em ondas", "chanel":"Chanel", "chanel2":"Chanel curvo", "bob_ondas":"Chanel ondulado",
	"longo":"Longo", "rabo":"Rabo baixo", "rabo_alto":"Rabo alto", "coque":"Coque alto", "coque2":"Coque baixo",
	"rabos_duplos":"Rabos duplos", "coques_duplos":"Coques duplos", "trancas_duplas":"Tranças duplas",
	"crop":"Crop texturizado", "pompa":"Pompadour", "burst":"Burst fade", "franja_cacheada":"Franja cacheada", "lob":"Long bob", "bixie":"Bixie",
	"tranca":"Trança", "tranca2":"Trança lisa", "careca":"Sem cabelo",
	"ivy":"Risca lateral", "topo_plano":"Topo plano", "afro_lateral":"Afro lateral", "frances":"Franja reta", "quiff":"Topete solto",
	"cachos_laterais":"Cachos laterais", "chanel_a":"Chanel em A", "shag":"Shag", "camadas":"Camadas", "coque_leque":"Coque leque",
	"taper_baixo":"Taper baixo", "risca_curva":"Risca curva", "franja_partida":"Franja partida", "afro_taper":"Afro taper",
	"cachos_moicano":"Moicano cacheado", "bob_curto":"Bob curto", "ondas_longas":"Ondas longas", "coque_no":"Coque nó",
	"rabo_longo":"Rabo longo", "rabo_gomos":"Rabo em gomos", "tranca_longa":"Trança longa", "trancas_boxe":"Tranças de boxe"
}
const BEARDS := {"":"Sem barba", "por_fazer":"Por fazer", "curta":"Curta", "cheia":"Cheia", "longa":"Longa",
	"bigode":"Bigode", "cavanhaque":"Cavanhaque", "queixo":"Queixo", "costeleta":"Costeletas", "sem_bigode":"Sem bigode",
	"chevron":"Bigode chevron", "balbo":"Balbo", "ancora":"Âncora", "caixa":"Quadrada curta", "italiana":"Italiana em degradê",
	"lapis":"Bigode lápis", "ferradura":"Ferradura", "mosca":"Mosca", "van_dyke":"Van Dyke",
	"maxilar":"Maxilar", "costeleta_larga":"Costeleta larga", "pontuda":"Em ponta", "lenhador":"Lenhador",
	"degrade_curto":"Degradê curto", "barba_circular":"Circular", "verdi":"Verdi", "bigode_fino":"Bigode fino", "queixo_marcado":"Queixo marcado"}
const FABRIC := {-1:"Justo", 0:"Normal", 1:"Solto"}
const HAIR := {"#100e0d":"Preto", "#1b1613":"Ébano", "#26180f":"Café", "#33231d":"Cacau", "#493327":"Noz",
	"#57372b":"Chocolate", "#6b503f":"Castanho claro", "#766454":"Taupe", "#94734a":"Loiro avelã",
	"#a18e73":"Loiro cinza", "#bd9c68":"Trigo", "#dbba88":"Dourado", "#402a20":"Castanho", "#67402c":"Avelã", "#814028":"Acaju",
	"#813725":"Ruivo escuro", "#a94f26":"Cobre", "#a84a22":"Acobreado", "#bc5126":"Cobre intenso", "#c86d33":"Gengibre", "#dc8a48":"Ruivo dourado", "#d49968":"Loiro ruivo", "#b68c58":"Mel", "#dcc48e":"Loiro", "#eddabe":"Platinado", "#80756b":"Grisalho",
	"#c2bdb5":"Prata", "#ddb395":"Loiro rosé", "#7d2636":"Bordô", "#643548":"Ameixa",
	"#584372":"Violeta", "#303e64":"Azul-noite", "#146160":"Petróleo", "#d7738c":"Rosa",
	"#211f29":"Grafite", "#64503e":"Castanho frio", "#9e633e":"Canela", "#c7a67f":"Loiro escuro",
	"#acabad":"Cinza gelo", "#512723":"Mogno", "#412733":"Amora", "#2d554a":"Verde-musgo"}
const STREAKS := {"":"Sem mechas", "#bf804a":"Caramelo", "#d7ad76":"Mel", "#bb6137":"Cobre", "#dfcda7":"Palha",
	"#d3cbce":"Prata", "#d6809b":"Rosa", "#965ca0":"Violeta", "#457da6":"Azul", "#57a598":"Turquesa",
	"#9f324d":"Cereja", "#503322":"Chocolate", "#241a18":"Café"}
const SKIN := {"#34221c":"Ônix", "#40281f":"Mogno", "#482d23":"Cacau", "#5d392b":"Café", "#654035":"Umbra", "#704737":"Ébano", "#754836":"Cedro", "#7d4b3b":"Castanha", "#8b563d":"Canela", "#a26b48":"Bronze",
	"#ab705b":"Argila", "#b57a58":"Âmbar", "#bf8668":"Caramelo", "#c88e69":"Mel", "#d69d7a":"Dourado", "#e1ad86":"Areia", "#eab498":"Pêssego",
	"#edbaab":"Rosado", "#efc3a6":"Marfim", "#f0c9b4":"Baunilha", "#f4d2bf":"Porcelana"}
const EYES := {"#231812":"Escuro", "#462818":"Castanho", "#74482b":"Mel", "#735329":"Âmbar", "#575936":"Avelã",
	"#49644c":"Verde", "#637575":"Cinza", "#345474":"Azul", "#66829a":"Azul claro", "#727d5f":"Oliva", "#467777":"Verde-água", "#394658":"Ardósia", "#735045":"Canela"}
# Cada linha traz o rótulo e o campo. O terceiro valor indica uma lista de
# escolhas ou os limites e o passo de um controle contínuo.
const INK_STYLES := {-1:"Natural",0:"Sem tatuagem",1:"Faixas",2:"Manga inteira",3:"Meia manga",
	4:"Ramo",5:"Geométrica",6:"Bússola",7:"Montanhas",8:"Ondas",9:"Órbita",10:"Flecha",
	11:"Sol e louros",12:"Fênix",13:"Arcos e raios",14:"Âncora",15:"Borboleta"}
const HEADWEAR := {0:"Sem acessório",1:"Turbante cruzado",2:"Turbante baixo",3:"Turbante alto",4:"Turbante lateral",5:"Boné"}
const LADOS := {-1:"Do esporte",0:"Sem",1:"Esquerda",2:"Direita",3:"Nos dois lados"}
const PECA := {-1:"Do esporte",0:"Sem",1:"Branca",2:"Preta",3:"Cor do país"}
const FESTAS := {"":"Pelo jeito","joelhos":"Deslize de joelhos","soco":"Soco no ar","ceu":"Dedos para o céu","coracao":"Coração","frio":"Pose fria"}
const BASE := {
	"Perfil":[["Nome","nome"],["Sobrenome","sobrenome"],["Idade","idade",[18,39,1]],["Personalidade","traco"],
		["Mão dominante","mao",{"D":"Direita","E":"Esquerda"}],["Pé dominante","pe",{"D":"Direito","E":"Esquerdo"}],["Comemoração do gol","festa",FESTAS],
		["Pele","pele",SKIN],["Olhos","olhos",EYES],["Uniforme","kit"],["Caimento","caimento",FABRIC],["Sortear outro visual","novo"]],
	"Corpo":[["Modelo de corpo","corpo_modelo"],["Porte por prova","origem_corpo"],["Altura","altura",[1.50,2.10,0.01]],["Músculo","musculo",[0.24,1,0.02]],
		["Gordura corporal","gordura",[0.06,0.90,0.02]],["Definição muscular","definicao",[-1.0,1.0,0.05]],["Balanço do corpo","balanco",[-1.0,1.0,0.05]],
		["Ombros","genes.ombros",[-0.85,1,0.05]],["Cintura","genes.cintura",[-0.7,0.75,0.05]],["Quadril","genes.quadril",[-0.7,0.8,0.05]]],
	"Rosto":[["Comprimento","retrato.face"],["Largura","genes.cabeca_larg"],["Maçãs do rosto","retrato.zigoma"],["Bochechas","genes.bochechas"],
		["Mandíbula","genes.mandibula"],["Queixo","retrato.queixo"],["Projeção","genes.queixo_proj"],["Orelhas","genes.orelhas"],["Sardas","sardas",[0,1,0.05]],
		["Ângulo do queixo","retrato.angulo_queixo"],["Projeção das maçãs","retrato.projecao_malar"],["Base do maxilar","retrato.largura_maxilar"]],
	"Traços":[["Altura da cabeça","genes.rosto_comp"],["Profundidade","genes.cabeca_comp"],["Testa","genes.testa"],
		["Têmporas","retrato.tempora"],["Altura das maçãs","genes.macas"],["Ângulo do maxilar","retrato.masseter"],
		["Largura do queixo","genes.queixo"],["Abertura das orelhas","genes.orelhas_abertas"],["Cicatriz","cicatriz",[0.0,1.0,0.05]],
		["Subtom da pele","retrato.subtom"],["Relevo dos poros","retrato.poros"],["Oleosidade","retrato.oleosidade"]],
	"Cabelo":[["Corte","cabelo",CUTS],["Cor dos fios","cabelo_cor",HAIR],["Raiz e sobrancelha","barba_cor",HAIR],["Volume","retrato.volume"],
		["Risca","retrato.risca"],["Ondulação","retrato.onda"],["Linha do cabelo","retrato.implantacao",[-0.0045,0.005,0.0005]],["Degradê","retrato.degrade",[0,1,0.05]],
		["Mechas e pontas","luzes",STREAKS]],
	"Barba":[["Estilo","barba_tipo",BEARDS],["Cor natural","barba_cor",HAIR],["Comprimento","barba_comp",[0.002,0.030,0.001]],
		["Densidade","barba",[0.2,1.0,0.05]],["Bigode","retrato.bigode"],["Costeletas","retrato.costeleta"],["Sombra","barba_rala",[0,1,0.05]]],
	"Detalhes":[["Caimento","caimento",FABRIC],["Uniforme","kit"],["Folga extra","afastamento_mm",[0.0,6.0,0.5]],
		["Na cabeça","turbante",HEADWEAR],["Corte esportivo","corte_esportivo",{0:"Automático",1:"Competição",2:"Intermediário",3:"Cobertura ampliada"}],
		["Pelos corporais","pelos",{-1:"Natural",0:"Sem pelos",1:"Finos",2:"Médios",3:"Densos"}],
		["Esmalte","esmalte",{0:"Natural",1:"Cereja",2:"Vinho",3:"Coral",4:"Ameixa",5:"Azul profundo",6:"Jade",7:"Marfim",8:"Rosa antigo"}],
		["Piercing no lóbulo","piercing",{0:"Sem piercing",1:"Titânio",2:"Dourado",3:"Pérola"}]],
	"Olhar":[["Tamanho dos olhos","genes.olhos_tam"],["Distância dos olhos","genes.olhos_dist"],["Inclinação","genes.olhos_incl"],
		["Profundidade","genes.olhos_fundo"],["Dobra da pálpebra","genes.palpebra"],["Pálpebra em repouso","palpebra",[0.06,0.32,0.01]],
		["Cor da íris","olhos",EYES],["Diâmetro da íris","retrato.iris"],["Anel da íris","retrato.limbo"],
		["Vinco sob os olhos","retrato.sulco_orbital"],["Arco da testa","retrato.arco_frontal"]],
	"Nariz":[["Largura","genes.nariz_larg"],["Comprimento","genes.nariz_comp"],["Ponte","retrato.ponte"],
		["Curvatura","genes.nariz_ponte"],["Narinas","retrato.narina"],["Base central","retrato.columela"],["Largura da ponta","genes.nariz_ponta"],
		["Projeção da ponta","retrato.perfil"],["Rotação da ponta","retrato.ponta"],
		["Raiz do nariz","retrato.raiz_nasal"],["Relevo do dorso","retrato.curva_nasal"],["Desvio da ponta","retrato.eixo_nariz"]],
	"Boca":[["Largura","genes.boca_larg"],["Extensão dos cantos","retrato.boca"],["Altura dos cantos","retrato.cantos"],
		["Lábio superior","genes.labio_sup"],["Lábio inferior","genes.labios"],["Cor dos lábios","labio",[0,1,0.05]],
		["Arco do cupido","retrato.cupido"],["Sulco central","retrato.sulco"],["Covinhas","retrato.covinha"],
		["Projeção dos lábios","retrato.projecao_labios"],["Colunas do filtro","retrato.arco_labial"]],
	"Expressão":[["Intensidade","retrato.expressao"],["Sorriso","retrato.sorriso"],["Assimetria do riso","retrato.assimetria"],
		["Abertura do riso","retrato.risada"],["Movimento da testa","retrato.sobrolho"],["Ritmo das piscadas","retrato.piscar"],
		["Firmeza do olhar","retrato.fixacao"],["Arco da sobrancelha","retrato.arco"],["Sobrancelhas","sobrancelha",[0,1,0.05]],
		["Rubor no esforço","retrato.rubor"],["Transpiração","retrato.transpiracao"]],
	"Variações":[["Nome completo","sortear_nome"],["Só o prenome","sortear_primeiro"],["Só o sobrenome","sortear_sobre"],
		["Formato do rosto","sortear_forma"],["Olhos e sobrancelhas","sortear_olhar"],["Nariz e boca","sortear_boca"],
		["Corte e textura","sortear_cabelo"],["Jeito de sorrir","sortear_sorriso"],["Visual completo","novo"],
		["Modelo pronto por esporte","modelo"]],
	"Tatuagens":[["Desenho no braço","tatuagem",INK_STYLES],["Em qual braço","tat_lado",{-1:"Natural",0:"Esquerdo",1:"Direito",2:"Nos dois"}],
		["Panturrilha","tat_perna",{-1:"Natural",0:"Sem tatuagem",1:"Faixas",2:"Manga inteira",3:"Meia manga",4:"Ramo",5:"Geométrica",6:"Bússola",7:"Montanhas",8:"Ondas",9:"Órbita",10:"Flecha"}],
		["Pescoço","tat_pescoco",{-1:"Natural",0:"Sem tatuagem",1:"Desenho 1",2:"Desenho 2",3:"Desenho 3"}],
		["Tinta","tat_tinta",{-1:"Natural",0:"Azul-escura",1:"Preta",2:"Petróleo",3:"Verde-escura",4:"Vinho",5:"Azul-noite"}]],
	"Acessórios":[["Manga de compressão","ac_manga",LADOS],["Perneira de compressão","ac_perna",LADOS],["Munhequeira","ac_munheq",LADOS],
		["Faixa na testa","ac_faixa",PECA],["Óculos esportivos","ac_oculos",{-1:"Do esporte",0:"Sem óculos",1:"Lente preta",2:"Lente marrom",3:"Lente azul",4:"Lente laranja",5:"Lente verde"}],
		["Viseira","ac_viseira",PECA],["Joelheira","ac_joelho",PECA],
		["Fita esportiva","ac_fita",{-1:"Do esporte",0:"Sem fita",1:"Joelho esquerdo",2:"Joelho direito",3:"Punhos",4:"Abaixo do joelho"}],
		["Cor das peças","ac_cor",{-1:"Do esporte",0:"Branco",1:"Preto",2:"Cor do país",3:"Vermelho",4:"Azul",5:"Verde",6:"Amarelo",7:"Rosa"}]],
	"Medidas":[["Pescoço","genes.pescoco",[-0.7,0.8,0.05]],["Peitoral","genes.m_peito",[-0.6,1.0,0.05]],["Busto","busto",[-0.95,0.35,0.05]],["Tórax","porte.torax",[-0.06,0.115,0.005]],
		["Abdome","porte.abdome",[-0.075,0.10,0.005]],["Braços","genes.m_bracos",[-0.45,1,0.05]],["Antebraços","porte.antebraco",[-0.055,0.15,0.005]],
		["Glúteos","genes.gluteo",[-0.34,0.70,0.02]],["Coxas","porte.coxa",[-0.06,0.14,0.01]],["Quadríceps","porte.quadriceps",[-0.04,0.11,0.005]],
		["Posterior de coxa","porte.extensores",[-0.04,0.11,0.005]],["Panturrilhas","porte.panturrilha",[-0.08,0.18,0.01]]]
}
## As abas do uniforme (15 a 19) vêm de Molde, que também sabe aplicar cada campo.
const MOVEMENT := 20
const CONTOURS := 21
const EXTRAS := {
	"Movimento":[["Estilo de corrida","movimento.estilo",Manner.STYLES],["Cadência","movimento.cadencia"],["Elevação do joelho","movimento.joelho"],
		["Retorno do calcanhar","movimento.calcanhar"],["Inclinação do tronco","movimento.inclinacao"],["Giro dos ombros","movimento.ombros"],
		["Impulso dos braços","movimento.impulso"],["Flexão do cotovelo","movimento.cotovelo"],["Arco das mãos","movimento.arco"]],
	"Contornos":[["Deltoides","contornos.deltoide",[-0.06,0.085,0.005]],["Bíceps e tríceps","contornos.braco",[-0.08,0.09,0.005]],
		["Dorsais","contornos.dorso",[-0.05,0.08,0.005]],["Posterior junto ao joelho","contornos.posterior_coxa",[-0.075,0.085,0.005]],
		["Sóleo","contornos.soleo",[-0.07,0.07,0.005]],["Pico da panturrilha","contornos.pico_panturrilha",[0.235,0.425,0.005]]]
}
static var PANELS: Dictionary = BASE.merged(Molde.ABAS).merged(EXTRAS)
## Sete assuntos na primeira linha; as abas do assunto escolhido na segunda.
const GROUPS := [["Pessoa",[0,10,MOVEMENT]],["Corpo",[1,14,CONTOURS]],["Rosto",[2,3,7,8,9]],["Cabelo",[4,5]],["Uniforme",[15,16,17,18,19]],["Estilo",[6,13,12]],["Sortear",[11]]]
const FIELD_ORDER := [0,10,MOVEMENT,1,14,CONTOURS,2,3,7,8,9,4,5,15,16,17,18,19,6,13,12,11]
const UNIFORME := 15
const FOTOS_UNIFORME := ["uni.modelo", "uni.gola", "uni.manga", "uni.punho", "uni.tecido", "uni.estampa", "uni.relevo", "uni.baixo", "uni.meia_des", "uni.numero"]
## Onde olhar enquanto a peça muda: altura (parte do corpo), abertura (m) e giro.
const FOCO := {"gola": [0.83, 0.52, -0.22], "decote": [0.83, 0.52, -0.22], "manga": [0.74, 0.92, -0.45], "manga_aj": [0.74, 0.92, -0.45], "punho": [0.72, 0.70, -0.75],
	"vivo": [0.80, 0.62, -0.30], "tecido": [0.70, 0.36, -0.30], "relevo": [0.70, 0.46, -0.20], "relevo_f": [0.70, 0.46, -0.20], "numero": [0.72, 0.72, 2.95], "numero_t": [0.72, 0.72, 2.95],
	"nome": [0.76, 0.66, 2.95], "cor_num": [0.72, 0.80, 2.95], "escudo": [0.76, 0.52, -0.15], "meia": [0.16, 0.66, -0.65], "meia_des": [0.16, 0.60, -0.65], "cor_meia": [0.16, 0.66, -0.65],
	"tenis": [0.05, 0.42, -0.95], "cor_pe": [0.05, 0.42, -0.95], "cor_pe2": [0.05, 0.42, -0.95], "baixo": [0.45, 0.80, -0.80], "cor_baixo2": [0.45, 0.80, -0.80],
	"cos": [0.55, 0.62, -0.25], "perna": [0.40, 0.95, -0.40]}
# Somente os controles deste grupo são substituídos, inclusive quando
# outros atributos da pessoa também dependem da semente de geração.
const RANDOM_PANELS := {"sortear_forma":[2,3], "sortear_olhar":[7], "sortear_boca":[8,9], "sortear_cabelo":[4]}
const MOODS := {"sereno":"Neutro", "feliz":"Sorriso", "concentrado":"Foco", "garra":"Garra", "euforia":"Euforia",
	"surpresa":"Surpresa", "emocionado":"Emoção", "ansioso":"Tensão", "exausto":"Cansaço", "frustrado":"Frustração",
	"triste":"Tristeza", "esforco":"Esforço", "dor":"Dor"}
const ZOOMS := ["Corpo", "Busto", "Rosto"]
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZÁÉÍÓÚÃÕÇ -"
var _roll := RandomNumberGenerator.new()
var index := 0
var tab := 0
var row := 0
var editing := false
var draft := {}
var history := []
var future := []                   # o que foi desfeito e ainda pode voltar
var picking := false               # grade com todas as opções do campo
var pick_i := 0
var _pick_keep := {}
var _pick_kind := ""
var _photos := {}                  # retratos dos cortes e das barbas já abertos
var erasing := false               # pergunta antes de apagar uma ficha
var zoom_free := 0.0               # aproximação fina, em torno do plano escolhido
var country := ""
var kits := {}
var kind := "atletismo"
var yaw := -0.28
var zoom := 1
var mood := 0
var dirty := false
var confirm := false
var biography := {}
var typing := ""
var buffer := ""
var cursor := 0
var waiting := false
var repeat := 0.0
var revision := 0
var _motion_revision := -1
var _motion_key := ""
var _sample_revision := -1
var drag := false
var last_x := 0.0


func slot() -> String:
	return PlayerLooks.SLOTS[index]


func open(cod: String) -> void:
	_roll.randomize()
	country = cod
	kits.clear()
	for ev: Dictionary in DB.sports:
		var kit: String = ev["kit"]
		if not kits.has(kit):
			kits[kit] = str(ev["esporte"])
	choose(index)


func choose(i: int) -> void:
	index = posmod(i, PlayerLooks.SLOTS.size())
	yaw = -0.28
	tab = 0
	row = 0
	zoom = 1
	kind = "atletismo"
	editing = false
	confirm = false
	dirty = false
	history.clear()
	future.clear()
	picking = false
	erasing = false
	zoom_free = 0.0
	biography = {}
	typing = ""
	drag = false
	draft = generate(index + 1)
	var saved := PlayerLooks.read(slot()).duplicate(true)
	draft.merge(saved, true)
	if not saved.has("pe"):
		draft["pe"] = draft.get("mao", "D")
	_defaults(draft)
	revision += 1


## Compatibilidade com atletas salvos antes do painel de detalhes.
func _defaults(card: Dictionary) -> void:
	var spec: Dictionary = card["spec"]
	spec["origem_corpo"] = str(spec.get("origem_corpo",""))
	spec["tatuagem"] = int(spec.get("tatuagem", -1))
	spec["pelos"] = clampi(int(spec.get("pelos", -1)), -1, 3)
	spec["esmalte"] = clampi(int(spec.get("esmalte", 0)), 0, 8)
	spec["piercing"] = clampi(int(spec.get("piercing", 0)), 0, 3)
	spec["turbante"] = clampi(int(spec.get("turbante", 0)), 0, 5)
	spec.merge({"corte_esportivo":0, "luzes":"", "afastamento_mm":0.0, "genes":{}, "porte":{}, "retrato":{}, "palpebra":0.18, "cicatriz":0.0, "sobrancelha":0.5,
		"corpo_modelo":"", "definicao":0.0, "balanco":0.0, "busto":-0.35})
	for key: String in ["tat_lado","tat_perna","tat_pescoco","tat_tinta","ac_manga","ac_perna","ac_munheq","ac_faixa","ac_oculos","ac_viseira","ac_joelho","ac_fita","ac_cor"]:
		spec[key] = int(spec.get(key, -1))
	card["mao"] = "E" if str(card.get("mao","D")) == "E" else "D"
	card["pe"] = "E" if str(card.get("pe",card["mao"])) == "E" else "D"
	card["festa"] = str(card.get("festa","")) if FESTAS.has(str(card.get("festa",""))) else ""
	spec["genes"].merge({"gluteo":0.0})
	spec["porte"].merge({"extensores":0.0})
	spec["porte"].merge({"contornos":{}})
	spec["porte"]["contornos"].merge({"braco":0.0, "deltoide":0.0, "dorso":0.0, "posterior_coxa":0.0, "soleo":0.0, "pico_panturrilha":0.32})
	if not spec.get("movimento") is Dictionary:
		spec["movimento"] = {}
	spec["movimento"].merge({"estilo":""})
	for axis: String in Manner.AXES:
		if not spec["movimento"].has(axis):
			spec["movimento"][axis] = 0.0
	# Zero reproduz as feições anteriores ao editor avançado.
	for field: Array in BASE.values():
		for item: Array in field:
			var path: String = item[1]
			if path.contains("."):
				var group_data: Dictionary = spec[path.get_slice(".",0)]
				var key := path.get_slice(".",1)
				if not group_data.has(key):
					group_data[key] = 0.0


func generate(sd: int) -> Dictionary:
	var ev := Roster.event("100m_f" if slot().begins_with("f") else "100m")
	var p := Roster.person(ev, country, sd)
	p["visual"] = p["semente"]
	p["spec"]["caimento"] = 0
	_defaults(p)
	return p


func preview(st: Studio, h: Hud, _dt: float) -> Array:
	# A touca e o capacete saem no close para revelar os fios.
	var outfit := kind if tab in [0,1,6,12,13,14] or tab >= UNIFORME else "atletismo"
	var running := editing and tab == MOVEMENT and not Hud.calm
	if tab == MOVEMENT:
		outfit = "atletismo"  # a corrida deixa as duas mãos livres
	if editing and tab == 6 and rows()[row][1] in ["esmalte", "piercing"]:
		# A prévia remove luvas, protetores e capacetes. Na competição
		# prevalecem os equipamentos e restrições da modalidade.
		outfit = "atletismo"
	elif editing and tab == 6 and rows()[row][1] == "turbante" and Extras._cover(kind,draft) == 0:
		outfit = "atletismo"
	var show_hair: bool = tab == 4 or (editing and tab == 6 and rows()[row][1] == "piercing")
	var key := "editor|%d|%s|%s" % [revision, outfit, str(show_hair)]
	if running:
		# Um ajuste na corrida não exige outra montagem da malha. Desfazer
		# uma mudança de corpo ou roupa continua a reconstruir a prévia.
		if _motion_revision != revision:
			var appearance := draft.duplicate()
			appearance.spec = draft.spec.duplicate()
			appearance.spec.erase("movimento")
			_motion_key = "corrida|%s|%d" % [slot(), hash(appearance)]
			_motion_revision = revision
		key = _motion_key
	if key != st._want:
		_sample_revision = -1
		var card := draft.duplicate(true)
		# Ao editar os fios, mostre o corte que fica sob o turbante.
		if show_hair:
			card.spec.turbante = 0
		st.show_hero(key, card, outfit)
	waiting = key != st._have
	st.angle = yaw
	st.tint = Color("#43618a")
	if st.hero != null:
		st.hero.face.mood = MOODS.keys()[mood]
		if not waiting and running:
			if _sample_revision != revision:
				st.hero.manner.read(draft, draft.spec)
				_sample_revision = revision
			st.hero.run_at(7.8)
		elif not waiting and st.hero.clip == "corrida":
			st.hero.showcase()
	var height := st.hero.height() if st.hero != null and not waiting else float(draft["spec"]["altura"])
	var perto := lerpf(1.0, 0.45, maxf(zoom_free, 0.0)) * lerpf(1.0, 1.7, maxf(-zoom_free, 0.0))
	var span: float = [2.40, 0.93, 0.49][zoom] * height / 1.75 * perto
	var y: float = [0.51, 0.849, 0.925][zoom] * height
	# O plano médio vira para o membro escolhido. A visão geral e o
	# retrato continuam disponíveis no botão de troca de câmera.
	var target_x := 0.0
	if editing and tab in [6,12] and zoom == 1:
		var field: String = rows()[row][1]
		if field == "esmalte":
			span = 0.29 * height / 1.75
			y = 0.45 * height
			if st.hero != null and not waiting:
				# Centro entre a palma e a falange distal do dedo médio.
				var center := st.hero.palm(0).lerp(st.hero.bone_pos(Athlete.Bn.DEDOS_E + 8), 0.66)
				target_x = center.x
				y = center.y
		elif field in ["pelos", "tatuagem", "tat_lado", "tat_tinta"]:
			span = (0.40 if field == "pelos" else 0.57) * height / 1.75
			y = (0.63 if field == "pelos" else 0.73) * height
	if editing and tab >= UNIFORME and tab < MOVEMENT and zoom == 1:
		var f: Array = FOCO.get(str(rows()[row][1]).trim_prefix("uni."), [0.72, 0.95, 0.0])
		y = float(f[0]) * height
		span = float(f[1]) * height / 1.75 * perto
	var x := target_x - 0.227 * span * h.W / maxf(1.0, h.H)
	var distance: float = [4.3, 2.45, 1.75][zoom]
	return [Vector3(x,y,distance), Vector3(x,y,0), rad_to_deg(2.0 * atan(span / (2.0 * distance)))]


func rows() -> Array:
	var fields: Array = PANELS.values()[tab]
	if tab == 14 and draft["sexo"] == "m":
		return fields.filter(func(f: Array) -> bool: return f[1] != "busto")
	if tab == 5:
		var style: String = draft["spec"]["barba_tipo"]
		if style == "":
			return [fields[0], fields[1], fields[-1]]
		# O comprimento aparente da barba por fazer é menor que o
		# do bigode. As duas faixas ainda permitem ajuste de meio mm.
		if style in ["por_fazer", "bigode", "chevron", "lapis", "ferradura"]:
			var compact := fields.duplicate()
			var limits := [0.0005,0.0035,0.0005] if style == "por_fazer" else [0.002,0.011,0.0005]
			compact[2] = [fields[2][0], fields[2][1], limits]
			return compact
	if tab == 4:
		var cut: String = draft["spec"]["cabelo"]
		if cut == "careca":
			return [fields[0], fields[2]]
		if cut in ["maquina", "raspado"]:
			return [fields[0], fields[1], fields[2], fields[6], fields[7]]
	return fields


## A origem continua visível quando a pessoa ajusta as medidas à mão.
## O ajuste só troca o corpo. O rosto, o nome e as escolhas da roupa ficam.
var _builds := {}


func body_choices() -> Dictionary:
	var sex := str(draft.sexo)
	if _builds.has(sex):
		return _builds[sex]
	var choices := {}
	var seen := {}
	for ev: Dictionary in DB.sports:
		if str(ev.sexo) not in [sex, "x"]:
			continue
		var category := str(ev.esporte)
		var discipline := Person.Physique.discipline(ev.forte, ev.id)
		var key := category + "|" + discipline
		if seen.has(key):
			continue
		seen[key] = true
		var labels := {"atletismo":"Velocidade", "barreiras":"Barreiras", "altura":"Salto em altura",
			"meio_fundo":"Meio-fundo", "arremesso":"Arremesso", "dardo":"Dardo",
			"saltos_pista":"Saltos de pista", "maratona":"Maratona", "keirin":"Keirin"}
		choices[ev.id] = labels.get(discipline,category)
	_builds[sex] = choices
	return choices


func apply_body(id: String) -> void:
	var ev := Roster.event(id)
	if ev.is_empty() or not body_choices().has(id):
		return
	# O mesmo perfil reencontra as mesmas medidas ao percorrer a lista.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("porte|%s|%d" % [id, int(draft.semente)])
	var model := Person.create(country,draft.sexo,ev.corpo,rng,ev.forte,id)
	var ref: Dictionary = model.spec
	remember()
	var spec: Dictionary = draft.spec
	for k: String in ["altura","musculo","gordura","porte"]:
		spec[k] = ref[k]
	for k: String in Person.GENES_BODY + ["m_peito","m_bracos","gluteo"]:
		if ref.genes.has(k):
			spec.genes[k] = ref.genes[k]
	spec.origem_corpo = id
	spec.corpo_modelo = ""
	zoom = 0
	Hud.speak("Porte de %s, %d centímetros, %d quilos." % [
		body_choices()[id],roundi(spec.altura*100),Person.Physique.weight_kg(spec,draft.sexo == "f")])


## Corpo de partida: troca músculo, gordura e medidas. Altura, rosto, cabelo e roupa ficam.
func aplica_corpo(id: String) -> void:
	remember()
	Person.Physique.corpo_modelo(draft["spec"], id)
	draft["spec"]["origem_corpo"] = ""
	zoom = 0
	Hud.speak("%s, %d quilos." % [Person.Physique.CORPOS[id][0], Person.Physique.weight_kg(draft["spec"], draft["sexo"] == "f")])


func options(field: Array) -> Variant:
	if str(field[1]).begins_with("sortear_") or field[1] == "limpar_uniforme":
		return null
	match field[1]:
		"kit": return kits
		"origem_corpo": return body_choices()
		"corpo_modelo":
			var modelos := {}
			for id: String in Person.Physique.CORPOS:
				modelos[id] = Person.Physique.CORPOS[id][0]
			return modelos
		"traco":
			var out := {}
			for k: String in Person.TRACOS:
				out[k] = Person.TRACO_TXT[k][int(draft["sexo"] == "f")]
			return out
		"modelo": return body_choices()
		"nome", "sobrenome", "novo": return null
	return field[2] if field.size() > 2 else [-1.0,1.0,0.1]


func group(path: String) -> Dictionary:
	if path in ["nome","sobrenome","traco","mao","pe","festa"]:
		return draft
	if path.begins_with("uni."):
		return uniforme()
	if path.begins_with("contornos."):
		return draft["spec"]["porte"]["contornos"]
	if path.contains("."):
		return draft["spec"][path.get_slice(".",0)]
	return draft["spec"]


## As escolhas desta pessoa para a peça à vista. Quem ainda não tem começa pelo desenho da seleção.
func uniforme() -> Dictionary:
	var spec: Dictionary = draft["spec"]
	if not spec.get("uni") is Dictionary:
		spec["uni"] = {}
	var todos: Dictionary = spec["uni"]
	if not todos.has(kind):
		var da_selecao: Dictionary = Molde.regra({"pais": country}, kind)
		todos[kind] = da_selecao.duplicate()
		todos[kind]["alcance"] = 0 if da_selecao.is_empty() else 1
	var u: Dictionary = todos[kind]
	for aba: Array in Molde.ABAS.values():
		for f: Array in aba:
			var c := str(f[1]).trim_prefix("uni.")
			if str(f[1]).begins_with("uni."):
				var d: Variant = Molde.padrao(c)
				if not u.has(c):
					u[c] = d
				elif d is int:
					u[c] = int(u[c])
	return u


func _foca(campo: String) -> void:
	zoom_free = 0.0
	if FOCO.has(campo):
		zoom = 1
		yaw = float(FOCO[campo][2])
	else:
		zoom = 0


## Ao salvar, o que vale para a seleção sai da ficha e passa para a delegação.
func _guarda_uniformes() -> void:
	var todos: Variant = draft["spec"].get("uni", {})
	if not todos is Dictionary:
		return
	for k: String in (todos as Dictionary).keys():
		var u: Dictionary = todos[k]
		if int(u.get("alcance", 0)) == 1:
			Molde.guarda(country, k, u)
			todos.erase(k)
			continue
		for c: String in u.keys():
			if u[c] == Molde.padrao(c):
				u.erase(c)
		if u.is_empty():
			todos.erase(k)


func remember() -> void:
	if picking:
		dirty = true
		revision += 1
		return
	future.clear()
	history.push_back(draft.duplicate(true))
	if history.size() > 60:
		history.pop_front()
	dirty = true
	revision += 1


func _randomize_group(path: String) -> void:
	remember()
	if path in ["sortear_uniforme", "limpar_uniforme"]:
		var alcance: int = uniforme()["alcance"]
		draft["spec"]["uni"][kind] = Molde.sorteia(kind, country, _roll) if path == "sortear_uniforme" else {}
		draft["spec"]["uni"][kind]["alcance"] = alcance
		zoom = 0
		return
	if path in ["sortear_nome", "sortear_primeiro", "sortear_sobre"]:
		var delegation := Person.country(country)
		var names := Person.pick_name(delegation, draft["sexo"], _roll)
		for attempt in 6:
			if (path == "sortear_sobre" or names[0] != draft["nome"]) and (path == "sortear_primeiro" or names[1] != draft["sobrenome"]):
				break
			names = Person.pick_name(delegation, draft["sexo"], _roll)
		if path != "sortear_sobre":
			draft["nome"] = names[0]
		if path != "sortear_primeiro":
			draft["sobrenome"] = names[1]
		return
	var fresh := generate(_roll.randi() % 1000000)
	var sp: Dictionary = fresh["spec"]
	if path == "novo":
		draft["visual"] = fresh["visual"]
		draft["spec"] = sp
		return
	if path == "sortear_sorriso":
		for key: String in ["sorriso","assimetria","risada","covinha"]:
			draft["spec"]["retrato"][key] = sp["retrato"][key]
		mood = MOODS.keys().find("feliz")
		return
	for panel: int in RANDOM_PANELS[path]:
		for field: Array in PANELS.values()[panel]:
			var prop: String = field[1]
			if prop in ["cabelo_cor", "barba_cor", "luzes", "cicatriz", "sardas"]:
				continue
			if prop.contains("."):
				var sub := prop.get_slice(".",1)
				group(prop)[sub] = sp[prop.get_slice(".",0)][sub]
			else:
				group(prop)[prop] = sp[prop]
	if path == "sortear_olhar":
		draft["spec"]["sobrancelha"] = sp["sobrancelha"]
		draft["spec"]["retrato"]["arco"] = sp["retrato"]["arco"]


func adjust(d: int, ratio := -1.0) -> void:
	var field: Array = rows()[row]
	var path: String = field[1]
	var key: String = path.get_slice(".",path.count("."))
	var cfg: Variant = options(field)
	var target := group(path)
	if path in ["nome","sobrenome"]:
		typing = path
		buffer = draft[path]
		cursor = 0
		return
	if path == "novo" or path == "limpar_uniforme" or path.begins_with("sortear_"):
		_randomize_group(path)
		return
	if path == "modelo":
		var ids := body_choices().keys()
		apply_model(ids[_roll.randi() % ids.size()])
		return
	if path == "corpo_modelo":
		var ids: Array = Person.Physique.CORPOS.keys()
		var agora := ids.find(target[key])
		aplica_corpo(ids[(0 if d > 0 else ids.size() - 1) if agora < 0 else posmod(agora + d, ids.size())])
		return
	if path == "origem_corpo":
		var ids := body_choices().keys()
		var current := ids.find(target[key])
		var next := (0 if d > 0 else ids.size()-1) if current < 0 else posmod(current+d,ids.size())
		apply_body(ids[next])
		return
	if path == "kit":
		kind = kits.keys()[posmod(kits.keys().find(kind) + d, kits.size())]
		zoom = 0
		return
	if tab == 10:
		if key in ["sorriso", "assimetria", "risada"]:
			mood = MOODS.keys().find("feliz")
		elif key == "sobrolho":
			mood = MOODS.keys().find("surpresa")
		elif key == "expressao":
			mood = MOODS.keys().find("garra")
	remember()
	if cfg is Dictionary:
		var keys: Array = cfg.keys()
		var i := keys.find(target[key])
		if i < 0 and path in ["pele","olhos","barba_cor","cabelo_cor"]:
			var best := INF
			var c := Color.html(target[key])
			for j in keys.size():
				var q := c - Color.html(keys[j])
				var dif := q.r*q.r + q.g*q.g + q.b*q.b
				if dif < best:
					best = dif
					i = j
		_set_choice(key, target, keys[posmod(i + d, keys.size())])
	else:
		var origin := float(cfg[0])
		var step := float(cfg[2])
		var v := float(target[key]) + d * step if ratio < 0 else lerpf(origin, float(cfg[1]), ratio)
		v = clampf(origin + snappedf(v - origin, step), origin, float(cfg[1]))
		if path.begins_with("uni."):
			_foca(key)
		target[key] = int(round(v)) if key == "idade" else v


## Grava a escolha e leva a câmera para onde ela aparece.
func _set_choice(key: String, target: Dictionary, value: Variant) -> void:
	target[key] = value
	if tab >= UNIFORME and tab < MOVEMENT:
		_foca(key)
	if key == "barba_tipo":
		target["barba"] = 0.0 if target[key] == "" else 0.9
		target["barba_rala"] = 0.0
		target["barba_comp"] = float(Person.BEARD_LENGTHS.get(target[key], 0.0))
		for style: Array in Person.BEARDS:
			if style[0] == target[key]:
				target["barba_comp"] = style[1]
	if key == "tatuagem" and int(target[key]) > 0:
		var tattoo: Vector4i = Extras.pick(kind,draft)["tattoo"]
		yaw = -1.26 if tattoo.x > 0 else 1.26
		zoom = 1
	if key == "pelos":
		yaw = -0.93
		zoom = 1
	if key == "esmalte":
		yaw = -1.35
		zoom = 1
	if key == "piercing":
		yaw = -1.05
		zoom = 2
	if key == "turbante":
		yaw = -0.37
		zoom = 2
	if key in ["caimento","corte_esportivo"]:
		zoom = 0
	if key in ["tat_lado","tat_perna","tat_pescoco"]:
		var where: Vector4i = Extras.pick(kind,draft)["tattoo"]
		zoom = 0 if key == "tat_perna" else (2 if key == "tat_pescoco" else 1)
		yaw = -2.4 if key == "tat_perna" else (-0.8 if key == "tat_pescoco" else (-1.26 if where.x > 0 else 1.26))
	if key.begins_with("ac_"):
		zoom = 2 if key in ["ac_faixa","ac_oculos","ac_viseira"] else 0
		if zoom == 2:
			yaw = -0.37


## Todas as opções do campo, para escolher olhando em vez de passar uma por uma.
func open_picker() -> void:
	var cfg: Variant = options(rows()[row])
	if not cfg is Dictionary:
		return
	var path: String = rows()[row][1]
	_pick_keep = draft.duplicate(true)
	_pick_kind = kind
	var now: Variant = kind if path == "kit" else group(path).get(path.get_slice(".", path.count(".")), null)
	pick_i = maxi(0, (cfg as Dictionary).keys().find(now))
	picking = true


## Mostra a opção i no atleta sem fechar a grade.
func pick(i: int) -> void:
	var path: String = rows()[row][1]
	var cfg: Dictionary = options(rows()[row])
	pick_i = clampi(i, 0, cfg.size() - 1)
	var value: Variant = cfg.keys()[pick_i]
	match path:
		"kit":
			kind = str(value)
			zoom = 0
		"origem_corpo": apply_body(str(value))
		"corpo_modelo": aplica_corpo(str(value))
		"modelo": apply_model(str(value))
		_:
			remember()
			_set_choice(path.get_slice(".", path.count(".")), group(path), value)
	Hud.speak(str(cfg[value]))


func close_picker(keep: bool) -> void:
	picking = false
	if keep:
		if draft != _pick_keep:
			future.clear()
			history.push_back(_pick_keep)
			dirty = true
	else:
		draft = _pick_keep
		kind = _pick_kind
		dirty = not history.is_empty()
		revision += 1
	row = mini(row, rows().size() - 1)
	_pick_keep = {}


## Pessoa inteira pronta para uma prova: corpo, rosto, cabelo e jeito. O nome fica.
func apply_model(id: String) -> void:
	var ev := Roster.event(id)
	if ev.is_empty():
		return
	remember()
	var model := Roster.person(ev, country, hash("modelo|%s|%d" % [id, _roll.randi() if not picking else pick_i * 7 + index]))
	for key: String in ["traco","spec","mao","pe"]:
		if model.has(key):
			draft[key] = model[key]
	draft["visual"] = model["semente"]
	draft["pe"] = model.get("pe", draft["mao"])
	draft["spec"]["caimento"] = 0
	draft["spec"]["origem_corpo"] = id
	_defaults(draft)
	zoom = 0


func undo(back: bool) -> void:
	var from := history if back else future
	var to := future if back else history
	if from.is_empty():
		return
	to.push_back(draft.duplicate(true))
	draft = from.pop_back()
	row = mini(row, rows().size() - 1)
	dirty = not history.is_empty()
	revision += 1
	Sfx.play("ui_volta" if back else "ui_ok")


## Copia a ficha para a próxima vaga livre da mesma categoria.
func duplicate_card() -> void:
	var card := PlayerLooks.read(slot())
	if card.is_empty():
		return
	for i in PlayerLooks.SLOTS.size():
		var other: String = PlayerLooks.SLOTS[i]
		if other.left(1) == slot().left(1) and PlayerLooks.read(other).is_empty():
			var copy := card.duplicate(true)
			copy["sobrenome"] = (str(copy["sobrenome"]).left(15) + " II") if not str(copy["sobrenome"]).ends_with(" II") else str(copy["sobrenome"]) + "I"
			Save.d["atletas"][other] = copy
			Save.write()
			choose(i)
			Sfx.play("ui_ok")
			return
	Hud.speak("Não há vaga livre nesta categoria.")


func finish_name(save: bool) -> void:
	if save and not buffer.strip_edges().is_empty() and buffer.strip_edges() != draft[typing]:
		remember()
		draft[typing] = buffer.strip_edges()
	typing = ""
	Ctl.release()


func key_input(e: InputEvent) -> bool:
	if typing == "" or not e is InputEventKey:
		return false
	var k := e as InputEventKey
	Ctl.pad = false
	if k.pressed:
		match k.keycode:
			KEY_ESCAPE: finish_name(false)
			KEY_ENTER, KEY_KP_ENTER: finish_name(true)
			KEY_BACKSPACE: buffer = buffer.left(-1)
			KEY_DELETE: buffer = ""
			_:
				if k.unicode >= 32 and buffer.length() < 18 and not k.ctrl_pressed and not k.alt_pressed:
					buffer += String.chr(k.unicode)
	return true


func keyboard(action: String) -> void:
	if Ctl.pad:
		cursor = posmod(cursor + int(Ctl.hit("right")) - int(Ctl.hit("left"))
			+ 9 * (int(Ctl.hit("down")) - int(Ctl.hit("up"))), LETTERS.length())
		if Ctl.hit("ok"):
			action = "letra%d" % cursor
		elif Ctl.hit("back"):
			action = "cancelar"
		elif Ctl.hit("x"):
			action = "apagar"
		elif Ctl.hit("y"):
			action = "aceitar"
	if action == "apagar":
		buffer = buffer.left(-1)
	elif action == "cancelar" or action == "aceitar":
		finish_name(action == "aceitar")
	elif action.begins_with("letra") and buffer.length() < 18:
		var ch := LETTERS[int(action.substr(5))]
		buffer += ch if buffer == "" or buffer.ends_with(" ") else ch.to_lower()


## A aba Barba só existe para homens.
func _tabs(all: Array) -> Array:
	return all if str(draft.get("sexo", "m")) == "m" else all.filter(func(k: int) -> bool: return k != 5)


func step_tab(i: int) -> void:
	if tab in [MOVEMENT, CONTOURS]:
		yaw = -0.28
	tab = posmod(i, PANELS.size())
	row = 0
	zoom = 1 if tab == 0 else (0 if tab in [1,6,14] or tab >= UNIFORME else 2)
	if tab == MOVEMENT:
		yaw = -1.05
	elif tab == CONTOURS:
		yaw = -2.46
	elif tab in [2, 3, 4, 5, 7, 8, 9, 10] and cos(yaw) < 0.25:
		yaw = -0.28
	Hud.speak(PANELS.keys()[tab])


func navigate(g: Node, dt: float) -> bool:
	var hit := str(g._hover) if g._clicked else ""
	if typing != "":
		keyboard(hit)
		return false
	var back := Ctl.hit("back") or hit == "voltar"
	var ok := Ctl.hit("ok")
	if not biography.is_empty():
		if back or ok or hit == "historia" or Ctl.hit("y"):
			biography.clear()
		return false
	if erasing:
		if back or hit == "cancelar":
			erasing = false
		elif ok or hit == "descartar":
			if PlayerLooks.active(slot().left(1)) == slot():
				PlayerLooks.select(slot(), false)
			Save.d["atletas"].erase(slot())
			Save.write()
			choose(index)
		return false
	if picking:
		_navigate_picker(g, dt, hit, ok, back)
		return false
	if confirm:
		if back or hit == "cancelar":
			confirm = false
		elif ok or hit == "descartar":
			choose(index)
		return false
	if back:
		if not editing:
			return true
		if dirty:
			confirm = true
		else:
			choose(index)
		return false
	if hit == "expressao" or Ctl.hit("expression"):
		mood = (mood + 1) % MOODS.size()
	if hit == "girar" or Ctl.hit("guide"):
		yaw = wrapf(yaw + PI / 4.0, -PI, PI)
	elif hit == "zoom" or Ctl.hit("cam"):
		zoom = (zoom + 1) % ZOOMS.size()
		zoom_free = 0.0
	_orbit(g, dt)
	if g._clicked and hit == "" and g._mouse.x > g.hud.W * 0.5:
		drag = true
		last_x = g._mouse.x
	if drag:
		drag = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		yaw = wrapf(yaw + (g._mouse.x - last_x) * 0.009, -PI, PI)
		last_x = g._mouse.x
	var on_model: bool = g._mouse.x > g.hud.W * 0.52
	var vertical := int(Ctl.hit("down")) - int(Ctl.hit("up")) + (0 if on_model else int(g._wheel))
	var horizontal := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	repeat -= dt
	if vertical != 0 or horizontal != 0:
		repeat = 0.38
	elif repeat <= 0.0:
		vertical = int(Ctl.held("down")) - int(Ctl.held("up"))
		horizontal = int(Ctl.held("right")) - int(Ctl.held("left"))
		repeat = 0.10
	if not editing:
		if vertical != 0 or horizontal != 0:
			choose(index + vertical + horizontal)
			Sfx.play("ui_move")
		if hit.begins_with("vaga"):
			choose(int(hit.substr(4)))
		if Ctl.hit("y") or hit == "historia":
			biography = Person.profile(draft)
			return false
		if Ctl.hit("r") or hit == "duplicar":
			duplicate_card()
			return false
		if (Ctl.hit("l") or hit == "apagar") and not PlayerLooks.read(slot()).is_empty():
			erasing = true
			return false
		if ok or hit == "editar":
			editing = true
			Sfx.play("ui_ok")
		elif (Ctl.hit("x") or hit == "usar") and not PlayerLooks.read(slot()).is_empty():
			PlayerLooks.select(slot(), PlayerLooks.active(draft["sexo"]) != slot())
			Sfx.play("ui_ok")
		return false
	if hit == "salvar" or Ctl.hit("x"):
		_guarda_uniformes()
		PlayerLooks.store(slot(), draft)
		choose(index)
		Sfx.play("ui_ok")
		return false
	if hit == "desfazer" or Ctl.hit("y"):
		undo(true)
		return false
	if hit == "refazer" or (not Ctl.pad and Ctl.hit("retry")):
		undo(false)
		return false
	var turn := int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if turn != 0 or hit.begins_with("aba"):
		var tabs := _tabs(FIELD_ORDER)
		step_tab(tabs[posmod(tabs.find(tab) + turn, tabs.size())] if turn else int(hit.substr(3)))
		Sfx.play("ui_move")
		return false
	var count := rows().size()
	if vertical != 0:
		row = posmod(row + vertical,count)
		Sfx.play("ui_move")
		Hud.speak(rows()[row][0])
	if hit.begins_with("linha"):
		row = int(hit.get_slice("/",1))
		horizontal = int(hit.get_slice("/",2))
	if hit.begins_with("linha") and horizontal == 0:
		ok = true
	var cfg: Variant = options(rows()[row])
	if ok and cfg is Dictionary and (cfg as Dictionary).size() > 3:
		open_picker()
		Sfx.play("ui_ok")
		return false
	if ok and hit.begins_with("linha") and cfg is Array:
		ok = false                       # clicar no nome da linha só seleciona
	if hit.begins_with("barra"):
		row = int(hit.get_slice("/",1))
		for entry: Array in g.hud.clickables:
			if entry[1] == hit:
				adjust(0, (g._mouse.x - entry[0].position.x) / entry[0].size.x)
				break
	elif horizontal != 0 or ok:
		adjust(horizontal if horizontal else 1)
		Sfx.play("ui_move")
	return false


## Alavanca direita ou roda do mouse sobre o atleta: gira e aproxima sem trocar de plano.
func _orbit(g: Node, dt: float) -> void:
	if g._mouse.x > g.hud.W * 0.52 and g._wheel != 0:
		zoom_free = clampf(zoom_free - 0.12 * float(g._wheel), -1.0, 1.0)
	if not Ctl.flick.is_zero_approx():
		yaw = wrapf(yaw + Ctl.flick.x * dt * 2.6, -PI, PI)
		zoom_free = clampf(zoom_free + Ctl.flick.y * dt * 1.1, -1.0, 1.0)


func _pick_cols() -> int:
	var path := str(rows()[row][1])
	return 8 if _is_color(path) else (5 if _is_photo(path) else 3)


## Cabelo e barba se escolhem pela foto (tools/fotos_cabelo.gd); as peças do uniforme também (tools/fotos_uniforme.gd).
func _is_photo(path: String) -> bool:
	return path.get_slice(".", path.count(".")) in ["cabelo", "barba_tipo", "corpo_modelo"] or path in FOTOS_UNIFORME


func _photo(path: String, id: String) -> Texture2D:
	if path == "corpo_modelo":
		var corpo := "%s_%s" % [draft["sexo"], id]
		if not _photos.has("corpo_" + corpo):
			var arq := "res://assets/ui/corpos/%s.jpg" % corpo
			_photos["corpo_" + corpo] = load(arq) if ResourceLoader.exists(arq) else null
		return _photos["corpo_" + corpo]
	if path in FOTOS_UNIFORME:
		var peca := "%s_%s" % [path.trim_prefix("uni."), id if id != "" else "padrao"]
		if not _photos.has(peca):
			var arq := "res://assets/ui/uniforme/%s.jpg" % peca
			_photos[peca] = load(arq) if ResourceLoader.exists(arq) else null
		return _photos[peca]
	var name_ := ("barba_" + (id if id != "" else "sem")) if path.ends_with("barba_tipo") else "%s_%s" % [draft["sexo"], id]
	if not _photos.has(name_):
		var file := "res://assets/ui/cortes/%s.jpg" % name_
		_photos[name_] = load(file) if ResourceLoader.exists(file) else null
	return _photos[name_]


func _is_color(path: String) -> bool:
	return path in ["pele","olhos","cabelo_cor","barba_cor","luzes"] or path.begins_with("uni.cor")


func _navigate_picker(g: Node, dt: float, hit: String, ok: bool, back: bool) -> void:
	var n: int = (options(rows()[row]) as Dictionary).size()
	_orbit(g, dt)
	if back or hit == "voltar":
		close_picker(false)
		Sfx.play("ui_volta")
		return
	if hit.begins_with("op"):
		var i := int(hit.substr(2))
		if i == pick_i:
			ok = true
		else:
			pick(i)
			Sfx.play("ui_move")
			return
	if ok or hit == "aceitar" or Ctl.hit("x"):
		close_picker(true)
		Sfx.play("ui_ok")
		return
	var step := int(Ctl.hit("right")) - int(Ctl.hit("left")) + _pick_cols() * (int(Ctl.hit("down")) - int(Ctl.hit("up")))
	repeat -= dt
	if step != 0:
		repeat = 0.42
	elif repeat <= 0.0:
		step = int(Ctl.held("right")) - int(Ctl.held("left")) + _pick_cols() * (int(Ctl.held("down")) - int(Ctl.held("up")))
		repeat = 0.14
	if g._mouse.x < g.hud.W * 0.52 and g._wheel != 0:
		step = int(g._wheel)
	if step != 0 and pick_i + step >= 0 and pick_i + step < n:
		pick(pick_i + step)
		Sfx.play("ui_move")


const WHITE := Brand.CHALK
const INK := Brand.INK
const GOLD := Brand.GOLD
const DIM := Brand.DIM


func button(h: Hud, r: Rect2, id: String, caption: String, strong := false) -> void:
	h.slab(r, GOLD if strong else Color(Brand.INK2, 0.96), r.size.y * 0.22)
	var fs := minf(21.0, r.size.y * 0.44)
	while fs > 12 and h.hint_w(caption,fs) > r.size.x - 14:
		fs -= 1
	h.hint_at(r.get_center() - Vector2(h.hint_w(caption,fs) * 0.5,0), caption, fs, INK if strong else WHITE)
	h.clickables.append([r,id])


func draw(h: Hud) -> void:
	var w := h.W
	var ht := h.H
	var scale := minf(ht / 900, w / 1450)
	var x := 64.0 * scale
	var width := minf(705.0 * scale, w * 0.455)
	var right := w * 0.725
	var foot := ht - 106 * scale
	Ui.veil(h, w * 0.50, 0.97)
	h.grad(Rect2(0,0,w,ht*0.19),Color(INK,0.91),Color(INK,0.0),true)
	h.grad(Rect2(0, ht*0.78, w, ht*0.22), Color(INK,0.0), Color(INK,0.96), true)
	h.art("marca", Vector2(x, 37*scale), 40*scale)
	h.text(Vector2(x,(98 if editing else 116)*scale), "Editar atleta" if editing else "Meus atletas", (40 if editing else 49)*scale,WHITE,"cartaz",-1)
	var p := draft
	var sp: Dictionary = p["spec"]
	var name_x := right
	h.text(Vector2(name_x,52*scale), Person.full(p), 38*scale,WHITE,"cartaz",0,1,w*0.43)
	var weight := Person.Physique.weight_kg(sp,p["sexo"]=="f")
	var meta := "%s   /   %d anos   /   %d cm   /   %d kg" % [country,sp["idade"],roundi(sp["altura"]*100.0),weight]
	h.text(Vector2(name_x,91*scale),meta,20*scale,GOLD,"texto_forte")
	if not biography.is_empty():
		h.clickables.clear()
		var ry := 180.0*scale
		for line: Array in [["História","bio"],["Motivação","motivacao"],["Antes da prova","ritual"],["Nas palavras de " + str(draft["nome"]),"fala"]]:
			h.text(Vector2(x,ry),line[0],21*scale,GOLD,"texto_forte",-1,0,width)
			ry += 32*scale
			ry += h.para(Vector2(x,ry),biography[line[1]],24*scale,width,WHITE,"texto") + 42*scale
		button(h,Rect2(x,foot,240*scale,58*scale),"historia","{back} Voltar",true)
		return
	if editing:
		# Seis assuntos em cima; embaixo, as abas do assunto escolhido.
		var tw := width / GROUPS.size()
		for i in GROUPS.size():
			var inside := _tabs(GROUPS[i][1])
			var here := tab in inside
			var rect := Rect2(x+tw*i,135*scale,tw,43*scale)
			if here:
				h.slab(rect.grow(-2 * scale), GOLD,6*scale)
			h.text(rect.get_center(),GROUPS[i][0],22*scale,INK if here else WHITE,"destaque",0,0,tw-8)
			h.clickables.append([rect,"aba%d"%int(inside[0])])
			if not here or inside.size() < 2:
				continue
			var sw := width / inside.size()
			for k in inside.size():
				var part := Rect2(x+sw*k,180*scale,sw,38*scale)
				var on := tab == int(inside[k])
				h.text(part.get_center(),PANELS.keys()[inside[k]],20*scale,GOLD if on else DIM,"texto_forte",0,0,sw-6)
				h.draw_rect(Rect2(part.position.x, part.end.y-4*scale,sw-3,4*scale),GOLD if on else Brand.INK2)
				h.clickables.append([part,"aba%d"%int(inside[k])])
		var fields := rows()
		var rhythm := 39.5 if tab == 1 else minf(55.0, 505.0 / fields.size())
		if picking:
			_draw_picker(h, Rect2(x, 236*scale, width, 516*scale), scale)
		var first := 200.0 if tab == 11 else 235.0       # assunto de uma aba só não tem a segunda linha
		for i in (0 if picking else fields.size()):
			draw_field(h, fields[i],i, Rect2(x, (first+i*rhythm)*scale,width,(rhythm-4)*scale),scale)
		if picking:
			pass
		elif tab == 1:
			_fitness(h,sp,x,width,scale)
		elif tab == MOVEMENT:
			var hint := "A prévia está parada por causa da opção de movimento reduzido." if Hud.calm else "Os ajustes refinam o estilo sem alterar a velocidade na prova."
			h.text(Vector2(x,744*scale),hint,19*scale,DIM,"texto",-1,0,width)
		elif tab == CONTOURS:
			h.text(Vector2(x,630*scale),"O contorno muda a forma muscular e preserva peso e alcance.",19*scale,DIM,"texto",-1,0,width)
		elif tab >= UNIFORME:
			var aviso := "Vale para toda a delegação: %s." % DB.country(country)["nome"] if int(uniforme()["alcance"]) == 1 else "Só para %s." % draft["nome"]
			if kind in Molde.FIXO:
				aviso = "O regulamento desta modalidade fixa a cor e o corte."
			h.text(Vector2(x,744*scale),aviso,19*scale,DIM,"texto",-1,0,width)
		elif tab == 13 or tab == 6 and fields[row][1] in ["turbante", "piercing"]:
			h.text(Vector2(x,744*scale),"O acessório aparece nas provas compatíveis.",19*scale,DIM,"texto",-1,0,width)
		var key_text := "{l}{r} aba    {up}{down} opção    {left}{right} ajustar    {ok} ver todas"
		if picking:
			key_text = "{dir} olha no atleta    {ok} fica com esta    {back} volta como estava"
		h.hint_at(Vector2(x,768*scale),key_text,17*scale,DIM)
	else:
		h.text(Vector2(x,174*scale),"Escolha um perfil para as provas da categoria.",23*scale,DIM,"texto",-1,0,width)
		for i in PlayerLooks.SLOTS.size():
			var card: Dictionary = PlayerLooks.read(PlayerLooks.SLOTS[i])
			var sex := str(PlayerLooks.SLOTS[i]).left(1)
			var pitch := minf(82.0, 505.0 / PlayerLooks.SLOTS.size())
			var rect := Rect2(x, (205 + i*pitch)*scale, width,(pitch-6)*scale)
			var c := INK if i == index else WHITE
			h.slab(rect, WHITE if i == index else Color(Brand.INK2,0.8),13*scale)
			var y := rect.get_center().y
			var category := ("Feminino" if sex == "f" else "Masculino") + " " + str(i/2+1)
			h.text(Vector2(x+22*scale,y),category,20*scale,c,"texto_forte",-1)
			h.text(Vector2(x+width*0.31,y),"Criar atleta" if card.is_empty() else Person.full(card),26*scale,c,"destaque",-1,0,width*0.51)
			if PlayerLooks.active(sex) == PlayerLooks.SLOTS[i]:
				h.text(Vector2(x+width-18*scale,y),"Titular",18*scale,Color("#106441") if i == index else Brand.GREEN,"texto_forte",1)
			h.clickables.append([rect,"vaga%d"%i])
		h.hint_at(Vector2(x,752*scale),"{up}{down} perfil    {ok} editar",18*scale,DIM)
		button(h,Rect2(x+width-150*scale,728*scale,150*scale,46*scale),"historia","{y} História")
		if not PlayerLooks.read(slot()).is_empty():
			button(h,Rect2(x+width-315*scale,728*scale,157*scale,46*scale),"duplicar","{r} Duplicar")
			button(h,Rect2(x+width-463*scale,728*scale,140*scale,46*scale),"apagar","{l} Apagar")
	var rh := 58*scale
	var usable := editing or not PlayerLooks.read(slot()).is_empty()
	button(h,Rect2(x,foot,width*0.237,rh),"voltar","{back} Voltar")
	if picking:
		pass
	elif editing:
		button(h,Rect2(x+width*0.253,foot,width*0.185,rh),"desfazer","{y} Desfazer")
		button(h,Rect2(x+width*0.446,foot,width*0.124,rh),"refazer","Refazer")
	elif usable:
		var active := PlayerLooks.active(draft["sexo"]) == slot()
		button(h,Rect2(x+width*0.253,foot,width*0.317,rh),"usar","{x} Retirar titular" if active else "{x} Usar nas provas")
	button(h,Rect2(x+width*0.586,foot,width*0.414,rh),"aceitar" if picking else ("salvar" if editing else "editar"),
		"{ok} Ficar com esta" if picking else "{x} Salvar e usar" if editing else ("{ok} Editar atleta" if usable else "{ok} Criar atleta"),true)
	button(h,Rect2(right-253*scale,foot,145*scale,rh),"girar","{guide} Girar")
	button(h,Rect2(right-94*scale,foot,156*scale,rh),"zoom","{cam} " + ZOOMS[zoom])
	button(h,Rect2(right+76*scale,foot,177*scale,rh),"expressao","{expression} " + MOODS.values()[mood])
	if waiting:
		h.text(Vector2(right,foot-24*scale),"Atualizando modelo…",19*scale,DIM,"texto_forte")
	if confirm or erasing or typing != "":
		dialog(h,scale)


## Grade de opções: amostras para as cores, nomes em três colunas para o resto.
func _draw_picker(h: Hud, r: Rect2, s: float) -> void:
	var field: Array = rows()[row]
	var cfg: Dictionary = options(field)
	var keys := cfg.keys()
	var cols := _pick_cols()
	var lines := ceili(keys.size() / float(cols))
	h.text(r.position + Vector2(4, 14) * s, field[0], 26*s, WHITE, "destaque", -1, 0, r.size.x * 0.5)
	h.text(r.position + Vector2(r.size.x - 4*s, 14*s), str(cfg[keys[pick_i]]), 24*s, GOLD, "texto_forte", 1, 0, r.size.x * 0.48)
	var top := r.position.y + 40*s
	var cw := r.size.x / cols
	var color := _is_color(str(field[1]))
	if _is_photo(str(field[1])):
		_draw_photos(h, Rect2(r.position.x, top, r.size.x, r.size.y - 40*s), field, cfg, s)
		return
	var ch := minf(78.0*s if color else 50.0*s, (r.size.y - 46*s) / lines)
	for i in keys.size():
		var cell := Rect2(r.position.x + cw*(i%cols), top + ch*(i/cols), cw, ch).grow(-2.5*s)
		var on := i == pick_i
		h.clickables.append([cell, "op%d" % i])
		if color:
			var c := cell.get_center()
			var rad := minf(cell.size.x, cell.size.y) * 0.40
			if on:
				h.draw_circle(c, rad + 6*s, GOLD, true, -1, true)
			h.draw_circle(c, rad + 2*s, INK, true, -1, true)
			if str(keys[i]) == "":
				h.text(c, "Sem", 17*s, WHITE, "texto_forte")
			else:
				h.draw_circle(c, rad, Color.html(str(keys[i])), true, -1, true)
			continue
		h.slab(cell, WHITE if on else Color(Brand.INK2, 0.85), 8*s)
		h.text(cell.get_center(), str(cfg[keys[i]]), minf(21*s, ch*0.62), INK if on else WHITE, "texto_forte", 0, 0, cell.size.x - 12*s)


## Retratos em cinco colunas. A grade rola com a escolha, sempre com linhas inteiras.
func _draw_photos(h: Hud, r: Rect2, field: Array, cfg: Dictionary, s: float) -> void:
	var keys := cfg.keys()
	var cols := _pick_cols()
	var lines := ceili(keys.size() / float(cols))
	var trilho := 12*s
	var cw := (r.size.x - trilho) / cols
	var foto := cw - 10*s
	var ch := foto + 32*s
	var cabem := maxi(1, int(r.size.y / ch))
	var primeira := clampi(pick_i / cols - cabem / 2, 0, maxi(0, lines - cabem))
	for i in range(primeira * cols, mini(keys.size(), (primeira + cabem) * cols)):
		var cell := Rect2(r.position + Vector2(cw * (i % cols), ch * (i / cols - primeira)), Vector2(cw, ch)).grow(-2.5*s)
		var on := i == pick_i
		h.clickables.append([cell, "op%d" % i])
		h.slab(cell, GOLD if on else Color(Brand.INK2, 0.85), 8*s)
		var quadro := Rect2(cell.position + Vector2(2.5, 2.5)*s, Vector2.ONE * foto)
		var tex := _photo(str(field[1]), str(keys[i]))
		if tex != null:
			h.draw_texture_rect(tex, quadro, false, Color.WHITE if on else Color(0.93, 0.93, 0.93))
		else:
			h.draw_rect(quadro, INK)
		h.text(Vector2(cell.get_center().x, quadro.end.y + 13*s), str(cfg[keys[i]]), 18*s, INK if on else WHITE, "texto_forte", 0, 0, cell.size.x - 8*s)
	if lines > cabem:
		var barra := Rect2(r.end.x - 5*s, r.position.y + 3*s, 4*s, cabem * ch - 6*s)
		h.draw_rect(barra, Color(WHITE, 0.14))
		h.draw_rect(Rect2(barra.position + Vector2(0, barra.size.y * primeira / lines), Vector2(barra.size.x, barra.size.y * cabem / lines)), GOLD)


func _fitness(h: Hud, spec: Dictionary, x: float, width: float, s: float) -> void:
	var scores := Person.Physique.fitness(spec)
	var labels := ["Aceleração","Potência","Agilidade","Alcance","Resistência","Equilíbrio"]
	var keys := ["acceleration","power","agility","reach","endurance","balance"]
	h.text(Vector2(x+8*s,651*s),"Efeito das proporções na prova",19*s,GOLD,"texto_forte",-1)
	for i in keys.size():
		var v := snappedf(100.0*(float(scores[keys[i]])-1.0),0.1)
		var txt := ("%+.1f%%" % v).replace(".",",") if absf(v)>0.01 else "0%"
		var w := width/3.0
		var origin := Vector2(x+(i%3)*w,(675+(i/3)*33)*s)
		h.text(origin+Vector2(8,8)*s,labels[i],18*s,DIM,"texto",-1,0,w*0.62)
		h.text(origin+Vector2(w-12*s,8*s),txt,18*s,Brand.GREEN if v>0 else WHITE,"texto_forte",1,0,w*0.32)


func draw_field(h: Hud, field: Array, i: int, r: Rect2, s: float) -> void:
	var path: String = field[1]
	var cfg: Variant = options(field)
	var val: Variant = group(path).get(path.get_slice(".", path.count(".")))
	var c := INK if row == i else WHITE
	var y := r.get_center().y
	var x := r.position.x
	var w := r.size.x
	if i == row:
		h.slab(r,WHITE,10*s)
	else:
		h.draw_rect(Rect2(x,r.end.y,w,1),Color(WHITE,0.12))
	h.text(Vector2(x+17*s,y),field[0],22*s,c,"texto_forte",-1,0,w*0.405)
	var label := "Sortear" if path in ["novo","modelo"] or path.begins_with("sortear_") else ("Limpar" if path == "limpar_uniforme" else str(val))
	var cap := w*0.39
	var center := x+w*0.715
	if path == "modelo":
		label = "Escolher"
	elif cfg is Dictionary:
		label = str(cfg.get(val,"Original"))
		if path in ["pele","olhos","cabelo_cor","barba_cor"] or ((path == "luzes" or path.begins_with("uni.cor")) and val != ""):
			h.draw_circle(Vector2(x+w*0.55,y),14*s,c)
			h.draw_circle(Vector2(x+w*0.55,y),12*s,Color.html(str(val)))
			center += 25*s
			cap -= 50*s
	elif cfg is Array:
		var u := clampf(inverse_lerp(cfg[0],cfg[1],float(val)),0.0,1.0)
		var bar := Rect2(x+w*0.52,y-3*s,w*0.222,6*s)
		h.draw_rect(bar,Color(c,0.22))
		h.draw_rect(Rect2(bar.position,bar.size*Vector2(u,1)),GOLD)
		h.draw_circle(bar.position+Vector2(bar.size.x*u,3*s),7*s,c)
		center = x+w*0.837
		cap = w*0.165
		label = "%d" % roundi(u*100)
		if path.begins_with("movimento."):
			label = "%+d" % roundi(float(val)*100) if absf(float(val)) > 0.001 else "Neutro"
		match path:
			"cicatriz": label = "Sem" if u < 0.01 else "%d" % roundi(u * 20.0)
			"idade": label = "%d anos" % val
			"afastamento_mm": label = ("%.1f mm" % val).replace(".",",")
			"altura": label = "%d cm" % roundi(float(val)*100)
			"barba_comp":
				var mm := float(val) * 1000.0
				label = "%d mm" % roundi(mm) if is_equal_approx(mm, roundf(mm)) else ("%.1f mm" % mm).replace(".",",")
			"retrato.implantacao": label = ("%+.1f mm" % (float(val)*1000)).replace(".",",")
	h.text(Vector2(center,y),label,21*s,c,"texto_forte",0,0,cap)
	h.clickables.append([r,"linha/%d/0"%i])
	if cfg != null:
		h.arrow(Vector2(x+w*0.465,y),"◀",7*s,c)
		h.clickables.append([Rect2(x+w*0.417,r.position.y,w*0.096,r.size.y),"linha/%d/-1"%i])
		if cfg is Array:
			# A barra aceita o clique diretamente na posição desejada.
			var part := Rect2(x+w*0.52,r.position.y,w*0.222,r.size.y)
			h.clickables.append([part,"barra/%d"%i])
	h.arrow(Vector2(x+w*0.957,y),"▶",7*s,c)
	h.clickables.append([Rect2(x+w*0.9,r.position.y,w*0.10,r.size.y),"linha/%d/1"%i])


func dialog(h: Hud, s: float) -> void:
	h.clickables.clear()
	Ui.shade(h,0.86)
	var x := h.W*0.5 - 335*s
	var ask := confirm or erasing
	var y := h.H*0.5 - (100 if ask else 244)*s
	h.slab(Rect2(x-30*s,y-24*s,730*s,(230 if ask else 516)*s),INK,24*s)
	if ask:
		h.text(Vector2(h.W*0.5,y+50*s),"Apagar este atleta?" if erasing else "Descartar as alterações?",36*s,WHITE,"cartaz")
		button(h,Rect2(x,y+110*s,315*s,60*s),"descartar","{ok} Apagar" if erasing else "{ok} Descartar")
		button(h,Rect2(x+335*s,y+110*s,335*s,60*s),"cancelar","{back} Voltar" if erasing else "{back} Continuar editando",true)
		return
	h.text(Vector2(x,y+16*s),"Nome" if typing=="nome" else "Sobrenome",24*s,GOLD,"texto_forte",-1)
	h.text(Vector2(x,y+72*s),buffer+"|",38*s,WHITE,"destaque",-1,0,660*s)
	for i in LETTERS.length():
		var r := Rect2(x+(i%9)*75*s,y+(117+(i/9)*67)*s,68*s,60*s)
		h.slab(r,WHITE if i == cursor else Brand.INK2,8*s)
		h.text(r.get_center(),LETTERS[i] if LETTERS[i]!=" " else "Espaço", (29 if LETTERS[i]!=" " else 16)*s,INK if i == cursor else WHITE,"texto_forte")
		h.clickables.append([r,"letra%d"%i])
	button(h,Rect2(x,y+405*s,200*s,60*s),"cancelar","{back} Cancelar")
	button(h,Rect2(x+216*s,y+405*s,210*s,60*s),"apagar","{x} Apagar" if Ctl.pad else "Apagar")
	button(h,Rect2(x+442*s,y+405*s,226*s,60*s),"aceitar","{y} Confirmar" if Ctl.pad else "{ok} Confirmar",true)
