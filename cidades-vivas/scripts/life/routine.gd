class_name Routine
extends RefCounted
## Agenda do dia de quem mora no mapa gerado (RegionSim). Trabalho e escola (de dia, de noite ou
## na escala de plantão), o ambulante que roda os pontos do bairro, o que a casa faz junta (levar
## e buscar os filhos na escola, passeio de fim de semana, o casal que sai para caminhar), as
## saídas de cada um (padaria, almoço perto do trabalho, mercado, praça, bar, porta de casa,
## criança brincando na frente de casa, turma na praça, pelada) e o que o acontecimento do dia
## muda (gripe deixa de cama, boa notícia leva a comemorar, briga leva a dar uma volta sozinho).
## Tudo sai de data/life/rotina.json, com sorteio fixo por pessoa (ou por família) e por dia:
## a mesma pessoa tem sempre o mesmo dia. Quem sai junto sai no mesmo minuto, da mesma porta e
## no passo do mais lento, então anda lado a lado.

const TERREA := ["casa", "sobrado", "barraco", "chale", "enxaimel", "sitio", "palafita", "mansao"]
const NOT_WORKING := ["", "estudante", "aposentado", "desempregado", "do lar"]
const FAR_SPEED := 80.0                  ## metros por minuto de jogo de quem anda longe da vista

var reg: RegionSim
var cfg: Dictionary = {}
var _fam: Dictionary = {}                # "família:dia" -> {id: {"escola": [...], "extra": [...]}}
var _fam_day := -1
var _breaks: Array = []


func setup(r: RegionSim) -> void:
	reg = r
	_breaks = r.cfg.get("intervalos_bairro", [])
	var f := FileAccess.open("res://data/life/rotina.json", FileAccess.READ)
	if f:
		cfg = JSON.parse_string(f.get_as_text())


func label(key: String, fallback := "") -> String:
	return String((cfg.get("rotulos", {}) as Dictionary).get(key, fallback))


# ------------------------------------------------------------------ emprego (chamado por _give_work)

func assign_work(p: Person) -> void:
	## Plantão noturno e ambulante. Sorteio próprio: não mexe na sequência de quem monta a família.
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.id * 97 + 3)
	var amb: Dictionary = cfg.get("ambulante", {})
	if p.job in amb.get("empregos", []):
		p.set_meta("ambulante", true)
		p.set_meta("trabalho", {"pos": p.get_meta("porta"), "nome": "rua", "dentro": false})
		return
	var nt: Dictionary = (cfg.get("noturno", {}) as Dictionary).get(p.job, {})
	if nt.is_empty() or r.randf() >= float(nt.get("chance", 0.0)):
		return
	var ini: Array = nt.get("inicio", [19, 19])
	p.set_meta("noturno", {"inicio": r.randf_range(float(ini[0]), float(ini[1])) * 60.0,
		"horas": float(nt.get("horas", 12)) * 60.0, "escala": String(nt.get("escala", "12x36"))})


# ------------------------------------------------------------------ o plano do dia

func plan(p: Person, day: int) -> Array:
	## [[minuto do dia, lugar], ...] em ordem. Guardado por pessoa até o dia virar.
	if p.has_meta("plano"):
		var c: Array = p.get_meta("plano")
		if int(c[0]) == day:
			return c[1]
	var out := _build(p, day)
	p.set_meta("plano", [day, out])
	return out


func _build(p: Person, day: int) -> Array:
	var home := _home(p)
	var mood := mood_of(p, day)
	if mood == "casa":
		var sick := home.duplicate()
		sick["rotulo"] = label("casa_doente", "Em casa")
		return [[0.0, sick]]
	var out: Array = []
	var fx: Dictionary = _family(p, day).get(p.id, {})
	if fx.has("escola"):
		out = [[0.0, home]]
		out.append_array(fx["escola"])
	else:
		out = _base(p, day)
	out.append_array(fx.get("extra", []))
	# A programação do município respeita o expediente e as saídas da família.
	if reg.game and reg.game.get("household"):
		var event: Dictionary = reg.game.household.calendar.outing(p, day, home.pos)
		if not event.is_empty():
			var start := float(event.inicio) - _travel(home.pos, event.pos)
			var end := float(event.inicio) + float(event.duracao)
			if _free(out, start, end, []):
				out.append([start, event])
				out.append([end, home])
	# acontecimento do dia: uma saída a mais (comemorar, espairecer)
	var hd: Dictionary = (cfg.get("humor_do_dia", {}) as Dictionary).get(mood, {})
	var budget := 2
	if hd.has("saida"):
		if _try_outing(p, day, hd["saida"], 99, out, home, mood):
			budget -= 1
	var list: Array = cfg.get("saidas", [])
	for i in list.size():
		if budget <= 0:
			break
		if _try_outing(p, day, list[i], i, out, home, mood):
			budget -= 1
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	if reg.life:
		reg.life.extend_plan(p, day, out, reg)
	# No máximo uma pausa curta perto de casa ou do serviço.
	# Os compromissos da família, o plantão, o trabalho e os eventos do dia têm precedência.
	if p.is_adult() and not p.has_meta("ambulante") and not p.has_meta("noturno"):
		var roll := posmod(hash(p.id * 1753 + day * 3761), 1000)
		for i in _breaks.size():
			var spec: Dictionary = _breaks[i]
			roll -= int(spec["peso"])
			if roll < 0:
				if not _try_outing(p, day, spec, 256 + i, out, home, mood):
					# Quando não há praça por perto ou a agenda já está ocupada,
					# tenta outro horário no comércio da própria quadra.
					var alternatives: Array = reg.cfg.get("pausas_alternativas", [])
					if not alternatives.is_empty():
						var alt := posmod(hash(p.id * 139 + day * 211), alternatives.size())
						_try_outing(p, day, alternatives[alt], 512 + alt, out, home, mood)
				break
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return out


func mood_of(p: Person, day: int) -> String:
	if reg.life == null or not reg.life.has_method("day_event"):
		return ""
	return String((reg.life.day_event(p, day) as Dictionary).get("plano", ""))


func _home(p: Person) -> Dictionary:
	return {"pos": p.get_meta("porta"), "nome": "casa", "dentro": true}


func _base(p: Person, day: int) -> Array:
	## Casa, trabalho ou escola: o esqueleto do dia (começa sempre com o lugar da meia-noite).
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.id * 31 + day * 977)
	var home := _home(p)
	var wd := (day + 1) % 7
	var work: Dictionary = p.get_meta("trabalho", {})
	var out: Array = [[0.0, home]]
	if work.is_empty():
		return out
	if p.job == "estudante":
		if wd == 0 or wd == 6:
			return out
		var t0 := 6.7 * 60.0 if int(p.get_meta("turno", 0)) == 0 else 12.6 * 60.0
		out.append([t0 - _travel(home["pos"], work["pos"]) + r.randf_range(-8, 4), work])
		out.append([t0 + 300.0 + r.randf_range(0, 15), home])
		return out
	if p.age < 18:
		return out
	if p.has_meta("ambulante"):
		return _vendor(p, day, r, home)
	var nt: Dictionary = p.get_meta("noturno", {})
	if not nt.is_empty():
		var night := work.duplicate()
		night["rotulo"] = label("trabalho_noite", "No trabalho")
		var ini := float(nt["inicio"])
		var dur := float(nt["horas"])
		var trav := _travel(home["pos"], work["pos"])
		if _shift(p, nt, day - 1) and ini + dur > 1440.0:
			out = [[0.0, night], [ini + dur - 1440.0, home]]
		if _shift(p, nt, day):
			out.append([ini - trav, night])
			if ini + dur <= 1440.0:
				out.append([ini + dur, home])
		return out
	if wd == 0 or (wd == 6 and bool(p.get_meta("folga_sabado", true))):
		return out
	var t1 := float(p.get_meta("entrada", 480.0)) + r.randf_range(-12, 12)
	out.append([t1 - _travel(home["pos"], work["pos"]), work])
	out.append([t1 + float(p.get_meta("horas", 540.0)), home])
	return out


func duty(p: Person, place: Dictionary, now: float, until: float) -> Array:
	## Cada funcionário alterna a parte interna do serviço com a portaria.
	## Os intervalos nunca estendem o expediente, a folga ou a troca de turno.
	var post: Dictionary = cfg.ronda[p.job]
	var period := int(post.ciclo)
	var phase := fposmod(now + posmod(hash(p.id * 739), period), period)
	if phase >= float(post.minutos):
		return [place, minf(until, now + period - phase)]
	var end := minf(until, now + float(post.minutos) - phase)
	var b := reg.data.building(int(place.bid))
	if b.is_empty():
		return [place, end]
	var door: Vector3 = place.pos
	var outward := _out_dir(b, door)
	var offset := clampf(float(b.w) * 0.29, 1.1, 2.3)
	if hash(p.id * 37) & 1:
		offset *= -1.0
	var pos := door + outward * 0.35 + LaneNet.right_of(outward) * offset
	pos.y = reg.data.height(pos.x, pos.z)
	return [{"pos": pos, "nome": place.nome, "rotulo": post.rotulo, "ida": post.rotulo,
		"dentro": false, "faz": "porta", "fachada": place.bid, "plantao": true,
		"olhar": atan2(outward.x, outward.z)}, end]


func shelter(p: Person, place: Dictionary) -> Dictionary:
	## Só espera na entrada quem já estava no comércio ou trabalhando na rua.
	## A decisão não muda a cada consulta à agenda.
	var spec: Dictionary = cfg.get("abrigo", {})
	if not p.is_adult() or not (place.has("fachada") or place.get("faz") == "vender"):
		return {}
	var key := hash(p.id * 5051 + Clock.day())
	if posmod(key, 1000) >= 1000.0 * float(spec.get("chance", 0.0)):
		return {}
	var front: Dictionary
	if place.has("fachada"):
		front = place.duplicate()
	else:
		var r := RandomNumberGenerator.new()
		r.seed = key
		front = _dest(p, {"destino": "calcada", "alcance": spec.alcance}, r, place, {}, Clock.day(), 0)
		if front.is_empty():
			return {}
	front["abrigo"] = true
	front["faz"] = "esperar"
	front["ida"] = spec.ida
	front["rotulo"] = spec.rotulo
	return front


func _shift(p: Person, nt: Dictionary, day: int) -> bool:
	if String(nt.get("escala", "")) == "6x1":
		return (day + 1) % 7 != 0
	return posmod(day + p.id, 2) == 0


func _travel(a: Vector3, b: Vector3) -> float:
	if a.distance_to(b) > 1200.0:
		return 25.0
	return a.distance_to(b) / FAR_SPEED + 4.0


func _vendor(p: Person, day: int, r: RandomNumberGenerator, home: Dictionary) -> Array:
	## O ambulante sai cedo e roda os pontos do bairro (praia, praça, porta do comércio, campo),
	## parando um pouco em cada um.
	var amb: Dictionary = cfg.get("ambulante", {})
	var out: Array = [[0.0, home]]
	if r.randf() < 0.15:
		return out                         # folga
	var ini: Array = amb.get("inicio", [8, 9])
	var fim: Array = amb.get("fim", [17, 18])
	var stop: Array = amb.get("parada", [25, 50])
	var t := r.randf_range(float(ini[0]), float(ini[1])) * 60.0
	var end := r.randf_range(float(fim[0]), float(fim[1])) * 60.0
	var kinds: Array = amb.get("lugares", ["praca"])
	var spec := {"destino": "", "faz": "vender", "rotulo": label("vender", "Vendendo na rua"), "ida": "Andando com o carrinho"}
	var tries := 0
	while t < end and tries < 30:
		tries += 1
		spec["destino"] = String(kinds[r.randi() % kinds.size()])
		var pl := _dest(p, spec, r, home, {}, day, -1)
		if pl.is_empty():
			continue
		out.append([t, pl])
		t += r.randf_range(float(stop[0]), float(stop[1])) + 8.0
	out.append([end, home])
	return out


# ------------------------------------------------------------------ saídas de cada um

func _try_outing(p: Person, day: int, s: Dictionary, idx: int, out: Array, home: Dictionary, mood: String) -> bool:
	var wd := (day + 1) % 7
	var weekend := wd == 0 or wd == 6
	if not _fits(p, s.get("quem", {})):
		return false
	if s.has("dias") and not SimWorld._has_day(s["dias"], wd):
		return false
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.id * 17 + day * 1031 + idx * 7 + 1)
	var roll := r.randf()
	var chance := float(s.get("chance", 1.0 if s.has("peso") else 0.2))
	if weekend and s.has("chance_fim_de_semana"):
		chance = float(s["chance_fim_de_semana"])
	if p.age >= 60 and s.has("chance_idoso"):
		chance = float(s["chance_idoso"])
	if mood == "cansado":
		chance *= 1.0 - float(((cfg.get("humor_do_dia", {}) as Dictionary).get("cansado", {}) as Dictionary).get("menos_saidas", 0.35))
	if roll > chance:
		return false
	var win: Array = s.get("janela", [9, 18])
	var dur: Array = s.get("dura", [30, 60])
	var t0 := r.randf_range(float(win[0]), float(win[1])) * 60.0
	var t1 := t0 + r.randf_range(float(dur[0]), float(dur[1]))
	var cur := _where(out, t0)
	var at := String(cur.get("nome", ""))
	var from_work: bool = s.get("onde") == "trabalho" or (s.get("onde") == "ambos" and at != "casa")
	if from_work:
		if cur != p.get_meta("trabalho", {}) or cur.get("longe", false):
			return false
	elif at != "casa":
		return false
	if _where(out, t1) != cur:
		return false
	for e: Array in out:
		if float(e[0]) > t0 - 15.0 and float(e[0]) < t1 + 15.0:
			return false
	var place := _dest(p, s, r, cur if from_work else home, p.get_meta("trabalho", {}), day, idx)
	if place.is_empty():
		return false
	if from_work:
		place["pausa_trabalho"] = true
	out.append([t0, place])
	out.append([t1, cur])
	return true


func _fits(p: Person, q: Dictionary) -> bool:
	var ages: Array = q.get("idade", [0, 120])
	if p.age < int(ages[0]) or p.age > int(ages[1]):
		return false
	if q.has("sexo") and String(q["sexo"]) != p.sex:
		return false
	if q.has("ocupacao") and not _occupation(p) in q["ocupacao"]:
		return false
	if bool(q.get("casa", false)) and not _ground_floor(p):
		return false
	return true


func _occupation(p: Person) -> String:
	if p.job == "estudante":
		return "estuda"
	if p.job == "aposentado":
		return "aposentado"
	if p.job in NOT_WORKING:
		return "sem_trabalho"
	return "trabalha"


func _ground_floor(p: Person) -> bool:
	if not p.has_meta("terrea"):
		var b := reg.data.building(int(p.get_meta("predio", 0)))
		var k := int(b.get("kind", 0))
		p.set_meta("terrea", k < reg.kinds.size() and String(reg.kinds[k]) in TERREA)
	return bool(p.get_meta("terrea"))


func _where(out: Array, t: float) -> Dictionary:
	var best := -1.0
	var cur: Dictionary = {}
	for e: Array in out:
		if float(e[0]) <= t and float(e[0]) >= best:
			best = float(e[0])
			cur = e[1]
	return cur


# ------------------------------------------------------------------ para onde

func _dest(p: Person, s: Dictionary, r: RandomNumberGenerator, home: Dictionary, work: Dictionary, day: int, idx: int) -> Dictionary:
	## Lugar de uma saída. "roda": quem vai ao mesmo lugar no mesmo dia fica em volta do mesmo
	## ponto (a roda da praça, a turma, a porta do bar, as crianças da mesma casa).
	var kind := String(s.get("destino", "praca"))
	var faz := String(s.get("faz", ""))
	var lbl := String(s.get("rotulo", "Saindo"))
	var place := {"nome": lbl, "rotulo": lbl, "ida": String(s.get("ida", "Saindo")), "dentro": false}
	var hp: Vector3 = home["pos"]
	var center := Vector3.INF
	var ring := 0.0
	match kind:
		"comercio", "perto_trabalho":
			var from: Vector3 = hp
			if kind == "perto_trabalho":
				if work.is_empty() or work.get("longe", false) or not work.get("dentro", true):
					return {}
				from = work["pos"]
			var e := reg._errand(from, r)
			if e.is_empty():
				return {}
			if faz == "vender":
				var b := reg.data.building(int(e["bid"]))
				var od := _out_dir(b, e["pos"])
				place["fachada"] = int(e["bid"])
				center = e["pos"] + od * 0.85 + LaneNet.right_of(od) * minf(2.2, float(b.w) * 0.35)
			else:
				e["rotulo"] = lbl
				e["ida"] = place["ida"]
				return e
		"parente":
			var b := _relative(p, r)
			if b.is_empty():
				return {}
			return {"pos": reg._door(b), "nome": lbl, "rotulo": lbl, "ida": place["ida"], "dentro": true}
		"praca", "campo":
			var a := reg._nearest_area(hp, kind, float(s.get("alcance", 900.0 if kind == "praca" else 1200.0)))
			if a.is_empty():
				return {}
			var ar: Dictionary = a["area"]
			place["area"] = ar
			if faz == "" or faz == "praca":
				faz = "pelada" if kind == "campo" else "praca"
			if faz == "pelada" or faz == "caminhada":
				center = a["pos"]
				place["raio_volta"] = clampf(minf(float(ar["w"]), float(ar["d"])) * 0.35, 5.0, 14.0)
				if faz == "caminhada":
					# Cada pessoa já entra na volta em seu trecho. Não atravessam o
					# centro da praça juntas para alcançar a pista.
					var pair := int(s.get("dupla", p.id))
					var lane := posmod(hash(pair * 7 + day), 5)
					place["raio_volta"] *= 0.78 + lane * 0.105
					if pair != p.id:
						place["raio_volta"] -= 0.85
					place["sentido"] = -1 if lane < 2 else 1
					place["fase"] = float(posmod(hash(pair + day * 239), 6283)) / 1000.0
					place["centro"] = center
					center += Vector3(cos(place.fase), 0, sin(place.fase)) * float(place.raio_volta)
			elif bool(s.get("roda", false)):
				# A mesma turma se encontra no mesmo banco. Espalha as outras
				# pela praça. Uma família conserva a referência de todos os membros.
				var salt := day * 31 + idx
				if faz == "roda" or faz == "turma":
					var count := clampi(int(float(ar["w"]) * float(ar["d"]) / 330.0), 3, 16)
					salt += posmod(hash(p.id * 19), mini(count, int(s.get("rodas", count)))) * 101
				center = _group_point(a["pos"], ar, salt)
				ring = 1.25
			else:
				var sp := reg._spot(a, r, lbl)
				center = sp["pos"]
		"praia":
			var bp := reg._nearest_beach(hp, 1400.0)
			if bp.is_empty():
				return {}
			var gr := RandomNumberGenerator.new()
			gr.seed = hash(int(float(bp["x"])) * 7 + int(float(bp["z"])) * 13 + day * 31 + (idx if bool(s.get("roda", false)) else p.id))
			center = reg._beach_spot(bp, gr)["pos"]
			faz = "praia" if faz == "" else faz
			ring = 1.6 if bool(s.get("roda", false)) else 0.0
		"porta", "frente":
			var b := reg.data.building(int(p.get_meta("predio", 0)))
			var out_dir := _out_dir(b, hp)
			center = hp + out_dir * (0.9 if kind == "porta" else 3.2)
			place["olhar"] = atan2(out_dir.x, out_dir.z)
			ring = 1.4 if kind == "frente" else 0.0
			if kind == "porta":
				center += LaneNet.right_of(out_dir) * r.randf_range(-0.8, 0.8)
		"bar_porta", "calcada":
			var bid := reg.shop_front(hp)
			if bid < 0:
				return {}
			var door := reg._door_by_id(bid)
			if door.distance_squared_to(hp) > pow(float(s.get("alcance", 900.0)), 2.0):
				return {}
			# Encontro ao lado da entrada. A fachada dá a direção da calçada:
			# usar a direção da casa do cliente o colocava atrás da parede.
			var b := reg.data.building(bid)
			var od := _out_dir(b, door)
			var side := LaneNet.right_of(od)
			var hand := -1.0 if hash(p.id * 37) & 1 else 1.0
			var spread := clampf(float(b.w) * 0.31, 1.15, 2.1)
			center = door + od * 0.8 + side * hand * spread
			place["centro"] = center
			place["fachada"] = bid
			var reach := minf(0.87, spread - 0.95)
			center += side * r.randf_range(-reach, reach) + od * r.randf_range(-0.45, 0.45)
		"porta_trabalho":
			if work.is_empty() or work.get("longe", false) or not work.has("bid"):
				return {}
			var b := reg.data.building(int(work["bid"]))
			var od := _out_dir(b, work["pos"])
			center = (work["pos"] as Vector3) + od * 1.4 + LaneNet.right_of(od) * r.randf_range(-1.5, 1.5)
			place["olhar"] = atan2(od.x, od.z)
		_:
			return {}
	if center == Vector3.INF:
		return {}
	var pos := center
	if ring > 0.0:
		var ang := float(posmod(hash(p.id * 2654435761), 6283)) / 1000.0
		pos = center + Vector3(cos(ang), 0, sin(ang)) * ring * r.randf_range(0.85, 1.15)
	pos.y = reg.data.height(pos.x, pos.z)
	center.y = reg.data.height(center.x, center.z)
	place["pos"] = pos
	if not place.has("centro"):
		place["centro"] = center
	place["faz"] = faz if faz != "" else "praca"
	return place


func _group_point(c: Vector3, ar: Dictionary, salt: int) -> Vector3:
	var gr := RandomNumberGenerator.new()
	gr.seed = hash(int(float(ar["x"]) * 3.0) + int(float(ar["z"]) * 7.0) + salt * 131)
	var bas := Basis(Vector3.UP, float(ar["rot"]))
	return c + bas * Vector3(gr.randf_range(-0.3, 0.3) * float(ar["w"]), 0, gr.randf_range(-0.3, 0.3) * float(ar["d"]))


func _out_dir(b: Dictionary, door: Vector3) -> Vector3:
	var d := door - Vector3(float(b.get("x", door.x)), door.y, float(b.get("z", door.z)))
	d.y = 0.0
	return d.normalized() if d.length() > 0.1 else Vector3(0, 0, 1)


func _relative(p: Person, r: RandomNumberGenerator) -> Dictionary:
	var c := CostaVerde.cell_of(p.get_meta("porta"))
	var own := int(p.get_meta("predio", -1))
	for t in 8:
		var cc := c + Vector2i(r.randi_range(-2, 2), r.randi_range(-2, 2))
		var list := reg.data.buildings_in_cell(cc.x, cc.y)
		if list.is_empty():
			continue
		var b: Dictionary = list[r.randi() % list.size()]
		var k := int(b["kind"])
		if int(b["id"]) != own and k < reg.kinds.size() and String(reg.kinds[k]) in RegionSim.RESIDENTIAL_KINDS:
			return b
	return {}


# ------------------------------------------------------------------ o que a casa faz junta

func _family(p: Person, day: int) -> Dictionary:
	var ids: Array = p.get_meta("familia", [])
	if ids.size() < 2:
		return {}
	if day != _fam_day:
		_fam_day = day
		_fam.clear()
	var key := "%d:%d" % [int(ids[0]), day]
	if not _fam.has(key):
		_fam[key] = _family_day(ids, day)
	return _fam[key]


func _family_day(ids: Array, day: int) -> Dictionary:
	var members: Array = []
	for id: int in ids:
		var q: Person = reg.by_id.get(id)
		if q and q.alive() and mood_of(q, day) != "casa":
			members.append(q)
	var res: Dictionary = {}
	if members.size() < 2:
		return res
	var base: Dictionary = {}
	for q: Person in members:
		base[q.id] = _base(q, day)
		res[q.id] = {"extra": []}
	var fc: Dictionary = cfg.get("familia", {})
	var home := _home(members[0])
	var r := RandomNumberGenerator.new()
	r.seed = hash(int(ids[0]) * 211 + day * 7349)
	var adults: Array = members.filter(func(q: Person) -> bool: return q.age >= 18)
	# levar e buscar na escola (até a idade de ir sozinho, e escola perto)
	var esc: Dictionary = fc.get("escola", {})
	var wd := (day + 1) % 7
	if not esc.is_empty() and not adults.is_empty() and wd != 0 and wd != 6:
		var groups: Dictionary = {}
		for q: Person in members:
			if q.job != "estudante" or q.age > int(esc.get("idade_max", 10)) or not q.has_meta("trabalho"):
				continue
			var sc: Dictionary = q.get_meta("trabalho")
			if (sc["pos"] as Vector3).distance_to(home["pos"]) > float(esc.get("distancia_max", 1100)):
				continue
			var gk := "%d" % int(q.get_meta("turno", 0))
			if not groups.has(gk):
				groups[gk] = []
			(groups[gk] as Array).append(q)
		for gk: String in groups:
			var kids: Array = groups[gk]
			var sc: Dictionary = (kids[0] as Person).get_meta("trabalho")
			var start := (6.7 if gk == "0" else 12.6) * 60.0 + r.randf_range(-5, 5)
			var trav := _travel(home["pos"], sc["pos"])
			var go := start - trav - 3.0
			var end := start + 300.0 + r.randf_range(0, 10)
			var drop := _free_adult(adults, base, res, go, start + 8.0)
			var pick := _free_adult(adults, base, res, end - trav - 12.0, end + trav + 4.0)
			var g_pace := _group_gait(kids + ([drop] if drop else []) + ([pick] if pick else []))
			var school_go: Dictionary = sc.duplicate()
			var home_back: Dictionary = home.duplicate()
			if drop:
				school_go["junto"] = true
				school_go["grupo"] = int(ids[0]) * 3 + 1
				school_go["passo"] = g_pace
				var spot := _school_spot(sc, (drop as Person).id, r)
				spot["rotulo"] = String(esc.get("ida", "Levando os filhos na escola"))
				spot["nome"] = spot["rotulo"]
				spot["ida"] = spot["rotulo"]
				spot.merge(school_go.duplicate(), false)
				spot["dentro"] = false
				spot["faz"] = "esperar"
				res[drop.id]["extra"].append_array([[go, spot], [start + 6.0, home]])
			if pick:
				home_back["junto"] = true
				home_back["grupo"] = int(ids[0]) * 3 + 2
				home_back["passo"] = g_pace
				var spot2 := _school_spot(sc, (pick as Person).id, r)
				spot2["rotulo"] = label("buscar_escola", "Esperando na porta da escola")
				spot2["nome"] = spot2["rotulo"]
				spot2["ida"] = String(esc.get("volta", "Buscando os filhos na escola"))
				spot2["faz"] = "esperar"
				res[pick.id]["extra"].append_array([[end - trav - 10.0, spot2], [end, home_back]])
			for k: Person in kids:
				var gt := go if drop else start - trav + r.randf_range(-8, 4)
				var bt := end if pick else end + r.randf_range(0, 15)
				res[k.id]["escola"] = [[gt, school_go], [bt, home_back]]
	# um passeio junto (no máximo um por dia)
	for kind: String in ["piquenique", "passeio", "casal", "casal_fim_de_semana"]:
		var spec: Dictionary = fc.get(kind, {})
		if spec.is_empty():
			continue
		if spec.has("dias") and not SimWorld._has_day(spec["dias"], wd):
			continue
		# O hábito é da casa. Quem vai, a que horas e por quanto tempo ainda
		# dependem da agenda daquele domingo. O sorteio das outras saídas fica igual.
		var habit := bool(spec.get("habito", false))
		var roll := posmod(hash(int(ids[0]) * 631), 1000) / 1000.0 if habit else r.randf()
		if not _family_fits(members, String(spec.get("precisa", ""))) or roll > float(spec.get("chance", 0.2)):
			continue
		var win: Array = spec.get("janela", [10, 16])
		var dur: Array = spec.get("dura", [60, 120])
		var t0 := r.randf_range(float(win[0]), float(win[1])) * 60.0
		var t1 := t0 + r.randf_range(float(dur[0]), float(dur[1]))
		var go_list: Array = []
		for q: Person in members:
			if _free(base[q.id] + res[q.id]["extra"], t0, t1, res[q.id].get("escola", [])):
				go_list.append(q)
		if go_list.size() < 2 or go_list.filter(func(q: Person) -> bool: return q.age >= 18).is_empty():
			continue
		# Não levar todos os responsáveis se uma criança pequena precisa ficar em casa.
		if go_list.size() < members.size() and go_list.filter(func(q: Person) -> bool: return q.is_adult()).size() == adults.size():
			if members.any(func(kid: Person) -> bool: return kid.age < 11 and not kid in go_list):
				continue
		var dests: Array = spec.get("destino", ["praca"])
		var dk := String(dests[r.randi() % dests.size()])
		var fz: Dictionary = spec.get("faz", {})
		var rt: Dictionary = spec.get("rotulo", {})
		var s := {"destino": dk, "faz": String(fz.get(dk, "")), "rotulo": String(rt.get(dk, "Passeando")), "ida": String(spec.get("ida", "Saindo")), "roda": true}
		if s["faz"] == "caminhada":
			s["dupla"] = (go_list[0] as Person).id
		var o_pace := _group_gait(go_list)
		var back: Dictionary = home.duplicate()
		back["junto"] = true
		back["grupo"] = int(ids[0]) * 3
		back["passo"] = o_pace
		var ok := true
		var spots: Dictionary = {}
		for q: Person in go_list:
			var pl := _dest(q, s, r, home, {}, 0 if habit else day, 50 + int(ids[0]) % 1000)
			if pl.is_empty():
				ok = false
				break
			pl["junto"] = true
			pl["grupo"] = int(ids[0]) * 3
			pl["passo"] = o_pace
			spots[q.id] = pl
		if not ok:
			continue
		for q: Person in go_list:
			res[q.id]["extra"].append_array([[t0, spots[q.id]], [t1, back]])
		break
	return res


func _family_fits(members: Array, need: String) -> bool:
	var kids := members.filter(func(q: Person) -> bool: return q.age < 13).size()
	var adults := members.filter(func(q: Person) -> bool: return q.age >= 18).size()
	match need:
		"crianca":
			return kids > 0 and adults > 0
		"casal_idoso":
			return members.size() == 2 and (members[0] as Person).age >= 60 and (members[1] as Person).age >= 60
		"casal":
			return members.size() == 2 and adults == 2
	return true


func _free_adult(adults: Array, base: Dictionary, res: Dictionary, a: float, b: float) -> Person:
	for q: Person in adults:
		if _free(base[q.id] + res[q.id]["extra"], a, b, []):
			return q
	return null


func _free(entries: Array, a: float, b: float, school: Array) -> bool:
	var all: Array = entries if school.is_empty() else entries + school
	if String(_where(all, a).get("nome", "")) != "casa":
		return false
	for e: Array in all:
		if float(e[0]) > a - 10.0 and float(e[0]) < b + 10.0:
			return false
	return true


func _school_spot(sc: Dictionary, salt: int, r: RandomNumberGenerator) -> Dictionary:
	var c: Vector3 = sc["pos"]
	var ang := float(posmod(hash(salt * 2654435761), 6283)) / 1000.0
	var q := c + Vector3(cos(ang), 0, sin(ang)) * r.randf_range(2.0, 4.0)
	q.y = reg.data.height(q.x, q.z)
	return {"pos": q, "centro": c, "dentro": false}


# ------------------------------------------------------------------ o passo de cada um

func base_gait(p: Person) -> float:
	var ps: Dictionary = cfg.get("passo", {})
	var key := "adulto"
	if p.age < 13:
		key = "crianca"
	elif p.age < 18:
		key = "adolescente"
	elif p.age >= 80:
		key = "idoso_80"
	elif p.age >= 62:
		key = "idoso"
	var rg: Array = ps.get(key, [0.9, 1.05])
	var f := float(posmod(hash(p.id * 40503 + 7), 1000)) / 1000.0
	return lerpf(float(rg[0]), float(rg[1]), f)


func _group_gait(list: Array) -> float:
	var g := 9.0
	for q in list:
		if q is Person:
			g = minf(g, base_gait(q))
	return g if g < 9.0 else 1.0


func gait(p: Person, place: Dictionary, now: float) -> float:
	## Passo de quem sai agora: idade e jeito, pressa para o trabalho, devagar no passeio, um
	## pouco mais rápido de noite, arrastado no dia cansado ou triste.
	if place.has("passo"):
		return float(place["passo"])
	var ps: Dictionary = cfg.get("passo", {})
	var g := base_gait(p)
	var nm := String(place.get("nome", ""))
	if place.get("dentro", true) and nm != "casa" and nm != "comércio" and not place.has("rotulo"):
		g *= float(ps.get("pressa", 1.1))
	elif not place.get("dentro", true):
		g *= float(ps.get("lazer", 0.86))
	var h := fmod(now, 1440.0) / 60.0
	if h >= 20.0 or h < 5.0:
		g *= float(ps.get("noite", 1.05))
	var day := int(floor(now / 1440.0))
	if mood_of(p, day) == "cansado":
		g *= float(ps.get("cansado", 0.9))
	if p.mind and float((p.mind as Mind).emo.get("tristeza", 0.0)) > 0.5:
		g *= float(ps.get("triste", 0.86))
	return clampf(g, 0.55, 1.25)
