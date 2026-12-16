extends Node
## Relógio do mundo. Tempo em minutos de jogo desde o início (float). Por padrão um segundo real
## é um minuto de jogo (um dia inteiro em 24 minutos), como nos simuladores de vida.

signal hour_changed(hour: int)
signal day_changed(day: int)

const WEEKDAYS := ["Domingo", "Segunda", "Terça", "Quarta", "Quinta", "Sexta", "Sábado"]
const WEEKDAYS_SHORT := ["DOM", "SEG", "TER", "QUA", "QUI", "SEX", "SÁB"]
const MONTHS_SHORT := ["JAN", "FEV", "MAR", "ABR", "MAI", "JUN", "JUL", "AGO", "SET", "OUT", "NOV", "DEZ"]

var minutes: float = 0.0          ## minutos desde a meia-noite do dia 0
var rate: float = 1.0             ## minutos de jogo por segundo real
var boost: float = 1.0            ## multiplicador temporário (dormir, esperar)
var paused := false
var _start_unix: int = 0
var _last_hour := -1
var _last_day := -1


func _ready() -> void:
	setup()


func setup() -> void:
	rate = float(DB.cfg("tempo.minutos_por_segundo", 1.0))
	var s: Dictionary = DB.cfg("tempo.inicio", {"ano": 2026, "mes": 3, "dia": 2, "hora": 7, "minuto": 0})
	_start_unix = Time.get_unix_time_from_datetime_dict({"year": s["ano"], "month": s["mes"], "day": s["dia"], "hour": 0, "minute": 0, "second": 0})
	minutes = float(s["hora"]) * 60.0 + float(s["minuto"])
	_last_hour = hour()
	_last_day = day()


func _process(delta: float) -> void:
	if paused:
		return
	advance(delta * rate * boost)


func advance(game_minutes: float) -> void:
	minutes += game_minutes
	var h := hour()
	if h != _last_hour:
		_last_hour = h
		hour_changed.emit(h)
	var d := day()
	if d != _last_day:
		_last_day = d
		day_changed.emit(d)


func day() -> int:
	return int(floor(minutes / 1440.0))


func minute_of_day() -> float:
	return fposmod(minutes, 1440.0)


func hour() -> int:
	return int(minute_of_day() / 60.0)


func hour_f() -> float:
	return minute_of_day() / 60.0


func date() -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(_start_unix + day() * 86400)


func weekday() -> int:
	## 0 = domingo ... 6 = sábado
	return int(date()["weekday"])


func is_weekend() -> bool:
	var w := weekday()
	return w == 0 or w == 6


func hhmm() -> String:
	var m := int(minute_of_day())
	return "%02d:%02d" % [m / 60, m % 60]


func date_label() -> String:
	var d := date()
	return "%s · %02d %s %d" % [WEEKDAYS_SHORT[d["weekday"]], d["day"], MONTHS_SHORT[d["month"] - 1], d["year"]]


func long_label() -> String:
	var d := date()
	return "%s, %d de %s de %d" % [WEEKDAYS[d["weekday"]], d["day"], ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"][d["month"] - 1], d["year"]]


static func in_window(h: float, start: float, end: float) -> bool:
	## Janela de horas que pode virar a meia-noite (ex.: 22 a 6).
	if start <= end:
		return h >= start and h < end
	return h >= start or h < end


func sun_height() -> float:
	## -1 meia-noite, 1 meio-dia (curva simples entre nascer 6h e pôr 18h30).
	var h := hour_f()
	return sin((h - 6.2) / 12.3 * PI)
