extends RefCounted
## Duelo por turnos. O elenco é clonado antes da primeira prova para que
## a classificação e o cansaço de uma pessoa não passem para a seguinte.
var roster := []
var points := Vector2i.ZERO
var ties := 0
var rounds := 0
var starter := 0
var turn := 0
var winner := -1
var ledger := [{},{}]
var scoring := ""
var by_mark := false
var low := false
var difficulty := 1
var pace := 1.0


func reset() -> void:
	points = Vector2i.ZERO
	rounds = 0
	ties = 0
	roster.clear()
	ledger = [{},{}]


func begin(ev: Dictionary, people: Array, level: int, speed: float) -> void:
	starter = rounds % 2
	turn = starter
	winner = -1
	difficulty = level
	pace = speed
	roster = people.duplicate(true)
	ledger = [{},{}]
	by_mark = ev.has("rm") or ev.get("script") == "winter"
	low = bool(ev.get("menor",false))
	scoring = ("Menor marca" if low else "Maior marca") if by_mark else "Melhor colocação"


func complete() -> bool:
	return not ledger[0].is_empty() and not ledger[1].is_empty()


func record(rows: Array, games: Array) -> void:
	if not ledger[turn].is_empty():
		return
	var summary := {"valid":false,"text":"Sem resultado","place":0,"score":0.0,"wins":0}
	for game: Dictionary in games:
		summary.wins += int(game.get("won",false))
	for i in rows.size():
		var row: Dictionary = rows[i]
		if not row.p.get("eu",false):
			continue
		summary.place = i+1
		var label := str(row.get("txt","")).strip_edges()
		summary.text = label if by_mark else "%dº lugar" % (i+1)
		summary.valid = (label not in ["DQ","DESCL.","sem tempo","sem marca","DNF","DNS","NC"]
			and (not by_mark or (label != "" and Save.valid_mark(row) and is_finite(float(row.valor)))))
		if not summary.valid:
			summary.text = label if label != "" else "Sem resultado"
		elif by_mark:
			summary.score = float(row.valor) * (-1.0 if low else 1.0)
		else:
			summary.score = float(-i)
		break
	submit(turn, summary)


## No duelo em rede a tentativa remota pode terminar primeiro.
func submit(seat: int, summary: Dictionary) -> void:
	if seat not in [0, 1] or not ledger[seat].is_empty():
		return
	ledger[seat] = summary
	if not complete():
		return
	rounds += 1
	var a: Dictionary = ledger[0]
	var b: Dictionary = ledger[1]
	if a.valid != b.valid:
		winner = 0 if a.valid else 1
	elif a.valid and a.text != b.text and a.score != b.score:
		winner = 0 if a.score > b.score else 1
	if winner == -1:
		ties += 1
	else:
		points[winner] += 1


func take_over() -> bool:
	if ledger[turn].is_empty() or complete():
		return false
	turn = 1 - turn
	return true


func announcement() -> String:
	if not complete():
		return "Passe o controle para o jogador %d" % (2 - turn)
	return "Empate" if winner < 0 else "Vitória de J%d" % (winner+1)
