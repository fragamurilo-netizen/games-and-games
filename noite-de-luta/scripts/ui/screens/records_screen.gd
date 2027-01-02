extends BaseScreen
## Livro de recordes do UFC (3.48), aberto pelo Editor do Mundo Real. Com uma carreira do Mundo
## real aberta, mostra o livro dela (o mesmo do Legado); sem carreira, o livro como veio.

var _active := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 1480
	screen_title = "Livro de recordes"


func refresh() -> void:
	var c := reset()
	RecordBookKit.book(self, c, world() if RecordBook.applies(world()) else null, _active, func(k: bool):
		_active = k
		refresh())
