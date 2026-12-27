extends RefCounted


const B = preload("res://scripts/actors/human_builder.gd")
const Poses = preload("res://scripts/reality/view/avatar_poses.gd")
const SIGNS := {
	"tensao": ["corta", "pare", "aberta"],
	"cautela": ["palma", "junta", "peito"],
	"reparo": ["peito", "aberta", "palma"],
	"leve": ["aberta", "palma", "aponta"],
	"carinho": ["aberta", "peito", "junta"],
	"": ["aberta", "palma", "corta"]
}
var tone := ""
var intensity := 0.0
var beat := 0.0
var elapsed := 0.0
var guard := 0.0
var ease := 0.0
var warmth := 0.0
var doubt := 0.0
var glance := 0.0
var side := 1
var sign_name := ""


func step(a: Object, pose: String, mood: String, dt: float, snap: bool) -> void:
	var listen := pose in ["ouvir", "sentado"]
	var active := pose in ["conversar", "em_pe_falando", "ouvir", "discutir", "sentado_falando"] or (pose == "sentado" and mood != "")
	var k := 1.0 if snap else 1.0 - exp(-6.6 * dt)
	tone = "tensao" if pose == "discutir" else mood if active and mood in SIGNS else ""
	intensity = lerpf(intensity, 1.0 if active else 0.0, k)
	guard = lerpf(guard, 1.0 if tone == "tensao" else 0.0, k)
	ease = lerpf(ease, 1.0 if tone == "leve" else 0.0, k)
	warmth = lerpf(warmth, 1.0 if tone == "carinho" else 0.0, k)
	doubt = lerpf(doubt, 1.0 if tone == "reparo" else 0.55 if tone == "cautela" else 0.0, k)
	if intensity < 0.002: return
	var speed: float = 0.91 + 0.15 * a.energy + 0.17 * a.stress + 0.13 * a._var
	elapsed = (a.t if snap else elapsed) + dt * speed
	var clock: float = elapsed + a._var * 0.7 - (0.23 if listen else 0.0)
	var bar := floori(clock / 3.45)
	var t := fposmod(clock, 3.45)
	var who := int(a.style["var"]) + bar
	var offset := 0.42 * sin(float(who) * 2.42)
	var start := t - offset
	beat = smoothstep(0.4, 1.38, start) * (1.0 - smoothstep(2.3, 3.0, start))
	beat *= 0.88 + 0.12 * cos(7.7 * start)
	glance = smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(0.53, 1.21, t))
	side = int(a.style.mao) * (-1 if posmod(who, 4) == 0 else 1)
	sign_name = SIGNS[tone][posmod(who, 3)]
	if listen:
		sign_name = "barriga" if guard > 0.4 else "queixo" if posmod(who, 3) != 1 else "quadril"


func facial(emo: Dictionary) -> Dictionary:
	if intensity < 0.002: return emo
	var face := emo.duplicate()
	face.sorriso = clampf(face.get("sorriso", 0.0) + ease * (0.14 + 0.35 * beat) + warmth * (0.22 + 0.24 * beat) - 0.18 * guard - 0.11 * doubt, -1.0, 1.0)
	face.franze = clampf(face.get("franze", 0.0) + 0.47 * guard + 0.16 * doubt, 0.0, 1.3)
	face.palpebra = face.get("palpebra", 0.0) + (3.0 * doubt + 1.4 * guard + warmth + ease * beat * 2.1) * (1.0 + glance)
	face.olhar_baixo = face.get("olhar_baixo", 0.0) + 11.0 * doubt * glance
	face.sobrancelha = face.get("sobrancelha", 0.0) + (doubt * 0.29 + ease * 0.28 + intensity * 0.15) * beat - 0.21 * guard
	return face


func apply(a: Object, r: Array, root: Vector3, pose: String) -> void:
	if intensity < 0.002 or sign_name == "" or a.portrait or not a.pair.is_empty() or a.react.id != "": return
	if pose not in ["conversar", "ouvir", "discutir", "sentado", "sentado_falando", "em_pe_falando"]: return
	var listening := pose in ["ouvir", "sentado"]
	var lean := 2.0 * warmth + 3.7 * doubt + guard * (-4.3 if listening else 5.0)
	var w := intensity * (0.7 + 0.3 * beat) * lerpf(0.79, 1.11, a.style.expressao)
	var nod := ease * beat * sin(elapsed * 6.5) * (3.2 if listening else 1.6)
	var pitch := 0.5 * nod + lean + beat * (3.6 if listening else 1.7)
	var turn := w * (side * (beat * 4.6 + glance * doubt * 6.0))
	r[B.COLUNA] *= a.qx(pitch * 0.43 * w) * a.qy(turn * 0.35)
	r[B.PEITO] *= a.qx(pitch * 0.57 * w) * a.qy(turn * 0.65) * a.qz(w * side * beat * 1.7)
	r[B.CABECA] *= a.qx(w * (nod + glance * 8.5 * doubt - 0.65 * pitch)) * a.qy(-turn * 0.74 + side * glance * doubt * 9.0)
	r[B.CABECA] *= a.qz(-side * (3.1 * ease + 2.8 * warmth + 2.0 * doubt + beat * 2.7) * w)
	if a.lod > 1 or not a.items.is_empty() or a.seated(pose): return
	var accent := clampf(intensity * beat * (0.31 + 0.61 * a.style.gesto), 0.0, 1.0)
	var lift := 0.012 * beat * sin(a.t * 7.1)
	Poses.put(a, r, root, side, Poses.G[sign_name], accent, Vector3(0, lift, 0.018 * guard))
	if not listening:
		var counter := "barriga" if doubt > 0.4 else "aberta" if guard > 0.4 else "solta"
		Poses.put(a, r, root, -side, Poses.G[counter], accent * 0.7)
