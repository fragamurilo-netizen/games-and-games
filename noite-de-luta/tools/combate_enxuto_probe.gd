extends SceneTree
## Mede o Combate como leitura: quantas matérias por semana, de quem elas falam, quanto os títulos se
## repetem e quantas palavras a edição tem. Joga N semanas em cada papel com um robô simples.
## godot --headless --path . --script res://tools/combate_enxuto_probe.gd -- --papel=empresario|presidente|atleta --semanas=60 [--seed=2027] [--mostra=3] [--check]

const Mode := preload("res://scripts/systems/athlete_career.gd")

var _weeks := 60
var _role := "empresario"
var _seed := 2027
var _show := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			_weeks = int(a.substr(10))
		elif a.begins_with("--papel="):
			_role = a.substr(8)
		elif a.begins_with("--seed="):
			_seed = int(a.substr(7))
		elif a.begins_with("--mostra="):
			_show = int(a.substr(9))
	var w := _world()
	if w == null:
		print("sem mundo para ", _role)
		quit(1)
		return
	w.tut = {"on": false, "skipped": true, "tips_on": false}
	# Segue dois nomes do ranking, como quem joga costuma fazer.
	for div: String in ["M70", "F52"]:
		var lst: Array = w.rankings.get(div, [])
		if lst.size() > 6:
			w.toggle_follow(w.fighter(int(lst[6])))
	var kinds := {}
	var titles := {}
	var total := 0
	var words := 0
	var known := 0
	var gossip := 0
	var wire := 0
	var notes := {}
	var per := {}
	var by := {}
	var body := {}
	for i in _weeks:
		_turn(w)
		Career.advance_week(w, true)
		var ed: Dictionary = Combate.editions(w).back()
		var arts: Array = ed.get("a", [])
		total += arts.size()
		per[arts.size()] = int(per.get(arts.size(), 0)) + 1
		gossip += (ed.get("g", []) as Array).size()
		for n: Dictionary in w.news:
			if int(n.week) == w.week:
				wire += 1
				notes[n.kind] = int(notes.get(n.kind, 0)) + 1
		for a: Dictionary in arts:
			kinds[a.k] = int(kinds.get(a.k, 0)) + 1
			var t := _bare(w, a, String(a.t))
			titles[t] = int(titles.get(t, 0)) + 1
			by[a.get("by", "-")] = int(by.get(a.get("by", "-"), 0)) + 1
			var text := " ".join(a.p) + " " + String(a.l)
			for q: Dictionary in a.get("qa", []):
				text += " " + String(q.q) + " " + String(q.a)
			words += text.split(" ", false).size()
			for p: String in a.p:
				for s: String in _bare(w, a, p).split(". ", false):
					if s.length() > 24:
						body[s] = int(body.get(s, 0)) + 1
			if _close(w, a):
				known += 1
		if i >= _weeks - _show:
			_print(w, ed)
	var rank := titles.keys()
	rank.sort_custom(func(x: String, y: String) -> bool: return int(titles[x]) > int(titles[y]))
	var top := 0
	for t: String in rank.slice(0, 10):
		top += int(titles[t])
	print("\n%s · semente %d · %d semanas" % [_role, _seed, _weeks])
	print("matérias: %d (%.1f por semana) · por edição %s" % [total, float(total) / _weeks, per])
	print("palavras por semana: %.0f · por matéria: %.0f · bastidores por semana: %.1f · notas curtas por semana: %.1f" % [float(words) / _weeks, float(words) / maxi(1, total), float(gossip) / _weeks, float(wire) / _weeks])
	print("sobre gente que o jogador conhece: %d%%" % roundi(100.0 * known / maxi(1, total)))
	print("dez moldes de título mais usados cobrem %d%% (%d moldes ao todo)" % [roundi(100.0 * top / maxi(1, total)), titles.size()])
	for t: String in rank.slice(0, 10):
		print("   %3d× %s" % [int(titles[t]), t])
	var lines := body.keys()
	lines.sort_custom(func(x: String, y: String) -> bool: return int(body[x]) > int(body[y]))
	print("frases mais repetidas:")
	for t: String in lines.slice(0, 8):
		print("   %3d× %s" % [int(body[t]), t])
	print("tipos: ", kinds)
	print("notas por tipo: ", notes)
	print("quem assina: ", by)
	quit()


## Só pelos dados públicos do jogo, sem perguntar ao Combate: equipe, atleta seguido, adversário da
## equipe (marcado ou recente), rival declarado, campeão ou disputa de cinturão.
func _close(w: GameWorld, a: Dictionary) -> bool:
	var b := w.bout(int(a.get("bout", -1)))
	if b != null and b.title:
		return true
	for id: Variant in a.get("f", []):
		var f := w.fighter(int(id))
		if f == null:
			continue
		if w.is_user_fighter(f) or w.is_followed(f) or w.rank_of(f) == 0:
			return true
		if w.is_president() and b != null and w.event(b.event_id) != null and w.event(b.event_id).tier == 2:
			return true
		for m: Fighter in w.user_fighters():
			if Rivalry.heat(w, f, m) >= 15.0:
				return true
			var nb := w.bout(m.bout_id)
			if nb != null and nb.has(f.id):
				return true
			for h: Dictionary in m.history.slice(-3):
				if int(h.get("opp", -1)) == f.id:
					return true
	return false


func _bare(w: GameWorld, a: Dictionary, t: String) -> String:
	for id: Variant in a.get("f", []):
		var f := w.fighter(int(id))
		if f == null:
			continue
		for n: String in [f.display_name(), f.ring_name(), f.short_name(), f.last]:
			if n.length() > 2:
				t = t.replace(n, "X")
	for f: Fighter in w.fighters.values():
		if f.is_pro() and f.popularity > 10.0 and t.contains(f.short_name()) and f.short_name().length() > 3:
			t = t.replace(f.display_name(), "X").replace(f.short_name(), "X")
	if a.has("ev"):
		t = t.replace(String(a.ev), "E")
	var rx := RegEx.create_from_string("[0-9]+")
	return rx.sub(t, "N", true)


func _print(w: GameWorld, ed: Dictionary) -> void:
	print("\n######## semana %d (%s)" % [int(ed.wk), GameWorld.week_short(int(ed.wk))])
	for a: Dictionary in ed.a:
		print("\n[%s · %s · %.0f] %s" % [Combate.kind_name(String(a.k)), a.get("by", "-"), float(a.s), a.t])
		print("   > ", a.l)
		for p: String in a.p:
			print("   ", p)
		for q: Dictionary in a.get("qa", []):
			print("   P: ", q.q, "\n   R: ", q.a)
	for g: Dictionary in ed.get("g", []):
		print("   ~ [%s] %s" % [g.k, g.t])
	for n: Dictionary in w.news.filter(func(x: Dictionary) -> bool: return int(x.week) == w.week):
		print("   · [%s] %s" % [n.kind, n.text])


func _world() -> GameWorld:
	match _role:
		"presidente":
			return Org.new_career("Liga Global de Combate", "LGC", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], _seed)
		"atleta":
			var w := WorldGenerator.generate(_seed)
			for f: Fighter in w.fighters.values():
				if Mode.eligible(f) and Matchmaker.bookable(w, f) and w.rank_of(f) >= 12 and w.rank_of(f) < 60 and not Leagues.signed(f):
					if Mode.begin(w, f):
						return w
			return null
	return Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, _seed)


func _turn(w: GameWorld) -> void:
	if w.is_president():
		return
	if _role == "empresario" and w.user_fighters().size() < 5 and w.week % 5 == 0:
		var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and Signing.block_reason(w, f) == "")
		free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return Signing.chance(w, a, 0.2, 5, 0.0) * a.level() > Signing.chance(w, b, 0.2, 5, 0.0) * b.level())
		for f: Fighter in free.slice(0, 3):
			if w.user_fighters().size() < 5:
				Signing.offer(w, f, 0.2, 5, 0.0, 0.5 if not f.is_pro() else 0.0)
	for o: Dictionary in w.offers.duplicate():
		if w.offers.has(o):
			Matchmaker.accept_offer(w, o)
	for f: Fighter in w.user_fighters():
		if _role == "empresario" and f.contract.has("fights") and int(f.contract["fights"]) <= 0:
			Signing.renew(w, f, 0.2, 5)
