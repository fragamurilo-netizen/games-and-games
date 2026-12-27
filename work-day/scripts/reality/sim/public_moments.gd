extends RefCounted


const OPEN := ["ducha", "piscina_borda", "protetor", "toalha"]


static func comfortable(s: RefCounted, p: RefCounted) -> bool:
	return s.party != "" and s.cfg.get("adulto", true) and p.idade >= 22 and p.in_house() and not p.busy and p.conv < 0 \
		and p.drunk < 0.15 and p.fatigue < 0.72 and p.needs[3] >= 0.36 and p.needs[5] >= 0.32 and p.needs[1] >= 0.22 \
		and p.emo[16] < 0.62 and p.emo[5] < 0.46 and p.thermal.heat < 0.76 and p.thermal.exertion < 0.84


static func choose(s: RefCounted, p: RefCounted) -> void:
	var a: Dictionary = p.act
	if a.id != "dancar" or a.has("dupla") or not comfortable(s, p): return
	var bold: float = 0.34 * p.t("risco") + 0.29 * p.t("autoconfianca") + 0.26 * p.t("extroversao") + 0.11 * p.t("humor")
	if bold < 0.51: return
	var peak: bool = s.party_def.get("ato", 0) == 1
	var probability := clampf(0.055 + 0.44 * (bold - 0.51) + 0.08 * p.emo[13] + (0.06 if peak else 0.0), 0.055, 0.31)
	var draw := posmod(hash([s.seed_v, p.id, roundi(a.ini * 10.0), "pista"]), 1000)
	if draw < probability * 1000.0:
		a.dance = "balanco"


static func solo(s: RefCounted, p: RefCounted, a: Dictionary) -> bool:
	return a.get("dance", "") == "balanco" and a.id == "dancar" and not a.has("dupla") and not a.get("encontro_romantico", false) \
		and p.outfit.get_slice(":", 0) == "festa" and comfortable(s, p)


static func report(s: RefCounted, p: RefCounted, a: Dictionary, fraction: float) -> Dictionary:
	if fraction < 0.999 or s.now < a.ate or p.slot < 0 or p.conv >= 0 or not p.in_house() or p.idade < 22: return {}
	if a.has("dupla") or a.get("encontro_romantico", false) or a.get("privado", false) or a.get("reservado", false): return {}
	var activity: String = a.id
	var place: Dictionary = s.space.slots[p.slot]
	if place.room != p.room or p.room not in ["F", "G", "P", "E"]: return {}
	var dance: bool = activity == "dancar" and place.tag == "dancar" and solo(s, p, a)
	if not dance:
		if activity not in OPEN or p.outfit.get_slice(":", 0) != "banho": return {}
		if activity == "ducha":
			if place.tag != "ducha" or place.get("recipe", "") != "r_ducha": return {}
		elif place.tag != "piscina_borda": return {}
	var key := "solo_pista" if dance else "solo_deque"
	var diary: Dictionary = p.habits
	if diary.get(key, -1.0) + 1440.0 > s.now and diary.has(key): return {}
	if s.flags.get(key, -1) == s.day(): return {}
	var minutes := maxi(1, floori(a.ate - a.ini))
	var headline := ""
	var reach := 0.51
	match activity:
		"dancar":
			headline = "%s improvisou passos na pista durante a festa." % p.apelido
			reach = 0.73
		"ducha":
			headline = "%s se refrescou na ducha do jardim." % p.apelido
			reach = 0.65 if s.climate.air() >= 30 else 0.43
		"piscina_borda":
			headline = "%s passou %d minutos na beira da piscina." % [p.apelido, minutes]
			reach = 0.57
		"protetor": headline = "%s passou protetor solar no deque." % p.apelido
		"toalha": headline = "%s usou a toalha à beira da piscina." % p.apelido
		_: return {}
	s.flags[key] = s.day()
	diary[key] = s.now
	return s.event("rotina_publica", [p.id], p.room, reach, {"marco": "palco", "chamada": headline, "cena": activity}, false)


static func opinion(e: Dictionary, profile: String, name: String, variant: int) -> String:
	if e.privado or e.d.get("reservado", false) or e.quem.size() != 1: return ""
	var scene: String = e.d.get("cena", "")
	if scene not in OPEN and scene != "dancar": return ""
	if profile == "noticia": return e.d.chamada
	if profile in ["hater", "analista"]:
		match scene:
			"dancar": return "Bonito o passo de %s, mas será que é pra câmera?" % name
			"ducha": return "Preferia ver o jogo de %s a mais uma cena da ducha." % name
			"piscina_borda": return "Será que %s também está de férias na votação?" % name
	if profile == "torcida" and scene == "dancar": return "É uma festa, gente. Deixem %s dançar em paz!" % name
	var words: Array
	match scene:
		"dancar": words = ["Vi o passo de %s e já tentei fazer aqui na sala.", "Alguém pegou o passo de %s na pista?", "Passa de novo a dança de %s, produção!"]
		"ducha": words = ["A ducha do jardim que %s usou era tudo que eu queria hoje.", "Aquela ducha do jardim de %s devia ter aqui em casa.", "Eu vendo %s na ducha do jardim e aqui só um ventilador."]
		"protetor": words = ["%s passando protetor no deque e eu lembrando do meu.", "O lembrete do protetor veio de %s hoje.", "No time de %s, protetor primeiro!"]
		"toalha": words = ["A toalha de %s no deque é igualzinha à minha.", "O deque de %s me deu saudade de férias.", "Eu na correria e %s de toalha na mão no deque."]
		_: words = ["Queria uma pausa na beira da piscina igual à de %s.", "Hoje eu trocava de lugar com %s no deque.", "A beira da piscina onde %s ficou é meu canto favorito."]
	return words[posmod(variant, words.size())] % name
