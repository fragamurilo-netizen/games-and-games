extends Node
## Estado global da partida e atalhos para os sistemas vivos (preenchidos por main.gd).

var world: Node3D
var city: Node            ## CityBuilder já montado (prédios, ruas, objetos)
var sim: Node             ## SimWorld (todas as pessoas)
var npcs: Node            ## NpcManager (corpos perto do jogador)
var traffic: Node         ## TrafficManager
var player: Node3D
var camera_rig: Node3D
var hud: CanvasLayer
var crime: Node           ## CrimeSystem (nível de procurado, polícia)

var domestic: Node
var aurora_phone: Node

var money: int = 0
var wanted: int = 0
var binoculars := false
var rng := RandomNumberGenerator.new()


func add_money(v: int) -> void:
	money = max(0, money + v)
	Bus.money_changed.emit(money)


func reset() -> void:
	domestic = null
	aurora_phone = null
	money = int(DB.cfg("jogador.dinheiro_inicial", 300))
	wanted = 0
	binoculars = false
	rng.seed = int(DB.cfg("semente", 2026))
