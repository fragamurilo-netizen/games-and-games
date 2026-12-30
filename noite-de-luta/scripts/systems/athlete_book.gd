extends RefCounted
## Recorte publicado. O histórico da carreira tem seu próprio relógio.
const UFC := "res://data/world/perfis_ufc.json"
const LEAGUES := "res://data/world/perfis_ligas.json"

static var _index: Dictionary = {}


static func published() -> Dictionary:
	if _index.is_empty():
		for path: String in [UFC, LEAGUES]:
			var source := DataDB._load(path)
			for key: String in source.get("atletas", {}):
				var facts: Dictionary = source.atletas[key]
				facts["consulta"] = source.consulta
				if path == UFC:
					facts["liga"] = "UFC"
					facts["ate"] = source.ate
				_index[key] = facts
	return _index


## Alcance da perna sobre a altura, da ficha oficial. Zero para quem não tem as duas medidas.
static func leg_ratio(key: String) -> float:
	var facts: Dictionary = published().get(key, {})
	return float(facts.perna) / float(facts.altura) if float(facts.get("altura", 0)) > 140.0 and facts.has("perna") else 0.0


## Só na abertura do elenco oficial. Preserva fichas sem medidas verificadas
## e não aplica um cartel parcial de uma liga ao total da carreira.
static func opening(row: Dictionary) -> Dictionary:
	var entry := row.duplicate()
	var key := RealPhotos.slug(row.nome, row.sobrenome)
	var facts: Dictionary = published().get(key, {})
	if facts.get("liga", "") != ("PFL" if row.has("pfl") else "UFC"):
		return entry
	if facts.has("ufcstats"):
		entry.ufcstats = facts.ufcstats
	if facts.has("nascimento"):
		var born := String(facts.nascimento).split("-")
		entry.nascimento = int(born[0])
		entry.mes = int(born[1])
	var record: Array = facts.get("cartel", [])
	if record.size() >= 3 and not facts.has("escopo"):
		entry.cartel = "%d-%d-%d" % record.slice(0, 3)
		if record.size() > 3:
			entry.sem_resultado = int(record[3])
		var wins: Array = facts.get("vitorias", [])
		if wins.size() == 3 and int(wins[0] + wins[1] + wins[2]) == int(record[0]):
			entry.nocautes = int(wins[0])
			entry.finalizacoes = int(wins[2])
	return entry
