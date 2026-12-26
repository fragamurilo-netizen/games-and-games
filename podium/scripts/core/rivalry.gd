extends RefCounted
## Série curta com um adversário fixo. Compara a classificação oficial da
## prova inteira, inclusive nas chaves em que os dois não se enfrentam.
var country := ""
var label := ""
var points := Vector2i.ZERO
var last := ""
var round_index := 0


func complete() -> bool:
	return maxi(points.x, points.y) >= 2


func begin(people: Array) -> void:
	points = Vector2i.ZERO
	last = ""
	round_index = 0
	var target: Dictionary = people[1]
	for athlete: Dictionary in people:
		if not athlete.get("eu",false) and float(athlete["forca"]) > float(target["forca"]):
			target = athlete
	country = str(target["pais"])
	label = str(target["time"]) if target.has("time") else Person.full(target)


func score() -> String:
	return "%d × %d" % [points.x,points.y]


func record(rows: Array) -> void:
	if complete():
		return
	var mine := -1
	var other := -1
	for i in rows.size():
		var p: Dictionary = rows[i]["p"]
		if p.get("eu",false):
			mine = i
		elif p["pais"] == country:
			other = i
	round_index += 1
	var good := mine >= 0 and str(rows[mine]["txt"]) not in ["DQ","DESCL.","sem marca","sem tempo"]
	var valid := other >= 0 and str(rows[other]["txt"]) not in ["DQ","DESCL.","sem marca","sem tempo"]
	if not good and not valid or (good and valid and is_equal_approx(float(rows[mine]["valor"]),float(rows[other]["valor"]))):
		last = "Empate"
		return
	if good and (not valid or mine < other):
		points.x += 1
		last = "Ponto seu"
	else:
		points.y += 1
		last = "Ponto rival"
	if complete():
		last = "Série vencida" if points.x == 2 else "Vitória rival"


## Mantém o elenco e varia as condições da rodada. Com o rival em desvantagem
## ele ganha uma pequena margem de preparação, limitada ao nível da elite.
func prepare(people: Array, seed_before: int) -> int:
	for rival: Dictionary in people:
		if rival["pais"] == country:
			if points.x > points.y:
				rival["forca"] = minf(1.1,float(rival["forca"]) + 0.045)
			break
	return 1 + posmod(seed_before + round_index * 104729, 2147483646)
