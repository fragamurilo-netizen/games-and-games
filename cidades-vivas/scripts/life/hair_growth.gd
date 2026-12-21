extends RefCounted
## Medidas a partir do último corte. O guarda-roupa chama esta rotina apenas
## ao compor uma roupa para a tela. A ficha de origem fica intacta.

const HAIR_PER_DAY := 10.0 / 30.0
const BEARD_PER_DAY := 0.34
const SHADOW := 2.0 * BEARD_PER_DAY
const FULL := 10.0 * BEARD_PER_DAY
const MAX_HAIR := 240.0
const MAX_BEARD := 25.0


static func initial_mm(style: String) -> float:
	match style:
		"nenhuma": return 0.0
		"rala": return SHADOW
	return FULL


static func beard_style(cut: String, length: float) -> String:
	if cut in ["cavanhaque", "bigode"]:
		return cut
	if length + 0.0001 >= FULL:
		return "cheia"
	return "rala" if length + 0.0001 >= SHADOW else "nenhuma"


static func resident(looks: Dictionary, id: int, day: int) -> void:
	if int(looks.get("idade", 0)) < 18:
		return
	# Dias de manutenção defasados por morador, sem sorteio nem estado extra.
	var seed_id := absi(hash(id))
	if looks.get("cabelo", "") not in ["", "careca"]:
		var since := posmod(day + seed_id, 18 + seed_id % 44)
		looks.crescimento_mm = since * HAIR_PER_DAY
	if looks.get("sexo", "") == "m":
		var cut := String(looks.get("barba", "nenhuma"))
		var period := 2 + seed_id % 3 if cut == "nenhuma" else 6 + seed_id % 10
		var length := initial_mm(cut) + posmod(day + seed_id, period) * BEARD_PER_DAY
		looks.barba_mm = length
		looks.barba = beard_style(cut, length)
