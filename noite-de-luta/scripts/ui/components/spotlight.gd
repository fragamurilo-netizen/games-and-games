extends RefCounted
const Watch := preload("res://scripts/systems/form_watch.gd")
const Index := preload("res://scripts/ui/components/league_index.gd")
const FILTERS := [["hot","Embalados"],["youth","Até 25"],["up","Evolução"],["down","Queda"]]


static func picks(w: GameWorld, mode: String, scope: String, div := "") -> Array:
	var out := []
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or (div != "" and div != f.division):
			continue
		var idle := w.week - f.last_fight_week
		var hot := mode in ["hot","youth"]
		if hot and not Watch.hot(w, f):
			continue
		if mode == "youth" and w.age_of(f) > 25:
			continue
		var home := Watch.home(w, f)
		if (scope == "home" and not home) or (scope == "away" and home):
			continue
		var m := Watch.movement(w, f)
		if (mode == "up" and m.delta <= 0) or (mode == "down" and m.delta >= 0):
			continue
		var score := absi(m.delta) * 100.0 + f.level() * 0.5
		if hot:
			# Série inicial da ficha mais evidência recente de atividade.
			var recent := 0
			for h: Dictionary in f.history:
				if int(h.get("week",-999)) >= w.week - 52 and h.get("res") == "V" and not h.get("overturned",false):
					recent += 1
			score = mini(f.streak, 8) * 4 + recent * 5 + int(m.delta) * 2 + f.level() * 0.25 - idle * 0.4
		out.append({"fighter":f,"score":score,"change":m,"home":home})
	out.sort_custom(func(a: Dictionary,b: Dictionary): return a.score > b.score if a.score != b.score else a.fighter.id < b.fighter.id)
	return out


static func profile(w: GameWorld, f: Fighter, data: Container) -> void:
	var m := Watch.movement(w,f)
	var tag := Watch.headline(w,f,m)
	var parts := PackedStringArray()
	if not tag.is_empty():
		parts.append(tag)
	if absi(f.streak) >= 2:
		parts.append("%d %s" % [absi(f.streak), "vitórias seguidas" if f.streak > 0 else "derrotas seguidas"])
	if m.delta != 0:
		parts.append("GER %d → %d · %d sem." % [m.base,m.now,m.weeks])
	if not parts.is_empty():
		var tone := UIColors.GREEN if m.delta > 0 or (m.delta == 0 and f.streak > 0) else UIColors.RED
		data.add_child(UIKit.colored("  ·  ".join(parts),tone,"Small",true))


static func row(w: GameWorld, d: Dictionary, featured := false) -> Control:
	var f: Fighter = d.fighter
	var m: Dictionary = d.change
	var body := UIKit.hbox(12)
	var side := 124 if featured else 100
	if featured:
		ArenaArt.mount(body, ArenaArt.Scene.BLUE if d.home else ArenaArt.Scene.RED)
		ArenaArt.shade(body,0.16,0.87)
	var face := Index.face(w,f,side,side)
	if not featured and not UIColors.light:
		BrandBackdrop.corner_light(face, d.home)
	body.add_child(face)
	var text := UIKit.vbox(0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var main := Color.WHITE if featured else UIColors.TEXT
	var sub := Color("#D9DEE5") if featured else UIColors.MUTED
	var cap := "%s  /  %s  /  %d ANOS" % [Watch.league(w,f), Matchmaker.division_short(f.division), w.age_of(f)]
	text.add_child(Index.line(cap.to_upper(),18,sub,"headline"))
	var title := UIKit.hbox(7)
	title.add_child(UIKit.flag(f.nation,28))
	title.add_child(Index.line(f.display_name().to_upper(),28,main,"headline"))
	text.add_child(title)
	var detail := f.record_text()
	if absi(f.streak) >= 2:
		detail += "  ·  " + I18n.t("%dV seguidas" if f.streak > 0 else "%dD seguidas") % absi(f.streak)
	text.add_child(Index.line(detail,20,sub))
	if m.delta != 0:
		text.add_child(Index.line("GER %d → %d  ·  %d sem." % [m.base,m.now,m.weeks],19,sub))
	body.add_child(text)
	var score := UIKit.vbox(0)
	score.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score.custom_minimum_size.x = 76
	var value := "%+d" % m.delta if m.delta != 0 else str(m.now)
	var accent := Color("#FFCF7C") if featured else (UIColors.RED if m.delta < 0 else UIColors.GREEN)
	var large := Index.line(value,36,accent,"poster")
	large.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_child(large)
	var label := Index.line("GER",17,sub,"headline")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_child(label)
	body.add_child(score)
	return Index.link(body,UIManager.push.bind("fighter",{"id":f.id}),f.display_name())


static func hub(w: GameWorld, c: Container) -> void:
	var all := picks(w,"hot","all")
	if all.is_empty():
		return
	c.add_child(UIKit.section_header("Embalados", "Ver destaques", UIManager.push.bind("rankings",{"spotlight":true})))
	for home: bool in [true,false]:
		for d: Dictionary in all:
			if d.home == home:
				c.add_child(row(w,d,true))
				break


static func build(w: GameWorld, c: Container, screen) -> void:
	var mode := String(screen.params.get("form_filter","hot"))
	var scope := String(screen.params.get("form_scope","all"))
	var div := String(screen.params.get("div",""))
	c.add_child(Index.choices([["all","Mundo"],["home",w.league_short()],["away","Outras ligas"]],scope,func(key: String):
		screen.params["form_scope"] = key
		screen.refresh(),21))
	c.add_child(Index.choices(FILTERS,mode,func(key: String):
		screen.params["form_filter"] = key
		screen.refresh(),21))
	var divs := [["","Todas"]]
	for item: Dictionary in DataDB.divisions():
		divs.append([item.id,Matchmaker.division_short(item.id)])
	c.add_child(UIKit.scroll_tabs(divs,div,func(key: String):
		screen.params["div"] = key
		screen.refresh()))
	var list := picks(w,mode,scope,div).slice(0,30)
	if list.is_empty():
		c.add_child(UIKit.label("Sem variação registrada neste período." if mode in ["up","down"] else "Sem sequência recente nesta seleção.", "Muted",true))
		return
	var header := UIKit.section_header("Últimos seis meses" if mode in ["up","down"] else "Destaques")
	Portrait.add_group_button(header,w,list.map(func(d: Dictionary): return d.fighter))
	c.add_child(header)
	for i in list.size():
		c.add_child(row(w,list[i],i == 0))
