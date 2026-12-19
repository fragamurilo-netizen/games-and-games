extends BaseScreen
## Livro de recordes do UFC (3.48), aberto pelo Editor do Mundo Real. Com uma carreira do Mundo
## real aberta, mostra o livro dela (o mesmo do Legado); sem carreira, o livro como veio.

var _active := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 820
	screen_title = "Livro de recordes"


func refresh() -> void:
	var c := reset()
	var w := world() if RecordBook.applies(world()) else null
	screen_subtitle = Promotions.top_short()
	UIManager.refresh_chrome()
	var cards := RecordBookKit.build(c, w, _active, func(k: String):
		_active = k == "ativa"
		refresh())
	RecordBookKit.columns(self, c, cards)
	RecordBookKit.footnote(c)
