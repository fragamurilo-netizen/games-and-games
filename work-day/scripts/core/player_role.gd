class_name PlayerRole
extends RefCounted
## O papel do jogador na empresa, lido de data/papeis.json. Hoje o jogo usa "chefe"; o papel
## "funcionario" já existe com o mesmo contrato para o modo futuro em que você é contratado.
## Interface e sistemas perguntam ao papel o que pode ser feito (can / allows_action) em vez de
## supor que o jogador é sempre o chefe.

const PATH := "res://data/papeis.json"

var id := ""
var name := ""
var unlocked := false
var desk := ""               # "mesa_chefe", "livre" (uma mesa vaga da empresa) ou id de mesa
var tasks_from := ""         # "" (ninguém: ele manda) ou "gestor"
var arrive := 9.0
var leave := 18.0
var own_room := false
var caps: PackedStringArray = []
var actions: Variant = "todas"   # "todas" ou Array de ids de acoes_chefe.json

static var _cache: Dictionary = {}


static func all() -> Dictionary:
	if _cache.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			for r: Dictionary in (d as Dictionary).get("papeis", []):
				var p := PlayerRole.new()
				p.id = str(r.get("id", ""))
				p.name = str(r.get("nome", p.id))
				p.unlocked = bool(r.get("liberado", false))
				p.desk = str(r.get("mesa", ""))
				p.tasks_from = str(r.get("tarefas_de", ""))
				p.arrive = float(r.get("chega", 9.0))
				p.leave = float(r.get("sai", 18.0))
				p.own_room = bool(r.get("sala_propria", false))
				p.caps = PackedStringArray(r.get("pode", []))
				p.actions = r.get("acoes", "todas")
				_cache[p.id] = p
	return _cache


static func find(role_id: String) -> PlayerRole:
	return all().get(role_id, null)


func can(cap: String) -> bool:
	return cap in caps


func allows_action(action_id: String) -> bool:
	## Filtra as ações sobre pessoas (acoes_chefe.json) pelo papel.
	if actions is String:
		return str(actions) == "todas"
	return action_id in (actions as Array)
