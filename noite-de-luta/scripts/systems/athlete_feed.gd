extends RefCounted
## As redes do atleta da pessoa: um post por semana, na voz dele. O que rende não está escrito em lugar nenhum: a torcida
## pede nos comentários, e quem lê acerta o assunto da semana seguinte. Repetir assunto cansa, postar toda semana junta
## gente, e o que se fala do adversário volta depois da luta, para o bem ou para o mal.
##
## Guarda em `w.athlete.rede`: {"log": [posts, o último no fim], "st": semanas seguidas, "best": recorde de curtidas,
## "mark": marca redonda já comemorada, "used": [legendas usadas], "talk": {conversa da semana}, "told": [conversas que já
## apareceram], "seen": semana em que ele abriu o perfil, "owe": {post que voltou depois da luta}}
const Brands := preload("res://scripts/systems/athlete_brands.gd")
const Book := preload("res://scripts/systems/athlete_feed_book.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const KEEP := 12
const NAMES := {"treino": "Treino", "fas": "Torcida", "humor": "Graça", "provocar": "Provocação", "casa": "Em casa", "marca": "Publicidade", "podio": "Pódio", "silencio": "Silêncio"}
## Como cada assunto entra no feed do mundo.
const WORLD := {"treino": "treino", "fas": "torcida", "humor": "vida", "provocar": "desafio", "casa": "vida", "marca": "publi", "podio": "luta"}


static func state(w: GameWorld, f: Fighter) -> Dictionary:
	var s: Dictionary = w.athlete.get("rede", {})
	if s.is_empty():
		var at := 0
		while at < Book.MILES.size() and Social.followers(f) >= int(Book.MILES[at][0]):
			at += 1
		s = {"log": [], "st": 0, "best": 0, "mark": at, "used": [], "talk": {}, "told": [], "seen": -1, "owe": {}}
		w.athlete["rede"] = s
	return s


static func _roll(w: GameWorld, salt: Variant) -> float:
	return float(absi(hash([w.seed, "rede", salt])) % 10007) / 10007.0


static func _one(w: GameWorld, salt: Variant, pool: Array) -> Variant:
	return pool[absi(hash([w.seed, "rede", salt])) % pool.size()]


static func last(w: GameWorld, f: Fighter) -> Dictionary:
	var log: Array = state(w, f).log
	return log.back() if not log.is_empty() else {}


static func posted(w: GameWorld, f: Fighter) -> bool:
	return int(last(w, f).get("w", -1)) == w.week or int(state(w, f).get("quiet", -1)) == w.week


## De quem se fala: o adversário marcado ou o próximo da fila.
static func target(w: GameWorld, f: Fighter) -> Fighter:
	var b := Camp.bout_of(w, f)
	if b != null:
		return w.fighter(b.other(f.id))
	return Social._pitch_target(w, f) if f.is_pro() else null


## A fase da carreira muda a legenda.
static func phase(w: GameWorld, f: Fighter) -> String:
	if not f.injury.is_empty():
		return "machucado"
	if Camp.bout_of(w, f) != null:
		return "luta"
	if Am.on(w):
		var c := _cup(w)
		if not c.is_empty() and w.week - int(c.w) <= 2:
			return "medalha" if int(c.place) <= 3 else "sem"
		return "inscrito" if not Am.entry(w).is_empty() else "livre"
	if not f.history.is_empty():
		var h: Dictionary = f.history.back()
		if w.week - int(h.get("week", -99)) <= 3:
			return {"V": "venceu", "D": "perdeu"}.get(String(h.get("res", "")), "livre")
	return "livre"


## O último campeonato amador dele, sem contar luta casada.
static func _cup(w: GameWorld) -> Dictionary:
	var log: Array = Am.state(w).get("log", [])
	for i in range(log.size() - 1, -1, -1):
		if String(log[i].k) != "inter":
			return log[i]
	return {}


## A provocação do adversário que ele ainda não respondeu, se as redes desta luta estão abertas.
static func jab(w: GameWorld, f: Fighter) -> Dictionary:
	var b := Camp.bout_of(w, f)
	return SemanaLuta.provocou(w, b, f) if b != null and Promo.open(w, f, b, "redes") else {}


## A marca da publicidade desta semana, ou "".
static func _brand(w: GameWorld) -> String:
	var d := Brands.to_post(w)
	return String(d.n) if not d.is_empty() else String((w.athlete.get("sponsor", {}) as Dictionary).get("brand", ""))


static func _has(w: GameWorld, f: Fighter, k: String) -> bool:
	match k:
		"podio":
			# Uma foto por medalha, enquanto ela ainda é notícia.
			var c := _cup(w)
			if c.is_empty() or int(c.place) > 3 or w.week - int(c.w) > 2:
				return false
			return not (state(w, f).log as Array).any(func(p: Dictionary) -> bool: return String(p.k) == "podio" and int(p.w) >= int(c.w))
		"provocar":
			var o := target(w, f)
			return o != null and (Camp.bout_of(w, f) != null or Rivalry.act_wait(w, f, o) == 0)
		"casa":
			return not People.real(w, f) and not People.kin(w).is_empty()
		"marca":
			if _brand(w) == "":
				return false
			if not Brands.wants_post(w).is_empty():
				return true
			for p: Dictionary in state(w, f).log:
				if String(p.k) == "marca" and w.week - int(p.w) < 5:
					return false
	return true


## O que a torcida quer ver nesta semana.
static func want(w: GameWorld, f: Fighter) -> String:
	if _has(w, f, "podio"):
		return "podio"
	var bag: Array = ["treino", "fas", "humor"]
	var b := Camp.bout_of(w, f)
	if _has(w, f, "provocar"):
		bag.append("provocar")
		if b != null and (Rivalry.heat(w, f, target(w, f)) >= 30.0 or b.week - w.week <= 2):
			bag.append_array(["provocar", "treino"])
	if _has(w, f, "casa"):
		bag.append("casa")
	var was := String(last(w, f).get("k", ""))
	bag = bag.filter(func(k: String) -> bool: return k != was)
	return String(_one(w, ["quer", w.week], bag))


## As legendas desta semana: [{"k", "t"}]. Vazio quando ele já postou.
static func choices(w: GameWorld, f: Fighter) -> Array:
	if f.retired or posted(w, f):
		return []
	var out: Array = []
	if not jab(w, f).is_empty():
		for k: String in ["provocar", "humor", "treino"]:
			out.append({"k": k, "t": _caption(w, f, k, "resposta"), "contra": true})
		out.append({"k": "silencio", "t": "Deixar falando sozinho", "contra": true})
		return out
	var when := phase(w, f)
	if _has(w, f, "podio"):
		out.append({"k": "podio", "t": _caption(w, f, "podio", str(int(_cup(w).place)))})
	for k: String in ["treino", "fas", "humor"] if out.is_empty() else ["treino", "fas"]:
		out.append({"k": k, "t": _caption(w, f, k, when)})
	var extra := ["marca", "provocar", "casa"].filter(func(k: String) -> bool: return _has(w, f, k))
	if not extra.is_empty():
		var asked := want(w, f)
		var k: String = "marca" if not Brands.wants_post(w).is_empty() and "marca" in extra else asked if asked in extra else String(_one(w, ["quarta", w.week], extra))
		out.append({"k": k, "t": _caption(w, f, k, when)})
	return out


static func _caption(w: GameWorld, f: Fighter, k: String, when: String) -> String:
	var rows: Dictionary = Book.SAY[k]
	var pool: Array = rows.get(when, rows.get("livre", rows.get("luta", [])))
	if target(w, f) == null or People.real(w, f):
		var calm := pool.filter(func(t: String) -> bool: return not t.contains("avó") and (target(w, f) != null or not t.contains("{opp}")))
		if not calm.is_empty():
			pool = calm
	var used: Array = state(w, f).used
	var fresh := pool.filter(func(t: String) -> bool: return not used.has(t.hash()))
	return String(_one(w, ["fala", w.week, k], fresh if not fresh.is_empty() else pool))


## O texto com os nomes no lugar, na língua da tela.
static func words(w: GameWorld, f: Fighter, raw: String, row := {}) -> String:
	var o := w.fighter(int(row.get("o", -1)))
	if o == null:
		o = target(w, f)
	var out := I18n.t(raw)
	out = out.replace("{opp}", o.short_name() if o != null else "").replace("{brand}", String(row.get("brand", _brand(w))))
	out = out.replace("{old}", String(row.get("old", "")))
	return Pedidos.gender(f, out)


# --- Postar ------------------------------------------------------------------------------------

## Quanto este assunto alcança agora: 1 é uma semana normal.
static func _reach(w: GameWorld, f: Fighter, k: String, photo: float) -> float:
	var v := 0.92 * (1.5 if k == want(w, f) else 1.0)
	var log: Array = state(w, f).log
	for i in range(maxi(0, log.size() - 2), log.size()):
		if String(log[i].k) == k:
			v *= 0.74
	v *= 1.0 + 0.035 * minf(10.0, float(state(w, f).st))
	var fit := Persona.mic_fit(f, {"provocar": "provocar", "fas": "torcida", "treino": "analise"}.get(k, ""))
	v *= 1.0 + 0.14 * fit
	v *= lerpf(0.82, 1.22, _roll(w, ["sorte", w.week, k]))
	v *= 1.0 + 0.2 * photo
	var b := Camp.bout_of(w, f)
	if b != null and b.week == w.week or phase(w, f) in ["venceu", "perdeu"]:
		v *= 1.2
	return v * (0.66 if k == "marca" else 1.0)


## Publica a escolha `i`. `photo` de 0 a 1 é a força da foto (o treino gravado com recorde rende mais); `path` é o arquivo.
## Devolve o post já guardado, com "gain" (seguidores), "g" (0, 1, 2), "best" (verdadeiro no recorde) e "rows" da luta.
static func publish(w: GameWorld, f: Fighter, i: int, photo := 0.0, path := "") -> Dictionary:
	var all := choices(w, f)
	if i < 0 or i >= all.size():
		return {}
	var s := state(w, f)
	var c: Dictionary = all[i]
	var k := String(c.k)
	var b := Camp.bout_of(w, f)
	var o := target(w, f)
	var contra := bool(c.get("contra", false))
	if k == "silencio":
		s["quiet"] = w.week
		if b != null:
			SemanaLuta.aplica(w, b, f, "redes", "silencio", 0.6, contra)
		Repute.add(w, f, 0.6, 0.6, "silêncio")
		return {"k": k, "w": w.week, "t": ""}
	var reach := _reach(w, f, k, photo)
	var before := Social.followers(f)
	var g := 2 if reach >= 1.42 else (0 if reach < 0.84 else 1)
	var row := {"w": w.week, "k": k, "t": String(c.t), "g": g, "cm": [], "lk": 0}
	if o != null:
		row["o"] = o.id
	if k == "podio":
		row["pl"] = int(_cup(w).place)
	if k == "marca":
		row["brand"] = _brand(w)
	if path != "":
		row["p"] = path
	var rows: Array = []
	if b != null:
		row["b"] = b.id
		if Promo.open(w, f, b, "redes") and k != "marca":
			# A casa e a torcida contam igual para a venda da luta.
			var done := Promo.finish(w, f, "redes", "fas" if k == "casa" else k, clampf((reach - 0.5) / 1.15, 0.08, 1.0), 0.0, contra)
			rows = done.rows
	elif k == "provocar" and o != null:
		var why := I18n.t("desafio nas redes")
		if Rivalry.add(w, f, o, 9.0, why):
			Rivalry._announce(w, f, o, why)
		Rivalry._mark_act(w, f, o)
	if k == "provocar":
		Repute.add(w, f, -0.8, 0.0, "desafio")
	elif k in ["fas", "casa"]:
		Repute.add(w, f, 0.5, 0.0, "torcida")
	if g == 2:
		Fame.add(w, f, 0.5)
	# Conta pequena cresce mais depressa: cem pessoas novas mudam o perfil de quem tem quatrocentas.
	var push := [0.0, 0.026, 0.075][g] as float
	if before < 5000:
		push *= 1.7
	if k == "provocar":
		push += 0.012
	Social.bump(f, 1.0 + push)
	var gain := Social.followers(f) - before
	row["n"] = gain
	row["lk"] = maxi(3, roundi(before * 0.055 * pow(reach, 1.6) * lerpf(0.9, 1.15, _roll(w, ["curte", w.week]))))
	var said: Dictionary = Social.reaction(w, f, o if k == "provocar" else null, words(w, f, String(c.t), row), String(WORLD[k]), b.id if b != null else -1)
	said["lk"] = int(row.lk)
	if String(said.get("reply", "")) != "":
		row["re"] = String(said.reply)
	row["cm"] = _crowd(w, f, k, g)
	s.log.append(row)
	Brands.posted(w, f, k, String(row.get("brand", "")))
	while (s.log as Array).size() > KEEP:
		var old: Dictionary = (s.log as Array).pop_front()
		_drop(String(old.get("p", "")))
	s["st"] = int(s.st) + 1
	s["seen"] = w.week
	var used: Array = s.used
	used.append(String(c.t).hash())
	if used.size() > 40:
		used.pop_front()
	var out := row.duplicate(true)
	out["rows"] = rows
	out["record"] = int(s.best) > 0 and int(row.lk) > int(s.best)
	s["best"] = maxi(int(s.best), int(row.lk))
	_miles(w, f)
	return out


static func _drop(path: String) -> void:
	if path != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Três comentários do post: o que acharam dele.
static func _crowd(w: GameWorld, f: Fighter, k: String, g: int) -> Array:
	var pool: Array = (Book.CROWD[k][g] as Array).duplicate()
	if target(w, f) == null:
		pool = pool.filter(func(t: String) -> bool: return not t.contains("{opp}"))
	var out: Array = []
	var n := 3 if g == 2 else 2
	for i in mini(n, pool.size()):
		var t := String(_one(w, ["povo", w.week, i], pool))
		pool.erase(t)
		out.append([_folk(w, [w.week, "a", i]), t])
	return out


static func _folk(w: GameWorld, salt: Variant) -> String:
	return String(_one(w, ["nome", salt], Book.FOLK))


## O que a torcida escreve nesta semana, antes de ele postar: dois pedidos e uma conversa de quem passou por ali.
static func buzz(w: GameWorld, f: Fighter) -> Array:
	var k := want(w, f)
	var pool: Array = (Book.WANT[k] as Array).duplicate()
	var out: Array = []
	for i in 2:
		var t := String(_one(w, ["pede", w.week, i], pool))
		pool.erase(t)
		out.append([_folk(w, [w.week, "b", i]), t])
	out.insert(absi(hash([w.seed, w.week, "meio"])) % 3, [_folk(w, [w.week, "c"]), String(_one(w, ["ruido", w.week], Book.NOISE))])
	return out


# --- Conversas ---------------------------------------------------------------------------------

## A conversa desta semana: {"who", "t", "a": [[resposta, efeito, depois]], "old"?} ou vazio.
static func talk(w: GameWorld, f: Fighter) -> Dictionary:
	var s := state(w, f)
	var now: Dictionary = s.talk
	if int(now.get("w", -1)) == w.week:
		return _talk_row(now)
	if not (s.owe as Dictionary).is_empty():
		s["talk"] = (s.owe as Dictionary).merged({"w": w.week})
		s["owe"] = {}
		return _talk_row(s.talk)
	if (s.log as Array).is_empty() or _roll(w, ["conversa", w.week]) > 0.6:
		return {}
	var b := Camp.bout_of(w, f)
	var open: Array = (Book.TALKS as Dictionary).keys().filter(func(k: String) -> bool:
		return not (s.told as Array).has(k) and (String(Book.TALKS[k].when) != "luta" or b != null and b.week > w.week) and not (k == "escola" and People.real(w, f)))
	if open.is_empty():
		return {}
	s["talk"] = {"w": w.week, "k": String(_one(w, ["qual", w.week], open))}
	return _talk_row(s.talk)


static func _talk_row(now: Dictionary) -> Dictionary:
	var k := String(now.k)
	var base: Dictionary = Book.PRINT_LOST if k == "perdeu" else (Book.PRINT_WON if k == "venceu" else Book.TALKS.get(k, {}))
	return base.merged({"k": k, "old": String(now.get("old", "")), "o": int(now.get("o", -1)), "said": int(now.get("said", -1)), "n": int(now.get("n", 0))}) if not base.is_empty() else {}


static func answer(w: GameWorld, f: Fighter, i: int) -> Dictionary:
	var t := talk(w, f)
	if t.is_empty() or int(t.said) >= 0 or i < 0 or i >= (t.a as Array).size():
		return {}
	var s := state(w, f)
	var fx: Dictionary = (t.a[i] as Array)[1]
	var before := Social.followers(f)
	if fx.has("fo"):
		Social.bump(f, float(fx.fo))
	if fx.has("im") or fx.has("re"):
		Repute.add(w, f, float(fx.get("im", 0.0)), float(fx.get("re", 0.0)), "redes")
	if fx.has("mo"):
		Morale.bump(w, f, float(fx.mo), "Conversa com a torcida")
	if fx.has("cash"):
		w.user_team().add_money(w.week, "Redes", float(fx.cash))
	if fx.has("heat"):
		var o := w.fighter(int(t.o))
		if o == null:
			o = target(w, f)
		if o != null:
			Rivalry.add(w, f, o, float(fx.heat), I18n.t("provocação nas redes"))
	s.talk["said"] = i
	s.talk["n"] = Social.followers(f) - before
	var told: Array = s.told
	told.append(String(t.k))
	while told.size() > Book.TALKS.size() - 4:
		told.pop_front()
	_miles(w, f)
	return talk(w, f)


# --- Semana a semana ---------------------------------------------------------------------------

static func week(w: GameWorld, f: Fighter) -> void:
	var s := state(w, f)
	if not posted(w, f):
		s["st"] = 0
	# O que ele falou do adversário volta quando a luta acaba.
	if not f.history.is_empty():
		var h: Dictionary = f.history.back()
		if int(h.get("week", -1)) == w.week and String(h.get("res", "")) in ["V", "D"]:
			for i in range((s.log as Array).size() - 1, -1, -1):
				var p: Dictionary = s.log[i]
				if String(p.k) == "provocar" and int(p.get("b", -2)) == int(h.get("bout", -1)):
					s["owe"] = {"k": "venceu" if String(h.res) == "V" else "perdeu", "old": words(w, f, String(p.t), p), "o": int(p.get("o", -1))}
					break


## Número redondo de seguidores: alguém de casa percebe antes dele.
static func _miles(w: GameWorld, f: Fighter) -> void:
	var s := state(w, f)
	var at := int(s.mark)
	while at < Book.MILES.size() and Social.followers(f) >= int(Book.MILES[at][0]):
		var p := People.one(w, String(Book.MILES[at][1]))
		if p.is_empty() or bool(p.get("gone", false)):
			p = People.one(w, "amigo")
		if not p.is_empty() and not bool(p.get("gone", false)):
			(load("res://scripts/systems/athlete_story.gd") as GDScript).say(w, f, p, String(Book.MILES[at][2]))
		at += 1
	s["mark"] = at


## Comentários ainda não lidos no perfil.
static func unread(w: GameWorld, f: Fighter) -> int:
	var s := state(w, f)
	if int(s.seen) == w.week:
		return 0
	var t := talk(w, f)
	return 3 + (1 if not t.is_empty() and int(t.said) < 0 else 0) + (1 if not jab(w, f).is_empty() else 0)


static func read(w: GameWorld, f: Fighter) -> void:
	state(w, f)["seen"] = w.week


# --- A foto do treino --------------------------------------------------------------------------

## Guarda o quadro do último treino bom desta semana. `score` de 0 a 1.
static func keep_photo(w: GameWorld, f: Fighter, img: Image, score: float) -> void:
	if img == null or img.is_empty():
		return
	var s := state(w, f)
	var now: Dictionary = s.get("foto", {})
	if int(now.get("w", -9)) == w.week and float(now.get("s", 0.0)) > score:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Promo.FOLDER))
	var path := Promo.file(w, "treino")
	s["foto"] = {"w": w.week, "s": snappedf(score, 0.01), "p": path}
	_write(img, path)


## A foto do pódio, tirada no ginásio. Fica num arquivo só dela: o treino da semana não passa por cima.
static func keep_medal(w: GameWorld, f: Fighter, img: Image) -> void:
	if img == null or img.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Promo.FOLDER))
	var path := Promo.file(w, "podio")
	state(w, f)["medalha"] = {"w": w.week, "p": path}
	_write(img, path)


## A foto de quando ele saiu da academia pela última vez: é ela que abre a tela inicial do celular.
static func keep_home(w: GameWorld, f: Fighter, img: Image, flat := false) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Promo.FOLDER))
	var path := Promo.file(w, "casa")
	state(w, f)["casa"] = {"w": w.week, "p": path, "g": int(w.athlete.get("home", -1)), "d": flat}
	home_shot = ImageTexture.create_from_image(img)
	_write(img, path)


## A mesma foto, já na memória enquanto o jogo está aberto.
static var home_shot: Texture2D


static func home(w: GameWorld, f: Fighter, flat := false) -> Texture2D:
	var c: Dictionary = state(w, f).get("casa", {})
	# Tirada em pé, ele fica no canto que a tela deitada cobre: aí vale o retrato.
	if c.is_empty() or flat and not bool(c.get("d", false)) or w.week - int(c.w) > 6 or int(c.get("g", -1)) != int(w.athlete.get("home", -1)) or not FileAccess.file_exists(String(c.p)):
		return null
	if home_shot == null:
		var img := Image.load_from_file(String(c.p))
		if img != null and not img.is_empty():
			home_shot = ImageTexture.create_from_image(img)
	return home_shot


## Gravar a imagem custa alguns quadros: fica para outra linha. A tarefa é recolhida no fim; esquecida, ela derruba o
## jogo na hora de fechar.
static func _write(img: Image, path: String) -> void:
	var id := WorkerThreadPool.add_task(func() -> void: img.save_webp(path, true, 0.82))
	var tree := Engine.get_main_loop() as SceneTree
	while tree != null and not WorkerThreadPool.is_task_completed(id):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(id)


## A foto que ele tem na mão para o assunto: {"p": arquivo, "s": força} ou vazio.
static func photo(w: GameWorld, f: Fighter, k: String) -> Dictionary:
	if k == "treino":
		var t: Dictionary = state(w, f).get("foto", {})
		if w.week - int(t.get("w", -9)) <= 1 and FileAccess.file_exists(String(t.get("p", ""))):
			return {"p": String(t.p), "s": float(t.s)}
	if k == "podio":
		var m: Dictionary = state(w, f).get("medalha", {})
		if w.week - int(m.get("w", -9)) <= 2 and FileAccess.file_exists(String(m.get("p", ""))):
			return {"p": String(m.p), "s": 1.0}
	if k == "fas":
		var b := Camp.bout_of(w, f)
		var row: Dictionary = Promo.poster_of(w, b) if b != null else {}
		if not row.is_empty() and FileAccess.file_exists(String(row.p)):
			for p: Dictionary in state(w, f).log:
				if int(p.get("b", -2)) == b.id and String(p.get("p", "")).contains("_post_") and String(p.k) == "fas":
					return {}
			return {"p": String(row.p), "s": 0.9}
	return {}


## A foto vira do post: o arquivo do treino muda toda semana, o do post não.
static func freeze(w: GameWorld, path: String) -> String:
	if path == "":
		return ""
	var to := Promo.file(w, "post_%d" % w.week)
	return to if DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(to)) == OK else ""
