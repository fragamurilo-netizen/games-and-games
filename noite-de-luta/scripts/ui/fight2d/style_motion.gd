extends RefCounted
## Postura e ritmo em pé. Os perfis são compostos uma vez na criação da
## armação. A transmissão guarda só o resultado nas poses, mãos e pés.
## Cadência, comprimento da passada, altura da sola e abertura lateral.
## Multiplicadores de animação, sem alterar velocidade ou resultado da luta.
const GAIT := {
	"mma": Vector4(1.00, 1.00, 1.00, 1.00),
	"boxe": Vector4(1.18, 0.83, 0.80, 1.33),
	"muay_thai": Vector4(0.86, 0.88, 1.38, 0.74),
	"kickboxing": Vector4(1.08, 1.03, 1.09, 1.07),
	"dutch_kb": Vector4(1.10, 0.87, 0.87, 0.79),
	"karate": Vector4(1.08, 1.26, 0.80, 1.17),
	"kyokushin": Vector4(0.91, 0.84, 0.90, 0.68),
	"taekwondo": Vector4(1.16, 1.20, 1.24, 1.18),
	"sanda": Vector4(1.05, 1.11, 0.94, 1.25),
	"capoeira": Vector4(0.96, 1.20, 1.21, 1.39),
	"savate": Vector4(1.13, 1.15, 1.17, 1.15),
	"wrestling": Vector4(1.08, 0.93, 0.74, 1.13),
	"folkstyle": Vector4(1.11, 0.83, 0.69, 1.01),
	"greco": Vector4(0.92, 0.84, 0.78, 0.83),
	"judo": Vector4(0.94, 0.94, 0.64, 1.31),
	"sambo": Vector4(1.03, 1.08, 0.86, 1.10),
	"combat_sambo": Vector4(1.08, 1.01, 0.95, 1.05),
	"bjj": Vector4(0.87, 0.91, 0.76, 0.87),
	"nogi": Vector4(1.02, 1.00, 0.75, 1.04),
	"luta_livre": Vector4(0.96, 1.07, 0.73, 0.97),
	"catch": Vector4(0.92, 0.96, 0.82, 0.95),
	"kurash": Vector4(0.90, 0.87, 0.66, 1.17),
	"laamb": Vector4(0.98, 0.96, 0.91, 0.84),
	"lethwei": Vector4(0.98, 0.92, 1.16, 0.78),
	"kudo": Vector4(1.07, 1.08, 0.92, 1.02),
	"kenpo": Vector4(1.15, 1.02, 0.91, 1.14),
	"shootfighting": Vector4(1.01, 0.94, 0.92, 1.00),
	"shuai_jiao": Vector4(1.03, 0.98, 0.72, 1.28),
	"kushti": Vector4(0.91, 0.92, 0.68, 0.93),
	"bokh": Vector4(0.83, 0.85, 0.74, 0.90),
	"sumo": Vector4(0.81, 0.77, 0.65, 0.63),
}

## Diferenças entre artes que compartilham a guarda. Frente = n, trás = f
## até Rig2D. Na luta, os movimentos seguem o pé da frente, inclusive canhotos.
const VARIANTS := {
	"folkstyle": {"crouch":0.10, "na_s":-7.0, "fa_e":-13.0, "torso":4.0},
	"catch": {"tw":9.0, "torso":-8.0, "fa_s":13.0, "na_e":16.0},
	"kushti": {"nl_h":3.0, "fl_h":-3.0, "crouch":0.09, "na_s":11.0},
	"nogi": {"crouch":0.07, "nl_h":5.0, "na_s":-13.0, "fa_s":-6.0, "tw":8.0},
	"luta_livre": {"torso":-6.0, "fa_e":15.0, "fl_h":-3.0, "na_e":9.0},
	"kurash": {"torso":3.0, "tw":8.0, "fa_s":12.0, "na_s":-15.0},
	"shuai_jiao": {"tw":-9.0, "nl_h":5.0, "fa_e":13.0, "na_e":13.0},
	"laamb": {"torso":6.0, "crouch":0.09, "na_s":11.0, "fa_e":17.0},
	"bokh": {"fa_s":15.0, "na_s":11.0, "na_e":-14.0, "nl_h":3.0},
	"combat_sambo": {"torso":-6.0, "fa_s":9.0, "na_e":33.0, "crouch":-0.09},
	"shootfighting": {"tw":-10.0, "na_s":-8.0, "na_e":19.0, "fl_h":-4.0},
	"sanda": {"torso":6.0, "tw":-8.0, "na_e":-28.0, "crouch":0.09},
	"savate": {"torso":-10.0, "tw":-16.0, "nl_h":6.0, "fl_h":-5.0, "na_e":-19.0},
	"lethwei": {"torso":8.0, "head":7.0, "na_e":23.0, "fa_e":17.0},
	"kudo": {"torso":8.0, "na_s":9.0, "na_e":-19.0, "crouch":0.09},
	"kenpo": {"nl_h":-6.0, "fl_h":7.0, "fa_s":15.0, "na_e":24.0},
}

var gait := Vector4.ONE
var stance := {}
var primary := "mma"
var secondary := ""
var blend := 0.0
var active := false
var palm := 0.24
var boxing_style := ""


## O estilo muda o compasso e a guarda de repouso da armação inteira.
## Os deslocamentos já vêm com a troca de frente e os limites dos apoios.
func set_boxing(style: String) -> void:
	boxing_style = style
	match style:
		"pressao":
			gait = Vector4(1.13, 0.92, 0.77, 1.05)
			stance.merge({"crouch":0.226, "na_s":58.0, "na_e":128.0, "fa_s":49.0, "fa_e":136.0, "tw":15.0}, true)
		"distancia":
			gait = Vector4(1.09, 1.116, 0.947, 1.26)
			stance.merge({"torso":8.0, "na_s":67.0, "na_e":96.0, "fa_s":40.0, "fa_e":138.0, "nl_h":27.0, "tw":-6.0}, true)
		"contra":
			gait = Vector4(1.193, 0.872, 0.748, 1.46)
			stance.merge({"torso":6.0, "na_s":42.0, "na_e":113.0, "fa_s":53.0, "fa_e":131.0, "tw":-16.0}, true)
		"corpo":
			gait = Vector4(1.004, 0.918, 0.81, 1.19)
			stance.merge({"torso":18.0, "crouch":0.245, "na_s":53.0, "na_e":125.0, "fa_s":45.0, "fa_e":136.0, "tw":11.0}, true)


## Passa de uma perna à outra em dois tempos. O centro baixa na troca
## de apoio e a cabeça sai da linha entre as duas elevações do tronco.
func boxing_rhythm(p: Dictionary, lead: String, t: float, bounce: float, sway: float, fatigue: float, open: float) -> void:
	var rear := "f" if lead == "n" else "n"
	var moving := clampf((1.0 - 0.58 * fatigue) * open, 0.0, 1.0)
	var cycle := t * 2.78 + 0.43 * sin(t * 1.57)
	var inside := boxing_style == "pressao" or boxing_style == "corpo"
	var outside := boxing_style == "distancia" or boxing_style == "contra"
	var pendulum := sin(cycle) * moving * sway
	var dip := pow(maxf(0.0, sin(cycle + 0.78)), 2) * moving
	var load := pow(maxf(0.0, cos(cycle - 0.34)), 2) * moving
	var slide := sin(cycle - 0.72) * moving
	p.crouch += 0.046 * bounce * cos(cycle * 2.0) * open + (0.141 if inside else 0.087) * dip
	p.torso += 5.2 * pendulum + (5.5 if inside else 2.6) * load
	p.head += -4.0 * pendulum + 2.6 * slide
	p.tw += (11.4 if outside else 8.4) * slide + 4.6 * dip
	p.x += (0.158 if outside else 0.088) * pendulum + (0.103 if inside else -0.082) * load
	p[lead + "l_k"] += 7.6 * dip
	p[rear + "l_k"] += 5.7 * load
	p[lead + "l_pivot"] += 0.21 * load
	p[rear + "l_pivot"] += 0.3 * dip
	p[lead + "a_s"] += 4.5 * slide + 4.4 * load
	p[lead + "a_e"] -= (12.7 if outside else 4.2) * load
	p[rear + "a_s"] += 5.2 * dip - 2.4 * slide


static func _posture(guards: Dictionary, family: String, school: String) -> Dictionary:
	var pose: Dictionary = guards[family].duplicate()
	var adjust: Dictionary = VARIANTS.get(school, {})
	for joint: String in adjust:
		pose[joint] += adjust[joint]
	return pose


func setup(base: String, base2: String, family: String, other: String, guards: Dictionary) -> void:
	primary = family
	secondary = other
	stance = _posture(guards, family, base)
	gait = GAIT.get(base, Vector4.ONE)
	if base2 != "" and base2 != base and GAIT.has(base2):
		blend = 0.47 if base == "mma" else 0.21
		var alt := _posture(guards, other, base2)
		for joint: String in stance:
			stance[joint] = lerpf(stance[joint], alt[joint], blend)
		gait = gait.lerp(GAIT[base2], blend)
	palm = lerpf(_palm(family), _palm(other), blend)


static func _palm(family: String) -> float:
	match family:
		"boxe", "dutch", "kyokushin": return 0.09
		"judo", "greco", "sumo", "bjj": return 0.71
		"wrestler", "sambo": return 0.59
		"thai", "capoeira", "karate": return 0.43
	return 0.24


## O primeiro apoio abre a passada e recebe o quadril. O segundo recolhe.
## A arrancada comprida tem mais pausa. A marcha curta ocupa o ciclo todo.
func step_at(t: float) -> float:
	var first := clampf(0.70 + 0.58 * (gait.y - 1.0), 0.56, 0.87)
	var pivot := 0.32 / gait.x
	return first * smoothstep(0.02, pivot, t) + (1.0 - first) * smoothstep(pivot - 0.025, pivot + 0.28 / gait.x, t)


## Resposta a uma aproximação. O movimento de defesa começa no apoio de
## trás. Uma segunda arte contribui para o gesto sem inverter o lado líder.
func read_range(p: Dictionary, lead: String, probe: float, read: float, wall: bool) -> void:
	_shape(p, primary, lead, probe * (1.0 - blend), read * (1.0 - blend), wall)
	if blend > 0.0:
		_shape(p, secondary, lead, probe * blend, read * blend, wall)


static func _shape(p: Dictionary, school: String, lead: String, extend: float, avoid: float, wall: bool) -> void:
	var rear := "f" if lead == "n" else "n"
	var room := 0.0 if wall else 1.0
	var reach := extend
	var lower := 0.0
	var slip := 0.0
	var brace := avoid
	match school:
		"boxe":
			# Finta curta no ombro. A resposta passa pela flexão dos dois
			# joelhos, o queixo protegido atrás da luva.
			reach *= 0.74
			slip = 1.22 * avoid + 0.32 * extend
			p[rear + "a_e"] += 12.0 * extend
			p[lead + "l_pivot"] += 0.38 * avoid
		"thai", "kick", "kyokushin", "dutch":
			var march := school == "thai" or school == "kick"
			reach *= 0.68 if march else 0.29
			p.torso -= (11.0 if march else 2.5) * avoid
			p[rear + "l_k"] += 9.0 * avoid
			p[lead + "a_s"] += (12.0 if march else 6.0) * avoid
			p[lead + "a_e"] += (-20.0 if march else 13.0) * avoid
			p.x += (0.03 if march else 0.15) * extend
		"karate", "tkd", "capoeira":
			reach *= 0.56
			p.x += (0.22 * extend - 0.28 * avoid) * room
			p[lead + "l_h"] += 6.0 * extend
			p[rear + "l_k"] += 12.0 * avoid
			p.tw -= 11.0 * avoid
			if school == "capoeira":
				slip = 1.28 * avoid
		"wrestler", "bjj", "sambo", "sumo":
			# Ameaça a entrada sem gerar uma queda ou pegada no motor.
			lower = extend
			reach = 0.16 * extend
			p[lead + "a_s"] -= 14.0 * extend
			p[rear + "a_e"] -= 19.0 * extend
			p[lead + "l_k"] += 10.0 * extend
			slip = 0.37 * avoid
		"judo", "greco":
			reach *= 0.41
			p[rear + "a_s"] += 19.0 * extend
			p[rear + "a_e"] -= 23.0 * extend
			p.tw += 15.0 * extend - 7.0 * avoid
			p[lead + "l_pivot"] += 0.52 * extend
			brace *= 0.56
		_:
			slip = 0.25 * avoid
	p[lead + "a_s"] += 20.0 * reach + 7.0 * brace
	p[lead + "a_e"] -= 39.0 * reach
	p[rear + "a_s"] += 6.0 * extend + 8.0 * brace
	p[rear + "a_e"] += 12.0 * brace
	p.crouch += 0.24 * lower + 0.18 * slip + 0.06 * brace
	p.torso += 7.0 * lower + 6.0 * slip - 3.0 * avoid
	p.head += 5.0 * brace - 7.0 * lower - 3.0 * slip
	# A torção é local. O esqueleto já a espelha quando troca a base.
	p.tw += 10.0 * reach - 16.0 * slip - (16.0 if wall else 5.0) * avoid
	p.x += 0.09 * reach - 0.10 * room * brace


## A luva livre e o pé de apoio preparam a entrada. A influência termina
## antes da extensão. Na volta o quadril recupera a mesma linha de guarda.
func transition(pose: Dictionary, lead: String, active_side: String, leg: bool, force: float) -> void:
	if force <= 0.001 or stance.is_empty():
		return
	var free := "f" if active_side == "n" else "n"
	var low := smoothstep(0.16, 0.46, stance.crouch)
	var long_step := smoothstep(22.0, 32.0, stance.nl_h)
	var closed := smoothstep(93.0, 131.0, stance.na_e)
	var roll := (gait.w - 0.78) * 1.7
	pose[free + "a_s"] += (5.0 + closed * 8.0 - 6.0 * low) * force
	pose[free + "a_e"] += (14.0 * closed - 13.0 * low) * force
	pose.tw += (12.0 * roll - 15.0 * long_step) * (1.0 if lead == active_side else -1.0) * force
	pose.crouch += (0.13 * low + 0.06 * closed) * force
	pose.torso += (7.0 * low - 4.0 * long_step) * force
	pose.head -= (6.0 * low + 4.0 * roll) * force
	if leg:
		pose[active_side + "l_k"] += (19.0 * long_step + 8.0 * (gait.z - 1.0)) * force
	else:
		pose.x += (0.11 * low - 0.11 * long_step) * force
