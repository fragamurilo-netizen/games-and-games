extends BaseScreen
## Identidade da casa (1.50): refazer o logo da academia (moldura, símbolo e cores). A primeira
## mudança é de graça; depois a agência cobra (LOGO_COST).

const LogoStudio := preload("res://scripts/ui/components/logo_studio.gd")
const LOGO_COST := 5000.0

var _style := 0
var _icon := 0
var _art := {}
var _c1 := Color.WHITE
var _c2 := Color.BLACK


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Logo da casa"
	var t := world().user_team()
	_style = GymLogo.styles_for(t).find(GymLogo.style_of(t))
	_icon = t.logo_icon
	_art = p.get("art", t.logo_art)
	_c1 = t.color1
	_c2 = t.color2


func _draft() -> Team:
	var src := world().user_team()
	var t := Team.new()
	t.name = src.name
	t.short = src.short
	t.city = src.city
	t.color1 = _c1
	t.color2 = _c2
	t.logo_style = _style
	t.logo_icon = _icon
	t.logo_art = _art
	t.kind = src.kind
	return t


static func free_change(t: Team) -> bool:
	return not t.facilities.has("_logo")


func refresh() -> void:
	var w := world()
	var t := w.user_team()
	var c := reset()
	var studio := LogoStudio.new()
	studio.configure(_draft(), func(chosen: Team):
		_style = chosen.logo_style
		_icon = chosen.logo_icon
		_art = chosen.logo_art
		_c1 = chosen.color1
		_c2 = chosen.color2)
	c.add_child(studio)
	var f := footer()
	UIKit.clear(f)
	var cost_txt := "Salvar o logo" if free_change(t) else "Salvar · %s" % Fmt.money(LOGO_COST)
	f.add_child(UIKit.button(cost_txt, "PrimaryButton", func():
		var same := GymLogo.style_of(_draft()) == GymLogo.style_of(t)
		same = same and (t.kind == "organizacao" or _icon == t.logo_icon) and _art == t.logo_art
		if same and t.color1.is_equal_approx(_c1) and t.color2.is_equal_approx(_c2):
			UIManager.toast("O logo continua igual.")
			return
		if not free_change(t):
			if t.balance < LOGO_COST:
				UIManager.toast("Falta caixa para a agência.", UIColors.RED)
				return
			t.add_money(w.week, "Agência: logo novo", -LOGO_COST)
		t.facilities["_logo"] = 1
		t.logo_style = _style
		t.logo_icon = _icon
		t.logo_art = _art
		t.color1 = _c1
		t.color2 = _c2
		w.add_news("equipe", "A %s apresenta o logo novo." % t.name, [], true)
		GameManager.save_now()
		Sfx.play("sign", -6.0)
		UIManager.toast("Logo novo no ar.", UIColors.GREEN)
		UIManager.refresh_chrome()
		UIManager.back()))
