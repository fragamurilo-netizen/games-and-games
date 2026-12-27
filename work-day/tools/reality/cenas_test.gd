extends Node
## Situações da casa, sem tela: encena cada uma com elenco forçado e os dois finais, e depois solta uma temporada
## para ver com que frequência aparecem sozinhas. --id=nome mostra o texto de uma só.
const Season = preload("res://scripts/reality/sim/season.gd")
const Situations = preload("res://scripts/reality/sim/situations.gd")
const Stage = preload("res://scripts/reality/stage.gd")
const Acts = preload("res://scripts/reality/view/avatar_acts.gd")
const Poses = preload("res://scripts/reality/view/avatar_react.gd")
const Pair = preload("res://scripts/reality/view/pair_motion.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const Talk = preload("res://scripts/reality/talk/talk.gd")
const POSE_OK := ["em_pe", "ouvir", "discutir", "chorar", "rir", "sentado", "deitado", "cruzar", "testa_mao", "relaxar", "dormir"]
var fails: Array = []


func check(ok: bool, what: String) -> void:
	if not ok and not what in fails:
		fails.append(what)


func _ready() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--id="):
			only = a.substr(5)
	Situations.load_all()
	Defs.db()
	for d: Dictionary in Situations.cat["cenas"]:
		for l: Array in (d["passos"] as Dictionary).values():
			for st: Dictionary in l:
				check(not st.has("pose") or st["pose"] in POSE_OK or st["pose"] in Acts.POSES, "%s: pose %s não existe" % [d["id"], st.get("pose")])
				check(not st.has("par") or st["par"] in Pair.KINDS, "%s: contato %s não existe" % [d["id"], st.get("par")])
				check(not st.has("inter") or Defs.db().inter_by.has(st["inter"]), "%s: interação %s não existe" % [d["id"], st.get("inter")])
				for r: String in (st["reage"] if st.get("reage") is Array else [st["reage"]] if st.has("reage") else []):
					check(Poses.KIND.has(r), "%s: reação %s não existe" % [d["id"], r])
				for e: Dictionary in [st.get("emo", {}), st.get("emoao", {})]:
					for k: String in e:
						check(Defs.EMO.has(k), "%s: emoção %s não existe" % [d["id"], k])
				for e: Dictionary in [st.get("rel", {}), st.get("relao", {})]:
					for k: String in e:
						check(Defs.REL.has(k), "%s: relação %s não existe" % [d["id"], k])
	var s := Season.new()
	s.talk = Talk.new()
	s.text_on = true
	s.create({"participantes": 16, "dias": 60, "modo": "espectador", "situacoes": 0.0001}, 11, [], -1)
	if s.talk.has_method("set_cast"):
		s.talk.set_cast(s.cast)
	var stage := Stage.new()
	stage.setup(s)
	var said: Array = []
	s.acts.spoke.connect(func(l: Dictionary) -> void: said.append("%s: %s" % [s.cast[l["id"]].apelido, l["txt"]]))
	var heads: Array = []
	s.happened.connect(func(e: Dictionary) -> void:
		if e["d"].has("cena") and e["d"].has("manchete"): heads.append([e["d"]["cena"], e["d"]["manchete"]]))
	s.run_until(3.0 * 1440.0 + 600.0)
	var ended := 0
	for d: Dictionary in Situations.cat["cenas"]:
		if only != "" and d["id"] != only:
			continue
		for turn in 2:
			var k := 0
			while (s.cer.active or s.cast.any(func(q: RefCounted) -> bool: return q.in_house() and q.busy)) and k < 300:
				s.run_until(s.now + 10.0)
				k += 1
			# papéis por ordem, qualquer um serve: aqui o que se mede é a encenação
			var pool: Array = s.inside.filter(func(o: int) -> bool: return s.cast[o].conv < 0 and not str(s.cast[o].act.get("id", "")) in ["banho", "banheiro", "passar_mal", "confessionario"])
			while pool.size() < d["papeis"].size():
				s.run_until(s.now + 5.0)
				pool = s.inside.filter(func(o: int) -> bool: return s.cast[o].conv < 0 and not s.cast[o].busy and not str(s.cast[o].act.get("id", "")) in ["banho", "banheiro", "passar_mal", "confessionario"])
			if turn == 1:
				pool.reverse()
			var forced := {}
			for r: String in d["papeis"]:
				if pool.is_empty():
					break
				forced[r] = pool.pop_front()
			said.clear()
			var h0 := heads.size()
			check(s.acts.cenas.start(d, forced), "%s: não montou elenco" % d["id"])
			var n: int = s.acts.cenas._n
			var guard := 0
			while s.acts.cenas.runs.has(n) and guard < 1500:
				s.run_until(s.now + 0.05)
				guard += 1
				for o: int in s.inside:
					var st: Dictionary = stage.state(s.cast[o], {})
					check((st["pos"] as Vector3).is_finite(), "%s: posição inválida" % d["id"])
			check(guard < 1500, "%s: não terminou" % d["id"])
			if heads.size() > h0:
				ended += 1
			if only != "" or turn == 0:
				print("== %s (%s)%s\n   %s\n   > %s" % [d["nome"], d["id"], "" if heads.size() > h0 else " [interrompida]", "\n   ".join(said.slice(0, 14)), heads[-1][1] if heads.size() > h0 else "-"])
			for o: int in s.inside:
				check(int(s.cast[o].act.get("cena", -1)) != n, "%s: alguém ficou preso na cena" % d["id"])
			s.run_until(s.now + 4.0)
	print("chegaram ao fim: %d de %d" % [ended, (1 if only != "" else Situations.cat["cenas"].size()) * 2])
	if only == "":
		_natural()
	for f: String in fails:
		print("FALHA ", f)
	print("situações: %d falhas" % fails.size())
	get_tree().quit(1 if fails.size() > 0 else 0)


func _natural() -> void:
	## Trinta dias soltos: quantas por dia, quantas diferentes, e salva e carrega no meio.
	var s := Season.new()
	s.create({"participantes": 18, "dias": 60, "modo": "espectador"}, 5, [], -1)
	var n := {}
	s.happened.connect(func(e: Dictionary) -> void:
		if e["d"].has("cena"): n[e["d"]["cena"]] = int(n.get(e["d"]["cena"], 0)) + 1)
	s.run_until(12.0 * 1440.0)
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	check(not d.is_empty(), "não salvou")
	s.run_until(30.0 * 1440.0)
	var tot := 0
	for k: String in n:
		tot += n[k]
	print("30 dias: %d situações, %d diferentes, começaram %d: %s" % [tot, n.size(), s.acts.cenas._n, str(n)])
	check(tot >= 60 and n.size() >= 22, "situações raras demais: %d, %d diferentes" % [tot, n.size()])
