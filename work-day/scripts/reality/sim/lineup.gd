extends RefCounted

const Music = preload("res://scripts/reality/audio/music.gd")
const D = preload("res://scripts/reality/sim/defs.gd")
const STYLES := [
	["verao", "Verão", "Sol de Caju", "pop", "axe", "samba", "ffb137", "fc4d38", "62ecd8"],
	["piscina", "Piscina", "Clube da Enseada", "samba", "pop", "eletronica", "17dcff", "4be3ae", "4277f1"],
	["fantasia", "Fantasia", "Máscaras de Cetim", "pop", "funk", "sertanejo", "df456b", "daa1ff", "f0c568"],
	["gala", "Gala", "Tapete de Ouro", "sertanejo", "samba", "pop", "ffe7ae", "efad47", "bf404b"],
	["eletronica", "Eletrônica", "Pulso", "pop", "eletronica", "funk", "04e7ef", "ef0671", "623cff"],
	["brasileira", "Brasileira", "Quintal de Feira", "forro", "samba", "axe", "f86724", "ffc234", "1dde74"],
	["retro", "Retrô", "Clube do Vinil", "samba", "pop", "forro", "fb5268", "ffe48d", "24cdde"],
	["festival", "Festival", "Palco Aberto", "axe", "funk", "pop", "fdf5d4", "008cff", "ec3472"],
	["luau", "Luau", "Luar da Ilha", "samba", "forro", "sertanejo", "fc6e28", "e4a8ff", "2c91df"],
	["futurista", "Futurista", "Órbita", "funk", "eletronica", "pop", "c5eeff", "938aff", "2b78fb"]
]

const SHOWS := [
	["Lia Maralto", "Maré alta", "dancar", 1.04], ["Duo Duna", "Jogo de espelhos", "jogos", 1.06],
	["Bia do Sul", "Voz e varanda", "sofa", 0.94], ["DJ Faísca", "Revezamento", "dj", 1.0],
	["Grupo Pé de Serra", "Roda de pares", "dancar", 1.12], ["Léo Prado", "À meia-luz", "varanda", 0.96],
	["Alma Quente", "Banda de rua", "dancar", 0.98], ["DJ Caqui", "Lado B", "dj", 1.14],
	["Luma Luz", "Madrugada", "piscina_borda", 1.1], ["Banda Tangerina", "Bis", "jogos", 1.01]
]


static func program(i: int, j: int) -> Dictionary:
	var theme: Array = STYLES[i]
	var artist: Array = SHOWS[j]
	var list: Array = theme.slice(3, 6)
	if j % 3 == 1: list.reverse()
	if j % 3 == 2: list.push_front(list.pop_back())
	var palette := []
	for k in 3:
		var base := Color(theme[6 + k])
		palette.append("#" + Color.from_hsv(fposmod(base.h + 0.013 * j, 1.0), base.s, base.v).to_html(false))
	return {"id": "tour_%d_%d" % [i, j], "nome": theme[2] + " · " + artist[1], "estilo": theme[0], "cores": palette,
		"artista": artist[0], "foco": artist[2], "lista": list, "musica": list[0], "bpm": Music.BPM[list[0]], "duracao": artist[3]}


static func choose(s: RefCounted) -> Dictionary:
	var fixed: Dictionary = s.flags.get("festa_tema", {})
	if not fixed.is_empty(): return fixed.duplicate(true)
	var series: int = s.cfg.get("turne", 0)
	s.cfg.turne = series + 1
	var n := posmod(hash([s.seed_v, "festas", series / 100]) + series * 37, 100)
	return program(n % 10, n / 10)


static func begin(s: RefCounted) -> void:
	var d: Dictionary = s.party_def
	d.inicio = s.now
	d.ato = 0
	d.base = d.cores.duplicate()
	d.bpm = Music.BPM.get(d.musica, 112.0)
	d.pista = {}
	d.marca = s.now


static func step(s: RefCounted) -> void:
	var d: Dictionary = s.party_def
	if not d.has("inicio") or s.now < d.marca + 2.0: return
	var phase: float = (s.now - d.inicio) / maxf(1.0, s.party_until - d.inicio)
	var act := 2 if phase >= 0.78 else 1 if phase >= 0.27 else 0
	if act != d.ato:
		d.ato = act
		if d.has("lista"): d.musica = d.lista[act]
		d.bpm = Music.BPM.get(d.musica, 112.0)
		d.cores = [d.base[act], d.base[(act + 1) % 3], d.base[(act + 2) % 3]]
	var dt := minf(s.now - d.marca, 3.0)
	d.marca = s.now
	for i: int in s.inside:
		var p: RefCounted = s.cast[i]
		if p.room != "F" or p.conv >= 0 or p.act.get("id", "") not in ["dancar", "dj"] or p.act.ini >= s.now: continue
		var minutes := minf(dt, s.now - p.act.ini)
		var gain := minutes * (1.26 if act == 1 else 1.0)
		d.pista[str(i)] = float(d.pista.get(str(i), 0.0)) + gain


static func bonus(d: Dictionary, p: RefCounted, action: String) -> float:
	if not d.has("ato") or p.needs[2] < 0.22 or p.needs[3] < 0.18: return 0.0
	if action == "piscina_borda" and (d.get("estilo", "") == "piscina" or d.get("foco", "") == "piscina_borda"):
		return 1.22 if p.drunk < 0.2 else -2.0
	if action == "dancar" and d.ato == 2: return -0.37
	if action == d.get("foco", "") and d.ato == 1: return 0.38 + 0.19 * p.t("extroversao")
	if d.ato == 1 and action == "dancar": return 0.24 * p.t("extroversao")
	if d.ato == 2 and action in ["beber_agua", "sofa", "varanda"]: return 0.47
	return 0.0


static func close(s: RefCounted) -> void:
	var d: Dictionary = s.party_def
	if not d.has("pista"): return
	var rank: Array = d.pista.keys()
	rank.sort_custom(func(a: String, b: String) -> bool: return d.pista[a] > d.pista[b])
	if rank.is_empty() or d.pista[rank[0]] < 12: return
	var lead := int(rank[0])
	var star: RefCounted = s.cast[lead]
	var people := [lead]
	if rank.size() > 1 and d.pista[rank[1]] > 10: people.append(int(rank[1]))
	for i: int in people:
		var p: RefCounted = s.cast[i]
		p.feel(7, 0.11, "festa")
		p.needs[10] = minf(1.0, p.needs[10] + 0.18)
		s.social.remember(p, "festa", [i], 0.56, 0.55, "carinho", 1.0, -1, {"tema": d.nome}, 0.23, "F")
	var title := "%s roubou a cena na pista de %s" % [star.apelido, d.nome]
	var e: Dictionary = s.event("festa", people, "F", 0.91, {"tema": d.nome, "marco": "palco", "chamada": title, "artista": d.get("artista", "DJ da casa")}, false)
	s.story.arc("palco", people, "Na pista", title, e.forca, e.id)
	s.freq["noites"] = int(s.freq.get("noites", 0)) + 1
