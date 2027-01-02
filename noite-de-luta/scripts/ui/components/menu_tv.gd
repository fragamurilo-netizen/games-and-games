extends RefCounted
## As três lutas prontas da TV: para assistir, controlar ou comandar do córner fora da carreira. Cada exibição começa
## com um mundo próprio. É também o que o menu do computador põe no ar quando ninguém mexe nele.
const Duel := preload("res://scripts/systems/distance_duel.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const SHOWS := [
	["M77",0,412,"BRA","USA","kickboxing","wrestling",3],
	["F57",1,7301,"JPN","FRA","judo","boxe",3],
	["M93",2,2811,"USA","BRA","boxe","muay_thai",5]
]


static func fighters(i: int) -> GameWorld:
	if i == 0:
		return Duel.create()
	var match_up: Array = SHOWS[i]
	var w := Night.create(match_up[1],1,match_up[2])
	var pair: Array[Fighter] = []
	for n in 2:
		var f := FighterGenerator.make(w,match_up[0],79.,26+n*3,false,match_up[3+n])
		f.base = match_up[5+n]
		VisualIdentity.sync(f)
		pair.append(f)
	Night.replace_pair(w,w.bouts.values()[0],pair,match_up[7])
	return w


## `side`: -1 só assiste, 0 controla o vermelho, 1 controla o azul.
static func play(i: int, side := -1, view := "") -> void:
	var w := fighters(i)
	var bout: Bout = w.bouts.values()[0]
	if view == "":
		view = "2d" if AppSettings.no_rigs else AppSettings.fight_view
	UIManager.push("fight", {"exhibition":w,"bout":bout.id,"spectator":true,
		"control":side,"view":view,"distance_duel":i == 0,"city":SHOWS[i][1]})
