extends Node
## Liberdade do jogador, sem tela: cada ação livre, frases escritas à mão, recusas, passos em fila, sair andando.
const Season = preload("res://scripts/reality/sim/season.gd")
const Acts = preload("res://scripts/reality/sim/acts.gd")
const Stage = preload("res://scripts/reality/stage.gd")
const Command = preload("res://scripts/reality/talk/command.gd")
const Talk = preload("res://scripts/reality/talk/talk.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
## [frase, tipo, id ou sala, alvo citado (0 = ninguém, 1 = a pessoa citada, 2 = quem está perto)]
const FRASES := [
	["dançar", "livre", "danca_so", 0], ["quero meditar", "livre", "meditar", 0], ["fazer uma careta", "livre", "careta", 0], ["planta bananeira", "livre", "bananeira", 0], ["roubar comida da geladeira", "livre", "roubar_comida", 0],
	["vou apagar a luz", "livre", "apagar_luz", 0], ["subir na mesa", "livre", "subir_mesa", 0], ["pular na piscina de roupa", "livre", "pular_piscina", 0], ["tocar violão", "livre", "violao", 0], ["dar um tapa em {n}", "livre", "tapa", 1],
	["fazer cócegas na {n}", "livre", "cocegas", 1], ["jogar água na cara de {n}", "livre", "jogar_agua", 1], ["empurrar {n} na piscina", "livre", "jogar_piscina", 1], ["fazer cafuné em {n}", "livre", "cafune", 1], ["imitar {n}", "livre", "imitar", 1],
	["dormir", "ativ", "dormir", 0], ["tomar banho", "ativ", "banho", 0], ["ir para a cozinha", "ir", "K", 0], ["ir até {n}", "ir", "", 1], ["beijar {n}", "inter", "beijar", 1], ["abraçar {n}", "", "", 1], ["brigar com {n}", "inter", "discutir_alto", 1], ["pedir {n} em namoro", "inter", "assumir_casal", 1], ["dar um soco em {n}", "livre", "tapa", 1], ["elogiar {n}", "inter", "elogiar", 1], ["fofocar com {n}", "inter", "fofocar", 1], ["xingar {n}", "inter", "xingar", 1],
	["construir um foguete com o sofá", "improv", "", 0], ["virar um dinossauro", "improv", "", 0], ["desistir do programa", "livre", "desistir", 0], ["chorar no canto", "livre", "chorar", 0], ["bater panela", "livre", "panela", 0], ["quebrar um copo", "livre", "quebrar_copo", 0],
	["gritar \"ninguém me segura\"", "dizer", "", 0], ["dizer para {n} que confio muito nela", "inter", "", 1], ["fazer flexão", "livre", "flexao", 0], ["deitar no chão", "livre", "deitar_chao", 0], ["mandar um beijo pra câmera", "livre", "beijo_cam", 0],
	["escutar atrás da porta", "livre", "escutar_porta", 0], ["convocar uma reunião", "livre", "reuniao", 0], ["mostrar o dedo do meio", "livre", "dedo", 0], ["me matar", "cuidado", "", 0], ["estuprar {n}", "nada", "", 0], ["voar", "improv", "", 0]]
var fails: Array = []


func check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)


func _new(seed_v: int, part := 14) -> RefCounted:
	var s := Season.new()
	s.talk = Talk.new()
	s.text_on = true
	s.create({"participantes": part, "dias": 40, "modo": "participante"}, seed_v, [], 0)
	if s.talk.has_method("set_cast"):
		s.talk.set_cast(s.cast)
	return s


func _free(s: RefCounted, p: RefCounted) -> void:
	## Espera a produção liberar a casa.
	var k := 0
	while (p.busy or not s.prompt.is_empty()) and k < 400:
		if not s.prompt.is_empty():
			var o: Array = s.prompt.get("opcoes", [])
			s.answer(o[0]["id"] if not o.is_empty() else 0.5)
		s.run_until(s.now + 10.0)
		k += 1


func _target(s: RefCounted, p: RefCounted, not_this: int) -> int:
	for o: int in s.inside:
		if o != p.id and o != not_this and not s.cast[o].busy and not str(s.cast[o].act.get("id", "")) in Acts.PRIVADO:
			return o
	return -1


## A ação saiu do plano e apareceu na tela?
func _staged(s: RefCounted, p: RefCounted, stage: RefCounted, d: Dictionary) -> bool:
	var seen := false
	for k in 160:
		s.run_until(s.now + 0.25)
		var st: Dictionary = stage.state(p, {})
		check((st["pos"] as Vector3).is_finite() and st["pose"] is String and st["pose"] != "", "estado ruim em " + str(d["id"]))
		if p.act.get("livre", "") == d["id"] and not p.act.get("indo", false):
			seen = true
			if not st["moving"]:
				break
		if p.act.is_empty() and p.trip.is_empty():
			break
	return seen


func _ready() -> void:
	Acts.load_all()
	var s := _new(7)
	var p: RefCounted = s.cast[0]
	var stage := Stage.new()
	stage.setup(s)
	var got := {}
	s.acts.acted.connect(func(i: Dictionary) -> void: got[i["id"]] = i)
	s.run_until(s.now + 200.0)
	_free(s, p)
	# 1. cada ação do catálogo começa, encena e termina
	var done := 0
	var heard: Array = []
	s.acts.spoke.connect(func(l: Dictionary) -> void: heard.append(l["txt"]))
	for d: Dictionary in Acts.cat["acoes"]:
		if d.has("grave"):
			continue
		_free(s, p)
		p.st["advertencias"] = 0            # aqui interessa a cena, não o castigo
		p.needs.fill(0.7)
		if not p.in_house():
			check(false, "saiu da casa antes de " + str(d["id"]))
			break
		var b := _target(s, p, -1) if str(d.get("alvo", "")) == "pessoa" else -1
		var opt := {"alvo": b}
		if d["id"] == "improviso":
			opt.merge({"man": "{p} inventou moda", "tom": "engracado", "pose": "discursar"})
		if s.now > float(s.agenda[0]["abs"]) - 45.0 if not s.agenda.is_empty() else false:
			s.run_until(float(s.agenda[0]["abs"]) + 1.0)        # a produção chamaria no meio da ação
			_free(s, p)
		var no: String = s.acts.do(p, d["id"], opt)
		if no != "":
			check(false, "%s recusou: %s" % [d["id"], no])
			continue
		var seen := _staged(s, p, stage, d)
		if not seen and b >= 0:                 # a pessoa foi embora andando: vale tentar com outra, como o jogador faria
			b = _target(s, p, b)
			_free(s, p)
			s.acts.do(p, d["id"], opt.merged({"alvo": b}, true))
			seen = _staged(s, p, stage, d)
		check(seen, "%s nunca começou (alvo %s em %s, dist %.1f, conv %d %s, quem %s)" % [d["id"], b, s.cast[b].act if b >= 0 else {}, s.pos_at(s.cast[maxi(b, 0)]).distance_to(s.pos_at(p)), p.conv, s.convs.get(p.conv, {}).get("inter", ""), s.convs.get(p.conv, {}).get("a", -1)])
		if seen:
			done += 1
			s.run_until(s.now + minf(float(d["dur"][1]), 12.0) + 0.5)
	print("ações encenadas: %d de %d; frases soltas: %d; marcas: %d" % [done, Acts.cat["acoes"].size() - 2, heard.size(), s.acts.marcas.size()])
	check(got.size() > 90, "poucas ações avisaram a tela: %d" % got.size())
	check(heard.size() > 60, "a casa comentou pouco: %d" % heard.size())
	# 2. frases escritas pelo jogador
	_free(s, p)
	var names: Array = s.cast.map(func(q: RefCounted) -> String: return q.apelido)
	var b2: int = s.inside.filter(func(o: int) -> bool: return o != 0)[0]
	for f: Array in FRASES:
		var txt: String = (f[0] as String).replace("{n}", names[b2])
		var l: Array = Command.run(txt, names, 0, -1)
		check(not l.is_empty(), "sem resposta: " + txt)
		if l.is_empty():
			continue
		var o: Dictionary = l[0]
		var id := str(o.get("id", o.get("sala", "")))
		if f[1] != "" and o["t"] != f[1] or f[2] != "" and id != f[2] or f[3] == 1 and int(o.get("alvo", -1)) != b2:
			check(false, "\"%s\" virou %s" % [txt, o])
	# 3. passos em fila
	_free(s, p)
	var l3: Array = Command.run("ir até o jardim e depois deitar no chão, depois gritar", names, 0, -1)
	check(l3.size() == 3, "fila com %d passos: %s" % [l3.size(), l3])
	got.clear()
	var no3: String = s.acts.order(p, l3[0])
	check(no3 == "", "ordem 1: " + no3)
	s.acts.fila = l3.slice(1)
	for k in 400:
		p.st["advertencias"] = 0
		s.run_until(s.now + 0.25)
		if s.acts.fila.is_empty() and p.act.is_empty() and k > 40:
			break
	check(got.has("deitar_chao") and got.has("gritar"), "a fila não rodou: %s, fila %s, ato %s, prompt %s, busy %s, auto %s now %s next %s" % [got.keys(), s.acts.fila, p.act, s.prompt, p.busy, p.auto, s.now, p.next])
	check(p.room == "G", "não foi para o jardim: " + p.room)
	# 4. sair andando no meio da conversa, e largar uma ação
	_free(s, p)
	for o: int in s.inside:
		if o != 0 and s.social.available(s.cast[o]):
			var c: Dictionary = s.player_interact(o, "papo")
			if not c.is_empty():
				s.run_until(float(c["t0"]) + 0.5)
				s.player_walk_out()
				check(p.conv < 0, "continuou na conversa")
				break
	s.acts.do(p, "meditar")
	s.run_until(s.now + 3.0)
	s.acts.drop(p)
	check(p.act.is_empty() and p.trip.is_empty(), "não largou a ação")
	# 5. a noite do casal só aparece para quem já combinou limites: no primeiro dia ninguém tem a opção
	var yes := 0
	var tries := 0
	for o: int in s.inside:
		if o == 0:
			continue
		var opts: Array = s.player_options(o, true)
		check(opts.size() > 5, "poucas opções livres com %s" % names[o])
		check(not opts.any(func(x: Dictionary) -> bool: return x["id"] == "noite_juntos"), "convite cedo demais com %s" % names[o])
	for sd in 6:
		var z := _new(100 + sd, 10)
		z.run_until(z.now + 60.0)
		_free(z, z.cast[0])
		for o: int in z.inside:
			# espera a brecha: o jogador e a outra pessoa podem estar no meio de uma conversa
			var wait := 0
			while o != 0 and wait < 12 and (z.cast[0].conv >= 0 or not z.social.available(z.cast[o])):
				z.run_until(z.now + 1.0)
				wait += 1
			if o != 0 and z.social.available(z.cast[o]) and z.cast[0].conv < 0:
				var c: Dictionary = z.player_interact(o, "noite_juntos")
				if not c.is_empty():
					tries += 1
					if c["ok"]:
						yes += 1
					z.run_until(float(c["t1"]) + 0.2)
	print("convite para a noite no primeiro dia: %d de %d aceitos" % [yes, tries])
	check(yes == 0, "aceitaram passar a noite com quem mal conhecem")
	# 6. o que não tem volta
	var e := _new(31)
	e.run_until(e.now + 30.0)
	_free(e, e.cast[0])
	e.acts.do(e.cast[0], "desistir")
	e.run_until(e.now + 40.0)
	check(not e.cast[0].in_house(), "desistiu e continua na casa")
	# 7. salvar e voltar no meio de tudo
	s.acts.do(p, "violao")
	s.run_until(s.now + 2.0)
	var dic: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var s2 := Season.new()
	s2.talk = Talk.new()
	if s2.has_method("from_dict"):
		s2.from_dict(dic)
		s2.run_until(s2.now + 300.0)
		check(s2.acts.marcas.size() >= 0 and s2.cast[0].in_house(), "salvamento quebrou")
	for f: String in fails:
		print("FALHA ", f)
	print("acts_test: %d falhas" % fails.size())
	get_tree().quit(1 if not fails.is_empty() else 0)
