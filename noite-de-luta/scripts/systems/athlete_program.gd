extends RefCounted
## Compromissos da carreira individual. Os acordos e o diário viajam em
## GameWorld.athlete. O curso usa as mesmas aulas descontadas por Development.
const Coach := preload("res://scripts/systems/coaching.gd")
const TEACHING := {"striking":"trocacao", "wrestling":"wrestling", "jiujitsu":"jiujitsu", "fisico":"fisico"}
const TYPES := ["midia","aula","vitoria"]
const ACTIVITIES := ["livre","familia","midia","aula","fisio"]
const WEEKS := 6


static func athlete(w: GameWorld) -> Fighter:
	if w == null or w.role != "atleta":
		return null
	return w.fighter(int(w.athlete.get("id",-1)))


static func note(w: GameWorld, title: String, text: String) -> void:
	var log: Array = w.athlete.get("log",[])
	log.push_front({"week":w.week,"title":title,"text":text})
	w.athlete.log = log.slice(0,64)


static func plan(w: GameWorld, week: int) -> String:
	if week == w.week:
		return String(w.athlete.get("activity","livre"))
	return String(w.athlete.get("agenda",{}).get(str(week),"livre"))


static func schedule(w: GameWorld, week: int, key: String) -> bool:
	var f := athlete(w)
	if f == null or f.retired or week < w.week or week >= w.week + WEEKS or not key in ACTIVITIES:
		return false
	if week == w.week:
		w.athlete.activity = key
	else:
		var agenda: Dictionary = w.athlete.get("agenda",{})
		if key == "livre":
			agenda.erase(str(week))
		else:
			agenda[str(week)] = key
		w.athlete.agenda = agenda
	return true


## Não consome RNG, nem gera uma nova proposta ao sair e reabrir a página.
static func quote(w: GameWorld, key: String, advance: bool) -> Dictionary:
	var f := athlete(w)
	if f == null or f.retired or key not in TYPES or not w.athlete.get("sponsor",{}).is_empty():
		return {}
	if int(w.athlete.get("blocked",-1)) > w.week:
		return {}
	var b := Camp.bout_of(w,f)
	if key == "vitoria" and (b == null or b.week < w.week or b.week > w.week + Camp.WEEKS):
		return {}
	var fans := minf(1000,sqrt(float(Social.followers(f))) * 0.35)
	var rate := (600 + fans + 13 * f.popularity) * Repute.sponsor_k(f)
	var i := TYPES.find(key)
	var factor: float = [1.0,1.28,1.85][i]
	var total := snappedf(rate * factor * (0.85 if advance else 1.0),10)
	var upfront := snappedf(total * (0.5 if advance else 0.2),10)
	var word := absi(hash([w.seed, f.id, floori(w.week / 4.0),"apoio"])) % Business.BRAND_WORDS.size()
	var brand := "%s %s" % [Business.BRAND_WORDS[(word+i) % Business.BRAND_WORDS.size()],Business.BRAND_KINDS[i][1]]
	return {"key":key,"brand":brand,"start":w.week,"until":b.week if key == "vitoria" else w.week + (3 if key == "midia" else 5),
		"down":upfront,"rest":total-upfront,"target":2 if key=="midia" else (3 if key=="aula" else 1),
		"count":0,"bout":b.id if key == "vitoria" else -1,"advance":advance}


static func terms(d: Dictionary) -> String:
	match String(d.key):
		"midia":
			return "Duas semanas de imprensa em quatro semanas."
		"aula":
			return "Três seminários em seis semanas."
	return "Vencer a próxima luta. Em caso de derrota ou cancelamento, fica apenas a entrada."


static func sign(w: GameWorld, d: Dictionary) -> bool:
	if d.is_empty() or quote(w,String(d.key),bool(d.advance)) != d:
		return false
	w.athlete.sponsor = d.duplicate(true)
	w.user_team().add_money(w.week,"Entrada de " + String(d.brand),float(d.down))
	note(w,d.brand,"Acordo assinado. " + terms(d))
	return true


static func status(w: GameWorld, d: Dictionary) -> String:
	if d.key == "vitoria":
		return "Vitória na luta de " + GameWorld.fight_date_text(int(d.until))
	var target := int(d.target)
	var count := int(d.count)
	var planned := 0
	for wk in range(w.week, int(d.until)+1):
		if plan(w,wk) == d.key:
			planned += 1
	var label := "Imprensa" if d.key == "midia" else "Seminários"
	var missing := maxi(0,target-count-planned)
	var tail := "Agenda completa" if missing == 0 else "Falta agendar %d" % missing
	if count == target:
		tail = "Meta cumprida"
	return "%s   ·   %d/%d   ·   %s" % [label,count,target,tail]


static func _settle(w: GameWorld, f: Fighter, key: String) -> void:
	var d: Dictionary = w.athlete.get("sponsor",{})
	if d.is_empty():
		return
	var won := false
	var canceled := false
	if d.key == "vitoria":
		var fight := w.bout(int(d.bout))
		if fight == null or fight.status not in ["marcada","feita"]:
			canceled = true
		elif fight.status == "marcada":
			d.until = fight.week
			return
		else:
			won = int(fight.result.get("winner_id",-1)) == f.id
	else:
		if key == d.key:
			d.count = mini(int(d.target),int(d.count)+1)
		if w.week < int(d.until):
			return
		won = int(d.count) >= int(d.target)
	var title := String(d.brand)
	if won:
		w.user_team().add_money(w.week,"Bônus de " + title,float(d.rest))
		Repute.add(w,f,2.0,1.0,"Patrocínio")
		note(w,title,"Contrato cumprido. O fundo recebeu %s e sua imagem melhorou." % Fmt.money(float(d.rest)))
	elif d.key == "vitoria":
		note(w,title,"Luta cancelada. Entrada mantida." if canceled else "Sem bônus de vitória. Entrada mantida.")
	else:
		Repute.add(w,f,-4.0,0.0,"Patrocínio")
		w.athlete.blocked = w.week + 3
		note(w,title,"Meta perdida. Sem bônus, com perda de imagem e duas semanas sem novos contratos.")
	w.athlete.erase("sponsor")


## Usa academias que existem neste mundo e o nível observado nos praticantes
## de cada modalidade. A comissão temporária só treina o titular.
static func schools(w: GameWorld) -> Array:
	var f := athlete(w)
	if f == null:
		return []
	var tag := hash([w.week, f.id, w.fighters.size()])
	if w.get_meta(&"school_tag",-1) == tag:
		return w.get_meta(&"shortlist",[])
	var coaches := {}
	for other: Fighter in w.fighters.values():
		if other.retired or other.team_id < 0 or w.is_user_fighter(other) or not other.is_pro():
			continue
		var gym := w.team(other.team_id)
		if gym == null or gym.kind != "academia":
			continue
		for role: String in TEACHING:
			var quality := roundi(clampf(other.avg(Coach.SKILLS[role])*0.72 + gym.reputation*0.28, 25, 95))
			var id := role + str(gym.id)
			var current: Dictionary = coaches.get(id,{})
			if current.is_empty() or int(current.quality) < quality:
				coaches[id] = {"role":role, "gym":gym.id, "example":other.id, "quality":quality}
	var best := []
	var used := []
	for role: String in TEACHING:
		var top := {}
		var score := -1
		for pick: Dictionary in coaches.values():
			if pick.role != role or pick.gym in used:
				continue
			var weight := int(pick.quality) + (4 if int(pick.gym) == int(w.athlete.home) else 0)
			if weight > score:
				score = weight
				top = pick
		if top.is_empty():
			continue
		best.append(top)
		used.append(top.gym)
	w.set_meta(&"shortlist",best)
	w.set_meta(&"school_tag",tag)
	return best


static func enroll(w: GameWorld, school: Dictionary, skill: String, hard: bool) -> String:
	var f := athlete(w)
	if f == null or f.retired or not schools(w).has(school):
		return "Esta turma não está disponível."
	var t := w.user_team()
	if w.athlete.has("video") or not Coach.mentor(t,f.id).is_empty():
		return "Conclua ou encerre o ciclo atual."
	var gym := w.team(int(school.gym))
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed,gym.id,school.role,"aulas"])
	var teacher := StaffMarket.make(w,school.role,school.quality,r,gym.id)
	teacher.gym = gym.id
	teacher.wage = 0
	teacher.since = w.week
	t.staff.append(teacher)
	var why := Coach.start(w,teacher,f,skill,hard)
	if not why.is_empty():
		t.staff.erase(teacher)
		return why
	teacher.original = t.spec
	t.spec = TEACHING[school.role]
	note(w, gym.name,"Quatro sessões de %s com %s." % [Fighter.ATTR_NAMES[skill], teacher.name])
	return ""


static func _close_course(w: GameWorld, s: Dictionary) -> void:
	var t := w.user_team()
	t.spec = String(s.get("original","completo"))
	t.staff.erase(s)
	var gym := w.team(int(s.gym))
	if s.has("report"):
		var report: Dictionary = s.report
		note(w, gym.name, "Ciclo completo. %s ganhou %s de progresso extra." % [Fighter.ATTR_NAMES[report.skill],Fmt.dec(float(report.extra),2)])
	else:
		note(w,gym.name,"Ciclo encerrado. As sessões não utilizadas foram devolvidas ao fundo.")


static func cancel_course(w: GameWorld, s: Dictionary) -> void:
	var f := athlete(w)
	if f == null or s.is_empty() or s != Coach.mentor(w.user_team(),f.id):
		return
	Coach.cancel(w,s)
	_close_course(w,s)


static func weekly(w: GameWorld, f: Fighter, actual: String) -> void:
	if f.id != int(w.athlete.get("id",-1)) or w.role != "atleta":
		return
	_settle(w,f,actual)
	_video_week(w,f)
	for s: Dictionary in w.user_team().staff.duplicate():
		if s.has("gym") and not s.has("lesson"):
			_close_course(w,s)
	var agenda: Dictionary = w.athlete.get("agenda",{})
	w.athlete.activity = String(agenda.get(str(w.week+1),"livre"))
	agenda.erase(str(w.week+1))


static func negotiate(w: GameWorld, o: Dictionary, key: String) -> Dictionary:
	var f := athlete(w)
	if f == null or int(o.get("fighter",-1)) != f.id or not w.offers.has(o) or not Matchmaker.offer_reason(w,o).is_empty():
		return {"ok":false,"text":"Proposta indisponível.","gone":true}
	# Trabalha sempre na referência viva, inclusive se a tela reteve uma cópia.
	var actual: Dictionary = w.offers[w.offers.find(o)]
	var result := Negotiation.ask(w,actual,key)
	note(w,"Negociação com " + w.fighter(int(o.opp)).short_name(),result.text)
	return result


## Um veterano pode estar no teto técnico. Ainda pode contratar análise de
## vídeo para a luta assinada. Não eleva atributos permanentes nem o teto.
static func workshop(w: GameWorld, school: Dictionary) -> Dictionary:
	var f := athlete(w)
	if f == null or f.retired or not Camp.in_window(w,f) or not schools(w).has(school):
		return {}
	if not Coach.mentor(w.user_team(),f.id).is_empty() or w.athlete.has("video"):
		return {}
	var b := Camp.bout_of(w,f)
	var opp := w.fighter(b.other(f.id))
	if opp == null:
		return {}
	var need := Camp.counter_attr(opp)
	var match_style: bool = Coach.SKILLS[school.role].has(need) or (b.rounds >= 5 and school.role == "fisico")
	var gain := 28 if match_style else 14
	var fee := snappedf(100.0 + 3.0 * float(school.quality),10)
	return {"gym":school.gym,"bout":b.id,"pct":gain,"cost":fee,"left":mini(4,Camp.weeks_left(w,f)),
		"n":0,"extra":0.0,"opp":opp.short_name(),"need":need,"role":school.role}


static func hire_video(w: GameWorld, school: Dictionary) -> bool:
	var video := workshop(w,school)
	if video.is_empty() or w.user_team().balance < float(video.cost) * int(video.left):
		return false
	w.athlete.video = video
	var label := "Análise de " + String(video.opp)
	w.user_team().add_money(w.week,label,-float(video.cost) * int(video.left))
	note(w,label,"%s   ·   %d sessões de vídeo." % [w.team(int(video.gym)).name,int(video.left)])
	return true


static func finish_video(w: GameWorld) -> void:
	var video: Dictionary = w.athlete.get("video",{})
	if video.is_empty():
		return
	if int(video.left) > 0:
		w.user_team().add_money(w.week,"Reembolso de vídeo",float(video.cost) * int(video.left))
	note(w, "Análise de " + String(video.opp), "%d sessões   ·   +%s de preparação. Saldo de aulas devolvido ao fundo." % [int(video.n),Fmt.dec(float(video.extra),1)])
	w.athlete.erase("video")


static func _video_week(w: GameWorld,f: Fighter) -> void:
	var video: Dictionary = w.athlete.get("video",{})
	if video.is_empty():
		return
	var b := Camp.bout_of(w,f)
	if b == null or b.id != int(video.bout) or b.week <= w.week:
		finish_video(w)
		return
	var weeks: Array = f.camp.get("log",[])
	if not weeks.is_empty() and int(weeks.back()[0]) == w.week and int(video.get("last",-1)) != w.week:
		var gain := minf(100.0 - float(f.camp.pts),float(weeks.back()[1]) * float(video.pct)/100.0)
		if gain > 0.0:
			f.camp.pts += gain
			weeks.back()[1] += gain
			video.extra += gain
			video.n += 1
			video.left -= 1
			video.last = w.week
	if int(video.left) == 0 or b.week == w.week+1:
		finish_video(w)
