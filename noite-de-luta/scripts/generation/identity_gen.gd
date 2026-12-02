class_name IdentityGen
extends RefCounted
## Sorteios da criação da carreira: nome da organização ou da academia, arena da casa, cores e
## escudo. Tudo inventado: nenhum nome de organização de verdade sai daqui.

const ORG_WORDS := ["Fênix", "Ômega", "Atlas", "Zênite", "Vórtice", "Monarca", "Sentinela", "Kraken", "Coliseu",
	"Gladius", "Valhalla", "Aurora", "Supremo", "Imperial", "Trovão", "Vulcão", "Tormenta", "Cobalto", "Granito",
	"Obsidiana", "Meridiano", "Horizonte", "Equinócio", "Solstício", "Hélios", "Cronos", "Spartan", "Nômade",
	"Bastião", "Cidadela", "Fronteira", "Pampa", "Atlântico", "Pacífico", "Austral", "Boreal", "Sol Nascente",
	"Cruzeiro", "Vanguarda", "Dínamo", "Prisma", "Rubi", "Safira", "Mundial", "Continental", "Global", "Magma",
	"Ciclone", "Avalanche", "Tsunami", "Eclipse", "Quasar", "Pulsar", "Cometa", "Titânio", "Carbono"]
const ORG_PATTERNS := ["Liga {w} de Combate", "{w} Fighting Championship", "{w} Combat League", "{w} FC", "{w} MMA",
	"Circuito {w} de MMA", "{w} Fight Series", "Desafio {w}", "{w} Pro Fighting", "Copa {w} de Lutas",
	"{w} Grand Prix", "Liga {w} de MMA", "{w} Fight Night", "Torneio {w}"]
const ACADEMY_WORDS := ["Guerreiros", "Centauro", "Tubarão", "Sucuri", "Onça", "Gavião", "Escorpião", "Bisão",
	"Mustang", "Ciclone", "Relâmpago", "Brasa", "Âncora", "Farol", "Tatame", "Garra", "Faixa Preta", "Clã",
	"Matilha", "Quilombo", "Jequitibá", "Aroeira", "Mandacaru", "Pororoca", "Minotauro", "Lince", "Condor",
	"Barracuda", "Tigre", "Urso", "Ferro Velho", "Bigorna", "Martelo", "Punho"]
const ARENA_WORDS := ["Imperial", "Central", "Atlântica", "Monumental", "Aurora", "Meridiano", "Horizonte",
	"Pioneira", "Triunfo", "Vitória", "Capital", "Metropolitana", "Olímpica", "do Povo", "Municipal", "Panorama"]
const ARENA_PATTERNS := ["Arena {c}", "Arena {w}", "Ginásio {w}", "Pavilhão {c}", "{c} Arena", "Domo {w}",
	"Centro de Eventos {c}", "Arena {o}", "Ginásio {c}", "Coliseu {c}"]
## Cores fortes para o sorteio livre (além dos pares prontos de WorldGenerator.TEAM_COLORS).
const BASE_COLORS := ["#B3262E", "#1D3557", "#111111", "#0B6E4F", "#6A1B9A", "#E07A1F", "#2E5C9E", "#7A1C1C",
	"#D3A94A", "#F1F0EC", "#F2C14E", "#00ADB5", "#3A5A40", "#E36414", "#5F0F40", "#FFCF0D", "#9AA5B1",
	"#C1121F", "#023E8A", "#2D6A4F", "#FB8B24", "#264653"]

const MAX_NAME := 28


static func org_name(rng: RandomNumberGenerator, avoid: String = "") -> String:
	for _i in 30:
		var n := String(ORG_PATTERNS[rng.randi_range(0, ORG_PATTERNS.size() - 1)]).format({"w": ORG_WORDS[rng.randi_range(0, ORG_WORDS.size() - 1)]})
		if n.length() <= MAX_NAME and n != avoid:
			return n
	return "Liga Global de Combate"


static func academy_name(rng: RandomNumberGenerator, city: String, avoid: String = "") -> String:
	var words: Array = (DataDB.mma()["team_words"] as Array) + ACADEMY_WORDS
	var pats: Array = DataDB.mma()["team_patterns"]
	for _i in 30:
		var w := String(words[rng.randi_range(0, words.size() - 1)])
		var n := String(pats[rng.randi_range(0, pats.size() - 1)]).format({"w": w, "c": city if city != "" else w})
		if n.length() <= MAX_NAME and n != avoid:
			return n
	return "Equipe Nova Era"


## A arena da casa da organização: pelo nome da cidade, por uma palavra solta ou pela palavra
## forte do nome da organização.
static func arena_name(rng: RandomNumberGenerator, city: String, org: String, avoid: String = "") -> String:
	var core := _core_word(org)
	for _i in 30:
		var n := String(ARENA_PATTERNS[rng.randi_range(0, ARENA_PATTERNS.size() - 1)]).format(
			{"c": city, "w": ARENA_WORDS[rng.randi_range(0, ARENA_WORDS.size() - 1)], "o": core if core != "" else city})
		if n.length() <= 32 and n != avoid:
			return n
	return "Arena %s" % city


## A palavra que dá nome à organização ("Fênix" em "Liga Fênix de Combate").
static func _core_word(org: String) -> String:
	var skip := ["liga", "de", "da", "do", "combate", "fighting", "championship", "combat", "league", "fc", "mma",
		"circuito", "fight", "series", "desafio", "pro", "copa", "lutas", "grand", "prix", "night", "torneio", "equipe"]
	var out: Array = []
	for p in org.split(" ", false):
		if not skip.has(p.to_lower()):
			out.append(p)
	return " ".join(out)


## Duas cores que se leem uma sobre a outra: metade das vezes um par pronto (às vezes invertido),
## metade um par livre da paleta forte.
static func colors(rng: RandomNumberGenerator) -> Array:
	if rng.randf() < 0.5:
		var pair: Array = WorldGenerator.TEAM_COLORS[rng.randi_range(0, WorldGenerator.TEAM_COLORS.size() - 1)]
		var a := Color(String(pair[0]))
		var b := Color(String(pair[1]))
		return [b, a] if rng.randf() < 0.3 else [a, b]
	for _i in 40:
		var c1 := Color(String(BASE_COLORS[rng.randi_range(0, BASE_COLORS.size() - 1)]))
		var c2 := Color(String(BASE_COLORS[rng.randi_range(0, BASE_COLORS.size() - 1)]))
		if absf(c1.get_luminance() - c2.get_luminance()) >= 0.3:
			return [c1, c2]
	return [Color("#111111"), Color("#FFCF0D")]


## [formato, desenho] do escudo.
static func crest(rng: RandomNumberGenerator) -> Array:
	return [rng.randi_range(0, TeamBadge.SHAPES.size() - 1), rng.randi_range(0, TeamBadge.PATTERNS.size() - 1)]


## O escudo de uma equipe do mundo: sai sempre igual do id e do nome (save antigo também).
static func crest_of(t: Team) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash([t.id, t.name, "escudo"])
	return crest(r)
