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
