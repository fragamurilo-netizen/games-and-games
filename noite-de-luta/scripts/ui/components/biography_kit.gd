class_name BiographyKit
extends RefCounted
## A tela da Biografia: a abertura na faixa preta, os capítulos e as seções (lutas marcantes, momentos
## especiais, quando parecia que ia ser grande, decepções, voltas por cima, rivais, vida e legado).
## O texto vem pronto de `Biography`; aqui só se monta. O texto corrido nasce em português.

const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const TriviaKit := preload("res://scripts/ui/components/trivia_kit.gd")
## Itens de uma seção antes do "Ver todos".
const FIRST := 5


## Monta tudo em `c`. `open` guarda as seções abertas por inteiro; `redraw` remonta a tela.
## Devolve o índice: {chave da seção: nó}, para o atalho do alto levar até ela.
static func build(w: GameWorld, f: Fighter, c: Container, open: Dictionary, redraw: Callable, jump: Callable) -> Dictionary:
	var bio := Biography.of(w, f)
	var made := {}
	var order: Array = []
	var put := func(key: String, name: String, node: Control) -> void:
		if node != null:
			node.name = "Bio_" + key
			made[key] = node
			order.append([key, name])
	put.call("historia", "A história", _chapters(bio))
	put.call("lutas", "Lutas marcantes", _fights(w, f, bio, open, redraw))
	put.call("momentos", "Momentos", _events(w, f, "momentos", "Momentos especiais", "", bio.moments, open, redraw))
	put.call("promessa", "Promessa", _events(w, f, "promessa", "Quando parecia que ia ser grande", "O que se esperava em cada momento, e no que deu.", bio.promise, open, redraw))
	put.call("decepcoes", "Decepções", _events(w, f, "decepcoes", "Decepções", "As noites que doeram, e o que veio depois.", bio.letdowns, open, redraw))
	put.call("voltas", "Voltas por cima", _events(w, f, "voltas", "Voltas por cima", "", bio.comebacks, open, redraw))
	put.call("rivais", "Rivais", _rivals(w, bio))
	put.call("vida", "Vida", _events(w, f, "vida", "Fora do octógono", "", bio.life, open, redraw))
	put.call("legado", "Legado", _legacy(bio, f))
	put.call("curiosidades", "Curiosidades", TriviaKit.card(w, f, bool(open.get("curiosidades", false)), _flip.bind(open, "curiosidades", redraw)))
	c.add_child(_cover(w, f, bio, order, made, jump))
	for it: Array in order:
		c.add_child(made[it[0]])
	if String(bio.source) != "":
		var note := prose(String(bio.source), "Meta")
		note.name = "BioSource"
		c.add_child(note)
	return made


## O convite na Ficha: o título, o começo da história e o toque para ler tudo.
static func teaser(w: GameWorld, f: Fighter, go: Callable) -> Control:
	var bio := Biography.of(w, f)
	return UIKit.ink_card(func(v: VBoxContainer) -> void:
		v.name = "BiographyTeaser"
		v.add_child(UIKit.kicker("Biografia", UIColors.ACCENT))
		v.add_child(prose(String(bio.title), "H2"))
		v.add_child(prose(String(bio.lead)))
		var b := UIKit.button("Ler a biografia completa", "GhostButton", go)
		b.name = "OpenBiography"
		v.add_child(b), UITokens.S2)


# --- Partes ----------------------------------------------------------------------------------

static func _cover(w: GameWorld, f: Fighter, bio: Dictionary, order: Array, made: Dictionary, jump: Callable) -> Control:
	var log := CareerLog.of(w, f)
	var card := UIKit.ink_card(func(v: VBoxContainer) -> void:
		v.add_child(UIKit.kicker("Biografia", UIColors.ACCENT))
		v.add_child(prose(String(bio.title), "Big"))
		v.add_child(prose(String(bio.lead)))
		var rows: Array = log.rows
		if not rows.is_empty():
			var facts := UIKit.flow(UITokens.S4)
			var a := int((rows[0] as Dictionary).date.year)
			var b := int((rows.back() as Dictionary).date.year)
			for it: Array in [[str(rows.size()), "luta" if rows.size() == 1 else "lutas"], [str(a) if a == b else "%d a %d" % [a, b], "na jaula"],
					[str(int(log.best_run)), "maior sequência"], [str(int(log.conquests)), "cinturão" if int(log.conquests) == 1 else "cinturões"]]:
				if String(it[0]) in ["0", "1"] and it[1] != "luta" and it[1] != "cinturão":
					continue
				if it[1] == "cinturões" and String(it[0]) == "0":
					continue
				var one := UIKit.vbox(0)
				one.add_child(prose(String(it[0]), "H2", false))
				one.add_child(UIKit.label(String(it[1]), "Caps"))
				facts.add_child(one)
			v.add_child(facts)
		if order.size() < 3:
			return
		var index := UIKit.flow(8)
		index.name = "BiographyIndex"
		for it: Array in order.slice(1):
			var node: Control = made[it[0]]
			index.add_child(UIKit.button(String(it[1]), "ChipButton", func() -> void: jump.call(node)))
		v.add_child(index), UITokens.S2)
	card.name = "BiographyCover"
	return card


static func _chapters(bio: Dictionary) -> Control:
	var card := UIKit.card("Card", UITokens.S4)
	for ch: Dictionary in bio.chapters:
		var box := UIKit.vbox(UITokens.S2)
		var top := UIKit.hbox(UITokens.S2)
		var years := prose(String(ch.years), "Caps", false)
		years.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(years)
		if String(ch.rec) != "" and ch.kind != "origem":
			top.add_child(prose(String(ch.rec), "Caps", false))
		box.add_child(top)
		box.add_child(prose(String(ch.title), "H2"))
		for t: String in ch.text:
			box.add_child(prose(t))
		card.add_child(barred(box, String(ch.tone)))
	return UIKit.card_panel(card)


static func _fights(w: GameWorld, f: Fighter, bio: Dictionary, open: Dictionary, redraw: Callable) -> Control:
	var lst: Array = bio.fights
	if lst.is_empty():
		return null
	var card := _section("Lutas marcantes", "Toque numa luta para abrir o adversário.")
	var all := bool(open.get("lutas", false))
	for i in lst.size() if all else mini(FIRST, lst.size()):
		var it: Dictionary = lst[i]
		card.add_child(fight_row(w, f, it.row, String(it.tag), String(it.text)))
	_more(card, lst.size(), FIRST, all, _flip.bind(open, "lutas", redraw))
	return UIKit.card_panel(card)


static func _events(w: GameWorld, f: Fighter, key: String, title: String, sub: String, lst: Array, open: Dictionary, redraw: Callable) -> Control:
	if lst.is_empty():
		return null
	var card := _section(title, sub)
	var all := bool(open.get(key, false))
	for i in lst.size() if all else mini(FIRST, lst.size()):
		card.add_child(event_row(w, f, lst[i]))
	_more(card, lst.size(), FIRST, all, _flip.bind(open, key, redraw))
	return UIKit.card_panel(card)


static func _rivals(w: GameWorld, bio: Dictionary) -> Control:
	if (bio.rivals as Array).is_empty():
		return null
	var card := _section("Rivais da carreira", "")
	for r: Dictionary in bio.rivals:
		var box := UIKit.vbox(UITokens.S1)
		var top := UIKit.hbox(UITokens.S2)
		var o := w.fighter(int(r.id))
		if o != null:
			top.add_child(FightKit.portrait(w, o, 64))
		var name := prose(String(r.name), "H3")
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(name)
		var score := prose(String(r.score), "H2", false)
		score.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		score.add_theme_color_override(&"font_color", UIColors.GREEN if int(r.ahead) > 0 else (UIColors.RED if int(r.ahead) < 0 else UIColors.TEXT))
		top.add_child(score)
		box.add_child(top)
		box.add_child(prose(String(r.text), "Small"))
		for m: String in r.meets:
			box.add_child(prose(m))
		if o != null:
			var row := UIKit.tap_row(box, UIManager.push.bind("fighter", {"id": o.id}))
			row.find_child("Tap", true, false).accessibility_name = String(r.name)
			card.add_child(row)
		else:
			card.add_child(still(box))
	return UIKit.card_panel(card)


static func _legacy(bio: Dictionary, f: Fighter) -> Control:
	if (bio.legacy as Array).is_empty():
		return null
	var card := _section("O que fica" if f.retired else "O que já deixou", "")
	for it: Dictionary in bio.legacy:
		var box := UIKit.vbox(0)
		box.add_child(prose(String(it.title), "H3"))
		if String(it.text) != "":
			box.add_child(prose(String(it.text)))
		card.add_child(barred(box, String(it.get("tone", ""))))
	return UIKit.card_panel(card)


# --- Peças que a linha do tempo também usa ---------------------------------------------------

## Texto corrido da biografia: escrito em português, com nomes próprios, fora do tradutor.
static func prose(text: String, variation := "", wrap := true) -> Label:
	var l := UIKit.label(text, variation, wrap)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


## O mês e o ano de uma luta ou de um acontecimento.
static func stamp(it: Dictionary) -> String:
	var d: Dictionary = it.date if it.has("date") else GameWorld.date_of(int(it.week))
	return Fmt.month_year(int(d.month), int(d.year))


static func tone_color(tone: String) -> Color:
	match tone:
		"gold":
			return ChampBelt.GOLD
		"good":
			return UIColors.GREEN
		"bad":
			return UIColors.RED
	return UIColors.DIM


## O filete colorido à esquerda do conteúdo: ouro, vitória, derrota ou neutro.
static func barred(box: Control, tone: String) -> Control:
	var h := UIKit.hbox(14)
	var mark := ColorRect.new()
	mark.color = tone_color(tone) if tone != "" else UIColors.LINE
	mark.custom_minimum_size.x = 4
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(mark)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(box)
	return h


## Uma luta contada: o resultado, o que ela foi, o adversário, o dia e a frase.
static func fight_row(w: GameWorld, f: Fighter, r: Dictionary, tag: String, text: String) -> Control:
	var v := UIKit.vbox(UITokens.S1)
	var top := UIKit.hbox(UITokens.S2)
	top.add_child(AthleteKit.result_square(String(r.res), 44))
	var head := UIKit.vbox(0)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kick := prose(tag, "Caps", true)
	kick.uppercase = true
	kick.add_theme_color_override(&"font_color", UIColors.ACCENT)
	head.add_child(kick)
	head.add_child(prose(String(r.name), "H3"))
	top.add_child(head)
	var when := prose(stamp(r), "Caps", false)
	when.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(when)
	v.add_child(top)
	v.add_child(prose(text))
	return tap(w, f, r, v)


## Um acontecimento: a data, o título, o texto, o veredito de uma promessa e o que veio depois.
static func event_row(w: GameWorld, f: Fighter, it: Dictionary) -> Control:
	var v := UIKit.vbox(2)
	var top := UIKit.hbox(UITokens.S2)
	var when := prose(stamp(it), "Caps", false)
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(when)
	if String(it.get("verdict", "")) != "":
		top.add_child(UIKit.state_pill(String(it.verdict), {"good": UIColors.GREEN, "gold": UIColors.GREEN, "bad": UIColors.RED}.get(String(it.get("tone", "")), UIColors.MUTED), 16))
	v.add_child(top)
	v.add_child(prose(String(it.title), "H3"))
	if String(it.text) != "":
		v.add_child(prose(String(it.text)))
	if String(it.get("after", "")) != "":
		v.add_child(prose(String(it.after), "Small"))
	var row: Dictionary = it.get("row", {})
	var bar := barred(v, String(it.get("tone", "")))
	return still(bar) if row.is_empty() else tap(w, f, row, bar)


## A linha que não abre nada, com o mesmo recuo e o mesmo filete das que abrem.
static func still(inner: Control) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = "RowPanel"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(inner)
	return p


## Abre a luta: o adversário que está no jogo ou o arquivo dela.
static func tap(w: GameWorld, f: Fighter, r: Dictionary, inner: Control) -> Control:
	var oid := int((r.h as Dictionary).get("opp", -1))
	var go: Callable = ArchiveRoutes.from_history.bind(w, f, r.h) if oid < 0 or w.fighter(oid) == null else UIManager.push.bind("fighter", {"id": oid})
	var row := UIKit.tap_row(inner, go)
	row.find_child("Tap", true, false).accessibility_name = String(r.name)
	return row


static func _section(title: String, sub: String) -> VBoxContainer:
	var card := UIKit.card("Card", UITokens.S2)
	var head := UIKit.vbox(0)
	head.add_child(UIKit.label(title, "Section", true))
	if sub != "":
		head.add_child(UIKit.label(sub, "Small", true))
	card.add_child(head)
	return card


static func _more(card: Container, n: int, first: int, all: bool, cb: Callable) -> void:
	if n <= first:
		return
	var b := UIKit.button("Mostrar menos" if all else "Ver todos (%d)" % n, "TextButton", cb)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.add_child(b)


static func _flip(open: Dictionary, key: String, redraw: Callable) -> void:
	open[key] = not bool(open.get(key, false))
	redraw.call()
