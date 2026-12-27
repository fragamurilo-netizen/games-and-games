extends Control

const Season := preload("res://scripts/reality/sim/season.gd")
const Player := preload("res://scripts/reality/ui/player_ui.gd")
const Kit := preload("res://scripts/reality/ui/kit.gd")
var s := Season.new()
var player := Player.new()
var g: Node = self
var audio: Node = self
var hold := false
var speed := 1
var panels := {"open_id": ""}
var cer := {"visible": false}
var errors := 0
var checks := 0


func play(_effect: String) -> void:
	pass


func check(ok: bool, note: String) -> void:
	checks += 1
	if ok: return
	errors += 1
	print("FALHA ", note)


func find_button(title: String) -> Button:
	for button: Button in player._menu.find_children("*", "Button", true, false):
		if button.text == title: return button
	return null


func press(title: String) -> void:
	var button := find_button(title)
	check(button != null and not button.disabled, "botão " + title)
	if button and not button.disabled: button.pressed.emit()


func _ready() -> void:
	s.create({"modo": "participante", "participantes": 12, "dias": 40}, 716, [], 0)
	s.now = 735.0
	s._weather_day(0)
	s._wx.forca = 0.0
	var p: RefCounted = s.cast[0]
	s._update(p)
	theme = Kit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(player)
	player.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	player.setup(self)
	player._activities()
	press("Piscina e treino")
	await get_tree().process_frame
	await get_tree().process_frame
	check(hold and player._menu.size.y < 1000.0, "pausa e altura")
	print("Painel ", player._menu.size, " em ", get_viewport_rect().size)
	var dry := find_button("Usar a toalha")
	check(dry != null and dry.disabled, "toalha desabilitada antes da água")
	press("Entrar na piscina")
	press("Boiar e relaxar")
	check(not hold and p.act.get("boiar", false) and p.outfit == "banho", "atividade e traje")
	if p.act.is_empty():
		get_tree().quit(1)
		return
	s.now = p.act.ate
	var edge: Vector3 = s.space.slots[p.slot].approach
	s._decide(p)
	check(p.slot == -1 and p.loc.is_equal_approx(edge) and not p.trip.is_empty(), "sai da água pela borda")
	s.now = p.next
	s._decide(p)
	check(p.trip.is_empty(), "devolve o controle no deque")
	player._pool(s.space.by_tag.piscina_borda[0].i)
	check(find_button("Correr na esteira") == null, "escolhas locais apenas")
	press("Usar a toalha")
	check(p.act.get("id") == "toalha", "toalha disponível depois de boiar")
	s.now = p.act.ate
	s._update(p)
	s._end_act(p)
	s.space.leave(p)
	p.busy = true
	player._pool()
	check(not player.busy(), "cerimônia bloqueia menu")
	print(checks, " verificações, ", errors, " falhas")
	get_tree().quit(1 if errors else 0)
