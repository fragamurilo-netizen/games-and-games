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
const IN_PLAY := {"race_track":"corrida","race_pace":"prova","race_run":"prova","swim":"prova","boat_race":"prova",
	"slalom":"prova","dirt":"prova","climb_speed":"prova"}
const COUNT := {"defesas":"save", "tocos":"block", "rebotes":"board", "roubos":"turnover", "faltas":"foul"}
const EXTRA := {"surf":"waves","sail":"wind","climb":"route","slalom":"route","basket":"three","archery":"archer"}
var seen := {}
var opened := false
var stage := ""
var said := {}
var next := 0.0
var decision_time := 0.0


func change(key: String, value: Variant, initial: Variant) -> bool:
	var old: Variant = seen.get(key, initial)
	seen[key] = value
	return old != value


func line(s: Node) -> String:
	if s.phase != "play":
		return ""
	var sc: String = s.ev["script"]
	if s is Duel:
		# A escalada já está valendo nas duas subidas classificatórias,
		# antes do primeiro confronto da chave.
		if not s.live and not (s is ClimbSpeed and s.qual):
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
		if sc in ["race_track","race_pace","race_run","swim","dirt","boat_race"]:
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
	if sc == "skate" and s is SkateRun:
		var previous := str(seen.get("board", ""))
		seen["board"] = s.mode
		if previous == "ar" and s.mode == "trilho":
			response = "park"
		elif previous == "ar" and s.mode == "chao" and not s.moves.is_empty():
			response = "catch"
	if sc == "winter":
		if s.state != "prova":
			return ""
		if not opened:
			return "slalom"
		if s.decisivo > 0.1 and not said.has("last"):
			return "last"
		if s.halfway() and not said.has("halfway"):
			return "halfway"
		if s.t > 8.0 and not said.has("route"):
			return "route"
		return ""
	if not opened and response == "" and s.t > 0.45 and s.t < 12.0:
		return str({"race_run": "race_pace", "track_cycling": "race_pace", "track_team": "race_pace", "track_bunch": "race_pace", "road_race": "race_pace", "time_trial": "race_pace", "combined": "pentathlon", "gym_geral": "routine"}.get(sc, sc))
	if response == "" and s.t > 6.0:
		var dia := tempo(s, sc)
		if dia != "":
			return dia
	if response == "" and s.t > 14.0 and EXTRA.has(sc) and not said.has(EXTRA[sc]):
		return EXTRA[sc]
	return response


## Uma fala por prova sobre o dia, só quando ele foge do comum e ao ar livre. Lê Clima e o vento da reta, sem sortear.
func tempo(s: Node, sc: String) -> String:
	if bool(Clima.hoje.get("coberto", true)) or seen.has("tempo"):
		return ""
	if sc == "race_track" and s.t > 6.0 and not s.relay and s.dist <= 200.0:
		seen["tempo"] = true
		if s.wind > 2.0:
			return "vento_ilegal"
		return "vento_favor" if s.wind > 1.2 else ("vento_contra" if s.wind < -1.0 else "")
	if s.t < 20.0:
		return ""
	seen["tempo"] = true
	var c := Clima.hoje
	if float(c["chuva"]) > 0.7:
		return "tempo_chuva_agua" if sc in ["boat_race", "slalom", "sail"] else "tempo_chuva"
	if float(c["chuva"]) > 0.0:
		return "tempo_garoa"
	if float(c["vento"]) > 3.6:
		return "tempo_vento"
	if float(c["temp"]) >= 30.5:
		return "abafado" if float(c["umid"]) > 0.66 else "tempo_calor"
	return "tempo_frio" if float(c["temp"]) < 9.0 and sc != "winter" else ""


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
		"race_pace", "race_run":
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
	if sc == "race_track" and s.relay and change("leg",int(r.leg),0) and r.leg>0:
		return "relay_last" if r.leg==3 else "baton"
	if prior < 0.5 and u >= 0.5:
		return "halfway"
	if prior < 0.86 and u >= 0.86:
		return "sprint" if sc in ["race_track","race_pace","race_run"] else "last"
	if u > 0.10 and sc in ["race_track","boat_race","swim","dirt"]:
		var gap := INF
		for i in s.run.size():
			if i != s.me:
				gap = minf(gap,distance-float(s.run[i]["s"]))
		if u > 0.90 and absf(gap)<0.45 and change("photo_last",true,false):
			return "photo_last"
		if change("first",gap>0,gap>0) and gap>0:
			return "in_front"
		if u>0.57 and absf(gap)<0.45 and not said.has("pack"):
			return "pack"
	return ""


## O placar pode mudar no mesmo quadro do impacto. Atualizar os
## contadores mesmo com os microfones ocupados evita falas atrasadas.
func _possession(s: TeamSport, phase: String) -> String:
	var call := ""
	var court := s is Basket
	if not court and s.kind != "futebol":
		return ""
	var triggers := ["dribles","ofensivos"] if court else ["dribles","roladas_gk","lancamentos_gk","pressao_alta","carrinhos_limpos","encaixes"]
	for key: String in triggers:
		if not s.stats.has(key):
			continue
		var counts: Array = s.stats[key]
		var total := int(counts[0]+counts[1])
		if change(key,total,0) and total > 0:
			call = {"dribles":"duel","ofensivos":"glass","roladas_gk":"launch","lancamentos_gk":"launch",
				"pressao_alta":"press","carrinhos_limpos":"slide","encaixes":"glove"}[key]
	if court:
		var rim: bool = s._rim > 0.4 and not s.shot.is_empty() and s.shot.get("bateu",false)
		if change("rim",rim,false) and rim:
			call = "roll"
		if call == "" and s.own != null and s.own_t>0.65 and s.t > 8.0:
			var crowded: bool = s._pressure(s.own) > 0.68
			if change("crowded",crowded,false) and crowded:
				call = "qr"
		else:
			seen["crowded"] = false
	else:
		var owner := int(s.own.data.s) if s.own != null else -1
		if (owner>=0 and owner != int(seen.get("passer",owner))) or phase != "jogo":
			seen["chain"] = 0
		if owner>=0:
			seen["passer"] = owner
		var passes: Array = s.stats.get("completos",[0,0])
		if change("touches",int(passes[0]+passes[1]),0):
			seen["chain"] = int(seen.get("chain",0))+1
			if seen.chain == 4 and call == "":
				call = "rondo"
		if call == "" and s.rain > 0.7 and s.t>5.0 and s.own != null and s.own.v.length()>4.8 and not said.has("rain_steps"):
			call = "rain_steps"
	return call if phase == "jogo" else ""


func game(s: Node, sc: String, phase: String) -> String:
	var call := ""
	if sc == "racket":
		if s.kind == "tenis" and not s.tiebreak:
			var receiver := 1-int(s.server)
			var threat: bool = s.pts2[receiver]>=3 and s.pts2[receiver]>s.pts2[s.server]
			if change("break",threat,false) and threat:
				call = "tennis_break"
		var aces: Array = s.stat.get("ace",[0,0])
		if change("aces",aces[0]+aces[1],0):
			call = "ace"
		if change("tb",s.tiebreak,false) and s.tiebreak:
			call = "tie_break"
	if sc in ["racket","volley"] and change("long",s.rally>=8,false) and s.rally>=8:
		call = "long_rally"
	if sc in ["basket","team"]:
		var play_call := _possession(s,phase)
		if s.T_all > 0.0 and s.tm < s.T_all and s.T_all-s.tm < 11.0 and s.pts[0]==s.pts[1] and phase == "jogo":
			if change("closing",true,false):
				call = "late"
		if sc == "team" and s.kind == "futebol":
			var restart := str(s.kick.get("tipo","")) if phase == "parada" else ""
			if change("deadball",restart,"") and restart != "":
				if restart == "saida" and s.tm <= 0.1 and s.pts[0]+s.pts[1] == 0:
					call = "center"
				elif restart == "falta":
					for player: Mover in s.kick.get("lug",{}):
						if player.data.has("barr"):
							call = "wall"
							break
				else:
					call = {"escanteio":"corner_kick","tiro":"goal_kick","lateral":"touchline"}.get(restart,call)
			for play: String in ["profundidade","cruzamentos"]:
				var counts: Array = s.stats.get(play,[0,0])
				if change(play,counts[0]+counts[1],0):
					call = "cross" if play == "cruzamentos" else "through"
		for key: String in COUNT:
			var values: Variant = s.stats.get(key)
			if values == null:
				continue
			var count := int(values[0]+values[1]) if values is Array else int(values)
			if change(key,count,0) and count > 0:
				if key == "defesas" and sc != "team" or key == "rebotes" and sc != "basket":
					continue
				call = COUNT[key]
				if key == "defesas" and s.kind == "futebol":
					var repeated := false
					for i in 2:
						if change("saves%d" % i,values[i],0) and values[i]>=2:
							repeated = true
					call = "save_two" if repeated else ("save_low" if s.bp.y<1.0 else "save")
		if play_call != "" and (call in ["","board","save","save_low","turnover"] or play_call == "slide"):
			call = play_call
		elif sc == "basket" and call == "turnover" and said.has("duel") and s.own != null and decision_time - float(said.duel) < 3.0:
			call = "wood"
		if sc == "basket" and s.own != null:
			var remaining := float(s._posse())
			var pressure := remaining>0.0 and remaining<4.0
			if change("pressure",pressure,false) and pressure:
				call = "last_shot"
	if sc in ["basket","team","fencing","volley"]:
		var a := int(s.pts[0])
		var b := int(s.pts[1])
		var old := int(seen.get("diff",0))
		var lead := int(seen.get("lead",0))
		var diff := a-b
		if sc == "volley" and a+b==0:
			seen.diff = 0
			seen.lead = 0
			return ""
		seen["diff"] = diff
		if diff != 0:
			seen["lead"] = signi(diff)
		if old != diff:
			if sc == "team" and phase == "gol":
				return "" # a chamada com o país já está na fila
			if sc == "basket":
				var side := signi(diff-old)
				var streak := int(seen.get("run",0))
				var active := streak if streak*side>0 else 0
				seen.run = active+diff-old
				if absi(active)<6 and absi(seen.run)>=6:
					return "basket_run"
				if phase == "cesta":
					call = "basket3" if absi(old-diff)==3 else "basket2"
			elif sc == "volley" and maxi(a,b)>=s.win_pts-1 and diff != 0:
				var leader := 0 if diff>0 else 1
				if s.sets_won[leader]+1 == s.set_target and (maxi(a,b)<s.win_pts or absi(diff)<2):
					return "net_point"
				call = "score"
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
	decision_time = now
	var key := line(s)
	# Uma jogada nova pode entrar logo depois da anterior, mas não se
	# guarda uma cobrança na fila depois que a bola voltou a rolar.
	var urgent := key in ["press","glove","slide","roll","wood","park","through","cross","save_two","basket_run","net_point","photo_last","relay_last","tennis_break"]
	if key == "" or busy or (not urgent and now < next) or now - float(said.get(key,-99.0)) < 16.0:
		return ""
	if key == s.ev["script"] or key == "center" or (s.ev["script"] == "winter" and key == "slalom"):
		opened = true
	said[key] = now
	# Provas de precisão pedem silêncio durante a concentração.
	# Nos confrontos a fala volta mais cedo sob pressão.
	var space := 5.8
	if sc_is_precision(str(s.ev.script)):
		space = 8.2
	elif key in ["dive","race_track","swim"]:
		space = 4.4
	elif s is Sport:
		space -= clampf(s.hype,0.0,1.0) * 1.45
	next = now + space
	return "lance_" + key


static func sc_is_precision(sc: String) -> bool:
	return sc in ["archery","shooting","golf","skeet"]
