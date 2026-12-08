class_name WorldMissionController
extends Node
## Registra en GameManager las misiones definidas en WorldData (vía MapManager)
## y anima los elementos visuales propios del mapa activo.

@export_enum("selva", "exito", "noticiero") var world_id: String = "selva"
@export var world_data_override: WorldData = null

var _elapsed: float = 0.0
var _animated_nodes: Array[Node3D] = []


func _ready() -> void:
	_register_missions_for_world()
	_collect_animated_props()


func _register_missions_for_world() -> void:
	var data: WorldData = world_data_override if world_data_override != null else MapManager.get_world(world_id)
	if data != null:
		GameManager.register_world_from_data(data)
	else:
		push_warning("WorldMissionController: No se encontró WorldData para '%s'." % world_id)


func _collect_animated_props() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	for node_name: String in ["SurveillanceDrone", "TaurusBeaconL", "TaurusBeaconR", "StudioDrones"]:
		var found: Node = parent_node.find_child(node_name, true, false)
		if found is Node3D:
			_animated_nodes.append(found as Node3D)


func _process(delta: float) -> void:
	_elapsed += delta
	for node: Node3D in _animated_nodes:
		if node.name == "SurveillanceDrone":
			node.position.x = -5.0 + sin(_elapsed * 0.65) * 2.4
			node.position.y = 6.2 + sin(_elapsed * 2.2) * 0.22
			node.rotation.y = sin(_elapsed * 0.65) * 0.35
		elif node.name == "StudioDrones":
			node.position.y = 5.4 + sin(_elapsed * 1.8) * 0.25
			node.rotation.y += delta * 0.45
		elif node is OmniLight3D:
			var light: OmniLight3D = node as OmniLight3D
			var alt: bool = (int(floor(_elapsed * 5.0)) % 2) == (0 if node.name.ends_with("L") else 1)
			light.light_energy = 4.2 if alt else 1.4
