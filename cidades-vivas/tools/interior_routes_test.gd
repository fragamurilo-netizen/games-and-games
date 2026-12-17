extends Node
## Regressão dos cap. 14.7 e 45: percorre a planta final pela rua e pelos patamares,
## sem atravessar o vão da escada como se fosse piso. Todas as unidades têm de abrir.
## godot --headless --path . -- --tool=interior_routes_test [--n=2] [--v]

const CASES := {
	"casa": [[9, 11, 1], [16, 17, 1]],
	"sobrado": [[12, 14, 2], [9, 11, 2], [8, 9, 2]],
	"mansao": [[20, 24, 2]],
	"barraco": [[7, 9, 2], [8, 11, 3]],
	"palafita": [[6, 7, 1]],
	"apartamentos": [[11, 13, 3], [13, 12, 3], [18, 20, 3], [22, 22, 3]],
	"loja": [[10, 11, 2], [14, 15, 3], [9, 10, 1]],
	"escritorio": [[14, 14, 3], [16, 18, 3], [22, 22, 2]],
	"galpao": [[16, 18, 1]],
	"igreja": [[12, 20, 1]],
}
# Limites usados em lotes estreitos e prédios mistos de Costa Verde.
const EXTRA := [
	["barraco", 7, 8, 4], ["palafita", 8, 8, 2], ["loja", 11, 8, 3],
	["sobrado", 11, 11, 3], ["mansao", 21, 13, 3], ["galpao", 21, 17, 2],
	["igreja", 17, 18, 3], ["chale", 13, 11, 4], ["sitio", 12, 11, 1]
]
const STORES := ["padaria", "bar", "livraria", "cafeteria"]
const STEPS := [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN]

var fails := PackedStringArray()
var verbose := false
var total := 0
var rooms := 0
var units := 0
var signatures := {}
var profiles := {}
var stores := 0


func _ready() -> void:
	var n := 2
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--n="):
			n = maxi(1, int(arg.substr(4)))
		elif arg == "--v":
			verbose = true
	for i in n:
		for use: String in CASES:
			for size: Array in CASES[use]:
				var spec := {"semente": 123 + 7919 * total, "uso": use, "w": size[0],
					"d": size[1], "andares": size[2], "quintal": false, "classe": "C",
					"loja_terreo": use == "apartamentos" and size[0] == 18}
				_check(spec)
		for row: Array in EXTRA:
			_check({"semente": 83 + 7877 * total, "uso": row[0], "w": row[1], "d": row[2],
				"andares": row[3], "quintal": false, "classe": "D"})
		for shop: String in STORES:
			_check({"semente": 732 + 7901 * total, "uso": "loja", "w": 15, "d": 16,
				"andares": 2, "loja": shop, "classe": "C"})
	_check_signatures()
	if profiles.size() < 3:
		fails.append("Casas com poucos gostos diferentes: %d" % profiles.size())
	print("Lojas: %d. Gostos verificados: %d." % [stores, profiles.size()])
	print("Rotas: %d prédios, %d cômodos internos, %d moradias, %d falhas." % [total, rooms, units, fails.size()])
	for msg in fails.slice(0, 32):
		print("FALHA: ", msg)
	get_tree().quit(0 if fails.is_empty() else 1)


func _check(spec: Dictionary) -> void:
	total += 1
	var def := InteriorGen.generate(spec)
	var plan := Plan.from_def(def)
	var tag := "%s %dx%d s=%d" % [spec.uso, spec.w, spec.d, spec.semente]
	var errors := fails.size()
	if spec.has("loja"):
		_check_store(def, tag, spec.loja)
	for u: String in def.familias:
		var signature := InteriorGen.signature(def, u)
		if signatures.has(signature):
			fails.append("%s/%s: repete %s" % [tag, u, signatures[signature]])
		signatures[signature] = "%s/%s" % [tag, u]
	for r: Dictionary in def.comodos.values():
		if r.tipo == "sala" and def.familias.has(r.unidade):
			var taste: String = def.familias[r.unidade].gosto
			var style: Dictionary = DB.interiors.estilos.get(taste, {})
			profiles[taste] = true
			if style.is_empty() or r.luz != style.luz:
				fails.append("%s: sala sem iluminação da família %s" % [tag, taste])
	if not plan.errors.is_empty() or plan.main_doors.is_empty():
		fails.append("%s: planta inválida ou sem entrada" % tag)
		return
	if plan.floors.size() != int(spec.andares) or def.escadas.size() != int(spec.andares) - 1:
		fails.append("%s: andares ou escadas faltando" % tag)
	for fi in plan.floors.size():
		if plan.kinds[fi].has(Plan.VOID):
			fails.append("%s: vazio na planta fechada do andar %d" % [tag, fi])
	var ramps := {}
	var links := {}
	for st: Dictionary in def.escadas:
		var v: Vector2i = BuildingBuilder.DIRS[st.dir]
		var step := Vector3i(v.x, v.y, 0)
		var foot := Vector3i(int(st.de[0]), int(st.de[1]), int(st.andar))
		var a := foot - step
		var b := foot + step * int(st.comp) + Vector3i.BACK
		for k in int(st.comp):
			var cell := foot + step * k
			ramps[cell] = true
			if plan.kind(cell.z + 1, cell.x, cell.y) != Plan.HOLE or plan.kind(cell.z, cell.x, cell.y) not in [Plan.ROOM, Plan.HOLE]:
				fails.append("%s: lance obstruído em %s" % [tag, cell])
				break
		links[a] = b
		links[b] = a
	var start: Dictionary = plan.main_doors.front()
	var entry := Vector3i(start.x, start.z, 0)
	var seen := {entry: true}
	var stack: Array[Vector3i] = [entry]
	while not stack.is_empty():
		var p: Vector3i = stack.pop_back()
		var next: Array[Vector3i] = []
		for v: Vector3i in STEPS:
			next.append(p + v)
		if links.has(p):
			next.append(links[p])
		for dest in next:
			if ramps.has(dest) or seen.has(dest):
				continue
			if plan.kind(dest.z, dest.x, dest.y) in [Plan.ROOM, Plan.GATE, Plan.DOOR]:
				seen[dest] = true
				stack.append(dest)
	for p: Vector3i in links:
		if not seen.has(p):
			fails.append("%s: patamar inacessível em %s" % [tag, p])
			break
	var reached := {}
	for p: Vector3i in seen:
		reached[plan.room(p.z, p.x, p.y)] = true
	units += def.familias.size()
	for ch: String in def.comodos:
		var room: Dictionary = def.comodos[ch]
		if room.get("externo", false):
			continue
		rooms += 1
		if not reached.has(ch):
			fails.append("%s: sem acesso a %s (%s)" % [tag, room.tipo, room.unidade])
	if verbose and errors != fails.size():
		print(tag, ": ", def.escadas)
		for floor_data in plan.floors:
			for line in floor_data:
				var text := ""
				for ch in String(line):
					text += String.chr(97 + ch.unicode_at(0) - InteriorGen.RC_BASE) if def.comodos.has(ch) else ch
				print(text)



func _check_store(def: Dictionary, tag: String, shop: String) -> void:
	stores += 1
	var program: Dictionary = DB.interiors.programas[shop]
	if def.horario != program.horario or def.dias != program.dias:
		fails.append("%s: dias/horário de %s" % [tag, shop])
	var targets := {}
	for item: Dictionary in def.mobilia_extra:
		if int(item.andar) != 0 or item.unidade != "publico":
			continue
		var obj: Dictionary = DB.objects[item.obj]
		for target: String in obj.get("tags", []):
			targets[target] = true
		# Um posto com atendente atrás do balcão não pode jogá-lo na parede.
		for slot: Dictionary in obj.get("slots", []):
			if slot.get("papel", "") != "funcionario" or not slot.has("chegar"):
				continue
			var p := Vector2(item.at[0], item.at[1]) + Vector2(slot.chegar[0], slot.chegar[2]).rotated(-deg_to_rad(item.rot))
			var ch: String = def.andares[0][int(p.y)][int(p.x)]
			if not def.comodos.has(ch) or def.comodos[ch].tipo != "loja":
				fails.append("%s: posição de serviço de %s bloqueada em %s" % [tag, item.obj, p])
	for job: Dictionary in program.empregos:
		var activity: String = DB.jobs[job.job].atividade
		var target: String = DB.activities[activity].alvo
		if not targets.has(target):
			fails.append("%s: falta posto de %s em %s" % [tag, job.job, shop])


func _check_signatures() -> void:
	# Não basta trocar o andar, o número, a posição no prédio ou a decoração do vizinho.
	var d := {"andares": [["aa#bb"]], "comodos": {
		"a":{"tipo":"sala","unidade":"101"}, "b":{"tipo":"sala","unidade":"102"}},
		"mobilia_extra":[{"unidade":"101","andar":0,"obj":"sofa_3","at":[0.5,0.5]},
		{"unidade":"102","andar":0,"obj":"sofa_3","at":[3.5,0.5]}]}
	var a := InteriorGen.signature(d, "101")
	if a != InteriorGen.signature(d, "102"):
		fails.append("Cópias da mesma sala não foram reconhecidas")
	d.mobilia_extra[1].rot = 90
	if a != InteriorGen.signature(d, "101") or a == InteriorGen.signature(d, "102"):
		fails.append("A assinatura não isolou a mobília de cada apartamento")
	var spec := {"semente": 71, "uso":"apartamentos","w":14,"d":13,"andares":2}
	if JSON.stringify(InteriorGen.generate(spec)) != JSON.stringify(InteriorGen.generate(spec)):
		fails.append("A mesma semente não reproduziu o prédio")
