class_name Signature
extends RefCounted
## O que deixa cada lutador único além dos números: o golpe da casa (`Fighter.sig`, um golpe do
## motor ou uma finalização), o jeito na encarada e a comemoração. Tudo sai do repertório do
## estilo, dos atributos e do id do lutador: nada de sorteio do mundo.
##
## No motor (FightEngine): o golpe da casa sai mais vezes e com um pouco mais de precisão, e a
## narração reconhece quando ele decide. Na ficha: aparece na Ficha, junto da personalidade.

const STRIKE_SIGS := ["overhand", "gancho", "uppercut", "direto", "chute_alto", "chute_corpo", "chute_baixo", "chute_panturrilha",
	"chute_rodado", "chute_giratorio", "backfist", "superman", "joelhada", "cotovelada", "joelhada_voadora",
	"chute_lateral", "chute_machado", "cotovelada_giratoria", "chute_pergunta", "chute_meia_lua", "chute_voador",
	"cotovelada_ascendente", "chute_interno", "chute_gancho", "cotovelada_descendente"]
const NAMES := {"jab": "Jab", "direto": "Direto", "gancho": "Gancho", "uppercut": "Uppercut", "overhand": "Overhand",
	"chute_baixo": "Chute baixo", "chute_corpo": "Chute no corpo", "chute_alto": "Chute alto", "chute_frontal": "Chute frontal",
	"joelhada": "Joelhada", "cotovelada": "Cotovelada", "chute_panturrilha": "Chute na panturrilha", "chute_obliquo": "Chute oblíquo",
	"chute_giratorio": "Chute giratório", "chute_rodado": "Chute rodado", "backfist": "Backfist giratório", "superman": "Superman punch",
	"joelhada_voadora": "Joelhada voadora", "chute_lateral": "Chute lateral", "chute_machado": "Chute machado",
	"cotovelada_giratoria": "Cotovelada giratória", "gancho_tras": "Cruzado de direita", "chute_troca": "Chute de troca",
	"chute_frontal_rosto": "Chute frontal no rosto", "chute_pergunta": "Chute brasileiro", "chute_interno": "Chute por dentro da coxa",
	"chute_meia_lua": "Meia-lua de compasso", "chute_voador": "Chute voador girando", "cotovelada_ascendente": "Cotovelada subindo", "chute_gancho": "Chute gancho",
	"cotovelada_descendente": "Cotovelada de cima para baixo", "palmada": "Palmada",
	"joelhada_coxa": "Joelhada na coxa", "mata_leao": "Mata-leão", "chave_braco": "Chave de braço", "triangulo": "Triângulo",
	"guilhotina": "Guilhotina", "kimura": "Kimura", "americana": "Americana", "katagatame": "Katagatame", "darce": "D'arce",
	"anaconda": "Anaconda", "omoplata": "Omoplata", "chave_calcanhar": "Chave de calcanhar", "chave_joelho": "Chave de joelho",
	"botinha": "Botinha", "norte_sul": "Estrangulamento norte-sul", "neck_crank": "Chave de pescoço", "ezekiel": "Ezequiel", "twister": "Twister"}
const CELEBRATIONS := [
	"Sobe na grade e encara o público",
	"Dá um mortal para trás",
	"Ajoelha e aponta para o céu",
	"Faz reverência para o adversário",
	"Corre em volta do octógono",
	"Bate no peito e grita para a torcida",
	"Abraça o córner antes de tudo",
	"Comemora em silêncio, braços cruzados",
	"Imita o gesto de um cinturão na cintura",
	"Dança no centro do octógono",
]
const HABITS := [
	"Encara sem piscar",
	"Toca as luvas no começo de cada round",
	"Provoca de mãos baixas",
	"Entra dançando",
	"Reza no canto antes de começar",
	"Pula sem parar na encarada",
	"Bate as luvas e aponta para o adversário",
	"Fica de costas na encarada",
	"Sorri quando apanha",
	"Fala com o adversário o tempo todo",
]


## Garante o golpe da casa (saves antigos e lutadores novos). Striker escolhe pelo que mais faz
## e pela escola; grappler pela finalização favorita do estilo.
static func ensure(f: Fighter) -> String:
	if f.sig != "":
		return f.sig
	var p := Styles.profile(f)
	var stand := f.a("maos") + f.a("chutes") + f.a("clinch") * 0.5 + f.a("potencia") * 0.5
	var ground := f.a("finalizacao") * 1.6 + f.a("por_baixo") * 0.6 + f.a("por_cima") * 0.4
	var r := absi(hash([f.id, f.face_seed, "assinatura"]))
	if ground > stand * 0.95:
		var subs: Dictionary = p["subs"]
		var best := ""
		var bv := -1.0
		for k: String in subs:
			var v := float(subs[k]) * (1.0 + float((r + k.hash()) % 100) / 140.0)
			if v > bv:
				bv = v
				best = k
		f.sig = best if best != "" else "mata_leao"
		return f.sig
	var best2 := ""
	var bv2 := -1.0
	for k: String in STRIKE_SIGS:
		var skill := String((FightEngine.STRIKES[k] as Dictionary)["skill"])
		var v2 := Styles.strike_mult(p, k) * pow(f.a(skill) / 60.0, 2.0) * float((FightEngine.STRIKES[k] as Dictionary)["pow"])
		if k in FightEngine.SPINNING or k in ["joelhada_voadora", "superman", "chute_machado", "chute_pergunta"]:
			v2 *= 0.35 if f.a(skill) < 70.0 else 0.8
		# Golpe de escola só vira marca de quem vem da escola que ensina.
		if k in ["chute_lateral", "chute_machado", "cotovelada_giratoria", "chute_pergunta", "chute_meia_lua", "chute_voador",
				"cotovelada_ascendente", "chute_interno", "chute_gancho", "cotovelada_descendente"] and Styles.strike_mult(p, k) < 1.5:
			continue
		v2 *= 1.0 + float((r + k.hash()) % 100) / 120.0
		if v2 > bv2:
			bv2 = v2
			best2 = k
	f.sig = best2 if best2 != "" else "direto"
	return f.sig


static func name_of(f: Fighter) -> String:
	var k := ensure(f)
	return String(NAMES.get(k, k))


static func is_strike(k: String) -> bool:
	return FightEngine.STRIKES.has(k)


static func celebration(f: Fighter) -> String:
	var i := absi(hash([f.id, "comemoracao"])) % CELEBRATIONS.size()
	if Persona.has(f, "humilde") and i in [0, 5, 8]:
		i = 3
	elif Persona.has(f, "showman") and i in [3, 7]:
		i = 1
	return String(CELEBRATIONS[i])


static func habit(f: Fighter) -> String:
	var i := absi(hash([f.id, "jeito"])) % HABITS.size()
	if Persona.has(f, "frio") and i in [3, 5, 9]:
		i = 0
	elif Persona.has(f, "falastrao") and i in [0, 1, 4]:
		i = 9
	return String(HABITS[i])


# --- Noite da luta (1.73): a entrada, o ritual no canto e o microfone -------------------------
# Cada lutador tem a música dele, o jeito de atravessar a arena, o gesto antes do primeiro round,
# o jeito de falar na entrevista e uma frase que repete. Sai do id, da personalidade, da terra e
# da escola, num sorteio próprio (nada de w.rng), e é sempre o mesmo para o mesmo lutador.

## Jeito de entrar na arena (o palco anda cada um de um jeito; a ficha diz em palavras).
const ENTRANCES := {
	"escuta": "Pede mais barulho com a luva na orelha",
	"saudacao": "Saúda as arquibancadas e toca o peito",
	"ombros": "Solta os ombros e roda o tronco a caminho da grade",
	"esquiva": "Balança o tronco e ensaia esquivas no corredor",
	"respira": "Abre os braços e controla a respiração antes da luta",
	"punhos": "Bate as luvas no ritmo da música",
	"bandeira": "Entra levando a bandeira do país no alto",
	"festa": "Entra dançando e chamando a torcida com o punho no alto",
	"concentrado": "Entra devagar, de cabeça baixa, sem olhar para ninguém",
	"agitado": "Entra socando o ar, sem conseguir ficar parado",
	"intimidador": "Entra encarando a câmera, passo lento e peito aberto",
	"oracao": "Entra de mãos juntas, rezando baixinho",
	"capuz": "Entra de capuz, o rosto na sombra",
}
## O gesto no canto antes do primeiro round (o palco faz na apresentação).
const RITUALS := {
	"sinal_da_cruz": "Faz o sinal da cruz antes de começar",
	"aponta_ceu": "Ergue o dedo para o céu antes de começar",
	"ajoelha": "Ajoelha no canto e toca a lona",
	"reverencia": "Faz reverência para o adversário e para a torcida",
	"wai_kru": "Faz a saudação do muay thai no canto",
	"tapa": "Dá tapas no próprio rosto para acordar",
	"grito": "Solta um grito para a torcida",
	"pulos": "Dá pulos altos no canto, joelho no peito",
}
## Como fala no microfone (a entrevista depois da luta segue esse jeito).
const VOICES := {
	"provocador": "Provoca no microfone",
	"humilde": "Agradece e elogia o adversário",
	"seco": "Responde com poucas palavras",
	"emotivo": "Se emociona falando da família",
	"religioso": "Agradece a Deus em toda entrevista",
	"brincalhao": "Faz piada até depois de apanhar",
}
## A frase que ele sempre repete (por jeito de falar). Frases comuns, de ninguém em particular.
const PHRASES := {
	"provocador": ["Pode mandar o próximo.", "Eu avisei a semana inteira.", "Quem duvidou, assiste de novo.", "Essa categoria tem dono.",
		"Fala menos e treina mais.", "Eu não vim para participar."],
	"humilde": ["É trabalho, todo dia.", "Ninguém vence sozinho.", "Cada luta é uma aula.", "Respeito todos, não temo ninguém.",
		"O tatame não mente."],
	"seco": ["Fiz o meu trabalho.", "Próximo.", "Treino é treino, luta é luta.", "Sem conversa.", "Vim, lutei, vou para casa."],
	"emotivo": ["Essa é para a minha mãe.", "Tudo o que eu tenho é a minha família.", "Lembrei de onde eu vim.", "Valeu cada madrugada.",
		"Meu pai está vendo isso."],
	"religioso": ["Deus na frente, sempre.", "A fé me trouxe até aqui.", "Gratidão por tudo.", "Nada acontece fora da hora certa."],
	"brincalhao": ["Hoje tem churrasco!", "Mãe, eu tô na TV!", "Alguém viu meu protetor bucal?", "Já posso comer pizza?",
		"Agora eu vou dormir uma semana."],
}
## Gêneros da música de entrada por terra (cultura do lutador ou país).
const GENRES := {
	"BRA": ["funk", "rap nacional", "pagode", "sertanejo", "forró", "rock", "trap", "samba-rock"],
	"USA": ["hip-hop", "rock", "country", "metal", "trap"],
	"latam": ["reggaeton", "rock latino", "cumbia", "trap latino"],
	"mx": ["corrido", "reggaeton", "rock latino"],
	"cauc": ["música do Cáucaso", "rap russo", "eletrônica", "canto de guerra"],
	"slav": ["rock russo", "eletrônica", "metal", "rap"],
	"asia": ["rock", "eletrônica", "hip-hop", "tambores"],
	"afr": ["afrobeat", "hip-hop", "dancehall"],
	"eur": ["metal", "rock", "eletrônica", "hip-hop", "punk"],
	"*": ["rock", "hip-hop", "eletrônica", "metal"],
}
## Palavras do título (com o gênero, para o artigo e o adjetivo concordarem) e as formas do título.
const SONG_WORDS := {"Noite": "f", "Tempestade": "f", "Ferro": "m", "Fogo": "m", "Trovão": "m", "Rua": "f", "Guerra": "f",
	"Coração": "m", "Leão": "m", "Lobo": "m", "Correnteza": "f", "Madrugada": "f", "Estrada": "f", "Montanha": "f", "Ouro": "m",
	"Raio": "m", "Sombra": "f", "Gelo": "m", "Pedra": "f", "Vento": "m", "Asfalto": "m", "Quebrada": "f", "Fé": "f", "Glória": "f"}
const SONG_FORMS := ["{1} de {2}", "Sem {1}", "Dono {d} {1}", "{1} Brav{o}", "Filho {d} {1}", "{1} e {2}", "{U} Últim{o} {1}",
	"Pé {n} {1}", "{1} Alt{o}", "Hino {d} {1}", "Rei {d} {1}", "{1} Sem Fim"]
const ARTIST_PRE := ["MC", "DJ", "Os", "Banda", "Grupo", "Trio", "Coletivo", "Bonde"]
const ARTIST_WORDS := {"MC": ["Faísca", "Trovão", "Brasa", "Zé Ventania", "Pimenta", "Navalha", "Cometa"],
	"DJ": ["Malandro", "Turbina", "Eclipse", "Satélite", "Vulcão"],
	"Os": ["Inquietos", "Barulhentos", "Sem Freio", "Invisíveis", "Insones", "Teimosos"],
	"Banda": ["Ferrugem", "Asfalto Quente", "Cão Bravo", "Nove Vidas", "Concreto"],
	"Grupo": ["Raiz de Aço", "Tambor Novo", "Fim de Tarde"],
	"Trio": ["Martelo", "Sangue Bom", "Pé de Vento"],
	"Coletivo": ["Norte", "Oitava Rua", "Ponto Cego"],
	"Bonde": ["do Tatame", "da Madrugada", "do Leão"]}


static func _rng(f: Fighter, salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, f.face_seed, f.first, f.last, salt])
	return r


## Terra para a música: o Cáucaso e a Ásia Central, os eslavos, o resto da Ásia, a África etc.
static func _land(f: Fighter) -> String:
	var c := Bio.culture(f)
	if c in ["dag", "chech", "ge", "am", "az", "tatar", "uz", "kz", "tj", "afg", "persian", "tr"]:
		return "cauc"
	if c == "mx" or f.nation == "MEX":
		return "mx"
	if f.nation == "BRA":
		return "BRA"
	if f.nation in ["USA", "CAN"]:
		return "USA"
	if c == "latam" or f.nation in ["ARG", "COL", "CHL", "PER", "VEN", "ECU", "URY", "PRY", "BOL", "CUB", "DOM", "PRI"]:
		return "latam"
	if c in ["ru", "south_slav", "west_slav", "bg", "ro", "lt"] or f.nation in ["RUS", "UKR", "BLR", "POL", "SRB", "CRO", "BUL", "ROU"]:
		return "slav"
	if c in ["jp", "kr", "cn", "ph", "vn"] or f.nation in ["JPN", "KOR", "CHN", "PHI", "THA", "VIE", "MGL", "IDN"]:
		return "asia"
	if c in ["waf_fr", "waf_en", "lusoaf", "maghreb"] or f.nation in ["NGA", "CMR", "SEN", "GHA", "COD", "RSA", "ANG"]:
		return "afr"
	if c in ["de", "nl", "fr", "it", "pt", "es", "alb"] or f.nation in ["GBR", "IRL", "GER", "FRA", "ITA", "ESP", "POR", "NED", "SWE", "NOR"]:
		return "eur"
	return "*"


## Fé que aparece no gesto antes da luta (só o gesto: ninguém é obrigado a ter um).
static func _faith(f: Fighter) -> String:
	var c := Bio.culture(f)
	if c in ["dag", "chech", "tatar", "uz", "kz", "tj", "afg", "maghreb", "arab", "persian", "tr", "az", "alb", "waf_fr"]:
		return "ceu"
	if c in ["jp", "kr"] or f.nation in ["JPN", "KOR"]:
		return "reverencia"
	if f.nation in ["BRA", "MEX", "ARG", "COL", "PER", "VEN", "ECU", "CHL", "POR", "ESP", "ITA", "PHI", "POL", "IRL", "GEO", "ARM", "USA", "CUB", "DOM", "PRI"] or c in ["latam", "mx", "pt", "es", "it", "ge", "am", "ph", "west_slav"]:
		return "cruz"
	return ""


## Tudo o que é dele na noite da luta: {song, artist, genre, entrance, ritual, voice, phrase}.
static func night(f: Fighter) -> Dictionary:
	var r := _rng(f, "noite")
	var land := _land(f)
	var gl: Array = GENRES.get(land, GENRES["*"])
	var genre := String(gl[r.randi() % gl.size()])
	if Persona.has(f, "humilde") and r.randf() < 0.3:
		genre = "gospel" if _faith(f) == "cruz" else "instrumental"
	elif Persona.has(f, "frio") and r.randf() < 0.3:
		genre = "instrumental"
	# Título: uma forma com uma ou duas palavras (o artigo e o adjetivo concordam com a primeira).
	var form := String(SONG_FORMS[r.randi() % SONG_FORMS.size()])
	var words: Array = SONG_WORDS.keys()
	var w1 := String(words[r.randi() % words.size()])
	var w2 := String(words[r.randi() % words.size()])
	if w2 == w1:
		w2 = String(words[(words.find(w1) + 7) % words.size()])
	var fem := String(SONG_WORDS[w1]) == "f"
	var title := form.replace("{1}", w1).replace("{2}", w2).replace("{d}", "da" if fem else "do").replace("{o}", "a" if fem else "o") \
		.replace("{U}", "A" if fem else "O").replace("{n}", "na" if fem else "no")
	var pre := String(ARTIST_PRE[r.randi() % ARTIST_PRE.size()])
	if pre in ["MC", "Bonde"] and land != "BRA":
		pre = ["DJ", "Os", "Banda", "Grupo", "Trio", "Coletivo"][r.randi() % 6]
	var aw: Array = ARTIST_WORDS[pre]
	var artist := "%s %s" % [pre, String(aw[r.randi() % aw.size()])]
	# Entrada: a personalidade decide; o resto é sorte (sempre a mesma).
	var ent: String = ["concentrado", "concentrado", "bandeira", "intimidador", "agitado", "festa", "capuz", "oracao"][r.randi() % 8]
	if Persona.has(f, "showman") or Persona.has(f, "festeiro"):
		ent = "festa" if r.randf() < 0.7 else "agitado"
	elif Persona.has(f, "falastrao"):
		ent = ["festa", "intimidador", "agitado"][r.randi() % 3]
	elif Persona.has(f, "encrenqueiro") or Persona.has(f, "matador"):
		ent = "intimidador" if r.randf() < 0.7 else "capuz"
	elif Persona.has(f, "frio") or Persona.has(f, "estrategista"):
		ent = "concentrado" if r.randf() < 0.6 else "capuz"
	elif Persona.has(f, "humilde"):
		ent = ["concentrado", "oracao", "bandeira"][r.randi() % 3]
	elif Persona.has(f, "nervoso"):
		ent = "agitado"
	elif Persona.has(f, "leal") or Persona.has(f, "lider"):
		ent = "bandeira" if r.randf() < 0.6 else ent
	if ent == "oracao" and _faith(f) == "":
		ent = "concentrado"
	# Ritual no canto: a escola e a fé pesam; o temperamento faz o resto.
	var faith := _faith(f)
	var rit: String = ["tapa", "grito", "pulos", "ajoelha"][r.randi() % 4]
	if f.base in ["muay_thai", "lethwei"] or f.nation == "THA":
		rit = "wai_kru" if r.randf() < 0.8 else rit
	elif faith == "reverencia" or (f.base in ["karate", "kyokushin", "judo", "kudo", "taekwondo"] and r.randf() < 0.45):
		rit = "reverencia"
	elif faith == "ceu" and r.randf() < 0.75:
		rit = "aponta_ceu"
	elif faith == "cruz" and r.randf() < 0.6:
		rit = "sinal_da_cruz"
	elif Persona.has(f, "humilde"):
		rit = "ajoelha" if r.randf() < 0.5 else "reverencia"
	elif Persona.has(f, "encrenqueiro") or Persona.has(f, "matador") or Persona.has(f, "guerreiro"):
		rit = "tapa" if r.randf() < 0.5 else "grito"
	# Microfone.
	var voice: String = ["seco", "humilde", "emotivo", "brincalhao", "provocador", "religioso"][r.randi() % 6]
	if Persona.has(f, "falastrao") or Persona.has(f, "encrenqueiro"):
		voice = "provocador"
	elif Persona.has(f, "humilde"):
		voice = "humilde" if r.randf() < 0.6 else ("religioso" if faith != "" else "emotivo")
	elif Persona.has(f, "frio") or Persona.has(f, "estrategista") or Persona.has(f, "cauteloso"):
		voice = "seco"
	elif Persona.has(f, "showman") or Persona.has(f, "festeiro"):
		voice = "brincalhao" if r.randf() < 0.6 else "provocador"
	elif Persona.has(f, "leal") or Persona.has(f, "lider"):
		voice = "emotivo"
	# Quem fala de Deus no microfone é quem faz o sinal da cruz ou aponta para o céu.
	if voice == "religioso" and not faith in ["cruz", "ceu"]:
		voice = "humilde"
	# Variação própria no fim da escolha. Música e ritual não dependem
	# de quantos gestos existam no catálogo.
	var variety := _rng(f, "gesto-da-entrada")
	if variety.randf() < 0.48:
		var patterns := ["ombros", "punhos", "saudacao", "respira"]
		if Persona.has(f, "showman") or Persona.has(f, "falastrao") or ent == "festa":
			patterns = ["escuta", "escuta", "saudacao", "punhos"]
		elif Persona.has(f, "frio") or Persona.has(f, "cauteloso"):
			patterns = ["respira", "ombros", "respira"]
		elif Persona.has(f, "humilde") or Persona.has(f, "lider"):
			patterns = ["saudacao", "respira"]
		elif Persona.has(f, "nervoso"):
			patterns = ["punhos", "respira", "ombros"]
		if f.base in ["boxe", "kickboxing", "savate", "mma", "muay_thai"]:
			patterns.append_array(["esquiva", "esquiva"])
		ent = patterns[variety.randi() % patterns.size()]
	var pl: Array = PHRASES[voice]
	return {"song": title, "artist": artist, "genre": genre, "entrance": ent, "ritual": rit, "voice": voice,
		"phrase": String(pl[r.randi() % pl.size()])}


static func entrance_text(k: String) -> String:
	return String(ENTRANCES.get(k, ""))


static func ritual_text(k: String) -> String:
	return String(RITUALS.get(k, ""))


static func voice_text(k: String) -> String:
	return String(VOICES.get(k, ""))
