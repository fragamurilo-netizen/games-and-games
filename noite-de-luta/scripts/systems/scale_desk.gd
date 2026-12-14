extends RefCounted
## Cada liga tem uma direção fictícia. As notas são do jogo, sem correspondência
## com uma pessoa real. O histórico da luta guarda as declarações do jogador.
const BY_KEY := {"ufc":0,"lgc":0,"dwcs":1,"rival":2,"org":3,"UEFA":4,"CONMEBOL":5,"AFC":6,"CAF":7,
	"CONCACAF":8,"OFC":9,"zen":10,"vfl":11,"reality":1}
const PEOPLE := [
	["Vince Mercer", "Bilheteria", "Quero ouvir o público pedir a próxima luta antes de vocês saírem daqui.", 0, 56, FaceGen.E_NOR],
	["Clara Vilar", "Novos talentos", "Mostre como você reage quando o plano acaba. É aí que eu decido quem fica.", 1, 46, FaceGen.E_LAT],
	["Damon Banks", "Grandes contratos", "A bolsa da próxima luta se negocia hoje, na frente dessas câmeras.", 2, 51, FaceGen.E_AFR],
	["Renato Vieira", "Direção esportiva", "Posso vender uma revanche. Preciso que vocês me deem um motivo.", 3, 49, FaceGen.E_LAT],
	["Luca Serra", "Mérito esportivo", "Duas vitórias contra gente do ranking valem mais que um mês de provocações.", 3, 59, FaceGen.E_MED],
	["Ramiro Prado", "Torcida local", "Tem gente que cruzou o país pra ver essa luta. Quero trazer o próximo card pra cá.", 0, 52, FaceGen.E_LAT],
	["Kenji Hara", "Disciplina", "O compromisso começa aqui, na balança. Amanhã eu olho a técnica.", 1, 61, FaceGen.E_EAS],
	["Amara Diop", "Novas rivalidades", "A plateia já escolheu um lado. Vamos ver se muda de opinião.", 0, 45, FaceGen.E_AFR],
	["Marcus Wade", "Negociação", "Quer a luta principal? Faça a arena inteira gritar seu nome.", 2, 57, FaceGen.E_AFR],
	["Liam West", "Formação", "Quero gente que aguente subir de nível. Uma noite só não basta.", 3, 50, FaceGen.E_NOR],
	["Jun Park", "Comissão técnica", "A comissão decide quem pode subir no ringue. Isso não entra em negociação.", 1, 52, FaceGen.E_EAS],
	["Helena Costa", "Temporada", "Numa temporada longa, vale mais chegar bem toda vez.", 3, 48, FaceGen.E_LAT],
]
const PREF := ["desafio", "equipe", "negocio", "plano"]


static func profile(key: String, series: String = "") -> Dictionary:
	var i := int(BY_KEY.get(key, 3 + absi(hash([key,series])) % 9))
	var row: Array = PEOPLE[i]
	return {"name":row[0], "priority":row[1], "line":row[2], "style":int(row[3]), "age":int(row[4]), "eth":int(row[5]),
		"face":absi(hash([row[0], "direção"])), "role":"promotor", "fem":i in [1,7,11]}


static func host(w: GameWorld, ev: FightEvent) -> Dictionary:
	var ident := Promotions.identity(w, ev)
	return profile(String(ident.get("league",ident.get("key",""))), String(ident.get("name","")))


static func featured(w: GameWorld, b: Bout) -> bool:
	if b.title or b.interim or b.belt != "" or b.main_event or b.title_for >= 0 or b.weigh.get("title_at_scale", false):
		return true
	var ev := w.event(b.event_id)
	return ev != null and ev.tier == 2 and (b.billing >= 2 or Hype.bout(w, b).value >= 68.0)


static func eligible(w: GameWorld, b: Bout) -> bool:
	var ev := w.event(b.event_id)
	if ev == null or ev.done or ev.report.has("sales") or b.week != w.week or b.status != "marcada" or b.weigh.has("mic") or not featured(w, b):
		return false
	if w.is_president():
		return ev.tier == 2 and not FightWeek.has_incident(w, b.id)
	return Press.mine(w, b) != null


static func question(w: GameWorld, b: Bout, f: Fighter) -> String:
	var other := w.fighter(b.other(f.id))
	var misses: Array = b.weigh.get("missed", [])
	if f.id in misses:
		return "Você ficou acima do limite. O que tem a dizer a %s?" % other.short_name()
	if other.id in misses:
		return "Seu lado cumpriu o acordo. O peso de %s mudou a luta?" % other.short_name()
	if b.short_notice >= 0:
		return "Com a troca em cima da hora, quanto do plano original sobrou?"
	if b.press.get("k","") == "prometer" and int(b.press.get("fid",-1)) == f.id:
		return "Na coletiva você prometeu encerrar antes da decisão. Mantém a palavra?"
	if Rivalry.heat(w, f, other) >= 28:
		return "O que %s disse na encarada? A rivalidade já ficou pessoal?" % other.short_name()
	if b.title or b.interim:
		if int(w.champions.get(b.division,-1)) == f.id:
			return "Você já fez esse caminho com o cinturão. O que %s traz de diferente?" % other.short_name()
		return "O cinturão ficou a uma luta de distância. Como você lida com essa pressão?"
	if f.streak < 0:
		return "Depois da última derrota, o que precisou mudar na sua preparação?"
	return "A luta principal pesa mais na cabeça ou nas pernas?" if b.main_event else "O que chamou sua atenção na encarada com %s?" % other.short_name()


static func answers(w: GameWorld, b: Bout, f: Fighter) -> Array:
	var o := w.fighter(b.other(f.id))
	var misses: Array = b.weigh.get("missed", [])
	var local := w.event(b.event_id).city
	var plan := "Vou ditar o ritmo. Se entrar nas minhas pernas, vai ter que trabalhar muito."
	if f.a("quedas") > f.a("maos"):
		plan = "Quero tirar o espaço de %s e fazer cada minuto na grade contar." % o.short_name()
	var team := "Quem viu o treino de segunda às seis da manhã sabe por que estou aqui. Obrigado à minha equipe."
	var dare := "Olhei nos olhos de %s. Já sei quem vai dar o primeiro passo pra trás." % o.short_name()
	var deal := "%s merece outra noite dessas. Se eu vencer, quero discutir a próxima bolsa aqui mesmo." % local
	if b.title or b.interim:
		plan = "Treinei pra lutar até o último segundo. O cinturão vai pra quem conseguir pensar sob pressão."
		dare = "Trouxe espaço na mala pra levar esse cinturão. Pode perguntar a %s." % o.short_name()
	if b.short_notice >= 0:
		team = "O telefone tocou e o meu time disse que dava. Confiei neles."
	if o.id in misses:
		plan = "A diferença existe. Meu plano é cansar %s sem aceitar a briga no começo." % o.short_name()
		dare = "Eu fiz a minha parte. Vamos ver se esse peso a mais ajuda no último round."
		deal = "O contrato era claro. Minha equipe vai cobrar a compensação combinada."
		team = "Confio em quem me trouxe até aqui. A comissão já registrou a diferença."
	if f.id in misses:
		team = "O erro foi meu. Peço desculpas a %s e vou rever a categoria com minha equipe." % o.short_name()
		plan = "Aceito o resultado da balança. Agora vou ouvir a comissão e seguir o plano."
		dare = "Podem falar da balança. Quero ver quem vai falar do resultado."
		deal = "A balança está certa. Se houver desconto no contrato, eu assumo."
	return [
		{"key":"equipe", "label":"Assumir o erro" if f.id in misses else "Valorizar a equipe", "quote":team, "hint":"Recupera confiança e alivia a pressão."},
		{"key":"plano", "label":"Falar de estratégia", "quote":plan, "hint":"Melhora a leitura da luta e dá uma pista ao rival."},
		{"key":"desafio", "label":"Provocar", "quote":dare, "hint":"Atrai público e acirra a rivalidade. O outro lado ganha motivação."},
		{"key":"negocio", "label":"Falar de contrato", "quote":deal, "hint":"Aumenta a exposição. A direção vai cobrar resultado."}]


static func _natural(f: Fighter) -> String:
	match Persona.voice(f):
		"grupo", "reserva": return "equipe"
		"provoca", "torcida", "desafio": return "desafio"
		"bolsa": return "negocio"
	return "plano"


static func _verdict(person: Dictionary, key: String, miss: bool) -> String:
	if miss:
		return "Assumiu o erro. Quero uma reunião sobre a categoria depois da luta." if key == "equipe" else "Vamos acertar a balança primeiro. Depois a gente fala de oportunidades."
	if PREF[person.style] == key:
		return ["Ouviu essa arena? É essa a luta que eu venderia de novo.", "Gosto de quem divide o mérito. Vou acompanhar o trabalho dessa equipe.", "Quer renegociar? Gosto da iniciativa. Vença e conversamos.", "Finalmente alguém falando da luta. Quero ver esse plano funcionar."][person.style]
	return {"equipe":"Bonito ver a equipe junto. Mas só uma pessoa sobe pra lutar.", "desafio":"A provocação já rendeu manchete. Agora vai ter que sustentar.", "plano":"Eu não entregaria essa informação antes de fechar a porta da grade.", "negocio":"Meu telefone está ligado. Me dê um bom motivo pra atender."}[key]


## Um microfone por luta. A fala fica na pesagem, sem substituir a coletiva.
static func pick(w: GameWorld, b: Bout, fid: int, key: String) -> Dictionary:
	if not eligible(w,b) or not b.has(fid):
		return {}
	var f := w.fighter(fid)
	if f == null or (not w.is_president() and f != Press.mine(w,b)):
		return {}
	var chair := w.is_president()
	var natural := _natural(f)
	if (chair and key != "microfone") or (not chair and key not in PREF):
		return {}
	if chair:
		key = natural
	var o := w.fighter(b.other(fid))
	var wi := Career.weigh_in(w,b)
	var ev := w.event(b.event_id)
	var person := host(w,ev)
	var miss: bool = fid in wi.get("missed",[])
	var liked: bool = PREF[person.style] == key and not miss
	var choice: Dictionary = answers(w,b,f)[["equipe","plano","desafio","negocio"].find(key)]
	var quote := String(choice.quote)
	var attention := float({"desafio":4,"negocio":3,"equipe":1,"plano":1}[key]) + float(liked)
	var trust := 2.0 if natural == key else (0.0 if key != "desafio" else -1.0)
	var mods := {}
	match key:
		"equipe":
			trust += 1.0
			mods = {"qi":0.8}
		"plano":
			mods = {"qi":1.4}
		"desafio":
			mods = {"coracao":1.0, "cardio":-0.65}
			Rivalry.add(w,f,o,7.0,"provocação na balança")
		"negocio":
			mods = {"qi":-0.7} if natural != key else {}
	var mic := {"fid":fid, "key":key, "q":question(w,b,f), "quote":quote, "reaction":_verdict(person,key,miss), "hype":attention,
		"likes":liked, "mods":mods, "other":1.0 if key == "desafio" else (0.45 if key == "plano" else 0.0), "morale":trust}
	wi.mic = mic
	if trust != 0:
		var before := roundi(f.morale)
		Morale.bump(w,f,trust,"Entrevista na pesagem")
		mic.morale = roundi(f.morale) - before
	Fame.add(w,f,attention * 0.23 * Persona.fame_k(f,false))
	var post := Social.reaction(w,f,o,quote,"pesagem",b.id)
	if not String(post.get("reply","")).is_empty():
		mic["reply"] = post.reply
	w.add_news("organizacao" if chair else "resultado", "Na pesagem da %s, %s pega o microfone. “%s”" % [ev.name,f.display_name(),quote], [fid,o.id],true)
	return mic


static func fight_adjustment(b: Bout, fid: int) -> Dictionary:
	var mic: Dictionary = b.weigh.get("mic",{})
	if mic.is_empty():
		return {}
	if int(mic.fid) == fid:
		return mic.get("mods",{})
	return {"qi":float(mic.other)} if mic.other > 0 else {}


## A repercussão fecha o arco da entrevista depois do resultado. Também há
## uma fala do dirigente nas lutas principais simuladas de outras equipes.
static func close(w: GameWorld, b: Bout, winner: int, method: String) -> void:
	var mic: Dictionary = b.weigh.get("mic",{})
	var ev := w.event(b.event_id)
	if ev == null or (mic.is_empty() and (not b.main_event or ev.tier < 1)):
		return
	var person := host(w,ev)
	var text := ""
	if not mic.is_empty():
		if mic.has("follow"):
			return
		var f := w.fighter(int(mic.fid))
		if winner < 0:
			text = "Ninguém resolveu. Quero ouvir os dois antes de fechar a revanche."
		elif winner == f.id:
			if mic.key == "negocio":
				text = "Prometi ouvir e vou cumprir. A equipe de %s pode me procurar." % f.short_name()
			elif mic.key == "desafio":
				text = "Falou, entrou e venceu. %s sustentou a provocação." % f.short_name()
			else:
				text = "%s mostrou no cage o trabalho que descreveu na pesagem." % f.short_name() if b.weigh.get("schedule","") == "vespera" else "O trabalho de %s apareceu na luta." % f.short_name()
			if bool(mic.likes) or mic.key == "negocio":
				Fame.add(w,f,0.9)
				mic["leverage"] = true
		else:
			text = "Pediu uma bolsa maior. Primeiro preciso ver outra vitória." if mic.key == "negocio" else "O microfone era de %s. A noite acabou nas mãos de %s." % [f.short_name(),w.fighter(winner).short_name()]
			if mic.key == "desafio":
				Morale.bump(w,f,-2.0,"Provocou na pesagem e perdeu")
		mic["follow"] = text
	elif winner >= 0:
		var name := w.fighter(winner).short_name()
		var finish := method in ["KO","TKO","FIN"]
		var lines := ["A arena veio abaixo. Quero %s numa noite maior." if finish else "A vitória é de %s. Pra pedir o cinturão, eu quero ver mais.",
			"%s aproveitou a chance. Minha equipe já está revendo a luta.", "É hora de negociar com a equipe de %s. O telefone vai tocar.",
			"%s venceu. Agora vou olhar o ranking antes de prometer outra luta."]
		text = String(lines[person.style]) % name
		if ev.tier == 2 and (ev.ppv or (finish and absi(hash([b.id,w.seed])) % 3 == 0)):
			var star := w.fighter(winner)
			var voice := String(answers(w,b,star)[["equipe","plano","desafio","negocio"].find(_natural(star))].quote)
			w.add_news("resultado", "Antes da luta, %s disse “%s”. Depois da vitória na %s, %s comentou “%s”" % [name,voice,ev.name,person.name,text],[b.a,b.b])
	if text.is_empty():
		return
	b.weigh["chair"] = text
	if not mic.is_empty():
		w.add_news("organizacao" if w.is_president() else "resultado","Após a %s, %s comentou a entrevista da pesagem. “%s”" % [ev.name,person.name,text],[b.a,b.b],true)


static func raise_bonus(w: GameWorld, f: Fighter) -> float:
	for h: Dictionary in f.history.slice(maxi(0, f.history.size() - 4)):
		var b := w.bout(int(h.get("bout",-1)))
		if b != null and b.weigh.has("mic") and int(b.weigh.mic.fid) == f.id and bool(b.weigh.mic.get("leverage",false)):
			var ev := w.event(b.event_id)
			if ev != null and ev.tier == 2 and w.week - b.week <= 52:
				return 0.05
	return 0.0
