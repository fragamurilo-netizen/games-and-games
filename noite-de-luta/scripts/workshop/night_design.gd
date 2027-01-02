class_name NightDesign
extends RefCounted
## A noite de um atleta: como ele entra, o que veste e o que toca até a grade, o gesto no canto, a encarada, a
## comemoração e o microfone. Aplicada, mora em `f.vida.noite` só com o que muda e vale por cima do que a
## personalidade e a cobertura de verdade dão (RealStyle.of, que o resto do jogo lê; Signature.night).
## A música leva nome e número da faixa, nunca o áudio.

const KEY := "noite"
const ENTRANCES := [["escuta", "Pede barulho"], ["saudacao", "Saúda a torcida"], ["ombros", "Solta os ombros"], ["esquiva", "Ensaia esquivas"], ["respira", "Respira fundo"],
	["punhos", "Bate as luvas"], ["bandeira", "Leva a bandeira"], ["festa", "Dança"], ["concentrado", "De cabeça baixa"], ["agitado", "Soca o ar"],
	["intimidador", "Encara a câmera"], ["oracao", "Reza"], ["capuz", "Escondido no capuz"]]
const TOPS := [["camiseta", "Camiseta"], ["moletom", "Moletom"], ["capuz", "Capuz erguido"]]
const HATS := [["nada", "Nada"], ["bone", "Boné"], ["bone_tras", "Boné para trás"], ["papakha", "Papakha"], ["tymaq", "Tymaq"]]
const RITUALS := [["sinal_da_cruz", "Sinal da cruz"], ["aponta_ceu", "Aponta para o céu"], ["ajoelha", "Ajoelha e toca a lona"], ["reverencia", "Reverência"],
	["wai_kru", "Saudação do muay thai"], ["tapa", "Tapas no rosto"], ["grito", "Grita"], ["pulos", "Pulos altos"]]
## Na ordem de `Signature.HABITS`.
const STARES := [[0, "Encara sem piscar"], [1, "Toca as luvas"], [2, "Provoca de mãos baixas"], [3, "Dança"], [4, "Reza"], [5, "Pula sem parar"],
	[6, "Aponta para o outro"], [7, "Fica de costas"], [8, "Sorri quando apanha"], [9, "Fala o tempo todo"]]
const VOICES := [["provocador", "Provoca"], ["humilde", "Agradece"], ["seco", "Poucas palavras"], ["emotivo", "Fala da família"],
	["religioso", "Agradece a Deus"], ["brincalhao", "Faz piada"]]
## Comemoração: [chave, nome, gesto em `RosterLook.VICTORIES`, jeito (`manner.cele`)]. A chave segue em
## `Signature.night(f).festa`, para quem tem a sequência inteira gravada.
const PARTIES := [["grade", "Sobe na grade", 1, "show"], ["mortal", "Mortal para trás", 8, "show"], ["lateral", "Mortal de lado", 8, "show"], ["estrela", "Estrela", 8, "show"],
	["corre", "Corre de braços abertos", 3, "guerra"], ["asas", "Abre os braços e salta", 4, "guerra"], ["freia", "Para e ruge", 5, "guerra"], ["salta", "Salta e soca o ar", 4, "guerra"],
	["muque", "Mostra o muque", 6, "show"], ["pula", "Pula com a torcida", 9, "show"], ["torcida", "Pede barulho", 7, "show"], ["danca", "Dança", 9, "show"],
	["ginga", "Ginga", 9, "show"], ["ri", "Ri e abraça o córner", 10, "humilde"], ["chora", "Ajoelha e chora", 2, "humilde"], ["marra", "Nem comemora", 3, "frio"]]
const PHRASE := 70

static var _fields: Array = []


static func fields() -> Array:
	if _fields.is_empty():
		var D := DesignSpec
		var his := ["", "Do atleta"]
		_fields = [
			D.pick("entrada", "Jeito de entrar", [his] + ENTRANCES, "", "Entrada"),
			D.pick("roupa", "Roupa", [his] + TOPS, "", "Entrada"),
			D.pick("chapeu", "Na cabeça", [his] + HATS, "", "Entrada"),
			D.flag("veste", "Cores próprias na roupa", false, "Entrada"),
			D.when(D.tint("pano", "Pano", "#17181c", "Entrada"), "veste", [true]),
			D.when(D.tint("vivo", "Detalhes e boné", "#c9a24a", "Entrada"), "veste", [true]),
			D.flag("palco", "Cor própria nas luzes", false, "Entrada"),
			D.when(D.tint("luz", "Luzes", "#7a3cff", "Entrada"), "palco", [true]),
		]
		var styles := [his]
		for g: String in (EntranceMusic._data()["generos"] as Dictionary):
			styles.append([g, g.capitalize() if g.length() > 4 or g.contains(" ") else g.left(1).to_upper() + g.substr(1)])
		if not Edition.store:
			_fields.append(D.song("musica", "Música", "Música"))
		_fields.append_array([
			D.when(D.pick("genero", "Estilo", styles, "", "Música"), "musica", [[]]) if not Edition.store else D.pick("genero", "Estilo", styles, "", "Música"),
			D.pick("ritual", "No canto", [his] + RITUALS, "", "Antes da luta"),
			D.pick("encarada", "Na encarada", [["", "Do atleta"]] + STARES, "", "Antes da luta"),
			D.pick("festa", "Comemoração", [his] + PARTIES.map(func(p: Array) -> Array: return [p[0], p[1]]), "", "Vitória"),
			D.pick("voz", "No microfone", [his] + VOICES, "", "Vitória"),
			D.words("frase", "Frase", PHRASE, "Vitória"),
		])
	return _fields


static func clean(raw: Variant) -> Dictionary:
	return DesignSpec.trim(fields(), raw)


# --- No atleta -----------------------------------------------------------------------------------

static func of(f: Fighter) -> Dictionary:
	return f.vida.get(KEY, {}) if f != null else {}


## Fica guardado só o que difere do que o atleta já faz: o resto segue a personalidade dele.
static func put_on(f: Fighter, raw: Dictionary) -> void:
	f.vida.erase(KEY)
	var d := clean(raw)
	var own := taken_from(f)
	for k: String in d.keys():
		if own.has(k) and DesignSpec.same(d[k], own[k]):
			d.erase(k)
	if not d.is_empty():
		f.vida[KEY] = d


static func forget(f: Fighter, k: String) -> void:
	var d := of(f)
	d.erase(k)
	if d.is_empty() and f != null:
		f.vida.erase(KEY)


## O que ele faz hoje, com a criação por cima quando há uma.
static func taken_from(f: Fighter) -> Dictionary:
	var n := Signature.night(f)
	var style := RealStyle.of(f)
	var song: Dictionary = n["music"]
	var out := {"entrada": n["entrance"], "ritual": n["ritual"], "voz": n["voice"], "frase": n["phrase"], "genero": n["genre"],
		"encarada": Signature.HABITS.find(Signature.habit(f)), "chapeu": String(style.get("chapeu", ""))}
	if out.chapeu == "":
		out.erase("chapeu")
	if int(song.get("id", 0)) > 0:
		out["musica"] = [String(song["song"]), String(song["artist"]), int(song["id"]), int(song["bpm"])]
	var gesture := int(style.get("vitoria", 0)) if of(f).has("festa") or int(f.look.get("victory", 0)) <= 0 else int(f.look["victory"])
	for p: Array in PARTIES:
		if p[2] == gesture and not out.has("festa"):
			out["festa"] = p[0]
	var top := int(f.look.get("sh_walk", 0))
	if top > 0 and top <= TOPS.size():
		out["roupa"] = TOPS[top - 1][0]
	out.merge(of(f), true)
	return DesignSpec.clean(fields(), out)


# --- Quem lê ---------------------------------------------------------------------------------------

static func _index(list: Array, key: String) -> int:
	for i in list.size():
		if list[i][0] == key:
			return i
	return -1


## Por cima do jeito público do atleta, nos campos que `RealStyle` já tem.
static func over(own: Dictionary, f: Fighter) -> Dictionary:
	var d := of(f)
	if d.is_empty():
		return own
	var out := own.duplicate()
	for k: String in ["entrada", "ritual", "voz"]:
		if d.has(k):
			out[k] = d[k]
	if d.has("encarada"):
		out["jeito"] = int(d["encarada"])
	if d.has("chapeu"):
		out["chapeu"] = "" if d["chapeu"] == "nada" else d["chapeu"]
	var party := _index(PARTIES, String(d.get("festa", "")))
	if party >= 0:
		out["vitoria"] = PARTIES[party][2]
	return out


## Nome da comemoração escolhida, ou "".
static func party(f: Fighter) -> String:
	var i := _index(PARTIES, String(of(f).get("festa", "")))
	return PARTIES[i][1] if i >= 0 else ""


## O jeito de comemorar no calor da hora que combina com a comemoração escolhida, ou "".
static func mood(f: Fighter) -> String:
	var i := _index(PARTIES, String(of(f).get("festa", "")))
	return PARTIES[i][3] if i >= 0 else ""


## A música da criação, no formato de `EntranceMusic.pick`, ou {}.
static func song(f: Fighter) -> Dictionary:
	var it: Array = of(f).get("musica", [])
	return {"song": it[0], "artist": it[1], "id": int(it[2]), "bpm": int(it[3]), "file": "", "known": true} if it.size() == 4 else {}


## Índice em `Wardrobe.WALK` do que ele veste até a grade (0 = o jogo escolhe).
static func top(f: Fighter) -> int:
	return _index(TOPS, String(of(f).get("roupa", ""))) + 1 if of(f).has("roupa") else clampi(int(f.look.get("sh_walk", 0)), 0, TOPS.size())


## Pano e detalhe da roupa de entrada, ou [].
static func cloth(f: Fighter) -> Array[Color]:
	var d := of(f)
	if not bool(d.get("veste", false)):
		return []
	var all := DesignSpec.full(fields(), d)
	return [Color(all["pano"]), Color(all["vivo"])]


## A cor das luzes do corredor: a dele, ou a do canto.
static func light(f: Fighter, corner: Color) -> Color:
	var d := of(f)
	return Color(String(d.get("luz", "#7a3cff"))) if bool(d.get("palco", false)) else corner


# --- Prontas -------------------------------------------------------------------------------------

static func presets() -> Array:
	return [
		["showman", "Dono da festa", {"entrada": "festa", "roupa": "camiseta", "chapeu": "bone_tras", "palco": true, "luz": "#ff2d9a", "genero": "eletrônica",
			"ritual": "grito", "encarada": 3, "festa": "danca", "voz": "brincalhao", "frase": "Hoje tem churrasco!"}],
		["gelo", "Gelo", {"entrada": "concentrado", "roupa": "capuz", "chapeu": "nada", "veste": true, "pano": "#e9edf1", "vivo": "#5b7f95", "palco": true, "luz": "#7fd1ff",
			"genero": "instrumental", "ritual": "ajoelha", "encarada": 0, "festa": "marra", "voz": "seco", "frase": "Próximo."}],
		["cacador", "Caçador", {"entrada": "intimidador", "roupa": "moletom", "chapeu": "nada", "veste": true, "pano": "#141416", "vivo": "#b3121d", "palco": true, "luz": "#d01420",
			"genero": "metal", "ritual": "tapa", "encarada": 0, "festa": "freia", "voz": "provocador", "frase": "Essa categoria tem dono."}],
		["montanha", "Homem da montanha", {"entrada": "concentrado", "roupa": "camiseta", "chapeu": "papakha", "genero": "música do Cáucaso", "ritual": "aponta_ceu",
			"encarada": 0, "festa": "ri", "voz": "religioso", "frase": "Gratidão por tudo."}],
		["fe", "Fé", {"entrada": "oracao", "roupa": "camiseta", "veste": true, "pano": "#f2f0ea", "vivo": "#b8923a", "palco": true, "luz": "#ffd98a", "genero": "gospel",
			"ritual": "sinal_da_cruz", "encarada": 4, "festa": "chora", "voz": "religioso", "frase": "A fé me trouxe até aqui."}],
		["templo", "Templo", {"entrada": "respira", "roupa": "camiseta", "veste": true, "pano": "#7a1420", "vivo": "#e0b04a", "palco": true, "luz": "#ff8a1e", "genero": "tambores",
			"ritual": "wai_kru", "encarada": 1, "festa": "corre", "voz": "humilde", "frase": "Cada luta é uma aula."}],
		["dojo", "Dojô", {"entrada": "concentrado", "roupa": "moletom", "veste": true, "pano": "#f4f3ef", "vivo": "#16171b", "genero": "tambores", "ritual": "reverencia",
			"encarada": 1, "festa": "marra", "voz": "humilde", "frase": "O tatame não mente."}],
		["bandeira", "Pela bandeira", {"entrada": "bandeira", "roupa": "camiseta", "ritual": "aponta_ceu", "encarada": 6, "festa": "grade", "voz": "emotivo",
			"frase": "Lembrei de onde eu vim."}],
		["rua", "Da rua", {"entrada": "punhos", "roupa": "capuz", "chapeu": "bone", "veste": true, "pano": "#23262b", "vivo": "#e4e6ea", "palco": true, "luz": "#36e06b", "genero": "rap",
			"ritual": "pulos", "encarada": 9, "festa": "torcida", "voz": "provocador", "frase": "Eu avisei a semana inteira."}],
		["pista", "Pista cheia", {"entrada": "agitado", "roupa": "camiseta", "chapeu": "bone", "palco": true, "luz": "#8a3cff", "genero": "eletrônica", "ritual": "pulos",
			"encarada": 5, "festa": "pula", "voz": "brincalhao", "frase": "Alguém viu meu protetor bucal?"}],
		["acrobata", "Acrobata", {"entrada": "esquiva", "roupa": "camiseta", "genero": "hip-hop", "ritual": "pulos", "encarada": 2, "festa": "mortal", "voz": "brincalhao",
			"frase": "Agora eu vou dormir uma semana."}],
		["roda", "Roda", {"entrada": "punhos", "roupa": "camiseta", "veste": true, "pano": "#f6f4ee", "vivo": "#1f7a3c", "palco": true, "luz": "#ffcf3a", "genero": "samba-rock",
			"ritual": "ajoelha", "encarada": 3, "festa": "ginga", "voz": "humilde", "frase": "Ninguém vence sozinho."}],
		["veterano", "Última dança", {"entrada": "saudacao", "roupa": "moletom", "chapeu": "nada", "genero": "rock", "ritual": "ajoelha", "encarada": 1, "festa": "chora",
			"voz": "emotivo", "frase": "Valeu cada madrugada."}],
		["matador", "Sem conversa", {"entrada": "ombros", "roupa": "camiseta", "chapeu": "nada", "veste": true, "pano": "#0e0f11", "vivo": "#8f9299", "genero": "metal", "ritual": "tapa",
			"encarada": 7, "festa": "marra", "voz": "seco", "frase": "Sem conversa."}],
	]


## Cada grupo sai de uma das prontas misturada com o acaso; frase e cores acompanham o jeito.
static func shuffle(group: String, rng: RandomNumberGenerator, now: Dictionary) -> Dictionary:
	var list := fields().filter(func(f: Dictionary) -> bool: return f.grupo == group)
	var out := DesignSpec.random(list, rng, now, ["musica", "frase"])
	if group == "Vitória":
		var said: Array = Signature.PHRASES.get(String(out.get("voz", "")), Signature.PHRASES["humilde"])
		out["frase"] = said[rng.randi() % said.size()]
	return out
