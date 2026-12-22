class_name Person
extends RefCounted
## Uma pessoa da cidade: quem é (nome, idade, corpo, roupa, jeito), com quem vive e se dá,
## onde trabalha ou estuda, como está (necessidades, humor, medo) e o que está fazendo agora.
## Só dados: o corpo na tela (NpcBody) só aparece quando ela está perto da câmera.

const HairGrowth = preload("res://scripts/life/hair_growth.gd")
const Wardrobe = preload("res://scripts/life/wardrobe.gd")

enum { IDLE, WALK, ACT, AWAY, DEAD, FLEE, WAIT, RIDE }

var id := 0
var first := ""
var last := ""
var nick := ""
var sex := "m"
var age := 30
var looks: Dictionary = {}          # parâmetros do HumanBuilder (roupa do dia a dia)
var work_looks: Dictionary = {}     # com uniforme (se o emprego tem)
var outfit_stamp := 0
var looks_rev := 0                  # sobe quando a aparência muda (roupa, corpo, idade): o corpo na tela é refeito
var traits: Array = []
var household := -1
var home_bid := -1
var home_unit := ""
var job := ""
var work_bid := -1
var rel: Dictionary = {}            # outro id -> {"tipo": String, "afeto": float}
var needs: Dictionary = {}          # 0..1, 1 = satisfeito
var money := 0
var health := 100.0
var state := IDLE
var pos := Vector3.ZERO
var bid := -1                       # prédio onde está (-1 = na rua)
var floor_i := 0
var yaw := 0.0
var path := PackedVector3Array()
var path_i := 0
var goal: Dictionary = {}           # {act, obj, slot, bid, floor, pos, yaw, pose, seat}
var act_until := 0.0
var pose := "em_pe"
var seat := 0.0
var label := "Em casa"              # o que está fazendo (para o dossiê)
var line := ""                      # o que está dizendo (Voices toca a voz)
var said := 0                       # sobe a cada say(): fala repetida também soa de novo
var line_t := 0.0
var talk_to := -1
var fear := 0.0
var flee_from := Vector3.ZERO
var running := false
var on_screen := false
var in_uniform := false
var away_until := 0.0
var wait_since := 0.0
var memory: Array = []              # [{t: minutos, texto}]
var killed_by_player := false
var swim: Dictionary = {}           # na água (NpcWater): vaga, cansaço, afogando, rebocado
var ride: Dictionary = {}           # dentro de um veículo (RIDE): {v: Vehicle, seat: int} (VehicleCrew)
var dodge := 0.0                    # desviando de alguém: -1 (para a esquerda) a 1 (para a direita); o corpo vira o ombro
var bump := 0                       # sobe a cada encontrão: o corpo anima (Crowd)
var bump_side := 1.0                # de que lado veio o encontrão: 1 = esquerda, -1 = direita
var bump_hard := false              # levou a pancada de alguém correndo: cambaleia
var pace := 1.0                     # 0..1: passo freado pela multidão (cedendo, na fila, depois do encontrão)
var gait := 1.0                     # passo próprio (idade, pressa, passeio, cansaço): a multidão parte dele
var halt := false                   # parado na calçada (esperando o carro, olhando a vitrine): o corpo fica de pé
var rising := 0.0                   # segundos que ainda leva para sair do assento (NpcBody): a rota espera
var mind: RefCounted               # a cabeça (Mind): jeito, emoções, memória, opiniões; criada pelo LifeSystem quando precisa
var mind_t := 0.0                   # minuto de jogo da última atualização das emoções
var need_minutes := 0.0
var decay := PackedFloat64Array()
var sim_t := 0.0                    # minuto de jogo da última passada da simulação (quem está longe roda espaçado)
var weapon := ""                    # arma que anda com ela (GDD 16.3; só adulto, escondida até sacar)
var sim_f := 0                      # quadro da última passada (RegionSim: tempo real acumulado de quem está longe)
var origin := ""                    # quem mora fora da cidade: bairro e cidade de onde veio


func full_name() -> String:
	return "%s %s" % [first, last]


func display_name() -> String:
	return nick if nick != "" else first


func is_child() -> bool:
	return age < 13


func is_adult() -> bool:
	return age >= 18


func alive() -> bool:
	return state != DEAD


func current_looks() -> Dictionary:
	var ctx := Wardrobe.context(self)
	outfit_stamp = Wardrobe.stamp(self, ctx)
	var outfit := Wardrobe.outfit(self, ctx)
	HairGrowth.resident(outfit, id, int(ctx.dia))
	return outfit


func outfit_changed() -> bool:
	return outfit_stamp != Wardrobe.stamp(self, Wardrobe.context(self))


func mood() -> float:
	## -1 (péssimo) a 1 (ótimo), pela média ponderada das necessidades e pelo medo.
	var s := 0.0
	var w := 0.0
	for n: Dictionary in DB.needs:
		var k: String = n["id"]
		var wt := float(n.get("peso", 1.0))
		s += float(needs.get(k, 0.7)) * wt
		w += wt
	return clampf((s / maxf(w, 0.01)) * 2.0 - 1.0 - fear, -1.0, 1.0)


func mood_label() -> String:
	if state == DEAD:
		return "Morto"
	if fear > 0.5:
		return "Apavorado"
	var m := mood()
	if m > 0.55:
		return "Muito bem"
	if m > 0.2:
		return "Bem"
	if m > -0.2:
		return "Normal"
	if m > -0.5:
		return "Chateado"
	return "Péssimo"


func remember(t: float, text: String) -> void:
	memory.append({"t": t, "texto": text})
	if memory.size() > 8:
		memory.pop_front()


func relation_to(other: int) -> String:
	return (rel.get(other, {}) as Dictionary).get("tipo", "")


func say(text: String, secs := 4.0) -> void:
	line = text
	line_t = maxf(secs, Voices.length(self, text) + 0.1)   # nunca corta a fala no meio
	said += 1
