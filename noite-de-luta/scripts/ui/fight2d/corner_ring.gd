extends Control
## O canto do boxe em 3D para a tela do intervalo (4.63), quando não há luta aberta: o ringue inteiro montado e parado no
## descanso, com o rosto do jeito que o round deixou. A tela escolhe o lado e comanda a mão do cutman por `view`
## (`corner_open`, `corner_tool`, `corner_aim`, `corner_face_at`).
var stage: FightStage2D
var view: FightView3D


## `kind` é o mesmo de `FightStage2D.setup_boxing`; `round_no`, o round que acabou.
func setup(w: GameWorld, a: Fighter, b: Fighter, kind: String, round_no: int, side := 0) -> void:
	stage = FightStage2D.new()
	stage.setup_boxing(w, a, b, kind)
	stage.intro = false
	stage.walkout = false
	view = FightView3D.new()
	view.setup(stage, stage._org, stage.logo)
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Só a cena: placar, estatística e legenda são da tela.
	view._hud.visible = false
	stage.girl = null
	stage.add_beat({"r": round_no, "t": 0.0, "type": "fim_round", "side": -1, "n": round_no, "rs": [], "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1})
	view.corner_open(side, false)


## O rosto de cada lado, de 0 a 1: `cut`, `swelling`, `bruise`. `tired` é o fôlego gasto, para a respiração.
func hurt(side: int, marks: Dictionary, tired := 0.5) -> void:
	var r: Rig2D = stage.rigs[side]
	for k: String in ["cut", "swelling", "bruise"]:
		if marks.has(k):
			r.set(k, clampf(float(marks[k]), 0.0, 1.0))
	stage._strain[side] = clampf(tired, 0.0, 1.0)
