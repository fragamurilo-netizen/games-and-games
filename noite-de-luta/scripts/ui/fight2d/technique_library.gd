extends RefCounted
## O treino usa o mesmo vocabulário da luta e da reprise. As sequências
## são demonstrações em um mundo isolado, sem sortear ou registrar lutas.
const GROUPS := {"reto":"Jabs e diretos", "arco":"Ganchos e cruzados", "especial":"Outros socos",
	"baixo":"Chutes baixos", "medio":"Chutes no corpo", "alto":"Chutes altos",
	"joelho":"Joelhadas", "cotovelo":"Cotoveladas", "estudo":"Distância",
	"clinch":"Clinch", "queda":"Quedas", "solo":"Chão", "fin":"Finalizações"}
const CLINCH := {"nuca":"Controle de nuca", "cintura":"Cintura", "braco":"Braço por dentro",
	"esgrima":"Esgrima de braços", "grade":"Pressão na grade", "giro":"Giro de saída"}
const GROUND := {"postura":"Quebra de postura", "ponte":"Ponte de quadril", "prender":"Controle de punho",
	"passa":"Passagem de guarda", "raspa":"Raspagem", "soco":"Soco por cima", "martelo":"Martelo",
	"cotovelada":"Cotovelada por cima", "joelhada":"Joelhada no corpo", "levanta":"Retorno em pé"}
const READ := {"estudo":"Leitura de guarda", "finta":"Ameaça de jab", "cortar":"Corte de ângulo"}
const ZONES := {"head":"Cabeça", "body":"Tronco", "legs":"Pernas"}
const POSITIONS := {"guarda":"Guarda", "meia":"Meia-guarda", "lateral":"Cem quilos", "montada":"Montada", "costas":"Costas"}


static func group(k: String) -> String:
	match k.get_slice("_", 0):
		"jab", "direto": return "reto"
		"gancho", "cruzado", "uppercut": return "arco"
		"cotovelada": return "cotovelo"
		"joelhada": return "joelho"
		"chute": return {"head":"alto","body":"medio","legs":"baixo"}[FightEngine.STRIKES[k].zone]
	return "especial"


static func items(family: String) -> Array:
	var rows := []
	var fixed: Dictionary = {"clinch":CLINCH, "solo":GROUND, "estudo":READ}.get(family, {})
	if not fixed.is_empty():
		for key: String in fixed:
			rows.append([key, fixed[key]])
	elif family in ["queda", "fin"]:
		var doc: Dictionary = Styles.doc()["subs" if family == "fin" else "takedowns"]
		for key: String in doc:
			rows.append([key, String(doc[key].name).capitalize()])
	else:
		for key: String in FightEngine.STRIKES:
			if group(key) != family:
				continue
			var label := String(FightEngine.STRIKE_NAMES.get(key,key)).trim_prefix("uma ").trim_prefix("um ")
			rows.append([key, label.left(1).to_upper() + label.substr(1), ZONES[FightEngine.STRIKES[key].zone]])
		rows.sort()
	return rows


static func _event(kind: String, actor: int, data := {}, pos := "", top := -1) -> Dictionary:
	var mode := "solto" if pos.is_empty() else ("clinch" if pos == "clinch" else "chao")
	return {"r":1, "t":12.0, "type":kind, "side":actor, "pos":mode, "top":top,
		"g":pos if top >= 0 else "", "dist":1, "cage":false}.merged(data,true)


static func _tie(side: int, grip: String) -> Dictionary:
	return _event("clinch",side,{"grip":grip,"control":side,"plum":grip=="nuca","ok":true,
		"cage":grip=="grade","dist":2},"clinch")


static func _drop(side: int, k: String, pos: String) -> Dictionary:
	return _event("queda",side,{"td":k,"ok":true},pos,side)


static func sequence(family: String, key: String, side: int, guard := false) -> Array:
	var other := 1 - side
	var steps := []
	match family:
		"estudo":
			var kind := "move" if key == "cortar" else key
			steps.append(_event(kind, side, {"mover":side, "move":"cortar" if key=="cortar" else "avancar",
				"measure":kind=="finta", "k":"jab","dist":0,"angle":0.48 if side==0 else -0.48,"space":0.26}))
		"clinch":
			if key == "esgrima":
				steps.append(_tie(other,"braco"))
			steps.append(_tie(side,"grade" if key=="giro" else key))
			if key == "giro":
				steps.append(_event("solta",other,{"exit":"giro","grip":"grade"}))
		"queda":
			var td := Styles.takedown(key)
			if key == "puxar_guarda":
				steps.append(_event("puxa_guarda",side,{},"guarda",other))
			else:
				if td.get("from","") == "clinch":
					steps.append(_tie(side,"cintura"))
				var best := "guarda"
				for landing: String in td.land:
					if float(td.land[landing]) > float(td.land.get(best,0.0)):
						best = landing
				steps.append(_drop(side,key,best))
		"solo":
			var pos := "lateral" if key=="joelhada" else "guarda"
			var top := other if key in ["ponte","raspa","postura","prender","levanta"] else side
			steps.append(_drop(top,"quadril" if pos=="lateral" else "duas_pernas",pos))
			match key:
				"passa": steps.append(_event("passa",side,{},"meia",top))
				"raspa": steps.append(_event("raspa",side,{},pos,side))
				"levanta": steps.append(_event("levanta",side))
				"postura","ponte","prender":
					steps.append(_event("disputa",side,{"attempt":key,"partial":key!="postura","hips":0.72},pos,top))
				_:
					steps.append(_event("gnp",side,{"gk":key,"hit":true,"z":"body" if key=="joelhada" else "head",
						"posture":0.75,"frame":0.35,"dmg":0.36},pos,top))
		"fin":
			var sub := Styles.sub(key)
			var bottom: bool = sub.bottom.has("guarda")
			var top := other if bottom else side
			var pos := "guarda" if bottom else String(sub.top.front())
			steps.append(_drop(top,"duas_pernas","guarda"))
			if pos != "guarda":
				steps.append(_event("passa",top,{},"meia",top))
			if pos in ["lateral","montada","costas"]:
				steps.append(_event("passa",top,{},"lateral",top))
			if pos in ["montada","costas"]:
				steps.append(_event("passa",top,{},pos,top))
			steps.append(_event("fin",side,{"sub":key,"lock":true,"chain":0},pos,top))
			steps.append(_event("aperta",side,{"sub":key,"n":1,"of":2,"leverage":0.45},pos,top))
			steps.append(_event("escapa",other,{"sub":key},pos,top))
		_:
			var zone: String = FightEngine.STRIKES[key].zone
			var distance := 1 if FightEngine.POOL[1].has(key) else (2 if FightEngine.POOL[2].has(key) else 0)
			steps.append(_event("golpe",side,{"dist":distance,"k":key,"hit":not guard,"z":zone,
				"def":("check" if zone=="legs" else "block") if guard else "","dmg":0.0 if guard else 0.54}))
	for i in steps.size():
		steps[i].t += 1.5*i
	return steps
