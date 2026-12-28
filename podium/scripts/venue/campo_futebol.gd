class_name CampoFutebol
## Estádio do futebol de campo visto como numa transmissão: gramado verde com corte marcado, linhas que não tremem ao longe,
## placas de LED em volta do campo e rede em caixa. Serve só ao futebol de 11; futsal e areia têm a quadra deles (Five).

const BORDA := 6.9                 # da lateral até as placas, com os bancos do lado de dentro
const FUNDO := 4.7                 # da linha de fundo até as placas
## Por onde passa a rede: fração da profundidade e da altura onde o teto acaba e o fundo desce.
const REDE := Vector2(0.80, 0.90)


## Cores do gramado: escura e clara, na luz do sol. Não passam por Stage.turf, que puxa todo capim para o verde-oliva.
const VERDES := [
	["#28552b", "#426e34"], ["#255130", "#3c703a"], ["#305829", "#4a7031"],
]
const MIX := [[], ["#30602d", "#548039"], ["#265b33", "#418041"], ["#246036", "#45753a"], ["#2d5932", "#507345"]]


## Cada torneio tem o seu horário: tarde clara, noite sob os refletores ou fim de tarde.
static func hora(semente: int) -> String:
	return ["dia", "noite", "tarde"][posmod(semente, 3)]


static func gramado(mi: MeshInstance3D, semente: int) -> void:
	var c: Array = VERDES[posmod(semente, VERDES.size())]
	var site := Lugares.site_of(mi, true)
	var dark := Color(c[0])
	var light := Color(c[1])
	if site > 0:
		dark = dark.lerp(Color(MIX[site][0]), 0.80)
		light = light.lerp(Color(MIX[site][1]), 0.80)
	var half := (mi.mesh as PlaneMesh).size * 0.5 - Vector2(8, 8)
	for m: ShaderMaterial in _tintas(mi):
		m.set_shader_parameter("col", dark)
		m.set_shader_parameter("col2", light)
		m.set_shader_parameter("match_area", half)


static func _tintas(mi: MeshInstance3D) -> Array:
	var o: Array = [mi.material_override]
	for n in mi.get_children():
		if n is GeometryInstance3D and n.material_override is ShaderMaterial:
			o.append(n.material_override)
	return o


static func linhas(w: Node3D, hw: float, hl: float) -> void:
	if not Sport.draw_anim:
		return
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(hw * 2.0 + 1.0, hl * 2.0 + 1.0)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/linha_campo.gdshader")
	m.set_shader_parameter("meio", Vector2(hw, hl))
	mi.material_override = m
	mi.position.y = 0.02
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(mi)


## Placas de LED contínuas atrás dos gols e do lado que a TV mostra.
static func placas(w: Node3D, hw: float, hl: float, linha: int) -> void:
	var x := hw + BORDA
	var z := hl + FUNDO
	Stage.boards(w, Vector3(-x, 0, z), Vector3(-x, 0, -z), 0.92, linha)
	Stage.boards(w, Vector3(-x, 0, -z), Vector3(x, 0, -z), 0.92, linha + 1)
	Stage.boards(w, Vector3(x, 0, z), Vector3(-x, 0, z), 0.92, linha + 2)
	# passeio escuro entre as placas e a arquibancada, no lugar do concreto claro que brigava com o gramado
	var piso := {"col": Color("#23282d"), "col2": Color("#1e2327")}
	var px := hw + 9.0
	var pz := hl + 10.0
	for s: float in [-1.0, 1.0]:
		Stage.ground(w, "asfalto", Vector2(px * 2.0, pz - z), Vector3(0, 0.012, s * (pz + z) * 0.5), piso)
	Stage.ground(w, "asfalto", Vector2(px - x, z * 2.0), Vector3(-(px + x) * 0.5, 0.012, 0), piso)
