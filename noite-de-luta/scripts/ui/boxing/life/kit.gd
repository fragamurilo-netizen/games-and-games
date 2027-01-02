extends RefCounted
## As palavras e as peças que as telas das duas carreiras de boxe dividem: o nome de cada luta, conta, marca e sonho, o
## rosto de quem fala numa história e os cartazes de quem mora no mundo das carreiras (`scripts/systems/boxing_life`).

const Life := preload("res://scripts/systems/boxing_life/career.gd")
const Pug := preload("res://scripts/systems/boxing_life/pug.gd")
const Atlas := preload("res://scripts/systems/boxing_life/atlas.gd")
const Prep := preload("res://scripts/systems/boxing_life/prep.gd")
const Clinic := preload("res://scripts/systems/boxing_life/clinic.gd")

const KIND := {"casa": "Luta em casa", "teste": "Luta de teste", "estrada": "Luta na casa do rival", "cinturao": "Vale cinturão", "eliminatoria": "Eliminatória mundial",
	"mundial": "Título mundial", "defesa": "Defesa do título", "obrigatoria": "Defesa obrigatória", "unificacao": "Unificação", "revanche": "Revanche", "rival": "Contra o maior rival",
	"amador": "Boxe amador"}
## O que cada tipo de proposta quer dizer para quem vai assinar.
const KIND_SAYS := {"casa": "Cartel e nome. Luta para ganhar rodagem.", "teste": "Gente do seu tamanho. É aqui que se descobre quem é quem.",
	"estrada": "Paga mais porque a torcida e a cidade são do outro lado.", "cinturao": "Um cinturão menor abre a porta do ranking mundial.",
	"eliminatoria": "Quem vence vira desafiante obrigatório.", "mundial": "Doze rounds pelo cinturão do mundo.", "defesa": "O cinturão vai para a mesa.",
	"obrigatoria": "A entidade manda. Recusar custa o cinturão.", "unificacao": "Dois cinturões do mundo na mesma noite.", "revanche": "A conta que ficou aberta.",
	"rival": "A luta que a carreira inteira preparou."}
const RISK := ["Favoritismo grande", "Favoritismo", "Luta parelha", "Luta arriscada", "Risco grande"]
const CAMP := {"fisico": "Físico", "tecnica": "Técnica", "sparring": "Sparring", "estudo": "Estudo", "descanso": "Descanso"}
const CAMP_SAYS := {"fisico": "Corrida, escada e peso. Enche o gás e cansa.", "tecnica": "Manopla e saco no foco do camp. Melhora o boxe aos poucos.",
	"sparring": "Ritmo de luta de verdade. Cansa e pode abrir um corte.", "estudo": "Vídeo do rival com o treinador. Descansa o corpo.",
	"descanso": "Solta o corpo. Sem isso o cansaço sobe ao ringue junto."}
const FOCUS := {"jab": "Jab e distância", "curta": "Curta distância", "contra": "Contragolpe", "tronco": "Golpe no corpo", "rapidez": "Velocidade de mão", "escudo": "Defesa"}
const WHY := {"alcance": "Seu braço é maior. Jab na cara e nada de trocação curta.", "pressao": "Vem para cima o tempo todo. Espere e cobre cada entrada.",
	"folego": "O gás do outro lado acaba. Bata no corpo e deixe os últimos rounds trabalharem.", "encurtar": "De longe você perde. Entre, bata curto e não deixe respirar.",
	"mao_pesada": "Um golpe de lá decide a luta. Guarda alta e pés no lugar certo.", "lento": "Sua mão chega antes. Bata duas vezes e saia.",
	"parelho": "Não tem truque nesta. Jab, pé e calma."}
const EXTRAS := {"parceiros": "Parceiros de sparring", "preparador": "Preparador físico", "video": "Analista de vídeo", "nutri": "Nutricionista", "fisio": "Fisioterapeuta", "altitude": "Camp na altitude"}
const EXTRA_SAYS := {"parceiros": "ritmo", "preparador": "gás", "video": "leitura do rival", "nutri": "peso", "fisio": "descanso", "altitude": "gás"}
const DIETS := [["gradual", "Aos poucos"], ["regular", "Normal"], ["tardia", "No fim"]]
const PLANS := [["equilibrado", "Equilíbrio"], ["pressao", "Pressão"], ["distancia", "Distância"], ["contra", "Contragolpe"], ["corpo", "Corpo"]]
const POLICY := [["coach", "Ouvir o treinador"], ["keep", "Manter o plano"], ["late", "Guardar para o fim"]]
const ASKS := {"bolsa": ["Bolsa maior", "Mais dinheiro pela mesma luta."], "vitoria": ["Bônus de vitória", "Um valor a mais que só paga se ganhar."],
	"casa": ["Lutar em casa", "A luta vai para uma cidade do seu país."], "prazo": ["Mais tempo de camp", "Empurra a data até quatro semanas."],
	"revanche": ["Cláusula de revanche", "Se perder, a próxima já está no papel."], "hidratacao": ["Peso no dia da luta", "O rival não pode voltar muito mais pesado."],
	"ringue": ["Tamanho do ringue", "Ringue que combina com o estilo do seu lado."]}
const ANSWER := {"sim": "Aceitaram.", "meio": "Aceitaram uma parte.", "nao": "Disseram que não.", "fim": "Levantaram da mesa. A proposta acabou."}
const SLIP := {"bolsa": "Bolsa", "vitoria": "Bônus de vitória", "ingressos": "Ingressos vendidos", "multa": "Multa da balança", "treinador": "Treinador", "empresario": "Empresário",
	"cutman": "Cutman", "entidade": "Taxa da entidade", "exames": "Exames e licença", "camp": "Camp", "imposto": "Imposto"}
const LEDGER := {"luta": "Bolsa da luta", "luvas": "Luvas de contrato", "comissoes": "Comissões", "comissao": "Comissão", "multa_contrato": "Multa de contrato", "premio": "Prêmio de torneio",
	"vida": "Vida", "compra": "Compra", "acordo": "Acordo", "bolsas": "Bolsas da sua noite", "bilheteria": "Bilheteria", "salao": "Aluguel do salão", "garimpo": "Procura de talentos",
	"mudanca": "Mudança", "venda": "Venda de contrato", "camp": "Reforços do camp"}
const PLACE := {"sobrancelha": "Corte no supercílio", "palpebra": "Corte na pálpebra", "olheira": "Corte embaixo do olho", "maca": "Corte na maçã do rosto", "mandibula": "Corte na mandíbula",
	"testa": "Corte na testa", "nariz_corte": "Corte no nariz", "boca": "Corte na boca", "queixo": "Corte no queixo", "nariz": "Nariz quebrado", "mao": "Mão quebrada",
	"costela": "Costela trincada", "olho": "Retina", "olho_fechado": "Olho fechado"}
const CHART := {"cortes": "Supercílios", "maos": "Mãos", "nariz": "Nariz", "visao": "Visão", "cabeca": "Cabeça"}
const GRADE := ["Bem", "Atenção", "Preocupa", "Grave"]
const MARKS := {"canhotos": ["Lê canhotos", "Enxerga o jab que vem do outro lado."], "finalizador": ["Fecha a luta", "Quando o rival balança, acabou."],
	"maratona": ["Pulmão de doze", "Os últimos rounds são os melhores."], "coracao": ["Levanta e vence", "Já foi ao chão e voltou para ganhar."],
	"contragolpe": ["Cobra o erro", "Cada entrada mal feita do rival custa caro."], "tronco": ["Fura costela", "O corpo do rival cai antes da cabeça."],
	"volume": ["Mão que não para", "Solta golpe do primeiro ao último sino."], "estrada": ["Casa dos outros", "Vaia não pesa nas pernas."],
	"estudioso": ["Cabeça de treinador", "Sobe ao ringue sabendo o que vem."], "escola": ["Não leva soco", "Sai da luta com o rosto limpo."],
	"pressao": ["Corta o ringue", "Não deixa o rival respirar."], "queda": ["Mão de pedra", "Todo mundo sabe o que acontece se entrar."]}
const DREAMS := {"estreia": "Vencer a estreia", "sem_emprego": "Viver só do boxe", "cinco": "Cinco vitórias", "nacional": "Cinturão nacional", "casa_mae": "Casa para a família",
	"continental": "Cinturão continental", "dez_invicto": "Dez lutas, dez vitórias", "fora": "Vencer na casa do rival", "top15": "Entrar no ranking mundial", "rival": "Vencer o maior rival",
	"eliminatoria": "Vencer uma eliminatória", "mundial": "Cinturão mundial", "em_casa": "Lutar pelo título em casa", "tres_defesas": "Três defesas de título", "unificar": "Unificar cinturões",
	"milhao": "O primeiro milhão", "duas_categorias": "Cinturão em duas categorias", "indiscutivel": "Os quatro cinturões", "vinte_nocautes": "Vinte nocautes", "parar_bem": "Parar com saúde e dinheiro"}
const GOALS := {"primeiro": "Assinar o primeiro contrato", "vitoria": "Primeira vitória da casa", "dez": "Dez vitórias da casa", "nacional": "Um cinturão nacional", "noite": "Promover uma noite",
	"sala": "Alugar uma sala", "seis": "Cuidar de seis boxeadores", "top15": "Alguém no ranking mundial", "comissao": "Cem mil em comissões", "garimpo": "Do bairro ao cinturão mundial",
	"mundial": "Um cinturão mundial", "escritorio": "Escritório de verdade", "dois_cinturoes": "Dois cinturões na mesma cintura", "ano": "Empresário do ano", "milhao": "Um milhão em caixa",
	"indiscutivel": "Os quatro cinturões", "tres_campeoes": "Três cinturões na casa ao mesmo tempo", "agencia": "Agência própria", "lotada": "Casa lotada", "salao": "Salão da Fama"}
const JOBS := {"": "Só o boxe", "entregas": "Entregas de moto", "obra": "Obra", "cozinha": "Cozinha", "aulas": "Aulas particulares", "academia": "Turma da academia", "seguranca": "Segurança"}
const LIVING := ["Quarto na academia", "Quarto e cozinha", "Apartamento simples", "Bairro bom", "Vida de estrela", "Vida de luxo"]
const THINGS := {"moto": "Moto", "carro": "Carro", "apartamento": "Apartamento", "casa_mae": "Casa para a família", "relogio": "Relógio de ouro", "academia": "Academia própria", "casa": "Casa própria",
	"predio": "Prédio de aluguel", "mansao": "Mansão"}
const CUPS := {"bairros": "Torneio dos Bairros", "estadual": "Estadual", "nacional": "Nacional", "continental": "Continental", "mundial": "Mundial Amador", "jogos": "Grandes Jogos"}
const MEDALS := ["", "Ouro", "Prata", "Bronze"]
const KIN := {"mae": "Mãe", "pai": "Pai", "avo": "Avó", "irmao": "Irmão", "irma": "Irmã"}
const BOND := {"treinador": "Treinador", "empresario": "Empresário", "familia": "Família", "par": "Em casa", "amigo": "Amizade", "torcida": "Torcida", "promotora": "Promotora"}
const AGENT := {"parente": ["Alguém da família", "Cobra pouco e defende você com unhas e dentes. Não conhece ninguém."], "local": ["Empresário do bairro", "Tem os telefones da cidade e da região."],
	"veterano": ["Veterano do boxe", "Anda no meio faz trinta anos. Devagar e certo."], "advogada": ["Advogada", "Lê cada linha do contrato. Negocia melhor do que qualquer um."],
	"figurao": ["Figurão", "Abre qualquer porta do mundo. Confira os recibos."]}
## Jeito de cada treinador, na ordem de `way`.
const WAYS := ["Grita pouco, cobra muito", "Escola antiga, repetição", "Estuda vídeo até de madrugada", "Pai de todo mundo", "Dorme na academia"]
const COACH_LEVEL := ["", "Do bairro", "Respeitado na cidade", "De nome no país", "De campeões", "Lenda do corner"]
const VACANT := {"aposentadoria": "com a aposentadoria", "subiu": "com a mudança de categoria", "mudou": "com a mudança de categoria", "prazo": "porque a defesa obrigatória não saiu", "balanca": "na balança"}
const LEFT := {"fim": "O contrato acabou.", "dispensa": "Foi dispensa.", "venda": "O contrato foi vendido.", "assedio": "Outro empresário levou.", "parou": "Parou de lutar.", "quit": "Parou de lutar."}


# ---------------------------------------------------------------- a luta no papel

static func belts(list: Array) -> String:
	return Life.belt_names(list)


## Em inglês o nome da região continua com maiúscula no meio da frase.
static func _region(ix: int) -> String:
	var words := I18n.t(Atlas.REGIONS[ix])
	return words if I18n.lang == "en" else words.to_lower()


static func minor_name(key: String) -> String:
	var what := key.get_slice(":", 2)
	match key.get_slice(":", 1):
		"n": return I18n.t("Título nacional")
		"c": return I18n.t("Título %s") % _region(int(what))
	return I18n.t("Título internacional %s") % Life.BODIES[int(what)][0]


## O que está em jogo numa proposta ou luta marcada.
static func stake(o: Dictionary) -> String:
	var list: Array = o.get("belts", [])
	if not list.is_empty():
		if o.has("unify"):
			return I18n.t("Unificação") + " " + belts(list)
		return (I18n.t("Defesa obrigatória") if o.kind == "obrigatoria" else I18n.t("Cinturão")) + " " + belts(list)
	if int(o.get("elim", -1)) >= 0:
		return I18n.t("Eliminatória %s") % Life.BODIES[int(o.elim)][0]
	if String(o.get("minor", "")) != "":
		return minor_name(String(o.minor))
	return I18n.t(String(KIND[o.kind]))


static func risk(n: int) -> Array:
	return [I18n.t(RISK[n]), [UIColors.GREEN, UIColors.GREEN, UIColors.MUTED, UIColors.ORANGE, UIColors.RED][n]]


static func odds(v: float) -> Array:
	if v > 0.72:
		return [I18n.t("Quase certo"), UIColors.GREEN]
	if v > 0.48:
		return [I18n.t("Boa chance"), UIColors.GREEN]
	return [I18n.t("Difícil"), UIColors.ORANGE] if v > 0.26 else [I18n.t("Quase impossível"), UIColors.RED]


static func method(key: String, at: int) -> String:
	match key:
		"KO", "TKO": return I18n.t("nocaute no %s round") % Fmt.ordinal(at)
		"DD": return I18n.t("decisão dividida")
		"EMP": return I18n.t("empate")
	return I18n.t("pontos")


static func method_ix(ix: int, at: int) -> String:
	return method(String(Life.METHODS.keys()[ix]), at)


## "7º do mundo", "C", "Sem ranking": a posição em poucas letras.
static func place(l: Life, id: int) -> String:
	var n := l.rank_of(id)
	return "C" if n == 0 else (str(n) if n <= Life.TOP else "")


static func rank_words(l: Life, id: int) -> String:
	var n := l.rank_of(id)
	if n == 0:
		return BoxKit.crown(l, l.figure(id))
	return I18n.t("%s do mundo") % Fmt.ordinal(n)


static func record(p: Pug) -> String:
	return p.record() if p.fights() > 0 or p.ama[0] + p.ama[1] == 0 else I18n.t("%d-%d no amador") % [p.ama[0], p.ama[1]]


static func kos(p: Pug) -> String:
	return Fmt.plural(p.rec[Pug.KW], "nocaute", "nocautes")


static func years(l: Life, p: Pug) -> String:
	return Fmt.plural(int(p.age(l.w.week)), "ano", "anos")


static func city(ix: int) -> String:
	return I18n.t(String(Atlas.CITIES[ix][0]))


static func house(ix: int) -> String:
	return String(Atlas.HOUSES[ix][Atlas.H_NAME]) if ix >= 0 else I18n.t("Sua promotora")


static func nation(code: String) -> String:
	return I18n.t(DataDB.nation_name(code))


static func in_weeks(n: int) -> String:
	if n <= 0:
		return I18n.t("nesta semana")
	return I18n.t("semana que vem") if n == 1 else I18n.t("em %d semanas") % n


static func dec(v: float) -> String:
	return Fmt.dec(v, 1)


static func kg(v: float) -> String:
	return Fmt.dec(v, 1) + " kg"


static func cup_stage(rounds: int, at: int) -> String:
	return I18n.t(["Final", "Semifinal", "Quartas de final", "Oitavas de final", "Primeira fase", "Primeira fase"][clampi(rounds - at - 1, 0, 5)])


static func style(key: String) -> String:
	return I18n.t(String(Life.STYLES[key]))


## O estilo e a mão da frente.
static func guard(l: Life, p: Pug) -> String:
	return style(p.style) + (", " + I18n.t("canhota" if l.fem(p.div) else "canhoto") if p.left else "")


# ---------------------------------------------------------------- cartazes

static func duel(l: Life, o: Dictionary, see := Callable(), upright := 0.43, tabs := true, share := 1.0) -> MatchPoster:
	var p := BoxKit.duel(l.w, l.figure(int(o.a)), l.figure(int(o.b)), see, upright, tabs, share)
	p.tag = "Da casa" if l.mode == "empresario" else "Você"
	p.mine = 0
	dress(p, l, o)
	return p


static func dress(p: MatchPoster, l: Life, o: Dictionary) -> void:
	var when := int(o.week) if int(o.get("week", 0)) > 0 else l.w.week + int(o.lead)
	p.set_night(BoxKit.look(o.get("belts", [])), stake(o), GameWorld.fight_date_text(when, false), city(int(o.city)), BoxKit.foot(int(o.d), int(o.rounds)))


static func solo(l: Life, id: int, head: String, low: String, upright := 0.43, tabs := true, share := 1.0) -> MatchPoster:
	return BoxKit.solo(l, l.figure(id), head, low, upright, tabs, share)


## Uma pessoa fora do ringue no cartaz: o papel dela no alto, o nome embaixo.
static func person(who: Dictionary, upright := 0.34, tabs := true) -> AthletePoster:
	var p := AthletePoster.new()
	p.world = who.get("world", null)
	p.people = [who.fighter] if who.get("fighter") != null else [who.sheet]
	p.look = BoxKit.look()
	p.headline = String(who.name)
	# O espaço do outro lado segura o papel da pessoa na ponta, longe do cabelo.
	p.high = [String(who.get("role", "")), " "]
	p.foot = [String(who.get("low", "")), "", String(who.get("far", ""))]
	BoxKit.tall(p, upright, tabs, 0.92)
	p._make()
	return p


## Cartaz pequeno de um boxeador da casa: o nome grande e uma linha.
static func card(l: Life, id: int, why: String, go := Callable()) -> AthletePoster:
	var f := l.figure(id)
	var p := BoxKit.card(l, f, why)
	return p.open(go, f.display_name()) if go.is_valid() else p


# ---------------------------------------------------------------- gente

## Ficha de retrato de quem não luta. `seed` decide o rosto para sempre.
static func sheet(seed: int, land: String, fem: bool, age: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return {"face": seed, "eth": int(NameGenerator.pick_origin(rng, land, fem, 0.0)["eth"]), "age": age, "fem": fem, "role": ""}


static func coach(t: Dictionary) -> Dictionary:
	return {"name": "%s %s" % [t.first, t.last], "role": I18n.t("Treinador"), "sheet": sheet(int(t.seed), String(t.nation), false, int(t.age)), "low": I18n.t(COACH_LEVEL[int(t.level)])}


static func boss(ix: int) -> Dictionary:
	var h: Array = Atlas.HOUSES[ix]
	return {"name": String(h[Atlas.H_BOSS]), "role": String(h[Atlas.H_NAME]), "sheet": sheet(hash(h[Atlas.H_BOSS]) & 0x7FFFFFFF, String(h[Atlas.H_NATION]), ix in Atlas.LADIES, 52)}


static func boxer(l: Life, id: int, role := "") -> Dictionary:
	var f := l.figure(id)
	if f == null:
		return {}
	return {"name": f.short_name(), "role": role, "fighter": f, "world": l.w, "low": l.pug(id).record(), "far": BoxKit.weight(l.div_of(id))}


## Uma linha de gente que não luta, com o rosto na tinta do papel.
static func person_row(who: Dictionary, go := Callable()) -> PaperRow:
	if who.get("fighter") != null:
		return PaperRow.of(who.world, who.fighter, go)
	var r := PaperRow._blank(String(who.name), String(who.name), go)
	var s: Dictionary = who.sheet
	r._face.setup({"seed": int(s.face), "eth": int(s.eth), "age": int(s.age), "look": {"fem": 1, "staff_role": ""} if bool(s.fem) else {"staff_role": ""}, "suit": true, "accent": BoxKit.MUSTARD}, 128)
	r._face.custom_minimum_size = Vector2.ZERO
	return r


## Quem fala, com o rosto recortado e a frase entre aspas: o treinador, o empresário, a promotora.
static func says(who: Dictionary, text: String) -> HBoxContainer:
	var h := UIKit.hbox(UITokens.S2)
	var face: Portrait
	if who.get("fighter") != null:
		face = FightKit.cutout(who.world, who.fighter, 92, false, 1.1)
	else:
		face = FightKit.staff_portrait(who.sheet, 92, BoxKit.MUSTARD)
		face.cutout = true
	face.size_flags_vertical = Control.SIZE_SHRINK_END
	h.add_child(face)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(PosterLabel.make(String(who.name), 27, UIColors.TEXT, 96.0))
	v.add_child(plain("“%s”" % text, "Body"))
	h.add_child(v)
	return h


## Um texto que já chegou traduzido e quebra linha.
static func plain(text: String, kind := "", tint := Color(0, 0, 0, 0)) -> Label:
	var q := UIKit.label(text, kind, true)
	q.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if tint.a > 0.0:
		q.add_theme_color_override(&"font_color", UIColors.ink(tint))
	return q


## O que mudou, em verde e vermelho, com o assunto na frente.
static func moved(words: String, list: Array) -> Control:
	var v := UIKit.vbox(2)
	if words != "":
		v.add_child(UIKit.section_header(words))
	v.add_child(PressKit.effects(list))
	return v


# ---------------------------------------------------------------- efeitos em palavras

## Cada mudança vira [texto, sobe?]. O que piora a saúde é dito pelo que ela perde.
static func effects(list: Array) -> Array:
	var out: Array = []
	for it: Array in list:
		var key := String(it[0])
		var v := float(it[1])
		if absf(v) < 0.05 and key != "cut":
			continue
		var n := maxi(1, roundi(absf(v)))
		var words := ""
		var good := v > 0.0
		match key:
			"money": words = BoxKit.cash(absi(roundi(v)))
			"moral": words = I18n.t("%d de moral") % n
			"cond": words = I18n.t("%d de físico") % n
			"load":
				words = I18n.t("%d de descanso") % n
				good = not good
			"gas": words = I18n.t("%d de gás") % n
			"ritmo": words = I18n.t("%d de ritmo") % n
			"leitura": words = I18n.t("%d de leitura do rival") % n
			"hand":
				words = I18n.t("saúde das mãos")
				good = not good
			"head":
				words = I18n.t("saúde da cabeça")
				good = not good
			"eye":
				words = I18n.t("visão")
				good = not good
			"fame": words = I18n.t("%d de fama") % n
			"rel_treinador": words = I18n.t("%d com o treinador") % n
			"rel_empresario": words = I18n.t("%d com o empresário") % n
			"rel_familia": words = I18n.t("%d com a família") % n
			"rel_par": words = I18n.t("%d em casa") % n
			"rel_amigo": words = I18n.t("%d de amizade") % n
			"rel_promotora": words = I18n.t("%d com a promotora") % n
			"rel_torcida": words = I18n.t("%d com a torcida") % n
			"rep": words = I18n.t("%d de nome na praça") % n
			"olho": words = I18n.t("olho para talento")
			"nego": words = I18n.t("negociação")
			"cuidado": words = I18n.t("cuidado com gente")
			"contatos": words = I18n.t("contatos")
			"ties": words = I18n.t("%d com as promotoras") % n
			"trust": words = I18n.t("%d de confiança") % n
			"all_trust": words = I18n.t("%d de confiança de todos") % n
			"cut": words = I18n.t("%d%% na sua parte") % maxi(1, roundi(absf(v) * 100.0))
			_:
				if key.begins_with("at_"):
					words = BoxKit.skill(key.substr(3)).to_lower()
		if words != "":
			out.append([words, good])
	return out


## O que o treino deixou nos atributos, do maior para o menor.
static func growth(g: Dictionary, limit := 5) -> Array:
	var list: Array = []
	for key: String in g:
		if absf(float(g[key])) >= 0.05:
			list.append([key, float(g[key])])
	list.sort_custom(func(x: Array, y: Array) -> bool: return absf(x[1]) > absf(y[1]))
	return list.slice(0, limit).map(func(it: Array) -> Array: return ["%s %s" % [dec(absf(it[1])), BoxKit.skill(it[0]).to_lower()], it[1] > 0.0])


# ---------------------------------------------------------------- frases do mundo

static func feed_line(l: Life, x: Dictionary) -> String:
	var who := l.name_of(int(x.ids[0]))
	match String(x.kind):
		"luta":
			var b: Dictionary = x.luta
			var side := int(b.r[0])
			if side < 0:
				return I18n.t("%s e %s empatam") % [l.name_of(int(b.a)), l.name_of(int(b.b))]
			var win := l.name_of(int(b.a if side == 0 else b.b))
			var out := l.name_of(int(b.b if side == 0 else b.a))
			var how := method_ix(int(b.r[1]), int(b.r[2]))
			if not (b.belts as Array).is_empty():
				return I18n.t("%s vence %s por %s e fica com o cinturão %s") % [win, out, how, belts(b.belts)]
			if int(b.elim) >= 0:
				return I18n.t("%s vence %s por %s e espera o título da %s") % [win, out, how, Life.BODIES[int(b.elim)][0]]
			return (I18n.t("Surpresa: %s vence %s por %s") if x.get("zebra", false) else I18n.t("%s vence %s por %s")) % [win, out, how]
		"cancelada":
			var other := int(x.ids[1]) if int(x.quem) == int(x.ids[0]) else int(x.ids[0])
			return I18n.t("%s se machuca no treino e a luta com %s cai") % [l.name_of(int(x.quem)), l.name_of(other)]
		"obrigatoria": return I18n.t("%s é desafiante obrigatório da %s") % [who, Life.BODIES[int(x.k[0])][0]]
		"vago": return I18n.t("O cinturão %s fica vago %s") % [belts(x.k), I18n.t(String(VACANT.get(x.get("porque", ""), "")))]
		"subiu": return I18n.t("%s sobe para %s") % [who, BoxKit.weight(int(x.d))]
		"aposentou": return I18n.t("%s pendura as luvas") % who
	return ""


static func diary_line(row: Array) -> String:
	var a: Dictionary = row[2]
	match String(row[1]):
		"inicio": return I18n.t("Tudo começa em %s.") % a.cidade
		"profissional": return I18n.t("Primeiro dia de boxe profissional.")
		"medalha": return I18n.t("%s no %s.") % [I18n.t(MEDALS[int(a.medalha)]), I18n.t(String(CUPS[a.copa]))]
		"torneio": return I18n.t("Fora do %s antes da medalha.") % I18n.t(String(CUPS[a.copa]))
		"rival": return I18n.t("%s vira o nome a bater.") % a.rival
		"promotora": return I18n.t("Contrato com a %s.") % a.casa
		"empresario": return I18n.t("%s passa a cuidar dos negócios.") % a.nome
		"treinador": return I18n.t("%s assume o corner.") % a.nome
		"assinou": return I18n.t("Luta assinada com %s.") % a.rival
		"academia": return I18n.t("A academia própria abre as portas.")
		"categoria": return I18n.t("Nova categoria: %s.") % BoxKit.weight(int(a.div))
		"sonho": return I18n.t("Sonho realizado: %s.") % I18n.t(String(DREAMS[a.key])).to_lower()
		"meta": return I18n.t("Meta cumprida: %s.") % I18n.t(String(GOALS[a.key])).to_lower()
		"escritorio": return I18n.t("O negócio começa em %s.") % a.cidade
		"contratou": return I18n.t("%s assina com a casa.") % a.nome
		"renovou": return I18n.t("%s renova o contrato.") % a.nome
		"saiu": return I18n.t("%s deixa a casa.") % a.nome + " " + I18n.t(String(LEFT.get(a.why, "")))
		"escapou": return I18n.t("%s, que passou pela sua mesa, ganha um cinturão mundial.") % a.nome
		"fim": return I18n.t("Última página da carreira no ringue.")
		"luta":
			var how := method(String(a.metodo), int(a.round))
			var line := ""
			if a.has("nome"):
				line = (I18n.t("%s empata com %s.") % [a.nome, a.rival]) if int(a.res) < 0 else ((I18n.t("%s vence %s por %s.") if int(a.res) == 0 else I18n.t("%s perde para %s por %s.")) % [a.nome, a.rival, how])
			else:
				line = (I18n.t("Empate com %s.") % a.rival) if int(a.res) < 0 else ((I18n.t("Vitória sobre %s por %s.") if int(a.res) == 0 else I18n.t("Derrota para %s por %s.")) % [a.rival, how])
			if not (a.belts as Array).is_empty():
				line += " " + I18n.t("Valia o cinturão %s.") % belts(a.belts)
			elif String(a.get("minor", "")) != "":
				line += " " + minor_name(String(a.minor)) + "."
			return line
	return ""


## O que mudou enquanto o tempo andou, uma linha por notícia.
static func news_line(l: Life, x: Dictionary) -> String:
	match String(x.kind):
		"sonho": return I18n.t("Sonho realizado: %s.") % I18n.t(String(DREAMS[x.key])).to_lower()
		"meta": return I18n.t("Meta cumprida: %s.") % I18n.t(String(GOALS[x.key])).to_lower()
		"escapou": return I18n.t("%s, que passou pela sua mesa, ganha um cinturão mundial.") % l.name_of(int(x.id))
		"turma":
			if int(x.belts) != 0:
				return (I18n.t("%s, da sua geração, ganha uma luta de cinturão.") if int(x.res) > 0 else I18n.t("%s, da sua geração, perde uma luta de cinturão.")) % l.name_of(int(x.id))
			return I18n.t("%s, da sua geração, perde uma luta.") % l.name_of(int(x.id))
	return ""


# ---------------------------------------------------------------- contas no papel

## O contracheque, linha por linha, com o que sobrou no pé.
static func slip(s: Dictionary, title: String, more: Array = []) -> PaperSheet:
	var rows: Array = []
	for it: Array in s.lines:
		rows.append([I18n.t(String(SLIP[it[0]])), BoxKit.cash(int(it[1]))])
	rows.append_array(more)
	rows.append([I18n.t("No bolso"), BoxKit.cash(int(s.net))])
	return PaperSheet.of(PaperTable.make(title, [""], rows).bill())


static func wound(it: Array) -> String:
	var words := I18n.t(String(PLACE.get(it[0], it[0])))
	if it.size() > 3 and int(it[3]) != 0:
		words += " " + (I18n.t("direito") if int(it[3]) > 0 else I18n.t("esquerdo")) if it[0] != "mao" else " " + (I18n.t("direita") if int(it[3]) > 0 else I18n.t("esquerda"))
	if it.size() > 4 and int(it[4]) > 0:
		words += ", " + Fmt.plural(int(it[4]), "ponto", "pontos")
	return words
