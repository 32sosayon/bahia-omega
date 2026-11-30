extends Node

signal changed
signal toast(message: String)

const ModRegistry = preload("res://radio_city/scripts/mod_registry.gd")
const SAVE_PATH := "user://radio98_costa_nacar.cfg"
const DEPOT := Vector3(0, 0, 0)

var contracts: Array[Dictionary] = []
var contract_index := 0
var active := false
var credits := 250
var completed := 0
var engine_level := 0


func _ready() -> void:
	contracts = [
		{"id":"extramuros","name":"El último remolcador","description":"Sigue la señal hasta los nuevos barrios.","start":[0,0],"destination":[175,-145],"reward":310},
		{"id": "marea", "name": "Baterías para el malecón", "description": "Lleva energía limpia al paseo costero.", "start": [0, 0], "destination": [32, -32], "reward": 125},
		{"id": "huerto", "name": "Cosecha de la azotea", "description": "Entrega semillas en el jardín elevado.", "start": [0, 0], "destination": [-32, 32], "reward": 150},
		{"id": "radio", "name": "Señal al faro", "description": "Deja el repetidor en la estación del norte.", "start": [0, 0], "destination": [64, 0], "reward": 175},
		{"id": "taller", "name": "Piezas para el taller", "description": "Completa el último reparto del turno.", "start": [0, 0], "destination": [-64, -32], "reward": 200}
	]
	for mod in ModRegistry.load_missions():
		contracts.append(mod)
	_load_progress()
	changed.emit()


func current_contract() -> Dictionary:
	if contracts.is_empty():
		return {}
	return contracts[contract_index % contracts.size()]


func target_position() -> Vector3:
	var contract := current_contract()
	if contract.is_empty():
		return DEPOT
	var coords: Array = contract["destination"] if active else contract["start"]
	return Vector3(float(coords[0]), 0, float(coords[1]))


func objective_text() -> String:
	var contract := current_contract()
	if contract.is_empty():
		return "No hay encargos instalados."
	if active:
		return "DESTINO · " + str(contract["name"])
	return "CENTRAL · " + str(contract["name"])


func interaction_hint(player_position: Vector3) -> String:
	if player_position.distance_to(target_position()) > 5.5:
		return ""
	if active:
		return "E  ·  ENTREGAR  +%d CR" % int(current_contract().get("reward", 100))
	return "E  ·  ACEPTAR ENCARGO"


func interact(player_position: Vector3) -> void:
	if player_position.distance_to(target_position()) > 5.5:
		return
	var contract := current_contract()
	if not active:
		active = true
		toast.emit("Encargo aceptado · " + str(contract["description"]))
	else:
		var reward := int(contract.get("reward", 100))
		credits += reward
		completed += 1
		active = false
		contract_index = (contract_index + 1) % contracts.size()
		toast.emit("Entrega completa · +%d créditos" % reward)
		_save_progress()
	changed.emit()


func buy_engine_upgrade(car: Node) -> void:
	var cost := 100 + engine_level * 125
	if credits < cost:
		toast.emit("Faltan créditos · mejora cuesta %d" % cost)
		return
	credits -= cost
	engine_level += 1
	car.engine_level = engine_level
	toast.emit("Motor mejorado · nivel %d" % engine_level)
	_save_progress()
	changed.emit()


func apply_engine_level(car: Node) -> void:
	car.engine_level = engine_level


func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("career", "credits", credits)
	config.set_value("career", "completed", completed)
	config.set_value("career", "engine_level", engine_level)
	config.set_value("career", "contract_index", contract_index)
	config.save(SAVE_PATH)


func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	credits = int(config.get_value("career", "credits", credits))
	completed = int(config.get_value("career", "completed", completed))
	engine_level = int(config.get_value("career", "engine_level", engine_level))
	contract_index = posmod(int(config.get_value("career", "contract_index", 0)), contracts.size())
