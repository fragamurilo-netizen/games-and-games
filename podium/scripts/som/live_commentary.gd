class_name LiveCommentary
extends RefCounted
## Detecta mudanças na simulação sem consumir o sorteio nem acumular lances.
## A fila de som decide se há uma pausa natural para cada comentário.
const PLAYS := {
	"archery":{"mira":"archer"}, "baseball":{"voo":"pitch"}, "cricket":{"voo":"pitch"},
	"equestrian":{"recusa":"refusal"}, "field_throw":{"voa":"flight"},
	"fight":{"contagem":"knockdown","canto":"corner"}, "flag":{"td":"touchdown"},
	"golf":{"fim_buraco":"hole"}, "grapple":{"chao":"ground","solo":"ground"},
	"lifting":{"puxa":"lift","valeu":"good_lift"}, "rugby":{"ruck":"ruck","try":"try"},
	"racket":{"revisao":"review"}, "skeet":{"voa":"plate"}, "team":{"pen":"penalty"}
}
const IN_PLAY := {"race_track":"corrida","race_pace":"prova","swim":"prova","boat_race":"prova",
	"slalom":"prova","dirt":"prova","climb_speed":"prova"}
const COUNT := {"defesas":"save", "tocos":"block", "rebotes":"board", "roubos":"turnover", "faltas":"foul"}
const EXTRA := {"surf":"waves","sail":"wind","climb":"route","slalom":"route","basket":"three","archery":"archer"}
var seen := {}
var opened := false
var stage := ""
var said := {}
var next := 0.0


func change(key: String, value: Variant, initial: Variant) -> bool:
	var old: Variant = seen.get(key, initial)
	seen[key] = value
	return old != value


func line(s: Node) -> String:
	if s.phase != "play":
		return ""
	var sc: String = s.ev["script"]
	if s is Duel:
		if not s.live:
			return ""
		if stage != s.stage:
			seen.clear()
			stage = s.stage
	var phase := str(s.get("st")) if PLAYS.has(sc) or sc in ["field_jump","basket","volley"] else ""
	var entered := change("st", phase, "")
	var response := ""
	if entered and PLAYS.has(sc):
		response = PLAYS[sc].get(phase,"")
	if sc in ["team","basket","volley","fencing","racket"]:
		var call := game(s,sc,phase)
		if call != "":
			response = call
	if IN_PLAY.has(sc):
		if sc == "race_track" and s.state == "volta":
			return "false_start" if change("restart",true,false) else ""
		if sc == "swim" and s.state == "fora" and s.gun < 0.0:
			return "false_start" if change("restart",true,false) else ""
		if s.state != IN_PLAY[sc]:
			return ""
		seen["restart"] = false
		if sc in ["race_track","race_pace","swim","dirt","boat_race"]:
			response = race(s,sc)
	elif sc == "field_jump" and entered:
		if phase == "corre" and s.hz:
			response = "jump"
		if phase == "voa" and not s.hz:
			response = "pole"
	elif sc in ["archery","shooting"]:
		var score := float(s.last_score)
		if change("ring",score,0.0) and score >= 10.0:
			response = "target"
	elif sc == "air" and s.cur != null and s.ev["esporte"] != "Saltos ornamentais":
		if change("ar",s.cur.st,"") and s.cur.st == "ar":
			response = "air_land"
	if not opened and s.t > 0.45:
		return sc
	if response == "" and s.t > 14.0 and EXTRA.has(sc) and not said.has(EXTRA[sc]):
		return EXTRA[sc]
	return response


func race(s: Node, sc: String) -> String:
	if s.run.is_empty():
		return ""
	var r: Dictionary = s.run[s.me]
	if sc == "race_track" and s.pf_said and change("foto",true,false):
		return "photo"
	if float(r.get("done",-1)) > 0:
		return ""
	var distance := float(r.get("s",0))
	var total := 1.0
	match sc:
		"race_track": total = s.dist
		"boat_race","dirt": total = s.L
		"swim": total = s.total
		"race_pace":
			distance = s.total_done(r)
			total = s.total_len()
	var u := distance / maxf(total, 1.0)
	var prior := float(seen.get("progress", 0.0))
	seen["progress"] = u
	if sc == "swim":
		var lap := int(r.get("lap",0))
		if change("lap",lap,0) and lap > 0:
			return "pool_last" if lap == s.laps-1 else "pool_turn"
		if not opened and s.gun < 1.5 and s.round == 0:
			return "dive"
	if sc == "race_track" and s.relay and int((distance+13.0)/100.0) > int((prior*total+13.0)/100.0) and distance < 300:
		return "baton"
	if prior < 0.5 and u >= 0.5:
		return "halfway"
	if prior < 0.86 and u >= 0.86:
		return "sprint" if sc in ["race_track","race_pace"] else "last"
	if u > 0.10 and sc in ["race_track","boat_race","swim","dirt"]:
		var gap := INF
		for i in s.run.size():
			if i != s.me:
				gap = minf(gap,distance-float(s.run[i]["s"]))
		if change("first",gap>0,gap>0) and gap>0:
			return "in_front"
		if u>0.57 and absf(gap)<0.45 and not said.has("pack"):
			return "pack"
	return ""


func game(s: Node, sc: String, phase: String) -> String:
	var call := ""
	if sc == "racket":
		var aces: Array = s.stat.get("ace",[0,0])
		if change("aces",aces[0]+aces[1],0):
			call = "ace"
		if change("tb",s.tiebreak,false) and s.tiebreak:
			call = "tie_break"
	if sc in ["racket","volley"] and change("long",s.rally>=8,false) and s.rally>=8:
		call = "long_rally"
	if sc in ["basket","team"]:
		for key: String in COUNT:
			var values: Variant = s.stats.get(key)
			if values == null:
				continue
			var count := int(values[0]+values[1]) if values is Array else int(values)
			if change(key,count,0) and count > 0:
				if key == "defesas" and sc != "team" or key == "rebotes" and sc != "basket":
					continue
				call = COUNT[key]
		if sc == "basket" and s.own != null:
			var pressure: bool = s.poss[s.own.data["s"]] > (8.0 if s.half else 11.0)
			if change("pressure",pressure,false) and pressure:
				call = "last_shot"
	if sc in ["basket","team","fencing","volley"]:
		var a := int(s.pts[0])
		var b := int(s.pts[1])
		var old := int(seen.get("diff",0))
		var lead := int(seen.get("lead",0))
		var diff := a-b
		seen["diff"] = diff
		if diff != 0:
			seen["lead"] = signi(diff)
		if old != diff:
			if sc == "team" and phase == "gol":
				return "" # a chamada com o país já está na fila
			if sc == "basket" and phase == "cesta":
				call = "basket3" if absi(old-diff)==3 else "basket2"
			elif sc == "volley" and maxi(a,b) >= s.win_pts-1 and absi(diff)==1:
				call = "match"
			elif sc == "volley" or sc == "fencing":
				call = "score"
			if a+b == 1:
				call = "leadup"
			elif diff == 0:
				call = "tie"
			elif lead * diff < 0:
				call = "lead"
			elif absi(diff) >= 6 and absi(old)<6:
				call = "strong"
			elif a+b > 11 and absi(diff)==1 and sc == "fencing":
				call = "near"
	return call


func choose(s: Node, now: float, busy: bool) -> String:
	var key := line(s)
	if key == "" or busy or now < next or now - float(said.get(key,-99.0)) < 16.0:
		return ""
	if key == s.ev["script"]:
		opened = true
	said[key] = now
	next = now + (4.4 if key in ["dive","race_track","swim"] else 5.8)
	return "lance_" + key
