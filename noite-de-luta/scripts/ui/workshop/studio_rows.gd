class_name StudioRows
extends RefCounted
## As criações da Oficina que valem para o jogo todo (filtro, câmeras e transmissão) dentro das Opções: as mesmas
## linhas no menu e na pausa da luta. Trocar aqui vale na hora, também com a luta aberta.

const ROWS := [["filtro", "Filtro"], ["camera", "Direção das câmeras"], ["transmissao", "Pacote de TV"]]


## Entra no fim da página "Luta". `heard` avisa a luta aberta de que o placar pode ter mudado de lugar.
static func add(list: OptionList, open: bool, heard: Callable) -> void:
	list.head(I18n.t("Imagem e transmissão"))
	for it: Array in ROWS:
		var kind: String = it[0]
		var row := list.add(OptionRow.pick(I18n.t(it[1]), Workshop.options(kind), Workshop.current(kind), func(id: String):
			Workshop.use(kind, id)
			heard.call()))
		row.name = "Oficina_" + kind
	if not open:
		list.add(OptionRow.go(I18n.t("Criar ou editar"), func(): UIManager.push("workshop", {"kind": "transmissao"})))
