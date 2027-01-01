extends BaseScreen
## Circuito independente. O menu de MMA pode continuar com uma carreira carregada.
const Gym := preload("res://scripts/systems/boxing_gym.gd")
const Talk := preload("res://scripts/systems/boxing_press.gd")
const Camp := preload("res://scripts/systems/boxing_camp.gd")
const Weeks := preload("res://scripts/systems/boxing_weeks.gd")
const WeightGraph := preload("res://scripts/ui/components/boxing_weight_graph.gd")
const League = preload("res://scripts/systems/boxing_world.gd")
const GOLD := Color("#EAC17B")
const RED := Color("#FF5260")
const BLUE := Color("#78ABFF")
const MUTED := Color("#AEB7C6")
const TABS := [["camp","Carreira"],["gym","Academia"],["ranking","Ranking"],["tv","CagePulse TV"]]
const METHOD := {"KO":"Nocaute", "TKO":"Nocaute técnico", "DD":"Decisão dividida", "DU":"Decisão unânime", "DM":"Decisão majoritária", "EMP":"Empate"}
var league := League.new()
var tab := "choose"
var group := 2
var pick := 10
var opp := 0
var focus := "manoplas"
var camp := "normal"
var contract := "garantia"
var chosen := 0
var opponent := 1
var distance := 6
var prep := {}
var _member := 0
var _member_top: Control
var _section := "deal"
var _preparing := 0
var _prepared_cycle := -1
var _camp_owner := 0
var _training_view := "blocks"
var _week := 0
var _first := true
var _rank_page := "peso"
## Exibição: luta avulsa ou torneio; se a avulsa vale cinturão; e o torneio em andamento.
var _quick_page := "luta"
var _stakes := false
var cup := {}
var _cup_size := 8
var _cup_rounds := 6
var _women := false
var _dirty := false
var _new_seed := 0
var _write_path := League.PATH
var _backup_warning := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	max_content_width = 1510 if wide() else 850
	scroll().follow_focus = true
	intro_enabled = false
	_write_path = p.get("path", League.PATH)
	_new_seed = int(p.get("seed", int(Time.get_unix_time_from_system()) % 2147483647))
	if league.restore(_write_path):
		group = league.div_of(league.player)
		tab = "camp"
		_backup_warning = league.loaded_backup
	else:
		league.generate(_new_seed)
		_backup_warning = FileAccess.file_exists(_write_path)


func on_show() -> void:
	if not _first and tab == "camp":
		opp = 0
	_first = false
	refresh()
	if _backup_warning:
		_backup_warning = false
		UIManager.toast("Cópia de segurança recuperada." if league.player else "O arquivo do boxe não pôde ser aberto.")


func _navigate(to: String) -> void:
	tab = to
	if tab in ["camp","ranking"] and league.player:
		group = league.div_of(league.player)
	scroll().scroll_vertical = 0
	refresh()


func _save() -> bool:
	_dirty = not league.save(_write_path)
	if _dirty:
		UIManager.info("Falha ao salvar", "Libere espaço e salve de novo antes de sair do boxe.")
	return not _dirty


func _exit_boxing() -> void:
	if _dirty and not _save():
		return
	UIManager.back()


static func wide() -> bool:
	return UILayout.viewport.x >= 1240 and UILayout.viewport.x > UILayout.viewport.y


static func columns(host: VBoxContainer, ratio := 0.9) -> Array:
	if not wide():
		return [host,host]
	var boxes := []
	var row := UIKit.hbox(26)
	host.add_child(row)
	for side in 2:
		var col := UIKit.vbox(7)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		col.size_flags_stretch_ratio = ratio if side == 0 else 1.0
		row.add_child(col)
		boxes.append(col)
	return boxes


static func heading(c: VBoxContainer, back: Callable, caption: String, gear: Callable = Callable()) -> void:
	var h := UIKit.hbox(12)
	h.add_child(UIKit.icon_button("back", back, "Voltar"))
	var title := UIKit.colored("BOXE", Color.WHITE, "Screen")
	title.add_theme_font_override(&"font", BrandLogo.font(900, 72))
	h.add_child(title)
	var note := _text(caption, "Meta", GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	h.add_child(note)
	if gear.is_valid():
		h.add_child(UIKit.icon_button("gear", gear, "Opções do boxe"))
	c.add_child(h)


static func _text(value: String, kind := "Small", tint := Color.WHITE, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var tag := UIKit.fit_font(UIKit.colored(value, tint, kind), 16)
	tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.horizontal_alignment = alignment
	return tag


static func ribbon(c: VBoxContainer, left: String, right: String, tint := GOLD) -> void:
	var h := UIKit.hbox(8)
	h.add_child(_text(left.to_upper(), "Meta", tint))
	h.add_child(_text(right, "Meta", MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
	c.add_child(h)


static func div_name(d: int) -> String:
	var spec: Array = League.DIVISIONS[d]
	return String(spec[1]) + ("   •   %.2f kg" % spec[2] if spec[2] > 0 else "   •   +90,72 kg")


static func style(f: Fighter) -> String:
	return League.STYLES[f.look.bx_style]


static func _face(w: GameWorld, f: Fighter, px: int) -> Portrait:
	var face := Portrait.new()
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# A mesma receita das telas de MMA: o rosto da ficha é o da coletiva e o do ringue.
	face.setup(Portraits.spec_of(w,f), px)
	return face


static func _fighter_name(f: Fighter, flag_size := 31) -> HBoxContainer:
	var h := UIKit.hbox(10)
	var flag := UIKit.flag(f.nation, flag_size)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(flag)
	h.add_child(_text(f.display_name(),"Section"))
	return h


static func _tile(w: GameWorld, f: Fighter, px: int, label: String, color: Color) -> VBoxContainer:
	var panel := UIKit.vbox(4)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(_text(label, "Meta", color, HORIZONTAL_ALIGNMENT_CENTER))
	panel.add_child(_face(w, f, px))
	panel.add_child(_text(f.last, "Section", Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	panel.add_child(_text(f.record_text() + "  •  %d KO" % f.record.ko_w, "Small", MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	return panel


static func faceoff(c: VBoxContainer, w: GameWorld, red: Fighter, blue: Fighter, width: float) -> void:
	var row := UIKit.hbox(6)
	var px := clampi(int(width * 0.36), 96, 226)
	row.add_child(_tile(w,red,px,style(red).to_upper(),RED))
	row.add_child(UIKit.colored("VS", GOLD, "Section"))
	row.add_child(_tile(w,blue,px,style(blue).to_upper(),BLUE))
	c.add_child(row)


func _hero(c: VBoxContainer, f: Fighter) -> void:
	c.add_child(UIKit.ink_card(func(box: VBoxContainer):
		var line := UIKit.hbox(16)
		var portrait := _face(league.w, f, 192 if wide() else clampi(int(content_width() * 0.33),112,232))
		if league.rank_of(f.id) == 0:
			_wear(portrait, f.id)
		line.add_child(portrait)
		var info := UIKit.vbox(3)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var crown := title_name(league,f)
		info.add_child(_text(crown if league.rank_of(f.id) == 0 else ("#%d   •   %s" % [league.rank_of(f.id), style(f).to_upper()] if crown.is_empty() else "#%d   •   %s" % [league.rank_of(f.id), crown]), "Meta", GOLD))
		info.add_child(_fighter_name(f))
		if not league.belts_of(f.id).is_empty():
			info.add_child(belt_pills(league,f.id,17))
		info.add_child(_text(f.record_text() + "   /   %d KO" % f.record.ko_w, "Section"))
		info.add_child(_text("%d anos   •   %s" % [league.w.age_of(f),f.stance_name()], "Meta", MUTED))
		info.add_child(_text("%d cm   •   %d de alcance" % [f.height_cm, f.reach_cm],"Meta", MUTED))
		line.add_child(info)
		box.add_child(line)
		var row := UIKit.hbox(12)
		for k in ["maos","potencia","defesa","cardio"]:
			var meter := UIKit.vbox(4)
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			meter.add_child(_text("%s  %d" % [Fighter.ATTR_NAMES[k].trim_suffix(" em pé"), roundi(f.a(k))],"Meta"))
			meter.add_child(UIKit.bar(f.a(k), 100, GOLD, 6))
			row.add_child(meter)
		box.add_child(row)))


func _division(c: VBoxContainer) -> void:
	var active := league.divisions_by_weight()
	var row := UIKit.hbox(8)
	for dir in [-1,1]:
		if dir == 1:
			var pick_div := UIKit.button(div_name(group) + "  ▾", "GhostButton", _all_weights)
			pick_div.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pick_div.clip_text = true
			pick_div.accessibility_name = "Escolher categoria"
			row.add_child(pick_div)
		var b := UIKit.button("‹" if dir == -1 else "›","ChipButton",func():
			group = active[posmod(active.find(group) + dir,active.size())]
			refresh())
		b.custom_minimum_size = Vector2(64,58)
		b.accessibility_name = "Categoria anterior" if dir == -1 else "Próxima categoria"
		b.add_theme_font_size_override(&"font_size",36)
		row.add_child(b)
	c.add_child(row)


func _all_weights() -> void:
	var box := UIKit.vbox(6)
	box.add_child(UIKit.section_header("Categorias de boxe"))
	for d: int in league.divisions_by_weight():
		var btn := UIKit.button(div_name(d), "InkButton" if d == group else "GhostButton", func():
			group = d
			UIManager.close_modal()
			refresh())
		box.add_child(btn)
	UIManager.show_modal(box,true)


func _expand_circuit() -> void:
	if not league.expand():
		UIManager.toast("Conclua a luta marcada antes de ampliar o circuito.")
		return
	if league.player:
		_save()
	refresh()
	UIManager.toast("Circuito mundial com 294 atletas e 21 categorias.")


func _format(c: VBoxContainer) -> void:
	if league.ladder.size() > League.COMPACT:
		ribbon(c,"Circuito mundial","21 categorias   •   294 atletas")
	elif league.player:
		c.add_child(UIKit.menu_row("glove","Ampliar circuito","Adicionar mais 13 categorias",func():
			UIManager.confirm("Circuito mundial","Adicionar 182 atletas e seus cinturões a esta carreira? Essa ampliação é permanente. Os oito rankings atuais serão mantidos.","Ampliar",_expand_circuit)))
	else:
		c.add_child(UIKit.button("Circuito mundial   •   21 categorias", "InkButton", _expand_circuit, "glove"))


func _row(c: VBoxContainer, f: Fighter, cb: Callable, selected := false, offer: Dictionary = {}) -> void:
	var pos := league.rank_of(f.id)
	var line := UIKit.hbox(11)
	var rank := UIKit.colored("C" if pos == 0 else "%02d" % pos,GOLD if pos == 0 or selected else MUTED, "Section")
	rank.custom_minimum_size.x = 39
	line.add_child(rank)
	line.add_child(_face(league.w,f,65))
	var texts := UIKit.vbox(0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(_fighter_name(f,24))
	if not league.belts_of(f.id).is_empty():
		texts.add_child(belt_pills(league,f.id))
	var reason := ""
	if not offer.is_empty() and (offer.get("stage","ranked") != "ranked" or not (offer.get("belts",[]) as Array).is_empty()):
		reason = stage_name(offer)
	elif league.reigns[league.div_of(f.id)].challenger == f.id:
		reason = "Desafiante oficial"
	# Para o campeão unificado, o que importa na proposta é de qual entidade o rival é desafiante.
	if league.player and f.id != league.player and league.div_of(league.player) == league.div_of(f.id) and league.belts_of(league.player).size() >= 2 \
			and not bool(offer.get("unify",false)):
		for k: int in league.belts_of(league.player):
			if k > 0 and league.belt_challenger(league.div_of(f.id),k) == f.id:
				reason = I18n.t("Desafiante da %s") % League.BODIES[k][0]
				break
	var line2 := "%s  •  %s" % [style(f) if reason.is_empty() else reason, f.record_text()]
	texts.add_child(_text(line2,"Meta",MUTED if reason.is_empty() else GOLD))
	line.add_child(texts)
	if not offer.is_empty():
		var details := UIKit.vbox(0)
		var r := UIKit.colored("%d R" % offer.rounds, GOLD if offer.title or not (offer.get("belts",[]) as Array).is_empty() else Color.WHITE, "Small")
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		details.add_child(r)
		details.add_child(UIKit.colored(Fmt.money(offer.gross), MUTED, "Meta"))
		line.add_child(details)
	elif tab == "market":
		var price := Gym.price(league,f.id)
		line.add_child(UIKit.colored(cash(price),GOLD if price <= league.balance else MUTED,"Meta"))
	elif f.id == league.player:
		line.add_child(UIKit.kicker("VOCÊ",GOLD))
	else:
		line.add_child(UIKit.colored("%d KO" % f.record.ko_w, MUTED, "Meta"))
	if selected:
		line.add_child(UIKit.icon_rect("check",24,GOLD))
	var press := UIKit.tap_row(line,cb,"CardHighlight" if selected else "RowPanel")
	press.find_child("Tap",true,false).accessibility_name = f.display_name()
	c.add_child(press)


func refresh() -> void:
	max_content_width = 1510 if wide() and tab not in ["quick","settings"] else 850
	var c := reset()
	c.add_theme_constant_override(&"separation", 12)
	var playing := league.player != 0
	var first := "camp" if playing else "choose"
	var back := _exit_boxing if tab == first else _navigate.bind(first)
	if tab == "market":
		heading(c,_navigate.bind("gym"),I18n.t("ACADEMIA"))
		_market(c)
		return
	if tab == "plan":
		heading(c,back,"PREPARAÇÃO   /   " + stage_name(league.quote(league.player,opp)).to_upper())
		_planner(c)
		return
	heading(c, back, GameWorld.week_short(league.w.week) if playing else "CIRCUITO MUNDIAL", _navigate.bind("settings"))
	if _dirty:
		c.add_child(UIKit.button("Salvar de novo","GhostButton",_save))
	if tab == "settings":
		_options(c)
		return
	c.add_child(UIKit.segment(TABS if playing else [["choose","Carreira"],["ranking","Ranking"],["quick","Exibição"]],tab,_navigate))
	match tab:
		"choose": _choose(c)
		"camp": _camp(c)
		"gym": _gym(c)
		"ranking": _rankings(c)
		"quick": _exhibition(c)
		"tv": _tv(c)


func _fitting(c: VBoxContainer, f: Fighter) -> void:
	if league.player and (not league.pending.is_empty() or not league.gym.holds(f.id)):
		return
	c.add_child(UIKit.button(I18n.t("Personalizar atleta"),"InkButton",_tailor.bind(f),"user"))


func _tailor(f: Fighter) -> void:
	if not league.pending.is_empty() or (league.player and not league.gym.holds(f.id)):
		return
	UIManager.close_all_modals()
	var copy := Fighter.from_dict(f.to_dict().duplicate(true))
	# A cópia contém a aparência completa. O retorno usa a identidade do
	# atleta, nunca a posição no ranking ou o mundo de MMA carregado.
	var limit := float(League.DIVISIONS[league.div_of(f.id)][2])
	UIManager.push("look",{"id":f.id,"desk":league.w,"sample":copy,"view":"3d","tab":"corpo",
		"weight_limit":limit,"measured":league.player != 0,"accept":_apply_tailor.bind(f.id)})


func _apply_tailor(sample: Fighter, id: int) -> void:
	var f := league.w.fighter(id)
	if f == null or sample.id != id or not league.pending.is_empty() or (league.player and not league.gym.holds(id)):
		return
	if not league.player:
		f.height_cm = clampi(sample.height_cm,145,215)
		f.reach_cm = clampi(sample.reach_cm,f.height_cm-15,f.height_cm+25)
		var limit := float(League.DIVISIONS[league.div_of(id)][2])
		f.natural_kg = clampf(sample.natural_kg,limit,limit * 1.1) if limit else clampf(sample.natural_kg,90.73,160.0)
	var controls := sample.look.duplicate(true)
	for key: String in ["bx_div","bx_style","bx_since"]:
		if f.look.has(key):
			controls[key] = f.look[key]
	f.look = controls
	f.look0 = sample.look0.duplicate(true)
	VisualIdentity.sync(f)
	if league.player:
		_save()


func _choose(c: VBoxContainer) -> void:
	_format(c)
	_division(c)
	var list: Array = league.ladder[group]
	var selected := league.w.fighter(list[pick])
	var cols := columns(c)
	_hero(cols[0], selected)
	_fitting(cols[0], selected)
	if wide():
		cols[0].add_child(UIKit.section_header("Perfil de carreira"))
		_note(cols[0],Camp.TACTICS[selected.look.bx_style][2])
		ribbon(cols[0],"Objetivo",_path_label(group,selected.id))
		ribbon(cols[0],"Caixa inicial",cash(3000))
	c = cols[1]
	ribbon(c, "Escolha seu atleta", "14 por divisão")
	for ix in [10,11,12,13,7,4,1,0,2,3,5,6,8,9]:
		var id: int = list[ix]
		_row(c,league.w.fighter(id),func():
			pick = ix
			refresh()
			scroll_to_top(), ix == pick)
	footer().add_child(UIKit.button("Assumir " + selected.short_name(), "PrimaryButton", _start.bind(selected.id)))


func _start(id: int) -> void:
	league.choose(id)
	if league.player == 0:
		return
	_save()
	_navigate("camp")


static func stage_name(row: Dictionary) -> String:
	var stage := String(row.get("stage","title" if row.get("title",false) else "ranked"))
	var stake: Array = row.get("belts",[])
	if bool(row.get("unify",false)) and stake.size() >= 2:
		return I18n.t("Unificação") + "  " + League.belt_names(stake)
	if not stake.is_empty() and stage not in ["title","mandatory"]:
		return I18n.t("Cinturão") + " " + League.belt_names(stake)
	return {"title":"Cinturão mundial","mandatory":"Defesa obrigatória","eliminator":"Eliminatória",
		"comeback":"Recuperação","ranked":"Ranking"}.get(stage,"Ranking")


## O título que o atleta carrega hoje, por extenso: indiscutível, unificado, mundial ou de uma entidade.
static func title_name(l: League, f: Fighter) -> String:
	var held: Array = l.belts_of(f.id)
	if held.is_empty():
		return ""
	var fem := f.is_female()
	match l.belt_rank(f.id):
		"indiscutivel":
			return "CAMPEÃ INDISCUTÍVEL" if fem else "CAMPEÃO INDISCUTÍVEL"
		"unificado":
			return "CAMPEÃ UNIFICADA" if fem else "CAMPEÃO UNIFICADO"
	if held[0] == 0:
		return "CAMPEÃ MUNDIAL" if fem else "CAMPEÃO MUNDIAL"
	return ("CAMPEÃ DA %s" if fem else "CAMPEÃO DA %s") % League.BODIES[held[0]][0]


## Uma plaquinha por cinturão, na cor da entidade.
static func belt_pills(l: League, id: int, font := 15) -> HBoxContainer:
	var line := UIKit.hbox(5)
	for k: int in l.belts_of(id):
		line.add_child(UIKit.pill(String(League.BODIES[k][0]), Color(String(League.BODIES[k][2])), font))
	return line


func _path_label(d: int, id: int) -> String:
	var reign: Dictionary = league.reigns[d]
	var rank := league.rank_of(id)
	if rank == 0:
		if reign.challenger:
			return ("Defesa obrigatória" if league.mandatory(d) else "Próxima defesa") + "   •   " + league.w.fighter(reign.challenger).last
		return "Defesa livre   •   Top 4"
	if id == reign.challenger:
		return "Vaga garantida no mundial"
	if reign.challenger:
		return "Desafiante   •   " + league.w.fighter(reign.challenger).last
	if rank == 1 and league.w.fighter(id).streak >= 0 or rank in [2,3] and league.w.fighter(id).streak >= 2:
		return "Disputa de título disponível"
	if league.w.fighter(id).streak <= -2:
		return "Volte a vencer para disputar a vaga"
	return "Vença a eliminatória" if rank <= 4 else "Entre no Top 4"


func _race(c: VBoxContainer, d: int) -> void:
	# Uma foto do campeão e o primeiro da fila dão contexto ao ranking.
	var champ := league.w.fighter(league.crowns[d])
	var state: Dictionary = league.reigns[d]
	var target := league.player if league.player and league.div_of(league.player) == d else champ.id
	var row := UIKit.hbox(14)
	var face := _face(league.w,champ,100)
	_wear(face, champ.id)
	row.add_child(face)
	var panel := UIKit.vbox(1)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := UIKit.hbox(8)
	line.add_child(_text(title_name(league,champ),"Meta",GOLD))
	line.add_child(UIKit.colored("%d DEF" % state.defenses,GOLD,"Meta"))
	panel.add_child(line)
	panel.add_child(_fighter_name(champ,24))
	panel.add_child(_text(_path_label(d,target),"Small",MUTED))
	row.add_child(panel)
	row.add_child(UIKit.icon_rect("forward",22,GOLD))
	var press := UIKit.tap_row(row, _division_story.bind(d),"RowPanel")
	press.find_child("Tap",true,false).accessibility_name = "Histórico do cinturão"
	c.add_child(press)
	_belt_strip(c,d)


## O cinturão no ombro: o da primeira entidade que o atleta tem (o campeão de torneio leva o da principal).
func _wear(face: Portrait, id: int) -> void:
	var held: Array = league.belts_of(id)
	var k: int = held[0] if not held.is_empty() else 0
	face.belt = true
	face.set_belt_look(BeltDesigns.boxing(k), "boxe%d" % k)


## Os quatro cinturões da categoria, cada um com a sigla da entidade e o sobrenome de quem o tem.
func _belt_strip(c: VBoxContainer, d: int) -> void:
	var grid := GridContainer.new()
	grid.columns = 4 if content_width() >= 560 else 2
	grid.add_theme_constant_override(&"h_separation",8)
	grid.add_theme_constant_override(&"v_separation",8)
	for k in League.BODIES.size():
		var holder := league.w.fighter(int(league.belts[d][k]))
		var cell := UIKit.vbox(1)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var art := BeltArt.make(BeltDesigns.boxing(k),150.0,false,"boxe%d" % k)
		art.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		cell.add_child(art)
		cell.add_child(UIKit.pill(String(League.BODIES[k][0]),Color(String(League.BODIES[k][2])),15))
		var who := _text(holder.last,"Small",GOLD if holder.id == league.player else Color.WHITE)
		who.clip_text = true
		cell.add_child(who)
		grid.add_child(cell)
	c.add_child(grid)
	var top := league.w.fighter(int(league.crowns[d]))
	var rank := league.belt_rank(top.id)
	var mine: Array = league.belts_of(league.player) if league.player and league.div_of(league.player) == d else []
	# Uma entidade acabou de tirar um cinturão do atleta: o aviso fica até a próxima luta.
	if league.player and league.div_of(league.player) == d and not league.journal.is_empty():
		var last: Dictionary = league.journal[0]
		for k: int in last.get("stripped",[]):
			if int(league.belts[d][k]) != league.player:
				_note(c,I18n.t("A %s retirou o seu cinturão: passaram %d lutas sem enfrentar o desafiante dela. Agora ele é de %s.") % [
					League.BODIES[k][0],League.STRIP_AFTER,league.w.fighter(int(league.belts[d][k])).last],RED)
	if mine.size() >= 2:
		# Campeão unificado: cada entidade tem o desafiante dela e um prazo em lutas.
		for k: int in mine:
			var left := league.belt_deadline(d,k)
			var due := league.belt_challenger(d,k) if k > 0 else 0
			if left >= 0 and due != 0:
				_note(c,I18n.t("%s: enfrente %s em até %d %s para manter o cinturão.") % [League.BODIES[k][0],league.w.fighter(due).last,left,
					I18n.t("luta") if left == 1 else I18n.t("lutas")],GOLD if left <= 1 else MUTED)
	elif rank == "indiscutivel":
		_note(c,I18n.t("%s tem os quatro cinturões da categoria.") % top.last,GOLD)
	elif not mine.is_empty():
		_note(c,"Quem tem cinturão põe em jogo toda vez que luta. Vencer outro campeão unifica.",MUTED)


func _division_story(d: int) -> void:
	var box := UIKit.vbox(12)
	var champ := league.w.fighter(league.crowns[d])
	var reign: Dictionary = league.reigns[d]
	ribbon(box,League.DIVISIONS[d][1],"TÍTULO MUNDIAL")
	_hero(box,champ)
	ribbon(box,"Defesas no reinado",str(reign.defenses))
	if reign.since > 0:
		ribbon(box,"Conquista",GameWorld.fight_date_text(reign.since))
	if reign.challenger:
		var f := league.w.fighter(reign.challenger)
		ribbon(box,"Desafiante","Obrigatória" if league.mandatory(d) else "Vaga garantida")
		_row(box,f,func():
			UIManager.close_modal()
			_bio(f))
	else:
		box.add_child(UIKit.label("Vencer a eliminatória garante a vaga. A disputa direta também está aberta ao número 1 sem derrota na última luta e ao Top 3 com duas vitórias seguidas.", "Small",true))
	box.add_child(UIKit.section_header("Cinturões da categoria"))
	for k in League.BODIES.size():
		var holder := league.w.fighter(int(league.belts[d][k]))
		ribbon(box,"%s   •   %s" % [League.BODIES[k][0],I18n.t(String(League.BODIES[k][1]))],holder.last,Color(String(League.BODIES[k][2])))
	box.add_child(UIKit.label("O cinturão da UGR é o do campeão mundial, no topo do ranking. Os outros três mudam de mão em qualquer luta do dono. Quem junta dois é campeão unificado; os quatro, indiscutível. Campeão com mais de um cinturão tem de enfrentar o desafiante de cada entidade a cada 4 lutas, ou ela retira o cinturão.", "Small",true))
	var items := league.recent(d,0,18)
	if not items.is_empty():
		box.add_child(UIKit.section_header("Noites da divisão"))
		for item: Dictionary in items:
			_history_row(box,item,0)
	box.add_child(UIKit.button("Voltar","GhostButton",UIManager.close_modal))
	UIManager.show_modal(box,true)


func _history_row(c: VBoxContainer, item: Dictionary, id: int) -> void:
	var win := int(item.winner)
	var victor := int(item.a if win == 0 else item.b)
	var name := "%s   vs   %s" % [item.red,item.blue]
	var tag := "EMP" if win < 0 else ("V" if id == victor else "D")
	var tint := MUTED if win < 0 else (BLUE if id == victor else RED)
	var result := "%s   R%d" % [item.method,item.round]
	if id != 0:
		name = String(item.red if item.b == id else item.blue)
		if item.a == id and league.gym.holds(id) and item.net > 0:
			result += "   •   " + Fmt.money(item.net)
		if not item.after.is_empty():
			var pos := int(item.after[0 if id == item.a else 1])
			name += "   /   " + ("C" if pos == 0 else "#%d" % pos)
	else:
		tag = "R%d" % item.round
		tint = GOLD if item.stage in ["mandatory","title"] or item.has("belts") else MUTED
		result = "Empate" if win < 0 else "%s   •   %s" % [item.red if win == 0 else item.blue,item.method]
	var line := UIKit.hbox(12)
	line.add_child(UIKit.pill(tag,tint))
	var info := UIKit.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_text(name,"Section"))
	ribbon(info,stage_name(item),GameWorld.fight_date_text(item.week),GOLD if item.stage in ["eliminator","title","mandatory"] or item.has("belts") else MUTED)
	info.add_child(_text(item.venue + "   /   " + result,"Meta",MUTED))
	line.add_child(info)
	for row: Dictionary in league.journal + league.archive:
		if row.a == item.a and row.b == item.b and row.week == item.week:
			line.add_child(UIKit.icon_rect("play",24,RED))
			c.add_child(UIKit.tap_row(line,func():
				UIManager.close_modal()
				_live(row,"replay")))
			return
	c.add_child(line)


func _camp(c: VBoxContainer) -> void:
	var f := league.w.fighter(league.player)
	group = league.div_of(f.id)
	# A coletiva é a próxima decisão depois de assinar: no celular abre a página.
	if not wide():
		_conference(c,league.pending)
	var parts := columns(c)
	var profile: VBoxContainer = parts[0]
	if wide():
		_conference(parts[1],league.pending)
	ribbon(profile, League.DIVISIONS[group][1], "Caixa   " + cash(league.balance))
	_hero(profile, f)
	_fitting(profile,f)
	_race(profile,group)
	profile.add_child(UIKit.section_header(I18n.t("Academia   %d / %d") % [league.gym.team().size(),Gym.CAP],"Gerenciar",_navigate.bind("gym")))
	if wide() or not league.journal.is_empty() or not league.pending.is_empty():
		profile.add_child(UIKit.section_header("Minha equipe", "Extrato", _ledger))
		for last: Dictionary in league.journal:
			if last.a != f.id:
				continue
			var verdict: String = ["Vitória","Derrota"][last.result.winner] if last.result.winner >= 0 else "Empate"
			ribbon(profile, "%s   /   %s" % [verdict,last.blue.last],"+" + cash(last.net))
			break
		ribbon(profile,"Carga acumulada","%d / 7" % league.carried_load())
		profile.add_child(UIKit.bar(league.carried_load(),7,RED,7))
		if league.carried_load() > 0:
			_note(profile, "Prolongue o camp ou contrate fisioterapia para preservar o gás.")
	c = parts[1]
	if not league.pending.is_empty():
		var row := league.pending
		ribbon(c, stage_name(row), GameWorld.fight_date_text(row.week))
		var rival := league.w.fighter(row.b)
		_row(c, rival, _bio.bind(rival),false,row)
		ribbon(c, League.GYMS[row.focus], League.CAMPS[row.get("camp","normal")])
		if row.has("prep"):
			ribbon(c,Camp.DRILLS[row.prep.drill],Camp.FINISH[row.prep.finish])
			ribbon(c,Camp.STAFF[row.prep.staff],"Entrada paga   " + cash(row.advance))
			ribbon(c,"Abertura",League.PLANS[row.prep.plan])
			_note(c,Camp.TACTICS[row.prep.plan][2])
			_camp_archive(c,row)
		if not row.plans.is_empty():
			ribbon(c,"Retomar","Round %d de %d" % [row.plans.size()+1,row.rounds])
		var label := "Voltar ao ringue" if not row.plans.is_empty() else "Ir ao ringue"
		footer().add_child(UIKit.button(label,"PrimaryButton",_live.bind(row,"career")))
		return
	var choices := league.options()
	if choices.is_empty():
		var duty := league.gym.priority(league)
		if duty:
			_note(c,I18n.t("%s tem uma disputa obrigatória de cinturão.") % league.w.fighter(duty).display_name(),GOLD)
			footer().add_child(UIKit.button("Assumir o canto","PrimaryButton",_corner.bind(duty)))
		return
	if not choices.has(opp):
		opp = choices[0]
	c.add_child(UIKit.section_header("Propostas","Meu histórico",_bio.bind(f)))
	for id: int in choices:
		_row(c,league.w.fighter(id),func():
			opp = id
			refresh(),id == opp,league.quote(f.id,id))
	var offer := league.quote(f.id,opp)
	var blue := league.w.fighter(opp)
	if wide():
		_note(c, Camp.INTEL[blue.look.bx_style])
	var actions := UIKit.hbox(8)
	actions.add_child(UIKit.button("Observar","GhostButton",_training.bind("scout"),"search"))
	var stake: Array = offer.get("belts",[])
	var action := "Unificar" if bool(offer.get("unify",false)) else ("Defender" if league.rank_of(f.id) == 0 or (not league.belts_of(f.id).is_empty() and league.belts_of(opp).is_empty()) else ("Cinturão" if offer.title or not stake.is_empty() else "Negociar"))
	var choose := UIKit.button(action + "   /   " + blue.last,"PrimaryButton", _training.bind("deal"))
	choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choose.clip_text = true
	actions.add_child(choose)
	footer().add_child(actions)


func _gym(c: VBoxContainer) -> void:
	var gym := league.gym
	var roster := gym.team()
	var locked := not league.pending.is_empty()
	var duty := gym.priority(league)
	if _member not in roster:
		_member = league.player
	var panes := columns(c)
	var team: VBoxContainer = panes[0]
	team.add_child(UIKit.section_header(I18n.t("Elenco   %d / %d") % [roster.size(),Gym.CAP],"Extrato",_ledger))
	ribbon(team,cash(league.balance),I18n.t("%s por semana") % cash(gym.weekly()))
	if locked:
		_note(team,I18n.t("A equipe está em camp. Conclua a luta marcada para mudar o elenco ou as rotinas."),GOLD)
	elif duty:
		_note(team,I18n.t("%s precisa disputar o cinturão na próxima noite.") % league.w.fighter(duty).short_name(),GOLD)
	for id: int in roster:
		var card: Dictionary = gym.cards[id]
		var f := league.w.fighter(id)
		var weeks := maxi(0,f.rest_until - league.w.week)
		var state := I18n.t("Repouso por %d sem.") % weeks if weeks else I18n.t(Gym.PROGRAMS[card.program])
		ribbon(team, League.DIVISIONS[league.div_of(id)][1],state,RED if weeks else GOLD)
		_row(team,f,_inspect.bind(id),_member == id)
	if not locked and roster.size() < Gym.CAP:
		team.add_child(UIKit.button("Recrutar","GhostButton",_recruit,"search"))
	if not locked:
		_note(team,I18n.t("Cada contratação soma %s por semana. Os custos saem da bolsa na noite da luta ou do caixa ao avançar o calendário.") % cash(Gym.BASE_FEE))
		var advance := UIKit.button(I18n.t("Avançar 4 semanas   /   %s") % cash(gym.wait_cost()),"GhostButton",_wait_request)
		advance.disabled = duty != 0 or league.balance < gym.wait_cost()
		team.add_child(advance)
		if league.balance < gym.wait_cost():
			_note(team,I18n.t("Marque uma luta para repor o caixa."),RED)
	_member_details(panes[1],_member,locked,duty)


func _inspect(id: int) -> void:
	_member = id
	if tab != "gym":
		_navigate("gym")
	else:
		refresh()
	if not wide():
		await get_tree().process_frame
		if is_inside_tree() and tab == "gym":
			scroll().scroll_vertical = int(_member_top.position.y)


func _member_details(c: VBoxContainer, id: int, locked: bool, duty: int) -> void:
	var f := league.w.fighter(id)
	var card: Dictionary = league.gym.cards[id]
	_member_top = UIKit.section_header(f.short_name(),"Ficha",_bio.bind(f))
	c.add_child(_member_top)
	var caption := I18n.t("1 luta na equipe") if card.bouts == 1 else I18n.t("%d lutas na equipe") % card.bouts
	ribbon(c,caption,cash(card.income))
	ribbon(c,I18n.t("Carga acumulada"),"%d / 7" % card.fatigue)
	c.add_child(UIKit.bar(card.fatigue,7,RED,7))
	if not card.last.is_empty():
		_note(c,card.last,BLUE)
	if locked:
		ribbon(c,I18n.t("Rotina"),I18n.t(Gym.PROGRAMS[card.program]))
		return
	if duty in [0,id]:
		var label := "Ver propostas" if id == league.player else "Assumir o canto"
		c.add_child(UIKit.button(label,"PrimaryButton",_corner.bind(id)))
	c.add_child(UIKit.section_header("Entre lutas"))
	_note(c,I18n.t("Esta rotina vale enquanto outro atleta luta ou o calendário avança. A cada 16 semanas sem lutar, o atleta perde dois pontos de popularidade."))
	var routines := []
	for key: String in Gym.PROGRAMS:
		routines.append([key,Gym.PROGRAMS[key]])
	c.add_child(UIKit.option_grid(routines,card.program,func(key: String): _assign(id,key,card.drill)))
	match card.program:
		"rest":
			_note(c,I18n.t("Reduz um ponto de carga a cada duas semanas, inclusive durante o repouso médico."))
		"tour":
			_note(c,I18n.t("O técnico aceita uma luta se houver 6 semanas livres ou 10 para o título. A academia recebe 15% por vitória e 10% nos demais resultados. A carga reduz gás e velocidade."))
		"work","spar":
			var hard: bool = card.program == "spar"
			if hard:
				_note(c,I18n.t("Ganho acelerado e mais carga. Em 8 semanas livres, há %d%% de risco de lesão e quatro semanas de afastamento.") % Gym.injury_chance(card.fatigue,8),GOLD)
			else:
				_note(c,I18n.t("Treino moderado após a liberação médica. Reduz um ponto de carga a cada seis semanas."))
			var drills := []
			for key: String in League.GYMS:
				drills.append([key,League.GYMS[key]])
			c.add_child(UIKit.segment(drills,card.drill,func(key: String): _assign(id,card.program,key)))
			for key: String in League.CAMP[card.drill]:
				ribbon(c,Fighter.ATTR_NAMES[key],"%.2f" % f.a(key))
				c.add_child(UIKit.bar(f.a(key),100,GOLD,5))
	if id != league.player and not league.gym.obliged(league,id):
		c.add_child(UIKit.button("Dispensar","GhostButton",_release_request.bind(id)))


func _assign(id: int, program: String, drill: String) -> void:
	if league.gym.assign(league,id,program,drill):
		_save()
		refresh()


func _corner(id: int) -> void:
	if id != league.player:
		if not league.gym.switch_to(league,id):
			return
		opp = 0
		_preparing = 0
		_save()
	_navigate("camp")


func _wait_request() -> void:
	var panel := UIKit.vbox(11)
	var gym := league.gym
	var end := league.w.week + Gym.WAIT
	panel.add_child(UIKit.section_header(I18n.t("Calendário da academia")))
	ribbon(panel,GameWorld.week_short(league.w.week),"→   " + GameWorld.week_short(end))
	_note(panel,I18n.t("O circuito terá uma noite sem a sua academia. A equipe vai treinar ou descansar."))
	for id: int in gym.team():
		var f := league.w.fighter(id)
		var card: Dictionary = gym.cards[id]
		var weeks := clampi(end - f.rest_until,0,Gym.WAIT)
		var plan := I18n.t(Gym.PROGRAMS[card.program])
		var detail := ""
		if card.program in ["rest","tour"] or not weeks:
			var debt := maxi(0,int(card.fatigue) - (2 if card.program == "rest" else 1))
			plan = I18n.t("Recuperação")
			detail = I18n.t("Carga %d → %d") % [card.fatigue,debt]
		elif card.program == "spar":
			detail = I18n.t("%d%% de risco de lesão") % Gym.injury_chance(card.fatigue,weeks)
		else:
			detail = I18n.t("%d sem. de treino") % weeks
		var row := UIKit.hbox(12)
		row.add_child(_face(league.w,f,66))
		var info := UIKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(_text(f.short_name(),"Section"))
		ribbon(info,plan,detail)
		row.add_child(info)
		panel.add_child(row)
		if card.idle + Gym.WAIT >= 16:
			_note(panel,I18n.t("Inatividade   ·   −2 de popularidade"),RED)
	ribbon(panel,I18n.t("Custo total"),cash(-gym.wait_cost()))
	ribbon(panel,I18n.t("Saldo previsto"),cash(league.balance-gym.wait_cost()))
	panel.add_child(UIKit.button("Avançar","PrimaryButton",func():
		UIManager.close_modal()
		if gym.advance(league):
			opp = 0
			_preparing = 0
			_save()
			refresh()))
	panel.add_child(UIKit.button("Cancelar","GhostButton",UIManager.close_modal))
	UIManager.show_modal(panel,true)


func _release_request(id: int) -> void:
	var f := league.w.fighter(id)
	var panel := UIKit.vbox(12)
	panel.add_child(UIKit.section_header(I18n.t("Dispensar atleta")))
	_hero(panel,f)
	_note(panel,I18n.t("%s volta ao circuito sem reembolso das luvas. Só poderá voltar à academia em %d semanas.") % [f.display_name(),Gym.RETURN_DELAY])
	ribbon(panel,I18n.t("Novo custo por semana"),cash(league.gym.weekly() - Gym.BASE_FEE))
	panel.add_child(UIKit.button("Dispensar","DangerButton",func():
		UIManager.close_modal()
		if league.gym.release(league,id):
			_member = league.player
			_save()
			_navigate("gym")))
	panel.add_child(UIKit.button("Cancelar","GhostButton",UIManager.close_modal))
	UIManager.show_modal(panel,true)


func _recruit() -> void:
	for d: int in league.divisions_by_weight():
		if not league.gym.member(league,d):
			group = d
			break
	_navigate("market")


func _market(c: VBoxContainer) -> void:
	c.add_child(UIKit.section_header("Recrutar","Elenco",_navigate.bind("gym")))
	ribbon(c,I18n.t("Caixa disponível"),cash(league.balance))
	_division(c)
	if league.gym.member(league,group):
		_note(c,I18n.t("A academia já representa este peso. Escolha outra categoria."),GOLD)
		return
	_note(c,I18n.t("Escolha uma ficha para ver as condições. As luvas variam com ranking, popularidade e sequência de vitórias."))
	var offers := []
	for id: int in league.ladder[group]:
		if id not in [league.crowns[group],league.reigns[group].challenger]:
			offers.append(id)
	offers.sort_custom(func(a: int,b: int): return Gym.price(league,a) < Gym.price(league,b))
	var parts := columns(c,1.0)
	for index in offers.size():
		var f := league.w.fighter(offers[index])
		_row(parts[int(index * 2 >= offers.size())],f,_bio.bind(f))


func _terms_of_hire(c: VBoxContainer, f: Fighter) -> void:
	if league.gym.holds(f.id):
		c.add_child(UIKit.button("Academia","GhostButton",func():
			UIManager.close_modal()
			_inspect(f.id)))
		return
	var reason := league.gym.block(league,f.id)
	var price := Gym.price(league,f.id)
	ribbon(c,I18n.t("Luvas"),cash(price))
	if not reason.is_empty():
		_note(c,reason,GOLD)
		return
	ribbon(c,I18n.t("Caixa após assinar"),cash(league.balance-price))
	ribbon(c,I18n.t("Novo custo por semana"),cash(league.gym.weekly() + Gym.BASE_FEE))
	var rest := f.rest_until - league.w.week
	if rest > 0:
		_note(c,I18n.t("Ainda precisa de %d semanas de repouso médico.") % rest,RED)
	c.add_child(UIKit.button(I18n.t("Contratar   /   %s") % cash(price),"PrimaryButton",func():
		UIManager.close_modal()
		if league.gym.sign(league,f.id):
			_save()
			_inspect(f.id)))


func _ledger() -> void:
	var panel := UIKit.vbox(12)
	ribbon(panel,"Caixa disponível",cash(league.balance))
	if league.pending.get("advance",0) > 0:
		ribbon(panel,"Serviço já pago","−" + cash(league.pending.advance))
	if league.journal.is_empty():
		_note(panel,"A primeira luta começa com US$ 3.000. A bolsa entra ao final do combate.")
	for row: Dictionary in league.journal:
		panel.add_child(UIKit.section_header(row.red.last + " × " + row.blue.last + "   /   " + GameWorld.fight_date_text(row.week)))
		ribbon(panel,"Bolsa + bônus",cash(row.gross + row.get("bonus",0)))
		ribbon(panel,"Equipe e camp","−" + cash(row.cost - int(row.get("advance",0)) - int(row.get("gym_cost",0))))
		if row.get("gym_cost",0) > 0:
			ribbon(panel,I18n.t("Academia"),cash(-row.gym_cost))
		if row.has("prep"):
			ribbon(panel,Camp.STAFF[row.prep.staff],"−" + cash(row.advance))
		ribbon(panel,"Líquido","+" + cash(row.net))
		_camp_archive(panel,row)
	_note(panel, "O extrato guarda até dez lutas. A entrada da equipe é paga ao assinar e já está incluída nos custos.")
	if not league.gym.ledger.is_empty():
		panel.add_child(UIKit.section_header("Movimentações da academia"))
		for entry: Dictionary in league.gym.ledger:
			ribbon(panel,entry.label + "   /   " + entry.name,cash(entry.amount),GOLD if entry.amount >= 0 else RED)
			ribbon(panel,GameWorld.week_short(entry.week),I18n.t("Saldo   ") + cash(entry.balance),MUTED)
	UIManager.show_modal(panel,true)


static func cash(value: int) -> String:
	var text := str(absi(value))
	var ix := text.length() - 3
	while ix > 0:
		text = text.insert(ix, ".")
		ix -= 3
	return ("−" if value < 0 else "") + "US$ " + text


static func _note(c: VBoxContainer, label: String, tint := MUTED) -> void:
	c.add_child(UIKit.colored(label,tint,"Small",true))


func editor_back() -> bool:
	if tab in ["market","gym"]:
		_navigate("gym" if tab == "market" else "camp")
		return true
	if tab == "plan":
		_navigate("camp")
		return true
	if _dirty:
		_exit_boxing()
		return true
	return false


func _training(section := "deal") -> void:
	if not league.pending.is_empty() or opp not in league.options():
		return
	if _preparing != opp or _prepared_cycle != league.cycle or _camp_owner != league.player or not prep.has("cut"):
		_preparing = opp
		_prepared_cycle = league.cycle
		_camp_owner = league.player
		var advice := _report(league.quote(league.player, opp))
		prep = {"drill":advice.drill, "finish":"timing", "staff":"gym", "plan":advice.plan, "policy":"coach"}
		prep.cut = "hold" if League.DIVISIONS[league.div_of(league.player)][2] == 0 else "balanced"
		_training_view = "blocks"
		_week = 0
		contract = "garantia"
		camp = "normal"
		focus = "manoplas"
	_section = section
	_navigate("plan")


func _report(row: Dictionary) -> Dictionary:
	var advice := Camp.scout(league.w.fighter(row.a),league.w.fighter(row.b),row.rounds)
	League.Record.prepare(advice,League.Record.measure(league,row.b))
	return advice


func _terms(field: String, value: String) -> void:
	if field == "camp" and value != camp:
		# A nova data muda a distribuição dos blocos. Uma troca de foco,
		# contrato ou técnico, por sua vez, mantém as sessões escolhidas.
		prep.erase("schedule")
		_week = 0
	if field == "finish" and prep.has("schedule"):
		prep.schedule[-1] = Weeks.FINAL[value]
	if field in ["camp","focus","contract"]:
		set(field,value)
	else:
		prep[field] = value
	refresh()


func _pick(c: VBoxContainer, key: String, choices: Dictionary, selected: String) -> void:
	var buttons := []
	for id: String in choices:
		buttons.append([id,choices[id]])
	c.add_child(UIKit.segment(buttons,selected,func(value: String): _terms(key,value)))


func _planner(c: VBoxContainer) -> void:
	var row := league.quote(league.player, opp, contract, camp)
	var red := league.w.fighter(row.a)
	var blue := league.w.fighter(row.b)
	var estimate := league.project(row,focus,prep)
	var advice := _report(row)
	var sections := [["scout","Rival"],["deal","Contrato"],["camp","Treino"],["strategy","Plano"]]
	var cols := columns(c,0.88)
	var brief: VBoxContainer = cols[0]
	var box: VBoxContainer = cols[1]
	var order := UIKit.hbox(12)
	order.add_child(_face(league.w,red,98 if wide() else 74))
	var names := UIKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(_text("%s   vs   %s" % [red.last,blue.last],"Section",Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER))
	names.add_child(_text("%s   /   %d R" % [row.venue,row.rounds],"Meta",GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	names.add_child(_text(GameWorld.fight_date_text(row.week),"Meta",MUTED,HORIZONTAL_ALIGNMENT_CENTER))
	order.add_child(names)
	order.add_child(_face(league.w,blue,98 if wide() else 74))
	brief.add_child(order)
	if row.stage == "eliminator":
		_note(brief,"O vencedor garante uma disputa pelo cinturão.",GOLD)
	elif league.reigns[row.div].challenger == league.player and not row.title:
		_note(brief,"Assinar esta luta abre mão da vaga no mundial.",RED)
	if wide():
		brief.add_child(UIKit.section_header("Plano da equipe"))
		ribbon(brief,League.CAMPS[camp],League.GYMS[focus] + "   /   " + Camp.DRILLS[prep.drill])
		ribbon(brief,Camp.FINISH[prep.finish],Camp.STAFF[prep.staff])
		ribbon(brief,"Primeiro round",League.PLANS[prep.plan])
		_scale_line(brief,estimate.weigh)
		brief.add_child(UIKit.section_header("Fluxo de caixa"))
		_budget(brief,row,estimate)
	box.add_child(UIKit.segment(sections,_section,func(key: String):
		_section = key
		refresh()
		scroll_to_top()))
	match _section:
		"scout": _scout(box, red, blue, advice)
		"deal": _deal(box,row,estimate)
		"camp": _sessions(box,row,estimate)
		"strategy": _strategy(box,advice)
	var bar := UIKit.hbox(8)
	var ok: bool = estimate.advance <= league.balance and estimate.net >= 0
	var net := "Líquido   " + cash(estimate.net)
	var over := float(estimate.weigh.excess) > 0
	var info := net if ok else I18n.t("Caixa insuficiente")
	if over:
		info = I18n.t("Excesso de %s") % _kg(estimate.weigh.excess)
	var total := _text(info,"Small",GOLD if ok and not over else RED)
	total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(total)
	var sign: Button
	if over:
		var weighing := _section == "camp" and _training_view == "weight"
		sign = UIKit.button(I18n.t("Rever duração") if weighing else I18n.t("Rever peso"),"PrimaryButton",
			_page.bind("deal") if weighing else _training_tab.bind("weight"))
	else:
		sign = UIKit.button(I18n.t("Revisar contrato"),"PrimaryButton",_review_contract)
	sign.disabled = not ok and not over
	bar.add_child(sign)
	footer().add_child(bar)


func _budget(c: VBoxContainer, row: Dictionary, estimate: Dictionary) -> void:
	ribbon(c,"Caixa antes do camp",cash(league.balance))
	ribbon(c,"Entrada hoje",cash(-estimate.advance))
	ribbon(c,"Bolsa fixa",cash(row.gross))
	var maintenance := int(row.get("gym_cost",0))
	ribbon(c,"Equipe e camp","−" + cash(row.cost-maintenance))
	if maintenance:
		ribbon(c,I18n.t("Manutenção da academia"),"−" + cash(maintenance))
	ribbon(c,"Líquido garantido",cash(estimate.net))
	if row.win_bonus:
		ribbon(c,"Com vitória",cash(estimate.net + row.win_bonus))
	if estimate.advance > league.balance:
		_note(c,"A entrada supera seu caixa. Escolha a equipe local ou um serviço mais barato.",RED)
	elif estimate.net < 0:
		_note(c,I18n.t("Os custos ultrapassam a bolsa garantida. Reveja a equipe ou o contrato."),RED)


func _scout(c: VBoxContainer, red: Fighter, blue: Fighter, intel: Dictionary) -> void:
	ribbon(c,style(blue),"%s   /   %d%% das vitórias por KO" % [blue.stance_name(),intel.power])
	_note(c,intel.threat,BLUE)
	_film_study(c,blue.id)
	ribbon(c, red.last, blue.last)
	for k: String in ["reach","maos","potencia","movimentacao","defesa","cardio","queixo","qi"]:
		var a := red.reach_cm if k == "reach" else roundi(red.a(k))
		var b := blue.reach_cm if k == "reach" else roundi(blue.a(k))
		var title := "Alcance (cm)" if k == "reach" else String(Fighter.ATTR_NAMES[k]).trim_suffix(" em pé")
		var line := UIKit.hbox(12)
		line.add_child(_text(str(a),"Meta",RED if a >= b else MUTED))
		line.add_child(UIKit.colored(title,Color.WHITE,"Meta"))
		line.add_child(_text(str(b),"Meta",BLUE if b >= a else MUTED,HORIZONTAL_ALIGNMENT_RIGHT))
		c.add_child(line)
		var scale := maxf(a,b) if k == "reach" else 100.0
		var bars := UIKit.hbox(8)
		for side in 2:
			var meter := UIKit.bar(a if side == 0 else b, scale,RED if side == 0 else BLUE,5)
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if side == 0:
				meter.fill_mode = ProgressBar.FILL_END_TO_BEGIN
			bars.add_child(meter)
		c.add_child(bars)
	_note(c,intel.reason,GOLD)
	c.add_child(UIKit.button("Ensaiar   /   " + League.PLANS[intel.plan],"GhostButton",_adopt.bind(intel)))
	var recent := league.recent(group,blue.id,3)
	if not recent.is_empty():
		c.add_child(UIKit.section_header("Últimas lutas do rival"))
		for item: Dictionary in recent:
			_history_row(c,item,blue.id)


func _deal(c: VBoxContainer, row: Dictionary, estimate: Dictionary) -> void:
	ribbon(c,"Bolsa",cash(row.gross))
	_pick(c,"contract",{"garantia":"Fixa","vitoria":"Bônus","tv":"TV"},contract)
	match contract:
		"tv": _note(c,"Mais 3 de popularidade e duas semanas de divulgação. O treino rende 20% menos.")
		"vitoria": _note(c,"A garantia é menor. A vitória acrescenta " + cash(row.win_bonus) + ".")
		_: _note(c,"Receba a bolsa inteira mesmo em caso de derrota ou empate.")
	ribbon(c,"Duração","%d semanas de repouso médico" % row.rest if row.rest > 0 else "Liberação imediata")
	_pick(c,"camp",League.CAMPS,camp)
	if prep.has("schedule"):
		_note(c,I18n.t("Mudar a duração refaz a agenda semanal da equipe."),GOLD)
	if not wide():
		_scale_line(c,estimate.weigh)
	ribbon(c,"Evolução","%d%% do treino normal" % roundi(100*League.camp_gain(camp,contract)))
	ribbon(c,"Serviço do camp","Entrada   " + cash(estimate.advance))
	_pick(c,"staff",Camp.STAFF,prep.staff)
	var notes := {"gym":"Sem adiantamento. Os custos comuns saem da bolsa.", "coach":"Técnico particular aumenta em 27% os ganhos permanentes deste camp.", "physio":"Elimina até 3 de carga anterior, dá +1 de cardio e velocidade e reduz em 1 a carga seguinte."}
	_note(c,notes[prep.staff])
	if not wide():
		_budget(c,row,estimate)
	c.add_child(UIKit.button("Organizar sessões","GhostButton",_page.bind("camp"),"forward"))


func _training_tab(key: String) -> void:
	_training_view = key
	_page("camp")


static func _kg(value: float) -> String:
	return ("%.2f kg" % value).replace(".",",")


static func _scale_line(c: VBoxContainer, weigh: Dictionary) -> void:
	var target := I18n.t("Sem teto") if weigh.limit == 0 else _kg(weigh.limit)
	ribbon(c,I18n.t("Balança   /   Limite"),_kg(weigh.scale) + "   /   " + target,RED if weigh.excess > 0 else GOLD)


func _sessions(c: VBoxContainer, row: Dictionary, estimate: Dictionary) -> void:
	c.add_child(UIKit.tabs([["blocks","Blocos"],["weeks","Semanas"],["weight","Pesagem"]],_training_view,_training_tab))
	match _training_view:
		"weeks":
			_calendar(c,row,estimate)
		"weight":
			_weigh_in(c,estimate)
			return
		_:
			_blocks(c,estimate)
	_gains(c,estimate)
	var next := "weeks" if _training_view == "blocks" else "weight"
	var label := I18n.t("Editar semanas") if next == "weeks" else I18n.t("Conferir a pesagem")
	c.add_child(UIKit.button(label,"GhostButton",_training_tab.bind(next),"forward"))


func _blocks(c: VBoxContainer, estimate: Dictionary) -> void:
	var sessions: Array = estimate.training.sessions
	var counts := {"base":0,"tech":0,"spar":0,"rest":0}
	for item: Dictionary in sessions:
		counts[item.key] += 1
	ribbon(c,I18n.t("Base"),Fmt.plural(counts.base,"semana","semanas"))
	_pick(c,"focus",League.GYMS,focus)
	if focus == "sparring":
		_note(c,I18n.t("Na base, o sparring é leve. As sessões intensas ficam na agenda semanal."))
	ribbon(c,I18n.t("Trabalho técnico"),Fmt.plural(counts.tech,"semana","semanas"))
	_pick(c,"drill",Camp.DRILLS,prep.drill)
	ribbon(c,I18n.t("Última semana"),I18n.t("Semana %d") % sessions.size())
	_pick(c,"finish",Camp.FINISH,prep.finish)
	var notes := {"hard":"O sparring reforça defesa e velocidade, mas custa 4 de gás e velocidade e soma 2 de carga futura.",
		"rest":"A descarga recupera o atleta e dá 3 de gás e velocidade na luta.",
		"timing":"A precisão reforça as mãos e o QI de luta em 2 pontos neste combate."}
	_note(c,I18n.t(notes[prep.finish]))
	if counts.base == 0 or counts.tech == 0:
		_note(c,I18n.t("Um bloco sem semanas não desenvolve seus atributos."),GOLD)
	ribbon(c,I18n.t("Sparring   /   Descarga"),"%d   /   %d" % [counts.spar,counts.rest])


func _gains(c: VBoxContainer, estimate: Dictionary) -> void:
	var gains := PackedStringArray()
	for key: String in estimate.gains:
		gains.append("%s +%.2f" % [String(Fighter.ATTR_NAMES[key]).trim_suffix(" em pé"),estimate.gains[key]])
	ribbon(c,I18n.t("Ganhos permanentes"),League.CAMPS[camp])
	_note(c,"   /   ".join(gains).replace(".",",") if not gains.is_empty() else I18n.t("Sem ganho técnico neste camp."),Color.WHITE)
	ribbon(c,I18n.t("Só nesta luta"),I18n.t("Carga anterior   %d / 7") % estimate.fatigue)
	var temp := PackedStringArray()
	for key: String in estimate.boost:
		temp.append("%s %+d" % [String(Fighter.ATTR_NAMES[key]).trim_suffix(" em pé"),estimate.boost[key]])
	_note(c,"   /   ".join(temp) + I18n.t("   ·   Limite 99."),GOLD)


func _select_week(index: int) -> void:
	_week = index
	refresh()


func _session(key: String, weeks: int) -> void:
	if not prep.has("schedule"):
		prep.schedule = Weeks.suggested(weeks,prep.finish)
	prep.schedule[_week] = key
	if _week == weeks-1:
		prep.finish = Weeks.FINAL.find_key(key)
	refresh()


func _auto_schedule() -> void:
	prep.erase("schedule")
	refresh()


func _calendar(c: VBoxContainer, row: Dictionary, estimate: Dictionary) -> void:
	var items: Array = estimate.training.sessions
	_week = clampi(_week,0,items.size()-1)
	var current: Dictionary = items[_week]
	var label := I18n.t("Agenda manual") if prep.has("schedule") else I18n.t("Agenda da equipe")
	c.add_child(UIKit.section_header(label,I18n.t("Restaurar") if prep.has("schedule") else "",_auto_schedule))
	var grid := GridContainer.new()
	grid.columns = 6 if items.size() == 12 else (4 if items.size() == 8 else 5)
	grid.add_theme_constant_override(&"h_separation",6)
	grid.add_theme_constant_override(&"v_separation",6)
	var tags := {"base":"Base","tech":"Téc.","spar":"Spar","rest":"Desc."}
	for i in items.size():
		var item: Dictionary = items[i]
		var button := UIKit.button("%02d\n%s" % [i+1,I18n.t(tags[item.key])],"InkButton" if i == _week else "GhostButton",_select_week.bind(i))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 70
		button.clip_text = true
		button.add_theme_font_override(&"font",Fonts.condensed(700))
		button.add_theme_font_size_override(&"font_size",21)
		if i == _week:
			# O tema do PC escurece InkButton. Use a mesma seleção clara
			# do seletor de sessão, inclusive ao passar o mouse.
			var selected := StyleBoxFlat.new()
			selected.bg_color = Color("#F6F7F8")
			selected.border_width_bottom = 4
			selected.border_color = UIColors.L_RED
			for state in [&"normal",&"hover",&"pressed"]:
				button.add_theme_stylebox_override(state,selected)
			for tint in [&"font_color",&"font_hover_color",&"font_pressed_color",&"font_focus_color"]:
				button.add_theme_color_override(tint,Color("#17191F"))
		button.accessibility_name = I18n.t("Semana %d") % (i+1) + "   " + I18n.t(Weeks.SESSIONS[item.key])
		grid.add_child(button)
	c.add_child(grid)
	ribbon(c,I18n.t("Semana %d") % (_week+1),GameWorld.week_short(row.week - items.size() + _week))
	var choices := []
	for key: String in Weeks.SESSIONS:
		if key != "base" or _week < items.size()-1:
			choices.append([key,Weeks.SESSIONS[key]])
	c.add_child(UIKit.segment(choices,current.key,_session.bind(items.size())))
	_note(c,I18n.t(Weeks.SESSION_INFO[current.key]))
	ribbon(c,I18n.t("Carga ao fim da semana"),"%d / 100   •   %s" % [current.load,_kg(current.kg)])
	c.add_child(UIKit.bar(current.load,100,RED if current.load >= 65 else BLUE,8))
	_scale_line(c,estimate.weigh)
	if estimate.training.strain > 0:
		_note(c,I18n.t("Sobrecarga no fim do camp. Gás e velocidade caem %d pontos. Tente uma descarga.") % estimate.training.strain,RED)
	elif estimate.training.peak >= 75:
		_note(c,I18n.t("O pico de esforço afeta o próximo camp. Intercale as sessões de sparring."),RED)


func _weigh_in(c: VBoxContainer, estimate: Dictionary) -> void:
	var weigh: Dictionary = estimate.weigh
	var heavy: bool = weigh.limit == 0
	ribbon(c,I18n.t("Porte no ringue") if heavy else I18n.t("Ajuste de peso"),_kg(weigh.start))
	_pick(c,"cut",Weeks.HEAVY if heavy else Weeks.CUTS,prep.cut)
	_note(c,I18n.t(Weeks.WEIGHT_INFO[prep.cut]))
	_scale_line(c,weigh)
	c.add_child(WeightGraph.new(estimate.training,weigh))
	if not heavy:
		ribbon(c,I18n.t("Corte final"),_kg(weigh.cut))
	ribbon(c,I18n.t("No ringue"),_kg(weigh.night))
	if weigh.excess > 0:
		_note(c,I18n.t("A previsão passa %s do limite. Aumente o camp ou ajuste o trabalho semanal antes de assinar.") % _kg(weigh.excess),RED)
		c.add_child(UIKit.button(I18n.t("Editar semanas"),"GhostButton",_training_tab.bind("weeks")))
		return
	if weigh.penalty > 0:
		_note(c,I18n.t("O corte custa %d de gás e velocidade nesta luta.") % weigh.penalty,RED)
	_gains(c,estimate)
	c.add_child(UIKit.button(I18n.t("Preparar o canto"),"GhostButton",_page.bind("strategy"),"forward"))


func _camp_archive(c: VBoxContainer, row: Dictionary) -> void:
	if not row.has("training"):
		return
	c.add_child(UIKit.button(I18n.t("Ver o camp") + "   /   " + _kg(row.weigh.scale),"GhostButton",func():
		var panel := UIKit.vbox(12)
		panel.add_child(UIKit.section_header(I18n.t("Treino e pesagem")))
		ribbon(panel,row.red.last + "   ×   " + row.blue.last,GameWorld.fight_date_text(row.week))
		ribbon(panel,League.GYMS[row.focus],Camp.DRILLS[row.prep.drill])
		_scale_line(panel,row.weigh)
		panel.add_child(WeightGraph.new(row.training,row.weigh))
		if row.weigh.limit > 0:
			ribbon(panel,I18n.t("Corte final"),_kg(row.weigh.cut))
		ribbon(panel,I18n.t("No ringue"),_kg(row.weigh.night))
		ribbon(panel,I18n.t("Pico de carga"),"%d / 100" % row.training.peak)
		ribbon(panel,I18n.t("Semana   /   Sessão"),I18n.t("Peso   /   Carga"))
		var entries: Array = row.training.sessions
		for i in entries.size():
			var item: Dictionary = entries[i]
			ribbon(panel,"%02d   /   %s" % [i+1,I18n.t(Weeks.SESSIONS[item.key])],"%s   /   %d" % [_kg(item.kg),item.load])
		panel.add_child(UIKit.button(I18n.t("Fechar"),"GhostButton",UIManager.close_modal))
		UIManager.show_modal(panel,true)))


func _page(key: String) -> void:
	_section = key
	refresh()
	scroll_to_top()


func _adopt(intel: Dictionary) -> void:
	prep.drill = intel.drill
	prep.plan = intel.plan
	_page("strategy")


func _strategy(c: VBoxContainer, intel: Dictionary) -> void:
	ribbon(c,"Olheiro",League.PLANS[intel.plan])
	_note(c,intel.reason,GOLD)
	_note(c,intel.threat)
	c.add_child(UIKit.button("Adotar   /   " + Camp.DRILLS[intel.drill] + " + " + League.PLANS[intel.plan],"GhostButton",_adopt.bind(intel)))
	ribbon(c,"Primeiro round",League.PLANS[prep.plan])
	var list := []
	for key: String in League.PLANS:
		list.append([key,League.PLANS[key]])
	c.add_child(UIKit.option_grid(list,prep.plan,func(key: String): _terms("plan",key),3 if wide() else 2))
	_note(c,Camp.TACTICS[prep.plan][2],Color.WHITE)
	ribbon(c,"Ao simular",Camp.POLICIES[prep.policy])
	_pick(c,"policy",Camp.POLICIES,prep.policy)
	_note(c,Camp.POLICY_INFO[prep.policy])


func _review_contract() -> void:
	var row := league.quote(league.player,opp,contract,camp)
	var estimate := league.project(row,focus,prep)
	if estimate.weigh.excess > 0:
		_training_tab("weight")
		return
	var box := UIKit.vbox(13)
	box.add_child(UIKit.section_header("Revisar contrato"))
	ribbon(box,league.w.fighter(opp).last,stage_name(row))
	ribbon(box,GameWorld.fight_date_text(row.week),"%d rounds   /   %s" % [row.rounds,row.venue])
	ribbon(box,League.CAMPS[camp],League.CONTRACTS[contract])
	ribbon(box,League.GYMS[focus],Camp.DRILLS[prep.drill])
	ribbon(box,Camp.FINISH[prep.finish],Camp.STAFF[prep.staff])
	_scale_line(box,estimate.weigh)
	var trajectory: Dictionary = Weeks.HEAVY if estimate.weigh.limit == 0 else Weeks.CUTS
	ribbon(box,I18n.t(trajectory[prep.cut]),I18n.t("No ringue   %s") % _kg(estimate.weigh.night))
	if estimate.training.risk > 0:
		_note(box,I18n.t("O corte e a carga custam %d de gás e velocidade.") % (estimate.weigh.penalty + estimate.training.strain),RED)
	ribbon(box,"Primeiro round",League.PLANS[prep.plan])
	ribbon(box,"Ao simular",Camp.POLICIES[prep.policy])
	_budget(box,row,estimate)
	if league.reigns[row.div].challenger == league.player and not row.title:
		_note(box,"Assinar abre mão da vaga no mundial.",RED)
	_note(box,"Ao assinar, a equipe recebe a entrada e o treino é aplicado uma única vez. O restante é pago após a luta.")
	box.add_child(UIKit.button("Assinar contrato","PrimaryButton",func():
		UIManager.close_modal()
		_book()))
	box.add_child(UIKit.button("Continuar preparando","GhostButton",UIManager.close_modal))
	UIManager.show_modal(box,true)


func _book() -> void:
	if not league.book(opp,focus,contract,camp,prep):
		UIManager.toast("Reveja o caixa e as condições da luta.",RED)
		return
	_save()
	_navigate("camp")


## A coletiva da luta assinada: o rival fala, o repórter pergunta sobre a fala e o atleta responde.
func _conference(c: VBoxContainer, row: Dictionary) -> void:
	if row.is_empty():
		return
	var red := league.w.fighter(row.a)
	var blue := league.w.fighter(row.b)
	if row.has("press"):
		c.add_child(UIKit.section_header("Coletiva"))
		c.add_child(PressKit.line(league.w,blue,row.press.ol,BLUE))
		c.add_child(PressKit.ask(league.w,{"quem":row.press.by,"pergunta":row.press.ask}))
		c.add_child(PressKit.line(league.w,red,row.press.q,RED))
		_note(c,row.press.r,GOLD)
		return
	if not Talk.open(league):
		return
	var said := Talk.talk(league)
	if said.is_empty():
		return
	c.add_child(UIKit.section_header("Coletiva"))
	c.add_child(PressKit.line(league.w,blue,said.diz,BLUE))
	c.add_child(PressKit.ask(league.w,said))
	for option: Dictionary in said.opts:
		c.add_child(PressKit.option(option,func():
			Talk.pick(league,option.key)
			if _save():
				refresh()))


func _bio(f: Fighter) -> void:
	var box := UIKit.vbox(12)
	_hero(box,f)
	_fitting(box,f)
	_film_study(box,f.id)
	ribbon(box,DataDB.nation_name(f.nation), f.city)
	ribbon(box,"%d títulos" % f.titles_won,"%d defesas na carreira" % f.title_defenses)
	ribbon(box,"Popularidade","%d   /   100" % roundi(f.popularity))
	box.add_child(UIKit.bar(f.popularity,100,GOLD,6))
	var d := league.div_of(f.id)
	var list: Array = league.ladder[d]
	chosen = list.find(f.id)
	opponent = 1 if chosen == 0 else 0
	if league.player and league.pending.is_empty() and f.id in league.options():
		var offer := league.quote(league.player,f.id)
		box.add_child(UIKit.button("Negociar   •   " + stage_name(offer),"PrimaryButton",func():
			opp = f.id
			UIManager.close_modal()
			_navigate("camp")
			_training()))
	if league.player and (league.gym.holds(f.id) or league.div_of(league.player) != d):
		_terms_of_hire(box,f)
	var recent := league.recent(d,f.id,20)
	if not recent.is_empty():
		box.add_child(UIKit.section_header("Últimas lutas"))
		for item: Dictionary in recent:
			_history_row(box,item,f.id)
	box.add_child(UIKit.button("Luta de exibição", "InkButton",func():
		group = d
		UIManager.close_modal()
		_navigate("quick")))
	UIManager.show_modal(box,true)


func _film_study(c: VBoxContainer, id: int) -> void:
	var form := League.Record.measure(league,id)
	if form.is_empty():
		return
	ribbon(c,I18n.t("Estudo de vídeo"),I18n.t("Lutas analisadas   %d") % form.n)
	ribbon(c,I18n.t("Jabs / alvo no corpo"),"%d%%   /   %d%%" % [form.jab,form.low])
	ribbon(c,I18n.t("Precisão / permitida"),"%d%%   /   %d%%" % [form.acc,form.allowed])
	ribbon(c,I18n.t("Acertos em resposta"),"%d%%" % form.counter)
	ribbon(c,I18n.t("Quedas a favor / contra"),"%d   /   %d" % [form.kd,form.fell])


func _pound(c: VBoxContainer) -> void:
	c.add_child(UIKit.segment([["m","Masculino"],["f","Feminino"]],"f" if _women else "m",func(side: String):
		_women = side == "f"
		refresh()))
	var list := League.Record.leaders(league,_women)
	_note(c,I18n.t("Contam o cartel, o nível dos rivais, o reinado e a sequência. Depois de 32 semanas sem lutar, a pontuação começa a cair."))
	for i in mini(15,list.size()):
		var entry: Dictionary = list[i]
		var f := league.w.fighter(entry.id)
		var line := UIKit.hbox(10)
		line.add_child(UIKit.colored("%02d" % (i+1),GOLD if i<3 else MUTED,"Section"))
		line.add_child(_face(league.w,f,65))
		var details := UIKit.vbox(1)
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_child(_fighter_name(f,24))
		var name := String(League.DIVISIONS[entry.div][1])
		details.add_child(_text(name+"   •   "+f.record_text(),"Meta",GOLD if entry.title else MUTED))
		line.add_child(details)
		line.add_child(UIKit.colored(str(entry.score),Color.WHITE,"Section"))
		c.add_child(UIKit.tap_row(line,_bio.bind(f),"RowPanel"))


func _hall(c: VBoxContainer) -> void:
	var list := League.Record.hall(league)
	_note(c,I18n.t("Os reinados com mais defesas vêm primeiro. A duração desempata. O registro inclui os campeões atuais e os últimos 120 reinados encerrados."))
	for i in mini(25,list.size()):
		var item: Dictionary = list[i]
		var division := String(League.DIVISIONS[item.div][1])
		var active: bool = item.next.is_empty()
		ribbon(c,"%02d   %s" % [i+1,division],I18n.t("Em curso") if active else GameWorld.fight_date_text(item.end),GOLD if active else MUTED)
		c.add_child(_text(item.name,"Section"))
		ribbon(c,I18n.t("Defesas   %d") % item.defenses,I18n.t("%d semanas") % (item.end-item.start))
		if not active:
			_note(c,I18n.t("Cinturão conquistado por %s") % item.next,BLUE)
		c.add_child(HSeparator.new())


func _rankings(c: VBoxContainer) -> void:
	c.add_child(UIKit.segment([["peso","Categoria"],["geral","Peso por peso"],["hall","Reinados"]],_rank_page,func(page: String):
		_rank_page = page
		refresh()
		scroll_to_top()))
	if _rank_page == "geral":
		_pound(c)
		return
	if _rank_page == "hall":
		_hall(c)
		return
	_division(c)
	var cols := columns(c)
	_race(cols[0],group)
	if wide():
		_hero(cols[0],league.w.fighter(league.crowns[group]))
		for item: Dictionary in league.recent(group,0,3):
			_history_row(cols[0],item,0)
	c = cols[1]
	c.add_child(UIKit.section_header("Ranking mundial","Noites da divisão",_division_story.bind(group)))
	for id: int in league.ladder[group]:
		var f := league.w.fighter(id)
		_row(c,f,_bio.bind(f))
	footer().add_child(UIKit.button("Luta de exibição","InkButton",_navigate.bind("quick")))


func _exhibition(c: VBoxContainer) -> void:
	if league.player:
		ribbon(c, "Exibição", "Sem alterar o cartel")
	c.add_child(UIKit.segment([["luta","Luta"],["torneio","Torneio"]],_quick_page,func(page: String):
		_quick_page = page
		refresh()
		scroll_to_top()))
	if _quick_page == "torneio":
		_cup_page(c)
		return
	_division(c)
	var list: Array = league.ladder[group]
	var fa := league.w.fighter(list[chosen])
	var fb := league.w.fighter(list[opponent])
	c.add_child(UIKit.ink_card(func(box: VBoxContainer):
		faceoff(box,league.w,fa,fb,content_width()-40)))
	for i in 2:
		var h := UIKit.hbox(8)
		var f := fa if i == 0 else fb
		var n := _fighter_name(f)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(UIKit.button("Trocar","ChipButton",_swap.bind(i),"swap"))
		c.add_child(h)
	ribbon(c, "Rounds", "2 min" if fa.is_female() else "3 min")
	var lengths := [4,6,8,10] if fa.is_female() else [4,6,8,10,12]
	if not lengths.has(distance):
		distance = 10
	var labels := []
	for n in lengths:
		labels.append([str(n),str(n)])
	c.add_child(UIKit.segment(labels,str(distance),func(k: String): distance = int(k)))
	# Noite de título de mentira: ringue vestido, locutor anunciando o cinturão e a entrega no fim. Nada muda na carreira.
	c.add_child(UIKit.segment([["nao","Amistoso"],["sim","Valendo cinturão"]],"sim" if _stakes else "nao",func(k: String):
		_stakes = k == "sim"))
	footer().add_child(UIKit.button("Começar exibição","PrimaryButton",func():
		var row := league.quote(fa.id,fb.id)
		row.rounds = distance
		row.title = _stakes
		row.stage = "title" if _stakes else "ranked"
		row.belts = []
		row.unify = false
		row.seed = randi()
		row.red = fa.to_dict()
		row.blue = fb.to_dict()
		row.plans = []
		row.week = league.w.week
		_live(row,"friendly")))


# --- Torneio de exibição -------------------------------------------------------------------

const CUP_PATH := "user://boxe_torneio.json"
const CUP_STAGES := {8: ["Quartas de final","Semifinais","Final"], 4: ["Semifinais","Final"]}


## Chave: o primeiro contra o último, e os dois primeiros só se encontram na final.
static func cup_draw(ids: Array) -> Array:
	var order: Array = [0,7,3,4,1,6,2,5] if ids.size() == 8 else [0,3,1,2]
	var first := []
	for i in range(0, order.size(), 2):
		first.append({"a":int(ids[order[i]]),"b":int(ids[order[i+1]]),"w":0,"how":""})
	return [first]


func _cup_start() -> void:
	var ids: Array = (league.ladder[group] as Array).slice(0,_cup_size)
	cup = {"world":league.w.seed,"div":group,"size":_cup_size,"rounds":_cup_rounds,"stages":cup_draw(ids)}
	_cup_save()
	refresh()
	scroll_to_top()


## Próxima luta sem resultado: [fase, índice] ou [] quando o torneio acabou.
func _cup_next() -> Array:
	var stages: Array = cup.stages
	for si in stages.size():
		for mi in (stages[si] as Array).size():
			if int(stages[si][mi].w) == 0:
				return [si,mi]
	return []


func _cup_champion() -> int:
	var stages: Array = cup.get("stages",[])
	if stages.is_empty() or (stages[-1] as Array).size() != 1:
		return 0
	return int(stages[-1][0].w)


func _cup_row(si: int, mi: int) -> Dictionary:
	var m: Dictionary = cup.stages[si][mi]
	var fa := league.w.fighter(int(m.a))
	var fb := league.w.fighter(int(m.b))
	var final_bout := (cup.stages[si] as Array).size() == 1
	var row := league.quote(fa.id,fb.id)
	row.rounds = mini(int(cup.rounds) + (2 if final_bout else 0), int(League.DIVISIONS[int(cup.div)][3]))
	row.title = final_bout
	row.stage = "title" if final_bout else "ranked"
	row.belts = []
	row.unify = false
	row.cup = "final" if final_bout else "fase"
	row.seed = randi()
	row.red = fa.to_dict()
	row.blue = fb.to_dict()
	row.plans = []
	row.week = league.w.week
	return row


## Guarda o resultado e, fechada a fase, monta a seguinte com os vencedores lado a lado.
func _cup_result(si: int, mi: int, result: Dictionary) -> void:
	if cup.is_empty() or si >= (cup.stages as Array).size():
		return
	var m: Dictionary = cup.stages[si][mi]
	if int(m.w) != 0:
		return
	var side := int(result.get("winner",-1))
	if side < 0:
		# Empate não elimina ninguém no boxe; no torneio passa quem está acima no ranking.
		side = 0 if league.rank_of(int(m.a)) < league.rank_of(int(m.b)) else 1
		m.how = I18n.t("Empate   •   passa pelo ranking")
	else:
		m.how = "%s   R%d" % [String(result.method),int(result.round)]
	m.w = int(m.a) if side == 0 else int(m.b)
	var stage: Array = cup.stages[si]
	var closed := true
	for item: Dictionary in stage:
		closed = closed and int(item.w) != 0
	if closed and stage.size() > 1:
		var next := []
		for i in range(0,stage.size(),2):
			next.append({"a":int(stage[i].w),"b":int(stage[i+1].w),"w":0,"how":""})
		(cup.stages as Array).append(next)
	_cup_save()


func _cup_watch() -> void:
	var at := _cup_next()
	if at.is_empty():
		return
	UIManager.push("boxing_fight",{"league":league,"row":_cup_row(at[0],at[1]),"mode":"friendly","path":_write_path,
		"done":func(result: Dictionary): _cup_result(at[0],at[1],result)})


func _cup_sim(all := false) -> void:
	var at := _cup_next()
	while not at.is_empty():
		_cup_result(at[0],at[1],league.open_match(_cup_row(at[0],at[1])).run_all())
		at = _cup_next() if all else []
	refresh()


func _cup_drop() -> void:
	cup = {}
	if FileAccess.file_exists(CUP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CUP_PATH))
	refresh()
	scroll_to_top()


func _cup_save() -> void:
	var file := FileAccess.open(CUP_PATH,FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(cup))
		file.close()


## Só volta o torneio do mesmo circuito, com os mesmos atletas ainda na categoria.
func _cup_load() -> void:
	if not cup.is_empty() or not FileAccess.file_exists(CUP_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUP_PATH))
	if not data is Dictionary or int(data.get("world",-1)) != league.w.seed or not data.get("stages") is Array:
		return
	var d := int(data.get("div",-1))
	var size := int(data.get("size",0))
	if d < 0 or d >= league.ladder.size() or not CUP_STAGES.has(size) or (data.stages as Array).is_empty():
		return
	var stages := []
	var expect := size / 2
	for stage: Variant in data.stages:
		if not stage is Array or (stage as Array).size() != expect:
			return
		var clean := []
		for m: Variant in stage:
			if not m is Dictionary:
				return
			var item := {"a":int(m.get("a",0)),"b":int(m.get("b",0)),"w":int(m.get("w",0)),"how":String(m.get("how",""))}
			if not (league.ladder[d] as Array).has(item.a) or not (league.ladder[d] as Array).has(item.b) or not item.w in [0,item.a,item.b]:
				return
			clean.append(item)
		stages.append(clean)
		expect /= 2
	cup = {"world":league.w.seed,"div":d,"size":size,"rounds":clampi(int(data.get("rounds",6)),4,10),"stages":stages}


func _cup_page(c: VBoxContainer) -> void:
	_cup_load()
	if cup.is_empty():
		_division(c)
		ribbon(c,"Participantes","Os primeiros do ranking")
		c.add_child(UIKit.segment([["4","4 atletas"],["8","8 atletas"]],str(_cup_size),func(k: String):
			_cup_size = int(k)
			refresh()))
		ribbon(c,"Rounds por luta","A final tem 2 a mais")
		c.add_child(UIKit.segment([["4","4"],["6","6"],["8","8"]],str(_cup_rounds),func(k: String): _cup_rounds = int(k)))
		var draw := cup_draw((league.ladder[group] as Array).slice(0,_cup_size))
		c.add_child(UIKit.section_header(String(CUP_STAGES[_cup_size][0])))
		for m: Dictionary in draw[0]:
			_cup_line(c,m,false)
		_note(c,"Mata-mata numa noite só. Você assiste do canto vermelho ou simula cada luta. O cartel e o ranking da carreira não mudam.")
		footer().add_child(UIKit.button("Começar torneio","PrimaryButton",_cup_start))
		return
	var d := int(cup.div)
	var names: Array = CUP_STAGES[int(cup.size)]
	var at := _cup_next()
	var champion := _cup_champion()
	ribbon(c,I18n.t("Torneio") + "   •   " + div_name(d),I18n.t("Encerrado") if at.is_empty() else I18n.t(String(names[at[0]])),GOLD)
	if champion:
		var f := league.w.fighter(champion)
		c.add_child(UIKit.ink_card(func(box: VBoxContainer):
			var line := UIKit.hbox(14)
			var face := _face(league.w,f,112)
			_wear(face, f.id)
			line.add_child(face)
			var info := UIKit.vbox(2)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_child(_text("CAMPEÃ DO TORNEIO" if f.is_female() else "CAMPEÃO DO TORNEIO","Meta",GOLD))
			info.add_child(_fighter_name(f))
			info.add_child(_text(String(cup.stages[-1][0].how),"Small",MUTED))
			line.add_child(info)
			box.add_child(line)))
	for si in (cup.stages as Array).size():
		c.add_child(UIKit.section_header(String(names[si])))
		for mi in (cup.stages[si] as Array).size():
			_cup_line(c,cup.stages[si][mi],not at.is_empty() and at[0] == si and at[1] == mi)
	for si in range((cup.stages as Array).size(),names.size()):
		c.add_child(UIKit.section_header(String(names[si])))
		_note(c,"Aguardando os vencedores.")
	if at.is_empty():
		footer().add_child(UIKit.button("Novo torneio","PrimaryButton",_cup_drop))
		return
	var actions := UIKit.hbox(8)
	actions.add_child(UIKit.button("Simular","GhostButton",_cup_sim.bind(false)))
	var watch := UIKit.button("Assistir à próxima","PrimaryButton",_cup_watch)
	watch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	watch.clip_text = true
	actions.add_child(watch)
	footer().add_child(actions)
	var more := UIKit.hbox(8)
	for item: Array in [["Simular até o fim",_cup_sim.bind(true)],["Encerrar torneio",_cup_drop]]:
		var b := UIKit.button(String(item[0]),"GhostButton",item[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		more.add_child(b)
	c.add_child(more)


## Uma luta da chave: os dois nomes, o resultado quando há, e a marca de quem passou.
func _cup_line(c: VBoxContainer, m: Dictionary, next: bool) -> void:
	var line := UIKit.hbox(10)
	for side in 2:
		var f := league.w.fighter(int(m.a if side == 0 else m.b))
		var won := int(m.w) == f.id
		var cell := UIKit.hbox(8)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(_face(league.w,f,48))
		var name := _text(f.last,"Section",GOLD if won else (MUTED if int(m.w) != 0 else Color.WHITE))
		name.clip_text = true
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(name)
		line.add_child(cell)
		if side == 0:
			line.add_child(UIKit.colored("vs",MUTED,"Meta"))
	var box := UIKit.vbox(2)
	box.add_child(line)
	if String(m.how) != "":
		box.add_child(_text(String(m.how),"Meta",MUTED))
	elif next:
		box.add_child(_text("PRÓXIMA LUTA","Meta",GOLD))
	var panel := PanelContainer.new()
	panel.theme_type_variation = "CardHighlight" if next else "RowPanel"
	panel.add_child(box)
	c.add_child(panel)


func _swap(side: int) -> void:
	var box := UIKit.vbox(6)
	box.add_child(UIKit.section_header("Canto vermelho" if side == 0 else "Canto azul"))
	for id in league.ladder[group]:
		var ix: int = league.ladder[group].find(id)
		if ix == (opponent if side == 0 else chosen):
			continue
		_row(box,league.w.fighter(id),func():
			if side == 0:
				chosen = ix
			else:
				opponent = ix
			UIManager.close_modal()
			refresh())
	UIManager.show_modal(box,true)


func _tv(c: VBoxContainer) -> void:
	if league.journal.is_empty() and league.archive.is_empty():
		c.add_child(UIKit.label("Suas lutas e as do circuito ficam aqui após a primeira noite.", "Body", true))
	else:
		var cols := columns(c)
		for block in [league.journal,league.archive]:
			c = cols[0] if block == league.journal else cols[1]
			ribbon(c,"No seu canto" if block == league.journal else "Última noite mundial","Ver reprise")
			for row: Dictionary in block:
				var info := UIKit.vbox(3)
				var winner := int(row.result.winner)
				ribbon(info, League.DIVISIONS[row.div][1], GameWorld.fight_date_text(row.week), GOLD if row.title or not (row.get("belts",[]) as Array).is_empty() else MUTED)
				if row.has("commission"):
					ribbon(info,I18n.t("Comissão da academia"),cash(row.commission),BLUE)
				if row.title or row.get("stage","") == "eliminator" or not (row.get("belts",[]) as Array).is_empty():
					info.add_child(_text(stage_name(row).to_upper(),"Meta",GOLD))
				info.add_child(_text("%s  vs  %s" % [row.red.last,row.blue.last],"Section"))
				var label := "Empate" if winner < 0 else "%s   •   %s   R%d" % [row.red.last if winner == 0 else row.blue.last,row.result.method,row.result.round]
				info.add_child(_text(label, "Small", MUTED))
				var h := UIKit.hbox(12)
				h.add_child(UIKit.icon_rect("play",32,RED))
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				h.add_child(info)
				c.add_child(UIKit.tap_row(h,_live.bind(row,"replay")))
	footer().add_child(UIKit.button("Exibição","InkButton",_navigate.bind("quick")))


func _live(row: Dictionary, mode: String) -> void:
	UIManager.push("boxing_fight",{"league":league,"row":row,"mode":mode,"path":_write_path})



func _options(c: VBoxContainer) -> void:
	c.add_child(UIKit.section_header("Boxe profissional"))
	_format(c)
	c.add_child(UIKit.label("Um espaço de carreira separado do MMA. A luta marcada e as instruções de cada round ficam salvas.", "Small",true))
	if league.player:
		c.add_child(UIKit.menu_row("archive","Exportar boxe","Salvar uma cópia .cpb",_file.bind(false)))
	c.add_child(UIKit.menu_row("archive","Importar boxe","Carregar arquivo .cpb",_file.bind(true)))
	c.add_child(UIKit.menu_row("swap","Novo circuito","Sortear outro elenco",func():
		if league.player:
			UIManager.confirm("Novo circuito","A carreira atual será substituída quando você assumir outro atleta. Exporte uma cópia para conservá-la.","Continuar",_reset_boxing)
		else:
			_reset_boxing()))
	c.add_child(UIKit.menu_row("glove","Exibição","Escolher os dois cantos",_navigate.bind("quick")))
	footer().add_child(UIKit.button("Menu inicial","GhostButton",_exit_boxing))


func _reset_boxing() -> void:
	league.generate(randi())
	_member = 0
	group = 2
	_preparing = 0
	opp = 0
	pick = 10
	_navigate("choose")


func _file(reading: bool) -> void:
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join("NoiteDeLuta")
	var file := "cagepulse-boxe.cpb"
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var mode := DisplayServer.FILE_DIALOG_MODE_OPEN_FILE if reading else DisplayServer.FILE_DIALOG_MODE_SAVE_FILE
		DisplayServer.file_dialog_show("Importar boxe" if reading else "Exportar boxe",folder,"" if reading else file,false,mode,PackedStringArray(),func(ok:bool, paths:PackedStringArray,_filter:int):
			if ok and not paths.is_empty() and is_inside_tree():
				_copy(reading,paths[0]))
	else:
		DirAccess.make_dir_recursive_absolute(folder)
		_copy(reading,folder.path_join(file))


func _copy(reading: bool, path: String) -> void:
	if not reading:
		UIManager.info("Boxe","Cópia salva em " + path if league.export_copy(path) else "Não foi possível exportar o arquivo.")
		return
	var imported := League.new()
	if not imported.restore(path,false):
		UIManager.info("Boxe","Escolha um arquivo .cpb válido.")
		return
	UIManager.confirm("Importar boxe","Substituir a carreira de boxe por %s?" % imported.w.fighter(imported.player).display_name(),"Importar",func():
		league = imported
		_member = 0
		_preparing = 0
		opp = 0
		_save()
		_navigate("camp"))
