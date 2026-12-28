extends Node
## bash tools/run.sh winter_test
## Exercita a geometria, a arbitragem e o modelo dinâmico sem renderização.
const Line = preload("res://scripts/sports/winter_line.gd")
const Rider = preload("res://scripts/sports/winter_edge.gd")
var checks := 0
var errors := 0


func _check(ok: bool, summary: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA inverno · ",summary)


func _ready() -> void:
	var ids := ["ski_m","ski_f","snow_m","snow_f"]
	for discipline: String in Line.ALPINE:
		for sex: String in ["m", "f"]:
			ids.append("ski_" + discipline + "_" + sex)
		for duration in 4:
			_course(false, duration, discipline)
		_physics(Line.new(false, 1, 883, discipline))
	for id: String in ids:
		var ev := Roster.event(id)
		_check(ev.get("script") == "winter" and ev.get("menor",false), "catálogo " + id)
		_check(Atributos.modalidade(ev) == ("esqui" if id.begins_with("ski") else "snowboard"),"atributos " + id)
		_check(Person.Story.SKILLS.has(Person.Story.discipline({}, ev)), "especialidade " + id)
		_check(Historico.anos_de_mundial(ev) == [2013, 2015, 2017, 2019, 2021, 2023, 2025, 2027], "calendário " + id)
		_check(Historico.LUGAR.get(ev.forte) == "Clube de Neve", "clube " + id)
		var forecast := Clima.prova(ev,18)
		_check(forecast.temp < 0 and forecast.chuva == 0 and forecast.alt > 1000,"altitude e neve " + id)
	for board in [false,true]:
		for duration in 4:
			_course(board,duration)
		_physics(Line.new(board,1,883))
	print("Inverno · %d verificações · %d falhas" % [checks, errors])
	get_tree().quit(int(errors > 0))


func _spawn(path: Line, offset := 0.0) -> Rider:
	var u := Rider.new(path,offset,0.0,0.86,0.85,0.87,0.78,0.27)
	u.start(1.0)
	return u


func _course(board: bool, duration: int, discipline := "slalom") -> void:
	var path := Line.new(board,duration,624,discipline)
	var repeated := Line.new(board,duration,624,discipline)
	var name := path.discipline + " %d" % duration
	var two := duration == 3 and path.discipline not in ["descida", "super_g"]
	_check(path.runs == (2 if two else 1), name + " quantidade de descidas")
	_check(path.gates == repeated.gates and path.finish == repeated.finish,name + " mesmo traçado para revanche")
	var prev := 0.0
	var inside := true
	var grade := true
	for p: Vector3 in path.gates:
		inside = inside and absf(p.y)+p.z < path.limit and p.x > prev and path.finish > p.x
		var delta := (path.height(p.x-0.1)-path.height(p.x+0.1))/0.2
		grade = grade and absf(delta-path.gradient(p.x)) < 0.0005
		prev = p.x
	_check(inside,name + " portas ordenadas e dentro da raia")
	_check(grade and path.gradient(path.finish) == 0.0,name + " declive e área de frenagem")
	var u := _spawn(path)
	var extrema := 0.0
	var previous := 0.0
	var elapsed := 0.0
	while u.done < 0.0 and elapsed < 143.0:
		var turn := u.guide()
		u.advance(1.0/60.0,turn,absf(turn)<0.72,false)
		extrema = maxf(extrema,absf(u.s-previous))
		previous = u.s
		elapsed += 1.0/60.0
	_check(u.done >= 0.0 and absf(u.done - elapsed - u.misses*Line.PENALTY) < 1.0/59.0,name + " placar e penalidades")
	_check(u.next == path.gates.size() and u.splits.size() == u.next,name + " todas as passagens em ordem")
	_check(u.misses < 3 and u.incidents == 0 and extrema < (0.77 if path.panels else 0.42), name + " IA alcança as portas sem saltos de posição, %d erros, passo máximo %.2f m" % [u.misses, extrema])
	_check(Save.valid_mark({"valor":u.done, "txt":Sport.fmt_time(u.done)}),name + " marca aceita pelo histórico")
	var result := u.done
	if path.panels:
		print("DESCIDA ", name, "  %.1f s  %.1f km/h  %d perdidas" % [u.done, u.peak * 3.6, u.misses])
	u.advance(6.0,0,false,false)
	_check(u.speed == 0.0 and u.done == result,name + " imobilização após chegada sem alterar tempo")


func _physics(path: Line) -> void:
	# O comando é mantido nos mesmos intervalos exatos para isolar a discretização.
	var baseline := Vector3.ZERO
	for hz: int in [120,60,30,20]:
		var u := _spawn(path)
		for j in hz*8:
			var cmd := 0.24 if (j / hz) % 2 else -0.24
			u.advance(1.0/hz,cmd,j<hz*3,j>=hz*7)
		var values := Vector3(u.s,u.x,u.speed)
		if hz == 120:
			baseline = values
		_check(baseline.distance_to(values) < 0.002,"passo de integração a %d Hz" % hz)
	var left := _spawn(path,-Line.LANE)
	var right := _spawn(path,Line.LANE)
	left.advance(6,0,true,false)
	right.advance(6,0,true,false)
	_check(left.s == right.s and left.misses == right.misses,"raias com mesmo tempo para comandos idênticos")
	var upright := _spawn(path)
	upright.advance(6,0,false,false)
	_check(upright.speed < left.speed,"menor arrasto ao agachar")
	left.advance(1,0,false,true)
	_check(left.speed < upright.speed,"frenagem reduz velocidade")
	var outside := _spawn(path)
	outside.s = path.gates[0].x - 0.04
	outside.x = path.gates[0].y - signf(path.gates[0].y)*(path.gates[0].z+0.1)
	outside.advance(0.06,0,false,false)
	_check(outside.misses == 1 and outside.next == 1 and outside.splits[0] >= Line.PENALTY,"perda de porta vale uma única punição")
	outside.s = path.finish - 0.01
	outside.next = path.gates.size()
	outside.advance(0.5, 0.0, false, false)
	_check(outside.since_finish() > 0.48 and outside.since_finish() <= 0.5, "punição não atrasa a comemoração")
	var crash := _spawn(path)
	crash.x = path.limit-0.02
	crash.vx = 5.6
	crash.advance(0.08,1,false,false)
	_check(crash.incidents == 1 and crash.slip > 0.8 and crash.x <= path.limit,"proteção lateral reage à batida")
	crash.advance(1.36,0,false,false)
	_check(crash.slip == 0.0 and crash.speed > 2.0,"recuperação do apoio")
