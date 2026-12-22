extends Node
## Barramento de eventos do mundo. Sistemas avisam o que aconteceu; quem se interessa escuta.

signal notify(text: String, kind: String)                 ## aviso na tela (info, crime, dinheiro, missao)
signal noise(pos: Vector3, radius: float, kind: String, source: Node)   ## tiro, grito, alarme, arrombamento
signal crime(kind: String, pos: Vector3, offender: Node, victim_id: int)
signal person_died(person_id: int, killer: Node)
signal money_changed(amount: int)
signal wanted_changed(level: int)
signal player_entered_building(building: Node)
signal speech(actor: Node, text: String)
signal broken(pos: Vector3, kind: String, by_player: bool)          ## vidro, cerca ou hidrante quebrado
signal game_saved                                         ## a partida foi gravada (F5, pausa ou a cada hora)


func say(text: String, kind := "info") -> void:
	notify.emit(text, kind)
