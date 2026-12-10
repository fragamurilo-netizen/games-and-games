class_name Autoloads
extends RefCounted
## Acesso aos autoloads GameManager e UIManager sem citar o nome deles no código, como o `Sfx` faz
## com o AudioManager. Desde a 1.62.0 a luta 2D usa a identidade das competições (`OrgLook`,
## `OrgBadge`, `UIKit`), e com --script (testes e ferramentas como a `fight_strip`) o Godot compila
## esses scripts antes de registrar os autoloads: o nome solto dava SCRIPT ERROR. Sem o autoload,
## devolve nada.


static func _node(name: String) -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(name) if tree != null else null


## O mundo da carreira aberta (GameManager.world), ou null.
static func world() -> GameWorld:
	var gm := _node("GameManager")
	return gm.get("world") as GameWorld if gm != null else null


## O tema escuro (UIManager.dark_theme()), ou null.
static func dark_theme() -> Theme:
	var ui := _node("UIManager")
	return ui.call("dark_theme") as Theme if ui != null else null
