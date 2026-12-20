extends Node
## --tool=cuidados_test · calendário, casa, salão, convívio e malha do personagem.

const Grooming = preload("res://scripts/play/grooming.gd")

class Bathroom:
	extends Building
	func locate(pos: Vector3) -> Dictionary:
		return {"inside": true, "unit": "101", "floor": 0, "room": "b" if pos.x < 1.0 else "a"}

class Services:
	var cash := 40
	var who := Mind.new()
	func mind(_p: Person) -> Mind:
		return who
	func move(amount: int, _label: String) -> bool:
		if cash + amount < 0:
			return false
		cash += amount
		return true

var city := CityBuilder.Result.new()
var player := Player.new()
var life := Services.new()
var household := life
var grooming := Grooming.new()
var checks := 0
var failed := 0


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		push_error(reason)
		failed += 1


func _ready() -> void:
	Clock.minutes = 0.0
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.game = self
	player.looks = {"sexo": "m", "idade": 31, "barba": "nenhuma", "cabelo": "curto", "blusa": "camiseta", "nariz_larg": 0.4}
	add_child(player)
	var b := Bathroom.new()
	add_child(b)
	b.bid = 0
	city.index = WorldIndex.new()
	city.index.buildings = [b]
	var uid := city.index.add_object("pia_banheiro", Transform3D.IDENTITY, b, "101", "b", 0, 0, b)
	add_child(grooming)
	grooming.setup(self)
	var fresh := HumanBuilder.build_arrays(player.looks)
	for style: String in ["trancas", "coque", "rabo", "longo", "cacheado", "raspado"]:
		var sample := player.looks.duplicate(true)
		sample.cabelo = style
		var source := HumanBuilder.build_arrays(sample)
		sample.crescimento_mm = 20.0
		var result := HumanBuilder.build_arrays(sample)
		_check(source.surfaces[1].arrays[Mesh.ARRAY_VERTEX] != result.surfaces[1].arrays[Mesh.ARRAY_VERTEX], "Crescimento na malha de " + style)
	Clock.advance(2880)
	_check(player.looks.barba == "rala", "Barba de dois dias")
	var shadow := HumanBuilder.build_arrays(player.looks)
	_check(shadow.face.face_c.y > fresh.face.face_c.y, "Sombra visível no rosto")
	Clock.advance(28 * 1440)
	_check(player.looks.barba == "cheia", "Barba cheia")
	_check(is_equal_approx(player.looks.crescimento_mm, 10.0), "Um centímetro em 30 dias")
	var grown := HumanBuilder.build_arrays(player.looks)
	var verts: PackedVector3Array = fresh.surfaces[1].arrays[Mesh.ARRAY_VERTEX]
	var after: PackedVector3Array = grown.surfaces[1].arrays[Mesh.ARRAY_VERTEX]
	_check(verts != after and verts.size() == after.size(), "Volume sem ampliar o número de vértices")
	_check(grown.face.face_c.z == 1, "Barba cheia no shader")
	_check(grooming.options().size() <= 3 and not grooming.text_for().is_empty(), "Página do celular")
	var p := Person.new()
	p.first = "Bento"
	_check(grooming.greet(p) in grooming.cfg.reacoes.suor, "Reação ao suor")
	var before := grooming.snapshot()
	_check(grooming.greet(p) == "" and before.social == grooming.state.social, "Não premiar duas vezes")
	_check(life.who.mem.size() == 1, "Memória da conversa")
	player.global_position.x = 1.1
	grooming.perform("barba")
	grooming.perform("aplicar")
	_check(player.looks.barba == "cheia", "Não cortar pela parede")
	player.global_position = Vector3.ZERO
	grooming.perform("barba")
	grooming.perform("aplicar")
	_check(player.looks.barba == "nenhuma", "Raspar")
	_check(Clock.minutes == 43206, "Tempo de barbear")
	grooming.perform("cabelo")
	grooming.perform("aplicar")
	_check(player.looks.crescimento_mm == 0.0 and player.looks.blusa == "camiseta" and player.looks.nariz_larg == 0.4, "Aparar preserva identidade")
	grooming.perform("lavar")
	_check(grooming.snapshot().higiene > 0.15, "Higiene na pia")
	player.mode = Player.USE
	player._use_obj = uid
	city.index.objects[uid].def = "banheira"
	Clock.advance(4)
	_check(grooming.snapshot().higiene == 1.0, "Banheira")
	player.mode = Player.FOOT
	player._use_obj = -1
	p.id = 1
	_check(grooming.greet(p) in grooming.cfg.reacoes.corte, "Reação ao corte")
	city.index.objects[uid].def = "cadeira_barbeiro"
	grooming.perform("cabelo")
	var face := Anatomy.derive(player.looks)
	grooming.perform("aplicar")
	_check(Anatomy.derive(player.looks) == face, "Um corte não muda o rosto nem os genes")
	_check(life.cash == 8 and player.looks.cabelo == "raspado", "Cadeira do salão")
	Clock.advance(14400)
	grooming.perform("barba")
	grooming.perform("aplicar")
	_check(life.cash == 8 and player.looks.barba == "cheia", "Sem saldo, sem mudança")
	_check(grooming.options().size() <= 3 and "R$" in grooming.text_for(), "Preço no salão")
	var save: Dictionary = JSON.parse_string(JSON.stringify(grooming.snapshot()))
	grooming.restore(save)
	_check(is_equal_approx(grooming.snapshot().mm, save.mm), "Reabrir não soma dias")
	Clock.advance(3 * 365 * 1440)
	_check(player.looks.cabelo == "longo", "Crescer de raspado até longo")
	_check(Anatomy.derive(player.looks) == face, "Crescimento não altera identidade")
	player.looks = {"sexo": "f", "idade": 28, "cabelo": "careca"}
	grooming.restore({})
	Clock.advance(20 * 1440)
	_check(not player.looks.has("barba") and grooming.state.mm == 0.0, "Sem barba nem cabelo involuntário")
	p.looks = {"cabelo": "longo", "barba": "rala"}
	var outfit := p.current_looks()
	_check(outfit.has("crescimento_mm") and not p.looks.has("crescimento_mm"), "Morador mantém a ficha")
	p.age = 12
	_check(not p.current_looks().has("barba_mm"), "Criança fora do ciclo de barba")
	print("Cuidados pessoais · %d verificações · %d falhas" % [checks, failed])
	get_tree().quit(1 if failed else 0)
