extends RefCounted
## Quem está na lista do celular do atleta: decisão que vence, a produção do evento, as redes e quem conversa com ele.
## Serve à lista do aparelho e ao aviso da tela inicial.
const People := preload("res://scripts/systems/athlete_people.gd")
const Story := preload("res://scripts/systems/athlete_story.gd")
const Manager := preload("res://scripts/systems/athlete_manager.gd")
const Feed := preload("res://scripts/systems/athlete_feed.gd")
const Crew := preload("res://scripts/systems/athlete_crew.gd")
const Small := preload("res://scripts/systems/athlete_small_book.gd")
const Parts := preload("res://scripts/ui/phone/phone_parts.gd")
## Linhas que não são pessoa. Decisão usa o número dela, negativo.
const AGENTS := -1
const SOCIAL := -2
const CREW := -3


## [{"id", "t": quem, "l": a última frase, "at": quando, "n": faltam ler, "p"?: pessoa, "mark"?: [letra, cor], "gone"?}]
static func entries(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	for d: Dictionary in Decisions.of_fighter(w, f.id):
		var who := I18n.t(Decisions.sender(w, d))
		out.append({"id": -100 - int(d.id), "t": who, "l": I18n.t(String(d.t)), "at": GameWorld.week_short(int(d.due)), "n": 1, "mark": [who, Parts.RED]})
	if not f.retired:
		var news := Crew.last(w, f)
		if news != "":
			out.append({"id": CREW, "t": I18n.t("Produção do evento"), "l": news, "at": "", "n": 1 if Crew.waits(w, f) != "" else 0, "mark": ["P", Parts.RED]})
		var talkers := Feed.buzz(w, f)
		out.append({"id": SOCIAL, "t": Social.handle(f), "l": Feed.words(w, f, String(talkers[0][1])), "at": "", "n": Feed.unread(w, f)})
	if Manager.of(w).is_empty():
		out.append({"id": AGENTS, "t": I18n.t("Procurar empresário"), "l": I18n.t("Hoje você negocia sem ninguém"), "at": "", "n": 0, "mark": ["$", Parts.PLATE]})
	for p: Dictionary in Story.inbox(w):
		var chat: Array = p.get("chat", [])
		var last: Dictionary = chat.back() if not chat.is_empty() else {}
		var line := People.role_name(p)
		if not last.is_empty():
			line = Story.words(f, p, last)
			if last.has("m"):
				line = I18n.t("Você: %s") % line
		var when := ago(w, int(last.w)) if not last.is_empty() else ""
		if Small.birthday(w, p) and int(p.get("niver", -9)) != w.week and int(p.get("new", 0)) == 0:
			line = I18n.t("Faz %d hoje") % Small.turns(w, p)
			when = I18n.t("hoje")
		out.append({"id": int(p.id), "t": String(p.name), "l": line, "at": when, "n": int(p.get("new", 0)), "p": p, "gone": bool(p.get("gone", false))})
	return out


static func ago(w: GameWorld, week: int) -> String:
	var n := w.week - week
	return I18n.t("hoje") if n <= 0 else (I18n.t("semana passada") if n == 1 else I18n.t("há %d semanas") % n)


static func letter(words: String, plate: Color) -> Control:
	var l := Parts.Letter.new()
	l.words = words.left(1)
	l.plate = plate
	return l


static func tile(w: GameWorld, f: Fighter, e: Dictionary) -> Control:
	if e.has("mark"):
		return letter(String(e.mark[0]), e.mark[1])
	return face(w, e.p) if e.has("p") else me(w, f, 64)


static func me(w: GameWorld, f: Fighter, px: int) -> Control:
	var v := FightKit.portrait(w, f, px)
	v.custom_minimum_size = Vector2.ZERO
	return v


## Rosto de quem conversa. Criança fica só com a inicial.
static func face(w: GameWorld, p: Dictionary) -> Control:
	if People.age(w, p) < 16:
		return letter(String(p.name), Color("#3E5A4E"))
	var fighter := w.fighter(int(p.get("fid", -1)))
	if fighter != null:
		return me(w, fighter, 64)
	var job: String = {"tecnico": "striking", "fisio": "fisio", "empresario": "promotor", "contato": "promotor"}.get(String(p.k), "fisico")
	var cloth: Array = [Color("#3F4A3C"), Color("#5A3A33"), Color("#33475A"), Color("#4B3F5C"), Color("#5B4E36"), Color("#2F4F4F")]
	var s := {"role": job, "fem": int(p.get("fem", 0)) == 1, "face": int(p.get("face", 1)), "eth": int(p.get("eth", 1)), "age": People.age(w, p)}
	var out := FightKit.staff_portrait(s, 64, cloth[absi(hash(String(p.name))) % cloth.size()])
	out.custom_minimum_size = Vector2.ZERO
	return out
